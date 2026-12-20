# The kernel: the LuaJIT suite (luajit/test/blacksmith_test.lua, itself the Node.js
# suite) ported, with the same shapes and the same expected numbers, plus what only
# Godot has -- Transform3D frames, ArrayMeshes, AABB bounds.
extends "res://test/suite.gd"

const UP := Vector3(0, 0, 1)
const RIGHT_X := Vector3(1, 0, 0)

const XY := [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
const SCHEMA_AP203 := "schemas/ap203.exp"

func plate_outline() -> CadaclysmProfile:
	return CadaclysmProfile.rect(80, 40).with_hole(CadaclysmProfile.circle(4)).with_hole(CadaclysmProfile.slot([25, 0], 24, 5))

func count_faces(solid: CadaclysmSolid, kind: String) -> Array:
	var out := []
	for i in solid.face_count:
		if solid.face_kind(i) == kind:
			out.append(i)
	return out

func all_near(a, b, tolerance := 1e-9) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if absf(a[i] - b[i]) > tolerance:
			return false
	return true

func v3near(a: Vector3, b: Vector3, tolerance := 1e-6) -> bool:
	return all_near([a.x, a.y, a.z], [b.x, b.y, b.z], tolerance)

# `fails`, after a call that works has cleared the last error: a call that should fail
# and does not then cannot pass on an earlier call's message.
func refuses(f: Callable, pattern := "") -> String:
	CadaclysmBlacksmith.version()
	return fails(f, pattern)

func schema() -> String:
	var r := root()
	return r.path_join(SCHEMA_AP203) if r != "" and FileAccess.file_exists(r.path_join(SCHEMA_AP203)) else ""

func test_the_library_loads():
	var path := CadaclysmBlacksmith.library_path()
	ok(FileAccess.file_exists(path), "library_path names a file: " + path)
	ok(RegEx.create_from_string("cadaclysm[a-z_]*\\.(dll|so|dylib)$").search(path) != null, path)
	ok(RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+").search(CadaclysmBlacksmith.version()) != null, CadaclysmBlacksmith.version())
	ok(RegEx.create_from_string("^\\d{4}-\\d{2}-\\d{2}$").search(CadaclysmBlacksmith.build_date()) != null, CadaclysmBlacksmith.build_date())
	var build: Dictionary = JSON.parse_string(CadaclysmBlacksmith.build())
	ok(build["version"] == CadaclysmBlacksmith.version() and build["date"] == CadaclysmBlacksmith.build_date(), CadaclysmBlacksmith.build())
	ok(build.has("commit") and build.has("branch") and build.has("time"), CadaclysmBlacksmith.build())
	ok(CadaclysmBlacksmith.license_info() != "")
	ok(CadaclysmBlacksmith.license_notice_count() >= 0)
	eq(CadaclysmBlacksmith.load(path), true)
	ok(CadaclysmBlacksmith.brep_layout_id() != "")
	eq(CadaclysmBlacksmith.brep_layout_id(), CadaclysmBrep.layout_id(), "one release, one layout")
	eq(CadaclysmBlacksmith.default_tolerance(), 0.05)
	eq(CadaclysmBlacksmith.fillet_tolerance(), 1e-6)
	refuses(func(): return CadaclysmBlacksmith.license("garbage"))
	eq(CadaclysmBlacksmith.license("garbage"), false)
	if schema() != "":
		eq(CadaclysmBlacksmith.default_schema().replace("\\", "/").to_lower(), schema().replace("\\", "/").to_lower())
	eq(CadaclysmBlacksmith.rgb("#ff0000"), Color(1, 0, 0))
	refuses(func(): return CadaclysmBlacksmith.rgb("#ff00"), "a colour is")

func thread_model() -> Array:
	var joined := CadaclysmSolid.cuboid(10, 10, 10).join(CadaclysmSolid.sphere(6).translate(5, 5, 10), 0.05)
	var cut := joined.cut(CadaclysmSolid.cylinder(2, 30).translate(5, 5, -5), 0.05)
	return [cut.checksum(), cut.mass(0.0)["volume"]]

func test_the_thread_count_is_set_read_back_and_changes_no_answer():
	ok(CadaclysmBlacksmith.set_thread_count(1))
	eq(CadaclysmBlacksmith.thread_count(), 1)
	var one := thread_model()
	ok(CadaclysmBlacksmith.set_thread_count(3))
	eq(CadaclysmBlacksmith.thread_count(), 3)
	ok(CadaclysmBlacksmith.set_thread_count(0))
	ok(CadaclysmBlacksmith.thread_count() >= 1, "every core")
	var every := thread_model()
	eq(every[0], one[0], "checksum on 1 thread vs every core")
	eq(every[1], one[1], "volume on 1 thread vs every core")
	refuses(func(): return CadaclysmBlacksmith.set_thread_count(-1), "set_thread_count: ")
	eq(CadaclysmBlacksmith.set_thread_count(-1), false)
	CadaclysmBlacksmith.set_thread_count(0)

func test_tolerances_unset_is_the_effective_one_and_the_defaults_stay():
	# hole2.3dm, a root sample (scripts/link-samples.py), declares an absolute 0.01 and one degree.
	var hole2 := root().path_join("hole2.3dm") if root() != "" else ""
	if hole2 != "" and FileAccess.file_exists(hole2):
		var scene := CadaclysmScene.open_with(hole2, {"convention": "native"})
		eq(scene.tolerances["absolute"], 0.01)
		eq(scene.tolerances["angular"], deg_to_rad(1.0), "one degree")
		scene.close()
	elif hole2 != "" and OS.get_environment("CADACLYSM_SAMPLES_OPTIONAL") == "":
		failures.append("%s: fixture missing: %s (scripts/link-samples.py)" % [_where(), hole2])
	var block := CadaclysmSolid.cuboid(10, 10, 10)
	var pin := CadaclysmSolid.cylinder(3, 20).translate(0, 0, -5)
	ok(is_nan(block.tolerances()["absolute"]) and is_nan(block.tolerances()["angular"]), "a built solid declares nothing")
	var at := CadaclysmBlacksmith.effective_tolerance([block, pin])
	ok(absf(at - 1e-4 * 20) < 1e-3, "effective %s" % at)
	eq(CadaclysmBlacksmith.effective_tolerance([]), 0.0)
	var unset := block.cut(pin, 0.0)
	var explicit := block.cut(pin, at)
	ok(is_nan(unset.tolerances()["absolute"]), "an unset cut declares nothing")
	eq(unset.mass(1e-7)["volume"], explicit.mass(1e-7)["volume"])
	eq(unset.mesh(0.0).index_count, explicit.mesh(CadaclysmBlacksmith.effective_tolerance([explicit])).index_count, "an unset mesh is the explicit-effective one")
	eq(block.cut(pin).mesh().index_count, block.cut(pin, 0.05).mesh(0.05).index_count, "the default is still 0.05")
	var loose := block.with_tolerances(0.1, deg_to_rad(1.0))
	eq(loose.tolerances()["absolute"], 0.1)
	eq(loose.tolerances()["angular"], deg_to_rad(1.0))
	eq(CadaclysmBlacksmith.effective_tolerance([loose, pin]), 0.1)
	eq(loose.cut(pin, 0.0).tolerances()["absolute"], 0.1, "a verb inherits the loosest declaration")
	ok(is_nan(block.vertex_tolerance(Vector3(5, 5, 5))), "a built cuboid records no vertex tolerance")
	refuses(func(): return block.with_tolerances(-1.0), "solid_with_tolerances: ")
	eq(block.with_tolerances(-1.0), null)

func test_an_error_carries_the_library_text():
	eq(CadaclysmProfile.rect(0, 1), null)
	ok(Cadaclysm.last_error().contains("profile_rect: width and height must be positive"), Cadaclysm.last_error())
	ok(CadaclysmProfile.rect(1, 1) != null)
	eq(Cadaclysm.last_error(), "", "a call that works clears it")

func test_profiles_and_paths_build_and_a_bad_one_fails():
	ok(plate_outline() is CadaclysmProfile)
	ok(CadaclysmProfile.polygon([[0, 0], [10, 0], [0, 10]]) is CadaclysmProfile)
	ok(CadaclysmProfile.polygon(PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(0, 10)])) is CadaclysmProfile)
	var rounded := CadaclysmProfile.path([0, 0]).line_to(10, 0).line_to(10, 8).arc_to(8, 10, [8, 8], true) \
		.line_to(0, 10).line_to(0, 0).end()
	ok(rounded is CadaclysmProfile)
	var p := CadaclysmProfile.path(Vector2(0, 0)).line_to(5, 0)
	ok(p.end_open() is CadaclysmProfile)
	refuses(func(): return p.line_to(1, 1), "path: already ended")
	var builder := CadaclysmProfile.path([0, 0]).line_to(10, 0).bezier_to([12, 2], [12, 8], [10, 10]).line_to(0, 10).line_to(0, 0)
	ok(builder.end() is CadaclysmProfile)
	refuses(func(): return builder.end(), "path: already ended")
	ok(CadaclysmProfile.circle(3).translate(5, 5) is CadaclysmProfile)
	ok(CadaclysmPath.begin([0, 0]) is CadaclysmPath)
	refuses(func(): return CadaclysmPath.begin([0, 0, 0]), "path: start: expected 2 numbers, got 3")
	# A NURBS segment: a quadratic arc-like piece, then closed.
	var nurbs := CadaclysmProfile.path([0, 0]).nurbs_to([[5, 5], [10, 0]], [0, 0, 0, 1, 1, 1], 2, PackedFloat64Array([1, 0.7, 1])) \
		.line_to(0, 0).end()
	eq(CadaclysmSolid.extrude(nurbs, XY, 1).face_count, 4)
	refuses(func(): return CadaclysmProfile.path([0, 0]).nurbs_to([[5, 5], [10, 0]], [0, 0, 0, 1, 1, 1], 2, PackedFloat64Array([1, 1])), "nurbs_to: 2 weights")

func test_an_abandoned_path_does_not_wedge_the_library():
	CadaclysmProfile.path([0, 0]).line_to(1, 1)   # dropped unfinished: freed with its last reference
	var closed := CadaclysmProfile.path([0, 0]).line_to(1, 0).line_to(1, 1).line_to(0, 1).line_to(0, 0).end()
	ok(closed is CadaclysmProfile)
	var open := CadaclysmProfile.path([0, 0]).line_to(5, 0)
	open.end_open()
	refuses(func(): return open.end(), "path: already ended")
	for i in 500:
		CadaclysmProfile.path([0, 0]).line_to(1, 0).line_to(1, 1).line_to(0, 1).line_to(0, 0).end()
	ok(CadaclysmProfile.rect(1, 1) is CadaclysmProfile)

func test_solids_build_transform_combine_mesh_bound_and_write_step():
	var plate := CadaclysmSolid.extrude(plate_outline(), XY, 6)
	eq(plate.face_count, 12)
	eq(plate.face_kind(0), "plane")
	near(plate.bounds.size.x, 80, 1e-4)
	near(plate.bounds.size.z, 6, 1e-4)
	var raw := plate.raw_bounds()
	eq(raw.size(), 6)
	near(raw[3] - raw[0], 80, 1e-9)
	near(raw[5] - raw[2], 6, 1e-9)
	var mesh := plate.mesh(0.05)
	ok(mesh.vertex_count > 0)
	eq(mesh.normals.size(), mesh.vertex_count)
	eq(mesh.index_count % 3, 0)
	ok(mesh.triangle_count > 0)
	var runs := plate.edge_polylines(0.05)
	ok(runs.polyline_count > 0)
	for r in runs.runs():
		ok(r.size() >= 2)
	for s in [CadaclysmSolid.cuboid(1, 2, 3), CadaclysmSolid.cylinder(1, 2), CadaclysmSolid.cone(1, 2), CadaclysmSolid.sphere(1),
			CadaclysmSolid.torus(3, 1), CadaclysmSolid.wedge(2, 2, 2, 1)]:
		ok(s.face_count > 0)
		s.close()
	refuses(func(): return CadaclysmSolid.cuboid(-1, 1, 1), "cuboid")
	eq(CadaclysmSolid.cuboid(-1, 1, 1), null)
	var big := CadaclysmSolid.cuboid(1, 2, 3).scale(2)
	ok(big != null, "scaled")
	var bb: AABB = big.bounds_at(0.05)
	ok(absf(bb.size.x - 2.0) < 1e-5 and absf(bb.size.z - 6.0) < 1e-5, "scaled bounds")
	eq(CadaclysmSolid.cuboid(1, 1, 1).scale(0), null)
	var pin := CadaclysmSolid.cylinder(4, 10).translate(0, 0, 6).rotate([0, 0, 0], [0, 0, 1], 0.1).place(XY).mirror(XY)
	ok(pin.face_count > 0)
	var part := plate.join(CadaclysmSolid.cuboid(6, 6, 20).translate(30, 10, -5), 0.05)
	ok(part.face_count > plate.face_count)
	ok(plate.join(CadaclysmSolid.cylinder(3, 20).translate(30, 10, -5), 0.05).face_count > plate.face_count)
	ok(plate.cut(CadaclysmSolid.cylinder(3, 20).translate(30, 10, -5)).face_count > 0)
	ok(plate.common(CadaclysmSolid.cuboid(20, 20, 20)).face_count > 0)
	var text := part.step_text(schema(), "mm")
	ok(text.begins_with("ISO-10303-21;"), "STEP text")
	refuses(func(): return part.step_text(schema(), "furlong"), "unit must be one of")
	var stp := tmp("part.stp")
	eq(part.step(stp, schema()), true)
	ok(FileAccess.get_file_as_string(stp).begins_with("ISO-10303-21;"))
	var two := tmp("two.stp")
	# The mirrored pin sits on a left-handed frame; the writer bakes the mirror into
	# the geometry instead of refusing it (faec26ef), so it writes like the upright one.
	eq(CadaclysmBlacksmith.write_step(two, [plate, pin], schema()), true)
	ok(FileAccess.get_file_as_string(two).begins_with("ISO-10303-21;"), "a mirrored solid writes STEP")
	var upright := CadaclysmSolid.cylinder(4, 10).translate(0, 0, 6).rotate([0, 0, 0], [0, 0, 1], 0.1).place(XY)
	eq(CadaclysmBlacksmith.write_step(two, [plate, upright], schema()), true)
	ok(FileAccess.get_file_as_string(two).length() > 0)
	refuses(func(): return CadaclysmBlacksmith.write_step(two, [plate, "nope"]), "write_step: expected CadaclysmSolids")
	# SAT, the same two ways.
	var sat := plate.sat_text("mm")
	ok(sat.begins_with("400 0 1 0"), "SAT text")
	ok(sat.contains(" cone-surface $-1 "), "the bore is written exactly")
	refuses(func(): return plate.sat_text("furlong"), "unit must be one of")
	var sat_path := tmp("plate.sat")
	eq(plate.sat(sat_path), true)
	ok(FileAccess.get_file_as_string(sat_path).begins_with("400 0 1 0"))
	eq(CadaclysmBlacksmith.write_sat(tmp("two.sat"), [plate, upright], "in"), true)
	ok(FileAccess.get_file_as_string(tmp("two.sat")).contains("\n25.4 1e-06 1e-10"), "the unit line")
	part.close()
	eq(part.closed, true)
	refuses(func(): return part.face_count, "closed")
	refuses(func(): return part.translate(1, 0, 0), "closed")
	part.close()   # idempotent

# ---- transforms (plan A4): CadaclysmTransform, CadaclysmQuaternion, Solid.transform,
# convert_to_nurbs, inexact_trims and the profile maps -- Python's figures, as the Rust
# SDK's `mod transforms` ports them.

const ORIGIN := [0, 0, 0]

# `refuses`, and the message must begin with `prefix`: the call's own name.
func refused(f: Callable, prefix: String) -> void:
	var message := refuses(f, prefix)
	ok(message.begins_with(prefix), "%s does not begin with %s" % [message, prefix])

func fxy() -> CadaclysmFrame:
	return CadaclysmFrame.xy()

func frame_at(x: float, y: float, z: float) -> CadaclysmFrame:
	return CadaclysmFrame.of([x, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1])

func det3(t: CadaclysmTransform) -> float:
	var r := t.rows
	return r[0] * (r[5] * r[10] - r[6] * r[9]) - r[1] * (r[4] * r[10] - r[6] * r[8]) + r[2] * (r[4] * r[9] - r[5] * r[8])

func kinds(solid: CadaclysmSolid) -> Array:
	var out := []
	for i in solid.face_count:
		out.append(solid.face_kind(i))
	return out

func test_a_transform_is_sixteen_numbers_row_major_and_composes_right_to_left():
	var t := CadaclysmTransform.translation([1, 2, 3])
	eq(t.rows, PackedFloat64Array([1, 0, 0, 1, 0, 1, 0, 2, 0, 0, 1, 3, 0, 0, 0, 1]))
	var s := CadaclysmTransform.scale(ORIGIN, 2)
	ok(all_near(t.compose(s).point([1, 1, 1]), [3, 4, 5], 1e-12), "t after s")
	ok(all_near(s.compose(t).point([1, 1, 1]), [4, 6, 8], 1e-12), "s after t")
	var ts := t.compose(s)
	ok(all_near(ts.inverse().compose(ts).point([3, -4, 5]), [3, -4, 5], 1e-12), "inverse")
	eq(CadaclysmTransform.from_rows(t.rows).rows, t.rows)
	var r := t.rows
	var nested := [[r[0], r[1], r[2], r[3]], [r[4], r[5], r[6], r[7]], [r[8], r[9], r[10], r[11]], [r[12], r[13], r[14], r[15]]]
	eq(CadaclysmTransform.from_rows(nested).rows, t.rows, "four rows of four")
	eq(CadaclysmTransform.identity().rows, PackedFloat64Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]))
	refused(func(): return CadaclysmTransform.from_rows([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1]),
		"Transform: the bottom row must be 0 0 0 1 (a projective map is not affine)")
	refused(func(): return CadaclysmTransform.from_rows(range(15)), "Transform: a matrix is 16 numbers, got 15")
	var nan := CadaclysmTransform.identity().rows
	nan[5] = NAN
	refused(func(): return CadaclysmTransform.from_rows(nan), "Transform: not finite")
	refused(func(): return CadaclysmTransform.from_rows("nope"), "Transform: expected 16 numbers")
	eq(CadaclysmTransform.from_rows(nan), null)
	refused(func(): return CadaclysmTransform.scale_xyz(fxy(), 1, 1, 0).inverse(), "transform_inverse: the map is singular")
	eq(CadaclysmTransform.scale_xyz(fxy(), 1, 1, 0).inverse(), null)

func test_the_transform_constructors_match_their_closed_forms():
	var turn := CadaclysmTransform.rotation([1, 0, 0], [0, 0, 1], PI / 2)
	ok(all_near(turn.point([2, 0, 0]), [1, 1, 0], 1e-12), "rotation")
	ok(all_near(CadaclysmTransform.mirror(frame_at(0, 0, 5)).point([1, 2, 3]), [1, 2, 7], 1e-12), "mirror")
	ok(all_near(CadaclysmTransform.scale_xyz(fxy(), 2, 3, 4).point([1, 1, 1]), [2, 3, 4], 1e-12), "scale_xyz")
	var about := CadaclysmTransform.scale([1, 2, 3], 2)
	ok(all_near(about.point([2, 2, 3]), [3, 2, 3], 1e-12), "scale")
	ok(all_near(about.point([1, 2, 3]), [1, 2, 3], 1e-12), "scale fixes its centre")
	ok(all_near(CadaclysmTransform.shear(fxy(), [5, 0, 0], 0.5).point([0, 0, 2]), [1, 0, 2], 1e-12), "shear")
	ok(all_near(CadaclysmTransform.planar_projection(fxy()).point([1, 2, 3]), [1, 2, 0], 1e-12), "planar_projection")
	ok(all_near(CadaclysmTransform.project_along(fxy(), [1, 0, 1]).point([0, 0, 2]), [-2, 0, 0], 1e-12), "project_along")
	ok(all_near(CadaclysmTransform.plane_to_plane(fxy(), frame_at(1, 2, 3)).point(ORIGIN), [1, 2, 3], 1e-12), "plane_to_plane")
	ok(all_near(CadaclysmTransform.change_basis(frame_at(1, 2, 3), fxy()).point(ORIGIN), [1, 2, 3], 1e-12), "change_basis")
	refused(func(): return CadaclysmTransform.shear(fxy(), [0, 0, 1], 0.5), "transform_shear: the shear direction must lie in the plane")
	# Twelve raw numbers go to the library unchecked, so it refuses in its own words.
	refused(func(): return CadaclysmTransform.mirror([0, 0, 0, 1, 1e-3, 0, 0, 1, 0, 0, 0, 1]),
		"transform_mirror: the frame is not right-handed and orthonormal")
	refused(func(): return CadaclysmTransform.identity().point([1, 2]), "point: expected 3 numbers, got 2")

func test_maps_are_told_and_split():
	var turn := CadaclysmTransform.rotation([1, 2, 3], [1, 1, 0], 0.7)
	eq(turn.is_rigid(), true)
	near(turn.is_similarity(), 1.0, 1e-9)
	var big := CadaclysmTransform.scale(ORIGIN, 2.5).compose(turn)
	eq(big.is_rigid(), false)
	near(big.is_similarity(), 2.5, 1e-9)
	var split = big.decompose_similarity()
	near(split["k"], 2.5, 1e-9)
	eq(split["orthogonal"].is_rigid(), true)
	var scaled = CadaclysmTransform.scale([1, 2, 3], 2).decompose_similarity()
	ok(all_near(scaled["translation"], [-1, -2, -3], 1e-12), "similarity translation")
	near(scaled["k"], 2.0, 1e-12)
	eq(scaled["orthogonal"].rows, CadaclysmTransform.identity().rows)
	var rigid = turn.decompose_rigid()
	var r := turn.rows
	ok(all_near(rigid["translation"], [r[3], r[7], r[11]], 1e-12), "rigid translation")
	eq(rigid["orthogonal"].is_rigid(), true)
	eq(rigid.keys(), ["translation", "orthogonal"])
	eq(split.keys(), ["translation", "orthogonal", "k"])
	var stretch := CadaclysmTransform.scale_xyz(fxy(), 1, 2, 3)
	eq(stretch.is_similarity(), null)
	eq(Cadaclysm.last_error(), "", "none is not a refusal")
	eq(stretch.decompose_rigid(), null)
	eq(stretch.decompose_similarity(), null)
	var polar = CadaclysmTransform.mirror(fxy()).compose(stretch).decompose_affine()
	eq(polar.keys(), ["translation", "rotation", "axes", "stretch"])
	ok(all_near(polar["stretch"], [3, 2, 1], 1e-9), "stretch")
	# Only `rotation` carries the mirror; `axes` is a proper rotation -- which pins the order.
	near(det3(polar["rotation"]), -1.0, 1e-9, "det(rotation)")
	near(det3(polar["axes"]), 1.0, 1e-9, "det(axes)")
	eq(CadaclysmTransform.planar_projection(fxy()).decompose_affine(), null)
	eq(Cadaclysm.last_error(), "", "none is not a refusal")
	refused(func(): return turn.is_rigid(-1), "transform_is_rigid: the tolerance must be finite and not negative")
	eq(turn.is_rigid(-1), false)
	refused(func(): return turn.is_similarity(-1), "transform_is_similarity: the tolerance must be finite and not negative")
	eq(turn.is_similarity(-1), null)
	refused(func(): return turn.decompose_rigid(-1), "transform_is_rigid: ")
	refused(func(): return turn.decompose_similarity(-1), "transform_is_similarity: ")

func test_a_quaternion_turns_as_its_transform_does():
	var q := CadaclysmQuaternion.from_axis_angle([0, 0, 2], PI / 2)
	ok(all_near(q.components, [cos(PI / 4), 0, 0, sin(PI / 4)], 1e-12), "from_axis_angle")
	near(q.angle(), PI / 2, 1e-12)
	ok(all_near(q.axis(), [0, 0, 1], 1e-12), "axis")
	ok(all_near(q.to_transform([1, 0, 0]).point([2, 0, 0]), [1, 1, 0], 1e-12), "to_transform about a centre")
	var doubled := CadaclysmQuaternion.create(2 * q.w, 2 * q.x, 2 * q.y, 2 * q.z)
	ok(all_near(doubled.to_transform().point([1, 0, 0]), [0, 1, 0], 1e-12), "a non-unit quaternion is normalised")
	ok(all_near(CadaclysmQuaternion.from_transform(q.to_transform()).components, q.components, 1e-12), "from_transform")
	near(CadaclysmQuaternion.slerp(CadaclysmQuaternion.identity(), q, 0.25).angle(), PI / 8, 1e-12)
	ok(all_near(q.multiply(q.conjugate()).components, [1, 0, 0, 0], 1e-12), "q * conjugate")
	eq(CadaclysmQuaternion.create(0, 0, 0, 2).normalize().components, PackedFloat64Array([0, 0, 0, 1]))
	eq(CadaclysmQuaternion.identity().axis(), null)
	refused(func(): return CadaclysmQuaternion.create(0, 0, 0, 0).to_transform(), "quaternion_to_transform: the quaternion is zero")
	refused(func(): return CadaclysmQuaternion.from_transform(CadaclysmTransform.mirror(fxy())), "quaternion_from_transform: ")
	refused(func(): return CadaclysmQuaternion.create(INF, 0, 0, 0), "Quaternion: not finite")
	# The product's sign pattern, against Python's literal.
	var about_x := CadaclysmQuaternion.from_axis_angle([1, 0, 0], PI / 2)
	var about_y := CadaclysmQuaternion.from_axis_angle([0, 1, 0], PI / 2)
	ok(all_near(about_x.multiply(about_y).components, [0.5, 0.5, 0.5, 0.5], 1e-12), "x then y")
	# Every term of every component non-zero, so any one sign flipped shows.
	eq(CadaclysmQuaternion.create(1, 2, 3, 4).multiply(CadaclysmQuaternion.create(5, 6, 7, 8)).components, PackedFloat64Array([-60, 12, 30, 24]))
	# Two general rotations: the product turns as the composed transforms do.
	var a := CadaclysmQuaternion.from_axis_angle([1, 2, 3], 0.7)
	var b := CadaclysmQuaternion.from_axis_angle([-2, 0.5, 1], 1.9)
	ok(all_near(a.multiply(b).to_transform().rows, a.to_transform().compose(b.to_transform()).rows, 1e-12), "a * b is a after b")

func test_a_quaternion_far_from_unit_length_normalises_like_the_abi():
	var half := sqrt(0.5)
	for k in [1e200, 1e-170]:
		eq(CadaclysmQuaternion.create(k, 0, 0, 0).normalize().components, PackedFloat64Array([1, 0, 0, 0]), str(k))
		eq(CadaclysmQuaternion.create(0, 0, 0, -k).normalize().components, PackedFloat64Array([0, 0, 0, -1]), str(k))
		ok(all_near(CadaclysmQuaternion.create(k, k, 0, 0).normalize().components, [half, half, 0, 0], 1e-12), str(k))
		var length: float = CadaclysmQuaternion.create(k, k, 0, 0).length()
		ok(absf((length - k * sqrt(2.0)) / (k * sqrt(2.0))) <= 1e-15, "%s: length %s" % [k, length])
		near(CadaclysmQuaternion.create(k, k, 0, 0).angle(), PI / 2, 1e-12, str(k))
		ok(all_near(CadaclysmQuaternion.create(0, k, k, 0).axis(), [half, half, 0], 1e-12), str(k))
	refused(func(): return CadaclysmQuaternion.create(0, 0, 0, 0).normalize(), "Quaternion.normalized: the quaternion is zero")

func test_a_solid_takes_any_affine_map():
	var block := CadaclysmSolid.cuboid(1, 2, 3)
	eq(block.inexact_trims, 0, "a solid no map made has lost nothing")
	var stretched := block.transform(CadaclysmTransform.scale_xyz(fxy(), 2, 3, 0.5))
	var bb := stretched.raw_bounds(0.05)
	ok(all_near([bb[3] - bb[0], bb[4] - bb[1], bb[5] - bb[2]], [2, 6, 1.5], 1e-9), "extents %s" % [bb])
	eq(stretched.inexact_trims, 0)
	var moved := block.transform(CadaclysmTransform.translation([1, 0, 0]).rows)
	ok(moved != null, "16 numbers")
	eq(moved.inexact_trims, 0)
	var sheared := CadaclysmSolid.cylinder(1, 2).transform(CadaclysmTransform.shear(fxy(), [1, 0, 0], 0.5))
	var volume: float = sheared.mass(1e-7)["volume"]
	ok(absf((volume - TAU) / TAU) < 1e-6, "volume %s" % volume)
	ok("nurbs" in kinds(sheared), str(kinds(sheared)))
	refused(func(): return block.transform(CadaclysmTransform.scale_xyz(fxy(), 1, 1, 0)), "solid_transform: a singular map flattens the solid")
	refused(func(): return block.transform(range(15)), "Transform: a matrix is 16 numbers, got 15")
	refused(func(): return block.transform("nope"), "transform: expected a CadaclysmTransform or 16 numbers")

func test_a_mapped_solid_keeps_its_colours_and_name():
	var can := CadaclysmSolid.cylinder(1, 2).coloured("#808080").named("can")
	var side: int = count_faces(can, "cylinder")[0]
	can = can.coloured([0.2, 0.4, 1.0], side)
	var shear := CadaclysmTransform.shear(fxy(), [1, 0, 0], 0.5)
	for out in [can.transform(shear), can.convert_to_nurbs()]:
		eq(out.face_count, can.face_count)
		eq(out.face_colour(side), Color(0.2, 0.4, 1.0))
		for i in out.face_count:
			if i != side:
				eq(out.face_colour(i), can.colour, "face %d" % i)
		eq(out.name, "can")

func test_a_solid_converts_to_nurbs_at_each_level():
	var can := CadaclysmSolid.cylinder(1, 2)
	var every := can.convert_to_nurbs()
	ok(kinds(every).all(func(k): return k == "nurbs"), str(kinds(every)))
	eq(every.inexact_trims, 0)
	var analytic := kinds(can.convert_to_nurbs("analytic"))
	ok("plane" in analytic and "nurbs" in analytic, str(analytic))
	var procedural := kinds(can.convert_to_nurbs("procedural"))
	ok("plane" in procedural and "cylinder" in procedural, str(procedural))
	refused(func(): return can.convert_to_nurbs("x"), "convert_to_nurbs: level 'x' is not \"procedural\", \"analytic\" or \"all\"")
	eq(can.convert_to_nurbs("x"), null)

# ---- value geometry (plan B3): CadaclysmInterval, the frame verbs, the nine values --------
# Python's TestInterval ... TestCuboidValue, same figures. Doubles that cross as doubles
# compare to EXACT; a Vector3 holds floats, so a point that crosses as one compares to FLOATS.
# The Rhino records are the file B1's rhino_values.rs reads.

#: Right-handed and exact: x = world y, y = world z, z = world x, off the origin.
const YZX := [1, 2, 3, 0, 1, 0, 0, 0, 1, 1, 0, 0]
const EXACT := 1e-12
const FLOATS := 1e-5
const NURBS_FOOT := 1e-7
const VALUE_VECTORS := "crates/cadaclysm/tests/fixtures/rhino/value_vectors.txt"

# The repository checkout holding the project: the ancestor with crates/cadaclysm/Cargo.toml.
static func kernel_root() -> String:
	var dir := ProjectSettings.globalize_path("res://").trim_suffix("/")
	while dir != "" and dir.get_base_dir() != dir:
		if FileAccess.file_exists(dir.path_join("crates/cadaclysm/Cargo.toml")):
			return dir
		dir = dir.get_base_dir()
	return ""

# The Rhino records, "case what" -> its words; null outside a checkout (skipped, with the
# reason printed). In a checkout a missing file fails.
func vectors():
	var r := kernel_root()
	if r == "":
		print("      skipped: no repository checkout above the project, so no ", VALUE_VECTORS)
		return null
	var path := r.path_join(VALUE_VECTORS)
	if not ok(FileAccess.file_exists(path), "the Rhino vectors are missing: " + path):
		return null
	var records := {}
	for raw in FileAccess.get_file_as_string(path).split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			ok(not line.contains("ERROR"), line)
			continue
		ok(not line.contains("ERROR"), line)
		var words := line.split(" ", false)
		var key := words[0] + " " + words[1]
		ok(not records.has(key), "a record twice: " + key)
		records[key] = words.slice(2)
	ok(records.size() > 100, "records read: %d" % records.size())
	return records

func nums(r: Dictionary, case: String, what: String) -> Array:
	var out := []
	for w in r[case + " " + what]:
		out.append(String(w).to_float())
	return out

func xyz(p: Vector3) -> Array:
	return [p.x, p.y, p.z]

func iv(t0: float, t1: float) -> CadaclysmInterval:
	return CadaclysmInterval.create(t0, t1)

# `got` is an interval holding exactly `want`.
func is_iv(got, want: Array, message := "") -> bool:
	if got == null:
		return ok(false, "%s: null, not %s" % [message, want])
	return eq([got.t0, got.t1], [float(want[0]), float(want[1])], message)

# `refuses`, and the message is exactly `message`.
func refused_as(f: Callable, message: String) -> void:
	eq(refuses(f, message), message)

func queries(r: Dictionary, shape: String) -> Array:
	var out := []
	for i in 12:
		var case := "%s_%02d" % [shape, i]
		out.append([case, nums(r, case, "query")])
	return out

func dist(a: Array, b: Array) -> float:
	return sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)

# A foot Rhino found by iteration on a NURBS form: the distance to 1e-12, never beaten by
# Rhino's, the point to 1e-7 -- as B1's `nurbs_foot`.
func nurbs_foot(label: String, q: Array, ours: Array, rhino: Array) -> void:
	var d := dist(q, ours)
	var dr := dist(q, rhino)
	ok(d <= dr + EXACT and absf(d - dr) <= EXACT, "%s: %s against %s" % [label, d, dr])
	ok(all_near(ours, rhino, NURBS_FOOT), "%s: %s against %s" % [label, ours, rhino])

func test_an_interval_measures_keeping_its_orientation():
	var up := iv(2, 6)
	var down := iv(6, 2)
	eq([up.length(), down.length()], [4.0, -4.0])
	eq([up.mid(), down.mid()], [4.0, 4.0])
	eq([up.min(), up.max(), down.min(), down.max()], [2.0, 6.0, 2.0, 6.0])
	ok(up.is_increasing() and not down.is_increasing() and not iv(3, 3).is_increasing())
	ok(iv(3, 3).is_singleton() and not up.is_singleton())
	ok(up.swap().equals(down) and down.swap().equals(up))
	eq(down.values, PackedFloat64Array([6, 2]))
	eq([down.t0, down.t1], [6.0, 2.0])

func test_an_intervals_set_operations_answer_increasing_and_touching_is_a_singleton():
	var up := iv(2, 6)
	var down := iv(6, 2)
	is_iv(up.grown(9), [2, 9], "grown")
	is_iv(down.grown(-1), [-1, 6], "grown down")
	ok(down.grown(3).equals(up), "grown inside")
	is_iv(up.union(iv(8, 7)), [2, 8], "union")
	is_iv(down.union([1, 3]), [1, 6], "union of a pair")
	is_iv(down.intersect(iv(9, 4)), [4, 6], "intersect")
	is_iv(up.intersect(iv(3, 5)), [3, 5], "intersect inside")
	eq(up.intersect(iv(7, 9)), null)
	eq(down.intersect(iv(1, 1.5)), null)
	is_iv(iv(0, 1).intersect(iv(1, 2)), [1, 1], "touching")
	is_iv(iv(2, 1).intersect(iv(0, 1)), [1, 1], "touching down")
	for x in [up, down]:
		ok(x.contains(2) and x.contains(6) and x.contains(4.5))
		ok(not x.contains(1.999) and not x.contains(6.001))
	refused_as(func(): return up.grown(INF), "Interval: not finite")

func test_an_intervals_parameters_round_trip():
	eq(iv(2, 6).parameter_at(0.25), 3.0)
	eq(iv(6, 2).parameter_at(0.25), 5.0)
	for x in [iv(2, 6), iv(6, 2), iv(-1.5, 0.7)]:
		for s in [-0.5, 0.0, 0.3, 1.0, 2.0]:
			near(x.normalized_parameter_at(x.parameter_at(s)), s, 1e-15)
	eq(iv(3, 3).normalized_parameter_at(3), null)

func test_an_interval_is_a_value():
	var a := iv(1, 2)
	ok(a.equals(iv(1.0, 2.0)) and not a.equals(iv(2, 1)) and not a.equals([1.0, 2.0]))
	eq(str(a), "Interval(1.0, 2.0)")
	ok(CadaclysmInterval.of([1, 2]).equals(a) and CadaclysmInterval.of(a).equals(a))
	ok(CadaclysmInterval.of(Vector2(1, 2)).equals(a))
	refused_as(func(): return CadaclysmInterval.create(NAN, 1), "Interval: not finite")
	eq(CadaclysmInterval.create(NAN, 1), null)
	refused_as(func(): return CadaclysmInterval.of([1, 2, 3]), "Interval: an interval is 2 numbers, got 3")

func test_intervals_match_rhino():
	var r = vectors()
	if r == null:
		return
	for name in ["apart", "dec_dec", "inc_dec", "inc_inc", "touch"]:
		var case: String = "interval_" + name
		var args := nums(r, case, "args")
		var a := iv(args[0], args[1])
		var b := iv(args[2], args[3])
		is_iv(a.union(b), nums(r, case, "union"), case)
		if r[case + " intersection"] == PackedStringArray(["none"]):
			eq(a.intersect(b), null, case)
		else:
			is_iv(a.intersect(b), nums(r, case, "intersection"), case)
	for name in ["inc_inside", "inc_out", "dec_low", "dec_inside"]:
		var args := nums(r, "grow_" + name, "args")
		is_iv(iv(args[0], args[1]).grown(args[2]), nums(r, "grow_" + name, "grown"), name)
	for name in ["inc", "dec"]:
		for k in 4:
			var case := "param_%s_%d" % [name, k]
			var args := nums(r, case, "args")
			var x := iv(args[0], args[1])
			var t: float = args[2]
			near(x.parameter_at(t), nums(r, case, "parameter_at")[0], EXACT, case)
			near(x.normalized_parameter_at(2.5 + t), nums(r, case, "normalized_at")[0], EXACT, case)

func test_the_frame_verbs_match_rhino():
	var r = vectors()
	if r == null:
		return
	var p := CadaclysmFrame.of(nums(r, "plane", "frame"))
	ok(p.flip() is CadaclysmFrame)
	ok(all_near(p.flip().raw, nums(r, "plane", "flip"), EXACT), "flip")
	ok(all_near(p.rotate(0.6, [1, -1, 0.5]).raw, nums(r, "plane", "rotate"), EXACT), "rotate")
	for item in queries(r, "plane"):
		var case: String = item[0]
		var q: Array = item[1]
		ok(all_near(xyz(p.to_local(q)), nums(r, case, "remap"), FLOATS), case)
		ok(all_near(xyz(p.closest_point(q)), nums(r, case, "closest"), FLOATS), case)
		near(p.distance_to(q), nums(r, case, "distance")[0], EXACT, case)
	refused_as(func(): return p.rotate(0.6, [0, 0, 0]), "transform_rotation: the axis has no direction")
	refused_as(func(): return p.to_local([1, 2]), "to_local: a point is 3 numbers, got 2")

func test_frame_fit_matches_rhino_and_refuses_in_the_librarys_words():
	var r = vectors()
	if r == null:
		return
	var flat := nums(r, "fit", "points")
	var pts := []
	for k in range(0, flat.size(), 3):
		pts.append(flat.slice(k, k + 3))
	var fit = CadaclysmFrame.fit(pts)
	var got: CadaclysmFrame = fit["frame"]
	var want := CadaclysmFrame.of(nums(r, "fit", "frame"))
	var gz := got.raw.slice(9)
	var wz := want.raw.slice(9)
	var sign := -1.0 if gz[0] * wz[0] + gz[1] * wz[1] + gz[2] * wz[2] < 0 else 1.0
	ok(all_near([sign * gz[0], sign * gz[1], sign * gz[2]], wz, EXACT), "normal")
	near(want.distance_to(got.raw.slice(0, 3)), 0, EXACT, "origins")
	near(got.distance_to(want.raw.slice(0, 3)), 0, EXACT, "origins")
	near(fit["deviation"], nums(r, "fit", "deviation")[0], EXACT, "deviation")
	ok(CadaclysmFrame.fit(PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)])) is Dictionary)
	refused_as(func(): return CadaclysmFrame.fit(pts.slice(0, 2)), "frame_fit: needs three points")
	eq(CadaclysmFrame.fit(pts.slice(0, 2)), null)
	refused_as(func(): return CadaclysmFrame.fit([[0, 0, 0], [1, 1, 1], [2, 2, 2]]), "frame_fit: the points lie on one line")

func test_a_bad_curve_value_is_refused_by_value_check():
	refused_as(func(): return CadaclysmCircle.create(XY, 0), "value_check: the radius must be positive")
	refused_as(func(): return CadaclysmLine.create([1, 1, 1], [1, 1, 1]), "value_check: the line has no length")
	refused_as(func(): return CadaclysmArc.create(XY, 1, [0, 7]), "value_check: the angle must increase by at most a full turn")
	refused_as(func(): return CadaclysmArc.create(XY, 1, iv(1, 0)), "value_check: the angle must increase by at most a full turn")
	refused_as(func(): return CadaclysmEllipse.create(XY, 3, -1), "value_check: the second radius must be positive")
	refused_as(func(): return CadaclysmCircle.create([0, 0, 0, 1, 1e-3, 0, 0, 1, 0, 0, 0, 1], 1),
		"value_check: the frame is not right-handed and orthonormal")
	eq(CadaclysmCircle.create(XY, 0), null)
	# The raw array's count is checked first, in the library's own sentence.
	refused_as(func(): return CadaclysmCircle.from_values(range(12)), "value_check: a circle is 13 numbers, got 12")
	ok(CadaclysmCircle.from_values(XY + [2]).equals(CadaclysmCircle.create(XY, 2)))
	# 1e-7 off square is squared up, not refused.
	var near_square := CadaclysmCircle.create([0, 0, 0, 1, 1e-7, 0, 0, 1, 0, 0, 0, 1], 1)
	var f := near_square.frame.raw
	ok(absf(f[3] * f[6] + f[4] * f[7] + f[5] * f[8]) < 1e-15 and f[4] != 0, str(f))

func test_curve_values_answer_b1s_figures():
	var unit := CadaclysmCircle.create(XY, 1)
	ok(v3near(unit.point_at(PI / 2), Vector3(0, 1, 0)))
	ok(v3near(unit.tangent_at(0), Vector3(0, 1, 0)))
	var line := CadaclysmLine.create([0, 0, 0], [1, 2, 3])
	eq(line.point_at(0.5), Vector3(0.5, 1, 1.5))
	eq(line.length(), sqrt(14))
	eq([line.start, line.end], [Vector3(0, 0, 0), Vector3(1, 2, 3)])
	ok(v3near(line.tangent_at(0), Vector3(1, 2, 3) / sqrt(14)))
	var quarter := CadaclysmArc.create(XY, 2, [0, PI / 2])
	eq(quarter.length(), PI)
	is_iv(quarter.angle, [0, PI / 2], "angle")
	ok(v3near(quarter.start, Vector3(2, 0, 0)) and v3near(quarter.end, Vector3(0, 2, 0)))
	ok(v3near(quarter.mid, Vector3(sqrt(2), sqrt(2), 0)))
	# On the axis the foot is a pick: t = 0, not unique.
	var off := unit.closest_point([2, 0, 5])
	eq([off.t, off.raw_point, off.unique], [0.0, PackedFloat64Array([1, 0, 0]), true])
	var axis := unit.closest_point([0, 0, 5])
	eq([axis.t, axis.raw_point, axis.unique], [0.0, PackedFloat64Array([1, 0, 0]), false])
	eq(axis.point, Vector3(1, 0, 0))
	near(unit.distance_to([2, 0, 5]), sqrt(26), 1e-12)
	eq(CadaclysmLine.create([1, 5, 0], [0, 2, 3]).bounds(), AABB(Vector3(0, 2, 0), Vector3(1, 3, 3)))
	near(CadaclysmEllipse.create(XY, 3, 1).length(), 13.364893220555258, 13.364893220555258 * 1e-12)
	refused_as(func(): return unit.closest_point([1, 2]), "curve_value_closest_point: a point is 3 numbers, got 2")
	ok(is_nan(unit.distance_to("x")))

func test_curve_value_constructors_and_transforms():
	var a := [1, 0, 0]
	var b := [0, 1, 0]
	var c := [-1, 0, 0]
	var circle := CadaclysmCircle.through(a, b, c)
	ok(circle is CadaclysmCircle and all_near(circle.values, XY + [1], 1e-15), str(circle))
	ok(all_near(CadaclysmArc.through(a, b, c).values, XY + [1, 0, PI], 1e-15))
	var arc := CadaclysmArc.from_start_tangent_end(a, [0, 1, 0], c)
	ok(arc is CadaclysmArc and all_near(arc.values, XY + [1, 0, PI], 1e-15), str(arc))
	refused_as(func(): return CadaclysmCircle.through(a, a, c), "circle_through: the points are coincident or collinear")
	refused_as(func(): return CadaclysmArc.from_start_tangent_end(a, [0, 0, 0], c),
		"arc_from_start_tangent_end: the tangent is zero or the end lies on the tangent line")
	ok(CadaclysmEllipse.from_circle(CadaclysmCircle.create(XY, 2)).equals(CadaclysmEllipse.create(XY, 2, 2)))
	ok(CadaclysmCircle.create(XY, 1).transform(CadaclysmTransform.scale(ORIGIN, 2)).equals(CadaclysmCircle.create(XY, 2)))
	var stretch := CadaclysmTransform.scale_xyz(fxy(), 1, 3, 1)
	refused_as(func(): return CadaclysmCircle.create(XY, 1).transform(stretch),
		"value_transform: a circle takes only a similarity (use ellipse_from_circle)")
	var e := CadaclysmEllipse.from_circle(CadaclysmCircle.create(XY, 1)).transform(stretch.rows)
	ok(e is CadaclysmEllipse and all_near([e.r1, e.r2], [3, 1], 1e-15), str(e))
	var moved := CadaclysmLine.create([0, 0, 0], [1, 0, 0]).transform(CadaclysmTransform.translation([0, 0, 2]))
	ok(moved.equals(CadaclysmLine.create([0, 0, 2], [1, 0, 2])), str(moved))

func test_values_compare_by_kind_and_array():
	var c := CadaclysmCircle.create(YZX, 2)
	eq(c.values, PackedFloat64Array(YZX + [2]))
	eq(c.radius, 2.0)
	eq(c.frame.raw, CadaclysmFrame.of(YZX).raw)
	ok(c.equals(CadaclysmCircle.create(CadaclysmFrame.of(YZX), 2.0)))
	ok(not c.equals(CadaclysmSphere.create(YZX, 2)), "a circle never equals a sphere of the same numbers")
	ok(not c.equals(CadaclysmCircle.create(YZX, 3)) and not c.equals(null) and not c.equals(c.values))
	ok(str(c).begins_with("Circle["), str(c))

func test_lines_circles_and_arcs_match_rhino():
	var r = vectors()
	if r == null:
		return
	var ends := nums(r, "line", "ends")
	var line := CadaclysmLine.create(ends.slice(0, 3), ends.slice(3, 6))
	near(line.length(), nums(r, "line", "length")[0], EXACT, "line length")
	ok(all_near(xyz(line.tangent_at(0.5)), nums(r, "line", "tangent"), FLOATS), "line tangent")
	for k in 5:
		var n := nums(r, "line_at_%d" % k, "point")
		ok(all_near(xyz(line.point_at(n[0])), n.slice(1), FLOATS), "line_at_%d" % k)
	for item in queries(r, "line"):
		ok(all_near(line.closest_point(item[1]).raw_point, nums(r, item[0], "closest"), EXACT), item[0])

	var circle := CadaclysmCircle.create(nums(r, "circle", "frame"), nums(r, "circle", "radius")[0])
	near(circle.length(), nums(r, "circle", "length")[0], EXACT, "circle length")
	for k in 5:
		var n := nums(r, "circle_at_%d" % k, "point")
		ok(all_near(xyz(circle.point_at(n[0])), n.slice(1, 4), FLOATS), "circle_at_%d" % k)
		ok(all_near(xyz(circle.tangent_at(n[0])), n.slice(4, 7), FLOATS), "circle_at_%d tangent" % k)
	for item in queries(r, "circle"):
		var want := nums(r, item[0], "closest")
		var foot := circle.closest_point(item[1])
		ok(foot.unique, item[0])
		near(foot.t, fposmod(want[0], TAU), EXACT, item[0])
		ok(all_near(foot.raw_point, want.slice(1), EXACT), item[0])

	var arc := CadaclysmArc.create(nums(r, "arc", "frame"), nums(r, "arc", "radius")[0], nums(r, "arc", "angle"))
	near(arc.length(), nums(r, "arc", "length")[0], EXACT, "arc length")
	for k in 4:
		var n := nums(r, "arc_at_%d" % k, "point")
		ok(all_near(xyz(arc.point_at(n[0])), n.slice(1, 4), FLOATS), "arc_at_%d" % k)
		ok(all_near(xyz(arc.tangent_at(n[0])), n.slice(4, 7), FLOATS), "arc_at_%d tangent" % k)
	for item in queries(r, "arc"):
		var want := nums(r, item[0], "closest")
		var foot := arc.closest_point(item[1])
		near(foot.t, want[0], EXACT, item[0])
		ok(all_near(foot.raw_point, want.slice(1), EXACT), item[0])

func test_an_edges_curve_is_its_value():
	for rim in CadaclysmSolid.cylinder(5, 3).edge_rows.filter(func(e): return e.kind == "circle"):
		var v = rim.curve.value()
		ok(v is CadaclysmCircle, str(v))
		near(v.radius, 5, 1e-9)
		var z: float = v.frame.raw[2]
		ok(absf(z) < 1e-9 or absf(z - 3) < 1e-9, str(z))
	for e in CadaclysmSolid.cuboid(2, 4, 6).edge_rows:
		var v = e.curve.value()
		ok(v is CadaclysmLine, str(v))
		var s: PackedFloat64Array = e.raw_segments
		var raw: PackedFloat64Array = v.values
		for end in [raw.slice(0, 3), raw.slice(3, 6)]:
			var found := false
			for k in range(0, s.size(), 3):
				found = found or all_near(s.slice(k, k + 3), end)
			ok(found, "%s ends on its edge" % v)
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var upright := cube.edge_rows.filter(func(e): return e.direction != null and absf(absf(e.direction.z) - 1) < 1e-6)
	var rounded := cube.fillet([upright[0]], 2.0)
	var arcs := rounded.edge_rows.filter(func(e): return e.kind == "circle")
	eq(arcs.size(), 2)
	for e in arcs:
		var v = e.curve.value()
		ok(v is CadaclysmArc, str(v))
		near(v.radius, 2, 1e-9)
		near(v.angle.length(), PI / 2, 1e-9)
		var segments: PackedVector3Array = e.segments
		var vertices := [segments[0], segments[segments.size() - 1]]
		ok(vertices.any(func(p): return v3near(v.start, p, FLOATS)), "%s starts on a vertex" % v)
		ok(vertices.any(func(p): return v3near(v.end, p, FLOATS)), "%s ends on a vertex" % v)
	var square := [[0, 0], [10, 0], [10, 10], [0, 10]]
	var spline := CadaclysmSolid.extrude(CadaclysmProfile.spline(square, 3, PackedFloat64Array(), true), XY, 2)
	var nurbs := spline.edge_rows.filter(func(e): return e.kind == "nurbs")
	ok(nurbs.size() > 0)
	for e in nurbs:
		eq(e.curve.value(), null)

func test_a_bad_surface_value_is_refused_by_value_check():
	refused_as(func(): return CadaclysmCylinder.create(XY, 1, [2, 1]), "value_check: the height must increase")
	refused_as(func(): return CadaclysmTorus.create(XY, 1, 1), "value_check: the minor radius must be less than the major")
	refused_as(func(): return CadaclysmCone.create(XY, 1, 0), "value_check: the height must be positive")
	refused_as(func(): return CadaclysmSphere.create(XY, NAN), "value_check: not finite")

func test_surface_values_answer_b1s_figures():
	var sphere := CadaclysmSphere.create(XY, 2)
	ok(v3near(sphere.point_at(0, PI / 2), Vector3(0, 0, 2)))
	var cyl := CadaclysmCylinder.create(XY, 1, [-1, 2])
	is_iv(cyl.height, [-1, 2], "height")
	ok(v3near(cyl.normal_at(PI / 2, 0), Vector3(0, 1, 0)))
	ok(v3near(CadaclysmTorus.create(XY, 3, 1).point_at(0, 0), Vector3(4, 0, 0)))
	var foot := sphere.closest_point([0, 0, 5])
	ok(foot is CadaclysmSurfaceFoot and foot.unique)
	ok(all_near([foot.u, foot.v] + Array(foot.raw_point), [0, PI / 2, 0, 0, 2], 1e-15), str(foot))
	ok(not sphere.closest_point([0, 0, 0]).unique, "the centre is a pick")
	near(sphere.distance_to([0, 0, 5]), 3, 1e-12)
	var d := cyl.domain()
	eq(d.size(), 2)
	is_iv(d[0], [0, TAU], "u")
	is_iv(d[1], [-1, 2], "v")
	var cone := CadaclysmCone.create(XY, 1, 2).domain()
	is_iv(cone[0], [0, TAU], "cone u")
	is_iv(cone[1], [0, 2], "cone v")
	near(sphere.volume(), 32 * PI / 3, 1e-13)
	near(sphere.area(), 16 * PI, 1e-13)
	ok(CadaclysmTorus.create(XY, 3, 1).contains([3, 0, 0.5]) and not sphere.contains([0, 0, 2.5]))
	ok(sphere.contains([0, 0, 2.5], 0.5))
	refused_as(func(): return sphere.contains([0, 0, 0], -1), "solid_value_contains: the tolerance must be finite and not negative")
	eq(sphere.contains([0, 0, 0], -1), false)
	eq(sphere.bounds(), AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4)))
	refused_as(func(): return sphere.transform(CadaclysmTransform.scale_xyz(fxy(), 1, 3, 1)), "value_transform: a sphere takes only a similarity")
	ok(sphere.transform(CadaclysmTransform.translation([1, 0, 0])).equals(CadaclysmSphere.create(CadaclysmFrame.xy(Vector3(1, 0, 0)), 2)))
	var sheet := cyl.to_nurbs_sheet()
	ok(sheet is CadaclysmSolid)
	eq(sheet.face_count, 1)

func test_each_shape_becomes_a_solid_of_its_volume():
	var shapes := [[CadaclysmSphere.create(XY, 2), 32 * PI / 3], [CadaclysmCylinder.create(XY, 1, [-1, 2]), 3 * PI],
		[CadaclysmCone.create(XY, 1, 2), 2 * PI / 3], [CadaclysmTorus.create(XY, 3, 1), 6 * PI * PI],
		[CadaclysmCuboid.create(YZX, [0, 1], [0, 2], [0, 3]), 6.0]]
	for item in shapes:
		var shape = item[0]
		var volume: float = item[1]
		var solid = shape.to_solid()
		ok(solid is CadaclysmSolid, str(shape))
		near(solid.mass(1e-9)["volume"], volume, volume * 1e-6, str(shape))
		near(shape.volume(), volume, volume * 1e-12, str(shape))

func test_spheres_tori_cylinders_and_cones_match_rhino():
	var r = vectors()
	if r == null:
		return
	var sphere := CadaclysmSphere.create(nums(r, "sphere", "frame"), nums(r, "sphere", "radius")[0])
	for item in queries(r, "sphere"):
		var want := nums(r, item[0], "closest")
		var foot := sphere.closest_point(item[1])
		ok(all_near([foot.u, foot.v], [fposmod(want[0], TAU), want[1]], EXACT), item[0])
		ok(all_near(foot.raw_point, want.slice(2), EXACT), item[0])
	var radii := nums(r, "torus", "radii")
	var torus := CadaclysmTorus.create(nums(r, "torus", "frame"), radii[0], radii[1])
	for item in queries(r, "torus"):
		var foot := torus.closest_point(item[1])
		ok(foot.unique, item[0])
		nurbs_foot(item[0], item[1], Array(foot.raw_point), nums(r, item[0], "closest"))
	var cyl := CadaclysmCylinder.create(nums(r, "cylinder", "frame"), nums(r, "cylinder", "radius")[0], nums(r, "cylinder", "height"))
	for item in queries(r, "cylinder"):
		nurbs_foot(item[0], item[1], Array(cyl.closest_point(item[1]).raw_point), nums(r, item[0], "closest"))
	var size := nums(r, "cone", "size")
	var cone := CadaclysmCone.create(nums(r, "cone", "frame"), size[0], size[1])
	for item in queries(r, "cone"):
		nurbs_foot(item[0], item[1], Array(cone.closest_point(item[1]).raw_point), nums(r, item[0], "closest"))

func test_a_cuboid_is_built_bounded_and_fitted_around_points():
	var box := CadaclysmCuboid.create(YZX, [0, 1], [0, 2], iv(0, 3))
	is_iv(box.x, [0, 1], "x")
	is_iv(box.y, [0, 2], "y")
	is_iv(box.z, [0, 3], "z")
	# x along world y (0..1), y along world z (0..2), z along world x (0..3), from (1, 2, 3).
	eq(box.bounds(), AABB(Vector3(1, 2, 3), Vector3(3, 1, 2)))
	ok(CadaclysmCuboid.from_bounds([0, 0, 0], [1, 2, 3]).equals(CadaclysmCuboid.create(XY, [0, 1], [0, 2], [0, 3])))
	refused_as(func(): return CadaclysmCuboid.from_bounds([0, 0, 0], [1, 0, 3]), "cuboid_from_bounds: the bounds must increase along every axis")
	refused_as(func(): return CadaclysmCuboid.create(XY, [0, 1], [2, 2], [0, 1]), "value_check: the y range must increase")
	var pts := [[0, 0, 0], [1, 2, 3], [0.5, -1, 0.25]]
	ok(CadaclysmCuboid.around(fxy(), pts).equals(CadaclysmCuboid.create(XY, [0, 1], [-1, 2], [0, 3])))
	ok(CadaclysmCuboid.around(XY, PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 2, 3)])).equals(CadaclysmCuboid.create(XY, [0, 1], [0, 2], [0, 3])))
	refused_as(func(): return CadaclysmCuboid.around(XY, [[0, 0, 0], [1, 1, 0]]), "cuboid_around: the points are flat along an axis of the frame")
	refused_as(func(): return CadaclysmCuboid.around(XY, []), "cuboid_around: no points")
	refused_as(func(): return CadaclysmCuboid.around(XY, [[0, 0, 0], [1, 1]]), "cuboid_around: a point is 3 numbers, got 2")

func test_a_cuboid_answers_b1s_figures():
	var box := CadaclysmCuboid.create(XY, [0, 1], [0, 2], [0, 3])
	eq([box.area(), box.volume()], [22.0, 6.0])
	ok(box.contains([0.5, 0.5, 0.5]) and not box.contains([1.5, 0.5, 0.5], 0.4) and box.contains([1.5, 0.5, 0.5], 0.5))
	var tilted := CadaclysmCuboid.create(YZX, [0, 1], [0, 2], [0, 3])
	eq(tilted.closest_point([9, 9, 9]), Vector3(4, 3, 5))
	ok(v3near(tilted.point_at(0.5, 0.5, 0.5), Vector3(2.5, 2.5, 4)))
	var corners := box.corners()
	eq(corners.size(), 8)
	eq([corners[0], corners[2], corners[6]], [Vector3(0, 0, 0), Vector3(1, 2, 0), Vector3(1, 2, 3)])
	var moved := box.transform(CadaclysmTransform.translation([0, 0, 1]))
	ok(moved is CadaclysmCuboid)
	eq(moved.bounds(), AABB(Vector3(0, 0, 1), Vector3(1, 2, 3)))
	ok(is_nan(box.closest_point([1, 2]).x))

func test_boxes_match_rhino():
	var r = vectors()
	if r == null:
		return
	var ranges := nums(r, "box", "ranges")
	var box := CadaclysmCuboid.create(nums(r, "box", "frame"), ranges.slice(0, 2), ranges.slice(2, 4), ranges.slice(4, 6))
	var corners := nums(r, "box", "corners")
	var got := box.corners()
	eq(got.size(), 8)
	for k in got.size():
		ok(all_near(xyz(got[k]), corners.slice(3 * k, 3 * k + 3), FLOATS), "corner %d" % k)
	for k in 4:
		var n := nums(r, "box_at_%d" % k, "point")
		ok(all_near(xyz(box.point_at(n[0], n[1], n[2])), n.slice(3, 6), FLOATS), "box_at_%d" % k)
	for item in queries(r, "box"):
		ok(all_near(xyz(box.closest_point(item[1])), nums(r, item[0], "closest"), FLOATS), item[0])

# ---- the rectangle, the triangle and the ray (plan B4): Python's TestPlanarValues ----------

const SHEAR := [1, 0.5, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]

func test_a_rectangle_is_a_curve_with_calls_of_its_own():
	var r := CadaclysmRectangle.create(XY, [1, 4], iv(0, 4))
	is_iv(r.x, [1, 4], "x")
	is_iv(r.y, [0, 4], "y")
	eq(r.frame.origin, Vector3(0, 0, 0))
	eq([r.point_at(2.25), r.point_at(9)], [Vector3(3.25, 4, 0), Vector3(1, 0, 0)], "clamped to 4")
	eq(r.tangent_at(1.5), Vector3(0, 1, 0))
	eq(r.length(), 14.0)
	var foot := r.closest_point([2, -1, 7])
	ok(near(foot.t, 1.0 / 3.0, 1e-15) and foot.point == Vector3(2, 0, 0) and foot.unique, str(foot))
	eq(CadaclysmRectangle.create(XY, [0, 2], [0, 2]).closest_point([1, 1, 0]).unique, false, "the centre is a pick")
	eq(r.corners(), PackedVector3Array([Vector3(1, 0, 0), Vector3(4, 0, 0), Vector3(4, 4, 0), Vector3(1, 4, 0)]))
	eq(r.area(), 12.0)
	eq([r.closest_point_in([2, 1, 5]), r.closest_point_in([2, 1, 5], false)], [Vector3(2, 1, 0), Vector3(1, 1, 0)])
	eq(r.bounds(), AABB(Vector3(1, 0, 0), Vector3(3, 4, 0)))
	refused_as(func(): return CadaclysmRectangle.create(XY, [1, 1], [0, 4]), "value_check: the x range must increase")
	refused_as(func(): return CadaclysmRectangle.from_values(XY + [1, 4, 0]), "value_check: a rectangle is 16 numbers, got 15")
	refused_as(func(): return r.transform(SHEAR), "value_transform: a rectangle takes only a map that keeps its sides square (no shear in its plane)")
	ok(r.transform(CadaclysmTransform.scale_xyz(XY, 2, 3, 1)).equals(CadaclysmRectangle.create(XY, [2, 8], [0, 12])), "scaled")
	var sheet := r.to_sheet()
	eq(sheet.face_count, 1)
	near(sheet.mass(1e-9)["area"], 12.0, 12e-9, "the sheet's area")
	var ring := r.to_nurbs()
	ok(ring.degree == 1 and ring.is_closed and not ring.is_rational, "the boundary's curve")
	eq([ring.domain[0], ring.domain[1]], [0.0, 4.0])
	ok(pdist(ring.point(2.25), [3.25, 4, 0]) <= 1e-12, "its parameter is t: " + str(ring.point(2.25)))

func test_a_rectangles_contains_takes_nan_as_its_effective_tolerance_and_zero_as_exact():
	var r := CadaclysmRectangle.create(XY, [1, 4], [0, 4])   # diagonal 5: effective 5e-4
	eq([r.contains([2, 2, 9], 0), r.contains([0, 2, 0], 0), r.contains([1, 2, 0], 0)], ["inside", "outside", "on"])
	var near_edge := [1 - 4e-4, 2, 0]
	eq([r.contains(near_edge, 0), r.contains(near_edge, 1e-3)], ["outside", "on"])
	eq([r.contains(near_edge), r.contains(near_edge, NAN)], ["on", "on"])
	eq(r.contains([1 - 6e-4, 2, 0]), "outside")
	refused_as(func(): return r.contains([0, 0, 0], -1), "rectangle_contains: the tolerance must be finite and not negative")
	var eff := 1e-4 * 4 * sqrt(3)
	var ball := CadaclysmSphere.create(XY, 2)
	ok(ball.contains([2 + 0.9 * eff, 0, 0], NAN) and not ball.contains([2 + 0.9 * eff, 0, 0]) and not ball.contains([2 + 1.1 * eff, 0, 0], NAN),
		"a sphere's contains takes NAN as unset")

func test_a_triangle_answers_its_closed_forms():
	var t := CadaclysmTriangle.create([0, 0, 0], [4, 0, 0], [0, 3, 0])
	eq([t.a, t.b, t.c], [Vector3(0, 0, 0), Vector3(4, 0, 0), Vector3(0, 3, 0)])
	eq([t.area(), t.perimeter()], [6.0, 12.0])
	ok(v3near(t.centroid(), Vector3(4.0 / 3.0, 1, 0), FLOATS), "centroid")
	var cc := t.circumcircle()
	ok(cc is CadaclysmCircle and v3near(cc.frame.origin, Vector3(2, 1.5, 0), FLOATS) and near(cc.radius, 2.5, 1e-15), str(cc))
	eq(t.point_at(0.5, 0.25, 0.25), Vector3(1, 0.75, 0))
	ok(all_near(Array(t.barycentric([1, 0.75, 5])), [0.5, 0.25, 0.25], 1e-15), "barycentric")
	eq([t.closest_point([2, -1, 0]), t.closest_point([1, 1, 3])], [Vector3(2, 0, 0), Vector3(1, 1, 0)])
	eq(t.distance_to([1, 1, 3]), 3.0)
	ok(t.edge(1).equals(CadaclysmLine.create([4, 0, 0], [0, 3, 0])), str(t.edge(1)))
	refused_as(func(): return t.edge(3), "triangle_edge: edge 3 is not 0, 1 or 2")
	refused_as(func(): return CadaclysmTriangle.create([0, 0, 0], [1, 1, 1], [2, 2, 2]), "value_check: the triangle is degenerate (its points are collinear or coincident)")
	refused_as(func(): return CadaclysmTriangle.from_values([0, 0, 0, 4, 0, 0, 0, 3]), "value_check: a triangle is 9 numbers, got 8")
	ok(t.transform(SHEAR).equals(CadaclysmTriangle.create([0, 0, 0], [4, 0, 0], [1.5, 3, 0])), "any affine map")
	near(t.to_sheet().mass(1e-9)["area"], 6.0, 6e-9, "the sheet's area")
	ok(not t.equals(CadaclysmTriangle.create([0, 0, 0], [0, 3, 0], [4, 0, 0])), "a reordered triangle differs")

func test_a_ray_holds_to_its_half_line_only_in_closest_point():
	var ray := CadaclysmRay.create([1, 2, 3], [0, 0, 2])
	eq(Array(ray.values), [1.0, 2.0, 3.0, 0.0, 0.0, 2.0])
	eq([ray.position, ray.direction], [Vector3(1, 2, 3), Vector3(0, 0, 2)], "kept as given")
	eq([ray.point_at(1.5), ray.point_at(-1)], [Vector3(1, 2, 6), Vector3(1, 2, 1)])
	var ahead := ray.closest_point([5, 2, 7])
	var behind := ray.closest_point([5, 2, -7])
	ok(ahead.t == 2.0 and ahead.point == Vector3(1, 2, 7) and ahead.unique, str(ahead))
	ok(behind.t == 0.0 and behind.point == Vector3(1, 2, 3) and behind.unique, "behind: the start " + str(behind))
	near(ray.distance_to([5, 2, -7]), sqrt(116.0), 1e-12)
	refused_as(func(): return ray.bounds(), "value_bounds: a ray has no box (it is unbounded)")
	refused_as(func(): return CadaclysmRay.create([0, 0, 0], [0, 0, 0]), "value_check: the ray's direction is zero")
	refused_as(func(): return CadaclysmRay.from_values([0, 0, 0, 1, 0, 0, 0]), "value_check: a ray is 6 numbers, got 7")
	ok(ray.transform(CadaclysmTransform.scale_xyz(XY, 1, 1, 3)).equals(CadaclysmRay.create([1, 2, 9], [0, 0, 6])), "scaled")

func test_rectangles_triangles_and_rays_match_rhino():
	var r = vectors()
	if r == null:
		return
	var ranges := nums(r, "rectangle", "ranges")
	var rect := CadaclysmRectangle.create(nums(r, "rectangle", "frame"), ranges.slice(0, 2), ranges.slice(2, 4))
	var corners := nums(r, "rectangle", "corners")
	var got := rect.corners()
	eq(got.size(), 4)
	for k in got.size():
		ok(all_near(xyz(got[k]), corners.slice(3 * k, 3 * k + 3), FLOATS), "corner %d" % k)
	ok(all_near([rect.area(), rect.length()], nums(r, "rectangle", "area") + nums(r, "rectangle", "circumference"), EXACT), "area")
	for k in 9:
		var n := nums(r, "rectangle_at_%d" % k, "point")
		ok(all_near(xyz(rect.point_at(n[0])), n.slice(1, 4), FLOATS), "rectangle_at_%d" % k)
	var said := {"Inside": "inside", "Outside": "outside", "Coincident": "on"}
	for item in queries(r, "rectangle") + queries(r, "rectangle_in"):
		ok(all_near(Array(rect.closest_point(item[1]).raw_point), nums(r, item[0], "boundary"), EXACT), item[0])
		ok(all_near(xyz(rect.closest_point_in(item[1], true)), nums(r, item[0], "filled"), FLOATS), item[0])
		eq(rect.contains(item[1], 0), said[r[item[0] + " contains"][0]], item[0])
	var p := nums(r, "triangle", "points")
	var tri := CadaclysmTriangle.create(p.slice(0, 3), p.slice(3, 6), p.slice(6, 9))
	ok(all_near([tri.area(), tri.perimeter()], nums(r, "triangle", "area") + nums(r, "triangle", "perimeter"), EXACT), "triangle")
	ok(all_near(xyz(tri.centroid()), nums(r, "triangle", "centroid"), FLOATS), "centroid")
	ok(all_near(Array(tri.circumcircle().values), nums(r, "triangle", "circumcircle"), EXACT), "circumcircle")
	for item in queries(r, "triangle") + queries(r, "triangle_in"):
		var w := Array(tri.barycentric(item[1]))
		ok(all_near(w.slice(1, 3), nums(r, item[0], "barycentric").slice(0, 2), EXACT), item[0])
		ok(all_near(xyz(tri.point_at(w[0], w[1], w[2])), nums(r, item[0], "projected"), FLOATS), item[0])
		if min(w[0], w[1], w[2]) < 0:
			ok(all_near(xyz(tri.closest_point(item[1])), nums(r, item[0], "boundary"), FLOATS), item[0])
	var rn := nums(r, "ray", "ray")
	var ray := CadaclysmRay.create(rn.slice(0, 3), rn.slice(3, 6))
	for k in 4:
		var n := nums(r, "ray_at_%d" % k, "point")
		ok(all_near(xyz(ray.point_at(n[0])), n.slice(1, 4), FLOATS), "ray_at_%d" % k)

# A profile's (x span, y span, x centre, y centre), off the sheet it bounds.
func measure(p: CadaclysmProfile) -> Array:
	var b := CadaclysmSolid.face(p, XY).raw_bounds(0.01)
	return [b[3] - b[0], b[4] - b[1], (b[3] + b[0]) / 2, (b[4] + b[1]) / 2]

func test_a_profile_turns_scales_mirrors_and_maps():
	var rect := CadaclysmProfile.rect(80, 40)
	var m := measure(rect)
	var rx: float = m[2]
	var ry: float = m[3]
	ok(all_near(measure(rect.rotate([0, 0], PI / 2)).slice(0, 2), [40, 80], 1e-3), "rotate spans")
	ok(all_near(measure(rect.scale([0, 0], 0.5, 2)).slice(0, 2), [40, 80], 1e-3), "scale spans")
	# Off the origin, so the argument order shows.
	ok(all_near(measure(rect.rotate([10, 20], PI / 2)).slice(2, 4), [10 - (ry - 20), 20 + (rx - 10)], 1e-3), "rotate centre")
	ok(all_near(measure(rect.scale([10, 0], 0.5, 2)).slice(2, 4), [10 + 0.5 * (rx - 10), 2 * ry], 1e-3), "scale centre")
	ok(all_near(measure(rect.mirror([100, 0], [0, 1])).slice(2, 3), [200], 1e-3), "mirror")
	ok(all_near(measure(rect.transform2d([1, 0.5, 0, 0, 1, 0])).slice(0, 1), [100], 1e-3), "transform2d")
	refused(func(): return rect.transform2d([1, 2, 0, 2, 4, 0]), "profile_transform2d: the 2D map is singular")
	refused(func(): return rect.transform2d([1, 0, 0, 0, 1]), "transform2d: expected 6 numbers, got 5")

func test_svg():
	var plate := CadaclysmSolid.extrude(plate_outline(), XY, 6)
	var text := plate.svg_text()
	ok(text.begins_with("<svg"), text.left(40))
	ok(text.contains("<path"), "no <path in the solid's svg text")

	var path := tmp("plate.svg")
	eq(plate.svg(path), true)
	ok(FileAccess.get_file_as_string(path).begins_with("<svg"))

	# No scene over the kernel: `up` left out is always "z", so an explicit y-up
	# still reads differently from the default.
	var z_up: String = plate.svg_text_with({"up": "z"})
	var y_up: String = plate.svg_text_with({"up": "y"})
	ok(z_up != y_up, "z-up and y-up read the same")

	var both := CadaclysmBlacksmith.write_svg_text([plate, CadaclysmSolid.cuboid(1, 1, 1)])
	# Two bodies' line groups plus the plate's silhouette group (on by default since fc978acfc).
	eq(both.count("<g id=\""), 3)

	refuses(func(): return plate.svg_text_with({"fov": 200}), "fov")
	eq(plate.svg_text_with({"fov": 200}), "")
	refuses(func(): return plate.svg_with(tmp("no/such/dir/plate.svg"), {"fov": 200}), "fov")
	plate.close()

func test_svg_profile_and_drawing():
	var outline := plate_outline()
	var top_text := outline.svg_text()
	ok(top_text.begins_with("<svg"), top_text.left(40))
	ok(top_text.contains("<path"), "no <path in the profile's svg text")

	var path := tmp("outline.svg")
	eq(outline.svg(path), true)
	ok(FileAccess.get_file_as_string(path).begins_with("<svg"))

	# Pinned against an explicit iso call, not just checked non-empty -- a silently-iso
	# default would make this equal and the assertion below would fail.
	var iso_text: String = outline.svg_text_with({"view": "iso"})
	ok(top_text != iso_text, "profile svg_text did not default to the top view")

	# The widened pair: any mix of solids and profiles, each its own group id -- a
	# solids-only call (test_svg above) still reads exactly as it always did.
	var plate := CadaclysmSolid.extrude(plate_outline(), XY, 6)
	var mixed: String = CadaclysmBlacksmith.write_drawing_svg_text([plate], [outline])
	ok(mixed.contains("<path"), "no <path in the mixed drawing")
	ok(mixed.contains("id=\"solid-0\""), "no solid-0 group in the mixed drawing")
	ok(mixed.contains("id=\"profile-0\""), "no profile-0 group in the mixed drawing")

	var mixed_path := tmp("mixed.svg")
	eq(CadaclysmBlacksmith.write_drawing_svg(mixed_path, [plate], [outline]), true)
	ok(FileAccess.get_file_as_string(mixed_path).begins_with("<svg"))

	refuses(func(): return outline.svg_text_with({"fov": 200}), "fov")
	plate.close()

func test_step_text_takes_no_schema_a_builtin_name_a_path_or_text():
	var solid := CadaclysmSolid.cuboid(1, 2, 3)
	ok(solid.step_text().contains("CONFIG_CONTROL_DESIGN"), "no schema is the built-in AP203")
	ok(solid.step_text("AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF").begins_with("ISO-10303-21;"))
	refuses(func(): return solid.step_text("NO_SUCH_SCHEMA"), "no built-in schema named")
	if schema() != "":
		ok(solid.step_text(schema()).begins_with("ISO-10303-21;"))
	# A long one-line string names no file: it is sent as EXPRESS text, which parses and
	# is then refused for lacking an entity the writer needs.
	var express := "SCHEMA x; ENTITY a; s : STRING; END_ENTITY; END_SCHEMA; -- " + "x".repeat(300)
	var message := refuses(func(): return solid.step_text(express))
	ok(message.begins_with("step: the schema has no entity "), message)
	eq(CadaclysmBlacksmith.write_step_text([solid]), solid.step_text())
	eq(CadaclysmBlacksmith.write_step_text([solid], "", "in").contains("INCH"), true, "the unit reaches the file")
	solid.close()

func test_faces_and_edges_are_queried_selected_filleted_chamfered_and_shelled():
	var box := CadaclysmSolid.cuboid(20, 20, 10)
	var top := box.faces().max(UP).one()
	eq(box.face_kind(top), "plane")
	var frame := box.face_frame(top)
	eq(frame.raw.size(), 12)
	near(frame.raw[11], 1, 1e-9)
	eq(box.faces().planar().facing([0, 0, -1]).one(), box.faces().min(UP).one())
	eq(box.faces().planar().facing(Vector3(0, 0, -1)).one(), box.faces().min(UP).one())
	eq(box.faces().all(), PackedInt64Array(range(box.face_count)))
	eq(box.faces().kind("sphere").all().size(), 0)
	refuses(func(): return box.faces().planar().one(), "query: matched 6 faces: 0, 1, 2, 3, 4, 5")
	eq(box.faces().planar().first(), 0)
	refuses(func(): return box.faces().kind("sphere").one(), "query: matched no faces")
	eq(box.faces().kind("sphere").one(), -1)
	refuses(func(): return box.faces().kind("sphere").first(), "query: matched no faces")
	refuses(func(): return box.faces().facing("up"), "query facing: dir")
	var edges := box.edge_rows
	eq(edges.size(), 12)
	var vertical := []
	for e in edges:
		if e.is_line and absf(e.direction.z) > 0.99:
			vertical.append(e)
	eq(vertical.size(), 4)
	var shape := RegEx.create_from_string("^Edge\\(\\d+, 'line', faces=\\(\\d+, \\d+\\)\\)$")
	for e in vertical:
		eq(e.faces.size(), 2)
		ok(e.segments.size() >= 2)
		eq(e.raw_segments.size(), e.segments.size() * 3)
		ok(shape.search(str(e)) != null, str(e))
	eq(edges.filter(func(e): return not e.is_line).size(), 0)
	ok(box.fillet(vertical, 2).face_count > box.face_count)
	var indices := vertical.map(func(e): return e.index)
	ok(box.chamfer(indices, 1).face_count > box.face_count)
	ok(box.chamfer(PackedInt32Array(indices), 1).face_count > box.face_count)
	ok(box.shell(1, [top]).face_count > box.face_count)
	refuses(func(): return box.fillet(vertical, -1))
	refuses(func(): return box.fillet(["a"], 1), "fillet: edges: expected ints or CadaclysmEdges")

# -- queries: the chain, its canonical JSON, the ids on the shared bracket, the verbs that take them
# (crates/cadaclysm-blacksmith-capi/tests/query_fixture.json is the cases' source; every wrapper's test reads it)

func query_bracket() -> CadaclysmSolid:
	var block := CadaclysmSolid.cuboid(40, 20, 10)
	var holed := block.cut(CadaclysmSolid.cylinder(3, 20).translate(10, 0, -10), 0.01)
	var outside := []
	for i in holed.edges().linear().parallel(UP).all():
		var first: PackedFloat64Array = holed.edge_rows[i].raw_segments
		if absf(first[0]) > 19.9 and absf(first[1]) > 9.9:
			outside.append(i)
	eq(outside.size(), 4, "the block's four vertical outside edges")
	return holed.fillet(outside, 2.0, 0.01)

func test_the_query_fixture_gives_its_json_and_its_ids():
	var s := query_bracket()
	var top := CadaclysmQuery.faces().planar().facing(UP).max(UP)
	var bore := CadaclysmQuery.faces().cylindrical().radius(3)
	var cases := [
		["planar faces", CadaclysmQuery.faces().planar(),
			"{\"faces\":[{\"kind\":\"plane\"}]}",
			[1, 2, 3, 4, 5, 6]],
		["tops", CadaclysmQuery.faces().planar().facing(UP),
			"{\"faces\":[{\"kind\":\"plane\"},{\"facing\":{\"dir\":[0,0,1]}}]}",
			[2]],
		["bore wall", CadaclysmQuery.faces().cylindrical().radius(3),
			"{\"faces\":[{\"kind\":\"cylinder\"},{\"radius\":{\"eq\":3}}]}",
			[0]],
		["vertical faces", CadaclysmQuery.faces().parallel(UP),
			"{\"faces\":[{\"parallel\":{\"dir\":[0,0,1]}}]}",
			[0, 3, 4, 5, 6, 7, 8, 9, 10]],
		["horizontal faces", CadaclysmQuery.faces().perpendicular(UP),
			"{\"faces\":[{\"perpendicular\":{\"dir\":[0,0,1]}}]}",
			[1, 2]],
		["bore rims", CadaclysmQuery.edges().circular().radius(3),
			"{\"edges\":[{\"kind\":\"circle\"},{\"radius\":{\"eq\":3}}]}",
			[0, 2]],
		["convex edges", CadaclysmQuery.edges().convex(),
			"{\"edges\":[{\"convexity\":\"convex\"}]}",
			[0, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18]],
		["edges of the top", CadaclysmQuery.edges().of(top),
			"{\"edges\":[{\"of\":{\"faces\":[{\"kind\":\"plane\"},{\"facing\":{\"dir\":[0,0,1]}},{\"max\":{\"dir\":[0,0,1]}}]}}]}",
			[2, 11, 12, 13, 14, 15, 16, 17, 18]],
		["neighbours of the top that are curved", CadaclysmQuery.faces().adjacent(top).not_(CadaclysmQuery.filter().planar()),
			"{\"faces\":[{\"adjacent\":{\"faces\":[{\"kind\":\"plane\"},{\"facing\":{\"dir\":[0,0,1]}},{\"max\":{\"dir\":[0,0,1]}}]}},{\"not\":[{\"kind\":\"plane\"}]}]}",
			[0, 7, 8, 9, 10]],
		["edges between bore and top", CadaclysmQuery.edges().between(bore, top),
			"{\"edges\":[{\"between\":[{\"faces\":[{\"kind\":\"cylinder\"},{\"radius\":{\"eq\":3}}]},{\"faces\":[{\"kind\":\"plane\"},{\"facing\":{\"dir\":[0,0,1]}},{\"max\":{\"dir\":[0,0,1]}}]}]}]}",
			[2]],
		["vertices of the top", CadaclysmQuery.vertices().of(top),
			"{\"vertices\":[{\"of\":{\"faces\":[{\"kind\":\"plane\"},{\"facing\":{\"dir\":[0,0,1]}},{\"max\":{\"dir\":[0,0,1]}}]}}]}",
			[2, 3, 12, 13, 14, 15, 16, 17, 18, 19]],
		["highest faces", CadaclysmQuery.faces().max(UP),
			"{\"faces\":[{\"max\":{\"dir\":[0,0,1]}}]}",
			[2]],
		["horizontal faces furthest along X (a tie)", CadaclysmQuery.faces().perpendicular(UP).max(RIGHT_X),
			"{\"faces\":[{\"perpendicular\":{\"dir\":[0,0,1]}},{\"max\":{\"dir\":[1,0,0]}}]}",
			[1, 2]],
		["planar or cylindrical", CadaclysmQuery.faces().or_([CadaclysmQuery.filter().planar(), CadaclysmQuery.filter().cylindrical()]),
			"{\"faces\":[{\"or\":[[{\"kind\":\"plane\"}],[{\"kind\":\"cylinder\"}]]}]}",
			[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]],
	]
	eq(cases.size(), 14)
	for c in cases:
		var q: CadaclysmQuery = c[1]
		eq(q.to_json(), c[2], c[0])
		eq(q.all_on(s), PackedInt64Array(c[3]), c[0])
		eq(CadaclysmQuery.from_json(c[2]).to_json(), c[2], c[0] + ": from_json")
		eq(CadaclysmQuery.from_json(c[2]).all_on(s), PackedInt64Array(c[3]), c[0] + ": from_json")

func test_an_empty_query_is_every_entity_and_a_bound_query_needs_no_solid():
	var s := query_bracket()
	eq(s.faces().all(), PackedInt64Array(range(s.face_count)))
	eq(s.edges().all(), PackedInt64Array(range(s.edge_rows.size())))
	eq(s.vertices().all(), PackedInt64Array(range(s.vertex_count)))
	eq(s.faces().planar().all(), PackedInt64Array([1, 2, 3, 4, 5, 6]))
	eq(CadaclysmQuery.faces().planar().all_on(s), PackedInt64Array([1, 2, 3, 4, 5, 6]))
	refuses(func(): return CadaclysmQuery.faces().planar().all(), "query: no solid")
	eq(CadaclysmQuery.faces().planar().all().size(), 0)
	eq(CadaclysmQuery.faces().planar().one(), -1)
	# a bound query given another solid runs on that one
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	eq(s.faces().planar().all_on(cube), PackedInt64Array([0, 1, 2, 3, 4, 5]))
	eq(cube.faces().planar().facing(UP).one(), cube.faces().max(UP).one())
	eq(s.faces().entity(), "faces")
	eq(s.edges().entity(), "edges")
	eq(s.vertices().entity(), "vertices")

func test_one_and_first_say_what_they_found():
	var s := query_bracket()
	refuses(func(): return s.faces().planar().one(), "query: matched 6 faces: 1, 2, 3, 4, 5, 6")
	eq(s.faces().planar().one(), -1)
	refuses(func(): return s.faces().kind("sphere").one(), "query: matched no faces")
	refuses(func(): return s.edges().kind("hyperbola").first(), "query: matched no edges")
	eq(s.faces().planar().first(), 1)
	eq(s.faces().planar().facing(UP).one(), 2)
	eq(s.faces().cylindrical().radius(3).one(), 0)
	eq(s.faces().kind(["sphere", "torus"]).all().size(), 0, "an empty result is not a failure")
	# a library refusal carries its own text
	var wrong := CadaclysmQuery.from_json('{"faces":[{"convexity":"convex"}]}')
	refuses(func(): return wrong.all_on(s), "query_faces: ")

func test_a_query_is_immutable_and_reads_its_json_back():
	var base := CadaclysmQuery.faces()
	var longer := base.planar()
	eq(base.to_json(), '{"faces":[]}')
	ok(longer != base)
	eq(longer.to_json(), '{"faces":[{"kind":"plane"}]}')
	var rich := CadaclysmQuery.faces().kind(["plane", "cone"]).radius(1).radius(2, 0.1).radius_between(NAN, 5).area_between(1, NAN) \
		.facing(UP, 0.1).parallel(RIGHT_X).perpendicular([0, 1, 0]).and_([CadaclysmQuery.filter().planar(), CadaclysmQuery.filter().radius(1)]) \
		.not_(CadaclysmQuery.filter().radius_between(1, NAN)).max(UP, 0.01).min(RIGHT_X).largest(1e-6).smallest().nearest([0, 0, 0], 0.5)
	eq(CadaclysmQuery.from_json(rich.to_json()).to_json(), rich.to_json())
	eq(CadaclysmQuery.faces().radius(1e-6).radius(1e-5).radius(0.1 + 0.2).to_json(), '{"faces":[{"radius":{"eq":1e-6}},{"radius":{"eq":0.00001}},{"radius":{"eq":0.30000000000000004}}]}')
	eq(CadaclysmQuery.faces().facing(-UP).to_json(), '{"faces":[{"facing":{"dir":[0,0,-1]}}]}')
	var edges := CadaclysmQuery.edges().linear().length(2).length_between(1, 3).concave(0.2).smooth().between(CadaclysmQuery.faces(), CadaclysmQuery.faces())
	eq(CadaclysmQuery.from_json(edges.to_json()).to_json(), edges.to_json())
	eq(CadaclysmQuery.vertices().ref([1, 2, 3]).to_json(), '{"vertices":[{"ref":{"at":[1,2,3]}}]}')
	eq(CadaclysmQuery.faces().ref([1, 0, 0, 5, 0, 0, 1, 2.5]).to_json(), '{"faces":[{"ref":{"surface":1,"at":[0,0,5],"normal":[0,0,1],"extent":2.5}}]}')
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	eq(CadaclysmQuery.faces().ref(cube.face_ref(2)).all_on(cube), PackedInt64Array([2]), "a recorded reference finds its face")
	# the refusals
	refuses(func(): return CadaclysmQuery.faces().facing([1, 2]), "query facing: dir")
	refuses(func(): return CadaclysmQuery.faces().radius(NAN), "query: radius: needs a number")
	refuses(func(): return CadaclysmQuery.faces().radius_between(NAN, NAN), "give a bound")
	refuses(func(): return CadaclysmQuery.faces().kind(3), "query: kind")
	refuses(func(): return CadaclysmQuery.faces().and_(["planar"]), "a branch is a CadaclysmQuery.filter() chain")
	refuses(func(): return CadaclysmQuery.faces().of(CadaclysmQuery.filter().planar()), "not a filter")
	refuses(func(): return CadaclysmQuery.from_json('{"faces":[{"nope":1}]}'), "unknown step `nope`")
	refuses(func(): return CadaclysmQuery.from_json('{"faces":[{"radius":{"eq":NaN}}]}'), "not a JSON number")
	refuses(func(): return CadaclysmQuery.from_json("{"), "query: not valid JSON")
	refuses(func(): return CadaclysmQuery.filter().planar().to_json(), "a filter has no JSON")
	refuses(func(): return CadaclysmQuery.filter().planar().all_on(cube), "a filter has no faces")

func test_verbs_take_queries_where_they_take_ids():
	var s := query_bracket()
	var top := s.faces().planar().facing(UP)
	var rim := s.edges().of(top)
	var volume := func(x: CadaclysmSolid) -> float: return x.mass()["volume"]
	var by_query := s.fillet(rim, 0.5)
	var by_ids := s.fillet(rim.all(), 0.5)
	eq(by_query.face_count, by_ids.face_count)
	near(volume.call(by_query), volume.call(by_ids), 1e-6)
	eq(s.chamfer(rim, 0.5).face_count, s.chamfer(rim.all(), 0.5).face_count)
	var hollow := s.shell_with(2.0, top)
	ok(volume.call(hollow) < volume.call(s) and hollow.face_count > s.face_count)
	near(volume.call(hollow), volume.call(s.shell_with(2.0, top.all())), 1e-6)
	eq(s.shell(2.0, PackedInt32Array(Array(top.all()))).face_count, hollow.face_count)
	refuses(func(): return s.shell_with(2.0, s.edges()), "shell: needs a query of faces, not edges")
	refuses(func(): return s.fillet(s.faces(), 1.0), "needs a query of edges, not faces")
	refuses(func(): return s.fillet(CadaclysmQuery.filter().planar(), 1.0), "a filter has no faces")
	# a single face: the query must pick one
	eq(s.face_frame(top).raw, s.face_frame(top.one()).raw)
	refuses(func(): return s.face_frame(s.edges().linear()), "face_frame: needs a query of faces, not edges")
	refuses(func(): return s.face_frame(s.faces().planar()), "query: matched 6 faces")
	ok(s.coloured_with("red", top).face_colour(2).is_equal_approx(Color.RED))
	eq(s.coloured_with("red", 2).face_colour(2), s.coloured("red", 2).face_colour(2))
	var first := rim.first()
	ok(s.edges_coloured_with("blue", rim).edge_colour(first).is_equal_approx(Color.BLUE))
	eq(s.edges_coloured_with("blue", rim.all()).edge_colour(first), s.edges_coloured_with("blue", rim).edge_colour(first))
	eq(s.drop_faces(top).face_count, s.drop_faces(top.all()).face_count)
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var lid := cube.faces().max(UP)
	near(volume.call(cube.push_pull(lid, 1.0)), 12.0, 1e-6)
	near(volume.call(cube.push_pull(lid.one(), 1.0)), 12.0, 1e-6)
	eq(s.offset_face(top, 1.0).face_count, s.offset_face(2, 1.0).face_count)
	eq(s.with_note(top, rim, "top").pmi.size(), 1)

func test_shell_varied_gives_a_face_its_own_wall():
	var block := CadaclysmSolid.cuboid(20, 20, 10)
	var top := block.faces().max(UP).one()
	var floor_ := block.faces().min(UP).one()
	var tray := block.shell_varied(2.0, [top], [floor_], PackedFloat64Array([4.0]))
	var want := 4000.0 - 16.0 * 16.0 * 6.0
	near(tray.mass()["volume"], want, 0.002 * want)
	# queries pick the faces as ids do
	var by_query := block.shell_varied(2.0, block.faces().max(UP), block.faces().min(UP), PackedFloat64Array([4.0]))
	near(by_query.mass()["volume"], tray.mass()["volume"], 1e-6)
	refuses(func(): return block.shell_varied(2.0, [top], [top], PackedFloat64Array([3.0])), "an open face has no wall")
	refuses(func(): return block.shell_varied(2.0, [top], [floor_], PackedFloat64Array([4.0, 5.0])), "thicknesses")

func test_thread_and_hole_take_queries_where_they_take_faces():
	var volume := func(x: CadaclysmSolid) -> float: return x.mass()["volume"]
	var rod := CadaclysmSolid.cylinder(5, 12)
	var side := rod.faces().cylindrical()
	var face := side.one()
	var by_ids: Array = rod.thread(face, "M10")
	var by_query: Array = rod.thread(side, "M10")
	ok(by_query.size() == 2 and by_ids.size() == 2, Cadaclysm.last_error())
	near(volume.call(by_query[0]), volume.call(by_ids[0]), 1e-6)
	near(volume.call(rod.thread_tool(side, "M10")), volume.call(rod.thread_tool(face, "M10")), 1e-6)
	ok(rod.cosmetic_thread(side, "M10") != null, Cadaclysm.last_error())
	refuses(func(): return rod.thread(rod.edges(), "M10"), "needs a query of faces, not edges")
	refuses(func(): return rod.thread(rod.faces().planar(), "M10"), "query: matched 2 faces")
	# a hole ending on a face named by a query or an index
	var block := CadaclysmSolid.cuboid(20, 20, 20)
	var floor := block.faces().min(UP)
	var a: Array = block.hole_to_face([0, 0, 10], 4, floor)
	var b: Array = block.hole_to_face([0, 0, 10], 4, floor.one())
	ok(a.size() == 2 and b.size() == 2, Cadaclysm.last_error())
	eq(a[0].face_count, b[0].face_count)
	near(volume.call(a[0]), volume.call(b[0]), 1e-6)
	near(volume.call(block.hole_tool_to_face([0, 0, 10], 4, floor)), volume.call(block.hole_tool_to_face([0, 0, 10], 4, floor.one())), 1e-6)
	var tapped: Array = block.hole_threaded_to_face([0, 0, 10], 0, {"size": "M8"}, floor)
	ok(tapped.size() == 2, Cadaclysm.last_error())
	ok(block.hole_threaded_tool_to_face([0, 0, 10], 0, {"size": "M8"}, floor) != null, Cadaclysm.last_error())
	refuses(func(): return block.hole_to_face([0, 0, 10], 4, block.edges()), "needs a query of faces, not edges")

func test_the_selector_and_its_friends_are_gone_and_the_accessors_renamed():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	for name in ["select_face", "convex_edges", "concave_edges", "get_faces", "get_edges"]:
		ok(not cube.has_method(name), name + " is gone")
	for name in ["faces", "edges", "vertices"]:
		ok(cube.has_method(name), name + " is a query root")
	eq(cube.face_count, 6)
	eq(cube.edge_rows.size(), 12)
	ok(cube.edge_rows[0] is CadaclysmEdge)
	eq(cube.edges().convex().all(), PackedInt64Array(range(12)))
	eq(cube.edges().concave().all().size(), 0)

func test_a_profile_becomes_a_sheet_and_the_sheet_a_solid():
	var outline := CadaclysmProfile.rect(80, 40).with_hole(CadaclysmProfile.circle(4))
	var sheet := CadaclysmSolid.face(outline, XY)
	eq(sheet.face_count, 1)
	eq(sheet.face_kind(0), "plane")
	eq(sheet.face_frame(0).raw.slice(9), PackedFloat64Array([0, 0, 1]))
	eq(sheet.extrude_faces(6).face_count, CadaclysmSolid.extrude(outline, XY, 6).face_count)
	eq(CadaclysmSolid.face(outline, CadaclysmFrame.xz()).face_count, 1)

func test_push_pull_split_and_rounds_and_bevels_remade():
	var box := CadaclysmSolid.cuboid(40, 20, 10)
	var top := box.faces().max(UP).one()
	var taller := box.push_pull(top, 6)
	eq(taller.face_count, 6)
	ok(taller.is_watertight())
	eq(box.push_pull(top, -4).face_count, 6)
	var spring := CadaclysmSolid.coil(CadaclysmProfile.circle(1).translate(10, 0), [0, 0, 0], [0, 0, 1], 4, 2)
	ok(spring.is_watertight())
	var pipe := CadaclysmSolid.pipe(CadaclysmSweepPath.at([0, 0, 0]).line_to([0, 0, 10]), 2, 0.5)
	ok(pipe.is_watertight())
	eq(pipe.face_count, 6, "two walls outside, two in the bore, two ends")
	var halves := box.split_by_plane([[10, 0, 0], [0, 1, 0], [0, 0, 1], [1, 0, 0]])
	eq(halves.size(), 2)
	eq(halves[0].face_count, 6)
	eq(halves[1].face_count, 6)
	eq(box.lumps().size(), 1)
	refuses(func(): return box.split_by_plane([[0, 0, 50], [1, 0, 0], [0, 1, 0], [0, 0, 1]]), "split_by_plane: the plane does not cross")
	eq(box.split_by_plane([[0, 0, 50], [1, 0, 0], [0, 1, 0], [0, 0, 1]]).size(), 0)
	# A rectangle drawn above a sphere cores it: the ball with a square hole, then the core.
	var ball := CadaclysmSolid.sphere(10)
	var cored := ball.split_by_profile(CadaclysmProfile.rect(6, 6), [[0, 0, 40], [1, 0, 0], [0, 1, 0], [0, 0, 1]])
	eq(cored.size(), 2)
	var outside: float = cored[0].mass()["volume"]
	var inside: float = cored[1].mass()["volume"]
	var whole: float = ball.mass()["volume"]
	ok(inside > 0 and inside < outside, "the core is the smaller body: %f %f" % [outside, inside])
	ok(absf(outside + inside - whole) < 0.01 * whole, "the hole and the core add up to the ball")
	refuses(func(): return ball.split_by_profile(CadaclysmProfile.rect(6, 6), [[30, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1]]), "split_by_profile: ")
	var slab := CadaclysmSolid.cuboid(40, 20, 2)
	var parts := box.split(slab)
	ok(parts.size() >= 2, "a box split by a slab through it is at least two bodies, got %d" % parts.size())
	var can := CadaclysmSolid.cylinder(5, 10)
	var caps := [can.faces().max(UP).one(), can.faces().min(UP).one()]
	var wall := -1
	for i in 3:
		if not caps.has(i):
			wall = i
	var fatter := can.push_pull(wall, 2)
	ok(fatter.is_watertight())
	eq(fatter.face_count, 3)
	var block := CadaclysmSolid.cuboid(30, 20, 12)
	var edge := -1
	for e in block.edge_rows:
		if edge == -1 and e.is_line and absf(e.direction.x) > 0.99:
			edge = e.index
	var rounded := block.fillet([edge], 2)
	var band: int = count_faces(rounded, "cylinder")[0]
	eq(rounded.refillet(band, 3).face_count, 7)
	eq(rounded.unfillet(band).face_count, 6)
	var walls := CadaclysmSolid.extrude_open(CadaclysmProfile.rect(20, 10), XY, 8)
	var thick := walls.thicken(1)
	ok(thick.is_watertight())
	eq(thick.face_count, 16)
	var message := refuses(func(): return walls.thicken(0))
	ok(message.begins_with("thicken: "), message)
	var bevelled := block.chamfer([edge], 2)
	var bevel := -1
	for i in bevelled.face_count:
		var nz := snappedf(bevelled.face_frame(i).raw[11], 1e-6)
		if bevel == -1 and bevelled.face_kind(i) == "plane" and nz != 0 and nz != 1 and nz != -1:
			bevel = i
	ok(bevel != -1, "a bevel face")
	eq(bevelled.rechamfer(bevel, 3).face_count, 7)
	eq(bevelled.unchamfer(bevel).face_count, 6)
	var joined := box.join(box.face_sheet(top).extrude_faces(6))
	eq(joined.face_count, 10)
	eq(joined.merge_flush().face_count, 6)
	eq(box.join(box.face_sheet(top).extrude_faces(6), 0.05, true).face_count, 6, "merged as it joins")

func test_an_open_profile_closes_with_a_line_back_to_its_start():
	var ell := CadaclysmProfile.path([0, 0]).line_to(10, 0).line_to(10, 5).end_open()
	eq(CadaclysmSolid.extrude_open(ell, XY, 2).face_count, 2)
	eq(CadaclysmSolid.extrude_open(ell.close_loop(), XY, 2).face_count, 3)

func test_open_profiles_chain_into_one_in_any_order():
	var side := func(a, b): return CadaclysmProfile.path(a).line_to(b[0], b[1]).end_open()
	var rect := CadaclysmProfile.chain([side.call([0, 0], [10, 0]), side.call([10, 5], [0, 5]), side.call([0, 0], [0, 5]),
		side.call([10, 0], [10, 5])])
	eq(CadaclysmSolid.extrude(rect, XY, 2).face_count, 6)
	eq(CadaclysmSolid.extrude_open(CadaclysmProfile.chain([side.call([0, 0], [10, 0]), side.call([10, 5], [10, 0])]), XY, 2).face_count, 2)
	var message := refuses(func(): return CadaclysmProfile.chain([side.call([0, 0], [1, 0]), side.call([5, 5], [6, 5])]))
	eq(message, "chain: piece 1 does not meet the others")

# ---- the forge's 2D profile calls (the other wrappers' from_pieces & co., 2026-11-16) ----
# Python's test_profile_* in test_cadaclysm_blacksmith.py. Pieces go in and come out as
# JSON text, as CadaclysmBlacksmith.build gives its record.

func line_piece(x0: float, y0: float, x1: float, y1: float) -> Dictionary:
	return {"kind": "line", "x0": x0, "y0": y0, "x1": x1, "y1": y1}

func pieces_of(p: CadaclysmProfile) -> Array:
	return JSON.parse_string(p.pieces_json())

func test_profile_from_pieces_round_trips_its_pieces():
	var pieces := [line_piece(0, 0, 10, 0), {"kind": "arc", "x0": 10, "y0": 0, "xm": 15, "ym": 5, "x1": 10, "y1": 10},
		line_piece(10, 10, 0, 10)]
	var closed := CadaclysmProfile.from_pieces(JSON.stringify(pieces), true)
	ok(closed != null, Cadaclysm.last_error())
	var back := pieces_of(closed)
	eq(back.map(func(q): return q.has("xm")), [false, true, false, false], "three pieces and the closing side")
	var again := CadaclysmProfile.from_pieces(closed.pieces_json())
	ok(all_near(again.bounds(), closed.bounds(), 1e-9), "%s %s" % [again.bounds(), closed.bounds()])
	eq(CadaclysmSolid.extrude(again, XY, 2).face_count, 6, "four sides and two caps")
	refuses(func(): return CadaclysmProfile.from_pieces(JSON.stringify([{"kind": "nope"}])), "0")
	refuses(func(): return CadaclysmProfile.from_pieces("not json"))

func test_profile_bounds_are_the_curves_own_extremes():
	var b := CadaclysmProfile.circle(5).bounds()
	ok(b is PackedFloat64Array and all_near(b, [-5, -5, 5, 5], 1e-12), str(b))
	ok(all_near(CadaclysmProfile.rect(4, 2).bounds(), [-2, -1, 2, 1], 1e-12), str(CadaclysmProfile.rect(4, 2).bounds()))

func test_profile_reversed_twice_is_the_profile():
	var open := CadaclysmProfile.from_pieces(JSON.stringify([line_piece(0, 0, 10, 0), line_piece(10, 0, 10, 5)]))
	var turned := open.reversed()
	var first: Dictionary = pieces_of(turned)[0]
	ok(all_near([first["x0"], first["y0"]], [10, 5], 1e-9), str(first))
	var ends := func(p: CadaclysmProfile) -> Array:
		var out := []
		for q in pieces_of(p):
			out.append_array([q["x0"], q["y0"], q["x1"], q["y1"]])
		return out
	ok(all_near(ends.call(turned.reversed()), ends.call(open), 1e-9), "twice is the profile")
	ok(not all_near(ends.call(turned), ends.call(open), 1e-9), "once is not")

func test_profile_fillet_corner_cuts_back_to_the_tangent_points():
	var a := CadaclysmProfile.from_pieces(JSON.stringify([line_piece(0, 0, 10, 0)]))
	var b := CadaclysmProfile.from_pieces(JSON.stringify([line_piece(10, 0, 10, 10)]))
	var got: Dictionary = JSON.parse_string(CadaclysmProfile.fillet_corner(a, b, 2))
	var keys := got.keys()
	keys.sort()
	eq(keys, ["a", "arc", "b"])
	ok(near(got["a"][-1]["x1"], 8, 1e-9) and near(got["b"][0]["y0"], 2, 1e-9), str(got))
	var arc: Dictionary = got["arc"]
	ok(all_near([arc["x0"], arc["y0"], arc["x1"], arc["y1"]], [8, 0, 10, 2], 1e-9), str(arc))
	var joined := CadaclysmProfile.from_pieces(JSON.stringify(got["a"] + [arc] + got["b"]))
	ok(all_near(joined.bounds(), [0, 0, 10, 10], 1e-9), str(joined.bounds()))
	eq(CadaclysmProfile.fillet_corner(a, b, 2, NAN), CadaclysmProfile.fillet_corner(a, b, 2), "NaN is the effective tolerance")
	refuses(func(): return CadaclysmProfile.fillet_corner(a, b, 50))
	eq(CadaclysmProfile.fillet_corner(a, b, 50), "")

func test_colours_are_set_read_back_and_inherited():
	var block := CadaclysmSolid.cuboid(10, 10, 10)
	eq(block.colour, null)
	var top := block.faces().max(UP).one()
	var painted := block.coloured("#cc9966").coloured([0.2, 0.4, 1], top)
	ok(painted.colour.is_equal_approx(Color(0.8, 0.6, 0.4)), str(painted.colour))
	ok(painted.face_colour(top).is_equal_approx(Color(0.2, 0.4, 1)))
	ok(painted.translate(5, 0, 0).face_colour(top).is_equal_approx(Color(0.2, 0.4, 1)))
	eq(block.coloured("#fff").colour, Color(1, 1, 1))
	eq(block.coloured(Color(0, 1, 0)).colour, Color(0, 1, 0))
	var cut := painted.cut(CadaclysmSolid.cylinder(2, 20).translate(0, 0, -10).coloured([1, 0, 0]))
	var bore := count_faces(cut, "cylinder")
	ok(bore.size() > 0)
	for f in bore:
		eq(cut.face_colour(f), Color(1, 0, 0))
	refuses(func(): return block.coloured([1.5, 0, 0]), "coloured: r, g and b must be in 0..1")
	refuses(func(): return block.coloured("#fff", -2), "coloured: face -2 is not one of the solid's 6")
	refuses(func(): return block.coloured("#fff", 6), "face 6")
	refuses(func(): return block.face_colour(6), "colour: face 6 is not one of the solid's 6")
	eq(block.coloured("red").colour, Color(1, 0, 0))
	refuses(func(): return block.coloured("notacolour"), "coloured: a colour is")
	var painted_mesh := painted.array_mesh()
	ok((painted_mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.is_equal_approx(Color(0.8, 0.6, 0.4)), "the mesh is painted the solid's colour")

func test_edge_colours_are_set_read_back_and_an_empty_list_colours_none():
	var block := CadaclysmSolid.cuboid(10, 10, 10)
	eq(block.edge_colour(0), null)
	var gold_edges := block.edges_coloured("#cc9966")
	ok(gold_edges.edge_colour(0).is_equal_approx(Color(0.8, 0.6, 0.4)), "edges_coloured(colour) should colour every edge")
	eq(gold_edges.edges_coloured_with("#cc9966", null).edge_colour(0), gold_edges.edge_colour(0))
	var picked := gold_edges.edges_coloured_with([0.2, 0.4, 1], [0])
	ok(picked.edge_colour(0).is_equal_approx(Color(0.2, 0.4, 1)), str(picked.edge_colour(0)))
	ok(picked.edge_colour(1).is_equal_approx(Color(0.8, 0.6, 0.4)), str(picked.edge_colour(1)))
	ok(picked.edge_polyline_colours().size() > 0, "edge_polyline_colours was empty on a solid with edge paint")
	var rect_colour: Variant = CadaclysmProfile.rect(10, 4).coloured("#cc9966").colour
	ok(rect_colour.is_equal_approx(Color(0.8, 0.6, 0.4)), str(rect_colour))
	# block is untouched -- edges_coloured returns a new solid, as coloured does.
	eq(block.edge_colour(0), null)
	# An empty edges list colours no edge -- only a null edges list (edges_coloured's own
	# case) colours every edge.
	var none_coloured := block.edges_coloured_with("#cc9966", [])
	eq(none_coloured.edge_colour(0), null)

func test_a_frame_is_built_checked_and_passed_where_twelve_numbers_go():
	eq(CadaclysmFrame.xy().raw, PackedFloat64Array(XY))
	eq(CadaclysmFrame.xz().raw, PackedFloat64Array([0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0]))
	eq(CadaclysmFrame.yz().raw, PackedFloat64Array([0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0]))
	eq(CadaclysmFrame.xy().raw[11], 1.0)
	ok(CadaclysmFrame.at([1, 2, 3], [0, 0, 7]).is_equal_approx(CadaclysmFrame.xy(Vector3(1, 2, 3))))
	ok(CadaclysmFrame.at([0, 0, 0], [0, -1, 0]).is_equal_approx(CadaclysmFrame.xz()))
	ok(CadaclysmFrame.at([0, 0, 0], [2, 0, 0]).is_equal_approx(CadaclysmFrame.yz()))
	var f := CadaclysmFrame.at([0, 0, 0], [0, 0, -1], Vector3(1, 1, 5))
	var h := sqrt(0.5)
	ok(all_near(f.raw.slice(3, 6), [h, h, 0]) and all_near(f.raw.slice(6, 9), [h, -h, 0]))
	eq(f.raw.slice(9), PackedFloat64Array([0, 0, -1]))
	eq(f.z, Vector3(0, 0, -1))
	ok(CadaclysmFrame.xy().offset(5).is_equal_approx(CadaclysmFrame.xy(Vector3(0, 0, 5))))
	ok(all_near(CadaclysmFrame.xz().offset(2).raw.slice(0, 3), [0, -2, 0]))
	eq(CadaclysmFrame.xy().translate(1, 2, 3).origin, Vector3(1, 2, 3))
	ok(CadaclysmFrame.create([0, 0, 0], [3, 0, 0], [0, 2, 0], [0, 0, 9]).is_equal_approx(CadaclysmFrame.xy()), "normalised")
	refuses(func(): return CadaclysmFrame.create([0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 0, 1]), "not square")
	refuses(func(): return CadaclysmFrame.create([0, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, -1]), "left-handed")
	# `Frame.of` is, unlike every other frame-taking call, itself the checked
	# constructor for a raw array (as Python's `Frame.of` builds through the checked
	# `Frame(...)`), so a mirrored array is refused here too -- in this crate's own
	# "left-handed" wording, since `of` never reaches the kernel to say "right-handed
	# and orthonormal" (only `CadaclysmAssembly.place`'s raw, unchecked path does, spec
	# §5 fact 7). Round-trip regression: `frame()`'s raw-array path moved to
	# `bs::Frame::raw_unchecked` for `place`'s sake and silently carried `of` along with
	# it, until `of` re-validated its own result.
	refuses(func(): return CadaclysmFrame.of([0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, -1]), "left-handed")
	refuses(func(): return CadaclysmFrame.at([0, 0, 0], [0, 0, 0]), "no direction")
	refuses(func(): return CadaclysmFrame.at([0, 0, 0], [0, 0, 1], Vector3(0, 0, -2)), "along the normal")
	ok(str(CadaclysmFrame.xy()).begins_with("Frame(origin="), str(CadaclysmFrame.xy()))
	var lid := CadaclysmSolid.extrude(CadaclysmProfile.rect(10, 4), CadaclysmFrame.xy(Vector3(0, 0, 5)), 2)
	ok(all_near(lid.raw_bounds(), [-5, -2, 5, 5, 2, 7]), str(lid.raw_bounds()))
	var wall := CadaclysmSolid.extrude(CadaclysmProfile.rect(10, 4), CadaclysmFrame.xz(Vector3(0, 3, 0)), 1)
	near(wall.raw_bounds()[1], 2, 1e-9)
	near(wall.raw_bounds()[4], 3, 1e-9)
	var top := CadaclysmFrame.of(lid.face_frame(lid.faces().max(UP).one()).raw)
	near(top.raw[2], 7, 1e-9)
	ok(all_near(top.raw.slice(9), [0, 0, 1]))
	# Four triples, a Transform3D and a CadaclysmFrame go wherever twelve numbers do.
	eq(CadaclysmSolid.extrude(CadaclysmProfile.rect(1, 1), [[0, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1]], 1).face_count, 6)
	eq(CadaclysmSolid.extrude(CadaclysmProfile.rect(1, 1), Transform3D.IDENTITY, 1).face_count, 6)
	refuses(func(): return CadaclysmSolid.extrude(CadaclysmProfile.rect(1, 1), [0, 0, 0], 1), "frame: expected 12 numbers, got 3")
	refuses(func(): return CadaclysmSolid.extrude(CadaclysmProfile.rect(1, 1), "xy", 1), "expected a CadaclysmFrame, a Transform3D or 12 numbers")
	# A Transform3D both ways: a turn and a move survive; a scale is refused.
	var turned := Transform3D(Basis(Vector3.UP, 0.5), Vector3(1, 2, 3))
	var back := CadaclysmFrame.from_transform(turned).to_transform()
	ok(back.is_equal_approx(turned), str(back))
	ok(CadaclysmFrame.of(turned).is_equal_approx(CadaclysmFrame.from_transform(turned)))
	refuses(func(): return CadaclysmFrame.from_transform(Transform3D.IDENTITY.scaled(Vector3.ONE * 2)), "scales")
	var moved := CadaclysmSolid.cuboid(2, 2, 2).place(Transform3D(Basis.IDENTITY, Vector3(10, 20, 30)))
	ok(all_near(moved.raw_bounds().slice(0, 3), [9, 19, 29], 1e-6), str(moved.raw_bounds()))

func test_sweep_loft_taper_and_open_sheets():
	var sp := CadaclysmSweepPath.at([0, 0, 0]).line_to([0, 0, 20]).arc([10, 0, 20], [0, 1, 0], PI / 2)
	ok(CadaclysmSolid.sweep(CadaclysmProfile.circle(2), XY, sp).face_count > 0)
	ok(CadaclysmSolid.sweep_open(CadaclysmProfile.path([-2, 0]).line_to(2, 0).end_open(), XY, sp).face_count > 0)
	sp.close()
	sp.close()
	refuses(func(): return sp.line_to([1, 1, 1]), "sweep_path: closed")
	refuses(func(): return CadaclysmSolid.sweep(CadaclysmProfile.circle(2), XY, sp), "sweep_path: closed")
	var up := [0, 0, 10, 1, 0, 0, 0, 1, 0, 0, 0, 1]
	ok(CadaclysmSolid.loft(CadaclysmProfile.rect(10, 10), XY, CadaclysmProfile.polygon([[-2, -3], [3, -2], [2, 3], [-3, 2]]), up).face_count > 0)
	ok(CadaclysmSolid.loft_open(CadaclysmProfile.path([0, 0]).line_to(10, 0).end_open(), XY,
		CadaclysmProfile.path([0, 0]).line_to(10, 0).end_open(), up).face_count > 0)
	eq(CadaclysmSolid.extrude_tapered(CadaclysmProfile.rect(10, 10), XY, 5, 0.1).face_count, 6)
	var sheet := CadaclysmSolid.extrude_open(CadaclysmProfile.path([0, 0]).line_to(10, 0).end_open(), XY, 5)
	ok(sheet.face_count >= 1)
	ok(CadaclysmSolid.extrude_open_tapered(CadaclysmProfile.path([0, 0]).line_to(10, 0).end_open(), XY, 5, 0.1).face_count >= 1)
	ok(sheet.extrude_faces(2).face_count > sheet.face_count)
	ok(CadaclysmSolid.revolve_open(CadaclysmProfile.path([5, 0]).line_to(6, 0).end_open(), [0, 0, 0], [0, 1, 0], PI).face_count >= 1)
	ok(CadaclysmSolid.revolve(CadaclysmProfile.rect(2, 2).translate(5, 0), Vector3.ZERO, Vector3.UP, PI).face_count > 0)
	ok(CadaclysmSweepPath.at(Vector3.ZERO) is CadaclysmSweepPath)

func test_watertightness_is_checked_and_a_bad_tolerance_fails():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	eq(cube.is_watertight(), true)
	eq(cube.leaked_edges(), 0)
	eq(cube.unpaired_edges(), 0)
	var sheet := CadaclysmSolid.extrude_open(CadaclysmProfile.rect(4, 4), XY, 2)
	eq(sheet.is_watertight(), false)
	ok(sheet.leaked_edges(0.05) > 0)
	ok(sheet.unpaired_edges(0.05) > 0)
	var message := refuses(func(): return cube.leaked_edges(-1))
	ok(message.begins_with("leaked_edges: tolerance must be positive and finite"), message)
	eq(cube.leaked_edges(-1), -1)
	message = refuses(func(): return cube.unpaired_edges(-1))
	ok(message.begins_with("unpaired_edges: "), message)

func test_manifold_is_read_off_the_topology():
	var m := CadaclysmSolid.cuboid(2, 2, 2).manifold
	eq(m["faces"], 6)
	eq(m["edges"], 12)
	eq(m["vertices"], 8)
	eq(m["boundary_edges"], 0)
	eq(m["non_manifold_edges"], 0)
	eq(m["non_manifold_vertices"], 0)
	eq(m["is_manifold"], true)
	eq(m["is_closed"], true)
	var sheet := CadaclysmSolid.extrude_open(CadaclysmProfile.rect(4, 4), XY, 2).manifold
	eq(sheet["faces"], 4)
	eq(sheet["is_manifold"], true)
	eq(sheet["is_closed"], false)
	eq(sheet["boundary_edges"], 8)

# ---- the health report and healing (healing in the other wrappers, 2026-10-29) --------
# Python's figures (test_health_* / test_healed_* in test_cadaclysm_blacksmith.py).

func rel(actual: float, expected: float, tolerance: float, message := "") -> bool:
	return ok(absf(actual - expected) <= tolerance * absf(expected), "%s expected %s (rel %s), got %s" % [message, expected, tolerance, actual])

func test_health_of_a_closed_cuboid_finds_nothing():
	var box := CadaclysmSolid.cuboid(10, 10, 10)
	var h := box.health()
	eq(h["free_edges"].size(), 0)
	eq(h["wires"].size(), 0)
	eq(h["small"].size(), 0)
	eq(h["cracks"], null)
	rel(h["extent"], 10 * sqrt(3.0), 1e-12, "extent")
	rel(h["rounding"], 1e-7 * h["extent"], 1e-12, "rounding")
	rel(h["tolerance"], 1e-4 * h["extent"], 1e-12, "tolerance")
	eq([h["loose_edges"], h["worst_loose"], h["sew_pairs"], h["sew_refused"], h["sew_worst_gap"], h["worst_gap"]], [0, 0.0, 0, 0, 0.0, 0.0])
	var c: Dictionary = box.health(0.0, true)["cracks"]
	eq([c["watertight"], c["open"], c["folded"], c["crossings"]], [true, 0, 0, 0])
	eq(c["edges"], PackedInt64Array())
	eq(box.health(0.5)["tolerance"], 0.5)
	eq(box.health(-1)["tolerance"], h["tolerance"])
	eq(box.health(NAN)["tolerance"], h["tolerance"])

func test_health_of_an_open_rim_lists_its_four_free_edges():
	var open := CadaclysmSolid.cuboid(10, 10, 10).drop_faces([0])
	var h := open.health()
	eq(h["free_edges"].size(), 4)
	eq(h["wires"].size(), 1)
	var w: Dictionary = h["wires"][0]
	eq([w["first"], w["count"], w["closed"]], [0, 4, true])
	near(w["length"], 40, 1e-9, "wire length")
	var rows := []
	for e in h["free_edges"]:
		rows.append([e["trim"], e["edge"], e["face"], e["partner"]])
		eq([e["wire"], e["shared_ends"]], [0, 0])
		near(e["length"], 10, 1e-9, "length")
		near(e["gap"], 10, 1e-9, "gap")
	eq(rows, [[4, 3, 1, 2], [16, 2, 4, 3], [11, 1, 2, 0], [15, 0, 3, 1]])
	near(h["worst_gap"], 10, 1e-9, "worst_gap")
	var c: Dictionary = open.health(0.0, true)["cracks"]
	eq([c["watertight"], c["open"], c["folded"], c["crossings"], c["edges"]], [false, 0, 0, 0, PackedInt64Array()])
	# A triangle sheet's three free edges are each other's neighbours on the wire, so none has
	# a partner: -1, the gap infinite.
	var tri := CadaclysmSolid.face(CadaclysmProfile.regular_polygon([0, 0], 5, 3), XY).health()
	eq(tri["free_edges"].size(), 3)
	ok(tri["free_edges"].all(func(e): return e["partner"] == -1 and is_inf(e["gap"])), "no partner: %s" % [tri["free_edges"]])

func test_health_of_a_thin_plate_lists_short_edges_then_slivers():
	var small: Array = CadaclysmSolid.cuboid(10, 10, 0.001).health(0.01)["small"]
	var rows := []
	for s in small:
		rows.append([s["kind"], s["index"]])
	eq(rows, [["short_edge", 8], ["short_edge", 9], ["short_edge", 10], ["short_edge", 11],
		["sliver_face", 2], ["sliver_face", 3], ["sliver_face", 4], ["sliver_face", 5]])
	for i in 4:
		rel(small[i]["size"], 0.001, 1e-9, "short edge size")
		rel(small[4 + i]["size"], 0.0009999, 1e-3, "sliver size")

func test_health_of_a_tiny_body_lists_edges_faces_and_the_body():
	var small: Array = CadaclysmSolid.cuboid(0.0005, 0.0005, 0.0005).health(0.01)["small"]
	var kinds := {}
	for s in small:
		kinds[s["kind"]] = kinds.get(s["kind"], 0) + 1
	eq(kinds, {"short_edge": 12, "tiny_face": 6, "tiny_body": 1})
	var faces := []
	for s in small:
		if s["kind"] == "tiny_face":
			faces.append(s["index"])
			rel(s["size"], 2.5e-7, 1e-9, "tiny face size")
	eq(faces, [0, 1, 2, 3, 4, 5])
	var body: Dictionary = small[small.size() - 1]
	eq([body["kind"], body["index"]], ["tiny_body", 0])
	rel(body["size"], 0.0005 * sqrt(3.0), 1e-9, "tiny body size")

func test_healed_cuboid_is_a_new_solid_with_nothing_done():
	var box := CadaclysmSolid.cuboid(10, 10, 10)
	var pair := box.heal()
	var healed: CadaclysmSolid = pair["body"]
	var r: Dictionary = pair["report"]
	ok(healed != box and healed.closed == false)
	eq([r["fixes"].size(), r["refused"].size(), r["guarded"]], [0, 0, false])
	eq([r["small_before"], r["small_after"], r["free_before"], r["free_after"]], [0, 0, 0, 0])
	eq([r["closed_before"], r["closed_after"], r["nonmanifold_before"], r["nonmanifold_after"]], [true, true, 0, 0])
	eq(r["tolerance"], box.health()["tolerance"])
	eq(r["moved"], 0.0)
	eq(healed.face_count, 6)
	near(healed.mass(0)["volume"], 1000, 1e-6, "volume")
	eq(box.heal(0.5)["report"]["tolerance"], 0.5)
	for e in 12:
		eq(healed.edge_tolerance(e), 0.0, "edge %d" % e)
	ok(is_nan(healed.edge_tolerance(0xFFFFFFF0)), "no such edge is NAN")
	refuses(func(): return healed.edge_tolerance(-1), "edge_tolerance: no edge -1")
	ok(is_nan(healed.edge_tolerance(0x100000000)))

func test_healed_with_every_kind_off_refuses_them_as_toggled():
	var plate := CadaclysmSolid.cuboid(10, 10, 0.001)
	var r: Dictionary = plate.heal(0.01, false, false, false)["report"]
	eq(r["fixes"].size(), 0)
	eq([r["small_before"], r["small_after"]], [8, 8])
	var rows := []
	for x in r["refused"]:
		rows.append([x["kind"], x["index"], x["why"], x["figure"]])
	eq(rows, [["short_edge", 8, "toggled", 0.0], ["short_edge", 9, "toggled", 0.0], ["short_edge", 10, "toggled", 0.0], ["short_edge", 11, "toggled", 0.0],
		["sliver_face", 2, "toggled", 0.0], ["sliver_face", 3, "toggled", 0.0], ["sliver_face", 4, "toggled", 0.0], ["sliver_face", 5, "toggled", 0.0]])
	# One kind off at a time: only that kind is toggled, so each switch reaches the library.
	var edges_off: Dictionary = plate.heal(0.01, false, true, true)["report"]
	ok(edges_off["refused"].any(func(x): return x["kind"] == "short_edge" and x["why"] == "toggled"), "edges off")
	ok(not edges_off["refused"].any(func(x): return x["kind"] == "sliver_face" and x["why"] == "toggled"), "edges off toggles faces")
	var faces_off: Dictionary = plate.heal(0.01, true, false, true)["report"]
	ok(faces_off["refused"].any(func(x): return x["kind"] == "sliver_face" and x["why"] == "toggled"), "faces off")
	var on: Dictionary = plate.heal(0.01)["report"]
	eq(on["small_before"], 8)
	ok(not on["refused"].any(func(x): return x["why"] == "toggled"), "nothing toggled with every kind on")
	if on["guarded"]:
		ok(on["refused"].all(func(x): return x["why"] == "body_guard"), "a guarded refusal is body_guard")

func test_healed_holes_switch_reaches_a_pinhole():
	var sheet := CadaclysmSolid.face(CadaclysmProfile.rect(10, 10).with_hole(CadaclysmProfile.circle(0.002)), XY)
	var small: Array = sheet.health(0.01)["small"]
	ok(small.any(func(s): return s["kind"] == "small_hole"), "a pinhole is a small hole: %s" % [small])
	var off: Dictionary = sheet.heal(0.01, true, true, false)["report"]
	ok(off["refused"].any(func(x): return x["kind"] == "small_hole" and x["why"] == "toggled"), "holes off: %s" % [off])
	var on: Dictionary = sheet.heal(0.01)["report"]
	ok(on["fixes"].any(func(x): return x["kind"] == "small_hole"), "holes on: %s" % [on])

func test_health_and_healing_refuse_a_closed_solid():
	var box := CadaclysmSolid.cuboid(1, 1, 1)
	box.close()
	eq(box.health(), {})
	refuses(func(): return box.health(), "closed")
	refuses(func(): return box.heal(), "closed")
	refuses(func(): return box.edge_tolerance(0), "closed")
	ok(is_nan(box.edge_tolerance(0)))

# ---- canonical recognition (recognition in the other wrappers, 2026-11-16) ----------
# Python's test_recognize_* in test_cadaclysm_blacksmith.py. The decoder is the Rust SDK's,
# out of GDScript's reach: its distinct-rows test is in the SDK's lib.rs.

func test_recognize_takes_a_nurbs_cylinder_back_to_planes_and_a_cylinder():
	var made := CadaclysmSolid.cylinder(2, 5)
	var nurbs := made.convert_to_nurbs("all")
	var pair := nurbs.recognize()
	var back: CadaclysmSolid = pair["body"]
	var r: Dictionary = pair["report"]
	ok(back != null and back != nurbs, "a new solid")
	eq(back.face_count, 3)
	var face_kinds := []
	var faces := []
	for f in r["faces"]:
		face_kinds.append(f["kind"])
		faces.append(f["face"])
	face_kinds.sort()
	faces.sort()
	eq(face_kinds, ["cylinder", "plane", "plane"])
	eq(faces, [0, 1, 2])
	eq(r["refused"].size(), 0, "nothing refused: %s" % [r])
	eq(r["edges_left"], 0, "no edge left: %s" % [r])
	ok(r["edges"].filter(func(e): return e["kind"] == "circle").size() >= 2, "two circles: %s" % [r["edges"]])
	ok(r["edges"].all(func(e): return e["kind"] == "line" or e["kind"] == "circle"), "lines and circles: %s" % [r["edges"]])
	ok(r["tolerance"] > 0.0 and r["worst_face"] <= r["tolerance"] and r["worst_edge"] <= r["tolerance"], str(r))
	rel(back.mass(0)["volume"], made.mass(0)["volume"], 1e-6, "volume")
	eq(nurbs.recognize(0.5)["report"]["tolerance"], 0.5)
	eq(nurbs.recognize(-1)["report"]["tolerance"], r["tolerance"])
	eq(nurbs.recognize(NAN)["report"]["tolerance"], r["tolerance"])

func test_recognize_of_an_analytic_body_takes_nothing():
	var r: Dictionary = CadaclysmSolid.cylinder(2, 5).recognize()["report"]
	eq([r["faces"].size(), r["refused"].size()], [0, 0], str(r))

func test_recognize_leaves_a_bulging_loft_s_free_form_sides():
	# Rectangles of one depth and varying width, lofted through four heights: the two sides
	# of constant depth are planes, the two that bulge are left (no_kind, the closest kind's
	# deviation given), and the four bulging corner curves are left too -- two faces left,
	# four edges, so a report reading one count for the other cannot pass. Python's figures.
	var sections := []
	for wz in [[4, 0], [2, 3], [5, 6], [3, 9]]:
		sections.append([CadaclysmProfile.rect(wz[0], 4), CadaclysmFrame.xy(Vector3(0, 0, wz[1]))])
	var r: Dictionary = CadaclysmSolid.loft_through(sections).recognize()["report"]
	var taken := []
	for f in r["faces"]:
		taken.append([f["face"], f["kind"]])
	eq(taken, [[0, "plane"], [2, "plane"]])
	var left := []
	for x in r["refused"]:
		left.append([x["face"], x["why"]])
		rel(x["closest"], 0.8219141521824609, 1e-6, "closest")
	eq(left, [[1, "no_kind"], [3, "no_kind"]])
	eq(r["edges_left"], 4)
	var edges := []
	for e in r["edges"]:
		edges.append([e["edge"], e["kind"]])
	eq(edges, [[0, "line"], [2, "line"], [4, "line"], [6, "line"], [7, "line"], [9, "line"], [10, "line"], [11, "line"]])

func test_recognize_refuses_a_closed_solid():
	var box := CadaclysmSolid.cuboid(1, 1, 1)
	box.close()
	eq(box.recognize(), {})
	refuses(func(): return box.recognize(), "closed")

func test_the_collider_finds_overlapping_parts_and_rebuilds_the_overlap():
	# Two cuboids overlapping by 2 along x, plus one far away -> one hit (0, 1), depth 2.
	var a := CadaclysmSolid.cuboid(4, 4, 4)
	var b := CadaclysmSolid.cuboid(4, 4, 4).translate(2, 0, 0)
	var c := CadaclysmSolid.cuboid(4, 4, 4).translate(100, 0, 0)
	ok(a.bounds_box().overlaps(b.bounds_box()), "the two overlapping cuboids' bounds boxes do not overlap")
	var collider := CadaclysmCollider.create([a, b, c])
	eq(collider.group_count, 3)
	var stats0 := collider.stats()
	eq(stats0.considered, 0, "no check yet")
	var hits: Array = collider.check([XY, XY, XY])
	eq(hits.size(), 1)
	var hit: CadaclysmCollisionHit = hits[0]
	eq(hit.a, 0)
	eq(hit.b, 1)
	ok(hit.overlap and hit.kind == "overlap" and hit.text == "", "the hit is not a clean overlap")
	near(hit.depth, 2.0, 1e-9)
	var overlap := hit.solid()
	ok(overlap != null and overlap.face_count > 0, "the hit's rebuilt solid has no faces")
	var stats1 := collider.stats()
	eq(stats1.considered, 3)
	ok(stats1.confirmed + stats1.closed_form + stats1.meshed >= 1, "no pair was answered")
	collider.close()
	ok(collider.closed, "close() did not close the collider")

func test_a_collision_hits_solid_survives_the_collider_closing():
	# solid() keeps the collisions handle (not the collider) alive: closing the
	# collider itself must not take the hit's own rebuild with it.
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2).translate(1, 0, 0)
	var collider := CadaclysmCollider.create([a, b])
	var hits: Array = collider.check([XY, XY])
	collider.close()
	eq(hits.size(), 1)
	var overlap: CadaclysmSolid = hits[0].solid()
	ok(overlap != null and overlap.face_count > 0)

func test_a_refused_check_is_null_never_an_empty_clear_array():
	# check() returns [] only when every pair is proved clear; a refusal is null with
	# the reason in last_error() -- the two must never read alike. (Called directly, not
	# through refuses(): a lambda captures `hits` by value, so it could not hand it back.)
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2).translate(1, 0, 0)
	var collider := CadaclysmCollider.create([a, b])
	var hits = collider.check([XY])
	ok(typeof(hits) == TYPE_NIL, "a check with one frame for two groups returned %s, not null" % [hits])
	ok(Cadaclysm.last_error().contains("1 frames for 2 groups"), Cadaclysm.last_error())
	hits = collider.check([XY, XY], -1, 2)
	ok(typeof(hits) == TYPE_NIL, "a negative share_k returned %s, not null" % [hits])
	ok(Cadaclysm.last_error().contains("share (-1, 2)"), Cadaclysm.last_error())
	hits = collider.check([XY, XY], 2, 2)
	ok(typeof(hits) == TYPE_NIL, "share_k == share_n returned %s, not null" % [hits])
	ok(Cadaclysm.last_error().contains("share (2, 2)"), Cadaclysm.last_error())
	hits = collider.check([XY, [0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 0, 1]])
	ok(typeof(hits) == TYPE_NIL, "a scaled frame returned %s, not null" % [hits])
	ok(Cadaclysm.last_error() != "", "a scaled frame left no error")
	hits = collider.check([XY, XY])
	ok(hits is Array and hits.size() == 1, "the same collider no longer checks a good pose: %s" % [hits])
	collider.close()
	hits = collider.check([XY, XY])
	ok(typeof(hits) == TYPE_NIL, "a closed collider's check returned %s, not null" % [hits])
	ok(Cadaclysm.last_error().contains("closed"), Cadaclysm.last_error())

func test_the_collider_refuses_odd_allowed_and_negative_indices():
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2).translate(1, 0, 0)
	var message := refuses(func(): return CadaclysmCollider.create([a, b], 0.05, PackedInt32Array(), PackedInt32Array([0, 1, 1])))
	ok(message.contains("allowed is 3 numbers"), message)
	message = refuses(func(): return CadaclysmCollider.create([a, b], 0.05, PackedInt32Array([0, -1])))
	ok(message.contains("negative"), message)
	message = refuses(func(): return CadaclysmCollider.create([a, b], 0.05, PackedInt32Array(), PackedInt32Array([0, -1])))
	ok(message.contains("negative"), message)

func test_a_float_transform3d_pose_is_squared_up_not_refused():
	# A Transform3D's basis is float32: a turned one is off square by ~1e-8, past the
	# kernel's 1e-9 -- the wrapper squares it up, so the pose is checked, not refused.
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2)
	var collider := CadaclysmCollider.create([a, b])
	var turned := Transform3D(Basis(Vector3(0.3, 0.4, 0.866).normalized(), deg_to_rad(37.0)), Vector3(1, 0, 0))
	var hits = collider.check([Transform3D.IDENTITY, turned])
	ok(hits is Array, "a turned Transform3D pose was refused: " + Cadaclysm.last_error())
	if hits is Array:
		eq(hits.size(), 1)

func test_the_collider_refuses_a_part_that_is_not_a_closed_solid():
	var sheet := CadaclysmSolid.cuboid(2, 2, 2).face_sheet(0)
	var message := refuses(func(): return CadaclysmCollider.create([sheet]))
	ok(message.contains("collider_new: part 0 is not a closed solid"), message)

func test_the_collider_refuses_a_short_groups_list():
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2).translate(1, 0, 0)
	var groups := PackedInt32Array([0])
	var message := refuses(func(): return CadaclysmCollider.create([a, b], 0.05, groups))
	ok(message.contains("groups must have one entry per solid (2 solids, 1 groups)"), message)

# ---- clash (clash plan 3) ------------------------------------------------------------

# The frame at (x, y, z) with the world's axes: origin, x, y, z.
func at(x: float, y := 0.0, z := 0.0) -> Array:
	return [x, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1]

func clash_pairs(rows: Array) -> Array:
	return rows.map(func(r): return [r.a, r.b, r.kind])

func test_clash_balls_within_the_clearance_are_too_close():
	var a := CadaclysmSolid.sphere(1)
	var b := CadaclysmSolid.sphere(1)
	var collider := CadaclysmCollider.create([a, b], 1e-3)
	var rows = collider.clash([at(0), at(2.5)], 1.0)
	ok(rows is Array, "refused: " + Cadaclysm.last_error())
	eq(clash_pairs(rows), [[0, 1, "too_close"]])
	var r: CadaclysmClash = rows[0]
	near(r.distance, 0.5, 1e-3, "distance")
	eq([r.kind_a, r.kind_b], ["face", "face"])
	ok(r.index_a >= 0 and r.index_b >= 0, str(r))
	eq([r.edge_a, r.edge_b], [-1, -1])
	near(r.on_a.x, 1.0, 2e-3, "on_a.x")
	near(r.on_b.x, 1.5, 2e-3, "on_b.x")
	near(r.raw_on_a[0], 1.0, 2e-3, "raw_on_a[0]")
	near(r.raw_on_b[0], 1.5, 2e-3, "raw_on_b[0]")
	eq(r.raw_on_a.size(), 3)
	eq(r.text, "")
	eq(r.depth, 0.0)
	eq(typeof(r.refined), TYPE_BOOL)
	ok(str(r).begins_with("Clash(a=0, b=1, kind=too_close"), str(r))
	var none = collider.clash([at(0), at(2.5)], 0.25)
	ok(none is Array and none.is_empty(), "clearance 0.25: %s" % [none])

func test_clash_boxes_face_to_face_touch_and_intersect_on_the_shared_face():
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2)
	var collider := CadaclysmCollider.create([a, b], 1e-3)
	var rows = collider.clash([at(0), at(2)])
	collider.close()
	eq(clash_pairs(rows), [[0, 1, "touching"]])
	var r: CadaclysmClash = rows[0]
	ok(r.distance <= 1e-3, str(r.distance))
	var message := refuses(func(): return r.solid())
	ok(message.begins_with("clashes_solid: pair (0, 1) is not penetrating"), message)
	var x := r.intersect()
	ok(x != null, "intersect refused: " + Cadaclysm.last_error())
	eq(x.overlaps.size(), 1)
	var ring: PackedFloat64Array = x.overlaps[0].raw_loops[0]
	ok(ring.size() >= 9, "a ring is at least a triangle")
	var area := 0.0
	for k in range(0, ring.size(), 3):
		var m := (k + 3) % ring.size()
		ok(absf(ring[k] - 1.0) <= 1e-3, "off the shared face: %s" % ring[k])
		area += ring[k + 1] * ring[m + 2] - ring[m + 1] * ring[k + 2]
	near(absf(area) / 2.0, 4.0, 1e-6, "shared face area")

func test_clash_boxes_interpenetrating_report_depth_and_rebuild_the_overlap():
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2)
	var collider := CadaclysmCollider.create([a, b], 1e-3)
	var rows = collider.clash([at(0), at(1.75)])
	collider.close()
	collider = null
	eq(clash_pairs(rows), [[0, 1, "penetrating"]])
	# One row kept, the list and the collider gone: the row keeps the answer alive.
	var r: CadaclysmClash = rows[0]
	rows = null
	ok(absf(r.depth - 0.25) < 1e-9, str(r.depth))
	eq(r.distance, 0.0)
	eq([r.kind_a, r.index_a, r.edge_a], ["none", -1, -1])
	eq([r.kind_b, r.index_b, r.edge_b], ["none", -1, -1])
	var shared := r.solid()
	ok(shared != null, "solid refused: " + Cadaclysm.last_error())
	if shared != null:
		near(shared.mass(1e-6)["volume"], 1.0, 1e-6, "shared volume")
	ok(r.intersect() != null, "intersect refused: " + Cadaclysm.last_error())

func test_clash_one_shot_indexes_the_second_set_and_takes_allowed_pairs():
	var a0 := CadaclysmSolid.sphere(1)
	var a1 := CadaclysmSolid.sphere(1).translate(2.05, 0, 0)
	var b0 := CadaclysmSolid.sphere(1).translate(0, 2.5, 0)
	var b1 := CadaclysmSolid.sphere(1).translate(10, 0, 0)
	var two = CadaclysmBlacksmith.clash([a0, a1], [b0, b1], 1.0, 1e-3)
	eq(clash_pairs(two), [[0, 0, "too_close"]])
	near(two[0].distance, 0.5, 1e-3, "distance")
	var one = CadaclysmBlacksmith.clash([a0, a1], null, 1.0, 1e-3)
	eq(clash_pairs(one).map(func(p): return [p[0], p[1]]), [[0, 1]])
	var spared = CadaclysmBlacksmith.clash([a0, a1], null, 1.0, 1e-3, PackedInt32Array([0, 1]))
	ok(spared is Array and spared.is_empty(), "allowed (0, 1): %s" % [spared])

func test_clash_refusals_carry_the_calls_prefix():
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2)
	var collider := CadaclysmCollider.create([a, b])
	var pose := [at(0), at(1.75)]
	# A refusal is null, never an empty clear array.
	var rows = collider.clash(pose, -1.0)
	ok(typeof(rows) == TYPE_NIL, "clearance -1 returned %s, not null" % [rows])
	var message := Cadaclysm.last_error()
	ok(message.begins_with("collider_clash: clearance -1"), message)
	message = refuses(func(): return collider.clash([at(0)]))
	ok(message.begins_with("collider_clash: 1 frames for 2 groups"), message)
	message = refuses(func(): return collider.clash(pose, 0.0, 2, 2))
	ok(message.begins_with("collider_clash: share (2, 2)"), message)
	message = refuses(func(): return collider.clash(pose, 0.0, -1, 2))
	ok(message.begins_with("collider_clash: share (-1, 2)"), message)
	eq(clash_pairs(collider.clash(pose)), [[0, 1, "penetrating"]])
	message = refuses(func(): return CadaclysmBlacksmith.clash([a, b], null, -1.0))
	ok(message.begins_with("clash: clearance -1"), message)
	message = refuses(func(): return CadaclysmBlacksmith.clash([a, b], null, 0.0, 0.05, PackedInt32Array([5, 0])))
	ok(message.begins_with("clash: allowed pair (5, 0) names a part out of range"), message)
	rows = CadaclysmBlacksmith.clash([a, b], [])
	ok(typeof(rows) == TYPE_NIL, "an empty others returned %s, not null" % [rows])
	message = Cadaclysm.last_error()
	ok(message.begins_with("clash: an empty set"), message)
	message = refuses(func(): return CadaclysmBlacksmith.clash([a, b], null, 0.0, 0.05, PackedInt32Array([0, 1, 1])))
	ok(message.begins_with("clash: allowed is 3 numbers, not pairs"), message)
	message = refuses(func(): return CadaclysmBlacksmith.clash([a, b], null, 0.0, 0.05, PackedInt32Array([0, -1])))
	ok(message.begins_with("clash: allowed pair (0, -1) is not two indices"), message)
	message = refuses(func(): return CadaclysmBlacksmith.clash([a, b], 5))
	ok(message.begins_with("clash: others is null or an array"), message)
	collider.close()
	message = refuses(func(): return collider.clash(pose))
	ok(message.contains("closed"), message)

func test_clash_names_the_edges_of_two_boxes_edge_to_edge():
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2)
	var collider := CadaclysmCollider.create([a, b], 1e-3)
	var c := sqrt(0.5)
	var s := 0.1 * c
	var turned := [2 + s, 2 + s, 0, c, -c, 0, 0.5, 0.5, c, -0.5, -0.5, c]
	var rows = collider.clash([at(0), turned], 0.5)
	eq(clash_pairs(rows), [[0, 1, "too_close"]])
	var r: CadaclysmClash = rows[0]
	near(r.distance, 0.1, 1e-3, "distance")
	ok(all_near(r.raw_on_a, [1.0, 1.0, 0.0], 2e-3), "on_a: %s" % [r.raw_on_a])
	eq([r.kind_a, r.kind_b], ["edge", "edge"])
	ok(r.edge_a >= 0 and r.edge_a < a.edge_rows.size(), "edge_a %d" % r.edge_a)
	if r.edge_a >= 0 and r.edge_a < a.edge_rows.size():
		var seg: PackedFloat64Array = a.edge_rows[r.edge_a].raw_segments
		ok(seg.size() >= 6)
		for k in range(0, seg.size(), 3):
			ok(absf(seg[k] - 1.0) <= 2e-3 and absf(seg[k + 1] - 1.0) <= 2e-3, "a's edge leaves x = 1, y = 1: %s" % [[seg[k], seg[k + 1]]])
	ok(r.edge_b >= 0 and r.edge_b < b.edge_rows.size(), "edge_b %d of %d" % [r.edge_b, b.edge_rows.size()])

func test_clash_keeps_each_sides_feature_apart():
	# CadaclysmSolid.closest's pose: the cuboid's edge against the ball's face, the sides told apart.
	var cuboid := CadaclysmSolid.cuboid(2, 3, 4)
	var ball := CadaclysmSolid.sphere(1).translate(3, 0, 4)
	var rows = CadaclysmBlacksmith.clash([cuboid], [ball], 2.0, 1e-3)
	eq(clash_pairs(rows), [[0, 0, "too_close"]])
	var r: CadaclysmClash = rows[0]
	near(r.distance, 2.0 * sqrt(2.0) - 1.0, 2e-3, "distance")
	eq([r.kind_a, r.kind_b], ["edge", "face"])
	ok(r.edge_a >= 0 and r.edge_b == -1, str([r.edge_a, r.edge_b]))
	var closest := cuboid.closest(ball, 1e-3)
	eq([r.index_a, r.edge_a, r.index_b], [closest.index_a, closest.edge_a, closest.index_b])

# ---- swept clash (swept clash plan 2b) ----------------------------------------------------
# The closed forms of crates/cadaclysm-blacksmith-capi/tests/swept_abi.rs: a 2-cube moving
# along x from -5 to 5 through a 2-cube at the origin meets it at t = 0.3 and leaves at 0.7,
# at a relative speed of 10 a segment.

const SWEPT_TOL := 1e-3
const SWEPT_RES := 1e-3

func through() -> Array:
	return [[at(-5), at(0)], [at(5), at(0)]]

func swept_collider() -> CadaclysmCollider:
	return CadaclysmCollider.create([CadaclysmSolid.cuboid(2, 2, 2), CadaclysmSolid.cuboid(2, 2, 2)], SWEPT_TOL)

func swept_pairs(rows: Array) -> Array:
	return rows.map(func(r): return [r.a, r.b])

# Each row as [a, b, first_time, intervals as plain arrays].
func swept_rows(rows: Array, b_offset := 0) -> Array:
	return rows.map(func(r): return [r.a, r.b - b_offset, r.first_time, r.intervals.map(func(s): return Array(s))])

func test_swept_clash_a_cube_through_a_cube():
	var collider := swept_collider()
	var rows = collider.swept_clash(through())
	collider.close()
	collider = null
	ok(rows is Array, "refused: " + Cadaclysm.last_error())
	eq(rows.size(), 1)
	var r: CadaclysmSweptClash = rows[0]
	rows = null
	eq([r.a, r.b], [0, 1])
	ok(absf(r.first_time - 0.3) <= SWEPT_TOL / 10 + 1e-9, "first_time %s" % r.first_time)
	eq(r.intervals.size(), 1)
	var span: PackedFloat64Array = r.intervals[0]
	eq(span.size(), 2)
	eq(span[0], r.first_time, "an interval starts at first_time")
	ok(absf(span[1] - 0.7) <= SWEPT_RES + SWEPT_TOL / 10, "end %s" % span[1])
	ok(str(r).begins_with("SweptClash(a=0, b=1, first_time="), str(r))
	var first: CadaclysmClash = r.first
	eq([first.a, first.b, first.kind], [0, 1, "touching"])
	# The first row keeps its own answer: the collider and the swept row are gone, the
	# contact still rebuilds.
	r = null
	refused(func(): return first.solid(), "clashes_solid: pair (0, 1) is not penetrating")
	var x := first.intersect()
	ok(x != null, "intersect refused: " + Cadaclysm.last_error())
	if x != null:
		eq(x.overlaps.size(), 1)
		for ring in x.overlaps[0].raw_loops:
			for k in range(0, ring.size(), 3):
				ok(absf(ring[k] + 1.0) <= 2 * SWEPT_TOL, "off the shared face: %s" % ring[k])

func test_swept_clash_there_and_back_is_two_intervals():
	var collider := swept_collider()
	var rows = collider.swept_clash(through() + [[at(-5), at(0)]])
	ok(rows is Array, "refused: " + Cadaclysm.last_error())
	eq(rows.size(), 1)
	var r: CadaclysmSweptClash = rows[0]
	eq(r.intervals.size(), 2)
	var want := [[0.3, 0.7], [1.3, 1.7]]
	for i in mini(r.intervals.size(), 2):
		var span: PackedFloat64Array = r.intervals[i]
		ok(absf(span[0] - want[i][0]) <= SWEPT_TOL / 10 + 1e-9, "interval %d %s" % [i, span])
		ok(absf(span[1] - want[i][1]) <= SWEPT_RES + SWEPT_TOL / 10, "interval %d %s" % [i, span])

func test_swept_clash_a_miss_is_seen_only_within_the_clearance():
	var collider := swept_collider()
	var passing := [[at(-5, 2.5), at(0)], [at(5, 2.5), at(0)]]
	var none = collider.swept_clash(passing, 0.4)
	ok(none is Array and none.is_empty(), "clearance 0.4: %s %s" % [none, Cadaclysm.last_error()])
	var rows = collider.swept_clash(passing, 0.6)
	ok(rows is Array, "refused: " + Cadaclysm.last_error())
	eq(rows.size(), 1)
	var r: CadaclysmSweptClash = rows[0]
	eq(r.first.kind, "too_close")
	ok(r.first.distance >= 0.5 - SWEPT_TOL and r.first.distance <= 0.6, "distance %s" % r.first.distance)
	eq(r.intervals.size(), 1)

func test_swept_clash_a_pair_starting_inside_rebuilds_the_overlap_at_its_first_time():
	# The cubes share a 0.25 slab at t = 0, then a moves clear.
	var collider := swept_collider()
	var rows = collider.swept_clash([[at(1.75), at(0)], [at(5), at(0)]])
	collider.close()
	ok(rows is Array, "refused: " + Cadaclysm.last_error())
	eq(rows.size(), 1)
	var r: CadaclysmSweptClash = rows[0]
	eq(r.first_time, 0.0)
	eq(r.first.kind, "penetrating")
	var shared: CadaclysmSolid = r.first.solid()
	ok(shared != null, "solid refused: " + Cadaclysm.last_error())
	if shared != null:
		near(shared.mass(1e-6)["volume"], 1.0, 1e-6, "shared volume")

func test_swept_clash_one_shot_indexes_the_second_set_and_agrees_with_the_collider():
	# Set a still at the origin and at y = 20; set b carried along x through them.
	var a0 := CadaclysmSolid.cuboid(2, 2, 2)
	var a1 := CadaclysmSolid.cuboid(2, 2, 2).translate(0, 20, 0)
	var b0 := CadaclysmSolid.cuboid(2, 2, 2)
	var b1 := CadaclysmSolid.cuboid(2, 2, 2)
	var still := [[at(0), at(0)], [at(0), at(0)]]
	var moving := [[at(-5), at(-5, 20)], [at(5), at(5, 20)]]
	var two = CadaclysmBlacksmith.swept_clash([a0, a1], still, [b0, b1], moving, 0.0, SWEPT_TOL)
	ok(two is Array, "refused: " + Cadaclysm.last_error())
	eq(swept_pairs(two), [[0, 0], [1, 1]])
	eq(two.map(func(r): return [r.first.a, r.first.b]), [[0, 0], [1, 1]])
	var collider := CadaclysmCollider.create([a0, a1, b0, b1], SWEPT_TOL)
	var via = collider.swept_clash([still[0] + moving[0], still[1] + moving[1]])
	ok(via is Array, "refused: " + Cadaclysm.last_error())
	eq(swept_rows(via, 2), swept_rows(two))
	var one = CadaclysmBlacksmith.swept_clash([a0, b0], [[at(0), at(-5)], [at(0), at(5)]], null, null, 0.0, SWEPT_TOL)
	ok(one is Array, "refused: " + Cadaclysm.last_error())
	eq(swept_pairs(one), [[0, 1]])
	var spared = CadaclysmBlacksmith.swept_clash([a0, b0], [[at(0), at(-5)], [at(0), at(5)]], null, null, 0.0, SWEPT_TOL, SWEPT_RES, 100000, PackedInt32Array([0, 1]))
	ok(spared is Array and spared.is_empty(), "allowed (0, 1): %s" % [spared])

func test_swept_clash_refusals_carry_the_calls_prefix():
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := CadaclysmSolid.cuboid(2, 2, 2)
	var collider := CadaclysmCollider.create([a, b], SWEPT_TOL)
	# A refusal is null, never an empty clear array.
	var rows = collider.swept_clash(through().slice(0, 1))
	ok(typeof(rows) == TYPE_NIL, "one pose returned %s, not null" % [rows])
	var message := Cadaclysm.last_error()
	ok(message.begins_with("collider_swept_clash: 1 poses, at least 2 are needed"), message)
	refused(func(): return collider.swept_clash([[at(0)], [at(0)]]), "collider_swept_clash: 1 frames for 2 groups")
	refused(func(): return collider.swept_clash([[at(0), at(0)], [at(0)]]), "collider_swept_clash: 1 frames for 2 groups")
	refused(func(): return collider.swept_clash(through(), 0.0, 0.0), "collider_swept_clash: resolution 0")
	refused(func(): return collider.swept_clash(through(), 0.0, SWEPT_RES, 0), "collider_swept_clash: max_steps must be at least 1")
	refused(func(): return collider.swept_clash(through(), 0.0, SWEPT_RES, -1), "collider_swept_clash: max_steps -1")
	refused(func(): return collider.swept_clash(through(), -1.0), "collider_swept_clash: clearance -1")
	refused(func(): return collider.swept_clash(through(), 0.0, SWEPT_RES, 100000, 2, 2), "collider_swept_clash: share (2, 2)")
	refused(func(): return collider.swept_clash(through(), 0.0, SWEPT_RES, 100000, -1, 2), "collider_swept_clash: share (-1, 2)")
	refused(func(): return collider.swept_clash([5, 6]), "collider_swept_clash: pose 0 is an array of frames")
	refused(func(): return collider.swept_clash([[at(0), at(0)], [at(0), 7]]), "collider_swept_clash: frame 1 of pose 1")
	eq(swept_pairs(collider.swept_clash(through())), [[0, 1]])
	collider.close()
	message = refuses(func(): return collider.swept_clash(through()))
	ok(message.contains("closed"), message)
	var still := [[at(0)], [at(0)]]
	refused(func(): return CadaclysmBlacksmith.swept_clash([a], still, [b], null), "swept_clash: others and other_poses go together")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a], still, null, still), "swept_clash: others and other_poses go together")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a], still, [b], still.slice(0, 1)), "swept_clash: 2 poses for set a, 1 for set b")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a], [[at(0), at(0)], [at(0)]], null, null), "swept_clash: pose 0 of set a has 2 frames for 1 parts")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a], still, [b], [[at(0)], [at(0), at(0)]]), "swept_clash: pose 1 of set b has 2 frames for 1 parts")
	rows = CadaclysmBlacksmith.swept_clash([a], still, [], [[], []])
	ok(typeof(rows) == TYPE_NIL, "an empty others returned %s, not null" % [rows])
	message = Cadaclysm.last_error()
	ok(message.begins_with("swept_clash: an empty set"), message)
	refused(func(): return CadaclysmBlacksmith.swept_clash([a, b], through(), null, null, 0.0, 0.05, SWEPT_RES, 100000, PackedInt32Array([5, 0])), "swept_clash: allowed pair (5, 0) names a part out of range")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a, b], through(), null, null, 0.0, 0.05, SWEPT_RES, 100000, PackedInt32Array([0, 1, 1])), "swept_clash: allowed is 3 numbers, not pairs")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a, b], through(), null, null, 0.0, 0.05, SWEPT_RES, 100000, PackedInt32Array([0, -1])), "swept_clash: allowed pair (0, -1) is not two indices")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a, b], through(), null, null, 0.0, 0.05, SWEPT_RES, 0), "swept_clash: max_steps must be at least 1")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a, b], through().slice(0, 1), null, null), "swept_clash: 1 poses, at least 2 are needed")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a, b], through(), 5, still), "swept_clash: others is null or an array")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a], still, [b], 5), "swept_clash: other_poses is null or an array")
	refused(func(): return CadaclysmBlacksmith.swept_clash([a, 5], through(), null, null), "swept_clash: parts")

func rot_z(degrees: float, origin: Array) -> Array:
	var r := deg_to_rad(degrees)
	return [origin[0], origin[1], origin[2], cos(r), sin(r), 0, -sin(r), cos(r), 0, 0, 0, 1]

func test_boxes_apart_on_the_45_degree_case():
	# Two unit boxes, the second turned 45 degrees about z: corner to face apart along x
	# by more than sqrt(2) + 1 -> apart; closer -> not apart, even though their world
	# AABBs already overlap there. Frames as raw twelve-number arrays, as every other
	# frame-taking call here accepts.
	var unit := CadaclysmBox.create(Vector3(-1, -1, -1), Vector3(1, 1, 1))
	var identity := XY
	ok(CadaclysmBox.boxes_apart(unit, identity, unit, rot_z(45.0, [2.5, 0, 0])))
	ok(not CadaclysmBox.boxes_apart(unit, identity, unit, rot_z(45.0, [2.3, 0, 0])))
	ok(unit.moved(identity).overlaps(unit.moved(rot_z(45.0, [2.3, 0, 0]))))
	var touching := [2, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
	ok(not CadaclysmBox.boxes_apart(unit, identity, unit, touching))

func test_split_sheet_cuts_a_sheet_along_a_solids_boundary():
	var sheet := CadaclysmSolid.extrude_open(CadaclysmProfile.rect(40, 40), XY, 20)
	eq(sheet.face_count, 4)
	var tool := CadaclysmSolid.cuboid(10, 10, 10).translate(20, 0, 10)
	ok(sheet.split_sheet(tool).face_count > sheet.face_count, "the straddled wall comes out in more than one piece")
	var message := refuses(func(): return sheet.split_sheet(tool, -1))
	ok(message.begins_with("split_sheet: "), message)

func test_extrude_between_takes_slants_or_numbers():
	var rect := CadaclysmProfile.rect(80, 40)
	var between := CadaclysmSolid.extrude_between(rect, XY, 0, {"at": 6})
	var plain := CadaclysmSolid.extrude(rect, XY, 6)
	eq(between.face_count, plain.face_count)
	eq(between.raw_bounds(), plain.raw_bounds())
	var flat := CadaclysmBlacksmith.slant_of_plane(XY, [0, 0, 6], [0, 0, 1])
	near(flat["at"], 6, 1e-9)
	near(flat["grad"][0], 0, 1e-9)
	near(flat["grad"][1], 0, 1e-9)
	var message := refuses(func(): return CadaclysmBlacksmith.slant_of_plane(XY, [0, 0, 6], [1, 0, 0]))
	eq(message, "slant_of_plane: the plane holds the sweep direction")
	eq(CadaclysmBlacksmith.slant_of_plane(XY, [0, 0, 6], [1, 0, 0]), {})
	refuses(func(): return CadaclysmBlacksmith.slant_of_plane(XY, [0, 0], [0, 0, 1]), "point: expected 3 numbers")
	var shifted := rect.translate(40, 0)
	var sloped := CadaclysmSolid.extrude_between(shifted, XY, 0.0, {"at": 6, "grad": [0.25, 0]})
	near(sloped.raw_bounds()[2], 0, 1e-6)
	near(sloped.raw_bounds()[5], 26, 1e-6)
	eq(sloped.is_watertight(), true)
	message = refuses(func(): return CadaclysmSolid.extrude_between(rect, XY, 0, {"at": 6, "grad": Vector2(0.25, 0)}))
	ok(message.begins_with("extrude_between: "), message)
	refuses(func(): return CadaclysmSolid.extrude_between(rect, XY, 0, "six"), "extrude_between: top: expected a number or {at, grad}")
	var walls := CadaclysmSolid.extrude_open_between(shifted, XY, 0, {"at": 6, "grad": [0.25, 0]})
	eq(walls.face_count, CadaclysmSolid.extrude_open(shifted, XY, 6).face_count)
	eq(walls.is_watertight(), false)
	# What slant_of_plane returns is what extrude_between takes.
	var mitre := CadaclysmBlacksmith.slant_of_plane(XY, [0, 0, 6], [-0.25, 0, 1])
	near(mitre["grad"][0], 0.25, 1e-9)
	near(CadaclysmSolid.extrude_between(shifted, XY, 0, mitre).raw_bounds()[5], 26, 1e-6)

func test_faces_are_made_taken_dropped_and_trimmed_profiles_rounded_and_followed():
	var square := CadaclysmProfile.rect(20, 20)
	var sheet := CadaclysmSolid.face(square, XY)
	eq(sheet.face_count, 1)
	var peg := CadaclysmSolid.extrude(CadaclysmProfile.circle(4), [0, 0, -6, 1, 0, 0, 0, 1, 0, 0, 0, 1], 12)
	var holed := sheet.trim(peg)
	var disc := sheet.trim(peg, "inside")
	eq(holed.face_count + disc.face_count, sheet.face_count * 2)
	ok(holed.raw_bounds()[3] > 9.9 and disc.raw_bounds()[3] < 4.1, "outside keeps the square, inside the disc")
	refuses(func(): return sheet.trim(peg.translate(100, 0, 0), "inside"), "trim: nothing of the sheet lies inside the tool")
	refuses(func(): return sheet.trim(peg, "both"), "keep must be 'outside' or 'inside', not 'both'")
	var plate := CadaclysmSolid.extrude(square, XY, 6)
	var top := plate.faces().max(UP).one()
	eq(plate.face_sheet(top).face_count, 1)
	eq(plate.drop_faces([0, 1]).face_count, plate.face_count - 2)
	refuses(func(): return plate.face_sheet(6), "face_sheet: no face 6 -- the solid has 6 (0 to 5)")
	refuses(func(): return plate.face_sheet(-1), "face_sheet: no face -1")
	eq(CadaclysmSolid.extrude(square.round(2), XY, 1).face_count, 10)
	eq(CadaclysmSolid.extrude(square.round(2, [1]), XY, 1).face_count, 7)
	refuses(func(): return square.round(30), "round: the radius 30 does not fit corner 0")
	var wave := CadaclysmProfile.path([0, 0]).bezier_to([20, 0], [20, 20], [40, 10]).end_open()
	var along := CadaclysmSweepPath.along(wave, XY, 0.01)
	var tube := CadaclysmSolid.sweep(CadaclysmProfile.circle(1), [0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0], along)
	var hi_x: float = tube.raw_bounds()[3]
	ok(tube.face_count > 2 and hi_x > 40 and hi_x < 41, "a tube to the end of the curve")
	along.close()
	refuses(func(): return CadaclysmSweepPath.along(wave, XY, -1), "along: the tolerance must be positive and finite")

func test_a_profile_turns_about_an_axis_beside_it_and_loose_loops_make_a_plate():
	var plate := CadaclysmProfile.polygon([[-8, 0], [-5, 0], [-5, 10], [-8, 10]])
	var quarter := CadaclysmSolid.revolve_in_plane(plate, XY, [0, 0], [0, 1], PI / 2)
	var b := quarter.raw_bounds()
	near(b[0], -8, 1e-6)
	near(b[3], 0, 1e-6)
	near(b[2], 0, 1e-6)
	near(b[5], 8, 1e-6)
	var message := refuses(func(): return CadaclysmSolid.revolve_in_plane(plate, XY, [-6, 0], [-6, 1], 1))
	eq(message, "revolve_in_plane: the profile crosses the axis")
	eq(CadaclysmSolid.revolve_open_in_plane(CadaclysmProfile.path([5, 0]).line_to(5, 10).end_open(), XY, [0, 0], [0, 1], PI).face_count, 1)
	eq(CadaclysmSolid.extrude(CadaclysmProfile.from_loops([CadaclysmProfile.circle(4), CadaclysmProfile.rect(30, 30)]), XY, 2).face_count, 8)
	message = refuses(func(): return CadaclysmProfile.from_loops([CadaclysmProfile.rect(30, 30), CadaclysmProfile.circle(4).translate(100, 0)]))
	eq(message, "from_loops: loop 1 lies outside loop 0")
	refuses(func(): return CadaclysmProfile.from_loops([CadaclysmProfile.rect(30, 30), 4]), "from_loops: expected CadaclysmProfiles")

func test_a_regular_polygon_and_a_spline_open_and_closed():
	eq(CadaclysmSolid.extrude(CadaclysmProfile.regular_polygon([0, 0], 10, 6), XY, 2).face_count, 8)
	var square := [[0, 0], [10, 0], [10, 10], [0, 10]]
	var loop := CadaclysmSolid.extrude(CadaclysmProfile.spline(square, 3, PackedFloat64Array(), true), XY, 2)
	eq(loop.face_count, 3)
	ok(loop.is_watertight())
	eq(CadaclysmSolid.extrude_open(CadaclysmProfile.spline(square, 3, PackedFloat64Array([1, 2, 2, 1])), XY, 2).face_count, 1)
	var message := refuses(func(): return CadaclysmProfile.regular_polygon([0, 0], 10, 2))
	eq(message, "profile_regular_polygon: a polygon has at least 3 sides, not 2")
	# A five-pointed star: ten walls and two caps.
	var star := CadaclysmSolid.extrude(CadaclysmProfile.star([0, 0], 10, 4, 5), XY, 2)
	eq(star.face_count, 12)
	ok(star.is_watertight())
	message = refuses(func(): return CadaclysmProfile.star([0, 0], 10, 10, 5))
	eq(message, "profile_star: the inner radius must be under the outer")
	# A count a u32 cannot hold is refused before the call, not read as 0.
	for n in [-1, 4294967302]:
		message = refuses(func(): return CadaclysmProfile.regular_polygon([0, 0], 10, n))
		eq(message, "profile_regular_polygon: sides is out of range: %d" % n)
		message = refuses(func(): return CadaclysmProfile.star([0, 0], 10, 4, n))
		eq(message, "profile_star: points is out of range: %d" % n)

func test_text_is_set_as_profiles_with_curved_walls():
	# An `i` is two shapes and an `o` one; the `o` extrudes to a watertight ring
	# whose walls meet the caps on splines: the font's curves are kept.
	var word := CadaclysmProfile.text("io", 10)
	eq(word.size(), 3)
	var ring := CadaclysmSolid.extrude(word[2], XY, 2)
	ok(ring.is_watertight())
	var spline := false
	for edge in ring.edge_rows:
		if edge.kind == "nurbs":
			spline = true
	ok(spline)
	eq(CadaclysmProfile.text("g", 10, "No Such Family Anywhere").size(), 1)
	eq(CadaclysmProfile.text("", 10).size(), 0)
	var message := refuses(func(): return CadaclysmProfile.text("x", 0))
	eq(message, "profile_text: the size must be positive and finite")

func test_meshes_and_edges_are_copied_out_for_godot():
	var ball := CadaclysmSolid.sphere(5)
	var fine := ball.mesh(0.05)
	var p: Vector3 = fine.positions[0]
	near(p.length(), 5, 0.06, "a vertex on the sphere")
	near(fine.normals[0].length_squared(), 1, 1e-4, "a unit normal")
	var top_index := 0
	for i in fine.indices:
		top_index = maxi(top_index, i)
	ok(top_index < fine.vertex_count, "indices count from zero into the vertices")
	var coarse := ball.mesh(0.5)
	ok(coarse.vertex_count < fine.vertex_count, "coarser is fewer vertices")
	eq(fine.positions[0], p, "a copy outlives a re-mesh")
	var drawn := ball.array_mesh()
	eq(drawn.get_surface_count(), 1)
	eq(drawn.surface_get_primitive_type(0), Mesh.PRIMITIVE_TRIANGLES)
	eq(drawn.surface_get_array_index_len(0), fine.index_count)
	var material := drawn.surface_get_material(0) as StandardMaterial3D
	ok(material != null)
	eq(material.cull_mode, BaseMaterial3D.CULL_BACK, "a closed solid draws one side")
	# Godot winds the other way: each triangle's last two corners trade places.
	var godot_indices: PackedInt32Array = drawn.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	eq([godot_indices[0], godot_indices[1], godot_indices[2]], [fine.indices[0], fine.indices[2], fine.indices[1]])
	var sheet := CadaclysmSolid.extrude_open(CadaclysmProfile.rect(4, 4), XY, 2).array_mesh()
	eq((sheet.surface_get_material(0) as StandardMaterial3D).cull_mode, BaseMaterial3D.CULL_DISABLED, "a sheet draws both sides")
	var box := CadaclysmSolid.cuboid(10, 10, 10)
	var edges := box.edge_polylines(0.05)
	eq(edges.polyline_count, 12)
	for run in edges.runs():
		ok(run.size() >= 2)
		near(absf(run[0].x), 5, 1e-6, "an edge of the box runs along its surface")
	var lines := box.edge_mesh()
	eq(lines.surface_get_primitive_type(0), Mesh.PRIMITIVE_LINES)
	ok(lines.surface_get_material(0) is ShaderMaterial)
	var kept := box.mesh()
	box.close()
	refuses(func(): return box.mesh(), "closed")
	refuses(func(): return box.array_mesh(), "closed")
	refuses(func(): return box.edge_polylines(), "closed")
	ok(kept.triangle_count > 0, "a copy outlives its solid")
	refuses(func(): return ball.mesh(-1), "mesh")

func test_to_scene_hands_a_solid_to_the_reader():
	var scene := CadaclysmSolid.cuboid(10, 20, 30).to_scene()
	var meshed: CadaclysmNode = null
	for n in scene.nodes:
		if meshed == null and n.can_mesh:
			meshed = n
	ok(meshed != null, "a node that meshes")
	ok(v3near(meshed.bounds.size, Vector3(10, 20, 30), 1e-3), "size " + str(meshed.bounds.size))
	scene.close()
	if schema() != "":
		var again := CadaclysmSolid.cuboid(1, 1, 1).to_scene(schema())
		ok(again.node_count >= 1)
		again.close()

# A named, coloured plate written to STEP and read back: from_node carries the node's
# name and colour, placed or not, and an assembly placement defaults to the name.
func test_from_node_keeps_the_nodes_name_and_colour():
	var plate := CadaclysmSolid.cuboid(40, 20, 6).named("bracket").coloured([0.75, 0.125, 0.25])
	var file := tmp("bracket.stp")
	ok(plate.step(file))
	var scene := CadaclysmScene.open_with(file, {"convention": "native"})
	var node: CadaclysmNode = null
	for p in scene.placements:
		var g: CadaclysmNode = p.geometry
		var b := g.brep
		if b != null:
			b.release()
			if node == null:
				node = g
	ok(node != null, "a placement with a brep")
	eq(node.name, "bracket", "the node's name")
	var colour: Variant = node.colour
	ok(colour != null, "the node has a colour")
	var part: CadaclysmSolid = null
	for placed in [true, false]:
		var solid := CadaclysmSolid.from_node(node, placed)
		eq(solid.name, "bracket", "the solid's name, placed %s" % placed)
		var got: Variant = solid.colour
		ok(got != null, "the solid has a colour, placed %s" % placed)
		if got != null and colour != null:
			ok(absf(got.r - colour.r) <= 1e-6 and absf(got.g - colour.g) <= 1e-6 and absf(got.b - colour.b) <= 1e-6,
				"the solid is coloured %s, the node %s" % [got, colour])
		part = solid
	scene.close()
	# An assembly of it names the product after the file's part, not "part".
	var rig := CadaclysmAssembly.create("rig")
	eq(rig.place(part, XY), "bracket", "the placement's name")
	DirAccess.remove_absolute(file)

func test_a_read_body_is_a_solid_sharing_the_reader_brep():
	var plate := CadaclysmSolid.extrude(plate_outline(), XY, 6)
	var file := tmp("plate.stp")
	ok(plate.step(file, schema()))
	var scene := CadaclysmScene.open_with(file, {"convention": "native"})
	var node: CadaclysmNode = null
	for p in scene.placements:
		var g: CadaclysmNode = p.geometry
		var b := g.brep
		if b != null:
			b.release()
			if node == null:
				node = g
	ok(node != null, "a placement with a brep")
	var part := CadaclysmSolid.from_node(node)
	var again := CadaclysmSolid.from_node(node, false)
	scene.close()
	eq(part.face_count, plate.face_count)
	eq(again.face_count, plate.face_count, "the scene can close first")
	ok(part.cut(CadaclysmSolid.cylinder(2, 20).translate(-30, 0, -5)).face_count > part.face_count)
	refuses(func(): return CadaclysmSolid.from_node(node), "closed")
	eq(CadaclysmSolid.open(file).face_count, plate.face_count)
	var all := CadaclysmSolid.open_all(file)
	eq(all.size(), 1)
	eq(all[0].face_count, plate.face_count)
	var message := refuses(func(): return CadaclysmSolid.open(tmp("missing.stp")))
	ok(message.begins_with("open: "), message)
	# Two bodies: body picks one, from zero.
	var two := tmp("two-bodies.stp")
	ok(CadaclysmBlacksmith.write_step(two, [CadaclysmSolid.cuboid(1, 1, 1), CadaclysmSolid.cylinder(1, 3).translate(10, 0, 0)]))
	eq(CadaclysmSolid.open_all(two).size(), 2)
	var whole := CadaclysmSolid.open(two)
	eq(whole.lumps().size(), 2)
	eq(whole.face_count, 9)
	var picked := [CadaclysmSolid.open(two, 0).face_count, CadaclysmSolid.open(two, 1).face_count]
	picked.sort()
	eq(picked, [3, 6])
	refuses(func(): return CadaclysmSolid.open(two, 5), "has no body 5: it holds 2")
	# A mesh-only document: no brep to hand across.
	var mesh := CadaclysmScene.open_bytes("square(10);".to_utf8_buffer(), "scad", {})
	var cube: CadaclysmNode = null
	for n in mesh.nodes:
		if cube == null and n.brep == null:
			cube = n
	ok(cube != null, "a node with no brep")
	message = refuses(func(): return CadaclysmSolid.from_node(cube))
	ok(message.begins_with("from_node: node ") and message.contains("has no brep"), message)
	mesh.close()
	# A flat OpenSCAD sheet draws no solid; a cube is one exact solid of volume 1000.
	var sheet := tmp("sheet.scad")
	var g := FileAccess.open(sheet, FileAccess.WRITE)
	g.store_string("square(10);\n")
	g.close()
	refuses(func(): return CadaclysmSolid.open(sheet), "open: the .scad file draws no B-rep body")
	# A cube is a B-rep only where the reader library was built with the kernel
	# (`cadaclysm-capi`'s `openscad-brep`); in the Reader flavour OpenSCAD is a mesh.
	var probe := CadaclysmScene.open_bytes("cube(10);".to_utf8_buffer(), "scad", {})
	var exact: bool = probe.nodes[0].brep != null
	probe.close()
	if exact:
		var scad := tmp("cube.scad")
		var f := FileAccess.open(scad, FileAccess.WRITE)
		f.store_string("cube(10);\n")
		f.close()
		eq(CadaclysmSolid.open_all(scad).size(), 1)
		near(CadaclysmSolid.open(scad).mass(1e-7)["volume"], 1000, 1e-6)

func test_push_pull_on_several_faces_at_once():
	# The box's top and +x side pushed together: 5 taller and 5 longer, each face found
	# again after the other's push; a can's top and wall, taller and fatter.
	var box := CadaclysmSolid.cuboid(40, 20, 10)
	var top := box.faces().max(UP).one()
	var side := box.faces().max(RIGHT_X).one()
	var grown := box.push_pull([top, side], 5)
	ok(grown.is_watertight())
	eq(grown.face_count, 6)
	var b := grown.raw_bounds()
	near(b[3] - b[0], 45, 1e-6)
	near(b[4] - b[1], 20, 1e-6)
	near(b[5] - b[2], 15, 1e-6)
	eq(box.push_pull(PackedInt32Array([top, side]), 5).face_count, 6)
	var can := CadaclysmSolid.cylinder(5, 10)
	var cap := can.faces().max(UP).one()
	var base := can.faces().min(UP).one()
	var wall := -1
	for i in can.face_count:
		if i != cap and i != base:
			wall = i
	var both := can.push_pull([cap, wall], 2)
	ok(both.is_watertight())
	eq(both.face_count, 3)
	b = both.raw_bounds()
	near(b[5] - b[2], 12, 1e-6)
	near(b[3] - b[0], 14, 0.05)
	eq(refuses(func(): return box.push_pull([], 2)), "push_pull: no faces to push")
	refuses(func(): return box.push_pull(-1, 2), "push_pull: no face -1")

func test_weights_one_per_point_refused_otherwise():
	var square := [[0, 0], [10, 0], [10, 10], [0, 10]]
	eq(refuses(func(): return CadaclysmProfile.spline(square, 3, PackedFloat64Array([1, 1]), true)),
		"spline: 2 weights for 4 points; give one per point")
	ok(CadaclysmProfile.spline(square, 3, PackedFloat64Array([1, 1, 1, 1]), true) != null)
	eq(refuses(func(): return CadaclysmProfile.path([0, 0]).nurbs_to([[5, 5], [10, 0]], [0, 0, 0, 1, 1, 1], 2, PackedFloat64Array([1, 1]))),
		"nurbs_to: 2 weights for 3 control points (the current point and 2 given); give one per point")

func test_a_reflector_is_drawn_and_revolved_from_a_parabola():
	# A dish 100 wide, focal length 20, opening up: from rim to rim on the parabola,
	# closed by the rim line, revolved about the axis -- one NURBS wall, watertight.
	var dish := CadaclysmProfile.parabola([0, 0], [0, 1], 20, 0, 50).line_to(0, 31.25).line_to(0, 0).end()
	var bowl := CadaclysmSolid.revolve_in_plane(dish, XY, [0, 0], [0, 1], 2 * PI)
	ok(bowl.is_watertight())
	ok(count_faces(bowl, "revolution").size() > 0)
	# The dish's own arc by vertex, closed by a second parabola through the same rim
	# points with a focus beyond the chord -- the arch over the top, not the dish again
	# (a focus at (0, 20) would rebuild the identical arc and retrace it, per
	# parabola_by_focus's own doc comment on this reflector).
	var arch := CadaclysmProfile.path([-50, 31.25]).parabola_by_vertex(50, 31.25, [0, 0]).parabola_by_focus(-50, 31.25, [0, 40]).end()
	ok(CadaclysmSolid.extrude(arch, XY, 2).is_watertight())
	# A conic with a quarter circle's weight; a parabola by its end tangents.
	var quarter := CadaclysmProfile.path([10, 0]).conic_to(0, 10, [10, 10], cos(PI / 4)).line_to(0, 0).line_to(10, 0).end()
	eq(CadaclysmSolid.extrude(quarter, XY, 2).face_count, 5)
	var bump := CadaclysmProfile.path([0, 0]).parabola_to(10, 0, [5, 5]).line_to(0, 0).end()
	eq(CadaclysmSolid.extrude(bump, XY, 2).face_count, 4)
	ok(CadaclysmProfile.path([0, 0]).hyperbola_to(10, 0, [5, 5], 2).line_to(0, 0).end() != null)
	eq(refuses(func(): return CadaclysmProfile.path([0, 0]).conic_to(2, 0, [1, 0], 1)),
		"path_conic_to: the control point lies on the chord")
	eq(refuses(func(): return CadaclysmProfile.path([0, 0]).hyperbola_to(2, 0, [1, 1], 1)),
		"hyperbola_to: the weight must be over 1 (1 is a parabola, under 1 an ellipse)")
	eq(refuses(func(): return CadaclysmProfile.parabola([0, 0], [0, 0], 1, -1, 1)),
		"path_parabola: the axis direction is zero")
	refuses(func(): return CadaclysmProfile.path([0, 0]).conic_to(2, 0, [1, 1, 1], 1), "conic_to: control: expected 2 numbers, got 3")

# A closed mesh's volume, by the divergence theorem over its triangles.
func volume(solid: CadaclysmSolid) -> float:
	var m := solid.mesh(0.01)
	var p := m.positions
	var ix := m.indices
	var v := 0.0
	for t in range(0, ix.size(), 3):
		v += p[ix[t]].dot(p[ix[t + 1]].cross(p[ix[t + 2]])) / 6.0
	return absf(v)

func test_loft_through_several_sections():
	# Wide, narrow, wide: a waist, round at every height, and the sheet through the same
	# curves, open.
	var sections := []
	for rz in [[10, 0], [6, 10], [10, 20]]:
		sections.append([CadaclysmProfile.circle(rz[0]), CadaclysmFrame.xy(Vector3(0, 0, rz[1]))])
	var waist := CadaclysmSolid.loft_through(sections)
	ok(waist.is_watertight())
	var drum := volume(CadaclysmSolid.extrude(CadaclysmProfile.circle(10), CadaclysmFrame.xy(), 20))
	var inside := volume(waist)
	ok(inside > 0 and inside < drum, "waist %f of the drum's %f" % [inside, drum])
	var sheet := CadaclysmSolid.loft_through_open(sections)
	eq(sheet.is_watertight(), false)
	eq(CadaclysmSolid.loft_through(sections.slice(0, 1)), null)
	ok(Cadaclysm.last_error().begins_with("loft_through: "), Cadaclysm.last_error())
	eq(CadaclysmSolid.loft_through([sections[0], "nope"]), null)
	ok(Cadaclysm.last_error().contains("section 1 is not a [profile, frame] pair"), Cadaclysm.last_error())

func test_two_circles_hit_twice_a_tangent_touches_and_an_overlap_runs():
	var a := CadaclysmProfile.circle(5)
	var hits := a.hits(CadaclysmProfile.circle(5).translate(6, 0))
	eq(hits.size(), 2)
	var ys := []
	for h in hits:
		ok(not h.run and not h.touch)
		near(h.raw_start[0], 3.0, 1e-12)
		eq(h.raw_start, h.raw_end)
		eq(h.a_start.face, 4294967295)
		eq(h.a_start.loop_index, 0)
		ok(h.a_start.t >= 0.0 and h.a_start.t <= 1.0, str(h.a_start.t))
		ys.append(h.raw_start[1])
	ys.sort()
	near(ys[0], -4.0, 1e-12)
	near(ys[1], 4.0, 1e-12)
	var tangent := CadaclysmProfile.path([-10, 5]).line_to(10, 5).end_open()
	var touching := a.hits(tangent)
	eq(touching.size(), 1)
	ok(touching[0].touch and not touching[0].run)
	var runs := CadaclysmProfile.rect(10, 10).hits(CadaclysmProfile.rect(10, 10).translate(5, 0)).filter(func(h): return h.run)
	eq(runs.size(), 2)
	eq(a.hits(CadaclysmProfile.circle(2).translate(10, 0)).size(), 0)
	refuses(func(): return a.hits(a, -1.0), "profile_hits: tolerance must be positive and finite")
	eq(a.hits(a, -1.0).size(), 0, "empty on failure")

func test_a_line_through_a_cuboid_hits_twice_and_cuts_three_pieces():
	var box := CadaclysmSolid.cuboid(10, 20, 30)
	var line := CadaclysmProfile.path([-20, 0]).line_to(20, 0).end_open()
	var found = box.hits(line, XY)
	ok(found is CadaclysmSolidHits)
	eq(str(found), "SolidHits(hits=2, pieces=3)")
	eq(found.hits.size(), 2)
	var xs := [-5.0, 5.0]
	for k in found.hits.size():
		var h = found.hits[k]
		ok(not h.run and not h.touch)
		near(h.raw_start[0], xs[k], 0.05)
		eq(h.a_start.segment, 0)
		eq(h.a_start.face, 4294967295)
		ok(h.b_start.face != 4294967295 and is_finite(h.b_start.u) and is_finite(h.b_start.v))
	var p: Array = found.pieces
	eq(p.size(), 3)
	ok(p[1] is CadaclysmPiece and p[1].profile is CadaclysmProfile and p[1].start is CadaclysmSpot)
	eq([p[0].inside, p[1].inside, p[2].inside], [false, true, false])
	eq([p[0].start.t, p[2].end.t], [0.0, 1.0])
	eq([p[0].end.t, p[1].end.t], [p[1].start.t, p[2].start.t], "the pieces run head to tail")
	var span: AABB = CadaclysmSolid.extrude_open(p[1].profile, XY, 1).bounds
	near(span.position.x, -5, 0.05, "the middle piece starts on the box")
	near(span.end.x, 5, 0.05, "the middle piece ends on the box")
	ok(CadaclysmSweepPath.along(p[1].profile, XY, 0.05, true) is CadaclysmSweepPath)
	# A loop no hit cuts is one piece, outside here; an open sheet has no pieces.
	var far = box.hits(CadaclysmProfile.circle(1), [100, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1])
	eq(far.hits.size(), 0)
	eq(far.pieces.size(), 1)
	eq(far.pieces[0].inside, false)
	var sheet := CadaclysmSolid.face(CadaclysmProfile.rect(20, 20), XY)
	var across = sheet.hits(CadaclysmProfile.path([0, -20]).line_to(0, 20).end_open(), [0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0])
	ok(across.hits.size() >= 1)
	eq(across.pieces.size(), 0)
	refuses(func(): return box.hits(line, XY, -1.0), "solid_profile_hits: tolerance must be positive and finite")

func test_every_edge_carries_its_exact_curve():
	# A cylinder's rims are circles of its radius about a cap centre, in a unit frame, a whole turn each.
	var cyl := CadaclysmSolid.cylinder(5, 3)
	var rims := cyl.edge_rows.filter(func(e): return e.kind == "circle").map(func(e): return e.curve)
	ok(rims.size() >= 2)
	for c in rims:
		ok(c is CadaclysmCurve)
		eq(c.kind, "circle")
		near(c.radius, 5.0, 1e-9)
		near(c.radius2, 5.0, 1e-9)
		var f: PackedFloat64Array = c.raw_frame
		near(f[0], 0.0, 1e-9)
		near(f[1], 0.0, 1e-9)
		ok(minf(absf(f[2]), absf(f[2] - 3.0)) < 1e-9, str(f[2]))
		near(sqrt(f[3] * f[3] + f[4] * f[4] + f[5] * f[5]), 1.0, 1e-9)
		near(sqrt(f[6] * f[6] + f[7] * f[7] + f[8] * f[8]), 1.0, 1e-9)
		near(f[3] * f[6] + f[4] * f[7] + f[5] * f[8], 0.0, 1e-9)
		ok(v3near(c.origin, Vector3(0, 0, f[2])))
		near(absf(c.t1 - c.t0), TAU, 1e-9)
		eq(c.degree, 0)
		eq(c.knots.size(), 0)
		eq(c.poles.size(), 0)
		eq(c.weights.size(), 0)
		ok(not c.is_rational)
		ok(str(c).begins_with("Curve('circle', origin="), str(c))
	# A cuboid's edges are lines: `origin + x` is the far end, both ends its own vertices.
	for e in CadaclysmSolid.cuboid(2, 4, 6).edge_rows:
		var c = e.curve
		eq(c.kind, "line")
		eq([c.t0, c.t1], [0.0, 1.0])
		var f: PackedFloat64Array = c.raw_frame
		var origin := [f[0], f[1], f[2]]
		var far := [f[0] + f[3], f[1] + f[4], f[2] + f[5]]
		var at_origin := false
		var at_far := false
		var s: PackedFloat64Array = e.raw_segments
		for k in range(0, s.size(), 3):
			var p := [s[k], s[k + 1], s[k + 2]]
			at_origin = at_origin or all_near(p, origin)
			at_far = at_far or all_near(p, far)
		ok(at_origin and at_far, str(c))
		ok(all_near(f.slice(6), [0, 0, 0, 0, 0, 0]))
		eq(c.radius, 0.0)
	# A closed spline extruded: its wall's seam edge is the NURBS itself.
	var square := [[0, 0], [10, 0], [10, 10], [0, 10]]
	var loop := CadaclysmSolid.extrude(CadaclysmProfile.spline(square, 3, PackedFloat64Array(), true), XY, 2)
	var splines := loop.edge_rows.filter(func(e): return e.kind == "nurbs").map(func(e): return e.curve)
	ok(splines.size() > 0, "the extruded spline keeps a nurbs edge")
	for c in splines:
		eq(c.kind, "nurbs")
		eq(c.degree, 3)
		eq(c.knots.size(), c.poles.size() / 3 + c.degree + 1)
		eq(c.weights.size(), 0)
		ok(not c.is_rational)
		ok(c.knots[c.degree] <= c.t0 and c.t0 < c.t1 and c.t1 <= c.knots[c.poles.size() / 3])
	# A kernel shape's edges all have an exact curve.
	for solid in [cyl, loop, CadaclysmSolid.sphere(2)]:
		for e in solid.edge_rows:
			ok(e.curve != null)

func test_two_crossed_pipes_intersect_on_ellipse_chains_and_coaxial_pipes_overlap():
	var tol := 1e-3
	var off_a := func(p: Array) -> float: return absf(sqrt(p[0] * p[0] + p[1] * p[1]) - 1.0)
	var off_b := func(p: Array) -> float: return absf(sqrt(p[0] * p[0] + (p[2] - 3.0) * (p[2] - 3.0)) - 1.0)
	# Two equal pipes crossing at right angles: `a` up z, `b` along y through a's middle.
	var a := CadaclysmSolid.cylinder(1, 6)
	var b := CadaclysmSolid.cylinder(1, 6).rotate([0, 0, 3], [1, 0, 0], PI / 2)
	var found = a.intersect(b, tol)
	ok(found is CadaclysmIntersection)
	ok(found.chains.size() >= 2, "the saddle splits into chains")
	eq(found.overlaps.size(), 0, "a transversal crossing has no coincident face pair")
	var ellipses := 0
	for c in found.chains:
		ok(c is CadaclysmChain)
		ok(c.face_a >= 0 and c.face_a < a.face_count and c.face_b >= 0 and c.face_b < b.face_count)
		var s: PackedFloat64Array = c.raw_points
		ok(s.size() >= 6 and s.size() == 3 * c.points.size())
		for k in range(0, s.size(), 3):
			var p := [s[k], s[k + 1], s[k + 2]]
			ok(off_a.call(p) < 50 * tol and off_b.call(p) < 50 * tol, "off a surface: " + str(p))
		if c.curve == null:
			continue
		ok(c.curve is CadaclysmCurve and c.curve.kind in ["ellipse", "nurbs"], str(c.curve))
		if c.curve.kind == "ellipse":
			ellipses += 1
			var f: PackedFloat64Array = c.curve.raw_frame
			var t: float = (c.curve.t0 + c.curve.t1) / 2   # the curve's own point, mid-chain
			var q := []
			for k in 3:
				q.append(f[k] + f[3 + k] * c.curve.radius * cos(t) + f[6 + k] * c.curve.radius2 * sin(t))
			ok(off_a.call(q) < 50 * tol and off_b.call(q) < 50 * tol, "the ellipse leaves the pipes: " + str(q))
		ok(str(c).begins_with("Chain(points="), str(c))
	ok(ellipses > 0, "two equal pipes cross on ellipses")
	# Apart: nothing, and not an error. A bad tolerance is refused in the kernel's words.
	var apart = a.intersect(b.translate(10, 0, 0))
	eq([apart.chains.size(), apart.overlaps.size()], [0, 0])
	refuses(func(): return a.intersect(b, -1.0), "intersect: tolerance must be positive and finite")
	# Two coaxial pipes overlapping in height share a wall band: rings on that wall.
	var lower := CadaclysmSolid.cylinder(1, 4)
	var upper := CadaclysmSolid.cylinder(1, 4).translate(0, 0, 2)
	var shared = lower.intersect(upper, tol)
	ok(shared.overlaps.size() >= 1, "the overlapping wall band is an overlap")
	var o = shared.overlaps[0]
	ok(o is CadaclysmOverlap and o.face_a >= 0 and o.face_a < lower.face_count and o.face_b >= 0 and o.face_b < upper.face_count)
	ok(o.loops.size() >= 1, "a coaxial wall band closes into rings")
	eq(o.raw_loops.size(), o.loops.size())
	for r in o.raw_loops.size():
		var ring: PackedFloat64Array = o.raw_loops[r]
		ok(ring.size() >= 9 and ring.size() == 3 * o.loops[r].size(), "a ring is at least a triangle")
		for k in range(0, ring.size(), 3):
			var p := [ring[k], ring[k + 1], ring[k + 2]]
			ok(off_a.call(p) < 50 * tol and p[2] >= 2 - 50 * tol and p[2] <= 4 + 50 * tol, "off the shared band: " + str(p))
	eq(str(o), "Overlap(faces=(%d, %d), loops=%d)" % [o.face_a, o.face_b, o.loops.size()])

func test_a_tube_swept_through_itself_reports_its_crossing_and_a_cube_nothing():
	var tol := 1e-3
	# A thin rectangle swept open along a path that comes back across its own start: a line to
	# (10, 0, 0), a 270-degree turn about (10, 3, 0), a line down to (7, -5, 0) -- through the
	# first leg at (7, 0). The profile's x along world y, its y along world z.
	var back := CadaclysmSweepPath.at([0, 0, 0]).line_to([10, 0, 0]).arc([10, 3, 0], [0, 0, 1], 1.5 * PI).line_to([7, -5, 0])
	var tube := CadaclysmSolid.sweep_open(CadaclysmProfile.rect(0.2, 5), [0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0], back)
	var found = tube.self_intersections(tol)
	ok(found is CadaclysmIntersection, "self_intersections refused: " + Cadaclysm.last_error())
	ok(found.chains.size() > 0, "the tube passes through itself at (7, 0)")
	for c in found.chains:
		ok(c.face_a != c.face_b and c.face_a < tube.face_count and c.face_b < tube.face_count, "two walls, not a fold: " + str(c))
		ok(c.curve != null and c.curve.kind == "line", "two planar walls cross in a line: " + str(c))
		var s: PackedFloat64Array = c.raw_points
		for k in range(0, s.size(), 3):
			ok(absf(s[k] - 7) <= 0.1 + tol and absf(s[k + 1]) <= 0.1 + tol and absf(s[k + 2]) <= 2.5 + tol, "off the crossing: " + str(c))
	var clean = CadaclysmSolid.cuboid(4, 6, 8).self_intersections(tol)
	eq([clean.chains.size(), clean.overlaps.size()], [0, 0])
	refuses(func(): return tube.self_intersections(-1.0), "self_intersect: tolerance must be positive and finite")

func test_check_finds_a_tube_through_itself_its_free_edges_for_a_cut_and_nothing_wrong_with_two_cubes():
	var tol := 1e-3
	# The tube of the test above: a thin rectangle swept open back across its own start at (7, 0).
	var back := CadaclysmSweepPath.at([0, 0, 0]).line_to([10, 0, 0]).arc([10, 3, 0], [0, 0, 1], 1.5 * PI).line_to([7, -5, 0])
	var tube := CadaclysmSolid.sweep_open(CadaclysmProfile.rect(0.2, 5), [0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0], back)
	var cube := CadaclysmSolid.cuboid(1, 1, 1)
	var fine = cube.check(null)
	ok(fine is Array and fine.is_empty(), "a cube reads " + str(fine) + " " + Cadaclysm.last_error())
	fine = cube.check(CadaclysmSolid.sphere(2), "join", tol)
	ok(fine is Array and fine.is_empty(), "a cube and a sphere to join read " + str(fine))
	var alone = tube.check(null, "", tol)
	ok(alone is Array and alone.size() > 0, "the tube passes through itself at (7, 0): " + Cadaclysm.last_error())
	for f in alone:
		ok(f is CadaclysmFinding, "a finding: " + str(f))
		eq(f.kind, "self_intersection", "an open sheet is no fault alone")
		eq(f.argument, 0)
		ok(f.index >= 0 and f.other >= 0 and f.index != f.other and f.size > 0.1, str(f))
	var as_cut = tube.check(cube, "cut", tol)
	var open := (as_cut as Array).filter(func(f): return f.kind == "open")
	ok(open.size() > 0 and open.all(func(f): return f.argument == 0 and f.other >= 0 and f.size > 0), str(open))
	ok((as_cut as Array).all(func(f): return f.argument == 0), "the cube is fine: " + str(as_cut))
	var as_trim = cube.check(tube, "trim", tol)
	ok((as_trim as Array).any(func(f): return f.kind == "open" and f.argument == 1), "a trim's tool must be closed: " + str(as_trim))
	var small = CadaclysmSolid.cuboid(4, 4, 0.01).check(null, "", 0.05)
	ok((small as Array).any(func(f): return f.kind == "short_edge" and f.index >= 0 and f.other == -1 and f.size < 0.05), str(small))
	eq(cube.check(cube, "union"), null)
	refuses(func(): return cube.check(cube, "union"), 'check: unknown operation "union" (join, cut, common, split_sheet, trim, merge or intersect)')
	refuses(func(): return cube.check(null, "", -1.0), "check: tolerance must be positive and finite")

func test_two_circles_share_one_lens_of_arcs():
	var a := CadaclysmProfile.circle(5)
	var b := CadaclysmProfile.circle(5).translate(6, 0)
	var lenses := a.common(b)
	eq(lenses.size(), 1)
	ok(lenses[0] is CadaclysmProfile)
	# Four arcs (each circle's own seam stays a join) between two caps.
	eq(CadaclysmSolid.extrude(lenses[0], XY, 1).face_count, 6)
	eq(a.common(b.translate(100, 0)).size(), 0)
	refuses(func(): return a.common(b, -1.0), "profile_common: tolerance must be positive and finite")
	eq(a.common(b, -1.0).size(), 0, "empty on failure")

# ---- the FEM surface mesh -------------------------------------------------------------
#
# `CadaclysmSolid.fem_mesh`, and the three places the two ABIs deliberately disagree: an
# owned `.msh` string here against a borrowed slot on the reader, **twelve** placement
# numbers against sixteen, and which call prints the unlicensed notice. The reader's side
# is in reader_test.gd, which carries the twins of the helpers below -- as the two suites
# already do for `all_near`, each file running on its own.
#
# There are no synthetic record tests, unlike the Python, Node and LuaJIT suites: an edge
# comes over as a Dictionary of straight field copies with no `chains()` helper, so this
# wrapper has no index arithmetic of its own to test as a pure function. The sheet's
# `faces == [0, NONE]` below, the cylinder's seam and rims, and the field-by-field walk in
# reader_test.gd are what stand in for them -- between them they catch a sentinel
# normalised to `0`, the two flags swapped, and `ends` filled from `faces`.

const FEM_NONE := 4294967295

# A placement carrying both a rotation and a translation -- a quarter turn about z, then
# 100 along x -- as the kernel's **twelve** numbers: an origin, then where x, y and z go.
# reader_test.gd's `TURNED` is the same transform as the reader's sixteen column-major
# doubles, and both suites assert it against the one map `turned` below, which is what
# makes the twelve-against-sixteen asymmetry something these tests prove rather than
# merely state. See `TURNED` there for why a translation alone would prove nothing.
const TURNED_FRAME := [100, 0, 0, 0, 1, 0, -1, 0, 0, 0, 0, 1]

func turned(p: Array) -> Array:
	return [100 - p[1], p[0], p[2]]

func fem_points(nodes: PackedFloat64Array) -> Array:
	var out := []
	for i in range(0, nodes.size() - 2, 3):
		out.append([nodes[i], nodes[i + 1], nodes[i + 2]])
	return out

func fem_near(a: Array, b: Array) -> bool:
	for k in 3:
		if absf(a[k] - b[k]) > 1e-6:
			return false
	return true

func fem_has(nodes: PackedFloat64Array, want: Array) -> bool:
	for p in fem_points(nodes):
		if fem_near(p, want):
			return true
	return false

func fem_span(nodes: PackedFloat64Array) -> Array:
	var points := fem_points(nodes)
	if points.is_empty():
		return [[0, 0, 0], [0, 0, 0]]
	var lo: Array = points[0].duplicate()
	var hi: Array = points[0].duplicate()
	for p in points:
		for k in 3:
			lo[k] = minf(lo[k], p[k])
			hi[k] = maxf(hi[k], p[k])
	return [lo, hi]

func fem_span_is(nodes: PackedFloat64Array, lo: Array, hi: Array, what: String) -> bool:
	var span := fem_span(nodes)
	return ok(fem_near(span[0], lo) and fem_near(span[1], hi),
		"%s: the nodes span %s..%s, expected %s..%s" % [what, span[0], span[1], lo, hi])

# The eight corners of a box -- every one a B-rep vertex of a cuboid, and so a node.
func fem_corners(lo: Array, hi: Array) -> Array:
	var out := []
	for x in [lo[0], hi[0]]:
		for y in [lo[1], hi[1]]:
			for z in [lo[2], hi[2]]:
				out.append([x, y, z])
	return out

# The twin of reader_test.gd's: the five flat arrays agree with each other and with the
# counts, every index is in range, and every `node_entity` is bounded by the list its own
# `node_kind` names -- which is what tells those two arrays apart if they were ever filled
# from one pointer.
func fem_arrays(mesh, what: String) -> Array:
	var nodes: PackedFloat64Array = mesh.nodes
	var triangles: PackedInt32Array = mesh.triangles
	ok(nodes.size() > 0 and triangles.size() > 0, "%s: an empty mesh came back as success" % what)
	eq(nodes.size() % 3, 0, "%s: the nodes are not triples" % what)
	eq(triangles.size() % 3, 0, "%s: the triangles are not triples" % what)
	var node_count := nodes.size() / 3
	var triangle_count := triangles.size() / 3
	eq(mesh.triangle_face.size(), triangle_count, "%s: triangle_face is not one per triangle" % what)
	eq(mesh.node_kind.size(), node_count, "%s: node_kind is not one per node" % what)
	eq(mesh.node_entity.size(), node_count, "%s: node_entity is not one per node" % what)
	for i in triangles:
		ok(i < node_count, "%s: a triangle index points past the nodes" % what)
	for f in mesh.triangle_face:
		ok(f < mesh.face_count, "%s: a triangle_face is not one of the %d faces" % [what, mesh.face_count])
	var kinds: PackedInt32Array = mesh.node_kind
	var entities: PackedInt32Array = mesh.node_entity
	var edge_count: int = mesh.edges.size()
	var vertex_count: int = mesh.vertices.size()
	for i in node_count:
		var bound := -1
		match kinds[i]:
			0: bound = vertex_count
			1: bound = edge_count
			2: bound = mesh.face_count
		if not ok(bound != -1, "%s: node %d has kind %d, which is neither vertex, edge nor face" % [what, i, kinds[i]]):
			continue
		ok(entities[i] < bound, "%s: node %d is on entity %d of kind %d, which has only %d" % [what, i, entities[i], kinds[i], bound])
	return [node_count, triangle_count]

# **This library's `.msh` text is an owned string** -- `cadaclysm_blacksmith_string_free`
# at the ABI -- where the reader's is a slot borrowed from the handle. Two asks is what
# separates the two conventions at run time: a missed free leaks silently and no test in
# this repository would see it, while a doubled one takes the process down before the
# first ask returns, which turns a whole test file into a crash.
func fem_msh(mesh, file: String, what: String) -> String:
	var text: String = mesh.msh_text()
	ok(text.begins_with("$MeshFormat\n4.1 0 8\n"), "%s: the .msh text does not open as Gmsh 4.1 ASCII: %s" % [what, text.left(40)])
	eq(mesh.msh_text(), text, "%s: two asks for the same mesh's .msh text disagree" % what)
	var out := tmp(file)
	ok(mesh.save_msh(out), "%s: save_msh failed: %s" % [what, Cadaclysm.last_error()])
	ok(FileAccess.get_file_as_bytes(out).size() >= text.length() / 2,
		"%s: save_msh wrote %d bytes against %d of text" % [what, FileAccess.get_file_as_bytes(out).size(), text.length()])
	return text

# A curved, closed solid: the same body the reader's B-rep test reads back from STEP, and
# the one every other wrapper's FEM tests use. Ten faces.
func rounded_box() -> CadaclysmSolid:
	var box := CadaclysmSolid.cuboid(20, 20, 10)
	var vertical := box.edge_rows.filter(func(e): return e.is_line and absf(e.direction.z) > 0.99)
	return box.fillet(vertical, 2)

func test_fem_the_kernel_meshes_a_solid_and_survives_a_re_mesh():
	var rounded := rounded_box()
	if not ok(rounded != null, "kernel fem: " + Cadaclysm.last_error()):
		return
	var mesh: CadaclysmSolidFemMesh = rounded.fem_mesh(0.05)
	if not ok(mesh != null, "kernel fem: " + Cadaclysm.last_error()):
		return
	var counts := fem_arrays(mesh, "kernel fem")
	eq(mesh.from_mesh, false, "kernel fem: a solid reported from_mesh -- the kernel has no mesh path")
	eq(mesh.face_count, 10, "kernel fem: the rounded box has %d faces, not 10" % mesh.face_count)
	eq(mesh.face_count, rounded.face_count, "kernel fem: face_count is not the solid's own face count")
	eq(mesh.watertight, true)
	eq(mesh.open_edges.size(), 0)
	eq(mesh.folded_edges.size(), 0)
	eq(mesh.crossings.size(), 0, "kernel fem: the rounded box does not cross itself")
	var edges := mesh.edges
	var vertices := mesh.vertices
	ok(edges.size() > 0 and vertices.size() > 0, "kernel fem: a closed solid has no edges or no vertices")
	for i in edges.size():
		var e: Dictionary = edges[i]
		var which := "kernel fem: edge %d" % i
		if i > 0:
			ok(edges[i - 1]["id"] < e["id"], "kernel fem: the edge ids do not ascend")
		eq(e["runs"][0], 0, which + "'s first run does not start at 0")
		for n in e["nodes"]:
			ok(n < counts[0], which + " names a node past the mesh")
		ok(e["faces"][0] < mesh.face_count and e["faces"][1] < mesh.face_count,
			"%s bounds faces %s of %d -- a closed solid's every edge has two real ones" % [which, e["faces"], mesh.face_count])
		# The ends resolve through `vertices` to the chain's own first or last node, which
		# is what tells `ends` from `faces`: both a pair of numbers a swap leaves in range.
		for v in e["ends"]:
			if v == FEM_NONE:
				continue
			if not ok(v < vertices.size(), "%s ends at vertex %d of %d" % [which, v, vertices.size()]):
				continue
			var at: int = vertices[v]["node"]
			if at == FEM_NONE:
				continue
			ok(at == e["nodes"][0] or at == e["nodes"][e["nodes"].size() - 1],
				"%s's end vertex %d is node %d, which is neither end of its chain" % [which, v, at])
	var positioned := false
	for v in vertices:
		eq(v["point"].size(), 3, "kernel fem: a vertex point is not three doubles")
		if v["has_position"]:
			positioned = true
	ok(positioned, "kernel fem: no vertex has a position")
	fem_msh(mesh, "kernel.msh", "kernel fem")
	ok(str(mesh).begins_with("FemMesh(nodes=%d, triangles=%d" % [counts[0], counts[1]]), str(mesh))
	var longest: float = mesh.longest_edge

	# **The default is 0.01, `FemOptions::default()`'s -- not the kernel's own
	# `default_tolerance` of 0.05 that every neighbouring method takes.**
	var defaulted: CadaclysmSolidFemMesh = rounded.fem_mesh()
	var hundredth: CadaclysmSolidFemMesh = rounded.fem_mesh(0.01)
	eq(defaulted.nodes.size(), hundredth.nodes.size(),
		"kernel fem: fem_mesh() is not fem_mesh(0.01) -- the default is not FemOptions::default()'s 0.01")
	ok(defaulted.nodes.size() != mesh.nodes.size(),
		"kernel fem: fem_mesh() and fem_mesh(0.05) agree, so the default may be the neighbours' 0.05")

	# **A FEM mesh is not in the solid's tessellation cache**, so meshing the solid again
	# at another tolerance must not stale it: it is the one array product here whose
	# arrays carry no generation check. Catches that guard wired in by reflex from `mesh`,
	# where it belongs. 2.0 against 0.01, not 0.5 against 0.05: measured in task 8, this
	# body's render mesh is the same 1172 triangles anywhere from 2.0 down to 0.05 (the
	# mesher's own division floor), so a narrower pair would leave the re-mesh unproven.
	var coarse: int = rounded.mesh(2).index_count
	var kept: CadaclysmSolidFemMesh = rounded.fem_mesh(0.05)
	ok(rounded.mesh(0.01).index_count != coarse, "kernel fem: the two tolerances meshed the same -- the re-mesh did not happen")
	eq(kept.nodes.size() / 3, counts[0],
		"kernel fem: a FEM mesh read after the solid was meshed again gives another node count -- a FEM mesh is its own handle, not a product of the tessellation cache")
	eq(kept.edges.size(), edges.size(), "kernel fem: a FEM mesh's edges do not read after the solid was meshed again")
	ok(kept.msh_text().length() > 0, "kernel fem: the .msh text does not read after the solid was meshed again")

	# `max_size` adds nodes and shortens the longest edge -- but it **bounds the boundary
	# and only targets the interior**, so the ceiling is checked loosely on purpose: a
	# tighter pin would assert what the ABI does not promise (measured at 1.03x).
	var finer: CadaclysmSolidFemMesh = rounded.fem_mesh(0.05, 3)
	ok(finer.nodes.size() > mesh.nodes.size(), "kernel fem: max_size 3 gave %d nodes, was %d" % [finer.nodes.size() / 3, counts[0]])
	ok(finer.longest_edge < longest, "kernel fem: max_size 3 left the longest edge at %s, was %s" % [finer.longest_edge, longest])
	ok(finer.longest_edge <= 3 * 1.05, "kernel fem: max_size 3 left a %s edge, past even the 1.03x the spec measured" % finer.longest_edge)

	# A tolerance the mesher refuses, in its own words: the kernel has no mesh-only path,
	# so unlike the reader every solid goes through the options.
	refuses(func(): return rounded.fem_mesh(0), "tolerance must be finite and > 0")
	refuses(func(): return rounded.fem_mesh(0.05, NAN), "max_size")

	# Released by hand; every call then fails, and a second release is a no-op.
	mesh.release()
	eq(mesh.released, true)
	mesh.release()
	eq(mesh.nodes.size(), 0)
	ok(Cadaclysm.last_error().contains("released"), Cadaclysm.last_error())
	eq(mesh.msh_text(), "")
	# The FEM mesh is not the solid's: closing the solid neither frees nor stales one.
	var own: CadaclysmSolidFemMesh = rounded.fem_mesh(0.05)
	rounded.close()
	eq(own.nodes.size() / 3, counts[0], "kernel fem: closing the solid changed the FEM mesh")
	own.release()

func test_fem_the_kernel_placement_is_twelve_numbers():
	# A cuboid, because all eight of its corners are B-rep vertices and so certainly
	# nodes, and **moved off the rotation's axis in the plane the turn acts in**: centred
	# on that axis the check is mathematically blind (see reader_test.gd's TURNED).
	var size := [20.0, 10.0, 4.0]
	var off := [30.0, 7.0, 5.0]
	var lo := []
	var hi := []
	for k in 3:
		lo.append(off[k] - size[k] / 2)
		hi.append(off[k] + size[k] / 2)
	var cuboid := CadaclysmSolid.cuboid(size[0], size[1], size[2]).translate(off[0], off[1], off[2])
	var placed: CadaclysmSolidFemMesh = cuboid.fem_mesh_placed(0.05, 0, TURNED_FRAME)
	if not ok(placed != null, "kernel fem: " + Cadaclysm.last_error()):
		return
	for corner in fem_corners(lo, hi):
		ok(fem_has(placed.nodes, turned(corner)),
			"kernel fem: the frame did not send the corner %s to %s -- the nodes span %s" % [corner, turned(corner), fem_span(placed.nodes)])
	fem_span_is(placed.nodes, [88, 20, 3], [98, 40, 7], "kernel fem placed")
	# Twelve numbers here where the reader takes sixteen, and every other frame form this
	# library takes: four triples, a `CadaclysmFrame`, or a `Transform3D`.
	fem_span_is(cuboid.fem_mesh_placed(0.05, 0, [[100, 0, 0], [0, 1, 0], [-1, 0, 0], [0, 0, 1]]).nodes, [88, 20, 3], [98, 40, 7], "kernel fem placed by triples")
	fem_span_is(cuboid.fem_mesh_placed(0.05, 0, CadaclysmFrame.of(TURNED_FRAME)).nodes, [88, 20, 3], [98, 40, 7], "kernel fem placed by a CadaclysmFrame")
	fem_span_is(cuboid.fem_mesh_placed(0.05, 0, Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(100, 0, 0))).nodes,
		[88, 20, 3], [98, 40, 7], "kernel fem placed by a Transform3D")
	# The identity, spelled out: the solid meshed in its own coordinates, as no placement
	# at all does.
	fem_span_is(cuboid.fem_mesh_placed(0.05, 0, CadaclysmFrame.xy()).nodes, lo, hi, "kernel fem placed by the world frame")
	fem_span_is(cuboid.fem_mesh(0.05).nodes, lo, hi, "kernel fem unplaced")
	# The reader's sixteen are refused here, by length, before the library sees them.
	refuses(func(): return cuboid.fem_mesh_placed(0.05, 0, [0, 1, 0, 0, -1, 0, 0, 0, 0, 0, 1, 0, 100, 0, 0, 1]), "expected 12 numbers, got 16")
	cuboid.close()

func test_fem_an_open_sheet_is_the_not_asked_trio():
	# One face with a hole, so its rim is both the outer and the inner loop.
	var sheet := CadaclysmSolid.face(CadaclysmProfile.rect(80, 40).with_hole(CadaclysmProfile.circle(4)), XY)
	var mesh: CadaclysmSolidFemMesh = sheet.fem_mesh(0.05)
	if not ok(mesh != null, "kernel fem: " + Cadaclysm.last_error()):
		return
	# `watertight` false with **both censuses empty** is the "not asked" trio: all three
	# together, which is why the two censuses are as prominent here as the flag.
	eq(mesh.watertight, false)
	eq(mesh.open_edges.size(), 0, "kernel fem: an open sheet is not asked about, so its rim is not a crack")
	eq(mesh.folded_edges.size(), 0)
	# Unlike the two censuses above, `crossings` is computed for every solid, open or
	# closed -- a flat sheet with no self-intersection still reads an empty list, not "not asked".
	eq(mesh.crossings.size(), 0, "kernel fem: a flat sheet does not cross itself")
	eq(mesh.face_count, 1)
	var edges := mesh.edges
	ok(edges.size() > 0, "kernel fem: the sheet has no edges")
	for i in edges.size():
		# Catches a wrapper that filled `face_b` with 0 where the ABI said NONE: 0 is a
		# real face, and the sheet's only one. This is also the one assertion that would
		# catch the sentinel narrowed into a PackedInt32Array, where it reads as -1.
		eq(edges[i]["faces"], PackedInt64Array([0, FEM_NONE]),
			"kernel fem: the sheet's rim edge %d reads faces %s, not [0, %d]" % [i, edges[i]["faces"], FEM_NONE])
	mesh.release()
	sheet.close()

# Crossings through the kernel's own open of a file: `samples/dented-box.stp` is a closed
# B-rep box whose top dips through its own floor, 296 pairs measured 2026-09-26 -- the same
# number reader_test.gd's census-wiring test reads through the reader over the same file,
# which must agree with it.
func test_fem_the_kernel_reports_the_same_crossings_opening_a_file_directly():
	var path := fixture("samples/dented-box.stp")
	if path == "":
		return
	var solid := CadaclysmSolid.open(path)
	if not ok(solid != null, "kernel fem: " + Cadaclysm.last_error()):
		return
	var mesh: CadaclysmSolidFemMesh = solid.fem_mesh()
	if not ok(mesh != null, "kernel fem: " + Cadaclysm.last_error()):
		return
	eq(mesh.watertight, true)
	var crossings := mesh.crossings
	eq(crossings.size(), 296)
	if crossings.size() > 0:
		ok(crossings[0][0] < crossings[0][1], "the first pair is not a < b")
	mesh.release()
	solid.close()

func test_fem_a_cylinder_has_a_seam_edge_and_no_closed_one():
	# A cylinder is the shape that tells `closed` from `seam`, and **measured, not assumed**:
	# the manifold analysis gives this solid's 3 edges as 5 -- each rim circle split in two
	# at its two vertices, ends (0, 1) and (1, 0), plus the seam up the side with 2 nodes,
	# `faces` (0, 0) and `seam` true. So **no edge here is `closed`**: a rim is two open
	# halves, not one loop. `closed == true` is one of the three branches no fixture in this
	# repository reaches (the plan records the other two), so it is pinned at zero rather
	# than asserted to exist.
	#
	# The pair of counts is what catches the two flags read from each other's field: swap
	# them and this body reports one closed edge and no seam, so both `eq`s below fail. A
	# closed box would show nothing -- every edge of one is neither.
	var cyl := CadaclysmSolid.cylinder(5, 10)
	var mesh: CadaclysmSolidFemMesh = cyl.fem_mesh(0.05)
	if not ok(mesh != null, "kernel fem: " + Cadaclysm.last_error()):
		return
	var seams := 0
	var loops := 0
	for e in mesh.edges:
		if e["seam"]:
			seams += 1
			eq(e["faces"][0], e["faces"][1], "kernel fem: a seam edge bounds two different faces")
			eq(e["closed"], false, "kernel fem: the cylinder's seam is a closed loop")
		if e["closed"]:
			loops += 1
			eq(e["runs"].size(), 1, "kernel fem: a closed edge has more than one run")
			eq(e["ends"][1], FEM_NONE, "kernel fem: a closed edge's second end is not NONE")
	eq(seams, 1, "kernel fem: the cylinder has %d seam edges, not its one -- `seam` may be reading another field" % seams)
	eq(loops, 0, "kernel fem: %d edges of the cylinder report `closed`, where the analysis splits each rim in two -- `closed` may be reading another field" % loops)
	eq(mesh.edges.size(), 5, "kernel fem: the cylinder's 3 edges came back as %d, not the 5 the analysis splits them into" % mesh.edges.size())
	mesh.release()
	cyl.close()

# The assembly facts (spec §5), ported from the Node/LuaJIT/Rust suites and
# test_cadaclysm_blacksmith.py's `_shared_assembly()`: a named bolt and a coloured named
# plate, a bracket placing the plate once and the bolt twice, and a top assembly placing
# the bracket twice (mirrored the second time) and the bolt once more. Returns
# [bolt, plate, bracket, frame]; fact 1 (the placement names) is asserted here, since
# every other fact starts from this same tree.
func _shared_assembly() -> Array:
	var bolt := CadaclysmSolid.cylinder(1, 6).named("bolt")
	var plate := CadaclysmSolid.cuboid(20, 10, 2).named("plate").coloured([1.0, 0.5, 0.0])
	var bracket := CadaclysmAssembly.create("bracket")
	bracket.place(plate, XY)
	var bolt_name_1 := bracket.place(bolt, CadaclysmFrame.xy(Vector3(5, 5, 2)))
	var bolt_name_2 := bracket.place(bolt, CadaclysmFrame.xy(Vector3(15, 5, 2)))
	eq(bolt_name_1, "bolt", "bracket's own first bolt")
	eq(bolt_name_2, "bolt 2", "bracket's own second bolt")
	var frame := CadaclysmAssembly.create("frame")
	var mirrored := CadaclysmFrame.create([100, 0, 0], [0, 1, 0], [-1, 0, 0], [0, 0, 1])
	var left := frame.place(bracket, CadaclysmFrame.xy(Vector3.ZERO), "left")
	var right := frame.place(bracket, mirrored, "right")
	var root_bolt := frame.place(bolt, CadaclysmFrame.xy(Vector3(50, 50, 0)))
	eq(left, "left", "fact 1: left")
	eq(right, "right", "fact 1: right")
	eq(root_bolt, "bolt", "fact 1: the root bolt")
	return [bolt, plate, bracket, frame]

func test_an_assembly_writes_each_part_and_sub_assembly_once():
	var shared := _shared_assembly()
	var frame: CadaclysmAssembly = shared[3]
	var text := frame.step_text()
	# Fact 2: two breps (bolt, plate), four products (bracket, frame, bolt, plate), six
	# occurrences (left, its bolt, its bolt 2, right, its bolt, its bolt 2 -- the root
	# bolt is placed directly under frame, so it is the frame product's own NAUO too,
	# already counted among the six alongside frame's two bracket placements... spec §5
	# counts frame -> {left, right, bolt} and each bracket -> {plate, bolt, bolt 2}: 3 + 3).
	eq(text.count("=MANIFOLD_SOLID_BREP("), 2, "step_text() breps")
	eq(text.count("=PRODUCT("), 4, "step_text() products")
	eq(text.count("=NEXT_ASSEMBLY_USAGE_OCCURRENCE("), 6, "step_text() NAUOs")
	# Fact 3.
	ok(text.contains("'left'"), "step_text() is missing 'left'")
	ok(text.contains("'right'"), "step_text() is missing 'right'")
	ok(text.contains("'bolt 2'"), "step_text() is missing 'bolt 2'")

func test_an_assembly_reads_back_as_its_tree_at_its_frames():
	# Fact 11, structure only (world origins are Python's to check): the root named
	# "frame" with three children -- two "bracket" containers (the reader keys a
	# container by its placement, not by the product it shares, so "left" and "right"
	# come back as two distinct nodes) each holding one "plate" and two "bolt"s, plus one
	# more "bolt" directly under the root.
	var shared := _shared_assembly()
	var frame: CadaclysmAssembly = shared[3]
	var scene := frame.to_scene()
	if not ok(scene != null, "to_scene: " + Cadaclysm.last_error()):
		return
	var roots := scene.roots
	eq(roots.size(), 1)
	var root: CadaclysmNode = roots[0]
	eq(root.name, "frame")
	var children := root.children
	eq(children.size(), 3, "two bracket placements and the root bolt")
	var containers := []
	var root_bolts := []
	for c in children:
		if c.name == "bracket":
			containers.append(c)
		elif c.name == "bolt":
			root_bolts.append(c)
	eq(containers.size(), 2)
	eq(root_bolts.size(), 1)
	for container in containers:
		var names := []
		for c in container.children:
			names.append(c.name)
		names.sort()
		eq(names, ["bolt", "bolt", "plate"], "a read-back bracket holds one plate and two bolts")
	scene.close()

func test_a_late_placement_shows_wherever_the_assembly_is_placed():
	# Fact 4: one more bolt into the bracket, then a fresh count of 7 NAUOs -- placing
	# shares, not copies, so the bracket's growth shows up through both of `frame`'s
	# placements of it.
	var shared := _shared_assembly()
	var bolt: CadaclysmSolid = shared[0]
	var bracket: CadaclysmAssembly = shared[2]
	var frame: CadaclysmAssembly = shared[3]
	bracket.place(bolt, CadaclysmFrame.xy(Vector3(5, 15, 2)))
	eq(frame.step_text().count("=NEXT_ASSEMBLY_USAGE_OCCURRENCE("), 7)

func test_an_assembly_refuses_a_cycle_a_duplicate_a_mirror_and_emptiness():
	var shared := _shared_assembly()
	var bolt: CadaclysmSolid = shared[0]
	var bracket: CadaclysmAssembly = shared[2]
	var frame: CadaclysmAssembly = shared[3]
	# Fact 5: placing "frame" (which already places "bracket" as "left" and "right")
	# into "bracket" closes a cycle: bracket -> frame -> bracket.
	refuses(func(): return bracket.place(frame, XY), "bracket → frame → bracket")
	# Fact 6: an explicit name already taken is refused.
	refuses(func(): return frame.place(bracket, XY, "left"), "left")
	# Fact 7: a mirrored **raw** twelve-number frame -- not a CadaclysmFrame, which
	# refuses a left-handed triple itself, before `place` is ever called. A plain array
	# of numbers goes through `place`'s own `frame()` reader unchecked, so this is the
	# one way to drive a mirrored frame past GDScript and into the library's own
	# "right-handed and orthonormal" refusal.
	refuses(func(): return frame.place(bracket, [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, -1]), "right-handed and orthonormal")
	# Fact 8: an assembly that places nothing is refused at step_text().
	refuses(func(): return CadaclysmAssembly.create("x").step_text())
	# Fact 9: an outer assembly placing an empty sub-assembly is refused, naming it, even
	# though the empty one is not the root itself.
	var hollow := CadaclysmAssembly.create("hollow")
	var outer := CadaclysmAssembly.create("outer")
	outer.place(hollow, XY)
	refuses(func(): return outer.step_text(), "hollow")

func test_place_refuses_a_thing_that_is_neither_a_solid_nor_an_assembly():
	var top := CadaclysmAssembly.create("top")
	refuses(func(): return top.place("not a solid", XY), "expected a CadaclysmSolid or a CadaclysmAssembly")

func test_a_solids_name_rides_through_a_one_source_step_and_drops_at_two():
	# Fact 10: name rides through an operation with one source solid, is dropped by one
	# with two or more, and a fresh primitive has none -- Godot's `""` standing in for
	# Python's `None` (`CadaclysmSolid.closed` tells "no name" from "closed" apart).
	var bolt := CadaclysmSolid.cylinder(1, 6).named("bolt")
	eq(bolt.name, "bolt")
	eq(bolt.place(CadaclysmFrame.xy(Vector3(1, 2, 3))).name, "bolt", "place(...) keeps the name")
	eq(bolt.coloured([0.2, 0.2, 0.2]).name, "bolt", "coloured(...) keeps the name")
	var cube := CadaclysmSolid.cuboid(1, 1, 1)
	eq(bolt.join(cube).name, "", "join(...) has two sources, so the name is dropped")
	eq(cube.name, "", "a fresh cuboid has no name")
	refuses(func(): return cube.named(""), "name")

func test_a_material_and_an_outside_style_ride_operations_and_reach_step():
	var cube := CadaclysmSolid.cuboid(1, 1, 1)
	eq(cube.material, "", "a fresh cuboid has no material")
	var steel := cube.with_material("Steel").style("materials/steel.mtlx", "BrushedSteel")
	eq(steel.material, "Steel")
	eq(steel.style_location, "materials/steel.mtlx")
	eq(steel.style_identification, "BrushedSteel")
	var tool := cube.with_material("Oak").translate(0.5, 0.5, 0.5)
	var cut := steel.cut(tool)
	eq(cut.material, "Steel", "a cut is made of its target's material")
	eq(cut.style_identification, "BrushedSteel")
	eq(cube.style("", "BrushedSteel").style_location, "", "an empty location is left out")
	var text := steel.step_text()
	ok(text.contains("MATERIAL_DESIGNATION('Steel'"), "the material reaches STEP")
	ok(text.contains("EXTERNALLY_DEFINED_STYLE(IDENTIFIER('BrushedSteel')"), "the style reaches STEP")
	refuses(func(): return cube.with_material(" "), "blank")
	refuses(func(): return cube.style("", ""), "location or an identification")

func test_assembly_create_close_and_get_name():
	refuses(func(): return CadaclysmAssembly.create(""), "name")
	var top := CadaclysmAssembly.create("top")
	eq(top.name, "top")
	top.close()
	eq(top.name, "", "a closed assembly reads its name as \"\"")
	refuses(func(): return top.place(CadaclysmSolid.cuboid(1, 1, 1), XY), "closed")

# `CadaclysmAssembly.link`/`joint`, at parity with the Python reference's
# `_mechanism()` and its two mechanism tests -- see the Rust suite's `mechanisms()`
# for the same facts worked out, and this crate's own `blacksmith::tests` for the
# same build in test form.
func _mechanism_arm() -> Array:
	# Spec 2026-09-25 section 6's fixture. The plate is left unpainted, so the AP242
	# default fact 1 checks comes from the mechanism, not from paint.
	var bolt := CadaclysmSolid.cylinder(1, 6).named("bolt")
	var plate := CadaclysmSolid.cuboid(20, 10, 2).named("plate")
	var bracket := CadaclysmAssembly.create("bracket")
	bracket.place(plate, XY)
	bracket.place(bolt, CadaclysmFrame.xy(Vector3(5, 5, 2)))
	bracket.place(bolt, CadaclysmFrame.xy(Vector3(15, 5, 2)))
	ok(bracket.link("fixed", ["plate"]), "bracket.link fixed")
	ok(bracket.link("bolts", ["bolt", "bolt 2"]), "bracket.link bolts")
	ok(bracket.joint("screw", "fixed", "bolts"), "bracket.joint screw")
	var arm := CadaclysmAssembly.create("arm")
	arm.place(plate, XY, "base")
	arm.place(bracket, CadaclysmFrame.xy(Vector3(0, 0, 10)), "upper")
	arm.place(bolt, CadaclysmFrame.xy(Vector3(5, 5, 2)), "pin")
	ok(arm.link("ground", ["base"]), "arm.link ground")
	ok(arm.link("upper arm", ["upper", "pin"]), "arm.link upper arm")
	ok(arm.joint("shoulder", "ground", "upper arm"), "arm.joint shoulder")
	return [bracket, arm]

func test_a_mechanism_is_written_as_ap242_kinematic_topology():
	var shared := _mechanism_arm()
	var arm: CadaclysmAssembly = shared[1]
	# Fact 1: the default schema (no explicit schema) carries the kinematic entities.
	var text := arm.step_text()
	ok(text.contains("AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF"), "arm.step_text() is not AP242")
	eq(text.count("=KINEMATIC_LINK("), 4)
	eq(text.count("=RIGID_LINK_REPRESENTATION("), 6)
	eq(text.count("=CONTEXT_DEPENDENT_KINEMATIC_LINK_REPRESENTATION("), 6)
	eq(text.count("=KINEMATIC_JOINT("), 2)
	eq(text.count("=KINEMATIC_TOPOLOGY_STRUCTURE("), 2)
	# Fact 2: an explicit schema without kinematic entities is refused.
	refuses(func(): return arm.step_text("config_control_design"), "no kinematic entities")

func test_every_bad_link_or_joint_is_refused_and_changes_nothing():
	var shared := _mechanism_arm()
	var arm: CadaclysmAssembly = shared[1]
	var no_stamp := func(text: String) -> String:
		var lines := []
		for line in text.split("\n"):
			if not line.begins_with("FILE_NAME("):
				lines.append(line)
		return "\n".join(lines)
	# Fact 3: each of the eleven refusals raises with exactly its message, and
	# afterwards the STEP text (with `FILE_NAME(` lines stripped) is unchanged.
	var before: String = no_stamp.call(arm.step_text())
	var refusals := [
		[func(): return arm.link("", ["base"]), "link: a name cannot be empty"],
		[func(): return arm.link("ground", ["base"]), "link: assembly 'arm' already has a link named 'ground'"],
		[func(): return arm.link("free", []), "link: link 'free' names no placements"],
		[func(): return arm.link("free", ["base", "base"]), "link: link 'free' names placement 'base' twice"],
		[func(): return arm.link("free", ["bolt"]), "link: assembly 'arm' has no placement named 'bolt'"],
		[func(): return arm.link("free", ["pin"]), "link: placement 'pin' of assembly 'arm' is already in link 'upper arm'"],
		[func(): return arm.joint("", "ground", "upper arm"), "joint: a name cannot be empty"],
		[func(): return arm.joint("shoulder", "upper arm", "ground"), "joint: assembly 'arm' already has a joint named 'shoulder'"],
		[func(): return arm.joint("wrist", "ground", "hand"), "joint: assembly 'arm' has no link named 'hand'"],
		[func(): return arm.joint("wrist", "ground", "ground"), "joint: joint 'wrist' joins link 'ground' to itself"],
		[func(): return arm.joint("wrist", "ground", "upper arm"), "joint: assembly 'arm' already joins 'ground' to 'upper arm'"],
	]
	for pair in refusals:
		var message: String = refuses(pair[0])
		eq(message, pair[1], "refusal message")
	eq(no_stamp.call(arm.step_text()), before, "arm.step_text() changed across the eleven refused calls")
	# Fact 4: the reverse pair is a new joint.
	ok(arm.joint("back", "upper arm", "ground"), "the reverse pair should be accepted: " + Cadaclysm.last_error())

# Fact 5: read-back through the reader's links and joints, which come with the
# reader's kinematics ABI, branch claude/kinematic-abi (merged into this checkout).
func test_a_mechanism_reads_back_through_to_scene():
	var shared := _mechanism_arm()
	var arm: CadaclysmAssembly = shared[1]
	var scene := arm.to_scene()
	if not ok(scene != null, "to_scene: " + Cadaclysm.last_error()):
		return
	eq(scene.links.map(func(l): return l.name), ["fixed", "bolts", "ground", "upper arm"])
	eq(scene.links.map(func(l): return l.nodes.size()), [1, 2, 1, 2])
	eq(scene.joints.map(func(j): return [j.name, j.start.index, j.end.index]), [["screw", 0, 1], ["shoulder", 2, 3]])
	var kinematics_diagnostics := 0
	for d in scene.diagnostics:
		if String(d).begins_with("kinematics:"):
			kinematics_diagnostics += 1
	eq(kinematics_diagnostics, 0, "no kinematics: diagnostic")
	scene.close()

# `CadaclysmAssembly.pair`/`state`/`base`, at parity with the Python reference's
# `_paired()` and its tests -- see the Rust SDK's `blacksmith::tests::paired` for the
# same facts worked out, and the LuaJIT/Node suites for the same build in their own
# forms. Godot compares frames as `Transform3D` (single precision), so facts 2 and 3
# check origins and axes within 1e-4, not the Rust SDK's 1e-9.
func _paired_arm() -> Array:
	var shared := _mechanism_arm()
	var bracket: CadaclysmAssembly = shared[0]
	var arm: CadaclysmAssembly = shared[1]
	ok(bracket.pair("screw", "prismatic", CadaclysmFrame.xy(Vector3(1, 2, 3)), CadaclysmFrame.xy(Vector3(4, 2, 3)), [], NAN),
		"bracket.pair screw: " + Cadaclysm.last_error())
	ok(arm.pair("shoulder", "revolute", CadaclysmFrame.xy(Vector3(0, 0, 10)), null, [[-1.5, 1.5]], NAN),
		"arm.pair shoulder: " + Cadaclysm.last_error())
	ok(arm.state("reach", [["shoulder", PackedFloat64Array([0.5])]]), "arm.state reach: " + Cadaclysm.last_error())
	ok(arm.base("ground"), "arm.base ground: " + Cadaclysm.last_error())
	return shared

# Fact 1: `arm.step_text()` carries exactly the pair/state entity counts the Python
# reference's `_paired()` fixture gives.
func test_a_paired_mechanism_is_written_as_ap242_kinematic_pairs_and_states():
	var shared := _paired_arm()
	var arm: CadaclysmAssembly = shared[1]
	var text := arm.step_text()
	eq(text.count("=MECHANISM_REPRESENTATION("), 2)
	eq(text.count("=PAIR_REPRESENTATION_RELATIONSHIP("), 2)
	eq(text.count("REVOLUTE_PAIR_WITH_RANGE"), 1)
	eq(text.count("PRISMATIC_PAIR"), 1)
	eq(text.count("=KINEMATIC_PROPERTY_MECHANISM_REPRESENTATION("), 1)
	eq(text.count("=MECHANISM_STATE_REPRESENTATION("), 1)

# Facts 2, 3, 4, 5, 6 and 9: read back through `to_scene`.
func test_a_paired_mechanism_reads_back_through_to_scene():
	var shared := _paired_arm()
	var arm: CadaclysmAssembly = shared[1]
	var scene := arm.to_scene()
	if not ok(scene != null, "to_scene: " + Cadaclysm.last_error()):
		return

	# Fact 2: shoulder's pair is revolute, both world frames at (0, 0, 10) with z
	# (0, 0, 1), one freedom about z ranged [-1.5, 1.5].
	var shoulder: CadaclysmJoint
	for j in scene.joints:
		if j.name == "shoulder":
			shoulder = j
	ok(shoulder != null, "shoulder joint not found")
	var s_pair: CadaclysmPair = shoulder.pair
	eq(s_pair.kind, "revolute")
	for t in [s_pair.frame_start, s_pair.frame_end]:
		ok(v3near(t.origin, Vector3(0, 0, 10), 1e-4), "shoulder frame origin: " + str(t.origin))
		ok(v3near(t.basis.z, Vector3(0, 0, 1), 1e-4), "shoulder frame z: " + str(t.basis.z))
	var freedoms := s_pair.freedoms
	eq(freedoms.size(), 1)
	eq(freedoms[0].motion, "rotation")
	eq(freedoms[0].axis, "z")
	ok(absf(freedoms[0].lower - (-1.5)) < 1e-4, "shoulder lower")
	ok(absf(freedoms[0].upper - 1.5) < 1e-4, "shoulder upper")

	# Fact 3: screw's pair is prismatic with no ranges; world start (1, 2, 13), end
	# (4, 2, 13).
	var screw: CadaclysmJoint
	for j in scene.joints:
		if j.name == "screw":
			screw = j
	ok(screw != null, "screw joint not found")
	var sc_pair: CadaclysmPair = screw.pair
	eq(sc_pair.kind, "prismatic")
	for f in sc_pair.freedoms:
		ok(is_nan(f.lower) and is_nan(f.upper), "screw: expected an unbounded freedom")
	ok(v3near(sc_pair.frame_start.origin, Vector3(1, 2, 13), 1e-4), "screw frame_start origin")
	ok(v3near(sc_pair.frame_end.origin, Vector3(4, 2, 13), 1e-4), "screw frame_end origin")

	# Fact 4: the base is 'ground'; one state 'reach' with one row (shoulder, [0.5]).
	eq(scene.base.name, "ground")
	eq(scene.states.map(func(s): return s.name), ["reach"])
	var reach: CadaclysmState = scene.states[0]
	eq(reach.values.size(), 1)
	eq(reach.values[0].joint.name, "shoulder")
	ok(absf(reach.values[0].values[0] - 0.5) < 1e-9, "reach value")

	# Fact 5: pose_state(reach) carries the pin node's origin (5, 5, 2) to
	# (5cos0.5 - 5sin0.5, 5sin0.5 + 5cos0.5, 2) within 1e-4.
	var pose := scene.pose_state(reach, null)
	var upper_arm: CadaclysmLink
	for l in scene.links:
		if l.name == "upper arm":
			upper_arm = l
	var pin_node: CadaclysmNode
	for n in upper_arm.nodes:
		if v3near(n.transform.origin, Vector3(5, 5, 2), 1e-4):
			pin_node = n
	ok(pin_node != null, "pin node at (5, 5, 2) not found")
	var want := Vector3(5 * cos(0.5) - 5 * sin(0.5), 5 * sin(0.5) + 5 * cos(0.5), 2)
	var posed := pose.transform(pin_node)
	ok(v3near(posed.origin, want, 1e-4), "posed pin node: " + str(posed.origin))

	# Fact 6: pose([(screw, [3.0])]) leaves every node at rest (drawn at 3); pose at
	# 5.0 moves each 'bolts' node by (2, 0, 0).
	var pose3 := scene.pose([CadaclysmStateValue.create(screw, PackedFloat64Array([3.0]))], null)
	var pose5 := scene.pose([CadaclysmStateValue.create(screw, PackedFloat64Array([5.0]))], null)
	var bolts: CadaclysmLink
	for l in scene.links:
		if l.name == "bolts":
			bolts = l
	for n in bolts.nodes:
		var rest: Transform3D = n.transform
		var t3: Transform3D = pose3.transform(n)
		var t5: Transform3D = pose5.transform(n)
		ok(v3near(t3.origin, rest.origin, 1e-4), "pose at the rest value moved a node")
		ok(v3near(t5.origin, rest.origin + Vector3(2, 0, 0), 1e-4), "pose at 5.0")

	# Fact 9: no diagnostic names kinematics.
	var kinematics_diagnostics := 0
	for d in scene.diagnostics:
		if String(d).begins_with("kinematics:"):
			kinematics_diagnostics += 1
	eq(kinematics_diagnostics, 0, "no kinematics: diagnostic")
	scene.close()

# `CadaclysmAssembly.sequence`: written, read back, and one exact refusal.
func test_a_written_sequence_reads_back_and_a_bad_state_is_refused():
	var shared := _paired_arm()
	var arm: CadaclysmAssembly = shared[1]
	ok(arm.state("rest", [["shoulder", PackedFloat64Array([0.0])]]), "arm.state rest: " + Cadaclysm.last_error())
	ok(arm.sequence("swing", [["rest", 0.0, "linear"], ["reach", 1.0, "linear"]], true), "arm.sequence: " + Cadaclysm.last_error())
	refuses(func(): return arm.sequence("bad", [["rest", 0.0, "linear"], ["nowhere", 1.0, "linear"]]),
		"sequence: assembly 'arm' has no state named 'nowhere'")
	var scene := arm.to_scene()
	if not ok(scene != null, "to_scene: " + Cadaclysm.last_error()):
		return
	var sequences: Array = scene.sequences
	eq(sequences.size(), 1)
	var swing: CadaclysmSequence = sequences[0]
	eq(swing.name, "swing")
	eq(swing.closed, true)
	eq(swing.seconds_per_unit, 1.0)
	eq(swing.segments.map(func(s): return [s.state.name, s.t, s.interpolation]),
		[["rest", 0.0, "linear"], ["reach", 1.0, "linear"]])
	scene.close()

# Fact 7: each of the eight refusals fails with exactly its message, and afterwards the
# STEP text (with `FILE_NAME(` lines stripped) is unchanged -- the unpaired-"back" trick.
func test_every_bad_pair_state_or_base_call_is_refused_and_changes_nothing():
	var shared := _paired_arm()
	var arm: CadaclysmAssembly = shared[1]
	ok(arm.joint("back", "upper arm", "ground"), "joint back: " + Cadaclysm.last_error())
	var no_stamp := func(text: String) -> String:
		var lines := []
		for line in text.split("\n"):
			if not line.begins_with("FILE_NAME("):
				lines.append(line)
		return "\n".join(lines)
	var before: String = no_stamp.call(arm.step_text())
	var xy0 := CadaclysmFrame.xy(Vector3(0, 0, 0))
	var turned := CadaclysmFrame.at(Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
	var refusals := [
		[func(): return arm.pair("shoulder", "revolute", CadaclysmFrame.xy(Vector3(0, 0, 10)), null, [], NAN),
			"pair: joint 'shoulder' already has a pair"],
		[func(): return arm.pair("back", "orbital", xy0, null, [], NAN),
			"pair: 'orbital' is not a pair kind (revolute, prismatic, cylindrical, screw, gear, rack_and_pinion, spherical, " + \
			"spherical_with_pin, planar, universal, homokinetic, pin_slot, fully_constrained, unconstrained)"],
		[func(): return arm.pair("back", "screw", xy0, null, [], NAN), "pair: a screw needs a non-zero pitch"],
		[func(): return arm.pair("back", "revolute", xy0, null, [[-1.0, 1.0], [-1.0, 1.0]], NAN),
			"pair: 'revolute' has 1 freedoms, but 2 ranges were given"],
		[func(): return arm.pair("back", "revolute", xy0, null, [[1.0, -1.0]], NAN),
			"pair: range 0 of joint 'back' has lower >= upper"],
		[func(): return arm.pair("back", "prismatic", turned, xy0, [], NAN),
			"pair: joint 'back' is prismatic, but its end frame is turned 90° about -z, which prismatic (does not turn) cannot make"],
		[func(): return arm.state("overreach", [["shoulder", PackedFloat64Array([5.0])]]),
			"state: value 0 of joint 'shoulder' is outside its range"],
		[func(): return arm.base("upper arm"), "base: assembly 'arm' already has base 'ground'"],
	]
	for pair in refusals:
		var message: String = refuses(pair[0])
		eq(message, pair[1], "refusal message")
	eq(no_stamp.call(arm.step_text()), before, "arm.step_text() changed across the eight refused calls")

# Fact 8: a joint with no pair is refused only when `step_text()` is written, with
# exactly this message.
func test_a_joint_without_a_pair_is_refused_at_write_time():
	var shared := _paired_arm()
	var arm: CadaclysmAssembly = shared[1]
	ok(arm.joint("back", "upper arm", "ground"), "joint back: " + Cadaclysm.last_error())
	refuses(func(): return arm.step_text(),
		"assembly_step: assembly 'arm': joint 'back' has no pair; a mechanism with pairs needs one on every joint (AP242)")

# Fact 9's `pair_freedom_count` half.
func test_pair_freedom_count_reports_known_and_unknown_kinds():
	eq(CadaclysmBlacksmith.pair_freedom_count("spherical"), 3)
	eq(CadaclysmBlacksmith.pair_freedom_count("revolute"), 1)
	eq(CadaclysmBlacksmith.pair_freedom_count("fully_constrained"), 0)
	eq(CadaclysmBlacksmith.pair_freedom_count("not_a_kind"), 0)

# Controller ruling, fact 10: a one-sided range survives the round trip. An
# implementation that always sent has_lower/has_upper as true would pass every other
# fact but fail this one.
func test_a_one_sided_pair_range_survives_the_round_trip():
	var plate := CadaclysmSolid.cuboid(20, 10, 2)
	var bolt := CadaclysmSolid.cylinder(1, 6)
	var hinge := CadaclysmAssembly.create("hinge")
	hinge.place(plate, CadaclysmFrame.xy(Vector3(0, 0, 0)), "base")
	hinge.place(bolt, CadaclysmFrame.xy(Vector3(0, 0, 2)), "arm")
	ok(hinge.link("base", ["base"]), "hinge.link base: " + Cadaclysm.last_error())
	ok(hinge.link("arm", ["arm"]), "hinge.link arm: " + Cadaclysm.last_error())
	ok(hinge.joint("j", "base", "arm"), "hinge.joint j: " + Cadaclysm.last_error())
	ok(hinge.pair("j", "revolute", CadaclysmFrame.xy(Vector3(0, 0, 0)), null, [[null, 1.0]], NAN),
		"hinge.pair j: " + Cadaclysm.last_error())
	var scene := hinge.to_scene()
	if not ok(scene != null, "to_scene: " + Cadaclysm.last_error()):
		return
	var j: CadaclysmJoint
	for joint in scene.joints:
		if joint.name == "j":
			j = joint
	ok(j != null, "joint j not found")
	var freedoms := j.pair.freedoms
	eq(freedoms.size(), 1)
	ok(is_nan(freedoms[0].lower), "freedom 0 should have no lower limit")
	ok(absf(freedoms[0].upper - 1.0) < 1e-9, "freedom 0 upper")
	scene.close()
# Drives plan 4's round trip, at parity with the Python reference's `_geared()`: a pinion
# turning on `drive` meshes, by the gear pair `mesh` (radii 10 and 20, ratio -0.5, bevel
# 0.25, helical 0.125), with a wheel turning on `driven` about (30, 0); the wheel's part
# sits 5 off its axis, at (35, 0, 2). The two are different parts: AP242 refuses a pair
# between two placements of one.
func _geared(mesh := true) -> CadaclysmAssembly:
	var gears := CadaclysmAssembly.create("gears")
	gears.place(CadaclysmSolid.cuboid(40, 10, 2).named("plate"), CadaclysmFrame.xy(Vector3(0, 0, 0)), "frame")
	gears.place(CadaclysmSolid.cylinder(1, 6).named("pin"), CadaclysmFrame.xy(Vector3(0, 0, 2)), "pinion")
	gears.place(CadaclysmSolid.cylinder(2, 4).named("hub"), CadaclysmFrame.xy(Vector3(35, 0, 2)), "wheel")
	ok(gears.link("base", ["frame"]), Cadaclysm.last_error())
	ok(gears.link("driver", ["pinion"]), Cadaclysm.last_error())
	ok(gears.link("follower", ["wheel"]), Cadaclysm.last_error())
	ok(gears.joint("drive", "base", "driver"), Cadaclysm.last_error())
	ok(gears.joint("driven", "base", "follower"), Cadaclysm.last_error())
	ok(gears.joint("mesh", "driver", "follower"), Cadaclysm.last_error())
	ok(gears.pair("drive", "revolute", CadaclysmFrame.xy(Vector3(0, 0, 2)), null, [], NAN), Cadaclysm.last_error())
	ok(gears.pair("driven", "revolute", CadaclysmFrame.xy(Vector3(30, 0, 2)), null, [], NAN), Cadaclysm.last_error())
	if mesh:
		ok(gears.pair_with("mesh", "gear", CadaclysmFrame.xy(Vector3(0, 0, 2)), null, [],
			PackedFloat64Array([10, 20, -0.5, 0.25, 0.125])), Cadaclysm.last_error())
	return gears

func test_a_gear_pair_round_trips_and_poses_from_its_driver():
	var scene := _geared().to_scene()
	if not ok(scene != null, "to_scene: " + Cadaclysm.last_error()):
		return
	var joints := {}
	for j in scene.joints:
		joints[j.name] = j
	var mesh: CadaclysmPair = joints["mesh"].pair
	eq([mesh.kind, mesh.kind_name], ["other", "gear"])
	ok(all_near(mesh.parameters, PackedFloat64Array([10, 20, -0.5, 0.25, 0.125])), "mesh parameters: " + str(mesh.parameters))
	var drive_pair: CadaclysmPair = joints["drive"].pair
	eq(drive_pair.kind_name, "revolute")
	eq(drive_pair.parameters.size(), 0)

	# the driver alone turns the wheel by ratio x 0.4 about (30, 0): nothing to report
	var pose := scene.pose([CadaclysmStateValue.create(joints["drive"], PackedFloat64Array([0.4]))], null)
	eq(pose.diagnostics.size(), 0)
	eq(pose.unsolved.size(), 0)
	var wheel: CadaclysmNode = scene.links[2].nodes[0]
	ok(v3near(pose.transform(wheel).origin, Vector3(30 + 5 * cos(-0.2), 5 * sin(-0.2), 2), 1e-9),
		"wheel origin: " + str(pose.transform(wheel).origin))

	# both sides given, against the law: one diagnostic, in the kernel's words
	pose = scene.pose([
		CadaclysmStateValue.create(joints["drive"], PackedFloat64Array([0.4])),
		CadaclysmStateValue.create(joints["driven"], PackedFloat64Array([0.4])),
	], null)
	eq(pose.diagnostics.size(), 1)
	ok(pose.diagnostics[0].begins_with("coupling 'mesh': both 'drive' and 'driven' are given and disagree by"),
		str(pose.diagnostics))
	scene.close()

func test_pair_with_refuses_a_wrong_parameter_count():
	var gears := _geared(false)
	var message := refuses(func(): return gears.pair_with("mesh", "gear", CadaclysmFrame.xy(Vector3(0, 0, 0)), null, [],
		PackedFloat64Array([10, 20])), "pair: a gear takes 3 or 5 parameters, not 2")
	eq(message, "pair: a gear takes 3 or 5 parameters, not 2")
	# unchanged: it takes one now
	ok(gears.pair_with("mesh", "gear", CadaclysmFrame.xy(Vector3(0, 0, 0)), null, [],
		PackedFloat64Array([10, 20, -0.5])), Cadaclysm.last_error())

# `CadaclysmAssembly.pose`, at parity with the Python reference's posed tests and the
# Rust SDK's `posed_*` tests, compared by STEP text (stamp stripped). NOT RUN locally:
# there is no Godot binary on the authoring machine.
func _posed_no_stamp(a: CadaclysmAssembly) -> String:
	var lines := []
	for line in a.step_text().split("\n"):
		if not line.begins_with("FILE_NAME("):
			lines.append(line)
	return "\n".join(lines)

# Python's `_posed_frame()`: two copies of a bracket whose bolt turns on `turn` (revolute
# about z through (10, 5, 2)), placed as `left` and `right/rear`.
func _posed_frame() -> CadaclysmAssembly:
	var bracket := CadaclysmAssembly.create("bracket")
	bracket.place(CadaclysmSolid.cuboid(20, 10, 2).named("plate"), XY)
	bracket.place(CadaclysmSolid.cuboid(1, 1, 6).named("bolt"), CadaclysmFrame.xy(Vector3(5, 5, 2)))
	ok(bracket.link("fixed", ["plate"]), Cadaclysm.last_error())
	ok(bracket.link("bolts", ["bolt"]), Cadaclysm.last_error())
	ok(bracket.joint("turn", "fixed", "bolts"), Cadaclysm.last_error())
	ok(bracket.pair("turn", "revolute", CadaclysmFrame.xy(Vector3(10, 5, 2)), null, [], NAN), Cadaclysm.last_error())
	var frame := CadaclysmAssembly.create("frame")
	frame.place(bracket, XY, "left")
	frame.place(bracket, CadaclysmFrame.xy(Vector3(100, 0, 0)), "right/rear")
	return frame

func test_posed_moves_the_shoulder():
	var arm: CadaclysmAssembly = _paired_arm()[1]
	var before := _posed_no_stamp(arm)
	var posed: CadaclysmAssembly = arm.pose({"shoulder": 0.5})
	if not ok(posed != null, "posed: " + Cadaclysm.last_error()):
		return
	eq(posed.name, "arm")
	ok(_posed_no_stamp(posed) != before, "the posed copy differs from the rest")
	eq(_posed_no_stamp(arm), before, "the original is unchanged")
	# rows as an array of pairs, a list value, and no rows at all
	eq(_posed_no_stamp(arm.pose([["shoulder", [0.5]]])), _posed_no_stamp(posed))
	eq(_posed_no_stamp(arm.pose({})), before)

func test_posed_refuses_an_ambiguous_name_and_takes_a_path_with_a_slash():
	var frame := _posed_frame()
	var before := _posed_no_stamp(frame)
	refuses(func(): return frame.pose({"turn": 0.3}),
		"posed: 'turn' names 2 joints: left/turn, right\\/rear/turn; give one by its path")
	var posed: CadaclysmAssembly = frame.pose({"right\\/rear/turn": 0.3})
	if not ok(posed != null, "posed: " + Cadaclysm.last_error()):
		return
	eq(posed.name, "frame")
	ok(_posed_no_stamp(posed) != before, "posed by path differs from the rest")
	# an array of names is escaped and joined
	eq(_posed_no_stamp(frame.pose({["right/rear", "turn"]: 0.3})), _posed_no_stamp(posed))
	eq(_posed_no_stamp(frame.pose({"right\\/rear/turn": 0.0})), before)
	eq(_posed_no_stamp(frame), before)

func test_posed_takes_a_state_and_a_ground_and_refuses_with_the_kernels_words():
	var arm: CadaclysmAssembly = _paired_arm()[1]
	var before := _posed_no_stamp(arm)
	eq(_posed_no_stamp(arm.pose({}, "reach")), _posed_no_stamp(arm.pose({"shoulder": [0.5]})))
	var held: CadaclysmAssembly = arm.pose({"shoulder": 0.5}, "", "upper arm")
	ok(_posed_no_stamp(held) != _posed_no_stamp(arm.pose({"shoulder": 0.5})), "the ground link changes the pose")
	eq(refuses(func(): return arm.pose({"shoulder": 2.0})), "posed: value 0 of joint 'shoulder' is 2, outside its range")
	eq(refuses(func(): return arm.pose({}, "fold")), "posed: assembly 'arm' has no state named 'fold'")
	eq(_posed_no_stamp(arm), before)

func test_posed_refuses_a_disagreeing_coupling():
	var gears := _geared()
	var before := _posed_no_stamp(gears)
	var posed: CadaclysmAssembly = gears.pose({"drive": 0.4})
	if ok(posed != null, "posed drive alone: " + Cadaclysm.last_error()):
		eq(posed.name, "gears")
	refuses(func(): return gears.pose({"drive": 0.4, "driven": 0.4}),
		"posed: assembly 'gears': coupling 'mesh': both 'drive' and 'driven' are given and disagree by")
	eq(_posed_no_stamp(gears), before)

# ---- an assembly's swept clash (swept clash plan 3c) --------------------------------------
# Python's `_rig` (test_cadaclysm_blacksmith.py): a `base` plate on link `ground`; an `arm`,
# cuboid(3, 0.2, 0.2) from the hinge out along x, on link `arm`, turning on `hinge`
# (revolute about z through the origin); a `carriage` far out on `slide` (cylindrical, two
# values); and two cubes in no link, held fixed: `chord` below the hinge, which the chord
# between the arm's end poses crosses and its arc never does, and `circle` on the arm's
# circle at 90 degrees.

func _rig(hand: CadaclysmAssembly = null) -> CadaclysmAssembly:
	var rig := CadaclysmAssembly.create("rig")
	rig.place(CadaclysmSolid.cuboid(1, 1, 0.4), at(0, 0, -1), "base")
	if hand == null:
		rig.place(CadaclysmSolid.cuboid(3, 0.2, 0.2), at(1.5), "arm")
	else:
		rig.place(hand, at(1.5), "hand")
	rig.place(CadaclysmSolid.cuboid(0.4, 0.4, 0.4), at(0, -1.2), "chord")
	rig.place(CadaclysmSolid.cuboid(0.4, 0.4, 0.4), at(0, 1.5), "circle")
	rig.place(CadaclysmSolid.cuboid(0.4, 0.4, 0.4), at(20), "carriage")
	ok(rig.link("ground", ["base"]), Cadaclysm.last_error())
	ok(rig.link("arm", ["arm" if hand == null else "hand"]), Cadaclysm.last_error())
	ok(rig.link("carriage", ["carriage"]), Cadaclysm.last_error())
	for spec in [["hinge", "arm", "revolute"], ["slide", "carriage", "cylindrical"]]:
		ok(rig.joint(spec[0], "ground", spec[1]), Cadaclysm.last_error())
		ok(rig.pair(spec[0], spec[2], at(0), null, [], NAN), Cadaclysm.last_error())
	ok(rig.base("ground"), Cadaclysm.last_error())
	return rig

# A `tip` cube on link `body`, and a `nub` well above it on `nubs`, turning on `turn`.
func _hand() -> CadaclysmAssembly:
	var hand := CadaclysmAssembly.create("hand")
	hand.place(CadaclysmSolid.cuboid(0.4, 0.4, 0.4), at(0), "tip")
	hand.place(CadaclysmSolid.cuboid(0.2, 0.2, 0.2), at(0, 0, 2), "nub")
	ok(hand.link("body", ["tip"]), Cadaclysm.last_error())
	ok(hand.link("nubs", ["nub"]), Cadaclysm.last_error())
	ok(hand.joint("turn", "body", "nubs"), Cadaclysm.last_error())
	ok(hand.pair("turn", "revolute", at(0), null, [], NAN), Cadaclysm.last_error())
	return hand

# The hinge at 0, 90 and 180 degrees, the carriage sliding 0, 0.5, 1 unturned.
func _swing() -> Array:
	return [{"hinge": 0.0, "slide": [0.0, 0.0]}, {"hinge": PI / 2, "slide": [0.5, 0.0]}, {"hinge": PI, "slide": [1.0, 0.0]}]

# The time the arm's leading face (y = 0.1 in its own frame) is `gap` from the circle
# cube's corner (0.2, 1.3), the first point it meets, in the first segment.
func _circle_time(gap: float) -> float:
	var r := sqrt(1.3 * 1.3 + 0.2 * 0.2)
	var phi := atan2(0.2, 1.3)
	return (acos((0.1 + gap) / r) - phi) / (PI / 2)

# A sweep's rows as [a, b, first_time], or the refusal's text.
func _swept_triples(rows) -> Variant:
	if not rows is Array:
		return "refused: " + Cadaclysm.last_error()
	return rows.map(func(r): return [r.a, r.b, r.first_time])

# A sweep's rows as [name of a, name of b], by `parts()`, or the refusal's text.
func _swept_names(names: PackedStringArray, rows) -> Variant:
	if not rows is Array:
		return "refused: " + Cadaclysm.last_error()
	return rows.map(func(r): return [names[r.a], names[r.b]])

func test_assembly_parts_are_listed_depth_first_and_escaped():
	var sub := CadaclysmAssembly.create("pair")
	sub.place(CadaclysmSolid.cuboid(1, 1, 1), at(0), "x")
	sub.place(CadaclysmSolid.cuboid(1, 1, 1), at(2), "y")
	var top := CadaclysmAssembly.create("top")
	top.place(CadaclysmSolid.cuboid(1, 1, 1), at(0, 5), "p")
	top.place(sub, at(0), "a/b")
	top.place(CadaclysmSolid.cuboid(1, 1, 1), at(0, 9), "q")
	eq(top.parts(), PackedStringArray(["p", "a\\/b/x", "a\\/b/y", "q"]))
	eq(CadaclysmAssembly.create("empty").parts(), PackedStringArray())
	top.close()
	eq(refuses(func(): return top.parts()), "assembly: closed")

# Python's test_assembly_mass_properties_by_the_parallel_axis_theorem: two 2 mm cubes, "a" at
# the origin in steel, "b" 10 along x at the default 2.7.
func test_assembly_mass_properties_by_the_parallel_axis_theorem():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var pair := CadaclysmAssembly.create("pair")
	pair.place(cube, at(0), "a")
	pair.place(cube, at(10), "b")
	var m := pair.mass_properties_with({"a": 7.85}, 2.7)
	near(m.mass, 8 * (7.85 + 2.7), 1e-9 * 84.4, "mass")
	var cx := 10 * 2.7 / (7.85 + 2.7)
	near(m.centroid[0], cx, 1e-9 * cx, "centroid x")
	eq(m.parts.size(), 2)
	eq(m.parts[0].path, "a")
	near(m.parts[0].density, 7.85, 1e-12, "a's density")
	ok(m.principal_moments[0] <= m.principal_moments[1] and m.principal_moments[1] <= m.principal_moments[2])
	eq(refuses(func(): return pair.mass_properties_with({"c": 1}), "'c' names no placement or part").begins_with("assembly_mass: "), true)
	eq(pair.mass_properties_with({"c": 1}), {})
	near(pair.mass_properties().mass, 16, 1e-9 * 16, "every part at 1")

# Python's test_units_convert_evaluate_format_and_list.
func test_units_convert_evaluate_format_and_list():
	near(CadaclysmUnits.convert(1, "in", "mm"), 25.4, 1e-12)
	refuses(func(): return CadaclysmUnits.convert(1, "mm^2", "in"), "convert: `mm^2` is an area, `in` a length")
	ok(is_nan(CadaclysmUnits.convert(1, "mm^2", "in")))
	near(CadaclysmUnits.evaluate("1 in + 3 mm", "mm"), 28.4, 1e-12)
	eq(CadaclysmUnits.format(12.7, "mm", 2), "12.70 mm")
	var rows: Array = CadaclysmUnits.list()
	var names := []
	for row in rows:
		names.append(row.name)
	ok(names.size() >= 7, "at least 7 units: %s" % [names])
	eq(names.slice(0, 7), ["mm", "cm", "m", "in", "ft", "deg", "rad"])
	for want in ["kg", "s", "N"]:
		ok(names.has(want), "%s among the units: %s" % [want, names])

# Python's test_units_mass_time_and_quantities (the parts with no Quantity arithmetic).
func test_units_mass_time_and_quantities():
	near(CadaclysmUnits.convert(1, "kg", "g"), 1000, 1e-12)
	near(CadaclysmUnits.convert(1, "N*m", "J"), 1, 1e-12)
	eq(CadaclysmUnits.simplify("mm*mm/s"), "mm^2/s")
	eq(CadaclysmUnits.simplify("(N*m)/(N)"), "m")
	refused(func(): return CadaclysmUnits.simplify("bogus"), "simplify: ")
	var q = CadaclysmUnits.parse("3 N*m/m")
	if ok(q != null, "parse: " + Cadaclysm.last_error()):
		eq([q.value, q.unit], [3.0, "N"])
	q = CadaclysmUnits.parse("1 in + 3 mm")
	if ok(q != null, "parse: " + Cadaclysm.last_error()):
		near(q.value, 28.4, 1e-12)
		eq(q.unit, "mm")
	refused(func(): return CadaclysmUnits.parse("w + 1"), "parse: ")

# Python's test_nurbs_curve_recognize_and_reduce_degree.
func test_nurbs_curve_recognize_and_reduce_degree():
	var h := sqrt(0.5)
	var arc := CadaclysmNurbsCurve.create([[2, 0, 0], [2, 2, 0], [0, 2, 0]], 2, PackedFloat64Array([1, h, 1]))
	var r = arc.recognize(1e-9)
	if ok(r != null, "recognize: " + Cadaclysm.last_error()):
		eq(r.kind, "arc")
		near(r.radius, 2, 1e-9)
		near(r.normal[2], 1, 1e-9)
		near(r.angles[1] - r.angles[0], PI / 2, 1e-9)
		ok(r.plane != null and is_equal_approx(absf(r.plane.normal[2]), 1.0), "the arc's plane: %s" % [r.plane])
	var line := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 0, 0], [2, 0, 0], [3, 0, 0]], 3)
	r = line.recognize(1e-9)
	if ok(r != null, "recognize: " + Cadaclysm.last_error()):
		eq(r.kind, "line")
		near(r.radius, 3, 1e-9)
	var free := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 2, 0], [2, -1, 1], [3, 0, 0]], 3)
	r = free.recognize(1e-6)
	if ok(r != null, "recognize: " + Cadaclysm.last_error()):
		eq([r.kind, r.deviation, r.plane], ["none", null, null])
	var cubic := CadaclysmNurbsCurve.create([[0, 0, 0], [2.0 / 3, 4.0 / 3, 0], [5.0 / 3, 4.0 / 3, 1.0 / 3], [3, 0, 1]], 3)
	var q := cubic.reduce_degree(2, 1e-9)
	if ok(q != null, "reduce_degree: " + Cadaclysm.last_error()):
		eq(q.degree, 2)
		ok(q.fit_error != null and q.fit_error < 1e-9, "fit_error %s" % [q.fit_error])
	refused(func(): return cubic.reduce_degree(3, 1e-9), "nurbs_curve_reduce_degree: ")

# Python's test_nurbs_surface_reduce_degree_and_curve_end_condition.
func test_nurbs_surface_reduce_degree_and_curve_end_condition():
	var net := [[0, 0, 0], [0, 1, 0], [1, 0, 1], [1, 1, 1], [2, 0, 0], [2, 1, 0]]
	var s := CadaclysmNurbsSurface.create(net, Vector2i(3, 2), 2, 1)
	var e := s.elevate("u")
	var r := e.reduce_degree("u", 2, 1e-9)
	if ok(r != null, "reduce_degree: " + Cadaclysm.last_error()):
		eq([r.degree_u(), r.degree_v()], [2, 1])
		ok(r.fit_error != null and r.fit_error < 1e-9, "fit_error %s" % [r.fit_error])
		ok(all_near(r.raw_point_at(0.3, 0.6), s.raw_point_at(0.3, 0.6), 1e-9), str(r.raw_point_at(0.3, 0.6)))
	var flat := s.reduce_degree("u", 1, 0.05)
	if ok(flat != null, "reduce_degree: " + Cadaclysm.last_error()):
		var n: Vector2i = flat.counts()
		ok(flat.degree_u() == 1 and n.x > 2 and n.y == 2, "degree %d counts %s" % [flat.degree_u(), n])
		ok(flat.fit_error != null and flat.fit_error <= 0.05, "fit_error %s" % [flat.fit_error])
	refused(func(): return e.reduce_degree("u", 3, 1e-9), "nurbs_surface_reduce_degree: ")
	var rational := CadaclysmNurbsSurface.create(net, Vector2i(3, 2), 2, 1, PackedFloat64Array([1, 1, 2, 2, 1, 1]))
	var m := refuses(func(): return rational.reduce_degree("u", 1, 0.1), "nurbs_surface_reduce_degree: ")
	ok(m.begins_with("nurbs_surface_reduce_degree: ") and m.contains("rational"), m)
	var cubic := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 1, 0], [2, 1, 0], [3, 0, 0]], 3)
	var lo: float = cubic.domain[0]
	var hi: float = cubic.domain[1]
	var p := cubic.set_end_condition(true, [0, -1, 0])
	if ok(p != null, "set_end_condition: " + Cadaclysm.last_error()):
		eq(p.control_points.size(), 12)
		ok(all_near(p.point(lo), [0, -1, 0], 1e-12), str(p.point(lo)))
		eq(p.control_points.slice(3), cubic.control_points.slice(3))
	var c := cubic.set_end_condition(false, Vector3(3, 0, 1), PackedFloat64Array([0, 0, 1]), PackedFloat64Array([0, 1, 0]))
	if ok(c != null, "set_end_condition: " + Cadaclysm.last_error()):
		eq(c.control_points.size(), 18)
		ok(all_near(c.point(hi), [3, 0, 1], 1e-12), str(c.point(hi)))
		ok(all_near(c.point(lo), [0, 0, 0], 1e-12), str(c.point(lo)))
		near(c.curvature(hi).kappa, 1, 1e-9)
	var segment := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 0, 0]], 1)
	refused(func(): return segment.set_end_condition(true, [0, 0, 0], PackedFloat64Array([1, 0, 0]), PackedFloat64Array([0, 1, 0])),
		"nurbs_curve_set_end_condition: ")
	refused_as(func(): return cubic.set_end_condition(true, [0, 0, 0], PackedFloat64Array(), PackedFloat64Array([0, 1, 0])),
		"nurbs_curve_set_end_condition: a curvature needs a tangent")

# Python's test_points_projected_onto_solids_and_meshes.
func test_points_projected_onto_solids_and_meshes():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var hits = CadaclysmBlacksmith.project_points_to_solids([cube], [[0, 0, 10], [5, 5, 10]], [0, 0, -1])
	if ok(hits != null and hits.size() == 2, "project_points_to_solids: %s %s" % [hits, Cadaclysm.last_error()]):
		eq([hits[0].index, hits[1].index], [0, 0])
		near(hits[0].t, 9, 1e-9)
		near(hits[0].point[2], 1, 1e-9)
		near(hits[1].t, 11, 1e-9)
		near(hits[1].point[2], -1, 1e-9)
	refused(func(): return CadaclysmBlacksmith.project_points_to_solids([cube], [[0, 0, 10]], [0, 0, 0]), "project_points_to_solids: ")
	var square := CadaclysmTriangleMesh.create([[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0]], [[0, 1, 2], [0, 2, 3]])
	hits = CadaclysmBlacksmith.project_points_to_meshes([square], [[0.25, 0.5, 5]], [0, 0, 1])
	if ok(hits != null and hits.size() == 1, "project_points_to_meshes: %s %s" % [hits, Cadaclysm.last_error()]):
		eq(hits[0].target, 0)
		near(hits[0].t, -5, 1e-9)

# Python's test_mesh_sample_points_and_profile_hatch_lines.
func test_mesh_sample_points_and_profile_hatch_lines():
	var square := CadaclysmTriangleMesh.create([[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0]], [[0, 1, 2], [0, 2, 3]])
	var pts = square.sample_points(50, 7)
	if ok(pts != null and pts.size() == 50, "sample_points: " + Cadaclysm.last_error()):
		eq(pts, square.sample_points(50, 7))
		for p in pts:
			ok(p.point[0] >= 0 and p.point[0] <= 1 and p.point[1] >= 0 and p.point[1] <= 1 and p.triangle in [0, 1], "sample %s" % [p])
	var rect := CadaclysmProfile.rect(10, 10)
	var lines = rect.hatch_lines("ANSI31")
	ok(lines != null and lines.size() > 3, "hatch_lines: %s %s" % [lines, Cadaclysm.last_error()])
	refused(func(): return rect.hatch_lines("NOPE"), "profile_hatch_lines: ")

# Catches the values flattened joint-major (the hinge would read the carriage's values and
# never reach the circle cube), the chord swept, and rows that do not index `parts()`.
func test_assembly_swept_clash_sweeps_the_arc_not_the_chord():
	var rig := _rig()
	var names := rig.parts()
	eq(names, PackedStringArray(["base", "arm", "chord", "circle", "carriage"]))
	var rows = rig.swept_clash(_swing(), 0.0, SWEPT_TOL)
	if not eq(_swept_names(names, rows), [["arm", "circle"]]):
		return
	var r: CadaclysmSweptClash = rows[0]
	var first: CadaclysmClash = r.first
	eq([first.a, first.b], [r.a, r.b])
	var within := _circle_time(SWEPT_TOL)
	var meets := _circle_time(0.0)
	ok(within - 1e-9 <= r.first_time and r.first_time <= meets + 1e-9, "%s not in [%s, %s]" % [r.first_time, within, meets])
	# rows as [joint, values] arrays, a joint key as an array of names and a number as a
	# one-value array read the same
	var as_rows := _swing().map(func(k): return [[["hinge"], [k["hinge"]]], ["slide", k["slide"]]])
	eq(_swept_triples(rig.swept_clash(as_rows, 0.0, SWEPT_TOL)), [[r.a, r.b, r.first_time]])

# The arm starts at 1.5 rad, already through the circle cube: penetrating at time 0, and the
# overlap rebuilt from the first row lies inside the arm's box turned 1.5 about z.
func test_assembly_swept_clash_first_is_at_the_posed_frames():
	var rig := _rig()
	var rows = rig.swept_clash([{"hinge": 1.5, "slide": [0.0, 0.0]}, {"hinge": PI, "slide": [0.0, 0.0]}], 0.0, SWEPT_TOL)
	if not eq(_swept_triples(rows), [[1, 3, 0.0]]):
		return
	var shared: CadaclysmSolid = rows[0].first.solid()
	if not ok(shared != null, "solid refused: " + Cadaclysm.last_error()):
		return
	var got := shared.bounds_box(SWEPT_TOL)
	var co := cos(1.5)
	var si := sin(1.5)
	var want := CadaclysmSolid.cuboid(3, 0.2, 0.2).translate(1.5, 0, 0).bounds_box(SWEPT_TOL).moved([0, 0, 0, co, si, 0, -si, co, 0, 0, 0, 1])
	for k in 3:
		ok(want.lo[k] - 1e-6 <= got.lo[k] and got.hi[k] <= want.hi[k] + 1e-6, "%s not inside %s" % [got, want])
	ok(got.lo.y >= 1.3 - 4 * SWEPT_TOL and got.hi.y <= 1.7 + 4 * SWEPT_TOL and got.hi.x > got.lo.x, str(got))

# A pin on the arm's link inside a bore on the ground link, the hinge joining them; catches
# `joined` dropped on its way to the SDK.
func test_assembly_swept_clash_tests_joined_links_only_when_asked():
	var pinned := CadaclysmAssembly.create("pinned")
	pinned.place(CadaclysmSolid.cuboid(0.6, 0.6, 0.6), at(0), "bore")
	pinned.place(CadaclysmSolid.cuboid(0.2, 0.2, 0.2), at(0), "pin")
	ok(pinned.link("ground", ["bore"]), Cadaclysm.last_error())
	ok(pinned.link("arm", ["pin"]), Cadaclysm.last_error())
	ok(pinned.joint("hinge", "ground", "arm"), Cadaclysm.last_error())
	ok(pinned.pair("hinge", "revolute", at(0), null, [], NAN), Cadaclysm.last_error())
	var keys := [{"hinge": 0.0}, {"hinge": 1.0}]
	eq(_swept_triples(pinned.swept_clash(keys, 0.0, SWEPT_TOL)), [])
	eq(_swept_triples(pinned.swept_clash(keys, 0.0, SWEPT_TOL, 1e-3, 100000, PackedInt32Array(), "", true)), [[0, 1, 0.0]])
	eq(_swept_triples(pinned.swept_clash(keys, 0.0, SWEPT_TOL, 1e-3, 100000, PackedInt32Array([0, 1]), "", true)), [])

func test_assembly_swept_clash_a_sub_assembly_rides_its_placements_link():
	var rig := _rig(_hand())
	var names := rig.parts()
	eq(names, PackedStringArray(["base", "hand/tip", "hand/nub", "chord", "circle", "carriage"]))
	eq(_swept_names(names, rig.swept_clash(_swing(), 0.0, SWEPT_TOL)), [["hand/tip", "circle"]])

# The SDK's own refusals (keyframes naming other joints, a joint given twice, a value count
# that changes), Godot's (a keyframe not in `pose`'s shape, a malformed `allowed`, a
# negative `max_steps`, a closed assembly), then the kernel's, passed on.
func test_assembly_swept_clash_refuses_in_the_kernels_words():
	var rig := _rig(_hand())
	var two := [{"hinge": 0.0}, {"hinge": 1.0}]
	var sweep := func(keyframes: Array): return rig.swept_clash(keyframes, 0.0, SWEPT_TOL)
	eq(refuses(sweep.bind([{"hinge": 0.0, "slide": [0, 0]}, {"hinge": 1.0, "slide": [0, 0]}, {"hinge": 2.0}])),
		"swept_clash: joint 'slide' is in keyframe 0 and not in keyframe 2")
	eq(refuses(sweep.bind([{"hinge": 0.0}, {"hinge": 1.0, "slide": [0, 0]}])),
		"swept_clash: joint 'slide' is in keyframe 1 and not in keyframe 0")
	eq(refuses(sweep.bind([{"hinge": 0.0}, [["hinge", 1.0], ["hinge", 2.0]]])), "swept_clash: joint 'hinge' is given twice")
	eq(refuses(sweep.bind([{"slide": [0, 0]}, {"slide": [1]}])),
		"swept_clash: joint 'slide' has 2 values in keyframe 0 and 1 in keyframe 1")
	# Godot's own
	eq(refuses(sweep.bind([{"hinge": 0.0}, 5])),
		"swept_clash: keyframe 1: expected a Dictionary or an array of [joint, values] rows, not 5")
	eq(refuses(func(): return rig.swept_clash(two, 0.0, SWEPT_TOL, 1e-3, 100000, PackedInt32Array([0, 1, 2]))),
		"swept_clash: allowed is 3 numbers, not pairs")
	eq(refuses(func(): return rig.swept_clash(two, 0.0, SWEPT_TOL, 1e-3, 100000, PackedInt32Array([0, -1]))),
		"swept_clash: allowed pair (0, -1) is not two indices")
	eq(refuses(func(): return rig.swept_clash(two, 0.0, SWEPT_TOL, 1e-3, -1)), "swept_clash: max_steps -1 is not a count")
	# the kernel's own
	eq(refuses(sweep.bind([{["hand", "turn"]: 0.0}, {["hand", "turn"]: 1.0}])),
		"swept_clash: joint 'hand/turn' is in a sub-assembly; a sweep moves this assembly's own joints")
	eq(refuses(sweep.bind([{"elbow": 0.0}, {"elbow": 1.0}])), "swept_clash: no joint named 'elbow' in assembly 'rig' or under it")
	eq(refuses(sweep.bind([{"hinge": [0.0, 0.0]}, {"hinge": [1.0, 1.0]}])), "swept_clash: joint 'hinge' takes 1 values, but 2 were given")
	var once = rig.swept_clash(two.slice(0, 1), 0.0, SWEPT_TOL)
	ok(typeof(once) == TYPE_NIL, "one keyframe returned %s, not null" % [once])
	eq(Cadaclysm.last_error(), "swept_clash: 1 poses, at least 2 are needed")
	refused(func(): return rig.swept_clash(two, 0.0, SWEPT_TOL, 0.0), "swept_clash: resolution 0")
	eq(refuses(func(): return rig.swept_clash(two, 0.0, SWEPT_TOL, 1e-3, 0)), "swept_clash: max_steps must be at least 1")
	eq(refuses(func(): return rig.swept_clash(two, 0.0, SWEPT_TOL, 1e-3, 100000, PackedInt32Array([9, 0]))),
		"swept_clash: allowed pair (9, 0) names a part out of range")
	eq(refuses(func(): return rig.swept_clash(two, 0.0, SWEPT_TOL, 1e-3, 100000, PackedInt32Array(), "wheel")),
		"swept_clash: assembly 'rig' has no link named 'wheel'")
	eq(_swept_triples(rig.swept_clash(two, 0.0, SWEPT_TOL)), [])
	rig.close()
	eq(refuses(sweep.bind(two)), "assembly: closed")

# ---- CAM: to_arcs, offset, section, Tool, Stock, Job ------------------------------------
# The Rust wrapper's own suite (crates/cadaclysm-capi/examples/rust/src/blacksmith.rs,
# `mod tests`, from `profile_offset_grows_and_shrinks_a_rectangle` on -- itself the shared
# recipe the CAM plan gives every wrapper) ported to GDScript with the same numbers, plus
# the spec's own hand-driven four verbs fixture (Go's `74b9553ec`, Rust's
# `the_four_verbs_by_hand_gives_two_programs_with_the_specs_own_numbers`).

# `p` extruded by 1 and read back through `bounds`: `[xmin, xmax, ymin, ymax]`, as the
# other wrappers' own smoke fixtures measure a profile's footprint.
func cam_footprint(p: CadaclysmProfile) -> Array:
	var solid := CadaclysmSolid.extrude(p, XY, 1)
	var b: AABB = solid.bounds
	return [b.position.x, b.position.x + b.size.x, b.position.y, b.position.y + b.size.y]

func assert_cam_footprint(p: CadaclysmProfile, expected: Array, tolerance: float, message := ""):
	var got := cam_footprint(p)
	for i in 4:
		near(got[i], expected[i], tolerance, "%s footprint[%d]" % [message, i])

# A 40x30x10 block on z=0 with a 20x10 pocket 8 deep: four corners a 6 mm end mill misses.
func cam_pocketed_block() -> CadaclysmSolid:
	var block := CadaclysmSolid.cuboid(40, 30, 10).translate(0, 0, 5)
	var pocket := CadaclysmSolid.cuboid(20, 10, 8).translate(0, 0, 6)
	return block.cut(pocket)

func test_profile_offset_grows_and_shrinks_a_rectangle():
	var rect := CadaclysmProfile.rect(20, 10)
	var grown := rect.offset(2, 0.01)
	eq(grown.size(), 1)
	assert_cam_footprint(grown[0], [-12, 12, -7, 7], 1e-3, "grown")
	var shrunk := rect.offset(-2, 0.01)
	eq(shrunk.size(), 1)
	assert_cam_footprint(shrunk[0], [-8, 8, -3, 3], 1e-3, "shrunk")
	var eaten := rect.offset(-6, 0.01)
	eq(eaten.size(), 0)
	refuses(func(): return rect.offset(NAN, 0.01), "profile_offset: distance must be finite")

func test_profile_to_arcs_fits_a_spline_within_tolerance():
	var spline := CadaclysmProfile.spline([[0, 0], [10, 0], [10, 10], [0, 10]], 3, PackedFloat64Array(), true)
	var fitted := spline.to_arcs(0.01)
	assert_cam_footprint(fitted, cam_footprint(spline), 0.011, "fitted")
	refuses(func(): return spline.to_arcs(-1.0), "profile_to_arcs: tolerance must be positive and finite")

# the profile toolkit: every figure is worked out by hand in the spec
func toolkit_area(p: CadaclysmProfile) -> float:
	return p.area_properties().area

# A straight-sided profile's side count (one Bezier, 16 numbers, a side).
func toolkit_sides(p: CadaclysmProfile) -> int:
	return p.beziers().size() / 16

func test_profile_toolkit_union_difference_and_regions_are_exact():
	var a := CadaclysmProfile.rect(10, 10)
	var b := a.translate(5, 5)
	var u := a.union(b)
	eq(u.size(), 1)
	near(toolkit_area(u[0]), 175, 1e-6, "union")
	var d := a.difference(b)
	eq(d.size(), 1)
	near(toolkit_area(d[0]), 75, 1e-6, "difference")
	var ring := CadaclysmProfile.circle(5).difference(CadaclysmProfile.circle(2))
	eq(ring.size(), 1)
	near(toolkit_area(ring[0]), 21 * PI, 21 * PI * 1e-9, "ring")
	var areas := []
	for r in CadaclysmProfile.regions([a, b]):
		areas.append(toolkit_area(r))
	areas.sort()
	ok(all_near(areas, [25, 75, 75], 1e-6), "regions %s" % [areas])

func test_profile_toolkit_contains_relationship_and_deviation():
	var sq := CadaclysmProfile.rect(10, 10)
	eq([sq.contains([0, 0]), sq.contains(Vector2(5, 0)), sq.contains([6, 0])], ["inside", "on", "outside"])
	eq(sq.relationship(sq.translate(20, 0)), "disjoint")
	eq(sq.relationship(sq.translate(10, 0)), "touching")
	eq(sq.relationship(sq.translate(5, 0)), "overlapping")
	eq(CadaclysmProfile.circle(2).relationship(sq), "a_inside_b")
	eq(sq.relationship(CadaclysmProfile.circle(2)), "b_inside_a")
	eq(sq.relationship(CadaclysmProfile.rect(10, 10)), "equal")
	var d := CadaclysmProfile.circle(5).deviation(CadaclysmProfile.circle(6), 1e-6)
	near(d.max_distance, 1, 1e-6, "max")
	near(d.min_distance, 1, 1e-6, "min")
	d = sq.deviation(CadaclysmProfile.circle(5), 1e-6)
	near(d.max_distance, 5 * sqrt(2) - 5, 1e-6, "max")
	near(d.min_distance, 0, 1e-6, "min")
	near(hypot(d.max_a), 5 * sqrt(2), 1e-5, "the farthest point is a corner")
	eq(sq.contains([NAN, 0]), "")
	refuses_as(func(): return sq.contains([NAN, 0]), "profile_contains: ")

# bezier_segments: one segment index a Bezier, a split segment repeating its index.
func test_profile_bezier_segments_number_each_bezier():
	var rect := CadaclysmProfile.rect(6, 2)
	var rs := rect.bezier_segments()
	eq(rs, PackedInt32Array([0, 1, 2, 3]), "a rectangle's four sides")
	eq(rs.size(), rect.beziers().size() / 16)
	var circle := CadaclysmProfile.circle(3)
	var cs := circle.bezier_segments()
	eq(cs.size(), circle.beziers().size() / 16, "a circle: one index a Bezier")
	ok(cs.size() > 1 and cs[1] == cs[0], "a circle is one segment in several Beziers: its index repeats")

func test_profile_toolkit_offset_corner_and_end_styles():
	var sq := CadaclysmProfile.rect(10, 10)
	var areas := {}
	for c in ["sharp", "chamfer", "round", "smooth"]:
		var out := sq.offset(1, 1e-3, c)
		eq(out.size(), 1, c)
		areas[c] = toolkit_area(out[0])
	near(areas["sharp"], 144, 144 * 1e-6, "sharp")
	near(areas["chamfer"], 142, 142 * 1e-6, "chamfer")
	near(areas["round"], 140 + PI, (140 + PI) * 1e-4, "round")
	near(areas["smooth"], 144 - 4.0 / 6.0, 144 * 1e-6, "smooth")
	var line := CadaclysmProfile.polyline([[0, 0], [10, 0]])
	var flat := line.offset_open(1, 1e-3, "round", "flat")
	eq(flat.size(), 1)
	near(toolkit_area(flat[0]), 20, 20 * 1e-6, "flat ends")
	eq(line.offset_open(1, 1e-3).size(), 1, "the one-sided offset")
	refuses_as(func(): return sq.offset(1, 0.01, "mitre"), "offset: corner must be one of 'round', 'sharp', 'smooth', 'chamfer', not 'mitre'")
	eq(sq.offset(1, 0.01, "mitre").size(), 0)
	refuses_as(func(): return line.offset_open(1, 0.01, "round", "square"), "offset_open: end must be one of")

func test_profile_toolkit_polyline_tools():
	var zig := CadaclysmProfile.polyline([[0, 0], [1, 0.001], [2, 0], [3, 0.001], [4, 0], [4, 4], [0, 4]], true)
	eq(toolkit_sides(zig.reduce_segments(0.01)), 4)
	eq(toolkit_sides(zig.reduce_segments(0.0001)), 7, "a tolerance under the wiggle keeps every vertex")
	var colinear := CadaclysmProfile.polyline([[0, 0], [2, 0], [4, 0], [4, 4], [0, 4]], true)
	eq(toolkit_sides(colinear.merge_colinear(1e-9)), 4)
	ok(colinear.is_convex(), "convex")
	ok(not colinear.is_convex(true), "not strictly convex")
	ok(not CadaclysmProfile.polygon([[0, 0], [4, 0], [4, 4], [2, 1], [0, 4]]).is_convex(), "a dent")
	eq(CadaclysmProfile.rect(10, 10).break_at_kinks(0.1).size(), 4)
	eq(CadaclysmProfile.circle(3).break_at_kinks(0.1).size(), 1)
	var gap := CadaclysmProfile.polyline([[0, 0], [4, 0], [4, 4], [0, 4], [0, 0.0005]])
	near(toolkit_area(gap.make_closed(0.001)), 16, 0.01, "closed")
	refuses_as(func(): return gap.make_closed(1e-5), "profile_make_closed: the ends are 0.0005 apart")
	var seamed := CadaclysmProfile.rect(10, 10).with_seam([0, -5])
	var start := seamed.beziers()
	ok(all_near([start[0], start[1]], [0, -5], 1e-9), "the seam %s" % [start.slice(0, 2)])
	near(toolkit_area(seamed), 100, 1e-6, "seamed")
	eq(toolkit_sides(seamed), 5)

func test_solid_section_cuts_a_cuboid():
	var cuboid := CadaclysmSolid.cuboid(20, 10, 5)
	var middle := cuboid.section(0, 0.05)
	eq(middle.size(), 1)
	assert_cam_footprint(middle[0], [-10, 10, -5, 5], 1e-3, "middle")
	var miss := cuboid.section(50, 0.05)
	eq(miss.size(), 0)
	refuses(func(): return cuboid.section(2.5, 0.05),
		"solid_section: a face lies in the plane -- section a little above or below it")

func test_a_pocketed_block_reports_four_corners_a_six_mm_end_mill_misses():
	var block := cam_pocketed_block()
	var end_mill := CadaclysmTool.flat(1, 6, 20, 800, 200, 12000)
	var stock := CadaclysmStock.around(block, 2)
	var job := CadaclysmJob.create(stock, 30)
	var report := job.machine(block, end_mill)
	if not ok(report != null, "machine: " + Cadaclysm.last_error()):
		return
	eq(report.items.size(), 4)
	eq(report.text.split("\n").size(), 4)
	eq(str(report), report.text)
	for item in report.items:
		eq(item.kind, "corner")
		ok(item.size > 0)
		ok(item.region.size() > 0)
		ok(item.reason != "")
	var ops := job.operations()
	ok(ops.size() > 0)
	for op in ops:
		ok(op.kind != "")
		eq(op.tool, 1)
		ok(op.params.size() > 0)

	# A drill as the end mill is refused, and leaves the job as it was.
	var drill := CadaclysmTool.drill(2, 5, 30, 150, 3000)
	var fresh_stock := CadaclysmStock.around(block, 2)
	var fresh := CadaclysmJob.create(fresh_stock, 30)
	var message := refuses(func(): return fresh.machine(block, drill))
	ok(message.contains("end mill must not be a drill"), message)
	eq(fresh.operations().size(), 0)

func test_a_report_item_carries_its_z_range():
	var block := cam_pocketed_block()
	var end_mill := CadaclysmTool.flat(1, 6, 20, 800, 200, 12000)
	var job := CadaclysmJob.create(CadaclysmStock.around(block, 2), 30)
	var report := job.machine(block, end_mill)
	if not ok(report != null, "machine: " + Cadaclysm.last_error()):
		return
	eq(report.items.size(), 4)
	for item in report.items:
		near(item.top, 10.0, 1e-6, "top")
		near(item.bottom, 2.0, 1e-6, "bottom")

func test_two_end_mills_leave_the_corners_to_the_smaller_one():
	var block := cam_pocketed_block()
	var t1 := CadaclysmTool.flat(1, 6, 20, 800, 200, 12000)
	var t2 := CadaclysmTool.flat(2, 2.0, 20.0, 800.0, 200.0, 12000.0)
	var job := CadaclysmJob.create(CadaclysmStock.around(block, 2), 30)
	var report := job.machine_with_end_mills(block, [t1, t2], [])
	if not ok(report != null, "machine_with_end_mills: " + Cadaclysm.last_error()):
		return
	eq(report.items.size(), 4)
	for item in report.items:
		ok(item.reason.contains("T2 (2 mm)"), item.reason)
		near(item.top, 10.0, 1e-6, "top")
		near(item.bottom, 2.0, 1e-6, "bottom")
	var pocketed_with_t2 := false
	for op in job.operations():
		if op.kind == "pocket" and op.tool == 2:
			pocketed_with_t2 = true
	ok(pocketed_with_t2, "a pocket with tool 2")

func test_corner_relief_notches_the_corners_the_small_end_mill_cannot_reach():
	var block := cam_pocketed_block()
	var t1 := CadaclysmTool.flat(1, 6.0, 20.0, 800.0, 200.0, 12000.0)
	var t2 := CadaclysmTool.flat(2, 2.0, 20.0, 800.0, 200.0, 12000.0)
	var job := CadaclysmJob.create(CadaclysmStock.around(block, 2), 30)
	var report := job.machine_with_end_mills(block, [t1, t2], [], NAN, NAN, 0.3, NAN, true)
	if not ok(report != null, "machine_with_end_mills: " + Cadaclysm.last_error()):
		return
	eq(report.items.size(), 4)
	for item in report.items:
		eq(item.kind, "relief")
		ok(item.reason.begins_with("corner relieved by T2 (2 mm): a notch 0.293 mm into the walls"), item.reason)
	near(report.items[0].size, 1.0 - sqrt(0.5), 1e-6, "size")

func test_corner_relief_off_leaves_the_corners_reported_as_corners():
	var block := cam_pocketed_block()
	var t1 := CadaclysmTool.flat(1, 6.0, 20.0, 800.0, 200.0, 12000.0)
	var t2 := CadaclysmTool.flat(2, 2.0, 20.0, 800.0, 200.0, 12000.0)
	var job := CadaclysmJob.create(CadaclysmStock.around(block, 2), 30)
	var report := job.machine_with_end_mills(block, [t1, t2], [], NAN, NAN, 0.3, NAN, false)
	if not ok(report != null, "machine_with_end_mills: " + Cadaclysm.last_error()):
		return
	eq(report.items.size(), 4)
	for item in report.items:
		eq(item.kind, "corner")

func test_an_empty_end_mill_list_is_refused():
	var block := cam_pocketed_block()
	var job := CadaclysmJob.create(CadaclysmStock.around(block, 2), 30)
	var before := job.operations().size()
	refuses(func(): return job.machine_with_end_mills(block, [], []),
		"machine: at least one end mill is needed")
	eq(job.operations().size(), before)

func test_the_plate_is_machined_cleanly_by_one_end_mill_and_one_drill():
	var plate_outline := CadaclysmProfile.rect(80, 50).round(6)
	var part := CadaclysmSolid.extrude(plate_outline, XY, 12)
	var pocket_outline := CadaclysmProfile.rect(40, 24).round(4).with_hole(CadaclysmProfile.circle(5))
	var pocket_solid := CadaclysmSolid.extrude(pocket_outline, CadaclysmFrame.xy(Vector3(0, 0, 7)), 5)
	part = part.cut(pocket_solid)
	for xy in [[-32, -17], [-32, 17], [32, -17], [32, 17]]:
		var bore := CadaclysmSolid.cylinder(3, 12).translate(xy[0], xy[1], 0)
		part = part.cut(bore)

	var end_mill := CadaclysmTool.flat(1, 6, 20, 800, 200, 12000)
	var drill := CadaclysmTool.drill(2, 6, 30, 150, 3000)
	var stock := CadaclysmStock.around(part, 3)
	var job := CadaclysmJob.create(stock, 25, 1.0, 0.01, "plate")
	var report := job.machine_with_drills(part, end_mill, [drill])
	if not ok(report != null, "machine_with_drills: " + Cadaclysm.last_error()):
		return
	eq(report.is_empty, true)
	eq(report.text, "nothing left uncut")

	var ops := job.operations()
	ok(ops.size() > 0)
	eq(ops[0].kind, "face")
	var has_pocket := false
	for op in ops:
		if op.kind == "pocket":
			has_pocket = true
	ok(has_pocket, "a pocket operation")
	var last: CadaclysmOperation = ops[ops.size() - 1]
	eq(last.kind, "drill")
	eq(last.params.get("points"), 4.0)
	ok(last.params.has("peck") and last.params["peck"] == null, "no peck")

	var programs := job.gcode()
	eq(programs.size(), 2)
	for p in programs:
		ok(p.tool >= 1)
		ok(p.name != "")
		ok(p.text != "")

	var dir := tmp("plate-camotics")
	DirAccess.make_dir_recursive_absolute(dir)
	var written := job.write_camotics(dir.path_join("plate.camotics"))
	ok(written.size() > 0)
	ok(String(written[written.size() - 1]).ends_with("plate.camotics"))
	for w in written:
		ok(FileAccess.file_exists(w), "%s was not written" % w)

func test_the_four_verbs_by_hand_give_two_programs_with_the_specs_own_numbers():
	var outline := CadaclysmProfile.rect(60, 40).round(5)
	var part := CadaclysmSolid.extrude(outline, XY, 20)
	var end := CadaclysmTool.flat(1, 6, 20, 800, 200, 12000)
	var drill := CadaclysmTool.drill(2, 5, 30, 150, 3000)
	var stock := CadaclysmStock.around(part, 2)
	var job := CadaclysmJob.create(stock, 30)

	ok(job.face(end, 20, 3, 1), "face: " + Cadaclysm.last_error())
	ok(job.contour(end, outline, 20, 0, "outside", 2, true, false), "contour: " + Cadaclysm.last_error())
	var levels := part.section(15, 0.05)
	if not ok(levels.size() > 0, "job: section(15) is empty"):
		return
	ok(job.pocket(end, levels[0], 20, 10, 2.4, 2), "pocket: " + Cadaclysm.last_error())
	ok(job.drill(drill, [[10, 10], [40, 10]], 20, -1, 3), "drill: " + Cadaclysm.last_error())

	var programs := job.gcode()
	eq(programs.size(), 2)
	eq(programs[0].tool, 1)
	eq(programs[0].name, "job-T1")
	ok(programs[0].text.begins_with("(cadaclysm: job-T1, T1 flat D6)\n"), programs[0].text)
	eq(programs[1].tool, 2)
	eq(programs[1].name, "job-T2")
	ok(programs[1].text.begins_with("(cadaclysm: job-T2, T2 drill D5)\n"), programs[1].text)

	var ops := job.operations()
	var kinds := ops.map(func(o): return o.kind)
	eq(kinds, ["face", "contour", "pocket", "drill"])
	# `job_side`'s mapping: "outside" is the library's own 0.
	eq(ops[1].params.get("side"), 0.0)
	var drill_op: CadaclysmOperation = ops[3]
	eq(drill_op.params.get("peck"), 3.0)
	eq(drill_op.params.get("points"), 2.0)

	# A bad `side` is refused before the library is asked, and leaves the job unchanged.
	var before := job.operations().size()
	var bad_side := refuses(func(): return job.contour(end, outline, 20, 0, "left", 2, true, false))
	eq(bad_side, "side must be 'outside', 'inside' or 'on'")
	eq(job.operations().size(), before)

	# A peck-less drill reads back as no peck at all through `drill` directly, not only
	# through `machine` (the plate fixture above covers that path).
	var no_peck_job := CadaclysmJob.create(stock, 30)
	ok(no_peck_job.drill(drill, [[0, 0]], 20, -1, NAN), "no-peck drill: " + Cadaclysm.last_error())
	var no_peck_ops := no_peck_job.operations()
	ok(no_peck_ops[0].params.has("peck") and no_peck_ops[0].params["peck"] == null, "no peck")

# A 90-degree V bevelling a hole's rim: width 1, tip offset 0.5 put the tip at
# 10 - 1 / tan 45 - 0.5 = 8.5 and the centre on the circle of 8 - 0.5.
func test_a_chamfer_runs_the_vbit_at_its_hand_worked_depth_and_offset():
	var vbit := CadaclysmTool.vbit(4, 6, PI / 2, 10, 500, 100, 18000)
	var rim := CadaclysmProfile.circle(8)
	var job := CadaclysmJob.create(CadaclysmStock.box_([-15, -10, 0], [15, 10, 10]), 30)
	ok(job.chamfer(vbit, rim, 10, 1, 0.5, "inside", 2), "chamfer: " + Cadaclysm.last_error())
	var ops := job.operations()
	eq(ops.size(), 1)
	eq(ops[0].kind, "chamfer")
	ok(absf(float(ops[0].params.get("bottom")) - 8.5) < 1e-12, "bottom %s" % ops[0].params.get("bottom"))
	var text: String = job.gcode()[0].text
	ok(text.contains("\nX7.5 Y0\n") and text.contains("Z8.5"), text)
	eq(refuses(func(): return job.chamfer(CadaclysmTool.flat(1, 6, 20, 800, 200, 12000), rim, 10, 1)), "chamfer: a chamfer needs a V-bit")
	eq(refuses(func(): return job.chamfer(vbit, rim, 10, 1, 0, "on")), "side must be 'outside' or 'inside'")
	eq(job.operations().size(), 1)

# Speeds and feeds by rpm = Vc 1000 / (PI D) and F = rpm fz z, capped; a pocket in
# aluminium and two drilled holes timed per operation, the drill's time by its
# hand-counted moves.
func test_a_cutting_table_feeds_tools_and_a_job_is_timed_per_operation():
	var near := func(got: float, want: float) -> bool: return absf(got - want) <= 1e-6 * maxf(1.0, absf(want))
	var table := CadaclysmCuttingTable.create()
	ok(near.call(table.rpm("aluminium", "carbide", 6), 300 * 1000 / (PI * 6)), "rpm %s" % table.rpm("aluminium", "carbide", 6))
	ok(near.call(table.feed("aluminium", "carbide", 6, 2, 12000), 1200), "feed")
	ok(near.call(table.feed("aluminium", "carbide", 6, 2, 12000, 900), 900), "feed capped")
	refuses(func(): return table.rpm("aluminium", "cobalt", 6), 'tool material must be "hss" or "carbide"')
	refuses(func(): return table.rpm("unobtainium", "hss", 6), "no cutting data for unobtainium")
	refuses(func(): return CadaclysmCuttingTable.create(false).rpm("aluminium", "hss", 6))
	ok(is_nan(table.rpm("aluminium", "cobalt", 6)), "a refused rpm is NAN")
	ok(table.set("aluminium", "hss", 90, 0.04), "set: " + Cadaclysm.last_error())
	var rpm := 90 * 1000 / (PI * 5)
	ok(near.call(table.rpm("aluminium", "hss", 5), rpm), "set rpm")

	var end_mill := table.tool(CadaclysmTool.flat(1, 6, 20, 1, 1, 1), "aluminium", "carbide", 2, 12000)
	var drill := table.tool(CadaclysmTool.drill(2, 5, 30, 1, 1), "aluminium", "hss", 2)
	ok(end_mill != null and drill != null, "tools: " + Cadaclysm.last_error())
	var job := CadaclysmJob.create(CadaclysmStock.box_([-20, -15, 0], [20, 15, 20]), 30)
	ok(job.pocket(end_mill, CadaclysmProfile.rect(20, 10), 20, 15, 2.4, 2), "pocket: " + Cadaclysm.last_error())
	ok(job.drill(drill, [[-15, -10], [15, -10]], 20, 8), "drill: " + Cadaclysm.last_error())
	var t := job.machining_time(3000, NAN, NAN, 30)
	ok(t != null, "machining_time: " + Cadaclysm.last_error())
	var ops := t.operations
	eq(ops.size(), 2)
	eq([ops[0].kind, ops[0].tool, ops[1].kind, ops[1].tool], ["pocket", 1, "drill", 2])
	eq(t.tool_changes, 1)
	var pocket: CadaclysmOperationTime = ops[0]
	var hole: CadaclysmOperationTime = ops[1]
	ok(near.call(pocket.figure("rpm"), 12000) and near.call(pocket.figures["feed"], 1200), str(pocket.figures))
	var feed := rpm * 0.04 * 2
	ok(near.call(hole.figure("feed"), feed), "drill feed %s" % hole.figure("feed"))
	ok(near.call(hole.figure("cutting_length"), 26) and near.call(hole.figure("rapid_length"), 74), str(hole.figures))
	ok(near.call(hole.figure("seconds"), 26 / feed * 60 + 74.0 / 3000 * 60 + 30 + 2), "drill seconds %s" % hole.figure("seconds"))
	ok(near.call(t.total, pocket.figure("seconds") + hole.figure("seconds")), "total %s" % t.total)
	eq(hole.figures.keys(), ["diameter", "rpm", "feed", "plunge", "cutting_length", "rapid_length",
		"cutting_seconds", "rapid_seconds", "change_seconds", "seconds"])
	var lines := str(t).strip_edges(false, true).split("\n")
	ok(lines[lines.size() - 1].ends_with("(1 tool change)") and t.sheet.contains("pocket"), t.sheet)
	var slower := job.machining_time(3000, NAN, NAN, 30, 500)
	ok(slower != null and slower.total > t.total, "acceleration")
	refuses(func(): return job.machining_time(0), "rapid rate must be positive")

# A negative tool number is clamped to 0, as every other wrapper does, and refused in the
# library's own words: the ones it gives 0 (not "flat: number: -1 is not an index" from here).
func test_a_negative_tool_number_is_refused_in_the_librarys_words():
	var at_zero := refuses(func(): return CadaclysmTool.flat(0, 6, 20, 800, 200, 12000), "number must be at least 1")
	eq(at_zero, "tool: number must be at least 1")
	eq(refuses(func(): return CadaclysmTool.flat(-1, 6, 20, 800, 200, 12000)), at_zero)
	eq(refuses(func(): return CadaclysmTool.ball(-1, 6, 20, 800, 200, 12000)), at_zero)
	eq(refuses(func(): return CadaclysmTool.drill(-1, 6, 30, 150, 3000)), at_zero)

func test_a_closed_job_refuses_every_later_call():
	var part := CadaclysmSolid.cuboid(20, 10, 5)
	var end_mill := CadaclysmTool.flat(1, 6, 20, 800, 200, 12000)
	var stock := CadaclysmStock.around(part, 2)
	var job := CadaclysmJob.create(stock, 30)
	eq(job.closed, false)
	job.close()
	eq(job.closed, true)
	refuses(func(): return job.face(end_mill, 0, 3, 1), "job: closed")
	refuses(func(): return job.contour(end_mill, CadaclysmProfile.rect(10, 10), 0, -5, "outside", 1, true, false), "job: closed")
	refuses(func(): return job.pocket(end_mill, CadaclysmProfile.rect(10, 10), 0, -5, 2, 1), "job: closed")
	refuses(func(): return job.drill(CadaclysmTool.drill(2, 5, 30, 150, 3000), [[0, 0]], 0, -5), "job: closed")
	refuses(func(): return job.machine(part, end_mill), "job: closed")
	refuses(func(): return job.operations(), "job: closed")
	refuses(func(): return job.gcode(), "job: closed")
	refuses(func(): return job.write_camotics(tmp("closed.camotics")), "job: closed")
	job.close()   # idempotent

# Oriented box, lengths, containment and closest: the Python suite's section of that name,
# trimmed to what proves the marshalling.
func test_the_oriented_box_of_a_turned_cuboid():
	var turned := CadaclysmSolid.cuboid(2, 3, 4).rotate([0, 0, 0], [0, 0, 1], deg_to_rad(30))
	var box := turned.oriented_box(1e-9)
	ok(box != null, Cadaclysm.last_error())
	var half := Array(box.raw_half)
	half.sort()
	for i in 3:
		var want: float = [1.0, 1.5, 2.0][i]
		ok(half[i] >= want - 1e-9 and half[i] <= want + 1e-3, "half[%d] = %s" % [i, half[i]])
	for c in box.raw_centre:
		near(c, 0.0, 1e-3, "centre")
	var raw := box.raw_axes
	eq(raw.size(), 9)
	for i in 3:
		for j in 3:
			var dot := 0.0
			for k in 3:
				dot += raw[i * 3 + k] * raw[j * 3 + k]
			near(dot, 1.0 if i == j else 0.0, 1e-9, "axes[%d].axes[%d]" % [i, j])
	# the Vector3 spellings are the same numbers, as floats
	eq(box.axes.size(), 3)
	for i in 3:
		ok(v3near(box.axes[i], Vector3(raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2]), 1e-5), "axes[%d]" % i)
	ok(v3near(box.half, Vector3(box.raw_half[0], box.raw_half[1], box.raw_half[2]), 1e-5), "half")
	ok(v3near(box.centre, Vector3(box.raw_centre[0], box.raw_centre[1], box.raw_centre[2]), 1e-5), "centre")

func test_the_oriented_box_defaults_and_refusals():
	var cyl := CadaclysmSolid.cylinder(1, 2)
	var by_default := cyl.oriented_box(0)
	var negative := cyl.oriented_box(-1)
	var explicit := cyl.oriented_box(1e-5)
	ok(by_default != null and negative != null and explicit != null, Cadaclysm.last_error())
	eq(by_default.raw_centre, explicit.raw_centre)
	eq(by_default.raw_axes, explicit.raw_axes)
	eq(by_default.raw_half, explicit.raw_half)
	eq(negative.raw_centre, explicit.raw_centre)
	eq(negative.raw_axes, explicit.raw_axes)
	eq(negative.raw_half, explicit.raw_half)
	eq(cyl.oriented_box().raw_half, explicit.raw_half, "the default argument")
	for h in explicit.raw_half:
		near(h, 1.0 + 1e-9 * sqrt(12.0), 1e-12, "the exact half, grown by a billionth of the diagonal")
	for accuracy in [1e-4, 1e-7]:
		for h in cyl.oriented_box(accuracy).raw_half:
			near(h, 1.0 + 1e-9 * sqrt(12.0), 1e-12, "no accuracy loosens or tightens the extents")
	var nan := refuses(func(): return cyl.oriented_box(NAN), "oriented_box: ")
	ok(nan.contains("is not an accuracy"), nan)
	refuses(func(): return CadaclysmSolid.cuboid(1, 2, 3).face_sheet(0).oriented_box(), "oriented_box: ")

func test_a_circle_edge_measures_five_pi():
	var cyl := CadaclysmSolid.cylinder(2.5, 4)
	var circles := cyl.edge_rows.filter(func(e): return e.kind == "circle")
	ok(circles.size() >= 1, "no circle edge")
	for e in circles:
		var measured := cyl.edge_length(e.index, 1e-9)
		ok(measured != null, Cadaclysm.last_error())
		near(measured.length, 5.0 * PI, maxf(measured.error, 1e-9), "edge %d" % e.index)
		ok(measured.error <= 1e-6 * measured.length, "error %s" % measured.error)
		eq(measured.accuracy_met, true)
		eq(measured.from_polyline, false)
	var cube := CadaclysmSolid.cuboid(1, 1, 1)
	refuses(func(): return cube.edge_length(cube.edge_rows.size()), "edge_length: ")
	refuses(func(): return cube.edge_length(-1), "edge_length: ")
	near(cube.edge_length(0).length, 1.0, 1e-9, "a cube's edge")

func test_a_slot_profile_measures_its_perimeter():
	var slot := CadaclysmProfile.slot([0, 0], 8, 1)
	var measured := slot.length(1e-9)
	ok(measured != null, Cadaclysm.last_error())
	near(measured.length, 12.0 + 2.0 * PI, maxf(measured.error, 1e-9), "slot perimeter")
	ok(measured.error <= 1e-6 * measured.length, "error %s" % measured.error)
	eq(measured.accuracy_met, true)
	refuses(func(): return slot.length(NAN), "profile_length: ")
	near(slot.length().length, 12.0 + 2.0 * PI, 1e-3, "the default accuracy")

func test_a_rim_a_quarter_of_the_way_round_is_a_quarter_turn():
	var cyl := CadaclysmSolid.cylinder(2.5, 4)
	var circles := cyl.edge_rows.filter(func(e): return e.kind == "circle")
	ok(circles.size() >= 2, "circle edges")
	for e in circles:
		var t0: float = e.curve.t0
		var start := cyl.edge_point_at_length(e.index, 0)
		ok(start != null, Cadaclysm.last_error())
		near(start.parameter, t0, 1e-9, "start parameter")
		var quarter := cyl.edge_point_at_length(e.index, 2.5 * PI / 2.0)
		ok(quarter != null, Cadaclysm.last_error())
		near(quarter.parameter, t0 + PI / 2.0, 1e-9, "quarter parameter")
		near(quarter.point.distance_to(e.curve.origin), 2.5, 1e-5, "radius")
		near(quarter.tangent.length(), 1.0, 1e-5, "unit tangent")
		eq(quarter.segment, -1)
		eq(quarter.from_polyline, false)
		ok(is_finite(quarter.error) and quarter.error >= 0.0, "error %s" % quarter.error)
		var four := cyl.edge_divide_by_count(e.index, 4)
		eq(four.size(), 4)
		for i in four.size():
			near(four[i].point.distance_to(four[(i + 1) % 4].point), 2.5 * sqrt(2.0), 1e-5, "chord %d" % i)
		ok(v3near(four[0].point, start.point, 1e-5), "the first sample is the start")
		eq(cyl.edge_divide_by_length(e.index, 2.5 * PI / 2.0).size(), 4)

func test_an_open_edge_divides_into_n_plus_one():
	var box := CadaclysmSolid.cuboid(2, 3, 4)
	var line := -1
	for e in box.edge_rows:
		if e.kind == "line" and absf(box.edge_length(e.index).length - 4.0) < 1e-9:
			line = e.index
			break
	ok(line >= 0, "no edge of length 4")
	var five := box.edge_divide_by_count(line, 4)
	eq(five.size(), 5)
	for i in five.size():
		near(five[i].point.distance_to(five[0].point), float(i), 1e-5, "sample %d" % i)
	var curve: CadaclysmCurve = box.edge_rows.filter(func(e): return e.index == line)[0].curve
	near(five[0].parameter, curve.t0, 1e-9, "first parameter")
	near(five[4].parameter, curve.t1, 1e-9, "last parameter")
	var by_length := box.edge_divide_by_length(line, 1.5)
	eq(by_length.size(), 3)
	for i in 3:
		near(by_length[i].point.distance_to(by_length[0].point), 1.5 * i, 1e-5, "step %d" % i)

func test_a_slot_profile_has_points_at_length():
	var slot := CadaclysmProfile.slot([0, 0], 8, 1)
	var at := slot.point_at_length(6.0 + PI / 2.0)
	ok(at != null, Cadaclysm.last_error())
	ok(v3near(at.point, Vector3(4, 0, 0), 1e-5), str(at.point))
	eq(at.segment, 1)
	var eight := slot.divide_by_count(8)
	eq(eight.size(), 8)
	for a in eight:
		ok(a.segment >= 0 and a.segment < 4, "segment %d" % a.segment)
	var step := slot.divide_by_length(3)
	eq(step.size(), int(floor((12.0 + 2.0 * PI) / 3.0)) + 1)
	for k in step.size():
		var same := slot.point_at_length(3.0 * k)
		ok(v3near(step[k].point, same.point, 1e-5), "sample %d" % k)
		eq(step[k].segment, same.segment)
	ok(step[step.size() - 1].point.distance_to(step[0].point) > 0.1, "the last is not the first")

func test_arc_length_refusals():
	var cyl := CadaclysmSolid.cylinder(2.5, 4)
	var rim: int = cyl.edge_rows.filter(func(e): return e.kind == "circle")[0].index
	refuses(func(): return cyl.edge_point_at_length(rim, -1), "edge_point_at_length: ")
	refuses(func(): return cyl.edge_point_at_length(rim, 100), "edge_point_at_length: ")
	refuses(func(): return cyl.edge_point_at_length(cyl.edge_rows.size(), 1), "edge_point_at_length: ")
	refuses(func(): return cyl.edge_point_at_length(-1, 1), "edge_point_at_length: ")
	refuses(func(): return cyl.edge_divide_by_count(rim, 0), "edge_divide_by_count: ")
	var few := refuses(func(): return cyl.edge_divide_by_count(rim, 0), "edge_divide_by_count: ")
	ok(few.contains("not at least 1"), few)
	var many := refuses(func(): return cyl.edge_divide_by_count(rim, 1000001), "edge_divide_by_count: ")
	ok(many.contains("not at most 1000000"), many)
	eq(refuses(func(): return cyl.edge_divide_by_count(rim, -1), "edge_divide_by_count: n is out of range: -1"), "edge_divide_by_count: n is out of range: -1")
	var huge := (1 << 32) + 4
	eq(refuses(func(): return cyl.edge_divide_by_count(rim, huge), "n is out of range"), "edge_divide_by_count: n is out of range: %d" % huge)
	eq(cyl.edge_divide_by_count(rim, huge).size(), 0)
	refuses(func(): return cyl.edge_divide_by_length(rim, 0), "edge_divide_by_length: ")
	var nan := refuses(func(): return cyl.edge_point_at_length(rim, 1, NAN), "edge_point_at_length: ")
	ok(nan.contains("is not an accuracy"), nan)
	var slot := CadaclysmProfile.slot([0, 0], 8, 1)
	refuses(func(): return slot.point_at_length(-1), "profile_point_at_length: ")
	refuses(func(): return slot.divide_by_count(0), "profile_divide_by_count: ")
	eq(refuses(func(): return slot.divide_by_count(-1), "profile_divide_by_count: "), "profile_divide_by_count: n is out of range: -1")
	refuses(func(): return slot.divide_by_length(-1), "profile_divide_by_length: ")

func test_the_default_accuracy_of_a_point_at_length():
	var slot := CadaclysmProfile.slot([0, 0], 8, 1)
	var plain := slot.point_at_length(5)
	for accuracy in [0.0, -1.0]:
		var at := slot.point_at_length(5, accuracy)
		ok(at != null, Cadaclysm.last_error())
		eq(at.point, plain.point)
		eq(at.tangent, plain.tangent)
		eq(at.parameter, plain.parameter)
		eq(at.segment, plain.segment)
		eq(at.error, plain.error)
		eq(at.from_polyline, plain.from_polyline)

func test_containment_one_shot_and_classified():
	var box := CadaclysmSolid.cuboid(2, 3, 4)
	eq(box.contains(Vector3(0, 0, 0)), "inside")
	eq(box.contains(Vector3(5, 0, 0)), "outside")
	eq(box.contains(Vector3(0, 0, 2)), "on")
	eq(box.contains([0.0, 0.0, 2.0]), "on", "an array is a point too")
	var classifier := box.classifier()
	ok(classifier != null, Cadaclysm.last_error())
	for p in [Vector3(0, 0, 0), Vector3(0.99, 0, 0), Vector3(1, 0, 0), Vector3(1.2, 0, 0), Vector3(0, 1.6, 0), Vector3(0, 0, -2)]:
		eq(classifier.contains(p), box.contains(p), str(p))
	eq(classifier.contains(Vector3(1.2, 0, 0)), "outside")
	eq(classifier.contains(Vector3(1, 0, 0)), "on")
	var sphere := CadaclysmSolid.sphere(1.5).classifier(1e-3)
	var want := ["outside", "inside", "inside", "inside", "inside", "inside", "outside"]
	var xs := [-2.0, -1.4, -0.5, 0.0, 0.5, 1.4, 2.0]
	for i in xs.size():
		eq(sphere.contains(Vector3(xs[i], 0, 0)), want[i], "x = %s" % xs[i])
	eq(sphere.contains(Vector3(1.5, 0, 0)), "on")
	eq(sphere.contains(Vector3(0, 0, -1.5)), "on")

func test_a_classifier_outlives_its_solid():
	var solid := CadaclysmSolid.sphere(1.0)
	var classifier := solid.classifier(1e-3)
	solid.close()
	eq(solid.closed, true)
	eq(classifier.contains(Vector3(0, 0, 0)), "inside")
	eq(classifier.contains(Vector3(2, 0, 0)), "outside")
	eq(classifier.contains(Vector3(1, 0, 0)), "on")

func test_containment_refusals():
	var box := CadaclysmSolid.cuboid(2, 3, 4)
	var nan := refuses(func(): return box.contains(Vector3(NAN, 0, 0)), "contains: ")
	ok(nan.contains("not finite"), nan)
	eq(box.contains(Vector3(NAN, 0, 0)), "", "a refusal is not a containment")
	var classifier := box.classifier()
	var classified := refuses(func(): return classifier.contains(Vector3(NAN, 0, 0)), "classifier_contains: ")
	ok(classified.contains("not finite"), classified)
	eq(classifier.contains(Vector3(NAN, 0, 0)), "", "a refusal is not a containment")
	var one_shot := refuses(func(): return box.contains(Vector3(0, 0, 0), -1.0), "contains: ")
	ok(one_shot.contains("positive and finite"), one_shot)
	var made := refuses(func(): return box.classifier(-1.0), "classifier_new: ")
	ok(made.contains("positive and finite"), made)
	eq(box.classifier(-1.0), null)
	eq(classifier.closed, false)
	classifier.close()
	eq(classifier.closed, true)
	refuses(func(): return classifier.contains(Vector3(0, 0, 0)), "classifier: closed")
	classifier.close()   # idempotent
	eq(classifier.closed, true)

func test_the_closest_points_of_two_spheres():
	var a := CadaclysmSolid.sphere(1)
	var b := CadaclysmSolid.sphere(1).translate(5, 0, 0)
	var found := a.closest(b, 1e-3)
	ok(found != null, Cadaclysm.last_error())
	near(found.distance, 3.0, 6e-9, "distance")
	eq(found.refined, true)
	eq(found.kind_a, "face")
	eq(found.kind_b, "face")
	eq(found.edge_a, -1)
	eq(found.edge_b, -1)
	ok(v3near(found.on_a, Vector3(1, 0, 0), 1e-5), str(found.on_a))
	ok(v3near(found.on_b, Vector3(4, 0, 0), 1e-5), str(found.on_b))
	ok(all_near(found.raw_on_a, [1, 0, 0], 1e-6), str(found.raw_on_a))
	ok(all_near(found.raw_on_b, [4, 0, 0], 1e-6), str(found.raw_on_b))
	var swapped := b.closest(a, 1e-3)
	near(swapped.distance, found.distance, 1e-12, "distance, swapped")
	ok(all_near(swapped.raw_on_a, found.raw_on_b, 1e-9), "on_a, swapped")
	ok(all_near(swapped.raw_on_b, found.raw_on_a, 1e-9), "on_b, swapped")

func test_the_closest_point_can_name_a_filletable_edge():
	var box := CadaclysmSolid.cuboid(2, 3, 4)
	var ball := CadaclysmSolid.sphere(1).translate(3, 0, 4)
	var found := box.closest(ball, 1e-3)
	ok(found != null, Cadaclysm.last_error())
	near(found.distance, 2.0 * sqrt(2.0) - 1.0, 2e-3, "distance")
	eq(found.kind_a, "edge")
	ok(found.edge_a >= 0, "edge_a = %d" % found.edge_a)
	eq(found.kind_b, "face")
	eq(found.edge_b, -1)
	var rounded := box.fillet([found.edge_a], 0.2)
	ok(rounded != null, Cadaclysm.last_error())
	eq(rounded.face_count, box.face_count + 1)

func test_closest_refuses_a_negative_tolerance():
	var a := CadaclysmSolid.sphere(1)
	var b := CadaclysmSolid.sphere(1).translate(5, 0, 0)
	var message := refuses(func(): return a.closest(b, -1.0), "closest: ")
	ok(message.contains("positive and finite"), message)
	eq(a.closest(b, -1.0), null)

# ---- CadaclysmSketch: the 2D constraint sketcher (Python's sketch tests, ported) -----
# Points come back as Vector2 (single precision), so positions are checked to 1e-4.

func sk_rect(s: CadaclysmSketch) -> Dictionary:
	var rect := s.add_rect_at(Vector2(0, 0), Vector2(40, 30))
	ok(rect.has("corners") and rect.has("sides"), Cadaclysm.last_error())
	return rect

func sorted_ids(ids) -> PackedInt64Array:
	var out := PackedInt64Array(ids)
	out.sort()
	return out

func test_a_sketch_dimensions_a_plate_and_extrudes_it():
	var s := CadaclysmSketch.create()
	ok(s != null, Cadaclysm.last_error())
	var rect := sk_rect(s)
	var corners: PackedInt64Array = rect["corners"]
	var sides: PackedInt64Array = rect["sides"]
	eq(corners.size(), 4, "corners")
	eq(sides.size(), 4, "sides")
	ok(s.fix(corners[0]) >= 0, Cadaclysm.last_error())
	var width := s.length(sides[0], 60)
	ok(width >= 0, Cadaclysm.last_error())
	ok(s.length(sides[1], 30) >= 0, Cadaclysm.last_error())
	var hole := s.add_circle(s.add_point(30, 15), 5)
	ok(s.radius_of(hole, 5) >= 0, Cadaclysm.last_error())
	var report := s.solve()
	ok(report != null, Cadaclysm.last_error())
	eq(report.converged, true, "converged")
	eq(report.status, "converged")
	eq(report.ids, PackedInt64Array(), "a converged solve names no ids")
	ok(report.iterations >= 0 and report.max_residual >= 0, str(report))
	var p: Vector2 = s.point(corners[1])
	near(p.x, 60, 1e-4, "corner 1 x")
	near(p.y, 0, 1e-4, "corner 1 y")
	eq(s.constraint_kind(width), "length")
	eq(s.constraint_value(width), 60.0)
	var dof := s.diagnose()
	ok(dof != null, Cadaclysm.last_error())
	eq(dof.free, 2, "free")
	eq(dof.state, "under")
	ok(dof.parts.size() > 0, "parts")
	for part in dof.parts:
		ok(part.free <= part.params, str(part))
	var profiles := s.profiles(1e-9)
	eq(profiles.size(), 1, "profiles")
	var body := CadaclysmSolid.extrude(profiles[0], XY, 10)
	ok(body != null, Cadaclysm.last_error())
	ok(body.mass()["volume"] > 0, "volume")

func test_a_sketch_refuses_a_conflict_and_the_refusal_carries_the_ids():
	var s := CadaclysmSketch.create()
	var rect := sk_rect(s)
	var corners: PackedInt64Array = rect["corners"]
	var sides: PackedInt64Array = rect["sides"]
	s.fix(corners[0])
	s.length(sides[0], 40)
	s.length(sides[1], 30)
	var conflict := refuses(func(): return s.distance(corners[0], corners[2], 10))
	ok(conflict.begins_with("sketch_constrain: over-constrained"), conflict)
	eq(s.last_ids(), PackedInt64Array([0, 1, 5, 6]), "the conflict's ids")
	eq(s.distance(corners[0], corners[2], 10), -1, "a refused constraint is -1")
	eq(s.constraints().size(), 7, "the refused constraint was not kept")
	eq(s.last_ids(), PackedInt64Array(), "a call that works clears them")
	var in_use := refuses(func(): return s.remove_entity(corners[0]))
	ok(in_use.begins_with("sketch_remove_entity: point"), in_use)
	eq(sorted_ids(s.last_ids()), sorted_ids([sides[0], sides[3]]), "the entities using the point")
	refuses(func(): return s.kind(9999), "sketch_kind")
	eq(s.last_ids(), PackedInt64Array(), "a refusal that names no ids carries none")
	eq(s.kind(9999), "", "a refused kind is empty")
	s.close()
	eq(s.closed, true)
	refuses(func(): return s.solve(), "sketch: closed")
	eq(s.solve(), null, "a closed sketch does not solve")
	s.close()   # idempotent
	eq(s.closed, true)

func test_a_sketch_drag_moves_the_point_it_holds():
	var s := CadaclysmSketch.create()
	var corners: PackedInt64Array = sk_rect(s)["corners"]
	var report := s.drag({corners[0]: Vector2(5, 5)})
	ok(report != null, Cadaclysm.last_error())
	eq(report.converged, true, str(report))
	eq(report.ids, PackedInt64Array())
	var p: Vector2 = s.point(corners[0])
	near(p.x, 5, 1e-4, "dragged x")
	near(p.y, 5, 1e-4, "dragged y")
	near(s.point(corners[1]).y, 5, 1e-4, "the side stays level")
	var array_target := s.drag({corners[0]: [6, 6]})
	ok(array_target != null and array_target.converged, Cadaclysm.last_error())
	refuses(func(): return s.drag({corners[0]: [1, 2, 3]}), "sketch_drag")
	refuses(func(): return s.drag({"a": Vector2(1, 2)}), "sketch_drag")
	var start := s.add_point(0, 0)
	refuses(func(): return s.add_nurbs(start, [[1], [3, 2], [4, 0]], [0, 0, 0, 0.5, 1, 1, 1], 2), "sketch_add_nurbs")

func test_a_sketch_reference_follows_its_source():
	var plate := CadaclysmSketch.create()
	var rect := sk_rect(plate)
	var corners: PackedInt64Array = rect["corners"]
	var sides: PackedInt64Array = rect["sides"]
	var boss := CadaclysmSketch.create()
	plate.fix(corners[0])
	var width := plate.length(sides[0], 40)
	plate.length(sides[1], 30)
	var edge := boss.reference(plate, sides[1])
	ok(edge >= 0, Cadaclysm.last_error())
	ok(boss.is_reference(edge) and boss.is_construction(edge), "a reference is construction")
	var o := boss.add_point(130, 15)
	var hole := boss.add_circle(o, 12)
	boss.radius_of(hole, 12)
	ok(boss.point_line_distance(o, edge, 100) >= 0, Cadaclysm.last_error())
	near(boss.point(o).x, 140, 1e-4, "o.x")
	eq(boss.profiles(1e-9).size(), 1, "boss profiles")
	eq(plate.set_value(width, 60).converged, true, "set_value")
	var report := boss.update_reference(edge, plate)
	ok(report != null, Cadaclysm.last_error())
	eq(report.converged, true)
	eq(report.ids, PackedInt64Array())
	near(boss.point(o).x, 160, 1e-4, "o.x follows")
	var not_a_reference := refuses(func(): return boss.update_reference(o, plate))
	ok(not_a_reference.begins_with("sketch_update_reference: entity"), not_a_reference)
	eq(boss.last_ids(), PackedInt64Array())
	eq(boss.update_reference(o, plate), null, "a refused update is null")
	refuses(func(): return boss.reference(boss, o), "cannot reference itself")
	eq(boss.reference(boss, o), -1)

const BELOW := [0, 0, -20, 1, 0, 0, 0, 1, 0, 0, 0, 1]

func test_a_sketch_projects_a_blocks_top_face_onto_a_plane_below():
	var block := CadaclysmSolid.cuboid(10, 6, 4)
	var top := block.faces().max(UP).one()
	var s := CadaclysmSketch.create()
	var ids := s.project_faces(block, [top], BELOW)
	eq(ids.size(), 4, Cadaclysm.last_error())
	for id in ids:
		ok(s.is_reference(id), "reference %d" % id)
		ok(not s.is_construction(id), "not construction %d" % id)
		eq(s.kind(id), "line")
	eq(s.profiles(1e-9).size(), 1)

func test_a_sketch_projects_every_edge_the_upright_ones_end_on_as_points():
	var block := CadaclysmSolid.cuboid(10, 6, 4)
	var s := CadaclysmSketch.create()
	var ids := s.project_edges(block, block.edge_rows, BELOW, true)
	eq(ids.size(), block.edge_rows.size(), Cadaclysm.last_error())
	var points := 0
	for id in ids:
		if s.kind(id) == "point":
			points += 1
	eq(points, 4)
	eq(s.profiles(1e-9).size(), 0)
	refuses(func(): return s.project_edges(block, [999], BELOW), "sketch_project_edges")
	eq(s.project_edges(block, [999], BELOW), PackedInt64Array())

func test_a_sketch_intersects_a_block_with_its_mid_plane():
	var block := CadaclysmSolid.cuboid(10, 6, 4)
	var raw := block.raw_bounds()
	var zmid: float = (raw[2] + raw[5]) / 2
	var s := CadaclysmSketch.create()
	eq(s.intersect_plane(block, [0, 0, zmid, 1, 0, 0, 0, 1, 0, 0, 0, 1]).size(), 4, Cadaclysm.last_error())

func test_a_sketch_holds_surfaces_parabolas_text_images_and_blocks():
	var s := CadaclysmSketch.create()
	var cyl := CadaclysmSolid.cylinder(3, 10)
	var xz := [0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0]
	eq(s.project_silhouette(cyl, xz, PackedInt64Array(), true).size(), 2, Cadaclysm.last_error())
	var surf := -1
	for f in cyl.face_count:
		surf = s.reference_face(cyl, f, xz)
		eq(s.kind(surf), "surface", Cadaclysm.last_error())
	var p := s.add_point(1, 20)
	var on := s.on_surface(p, surf)
	ok(on >= 0, Cadaclysm.last_error())
	eq(s.constraint_kind(on), "on_surface")
	# a parabola
	var pts := []
	for xy in [[0, 0], [0, 1], [2, 1], [-2, 1]]:
		pts.append(s.add_point(xy[0], xy[1]))
	var par := s.add_parabola(pts[0], pts[1], pts[2], pts[3])
	eq(s.kind(par), "parabola", Cadaclysm.last_error())
	# a text box and a text on the parabola
	var a := s.add_point(0, 30)
	var b := s.add_point(40, 50)
	var tb := s.add_text_box(a, b, "AB\nC", "", 5, "centre", "middle")
	eq(s.kind(tb), "text_box", Cadaclysm.last_error())
	refuses(func(): return s.add_text_box(a, b, "X", "", 5, "center"), "sketch_add_text_box: halign")
	eq(s.add_text_box(a, b, "X", "", 5, "center"), -1)
	var tp := s.add_text_path(par, "P", "", 1, true)
	eq(s.kind(tp), "text_path", Cadaclysm.last_error())
	# an image 2 x 1 pixels on a bottom edge 4 long
	var px := PackedByteArray([255, 255, 255, 255, 255, 255, 255, 255])
	var o := s.add_point(100, 0)
	var e := s.add_point(104, 0)
	var img := s.add_image(o, e, px, 2, 1)
	eq(s.kind(img), "image", Cadaclysm.last_error())
	eq(s.image_size(img), Vector2i(2, 1))
	eq(s.image_rgba(img), px)
	eq(s.image_corners(img, XY), PackedVector3Array([Vector3(100, 0, 0), Vector3(104, 0, 0), Vector3(104, 2, 0), Vector3(100, 2, 0)]))
	# a block of the parabola, placed once
	var blk := s.define_block("par", [par], pts[0])
	ok(blk >= 0, Cadaclysm.last_error())
	var inst := s.insert_block(blk, 50, 0)
	eq(inst.size(), 3, Cadaclysm.last_error())
	eq(s.kind(inst[2]), "parabola")
	eq(s.block_instance_count(blk), 1)
	eq(s.block_instance(blk, 0), inst)
	eq(s.block_definition(blk), PackedInt64Array([pts[0], par]))
	eq(s.blocks(), PackedInt64Array([blk]))
	eq(s.block_name(blk), "par")
	# svg
	eq(CadaclysmBlacksmith.svg_profiles("<svg><circle r=\"2\"/></svg>").size(), 1, Cadaclysm.last_error())

func test_a_sketch_centreline_and_rho_dimensions():
	var s := CadaclysmSketch.create()
	var axis := s.add_line(s.add_point(0, 0), s.add_point(10, 0))
	s.fix(axis)
	var p := s.add_point(3, 4)
	var d := s.centreline_distance(p, axis, 20)
	eq(s.constraint_kind(d), "centreline_distance", Cadaclysm.last_error())
	near(s.point(p).y, 10, 1e-5)
	var k := s.add_point(0, 0)
	var conic := s.add_conic(k, Vector2(5, 5), Vector2(10, 0), 0.5)
	var r := s.rho(conic, 0.5)
	eq(s.constraint_kind(r), "rho", Cadaclysm.last_error())
	near(s.measure(r), 0.5, 1e-12)

func test_a_curve_from_two_views_of_two_lines():
	var a := segment([0, 0, 0], [10, 10, 0])
	var b := segment([0, 0, 0], [10, 0, 20])
	var got := CadaclysmNurbsCurve.from_two_views(a, [0, 0, 1], b, [0, 1, 0], 1e-6)
	eq(got.size(), 1, Cadaclysm.last_error())
	ok(not got[0].exact, "fitted")
	ok(got[0].error < 1e-6, "error %g" % got[0].error)
	var c: CadaclysmNurbsCurve = got[0].curve
	ok(pdist(c.point(c.domain[1]), [10, 10, 20]) < 1e-6, "ends at (10, 10, 20)")
	refuses(func(): return CadaclysmNurbsCurve.from_two_views(a, [0, 0, 1], b, [0, 0, 2], 1e-6), "nurbs_curve_from_two_views")
	eq(CadaclysmNurbsCurve.from_two_views(a, [0, 0, 1], b, [0, 0, 2], 1e-6).size(), 0)

func test_a_sketch_comes_from_a_profile_and_keeps_its_tangents():
	var s := CadaclysmSketch.from_profile(CadaclysmProfile.slot([0, 0], 60, 8), true, 1e-9)
	ok(s != null, Cadaclysm.last_error())
	var tangents := 0
	for c in s.constraints():
		if s.constraint_kind(c) == "tangent":
			tangents += 1
			ok(s.is_joint_tangent(c), "tangent %d is a joint tangent" % c)
	eq(tangents, 4, "tangents")
	eq(s.diagnose().free, 4, "free")
	ok(CadaclysmSketch.from_profile(CadaclysmProfile.slot([0, 0], 60, 8)) != null, "the defaults")

func test_a_sketch_reads_back_what_it_holds():
	var s := CadaclysmSketch.create()
	var a := s.add_point(0, 0)
	var b := s.add_point(10, 0)
	var line := s.add_line(a, b)
	eq(s.kind(a), "point")
	eq(s.kind(line), "line")
	eq(s.entities(), sorted_ids([a, b, line]))
	eq(s.ends(line), PackedInt64Array([a, b]))
	var c := s.add_circle(s.add_point(0, 20), 3)
	eq(s.kind(c), "circle")
	eq(s.radius(c), 3.0)
	eq(s.kind(s.centre(c)), "point")
	eq(s.set_radius(c, 4), true)
	eq(s.radius(c), 4.0)
	eq(s.set_point(b, 12, 0), true)
	eq(s.point(b), Vector2(12, 0))
	eq(s.set_construction(c), true)
	ok(s.is_construction(c) and not s.is_reference(c), "construction, not reference")
	var h := s.horizontal(a, b)
	eq(s.constraint_kind(h), "horizontal")
	eq(s.constraint_refs(h), PackedInt64Array([a, b]))
	eq(s.constraint_value(h), null, "a horizontal has no value")
	eq(Cadaclysm.last_error(), "", "no value is not an error")
	eq(s.constraint_driving(h), false)
	eq(s.constraint_sense(h), "auto")
	var d := s.distance(a, b, 15, false)
	eq(s.constraint_value(d), 15.0)
	eq(s.constraint_driving(d), false)
	near(s.measure(d), 12, 1e-12, "measure")
	var report := s.set_driving(d, true)
	eq(report.converged, true, "set_driving")
	eq(s.constraint_driving(d), true)
	eq(s.constraint_value(d), 12.0)
	report = s.set_value(d, 20)
	eq(report.converged, true, "set_value")
	near(s.measure(d), 20, 1e-9, "measure after set_value")
	report = s.drag({b: Vector2(25, 5)})
	ok(report.status in ["converged", "conflicting", "diverged"], str(report))
	ok(report.ids is PackedInt64Array, "ids")
	eq(s.constraints(), sorted_ids([h, d]))
	eq(s.remove(h), true)
	eq(s.constraints(), PackedInt64Array([d]))
	eq(s.remove_entity(line), PackedInt64Array([d]))
	ok(not (a in s.entities()), "a went with its line")
	eq(s.constraints(), PackedInt64Array())
	var bez := s.add_bezier(s.add_point(0, 0), Vector2(1, 1), [2, 1], Vector2(3, 0))
	eq(s.kind(bez), "free_curve")
	eq(s.ends(bez).size(), 4)
	eq(s.open_chains(1e-9).size(), 1, "open chains")
	refuses(func(): return s.kind(9999), "sketch_kind")
	var sideways := refuses(func(): return s.tangent(bez, c, "sideways"))
	ok(sideways.begins_with("tangent: sense must be one of ") and sideways.ends_with(", not 'sideways'"), sideways)
	eq(s.tangent(bez, c, "sideways"), -1)
	var negative := refuses(func(): return s.kind(-1), "sketch_kind")
	ok(negative.contains("-1"), negative)

func test_a_sketch_tangent_at_end_reads_its_end_back():
	var s := CadaclysmSketch.create()
	var a := s.add_point(0, 0)
	var b := s.add_point(4, 0)
	var line := s.add_line(a, b)
	var bez := s.add_bezier(b, Vector2(5, 0), Vector2(6, 1), Vector2(7, 1))
	eq(s.constraint_end(s.tangent_at_end(bez, line, "end")), "end")
	eq(s.constraint_end(s.tangent_at_end(bez, line)), "start")
	eq(s.constraint_end(s.length(line, 4)), "start")
	refuses(func(): return s.constraint_end(999), "sketch_constraint_end: no constraint 999")
	eq(s.constraint_end(999), "")
	refuses(func(): return s.tangent_at_end(bez, line, "middle"), "tangent_at_end: end must be one of 'start', 'end', not 'middle'")

func test_a_sketch_checks_nurbs_weights_and_finite_points():
	var s := CadaclysmSketch.create()
	var start := s.add_point(0, 0)
	var points := [[1, 2], [3, 2], [4, 0]]
	var knots := [0, 0, 0, 0.5, 1, 1, 1]
	var short := refuses(func(): return s.add_nurbs(start, points, knots, 2, PackedFloat64Array([1, 1, 1])))
	eq(short, "sketch_add_nurbs: 3 weights for 4 control points (the start and 3 given); give one per point")
	var curve := s.add_nurbs(start, points, knots, 2, PackedFloat64Array([1, 0.5, 0.5, 1]))
	ok(curve >= 0, Cadaclysm.last_error())
	eq(s.kind(curve), "free_curve")
	var ends := s.ends(curve)
	eq(ends.size(), 4)
	eq(ends[0], start, "the curve starts on its start point")
	var plain := s.add_nurbs(start, PackedVector2Array([Vector2(1, 2), Vector2(3, 2), Vector2(4, 0)]), knots, 2)
	eq(s.kind(plain), "free_curve")
	refuses(func(): return s.add_nurbs(start, points, knots, -1), "sketch_add_nurbs: degree must not be negative")
	var fresh := CadaclysmSketch.create()
	var nan := refuses(func(): return fresh.add_point(NAN, 0))
	ok(nan.begins_with("sketch_add_point: the coordinates must be finite"), nan)
	eq(fresh.add_point(0, INF), -1)
	eq(fresh.entities(), PackedInt64Array(), "a refused point was not kept")

func test_a_sketch_reader_whose_failure_is_ambiguous_refuses_an_unknown_id():
	var s := CadaclysmSketch.create()
	var h := s.horizontal(s.add_point(0, 0), s.add_point(10, 0))
	eq(s.constraint_value(h), null)
	eq(s.constraint_driving(h), false)
	refuses(func(): return s.constraint_value(999), "sketch_constraint_value")
	eq(s.last_ids(), PackedInt64Array())
	refuses(func(): return s.constraint_driving(999), "sketch_constraint_driving")
	eq(s.last_ids(), PackedInt64Array())

func test_a_sketch_distance_sense_puts_the_point_on_its_own_side():
	for row in [["positive", 3.0], ["negative", -3.0]]:
		var sense: String = row[0]
		var s := CadaclysmSketch.create()
		var la := s.add_point(0, 0)
		var lb := s.add_point(10, 0)
		var line := s.add_line(la, lb)
		s.fix(la)
		s.fix(lb)
		var pt := s.add_point(5, 1)
		var dc := s.point_line_distance(pt, line, 3, true, sense)
		eq(s.constraint_sense(dc), sense)
		eq(s.solve().converged, true, "the %s distance converged" % sense)
		near(s.point(pt).y, row[1], 1e-4, "the %s sense's side" % sense)

func test_a_sketch_diagnosis_names_the_redundant_constraint():
	var s := CadaclysmSketch.create()
	var rect := sk_rect(s)
	var corners: PackedInt64Array = rect["corners"]
	var sides: PackedInt64Array = rect["sides"]
	s.fix(corners[0])
	s.length(sides[0], 40)
	s.length(sides[1], 30)
	var h := s.horizontal(corners[3], corners[2])
	eq(h, 7, "the redundant horizontal's id")
	var dof := s.diagnose()
	ok(dof != null, Cadaclysm.last_error())
	eq(dof.free, 0, "free")
	eq(dof.state, "full")
	eq(dof.redundant, PackedInt64Array([7]), "redundant")
	eq(dof.conflicting, PackedInt64Array(), "conflicting")
	eq(dof.parts.size(), 1, "one part")
	var part: CadaclysmPartDof = dof.parts[0]
	eq(part.free, 0, "part free")
	eq(part.state, "full")
	eq(part.redundant, PackedInt64Array([7]), "part redundant")
	eq(part.conflicting, PackedInt64Array(), "part conflicting")
	eq(part.constraints, PackedInt64Array([0, 1, 2, 3, 5, 6, 7]), "part constraints")

# ---- Sketch part 2: smooth, translated, rotated, polygon, chamfer, patterns, auto-constrain ---
# Points come back as Vector2 (single precision), so positions are checked to 1e-4, not 1e-9.

func test_a_sketch_smooth_translated_rotated():
	var s := CadaclysmSketch.create()
	var c := s.add_point(0, 0)
	var a0 := s.add_point(5, 0)
	var a1 := s.add_point(0, 5)
	var arc := s.add_arc(c, a0, a1)
	var bezier := s.add_bezier(a1, Vector2(-2, 5.3), Vector2(-4, 4), Vector2(-6, 1))
	ok(arc >= 0 and bezier >= 0, Cadaclysm.last_error())
	ok(s.fix(arc) >= 0, Cadaclysm.last_error())
	var smooth := s.smooth(arc, bezier)
	ok(smooth >= 0, Cadaclysm.last_error())
	eq(s.constraint_kind(smooth), "smooth")
	var t := CadaclysmSketch.create()
	var p := t.add_point(1, 1)
	var q := t.add_point(0, 0)
	var f := t.add_point(0, 0)
	var to := t.add_point(3, 4)
	for id in [p, f, to]:
		ok(t.fix(id) >= 0, Cadaclysm.last_error())
	var tr := t.translated(p, q, f, to)
	ok(tr >= 0, Cadaclysm.last_error())
	eq(t.constraint_kind(tr), "translated")
	ok(t.solve() != null, Cadaclysm.last_error())
	var got: Vector2 = t.point(q)
	near(got.x, 4, 1e-4, "translated x")
	near(got.y, 5, 1e-4, "translated y")
	var r := CadaclysmSketch.create()
	var rc := r.add_point(0, 0)
	var rf := r.add_point(2, 0)
	var rt := r.add_point(0, 7)
	var rp := r.add_point(3, 1)
	var rq := r.add_point(0, 0.5)
	for id in [rc, rf, rt, rp]:
		ok(r.fix(id) >= 0, Cadaclysm.last_error())
	var ro := r.rotated(rp, rq, rc, rf, rt)
	ok(ro >= 0, Cadaclysm.last_error())
	eq(r.constraint_kind(ro), "rotated")
	ok(r.solve() != null, Cadaclysm.last_error())
	var turned: Vector2 = r.point(rq)
	near(turned.x, -1, 1e-4, "rotated x")
	near(turned.y, 3, 1e-4, "rotated y")

func test_a_sketch_polygon_and_chamfer():
	var s := CadaclysmSketch.create()
	var hex := s.add_polygon_at(Vector2(0, 0), Vector2(5, 0), 6)
	ok(hex.has("corners"), Cadaclysm.last_error())
	var corners: PackedInt64Array = hex["corners"]
	eq(corners.size(), 6, "corners")
	eq(hex["sides"].size(), 6, "sides")
	ok(hex["centre"] >= 0 and hex["circumcircle"] >= 0 and hex["incircle"] >= 0, str(hex))
	ok(s.solve() != null, Cadaclysm.last_error())
	for i in 6:
		var from: Vector2 = s.point(corners[i])
		var next: Vector2 = s.point(corners[(i + 1) % 6])
		near(from.distance_to(next), 5, 1e-4, "side %d" % i)
	eq(s.diagnose().free, 4, "a polygon keeps its centre, size and turn free")
	var plate := CadaclysmSketch.create()
	var rect := sk_rect_10(plate)
	var cut := plate.chamfer(rect["sides"][0], rect["sides"][1], 2, 3)
	ok(cut.has("line"), Cadaclysm.last_error())
	var points: PackedInt64Array = cut["points"]
	eq(points.size(), 2, "points")
	eq(cut["dimensions"].size(), 2, "dimensions")
	ok(plate.solve() != null, Cadaclysm.last_error())
	var pa: Vector2 = plate.point(points[0])
	var pb: Vector2 = plate.point(points[1])
	near(pa.x, 8, 1e-4, "point a x")
	near(pa.y, 0, 1e-4, "point a y")
	near(pb.x, 10, 1e-4, "point b x")
	near(pb.y, 3, 1e-4, "point b y")
	eq(cut["corner"], rect["corners"][1], "the old corner")
	var loops := plate.profiles(1e-9)
	eq(loops.size(), 1, "one loop")
	near(loops[0].area_properties().area, 97, 1e-4, "area")
	var angled := CadaclysmSketch.create()
	var square := sk_rect_10(angled)
	ok(angled.chamfer_angle(square["sides"][0], square["sides"][1], 2, PI / 4).has("line"), Cadaclysm.last_error())
	refuses_as(func(): return plate.chamfer(rect["sides"][0], rect["sides"][1], 20, 3), "sketch_chamfer: ")
	eq(plate.chamfer(rect["sides"][0], rect["sides"][1], 20, 3), {}, "a refusal is an empty dictionary")

func test_a_sketch_fillet_rounds_corners_with_tangent_arcs():
	var s := CadaclysmSketch.create()
	var rect := s.add_rect_at(Vector2(0, 0), Vector2(40, 30))
	ok(rect.has("sides"), Cadaclysm.last_error())
	var corners: PackedInt64Array = rect["corners"]
	var sides: PackedInt64Array = rect["sides"]
	var rounds := []
	for i in 4:
		var r := s.fillet(sides[i], sides[(i + 1) % 4], 5)
		ok(r.has("arc"), Cadaclysm.last_error())
		rounds.append(r)
	var f: Dictionary = rounds[0]
	eq(f["points"].size(), 2, "points")
	eq(f["tangents"].size(), 2, "tangents")
	eq(s.kind(f["arc"]), "arc", "the arc")
	eq(s.centre(f["arc"]), f["centre"], "the arc's centre")
	eq(f["corner"], corners[1], "the old corner")
	var c := s.raw_point(f["centre"])
	near(c[0], 35, 1e-9, "centre x")
	near(c[1], 5, 1e-9, "centre y")
	near(s.radius(f["arc"]), 5, 1e-9, "radius")
	eq(s.solve().converged, true, "converged")
	var solid := CadaclysmSolid.extrude(s.profiles(1e-9)[0], CadaclysmFrame.xy(), 10)
	ok(solid != null, Cadaclysm.last_error())
	eq(solid.face_count, 10, "faces")
	var cylinders := 0
	for i in solid.face_count:
		if solid.face_kind(i) == "cylinder":
			cylinders += 1
	eq(cylinders, 4, "cylinders")
	# the radius changed re-solves
	s.fix(corners[0])
	s.fix(corners[2])
	ok(s.set_value(f["radius"], 8) != null, Cadaclysm.last_error())
	near(s.radius(f["arc"]), 8, 1e-6, "radius 8")
	c = s.raw_point(f["centre"])
	near(c[0], 32, 1e-6, "centre x after")
	near(c[1], 8, 1e-6, "centre y after")
	# an expression radius (Godot binds no sketch parameters: a constant expression)
	var e := CadaclysmSketch.create()
	var rect2 := e.add_rect_at(Vector2(0, 0), Vector2(40, 30))
	var g := e.fillet_expr(rect2["sides"][0], rect2["sides"][1], "=3 * 2")
	ok(g.has("arc"), Cadaclysm.last_error())
	near(e.radius(g["arc"]), 6, 1e-9, "radius =3 * 2")
	# too large for the side of 30: refused, the sketch unchanged
	var entities := e.entities()
	var constraints := e.constraints()
	refuses_as(func(): return e.fillet(rect2["sides"][1], rect2["sides"][2], 31), "sketch_fillet: ")
	eq(e.fillet(rect2["sides"][1], rect2["sides"][2], 31), {}, "a refusal is an empty dictionary")
	eq(e.entities(), entities, "entities unchanged")
	eq(e.constraints(), constraints, "constraints unchanged")

func sk_rect_10(s: CadaclysmSketch) -> Dictionary:
	var rect := s.add_rect_at(Vector2(0, 0), Vector2(10, 10))
	ok(rect.has("corners") and rect.has("sides"), Cadaclysm.last_error())
	return rect

func test_a_sketch_patterns():
	var s := CadaclysmSketch.create()
	var circle := s.add_circle(s.add_point(10, 0), 1)
	var centre := s.add_point(0, 0)
	var ring := s.pattern_circular([circle], centre, 6, PI / 3)
	ok(ring.has("copies"), Cadaclysm.last_error())
	eq(ring["copies"].size(), 5, "copies")
	eq(ring["steps"].size(), 2, "steps")
	eq(ring["dimensions"].size(), 1, "dimensions")
	ok(s.solve() != null, Cadaclysm.last_error())
	var at: Vector2 = s.point(s.centre(ring["copies"][0][0]))
	near(at.x, 5, 1e-4, "first copy x")
	near(at.y, 8.660254037844386, 1e-4, "first copy y")
	var row := CadaclysmSketch.create()
	var p := row.add_point(0, 0)
	var line := row.pattern_rectangular([p], Vector2(2, 0), 3, Vector2(0, 0), 1)
	ok(line.has("copies"), Cadaclysm.last_error())
	eq(line["copies"].size(), 2, "copies")
	eq(line["dimensions"].size(), 2, "dimensions")
	ok(row.solve() != null, Cadaclysm.last_error())
	var c0: Vector2 = row.point(line["copies"][0][0])
	var c1: Vector2 = row.point(line["copies"][1][0])
	near(c0.x, 2, 1e-4, "copy 0 x")
	near(c0.y, 0, 1e-4, "copy 0 y")
	near(c1.x, 4, 1e-4, "second copy x")
	near(c1.y, 0, 1e-4, "second copy y")
	eq(row.pattern_rectangular([p], Vector2(2, 0), 3).get("copies", []).size(), 2, "the second direction defaults to one row")

# A triangle with side a-b on the vertical construction line x = 0: [[the free point c,
# side b-c, side c-a], the line].
func sk_triangle_on_a_line(s: CadaclysmSketch) -> Array:
	var line := s.add_line(s.add_point(0, 0), s.add_point(0, 10))
	s.set_construction(line)
	var a := s.add_point(0, 2)
	var b := s.add_point(0, 8)
	var c := s.add_point(5, 5)
	s.add_line(a, b)
	return [[c, s.add_line(b, c), s.add_line(c, a)], line]

func test_a_sketch_mirror():
	var s := CadaclysmSketch.create()
	var tri := sk_triangle_on_a_line(s)
	var m := s.mirror(tri[0], tri[1])
	ok(m.has("copies") and m.has("constraints"), Cadaclysm.last_error())
	var copies: PackedInt64Array = m.get("copies", PackedInt64Array())
	eq(copies.size(), 3, "copies")
	eq([s.kind(copies[0]), s.kind(copies[1]), s.kind(copies[2])], ["point", "line", "line"])
	var at: PackedFloat64Array = s.raw_point(copies[0])
	ok(all_near(at, [-5, 5], 1e-9), "the free point's copy: %s" % at)
	var made: PackedInt64Array = m.get("constraints", PackedInt64Array())
	ok(made.size() > 0, "the mirror adds constraints")
	for c in made:
		ok(s.constraint_kind(c) in ["symmetric", "equal_radius", "point_on_line"], s.constraint_kind(c))
	var r := CadaclysmSketch.create()
	var again := sk_triangle_on_a_line(r)
	var before := r.entities().size()
	var with_line: Array = again[0].duplicate()
	with_line.append(again[1])
	eq(r.mirror(with_line, again[1]), {}, "a refusal is an empty dictionary")
	ok(Cadaclysm.last_error().contains("mirror line must not be among"), Cadaclysm.last_error())
	eq(r.entities().size(), before, "the sketch is unchanged")

func test_a_sketch_auto_constrain():
	var s := CadaclysmSketch.from_profile(CadaclysmProfile.rect(10, 6), false)
	ok(s != null, Cadaclysm.last_error())
	var added := s.auto_constrain(0, true)
	ok(added.size() > 0, "auto_constrain added nothing: " + Cadaclysm.last_error())
	ok(s.solve() != null, Cadaclysm.last_error())
	eq(s.diagnose().free, 0, "nothing is left free")

func test_a_sketch_refuses_an_edit_the_solve_cannot_reach_and_names_its_constraints():
	var s := CadaclysmSketch.create()
	var a := s.add_point(0, 0)
	var b := s.add_point(1, 0)
	var c := s.add_point(0, 1)
	s.distance(a, b, 1)
	s.distance(b, c, 1)
	var d3 := s.distance(a, c, 1)
	var diverged := refuses(func(): return s.set_value(d3, 10))
	ok(diverged.begins_with("sketch_set_value: the solve did not converge"), diverged)
	eq(s.last_ids(), PackedInt64Array([2, 0, 1]), "the diverged edit's ids")
	var report := s.solve()
	ok(report != null and report.converged, "the sketch was left solvable: %s" % Cadaclysm.last_error())

func test_a_sketch_raw_point_reads_back_in_double_precision():
	var s := CadaclysmSketch.create()
	var p := s.add_point(0.1, 123456789.123)
	eq(s.raw_point(p), PackedFloat64Array([0.1, 123456789.123]), "the doubles as given")
	ok(float(s.point(p).y) != 123456789.123, "point() is single precision, raw_point() is not")
	refuses(func(): return s.raw_point(9999), "sketch_point")
	eq(s.raw_point(9999), PackedFloat64Array(), "a refused raw_point is empty")
	refuses(func(): return s.raw_point(-1), "sketch_point: id -1 is not a sketch id")

func test_a_sketch_refuses_an_id_past_a_u32():
	var s := CadaclysmSketch.create()
	var a := s.add_point(0, 0)
	var big := 4294967296   # u32::MAX + 1: no sketch id, refused before the kernel sees it
	var why := refuses(func(): return s.point(big), "sketch_point: id 4294967296 is not a sketch id")
	ok(why.contains("4294967295"), why)
	eq(s.point(big), null)
	eq(s.add_line(a, big), -1, "a line to an id past a u32")
	refuses(func(): return s.add_line(a, big), "4294967296")
	refuses(func(): return s.kind(big), "4294967296")
	refuses(func(): return s.constraint_kind(big), "4294967296")
	eq(s.ends(big), PackedInt64Array())
	eq(s.entities(), PackedInt64Array([a]), "nothing was added")

func test_a_sketch_circle_at_and_arc_at_make_their_points():
	var s := CadaclysmSketch.create()
	var circle := s.add_circle_at(Vector2(3, 4), 5)
	ok(not circle.is_empty(), Cadaclysm.last_error())
	eq(s.kind(circle["centre"]), "point")
	eq(s.kind(circle["circle"]), "circle")
	eq(s.centre(circle["circle"]), circle["centre"])
	eq(s.radius(circle["circle"]), 5.0)
	eq(s.point(circle["centre"]), Vector2(3, 4))
	var arc := s.add_arc_at(Vector2(0, 0), Vector2(5, 0), Vector2(0, 5))
	ok(not arc.is_empty(), Cadaclysm.last_error())
	eq(s.kind(arc["arc"]), "arc")
	eq([s.kind(arc["centre"]), s.kind(arc["start"]), s.kind(arc["end"])], ["point", "point", "point"])
	eq(s.ends(arc["arc"]), PackedInt64Array([arc["start"], arc["end"]]))
	eq(s.entities().size(), 6, "two points, a circle, two more points and an arc")
	refuses(func(): return s.add_circle_at(Vector2(0, 0), 0), "sketch_add_circle_at: ")
	refuses(func(): return s.add_circle_at(Vector2(0, 0), -1), "sketch_add_circle_at: ")
	eq(s.add_circle_at(Vector2(0, 0), -1), {}, "a refused circle_at answers an empty dictionary")
	refuses(func(): return s.add_arc_at(Vector2(0, 0), Vector2(0, 0), Vector2(0, 5)), "sketch_add_arc_at: ")
	eq(s.entities().size(), 6, "a refused shortcut leaves the sketch unchanged")

func test_a_sketch_ellipse_at_and_elliptical_arc_at_with_a_major_radius():
	var s := CadaclysmSketch.create()
	var e := s.add_ellipse_at(Vector2(0, 0), Vector2(5, 0), 2)
	ok(not e.is_empty(), Cadaclysm.last_error())
	eq(s.kind(e["ellipse"]), "ellipse")
	eq(s.kind(e["centre"]), "point")
	var b: PackedFloat64Array = s.raw_point(e["minor"])
	ok(abs(b[0]) < 1e-6 and abs(b[1] - 2) < 1e-6, "minor point at %s" % b)
	var d := s.major_radius(e["ellipse"], 7)
	ok(d >= 0, Cadaclysm.last_error())
	eq(s.constraint_kind(d), "major_radius")
	var a: PackedFloat64Array = s.raw_point(e["major"])
	var c: PackedFloat64Array = s.raw_point(e["centre"])
	near(Vector2(a[0] - c[0], a[1] - c[1]).length(), 7, 1e-6, "the major radius moved its point")
	eq(s.constraint_kind(s.minor_radius(e["ellipse"], 3)), "minor_radius")
	var arc := s.add_elliptical_arc_at(Vector2(20, 0), Vector2(25, 0), 2, Vector2(25, 0), Vector2(20, 2))
	eq(arc.size(), 6, "centre, major, minor, start, end, arc")
	eq(s.kind(arc["arc"]), "elliptical_arc")
	refuses(func(): return s.add_ellipse_at(Vector2(0, 0), Vector2(0, 0), 1), "sketch_add_ellipse_at: ")
	var p := s.add_point(40, 0)
	var q := s.add_point(44, 0)
	var r := s.add_point(40, 1)
	eq(s.kind(s.add_ellipse(p, q, r)), "ellipse")

func test_a_sketch_fitted_spline_at_reads_its_handles_back():
	var s := CadaclysmSketch.create()
	var f := s.add_fitted_spline_at(PackedVector2Array([Vector2(0, 10), Vector2(5, 14), Vector2(10, 10)]), Vector2(0, 12), null)
	ok(not f.is_empty(), Cadaclysm.last_error())
	eq(s.kind(f["spline"]), "fitted_spline")
	ok(f["start_handle"] != null, "a start handle")
	eq(f["end_handle"], null, "no end handle")
	var points: PackedInt64Array = f["points"]
	eq(points.size(), 3)
	eq(s.spline_handles(f["spline"]), {"start": f["start_handle"], "end": null})
	var plain := s.add_fitted_spline(points)
	eq(s.kind(plain), "fitted_spline")
	eq(s.spline_handles(plain), {"start": null, "end": null})

func test_a_sketch_text_at_round_trips_and_adds_profiles():
	var s := CadaclysmSketch.create()
	var before := s.profiles().size()
	var t := s.add_text_at(Vector2(0, -20), 5, "HI")
	ok(not t.is_empty(), Cadaclysm.last_error())
	eq([s.kind(t["anchor"]), s.kind(t["top"]), s.kind(t["text"])], ["point", "point", "text"])
	eq(s.text(t["text"]), "HI")
	eq(s.text_font(t["text"]), "")
	ok(s.set_text(t["text"], "HIT"), Cadaclysm.last_error())
	eq(s.text(t["text"]), "HIT")
	ok(s.profiles().size() > before, "the glyphs are closed loops")
	eq(s.kind(s.add_text(s.add_point(0, 40), s.add_point(0, 45), "A")), "text")
	refuses(func(): return s.text(t["anchor"]), "sketch_text: ")

func test_equation_curves():
	var helix := CadaclysmNurbsCurve.from_equation("r * cos(2 * pi * t)", "r * sin(2 * pi * t)", "pitch * t", PackedFloat64Array([0, 2]), {"r": 5, "pitch": 3})
	ok(helix != null, Cadaclysm.last_error())
	ok(helix.fit_error != null and helix.fit_error <= 1e-4, str(helix.fit_error))
	ok(helix.samples != null and helix.samples > 100, str(helix.samples))
	eq(Array(helix.domain), [0.0, 2.0])
	ok(all_near(helix.point(0.25), [0, 5, 0.75], 1e-4), str(helix.point(0.25)))
	var length: float = helix.length(1e-9).length
	ok(absf(length / 63.11768183667508 - 1) <= 1e-6, "helix length %.17g" % length)
	eq(CadaclysmNurbsCurve.fit([[0, 0, 0], [1, 1, 0], [2, 0, 0]], 2).samples, null)
	var parabola := CadaclysmNurbsCurve.from_equation("t", "t^2", "0", PackedFloat64Array([-1, 2]), {})
	ok(parabola.fit_error < 1e-12, str(parabola.fit_error))
	ok(all_near(parabola.point(1.5), [1.5, 2.25, 0], 1e-12), str(parabola.point(1.5)))
	var circle := CadaclysmNurbsCurve.from_equation("4 * cos(deg(t))", "4 * sin(deg(t))", "0", PackedFloat64Array([0, 360]), {})
	ok(all_near(circle.point(90), [0, 4, 0], 1e-4), str(circle.point(90)))
	ok(all_near(circle.point(0), circle.point(360), 1e-12), "the seam")
	var framed := CadaclysmNurbsCurve.from_equation("t", "t^2", "0", PackedFloat64Array([0, 2]), {}, 1e-4, 3, -1, 0,
		PackedFloat64Array([10, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0]))
	ok(all_near(framed.point(2), [10, 2, 4], 1e-12), str(framed.point(2)))
	var fitted = CadaclysmProfile.equation("2 * cos(deg(t))", "sin(deg(t))", PackedFloat64Array([0, 360]), {})
	ok(fitted != null, Cadaclysm.last_error())
	ok(fitted["error"] <= 1e-4, str(fitted["error"]))
	near(fitted["profile"].area_properties().area, 2 * PI, 1e-3, "the ellipse's area")
	var s := CadaclysmSketch.create()
	var ids := s.add_equation_curve_at("r * cos(pi * t)", "r * sin(pi * t)", PackedFloat64Array([0, 1]), {"r": 5})
	ok(not ids.is_empty(), Cadaclysm.last_error())
	ok(ids["start"] != ids["end"] and ids["end"] != ids["curve"] and ids["start"] != ids["curve"], str(ids))
	eq(s.kind(ids["curve"]), "equation_curve")
	s.solve()
	var p: Vector2 = s.point(ids["start"])
	ok(v3near(Vector3(p.x, p.y, 0), Vector3(5, 0, 0), 1e-6), str(p))
	refused_as(func(): return CadaclysmNurbsCurve.from_equation("t", "sqrt(0.5 - t)", "0", PackedFloat64Array([0, 1]), {}),
		"nurbs_curve_from_equation: y at t = 0.5: sqrt of a negative number")
	refused_as(func(): return CadaclysmNurbsCurve.from_equation("30 deg", "t", "0", PackedFloat64Array([0, 1]), {}),
		"nurbs_curve_from_equation: x at t = 0: expected a length, got an angle")
	refused(func(): return CadaclysmProfile.equation("t", "sqrt(t - 1)", PackedFloat64Array([0, 2]), {}), "profile_equation: y at t = 0: ")

func test_equation_solids():
	var turn := PackedFloat64Array([0, 2 * PI])
	var torus := {"R": 10, "r": 3}
	var tx := "(R + r * cos(v)) * cos(u)"
	var ty := "(R + r * cos(v)) * sin(u)"
	var tz := "r * sin(v)"
	var sheet := CadaclysmNurbsSurface.from_equation(tx, ty, tz, turn, turn, torus, 1e-4)
	ok(sheet.has("surface"), Cadaclysm.last_error())
	var fit: Dictionary = sheet["report"]
	eq(fit["closed"], [true, true])
	eq(fit["periodic"], [true, true])
	ok(fit["error"] <= 1e-4 and fit["samples"] > 100, str(fit))
	eq(sheet["surface"].fit_error, fit["error"])
	var body := CadaclysmSolid.from_equation(tx, ty, tz, turn, turn, torus, 0.0, 1e-4)
	ok(body.has("body"), Cadaclysm.last_error())
	var want := 2 * PI * PI * 10 * 9
	near(body["body"].mass()["volume"], want, 1e-4 * want, "the torus's volume")
	var ball := CadaclysmSolid.from_equation("4 * sin(v) * cos(u)", "4 * sin(v) * sin(u)", "4 * cos(v)", turn, PackedFloat64Array([0, PI]), {})
	ok(ball.has("body"), Cadaclysm.last_error())
	eq(ball["report"]["poles"], [false, false, true, true])
	eq(ball["body"].fit_error, ball["report"]["error"])
	near(ball["body"].mass()["volume"], 4.0 / 3.0 * PI * 64, 1e-3 * 4.0 / 3.0 * PI * 64, "the sphere's volume")
	refused(func(): return CadaclysmSolid.from_equation("u", "v", "u * v / 4", PackedFloat64Array([0, 4]), PackedFloat64Array([0, 3]), {}),
		"solid_from_equation: the surface is open along u and v: give a thickness")
	var plate := CadaclysmSolid.from_equation("u", "v", "u * v / 4", PackedFloat64Array([0, 4]), PackedFloat64Array([0, 3]), {}, 0.5)
	ok(plate.has("body"), Cadaclysm.last_error())
	var area := 0.0
	for i in 400:
		for j in 400:
			area += sqrt(1 + pow((i + 0.5) / 400.0, 2) + pow((j + 0.5) * 0.75 / 400.0, 2))
	area *= 12.0 / 160000.0
	near(plate["body"].mass()["volume"], area * 0.5, 0.02 * area * 0.5, "the plate's volume")
	var field := CadaclysmNurbsSurface.from_height("x^2 + x * y - y^3 / 4", PackedFloat64Array([-1, 2]), PackedFloat64Array([0, 1]), {})
	ok(field.has("surface"), Cadaclysm.last_error())
	ok(field["report"]["error"] < 1e-9, str(field["report"]))
	eq(field["report"]["closed"], [false, false])
	var block := CadaclysmSolid.from_height("3 + x * y / 10 + sin(x) * sin(y)", PackedFloat64Array([0, PI]), PackedFloat64Array([0, PI]), {}, 0.0, 1e-5)
	ok(block.has("body"), Cadaclysm.last_error())
	near(block["body"].mass()["volume"], 3 * PI * PI + pow(PI * PI / 2, 2) / 10 + 4, 1e-3, "the block's volume")
	refused(func(): return CadaclysmSolid.from_height("sin(x)", PackedFloat64Array([0, 6]), PackedFloat64Array(), {}),
		"solid_from_height: the surface reaches the base z = 0")
	refused(func(): return CadaclysmNurbsSurface.from_equation("u", "sqrt(0.5 - v)", "0", PackedFloat64Array(), PackedFloat64Array(), {}),
		"nurbs_surface_from_equation: ")

func test_implicit_fields_and_lattice_infill():
	var sphere := CadaclysmTriangleMesh.from_implicit("sqrt(x^2 + y^2 + z^2) - r", PackedFloat64Array([-12, -12, -12, 12, 12, 12]), 1.0, {"r": 10})
	ok(sphere.has("mesh"), Cadaclysm.last_error())
	var r: Dictionary = sphere["report"]
	ok(r["closed"] and r["deviation"] < 0.1 and r["triangles"] > 1000 and r["samples"] > 1000, str(r))
	near(r["volume"], 4.0 / 3.0 * PI * 1000, 1e-2 * 4.0 / 3.0 * PI * 1000, "the implicit sphere's volume")
	eq(sphere["mesh"].triangle_count(), r["triangles"])
	# written out: binary STL, fifty bytes a triangle after the 84-byte head; a 3MF zip
	var stl: PackedByteArray = sphere["mesh"].file("stl")
	eq(stl.size(), 84 + 50 * int(r["triangles"]))
	var zip: PackedByteArray = sphere["mesh"].file("3mf", "ball")
	ok(zip.size() > 4 and zip[0] == 0x50 and zip[1] == 0x4B, "the 3MF is a zip")
	var mesh: CadaclysmTriangleMesh = sphere["mesh"]
	refused(func(): return mesh.file("step"), "triangle_mesh_file: format \"step\"")
	var cube := CadaclysmSolid.from_implicit("-1", PackedFloat64Array([0, 0, 0, 8, 6, 4]), 0.7, {}, "planes")
	ok(cube.has("body"), Cadaclysm.last_error())
	eq(cube["body"].face_count, 6)
	near(cube["report"]["volume"], 192, 1e-6, "the box's volume")
	refused(func(): return CadaclysmSolid.from_implicit("-1", PackedFloat64Array([0, 0, 0, 1, 1, 1]), 0.5, {}, "smooth"), "solid_from_implicit: mode")
	refused(func(): return CadaclysmTriangleMesh.from_implicit("-1", PackedFloat64Array([0, 0, 0, 100, 100, 100]), 0.01, {}, 1000),
		"triangle_mesh_from_implicit: ")
	var box := CadaclysmSolid.cuboid(20, 20, 20)
	var infill := box.lattice_infill_mesh(1.5, 8, 1, 0.8)
	ok(infill.has("mesh"), Cadaclysm.last_error())
	ok(infill["report"]["closed"] and infill["report"]["volume"] > 2000 and infill["report"]["volume"] < 8000, str(infill["report"]))
	var solid := box.lattice_infill(1.5, 8, 1, 0.8, "diamond")
	ok(solid.has("body"), Cadaclysm.last_error())
	ok(solid["report"]["closed"], str(solid["report"]))
	near(solid["body"].mass()["volume"], solid["report"]["volume"], 1e-6 * solid["report"]["volume"], "the infill solid's volume")
	refused(func(): return box.lattice_infill_mesh(1.5, 8, 1, 0.8, "honeycomb"), "triangle_mesh_lattice_infill: lattice")
	refused(func(): return box.lattice_infill_mesh(0, 8, 1, 0.8), "triangle_mesh_lattice_infill: wall 0 is not a positive length")

func test_a_sketch_slots_and_arc_slots():
	var s := CadaclysmSketch.create()
	var slot := s.add_slot_at(Vector2(0, 0), Vector2(10, 0), 4)
	ok(not slot.is_empty(), Cadaclysm.last_error())
	var centres: PackedInt64Array = slot["centres"]
	var arcs: PackedInt64Array = slot["arcs"]
	var sides: PackedInt64Array = slot["sides"]
	eq([s.kind(centres[0]), s.kind(centres[1])], ["point", "point"])
	eq([s.kind(arcs[0]), s.kind(arcs[1])], ["arc", "arc"])
	eq([s.kind(sides[0]), s.kind(sides[1])], ["line", "line"])
	eq(s.kind(s.add_slot_centre_at(Vector2(0, 20), Vector2(5, 20), 2)["centreline"]), "line")
	ok(not s.add_slot_overall_at(Vector2(0, 30), Vector2(10, 30), 2).is_empty(), Cadaclysm.last_error())
	var a := s.add_arc_slot_at(Vector2(0, 50), Vector2(5, 50), Vector2(0, 55), 1)
	ok(not a.is_empty(), Cadaclysm.last_error())
	var ids := {}
	for id in [a["centre"], a["ends"][0], a["ends"][1], a["centreline"], a["outer"], a["inner"], a["caps"][0], a["caps"][1]]:
		ids[id] = true
	eq(ids.size(), 8, "eight distinct ids")
	eq(s.kind(s.add_arc_slot_through_at(Vector2(20, 50), Vector2(25, 55), Vector2(30, 50), 1)["outer"]), "arc")
	refuses(func(): return s.add_slot_at(Vector2(0, 0), Vector2(10, 0), 0), "sketch_add_slot_at: ")
	eq(s.add_slot_at(Vector2(0, 0), Vector2(10, 0), 0), {}, "a refused slot answers an empty dictionary")

func test_a_sketch_circle_two_tangents_solves_into_the_corner():
	var s := CadaclysmSketch.create()
	var o := s.add_point(0, 0)
	var x := s.add_line(o, s.add_point(10, 0))
	var y := s.add_line(o, s.add_point(0, 10))
	var k := s.add_circle_two_tangents(x, y, 2, Vector2(3, 3))
	ok(not k.is_empty(), Cadaclysm.last_error())
	var c: PackedFloat64Array = s.raw_point(k["centre"])
	ok(abs(c[0] - 2) < 1e-6 and abs(c[1] - 2) < 1e-6, "centre at %s" % c)
	eq(s.kind(k["circle"]), "circle")
	eq(k["tangents"].size(), 2)
	ok(k["radius"] != null, "a radius dimension")
	var t := s.add_line(s.add_point(0, 6), s.add_point(6, 0))
	var three := s.add_circle_three_tangents(x, y, t, Vector2(1, 1))
	ok(not three.is_empty(), Cadaclysm.last_error())
	eq(three["tangents"].size(), 3)
	eq(three["radius"], null)

func test_a_sketch_split_break_trim_extend_and_offset():
	var s := CadaclysmSketch.create()
	var o := s.add_point(0, 0)
	var x := s.add_line(o, s.add_point(10, 0))
	var y := s.add_line(o, s.add_point(0, 10))
	var sp := s.split(x, Vector2(4, 0))
	ok(not sp.is_empty(), Cadaclysm.last_error())
	var p: PackedFloat64Array = s.raw_point(sp["point"])
	ok(abs(p[0] - 4) < 1e-6 and abs(p[1]) < 1e-6, "joint at %s" % p)
	eq(s.kind(sp["second"]), "line")
	var wall := s.add_line(s.add_point(-5, 20), s.add_point(5, 20))
	var ex := s.extend(y, "end")
	ok(not ex.is_empty(), Cadaclysm.last_error())
	eq(ex["target"], wall)
	var m: PackedFloat64Array = s.raw_point(ex["point"])
	ok(abs(m[0]) < 1e-6 and abs(m[1] - 20) < 1e-6, "moved end at %s" % m)
	var cut := s.add_line(s.add_point(-5, 15), s.add_point(5, 15))
	var pieces := s.break_curve(cut, Vector2(3, 15))
	eq(pieces.size(), 2, Cadaclysm.last_error())
	eq(s.trim(pieces[0], Vector2(-3, 15)), PackedInt64Array())
	refuses(func(): return s.split(x, Vector2(40, 0)), "sketch_split: ")
	refuses(func(): return s.extend(y, "middle"), "sketch_extend: ")
	var r := CadaclysmSketch.create()
	var rect := r.add_rect_at(Vector2(0, 0), Vector2(10, 6))
	var off := r.offset(rect["sides"], -1)
	ok(not off.is_empty(), Cadaclysm.last_error())
	eq(off["copies"].size(), 1)
	eq(off["copies"][0].size(), 4)
	eq(off["connectors"], PackedInt64Array())
	eq(off["dimensions"].size(), 4, "one per copy, the first driving and the others reading it")
	var two := r.offset(rect["sides"].slice(0, 2), 0.5, true)
	eq(two["copies"].size(), 2)
	eq(two["connectors"].size(), 4)
	var inner: int = r.add_circle_at(Vector2(30, 0), 3)["circle"]
	var outer := r.add_circle(r.add_point(31, 0), 4)
	var d := r.concentric_distance(inner, outer, 2)
	eq(r.constraint_kind(d), "concentric_distance")
	near(r.radius(outer) - r.radius(inner), 2, 1e-6, "the radii differ by 2")

func test_a_sketch_close_clears_last_ids():
	var s := CadaclysmSketch.create()
	var rect := sk_rect(s)
	var corners: PackedInt64Array = rect["corners"]
	var sides: PackedInt64Array = rect["sides"]
	s.fix(corners[0])
	s.length(sides[0], 40)
	s.length(sides[1], 30)
	refuses(func(): return s.distance(corners[0], corners[2], 10), "sketch_constrain: over-constrained")
	eq(s.last_ids(), PackedInt64Array([0, 1, 5, 6]), "the conflict's ids, before close")
	s.close()
	eq(s.last_ids(), PackedInt64Array(), "close() empties last_ids")

func test_a_sketch_is_readers_answer_false_without_refusing():
	var s := CadaclysmSketch.create()
	var a := s.add_point(0, 0)
	s.set_construction(a)
	ok(s.is_construction(a), "a construction point")
	for id in [9999, -1, 4294967296]:
		eq(s.is_construction(id), false, "is_construction(%d)" % id)
		eq(Cadaclysm.last_error(), "", "is_construction(%d) is no error" % id)
		eq(s.is_reference(id), false, "is_reference(%d)" % id)
		eq(Cadaclysm.last_error(), "", "is_reference(%d) is no error" % id)
		eq(s.is_joint_tangent(id), false, "is_joint_tangent(%d)" % id)
		eq(Cadaclysm.last_error(), "", "is_joint_tangent(%d) is no error" % id)
	s.close()
	eq(s.is_construction(a), false, "a closed sketch's is_construction")
	refuses(func(): return s.is_construction(a), "sketch: closed")
	refuses(func(): return s.is_reference(a), "sketch: closed")
	refuses(func(): return s.is_joint_tangent(0), "sketch: closed")

# ---- every constraint method: kind, refs in order, value, and the geometry it leaves (so a
# kind sent under another kind's code is caught although it reads back as sent). Read in
# double precision through raw_point.

func sk_every() -> Dictionary:
	var s := CadaclysmSketch.create()
	var x := {"s": s}
	x.a = s.add_point(0, 0)
	x.b = s.add_point(10, 0)
	x.l1 = s.add_line(x.a, x.b)
	x.c = s.add_point(0, 5)
	x.d = s.add_point(10, 6)
	x.l2 = s.add_line(x.c, x.d)
	x.e = s.add_point(30, 0)
	x.c1 = s.add_circle(x.e, 5)
	x.f = s.add_point(30, 20)
	x.c2 = s.add_circle(x.f, 3)
	x.g = s.add_point(50, 0)
	x.bz = s.add_bezier(x.g, Vector2(51, 1), Vector2(52, 1), Vector2(53, 0))
	return x

func sk_p(x: Dictionary, id: int) -> Array:
	var r: PackedFloat64Array = x.s.raw_point(id)
	return [r[0], r[1]]

func sk_sub(u: Array, v: Array) -> Array:
	return [u[0] - v[0], u[1] - v[1]]

func sk_cross(u: Array, v: Array) -> float:
	return u[0] * v[1] - u[1] * v[0]

func sk_dot(u: Array, v: Array) -> float:
	return u[0] * v[0] + u[1] * v[1]

func sk_norm(u: Array) -> float:
	return sqrt(u[0] * u[0] + u[1] * u[1])

func sk_near(u: float, v: float) -> bool:
	return absf(u - v) <= 1e-6

func sk_gap(x: Dictionary, p: int, q: int) -> float:
	return sk_norm(sk_sub(sk_p(x, q), sk_p(x, p)))

func sk_dir(x: Dictionary, line: int) -> Array:
	var ends: PackedInt64Array = x.s.ends(line)
	return sk_sub(sk_p(x, ends[1]), sk_p(x, ends[0]))

func sk_off(x: Dictionary, p: Array, line: int) -> float:   # how far p is from the line
	var ends: PackedInt64Array = x.s.ends(line)
	var u := sk_dir(x, line)
	return absf(sk_cross(u, sk_sub(p, sk_p(x, ends[0])))) / sk_norm(u)

func sk_sine(u: Array, v: Array) -> float:
	return sk_cross(u, v) / (sk_norm(u) * sk_norm(v))

func sk_cosine(u: Array, v: Array) -> float:
	return sk_dot(u, v) / (sk_norm(u) * sk_norm(v))

func sk_r(x: Dictionary, circle: int) -> float:
	return x.s.radius(circle)

func sk_mid(u: Array, v: Array) -> Array:
	return [(u[0] + v[0]) / 2.0, (u[1] + v[1]) / 2.0]

func sk_end_tangent(x: Dictionary, curve: int) -> Array:
	var poles: PackedInt64Array = x.s.ends(curve)
	return sk_sub(sk_p(x, poles[3]), sk_p(x, poles[2]))

func sk_stays_fixed(x: Dictionary) -> bool:
	x.s.drag({x.a: Vector2(3, 3)})
	return sk_norm(sk_p(x, x.a)) <= 1e-9

func test_a_sketch_holds_every_constraint_method_with_its_kind_refs_and_value():
	# kind, value (null: a geometric kind), the call, its refs in order, what the geometry shows
	var rows := [
		["coincident", null, func(x): return x.s.coincident(x.a, x.c), func(x): return [x.a, x.c],
			func(x): return sk_gap(x, x.a, x.c) <= 1e-6],
		["point_on_line", null, func(x): return x.s.point_on_line(x.c, x.l1), func(x): return [x.c, x.l1],
			func(x): return sk_near(sk_off(x, sk_p(x, x.c), x.l1), 0)],
		["point_on_circle", null, func(x): return x.s.point_on_circle(x.a, x.c1), func(x): return [x.a, x.c1],
			func(x): return sk_near(sk_gap(x, x.a, x.e), sk_r(x, x.c1))],
		["horizontal", null, func(x): return x.s.horizontal(x.c, x.d), func(x): return [x.c, x.d],
			func(x): return sk_near(sk_p(x, x.c)[1], sk_p(x, x.d)[1]) and sk_gap(x, x.c, x.d) > 1],
		["vertical", null, func(x): return x.s.vertical(x.a, x.c), func(x): return [x.a, x.c],
			func(x): return sk_near(sk_p(x, x.a)[0], sk_p(x, x.c)[0]) and sk_gap(x, x.a, x.c) > 1],
		["parallel", null, func(x): return x.s.parallel(x.l1, x.l2), func(x): return [x.l1, x.l2],
			func(x): return sk_near(sk_sine(sk_dir(x, x.l1), sk_dir(x, x.l2)), 0)],
		["perpendicular", null, func(x): return x.s.perpendicular(x.l1, x.l2), func(x): return [x.l1, x.l2],
			func(x): return sk_near(sk_cosine(sk_dir(x, x.l1), sk_dir(x, x.l2)), 0)],
		["collinear", null, func(x): return x.s.collinear(x.l1, x.l2), func(x): return [x.l1, x.l2],
			func(x): return sk_near(sk_off(x, sk_p(x, x.c), x.l1), 0) and sk_near(sk_off(x, sk_p(x, x.d), x.l1), 0)],
		["tangent", null, func(x): return x.s.tangent(x.l2, x.c1, "auto"), func(x): return [x.l2, x.c1],
			func(x): return sk_near(sk_off(x, sk_p(x, x.e), x.l2), sk_r(x, x.c1))],
		["tangent_at_end", null, func(x): return x.s.tangent_at_end(x.bz, x.l1, "end"), func(x): return [x.bz, x.l1],
			func(x): return sk_near(sk_sine(sk_end_tangent(x, x.bz), sk_dir(x, x.l1)), 0)],
		["concentric", null, func(x): return x.s.concentric(x.c1, x.c2), func(x): return [x.c1, x.c2],
			func(x): return sk_gap(x, x.e, x.f) <= 1e-6],
		["equal_length", null, func(x): return x.s.equal_length(x.l1, x.l2), func(x): return [x.l1, x.l2],
			func(x): return sk_near(sk_norm(sk_dir(x, x.l1)), sk_norm(sk_dir(x, x.l2)))],
		["equal_radius", null, func(x): return x.s.equal_radius(x.c1, x.c2), func(x): return [x.c1, x.c2],
			func(x): return sk_near(sk_r(x, x.c1), sk_r(x, x.c2))],
		["midpoint", null, func(x): return x.s.midpoint(x.c, x.l1), func(x): return [x.c, x.l1],
			func(x): return sk_norm(sk_sub(sk_p(x, x.c), sk_mid(sk_p(x, x.a), sk_p(x, x.b)))) <= 1e-6],
		["symmetric", null, func(x): return x.s.symmetric(x.c, x.d, x.l1), func(x): return [x.c, x.d, x.l1],
			func(x): return sk_near(sk_off(x, sk_mid(sk_p(x, x.c), sk_p(x, x.d)), x.l1), 0) and sk_near(sk_cosine(sk_sub(sk_p(x, x.d), sk_p(x, x.c)), sk_dir(x, x.l1)), 0)],
		["fix", null, func(x): return x.s.fix(x.a), func(x): return [x.a],
			func(x): return sk_stays_fixed(x)],
		["distance", 12.0, func(x): return x.s.distance(x.a, x.d, 12), func(x): return [x.a, x.d],
			func(x): return sk_near(sk_gap(x, x.a, x.d), 12)],
		["point_line_distance", 4.0, func(x): return x.s.point_line_distance(x.c, x.l1, 4), func(x): return [x.c, x.l1],
			func(x): return sk_near(sk_off(x, sk_p(x, x.c), x.l1), 4)],
		# measured from b's start
		["line_distance", 4.0, func(x): return x.s.line_distance(x.l1, x.l2, 4), func(x): return [x.l1, x.l2],
			func(x): return sk_near(sk_off(x, sk_p(x, x.c), x.l1), 4)],
		["circle_line_distance", 7.0, func(x): return x.s.circle_line_distance(x.c1, x.l1, 7), func(x): return [x.c1, x.l1],
			func(x): return sk_near(sk_off(x, sk_p(x, x.e), x.l1) - sk_r(x, x.c1), 7)],
		["circle_distance", 9.0, func(x): return x.s.circle_distance(x.c1, x.c2, 9), func(x): return [x.c1, x.c2],
			func(x): return sk_near(sk_gap(x, x.e, x.f) - sk_r(x, x.c1) - sk_r(x, x.c2), 9)],
		["horizontal_distance", 8.0, func(x): return x.s.horizontal_distance(x.a, x.d, 8), func(x): return [x.a, x.d],
			func(x): return sk_near(absf(sk_p(x, x.d)[0] - sk_p(x, x.a)[0]), 8)],
		["vertical_distance", 4.0, func(x): return x.s.vertical_distance(x.a, x.d, 4), func(x): return [x.a, x.d],
			func(x): return sk_near(absf(sk_p(x, x.d)[1] - sk_p(x, x.a)[1]), 4)],
		["length", 12.0, func(x): return x.s.length(x.l1, 12), func(x): return [x.l1],
			func(x): return sk_near(sk_norm(sk_dir(x, x.l1)), 12)],
		["angle", 0.5, func(x): return x.s.angle(x.l1, x.l2, 0.5), func(x): return [x.l1, x.l2],
			func(x): return sk_near(absf(atan2(sk_cross(sk_dir(x, x.l1), sk_dir(x, x.l2)), sk_dot(sk_dir(x, x.l1), sk_dir(x, x.l2)))), 0.5)],
		["radius", 6.0, func(x): return x.s.radius_of(x.c1, 6), func(x): return [x.c1],
			func(x): return sk_near(sk_r(x, x.c1), 6)],
		["diameter", 8.0, func(x): return x.s.diameter(x.c1, 8), func(x): return [x.c1],
			func(x): return sk_near(sk_r(x, x.c1), 4)],
	]
	eq(rows.size(), 27, "every constraint method")
	for row in rows:
		var kind: String = row[0]
		var x := sk_every()
		var id: int = row[2].call(x)
		if not ok(id >= 0, "the %s was refused: %s" % [kind, Cadaclysm.last_error()]):
			continue
		eq(x.s.constraint_kind(id), kind, "the %s's kind" % kind)
		eq(x.s.constraint_refs(id), PackedInt64Array(row[3].call(x)), "the %s's refs" % kind)
		eq(x.s.constraint_value(id), row[1], "the %s's value" % kind)
		ok(row[4].call(x), "the %s holds in the geometry" % kind)
	var x := sk_every()
	var h: int = x.s.add_point(70, 0)
	var i: int = x.s.add_point(75, 0)
	var j: int = x.s.add_point(70, 5)
	var arc: int = x.s.add_arc(h, i, j)
	eq(x.s.kind(arc), "arc")
	eq(x.s.centre(arc), h, "the arc's centre")
	eq(x.s.ends(arc), PackedInt64Array([i, j]), "the arc's ends")
	var k: int = x.s.add_point(90, 0)
	var conic: int = x.s.add_conic(k, Vector2(91, 1), Vector2(92, 0), 0.7)
	eq(x.s.kind(conic), "free_curve")
	var ends: PackedInt64Array = x.s.ends(conic)
	eq(ends.size(), 3, "the conic's poles")
	eq(ends[0], k, "the conic starts on its start point")

# ---- the R-tree (r-tree plan 3), at parity with the Python reference's test_rtree_*,
# test_closest_points_and_k_neighbors_match_brute_force and
# test_k_neighbors_reports_a_bad_point_before_a_bad_k, trimmed to what proves the marshalling:
# every field read, every refusal's prefix, the lists' length and order, the handle's lifetime.
# Integer grid coordinates throughout: a Vector3 holds floats.

# The 10 x 10 x 10 grid of unit boxes as [id, [min, max]], id 100 i + 10 j + k, ascending.
func rtree_grid() -> Array:
	var cells := []
	for i in 10:
		for j in 10:
			for k in 10:
				cells.append([100 * i + 10 * j + k, [Vector3(i, j, k), Vector3(i + 1, j + 1, k + 1)]])
	return cells

func rtree_hit_rows(hits: Array) -> Array:
	return hits.map(func(h): return [h.id, h.distance])

func rtree_pair_rows(pairs: Array) -> Array:
	return pairs.map(func(p): return [p.a, p.b])

func rtree_ascending(rows: Array) -> bool:
	for n in range(1, rows.size()):
		var p: Array = rows[n - 1]
		var q: Array = rows[n]
		if not (p[0] < q[0] or (p[0] == q[0] and p[1] <= q[1])):
			return false
	return true

func test_rtree_a_grid_packed_or_grown_answers_alike():
	var cells := rtree_grid()
	var packed := CadaclysmRTree.from_boxes(cells)
	ok(packed != null, Cadaclysm.last_error())
	var grown := CadaclysmRTree.create()
	# grown backwards, each box shape in turn: [min, max], a CadaclysmBox, 6 numbers
	for n in range(cells.size() - 1, -1, -1):
		var id: int = cells[n][0]
		var lo: Vector3 = cells[n][1][0]
		var hi: Vector3 = cells[n][1][1]
		var shapes := [[lo, hi], CadaclysmBox.create(lo, hi), [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z]]
		ok(grown.insert(id, shapes[n % 3]), Cadaclysm.last_error())
	var corner := PackedInt64Array()
	for c in cells:
		var id: int = c[0]
		if id / 100 <= 2 and (id / 10) % 10 <= 2 and id % 10 <= 2:
			corner.append(id)
	eq(corner.size(), 27)
	var answers := []
	for named in [["from_boxes", packed], ["insert", grown]]:
		var name: String = named[0]
		var tree: CadaclysmRTree = named[1]
		eq(tree.count(), 1000, name)
		var b: CadaclysmBox = tree.bounds
		ok(b != null and b.lo == Vector3(0, 0, 0) and b.hi == Vector3(10, 10, 10), name + ": bounds")
		eq(tree.search([Vector3(0, 0, 0), Vector3(2, 2, 2)]), corner, name + ": search")
		var near_hits := tree.nearest(Vector3(-1, -1, -1), 1)
		eq(near_hits.size(), 1, name)
		eq(near_hits[0].id, 0, name)
		near(near_hits[0].distance, sqrt(3.0), 1e-12, name)
		eq(rtree_hit_rows(tree.within(Vector3(0, 0, 0), 0)), [[0, 0.0]], name + ": within 0")
		eq(tree.within([-1, -1, -1], 2.5).map(func(h): return h.id), [0, 1, 10, 100], name + ": by distance then id")
		var pairs := rtree_pair_rows(tree.self_overlaps())
		eq(pairs.size(), (28 * 28 * 28 - 1000) / 2, name)
		ok(pairs.all(func(p): return p[0] < p[1]), name + ": the smaller id first")
		ok(rtree_ascending(pairs), name + ": pairs ascending")
		eq(rtree_pair_rows(tree.self_overlaps(0.5)), pairs, name + ": unit gaps paired at slack 0.5")
		answers.append(pairs)
	eq(answers[0], answers[1], "both trees answer alike")

func test_rtree_two_trees_and_one_tree_against_itself():
	var grid := CadaclysmRTree.from_boxes(rtree_grid())
	var one := CadaclysmRTree.from_boxes([[7, [[4.5, 4.5, 4.5], [5.5, 5.5, 5.5]]]])
	var ids := [444, 445, 454, 455, 544, 545, 554, 555]
	eq(rtree_pair_rows(grid.overlaps(one)), ids.map(func(id): return [id, 7]), "grid against one")
	eq(rtree_pair_rows(one.overlaps(grid, 0)), ids.map(func(id): return [7, id]), "one against grid")
	var twice := rtree_pair_rows(grid.overlaps(grid))
	eq(twice.size(), 1000 + 2 * 10476)
	ok(rtree_ascending(twice), "pairs ascending")

func test_rtree_points_insert_and_remove():
	var points := CadaclysmRTree.from_points([[0, 0, 0], [5, 0, 0], [1, 0, 0], [0, 3, 0]])
	eq(points.count(), 4)
	eq(points.search([[0.9, -0.1, -0.1], [1.1, 0.1, 0.1]]), PackedInt64Array([2]))
	eq(rtree_hit_rows(points.nearest([4, 0, 0], 2)), [[1, 1.0], [2, 3.0]])
	eq(CadaclysmRTree.from_points(PackedVector3Array([Vector3(1, 2, 3)])).count(), 1, "a PackedVector3Array")

	var tree := CadaclysmRTree.create()
	var unit := [Vector3(3, 3, 3), Vector3(4, 4, 4)]
	ok(tree.insert(7, unit))
	ok(tree.insert(7, unit))
	eq(tree.search(unit), PackedInt64Array([7, 7]))
	eq([tree.remove(7, unit), tree.remove(7, unit), tree.remove(7, unit)], [true, true, false])
	eq(Cadaclysm.last_error(), "", "an absent entry is no error")
	ok(tree.insert(7, unit))
	eq(tree.remove(8, unit), false, "another id")
	eq(tree.remove(7, [[3, 3, 3], [4, 4, 4.5]]), false, "another box")
	ok(tree.insert_point(9, Vector3(1, 2, 3)))
	eq(tree.count(), 2)
	var b: CadaclysmBox = tree.bounds
	ok(b.lo == Vector3(1, 2, 3) and b.hi == Vector3(4, 4, 4), "bounds")
	eq(tree.remove_point(9, [1, 2, 3]), true, "a point is removed by the same point")
	eq(tree.remove(7, CadaclysmBox.create(unit[0], unit[1])), true)
	eq(tree.count(), 0)
	eq(tree.bounds, null)
	var largest := (1 << 32) - 1
	ok(tree.insert_point(largest, [1, 2, 3]))
	eq(tree.search([0, 0, 0, 5, 5, 5]), PackedInt64Array([largest]))
	eq(tree.nearest([0, 0, 0], 1)[0].id, largest, "the largest id reads back")
	eq(tree.remove_point(largest, [1, 2, 3]), true)

func test_rtree_closest_points_and_k_neighbors_match_a_brute_force():
	var state := [5]
	var next := func() -> float:
		state[0] = (state[0] * 1664525 + 1013904223) % 4294967296
		return state[0] / 4294967296.0
	var points_of := func(n: int) -> Array:
		var out := []
		for i in n:
			out.append([10.0 * next.call(), 10.0 * next.call(), 10.0 * next.call()])
		return out
	var hay: Array = points_of.call(30)
	var needles: Array = points_of.call(5)
	var distance := func(a: Array, b: Array) -> float:
		return sqrt(pow(a[0] - b[0], 2) + pow(a[1] - b[1], 2) + pow(a[2] - b[2], 2))
	var by_distance := func(q: Array) -> Array:
		var order := range(hay.size())
		var nearer := func(x: int, y: int) -> bool:
			var dx: float = distance.call(hay[x], q)
			var dy: float = distance.call(hay[y], q)
			return dx < dy if dx != dy else x < y
		order.sort_custom(nearer)
		return order
	var closest := CadaclysmBlacksmith.closest_points(hay, needles, 3)
	var knn := CadaclysmBlacksmith.k_neighbors(hay, needles, 4)
	eq(closest.size(), 5)
	eq(knn.size(), 5)
	var some := false
	var all := true
	for n in needles.size():
		var q: Array = needles[n]
		var order: Array = by_distance.call(q)
		var in_limit := order.filter(func(i): return distance.call(hay[i], q) <= 3.0)
		eq(Array(closest[n]), in_limit, "closest points, needle %d" % n)
		eq(Array(knn[n]), order.slice(0, 4), "k neighbors, needle %d" % n)
		some = some or in_limit.size() > 0
		all = all and in_limit.size() == hay.size()
	ok(some and not all, "the limit chose nothing or everything")
	eq(Array(CadaclysmBlacksmith.k_neighbors(hay, needles.slice(0, 2), 500)[1]), by_distance.call(needles[1]), "k over the hay count is every point")
	var empty := CadaclysmBlacksmith.k_neighbors([], needles.slice(0, 2), 3)
	eq(empty.size(), 2, "an empty hay")
	eq(empty[0].size() + empty[1].size(), 0)

func test_rtree_refusals_name_their_call_and_ids_and_k_are_checked_before_the_call():
	var tree := CadaclysmRTree.create()
	var not_a_box := refuses(func(): return tree.insert(1, [[0, 0, 0], [NAN, 1, 1]]), "rtree_insert: ")
	ok(not_a_box.ends_with("is not a box"), not_a_box)
	not_a_box = refuses(func(): return tree.insert(1, [[1, 0, 0], [0, 1, 1]]), "rtree_insert: ")
	ok(not_a_box.ends_with("is not a box"), not_a_box)
	var not_finite := refuses(func(): return tree.insert_point(1, [INF, 0, 0]), "rtree_insert_point: ")
	ok(not_finite.ends_with("is not finite"), not_finite)
	eq(tree.count(), 0, "a refused insert changed the tree")
	refuses(func(): return tree.remove(1, [[1, 0, 0], [0, 1, 1]]), "rtree_remove: ")
	eq(tree.remove(1, [[0, 0, 0], [1, 1, 1]]), false, "absent right after a refusal")
	eq(Cadaclysm.last_error(), "", "an absent entry clears the refusal before it")
	refuses(func(): return tree.search([[0, 0, 0], [NAN, 1, 1]]), "rtree_search: ")
	not_finite = refuses(func(): return tree.within([NAN, 0, 0], 1), "rtree_within: ")
	ok(not_finite.ends_with("is not finite"), not_finite)
	not_finite = refuses(func(): return tree.nearest([NAN, 0, 0], 1), "rtree_nearest: ")
	ok(not_finite.ends_with("is not finite"), not_finite)
	eq(refuses(func(): return tree.within([0, 0, 0], -1), "rtree_within: "), "rtree_within: radius -1 is not a distance")
	eq(refuses(func(): return tree.self_overlaps(NAN), "rtree_self_overlaps: "), "rtree_self_overlaps: slack NaN is not a distance")
	refuses(func(): return tree.overlaps(tree, -0.5), "rtree_overlaps: ")
	eq(refuses(func(): return tree.nearest([0, 0, 0], 1000001), "rtree_nearest: "), "rtree_nearest: k 1000001 is not at most 1000000")
	not_a_box = refuses(func(): return CadaclysmRTree.from_boxes([[1, [[0, 0, 0], [1, 1, 1]]], [2, [[2, 0, 0], [1, 1, 1]]]]), "rtree_from_boxes: entry 1")
	ok(not_a_box.ends_with("is not a box"), not_a_box)
	eq(refuses(func(): return CadaclysmRTree.from_points([[0, 0, 0], [0, NAN, 0]]), "rtree_from_points: "), "rtree_from_points: point 1 is not finite")
	eq(CadaclysmRTree.from_points([[0, 0, 0], [0, NAN, 0]]), null, "a refused tree is null")
	# the shapes, refused here
	refuses(func(): return tree.insert(1, "box"), "rtree_insert: a box is ")
	refuses(func(): return tree.insert(1, [0, 0]), "rtree_insert: a box is ")
	refuses(func(): return tree.within([0, 0], 1), "rtree_within: point: expected 3 numbers")
	refuses(func(): return CadaclysmRTree.from_boxes([7]), "rtree_from_boxes: entry 0 is not an [id, box] pair")

	var origin := [[0, 0, 0]]
	eq(refuses(func(): return CadaclysmBlacksmith.closest_points(origin, origin, -1), "closest_points: "), "closest_points: limit -1 is not a distance")
	eq(refuses(func(): return CadaclysmBlacksmith.closest_points([[0, 0, 0], [NAN, 0, 0]], [[INF, 0, 0]], -1), "closest_points: "), "closest_points: limit -1 is not a distance")
	eq(refuses(func(): return CadaclysmBlacksmith.closest_points(origin, [[NAN, 0, 0]], 1), "closest_points: "), "closest_points: needle point 0 is not finite")
	eq(refuses(func(): return CadaclysmBlacksmith.closest_points([[0, 0, 0], [0, 0, NAN]], [[NAN, 0, 0]], 1), "closest_points: "), "closest_points: hay point 1 is not finite")
	eq(refuses(func(): return CadaclysmBlacksmith.k_neighbors([[0, 0, 0], [INF, 0, 0]], origin, 1000001), "k_neighbors: "), "k_neighbors: hay point 1 is not finite")
	eq(refuses(func(): return CadaclysmBlacksmith.k_neighbors([[0, 0, 0], [INF, 0, 0]], origin, -1), "k_neighbors: "), "k_neighbors: hay point 1 is not finite")
	eq(refuses(func(): return CadaclysmBlacksmith.k_neighbors(origin, origin, 1000001), "k_neighbors: "), "k_neighbors: k 1000001 is not at most 1000000")

	# an int is not a uint32_t: refused before the kernel could wrap it
	for id in [-1, 1 << 32]:
		eq(refuses(func(): return tree.insert(id, [[0, 0, 0], [1, 1, 1]]), "rtree_insert: "), "rtree_insert: id is out of range: %d" % id)
		eq(refuses(func(): return tree.insert_point(id, [0, 0, 0]), "rtree_insert_point: "), "rtree_insert_point: id is out of range: %d" % id)
		eq(refuses(func(): return tree.remove(id, [[0, 0, 0], [1, 1, 1]]), "rtree_remove: "), "rtree_remove: id is out of range: %d" % id)
		eq(refuses(func(): return tree.remove_point(id, [0, 0, 0]), "rtree_remove: "), "rtree_remove: id is out of range: %d" % id)
		eq(refuses(func(): return CadaclysmRTree.from_boxes([[id, [[0, 0, 0], [1, 1, 1]]]]), "rtree_from_boxes: "), "rtree_from_boxes: entry 0: id is out of range: %d" % id)
		eq(refuses(func(): return tree.nearest([0, 0, 0], id), "rtree_nearest: "), "rtree_nearest: k is out of range: %d" % id)
		eq(refuses(func(): return CadaclysmBlacksmith.k_neighbors(origin, origin, id), "k_neighbors: "), "k_neighbors: k is out of range: %d" % id)
	eq(tree.count(), 0, "an id out of range reached the tree")

func test_rtree_an_empty_tree_answers_nothing_and_a_closed_one_refuses():
	var other := CadaclysmRTree.from_boxes(rtree_grid())
	var empty := CadaclysmRTree.create()
	eq(empty.count(), 0)
	eq(empty.bounds, null)
	eq(empty.search([[0, 0, 0], [1, 1, 1]]).size(), 0)
	eq(empty.within([0, 0, 0], 10).size(), 0)
	eq(empty.nearest([0, 0, 0], 3).size(), 0)
	eq(empty.self_overlaps().size(), 0)
	eq(empty.overlaps(other).size(), 0)
	eq(other.overlaps(empty).size(), 0)
	eq(other.nearest([0, 0, 0], 0).size(), 0)
	eq(CadaclysmRTree.from_boxes([]).count(), 0)
	eq(CadaclysmRTree.from_points([]).count(), 0)
	eq(empty.closed, false)
	empty.close()
	empty.close()
	eq(empty.closed, true)
	eq(refuses(func(): return empty.count()), "rtree: closed")
	eq(refuses(func(): return empty.bounds), "rtree: closed")
	eq(refuses(func(): return empty.insert(1, [[0, 0, 0], [1, 1, 1]])), "rtree: closed")
	eq(refuses(func(): return empty.insert_point(1, [0, 0, 0])), "rtree: closed")
	eq(refuses(func(): return empty.remove(1, [[0, 0, 0], [1, 1, 1]])), "rtree: closed")
	eq(refuses(func(): return empty.remove_point(1, [0, 0, 0])), "rtree: closed")
	eq(refuses(func(): return empty.search([0, 0, 0, 1, 1, 1])), "rtree: closed")
	eq(refuses(func(): return empty.within([0, 0, 0], 1)), "rtree: closed")
	eq(refuses(func(): return empty.nearest([0, 0, 0], 1)), "rtree: closed")
	eq(refuses(func(): return empty.self_overlaps()), "rtree: closed")
	eq(refuses(func(): return other.overlaps(empty)), "rtree: closed")
	eq(refuses(func(): return empty.overlaps(other)), "rtree: closed")
	other.close()
	eq(other.closed, true)

# ---- the interpolator, the circumscribed polygon and the merge (wrappers plan, 2026-10-27), at
# parity with the Python reference's test_interpolator_*, test_circumscribed_polygon_touches_its_circle,
# test_merge_* and test_a_merged_body_is_refused_*, trimmed to what proves the marshalling: every
# field read, every refusal's prefix, the lists' length and order, the handle's lifetime.

const INTERP_SQUARES := [0.0, 1.0, 4.0, 9.0, 16.0]
const MERGE_TOLERANCE := 1e-6

# A dimension-1 value's one number.
func interp_one(v: PackedFloat64Array) -> float:
	ok(v.size() == 1, "a dimension-1 value: %s" % v)
	return v[0] if v.size() == 1 else NAN

func test_interpolator_closed_forms_on_the_squares():
	eq([CadaclysmInterpolator.MODE_NEAREST, CadaclysmInterpolator.MODE_LINEAR, CadaclysmInterpolator.MODE_COSINE,
		CadaclysmInterpolator.MODE_CUBIC, CadaclysmInterpolator.MODE_CATMULL_ROM], [0, 1, 2, 3, 4], "the C constants")
	var sq := CadaclysmInterpolator.create(PackedFloat64Array(INTERP_SQUARES))
	ok(sq != null, Cadaclysm.last_error())
	eq(sq.count(), 5)
	eq(sq.dimension, 1)
	eq(sq.cyclic, false)
	for mode in 5:
		for k in 5:
			near(interp_one(sq.at(k, mode)), INTERP_SQUARES[k], 1e-12, "mode %d at %d" % [mode, k])
		near(interp_one(sq.at(-2, mode)), 0.0, 1e-12, "mode %d clamped low" % mode)
		near(interp_one(sq.at(7, mode)), 16.0, 1e-12, "mode %d clamped high" % mode)
	eq(interp_one(sq.nearest(1.5)), 4.0)
	eq(interp_one(sq.nearest(1.49)), 1.0)
	near(interp_one(sq.linear(1.5)), 2.5, 1e-12, "linear")
	near(interp_one(sq.cosine(1.5)), 2.5, 1e-12, "cosine")
	near(interp_one(sq.cosine(1.25)), 1.0 + 3.0 * (1.0 - cos(PI / 4.0)) / 2.0, 1e-12, "cosine at a quarter")
	near(interp_one(sq.cubic(1.5)), 2.0, 1e-12, "cubic")
	near(interp_one(sq.catmull_rom(1.5)), 2.25, 1e-12, "catmull-rom")
	eq(sq.at(1.5), sq.linear(1.5), "linear by default")
	var ring := CadaclysmInterpolator.create(INTERP_SQUARES, 1, true)
	eq(ring.cyclic, true)
	near(interp_one(ring.catmull_rom(5)), interp_one(ring.catmull_rom(0)), 1e-12, "wrapped")
	near(interp_one(ring.linear(-0.5)), 8.0, 1e-12, "halfway from the last sample back to the first")

func test_interpolator_points_and_sample_is_a_loop_of_at():
	var helix := []
	var flat := PackedFloat64Array()
	for k in 9:
		var p := [cos(0.7 * k), sin(0.7 * k), 0.3 * k]
		helix.append(p)
		flat.append_array(PackedFloat64Array(p))
	var h := CadaclysmInterpolator.create(flat, 3)
	ok(h != null, Cadaclysm.last_error())
	eq(h.count(), 9)
	eq(h.dimension, 3)
	ok(all_near(h.at(2), helix[2], 1e-12), "sample 2: %s" % h.at(2))
	eq(h.catmull_rom(2.5).size(), 3)
	var ts := PackedFloat64Array()
	for k in 50:
		ts.append(-1.0 + 10.0 * k / 49.0)
	for mode in 5:
		var looped: Array[PackedFloat64Array] = []
		for t in ts:
			looped.append(h.at(t, mode))
		var sampled := h.sample(ts, mode)
		eq(sampled.size(), 50, "mode %d" % mode)
		eq(sampled, looped, "mode %d: sample is a loop of at" % mode)
	eq(h.sample(PackedFloat64Array()).size(), 0, "no ts")
	var square := CadaclysmInterpolator.create([0, 0, 1, 0, 1, 1, 0, 1], 2, true)
	eq(square.count(), 4)
	eq(square.dimension, 2)
	ok(all_near(square.linear(-0.5), [0.0, 0.5], 1e-12), "back round the corner: %s" % square.linear(-0.5))
	var both := square.sample([0.5, 1.5])
	eq(both.size(), 2)
	ok(both.size() == 2 and all_near(both[0], [0.5, 0.0], 1e-12) and all_near(both[1], [1.0, 0.5], 1e-12), "%s" % [both])

func test_interpolator_refusals_name_their_call_and_a_closed_one_refuses():
	refuses(func(): return CadaclysmInterpolator.create(PackedFloat64Array()), "interpolator_new: no samples")
	eq(CadaclysmInterpolator.create(PackedFloat64Array()), null, "a refused interpolator is null")
	refuses(func(): return CadaclysmInterpolator.create([0, 1, NAN]), "interpolator_new: sample 2 is not finite")
	refuses(func(): return CadaclysmInterpolator.create([0, 1, 2, 3, 4], 2), "interpolator: samples differ in length")
	refuses(func(): return CadaclysmInterpolator.create([0, 1], 0), "interpolator_new: the dimension must be at least 1")
	for d in [-1, 1 << 32]:
		eq(refuses(func(): return CadaclysmInterpolator.create([0, 1], d), "interpolator_new: "), "interpolator_new: dimension is out of range: %d" % d)
	var sq := CadaclysmInterpolator.create(INTERP_SQUARES)
	refuses(func(): return sq.linear(NAN), "interpolator_at: t NaN is not finite")
	eq(sq.linear(NAN).size(), 0, "a refused value is empty")
	refuses(func(): return sq.sample([0, INF]), "interpolator_sample: t 1 (inf) is not finite")
	eq(sq.sample([0, INF]).size(), 0)
	for mode in [5, -1]:
		eq(refuses(func(): return sq.at(1, mode), "interpolator_at: "), "interpolator_at: mode %d is not a mode" % mode)
		eq(refuses(func(): return sq.sample([1], mode), "interpolator_sample: "), "interpolator_sample: mode %d is not a mode" % mode)
		eq(refuses(func(): return sq.sample(PackedFloat64Array(), mode), "interpolator_sample: "), "interpolator_sample: mode %d is not a mode" % mode)
	sq.close()
	sq.close()
	eq(refuses(func(): return sq.count()), "interpolator: closed")
	eq(refuses(func(): return sq.dimension), "interpolator: closed")
	eq(refuses(func(): return sq.cyclic), "interpolator: closed")
	eq(refuses(func(): return sq.at(1)), "interpolator: closed")
	eq(refuses(func(): return sq.linear(1)), "interpolator: closed")
	eq(refuses(func(): return sq.catmull_rom(1)), "interpolator: closed")
	eq(refuses(func(): return sq.sample([1])), "interpolator: closed")

func test_circumscribed_polygon_touches_its_circle():
	var centre := Vector3(2, -1, 0)
	var r := 5.0
	var n := 6
	var hex := CadaclysmProfile.circumscribed_polygon([2, -1], r, n, 0.3)
	ok(hex != null, Cadaclysm.last_error())
	var step := PI / n
	var side := 2.0 * r * tan(step)
	var perimeter := n * side
	near(hex.length(1e-9).length, perimeter, 1e-9 * perimeter, "perimeter")
	for k in n:
		var corner: Vector3 = hex.point_at_length(k * side).point
		near(corner.distance_to(centre), r / cos(step), 1e-5, "corner %d" % k)
		var middle: Vector3 = hex.point_at_length((k + 0.5) * side).point
		near(middle.distance_to(centre), r, 1e-5, "side %d's midpoint" % k)
	var first: Vector3 = hex.point_at_length(0).point
	near(atan2(first.y - centre.y, first.x - centre.x), 0.3, 1e-5, "the first corner at angle")
	eq(refuses(func(): return CadaclysmProfile.circumscribed_polygon([0, 0], 10, 2)),
		"profile_circumscribed_polygon: a polygon has at least 3 sides, not 2")
	# an int is not a uint32_t: refused before the call (a huge count would abort it)
	for sides in [-1, 1 << 32]:
		eq(refuses(func(): return CadaclysmProfile.circumscribed_polygon([0, 0], 10, sides), "profile_circumscribed_polygon: "),
			"profile_circumscribed_polygon: sides is out of range: %d" % sides)

# [cube, the cube merged with itself moved by (1/2, 1/2, 1/2)].
func merge_cube_and_corner() -> Array:
	var a := CadaclysmSolid.cuboid(1, 1, 1)
	return [a, a.merge(a.translate(0.5, 0.5, 0.5), MERGE_TOLERANCE)]

# A region as plain values: index, finite, box corners, [face, sense] rows, shells.
func region_row(r: CadaclysmRegion) -> Array:
	return [r.index, r.finite, r.box.lo, r.box.hi, r.sides.map(func(s): return [s.face, s.sense]), r.shells]

func test_merge_of_two_cubes_at_a_corner_is_the_outside_and_three_cells():
	var m: CadaclysmSolid = merge_cube_and_corner()[1]
	ok(m != null, Cadaclysm.last_error())
	eq(m.face_count, 18)
	var regions := m.regions()
	eq(regions.map(func(r): return r.index), [0, 1, 2, 3])
	eq(regions.map(func(r): return r.finite), [false, true, true, true])
	ok(regions.all(func(r): return r.shells == 1), "one shell each")
	var total := 0
	var covered := {}
	for r in regions:
		var rows: Array = r.sides.map(func(s): return [s.face, s.sense])
		total += rows.size()
		ok(rows.all(func(x): return x[1] == 1 or x[1] == -1), "region %d: a sense neither +1 nor -1: %s" % [r.index, rows])
		for k in range(1, rows.size()):
			var p: Array = rows[k - 1]
			var q: Array = rows[k]
			ok(p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]), "region %d's sides out of order: %s" % [r.index, rows])
		if r.finite:
			for x in rows:
				covered[x[0]] = true
	eq(total, 2 * 18, "each face's two sides")
	var faces := covered.keys()
	faces.sort()
	eq(faces, range(18), "the cells' faces")
	var volumes := []
	var small := -1
	for i in [1, 2, 3]:
		var cell := m.region_solid(i)
		ok(cell != null, Cadaclysm.last_error())
		var v: float = cell.mass()["volume"]
		volumes.append(v)
		if absf(v - 0.125) < 1e-6:
			small = i
	volumes.sort()
	ok(all_near(volumes, [0.125, 0.875, 0.875], 1e-6), "the cells' volumes: %s" % [volumes])
	ok(small > 0, "no 1/8 cell")
	if small > 0:
		var overlap: CadaclysmRegion = regions[small]
		eq(overlap.sides.size(), 6)
		ok(overlap.sides.all(func(s): return s.sense == -1), "inside both, behind its walls")
		ok(v3near(overlap.box.lo, Vector3(0, 0, 0)), "the overlap's low corner: %s" % overlap.box.lo)
		ok(v3near(overlap.box.hi, Vector3(0.5, 0.5, 0.5)), "the overlap's high corner: %s" % overlap.box.hi)
	eq(m.regions().map(region_row), regions.map(region_row), "regions twice")

func test_merge_of_a_ball_in_a_box_is_a_box_cell_with_a_void():
	var m := CadaclysmSolid.cuboid(1, 1, 1).merge(CadaclysmSolid.sphere(0.3), MERGE_TOLERANCE)
	ok(m != null, Cadaclysm.last_error())
	var regions := m.regions()
	eq(regions.size(), 3)
	var ball := 4.0 / 3.0 * PI * pow(0.3, 3)
	var volumes := [m.region_solid(1).mass()["volume"], m.region_solid(2).mass()["volume"]]
	var boxed := 1 if volumes[0] > volumes[1] else 2
	near(volumes[boxed - 1], 1.0 - ball, 1e-6, "the box less the ball")
	near(volumes[2 - boxed], ball, 1e-6, "the ball")
	eq([regions[boxed].shells, regions[3 - boxed].shells], [2, 1])

func test_a_merged_body_is_refused_by_the_manifold_verbs_and_its_cells_are_not():
	var both := merge_cube_and_corner()
	var a: CadaclysmSolid = both[0]
	var m: CadaclysmSolid = both[1]
	refuses(func(): return m.join(a, MERGE_TOLERANCE), "join: the join needs a manifold solid, and this one has edges of three or more faces")
	eq(m.join(a, MERGE_TOLERANCE), null)
	refuses(func(): return m.mass(), "mass_properties: the mass needs a manifold solid")
	eq(refuses(func(): return m.region_solid(0)), "region_solid: region 0 is the infinite region")
	eq(refuses(func(): return m.region_solid(4)), "region_solid: region 4 is not below 4")
	eq(m.region_solid(4), null)
	refuses(func(): return a.merge(a, -1.0), "merge: tolerance must be positive and finite")
	eq(a.merge(a, -1.0), null)
	# an int is not a uint32_t: refused before the call
	for region in [-1, 1 << 32]:
		eq(refuses(func(): return m.region_solid(region), "region_solid: "), "region_solid: region is out of range: %d" % region)
	var cell := m.region_solid(1)
	ok(cell.join(a, MERGE_TOLERANCE).face_count > 0, "a cell is an ordinary solid again")
	var ordinary := a.regions()
	eq(ordinary.size(), 2)
	eq(ordinary[0].sides.size(), 6)
	ok(ordinary[0].sides.all(func(s): return s.sense == 1), "the outside is in front of every face")
	ok(ordinary[1].sides.all(func(s): return s.sense == -1), "the inside is behind them")
	eq(ordinary[1].box.hi, Vector3(0.5, 0.5, 0.5))
	eq(ordinary[0].finite, false)
	var closed := CadaclysmSolid.cuboid(1, 1, 1)
	closed.close()
	eq(refuses(func(): return closed.regions()), "the solid is closed")
	eq(closed.regions().size(), 0)

# ---- rays, triangle trees and a solid's face tree (r-tree plan 6): Python's test_rtree_ray_*,
# test_rtree_from_triangles_* and test_solid_face_tree_*, trimmed. Points as arrays of numbers,
# which keep a double's precision.

func test_rtree_a_ray_through_a_row():
	var cells := []
	for i in 10:
		cells.append([i, [[i, 0, 0], [i + 1, 1, 1]]])
	var row := CadaclysmRTree.from_boxes(cells)
	var start := [-1, 0.5, 0.5]
	var along := []
	for i in 10:
		along.append([i, float(i + 1)])
	eq(rtree_hit_rows(row.ray(start, [1, 0, 0])), along, "entry t per box")
	eq(rtree_hit_rows(row.ray(start, [2, 0, 0], 1)), [[0, 0.5], [1, 1.0]], "t in units of the direction")
	eq(rtree_hit_rows(row.ray(start, [1, 0, 0], 3)), [[0, 1.0], [1, 2.0], [2, 3.0]], "max_t cuts the row")
	eq(rtree_hit_rows(row.ray([2.5, 0.5, 0.5], [1, 0, 0], 1)), [[2, 0.0], [3, 0.5]], "from inside: 0")
	eq(rtree_hit_rows(row.ray([11, 0.5, 0.5], [-1, 0, 0], 2)), [[9, 1.0], [8, 2.0]], "backwards")
	eq(rtree_hit_rows(row.ray(Vector3(11, 0.5, 0.5), Vector3(-1, 0, 0), 2)), [[9, 1.0], [8, 2.0]], "Vector3s")
	eq(row.ray([-1, 1, 0.5], [1, 0, 0]).size(), 10, "grazing the top face counts")
	eq(row.ray([-1, 1 + 1e-12, 0.5], [1, 0, 0]).size(), 0)
	eq(row.ray(start, [1, 0, 0], INF).size(), 10)
	eq(CadaclysmRTree.create().ray(start, [1, 0, 0]).size(), 0, "an empty tree")
	eq(refuses(func(): return row.ray([0, 0, 0], [0, 0, 0]), "rtree_ray: "), "rtree_ray: direction (0, 0, 0) is not a direction")
	eq(refuses(func(): return row.ray([0, 0, 0], [1, 0, 0], -1), "rtree_ray: "), "rtree_ray: max_t -1 is not a distance")
	eq(refuses(func(): return row.ray([0, 0, 0], [1, 0, 0], NAN), "rtree_ray: "), "rtree_ray: max_t NaN is not a distance")
	eq(refuses(func(): return row.ray([NAN, 0, 0], [1, 0, 0]), "rtree_ray: "), "rtree_ray: origin (NaN, 0, 0) is not finite")
	eq(refuses(func(): return row.ray([0, 0, 0], [INF, 0, 0]), "rtree_ray: "), "rtree_ray: direction (inf, 0, 0) is not finite")
	# the shapes, refused here
	refuses(func(): return row.ray([0, 0], [1, 0, 0]), "rtree_ray: origin: expected 3 numbers")
	refuses(func(): return row.ray([0, 0, 0], "x"), "rtree_ray: direction: expected 3 numbers")
	row.close()
	eq(refuses(func(): return row.ray(start, [1, 0, 0])), "rtree: closed")

func test_rtree_from_triangles_boxes_each_triangle():
	var positions := [[0, 0, 0], [2, 0, 0], [0, 3, 0], [NAN, 0, 0], [5, 1, 4]]
	var tree := CadaclysmRTree.from_triangles(positions, [[0, 1, 2], [1, 4, 1]])
	eq(tree.count(), 2)
	var b: CadaclysmBox = tree.bounds
	eq([b.lo, b.hi], [Vector3(0, 0, 0), Vector3(5, 3, 4)], "point 3 is used by no triangle")
	eq(tree.search([1, 1, 0, 1, 1, 0]), PackedInt64Array([0]), "ids are the triangle indices")
	eq(tree.search([4, 0.5, 2, 4, 0.5, 2]), PackedInt64Array([1]))
	eq(rtree_hit_rows(tree.ray([-1, 0.5, 0], [1, 0, 0])), [[0, 1.0], [1, 3.0]])
	var flat := CadaclysmRTree.from_triangles(PackedVector3Array([Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(0, 3, 0)]), PackedInt32Array([0, 1, 2, 2, 1, 0]))
	eq(flat.count(), 2, "packed positions and flat packed indices")
	eq(flat.search([1, 1, 0, 1, 1, 0]), PackedInt64Array([0, 1]))
	eq(CadaclysmRTree.from_triangles([], []).count(), 0)
	var four := [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]]
	eq(refuses(func(): return CadaclysmRTree.from_triangles(four, [[0, 1, 2], [0, 4, 1]]), "rtree_from_triangles: "), "rtree_from_triangles: triangle 1 names point 4 of 4")
	eq(refuses(func(): return CadaclysmRTree.from_triangles([[0, 0, 0], [0, INF, 0]], [[0, 1, 0]]), "rtree_from_triangles: "), "rtree_from_triangles: triangle 0 point 1 is not finite")
	eq(CadaclysmRTree.from_triangles(four, [[0, 1, 2], [0, 4, 1]]), null, "a refused tree is null")
	# the shapes and the index range, refused here
	refuses(func(): return CadaclysmRTree.from_triangles([[0, 0, 0], [1, 1]], [[0, 0, 0]]), "rtree_from_triangles: point 1")
	refuses(func(): return CadaclysmRTree.from_triangles(four, [[0, 1, 2], [0, 1]]), "rtree_from_triangles: triangle 1 is not 3 indices")
	refuses(func(): return CadaclysmRTree.from_triangles(four, PackedInt32Array([0, 1, 2, 0])), "rtree_from_triangles: 4 indices are not whole triangles")
	refuses(func(): return CadaclysmRTree.from_triangles(four, "x"), "rtree_from_triangles: expected an array of triangles")
	for k in [-1, 1 << 32]:
		eq(refuses(func(): return CadaclysmRTree.from_triangles(four, [[0, 1, 2], [0, k, 1]]), "rtree_from_triangles: "), "rtree_from_triangles: triangle 1's index is out of range: %d" % k)
	eq(refuses(func(): return CadaclysmRTree.from_triangles(four, PackedInt64Array([0, 1, -1])), "rtree_from_triangles: "), "rtree_from_triangles: triangle 0's index is out of range: -1")
	refuses(func(): return CadaclysmRTree.from_triangles(four, [[0, 1.5, 2]]), "rtree_from_triangles: triangle 0 is not 3 indices")

func test_rtree_a_cuboids_face_tree():
	var cuboid := CadaclysmSolid.cuboid(3, 4, 5)
	var faces := cuboid.face_tree()
	ok(faces is CadaclysmRTree)
	eq(faces.count(), 6)
	var grow := 5 * 1e-3
	var b: CadaclysmBox = faces.bounds
	ok(b.lo.is_equal_approx(Vector3(-1.5 - grow, -2 - grow, -2.5 - grow)) and b.hi.is_equal_approx(Vector3(1.5 + grow, 2 + grow, 2.5 + grow)), "bounds grown by a thousandth of the extent: %s %s" % [b.lo, b.hi])
	eq(faces.search([[1.4, 1.9, 2.4], [1.6, 2.1, 2.6]]).size(), 3, "three faces at a corner")
	var shot := faces.ray([10, 0, 0], [-1, 0, 0])
	eq(shot.size(), 2)
	near(shot[0].distance, 8.5 - grow, 1e-9)
	near(shot[1].distance, 11.5 - grow, 1e-9)
	# The +x face is the one the ray met first: a face call by that index agrees.
	ok(cuboid.face_frame(shot[0].id).z.is_equal_approx(Vector3(1, 0, 0)), "the +x face first")
	# The tree is its own: it outlives the solid.
	cuboid.close()
	eq(faces.count(), 6)
	eq(refuses(func(): return cuboid.face_tree()), "the solid is closed")
	faces.close()

# ---- wall thickness (wall-thickness plan 2b) ------------------------------------------
# Python's closed forms: a 10 x 10 x 2 plate reads 2, a right wedge's rule 5/sqrt 2 under its
# inscribed ball of 4.1421, two triangles 1 apart read 1. Points come back as Vector3s (floats),
# so positions compare to 1e-5; the figures (thickness, exact_thickness, sphere) are doubles.

const THICK_EPS := 1e-5

func thick_near(a: Vector3, b: Vector3, message := "") -> bool:
	return ok((a - b).length() <= THICK_EPS, "%s %s is not %s" % [message, a, b])

func thick_refuses(f: Callable, prefix: String) -> void:
	var rows = f.call()
	ok(rows == null, "%s returned %s, not null" % [prefix, rows])
	var message := Cadaclysm.last_error()
	ok(message.begins_with(prefix), "expected %s, got %s" % [prefix, message])

# The face of body `body` whose reading at `p` lies at `p`.
func thickness_face_holding(gauge: CadaclysmThicknessGauge, solid: CadaclysmSolid, body: int, p: Vector3) -> int:
	for f in range(solid.face_count):
		var r = gauge.thickness_at(body, f, p, 100.0, 0.5)
		if r != null and (r.point - p).length() < THICK_EPS:
			return f
	ok(false, "no face holds %s" % [p])
	return -1

func thickness_tube() -> CadaclysmSolid:
	var ring := CadaclysmProfile.circle(5.0).with_hole(CadaclysmProfile.circle(4.0))
	return CadaclysmSolid.extrude(ring, at(0), 10.0)

func test_thickness_a_plate_reads_two_at_every_cap_vertex():
	var plate := CadaclysmSolid.cuboid(10, 10, 2)
	var gauge := CadaclysmThicknessGauge.create([plate])
	eq(gauge.body_count, 1)
	near(gauge.tolerance, 0.01, 1e-12)
	eq(gauge.closed, false)
	var rows = gauge.thickness(10.0, 0.5)
	var mesh: CadaclysmThicknessMesh = gauge.mesh(0)
	var caps := 0
	for r in rows:
		ok(r is CadaclysmThickness)
		eq(r.body, 0)
		ok(r.vertex >= 0 and r.vertex < mesh.positions.size(), "vertex %d" % r.vertex)
		eq(mesh.positions[r.vertex], r.point, "the row's vertex is its point")
		if r.has_sphere:
			ok(not is_nan(r.sphere))
		else:
			ok(is_nan(r.sphere))
		if absf(absf(r.point.z) - 1.0) < THICK_EPS and absf(r.opposite.z + r.point.z) < THICK_EPS:
			caps += 1
			near(r.thickness, 2.0, 1e-9, "cap thickness")
			near(r.exact_thickness, 2.0, 1e-9, "cap exact thickness")
			near(r.exact_opposite.z, -r.point.z, THICK_EPS)
			eq(r.knife, false)
			eq(r.opposite_body, 0)
			near(r.raw_point[2], float(r.point.z), 1e-9)
			near(r.raw_opposite[2], -r.raw_point[2], 1e-9)
	ok(caps >= 8, "%d cap rows of %d" % [caps, rows.size()])
	# below the wall nothing reads; the sharp angle defaults to 0
	var none = gauge.thickness(1.0)
	ok(none is Array)
	eq(none.size(), 0)
	eq(gauge.thickness(10.0).size(), rows.size())
	ok(str(rows[0]).begins_with("Thickness("))
	ok(str(gauge).begins_with("ThicknessGauge("))

func test_thickness_gauge_mesh_is_a_copy_that_matches_the_readings():
	var plate := CadaclysmSolid.cuboid(10, 10, 2)
	var gauge := CadaclysmThicknessGauge.create([plate])
	var m: CadaclysmThicknessMesh = gauge.mesh(0)
	var tris := m.faces.size()
	ok(tris >= 12, "triangles %d" % tris)
	eq(m.triangles.size(), 3 * tris)
	ok(m.positions.size() > 0)
	eq(m.normals.size(), m.positions.size())
	for f in m.faces:
		ok(f >= 0 and f < plate.face_count, "face %d" % f)
	for k in m.triangles:
		ok(k >= 0 and k < m.positions.size(), "index %d" % k)
	for n in m.normals:
		near(n.length(), 1.0, THICK_EPS, "unit normal")
	var rows = gauge.thickness(100.0, 0.5)
	eq(rows.size(), m.positions.size())
	for r in rows:
		var t := -1
		for i in range(tris):
			if m.triangles[3 * i] == r.vertex or m.triangles[3 * i + 1] == r.vertex or m.triangles[3 * i + 2] == r.vertex:
				t = i
				break
		ok(t >= 0, "a triangle holds vertex %d" % r.vertex)
		if t >= 0:
			eq(m.faces[t], r.face, "the triangle's face is the row's")
	var message := refuses(func(): return gauge.mesh(1))
	eq(message, "thickness_gauge_mesh: no body 1 -- there are 1")
	gauge.close()
	# copied out: the mesh outlives the gauge, which refuses once closed
	eq(m.positions.size(), rows.size())
	thick_refuses(func(): return gauge.mesh(0), "thickness_gauge: closed")

func test_thickness_at_a_point_reads_one_row_with_no_vertex():
	var plate := CadaclysmSolid.cuboid(10, 10, 2)
	var probe := Vector3(1, 2, 1)
	var gauge := CadaclysmThicknessGauge.create([plate])
	var top := thickness_face_holding(gauge, plate, 0, probe)
	var r = gauge.thickness_at(0, top, probe, 100.0, 0.5)
	ok(r is CadaclysmThickness)
	eq(r.vertex, -1)
	eq([r.body, r.face, r.opposite_body], [0, top, 0])
	eq(r.point, probe)
	near(r.thickness, 2.0, 1e-9)
	near(r.exact_thickness, 2.0, 1e-9)
	near(r.opposite.z, -1.0, THICK_EPS)
	near(r.exact_opposite.z, -1.0, THICK_EPS)
	ok(r.has_sphere)
	near(r.sphere, 2.0, 2 * 0.01)
	# the point as an array of doubles reads the same row
	eq(gauge.thickness_at(0, top, [1.0, 2.0, 1.0], 100.0).thickness, r.thickness)
	# thicker than the maximum: null, and no error
	eq(gauge.thickness_at(0, top, probe, 1.0, 0.5), null)
	eq(Cadaclysm.last_error(), "")
	# the sharp angle defaults to 0
	eq(gauge.thickness_at(0, top, probe, 100.0).thickness, r.thickness)

func test_thickness_at_face_reads_the_plate_and_none_where_nothing_is_found():
	var plate := CadaclysmSolid.cuboid(10, 10, 2)
	var gauge := CadaclysmThicknessGauge.create([plate])
	var top := thickness_face_holding(gauge, plate, 0, Vector3(1, 2, 1))
	var f = gauge.thickness_at_face(0, top, null, 100.0)
	ok(f is CadaclysmFaceThickness)
	near(f.thickness, 2.0, 1e-9)
	eq(f.uniform, true)
	near(f.min, 2.0, 1e-9)
	near(f.max, 2.0, 1e-9)
	ok(str(f).begins_with("FaceThickness("))
	var a = gauge.thickness_at_face(0, top, Vector3(1, 2, 5), 100.0)
	near(a.thickness, 2.0, 1e-9)
	eq(a.min, a.max)
	eq(a.uniform, true)
	eq(gauge.thickness_at_face(0, top, [1.0, 2.0, 5.0], 100.0).thickness, a.thickness)
	# not found: under the maximum, and off the face -- null with no error
	eq(gauge.thickness_at_face(0, top, null, 1.0), null)
	eq(Cadaclysm.last_error(), "")
	eq(gauge.thickness_at_face(0, top, Vector3(50, 2, 5), 100.0), null)
	eq(Cadaclysm.last_error(), "")
	# the one-body convenience: a gauge of its own
	var s = plate.thickness_at_face(top, null, 100.0)
	ok(s is CadaclysmFaceThickness)
	near(s.thickness, 2.0, 1e-9)
	eq(s.uniform, true)
	near(plate.thickness_at_face(top, Vector3(1, 2, 5), 100.0, 0.05).thickness, 2.0, 1e-9)
	eq(plate.thickness_at_face(top, null, 1.0), null)
	eq(Cadaclysm.last_error(), "")

func test_thickness_a_ball_past_the_maximum_is_none():
	var wedge := CadaclysmSolid.extrude(CadaclysmProfile.polygon([[0, 0], [10, 0], [0, 10]]), at(0), 20.0)
	var probe := Vector3(5, 0, 10)
	var gauge := CadaclysmThicknessGauge.create([wedge])
	var f := thickness_face_holding(gauge, wedge, 0, probe)
	var wide = gauge.thickness_at(0, f, probe, 100.0, 0.5)
	ok(wide.has_sphere)
	near(wide.sphere, 2.0 * 5.0 / (1.0 + sqrt(2.0)), 0.01)
	var narrow = gauge.thickness_at(0, f, probe, 4.0, 0.5)
	near(narrow.thickness, 5.0 / sqrt(2.0), 1e-9)
	eq(narrow.has_sphere, false)
	ok(is_nan(narrow.sphere), "no ball is NaN")

func thickness_key(rows: Array) -> Array:
	return rows.map(func(r): return [r.body, r.vertex, r.face, r.thickness, r.opposite_body])

func test_thickness_two_bodies_read_each_other_and_the_one_shot_agrees():
	var slab := CadaclysmSolid.extrude(CadaclysmProfile.polygon([[0, 0], [10, 0], [10, 3], [0, 1]]), at(0), 4.0)
	var tube := thickness_tube()
	var gauge := CadaclysmThicknessGauge.create([slab, tube])
	eq(gauge.body_count, 2)
	var via = gauge.thickness(100.0, 0.5)
	var one = CadaclysmBlacksmith.thickness([slab, tube], 100.0, 0.5)
	ok(one.size() > 0)
	eq(thickness_key(one), thickness_key(via))
	ok(one.any(func(r): return r.body == 0 and r.opposite_body == 1), "the slab reads the tube somewhere")
	ok(one.any(func(r): return r.body == 1 and r.opposite_body == 0), "the tube reads the slab somewhere")
	var none = CadaclysmBlacksmith.thickness([slab], 0.001)
	ok(none is Array)
	eq(none.size(), 0)
	ok(CadaclysmBlacksmith.thickness([slab], 100.0, 0.0, 0.05).size() > 0)

func test_mesh_thickness_two_triangles_one_apart_read_one_across():
	var lower := [[[0, 0, 0], [0, 1, 0], [1, 0, 0]], PackedInt32Array([0, 1, 2])]
	var upper := [[[0, 0, 1], [1, 0, 1], [0, 1, 1]], PackedInt32Array([0, 1, 2])]
	var rows = CadaclysmBlacksmith.mesh_thickness([lower, upper], 10.0, 0.5)
	eq(rows.size(), 6)
	var order := []
	for r in rows:
		ok(r is CadaclysmMeshThickness)
		near(r.thickness, 1.0, 1e-12)
		eq(r.knife, false)
		eq([r.opposite_mesh, r.opposite_triangle], [1 - r.mesh, 0])
		var source: Array = [lower, upper][r.mesh][0][r.vertex]
		thick_near(r.point, Vector3(source[0], source[1], source[2]), "point")
		near(r.raw_point[2], float(source[2]), 1e-12)
		near(r.opposite.z, 1.0 - r.point.z, THICK_EPS)
		near(r.raw_opposite[2], 1.0 - r.raw_point[2], 1e-12)
		near(r.opposite.x, r.point.x, THICK_EPS)
		near(r.opposite.y, r.point.y, THICK_EPS)
		order.append([r.mesh, r.vertex])
	eq(order, [[0, 0], [0, 1], [0, 2], [1, 0], [1, 1], [1, 2]])
	ok(str(rows[0]).begins_with("MeshThickness("))
	# under the gap nothing; no meshes at all, nothing
	var none = CadaclysmBlacksmith.mesh_thickness([lower, upper], 0.5, 0.5)
	ok(none is Array)
	eq(none.size(), 0)
	eq(CadaclysmBlacksmith.mesh_thickness([], 1.0).size(), 0)
	# the other input shapes: packed points, triangles as an array of triples
	var packed := [PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 0, 0)]), [Vector3i(0, 1, 2)]]
	var rows2 = CadaclysmBlacksmith.mesh_thickness([packed, upper], 10.0)
	eq(rows2.size(), 6)
	var rows3 = CadaclysmBlacksmith.mesh_thickness([[[[0, 0, 0], [0, 1, 0], [1, 0, 0]], [[0, 1, 2]]], upper], 10.0)
	eq(rows3.size(), 6)

func test_thickness_refusals_carry_the_calls_prefix():
	var plate := CadaclysmSolid.cuboid(10, 10, 2)
	thick_refuses(func(): return CadaclysmThicknessGauge.create([plate], -1.0), "thickness_gauge_new: the tolerance must be positive and finite")
	var gauge := CadaclysmThicknessGauge.create([plate])
	thick_refuses(func(): return gauge.thickness(0.0), "thickness_gauge_measure: the maximum must be positive and finite")
	thick_refuses(func(): return gauge.thickness(10.0, -0.1), "thickness_gauge_measure: the sharp angle must be zero or positive and finite")
	eq(refuses(func(): return gauge.thickness_at(3, 0, Vector3(1, 2, 1), 10.0)), "thickness_gauge_at: no body 3 -- there are 1")
	eq(refuses(func(): return gauge.thickness_at(0, 99, Vector3(1, 2, 1), 10.0)), "thickness_gauge_at: no face 99 -- the solid has 6 (0 to 5)")
	refuses(func(): return gauge.thickness_at(0, 0, Vector3(1, NAN, 1), 10.0), "thickness_gauge_at: the point must be finite")
	eq(refuses(func(): return gauge.thickness_at(0, 0, [1.0, 2.0], 10.0)), "thickness_gauge_at: a point is 3 numbers, got 2")
	refuses(func(): return gauge.thickness_at(0, 0, "x", 10.0), "thickness_gauge_at: a point is 3 numbers, not")
	eq(refuses(func(): return gauge.thickness_at(-1, 0, Vector3(1, 2, 1), 10.0)), "thickness_gauge_at: body is out of range: -1")
	eq(refuses(func(): return gauge.thickness_at(0, 1 << 32, Vector3(1, 2, 1), 10.0)), "thickness_gauge_at: face is out of range: %d" % (1 << 32))
	eq(refuses(func(): return gauge.thickness_at_face(2, 0, null, 10.0)), "thickness_gauge_face: no body 2 -- there are 1")
	eq(refuses(func(): return gauge.thickness_at_face(0, 99, null, 10.0)), "thickness_gauge_face: no face 99 -- the solid has 6 (0 to 5)")
	refuses(func(): return gauge.thickness_at_face(0, 0, Vector3(INF, 0, 1), 10.0), "thickness_gauge_face: the point must be finite")
	refuses(func(): return gauge.thickness_at_face(0, 0, [1.0], 10.0), "thickness_gauge_face: a point is 3 numbers, got 1")
	refuses(func(): return gauge.thickness_at_face(0, 0, null, 0.0), "thickness_gauge_face: the maximum must be positive and finite")
	eq(refuses(func(): return gauge.thickness_at_face(0, -1, null, 10.0)), "thickness_gauge_face: face is out of range: -1")
	eq(refuses(func(): return gauge.mesh(-1)), "thickness_gauge_mesh: body is out of range: -1")
	gauge.close()
	gauge.close()   # twice is a no-op
	eq(gauge.closed, true)
	eq(gauge.body_count, 0)
	thick_refuses(func(): return gauge.thickness(10.0), "thickness_gauge: closed")
	thick_refuses(func(): return gauge.thickness_at(0, 0, Vector3(1, 2, 1), 10.0), "thickness_gauge: closed")
	thick_refuses(func(): return gauge.thickness_at_face(0, 0, null, 10.0), "thickness_gauge: closed")
	# the conveniences refuse with the gauge call's own prefix
	thick_refuses(func(): return CadaclysmBlacksmith.thickness([plate], -1.0), "thickness_gauge_measure: the maximum must be positive and finite")
	thick_refuses(func(): return CadaclysmBlacksmith.thickness([plate], 10.0, 0.0, INF), "thickness_gauge_new: the tolerance must be positive and finite")
	thick_refuses(func(): return CadaclysmBlacksmith.thickness(["x"], 10.0), "thickness: solids: expected CadaclysmSolids")
	thick_refuses(func(): return plate.thickness_at_face(99, null, 10.0), "thickness_gauge_face: no face 99")
	thick_refuses(func(): return plate.thickness_at_face(0, [1.0, 2.0], 10.0), "thickness_gauge_face: a point is 3 numbers, got 2")
	# mesh_thickness: the kernel's refusals and the wrapper's own
	var lower := [[[0, 0, 0], [0, 1, 0], [1, 0, 0]], PackedInt32Array([0, 1, 2])]
	var upper := [[[0, 0, 1], [1, 0, 1], [0, 1, 1]], PackedInt32Array([0, 1, 2])]
	var meshes := [lower, upper]
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness(meshes, 0.0), "mesh_thickness: the maximum must be positive and finite")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness(meshes, 10.0, -0.5), "mesh_thickness: the sharp angle must be zero or positive and finite")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([[[[0, 0, 0], [1, 0, 0]], PackedInt32Array([0, 1, 2])]], 10.0), "mesh_thickness: a triangle names a position past the mesh")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([[[[0, 0, 0], [1, NAN, 0], [0, 1, 0]], PackedInt32Array([0, 1, 2])]], 10.0), "mesh_thickness: a mesh position is not finite")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([lower, 5], 10.0), "mesh_thickness: mesh 1 is not a [positions, triangles] pair")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([[lower[0]]], 10.0), "mesh_thickness: mesh 0 is not a [positions, triangles] pair")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([[[[0, 0, 0], [1, 0]], PackedInt32Array([0, 1, 2])]], 10.0), "mesh_thickness: mesh 0 position 1 is not three numbers")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([[lower[0], PackedInt32Array([0, 1])]], 10.0), "mesh_thickness: mesh 0 triangle 0 is not three indices")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([[lower[0], PackedInt32Array([0, 1, -2])]], 10.0), "mesh_thickness: mesh 0 triangle 0 is not three indices")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([[lower[0], [[0, 1]]]], 10.0), "mesh_thickness: mesh 0 triangle 0 is not three indices")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([[lower[0], [[0, 1, 4294967296]]]], 10.0), "mesh_thickness: mesh 0 triangle 0 is not three indices")
	thick_refuses(func(): return CadaclysmBlacksmith.mesh_thickness([[lower[0], [[0, 1, 1.5]]]], 10.0), "mesh_thickness: mesh 0 triangle 0 is not three indices")

# ---- identity: ids, origins, history, attributes, edge and vertex references --------
# Python's TestIdentity, ported. Ids are ints, -1 for none (Godot has no null int);
# origins are [operand, id] Arrays; attribute reads are `null` where there is none.

# A 10-cube centred on the origin and a pin through it (radius 2, along z, z -10..10),
# both tracked.
func block_and_pin() -> Array:
	return [CadaclysmSolid.cuboid(10, 10, 10).track(), CadaclysmSolid.cylinder(2, 20).translate(0, 0, -10).track()]

# Face `f`'s outward normal's z, off its reference.
func nz(solid: CadaclysmSolid, f: int) -> float:
	return solid.face_ref(f)[6]

func test_tracking_numbers_faces_and_edges_and_an_untracked_solid_has_no_ids():
	var plain := CadaclysmSolid.cuboid(1, 2, 3)
	eq(plain.is_tracked, false)
	eq(plain.face_id(0), -1, "untracked: none")
	eq(plain.edge_id(0), -1)
	eq(plain.face_origins(0), [])
	var t := plain.track()
	eq(t.is_tracked, true)
	eq(t.track().face_id(5), 6, "a tracked solid comes back as it is")
	eq(range(6).map(func(f): return t.face_id(f)), [1, 2, 3, 4, 5, 6])
	eq(range(12).map(func(e): return t.edge_id(e)), range(1, 13))
	eq([t.face_with_id(4), t.face_with_id(7), t.face_with_id(0)], [3, -1, -1])
	eq([t.edge_with_id(12), t.edge_with_id(13)], [11, -1])
	eq(t.face_origins(2), [[0, 3]])
	eq(t.edge_origins(11), [[0, 12]])
	eq(refuses(func(): return t.face_id(6)), "face_id: face 6 of 6")
	eq(t.face_id(6), -1)
	eq(refuses(func(): return t.face_origins(6)), "face_origin_count: face 6 of 6")
	eq(refuses(func(): return t.edge_id(12)), "edge_id: edge 12 of 12")

func test_a_cuts_origins_and_history():
	var bp := block_and_pin()
	var block: CadaclysmSolid = bp[0]
	var pin: CadaclysmSolid = bp[1]
	var wall: int = count_faces(pin, "cylinder")[0]
	var wall_id := pin.face_id(wall)
	var caps := []
	for f in pin.face_count:
		if f != wall:
			caps.append([1, pin.face_id(f)])
	var cut := block.cut(pin)
	var bore: int = count_faces(cut, "cylinder")[0]
	eq(cut.face_origins(bore), [[1, wall_id]], "the bore came from the pin's wall")
	eq(cut.face_id(bore), 7, "renumbered: the wall's id is the box's")
	for f in cut.face_count:
		if f != bore:
			eq(cut.face_origins(f), [[0, cut.face_id(f)]], "the box's own")
	var h := cut.history([block, pin])
	ok(h is CadaclysmHistory)
	eq(h.kept, range(1, 7).map(func(k): return [[0, k], k]), "the box's six kept")
	eq(h.modified, [[[1, wall_id], [7]]], "the bore modified")
	eq(h.generated, [])
	eq(h.deleted, caps, "the pin's two caps deleted")
	eq(str(h), "History(kept=6, modified=1, generated=0, deleted=2)")
	var e := cut.edge_history([block, pin])
	# The pin's two rims gone, the bore's two new, the pin's seam cut down to the bore's (re-pinned 2026-11-16: the exact route keeps the pin's seam).
	eq([e.kept.size(), e.deleted, e.generated.size(), e.modified], [12, [[1, 1], [1, 3]], 2, [[[1, 2], [15]]]])
	eq(refuses(func(): return cut.history([block, CadaclysmSolid.cuboid(1, 1, 1)])), "history: input 1 is not tracked")
	eq(cut.history([block, CadaclysmSolid.cuboid(1, 1, 1)]), null)
	ok(refuses(func(): return cut.history([block])).begins_with("history: face "), Cadaclysm.last_error())
	ok(Cadaclysm.last_error().contains(" names operand 1"), Cadaclysm.last_error())
	eq(refuses(func(): return CadaclysmSolid.cuboid(1, 1, 1).edge_history([block])), "edge_history: the result is not tracked")

func test_a_union_renumbers_the_second_operands_clashing_ids():
	var a := CadaclysmSolid.cuboid(10, 10, 10).track()
	var b := CadaclysmSolid.cuboid(10, 10, 10).translate(5, 5, 5).track()
	var joined := a.join(b)
	eq(joined.face_count, 12)
	var firsts := []
	var seconds := []
	var theirs := []
	for f in joined.face_count:
		var o: Array = joined.face_origins(f)[0]
		if o[0] == 0:
			eq(joined.face_id(f), o[1])
			firsts.append(o[1])
		else:
			seconds.append(joined.face_id(f))
			theirs.append(o[1])
	firsts.sort()
	theirs.sort()
	eq(firsts, [1, 2, 3, 4, 5, 6])
	eq(seconds, [7, 8, 9, 10, 11, 12], "renumbered in face order")
	eq(theirs, [1, 2, 3, 4, 5, 6], "their origins name operand 1's own ids")

func test_a_split_halves_the_sides_and_its_bodies_keep_the_splits_origins():
	var block := CadaclysmSolid.cuboid(2, 4, 6).track()
	var pieces := block.split_by_plane(XY)
	eq(pieces.size(), 2)
	var halves := {}
	for f in 6:
		if absf(nz(block, f)) < 0.5:
			halves[block.face_id(f)] = []
	eq(halves.size(), 4)
	var cut_faces := 0
	var caps := 0
	for piece in pieces:
		for f in piece.face_count:
			var o: Array = piece.face_origins(f)
			var id := piece.face_id(f)
			if o.is_empty():
				ok(id > 6, "a cut face is generated, with a fresh id")
				cut_faces += 1
			elif halves.has(o[0][1]):
				eq(o, [[0, o[0][1]]])
				halves[o[0][1]].append(id)
			else:
				eq(o, [[0, id]], "a cap is kept")
				caps += 1
	eq([cut_faces, caps], [2, 2])
	for s in halves:
		var ids: Array = halves[s]
		ok(ids.size() == 2 and ids.count(s) == 1, "side %d in two, one half keeping its id: %s" % [s, ids])
	for piece in pieces:
		var h := piece.history([block])
		eq([h.generated.size(), h.deleted.size()], [1, 1], "its cut face generated, the other body's cap deleted")

func test_a_fillets_round_is_generated():
	var block := CadaclysmSolid.cuboid(10, 10, 10).track()
	var rounded := block.fillet([0], 1.0)
	eq(rounded.face_count, 7)
	var round_: int = range(rounded.face_count).filter(func(f): return rounded.face_kind(f) != "plane")[0]
	eq(rounded.face_origins(round_), [])
	eq(rounded.face_id(round_), 7)
	var h := rounded.history([block])
	eq(h.generated, [7])
	eq(h.kept.size(), 6)
	eq(rounded.edge_with_id(1), -1, "the rounded edge is gone")

func test_a_flush_join_merged_names_one_origin_per_input():
	var a := CadaclysmSolid.cuboid(10, 10, 10).track()
	var b := CadaclysmSolid.cuboid(4, 10, 10).translate(7, 0, 0).track()
	var merged := a.join(b, 0.05, true)
	eq(merged.face_count, 6)
	var two := 0
	for f in merged.face_count:
		var o: Array = merged.face_origins(f)
		if absf(merged.face_ref(f)[4]) < 0.5:
			# The four faces along x: one origin in each box, [0, id] and [1, id].
			eq(o.map(func(p): return p[0]), [0, 1], "face %d: %s" % [f, o])
			if o.size() == 2:
				ok(a.face_with_id(o[0][1]) != -1 and b.face_with_id(o[1][1]) != -1, str(o))
			two += 1
		else:
			eq(o.size(), 1, "face %d: %s" % [f, o])
	eq(two, 4)
	var h := merged.history([a, b])
	eq(h.generated, [])
	eq(h.deleted.size(), 2, "the two flush faces")
	eq(h.modified.filter(func(m): return m[1].size() == 1 and m[0][0] == 1).size(), 4)

func test_the_same_chain_twice_numbers_the_same():
	var run := func() -> Array:
		var bp := block_and_pin()
		var cut: CadaclysmSolid = bp[0].cut(bp[1])
		var line: int = cut.edge_rows.filter(func(e): return e.kind == "line")[0].index
		var r := cut.fillet([line], 1.0)
		return [range(r.face_count).map(func(f): return r.face_id(f)), range(r.edge_rows.size()).map(func(e): return r.edge_id(e))]
	var first: Array = run.call()
	ok(not first[0].has(-1) and not first[1].has(-1), "every face and edge has an id")
	eq(run.call(), first)

func test_attributes_are_set_read_listed_and_refused():
	var s := CadaclysmSolid.cuboid(1, 2, 3).with_attribute("material", "steel")
	eq(s.is_tracked, true, "an attribute rides with the ids")
	eq(s.attribute("material"), "steel")
	eq(s.attribute("absent"), null)
	eq(s.attributes, {"material": "steel"})
	ok(s.attributes.is_read_only(), "read-only")
	var both := s.with_attributes({"zeta": "1", "alpha": "2"})
	eq(both.attributes.keys(), ["alpha", "material", "zeta"], "in key order")
	eq(both.attributes.values(), ["2", "steel", "1"])
	var text := "acciaio inossidabile è ☃ 🔧"
	eq(s.with_attribute("m", text).attribute("m"), text)
	eq(s.with_attribute("empty", "").attribute("empty"), "")
	eq(refuses(func(): return s.with_attribute("", "x")), "with_attribute: the key is empty")
	eq(s.with_attribute("", "x"), null)
	eq(s.without_attribute("absent").attributes, {"material": "steel"})
	eq(s.without_attribute("material").attributes, {})
	eq(CadaclysmSolid.cuboid(1, 1, 1).attributes, {})
	eq(s.with_attributes({}).attributes, {"material": "steel"}, "no attributes: an equal solid")
	refuses(func(): return s.with_attributes({"a": 1}), "with_attributes: keys and values are Strings")

# PMI on a solid (Python's test_pmi_rides_with_a_solid_through_a_cut): a cube, datum A on its
# bottom, flatness 0.05 on its top, a pin cut through the middle -- both items still there, the
# flatness on the bored top.
func test_pmi_rides_with_a_solid_through_a_cut():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var marked := cube.with_datum(cube.faces().min(UP).one(), "A").with_tolerance("flatness", [cube.faces().max(UP).one()], [], 0.05)
	var cut := marked.cut(CadaclysmSolid.cylinder(2, 20).translate(0, 0, -10))
	var items: Array = cut.pmi
	eq(items.size(), 2)
	if items.size() != 2:
		return
	var datum: CadaclysmPmi = items[0]
	var flatness: CadaclysmPmi = items[1]
	eq([datum.kind, datum.label], ["datum", "A"])
	eq([flatness.kind, flatness.type_name, flatness.callout], ["tolerance", "flatness", char(0x23e5) + " 0.05"])
	eq(datum.targets, [[0, "face", cut.faces().min(UP).one(), 0]])
	eq(flatness.targets, [[0, "face", cut.faces().max(UP).one(), 0]])
	eq(flatness.value, 0.05)
	ok(is_nan(flatness.lower), "no bound")
	eq([flatness.datums, flatness.polylines], [[], []])
	eq(cube.pmi, [])
	var ends := [cube.faces().min(RIGHT_X).one(), cube.faces().max(RIGHT_X).one()]
	var noted := cube.with_dimension("linear_distance", ends, [], 1, 10, -0.1, 0.1).with_note([], [3], "deburr")
	eq(noted.pmi.map(func(p): return p.callout), ["10 " + char(0xb1) + "0.1", "deburr"])
	eq(noted.pmi[0].targets, [[0, "face", ends[0], 0], [0, "face", ends[1], 1]])
	eq(noted.pmi[1].targets, [[0, "edge", 3, 0]])
	eq(noted.without_pmi(0).pmi.map(func(p): return p.kind), ["note"])
	var framed := marked.with_tolerance("perpendicularity", [ends[0]], [], 0.1, PackedStringArray(["A"]))
	eq(framed.pmi[2].datums.size(), 1)
	ok(refuses(func(): return framed.without_pmi(0)).contains("remove the tolerance first"), "a named datum stays")
	ok(refuses(func(): return cube.with_tolerance("wobbliness", [0], [], 0.05)).begins_with("with_tolerance: \"wobbliness\""), "an unknown class")

# Python's test_a_tolerance_held_per_unit.
func test_a_tolerance_held_per_unit():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var flat := cube.with_tolerance("flatness", [cube.faces().max(UP).one()], [], 0.05)
	var square := flat.with_pmi_unit(0, "square", 2.5)
	var item: CadaclysmPmi = square.pmi[0]
	eq([item.callout, item.unit_area, item.unit_size], [char(0x23e5) + " 0.05/2.5" + char(0xd7) + "2.5", "square", 2.5])
	ok(is_nan(item.unit_second_size), "a square has no second size")
	eq(flat.with_pmi_unit(0, "rectangular", 2, 4).pmi[0].callout, char(0x23e5) + " 0.05/2" + char(0xd7) + "4")
	eq(flat.with_pmi_unit(0, "", 15).pmi[0].callout, char(0x23e5) + " 0.05/15")
	eq(flat.with_pmi_unit(0, "circular", 3).pmi[0].callout, char(0x23e5) + " 0.05/" + char(0x2300) + "3")
	var cleared: CadaclysmPmi = square.with_pmi_unit(0).pmi[0]
	eq([cleared.callout, cleared.unit_area], [char(0x23e5) + " 0.05", ""])
	ok(is_nan(cleared.unit_size) and is_nan(flat.pmi[0].unit_size), "no unit")
	ok(refuses(func(): return flat.with_pmi_unit(0, "rectangular", 2)).begins_with("with_pmi_unit: a rectangle takes a second size"), "a rectangle's second side")
	ok(refuses(func(): return flat.with_pmi_unit(1, "square", 2)).begins_with("with_pmi_unit: item 1 is not one of"), "past the items")

# A NIST PMI fixture: this checkout's steptools-fixtures/nist-pmi, else the main checkout's a
# worktree's .git file leads to; "" (a skip) where neither has it.
func nist(name: String) -> String:
	var r := root()
	if r == "":
		return ""
	var direct := r.path_join("steptools-fixtures/nist-pmi").path_join(name)
	if FileAccess.file_exists(direct):
		return direct
	var git := FileAccess.get_file_as_string(r.path_join(".git"))
	if not git.begins_with("gitdir:"):
		return ""
	var gitdir := git.trim_prefix("gitdir:").strip_edges()
	if gitdir.is_relative_path():
		gitdir = r.path_join(gitdir)
	var common := FileAccess.get_file_as_string(gitdir.path_join("commondir")).strip_edges()
	if common == "":
		return ""
	var main := gitdir.path_join(common).simplify_path().get_base_dir()
	var path := main.path_join("steptools-fixtures/nist-pmi").path_join(name)
	return path if FileAccess.file_exists(path) else ""

# NIST FTC-10's per-unit straightness comes with from_node, its unit with it.
func test_from_node_keeps_a_per_unit_tolerance():
	var path := nist("nist_ftc_10_asme1_ap242-e2.stp")
	if path == "":
		return
	var scene := CadaclysmScene.open_with(path, {"convention": "native"})
	var per: Array = scene.pmi.filter(func(p): return not is_nan(p.unit_size))
	ok(per.size() > 0, "a per-unit item")
	if per.is_empty():
		return
	eq(per[0].callout, char(0x23e4) + " 0.2/15")
	var solid := CadaclysmSolid.from_node(scene.node(per[0].targets[0][0]), false)
	scene.close()
	var carried: Array = solid.pmi.filter(func(p): return not is_nan(p.unit_size))
	eq(carried.map(func(p): return [p.callout, p.unit_size, p.unit_area]), [[char(0x23e4) + " 0.2/15", 15.0, ""]])

# Python's test_a_saved_view_rides_with_a_solid.
func test_a_saved_view_rides_with_a_solid():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var top := cube.faces().max(UP).one()
	var bottom := cube.faces().min(UP).one()
	var marked := cube.with_datum(bottom, "A").with_tolerance("flatness", [top], [], 0.05)
	var viewed := marked.with_pmi_view("MBD_A", Vector3(0, 0, 50), Vector3(0, 0, -1), Vector3(0, 1, 0), false, 40, 20, 15,
		NAN, 90, PackedVector3Array([Vector3(0, 0, 0), Vector3(2, 0, 0)]), PackedInt64Array([1, 0]))
	ok(viewed != null, Cadaclysm.last_error())
	if viewed == null:
		return
	var views: Array = viewed.pmi_views
	eq(views.size(), 1)
	var view: CadaclysmPmiView = views[0]
	eq([view.index, view.name, view.eye, view.direction, view.up], [0, "MBD_A", Vector3(0, 0, 50), Vector3(0, 0, -1), Vector3(0, 1, 0)])
	eq([view.perspective, view.view_plane_distance, view.window_width, view.window_height], [false, 40.0, 20.0, 15.0])
	ok(is_nan(view.front_clip) and view.back_clip == 90.0, "the clipping distances")
	eq(view.items, PackedInt64Array([0, 1]))
	eq(view.clip_planes, [{"point": Vector3(0, 0, 0), "normal": Vector3(1, 0, 0)}])
	eq(marked.pmi_views, [])
	var moved: CadaclysmPmiView = viewed.translate(5, 0, 0).pmi_views[0]
	ok(moved.eye.is_equal_approx(Vector3(5, 0, 50)) and moved.clip_planes[0]["point"].is_equal_approx(Vector3(5, 0, 0)), "a move moves it")
	var pin := CadaclysmSolid.cylinder(2, 20).translate(0, 0, -10)
	eq(viewed.cut(pin).pmi_views[0].items, PackedInt64Array([0, 1]))
	eq(viewed.without_pmi(0).pmi_views[0].items, PackedInt64Array([0]))
	eq(viewed.without_pmi_view(0).pmi_views, [])
	refused(func(): return marked.with_pmi_view("x", Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0, 1, 0), false, 0, 0, 0, NAN, NAN, PackedVector3Array(), PackedInt64Array([2])),
		"with_pmi_view: item 2 is not one of the solid's 2")
	refused(func(): return marked.with_pmi_view("x", Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0, 0, 2)), "with_pmi_view: up lies along the direction")
	refused(func(): return marked.without_pmi_view(0), "without_pmi_view:")

# Python's test_a_saved_view_is_written_to_step_and_read_back.
func test_a_saved_view_is_written_to_step_and_read_back():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var viewed := cube.with_tolerance("flatness", [cube.faces().max(UP).one()], [], 0.05).with_pmi_view("Section",
		Vector3(30, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), true, 30, 12, 12, 1, NAN,
		PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0)]), PackedInt64Array([0]))
	var path := ProjectSettings.globalize_path("user://cadaclysm-viewed.stp")
	ok(viewed.step(path), Cadaclysm.last_error())
	var scene := CadaclysmScene.open_with(path, {"convention": "native"})
	ok(scene != null, Cadaclysm.last_error())
	if scene == null:
		return
	var views: Array = scene.pmi_views
	eq(views.size(), 1)
	if views.size() == 1:
		var view: CadaclysmPmiView = views[0]
		eq([view.name, view.perspective, view.front_clip], ["Section", true, 1.0])
		ok(is_nan(view.back_clip), "no back clipping")
		ok(view.eye.is_equal_approx(Vector3(30, 0, 0)) and view.direction.is_equal_approx(Vector3(-1, 0, 0)) and view.up.is_equal_approx(Vector3(0, 0, 1)), "the camera")
		eq(Array(view.items).map(func(i): return scene.pmi[i].callout), [char(0x23e5) + " 0.05"])
		eq(view.clip_planes.size(), 1)
		ok(view.clip_planes[0]["normal"].is_equal_approx(Vector3(1, 0, 0)), "the plane's normal")
	var back := CadaclysmSolid.from_node(scene.node(scene.pmi[0].targets[0][0]))
	scene.close()
	var kept: Array = back.pmi_views
	eq(kept.map(func(v): return [v.name, v.items, v.perspective]), [["Section", PackedInt64Array([0]), true]])
	ok(kept[0].eye.is_equal_approx(Vector3(30, 0, 0)), "the eye kept")

# Python's test_from_node_keeps_the_files_views: NIST FTC-11's views on its one body, MBD_B
# with its section plane.
func test_from_node_keeps_the_files_views():
	var path := nist("nist_ftc_11_asme1_ap242-e2.stp")
	if path == "":
		return
	var scene := CadaclysmScene.open_with(path, {"convention": "native"})
	var theirs: Array = scene.pmi_views
	var solid := CadaclysmSolid.from_node(scene.node(scene.pmi[0].targets[0][0]), false)
	scene.close()
	var ours: Array = solid.pmi_views
	eq(ours.map(func(v): return v.name), theirs.map(func(v): return v.name))
	var section: Array = ours.filter(func(v): return v.name == "MBD_B")
	eq(section.size(), 1)
	if section.size() == 1:
		eq(section[0].clip_planes.size(), 1)
		ok(section[0].clip_planes[0]["normal"].is_equal_approx(Vector3(1, 0, 0)), "the section plane's normal")
	ok(ours.map(func(v): return v.items.size()).reduce(func(a, b): return a + b, 0) > 0, "the views show items")

# samples/pmi-block.stp's three items come with from_node, on the reader's faces.
func test_from_node_keeps_the_files_pmi():
	var path := fixture("samples/pmi-block.stp")
	if path == "":
		return
	var scene := CadaclysmScene.open_with(path, {"convention": "native"})
	var theirs: Array = scene.pmi
	var solid := CadaclysmSolid.from_node(scene.node(theirs[0].targets[0][0]), false)
	scene.close()
	var ours: Array = solid.pmi
	eq(ours.map(func(p): return p.callout), ["A", char(0x23e5) + " 0.05", "20 " + char(0xb1) + "0.1"])
	for i in range(mini(ours.size(), theirs.size())):
		eq(ours[i].targets, theirs[i].targets.map(func(t): return [0, t[1], t[2], t[3]]))

func test_face_attributes_survive_a_translate_and_a_split():
	var block := CadaclysmSolid.cuboid(10, 10, 10)
	var side: int = range(6).filter(func(f): return absf(nz(block, f)) < 0.5)[0]
	var s := block.with_face_attribute(side, "finish", "ground")
	eq(s.face_attribute(side, "finish"), "ground")
	var other := (side + 1) % 6
	eq(s.face_attribute(other, "finish"), null)
	eq(s.face_attributes(other), {})
	eq(s.face_attributes(side), {"finish": "ground"})
	ok(s.face_attributes(side).is_read_only(), "read-only")
	var two := s.with_face_attributes(side, {"b": "1", "a": "2"})
	eq(two.face_attributes(side).keys(), ["a", "b", "finish"])
	eq(s.without_face_attribute(side, "finish").face_attributes(side), {})
	eq(s.translate(5, 0, 0).face_attribute(side, "finish"), "ground")
	eq(refuses(func(): return s.face_attribute(6, "finish")), "face_attribute: face 6 is not one of the solid's 6")
	eq(refuses(func(): return s.with_face_attribute(side, "", "x")), "with_face_attribute: the key is empty")
	# A split face's pieces keep their parent's attributes.
	var side_id := s.face_id(side)
	var found := []
	for p in s.split_by_plane(XY):
		for f in p.face_count:
			if p.face_origins(f).has([0, side_id]):
				found.append(p.face_attribute(f, "finish"))
	eq(found, ["ground", "ground"])

func test_a_solids_attributes_reach_step():
	var text := CadaclysmSolid.cuboid(1, 2, 3).with_attribute("material", "steel").step_text()
	eq(text.count("PROPERTY_DEFINITION('material','user defined attribute',"), 1)
	ok(text.contains("DESCRIPTIVE_REPRESENTATION_ITEM('material','steel')"), "the value written")
	ok(text.split("ENDSEC;")[0].contains("AP242"), "the header names the AP242 schema")

func test_edges_are_found_again_after_a_stretch_and_vertices_after_a_move():
	var box := CadaclysmSolid.cuboid(10, 10, 10)
	var long := CadaclysmSolid.cuboid(11, 10, 10)
	var n := box.edge_rows.size()
	var refs := range(n).map(func(e): return box.edge_ref(e))
	ok(refs.all(func(r): return r is PackedFloat64Array and r.size() == 15), "fifteen doubles each")
	var found := refs.map(func(r): return long.find_edge(r))
	var sorted := found.duplicate()
	sorted.sort()
	eq(sorted, range(n), "a permutation of all twelve: %s" % [found])
	for i in n:
		var r: PackedFloat64Array = refs[i]
		var tangent := long.edge_ref(found[i]).slice(4, 7)
		ok(absf(r[4] * tangent[0] + r[5] * tangent[1] + r[6] * tangent[2]) > 0.99, "tangents parallel")
	var bad: PackedFloat64Array = refs[0].duplicate()
	bad[1] = NAN
	eq(refuses(func(): return box.find_edge(bad)), "find_edge: an edge reference is fifteen finite numbers")
	eq(box.find_edge(bad), -1)
	eq(refuses(func(): return box.find_edge(refs[0].slice(0, 14))), "find_edge: an edge reference is fifteen finite numbers")
	eq(refuses(func(): return box.edge_ref(12)), "edge_ref: edge 12 of 12")
	eq(box.edge_ref(12), PackedFloat64Array())
	eq(box.vertex_count, 8)
	var moved := box.translate(1e-4, 0, 0)
	for v in 8:
		var p := box.vertex_ref(v)
		eq(p.size(), 3)
		eq(moved.find_vertex(p), v)
	eq(box.find_vertex([100.0, 0.0, 0.0]), -1, "none that near")
	eq(Cadaclysm.last_error(), "", "none is not an error")
	ok(refuses(func(): return box.find_vertex([0.0, 0.0, NAN])).begins_with("find_vertex: "), Cadaclysm.last_error())

# ---- CadaclysmNurbsCurve: curves in space (Python's NurbsCurve tests, ported) -------------
# The curve keeps the kernel's doubles (a point is three in a PackedFloat64Array), so these
# compare at Python's tolerances; a CadaclysmAt's point is a Vector3, so floats: 1e-5.

func pdist(a, b) -> float:
	return sqrt(pow(a[0] - b[0], 2) + pow(a[1] - b[1], 2) + pow(a[2] - b[2], 2))

func hypot(p) -> float:
	return sqrt(p[0] * p[0] + p[1] * p[1])

# `fails`, and the message starts with `prefix`: the call's own name, as Python's `^name: `.
func refuses_as(f: Callable, prefix: String) -> String:
	var message := refuses(f, prefix)
	ok(message.begins_with(prefix), "expected an error starting %s, got %s" % [prefix, message])
	return message

func quarter_circle(r := 2.0) -> CadaclysmNurbsCurve:
	return CadaclysmNurbsCurve.create([[r, 0, 0], [r, r, 0], [0, r, 0]], 2, PackedFloat64Array([1, sqrt(0.5), 1]))

# The whole circle of radius `r` about `centre`, in its z plane: nine rational quadratic points.
func exact_circle(centre: Array, r: float) -> CadaclysmNurbsCurve:
	var pts := []
	for ab in [[1, 0], [1, 1], [0, 1], [-1, 1], [-1, 0], [-1, -1], [0, -1], [1, -1], [1, 0]]:
		pts.append([centre[0] + r * ab[0], centre[1] + r * ab[1], centre[2]])
	var h := sqrt(0.5)
	return CadaclysmNurbsCurve.create(pts, 2, PackedFloat64Array([1, h, 1, h, 1, h, 1, h, 1]),
		PackedFloat64Array([0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1]))

func segment(a, b) -> CadaclysmNurbsCurve:
	return CadaclysmNurbsCurve.create([a, b], 1)

func mix(p, q, f: float) -> Array:
	return [p[0] + f * (q[0] - p[0]), p[1] + f * (q[1] - p[1]), p[2] + f * (q[2] - p[2])]

# Each tween's ends are `a`'s and `b`'s blended at `(i + 1) / (tweens.size() + 1)`.
func ends_blended(a: CadaclysmNurbsCurve, b: CadaclysmNurbsCurve, tweens: Array, tolerance: float) -> void:
	var a0 := a.point(a.domain[0])
	var a1 := a.point(a.domain[1])
	var b0 := b.point(b.domain[0])
	var b1 := b.point(b.domain[1])
	for i in tweens.size():
		var f := (i + 1.0) / (tweens.size() + 1)
		var t: CadaclysmNurbsCurve = tweens[i]
		ok(pdist(t.point(t.domain[0]), mix(a0, b0, f)) < tolerance, "tween %d starts on the blend" % i)
		ok(pdist(t.point(t.domain[1]), mix(a1, b1, f)) < tolerance, "tween %d ends on the blend" % i)

func test_a_nurbs_curve_reads_back_what_it_was_built_from():
	var c := quarter_circle()
	eq(c.degree, 2)
	ok(c.is_rational)
	ok(not c.is_closed)
	eq(c.control_points, PackedFloat64Array([2, 0, 0, 2, 2, 0, 0, 2, 0]))
	ok(all_near(c.weights, [1, sqrt(0.5), 1], 1e-15), str(c.weights))
	eq(c.knots, PackedFloat64Array([0, 0, 0, 1, 1, 1]))
	eq(c.domain, PackedFloat64Array([0, 1]))
	eq(c.fit_error, null)
	near(pdist(c.point(0.37), [0, 0, 0]), 2, 1e-12)
	var k := c.curvature(0.5)
	near(k.kappa, 0.5, 1e-12)
	ok(pdist(k.centre, [0, 0, 0]) < 1e-12, str(k.centre))
	eq(k.tangent.size(), 3)
	near(c.length().length, PI, 1e-9)
	var at := c.point_at_length(PI / 2)
	ok(v3near(at.point, Vector3(sqrt(2), sqrt(2), 0), 1e-5), str(at.point))
	eq(at.segment, -1)
	eq(c.divide_by_count(4).size(), 5)
	eq(c.divide_by_length(1.0).size(), 4)
	var d := c.derivatives(0.0, 2)
	eq(d.size(), 3)
	eq(d[0], PackedFloat64Array([2, 0, 0]))
	ok(absf(d[1][0]) < 1e-12 and d[1][1] > 0, str(d[1]))
	ok(str(c).begins_with("NurbsCurve(degree=2"), str(c))
	var straight := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 0, 0]], 1)
	var s := straight.curvature(0.5)
	eq(s.centre, null)
	near(s.kappa, 0, 0)
	ok(not straight.is_rational)

func test_a_curve_through_points_and_its_edits():
	var ring := []
	for i in 10:
		var a := TAU * i / 10
		ring.append([cos(a), sin(a), 0.2 * sin(3 * a)])
	var closed := CadaclysmNurbsCurve.through(ring, 3, true)
	ok(closed.is_closed)
	eq(closed.divide_by_count(6).size(), 6)
	var c := CadaclysmNurbsCurve.through([[0, 0, 0], [1, 2, 0.5], [3, 1, -0.5], [4, 3, 1], [6, 2, 0]], 3, false, PackedFloat64Array([0, 0, 5]))
	var lo: float = c.domain[0]
	var hi: float = c.domain[1]
	var d: PackedFloat64Array = c.derivatives(lo, 1)[1]
	ok(absf(d[0]) < 1e-9 and absf(d[1]) < 1e-9 and d[2] > 0, str(d))
	var samples := []
	for t in 200:
		samples.append([t / 50.0, sin(t / 50.0), 0])
	var fit := CadaclysmNurbsCurve.fit(samples, 3, 1e-4)
	ok(fit.fit_error != null and fit.fit_error >= 0 and fit.fit_error <= 1e-4, str(fit.fit_error))
	ok(pdist(c.reverse().point(lo), c.point(hi)) < 1e-12)
	var mid := 0.5 * (lo + hi)
	eq(c.trim(lo, mid).domain, PackedFloat64Array([lo, mid]))
	var longer := c.extend(0.5)
	ok(longer.domain[1] > hi and pdist(longer.point(hi), c.point(hi)) < 1e-9, str(longer.domain))
	var earlier := c.extend(0.5, true)
	ok(earlier.domain[0] < lo and earlier.domain[1] == hi, str(earlier.domain))
	eq(c.elevate(2).degree, 5)
	eq(c.elevate().degree, 4)

func test_curves_join_end_to_end():
	# A line to (2, 0, 0), the quarter circle from there given backwards, and a quintic on.
	var lead := segment([2, -3, 0], [2, 0, 0])
	var arc := quarter_circle()
	var tail := CadaclysmNurbsCurve.create([[0, 2, 0], [-1, 2.5, 0], [-2, 2, 1], [-3, 3, 0], [-4, 2, 0], [-5, 2, 2]], 5)
	var j := CadaclysmNurbsCurve.join([lead, arc.reverse(), tail])
	eq(j.degree, 5)
	eq(j.domain, PackedFloat64Array([0, 3]))
	for row in [[0, [2, -3, 0]], [1, [2, 0, 0]], [2, [0, 2, 0]], [3, [-5, 2, 2]]]:
		ok(pdist(j.point(row[0]), row[1]) < 1e-12, str(row))
	for i in 21:
		near(pdist(j.point(1 + i / 20.0), [0, 0, 0]), 2, 1e-12)
		ok(pdist(j.point(2 + i / 20.0), tail.point(i / 20.0)) < 1e-12)
	eq(CadaclysmNurbsCurve.join([arc]).control_points, arc.control_points)
	var message := refuses_as(func(): return CadaclysmNurbsCurve.join([lead, tail]), "nurbs_curve_joined: curve 1")
	ok(message.contains("curve 0"), message)
	refuses_as(func(): return CadaclysmNurbsCurve.join([]), "nurbs_curve_joined: ")
	refuses_as(func(): return CadaclysmNurbsCurve.join([lead, 7]), "nurbs_curve_joined: curves")

func test_tweens_blend_from_one_curve_to_another():
	var a := CadaclysmNurbsCurve.create([[0, 0, 0], [3, 2, 0], [6, -1, 0], [10, 0, 0]], 3)
	var b := CadaclysmNurbsCurve.create([[0, 1, 5], [4, 4, 5], [7, -3, 6], [10, 1, 5]], 3)
	var plain := a.tween(b, 3, "plain")
	eq(plain.size(), 3)
	ends_blended(a, b, plain, 1e-12)
	ok(pdist(plain[1].control_points.slice(3, 6), [3.5, 3, 2.5]) < 1e-12, str(plain[1].control_points))
	var matching := a.tween(b, 2, "matching")
	eq(matching.size(), 2)
	ends_blended(a, b, matching, 1e-12)
	var sampled := a.tween(b, 4, "sampling", 20)
	eq(sampled.size(), 4)
	for t in sampled:
		eq(t.degree, 3)
	ends_blended(a, b, sampled, 1e-9)
	eq(a.tween(b, 1, "matching", 0, true, 0.0).size(), 1)
	eq(a.tween(b, 3, "corresponded", 20).size(), 3)
	eq(a.tween(b, 3, "rigid", 20).size(), 3)
	# A quadratic against the cubic: plain refuses in the library's words; matching makes one.
	var q := CadaclysmNurbsCurve.create([[0, 1, 5], [5, 4, 5], [10, 1, 5]], 2)
	var message := refuses_as(func(): return a.tween(q, 2, "plain"), "nurbs_curve_tween: ")
	ok(message.contains("compatible"), message)
	var mixed := a.tween(q, 2, "matching")
	eq(mixed[0].degree, 3)
	ends_blended(a, q, mixed, 1e-12)
	refuses_as(func(): return a.tween(b, 0), "nurbs_curve_tween: ")
	# The default is rigid at 64 samples: an open pair of two degrees tweens, each starting
	# where the starts blend.
	var open := a.tween(q, 3)
	eq(open.size(), 3)
	var a0 := a.point(a.domain[0])
	var q0 := q.point(q.domain[0])
	for i in open.size():
		var f := (i + 1) / 4.0
		var t: CadaclysmNurbsCurve = open[i]
		var want := [a0[0] + f * (q0[0] - a0[0]), a0[1] + f * (q0[1] - a0[1]), a0[2] + f * (q0[2] - a0[2])]
		ok(pdist(t.point(t.domain[0]), want) < 1e-9, "default tween %d" % i)

func test_tween_samples_and_method_are_checked():
	var a := CadaclysmNurbsCurve.create([[0, 0, 0], [3, 2, 0], [6, -1, 0], [10, 0, 0]], 3)
	var b := CadaclysmNurbsCurve.create([[0, 1, 5], [4, 4, 5], [7, -3, 6], [10, 1, 5]], 3)
	refuses_as(func(): return a.tween(b, 2, "sampling"), "nurbs_curve_tween: sampling needs samples")
	refuses_as(func(): return a.tween(b, 2, "matching", 10), "nurbs_curve_tween: samples is read only by sampling, corresponded and rigid, not matching")
	refuses_as(func(): return a.tween(b, 2, "loft"), "nurbs_curve_tween: method must be one of plain, matching, sampling, corresponded, rigid, not 'loft'")
	refuses_as(func(): return a.tween(b, 2, "sampling", 1), "nurbs_curve_tween: sampling needs at least")
	refuses_as(func(): return a.tween(b, 2, "rigid", 2), "nurbs_curve_tween: rigid needs at least 3 samples")
	eq(a.tween(b, 2, "rigid").size(), 2)
	refuses_as(func(): return a.tween(b, -1), "nurbs_curve_tween: count")
	refuses_as(func(): return a.tween(b, 2, "sampling", -4), "nurbs_curve_tween: samples")

func test_tweens_of_two_circles_are_closed_circles():
	var small := exact_circle([0, 0, 0], 2)
	var big := exact_circle([0, 0, 6], 4)
	for row in [["plain", 0, 1e-12], ["matching", 0, 1e-12], ["sampling", 40, 1e-4]]:
		var tweens := small.tween(big, 3, row[0], row[1])
		eq(tweens.size(), 3, row[0])
		for i in tweens.size():
			var f := (i + 1) / 4.0
			var t: CadaclysmNurbsCurve = tweens[i]
			ok(t.is_closed, "%s %d is closed" % [row[0], i])
			var lo: float = t.domain[0]
			var hi: float = t.domain[1]
			for k in 24:
				var p := t.point(lo + (hi - lo) * k / 24.0)
				ok(absf(hypot(p) - (2 + 2 * f)) < row[2] and absf(p[2] - 6 * f) < row[2], "%s %d %d: %s" % [row[0], i, k, p])
	# On a closed pair the default is rigid's at 64 samples, not matching's.
	var by_default := small.tween(big, 3)
	var rigid := small.tween(big, 3, "rigid", 64)
	var exact := small.tween(big, 3, "matching")
	for i in by_default.size():
		var t: CadaclysmNurbsCurve = by_default[i]
		var r: CadaclysmNurbsCurve = rigid[i]
		var m: CadaclysmNurbsCurve = exact[i]
		ok(t.is_closed, "default ring %d is closed" % i)
		ok(t.control_points.size() != m.control_points.size(), "default ring %d is not matching's" % i)
		var lo: float = t.domain[0]
		var hi: float = t.domain[1]
		for k in 24:
			var u := lo + (hi - lo) * k / 24.0
			ok(pdist(t.point(u), r.point(u)) < 1e-12, "default ring %d is rigid's at %d" % [i, k])

func test_a_curve_from_an_edge_a_plane_and_a_sphere():
	var cyl := CadaclysmSolid.cylinder(2.5, 4)
	var rims := []
	for e in cyl.edge_rows:
		if e.kind == "circle":
			rims.append(CadaclysmNurbsCurve.from_edge(cyl, e))
			rims.append(CadaclysmNurbsCurve.from_edge(cyl, e.index))
	ok(rims.size() >= 4, str(rims.size()))
	for rim in rims:
		var lo: float = rim.domain[0]
		var hi: float = rim.domain[1]
		for t in [lo, 0.5 * (lo + hi), hi]:
			near(hypot(rim.point(t)), 2.5, 1e-12)
	var sphere := CadaclysmSolid.sphere(3)
	var line := segment([-2, 0.5, 10], [2, -0.5, 10])
	var on := line.project_to_face(sphere, 0, [0, 0, -1], 1e-4)
	ok(on.fit_error != null and on.fit_error <= 1e-4, str(on.fit_error))
	near(pdist(on.point(0.5 * (on.domain[0] + on.domain[1])), [0, 0, 0]), 3, 1e-4)
	var pulled := line.pull_to_face(sphere, 0, 1e-4)
	near(pdist(pulled.point(pulled.domain[0]), [0, 0, 0]), 3, 1e-4)
	ok(pulled.fit_error != null)
	var through := segment([-5, 1, 1], [5, 1, 1])
	var hits := through.face_hits(sphere, 0, 1e-6)
	eq(hits.size(), 2)
	near(hits[0].point.x, -sqrt(7), 1e-5)
	var crossing := through.plane_hits([0, 0, 0], [1, 0, 0])
	eq(crossing.size(), 1)
	ok(v3near(crossing[0].point, Vector3(0, 1, 1), 1e-6), str(crossing[0].point))
	var flat := line.project_to_plane([0, 0, 1], [0, 0, 1])
	eq(flat.point(0), PackedFloat64Array([-2, 0.5, 1]))
	eq(flat.fit_error, null)
	var slanted := line.project_to_plane([0, 0, 1], [0, 0, 1], PackedFloat64Array([1, 0, -1]))
	ok(pdist(slanted.point(0), [7, 0.5, 1]) < 1e-12, str(slanted.point(0)))
	var blend := CadaclysmNurbsCurve.blend(quarter_circle(), true, through, false, 2)
	eq(blend.degree, 5)
	near(blend.curvature(0).kappa, 0.5, 1e-9)
	var teeth := quarter_circle().comb(8)
	eq(teeth.size(), 18)
	for i in 9:
		near(teeth[2 * i].distance_to(teeth[2 * i + 1]), 0.5, 1e-5)

# Curves on a surface: a uv curve pushed up onto a sphere of radius 3 and pulled back, the
# shortest path between two uv points a great-circle arc, and a refusal naming the call.
func test_curves_on_a_sphere_push_up_pull_back_and_take_the_short_path():
	var sphere := CadaclysmSolid.sphere(3)
	var uv := CadaclysmNurbsCurve.create([[0.1, 0.2, 0], [0.7, 0.5, 0], [1.3, 0.1, 0], [1.9, -0.3, 0]], 3)
	var up := uv.push_up(sphere, 0, 1e-4)
	var back := up.pull_back(sphere, 0, 1e-4)
	var lo: float = up.domain[0]
	var hi: float = up.domain[1]
	for k in 21:
		var t := lo + (hi - lo) * k / 20.0
		near(pdist(up.point(t), ORIGIN), 3, 1e-4, "off the sphere at %f" % t)
		var p = back.point(t)
		var q = uv.point(t)
		ok(pdist(p, q) <= 1e-3 and p[2] == 0, "uv at %f: %s vs %s" % [t, p, q])
	# the sphere's point at (u, v) is 3 (cos v cos u, cos v sin u, sin v)
	var pa := [3 * cos(0.3), 0, 3 * sin(0.3)]
	var pb := [3 * cos(-0.4) * cos(1.2), 3 * cos(-0.4) * sin(1.2), 3 * sin(-0.4)]
	var path := CadaclysmNurbsCurve.short_path(sphere, 0, [0, 0.3], [1.2, -0.4], 1e-4)
	var plo: float = path.domain[0]
	var phi: float = path.domain[1]
	var length := 0.0
	var prev = path.point(plo)
	for k in range(1, 2001):
		var next = path.point(plo + (phi - plo) * k / 2000.0)
		length += pdist(prev, next)
		prev = next
	var angle := acos(cos(0.3) * cos(-0.4) * cos(1.2) + sin(0.3) * sin(-0.4))
	ok(pdist(path.point(plo), pa) <= 1e-4 and pdist(path.point(phi), pb) <= 1e-4, "the short path's ends")
	near(length, 3 * angle, 1e-4, "the short path is a great-circle arc")
	refused(func(): return CadaclysmNurbsCurve.short_path(sphere, 0, [0, 0.3], [0, 0.3], 1e-4), "nurbs_curve_short_path_on_face: ")

# A curve fitted to a face's own parameter: a slanted line projected across a cylinder of radius 3
# along -x, parametrised by the side's height, and a refusal for a trace that does not cross.
func test_a_curve_fits_to_a_faces_own_parameter():
	var cyl := CadaclysmSolid.cylinder(3, 5)
	var line := CadaclysmNurbsCurve.create([[4, 1, 5], [4, -1, 0]], 1)
	var side := -1
	var fit: CadaclysmNurbsCurve = null
	for f in 3:
		if fit == null:
			fit = line.fit_to_face(cyl, f, PackedFloat64Array([-1, 0, 0]), PackedFloat64Array([1.25, 2.5]), 1e-4)
			side = f
	ok(fit != null, "no face of the cylinder took the line")
	if fit == null:
		return
	ok(fit.fit_error != null and fit.fit_error <= 1e-4, str(fit.fit_error))
	eq(fit.domain[0], 0.0)
	eq(fit.domain[1], 5.0)
	ok(fit.knots.has(1.25) and fit.knots.has(2.5), str(fit.knots))
	for t in [0.0, 1.3, 3.7, 5.0]:
		var y: float = -1 + 2 * t / 5
		ok(pdist(fit.point(t), [sqrt(9 - y * y), y, t]) <= 1e-4, "off the trace at %f: %s" % [t, fit.point(t)])
	var short := CadaclysmNurbsCurve.create([[3, 0, 1], [3, 0, 4]], 1)
	var said := refuses(func(): return short.fit_to_face(cyl, side), "has to cross the face")
	ok(said.begins_with("nurbs_curve_fitted_to_face: "), said)

# A chain of three lines given out of order and one reversed, walked as one curve.
func test_a_composite_curve_walks_a_chain_as_one_curve():
	var a := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 0, 0]], 1)
	var b := CadaclysmNurbsCurve.create([[1, 0, 0], [1, 2, 0]], 1)
	var c := CadaclysmNurbsCurve.create([[0, 2, 0], [1, 2, 0]], 1)   # runs into b's end: walked reversed
	var chain := CadaclysmCompositeCurve.create([b, c, a], 1e-9)
	ok(chain != null, Cadaclysm.last_error())
	if chain == null:
		return
	eq(chain.count, 3)
	eq(chain.domain, PackedFloat64Array([0, 3]))
	eq(chain.piece_range(1), PackedFloat64Array([1, 2]))
	ok(pdist(chain.point(0), [0, 0, 0]) < 1e-12, str(chain.point(0)))
	ok(pdist(chain.point(1.5), [1, 1, 0]) < 1e-12, str(chain.point(1.5)))
	ok(pdist(chain.point(3), [0, 2, 0]) < 1e-12, str(chain.point(3)))
	ok(not chain.is_closed)
	near(chain.length().length, 4.0, 1e-9)
	var foot := chain.closest_point([1.5, 1.2, 3.0])
	eq(foot.piece, 1)
	near(foot.t, 1.6, 1e-9)
	near(foot.distance, sqrt(0.25 + 9.0), 1e-9)
	ok(pdist(chain.derivatives(2.5, 1)[1], [-1, 0, 0]) < 1e-12, str(chain.derivatives(2.5, 1)))
	var joined := chain.to_nurbs()
	ok(pdist(joined.point(joined.domain[1]), [0, 2, 0]) < 1e-12)
	eq(chain.pieces.map(func(p): return p.degree), [1, 1, 1])
	var far := CadaclysmNurbsCurve.create([[5, 5, 5], [6, 5, 5]], 1)
	refuses(func(): return CadaclysmCompositeCurve.create([a, far], 1e-6), "composite_curve_new")

# A cylinder's rim as a closed chain, piped round.
func test_a_composite_curve_from_a_rim_pipes_round_it():
	var cyl := CadaclysmSolid.cylinder(3, 5)
	var rim: int = cyl.edge_rows.filter(func(e): return e.kind == "circle")[0].index
	var ring := CadaclysmCompositeCurve.from_edges(cyl, [rim])
	ok(ring != null, Cadaclysm.last_error())
	if ring == null:
		return
	ok(ring.is_closed)
	near(ring.length().length, 6 * PI, 1e-9)
	var path := CadaclysmSweepPath.along_composite(ring, 1e-6)
	var tube := CadaclysmSolid.pipe(path, 0.5)
	ok(tube != null, Cadaclysm.last_error())
	if tube == null:
		return
	var volume: float = tube.mass()["volume"]
	near(volume, PI * 0.25 * 6 * PI, 1e-3 * volume)

# A line projected onto a cube along -z, along the faces' normals, and across a cylinder's wall
# along +x.
func test_a_wire_projects_onto_a_solids_faces():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var wire := CadaclysmCompositeCurve.create([CadaclysmNurbsCurve.create([[-10, -2, 20], [10, 2, 20]], 1)])
	var down := wire.projected(cube, PackedInt32Array(), PackedFloat64Array([0, 0, -1]), PackedFloat64Array(), NAN, 1e-6)
	eq(down.size(), 2)
	for r in down:
		ok(r.exact and r.error == 0.0, str(r))
		var d: PackedFloat64Array = r.curve.domain
		var p: PackedFloat64Array = r.curve.point(d[0])
		var q: PackedFloat64Array = r.curve.point(d[1])
		ok(pdist([p[0], p[1], 0], [-5, -1, 0]) < 1e-9 and pdist([q[0], q[1], 0], [5, 1, 0]) < 1e-9, "%s %s" % [p, q])
	var normal := wire.projected(cube, PackedInt32Array(), PackedFloat64Array(), PackedFloat64Array(), 16, 1e-6)
	eq(normal.size(), 1)
	if normal.size() == 1:
		var c: CadaclysmNurbsCurve = normal[0].curve
		near(c.point(c.domain[0])[2], 5.0, 1e-9)
	var cyl := CadaclysmSolid.cylinder(3, 5)
	var wall: int = count_faces(cyl, "cylinder")[0]
	var across := CadaclysmCompositeCurve.create([CadaclysmNurbsCurve.create([[-10, 1, 1], [-10, -1, 4]], 1)])
	var hits := across.projected(cyl, PackedInt32Array([wall]), PackedFloat64Array([1, 0, 0]), PackedFloat64Array(), NAN, 1e-6)
	eq(hits.size(), 2)
	for r in hits:
		ok(not r.exact and r.error <= 1e-6 and r.face == wall, str(r))
		var d: PackedFloat64Array = r.curve.domain
		for k in 11:
			var p: PackedFloat64Array = r.curve.point(d[0] + (d[1] - d[0]) * k / 10.0)
			near(hypot(p), 3.0, 2e-6, str(p))
	refuses(func(): return wire.projected(cube, PackedInt32Array(), PackedFloat64Array([0, 0, 1]), PackedFloat64Array([0, 0, 1])), "give `along` or `eye`")
	refuses(func(): return wire.projected(cube, PackedInt32Array([99]), PackedFloat64Array([0, 0, -1])), "composite_curve_projected")

# Offsets (spec section 8): a line and an arc exactly, a wavy bicubic within its tolerance, an arc
# on a quarter wall along and across it, a cube and its top face.
func test_offsets_of_curves_surfaces_and_solids():
	var z := PackedFloat64Array([0, 0, 1])
	var line := CadaclysmNurbsCurve.create([[0, 0, 0], [10, 0, 0]], 1)
	var o := line.offset(2, z)
	if not ok(o != null, Cadaclysm.last_error()):
		return
	eq(o.fit_error, 0.0)
	ok(pdist(o.point(o.domain[0]), [0, -2, 0]) <= 1e-12, str(o.point(o.domain[0])))
	ok(pdist(o.point(o.domain[1]), [10, -2, 0]) <= 1e-12, str(o.point(o.domain[1])))
	var h := sqrt(0.5)
	var arc := CadaclysmNurbsCurve.create([[2, 0, 0], [2, 2, 0], [0, 2, 0]], 2, PackedFloat64Array([1, h, 1]))
	var out := arc.offset(1, z, 1e-6)
	eq(out.fit_error, 0.0)
	near(pdist(out.point(0.5), [0, 0, 0]), 3, 1e-12, "the arc's mid point")
	refused(func(): return arc.offset(-2, z, 1e-6), "nurbs_curve_offset: ")

	var pts := []
	for i in 4:
		for j in 4:
			pts.append([i, j, sin(i) * cos(j) / 4])
	var k := PackedFloat64Array([0, 0, 0, 0, 3, 3, 3, 3])
	var s := CadaclysmNurbsSurface.create(pts, Vector2i(4, 4), 3, 3, PackedFloat64Array(), k, k)
	eq(s.fit_error, null)
	var so := s.offset(0.2, 1e-6)
	ok(so.fit_error != null and so.fit_error >= 0 and so.fit_error <= 1e-6, str(so.fit_error))
	var want: Vector3 = s.point_at(1.5, 1.5) + 0.2 * s.normal_at(1.5, 1.5)
	ok(v3near(so.point_at(1.5, 1.5), want, 1e-5), str(so.point_at(1.5, 1.5)))

	var wall := CadaclysmNurbsSurface.create([[2, 0, 0], [2, 0, 5], [2, 2, 0], [2, 2, 5], [0, 2, 0], [0, 2, 5]], Vector2i(3, 2), 2, 1,
		PackedFloat64Array([1, 1, h, h, 1, 1]), PackedFloat64Array([0, 0, 0, 1, 1, 1]), PackedFloat64Array([0, 0, 1, 1])).to_sheet()
	var on_wall := CadaclysmNurbsCurve.create([[2, 0, 2], [2, 2, 2], [0, 2, 2]], 2, PackedFloat64Array([1, h, 1]))
	for c in [[on_wall.offset_normal_to_sheet(wall, 1, 1e-6), 3.0, 2.0], [on_wall.offset_tangent_to_sheet(wall, 1, 1e-6), 2.0, 3.0]]:
		var curve: CadaclysmNurbsCurve = c[0]
		ok(curve.fit_error <= 1e-6, str(curve.fit_error))
		var a: float = curve.domain[0]
		var b: float = curve.domain[1]
		for i in 21:
			var q := curve.point(a + (b - a) * i / 20.0)
			ok(absf(sqrt(q[0] * q[0] + q[1] * q[1]) - c[1]) <= 2e-6 and absf(q[2] - c[2]) <= 2e-6, "%s is off r %f, z %f" % [q, c[1], c[2]])

	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	near(cube.offset(1, 1e-6).mass()["volume"], 1728, 1e-6, "the grown cube")
	near(cube.offset(-1, 1e-6).mass()["volume"], 512, 1e-6, "the shrunk cube")
	var top := cube.offset_face(1, 1, 1e-6)
	eq(top.face_count, 1)
	near(top.mass()["area"], 100, 1e-6, "the top's area")
	var bb: AABB = top.bounds_at(0.05)
	near(bb.position.z, 6, 1e-5, "the top's height")
	near(bb.size.z, 0, 1e-5, "the top's thickness")
	refused(func(): return cube.offset(0), "solid_offset: ")
	refused(func(): return cube.offset_face(1, 0), "solid_offset_face: ")

# Face split: a box's top split by a line across it, on its face and on every face it lies on; a
# sphere along its silhouette.
func test_faces_split_along_curves_and_silhouettes():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var across := CadaclysmNurbsCurve.create([[-8, -2, 5], [8, 3, 5]], 1)
	for faces in [PackedInt64Array(), PackedInt64Array([1]), PackedInt64Array([-1])]:
		var out := cube.split_faces([across], faces)
		if not ok(out != null, Cadaclysm.last_error()):
			return
		eq(out.face_count, 7)
		var m: Dictionary = out.mass()
		ok(m["closed"], "split_faces: closed")
		near(m["volume"], 1000, 1e-6, "split_faces: volume")
		near(m["area"], 600, 1e-6, "split_faces: area")
		var tops := 0
		for f in out.face_count:
			var h: float = out.face_inner_point(f).point[2]
			if absf(h - 5) < 1e-9:
				tops += 1
		eq(tops, 2)
	refused(func(): return cube.split_faces([]), "split_faces: ")
	refused(func(): return cube.split_faces([across], PackedInt64Array([1, 2])), "split_faces: ")
	var r := 5.0
	var halves := CadaclysmSolid.sphere(r).split_along_silhouette(Vector3(0, 0, 1))
	if not ok(halves != null, Cadaclysm.last_error()):
		return
	eq(halves.face_count, 2)
	near(halves.mass()["area"], 4 * PI * r * r, 1e-6 * 4 * PI * r * r, "split_along_silhouette: area")
	refused(func(): return cube.split_along_silhouette([0, 0, 1]), "split_along_silhouette: ")

# Surface edits: untrim, unstitch, ruled faces from edges and seam moves keep paint and ids; sheets
# and surfaces merge; surfaces tween; every refusal names its call.
func se_patch(x0: float, x1: float, z := 0.0) -> CadaclysmNurbsSurface:
	return CadaclysmNurbsSurface.create([[x0, 0, z], [x0, 1, z], [x1, 0, z], [x1, 1, z]], Vector2i(2, 2), 1, 1)

func test_surface_edits_keep_paint_and_name_their_refusals():
	var red := Color(1, 0, 0)
	var blue := Color(0, 0, 1)
	var cube := CadaclysmSolid.cuboid(10, 10, 10).coloured(blue).coloured(red, 1).track()
	if not ok(cube != null, Cadaclysm.last_error()):
		return
	var ids := []
	for f in 6:
		ids.append(cube.face_id(f))
	for which in ["holes", "outer", "all"]:
		var out := cube.untrim(1, which)
		if not ok(out != null, Cadaclysm.last_error()):
			return
		eq(out.face_count, 6)
		var m: Dictionary = out.mass()
		ok(m["closed"], "untrim: closed")
		near(m["volume"], 1000, 1e-6, "untrim: volume")
		eq(out.face_colour(1), red)
		var got := []
		for f in 6:
			got.append(out.face_id(f))
		eq(got, ids)
	var sheets := cube.unstitch()
	eq(sheets.size(), 6)
	var reds := 0
	for s in sheets:
		eq(s.face_count, 1)
		near(s.mass()["area"], 100, 1e-6, "unstitch: area")
		if s.face_colour(0) == red:
			reds += 1
	eq(reds, 1)
	var alone := cube.unstitch(PackedInt64Array([1]))
	eq(alone.map(func(b): return b.face_count), [1, 5])
	eq(alone[0].face_colour(0), red)
	var edge: CadaclysmEdge = cube.edge_rows.filter(func(e): return 1 in e.faces)[0]
	var colours := []
	for alternate in [false, true]:
		var ruled := cube.ruled_from_edges([edge], "normal", 2, 0, PackedFloat64Array(), alternate)
		if not ok(ruled != null, Cadaclysm.last_error()):
			return
		eq(ruled.face_count, 1)
		near(ruled.mass()["area"], 20, 1e-6, "ruled_from_edges: area")
		colours.append(ruled.face_colour(0))
	ok(red in colours and blue in colours, "ruled_from_edges: colours %s" % [colours])
	var up := cube.ruled_from_edges([edge.index], "direction", 3, 0, PackedFloat64Array([0, 0, 1]))
	near(up.mass()["area"], 30, 1e-6, "ruled_from_edges: direction area")
	var r := 2.0
	var h := 5.0
	var can := CadaclysmSolid.cylinder(r, h)
	var wall := -1
	for f in can.face_count:
		var p: Array = can.face_inner_point(f).point
		if absf(Vector2(p[0], p[1]).length() - r) < 1e-6 and p[2] > 0 and p[2] < h:
			wall = f
	var moved := can.coloured(red, wall).change_seam(wall, 1.0)
	if not ok(moved != null, Cadaclysm.last_error()):
		return
	eq(moved.face_count, can.face_count)
	near(moved.mass()["volume"], PI * r * r * h, 1e-9 * PI * r * r * h, "change_seam: volume")
	eq(moved.face_colour(wall), red)
	var left := se_patch(0, 1)
	var right := se_patch(1, 2)
	var merged := left.merge(right)
	if not ok(merged != null, Cadaclysm.last_error()):
		return
	var d := merged.domain()
	var far: PackedFloat64Array = merged.raw_point_at(d[1], d[3])
	near(far[0], 2, 1e-12, "merge: far x")
	near(far[1], 1, 1e-12, "merge: far y")
	var sheet := left.to_sheet().coloured(red).merge_surfaces(right.to_sheet().coloured(blue))
	if not ok(sheet != null, Cadaclysm.last_error()):
		return
	eq(sheet.face_count, 1)
	near(sheet.mass()["area"], 2, 1e-9, "merge_surfaces: area")
	eq(sheet.face_colour(0), red)
	var tweens := left.tween(se_patch(0, 1, 4), 3)
	eq(tweens.size(), 3)
	for i in tweens.size():
		near(tweens[i].raw_point_at(0.5, 0.5)[2], i + 1, 1e-12, "tween %d" % i)
	var plain := CadaclysmSolid.cuboid(10, 10, 10)
	refused(func(): return plain.untrim(99), "untrim: ")
	refused(func(): return plain.untrim(1, "edges"), "untrim: ")
	refused(func(): return plain.ruled_from_edges([], "normal"), "ruled_from_edges: ")
	refused(func(): return plain.ruled_from_edges([999], "normal"), "ruled_from_edges: ")
	refused(func(): return plain.ruled_from_edges([0], "normal", 0), "ruled_from_edges: ")
	refused(func(): return plain.ruled_from_edges([0], "sideways"), "ruled_from_edges: ")
	refused(func(): return plain.ruled_from_edges([0], "normal", 1, 0, PackedFloat64Array([0, 0, 1])), "ruled_from_edges: ")
	refused(func(): return plain.ruled_from_edges([0], "direction"), "ruled_from_edges: ")
	refused(func(): return plain.ruled_from_edges([0], "direction", 1, 0, PackedFloat64Array([0, 0, 0])), "ruled_from_edges: ")
	refused(func(): return plain.change_seam(99, 1.0), "change_seam: ")
	refused(func(): return plain.change_seam(1, 1.0), "change_seam: ")
	refused(func(): return plain.merge_surfaces(se_patch(0, 1).to_sheet()), "merge_surfaces: ")
	refused(func(): return se_patch(0, 1).merge(se_patch(5, 6)), "nurbs_surface_merge: ")
	eq(plain.unstitch(PackedInt64Array([99])).size(), 0)
	ok(Cadaclysm.last_error().begins_with("unstitch: "), Cadaclysm.last_error())
	eq(plain.unstitch(PackedInt64Array([1, 1])).size(), 0)
	ok(Cadaclysm.last_error().begins_with("unstitch: "), Cadaclysm.last_error())
	eq(se_patch(0, 1).tween(se_patch(5, 6), 0).size(), 0)
	ok(Cadaclysm.last_error().begins_with("nurbs_surface_tween: "), Cadaclysm.last_error())

# The pinned case every wrapper repeats: `a` flat at z = 0, `b` a twisted net above it (z 4, 5,
# 6, 8 at its corners), `b_raw` that net with u and v swapped.
func surface_corner(s: CadaclysmNurbsSurface) -> PackedFloat64Array:
	var d := s.domain()
	return s.raw_point_at(d[1], d[2])

func test_surface_tween_with_lines_up_and_samples():
	var a := se_patch(0, 1)
	var b := CadaclysmNurbsSurface.create([[0, 0, 4], [0, 1, 5], [1, 0, 6], [1, 1, 8]], Vector2i(2, 2), 1, 1)
	var b_raw := CadaclysmNurbsSurface.create([[0, 0, 4], [1, 0, 6], [0, 1, 5], [1, 1, 8]], Vector2i(2, 2), 1, 1)
	var lined := b_raw.lined_up_with(a)
	if not ok(not lined.is_empty(), Cadaclysm.last_error()):
		return
	eq(lined["orientation"], 4)
	ok(pdist(surface_corner(lined["surface"]), [1, 0, 6]) < 1e-9, "lined_up_with: corner")
	eq(b.lined_up_with(a)["orientation"], 0)
	for row in [["plain", 0], ["matching", 0], ["sampling", 4], ["arc_length", 4]]:
		var aligned := a.tween(b_raw, 3, row[0], row[1], true)
		if not ok(aligned.size() == 3, "%s: %s" % [row[0], Cadaclysm.last_error()]):
			continue
		ok(pdist(surface_corner(aligned[1]), [1, 0, 3]) < 1e-9, "%s aligned" % row[0])
		var given := a.tween(b_raw, 3, row[0], row[1])
		if not ok(given.size() == 3, "%s: %s" % [row[0], Cadaclysm.last_error()]):
			continue
		ok(pdist(surface_corner(given[1]), [0.5, 0.5, 2.5]) < 1e-9, "%s as given" % row[0])
	var few := refuses_as(func(): return a.tween(b, 1, "sampling", 2), "nurbs_surface_tween_with: ")
	ok(few.contains("at least 3 samples"), few)
	refuses_as(func(): return a.tween(b, 0, "matching", 0, true), "nurbs_surface_tween_with: ")
	refuses_as(func(): return a.tween(b, 1, "rigid"), "nurbs_surface_tween_with: method must be one of plain, matching, sampling, arc_length, not 'rigid'")
	refuses_as(func(): return a.tween(b, 1, "sampling"), "nurbs_surface_tween_with: sampling needs samples")
	refuses_as(func(): return a.tween(b, 1, "matching", 4), "nurbs_surface_tween_with: samples is read only by sampling and arc_length, not matching")

# Face divide, small solids and reshape: a cylinder's wall cut into pieces, a crumb beside a box
# removed or kept, a box's top removed and put back from another box; every refusal names its call.
func test_faces_divide_small_solids_heal_and_bodies_reshape():
	var red := Color(1, 0, 0)
	var r := 2.0
	var h := 5.0
	var v := PI * r * r * h
	var can := CadaclysmSolid.cylinder(r, h)
	for c in [["closed", 0.0, 4], ["closed", 3.0, 5], ["angle", PI / 2, 6]]:
		var out := can.divide_faces(c[0], c[1])
		if not ok(out != null, Cadaclysm.last_error()):
			return
		eq(out.face_count, c[2])
		var m: Dictionary = out.mass()
		ok(m["closed"], "divide_faces: closed")
		near(m["volume"], v, 1e-9 * v, "divide_faces: volume")
	eq(CadaclysmSolid.cuboid(10, 4, 2).divide_faces("area", 10).face_count, 14)
	eq(can.divide_faces("continuity").face_count, 3)
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var crumb := CadaclysmSolid.cuboid(0.1, 0.1, 0.1).translate(20, 0, 0)
	var body := cube.join(crumb, 1e-6)
	eq(body.lumps().size(), 2)
	var healed = body.heal_small_solids(1)
	if not ok(healed != null, Cadaclysm.last_error()):
		return
	eq([healed["removed"], healed["merged"], healed["kept"]], [1, 0, 0])
	eq(healed["solid"].face_count, 6)
	near(healed["solid"].mass()["volume"], 1000, 1e-6, "heal_small_solids: volume")
	var kept = body.heal_small_solids(1, 0, "merge")
	eq([kept["removed"], kept["merged"], kept["kept"], kept["solid"].face_count], [0, 0, 1, 12])
	var thin = body.heal_small_solids(0, 0.5, "remove")
	eq([thin["removed"], thin["merged"], thin["kept"]], [1, 0, 0])
	var none = body.heal_small_solids(1e-6, 0, "remove")
	eq([none["removed"], none["merged"], none["kept"], none["solid"].face_count], [0, 0, 0, 12])
	var top := -1
	for f in 6:
		if absf(cube.face_inner_point(f).point[2] - 5) < 1e-9:
			top = f
	var painted := cube.coloured(red, top)
	var open := painted.reshape({"remove_faces": [top]})
	if not ok(open != null, Cadaclysm.last_error()):
		return
	eq(open.face_count, 5)
	ok(not open.mass()["closed"], "reshape: open without its top")
	var back := painted.reshape({"replace_faces": [[top, CadaclysmSolid.cuboid(10, 10, 10).face_sheet(top)]]})
	if not ok(back != null, Cadaclysm.last_error()):
		return
	eq(back.face_count, 6)
	var bm: Dictionary = back.mass()
	ok(bm["closed"], "reshape: closed again")
	near(bm["volume"], 1000, 1e-6, "reshape: volume")
	var reds := 0
	for f in 6:
		if back.face_colour(f) == red:
			reds += 1
	eq(reds, 1)
	refused(func(): return can.divide_faces("closed", 1), "divide_faces: ")
	refused(func(): return can.divide_faces("closed", 65), "divide_faces: ")
	refused(func(): return can.divide_faces("closed", 2.5), "divide_faces: ")
	refused(func(): return can.divide_faces("angle"), "divide_faces: ")
	refused(func(): return can.divide_faces("spiral"), "divide_faces: ")
	refused(func(): return cube.heal_small_solids(), "heal_small_solids: ")
	refused(func(): return cube.heal_small_solids(1, 0, "drop"), "heal_small_solids: ")
	refused(func(): return crumb.heal_small_solids(1, 0, "remove"), "heal_small_solids: ")
	refused(func(): return cube.reshape({}), "reshape: ")
	refused(func(): return cube.reshape({"remove_faces": [9]}), "reshape: ")
	refused(func(): return cube.reshape({"remove_faces": [1, 1]}), "reshape: ")
	refused(func(): return cube.reshape({"remove_edges": [cube.edge_rows[0]]}), "reshape: ")
	refused(func(): return cube.reshape({"replace_vertices": [[0, [100, 100, 100]]]}), "reshape: ")
	refused(func(): return cube.reshape({"replace_faces": [1]}), "reshape: ")
	refused(func(): return cube.reshape({"sideways": []}), "reshape: ")

# Replace faces: the 10-cube's top replaced by a 2-cube's top raised to z = 8 is a 10 x 10 x 13
# box, the new face last in the replaced face's paint; extend faces to connect and replace faces
# name their refusals.
func test_replace_faces_raises_a_cube_top_and_names_its_refusals():
	var red := Color(1, 0, 0)
	var blue := Color(0, 0, 1)
	var cube := CadaclysmSolid.cuboid(10, 10, 10).coloured(blue).coloured(red, 1)
	var block := CadaclysmSolid.cuboid(2, 2, 2).translate(0, 0, 7)
	var out := cube.replace_faces(PackedInt64Array([1]), block, 1)
	if not ok(out != null, Cadaclysm.last_error()):
		return
	eq(out.face_count, 6)
	var m: Dictionary = out.mass()
	ok(m["closed"], "replace_faces: closed")
	near(m["volume"], 1300, 1e-6 * 1300, "replace_faces: volume")
	eq(out.face_colour(5), red)
	var plain := CadaclysmSolid.cuboid(10, 10, 10)
	refused(func(): return plain.replace_faces(PackedInt64Array(), block, 1), "replace_faces: ")
	refused(func(): return plain.replace_faces(PackedInt64Array([99]), block, 1), "replace_faces: ")
	refused(func(): return plain.replace_faces(PackedInt64Array([1]), block, 99), "replace_faces: ")
	refused(func(): return plain.extend_faces_to_connect(0, 0), "extend_faces_to_connect: ")
	refused(func(): return plain.extend_faces_to_connect(0, 99), "extend_faces_to_connect: ")
# Face edits on a 20 x 20 x 10 block with a r = 2 hole at (-4, 5): delete (heal, patch, open),
# move, resize, offset, detect, remove and pattern the hole's faces -- Python's TestFaceEdits
# figures -- and a refusal by name.
func test_face_edits_on_a_drilled_block():
	var block := CadaclysmSolid.cuboid(20, 20, 10)
	var body := block.cut(CadaclysmSolid.cylinder(2, 20).translate(-4, 5, -10))
	var hole := PackedInt64Array()
	for f in body.face_count:
		if body.face_kind(f) == "cylinder":
			hole.append(f)
	ok(hole.size() > 0, "a cylinder face")
	var want := 4000 - 40 * PI
	near(body.mass()["volume"], want, 1e-9 * want)
	var healed := body.delete_faces(hole)
	if not ok(healed != null, Cadaclysm.last_error()):
		return
	eq(healed.face_count, 6)
	near(healed.mass()["volume"], 4000, 1e-9 * 4000)
	near(body.delete_faces(hole, "patch").mass()["volume"], 4000, 1e-9 * 4000)
	ok(not body.delete_faces(hole, "open").mass()["closed"], "open leaves a sheet")
	var slid := body.move_faces(hole, CadaclysmTransform.translation([7, -3, 0]))
	near(slid.mass()["volume"], want, 1e-9 * want)
	var scaled := 4000 - 90 * PI
	near(body.scale_faces(hole, CadaclysmTransform.scale([-4, 5, 0], 1.5)).mass()["volume"], scaled, 1e-9 * scaled)
	var slab := CadaclysmSolid.cuboid(20, 20, 10)
	var lid := -1
	for f in 6:
		if slab.face_inner_point(f).point[2] > 5 - 1e-9:
			lid = f
	ok(slab.face_poles(lid, [2, 2, 1, 1]).counts() == Vector2i(3, 3), "a biquadratic net on the top")
	var dome := 4000 + 400 * 6.0 / 9.0
	near(slab.move_face_poles(lid, [1, 1], [0, 0, 6], [], [2, 2, 1, 1]).mass()["volume"], dome, 1e-9 * dome)
	ok(slab.move_face_poles(lid, [0, 1], [0, 0, 6], [], [2, 2, 1, 1]) == null, "an edge pole is held")
	var wide := 4000 - 90 * PI
	near(body.resize_faces(hole, 3).mass()["volume"], wide, 1e-9 * wide)
	var grown := 4000 - 22.5 * PI
	near(body.offset_faces(hole, 0.5).mass()["volume"], grown, 1e-9 * grown)
	var found := body.detect_features()
	eq(found.size(), 1)
	eq(found[0]["kind"], "hole")
	near(found[0]["size"], 4, 1e-9)
	eq(found[0]["faces"], hole)
	eq(body.detect_features(PackedStringArray(["hole"]), 3).size(), 0)
	near(body.remove_features(PackedStringArray(["hole"])).mass()["volume"], 4000, 1e-9 * 4000)
	var copies := [CadaclysmTransform.translation([8, 0, 0]), CadaclysmTransform.translation([8, -10, 0])]
	var many := 4000 - 120 * PI
	near(body.pattern_faces(hole, copies).mass()["volume"], many, 1e-9 * many)
	refused(func(): return block.delete_faces(PackedInt64Array([1])), "delete_faces: ")
	refused(func(): return block.delete_faces(PackedInt64Array([1]), "fill"), "delete_faces: mode must be")
	refused(func(): return body.detect_features(PackedStringArray(["slot"])), "detect_features: kind must be")

# Relate faces and dimensions that drive faces on the block with box bosses A (x 0..4, y -6..0,
# z 5..8) and B (x 0..6, y 3..7, z 5..10): Python's test_faces_related and
# test_dimensions_drive_faces, their figures exactly.
func two_bosses_face(part: CadaclysmSolid, test: Callable) -> int:
	var found := []
	for f in part.face_count:
		if part.face_kind(f) == "plane" and test.call(part.face_inner_point(f).point):
			found.append(f)
	eq(found.size(), 1, "one face %s" % [found])
	return found[0] if found.size() > 0 else -1

func test_faces_related_and_dimensions_drive_faces():
	var part := CadaclysmSolid.cuboid(20, 20, 10).join(CadaclysmSolid.cuboid(4, 6, 3).translate(2, -3, 6.5)).join(CadaclysmSolid.cuboid(6, 4, 5).translate(3, 5, 7.5))
	var v0 := 4000.0 + 72 + 120
	near(part.mass()["volume"], v0, 1e-9 * v0)
	var a_right := two_bosses_face(part, func(p): return absf(p[0] - 4) < 1e-6 and p[1] < 0)
	var b_right := two_bosses_face(part, func(p): return absf(p[0] - 6) < 1e-6 and p[1] > 0)
	var a_left := two_bosses_face(part, func(p): return absf(p[0]) < 1e-6 and p[1] < 0 and p[2] > 5)
	var a_top := two_bosses_face(part, func(p): return absf(p[2] - 8) < 1e-6)
	var b_top := two_bosses_face(part, func(p): return absf(p[2] - 10) < 1e-6)
	var top := two_bosses_face(part, func(p): return absf(p[2] - 5) < 1e-6)
	var vol := func(s: CadaclysmSolid) -> float: return s.mass()["volume"] if s != null else NAN
	near(vol.call(part.relate_faces(PackedInt64Array([a_right]), b_right, "coplanar")), v0 + 36, 1e-9 * v0)
	near(vol.call(part.relate_faces(PackedInt64Array([a_top]), b_top, "coplanar")), v0 + 48, 1e-9 * v0)
	near(vol.call(part.relate_faces(PackedInt64Array([a_top]), top, "parallel", 7)), v0 + 96, 1e-9 * v0)
	var mid := PackedFloat64Array([5.5, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0])
	near(vol.call(part.relate_faces(PackedInt64Array([a_right]), b_right, "symmetric", NAN, mid)), v0 + 18, 1e-9 * v0)
	refused(func(): return part.relate_faces(PackedInt64Array([a_top]), b_top, "coplanar", 1), "relate_faces: only parallel takes a distance")
	refused(func(): return part.relate_faces(PackedInt64Array([a_top]), b_top, "flush"), "relate_faces: ")

	near(part.face_dimension("linear", a_top, top), 3, 1e-12 * 3)
	near(part.face_dimension("angular", a_top, a_right), PI / 2, 1e-12 * PI)
	refused(func(): return part.face_dimension("radial", a_top), "face_dimension: ")

	var taller := part.drive_dimension("linear", PackedInt64Array([a_top]), PackedInt64Array([top]), 7)
	near(vol.call(taller), v0 + 96, 1e-9 * v0)
	if taller != null:
		near(taller.face_dimension("linear", a_top, top), 7, 1e-12 * 7)
	near(vol.call(part.drive_dimension("linear", PackedInt64Array([a_right]), PackedInt64Array([a_left]), 6, "both")), v0 + 36, 1e-9 * v0)
	var turned := v0 - 48 * tan(0.2)
	near(vol.call(part.drive_dimension("angular", PackedInt64Array([a_top]), PackedInt64Array([a_right]), PI / 2 + 0.2)), turned, 1e-9 * turned)
	var message := refuses(func(): return part.drive_dimension("linear", PackedInt64Array([a_top]), PackedInt64Array([a_right]), 2), "not parallel")
	ok(message.begins_with("drive_dimension: "), message)
# Dome, fill pattern, hole series, half-space, point cloud and edge deviations: Python's
# test_dome_fill_series_half_space_cloud_and_edge_rows, its figures exactly.
func dfs_top(s: CadaclysmSolid) -> int:
	var best := -1
	var z := -INF
	for f in s.face_count:
		var p = s.face_inner_point(f).point
		if p[2] > z:
			best = f
			z = p[2]
	return best

func test_dome_fill_series_half_space_cloud_and_edge_rows():
	var puck := CadaclysmSolid.cylinder(10, 5)
	var top := dfs_top(puck)
	var rho := (100.0 + 16) / 8
	var cap := PI * 16 * (3 * rho - 4) / 3
	var domed := puck.dome(top, 4, "spherical", false, 1e-3)
	if not ok(domed != null, Cadaclysm.last_error()):
		return
	near(domed.mass()["volume"], PI * 500 + cap, 1e-6 * (PI * 500 + cap), "dome: spherical")
	var dish := puck.dome(top, 3, "elliptical", true, 1e-3)
	var want_dish := PI * 500 - 2.0 / 3 * PI * 300
	near(dish.mass()["volume"], want_dish, 1e-6 * want_dish, "dome: elliptical inward")
	refused(func(): return puck.dome(top, 4, "flat"), "dome: shape 'flat' is not one of")

	var plate := CadaclysmSolid.cuboid(40, 20, 5)
	var peg := CadaclysmSolid.cylinder(2, 10).translate(-15, -5, -5)
	var filled = plate.fill_pattern(dfs_top(plate), peg, "cut", 10, "square", 1, 0, PackedFloat64Array([-15, -5, 2.5]), 1e-3)
	if not ok(filled != null, Cadaclysm.last_error()):
		return
	var r: Dictionary = filled[1]
	eq([r["instances"], r["skipped"], r["missed"]], [8, 0, 0])
	ok(r["booleans"] >= 1, "fill_pattern: booleans %s" % r["booleans"])
	var want_fill := 4000 - 8 * PI * 4 * 5
	near(filled[0].mass()["volume"], want_fill, 1e-6 * want_fill, "fill_pattern: volume")

	var slab := func(z: float) -> CadaclysmSolid: return CadaclysmSolid.cuboid(20, 20, 5).translate(0, 0, z)
	var aside := CadaclysmSolid.cuboid(4, 4, 4).translate(40, 0, 0)
	var res = CadaclysmSolid.hole_series([slab.call(2.5), aside, slab.call(12.5), slab.call(7.5)], Vector3(0, 0, 15), Vector3(0, 0, -1),
		6, 6, 4, "simple", 0, 0, PI / 2, 3, PI, 1e-3)
	if not ok(res != null, Cadaclysm.last_error()):
		return
	eq(Array(res["roles"]), ["end", "missed", "start", "middle"])
	ok(is_nan(res["entries"][1]), "hole_series: a missed body's entry is NAN")
	near(res["entries"][0], 10, 1e-9, "hole_series: entry")
	var want_end := 2000 - PI * 4 * 3
	var want_middle := 2000 - PI * 9 * 5
	near(res["bodies"][0].mass()["volume"], want_end, 1e-6 * want_end, "hole_series: end")
	near(res["bodies"][3].mass()["volume"], want_middle, 1e-6 * want_middle, "hole_series: middle")
	eq(CadaclysmSolid.hole_series([slab.call(2.5), aside], Vector3(0, 0, 15), Vector3(0, 0, -1), 6, 6, 4), null)
	ok(Cadaclysm.last_error().begins_with("hole_series: ") and Cadaclysm.last_error().contains("enters 1 of the 2 bodies"), Cadaclysm.last_error())

	var reach := CadaclysmSolid.cuboid(10, 10, 10)
	var small := CadaclysmSolid.cuboid(2, 2, 2)
	var above := small.half_space(dfs_top(small), Vector3(0, 0, 5), reach, 1e-3)
	if not ok(above != null, Cadaclysm.last_error()):
		return
	near(reach.cut(above, 1e-3).mass()["volume"], 600, 1e-9 * 600, "half_space: cut")
	eq(small.half_space(dfs_top(small), Vector3(7, 7, 1), reach), null)
	ok(Cadaclysm.last_error().begins_with("half_space: ") and Cadaclysm.last_error().contains("names no side"), Cadaclysm.last_error())

	var cloud = small.point_cloud(600, NAN, 7, 1e-5)
	if not ok(cloud != null, Cadaclysm.last_error()):
		return
	eq(cloud.size(), 600)
	ok(cloud == small.point_cloud(600, NAN, 7, 1e-5), "point_cloud: the same seed gives the same points")
	var on_box := true
	for c in cloud:
		var p: PackedFloat64Array = c["point"]
		var n: PackedFloat64Array = c["normal"]
		var m := maxf(absf(p[0]), maxf(absf(p[1]), absf(p[2])))
		var dot := p[0] * n[0] + p[1] * n[1] + p[2] * n[2]
		if absf(m - 1) >= 1e-12 or absf(dot - 1) >= 1e-12 or c["face"] < 0 or c["face"] >= small.face_count:
			on_box = false
	ok(on_box, "point_cloud: every point on the box with its face's normal")
	eq(small.point_cloud(0, 10, 1, 1e-5).size(), 240)
	refused(func(): return small.point_cloud(10, 1.0), "point_cloud: give a count or a density")

	var rows = small.edge_deviations()
	eq(rows.size(), 24)
	var worst := 0.0
	for row in rows:
		worst = maxf(worst, row["deviation"])
	ok(worst < 1e-9, "edge_deviations: worst %s" % worst)

# Mid-surface, middle path and contiguous edges: Python's test, its figures exactly.
func test_mid_surface():
	var block := CadaclysmSolid.cuboid(100, 60, 40)
	var tray := block.shell(2, PackedInt32Array([dfs_top(block)]), 1e-3)
	if not ok(tray != null, Cadaclysm.last_error()):
		return
	var m = tray.mid_surface(NAN, 1e-3)
	if not ok(m != null, Cadaclysm.last_error()):
		return
	eq(m["patches"].size(), 5)
	eq(m["unmatched"].size(), 0)
	var area := 0.0
	for p in m["patches"]:
		near(p["thickness"], 2, 1e-9, "mid_surface: thickness")
		area += p["area"]
	var want := 98.0 * 58 + 2.0 * (98 + 58) * 39
	near(area, want, 1e-9 * want, "mid_surface: area")
	eq(m["sheet"].face_count, 5)
	eq(CadaclysmSolid.cuboid(10, 10, 10).mid_surface(2), null)
	ok(Cadaclysm.last_error().begins_with("mid_surface: "), Cadaclysm.last_error())

	var prism := CadaclysmSolid.cuboid(10, 6, 80)
	var bottom := -1
	var low := INF
	for f in prism.face_count:
		var z = prism.face_inner_point(f).point[2]
		if z < low:
			bottom = f
			low = z
	var top := dfs_top(prism)
	var c := prism.middle_path(bottom, top, 1e-3)
	if not ok(c != null, Cadaclysm.last_error()):
		return
	var ends := [c.point(c.domain[0]), c.point(c.domain[1])]
	for i in 2:
		var want_z := -40.0 if i == 0 else 40.0
		var p = ends[i]
		ok(absf(p[0]) < 1e-9 and absf(p[1]) < 1e-9 and absf(p[2] - want_z) < 1e-9, "middle_path: end %s" % [p])
	ok(c.fit_error < 1e-9, "middle_path: fit_error %s" % c.fit_error)
	eq(prism.middle_path(bottom, bottom), null)
	ok(Cadaclysm.last_error().begins_with("middle_path: "), Cadaclysm.last_error())

	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var faces := cube.unstitch()
	eq(faces.size(), 6)
	var pairs = CadaclysmSolid.contiguous_edges(faces, 1e-6)
	if not ok(pairs != null, Cadaclysm.last_error()):
		return
	eq(pairs.size(), 12)
	var whole := true
	for p in pairs:
		if not p["full"] or p["gap"] >= 1e-12 or absf(p["overlap"] - 2) >= 1e-9:
			whole = false
	ok(whole, "contiguous_edges: every pair full, gap 0, overlap 2")
	eq(CadaclysmSolid.contiguous_edges([cube], 1e-6).size(), 0)

# Feature extents: Python's test, its figures exactly.
func test_feature_extents():
	var rect := CadaclysmProfile.rect(10, 10)
	var plate := CadaclysmSolid.cuboid(40, 40, 10).translate(0, 0, 5)
	var down := CadaclysmFrame.create([0, 0, 10], [1, 0, 0], [0, -1, 0], [0, 0, -1])
	var cut := CadaclysmFeatureSpec.create(CadaclysmFeatureBound.to_next(), "cut")
	near(pc_mass(CadaclysmSolid.extrude_feature(rect, down, cut, plate, null, 1e-3), "volume"), 15000, 15000 * 1e-9, "extrude_feature: to_next cut")

	var thin := CadaclysmFeatureSpec.symmetric(6)
	thin["thin_inside"] = 1
	thin["thin_outside"] = 2
	near(pc_mass(CadaclysmSolid.extrude_feature(rect, fxy(), thin, null, null), "volume"), (196 - 64) * 6, 1e-3, "extrude_feature: thin symmetric")

	var lid := CadaclysmSolid.cuboid(60, 60, 8).translate(0, 0, 16)
	var under := -1
	var low := INF
	for f in lid.face_count:
		var z = lid.face_inner_point(f).point[2]
		if z < low:
			under = f
			low = z
	var to_face := CadaclysmFeatureSpec.create(CadaclysmFeatureBound.to_face(under, -2))
	near(pc_mass(CadaclysmSolid.extrude_feature(rect, fxy(), to_face, null, lid, 1e-3), "volume"), 1000, 1e-3, "extrude_feature: to_face")

	var square := CadaclysmProfile.rect(2, 2)
	var to_point := CadaclysmFeatureSpec.create(CadaclysmFeatureBound.to_point([-6, 5, -3]))
	near(pc_mass(CadaclysmSolid.revolve_feature(square, fxy(), [-6, 0], [-6, 1], to_point, null, null), "volume"), 12 * PI, 12 * PI * 1e-6, "revolve_feature: to_point")

	var path := CadaclysmSweepPath.at([0, 0, 0]).line_to([0, 0, 20])
	var to_plane := CadaclysmFeatureSpec.create(CadaclysmFeatureBound.to_plane([0, 0, 7], [0, 0, 1]))
	near(pc_mass(CadaclysmSolid.sweep_feature(square, fxy(), path, to_plane, null, null), "volume"), 28, 1e-3, "sweep_feature: to_plane")

	var join := CadaclysmFeatureSpec.create(CadaclysmFeatureBound.distance(1), "join")
	refused(func(): return CadaclysmSolid.extrude_feature(rect, fxy(), join, null, null), "extrude_feature: a join, cut or intersect needs a target body")
	refused(func(): return CadaclysmSolid.extrude_feature(rect, fxy(), {"side1": {"kind": "sideways"}}, null, null), "feature: unknown bound")

# Gear profiles (clockwork plan 1's check figures): an involute gear's report, centre distances,
# a cycloidal pinion's leaf and its wheel, the refusals by name.
func test_gear_profiles():
	var g := CadaclysmProfile.gear_involute(1, 20)
	if not ok(g != null, Cadaclysm.last_error()):
		return
	ok(g.profile is CadaclysmProfile, "a CadaclysmProfile")
	near(g.pitch_radius, 10, 1e-9, "I1 pitch_radius")
	near(g.base_radius, 9.396926208, 1e-9, "I1 base_radius")
	near(g.tip_radius, 11, 1e-9, "I1 tip_radius")
	near(g.root_radius, 8.75, 1e-9, "I1 root_radius")
	near(g.thickness, 1.570796327, 1e-6, "I1 thickness")
	eq(g.undercut, false)

	near(CadaclysmBlacksmith.gear_centre_distance_involute(1, 20, 40), 30, 1e-9, "I5")
	var a := CadaclysmBlacksmith.gear_centre_distance_involute(1, 20, 40, 0.25, 0.25)
	ok(a > 30.4 and a < 30.5, "I5 shifted: %f" % a)

	var pinion := CadaclysmProfile.gear_pinion_cycloidal(1, 8, 60)
	near(pinion.thickness, 1.05, 1e-9, "C2 leaf thickness")
	eq(pinion.base_radius, null)
	var ogive := CadaclysmProfile.gear_pinion_cycloidal(1, 8, 60, NAN, "ogive")
	ok(ogive != null and ogive.tip_radius > 0, Cadaclysm.last_error())
	var wheel := CadaclysmProfile.gear_wheel_cycloidal(1, 60, 8)
	eq(wheel.base_radius, null)
	near(wheel.pitch_radius, 30, 1e-9, "the wheel's pitch radius")

	refused(func(): return CadaclysmProfile.gear_involute(1, 3), "profile_gear_involute: ")
	refused(func(): return CadaclysmProfile.gear_involute(1, -1), "profile_gear_involute: ")
	refused(func(): return CadaclysmProfile.gear_pinion_cycloidal(1, 8, 60, NAN, "pointy"), "profile_gear_pinion_cycloidal: ")
	refused(func(): return CadaclysmBlacksmith.gear_centre_distance_involute(0, 20, 40), "gear_centre_distance_involute: ")

# NACA airfoils (the naca plan's check figures): the codes both ways, A1 and A5 (single
# precision: Godot's Vector2), the spline and the profile, the refusals by name.
func test_naca_airfoils():
	var n := CadaclysmNaca.parse("2412")
	if not ok(n != null, Cadaclysm.last_error()):
		return
	ok(n.equals(CadaclysmNaca.four(0.02, 0.4, 0.12)), str(n))
	ok(CadaclysmNaca.parse("23112").equals(CadaclysmNaca.five(0.3, 0.15, 0.12, true)), str(CadaclysmNaca.parse("23112")))
	eq(CadaclysmNaca.parse("23012").series, 5)
	eq(n.series, 4)
	near(n.camber, 0.02, 1e-15, "2412 camber")

	# A1: 0012's open-edge ordinate at x = 0.5, the middle station of 201 points.
	var pts := CadaclysmNaca.parse("0012").points(1, 201, false)
	eq(pts.size(), 201)
	eq(pts[100], Vector2(0, 0))
	near(pts[50].x, 0.5, 1e-7, "A1 x")
	near(pts[50].y, 0.052940252, 1e-7, "A1 y")
	# A5: seven points, the leading edge in the middle, the upper surface first.
	var seven := n.points(1, 7)
	eq(seven.size(), 7)
	eq(seven[3], Vector2(0, 0))
	ok(seven[1].y > 0 and seven[5].y < 0, "A5: upper surface first: %s" % seven)
	eq(seven[0], Vector2(1, 0))
	eq(seven[6], seven[0])

	var f := CadaclysmNaca.parse("4412")
	var s = f.spline(50)
	if not ok(s != null, Cadaclysm.last_error()):
		return
	eq(s["controls"].size(), 32)
	eq(s["controls"][0], Vector2(50, 0))
	eq(s["controls"][31], Vector2(50, 0))
	ok(s["error"] > 0 and s["error"] < 1e-4 * 50, "spline error %s" % s["error"])
	var p = f.profile(50, false)
	if not ok(p != null, Cadaclysm.last_error()):
		return
	ok(p["profile"] is CadaclysmProfile, "a CadaclysmProfile")
	ok(p["error"] > 0 and p["error"] <= 5e-4, "profile error %s" % p["error"])

	refused(func(): return CadaclysmNaca.parse("12"), "naca_parse: ")
	eq(refuses(func(): return CadaclysmNaca.parse("26012")), "naca_parse: 5-digit positions are 1 to 5")
	refused(func(): return n.points(0), "naca_points: ")
	refused(func(): return n.points(1, 8), "naca_points: ")
	refused(func(): return n.points(1, -1), "naca_points: ")
	refused(func(): return n.spline(1, 7), "naca_spline: ")
	refused(func(): return n.profile(1, true, -1), "profile_naca: ")
	refused(func(): return CadaclysmNaca.four(0.02, 0.4, 0.5).points(1), "naca_points: ")

# Contact settle (clockwork plan 3's hand-computed check figures): the driver a unit disc at
# local (3, 0) about (5, 0), turned to pi (world (2, 0)); the follower a unit disc at local
# (2, 0) about the origin.
func test_contact_settle():
	var d := CadaclysmProfile.circle(1).translate(3, 0)
	var f := CadaclysmProfile.circle(1).translate(2, 0)
	var h := sqrt(3.0) / 2
	# S1: clockwise from pi to pi/3.
	var s := CadaclysmBlacksmith.contact_settle(d, [5, 0], PI, f, [0, 0], PI, -1, NAN, 1e-11)
	if not ok(s != null, Cadaclysm.last_error()):
		return
	ok(s is CadaclysmSettle, "a CadaclysmSettle")
	near(s.value, PI / 3, 1e-9, "S1 value")
	eq(s.recoiled, false)
	ok(s.steps > 0, "S1 steps: %d" % s.steps)
	var c: CadaclysmSettleContact = s.contact
	if not ok(c != null, "S1 touches"):
		return
	near(c.point[0], 1.5, 1e-9, "S1 point x")
	near(c.point[1], h, 1e-9, "S1 point y")
	near(c.normal[0], -0.5, 1e-9, "S1 normal x")
	near(c.normal[1], h, 1e-9, "S1 normal y")
	eq(c.driver[0], 0)
	eq(c.follower[0], 0)
	# S5: counter-clockwise to the limit 3 pi / 2 without contact.
	s = CadaclysmBlacksmith.contact_settle(d, [5, 0], PI, f, [0, 0], PI, 1, 1.5 * PI, 1e-11)
	eq(s.value, 1.5 * PI)
	eq(s.contact, null)
	eq(s.recoiled, false)
	# S6: from pi/6 (overlapping): recoiled to pi/3.
	s = CadaclysmBlacksmith.contact_settle(d, [5, 0], PI, f, [0, 0], PI / 6, -1, NAN, 1e-11)
	near(s.value, PI / 3, 1e-9, "S6 value")
	ok(s.contact != null, "S6 touches")
	eq(s.recoiled, true)
	# NAN is the default: 1e-9 of either placed disc's diagonal, 2 sqrt 2.
	var plain := CadaclysmBlacksmith.contact_settle(d, Vector2(5, 0), PI, f, Vector2(0, 0), PI, -1)
	var given := CadaclysmBlacksmith.contact_settle(d, [5, 0], PI, f, [0, 0], PI, -1, NAN, 2e-9 * sqrt(2.0))
	eq(plain.value, given.value)
	eq(plain.steps, given.steps)

	refused(func(): return CadaclysmBlacksmith.contact_settle(d, [5, 0], PI, f, [0, 0], PI, 0), "contact_settle: ")

func test_curves_split_extend_and_trim_against_objects():
	# Split: the pieces join back exactly and sum to the length.
	var c := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 2, 0.5], [3, -1, 1], [4, 1, 0], [6, 0.5, -1]], 3)
	var pieces := c.split(PackedFloat64Array([0.6, 0.15, 0.4]))
	eq(pieces.size(), 4)
	eq(pieces[1].domain, PackedFloat64Array([0.15, 0.4]))
	var total := 0.0
	for piece in pieces:
		total += piece.length().length
	near(total, c.length().length, 1e-9)
	refuses_as(func(): return c.split(PackedFloat64Array([2.0])), "nurbs_curve_split: parameter 2")
	# A quarter of the circle of radius 5: a line on from (0, 5) along (-1, 0), the circle on
	# itself (G2), and an arc of radius 2 at the start about (3, 0) to (1, 0) after a half turn.
	var arc := quarter_circle(5)
	var line := arc.extend_kind("line", 3)
	ok(pdist(line.point(line.domain[1]), [-3, 5, 0]) < 1e-9, str(line.point(line.domain[1])))
	ok(line.joint.level >= 1, str(line.joint))
	var more := arc.extend_kind("arc", 5 * PI / 2)
	ok(pdist(more.point(more.domain[1]), [-5, 0, 0]) < 1e-9, str(more.point(more.domain[1])))
	eq(more.joint.level, 2)
	var start := arc.extend_kind("arc", 2 * PI, true, 2)
	ok(pdist(start.point(start.domain[0]), [1, 0, 0]) < 1e-9, str(start.point(start.domain[0])))
	near(arc.extend_kind("line", NAN, false, NAN, 1.5).domain[1], 1.5, 1e-12)
	eq(arc.joint, null)
	var straight := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 0, 0]], 1)
	ok(refuses_as(func(): return straight.extend_kind("arc", 1, false, 1), "nurbs_curve_extended_kind: ").contains("the end is straight"))
	refuses_as(func(): return arc.extend_kind("spline", 1), "nurbs_curve_extended_kind: kind 'spline'")
	# Extended to the nearest of a box and a sphere: the sphere at x = -7.
	var ray := CadaclysmNurbsCurve.create([[-20, 0, 0], [-15, 0, 0]], 1)
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var ball := CadaclysmSolid.sphere(7)
	var hit := ray.extend_to([], [], [cube, ball], 50, "line", NAN, false, 1e-7)
	ok(pdist(hit.point(hit.domain[1]), [-7, 0, 0]) < 1e-6, str(hit.point(hit.domain[1])))
	eq(hit.reached.kind, "solid")
	eq(hit.reached.index, 1)
	near(hit.reached.length, 8, 1e-6)
	var sheet := CadaclysmNurbsSurface.create([[-12, -5, -5], [-12, -5, 5], [-12, 5, -5], [-12, 5, 5]], Vector2i(2, 2), 1, 1)
	hit = ray.extend_to([], [sheet], [[ball, 0]], 50)
	eq(hit.reached.kind, "surface")
	ok(pdist(hit.point(hit.domain[1]), [-12, 0, 0]) < 1e-6, str(hit.point(hit.domain[1])))
	ok(refuses_as(func(): return ray.extend_to([], [], [ball], 5), "nurbs_curve_extended_to: ").contains("none of solid 0 is met within 5 of the end"))
	# Trimmed by the sphere: three pieces summing to 40; the one inside picked; the rest.
	var through := CadaclysmNurbsCurve.create([[-20, 0, 0], [20, 0, 0]], 1)
	var parts := through.trim_by([], [], [ball], [], true, 1e-7)
	eq(parts.size(), 3)
	total = 0.0
	for part in parts:
		total += part.length().length
	near(total, 40, 1e-9)
	var inside := through.trim_by([], [], [ball], [[0, 3, 0]])
	eq(inside.size(), 1)
	near(inside[0].length().length, 14, 1e-6)
	eq(through.trim_by([], [], [ball], [1], false).size(), 2)
	# A helix stretch on a cylinder's wall carried on along it stays at the radius.
	var can := CadaclysmSolid.cylinder(3, 10)
	var wall: int = count_faces(can, "cylinder")[0]
	var helix := CadaclysmNurbsCurve.create([[0, 2, 0], [1, 4, 0]], 1).push_up(can, wall, 1e-8)
	var on := helix.extend_on_face(can, wall, 5, "line", NAN, false, 1e-6)
	var lo: float = on.domain[0]
	var hi: float = on.domain[1]
	for i in 51:
		near(hypot(on.point(lo + (hi - lo) * i / 50.0)), 3, 1e-5)
	near(on.length().length - helix.length().length, 5, 1e-4)
	ok(on.fit_error < 1e-5, str(on.fit_error))
	ok(on.joint != null)
	var off := CadaclysmNurbsCurve.create([[5, 0, 1], [5, 0, 3]], 1)
	ok(refuses_as(func(): return off.extend_on_face(can, wall, 1), "nurbs_curve_extended_on_face: ").contains("not on the surface"))

func test_nurbs_curve_refusals_name_the_call():
	var q := quarter_circle()
	var cube := CadaclysmSolid.cuboid(1, 1, 1)
	var two := [[0, 0, 0], [1, 0, 0]]
	for row in [
		[func(): return CadaclysmNurbsCurve.create(two, 9), "nurbs_curve_new: "],
		[func(): return CadaclysmNurbsCurve.create(two, 1, PackedFloat64Array([1, -1])), "nurbs_curve_new: "],
		[func(): return CadaclysmNurbsCurve.create(two, 1, PackedFloat64Array([1])), "nurbs_curve_new: 1 weights for 2 points; give one per point"],
		[func(): return CadaclysmNurbsCurve.create([[0, 0], [1, 0]], 1), "nurbs_curve_new: a point is 3 numbers"],
		[func(): return CadaclysmNurbsCurve.through(two, 3), "nurbs_curve_through: "],
		[func(): return CadaclysmNurbsCurve.through(two, 1, false, PackedFloat64Array([1, 0])), "nurbs_curve_through: start_tangent"],
		[func(): return CadaclysmNurbsCurve.fit(two, 1, -1), "nurbs_curve_fit: "],
		[func(): return CadaclysmNurbsCurve.from_edge(cube, 999), "nurbs_curve_from_edge: "],
		[func(): return CadaclysmNurbsCurve.from_edge(cube, -1), "nurbs_curve_from_edge: "],
		[func(): return CadaclysmNurbsCurve.isocurve(cube, 99, true, 0.5), "nurbs_curve_from_face_isocurve: "],
		[func(): return CadaclysmNurbsCurve.blend(q, true, q, true, 3), "nurbs_curve_blend: "],
		[func(): return q.project_to_plane([0, 0, 0], [0, 0, 1], PackedFloat64Array([1, 0, 0])), "nurbs_curve_projected_to_plane: "],
		[func(): return q.trim(0.5, 0.2), "nurbs_curve_trimmed: "],
		[func(): return q.extend(0), "nurbs_curve_extended: "],
		[func(): return q.point(2), "nurbs_curve_point: "],
		[func(): return q.derivatives(0.5, 9), "nurbs_curve_derivatives: "],
		[func(): return q.divide_by_count(0), "nurbs_curve_divide_by_count: "],
		[func(): return q.plane_hits([0, 0, 0], [0, 0, 1]), "nurbs_curve_plane_hits: "],
		[func(): return q.transform([1, 2, 3]), "Transform: a matrix is 16 numbers"],
	]:
		refuses_as(row[0], row[1])
	eq(q.point(2), PackedFloat64Array())
	eq(q.trim(0.5, 0.2), null)
	# any face kind has an isocurve now: the cuboid's planar face 0 too
	ok(CadaclysmNurbsCurve.isocurve(cube, 0, true, 0.5) != null, "a planar face's isocurve")

func test_curves_as_objects():
	# the helix about z from (2, 0, 0), pitch 1, two turns, ends at (2, 0, 2)
	var h := CadaclysmNurbsCurve.spiral([0, 0, 0], [0, 0, 1], [2, 0, 0], 1, 2)
	ok(h.fit_error > 0 and h.fit_error <= 1e-6, "helix fit error %s" % h.fit_error)
	ok(all_near(h.point(h.domain[1]), [2, 0, 2], 1e-12), "helix end %s" % h.point(h.domain[1]))
	# the line (0,0,0)-(10,0,0) over [0, 1]
	var line := CadaclysmNurbsCurve.create([[0, 0, 0], [10, 0, 0]], 1, PackedFloat64Array(), PackedFloat64Array([0, 0, 1, 1]))
	near(line.length_between(0.2, 0.5).length, 3, 1e-12, "length between")
	near(line.point_at_normalized_length(0.25).parameter, 0.25, 1e-12, "a quarter of the length")
	near(line.point_at_normalized_length(0.25).point.x, 2.5, 1e-6, "a quarter of the length")
	var fs := line.points_at_normalized_lengths(PackedFloat64Array([1, 0, 0.5]))
	eq(fs.size(), 3)
	ok(is_equal_approx(fs[0].point.x, 10) and is_equal_approx(fs[1].point.x, 0) and is_equal_approx(fs[2].point.x, 5), "fractions in the order given")
	eq(line.points_at_normalized_lengths(PackedFloat64Array()).size(), 0)
	var steps := line.divide_equidistant(3)
	eq(steps.size(), 4)
	for k in steps.size():
		near(steps[k].point.x, 3 * k, 1e-5, "equidistant %d" % k)
	var cuts := line.divide_as_contour([0, 0, 0], [10, 0, 0], 2.5)
	eq(cuts.size(), 5)
	near(cuts[4].point.x, 10, 1e-6, "the last plane at x = 10")
	# its length mass: L^3 / 12 about the middle, the line's own axis first
	var m := line.mass()
	near(m["length"], 10, 1e-12, "mass length")
	ok(m["accuracy_met"] and not m["from_polyline"], "mass flags")
	ok(all_near(m["centroid"], [5, 0, 0], 1e-12), "centroid %s" % m["centroid"])
	ok(all_near(m["principal_moments"], [0, 1000.0 / 12, 1000.0 / 12], 1e-9), "principal moments %s" % m["principal_moments"])
	near(m["inertia"][4], 1000.0 / 12, 1e-9, "inertia yy")
	near(absf(m["principal_axes"][0]), 1, 1e-12, "the line's own axis first")
	# a unit cube's face 0 along u at 0: one exact piece of length 1, isoparametric along u
	var cube := CadaclysmSolid.cuboid(1, 1, 1)
	var iv := cube.face_iso_intervals(0, true, 0)
	ok(iv.size() >= 1 and iv[iv.size() - 1][1] > iv[0][0], "iso intervals %s" % [iv])
	var isos := CadaclysmNurbsCurve.face_isocurves(cube, 0, true, 0, 0)
	eq(isos.size(), 1)
	eq(isos[0].fit_error, 0.0)
	var d: PackedFloat64Array = isos[0].domain
	near(isos[0].length_between(d[0], d[1], 1e-12).length, 1, 1e-12, "the isocurve is the face's side")
	var kind = isos[0].is_isoparametric(cube, 0, 0)
	ok(kind != null and kind[0] == "u" and absf(kind[1]) <= 1e-9, "isoparametric along u: %s" % [kind])
	eq(line.is_isoparametric(cube, 0), null)
	eq(CadaclysmNurbsCurve.face_isocurves(cube, 0, true, 1e6, 0).size(), 0)
	# a 40 x 30 x 20 box cut at z = 3: one closed exact rectangle of length 140
	var box := CadaclysmSolid.cuboid(40, 30, 20)
	var cut := box.section_curves([0, 0, 3], [0, 0, 1])
	eq(cut.size(), 1)
	ok(cut[0].closed and cut[0].exact and cut[0].error == 0 and cut[0].plane == 0, "closed exact section")
	var cd: PackedFloat64Array = cut[0].curve.domain
	near(cut[0].curve.length_between(cd[0], cd[1], 1e-12).length, 140, 1e-9, "perimeter 140")
	eq(box.section_curves([0, 0, 50], [0, 0, 1]).size(), 0)
	# contours from z = -10 to 10 every 5: one loop on each of the five planes, in plane order
	var rings := box.contour_curves([0, 0, -10], [0, 0, 10], 5)
	eq(rings.size(), 5)
	for k in rings.size():
		var r: CadaclysmSectionCurve = rings[k]
		eq(r.plane, k)
		ok(r.closed and r.exact, "ring %d closed and exact" % k)
		near(r.curve.point(r.curve.domain[0])[2], -10 + 5 * k, 1e-12, "ring %d height" % k)
	# every refusal by its call's own name
	for row in [
		[func(): return CadaclysmNurbsCurve.spiral([0, 0, 0], [0, 0, 1], [2, 0, 0], 1, 0), "nurbs_curve_spiral: "],
		[func(): return line.length_between(0.5, 0.2), "nurbs_curve_length_between: "],
		[func(): return line.point_at_normalized_length(1.5), "nurbs_curve_point_at_normalized_length: "],
		[func(): return line.divide_equidistant(0), "nurbs_curve_divide_equidistant: "],
		[func(): return line.divide_as_contour([0, 0, 0], [0, 0, 0], 1), "nurbs_curve_divide_as_contour: "],
		[func(): return line.mass(NAN), "nurbs_curve_mass: "],
		[func(): return CadaclysmNurbsCurve.face_isocurves(cube, 99, true, 0), "nurbs_curve_face_isocurves: "],
		[func(): return cube.face_iso_intervals(99, true, 0), "face_iso_intervals: "],
		[func(): return line.is_isoparametric(cube, 99), "nurbs_curve_is_isoparametric: "],
		[func(): return box.section_curves([0, 0, 0], [0, 0, 0]), "solid_section_curves: "],
		[func(): return box.contour_curves([0, 0, 0], [0, 0, 1], 0), "solid_contour_curves: "],
	]:
		refuses_as(row[0], row[1])

func test_a_curve_maps_by_its_control_points_and_values_turn_into_curves():
	var c := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 1, 1], [2, 0, 0]], 2, PackedFloat64Array([1, 0.5, 1]))
	var p := c.point(0.5)
	for t in [CadaclysmTransform.translation([1, 2, 3]), [1, 0, 0, 1, 0, 1, 0, 2, 0, 0, 1, 3, 0, 0, 0, 1]]:
		var moved := c.transform(t)
		ok(pdist(moved.point(0.5), [p[0] + 1, p[1] + 2, p[2] + 3]) < 1e-12, str(moved.point(0.5)))
		ok(all_near(moved.weights, c.weights, 1e-15))
	var line := CadaclysmLine.create([0, 0, 0], [2, 0, 0]).to_nurbs()
	eq(line.degree, 1)
	ok(pdist(line.point(0.5 * (line.domain[0] + line.domain[1])), [1, 0, 0]) < 1e-12)
	var ring := CadaclysmCircle.create(XY, 3).to_nurbs()
	ok(ring.is_rational and ring.is_closed)
	var lo: float = ring.domain[0]
	var hi: float = ring.domain[1]
	for i in 16:
		near(pdist(ring.point(lo + (hi - lo) * i / 16.0), [0, 0, 0]), 3, 1e-12)
	var arc := CadaclysmArc.create(XY, 2, [0, PI / 2]).to_nurbs()
	ok(arc.is_rational and not arc.is_closed)
	ok(pdist(arc.point(arc.domain[1]), [0, 2, 0]) < 1e-12, str(arc.point(arc.domain[1])))
	var oval := CadaclysmEllipse.create(XY, 3, 1).to_nurbs()
	ok(oval.is_closed)
	near(oval.length().length, CadaclysmEllipse.create(XY, 3, 1).length(), 1e-6)

func test_curves_outlive_what_they_came_from():
	var cyl := CadaclysmSolid.cylinder(2, 3)
	var index := -1
	for e in cyl.edge_rows:
		if e.kind == "circle":
			index = e.index
	var rim := CadaclysmNurbsCurve.from_edge(cyl, index)
	cyl = null
	near(rim.length().length, 4 * PI, 1e-9)
	var a := CadaclysmNurbsCurve.create([[0, 0, 0], [3, 2, 0], [6, -1, 0], [10, 0, 0]], 3)
	var b := CadaclysmNurbsCurve.create([[0, 1, 5], [4, 4, 5], [7, -3, 6], [10, 1, 5]], 3)
	var tweens := a.tween(b, 2, "matching")
	a = null
	b = null
	eq(tweens.size(), 2)
	ok(pdist(tweens[1].point(tweens[1].domain[0]), [0, 2.0 / 3, 10.0 / 3]) < 1e-12, str(tweens[1].point(0)))

# ---- sheets from curves (Python's tests, ported) ----------------------------------------

# A `w` by `h` rectangle centred at `origin` in the plane of `x`, `y`, facing `x × y`.
func rect_sheet(origin: Array, x: Array, y: Array, w: float, h: float) -> CadaclysmSolid:
	var z := [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]]
	return CadaclysmSolid.face(CadaclysmProfile.rect(w, h), [origin, x, y, z])

func area(solid: CadaclysmSolid) -> float:
	return solid.mass(1e-6)["area"]

func test_surfaces_from_curves_are_sheets():
	var c := [[-1, -1, 1], [1, -1, -1], [1, 1, 1], [-1, 1, -1]]
	var coons := CadaclysmSolid.edge_surface([segment(c[0], c[1]), segment(c[1], c[2]), segment(c[2], c[3]), segment(c[3], c[0])], 1e-9)
	eq(coons.face_count, 1)
	eq(coons.sheet_error, 0.0)
	var loft := CadaclysmSolid.loft_curves([segment([0, 0, 0], [2, 0, 0]), segment([0, 1, 1], [2, 1, -1])])
	eq(loft.face_count, 1)
	eq(loft.sheet_error, null)
	eq(loft.patch_report, null)
	eq(CadaclysmSolid.cuboid(1, 1, 1).sheet_error, null)
	var ring := []
	for i in 8:
		ring.append([cos(TAU * i / 8), sin(TAU * i / 8), 0])
	var circle := CadaclysmNurbsCurve.through(ring, 3, true)
	var tube := CadaclysmSolid.sweep_rail(segment([0, 0, 0], [0, 0, 4]), [circle], "rmf", PackedFloat64Array(), 1e-5)
	eq(tube.face_count, 1)
	ok(tube.sheet_error != null and tube.sheet_error >= 0 and tube.sheet_error <= 1e-5, str(tube.sheet_error))
	var upright := CadaclysmSolid.sweep_rail(segment([0, 0, 0], [0, 0, 4]), [circle], "fixed", PackedFloat64Array([0, 1, 0]), 1e-5)
	eq(upright.face_count, 1)
	var band := CadaclysmSolid.sweep_two_rails(segment([-1, 0, 0], [-1, 5, 0]), segment([1, 0, 0], [1, 5, 0]), [segment([-1, 0, 0], [1, 0, 0])], 1e-6)
	eq(band.face_count, 1)
	ok(band.sheet_error != null, "sweep_two_rails sets sheet_error")
	var us := []
	for y in [-1, 0.2, 1]:
		us.append(segment([-1, y, -y], [1, y, y]))
	var vs := []
	for x in [-1, 0.3, 1]:
		vs.append(segment([x, -1, -x], [x, 1, x]))
	var net := CadaclysmSolid.network_surface(us, vs, 1e-9)
	eq(net.face_count, 1)
	ok(net.sheet_error != null and net.sheet_error <= 1e-9, str(net.sheet_error))
	refuses_as(func(): return CadaclysmSolid.loft_curves([circle]), "loft_curves: ")
	refuses_as(func(): return CadaclysmSolid.edge_surface([segment([0, 0, 0], [1, 0, 0])]), "edge_surface: ")
	refuses_as(func(): return CadaclysmSolid.network_surface([segment([0, 0, 0], [1, 0, 0])], [segment([0, 0, 0], [0, 1, 0])]), "network_surface: ")
	refuses_as(func(): return CadaclysmSolid.sweep_rail(segment([0, 0, 0], [0, 0, 4]), [circle], "twisty"), "sweep_rail: frame is 'rmf' or 'fixed', not 'twisty'")
	refuses_as(func(): return CadaclysmSolid.loft_curves([circle, CadaclysmSolid.cuboid(1, 1, 1)]), "loft_curves: sections")

func test_the_rmf_and_fixed_frames_sweep_differently():
	# A section swept along a rail that twists in space: rotation-minimising turns it with the
	# rail, fixed keeps `up` upright -- two different sheets.
	var rail := CadaclysmNurbsCurve.through([[0, 0, 0], [2, 0, 2], [0, 2, 4], [-2, 0, 6]], 3)
	var section := segment([-0.5, 0, 0], [0.5, 0, 0])
	var rmf := CadaclysmSolid.sweep_rail(rail, [section], "rmf", PackedFloat64Array(), 1e-5)
	var fixed := CadaclysmSolid.sweep_rail(rail, [section], "fixed", PackedFloat64Array([0, 0, 1]), 1e-5)
	ok(rmf != null and fixed != null)
	ok(absf(area(rmf) - area(fixed)) > 1e-6 or not rmf.bounds.is_equal_approx(fixed.bounds), "the two frames sweep the same sheet")

func test_sweep_along():
	# A 2 x 2 square swept 10 up a straight rail, under laws; a pipe and a pointed loft.
	var rail := segment([0, 0, 0], [0, 0, 10])
	var square := CadaclysmNurbsCurve.create([[1, 1, 0], [-1, 1, 0], [-1, -1, 0], [1, -1, 0], [1, 1, 0]], 1,
		PackedFloat64Array(), PackedFloat64Array([0, 0, 0.25, 0.5, 0.75, 1, 1]))
	var twisted := CadaclysmSolid.sweep_along(rail, [square], null, '{"twist": 1.5707963267948966}')
	eq(twisted.face_count, 3)
	near(twisted.mass(1e-6)["volume"], 40.0, 40.0 * 1e-6)
	var flared := CadaclysmSolid.sweep_along(rail, [square], null, '{"scale": 2}', 1e-6)
	near(flared.mass(1e-6)["volume"], 280.0 / 3.0, 280.0 / 3.0 * 1e-6)
	eq(CadaclysmSolid.sweep_along(rail, [square], null, '{"solid": false}').face_count, 1)
	var pipe := CadaclysmSolid.pipe_along(rail, 1, 0.25, '{"section": "square"}')
	eq(pipe.face_count, 4)
	near(pipe.mass(1e-6)["volume"], 17.5, 17.5 * 1e-6)
	var spire := CadaclysmSolid.loft_along([square], [], null, '{"degree": 1, "end": {"condition": "point", "point": [0, 0, 3]}}')
	eq(spire.face_count, 2)
	eq(spire.sheet_error, 0.0)
	near(spire.mass(1e-6)["volume"], 4.0, 4.0 * 1e-6)
	refuses_as(func(): return CadaclysmSolid.sweep_along(rail, [square], null, '{"frame": "frenet"}'), "sweep_along: ")
	refuses_as(func(): return CadaclysmSolid.pipe_along(rail, 1, 1), "pipe_along: ")
	refuses_as(func(): return CadaclysmSolid.loft_along([square], [], null, '{"closed": true, "end": "normal"}'), "loft_along: ")

func varsweep_rect(width: String, h: int) -> String:
	return '{"entities": [{"id": "p0", "point": [0, 0]}, {"id": "p1", "point": [2, 0]}, {"id": "p2", "point": [2, 1]}, {"id": "p3", "point": [0, 1]}, ' 		+ '{"id": "l4", "line": ["p0", "p1"]}, {"id": "l5", "line": ["p1", "p2"]}, {"id": "l6", "line": ["p2", "p3"]}, {"id": "l7", "line": ["p3", "p0"]}], ' 		+ '"constraints": [{"kind": "fix", "entity": "p0"}, {"kind": "horizontal", "a": "p0", "b": "p1"}, {"kind": "horizontal", "a": "p3", "b": "p2"}, ' 		+ '{"kind": "vertical", "a": "p1", "b": "p2"}, {"kind": "vertical", "a": "p0", "b": "p3"}, ' + width 		+ '{"kind": "vertical_distance", "a": "p1", "b": "p2", "value": %d}]}' % h

func test_varsweep():
	# A 2 x 1 rectangle sketch swept 10 up a straight path: widening with s, and pinned by a guide.
	var path := segment([0, 0, 0], [0, 0, 10])
	var widening := varsweep_rect('{"kind": "horizontal_distance", "a": "p0", "b": "p1", "value": "=2 + 2 * s"}, ', 2)
	var grown := CadaclysmSolid.varsweep(path, widening, [], "", 1e-6)
	eq(grown.face_count, 3)
	near(grown.mass(1e-6)["volume"], 60.0, 60.0 * 1e-6)
	var guide := segment([2, 0, 0], [4, 0, 10])
	var guided := CadaclysmSolid.varsweep(path, varsweep_rect("", 1), [guide], '{"guide_points": ["p1"]}', 1e-6)
	near(guided.mass(1e-6)["volume"], 30.0, 30.0 * 1e-6)
	var bad := '{"entities": [{"id": "p0", "point": [0, 0]}, {"id": "c1", "circle": ["p0", 1]}], "constraints": [{"kind": "fix", "entity": "p0"}, {"kind": "radius", "circle": "c1", "value": "=1 - 2 * s"}]}'
	refuses_as(func(): return CadaclysmSolid.varsweep(path, bad, []), "varsweep: at s = ")

func test_a_curve_trims_a_hole_and_an_island_and_they_join_back():
	var sheet := rect_sheet([0, 0, 0], [1, 0, 0], [0, 1, 0], 20, 20)
	var ring := exact_circle([1, -2, 0], 5)
	var holed := sheet.trim_by_curve(ring, "outside", PackedFloat64Array([0, 0, -1]), 0.01)
	var island := sheet.trim_by_curve(ring, "inside", PackedFloat64Array(), 0.01)
	near(area(island), 25 * PI, 1e-6)
	near(area(holed), 400 - 25 * PI, 1e-6)
	near(area(sheet.trim_by_curve(ring)), 400 - 25 * PI, 1e-6)
	var split := sheet.split_by_curve(ring, PackedFloat64Array(), 0.01)
	eq(split.face_count, 2)
	var joined = CadaclysmSolid.join_sheets([holed, island])
	var back: CadaclysmSolid = joined[0]
	var report: CadaclysmJoinReport = joined[1]
	ok(report.sewn >= 1, str(report))
	eq(report.naked_after, report.naked_before - 2 * report.sewn)
	ok(not report.closed)
	eq(back.face_count, 2)
	ok(str(report).begins_with("JoinReport(sewn="), str(report))

func test_an_open_curve_keeps_its_left_or_right():
	var sheet := rect_sheet([0, 0, 0], [1, 0, 0], [0, 1, 0], 20, 20)
	var line := CadaclysmNurbsCurve.through([[-5, 1, 0], [5, 1, 0]], 1)
	var up := PackedFloat64Array([0, 0, 1])
	near(area(sheet.trim_by_curve(line, "left", up, 0.01)), 180, 1e-9)
	near(area(sheet.trim_by_curve(line, "right", up, 0.01)), 220, 1e-9)
	near(area(sheet.trim_by_curve(line, "inside", PackedFloat64Array([0, 0, -1]), 0.01)), 220, 1e-9)

func test_six_sheets_join_into_a_box_the_kernel_measures_cuts_and_writes():
	var x := [1, 0, 0]
	var y := [0, 1, 0]
	var z := [0, 0, 1]
	var faces := [rect_sheet([5, 10, 0], x, y, 10, 20), rect_sheet([5, 10, 30], x, y, 10, 20),
		rect_sheet([0, 10, 15], y, z, 20, 30), rect_sheet([10, 10, 15], y, z, 20, 30),
		rect_sheet([5, 0, 15], z, x, 30, 10), rect_sheet([5, 20, 15], x, z, 10, 30)]
	var joined = CadaclysmSolid.join_sheets(faces)
	var box: CadaclysmSolid = joined[0]
	var report: CadaclysmJoinReport = joined[1]
	eq([report.sewn, report.naked_before, report.naked_after, report.turned, report.closed], [12, 24, 0, 4, true])
	near(report.refused, 0, 0)
	var m := box.mass(1e-6)
	ok(m["closed"])
	near(m["volume"], 6000, 1e-6)
	var bored := box.cut(CadaclysmSolid.cylinder(2, 50).translate(5, 10, -10), 0.01)
	near(bored.mass(1e-6)["volume"], 6000 - PI * 4 * 30, 0.05)
	ok(box.step_text().contains("CLOSED_SHELL"))
	# Two of the faces, one moved a thousandth away: sewn only at a tolerance that covers it.
	var moved: CadaclysmSolid = faces[3].translate(0, 0, 1e-3)
	var apart: CadaclysmJoinReport = CadaclysmSolid.join_sheets([faces[1], moved])[1]
	var loose: CadaclysmJoinReport = CadaclysmSolid.join_sheets([faces[1], moved], 2e-3)[1]
	eq(apart.sewn, 0)
	eq(loose.sewn, 1)
	near(loose.worst_gap, 1e-3, 1e-9)

func test_mirror_join_squares_a_half_roof_to_its_mirror():
	# Half a roof domed both ways, lofted out from the centre plane y = 0, leaning as it leaves
	# the plane: mirrored as it is, the seam is a crease; squared first, it is smooth.
	var sections := []
	for y in [0.0, 10.0, 20.0, 30.0]:
		var row := []
		for i in range(9):
			var x := 10.0 * i
			row.append([x, y, 20 * sin(PI * x / 80) - 0.01 * y * y + 0.05 * y + 0.002 * x * y])
		sections.append(CadaclysmNurbsCurve.through(row))
	var half := CadaclysmSolid.loft_curves(sections)
	var plane := [0, 0, 0, 1, 0, 0, 0, 0, -1, 0, 1, 0]
	var creased = half.mirror_join(plane, 0, 0.01)
	var r: CadaclysmSymmetryReport = creased[1]
	eq([creased[0].face_count, r.seams, r.squared], [2, 1, 0])
	near(r.moved, 0, 0)
	ok(r.gap < 1e-9 and r.angle > deg_to_rad(5) and r.curvature > 1e-4, str(r))
	var smooth = half.mirror_join(plane, 0.5, 0.01)
	var s: CadaclysmSymmetryReport = smooth[1]
	eq([smooth[0].face_count, s.seams, s.squared, s.naked], [2, 1, 1, 6])
	ok(s.moved > 0 and s.gap < 1e-9 and s.angle < 1e-9 and s.curvature < 1e-9, str(s))
	# Only the first two rows moved: the body is near twice the half.
	var one: float = half.mass()["area"]
	near(smooth[0].mass()["area"], 2 * one, 0.01 * one)
	eq(smooth[0].mirror_join(plane), null)
	ok(Cadaclysm.last_error().begins_with("mirror_join: the half lies on both sides of the plane"), Cadaclysm.last_error())

func test_a_hole_drills_through_a_block():
	var blk := CadaclysmSolid.cuboid(40, 30, 20).translate(20, 15, 10)
	var drilled = blk.hole([10, 15, 20], 4)
	var r: CadaclysmHoleReport = drilled[1]
	var want := 24000 - 80 * PI
	near(drilled[0].mass()["volume"], want, 1e-6 * want)
	eq([drilled[0].face_count, r.holes, r.faces_added, r.bottoms.size()], [7, 1, 1, 1], str(r))
	near(r.bottoms[0], 20, 1e-9)
	var tool := blk.hole_tool([10, 15, 20], 4)
	ok(tool.mass()["volume"] > 80 * PI, str(tool.mass()["volume"]))
	eq(blk.hole([10, 15, 20], 0), null)
	ok(Cadaclysm.last_error().begins_with("hole: diameter 0 is not positive and finite"), Cadaclysm.last_error())

func test_a_pattern_of_holes_cuts_a_plate_in_one_boolean():
	var plate := CadaclysmSolid.cuboid(100, 60, 10).translate(50, 30, 5)
	var tool := CadaclysmSolid.cylinder(3, 30).translate(10, 10, -10)
	var grid := CadaclysmPattern.rectangular([1, 0, 0], 4, 20, PackedFloat64Array([0, 1, 0]), 3, 20)
	eq(grid.size(), 12)
	var cut = plate.pattern_feature(tool, "cut", grid)
	var r: CadaclysmPatternReport = cut[1]
	var want := 60000 - 1080 * PI
	near(cut[0].mass()["volume"], want, 1e-6 * want)
	eq([r.instances, r.booleans, r.missed], [12, 1, 0], str(r))
	var row := CadaclysmPattern.rectangular([1, 0, 0], 3, 10)
	eq(row.size(), 3)
	eq(row[0].rows, PackedFloat64Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]))
	eq(row[1].rows, PackedFloat64Array([1, 0, 0, 10, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]))
	var blk := CadaclysmSolid.cuboid(40, 30, 20).translate(20, 15, 10)
	var bodies = blk.pattern(CadaclysmPattern.rectangular([1, 0, 0], 2, 8).slice(0, 2))
	var b: CadaclysmPatternReport = bodies[1]
	eq([b.instances, b.booleans], [2, 1], str(b))
	near(bodies[0].mass()["volume"], 28800, 1e-6 * 28800)
	var ring := CadaclysmPattern.circular([0, 0, 0], [0, 0, 1], 6)
	eq(ring.size(), 6)
	near(ring[1].rows[0], 0.5, 1e-12)
	var along := CadaclysmPattern.along(segment([0, 0, 0], [30, 0, 0]), 4)
	eq(along.size(), 4)
	near(along[3].rows[3], 30, 1e-9)
	var at5 := [5, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0]
	var pair := CadaclysmPattern.mirror(at5)
	eq(pair.size(), 2)
	eq(pair[0].rows, PackedFloat64Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]))
	ok(all_near(pair[1].point([7, 1, 2]), [3, 1, 2], 1e-12), str(pair[1].point([7, 1, 2])))
	var yz := [0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0]
	eq(CadaclysmPattern.mirror(yz)[1].rows, CadaclysmTransform.mirror(yz).rows)
	eq(CadaclysmPattern.mirror([0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0]).size(), 0)
	ok(Cadaclysm.last_error().begins_with("pattern_mirror: the plane's normal is zero"), Cadaclysm.last_error())
	eq(CadaclysmPattern.rectangular([1, 0, 0], 0, 10).size(), 0)
	ok(Cadaclysm.last_error().begins_with("pattern_rectangular: count1 is 0"), Cadaclysm.last_error())

func test_a_rib_braces_an_l_and_a_web_divides_a_tray():
	var l := CadaclysmSolid.cuboid(40, 30, 5).translate(20, 15, 2.5).join(CadaclysmSolid.cuboid(5, 30, 40).translate(2.5, 15, 20))
	near(l.mass()["volume"], 11250, 1e-6 * 11250)
	var diag := CadaclysmNurbsCurve.through([[30, 15, 5], [5, 15, 30]], 1)
	var plane := [0, 15, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0]
	near(l.rib(diag, plane, 4).mass()["volume"], 12500, 1e-6 * 12500)
	near(l.rib_tool(diag, plane, 4, "front").mass()["volume"], 1250, 1e-6 * 1250)
	var tray := CadaclysmSolid.cuboid(60, 40, 20).translate(30, 20, 10).cut(CadaclysmSolid.cuboid(56, 36, 18).translate(30, 20, 11))
	var down := [0, 0, 10, 1, 0, 0, 0, -1, 0, 0, 0, -1]
	var line := segment([10, 20, 10], [50, 20, 10])
	var walls: float = tray.web([line], down, 3).mass()["volume"] - tray.mass()["volume"]
	near(walls, 1344, 1e-6 * 1344)
	ok(tray.web_tool(line, down, 3, "both", 6).mass()["volume"] > 0)
	eq(l.rib(diag, plane, 4, "sideways"), null)
	ok(Cadaclysm.last_error().begins_with("rib: side must be 'both', 'front' or 'back', not 'sideways'"), Cadaclysm.last_error())

func test_a_revolved_rib_gussets_a_hub():
	var hub := CadaclysmSolid.cylinder(20, 10).join(CadaclysmSolid.cylinder(5, 30))
	var flank := CadaclysmNurbsCurve.through([[15, 0, 10], [5, 0, 25]], 1)
	var gusset: float = 75 * 25.0 / 3 * PI / 6
	var added: float = hub.rib_revolved(flank, [0, 0, 0], [0, 0, 1], PI / 6).mass()["volume"] - hub.mass()["volume"]
	near(added, gusset, 1e-3 * gusset)
	near(hub.rib_revolved_tool(flank, [0, 0, 0], [0, 0, 1], PI / 6).mass()["volume"], gusset, 1e-3 * gusset)
	eq(hub.rib_revolved(flank, [0, 0, 0], [0, 0, 1], 0), null)
	ok(Cadaclysm.last_error().begins_with("rib_revolved: angle 0 is not in (0, 2 pi)"), Cadaclysm.last_error())

func flat_rect(x0: float, y0: float, x1: float, y1: float) -> CadaclysmSolid:
	var c := [[x0, y0, 0], [x1, y0, 0], [x1, y1, 0], [x0, y1, 0]]
	return CadaclysmSolid.edge_surface([segment(c[0], c[1]), segment(c[1], c[2]), segment(c[2], c[3]), segment(c[3], c[0])])

func test_join_sheets_sews_a_t_junction():
	# Two unit squares on a 2 x 1 rectangle's long edge: it is cut where they meet on it.
	var big := flat_rect(0, 0, 2, 1)
	var a := flat_rect(0, 1, 1, 2)
	var b := flat_rect(1, 1, 2, 2)
	var exact: CadaclysmJoinReport = CadaclysmSolid.join_sheets([big, a, b])[1]
	eq(exact.sewn, 1)
	var joined = CadaclysmSolid.join_sheets([big, a, b], 1e-3)
	var report: CadaclysmJoinReport = joined[1]
	eq([report.sewn, report.naked_before, report.naked_after, report.closed], [3, 13, 7, false])
	eq(joined[0].face_count, 3)

func span_box(x0: float, x1: float) -> CadaclysmSolid:
	return CadaclysmSolid.cuboid(x1 - x0, 1, 1).translate((x0 + x1) / 2, 0.5, 0.5)

func test_topology_ops():
	# glue, compsolid, cells
	var a := span_box(0, 1)
	var b := span_box(1, 3)
	var glued: CadaclysmSolid = CadaclysmSolid.glue([a, b], 1e-7)
	ok(glued != null, Cadaclysm.last_error())
	eq(glued.face_count, 10)
	near(glued.mass()["volume"], 3.0, 1e-9, "glued volume")
	eq(glued.cell_count(), 1)
	var comp: CadaclysmSolid = CadaclysmSolid.compsolid([a, b], 1e-7)
	ok(comp != null, Cadaclysm.last_error())
	eq(comp.face_count, 11)
	eq(comp.cell_count(), 2)
	var volumes := []
	for c in comp.cells():
		volumes.append(c.mass()["volume"])
	volumes.sort()
	eq(volumes.size(), 2)
	near(volumes[0], 1.0, 1e-9, "cell 0")
	near(volumes[1], 2.0, 1e-9, "cell 1")
	refuses_as(func(): return comp.cell(2), "cell: ")
	refuses(func(): return CadaclysmSolid.glue([a, span_box(5, 6)]), "share no whole face")
	var compound: CadaclysmSolid = CadaclysmSolid.compound([a, b, span_box(10, 11)])
	ok(compound != null, Cadaclysm.last_error())
	eq(compound.face_count, 18)
	eq(compound.lumps().size(), 3)
	near(compound.mass()["volume"], 4.0, 1e-9, "compound volume")
	refuses(func(): return CadaclysmSolid.compound([]), "compound: no solids")
	# curves against a solid
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var line := CadaclysmNurbsCurve.create([[-3, 0, 0], [3, 0, 0]], 1)
	var inside: Array = cube.curves_boolean([line], "common", 1e-7)
	eq(inside.size(), 1)
	near(inside[0].length().length, 2.0, 1e-6, "common length")
	var total := 0.0
	for c in cube.curves_boolean([line], "cut", 1e-7):
		total += c.length().length
	near(total, 4.0, 1e-6, "cut length")
	refuses_as(func(): return cube.curves_boolean([line], "both"), "curves_boolean: op must be")
	# periodic
	var bar := CadaclysmSolid.cuboid(6, 1, 1)
	var cell: CadaclysmSolid = bar.make_periodic(Vector3(2, 0, 0), Vector3.ZERO, 1e-6)
	ok(cell != null, Cadaclysm.last_error())
	near(cell.mass()["volume"], 2.0, 1e-9, "periodic cell")
	var row: CadaclysmSolid = cell.repeat(Vector3(2, 0, 0), [3, 1, 1], 1e-6)
	ok(row != null, Cadaclysm.last_error())
	eq(row.face_count, 14)
	near(row.mass()["volume"], 6.0, 1e-9, "repeated")
	refuses_as(func(): return bar.make_periodic(Vector3.ZERO), "make_periodic: ")
	# a solid against a sheet (the existing booleans)
	var sheet := CadaclysmSolid.face(CadaclysmProfile.rect(4, 4), CadaclysmFrame.xy(Vector3.ZERO))
	near(cube.common(sheet, 1e-6).mass()["area"], 4.0, 1e-6, "common area")
	var halves := cube.cut(sheet, 1e-6).lumps()
	eq(halves.size(), 2)
	for h in halves:
		near(h.mass()["volume"], 4.0, 1e-6, "half volume")
	# the fuzzy value
	ok(CadaclysmBlacksmith.set_option("boolean.fuzzy_value", 1e-3))
	var fuzzy := span_box(0, 1).join(span_box(1 + 1e-4, 2), 1e-6)
	CadaclysmBlacksmith.set_option("boolean.fuzzy_value", 0)
	ok(fuzzy != null, Cadaclysm.last_error())
	eq(fuzzy.lumps().size(), 1)
	eq(span_box(0, 1).join(span_box(1 + 1e-4, 2), 1e-6).lumps().size(), 2)

func test_curve_mesh_extras():
	# ellipsoid
	var e := CadaclysmSolid.ellipsoid(1, 2, 3)
	ok(e != null, Cadaclysm.last_error())
	eq(e.faces().all().size(), 1)
	near(e.mass()["volume"], 8.0 * PI, 1e-6)
	refuses_as(func(): return CadaclysmSolid.ellipsoid(1, 0, 1), "ellipsoid: ")
	# Hermite spline: the twisted cubic t, t^2, t^3
	var c := CadaclysmNurbsCurve.hermite([[0, 0, 0], [1, 1, 1]], [[1, 0, 0], [1, 2, 3]])
	ok(c != null, Cadaclysm.last_error())
	ok(all_near(c.point(0.5), [0.5, 0.25, 0.125], 1e-12), str(c.point(0.5)))
	near(c.torsion(0), 3.0, 1e-12)
	near(c.torsion(1), 3.0 / 19.0, 1e-12)
	refuses_as(func(): return c.torsion(2), "nurbs_curve_torsion: ")
	refuses_as(func(): return CadaclysmNurbsCurve.hermite([[0, 0, 0]], [[1, 0, 0]]), "nurbs_curve_hermite: ")
	refuses_as(func(): return CadaclysmNurbsCurve.hermite([[0, 0, 0], [1, 1, 1]], [[1, 0, 0]]), "nurbs_curve_hermite: ")
	# rotation-minimising frames
	var frames := c.perpendicular_frames(PackedFloat64Array([0, 0.3, 0.9]))
	eq(frames.size(), 3, Cadaclysm.last_error())
	ok(all_near(frames[1].raw.slice(0, 3), c.point(0.3), 1e-12), str(frames[1].raw))
	var alone: CadaclysmFrame = c.perpendicular_frames(PackedFloat64Array([0.9]))[0]
	ok(all_near(frames[2].raw.slice(6, 9), alone.raw.slice(6, 9), 1e-9), str(frames[2].raw))
	refuses_as(func(): return c.perpendicular_frames(PackedFloat64Array([1.5])), "nurbs_curve_perpendicular_frames: ")
	eq(c.perpendicular_frames(PackedFloat64Array()).size(), 0)
	# mesh measure: a unit cube from (10, 20, 30)
	var vertices := []
	for k in 8:
		vertices.append([10 + (k & 1), 20 + ((k >> 1) & 1), 30 + ((k >> 2) & 1)])
	var triangles := []
	for q in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		triangles.append([q[0], q[1], q[2]])
		triangles.append([q[0], q[2], q[3]])
	var m: Dictionary = CadaclysmTriangleMesh.create(vertices, triangles).measure()
	near(m["area"], 6.0, 1e-12)
	near(m["volume"], 1.0, 1e-12)
	ok(all_near(m["centroid"], [10.5, 20.5, 30.5], 1e-12), str(m["centroid"]))
	var one: Dictionary = CadaclysmTriangleMesh.create([[0, 0, 0], [3, 0, 0], [0, 3, 0]], [[0, 1, 2]]).measure()
	near(one["area"], 4.5, 1e-12)
	near(one["volume"], 0.0, 1e-12)
	ok(all_near(one["centroid"], [1, 1, 0], 1e-12), str(one["centroid"]))

func test_modelling_extras():
	# flip
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	ok(cube.flip().mass()["inverted"], "flipped all faces reads inverted")
	var back: Dictionary = cube.flip().flip().mass()
	near(back["volume"], 8.0, 1e-9)
	ok(not back["inverted"], "flipped twice is not inverted")
	refuses_as(func(): return cube.flip([9]), "flip: face 9 of 6")
	# chamfers
	var c := CadaclysmSolid.cuboid(10, 10, 10)
	var face: int = c.edge_rows[0].faces[0]
	var two := c.chamfer_two_distances([0], face, 1, 2)
	ok(two != null, Cadaclysm.last_error())
	eq(two.face_count, 7)
	near(two.mass()["volume"], 990.0, 1e-6)
	near(c.chamfer_two_distances([0], face, 2, 1).mass()["volume"], 990.0, 1e-6)
	near(c.chamfer_angle([0], face, 1, atan(2.0)).mass()["volume"], 990.0, 1e-6)
	refuses_as(func(): return c.chamfer_angle([0], face, 1, 3.0), "chamfer: ")
	# tolerances
	eq(cube.is_tolerant(0), false)
	eq(cube.reset_tolerances().is_tolerant(0), false)
	refuses_as(func(): return cube.is_tolerant(99), "edge_is_tolerant: edge 99 of ")
	# booleans over lists
	var plate := CadaclysmSolid.cuboid(10, 10, 1)
	var pegs := []
	for xy in [[2.5, 2.5], [-2.5, 2.5], [2.5, -2.5], [-2.5, -2.5]]:
		pegs.append(CadaclysmSolid.cylinder(1, 3).translate(xy[0], xy[1], -1.5))
	var cut := CadaclysmSolid.boolean_many([plate], pegs, "cut", 1e-5)
	eq(cut.size(), 1, Cadaclysm.last_error())
	near(cut[0].mass()["volume"], 100.0 - 4.0 * PI, 1e-6)
	var cubes := []
	for i in 4:
		cubes.append(CadaclysmSolid.cuboid(1, 1, 1).translate(i, 0, 0))
	var joined := CadaclysmSolid.boolean_many(cubes, [], "join", 1e-5)
	eq(joined.size(), 1, Cadaclysm.last_error())
	near(joined[0].mass()["volume"], 4.0, 1e-9)
	var far := CadaclysmSolid.cuboid(1, 1, 1).translate(50, 50, 50)
	refuses_as(func(): return CadaclysmSolid.boolean_many([cubes[0], far], [cubes[0]], "common", 1e-5), "boolean_many: target 1: ")
	refuses_as(func(): return CadaclysmSolid.boolean_many([], cubes, "cut"), "boolean_many: no targets")
	refuses_as(func(): return CadaclysmSolid.boolean_many(cubes, [], "fuse"), "boolean_many: op must be")
	# minimal box
	var block := CadaclysmSolid.cuboid(6, 4, 2).rotate([0, 0, 0], [1, 2, 3], 0.7)
	var m := block.minimal_box(1e-6)
	ok(m != null, Cadaclysm.last_error())
	var h := m.raw_half
	near(8.0 * h[0] * h[1] * h[2], 48.0, 48.0 * 1e-3)
	ok(h[0] >= h[1] and h[1] >= h[2], str(h))
	refuses_as(func(): return block.minimal_box(NAN), "minimal_box: ")

func test_fill_cells_of_six_crossing_sheets_is_the_cube_they_bound():
	var square := CadaclysmProfile.rect(4, 4)
	var sheets := []
	for s in [-1.0, 1.0]:
		sheets.append(CadaclysmSolid.face(square, CadaclysmFrame.yz(Vector3(s, 0, 0))))
		sheets.append(CadaclysmSolid.face(square, CadaclysmFrame.xz(Vector3(0, s, 0))))
		sheets.append(CadaclysmSolid.face(square, CadaclysmFrame.xy(Vector3(0, 0, s))))
	var cube: CadaclysmSolid = CadaclysmSolid.fill_cells(sheets)
	ok(cube != null, Cadaclysm.last_error())
	eq(cube.lumps().size(), 1)
	near(cube.mass()["volume"], 8.0, 8e-6)
	refuses_as(func(): return CadaclysmSolid.fill_cells([]), "fill_cells: no bodies")
	refuses_as(func(): return CadaclysmSolid.fill_cells(sheets, PackedVector3Array([Vector3(5, 0, 0)])), "fill_cells: ")

# The open wall of a cylinder of radius 1.2 about x = 1, z from -2 to 2: through the box
# [-1, 1]^3 by its faces y = -1 and y = 1.
func test_a_curved_sheet_splits_trims_and_imprints():
	var r := 1.2
	var tube: CadaclysmSolid = CadaclysmSolid.cylinder(r, 4).translate(1, 0, -2)
	var face := 0
	while absf(tube.face_frame(face).raw[11]) >= 0.5:
		face += 1
	var wall: CadaclysmSolid = tube.face_sheet(face)
	var box: CadaclysmSolid = CadaclysmSolid.cuboid(2, 2, 2)
	var pieces := box.split_by_sheet(wall)
	if not eq(pieces.size(), 2, Cadaclysm.last_error()):
		return
	var v1: float = pieces[0].mass()["volume"]
	var v2: float = pieces[1].mass()["volume"]
	var inside := 2.0 * (sqrt(0.44) + r * r * asin(1.0 / r))
	near(v1 + v2, 8.0, 8e-6, "volumes")
	ok(absf(v1 - inside) <= 1e-5 * inside or absf(v2 - inside) <= 1e-5 * inside, "%s, %s holds %s" % [v1, v2, inside])
	var away: CadaclysmSolid = wall.translate(10, 0, 0)
	ok(box.split_by_sheet(away).is_empty(), "a sheet past the box splits nothing")
	ok(Cadaclysm.last_error().begins_with("split_by_sheet: ") and Cadaclysm.last_error().contains("extend"), Cadaclysm.last_error())
	var split: CadaclysmSolid = box.split_faces_by_sheet(wall)
	ok(split != null, Cadaclysm.last_error())
	eq(split.lumps().size(), 1)
	ok(split.face_count > 6, "%d faces" % split.face_count)
	near(split.mass()["volume"], 8.0, 8e-9, "split volume")
	eq(box.split_faces_by_plane(CadaclysmFrame.xy(Vector3(0, 0, 0.25))).face_count, 10)
	var imprinted = box.imprint_bodies(box.translate(1, 0.5, 0.25))
	ok(imprinted != null, Cadaclysm.last_error())
	ok(imprinted[0].face_count > 6 and imprinted[1].face_count > 6, "%d, %d faces" % [imprinted[0].face_count, imprinted[1].face_count])
	near(imprinted[0].mass()["volume"], 8.0, 8e-9, "imprinted volume")
	# A square 6 across at z = 0 trimmed by the wall: the disc inside, or the rest.
	var square: CadaclysmSolid = CadaclysmSolid.face(CadaclysmProfile.rect(6, 6), CadaclysmFrame.xy())
	var disc: CadaclysmSolid = square.trim_by_sheet(wall, "front", PackedFloat64Array([1, 0, 0]))
	near(disc.mass()["area"], PI * r * r, 1e-5 * PI * r * r, "disc")
	var front: float = square.trim_by_sheet(wall, "front").mass()["area"]
	var back: float = square.trim_by_sheet(wall, "back").mass()["area"]
	near(front + back, 36.0, 36e-6, "front + back")
	eq(refuses_as(func(): return square.trim_by_sheet(wall, "up"), "trim_by_sheet: "), "trim_by_sheet: keep must be 'front' or 'back', not 'up'")
	var trimmed = square.mutual_trim(wall, "front", PackedFloat64Array([1, 0, 0]), "front", PackedFloat64Array([1, 1, 1.5]))
	ok(trimmed != null, Cadaclysm.last_error())
	near(trimmed[0].mass()["area"], PI * r * r, 1e-5 * PI * r * r, "trimmed square")
	near(trimmed[1].mass()["area"], 4 * PI * r, 1e-5 * 4 * PI * r, "trimmed wall")

func test_trim_by_curve_and_join_refuse_by_name():
	var sheet := rect_sheet([0, 0, 0], [1, 0, 0], [0, 1, 0], 20, 20)
	var ring := exact_circle([0, 0, 0], 5)
	refuses_as(func(): return sheet.trim_by_curve(ring, "middle"), "trim_by_curve: keep must be 'outside', 'inside', 'left' or 'right', not 'middle'")
	var message := refuses_as(func(): return sheet.trim_by_curve(exact_circle([100, 0, 0], 5), "inside"), "trim_by_curve: ")
	ok(message.contains("nothing of the sheet lies inside"), message)
	message = refuses_as(func(): return sheet.split_by_curve(ring, PackedFloat64Array([0, 0, 0])), "split_by_curve: ")
	ok(message.contains("direction is zero"), message)
	refuses_as(func(): return sheet.split_by_curve(ring, PackedFloat64Array([0, 1])), "split_by_curve: direction")
	refuses_as(func(): return CadaclysmSolid.join_sheets([]), "join_sheets: no sheets")
	message = refuses_as(func(): return CadaclysmSolid.join_sheets([sheet], -1), "join_sheets: ")
	ok(message.contains("tolerance"), message)
	eq(CadaclysmSolid.join_sheets([]), null)
	refuses_as(func(): return CadaclysmSolid.join_sheets([sheet, ring]), "join_sheets: sheets")

# Every segment of `e` starts on the circle of radius 5 about (1, -2) within `tol` (and in
# z = 0 within `ztol`), read as doubles.
func on_hole(e: CadaclysmEdge, tol: float, ztol := INF) -> bool:
	var raw: PackedFloat64Array = e.raw_segments
	for i in range(0, raw.size(), 6):
		if absf(hypot([raw[i] - 1, raw[i + 1] + 2]) - 5) >= tol or absf(raw[i + 2]) >= ztol:
			return false
	return true

# The 20 x 20 square in z = 0 facing +z with a round hole of radius 5 about (1, -2), and the
# hole's rim edges: `[holed, rim]`.
func holed_sheet() -> Array:
	var sheet := rect_sheet([0, 0, 0], [1, 0, 0], [0, 1, 0], 20, 20)
	var holed := sheet.trim_by_curve(exact_circle([1, -2, 0], 5), "outside", PackedFloat64Array([0, 0, -1]), 0.01)
	var rim := holed.edge_rows.filter(func(e): return e.faces.size() == 1 and on_hole(e, 1e-6))
	ok(rim.size() > 0, "the hole has a rim")
	return [holed, rim]

func test_a_flange_turns_a_hole_under_and_carries_it_inward():
	var made := holed_sheet()
	var holed: CadaclysmSolid = made[0]
	var rim: Array = made[1]
	var under := segment([0, 0, 0], [0, -3, 0])
	# Turned under 3 along the face's normal (+z): the hole's own cylinder, 3 deep, below the sheet.
	var wall := holed.flange(rim, under, 1e-3, false)
	eq(wall.face_count, rim.size())
	ok(wall.sheet_error != null and wall.sheet_error <= 1e-3, str(wall.sheet_error))
	near(area(wall), 2 * PI * 5 * 3, 0.05)
	var box := wall.bounds
	near(box.position.z, -3, 1e-3)
	near(box.end.z, 0, 1e-3)
	near(box.position.x, 1 - 5, 1e-2)
	near(box.end.x, 1 + 5, 1e-2)
	# Carried on outward from the face 2: into the hole, an annulus from radius 5 in to 3.
	var indices := PackedInt32Array(rim.map(func(e): return e.index))
	var ring := holed.flange(indices, segment([0, 0, 0], [2, 0, 0]), 1e-3, false)
	near(area(ring), PI * (25 - 9), 0.05)
	# Joined, the sheet's faces come first and the flange is sewn on.
	var joined := holed.flange(rim, under)
	eq(joined.face_count, holed.face_count + rim.size())
	near(area(joined), area(holed) + 2 * PI * 5 * 3, 0.05)
	# The rim is sewn all the way round: every edge on the hole's circle borders the sheet and the flange.
	var on_rim := joined.edge_rows.filter(func(e): return on_hole(e, 1e-3, 1e-6))
	ok(on_rim.size() > 0, "edges on the rim")
	for e in on_rim:
		var faces: Array = Array(e.faces)
		faces.sort()
		eq(faces, [0, 1], str(e))

func test_a_liner_runs_a_hole_down_to_a_tilted_floor():
	var made := holed_sheet()
	var holed: CadaclysmSolid = made[0]
	var rim: Array = made[1]
	# The floor z = -7 + 0.1 x, wide enough to catch every point: the wall is 7 - 0.1 x deep,
	# 6.9 on average round a hole centred at x = 1.
	var floor_sheet := CadaclysmSolid.edge_surface([segment([-20, -20, -9], [20, -20, -5]), segment([20, -20, -5], [20, 20, -5]),
		segment([20, 20, -5], [-20, 20, -9]), segment([-20, 20, -9], [-20, -20, -9])])
	var wall := holed.extrude_to(rim, [0, 0, -1], floor_sheet, 1e-3, false)
	eq(wall.face_count, rim.size())
	ok(wall.sheet_error != null and wall.sheet_error <= 1e-3, str(wall.sheet_error))
	near(area(wall), 2 * PI * 5 * 6.9, 0.05)
	var box := wall.bounds
	near(box.position.z, -7 + 0.1 * (1 - 5), 1e-2)
	near(box.end.z, 0, 1e-5)
	var joined := holed.extrude_to(rim, Vector3(0, 0, -1), floor_sheet)
	eq(joined.face_count, holed.face_count + rim.size())
	ok(joined.step_text().contains("SURFACE_OF_LINEAR_EXTRUSION"))

func test_flange_and_extrude_to_refuse_by_name():
	var made := holed_sheet()
	var holed: CadaclysmSolid = made[0]
	var rim: Array = made[1]
	var under := segment([0, 0, 0], [0, -3, 0])
	refuses_as(func(): return holed.flange(rim, segment([1, 0, 0], [1, -3, 0])), "flange: the section starts at")
	refuses_as(func(): return holed.flange([], under), "flange: no edges given")
	refuses_as(func(): return holed.flange([999], under), "flange: no edge 999")
	refuses_as(func(): return holed.flange(rim[0], under), "flange: edges: expected an array")
	refuses_as(func(): return holed.flange([-1], under), "flange: edges: -1 is not an index")
	refuses_as(func(): return CadaclysmSolid.cuboid(10, 10, 10).flange([0], under), "flange: edge 0 borders 2 faces")
	var floor_sheet := rect_sheet([0, 0, -7], [1, 0, 0], [0, 1, 0], 40, 40)
	var message := refuses_as(func(): return holed.extrude_to(rim, [0, 0, 1], floor_sheet), "extrude_to: edge ")
	ok(message.contains("misses the target"), message)
	refuses_as(func(): return holed.extrude_to(rim, [0, 0, 0], floor_sheet), "extrude_to: the direction has no length")
	refuses_as(func(): return holed.extrude_to(rim, null, floor_sheet), "extrude_to: direction")
	refuses_as(func(): return holed.extrude_to(rim, [0, 1], floor_sheet), "extrude_to: direction")

func test_continuity_match_and_blend():
	var a := CadaclysmSolid.loft_curves([segment([-1, 0, 0], [0, 0, 0]), segment([-1, 1, 0], [0, 1, 0])], 1)
	var b := CadaclysmSolid.loft_curves([segment([0, 0, 0], [0, 0, 1]), segment([0, 1, 0], [0, 1, 1])], 1)
	var r := a.continuity("u1", b, "u0", 0, 0, 32)
	ok(r.gap <= 1e-12 and absf(r.angle - PI / 2) <= 1e-9 and r.samples >= 33, str(r))
	var m := a.matched("u1", b, "u0", 1)
	r = m.continuity("u1", b, "u0")
	ok(r.gap <= 1e-10 and r.angle <= 1e-8, str(r))
	var blend := CadaclysmSolid.blend_sides(a, "u0", b, "u1", 2)
	r = blend.continuity("v0", a, "u0")
	ok(r.gap <= 1e-10 and r.angle <= 1e-8 and r.curvature <= 1e-6, str(r))
	refuses_as(func(): return a.continuity("w2", b, "u0"), "a side is 'u0', 'u1', 'v0' or 'v1', not 'w2'")
	refuses_as(func(): return a.matched("u1", b, "u0", 3), "match_side: ")
	refuses_as(func(): return CadaclysmSolid.blend_sides(a, "u0", b, "x", 2), "a side is 'u0', 'u1', 'v0' or 'v1', not 'x'")

func test_continuity_positions_belong_to_their_figures():
	# The gap opens to a fifth by the far end; the right angle is first found at the near one, so
	# a binding reading `gap_at` and `angle_at` swapped fails here.
	var a := CadaclysmSolid.loft_curves([segment([-1, 0, 0], [0, 0, 0]), segment([-1, 1, 0], [0, 1, 0])], 1)
	var b := CadaclysmSolid.loft_curves([segment([0, 0, 0], [0, 0, 1]), segment([0, 1, 0.2], [0, 1, 1.2])], 1)
	var r := a.continuity("u1", b, "u0", 0, 0, 32)
	ok(r.gap > 0.19 and r.gap <= 0.2 + 1e-9 and r.gap_at[1] > 0.99 and r.angle_at[1] < 0.01, str(r))
	ok(absf(r.angle - PI / 2) < 1e-9 and r.curvature < 1e-9 and r.samples == 33, str(r))
	eq(r.curvature_at.size(), 3)

# A roof line traced off a drawing: rising to a header at point 4, then a long gentle arch.
const ROOF := [[1717, 1110], [1848, 1191], [1979, 1262], [2110, 1330], [2242, 1356], [2504, 1367], [2767, 1369], [3029, 1364],
	[3160, 1354], [3423, 1304], [3554, 1251], [3686, 1207], [3817, 1165], [3948, 1123], [4079, 1078]]

# The parameter of `curve` nearest `p`, among 400 even arc-length steps.
func roof_parameter_near(curve: CadaclysmNurbsCurve, p: Array) -> float:
	var best := INF
	var t := 0.0
	for a in curve.divide_by_count(400):
		var d := pdist(a.raw_point(), p)
		if d < best:
			best = d
			t = a.parameter
	return t

func test_a_traced_roof_faired_has_no_inflection_past_the_header():
	var pts := []
	for xz in ROOF:
		pts.append([float(xz[0]), 0.0, float(xz[1])])
	var through := CadaclysmNurbsCurve.through(pts)
	var t_header := roof_parameter_near(through, pts[4])
	var wobbles := []
	for a in through.inflections():
		if a.parameter > t_header:
			wobbles.append(a)
	ok(wobbles.size() >= 3, str(wobbles))
	for a in wobbles:
		ok(pdist(through.point(a.parameter), a.raw_point()) < 1e-9 and a.error == 0.0, str(a))
	var tolerance := 5.25   # two pixels of the drawing
	var roof := CadaclysmNurbsCurve.fair(pts, 5, tolerance, PackedFloat64Array([4, NAN]))
	ok(roof.degree == 5 and roof.fit_error != null and roof.fit_error >= 0 and roof.fit_error <= tolerance, str(roof.fit_error))
	t_header = roof_parameter_near(roof, pts[4])
	var past := []
	for a in roof.inflections():
		if a.parameter > t_header + 1e-6:
			past.append(a)
	eq(past.size(), 0, str(past))
	var k := roof.knot_continuity()
	ok(k != null and k.angle < 1e-6 and k.curvature < 1e-9, str(k))
	eq(k.angle_at.size(), 3)
	eq(k.curvature_at.size(), 3)
	# Too tight to hold: refused in the library's words, not a curve that turns over.
	var message := refuses_as(func(): return CadaclysmNurbsCurve.fair(pts, 5, 0.05, PackedFloat64Array([NAN, NAN])), "nurbs_curve_fair: ")
	ok(message.contains("no curve free of inflections"), message)
	message = refuses_as(func(): return CadaclysmNurbsCurve.fair(pts, 2, tolerance), "nurbs_curve_fair: ")
	ok(message.contains("degree 2"), message)
	refuses_as(func(): return CadaclysmNurbsCurve.fair(pts, 5, tolerance, PackedFloat64Array([4])), "nurbs_curve_fair: no_inflection takes two numbers")
	# Faired from the wobbly curve itself, its own parameters naming the span.
	var faired := through.faired(5, 1.5 * tolerance, through.domain)
	eq(faired.inflections().size(), 0, str(faired.inflections()))
	ok(faired.fit_error != null and faired.fit_error <= 1.6 * tolerance, str(faired.fit_error))

func test_edge_continuity_reads_a_crease_and_a_fillet_seam():
	var block := CadaclysmSolid.cuboid(40, 30, 20)
	var r := block.edge_continuity(0, 16)
	ok(absf(r.angle - PI / 2) < 1e-9 and r.gap < 1e-9 and r.curvature < 1e-9 and r.samples == 17, str(r))
	var rounded := block.fillet([0], 4.0)
	var seams := []
	for e in rounded.edge_rows:
		var c := rounded.edge_continuity(e)
		if c != null and c.angle < 1e-6:   # null: an edge of one face
			seams.append(c)
	# The fillet's two tangent seams, its curvature a quarter where the flat faces' is zero.
	ok(seams.size() == 2, str(seams))
	for c in seams:
		near(c.curvature, 0.25, 1e-4)
	refuses_as(func(): return block.edge_continuity(999), "edge_continuity: ")
	refuses_as(func(): return block.edge_continuity(-1), "edge_continuity: edge: -1 is not an index")

func test_a_wobbly_loft_faired_turns_no_curvature_over():
	# Eleven lines across a shallow arch, each lifted or dropped by 0.4 in turn: a loft through
	# them ripples between every pair.
	var lines := []
	for k in 11:
		var x := 10.0 * k
		var z := -0.01 * (x - 50.0) * (x - 50.0) + (0.4 if k % 2 == 0 else -0.4)
		lines.append(segment([x, 0.0, z], [x, 40.0, z]))
	var loft := CadaclysmSolid.loft_curves(lines, 3)
	var t := loft.curvature_turns(0, 32)
	ok(t != null and t.samples == 32, str(t))
	ok(t.mean_turns.size() > 0 and t.mean_positive + t.mean_negative > 1, str(t))
	for a in t.mean_turns:
		var p: PackedFloat64Array = a.raw_point()
		ok(absf(a.tangent.length() - 1.0) < 1e-6 and p[0] >= 0.0 and p[0] <= 100.0 and p[2] > -26.0 and p[2] < 1.0, str(a))
	# The lines run along u, the loft's v across them: the end lines kept, held along v.
	var keep := PackedInt64Array([-1, -1, 0, 0])
	var faired := loft.faired(1.0, 3, PackedInt64Array(), keep, "v")
	ok(faired != null and faired.sheet_error != null and faired.sheet_error >= 0.0 and faired.sheet_error <= 1.05, str(faired.sheet_error))
	var f := faired.curvature_turns()
	ok(f.mean_turns.size() == 0 and f.mean_positive + f.mean_negative == 1, str(f))
	var coarse := loft.faired(1.0, 3, PackedInt64Array([6, 8]), keep, "v")
	ok(coarse.sheet_error <= 1.05 and coarse.curvature_turns().mean_turns.size() == 0, str(coarse.sheet_error))
	var message := refuses_as(func(): return loft.faired(1.0, 2), "surface_faired: ")
	ok(message.contains("degree 2"), message)
	message = refuses_as(func(): return loft.faired(0.01, 3, PackedInt64Array(), keep, "v"), "surface_faired: ")
	ok(message.contains("no fair free of inflections"), message)
	refuses_as(func(): return loft.faired(1e-3, 3, PackedInt64Array(), PackedInt64Array([0, 0])), "surface_faired: keep takes 4 levels")
	refuses_as(func(): return loft.faired(1e-3, 3, PackedInt64Array(), PackedInt64Array(), "w"), "no_inflection is 'u', 'v', 'uv'")
	refuses_as(func(): return loft.curvature_turns(7), "curvature_turns: ")

func test_highlight_kink_runs_straight_across_planes_and_kinks_at_a_fillet_seam():
	var block := CadaclysmSolid.cuboid(2, 2, 2)
	var k := block.highlight_kink(0, 16)
	ok(k != null and k.angle < 1e-9 and k.samples == 17, str(k))
	eq(k.at.size(), 3)
	var rounded := block.fillet([0], 0.5)
	var worst: CadaclysmHighlightKink = null
	for e in rounded.edge_rows:
		var h := rounded.highlight_kink(e)
		if h != null and (worst == null or h.angle > worst.angle):   # null: an edge of one face
			worst = h
	# Where the fillet's curvature meets a flat face's, the highlight lines break.
	ok(worst != null and worst.angle > deg_to_rad(45), str(worst))
	var d := worst.light_direction
	near(sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]), 1.0, 1e-9)
	refuses_as(func(): return block.highlight_kink(999), "highlight_kink: ")
	refuses_as(func(): return block.highlight_kink(-1), "highlight_kink: edge: -1 is not an index")

# The Python reference's draft tests: a 2 x 3 x 4 box's +x side drafted 5 degrees about its bottom
# loses a wedge of h^2 w tan(5)/2; the box's analysis reads its six kinds.
func draft_plane(z: float) -> Array:
	return [0, 0, z, 1, 0, 0, 0, 1, 0, 0, 0, 1]

func draft_facing(solid: CadaclysmSolid, n: Array) -> int:
	for f in solid.face_count:
		var z: PackedFloat64Array = solid.face_frame(f).raw.slice(9)
		if absf(z[0] - n[0]) < 1e-9 and absf(z[1] - n[1]) < 1e-9 and absf(z[2] - n[2]) < 1e-9:
			return f
	return -1

func test_draft_a_box_side_to_the_closed_form():
	var a := deg_to_rad(5.0)
	var block := CadaclysmSolid.cuboid(2, 3, 4)
	var side := draft_facing(block, [1, 0, 0])
	var out := block.draft([side], draft_plane(-2), a)
	ok(out != null, Cadaclysm.last_error())
	eq(out.face_count, 6)
	var want := 24 - 16 * 3 * tan(a) / 2
	near(out.mass(0.0)["volume"], want, 1e-9 * want)
	var at := out.draft_angle_at(side, [5, 0, 0], [0, 0, 2])
	ok(at != null, Cadaclysm.last_error())
	near(at.angle, a, 1e-12, str(at))
	eq(at.uv.size(), 2)
	near(at.raw_normal[0], cos(a), 1e-12, str(at))
	near(at.raw_normal[2], sin(a), 1e-12, str(at))
	# One face as an int reads as the list of it.
	near(block.draft(side, draft_plane(-2), a).mass(0.0)["volume"], want, 1e-9 * want)
	var both := block.draft_two_sided([side], draft_plane(0), a, a)
	var want_both := 24 - 2 * (4 * 3 * tan(a) / 2)
	near(both.mass(0.0)["volume"], want_both, 1e-9 * want_both)

func test_draft_analysis_reads_a_boxs_six_kinds():
	var block := CadaclysmSolid.cuboid(2, 3, 4)
	var top := draft_facing(block, [0, 0, 1])
	var bottom := draft_facing(block, [0, 0, -1])
	var side := draft_facing(block, [1, 0, 0])
	var rows := block.draft_analysis([0, 0, 1])
	eq(rows.size(), 6)
	for i in rows.size():
		var r: CadaclysmFaceDraft = rows[i]
		eq(r.face, i)
		eq(r.kind, "positive" if r.face == top else ("negative" if r.face == bottom else "vertical"), str(r))
		ok(r.undercut == 0.0 and r.area > 0.0, str(r))
	var t: CadaclysmFaceDraft = rows[top]
	near(t.min, PI / 2, 1e-9)
	near(t.area, 6.0, 1e-9)
	eq(t.positive, t.area)
	var drafted := block.draft([side], draft_plane(-2), deg_to_rad(5.0)).draft_analysis([0, 0, 1], deg_to_rad(1.0), 0.0)
	eq(drafted[side].kind, "positive")
	near(drafted[side].min, deg_to_rad(5.0), 1e-9)

func test_draft_refusals_are_named():
	var block := CadaclysmSolid.cuboid(2, 3, 4)
	var top := draft_facing(block, [0, 0, 1])
	refuses_as(func(): return block.draft([top], draft_plane(0), 0.1), "draft: ")
	refuses_as(func(): return block.draft([], draft_plane(0), 0.1), "draft: ")
	refuses_as(func(): return block.draft_two_sided([0, 0], draft_plane(0), 0.1, 0.1), "draft: ")
	refuses_as(func(): return block.draft_angle_at(9, [0, 0, 0], [0, 0, 1]), "draft_angle_at: face 9 of 6")
	refuses_as(func(): return block.draft_angle_at(0, [0, 0, 0], [0, 0, 0]), "draft_angle_at: ")
	refuses_as(func(): return block.draft_analysis([0, 0, 1], 2.0), "draft_analysis: ")

# The Python reference's parting-line tools: a face's exact area, curvature rates, split edges,
# isoclines and body draft, with the same shapes and numbers.
func parting_edges_at_z(solid: CadaclysmSolid, z: float) -> Array:
	var out := []
	for e in solid.edge_rows:
		var raw: PackedFloat64Array = e.raw_segments
		var level := raw.size() > 0
		for i in range(2, raw.size(), 3):
			if absf(raw[i] - z) >= 1e-9:
				level = false
		if level:
			out.append(e.index)
	return out

func parting_dot(a, b) -> float:
	return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]

func test_face_area_reads_each_face_exactly():
	var block := CadaclysmSolid.cuboid(40, 30, 20)
	var areas := []
	for f in block.face_count:
		var r: Dictionary = block.face_area(f)
		if not eq(r.size(), 4, Cadaclysm.last_error()):
			return
		ok(r["accuracy_met"] and not r["from_mesh"], str(r))
		areas.append(r["area"])
	areas.sort()
	ok(all_near(areas, [600, 600, 800, 800, 1200, 1200], 1e-9), str(areas))
	var can := CadaclysmSolid.cylinder(5, 8)
	var rounds := []
	for f in can.face_count:
		rounds.append(can.face_area(f, 1e-12)["area"])
	rounds.sort()
	var want := [25 * PI, 25 * PI, 80 * PI]
	for i in 3:
		near(rounds[i], want[i], 1e-10 * want[i], str(rounds))
	var total: float = rounds[0] + rounds[1] + rounds[2]
	near(total, can.mass(0.0)["area"], 1e-9 * total)
	refuses_as(func(): return block.face_area(6), "face_area: face 6 of 6")
	eq(block.face_area(6).size(), 0)
	refuses_as(func(): return block.face_area(0, NAN), "face_area: ")
	refuses_as(func(): return block.face_area(-1), "face_area: ")

func test_faces_mass_and_edges_mass_match_the_closed_forms():
	var can := CadaclysmSolid.cylinder(5, 8)
	var wall := -1
	for f in can.face_count:
		if absf(can.face_area(f, 1e-12)["area"] - 80 * PI) <= 1e-6:
			wall = f
	if not ok(wall >= 0, "no wall face"):
		return
	var m: Dictionary = can.faces_mass([wall], 1e-9)
	if not eq(m.size(), 10, Cadaclysm.last_error()):
		return
	ok(m["accuracy_met"], str(m))
	near(m["area"], 80 * PI, 1e-9 * 80 * PI, "wall area")
	var side := 80 * PI * (12.5 + 64.0 / 12.0)
	var want := [side, side, 80 * PI * 25]
	for i in 3:
		near(m["principal_moments"][i], want[i], 1e-8 * want[i], "wall moment %d" % i)
	near(m["radii"][2], 5.0, 5e-8, "wall radius")
	var rims := can.edge_rows.filter(func(e): return absf(can.edge_length(e.index, 1e-12).length - 10 * PI) <= 1e-6)
	if not eq(rims.size(), 2, "rims"):
		return
	var l: Dictionary = can.edges_mass(rims, 1e-9)
	if not eq(l.size(), 11, Cadaclysm.last_error()):
		return
	near(l["length"], 20 * PI, 1e-9 * 20 * PI, "rim length")
	var rim_want := [20 * PI * 25, 20 * PI * 28.5, 20 * PI * 28.5]
	for i in 3:
		near(l["principal_moments"][i], rim_want[i], 1e-9 * rim_want[i], "rim moment %d" % i)
	var ids := PackedInt32Array([rims[0].index, rims[1].index])
	near(can.edges_mass(ids, 1e-9)["length"], 20 * PI, 1e-9 * 20 * PI, "rim length by index")
	refuses_as(func(): return can.faces_mass([]), "faces_mass: no faces to measure")
	eq(can.faces_mass([]).size(), 0)
	refuses_as(func(): return can.faces_mass([0, 0]), "faces_mass: face 0 named twice")
	refuses_as(func(): return can.edges_mass([99]), "edges_mass: edge 99 of ")

func test_a_torus_surface_reads_its_curvature_rates():
	var s := CadaclysmSolid.torus(10, 3).face_surface(0)
	var dom := s.domain()
	var u0 := dom[0]
	var u1 := dom[1]
	var v0 := dom[2]
	var v1 := dom[3]
	var u := u0 + 0.37 * (u1 - u0)
	var v := v0 + 0.21 * (v1 - v0)
	var d3 := s.third_derivatives(u, v)
	if not eq(d3.size(), 10, Cadaclysm.last_error()):
		return
	var d2 := s.second_derivatives(u, v)
	for k in 6:
		ok(all_near(d3[k], d2[k], 1e-9), "derivative %d: %s vs %s" % [k, d3[k], d2[k]])
	var most := 0.0
	# Along dS/du and along dS/dv: one runs round the tube, where the curvature changes.
	for k in 2:
		var du := 1e-5 * (u1 - u0) if k == 0 else 0.0
		var dv := 1e-5 * (v1 - v0) if k == 1 else 0.0
		var along: PackedFloat64Array = d3[1 + k]
		var n := sqrt(parting_dot(along, along))
		var c := s.curvature_derivative(u, v, along)
		if not eq(c.size(), 12, Cadaclysm.last_error()):
			return
		ok(not c["umbilic"], str(c))
		ok(all_near(c["direction"], [along[0] / n, along[1] / n, along[2] / n], 1e-12), str(c["direction"]))
		var h := du + dv
		var k_lo := s.curvature(u - du, v - dv)
		var k_hi := s.curvature(u + du, v + dv)
		var fd_g := (k_hi.gaussian - k_lo.gaussian) / (2 * h * n)
		var fd_m := (k_hi.mean - k_lo.mean) / (2 * h * n)
		near(c["d_gaussian"], fd_g, 1e-5 * (1e-3 + absf(fd_g)), "d_gaussian along %d" % k)
		near(c["d_mean"], fd_m, 1e-5 * (1e-3 + absf(fd_m)), "d_mean along %d" % k)
		var g_dot: float = parting_dot(c["grad_gaussian"], c["direction"])
		var m_dot: float = parting_dot(c["grad_mean"], c["direction"])
		near(g_dot, c["d_gaussian"], 1e-9 * (1 + absf(c["d_gaussian"])), "grad_gaussian . direction")
		near(m_dot, c["d_mean"], 1e-9 * (1 + absf(c["d_mean"])), "grad_mean . direction")
		most = maxf(most, absf(c["d_gaussian"]))
	ok(most > 1e-4, "the largest Gaussian rate %s" % most)
	# The normal in doubles, dS/du x dS/dv: a direction along it has no tangent part.
	var a: PackedFloat64Array = d3[1]
	var b: PackedFloat64Array = d3[2]
	var normal := [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
	refuses_as(func(): return s.curvature_derivative(u, v, normal), "nurbs_surface_curvature_derivative: ")
	eq(s.curvature_derivative(u, v, normal).size(), 0)
	refuses_as(func(): return s.third_derivatives(u1 + 1, v), "nurbs_surface_third_derivatives: ")
	eq(s.third_derivatives(u1 + 1, v).size(), 0)

func test_a_sphere_is_umbilic_everywhere():
	var s := CadaclysmSolid.sphere(4).face_surface(0)
	var dom := s.domain()
	var c := s.curvature_derivative((dom[0] + dom[1]) / 2, dom[2] + 0.3 * (dom[3] - dom[2]), Vector3(1, 1, 1))
	if not eq(c.size(), 12, Cadaclysm.last_error()):
		return
	ok(c["umbilic"], str(c))
	near(absf(c["k1"]), 0.25, 1e-12)
	near(c["k1"], c["k2"], 1e-12)
	for key in ["d_k1", "d_k2", "d_gaussian", "d_mean"]:
		ok(absf(c[key]) < 1e-9, "%s = %s" % [key, c[key]])

func test_split_edge_cuts_a_box_edge_into_three():
	var block := CadaclysmSolid.cuboid(40, 30, 20)
	var long: CadaclysmEdge = null
	for e in block.edge_rows:
		if absf(block.edge_length(e.index).length - 40) < 1e-9:
			long = e
			break
	if not ok(long != null, "no edge of length 40"):
		return
	var out := block.split_edge(long, [0.75, 0.25])
	if not ok(out != null, Cadaclysm.last_error()):
		return
	eq(out.edge_rows.size(), 14)
	eq(out.face_count, 6)
	near(out.mass(0.0)["volume"], 24000, 24000 * 1e-12)
	var tens := 0
	for i in 14:
		if absf(out.edge_length(i).length - 10) < 1e-9:
			tens += 1
	eq(tens, 2)
	eq(block.split_edge(long.index, 0.5).edge_rows.size(), 13)
	eq(block.split_edge(long.index, PackedFloat64Array([0.5])).edge_rows.size(), 13)
	refuses_as(func(): return block.split_edge(12, [0.5]), "split_edge: edge 12 of 12")
	refuses_as(func(): return block.split_edge(0, []), "split_edge: no fractions")
	refuses_as(func(): return block.split_edge(0, [0.5, 0.5]), "split_edge: the fraction 0.5 is given twice")
	refuses_as(func(): return block.split_edge(0, "half"), "split_edge: ")

func test_isoclines_of_a_ball_and_the_split_along_them():
	var ball := CadaclysmSolid.sphere(10)
	var curves := ball.isoclines([0, 0, 1], deg_to_rad(30.0))
	if not ok(curves.size() > 0, Cadaclysm.last_error()):
		return
	for c in curves:
		ok(c["exact"] and c["error"] == 0.0, str(c))
		ok(c["face"] >= 0 and c["face"] < ball.face_count, str(c))
		var curve: CadaclysmNurbsCurve = c["curve"]
		var d0: float = curve.domain[0]
		var d1: float = curve.domain[1]
		for k in 9:
			var p := curve.point(d0 + (d1 - d0) * k / 8.0)
			near(sqrt(parting_dot(p, p)), 10, 1e-9, str(p))
			near(p[2], 5, 1e-9, str(p))
	var split := ball.split_along_isocline(Vector3(0, 0, 1), deg_to_rad(30.0))
	if not ok(split != null, Cadaclysm.last_error()):
		return
	ok(split.face_count > ball.face_count, "%d faces" % split.face_count)
	var whole: float = ball.mass(0.0)["volume"]
	near(split.mass(0.0)["volume"], whole, 1e-8 * whole)
	refuses_as(func(): return ball.isoclines([0, 0, 0], 0.1), "isoclines: ")
	eq(ball.isoclines([0, 0, 0], 0.1).size(), 0)
	refuses_as(func(): return ball.isoclines([0, 0, 1], PI / 2), "isoclines: ")
	refuses_as(func(): return ball.split_along_isocline([0, 0, 1], NAN), "split_along_isocline: ")

func test_body_draft_of_a_box_is_the_frustum():
	var block := CadaclysmSolid.cuboid(40, 30, 20)
	var bottom := parting_edges_at_z(block, -10)
	if not eq(bottom.size(), 4, str(bottom)):
		return
	var a := deg_to_rad(5.0)
	var out := block.body_draft(bottom, [0, 0, 1], a, a)
	if not ok(out != null, Cadaclysm.last_error()):
		return
	var t := 20 * tan(a)
	var want := 20.0 / 6.0 * (40 * 30 + 4 * (40 - t) * (30 - t) + (40 - 2 * t) * (30 - 2 * t))
	eq(out.face_count, 6)
	near(out.mass(0.0)["volume"], want, 1e-8 * want)
	var objects := []
	for i in bottom:
		objects.append(block.edge_rows[i])
	near(block.body_draft(objects, Vector3(0, 0, 1), a, a).mass(0.0)["volume"], want, 1e-8 * want)
	near(block.body_draft(PackedInt64Array(bottom), [0, 0, 1], a, a).mass(0.0)["volume"], want, 1e-8 * want)
	refuses_as(func(): return block.body_draft([], [0, 0, 1], a, a), "body_draft: no parting edges")
	refuses_as(func(): return block.body_draft([bottom[0], parting_edges_at_z(block, 10)[0]], [0, 0, 1], a, a),
		"body_draft: the parting edges do not lie in one plane")
	refuses_as(func(): return block.body_draft(0, [0, 0, 1], a, a), "body_draft: edges")

func pentagon_strips() -> Array:
	var corners := []
	for k in 5:
		var a := TAU * k / 5 + 0.1 * sin(3 * k)
		corners.append([cos(a), sin(a), 0.0])
	var strips := []
	for i in 5:
		var p: Array = corners[i]
		var q: Array = corners[(i + 1) % 5]
		strips.append(CadaclysmSolid.loft_curves([segment(p, q), segment([1.6 * p[0], 1.6 * p[1], 0], [1.6 * q[0], 1.6 * q[1], 0])], 1))
	return [corners, strips]

func test_n_sided_patch_fills_a_pentagon_of_strips():
	# Five flat strips round a pentagon in z = 0, each lofted from a side outward: the hole's
	# side is each loft's "v0". Given every way the wrapper takes a boundary.
	var made := pentagon_strips()
	var corners: Array = made[0]
	var strips: Array = made[1]
	var edge := segment(corners[3], corners[4])
	var boundaries := [[strips[0], "v0"], [strips[1], "v0", 1], {"sheet": strips[2], "side": "v0", "range": [1.0, 0.0]},
		edge, {"sheet": strips[4], "side": "v0", "level": 2, "face": 0}]
	var fill := CadaclysmSolid.n_sided_patch(boundaries, 1.0, 1e-6)
	var r: CadaclysmPatchReport = fill.patch_report
	eq(fill.face_count, 5)
	eq(r.faces, 5)
	ok(r.boundary.gap <= 1e-9 and r.boundary.angle <= 1e-6 and r.internal.angle <= 1e-6 and r.corner_angle <= 1e-9, str(r))
	ok(r.boundary.samples > 0 and r.internal.samples > 0 and r.boundary.gap_at.size() == 3, str(r))
	eq(fill.sheet_error, null)
	# Face 0 meets strip 0's second half along its v0 side, face 4 the first half along u1.
	for row in [[0, "v0"], [4, "u1"]]:
		var k := fill.continuity(row[1], strips[0], "v0", row[0])
		ok(k.gap <= 1e-9 and k.angle <= 1e-6, "%s %s" % [row, k])
	# Into the ring: watertight round the hole but where the curve stood in for strip 3.
	var report: CadaclysmJoinReport = CadaclysmSolid.join_sheets([strips[0], strips[1], strips[2], strips[4], fill], 1e-6)[1]
	# Naked: the four strips' outer sides, the two radial sides beside the gap, the curve's two halves.
	ok(report.refused == 0 and report.naked_after == 4 + 2 + 2, str(report))
	# Every boundary a sheet's side: the curve's place taken by strip 3, the same five faces.
	var sides := []
	for s in strips:
		sides.append([s, "v0"])
	var whole := CadaclysmSolid.n_sided_patch(sides, 1.0, 1e-6)
	ok(whole.face_count == 5 and whole.patch_report.boundary.angle <= 1e-6, str(whole.patch_report))
	refuses_as(func(): return CadaclysmSolid.n_sided_patch(boundaries.slice(0, 2)), "n_sided_patch: ")
	refuses_as(func(): return CadaclysmSolid.n_sided_patch([{"sheet": strips[0], "side": "v0", "bulge": 2}, sides[1], sides[2]]), "n_sided_patch: boundary 0: unknown keys ['bulge']")
	refuses_as(func(): return CadaclysmSolid.n_sided_patch([[strips[0]], sides[1], sides[2]]), "n_sided_patch: boundary 0 is [sheet, side] or [sheet, side, level]")
	refuses_as(func(): return CadaclysmSolid.n_sided_patch([7, sides[1], sides[2]]), "n_sided_patch: boundary 0 is a CadaclysmNurbsCurve")
	refuses_as(func(): return CadaclysmSolid.n_sided_patch([[strips[0], "w1"], sides[1], sides[2]]), "a side is 'u0', 'u1', 'v0' or 'v1', not 'w1'")
	# A level of 3 on one side of an otherwise good ring is the level's refusal, not the ring's
	# (a binding that sends every side at G2 passes everything above).
	var bad := []
	for i in 5:
		bad.append([strips[i], "v0", 3 if i == 1 else 2])
	refuses_as(func(): return CadaclysmSolid.n_sided_patch(bad, 1.0, 1e-6), "n_sided_patch: ")

func test_fillet_surfaces_rolls_a_ball_between_two_sheets():
	var floor_ := CadaclysmSolid.loft_curves([segment([0, 0, 0], [4, 0, 0]), segment([0, 3, 0], [4, 3, 0])], 1)
	var wall := CadaclysmSolid.loft_curves([segment([0, 0, 0], [0, 3, 0]), segment([0, 0, 4], [0, 3, 4])], 1)
	var found = null
	for flips in [[false, false], [true, false], [false, true], [true, true]]:
		var got = CadaclysmSolid.fillet_surfaces(floor_, wall, 1.0, NAN, flips[0], flips[1], 1e-4)
		if got == null:
			continue
		var p: PackedFloat64Array = got[1].point(got[1].domain[0])
		if p[0] > 0 and absf(p[2]) <= 1e-9:
			found = got
			break
	ok(found != null, "a flip pair puts the ball between the two sheets")
	if found == null:
		return
	var sheet: CadaclysmSolid = found[0]
	var ra: CadaclysmNurbsCurve = found[1]
	var rb: CadaclysmNurbsCurve = found[2]
	# The rails are the caller's: they outlive the two sheets and the fillet.
	floor_ = null
	wall = null
	found = null
	eq(sheet.face_count, 1)
	ok(sheet.sheet_error != null and sheet.sheet_error >= 0 and sheet.sheet_error <= 1e-4, str(sheet.sheet_error))
	near(ra.point(ra.domain[0])[0], 1.0, 1e-4)
	near(rb.point(rb.domain[0])[2], 1.0, 1e-4)
	var a := CadaclysmSolid.loft_curves([segment([0, 0, 0], [4, 0, 0]), segment([0, 3, 0], [4, 3, 0])], 1)
	var b := CadaclysmSolid.loft_curves([segment([0, 0, 0], [0, 3, 0]), segment([0, 0, 4], [0, 3, 4])], 1)
	refuses_as(func(): return CadaclysmSolid.fillet_surfaces(a, b, 0.0), "fillet_surfaces: ")
	eq(CadaclysmSolid.fillet_surfaces(a, b, 0.0), null)

# Two bicubic patches -- a fender's top and a door's side -- sharing the crease row, joined.
func fender_and_door() -> CadaclysmSolid:
	var length := 400.0
	var a_rows := []
	var b_rows := []
	for y in [0.0, length / 3, 2 * length / 3, length]:
		var s := sin(PI * y / length)
		var c := [150.0 + 8.0 * s, y, 6.0 * s]
		a_rows.append(CadaclysmNurbsCurve.create([[0.0, y, 10.0], [50.0, y, 14.0], [100.0, y, 12.0], c], 3))
		b_rows.append(CadaclysmNurbsCurve.create([c, [c[0] + 14, y, c[2] - 60], [c[0] + 10, y, c[2] - 130], [c[0] - 4, y, c[2] - 200]], 3))
	var a := CadaclysmSolid.loft_curves(a_rows, 3, true)
	var b := CadaclysmSolid.loft_curves(b_rows, 3, true)
	var joined = CadaclysmSolid.join_sheets([a, b], 1e-6)
	eq(joined[1].sewn, 1)
	return joined[0]

func test_fillet_rounds_a_spline_edge_at_a_constant_and_a_varying_radius():
	var shell := fender_and_door()
	var crease := []
	for e in shell.edge_rows:
		if e.faces.size() == 2:
			crease.append(e)
	eq(crease.size(), 1)
	eq(crease[0].kind, "nurbs")
	var constant := shell.fillet(crease, 12.0, 1e-3)
	var varying := shell.fillet(crease, 8.0, 1e-3, 20.0)
	var same := shell.fillet(crease, 12.0, 1e-3, 12.0)
	eq(constant.face_count, 3)
	eq(varying.face_count, 3)
	# The fillet cuts the corner off: less area than the sharp shell, and more taken by the
	# larger ball on average (8 to 20 against 12 all along).
	ok(area(varying) < area(constant) and area(constant) < area(shell), "%s %s %s" % [area(varying), area(constant), area(shell)])
	near(area(same), area(constant), 1e-9)
	# A straight edge takes a varying radius too, on the general rolling ball.
	ok(CadaclysmSolid.cuboid(10, 10, 10).fillet([0], 1.0, 1e-6, 2.0).mass(1e-6)["volume"] < 1000, "a varying radius on a box takes material")

func test_fillet_law_with_stations_at_the_ends_is_the_varying_fillet():
	var shell := fender_and_door()
	var crease := []
	for e in shell.edge_rows:
		if e.faces.size() == 2:
			crease.append(e)
	var varying := shell.fillet(crease, 8.0, 1e-3, 20.0)
	var lawed := shell.fillet_law(crease, [[0.0, 8.0], [1.0, 20.0]], 1e-3)
	eq(lawed.face_count, 3)
	near(area(lawed), area(varying), 1e-3)
	# A swell in the middle takes more than 8 all along and less than 20 all along.
	var swell := area(shell.fillet_law([crease[0].index], [[0.0, 8.0], [0.5, 20.0], [1.0, 8.0]], 1e-3))
	ok(swell < area(shell.fillet(crease, 8.0, 1e-3)) and swell > area(shell.fillet(crease, 20.0, 1e-3)), "the swell takes %s" % swell)
	var none := refuses_as(func(): return shell.fillet_law(crease, [], 1e-3), "fillet: ")
	ok(none.contains("at least one station"), none)
	# A straight edge takes a law on the general rolling ball.
	ok(CadaclysmSolid.cuboid(10, 10, 10).fillet_law([0], [[0.0, 1.0], [1.0, 2.0]]).mass(1e-6)["volume"] < 1000, "a radius law on a box takes material")

func test_fillet_chord_and_fillet_asymmetric_round_a_box_edge():
	var box := CadaclysmSolid.cuboid(40, 30, 20)
	var edge = null
	for e in box.edge_rows:
		if e.kind == "line" and e.faces.size() == 2:
			edge = e
			break
	ok(edge != null, "a box has a line edge")
	var length: float = box.edge_length(edge.index, 1e-9).length
	var quarter := 1.0 - PI / 4.0
	var r := 4.0 / sqrt(2.0)
	var want_chord := 24000.0 - length * r * r * quarter
	var chorded: float = box.fillet_chord([edge], 4.0).mass(1e-6)["volume"]
	ok(absf(chorded - want_chord) <= 1e-6 * want_chord, "fillet_chord's volume %s against %s" % [chorded, want_chord])
	var want_asym := 24000.0 - length * 6.0 * 2.0 * quarter
	var asym: float = box.fillet_asymmetric([edge.index], edge.faces[0], 6.0, 2.0).mass(1e-6)["volume"]
	ok(absf(asym - want_asym) <= 1e-6 * want_asym, "fillet_asymmetric's volume %s against %s" % [asym, want_asym])
	var zero := refuses_as(func(): return box.fillet_chord([edge], 0.0), "fillet: ")
	ok(zero.contains("the chord must be positive"), zero)
	var flat := refuses_as(func(): return box.fillet_asymmetric([edge], edge.faces[0], 6.0, 0.0), "fillet: ")
	ok(flat.contains("distances must be positive"), flat)
	# A conic of the quarter circle's rho is the round itself.
	var round_: float = box.fillet([edge], 4.0).mass(1e-6)["volume"]
	var rho := sqrt(0.5) / (1.0 + sqrt(0.5))
	var conic: float = box.fillet_shaped([edge], 4.0, "conic", rho, 1e-5).mass(1e-6)["volume"]
	ok(absf(conic - round_) <= 1e-6 * round_, "fillet_shaped's conic volume %s against %s" % [conic, round_])
	var past := refuses_as(func(): return box.fillet_shaped([edge], 4.0, "conic", 1.5), "fillet: ")
	ok(past.contains("rho"), past)
	# Every edge with each corner set back 5; one edge rounded from 5 past its start to 8 short of its end.
	var setback: int = box.fillet_setback(box.edge_rows, 2.0, 5.0).face_count
	ok(setback == 66, "fillet_setback gave %s faces, want 66" % setback)
	var partial: int = box.fillet_partial([edge], 2.0, 5.0, 8.0).face_count
	ok(partial == 9, "fillet_partial gave %s faces, want 9" % partial)
	# An ellipse 6 by 2 across the right angle; a radius law "2 + 2 s" along the edge.
	var ellipse: float = box.fillet_elliptical([edge], edge.faces[0], 6.0, 2.0).mass(1e-6)["volume"]
	ok(absf(ellipse - want_asym) <= 1e-6 * want_asym, "fillet_elliptical's volume %s against %s" % [ellipse, want_asym])
	var want_law := 24000.0 - length * quarter * 28.0 / 3.0
	var law: float = box.fillet_law_expr([edge], "=2 + 2 * s").mass(1e-6)["volume"]
	# The ball's envelope leans out of the sections by the square of the law's slope: to 1e-5.
	ok(absf(law - want_law) <= 1e-5 * want_law, "fillet_law_expr's volume %s against %s" % [law, want_law])
	var through_zero := refuses_as(func(): return box.fillet_law_expr([edge], "=2 - 4 * s"), "fillet: ")
	ok(through_zero.contains("a radius must be positive"), through_zero)
	# A run-out: 2 short of the start and 3 of the end, each over 4 -- the smoothstep's 13/35 there.
	var want_run := 24000.0 - quarter * 4.0 * (length - 13.0 + 8.0 * 13.0 / 35.0)
	var run_out: float = box.fillet_run_out([edge], 2.0, 2.0, 3.0, 4.0, 1e-4).mass(1e-6)["volume"]
	ok(absf(run_out - want_run) <= 1e-6 * want_run, "fillet_run_out's volume %s against %s" % [run_out, want_run])
	# Chamfers on the edge at y = -15, z = 10: varying 2 to 6, the same by a law, by face offset, a corner, two faces.
	var front = null
	for e in box.edge_rows:
		var at: bool = e.is_line
		for p in e.segments:
			at = at and absf(p.y + 15.0) < 1e-6 and absf(p.z - 10.0) < 1e-6
		if at:
			front = e
			break
	ok(front != null, "a box has an edge at y = -15, z = 10")
	var varying: float = box.chamfer_varying([front], 2.0, 6.0).mass(1e-6)["volume"]
	var want_varying := 24000.0 - 40.0 * (4.0 + 12.0 + 36.0) / 6.0
	ok(absf(varying - want_varying) <= 1e-4 * want_varying, "chamfer_varying's volume %s against %s" % [varying, want_varying])
	var claw: float = box.chamfer_law([front], [[0.0, 2.0], [1.0, 6.0]]).mass(1e-6)["volume"]
	ok(absf(claw - varying) <= 1e-6 * varying, "chamfer_law's volume %s against %s" % [claw, varying])
	var offset: float = box.chamfer_offset(box.edge_rows, 2.0).mass(1e-6)["volume"]
	var even: float = box.chamfer(box.edge_rows, 2.0).mass(1e-6)["volume"]
	ok(absf(offset - even) <= 1e-9, "chamfer_offset's volume %s against %s" % [offset, even])
	var corner: int = box.find_vertex(Vector3(20, 15, 10), 1e-6)
	var cut: float = box.chamfer_vertex(corner, [2.0, 3.0, 4.0]).mass(1e-6)["volume"]
	ok(absf(cut - 23996.0) <= 1e-7, "chamfer_vertex's volume %s" % cut)
	var faces: float = box.chamfer_faces(front.faces[0], front.faces[1], 6.0, 2.0).mass(1e-6)["volume"]
	ok(absf(faces - 23760.0) <= 1e-6 * 23760.0, "chamfer_faces's volume %s" % faces)

func test_fillet_full_round_and_fillet_rule_round_by_faces():
	var rib := CadaclysmSolid.cuboid(40, 6, 12)
	var top := rib.faces().planar().facing(Vector3(0, 0, 1)).one()
	var front := rib.faces().planar().facing(Vector3(0, -1, 0)).one()
	var back := rib.faces().planar().facing(Vector3(0, 1, 0)).one()
	var want := 40.0 * 6.0 * 12.0 - 40.0 * 9.0 * (2.0 - PI / 2.0)
	var rounded: float = rib.fillet_full_round(front, top, back).mass(1e-6)["volume"]
	ok(absf(rounded - want) <= 1e-3 * want, "fillet_full_round's volume %s against %s" % [rounded, want])
	var past := refuses_as(func(): return rib.fillet_full_round(front, rib.face_count + 3, back), "fillet: ")
	ok(past.contains("no such face"), past)
	var body := CadaclysmSolid.cuboid(40, 30, 5).join(CadaclysmSolid.cylinder(6, 8).translate(0, 0, 2.5))
	var faces := []
	for f in body.face_count:
		faces.append(f)
	var before: float = body.mass(1e-6)["volume"]
	var ridged: float = body.fillet_rule(faces, 1.0, PackedInt32Array(), "convex", 0.05).mass(1e-6)["volume"]
	ok(ridged < before, "fillet_rule convex: volume %s not below %s" % [ridged, before])
	var valleys := refuses_as(func(): return rib.fillet_rule([0, 1, 2, 3, 4, 5], 1.0, PackedInt32Array(), "concave"), "fillet: ")
	ok(valleys.contains("no edge between the faces matches the rule"), valleys)
	refuses(func(): return rib.fillet_rule([0], 1.0, PackedInt32Array(), "ridges"))

# ---- closest point from a point: the cube's face, edge and vertex feet and the sphere's pinned to
# their closed forms (literals, not read back through the wrapper; the doubles through raw_point
# and raw_normal), max_distance on both sides, the projector equal to the one-shot (uv included)
# after its solid is closed, and the refusals (null, the reason in last_error).

const CP_SQRT_HALF := 0.7071067811865476
const CP_INV_SQRT3 := 0.5773502691896258
# query, point, distance, kind, uv (empty off a face), normal
const CP_CUBE_FEET := [
	[[20, 0, 0], [5, 0, 0], 15.0, "face", [5, 5], [1, 0, 0]],
	[[8, 8, 0], [5, 5, 0], 4.242640687119285, "edge", [], [CP_SQRT_HALF, CP_SQRT_HALF, 0]],
	[[8, 8, 8], [5, 5, 5], 5.196152422706632, "vertex", [], [CP_INV_SQRT3, CP_INV_SQRT3, CP_INV_SQRT3]],
	[[1, 0, 0], [5, 0, 0], 4.0, "face", [5, 5], [1, 0, 0]],
	[[0, -7, 2], [0, -5, 2], 2.0, "face", [5, 7], [0, -1, 0]],
	[[5, 1, 2], [5, 1, 2], 0.0, "face", [6, 7], [1, 0, 0]],
]

func cp_foot_is(foot, row: Array) -> void:
	if not ok(foot != null, "no foot for %s: %s" % [str(row[0]), Cadaclysm.last_error()]):
		return
	var what := str(foot)
	ok(foot is CadaclysmPointFoot, what)
	ok(all_near(foot.raw_point, row[1]) and absf(foot.distance - row[2]) <= 1e-9, what)
	ok(v3near(foot.point, Vector3(row[1][0], row[1][1], row[1][2]), 1e-5), what)
	ok(foot.kind == row[3] and foot.refined and all_near(foot.raw_normal, row[5]), what)
	ok(all_near(foot.uv, row[4]), what)
	if row[3] == "edge":
		ok(foot.edge >= 0 and foot.edge < 12, what)
	else:
		eq(foot.edge, -1, what)

func test_closest_point_names_a_cubes_face_edge_and_vertex_in_closed_form():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	for row in CP_CUBE_FEET:
		cp_foot_is(cube.closest_point(row[0]), row)
	var p: Array = CP_CUBE_FEET[0][0]
	ok(cube.closest_point(Vector3(20, 0, 0), INF, 0.0).equals(cube.closest_point(p)), "INF and 0 are no limit and unset")
	var sphere := CadaclysmSolid.sphere(2)
	var foot := sphere.closest_point([0, 3, 4])
	near(foot.distance, 3.0, 1e-9)
	ok(all_near(foot.raw_point, [0, 1.2, 1.6]) and all_near(foot.raw_normal, [0, 0.6, 0.8]), str(foot))
	eq(foot.kind, "face")
	var inside := sphere.closest_point([0, 0, 0.5])
	near(inside.distance, 1.5, 1e-9)
	ok(all_near(inside.raw_point, [0, 0, 2]), str(inside))

func test_closest_point_edge_is_the_public_edge_number():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var p := [8, 8, 1]
	var edge: int = cube.closest_point(p).edge
	var foot = cube.edge_closest_point(edge, p)
	ok(foot is Dictionary, Cadaclysm.last_error())
	ok(all_near(foot["raw_point"], [5, 5, 1]), str(foot))
	ok(v3near(foot["point"], Vector3(5, 5, 1), 1e-5), str(foot))
	near(foot["distance"], 4.242640687119285, 1e-9)
	# A straight edge: the arc length to the foot is the chord from the edge's start.
	var start := cube.edge_point_at_length(edge, 0)
	var s: float = start.point.distance_to(foot["point"])
	var at := cube.edge_point_at_length(edge, s)
	ok(v3near(at.point, foot["point"], 1e-5), "the point at that arc length")
	near(at.parameter, foot["t"], 1e-5)
	eq(refuses(func(): return cube.edge_closest_point(99, p), "edge_closest_point: "), "edge_closest_point: edge 99 of 12")
	eq(cube.edge_closest_point(99, p), null)
	refuses(func(): return cube.edge_closest_point(-1, p), "edge_closest_point: no edge -1")

func test_closest_point_max_distance_on_both_sides():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var far := Vector3(20, 0, 0)
	eq(cube.closest_point(far, 14.9), null)
	eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
	near(cube.closest_point(far, 15.1).distance, 15.0, 1e-9)
	ok(cube.closest_point(far, INF) != null, "INF is no limit")
	ok(cube.closest_point([5, 1, 2], 0.0) != null, "0 keeps a point on the body")
	eq(cube.closest_point([5.5, 1, 2], 0.0), null)
	eq(refuses(func(): return cube.closest_point(Vector3.ZERO, -1.0), "closest_point: "),
		"closest_point: the max distance must not be negative")
	eq(cube.closest_point(Vector3.ZERO, -1.0), null)
	refused(func(): return cube.closest_point(Vector3.ZERO, NAN, -1.0), "closest_point: ")
	refused(func(): return cube.closest_point(Vector3.ZERO, NAN, INF), "closest_point: ")
	refused(func(): return cube.closest_point([NAN, 0, 0]), "closest_point: ")
	refused(func(): return cube.closest_point([0, 0]), "closest_point: ")

func test_a_projector_answers_as_the_one_shot_and_outlives_its_solid():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var want := []
	for row in CP_CUBE_FEET:
		want.append(cube.closest_point(row[0]))
	var projector := cube.projector()
	ok(projector != null, Cadaclysm.last_error())
	cube.close()
	for i in CP_CUBE_FEET.size():
		var got := projector.closest_point(CP_CUBE_FEET[i][0])
		ok(got != null and got.equals(want[i]), "%s != %s" % [str(got), str(want[i])])
		cp_foot_is(got, CP_CUBE_FEET[i])
	eq(projector.closest_point(CP_CUBE_FEET[0][0], 14.9), null)
	eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
	ok(projector.closest_point(CP_CUBE_FEET[0][0], 15.1).equals(want[0]), "within 15.1")
	eq(refuses(func(): return projector.closest_point(Vector3.ZERO, -1.0), "projector_closest_point: "),
		"projector_closest_point: the max distance must not be negative")
	refused(func(): return CadaclysmSolid.sphere(1).projector(-1.0), "projector_new: ")
	eq(CadaclysmSolid.sphere(1).projector(-1.0), null)
	eq(projector.closed, false)
	projector.close()
	eq(projector.closed, true)
	eq(refuses(func(): return projector.closest_point(Vector3.ZERO), "projector: closed"), "projector: closed")
	eq(projector.closest_point(Vector3.ZERO), null)
	projector.close()   # idempotent
	eq(projector.closed, true)

func test_face_closest_point_stays_on_its_face():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var top := -1
	for f in cube.face_count:
		if cube.face_ref(f)[6] > 0.5:
			top = f
	var foot := cube.face_closest_point(top, [20, 0, 0])
	ok(all_near(foot.raw_point, [5, 0, 5]), str(foot))
	near(foot.distance, 15.811388300841896, 1e-9)
	ok(foot.kind == "edge" and foot.refined, str(foot))
	var inner := cube.face_closest_point(top, [1, 2, 9])
	ok(all_near(inner.raw_point, [1, 2, 5]) and all_near(inner.raw_normal, [0, 0, 1]), str(inner))
	ok(inner.kind == "face" and inner.index == top and inner.edge == -1 and inner.uv.size() == 2, str(inner))
	eq(refuses(func(): return cube.face_closest_point(99, Vector3.ZERO), "face_closest_point: "),
		"face_closest_point: face 99 of 6")
	eq(cube.face_closest_point(99, Vector3.ZERO), null)

func test_a_nurbs_curves_closest_point_and_its_axis():
	var circle := CadaclysmCircle.create(XY, 2).to_nurbs()
	var foot := circle.closest_point([0, 5, 0])
	ok(foot != null, Cadaclysm.last_error())
	ok(all_near(foot.raw_point, [0, 2, 0]) and foot.unique, str(foot))
	ok(all_near(circle.point(foot.t), foot.raw_point, 1e-12), "the foot's parameter")
	var axis := circle.closest_point(Vector3(0, 0, 3))
	eq(axis.unique, false, str(axis))
	near(Vector3(axis.raw_point[0], axis.raw_point[1], axis.raw_point[2]).length(), 2.0, 1e-6)
	refused(func(): return circle.closest_point([INF, 0, 0]), "nurbs_curve_closest_point: ")
	eq(circle.closest_point([INF, 0, 0]), null)

# ---- closest points from a curve: a point within reach of a line, two skew lines and a line
# through or past the 2-cube pinned to their closed forms (literals, not read back through the
# wrapper; the doubles through the raw_ properties), max_distance on both sides, the projector
# equal to the one-shot, the nearest object naming its item with a curve's and a point's answer,
# and the refusals (null, the reason in last_error).

const CC_SHIFTS := [[0.0, 0.0, 0.0], [1e4, -1e4, 5e3], [1e6, -1e6, 5e5]]

func cc_plus(s: Array, p: Array) -> Array:
	return [s[0] + p[0], s[1] + p[1], s[2] + p[2]]

func cc_segment(a: Array, b: Array) -> CadaclysmNurbsCurve:
	return CadaclysmNurbsCurve.create([a, b], 1)

# 1e-12 (or `base`) relative to the shift's largest coordinate, as the other wrappers' tests take it.
func cc_scaled(s: Array, base := 1e-12) -> float:
	return base * (1.0 + maxf(absf(s[0]), maxf(absf(s[1]), absf(s[2]))))

func test_curve_closest_points_a_point_within_reach_of_a_line():
	for s in CC_SHIFTS:
		var line := cc_segment(s, cc_plus(s, [10, 0, 0]))
		var p := cc_plus(s, [3, 4, 0])
		var foot := line.closest_point(p, 4.1)
		if not ok(foot != null, Cadaclysm.last_error()):
			return
		near(foot.t, 0.3, 1e-12)
		ok(all_near(foot.raw_point, cc_plus(s, [3, 0, 0]), cc_scaled(s)) and foot.unique, str(foot))
		eq(line.closest_point(p, 3.9), null)
		eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
		var unlimited := line.closest_point(p)
		for limit in [NAN, INF]:
			var same := line.closest_point(p, limit)
			ok(same.t == unlimited.t and same.raw_point == unlimited.raw_point and same.unique == unlimited.unique,
				"%s is no limit" % str(limit))
	var line := cc_segment([0, 0, 0], [10, 0, 0])
	eq(refuses(func(): return line.closest_point([3, 4, 0], -1.0), "nurbs_curve_closest_point_within: "),
		"nurbs_curve_closest_point_within: the max distance must not be negative")
	eq(line.closest_point([3, 4, 0], -1.0), null)

func test_curve_closest_points_two_skew_lines_meet_at_their_closed_form():
	for s in CC_SHIFTS:
		var a := cc_segment(s, cc_plus(s, [10, 0, 0]))
		var b := cc_segment(cc_plus(s, [3, -5, 2]), cc_plus(s, [3, 5, 2]))
		for limit in [2.1, NAN, INF]:
			var pair := a.closest_points(b, limit)
			if not ok(pair is CadaclysmCurvePair, "limit %s: %s" % [str(limit), Cadaclysm.last_error()]):
				return
			near(pair.distance, 2.0, 1e-9)
			near(pair.t_a, 0.3, 1e-12)
			near(pair.t_b, 0.5, 1e-12)
			ok(all_near(pair.raw_point_a, cc_plus(s, [3, 0, 0]), cc_scaled(s)), str(pair))
			ok(all_near(pair.raw_point_b, cc_plus(s, [3, 0, 2]), cc_scaled(s)), str(pair))
		var swapped := b.closest_points(a)
		near(swapped.t_a, 0.5, 1e-12)
		near(swapped.t_b, 0.3, 1e-12)
		ok(all_near(swapped.raw_point_a, cc_plus(s, [3, 0, 2]), cc_scaled(s)), str(swapped))
		ok(a.closest_points(b).equals(a.closest_points(b, INF)), "the default is no limit")
		eq(a.closest_points(b, 1.9), null)
		eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
		eq(refuses(func(): return a.closest_points(b, -1.0), "nurbs_curve_closest_points: "),
			"nurbs_curve_closest_points: the max distance must not be negative")
		eq(a.closest_points(b, -1.0), null)

func test_curve_closest_points_a_line_through_the_cube_crosses_its_first_face():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var through := cc_segment([-3, 0.1, 0.2], [3, 0.1, 0.2])
	var foot := cube.curve_closest_points(through)
	if not ok(foot is CadaclysmCurveBodyFoot, Cadaclysm.last_error()):
		return
	ok(foot.crossing and foot.distance == 0.0, str(foot))
	near(foot.t, 1.0 / 3.0, 1e-9)
	ok(all_near(foot.raw_point_on_curve, [-1, 0.1, 0.2]) and all_near(foot.raw_point_on_body, [-1, 0.1, 0.2]), str(foot))
	ok(v3near(foot.point_on_body, Vector3(-1, 0.1, 0.2), 1e-5), str(foot))
	ok(foot.kind == "face" and foot.edge == -1 and foot.uv.size() == 2 and all_near(foot.raw_normal, [-1, 0, 0]), str(foot))
	var projector := cube.projector()
	ok(projector.curve_closest_points(through).equals(foot), "the projector answers as the one-shot")
	for bad in [-1.0, INF]:
		eq(refuses(func(): return cube.curve_closest_points(through, NAN, bad), "curve_closest_points: "),
			"curve_closest_points: tolerance must be positive and finite")
	ok(cube.curve_closest_points(through, NAN, 0.0) != null, "0 is an unset tolerance")
	eq(refuses(func(): return cube.curve_closest_points(through, -1.0), "curve_closest_points: "),
		"curve_closest_points: the max distance must not be negative")
	eq(cube.curve_closest_points(through, -1.0), null)
	eq(refuses(func(): return projector.curve_closest_points(through, -1.0), "projector_curve_closest_points: "),
		"projector_curve_closest_points: the max distance must not be negative")
	projector.close()
	eq(refuses(func(): return projector.curve_closest_points(through), "projector: closed"), "projector: closed")

func test_curve_closest_points_a_line_past_an_edge_and_a_projector_answering_as_the_one_shot():
	for s in CC_SHIFTS:
		var tol := cc_scaled(s, 1e-9)
		var cube := CadaclysmSolid.cuboid(2, 2, 2).translate(s[0], s[1], s[2])
		var line := cc_segment(cc_plus(s, [2, -0.5, 2]), cc_plus(s, [2.5, 0.5, 2.5]))
		var projector := cube.projector()
		var foot := cube.curve_closest_points(line, 1.5)
		if not ok(foot != null, Cadaclysm.last_error()):
			return
		ok(not foot.crossing and foot.kind == "edge" and foot.uv.is_empty(), str(foot))
		near(foot.distance, sqrt(2.0), tol)
		near(foot.t, 0.0, 1e-9)
		ok(all_near(foot.raw_point_on_curve, cc_plus(s, [2, -0.5, 2]), tol), str(foot))
		ok(all_near(foot.raw_point_on_body, cc_plus(s, [1, -0.5, 1]), tol), str(foot))
		ok(foot.edge >= 0, str(foot))
		var at = cube.edge_closest_point(foot.edge, foot.raw_point_on_curve)
		ok(all_near(at["raw_point"], foot.raw_point_on_body, tol), "the public edge's foot")
		near(at["distance"], foot.distance, tol)
		eq(cube.curve_closest_points(line, 1.4), null)
		eq(projector.curve_closest_points(line, 1.4), null)
		eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
		ok(projector.curve_closest_points(line, 1.5).equals(foot), "within 1.5")
		ok(projector.curve_closest_points(line).equals(cube.curve_closest_points(line)), "no limit")
		ok(cube.curve_closest_points(line, NAN).equals(cube.curve_closest_points(line, INF)), "NaN and INF")

func test_curve_closest_points_the_nearest_object_names_its_item():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var line := cc_segment([2, -0.5, 2], [2.5, 0.5, 2.5])
	var other := cc_segment([2, -0.5, 2.3], [2, 5, 2.3])   # sqrt(0.045) off `line`, at t 0.3
	var projector := cube.projector()

	# A curve wins (answer kind 1): its pair.
	var nearest := line.closest_object([Vector3(0, 0, 10), cube, other, projector, [9, 9, 9]])
	if not ok(nearest is CadaclysmNearestObject, Cadaclysm.last_error()):
		return
	var pair := line.closest_points(other)
	eq(nearest.which, 2)
	ok(nearest.answer is CadaclysmCurvePair and nearest.answer.equals(pair), str(nearest))
	near(nearest.distance, sqrt(0.045), 1e-9)
	near(nearest.t, 0.3, 1e-9)
	ok(nearest.distance == pair.distance and nearest.t == pair.t_a, str(nearest))
	ok(nearest.raw_point_on_curve == pair.raw_point_a and nearest.raw_point_on_item == pair.raw_point_b, str(nearest))

	# A point wins (answer kind 2): no answer of its own.
	var point := line.closest_object([cube, [2.5, 0.6, 2.5]])
	eq(point.which, 1)
	eq(point.answer, null)
	near(point.distance, 0.1, 1e-9)
	near(point.t, 1.0, 1e-9)
	ok(all_near(point.raw_point_on_item, [2.5, 0.6, 2.5], 0.0) and all_near(point.raw_point_on_curve, [2.5, 0.5, 2.5]), str(point))

	# A solid or a projector alone: the body's answer.
	var solid := line.closest_object([cube])
	eq(solid.which, 0)
	ok(solid.answer is CadaclysmCurveBodyFoot and solid.answer.equals(cube.curve_closest_points(line)), str(solid))
	var prepared := line.closest_object([projector], NAN, NAN)
	ok(prepared.answer.equals(projector.curve_closest_points(line)), str(prepared))
	ok(prepared.equals(line.closest_object([projector])), "equals compares every field")

	eq(line.closest_object([cube, other], 0.2), null)
	eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
	eq(line.closest_object([cube, other], 0.25).which, 1)
	eq(line.closest_object([]), null)
	eq(refuses(func(): return line.closest_object([cube], -1.0), "nurbs_curve_closest_object: "),
		"nurbs_curve_closest_object: the max distance must not be negative")
	refused(func(): return line.closest_object([cube, "hello"]), "nurbs_curve_closest_object: item 1: ")
	refused(func(): return line.closest_object([[NAN, 0, 0]]), "nurbs_curve_closest_object: ")
	eq(line.closest_object([cube, "hello"]), null)

# ---- closest points against a triangle mesh: a unit square's face, shared edge, outer edge and
# corner, and a line through a tetrahedron, pinned to their closed forms (literals, not read back
# through the wrapper; the doubles through the raw_ properties, the mesh's points given as arrays
# so they keep a double's precision) at the origin and shifted far out; max_distance on both
# sides, packed arrays, a solid's own mesh, the nearest object naming a mesh item, and the
# refusals (null, the reason in last_error).

const MC_SQUARE := [[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [1.0, 1.0, 0.0], [0.0, 1.0, 0.0]]
const MC_SQUARE_TRIANGLES := [[0, 1, 2], [0, 2, 3]]   # sharing the diagonal 0-2
const MC_TETRA := [[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]
const MC_TETRA_TRIANGLES := [[0, 2, 1], [0, 1, 3], [0, 3, 2], [1, 2, 3]]   # 0 the z = 0 floor

func mc_mesh(points: Array, triangles: Array, s: Array) -> CadaclysmTriangleMesh:
	var moved := []
	for p in points:
		moved.append(cc_plus(s, p))
	return CadaclysmTriangleMesh.create(moved, triangles)

func test_mesh_closest_points_face_edge_and_vertex_feet():
	for s in CC_SHIFTS:
		var tol := cc_scaled(s)
		var mesh := mc_mesh(MC_SQUARE, MC_SQUARE_TRIANGLES, s)
		if not ok(mesh is CadaclysmTriangleMesh, Cadaclysm.last_error()):
			return
		eq(mesh.vertex_count(), 4)
		eq(mesh.triangle_count(), 2)
		ok(all_near(mesh.raw_bounds(), [s[0], s[1], s[2], s[0] + 1.0, s[1] + 1.0, s[2]], 0.0), str(mesh.raw_bounds()))
		var face := mesh.closest_point(cc_plus(s, [0.75, 0.25, 2]))
		if not ok(face is CadaclysmMeshPoint, Cadaclysm.last_error()):
			return
		ok(face.triangle == 0 and face.kind == "face" and face.vertices.is_empty(), str(face))
		ok(all_near(face.raw_point, cc_plus(s, [0.75, 0.25, 0]), tol), str(face))
		near(face.distance, 2.0, 1e-9)
		ok(all_near(face.barycentric, [0.25, 0.5, 0.25]), str(face))
		var diagonal := mesh.closest_point(cc_plus(s, [0.5, 0.5, 1]))
		ok(diagonal.triangle == 0 and diagonal.kind == "edge" and diagonal.vertices == PackedInt64Array([0, 2]), str(diagonal))
		near(diagonal.distance, 1.0, 1e-9)
		ok(all_near(diagonal.barycentric, [0.5, 0.0, 0.5]), str(diagonal))
		var outer := mesh.closest_point(cc_plus(s, [0.5, -1, 0]))
		ok(outer.triangle == 0 and outer.kind == "edge" and outer.vertices == PackedInt64Array([0, 1]), str(outer))
		ok(all_near(outer.barycentric, [0.5, 0.5, 0.0]), str(outer))
		var corner := mesh.closest_point(cc_plus(s, [2, 2, 0]))
		ok(corner.triangle == 0 and corner.kind == "vertex" and corner.vertices == PackedInt64Array([2]), str(corner))
		ok(all_near(corner.raw_point, cc_plus(s, [1, 1, 0]), tol), str(corner))
		near(corner.distance, sqrt(2.0), 1e-9)
		ok(all_near(corner.barycentric, [0.0, 0.0, 1.0]), str(corner))
	# Godot's own packed arrays build the same mesh.
	var packed := CadaclysmTriangleMesh.create(
		PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0)]),
		PackedInt32Array([0, 1, 2, 0, 2, 3]))
	var listed := mc_mesh(MC_SQUARE, MC_SQUARE_TRIANGLES, [0.0, 0.0, 0.0])
	ok(packed.closest_point(Vector3(0.5, 0.5, 1)).equals(listed.closest_point([0.5, 0.5, 1])), "packed arrays build the same mesh")
	ok(v3near(packed.bounds().end, Vector3(1, 1, 0)), str(packed.bounds()))

func test_mesh_closest_points_a_point_max_distance_on_both_sides():
	for s in CC_SHIFTS:
		var mesh := mc_mesh(MC_SQUARE, MC_SQUARE_TRIANGLES, s)
		var p := cc_plus(s, [0.75, 0.25, 2])
		var unlimited := mesh.closest_point(p)
		if not ok(unlimited != null, Cadaclysm.last_error()):
			return
		ok(mesh.closest_point(p, 2.1).equals(unlimited), "within 2.1")
		eq(mesh.closest_point(p, 1.9), null)
		eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
		ok(mesh.closest_point(p, NAN).equals(unlimited) and mesh.closest_point(p, INF).equals(unlimited), "NaN and INF")
	var mesh := mc_mesh(MC_SQUARE, MC_SQUARE_TRIANGLES, [0.0, 0.0, 0.0])
	ok(mesh.closest_point([0.5, 0.5, 0], 0.0) != null, "a point on the mesh is within 0")
	eq(refuses(func(): return mesh.closest_point([0.5, 0.5, 1], -1.0), "triangle_mesh_closest_point: "),
		"triangle_mesh_closest_point: the max distance must not be negative")
	eq(mesh.closest_point([0.5, 0.5, 1], -1.0), null)

func test_mesh_closest_points_a_line_through_a_tetrahedron_crosses_its_floor_first():
	for s in CC_SHIFTS:
		var tol := cc_scaled(s, 1e-9)
		var mesh := mc_mesh(MC_TETRA, MC_TETRA_TRIANGLES, s)
		var line := cc_segment(cc_plus(s, [0.2, 0.2, -1]), cc_plus(s, [0.2, 0.2, 2]))
		var foot := mesh.curve_closest_points(line)
		if not ok(foot is CadaclysmCurveMeshFoot, Cadaclysm.last_error()):
			return
		ok(foot.crossing and foot.distance == 0.0, str(foot))
		ok(foot.triangle == 0 and foot.kind == "face" and foot.vertices.is_empty(), str(foot))
		near(foot.t, 1.0 / 3.0, 1e-9)
		ok(all_near(foot.raw_point_on_curve, cc_plus(s, [0.2, 0.2, 0]), tol), str(foot))
		ok(all_near(foot.raw_point_on_mesh, cc_plus(s, [0.2, 0.2, 0]), tol), str(foot))
		ok(all_near(foot.barycentric, [0.6, 0.2, 0.2]), str(foot))
		var beside := cc_segment(cc_plus(s, [2, 0, 0]), cc_plus(s, [3, 0, 0]))
		var near_ := mesh.curve_closest_points(beside, 1.1)
		if not ok(near_ != null, Cadaclysm.last_error()):
			return
		ok(not near_.crossing and near_.triangle == 0 and near_.kind == "vertex" and near_.vertices == PackedInt64Array([1]), str(near_))
		near(near_.distance, 1.0, tol)
		near(near_.t, 0.0, 1e-9)
		ok(all_near(near_.raw_point_on_mesh, cc_plus(s, [1, 0, 0]), tol), str(near_))
		eq(mesh.curve_closest_points(beside, 0.9), null)
		eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
		ok(mesh.curve_closest_points(beside).equals(near_), "the default is no limit")
		ok(mesh.curve_closest_points(beside, NAN).equals(near_) and mesh.curve_closest_points(beside, INF).equals(near_), "NaN and INF")
		eq(refuses(func(): return mesh.curve_closest_points(beside, -1.0), "triangle_mesh_curve_closest_points: "),
			"triangle_mesh_curve_closest_points: the max distance must not be negative")

func test_mesh_closest_points_a_bad_index_and_a_closed_mesh_are_refused():
	eq(refuses(func(): return CadaclysmTriangleMesh.create(MC_SQUARE, [[0, 1, 4]]), "triangle_mesh_new: "),
		"triangle_mesh_new: triangle 0 names vertex 4, past the vertex count")
	eq(CadaclysmTriangleMesh.create(MC_SQUARE, [[0, 1, 4]]), null)
	var mesh := mc_mesh(MC_SQUARE, MC_SQUARE_TRIANGLES, [0.0, 0.0, 0.0])
	ok(not mesh.closed, "open")
	mesh.close()
	mesh.close()
	ok(mesh.closed, "closed")
	eq(refuses(func(): return mesh.closest_point([0, 0, 1]), "triangle_mesh: closed"), "triangle_mesh: closed")
	var line := cc_segment([0, 0, 1], [1, 0, 1])
	eq(refuses(func(): return line.closest_object([mesh]), "nurbs_curve_closest_object: "),
		"nurbs_curve_closest_object: item 0: triangle_mesh: closed")

func test_mesh_closest_points_a_solids_triangle_mesh_is_its_measuring_tessellation():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var mesh := cube.triangle_mesh()
	if not ok(mesh is CadaclysmTriangleMesh, Cadaclysm.last_error()):
		return
	ok(mesh.triangle_count() >= 12 and mesh.vertex_count() >= 8, str(mesh))
	ok(all_near(mesh.raw_bounds(), [-1, -1, -1, 1, 1, 1]), str(mesh.raw_bounds()))
	eq(cube.triangle_mesh(0.0).triangle_count(), mesh.triangle_count(), "0 is an unset tolerance")
	for bad in [-1.0, INF]:
		eq(refuses(func(): return cube.triangle_mesh(bad), "solid_triangle_mesh: "),
			"solid_triangle_mesh: tolerance must be positive and finite")
	cube.close()
	var foot := mesh.closest_point([5, 0.1, 0.2])
	if not ok(foot != null, Cadaclysm.last_error()):
		return
	near(foot.distance, 4.0, 1e-9)
	ok(all_near(foot.raw_point, [1, 0.1, 0.2]), str(foot))

func test_mesh_closest_points_the_nearest_object_takes_a_triangle_mesh():
	var mesh := mc_mesh(MC_TETRA, MC_TETRA_TRIANGLES, [0.0, 0.0, 0.0])
	var line := cc_segment([0.2, 0.2, -1], [0.2, 0.2, 2])
	var nearest := line.closest_object([[9, 9, 9], mesh])
	if not ok(nearest is CadaclysmNearestObject, Cadaclysm.last_error()):
		return
	var own := mesh.curve_closest_points(line)
	eq(nearest.which, 1)
	ok(nearest.answer is CadaclysmCurveMeshFoot and nearest.answer.equals(own), str(nearest))
	ok(nearest.distance == own.distance and nearest.t == own.t, str(nearest))
	ok(nearest.raw_point_on_curve == own.raw_point_on_curve and nearest.raw_point_on_item == own.raw_point_on_mesh, str(nearest))
	var beside := cc_segment([2, 0, 0], [3, 0, 0])
	var after := beside.closest_object([mesh, [2.5, 0.5, 0]])
	eq(after.which, 1)
	eq(after.answer, null)
	near(after.distance, 0.5, 1e-9)
	# 1 from vertex 0 and from the point (0, 0, 0) alike: the earlier item answers.
	var short := cc_segment([-2, 0, 0], [-1, 0, 0])
	var tie := short.closest_object([mesh, [0, 0, 0]])
	ok(tie.which == 0 and tie.distance == 1.0, str(tie))
	ok(tie.answer is CadaclysmCurveMeshFoot and tie.answer.vertices == PackedInt64Array([0]), str(tie))
	var second := short.closest_object([[0, 0, 0], mesh])
	ok(second.which == 0 and second.answer == null, str(second))
	eq(beside.closest_object([mesh], 0.9), null)
	eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")

# -- mesh repair (2026-11-26): the unit cube missing its top checked, filled, repaired, shelled
# and smoothed, two crossing triangles, and the refusals -- the other wrappers' figures.

const MR_CUBE := [[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [1.0, 1.0, 0.0], [0.0, 1.0, 0.0],
	[0.0, 0.0, 1.0], [1.0, 0.0, 1.0], [1.0, 1.0, 1.0], [0.0, 1.0, 1.0]]
const MR_OPEN_CUBE := [[0, 2, 1], [0, 3, 2], [0, 1, 5], [0, 5, 4], [3, 7, 6], [3, 6, 2], [0, 4, 7], [0, 7, 3],
	[1, 2, 6], [1, 6, 5]]

# The signed volume the triangles enclose (the divergence theorem), read back through
# raw_positions and indices.
func mr_volume(mesh: CadaclysmTriangleMesh) -> float:
	var p := mesh.raw_positions()
	var t := mesh.indices()
	var v := 0.0
	for i in range(0, t.size(), 3):
		var a := 3 * t[i]
		var b := 3 * t[i + 1]
		var c := 3 * t[i + 2]
		v += p[a] * (p[b + 1] * p[c + 2] - p[b + 2] * p[c + 1]) \
			- p[a + 1] * (p[b] * p[c + 2] - p[b + 2] * p[c]) \
			+ p[a + 2] * (p[b] * p[c + 1] - p[b + 1] * p[c])
	return v / 6.0

func test_mesh_repair_the_open_cube_checks_one_hole_and_reads_its_arrays_back():
	var mesh := CadaclysmTriangleMesh.create(MR_CUBE, MR_OPEN_CUBE)
	if not ok(mesh is CadaclysmTriangleMesh, Cadaclysm.last_error()):
		return
	var c := mesh.check()
	eq(c.vertices, 8)
	eq(c.triangles, 10)
	eq(c.unused_vertices + c.degenerate_triangles + c.duplicate_triangles, 0, str(c))
	eq(c.boundary_edges, 4)
	eq(c.boundary_loops, 1)
	eq(c.non_manifold_edges + c.disoriented_edges, 0, str(c))
	eq(c.components, 1)
	eq(c.closed, false)
	eq(c.oriented, true)
	var flat := []
	for p in MR_CUBE:
		flat.append_array(p)
	eq(mesh.raw_positions(), PackedFloat64Array(flat))
	var ids := []
	for t in MR_OPEN_CUBE:
		ids.append_array(t)
	eq(mesh.indices(), PackedInt64Array(ids))
	eq(mesh.positions().size(), 8)

func test_mesh_repair_the_hole_filled_closes_the_cube_and_repairing_it_changes_nothing():
	var mesh := CadaclysmTriangleMesh.create(MR_CUBE, MR_OPEN_CUBE)
	var filled := mesh.holes_filled()
	if not ok(not filled.is_empty(), Cadaclysm.last_error()):
		return
	eq(filled.filled, 1)
	var c: Dictionary = filled.mesh.check()
	ok(c.closed and c.oriented and c.boundary_edges == 0, str(c))
	near(mr_volume(filled.mesh), 1.0, 1e-9)
	var repaired: Dictionary = filled.mesh.repaired()
	if not ok(not repaired.is_empty(), Cadaclysm.last_error()):
		return
	eq(repaired.report, {"welded_vertices": 0, "unused_vertices": 0, "degenerate_triangles": 0,
		"duplicate_triangles": 0, "flipped_triangles": 0})
	eq(filled.mesh.triangle_count(), 12)
	eq(repaired.mesh.triangle_count(), 12)
	eq(mesh.triangle_count(), 10, "the input is unchanged")

func test_mesh_repair_the_closed_cube_shelled_inward_and_smoothed():
	var cube: CadaclysmTriangleMesh = CadaclysmTriangleMesh.create(MR_CUBE, MR_OPEN_CUBE).holes_filled(0).mesh
	var shell := cube.shelled(0.1, "inside")
	if not ok(shell is CadaclysmTriangleMesh, Cadaclysm.last_error()):
		return
	var c := shell.check()
	ok(c.closed, str(c))
	eq(c.components, 2)
	near(mr_volume(shell), 1.0 - 0.8 * 0.8 * 0.8, 1e-9)
	eq(shell.self_intersections().size(), 0)
	var smooth := cube.smoothed(2, 0.5, "taubin", false)
	if not ok(smooth is CadaclysmTriangleMesh, Cadaclysm.last_error()):
		return
	eq(smooth.vertex_count(), cube.vertex_count())

func test_mesh_repair_two_crossing_triangles_cross_once():
	var mesh := CadaclysmTriangleMesh.create(
		[[0.0, 0.0, 0.0], [2.0, 0.0, 0.0], [0.0, 2.0, 0.0], [0.5, 0.5, -1.0], [0.5, 0.5, 1.0], [1.5, 1.5, 0.0]],
		[[0, 1, 2], [3, 4, 5]])
	var x := mesh.self_intersections()
	if not eq(x.size(), 1):
		return
	var first: Dictionary = x[0]
	ok(first.a == 0 and first.b == 1 and first.overlap == false, str(first))
	var lo := [0.5, 0.5, 0.0]
	var hi := [1.0, 1.0, 0.0]
	ok((all_near(first.raw_p, lo) and all_near(first.raw_q, hi)) or (all_near(first.raw_p, hi) and all_near(first.raw_q, lo)),
		str(first))

func test_mesh_repair_the_refusals():
	var mesh := CadaclysmTriangleMesh.create(MR_CUBE, MR_OPEN_CUBE)
	eq(refuses(func(): return mesh.shelled(0.0, "inside"), "triangle_mesh_shell: "),
		"triangle_mesh_shell: thickness is not positive and finite")
	eq(refuses(func(): return mesh.repaired(-1.0), "triangle_mesh_repair: "),
		"triangle_mesh_repair: weld_tolerance is negative or infinite")
	eq(refuses(func(): return mesh.smoothed(1, 0.5, "jacobi"), "triangle_mesh_smooth: "),
		"triangle_mesh_smooth: method 'jacobi' is not one of laplacian, taubin")
	eq(mesh.shelled(0.0, "inside"), null)
	eq(mesh.repaired(-1.0), {})
	mesh.close()
	eq(refuses(func(): return mesh.check(), "triangle_mesh: closed"), "triangle_mesh: closed")
	eq(mesh.check(), {})

# -- point, edge and face queries (2026-11-12): the Python reference's tests, their closed forms as
# literals -- a 2 x 2 x 2 cube about the origin, the same with a bore of radius 0.5 along z, its
# fillet, a cylinder, a sphere, a 6 x 2 plate with and without a hole.

func inspect_top_face(solid: CadaclysmSolid) -> int:
	var best := 0
	var z := -INF
	for f in solid.face_count:
		var h: float = solid.face_inner_point(f).point[2]
		if h > z:
			best = f
			z = h
	return best

func inspect_bored_cube() -> CadaclysmSolid:
	return CadaclysmSolid.cuboid(2, 2, 2).cut(CadaclysmSolid.cylinder(0.5, 4).translate(0, 0, -2), 0.0)

func inspect_curved_face(solid: CadaclysmSolid) -> int:
	for f in solid.face_count:
		if solid.face_minimum_radius(f).radius < INF:
			return f
	return -1

func test_inspect_a_point_on_a_face_reads_inside_boundary_or_off():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var top := inspect_top_face(cube)
	var inner := cube.face_inner_point(top)
	ok(inner != null and inner.where == "inside" and inner.distance < 1e-12, str(inner))
	eq(cube.face_point(top, [0.2, 0.1, 1.0]).where, "inside")
	eq(cube.face_point(top, [1.0, 0.1, 1.0], 1e-6).where, "boundary")
	var off := cube.face_point(top, [0.2, 0.1, 1.5])
	ok(off.where == "off" and absf(off.distance - 0.5) < 1e-12 and absf(off.point[2] - 1.0) < 1e-12, str(off))
	near(off.point[0], 0.2, 1e-12)
	eq(off.uv.size(), 2)
	# 1e-3 above the face: off at 1e-4, on at 1e-2.
	eq(cube.face_point(top, [0.2, 0.1, 1.001], 1e-4).where, "off")
	eq(cube.face_point(top, [0.2, 0.1, 1.001], 1e-2).where, "inside")
	var size := cube.face_size(top)
	ok(size.size() == 2 and absf(size[0] - 2) < 1e-9 and absf(size[1] - 2) < 1e-9, str(size))
	# The bored cube's top face: a point in the hole is on the plane but off the face.
	var bored := inspect_bored_cube()
	var btop := inspect_top_face(bored)
	eq(bored.face_point(btop, [0.0, 0.0, 1.0]).where, "off")
	eq(bored.face_point(btop, [0.5, 0.0, 1.0], 1e-6).where, "boundary")
	refuses_as(func(): return cube.face_point(99, [0, 0, 0]), "face_point: face 99 of ")
	refuses_as(func(): return cube.face_point(0, [0, 0, 0], -1), "face_point: tolerance must be positive and finite")
	refuses_as(func(): return cube.face_inner_point(6), "face_inner_point: face 6 of 6")
	refuses_as(func(): return cube.face_size(6), "face_size: face 6 of 6")

func test_inspect_a_point_on_an_edge_and_its_parameter():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var edge: CadaclysmEdge = cube.edge_rows[0]
	var mid := cube.edge_inner_point(edge)
	ok(mid != null and mid.on and mid.distance == 0.0, str(mid))
	ok(cube.edge_point(0, mid.point).on, "the middle is on the edge")
	var m := mid.point
	var far := [3 * m[0] + 1, 3 * m[1] + 1, 3 * m[2] + 1]
	var e := cube.edge_point(edge, far)
	ok(not e.on and e.distance > 0.5, str(e))
	var closest: Dictionary = cube.edge_closest_point(0, far)
	ok(e.t == closest.t and e.point == closest.raw_point and e.distance == closest.distance, str(closest))
	refuses_as(func(): return cube.edge_point(12, far), "edge_point: edge 12 of 12")
	refuses_as(func(): return cube.edge_inner_point(12), "edge_inner_point: edge 12 of 12")

func test_inspect_edge_convexity_on_a_box_and_a_pocket():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var kinds := cube.edges_convexity()
	eq(kinds.size(), 12)
	for k in kinds:
		eq(k, "convex")
	eq(cube.edges().convex().all(), PackedInt64Array(range(12)))
	eq(cube.edges().concave().all().size(), 0)
	var c := cube.edge_convexity(cube.edge_rows[3], 0.0)
	ok(c != null and c.kind == "convex" and c.samples == 16, str(c))
	near(c.angle_min, PI / 2, 1e-12)
	near(c.angle_max, PI / 2, 1e-12)
	eq(c.at_min.size(), 3)
	# A pocket's floor edges and its inside corners are concave: four and four.
	var block := CadaclysmSolid.cuboid(40, 30, 10).translate(0, 0, 5)
	var pocketed := block.cut(CadaclysmSolid.cuboid(20, 10, 8).translate(0, 0, 6))
	eq(pocketed.edges().concave().all().size(), 8)
	refuses_as(func(): return cube.edges_convexity(-0.1), "edges_convexity: the angular tolerance -0.1 is not in [0, pi/2)")
	refuses_as(func(): return cube.edge_convexity(12), "edge_convexity: edge 12 of 12")

func test_inspect_tangent_chains_split_a_box_and_join_a_filleted_one():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var groups := cube.tangent_face_groups()
	eq(groups.size(), 6)
	for f in 6:
		eq(groups[f], PackedInt64Array([f]))
	eq(cube.tangent_faces(2), PackedInt64Array([2]))
	eq(cube.tangent_edges(cube.edge_rows[4]), PackedInt64Array([4]))
	var rounded := cube.fillet(range(12), 0.3)
	var all := rounded.tangent_face_groups()
	ok(all.size() == 1 and all[0] == PackedInt64Array(range(rounded.face_count)), str(all))
	var reached := rounded.tangent_faces(0)
	reached.sort()
	eq(reached, PackedInt64Array(range(rounded.face_count)))
	refuses_as(func(): return cube.tangent_faces(6), "tangent_faces: face 6 of 6")
	refuses_as(func(): return cube.tangent_face_groups(2), "tangent_face_groups: the angular tolerance 2 is not in [0, pi/2)")

func test_inspect_angles_between_faces_edges_and_points():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var angles := []
	for f in 6:
		angles.append(cube.angle_to("face", 0, cube, "face", f).angle)
	angles.sort()
	var want := [0.0, PI / 2, PI / 2, PI / 2, PI / 2, PI]
	for i in 6:
		near(angles[i], want[i], 1e-12)
	var a := cube.angle_to("edge", cube.edge_rows[0], cube, "face", 0)
	ok(a != null and a.kind == "line_plane", str(a))
	# A cylinder's axis to its cap: square.
	var rod := CadaclysmSolid.cylinder(1, 3)
	var side := inspect_curved_face(rod)
	var cap := 1 if side == 0 else 0
	var square := rod.angle_to("face", side, rod, "face", cap)
	ok(square.kind == "line_plane" and absf(square.angle - PI / 2) < 1e-12, str(square))
	near(CadaclysmBlacksmith.angle([1, 0, 0], [0, 0, 0], [0, 3, 0]), PI / 2, 1e-15)
	near(CadaclysmBlacksmith.angle([1, 0, 0], [0, 0, 0], [-2, 0, 0]), PI, 1e-15)
	refuses_as(func(): return CadaclysmBlacksmith.angle([0, 0, 0], [0, 0, 0], [1, 0, 0]), "angle_points: ")
	refuses_as(func(): return cube.angle_to("vertex", 0, cube, "face", 0), "angle_between: a kind is 'face' or 'edge'")
	var ball := CadaclysmSolid.sphere(1)
	refuses_as(func(): return ball.angle_to("face", 0, cube, "face", 0), "angle_between: face 0 is neither planar nor has an axis")

func test_inspect_minimum_radius_of_a_bore_and_a_plane():
	var bored := inspect_bored_cube()
	var r := bored.face_minimum_radius(inspect_curved_face(bored))
	ok(r != null and absf(r.radius - 0.5) < 1e-9 and absf(r.curvature + 2) < 1e-9, str(r))
	ok(r.at.size() == 3 and r.uv.size() == 2 and r.direction.size() == 3, str(r))
	var flat := CadaclysmSolid.cuboid(2, 2, 2).face_minimum_radius(0)
	ok(flat.radius == INF and flat.curvature == 0.0, str(flat))
	refuses_as(func(): return CadaclysmSolid.cuboid(2, 2, 2).face_minimum_radius(6), "face_minimum_radius: face 6 of 6")

func test_inspect_area_properties_of_a_plate_with_a_hole():
	var rect := CadaclysmProfile.rect(6, 2).area_properties()
	ok(rect != null and rect.accuracy_met, str(rect))
	near(rect.area, 12, 1e-12)
	near(rect.perimeter, 16, 1e-12)
	var m := rect.second_moments
	ok(absf(m[0] - 4) < 1e-12 and absf(m[1] - 36) < 1e-12 and absf(m[2]) < 1e-12, str(m))
	var p := rect.principal_moments
	ok(absf(p[0] - 4) < 1e-12 and absf(p[1] - 36) < 1e-12, str(p))
	# The first principal axis is x (Ixx the smaller), the second it turned +90 degrees.
	var axes := rect.principal_axes
	ok(axes.size() == 2 and absf(absf(axes[0][0]) - 1) < 1e-12 and absf(axes[1][0] + axes[0][1]) < 1e-12 and absf(axes[1][1] - axes[0][0]) < 1e-12, str(axes))
	var holed := CadaclysmProfile.rect(6, 2).with_hole(CadaclysmProfile.circle(0.5)).area_properties()
	near(holed.area, 12 - PI / 4, 1e-9)
	near(holed.perimeter, 16 + PI, 1e-9)
	near(holed.second_moments[0], 4 - PI * pow(0.5, 4) / 4, 1e-9)
	near(holed.centroid[0], 0, 1e-12)
	near(holed.centroid[1], 0, 1e-12)
	refuses_as(func(): return CadaclysmProfile.rect(6, 2).area_properties(2), "profile_area_properties: accuracy 2 is not in (0, 1)")

# ---- closest points against an untrimmed NURBS surface: a flat 2 x 2 sheet's interior,
# beyond-an-edge and beyond-a-corner feet, a line through it and a line beside its edge, pinned
# to their closed forms (literals, not read back through the wrapper; the doubles through the raw_
# properties, the net given as arrays so it keeps a double's precision) at the origin and shifted
# far out; max_distance on both sides, a weighted net's read-backs, a solid's face surfaces, a
# surface's sheet, the nearest object naming a surface item, and the refusals (null, the reason in
# last_error).

const SC_SHEET := [[0.0, 0.0, 0.0], [0.0, 1.0, 0.0], [1.0, 0.0, 0.0], [1.0, 1.0, 0.0]]   # S(u, v) = (u, v, 0)

func sc_sheet(s: Array) -> CadaclysmNurbsSurface:
	var moved := []
	for p in SC_SHEET:
		moved.append(cc_plus(s, p))
	return CadaclysmNurbsSurface.create(moved, Vector2i(2, 2), 1, 1)

func test_surface_closest_points_a_nurbs_surface_holds_its_net_and_reads_back():
	for s in CC_SHIFTS:
		var sheet := sc_sheet(s)
		if not ok(sheet is CadaclysmNurbsSurface, Cadaclysm.last_error()):
			return
		ok(sheet.degree_u() == 1 and sheet.degree_v() == 1 and sheet.counts() == Vector2i(2, 2), str(sheet))
		eq(sheet.domain(), PackedFloat64Array([0, 1, 0, 1]))
		ok(all_near(sheet.raw_point_at(0.25, 0.75), cc_plus(s, [0.25, 0.75, 0]), cc_scaled(s)), str(sheet.raw_point_at(0.25, 0.75)))
		ok(v3near(sheet.normal_at(0.25, 0.75), Vector3(0, 0, 1)), str(sheet.normal_at(0.25, 0.75)))
	ok(v3near(sc_sheet([0.0, 0.0, 0.0]).point_at(0.25, 0.75), Vector3(0.25, 0.75, 0)), "point_at is the Vector3")
	# weights and knots reach the surface: a 3 x 2 net over u in [2, 6], v in [-1, 1]
	var net := [[0, 0, 0], [0, 1, 0], [1, 0, 1], [1, 1, 1], [2, 0, 0], [2, 1, 0]]
	var w := CadaclysmNurbsSurface.create(net, Vector2i(3, 2), 2, 1, PackedFloat64Array([1, 1, 2, 2, 1, 1]),
		PackedFloat64Array([2, 2, 2, 6, 6, 6]), PackedFloat64Array([-1, -1, 1, 1]))
	if not ok(w is CadaclysmNurbsSurface, Cadaclysm.last_error()):
		return
	ok(w.counts() == Vector2i(3, 2) and w.degree_u() == 2, str(w))
	eq(w.domain(), PackedFloat64Array([2, 6, -1, 1]))
	ok(all_near(w.raw_point_at(4, -1), [1, 0, 2.0 / 3.0], 1e-12), str(w.raw_point_at(4, -1)))
	refused(func(): return w.raw_point_at(1, 0), "nurbs_surface_point_at: ")
	eq(w.raw_point_at(1, 0), PackedFloat64Array())
	# point_at and normal_at answer a Vector3: off the domain a NaN one, the reason in last_error
	ok(is_nan(w.point_at(1, 0).x), str(w.point_at(1, 0)))
	refused(func(): return w.point_at(1, 0), "nurbs_surface_point_at: ")
	ok(is_nan(w.normal_at(1, 0).x), str(w.normal_at(1, 0)))
	refused(func(): return w.normal_at(1, 0), "nurbs_surface_normal_at: ")
	ok(is_nan(w.point_at(NAN, 0).x), "a NaN parameter")
	refused(func(): return w.point_at(NAN, 0), "nurbs_surface_point_at: ")
	# a packed grid builds the same sheet
	var packed := CadaclysmNurbsSurface.create(PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(1, 1, 0)]), Vector2i(2, 2), 1, 1)
	ok(packed.closest_point([0.3, 0.4, 1]).equals(sc_sheet([0.0, 0.0, 0.0]).closest_point([0.3, 0.4, 1])), "a packed grid builds the same sheet")
	# the refusals, exactly: a bad grid count (the wrapper's), a degree out of range (the library's)
	eq(refuses(func(): return CadaclysmNurbsSurface.create(SC_SHEET, Vector2i(2, 3), 1, 1), "nurbs_surface_new: "),
		"nurbs_surface_new: 2 x 3 points take 18 numbers, got 12")
	eq(CadaclysmNurbsSurface.create(SC_SHEET, Vector2i(2, 3), 1, 1), null)
	eq(refuses(func(): return CadaclysmNurbsSurface.create(SC_SHEET, Vector2i(2, 2), 0, 1), "nurbs_surface_new: "),
		"nurbs_surface_new: u degree 0 is not 1 to 7")
	eq(str(sc_sheet([0.0, 0.0, 0.0])), "NurbsSurface(degrees 1 x 1, 2 x 2 points)")

func test_surface_closest_points_a_surface_point_names_its_boundary_and_normal():
	for s in CC_SHIFTS:
		var tol := cc_scaled(s, 1e-9)
		var sheet := sc_sheet(s)
		var inside := sheet.closest_point(cc_plus(s, [0.3, 0.4, 1]))
		if not ok(inside is CadaclysmSurfacePoint, Cadaclysm.last_error()):
			return
		ok(not inside.boundary, str(inside))
		ok(all_near(inside.raw_point, cc_plus(s, [0.3, 0.4, 0]), tol), str(inside))
		near(inside.distance, 1.0, tol)
		near(inside.u, 0.3, 1e-9)
		near(inside.v, 0.4, 1e-9)
		ok(v3near(inside.normal, Vector3(0, 0, 1)), str(inside))
		var edge := sheet.closest_point(cc_plus(s, [2, 0.5, -1]))
		ok(edge.boundary and edge.u == 1.0, str(edge))
		near(edge.v, 0.5, 1e-9)
		near(edge.distance, sqrt(2.0), tol)
		ok(all_near(edge.raw_point, cc_plus(s, [1, 0.5, 0]), tol), str(edge))
		var corner := sheet.closest_point(cc_plus(s, [2, 2, 0]))
		ok(corner.boundary and corner.u == 1.0 and corner.v == 1.0, str(corner))
		near(corner.distance, sqrt(2.0), tol)
		ok(all_near(corner.raw_point, cc_plus(s, [1, 1, 0]), tol), str(corner))
		# the limit on both sides; the default, NaN and INF are none
		var p := cc_plus(s, [0.3, 0.4, 1])
		ok(sheet.closest_point(p, 1.1).equals(inside), "within 1.1")
		eq(sheet.closest_point(p, 0.9), null)
		eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
		ok(sheet.closest_point(p, NAN).equals(inside) and sheet.closest_point(p, INF).equals(inside), "NaN and INF")
	var sheet := sc_sheet([0.0, 0.0, 0.0])
	ok(sheet.closest_point([0.5, 0.5, 0], 0.0) != null, "a point on the surface is within 0")
	eq(refuses(func(): return sheet.closest_point([0.5, 0.5, 1], -1.0), "nurbs_surface_closest_point: "),
		"nurbs_surface_closest_point: the max distance must not be negative")
	eq(sheet.closest_point([0.5, 0.5, 1], -1.0), null)
	# a point not finite is refused by the library, by name
	for bad in [[NAN, 0, 0], [0, INF, 0], [0, 0, -INF]]:
		eq(refuses(func(): return sheet.closest_point(bad), "nurbs_surface_closest_point: "),
			"nurbs_surface_closest_point: not finite", str(bad))
		eq(sheet.closest_point(bad), null)

func test_surface_closest_points_a_line_through_crosses_and_a_line_beside_answers_the_edge():
	for s in CC_SHIFTS:
		var tol := cc_scaled(s, 1e-9)
		var sheet := sc_sheet(s)
		var through := cc_segment(cc_plus(s, [0.25, 0.5, -1]), cc_plus(s, [0.25, 0.5, 1]))
		var foot := sheet.curve_closest_points(through)
		if not ok(foot is CadaclysmCurveSurfaceFoot, Cadaclysm.last_error()):
			return
		ok(foot.crossing and foot.distance == 0.0 and not foot.boundary, str(foot))
		near(foot.t, 0.5, 1e-9)
		near(foot.u, 0.25, 1e-9)
		near(foot.v, 0.5, 1e-9)
		ok(all_near(foot.raw_point_on_curve, cc_plus(s, [0.25, 0.5, 0]), tol), str(foot))
		ok(all_near(foot.raw_point_on_surface, cc_plus(s, [0.25, 0.5, 0]), tol), str(foot))
		ok(v3near(foot.normal, Vector3(0, 0, 1)), str(foot))
		# a line beside the u = 1 edge: the edge answers, boundary true, 1 away at t 0.5
		var beside := cc_segment(cc_plus(s, [2, 0.5, -1]), cc_plus(s, [2, 0.5, 1]))
		var side := sheet.curve_closest_points(beside, 1.1)
		if not ok(side != null, Cadaclysm.last_error()):
			return
		ok(not side.crossing and side.boundary and side.u == 1.0, str(side))
		near(side.distance, 1.0, tol)
		near(side.t, 0.5, 1e-9)
		near(side.v, 0.5, 1e-9)
		ok(all_near(side.raw_point_on_surface, cc_plus(s, [1, 0.5, 0]), tol), str(side))
		ok(all_near(side.raw_point_on_curve, cc_plus(s, [2, 0.5, 0]), tol), str(side))
		eq(sheet.curve_closest_points(beside, 0.9), null)
		eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
		ok(sheet.curve_closest_points(beside).equals(side), "the default is no limit")
		ok(sheet.curve_closest_points(beside, NAN).equals(side) and sheet.curve_closest_points(beside, INF).equals(side), "NaN and INF")
		eq(refuses(func(): return sheet.curve_closest_points(beside, -1.0), "nurbs_surface_curve_closest_points: "),
			"nurbs_surface_curve_closest_points: the max distance must not be negative")

func test_surface_closest_points_a_solids_face_surface_and_a_surfaces_sheet():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var faces := []
	for f in 6:
		faces.append(cube.face_surface(f))
	refused(func(): return cube.face_surface(99), "solid_face_surface: ")
	eq(cube.face_surface(99), null)
	cube.close()
	for f in 6:
		if not ok(faces[f] is CadaclysmNurbsSurface, "face %d" % f):
			return
		near(faces[f].closest_point([0, 0, 0]).distance, 1.0, 1e-12, "face %d after the solid is closed" % f)
	var wide := CadaclysmNurbsSurface.create([[0, 0, 0], [0, 2, 0], [3, 0, 0], [3, 2, 0]], Vector2i(2, 2), 1, 1,
		PackedFloat64Array(), PackedFloat64Array([5, 5, 9, 9]), PackedFloat64Array([-1, -1, 1, 1]))
	eq(wide.domain(), PackedFloat64Array([5, 9, -1, 1]))
	var sheet := wide.to_sheet()
	if not ok(sheet is CadaclysmSolid, Cadaclysm.last_error()):
		return
	eq(sheet.face_count, 1)
	eq(sheet.face_surface(0).domain(), PackedFloat64Array([0, 1, 0, 1]), "the sheet is over [0, 1]^2")

func test_surface_closest_points_a_closed_surface_is_refused():
	var sheet := sc_sheet([0.0, 0.0, 0.0])
	ok(not sheet.closed, "open")
	sheet.close()
	sheet.close()
	ok(sheet.closed, "closed")
	eq(refuses(func(): return sheet.closest_point([0, 0, 1]), "nurbs_surface: closed"), "nurbs_surface: closed")
	var line := cc_segment([0, 0, 1], [1, 0, 1])
	eq(refuses(func(): return line.closest_object([sheet]), "nurbs_curve_closest_object: "),
		"nurbs_curve_closest_object: item 0: nurbs_surface: closed")

func test_surface_closest_points_the_nearest_object_takes_a_nurbs_surface():
	var sheet := sc_sheet([0.0, 0.0, 0.0])
	var beside := cc_segment([2, 0.5, -1], [2, 0.5, 1])
	var nearest := beside.closest_object([[9, 9, 9], sheet])
	if not ok(nearest is CadaclysmNearestObject, Cadaclysm.last_error()):
		return
	var own := sheet.curve_closest_points(beside)
	eq(nearest.which, 1)
	ok(nearest.answer is CadaclysmCurveSurfaceFoot and nearest.answer.equals(own), str(nearest))
	ok(nearest.distance == own.distance and nearest.t == own.t, str(nearest))
	ok(nearest.raw_point_on_curve == own.raw_point_on_curve and nearest.raw_point_on_item == own.raw_point_on_surface, str(nearest))
	var after := beside.closest_object([sheet, [2.5, 0.5, 0]])
	eq(after.which, 1)
	eq(after.answer, null)
	near(after.distance, 0.5, 1e-9)
	eq(beside.closest_object([sheet], 0.9), null)
	eq(Cadaclysm.last_error(), "", "beyond the limit is not a refusal")
	# an item of no known kind is refused by index, the message naming the surface among the kinds
	var unknown := refuses(func(): return beside.closest_object([sheet, "x"]), "nurbs_curve_closest_object: item 1: ")
	ok(unknown.contains("a CadaclysmNurbsSurface"), unknown)
	eq(beside.closest_object([sheet, "x"]), null)

func _hlr_sum(lines: Array) -> float:
	var total := 0.0
	for l in lines:
		total += l.length3d
	return total

func test_a_cube_on_its_diagonal_shows_nine_lines_and_hides_three():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var view = CadaclysmBlacksmith.hlr([cube], {"direction": Vector3(-1, -1, -1)})
	ok(view is CadaclysmHlr, Cadaclysm.last_error())
	eq([view.visible().size(), view.hidden().size()], [9, 3])
	for l in view.lines():
		eq([l.kind, l.source_kind, l.solid, l.source2], ["sharp", "edge", 0, -1], str(l))
		var b2: PackedFloat64Array = l.beziers2d
		eq(b2.size() % 16, 0)
		ok(b2.size() >= 16 and b2.size() == l.beziers3d.size(), str(l))
		for k in range(2, b2.size(), 4):
			eq(b2[k], 0.0, "a view-plane Bézier lies at z 0")
	ok(absf(_hlr_sum(view.visible()) - 90.0) < 1e-6, str(_hlr_sum(view.visible())))
	ok(absf(_hlr_sum(view.hidden()) - 30.0) < 1e-6, str(_hlr_sum(view.hidden())))
	for l in view.hidden():
		var p: PackedFloat64Array = l.beziers3d
		var n := p.size()
		var first := Vector3(p[0], p[1], p[2])
		var last := Vector3(p[n - 4], p[n - 3], p[n - 2])
		ok(first.is_equal_approx(Vector3(-5, -5, -5)) or last.is_equal_approx(Vector3(-5, -5, -5)), str(l))
	eq(view.report()["unsettled"], 0)
	ok(absf(view.tolerance - CadaclysmBlacksmith.effective_tolerance([cube])) < 1e-15, str(view.tolerance))
	var persp = CadaclysmBlacksmith.hlr([cube], {"eye": [30, 25, 20], "target": Vector3.ZERO})
	eq([persp.visible().size(), persp.hidden().size()], [9, 3])
	var corners := [[-5, -5, -5], [5, -5, -5], [5, 5, -5], [-5, 5, -5], [-5, -5, 5], [5, -5, 5], [5, 5, 5], [-5, 5, 5]]
	var triangles := [[0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7], [0, 1, 5], [0, 5, 4], [3, 7, 6], [3, 6, 2], [0, 4, 7], [0, 7, 3], [1, 2, 6], [1, 6, 5]]
	var meshed = CadaclysmBlacksmith.hlr_mesh([CadaclysmTriangleMesh.create(corners, triangles)], {"direction": [-1, -1, -1]})
	eq([meshed.visible().size(), meshed.hidden().size()], [9, 3])
	ok(meshed.lines().all(func(l): return l.source_kind == "mesh_edge" and l.source2 >= 0), str(meshed.lines()))
	refuses(func(): return CadaclysmBlacksmith.hlr([cube], {"direction": [0, 0, -1]}), "hlr: up is along the view -- give one across it")
	refuses(func(): return CadaclysmBlacksmith.hlr([], {}), "hlr: no solids")
	refuses(func(): return CadaclysmBlacksmith.hlr([cube], {"direction": [1, 0, 0], "eye": [5, 5, 5]}), "hlr: give direction (parallel) or eye (perspective), not both")
	view.close()
	ok(view.closed and view.lines().is_empty())

func test_a_plate_outlines_as_one_profile_with_its_hole():
	var plate := CadaclysmSolid.cuboid(40, 30, 5).cut(CadaclysmSolid.cylinder(5, 20).translate(0, 0, -10), NAN)
	var outline := CadaclysmBlacksmith.projected_outline([plate], {"direction": [0, 0, -1], "up": [0, 1, 0]})
	eq(outline.size(), 1, Cadaclysm.last_error())
	var b: PackedFloat64Array = outline[0].beziers()
	var max_x := 0.0
	for k in range(0, b.size(), 4):
		max_x = maxf(max_x, absf(b[k]))
	ok(absf(max_x - 20.0) < 1e-6, str(max_x))

# The full circle as nine rational quadratic points.
func rational_circle(centre: Array, x: Array, y: Array, r: float) -> CadaclysmNurbsCurve:
	var h := sqrt(0.5)
	var rows := [[1, 0, 1], [1, 1, h], [0, 1, 1], [-1, 1, h], [-1, 0, 1], [-1, -1, h], [0, -1, 1], [1, -1, h], [1, 0, 1]]
	var pts := []
	var weights := PackedFloat64Array()
	for row in rows:
		pts.append([centre[0] + r * (row[0] * x[0] + row[1] * y[0]), centre[1] + r * (row[0] * x[1] + row[1] * y[1]),
			centre[2] + r * (row[0] * x[2] + row[1] * y[2])])
		weights.append(row[2])
	return CadaclysmNurbsCurve.create(pts, 2, weights, PackedFloat64Array([0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1]))

func test_rail_revolve_scales_a_tube_round_an_elliptic_rail():
	var tube := rational_circle([3, 0, 0], [1, 0, 0], [0, 0, 1], 1)
	var rail := rational_circle([0, 0, 0], [1, 0, 0], [0, 1, 0], 6)
	var surface := CadaclysmNurbsSurface.rail_revolve(tube, rail, [0, 0, 0], [0, 0, 1])
	if not ok(surface != null, Cadaclysm.last_error()):
		return
	eq(surface.fit_error, null)
	var sheet := CadaclysmSolid.rail_revolve(tube, rail, [0, 0, 0], [0, 0, 1])
	var body := CadaclysmSolid.rail_revolve(tube, rail, [0, 0, 0], [0, 0, 1], false, true)
	if not ok(sheet != null and body != null, Cadaclysm.last_error()):
		return
	# The torus 3 / 1 scaled 1.5 across the axis: 1.5^2 of 2 pi^2 R r^2.
	var want := 2 * PI * PI * 3 * 2.25
	near(body.mass()["volume"], want, 1e-6 * want, "the body's volume")
	eq(sheet.face_count, 1)
	var open := CadaclysmNurbsCurve.create([[4, 0, -1], [4, 0, 1]], 1)
	refused(func(): return CadaclysmSolid.rail_revolve(open, rail, [0, 0, 0], [0, 0, 1], false, true), "rail_revolve: a solid wants a closed profile")
	refused(func(): return CadaclysmNurbsSurface.rail_revolve(tube, rail, [0, 0, 0], [0, 0, 0]), "nurbs_surface_rail_revolve: ")

func test_a_box_spins_to_a_rectangle_exactly():
	var box := CadaclysmSolid.cuboid(1, 1, 1).translate(1.5, 0, 0.5)
	var spun = CadaclysmBlacksmith.spun_profile([box], [0, 0, 0], [0, 0, 1], [1, 0, 0])
	if not ok(spun != null, Cadaclysm.last_error()):
		return
	eq(spun["profiles"].size(), 1)
	eq(spun["fitted"], 0)
	eq(spun["deviation"], 0.0)
	near(spun["profiles"][0].area_properties().area, sqrt(4.25) - 1, 1e-10, "the rectangle's area")
	refused(func(): return CadaclysmBlacksmith.spun_profile([box], [0, 0, 0], [0, 0, 1], [0, 0, 3]), "spun_profile: the direction runs along the axis")
	refused(func(): return CadaclysmBlacksmith.spun_profile([], [0, 0, 0], [0, 0, 1], [1, 0, 0]), "spun_profile: no solids")

func test_svg_draws_hidden_lines_removed_or_dashed():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var el := atan(1.0 / sqrt(2.0))
	var removed := cube.svg_text_with({"az": PI / 4, "el": el, "hidden": "removed"})
	ok(removed.contains("<g id=\"solid-0\"") and not removed.contains("solid-0-hidden"), Cadaclysm.last_error())
	var dashed := cube.svg_text_with({"az": PI / 4, "el": el, "hidden": "dashed"})
	var group := dashed.substr(dashed.find("<g id=\"solid-0-hidden\""))
	group = group.substr(0, group.find("</g>"))
	ok(group.contains("stroke-dasharray"), group)
	eq(group.count("M"), 3)
	eq(cube.svg_text_with({"hidden": "faint"}), "")

func test_a_page_writes_r2000_dxf_that_reads_back_as_its_profiles():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var rect := CadaclysmProfile.rect(40, 20)
	var page = CadaclysmPage.create("mm")
	ok(page.add_view(CadaclysmBlacksmith.hlr([cube], {"direction": [-1, -1, -1]}), Vector2(50, 50), 2.0), Cadaclysm.last_error())
	eq(page.entity_count, 12)
	ok(page.add_profile(rect, [150, 50], "parts"))
	ok(page.add_hatch(rect, [150, 50], "ANSI31"))
	ok(page.add_text("PLATE", [150, 30], 3.5, 0.0, "center"))
	eq(page.entity_count, 15)
	var dxf: String = page.dxf()
	ok(dxf.begins_with("  0\nSECTION\n  2\nHEADER\n  9\n$ACADVER\n  1\nAC1015\n"), dxf.substr(0, 60))
	eq(dxf, page.dxf())
	for layer in ["visible", "hidden", "parts", "hatch", "text"]:
		ok(dxf.contains("\n  8\n" + layer + "\n"), layer)
	ok(page.svg().contains("PLATE"))
	var alone = CadaclysmPage.create()
	ok(alone.add_profile(rect, Vector2(150, 50)))
	var back := CadaclysmBlacksmith.dxf_profiles(alone.dxf())
	eq(back.size(), 1, Cadaclysm.last_error())
	var b: PackedFloat64Array = back[0].beziers()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for k in range(0, b.size(), 4):
		lo = Vector2(minf(lo.x, b[k]), minf(lo.y, b[k + 1]))
		hi = Vector2(maxf(hi.x, b[k]), maxf(hi.y, b[k + 1]))
	ok(lo.is_equal_approx(Vector2(130, 40)) and hi.is_equal_approx(Vector2(170, 60)), str([lo, hi]))
	eq(CadaclysmBlacksmith.dxf_profiles("not a DXF file").size(), 0)
	ok(Cadaclysm.last_error().begins_with("dxf_profiles: line "), Cadaclysm.last_error())
	ok(not page.add_hatch(rect, [0, 0], "BRICK"))
	ok(Cadaclysm.last_error().begins_with("page_add_hatch: pattern"), Cadaclysm.last_error())
	eq(CadaclysmPage.create("furlongs"), null)
	page.close()
	ok(page.closed and not page.add_profile(rect, [0, 0]))

func test_a_drawing_file_reads_a_dxf_layers_skipped_layouts_svg_dxf_and_profiles():
	var tokens := ["0", "SECTION", "2", "ENTITIES", "0", "LWPOLYLINE", "8", "WALLS", "90", "4", "70", "1",
		"10", "0", "20", "0", "10", "2", "20", "0", "10", "2", "20", "2", "10", "0", "20", "2",
		"0", "POINT", "8", "Defpoints", "10", "1", "20", "1", "0", "ENDSEC", "0", "EOF"]
	var file = CadaclysmDrawingFile.from_bytes("\n".join(tokens).to_utf8_buffer())
	if not ok(file != null, Cadaclysm.last_error()):
		return
	eq(file.entity_count, 1)
	eq(file.layers, PackedStringArray(["0", "WALLS"]))
	eq(file.skipped, {"on a layer that does not plot": 1})
	eq(file.layouts, PackedStringArray(["Model"]))
	eq(file.images.size(), 0)
	eq(file.profiles().size(), 1, Cadaclysm.last_error())
	eq(file.svg(), file.svg("Model"))
	ok(file.svg().contains("<svg"))
	ok(file.dxf().contains("LWPOLYLINE"))
	eq(file.svg("Sheet9"), "")
	ok(Cadaclysm.last_error().begins_with("drawing_file_svg: no layout \"Sheet9\""), Cadaclysm.last_error())
	eq(CadaclysmDrawingFile.from_bytes("not a drawing".to_utf8_buffer()), null)
	ok(Cadaclysm.last_error().begins_with("drawing_file_read: DXF"), Cadaclysm.last_error())
	file.close()
	file.close()
	ok(file.closed and file.svg() == "")
	eq(Cadaclysm.last_error(), "drawing_file: closed")

# The Python reference's sheet-metal and unroll tests: a 60 x 40 tray, T 1, R 1, K 0.44, its four
# sides flanged up 15; its flat pattern's numbers, DXF, page entities and refold; a cylinder
# unrolled; a cuboid refused.
func sheet_face_facing_up(solid: CadaclysmSolid) -> int:
	for f in solid.face_count:
		var fr = solid.face_frame(f)
		if fr == null:
			continue
		var r: PackedFloat64Array = fr.raw
		if absf(r[9]) < 1e-9 and absf(r[10]) < 1e-9 and absf(r[11] - 1) < 1e-9 and absf(r[2]) < 1e-9:
			return f
	return -1

func sheet_edges_of(solid: CadaclysmSolid, face: int) -> Array:
	var out := []
	for e in solid.edge_rows:
		if face in e.faces:
			out.append(e)
	return out

func sheet_tray(rule: CadaclysmSheetRule) -> CadaclysmSolid:
	var plate := CadaclysmSolid.sheet_base(CadaclysmProfile.rect(60, 40), rule)
	ok(plate != null, Cadaclysm.last_error())
	var top := sheet_face_facing_up(plate)
	ok(top >= 0, "the plate's top")
	var edges := sheet_edges_of(plate, top)
	eq(edges.size(), 4)
	var tray := plate.sheet_flange(edges, PI / 2, 15, rule)
	ok(tray != null, Cadaclysm.last_error())
	return tray

func test_sheet_metal_rule_defaults_and_refusals():
	var rule := CadaclysmSheetRule.create(1.0)
	eq(rule.thickness, 1.0)
	eq(rule.bend_radius, null)
	eq(rule.k_factor, 0.44)
	eq(rule.relief, "rectangular")
	eq(rule.corner, "round")
	eq(CadaclysmSheetRule.create(2.0, 3.0).bend_radius, 3.0)
	refuses(func(): return CadaclysmSheetRule.create(1.0, NAN, 0.44, "oval"), "sheet_rule: relief")
	refuses(func(): return CadaclysmSheetRule.create(1.0, NAN, 0.44, "round", 0, 0, "oval"), "sheet_rule: corner")

func test_sheet_metal_tray_reads_its_bends_and_flat_pattern():
	var rule := CadaclysmSheetRule.create(1.0)
	var tray := sheet_tray(rule)
	ok(tray.is_sheet_metal(), "the tray is sheet metal")
	ok(not CadaclysmSolid.cuboid(10, 10, 10).is_sheet_metal(), "a cuboid is not")
	var info := tray.sheet_info()
	ok(info != null, Cadaclysm.last_error())
	near(info.thickness, 1.0, 1e-9)
	eq(info.bends.size(), 4)
	for b in info.bends:
		near(b.radius, 1.0, 1e-9, str(b))
		near(absf(b.angle), PI / 2, 1e-9, str(b))
		eq(b.axis.size(), 6)
		eq(b.line.size(), 6)
	eq(tray.sheet_bend_faces().size(), 8)
	var flat := tray.flat_pattern(sheet_face_facing_up(tray), rule)
	ok(flat != null, Cadaclysm.last_error())
	eq(flat.bends.size(), 4)
	for b in flat.bends:
		ok(b.up, str(b))
		near(b.allowance, PI / 2 * 1.44, 1e-9, str(b))
		eq(b.centre.size(), 4)
	var want := 2400 - PI + 2 * (58 + 38) * (15 - 2 + PI / 2 * 1.44)
	near(flat.body.mass(0.0)["volume"], want, 1e-6 * want)
	var dxf := flat.dxf("mm", true, true, true)
	for word in ["OUTLINE", "BEND_UP", "BEND_EXTENT", "BEND_TABLE", "B4 UP 90"]:
		ok(dxf.contains(word), "the DXF has " + word)
	ok(not flat.dxf("mm", true, false, true).contains("BEND_TABLE"), "no table, no BEND_TABLE")
	refuses_as(func(): return flat.dxf("furlong"), "flat_pattern_dxf: units")
	var page := CadaclysmPage.create("mm")
	ok(page.add_flat_pattern(flat, [0, 0], false, false, false), Cadaclysm.last_error())
	var n: int = page.entity_count
	ok(n > 0, "the flat pattern draws")
	ok(page.add_flat_pattern(flat, [200, 0], true, false, false), Cadaclysm.last_error())
	eq(page.entity_count, 2 * n + 8, "the second adds the four zones' eight edges")
	# The drawing view: a note a bend, a ruled table (6 + 8 rules, 35 cells), two dimensions of six.
	for v in [[true, false, false, 4], [false, true, false, 6 + 8 + 35], [false, false, true, 12]]:
		var before: int = page.entity_count
		ok(page.add_flat_pattern(flat, [400, 0], false, v[1], false, v[0], v[2], false), Cadaclysm.last_error())
		eq(page.entity_count - before, n + v[3], "the drawing view's entities")
	var drawn := flat.dxf("mm", true, true, true, true, true, true)
	for word in ["BEND_NOTE", "DIMENSION", "FOLDED", "K-FACTOR", "DEDUCTION"]:
		ok(drawn.contains(word), "the drawing has " + word)
	eq(flat.fold_bends.size(), 4)
	var refolded := CadaclysmSolid.fold_flat(flat.profile, flat.fold_bends, rule, flat.frame.raw)
	ok(refolded != null, Cadaclysm.last_error())
	var tray_volume: float = tray.mass(0.0)["volume"]
	near(refolded.mass(0.0)["volume"], tray_volume, 1e-6 * tray_volume)
	flat.close()
	ok(flat.closed)
	eq(flat.bends.size(), 4, "the bends read at birth stay")
	refuses_as(func(): return flat.body, "flat_pattern: closed")

func test_drawing_views_sections_details_breaks_dimensions_and_the_hole_table():
	var block := CadaclysmSolid.cuboid(40, 20, 10)
	for x in [-10, 10]:
		block = block.cut(CadaclysmSolid.cylinder(3, 20).translate(x, 0, -10), 1e-3)
	var page := CadaclysmPage.create("mm")
	var top := page.add_model_view_with([block], {"view": "top", "at": [100, 150], "tolerance": 1e-4})
	eq(top, 0, Cadaclysm.last_error())
	var a := page.add_derived_view_with(top, "section", {"line": [[-30, 0], [30, 0]], "letter": "A"})
	eq(a, 1, Cadaclysm.last_error())
	var views: Array = page.info()["views"]
	near(views[a]["hatch_area"], 280.0, 280e-6)
	eq(views[a]["label"], "SECTION A-A")
	var front := page.add_model_view_with([block], {"at": [300, 100], "tolerance": 1e-4})
	var above := page.add_derived_view_with(front, "projected", {"side": "above"})
	var d := page.add_derived_view_with(above, "detail", {"centre": [-10, 0], "radius": 4, "letter": "B"})
	eq(page.add_view_break(front, -10, 10), 0, Cadaclysm.last_error())
	views = page.info()["views"]
	eq(views[d]["label"], "DETAIL B SCALE 2:1")
	var paper: Array = views[front]["paper"]
	near(float(paper[2]) - float(paper[0]), 26.0, 1e-6)
	ok(page.svg().contains("SECTION A-A"), "svg")
	ok(page.dxf().contains("SECTION A-A"), "dxf")
	refuses(func(): return page.add_derived_view_with(top, "section", {"line": [[-30, 0], [30, 0]], "letter": "A"}), "already used")
	refuses(func(): return page.add_derived_view_with(top, "projected", {"sid": "above"}), "unknown option")
	eq(page.add_derived_view_with(top, "projected", {"sid": "above"}), -1, "a refusal is -1")

	var p2 := CadaclysmPage.create("mm")
	var f2 := p2.add_model_view_with([block], {"at": [100, 100], "tolerance": 1e-4})
	var t2 := p2.add_derived_view_with(f2, "projected", {"side": "above"})
	eq(p2.add_dimension_with(f2, "horizontal", {"a": [-20, -10, -5], "b": {"point": [20, -10, -5]}}), 1, Cadaclysm.last_error())
	eq(p2.add_dimension_with(f2, "angular", {"vertex": [-20, -10, -5], "a": [20, -10, -5], "b": [-20, -10, 5]}), 1, Cadaclysm.last_error())
	var texts := []
	for dim in p2.info()["dimensions"]:
		texts.append(dim["text"])
	eq(texts, ["40", "90\u00b0"])
	eq(p2.add_dimension(t2, "auto"), 7, Cadaclysm.last_error())
	eq(p2.add_hole_table(t2), 2, Cadaclysm.last_error())
	var rows: Array = p2.info()["tables"][0]["rows"]
	eq(rows[1], ["A1", "10", "10", "\u00d86 THRU"])
	eq(rows[2], ["A2", "30", "10", "\u00d86 THRU"])

	var s := CadaclysmSketch.create()
	var p0 := s.add_point(-20, -10)
	var p1 := s.add_point(20, -10)
	var pp := s.add_point(20, 10)
	var line := s.add_line(p0, p1)
	s.length(line, 40)
	s.vertical_distance(p1, pp, 20)
	s.distance(p0, pp, 44.72135955, false)
	var sk := CadaclysmPage.create("mm")
	var view := sk.add_model_view_with([block], {"view": "top", "tolerance": 1e-4})
	eq(sk.add_sketch_dimensions(view, s), 2, Cadaclysm.last_error())
	eq(sk.add_sketch_dimensions_with(view, s, {"driven": true}), 3, Cadaclysm.last_error())

# Whether `bytes` holds `text`'s ASCII bytes anywhere.
func bytes_hold(bytes: PackedByteArray, text: String) -> bool:
	var needle := text.to_ascii_buffer()
	var at := bytes.find(needle[0])
	while at != -1:
		if bytes.slice(at, at + needle.size()) == needle:
			return true
		at = bytes.find(needle[0], at + 1)
	return false

func test_drawing_completion():
	var block := CadaclysmSolid.cuboid(40, 20, 10)
	for x in [-10, 10]:
		block = block.cut(CadaclysmSolid.cylinder(3, 20).translate(x, 0, -10), 1e-3)
	block = block.with_property("name", "Bracket").with_property("part_number", "BR-7")
	var page := CadaclysmPage.create("mm")
	ok(page.set_paper_with({"size": "iso-a4", "title_block": {"fields": {"revision": "B"}}}), Cadaclysm.last_error())
	ok(page.set_layer_with("visible", {"colour": [0, 0, 1], "weight": 0.35}), Cadaclysm.last_error())
	var v := page.add_model_view_with([block], {"view": "top", "at": [120, 140], "scale": 2, "tolerance": 1e-4, "centre_marks": true})
	eq(v, 0, Cadaclysm.last_error())
	eq(page.add_annotation_with(v, "note", {"text": "2 HOLES THRU", "leader": {"point": [10, 3, 5]}}), 1, Cadaclysm.last_error())
	eq(page.add_annotation_with(v, "gdt", {"characteristic": "position", "tolerance": 0.1, "diameter": true, "datums": ["A"],
			"leader": {"point": [-10, 3, 5]}}), 1, Cadaclysm.last_error())
	eq(page.add_table("revision", [{"rev": "B", "description": "Holes moved", "date": "2026-11-30", "by": "RD"}]), 1, Cadaclysm.last_error())
	var info := page.info()
	var f: Dictionary = info["paper"]["fields"]
	eq([f["title"], f["number"], f["revision"], f["scale"]], ["Bracket", "BR-7", "B", "2:1"])
	var kinds := []
	for a in info["annotations"]:
		kinds.append(a["kind"])
	eq(kinds, ["centre_mark", "centre_mark", "note", "gdt"])
	var styled := false
	for layer in info["layers"]:
		styled = styled or (layer["name"] == "visible" and is_equal_approx(float(layer["weight"]), 0.35))
	ok(styled, "the visible layer's weight")

	var asm := CadaclysmAssembly.create("top")
	asm.place(block, XY)
	eq(page.add_parts_list_with(asm, {"balloons": 0, "columns": ["part_number", "name"]}), 1, Cadaclysm.last_error())
	info = page.info()
	eq(info["balloons"][0]["item"], "1")
	eq(info["tables"][1]["rows"][1], ["1", "1", "BR-7", "Bracket"])
	var svg := page.svg()
	ok(svg.contains("viewBox=\"0 0 297 210\"") and svg.contains("2 HOLES THRU"), "svg")

	var one := page.pdf()
	ok(one.slice(0, 8).get_string_from_ascii() == "%PDF-1.7", "a PDF 1.7")
	ok(bytes_hold(one, "/MediaBox [0 0 841.8898 595.2756]"), "A4 landscape")
	var second := CadaclysmPage.create("mm")
	ok(second.set_paper_with({"size": "ansi-b"}), Cadaclysm.last_error())
	var two := CadaclysmPage.pages_pdf([page, second])
	ok(bytes_hold(two, "/Count 2") and bytes_hold(two, "/MediaBox [0 0 1224 792]"), "two pages")

	refuses_as(func(): return page.set_paper_with({"size": "A9"}), "page_set_paper: size")
	refuses(func(): return page.add_annotation_with(5, "note", {"text": "x"}), "no view 5")
	refuses(func(): return CadaclysmPage.pages_pdf([]), "no pages")
	eq(page.add_annotation_with(5, "note", {"text": "x"}), -1, "a refusal is -1")

func test_sheet_metal_unroll_a_cylinder():
	var u := CadaclysmSolid.cylinder(5, 10).unroll(PackedInt64Array(), PackedFloat64Array([5, 0, 1, 50, 50, 50]))
	ok(u != null, Cadaclysm.last_error())
	var faces := Array(u.faces)
	faces.sort()
	eq(faces, [0, 1, 2])
	eq(u.not_developable.size(), 0)
	ok(u.cuts.size() >= 1, str(u))
	var want := 2 * PI * 5 * 10 + 2 * PI * 25
	near(u.sheet.mass(0.0)["area"], want, 1e-6 * want)
	eq(u.points.size(), 2)
	ok(u.points[0] != null, "the point on the side is found")
	near(u.points[0][2], 0.0, 1e-9)
	eq(u.points[1], null)
	eq(u.curves.size(), 0)
	var with_curves := CadaclysmSolid.cylinder(5, 10).unroll_with_curves([])
	ok(with_curves != null, Cadaclysm.last_error())
	eq(with_curves.curves.size(), 0)
	refuses(func(): return CadaclysmSolid.cylinder(5, 10).unroll_with_curves([1]), "unroll: curves")
	refuses(func(): return CadaclysmSolid.cylinder(5, 10).unroll(PackedInt64Array(), PackedFloat64Array([1, 2])), "unroll: points")

func test_sheet_metal_refusals_are_named():
	refuses_as(func(): return CadaclysmSolid.cuboid(10, 10, 10).sheet_info(), "sheet_info: ")
	# The library words this one `bend_faces: ...`, not `sheet_bend_faces: ...`.
	refuses(func(): return CadaclysmSolid.cuboid(10, 10, 10).sheet_bend_faces(), "bend_faces: the body is not thin")
	var rule := CadaclysmSheetRule.create(1.0)
	refuses_as(func(): return CadaclysmSolid.cuboid(10, 10, 10).flat_pattern(0, rule), "flat_pattern: ")
	refuses_as(func(): return CadaclysmSolid.cylinder(5, 10).unroll([9]), "unroll: ")
	refuses_as(func(): return CadaclysmSolid.cuboid(10, 10, 10).sheet_hem([0], "pleat", 5, rule), "sheet_hem: kind")

# The kernel C ABI's squish_abi.rs: a half ball (a sphere r 5 with the half below z = 0 cut away)
# squishes its disk exactly and its dome with its distortion; the dome alone carries a point; both
# faces joined close on themselves and are refused.
func squish_half_ball() -> CadaclysmSolid:
	return CadaclysmSolid.sphere(5).cut(CadaclysmSolid.cuboid(20, 20, 10).translate(0, 0, -5), 0.0)

func test_squish_a_half_ball_with_its_distortion_and_a_point():
	var half := squish_half_ball()
	eq(half.face_count, 2)
	var q := half.squish(PackedInt64Array(), PackedFloat64Array(), true)
	ok(q != null, Cadaclysm.last_error())
	eq(q.faces.size(), 2)
	eq(q.distortion.size(), 2)
	eq(q.exact.size(), 1, "the disk alone is developable")
	eq(q.sheet.face_count, 2)
	var disk := 0 if q.faces[0] == q.exact[0] else 1
	var dome := 1 - disk
	near(q.distortion[disk]["area"][2], 1.0, 1e-6)
	var a: PackedFloat64Array = q.distortion[dome]["area"]
	ok(a[0] > 0 and a[0] <= a[2] and a[2] <= a[1], str(a))
	ok(a[2] >= 0.45 and a[2] <= 0.7, str(a))
	eq(q.curves.size(), 0)
	eq(q.points.size(), 0)
	# The dome alone, compress-only: the pole lands, a point far off does not.
	var alone := half.squish(PackedInt64Array([q.faces[dome]]), PackedFloat64Array([0, 0, 5, 50, 50, 50]), false, "compress_only", false)
	ok(alone != null, Cadaclysm.last_error())
	ok(alone.distortion[0]["length"][0] >= 1.0, "compress only: every length at least its 3D one")
	eq(alone.points.size(), 2)
	ok(alone.points[0] != null, "the pole lands")
	near(alone.points[0][2], 0.0, 1e-9)
	eq(alone.points[1], null)
	var with_curves := half.squish_with_curves([], PackedInt64Array(), PackedFloat64Array(), true)
	ok(with_curves != null, Cadaclysm.last_error())
	eq(with_curves.curves.size(), 0)

func test_squish_refusals_are_named():
	var half := squish_half_ball()
	var closed := refuses_as(func(): return half.squish(), "squish: ")
	ok(closed.contains("closed"), closed)
	refuses_as(func(): return half.squish([9], PackedFloat64Array(), true), "squish: ")
	refuses_as(func(): return half.squish(PackedInt64Array(), PackedFloat64Array(), true, "squash"), "squish: deformation")
	refuses(func(): return half.squish(PackedInt64Array(), PackedFloat64Array([1, 2])), "squish: points")
	refuses(func(): return half.squish_with_curves([1]), "squish: curves")

# The kernel C ABI's from_mesh, as test_cadaclysm_blacksmith.py's from_mesh tests: a unit cube's
# mesh merged and faceted, one triangle short, refused, read through the reader from a STEP
# cube's node, and a bored block's bore coming back a cylinder.
const FROM_MESH_CUBE_POSITIONS := [[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0], [0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1]]
const FROM_MESH_CUBE_TRIANGLES := [[0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7], [0, 1, 5], [0, 5, 4], [1, 2, 6], [1, 6, 5],
	[2, 3, 7], [2, 7, 6], [3, 0, 4], [3, 4, 7]]

func test_from_mesh_a_cube_is_a_closed_solid_merged_or_faceted():
	var made := CadaclysmSolid.from_mesh(FROM_MESH_CUBE_POSITIONS, FROM_MESH_CUBE_TRIANGLES)
	ok(made.has("body"), Cadaclysm.last_error())
	var r: Dictionary = made["report"]
	eq(r, {"closed": true, "faces": 6, "edges": 12, "vertices": 8, "holes": 0, "boundary_edges": 0,
		"non_manifold_edges": 0, "flipped": 0, "dropped": 0, "planes": 6, "cylinders": 0, "cones": 0,
		"spheres": 0, "tori": 0}, "prismatic by default: no curved faces")
	var planes := CadaclysmSolid.from_mesh(FROM_MESH_CUBE_POSITIONS, FROM_MESH_CUBE_TRIANGLES, 0.0, 0.0, 0.0, "planes")
	ok(planes.has("body"), Cadaclysm.last_error())
	eq([planes["report"]["closed"], planes["report"]["faces"], planes["report"]["edges"], planes["report"]["planes"]],
		[true, 6, 12, 6])
	var cube: CadaclysmSolid = made["body"]
	eq(cube.face_count, 6)
	eq(cube.edge_rows.size(), 12)
	near(cube.mass(1e-9)["volume"], 1.0, 1e-9)
	# A flat PackedInt32Array and a PackedVector3Array take the same road.
	var flat := PackedInt32Array()
	for t in FROM_MESH_CUBE_TRIANGLES:
		flat.append_array(PackedInt32Array(t))
	var points := PackedVector3Array()
	for p in FROM_MESH_CUBE_POSITIONS:
		points.append(Vector3(p[0], p[1], p[2]))
	var faceted := CadaclysmSolid.from_mesh(points, flat, 0.0, NAN, 0.0, "faceted")
	ok(faceted.has("body"), Cadaclysm.last_error())
	var f: Dictionary = faceted["report"]
	eq([f["closed"], f["faces"], f["edges"], f["vertices"], f["planes"]], [true, 12, 18, 8, 0])
	eq(faceted["body"].face_count, 12)
	near(faceted["body"].mass(1e-9)["volume"], 1.0, 1e-9)

func test_from_mesh_a_cube_missing_a_triangle_is_an_open_shell():
	var made := CadaclysmSolid.from_mesh(FROM_MESH_CUBE_POSITIONS, FROM_MESH_CUBE_TRIANGLES.slice(1))
	ok(made.has("body"), Cadaclysm.last_error())
	var r: Dictionary = made["report"]
	eq(r["closed"], false)
	eq([r["holes"], r["boundary_edges"], r["non_manifold_edges"]], [1, 3, 0])
	eq(made["body"].face_count, 6, "the open bottom is still one plane's face, less a triangle")

func test_from_mesh_refusals_are_named():
	refuses_as(func(): return CadaclysmSolid.from_mesh(FROM_MESH_CUBE_POSITIONS, []), "from_mesh: no triangles")
	refuses_as(func(): return CadaclysmSolid.from_mesh(FROM_MESH_CUBE_POSITIONS, [[0, 1, 8]]), "from_mesh: a triangle index is out of range")
	refuses_as(func(): return CadaclysmSolid.from_mesh(FROM_MESH_CUBE_POSITIONS, FROM_MESH_CUBE_TRIANGLES, -1.0), "from_mesh: a tolerance is negative")
	refuses_as(func(): return CadaclysmSolid.from_mesh([[0, 0]], FROM_MESH_CUBE_TRIANGLES), "from_mesh: vertex 0")
	refuses_as(func(): return CadaclysmSolid.from_mesh(FROM_MESH_CUBE_POSITIONS, FROM_MESH_CUBE_TRIANGLES, 0.0, 0.0, 0.0, "curved"),
		"from_mesh: mode 'curved' is not one of faceted, planes, prismatic")
	eq(CadaclysmSolid.from_mesh(FROM_MESH_CUBE_POSITIONS, []), {}, "an empty Dictionary on failure")

func test_from_mesh_node_reads_a_nodes_mesh_through_the_reader():
	# The desktop reader library registers no STL reader: a STEP cube's tessellation, two
	# triangles a side.
	var file := tmp("from_mesh_cube.stp")
	ok(CadaclysmSolid.cuboid(1, 1, 1).step(file, schema()))
	# Native: the file's own millimetres and axes, not Godot's metres.
	var scene := CadaclysmScene.open_with(file, {"convention": "native"})
	ok(scene != null, Cadaclysm.last_error())
	var node: CadaclysmNode = null
	for n in scene.nodes:
		if node == null and n.can_mesh:
			node = n
	ok(node != null, "a node with triangles")
	var made := CadaclysmSolid.from_mesh_node(node)
	ok(made.has("body"), Cadaclysm.last_error())
	var r: Dictionary = made["report"]
	eq([r["closed"], r["faces"], r["edges"]], [true, 6, 12])
	near(made["body"].mass(1e-9)["volume"], 1.0, 1e-6)
	var faceted := CadaclysmSolid.from_mesh_node(node, 0.0, 0.0, 0.0, "faceted")
	var f: Dictionary = faceted["report"]
	eq([f["closed"], f["faces"], f["edges"]], [true, 12, 18])
	var planes := CadaclysmSolid.from_mesh_node(node, 0.0, 0.0, 0.0, "planes")
	var p: Dictionary = planes["report"]
	eq([p["closed"], p["faces"], p["edges"], p["planes"]], [true, 6, 12, 6])
	refuses_as(func(): return CadaclysmSolid.from_mesh_node(node, 0.0, 0.0, 0.0, "merged"), "from_mesh: mode 'merged' is not one of")
	scene.close()
	refuses(func(): return CadaclysmSolid.from_mesh_node(node), "closed")

# A 4 x 4 x 2 block less a radius-1 pin through it, meshed at 0.01 and converted in the default
# (prismatic) mode: the bore comes back as cylinder faces, the block's 6 sides as planes.
func test_from_mesh_a_bored_blocks_bore_comes_back_a_cylinder():
	var pin := CadaclysmSolid.cylinder(1, 4).translate(0, 0, -2)
	var bored := CadaclysmSolid.cuboid(4, 4, 2).cut(pin, 1e-4)
	ok(bored != null, Cadaclysm.last_error())
	var mesh := bored.mesh(0.01)
	var made := CadaclysmSolid.from_mesh(mesh.positions, mesh.indices)
	ok(made.has("body"), Cadaclysm.last_error())
	var r: Dictionary = made["report"]
	ok(r["closed"], str(r))
	eq(r["planes"], 6, str(r))
	ok(r["cylinders"] >= 1, "the bore is a cylinder: %s" % str(r))
	eq(r["faces"], 6 + r["cylinders"], str(r))
	near(made["body"].mass(1e-9)["volume"], 32.0 - 2.0 * PI, 0.01)

# The Python reference's test_sheet_metal_a_hem_a_fold_and_a_contour (its rope and double hems)
# and test_sheet_metal_a_lofted_flange_unfolds (a three-sided hopper).
func test_sheet_metal_rope_and_double_hems():
	var rule := CadaclysmSheetRule.create(1.0)
	var plate := CadaclysmSolid.sheet_base(CadaclysmProfile.rect(60, 40), rule)
	ok(plate != null, Cadaclysm.last_error())
	var edge = sheet_edges_of(plate, sheet_face_facing_up(plate))[0]
	var rope := plate.sheet_hem([edge], "rope", 0, rule, 2)
	ok(rope != null, Cadaclysm.last_error())
	eq(rope.sheet_info().bends.size(), 2, "a rope hem's curl in two halves")
	var twice := plate.sheet_hem([edge], "double", 8, rule)
	ok(twice != null, Cadaclysm.last_error())
	eq(twice.sheet_info().bends.size(), 2)

func test_sheet_metal_a_lofted_flange_unfolds():
	var rule := CadaclysmSheetRule.create(1.0)
	var bottom := PackedVector3Array([Vector3(-10, -10, 0), Vector3(10, -10, 0), Vector3(10, 10, 0), Vector3(-10, 10, 0)])
	var top := [[-15, -15, 20], [15, -15, 20], [15, 15, 20], [-15, 15, 20]]
	var hopper := CadaclysmSolid.sheet_lofted_flange(bottom, top, rule)
	ok(hopper != null, Cadaclysm.last_error())
	var info := hopper.sheet_info()
	eq(info.bends.size(), 2)
	var flat := hopper.flat_pattern(info.fixed_face, rule)
	ok(flat != null, Cadaclysm.last_error())
	var again := CadaclysmSolid.fold_flat(flat.profile, flat.fold_bends, rule, flat.frame.raw)
	ok(again != null, Cadaclysm.last_error())
	var hopper_volume: float = hopper.mass(0.0)["volume"]
	near(again.mass(0.0)["volume"], hopper_volume, 1e-6 * hopper_volume)
	refuses_as(func(): return CadaclysmSolid.sheet_lofted_flange([[0, 0, 0]], top, rule), "sheet_lofted_flange: ")


# ---- animation tracks (kernel animation plan 1, 2026-11-15), at parity with the Python reference's
# test_animation_*, trimmed to what proves the marshalling: the turntable, every track field read
# back, the order and shapes of values_at, the nearest hold, each refusal's prefix, clone
# independence and the handle's lifetime.

const ANIM_IDENTITY := [1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0]

# A column-major 4x4 (16 numbers) applied to a point.
func anim_moved(m: PackedFloat64Array, p: Array) -> Array:
	var out := []
	for row in 3:
		out.append(m[row] * p[0] + m[4 + row] * p[1] + m[8 + row] * p[2] + m[12 + row])
	return out

func test_animation_turntable_through_rotate():
	eq([CadaclysmAnimation.CHANNEL_TRANSLATE, CadaclysmAnimation.CHANNEL_ROTATE, CadaclysmAnimation.CHANNEL_SCALE,
		CadaclysmAnimation.CHANNEL_VISIBLE, CadaclysmAnimation.CHANNEL_COLOUR, CadaclysmAnimation.CHANNEL_GHOST,
		CadaclysmAnimation.CHANNEL_VALUE, CadaclysmAnimation.CHANNEL_EYE, CadaclysmAnimation.CHANNEL_LOOK],
		[0, 1, 2, 3, 4, 5, 6, 7, 8], "the C constants")
	var a := CadaclysmAnimation.create()
	ok(a != null, Cadaclysm.last_error())
	eq(a.count(), 0)
	eq(a.duration, 0.0)
	eq(a.targets, PackedStringArray())
	eq(a.values_at(1.0).size(), 0, "no tracks")
	var k := a.rotate("nut", [[0.0, 0.0], [4.0, TAU]], [1, 2, 0])
	eq(k, 0)
	eq(a.count(), 1)
	eq(a.targets, PackedStringArray(["nut"]))
	eq(a.duration, 4.0)
	var m := a.placement_at("nut", 1.0)
	eq(m.size(), 16)
	ok(all_near(anim_moved(m, [2, 2, 0]), [1, 3, 0], 1e-12), "a quarter turn about the pivot: %s" % [anim_moved(m, [2, 2, 0])])
	eq(a.placement_at(0, 1.0), m, "by name or by index")
	ok(all_near(a.placement_at("nut", 4.0), ANIM_IDENTITY, 1e-12), "a full turn is the identity")
	var v := a.value_at(0, 1.0)
	eq(v.size(), 1)
	near(v[0], PI / 2, 1e-12, "dimension 1 is an array of one, in radians")
	var tr := a.track(0)
	eq([tr.channel, tr.mode, tr.pivot, tr.axis], [CadaclysmAnimation.CHANNEL_ROTATE, CadaclysmInterpolator.MODE_LINEAR,
		PackedFloat64Array([1, 2, 0]), PackedFloat64Array([0, 0, 1])])
	# a target with no placement track answers the identity
	eq(a.colour("lamp", [[0.0, Color(1, 0, 0)]]), 1)
	eq(a.track(1).values, [PackedFloat64Array([1, 0, 0])] as Array[PackedFloat64Array], "a Color is its r, g, b")
	var tinted := a.colour("tint", [[0.0, Color(0.25, 0.5, 1.0)]])
	eq(a.track(tinted).values, [PackedFloat64Array([0.25, 0.5, 1.0])] as Array[PackedFloat64Array], "r, g, b in order")
	eq(a.placement_at("lamp", 2.0), PackedFloat64Array(ANIM_IDENTITY))
	eq(refuses(func(): return a.placement_at("nobody", 0.0)), "animation: no target nobody")
	eq(a.placement_at("nobody", 0.0).size(), 0)
	# translate and scale, composed T * R * S
	eq(a.translate("box", [[0.0, Vector3(0, 0, 0)], [2.0, Vector3(10, 0, 0)]]),3)
	eq(a.scale("box", [[0.0, Vector3(2, 2, 2)]], [1, 0, 0]),4)
	ok(all_near(anim_moved(a.placement_at("box", 1.0), [2, 0, 0]), [8, 0, 0], 1e-12), "T * S")
	a.close()

func test_animation_track_reads_back_every_field():
	var a := CadaclysmAnimation.create()
	eq(a.value("dial", [[0.0, [1, 2]], [1.0, [3, 5]], [3.0, [8, 13]]], CadaclysmInterpolator.MODE_CUBIC), 0)
	eq(a.colour("lamp", [[0.5, [1, 0, 0]], [2.0, [0, 0.5, 1]]]), 1)
	var tr := a.track(0)
	ok(tr != null, Cadaclysm.last_error())
	eq(tr.target, "dial")
	eq(tr.channel, CadaclysmAnimation.CHANNEL_VALUE)
	eq(tr.mode, CadaclysmInterpolator.MODE_CUBIC)
	eq(tr.dimension, 2)
	eq(tr.times, PackedFloat64Array([0.0, 1.0, 3.0]))
	var rows: Array[PackedFloat64Array] = [PackedFloat64Array([1, 2]), PackedFloat64Array([3, 5]), PackedFloat64Array([8, 13])]
	eq(tr.values, rows)
	eq(tr.pivot, PackedFloat64Array([0, 0, 0]))
	eq(tr.axis, PackedFloat64Array([0, 0, 1]))
	var lamp := a.track(1)
	eq([lamp.target, lamp.channel, lamp.dimension], ["lamp", CadaclysmAnimation.CHANNEL_COLOUR, 3])
	eq(lamp.values, [PackedFloat64Array([1, 0, 0]), PackedFloat64Array([0, 0.5, 1])] as Array[PackedFloat64Array])
	eq(a.visible("lamp", [[0.0, 1], [2.0, 0]]), 2)
	var vis := a.track(2)
	eq([vis.dimension, vis.mode, vis.times], [1, CadaclysmInterpolator.MODE_NEAREST, PackedFloat64Array([0.0, 2.0])])
	eq(vis.values, [PackedFloat64Array([1]), PackedFloat64Array([0])] as Array[PackedFloat64Array])
	eq(a.targets, PackedStringArray(["dial", "lamp"]))
	eq(a.duration, 3.0)
	# equal by value, not by identity
	ok(tr.equals(a.clone().track(0)), "equal by value")
	ok(not tr.equals(lamp) and not tr.equals(null) and not tr.equals(3), "and not otherwise")
	eq(refuses(func(): return a.track(9), "animation_track_target: "), "animation_track_target: track 9 is not below 3")
	eq(a.track(9), null)
	eq(refuses(func(): return a.track(-1), "animation_track_target: "), "animation_track_target: track -1 is not below 3")
	# the pivot read back, set and refused
	var r := a.rotate("wheel", [[0.0, 0.0], [1.0, PI / 2]], [0.5, 1, 0], [0, 1, 0])
	eq(a.track(r).pivot, PackedFloat64Array([0.5, 1, 0]))
	eq(a.track(r).axis, PackedFloat64Array([0, 1, 0]))
	eq(a.set_pivot(r, [2, 0, 0]), true)
	eq(a.track(r).pivot, PackedFloat64Array([2, 0, 0]))
	eq(a.track(r).axis, PackedFloat64Array([0, 0, 1]), "the axis defaults to +Z")
	a.close()

func test_animation_values_at_shapes():
	var a := CadaclysmAnimation.create()
	a.value("speed", [[0.0, 0.0], [2.0, 4.0]])
	a.translate("box", [[0.0, Vector3(0, 0, 0)], [2.0, Vector3(2, 4, 6)]])
	a.ghost("box", [[0.0, 0], [1.0, 1]])
	var v := a.values_at(1.0)
	eq(v.size(), 3)
	eq([v[0].size(), v[1].size(), v[2].size()], [1, 3, 1], "one array a track, dimension 1 included")
	near(v[0][0], 2.0, 1e-12)
	ok(all_near(v[1], [1.0, 2.0, 3.0], 1e-12), "%s" % v[1])
	eq(v[2][0], 1.0)
	var looped: Array[PackedFloat64Array] = []
	for k in 3:
		looped.append(a.value_at(k, 1.0))
	eq(v, looped, "in track order")
	a.close()

func test_animation_nearest_holds_and_modes_differ_on_uneven_keys():
	var a := CadaclysmAnimation.create()
	a.value("step", [[0.0, 0.0], [2.0, 10.0], [3.0, 20.0]], CadaclysmInterpolator.MODE_NEAREST)
	var got := []
	for t in [-1.0, 0.0, 1.99, 2.0, 2.5, 3.0, 9.0]:
		got.append(a.value_at(0, t)[0])
	eq(got, [0.0, 0.0, 0.0, 10.0, 10.0, 20.0, 20.0], "a key at 2 takes effect at 2")
	# visible holds whatever mode was asked, and reads the mode back as given
	eq(a.add_track("flag", CadaclysmAnimation.CHANNEL_VISIBLE, [[0.0, 0.0], [1.0, 1.0]], CadaclysmInterpolator.MODE_LINEAR), 1)
	eq(a.value_at(1, 0.9)[0], 0.0)
	eq(a.track(1).mode, CadaclysmInterpolator.MODE_LINEAR)
	var keys := [[0.0, 0.0], [1.0, 1.0], [3.0, 0.0]]
	var cubic := a.value("c", keys, CadaclysmInterpolator.MODE_CUBIC)
	var catmull := a.value("r", keys, CadaclysmInterpolator.MODE_CATMULL_ROM)
	var cosine := a.value("o", [[0.0, 0.0], [2.0, 10.0]], CadaclysmInterpolator.MODE_COSINE)
	near(a.value_at(cubic, 2.0)[0], 0.625, 1e-12, "cubic")
	near(a.value_at(catmull, 2.0)[0], 0.5625, 1e-12, "catmull-rom")
	near(a.value_at(cosine, 0.5)[0], 10.0 * (1.0 - cos(PI / 4.0)) / 2.0, 1e-12, "cosine")
	eq([a.track(cubic).mode, a.track(catmull).mode, a.track(cosine).mode],
		[CadaclysmInterpolator.MODE_CUBIC, CadaclysmInterpolator.MODE_CATMULL_ROM, CadaclysmInterpolator.MODE_COSINE])
	a.close()

func test_animation_refusals_name_their_call():
	var a := CadaclysmAnimation.create()
	for channel in [9, -1]:
		eq(refuses(func(): return a.add_track("x", channel, [[0.0, 1.0]])), "animation: channel %d is not a channel" % channel)
	eq(a.add_track("x", 6, [[0.0, 1.0]], 5), -1)
	eq(Cadaclysm.last_error(), "animation: mode 5 is not a mode")
	eq(refuses(func(): return a.add_track("x", 6, [[0.0, 1.0]], -1)), "animation: mode -1 is not a mode")
	eq(refuses(func(): return a.value("x", [[0.0, [1, 2]], [1.0, [1, 2, 3]]])), "animation: key values differ in length")
	eq(refuses(func(): return a.value("x", [[0.0, 0.0], [1.5, 1.0], [1.0, 2.0]]), "animation_add_track: "),
		"animation_add_track: times must increase: key 2 at 1 after 1.5")
	refuses(func(): return a.translate("x", [[0.0, 1.0]]), "animation_add_track: ")   # a translate key is three numbers
	refuses(func(): return a.value("x", "not keys"), "animation_add_track: keys must be an array")
	refuses(func(): return a.value("x", [[0.0, 1.0, 2.0]]), "animation_add_track: key 0 is not a [time, value] pair")
	eq(refuses(func(): return a.rotate("x", [[0.0, 0.0]], [0, 0, 0], [0, 0, 0])), "animation_set_pivot: the axis is too short")
	eq(a.count(), 0, "every refusal leaves the animation as it was")
	eq(a.targets.size(), 0)
	var k := a.value("x", [[0.0, 0.0]])
	refuses(func(): return a.set_pivot(k, [0, 0, 0]), "animation_set_pivot: track 0 is value: only rotate and scale have a pivot")
	eq(a.set_pivot(k, [0, 0, 0]), false)
	refuses(func(): return a.set_pivot(5, [0, 0, 0]), "animation_set_pivot: track 5 is not below 1")
	refuses(func(): return a.value_at(k, NAN), "animation_track_value_at: t NaN is not finite")
	eq(a.value_at(k, NAN).size(), 0, "a refused value is empty")
	refuses(func(): return a.values_at(INF), "animation_values_at: ")
	refuses(func(): return a.placement_at("x", NAN), "animation_placement_at: ")
	a.value("y", [[0.0, 1.0]])
	eq(refuses(func(): return a.value_at(9, 0.0), "animation_track_value_at: "), "animation_track_value_at: track 9 is not below 2")
	eq(refuses(func(): return a.value_at(-1, 0.0), "animation_track_value_at: "), "animation_track_value_at: track -1 is not below 2")
	eq(refuses(func(): return a.placement_at(5, 0.0), "animation_placement_at: "), "animation_placement_at: target 5 is not below 2")
	eq(refuses(func(): return a.placement_at(-1, 0.0), "animation_placement_at: "), "animation_placement_at: target -1 is not below 2")
	refuses(func(): return a.placement_at(1.5, 0.0), "animation: a target is a name or an index")
	eq(a.count(), 2)
	eq(a.targets, PackedStringArray(["x", "y"]), "a refused pivot leaves no stray track")
	a.close()

func test_animation_camera_from_eye_and_look_tracks():
	var a := CadaclysmAnimation.create()
	eq(a.camera_at(0.0).size(), 0, "no tracks, no camera")
	eq(Cadaclysm.last_error(), "", "no camera is not an error")
	eq(a.eye("camera", [[0.0, Vector3(0, -10, 2)], [2.0, [4, -10, 2]]]), 0)
	eq(a.camera_at(0.5).size(), 0, "an eye with no look is no camera")
	eq(Cadaclysm.last_error(), "")
	eq(a.look("camera", [[0.0, [0, 0, 1]]], CadaclysmInterpolator.MODE_NEAREST), 1)
	eq([a.track(0).channel, a.track(1).channel, a.track(1).dimension], [CadaclysmAnimation.CHANNEL_EYE, CadaclysmAnimation.CHANNEL_LOOK, 3])
	eq(a.camera_at(0.5), PackedFloat64Array([1, -10, 2, 0, 0, 1]), "eye then look")
	eq(a.camera_at(1.5)[0], 3.0)
	eq(refuses(func(): return a.camera_at(NAN)), "animation_camera_at: t NaN is not finite")
	eq(a.camera_at(NAN).size(), 0)
	a.close()

func test_animation_camera_path_along_a_line():
	var line := CadaclysmNurbsCurve.create([[0, 0, 1], [10, 0, 1]], 1, PackedFloat64Array(), PackedFloat64Array([0, 0, 1, 1]))
	ok(line != null, Cadaclysm.last_error())
	var a := CadaclysmAnimation.create()
	eq(a.camera_path("camera", line, 1.0, 5.0, 5, 0.2), 0)
	eq(a.count(), 2, "an eye and a look track")
	eq([a.track(0).channel, a.track(1).channel], [CadaclysmAnimation.CHANNEL_EYE, CadaclysmAnimation.CHANNEL_LOOK])
	var c := a.camera_at(2.0)
	ok(all_near(c, [2.5, 0, 1, 4.5, 0, 1], 1e-9), "at t 2: %s" % [c])
	c = a.camera_at(5.0)
	ok(all_near(c, [10, 0, 1, 12, 0, 1], 1e-9), "past the end along the tangent: %s" % [c])
	var b := CadaclysmAnimation.create()
	eq(b.camera_path("cam", line, 0.0, 1.0, 2), 0, "no look-ahead: only the eye")
	eq([b.count(), b.camera_at(0.0).size()], [1, 0])
	eq(a.camera_path("camera", line, 2.0, 1.0, 5), -1)
	refuses(func(): return a.camera_path("camera", line, 2.0, 1.0, 5), "the end 1 is not after the start 2")
	eq(refuses(func(): return a.camera_path("camera", line, 0.0, 1.0, 1)), "animation_add_camera_path: a camera path takes 2 to 1000000 keys, not 1")
	eq(refuses(func(): return a.camera_path("camera", line, 0.0, 1.0, 2, 0.0, 9)), "animation: mode 9 is not a mode")
	eq(a.count(), 2, "a refusal adds no track")
	a.close()
	b.close()

func test_animation_pivot_and_axis_are_points_in_doubles():
	var a := CadaclysmAnimation.create()
	var pivot := [1234567.89, 0.1, 0.0]
	var axis := [0.1, 0.2, 0.7]
	var r := a.rotate("wheel", [[0.0, 0.0], [1.0, PI / 2]], pivot, axis)
	eq(a.track(r).pivot, PackedFloat64Array(pivot), "a double pivot reads back exactly")
	eq(a.track(r).axis, PackedFloat64Array(axis), "and its axis")
	var s := a.scale("body", [[0.0, Vector3(2, 2, 2)]], pivot)
	eq(a.track(s).pivot, PackedFloat64Array(pivot))
	eq(a.set_pivot(r, [0.3, 0.1, 1234567.89], [0.7, 0.2, 0.1]), true)
	eq(a.track(r).pivot, PackedFloat64Array([0.3, 0.1, 1234567.89]))
	eq(a.track(r).axis, PackedFloat64Array([0.7, 0.2, 0.1]))
	eq(refuses(func(): return a.rotate("x", [[0.0, 0.0]], [1, 2])), "animation: pivot is 2 numbers, not 3")
	eq(refuses(func(): return a.rotate("x", [[0.0, 0.0]], [], [0, 0, 1, 0])), "animation: axis is 4 numbers, not 3")
	eq(refuses(func(): return a.scale("x", [[0.0, Vector3(1, 1, 1)]], [1, 2])), "animation: pivot is 2 numbers, not 3")
	eq(refuses(func(): return a.set_pivot(r, [1, 2, 3, 4])), "animation: pivot is 4 numbers, not 3")
	eq(refuses(func(): return a.set_pivot(r, [1, 2, 3], [1, 2])), "animation: axis is 2 numbers, not 3")
	eq(a.count(), 2, "a refused pivot leaves no stray track")
	eq(a.targets, PackedStringArray(["wheel", "body"]))
	a.close()

func test_animation_clone_is_independent_and_close_twice_then_refuses():
	var a := CadaclysmAnimation.create()
	a.translate("box", [[0.0, Vector3(0, 0, 0)], [1.0, Vector3(1, 0, 0)]])
	var b := a.clone()
	b.value("dial", [[0.0, 5.0], [7.0, 6.0]])
	eq([a.count(), b.count()], [1, 2])
	eq([a.duration, b.duration], [1.0, 7.0])
	eq([a.targets, b.targets], [PackedStringArray(["box"]), PackedStringArray(["box", "dial"])])
	a.close()
	a.close()
	eq(b.track(0).target, "box", "the clone outlives its source")
	eq(refuses(func(): return a.count()), "animation: closed")
	eq(refuses(func(): return a.duration), "animation: closed")
	eq(refuses(func(): return a.targets), "animation: closed")
	eq(refuses(func(): return a.values_at(0.0)), "animation: closed")
	eq(refuses(func(): return a.value_at(0, 0.0)), "animation: closed")
	eq(refuses(func(): return a.placement_at(0, 0.0)), "animation: closed")
	eq(refuses(func(): return a.track(0)), "animation: closed")
	eq(refuses(func(): return a.clone()), "animation: closed")
	eq(refuses(func(): return a.value("x", [[0.0, 1.0]])), "animation: closed")
	eq(refuses(func(): return a.rotate("x", [[0.0, 1.0]])), "animation: closed")
	eq(refuses(func(): return a.set_pivot(0, [0, 0, 0])), "animation: closed")
	b.close()

func test_threads_the_table_a_rod_a_tapped_hole_and_a_cosmetic_record():
	# The literals Python's suite pins (P1's analytic grooves), measured to 1e-4.
	var sizes := CadaclysmBlacksmith.thread_sizes()
	eq(sizes.size(), 128)
	var unf: CadaclysmThreadSize = sizes[107]
	eq([sizes[0].designation, unf.designation, unf.size, unf.family], ["M1", "1-1/2-12 UNF", "1-1/2", "unf"])
	near(unf.clearance["medium"], 1.5312 * 25.4, 1e-9)
	var last: CadaclysmThreadSize = sizes[sizes.size() - 1]
	eq([last.designation, last.family], ["R2", "bspt"])
	eq(last.clearance, {})
	eq(CadaclysmBlacksmith.thread_size("1/2 NPT").family, "npt")
	var m10: CadaclysmThreadSize = CadaclysmBlacksmith.thread_size("M10")
	eq([m10.family, m10.designation, m10.size, m10.major, m10.pitch, m10.tap_drill], ["iso_metric_coarse", "M10", "M10", 10.0, 1.5, 8.5], str(m10))
	near(m10.minor, 10 - 1.25 * sqrt(3) / 2 * 1.5, 1e-12)
	eq(m10.clearance, {"fine": 10.5, "medium": 11.0, "coarse": 12.0})
	eq(CadaclysmBlacksmith.thread_size("1/4-20").designation, "1/4-20 UNC")
	eq(CadaclysmBlacksmith.thread_size("m10 x 1.25").designation, "M10x1.25")
	eq(CadaclysmBlacksmith.thread_size("M7x9"), null)
	eq(Cadaclysm.last_error(), "thread_size_find: \"M7x9\" is not a size in the table")

	var rod := CadaclysmSolid.cylinder(5, 12)
	var cyl := 0
	while rod.face_kind(cyl) != "cylinder":
		cyl += 1
	var threaded = rod.thread(cyl, "M10")
	var tr: CadaclysmThreadReport = threaded[1]
	near(PI * 25 * 12 - threaded[0].mass(1e-4)["volume"], 160.77942917686894, 1e-4 * 160.77942917686894)
	eq([tr.internal, tr.major, tr.pitch], [false, 10.0, 1.5], str(tr))
	near(tr.length, 12, 1e-9)
	near(tr.turns, 10, 1e-9)
	near(tr.start.z, 0, 1e-9)
	near(tr.direction.z, 1, 1e-9)
	ok(tr.faces_added > 0, str(tr))
	ok(rod.thread_tool(cyl, m10.designation).mass()["volume"] > 0)

	var blk := CadaclysmSolid.cuboid(40, 30, 20).translate(20, 15, 10)
	var tapped = blk.hole_threaded([10, 15, 20], 0, {"size": "M8"})
	var hr: CadaclysmHoleReport = tapped[1]
	near(24000 - tapped[0].mass(1e-4)["volume"], 833.1391195130168, 1e-4 * 833.1391195130168)
	eq([hr.holes, hr.thread_depths.size()], [1, 1], str(hr))
	near(hr.thread_depths[0], 20, 1e-9)
	var bare = blk.hole_threaded([10, 15, 20], 0, {"size": CadaclysmBlacksmith.thread_size("M8").designation, "modelled": false})
	var recs: Array = bare[0].thread_records()
	eq(recs.size(), 1)
	var r8: CadaclysmThreadRecord = recs[0][1]
	eq([r8.designation, r8.major, r8.pitch, r8.internal, r8.left_handed], ["M8", 8.0, 1.25, true, false])
	near(r8.length, 20, 1e-9)
	ok(blk.hole_threaded_tool([10, 15, 20], 0, {"size": "M8"}).mass()["volume"] > 0)
	eq(blk.hole_threaded([10, 15, 20], 9, {"size": "M8"}), null)
	eq(Cadaclysm.last_error(), "hole_threaded: the diameter 9 is not in the thread's band [6.491, 7.188]")

	var marked := rod.cosmetic_thread(cyl, "m10", NAN, NAN, 8, 1, true, true)
	eq(marked.face_count, rod.face_count)
	var rec: CadaclysmThreadRecord = marked.thread_record(cyl)
	eq([rec.designation, rec.major, rec.pitch, rec.length, rec.offset, rec.internal, rec.left_handed, rec.reverse],
		["M10", 10.0, 1.5, 8.0, 1.0, false, true, true])
	eq(marked.thread_records().size(), 1)
	eq(marked.thread_records()[0][0], cyl)
	eq(rod.thread_record(cyl), null)
	eq(rod.thread_record(3), null)
	eq(Cadaclysm.last_error(), "thread_record: face 3 is not one of the solid's 3")
	eq(rod.thread(cyl), null)
	eq(Cadaclysm.last_error(), "thread: neither a size nor a pitch is given")
	eq(rod.thread_tool(cyl, "M10", NAN, NAN, 6, 8), null)
	eq(Cadaclysm.last_error(), "thread_tool: offset 8 and length 6 run past the face's length 12")

func test_a_two_start_thread_and_its_record():
	var rod := CadaclysmSolid.cylinder(5, 12)
	var cyl := 0
	while rod.face_kind(cyl) != "cylinder":
		cyl += 1
	var cut = rod.thread(cyl, "M10", NAN, NAN, NAN, 0, false, false, NAN, 0.0, 2)
	ok(cut != null, Cadaclysm.last_error())
	near(PI * 25 * 12 - cut[0].mass(1e-4)["volume"], 160.78, 0.02 * 160.78)
	var rec: CadaclysmThreadRecord = rod.cosmetic_thread(cyl, "M10", NAN, NAN, NAN, 0, false, false, 0.0, 3).thread_record(cyl)
	eq([rec.starts, rec.taper], [3, 0.0])
	eq(rod.cosmetic_thread(cyl, "M10").thread_record(cyl).starts, 1)
	refuses(func(): return rod.thread(cyl, "M10", NAN, NAN, NAN, 0, false, false, NAN, 0.0, 0), "thread: starts 0 is not a whole number from 1 to 255")

func test_text_embossed_on_a_cylinder_and_a_curve_wrapped_back():
	var can := CadaclysmSolid.cylinder(10, 30)
	var f := 0
	while can.face_kind(f) != "cylinder":
		f += 1
	var square := CadaclysmProfile.rect(12, 8)
	var anchor := PackedFloat64Array([0, 10, 15])
	var base: float = can.mass()["volume"]
	var raised = can.emboss(f, [square], 1.5, 0.0, anchor)
	ok(raised != null, Cadaclysm.last_error())
	var r: CadaclysmEmbossReport = raised[1]
	eq([r.kind, r.stretch], ["exact", PackedFloat64Array([1, 1, 1])], str(r))
	ok(r.faces_added >= 5, str(r))
	var gain := 12 * 8 * (1.5 + 1.5 * 1.5 / 20)
	near(raised[0].mass()["volume"] - base, gain, 2e-3 * gain)
	var sunk = can.emboss(f, [square], -1.5, 0.0, anchor)
	var loss := 12 * 8 * (1.5 - 1.5 * 1.5 / 20)
	near(base - sunk[0].mass()["volume"], loss, 2e-3 * loss)
	var line := CadaclysmNurbsCurve.through([[-12, -6, 0], [14, 9, 0]], 1)
	var wrapped = can.wrap_curve(f, line, anchor)
	ok(wrapped != null, Cadaclysm.last_error())
	eq(wrapped[1].kind, "exact")
	near(wrapped[0].length().length, sqrt(26 * 26 + 15 * 15), 1e-4 * sqrt(26 * 26 + 15 * 15))
	var ring := CadaclysmNurbsCurve.through([[-5, -3, 0], [5, -3, 0], [5, 3, 0], [-5, 3, 0], [-5, -3, 0]], 1)
	var scribed = can.scribe(f, [ring], anchor)
	eq(scribed[0].face_count, can.face_count + 1)
	var sheet = can.wrap_profiles(f, [square], anchor)
	eq([sheet[0].face_count, sheet[1].kind], [1, "exact"])
	var plane := PackedFloat64Array([30, 0, 15, 0, 1, 0, 0, 0, 1, 1, 0, 0])
	var tool = can.emboss_tool(f, [square], 1.0, 0.0, PackedFloat64Array(), plane, PackedFloat64Array([-1, 0, 0]))
	eq(tool[1].kind, "projected")
	refuses(func(): return can.emboss(f, [square], 1.0, 0.0, anchor, plane), "anchor")
	refuses(func(): return can.emboss(f, [square], 0.0), "emboss: height 0 is not a length")
	# a query picks the face as an index does
	near(can.emboss(CadaclysmQuery.faces().cylindrical(), [square], 1.5, 0.0, anchor)[0].mass()["volume"], raised[0].mass()["volume"], 1e-6)

func test_a_ball_indents_a_plate():
	var plate := CadaclysmSolid.cuboid(40, 40, 2).translate(0, 0, 1)
	var ball := CadaclysmSolid.sphere(5).translate(0, 0, 4)
	var out = plate.indent(ball, 0.5, 1.0, PackedFloat64Array([0, 0, -1]))
	ok(out != null, Cadaclysm.last_error())
	var r: CadaclysmIndentReport = out[1]
	eq([r.bulges, r.dropped], [1, 1], str(r))
	near(r.direction.z, -1, 1e-6)
	var cap := func(rr: float, h: float) -> float: return PI * h * h * (3 * rr - h) / 3
	var want: float = 3200 - (cap.call(5.5, 3.5) - cap.call(5.5, 1.5)) + (cap.call(6.5, 2.5) - cap.call(5.5, 1.5))
	near(out[0].mass()["volume"], want, 2e-3 * want)

func test_an_advanced_hole_with_a_far_side_counterbore():
	var plate := CadaclysmSolid.cuboid(40, 40, 20).translate(0, 0, -10)
	var near_stack := [CadaclysmHoleElement.bore(12, 5), CadaclysmHoleElement.bore(6.6)]
	var far_stack := [CadaclysmHoleElement.bore(10, 3)]
	var down := PackedFloat64Array([0, 0, -1])
	var out = plate.hole_stack([0, 0, 0], near_stack, far_stack, down)
	ok(out != null, Cadaclysm.last_error())
	var r: CadaclysmStackReport = out[1]
	eq([r.holes, r.exits.size()], [1, 1], str(r))
	near(r.exits[0], 20, 1e-9)
	var removed := PI * (36 * 5 + 3.3 * 3.3 * 12 + 25 * 3)
	near(plate.mass()["volume"] - out[0].mass()["volume"], removed, 1e-6 * removed)
	ok(plate.hole_stack_tool([0, 0, 0], near_stack, far_stack, down).mass()["volume"] > 0)
	var tapped = plate.hole_stack([0, 0, 0], [CadaclysmHoleElement.tapped("M8", 8), CadaclysmHoleElement.bore(6)],
		[CadaclysmHoleElement.tapped("1/8-27 NPT", 6)], down)
	ok(tapped != null and tapped[0].mass()["volume"] < plate.mass()["volume"], Cadaclysm.last_error())
	eq(CadaclysmHoleElement.countersink(10).numbers[3], PI / 2)
	eq(CadaclysmHoleElement.tapped("M8", NAN, 0.0, NAN, true, 2).numbers[6], 2.0 * 256 + 1)
	refuses(func(): return plate.hole_stack([0, 0, 0], [CadaclysmHoleElement.bore(6)], far_stack, down, "blind", 5), "hole_stack: a blind hole has no far side")
	refuses(func(): return CadaclysmHoleElement.tapped("M7x9"), "M7x9")

# Sheet rips, join and corner breaks: the 60 x 40 plate, T 1, ripped from edge to edge across its
# top, its four thickness edges rounded and two chamfered; a cuboid and a doubled edge refused.
func test_sheet_metal_rips_joins_and_corner_breaks():
	var rule := CadaclysmSheetRule.create(1.0)
	var plate := CadaclysmSolid.sheet_base(CadaclysmProfile.rect(60, 40), rule)
	ok(plate != null, Cadaclysm.last_error())
	var top := sheet_face_facing_up(plate)
	ok(top >= 0, "the plate's top")
	var bottom := -1
	for f in plate.face_count:
		var r: PackedFloat64Array = plate.face_frame(f).raw
		if absf(r[9]) < 1e-9 and absf(r[10]) < 1e-9 and absf(r[11] + 1) < 1e-9 and absf(r[2] + 1) < 1e-9:
			bottom = f
	ok(bottom >= 0, "the plate's bottom")
	var ripped := plate.sheet_rip_points(top, Vector3(0, -20, 0), Vector3(0, 20, 0), 0.5)
	ok(ripped != null, Cadaclysm.last_error())
	near(ripped.mass(0.0)["volume"], 2380.0, 1e-6 * 2380)
	refuses_as(func(): return CadaclysmSolid.cuboid(10, 10, 10).sheet_rip_face(0), "sheet_rip_face: ")
	var corners := []
	for e in plate.edge_rows:
		if not (top in e.faces) and not (bottom in e.faces):
			corners.append(e)
	eq(corners.size(), 4)
	var rounded := plate.sheet_fillet(corners, 3, rule)
	ok(rounded != null, Cadaclysm.last_error())
	var want := 2400 - (4 - PI) * 9
	near(rounded.mass(0.0)["volume"], want, 1e-6 * want)
	ok(rounded.is_sheet_metal(), "the rounded plate stays sheet metal")
	var chamfered := plate.sheet_chamfer(corners.slice(0, 2), 2, rule)
	ok(chamfered != null, Cadaclysm.last_error())
	near(chamfered.mass(0.0)["volume"], 2396.0, 1e-6 * 2396)
	refuses_as(func(): return plate.sheet_join(corners[0], corners[0], rule), "sheet_join: ")

# Sheet jogs, closed corners, trims and forms: the 60 x 40 plate, T 1, jogged 5 (its flat kept, or
# grown with a fixed length); the tray's corners closed butt; the tray's blank chamfered; a dimple
# pressed and its footprint read off the flat.
func sheet_flat_volume(s: CadaclysmSolid, rule: CadaclysmSheetRule) -> float:
	var flat := s.flat_pattern(s.sheet_info().fixed_face, rule)
	ok(flat != null, Cadaclysm.last_error())
	return flat.body.mass(0.0)["volume"]

func test_sheet_metal_jogs_closed_corners_trims_and_forms():
	var rule := CadaclysmSheetRule.create(1.0)
	var plate := CadaclysmSolid.sheet_base(CadaclysmProfile.rect(60, 40), rule)
	ok(plate != null, Cadaclysm.last_error())
	var top := sheet_face_facing_up(plate)
	ok(top >= 0, "the plate's top")
	var line := [Vector3(10, -20, 0), Vector3(10, 20, 0)]
	var jog := plate.sheet_jog(top, line, 5, rule)
	ok(jog != null, Cadaclysm.last_error())
	ok(jog.is_sheet_metal(), "the jog is sheet metal")
	eq(jog.sheet_info().bends.size(), 2)
	near(sheet_flat_volume(jog, rule), 2400.0, 1e-9 * 2400)
	var kept := plate.sheet_jog(top, line, 5, rule, 0, "faces", true)
	ok(kept != null, Cadaclysm.last_error())
	var grown := 2400 + 40 * (PI * 1.44 + 2 - 3)
	near(sheet_flat_volume(kept, rule), grown, 1e-9 * grown)
	refuses_as(func(): return plate.sheet_jog(top, line, 5, rule, 0, "sideways"), "sheet_jog: ")
	refuses_as(func(): return plate.sheet_jog(top, line, 1, rule), "sheet_jog: ")
	# Closed corners, butt: each wall runs on the set-back and R, less the gap (1.9), 13 high.
	var tray := sheet_tray(rule)
	var open_flat := tray.flat_pattern(tray.sheet_info().fixed_face, rule)
	ok(open_flat != null, Cadaclysm.last_error())
	var open_volume: float = open_flat.body.mass(0.0)["volume"]
	var closed := tray.sheet_close_corners(rule)
	ok(closed != null, Cadaclysm.last_error())
	var added := 4 * 2 * 1.9 * 13
	near(sheet_flat_volume(closed, rule) - open_volume, added, 1e-6 * added)
	refuses_as(func(): return plate.sheet_close_corners(rule), "sheet_close_corners: ")
	refuses_as(func(): return tray.sheet_close_corners(rule, "glued"), "sheet_close_corners: ")
	# The blank trimmed: the eight flange tips chamfered 2, the bends kept.
	var trimmed := open_flat.trim("none", 0, "chamfer", 2)
	ok(trimmed != null, Cadaclysm.last_error())
	near(trimmed.body.mass(0.0)["volume"], open_volume - 16, 1e-9 * (open_volume - 16))
	eq(trimmed.bends.size(), 4)
	for i in 4:
		eq(trimmed.bends[i].allowance, open_flat.bends[i].allowance)
		eq(trimmed.bends[i].centre, open_flat.bends[i].centre)
	refuses_as(func(): return open_flat.trim("none", 0, "rounded", 2), "flat_pattern_trim: ")
	refuses_as(func(): return open_flat.trim("oval", 0, "chamfer", 2), "flat_pattern_trim: ")
	# A dimple: the blank keeps the material, the flat lists the footprint.
	var dimpled := plate.sheet_form(top, Vector3(-15, 0, 0), Vector3(1, 0, 0), "dimple", rule, 12, 3)
	ok(dimpled != null, Cadaclysm.last_error())
	ok(dimpled.mass(0.0)["volume"] > 2400, "a dimple adds material")
	var fp := dimpled.flat_pattern(sheet_face_facing_up(dimpled), rule)
	ok(fp != null, Cadaclysm.last_error())
	near(fp.body.mass(0.0)["volume"], 2400.0, 1e-9 * 2400)
	eq(fp.forms.size(), 1)
	var g: CadaclysmFlatForm = fp.forms[0]
	eq(g.kind, "dimple")
	eq(g.lanced, false)
	near(g.centre[0], -15.0, 1e-6)
	near(g.centre[1], 0.0, 1e-6)
	var o: PackedFloat64Array = g.outline
	ok(o.size() > 0 and o.size() % 2 == 0, "the dimple's outline")
	for k in o.size() / 2:
		near(sqrt(pow(o[2 * k] + 15, 2) + pow(o[2 * k + 1], 2)), 6.0, 1e-6)
	var dxf := fp.dxf("mm", true, true, true)
	ok(dxf.contains("FORM") and dxf.contains("F1 DIMPLE"), "the DXF draws the form")
	refuses_as(func(): return plate.sheet_form(top, Vector3(0, 0, 0), Vector3(1, 0, 0), "bead", rule, 8, 2), "sheet_form: ")
	refuses_as(func(): return plate.sheet_form(top, Vector3(29, 0, 0), Vector3(1, 0, 0), "dimple", rule, 12, 3), "sheet_form: ")

# Sheet gussets and tool-body punches: the 60 x 40 plate, T 1, flanged 20 up on its first top edge
# and gusseted twice across the bend (the blank stays the plain bracket's); a frustum punched into
# the plate's top, its form left standing on the flat when asked.
func test_sheet_metal_gussets_punches_and_standing_forms():
	var rule := CadaclysmSheetRule.create(1.0)
	var plate := CadaclysmSolid.sheet_base(CadaclysmProfile.rect(60, 40), rule)
	ok(plate != null, Cadaclysm.last_error())
	var top := sheet_face_facing_up(plate)
	ok(top >= 0, "the plate's top")
	var bracket := plate.sheet_flange([sheet_edges_of(plate, top)[0]], PI / 2, 20, rule)
	ok(bracket != null, Cadaclysm.last_error())
	var bend = bracket.sheet_info().bends[0]
	var l: PackedFloat64Array = bend.line
	var length := Vector3(l[3] - l[0], l[4] - l[1], l[5] - l[2]).length()
	var g := bracket.sheet_gusset(bend.a_face, length / 2 - 5, rule, 6, 3, 0, false, 2, 10)
	ok(g != null, Cadaclysm.last_error())
	ok(g.is_sheet_metal(), "the gusseted bracket is sheet metal")
	ok(g.mass(0.0)["volume"] > bracket.mass(0.0)["volume"], "gussets add material")
	var flat := g.flat_pattern(sheet_face_facing_up(g), rule)
	ok(flat != null, Cadaclysm.last_error())
	var plain := bracket.flat_pattern(sheet_face_facing_up(bracket), rule)
	ok(plain != null, Cadaclysm.last_error())
	var plain_volume: float = plain.body.mass(0.0)["volume"]
	near(flat.body.mass(0.0)["volume"], plain_volume, 1e-9 * plain_volume)
	eq(flat.forms.size(), 2)
	for f in flat.forms:
		eq(f.kind, "gusset")
	refuses_as(func(): return flat.formed_body(PackedInt64Array([0])), "flat_pattern_formed_body: ")
	refuses_as(func(): return bracket.sheet_gusset(bend.a_face, length / 2, rule, 6, 0.5), "sheet_gusset: ")
	refuses_as(func(): return plate.sheet_form(top, Vector3(0, 0, 0), Vector3(1, 0, 0), "gusset", rule, 6, 3), "sheet_form: ")
	# A frustum standing on the top (radius 8 to 5, 4 high) punches its form.
	var tool := CadaclysmSolid.extrude_tapered(CadaclysmProfile.circle(8), XY, 4, -atan(0.75))
	ok(tool != null, Cadaclysm.last_error())
	var p := plate.sheet_punch(top, tool, rule)
	ok(p != null, Cadaclysm.last_error())
	ok(p.is_sheet_metal(), "the punched plate is sheet metal")
	var punched: float = p.mass(0.0)["volume"]
	ok(punched > 2400, "a punch adds material")
	var fp := p.flat_pattern(sheet_face_facing_up(p), rule)
	ok(fp != null, Cadaclysm.last_error())
	near(fp.body.mass(0.0)["volume"], 2400.0, 1e-9 * 2400)
	eq(fp.forms.size(), 1)
	eq(fp.forms[0].kind, "punch")
	var standing := fp.formed_body()
	ok(standing != null, Cadaclysm.last_error())
	near(standing.mass(0.0)["volume"], punched, 1e-6 * punched)
	var listed := fp.formed_body(PackedInt64Array([0]))
	ok(listed != null, Cadaclysm.last_error())
	near(listed.mass(0.0)["volume"], punched, 1e-6 * punched)
	refuses_as(func(): return fp.formed_body(PackedInt64Array([3])), "flat_pattern_formed_body: ")
	refuses_as(func(): return plate.sheet_punch(top, tool, rule, PackedInt64Array([99])), "sheet_punch: ")

# Bend tables, per-bend overrides and gauge tables: the tray (T 1, R 1, K 0.44) laid at a
# deduction table's values, at an allowance table built from rows, and with one bend's own
# allowance; the built-in steel gauges and a CSV gauge table.
func test_sheet_metal_bend_tables_overrides_and_gauges():
	var rule := CadaclysmSheetRule.create(1.0)
	var tray := sheet_tray(rule)
	var inside := sheet_face_facing_up(tray)
	ok(inside >= 0, "the tray's inside")
	var k_allowance := PI / 2 * 1.44
	var plain := tray.flat_pattern(inside, rule)
	ok(plain != null, Cadaclysm.last_error())
	var v0: float = plain.body.mass(0.0)["volume"]
	# A deduction of 1.9 at T 1, R 1, 90 degrees: every zone 4 - 1.9 = 2.1 wide.
	var table := CadaclysmBendTable.create("# kind: deduction\nthickness,radius,angle_deg,deduction\n1,1,90,1.9\n")
	ok(table != null, Cadaclysm.last_error())
	eq(table.kind, "deduction")
	eq(CadaclysmBendTable.bend_kinds(), PackedStringArray(["allowance", "deduction", "k_factor"]))
	var l := table.lookup(1, 1, PI / 2)
	eq(l.size(), 3)
	near(l[0], 2.1, 1e-12, "allowance")
	near(l[1], 1.9, 1e-12, "deduction")
	near(l[2], 2.1 / (PI / 2) - 1, 1e-12, "k_factor")
	near(table.lookup(1, 1, PI / 4)[0], 1.05, 1e-12, "half the allowance at 45")
	var tabled_rule := rule.with_bend_table(table)
	eq(tabled_rule.bend_table.text, table.text)
	eq(rule.bend_table, null)
	var tabled := tray.flat_pattern(inside, tabled_rule)
	ok(tabled != null, Cadaclysm.last_error())
	eq(tabled.bends.size(), 4)
	for b in tabled.bends:
		near(b.deduction, 1.9, 1e-9, "zone deduction")
		near(b.allowance, 2.1, 1e-9, "zone allowance")
	var vt: float = tabled.body.mass(0.0)["volume"]
	var want := v0 + 2 * (58 + 38) * (2.1 - k_allowance)
	near(vt, want, 1e-6 * want, "tabled flat")
	var passed := tray.flat_pattern_with(inside, rule, table, [])
	ok(passed != null, Cadaclysm.last_error())
	eq(passed.body.mass(0.0)["volume"], vt)
	var rows := CadaclysmBendTable.from_rows("allowance", PackedFloat64Array([1, 1, PI / 2, 2.1]))
	ok(rows != null, Cadaclysm.last_error())
	eq(rows.kind, "allowance")
	var by_rows := tray.flat_pattern_with(inside, rule, rows, [])
	ok(by_rows != null, Cadaclysm.last_error())
	near(by_rows.body.mass(0.0)["volume"], vt, 1e-12 * vt, "rows flat")
	# One bend's own allowance wins; the other three keep the K-factor.
	var bend = tray.sheet_info(inside).bends[0]
	var over := tray.flat_pattern_with(inside, rule, null, [[bend.a_face, "allowance", 3.0]])
	ok(over != null, Cadaclysm.last_error())
	var widths := []
	for b in over.bends:
		widths.append(b.allowance)
	widths.sort()
	eq(widths.size(), 4)
	var wants := [k_allowance, k_allowance, k_allowance, 3.0]
	for i in 4:
		near(widths[i], wants[i], 1e-9, "override %d" % i)
	# Refusals.
	refuses_as(func(): return CadaclysmBendTable.create("thickness,radius,angle\n1,1,1\n"), "bend_table_kind: ")
	refuses_as(func(): return table.lookup(2, 1, PI / 2), "bend_table_lookup: ")
	eq(table.lookup(2, 1, PI / 2).size(), 0)
	refuses_as(func(): return tray.flat_pattern_with(inside, rule, null, [[bend.a_face, "allowance", 0.5]]), "flat_pattern_with: ")
	refuses_as(func(): return tray.flat_pattern_with(inside, rule, null, [[bend.a_face, "sideways", 1.0]]), "flat_pattern_with: override 0's kind")
	# Gauges: built in, and from CSV.
	var steel := CadaclysmGaugeTable.create("steel")
	ok(steel != null, Cadaclysm.last_error())
	eq(steel.names.size(), 28)
	eq(steel.names[13], "16")
	var sixteen := steel.rule("16ga")
	ok(sixteen != null, Cadaclysm.last_error())
	eq(sixteen.thickness, 0.0598 * 25.4)
	eq(sixteen.bend_radius, 0.0598 * 25.4)
	eq(sixteen.k_factor, 0.44)
	var brass := CadaclysmGaugeTable.create("gauge,thickness,k_factor\nA,2,0.4\n")
	ok(brass != null, Cadaclysm.last_error())
	eq(brass.names, PackedStringArray(["A"]))
	var a := brass.rule("A")
	eq(a.thickness, 2.0)
	eq(a.bend_radius, 2.0)
	eq(a.k_factor, 0.4)
	refuses_as(func(): return steel.rule("99"), "gauge_rule: ")
	refuses_as(func(): return CadaclysmGaugeTable.create("unobtainium"), "gauge_count: ")
	eq(CadaclysmSheetRule.gauge("aluminium", "10").thickness, 0.1019 * 25.4)

# ---- the NURBS toolbox: knots in and out, compatible / reparametrised / uniform / non-rational
# forms, Greville points, periodic and mean curves, directions, conics; a surface's net readers,
# elevation, knots, extension, second derivatives, curvature and the Hermite surface. Every pin a
# closed form worked by hand (the C test's own numbers), read through the doubles.

func nt_curve(points: Array, degree: int, weights := [], knots := []) -> CadaclysmNurbsCurve:
	return CadaclysmNurbsCurve.create(points, degree, PackedFloat64Array(weights), PackedFloat64Array(knots))

# A quarter of the circle of radius `r` in the xy plane, an exact rational quadratic on [0, 1].
func nt_quarter(r := 2.0) -> CadaclysmNurbsCurve:
	return nt_curve([[r, 0.0, 0.0], [r, r, 0.0], [0.0, r, 0.0]], 2, [1.0, sqrt(2.0) / 2.0, 1.0])

func nt_point(flat: PackedFloat64Array, i: int) -> Array:
	return [flat[3 * i], flat[3 * i + 1], flat[3 * i + 2]]

func nt_dist(a, b) -> float:
	return sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)

# The largest gap between `a` and `b` at 21 parameters of `a`'s domain.
func nt_gap(a: CadaclysmNurbsCurve, b: CadaclysmNurbsCurve) -> float:
	var d := a.domain
	var worst := 0.0
	for i in 21:
		var t: float = d[0] + (d[1] - d[0]) * i / 20.0
		worst = maxf(worst, nt_dist(a.point(t), b.point(t)))
	return worst

func test_nurbs_toolbox_knots_go_in_and_come_out_of_an_arc():
	var q := nt_quarter()
	var k := q.insert_knot(0.5)
	if not ok(k is CadaclysmNurbsCurve, Cadaclysm.last_error()):
		return
	# Boehm at 1/2 on the arc of radius 2: (2, 2√2 - 2, 0) with weight (2 + √2) / 4.
	ok(all_near(k.knots, [0.0, 0.0, 0.0, 0.5, 1.0, 1.0, 1.0], 0.0), str(k.knots))
	ok(nt_dist(nt_point(k.control_points, 1), [2.0, 2.0 * sqrt(2.0) - 2.0, 0.0]) < 1e-14, str(k.control_points))
	near(k.weights[1], (2.0 + sqrt(2.0)) / 4.0, 1e-14)
	ok(nt_gap(q, k) < 1e-14, "the inserted knot keeps the curve")
	var back = k.remove_knot(0.5, 1, 1e-9)
	if not ok(back is Array, Cadaclysm.last_error()):
		return
	eq(back[1], 1)
	ok(nt_dist(nt_point(back[0].control_points, 1), [2.0, 2.0, 0.0]) < 1e-12, str(back[0].control_points))
	near(back[0].weights[1], sqrt(2.0) / 2.0, 1e-12)
	# A corner holds its knot.
	var kept = nt_curve([[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [1.0, 1.0, 0.0]], 1).remove_knot(0.5, 1, 1e-6)
	eq(kept[1], 0)
	eq(kept[0].control_points.size(), 9)
	var r := q.refine_knots(PackedFloat64Array([0.25, 0.5, 0.75]))
	ok(all_near(r.knots, [0.0, 0.0, 0.0, 0.25, 0.5, 0.75, 1.0, 1.0, 1.0], 0.0), str(r.knots))
	ok(nt_gap(q, r) < 1e-14)
	eq(q.insert_knot(0.5, 3), null)
	ok(Cadaclysm.last_error().begins_with("nurbs_curve_knot_inserted: "), Cadaclysm.last_error())
	eq(q.remove_knot(0.3), null)
	ok(Cadaclysm.last_error().begins_with("nurbs_curve_knot_removed: "), Cadaclysm.last_error())

func test_nurbs_toolbox_curves_are_made_compatible_reparametrised_and_respaced():
	var q := nt_quarter()
	var re := q.reparametrize(10, 20)
	ok(all_near(re.domain, [10.0, 20.0], 0.0), str(re.domain))
	ok(nt_dist(re.point(15), q.point(0.5)) < 1e-14)
	eq(q.reparametrize(1, 1), null)
	ok(Cadaclysm.last_error().begins_with("nurbs_curve_reparametrized: "), Cadaclysm.last_error())
	# Weights dropped: the arc's middle point moves from (√2, √2) to the parabola's (3/2, 3/2).
	var flat := q.non_rational()
	ok(not flat.is_rational)
	ok(all_near(flat.point(0.5), [1.5, 1.5, 0.0], 1e-15), str(flat.point(0.5)))
	var line := nt_curve([[0.0, 0.0, 1.0], [4.0, 0.0, 1.0]], 1, [], [3.0, 3.0, 5.0, 5.0])
	var both := CadaclysmNurbsCurve.make_compatible([q, line])
	if not eq(both.size(), 2, Cadaclysm.last_error()):
		return
	for c in both:
		eq(c.degree, 2)
		ok(all_near(c.domain, [0.0, 1.0], 0.0), str(c.domain))
	ok(all_near(both[0].knots, both[1].knots, 0.0), "%s vs %s" % [both[0].knots, both[1].knots])
	ok(nt_gap(q, both[0]) < 1e-14)
	ok(nt_dist(both[1].point(0.25), line.point(3.5)) < 1e-14)
	eq(CadaclysmNurbsCurve.make_compatible([]).size(), 0)
	ok(Cadaclysm.last_error().begins_with("nurbs_curve_compatible: "), Cadaclysm.last_error())
	# A cubic with knots bunched at the ends: uniform puts them at the thirds, the net kept.
	var zigzag := []
	for i in 6:
		zigzag.append([float(i), float(i % 2), 0.0])
	var bunched := nt_curve(zigzag, 3, [], [0.0, 0.0, 0.0, 0.0, 0.1, 0.9, 1.0, 1.0, 1.0, 1.0])
	var u := bunched.make_uniform()
	ok(all_near(u.knots, [0.0, 0.0, 0.0, 0.0, 1.0 / 3.0, 2.0 / 3.0, 1.0, 1.0, 1.0, 1.0], 0.0), str(u.knots))
	ok(all_near(u.control_points, bunched.control_points, 0.0))

func test_nurbs_toolbox_greville_points_and_a_periodic_curve():
	var net := []
	for i in 6:
		net.append([float(i), float(i * i), 0.0])
	var c := nt_curve(net, 3, [], [0.0, 0.0, 0.0, 0.0, 1.0, 2.0, 3.0, 3.0, 3.0, 3.0])
	# The means of three knots after each first: 0, 1/3, 1, 2, 8/3, 3.
	var g := c.greville_parameters()
	ok(all_near(g, [0.0, 1.0 / 3.0, 1.0, 2.0, 8.0 / 3.0, 3.0], 1e-15), str(g))
	var gp := c.greville_points()
	eq(gp.size(), 18)
	for i in 6:
		ok(nt_dist(nt_point(gp, i), c.point(g[i])) < 1e-15, "greville point %d" % i)
	# The unit square's corners as a cubic, wrapped: 7 points on [0, 4], and at a knot a uniform
	# cubic is (P0 + 4 P1 + P2) / 6 = (5/6, 1/6).
	var square := nt_curve([[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [1.0, 1.0, 0.0], [0.0, 1.0, 0.0]], 3)
	var wrapped := square.periodic(false)
	if not ok(wrapped is CadaclysmNurbsCurve, Cadaclysm.last_error()):
		return
	eq(wrapped.control_points.size(), 21)
	ok(all_near(wrapped.domain, [0.0, 4.0], 0.0), str(wrapped.domain))
	ok(all_near(wrapped.point(0), [5.0 / 6.0, 1.0 / 6.0, 0.0], 1e-15), str(wrapped.point(0)))
	ok(wrapped.is_closed)
	var smooth := square.periodic()
	ok(all_near(smooth.domain, [0.0, 1.0], 0.0), str(smooth.domain))
	var short := nt_curve([[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [1.0, 1.0, 0.0], [0.0, 0.0, 0.0]], 3)
	eq(short.periodic(false), null)
	ok(Cadaclysm.last_error().begins_with("nurbs_curve_periodic: "), Cadaclysm.last_error())

func test_nurbs_toolbox_directions_a_mean_and_conics():
	var a := nt_curve([[0.0, 0.0, 0.0], [10.0, 0.0, 0.0]], 1)
	var b := nt_curve([[0.0, 1.0, 0.0], [10.0, 1.0, 0.0]], 1)
	var back := b.reverse()
	eq(a.directions_match(b), true)
	eq(a.directions_match(back), false)
	eq(Cadaclysm.last_error(), "", "a mismatch is no refusal")
	ok(all_near(back.lined_up_with(a).point(0), [0.0, 1.0, 0.0], 1e-15), str(back.lined_up_with(a).point(0)))
	# Arcs of radius 2 and 4 about one centre, the second run backwards: the mean is radius 3.
	var q := nt_quarter()
	var m := q.mean(nt_quarter(4.0).reverse())
	if not ok(m is CadaclysmNurbsCurve, Cadaclysm.last_error()):
		return
	var d := m.domain
	for i in 41:
		var p := m.point(d[0] + (d[1] - d[0]) * i / 40.0)
		near(nt_dist(p, [0.0, 0.0, 0.0]), 3.0, 1e-12, str(p))
	# Conics from their points: the arc, raised, stretched, a middle weight 2 (w1² / (w0 w2) > 1),
	# its parabola, and a line.
	eq(q.conic_type(1e-6), "circle")
	eq(q.elevate(3).conic_type(1e-6), "circle")
	eq(nt_curve([[4.0, 0.0, 0.0], [4.0, 2.0, 0.0], [0.0, 2.0, 0.0]], 2, [1.0, sqrt(2.0) / 2.0, 1.0]).conic_type(1e-6), "ellipse")
	eq(nt_curve([[2.0, 0.0, 0.0], [2.0, 2.0, 0.0], [0.0, 2.0, 0.0]], 2, [1.0, 2.0, 1.0]).conic_type(1e-6), "hyperbola")
	eq(q.non_rational().conic_type(1e-6), "parabola")
	eq(a.conic_type(1e-6), null)
	eq(Cadaclysm.last_error(), "", "no conic is no refusal")
	eq(q.conic_type(-1.0), null)
	ok(Cadaclysm.last_error().begins_with("nurbs_curve_conic_type: "), Cadaclysm.last_error())

# (u, v, u²v + u v³) and its Su, Sv, Suv: cubic each way, so its Hermite surface is exact.
func nt_poly(u: float, v: float) -> Array:
	return [[u, v, u * u * v + u * v * v * v], [1.0, 0.0, 2.0 * u * v + v * v * v], [0.0, 1.0, u * u + 3.0 * u * v * v], [0.0, 0.0, 2.0 * u + 3.0 * v * v]]

func nt_hermite() -> CadaclysmNurbsSurface:
	var lists := [[], [], [], []]
	for u in [0.0, 0.5, 2.0]:
		for v in [0.0, 1.0, 1.5]:
			var f := nt_poly(u, v)
			for k in 4:
				lists[k].append(f[k])
	return CadaclysmNurbsSurface.hermite(PackedFloat64Array([0.0, 0.5, 2.0]), PackedFloat64Array([0.0, 1.0, 1.5]), lists[0], lists[1], lists[2], lists[3])

func test_nurbs_toolbox_a_hermite_surface_is_its_bicubic_and_reads_back():
	var s := nt_hermite()
	if not ok(s is CadaclysmNurbsSurface, Cadaclysm.last_error()):
		return
	eq(s.counts(), Vector2i(6, 6))
	ok(all_near(s.knots("u"), [0.0, 0.0, 0.0, 0.0, 0.5, 0.5, 2.0, 2.0, 2.0, 2.0], 0.0), str(s.knots("u")))
	ok(all_near(s.knots("v"), [0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.5, 1.5, 1.5, 1.5], 0.0), str(s.knots("v")))
	var xyz := s.control_points()
	eq(xyz.size(), 108)
	# Corner (0, 0), its v neighbour (0, 1/3, 0), and its u neighbour a third of the first u span along Su.
	ok(all_near(xyz.slice(0, 6), [0.0, 0.0, 0.0, 0.0, 1.0 / 3.0, 0.0], 0.0), str(xyz.slice(0, 6)))
	ok(nt_dist(nt_point(xyz, 6), [0.5 / 3.0, 0.0, 0.0]) < 1e-15, str(nt_point(xyz, 6)))
	var w := s.weights()
	eq(w.size(), 36)
	ok(w.count(1.0) == 36, str(w))
	var u := 1.3
	var v := 0.7
	ok(nt_dist(s.raw_point_at(u, v), nt_poly(u, v)[0]) < 1e-13, str(s.raw_point_at(u, v)))
	var d := s.second_derivatives(u, v)
	if not eq(d.size(), 6, Cadaclysm.last_error()):
		return
	var want := [nt_poly(u, v)[0], nt_poly(u, v)[1], nt_poly(u, v)[2], [0.0, 0.0, 2.0 * v], [0.0, 0.0, 2.0 * u + 3.0 * v * v], [0.0, 0.0, 6.0 * u * v]]
	for k in 6:
		ok(nt_dist(d[k], want[k]) < 1e-12, "derivative %d: %s" % [k, d[k]])
	eq(s.second_derivatives(3.0, 0.5).size(), 0)
	ok(Cadaclysm.last_error().begins_with("nurbs_surface_second_derivatives: "), Cadaclysm.last_error())
	eq(s.knots("w").size(), 0)
	ok(Cadaclysm.last_error() != "", "a direction neither u nor v is refused")
	eq(CadaclysmNurbsSurface.hermite(PackedFloat64Array([1.0, 0.0]), PackedFloat64Array([0.0, 1.0]), [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]], [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]], [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]], [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]]), null)
	ok(Cadaclysm.last_error().begins_with("nurbs_surface_hermite: "), Cadaclysm.last_error())

# The largest gap between two surfaces over an 11 x 11 grid of `a`'s domain.
func nt_surface_gap(a: CadaclysmNurbsSurface, b: CadaclysmNurbsSurface) -> float:
	var d := a.domain()
	var worst := 0.0
	for i in 11:
		for j in 11:
			var u: float = d[0] + (d[1] - d[0]) * i / 10.0
			var v: float = d[2] + (d[3] - d[2]) * j / 10.0
			worst = maxf(worst, nt_dist(a.raw_point_at(u, v), b.raw_point_at(u, v)))
	return worst

func test_nurbs_toolbox_surface_knots_degrees_and_extension_keep_the_surface():
	var s := nt_hermite()
	var e := s.elevate("u")
	if not ok(e is CadaclysmNurbsSurface, Cadaclysm.last_error()):
		return
	eq([e.degree_u(), e.degree_v()], [4, 3])
	ok(nt_surface_gap(s, e) < 1e-13)
	var k := s.insert_knot("u", 1.0)
	eq(k.counts(), Vector2i(7, 6))
	ok(all_near(k.knots("u"), [0.0, 0.0, 0.0, 0.0, 0.5, 0.5, 1.0, 2.0, 2.0, 2.0, 2.0], 0.0), str(k.knots("u")))
	ok(nt_surface_gap(s, k) < 1e-13)
	var r := s.refine_knots("v", PackedFloat64Array([0.25, 1.25]))
	eq(r.counts(), Vector2i(6, 8))
	ok(nt_surface_gap(s, r) < 1e-13)
	var back = k.remove_knot("u", 1.0, 1, 1e-9)
	if not ok(back is Array, Cadaclysm.last_error()):
		return
	eq([back[1], back[0].counts()], [1, Vector2i(6, 6)])
	ok(nt_surface_gap(s, back[0]) < 1e-12)
	eq(k.remove_knot("u", 1.0)[1], 1, "the effective tolerance")
	# Extended 0.5 past the u end: every old (u, v) keeps its point, the u domain grows.
	var x := s.extend("u_end", 0.5)
	var d := x.domain()
	ok(d[1] > 2.0 and d[0] == 0.0 and d[2] == 0.0 and d[3] == 1.5, str(d))
	ok(nt_dist(x.raw_point_at(1.3, 0.7), s.raw_point_at(1.3, 0.7)) < 1e-12)
	ok(nt_surface_gap(s, x) < 1e-12)
	eq(s.insert_knot("u", 0.5, 2), null)
	ok(Cadaclysm.last_error().begins_with("nurbs_surface_knot_inserted: "), Cadaclysm.last_error())
	eq(s.extend("w_end", 0.5), null)
	ok(Cadaclysm.last_error() != "", "a side not among the four is refused")
	eq(s.extend("u_start", -1.0), null)
	ok(Cadaclysm.last_error().begins_with("nurbs_surface_extended: "), Cadaclysm.last_error())
	eq(s.remove_knot("u", 1.0, 1, 1e-9), null, "1.0 is no knot of s")
	ok(Cadaclysm.last_error().begins_with("nurbs_surface_knot_removed: "), Cadaclysm.last_error())

func test_nurbs_toolbox_a_cylinder_bends_one_way():
	# A quarter cylinder of radius 2 along z: the arc in u, a line of length 5 in v.
	var h := sqrt(2.0) / 2.0
	var s := CadaclysmNurbsSurface.create([[2.0, 0.0, 0.0], [2.0, 0.0, 5.0], [2.0, 2.0, 0.0], [2.0, 2.0, 5.0], [0.0, 2.0, 0.0], [0.0, 2.0, 5.0]],
		Vector2i(3, 2), 2, 1, PackedFloat64Array([1.0, 1.0, h, h, 1.0, 1.0]))
	if not ok(s is CadaclysmNurbsSurface, Cadaclysm.last_error()):
		return
	var c := s.curvature(0.5, 0.3)
	if not ok(c is CadaclysmSurfaceCurvature, Cadaclysm.last_error()):
		return
	# Su x Sv points out of the cylinder, which bends away from it: k2 = -1/2 round, k1 = 0 along.
	near(c.k1, 0.0, 1e-12, str(c))
	near(c.k2, -0.5, 1e-12, str(c))
	near(c.gaussian, 0.0, 1e-12, str(c))
	near(c.mean, -0.25, 1e-12, str(c))
	ok(all_near(c.normal, [h, h, 0.0], 1e-12), str(c.normal))
	ok(minf(nt_dist(c.dir1, [0.0, 0.0, 1.0]), nt_dist(c.dir1, [0.0, 0.0, -1.0])) < 1e-12, str(c.dir1))
	ok(minf(nt_dist(c.dir2, [-h, h, 0.0]), nt_dist(c.dir2, [h, -h, 0.0])) < 1e-12, str(c.dir2))
	eq(s.curvature(2.0, 0.3), null)
	ok(Cadaclysm.last_error().begins_with("nurbs_surface_curvature: "), Cadaclysm.last_error())

# ---- space morphs, at parity with the Python reference's test_morph_*, trimmed to what proves
# the marshalling.

func morph_near3(a, b, tolerance: float) -> bool:
	return a.size() == 3 and all_near(a, b, tolerance)

func test_morph_twist_turns_points_by_the_closed_form():
	var m := CadaclysmMorph.twist([0, 0, 0], [0, 0, 10], PI / 2)
	if not ok(m != null, Cadaclysm.last_error()):
		return
	eq(m.kind, "twist")
	var a := PI / 4
	ok(morph_near3(m.point([1, 0, 5]), [cos(a), sin(a), 5.0], 1e-14), str(m.point([1, 0, 5])))
	ok(morph_near3(m.point([1, 1, 10]), [-1.0, 1.0, 10.0], 1e-14), str(m.point([1, 1, 10])))
	eq(m.points([[2, 0, -1]]), PackedFloat64Array([2, 0, -1]), "below the start stays")
	var endless := CadaclysmMorph.twist([0, 0, 0], [0, 0, 1], 0.5, true)
	ok(morph_near3(endless.point([1, 0, 3]), [cos(1.5), sin(1.5), 3.0], 1e-12), "infinite")
	eq(str(m), "Morph(twist)")

func test_morph_every_kind():
	var line := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 0, 0]], 1)
	var other := CadaclysmNurbsCurve.create([[0, 0, 0], [0, 2, 0]], 1)
	var s0 := CadaclysmNurbsSurface.create([[0, 0, 0], [0, 1, 0], [1, 0, 0], [1, 1, 0]], Vector2i(2, 2), 1, 1)
	var s1 := CadaclysmNurbsSurface.create([[0, 0, 1], [0, 1, 1], [1, 0, 1], [1, 1, 1]], Vector2i(2, 2), 1, 1)
	var made := [
		["bend", CadaclysmMorph.bend([0, 0, 0], [0, 0, 1], [1, 0, 0], 0.5)],
		["taper", CadaclysmMorph.taper([0, 0, 0], [0, 0, 1], 1, 2)],
		["stretch", CadaclysmMorph.stretch([0, 0, 0], [0, 0, 1], 2)],
		["flow", CadaclysmMorph.flow(line, other)],
		["splop", CadaclysmMorph.splop(XY, s1, 0.5, 0.5)],
		["sporph", CadaclysmMorph.sporph(s0, s1)],
		["maelstrom", CadaclysmMorph.maelstrom(XY, 1, 2, 1)],
	]
	for row in made:
		if not ok(row[1] != null, "%s: %s" % [row[0], Cadaclysm.last_error()]):
			continue
		eq(row[1].kind, row[0])
		eq(row[1].with_options(1e-3, true).kind, row[0])
	ok(morph_near3(made[5][1].point([0.25, 0.5, 0.1]), [0.25, 0.5, 1.1], 1e-9), "sporph")

func test_morph_bent_rod_keeps_its_length():
	var bend := CadaclysmMorph.bend([0, 0, 0], [10, 0, 0], [0, 1, 0], PI / 2).with_options(1e-6)
	var rod := bend.curve(CadaclysmNurbsCurve.create([[0, 0, 0], [10, 0, 0]], 1))
	if not ok(rod != null, Cadaclysm.last_error()):
		return
	ok(rod.fit_error != null and rod.fit_error > 0 and rod.fit_error <= 1e-6, "fit_error %s" % rod.fit_error)
	var r := 10.0 / (PI / 2)
	ok(morph_near3(rod.point(1.0), [r, r, 0.0], 1e-12), str(rod.point(1.0)))

func test_morph_stretched_box_is_exact():
	var stretch := CadaclysmMorph.stretch([0, 0, -5], [0, 0, 5], 20)
	var box := stretch.solid(CadaclysmSolid.cuboid(2, 2, 2))
	if not ok(box != null, Cadaclysm.last_error()):
		return
	eq(box.fit_error, 0.0)
	near(box.mass()["volume"], 16.0, 1e-9, "volume")
	eq(CadaclysmSolid.cuboid(1, 1, 1).fit_error, null)

func test_morph_mesh_is_refined_unless_quick():
	var positions := [[-1, 0, 0], [1, 0, 0], [1, 0, 10], [-1, 0, 10]]
	var triangles := PackedInt32Array([0, 1, 2, 0, 2, 3])
	var twist := CadaclysmMorph.twist([0, 0, 0], [0, 0, 10], PI)
	var quick = twist.with_options(0.01, true).mesh(positions, triangles)
	if not ok(quick is Dictionary, Cadaclysm.last_error()):
		return
	eq(quick["triangles"], triangles, "the quick mesh keeps its triangles")
	var p: PackedFloat64Array = quick["positions"]
	ok(all_near(p.slice(6, 9), [-1.0, 0.0, 10.0], 1e-12), str(p))
	var fine = twist.with_options(0.01).mesh(positions, triangles)
	var tri: PackedInt32Array = fine["triangles"]
	ok(tri.size() / 3 > 100, "refined to %d triangles" % (tri.size() / 3))
	var vertices: int = fine["positions"].size() / 3
	for i in tri:
		ok(i < vertices, "an index inside the vertices")

func test_morph_refusals_name_the_call():
	refuses(func(): return CadaclysmMorph.twist([0, 0, 0], [0, 0, 0], 1), "morph_twist: the axis start and end are the same point")
	eq(CadaclysmMorph.twist([0, 0, 0], [0, 0, 0], 1), null, "a refused morph is null")
	refuses(func(): return CadaclysmMorph.stretch([0, 0, 0], [1, 0, 0], -1), "morph_stretch: the new length must be positive")
	var m := CadaclysmMorph.twist([0, 0, 0], [0, 0, 1], 1)
	refuses(func(): return m.with_options(-1), "morph_with_options: the tolerance must be 0")
	refuses(func(): return m.mesh([[0, 0, 0]], PackedInt32Array([0, 1, 2])), "morph_mesh: a triangle index is past")
	m.close()
	m.close()
	eq(m.closed, true)
	refuses(func(): return m.kind, "morph: closed")

# Frames and weldments: the section table, a table-top frame, its cut list, joints and welds,
# with the hand-computed figures every wrapper pins.

# EN 10219's area of a hollow section h x b x t (outer corner 2t, inner t).
func hollow_area(h: float, b: float, t: float) -> float:
	return 2 * t * (h + b - 2 * t) - (4 - PI) * ((2 * t) * (2 * t) - t * t)

# An 800 x 500 table top of SHS 40x40x3, mitred, and an RHS 40x20x2 stretcher across the
# middle, its ends inside the long rails' lines (T joints).
func top_frame() -> CadaclysmWeldment:
	var w := CadaclysmWeldment.create()
	eq(w.add(CadaclysmProfile.section("SHS 40x40x3"), [[[0, 0, 0], [800, 0, 0]], [[800, 0, 0], [800, 500, 0]],
		[[800, 500, 0], [0, 500, 0]], [[0, 500, 0], [0, 0, 0]]]), 0)
	eq(w.add(CadaclysmProfile.section("RHS 40x20x2"), [[Vector3(400, 0, 0), Vector3(400, 500, 0)]]), 4)
	return w

func test_weldment_the_section_table_draws_its_sections():
	var names := CadaclysmBlacksmith.section_names()
	ok(names.size() > 40 and names.has("SHS 40x40x3") and names.has("IPE 100"), str(names.size()))
	var s := CadaclysmBlacksmith.section("shs40x40x3")
	eq(s.kind, "square_tube")
	eq(s.h, 40.0)
	eq(s.b, 40.0)
	eq(s.t, 3.0)
	eq(s.r1, 6.0)
	var area: float = CadaclysmProfile.section("SHS 40x40x3").area_properties().area
	near(area, hollow_area(40, 40, 3), 1e-9 * area, "SHS 40x40x3 area")
	var custom := CadaclysmProfile.section_custom("square_tube", 40, 40, 3, 0, 6, 3)
	near(custom.area_properties().area, area, 1e-9 * area, "custom area")
	refuses(func(): return CadaclysmBlacksmith.section("SHS 1x1x1"), "section_dimensions: ")
	ok(Cadaclysm.last_error().begins_with("section_dimensions: "), Cadaclysm.last_error())
	eq(CadaclysmBlacksmith.section("SHS 1x1x1"), null)
	refuses(func(): return CadaclysmProfile.section("nothing"), "section_profile: ")
	refuses(func(): return CadaclysmProfile.section_custom("tube", 1, 1, 0.1), "kind")

func test_weldment_a_table_top_frame_matches_a_hand_calculation():
	var w := top_frame()
	var m := w.members()
	eq(w.member_count(), 5)
	eq(m.size(), 5)
	var spans := [800, 500, 800, 500]
	for i in 4:
		near(m[i].length, spans[i] + 40, 1e-9, "member %d length" % i)
		near(m[i].angles[0], PI / 4, 1e-12, "member %d angle start" % i)
		near(m[i].angles[1], PI / 4, 1e-12, "member %d angle end" % i)
		eq(m[i].rests_on, [null, null], "member %d rests" % i)
		eq(m[i].group, 0)
		var want: float = hollow_area(40, 40, 3) * spans[i]
		near(w.member(i).mass()["volume"], want, 1e-7 * want, "member %d volume" % i)
	var s: CadaclysmMember = m[4]
	near(s.length, 460, 1e-9, "stretcher length")
	eq(s.angles, PackedFloat64Array([0.0, 0.0]))
	eq(s.rests_on, [0, 2])
	eq(s.group, 1)
	eq(s.start, PackedFloat64Array([400.0, 0.0, 0.0]))
	eq(s.end, PackedFloat64Array([400.0, 500.0, 0.0]))
	ok(all_near(s.frame.raw.slice(9, 12), [0, 1, 0], 1e-12), "z along the member: %s" % s.frame.raw)
	ok(all_near(s.frame.raw.slice(6, 9), [0, 0, 1], 1e-12), "y up: %s" % s.frame.raw)
	var want4 := hollow_area(40, 20, 2) * 460
	near(w.member(4).mass()["volume"], want4, 1e-7 * want4, "stretcher volume")
	eq(w.info(4).rests_on, [0, 2])

	# The cut list: two long rails, two short ones, the stretcher.
	var solids := w.solids()
	eq(solids.size(), 5)
	var cl := CadaclysmBlacksmith.cut_list(solids, PackedStringArray(["rail", "rail", "rail", "rail", "stretcher"]))
	eq(cl.groups.size(), 3)
	var by := {}
	for g in cl.groups:
		by[str(Array(g.bodies))] = g
	eq(by.keys().size(), 3)
	ok(by.has("[0, 2]") and by.has("[1, 3]") and by.has("[4]"), str(by.keys()))
	if by.has("[0, 2]") and by.has("[1, 3]") and by.has("[4]"):
		near(by["[0, 2]"].length, 840, 1e-6, "long rails")
		near(by["[1, 3]"].length, 540, 1e-6, "short rails")
		near(by["[0, 2]"].angles[0], PI / 4, 1e-9, "long rails' low angle")
		near(by["[0, 2]"].angles[1], PI / 4, 1e-9, "long rails' high angle")
		near(by["[4]"].length, 460, 1e-6, "stretcher")
		ok(all_near(by["[4]"].angles, [0, 0], 1e-9), str(by["[4]"].angles))
		eq(by["[4]"].tag, "stretcher")
		eq(by["[1, 3]"].tag, "rail")
		var v4 := hollow_area(40, 20, 2) * 460
		near(by["[4]"].volume, v4, 1e-7 * v4, "stretcher volume")
	var lines := cl.csv.strip_edges().split("\n")
	eq(lines[0].strip_edges(), "item,quantity,tag,length,angle1,angle2,volume,bodies")
	eq(lines.size(), 4)
	refuses(func(): return CadaclysmBlacksmith.cut_list(solids, PackedStringArray(["a"])), "tags")
	eq(CadaclysmBlacksmith.cut_list(solids, PackedStringArray(["a"])), null)
	var untagged := CadaclysmBlacksmith.cut_list(solids)
	eq(untagged.groups.size(), 3)

	# Body matching: the far long rail is the near one turned half round.
	var f = solids[0].coincidence_transform(solids[2])
	ok(f is CadaclysmFrame, "rail 0 onto rail 2: %s" % f)
	if f is CadaclysmFrame:
		var r: PackedFloat64Array = f.raw
		var c: PackedFloat64Array = solids[0].mass()["centroid"]
		var want: PackedFloat64Array = solids[2].mass()["centroid"]
		var moved := []
		for k in 3:
			moved.append(r[k] + r[3 + k] * c[0] + r[6 + k] * c[1] + r[9 + k] * c[2])
		ok(want[1] > 500 and all_near(moved, want, 1e-6), "%s onto %s" % [moved, want])
	eq(solids[0].coincidence_transform(solids[1]), null)

func test_weldment_a_frames_joints_caps_gussets_and_welds():
	var w := top_frame()
	# The stretcher's end weld on rail 0: round the RHS 40x20x2 outline (corner radius 4).
	var straight := 2.0 * (40 - 8) + 2.0 * (20 - 8)
	var weld: Dictionary = w.weld(0, 4, 3)
	near(weld["length"], straight + 2 * PI * 4, 1e-9 * 113.1, "weld length")
	var bead_volume := 4.5 * (straight + 2 * PI * 5)
	near(weld["bead"].mass()["volume"], bead_volume, 1e-6 * bead_volume, "bead volume")
	refuses(func(): return w.weld(1, 4, 3), "weldment_weld: ")
	ok(Cadaclysm.last_error().begins_with("weldment_weld: "), Cadaclysm.last_error())
	eq(w.weld(1, 4, 3), null)
	# A gusset in the corner of rail 0 and the stretcher.
	var g := w.gusset(0, 4, 100, 100, 4, 10)
	var gv := (100.0 * 100 / 2 - 10.0 * 10 / 2) * 4
	near(g.mass()["volume"], gv, 1e-9 * gv, "gusset volume")
	# Butt the first corner: rail 0 runs through to rail 3's far face, rail 3 stops on it.
	eq(w.trim(0, 3, "butt"), true)
	var m := w.members()
	near(m[0].length, 840, 1e-9, "rail 0 through")
	eq(m[0].angles[0], 0.0)
	eq(m[3].rests_on[1], 0)
	near(m[3].length, 500, 1e-9, "rail 3 stops on rail 0")
	# A square end takes an end cap; a mitred one does not.
	eq(w.trim(1, 2, "square"), true)
	var cap := w.end_cap(1, 1, 5)
	var cv := 5 * (40.0 * 40 - (4 - PI) * 36)
	near(cap.mass()["volume"], cv, 1e-7 * cv, "cap volume")
	refuses(func(): return w.end_cap(2, 1, 5), "weldment_end_cap: ")
	refuses(func(): return w.trim(0, 0, "butt"), "weldment_trim: ")
	refuses(func(): return w.trim(0, 1, "weld"), "kind")
	refuses(func(): return w.member(9), "weldment_member: ")
	refuses(func(): return w.add(CadaclysmProfile.section("SHS 20x20x2"), [[[0, 0, 0], [0, 0, 0]]]), "weldment_add: ")
	eq(w.add(CadaclysmProfile.section("SHS 20x20x2"), [[[0, 0, 0], [0, 0, 0]]]), -1)
	refuses(func(): return w.add(CadaclysmProfile.section("SHS 20x20x2"), [[[0, 0, 0], [0, 0, 100]]], "middle"), "anchor")
	refuses(func(): return w.add(CadaclysmProfile.section("SHS 20x20x2"), [[[0, 0, 0], [0, 0, 100]]], "centre", PackedFloat64Array(), 0.0, false, PackedFloat64Array(), "round"), "corner")
	# A column with every argument spelled out: anchored at its bottom-left, offset, its y towards +X.
	var at := w.add(CadaclysmProfile.section("SHS 20x20x2"), [[[0, 0, 0], [0, 0, 300]]], "bottom_left",
		PackedFloat64Array([1, 2]), 0.0, false, PackedFloat64Array([1, 0, 0]), "butt")
	eq(at, 5)
	eq(w.member_count(), 6)
	eq(w.info(5).group, 2)
	w.close()
	refuses(func(): return w.member_count(), "weldment: closed")

func test_weldment_a_weld_bead_runs_along_a_concave_edge():
	var plate := CadaclysmSolid.extrude(CadaclysmProfile.rect(100, 100), XY, 10)
	var block := CadaclysmSolid.extrude(CadaclysmProfile.rect(20, 20), [0, 0, 10, 1, 0, 0, 0, 1, 0, 0, 0, 1], 20)
	var body := plate.join(block)
	var concave := []
	var convexity: Array = body.edges_convexity()
	for e in convexity.size():
		if convexity[e] == "concave":
			concave.append(e)
	eq(concave.size(), 4)
	var weld: Dictionary = body.weld_bead(concave[0], 4)
	near(weld["length"], 20, 20e-9, "bead length")
	near(weld["bead"].mass()["volume"], 160, 160e-6, "bead volume")
	refuses(func(): return plate.weld_bead(0, 4), "weld_bead: ")
	eq(plate.weld_bead(0, 4), null)

# Mechanisms plus: a pin-slot pair, joint inference, exploded views, with the hand-computed
# figures every wrapper pins.

func mech_at(x: float, y: float, z: float) -> Array:
	return [x, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1]

func test_mechanisms_plus_a_pin_slot_pair_slides_along_x_then_turns_about_z():
	var cube := CadaclysmSolid.cuboid(1, 1, 1)
	var a := CadaclysmAssembly.create("arm")
	eq(a.place(cube, mech_at(0, 0, 0), "g"), "g")
	eq(a.place(cube, mech_at(2, 0, 0), "m"), "m")
	ok(a.link("ground", PackedStringArray(["g"])))
	ok(a.link("moving", PackedStringArray(["m"])))
	ok(a.joint("j", "ground", "moving"))
	ok(a.pair("j", "pin_slot", mech_at(0, 0, 0), null, [[-10.0, 10.0], [null, null]], NAN), Cadaclysm.last_error())
	ok(a.pose({"j": [5.0, PI / 2]}) is CadaclysmAssembly, Cadaclysm.last_error())
	eq(refuses(func(): return a.pose({"j": [11.0, 0.0]}), "posed: "), "posed: value 0 of joint 'j' is 11, outside its range")

func test_mechanisms_plus_a_shaft_in_a_plate_infers_a_cylindrical_joint_and_applies_it():
	var plate := CadaclysmSolid.cuboid(40, 40, 10).translate(0, 0, 5)
	var holed := plate.cut(CadaclysmSolid.cylinder(5, 30).translate(0, 0, -10))
	var shaft := CadaclysmSolid.cylinder(5, 30)
	var below := PackedFloat64Array(mech_at(0, 0, -10))
	var found := CadaclysmBlacksmith.infer_joints(shaft, holed, below)
	var kinds := []
	var zs := []
	for c in found:
		kinds.append([c.kind, c.score])
		zs.append(c.frame.raw[2])
	eq(kinds, [["cylindrical", 0.9], ["revolute", 0.9], ["revolute", 0.9], ["revolute", 0.8], ["cylindrical", 0.7], ["cylindrical", 0.7]])
	ok(all_near(zs, [5, 0, 10, 5, 0, 10], 1e-9), str(zs))
	if found.size() != 6:
		return
	for i in [1, 2, 4, 5]:
		ok(found[i].edge_b != null and found[i].face_b == null, "candidate %d: %s" % [i, found[i]])
	ok(found[3].reason.ends_with("held from sliding"), found[3].reason)
	var best: CadaclysmJointCandidate = found[0]
	ok(best.reason.begins_with("concentric cylinders"), best.reason)
	var f: PackedFloat64Array = best.frame.raw
	ok(all_near(f.slice(0, 3), [0, 0, 5], 1e-9), str(f))
	near(absf(f[11]), 1.0, 1e-12, "best z")
	ok(best.face_a != null and best.face_b != null and best.edge_a == null and best.edge_b == null, str(best))
	# Picked to the shaft's side, the same list; to the hole's wall, only the two cylinder ones.
	var same := CadaclysmBlacksmith.infer_joints(shaft, holed, below, PackedFloat64Array(), best.face_a)
	eq(same.size(), 6)
	for i in mini(same.size(), 6):
		eq([same[i].kind, same[i].score, same[i].reason], [found[i].kind, found[i].score, found[i].reason])
	var walls := []
	for c in CadaclysmBlacksmith.infer_joints(shaft, holed, below, PackedFloat64Array(), -1, best.face_b):
		walls.append(c.kind)
	eq(walls, ["cylindrical", "revolute"])
	var rig := CadaclysmAssembly.create("rig")
	rig.place(holed, mech_at(0, 0, 0), "plate")
	rig.place(shaft, below, "shaft")
	ok(rig.link("ground", PackedStringArray(["plate"])))
	ok(rig.link("moving", PackedStringArray(["shaft"])))
	ok(rig.joint("j", "ground", "moving"))
	ok(rig.pair_candidate("j", best, []), Cadaclysm.last_error())
	ok(rig.pose({"j": [3.0, 0.0]}) is CadaclysmAssembly, Cadaclysm.last_error())
	eq(refuses(func(): return CadaclysmBlacksmith.infer_joints(shaft, holed, PackedFloat64Array(), PackedFloat64Array(), 50), "infer_joints: "),
		"infer_joints: face 50 of 3 on a")
	eq(CadaclysmBlacksmith.infer_joints(shaft, holed, PackedFloat64Array(), PackedFloat64Array(), 50).size(), 0)

func test_mechanisms_plus_an_explode_lifts_then_turns_the_lid_and_plays_as_an_animation():
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var a := CadaclysmAssembly.create("box")
	a.place(cube, mech_at(0, 0, 0), "base")
	a.place(cube, mech_at(0, 0, 2), "lid")
	eq(a.explode_step("e", PackedStringArray(["lid"]), "translate", Vector3(0, 0, 1), 10), 0)
	eq(a.explode_step("e", PackedStringArray(["lid"]), "rotate", [0, 0, 1], PI / 2, PackedFloat64Array([-1, 0, 3])), 1)
	eq(a.explode_step_count("e"), 2)
	ok(all_near(a.exploded_placements("e", 0.5)[1].raw.slice(0, 3), [0, 0, 7], 1e-12), "half way")
	var end := a.exploded_placements("e", 2)
	eq(end.size(), 2)
	if end.size() == 2:
		eq(end[0].raw, PackedFloat64Array(mech_at(0, 0, 0)))
		ok(all_near(end[1].raw, [-1, 1, 12, 0, 1, 0, -1, 0, 0, 0, 0, 1], 1e-12), str(end[1].raw))
	var trails := a.explode_trails("e")
	eq(trails.size(), 2)
	if trails.size() == 2:
		eq(trails[0].size(), 1)
		eq(trails[1].size(), 20)
		ok(all_near(trails[1][0], [0, 0, 2], 1e-12), str(trails[1][0]))
		ok(all_near(trails[1][1], [0, 0, 12], 1e-12), str(trails[1][1]))
		ok(all_near(trails[1][-1], [-1, 1, 12], 1e-12), str(trails[1][-1]))
	eq(a.explode_trail("e", 1).size(), 20)
	var anim := a.explode_animation("e", 2)
	eq(anim.targets, PackedStringArray(["lid"]))
	eq(anim.count(), 2)
	var m := anim.placement_at("lid", 4.0)
	var carried := []
	for i in 3:
		carried.append(m[8 + i] * 2 + m[12 + i])
	ok(all_near(carried, [-1, 1, 12], 1e-12), str(carried))
	# A radial step moves each part straight off the axis: the base stays, the side moves 4 out.
	a.place(cube, mech_at(6, 0, 0), "side")
	ok(a.explode_step("r", PackedStringArray(["base", "side"]), "radial", [0, 0, 1], 4, PackedFloat64Array([0, 0, 0])) >= 0, Cadaclysm.last_error())
	var radial := a.exploded_placements("r", 1)
	eq(radial.size(), 3)
	if radial.size() == 3:
		ok(all_near(radial[0].raw.slice(0, 3), [0, 0, 0], 1e-12), str(radial[0].raw))
		ok(all_near(radial[2].raw.slice(0, 3), [10, 0, 0], 1e-12), str(radial[2].raw))

func test_mechanisms_plus_explodes_refuse_in_their_own_words():
	var a := CadaclysmAssembly.create("box")
	a.place(CadaclysmSolid.cuboid(2, 2, 2), mech_at(0, 0, 0), "lid")
	var lid := PackedStringArray(["lid"])
	eq(refuses(func(): return a.explode_step("e", lid, "radial", [0, 0, 1], 1), "explode_step: "), "explode_step: a radial step needs a pivot")
	eq(a.explode_step("e", lid, "radial", [0, 0, 1], 1), -1)
	refuses(func(): return a.explode_step("e", lid, "spin", [0, 0, 1], 1), "not an explode kind")
	eq(refuses(func(): return a.explode_step_count("e"), "explode_step_count: "), "explode_step_count: assembly 'box' has no explode named 'e'")
	eq(a.explode_step("e", lid, "translate", [0, 0, 1], 1), 0)
	eq(refuses(func(): return a.exploded_placements("e", 1.5), "exploded_placements: "), "exploded_placements: t is 1.5, outside [0, 1]")
	eq(refuses(func(): return a.explode_animation("e", 0.0), "explode_animation: "), "explode_animation: seconds_per_step must be positive and finite")
	eq(a.explode_animation("e", 0.0), null)

# Structure systems, 2D nesting, mesh silhouettes, with the hand-computed figures every
# wrapper pins.

# A portal frame of SHS 40x40x3, each member given a different way: the left column by two
# points, the beam by a sketch line laid in the XZ plane, the right column along a block's
# vertical edge at (1500, 0).
func portal_system() -> CadaclysmStructureSystem:
	var shs := CadaclysmProfile.section("SHS 40x40x3")
	var s := CadaclysmStructureSystem.create()
	eq(s.add_points(shs, [0, 0, 0], Vector3(0, 0, 800), "centre", PackedFloat64Array(), 0.0, false, PackedFloat64Array([0, 1, 0]), "column"), 0)
	var sk := CadaclysmSketch.create()
	var line := sk.add_line(sk.add_point(0, 800), sk.add_point(1500, 800))
	# The sketch point (u, v) at (u, 0, v).
	var xz := [0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0]
	eq(s.add_sketch_line(shs, sk, line, xz, "centre", PackedFloat64Array(), 0.0, false, PackedFloat64Array(), "beam"), 1)
	var block := CadaclysmSolid.extrude(CadaclysmProfile.rect(10, 10), [1495, 5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1], 800)
	var edge := -1
	for e in block.edge_rows:
		if e.is_line:
			var r: PackedFloat64Array = e.raw_segments
			var a := [r[0], r[1], r[2]]
			var b := [r[3], r[4], r[5]]
			if (all_near(a, [1500, 0, 0]) and all_near(b, [1500, 0, 800])) or (all_near(b, [1500, 0, 0]) and all_near(a, [1500, 0, 800])):
				edge = e.index
	ok(edge >= 0, "the block's edge at (1500, 0)")
	eq(s.add_edge(shs, block, edge, "centre", PackedFloat64Array(), 0.0, false, PackedFloat64Array([0, 1, 0]), "column"), 2)
	return s

func corner_at(s: CadaclysmStructureSystem, p: Array) -> int:
	var corners := s.corners()
	for i in corners.size():
		if all_near(corners[i]["point"], p):
			return i
	ok(false, "no corner at %s" % [p])
	return -1

func test_a_structure_systems_corner_table_matches_a_hand_calculation():
	var s := portal_system()
	eq(s.member_count(), 3)
	eq([s.source(0), s.source(1), s.source(2)], ["points", "sketch_line", "edge"])
	eq([s.tag(0), s.tag(1), s.tag(2)], ["column", "beam", "column"])
	var corners := s.corners()
	var rules := []
	for c in corners:
		rules.append(c["rule"])
	rules.sort()
	# Two free feet (open) and two knees where two ends meet (mitred).
	eq(rules, ["miter", "miter", "open", "open"])
	var knee: Dictionary = corners[corner_at(s, [0, 0, 800])]
	var at_knee: Array = knee["members"].duplicate()
	at_knee.sort_custom(func(x, y): return x[0] < y[0])
	eq(at_knee, [[0, "end"], [1, "start"]])
	eq(knee["top"], null)
	eq(knee["cap"], null)
	var m := s.members()
	# Mitred knees: long point to long point, the span plus half the 40 width at each knee.
	near(m[0].length, 820, 1e-9, "left column")
	near(m[2].length, 820, 1e-9, "right column")
	near(m[1].length, 1540, 1e-9, "beam")
	near(m[1].angles[0], PI / 4, 1e-12, "beam start angle")
	near(m[1].angles[1], PI / 4, 1e-12, "beam end angle")
	# A mitred prism's volume is its section times its centre line.
	var want := hollow_area(40, 40, 3) * 1500
	near(s.member(1).mass()["volume"], want, 1e-7 * want, "beam volume")
	var groups := []
	for g in s.cut_list().groups:
		var b := Array(g.bodies)
		b.sort()
		groups.append([b, g.tag])
	groups.sort_custom(func(x, y): return x[0].size() < y[0].size())
	eq(groups, [[[1], "beam"], [[0, 2], "column"]])

func test_a_structure_systems_butt_square_and_end_cap_rules():
	var s := portal_system()
	var knee := corner_at(s, [0, 0, 800])
	var foot := corner_at(s, [0, 0, 0])
	var other := corner_at(s, [1500, 0, 800])
	# The beam on top: it runs on to the column's far face, the column stops under it.
	eq(s.set_corner(knee, "butt", 1), true)
	var m := s.members()
	near(m[0].length, 780, 1e-9, "butted column")
	eq(m[0].rests_on[1], 1)
	near(m[1].length, 1540, 1e-9, "beam over the butt")
	near(m[1].angles[0], 0, 1e-12, "beam's square start")
	eq(s.corner(knee)["rule"], "butt")
	eq(s.corner(knee)["top"], 1)
	# Square at the other knee: both stop square on the corner point.
	eq(s.set_corner(other, "square"), true)
	near(s.info(1).length, 1520, 1e-9, "beam squared")
	near(s.info(2).length, 800, 1e-9, "right column squared")
	# A 6-thick cap under the left foot: the section's outline (outer radius 6) times 6.
	eq(s.set_corner(foot, "end_cap", -1, 6), true)
	eq(s.corner(foot)["cap"], [6.0, 0.0, false])
	var bodies := s.bodies()
	eq(bodies.size(), 4)
	var cv := 6 * (40.0 * 40 - (4 - PI) * 36)
	near(bodies[3].mass()["volume"], cv, 1e-7 * cv, "cap volume")
	var capped := false
	for g in s.cut_list().groups:
		if g.tag == "end cap" and Array(g.bodies) == [3]:
			capped = true
	ok(capped, "the cap's own cut-list group")
	# Refusals leave the system as it was.
	refuses(func(): return s.set_corner(foot, "miter"), "structure_set_corner: ")
	eq(s.set_corner(foot, "miter"), false)
	refuses(func(): return s.set_corner(knee, "end_cap", -1, 6), "structure_set_corner: ")
	refuses(func(): return s.set_corner(foot, "weld"), "rule")
	refuses(func(): return s.add_points(CadaclysmProfile.section("SHS 40x40x3"), [5, 5, 5], [5, 5, 5]), "structure_add_points: ")
	refuses(func(): return s.add_planes(CadaclysmProfile.section("SHS 40x40x3"), [[0, 0, 0], [0, 0, 1]], [[0, 0, 9], [0, 0, -1]],
		[[0, 0, 0], [0, 0, 1]], [[0, 0, 0], [0, 0, 1]]), "structure_add_planes: ")
	eq(s.member_count(), 3)
	eq(s.bodies().size(), 4)
	refuses(func(): return s.member(7), "structure_member: ")
	s.close()
	refuses(func(): return s.member_count(), "structure: closed")

# Each placed w x h rectangle (centred on its own origin) as its sheet box [sheet, x0, y0, x1, y1].
func nest_boxes(placements: Array, w: float, h: float) -> Array:
	var out := []
	for p in placements:
		var t: PackedFloat64Array = p["transform"]
		var xs := []
		var ys := []
		for x in [-w / 2, w / 2]:
			for y in [-h / 2, h / 2]:
				xs.append(t[0] * x + t[1] * y + t[2])
				ys.append(t[3] * x + t[4] * y + t[5])
		out.append([p["sheet"], xs.min(), ys.min(), xs.max(), ys.max()])
	return out

func boxes_apart(a: Array, b: Array, gap: float) -> bool:
	return (a[0] != b[0] or a[3] <= b[1] - gap + 1e-9 or b[3] <= a[1] - gap + 1e-9
		or a[4] <= b[2] - gap + 1e-9 or b[4] <= a[2] - gap + 1e-9)

func test_nesting_packs_rectangles_by_hand_count():
	var rect := CadaclysmProfile.rect(100, 50)
	# On a grid of 1, a 100 x 50 part takes 101 x 51 cells: four across 420, four up 220.
	var n: Dictionary = CadaclysmBlacksmith.nest([rect], 420, 220, PackedInt64Array([20]), PackedInt64Array(), 1, 0.0, 0.0, 1, 1.0)
	eq(n["placements"].size(), 16)
	eq(n["sheets"], 1)
	eq(n["unplaced"], [PackedInt64Array([0, 16]), PackedInt64Array([0, 17]), PackedInt64Array([0, 18]), PackedInt64Array([0, 19])])
	var want := 16 * 5000.0 / (420 * 220)
	near(n["utilisation"], want, 1e-9 * want, "utilisation")
	eq(n["sheet_utilisation"].size(), 1)
	near(n["sheet_utilisation"][0], n["utilisation"], 1e-12, "sheet utilisation")
	var boxes := nest_boxes(n["placements"], 100, 50)
	for b in boxes:
		ok(b[0] == 0 and b[1] >= -1e-9 and b[2] >= -1e-9 and b[3] <= 420 + 1e-9 and b[4] <= 220 + 1e-9, str(b))
	for i in boxes.size():
		for j in i:
			ok(boxes_apart(boxes[i], boxes[j], 0), "%d overlaps %d" % [i, j])
	# The same answer every run.
	var again: Dictionary = CadaclysmBlacksmith.nest([rect], 420, 220, PackedInt64Array([20]), PackedInt64Array(), 1, 0.0, 0.0, 1, 1.0)
	eq(str(again), str(n))
	# No sheet limit: the rest open a second sheet.
	var two: Dictionary = CadaclysmBlacksmith.nest([rect], 420, 220, PackedInt64Array([20]), PackedInt64Array(), 0, 0.0, 0.0, 1, 1.0)
	eq(two["sheets"], 2)
	eq(two["unplaced"].size(), 0)
	eq(two["placements"].size(), 20)
	refuses(func(): return CadaclysmBlacksmith.nest([rect], 100, 100, PackedInt64Array(), PackedInt64Array(), 0, 0.0, 0.0, 0), "nest: ")
	eq(CadaclysmBlacksmith.nest([rect], 100, 100, PackedInt64Array(), PackedInt64Array(), 0, 0.0, 0.0, 0), null)
	refuses(func(): return CadaclysmBlacksmith.nest([rect], 100, 100, PackedInt64Array([1, 2])), "quantities")

func test_nesting_drops_a_small_part_into_a_hole_and_follows_priority():
	var ring := CadaclysmProfile.rect(200, 200).with_hole(CadaclysmProfile.rect(150, 150))
	var square := CadaclysmProfile.rect(40, 40)
	# A 205 sheet holds the ring alone; the square fits only in its hole.
	var n: Dictionary = CadaclysmBlacksmith.nest([square, ring], 205, 205, PackedInt64Array(), PackedInt64Array(), 1, 0.0, 0.0, 1, 1.0)
	eq(n["placements"].size(), 2)
	eq(n["unplaced"].size(), 0)
	eq(n["placements"][0]["part"], 1)
	eq(n["placements"][1]["part"], 0)
	var r: PackedFloat64Array = n["placements"][0]["transform"]
	var q: PackedFloat64Array = n["placements"][1]["transform"]
	ok(absf(q[2] - r[2]) <= 55 + 1e-9 and absf(q[5] - r[5]) <= 55 + 1e-9, "%s in %s" % [q, r])
	# Priority before area: the square first, and the ring no longer fits.
	var first: Dictionary = CadaclysmBlacksmith.nest([square, ring], 205, 205, PackedInt64Array(), PackedInt64Array([1, 0]), 1, 0.0, 0.0, 1, 1.0)
	eq(first["placements"][0]["part"], 0)
	eq(first["unplaced"], [PackedInt64Array([1, 0])])

const SILHOUETTE_CUBE_TRIANGLES := [[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1],
	[2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]]

func test_a_mesh_silhouette_outlines_a_cube_and_an_open_sheet():
	var corners := []
	for x in [0.0, 1.0]:
		for y in [0.0, 1.0]:
			for z in [0.0, 1.0]:
				corners.append([x, y, z])
	var cube := CadaclysmTriangleMesh.create(corners, SILHOUETTE_CUBE_TRIANGLES)
	# Along the long diagonal: the hexagon through the six corners off the diagonal.
	var rings := cube.silhouette([1, 1, 1])
	eq(rings.size(), 1)
	eq(rings[0]["closed"], true)
	var raw: PackedFloat64Array = rings[0]["raw_points"]
	eq(raw.size(), 21)
	eq(raw.slice(0, 3), raw.slice(18, 21))
	var got := []
	for k in 6:
		got.append([raw[3 * k], raw[3 * k + 1], raw[3 * k + 2]])
	got.sort_custom(func(x, y): return str(x) < str(y))
	var want := []
	for c in corners:
		if c != [0.0, 0.0, 0.0] and c != [1.0, 1.0, 1.0]:
			want.append(c)
	want.sort_custom(func(x, y): return str(x) < str(y))
	eq(got, want)
	eq(rings[0]["points"].size(), 7)
	eq(rings[0]["curve"].control_points, raw)
	# Projected onto the plane through the origin square to the view: a regular hexagon of
	# circumradius sqrt(2/3).
	var flat: PackedFloat64Array = cube.silhouette([1, 1, 1], true, PackedFloat64Array([0, 0, 0, 1, 1, 1]))[0]["raw_points"]
	for k in flat.size() / 3:
		var p := Vector3(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2])
		near(flat[3 * k] + flat[3 * k + 1] + flat[3 * k + 2], 0, 1e-12, "on the plane")
		near(sqrt(flat[3 * k] * flat[3 * k] + flat[3 * k + 1] * flat[3 * k + 1] + flat[3 * k + 2] * flat[3 * k + 2]), sqrt(2.0 / 3.0), 1e-12, "circumradius %s" % p)
	# From an eye above the top face: the top square (the sides lean away).
	var top := cube.silhouette_from(Vector3(0.5, 0.5, 10))
	eq(top.size(), 1)
	var top_raw: PackedFloat64Array = top[0]["raw_points"]
	for k in top_raw.size() / 3:
		eq(top_raw[3 * k + 2], 1.0)
	# An open sheet (one square, two triangles) seen face on: its rim, or nothing without it.
	var sheet := CadaclysmTriangleMesh.create([[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0]], [[0, 1, 2], [0, 2, 3]])
	var rim := sheet.silhouette([0, 0, -1])
	eq(rim.size(), 1)
	eq(rim[0]["closed"], true)
	eq(rim[0]["points"].size(), 5)
	eq(sheet.silhouette([0, 0, -1], false).size(), 0)
	refuses(func(): return cube.silhouette([0, 0, 0]), "mesh_silhouette: ")
	eq(cube.silhouette([0, 0, 0]).size(), 0)
	refuses(func(): return cube.silhouette([1, 0, 0], true, PackedFloat64Array([0, 0, 0, 0, 0, 1])), "mesh_silhouette: ")

# Through and fit splines, the medial axis, draft sheets and evolved solids: Python's
# test_profile_through_and_fit, test_profile_medial_axis and test_draft_sheet_and_evolved, their
# figures exactly.
func pc_has(ends: Array, at: Array, r: float) -> bool:
	for e in ends:
		var dx: float = e[0][0] - at[0]
		var dy: float = e[0][1] - at[1]
		if sqrt(dx * dx + dy * dy) < 1e-9 and absf(e[1] - r) < 1e-9:
			return true
	return false

func pc_mass(s: CadaclysmSolid, key: String) -> float:
	if not ok(s != null, Cadaclysm.last_error()):
		return NAN
	return s.mass()[key]

func test_planar_constructions():
	# 1. through and fit
	var p := CadaclysmProfile.through([[0, 0], [1, 2], [3, 3], [5, 1], [6, 4]], 3, false, PackedFloat64Array([1, 0]), PackedFloat64Array([0, 1]))
	if not ok(p != null, Cadaclysm.last_error()):
		return
	var b := p.beziers()
	ok(absf(b[0]) <= 1e-12 and absf(b[1]) <= 1e-12, "profile_through: starts at %s, %s" % [b[0], b[1]])
	var ring := CadaclysmProfile.through([[0, 0], [4, 0], [4, 3], [0, 3]], 3, true)
	if not ok(ring != null, Cadaclysm.last_error()):
		return
	ok(ring.area_properties().area > 10, "profile_through: closed area %s" % ring.area_properties().area)
	refused(func(): return CadaclysmProfile.through([[0, 0], [4, 0], [4, 3]], 3, true, PackedFloat64Array([1, 0])), "profile_through: ")
	var wave := []
	for i in 61:
		wave.append([i * 0.1, sin(i * 0.1) + 0.002 * sin(1.7 * i)])
	var fitted = CadaclysmProfile.fit(wave, 3, 0.01)
	if not ok(fitted != null, Cadaclysm.last_error()):
		return
	ok(fitted["profile"] is CadaclysmProfile and fitted["error"] > 0 and fitted["error"] <= 0.01, "profile_fit: error %s" % fitted["error"])
	refused(func(): return CadaclysmProfile.fit(wave, 3, 0), "profile_fit: ")

	# 2. the medial axis
	var axis = CadaclysmProfile.rect(10, 4).medial_axis(1e-4)
	if not ok(axis != null, Cadaclysm.last_error()):
		return
	eq(axis.size(), 5)
	var ends := []
	for br in axis:
		var pts: Array = br["points"]
		var radii: PackedFloat64Array = br["radii"]
		ends.append([pts[0], radii[0]])
		ends.append([pts[pts.size() - 1], radii[radii.size() - 1]])
		ok(br["error"] <= 1e-4 and not br["closed"] and pts.size() == radii.size() and br["curve"] is CadaclysmProfile, "medial_axis: branch %s" % [br])
	ok(pc_has(ends, [-3, 0], 2) and pc_has(ends, [3, 0], 2), "medial_axis: the spine's ends %s" % [ends])
	for corner in [[-5, -2], [5, -2], [5, 2], [-5, 2]]:
		ok(pc_has(ends, corner, 0), "medial_axis: corner %s" % [corner])
	var rings = CadaclysmProfile.from_loops([CadaclysmProfile.circle(10), CadaclysmProfile.circle(4)]).medial_axis(1e-4)
	if not ok(rings != null, Cadaclysm.last_error()):
		return
	eq(rings.size(), 1)
	ok(rings[0]["closed"], "medial_axis: the ring's axis closes")
	for q in rings[0]["points"]:
		near(sqrt(q[0] * q[0] + q[1] * q[1]), 7, 1e-9, "medial_axis: ring")
	for r in rings[0]["radii"]:
		near(r, 3, 1e-9, "medial_axis: ring radius")
	refused(func(): return CadaclysmProfile.rect(1, 1).medial_axis(-1), "profile_medial_axis: ")

	# 3. draft sheets
	var sq := CadaclysmProfile.rect(10, 10)
	var a := deg_to_rad(10.0)
	var top := 10 + 10 * tan(a)
	var want := 4 * 0.5 * (10 + top) * 5 / cos(a)
	near(pc_mass(CadaclysmSolid.draft_sheet(sq, fxy(), a, 5, null), "area"), want, 1e-6 * want, "draft_sheet")
	var slab := CadaclysmSolid.cuboid(100, 100, 1).translate(0, 0, 3.5)
	var want_stop := 4 * 0.5 * (10 + 10 + 6 * tan(a)) * 3 / cos(a)
	near(pc_mass(CadaclysmSolid.draft_sheet(sq, fxy(), a, 1, slab), "area"), want_stop, 1e-4 * want_stop, "draft_sheet: stopped")
	refused(func(): return CadaclysmSolid.draft_sheet(sq, fxy(), a, 0, null), "draft_sheet: ")

	# 4. evolved solids
	var chamfer := CadaclysmProfile.polyline([[0, 0], [1, 0], [0, 1]], true)
	var frame_profile := CadaclysmProfile.polyline([[0, 0], [1, 0], [1, 2], [0, 2]], true)
	near(pc_mass(CadaclysmSolid.evolved(sq, fxy(), frame_profile), "volume"), 88, 88e-6, "evolved: frame")
	var want_chamfer := 20 + 4.0 / 3
	near(pc_mass(CadaclysmSolid.evolved(sq, fxy(), chamfer, true, "sharp"), "volume"), want_chamfer, 1e-6 * want_chamfer, "evolved: chamfer")
	var band := CadaclysmProfile.polyline([[1, 0], [2, 0], [2, 3], [1, 3]], true)
	var want_round := (40 + 3 * PI) * 3
	near(pc_mass(CadaclysmSolid.evolved(sq, fxy(), band, true, "round"), "volume"), want_round, 1e-4 * want_round, "evolved: round")
	refused(func(): return CadaclysmSolid.evolved(sq, fxy(), chamfer, true, "mitre"), "evolved: unknown join 'mitre' (sharp or round)")
	refused(func(): return CadaclysmSolid.evolved(sq, fxy(), chamfer, true, "round"), "evolved: round joins")

# ---- shape customisation, the healing pipeline, placements made rigid, the assembly editor

func aabb_near(box: AABB, lo: Vector3, hi: Vector3, tolerance: float, message := "") -> bool:
	return ok(v3near(box.position, lo, tolerance) and v3near(box.end, hi, tolerance), "%s: %s, not %s..%s" % [message, box, lo, hi])

func test_a_sphere_as_nurbs_restricted_to_c1():
	var ball := CadaclysmSolid.sphere(3).convert_to_nurbs("all")
	var pair := ball.restrict_bsplines(3, 64, 1, 1e-3)
	ok(not pair.is_empty(), Cadaclysm.last_error())
	if pair.is_empty():
		return
	var r: Dictionary = pair["report"]
	ok(r["surfaces"] >= 1 and r["refused"] == 0, str(r))
	ok(r["max_deviation"] > 0 and r["max_deviation"] <= 1e-3, str(r))
	eq(r["tolerance"], 1e-3)
	eq(typeof(r["surfaces"]), TYPE_INT)
	# The box, not the volume: the integrator is slow on a refit of 32 spans each way.
	var out: CadaclysmSolid = pair["body"]
	aabb_near(out.bounds, Vector3(-3, -3, -3), Vector3(3, 3, 3), 2e-3, "restricted ball")
	var again: Dictionary = out.restrict_bsplines(3, 64, 1, 1e-3)["report"]
	eq([again["surfaces"], again["curves"], again["refused"]], [0, 0, 0])
	var message := refuses(func(): return ball.restrict_bsplines(2, 0, 2))
	ok(message.begins_with("restrict_bsplines: the degree cap must be higher"), message)
	eq(ball.restrict_bsplines(2, 0, 2), {})

func test_quadrics_spun_and_recognized_back():
	var c := CadaclysmSolid.cylinder(2, 5)
	var spun := c.convert_to_revolution()
	ok(spun != null, Cadaclysm.last_error())
	eq(spun.converted, 1)
	eq(c.converted, 0, "a solid no conversion made")
	eq(count_faces(spun, "revolution").size(), 1)
	near(spun.mass()["volume"], c.mass()["volume"], 1e-6, "spun volume")
	var pair := spun.process('[{"op": "recognize", "tolerance": 1e-4, "name": "elementary"}]')
	ok(not pair.is_empty(), Cadaclysm.last_error())
	var report: Array = pair["report"]
	eq(report.size(), 1)
	eq(report[0]["op"], "recognize")
	eq(report[0]["name"], "elementary")
	eq(report[0]["changed"], 1)
	eq(count_faces(pair["body"], "cylinder").size(), 1)
	# The same steps as an Array, written as JSON for the library.
	eq(spun.process([{"op": "recognize", "tolerance": 1e-4}])["report"][0]["changed"], 1)

func test_a_pipeline_runs_in_order_and_refuses_by_step():
	var box := CadaclysmSolid.cuboid(2, 2, 2)
	var pair := box.process('{"name": "export", "steps": [{"op": "heal"}, {"op": "convert_to_nurbs", "level": "all"}, {"op": "restrict_bsplines", "max_degree": 3, "continuity": 1}]}')
	ok(not pair.is_empty(), Cadaclysm.last_error())
	if pair.is_empty():
		return
	var ops := []
	for r in pair["report"]:
		ops.append(r["op"])
	eq(ops, ["heal", "convert_to_nurbs", "restrict_bsplines"])
	eq(pair["report"][1]["changed"], 6)
	eq(pair["report"][0]["changed"], 0)
	var out: CadaclysmSolid = pair["body"]
	eq(out.face_count, 6)
	aabb_near(out.bounds, Vector3(-1, -1, -1), Vector3(1, 1, 1), 1e-6, "pipeline box")
	var message := refuses(func(): return box.process([{"op": "heal"}, {"op": "melt"}]))
	ok(message.begins_with("process: step 1: no operator `melt`"), message)
	message = refuses(func(): return box.process('[{"op": "heal", "size": 1}]'))
	ok(message.begins_with("process: step 0: `heal` has no parameter `size`"), message)
	refuses(func(): return box.process(5), "process: ")

func test_a_scaled_placement_purged():
	var box := CadaclysmSolid.cuboid(1, 2, 3)
	var pair := box.purge_placement([2, 0, 0, 1, 0, -1, 0, 1, 0, 0, 1, 1, 0, 0, 0, 1])
	ok(not pair.is_empty(), Cadaclysm.last_error())
	if pair.is_empty():
		return
	var baked: CadaclysmSolid = pair["body"]
	var rigid: CadaclysmTransform = pair["rigid"]
	eq(baked.inexact_trims, 0)
	near(det3(rigid), 1, 1e-12, "the rigid rest's determinant")
	near(baked.transform(rigid).mass()["volume"], 12, 1e-9, "baked and placed")
	var rest: CadaclysmTransform = box.purge_placement(CadaclysmTransform.from_rows([1, 0, 0, 1, 0, 1, 0, 2, 0, 0, 1, 3, 0, 0, 0, 1]))["rigid"]
	ok(all_near(rest.rows, [1, 0, 0, 1, 0, 1, 0, 2, 0, 0, 1, 3, 0, 0, 0, 1], 1e-12), str(rest.rows))
	var message := refuses(func(): return box.purge_placement([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]))
	ok(message.begins_with("purge_placement: "), message)

func test_an_assembly_expands_compounds_and_rescales():
	var one := CadaclysmSolid.cuboid(1, 1, 1)
	var two := one.join(one.translate(5, 0, 0))
	var top := CadaclysmAssembly.create("top")
	eq(top.place(two, CadaclysmFrame.xy(Vector3(10, 0, 0)), "pair"), "pair")
	eq(top.place(one, CadaclysmFrame.xy(Vector3.ZERO), "one"), "one")
	eq(top.expand("one"), 0)
	eq(top.expand(), 1)
	eq(top.parts(), PackedStringArray(["pair/pair 1", "pair/pair 2", "one"]))
	eq(top.expand(), 0)
	var message := refuses(func(): return top.expand("nope"))
	ok(message.begins_with("expand: assembly 'top' has no placement named 'nope'"), message)
	eq(top.expand("nope"), -1)
	ok(top.rescale(10), Cadaclysm.last_error())
	# The placements' x origins, read back through the reader (in the kernel's own units).
	var scene := top.to_scene()
	ok(scene != null, Cadaclysm.last_error())
	if scene != null:
		var xs := []
		for p in scene.placements:
			xs.append(snappedf(p.transform.origin.x, 1e-3))
		xs.sort()   # the reader's placement order is not the kernel's part order
		eq(xs, [0.0, 100.0, 100.0])
		scene.close()
	message = refuses(func(): return top.rescale(0))
	ok(message.begins_with("rescale: the factor must be positive"), message)
	eq(top.rescale(0), false)

func sorted_volumes(solids: Array) -> Array:
	var out := []
	for s in solids:
		out.append(snappedf(s.mass()["volume"], 1e-3))
	out.sort()
	return out

func test_a_scaled_placement_is_baked_into_the_geometry():
	# The Rhino blocks place a body scaled: baked into the geometry, where it was once refused.
	var path := fixture("crates/cadaclysm-acis/tests/fixtures/rhino/block-instances.3dm")
	var sat := fixture("crates/cadaclysm-acis/tests/fixtures/rhino/block-instances.sat")
	if path == "" or sat == "":
		return
	var bodies := CadaclysmSolid.open_all(path)
	eq(bodies.size(), 4, Cadaclysm.last_error())
	eq(sorted_volumes(bodies), sorted_volumes(CadaclysmSolid.open_all(sat)))

# The mesh toolbox: Python's test, its figures exactly.
func mt_volume(m: CadaclysmTriangleMesh) -> float:
	var p := m.raw_positions()
	var ix := m.indices()
	var sum := 0.0
	for t in range(0, ix.size(), 3):
		var a := Vector3i(ix[t], ix[t + 1], ix[t + 2]) * 3
		var ax: float = p[a.x]; var ay: float = p[a.x + 1]; var az: float = p[a.x + 2]
		var bx: float = p[a.y]; var by: float = p[a.y + 1]; var bz: float = p[a.y + 2]
		var cx: float = p[a.z]; var cy: float = p[a.z + 1]; var cz: float = p[a.z + 2]
		sum += (ax * (by * cz - bz * cy) + ay * (bz * cx - bx * cz) + az * (bx * cy - by * cx)) / 6.0
	return sum

func mt_area(m: CadaclysmTriangleMesh) -> float:
	var p := m.raw_positions()
	var ix := m.indices()
	var sum := 0.0
	for t in range(0, ix.size(), 3):
		var a := Vector3i(ix[t], ix[t + 1], ix[t + 2]) * 3
		var ux: float = p[a.y] - p[a.x]; var uy: float = p[a.y + 1] - p[a.x + 1]; var uz: float = p[a.y + 2] - p[a.x + 2]
		var vx: float = p[a.z] - p[a.x]; var vy: float = p[a.z + 1] - p[a.x + 1]; var vz: float = p[a.z + 2] - p[a.x + 2]
		var cx := uy * vz - uz * vy
		var cy := uz * vx - ux * vz
		var cz := ux * vy - uy * vx
		sum += sqrt(cx * cx + cy * cy + cz * cz) / 2.0
	return sum

func test_mesh_toolbox():
	var a := CadaclysmTriangleMesh.box_([0, 0, 0], [1, 1, 1])
	var b := CadaclysmTriangleMesh.box_([0.5, 0.5, 0.5], [1.5, 1.5, 1.5])
	if not ok(a != null and b != null, Cadaclysm.last_error()):
		return
	near(mt_volume(a.union(b)), 1.875, 1e-9, "union")
	near(mt_volume(a.difference(b)), 0.875, 1e-9, "difference")
	near(mt_volume(a.intersection(b)), 0.125, 1e-9, "intersection")
	var parts := a.split(b)
	near(mt_volume(parts["outside"]), 0.875, 1e-9, "split outside")
	near(mt_volume(parts["inside"]), 0.125, 1e-9, "split inside")
	var far := CadaclysmTriangleMesh.box_([5, 5, 5], [6, 6, 6])
	var apart := a.split(far)
	near(mt_volume(apart["outside"]), 1.0, 1e-9, "split far outside")
	eq(apart["inside"], null)
	refuses_as(func(): return a.intersection(far), "triangle_mesh_boolean: the result is empty")
	eq(a.contains([0.5, 0.5, 0.5]), "inside")
	eq(a.contains([1.5, 0.5, 0.5]), "outside")

	eq(CadaclysmTriangleMesh.ico_sphere([0, 0, 0], 1, 2).triangle_count(), 320)
	eq(CadaclysmTriangleMesh.quad_sphere([0, 0, 0], 1, 3).triangle_count(), 108)
	near(mt_volume(CadaclysmTriangleMesh.cylinder([0, 0, 0], [0, 0, 2], 1, 8)), 8 * sqrt(0.5), 1e-9, "cylinder")
	var holed := CadaclysmTriangleMesh.from_polylines([[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0]],
		[[[0.25, 0.25, 0], [0.25, 0.75, 0], [0.75, 0.75, 0], [0.75, 0.25, 0]]])
	if ok(holed != null, Cadaclysm.last_error()):
		eq(holed.vertex_count(), 8)
		eq(holed.triangle_count(), 8)
		near(mt_area(holed), 0.75, 1e-12, "from_polylines area")
	var axis := CadaclysmNurbsCurve.create([[0, 0, 0], [0, 0, 4]], 1)
	near(mt_volume(CadaclysmTriangleMesh.pipe(axis, 1, 8)), 16 * sqrt(0.5), 1e-9, "pipe")

	var cube := CadaclysmTriangleMesh.box_([0, 0, 0], [2, 2, 2])
	var fine := cube.subdivided(1, false)
	eq(fine.triangle_count(), 48)
	near(mt_volume(fine), 8, 1e-9, "subdivided volume")
	eq(cube.unwelded().vertex_count(), 36)
	eq(cube.collapsed_short_edges(0.1)["collapsed"], 0)
	eq(cube.naked_edges_healed(0.1)["healed"], 0)
	var p := cube.point_at(0, [1, 0, 0])
	var first := cube.indices()[0] * 3
	var pos := cube.raw_positions()
	eq(p, PackedFloat64Array([pos[first], pos[first + 1], pos[first + 2]]))
	var n := cube.normal_at(0, [1, 1, 1])
	near(sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]), 1, 1e-12, "normal length")
	var u := cube.unwrapped()
	eq(u["chart_count"], 6)
	eq(u["charts"].size(), 12)
	var below := true
	for c in u["charts"]:
		below = below and c >= 0 and c < 6
	ok(below, "every chart below 6: %s" % [u["charts"]])
	eq(u["raw_uvs"].size(), 72)
	var inside := true
	for x in u["raw_uvs"]:
		inside = inside and x >= 0.0 and x <= 1.0
	ok(inside, "every uv in [0, 1]")
	eq(cube.offset(0), null)
	ok(Cadaclysm.last_error().begins_with("triangle_mesh_offset: "), Cadaclysm.last_error())


# Texture colours: planar UVs over a unit square read a 2x2 PNG's texels by hand (top row red,
# green; bottom row blue, white), the rows swap with the top origin, the centre blends all four,
# the colours reach a PLY, and each refusal names its call -- Python's
# test_triangle_mesh_colours_from_an_image.
func tc_colour(x: float, y: float) -> Array:
	if x > 0.5:
		return [0, 1, 0, 1] if y > 0.5 else [1, 1, 1, 1]
	return [1, 0, 0, 1] if y > 0.5 else [0, 0, 1, 1]

func test_texture_colours_from_an_image():
	var png := Image.create_from_data(2, 2, false, Image.FORMAT_RGB8,
		PackedByteArray([255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 255])).save_png_to_buffer()
	var sq := CadaclysmTriangleMesh.plane([0, 0, 0], [1, 0, 0], [0, 1, 0])
	if not ok(sq != null, Cadaclysm.last_error()):
		return
	var pos := sq.raw_positions()
	var idx := sq.indices()
	var projected := sq.projected_uvs("planar")
	var uvs: PackedFloat64Array = projected["raw_uvs"]
	eq(uvs.size(), 6 * sq.triangle_count())
	eq(projected["uvs"].size(), 3 * sq.triangle_count())
	for c in idx.size():
		ok(all_near([uvs[2 * c], uvs[2 * c + 1]], [pos[3 * idx[c]], pos[3 * idx[c] + 1]], 1e-12), "corner %d's uv is its (x, y)" % c)
	var got := sq.vertex_colours(png, uvs, "nearest", "clamp")
	eq(got.size(), 4 * sq.vertex_count())
	var top := sq.vertex_colours(png, projected["uvs"], "nearest", "clamp", "top")
	for v in sq.vertex_count():
		var x := pos[3 * v]
		var y := pos[3 * v + 1]
		ok(all_near(got.slice(4 * v, 4 * v + 4), tc_colour(x, y)), "bottom origin at (%s, %s): %s" % [x, y, got.slice(4 * v, 4 * v + 4)])
		ok(all_near(top.slice(4 * v, 4 * v + 4), tc_colour(x, 1 - y)), "top origin at (%s, %s): %s" % [x, y, top.slice(4 * v, 4 * v + 4)])
	var centres := []
	for v in sq.vertex_count():
		centres.append([0.5, 0.5])
	var centre := sq.vertex_colours(png, centres)
	for v in sq.vertex_count():
		ok(all_near(centre.slice(4 * v, 4 * v + 4), [0.5, 0.5, 0.5, 1]), "centre: %s" % [centre.slice(4 * v, 4 * v + 4)])
	var ply := sq.coloured_file(got, "ply-ascii").get_string_from_utf8()
	ok(ply.contains("property uchar red") and ply.contains(" 0 255 0 255"), ply)
	refused(func(): return sq.coloured_file(got.slice(0, 4), "ply"), "triangle_mesh_coloured_file: ")
	refused(func(): return sq.projected_uvs("conical"), "triangle_mesh_project_uvs: projection 'conical'")
	refused(func(): return sq.vertex_colours("not a png".to_utf8_buffer(), uvs), "triangle_mesh_vertex_colours: the image could not be decoded")
	refused(func(): return sq.vertex_colours(png, uvs, "bilinear", "mirror"), "triangle_mesh_vertex_colours: wrap 'mirror'")


# Intersection and query pairs: curve-curve hits and deviation, curve/ray against a body's faces,
# ray shoot, a point inside, surface-surface, and the mesh's line, polyline, plane and inside --
# Python's test_intersection_queries, its figures exactly.
func iq_line(a: Array, b: Array) -> CadaclysmNurbsCurve:
	return CadaclysmNurbsCurve.create([a, b], 1)

func iq_length(points: PackedFloat64Array) -> float:
	var total := 0.0
	for i in range(3, points.size(), 3):
		total += Vector3(points[i] - points[i - 3], points[i + 1] - points[i - 2], points[i + 2] - points[i - 1]).length()
	return total

func iq_near3(p: PackedFloat64Array, want: Array, tolerance: float, message: String) -> void:
	ok(p.size() == 3 and absf(p[0] - want[0]) <= tolerance and absf(p[1] - want[1]) <= tolerance and absf(p[2] - want[2]) <= tolerance,
		"%s: expected %s, got %s" % [message, want, p])

func test_intersection_queries():
	var tol := 1e-6
	# 1. Curves
	var a := iq_line([0, 0, 0], [4, 0, 0])
	var hits = a.curve_hits(iq_line([1, 0, 0], [3, 0, 0]), tol)
	if not ok(hits != null and hits.size() == 1, "curve_hits overlap: %s %s" % [hits, Cadaclysm.last_error()]):
		return
	ok(hits[0]["overlap"], "overlap")
	near(hits[0]["a0"], 0.25, 1e-8, "overlap a0")
	near(hits[0]["a1"], 0.75, 1e-8, "overlap a1")
	near(hits[0]["b0"], 0, 1e-8, "overlap b0")
	near(hits[0]["b1"], 1, 1e-8, "overlap b1")
	hits = a.curve_hits(iq_line([1, -1, 0], [1, 1, 0]), tol)
	if not ok(hits != null and hits.size() == 1, "curve_hits cross: %s" % [hits]):
		return
	ok(not hits[0]["overlap"], "a crossing is no overlap")
	near(hits[0]["a0"], 0.25, 1e-9, "cross a0")
	near(hits[0]["b0"], 0.5, 1e-9, "cross b0")
	iq_near3(hits[0]["point_a0"], [1, 0, 0], 1e-9, "cross point_a0")
	eq(a.curve_hits(iq_line([1, -1, 1], [1, 1, 1]), tol).size(), 0)
	refused(func(): return a.curve_hits(iq_line([1, 0, 0], [3, 0, 0]), -1.0), "nurbs_curve_curve_hits: ")
	var dev = iq_line([0, 0, 0], [1, 0, 0]).deviation(iq_line([0, 1, 0], [1, 2, 0]), 1e-9)
	if not ok(dev != null, Cadaclysm.last_error()):
		return
	near(dev["max_distance"], 2, 1e-9, "max_distance")
	near(dev["max_t_a"], 1, 1e-6, "max_t_a")
	near(dev["max_t_b"], 1, 1e-6, "max_t_b")
	near(dev["min_distance"], 1, 1e-9, "min_distance")
	near(dev["min_t_a"], 0, 1e-6, "min_t_a")
	near(dev["min_t_b"], 0, 1e-6, "min_t_b")

	# 2. Solid
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var fh = cube.curve_hits(iq_line([-3, 0.3, 0.2], [3, 0.3, 0.2]), tol)
	if not ok(fh != null and fh.size() == 2, "solid curve_hits: %s %s" % [fh, Cadaclysm.last_error()]):
		return
	eq([fh[0]["kind"], fh[1]["kind"]], ["cross", "cross"])
	near(fh[0]["t0"], 1.0 / 3, 1e-9, "first t0")
	near(fh[1]["t0"], 2.0 / 3, 1e-9, "second t0")
	iq_near3(fh[0]["normal"], [-1, 0, 0], 1e-9, "first normal")
	eq(cube.curve_hits(iq_line([-3, 0.3, 0.2], [3, 0.3, 0.2]), tol, fh[0]["face"]).size(), 1)
	refused(func(): return cube.curve_hits(iq_line([-3, 0.3, 0.2], [3, 0.3, 0.2]), tol, 99), "solid_curve_hits: ")
	var rh = cube.ray_hits([0.3, 0.2, 5], [0, 0, -1], tol)
	if not ok(rh != null and rh.size() == 2, "ray_hits: %s %s" % [rh, Cadaclysm.last_error()]):
		return
	near(rh[0]["t0"], 4, 1e-9, "ray t0")
	near(rh[1]["t0"], 6, 1e-9, "ray t1")
	eq(cube.ray_hits([0.3, 0.2, 5], [0, 0, 1], tol).size(), 0)
	var shots = CadaclysmBlacksmith.ray_shoot([cube, cube.translate(-10, 0, 0)], [-5, 0, 0], [1, 0, 0], 3, tol)
	if not ok(shots != null and shots.size() == 3, "ray_shoot: %s %s" % [shots, Cadaclysm.last_error()]):
		return
	near(shots[0]["point"][0], -1, 1e-8, "bounce 0 x")
	near(shots[1]["point"][0], -9, 1e-8, "bounce 1 x")
	near(shots[2]["point"][0], -1, 1e-8, "bounce 2 x")
	eq([shots[0]["body"], shots[1]["body"], shots[2]["body"]], [0, 1, 0])
	refused(func(): return CadaclysmBlacksmith.ray_shoot([cube], [-5, 0, 0], [0, 0, 0], 3, tol), "ray_shoot: ")
	var inside := cube.point_inside(tol)
	if ok(inside.size() == 3, "point_inside: " + Cadaclysm.last_error()):
		eq(cube.contains(inside), "inside")

	# 3. Surfaces
	var flat := CadaclysmNurbsSurface.create([[-1, -1, 0], [1, -1, 0], [-1, 1, 0], [1, 1, 0]], Vector2i(2, 2), 1, 1)
	var wall := CadaclysmNurbsSurface.create([[0, -1, -1], [0, 1, -1], [0, -1, 1], [0, 1, 1]], Vector2i(2, 2), 1, 1)
	var x := flat.intersect(wall, tol)
	if not ok(x != null, "nurbs_surface_intersect: " + Cadaclysm.last_error()):
		return
	ok(x.chains.size() > 0, "surface chains")
	eq(x.overlaps.size(), 0)
	var total := 0.0
	for c in x.chains:
		total += iq_length(c.raw_points)
	near(total, 2, 1e-6, "chain length")

	# 4. Mesh
	var mesh := CadaclysmTriangleMesh.create(
		[[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0], [0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1]],
		[[0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7], [0, 1, 5], [0, 5, 4], [1, 2, 6], [1, 6, 5], [2, 3, 7], [2, 7, 6], [3, 0, 4], [3, 4, 7]])
	if not ok(mesh != null, Cadaclysm.last_error()):
		return
	var lh = mesh.line_hits([0.25, 0.6, 5], [0, 0, -1])
	if ok(lh != null and lh.size() == 2, "line_hits: %s %s" % [lh, Cadaclysm.last_error()]):
		near(lh[0]["t"], 4, 1e-12, "line t0")
		near(lh[1]["t"], 5, 1e-12, "line t1")
	var ph = mesh.polyline_hits([[0.25, 0.6, 2], [0.25, 0.6, 0.5], [2, 0.6, 0.5]])
	if ok(ph != null and ph.size() == 2, "polyline_hits: %s %s" % [ph, Cadaclysm.last_error()]):
		near(ph[0]["t"], 1 / 1.5, 1e-12, "polyline t0")
		near(ph[1]["t"], 1 + 0.75 / 1.75, 1e-12, "polyline t1")
	var sections = mesh.plane_section([0, 0, 0.5], [0, 0, 1])
	if ok(sections != null and sections.size() == 1, "plane_section: %s %s" % [sections, Cadaclysm.last_error()]):
		ok(sections[0]["closed"], "the section is closed")
		near(iq_length(sections[0]["raw_points"]), 4, 1e-9, "section length")
	eq(mesh.plane_section([0, 0, 2], [0, 0, 1]).size(), 0)
	refused(func(): return mesh.plane_section([0, 0, 0.5], [0, 0, 0]), "triangle_mesh_plane_section: ")
	eq(mesh.contains([0.5, 0.4, 0.3]), "inside")
	eq(mesh.contains([1.5, 0.4, 0.3]), "outside")
	eq(mesh.contains([1, 0.4, 0.3], 1e-9), "on")

# Python's test_part_properties: a 10 mm cube with a part number and a quantity, a date, a bad date.
func test_part_properties_on_a_solid():
	var cube := CadaclysmSolid.cuboid(10, 10, 10)
	var s := cube.with_property("part_number", "BRKT-001").with_property("qty", 2)
	var props: Dictionary = s.properties()
	eq(props.keys(), ["part_number", "qty"])
	eq(props.part_number, "BRKT-001")
	eq(props.qty, 2)
	eq(s.without_property("qty").properties(), {"part_number": "BRKT-001"})
	eq(cube.properties(), {})
	var dated := cube.with_property("released", {"date": "2026-11-29"})
	eq(dated.properties().released, {"date": "2026-11-29"})
	refuses_as(func(): return cube.with_property("released", {"date": "2026-02-30"}), "with_property")
	eq(cube.with_property("released", {"date": "2026-02-30"}), null)
	refuses_as(func(): return cube.with_property("", "x"), "with_property")
	refuses_as(func(): return cube.with_property("k", [1]), "with_property")

# Python's test_bom: two steel cubes in "top", 1000 mm^3 x 7.85e-6 kg/mm^3 each.
func test_bom_of_an_assembly_with_part_properties():
	var steel := CadaclysmSolid.cuboid(10, 10, 10).with_property("part_number", "P-1").with_property("material", "Steel S235")
	var top := CadaclysmAssembly.create("top")
	top.place(steel, at(0))
	top.place(steel, at(20))
	ok(top.set_property("part_number", "ASM-1"))
	eq(top.properties(), {"part_number": "ASM-1"})
	ok(top.set_property("revision", "B"))
	ok(top.set_property("revision", null))
	ok(top.set_property("vendor", "V"))
	ok(top.remove_property("vendor"))
	eq(top.properties(), {"part_number": "ASM-1"})
	var bom: Dictionary = top.bom("parts")
	eq(bom.rows.size(), 1)
	eq(bom.rows[0].quantity, 2)
	near(bom.rows[0].unit_mass, 7.85e-3, 7.85e-9, "unit mass")
	var csv: String = top.bom_csv("top", "", PackedStringArray(["part_number"]))
	ok(csv.begins_with("item,quantity,part_number,unit_mass,total_mass\r\n"), csv)
	ok(csv.ends_with("\r\n"), csv)
	refuses(func(): return top.bom("sideways"), "bom")
	eq(top.bom("sideways"), {})

# Python's test_materials: the built-in table, a user material defined and forgotten.
func test_physical_materials_built_in_and_user_defined():
	var all: Array = CadaclysmBlacksmith.materials()
	ok(all.size() >= 20, "%d materials" % all.size())
	eq(all[0].name, "Steel S235")
	eq(CadaclysmBlacksmith.material("steel").density, 7850)
	ok(CadaclysmBlacksmith.define_material("Test alloy godot", 5000, NAN, 0.33))
	var m: Dictionary = CadaclysmBlacksmith.material("test alloy godot")
	eq(m.density, 5000)
	eq(m.poisson_ratio, 0.33)
	eq(m.youngs_modulus, null)
	eq(CadaclysmBlacksmith.forget_material("Test alloy godot"), true)
	eq(CadaclysmBlacksmith.forget_material("Test alloy godot"), false)
	refuses_as(func(): return CadaclysmBlacksmith.material("test alloy godot"), "material")
	refuses_as(func(): return CadaclysmBlacksmith.define_material("Bad", -1), "define_material")

# The face whose outward normal (by `face_frame`) leans furthest along `direction`.
func fg_face_toward(solid: CadaclysmSolid, direction: Array) -> int:
	var best := -1
	var lean := -INF
	for f in solid.face_count:
		var z: PackedFloat64Array = solid.face_frame(f).raw.slice(9)
		var d: float = z[0] * direction[0] + z[1] * direction[1] + z[2] * direction[2]
		if d > lean:
			lean = d
			best = f
	return best

# The straight edge whose `axis_of_edge` starts on the line through `position` (NAN: any)
# and runs along `direction` (either way).
func fg_line_edge(solid: CadaclysmSolid, position: Array, direction: Array) -> int:
	for e in solid.edge_rows.size():
		var ax = solid.axis_of_edge(e)
		if ax == null:
			continue
		var v: PackedFloat64Array = ax.values
		var on := true
		for i in 3:
			if not is_nan(position[i]) and absf(v[i] - position[i]) >= 1e-9:
				on = false
		var d: float = v[3] * direction[0] + v[4] * direction[1] + v[5] * direction[2]
		if on and absf(absf(d) - 1) < 1e-9:
			return e
	failures.append("no such edge")
	return -1

func fg_kinds(hits) -> Array:
	var out := []
	if hits == null:
		return out
	for h in hits:
		out.append(h["kind"])
	return out

func test_face_geometry_references():
	# 1. A face's surface as data.
	var cyl := CadaclysmSolid.cylinder(2.5, 4)
	var names := []
	for f in cyl.face_count:
		names.append(cyl.face_geometry(f).kind)
	var sorted_names := names.duplicate()
	sorted_names.sort()
	eq(sorted_names, ["cylinder", "plane", "plane"])
	var wall := names.find("cylinder")
	var flat := names.find("plane")
	var g := cyl.face_geometry(wall)
	near(g.radius, 2.5, 1e-12, "wall radius")
	near(absf(g.frame.raw[11]), 1, 1e-12, "wall axis")
	eq(g.half_angle, null)
	var ax: PackedFloat64Array = cyl.axis_of_face(wall).values
	ok(all_near(ax.slice(0, 2), [0, 0], 1e-12) and absf(absf(ax[5]) - 1) < 1e-12, "axis_of_face %s" % ax)
	ok(g.axis != null and cyl.face_geometry(flat).axis == null, "axis on the wall only")
	refused(func(): return cyl.face_geometry(99), "face_geometry: ")
	refused(func(): return cyl.axis_of_face(flat), "axis_of_face: ")

	# 2. Exact surface pairs.
	var xy := CadaclysmFrame.xy()
	var c45 := cos(PI / 4)
	var hits = CadaclysmSurface.plane(xy).intersect(CadaclysmSurface.plane(CadaclysmFrame.xz()), 1e-9)
	eq(fg_kinds(hits), ["line"])
	if hits != null and hits.size() == 1:
		near(absf(hits[0]["raw_direction"][0]), 1, 1e-12, "line direction")
		ok(all_near(hits[0]["raw_point"], [0, 0, 0], 1e-9), "line point")
		ok(hits[0]["curve"] != null, "line curve")
	var tilted := CadaclysmFrame.create([0, 0, 0], [1, 0, 0], [0, c45, c45], [0, -c45, c45])
	hits = CadaclysmSurface.plane(tilted).intersect(CadaclysmSurface.cylinder(xy, 2), 1e-9)
	eq(fg_kinds(hits), ["ellipse"])
	if hits != null and hits.size() == 1:
		near(maxf(hits[0]["r1"], hits[0]["r2"]), 2 / c45, 1e-9, "ellipse major")
		near(minf(hits[0]["r1"], hits[0]["r2"]), 2, 1e-9, "ellipse minor")
	var ball := CadaclysmSurface.sphere(xy, 5)
	hits = CadaclysmSurface.plane(CadaclysmFrame.xy(Vector3(0, 0, 3))).intersect(ball, 1e-9)
	eq(fg_kinds(hits), ["circle"])
	if hits != null and hits.size() == 1:
		near(hits[0]["radius"], 4, 1e-9, "circle radius")
		near(hits[0]["frame"].raw[2], 3, 1e-9, "circle height")
	hits = CadaclysmSurface.plane(CadaclysmFrame.xy(Vector3(0, 0, 5))).intersect(ball, 1e-9)
	eq(fg_kinds(hits), ["point"])
	if hits != null and hits.size() == 1:
		ok(all_near(hits[0]["raw_point"], [0, 0, 5], 1e-6) and hits[0]["tangent"], "tangent point")
	hits = CadaclysmSurface.plane(CadaclysmFrame.xy(Vector3(0, 0, 6))).intersect(ball, 1e-9)
	ok(hits != null and hits.size() == 0, "a plane past the sphere: %s %s" % [hits, Cadaclysm.last_error()])
	hits = ball.intersect(CadaclysmSurface.sphere(CadaclysmFrame.xy(Vector3(0, 0, 6)), 5), 1e-9)
	eq(fg_kinds(hits), ["circle"])
	if hits != null and hits.size() == 1:
		near(hits[0]["radius"], 4, 1e-9, "two spheres")
	eq(fg_kinds(CadaclysmSurface.plane(xy).intersect(CadaclysmSurface.plane(xy), 1e-9)), ["coincident"])
	refused(func(): return CadaclysmSurface.sphere(xy, -1).intersect(ball, 1e-9), "surface_intersect: ")

	# 3. Distance between chosen faces, edges and vertices.
	var a := CadaclysmSolid.cuboid(2, 2, 2)
	var b := a.translate(5, 0, 0)
	var fa := fg_face_toward(a, [1, 0, 0])
	var fb := fg_face_toward(b, [-1, 0, 0])
	var d = a.entity_distance("face", fa, b, "face", fb, 1e-6)
	if ok(d != null, "entity_distance: " + Cadaclysm.last_error()):
		near(d["distance"], 3, 1e-6, "face-face")
		near(d["raw_point_a"][0], 1, 1e-9, "point_a")
		near(d["raw_point_b"][0], 4, 1e-9, "point_b")
		ok(not is_nan(d["parameters_a"][0]) and d["refined"], "face parameters, refined")
	near(a.entity_distance("face", fa, a, "face", fg_face_toward(a, [-1, 0, 0]), 1e-6)["distance"], 2, 1e-6, "own faces")
	var side := fg_line_edge(a, [1, NAN, NAN], [0, 0, 1])
	d = a.entity_distance("edge", side, b, "face", fb, 1e-6)
	if ok(d != null, "edge-face: " + Cadaclysm.last_error()):
		near(d["distance"], 3, 1e-9, "edge-face")
		ok(not is_nan(d["parameters_a"][0]), "edge parameter")
	near(a.entity_distance("body", 0, b, "body", 0, 1e-6)["distance"], 3, 1e-6, "body-body")
	refused(func(): return a.entity_distance("face", 99, b, "body", 0), "entity_distance: ")

	# 4. Reference planes, axes and points off a cube.
	var cube := a
	var top := fg_face_toward(a, [0, 0, 1])
	var e := fg_line_edge(cube, [NAN, 1, 1], [1, 0, 0])
	var f := cube.frame_at_angle(e, 0, top)
	ok(all_near(f.raw.slice(9), [0, 0, 1], 1e-12), "at 0: %s" % f.raw)
	f = cube.frame_at_angle(e, PI / 2, top)
	ok(absf(absf(f.raw[10]) - 1) < 1e-12 and absf(f.raw[1] - 1) < 1e-12, "at pi/2: %s" % f.raw)
	var t := cube.frame_tangent(top, [0.3, 0.2, 5])
	ok(absf(t.raw[2] - 1) < 1e-12 and all_near(t.raw.slice(9), [0, 0, 1], 1e-12), "tangent: %s" % t.raw)
	var other := fg_line_edge(cube, [NAN, -1, 1], [1, 0, 0])
	f = cube.frame_through_edges(e, other)
	ok(absf(absf(f.raw[11]) - 1) < 1e-12 and absf(f.raw[2] - 1) < 1e-12, "through edges: %s" % f.raw)
	near(absf(cube.frame_normal_to_edge(e, 0.5).raw[9]), 1, 1e-12, "normal to edge")
	var axis: PackedFloat64Array = CadaclysmFrame.axis_of_planes(CadaclysmFrame.xy(Vector3(0, 0, 1)), CadaclysmFrame.xz(Vector3(0, 2, 0))).values
	ok(all_near(axis.slice(1, 3), [2, 1], 1e-12) and absf(absf(axis[3]) - 1) < 1e-12, "axis_of_planes: %s" % axis)
	refused(func(): return CadaclysmFrame.axis_of_planes(xy, CadaclysmFrame.xy(Vector3(0, 0, 1))), "axis_of_planes: ")
	near(cube.axis_normal(top, [0.1, 0.1, 9]).values[5], 1, 1e-12, "axis_normal")
	var p := CadaclysmFrame.point_three_planes(CadaclysmFrame.xy(Vector3(0, 0, 1)), CadaclysmFrame.yz(Vector3(2, 0, 0)), CadaclysmFrame.xz(Vector3(0, 3, 0)))
	ok(all_near(p, [2, 3, 1], 1e-12), "point_three_planes: %s" % p)
	ok(all_near(cube.point_edge_plane(e, CadaclysmFrame.yz(Vector3(0.25, 0, 0))), [0.25, 1, 1], 1e-12), "point_edge_plane")
	var across := fg_line_edge(cube, [1, NAN, 1], [0, 1, 0])
	ok(all_near(cube.point_edge_edge(e, across, 1e-9), [1, 1, 1], 1e-12), "point_edge_edge")
	refuses(func(): return cube.point_edge_edge(e, other, 1e-9), "parallel")
	var tube := CadaclysmSolid.cylinder(2, 3)
	var circle := -1
	for i in tube.edge_rows.size():
		if tube.edge_rows[i].kind == "circle":
			circle = i
			break
	ok(all_near(tube.point_centre(circle).slice(0, 2), [0, 0], 1e-12), "point_centre")
	near(absf(tube.axis_of_edge(circle).values[5]), 1, 1e-12, "circle axis")
	var tw := -1
	for i in tube.face_count:
		if tube.face_geometry(i).kind == "cylinder":
			tw = i
	t = tube.frame_tangent(tw, [5, 0, 1])
	ok(absf(t.raw[0] - 2) < 1e-9 and all_near(t.raw.slice(9), [1, 0, 0], 1e-9), "tangent to the tube: %s" % t.raw)

# wrap, CadaclysmSolid.wrapped and mesh_clash: the Python reference's figures.
func wrap_box(lo: Array, hi: Array) -> CadaclysmTriangleMesh:
	var points := []
	for i in 8:
		points.append([hi[0] if i & 1 else lo[0], hi[1] if i & 2 else lo[1], hi[2] if i & 4 else lo[2]])
	return CadaclysmTriangleMesh.create(points, [[0, 2, 1], [1, 2, 3], [4, 5, 6], [5, 7, 6], [0, 1, 4], [1, 5, 4], [2, 6, 3],
		[3, 6, 7], [0, 4, 2], [2, 4, 6], [1, 3, 5], [3, 7, 5]])

func test_wrap_mesh_clash():
	var a := CadaclysmSolid.cuboid(1, 1, 1)
	var b := a.translate(3, 0, 0)
	var w = CadaclysmBlacksmith.wrap([a, b])
	if ok(w != null, "wrap: " + Cadaclysm.last_error()):
		near(w.mass()["volume"], 4, 1e-9, "wrap of two boxes")
	w = CadaclysmBlacksmith.wrap([a, b], 0.5)
	if ok(w != null, "wrap 0.5: " + Cadaclysm.last_error()):
		near(w.mass()["volume"], 20, 1e-9, "wrap of two boxes, 0.5 out")
	w = a.wrapped(0.5)
	if ok(w != null, "wrapped: " + Cadaclysm.last_error()):
		near(w.mass()["volume"], 8, 1e-9, "a box wrapped 0.5 out")
	var bar_x := CadaclysmSolid.cuboid(3, 1, 1).translate(1.5, 0.5, 0.5)
	var bar_y := CadaclysmSolid.cuboid(1, 2, 1).translate(0.5, 2, 0.5)
	w = CadaclysmBlacksmith.wrap([bar_x, bar_y])
	if ok(w != null, "wrap L: " + Cadaclysm.last_error()):
		near(w.mass()["volume"], 7, 1e-9, "wrap of the L")
	w = CadaclysmBlacksmith.wrap([bar_x, bar_y], 0, NAN, PackedFloat64Array([0, 1, 0, 0, 1, 0]))
	if ok(w != null, "wrap L split: " + Cadaclysm.last_error()):
		near(w.mass()["volume"], 5, 1e-9, "wrap of the L split at y = 1")
	refused(func(): return CadaclysmBlacksmith.wrap([]), "wrap: no bodies")
	refused(func(): return CadaclysmBlacksmith.wrap([a], -1), "wrap: offset -1")

	var m0 := wrap_box([0, 0, 0], [1, 1, 1])
	var m1 := wrap_box([0.5, 0.5, 0.5], [1.5, 1.5, 1.5])
	var rows = CadaclysmBlacksmith.mesh_clash([m0, m1], null)
	if ok(rows != null and rows.size() == 1, "mesh_clash: %s %s" % [rows, Cadaclysm.last_error()]):
		eq([rows[0]["a"], rows[0]["b"], rows[0]["kind"]], [0, 1, "penetrating"])
		near(rows[0]["depth"], 0.5, 1e-12, "overlap depth")
		ok(rows[0]["crossings"] > 0, "overlap crossings")
	var near_box := wrap_box([1.2, 0, 0], [2.2, 1, 1])
	rows = CadaclysmBlacksmith.mesh_clash([m0], [near_box], 0.5)
	if ok(rows != null and rows.size() == 1, "mesh_clash two sets: %s %s" % [rows, Cadaclysm.last_error()]):
		eq([rows[0]["a"], rows[0]["b"], rows[0]["kind"]], [0, 0, "too_close"])
		near(rows[0]["distance"], 0.2, 1e-12, "gap")
		near(rows[0]["on_a"][0], 1, 1e-12, "on_a x")
		near(rows[0]["on_b"][0], 1.2, 1e-12, "on_b x")
		ok(rows[0]["triangle_a"] >= 0, "triangle_a")
	rows = CadaclysmBlacksmith.mesh_clash([m0], [near_box], 0.1)
	ok(rows != null and rows.size() == 0, "outside 0.1: %s" % [rows])
	rows = CadaclysmBlacksmith.mesh_clash([m0, m1], null, 0, NAN, PackedInt32Array([0, 1]))
	ok(rows != null and rows.size() == 0, "allowed: %s" % [rows])
	rows = CadaclysmBlacksmith.mesh_clash([wrap_box([0, 0, 0], [4, 4, 4]), wrap_box([1, 1, 1], [2, 2, 2])], null)
	if ok(rows != null and rows.size() == 1, "containment: %s %s" % [rows, Cadaclysm.last_error()]):
		eq([rows[0]["kind"], rows[0]["crossings"]], ["penetrating", 0])
		near(rows[0]["depth"], 2, 1e-12, "containment depth")
	refused(func(): return CadaclysmBlacksmith.mesh_clash([], null), "triangle_mesh_clash: an empty set")
	refused(func(): return CadaclysmBlacksmith.mesh_clash([m0, m1], null, -1), "triangle_mesh_clash: clearance -1")

func tb_line(a: Array, b: Array) -> CadaclysmNurbsCurve:
	return CadaclysmNurbsCurve.create([a, b], 1)

# The full circle of radius `r` about the origin in the XY plane: the rational quadratic of nine points.
func tb_circle(r: float) -> CadaclysmNurbsCurve:
	var w := sqrt(0.5)
	var pts := [[r, 0, 0], [r, r, 0], [0, r, 0], [-r, r, 0], [-r, 0, 0], [-r, -r, 0], [0, -r, 0], [r, -r, 0], [r, 0, 0]]
	return CadaclysmNurbsCurve.create(pts, 2, PackedFloat64Array([1, w, 1, w, 1, w, 1, w, 1]), PackedFloat64Array([0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1]))

func tb_coedges(solid: CadaclysmSolid, face: int) -> Array:
	var out := []
	for l in solid.face_loops(face):
		out.append_array(l["coedges"])
	return out

func test_topology_builder():
	# 1. A plate with a hole: shells, loops, flags, caps, coedges, incidence.
	var plate := CadaclysmSolid.extrude(CadaclysmProfile.rect(10, 6).with_hole(CadaclysmProfile.circle(1)), XY, 2)
	var shells = plate.shells()
	eq(shells.size(), 1)
	eq(shells[0]["kind"], "outer")
	eq(Array(shells[0]["faces"]), range(plate.face_count))
	var top: int = plate.faces().planar().max(UP).one()
	eq(plate.face_shell(top), 0)
	var loops = plate.face_loops(top)
	eq(loops.size(), 2)
	var kinds_found := [loops[0]["kind"], loops[1]["kind"]]
	kinds_found.sort()
	eq(kinds_found, ["inner", "outer"])
	var inner = loops[0] if loops[0]["kind"] == "inner" else loops[1]
	var outer = loops[0] if loops[0]["kind"] == "outer" else loops[1]
	var inner_edges := Array(inner["edges"])
	inner_edges.sort()
	var by_query := Array(plate.edges().inner_loops(CadaclysmQuery.faces().planar().max(UP)).all())
	by_query.sort()
	eq(inner_edges, by_query)
	ok(by_query.size() > 0, "the hole has edges")
	eq(plate.face_flags(top)["cap"], "end")
	var bottom: int = plate.faces().planar().min(UP).one()
	eq(plate.face_flags(bottom)["cap"], "start")
	eq(plate.faces().cap("any").all().size(), 2)
	eq(plate.faces().cap("end").all(), PackedInt64Array([top]))
	eq(plate.vertices().shell(0).all().size(), plate.vertex_count)
	var coedges: Array = outer["coedges"]
	for k in coedges.size():
		ok(coedges[k]["edge"] != null, "coedge %d has an edge" % k)
		eq(coedges[k]["trim_type"], "mated")
		eq(coedges[k]["end"], coedges[(k + 1) % coedges.size()]["start"], "coedge %d meets the next" % k)
	var e: int = outer["edges"][0]
	var verts := plate.edge_vertices(e)
	eq(verts.size(), 2)
	for v in verts:
		ok(plate.vertex_edges(v).has(e), "vertex %d has edge %d" % [v, e])
	ok(plate.coedge_curve(top, outer["index"], 0) is CadaclysmNurbsCurve)
	ok(plate.coedge_pcurve(top, outer["index"], 0) is CadaclysmNurbsCurve)
	refused(func(): return plate.face_flags(99), "face_flags: ")

	# 2. A cylinder's wall is periodic and has a seam.
	var cyl := CadaclysmSolid.cylinder(1, 2)
	var wall: int = cyl.faces().cylindrical().one()
	var flags = cyl.face_flags(wall)
	eq(flags["periodic_u"], true)
	near(flags["period_u"], 2 * PI, 1e-12, "period_u")
	eq(flags["periodic_v"], false)
	eq(flags["period_v"], null)
	var seams := tb_coedges(cyl, wall).filter(func(c): return c["trim_type"] == "seam")
	ok(seams.size() > 0, "a seam coedge")
	if seams.size() > 0:
		eq(cyl.edge_flags(seams[0]["edge"])["seam"], true)

	# 3. A cone's apex is a singular, degenerate coedge with no edge.
	var cone := CadaclysmSolid.cone(1, 2)
	var apex := tb_coedges(cone, cone.faces().conical().one()).filter(func(c): return c["degenerate"] and c["trim_type"] == "singular" and c["edge"] == null)
	ok(apex.size() > 0, "an apex coedge")

	# 4. A plane face with a rectangle outside and a circle hole.
	var sides := [
		tb_line([-2, -1, 0], [2, -1, 0]), tb_line([2, -1, 0], [2, 1, 0]),
		tb_line([2, 1, 0], [-2, 1, 0]), tb_line([-2, 1, 0], [-2, -1, 0])]
	var plane := PackedFloat64Array([0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, NAN, NAN])
	var face := CadaclysmSolid.face_from_surface(0, plane, [sides, [tb_circle(0.5)]])
	ok(face != null)
	if face != null:
		eq(face.face_count, 1)
		var area: float = face.face_area(0)["area"]
		near(area, 8 - PI / 4, 8e-9, "face area")
		var via := CadaclysmSolid.face_from(face.face_geometry(0), [sides, [tb_circle(0.5)]])
		ok(via != null)
		if via != null:
			near(via.face_area(0)["area"], area, 1e-9, "face_from area")
	refused(func(): return CadaclysmSolid.face_from_surface(0, plane, []), "face_from: no loops")

	# 5. Take a cube apart and sew it together again.
	var cube := CadaclysmSolid.cuboid(2, 2, 2)
	var sheets := []
	for f in cube.face_count:
		var face_loops := []
		for l in cube.face_loops(f):
			var curves := []
			for c in l["coedges"]:
				curves.append(cube.coedge_curve(f, l["index"], c["index"]))
			face_loops.append(curves)
		sheets.append(CadaclysmSolid.face_from_face(cube, f, face_loops))
	var rebuilt := CadaclysmSolid.solid_from_faces(sheets)
	ok(rebuilt != null)
	if rebuilt != null:
		eq(rebuilt.face_count, 6)
		eq(rebuilt.edge_rows.size(), 12)
		eq(rebuilt.vertex_count, 8)
		var rs = rebuilt.shells()
		eq(rs.size(), 1)
		eq(rs[0]["kind"], "outer")
		near(rebuilt.mass()["volume"], 8, 8e-9, "rebuilt volume")
	var shell_only := CadaclysmSolid.shell_from_faces(sheets)
	ok(shell_only != null and shell_only.face_count == 6)

	# 6. Five faces of six leave four edges unpaired.
	refused(func(): return CadaclysmSolid.solid_from_faces(sheets.slice(0, 5)), "solid_from_faces: 4 edges are unpaired")

	# 7. Wire bodies.
	var wire := CadaclysmSolid.wire_from([tb_line([-1, 0, 0], [0, 0, 0]), tb_line([0, 0, 0], [1, 0, 0]), tb_line([0, 0, 0], [0, 1, 0])])
	ok(wire != null)
	if wire != null:
		eq(wire.edge_rows.size(), 3)
		eq(wire.vertex_count, 4)
		eq(wire.shells(), [])
		eq(wire.edge_flags(0)["faces"], 0)
		var message := refuses(func(): return wire.join(cube), "")
		ok(message.contains("a wire body (edges, no faces) cannot take part in a boolean"), message)
	var piece := CadaclysmSolid.edge_from(tb_line([0, 0, 0], [4, 0, 0]), 0.25, 0.75)
	ok(piece != null)
	if piece != null:
		eq(piece.edge_rows.size(), 1)
		eq(piece.vertex_count, 2)

	# 8. The query steps write the kernel's JSON and read it back.
	var cases := [
		[CadaclysmQuery.edges().inner_loops(CadaclysmQuery.faces().planar()), '{"edges":[{"inner_loops":{"faces":[{"kind":"plane"}]}}]}'],
		[CadaclysmQuery.vertices().outer_loop(CadaclysmQuery.faces().planar()), '{"vertices":[{"outer_loop":{"faces":[{"kind":"plane"}]}}]}'],
		[CadaclysmQuery.faces().shell("void"), '{"faces":[{"shell":"void"}]}'],
		[CadaclysmQuery.faces().cap("end"), '{"faces":[{"cap":"end"}]}'],
		[CadaclysmQuery.vertices().shell(0), '{"vertices":[{"shell":0}]}'],
	]
	for c in cases:
		eq(c[0].to_json(), c[1])
		eq(CadaclysmQuery.from_json(c[1]).to_json(), c[1])

func tw_top(s: CadaclysmSolid) -> int:
	return s.faces().planar().max(UP).one()

func test_typed_attributes_on_every_holder():
	var b := CadaclysmSolid.cuboid(1, 2, 3)
	var s1 := b.with_attribute("mass", 2.5)
	eq(s1.attribute("mass"), "2.5", "the string reader reads the text form")
	eq(s1.attribute_value("mass"), {"kind": "number", "text": "2.5", "number": 2.5, "numbers": PackedFloat64Array()})
	var s2 := s1.with_edge_attribute(11, "role", "datum")
	var s3 := s2.with_vertex_attribute(7, "at", {"point": [1, 2, 3]})
	var s4 := s3.with_face_attribute(2, "normal", {"vector": [0, 0, 1]})
	eq(s4.edge_attribute(11, "role")["text"], "datum")
	eq(s4.edge_attribute(11, "role")["kind"], "text")
	var at = s4.vertex_attribute(7, "at")
	eq(at["kind"], "point")
	eq(at["numbers"], PackedFloat64Array([1, 2, 3]))
	eq(at["text"], "[1,2,3]")
	eq(s4.face_attribute(2, "normal"), "[0,0,1]")
	eq(s4.face_attribute_value(2, "normal")["kind"], "vector")
	eq(s4.edge_attribute(0, "role"), null, "none is no error")
	var on_edge := s4.edge_attributes(11)
	eq(on_edge.keys(), ["role"])
	eq(s4.vertex_attributes(7)["at"]["kind"], "point")
	# A value read back sets the same value.
	eq(b.with_vertex_attribute(7, "at", at).vertex_attribute(7, "at"), at)
	# The queries read them.
	eq(s4.edges().has_attribute("role").all(), PackedInt64Array([11]))
	eq(s4.edges().has_attribute_value("role", "datum").all(), PackedInt64Array([11]))
	eq(s4.vertices().has_attribute_value("at", {"point": [1, 2, 3]}).all(), PackedInt64Array([7]))
	eq(s4.faces().has_attribute_matching("normal", "[0,0,*").all(), PackedInt64Array([2]))
	# Removed.
	eq(s4.without_edge_attribute(11, "role").edge_attributes(11), {})
	eq(s4.without_vertex_attribute(7, "at").vertex_attributes(7), {})
	# Refusals by name.
	refused_as(func(): return b.with_edge_attribute(12, "role", "datum"), "with_entity_attribute: edge 12 is not one of the solid's 12")
	refused_as(func(): return b.with_attribute("m", NAN), "with_entity_attribute: the number NaN is not finite")
	refused_as(func(): return b.vertex_attributes(8), "entity_attribute_count: vertex 8 is not one of the solid's 8")
	refused(func(): return b.with_attribute("m", [1, 2]), "with_attribute: an attribute value is")

func test_topology_walks_round_a_box():
	var b := CadaclysmSolid.cuboid(2, 3, 4)
	var top := tw_top(b)
	eq(b.face_adjacent_faces(top).size(), 4)
	eq(b.face_edges(top).size(), 4)
	eq(b.vertex_faces(0).size(), 3)
	var partners = b.coedge_partners(top, 0, 0)
	eq(partners.size(), 1)
	ok(partners[0][0] != top, "the partner is on another face")
	eq(b.coedge_partners(partners[0][0], partners[0][1], partners[0][2]), [PackedInt64Array([top, 0, 0])])
	eq(b.topology_collect("edge", "solid").size(), 12, "the solid's edges")
	eq(b.topology_collect("vertex", "face", top).size(), 4, "the top's vertices")
	var coedges = b.topology_collect("coedge", "shell", 0)
	eq(coedges.size(), 24, "the shell's coedges")
	eq(coedges[0].size(), 3)
	var loops := []
	for f in 6:
		loops.append(PackedInt64Array([f, 0]))
	eq(b.topology_collect(4, 1, 0), loops, "the lump's loops")
	refused_as(func(): return b.topology_collect("face", "edge", 0), "topology_collect: topology: an edge holds no faces")
	refused(func(): return b.topology_collect("wire", "solid"), "topology_collect: what: wire is not a topology kind")
	refused_as(func(): return b.face_edges(6), "face_edges: topology: no face 6 -- the solid has 6")
	# Coincidence: the same box moved half along x shares its top's plane and overlaps it;
	# moved past it, shares the plane only.
	var half := b.translate(1, 0, 0)
	var far := b.translate(10, 0, 0)
	var up := b.translate(0, 0, 1)
	eq(b.faces_coincident(top, half, tw_top(half)), true)
	eq(b.faces_same_surface(top, far, tw_top(far)), true)
	eq(b.faces_coincident(top, far, tw_top(far)), false)
	eq(b.faces_same_surface(top, up, tw_top(up)), false)
	refused_as(func(): return b.faces_coincident(6, half, 0), "faces_coincident: the first face 6 is not one of the solid's 6")
	# Concavity at a parameter: every box edge is convex, a right angle.
	var e0: CadaclysmEdge = b.edge_rows[0]
	var at = b.edge_convexity_at(0, (e0.curve.t0 + e0.curve.t1) / 2)
	eq(at["kind"], "convex")
	near(at["angle"], PI / 2, 1e-6, "a right angle")
	eq(b.edge_is_smooth_manifold(0), false)
	refused_as(func(): return b.edge_is_smooth_manifold(12), "edge_is_smooth_manifold: edge 12 of 12")

func test_mesh_topology_of_an_unwelded_square_and_a_lone_triangle():
	var p := [[0, 0, 0], [1, 0, 0], [1, 1, 0], [1, 1, 0], [0, 1, 0], [0, 0, 0], [5, 0, 0], [6, 0, 0], [5, 1, 0]]
	var m := CadaclysmTriangleMesh.create(p, PackedInt32Array([0, 1, 2, 3, 4, 5, 6, 7, 8]))
	eq(m.topology_vertices().size(), 7)
	var of := m.topology_vertex_of()
	eq(of.size(), 9)
	eq([of[2], of[5]], [of[3], of[0]])
	var edges = m.topology_edges()
	eq(edges.size(), 8)
	var diagonal := -1
	for i in edges.size():
		if edges[i]["triangles"] == 2:
			diagonal = i
	eq(m.edge_triangles(diagonal), PackedInt64Array([0, 1]))
	eq(m.naked_edges().size(), 7)
	eq(m.disjoint_count(), 2)
	refused_as(func(): return m.edge_triangles(8), "triangle_mesh_edge_triangles: edge 8 of 8")

func test_query_space_and_attribute_steps():
	var cases := [
		[CadaclysmQuery.faces().within([1, 2, 3], 0.5), '{"faces":[{"within":{"to":[1,2,3],"radius":0.5}}]}'],
		[CadaclysmQuery.vertices().contains_point([0, 0, 4]), '{"vertices":[{"within":{"to":[0,0,4],"radius":0}}]}'],
		[CadaclysmQuery.edges().intersects_line([0, 0, 0], UP), '{"edges":[{"intersects_line":{"origin":[0,0,0],"dir":[0,0,1]}}]}'],
		[CadaclysmQuery.edges().intersects_line([0, 0, 0], RIGHT_X, 0.01), '{"edges":[{"intersects_line":{"origin":[0,0,0],"dir":[1,0,0],"tol":0.01}}]}'],
		[CadaclysmQuery.faces().on_axis([1, 0, 0], UP), '{"faces":[{"on_axis":{"origin":[1,0,0],"dir":[0,0,1]}}]}'],
		[CadaclysmQuery.faces().intersects_plane([0, 0, 1.5], UP), '{"faces":[{"intersects_plane":{"origin":[0,0,1.5],"normal":[0,0,1]}}]}'],
		[CadaclysmQuery.faces().on_plane([0, 0, 4], UP), '{"faces":[{"on_plane":{"origin":[0,0,4],"normal":[0,0,1]}}]}'],
		[CadaclysmQuery.edges().in_front_of([0, 0, 0], RIGHT_X, 0.5), '{"edges":[{"in_front_of":{"origin":[0,0,0],"normal":[1,0,0],"tol":0.5}}]}'],
		[CadaclysmQuery.faces().matching(CadaclysmQuery.faces().planar().max(UP)), '{"faces":[{"matching":{"faces":[{"kind":"plane"},{"max":{"dir":[0,0,1]}}]}}]}'],
		[CadaclysmQuery.edges().has_attribute("role"), '{"edges":[{"has_attribute":{"key":"role"}}]}'],
		[CadaclysmQuery.edges().has_attribute_value("role", "datum"), '{"edges":[{"has_attribute":{"key":"role","value":"datum"}}]}'],
		[CadaclysmQuery.faces().has_attribute_value("mass", 2.5), '{"faces":[{"has_attribute":{"key":"mass","value":2.5}}]}'],
		[CadaclysmQuery.vertices().has_attribute_value("at", {"point": [1, 2, 3]}), '{"vertices":[{"has_attribute":{"key":"at","value":[1,2,3]}}]}'],
		[CadaclysmQuery.faces().has_attribute_matching("name", "lid*"), '{"faces":[{"has_attribute":{"key":"name","pattern":"lid*"}}]}'],
	]
	for c in cases:
		eq(c[0].to_json(), c[1])
		eq(CadaclysmQuery.from_json(c[1]).to_json(), c[1])
	# The top of a 2x3x4 box is the one face on its plane.
	var b := CadaclysmSolid.cuboid(2, 3, 4)
	eq(b.faces().matching(CadaclysmQuery.faces().planar().max(UP)).all(), PackedInt64Array([tw_top(b)]))

func face_of_kind(solid: CadaclysmSolid, kind: String) -> int:
	return count_faces(solid, kind)[0]

func arc_points(r: float, z: float, sweep: float) -> CadaclysmNurbsCurve:
	var pts := []
	for i in 25:
		var a := sweep * i / 24.0
		pts.append([r * cos(a), r * sin(a), z])
	return CadaclysmNurbsCurve.through(pts, 3)

func test_surface_continuity_a_guided_patch_passes_through_a_point_and_a_curve():
	var strips: Array = pentagon_strips()[1]
	var boundaries := []
	for s in strips:
		boundaries.append([s, "v0", 1])
	var top := [0.0, 0.0, 0.2]
	var fill := CadaclysmSolid.n_sided_patch_guided(boundaries, [], [top], 1.0, 1e-6)
	var r: CadaclysmPatchReport = fill.patch_report
	eq(r.faces, 5)
	ok(r.guides < 1e-3 and r.boundary.angle < deg_to_rad(0.1), str(r))
	var best := INF
	for f in 5:
		best = minf(best, fill.points_deviation(f, [top], 1e-3).max)
	ok(best < 1e-3, str(best))
	var guide := CadaclysmNurbsCurve.through([[-0.5, -0.1, 0.05], [0.0, 0.0, 0.2], [0.5, 0.1, 0.05]], 2)
	ok(CadaclysmSolid.n_sided_patch_guided(boundaries, [guide], [], 1.0, 1e-6).patch_report.guides < 1e-3)
	eq(CadaclysmSolid.n_sided_patch_guided(boundaries, [], null, 1.0, 1e-6).patch_report.guides, 0.0)
	eq(CadaclysmSolid.n_sided_patch(boundaries, 1.0, 1e-6).patch_report.guides, 0.0)
	refuses_as(func(): return CadaclysmSolid.n_sided_patch_guided(boundaries, [], [[NAN, 0, 0]], 1.0, 1e-6), "n_sided_patch_guided: ")

func test_surface_continuity_a_loft_matched_to_a_sphere_and_a_network_matched_to_a_cylinder():
	var ball := CadaclysmSolid.sphere(50)
	var face := face_of_kind(ball, "sphere")
	var lat := deg_to_rad(30.0)
	var sweep := deg_to_rad(120.0)
	var sections := [arc_points(50 * cos(lat), 50 * sin(lat), sweep), arc_points(28, 62, sweep), arc_points(16, 85, sweep)]
	var sheet := CadaclysmSolid.loft_matched(sections, {"solid": ball, "face": face, "level": 2}, null)
	var start: CadaclysmContinuity = sheet.match_report[0]
	var end_: CadaclysmContinuity = sheet.match_report[1]
	ok(start.gap < 0.01 and start.angle < deg_to_rad(0.1) and start.curvature < 0.002, str(start))
	ok(end_.samples == 0 and end_.gap == 0.0, str(end_))
	ok(CadaclysmSolid.loft_matched(sections, [ball, face], null).match_report[0].angle < deg_to_rad(0.1))
	refuses_as(func(): return CadaclysmSolid.loft_matched(sections, [ball, 99], null), "loft_matched: ")
	refuses_as(func(): return CadaclysmSolid.loft_matched(sections, {"solid": ball, "face": face, "g": 2}, null),
		"loft_matched: a face match has unknown keys ['g']")
	eq(CadaclysmSolid.cuboid(1, 1, 1).match_report, null)
	var r := 40.0
	var can := CadaclysmSolid.cylinder(r, 100)
	var wall := face_of_kind(can, "cylinder")
	var heights := [10.0, 50.0, 90.0]
	var v_curves := []
	for h in heights:
		var pts := []
		for i in 9:
			var y := 25.0 * i / 8.0
			pts.append([sqrt(r * r - y * y), y, h])
		v_curves.append(CadaclysmNurbsCurve.through(pts, 3))
	var u_curves := []
	for y in [0.0, 12.5, 25.0]:
		var pts := []
		for h in heights:
			pts.append([sqrt(r * r - y * y), y, h])
		u_curves.append(CadaclysmNurbsCurve.through(pts, 2))
	var net := CadaclysmSolid.network_surface_matched(u_curves, v_curves, [[can, wall, 2]], 1e-6)
	var side: CadaclysmContinuity = net.match_report[0]
	ok(side.gap < 0.01 and side.angle < deg_to_rad(0.1) and side.curvature < 0.1 / r, str(side))
	eq(net.match_report.size(), 4)
	ok(net.sheet_error < 0.01, str(net.sheet_error))
	refuses_as(func(): return CadaclysmSolid.network_surface_matched(u_curves, v_curves, [null, null, null, null, null], 1e-6),
		"network_surface_matched: at most four sides")

func test_surface_continuity_face_curvature_slope_deviation_and_tangent_plane():
	var ring := CadaclysmSolid.torus(40, 10)
	var k := ring.face_curvature_at(face_of_kind(ring, "torus"), [60, 0, 0])
	near(k.max, 0.1, 1e-9)
	near(k.min, 1.0 / 50, 1e-9)
	near(k.gaussian, 1.0 / 500, 1e-12)
	refuses_as(func(): return ring.face_curvature_at(99, [0, 0, 0]), "face_curvature_at: ")
	var can := CadaclysmSolid.cylinder(10, 30)
	var wall := face_of_kind(can, "cylinder")
	var c := can.face_curvature_at(wall, Vector3(20, 0, 12))
	ok(absf(c.max - 0.1) < 1e-9 and absf(c.min) < 1e-9 and absf(c.mean - 0.05) < 1e-9 and absf(c.point[0] - 10) < 1e-9, str(c))
	var m := can.face_curvature_map(wall, 0)
	ok(absf(m.max.min - 0.1) < 1e-9 and absf(m.max.max - 0.1) < 1e-9 and absf(m.radius - 10) < 1e-9, str(m))
	var s := can.face_slope(wall, [0, 0, 1], 8)
	ok(absf(s.angle.min - PI / 2) < 1e-9 and absf(s.angle.max - PI / 2) < 1e-9, str(s))
	var d := can.points_deviation(wall, [[10.5, 0, 5], [0, 9.5, 10]], 0.1)
	ok(d.count == 2 and d.within == 0 and absf(d.high - 0.5) < 1e-9 and absf(d.low + 0.5) < 1e-9, str(d))
	var wider := CadaclysmSolid.cylinder(10.25, 30)
	var g := can.faces_deviation(wall, wider, face_of_kind(wider, "cylinder"), 8)
	ok(absf(g.max - 0.25) < 1e-9 and absf(g.high + 0.25) < 1e-9, str(g))
	var plane = null
	for e in can.edge_rows:
		plane = can.face_tangent_plane_at_edge(wall, e, 0.5)
		if plane != null:
			break
	ok(plane != null, "a rim of the wall")
	ok(absf(plane.normal[2]) < 1e-9 and absf(plane.tangent[2]) < 1e-9 and absf(absf(plane.inward[2]) - 1) < 1e-9, str(plane))
	refuses_as(func(): return can.face_slope(wall, [0, 0, 0]), "face_slope: ")
	refuses_as(func(): return can.points_deviation(wall, []), "points_deviation: ")

func test_surface_continuity_the_curvature_rate_of_a_parabola():
	var parabola := CadaclysmNurbsCurve.create([[-1, 1, 0], [0, -1, 0], [1, 1, 0]], 2)
	near(parabola.curvature_derivative(0.75), -1.5, 1e-9)
	ok(is_nan(parabola.curvature_derivative(99)))
	var a := CadaclysmNurbsCurve.through([[0, 0, 0], [2, 0.5, 0.2], [4, 1.5, 1.0], [5, 3, 2]])
	var b := CadaclysmNurbsCurve.through([[9, 6, 1], [9.5, 8, 0], [11, 9, -1.5], [13, 9.5, -1]])
	ok(CadaclysmNurbsCurve.blend(a, true, b, false, 3) != null)

# Face blends, hold-line and styled blends: Python's test_face_blend_rolls_across_a_set_along_a_law.
# A floor in two patches (x from -2 to 1.25 and 1.25 to 4, y 0 to 10) joined into one body, and a
# wall x = 0 (z from -2 to 4) crossing it.
func blend_floor_and_wall() -> Array:
	var halves := []
	for xs in [[-2, 1.25], [1.25, 4]]:
		halves.append(CadaclysmSolid.loft_curves([segment([xs[0], 0, 0], [xs[0], 10, 0]), segment([xs[1], 0, 0], [xs[1], 10, 0])], 1))
	var joined = CadaclysmSolid.join_sheets(halves, 1e-6)
	var report: CadaclysmJoinReport = joined[1]
	eq(report.sewn, 1)
	var wall := CadaclysmSolid.loft_curves([segment([0, 0, -2], [0, 10, -2]), segment([0, 0, 4], [0, 10, 4])], 1)
	return [joined[0], wall]

func test_face_blend_rolls_across_a_set_along_a_law():
	var pair := blend_floor_and_wall()
	var floor_: CadaclysmSolid = pair[0]
	var wall: CadaclysmSolid = pair[1]
	var both := PackedInt64Array([0, 1])
	var one := PackedInt64Array([0])
	var found = null
	for flips in [[false, false], [true, false], [false, true], [true, true]]:
		var got = CadaclysmSolid.face_blend(floor_, both, wall, one, 1.0, flips[0], flips[1], -1, PackedFloat64Array(), 1e-3)
		if got == null:
			continue
		var ra: CadaclysmNurbsCurve = got[1]
		var rb: CadaclysmNurbsCurve = got[2]
		if ra.point(ra.domain[0])[0] > 0 and rb.point(rb.domain[0])[2] > 0:
			found = flips
			break
	ok(found != null, "a side with the ball in the corner")
	if found == null:
		return
	var fa: bool = found[0]
	var fb: bool = found[1]
	# a radius from 1 to 1.5: the rail on the floor runs 1 to 1.5 from the wall, past the patches' seam at 1.25
	var law = CadaclysmSolid.face_blend(floor_, both, wall, one, [[0, 1], [1, 1.5]], fa, fb, -1, PackedFloat64Array(), 1e-3)
	ok(law != null, "the law's blend")
	if law == null:
		return
	var sheet: CadaclysmSolid = law[0]
	var rail: CadaclysmNurbsCurve = law[1]
	var xs := [rail.point(rail.domain[0])[0], rail.point(rail.domain[1])[0]]
	xs.sort()
	near(xs[0], 1.0, 1e-3, "the law's first radius")
	near(xs[1], 1.5, 1e-3, "the law's last radius")
	ok(sheet.sheet_error >= 0 and sheet.sheet_error <= 1e-3, "sheet_error %s" % sheet.sheet_error)
	# a hold line on the floor at x = 1.5 sets the radius: 1.5
	var hold := segment([1.5, 1, 0], [1.5, 9, 0])
	var held = CadaclysmSolid.hold_line_blend(floor_, both, hold, wall, one, fa, fb, 1e-3)
	ok(held != null, "the hold-line blend")
	if held != null:
		var rb: CadaclysmNurbsCurve = held[2]
		near(rb.point(rb.domain[0])[2], 1.5, 1e-3, "the wall rail's start")
		near(rb.point(rb.domain[1])[2], 1.5, 1e-3, "the wall rail's end")
	# the styled blend between two hold lines leaves each face along it
	var other := segment([0, 1, 1.5], [0, 9, 1.5])
	var styled := CadaclysmSolid.styled_blend(floor_, both, hold, wall, one, other, 2)
	ok(styled != null and styled.face_count == 1, "the styled blend is one face")
	refused(func(): return CadaclysmSolid.styled_blend(floor_, both, hold, wall, one, other, 3), "styled_blend: ")
	refused(func(): return CadaclysmSolid.face_blend(floor_, both, wall, one, [[0, 1], [0, 2]]), "face_blend: ")

# Python's test_blends_labelled_and_made_again_in_the_other_order, and notch as a feature kind.
func test_blends_labelled_and_made_again_in_the_other_order():
	var block := CadaclysmSolid.cuboid(30, 20, 12)
	var rounded := block.fillet([fg_line_edge(block, [NAN, -10, 6], [1, 0, 0])], 3)
	var two := rounded.fillet([fg_line_edge(rounded, [NAN, 10, -6], [1, 0, 0])], 1)
	var rounds := count_faces(two, "cylinder")
	eq(rounds.size(), 2)
	if rounds.size() != 2:
		return
	var labelled := two.label_blends()
	var sizes := []
	for f in rounds:
		eq(labelled.face_attribute(f, "blend"), "round")
		sizes.append(float(labelled.face_attribute(f, "blend_size")))
	sizes.sort()
	near(sizes[0], 1.0, 1e-9, "the small round's size")
	near(sizes[1], 3.0, 1e-9, "the large round's size")
	for f in two.face_count:
		if not rounds.has(f):
			eq(labelled.face_attribute(f, "blend"), null)
	eq(two.label_blends(PackedStringArray(["chamfer"])).face_attribute(rounds[0], "blend"), null)
	eq(two.label_blends(PackedStringArray(["notch"])).face_attribute(rounds[0], "blend"), null)
	eq(two.detect_features(PackedStringArray(["notch"])).size(), 0)
	refused(func(): return two.label_blends(PackedStringArray(["hole"])), "label_blends: ")
	var swapped := two.reorder_blends(rounds[0], rounds[1])
	ok(swapped.is_watertight())
	eq(swapped.face_count, two.face_count)
	var v: float = two.mass()["volume"]
	near(swapped.mass()["volume"], v, 1e-9 * v, "the volume")
	refused(func(): return two.reorder_blends(rounds[0], rounds[0]), "reorder_blends: ")

# Python's checksum tests: the two cross-language pins as 16 hex digits, equal for the same
# input, changed by an edit, and a memory estimate that grows with the model.
func test_checksums_and_memory_estimates():
	var a := CadaclysmSolid.cuboid(10, 20, 30)
	eq("%016x" % a.checksum(), "415cebe0585515b8")
	eq(CadaclysmSolid.cuboid(10, 20, 30).checksum(), a.checksum())
	ok(a.translate(0, 0, 1e-9).checksum() != a.checksum(), "a move changes the checksum")
	eq(a.with_attribute("material", "steel").checksum(), a.checksum())
	ok(a.memory_estimate() > 0, "solid memory_estimate")
	var positions := [[0, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1]]
	var triangles := [[0, 2, 1], [0, 1, 3], [0, 3, 2], [1, 2, 3]]
	var tet := CadaclysmTriangleMesh.create(positions, triangles)
	eq("%016x" % tet.checksum(), "25f336327969b5b8")
	eq(CadaclysmTriangleMesh.create(positions, triangles).checksum(), tet.checksum())
	ok(tet.memory_estimate() > 0, "mesh memory_estimate")
	var pts := [[0, 0, 0], [1, 2, 0], [3, 1, 0], [4, 3, 1]]
	var curve := CadaclysmNurbsCurve.create(pts, 3)
	eq(CadaclysmNurbsCurve.create(pts, 3).checksum(), curve.checksum())
	ok(CadaclysmNurbsCurve.create([[0, 0, 0], [1, 2, 0], [3, 1, 0.5], [4, 3, 1]], 3).checksum() != curve.checksum(), "a moved point changes the curve's checksum")
	var line := CadaclysmNurbsCurve.create([[0, 0, 0], [1, 0, 0]], 1)
	var long := []
	for i in 40:
		long.append([i, sin(i * 0.3), 0])
	var big := CadaclysmNurbsCurve.create(long, 3)
	ok(line.memory_estimate() > 0 and big.memory_estimate() > line.memory_estimate(), "%d vs %d" % [big.memory_estimate(), line.memory_estimate()])
	var net := [[0, 0, 0], [0, 1, 0], [1, 0, 0], [1, 1, 1]]
	var surface := CadaclysmNurbsSurface.create(net, Vector2i(2, 2), 1, 1)
	eq(CadaclysmNurbsSurface.create(net, Vector2i(2, 2), 1, 1).checksum(), surface.checksum())
	ok(CadaclysmNurbsSurface.create([[0, 0, 0], [0, 1, 0], [1, 0, 0], [1, 1, 2]], Vector2i(2, 2), 1, 1).checksum() != surface.checksum(), "a moved point changes the surface's checksum")
	ok(surface.memory_estimate() > 0, "surface memory_estimate")

# ---- hatches as values: the figures test_cadaclysm_blacksmith.py pins ----

const HATCH_MINE := "*MINE, dash dot\n0, 0,0, 0,4, 6,-2,0,-2\n90, 1,0, 0,8\n"

func _hatch_plate() -> CadaclysmProfile:
	return CadaclysmProfile.rect(100, 60).translate(50, 30).with_hole(CadaclysmProfile.circle(10).translate(30, 30))

# [segment count, total length]. In doubles: Vector3 is float32, too coarse for the 1e-9 pins.
func _hatch_total(h: CadaclysmHatch) -> Array:
	var segs = h.segments()
	var total := 0.0
	for s in segs:
		var dx: float = s[3] - s[0]
		var dy: float = s[4] - s[1]
		var dz: float = s[5] - s[2]
		total += sqrt(dx * dx + dy * dy + dz * dz)
	return [segs.size(), total]

func _rel(got: float, want: float, what: String) -> void:
	near(got, want, 1e-9 * maxf(absf(want), 1.0), what)

func test_hatch_values():
	var plate := _hatch_plate()
	var h = plate.hatch("ANSI31")
	if not ok(h is CadaclysmHatch, "hatch: " + Cadaclysm.last_error()):
		return
	var tot := _hatch_total(h)
	eq(tot[0], 43)
	_rel(tot[1], 1789.8485299343522, "ANSI31 total")
	var ap = h.area_properties()
	_rel(ap.area, 5685.84073464102, "area")
	_rel(ap.area, 6000 - 100 * PI, "area = 6000 - 100 pi")
	_rel(ap.centroid[0], 51.10505826673956, "centroid x")
	_rel(ap.centroid[1], 30.0, "centroid y")
	_rel(ap.perimeter, 382.8318530717958, "perimeter")
	eq(h.curves_3d().size(), 2)
	eq(h.explode().size(), 45)
	var info: Dictionary = JSON.parse_string(h.info())
	eq(info["pattern"], "ANSI31")
	eq(int(info["loops"]), 2)
	eq(int(info["outer_loops"]), 1)
	eq(int(info["segments"]), 43)
	eq(info["solid"], false)
	_rel(h.profile().area_properties().area, 5685.84073464102, "profile area")

	eq(CadaclysmHatch.pat_names(HATCH_MINE), PackedStringArray(["MINE"]))
	var mine = plate.hatch("MINE", 0.5, 2.0, HATCH_MINE)
	tot = _hatch_total(mine)
	eq(tot[0], 89)
	_rel(tot[1], 783.5973511041998, "MINE total")
	eq(mine.pattern_pat(), "*MINE, dash dot\n0, 0,0, 0,4, 6, -2, 0, -2\n90, 1,0, 0,8\n")

	var moved = h.transform(CadaclysmTransform.translation([10, 20, 5]))
	tot = _hatch_total(moved)
	eq(tot[0], 43)
	_rel(tot[1], 1789.8485299343522, "moved total")
	var f = moved.frame()
	eq(f.raw, PackedFloat64Array([10, 20, 5, 1, 0, 0, 0, 1, 0, 0, 0, 1]))
	var big = h.transform(CadaclysmTransform.scale(ORIGIN, 2))
	tot = _hatch_total(big)
	eq(tot[0], 43)
	_rel(tot[1], 3579.6970598687044, "scaled total")
	_rel(big.area_properties().area, 4 * 5685.84073464102, "scaled area")

	var m := refuses(func(): return plate.hatch("BRICK"), "hatch_new: ")
	ok(m.contains("BRICK"), m)
	refused(func(): return plate.hatch("ANSI31", 0, 0), "hatch_new: ")

func test_hatch_read_3dm():
	var r := kernel_root()
	if r == "":
		print("      skipped: no repository checkout above the project, so no hatches.3dm")
		return
	var data := FileAccess.get_file_as_bytes(r.path_join("crates/cadaclysm-rhino3dm/tests/models/hatches.3dm"))
	eq(CadaclysmHatch.count_3dm(data), 6)
	var plate = CadaclysmHatch.read_3dm(data, 0)
	if not ok(plate is CadaclysmHatch, "read_3dm: " + Cadaclysm.last_error()):
		return
	var ap = plate.area_properties()
	_rel(ap.area, 5293.141652942297, "plate area")
	_rel(ap.area, 6000 - 225 * PI, "plate area = 6000 - 225 pi")
	_rel(ap.centroid[0], 50.0, "plate centroid x")
	_rel(ap.centroid[1], 30.0, "plate centroid y")
	_rel(CadaclysmHatch.read_3dm(data, 5).area_properties().area, 3000.0, "dashes area")
	refuses(func(): return CadaclysmHatch.read_3dm(data, 99), "hatch_read_3dm: ")

func test_hatch_sketch_and_page():
	var s := CadaclysmSketch.create()
	var p := []
	for q in [[0, 0], [100, 0], [100, 60], [0, 60]]:
		p.append(s.add_point(q[0], q[1]))
	for i in 4:
		s.add_line(p[i], p[(i + 1) % 4])
	var circle := s.add_circle(s.add_point(30, 30), 10)
	eq(s.add_region_hatch([80, 30], "ANSI31"), 0)
	var tot := _hatch_total(s.hatch(0))
	eq(tot[0], 43)
	_rel(tot[1], 1789.8485299343522, "region total")
	eq(s.add_boundary_hatch([circle], "ANSI37", 0, 2), 1)
	_rel(s.hatch(1).area_properties().area, 100 * PI, "boundary area")
	eq(s.hatch_count(), 2)
	ok(s.remove_hatch(0))
	eq(s.hatch_count(), 1)

	var page = CadaclysmPage.create("mm")
	ok(page.add_hatch_value(_hatch_plate().hatch("MINE", 0.5, 2.0, HATCH_MINE), [0, 0]), "add_hatch_value: " + Cadaclysm.last_error())
	var lines := []
	for line in page.dxf().split("\n"):
		lines.append(line.strip_edges())
	var at := -1
	for i in lines.size() - 1:
		if lines[i] == "2" and lines[i + 1] == "MINE":
			at = i
			break
	ok(at >= 0, "group 2 MINE")
	var custom := false
	for i in range(maxi(at, 0), lines.size() - 1):
		if lines[i] == "76" and lines[i + 1] == "2":
			custom = true
			break
	ok(custom, "group 76 = 2 after MINE")

# Python's test_coil_spiral_taper_and_sections, test_continuous_and_curved_domes,
# test_hole_series_tapped_end_and_through_an_assembly and test_slots_and_grooves, their figures.
func pr_face(s: CadaclysmSolid, axis: int, sign: float) -> int:
	var best := -1
	var at_best := -INF
	for f in s.face_count:
		var p = s.face_inner_point(f).point
		if p[axis] * sign > at_best:
			best = f
			at_best = p[axis] * sign
	return best

func pr_side(s: CadaclysmSolid, radius: float) -> int:
	for f in s.face_count:
		var p = s.face_inner_point(f).point
		if Vector2(p[0], p[1]).length() > 0.99 * radius:
			return f
	return -1

func pr_vol(s: CadaclysmSolid) -> float:
	return s.mass()["volume"]

func test_primitives_rows_coils_domes_series_slots_and_grooves():
	# Coils.
	var sq := CadaclysmProfile.coil_section("square", 2, 30, "on")
	if not ok(sq != null, Cadaclysm.last_error()):
		return
	var z := Vector3(0, 0, 1)
	var coil := CadaclysmSolid.coil(sq, Vector3.ZERO, z, 4, 2)
	near(pr_vol(coil), 240 * PI, 1e-4 * 240 * PI, "coil: square section")
	var flat := CadaclysmSolid.coil_shaped(sq, Vector3.ZERO, z, 0, 2, 0, 4)
	if not ok(flat != null, Cadaclysm.last_error()):
		return
	near(pr_vol(flat), 304 * PI, 1e-4 * 304 * PI, "coil_shaped: spiral")
	ok(flat.is_watertight(), "coil_shaped: spiral is watertight")
	var t := atan(0.25)
	near(pr_vol(CadaclysmSolid.coil_shaped(sq, Vector3.ZERO, z, 4, 2, t, 0)), 256 * PI, 1e-4 * 256 * PI, "coil_shaped: taper")
	near(pr_vol(CadaclysmSolid.coil_shaped(sq, Vector3.ZERO, z, 4, 2, -t, 0)), 224 * PI, 1e-4 * 224 * PI, "coil_shaped: taper in")
	refused(func(): return CadaclysmSolid.coil_shaped(sq, Vector3.ZERO, z, 4, 2, PI / 2, 0), "coil_shaped: the taper must be finite and inside")
	refused(func(): return CadaclysmProfile.coil_section("hexagon", 2, 30), "profile_coil_section: ")

	# Domes.
	var block := CadaclysmSolid.cuboid(20, 20, 10)
	var top := pr_face(block, 2, 1.0)
	var barrel := block.dome_with(top, 3, "elliptical", false, true, 1e-3)
	if not ok(barrel != null, Cadaclysm.last_error()):
		return
	near(pr_vol(barrel), 4800, 1e-6 * 4800, "dome_with: continuous")
	var puck := CadaclysmSolid.cylinder(10, 5)
	var curved := puck.dome(pr_side(puck, 10), 1.5, "elliptical", false, 1e-3)
	if not ok(curved != null, Cadaclysm.last_error()):
		return
	var want_curved := 500 * PI + (PI * 5 * 1.5 / 4) * 2 * PI * (10 + 4 * 1.5 / (3 * PI))
	near(pr_vol(curved), want_curved, 1e-6 * want_curved, "dome: on the side")

	# A tapped series.
	var slab := func(zz: float) -> CadaclysmSolid: return CadaclysmSolid.cuboid(20, 20, 5).translate(0, 0, zz)
	var tapped = CadaclysmSolid.hole_series_tapped([slab.call(12.5), slab.call(7.5), slab.call(2.5)], Vector3(0, 0, 15), Vector3(0, 0, -1),
		5.5, 5.5, 0, "M5", NAN, false)
	if not ok(tapped != null, Cadaclysm.last_error()):
		return
	eq(Array(tapped["roles"]), ["start", "middle", "end"])
	var want_tap := 2000 - PI * 2.1 * 2.1 * 5
	near(tapped["bodies"][2].mass()["volume"], want_tap, 1e-6 * want_tap, "hole_series_tapped: end")
	near(tapped["thread_depths"][2], 5.0, 1e-9, "hole_series_tapped: thread depth")
	ok(is_nan(tapped["thread_depths"][0]), "hole_series_tapped: the start has no thread")

	# A series through an assembly.
	var stack := CadaclysmAssembly.create("stack")
	var plate := CadaclysmSolid.cuboid(20, 20, 5)
	stack.place(plate, [0, 0, 10, 0, 1, 0, -1, 0, 0, 0, 0, 1], "top")
	stack.place(CadaclysmSolid.cuboid(16, 16, 5), at(0, 0, 5), "middle")
	stack.place(plate, at(0, 0, 0), "bottom")
	var drilled = stack.hole_series(Vector3(4, 0, 20), Vector3(0, 0, -1), 3, 3, 2)
	if not ok(drilled != null, Cadaclysm.last_error()):
		return
	eq(Array(drilled["parts"]), ["top", "middle", "bottom"])
	eq(Array(drilled["roles"]), ["start", "middle", "end"])
	near(drilled["entries"][0], 7.5, 1e-9, "assembly hole_series: start entry")
	near(drilled["entries"][2], 17.5, 1e-9, "assembly hole_series: end entry")
	var weighed = stack.mass_properties()["parts"]
	var want_outer := 2000 - PI * (1.5 * 1.5 + 1) * 5
	near(weighed[0]["volume"], want_outer, 1e-6 * want_outer, "assembly hole_series: top")
	near(weighed[2]["volume"], want_outer, 1e-6 * want_outer, "assembly hole_series: bottom")
	var want_mid := 1280 - PI * 1.5 * 1.5 * 5
	near(weighed[1]["volume"], want_mid, 1e-6 * want_mid, "assembly hole_series: middle")

	# Slots and grooves.
	var bar := CadaclysmSolid.cuboid(80, 40, 20)
	var btop := pr_face(bar, 2, 1.0)
	var slotted := bar.slot(btop, Vector3(0, 0, 10), Vector3(1, 0, 0), 40, "rectangular", PackedFloat64Array([6, 4]), 1e-3)
	if not ok(slotted != null, Cadaclysm.last_error()):
		return
	var want_slot := 64000 - 24 * 34 - 36 * PI
	near(pr_vol(slotted), want_slot, 1e-6 * want_slot, "slot: rectangular")
	var tee := bar.slot_through(btop, Vector3(0, 5, 10), Vector3(1, 0, 0), pr_face(bar, 0, -1.0), pr_face(bar, 0, 1.0), "t",
		PackedFloat64Array([4, 3, 10, 4]), 1e-3)
	if not ok(tee != null, Cadaclysm.last_error()):
		return
	near(pr_vol(tee), 64000 - 52 * 80, 1e-6 * 12000, "slot_through: T")
	refused(func(): return bar.slot(btop, Vector3(0, 0, 10), Vector3(1, 0, 0), 5, "rectangular", PackedFloat64Array([6, 4]), 1e-3),
		"slot: the length 5 is no longer than the width 6")
	var shaft := CadaclysmSolid.cylinder(20, 30)
	var grooved := shaft.groove(pr_side(shaft, 20), Vector3(0, 0, 15), "rectangular", PackedFloat64Array([4, 2]), 1e-3)
	if not ok(grooved != null, Cadaclysm.last_error()):
		return
	near(pr_vol(grooved), 12000 * PI - 304 * PI, 1e-6 * 12000 * PI, "groove: rectangular")
