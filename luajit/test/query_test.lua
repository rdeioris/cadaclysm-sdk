-- Queries: the shared cross-wrapper fixture (crates/cadaclysm-blacksmith-capi/tests/query_fixture.json,
-- written against a bracket) run through the builder, its canonical JSON and the ids the library
-- picks, the terminals' words, and the verbs that take a query where they take ids; then the
-- builder alone (number text, every step through the text, refusals).
local bs = require("cadaclysm_blacksmith")

local Query, Filters, Cmp, X, Y, Z = bs.Query, bs.Filters, bs.Cmp, bs.X, bs.Y, bs.Z

-- What fn raised, as text; "(no error)" when it did not.
local function refused(fn)
  local ok, err = pcall(fn)
  if ok then return "(no error)" end
  return tostring(err)
end

local function json(q)
  local ok, text = pcall(function() return q:to_json() end)
  return ok and text or tostring(text)
end

local function same(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do
    if a[i] ~= b[i] then return false end
  end
  return true
end

local function range(from, to)
  local out = {}
  for i = from, to do out[#out + 1] = i end
  return out
end

local function volume(s) return s:mass(0).volume end

local function is_build_error(e) return type(e) == "table" and getmetatable(e) == bs.BuildError end

-- A 40 x 20 x 10 block, a radius-3 bore through it at (10, 0), its four vertical outside edges
-- rounded 2: the solid query_fixture.json is written against.
local function bracket(t)
  local block = bs.Solid.cuboid(40, 20, 10)
  local bore = bs.Solid.cylinder(3, 20):translate(10, 0, -10)
  local holed = block:cut(bore, 0.01)
  local rows = holed.edge_rows
  local outside = {}
  for _, i in ipairs(holed:edges():linear():parallel(Z):all()) do
    local first = rows[i + 1].segments[1][1]
    if math.abs(first[1]) > 19.9 and math.abs(first[2]) > 9.9 then outside[#outside + 1] = i end
  end
  t.eq(#outside, 4, "the block's four vertical outside edges")
  return holed:fillet(outside, 2.0, 0.01)
end

-- The fixture's cases by name: the chain each one's `chain` text spells.
local function chains()
  local top = Query.faces():planar():facing(Z):max(Z)
  local bore = Query.faces():cylindrical():radius(3)
  return {
    ["planar faces"] = Query.faces():planar(),
    ["tops"] = Query.faces():planar():facing(Z),
    ["bore wall"] = bore,
    ["vertical faces"] = Query.faces():parallel(Z),
    ["horizontal faces"] = Query.faces():perpendicular(Z),
    ["bore rims"] = Query.edges():circular():radius(3),
    ["convex edges"] = Query.edges():convex(),
    ["edges of the top"] = Query.edges():of(top),
    ["neighbours of the top that are curved"] = Query.faces():adjacent(top):not_(Filters.planar()),
    ["edges between bore and top"] = Query.edges():between(bore, top),
    ["vertices of the top"] = Query.vertices():of(top),
    ["highest faces"] = Query.faces():max(Z),
    ["horizontal faces furthest along X (a tie)"] = Query.faces():perpendicular(Z):max(X),
    ["planar or cylindrical"] = Query.or_(Query.faces():planar(), Query.faces():cylindrical()),
  }
end

-- One JSON string literal read from `s` at `i` (which holds its opening quote): the text and the
-- index after it.
local function read_string(s, i)
  local out, j = {}, i + 1
  while true do
    local c = s:sub(j, j)
    if c == '"' then return table.concat(out), j + 1 end
    if c == "\\" then
      out[#out + 1] = s:sub(j + 1, j + 1)
      j = j + 2
    else
      out[#out + 1] = c
      j = j + 1
    end
  end
end

-- The fixture's cases, one per line: {"name": "..", "chain": "..", "json": "..", "entity": "..", "ids": [..]}.
local function read_fixture(path)
  local f = assert(io.open(path, "rb"))
  local text = f:read("*a")
  f:close()
  local cases = {}
  for line in text:gmatch("[^\n]+") do
    if line:find('"name": ', 1, true) then
      local case, at = {}, 1
      for _, key in ipairs({ "name", "chain", "json", "entity" }) do
        local i = line:find('"' .. key .. '": "', at, true)
        case[key], at = read_string(line, i + #key + 4)
      end
      local ids = {}
      for n in line:match('"ids": %[(.-)%]'):gmatch("%d+") do ids[#ids + 1] = tonumber(n) end
      case.ids = ids
      cases[#cases + 1] = case
    end
  end
  return text, cases
end

return function(t)
  t.test("queries: numbers are written the way the library writes them", function()
    local wants = {
      -- the kernel pin tests (query/ast.rs): the whole table
      { 0.0, "0" }, { -0.0, "0" }, { 0.5, "0.5" }, { 1e-6, "1e-6" }, { 3.0, "3" }, { -2.0, "-2" },
      { 1e16, "1e+16" }, { 1.25e20, "1.25e+20" }, { 2 ^ 60, "1.152921504606847e+18" },
      { 2 ^ -24, "5.960464477539063e-8" }, { 2 ^ -25, "2.9802322387695312e-8" }, { 988106180615617.25, "988106180615617.2" }, { 5e-324, "5e-324" }, { 0.00001, "0.00001" },
      { 9.5e15, "9500000000000000.0" }, { 0.1 + 0.2, "0.30000000000000004" },
      -- and more
      { 1.5e-7, "1.5e-7" }, { -1e-7, "-1e-7" }, { 123.456, "123.456" }, { 0.001, "0.001" }, { 2.5e-5, "0.000025" },
      { 1e15 + 0.5, "1000000000000000.5" }, { 9e15, "9000000000000000.0" }, { 9.5367431640625e-7, "9.5367431640625e-7" },
      { 2 ^ -20, "9.5367431640625e-7" }, { 2 ^ -30, "9.313225746154785e-10" }, { 2 ^ -1074, "5e-324" },
    }
    for _, w in ipairs(wants) do
      local got = json(Query.faces():radius(w[1]))
      t.eq(got, '{"faces":[{"radius":{"eq":' .. w[2] .. "}}]}", "number " .. w[2])
    end
  end)

  t.test("queries: a query writes its canonical JSON and reads it back", function()
    local top = Query.faces():planar():facing(Z):max(Z)
    local q = Query.edges():of(top):convex()
    local text = q:to_json()
    t.eq(text, '{"edges":[{"of":{"faces":[{"kind":"plane"},{"facing":{"dir":[0,0,1]}},{"max":{"dir":[0,0,1]}}]}},{"convexity":"convex"}]}')
    t.eq(Query.from_json(text):to_json(), text)
    -- immutable: a method returns a new query, the base is not changed
    local base = Query.faces()
    local longer = base:planar()
    t.eq(json(base), '{"faces":[]}')
    t.eq(json(longer), '{"faces":[{"kind":"plane"}]}')
    local branch = base:planar()
    local _ = branch:max(Z), branch:min(Z)
    t.eq(json(branch), '{"faces":[{"kind":"plane"}]}', "two chains off one query share nothing")
  end)

  t.test("queries: every step survives the text", function()
    local face_ref = { 1, 0, 0, 5, 0, 0, 1, 2.5 }
    local edge_ref = { 0, 1, 0, 0, 0, 0, 1, 3, 0, 0, 1, 1, 0, 0, 0.5 }
    local rich = Query.faces()
      :kind("plane", "cone")
      :radius(1)
      :radius(Cmp.eq(2, 0.1))
      :radius(Cmp.at_most(5))
      :area(Cmp.at_least(1))
      :facing(Z, 0.1)
      :parallel(X)
      :perpendicular(Y)
      :ref(face_ref)
      :and_(Filters.planar(), Filters.radius(1))
      :or_(Filters.cylindrical(), Filters.conical())
      :not_(Filters.radius(Cmp.between(1, 2)))
      :max(Z, 0.01)
      :min(X)
      :largest(1e-6)
      :smallest()
      :nearest({ 0, 0, 0 }, 0.5)
    local text = rich:to_json()
    t.eq(Query.from_json(text):to_json(), text, "a rich face query survives the text")
    local edges = Query.edges():linear():length(2):length(Cmp.between(1, 3)):concave(0.2):smooth():ref(edge_ref)
      :between(Query.faces(), Query.faces())
    local edge_text = edges:to_json()
    t.eq(Query.from_json(edge_text):to_json(), edge_text, "a rich edge query survives the text")
    t.eq(json(Query.vertices():ref({ 1, 2, 3 })), '{"vertices":[{"ref":{"at":[1,2,3]}}]}')
    t.eq(json(Query.faces():ref(face_ref)), '{"faces":[{"ref":{"surface":1,"at":[0,0,5],"normal":[0,0,1],"extent":2.5}}]}')
    t.eq(json(Query.faces():radius(1e-6):radius(1e-5):radius(0.1 + 0.2)),
      '{"faces":[{"radius":{"eq":1e-6}},{"radius":{"eq":0.00001}},{"radius":{"eq":0.30000000000000004}}]}', "small numbers")
    t.eq(json(Query.faces():facing(-Z)), '{"faces":[{"facing":{"dir":[0,0,-1]}}]}', "a negated direction")
    t.eq(json(Query.faces():radius(Cmp.between(1, 2)):area(10):length(Cmp.at_most(3))),
      '{"faces":[{"radius":{"lo":1,"hi":2}},{"area":{"eq":10}},{"length":{"hi":3}}]}', "comparisons")
    t.eq(json(Query.faces():kind("plane"):or_(Filters.cylindrical():radius(3))),
      '{"faces":[{"kind":"plane"},{"or":[[{"kind":"cylinder"},{"radius":{"eq":3}}]]}]}', "a free filter chain")
    t.eq(json(Query.faces():not_(Query.faces():planar():filter())), '{"faces":[{"not":[{"kind":"plane"}]}]}', "a query as a filter")
  end)

  t.test("queries: or_ and and_ join two queries of one entity", function()
    local both = Query.and_(Query.faces():planar(), Query.faces():facing(Z))
    t.eq(json(both), '{"faces":[{"and":[[{"kind":"plane"}],[{"facing":{"dir":[0,0,1]}}]]}]}')
    local either = Query.or_(Query.faces():planar(), Query.faces():cylindrical())
    t.eq(json(either), '{"faces":[{"or":[[{"kind":"plane"}],[{"kind":"cylinder"}]]}]}')
    t.eq(json(Query.faces():planar():or_(Query.faces():cylindrical())), json(either), "the method with a query is the same")
  end)

  t.test("queries: an operator refuses two entities when written, not when built", function()
    local want = "query: `|` needs two queries of the same entity, not faces and edges"
    local q = Query.or_(Query.faces(), Query.edges())
    t.eq(refused(function() q:to_json() end), want)
    t.eq(refused(function() Query.and_(Query.faces(), Query.edges()):to_json() end), (want:gsub("|", "&")))
    t.eq(refused(function() Query.vertices():of(q):to_json() end), want, "the refusal survives being nested")
    local s = bs.Solid.cuboid(1, 1, 1)
    t.eq(refused(function() q:all(s) end), want)
    t.eq(refused(function() q:one(s) end), want)
    t.eq(refused(function() q:first(s) end), want)
    t.eq(refused(function() Query.or_(s:faces():planar(), s:edges()) end), "(no error)", "building it on bound queries does not raise")
    t.eq(refused(function() Query.or_(s:faces(), s:edges()):all() end), want, "a bound mixed query refuses at its terminal")
  end)

  t.test("queries: a bad query is refused when written", function()
    local nan, inf = 0 / 0, math.huge
    t.eq(refused(function() Query.faces():radius(nan):to_json() end), "query: radius eq must be a finite number")
    t.eq(refused(function() Query.faces():facing({ 1, inf, 0 }):to_json() end), "query: facing dir must be a finite number")
    t.eq(refused(function() Query.faces():radius(Cmp.between(1, -inf)):to_json() end), "query: radius hi must be a finite number")
    t.ok(refused(function() Query.faces():ref({ 1, 2 }):to_json() end):find("^query: ref: a reference for a face query is 8 numbers"))
    t.eq(refused(function() Query.faces():kind():to_json() end), "query: kind: needs at least one kind")
    t.eq(refused(function() Query.faces():max(Z, nan):to_json() end), "query: max tol must be a finite number")
  end)

  t.test("queries: from_json refuses what is not a query", function()
    local function bad(text) return refused(function() Query.from_json(text) end) end
    t.ok(bad('{"faces":[{"radius":{"eq":NaN}}]}'):find("not a JSON number", 1, true))
    t.ok(bad("{"):find("^query: not valid JSON"))
    t.eq(bad('{"faces":[{"nope":1}]}'), "query: faces[0]: unknown step `nope`")
    t.eq(bad('{"faces":[{"facing":{"dir":[1,2]}}]}'), 'query: faces[0].facing: "dir" must be 3 numbers')
    t.eq(bad('{"faces":[{"radius":{}}]}'), 'query: faces[0].radius: needs "eq", or "lo" and/or "hi"')
    t.eq(bad('{"faces":[{"facing":{"dir":[0,0,0]}}]}'), 'query: faces[0].facing: "dir" must not be zero')
    t.eq(bad('{"faces":[{"facing":{"dir":[0,0,1],"angle":2}}]}'), 'query: faces[0].facing: "angle" must be below pi/2')
    t.eq(bad('{"edges":[{"convexity":"convex","angle":2}]}'), 'query: edges[0].convexity: "angle" must be below pi/2')
    t.eq(bad('{"solids":[]}'), "query: the query: the root is faces, edges or vertices, not `solids`")
    t.eq(bad('{"faces":[{"kind":"plane","area":{"eq":1}}]}'), "query: faces[0]: a step has one key")
    t.eq(bad('{"faces":[{"radius":{"lo":3,"hi":1}}]}'), 'query: faces[0].radius: "lo" must not exceed "hi"')
    t.eq(bad('{"faces":[{"radius":{"eq":"3 mm"}}]}'), 'query: faces[0].radius: "eq" must be a number')
    t.eq(bad('{"faces":[] } x'), "query: not valid JSON (trailing text at byte 14)")
    t.eq(bad('{"faces":[{"convexity":"flat"}]}'), "query: faces[0].convexity: `flat` is not a convexity (convex, concave, smooth, mixed, open)")
    t.ok(bad('{"faces":[{"radius":{"eq":01}}]}'):find("^query: not valid JSON"), "a leading zero")
    t.ok(bad('{"faces":[{"radius":{"eq":1e999}}]}'):find("^query: not valid JSON"), "an overflowing number")
    t.eq(json(Query.from_json('{"faces":[{"kind":["plane","cone"]}]}')), '{"faces":[{"kind":["plane","cone"]}]}', "a kind list")
    t.eq(json(Query.from_json('{"faces":[{"radius":{"eq":1,"eq":2}}]}')), '{"faces":[{"radius":{"eq":2}}]}', "a repeated key keeps its last value")
    t.eq(json(Query.from_json('{"faces":[{"kind":"pl\\u0061ne"}]}')), '{"faces":[{"kind":"plane"}]}', "a unicode escape")
  end)

  t.test("queries: the fixture gives its JSON and its ids", function()
    local path = t.fixture("crates/cadaclysm-blacksmith-capi/tests/query_fixture.json")
    if not path then return end
    local text, cases = read_fixture(path)
    t.ok(text:find('"solid": "bracket"', 1, true), "the fixture is written against the bracket")
    local by_name = chains()
    t.eq(#cases, 14)
    local s = bracket(t)
    for _, case in ipairs(cases) do
      local q = by_name[case.name]
      t.ok(q ~= nil, "no chain for the case '" .. case.name .. "'")
      t.eq(q:to_json(), case.json, case.name .. ": json")
      t.eq(q:entity(), case.entity, case.name .. ": entity")
      local got = q:all(s)
      t.ok(same(got, case.ids), case.name .. ": ids {" .. table.concat(got, ", ") .. "}, want {" .. table.concat(case.ids, ", ") .. "}")
      local back = Query.from_json(case.json)
      t.eq(back:to_json(), case.json, case.name .. ": from_json round trip")
      t.ok(same(back:all(s), case.ids), case.name .. ": the parsed query picks the same ids")
    end
  end)

  t.test("queries: an empty query is every entity", function()
    local s = bracket(t)
    t.ok(same(s:faces():all(), range(0, s.face_count - 1)), "faces()")
    t.ok(same(s:edges():all(), range(0, #s.edge_rows - 1)), "edges()")
    t.ok(same(s:vertices():all(), range(0, s.vertex_count - 1)), "vertices()")
  end)

  t.test("queries: a query runs on the solid it is bound to or given", function()
    local s, other = bracket(t), bs.Solid.cuboid(2, 2, 2)
    local planar = { 1, 2, 3, 4, 5, 6 }
    t.ok(same(s:faces():planar():all(), planar), "bound")
    t.ok(same(Query.faces():planar():all(s), planar), "unbound, given the solid")
    t.ok(same(s:faces():planar():all(other), { 0, 1, 2, 3, 4, 5 }), "a bound query given another solid runs on that one")
    t.eq(other:faces():planar():facing(Z):one(), other:faces():max(Z):one(), "the top")
    local unbound = refused(function() Query.faces():all() end)
    t.ok(unbound:find("^query: ") and unbound:find("holds no solid", 1, true), unbound)
    local lib = refused(function() Query.from_json('{"faces":[{"convexity":"convex"}]}'):all(s) end)
    t.ok(lib:find("^query_faces: "), lib)
  end)

  t.test("queries: one and first say what they found", function()
    local s = bracket(t)
    t.eq(refused(function() s:faces():planar():one() end), "query: matched 6 faces: 1, 2, 3, 4, 5, 6")
    t.eq(refused(function() s:faces():kind("sphere"):one() end), "query: matched no faces")
    t.eq(refused(function() s:edges():kind("hyperbola"):first() end), "query: matched no edges")
    t.ok(refused(function() s:vertices():kind("plane"):one() end):find("^query_vertices: "))
    t.eq(s:faces():planar():first(), 1, "first is the lowest")
    t.eq(s:faces():planar():facing(Z):one(), 2, "the top")
    t.eq(s:faces():cylindrical():radius(3):one(), 0, "the bore")
    t.eq(#s:faces():kind("sphere"):all(), 0, "all() does not fail on an empty result")
    t.ok(is_build_error(t.raises(function() s:faces():kind("sphere"):one() end)))
  end)

  t.test("queries: verbs take queries where they take ids", function()
    local red, blue = { 1, 0, 0 }, { 0, 0, 1 }
    local plane = { 0, 0, -1, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
    local s = bracket(t)
    local top = s:faces():planar():facing(Z)
    local rim = s:edges():of(top)
    local by_query, by_ids = s:fillet(rim, 0.5, 0.01), s:fillet(rim:all(), 0.5, 0.01)
    t.eq(by_query.face_count, by_ids.face_count, "fillet: a query and its ids give the same faces")
    t.ok(math.abs(volume(by_query) - volume(by_ids)) < 1e-6, "fillet: the same volume")
    t.eq(s:chamfer(rim, 0.5, 0.01).face_count, s:chamfer(rim:all(), 0.5, 0.01).face_count, "chamfer")
    t.eq(s:fillet_chord(rim, 0.5, 0.01).face_count, s:fillet_chord(rim:all(), 0.5, 0.01).face_count, "fillet_chord")
    t.ok(s:fillet(rim, 0.5, 0.01, nil, 0.5).face_count > 0, "fillet with a radius end")
    t.eq(refused(function() s:fillet_law(s:faces(), { { 0, 0.5 } }, 0.01) end), "fillet_law: needs a query of edges, not faces")
    local hollow, by_ids_shell = s:shell(2.0, top, 0.01), s:shell(2.0, top:all(), 0.01)
    t.ok(volume(hollow) < volume(s) and hollow.face_count > s.face_count, "shell opens the top")
    t.ok(math.abs(volume(hollow) - volume(by_ids_shell)) < 1e-6, "shell: a query and its ids")
    -- the entity is checked, naming the verb
    t.eq(refused(function() s:shell(2.0, s:edges(), 0.01) end), "shell: needs a query of faces, not edges")
    t.eq(refused(function() s:fillet(s:faces(), 1.0, 0.01) end), "fillet: needs a query of edges, not faces")
    t.eq(refused(function() s:hole({ { 0, 0, 5 } }, 1.0, { extent = "to_face", face = s:edges() }) end), "hole: needs a query of faces, not edges")
    -- a single id: the query must pick one face
    local f1, f2 = s:face_frame(top), s:face_frame(top:one())
    t.ok(same(f1, f2), "face_frame")
    t.eq(refused(function() s:face_frame(s:edges():linear()) end), "face_frame: needs a query of faces, not edges")
    t.ok(refused(function() s:face_frame(s:faces():planar()) end):find("^query: matched 6 faces"))
    t.ok(same(s:coloured(red, top):face_colour(2), red), "coloured by a query")
    t.ok(same(s:coloured(red, 2):face_colour(2), red), "coloured by an id")
    t.ok(same(s:coloured("#f00", top):face_colour(2), red), "coloured by a name and a query")
    local first = rim:first()
    t.ok(same(s:edges_coloured(blue, rim):edge_colour(first), blue), "edges_coloured by a query")
    t.ok(same(s:edges_coloured(blue, rim:all()):edge_colour(first), blue), "edges_coloured by ids")
    t.eq(s:drop_faces(top).face_count, s:drop_faces(top:all()).face_count, "drop_faces")
    t.eq(s:offset_face(top, 1.0).face_count, s:offset_face(2, 1.0).face_count, "offset_face")
    local cube = bs.Solid.cuboid(2, 2, 2)
    local lid = cube:faces():max(Z)
    t.ok(math.abs(volume(cube:push_pull(lid, 1.0, 0.01)) - 12.0) < 1e-6, "push_pull by a query")
    t.ok(math.abs(volume(cube:push_pull(lid:one(), 1.0, 0.01)) - 12.0) < 1e-6, "push_pull by an id")
    local side = cube:faces():parallel(Z):max(X)
    local da, db = cube:draft(side, plane, 0.05), cube:draft({ side:one() }, plane, 0.05)
    t.ok(math.abs(volume(da) - volume(db)) < 1e-9 and volume(da) ~= volume(cube), "draft by a query")
    t.ok(math.abs(volume(cube:draft_two_sided(side, plane, 0.05, 0.05)) - volume(cube:draft_two_sided({ side:one() }, plane, 0.05, 0.05))) < 1e-9,
      "draft_two_sided by a query")
    t.ok(cube:body_draft(cube:edges():perpendicular(Z):of(cube:faces():min(Z)), Z, 0.05, 0.05).face_count > 0, "body_draft by a query")
    local cube_top = cube:faces():max(Z)
    local cube_rim = cube:edges():of(cube_top)
    local a = cube:fillet_asymmetric(cube_rim, cube_top, 0.2, 0.4, 0.01)
    local b = cube:fillet_asymmetric(cube_rim:all(), cube_top:one(), 0.2, 0.4, 0.01)
    local c = cube:fillet_asymmetric(cube_rim:all(), cube_top, 0.2, 0.4, 0.01)
    t.ok(a.face_count == b.face_count and b.face_count == c.face_count and a.face_count > 6, "fillet_asymmetric takes queries")
    t.eq(refused(function() cube:fillet_asymmetric(cube_rim, cube:edges(), 0.2, 0.4, 0.01) end),
      "fillet_asymmetric: needs a query of faces, not edges")
    -- a hole that ends on a face named by a query
    local block = bs.Solid.cuboid(20, 20, 20)
    local at = { { 0, 0, 10 } }
    local bottom = block:faces():min(Z)
    local ha = block:hole(at, 4.0, { extent = "to_face", face = bottom })
    local hb = block:hole(at, 4.0, { extent = "to_face", face = bottom:one() })
    t.eq(ha.face_count, hb.face_count, "hole by a query")
    t.eq(block:hole_tool(at, 4.0, { extent = "to_face", face = bottom }).face_count,
      block:hole_tool(at, 4.0, { extent = "to_face", face = bottom:one() }).face_count, "hole_tool by a query")
    t.eq(refused(function() block:hole_tool(at, 4.0, { extent = "to_face", face = block:edges() }) end),
      "hole_tool: needs a query of faces, not edges")
    -- PMI targets
    local noted, by_ids = s:with_note(top, rim, "top"), s:with_note(top:all(), rim:all(), "top")
    local mixed1, mixed2 = s:with_note(top, rim:all(), "top"), s:with_note(top:all(), rim, "top")
    local function targets(x) return tostring(#x:pmi()) .. ":" .. #x:pmi()[1].targets end
    t.eq(targets(noted), targets(by_ids), "with_note: a query and its ids give the same targets")
    t.eq(targets(mixed1), targets(by_ids), "with_note: a query for one list only")
    t.eq(targets(mixed2), targets(by_ids), "with_note: a query for the other list only")
    t.eq(#s:with_dimension("radius", s:faces():cylindrical():radius(3), {}, 0, 3.0):pmi(), 1, "with_dimension takes a query")
    t.eq(#s:with_dimension("radius", {}, s:edges():circular():radius(3), 0, 3.0):pmi(), 1, "with_dimension takes an edge query")
    t.eq(#s:with_tolerance("flatness", top, {}, 0.05):pmi(), 1, "with_tolerance takes a query")
    t.eq(#s:with_datum(top, "A"):pmi(), 1, "with_datum takes a query")
  end)

  t.test("queries: a cylinder takes a thread by a query", function()
    local rod = bs.Solid.cylinder(4, 20)
    local wall = rod:faces():cylindrical()
    t.eq(rod:cosmetic_thread(wall, "M8").face_count, rod:cosmetic_thread(wall:one(), "M8").face_count, "cosmetic_thread: a query and its id")
    t.ok(refused(function() rod:cosmetic_thread(rod:faces():planar(), "M8") end):find("^query: matched 2 faces"))
    t.eq(refused(function() rod:thread_tool(rod:edges(), "M8") end), "thread_tool: needs a query of faces, not edges")
    t.eq(refused(function() rod:thread(rod:edges(), "M8") end), "thread: needs a query of faces, not edges")
    t.ok(rod:thread_tool(wall, "M8").face_count > 0, "thread_tool takes a query")
  end)

  t.test("queries: the selector and its friends are gone and the accessors renamed", function()
    t.eq(bs.Selector, nil)
    t.eq(bs.Axis, nil)
    local cube = bs.Solid.cuboid(2, 2, 2)
    t.eq(cube.select_face, nil, "select_face")
    t.eq(cube.convex_edges, nil, "convex_edges")
    t.eq(cube.concave_edges, nil, "concave_edges")
    t.eq(type(cube.faces), "function", "faces is a query root")
    t.eq(type(cube.edges), "function", "edges is a query root")
    t.eq(type(cube.vertices), "function", "vertices is a query root")
    t.eq(cube.face_count, 6)
    t.eq(#cube.edge_rows, 12)
    t.ok(same(cube:edges():convex():all(), range(0, 11)), "every edge of a cube is convex")
    t.eq(#cube:edges():concave():all(), 0, "no edge of a cube is concave")
    t.eq(#cube:vertices():all(), 8, "a cube has 8 vertices")
  end)
end
