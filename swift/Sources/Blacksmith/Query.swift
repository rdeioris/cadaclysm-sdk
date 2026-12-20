// Queries: which faces, edges or vertices of a solid, as a rule and not a set of ids.
//
//     let top = try part.faces().planar().facing(.z).max(.z).one()
//     let rim = try part.edges().of(part.faces().planar().facing(.z)).convex().all()
//
// A `Query` is a value: every method returns the next one. It carries its root (`Query.faces()`,
// `.edges()`, `.vertices()`) and its steps, writes the canonical JSON the library reads
// (`toJSON`) and reads it back (`Query.fromJSON`). `solid.faces()`, `solid.edges()` and
// `solid.vertices()` give a query that already holds its solid, so its terminals take no
// argument; it still runs on the solid you hand `all(on:)`, `one(on:)` or `first(on:)`. The
// terminals are `all` (every id, ascending, maybe none), `one` (exactly one) and `first` (the
// lowest, at least one).
//
// Verbs that take face or edge ids take a query wherever they take a face or an edge, or an array
// of them: the query is resolved on the verb's own solid. `|` and `&` join two queries of one
// entity; of different entities they give a query that throws `BuildError` when it is written or
// run, never at construction.
import CCadaclysmBlacksmith
import Foundation

/// What a `Query` picks.
public enum QueryEntity: String {
    case faces, edges, vertices

    /// The root key: "faces", "edges" or "vertices".
    public var word: String { rawValue }
}

extension SIMD3 where Scalar == Double {
    /// The world's X direction.
    public static var x: SIMD3<Double> { SIMD3(1, 0, 0) }
    /// The world's Y direction.
    public static var y: SIMD3<Double> { SIMD3(0, 1, 0) }
    /// The world's Z direction; `-.z` is straight down.
    public static var z: SIMD3<Double> { SIMD3(0, 0, 1) }
}

/// A comparison of a measurement: equal to a value within a tolerance, or between bounds. A plain
/// number is `.eq(x)` (the default tolerance): `radius(3)` is `radius(.eq(3))`.
public struct Cmp {
    let equal: Double?
    let tol: Double?
    let lo: Double?
    let hi: Double?

    /// Within `tol` of `x` (the default tolerance when `tol` is nil).
    public static func eq(_ x: Double, tol: Double? = nil) -> Cmp { Cmp(equal: x, tol: tol, lo: nil, hi: nil) }

    /// From `lo` to `hi`, inclusive.
    public static func between(_ lo: Double, _ hi: Double) -> Cmp { Cmp(equal: nil, tol: nil, lo: lo, hi: hi) }

    /// `lo` or more.
    public static func atLeast(_ lo: Double) -> Cmp { Cmp(equal: nil, tol: nil, lo: lo, hi: nil) }

    /// `hi` or less.
    public static func atMost(_ hi: Double) -> Cmp { Cmp(equal: nil, tol: nil, lo: nil, hi: hi) }
}

/// One step of a query. The cases are the spec's steps; a caller builds them through the methods
/// of `Query` and `Filter`.
public indirect enum QueryStep {
    case kind([String])
    case radius(Cmp)
    case area(Cmp)
    case length(Cmp)
    case facing(SIMD3<Double>, Double?)
    case parallel(SIMD3<Double>, Double?)
    case perpendicular(SIMD3<Double>, Double?)
    case convexity(String, Double?)
    case of(Query)
    case adjacent(Query)
    case between(Query, Query)
    case ref([Double])
    case not([QueryStep])
    case and([[QueryStep]])
    case or([[QueryStep]])
    case max(SIMD3<Double>, Double?)
    case min(SIMD3<Double>, Double?)
    case largest(Double?)
    case smallest(Double?)
    case nearest(SIMD3<Double>, Double?)
    case shell(String)
    case shellIndex(Int)
    case outerLoop(Query)
    case innerLoops(Query)
    case cap(String)
    case within(SIMD3<Double>, Double)
    case intersectsLine(SIMD3<Double>, SIMD3<Double>, Double?)
    case onAxis(SIMD3<Double>, SIMD3<Double>, Double?)
    case intersectsPlane(SIMD3<Double>, SIMD3<Double>, Double?)
    case onPlane(SIMD3<Double>, SIMD3<Double>, Double?)
    case inFrontOf(SIMD3<Double>, SIMD3<Double>, Double?)
    case matching(Query)
    /// A key, then the value it must equal or the glob its text form must match (or neither).
    case hasAttribute(String, AttributeValue?, String?)
}

/// The step methods `Query` and `Filter` share; each returns its own type, a new value.
public protocol QuerySteps {
    func appending(_ step: QueryStep) -> Self
}

extension QuerySteps {
    /// Keep the faces whose surface kind, or the edges whose curve kind, is one of `words`
    /// ("plane", "cylinder", "cone", "sphere", "torus", "line", "circle", ...).
    public func kind(_ words: String...) -> Self { appending(.kind(words)) }
    public func planar() -> Self { appending(.kind(["plane"])) }
    public func cylindrical() -> Self { appending(.kind(["cylinder"])) }
    public func conical() -> Self { appending(.kind(["cone"])) }
    public func spherical() -> Self { appending(.kind(["sphere"])) }
    public func toroidal() -> Self { appending(.kind(["torus"])) }
    public func linear() -> Self { appending(.kind(["line"])) }
    public func circular() -> Self { appending(.kind(["circle"])) }

    /// Keep what has radius `x` (the default tolerance).
    public func radius(_ x: Double) -> Self { appending(.radius(.eq(x))) }
    public func radius(_ c: Cmp) -> Self { appending(.radius(c)) }
    public func area(_ x: Double) -> Self { appending(.area(.eq(x))) }
    public func area(_ c: Cmp) -> Self { appending(.area(c)) }
    public func length(_ x: Double) -> Self { appending(.length(.eq(x))) }
    public func length(_ c: Cmp) -> Self { appending(.length(c)) }

    /// Keep the planar faces whose outward normal is within `angle` (radians) of `dir`.
    public func facing(_ dir: SIMD3<Double>, angle: Double? = nil) -> Self { appending(.facing(dir, angle)) }
    public func parallel(_ dir: SIMD3<Double>, angle: Double? = nil) -> Self { appending(.parallel(dir, angle)) }
    public func perpendicular(_ dir: SIMD3<Double>, angle: Double? = nil) -> Self { appending(.perpendicular(dir, angle)) }

    /// Keep the edges whose faces meet convex (`angle` in radians; nil is the solid's own).
    public func convex(angle: Double? = nil) -> Self { appending(.convexity("convex", angle)) }
    public func concave(angle: Double? = nil) -> Self { appending(.convexity("concave", angle)) }
    public func smooth(angle: Double? = nil) -> Self { appending(.convexity("smooth", angle)) }

    /// Keep the entities incident to any entity `q` gives (`q` is of a different entity).
    public func of(_ q: Query) -> Self { appending(.of(q)) }
    /// Keep the entities that share a boundary with `q`'s (the same entity) and are not in it.
    public func adjacent(_ q: Query) -> Self { appending(.adjacent(q)) }
    /// Keep the entities on the shells of a kind ("outer", "void" or "open").
    public func shell(_ kind: String) -> Self { appending(.shell(kind)) }
    /// Keep the entities on shell number `n` (`Solid.shells`).
    public func shell(index n: Int) -> Self { appending(.shellIndex(n)) }
    /// Keep the edges (or vertices) on the outer loops of the faces `q` gives (a query of faces).
    public func outerLoop(_ q: Query) -> Self { appending(.outerLoop(q)) }
    /// Keep the edges (or vertices) on the inner loops (holes) of the faces `q` gives.
    public func innerLoops(_ q: Query) -> Self { appending(.innerLoops(q)) }
    /// Keep the faces that are the caps ("start", "end" or "any") the building extrude or partial
    /// revolve recorded.
    public func cap(_ which: String) -> Self { appending(.cap(which)) }
    /// Keep the edges with one face in `a` and another in `b`.
    public func between(_ a: Query, _ b: Query) -> Self { appending(.between(a, b)) }
    /// Keep the one entity a recorded reference finds: the numbers `faceRef` (8), `edgeRef` (15)
    /// or `vertexRef` (3) give.
    public func ref(_ reference: [Double]) -> Self { appending(.ref(reference)) }

    /// Keep what is left when the filter `f` is taken away.
    public func not(_ f: Filter) -> Self { appending(.not(f.steps)) }
    /// Keep what every filter keeps.
    public func and(_ filters: Filter...) -> Self { appending(.and(filters.map { $0.steps })) }
    /// Keep what any filter keeps.
    public func or(_ filters: Filter...) -> Self { appending(.or(filters.map { $0.steps })) }

    /// Keep the entities whose centroid is furthest along `dir`, ties included.
    public func max(_ dir: SIMD3<Double>, tol: Double? = nil) -> Self { appending(.max(dir, tol)) }
    /// Keep the entities whose centroid is furthest against `dir`, ties included.
    public func min(_ dir: SIMD3<Double>, tol: Double? = nil) -> Self { appending(.min(dir, tol)) }
    /// Keep the largest faces or edges, ties included.
    public func largest(tol: Double? = nil) -> Self { appending(.largest(tol)) }
    public func smallest(tol: Double? = nil) -> Self { appending(.smallest(tol)) }
    /// Keep the entities nearest to `point` (exact distance, ties included).
    public func nearest(_ point: SIMD3<Double>, tol: Double? = nil) -> Self { appending(.nearest(point, tol)) }

    /// Keep the entities within `radius` of the point `to` (0: through it).
    public func within(_ to: SIMD3<Double>, radius: Double) -> Self { appending(.within(to, radius)) }
    /// Keep the entities the point `p` lies on: `within(p, radius: 0)`.
    public func containsPoint(_ p: SIMD3<Double>) -> Self { appending(.within(p, 0)) }
    /// Keep the entities the infinite line through `origin` along `dir` crosses or touches.
    public func intersectsLine(_ origin: SIMD3<Double>, _ dir: SIMD3<Double>, tol: Double? = nil) -> Self {
        appending(.intersectsLine(origin, dir, tol))
    }
    /// Keep the entities coaxial with the line through `origin` along `dir`: cylinders, cones,
    /// tori, spheres and revolutions about it, circles round it, vertices on it.
    public func onAxis(_ origin: SIMD3<Double>, _ dir: SIMD3<Double>, tol: Double? = nil) -> Self {
        appending(.onAxis(origin, dir, tol))
    }
    /// Keep the entities the plane through `origin` square to `normal` crosses or touches.
    public func intersectsPlane(_ origin: SIMD3<Double>, _ normal: SIMD3<Double>, tol: Double? = nil) -> Self {
        appending(.intersectsPlane(origin, normal, tol))
    }
    /// Keep the entities lying in the plane.
    public func onPlane(_ origin: SIMD3<Double>, _ normal: SIMD3<Double>, tol: Double? = nil) -> Self {
        appending(.onPlane(origin, normal, tol))
    }
    /// Keep the entities wholly on the side of the plane its normal points to (touching allowed).
    public func inFrontOf(_ origin: SIMD3<Double>, _ normal: SIMD3<Double>, tol: Double? = nil) -> Self {
        appending(.inFrontOf(origin, normal, tol))
    }
    /// Keep the entities on the same surface (curve, point) as an entity `q` gives (`q` is of the
    /// same entity).
    public func matching(_ q: Query) -> Self { appending(.matching(q)) }
    /// Keep the entities holding an attribute under `key`, equal to `value` where one is given.
    public func hasAttribute(_ key: String, _ value: AttributeValue? = nil) -> Self { appending(.hasAttribute(key, value, nil)) }
    /// Keep the entities whose attribute `key`'s text form matches the glob `pattern` (`*` any
    /// run, `?` any one character).
    public func hasAttribute(_ key: String, matching pattern: String) -> Self { appending(.hasAttribute(key, nil, pattern)) }
}

/// Bare steps with no root yet: what `not`, `and` and `or` take. `Filter.planar()` makes one
/// and the step methods chain on; a `Query`'s `filter` is its steps with its root dropped.
public struct Filter: QuerySteps {
    let steps: [QueryStep]

    init(_ steps: [QueryStep] = []) { self.steps = steps }

    public func appending(_ step: QueryStep) -> Filter { Filter(steps + [step]) }

    public static func kind(_ words: String...) -> Filter { Filter([.kind(words)]) }
    public static func planar() -> Filter { Filter().planar() }
    public static func cylindrical() -> Filter { Filter().cylindrical() }
    public static func conical() -> Filter { Filter().conical() }
    public static func spherical() -> Filter { Filter().spherical() }
    public static func toroidal() -> Filter { Filter().toroidal() }
    public static func linear() -> Filter { Filter().linear() }
    public static func circular() -> Filter { Filter().circular() }
    public static func radius(_ x: Double) -> Filter { Filter().radius(x) }
    public static func radius(_ c: Cmp) -> Filter { Filter().radius(c) }
    public static func area(_ x: Double) -> Filter { Filter().area(x) }
    public static func area(_ c: Cmp) -> Filter { Filter().area(c) }
    public static func length(_ x: Double) -> Filter { Filter().length(x) }
    public static func length(_ c: Cmp) -> Filter { Filter().length(c) }
    public static func facing(_ dir: SIMD3<Double>, angle: Double? = nil) -> Filter { Filter().facing(dir, angle: angle) }
    public static func parallel(_ dir: SIMD3<Double>, angle: Double? = nil) -> Filter { Filter().parallel(dir, angle: angle) }
    public static func perpendicular(_ dir: SIMD3<Double>, angle: Double? = nil) -> Filter { Filter().perpendicular(dir, angle: angle) }
    public static func convex(angle: Double? = nil) -> Filter { Filter().convex(angle: angle) }
    public static func concave(angle: Double? = nil) -> Filter { Filter().concave(angle: angle) }
    public static func smooth(angle: Double? = nil) -> Filter { Filter().smooth(angle: angle) }
    public static func largest(tol: Double? = nil) -> Filter { Filter().largest(tol: tol) }
    public static func smallest(tol: Double? = nil) -> Filter { Filter().smallest(tol: tol) }
    public static func shell(_ kind: String) -> Filter { Filter().shell(kind) }
    public static func shell(index n: Int) -> Filter { Filter().shell(index: n) }
    public static func outerLoop(_ q: Query) -> Filter { Filter().outerLoop(q) }
    public static func innerLoops(_ q: Query) -> Filter { Filter().innerLoops(q) }
    public static func cap(_ which: String) -> Filter { Filter().cap(which) }
    public static func within(_ to: SIMD3<Double>, radius: Double) -> Filter { Filter().within(to, radius: radius) }
    public static func containsPoint(_ p: SIMD3<Double>) -> Filter { Filter().containsPoint(p) }
    public static func intersectsLine(_ origin: SIMD3<Double>, _ dir: SIMD3<Double>, tol: Double? = nil) -> Filter {
        Filter().intersectsLine(origin, dir, tol: tol)
    }
    public static func onAxis(_ origin: SIMD3<Double>, _ dir: SIMD3<Double>, tol: Double? = nil) -> Filter {
        Filter().onAxis(origin, dir, tol: tol)
    }
    public static func intersectsPlane(_ origin: SIMD3<Double>, _ normal: SIMD3<Double>, tol: Double? = nil) -> Filter {
        Filter().intersectsPlane(origin, normal, tol: tol)
    }
    public static func onPlane(_ origin: SIMD3<Double>, _ normal: SIMD3<Double>, tol: Double? = nil) -> Filter {
        Filter().onPlane(origin, normal, tol: tol)
    }
    public static func inFrontOf(_ origin: SIMD3<Double>, _ normal: SIMD3<Double>, tol: Double? = nil) -> Filter {
        Filter().inFrontOf(origin, normal, tol: tol)
    }
    public static func matching(_ q: Query) -> Filter { Filter().matching(q) }
    public static func hasAttribute(_ key: String, _ value: AttributeValue? = nil) -> Filter { Filter().hasAttribute(key, value) }
    public static func hasAttribute(_ key: String, matching pattern: String) -> Filter { Filter().hasAttribute(key, matching: pattern) }
}

/// What a verb takes where it takes a list of faces or edges, and may also take either a query or
/// plain ids: an array of ids (`[Int]`) or a `Query`.
public protocol QueryIds {
    /// The ids, resolved on `solid`; `what` names the verb for a wrong-entity refusal.
    func ids(on solid: Solid, _ want: QueryEntity, _ what: String) throws -> [Int]
}

extension Array: QueryIds where Element == Int {
    public func ids(on solid: Solid, _ want: QueryEntity, _ what: String) throws -> [Int] { self }
}

/// Which faces, edges or vertices of a solid: see this file's header.
public struct Query: QuerySteps, QueryIds {
    /// What this query picks.
    public let entity: QueryEntity
    let steps: [QueryStep]
    /// A refusal recorded when the query was built (`|` or `&` of two entities), given back by
    /// every terminal and by `toJSON`.
    let error: String?
    let bound: Solid?

    init(_ entity: QueryEntity, _ steps: [QueryStep] = [], error: String? = nil, bound: Solid? = nil) {
        self.entity = entity
        self.steps = steps
        self.error = error
        self.bound = bound
    }

    /// Every face of whatever solid it is run on, before any step.
    public static func faces() -> Query { Query(.faces) }
    public static func edges() -> Query { Query(.edges) }
    public static func vertices() -> Query { Query(.vertices) }

    public func appending(_ step: QueryStep) -> Query { Query(entity, steps + [step], error: error, bound: bound) }

    /// This query's steps with its root dropped, for `not`, `and` and `or`.
    public var filter: Filter { Filter(steps) }

    private static func combine(_ a: Query, _ b: Query, _ op: String, _ make: ([[QueryStep]]) -> QueryStep) -> Query {
        let held = a.bound ?? b.bound
        if a.entity != b.entity {
            return Query(a.entity, error: "query: `\(op)` needs two queries of the same entity, not \(a.entity.word) and \(b.entity.word)",
                         bound: held)
        }
        return Query(a.entity, [make([a.steps, b.steps])], error: a.error ?? b.error, bound: held)
    }

    /// What either keeps. Two queries of different entities give a query that throws when it is
    /// written or run ("query: `|` needs two queries of the same entity, not faces and edges").
    public static func | (a: Query, b: Query) -> Query { combine(a, b, "|") { .or($0) } }

    /// What both keep; refused as `|` is for two entities.
    public static func & (a: Query, b: Query) -> Query { combine(a, b, "&") { .and($0) } }

    /// The canonical JSON the library reads: the steps in order, the keys in the spec's order,
    /// whole numbers without a fraction. Throws `BuildError` for a number that is not finite, a
    /// reference of the wrong length for the root, or an operator given two entities.
    public func toJSON() throws -> String {
        let bad = QueryJson.check(self)
        if !bad.isEmpty { throw BuildError(bad) }
        var out = ""
        QueryJson.write(&out, self)
        return out
    }

    /// A query from its JSON text, unbound. Throws `BuildError` for text that is not JSON or a
    /// shape that is not a query (the message names the step's path); the library checks the rest
    /// when the query runs. Numbers must be numbers: a unit literal or expression, which a
    /// Document field takes, is not read here.
    public static func fromJSON(_ text: String) throws -> Query { try QueryJson.parse(text) }

    private func held() throws -> Solid {
        if let error { throw BuildError(error) }
        guard let bound else {
            throw BuildError("query: this \(entity.word) query holds no solid: give the terminal one, all(on: solid)")
        }
        return bound
    }

    /// Every id the query picks, ascending (maybe none), on the solid it was made from.
    public func all() throws -> [Int] { try all(on: try held()) }

    /// Every id the query picks on `solid`, ascending (maybe none).
    public func all(on solid: Solid) throws -> [Int] {
        let json = try toJSON()
        let h = try solid.h()
        return try withExtendedLifetime(solid) {
            let count: Int
            switch entity {
            case .faces: count = Int(cadaclysm_blacksmith_face_count(h))
            case .edges: count = Int(cadaclysm_blacksmith_edge_count(h))
            case .vertices: count = Int(cadaclysm_blacksmith_vertex_count(h))
            }
            var out = [UInt32](repeating: 0, count: Swift.max(count, 1))
            let got: Int32 = json.withCString { text in runQuery(entity, h, text, &out) }
            if got < 0 { throw failure("query_\(entity.word)") }
            return out.prefix(Int(got)).map { Int($0) }
        }
    }

    /// The single id, on the solid it was made from: throws when the query picks none or several
    /// ("query: matched 3 faces: 4, 7, 9").
    public func one() throws -> Int { try one(on: try held()) }

    public func one(on solid: Solid) throws -> Int {
        let ids = try all(on: solid)
        if ids.count == 1 { return ids[0] }
        if ids.isEmpty { throw BuildError("query: matched no \(entity.word)") }
        throw BuildError("query: matched \(ids.count) \(entity.word): \(ids.map(String.init).joined(separator: ", "))")
    }

    /// The lowest id, on the solid it was made from: throws when the query picks none.
    public func first() throws -> Int { try first(on: try held()) }

    public func first(on solid: Solid) throws -> Int {
        let ids = try all(on: solid)
        guard let lowest = ids.first else { throw BuildError("query: matched no \(entity.word)") }
        return lowest
    }

    public func ids(on solid: Solid, _ want: QueryEntity, _ what: String) throws -> [Int] {
        if entity != want { throw BuildError("\(what): needs a query of \(want.word), not \(entity.word)") }
        return try all(on: solid)
    }

    func one(on solid: Solid, _ want: QueryEntity, _ what: String) throws -> Int {
        if entity != want { throw BuildError("\(what): needs a query of \(want.word), not \(entity.word)") }
        return try one(on: solid)
    }
}

// MARK: - Roots on a solid

extension Solid {
    /// A query for this solid's faces, already holding the solid: its terminals take no argument.
    /// (The face count is `faceCount`.)
    public func faces() -> Query { Query(.faces, bound: self) }

    /// A query for this solid's edges. (The edge records are `edgeRows`.)
    public func edges() -> Query { Query(.edges, bound: self) }

    /// A query for this solid's vertices. (The count is `vertexCount`.)
    public func vertices() -> Query { Query(.vertices, bound: self) }
}

// MARK: - The canonical JSON

enum QueryJson {
    // ---- writing ----

    /// A number as the canonical JSON writes it: a whole value without a fraction (and -0.0 as 0),
    /// any other the shortest text that reads back to the same double, in the form serde_json
    /// writes (1e-6, 0.00001, 0.5, 1e+16, 9500000000000000.0). Neither `description` nor a format
    /// string is that form.
    static func num(_ x: Double) -> String {
        if x == x.rounded(.towardZero) && abs(x) < 9e15 { return String(Int64(x)) }
        let a = abs(x)
        var digits = "0"
        var power = 0
        search: for n in 1...17 {
            // the correctly rounded n digits, as d.ddde+XX
            let near = String(format: "%.\(n - 1)e", a)
            let parts = near.split(separator: "e")
            guard parts.count == 2, let d = UInt64(parts[0].replacingOccurrences(of: ".", with: "")), let e = Int(parts[1]) else { continue }
            // the correctly rounded digits may sit on a tie that does not read back (2^-24), where the
            // digit above or below does: the shortest form takes whichever reads back
            for delta in [0, 1, -1] {
                let c = delta >= 0 ? d + UInt64(delta) : d &- 1
                if c == 0 || c == UInt64.max { continue }
                if Double("\(c)e\(e - (n - 1))") == a {
                    digits = String(c)
                    power = e + digits.count - n
                    break search
                }
            }
        }
        while digits.count > 1 && digits.hasSuffix("0") { digits.removeLast() }
        let sign = x < 0 ? "-" : ""
        if a < 1e-5 || a >= 1e16 {
            let mantissa = String(digits.prefix(1)) + (digits.count > 1 ? "." + digits.dropFirst() : "")
            return sign + mantissa + "e" + (power > 0 ? "+" : "") + String(power)
        }
        if power >= 0 {
            var whole = String(digits.prefix(power + 1))
            while whole.count < power + 1 { whole += "0" }
            let frac = digits.count > power + 1 ? String(digits.dropFirst(power + 1)) : "0"
            return sign + whole + "." + frac
        }
        return sign + "0." + String(repeating: "0", count: -power - 1) + digits
    }

    private static func vec(_ out: inout String, _ v: [Double]) {
        out += "[" + v.map(num).joined(separator: ",") + "]"
    }

    private static func str(_ out: inout String, _ s: String) {
        out += "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            default:
                if u.value < 0x20 { out += String(format: "\\u%04x", u.value) } else { out.unicodeScalars.append(u) }
            }
        }
        out += "\""
    }

    private static func opt(_ out: inout String, _ key: String, _ x: Double?) {
        if let x { out += ",\"\(key)\":" + num(x) }
    }

    private static func writeCmp(_ out: inout String, _ c: Cmp) {
        out += "{"
        if let eq = c.equal {
            out += "\"eq\":" + num(eq)
            opt(&out, "tol", c.tol)
        } else {
            if let lo = c.lo { out += "\"lo\":" + num(lo) }
            if let hi = c.hi { out += (c.lo == nil ? "" : ",") + "\"hi\":" + num(hi) }
        }
        out += "}"
    }

    private static func writeAim(_ out: inout String, _ name: String, _ key: String, _ optKey: String, _ v: SIMD3<Double>, _ o: Double?) {
        out += "{\"\(name)\":{\"\(key)\":"
        vec(&out, [v.x, v.y, v.z])
        opt(&out, optKey, o)
        out += "}}"
    }

    private static func writeLine(_ out: inout String, _ name: String, _ key: String, _ o: SIMD3<Double>, _ d: SIMD3<Double>, _ tol: Double?) {
        out += "{\"\(name)\":{\"origin\":"
        vec(&out, [o.x, o.y, o.z])
        out += ",\"\(key)\":"
        vec(&out, [d.x, d.y, d.z])
        opt(&out, "tol", tol)
        out += "}}"
    }

    static func write(_ out: inout String, _ q: Query) {
        out += "{\"\(q.entity.word)\":"
        writeSteps(&out, q.steps, q.entity)
        out += "}"
    }

    private static func writeSteps(_ out: inout String, _ steps: [QueryStep], _ entity: QueryEntity) {
        out += "["
        for (i, step) in steps.enumerated() {
            if i > 0 { out += "," }
            switch step {
            case .kind(let words):
                out += "{\"kind\":"
                if words.count == 1 {
                    str(&out, words[0])
                } else {
                    out += "["
                    for (w, word) in words.enumerated() {
                        if w > 0 { out += "," }
                        str(&out, word)
                    }
                    out += "]"
                }
                out += "}"
            case .radius(let c): out += "{\"radius\":"; writeCmp(&out, c); out += "}"
            case .area(let c): out += "{\"area\":"; writeCmp(&out, c); out += "}"
            case .length(let c): out += "{\"length\":"; writeCmp(&out, c); out += "}"
            case .facing(let v, let a): writeAim(&out, "facing", "dir", "angle", v, a)
            case .parallel(let v, let a): writeAim(&out, "parallel", "dir", "angle", v, a)
            case .perpendicular(let v, let a): writeAim(&out, "perpendicular", "dir", "angle", v, a)
            case .max(let v, let t): writeAim(&out, "max", "dir", "tol", v, t)
            case .min(let v, let t): writeAim(&out, "min", "dir", "tol", v, t)
            case .nearest(let v, let t): writeAim(&out, "nearest", "to", "tol", v, t)
            case .largest(let t):
                out += "{\"largest\":{" + (t.map { "\"tol\":" + num($0) } ?? "") + "}}"
            case .smallest(let t):
                out += "{\"smallest\":{" + (t.map { "\"tol\":" + num($0) } ?? "") + "}}"
            case .convexity(let word, let a):
                out += "{\"convexity\":\"\(word)\""
                opt(&out, "angle", a)
                out += "}"
            case .of(let sub): out += "{\"of\":"; write(&out, sub); out += "}"
            case .adjacent(let sub): out += "{\"adjacent\":"; write(&out, sub); out += "}"
            case .shell(let kind): out += "{\"shell\":"; str(&out, kind); out += "}"
            case .shellIndex(let n): out += "{\"shell\":" + num(Double(n)) + "}"
            case .outerLoop(let sub): out += "{\"outer_loop\":"; write(&out, sub); out += "}"
            case .innerLoops(let sub): out += "{\"inner_loops\":"; write(&out, sub); out += "}"
            case .cap(let which): out += "{\"cap\":"; str(&out, which); out += "}"
            case .within(let to, let r): writeAim(&out, "within", "to", "radius", to, r)
            case .intersectsLine(let o, let d, let t): writeLine(&out, "intersects_line", "dir", o, d, t)
            case .onAxis(let o, let d, let t): writeLine(&out, "on_axis", "dir", o, d, t)
            case .intersectsPlane(let o, let n, let t): writeLine(&out, "intersects_plane", "normal", o, n, t)
            case .onPlane(let o, let n, let t): writeLine(&out, "on_plane", "normal", o, n, t)
            case .inFrontOf(let o, let n, let t): writeLine(&out, "in_front_of", "normal", o, n, t)
            case .matching(let sub): out += "{\"matching\":"; write(&out, sub); out += "}"
            case .hasAttribute(let key, let value, let pattern):
                out += "{\"has_attribute\":{\"key\":"
                str(&out, key)
                if let pattern {
                    out += ",\"pattern\":"
                    str(&out, pattern)
                } else if let value {
                    out += ",\"value\":"
                    switch value {
                    case .text(let t): str(&out, t)
                    case .number(let x): out += num(x)
                    case .point(let p), .vector(let p): vec(&out, [p.x, p.y, p.z])
                    }
                }
                out += "}}"
            case .between(let a, let b):
                out += "{\"between\":["
                write(&out, a)
                out += ","
                write(&out, b)
                out += "]}"
            case .ref(let r):
                out += "{\"ref\":{"
                switch entity {
                case .faces:
                    out += "\"surface\":" + num(r[0]) + ",\"at\":"
                    vec(&out, Array(r[1...3]))
                    out += ",\"normal\":"
                    vec(&out, Array(r[4...6]))
                    out += ",\"extent\":" + num(r[7])
                case .edges:
                    out += "\"curve\":" + num(r[0]) + ",\"mid\":"
                    vec(&out, Array(r[1...3]))
                    out += ",\"tangent\":"
                    vec(&out, Array(r[4...6]))
                    out += ",\"length\":" + num(r[7]) + ",\"faces\":["
                    vec(&out, Array(r[8...10]))
                    out += ","
                    vec(&out, Array(r[11...13]))
                    out += "],\"span\":" + num(r[14])
                case .vertices:
                    out += "\"at\":"
                    vec(&out, Array(r[0...2]))
                }
                out += "}}"
            case .not(let branch):
                out += "{\"not\":"
                writeSteps(&out, branch, entity)
                out += "}"
            case .and(let branches), .or(let branches):
                if case .and = step { out += "{\"and\":[" } else { out += "{\"or\":[" }
                for (b, branch) in branches.enumerated() {
                    if b > 0 { out += "," }
                    writeSteps(&out, branch, entity)
                }
                out += "]}"
            }
        }
        out += "]"
    }

    // ---- checking a built query ----

    private static func finite(_ x: Double, _ what: String) -> String {
        x.isFinite ? "" : "query: \(what) must be a finite number"
    }

    private static func finiteAll(_ v: [Double], _ what: String) -> String {
        for x in v {
            let e = finite(x, what)
            if !e.isEmpty { return e }
        }
        return ""
    }

    private static func checkCmp(_ c: Cmp, _ name: String) -> String {
        for (value, key) in [(c.equal, "eq"), (c.tol, "tol"), (c.lo, "lo"), (c.hi, "hi")] {
            if let value {
                let e = finite(value, "\(name) \(key)")
                if !e.isEmpty { return e }
            }
        }
        if c.equal == nil && c.tol != nil { return "query: \(name): tol goes with eq" }
        if c.equal == nil && c.lo == nil && c.hi == nil { return "query: \(name): needs eq, or lo and/or hi" }
        return ""
    }

    private static func checkAim(_ v: SIMD3<Double>, _ o: Double?, _ name: String, _ key: String, _ optName: String) -> String {
        var e = finiteAll([v.x, v.y, v.z], "\(name) \(key)")
        if e.isEmpty, let o { e = finite(o, "\(name) \(optName)") }
        return e
    }

    private static func checkLine(_ name: String, _ key: String, _ o: SIMD3<Double>, _ d: SIMD3<Double>, _ tol: Double?) -> String {
        var e = finiteAll([o.x, o.y, o.z], "\(name) origin")
        if e.isEmpty { e = finiteAll([d.x, d.y, d.z], "\(name) \(key)") }
        if e.isEmpty && d == SIMD3(0, 0, 0) { e = "query: \(name): \"\(key)\" must not be zero" }
        if e.isEmpty, let tol {
            e = finite(tol, "\(name) tol")
            if e.isEmpty && tol < 0 { e = "query: \(name): \"tol\" must not be negative" }
        }
        return e
    }

    private static func checkSteps(_ steps: [QueryStep], _ entity: QueryEntity) -> String {
        for step in steps {
            var e = ""
            switch step {
            case .kind(let words): if words.isEmpty { e = "query: kind: needs at least one kind" }
            case .radius(let c): e = checkCmp(c, "radius")
            case .area(let c): e = checkCmp(c, "area")
            case .length(let c): e = checkCmp(c, "length")
            case .facing(let v, let a): e = checkAim(v, a, "facing", "dir", "angle")
            case .parallel(let v, let a): e = checkAim(v, a, "parallel", "dir", "angle")
            case .perpendicular(let v, let a): e = checkAim(v, a, "perpendicular", "dir", "angle")
            case .max(let v, let t): e = checkAim(v, t, "max", "dir", "tol")
            case .min(let v, let t): e = checkAim(v, t, "min", "dir", "tol")
            case .nearest(let v, let t): e = checkAim(v, t, "nearest", "point", "tol")
            case .largest(let t), .smallest(let t): if let t { e = finite(t, "largest/smallest tol") }
            case .convexity(_, let a): if let a { e = finite(a, "convexity angle") }
            case .of(let q), .adjacent(let q), .outerLoop(let q), .innerLoops(let q): e = check(q)
            case .shell(let kind):
                if !["outer", "void", "open"].contains(kind) { e = "query: shell: `\(kind)` is not a shell kind (outer, void, open)" }
            case .shellIndex(let n):
                if n < 0 { e = "query: shell: a shell number must be a whole number, not negative" }
            case .cap(let which):
                if !["start", "end", "any"].contains(which) { e = "query: cap: `\(which)` is not a cap (start, end, any)" }
            case .between(let a, let b):
                e = check(a)
                if e.isEmpty { e = check(b) }
            case .ref(let r):
                let want = entity == .faces ? 8 : entity == .edges ? 15 : 3
                let what = entity == .faces ? "face" : entity == .edges ? "edge" : "vertex"
                e = r.count != want
                    ? "query: ref: a reference for a \(what) query is \(want) numbers (what the solid's \(what)Ref gives), not \(r.count)"
                    : finiteAll(r, "ref")
            case .within(let to, let r):
                e = checkAim(to, r, "within", "to", "radius")
                if e.isEmpty && r < 0 { e = "query: within: \"radius\" must not be negative" }
            case .intersectsLine(let o, let d, let t): e = checkLine("intersects_line", "dir", o, d, t)
            case .onAxis(let o, let d, let t): e = checkLine("on_axis", "dir", o, d, t)
            case .intersectsPlane(let o, let n, let t): e = checkLine("intersects_plane", "normal", o, n, t)
            case .onPlane(let o, let n, let t): e = checkLine("on_plane", "normal", o, n, t)
            case .inFrontOf(let o, let n, let t): e = checkLine("in_front_of", "normal", o, n, t)
            case .matching(let q):
                e = check(q)
                if e.isEmpty && q.entity != entity { e = "query: matching: needs a query of \(entity.word), not \(q.entity.word)" }
            case .hasAttribute(let key, let value, let pattern):
                if key.isEmpty {
                    e = "query: has_attribute: \"key\" must not be empty"
                } else if value != nil && pattern != nil {
                    e = "query: has_attribute: takes \"value\" or \"pattern\", not both"
                } else if let value {
                    switch value {
                    case .text: break
                    case .number(let x): e = finite(x, "has_attribute value")
                    case .point(let p), .vector(let p): e = finiteAll([p.x, p.y, p.z], "has_attribute value")
                    }
                }
            case .not(let branch): e = checkSteps(branch, entity)
            case .and(let branches), .or(let branches):
                for branch in branches {
                    e = checkSteps(branch, entity)
                    if !e.isEmpty { break }
                }
            }
            if !e.isEmpty { return e }
        }
        return ""
    }

    /// What is wrong with a built query, or "".
    static func check(_ q: Query) -> String {
        if let error = q.error, !error.isEmpty { return error }
        return checkSteps(q.steps, q.entity)
    }

    // ---- reading it back ----

    private final class JValue {
        enum Kind { case other, num, str, arr, obj }
        var kind = Kind.other
        var num = 0.0
        var text = ""
        var items: [JValue] = []   // an array's items, or an object's values
        var keys: [String] = []    // an object's keys, beside items
        init(_ kind: Kind = .other) { self.kind = kind }

        func member(_ key: String) -> JValue? {
            guard let k = keys.firstIndex(of: key) else { return nil }
            return items[k]
        }
    }

    private struct Refusal: Error { let message: String }

    private struct Reader {
        let s: [UInt8]
        var i = 0

        init(_ text: String) { s = Array(text.utf8) }

        func bad(_ what: String) -> Refusal { Refusal(message: "query: not valid JSON (\(what) at byte \(Swift.min(i, s.count)))") }

        mutating func ws() {
            while i < s.count && (s[i] == 0x20 || s[i] == 0x09 || s[i] == 0x0A || s[i] == 0x0D) { i += 1 }
        }

        mutating func document() throws -> JValue {
            let v = try value(0)
            ws()
            if i != s.count { throw bad("trailing text") }
            return v
        }

        mutating func word(_ w: String) throws -> JValue {
            let bytes = Array(w.utf8)
            if i + bytes.count <= s.count && Array(s[i..<i + bytes.count]) == bytes {
                i += bytes.count
                return JValue()
            }
            throw bad("an unexpected character")
        }

        mutating func value(_ depth: Int) throws -> JValue {
            if depth > 128 { throw bad("nested too deep") }
            ws()
            if i >= s.count { throw bad("the text ends") }
            let c = s[i]
            if c == UInt8(ascii: "{") {
                i += 1
                let obj = JValue(.obj)
                ws()
                if i < s.count && s[i] == UInt8(ascii: "}") {
                    i += 1
                    return obj
                }
                while true {
                    ws()
                    let key = try value(depth + 1)
                    if key.kind != .str { throw bad("an object key is a string") }
                    ws()
                    if i >= s.count || s[i] != UInt8(ascii: ":") { throw bad("expected `:`") }
                    i += 1
                    let v = try value(depth + 1)
                    // a repeated key keeps its last value, as serde_json's map does
                    if let at = obj.keys.firstIndex(of: key.text) {
                        obj.items[at] = v
                    } else {
                        obj.keys.append(key.text)
                        obj.items.append(v)
                    }
                    ws()
                    if i < s.count && s[i] == UInt8(ascii: ",") {
                        i += 1
                    } else if i < s.count && s[i] == UInt8(ascii: "}") {
                        i += 1
                        return obj
                    } else {
                        throw bad("expected `,` or `}`")
                    }
                }
            }
            if c == UInt8(ascii: "[") {
                i += 1
                let arr = JValue(.arr)
                ws()
                if i < s.count && s[i] == UInt8(ascii: "]") {
                    i += 1
                    return arr
                }
                while true {
                    arr.items.append(try value(depth + 1))
                    ws()
                    if i < s.count && s[i] == UInt8(ascii: ",") {
                        i += 1
                    } else if i < s.count && s[i] == UInt8(ascii: "]") {
                        i += 1
                        return arr
                    } else {
                        throw bad("expected `,` or `]`")
                    }
                }
            }
            if c == UInt8(ascii: "\"") {
                let v = JValue(.str)
                v.text = try string()
                return v
            }
            if c == UInt8(ascii: "t") { return try word("true") }
            if c == UInt8(ascii: "f") { return try word("false") }
            if c == UInt8(ascii: "n") { return try word("null") }
            if c == UInt8(ascii: "N") || c == UInt8(ascii: "I") { throw Refusal(message: "query: NaN or Infinity is not a JSON number") }
            return try number()
        }

        static func digit(_ c: UInt8) -> Bool { c >= 0x30 && c <= 0x39 }

        mutating func number() throws -> JValue {
            let start = i
            while i < s.count {
                let c = s[i]
                if c == UInt8(ascii: "-") || c == UInt8(ascii: "+") || c == UInt8(ascii: ".") || c == UInt8(ascii: "e") || c == UInt8(ascii: "E") || Reader.digit(c) {
                    i += 1
                } else {
                    break
                }
            }
            let text = String(decoding: s[start..<i], as: UTF8.self)
            // JSON's grammar is narrower than Double's: no leading `+`, `.5`, `5.`, `01`
            let b = Array(text.utf8)
            let k = !b.isEmpty && b[0] == UInt8(ascii: "-") ? 1 : 0
            let grammar = k < b.count && Reader.digit(b[k]) && !(b[k] == 0x30 && k + 1 < b.count && Reader.digit(b[k + 1]))
                && !text.contains("+.") && !text.hasSuffix(".") && !text.contains(".e") && !text.contains(".E")
            if grammar, let x = Double(text), x.isFinite {
                let v = JValue(.num)
                v.num = x
                return v
            }
            i = start
            throw bad("an unexpected character")
        }

        func hex4(_ at: Int) -> Int? {
            if at + 4 > s.count { return nil }
            var v = 0
            for k in at..<at + 4 {
                guard let d = Character(UnicodeScalar(s[k])).hexDigitValue else { return nil }
                v = (v << 4) | d
            }
            return v
        }

        mutating func string() throws -> String {
            i += 1
            var out: [UInt8] = []
            while true {
                if i >= s.count { throw bad("an unterminated string") }
                let c = s[i]
                i += 1
                if c == UInt8(ascii: "\"") { return String(decoding: out, as: UTF8.self) }
                if c == UInt8(ascii: "\\") {
                    if i >= s.count { throw bad("an unterminated string") }
                    let e = s[i]
                    i += 1
                    switch e {
                    case UInt8(ascii: "\""): out.append(e)
                    case UInt8(ascii: "\\"): out.append(e)
                    case UInt8(ascii: "/"): out.append(e)
                    case UInt8(ascii: "b"): out.append(0x08)
                    case UInt8(ascii: "f"): out.append(0x0C)
                    case UInt8(ascii: "n"): out.append(0x0A)
                    case UInt8(ascii: "r"): out.append(0x0D)
                    case UInt8(ascii: "t"): out.append(0x09)
                    case UInt8(ascii: "u"):
                        guard let code = hex4(i) else { throw bad("a bad \\u escape") }
                        i += 4
                        var scalar: UnicodeScalar = "\u{FFFD}"
                        if code >= 0xD800 && code < 0xDC00 && i + 1 < s.count && s[i] == UInt8(ascii: "\\") && s[i + 1] == UInt8(ascii: "u"),
                           let low = hex4(i + 2), low >= 0xDC00 && low < 0xE000 {
                            scalar = UnicodeScalar(0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)) ?? "\u{FFFD}"
                            i += 6
                        } else if !(code >= 0xD800 && code < 0xE000) {
                            scalar = UnicodeScalar(code) ?? "\u{FFFD}"
                        }
                        out.append(contentsOf: Array(String(scalar).utf8))
                    default: throw bad("a bad escape")
                    }
                } else if c < 0x20 {
                    throw bad("a control character in a string")
                } else {
                    out.append(c)
                }
            }
        }
    }

    private static func join(_ path: String, _ key: String) -> String { path.isEmpty ? key : path + "." + key }

    private static func parseNumber(_ v: JValue, _ key: String, _ path: String, nonNegative: Bool = false) throws -> Double {
        if v.kind != .num || !v.num.isFinite { throw Refusal(message: "query: \(path): \"\(key)\" must be a number") }
        if nonNegative && v.num < 0 { throw Refusal(message: "query: \(path): \"\(key)\" must not be negative") }
        return v.num
    }

    private static func object(_ v: JValue, _ allowed: [String], _ path: String) throws {
        if v.kind != .obj { throw Refusal(message: "query: \(path): must be an object") }
        for k in v.keys where !allowed.contains(k) { throw Refusal(message: "query: \(path): has an unknown key `\(k)`") }
    }

    private static func parseVec3(_ v: JValue, _ key: String, _ path: String) throws -> SIMD3<Double> {
        let bad = Refusal(message: "query: \(path): \"\(key)\" must be 3 numbers")
        if v.kind != .arr || v.items.count != 3 { throw bad }
        var out = [Double]()
        for item in v.items {
            if item.kind != .num || !item.num.isFinite { throw bad }
            out.append(item.num)
        }
        return SIMD3(out[0], out[1], out[2])
    }

    private static func parseAim(_ v: JValue, _ vector: String, _ opt: String, _ path: String) throws -> (SIMD3<Double>, Double?) {
        try object(v, [vector, opt], path)
        guard let d = v.member(vector) else { throw Refusal(message: "query: \(path): \"\(vector)\" is missing") }
        let dir = try parseVec3(d, vector, path)
        if vector == "dir" && dir == SIMD3(0, 0, 0) { throw Refusal(message: "query: \(path): \"dir\" must not be zero") }
        var o: Double?
        if let ov = v.member(opt) {
            let x = try parseNumber(ov, opt, path, nonNegative: true)
            if opt == "angle" && x >= Double.pi / 2 { throw Refusal(message: "query: \(path): \"angle\" must be below pi/2") }
            o = x
        }
        return (dir, o)
    }

    private static func parseCmp(_ v: JValue, _ path: String) throws -> Cmp {
        try object(v, ["eq", "tol", "lo", "hi"], path)
        let needs = Refusal(message: "query: \(path): needs \"eq\", or \"lo\" and/or \"hi\"")
        let eq = try v.member("eq").map { try parseNumber($0, "eq", path) }
        let lo = try v.member("lo").map { try parseNumber($0, "lo", path) }
        let hi = try v.member("hi").map { try parseNumber($0, "hi", path) }
        let tol = try v.member("tol").map { try parseNumber($0, "tol", path, nonNegative: true) }
        if let eq {
            if lo != nil || hi != nil { throw needs }
            return Cmp.eq(eq, tol: tol)
        }
        if tol != nil { throw Refusal(message: "query: \(path): \"tol\" goes with \"eq\"") }
        if lo == nil && hi == nil { throw needs }
        if let lo, let hi {
            if lo > hi { throw Refusal(message: "query: \(path): \"lo\" must not exceed \"hi\"") }
            return Cmp.between(lo, hi)
        }
        return lo != nil ? Cmp.atLeast(lo!) : Cmp.atMost(hi!)
    }

    private static func parseRef(_ v: JValue, _ entity: QueryEntity, _ path: String) throws -> [Double] {
        let keys: [String]
        switch entity {
        case .faces: keys = ["surface", "at", "normal", "extent"]
        case .edges: keys = ["curve", "mid", "tangent", "length", "faces", "span"]
        case .vertices: keys = ["at"]
        }
        try object(v, keys, path)
        for k in keys where v.member(k) == nil { throw Refusal(message: "query: \(path): \"\(k)\" is missing") }
        func num(_ k: String) throws -> Double { try parseNumber(v.member(k)!, k, path) }
        func vec(_ k: String) throws -> [Double] {
            let a = try parseVec3(v.member(k)!, k, path)
            return [a.x, a.y, a.z]
        }
        switch entity {
        case .faces:
            var out = [Double]()
            out.append(try num("surface"))
            out += try vec("at")
            out += try vec("normal")
            out.append(try num("extent"))
            return out
        case .edges:
            var out = [Double]()
            out.append(try num("curve"))
            out += try vec("mid")
            out += try vec("tangent")
            out.append(try num("length"))
            let bad = Refusal(message: "query: \(path): \"faces\" must be 2 vectors of 3 numbers")
            let two = v.member("faces")!
            if two.kind != .arr || two.items.count != 2 { throw bad }
            for t in two.items {
                guard let a = try? parseVec3(t, "faces", path) else { throw bad }
                out += [a.x, a.y, a.z]
            }
            out.append(try num("span"))
            return out
        case .vertices: return try vec("at")
        }
    }

    private static func parseSteps(_ v: JValue, _ entity: QueryEntity, _ path: String) throws -> [QueryStep] {
        if v.kind != .arr { throw Refusal(message: "query: \(path): steps must be a list") }
        return try v.items.enumerated().map { try parseStep($1, entity, "\(path)[\($0)]") }
    }

    private static func parseStep(_ s: JValue, _ entity: QueryEntity, _ path: String) throws -> QueryStep {
        if s.kind != .obj { throw Refusal(message: "query: \(path): a step is an object") }
        let hasConvexity = s.keys.contains("convexity")
        let named = s.keys.indices.filter { s.keys[$0] != "angle" || !hasConvexity }
        if named.count != 1 { throw Refusal(message: "query: \(path): a step has one key") }
        let name = s.keys[named[0]]
        let v = s.items[named[0]]
        let here = path + "." + name
        switch name {
        case "kind":
            let words = v.kind == .arr ? v.items : [v]
            if words.isEmpty { throw Refusal(message: "query: \(here): needs at least one kind") }
            var list = [String]()
            for w in words {
                if w.kind != .str { throw Refusal(message: "query: \(here): must be a kind word or a list of them") }
                list.append(w.text)
            }
            return .kind(list)
        case "radius": return .radius(try parseCmp(v, here))
        case "area": return .area(try parseCmp(v, here))
        case "length": return .length(try parseCmp(v, here))
        case "facing": let a = try parseAim(v, "dir", "angle", here); return .facing(a.0, a.1)
        case "parallel": let a = try parseAim(v, "dir", "angle", here); return .parallel(a.0, a.1)
        case "perpendicular": let a = try parseAim(v, "dir", "angle", here); return .perpendicular(a.0, a.1)
        case "max": let a = try parseAim(v, "dir", "tol", here); return .max(a.0, a.1)
        case "min": let a = try parseAim(v, "dir", "tol", here); return .min(a.0, a.1)
        case "nearest": let a = try parseAim(v, "to", "tol", here); return .nearest(a.0, a.1)
        case "largest", "smallest":
            try object(v, ["tol"], here)
            let t = try v.member("tol").map { try parseNumber($0, "tol", here, nonNegative: true) }
            return name == "largest" ? .largest(t) : .smallest(t)
        case "ref": return .ref(try parseRef(v, entity, here))
        case "convexity":
            let words = ["convex", "concave", "smooth", "mixed", "open"]
            if v.kind != .str { throw Refusal(message: "query: \(here): must be a convexity word (convex, concave, smooth, mixed, open)") }
            if !words.contains(v.text) {
                throw Refusal(message: "query: \(here): `\(v.text)` is not a convexity (convex, concave, smooth, mixed, open)")
            }
            let a = try s.member("angle").map { try parseNumber($0, "angle", here, nonNegative: true) }
            if let a = a, a >= Double.pi / 2 { throw Refusal(message: "query: \(here): \"angle\" must be below pi/2") }
            return .convexity(v.text, a)
        case "of": return .of(try parseQuery(v, here))
        case "adjacent": return .adjacent(try parseQuery(v, here))
        case "shell":
            if v.kind == .str {
                if !["outer", "void", "open"].contains(v.text) {
                    throw Refusal(message: "query: \(here): `\(v.text)` is not a shell kind (outer, void, open)")
                }
                return .shell(v.text)
            }
            if v.kind == .num {
                if v.num < 0 || v.num != v.num.rounded(.towardZero) || v.num >= 9e15 {
                    throw Refusal(message: "query: \(here): a shell number must be a whole number, not negative")
                }
                return .shellIndex(Int(v.num))
            }
            throw Refusal(message: "query: \(here): must be a shell kind (outer, void, open) or a shell number")
        case "outer_loop", "inner_loops":
            let sub = try parseQuery(v, here)
            if sub.entity != .faces { throw Refusal(message: "query: \(here): needs a query of faces, not \(sub.entity.rawValue)") }
            return name == "outer_loop" ? .outerLoop(sub) : .innerLoops(sub)
        case "cap":
            if v.kind != .str { throw Refusal(message: "query: \(here): must be a cap word (start, end, any)") }
            if !["start", "end", "any"].contains(v.text) {
                throw Refusal(message: "query: \(here): `\(v.text)` is not a cap (start, end, any)")
            }
            return .cap(v.text)
        case "within":
            try object(v, ["to", "radius"], here)
            guard let to = v.member("to") else { throw Refusal(message: "query: \(here): \"to\" is missing") }
            let point = try parseVec3(to, "to", here)
            guard let r = v.member("radius") else { throw Refusal(message: "query: \(here): \"radius\" is missing") }
            return .within(point, try parseNumber(r, "radius", here, nonNegative: true))
        case "intersects_line", "on_axis", "intersects_plane", "on_plane", "in_front_of":
            let key = name == "intersects_line" || name == "on_axis" ? "dir" : "normal"
            try object(v, ["origin", key, "tol"], here)
            guard let o = v.member("origin") else { throw Refusal(message: "query: \(here): \"origin\" is missing") }
            let origin = try parseVec3(o, "origin", here)
            guard let d = v.member(key) else { throw Refusal(message: "query: \(here): \"\(key)\" is missing") }
            let dir = try parseVec3(d, key, here)
            if dir == SIMD3(0, 0, 0) { throw Refusal(message: "query: \(here): \"\(key)\" must not be zero") }
            let tol = try v.member("tol").map { try parseNumber($0, "tol", here, nonNegative: true) }
            switch name {
            case "intersects_line": return .intersectsLine(origin, dir, tol)
            case "on_axis": return .onAxis(origin, dir, tol)
            case "intersects_plane": return .intersectsPlane(origin, dir, tol)
            case "on_plane": return .onPlane(origin, dir, tol)
            default: return .inFrontOf(origin, dir, tol)
            }
        case "matching":
            let sub = try parseQuery(v, here)
            if sub.entity != entity { throw Refusal(message: "query: \(here): needs a query of \(entity.word), not \(sub.entity.word)") }
            return .matching(sub)
        case "has_attribute":
            try object(v, ["key", "value", "pattern"], here)
            guard let k = v.member("key") else { throw Refusal(message: "query: \(here): \"key\" is missing") }
            if k.kind != .str { throw Refusal(message: "query: \(here): \"key\" must be text") }
            if k.text.isEmpty { throw Refusal(message: "query: \(here): \"key\" must not be empty") }
            let value = v.member("value"), pattern = v.member("pattern")
            if value != nil && pattern != nil { throw Refusal(message: "query: \(here): takes \"value\" or \"pattern\", not both") }
            if let pattern {
                if pattern.kind != .str { throw Refusal(message: "query: \(here): \"pattern\" must be text") }
                return .hasAttribute(k.text, nil, pattern.text)
            }
            guard let value else { return .hasAttribute(k.text, nil, nil) }
            let bad = Refusal(message: "query: \(here): \"value\" must be text, a number or 3 numbers")
            switch value.kind {
            case .str: return .hasAttribute(k.text, .text(value.text), nil)
            case .num: return .hasAttribute(k.text, .number(value.num), nil)
            case .arr:
                guard value.items.count == 3, value.items.allSatisfy({ $0.kind == .num }) else { throw bad }
                return .hasAttribute(k.text, .point(SIMD3(value.items[0].num, value.items[1].num, value.items[2].num)), nil)
            default: throw bad
            }
        case "between":
            if v.kind != .arr || v.items.count != 2 { throw Refusal(message: "query: \(here): needs 2 queries") }
            return .between(try parseQuery(v.items[0], here + "[0]"), try parseQuery(v.items[1], here + "[1]"))
        case "not": return .not(try parseSteps(v, entity, here))
        case "and", "or":
            if v.kind != .arr { throw Refusal(message: "query: \(here): must be a list of step lists") }
            if v.items.isEmpty { throw Refusal(message: "query: \(here): needs at least one branch") }
            let branches = try v.items.enumerated().map { try parseSteps($1, entity, "\(here)[\($0)]") }
            return name == "and" ? .and(branches) : .or(branches)
        default:
            throw Refusal(message: "query: \(path): unknown step `\(name)`")
        }
    }

    private static func parseQuery(_ v: JValue, _ path: String) throws -> Query {
        let where_ = path.isEmpty ? "the query" : path
        if v.kind != .obj || v.keys.count != 1 {
            throw Refusal(message: "query: \(where_) is an object with one key: faces, edges or vertices")
        }
        let root = v.keys[0]
        guard let entity = QueryEntity(rawValue: root) else {
            throw Refusal(message: "query: \(where_): the root is faces, edges or vertices, not `\(root)`")
        }
        return Query(entity, try parseSteps(v.items[0], entity, join(path, root)))
    }

    static func parse(_ text: String) throws -> Query {
        do {
            var reader = Reader(text)
            return try parseQuery(try reader.document(), "")
        } catch let refusal as Refusal {
            throw BuildError(refusal.message)
        }
    }
}

// MARK: - Verbs that take a query where they take ids

extension Solid {
    public func fillet(_ edges: Query, _ radius: Double, tolerance: Double? = 1e-6, radiusEnd: Double? = nil) throws -> Solid {
        try fillet(try edges.ids(on: self, .edges, "fillet"), radius, tolerance: tolerance, radiusEnd: radiusEnd)
    }

    public func filletLaw(_ edges: Query, _ law: [(Double, Double)], tolerance: Double? = 1e-6) throws -> Solid {
        try filletLaw(try edges.ids(on: self, .edges, "fillet_law"), law, tolerance: tolerance)
    }

    public func filletChord(_ edges: Query, _ chord: Double, tolerance: Double? = 1e-6) throws -> Solid {
        try filletChord(try edges.ids(on: self, .edges, "fillet_chord"), chord, tolerance: tolerance)
    }

    public func filletShaped(_ edges: Query, _ radius: Double, shape: FilletShape = .circular, rho: Double = 0.5,
                             tolerance: Double? = 1e-6) throws -> Solid {
        try filletShaped(try edges.ids(on: self, .edges, "fillet_shaped"), radius, shape: shape, rho: rho, tolerance: tolerance)
    }

    public func filletSetback(_ edges: Query, _ radius: Double, _ setback: Double, tolerance: Double? = 1e-6) throws -> Solid {
        try filletSetback(try edges.ids(on: self, .edges, "fillet_setback"), radius, setback, tolerance: tolerance)
    }

    public func filletPartial(_ edges: Query, _ radius: Double, _ startOffset: Double, _ endOffset: Double,
                              tolerance: Double? = 1e-6) throws -> Solid {
        try filletPartial(try edges.ids(on: self, .edges, "fillet_partial"), radius, startOffset, endOffset, tolerance: tolerance)
    }

    public func filletRunOut(_ edges: Query, _ radius: Double, _ startOffset: Double, _ endOffset: Double, _ runOut: Double,
                              tolerance: Double? = 1e-6) throws -> Solid {
        try filletRunOut(try edges.ids(on: self, .edges, "fillet_run_out"), radius, startOffset, endOffset, runOut, tolerance: tolerance)
    }

    /// `filletAsymmetric` with the edges a query or ids, and the face a query (which must pick one).
    public func filletAsymmetric(_ edges: some QueryIds, _ face: Query, _ distance: Double, _ distanceOther: Double,
                                 tolerance: Double? = 1e-6) throws -> Solid {
        try filletAsymmetric(try edges.ids(on: self, .edges, "fillet_asymmetric"), try face.one(on: self, .faces, "fillet_asymmetric"),
                             distance, distanceOther, tolerance: tolerance)
    }

    public func filletAsymmetric(_ edges: Query, _ face: Int, _ distance: Double, _ distanceOther: Double,
                                 tolerance: Double? = 1e-6) throws -> Solid {
        try filletAsymmetric(try edges.ids(on: self, .edges, "fillet_asymmetric"), face, distance, distanceOther, tolerance: tolerance)
    }

    public func filletElliptical(_ edges: some QueryIds, _ face: Query, _ distance: Double, _ distanceOther: Double,
                                 tolerance: Double? = 1e-6) throws -> Solid {
        try filletElliptical(try edges.ids(on: self, .edges, "fillet_elliptical"), try face.one(on: self, .faces, "fillet_elliptical"),
                             distance, distanceOther, tolerance: tolerance)
    }

    public func filletElliptical(_ edges: Query, _ face: Int, _ distance: Double, _ distanceOther: Double,
                                 tolerance: Double? = 1e-6) throws -> Solid {
        try filletElliptical(try edges.ids(on: self, .edges, "fillet_elliptical"), face, distance, distanceOther, tolerance: tolerance)
    }

    public func filletLawExpr(_ edges: Query, _ expression: String, tolerance: Double? = 1e-6) throws -> Solid {
        try filletLawExpr(try edges.ids(on: self, .edges, "fillet_law_expr"), expression, tolerance: tolerance)
    }

    public func chamfer(_ edges: Query, _ distance: Double, tolerance: Double? = 1e-6) throws -> Solid {
        try chamfer(try edges.ids(on: self, .edges, "chamfer"), distance, tolerance: tolerance)
    }

    public func chamferVarying(_ edges: Query, _ distanceStart: Double, _ distanceEnd: Double, tolerance: Double? = 1e-6) throws -> Solid {
        try chamferVarying(try edges.ids(on: self, .edges, "chamfer_varying"), distanceStart, distanceEnd, tolerance: tolerance)
    }

    public func chamferLaw(_ edges: Query, _ law: [(Double, Double)], tolerance: Double? = 1e-6) throws -> Solid {
        try chamferLaw(try edges.ids(on: self, .edges, "chamfer_law"), law, tolerance: tolerance)
    }

    public func chamferOffset(_ edges: Query, _ offset: Double, tolerance: Double? = 1e-6) throws -> Solid {
        try chamferOffset(try edges.ids(on: self, .edges, "chamfer_offset"), offset, tolerance: tolerance)
    }

    public func edgesColoured(_ colour: SIMD3<Double>, edges: Query) throws -> Solid {
        try edgesColoured(colour, edges: try edges.ids(on: self, .edges, "edges_coloured"))
    }

    public func edgesColoured(_ colour: String, edges: Query) throws -> Solid {
        try edgesColoured(colour, edges: try edges.ids(on: self, .edges, "edges_coloured"))
    }

    public func bodyDraft(_ edges: Query, pull: SIMD3<Double>, above: Double, below: Double, tolerance: Double? = nil) throws -> Solid {
        try bodyDraft(try edges.ids(on: self, .edges, "body_draft"), pull: pull, above: above, below: below, tolerance: tolerance)
    }

    public func shell(_ thickness: Double, open openFaces: Query, tolerance: Double? = 1e-6) throws -> Solid {
        try shell(thickness, open: try openFaces.ids(on: self, .faces, "shell"), tolerance: tolerance)
    }

    /// `shellVaried` with the open faces and the walled faces each a query or ids.
    public func shellVaried(_ thickness: Double, open openFaces: some QueryIds, faces: some QueryIds, thicknesses: [Double],
                            tolerance: Double? = 1e-6) throws -> Solid {
        try shellVaried(thickness, open: try openFaces.ids(on: self, .faces, "shell_varied"),
                        faces: try faces.ids(on: self, .faces, "shell_varied"), thicknesses: thicknesses, tolerance: tolerance)
    }

    public func draft(_ faces: Query, _ plane: Frame, _ angle: Double, tolerance: Double? = nil) throws -> Solid {
        try draft(try faces.ids(on: self, .faces, "draft"), plane, angle, tolerance: tolerance)
    }

    public func draftTwoSided(_ faces: Query, _ plane: Frame, above: Double, below: Double, tolerance: Double? = nil) throws -> Solid {
        try draftTwoSided(try faces.ids(on: self, .faces, "draft_two_sided"), plane, above: above, below: below, tolerance: tolerance)
    }

    /// `pushPull` of the one face a query picks.
    public func pushPull(_ face: Query, _ distance: Double, tolerance: Double? = 0.05) throws -> Solid {
        try pushPull(try face.one(on: self, .faces, "push_pull"), distance, tolerance: tolerance)
    }

    /// `pushPull` of every face a query picks.
    public func pushPullFaces(_ faces: Query, _ distance: Double, tolerance: Double? = 0.05) throws -> Solid {
        try pushPull(try faces.ids(on: self, .faces, "push_pull"), distance, tolerance: tolerance)
    }

    public func dropFaces(_ faces: Query) throws -> Solid {
        try dropFaces(try faces.ids(on: self, .faces, "drop_faces"))
    }

    public func faceFrame(_ face: Query) throws -> [Double] {
        try faceFrame(try face.one(on: self, .faces, "face_frame"))
    }

    public func coloured(_ colour: SIMD3<Double>, face: Query) throws -> Solid {
        try coloured(colour, face: try face.one(on: self, .faces, "coloured"))
    }

    public func coloured(_ colour: String, face: Query) throws -> Solid {
        try coloured(colour, face: try face.one(on: self, .faces, "coloured"))
    }

    public func offsetFace(_ face: Query, distance: Double, tolerance: Double? = nil) throws -> Solid {
        try offsetFace(try face.one(on: self, .faces, "offset_face"), distance: distance, tolerance: tolerance)
    }

    public func withDatum(_ face: Query, _ label: String) throws -> Solid {
        try withDatum(try face.one(on: self, .faces, "with_datum"), label)
    }

    /// `hole` ending on the one face a query picks.
    public func hole(_ points: [SIMD3<Double>], _ diameter: Double, direction: SIMD3<Double>? = nil, extent: HoleExtent = .through,
                     depth: Double? = nil, tipAngle: Double = 118 * Double.pi / 180, face: Query, head: HoleHead = .simple,
                     headDiameter: Double = 0, headDepth: Double = 0, headAngle: Double = Double.pi / 2,
                     thread: String? = nil, threadDepth: Double? = nil, threadModelled: Bool = true, leftHanded: Bool = false,
                     tolerance: Double? = nil) throws -> (solid: Solid, report: HoleReport) {
        try hole(points, diameter, direction: direction, extent: extent, depth: depth, tipAngle: tipAngle,
                 face: try face.one(on: self, .faces, "hole"), head: head, headDiameter: headDiameter, headDepth: headDepth,
                 headAngle: headAngle, thread: thread, threadDepth: threadDepth, threadModelled: threadModelled,
                 leftHanded: leftHanded, tolerance: tolerance)
    }

    public func hole(_ point: SIMD3<Double>, _ diameter: Double, direction: SIMD3<Double>? = nil, extent: HoleExtent = .through,
                     depth: Double? = nil, tipAngle: Double = 118 * Double.pi / 180, face: Query, head: HoleHead = .simple,
                     headDiameter: Double = 0, headDepth: Double = 0, headAngle: Double = Double.pi / 2,
                     thread: String? = nil, threadDepth: Double? = nil, threadModelled: Bool = true, leftHanded: Bool = false,
                     tolerance: Double? = nil) throws -> (solid: Solid, report: HoleReport) {
        try hole([point], diameter, direction: direction, extent: extent, depth: depth, tipAngle: tipAngle, face: face, head: head,
                 headDiameter: headDiameter, headDepth: headDepth, headAngle: headAngle, thread: thread, threadDepth: threadDepth,
                 threadModelled: threadModelled, leftHanded: leftHanded, tolerance: tolerance)
    }

    /// `holeTool` ending on the one face a query picks.
    public func holeTool(_ points: [SIMD3<Double>], _ diameter: Double, direction: SIMD3<Double>? = nil, extent: HoleExtent = .through,
                         depth: Double? = nil, tipAngle: Double = 118 * Double.pi / 180, face: Query, head: HoleHead = .simple,
                         headDiameter: Double = 0, headDepth: Double = 0, headAngle: Double = Double.pi / 2,
                         thread: String? = nil, threadDepth: Double? = nil, threadModelled: Bool = true, leftHanded: Bool = false,
                         tolerance: Double? = nil) throws -> Solid {
        try holeTool(points, diameter, direction: direction, extent: extent, depth: depth, tipAngle: tipAngle,
                     face: try face.one(on: self, .faces, "hole_tool"), head: head, headDiameter: headDiameter, headDepth: headDepth,
                     headAngle: headAngle, thread: thread, threadDepth: threadDepth, threadModelled: threadModelled,
                     leftHanded: leftHanded, tolerance: tolerance)
    }

    public func holeTool(_ point: SIMD3<Double>, _ diameter: Double, direction: SIMD3<Double>? = nil, extent: HoleExtent = .through,
                         depth: Double? = nil, tipAngle: Double = 118 * Double.pi / 180, face: Query, head: HoleHead = .simple,
                         headDiameter: Double = 0, headDepth: Double = 0, headAngle: Double = Double.pi / 2,
                         thread: String? = nil, threadDepth: Double? = nil, threadModelled: Bool = true, leftHanded: Bool = false,
                         tolerance: Double? = nil) throws -> Solid {
        try holeTool([point], diameter, direction: direction, extent: extent, depth: depth, tipAngle: tipAngle, face: face, head: head,
                     headDiameter: headDiameter, headDepth: headDepth, headAngle: headAngle, thread: thread, threadDepth: threadDepth,
                     threadModelled: threadModelled, leftHanded: leftHanded, tolerance: tolerance)
    }

    public func thread(_ face: Query, _ size: String? = nil, pitch: Double? = nil, diameter: Double? = nil, length: Double? = nil,
                       offset: Double = 0, reverse: Bool = false, leftHanded: Bool = false, angle: Double? = nil, starts: Int = 1,
                       tolerance: Double? = nil) throws -> (solid: Solid, report: ThreadReport) {
        try thread(try face.one(on: self, .faces, "thread"), size, pitch: pitch, diameter: diameter, length: length, offset: offset,
                   reverse: reverse, leftHanded: leftHanded, angle: angle, starts: starts, tolerance: tolerance)
    }

    public func threadTool(_ face: Query, _ size: String? = nil, pitch: Double? = nil, diameter: Double? = nil, length: Double? = nil,
                           offset: Double = 0, reverse: Bool = false, leftHanded: Bool = false, angle: Double? = nil, starts: Int = 1,
                           tolerance: Double? = nil) throws -> Solid {
        try threadTool(try face.one(on: self, .faces, "thread_tool"), size, pitch: pitch, diameter: diameter, length: length,
                       offset: offset, reverse: reverse, leftHanded: leftHanded, angle: angle, starts: starts, tolerance: tolerance)
    }

    public func cosmeticThread(_ face: Query, _ size: String? = nil, pitch: Double? = nil, diameter: Double? = nil, length: Double? = nil,
                               offset: Double = 0, reverse: Bool = false, leftHanded: Bool = false, starts: Int = 1,
                               tolerance: Double? = nil) throws -> Solid {
        try cosmeticThread(try face.one(on: self, .faces, "cosmetic_thread"), size, pitch: pitch, diameter: diameter, length: length,
                           offset: offset, reverse: reverse, leftHanded: leftHanded, starts: starts, tolerance: tolerance)
    }

    public func wrapCurve(_ face: Query, _ curve: NurbsCurve, anchor: SIMD3<Double>? = nil, plane: Frame? = nil,
                          direction: SIMD3<Double>? = nil, tolerance: Double? = nil) throws -> (curve: NurbsCurve, report: WrapReport) {
        try wrapCurve(try face.one(on: self, .faces, "wrap_curve"), curve, anchor: anchor, plane: plane, direction: direction,
                      tolerance: tolerance)
    }

    public func wrapProfiles(_ face: Query, _ profiles: [Profile], anchor: SIMD3<Double>? = nil, plane: Frame? = nil,
                             direction: SIMD3<Double>? = nil, tolerance: Double? = nil) throws -> (solid: Solid, report: WrapReport) {
        try wrapProfiles(try face.one(on: self, .faces, "wrap_profiles"), profiles, anchor: anchor, plane: plane, direction: direction,
                         tolerance: tolerance)
    }

    public func scribe(_ face: Query, _ curves: [NurbsCurve], anchor: SIMD3<Double>? = nil, plane: Frame? = nil,
                       direction: SIMD3<Double>? = nil, tolerance: Double? = nil) throws -> (solid: Solid, report: WrapReport) {
        try scribe(try face.one(on: self, .faces, "scribe"), curves, anchor: anchor, plane: plane, direction: direction, tolerance: tolerance)
    }

    public func emboss(_ face: Query, _ profiles: [Profile], height: Double, draft: Double = 0, anchor: SIMD3<Double>? = nil,
                       plane: Frame? = nil, direction: SIMD3<Double>? = nil,
                       tolerance: Double? = nil) throws -> (solid: Solid, report: EmbossReport) {
        try emboss(try face.one(on: self, .faces, "emboss"), profiles, height: height, draft: draft, anchor: anchor, plane: plane,
                   direction: direction, tolerance: tolerance)
    }

    public func embossTool(_ face: Query, _ profiles: [Profile], height: Double, draft: Double = 0, anchor: SIMD3<Double>? = nil,
                           plane: Frame? = nil, direction: SIMD3<Double>? = nil,
                           tolerance: Double? = nil) throws -> (solid: Solid, report: WrapReport) {
        try embossTool(try face.one(on: self, .faces, "emboss_tool"), profiles, height: height, draft: draft, anchor: anchor, plane: plane,
                       direction: direction, tolerance: tolerance)
    }

    /// `withDimension` with the faces and edges each a query or ids.
    public func withDimension(_ type: String, _ faces: some QueryIds, _ edges: some QueryIds, originCount: Int = 0, value: Double,
                              lower: Double? = nil, upper: Double? = nil) throws -> Solid {
        try withDimension(type, try faces.ids(on: self, .faces, "with_dimension"), try edges.ids(on: self, .edges, "with_dimension"),
                          originCount: originCount, value: value, lower: lower, upper: upper)
    }

    public func withTolerance(_ type: String, _ faces: some QueryIds, _ edges: some QueryIds, value: Double, datums: [String] = [],
                              modifiers: [String] = []) throws -> Solid {
        try withTolerance(type, try faces.ids(on: self, .faces, "with_tolerance"), try edges.ids(on: self, .edges, "with_tolerance"),
                          value: value, datums: datums, modifiers: modifiers)
    }

    public func withNote(_ faces: some QueryIds, _ edges: some QueryIds, _ note: String) throws -> Solid {
        try withNote(try faces.ids(on: self, .faces, "with_note"), try edges.ids(on: self, .edges, "with_note"), note)
    }
}
