//! The reader: `Cadaclysm` (the library's own functions), `CadaclysmScene`, `CadaclysmNode`,
//! `CadaclysmPlacement`, `CadaclysmMesh`, `CadaclysmPolylines`, `CadaclysmBrep` and
//! `CadaclysmFemMesh`.
use std::cell::RefCell;
use std::rc::Rc;

use cadaclysm_sdk as sdk;
use godot::classes::{ArrayMesh, FileAccess, Node3D};
use godot::prelude::*;

use crate::meshes;
use crate::{clear_error, dict, fail, gs, ok, os_path};

/// A scene shared by every view of it; `None` once closed.
pub(crate) type Shared = Rc<RefCell<Option<sdk::Scene>>>;

/// Run `f` on the open scene, or fail with "closed".
pub(crate) fn with_scene<R>(shared: &Shared, f: impl FnOnce(&sdk::Scene) -> R) -> Option<R> {
    let held = shared.borrow();
    match held.as_ref() {
        Some(scene) => Some(f(scene)),
        None => fail("the scene is closed"),
    }
}

/// Run `f` on node `index` of the open scene.
pub(crate) fn with_node<R>(shared: &Shared, index: u32, f: impl FnOnce(sdk::Node<'_>) -> R) -> Option<R> {
    let held = shared.borrow();
    let Some(scene) = held.as_ref() else { return fail("the scene is closed") };
    match scene.node(index) {
        Some(node) => Some(f(node)),
        None => fail(format!("no node {index}")),
    }
}

// ---- conversions -------------------------------------------------------------------

pub(crate) fn vector3(p: [f32; 3]) -> Vector3 {
    Vector3::new(p[0], p[1], p[2])
}

#[allow(dead_code)]
pub(crate) fn vector3_64(p: [f64; 3]) -> Vector3 {
    Vector3::new(p[0] as f32, p[1] as f32, p[2] as f32)
}

/// Sixteen doubles, column-major, as a `Transform3D` (the bottom row is dropped: the
/// library's transforms are affine).
pub(crate) fn transform(m: [f64; 16]) -> Transform3D {
    let column = |c: usize| Vector3::new(m[4 * c] as f32, m[4 * c + 1] as f32, m[4 * c + 2] as f32);
    Transform3D::new(Basis::from_cols(column(0), column(1), column(2)), column(3))
}

/// A `Transform3D` as sixteen doubles, column-major: its basis columns, its origin, and
/// the affine bottom row filled in -- the inverse of `transform` above, so a transform
/// read off `CadaclysmNode.transform` goes straight back into `CadaclysmNode.fem_mesh`.
fn matrix(t: Transform3D) -> [f64; 16] {
    let mut m = [0.0; 16];
    for (c, axis) in [t.basis.col_a(), t.basis.col_b(), t.basis.col_c(), t.origin].iter().enumerate() {
        m[4 * c] = f64::from(axis.x);
        m[4 * c + 1] = f64::from(axis.y);
        m[4 * c + 2] = f64::from(axis.z);
    }
    m[15] = 1.0;
    m
}

/// A reader placement: a `Transform3D`, or sixteen numbers column-major (a
/// `PackedFloat64Array` or an array, which keep a double where a `Transform3D` holds
/// floats).
///
/// **The length is checked here** because the ABI is handed a bare pointer and cannot:
/// sixteen on this side, where the kernel's `CadaclysmSolid.fem_mesh` takes a frame's
/// **twelve**, so a caller moving between the two reformats the placement rather than
/// having it read short.
fn placement16(v: &Variant, what: &str) -> Option<[f64; 16]> {
    if v.get_type() == VariantType::TRANSFORM3D {
        return Some(matrix(v.to::<Transform3D>()));
    }
    let values: Vec<f64> = match v.get_type() {
        VariantType::PACKED_FLOAT64_ARRAY => v.to::<PackedFloat64Array>().as_slice().to_vec(),
        VariantType::PACKED_FLOAT32_ARRAY => v.to::<PackedFloat32Array>().as_slice().iter().map(|&x| f64::from(x)).collect(),
        VariantType::ARRAY => {
            let items = v.try_to::<AnyArray>().ok()?;
            let mut out = Vec::with_capacity(items.len());
            for item in items.iter_shared() {
                out.push(ok(number(&item, what))?);
            }
            out
        }
        _ => return fail(format!("{what}: expected a Transform3D or 16 numbers, not {v}")),
    };
    if values.len() != 16 {
        return fail(format!("{what}: expected 16 numbers, got {}", values.len()));
    }
    let mut m = [0.0; 16];
    m.copy_from_slice(&values);
    Some(m)
}

pub(crate) fn aabb(min: [f32; 3], max: [f32; 3]) -> Aabb {
    Aabb::new(vector3(min), vector3(max) - vector3(min))
}

/// A declaration as `{absolute, angular}`, `NAN` for a field it does not declare.
pub(crate) fn tolerances_dict(t: sdk::Tolerances) -> VarDictionary {
    crate::dict(&[
        ("absolute", t.absolute.unwrap_or(f64::NAN).to_variant()),
        ("angular", t.angular.unwrap_or(f64::NAN).to_variant()),
    ])
}

fn bounds(b: sdk::Bounds) -> Aabb {
    aabb(b.min, b.max)
}

/// A posed mechanism's contents, copied out of `sdk::Pose` (which borrows the scene) into
/// owned data `CadaclysmPose::wrap` can hold past the call that made it -- the Rust SDK's
/// own eager copy (ruling 2 of the posing plan), read here rather than re-copied.
struct PoseData {
    ground: u32,
    unsolved: Vec<u32>,
    out_of_range: Vec<(u32, u32, f64)>,
    diagnostics: Vec<String>,
    transforms: Vec<[f64; 16]>,
}

fn pose_data(s: &sdk::Scene, p: &sdk::Pose<'_>) -> PoseData {
    let node_count = s.len() as u32;
    PoseData {
        ground: p.ground.index(),
        unsolved: p.unsolved.iter().map(|j| j.index()).collect(),
        out_of_range: p.out_of_range.iter().map(|(j, freedom, value)| (j.index(), *freedom, *value)).collect(),
        diagnostics: p.diagnostics.clone(),
        transforms: (0..node_count)
            .map(|i| p.raw_transform(s.node(i).expect("i < node_count")))
            .collect(),
    }
}

pub(crate) fn strings(items: impl IntoIterator<Item = impl AsRef<str>>) -> PackedStringArray {
    items.into_iter().map(|s| GString::from(s.as_ref())).collect()
}

fn value_kind(kind: sdk::ValueKind) -> &'static str {
    match kind {
        sdk::ValueKind::None => "none",
        sdk::ValueKind::Text => "text",
        sdk::ValueKind::Integer => "integer",
        sdk::ValueKind::Real => "real",
        sdk::ValueKind::Boolean => "boolean",
        sdk::ValueKind::List => "list",
        sdk::ValueKind::Reference => "reference",
    }
}

fn attribute(a: &sdk::Attribute) -> VarDictionary {
    let value = match &a.value {
        sdk::Value::None => Variant::nil(),
        sdk::Value::Text(text) => text.to_variant(),
        sdk::Value::Integer(v) => v.to_variant(),
        sdk::Value::Real(v) => v.to_variant(),
        sdk::Value::Boolean(v) => v.to_variant(),
    };
    dict(&[("name", a.name.as_str().to_variant()), ("kind", value_kind(a.kind).to_variant()), ("value", value.to_variant()), ("text", a.text().to_variant())])
}

fn face(f: &sdk::Face<'_>) -> VarDictionary {
    let loops: Array<PackedVector2Array> =
        f.loops.iter().map(|l| l.iter().map(|p| Vector2::new(p[0], p[1])).collect::<PackedVector2Array>()).collect();
    let quads = |rows: &[[f32; 4]]| rows.iter().map(|r| Vector4::new(r[0], r[1], r[2], r[3])).collect::<PackedVector4Array>();
    dict(&[("kind", (f.kind as i64).to_variant()), ("kind_name", f.kind_name().to_variant()), ("reversed", f.reversed.to_variant()), ("transposed", f.transposed.to_variant()), ("origin", vector3(f.origin).to_variant()), ("ax", vector3(f.ax).to_variant()), ("ay", vector3(f.ay).to_variant()), ("az", vector3(f.az).to_variant()), ("domain", Vector4::new(f.domain[0], f.domain[1], f.domain[2], f.domain[3]).to_variant()), ("scalars", Vector4::new(f.scalars[0], f.scalars[1], f.scalars[2], f.scalars[3]).to_variant()), ("loops", loops.to_variant()), ("profile", quads(f.profile).to_variant()), ("profile2", quads(f.profile2).to_variant()), ("nurbs", PackedFloat32Array::from(f.nurbs).to_variant())])
}

// ---- the FEM surface mesh's plain data ----------------------------------------------
//
// These five build what both FEM classes hand over -- this module's `CadaclysmFemMesh`
// and the kernel's `CadaclysmSolidFemMesh` -- and they take plain numbers rather than
// either library's records, so the two sides cannot drift in what they call a key or in
// which width a field comes over as. Nothing here borrows: a Godot array is always a copy.

/// Node positions as flat doubles, three a node. **Doubles, not a `PackedVector3Array`**:
/// a solver mesh is the one product here whose whole point is the f64 the library
/// computed, and Godot's `Vector3` holds floats -- the same reason the kernel's
/// `raw_points` and `CadaclysmNode.raw_transform` exist.
pub(crate) fn fem_nodes(points: &[[f64; 3]]) -> PackedFloat64Array {
    points.iter().flatten().copied().collect()
}

/// Node indices: a count or an index, never the `NONE` sentinel, so an int32 holds them
/// as `CadaclysmMesh.indices` does.
pub(crate) fn fem_indices(values: &[u32]) -> PackedInt32Array {
    values.iter().map(|&i| i as i32).collect()
}

/// Three node indices a triangle, flattened as `CadaclysmMesh.indices` is -- and **not**
/// wound round for Godot: these are the library's own triangles for a solver to read, not
/// something to draw.
pub(crate) fn fem_triangles(triangles: &[[u32; 3]]) -> PackedInt32Array {
    triangles.iter().flatten().map(|&i| i as i32).collect()
}

/// A pair that may hold the `NONE` sentinel (4294967295) -- an edge's `faces` or `ends`.
/// **Int64, not Int32**: the sentinel does not fit an int32, where it would read as -1.
fn fem_pair(pair: (u32, u32)) -> PackedInt64Array {
    PackedInt64Array::from(&[i64::from(pair.0), i64::from(pair.1)][..])
}

/// One census row, `(a, b, brep_edge)`: two node indices and the B-rep edge both lie on,
/// or `NONE`. Int64 for the sentinel, as `fem_pair` is.
pub(crate) fn fem_census(rows: &[(u32, u32, u32)]) -> Array<PackedInt64Array> {
    rows.iter().map(|&(a, b, edge)| PackedInt64Array::from(&[i64::from(a), i64::from(b), i64::from(edge)][..])).collect()
}

/// One crossing row, `(a, b)`: two triangle indices, `a < b`. `fem_census`'s shape with
/// no third field -- Int64 to match it, though neither number here is ever `NONE`.
pub(crate) fn fem_crossings(rows: &[(u32, u32)]) -> Array<PackedInt64Array> {
    rows.iter().map(|&(a, b)| PackedInt64Array::from(&[i64::from(a), i64::from(b)][..])).collect()
}

/// One B-rep edge of a FEM mesh, as a Dictionary: `id` (the **body's** own edge id),
/// `nodes`, `runs`, `faces`, `ends`, `closed`, `seam`.
pub(crate) fn fem_edge(id: u32, nodes: &[u32], runs: &[u32], faces: (u32, u32), ends: (u32, u32), closed: bool, seam: bool) -> VarDictionary {
    dict(&[
        ("id", i64::from(id).to_variant()),
        ("nodes", fem_indices(nodes).to_variant()),
        ("runs", fem_indices(runs).to_variant()),
        ("faces", fem_pair(faces).to_variant()),
        ("ends", fem_pair(ends).to_variant()),
        ("closed", closed.to_variant()),
        ("seam", seam.to_variant()),
    ])
}

/// One B-rep vertex of a FEM mesh, as a Dictionary: `node` (the mesh node there, or
/// `NONE`), `point` (three doubles, in the same space as the nodes) and `has_position`,
/// without which `point` is a meaningless zero rather than the origin.
pub(crate) fn fem_vertex(node: u32, point: [f64; 3], has_position: bool) -> VarDictionary {
    dict(&[
        ("node", i64::from(node).to_variant()),
        ("point", PackedFloat64Array::from(&point[..]).to_variant()),
        ("has_position", has_position.to_variant()),
    ])
}

pub(crate) fn manifold(m: sdk::Manifold) -> VarDictionary {
    dict(&[("faces", (m.faces as i64).to_variant()), ("edges", (m.edges as i64).to_variant()), ("vertices", (m.vertices as i64).to_variant()), ("boundary_edges", (m.boundary_edges as i64).to_variant()), ("non_manifold_edges", (m.non_manifold_edges as i64).to_variant()), ("non_manifold_vertices", (m.non_manifold_vertices as i64).to_variant()), ("is_manifold", m.is_manifold.to_variant()), ("is_closed", m.is_closed.to_variant())])
}

// ---- health and healing (shared by both libraries, as `manifold` is) ------------------

/// `health`'s and `heal`'s tolerance from GDScript's `float`: anything not finite and
/// positive (the default 0, a negative, NaN, INF) is the library's default, passed as NaN.
pub(crate) fn heal_tolerance(tolerance: f64) -> Option<f64> {
    (tolerance.is_finite() && tolerance > 0.0).then_some(tolerance)
}

/// An id that may be none, as GDScript's `int`: -1 for none, as `CadaclysmClosest` gives it.
fn id_or_none(id: Option<u32>) -> i64 {
    id.map_or(-1, i64::from)
}

fn free_edge(e: &sdk::FreeEdge) -> VarDictionary {
    dict(&[
        ("trim", i64::from(e.trim).to_variant()),
        ("edge", id_or_none(e.edge).to_variant()),
        ("face", i64::from(e.face).to_variant()),
        ("wire", i64::from(e.wire).to_variant()),
        ("partner", id_or_none(e.partner).to_variant()),
        ("shared_ends", i64::from(e.shared_ends).to_variant()),
        ("length", e.length.to_variant()),
        ("gap", e.gap.to_variant()),
    ])
}

fn free_wire(w: &sdk::FreeWire) -> VarDictionary {
    dict(&[
        ("first", i64::from(w.first).to_variant()),
        ("count", i64::from(w.count).to_variant()),
        ("closed", w.closed.to_variant()),
        ("length", w.length.to_variant()),
        ("widest_gap", w.widest_gap.to_variant()),
    ])
}

fn small_feature(s: &sdk::SmallFeature) -> VarDictionary {
    dict(&[("kind", gs(&s.kind).to_variant()), ("index", i64::from(s.index).to_variant()), ("size", s.size.to_variant())])
}

fn cracks(c: &sdk::Cracks) -> VarDictionary {
    dict(&[
        ("watertight", c.watertight.to_variant()),
        ("open", i64::from(c.open).to_variant()),
        ("folded", i64::from(c.folded).to_variant()),
        ("crossings", i64::from(c.crossings).to_variant()),
        ("edges", c.edges.iter().map(|&e| i64::from(e)).collect::<PackedInt64Array>().to_variant()),
    ])
}

fn rows<T>(items: &[T], f: impl Fn(&T) -> VarDictionary) -> Variant {
    items.iter().map(f).collect::<Array<VarDictionary>>().to_variant()
}

/// A health report as a Dictionary: the `HealthReport` fields as keys, its rows as arrays of
/// Dictionaries, `cracks` a Dictionary or `null`.
pub(crate) fn health_report(r: &sdk::HealthReport) -> VarDictionary {
    dict(&[
        ("tolerance", r.tolerance.to_variant()),
        ("rounding", r.rounding.to_variant()),
        ("extent", r.extent.to_variant()),
        ("free_edges", rows(&r.free_edges, free_edge)),
        ("wires", rows(&r.wires, free_wire)),
        ("small", rows(&r.small, small_feature)),
        ("loose_edges", i64::from(r.loose_edges).to_variant()),
        ("worst_loose", r.worst_loose.to_variant()),
        ("sew_pairs", i64::from(r.sew_pairs).to_variant()),
        ("sew_refused", i64::from(r.sew_refused).to_variant()),
        ("sew_worst_gap", r.sew_worst_gap.to_variant()),
        ("cracks", r.cracks.as_ref().map_or(Variant::nil(), |c| cracks(c).to_variant())),
        ("worst_gap", r.worst_gap.to_variant()),
    ])
}

/// A heal report as a Dictionary: the `HealReport` fields as keys, `fixes` and `refused` as
/// arrays of Dictionaries (`{kind, index, size, moved}`, `{kind, index, why, figure}`).
pub(crate) fn heal_report(r: &sdk::HealReport) -> VarDictionary {
    let fix = |f: &sdk::HealFix| {
        dict(&[("kind", gs(&f.kind).to_variant()), ("index", i64::from(f.index).to_variant()), ("size", f.size.to_variant()), ("moved", f.moved.to_variant())])
    };
    let refusal = |f: &sdk::HealRefusal| {
        dict(&[("kind", gs(&f.kind).to_variant()), ("index", i64::from(f.index).to_variant()), ("why", gs(&f.why).to_variant()), ("figure", f.figure.to_variant())])
    };
    dict(&[
        ("tolerance", r.tolerance.to_variant()),
        ("moved", r.moved.to_variant()),
        ("guarded", r.guarded.to_variant()),
        ("fixes", rows(&r.fixes, fix)),
        ("refused", rows(&r.refused, refusal)),
        ("small_before", i64::from(r.small_before).to_variant()),
        ("small_after", i64::from(r.small_after).to_variant()),
        ("free_before", i64::from(r.free_before).to_variant()),
        ("free_after", i64::from(r.free_after).to_variant()),
        ("closed_before", r.closed_before.to_variant()),
        ("closed_after", r.closed_after.to_variant()),
        ("nonmanifold_before", i64::from(r.nonmanifold_before).to_variant()),
        ("nonmanifold_after", i64::from(r.nonmanifold_after).to_variant()),
    ])
}

/// `heal`'s three switches as the SDK's `HealKinds`.
pub(crate) fn heal_kinds(edges: bool, faces: bool, holes: bool) -> sdk::HealKinds {
    sdk::HealKinds { edges, faces, holes }
}

/// `{body, report}`: what `heal` returns, `body` the new brep or solid.
pub(crate) fn healed_pair(body: Variant, report: &sdk::HealReport) -> VarDictionary {
    dict(&[("body", body), ("report", heal_report(report).to_variant())])
}

// ---- canonical recognition (shared by both libraries, as healing is) ------------------

/// A recognition report as a Dictionary: the `RecognizeReport` fields as keys, `faces`,
/// `refused` and `edges` as arrays of Dictionaries (`{face, kind, deviation}`, `{face, why,
/// closest}`, `{edge, kind, deviation}`), `closest` `NAN` for none (Godot has no null number).
pub(crate) fn recognize_report(r: &sdk::RecognizeReport) -> VarDictionary {
    let face = |f: &sdk::RecognizedFace| {
        dict(&[("face", i64::from(f.face).to_variant()), ("kind", gs(&f.kind).to_variant()), ("deviation", f.deviation.to_variant())])
    };
    let refusal = |f: &sdk::RecognizeRefusal| {
        dict(&[("face", i64::from(f.face).to_variant()), ("why", gs(&f.why).to_variant()), ("closest", f.closest.unwrap_or(f64::NAN).to_variant())])
    };
    let edge = |e: &sdk::RecognizedEdge| {
        dict(&[("edge", i64::from(e.edge).to_variant()), ("kind", gs(&e.kind).to_variant()), ("deviation", e.deviation.to_variant())])
    };
    dict(&[
        ("tolerance", r.tolerance.to_variant()),
        ("faces", rows(&r.faces, face)),
        ("refused", rows(&r.refused, refusal)),
        ("edges", rows(&r.edges, edge)),
        ("edges_left", i64::from(r.edges_left).to_variant()),
        ("worst_face", r.worst_face.to_variant()),
        ("worst_edge", r.worst_edge.to_variant()),
    ])
}

/// `{body, report}`: what `recognize` returns, `body` the new brep or solid.
pub(crate) fn recognized_pair(body: Variant, report: &sdk::RecognizeReport) -> VarDictionary {
    dict(&[("body", body), ("report", recognize_report(report).to_variant())])
}

/// An edge id for `edge_tolerance` from GDScript's `int`, refused outside 0 to 4294967295.
pub(crate) fn edge_id(edge: i64) -> Option<u32> {
    match u32::try_from(edge) {
        Ok(e) => Some(e),
        Err(_) => fail(format!("edge_tolerance: no edge {edge}")),
    }
}

// ---- options -----------------------------------------------------------------------

/// `CadaclysmScene.open`'s options dictionary as the SDK's `OpenOptions`.
///
/// `convention` defaults to `"y-up"` -- Y up, right-handed, metres, which is Godot's
/// own space -- where every other wrapper defaults to `"native"`: here a file opened
/// with no options should simply draw.
fn open_options(options: &VarDictionary) -> Option<sdk::OpenOptions> {
    let mut known = vec!["convention", "uv_world", "colors", "schema", "source_metres_per_unit", "name", "lightmap_resolution", "recognize_tolerance", "heal"];
    known.sort_unstable();
    for key in options.keys_array().iter_shared() {
        let key = key.to_string();
        if known.binary_search(&key.as_str()).is_err() {
            return fail(format!("no open option called {key:?}: {}", known.join(", ")));
        }
    }
    let convention = match options.get("convention") {
        Some(value) if value.get_type() == VariantType::INT => value.to::<i64>() as u32,
        Some(value) => ok(sdk::Convention::parse(&value.to_string()))?,
        None => sdk::Convention::YUp as u32,
    };
    let flag = |name: &str| options.get(name).is_some_and(|v| v.booleanize());
    let convention = convention | if flag("uv_world") { sdk::UV_WORLD } else { 0 };
    let mut opened = sdk::OpenOptions::new().convention(convention).colors(flag("colors"));
    if let Some(schema) = options.get("schema") {
        opened = opened.schema(os_path(&GString::from(&schema.to_string())));
    }
    if let Some(metres) = options.get("source_metres_per_unit") {
        opened = opened.source_metres_per_unit(ok(number(&metres, "source_metres_per_unit"))?);
    }
    if let Some(name) = options.get("name") {
        opened = opened.name(name.to_string());
    }
    if let Some(texels) = options.get("lightmap_resolution") {
        let texels = ok(number(&texels, "lightmap_resolution"))?;
        if texels.fract() != 0.0 || !(0.0..=f64::from(u32::MAX)).contains(&texels) {
            return fail(format!("lightmap_resolution: expected a whole number from 0 to 4294967295, not {texels}"));
        }
        opened = opened.lightmap_resolution(texels as u32);
    }
    if let Some(tolerance) = options.get("recognize_tolerance") {
        // Not range-checked here: the library refuses a negative, NaN or infinite tolerance by name.
        opened = opened.recognize_tolerance(ok(number(&tolerance, "recognize_tolerance"))?);
    }
    if let Some(steps) = options.get("heal") {
        // A String of JSON steps as it is; an Array or a Dictionary written as JSON first. The
        // library parses them and refuses an unknown operator or parameter by step.
        let text = if steps.is_nil() { String::new() } else { crate::blacksmith::json_steps(&steps, "heal")? };
        if !text.is_empty() {
            opened = opened.heal(Some(&text));
        }
    }
    Some(opened)
}

/// A number an option may give: gdext's `Variant::to::<f64>()` refuses an INT Variant
/// outright (`FromGodot::from_variant() failed -- cannot convert from INT to FLOAT`), so
/// every numeric option is read through this instead of `to::<f64>()` directly.
fn number(v: &Variant, key: &str) -> Result<f64, String> {
    match v.get_type() {
        VariantType::INT => Ok(v.to::<i64>() as f64),
        VariantType::FLOAT => Ok(v.to::<f64>()),
        _ => Err(format!("{key}: expected a number, not {v}")),
    }
}

/// A colour a `svg_text`/`svg` option may give: a `Color`, `"#rgb"`/`"#rrggbb"`/a CSS
/// colour name, or an already packed `0xRRGGBB` int, as
/// `CadaclysmSvgOptions.stroke`/`background` want it.
fn packed_colour(v: &Variant, what: &str) -> Option<u32> {
    match v.get_type() {
        VariantType::COLOR => {
            let c = v.to::<Color>();
            let byte = |x: f32| (x.clamp(0.0, 1.0) * 255.0).round() as u32;
            Some((byte(c.r) << 16) | (byte(c.g) << 8) | byte(c.b))
        }
        VariantType::INT => Some(v.to::<i64>() as u32),
        VariantType::STRING | VariantType::STRING_NAME => {
            let text = v.to_string();
            match sdk::packed(&text) {
                Ok(value) => Some(value),
                // sdk::packed's own error already starts with "colour: ..."; don't double it.
                Err(_) => fail(format!("{what}: a colour is \"#rgb\", \"#rrggbb\" or a CSS colour name, not '{text}'")),
            }
        }
        _ => fail(format!("{what}: colour must be '#rrggbb', a CSS colour name or a Color")),
    }
}

/// `svg_text`/`svg`'s options dictionary as the SDK's `SvgOptions`: `view` through the
/// viewer's own table, `az`/`el` over it, `up` left `None` to keep the scene's (or, for
/// a kernel solid, always `"z"`) own default -- `Scene::svg_text`/`Node::svg_text` and
/// `blacksmith::Solid::svg_text` apply that fallback themselves, so this never guesses
/// it. See `CadaclysmScene.svg_text_with`'s doc for every key.
pub(crate) fn svg_options(options: &VarDictionary) -> Option<sdk::SvgOptions> {
    let mut known =
        vec![
            "view",
            "az",
            "el",
            "up",
            "fov",
            "size",
            "margin",
            "tolerance",
            "stroke",
            "width",
            "background",
            "edges",
            "curves",
            "isocurves",
            "polylines",
            "silhouettes",
            "hidden",
        ];
    known.sort_unstable();
    for key in options.keys_array().iter_shared() {
        let key = key.to_string();
        if known.binary_search(&key.as_str()).is_err() {
            return fail(format!("no svg option called {key:?}: {}", known.join(", ")));
        }
    }
    let mut opts = sdk::SvgOptions::default();
    if let Some(view) = options.get("view") {
        opts.view = match view.to_string().as_str() {
            "front" => sdk::SvgView::Front,
            "back" => sdk::SvgView::Back,
            "left" => sdk::SvgView::Left,
            "right" => sdk::SvgView::Right,
            "top" => sdk::SvgView::Top,
            "bottom" => sdk::SvgView::Bottom,
            "iso" => sdk::SvgView::Iso,
            other => return fail(format!("no view called {other:?}: front, back, left, right, top, bottom, iso")),
        };
    }
    if let Some(az) = options.get("az") {
        opts.azimuth = Some(ok(number(&az, "az"))?);
    }
    if let Some(el) = options.get("el") {
        opts.elevation = Some(ok(number(&el, "el"))?);
    }
    if let Some(up) = options.get("up") {
        opts.up = match up.to_string().to_lowercase().as_str() {
            "y" => Some(sdk::Up::Y),
            "z" => Some(sdk::Up::Z),
            other => return fail(format!("up must be 'y' or 'z', not {other:?}")),
        };
    }
    if let Some(fov) = options.get("fov") {
        opts.fov = ok(number(&fov, "fov"))?;
    }
    if let Some(size) = options.get("size") {
        let (width, height) = match size.get_type() {
            VariantType::VECTOR2 => {
                let v = size.to::<Vector2>();
                (v.x as f64, v.y as f64)
            }
            VariantType::VECTOR2I => {
                let v = size.to::<Vector2i>();
                (v.x as f64, v.y as f64)
            }
            VariantType::ARRAY => {
                let items: Vec<Variant> = size.try_to::<AnyArray>().ok()?.iter_shared().collect();
                if items.len() != 2 {
                    return fail("size: expected [width, height]");
                }
                (ok(number(&items[0], "size"))?, ok(number(&items[1], "size"))?)
            }
            _ => return fail("size: expected a Vector2 or [width, height]"),
        };
        opts.width = width;
        opts.height = height;
    }
    if let Some(margin) = options.get("margin") {
        opts.margin = ok(number(&margin, "margin"))?;
    }
    if let Some(tolerance) = options.get("tolerance") {
        opts.tolerance = ok(number(&tolerance, "tolerance"))?;
    }
    if let Some(stroke) = options.get("stroke") {
        opts.stroke = packed_colour(&stroke, "stroke")?.into();
    }
    if let Some(width) = options.get("width") {
        opts.stroke_width = ok(number(&width, "width"))?;
    }
    if let Some(background) = options.get("background") {
        opts.background = Some(packed_colour(&background, "background")?.into());
    }
    let flag = |name: &str, default: bool| options.get(name).map(|v| v.booleanize()).unwrap_or(default);
    opts.edges = flag("edges", true);
    opts.curves = flag("curves", false);
    opts.isocurves = flag("isocurves", false);
    opts.polylines = flag("polylines", false);
    // `hidden`: "" (or left out) draws every line; "removed" only what is seen, the solids
    // hiding one another; "dashed" adds the hidden lines, dashed. Kernel drawings only: the
    // reader's refuse it.
    if let Some(hidden) = options.get("hidden") {
        opts.hidden = match hidden.to_string().as_str() {
            "" => sdk::SvgHidden::All,
            "removed" => sdk::SvgHidden::Removed,
            "dashed" => sdk::SvgHidden::Dashed,
            other => return fail(format!("hidden must be \"\", \"removed\" or \"dashed\", not {other:?}")),
        };
    }
    // On by default, as the library is: a sphere's and a torus's only curves are their
    // seams, which are not edges of the body and are never drawn, so without the
    // outline those two draw a blank page.
    opts.silhouettes = flag("silhouettes", true);
    Some(opts)
}

// ---- Cadaclysm ---------------------------------------------------------------------

/// The reader library itself: its version, its license, what it writes, and the last
/// error any cadaclysm call reported.
#[derive(GodotClass)]
#[class(no_init, base = Object)]
pub struct Cadaclysm;

#[godot_api]
impl Cadaclysm {
    /// Why the last cadaclysm call that failed failed; `""` after a call that worked.
    #[func]
    fn last_error() -> GString {
        gs(crate::last_error())
    }

    /// Load the reader from `path` before anything else uses it. Without this, it is
    /// found beside the extension, then where `CADACLYSM_LIBRARY` points.
    #[func]
    fn load(path: GString) -> bool {
        ok(sdk::load(os_path(&path))).is_some()
    }

    /// Where the reader was loaded from, or would be.
    #[func]
    fn library_path() -> GString {
        gs(ok(sdk::library_path()).map(|p| p.display().to_string()).unwrap_or_default())
    }

    #[func]
    fn version() -> GString {
        gs(ok(sdk::version()).unwrap_or_default())
    }

    #[func]
    fn build_date() -> GString {
        gs(ok(sdk::build_date()).unwrap_or_default())
    }

    /// Install a license: the license file's text, or its path.
    #[func]
    fn license(text_or_path: GString) -> bool {
        let text = text_or_path.to_string();
        let given = if text.starts_with("res://") || text.starts_with("user://") { os_path(&text_or_path) } else { text };
        ok(sdk::license(given)).is_some()
    }

    #[func]
    fn license_info() -> GString {
        gs(ok(sdk::license_info()).unwrap_or_default())
    }

    #[func]
    fn license_notice_count() -> i64 {
        ok(sdk::license_notice_count()).unwrap_or_default() as i64
    }

    /// Every format `CadaclysmNode.save_mesh` and `CadaclysmScene.save` write, as
    /// `{name, extension}` dictionaries.
    #[func]
    fn mesh_formats() -> Array<VarDictionary> {
        ok(sdk::mesh_formats())
            .unwrap_or_default()
            .iter()
            .map(|f| dict(&[("name", f.name.as_str().to_variant()), ("extension", f.extension.as_str().to_variant())]))
            .collect()
    }

    /// The schema a STEP or IFC file declares in its header; `""` for none.
    #[func]
    fn declared_schema(path: GString) -> GString {
        gs(ok(sdk::declared_schema(os_path(&path))).unwrap_or_default())
    }

    /// A convention's name (`"y-up"`, `"unreal+file-units"`...) as the number the
    /// library takes; -1 for a name it does not know.
    #[func]
    fn convention(name: GString) -> i64 {
        ok(sdk::Convention::parse(&name.to_string())).map_or(-1, i64::from)
    }
}

// ---- CadaclysmScene ----------------------------------------------------------------------

/// An open CAD file: its tree of nodes, and the placements that draw it.
///
/// ```gdscript
/// var scene := CadaclysmScene.open("res://part.step")
/// add_child(scene.instantiate())      # every body, as MeshInstance3D nodes
/// for node in scene.walk():
///     print("  ".repeat(node.depth), node.label)
/// ```
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmScene {
    pub(crate) shared: Shared,
    path: String,
    #[var(rename = path, get = get_path, no_set)]
    path_: PhantomVar<GString>,
    #[var(get = get_closed, no_set)]
    closed: PhantomVar<bool>,
    #[var(get = get_version, no_set)]
    version: PhantomVar<GString>,
    #[var(get = get_schema, no_set)]
    schema: PhantomVar<GString>,
    #[var(get = get_schema_read, no_set)]
    schema_read: PhantomVar<GString>,
    #[var(get = get_substituted, no_set)]
    substituted: PhantomVar<bool>,
    #[var(get = get_convention, no_set)]
    convention: PhantomVar<i64>,
    #[var(get = get_metres_per_unit, no_set)]
    metres_per_unit: PhantomVar<f64>,
    #[var(get = get_tolerances, no_set)]
    tolerances: PhantomVar<VarDictionary>,
    #[var(get = get_bounds, no_set)]
    bounds: PhantomVar<Aabb>,
    #[var(get = get_surface_matrix, no_set)]
    surface_matrix: PhantomVar<Transform3D>,
    #[var(get = get_diagnostics, no_set)]
    diagnostics: PhantomVar<PackedStringArray>,
    #[var(get = get_diagnostic_entries, no_set)]
    diagnostic_entries: PhantomVar<Array<Gd<crate::blacksmith::CadaclysmDiagnostic>>>,
    #[var(get = get_source_name, no_set)]
    source_name: PhantomVar<GString>,
    #[var(get = get_node_count, no_set)]
    node_count: PhantomVar<i64>,
    #[var(get = get_nodes, no_set)]
    nodes: PhantomVar<Array<Gd<CadaclysmNode>>>,
    #[var(get = get_roots, no_set)]
    roots: PhantomVar<Array<Gd<CadaclysmNode>>>,
    #[var(get = get_placements, no_set)]
    placements: PhantomVar<Array<Gd<CadaclysmPlacement>>>,
    #[var(get = get_links, no_set)]
    links: PhantomVar<Array<Gd<CadaclysmLink>>>,
    #[var(get = get_joints, no_set)]
    joints: PhantomVar<Array<Gd<CadaclysmJoint>>>,
    #[var(get = get_states, no_set)]
    states: PhantomVar<Array<Gd<CadaclysmState>>>,
    #[var(get = get_sequences, no_set)]
    sequences: PhantomVar<Array<Gd<CadaclysmSequence>>>,
    #[var(get = get_schedules, no_set)]
    schedules: PhantomVar<Array<Gd<CadaclysmWorkSchedule>>>,
    #[var(get = get_calendars, no_set)]
    calendars: PhantomVar<Array<Gd<CadaclysmWorkCalendar>>>,
    #[var(get = get_pmi, no_set)]
    pmi: PhantomVar<Array<Gd<CadaclysmPmi>>>,
    #[var(get = get_pmi_views, no_set)]
    pmi_views: PhantomVar<Array<Gd<CadaclysmPmiView>>>,
    #[var(get = get_base, no_set)]
    base: PhantomVar<Option<Gd<CadaclysmLink>>>,
    #[var(get = get_realized, no_set)]
    realized: PhantomVar<i64>,
    #[var(get = get_realize_total, no_set)]
    realize_total: PhantomVar<i64>,
}

impl CadaclysmScene {
    pub(crate) fn wrap(scene: sdk::Scene) -> Gd<CadaclysmScene> {
        let path = scene.path().display().to_string();
        Gd::from_object(CadaclysmScene {
            shared: Rc::new(RefCell::new(Some(scene))),
            path,
            path_: PhantomVar::default(),
            closed: PhantomVar::default(),
            version: PhantomVar::default(),
            schema: PhantomVar::default(),
            schema_read: PhantomVar::default(),
            substituted: PhantomVar::default(),
            convention: PhantomVar::default(),
            metres_per_unit: PhantomVar::default(),
            tolerances: PhantomVar::default(),
            bounds: PhantomVar::default(),
            surface_matrix: PhantomVar::default(),
            diagnostics: PhantomVar::default(),
            diagnostic_entries: PhantomVar::default(),
            source_name: PhantomVar::default(),
            node_count: PhantomVar::default(),
            nodes: PhantomVar::default(),
            roots: PhantomVar::default(),
            placements: PhantomVar::default(),
            links: PhantomVar::default(),
            joints: PhantomVar::default(),
            states: PhantomVar::default(),
            sequences: PhantomVar::default(),
            schedules: PhantomVar::default(),
            calendars: PhantomVar::default(),
            pmi: PhantomVar::default(),
            pmi_views: PhantomVar::default(),
            base: PhantomVar::default(),
            realized: PhantomVar::default(),
            realize_total: PhantomVar::default(),
        })
    }

    fn node_gd(&self, index: u32) -> Gd<CadaclysmNode> {
        CadaclysmNode::wrap(self.shared.clone(), index)
    }

    fn node_list(&self, f: impl FnOnce(&sdk::Scene) -> Vec<u32>) -> Array<Gd<CadaclysmNode>> {
        with_scene(&self.shared, f).unwrap_or_default().into_iter().map(|i| self.node_gd(i)).collect()
    }
}

#[godot_api]
impl CadaclysmScene {
    /// Open a CAD file: STEP, IGES, IFC, Rhino 3dm, ACIS SAT, Parasolid, OCCT BREP, OpenSCAD, or a
    /// `.zip`, `.stpZ` or `.gz` (`part.step.gz`) holding one, read Y up in metres (Godot's own space). `res://` and
    /// `user://` paths work, in the editor and in an exported game alike.
    ///
    /// Returns `null` on failure; `Cadaclysm.last_error()` says why.
    #[func]
    fn open(path: GString) -> Option<Gd<CadaclysmScene>> {
        Self::open_with(path, VarDictionary::new())
    }

    /// `open`, with options: `convention` (`"y-up"`, the default and Godot's own space; `"native"`,
    /// `"unity"`, `"unreal"`, `"blender"`, with `"+file-units"` to keep the file's
    /// units), `uv_world` (world-scale UVs), `colors` (per-vertex colours for a body
    /// painted in more than one), `schema` (an extra EXPRESS `.exp`), and
    /// `source_metres_per_unit` for a format that states no unit, and `lightmap_resolution` (a
    /// lightmap atlas that many texels on a side, 0 for none, read back as `CadaclysmNode.lightmap_uvs`),
    /// and `recognize_tolerance` (every `CadaclysmNode.brep` comes back recognized at that
    /// tolerance, as `CadaclysmBrep.recognize` would; 0 or absent for off, 1e-6 the usual ask),
    /// and `heal` (every `CadaclysmNode.brep` comes back through that healing pipeline, the
    /// steps `CadaclysmSolid.process` takes -- JSON text, or an Array or Dictionary written as
    /// JSON -- after `recognize_tolerance`'s recognition where both are given; absent or `""`
    /// for off; an unknown operator or parameter makes the open fail, naming the step).
    #[func]
    fn open_with(path: GString, options: VarDictionary) -> Option<Gd<CadaclysmScene>> {
        let opened = open_options(&options)?;
        let file = os_path(&path);
        if !std::path::Path::new(&file).exists() && FileAccess::file_exists(&path) {
            // Inside an exported game's pack: no file on disk, so read it through Godot.
            let bytes = FileAccess::get_file_as_bytes(&path);
            let text = path.to_string();
            let format = text.rsplit('.').next().unwrap_or_default().to_string();
            let name = text.rsplit('/').next().unwrap_or_default().to_string();
            let opened = if options.contains_key("name") { opened } else { opened.name(name) };
            return ok(opened.open_memory(bytes.as_slice(), &format)).map(CadaclysmScene::wrap);
        }
        ok(opened.open(file)).map(CadaclysmScene::wrap)
    }

    /// Open a CAD file already in memory. `format` names its kind as an extension
    /// would: `"step"`, `"ifc"`, `"3dm"`, `"zip"`... `options` as `open`'s, plus `name`,
    /// the path the scene reports.
    #[func]
    fn open_bytes(data: PackedByteArray, format: GString, options: VarDictionary) -> Option<Gd<CadaclysmScene>> {
        let opened = open_options(&options)?;
        ok(opened.open_memory(data.as_slice(), &format.to_string())).map(CadaclysmScene::wrap)
    }

    /// Free the scene now rather than when the last reference goes. Its nodes,
    /// placements and meshes stop working; `ArrayMesh`es built from them do not.
    #[func]
    fn close(&mut self) {
        self.shared.borrow_mut().take();
    }

    #[func]
    fn get_closed(&self) -> bool {
        self.shared.borrow().is_none()
    }

    #[func]
    fn get_path(&self) -> GString {
        gs(&self.path)
    }

    /// The library's version (the scene's reader).
    #[func]
    fn get_version(&self) -> GString {
        gs(with_scene(&self.shared, |s| s.version()).unwrap_or_default())
    }

    /// The schema the file says it speaks.
    #[func]
    fn get_schema(&self) -> GString {
        gs(with_scene(&self.shared, |s| s.schema()).unwrap_or_default())
    }

    /// The schema it was read with.
    #[func]
    fn get_schema_read(&self) -> GString {
        gs(with_scene(&self.shared, |s| s.schema_read()).unwrap_or_default())
    }

    /// Whether the file was read with a schema other than the one it names.
    #[func]
    fn get_substituted(&self) -> bool {
        with_scene(&self.shared, |s| s.substituted()).unwrap_or_default()
    }

    #[func]
    fn get_convention(&self) -> i64 {
        with_scene(&self.shared, |s| s.convention() as i64).unwrap_or_default()
    }

    /// What one of the file's own units is worth in metres.
    #[func]
    fn get_metres_per_unit(&self) -> f64 {
        with_scene(&self.shared, |s| s.metres_per_unit()).unwrap_or_default()
    }

    /// What the file declares about its own precision, as a Dictionary: `absolute`, in the
    /// file's own unit (beside `metres_per_unit`, whatever convention the scene was opened into),
    /// and `angular`, in radians, each `NAN` where the file did not say (Godot has no null
    /// number) -- a 3dm's units and tolerances, STEP's uncertainty, SAT's `resabs`, IGES's
    /// resolution; other formats declare nothing. Each body read from the file carries a copy,
    /// which the kernel's verbs given a tolerance of 0 work from.
    #[func]
    fn get_tolerances(&self) -> VarDictionary {
        with_scene(&self.shared, |s| tolerances_dict(s.tolerances())).unwrap_or_default()
    }

    /// The box around every placement, in the convention's space.
    #[func]
    fn get_bounds(&self) -> Aabb {
        with_scene(&self.shared, |s| bounds(s.bounds())).unwrap_or_default()
    }

    /// What the library applied to the file's coordinates to reach the convention.
    #[func]
    fn get_surface_matrix(&self) -> Transform3D {
        with_scene(&self.shared, |s| {
            let rows = s.surface_matrix();
            let mut m = [0.0; 16];
            for (r, row) in rows.iter().enumerate() {
                for (c, v) in row.iter().enumerate() {
                    m[4 * c + r] = *v;
                }
            }
            transform(m)
        })
        .unwrap_or(Transform3D::IDENTITY)
    }

    /// What the reader noticed and worked around.
    #[func]
    fn get_diagnostics(&self) -> PackedStringArray {
        with_scene(&self.shared, |s| strings(s.diagnostics())).unwrap_or_default()
    }

    /// `diagnostics` structured: one `CadaclysmDiagnostic` per line, in order, its `message`
    /// the line unchanged. The readers write prose, so `level` (`"info"` or `"warning"`) and
    /// `code` (`"assumed_unit"`, `"unread"`, `"dropped"`, `"unbuilt"`, `"schema"`,
    /// `"assumed"` or `"note"`) are read off its words; `faces`, `edges` and `nodes` are empty.
    #[func]
    fn get_diagnostic_entries(&self) -> Array<Gd<crate::blacksmith::CadaclysmDiagnostic>> {
        with_scene(&self.shared, |s| ok(s.diagnostic_entries()))
            .flatten()
            .map(crate::blacksmith::CadaclysmDiagnostic::list)
            .unwrap_or_default()
    }

    /// The member a `.zip` was opened from; `""` otherwise.
    #[func]
    fn get_source_name(&self) -> GString {
        gs(with_scene(&self.shared, |s| s.source_name().unwrap_or_default()).unwrap_or_default())
    }

    #[func]
    fn get_node_count(&self) -> i64 {
        with_scene(&self.shared, |s| s.len() as i64).unwrap_or_default()
    }

    /// Node `index` (from zero), or `null`.
    #[func]
    fn node(&self, index: i64) -> Option<Gd<CadaclysmNode>> {
        let count = self.get_node_count();
        if index < 0 || index >= count {
            return fail(format!("no node {index}: the scene has {count}"));
        }
        Some(self.node_gd(index as u32))
    }

    /// Every node, in the file's order.
    #[func]
    fn get_nodes(&self) -> Array<Gd<CadaclysmNode>> {
        self.node_list(|s| s.iter().map(|n| n.index()).collect())
    }

    /// The nodes at the top of the tree.
    #[func]
    fn get_roots(&self) -> Array<Gd<CadaclysmNode>> {
        self.node_list(|s| s.roots().iter().map(|n| n.index()).collect())
    }

    /// Every node, depth first from the roots: a tree view's rows, in order.
    #[func]
    fn walk(&self) -> Array<Gd<CadaclysmNode>> {
        self.node_list(|s| s.walk().map(|n| n.index()).collect())
    }

    /// The nodes a filter picks: `kind = 'IfcWall' AND visible`, `name LIKE 'Bolt%'`...
    #[func]
    fn query(&self, filter: GString) -> Array<Gd<CadaclysmNode>> {
        let found = with_scene(&self.shared, |s| ok(s.query(&filter.to_string()))).flatten();
        found.unwrap_or_default().into_iter().map(|i| self.node_gd(i)).collect()
    }

    /// Every drawing of every body: iterate these to draw, the nodes to build a tree.
    #[func]
    fn get_placements(&self) -> Array<Gd<CadaclysmPlacement>> {
        let count = with_scene(&self.shared, |s| s.placements().len()).unwrap_or_default();
        (0..count as u32).map(|i| CadaclysmPlacement::wrap(self.shared.clone(), i)).collect()
    }

    /// The file's mechanism, as rigid bodies. Empty where the file names no kinematic
    /// links.
    #[func]
    fn get_links(&self) -> Array<Gd<CadaclysmLink>> {
        let count = with_scene(&self.shared, |s| s.links().len()).unwrap_or_default();
        (0..count as u32).map(|i| CadaclysmLink::wrap(self.shared.clone(), i)).collect()
    }

    /// The file's mechanism, as connections between links. Empty where the file names
    /// no kinematic joints.
    #[func]
    fn get_joints(&self) -> Array<Gd<CadaclysmJoint>> {
        let count = with_scene(&self.shared, |s| s.joints().len()).unwrap_or_default();
        (0..count as u32).map(|i| CadaclysmJoint::wrap(self.shared.clone(), i)).collect()
    }

    /// The file's named mechanism states. Empty where the file names none.
    #[func]
    fn get_states(&self) -> Array<Gd<CadaclysmState>> {
        let raw = with_scene(&self.shared, |s| {
            s.states()
                .into_iter()
                .map(|st| (st.index, st.name, st.values.into_iter().map(|v| (v.joint.index(), v.values)).collect::<Vec<_>>()))
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
        raw.into_iter().map(|(index, name, values)| CadaclysmState::wrap(self.shared.clone(), index, name, values)).collect()
    }

    /// The file's motion sequences: each an `INTERPOLATED_CONFIGURATION_SEQUENCE`. Empty
    /// where the file records none.
    #[func]
    fn get_sequences(&self) -> Array<Gd<CadaclysmSequence>> {
        let raw = with_scene(&self.shared, |s| {
            s.sequences()
                .into_iter()
                .map(|q| {
                    let segments: Vec<(u32, f64, &'static str)> =
                        q.segments.iter().map(|g| (g.state.index, g.t, g.interpolation.name())).collect();
                    (q.index, q.name.clone(), q.closed, q.seconds_per_unit, segments)
                })
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
        raw.into_iter()
            .map(|(index, name, closed, seconds, segments)| CadaclysmSequence::wrap(self.shared.clone(), index, name, closed, seconds, segments))
            .collect()
    }

    /// The file's work schedules: each an `IfcWorkSchedule` and its tasks. Empty where
    /// the file records none.
    #[func]
    fn get_schedules(&self) -> Array<Gd<CadaclysmWorkSchedule>> {
        let count = with_scene(&self.shared, |s| s.schedules().len()).unwrap_or_default();
        (0..count as u32).map(|i| CadaclysmWorkSchedule::wrap(self.shared.clone(), i)).collect()
    }

    /// The file's work calendars: each an `IfcWorkCalendar`, when work happens. Empty where
    /// the file records none.
    #[func]
    fn get_calendars(&self) -> Array<Gd<CadaclysmWorkCalendar>> {
        let count = with_scene(&self.shared, |s| s.calendars().len()).unwrap_or_default();
        (0..count as u32).map(|i| CadaclysmWorkCalendar::wrap(self.shared.clone(), i)).collect()
    }

    /// The file's PMI -- datums, dimensions, geometric tolerances, notes and their drawn
    /// presentation -- in the reader's order, each a `CadaclysmPmi`; empty for a file that
    /// carries none.
    #[func]
    fn get_pmi(&self) -> Array<Gd<CadaclysmPmi>> {
        with_scene(&self.shared, |s| s.pmi())
            .unwrap_or_default()
            .into_iter()
            .map(CadaclysmPmi::wrap)
            .collect()
    }

    /// The file's saved views -- named cameras, each showing some of `pmi` -- in the file's
    /// order, each a `CadaclysmPmiView`; empty for a file that carries none.
    #[func]
    fn get_pmi_views(&self) -> Array<Gd<CadaclysmPmiView>> {
        with_scene(&self.shared, |s| s.pmi_views())
            .unwrap_or_default()
            .into_iter()
            .map(CadaclysmPmiView::wrap)
            .collect()
    }

    /// The link the file declares as the mechanism's base, or `null` when it declares
    /// none (the default ground is then the link on the most joints; see `pose`).
    #[func]
    fn get_base(&self) -> Option<Gd<CadaclysmLink>> {
        with_scene(&self.shared, |s| s.base().map(|l| l.index())).flatten().map(|i| CadaclysmLink::wrap(self.shared.clone(), i))
    }

    /// The mechanism posed by `values` -- one row per joint to set, each a
    /// `CadaclysmStateValue` naming the joint and giving one value per freedom of its
    /// pair, exactly what `CadaclysmState.values` holds, so `pose(state.values)` poses
    /// like `pose_state(state)` -- with `ground` (a `CadaclysmLink`, or `null` for the
    /// default ground) held fixed. Values outside a freedom's range are used as given
    /// and reported in the answer's `out_of_range`.
    ///
    /// `null` on a bad row (a joint given twice, one with the wrong number of values,
    /// ...) or a file with no mechanism; `Cadaclysm.last_error()` says why.
    #[func]
    fn pose(&self, values: Array<Gd<CadaclysmStateValue>>, ground: Option<Gd<CadaclysmLink>>) -> Option<Gd<CadaclysmPose>> {
        let rows: Vec<(u32, Vec<f64>)> = values.iter_shared().map(|v| { let b = v.bind(); (b.joint, b.values.clone()) }).collect();
        let ground_index = ground.map(|g| g.bind().index);
        let result = with_scene(&self.shared, |s| {
            let joints = s.joints();
            let mut state_values = Vec::with_capacity(rows.len());
            for (joint_index, row_values) in &rows {
                match joints.get(*joint_index as usize) {
                    Some(joint) => state_values.push(sdk::StateValue { joint: *joint, values: row_values.clone() }),
                    None => return Err(format!("no joint {joint_index}")),
                }
            }
            let ground_link = match ground_index {
                Some(i) => match s.links().get(i as usize) {
                    Some(link) => Some(*link),
                    None => return Err(format!("no link {i}")),
                },
                None => None,
            };
            s.pose(&state_values, ground_link).map(|p| pose_data(s, &p)).map_err(|e| e.to_string())
        });
        result.and_then(ok).map(|data| CadaclysmPose::wrap(self.shared.clone(), data))
    }

    /// The mechanism posed by `state`'s values, with `ground` held fixed as `pose`
    /// does. `null` as `pose` does.
    #[func]
    fn pose_state(&self, state: Gd<CadaclysmState>, ground: Option<Gd<CadaclysmLink>>) -> Option<Gd<CadaclysmPose>> {
        let state_index = state.bind().index;
        let ground_index = ground.map(|g| g.bind().index);
        let result = with_scene(&self.shared, |s| {
            let states = s.states();
            let Some(state) = states.get(state_index as usize) else { return Err(format!("no state {state_index}")) };
            let ground_link = match ground_index {
                Some(i) => match s.links().get(i as usize) {
                    Some(link) => Some(*link),
                    None => return Err(format!("no link {i}")),
                },
                None => None,
            };
            s.pose_state(state, ground_link).map(|p| pose_data(s, &p)).map_err(|e| e.to_string())
        });
        result.and_then(ok).map(|data| CadaclysmPose::wrap(self.shared.clone(), data))
    }

    /// Mesh every body now (in parallel inside the library) rather than one by one on
    /// first use. Returns how many were meshed.
    #[func]
    fn realize_all(&self) -> i64 {
        with_scene(&self.shared, |s| s.realize_all() as i64).unwrap_or_default()
    }

    #[func]
    fn get_realized(&self) -> i64 {
        with_scene(&self.shared, |s| s.realized() as i64).unwrap_or_default()
    }

    #[func]
    fn get_realize_total(&self) -> i64 {
        with_scene(&self.shared, |s| s.realize_total() as i64).unwrap_or_default()
    }

    /// Stop a `realize_all` running on another thread.
    #[func]
    fn cancel(&self) {
        with_scene(&self.shared, |s| s.cancel());
    }

    /// Write the whole scene: `"glb"`, `"gltf"`, `"obj"`, `"usda"`, `"3mf"`, `"ply"`... (see
    /// `Cadaclysm.mesh_formats()`).
    #[func]
    fn save(&self, path: GString, format: GString) -> bool {
        with_scene(&self.shared, |s| ok(s.save(os_path(&path), &format.to_string()))).flatten().is_some()
    }

    /// The scene as Godot nodes: a `Node3D` holding one `MeshInstance3D` per placement,
    /// the bodies that repeat sharing one `ArrayMesh`.
    ///
    /// Each `MeshInstance3D` carries its file node's index as metadata: `cadaclysm_node` (the
    /// node a click selects), `cadaclysm_geometry` and `cadaclysm_placement`.
    ///
    /// `instantiate_with`'s options: `edges` (true: each body's edges as a `lines` child), `edge_color`
    /// (a `Color`, or `"#rgb"`/`"#rrggbb"`/a CSS colour name read by the library's own parser),
    /// `material` (a `Material` for every body instead of the file's colours), and
    /// `tree` (true: nest the placements under `Node3D`s following the file's tree).
    #[func]
    fn instantiate(&self) -> Option<Gd<Node3D>> {
        self.instantiate_with(VarDictionary::new())
    }

    /// `instantiate`, with options: see there.
    #[func]
    fn instantiate_with(&self, options: VarDictionary) -> Option<Gd<Node3D>> {
        let options = meshes::BuildOptions::from_dictionary(&options)?;
        let name = std::path::Path::new(&self.path).file_stem().map(|s| s.to_string_lossy().into_owned());
        with_scene(&self.shared, |s| meshes::instantiate(s, name.as_deref().unwrap_or("CadaclysmScene"), &options))
    }

    /// Every edge and free curve seen from `view` (`"front"`, `"top"`, `"left"`,
    /// `"right"`, `"back"`, `"bottom"`) and flattened onto the page, for 2D drawing:
    /// `{segments: PackedVector2Array (pairs, for draw_multiline), lo: Vector2, hi:
    /// Vector2}`, with `y` down the screen.
    #[func]
    fn drawing(&self, view: GString) -> VarDictionary {
        with_scene(&self.shared, |s| crate::drawing::drawing(s, &view.to_string())).flatten().unwrap_or_default()
    }

    /// Every visible placement's wireframe as SVG text, from the camera the viewer's
    /// `"iso"` angle describes -- the library's own camera, not `drawing`/`instantiate`.
    /// `""` on a refused option; `Cadaclysm.last_error()` says why.
    #[func]
    fn svg_text(&self) -> GString {
        self.svg_text_with(VarDictionary::new())
    }

    /// `svg_text`, with options: `view` (`"front"` `"back"` `"left"` `"right"` `"top"`
    /// `"bottom"` `"iso"`, default `"iso"`), `az`, `el` (radians, over `view`'s), `up`
    /// (`"y"`/`"z"`, default from this scene's own convention), `fov` (radians; `0`,
    /// the default, is orthographic), `size` (a `Vector2` or `[width, height]`, `0` is
    /// `1000`), `margin` (fraction of the content's extent left each side, default
    /// `0.05`), `tolerance` (how far a written curve may stray, in page units, default
    /// `0.1`), `stroke` (a `Color`, `"#rrggbb"`, a CSS colour name or a packed int, default black),
    /// `width` (the stroke's, in page units, default `1`), `background` (as `stroke`,
    /// left out for none), `edges`, `curves`, `isocurves`, `polylines` (which line
    /// sets are drawn; edges alone by default).
    #[func]
    fn svg_text_with(&self, options: VarDictionary) -> GString {
        let Some(opts) = svg_options(&options) else { return GString::new() };
        gs(with_scene(&self.shared, |s| ok(s.svg_text(&opts))).flatten().unwrap_or_default())
    }

    /// `svg_text` written to `path` by the library itself.
    #[func]
    fn svg(&self, path: GString) -> bool {
        self.svg_with(path, VarDictionary::new())
    }

    /// `svg`, with options: see `svg_text_with`.
    #[func]
    fn svg_with(&self, path: GString, options: VarDictionary) -> bool {
        let Some(opts) = svg_options(&options) else { return false };
        with_scene(&self.shared, |s| ok(s.svg(os_path(&path), &opts))).flatten().is_some()
    }
}

// ---- CadaclysmNode -----------------------------------------------------------------------

/// One node of a scene's tree: an assembly, a part, a body, a layer, a storey...
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmNode {
    pub(crate) shared: Shared,
    pub(crate) index: u32,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(get = get_name, no_set)]
    name: PhantomVar<GString>,
    #[var(get = get_id, no_set)]
    id: PhantomVar<GString>,
    #[var(get = get_kind, no_set)]
    kind: PhantomVar<GString>,
    #[var(get = get_label, no_set)]
    label: PhantomVar<GString>,
    #[var(get = get_depth, no_set)]
    depth: PhantomVar<i64>,
    #[var(get = get_visible, no_set)]
    visible: PhantomVar<bool>,
    #[var(get = get_visible_now, no_set)]
    visible_now: PhantomVar<bool>,
    #[var(get = get_locked, no_set)]
    locked: PhantomVar<bool>,
    #[var(get = get_generator, no_set)]
    generator: PhantomVar<GString>,
    #[var(get = get_parent, no_set)]
    parent: PhantomVar<Option<Gd<CadaclysmNode>>>,
    #[var(get = get_children, no_set)]
    children: PhantomVar<Array<Gd<CadaclysmNode>>>,
    #[var(get = get_instance_of, no_set)]
    instance_of: PhantomVar<Option<Gd<CadaclysmNode>>>,
    #[var(get = get_select_as, no_set)]
    select_as: PhantomVar<Option<Gd<CadaclysmNode>>>,
    #[var(get = get_attributes, no_set)]
    attributes: PhantomVar<Array<VarDictionary>>,
    #[var(get = get_can_mesh, no_set)]
    can_mesh: PhantomVar<bool>,
    #[var(get = get_colour, no_set)]
    colour: PhantomVar<Variant>,
    #[var(get = get_transform, no_set)]
    transform: PhantomVar<Transform3D>,
    #[var(get = get_raw_transform, no_set)]
    raw_transform: PhantomVar<PackedFloat64Array>,
    #[var(get = get_bounds, no_set)]
    bounds: PhantomVar<Aabb>,
    #[var(get = get_mesh, no_set)]
    mesh: PhantomVar<Option<Gd<CadaclysmMesh>>>,
    #[var(get = get_lightmap_uvs, no_set)]
    lightmap_uvs: PhantomVar<PackedVector2Array>,
    #[var(get = get_surfaces, no_set)]
    surfaces: PhantomVar<Array<VarDictionary>>,
    #[var(get = get_brep, no_set)]
    brep: PhantomVar<Option<Gd<CadaclysmBrep>>>,
    #[var(get = get_edges, no_set)]
    edges: PhantomVar<Option<Gd<CadaclysmPolylines>>>,
    #[var(get = get_edge_colours, no_set)]
    edge_colours: PhantomVar<Array<Variant>>,
    #[var(get = get_curves, no_set)]
    curves: PhantomVar<Option<Gd<CadaclysmPolylines>>>,
    #[var(get = get_isocurves, no_set)]
    isocurves: PhantomVar<Option<Gd<CadaclysmPolylines>>>,
}

impl CadaclysmNode {
    pub(crate) fn wrap(shared: Shared, index: u32) -> Gd<CadaclysmNode> {
        Gd::from_object(CadaclysmNode {
            shared,
            index,
            index_: PhantomVar::default(),
            name: PhantomVar::default(),
            id: PhantomVar::default(),
            kind: PhantomVar::default(),
            label: PhantomVar::default(),
            depth: PhantomVar::default(),
            visible: PhantomVar::default(),
            visible_now: PhantomVar::default(),
            locked: PhantomVar::default(),
            generator: PhantomVar::default(),
            parent: PhantomVar::default(),
            children: PhantomVar::default(),
            instance_of: PhantomVar::default(),
            select_as: PhantomVar::default(),
            attributes: PhantomVar::default(),
            can_mesh: PhantomVar::default(),
            colour: PhantomVar::default(),
            transform: PhantomVar::default(),
            raw_transform: PhantomVar::default(),
            bounds: PhantomVar::default(),
            mesh: PhantomVar::default(),
            surfaces: PhantomVar::default(),
            brep: PhantomVar::default(),
            edges: PhantomVar::default(),
            edge_colours: PhantomVar::default(),
            curves: PhantomVar::default(),
            isocurves: PhantomVar::default(),
            lightmap_uvs: PhantomVar::default(),
        })
    }

    fn with<R>(&self, f: impl FnOnce(sdk::Node<'_>) -> R) -> Option<R> {
        with_node(&self.shared, self.index, f)
    }

    fn text(&self, f: impl FnOnce(sdk::Node<'_>) -> String) -> GString {
        gs(self.with(f).unwrap_or_default())
    }

    fn other(&self, f: impl FnOnce(sdk::Node<'_>) -> Option<u32>) -> Option<Gd<CadaclysmNode>> {
        self.with(f).flatten().map(|i| CadaclysmNode::wrap(self.shared.clone(), i))
    }

    fn polylines(&self, f: impl FnOnce(sdk::Node<'_>) -> sdk::Polylines<'_>) -> Option<Gd<CadaclysmPolylines>> {
        self.with(|n| CadaclysmPolylines::copy(&f(n)))
    }

    /// `fem_mesh` and `fem_mesh_placed`, which differ only in the placement: neither
    /// `tolerance` nor `max_size` is checked here -- see `fem_mesh`'s own doc.
    fn built_fem_mesh(&self, tolerance: f64, max_size: f64, placement: Option<[f64; 16]>) -> Option<Gd<CadaclysmFemMesh>> {
        let built = self.with(|n| ok(n.fem_mesh(tolerance, max_size, placement.as_ref()))).flatten()?;
        Some(CadaclysmFemMesh::wrap(built))
    }
}

#[godot_api]
impl CadaclysmNode {
    /// Its index in the scene, from zero.
    #[func]
    fn get_index(&self) -> i64 {
        self.index as i64
    }

    #[func]
    fn get_name(&self) -> GString {
        self.text(|n| n.name())
    }

    /// The id the file gave it (`#42`, a GUID...).
    #[func]
    fn get_id(&self) -> GString {
        self.text(|n| n.id())
    }

    /// What it is, in the file's own words: `IfcWall`, `PRODUCT`, `Brep`...
    #[func]
    fn get_kind(&self) -> GString {
        self.text(|n| n.kind())
    }

    /// What to call it in a tree view: its name, or its kind where it has none.
    #[func]
    fn get_label(&self) -> GString {
        self.text(|n| n.label())
    }

    #[func]
    fn get_depth(&self) -> i64 {
        self.with(|n| n.depth() as i64).unwrap_or_default()
    }

    #[func]
    fn get_visible(&self) -> bool {
        self.with(|n| n.visible()).unwrap_or_default()
    }

    /// Visible, and every ancestor visible too.
    #[func]
    fn get_visible_now(&self) -> bool {
        self.with(|n| n.visible_now()).unwrap_or_default()
    }

    #[func]
    fn get_locked(&self) -> bool {
        self.with(|n| n.locked()).unwrap_or_default()
    }

    /// The program that wrote the part, where the file says.
    #[func]
    fn get_generator(&self) -> GString {
        self.text(|n| n.generator())
    }

    #[func]
    fn get_parent(&self) -> Option<Gd<CadaclysmNode>> {
        self.other(|n| n.parent().map(|p| p.index()))
    }

    #[func]
    fn get_children(&self) -> Array<Gd<CadaclysmNode>> {
        let indices = self.with(|n| n.children().iter().map(|c| c.index()).collect::<Vec<_>>()).unwrap_or_default();
        indices.into_iter().map(|i| CadaclysmNode::wrap(self.shared.clone(), i)).collect()
    }

    /// The definition this node draws a copy of, where it is an instance.
    #[func]
    fn get_instance_of(&self) -> Option<Gd<CadaclysmNode>> {
        self.other(|n| n.instance_of().map(|p| p.index()))
    }

    /// The node a click on this one should select.
    #[func]
    fn get_select_as(&self) -> Option<Gd<CadaclysmNode>> {
        self.other(|n| Some(n.select_as().index()))
    }

    /// What the file says about it, as `{name, kind, value, text}` dictionaries.
    #[func]
    fn get_attributes(&self) -> Array<VarDictionary> {
        self.with(|n| n.attributes().iter().map(attribute).collect()).unwrap_or_default()
    }

    /// Whether it has geometry to mesh.
    #[func]
    fn get_can_mesh(&self) -> bool {
        self.with(|n| n.can_mesh()).unwrap_or_default()
    }

    /// Its colour, or `null` where the file paints it none.
    #[func]
    fn get_colour(&self) -> Variant {
        match self.with(|n| n.colour()).flatten() {
            Some(c) => Color::from_rgba(c[0], c[1], c[2], c[3]).to_variant(),
            None => Variant::nil(),
        }
    }

    /// Where it sits in the scene.
    #[func]
    fn get_transform(&self) -> Transform3D {
        self.with(|n| transform(n.raw_transform())).unwrap_or(Transform3D::IDENTITY)
    }

    /// The same, as sixteen doubles, column-major.
    #[func]
    fn get_raw_transform(&self) -> PackedFloat64Array {
        self.with(|n| PackedFloat64Array::from(&n.raw_transform()[..])).unwrap_or_default()
    }

    /// Its box, in the scene's space.
    #[func]
    fn get_bounds(&self) -> Aabb {
        self.with(|n| bounds(n.bounds())).unwrap_or_default()
    }

    /// Its triangles, copied out (the first call meshes it). `array_mesh()` builds
    /// Godot's mesh without the intermediate copy.
    #[func]
    fn get_mesh(&self) -> Option<Gd<CadaclysmMesh>> {
        self.with(|n| CadaclysmMesh::wrap(n.mesh().copy()))
    }

    /// A second set of texture coordinates for `mesh`, one a vertex in its order, packed into the
    /// unit square with no two triangles overlapping: Godot's `TEX_UV2`, what a baked lightmap
    /// reads. Empty when not asked for at open, for a node with no B-rep, and for a body whose
    /// charts did not fit. A copy.
    #[func]
    fn get_lightmap_uvs(&self) -> PackedVector2Array {
        self.with(|n| n.lightmap_uvs().map(meshes::uvs).unwrap_or_default()).unwrap_or_default()
    }

    /// Its faces as surfaces and trim loops, as dictionaries: `kind`, `kind_name`,
    /// `origin`, `ax`, `ay`, `az`, `domain`, `scalars`, `loops`, `profile`, `nurbs`...
    #[func]
    fn get_surfaces(&self) -> Array<VarDictionary> {
        self.with(|n| n.surfaces().iter().map(face).collect()).unwrap_or_default()
    }

    /// Its exact B-rep, or `null` where it has none; `CadaclysmSolid.from_node` takes it into
    /// the kernel.
    #[func]
    fn get_brep(&self) -> Option<Gd<CadaclysmBrep>> {
        let brep = self.with(|n| n.brep()).flatten()?;
        Some(Gd::from_object(CadaclysmBrep { brep: RefCell::new(Some(brep)) }))
    }

    /// Its feature edges, as polylines.
    #[func]
    fn get_edges(&self) -> Option<Gd<CadaclysmPolylines>> {
        self.polylines(|n| n.edges())
    }

    /// One `Color` per polyline of `edges`, `null` for an edge the file does not style;
    /// empty when nothing is styled.
    #[func]
    fn get_edge_colours(&self) -> Array<Variant> {
        self.with(|n| n.edge_colours())
            .unwrap_or_default()
            .into_iter()
            .map(|c| match c {
                Some([r, g, b, a]) => Color::from_rgba(r, g, b, a).to_variant(),
                None => Variant::nil(),
            })
            .collect()
    }

    /// Its free curves (sketches, wires, axes), as polylines.
    #[func]
    fn get_curves(&self) -> Option<Gd<CadaclysmPolylines>> {
        self.polylines(|n| n.curves())
    }

    /// Its faces' isocurves, as polylines.
    #[func]
    fn get_isocurves(&self) -> Option<Gd<CadaclysmPolylines>> {
        self.polylines(|n| n.isocurves())
    }

    /// This node's own wireframe as SVG text, in its own frame -- `CadaclysmScene.svg_text`'s
    /// options, one `<g id="node-<index>">`, no placement. `""` on a refused option;
    /// `Cadaclysm.last_error()` says why.
    #[func]
    fn svg_text(&self) -> GString {
        self.svg_text_with(VarDictionary::new())
    }

    /// `svg_text`, with options: see `CadaclysmScene.svg_text_with`.
    #[func]
    fn svg_text_with(&self, options: VarDictionary) -> GString {
        let Some(opts) = svg_options(&options) else { return GString::new() };
        gs(self.with(|n| ok(n.svg_text(&opts))).flatten().unwrap_or_default())
    }

    /// `svg_text` written to `path` by the library itself.
    #[func]
    fn svg(&self, path: GString) -> bool {
        self.svg_with(path, VarDictionary::new())
    }

    /// `svg`, with options: see `CadaclysmScene.svg_text_with`.
    #[func]
    fn svg_with(&self, path: GString, options: VarDictionary) -> bool {
        let Some(opts) = svg_options(&options) else { return false };
        self.with(|n| ok(n.svg(os_path(&path), &opts))).flatten().is_some()
    }

    /// This node and every node under it, depth first.
    #[func]
    fn walk(&self) -> Array<Gd<CadaclysmNode>> {
        let indices = self.with(|n| n.walk().map(|c| c.index()).collect::<Vec<_>>()).unwrap_or_default();
        indices.into_iter().map(|i| CadaclysmNode::wrap(self.shared.clone(), i)).collect()
    }

    /// Write its triangles: `"stl"`, `"obj"`, `"glb"`... (`Cadaclysm.mesh_formats()`).
    #[func]
    fn save_mesh(&self, path: GString, format: GString) -> bool {
        self.with(|n| ok(n.save_mesh(os_path(&path), &format.to_string()))).flatten().is_some()
    }

    /// Its triangles as an `ArrayMesh`, in its own frame, wound for Godot, painted its
    /// own colour (or grey). `null` where it has none.
    #[func]
    fn array_mesh(&self) -> Option<Gd<ArrayMesh>> {
        let built = self.with(|n| {
            let mesh = n.mesh();
            meshes::triangles(&mesh).map(|m| (m, n.colour(), mesh.colors.is_some()))
        })?;
        let (mut mesh, colour, vertex) = built?;
        mesh.surface_set_material(0, &meshes::material_for(colour, vertex));
        clear_error();
        Some(mesh)
    }

    /// This node's body meshed for a solver, as a `CadaclysmFemMesh`: nodes welded by
    /// bits, triangles wound outward, every node tagged with the lowest-dimension B-rep
    /// entity it lies on, and every crack reported rather than closed. `null` for a node
    /// with neither a B-rep nor a mesh, or a body the mesher refuses;
    /// `Cadaclysm.last_error()` says which.
    ///
    /// `tolerance` is how far the mesh may stray from the exact surface, in the body's
    /// own units, and `max_size` an upper bound on element size (`0` for none). **Both
    /// default to `FemOptions::default()`'s own figures, `0.01` and `0`** -- not to the
    /// `0.05` that `CadaclysmSolid.mesh` and `edge_polylines` take. Neither is checked
    /// here: a body with no B-rep goes down a path that reads no options at all, where
    /// even a tolerance of `0` returns a mesh, so both go through as given and the
    /// library refuses what it will not take, in its own words.
    /// `CadaclysmFemMesh.longest_edge` is what the mesh actually came to.
    ///
    /// `fem_mesh_placed` is the same call with a placement, which `fem_mesh` leaves out:
    /// a `Transform3D`, or **sixteen** numbers column-major (a `PackedFloat64Array` or an
    /// array, which keep a double where a `Transform3D` holds floats). It is a second
    /// entry point rather than a third argument because Godot has no null default for
    /// one. The kernel's `CadaclysmSolid.fem_mesh_placed` takes a frame's **twelve**
    /// instead, so a caller moving between the two reformats it; the length is checked
    /// here, the ABI being handed only a pointer.
    ///
    /// **Which space the mesh is in depends on where it came from**, which
    /// `CadaclysmFemMesh.from_mesh` is the flag for: a B-rep body's mesh is in the file's
    /// own units and axes whatever convention the scene was opened with, while a node with
    /// no B-rep falls back to the scene's own triangles, which **are** converted. Under
    /// Godot's default y-up those are two different spaces.
    ///
    /// **A cracked body is not a failure**: it comes back with
    /// `CadaclysmFemMesh.watertight` false and its cracks in
    /// `CadaclysmFemMesh.open_edges` and `folded_edges`, and nothing is welded shut to
    /// make it look sound.
    ///
    /// **The unlicensed notice is printed here**, once, and on neither of the two `.msh`
    /// calls -- where the kernel library is the other way round.
    #[func]
    fn fem_mesh(&self, #[opt(default = 0.01)] tolerance: f64, #[opt(default = 0.0)] max_size: f64) -> Option<Gd<CadaclysmFemMesh>> {
        self.built_fem_mesh(tolerance, max_size, None)
    }

    /// `fem_mesh`, placed: a `Transform3D`, or sixteen numbers column-major. See there.
    #[func]
    fn fem_mesh_placed(&self, tolerance: f64, max_size: f64, placement: Variant) -> Option<Gd<CadaclysmFemMesh>> {
        let matrix = placement16(&placement, "fem_mesh_placed: placement")?;
        self.built_fem_mesh(tolerance, max_size, Some(matrix))
    }

    /// Its edges (and free curves) as a `lines` `ArrayMesh`, in its own frame; `null`
    /// where it has none.
    #[func]
    fn edge_mesh(&self, #[opt(default = Color::from_rgb(0.07, 0.07, 0.08))] colour: Color) -> Option<Gd<ArrayMesh>> {
        let built = self.with(|n| meshes::lines(&[n.edges(), n.curves()], None))?;
        let mut mesh = built?;
        mesh.surface_set_material(0, &meshes::edge_material(colour));
        Some(mesh)
    }
}

// ---- CadaclysmPlacement ------------------------------------------------------------------

/// One drawing of one node's geometry, at one place. A node is not a drawing: a
/// block's members draw once per placement of the block.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmPlacement {
    shared: Shared,
    index: u32,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(get = get_geometry, no_set)]
    geometry: PhantomVar<Option<Gd<CadaclysmNode>>>,
    #[var(get = get_select, no_set)]
    select: PhantomVar<Option<Gd<CadaclysmNode>>>,
    #[var(get = get_transform, no_set)]
    transform: PhantomVar<Transform3D>,
    #[var(get = get_raw_transform, no_set)]
    raw_transform: PhantomVar<PackedFloat64Array>,
}

impl CadaclysmPlacement {
    fn wrap(shared: Shared, index: u32) -> Gd<CadaclysmPlacement> {
        Gd::from_object(CadaclysmPlacement {
            shared,
            index,
            index_: PhantomVar::default(),
            geometry: PhantomVar::default(),
            select: PhantomVar::default(),
            transform: PhantomVar::default(),
            raw_transform: PhantomVar::default(),
        })
    }

    fn with<R>(&self, f: impl FnOnce(&sdk::Placement<'_>) -> R) -> Option<R> {
        with_scene(&self.shared, |s| s.placements().get(self.index as usize).map(f)).flatten()
    }
}

#[godot_api]
impl CadaclysmPlacement {
    #[func]
    fn get_index(&self) -> i64 {
        self.index as i64
    }

    /// The node whose geometry this draws.
    #[func]
    fn get_geometry(&self) -> Option<Gd<CadaclysmNode>> {
        self.with(|p| p.geometry().index()).map(|i| CadaclysmNode::wrap(self.shared.clone(), i))
    }

    /// The node a click on this drawing selects.
    #[func]
    fn get_select(&self) -> Option<Gd<CadaclysmNode>> {
        self.with(|p| p.select().index()).map(|i| CadaclysmNode::wrap(self.shared.clone(), i))
    }

    /// Where the geometry is drawn: a `MeshInstance3D`'s `transform`.
    #[func]
    fn get_transform(&self) -> Transform3D {
        self.with(|p| transform(p.raw_transform())).unwrap_or(Transform3D::IDENTITY)
    }

    #[func]
    fn get_raw_transform(&self) -> PackedFloat64Array {
        self.with(|p| PackedFloat64Array::from(&p.raw_transform()[..])).unwrap_or_default()
    }
}

// ---- CadaclysmLink -----------------------------------------------------------------------

/// A rigid body of the file's mechanism: the nodes that move together when a joint
/// moves it. From `CadaclysmScene.links`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmLink {
    shared: Shared,
    index: u32,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(get = get_name, no_set)]
    name: PhantomVar<GString>,
    #[var(get = get_nodes, no_set)]
    nodes: PhantomVar<Array<Gd<CadaclysmNode>>>,
}

impl CadaclysmLink {
    fn wrap(shared: Shared, index: u32) -> Gd<CadaclysmLink> {
        Gd::from_object(CadaclysmLink {
            shared,
            index,
            index_: PhantomVar::default(),
            name: PhantomVar::default(),
            nodes: PhantomVar::default(),
        })
    }

    fn with<R>(&self, f: impl FnOnce(&sdk::Link<'_>) -> R) -> Option<R> {
        with_scene(&self.shared, |s| s.links().get(self.index as usize).map(f)).flatten()
    }
}

#[godot_api]
impl CadaclysmLink {
    #[func]
    fn get_index(&self) -> i64 {
        self.index as i64
    }

    /// The link's name as the file gives it.
    #[func]
    fn get_name(&self) -> GString {
        gs(self.with(|l| l.name()).unwrap_or_default())
    }

    /// The topmost node of each subtree this link moves, in node order: moving these
    /// moves everything under them.
    #[func]
    fn get_nodes(&self) -> Array<Gd<CadaclysmNode>> {
        self.with(|l| l.nodes().iter().map(|n| n.index()).collect::<Vec<u32>>())
            .unwrap_or_default()
            .into_iter()
            .map(|i| CadaclysmNode::wrap(self.shared.clone(), i))
            .collect()
    }
}

// ---- CadaclysmJoint ----------------------------------------------------------------------

/// A connection between two links of the file's mechanism. From `CadaclysmScene.joints`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmJoint {
    shared: Shared,
    index: u32,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(get = get_name, no_set)]
    name: PhantomVar<GString>,
    #[var(get = get_start, no_set)]
    start: PhantomVar<Option<Gd<CadaclysmLink>>>,
    #[var(get = get_end, no_set)]
    end: PhantomVar<Option<Gd<CadaclysmLink>>>,
    #[var(get = get_pair, no_set)]
    pair: PhantomVar<Option<Gd<CadaclysmPair>>>,
}

impl CadaclysmJoint {
    fn wrap(shared: Shared, index: u32) -> Gd<CadaclysmJoint> {
        Gd::from_object(CadaclysmJoint {
            shared,
            index,
            index_: PhantomVar::default(),
            name: PhantomVar::default(),
            start: PhantomVar::default(),
            end: PhantomVar::default(),
            pair: PhantomVar::default(),
        })
    }

    fn with<R>(&self, f: impl FnOnce(&sdk::Joint<'_>) -> R) -> Option<R> {
        with_scene(&self.shared, |s| s.joints().get(self.index as usize).map(f)).flatten()
    }
}

#[godot_api]
impl CadaclysmJoint {
    #[func]
    fn get_index(&self) -> i64 {
        self.index as i64
    }

    /// The joint's name as the file gives it.
    #[func]
    fn get_name(&self) -> GString {
        gs(self.with(|j| j.name()).unwrap_or_default())
    }

    /// The link this joint starts at, in the file's order -- not a parent: a
    /// mechanism may be a network with loops.
    #[func]
    fn get_start(&self) -> Option<Gd<CadaclysmLink>> {
        self.with(|j| j.start().index()).map(|i| CadaclysmLink::wrap(self.shared.clone(), i))
    }

    /// The link this joint ends at, in the file's order.
    #[func]
    fn get_end(&self) -> Option<Gd<CadaclysmLink>> {
        self.with(|j| j.end().index()).map(|i| CadaclysmLink::wrap(self.shared.clone(), i))
    }

    /// How this joint moves: the kinematic pair naming it, or `null` when the file
    /// gives it none.
    #[func]
    fn get_pair(&self) -> Option<Gd<CadaclysmPair>> {
        self.with(|j| j.pair().is_some()).unwrap_or(false).then(|| CadaclysmPair::wrap(self.shared.clone(), self.index))
    }
}

// ---- CadaclysmPair, CadaclysmFreedom, CadaclysmState --------------------------------------

/// A kinematic pair: the kind of relative motion a joint allows between its two links.
/// From `CadaclysmJoint.pair`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmPair {
    shared: Shared,
    joint: u32,
    #[var(get = get_kind, no_set)]
    kind: PhantomVar<GString>,
    #[var(get = get_kind_name, no_set)]
    kind_name: PhantomVar<GString>,
    #[var(get = get_parameters, no_set)]
    parameters: PhantomVar<PackedFloat64Array>,
    #[var(get = get_type_name, no_set)]
    type_name: PhantomVar<GString>,
    #[var(get = get_pitch, no_set)]
    pitch: PhantomVar<f64>,
    #[var(get = get_frame_start, no_set)]
    frame_start: PhantomVar<Transform3D>,
    #[var(get = get_frame_end, no_set)]
    frame_end: PhantomVar<Transform3D>,
    #[var(get = get_raw_frame_start, no_set)]
    raw_frame_start: PhantomVar<PackedFloat64Array>,
    #[var(get = get_raw_frame_end, no_set)]
    raw_frame_end: PhantomVar<PackedFloat64Array>,
    #[var(get = get_freedoms, no_set)]
    freedoms: PhantomVar<Array<Gd<CadaclysmFreedom>>>,
}

impl CadaclysmPair {
    fn wrap(shared: Shared, joint: u32) -> Gd<CadaclysmPair> {
        Gd::from_object(CadaclysmPair {
            shared,
            joint,
            kind: PhantomVar::default(),
            kind_name: PhantomVar::default(),
            parameters: PhantomVar::default(),
            type_name: PhantomVar::default(),
            pitch: PhantomVar::default(),
            frame_start: PhantomVar::default(),
            frame_end: PhantomVar::default(),
            raw_frame_start: PhantomVar::default(),
            raw_frame_end: PhantomVar::default(),
            freedoms: PhantomVar::default(),
        })
    }

    fn with<R>(&self, f: impl FnOnce(&sdk::Pair<'_>) -> R) -> Option<R> {
        with_scene(&self.shared, |s| s.joints().get(self.joint as usize).and_then(|j| j.pair()).map(|p| f(&p))).flatten()
    }
}

#[godot_api]
impl CadaclysmPair {
    /// One of thirteen kinds: `revolute`, `prismatic`, `cylindrical`, `spherical`,
    /// `spherical_with_pin`, `planar`, `universal`, `homokinetic`, `screw`,
    /// `fully_constrained`, `unconstrained`, `low_order`, `other`.
    #[func]
    fn get_kind(&self) -> GString {
        gs(self.with(|p| p.kind().name()).unwrap_or(""))
    }

    /// The kind by name, finer than `kind`: the same thirteen names, with `gear` and
    /// `rack_and_pinion` for the two coupled pairs `kind` reads as `other`.
    #[func]
    fn get_kind_name(&self) -> GString {
        gs(self.with(|p| p.kind_name()).unwrap_or_default())
    }

    /// The pair's own numbers, in the order `CadaclysmAssembly.pair_with` takes them:
    /// `screw` `[pitch]`, `rack_and_pinion` `[pinion_radius]`, `gear` `[radius_first,
    /// radius_second, ratio, bevel, helical_angle]` (always five, the ratio the second
    /// link's rotation over the first's); empty for every other kind.
    #[func]
    fn get_parameters(&self) -> PackedFloat64Array {
        PackedFloat64Array::from(self.with(|p| p.parameters()).unwrap_or_default().as_slice())
    }

    /// For `other`: the pair's entity type name (`GEAR_PAIR`). `""` otherwise --
    /// Godot has no null string.
    #[func]
    fn get_type_name(&self) -> GString {
        gs(self.with(|p| p.type_name()).flatten().unwrap_or_default())
    }

    /// For `screw`: its pitch, a length per revolution in the scene's units. `NAN`
    /// otherwise.
    #[func]
    fn get_pitch(&self) -> f64 {
        self.with(|p| p.pitch()).flatten().unwrap_or(f64::NAN)
    }

    /// The pair's contact frame fixed in its joint's `start` link, in world
    /// coordinates at the file's rest pose.
    #[func]
    fn get_frame_start(&self) -> Transform3D {
        self.with(|p| transform(p.raw_frame_start())).unwrap_or(Transform3D::IDENTITY)
    }

    /// The pair's contact frame fixed in its joint's `end` link.
    #[func]
    fn get_frame_end(&self) -> Transform3D {
        self.with(|p| transform(p.raw_frame_end())).unwrap_or(Transform3D::IDENTITY)
    }

    /// `frame_start` as sixteen numbers, column-major -- like `CadaclysmNode.raw_transform`.
    #[func]
    fn get_raw_frame_start(&self) -> PackedFloat64Array {
        self.with(|p| PackedFloat64Array::from(&p.raw_frame_start()[..])).unwrap_or_default()
    }

    /// `frame_end` as sixteen numbers, column-major.
    #[func]
    fn get_raw_frame_end(&self) -> PackedFloat64Array {
        self.with(|p| PackedFloat64Array::from(&p.raw_frame_end()[..])).unwrap_or_default()
    }

    /// Its degrees of freedom, in the reader's per-kind order. A `CadaclysmState`'s
    /// values compose in this order.
    #[func]
    fn get_freedoms(&self) -> Array<Gd<CadaclysmFreedom>> {
        self.with(|p| p.freedoms()).unwrap_or_default().into_iter().map(CadaclysmFreedom::wrap).collect()
    }
}

/// One degree of freedom of a `CadaclysmPair`: which motion, about or along which
/// contact-frame axis, and its optional range. From `CadaclysmPair.freedoms`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmFreedom {
    motion: sdk::Motion,
    axis: sdk::FreedomAxis,
    lower: Option<f64>,
    upper: Option<f64>,
    #[var(rename = motion, get = get_motion, no_set)]
    motion_: PhantomVar<GString>,
    #[var(rename = axis, get = get_axis, no_set)]
    axis_: PhantomVar<GString>,
    #[var(rename = lower, get = get_lower, no_set)]
    lower_: PhantomVar<f64>,
    #[var(rename = upper, get = get_upper, no_set)]
    upper_: PhantomVar<f64>,
}

impl CadaclysmFreedom {
    fn wrap(freedom: sdk::Freedom) -> Gd<CadaclysmFreedom> {
        Gd::from_object(CadaclysmFreedom {
            motion: freedom.motion,
            axis: freedom.axis,
            lower: freedom.lower,
            upper: freedom.upper,
            motion_: PhantomVar::default(),
            axis_: PhantomVar::default(),
            lower_: PhantomVar::default(),
            upper_: PhantomVar::default(),
        })
    }
}

#[godot_api]
impl CadaclysmFreedom {
    /// `"rotation"` or `"translation"`.
    #[func]
    fn get_motion(&self) -> GString {
        gs(match self.motion {
            sdk::Motion::Rotation => "rotation",
            sdk::Motion::Translation => "translation",
        })
    }

    /// `"x"`, `"y"` or `"z"`: the contact frames' axis the motion is about or along.
    #[func]
    fn get_axis(&self) -> GString {
        gs(match self.axis {
            sdk::FreedomAxis::X => "x",
            sdk::FreedomAxis::Y => "y",
            sdk::FreedomAxis::Z => "z",
        })
    }

    /// The lower limit -- radians for a rotation, a length for a translation -- or
    /// `NAN` for unbounded. Godot has no null number.
    #[func]
    fn get_lower(&self) -> f64 {
        self.lower.unwrap_or(f64::NAN)
    }

    /// The upper limit, or `NAN` for unbounded.
    #[func]
    fn get_upper(&self) -> f64 {
        self.upper.unwrap_or(f64::NAN)
    }
}

/// One row of a `CadaclysmState`: the joint it sets, and one value per freedom of its
/// pair, in the pair's freedom order. From `CadaclysmState.values`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmStateValue {
    shared: Shared,
    joint: u32,
    values: Vec<f64>,
    #[var(rename = joint, get = get_joint, no_set)]
    joint_: PhantomVar<Gd<CadaclysmJoint>>,
    #[var(rename = values, get = get_values, no_set)]
    values_: PhantomVar<PackedFloat64Array>,
}

impl CadaclysmStateValue {
    fn wrap(shared: Shared, joint: u32, values: Vec<f64>) -> Gd<CadaclysmStateValue> {
        Gd::from_object(CadaclysmStateValue { shared, joint, values, joint_: PhantomVar::default(), values_: PhantomVar::default() })
    }
}

#[godot_api]
impl CadaclysmStateValue {
    /// Build a row for `CadaclysmScene.pose`: `joint` set to `values`, one number per
    /// freedom of its pair -- what a `state.values` row already is, and what this
    /// builds fresh for a `pose` call that does not start from a `CadaclysmState`.
    #[func]
    fn create(joint: Gd<CadaclysmJoint>, values: PackedFloat64Array) -> Gd<CadaclysmStateValue> {
        let (shared, index) = {
            let bound = joint.bind();
            (bound.shared.clone(), bound.index)
        };
        CadaclysmStateValue::wrap(shared, index, values.as_slice().to_vec())
    }

    /// The joint this row sets.
    #[func]
    fn get_joint(&self) -> Gd<CadaclysmJoint> {
        CadaclysmJoint::wrap(self.shared.clone(), self.joint)
    }

    /// One value per freedom of the joint's pair, in the pair's freedom order.
    #[func]
    fn get_values(&self) -> PackedFloat64Array {
        PackedFloat64Array::from(&self.values[..])
    }
}

/// A named pose of the file's mechanism: a `MECHANISM_STATE_REPRESENTATION`. From
/// `CadaclysmScene.states`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmState {
    shared: Shared,
    index: u32,
    name: String,
    values: Vec<(u32, Vec<f64>)>,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(rename = name, get = get_name, no_set)]
    name_: PhantomVar<GString>,
    #[var(rename = values, get = get_values, no_set)]
    values_: PhantomVar<Array<Gd<CadaclysmStateValue>>>,
}

impl CadaclysmState {
    fn wrap(shared: Shared, index: u32, name: String, values: Vec<(u32, Vec<f64>)>) -> Gd<CadaclysmState> {
        Gd::from_object(CadaclysmState {
            shared,
            index,
            name,
            values,
            index_: PhantomVar::default(),
            name_: PhantomVar::default(),
            values_: PhantomVar::default(),
        })
    }
}

#[godot_api]
impl CadaclysmState {
    #[func]
    fn get_index(&self) -> i64 {
        self.index as i64
    }

    /// Its name, as the file gives it.
    #[func]
    fn get_name(&self) -> GString {
        gs(&self.name)
    }

    /// One row per joint this state sets, in file order.
    #[func]
    fn get_values(&self) -> Array<Gd<CadaclysmStateValue>> {
        self.values.iter().map(|(joint, values)| CadaclysmStateValue::wrap(self.shared.clone(), *joint, values.clone())).collect()
    }
}

/// One step of a `CadaclysmSequence`: the state it reaches, its parameter, and how the
/// motion leaves it. From `CadaclysmSequence.segments`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmSegment {
    state: Gd<CadaclysmState>,
    t: f64,
    interpolation: &'static str,
    #[var(rename = state, get = get_state, no_set)]
    state_: PhantomVar<Gd<CadaclysmState>>,
    #[var(rename = t, get = get_t, no_set)]
    t_: PhantomVar<f64>,
    #[var(rename = interpolation, get = get_interpolation, no_set)]
    interpolation_: PhantomVar<GString>,
}

#[godot_api]
impl CadaclysmSegment {
    /// The state this segment reaches.
    #[func]
    fn get_state(&self) -> Gd<CadaclysmState> {
        self.state.clone()
    }

    /// This segment's parameter.
    #[func]
    fn get_t(&self) -> f64 {
        self.t
    }

    /// How the motion leaves this segment: `"undefined"`, `"discontinuous"`,
    /// `"synchronous"` or `"linear"`.
    #[func]
    fn get_interpolation(&self) -> GString {
        gs(self.interpolation)
    }
}

/// A motion the file records: an `INTERPOLATED_CONFIGURATION_SEQUENCE`. From
/// `CadaclysmScene.sequences`. `pose` poses the mechanism at a parameter.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmSequence {
    shared: Shared,
    index: u32,
    name: String,
    closed: bool,
    seconds_per_unit: Option<f64>,
    segments: Vec<(u32, f64, &'static str)>,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(rename = name, get = get_name, no_set)]
    name_: PhantomVar<GString>,
    #[var(rename = closed, get = get_closed, no_set)]
    closed_: PhantomVar<bool>,
    #[var(rename = seconds_per_unit, get = get_seconds_per_unit, no_set)]
    seconds_per_unit_: PhantomVar<f64>,
    #[var(rename = segments, get = get_segments, no_set)]
    segments_: PhantomVar<Array<Gd<CadaclysmSegment>>>,
    #[var(rename = start, get = get_start, no_set)]
    start_: PhantomVar<f64>,
    #[var(rename = end, get = get_end, no_set)]
    end_: PhantomVar<f64>,
}

impl CadaclysmSequence {
    fn wrap(
        shared: Shared,
        index: u32,
        name: String,
        closed: bool,
        seconds_per_unit: Option<f64>,
        segments: Vec<(u32, f64, &'static str)>,
    ) -> Gd<CadaclysmSequence> {
        Gd::from_object(CadaclysmSequence {
            shared,
            index,
            name,
            closed,
            seconds_per_unit,
            segments,
            index_: PhantomVar::default(),
            name_: PhantomVar::default(),
            closed_: PhantomVar::default(),
            seconds_per_unit_: PhantomVar::default(),
            segments_: PhantomVar::default(),
            start_: PhantomVar::default(),
            end_: PhantomVar::default(),
        })
    }
}

#[godot_api]
impl CadaclysmSequence {
    #[func]
    fn get_index(&self) -> i64 {
        self.index as i64
    }

    /// Its name, as the file gives it.
    #[func]
    fn get_name(&self) -> GString {
        gs(&self.name)
    }

    /// Whether the motion returns to its first segment.
    #[func]
    fn get_closed(&self) -> bool {
        self.closed
    }

    /// Seconds per parameter unit where the file states a time unit, `NAN` where it
    /// states none (read the parameter as seconds).
    #[func]
    fn get_seconds_per_unit(&self) -> f64 {
        self.seconds_per_unit.unwrap_or(f64::NAN)
    }

    /// The steps of the motion, in file order.
    #[func]
    fn get_segments(&self) -> Array<Gd<CadaclysmSegment>> {
        let states = with_scene(&self.shared, |s| {
            s.states()
                .into_iter()
                .map(|st| (st.index, st.name, st.values.into_iter().map(|v| (v.joint.index(), v.values)).collect::<Vec<_>>()))
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
        self.segments
            .iter()
            .filter_map(|(state, t, word)| {
                let (index, name, values) = states.get(*state as usize)?.clone();
                Some(Gd::from_object(CadaclysmSegment {
                    state: CadaclysmState::wrap(self.shared.clone(), index, name, values),
                    t: *t,
                    interpolation: word,
                    state_: PhantomVar::default(),
                    t_: PhantomVar::default(),
                    interpolation_: PhantomVar::default(),
                }))
            })
            .collect()
    }

    /// The first segment's parameter.
    #[func]
    fn get_start(&self) -> f64 {
        self.segments.first().map_or(0.0, |s| s.1)
    }

    /// The last segment's parameter (the closing span not included).
    #[func]
    fn get_end(&self) -> f64 {
        self.segments.last().map_or(0.0, |s| s.1)
    }

    /// The mechanism posed by this sequence at parameter `t`, with `ground` (a
    /// `CadaclysmLink`, or `null` for the default ground) held fixed as
    /// `CadaclysmScene.pose` does. A closed sequence wraps, each joint looping on its own
    /// keys. `null` for a `t` that is not finite (`Cadaclysm.last_error()` says why).
    #[func]
    fn pose(&self, t: f64, ground: Option<Gd<CadaclysmLink>>) -> Option<Gd<CadaclysmPose>> {
        let ground_index = ground.map(|g| g.bind().index);
        let result = with_scene(&self.shared, |s| {
            let sequences = s.sequences();
            let Some(sequence) = sequences.get(self.index as usize) else { return Err(format!("no sequence {}", self.index)) };
            let ground_link = match ground_index {
                Some(i) => match s.links().get(i as usize) {
                    Some(link) => Some(*link),
                    None => return Err(format!("no link {i}")),
                },
                None => None,
            };
            sequence.pose(t, ground_link).map(|p| pose_data(s, &p)).map_err(|e| e.to_string())
        });
        result.and_then(ok).map(|data| CadaclysmPose::wrap(self.shared.clone(), data))
    }
}

// ---- PMI ---------------------------------------------------------------------------------

/// One item of the file's PMI: a datum, datum target, dimension, geometric tolerance, note
/// or surface finish, or drawn presentation that presents none of them. From
/// `CadaclysmScene.pmi`; copied out of the scene when that is read, so it outlives it.
///
/// `kind` is `"datum"`, `"datum_target"`, `"dimension"`, `"tolerance"`, `"note"`,
/// `"surface_finish"` or `"graphical"`; `type_name` is Python's `type`. `value`, `lower` and
/// `upper` are in document length units (radians for an angular dimension), `NAN` where the
/// file gives none. `datums` are `[label, PackedStringArray modifiers]`; `targets` are
/// `[node, element, index, side]`: the node's index, `"face"`, `"edge"` or `"body"`, the
/// face's position among the node's B-rep faces or the B-rep's id for the edge (0 for the
/// body), and 0, or 1 for the second side of a location dimension; `polylines` are
/// `PackedVector3Array`s in the scene's coordinates.
///
/// A per-unit tolerance's zone holds over `unit_size` (document length units): a length, or,
/// per unit area (`unit_area` `"square"`, `"rectangular"` or `"circular"`), a square's side,
/// a rectangle's first side (`unit_second_size` its second), a circle's diameter.
/// `unit_size` and `unit_second_size` are `NAN` and `unit_area` `""` for a zone over the whole
/// feature; the callout writes the unit after the zone (`"⏥ 0.05/25×25"`).
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmPmi {
    pmi: sdk::Pmi,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(rename = kind, get = get_kind, no_set)]
    kind_: PhantomVar<GString>,
    #[var(rename = type_name, get = get_type_name, no_set)]
    type_name_: PhantomVar<GString>,
    #[var(rename = name, get = get_name, no_set)]
    name_: PhantomVar<GString>,
    #[var(rename = label, get = get_label, no_set)]
    label_: PhantomVar<GString>,
    #[var(rename = text, get = get_text, no_set)]
    text_: PhantomVar<GString>,
    #[var(rename = callout, get = get_callout, no_set)]
    callout_: PhantomVar<GString>,
    #[var(rename = value, get = get_value, no_set)]
    value_: PhantomVar<f64>,
    #[var(rename = lower, get = get_lower, no_set)]
    lower_: PhantomVar<f64>,
    #[var(rename = upper, get = get_upper, no_set)]
    upper_: PhantomVar<f64>,
    #[var(rename = fit, get = get_fit, no_set)]
    fit_: PhantomVar<GString>,
    #[var(rename = modifiers, get = get_modifiers, no_set)]
    modifiers_: PhantomVar<PackedStringArray>,
    #[var(rename = datums, get = get_datums, no_set)]
    datums_: PhantomVar<VarArray>,
    #[var(rename = targets, get = get_targets, no_set)]
    targets_: PhantomVar<VarArray>,
    #[var(rename = polylines, get = get_polylines, no_set)]
    polylines_: PhantomVar<VarArray>,
    #[var(rename = unit_size, get = get_unit_size, no_set)]
    unit_size_: PhantomVar<f64>,
    #[var(rename = unit_second_size, get = get_unit_second_size, no_set)]
    unit_second_size_: PhantomVar<f64>,
    #[var(rename = unit_area, get = get_unit_area, no_set)]
    unit_area_: PhantomVar<GString>,
}

impl CadaclysmPmi {
    pub(crate) fn wrap(pmi: sdk::Pmi) -> Gd<Self> {
        Gd::from_object(Self {
            pmi,
            index_: PhantomVar::default(),
            kind_: PhantomVar::default(),
            type_name_: PhantomVar::default(),
            name_: PhantomVar::default(),
            label_: PhantomVar::default(),
            text_: PhantomVar::default(),
            callout_: PhantomVar::default(),
            value_: PhantomVar::default(),
            lower_: PhantomVar::default(),
            upper_: PhantomVar::default(),
            fit_: PhantomVar::default(),
            modifiers_: PhantomVar::default(),
            datums_: PhantomVar::default(),
            targets_: PhantomVar::default(),
            polylines_: PhantomVar::default(),
            unit_size_: PhantomVar::default(),
            unit_second_size_: PhantomVar::default(),
            unit_area_: PhantomVar::default(),
        })
    }
}

#[godot_api]
impl CadaclysmPmi {
    #[func]
    fn get_index(&self) -> i64 {
        i64::from(self.pmi.index)
    }

    #[func]
    fn get_kind(&self) -> GString {
        gs(&self.pmi.kind)
    }

    #[func]
    fn get_type_name(&self) -> GString {
        gs(&self.pmi.type_name)
    }

    #[func]
    fn get_name(&self) -> GString {
        gs(&self.pmi.name)
    }

    #[func]
    fn get_label(&self) -> GString {
        gs(&self.pmi.label)
    }

    #[func]
    fn get_text(&self) -> GString {
        gs(&self.pmi.text)
    }

    #[func]
    fn get_callout(&self) -> GString {
        gs(&self.pmi.callout)
    }

    #[func]
    fn get_value(&self) -> f64 {
        self.pmi.value.unwrap_or(f64::NAN)
    }

    #[func]
    fn get_lower(&self) -> f64 {
        self.pmi.lower.unwrap_or(f64::NAN)
    }

    #[func]
    fn get_upper(&self) -> f64 {
        self.pmi.upper.unwrap_or(f64::NAN)
    }

    #[func]
    fn get_fit(&self) -> GString {
        gs(&self.pmi.fit)
    }

    #[func]
    fn get_modifiers(&self) -> PackedStringArray {
        strings(&self.pmi.modifiers)
    }

    #[func]
    fn get_datums(&self) -> VarArray {
        self.pmi
            .datums
            .iter()
            .map(|(label, modifiers)| VarArray::from(&[gs(label).to_variant(), strings(modifiers).to_variant()]).to_variant())
            .collect()
    }

    #[func]
    fn get_targets(&self) -> VarArray {
        self.pmi
            .targets
            .iter()
            .map(|t| {
                VarArray::from(&[
                    i64::from(t.node).to_variant(),
                    gs(t.element).to_variant(),
                    i64::from(t.index).to_variant(),
                    i64::from(t.side).to_variant(),
                ])
                .to_variant()
            })
            .collect()
    }

    #[func]
    fn get_polylines(&self) -> VarArray {
        self.pmi
            .polylines
            .iter()
            .map(|line| {
                line.iter()
                    .map(|p| Vector3::new(p[0] as f32, p[1] as f32, p[2] as f32))
                    .collect::<PackedVector3Array>()
                    .to_variant()
            })
            .collect()
    }

    #[func]
    fn get_unit_size(&self) -> f64 {
        self.pmi.unit_size.unwrap_or(f64::NAN)
    }

    #[func]
    fn get_unit_second_size(&self) -> f64 {
        self.pmi.unit_second_size.unwrap_or(f64::NAN)
    }

    #[func]
    fn get_unit_area(&self) -> GString {
        gs(&self.pmi.unit_area)
    }
}

/// One saved view of the file: a named camera and the PMI items it shows. From
/// `CadaclysmScene.pmi_views`; copied out of the scene when that is read, so it outlives it.
///
/// `eye` is where the camera stands, in the scene's coordinates; `direction` the unit vector
/// it looks along and `up` the unit vector up on the screen. `perspective` is true for a
/// central projection, false for a parallel one. `view_plane_distance` runs from the eye to
/// the view plane, where the view window is `window_width` by `window_height`; `front_clip`
/// and `back_clip` are the clipping planes' distances from the eye, `NAN` where the view does
/// not clip -- all in document length units. `clip_planes` are the view's section planes,
/// each `{ "point": Vector3, "normal": Vector3 }` in the scene's coordinates: the model is
/// shown only behind every one, on the side each normal points away from; empty for a view
/// that does not cut. `items` are the indices into `CadaclysmScene.pmi` of the items the
/// view shows, ascending.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmPmiView {
    view: sdk::PmiView,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(rename = name, get = get_name, no_set)]
    name_: PhantomVar<GString>,
    #[var(rename = eye, get = get_eye, no_set)]
    eye_: PhantomVar<Vector3>,
    #[var(rename = direction, get = get_direction, no_set)]
    direction_: PhantomVar<Vector3>,
    #[var(rename = up, get = get_up, no_set)]
    up_: PhantomVar<Vector3>,
    #[var(rename = perspective, get = get_perspective, no_set)]
    perspective_: PhantomVar<bool>,
    #[var(rename = view_plane_distance, get = get_view_plane_distance, no_set)]
    view_plane_distance_: PhantomVar<f64>,
    #[var(rename = window_width, get = get_window_width, no_set)]
    window_width_: PhantomVar<f64>,
    #[var(rename = window_height, get = get_window_height, no_set)]
    window_height_: PhantomVar<f64>,
    #[var(rename = front_clip, get = get_front_clip, no_set)]
    front_clip_: PhantomVar<f64>,
    #[var(rename = back_clip, get = get_back_clip, no_set)]
    back_clip_: PhantomVar<f64>,
    #[var(rename = clip_planes, get = get_clip_planes, no_set)]
    clip_planes_: PhantomVar<Array<VarDictionary>>,
    #[var(rename = items, get = get_items, no_set)]
    items_: PhantomVar<PackedInt64Array>,
}

impl CadaclysmPmiView {
    pub(crate) fn wrap(view: sdk::PmiView) -> Gd<Self> {
        Gd::from_object(Self {
            view,
            index_: PhantomVar::default(),
            name_: PhantomVar::default(),
            eye_: PhantomVar::default(),
            direction_: PhantomVar::default(),
            up_: PhantomVar::default(),
            perspective_: PhantomVar::default(),
            view_plane_distance_: PhantomVar::default(),
            window_width_: PhantomVar::default(),
            window_height_: PhantomVar::default(),
            front_clip_: PhantomVar::default(),
            back_clip_: PhantomVar::default(),
            clip_planes_: PhantomVar::default(),
            items_: PhantomVar::default(),
        })
    }
}

#[godot_api]
impl CadaclysmPmiView {
    #[func]
    fn get_index(&self) -> i64 {
        i64::from(self.view.index)
    }

    #[func]
    fn get_name(&self) -> GString {
        gs(&self.view.name)
    }

    #[func]
    fn get_eye(&self) -> Vector3 {
        vector3_64(self.view.eye)
    }

    #[func]
    fn get_direction(&self) -> Vector3 {
        vector3_64(self.view.direction)
    }

    #[func]
    fn get_up(&self) -> Vector3 {
        vector3_64(self.view.up)
    }

    #[func]
    fn get_perspective(&self) -> bool {
        self.view.perspective
    }

    #[func]
    fn get_view_plane_distance(&self) -> f64 {
        self.view.view_plane_distance
    }

    #[func]
    fn get_window_width(&self) -> f64 {
        self.view.window_width
    }

    #[func]
    fn get_window_height(&self) -> f64 {
        self.view.window_height
    }

    #[func]
    fn get_front_clip(&self) -> f64 {
        self.view.front_clip.unwrap_or(f64::NAN)
    }

    #[func]
    fn get_back_clip(&self) -> f64 {
        self.view.back_clip.unwrap_or(f64::NAN)
    }

    #[func]
    fn get_clip_planes(&self) -> Array<VarDictionary> {
        self.view
            .clip_planes
            .iter()
            .map(|p| dict(&[("point", vector3_64(p.point).to_variant()), ("normal", vector3_64(p.normal).to_variant())]))
            .collect()
    }

    #[func]
    fn get_items(&self) -> PackedInt64Array {
        self.view.items.iter().map(|&i| i64::from(i)).collect()
    }
}

// ---- Work schedules ----------------------------------------------------------------------

/// A date as Godot reads one: seconds since 1970-01-01T00:00, `NAN` where the file gives none.
fn date(value: Option<f64>) -> f64 {
    value.unwrap_or(f64::NAN)
}

/// A building's programme: an `IfcWorkSchedule` and the tasks it controls. From
/// `CadaclysmScene.schedules`. `at` says what each element it names is doing on a date.
/// Dates are seconds since 1970-01-01T00:00, no zone: read them with
/// `Time.get_datetime_string_from_unix_time(int(seconds))`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmWorkSchedule {
    shared: Shared,
    index: u32,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(get = get_name, no_set)]
    name: PhantomVar<GString>,
    #[var(get = get_identification, no_set)]
    identification: PhantomVar<GString>,
    #[var(get = get_kind, no_set)]
    kind: PhantomVar<GString>,
    #[var(get = get_kind_name, no_set)]
    kind_name: PhantomVar<GString>,
    #[var(get = get_start, no_set)]
    start: PhantomVar<f64>,
    #[var(get = get_finish, no_set)]
    finish: PhantomVar<f64>,
    #[var(get = get_tasks, no_set)]
    tasks: PhantomVar<Array<Gd<CadaclysmTask>>>,
    #[var(get = get_links, no_set)]
    links: PhantomVar<Array<Gd<CadaclysmTaskLink>>>,
}

impl CadaclysmWorkSchedule {
    fn wrap(shared: Shared, index: u32) -> Gd<CadaclysmWorkSchedule> {
        Gd::from_object(CadaclysmWorkSchedule {
            shared,
            index,
            index_: PhantomVar::default(),
            name: PhantomVar::default(),
            identification: PhantomVar::default(),
            kind: PhantomVar::default(),
            kind_name: PhantomVar::default(),
            start: PhantomVar::default(),
            finish: PhantomVar::default(),
            tasks: PhantomVar::default(),
            links: PhantomVar::default(),
        })
    }

    fn with<R>(&self, f: impl FnOnce(&sdk::WorkSchedule<'_>) -> R) -> Option<R> {
        with_scene(&self.shared, |s| s.schedule(self.index as usize).map(|w| f(&w))).flatten()
    }
}

#[godot_api]
impl CadaclysmWorkSchedule {
    #[func]
    fn get_index(&self) -> i64 {
        self.index as i64
    }

    /// Its name, else its identification, else `schedule #k` (k from 1, in file order).
    #[func]
    fn get_name(&self) -> GString {
        gs(self.with(|s| s.name.clone()).unwrap_or_default())
    }

    /// Its identification, `""` where none.
    #[func]
    fn get_identification(&self) -> GString {
        gs(self.with(|s| s.identification.clone()).unwrap_or_default())
    }

    /// `"planned"`, `"actual"`, `"baseline"`, `"notdefined"` or `"other"`.
    #[func]
    fn get_kind(&self) -> GString {
        gs(self.with(|s| s.kind.name()).unwrap_or_default())
    }

    /// The text of a user-defined kind (`kind == "other"`); `""` otherwise.
    #[func]
    fn get_kind_name(&self) -> GString {
        gs(self.with(|s| s.kind_name.clone()).unwrap_or_default())
    }

    /// The schedule's start, `NAN` where the file gives none.
    #[func]
    fn get_start(&self) -> f64 {
        date(self.with(|s| s.start).flatten())
    }

    /// The schedule's finish, `NAN` where the file gives none.
    #[func]
    fn get_finish(&self) -> f64 {
        date(self.with(|s| s.finish).flatten())
    }

    /// Its tasks, in file order.
    #[func]
    fn get_tasks(&self) -> Array<Gd<CadaclysmTask>> {
        let count = self.with(|s| s.tasks().len()).unwrap_or_default();
        (0..count as u32).map(|i| CadaclysmTask::wrap(self.shared.clone(), self.index, i)).collect()
    }

    /// Its task links (`IfcRelSequence`), in file order.
    #[func]
    fn get_links(&self) -> Array<Gd<CadaclysmTaskLink>> {
        let rows = self
            .with(|s| {
                s.links()
                    .into_iter()
                    .map(|l| (l.from.index, l.to.index, l.kind.name(), l.kind_name, l.lag))
                    .collect::<Vec<_>>()
            })
            .unwrap_or_default();
        rows.into_iter()
            .map(|(from, to, kind, kind_name, lag)| {
                Gd::from_object(CadaclysmTaskLink {
                    from: CadaclysmTask::wrap(self.shared.clone(), self.index, from),
                    to: CadaclysmTask::wrap(self.shared.clone(), self.index, to),
                    kind,
                    kind_name,
                    lag,
                    from_: PhantomVar::default(),
                    to_: PhantomVar::default(),
                    kind_: PhantomVar::default(),
                    kind_name_: PhantomVar::default(),
                    lag_: PhantomVar::default(),
                })
            })
            .collect()
    }

    /// What each element this schedule names is doing on `date` (seconds since
    /// 1970-01-01T00:00), in node order, as an array of `CadaclysmElementState`; elements
    /// no task names are not listed. `dates` is `"scheduled"` or `"actual"` -- which of a
    /// task's dates to play.
    ///
    /// `null` for a `date` that is not finite or any other `dates`; `Cadaclysm.last_error()`
    /// says why.
    #[func]
    fn at(&self, date: f64, #[opt(default = "scheduled")] dates: GString) -> Variant {
        let which = match dates.to_string().as_str() {
            "scheduled" => sdk::Dates::Scheduled,
            "actual" => sdk::Dates::Actual,
            _ => {
                fail::<()>("dates must be 'scheduled' or 'actual'");
                return Variant::nil();
            }
        };
        let result = self.with(|s| {
            s.at(date, which).map(|rows| rows.into_iter().map(|e| (e.node.index(), e.phase.name(), e.progress, e.variance)).collect::<Vec<_>>())
        });
        match result.and_then(ok) {
            Some(rows) => {
                let states: Array<Gd<CadaclysmElementState>> = rows
                    .into_iter()
                    .map(|(node, phase, progress, variance)| {
                        Gd::from_object(CadaclysmElementState {
                            node: CadaclysmNode::wrap(self.shared.clone(), node),
                            phase,
                            progress,
                            variance,
                            node_: PhantomVar::default(),
                            phase_: PhantomVar::default(),
                            progress_: PhantomVar::default(),
                            variance_: PhantomVar::default(),
                        })
                    })
                    .collect();
                states.to_variant()
            }
            None => Variant::nil(),
        }
    }
}

/// A repeating set of days (and times of day) in a `CadaclysmWorkTime`'s pattern
/// (`IfcRecurrencePattern`). `kind` is `"DAILY"`, `"WEEKLY"`, `"MONTHLY_BY_DAY_OF_MONTH"`,
/// `"MONTHLY_BY_POSITION"`, `"BY_DAY_COUNT"`, `"BY_WEEKDAY_COUNT"`,
/// `"YEARLY_BY_DAY_OF_MONTH"` or `"YEARLY_BY_POSITION"`. `days` (1..31), `weekdays`
/// (1 = Monday .. 7 = Sunday) and `months` (1..12) are sorted arrays of ints; `position`,
/// `interval` and `occurrences` are ints, `null` where none; `periods` is an array of
/// `[start, end]` pairs in seconds after midnight, empty for all day.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmRecurrence {
    pattern: sdk::Recurrence,
    #[var(get = get_kind, no_set)]
    kind: PhantomVar<GString>,
    #[var(get = get_days, no_set)]
    days: PhantomVar<VarArray>,
    #[var(get = get_weekdays, no_set)]
    weekdays: PhantomVar<VarArray>,
    #[var(get = get_months, no_set)]
    months: PhantomVar<VarArray>,
    #[var(get = get_position, no_set)]
    position: PhantomVar<Variant>,
    #[var(get = get_interval, no_set)]
    interval: PhantomVar<Variant>,
    #[var(get = get_occurrences, no_set)]
    occurrences: PhantomVar<Variant>,
    #[var(get = get_periods, no_set)]
    periods: PhantomVar<VarArray>,
}

fn ints(values: &[u8]) -> VarArray {
    values.iter().map(|&v| (v as i64).to_variant()).collect()
}

fn maybe_int(value: Option<i64>) -> Variant {
    match value {
        Some(v) => v.to_variant(),
        None => Variant::nil(),
    }
}

/// `[start, end]` pairs as an array of two-float arrays.
fn pairs(values: &[(f64, f64)]) -> VarArray {
    values.iter().map(|&(a, b)| VarArray::from(&[a.to_variant(), b.to_variant()]).to_variant()).collect()
}

#[godot_api]
impl CadaclysmRecurrence {
    #[func]
    fn get_kind(&self) -> GString {
        gs(self.pattern.kind.name())
    }

    #[func]
    fn get_days(&self) -> VarArray {
        ints(&self.pattern.days)
    }

    #[func]
    fn get_weekdays(&self) -> VarArray {
        ints(&self.pattern.weekdays)
    }

    #[func]
    fn get_months(&self) -> VarArray {
        ints(&self.pattern.months)
    }

    #[func]
    fn get_position(&self) -> Variant {
        maybe_int(self.pattern.position.map(i64::from))
    }

    #[func]
    fn get_interval(&self) -> Variant {
        maybe_int(self.pattern.interval.map(i64::from))
    }

    #[func]
    fn get_occurrences(&self) -> Variant {
        maybe_int(self.pattern.occurrences.map(i64::from))
    }

    #[func]
    fn get_periods(&self) -> VarArray {
        pairs(&self.pattern.periods)
    }
}

/// A repeating set of working (or, among a calendar's `exceptions`, non-working) periods,
/// valid between two dates (`IfcWorkTime`). `start` and `finish` are midnight of their day,
/// in seconds since 1970-01-01T00:00, `NAN` for an open end; the finish day is included.
/// `pattern` is a `CadaclysmRecurrence`, `null` for every day of the range, all day.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmWorkTime {
    time: sdk::WorkTime,
    #[var(get = get_name, no_set)]
    name: PhantomVar<GString>,
    #[var(get = get_start, no_set)]
    start: PhantomVar<f64>,
    #[var(get = get_finish, no_set)]
    finish: PhantomVar<f64>,
    #[var(get = get_pattern, no_set)]
    pattern: PhantomVar<Option<Gd<CadaclysmRecurrence>>>,
}

#[godot_api]
impl CadaclysmWorkTime {
    #[func]
    fn get_name(&self) -> GString {
        gs(&self.time.name)
    }

    #[func]
    fn get_start(&self) -> f64 {
        date(self.time.start)
    }

    #[func]
    fn get_finish(&self) -> f64 {
        date(self.time.finish)
    }

    #[func]
    fn get_pattern(&self) -> Option<Gd<CadaclysmRecurrence>> {
        self.time.pattern.clone().map(|pattern| {
            Gd::from_object(CadaclysmRecurrence {
                pattern,
                kind: PhantomVar::default(),
                days: PhantomVar::default(),
                weekdays: PhantomVar::default(),
                months: PhantomVar::default(),
                position: PhantomVar::default(),
                interval: PhantomVar::default(),
                occurrences: PhantomVar::default(),
                periods: PhantomVar::default(),
            })
        })
    }
}

/// When work happens (`IfcWorkCalendar`). From `CadaclysmScene.calendars` or
/// `CadaclysmTask.calendar`.
///
/// `kind` is `"FIRSTSHIFT"`, `"SECONDSHIFT"`, `"THIRDSHIFT"`, `"NOTDEFINED"` or
/// `"USERDEFINED"` (`kind_name` is a user-defined one's text, `""` otherwise). `working`
/// and `exceptions` are arrays of `CadaclysmWorkTime`, in file order. Dates are seconds
/// since 1970-01-01T00:00. The queries return `null` for a date that is not finite or a
/// `from` after `to`; `Cadaclysm.last_error()` says why.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmWorkCalendar {
    shared: Shared,
    index: u32,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(get = get_name, no_set)]
    name: PhantomVar<GString>,
    #[var(get = get_identification, no_set)]
    identification: PhantomVar<GString>,
    #[var(get = get_kind, no_set)]
    kind: PhantomVar<GString>,
    #[var(get = get_kind_name, no_set)]
    kind_name: PhantomVar<GString>,
    #[var(get = get_working, no_set)]
    working: PhantomVar<Array<Gd<CadaclysmWorkTime>>>,
    #[var(get = get_exceptions, no_set)]
    exceptions: PhantomVar<Array<Gd<CadaclysmWorkTime>>>,
}

impl CadaclysmWorkCalendar {
    fn wrap(shared: Shared, index: u32) -> Gd<CadaclysmWorkCalendar> {
        Gd::from_object(CadaclysmWorkCalendar {
            shared,
            index,
            index_: PhantomVar::default(),
            name: PhantomVar::default(),
            identification: PhantomVar::default(),
            kind: PhantomVar::default(),
            kind_name: PhantomVar::default(),
            working: PhantomVar::default(),
            exceptions: PhantomVar::default(),
        })
    }

    fn with<R>(&self, f: impl FnOnce(&sdk::WorkCalendar<'_>) -> R) -> Option<R> {
        with_scene(&self.shared, |s| s.calendar(self.index as usize).map(|c| f(&c))).flatten()
    }

    fn times(times: Vec<sdk::WorkTime>) -> Array<Gd<CadaclysmWorkTime>> {
        times
            .into_iter()
            .map(|time| {
                Gd::from_object(CadaclysmWorkTime {
                    time,
                    name: PhantomVar::default(),
                    start: PhantomVar::default(),
                    finish: PhantomVar::default(),
                    pattern: PhantomVar::default(),
                })
            })
            .collect()
    }
}

#[godot_api]
impl CadaclysmWorkCalendar {
    #[func]
    fn get_index(&self) -> i64 {
        self.index as i64
    }

    /// Its name, else its identification, else `calendar #k` (k from 1, in file order).
    #[func]
    fn get_name(&self) -> GString {
        gs(self.with(|c| c.name.clone()).unwrap_or_default())
    }

    /// Its identification, `""` where none.
    #[func]
    fn get_identification(&self) -> GString {
        gs(self.with(|c| c.identification.clone()).unwrap_or_default())
    }

    /// `"FIRSTSHIFT"`, `"SECONDSHIFT"`, `"THIRDSHIFT"`, `"NOTDEFINED"` or `"USERDEFINED"`.
    #[func]
    fn get_kind(&self) -> GString {
        gs(self.with(|c| c.kind.name()).unwrap_or_default())
    }

    /// The text of a user-defined kind (`kind == "USERDEFINED"`); `""` otherwise.
    #[func]
    fn get_kind_name(&self) -> GString {
        gs(self.with(|c| c.kind_name.clone()).unwrap_or_default())
    }

    /// Its working times, in file order.
    #[func]
    fn get_working(&self) -> Array<Gd<CadaclysmWorkTime>> {
        Self::times(self.with(|c| c.working.clone()).unwrap_or_default())
    }

    /// Its exception (non-working) times, in file order.
    #[func]
    fn get_exceptions(&self) -> Array<Gd<CadaclysmWorkTime>> {
        Self::times(self.with(|c| c.exceptions.clone()).unwrap_or_default())
    }

    /// The working periods overlapping `from`..`to`, clipped to it, sorted and merged: an
    /// array of `[start, end]` pairs, no two touching or overlapping. `null` for a date that
    /// is not finite or a `from` after `to`.
    #[func]
    fn working_periods(&self, from: f64, to: f64) -> Variant {
        match self.with(|c| c.working_periods(from, to)).and_then(ok) {
            Some(periods) => pairs(&periods).to_variant(),
            None => Variant::nil(),
        }
    }

    /// The working seconds in `from`..`to`. `null` for a date that is not finite or a `from`
    /// after `to`.
    #[func]
    fn working_seconds(&self, from: f64, to: f64) -> Variant {
        match self.with(|c| c.working_seconds(from, to)).and_then(ok) {
            Some(seconds) => seconds.to_variant(),
            None => Variant::nil(),
        }
    }

    /// The date `days` working days and then `seconds` of working time after `from` (before
    /// it, when negative). A forward result landing at the start of a working day is the end
    /// of the previous one. `null` for a date that is not finite or when no working time lies
    /// within 100 years.
    #[func]
    fn add_work(&self, from: f64, days: f64, #[opt(default = 0.0)] seconds: f64) -> Variant {
        match self.with(|c| c.add_work(from, days, seconds)).and_then(ok) {
            Some(date) => date.to_variant(),
            None => Variant::nil(),
        }
    }
}

/// One task of a `CadaclysmWorkSchedule`. From `CadaclysmWorkSchedule.tasks`.
///
/// `kind` is `"attendance"`, `"construction"`, `"demolition"`, `"dismantle"`, `"disposal"`,
/// `"installation"`, `"logistic"`, `"maintenance"`, `"move"`, `"operation"`, `"removal"`,
/// `"renovation"`, `"notdefined"` or `"other"`; `kind_name` is the text of a user-defined
/// one. `parent` is the summary task nesting it, `null` at the top. `nodes` are the nodes
/// it builds or removes.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmTask {
    shared: Shared,
    schedule: u32,
    index: u32,
    #[var(rename = index, get = get_index, no_set)]
    index_: PhantomVar<i64>,
    #[var(get = get_schedule_index, no_set)]
    schedule_index: PhantomVar<i64>,
    #[var(get = get_calendar_index, no_set)]
    calendar_index: PhantomVar<Variant>,
    #[var(get = get_calendar, no_set)]
    calendar: PhantomVar<Option<Gd<CadaclysmWorkCalendar>>>,
    #[var(get = get_name, no_set)]
    name: PhantomVar<GString>,
    #[var(get = get_identification, no_set)]
    identification: PhantomVar<GString>,
    #[var(get = get_kind, no_set)]
    kind: PhantomVar<GString>,
    #[var(get = get_kind_name, no_set)]
    kind_name: PhantomVar<GString>,
    #[var(get = get_status, no_set)]
    status: PhantomVar<GString>,
    #[var(get = get_milestone, no_set)]
    milestone: PhantomVar<bool>,
    #[var(get = get_parent, no_set)]
    parent: PhantomVar<Option<Gd<CadaclysmTask>>>,
    #[var(get = get_time, no_set)]
    time: PhantomVar<Gd<CadaclysmTaskTime>>,
    #[var(get = get_nodes, no_set)]
    nodes: PhantomVar<Array<Gd<CadaclysmNode>>>,
}

impl CadaclysmTask {
    fn wrap(shared: Shared, schedule: u32, index: u32) -> Gd<CadaclysmTask> {
        Gd::from_object(CadaclysmTask {
            shared,
            schedule,
            index,
            index_: PhantomVar::default(),
            schedule_index: PhantomVar::default(),
            calendar_index: PhantomVar::default(),
            calendar: PhantomVar::default(),
            name: PhantomVar::default(),
            identification: PhantomVar::default(),
            kind: PhantomVar::default(),
            kind_name: PhantomVar::default(),
            status: PhantomVar::default(),
            milestone: PhantomVar::default(),
            parent: PhantomVar::default(),
            time: PhantomVar::default(),
            nodes: PhantomVar::default(),
        })
    }

    fn with<R>(&self, f: impl FnOnce(&sdk::Task<'_>) -> R) -> Option<R> {
        with_scene(&self.shared, |s| {
            let task = s.schedule(self.schedule as usize)?.task(self.index as usize)?;
            Some(f(&task))
        })
        .flatten()
    }
}

#[godot_api]
impl CadaclysmTask {
    #[func]
    fn get_index(&self) -> i64 {
        self.index as i64
    }

    /// The index of the work schedule this task belongs to (`scene.schedules[i]`).
    #[func]
    fn get_schedule_index(&self) -> i64 {
        self.schedule as i64
    }

    /// The index of the work calendar this task works on (`scene.calendars[i]`), `null`
    /// where it has none.
    #[func]
    fn get_calendar_index(&self) -> Variant {
        match self.with(|t| t.calendar_index()).flatten() {
            Some(i) => (i as i64).to_variant(),
            None => Variant::nil(),
        }
    }

    /// The work calendar this task works on, `null` where it has none.
    #[func]
    fn get_calendar(&self) -> Option<Gd<CadaclysmWorkCalendar>> {
        self.with(|t| t.calendar_index()).flatten().map(|c| CadaclysmWorkCalendar::wrap(self.shared.clone(), c))
    }

    /// Its name.
    #[func]
    fn get_name(&self) -> GString {
        gs(self.with(|t| t.name.clone()).unwrap_or_default())
    }

    /// Its identification, `""` where none.
    #[func]
    fn get_identification(&self) -> GString {
        gs(self.with(|t| t.identification.clone()).unwrap_or_default())
    }

    /// Its kind: see the class description.
    #[func]
    fn get_kind(&self) -> GString {
        gs(self.with(|t| t.kind.name()).unwrap_or_default())
    }

    /// The text of a user-defined kind (`kind == "other"`); `""` otherwise.
    #[func]
    fn get_kind_name(&self) -> GString {
        gs(self.with(|t| t.kind_name.clone()).unwrap_or_default())
    }

    /// Its status as the file writes it, `""` where none.
    #[func]
    fn get_status(&self) -> GString {
        gs(self.with(|t| t.status.clone()).unwrap_or_default())
    }

    /// Whether it is a milestone.
    #[func]
    fn get_milestone(&self) -> bool {
        self.with(|t| t.milestone).unwrap_or_default()
    }

    /// The summary task nesting it, `null` at the top.
    #[func]
    fn get_parent(&self) -> Option<Gd<CadaclysmTask>> {
        self.with(|t| t.parent().map(|p| p.index)).flatten().map(|i| CadaclysmTask::wrap(self.shared.clone(), self.schedule, i))
    }

    /// Every date pair it gives.
    #[func]
    fn get_time(&self) -> Gd<CadaclysmTaskTime> {
        let time = self.with(|t| t.time).unwrap_or_default();
        Gd::from_object(CadaclysmTaskTime {
            time,
            schedule_start: PhantomVar::default(),
            schedule_finish: PhantomVar::default(),
            early_start: PhantomVar::default(),
            early_finish: PhantomVar::default(),
            late_start: PhantomVar::default(),
            late_finish: PhantomVar::default(),
            actual_start: PhantomVar::default(),
            actual_finish: PhantomVar::default(),
            duration: PhantomVar::default(),
            duration_kind: PhantomVar::default(),
            work_duration: PhantomVar::default(),
        })
    }

    /// The nodes it builds or removes (sorted, no repeats).
    #[func]
    fn get_nodes(&self) -> Array<Gd<CadaclysmNode>> {
        self.with(|t| t.nodes().iter().map(|n| n.index()).collect::<Vec<u32>>())
            .unwrap_or_default()
            .into_iter()
            .map(|i| CadaclysmNode::wrap(self.shared.clone(), i))
            .collect()
    }
}

/// Every date pair a task gives, each `NAN` where the file gives none: seconds since
/// 1970-01-01T00:00 (`duration` is in seconds). From `CadaclysmTask.time`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmTaskTime {
    time: sdk::TaskTime,
    #[var(get = get_schedule_start, no_set)]
    schedule_start: PhantomVar<f64>,
    #[var(get = get_schedule_finish, no_set)]
    schedule_finish: PhantomVar<f64>,
    #[var(get = get_early_start, no_set)]
    early_start: PhantomVar<f64>,
    #[var(get = get_early_finish, no_set)]
    early_finish: PhantomVar<f64>,
    #[var(get = get_late_start, no_set)]
    late_start: PhantomVar<f64>,
    #[var(get = get_late_finish, no_set)]
    late_finish: PhantomVar<f64>,
    #[var(get = get_actual_start, no_set)]
    actual_start: PhantomVar<f64>,
    #[var(get = get_actual_finish, no_set)]
    actual_finish: PhantomVar<f64>,
    #[var(get = get_duration, no_set)]
    duration: PhantomVar<f64>,
    #[var(get = get_duration_kind, no_set)]
    duration_kind: PhantomVar<Variant>,
    #[var(get = get_work_duration, no_set)]
    work_duration: PhantomVar<Variant>,
}

#[godot_api]
impl CadaclysmTaskTime {
    #[func]
    fn get_schedule_start(&self) -> f64 {
        date(self.time.schedule_start)
    }

    #[func]
    fn get_schedule_finish(&self) -> f64 {
        date(self.time.schedule_finish)
    }

    #[func]
    fn get_early_start(&self) -> f64 {
        date(self.time.early_start)
    }

    #[func]
    fn get_early_finish(&self) -> f64 {
        date(self.time.early_finish)
    }

    #[func]
    fn get_late_start(&self) -> f64 {
        date(self.time.late_start)
    }

    #[func]
    fn get_late_finish(&self) -> f64 {
        date(self.time.late_finish)
    }

    #[func]
    fn get_actual_start(&self) -> f64 {
        date(self.time.actual_start)
    }

    #[func]
    fn get_actual_finish(&self) -> f64 {
        date(self.time.actual_finish)
    }

    /// The task's duration in seconds.
    #[func]
    fn get_duration(&self) -> f64 {
        date(self.time.duration)
    }

    /// How the duration is counted: `"ELAPSEDTIME"`, `"WORKTIME"` or `"NOTDEFINED"`; `null`
    /// where the file gives none.
    #[func]
    fn get_duration_kind(&self) -> Variant {
        match self.time.duration_kind {
            Some(kind) => gs(kind.name()).to_variant(),
            None => Variant::nil(),
        }
    }

    /// The duration in working time, `{"days": ..., "seconds": ...}`: that many working
    /// days, then that many seconds of working time; `null` where there is none.
    #[func]
    fn get_work_duration(&self) -> Variant {
        match self.time.work_duration {
            Some(w) => dict(&[("days", w.days.to_variant()), ("seconds", w.seconds.to_variant())]).to_variant(),
            None => Variant::nil(),
        }
    }
}

/// A sequence between two tasks of one schedule. From `CadaclysmWorkSchedule.links`.
///
/// `from` is the predecessor, `to` the successor; `kind` is `"finish_start"`,
/// `"start_start"`, `"finish_finish"`, `"start_finish"`, `"notdefined"` or `"other"`
/// (`kind_name` is the text of a user-defined one, `""` otherwise); `lag` is the time lag
/// in seconds, `NAN` where the file gives none.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmTaskLink {
    from: Gd<CadaclysmTask>,
    to: Gd<CadaclysmTask>,
    kind: &'static str,
    kind_name: String,
    lag: Option<f64>,
    #[var(rename = from, get = get_from, no_set)]
    from_: PhantomVar<Gd<CadaclysmTask>>,
    #[var(rename = to, get = get_to, no_set)]
    to_: PhantomVar<Gd<CadaclysmTask>>,
    #[var(rename = kind, get = get_kind, no_set)]
    kind_: PhantomVar<GString>,
    #[var(rename = kind_name, get = get_kind_name, no_set)]
    kind_name_: PhantomVar<GString>,
    #[var(rename = lag, get = get_lag, no_set)]
    lag_: PhantomVar<f64>,
}

#[godot_api]
impl CadaclysmTaskLink {
    /// The predecessor.
    #[func]
    fn get_from(&self) -> Gd<CadaclysmTask> {
        self.from.clone()
    }

    /// The successor.
    #[func]
    fn get_to(&self) -> Gd<CadaclysmTask> {
        self.to.clone()
    }

    #[func]
    fn get_kind(&self) -> GString {
        gs(self.kind)
    }

    #[func]
    fn get_kind_name(&self) -> GString {
        gs(&self.kind_name)
    }

    #[func]
    fn get_lag(&self) -> f64 {
        date(self.lag)
    }
}

/// What one element is doing on a date: `CadaclysmWorkSchedule.at`'s rows.
///
/// `node` is the `CadaclysmNode`; `phase` is `"unbuilt"`, `"building"`, `"built"`,
/// `"demolishing"` or `"demolished"`; `progress` is 0..1 through the window that governs
/// the phase; and `variance` is the seconds late (positive) or early (negative) against
/// the schedule, `NAN` where there is none to give.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmElementState {
    node: Gd<CadaclysmNode>,
    phase: &'static str,
    progress: f64,
    variance: Option<f64>,
    #[var(rename = node, get = get_node, no_set)]
    node_: PhantomVar<Gd<CadaclysmNode>>,
    #[var(rename = phase, get = get_phase, no_set)]
    phase_: PhantomVar<GString>,
    #[var(rename = progress, get = get_progress, no_set)]
    progress_: PhantomVar<f64>,
    #[var(rename = variance, get = get_variance, no_set)]
    variance_: PhantomVar<f64>,
}

#[godot_api]
impl CadaclysmElementState {
    #[func]
    fn get_node(&self) -> Gd<CadaclysmNode> {
        self.node.clone()
    }

    #[func]
    fn get_phase(&self) -> GString {
        gs(self.phase)
    }

    #[func]
    fn get_progress(&self) -> f64 {
        self.progress
    }

    #[func]
    fn get_variance(&self) -> f64 {
        date(self.variance)
    }
}

// ---- CadaclysmPose -----------------------------------------------------------------------

/// A posed mechanism: `CadaclysmScene.pose` or `CadaclysmScene.pose_state`'s answer. The
/// document itself is unchanged.
///
/// Copied eagerly out of the Rust SDK's `sdk::Pose` at construction time (`pose_data`),
/// which itself copies eagerly out of the C handle (ruling 2 of the posing plan): this
/// class holds no C pointer and no scene borrow, so it outlives a `CadaclysmScene.close`.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmPose {
    shared: Shared,
    data: PoseData,
    #[var(get = get_ground, no_set)]
    ground: PhantomVar<Gd<CadaclysmLink>>,
    #[var(get = get_unsolved, no_set)]
    unsolved: PhantomVar<Array<Gd<CadaclysmJoint>>>,
    #[var(get = get_out_of_range, no_set)]
    out_of_range: PhantomVar<Array<VarDictionary>>,
    #[var(get = get_diagnostics, no_set)]
    diagnostics: PhantomVar<PackedStringArray>,
}

impl CadaclysmPose {
    fn wrap(shared: Shared, data: PoseData) -> Gd<CadaclysmPose> {
        Gd::from_object(CadaclysmPose {
            shared,
            data,
            ground: PhantomVar::default(),
            unsolved: PhantomVar::default(),
            out_of_range: PhantomVar::default(),
            diagnostics: PhantomVar::default(),
        })
    }
}

#[godot_api]
impl CadaclysmPose {
    /// What the couplings (gear, rack and pinion, a loop-closing screw) could not solve,
    /// or found disagreeing, in file order, in the kernel's words:
    /// `coupling 'mesh': both 'a' and 'b' are given and disagree by 0.1`.
    #[func]
    fn get_diagnostics(&self) -> PackedStringArray {
        strings(&self.data.diagnostics)
    }

    /// The link held fixed.
    #[func]
    fn get_ground(&self) -> Gd<CadaclysmLink> {
        CadaclysmLink::wrap(self.shared.clone(), self.data.ground)
    }

    /// Joints that close a loop and were not honoured, in file order.
    #[func]
    fn get_unsolved(&self) -> Array<Gd<CadaclysmJoint>> {
        self.data.unsolved.iter().map(|&i| CadaclysmJoint::wrap(self.shared.clone(), i)).collect()
    }

    /// One dictionary per given value that fell outside its freedom's range:
    /// `{"joint": CadaclysmJoint, "freedom": int, "value": float}`.
    #[func]
    fn get_out_of_range(&self) -> Array<VarDictionary> {
        self.data
            .out_of_range
            .iter()
            .map(|&(joint, freedom, value)| {
                dict(&[
                    ("joint", CadaclysmJoint::wrap(self.shared.clone(), joint).to_variant()),
                    ("freedom", (freedom as i64).to_variant()),
                    ("value", value.to_variant()),
                ])
            })
            .collect()
    }

    /// `node`'s posed transform, in the same form `CadaclysmNode.transform` returns.
    #[func]
    fn transform(&self, node: Gd<CadaclysmNode>) -> Transform3D {
        transform(self.raw(&node))
    }

    /// The same matrix as 16 numbers, column-major, exactly as
    /// `CadaclysmNode.raw_transform` lays it out.
    #[func]
    fn raw_transform(&self, node: Gd<CadaclysmNode>) -> PackedFloat64Array {
        PackedFloat64Array::from(&self.raw(&node)[..])
    }
}

impl CadaclysmPose {
    fn raw(&self, node: &Gd<CadaclysmNode>) -> [f64; 16] {
        self.data.transforms[node.bind().index as usize]
    }
}

// ---- CadaclysmMesh -----------------------------------------------------------------------

/// A node's triangles, copied out of the scene: they outlive it.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmMesh {
    data: sdk::MeshData,
    #[var(get = get_positions, no_set)]
    positions: PhantomVar<PackedVector3Array>,
    #[var(get = get_normals, no_set)]
    normals: PhantomVar<PackedVector3Array>,
    #[var(get = get_uvs, no_set)]
    uvs: PhantomVar<PackedVector2Array>,
    #[var(get = get_colors, no_set)]
    colors: PhantomVar<PackedColorArray>,
    #[var(get = get_indices, no_set)]
    indices: PhantomVar<PackedInt32Array>,
    #[var(get = get_vertex_count, no_set)]
    vertex_count: PhantomVar<i64>,
    #[var(get = get_index_count, no_set)]
    index_count: PhantomVar<i64>,
    #[var(get = get_triangle_count, no_set)]
    triangle_count: PhantomVar<i64>,
    #[var(get = get_is_empty, no_set)]
    is_empty: PhantomVar<bool>,
}

impl CadaclysmMesh {
    pub(crate) fn wrap(data: sdk::MeshData) -> Gd<CadaclysmMesh> {
        Gd::from_object(CadaclysmMesh {
            data,
            positions: PhantomVar::default(),
            normals: PhantomVar::default(),
            uvs: PhantomVar::default(),
            colors: PhantomVar::default(),
            indices: PhantomVar::default(),
            vertex_count: PhantomVar::default(),
            index_count: PhantomVar::default(),
            triangle_count: PhantomVar::default(),
            is_empty: PhantomVar::default(),
        })
    }

    fn view(&self) -> sdk::Mesh<'_> {
        sdk::Mesh {
            positions: &self.data.positions,
            normals: self.data.normals.as_deref(),
            uvs: self.data.uvs.as_deref(),
            colors: self.data.colors.as_deref(),
            indices: &self.data.indices,
        }
    }
}

#[godot_api]
impl CadaclysmMesh {
    #[func]
    fn get_positions(&self) -> PackedVector3Array {
        meshes::points(&self.data.positions)
    }

    /// Empty where the mesh has none.
    #[func]
    fn get_normals(&self) -> PackedVector3Array {
        self.data.normals.as_deref().map(meshes::points).unwrap_or_default()
    }

    /// Empty where the mesh has none (open with `uv_world`).
    #[func]
    fn get_uvs(&self) -> PackedVector2Array {
        self.data.uvs.as_deref().map(meshes::uvs).unwrap_or_default()
    }

    /// Empty where the mesh has none (open with `colors`).
    #[func]
    fn get_colors(&self) -> PackedColorArray {
        self.data.colors.as_deref().map(meshes::colors).unwrap_or_default()
    }

    /// Three to a triangle, wound counter-clockwise as the library produces them;
    /// `to_array_mesh` turns them round for Godot.
    #[func]
    fn get_indices(&self) -> PackedInt32Array {
        self.data.indices.iter().map(|&i| i as i32).collect()
    }

    #[func]
    fn get_vertex_count(&self) -> i64 {
        self.data.positions.len() as i64
    }

    #[func]
    fn get_index_count(&self) -> i64 {
        self.data.indices.len() as i64
    }

    #[func]
    fn get_triangle_count(&self) -> i64 {
        self.data.indices.len() as i64 / 3
    }

    #[func]
    fn get_is_empty(&self) -> bool {
        self.view().is_empty()
    }

    /// These triangles as an `ArrayMesh` wound for Godot; `null` when there are none.
    #[func]
    fn to_array_mesh(&self) -> Option<Gd<ArrayMesh>> {
        let mut mesh = meshes::triangles(&self.view())?;
        mesh.surface_set_material(0, &meshes::material_for(None, self.data.colors.is_some()));
        Some(mesh)
    }
}

// ---- CadaclysmPolylines ------------------------------------------------------------------

/// Edges or curves flattened to points: `positions` holds the runs end to end and
/// `counts` says how long each is. Copied out of the scene.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmPolylines {
    positions: Vec<[f32; 3]>,
    counts: Vec<u32>,
    #[var(rename = positions, get = get_positions, no_set)]
    positions_: PhantomVar<PackedVector3Array>,
    #[var(rename = counts, get = get_counts, no_set)]
    counts_: PhantomVar<PackedInt32Array>,
    #[var(get = get_polyline_count, no_set)]
    polyline_count: PhantomVar<i64>,
    #[var(get = get_vertex_count, no_set)]
    vertex_count: PhantomVar<i64>,
    #[var(get = get_is_empty, no_set)]
    is_empty: PhantomVar<bool>,
}

impl CadaclysmPolylines {
    pub(crate) fn from_runs(positions: Vec<[f32; 3]>, counts: Vec<u32>) -> Gd<CadaclysmPolylines> {
        Gd::from_object(CadaclysmPolylines {
            positions,
            counts,
            positions_: PhantomVar::default(),
            counts_: PhantomVar::default(),
            polyline_count: PhantomVar::default(),
            vertex_count: PhantomVar::default(),
            is_empty: PhantomVar::default(),
        })
    }

    fn copy(lines: &sdk::Polylines<'_>) -> Gd<CadaclysmPolylines> {
        CadaclysmPolylines::from_runs(lines.positions.to_vec(), lines.counts.to_vec())
    }

    fn view(&self) -> sdk::Polylines<'_> {
        sdk::Polylines { positions: &self.positions, counts: &self.counts }
    }
}

#[godot_api]
impl CadaclysmPolylines {
    #[func]
    fn get_positions(&self) -> PackedVector3Array {
        meshes::points(&self.positions)
    }

    #[func]
    fn get_counts(&self) -> PackedInt32Array {
        self.counts.iter().map(|&c| c as i32).collect()
    }

    #[func]
    fn get_polyline_count(&self) -> i64 {
        self.counts.len() as i64
    }

    #[func]
    fn get_vertex_count(&self) -> i64 {
        self.positions.len() as i64
    }

    #[func]
    fn get_is_empty(&self) -> bool {
        self.view().is_empty()
    }

    /// Each run as its own array of points.
    #[func]
    fn runs(&self) -> Array<PackedVector3Array> {
        self.view().iter().map(meshes::points).collect()
    }

    /// Every segment as a pair of points, end to end: `ImmediateMesh` or
    /// `draw_multiline` food.
    #[func]
    fn segments(&self) -> PackedVector3Array {
        meshes::points(&self.view().segments())
    }

    /// The same segments as index pairs into `positions`.
    #[func]
    fn segment_indices(&self) -> PackedInt32Array {
        self.view().segment_indices().iter().map(|&i| i as i32).collect()
    }

    /// These lines as a `lines` `ArrayMesh`, unshaded in `colour`; `null` when empty.
    #[func]
    fn to_array_mesh(&self, #[opt(default = Color::from_rgb(0.07, 0.07, 0.08))] colour: Color) -> Option<Gd<ArrayMesh>> {
        let mut mesh = meshes::lines(&[self.view()], None)?;
        mesh.surface_set_material(0, &meshes::edge_material(colour));
        Some(mesh)
    }
}

// ---- CadaclysmBrep -----------------------------------------------------------------------

/// A node's exact B-rep, shared with its scene rather than copied, and kept alive by
/// this object even after the scene closes. `CadaclysmSolid.from_node` takes a node's into
/// the kernel.
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmBrep {
    brep: RefCell<Option<sdk::Brep>>,
}

impl CadaclysmBrep {
    fn with<R>(&self, f: impl FnOnce(&sdk::Brep) -> R) -> Option<R> {
        match self.brep.borrow().as_ref() {
            Some(brep) => Some(f(brep)),
            None => fail("the B-rep was released"),
        }
    }
}

#[godot_api]
impl CadaclysmBrep {
    /// The layout the reader's B-reps are in; the kernel refuses a different one.
    #[func]
    fn layout_id() -> GString {
        gs(ok(sdk::Brep::layout_id()).unwrap_or_default())
    }

    /// The raw `const CadaclysmBrep *`, for another native library.
    #[func]
    fn pointer(&self) -> i64 {
        self.with(|b| b.pointer() as i64).unwrap_or_default()
    }

    /// Whether its faces make a manifold: `{faces, edges, vertices, boundary_edges,
    /// non_manifold_edges, non_manifold_vertices, is_manifold, is_closed}`.
    #[func]
    fn manifold(&self) -> VarDictionary {
        self.with(|b| ok(b.manifold()).map(manifold)).flatten().unwrap_or_default()
    }

    /// What is wrong with this brep, as a Dictionary with `HealthReport`'s keys: `tolerance`,
    /// `rounding`, `extent`, `free_edges` (Dictionaries `{trim, edge, face, wire, partner,
    /// shared_ends, length, gap}`, `edge` and `partner` -1 for none), `wires` (`{first, count,
    /// closed, length, widest_gap}`), `small` (`{kind, index, size}`, `kind` a String),
    /// `loose_edges`, `worst_loose`, `sew_pairs`, `sew_refused`, `sew_worst_gap`, `cracks`
    /// (`{watertight, open, folded, crossings, edges}`, or `null` unless `mesh`) and
    /// `worst_gap`. Nothing moves. `tolerance` is an absolute length; 0 (the default), a
    /// negative, NaN or INF takes the library's default, `1e-4` times the diagonal. A wire's
    /// edges are `free_edges.slice(w.first, w.first + w.count)`. An empty Dictionary on failure
    /// (a released brep), with the reason in `Cadaclysm.last_error()`.
    #[func]
    fn health(&self, #[opt(default = 0.0)] tolerance: f64, #[opt(default = false)] mesh: bool) -> VarDictionary {
        self.with(|b| ok(b.health(heal_tolerance(tolerance), mesh)).map(|r| health_report(&r))).flatten().unwrap_or_default()
    }

    /// This brep with its small features removed, beside what was done, as a Dictionary
    /// `{body, report}`: `body` a new `CadaclysmBrep` (this one is left as it was), `report`
    /// a Dictionary with `HealReport`'s keys -- `tolerance`, `moved`, `guarded`, `fixes`
    /// (`{kind, index, size, moved}`), `refused` (`{kind, index, why, figure}`, `why` a
    /// String), `small_before`, `small_after`, `free_before`, `free_after`, `closed_before`,
    /// `closed_after`, `nonmanifold_before`, `nonmanifold_after`. `edges`, `faces` and `holes`
    /// switch each kind of fix; a kind switched off is refused as `"toggled"`. `tolerance` as
    /// `health`'s. An empty Dictionary on failure, with the reason in `Cadaclysm.last_error()`.
    #[func]
    fn heal(
        &self,
        #[opt(default = 0.0)] tolerance: f64,
        #[opt(default = true)] edges: bool,
        #[opt(default = true)] faces: bool,
        #[opt(default = true)] holes: bool,
    ) -> VarDictionary {
        let kinds = heal_kinds(edges, faces, holes);
        self.with(|b| ok(b.heal(heal_tolerance(tolerance), kinds)))
            .flatten()
            .map(|(brep, report)| healed_pair(Gd::from_object(CadaclysmBrep { brep: RefCell::new(Some(brep)) }).to_variant(), &report))
            .unwrap_or_default()
    }

    /// This brep with its free-form surfaces and edge curves given their analytic kind,
    /// beside what was taken, as a Dictionary `{body, report}`: `body` a new `CadaclysmBrep`
    /// (this one is left as it was), `report` a Dictionary with `RecognizeReport`'s keys --
    /// `tolerance`, `faces` (`{face, kind, deviation}`, `kind` a String), `refused` (`{face,
    /// why, closest}`, `why` a String, `closest` `NAN` for none), `edges` (`{edge, kind,
    /// deviation}`), `edges_left`, `worst_face`, `worst_edge`. A NURBS (or revolved, extruded
    /// or swept) surface that is a plane, cylinder, cone, sphere or torus within `tolerance`
    /// becomes exactly that, and an edge curve that is a line, circle or ellipse likewise;
    /// faces and edges keep their numbers. `tolerance` 0 (the default), a negative, NaN or
    /// INF takes the library's default, `1e-6` of the body's extent. An empty Dictionary on
    /// failure (a released brep), with the reason in `Cadaclysm.last_error()`.
    #[func]
    fn recognize(&self, #[opt(default = 0.0)] tolerance: f64) -> VarDictionary {
        self.with(|b| ok(b.recognize(heal_tolerance(tolerance))))
            .flatten()
            .map(|(brep, report)| recognized_pair(Gd::from_object(CadaclysmBrep { brep: RefCell::new(Some(brep)) }).to_variant(), &report))
            .unwrap_or_default()
    }

    /// How far brep edge `edge` (an id as a free edge or a fix names one) may lie off its
    /// curve: 0 for an exact edge, the distance healing or sewing moved it where that is
    /// recorded, `NAN` when no trim names the id (Godot has no null number). `NAN` too on
    /// failure (a released brep, an id outside 0 to 4294967295), with the reason in
    /// `Cadaclysm.last_error()`.
    #[func]
    fn edge_tolerance(&self, edge: i64) -> f64 {
        let Some(edge) = edge_id(edge) else { return f64::NAN };
        let tolerance = self.with(|b| b.edge_tolerance(edge));
        match tolerance {
            Some(t) => {
                clear_error();
                t.unwrap_or(f64::NAN)
            }
            None => f64::NAN,
        }
    }

    /// Hand the B-rep back now.
    #[func]
    fn release(&self) {
        self.brep.borrow_mut().take();
    }
}

// ---- CadaclysmFemMesh --------------------------------------------------------------------

/// One body meshed for a solver: nodes welded by bits, triangles wound outward, every
/// node tagged with the lowest-dimension B-rep entity it lies on, and every crack
/// reported rather than closed. What `CadaclysmNode.fem_mesh` returns.
///
/// **A handle of its own, and it owns the library memory it reads from.** A
/// `CadaclysmScene.close` neither frees it nor stales it, so it outlives the scene it was
/// built through -- the one thing in this extension that does. `release()` hands it back
/// early; letting the last reference go does the same.
///
/// **Every array here is a copy**, as `CadaclysmMesh`'s and `CadaclysmPolylines`' are:
/// Godot's packed arrays have nowhere to point into the library's memory, so one already
/// in hand cannot go stale and needs no `copy()`. The price runs the other way -- each ask
/// copies again -- so hold the array rather than reading `nodes` inside a loop.
///
/// `nodes` and a vertex's `point` come over as **doubles**, not `Vector3`s: what a solver
/// wants is the f64 the library computed, and Godot's `Vector3` holds floats.
///
/// ```gdscript
/// var mesh := node.fem_mesh(0.01)
/// print(mesh.nodes.size() / 3, " nodes, watertight: ", mesh.watertight)
/// mesh.save_msh("user://part.msh")
/// mesh.release()
/// ```
#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct CadaclysmFemMesh {
    mesh: RefCell<Option<sdk::FemMesh>>,
    #[var(get = get_nodes, no_set)]
    nodes: PhantomVar<PackedFloat64Array>,
    #[var(get = get_triangles, no_set)]
    triangles: PhantomVar<PackedInt32Array>,
    #[var(get = get_triangle_face, no_set)]
    triangle_face: PhantomVar<PackedInt32Array>,
    #[var(get = get_node_kind, no_set)]
    node_kind: PhantomVar<PackedInt32Array>,
    #[var(get = get_node_entity, no_set)]
    node_entity: PhantomVar<PackedInt32Array>,
    #[var(get = get_face_count, no_set)]
    face_count: PhantomVar<i64>,
    #[var(get = get_edges, no_set)]
    edges: PhantomVar<Array<VarDictionary>>,
    #[var(get = get_vertices, no_set)]
    vertices: PhantomVar<Array<VarDictionary>>,
    #[var(get = get_open_edges, no_set)]
    open_edges: PhantomVar<Array<PackedInt64Array>>,
    #[var(get = get_folded_edges, no_set)]
    folded_edges: PhantomVar<Array<PackedInt64Array>>,
    #[var(get = get_crossings, no_set)]
    crossings: PhantomVar<Array<PackedInt64Array>>,
    #[var(get = get_watertight, no_set)]
    watertight: PhantomVar<bool>,
    #[var(get = get_from_mesh, no_set)]
    from_mesh: PhantomVar<bool>,
    #[var(get = get_min_angle, no_set)]
    min_angle: PhantomVar<f64>,
    #[var(get = get_worst_triangle, no_set)]
    worst_triangle: PhantomVar<i64>,
    #[var(get = get_longest_edge, no_set)]
    longest_edge: PhantomVar<f64>,
    #[var(get = get_released, no_set)]
    released: PhantomVar<bool>,
}

impl CadaclysmFemMesh {
    fn wrap(mesh: sdk::FemMesh) -> Gd<CadaclysmFemMesh> {
        Gd::from_object(CadaclysmFemMesh {
            mesh: RefCell::new(Some(mesh)),
            nodes: PhantomVar::default(),
            triangles: PhantomVar::default(),
            triangle_face: PhantomVar::default(),
            node_kind: PhantomVar::default(),
            node_entity: PhantomVar::default(),
            face_count: PhantomVar::default(),
            edges: PhantomVar::default(),
            vertices: PhantomVar::default(),
            open_edges: PhantomVar::default(),
            folded_edges: PhantomVar::default(),
            crossings: PhantomVar::default(),
            watertight: PhantomVar::default(),
            from_mesh: PhantomVar::default(),
            min_angle: PhantomVar::default(),
            worst_triangle: PhantomVar::default(),
            longest_edge: PhantomVar::default(),
            released: PhantomVar::default(),
        })
    }

    /// `f` on the mesh, its answer **by value**: the SDK lends its arrays from the handle,
    /// so a getter copies inside the closure and the borrow ends with it -- which is what
    /// lets every accessor here hand back a Godot array of its own. `CadaclysmBrep::with`
    /// is the same shape over the same kind of handle.
    fn with<R>(&self, f: impl FnOnce(&sdk::FemMesh) -> R) -> Option<R> {
        match self.mesh.borrow().as_ref() {
            Some(mesh) => Some(f(mesh)),
            None => fail("the FEM mesh was released"),
        }
    }
}

#[godot_api]
impl IRefCounted for CadaclysmFemMesh {
    fn to_string(&self) -> GString {
        let text = self.with(|m| {
            format!("FemMesh(nodes={}, triangles={}, watertight={}, from_mesh={})", m.nodes().len(), m.triangles().len(), m.watertight(), m.from_mesh())
        });
        // The only `to_string` in this module that clears the error, and deliberately:
        // `with` on a released handle reports "released" through `fail`, so `print(mesh)`
        // would leave an error no call of the caller's own made. The cost is that
        // `print(mesh)` also clears an error left by an earlier call, which the module's
        // other `to_string`s do not -- read `Cadaclysm.last_error()` before printing.
        clear_error();
        gs(text.unwrap_or_else(|| "FemMesh(released)".to_string()))
    }
}

#[godot_api]
impl CadaclysmFemMesh {
    /// Every node's position, three doubles a node, placed by `CadaclysmNode.fem_mesh`'s
    /// placement and in the space `from_mesh` names. Every node is used by at least one
    /// triangle.
    #[func]
    fn get_nodes(&self) -> PackedFloat64Array {
        self.with(|m| fem_nodes(m.nodes())).unwrap_or_default()
    }

    /// Three node indices a triangle, wound outward -- a mirroring placement is wound
    /// back. Not turned round for Godot: these are a solver's triangles, not a mesh to
    /// draw.
    #[func]
    fn get_triangles(&self) -> PackedInt32Array {
        self.with(|m| fem_triangles(m.triangles())).unwrap_or_default()
    }

    /// Which B-rep face each triangle lies on, one per triangle, into the body's
    /// `face_count` faces.
    #[func]
    fn get_triangle_face(&self) -> PackedInt32Array {
        self.with(|m| fem_indices(m.triangle_face())).unwrap_or_default()
    }

    /// What each node lies on -- `0` a B-rep vertex, `1` an edge, `2` a face -- one per
    /// node: the lowest-dimension entity it lies on, which is the `.msh` format's own
    /// classification rule. `node_entity` says which entity of that kind.
    #[func]
    fn get_node_kind(&self) -> PackedInt32Array {
        self.with(|m| fem_indices(m.node_kind())).unwrap_or_default()
    }

    /// Which vertex, edge or face each node lies on, read by the matching `node_kind`: an
    /// index into `vertices`, into `edges`, or into the body's faces.
    #[func]
    fn get_node_entity(&self) -> PackedInt32Array {
        self.with(|m| fem_indices(m.node_entity())).unwrap_or_default()
    }

    /// The body's faces; `triangle_face` and a `node_kind` of `2` index them. **The same
    /// faces `CadaclysmNode.surfaces` hands over**, in the same order.
    #[func]
    fn get_face_count(&self) -> i64 {
        self.with(|m| i64::from(m.face_count())).unwrap_or_default()
    }

    /// One Dictionary per B-rep edge -- `id`, `nodes`, `runs`, `faces`, `ends`, `closed`,
    /// `seam` -- in the order a `node_kind` of `1` indexes them. Empty for a `from_mesh`
    /// body, which has no B-rep edges at all. One call to the library per edge, so read it
    /// once into a variable.
    #[func]
    fn get_edges(&self) -> Array<VarDictionary> {
        let rows = self.with(|m| {
            ok(m.edges()).map(|edges| edges.iter().map(|e| fem_edge(e.id, e.nodes, e.runs, e.faces, e.ends, e.closed, e.seam)).collect())
        });
        rows.flatten().unwrap_or_default()
    }

    /// One Dictionary per B-rep vertex -- `node`, `point`, `has_position` -- in the order
    /// a `node_kind` of `0` indexes them. Empty for a `from_mesh` body.
    #[func]
    fn get_vertices(&self) -> Array<VarDictionary> {
        let rows = self.with(|m| ok(m.vertices()).map(|found| found.iter().map(|v| fem_vertex(v.node, v.point, v.has_position)).collect()));
        rows.flatten().unwrap_or_default()
    }

    /// Every crack, as `[a, b, brep_edge]`: a directed mesh edge `(a, b)` with no
    /// `(b, a)`, and the B-rep edge both nodes lie on or `NONE` (4294967295) where they
    /// share none. **Empty unless the body's topology is closed -- for a B-rep body**,
    /// whose mesh is otherwise not asked about at all: such a body reports `watertight`
    /// false with this and `folded_edges` both empty, and that trio together says "not
    /// asked", not "nothing found". A `from_mesh` body is the other case: its census
    /// always runs over the welded triangles, so an empty one there really does mean
    /// nothing found.
    #[func]
    fn get_open_edges(&self) -> Array<PackedInt64Array> {
        self.with(|m| ok(m.open_edges()).map(|rows| fem_census(&rows))).flatten().unwrap_or_default()
    }

    /// Every fold, as `open_edges` reports a crack: a directed mesh edge used by more than
    /// one triangle. **A body can be folded without being open** -- a solid no thicker
    /// than a line leaves no hole for an open edge to find -- so a caller that checks
    /// `open_edges` alone calls such a body sound. Empty under the same rule.
    #[func]
    fn get_folded_edges(&self) -> Array<PackedInt64Array> {
        self.with(|m| ok(m.folded_edges()).map(|rows| fem_census(&rows))).flatten().unwrap_or_default()
    }

    /// Every pair of triangles that pass through each other, as `[a, b]` with `a < b`,
    /// sorted: an edge of one through the other's interior. Their B-rep faces are
    /// `triangle_face[a]` and `[b]`.
    ///
    /// **Computed for every body, open or closed.** The census `watertight`, `open_edges`
    /// and `folded_edges` report is topological and cannot see a surface passing through
    /// itself; a mesh is ready for a volume mesher when it is `watertight` **and** this is
    /// empty -- Gmsh refuses one that crosses. A copy.
    #[func]
    fn get_crossings(&self) -> Array<PackedInt64Array> {
        self.with(|m| ok(m.crossings()).map(|rows| fem_crossings(&rows))).flatten().unwrap_or_default()
    }

    /// The welded mesh closes -- every directed mesh edge paired with its reverse and none
    /// used twice -- and, for a B-rep body, so does the topology behind it. **False for
    /// every B-rep body whose topology is not closed**, whose mesh is then not asked
    /// about; read `open_edges` for what an empty census beside a false here does and does
    /// not mean.
    #[func]
    fn get_watertight(&self) -> bool {
        self.with(|m| m.watertight()).unwrap_or_default()
    }

    /// This came from the scene's own mesh rather than from a B-rep: one face, every node
    /// on face `0`, no edges and no vertices. **It is also which space the mesh is in**,
    /// and which contract the census is reporting under -- see `CadaclysmNode.fem_mesh`.
    #[func]
    fn get_from_mesh(&self) -> bool {
        self.with(|m| m.from_mesh()).unwrap_or_default()
    }

    /// The smallest interior angle of any triangle, in radians. There is always one: a
    /// body that meshed to no triangles is a refusal, not a mesh.
    #[func]
    fn get_min_angle(&self) -> f64 {
        self.with(|m| m.min_angle()).unwrap_or_default()
    }

    /// The triangle with that angle, as an index into `triangles`.
    #[func]
    fn get_worst_triangle(&self) -> i64 {
        self.with(|m| i64::from(m.worst_triangle())).unwrap_or_default()
    }

    /// The longest triangle edge, placed. **The figure to check against
    /// `CadaclysmNode.fem_mesh`'s `max_size`, and the only one that says what the mesh
    /// actually is**: `max_size` bounds the boundary segments and merely targets the
    /// interior -- measured at 1.03x on a face whose parameters run unevenly -- and one
    /// small enough beside the body to reach the mesher's own ceilings is not honoured at
    /// all.
    #[func]
    fn get_longest_edge(&self) -> f64 {
        self.with(|m| m.longest_edge()).unwrap_or_default()
    }

    /// Whether `release` has run.
    #[func]
    fn get_released(&self) -> bool {
        self.mesh.borrow().is_none()
    }

    /// The mesh as Gmsh 4.1 ASCII `.msh` text: an entity per B-rep vertex, edge and face,
    /// a volume where the body closes, and a physical group naming each. `""` for a mesh
    /// the writer refuses, naming the field it cannot honour, and for a released handle.
    ///
    /// **On this side of the ABI the library's text is borrowed** -- a slot on the handle,
    /// replaced by the next call on it -- and copied out here, so what comes back is
    /// Godot's own. The kernel library's `CadaclysmSolidFemMesh.msh_text` is the other way
    /// round, an owned string its own wrapper releases; a reader porting one side's
    /// reasoning onto the other leaks or double-frees. No unlicensed notice is printed
    /// here or by `save_msh`: `CadaclysmNode.fem_mesh` gave it when the mesh was built.
    #[func]
    fn msh_text(&self) -> GString {
        gs(self.with(|m| ok(m.msh_text())).flatten().unwrap_or_default())
    }

    /// `msh_text` written to `path` by the library itself: the same bytes from the same
    /// writer, straight to the file rather than through the borrowed slot. A `user://` path
    /// works, and `res://` in the editor -- an exported game's `res://` lives inside its
    /// pack, which nothing can write to. False for a mesh the writer refuses or a file it
    /// cannot write.
    #[func]
    fn save_msh(&self, path: GString) -> bool {
        self.with(|m| ok(m.save_msh(os_path(&path)))).flatten().is_some()
    }

    /// Hand the mesh back now rather than when the last reference goes, as
    /// `CadaclysmBrep.release` does. Idempotent; every accessor then fails with
    /// "released". Nothing taken from it goes stale -- every array was a copy.
    #[func]
    fn release(&self) {
        if let Some(mesh) = self.mesh.borrow_mut().take() {
            // By value, as the SDK's `free` takes it: dropping the handle is the free.
            mesh.free();
        }
    }
}
