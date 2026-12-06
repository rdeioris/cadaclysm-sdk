package blacksmith

import (
	"fmt"
	"math"
	"math/big"
	"slices"
	"strconv"
	"strings"
	"unicode/utf8"
)

// ---- queries --------------------------------------------------------------------------------
//
// A Query is which faces, edges or vertices of a solid, as a rule and not a set of ids:
//
//	top, _ := part.Faces().Planar().Facing(blacksmith.Z).Max(blacksmith.Z).One()
//	rim, _ := part.Edges().Of(part.Faces().Planar().Facing(blacksmith.Z)).Convex().All()
//
// It is immutable: every method returns the next query. It carries its root (Faces, Edges,
// Vertices) and its steps, writes the canonical JSON the library reads (JSON) and reads it back
// (FromJSON). solid.Faces(), solid.Edges() and solid.Vertices() give a query that already holds
// its solid, so its terminals take no argument; it still runs on the solid you hand AllOn,
// OneOn or FirstOn. The terminals are All (every id, ascending, maybe none), One (exactly one)
// and First (the lowest, at least one).
//
// The verbs that take face or edge ids have a Q twin that takes a query instead (FilletQ,
// ShellQ, FaceFrameQ, ...): the query is resolved on the verb's own solid. Where a verb takes
// both faces and edges (WithDimensionQ, WithToleranceQ, WithNoteQ), each side is an IDs: a
// Query, or IDList{...} for plain ids.

// QueryEntity is what a Query picks.
type QueryEntity int

const (
	// QueryFaces picks faces.
	QueryFaces QueryEntity = iota
	// QueryEdges picks edges.
	QueryEdges
	// QueryVertices picks vertices.
	QueryVertices
)

// Word is the root key: "faces", "edges" or "vertices".
func (e QueryEntity) Word() string {
	switch e {
	case QueryEdges:
		return "edges"
	case QueryVertices:
		return "vertices"
	}
	return "faces"
}

// X, Y and Z are the world's directions; Neg turns one round: Neg(Z) is straight down.
// They are variables because Go has no constant arrays: do not assign to them.
var (
	X = [3]float64{1, 0, 0}
	Y = [3]float64{0, 1, 0}
	Z = [3]float64{0, 0, 1}
)

// Neg is v turned round.
func Neg(v [3]float64) [3]float64 { return [3]float64{-v[0], -v[1], -v[2]} }

// Cmp is a comparison of a measurement: equal to a value within a tolerance, or between
// bounds. Radius(x) is RadiusCmp(Eq(x)).
type Cmp struct {
	eq, tol, lo, hi *float64
}

func ptr(x float64) *float64 { return &x }

// Eq is within the default tolerance of x.
func Eq(x float64) Cmp { return Cmp{eq: ptr(x)} }

// EqTol is within tol of x.
func EqTol(x, tol float64) Cmp { return Cmp{eq: ptr(x), tol: ptr(tol)} }

// Between is from lo to hi, inclusive.
func Between(lo, hi float64) Cmp { return Cmp{lo: ptr(lo), hi: ptr(hi)} }

// AtLeast is lo or more.
func AtLeast(lo float64) Cmp { return Cmp{lo: ptr(lo)} }

// AtMost is hi or less.
func AtMost(hi float64) Cmp { return Cmp{hi: ptr(hi)} }

type qKind int

const (
	qkKind qKind = iota
	qkRadius
	qkArea
	qkLength
	qkFacing
	qkParallel
	qkPerpendicular
	qkConvexity
	qkOf
	qkAdjacent
	qkBetween
	qkRef
	qkNot
	qkAnd
	qkOr
	qkMax
	qkMin
	qkLargest
	qkSmallest
	qkNearest
	qkShell
	qkOuterLoop
	qkInnerLoops
	qkCap
	qkWithin
	qkIntersectsLine
	qkOnAxis
	qkIntersectsPlane
	qkOnPlane
	qkInFrontOf
	qkMatching
	qkHasAttribute
)

// qStep is one step of a query; the fields a step does not use stay empty.
type qStep struct {
	kind     qKind
	words    []string // kind
	cmp      Cmp      // radius, area, length
	vec      [3]float64
	opt      *float64 // an angle or a tolerance
	word     string   // convexity, shell kind, cap
	ref      []float64
	subs     []Query         // of, adjacent, between, outer_loop, inner_loops, matching
	branches [][]qStep       // not (one), and, or
	vec2     [3]float64      // a line's dir, a plane's normal (vec is the origin)
	key      string          // has_attribute
	attr     *AttributeValue // has_attribute's value
	pattern  *string         // has_attribute's pattern
}

// lineStep is a step on a line or a plane: origin, a direction (or normal) and an optional tol.
func lineStep(kind qKind, origin, dir [3]float64, tol []float64) qStep {
	s := qStep{kind: kind, vec: origin, vec2: dir}
	if len(tol) > 0 {
		s.opt = ptr(tol[0])
	}
	return s
}

func aimStep(kind qKind, v [3]float64, opt []float64) qStep {
	s := qStep{kind: kind, vec: v}
	if len(opt) > 0 {
		s.opt = ptr(opt[0])
	}
	return s
}

// Query is which faces, edges or vertices of a solid: see the section above.
type Query struct {
	entity QueryEntity
	steps  []qStep
	// err is a refusal recorded when the query was built (Or or And of two entities), given
	// back by JSON and by every terminal.
	err   string
	bound *Solid
}

// Filter is bare steps with no root yet: what Not, And and Or take. Filters is the empty one
// (blacksmith.Filters.Planar()) and the step methods chain on; a Query's Filter method is its
// steps with its root dropped.
type Filter struct {
	steps []qStep
}

// Filters is the empty Filter, for Not, And and Or:
// solid.Faces().Not(blacksmith.Filters.Planar()).
var Filters Filter

// Faces is every face of whatever solid it is run on, before any step.
func Faces() Query { return Query{entity: QueryFaces} }

// Edges is every edge of whatever solid it is run on.
func Edges() Query { return Query{entity: QueryEdges} }

// Vertices is every vertex of whatever solid it is run on.
func Vertices() Query { return Query{entity: QueryVertices} }

// Entity is what this query picks.
func (q Query) Entity() QueryEntity { return q.entity }

// Filter is this query's steps with its root dropped, for Not, And and Or.
func (q Query) Filter() Filter { return Filter{steps: q.steps} }

func (q Query) with(s qStep) Query {
	q.steps = append(slices.Clone(q.steps), s)
	return q
}

func (f Filter) with(s qStep) Filter {
	f.steps = append(slices.Clone(f.steps), s)
	return f
}

func combine(a, b Query, op string, kind qKind) Query {
	held := a.bound
	if held == nil {
		held = b.bound
	}
	if a.entity != b.entity {
		return Query{entity: a.entity, bound: held,
			err: "query: `" + op + "` needs two queries of the same entity, not " + a.entity.Word() + " and " + b.entity.Word()}
	}
	err := a.err
	if err == "" {
		err = b.err
	}
	return Query{entity: a.entity, bound: held, err: err,
		steps: []qStep{{kind: kind, branches: [][]qStep{a.steps, b.steps}}}}
}

// Or is what either keeps. Two queries of different entities give a query that errors when it is
// written or run ("query: `|` needs two queries of the same entity, not faces and edges").
func Or(a, b Query) Query { return combine(a, b, "|", qkOr) }

// And is what both keep; refused as Or is for two entities.
func And(a, b Query) Query { return combine(a, b, "&", qkAnd) }

// Not is a free filter keeping what is left when f is taken away.
func Not(f Filter) Filter { return Filters.Not(f) }

func branchesOf(filters []Filter) [][]qStep {
	out := make([][]qStep, len(filters))
	for i, f := range filters {
		out[i] = f.steps
	}
	return out
}

// ---- the step methods, on Query and on Filter ----

// Kind keeps the faces whose surface kind, or the edges whose curve kind, is one of words
// ("plane", "cylinder", "cone", "sphere", "torus", "line", "circle", ...).
func (q Query) Kind(words ...string) Query {
	return q.with(qStep{kind: qkKind, words: slices.Clone(words)})
}

// Planar keeps the planes.
func (q Query) Planar() Query { return q.Kind("plane") }

// Cylindrical keeps the cylinders.
func (q Query) Cylindrical() Query { return q.Kind("cylinder") }

// Conical keeps the cones.
func (q Query) Conical() Query { return q.Kind("cone") }

// Spherical keeps the spheres.
func (q Query) Spherical() Query { return q.Kind("sphere") }

// Toroidal keeps the tori.
func (q Query) Toroidal() Query { return q.Kind("torus") }

// Linear keeps the line edges.
func (q Query) Linear() Query { return q.Kind("line") }

// Circular keeps the circle edges.
func (q Query) Circular() Query { return q.Kind("circle") }

// Radius keeps what has radius x (the default tolerance).
func (q Query) Radius(x float64) Query { return q.RadiusCmp(Eq(x)) }

// RadiusCmp keeps what has a radius c accepts.
func (q Query) RadiusCmp(c Cmp) Query { return q.with(qStep{kind: qkRadius, cmp: c}) }

// Area keeps the faces of area x.
func (q Query) Area(x float64) Query { return q.AreaCmp(Eq(x)) }

// AreaCmp keeps the faces whose area c accepts.
func (q Query) AreaCmp(c Cmp) Query { return q.with(qStep{kind: qkArea, cmp: c}) }

// Length keeps the edges of length x.
func (q Query) Length(x float64) Query { return q.LengthCmp(Eq(x)) }

// LengthCmp keeps the edges whose length c accepts.
func (q Query) LengthCmp(c Cmp) Query { return q.with(qStep{kind: qkLength, cmp: c}) }

// Facing keeps the planar faces whose outward normal is within angle (radians, optional) of dir.
func (q Query) Facing(dir [3]float64, angle ...float64) Query {
	return q.with(aimStep(qkFacing, dir, angle))
}

// Parallel keeps what is parallel to dir.
func (q Query) Parallel(dir [3]float64, angle ...float64) Query {
	return q.with(aimStep(qkParallel, dir, angle))
}

// Perpendicular keeps what is perpendicular to dir.
func (q Query) Perpendicular(dir [3]float64, angle ...float64) Query {
	return q.with(aimStep(qkPerpendicular, dir, angle))
}

// Convex keeps the edges whose faces meet convex (angle: radians, optional).
func (q Query) Convex(angle ...float64) Query { return q.with(convexity("convex", angle)) }

// Concave keeps the edges whose faces meet concave.
func (q Query) Concave(angle ...float64) Query { return q.with(convexity("concave", angle)) }

// Smooth keeps the edges whose faces meet smooth.
func (q Query) Smooth(angle ...float64) Query { return q.with(convexity("smooth", angle)) }

func convexity(word string, angle []float64) qStep {
	s := qStep{kind: qkConvexity, word: word}
	if len(angle) > 0 {
		s.opt = ptr(angle[0])
	}
	return s
}

// Of keeps the entities incident to any entity sub gives (sub is of a different kind).
func (q Query) Of(sub Query) Query { return q.with(qStep{kind: qkOf, subs: []Query{sub}}) }

// Adjacent keeps the entities that share a boundary with sub's (the same kind) and are not in it.
func (q Query) Adjacent(sub Query) Query {
	return q.with(qStep{kind: qkAdjacent, subs: []Query{sub}})
}

// Shell keeps the entities on the shells of a kind ("outer", "void" or "open").
func (q Query) Shell(kind string) Query { return q.with(qStep{kind: qkShell, word: kind}) }

// ShellIndex keeps the entities on shell number n (Solid.Shells).
func (q Query) ShellIndex(n int) Query {
	return q.with(qStep{kind: qkShell, opt: ptr(float64(n))})
}

// OuterLoop keeps the edges (or vertices) on the outer loops of the faces sub gives (a query
// of faces).
func (q Query) OuterLoop(sub Query) Query {
	return q.with(qStep{kind: qkOuterLoop, subs: []Query{sub}})
}

// InnerLoops keeps the edges (or vertices) on the inner loops (holes) of the faces sub gives.
func (q Query) InnerLoops(sub Query) Query {
	return q.with(qStep{kind: qkInnerLoops, subs: []Query{sub}})
}

// Cap keeps the faces that are the caps ("start", "end" or "any") the building extrude or
// partial revolve recorded.
func (q Query) Cap(which string) Query { return q.with(qStep{kind: qkCap, word: which}) }

// Between keeps the edges with one face in a and another in b.
func (q Query) Between(a, b Query) Query {
	return q.with(qStep{kind: qkBetween, subs: []Query{a, b}})
}

// Ref keeps the one entity a recorded reference finds: the numbers the solid's FaceRef (8),
// EdgeRef (15) or VertexRef (3) give.
func (q Query) Ref(ref []float64) Query { return q.with(qStep{kind: qkRef, ref: slices.Clone(ref)}) }

// Not keeps what is left when f is taken away.
func (q Query) Not(f Filter) Query {
	return q.with(qStep{kind: qkNot, branches: [][]qStep{f.steps}})
}

// And keeps what every filter keeps.
func (q Query) And(filters ...Filter) Query {
	return q.with(qStep{kind: qkAnd, branches: branchesOf(filters)})
}

// Or keeps what any filter keeps.
func (q Query) Or(filters ...Filter) Query {
	return q.with(qStep{kind: qkOr, branches: branchesOf(filters)})
}

// Max keeps the entities whose centroid is furthest along dir, ties included (tol optional).
func (q Query) Max(dir [3]float64, tol ...float64) Query {
	return q.with(aimStep(qkMax, dir, tol))
}

// Min keeps the entities whose centroid is furthest against dir, ties included.
func (q Query) Min(dir [3]float64, tol ...float64) Query {
	return q.with(aimStep(qkMin, dir, tol))
}

// Largest keeps the largest faces or edges, ties included.
func (q Query) Largest(tol ...float64) Query { return q.with(aimStep(qkLargest, [3]float64{}, tol)) }

// Smallest keeps the smallest faces or edges, ties included.
func (q Query) Smallest(tol ...float64) Query {
	return q.with(aimStep(qkSmallest, [3]float64{}, tol))
}

// Nearest keeps the entities nearest to point (exact distance, ties included).
func (q Query) Nearest(point [3]float64, tol ...float64) Query {
	return q.with(aimStep(qkNearest, point, tol))
}

// Within keeps the entities within radius of the point to (0: through it).
func (q Query) Within(to [3]float64, radius float64) Query {
	return q.with(qStep{kind: qkWithin, vec: to, opt: ptr(radius)})
}

// ContainsPoint keeps the entities the point p lies on: Within(p, 0).
func (q Query) ContainsPoint(p [3]float64) Query { return q.Within(p, 0) }

// IntersectsLine keeps the entities the infinite line through origin along dir crosses or
// touches (tol optional).
func (q Query) IntersectsLine(origin, dir [3]float64, tol ...float64) Query {
	return q.with(lineStep(qkIntersectsLine, origin, dir, tol))
}

// OnAxis keeps the entities coaxial with the line through origin along dir: cylinders, cones,
// tori, spheres and revolutions about it, circles round it, vertices on it.
func (q Query) OnAxis(origin, dir [3]float64, tol ...float64) Query {
	return q.with(lineStep(qkOnAxis, origin, dir, tol))
}

// IntersectsPlane keeps the entities the plane through origin square to normal crosses or
// touches.
func (q Query) IntersectsPlane(origin, normal [3]float64, tol ...float64) Query {
	return q.with(lineStep(qkIntersectsPlane, origin, normal, tol))
}

// OnPlane keeps the entities lying in the plane.
func (q Query) OnPlane(origin, normal [3]float64, tol ...float64) Query {
	return q.with(lineStep(qkOnPlane, origin, normal, tol))
}

// InFrontOf keeps the entities wholly on the side of the plane its normal points to (touching it
// allowed).
func (q Query) InFrontOf(origin, normal [3]float64, tol ...float64) Query {
	return q.with(lineStep(qkInFrontOf, origin, normal, tol))
}

// Matching keeps the entities on the same surface (curve, point) as an entity sub gives (sub is
// of the same entity).
func (q Query) Matching(sub Query) Query { return q.with(qStep{kind: qkMatching, subs: []Query{sub}}) }

// HasAttribute keeps the entities holding an attribute under key (Solid.WithEdgeAttribute, ...).
func (q Query) HasAttribute(key string) Query { return q.with(qStep{kind: qkHasAttribute, key: key}) }

// HasAttributeValue keeps the entities whose attribute key equals v.
func (q Query) HasAttributeValue(key string, v AttributeValue) Query {
	return q.with(qStep{kind: qkHasAttribute, key: key, attr: &v})
}

// HasAttributeMatching keeps the entities whose attribute key's text form matches the glob
// pattern (`*` any run, `?` any one character).
func (q Query) HasAttributeMatching(key, pattern string) Query {
	return q.with(qStep{kind: qkHasAttribute, key: key, pattern: &pattern})
}

// Kind: see Query.Kind.
func (f Filter) Kind(words ...string) Filter {
	return f.with(qStep{kind: qkKind, words: slices.Clone(words)})
}

// Planar keeps the planes.
func (f Filter) Planar() Filter { return f.Kind("plane") }

// Cylindrical keeps the cylinders.
func (f Filter) Cylindrical() Filter { return f.Kind("cylinder") }

// Conical keeps the cones.
func (f Filter) Conical() Filter { return f.Kind("cone") }

// Spherical keeps the spheres.
func (f Filter) Spherical() Filter { return f.Kind("sphere") }

// Toroidal keeps the tori.
func (f Filter) Toroidal() Filter { return f.Kind("torus") }

// Linear keeps the line edges.
func (f Filter) Linear() Filter { return f.Kind("line") }

// Circular keeps the circle edges.
func (f Filter) Circular() Filter { return f.Kind("circle") }

// Radius keeps what has radius x.
func (f Filter) Radius(x float64) Filter { return f.RadiusCmp(Eq(x)) }

// RadiusCmp keeps what has a radius c accepts.
func (f Filter) RadiusCmp(c Cmp) Filter { return f.with(qStep{kind: qkRadius, cmp: c}) }

// Area keeps the faces of area x.
func (f Filter) Area(x float64) Filter { return f.AreaCmp(Eq(x)) }

// AreaCmp keeps the faces whose area c accepts.
func (f Filter) AreaCmp(c Cmp) Filter { return f.with(qStep{kind: qkArea, cmp: c}) }

// Length keeps the edges of length x.
func (f Filter) Length(x float64) Filter { return f.LengthCmp(Eq(x)) }

// LengthCmp keeps the edges whose length c accepts.
func (f Filter) LengthCmp(c Cmp) Filter { return f.with(qStep{kind: qkLength, cmp: c}) }

// Facing: see Query.Facing.
func (f Filter) Facing(dir [3]float64, angle ...float64) Filter {
	return f.with(aimStep(qkFacing, dir, angle))
}

// Parallel: see Query.Parallel.
func (f Filter) Parallel(dir [3]float64, angle ...float64) Filter {
	return f.with(aimStep(qkParallel, dir, angle))
}

// Perpendicular: see Query.Perpendicular.
func (f Filter) Perpendicular(dir [3]float64, angle ...float64) Filter {
	return f.with(aimStep(qkPerpendicular, dir, angle))
}

// Convex keeps the edges whose faces meet convex.
func (f Filter) Convex(angle ...float64) Filter { return f.with(convexity("convex", angle)) }

// Concave keeps the edges whose faces meet concave.
func (f Filter) Concave(angle ...float64) Filter { return f.with(convexity("concave", angle)) }

// Smooth keeps the edges whose faces meet smooth.
func (f Filter) Smooth(angle ...float64) Filter { return f.with(convexity("smooth", angle)) }

// Of: see Query.Of.
func (f Filter) Of(sub Query) Filter { return f.with(qStep{kind: qkOf, subs: []Query{sub}}) }

// Adjacent: see Query.Adjacent.
func (f Filter) Adjacent(sub Query) Filter {
	return f.with(qStep{kind: qkAdjacent, subs: []Query{sub}})
}

// Between: see Query.Between.
func (f Filter) Between(a, b Query) Filter {
	return f.with(qStep{kind: qkBetween, subs: []Query{a, b}})
}

// Shell: see Query.Shell. It keeps the entities on the shells of a kind ("outer", "void" or "open").
func (f Filter) Shell(kind string) Filter { return f.with(qStep{kind: qkShell, word: kind}) }

// ShellIndex: see Query.ShellIndex. It keeps the entities on shell number n (Solid.Shells).
func (f Filter) ShellIndex(n int) Filter {
	return f.with(qStep{kind: qkShell, opt: ptr(float64(n))})
}

// OuterLoop: see Query.OuterLoop. It keeps the edges (or vertices) on the outer loops of the faces sub gives (a query
// of faces).
func (f Filter) OuterLoop(sub Query) Filter {
	return f.with(qStep{kind: qkOuterLoop, subs: []Query{sub}})
}

// InnerLoops: see Query.InnerLoops. It keeps the edges (or vertices) on the inner loops (holes) of the faces sub gives.
func (f Filter) InnerLoops(sub Query) Filter {
	return f.with(qStep{kind: qkInnerLoops, subs: []Query{sub}})
}

// Cap: see Query.Cap. It keeps the faces that are the caps ("start", "end" or "any") the building extrude or
// partial revolve recorded.
func (f Filter) Cap(which string) Filter { return f.with(qStep{kind: qkCap, word: which}) }

// Ref: see Query.Ref.
func (f Filter) Ref(ref []float64) Filter { return f.with(qStep{kind: qkRef, ref: slices.Clone(ref)}) }

// Not keeps what is left when g is taken away.
func (f Filter) Not(g Filter) Filter {
	return f.with(qStep{kind: qkNot, branches: [][]qStep{g.steps}})
}

// And keeps what every filter keeps.
func (f Filter) And(filters ...Filter) Filter {
	return f.with(qStep{kind: qkAnd, branches: branchesOf(filters)})
}

// Or keeps what any filter keeps.
func (f Filter) Or(filters ...Filter) Filter {
	return f.with(qStep{kind: qkOr, branches: branchesOf(filters)})
}

// Max: see Query.Max.
func (f Filter) Max(dir [3]float64, tol ...float64) Filter {
	return f.with(aimStep(qkMax, dir, tol))
}

// Min: see Query.Min.
func (f Filter) Min(dir [3]float64, tol ...float64) Filter {
	return f.with(aimStep(qkMin, dir, tol))
}

// Largest keeps the largest, ties included.
func (f Filter) Largest(tol ...float64) Filter { return f.with(aimStep(qkLargest, [3]float64{}, tol)) }

// Smallest keeps the smallest, ties included.
func (f Filter) Smallest(tol ...float64) Filter {
	return f.with(aimStep(qkSmallest, [3]float64{}, tol))
}

// Nearest: see Query.Nearest.
func (f Filter) Nearest(point [3]float64, tol ...float64) Filter {
	return f.with(aimStep(qkNearest, point, tol))
}

// Within: see Query.Within.
func (f Filter) Within(to [3]float64, radius float64) Filter {
	return f.with(qStep{kind: qkWithin, vec: to, opt: ptr(radius)})
}

// ContainsPoint: see Query.ContainsPoint.
func (f Filter) ContainsPoint(p [3]float64) Filter { return f.Within(p, 0) }

// IntersectsLine: see Query.IntersectsLine.
func (f Filter) IntersectsLine(origin, dir [3]float64, tol ...float64) Filter {
	return f.with(lineStep(qkIntersectsLine, origin, dir, tol))
}

// OnAxis: see Query.OnAxis.
func (f Filter) OnAxis(origin, dir [3]float64, tol ...float64) Filter {
	return f.with(lineStep(qkOnAxis, origin, dir, tol))
}

// IntersectsPlane: see Query.IntersectsPlane.
func (f Filter) IntersectsPlane(origin, normal [3]float64, tol ...float64) Filter {
	return f.with(lineStep(qkIntersectsPlane, origin, normal, tol))
}

// OnPlane: see Query.OnPlane.
func (f Filter) OnPlane(origin, normal [3]float64, tol ...float64) Filter {
	return f.with(lineStep(qkOnPlane, origin, normal, tol))
}

// InFrontOf: see Query.InFrontOf.
func (f Filter) InFrontOf(origin, normal [3]float64, tol ...float64) Filter {
	return f.with(lineStep(qkInFrontOf, origin, normal, tol))
}

// Matching: see Query.Matching.
func (f Filter) Matching(sub Query) Filter {
	return f.with(qStep{kind: qkMatching, subs: []Query{sub}})
}

// HasAttribute: see Query.HasAttribute.
func (f Filter) HasAttribute(key string) Filter { return f.with(qStep{kind: qkHasAttribute, key: key}) }

// HasAttributeValue: see Query.HasAttributeValue.
func (f Filter) HasAttributeValue(key string, v AttributeValue) Filter {
	return f.with(qStep{kind: qkHasAttribute, key: key, attr: &v})
}

// HasAttributeMatching: see Query.HasAttributeMatching.
func (f Filter) HasAttributeMatching(key, pattern string) Filter {
	return f.with(qStep{kind: qkHasAttribute, key: key, pattern: &pattern})
}

// ---- roots on a solid ----

// Faces is a query for this solid's faces, already holding the solid: its terminals take no
// argument. (The face count is FaceCount.)
func (s *Solid) Faces() Query { return Query{entity: QueryFaces, bound: s} }

// Edges is a query for this solid's edges. (The edge records are EdgeRows.)
func (s *Solid) Edges() Query { return Query{entity: QueryEdges, bound: s} }

// Vertices is a query for this solid's vertices. (The count is VertexCount.)
func (s *Solid) Vertices() Query { return Query{entity: QueryVertices, bound: s} }

// ---- running ----

func (q Query) held() (*Solid, error) {
	if q.err != "" {
		return nil, &BuildError{Message: q.err}
	}
	if q.bound == nil {
		return nil, &BuildError{Message: "query: this " + q.entity.Word() + " query holds no solid: give the terminal one, AllOn(solid)"}
	}
	return q.bound, nil
}

// All is every id the query picks, ascending (maybe none), on the solid it was made from.
func (q Query) All() ([]int, error) {
	s, err := q.held()
	if err != nil {
		return nil, err
	}
	return q.AllOn(s)
}

// One is the single id, on the solid it was made from: an error when the query picks none or
// several ("query: matched 3 faces: 4, 7, 9").
func (q Query) One() (int, error) {
	s, err := q.held()
	if err != nil {
		return 0, err
	}
	return q.OneOn(s)
}

// OneOn is One on s.
func (q Query) OneOn(s *Solid) (int, error) {
	ids, err := q.AllOn(s)
	if err != nil {
		return 0, err
	}
	switch len(ids) {
	case 1:
		return ids[0], nil
	case 0:
		return 0, &BuildError{Message: "query: matched no " + q.entity.Word()}
	}
	list := make([]string, len(ids))
	for i, id := range ids {
		list[i] = strconv.Itoa(id)
	}
	return 0, &BuildError{Message: fmt.Sprintf("query: matched %d %s: %s", len(ids), q.entity.Word(), strings.Join(list, ", "))}
}

// First is the lowest id, on the solid it was made from: an error when the query picks none.
func (q Query) First() (int, error) {
	s, err := q.held()
	if err != nil {
		return 0, err
	}
	return q.FirstOn(s)
}

// FirstOn is First on s.
func (q Query) FirstOn(s *Solid) (int, error) {
	ids, err := q.AllOn(s)
	if err != nil {
		return 0, err
	}
	if len(ids) == 0 {
		return 0, &BuildError{Message: "query: matched no " + q.entity.Word()}
	}
	return ids[0], nil
}

// IDs is what a verb's Q twin takes where a verb takes both faces and edges: a Query, or an
// IDList of plain ids.
type IDs interface {
	// idsOn is the ids, resolved on s; what names the verb for a wrong-entity refusal.
	idsOn(s *Solid, want QueryEntity, what string) ([]int, error)
}

// IDList is plain ids, as an IDs.
type IDList []int

func (l IDList) idsOn(*Solid, QueryEntity, string) ([]int, error) { return l, nil }

func (q Query) idsOn(s *Solid, want QueryEntity, what string) ([]int, error) {
	if q.entity != want {
		return nil, &BuildError{Message: what + ": needs a query of " + want.Word() + ", not " + q.entity.Word()}
	}
	return q.AllOn(s)
}

func (q Query) oneOn(s *Solid, want QueryEntity, what string) (int, error) {
	if q.entity != want {
		return 0, &BuildError{Message: what + ": needs a query of " + want.Word() + ", not " + q.entity.Word()}
	}
	return q.OneOn(s)
}

// ---- writing the canonical JSON ----

// queryNum is a number as the canonical JSON writes it: a whole value without a fraction (and -0
// as 0), any other the shortest text that reads back to the same double, in the form serde_json
// writes (1e-6, 0.00001, 0.5, 1e+16, 9500000000000000.0). Neither strconv's 'g' nor a Printf
// verb is that form.
func queryNum(x float64) string {
	if x == math.Floor(x) && math.Abs(x) < 9e15 {
		return strconv.FormatInt(int64(x), 10)
	}
	a := math.Abs(x)
	// The shortest digit count that reads back, taking the correctly rounded digits, or on a tie
	// that does not read back (2^-24) the digit above or below.
	var digits string
	var power int
	for n := 1; n <= 17; n++ {
		near := strconv.FormatFloat(a, 'e', n-1, 64) // d.ddde+XX, correctly rounded
		mant, exp, _ := strings.Cut(near, "e")
		d, _ := new(big.Int).SetString(strings.Replace(mant, ".", "", 1), 10)
		e, _ := strconv.Atoi(exp)
		found := false
		for _, delta := range []int64{0, 1, -1} {
			cand := new(big.Int).Add(d, big.NewInt(delta))
			if cand.Sign() <= 0 {
				continue
			}
			back, err := strconv.ParseFloat(cand.String()+"e"+strconv.Itoa(e-(n-1)), 64)
			if err == nil && back == a {
				digits = cand.String()
				power = e + len(digits) - n
				found = true
				break
			}
		}
		if found {
			break
		}
	}
	digits = strings.TrimRight(digits, "0")
	if digits == "" {
		digits = "0"
	}
	sign := ""
	if x < 0 {
		sign = "-"
	}
	if a < 1e-5 || a >= 1e16 {
		mant := digits[:1]
		if len(digits) > 1 {
			mant += "." + digits[1:]
		}
		plus := ""
		if power > 0 {
			plus = "+"
		}
		return sign + mant + "e" + plus + strconv.Itoa(power)
	}
	if power >= 0 {
		whole := digits[:min(len(digits), power+1)]
		whole += strings.Repeat("0", power+1-len(whole))
		frac := "0"
		if len(digits) > power+1 {
			frac = digits[power+1:]
		}
		return sign + whole + "." + frac
	}
	return sign + "0." + strings.Repeat("0", -power-1) + digits
}

func writeVec(sb *strings.Builder, v ...float64) {
	sb.WriteByte('[')
	for i, x := range v {
		if i > 0 {
			sb.WriteByte(',')
		}
		sb.WriteString(queryNum(x))
	}
	sb.WriteByte(']')
}

func writeStr(sb *strings.Builder, s string) {
	sb.WriteByte('"')
	for _, c := range s {
		switch {
		case c == '"':
			sb.WriteString(`\"`)
		case c == '\\':
			sb.WriteString(`\\`)
		case c == '\n':
			sb.WriteString(`\n`)
		case c == '\r':
			sb.WriteString(`\r`)
		case c == '\t':
			sb.WriteString(`\t`)
		case c < 0x20:
			fmt.Fprintf(sb, `\u%04x`, c)
		default:
			sb.WriteRune(c)
		}
	}
	sb.WriteByte('"')
}

func writeOpt(sb *strings.Builder, key string, x *float64) {
	if x != nil {
		sb.WriteString(`,"` + key + `":` + queryNum(*x))
	}
}

func writeCmp(sb *strings.Builder, c Cmp) {
	sb.WriteByte('{')
	if c.eq != nil {
		sb.WriteString(`"eq":` + queryNum(*c.eq))
		writeOpt(sb, "tol", c.tol)
	} else {
		if c.lo != nil {
			sb.WriteString(`"lo":` + queryNum(*c.lo))
		}
		if c.hi != nil {
			if c.lo != nil {
				sb.WriteByte(',')
			}
			sb.WriteString(`"hi":` + queryNum(*c.hi))
		}
	}
	sb.WriteByte('}')
}

func writeAim(sb *strings.Builder, name, key, optKey string, s qStep) {
	sb.WriteString(`{"` + name + `":{"` + key + `":`)
	writeVec(sb, s.vec[:]...)
	writeOpt(sb, optKey, s.opt)
	sb.WriteString("}}")
}

// lineWords is a line or plane step's name and its direction's key.
func lineWords(kind qKind) (string, string) {
	switch kind {
	case qkIntersectsLine:
		return "intersects_line", "dir"
	case qkOnAxis:
		return "on_axis", "dir"
	case qkIntersectsPlane:
		return "intersects_plane", "normal"
	case qkOnPlane:
		return "on_plane", "normal"
	}
	return "in_front_of", "normal"
}

func writeQuery(sb *strings.Builder, q Query) {
	sb.WriteString(`{"` + q.entity.Word() + `":`)
	writeSteps(sb, q.steps, q.entity)
	sb.WriteByte('}')
}

func writeSteps(sb *strings.Builder, steps []qStep, entity QueryEntity) {
	sb.WriteByte('[')
	for i, s := range steps {
		if i > 0 {
			sb.WriteByte(',')
		}
		switch s.kind {
		case qkKind:
			sb.WriteString(`{"kind":`)
			if len(s.words) == 1 {
				writeStr(sb, s.words[0])
			} else {
				sb.WriteByte('[')
				for w, word := range s.words {
					if w > 0 {
						sb.WriteByte(',')
					}
					writeStr(sb, word)
				}
				sb.WriteByte(']')
			}
			sb.WriteByte('}')
		case qkRadius, qkArea, qkLength:
			name := map[qKind]string{qkRadius: "radius", qkArea: "area", qkLength: "length"}[s.kind]
			sb.WriteString(`{"` + name + `":`)
			writeCmp(sb, s.cmp)
			sb.WriteByte('}')
		case qkFacing:
			writeAim(sb, "facing", "dir", "angle", s)
		case qkParallel:
			writeAim(sb, "parallel", "dir", "angle", s)
		case qkPerpendicular:
			writeAim(sb, "perpendicular", "dir", "angle", s)
		case qkMax:
			writeAim(sb, "max", "dir", "tol", s)
		case qkMin:
			writeAim(sb, "min", "dir", "tol", s)
		case qkNearest:
			writeAim(sb, "nearest", "to", "tol", s)
		case qkLargest, qkSmallest:
			name := "largest"
			if s.kind == qkSmallest {
				name = "smallest"
			}
			sb.WriteString(`{"` + name + `":{`)
			if s.opt != nil {
				sb.WriteString(`"tol":` + queryNum(*s.opt))
			}
			sb.WriteString("}}")
		case qkConvexity:
			sb.WriteString(`{"convexity":"` + s.word + `"`)
			writeOpt(sb, "angle", s.opt)
			sb.WriteByte('}')
		case qkOf, qkAdjacent:
			if s.kind == qkOf {
				sb.WriteString(`{"of":`)
			} else {
				sb.WriteString(`{"adjacent":`)
			}
			writeQuery(sb, s.subs[0])
			sb.WriteByte('}')
		case qkShell:
			sb.WriteString(`{"shell":`)
			if s.opt != nil {
				sb.WriteString(queryNum(*s.opt))
			} else {
				writeStr(sb, s.word)
			}
			sb.WriteByte('}')
		case qkOuterLoop, qkInnerLoops:
			if s.kind == qkOuterLoop {
				sb.WriteString(`{"outer_loop":`)
			} else {
				sb.WriteString(`{"inner_loops":`)
			}
			writeQuery(sb, s.subs[0])
			sb.WriteByte('}')
		case qkCap:
			sb.WriteString(`{"cap":`)
			writeStr(sb, s.word)
			sb.WriteByte('}')
		case qkBetween:
			sb.WriteString(`{"between":[`)
			writeQuery(sb, s.subs[0])
			sb.WriteByte(',')
			writeQuery(sb, s.subs[1])
			sb.WriteString("]}")
		case qkRef:
			r := s.ref
			sb.WriteString(`{"ref":{`)
			switch entity {
			case QueryFaces:
				sb.WriteString(`"surface":` + queryNum(r[0]) + `,"at":`)
				writeVec(sb, r[1], r[2], r[3])
				sb.WriteString(`,"normal":`)
				writeVec(sb, r[4], r[5], r[6])
				sb.WriteString(`,"extent":` + queryNum(r[7]))
			case QueryEdges:
				sb.WriteString(`"curve":` + queryNum(r[0]) + `,"mid":`)
				writeVec(sb, r[1], r[2], r[3])
				sb.WriteString(`,"tangent":`)
				writeVec(sb, r[4], r[5], r[6])
				sb.WriteString(`,"length":` + queryNum(r[7]) + `,"faces":[`)
				writeVec(sb, r[8], r[9], r[10])
				sb.WriteByte(',')
				writeVec(sb, r[11], r[12], r[13])
				sb.WriteString(`],"span":` + queryNum(r[14]))
			default:
				sb.WriteString(`"at":`)
				writeVec(sb, r[0], r[1], r[2])
			}
			sb.WriteString("}}")
		case qkWithin:
			writeAim(sb, "within", "to", "radius", s)
		case qkIntersectsLine, qkOnAxis, qkIntersectsPlane, qkOnPlane, qkInFrontOf:
			name, key := lineWords(s.kind)
			sb.WriteString(`{"` + name + `":{"origin":`)
			writeVec(sb, s.vec[:]...)
			sb.WriteString(`,"` + key + `":`)
			writeVec(sb, s.vec2[:]...)
			writeOpt(sb, "tol", s.opt)
			sb.WriteString("}}")
		case qkMatching:
			sb.WriteString(`{"matching":`)
			writeQuery(sb, s.subs[0])
			sb.WriteByte('}')
		case qkHasAttribute:
			sb.WriteString(`{"has_attribute":{"key":`)
			writeStr(sb, s.key)
			if s.pattern != nil {
				sb.WriteString(`,"pattern":`)
				writeStr(sb, *s.pattern)
			} else if s.attr != nil {
				sb.WriteString(`,"value":`)
				switch s.attr.Kind {
				case AttributeNumber:
					sb.WriteString(queryNum(s.attr.Number))
				case AttributePoint, AttributeVector:
					writeVec(sb, s.attr.Numbers[:]...)
				default:
					writeStr(sb, s.attr.Text)
				}
			}
			sb.WriteString("}}")
		case qkNot:
			sb.WriteString(`{"not":`)
			writeSteps(sb, s.branches[0], entity)
			sb.WriteByte('}')
		case qkAnd, qkOr:
			if s.kind == qkAnd {
				sb.WriteString(`{"and":[`)
			} else {
				sb.WriteString(`{"or":[`)
			}
			for b, branch := range s.branches {
				if b > 0 {
					sb.WriteByte(',')
				}
				writeSteps(sb, branch, entity)
			}
			sb.WriteString("]}")
		}
	}
	sb.WriteByte(']')
}

// JSON is the canonical JSON the library reads: the steps in order, the keys in the spec's order,
// whole numbers without a fraction. An error for a number that is not finite, a reference of the
// wrong length for the root, or an operator given two entities.
func (q Query) JSON() (string, error) {
	if bad := checkQuery(q); bad != "" {
		return "", &BuildError{Message: bad}
	}
	var sb strings.Builder
	writeQuery(&sb, q)
	return sb.String(), nil
}

// ---- checking a built query ----

func finiteText(x float64, what string) string {
	if math.IsNaN(x) || math.IsInf(x, 0) {
		return "query: " + what + " must be a finite number"
	}
	return ""
}

func finiteAll(v []float64, what string) string {
	for _, x := range v {
		if e := finiteText(x, what); e != "" {
			return e
		}
	}
	return ""
}

func checkCmp(c Cmp, name string) string {
	for i, v := range []*float64{c.eq, c.tol, c.lo, c.hi} {
		if v != nil {
			if e := finiteText(*v, name+" "+[]string{"eq", "tol", "lo", "hi"}[i]); e != "" {
				return e
			}
		}
	}
	if c.eq == nil && c.tol != nil {
		return "query: " + name + ": tol goes with eq"
	}
	if c.eq == nil && c.lo == nil && c.hi == nil {
		return "query: " + name + ": needs eq, or lo and/or hi"
	}
	return ""
}

func checkSteps(steps []qStep, entity QueryEntity) string {
	for _, s := range steps {
		e := ""
		switch s.kind {
		case qkKind:
			if len(s.words) == 0 {
				e = "query: kind: needs at least one kind"
			}
		case qkRadius:
			e = checkCmp(s.cmp, "radius")
		case qkArea:
			e = checkCmp(s.cmp, "area")
		case qkLength:
			e = checkCmp(s.cmp, "length")
		case qkFacing, qkParallel, qkPerpendicular, qkMax, qkMin, qkNearest:
			name := map[qKind]string{qkFacing: "facing", qkParallel: "parallel", qkPerpendicular: "perpendicular", qkMax: "max", qkMin: "min", qkNearest: "nearest"}[s.kind]
			key, optName := "dir", "tol"
			if s.kind == qkNearest {
				key = "point"
			}
			if s.kind == qkFacing || s.kind == qkParallel || s.kind == qkPerpendicular {
				optName = "angle"
			}
			e = finiteAll(s.vec[:], name+" "+key)
			if e == "" && s.opt != nil {
				e = finiteText(*s.opt, name+" "+optName)
			}
		case qkLargest, qkSmallest:
			if s.opt != nil {
				e = finiteText(*s.opt, "largest/smallest tol")
			}
		case qkConvexity:
			if s.opt != nil {
				e = finiteText(*s.opt, "convexity angle")
			}
		case qkOf, qkAdjacent, qkOuterLoop, qkInnerLoops:
			e = checkQuery(s.subs[0])
		case qkShell:
			if s.opt != nil {
				if *s.opt < 0 || *s.opt != math.Trunc(*s.opt) || math.IsInf(*s.opt, 0) {
					e = "query: shell: a shell number must be a whole number, not negative"
				}
			} else if !slices.Contains([]string{"outer", "void", "open"}, s.word) {
				e = fmt.Sprintf("query: shell: `%s` is not a shell kind (outer, void, open)", s.word)
			}
		case qkCap:
			if !slices.Contains([]string{"start", "end", "any"}, s.word) {
				e = fmt.Sprintf("query: cap: `%s` is not a cap (start, end, any)", s.word)
			}
		case qkBetween:
			e = checkQuery(s.subs[0])
			if e == "" {
				e = checkQuery(s.subs[1])
			}
		case qkRef:
			want, what := 3, "vertex"
			switch entity {
			case QueryFaces:
				want, what = 8, "face"
			case QueryEdges:
				want, what = 15, "edge"
			}
			if len(s.ref) != want {
				e = fmt.Sprintf("query: ref: a reference for a %s query is %d numbers (what the solid's %sRef gives), not %d", what, want, what, len(s.ref))
			} else {
				e = finiteAll(s.ref, "ref")
			}
		case qkWithin:
			e = finiteAll(s.vec[:], "within to")
			if e == "" {
				e = finiteText(*s.opt, "within radius")
			}
			if e == "" && *s.opt < 0 {
				e = `query: within: "radius" must not be negative`
			}
		case qkIntersectsLine, qkOnAxis, qkIntersectsPlane, qkOnPlane, qkInFrontOf:
			name, key := lineWords(s.kind)
			e = finiteAll(s.vec[:], name+" origin")
			if e == "" {
				e = finiteAll(s.vec2[:], name+" "+key)
			}
			if e == "" && s.vec2 == [3]float64{} {
				e = fmt.Sprintf(`query: %s: "%s" must not be zero`, name, key)
			}
			if e == "" && s.opt != nil {
				e = finiteText(*s.opt, name+" tol")
				if e == "" && *s.opt < 0 {
					e = fmt.Sprintf(`query: %s: "tol" must not be negative`, name)
				}
			}
		case qkMatching:
			e = checkQuery(s.subs[0])
			if e == "" && s.subs[0].entity != entity {
				e = fmt.Sprintf("query: matching: needs a query of %s, not %s", entity.Word(), s.subs[0].entity.Word())
			}
		case qkHasAttribute:
			if s.key == "" {
				e = `query: has_attribute: "key" must not be empty`
			} else if s.attr != nil {
				switch s.attr.Kind {
				case AttributeText:
				case AttributeNumber:
					e = finiteText(s.attr.Number, "has_attribute value")
				case AttributePoint, AttributeVector:
					e = finiteAll(s.attr.Numbers[:], "has_attribute value")
				default:
					e = `query: has_attribute: "value" must be text, a number or 3 numbers`
				}
			}
		case qkNot, qkAnd, qkOr:
			for _, branch := range s.branches {
				if e = checkSteps(branch, entity); e != "" {
					break
				}
			}
		}
		if e != "" {
			return e
		}
	}
	return ""
}

func checkQuery(q Query) string {
	if q.err != "" {
		return q.err
	}
	return checkSteps(q.steps, q.entity)
}

// ---- reading it back ----

type jKind int

const (
	jOther jKind = iota
	jNum
	jStr
	jArr
	jObj
)

type jValue struct {
	kind  jKind
	num   float64
	text  string
	items []jValue // an array's items, or an object's values
	keys  []string // an object's keys, beside items
}

type jReader struct {
	s string
	i int
}

type queryPanic struct{ msg string }

func (r *jReader) bad(what string) {
	panic(queryPanic{fmt.Sprintf("query: not valid JSON (%s at byte %d)", what, min(r.i, len(r.s)))})
}

func (r *jReader) ws() {
	for r.i < len(r.s) && (r.s[r.i] == ' ' || r.s[r.i] == '\t' || r.s[r.i] == '\n' || r.s[r.i] == '\r') {
		r.i++
	}
}

func (r *jReader) document() jValue {
	v := r.value(0)
	r.ws()
	if r.i != len(r.s) {
		r.bad("trailing text")
	}
	return v
}

func (r *jReader) word(w string) jValue {
	if strings.HasPrefix(r.s[r.i:], w) {
		r.i += len(w)
		return jValue{}
	}
	r.bad("an unexpected character")
	return jValue{}
}

func (r *jReader) value(depth int) jValue {
	if depth > 128 {
		r.bad("nested too deep")
	}
	r.ws()
	if r.i >= len(r.s) {
		r.bad("the text ends")
	}
	switch c := r.s[r.i]; {
	case c == '{':
		r.i++
		obj := jValue{kind: jObj}
		r.ws()
		if r.i < len(r.s) && r.s[r.i] == '}' {
			r.i++
			return obj
		}
		for {
			r.ws()
			key := r.value(depth + 1)
			if key.kind != jStr {
				r.bad("an object key is a string")
			}
			r.ws()
			if r.i >= len(r.s) || r.s[r.i] != ':' {
				r.bad("expected `:`")
			}
			r.i++
			v := r.value(depth + 1)
			// a repeated key keeps its last value, as serde_json's map does
			if at := slices.Index(obj.keys, key.text); at >= 0 {
				obj.items[at] = v
			} else {
				obj.keys = append(obj.keys, key.text)
				obj.items = append(obj.items, v)
			}
			r.ws()
			if r.i < len(r.s) && r.s[r.i] == ',' {
				r.i++
			} else if r.i < len(r.s) && r.s[r.i] == '}' {
				r.i++
				return obj
			} else {
				r.bad("expected `,` or `}`")
			}
		}
	case c == '[':
		r.i++
		arr := jValue{kind: jArr}
		r.ws()
		if r.i < len(r.s) && r.s[r.i] == ']' {
			r.i++
			return arr
		}
		for {
			arr.items = append(arr.items, r.value(depth+1))
			r.ws()
			if r.i < len(r.s) && r.s[r.i] == ',' {
				r.i++
			} else if r.i < len(r.s) && r.s[r.i] == ']' {
				r.i++
				return arr
			} else {
				r.bad("expected `,` or `]`")
			}
		}
	case c == '"':
		return jValue{kind: jStr, text: r.str()}
	case c == 't':
		return r.word("true")
	case c == 'f':
		return r.word("false")
	case c == 'n':
		return r.word("null")
	case c == 'N' || c == 'I':
		panic(queryPanic{"query: NaN or Infinity is not a JSON number"})
	}
	return r.number()
}

func isDigit(c byte) bool { return c >= '0' && c <= '9' }

func (r *jReader) number() jValue {
	start := r.i
	for r.i < len(r.s) && (r.s[r.i] == '-' || r.s[r.i] == '+' || r.s[r.i] == '.' || r.s[r.i] == 'e' || r.s[r.i] == 'E' || isDigit(r.s[r.i])) {
		r.i++
	}
	text := r.s[start:r.i]
	// JSON's grammar is narrower than strconv's: no leading `+`, `.5`, `5.`, `01`
	k := 0
	if strings.HasPrefix(text, "-") {
		k = 1
	}
	grammar := k < len(text) && isDigit(text[k]) && !(text[k] == '0' && k+1 < len(text) && isDigit(text[k+1])) &&
		!strings.Contains(text, "+.") && !strings.HasSuffix(text, ".") && !strings.Contains(text, ".e") && !strings.Contains(text, ".E")
	if grammar {
		if x, err := strconv.ParseFloat(text, 64); err == nil && !math.IsInf(x, 0) && !math.IsNaN(x) {
			return jValue{kind: jNum, num: x}
		}
	}
	r.i = start
	r.bad("an unexpected character")
	return jValue{}
}

func hex4(s string, at int) int {
	if at+4 > len(s) {
		return -1
	}
	v, err := strconv.ParseUint(s[at:at+4], 16, 32)
	if err != nil || strings.ContainsAny(s[at:at+4], "+-") {
		return -1
	}
	return int(v)
}

func (r *jReader) str() string {
	r.i++
	var sb strings.Builder
	for {
		if r.i >= len(r.s) {
			r.bad("an unterminated string")
		}
		c := r.s[r.i]
		r.i++
		switch {
		case c == '"':
			return sb.String()
		case c == '\\':
			if r.i >= len(r.s) {
				r.bad("an unterminated string")
			}
			e := r.s[r.i]
			r.i++
			switch e {
			case '"', '\\', '/':
				sb.WriteByte(e)
			case 'b':
				sb.WriteByte('\b')
			case 'f':
				sb.WriteByte('\f')
			case 'n':
				sb.WriteByte('\n')
			case 'r':
				sb.WriteByte('\r')
			case 't':
				sb.WriteByte('\t')
			case 'u':
				code := hex4(r.s, r.i)
				if code < 0 {
					r.bad("a bad \\u escape")
				}
				r.i += 4
				if code >= 0xD800 && code < 0xDC00 && r.i+1 < len(r.s) && r.s[r.i] == '\\' && r.s[r.i+1] == 'u' {
					if low := hex4(r.s, r.i+2); low >= 0xDC00 && low < 0xE000 {
						sb.WriteRune(rune(0x10000 + (code-0xD800)<<10 + (low - 0xDC00)))
						r.i += 6
						continue
					}
				}
				if code >= 0xD800 && code < 0xE000 {
					sb.WriteRune(utf8.RuneError)
				} else {
					sb.WriteRune(rune(code))
				}
			default:
				r.bad("a bad escape")
			}
		case c < 0x20:
			r.bad("a control character in a string")
		default:
			sb.WriteByte(c)
		}
	}
}

func refuse(format string, args ...any) { panic(queryPanic{"query: " + fmt.Sprintf(format, args...)}) }

func joinPath(path, key string) string {
	if path == "" {
		return key
	}
	return path + "." + key
}

func member(obj jValue, key string) (jValue, bool) {
	for k, name := range obj.keys {
		if name == key {
			return obj.items[k], true
		}
	}
	return jValue{}, false
}

func parseNumber(v jValue, key, path string, nonNegative bool) float64 {
	if v.kind != jNum {
		refuse("%s: \"%s\" must be a number", path, key)
	}
	if nonNegative && v.num < 0 {
		refuse("%s: \"%s\" must not be negative", path, key)
	}
	return v.num
}

func allowOnly(v jValue, allowed []string, path string) {
	if v.kind != jObj {
		refuse("%s: must be an object", path)
	}
	for _, k := range v.keys {
		if !slices.Contains(allowed, k) {
			refuse("%s: has an unknown key `%s`", path, k)
		}
	}
}

func parseVec3(v jValue, key, path string) [3]float64 {
	if v.kind != jArr || len(v.items) != 3 {
		refuse("%s: \"%s\" must be 3 numbers", path, key)
	}
	var out [3]float64
	for i, item := range v.items {
		if item.kind != jNum {
			refuse("%s: \"%s\" must be 3 numbers", path, key)
		}
		out[i] = item.num
	}
	return out
}

func parseAim(kind qKind, v jValue, vector, opt, path string) qStep {
	allowOnly(v, []string{vector, opt}, path)
	d, ok := member(v, vector)
	if !ok {
		refuse("%s: \"%s\" is missing", path, vector)
	}
	dir := parseVec3(d, vector, path)
	if vector == "dir" && dir == [3]float64{} {
		refuse("%s: \"dir\" must not be zero", path)
	}
	s := qStep{kind: kind, vec: dir}
	if ov, ok := member(v, opt); ok {
		x := parseNumber(ov, opt, path, true)
		if opt == "angle" && x >= math.Pi/2 {
			refuse("%s: \"angle\" must be below pi/2", path)
		}
		s.opt = ptr(x)
	}
	return s
}

func parseCmp(v jValue, path string) Cmp {
	allowOnly(v, []string{"eq", "tol", "lo", "hi"}, path)
	needs := "query: " + path + ": needs \"eq\", or \"lo\" and/or \"hi\""
	num := func(key string, nonNegative bool) *float64 {
		if x, ok := member(v, key); ok {
			return ptr(parseNumber(x, key, path, nonNegative))
		}
		return nil
	}
	eq, lo, hi, tol := num("eq", false), num("lo", false), num("hi", false), num("tol", true)
	if eq != nil {
		if lo != nil || hi != nil {
			panic(queryPanic{needs})
		}
		return Cmp{eq: eq, tol: tol}
	}
	if tol != nil {
		refuse("%s: \"tol\" goes with \"eq\"", path)
	}
	if lo == nil && hi == nil {
		panic(queryPanic{needs})
	}
	if lo != nil && hi != nil && *lo > *hi {
		refuse("%s: \"lo\" must not exceed \"hi\"", path)
	}
	return Cmp{lo: lo, hi: hi}
}

func parseRef(v jValue, entity QueryEntity, path string) []float64 {
	var keys []string
	switch entity {
	case QueryFaces:
		keys = []string{"surface", "at", "normal", "extent"}
	case QueryEdges:
		keys = []string{"curve", "mid", "tangent", "length", "faces", "span"}
	default:
		keys = []string{"at"}
	}
	allowOnly(v, keys, path)
	for _, k := range keys {
		if _, ok := member(v, k); !ok {
			refuse("%s: \"%s\" is missing", path, k)
		}
	}
	get := func(k string) jValue { x, _ := member(v, k); return x }
	var out []float64
	vec := func(k string) {
		a := parseVec3(get(k), k, path)
		out = append(out, a[:]...)
	}
	switch entity {
	case QueryFaces:
		out = append(out, parseNumber(get("surface"), "surface", path, false))
		vec("at")
		vec("normal")
		out = append(out, parseNumber(get("extent"), "extent", path, false))
	case QueryEdges:
		out = append(out, parseNumber(get("curve"), "curve", path, false))
		vec("mid")
		vec("tangent")
		out = append(out, parseNumber(get("length"), "length", path, false))
		bad := "query: " + path + ": \"faces\" must be 2 vectors of 3 numbers"
		two := get("faces")
		if two.kind != jArr || len(two.items) != 2 {
			panic(queryPanic{bad})
		}
		for _, t := range two.items {
			if t.kind != jArr || len(t.items) != 3 {
				panic(queryPanic{bad})
			}
			for _, item := range t.items {
				if item.kind != jNum {
					panic(queryPanic{bad})
				}
				out = append(out, item.num)
			}
		}
		out = append(out, parseNumber(get("span"), "span", path, false))
	default:
		vec("at")
	}
	return out
}

func parseSteps(v jValue, entity QueryEntity, path string) []qStep {
	if v.kind != jArr {
		refuse("%s: steps must be a list", path)
	}
	out := make([]qStep, len(v.items))
	for i, item := range v.items {
		out[i] = parseStep(item, entity, fmt.Sprintf("%s[%d]", path, i))
	}
	return out
}

func parseStep(s jValue, entity QueryEntity, path string) qStep {
	if s.kind != jObj {
		refuse("%s: a step is an object", path)
	}
	hasConvexity := slices.Contains(s.keys, "convexity")
	var named []int
	for k, key := range s.keys {
		if key != "angle" || !hasConvexity {
			named = append(named, k)
		}
	}
	if len(named) != 1 {
		refuse("%s: a step has one key", path)
	}
	name, v := s.keys[named[0]], s.items[named[0]]
	here := path + "." + name
	switch name {
	case "kind":
		words := []jValue{v}
		if v.kind == jArr {
			words = v.items
		}
		if len(words) == 0 {
			refuse("%s: needs at least one kind", here)
		}
		list := make([]string, len(words))
		for w, word := range words {
			if word.kind != jStr {
				refuse("%s: must be a kind word or a list of them", here)
			}
			list[w] = word.text
		}
		return qStep{kind: qkKind, words: list}
	case "radius", "area", "length":
		kind := map[string]qKind{"radius": qkRadius, "area": qkArea, "length": qkLength}[name]
		return qStep{kind: kind, cmp: parseCmp(v, here)}
	case "facing":
		return parseAim(qkFacing, v, "dir", "angle", here)
	case "parallel":
		return parseAim(qkParallel, v, "dir", "angle", here)
	case "perpendicular":
		return parseAim(qkPerpendicular, v, "dir", "angle", here)
	case "max":
		return parseAim(qkMax, v, "dir", "tol", here)
	case "min":
		return parseAim(qkMin, v, "dir", "tol", here)
	case "nearest":
		return parseAim(qkNearest, v, "to", "tol", here)
	case "largest", "smallest":
		allowOnly(v, []string{"tol"}, here)
		st := qStep{kind: qkLargest}
		if name == "smallest" {
			st.kind = qkSmallest
		}
		if t, ok := member(v, "tol"); ok {
			st.opt = ptr(parseNumber(t, "tol", here, true))
		}
		return st
	case "ref":
		return qStep{kind: qkRef, ref: parseRef(v, entity, here)}
	case "convexity":
		words := []string{"convex", "concave", "smooth", "mixed", "open"}
		if v.kind != jStr {
			refuse("%s: must be a convexity word (convex, concave, smooth, mixed, open)", here)
		}
		if !slices.Contains(words, v.text) {
			refuse("%s: `%s` is not a convexity (convex, concave, smooth, mixed, open)", here, v.text)
		}
		st := qStep{kind: qkConvexity, word: v.text}
		if a, ok := member(s, "angle"); ok {
			st.opt = ptr(parseNumber(a, "angle", here, true))
			if *st.opt >= math.Pi/2 {
				refuse("%s: \"angle\" must be below pi/2", here)
			}
		}
		return st
	case "of", "adjacent":
		kind := qkOf
		if name == "adjacent" {
			kind = qkAdjacent
		}
		return qStep{kind: kind, subs: []Query{parseQuery(v, here)}}
	case "shell":
		switch {
		case v.kind == jStr && slices.Contains([]string{"outer", "void", "open"}, v.text):
			return qStep{kind: qkShell, word: v.text}
		case v.kind == jStr:
			refuse("%s: `%s` is not a shell kind (outer, void, open)", here, v.text)
		case v.kind == jNum:
			if v.num < 0 || v.num != math.Trunc(v.num) || v.num >= 9e15 {
				refuse("%s: a shell number must be a whole number, not negative", here)
			}
			return qStep{kind: qkShell, opt: ptr(v.num)}
		}
		refuse("%s: must be a shell kind (outer, void, open) or a shell number", here)
	case "outer_loop", "inner_loops":
		kind := qkOuterLoop
		if name == "inner_loops" {
			kind = qkInnerLoops
		}
		sub := parseQuery(v, here)
		if sub.entity != QueryFaces {
			refuse("%s: needs a query of faces, not %s", here, sub.entity.Word())
		}
		return qStep{kind: kind, subs: []Query{sub}}
	case "cap":
		if v.kind != jStr {
			refuse("%s: must be a cap word (start, end, any)", here)
		}
		if !slices.Contains([]string{"start", "end", "any"}, v.text) {
			refuse("%s: `%s` is not a cap (start, end, any)", here, v.text)
		}
		return qStep{kind: qkCap, word: v.text}
	case "within":
		allowOnly(v, []string{"to", "radius"}, here)
		to, ok := member(v, "to")
		if !ok {
			refuse("%s: \"to\" is missing", here)
		}
		r, ok := member(v, "radius")
		if !ok {
			refuse("%s: \"radius\" is missing", here)
		}
		return qStep{kind: qkWithin, vec: parseVec3(to, "to", here), opt: ptr(parseNumber(r, "radius", here, true))}
	case "intersects_line", "on_axis", "intersects_plane", "on_plane", "in_front_of":
		kind := map[string]qKind{"intersects_line": qkIntersectsLine, "on_axis": qkOnAxis, "intersects_plane": qkIntersectsPlane,
			"on_plane": qkOnPlane, "in_front_of": qkInFrontOf}[name]
		_, key := lineWords(kind)
		allowOnly(v, []string{"origin", key, "tol"}, here)
		o, ok := member(v, "origin")
		if !ok {
			refuse("%s: \"origin\" is missing", here)
		}
		origin := parseVec3(o, "origin", here)
		d, ok := member(v, key)
		if !ok {
			refuse("%s: \"%s\" is missing", here, key)
		}
		dir := parseVec3(d, key, here)
		if dir == [3]float64{} {
			refuse("%s: \"%s\" must not be zero", here, key)
		}
		st := qStep{kind: kind, vec: origin, vec2: dir}
		if t, ok := member(v, "tol"); ok {
			st.opt = ptr(parseNumber(t, "tol", here, true))
		}
		return st
	case "matching":
		sub := parseQuery(v, here)
		if sub.entity != entity {
			refuse("%s: needs a query of %s, not %s", here, entity.Word(), sub.entity.Word())
		}
		return qStep{kind: qkMatching, subs: []Query{sub}}
	case "has_attribute":
		allowOnly(v, []string{"key", "value", "pattern"}, here)
		k, ok := member(v, "key")
		switch {
		case !ok:
			refuse("%s: \"key\" is missing", here)
		case k.kind != jStr:
			refuse("%s: \"key\" must be text", here)
		case k.text == "":
			refuse("%s: \"key\" must not be empty", here)
		}
		st := qStep{kind: qkHasAttribute, key: k.text}
		value, hasValue := member(v, "value")
		pattern, hasPattern := member(v, "pattern")
		switch {
		case hasValue && hasPattern:
			refuse("%s: takes \"value\" or \"pattern\", not both", here)
		case hasPattern:
			if pattern.kind != jStr {
				refuse("%s: \"pattern\" must be text", here)
			}
			p := pattern.text
			st.pattern = &p
		case hasValue:
			var a AttributeValue
			switch value.kind {
			case jStr:
				a = TextValue(value.text)
			case jNum:
				a = NumberValue(value.num)
			case jArr:
				if len(value.items) != 3 || value.items[0].kind != jNum || value.items[1].kind != jNum || value.items[2].kind != jNum {
					refuse("%s: \"value\" must be text, a number or 3 numbers", here)
				}
				a = PointValue([3]float64{value.items[0].num, value.items[1].num, value.items[2].num})
			default:
				refuse("%s: \"value\" must be text, a number or 3 numbers", here)
			}
			st.attr = &a
		}
		return st
	case "between":
		if v.kind != jArr || len(v.items) != 2 {
			refuse("%s: needs 2 queries", here)
		}
		return qStep{kind: qkBetween, subs: []Query{parseQuery(v.items[0], here+"[0]"), parseQuery(v.items[1], here+"[1]")}}
	case "not":
		return qStep{kind: qkNot, branches: [][]qStep{parseSteps(v, entity, here)}}
	case "and", "or":
		if v.kind != jArr {
			refuse("%s: must be a list of step lists", here)
		}
		if len(v.items) == 0 {
			refuse("%s: needs at least one branch", here)
		}
		st := qStep{kind: qkAnd}
		if name == "or" {
			st.kind = qkOr
		}
		for b, item := range v.items {
			st.branches = append(st.branches, parseSteps(item, entity, fmt.Sprintf("%s[%d]", here, b)))
		}
		return st
	}
	refuse("%s: unknown step `%s`", path, name)
	return qStep{}
}

func parseQuery(v jValue, path string) Query {
	where := path
	if where == "" {
		where = "the query"
	}
	if v.kind != jObj || len(v.keys) != 1 {
		refuse("%s is an object with one key: faces, edges or vertices", where)
	}
	root := v.keys[0]
	var entity QueryEntity
	switch root {
	case "faces":
		entity = QueryFaces
	case "edges":
		entity = QueryEdges
	case "vertices":
		entity = QueryVertices
	default:
		refuse("%s: the root is faces, edges or vertices, not `%s`", where, root)
	}
	return Query{entity: entity, steps: parseSteps(v.items[0], entity, joinPath(path, root))}
}

// FromJSON is a query from its JSON text, unbound. An error for text that is not JSON or a shape
// that is not a query (the message names the step's path); the library checks the rest when the
// query runs. Numbers must be numbers: a unit literal or expression, which a Document field
// takes, is not read here.
func FromJSON(text string) (q Query, err error) {
	defer func() {
		if r := recover(); r != nil {
			p, ok := r.(queryPanic)
			if !ok {
				panic(r)
			}
			q, err = Query{}, &BuildError{Message: p.msg}
		}
	}()
	r := &jReader{s: text}
	return parseQuery(r.document(), ""), nil
}
