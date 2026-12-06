//! Queries: which faces, edges or vertices of a solid, as a rule and not a set of ids.
//!
//! ```no_run
//! use cadaclysm_sdk::blacksmith::{Solid, Z};
//!
//! fn main() -> cadaclysm_sdk::Result<()> {
//!     let part = Solid::cuboid(40.0, 20.0, 10.0)?;
//!     let top = part.faces().planar().facing(Z).max(Z).one()?;
//!     let rim = part.edges().of(part.faces().planar().facing(Z)).convex().all()?;
//!     println!("top face {top}, {} rim edges", rim.len());
//!     Ok(())
//! }
//! ```
//!
//! A [`Query`] is immutable: every method takes it and returns the next one (clone to keep
//! a base). It carries its root ([`Query::faces`], [`Query::edges`], [`Query::vertices`])
//! and its steps, writes the canonical JSON the library reads ([`Query::to_json`]) and
//! reads it back ([`Query::from_json`]). `solid.faces()`, `solid.edges()` and
//! `solid.vertices()` give a [`BoundQuery`], which already holds its solid, so its
//! terminals take no argument. The terminals are `all` (every id, ascending, maybe none),
//! `one` (exactly one) and `first` (the lowest, at least one).
//!
//! Verbs that take ids accept a query wherever they take a face or an edge, or a list of
//! them (see [`FaceId`], [`FaceIds`] and [`EdgeIds`]); the query is resolved on the verb's
//! own solid. Composition takes free filters: `query::planar()` is bare steps for
//! [`not`](Query::not), [`and`](Query::and) and [`or`](Query::or).
//!
//! ```
//! use cadaclysm_sdk::blacksmith::{query, Query, Z};
//!
//! let q = Query::faces().planar().facing(Z).or([query::cylindrical().radius(3.0)]);
//! assert_eq!(
//!     q.to_json().unwrap(),
//!     r#"{"faces":[{"kind":"plane"},{"facing":{"dir":[0,0,1]}},{"or":[[{"kind":"cylinder"},{"radius":{"eq":3}}]]}]}"#,
//! );
//! ```

use std::fmt;
use std::ops::{BitAnd, BitOr, RangeFrom, RangeInclusive, RangeToInclusive};

use super::{c_text, fail, AttributeValue, Solid};
use crate::{Error, Result};

/// A direction: the three world axes are `X`, `Y` and `Z`, and `-Z` is straight down. It converts
/// into `[f64; 3]`, and every verb that takes a direction takes an array of three numbers too.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Dir(pub [f64; 3]);

impl std::ops::Neg for Dir {
    type Output = Dir;
    fn neg(self) -> Dir {
        Dir([-self.0[0], -self.0[1], -self.0[2]])
    }
}

impl From<Dir> for [f64; 3] {
    fn from(d: Dir) -> [f64; 3] {
        d.0
    }
}

/// The world's X direction.
pub const X: Dir = Dir([1.0, 0.0, 0.0]);
/// The world's Y direction.
pub const Y: Dir = Dir([0.0, 1.0, 0.0]);
/// The world's Z direction.
pub const Z: Dir = Dir([0.0, 0.0, 1.0]);

/// `v` turned round: `neg(Z)` is straight down (the same as `-Z`, and it takes an array too).
pub fn neg(v: impl Into<[f64; 3]>) -> [f64; 3] {
    let v = v.into();
    [-v[0], -v[1], -v[2]]
}

/// What a query picks: faces, edges or vertices.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Entity {
    Faces,
    Edges,
    Vertices,
}

impl Entity {
    /// The root key: `"faces"`, `"edges"` or `"vertices"`.
    pub fn word(self) -> &'static str {
        match self {
            Entity::Faces => "faces",
            Entity::Edges => "edges",
            Entity::Vertices => "vertices",
        }
    }
}

impl fmt::Display for Entity {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.word())
    }
}

/// A comparison of a measurement: equal to a value within a tolerance, or between bounds.
/// A plain number is [`Cmp::eq`]; `lo..=hi`, `lo..` and `..=hi` are the bounded forms.
///
/// ```
/// use cadaclysm_sdk::blacksmith::Cmp;
/// let _ = (Cmp::eq(3.0).tol(0.1), Cmp::from(1.0..=5.0), Cmp::at_most(2.0));
/// ```
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Cmp {
    eq: Option<f64>,
    tol: Option<f64>,
    lo: Option<f64>,
    hi: Option<f64>,
}

impl Cmp {
    /// Within the default tolerance of `x`.
    pub fn eq(x: f64) -> Cmp {
        Cmp { eq: Some(x), tol: None, lo: None, hi: None }
    }

    /// Within `tol` of the value (only with [`Cmp::eq`]).
    pub fn tol(mut self, tol: f64) -> Cmp {
        self.tol = Some(tol);
        self
    }

    /// From `lo` to `hi`, inclusive.
    pub fn between(lo: f64, hi: f64) -> Cmp {
        Cmp { eq: None, tol: None, lo: Some(lo), hi: Some(hi) }
    }

    /// `lo` or more.
    pub fn at_least(lo: f64) -> Cmp {
        Cmp { eq: None, tol: None, lo: Some(lo), hi: None }
    }

    /// `hi` or less.
    pub fn at_most(hi: f64) -> Cmp {
        Cmp { eq: None, tol: None, lo: None, hi: Some(hi) }
    }
}

impl From<f64> for Cmp {
    fn from(x: f64) -> Cmp {
        Cmp::eq(x)
    }
}

impl From<RangeInclusive<f64>> for Cmp {
    fn from(r: RangeInclusive<f64>) -> Cmp {
        Cmp::between(*r.start(), *r.end())
    }
}

impl From<RangeFrom<f64>> for Cmp {
    fn from(r: RangeFrom<f64>) -> Cmp {
        Cmp::at_least(r.start)
    }
}

impl From<RangeToInclusive<f64>> for Cmp {
    fn from(r: RangeToInclusive<f64>) -> Cmp {
        Cmp::at_most(r.end)
    }
}

/// Which shells a `shell` step keeps: those of a kind, or one by its number
/// ([`Solid::shells`]).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ShellPick {
    Outer,
    Void,
    Open,
    Index(u32),
}

impl From<u32> for ShellPick {
    fn from(i: u32) -> ShellPick {
        ShellPick::Index(i)
    }
}

/// Which caps a `cap` step keeps.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CapPick {
    Start,
    End,
    Any,
}

/// A direction with the one option that goes with it (an angle, or a tolerance).
#[derive(Clone, Copy, Debug, PartialEq)]
struct Aim {
    dir: [f64; 3],
    opt: Option<f64>,
}

#[derive(Clone, Debug, PartialEq)]
enum Step {
    Kind(Vec<String>),
    Radius(Cmp),
    Area(Cmp),
    Length(Cmp),
    Facing(Aim),
    Parallel(Aim),
    Perpendicular(Aim),
    Convexity(&'static str, Option<f64>),
    Of(Query),
    Adjacent(Query),
    Between(Query, Query),
    Shell(ShellPick),
    OuterLoop(Query),
    InnerLoops(Query),
    Cap(CapPick),
    Ref(Vec<f64>),
    Not(Vec<Step>),
    And(Vec<Vec<Step>>),
    Or(Vec<Vec<Step>>),
    Max(Aim),
    Min(Aim),
    Largest(Option<f64>),
    Smallest(Option<f64>),
    Nearest(Aim),
    Within([f64; 3], f64),
    /// `intersects_line` or `on_axis`: the name, the origin, the direction, the tolerance.
    Line(&'static str, [f64; 3], [f64; 3], Option<f64>),
    /// `intersects_plane`, `on_plane` or `in_front_of`: the name, the origin, the normal, the
    /// tolerance.
    Plane(&'static str, [f64; 3], [f64; 3], Option<f64>),
    Matching(Query),
    HasAttribute(String, AttrTest),
}

/// What a `has_attribute` step asks of the value under its key.
#[derive(Clone, Debug, PartialEq)]
enum AttrTest {
    Any,
    Value(AttributeValue),
    Pattern(String),
}

/// Bare steps with no root yet: what [`Query::not`], [`Query::and`] and [`Query::or`] take.
/// The free functions of this module (`planar()`, `radius(..)`, ...) each return one and
/// chain on.
#[derive(Clone, Debug, PartialEq, Default)]
pub struct Filter {
    steps: Vec<Step>,
}

impl From<Query> for Filter {
    /// A query's steps as bare steps (its root dropped): what a wrapper that builds queries and
    /// filters out of one type hands to [`Query::not`], [`Query::and`] and [`Query::or`].
    fn from(q: Query) -> Filter {
        Filter { steps: q.steps }
    }
}

/// A query of one entity kind. See the [module docs](self).
#[derive(Clone, Debug, PartialEq)]
pub struct Query {
    entity: Entity,
    steps: Vec<Step>,
    /// A refusal recorded when the query was built (`|` / `&` of two entities), given back by every terminal.
    error: Option<String>,
}

/// A query held with the solid it is about: `solid.faces()`. Its terminals take no argument.
/// Used as a verb's argument it is resolved on that verb's solid.
#[derive(Clone, Debug)]
pub struct BoundQuery<'a> {
    solid: &'a Solid,
    query: Query,
}

macro_rules! step_methods {
    () => {
        /// Keep the faces whose surface kind, or the edges whose curve kind, is one of
        /// `words` (`"plane"`, `"cylinder"`, `"line"`, `"circle"`, ...).
        pub fn kind(self, words: &[&str]) -> Self {
            self.push(Step::Kind(words.iter().map(|w| w.to_string()).collect()))
        }

        pub fn planar(self) -> Self {
            self.kind(&["plane"])
        }

        pub fn cylindrical(self) -> Self {
            self.kind(&["cylinder"])
        }

        pub fn conical(self) -> Self {
            self.kind(&["cone"])
        }

        pub fn spherical(self) -> Self {
            self.kind(&["sphere"])
        }

        pub fn toroidal(self) -> Self {
            self.kind(&["torus"])
        }

        pub fn linear(self) -> Self {
            self.kind(&["line"])
        }

        pub fn circular(self) -> Self {
            self.kind(&["circle"])
        }

        /// Keep by radius: `radius(3.0)` (within the default tolerance), `radius(1.0..=5.0)`,
        /// or a [`Cmp`].
        pub fn radius(self, cmp: impl Into<Cmp>) -> Self {
            self.push(Step::Radius(cmp.into()))
        }

        /// Keep faces by exact area.
        pub fn area(self, cmp: impl Into<Cmp>) -> Self {
            self.push(Step::Area(cmp.into()))
        }

        /// Keep edges by exact length.
        pub fn length(self, cmp: impl Into<Cmp>) -> Self {
            self.push(Step::Length(cmp.into()))
        }

        /// Keep the planar faces whose outward normal points along `dir`, within the default
        /// angle.
        pub fn facing(self, dir: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Facing(Aim { dir: dir.into(), opt: None }))
        }

        /// [`facing`](Self::facing) within `angle` radians.
        pub fn facing_within(self, dir: impl Into<[f64; 3]>, angle: f64) -> Self {
            self.push(Step::Facing(Aim { dir: dir.into(), opt: Some(angle) }))
        }

        /// Keep the entities parallel to `dir` (see the library's table: a plane face is
        /// parallel when its normal is perpendicular to it).
        pub fn parallel(self, dir: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Parallel(Aim { dir: dir.into(), opt: None }))
        }

        pub fn parallel_within(self, dir: impl Into<[f64; 3]>, angle: f64) -> Self {
            self.push(Step::Parallel(Aim { dir: dir.into(), opt: Some(angle) }))
        }

        pub fn perpendicular(self, dir: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Perpendicular(Aim { dir: dir.into(), opt: None }))
        }

        pub fn perpendicular_within(self, dir: impl Into<[f64; 3]>, angle: f64) -> Self {
            self.push(Step::Perpendicular(Aim { dir: dir.into(), opt: Some(angle) }))
        }

        /// Keep the edges whose two faces meet convex (at the solid's own angle).
        pub fn convex(self) -> Self {
            self.push(Step::Convexity("convex", None))
        }

        pub fn convex_within(self, angle: f64) -> Self {
            self.push(Step::Convexity("convex", Some(angle)))
        }

        pub fn concave(self) -> Self {
            self.push(Step::Convexity("concave", None))
        }

        pub fn concave_within(self, angle: f64) -> Self {
            self.push(Step::Convexity("concave", Some(angle)))
        }

        pub fn smooth(self) -> Self {
            self.push(Step::Convexity("smooth", None))
        }

        pub fn smooth_within(self, angle: f64) -> Self {
            self.push(Step::Convexity("smooth", Some(angle)))
        }

        /// Keep the entities incident to some entity of `q` (a query of another kind).
        pub fn of(self, q: impl Into<Query>) -> Self {
            self.push(Step::Of(q.into()))
        }

        /// Keep the entities that share a boundary with some entity of `q` (the same kind)
        /// and are not in it.
        pub fn adjacent(self, q: impl Into<Query>) -> Self {
            self.push(Step::Adjacent(q.into()))
        }

        /// Keep the entities on a shell of a kind (`ShellPick::Outer`, `Void`, `Open`) or on one
        /// shell by its number (`shell(0u32)`), for faces, edges and vertices.
        pub fn shell(self, pick: impl Into<ShellPick>) -> Self {
            self.push(Step::Shell(pick.into()))
        }

        /// Keep the edges (vertices) on the outer loops of the faces of `q`, a query of faces.
        pub fn outer_loop(self, q: impl Into<Query>) -> Self {
            self.push(Step::OuterLoop(q.into()))
        }

        /// Keep the edges (vertices) on the hole loops of the faces of `q`, a query of faces.
        pub fn inner_loops(self, q: impl Into<Query>) -> Self {
            self.push(Step::InnerLoops(q.into()))
        }

        /// Keep the faces that cap a sweep: the extrude's or partial revolve's start or end
        /// cap, or either (`CapPick::Any`).
        pub fn cap(self, which: CapPick) -> Self {
            self.push(Step::Cap(which))
        }

        /// Keep the edges with one face in `a` and another in `b`.
        pub fn between(self, a: impl Into<Query>, b: impl Into<Query>) -> Self {
            self.push(Step::Between(a.into(), b.into()))
        }

        /// Keep the entity a recorded reference finds: what [`Solid::face_ref`] (8 numbers),
        /// [`Solid::edge_ref`] (15) or [`Solid::vertex_ref`] (3) returns, for a query of the
        /// same kind.
        pub fn ref_(self, r: &[f64]) -> Self {
            self.push(Step::Ref(r.to_vec()))
        }

        /// Keep what is left when the filter `f` is taken away.
        pub fn not(self, f: Filter) -> Self {
            self.push(Step::Not(f.steps))
        }

        /// Keep what every filter keeps.
        pub fn and(self, fs: impl IntoIterator<Item = Filter>) -> Self {
            self.push(Step::And(fs.into_iter().map(|f| f.steps).collect()))
        }

        /// Keep what any filter keeps.
        pub fn or(self, fs: impl IntoIterator<Item = Filter>) -> Self {
            self.push(Step::Or(fs.into_iter().map(|f| f.steps).collect()))
        }

        /// Keep the entities whose centroid is furthest along `dir`, ties included.
        pub fn max(self, dir: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Max(Aim { dir: dir.into(), opt: None }))
        }

        pub fn max_within(self, dir: impl Into<[f64; 3]>, tol: f64) -> Self {
            self.push(Step::Max(Aim { dir: dir.into(), opt: Some(tol) }))
        }

        /// Keep the entities whose centroid is furthest against `dir`.
        pub fn min(self, dir: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Min(Aim { dir: dir.into(), opt: None }))
        }

        pub fn min_within(self, dir: impl Into<[f64; 3]>, tol: f64) -> Self {
            self.push(Step::Min(Aim { dir: dir.into(), opt: Some(tol) }))
        }

        /// Keep the largest faces or edges (ties included).
        pub fn largest(self) -> Self {
            self.push(Step::Largest(None))
        }

        pub fn largest_within(self, tol: f64) -> Self {
            self.push(Step::Largest(Some(tol)))
        }

        pub fn smallest(self) -> Self {
            self.push(Step::Smallest(None))
        }

        pub fn smallest_within(self, tol: f64) -> Self {
            self.push(Step::Smallest(Some(tol)))
        }

        /// Keep the entities nearest to the point `p` (exact distance, ties included).
        pub fn nearest(self, p: [f64; 3]) -> Self {
            self.push(Step::Nearest(Aim { dir: p, opt: None }))
        }

        pub fn nearest_within(self, p: [f64; 3], tol: f64) -> Self {
            self.push(Step::Nearest(Aim { dir: p, opt: Some(tol) }))
        }

        /// Keep the entities within `radius` of the point `to` (exact distance; not negative).
        pub fn within(self, to: [f64; 3], radius: f64) -> Self {
            self.push(Step::Within(to, radius))
        }

        /// Keep the entities through the point `p`: [`within`](Self::within) `p` at radius 0.
        pub fn contains_point(self, p: [f64; 3]) -> Self {
            self.within(p, 0.0)
        }

        /// Keep the entities the infinite line through `origin` along `dir` crosses or touches.
        pub fn intersects_line(self, origin: [f64; 3], dir: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Line("intersects_line", origin, dir.into(), None))
        }

        /// [`intersects_line`](Self::intersects_line) within the distance `tol`.
        pub fn intersects_line_within(self, origin: [f64; 3], dir: impl Into<[f64; 3]>, tol: f64) -> Self {
            self.push(Step::Line("intersects_line", origin, dir.into(), Some(tol)))
        }

        /// Keep the entities coaxial with the line through `origin` along `dir`: cylinders,
        /// cones, tori, spheres and revolutions about it, circles round it, vertices on it.
        pub fn on_axis(self, origin: [f64; 3], dir: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Line("on_axis", origin, dir.into(), None))
        }

        pub fn on_axis_within(self, origin: [f64; 3], dir: impl Into<[f64; 3]>, tol: f64) -> Self {
            self.push(Step::Line("on_axis", origin, dir.into(), Some(tol)))
        }

        /// Keep the entities the plane through `origin` square to `normal` crosses or touches.
        pub fn intersects_plane(self, origin: [f64; 3], normal: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Plane("intersects_plane", origin, normal.into(), None))
        }

        pub fn intersects_plane_within(self, origin: [f64; 3], normal: impl Into<[f64; 3]>, tol: f64) -> Self {
            self.push(Step::Plane("intersects_plane", origin, normal.into(), Some(tol)))
        }

        /// Keep the entities lying in the plane through `origin` square to `normal`.
        pub fn on_plane(self, origin: [f64; 3], normal: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Plane("on_plane", origin, normal.into(), None))
        }

        pub fn on_plane_within(self, origin: [f64; 3], normal: impl Into<[f64; 3]>, tol: f64) -> Self {
            self.push(Step::Plane("on_plane", origin, normal.into(), Some(tol)))
        }

        /// Keep the entities wholly on the side of the plane its `normal` points to
        /// (touching it allowed).
        pub fn in_front_of(self, origin: [f64; 3], normal: impl Into<[f64; 3]>) -> Self {
            self.push(Step::Plane("in_front_of", origin, normal.into(), None))
        }

        pub fn in_front_of_within(self, origin: [f64; 3], normal: impl Into<[f64; 3]>, tol: f64) -> Self {
            self.push(Step::Plane("in_front_of", origin, normal.into(), Some(tol)))
        }

        /// Keep the entities on the same surface (curve, point) as an entity of `q`, a query of
        /// the same kind.
        pub fn matching(self, q: impl Into<Query>) -> Self {
            self.push(Step::Matching(q.into()))
        }

        /// Keep the entities holding an attribute under `key`, whatever its value.
        pub fn has_attribute(self, key: &str) -> Self {
            self.push(Step::HasAttribute(key.to_string(), AttrTest::Any))
        }

        /// Keep the entities whose attribute `key` equals `value` (text exactly, numbers within
        /// 1e-9 relative, a point and a vector alike by their coordinates).
        pub fn has_attribute_value(self, key: &str, value: impl Into<AttributeValue>) -> Self {
            self.push(Step::HasAttribute(key.to_string(), AttrTest::Value(value.into())))
        }

        /// Keep the entities whose attribute `key`'s text form matches the glob `pattern`
        /// (`*` any run, `?` any one character).
        pub fn has_attribute_matching(self, key: &str, pattern: &str) -> Self {
            self.push(Step::HasAttribute(key.to_string(), AttrTest::Pattern(pattern.to_string())))
        }
    };
}

impl Filter {
    fn push(mut self, step: Step) -> Filter {
        self.steps.push(step);
        self
    }

    pub fn new() -> Filter {
        Filter::default()
    }

    step_methods!();
}

impl Query {
    fn push(mut self, step: Step) -> Query {
        self.steps.push(step);
        self
    }

    /// Every face of whatever solid it is run on, before any step.
    pub fn faces() -> Query {
        Query { entity: Entity::Faces, steps: Vec::new(), error: None }
    }

    pub fn edges() -> Query {
        Query { entity: Entity::Edges, steps: Vec::new(), error: None }
    }

    pub fn vertices() -> Query {
        Query { entity: Entity::Vertices, steps: Vec::new(), error: None }
    }

    /// What this query picks.
    pub fn entity(&self) -> Entity {
        self.entity
    }

    step_methods!();

    /// The canonical JSON the library reads: the steps in order, the keys in the spec's
    /// order, whole numbers without `.0`. Refused for a number that is not finite, or a
    /// reference of the wrong length for the root.
    pub fn to_json(&self) -> Result<String> {
        check_query(self, "")?;
        let mut out = String::new();
        write_query(&mut out, self);
        Ok(out)
    }

    /// A query from its JSON text. Refused for text that is not JSON or a shape that is not
    /// a query (the message names the step's path); the library checks the rest when the
    /// query runs. Numbers must be numbers: a unit literal or expression, which a Document
    /// field takes, is not read here.
    pub fn from_json(text: &str) -> Result<Query> {
        let value = Parser::new(text).document()?;
        parse_query(&value, "")
    }

    /// Every id the query picks on `solid`, ascending (maybe none).
    pub fn all(&self, solid: &Solid) -> Result<Vec<u32>> {
        solid.run_query(self)
    }

    /// The single id: refused when the query picks none or several.
    pub fn one(&self, solid: &Solid) -> Result<u32> {
        let ids = self.all(solid)?;
        match ids.as_slice() {
            [] => Err(Error::new(format!("query: matched no {}", self.entity))),
            [one] => Ok(*one),
            many => Err(Error::new(format!(
                "query: matched {} {}: {}",
                many.len(),
                self.entity,
                many.iter().map(|i| i.to_string()).collect::<Vec<_>>().join(", ")
            ))),
        }
    }

    /// The lowest id: refused when the query picks none.
    pub fn first(&self, solid: &Solid) -> Result<u32> {
        self.all(solid)?.first().copied().ok_or_else(|| Error::new(format!("query: matched no {}", self.entity)))
    }
}

impl<'a> BoundQuery<'a> {
    fn push(mut self, step: Step) -> BoundQuery<'a> {
        self.query.steps.push(step);
        self
    }

    step_methods!();

    /// The query itself, without its solid.
    pub fn query(&self) -> &Query {
        &self.query
    }

    pub fn to_json(&self) -> Result<String> {
        self.query.to_json()
    }

    /// Every id the query picks, ascending (maybe none).
    pub fn all(&self) -> Result<Vec<u32>> {
        self.query.all(self.solid)
    }

    /// The single id: refused when the query picks none or several.
    pub fn one(&self) -> Result<u32> {
        self.query.one(self.solid)
    }

    /// The lowest id: refused when the query picks none.
    pub fn first(&self) -> Result<u32> {
        self.query.first(self.solid)
    }
}

impl From<&Query> for Query {
    fn from(q: &Query) -> Query {
        q.clone()
    }
}

impl From<BoundQuery<'_>> for Query {
    fn from(q: BoundQuery<'_>) -> Query {
        q.query
    }
}

impl From<&BoundQuery<'_>> for Query {
    fn from(q: &BoundQuery<'_>) -> Query {
        q.query.clone()
    }
}

fn combine(a: Query, b: Query, op: &str, step: fn(Vec<Vec<Step>>) -> Step) -> Query {
    if a.entity != b.entity {
        let error = format!("query: `{op}` needs two queries of the same entity, not {} and {}", a.entity, b.entity);
        return Query { entity: a.entity, steps: Vec::new(), error: Some(error) };
    }
    let error = a.error.clone().or(b.error.clone());
    Query { entity: a.entity, steps: vec![step(vec![a.steps, b.steps])], error }
}

/// `a | b`: what either keeps. Two queries of different entities give a query that refuses
/// when it is written or run (`query: `|` needs two queries of the same entity, ...`).
impl BitOr for Query {
    type Output = Query;

    fn bitor(self, other: Query) -> Query {
        combine(self, other, "|", Step::Or)
    }
}

/// `a & b`: what both keep; refused as `|` is for two entities.
impl BitAnd for Query {
    type Output = Query;

    fn bitand(self, other: Query) -> Query {
        combine(self, other, "&", Step::And)
    }
}

impl<'a> BitOr for BoundQuery<'a> {
    type Output = BoundQuery<'a>;

    fn bitor(self, other: BoundQuery<'a>) -> BoundQuery<'a> {
        BoundQuery { solid: self.solid, query: self.query | other.query }
    }
}

impl<'a> BitAnd for BoundQuery<'a> {
    type Output = BoundQuery<'a>;

    fn bitand(self, other: BoundQuery<'a>) -> BoundQuery<'a> {
        BoundQuery { solid: self.solid, query: self.query & other.query }
    }
}

// ---- the free filters ----------------------------------------------------------------

macro_rules! free_filters {
    ($($name:ident($($arg:ident: $ty:ty),*);)*) => {
        $(
            pub fn $name($($arg: $ty),*) -> Filter {
                Filter::new().$name($($arg),*)
            }
        )*
    };
}

free_filters! {
    planar();
    cylindrical();
    conical();
    spherical();
    toroidal();
    linear();
    circular();
    convex();
    concave();
    smooth();
    largest();
    smallest();
}

/// A free filter keeping the faces or edges of one of `words` (see [`Query::kind`]).
pub fn kind(words: &[&str]) -> Filter {
    Filter::new().kind(words)
}

pub fn radius(cmp: impl Into<Cmp>) -> Filter {
    Filter::new().radius(cmp)
}

pub fn area(cmp: impl Into<Cmp>) -> Filter {
    Filter::new().area(cmp)
}

pub fn length(cmp: impl Into<Cmp>) -> Filter {
    Filter::new().length(cmp)
}

pub fn facing(dir: impl Into<[f64; 3]>) -> Filter {
    Filter::new().facing(dir)
}

pub fn parallel(dir: impl Into<[f64; 3]>) -> Filter {
    Filter::new().parallel(dir)
}

pub fn perpendicular(dir: impl Into<[f64; 3]>) -> Filter {
    Filter::new().perpendicular(dir)
}

// ---- a solid's roots -----------------------------------------------------------------

impl Solid {
    /// The faces of this solid, as a query bound to it: `solid.faces().planar().all()`.
    pub fn faces(&self) -> BoundQuery<'_> {
        BoundQuery { solid: self, query: Query::faces() }
    }

    /// The edges of this solid, as a query bound to it. Ids are rows of the edge table
    /// ([`Solid::edge_rows`]).
    pub fn edges(&self) -> BoundQuery<'_> {
        BoundQuery { solid: self, query: Query::edges() }
    }

    /// The vertices of this solid, as a query bound to it. Ids are what
    /// [`Solid::vertex_ref`] takes.
    pub fn vertices(&self) -> BoundQuery<'_> {
        BoundQuery { solid: self, query: Query::vertices() }
    }

    fn run_query(&self, q: &Query) -> Result<Vec<u32>> {
        let json = q.to_json()?;
        let text = c_text("query", &json)?;
        let count = match q.entity {
            Entity::Faces => unsafe { (self.api.cadaclysm_blacksmith_face_count)(self.raw()) },
            Entity::Edges => unsafe { (self.api.cadaclysm_blacksmith_edge_count)(self.raw()) },
            Entity::Vertices => unsafe { (self.api.cadaclysm_blacksmith_vertex_count)(self.raw()) },
        };
        let mut out = vec![0u32; (count as usize).max(1)];
        let (got, what) = unsafe {
            match q.entity {
                Entity::Faces => ((self.api.cadaclysm_blacksmith_query_faces)(self.raw(), text.as_ptr(), out.as_mut_ptr()), "query_faces"),
                Entity::Edges => ((self.api.cadaclysm_blacksmith_query_edges)(self.raw(), text.as_ptr(), out.as_mut_ptr()), "query_edges"),
                Entity::Vertices => ((self.api.cadaclysm_blacksmith_query_vertices)(self.raw(), text.as_ptr(), out.as_mut_ptr()), "query_vertices"),
            }
        };
        if got < 0 {
            return Err(fail(self.api, what));
        }
        out.truncate(got as usize);
        Ok(out)
    }

    /// The ids a verb took, as indices into one list: a query resolved on this solid.
    pub(crate) fn query_ids(&self, q: &Query, entity: Entity, what: &str) -> Result<Vec<u32>> {
        if q.entity != entity {
            return Err(Error::new(format!("{what}: needs a query of {entity}, not {}", q.entity)));
        }
        q.all(self)
    }

    pub(crate) fn query_one(&self, q: &Query, entity: Entity, what: &str) -> Result<u32> {
        if q.entity != entity {
            return Err(Error::new(format!("{what}: needs a query of {entity}, not {}", q.entity)));
        }
        q.one(self)
    }
}

// ---- what verbs take: ids or a query -------------------------------------------------

/// One face: an index, or a query that must pick exactly one.
#[derive(Clone, Debug, PartialEq)]
pub enum FaceId {
    Index(u32),
    Query(Query),
}

/// Faces: a list of indices, or a query.
#[derive(Clone, Debug, PartialEq)]
pub enum FaceIds {
    Ids(Vec<u32>),
    Query(Query),
}

/// Edges: a list of edge-table rows, or a query.
#[derive(Clone, Debug, PartialEq)]
pub enum EdgeIds {
    Ids(Vec<u32>),
    Query(Query),
}

impl FaceId {
    pub(crate) fn resolve(&self, solid: &Solid, what: &str) -> Result<u32> {
        match self {
            FaceId::Index(i) => Ok(*i),
            FaceId::Query(q) => solid.query_one(q, Entity::Faces, what),
        }
    }
}

impl FaceIds {
    pub(crate) fn resolve(&self, solid: &Solid, what: &str) -> Result<Vec<u32>> {
        match self {
            FaceIds::Ids(v) => Ok(v.clone()),
            FaceIds::Query(q) => solid.query_ids(q, Entity::Faces, what),
        }
    }
}

impl EdgeIds {
    pub(crate) fn resolve(&self, solid: &Solid, what: &str) -> Result<Vec<u32>> {
        match self {
            EdgeIds::Ids(v) => Ok(v.clone()),
            EdgeIds::Query(q) => solid.query_ids(q, Entity::Edges, what),
        }
    }
}

macro_rules! ids_from {
    ($ty:ident) => {
        impl From<Vec<u32>> for $ty {
            fn from(v: Vec<u32>) -> $ty {
                $ty::Ids(v)
            }
        }

        impl From<&Vec<u32>> for $ty {
            fn from(v: &Vec<u32>) -> $ty {
                $ty::Ids(v.clone())
            }
        }

        impl From<&[u32]> for $ty {
            fn from(v: &[u32]) -> $ty {
                $ty::Ids(v.to_vec())
            }
        }

        impl<const N: usize> From<[u32; N]> for $ty {
            fn from(v: [u32; N]) -> $ty {
                $ty::Ids(v.to_vec())
            }
        }

        impl<const N: usize> From<&[u32; N]> for $ty {
            fn from(v: &[u32; N]) -> $ty {
                $ty::Ids(v.to_vec())
            }
        }

        impl From<Query> for $ty {
            fn from(q: Query) -> $ty {
                $ty::Query(q)
            }
        }

        impl From<&Query> for $ty {
            fn from(q: &Query) -> $ty {
                $ty::Query(q.clone())
            }
        }

        impl From<BoundQuery<'_>> for $ty {
            fn from(q: BoundQuery<'_>) -> $ty {
                $ty::Query(q.query)
            }
        }

        impl From<&BoundQuery<'_>> for $ty {
            fn from(q: &BoundQuery<'_>) -> $ty {
                $ty::Query(q.query.clone())
            }
        }
    };
}

ids_from!(FaceIds);
ids_from!(EdgeIds);

impl From<u32> for FaceId {
    fn from(i: u32) -> FaceId {
        FaceId::Index(i)
    }
}

impl From<Query> for FaceId {
    fn from(q: Query) -> FaceId {
        FaceId::Query(q)
    }
}

impl From<&Query> for FaceId {
    fn from(q: &Query) -> FaceId {
        FaceId::Query(q.clone())
    }
}

impl From<BoundQuery<'_>> for FaceId {
    fn from(q: BoundQuery<'_>) -> FaceId {
        FaceId::Query(q.query)
    }
}

impl From<&BoundQuery<'_>> for FaceId {
    fn from(q: &BoundQuery<'_>) -> FaceId {
        FaceId::Query(q.query.clone())
    }
}

// ---- the canonical JSON ----------------------------------------------------------------

/// A number as the canonical JSON writes it: a whole value without `.0` (and `-0.0` as `0`),
/// any other the shortest text that reads back to the same float, in the form `serde_json`
/// writes (`1e-6`, `0.00001`, `0.5`).
pub(super) fn num_text(x: f64) -> String {
    if x.fract() == 0.0 && x.abs() < 9e15 {
        return (x as i64).to_string();
    }
    let a = x.abs();
    if !(1e-5..1e16).contains(&a) {
        // serde_json writes a plus on a positive exponent: `1e+16`
        let text = format!("{x:e}");
        return if text.contains("e-") { text } else { text.replacen('e', "e+", 1) };
    }
    let text = format!("{x}");
    if text.contains('.') {
        text
    } else {
        format!("{text}.0")
    }
}

fn write_vec(out: &mut String, v: &[f64]) {
    out.push('[');
    for (i, c) in v.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        out.push_str(&num_text(*c));
    }
    out.push(']');
}

fn write_string(out: &mut String, s: &str) {
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
}

fn write_opt(out: &mut String, key: &str, x: Option<f64>) {
    if let Some(x) = x {
        out.push_str(&format!(",\"{key}\":{}", num_text(x)));
    }
}

fn write_cmp(out: &mut String, c: &Cmp) {
    out.push('{');
    if let Some(eq) = c.eq {
        out.push_str(&format!("\"eq\":{}", num_text(eq)));
        write_opt(out, "tol", c.tol);
    } else {
        let mut parts = Vec::new();
        if let Some(lo) = c.lo {
            parts.push(format!("\"lo\":{}", num_text(lo)));
        }
        if let Some(hi) = c.hi {
            parts.push(format!("\"hi\":{}", num_text(hi)));
        }
        out.push_str(&parts.join(","));
    }
    out.push('}');
}

fn write_aim(out: &mut String, name: &str, key: &str, opt_key: &str, a: &Aim) {
    out.push_str(&format!("{{\"{name}\":{{\"{key}\":"));
    write_vec(out, &a.dir);
    write_opt(out, opt_key, a.opt);
    out.push_str("}}");
}

/// `{"name":{"a":[..],"b":[..],"tol":x}}`, the tol left out when unset.
fn write_two(out: &mut String, name: &str, a: (&str, &[f64; 3]), b: (&str, &[f64; 3]), tol: Option<f64>) {
    out.push_str(&format!("{{\"{name}\":{{\"{}\":", a.0));
    write_vec(out, a.1);
    out.push_str(&format!(",\"{}\":", b.0));
    write_vec(out, b.1);
    write_opt(out, "tol", tol);
    out.push_str("}}");
}

fn write_steps(out: &mut String, steps: &[Step], entity: Entity) {
    out.push('[');
    for (i, s) in steps.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        write_step(out, s, entity);
    }
    out.push(']');
}

fn write_query(out: &mut String, q: &Query) {
    out.push_str(&format!("{{\"{}\":", q.entity));
    write_steps(out, &q.steps, q.entity);
    out.push('}');
}

fn write_step(out: &mut String, step: &Step, entity: Entity) {
    match step {
        Step::Kind(words) => {
            out.push_str("{\"kind\":");
            if let [one] = words.as_slice() {
                write_string(out, one);
            } else {
                out.push('[');
                for (i, w) in words.iter().enumerate() {
                    if i > 0 {
                        out.push(',');
                    }
                    write_string(out, w);
                }
                out.push(']');
            }
            out.push('}');
        }
        Step::Radius(c) | Step::Area(c) | Step::Length(c) => {
            let name = match step {
                Step::Radius(_) => "radius",
                Step::Area(_) => "area",
                _ => "length",
            };
            out.push_str(&format!("{{\"{name}\":"));
            write_cmp(out, c);
            out.push('}');
        }
        Step::Facing(a) => write_aim(out, "facing", "dir", "angle", a),
        Step::Parallel(a) => write_aim(out, "parallel", "dir", "angle", a),
        Step::Perpendicular(a) => write_aim(out, "perpendicular", "dir", "angle", a),
        Step::Max(a) => write_aim(out, "max", "dir", "tol", a),
        Step::Min(a) => write_aim(out, "min", "dir", "tol", a),
        Step::Nearest(a) => write_aim(out, "nearest", "to", "tol", a),
        Step::Largest(t) | Step::Smallest(t) => {
            let name = if matches!(step, Step::Largest(_)) { "largest" } else { "smallest" };
            out.push_str(&format!("{{\"{name}\":{{"));
            if let Some(t) = t {
                out.push_str(&format!("\"tol\":{}", num_text(*t)));
            }
            out.push_str("}}");
        }
        Step::Convexity(word, angle) => {
            out.push_str(&format!("{{\"convexity\":\"{word}\""));
            write_opt(out, "angle", *angle);
            out.push('}');
        }
        Step::Of(q) | Step::Adjacent(q) => {
            out.push_str(if matches!(step, Step::Of(_)) { "{\"of\":" } else { "{\"adjacent\":" });
            write_query(out, q);
            out.push('}');
        }
        Step::Shell(pick) => {
            out.push_str("{\"shell\":");
            match pick {
                ShellPick::Outer => out.push_str("\"outer\""),
                ShellPick::Void => out.push_str("\"void\""),
                ShellPick::Open => out.push_str("\"open\""),
                ShellPick::Index(i) => out.push_str(&i.to_string()),
            }
            out.push('}');
        }
        Step::OuterLoop(q) | Step::InnerLoops(q) => {
            out.push_str(if matches!(step, Step::OuterLoop(_)) { "{\"outer_loop\":" } else { "{\"inner_loops\":" });
            write_query(out, q);
            out.push('}');
        }
        Step::Cap(pick) => {
            let word = match pick {
                CapPick::Start => "start",
                CapPick::End => "end",
                CapPick::Any => "any",
            };
            out.push_str(&format!("{{\"cap\":\"{word}\"}}"));
        }
        Step::Within(to, radius) => write_aim(out, "within", "to", "radius", &Aim { dir: *to, opt: Some(*radius) }),
        Step::Line(name, origin, dir, tol) => write_two(out, name, ("origin", origin), ("dir", dir), *tol),
        Step::Plane(name, origin, normal, tol) => write_two(out, name, ("origin", origin), ("normal", normal), *tol),
        Step::Matching(q) => {
            out.push_str("{\"matching\":");
            write_query(out, q);
            out.push('}');
        }
        Step::HasAttribute(key, test) => {
            out.push_str("{\"has_attribute\":{\"key\":");
            write_string(out, key);
            match test {
                AttrTest::Any => {}
                AttrTest::Pattern(p) => {
                    out.push_str(",\"pattern\":");
                    write_string(out, p);
                }
                AttrTest::Value(v) => {
                    out.push_str(",\"value\":");
                    match v {
                        AttributeValue::Text(t) => write_string(out, t),
                        AttributeValue::Number(x) => out.push_str(&num_text(*x)),
                        AttributeValue::Point(p) | AttributeValue::Vector(p) => write_vec(out, p),
                    }
                }
            }
            out.push_str("}}");
        }
        Step::Between(a, b) => {
            out.push_str("{\"between\":[");
            write_query(out, a);
            out.push(',');
            write_query(out, b);
            out.push_str("]}");
        }
        Step::Ref(r) => {
            out.push_str("{\"ref\":{");
            match entity {
                Entity::Faces => {
                    out.push_str(&format!("\"surface\":{},\"at\":", num_text(r[0])));
                    write_vec(out, &r[1..4]);
                    out.push_str(",\"normal\":");
                    write_vec(out, &r[4..7]);
                    out.push_str(&format!(",\"extent\":{}", num_text(r[7])));
                }
                Entity::Edges => {
                    out.push_str(&format!("\"curve\":{},\"mid\":", num_text(r[0])));
                    write_vec(out, &r[1..4]);
                    out.push_str(",\"tangent\":");
                    write_vec(out, &r[4..7]);
                    out.push_str(&format!(",\"length\":{},\"faces\":[", num_text(r[7])));
                    write_vec(out, &r[8..11]);
                    out.push(',');
                    write_vec(out, &r[11..14]);
                    out.push_str(&format!("],\"span\":{}", num_text(r[14])));
                }
                Entity::Vertices => {
                    out.push_str("\"at\":");
                    write_vec(out, &r[0..3]);
                }
            }
            out.push_str("}}");
        }
        Step::Not(steps) => {
            out.push_str("{\"not\":");
            write_steps(out, steps, entity);
            out.push('}');
        }
        Step::And(branches) | Step::Or(branches) => {
            out.push_str(if matches!(step, Step::And(_)) { "{\"and\":[" } else { "{\"or\":[" });
            for (i, b) in branches.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                write_steps(out, b, entity);
            }
            out.push_str("]}");
        }
    }
}

// ---- checking a built query ------------------------------------------------------------

fn finite(x: f64, what: &str) -> Result<()> {
    if x.is_finite() {
        Ok(())
    } else {
        Err(Error::new(format!("query: {what} must be a finite number")))
    }
}

fn finite_all(v: &[f64], what: &str) -> Result<()> {
    v.iter().try_for_each(|x| finite(*x, what))
}

fn check_cmp(c: &Cmp, name: &str) -> Result<()> {
    for (x, key) in [(c.eq, "eq"), (c.tol, "tol"), (c.lo, "lo"), (c.hi, "hi")] {
        if let Some(x) = x {
            finite(x, &format!("{name} {key}"))?;
        }
    }
    if c.eq.is_none() && c.tol.is_some() {
        return Err(Error::new(format!("query: {name}: tol goes with eq")));
    }
    Ok(())
}

fn check_aim(a: &Aim, name: &str, key: &str, opt: &str) -> Result<()> {
    finite_all(&a.dir, &format!("{name} {key}"))?;
    if let Some(o) = a.opt {
        finite(o, &format!("{name} {opt}"))?;
    }
    Ok(())
}

fn check_steps(steps: &[Step], entity: Entity) -> Result<()> {
    for step in steps {
        match step {
            Step::Kind(words) => {
                if words.is_empty() {
                    return Err(Error::new("query: kind: needs at least one kind"));
                }
            }
            Step::Radius(c) => check_cmp(c, "radius")?,
            Step::Area(c) => check_cmp(c, "area")?,
            Step::Length(c) => check_cmp(c, "length")?,
            Step::Facing(a) => check_aim(a, "facing", "dir", "angle")?,
            Step::Parallel(a) => check_aim(a, "parallel", "dir", "angle")?,
            Step::Perpendicular(a) => check_aim(a, "perpendicular", "dir", "angle")?,
            Step::Max(a) => check_aim(a, "max", "dir", "tol")?,
            Step::Min(a) => check_aim(a, "min", "dir", "tol")?,
            Step::Nearest(a) => check_aim(a, "nearest", "point", "tol")?,
            Step::Largest(t) | Step::Smallest(t) => {
                if let Some(t) = t {
                    finite(*t, "largest/smallest tol")?;
                }
            }
            Step::Convexity(_, angle) => {
                if let Some(a) = angle {
                    finite(*a, "convexity angle")?;
                }
            }
            Step::Of(q) | Step::Adjacent(q) | Step::OuterLoop(q) | Step::InnerLoops(q) => check_query(q, "")?,
            Step::Shell(_) | Step::Cap(_) => {}
            Step::Within(to, radius) => {
                finite_all(to, "within to")?;
                finite(*radius, "within radius")?;
                if *radius < 0.0 {
                    return Err(Error::new("query: within: the radius must not be negative"));
                }
            }
            Step::Line(name, origin, dir, tol) | Step::Plane(name, origin, dir, tol) => {
                let key = if matches!(step, Step::Line(..)) { "dir" } else { "normal" };
                finite_all(origin, &format!("{name} origin"))?;
                finite_all(dir, &format!("{name} {key}"))?;
                if *dir == [0.0; 3] {
                    return Err(Error::new(format!("query: {name}: the {key} must not be zero")));
                }
                if let Some(t) = tol {
                    finite(*t, &format!("{name} tol"))?;
                }
            }
            Step::Matching(q) => {
                check_query(q, "")?;
                if q.entity != entity {
                    return Err(Error::new(format!("query: matching: needs a query of {entity}, not {}", q.entity)));
                }
            }
            Step::HasAttribute(key, test) => {
                if key.is_empty() {
                    return Err(Error::new("query: has_attribute: the key must not be empty"));
                }
                if let AttrTest::Value(v) = test {
                    match v {
                        AttributeValue::Text(_) => {}
                        AttributeValue::Number(x) => finite(*x, "has_attribute value")?,
                        AttributeValue::Point(p) | AttributeValue::Vector(p) => finite_all(p, "has_attribute value")?,
                    }
                }
            }
            Step::Between(a, b) => {
                check_query(a, "")?;
                check_query(b, "")?;
            }
            Step::Ref(r) => {
                let (want, what) = match entity {
                    Entity::Faces => (8, "face"),
                    Entity::Edges => (15, "edge"),
                    Entity::Vertices => (3, "vertex"),
                };
                if r.len() != want {
                    return Err(Error::new(format!(
                        "query: ref: a reference for a {what} query is {want} numbers (what the solid's {what}_ref gives), not {}",
                        r.len()
                    )));
                }
                finite_all(r, "ref")?;
            }
            Step::Not(inner) => check_steps(inner, entity)?,
            Step::And(bs) | Step::Or(bs) => {
                for b in bs {
                    check_steps(b, entity)?;
                }
            }
        }
    }
    Ok(())
}

fn check_query(q: &Query, _path: &str) -> Result<()> {
    if let Some(e) = &q.error {
        return Err(Error::new(e.clone()));
    }
    check_steps(&q.steps, q.entity)
}

// ---- reading it back -------------------------------------------------------------------

#[derive(Clone, Debug)]
enum Value {
    /// `null`, `true` or `false`: valid JSON, never a part of a query.
    Other,
    Num(f64),
    Str(String),
    Arr(Vec<Value>),
    Obj(Vec<(String, Value)>),
}

struct Parser<'a> {
    s: &'a [u8],
    i: usize,
}

impl<'a> Parser<'a> {
    fn new(text: &'a str) -> Parser<'a> {
        Parser { s: text.as_bytes(), i: 0 }
    }

    fn bad(&self, what: &str) -> Error {
        Error::new(format!("query: not valid JSON ({what} at byte {})", self.i))
    }

    fn ws(&mut self) {
        while self.i < self.s.len() && matches!(self.s[self.i], b' ' | b'\t' | b'\n' | b'\r') {
            self.i += 1;
        }
    }

    fn document(&mut self) -> Result<Value> {
        let v = self.value(0)?;
        self.ws();
        if self.i != self.s.len() {
            return Err(self.bad("trailing text"));
        }
        Ok(v)
    }

    fn word(&mut self, w: &str, v: Value) -> Result<Value> {
        if self.s[self.i..].starts_with(w.as_bytes()) {
            self.i += w.len();
            Ok(v)
        } else {
            Err(self.bad("an unexpected character"))
        }
    }

    fn value(&mut self, depth: usize) -> Result<Value> {
        if depth > 128 {
            return Err(self.bad("nested too deep"));
        }
        self.ws();
        match self.s.get(self.i) {
            None => Err(self.bad("the text ends")),
            Some(b'{') => {
                self.i += 1;
                let mut members = Vec::new();
                self.ws();
                if self.s.get(self.i) == Some(&b'}') {
                    self.i += 1;
                    return Ok(Value::Obj(members));
                }
                loop {
                    self.ws();
                    let key = match self.value(depth + 1)? {
                        Value::Str(k) => k,
                        _ => return Err(self.bad("an object key is a string")),
                    };
                    self.ws();
                    if self.s.get(self.i) != Some(&b':') {
                        return Err(self.bad("expected `:`"));
                    }
                    self.i += 1;
                    // a key given twice keeps its first place and its last value, as serde_json's map does
                    let value = self.value(depth + 1)?;
                    match members.iter_mut().find(|(k, _)| *k == key) {
                        Some(slot) => slot.1 = value,
                        None => members.push((key, value)),
                    }
                    self.ws();
                    match self.s.get(self.i) {
                        Some(b',') => self.i += 1,
                        Some(b'}') => {
                            self.i += 1;
                            return Ok(Value::Obj(members));
                        }
                        _ => return Err(self.bad("expected `,` or `}`")),
                    }
                }
            }
            Some(b'[') => {
                self.i += 1;
                let mut items = Vec::new();
                self.ws();
                if self.s.get(self.i) == Some(&b']') {
                    self.i += 1;
                    return Ok(Value::Arr(items));
                }
                loop {
                    items.push(self.value(depth + 1)?);
                    self.ws();
                    match self.s.get(self.i) {
                        Some(b',') => self.i += 1,
                        Some(b']') => {
                            self.i += 1;
                            return Ok(Value::Arr(items));
                        }
                        _ => return Err(self.bad("expected `,` or `]`")),
                    }
                }
            }
            Some(b'"') => self.string().map(Value::Str),
            Some(b't') => self.word("true", Value::Other),
            Some(b'f') => self.word("false", Value::Other),
            Some(b'n') => self.word("null", Value::Other),
            Some(b'N') | Some(b'I') => Err(Error::new("query: NaN or Infinity is not a JSON number")),
            Some(_) => self.number(),
        }
    }

    fn number(&mut self) -> Result<Value> {
        let start = self.i;
        while self.i < self.s.len() && matches!(self.s[self.i], b'-' | b'+' | b'.' | b'e' | b'E' | b'0'..=b'9') {
            self.i += 1;
        }
        let text = std::str::from_utf8(&self.s[start..self.i]).unwrap_or("");
        // JSON's grammar is narrower than Rust's: no leading `+`, `.5` or `5.`
        let b = text.as_bytes();
        let digits_at = |k: usize| b.get(k).is_some_and(u8::is_ascii_digit);
        let k = usize::from(b.first() == Some(&b'-'));
        let ok = digits_at(k)
            && !(b[k] == b'0' && digits_at(k + 1))
            && !text.contains("+.")
            && !text.ends_with('.')
            && !text.contains(".e")
            && !text.contains(".E");
        match text.parse::<f64>() {
            Ok(x) if ok && x.is_finite() => Ok(Value::Num(x)),
            _ => {
                self.i = start;
                Err(self.bad("an unexpected character"))
            }
        }
    }

    fn string(&mut self) -> Result<String> {
        self.i += 1;
        let mut out = String::new();
        loop {
            let Some(&c) = self.s.get(self.i) else { return Err(self.bad("an unterminated string")) };
            self.i += 1;
            match c {
                b'"' => return Ok(out),
                b'\\' => {
                    let Some(&e) = self.s.get(self.i) else { return Err(self.bad("an unterminated string")) };
                    self.i += 1;
                    match e {
                        b'"' => out.push('"'),
                        b'\\' => out.push('\\'),
                        b'/' => out.push('/'),
                        b'b' => out.push('\u{8}'),
                        b'f' => out.push('\u{c}'),
                        b'n' => out.push('\n'),
                        b'r' => out.push('\r'),
                        b't' => out.push('\t'),
                        b'u' => {
                            let hex = self.s.get(self.i..self.i + 4).and_then(|h| std::str::from_utf8(h).ok()).and_then(|h| u32::from_str_radix(h, 16).ok());
                            let Some(mut code) = hex else { return Err(self.bad("a bad \\u escape")) };
                            self.i += 4;
                            if (0xD800..0xDC00).contains(&code) && self.s.get(self.i..self.i + 2) == Some(b"\\u") {
                                let low = self.s.get(self.i + 2..self.i + 6).and_then(|h| std::str::from_utf8(h).ok()).and_then(|h| u32::from_str_radix(h, 16).ok());
                                if let Some(low) = low.filter(|l| (0xDC00..0xE000).contains(l)) {
                                    code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00);
                                    self.i += 6;
                                }
                            }
                            out.push(char::from_u32(code).unwrap_or('\u{fffd}'));
                        }
                        _ => return Err(self.bad("a bad escape")),
                    }
                }
                c if c < 0x20 => return Err(self.bad("a control character in a string")),
                _ => {
                    // copy the whole UTF-8 sequence this byte starts
                    let start = self.i - 1;
                    let mut end = self.i;
                    while end < self.s.len() && (self.s[end] & 0xC0) == 0x80 {
                        end += 1;
                    }
                    out.push_str(std::str::from_utf8(&self.s[start..end]).map_err(|_| self.bad("invalid UTF-8"))?);
                    self.i = end;
                }
            }
        }
    }
}

fn join(path: &str, key: &str) -> String {
    if path.is_empty() {
        key.to_string()
    } else {
        format!("{path}.{key}")
    }
}

fn parse_number(v: &Value, key: &str, path: &str, non_negative: bool) -> Result<f64> {
    match v {
        Value::Num(x) if x.is_finite() => {
            if non_negative && *x < 0.0 {
                Err(Error::new(format!("query: {path}: \"{key}\" must not be negative")))
            } else {
                Ok(*x)
            }
        }
        _ => Err(Error::new(format!("query: {path}: \"{key}\" must be a number"))),
    }
}

fn object<'v>(v: &'v Value, allowed: &[&str], path: &str) -> Result<&'v [(String, Value)]> {
    let Value::Obj(members) = v else { return Err(Error::new(format!("query: {path}: must be an object"))) };
    if let Some((bad, _)) = members.iter().find(|(k, _)| !allowed.contains(&k.as_str())) {
        return Err(Error::new(format!("query: {path}: has an unknown key `{bad}`")));
    }
    Ok(members)
}

fn member<'v>(members: &'v [(String, Value)], key: &str) -> Option<&'v Value> {
    members.iter().find(|(k, _)| k == key).map(|(_, v)| v)
}

fn parse_vec3(v: &Value, key: &str, path: &str) -> Result<[f64; 3]> {
    let bad = || Error::new(format!("query: {path}: \"{key}\" must be 3 numbers"));
    let Value::Arr(items) = v else { return Err(bad()) };
    if items.len() != 3 {
        return Err(bad());
    }
    let mut out = [0.0; 3];
    for (o, i) in out.iter_mut().zip(items) {
        match i {
            Value::Num(x) if x.is_finite() => *o = *x,
            _ => return Err(bad()),
        }
    }
    Ok(out)
}

/// An object with `vector` (3 numbers; `dir` not zero) and optionally `opt` (not negative;
/// an angle below pi/2).
fn parse_aim(v: &Value, vector: &str, opt: &str, path: &str) -> Result<Aim> {
    let members = object(v, &[vector, opt], path)?;
    let Some(d) = member(members, vector) else { return Err(Error::new(format!("query: {path}: \"{vector}\" is missing"))) };
    let dir = parse_vec3(d, vector, path)?;
    if vector == "dir" && dir == [0.0; 3] {
        return Err(Error::new(format!("query: {path}: \"dir\" must not be zero")));
    }
    let opt_value = match member(members, opt) {
        None => None,
        Some(o) => {
            let x = parse_number(o, opt, path, true)?;
            if opt == "angle" && x >= std::f64::consts::FRAC_PI_2 {
                return Err(Error::new(format!("query: {path}: \"angle\" must be below pi/2")));
            }
            Some(x)
        }
    };
    Ok(Aim { dir: dir.into(), opt: opt_value })
}

fn parse_cmp(v: &Value, path: &str) -> Result<Cmp> {
    let members = object(v, &["eq", "tol", "lo", "hi"], path)?;
    let needs = || Error::new(format!("query: {path}: needs \"eq\", or \"lo\" and/or \"hi\""));
    let num = |key: &str| member(members, key).map(|x| parse_number(x, key, path, false)).transpose();
    let (eq, lo, hi) = (num("eq")?, num("lo")?, num("hi")?);
    if eq.is_some() {
        if lo.is_some() || hi.is_some() {
            return Err(needs());
        }
        let tol = member(members, "tol").map(|t| parse_number(t, "tol", path, true)).transpose()?;
        return Ok(Cmp { eq, tol, lo: None, hi: None });
    }
    if member(members, "tol").is_some() {
        return Err(Error::new(format!("query: {path}: \"tol\" goes with \"eq\"")));
    }
    if lo.is_none() && hi.is_none() {
        return Err(needs());
    }
    if let (Some(l), Some(h)) = (lo, hi) {
        if l > h {
            return Err(Error::new(format!("query: {path}: \"lo\" must not exceed \"hi\"")));
        }
    }
    Ok(Cmp { eq: None, tol: None, lo, hi })
}

fn parse_ref(v: &Value, entity: Entity, path: &str) -> Result<Vec<f64>> {
    let keys: &[&str] = match entity {
        Entity::Faces => &["surface", "at", "normal", "extent"],
        Entity::Edges => &["curve", "mid", "tangent", "length", "faces", "span"],
        Entity::Vertices => &["at"],
    };
    let members = object(v, keys, path)?;
    if let Some(k) = keys.iter().find(|k| member(members, k).is_none()) {
        return Err(Error::new(format!("query: {path}: \"{k}\" is missing")));
    }
    let num = |key: &str| parse_number(member(members, key).unwrap(), key, path, false);
    let vec = |key: &str| parse_vec3(member(members, key).unwrap(), key, path);
    let mut out = Vec::new();
    match entity {
        Entity::Faces => {
            out.push(num("surface")?);
            out.extend(vec("at")?);
            out.extend(vec("normal")?);
            out.push(num("extent")?);
        }
        Entity::Edges => {
            out.push(num("curve")?);
            out.extend(vec("mid")?);
            out.extend(vec("tangent")?);
            out.push(num("length")?);
            let bad = || Error::new(format!("query: {path}: \"faces\" must be 2 vectors of 3 numbers"));
            let Value::Arr(two) = member(members, "faces").unwrap() else { return Err(bad()) };
            if two.len() != 2 {
                return Err(bad());
            }
            for t in two {
                out.extend(parse_vec3(t, "faces", path).map_err(|_| bad())?);
            }
            out.push(num("span")?);
        }
        Entity::Vertices => out.extend(vec("at")?),
    }
    Ok(out)
}

fn parse_steps(v: &Value, entity: Entity, path: &str) -> Result<Vec<Step>> {
    let Value::Arr(items) = v else { return Err(Error::new(format!("query: {path}: steps must be a list"))) };
    items.iter().enumerate().map(|(i, s)| parse_step(s, entity, &format!("{path}[{i}]"))).collect()
}

fn parse_step(s: &Value, entity: Entity, path: &str) -> Result<Step> {
    let Value::Obj(members) = s else { return Err(Error::new(format!("query: {path}: a step is an object"))) };
    let has_convexity = members.iter().any(|(k, _)| k == "convexity");
    let keys: Vec<&(String, Value)> = members.iter().filter(|(k, _)| k != "angle" || !has_convexity).collect();
    if keys.len() != 1 {
        return Err(Error::new(format!("query: {path}: a step has one key")));
    }
    let (name, v) = (keys[0].0.as_str(), &keys[0].1);
    let here = format!("{path}.{name}");
    Ok(match name {
        "kind" => {
            let words: Vec<&Value> = match v {
                Value::Arr(items) => items.iter().collect(),
                one => vec![one],
            };
            if words.is_empty() {
                return Err(Error::new(format!("query: {here}: needs at least one kind")));
            }
            let mut out = Vec::new();
            for w in words {
                let Value::Str(w) = w else { return Err(Error::new(format!("query: {here}: must be a kind word or a list of them"))) };
                out.push(w.clone());
            }
            Step::Kind(out)
        }
        "radius" => Step::Radius(parse_cmp(v, &here)?),
        "area" => Step::Area(parse_cmp(v, &here)?),
        "length" => Step::Length(parse_cmp(v, &here)?),
        "facing" => Step::Facing(parse_aim(v, "dir", "angle", &here)?),
        "parallel" => Step::Parallel(parse_aim(v, "dir", "angle", &here)?),
        "perpendicular" => Step::Perpendicular(parse_aim(v, "dir", "angle", &here)?),
        "max" => Step::Max(parse_aim(v, "dir", "tol", &here)?),
        "min" => Step::Min(parse_aim(v, "dir", "tol", &here)?),
        "nearest" => Step::Nearest(parse_aim(v, "to", "tol", &here)?),
        "largest" | "smallest" => {
            let members = object(v, &["tol"], &here)?;
            let tol = member(members, "tol").map(|t| parse_number(t, "tol", &here, true)).transpose()?;
            if name == "largest" {
                Step::Largest(tol)
            } else {
                Step::Smallest(tol)
            }
        }
        "ref" => Step::Ref(parse_ref(v, entity, &here)?),
        "convexity" => {
            const WORDS: [&str; 5] = ["convex", "concave", "smooth", "mixed", "open"];
            let Value::Str(w) = v else {
                return Err(Error::new(format!("query: {here}: must be a convexity word (convex, concave, smooth, mixed, open)")));
            };
            let Some(word) = WORDS.iter().find(|k| **k == w) else {
                return Err(Error::new(format!("query: {here}: `{w}` is not a convexity (convex, concave, smooth, mixed, open)")));
            };
            let angle = member(members, "angle").map(|a| parse_number(a, "angle", &here, true)).transpose()?;
            if angle.is_some_and(|a| a >= std::f64::consts::FRAC_PI_2) {
                return Err(Error::new(format!("query: {here}: \"angle\" must be below pi/2")));
            }
            Step::Convexity(word, angle)
        }
        "of" => Step::Of(parse_query(v, &here)?),
        "adjacent" => Step::Adjacent(parse_query(v, &here)?),
        "shell" => match v {
            Value::Str(w) => match w.as_str() {
                "outer" => Step::Shell(ShellPick::Outer),
                "void" => Step::Shell(ShellPick::Void),
                "open" => Step::Shell(ShellPick::Open),
                _ => return Err(Error::new(format!("query: {here}: `{w}` is not a shell kind (outer, void, open)"))),
            },
            Value::Num(x) if *x >= 0.0 && x.fract() == 0.0 && *x < 4e9 => Step::Shell(ShellPick::Index(*x as u32)),
            Value::Num(_) => return Err(Error::new(format!("query: {here}: a shell number must be a whole number, not negative"))),
            _ => return Err(Error::new(format!("query: {here}: must be a shell kind (outer, void, open) or a shell number"))),
        },
        "outer_loop" | "inner_loops" => {
            let q = parse_query(v, &here)?;
            if q.entity != Entity::Faces {
                return Err(Error::new(format!("query: {here}: needs a query of faces, not {}", q.entity)));
            }
            if name == "outer_loop" {
                Step::OuterLoop(q)
            } else {
                Step::InnerLoops(q)
            }
        }
        "cap" => match v {
            Value::Str(w) => match w.as_str() {
                "start" => Step::Cap(CapPick::Start),
                "end" => Step::Cap(CapPick::End),
                "any" => Step::Cap(CapPick::Any),
                _ => return Err(Error::new(format!("query: {here}: `{w}` is not a cap (start, end, any)"))),
            },
            _ => return Err(Error::new(format!("query: {here}: must be a cap word (start, end, any)"))),
        },
        "within" => {
            let members = object(v, &["to", "radius"], &here)?;
            let Some(to) = member(members, "to") else { return Err(Error::new(format!("query: {here}: \"to\" is missing"))) };
            let to = parse_vec3(to, "to", &here)?;
            let Some(r) = member(members, "radius") else { return Err(Error::new(format!("query: {here}: \"radius\" is missing"))) };
            Step::Within(to, parse_number(r, "radius", &here, true)?)
        }
        "intersects_line" | "on_axis" | "intersects_plane" | "on_plane" | "in_front_of" => {
            let key = if matches!(name, "intersects_line" | "on_axis") { "dir" } else { "normal" };
            let members = object(v, &["origin", key, "tol"], &here)?;
            let need = |k: &str| member(members, k).ok_or_else(|| Error::new(format!("query: {here}: \"{k}\" is missing")));
            let origin = parse_vec3(need("origin")?, "origin", &here)?;
            let dir = parse_vec3(need(key)?, key, &here)?;
            if dir == [0.0; 3] {
                return Err(Error::new(format!("query: {here}: \"{key}\" must not be zero")));
            }
            let tol = member(members, "tol").map(|t| parse_number(t, "tol", &here, true)).transpose()?;
            const NAMES: [&str; 5] = ["intersects_line", "on_axis", "intersects_plane", "on_plane", "in_front_of"];
            let name = NAMES.iter().find(|n| **n == name).copied().unwrap_or("intersects_line");
            if key == "dir" {
                Step::Line(name, origin, dir, tol)
            } else {
                Step::Plane(name, origin, dir, tol)
            }
        }
        "matching" => {
            let q = parse_query(v, &here)?;
            if q.entity != entity {
                return Err(Error::new(format!("query: {here}: needs a query of {entity}, not {}", q.entity)));
            }
            Step::Matching(q)
        }
        "has_attribute" => {
            let members = object(v, &["key", "value", "pattern"], &here)?;
            let key = match member(members, "key") {
                Some(Value::Str(k)) if !k.is_empty() => k.clone(),
                Some(Value::Str(_)) => return Err(Error::new(format!("query: {here}: \"key\" must not be empty"))),
                Some(_) => return Err(Error::new(format!("query: {here}: \"key\" must be text"))),
                None => return Err(Error::new(format!("query: {here}: \"key\" is missing"))),
            };
            let test = match (member(members, "value"), member(members, "pattern")) {
                (Some(_), Some(_)) => return Err(Error::new(format!("query: {here}: takes \"value\" or \"pattern\", not both"))),
                (None, None) => AttrTest::Any,
                (None, Some(Value::Str(p))) => AttrTest::Pattern(p.clone()),
                (None, Some(_)) => return Err(Error::new(format!("query: {here}: \"pattern\" must be text"))),
                (Some(value), None) => AttrTest::Value(match value {
                    Value::Str(t) => AttributeValue::Text(t.clone()),
                    Value::Num(x) => AttributeValue::Number(*x),
                    Value::Arr(_) => AttributeValue::Point(
                        parse_vec3(value, "value", &here).map_err(|_| Error::new(format!("query: {here}: \"value\" must be text, a number or 3 numbers")))?,
                    ),
                    _ => return Err(Error::new(format!("query: {here}: \"value\" must be text, a number or 3 numbers"))),
                }),
            };
            Step::HasAttribute(key, test)
        }
        "between" => {
            let Value::Arr(two) = v else { return Err(Error::new(format!("query: {here}: needs 2 queries"))) };
            if two.len() != 2 {
                return Err(Error::new(format!("query: {here}: needs 2 queries")));
            }
            Step::Between(parse_query(&two[0], &format!("{here}[0]"))?, parse_query(&two[1], &format!("{here}[1]"))?)
        }
        "not" => Step::Not(parse_steps(v, entity, &here)?),
        "and" | "or" => {
            let Value::Arr(branches) = v else { return Err(Error::new(format!("query: {here}: must be a list of step lists"))) };
            if branches.is_empty() {
                return Err(Error::new(format!("query: {here}: needs at least one branch")));
            }
            let parsed = branches.iter().enumerate().map(|(i, b)| parse_steps(b, entity, &format!("{here}[{i}]"))).collect::<Result<Vec<_>>>()?;
            if name == "and" {
                Step::And(parsed)
            } else {
                Step::Or(parsed)
            }
        }
        _ => return Err(Error::new(format!("query: {path}: unknown step `{name}`"))),
    })
}

fn parse_query(v: &Value, path: &str) -> Result<Query> {
    let where_ = if path.is_empty() { "the query" } else { path };
    let Value::Obj(members) = v else { return Err(Error::new(format!("query: {where_} is an object with one key: faces, edges or vertices"))) };
    if members.len() != 1 {
        return Err(Error::new(format!("query: {where_} is an object with one key: faces, edges or vertices")));
    }
    let (root, steps) = (&members[0].0, &members[0].1);
    let entity = match root.as_str() {
        "faces" => Entity::Faces,
        "edges" => Entity::Edges,
        "vertices" => Entity::Vertices,
        other => return Err(Error::new(format!("query: {where_}: the root is faces, edges or vertices, not `{other}`"))),
    };
    Ok(Query { entity, steps: parse_steps(steps, entity, &join(path, root))?, error: None })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn numbers_are_written_the_way_the_library_writes_them() {
        for (x, want) in [
            (0.0, "0"),
            (-0.0, "0"),
            (3.0, "3"),
            (-2.0, "-2"),
            (0.5, "0.5"),
            (1e-6, "1e-6"),
            (1e-5, "0.00001"),
            (0.1 + 0.2, "0.30000000000000004"),
            (1.5e-7, "1.5e-7"),
            (9.5e15, "9500000000000000.0"),
            (1e16, "1e+16"),
            (1.25e20, "1.25e+20"),
            (2f64.powi(60), "1.152921504606847e+18"),
            (2f64.powi(-24), "5.960464477539063e-8"),
            (2f64.powi(-30), "9.313225746154785e-10"),
            (5e-324, "5e-324"),
            (f64::from_bits(1), "5e-324"),
        ] {
            assert_eq!(num_text(x), want, "{x:?}");
        }
    }

    #[test]
    fn a_query_writes_its_canonical_json_and_reads_it_back() {
        let top = Query::faces().planar().facing(Z).max(Z);
        let q = Query::edges().of(&top).convex();
        let text = q.to_json().unwrap();
        assert_eq!(
            text,
            r#"{"edges":[{"of":{"faces":[{"kind":"plane"},{"facing":{"dir":[0,0,1]}},{"max":{"dir":[0,0,1]}}]}},{"convexity":"convex"}]}"#
        );
        assert_eq!(Query::from_json(&text).unwrap(), q);
        // immutable: a clone is extended, the base is not
        let base = Query::faces();
        let longer = base.clone().planar();
        assert_eq!(base.to_json().unwrap(), r#"{"faces":[]}"#);
        assert_ne!(longer, base);
    }

    #[test]
    fn every_step_survives_the_text() {
        let fr = [1.0, 0.0, 0.0, 5.0, 0.0, 0.0, 1.0, 2.5];
        let er = [0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 3.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.5];
        let rich = Query::faces()
            .kind(&["plane", "cone"])
            .radius(1.0)
            .radius(Cmp::eq(2.0).tol(0.1))
            .radius(..=5.0)
            .area(1.0..)
            .facing_within(Z, 0.1)
            .parallel(X)
            .perpendicular([0.0, 1.0, 0.0])
            .ref_(&fr)
            .and([planar(), radius(1.0)])
            .or([cylindrical(), conical()])
            .not(radius(1.0..=2.0))
            .max_within(Z, 0.01)
            .min(X)
            .largest_within(1e-6)
            .smallest()
            .nearest_within([0.0, 0.0, 0.0], 0.5);
        assert_eq!(Query::from_json(&rich.to_json().unwrap()).unwrap(), rich);
        let edges = Query::edges().linear().length(2.0).length(1.0..=3.0).concave_within(0.2).smooth().ref_(&er).between(Query::faces(), Query::faces());
        assert_eq!(Query::from_json(&edges.to_json().unwrap()).unwrap(), edges);
        assert_eq!(Query::vertices().ref_(&[1.0, 2.0, 3.0]).to_json().unwrap(), r#"{"vertices":[{"ref":{"at":[1,2,3]}}]}"#);
        assert_eq!(Query::faces().ref_(&fr).to_json().unwrap(), r#"{"faces":[{"ref":{"surface":1,"at":[0,0,5],"normal":[0,0,1],"extent":2.5}}]}"#);
        assert_eq!(
            Query::faces().radius(1e-6).radius(1e-5).radius(0.1 + 0.2).to_json().unwrap(),
            r#"{"faces":[{"radius":{"eq":1e-6}},{"radius":{"eq":0.00001}},{"radius":{"eq":0.30000000000000004}}]}"#
        );
        assert_eq!(Query::faces().facing(neg(Z)).to_json().unwrap(), r#"{"faces":[{"facing":{"dir":[0,0,-1]}}]}"#);
    }

    #[test]
    fn operators_lower_to_and_and_or() {
        let both = Query::faces().planar() & Query::faces().facing(Z);
        assert_eq!(both.to_json().unwrap(), r#"{"faces":[{"and":[[{"kind":"plane"}],[{"facing":{"dir":[0,0,1]}}]]}]}"#);
        let either = Query::faces().planar() | Query::faces().cylindrical();
        assert_eq!(either.to_json().unwrap(), r#"{"faces":[{"or":[[{"kind":"plane"}],[{"kind":"cylinder"}]]}]}"#);
    }

    #[test]
    fn an_operator_refuses_two_entities_when_written() {
        let want = "query: `|` needs two queries of the same entity, not faces and edges";
        let q = Query::faces() | Query::edges();
        assert_eq!(q.to_json().unwrap_err().to_string(), want);
        assert_eq!((Query::faces() & Query::edges()).to_json().unwrap_err().to_string(), want.replace('|', "&"));
        // the refusal survives being nested
        assert_eq!(Query::vertices().of(q).to_json().unwrap_err().to_string(), want);
    }

    #[test]
    fn a_bad_query_is_refused_when_written() {
        let msg = |q: Query| q.to_json().unwrap_err().to_string();
        assert_eq!(msg(Query::faces().radius(f64::NAN)), "query: radius eq must be a finite number");
        assert_eq!(msg(Query::faces().facing([1.0, f64::INFINITY, 0.0])), "query: facing dir must be a finite number");
        assert_eq!(msg(Query::faces().radius(Cmp::between(1.0, 2.0).tol(0.1))), "query: radius: tol goes with eq");
        assert!(msg(Query::faces().ref_(&[1.0, 2.0])).starts_with("query: ref: a reference for a face query is 8 numbers"));
        assert_eq!(msg(Query::faces().kind(&[])), "query: kind: needs at least one kind");
    }

    #[test]
    fn from_json_refuses_what_is_not_a_query() {
        let msg = |t: &str| Query::from_json(t).unwrap_err().to_string();
        assert!(msg(r#"{"faces":[{"radius":{"eq":NaN}}]}"#).contains("not a JSON number"));
        assert!(msg("{").starts_with("query: not valid JSON"));
        assert_eq!(msg(r#"{"faces":[{"nope":1}]}"#), "query: faces[0]: unknown step `nope`");
        assert_eq!(msg(r#"{"faces":[{"facing":{"dir":[1,2]}}]}"#), "query: faces[0].facing: \"dir\" must be 3 numbers");
        assert_eq!(msg(r#"{"faces":[{"radius":{}}]}"#), "query: faces[0].radius: needs \"eq\", or \"lo\" and/or \"hi\"");
        assert_eq!(msg(r#"{"faces":[{"facing":{"dir":[0,0,0]}}]}"#), "query: faces[0].facing: \"dir\" must not be zero");
        assert_eq!(msg(r#"{"faces":[{"facing":{"dir":[0,0,1],"angle":2}}]}"#), "query: faces[0].facing: \"angle\" must be below pi/2");
        assert_eq!(msg(r#"{"solids":[]}"#), "query: the query: the root is faces, edges or vertices, not `solids`");
        assert_eq!(msg(r#"{"faces":[{"kind":"plane","area":{"eq":1}}]}"#), "query: faces[0]: a step has one key");
        assert_eq!(msg(r#"{"faces":[{"radius":{"lo":3,"hi":1}}]}"#), "query: faces[0].radius: \"lo\" must not exceed \"hi\"");
        assert_eq!(msg(r#"{"faces":[{"radius":{"eq":"3 mm"}}]}"#), "query: faces[0].radius: \"eq\" must be a number");
        assert_eq!(msg(r#"{"faces":[]} x"#), "query: not valid JSON (trailing text at byte 13)");
        assert_eq!(msg(r#"{"edges":[{"convexity":"convex","angle":2}]}"#), "query: edges[0].convexity: \"angle\" must be below pi/2");
    }

    #[test]
    fn a_key_given_twice_is_the_last_one() {
        let q = Query::from_json(r#"{"faces":[{"radius":{"eq":1,"eq":2}},{"kind":"plane","kind":"cone"}]}"#).unwrap();
        assert_eq!(q.to_json().unwrap(), r#"{"faces":[{"radius":{"eq":2}},{"kind":"cone"}]}"#);
        let root = Query::from_json(r#"{"faces":[],"faces":[{"kind":"plane"}]}"#).unwrap();
        assert_eq!(root.to_json().unwrap(), r#"{"faces":[{"kind":"plane"}]}"#);
    }

    #[test]
    fn the_space_and_attribute_steps_write_the_kernels_json() {
        for (q, want) in [
            (Query::faces().within([1.0, 2.0, 3.0], 0.5), r#"{"faces":[{"within":{"to":[1,2,3],"radius":0.5}}]}"#),
            (Query::vertices().contains_point([0.0, 0.0, 4.0]), r#"{"vertices":[{"within":{"to":[0,0,4],"radius":0}}]}"#),
            (Query::edges().intersects_line([0.0; 3], Z), r#"{"edges":[{"intersects_line":{"origin":[0,0,0],"dir":[0,0,1]}}]}"#),
            (Query::edges().intersects_line_within([0.0; 3], X, 0.01), r#"{"edges":[{"intersects_line":{"origin":[0,0,0],"dir":[1,0,0],"tol":0.01}}]}"#),
            (Query::faces().on_axis([1.0, 0.0, 0.0], Z), r#"{"faces":[{"on_axis":{"origin":[1,0,0],"dir":[0,0,1]}}]}"#),
            (Query::faces().on_axis_within([1.0, 0.0, 0.0], Z, 1e-6), r#"{"faces":[{"on_axis":{"origin":[1,0,0],"dir":[0,0,1],"tol":1e-6}}]}"#),
            (Query::faces().intersects_plane([0.0, 0.0, 1.5], Z), r#"{"faces":[{"intersects_plane":{"origin":[0,0,1.5],"normal":[0,0,1]}}]}"#),
            (Query::faces().on_plane([0.0, 0.0, 4.0], Z), r#"{"faces":[{"on_plane":{"origin":[0,0,4],"normal":[0,0,1]}}]}"#),
            (Query::edges().in_front_of_within([0.0; 3], X, 0.5), r#"{"edges":[{"in_front_of":{"origin":[0,0,0],"normal":[1,0,0],"tol":0.5}}]}"#),
            (Query::faces().matching(Query::faces().planar().max(Z)), r#"{"faces":[{"matching":{"faces":[{"kind":"plane"},{"max":{"dir":[0,0,1]}}]}}]}"#),
            (Query::edges().has_attribute("role"), r#"{"edges":[{"has_attribute":{"key":"role"}}]}"#),
            (Query::edges().has_attribute_value("role", "datum"), r#"{"edges":[{"has_attribute":{"key":"role","value":"datum"}}]}"#),
            (Query::faces().has_attribute_value("mass", 2.5), r#"{"faces":[{"has_attribute":{"key":"mass","value":2.5}}]}"#),
            (Query::vertices().has_attribute_value("at", AttributeValue::point([1.0, 2.0, 3.0])), r#"{"vertices":[{"has_attribute":{"key":"at","value":[1,2,3]}}]}"#),
            (Query::faces().has_attribute_matching("name", "lid*"), r#"{"faces":[{"has_attribute":{"key":"name","pattern":"lid*"}}]}"#),
        ] {
            assert_eq!(q.to_json().unwrap(), want);
            assert_eq!(Query::from_json(want).unwrap(), q, "{want}");
        }
        // a vector is written as its three numbers, and reads back as a point
        assert_eq!(
            Query::faces().has_attribute_value("n", AttributeValue::vector([0.0, 0.0, 1.0])).to_json().unwrap(),
            r#"{"faces":[{"has_attribute":{"key":"n","value":[0,0,1]}}]}"#
        );
        let msg = |q: Query| q.to_json().unwrap_err().to_string();
        assert_eq!(msg(Query::faces().within([0.0; 3], -1.0)), "query: within: the radius must not be negative");
        assert_eq!(msg(Query::faces().on_plane([0.0; 3], [0.0; 3])), "query: on_plane: the normal must not be zero");
        assert_eq!(msg(Query::faces().matching(Query::edges())), "query: matching: needs a query of faces, not edges");
        assert_eq!(msg(Query::faces().has_attribute("")), "query: has_attribute: the key must not be empty");
        let bad = |t: &str| Query::from_json(t).unwrap_err().to_string();
        assert_eq!(bad(r#"{"faces":[{"within":{"to":[0,0,0],"radius":-1}}]}"#), "query: faces[0].within: \"radius\" must not be negative");
        assert_eq!(bad(r#"{"edges":[{"on_axis":{"origin":[0,0,0],"dir":[0,0,0]}}]}"#), "query: edges[0].on_axis: \"dir\" must not be zero");
        assert_eq!(bad(r#"{"faces":[{"matching":{"edges":[]}}]}"#), "query: faces[0].matching: needs a query of faces, not edges");
        assert_eq!(bad(r#"{"faces":[{"has_attribute":{"key":"k","value":1,"pattern":"x"}}]}"#), "query: faces[0].has_attribute: takes \"value\" or \"pattern\", not both");
    }

    #[test]
    fn a_direction_constant_negates() {
        assert_eq!(Query::faces().facing(-Z).to_json().unwrap(), r#"{"faces":[{"facing":{"dir":[0,0,-1]}}]}"#);
        assert_eq!(Query::faces().min(-X).to_json().unwrap(), Query::faces().min(neg(X)).to_json().unwrap());
        assert_eq!(Query::faces().parallel([0.0, 1.0, 0.0]).to_json().unwrap(), Query::faces().parallel(Y).to_json().unwrap());
    }
}
