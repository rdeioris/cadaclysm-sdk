-- The kernel wrapper's tests: the Node.js suite (node/test/blacksmith.test.js)
-- ported, plus what only a borrowing binding has to prove -- the stale-view rule,
-- views keeping their solid alive, and callbacks that raise.
local bs = require("cadaclysm_blacksmith")
local ffi = require("ffi")

local XY = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local pi = math.pi

local function plate_outline()
  return bs.Profile.rect(80, 40):with_hole(bs.Profile.circle(4)):with_hole(bs.Profile.slot({ 25, 0 }, 24, 5))
end

local function all_near(a, b, tolerance)
  if #a ~= #b then return false end
  for i = 1, #a do
    if math.abs(a[i] - b[i]) > (tolerance or 1e-9) then return false end
  end
  return true
end

local function same(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do
    if a[i] ~= b[i] then return false end
  end
  return true
end

local function count_faces(solid, kind)
  local out = {}
  for i = 0, solid.face_count - 1 do
    if solid:face_kind(i) == kind then out[#out + 1] = i end
  end
  return out
end

local function is_build_error(e)
  return type(e) == "table" and getmetatable(e) == bs.BuildError
end

return function(t)
  local SCHEMA_AP203 = t.fixture("schemas/ap203.exp")

  t.test("thread count: set, read back, and the same answers on 1 thread and on every core", function()
    local function model()
      local joined = bs.Solid.cuboid(10, 10, 10):join(bs.Solid.sphere(6):translate(5, 5, 10), 0.05)
      local cut = joined:cut(bs.Solid.cylinder(2, 30):translate(5, 5, -5), 0.05)
      return cut:checksum(), cut:mass().volume
    end
    local ok, err = pcall(function()
      bs.set_thread_count(1)
      t.eq(bs.thread_count(), 1)
      local sum1, vol1 = model()
      bs.set_thread_count(3)
      t.eq(bs.thread_count(), 3)
      bs.set_thread_count(0)
      t.ok(bs.thread_count() >= 1, "every core")
      local sum0, vol0 = model()
      t.eq(sum0, sum1, "checksum on 1 thread vs every core")
      t.eq(vol0, vol1, "volume on 1 thread vs every core")
      t.raises(function() bs.set_thread_count(-1) end, "^set_thread_count: ")
      t.raises(function() bs.set_thread_count(1.5) end, "^set_thread_count: ")
    end)
    bs.set_thread_count(0)
    if not ok then error(err, 0) end
  end)

  t.test("tolerances: a built solid declares nothing, 0 is the effective tolerance and the defaults stay", function()
    local block = bs.Solid.cuboid(10, 10, 10)
    local pin = bs.Solid.cylinder(3, 20):translate(0, 0, -5)
    t.eq(block.tolerances.absolute, nil)
    t.eq(block.tolerances.angular, nil)
    local at = bs.effective_tolerance(block, pin)
    t.near(at, 1e-4 * 20, 1e-3)
    t.eq(bs.effective_tolerance(), 0)
    local unset, explicit = block:cut(pin, 0), block:cut(pin, at)
    local _, _, a = unset:mesh(0 / 0)
    local _, _, b = explicit:mesh(bs.effective_tolerance(explicit))
    t.eq(a.shape[1], b.shape[1], "a NaN mesh is the explicit-effective one")
    local _, _, c = block:cut(pin):mesh()
    local _, _, d = block:cut(pin, 0.05):mesh(0.05)
    t.eq(c.shape[1], d.shape[1], "nil is still the 0.05 default")
    local loose = block:with_tolerances(0.1, math.rad(1))
    t.eq(loose.tolerances.absolute, 0.1)
    t.eq(loose.tolerances.angular, math.rad(1))
    t.eq(getmetatable(loose.tolerances), bs.Tolerances)
    t.eq(bs.effective_tolerance(loose, pin), 0.1)
    t.eq(loose:cut(pin, 0).tolerances.absolute, 0.1, "a verb inherits the loosest declaration")
    t.eq(loose:with_tolerances(nil, math.rad(1)).tolerances.absolute, nil, "nil declares nothing")
    t.eq(block:vertex_tolerance({ 5, 5, 5 }), nil)
    t.raises(function() block:with_tolerances(-1) end, "^solid_with_tolerances: ")
    t.raises(function() block:vertex_tolerance({ 1, 2 }) end, "^vertex_tolerance: ")
  end)

  t.test("content checksums (uint64_t cdata, pinned) and memory estimates on solids, curves, surfaces and meshes", function()
    local hex = function(c) return bit.tohex(c, 16) end
    local box = bs.Solid.cuboid(10, 20, 30)
    local sum = box:checksum()
    t.ok(ffi.istype("uint64_t", sum), "a uint64_t cdata")
    t.eq(hex(sum), "415cebe0585515b8")
    t.eq(bs.Solid.cuboid(10, 20, 30):checksum(), sum, "a second cuboid")
    t.ok(box:translate(0, 0, 1e-9):checksum() ~= sum, "moved 1e-9")
    t.eq(type(box:memory_estimate()), "number")
    t.ok(box:memory_estimate() > 0)

    local tet = bs.TriangleMesh.new({ { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } },
      { { 0, 2, 1 }, { 0, 1, 3 }, { 0, 3, 2 }, { 1, 2, 3 } })
    t.eq(hex(tet:checksum()), "25f336327969b5b8")
    t.ok(tet:memory_estimate() > 0)

    local pts, moved = {}, {}
    for i = 0, 39 do
      pts[#pts + 1] = { i, math.sin(i), 0 }
      moved[#moved + 1] = { i, math.sin(i), i == 7 and 0.5 or 0 }
    end
    local line = bs.NurbsCurve.new({ { 0, 0, 0 }, { 1, 0, 0 } }, 1)
    local curve = bs.NurbsCurve.new(pts, 3)
    t.eq(bs.NurbsCurve.new(pts, 3):checksum(), curve:checksum(), "the same curve")
    t.ok(bs.NurbsCurve.new(moved, 3):checksum() ~= curve:checksum(), "a moved point")
    t.ok(line:memory_estimate() > 0)
    t.ok(curve:memory_estimate() > line:memory_estimate(), "40 points outweigh 2")

    local net = { { 0, 0, 0 }, { 0, 1, 0 }, { 1, 0, 0 }, { 1, 1, 0 } }
    local surface = bs.NurbsSurface.new(net, { 2, 2 }, 1, 1)
    t.eq(bs.NurbsSurface.new(net, { 2, 2 }, 1, 1):checksum(), surface:checksum(), "the same surface")
    t.ok(bs.NurbsSurface.new({ { 0, 0, 0 }, { 0, 1, 0 }, { 1, 0, 0 }, { 1, 1, 0.25 } }, { 2, 2 }, 1, 1):checksum()
      ~= surface:checksum(), "a moved point")
    t.ok(surface:memory_estimate() > 0)
  end)

  t.test("the library says which flavour it is", function()
    local stem = bs.library_path():match("([^/\\]+)$"):gsub("^lib", ""):gsub("%.%w+$", "")
    local want = ({ cadaclysm = "full", cadaclysm_kernel = "kernel" })[stem]
    t.eq(bs.flavour(), want or "kernel")
    if not want then t.eq(bs.features(), "")
    else t.ok(("," .. bs.features() .. ","):find(",kernel,", 1, true), "features " .. bs.features()) end
  end)

  t.test("a call the flavour leaves out raises naming it, and the rest still work", function()
    local solid = bs.Solid.cuboid(1, 2, 3)
    local features = bs.features()
    if features == "" or ("," .. features .. ","):find(",write-breps,", 1, true) then
      t.ok(solid:step_text():find("ISO-10303-21", 1, true), "step text")
    else
      -- Asserted here, not left to main.lua's skip: a stub that did not raise fails. The
      -- failure messages below never quote the flavour's, which would read as a skip.
      local err = tostring(t.raises(function() return solid:step_text() end))
      local want = "step: not in this library's flavour ('" .. bs.flavour() .. "', features " .. features .. ")"
      t.ok(err:sub(1, #want) == want, "step_text raised something other than the flavour's message")
    end
    t.near(solid:mass().volume, 6, 1e-9, "volume")
  end)

  t.test("a flavour without a module half is refused at first use", function()
    -- A fresh process per library, so plain LuaJIT only; `CADACLYSM_FLAVOURS_DIR` names a
    -- directory holding the four flavours (`scripts/build-flavour.py`).
    local dir = os.getenv("CADACLYSM_FLAVOURS_DIR")
    local exe = not love and not lovr and arg and arg[-1]
    if not dir or not exe then
      print("      (not checked: needs plain luajit and CADACLYSM_FLAVOURS_DIR)")
      return
    end
    dir = dir:gsub("\\", "/")
    local wrapper = package.searchpath("cadaclysm_blacksmith", package.path):gsub("\\", "/"):match("^(.*)/[^/]*$")
    local script = t.tmp("flavour_probe.lua")
    local f = assert(io.open(script, "w"))
    f:write("package.path = ", ("%q"):format(wrapper .. "/?.lua;"), " .. package.path\n",
      "local ok, r = pcall(function() return require(arg[1]).flavour() end)\n",
      "io.write(ok and ('OK ' .. r) or ('ERR ' .. tostring(r)))\n")
    f:close()
    local function file(stem)
      if ffi.os == "Windows" then return dir .. "/" .. stem .. ".dll" end
      return dir .. "/lib" .. stem .. (ffi.os == "OSX" and ".dylib" or ".so")
    end
    local function load(module, stem)
      local command
      if ffi.os == "Windows" then
        command = ('"set "CADACLYSM_LIBRARY=%s" && set "CADACLYSM_BLACKSMITH_LIBRARY=" && "%s" "%s" %s 2>&1"')
          :format(file(stem):gsub("/", "\\"), exe, script, module)
      else
        command = ("CADACLYSM_LIBRARY='%s' CADACLYSM_BLACKSMITH_LIBRARY= '%s' '%s' %s 2>&1"):format(file(stem), exe, script, module)
      end
      local pipe = assert(io.popen(command))
      local out = pipe:read("*a")
      pipe:close()
      return out
    end
    t.ok(load("cadaclysm_blacksmith", "cadaclysm_formats"):find("^ERR .*the 'formats' flavour has no kernel"), "the kernel on the formats flavour is not refused")
    t.ok(load("cadaclysm", "cadaclysm_kernel"):find("^ERR .*the 'kernel' flavour has no node API"), "the reader on the kernel flavour is not refused")
    for stem, flavour in pairs({ cadaclysm = "full", cadaclysm_kernel = "kernel" }) do
      local out = load("cadaclysm_blacksmith", stem)
      t.eq(out, "OK " .. flavour, stem)
    end
  end)

  t.test("the library loads, and every entry point resolves", function()
    local path = bs.library_path()
    t.ok(io.open(path, "rb"), "library_path names a file: " .. path)
    t.ok(bs.version():match("^%d+%.%d+%.%d+"), "version " .. bs.version())
    t.ok(bs.build_date():match("^%d%d%d%d%-%d%d%-%d%d$"), "build date " .. bs.build_date())
    local build = bs.build()
    t.ok(build:find('"version":"' .. bs.version() .. '"', 1, true), "build names the version: " .. build)
    t.ok(build:find('"date":"' .. bs.build_date() .. '"', 1, true), "build names the date: " .. build)
    t.ok(build:find('"commit":"', 1, true) and build:find('"branch":"', 1, true), "build names commit and branch: " .. build)
    t.eq(type(bs.license_info()), "string")
    t.ok(bs.license_info() ~= "")
    t.ok(bs.license_notice_count() >= 0)
    t.eq(bs.load(path), bs)
    t.ok(bs.brep_layout_id() ~= "")
    local e = t.raises(function() bs.license("garbage") end)
    t.ok(is_build_error(e), "license refuses with a BuildError")
    if SCHEMA_AP203 then t.eq(bs.default_schema(), SCHEMA_AP203) end
    t.eq(bs.NONE, 0xFFFFFFFF)
    t.eq(bs.UNITS.mm, 1)
  end)

  t.test("a BuildError is a table carrying the library's own text", function()
    local e = t.raises(function() bs.Profile.rect(0, 1) end)
    t.ok(is_build_error(e))
    t.ok(e.message:find("profile_rect: width and height must be positive", 1, true), e.message)
    t.eq(tostring(e), e.message)
  end)

  t.test("profiles and paths build, and a bad one raises the library reason", function()
    t.eq(getmetatable(plate_outline()), bs.Profile)
    t.eq(getmetatable(bs.Profile.polygon({ { 0, 0 }, { 10, 0 }, { 0, 10 } })), bs.Profile)
    local rounded = bs.Profile.path({ 0, 0 }):line_to(10, 0):line_to(10, 8):arc_to(8, 10, { 8, 8 }, true)
      :line_to(0, 10):line_to(0, 0):end_()
    t.eq(getmetatable(rounded), bs.Profile)
    local p = bs.Profile.path({ 0, 0 }):line_to(5, 0)
    p:end_open()
    t.raises(function() p:line_to(1, 1) end, "path: already ended")
    local builder = bs.Profile.path({ 0, 0 }):line_to(10, 0):bezier_to({ 12, 2 }, { 12, 8 }, { 10, 10 })
      :line_to(0, 10):line_to(0, 0)
    local curvy = builder["end"](builder)   -- `end` is a keyword: the method by its name
    t.eq(getmetatable(curvy), bs.Profile)
    t.raises(function() builder:end_() end, "path: already ended")
    t.eq(getmetatable(bs.Profile.circle(3):translate(5, 5)), bs.Profile)
    t.eq(getmetatable(bs.Path({ 0, 0 })), bs.Path, "Path(start) constructs")
    -- A NURBS segment: a quadratic arc-like piece, then closed.
    local nurbs = bs.Profile.path({ 0, 0 }):nurbs_to({ { 5, 5 }, { 10, 0 } }, { 0, 0, 0, 1, 1, 1 }, 2, { 1, 0.7, 1 })
      :line_to(0, 0):end_()
    t.eq(bs.Solid.extrude(nurbs, XY, 1).face_count, 4)
  end)

  t.test("an abandoned Path does not wedge the library, and end/end_open are one-shot", function()
    bs.Profile.path({ 0, 0 }):line_to(1, 1)   -- dropped: only the collector frees it
    local closed = bs.Profile.path({ 0, 0 }):line_to(1, 0):line_to(1, 1):line_to(0, 1):line_to(0, 0):end_()
    t.eq(getmetatable(closed), bs.Profile)
    local open = bs.Profile.path({ 0, 0 }):line_to(5, 0)
    open:end_open()
    t.raises(function() open:end_() end, "path: already ended")
    for _ = 1, 1000 do
      bs.Profile.path({ 0, 0 }):line_to(1, 0):line_to(1, 1):line_to(0, 1):line_to(0, 0):end_()
    end
    collectgarbage()
    collectgarbage()
    t.eq(getmetatable(bs.Profile.rect(1, 1)), bs.Profile)
  end)

  t.test("solids build, transform, combine, mesh, bound and write STEP", function()
    local plate = bs.Solid.extrude(plate_outline(), XY, 6)
    t.eq(plate.face_count, 12)
    t.eq(plate:face_kind(0), "plane")
    local lo, hi = plate.bounds[1], plate.bounds[2]
    t.near(hi[1] - lo[1], 80, 1e-6)
    t.near(hi[3] - lo[3], 6, 1e-6)
    local positions, normals, indices = plate:mesh(0.05)
    t.eq(positions.dtype, "float32")
    t.eq(indices.dtype, "uint32")
    t.eq(positions.shape[2], 3)
    t.eq(normals.shape[1], positions.shape[1])
    t.eq(indices.size % 3, 0)
    t.ok(indices.size > 0)
    local runs = plate:edge_polylines(0.05)
    t.ok(#runs > 0)
    for _, r in ipairs(runs) do
      t.eq(r.shape[2], 3)
      t.eq(r.size % 3, 0)
    end
    for _, s in ipairs({ bs.Solid.cuboid(1, 2, 3), bs.Solid.cylinder(1, 2), bs.Solid.cone(1, 2), bs.Solid.sphere(1),
      bs.Solid.torus(3, 1), bs.Solid.wedge(2, 2, 2, 1), bs.Solid.pyramid(4, 1, 2) }) do
      t.ok(s.face_count > 0)
      s:close()
    end
    t.ok(is_build_error(t.raises(function() bs.Solid.cuboid(-1, 1, 1) end)))
    local pin = bs.Solid.cylinder(4, 10):translate(0, 0, 6):rotate({ { 0, 0, 0 }, { 0, 0, 1 } }, 0.1):place(XY):mirror(XY)
    t.ok(pin.face_count > 0)
    local phases = {}
    local part = plate:join(bs.Solid.cuboid(6, 6, 20):translate(30, 10, -5), 0.05,
      function(phase, done, total) phases[#phases + 1] = { phase, done, total } end)
    t.ok(part.face_count > plate.face_count)
    t.ok(#phases > 0 and type(phases[1][1]) == "string" and type(phases[1][2]) == "number")
    t.ok(plate:join(bs.Solid.cylinder(3, 20):translate(30, 10, -5), 0.05).face_count > plate.face_count)
    t.ok(plate:cut(bs.Solid.cylinder(3, 20):translate(30, 10, -5)).face_count > 0)
    t.ok(plate:common(bs.Solid.cuboid(20, 20, 20)).face_count > 0)
    local text = part:step_text(SCHEMA_AP203, "mm")
    t.ok(text:match("^ISO%-10303%-21;"), "STEP text")
    t.raises(function() part:step_text(SCHEMA_AP203, "furlong") end, "unit must be one of")
    local stp = t.tmp("part.stp")
    part:step(stp, SCHEMA_AP203)
    local f = assert(io.open(stp, "rb"))
    t.ok(f:read("*a"):match("^ISO%-10303%-21;"))
    f:close()
    local two = t.tmp("two.stp")
    -- The mirrored pin sits on a left-handed frame; the writer bakes the mirror into
    -- the geometry instead of refusing it (faec26ef), so it writes like the upright one.
    bs.write_step(two, { plate, pin }, SCHEMA_AP203)
    f = assert(io.open(two, "rb"))
    t.ok(f:read("*a"):match("^ISO%-10303%-21;"), "a mirrored solid writes STEP")
    f:close()
    local upright = bs.Solid.cylinder(4, 10):translate(0, 0, 6):rotate({ { 0, 0, 0 }, { 0, 0, 1 } }, 0.1):place(XY)
    bs.write_step(two, { plate, upright }, SCHEMA_AP203)
    f = assert(io.open(two, "rb"))
    t.ok(#f:read("*a") > 0)
    f:close()
    -- SAT, the same two ways; the file is the library's own writing.
    local sat = plate:sat_text("mm")
    t.ok(sat:match("^400 0 1 0"), "SAT text")
    t.ok(sat:find(" cone%-surface %$%-1 "), "the bore is written exactly")
    t.raises(function() plate:sat_text("furlong") end, "unit must be one of")
    local sat_path = t.tmp("plate.sat")
    plate:sat(sat_path)
    f = assert(io.open(sat_path, "rb"))
    t.ok(f:read("*a"):match("^400 0 1 0"), "a SAT file is written")
    f:close()
    local two_sat = t.tmp("two.sat")
    bs.write_sat(two_sat, { plate, upright }, "in")
    f = assert(io.open(two_sat, "rb"))
    t.ok(f:read("*a"):find("\n25.4 1e%-06 1e%-10", 1), "the unit line")
    f:close()
    t.raises(function() plate:sat(t.tmp("no/such/dir/plate.sat")) end, "sat: ")
    part:close()
    t.raises(function() return part.face_count end, "solid: closed")
    part:close()   -- idempotent
  end)

  t.test("a .3dm is written as bytes and as a file, and reads back to its faces and volume", function()
    local box = bs.Solid.cuboid(10, 20, 30):named("brick"):coloured("#ff0000")
    local data = box:rhino3dm_bytes()
    t.eq(type(data), "string")
    t.eq(data:sub(1, 24), "3D Geometry File Format ")
    t.eq(bs.rhino3dm_bytes({ box, bs.Solid.sphere(3) }, "in"):sub(1, 24), "3D Geometry File Format ")
    t.raises(function() box:rhino3dm_bytes("furlong") end, "unit must be one of")
    t.raises(function() bs.rhino3dm_bytes({}) end, "3dm_bytes: no solids")
    local out = t.tmp("brick.3dm")
    box:write_3dm(out)
    local f = assert(io.open(out, "rb"))
    t.eq(f:read("*a"), data, "the file is the bytes")
    f:close()
    local back = bs.Solid.open_all(out)
    t.eq(#back, 1)
    t.eq(back[1].face_count, 6)
    t.ok(math.abs(back[1]:mass().volume - 6000) <= 6e-6, "the volume reads back")
    local two = t.tmp("two.3dm")
    bs.write_3dm(two, { box, bs.Solid.cylinder(4, 10):translate(40, 0, 0) }, "m")
    local faces = {}
    for _, s in ipairs(bs.Solid.open_all(two)) do faces[#faces + 1] = s.face_count end
    t.eq(table.concat(faces, ","), "6,3")
    t.raises(function() box:write_3dm(t.tmp("no/such/dir/nowhere.3dm")) end, "3dm: ")

    local bolt = bs.Solid.cuboid(1, 1, 1):named("bolt")
    local arm = bs.Assembly("arm")
    arm:place(bolt, XY)
    arm:place(bolt, { 2, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    local rig = bs.Assembly("rig")
    rig:place(arm, XY)
    rig:place(bolt, { 10, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    t.eq(rig:rhino3dm_bytes():sub(1, 24), "3D Geometry File Format ")
    local rig_path = t.tmp("rig.3dm")
    rig:write_3dm(rig_path)
    local placed = bs.Solid.open_all(rig_path)
    t.eq(#placed, 3, "one solid per placement: the arm's two bolts and the rig's own")
    local lows = {}
    for _, s in ipairs(placed) do
      t.eq(s.face_count, 6)
      lows[#lows + 1] = s.bounds[1][1]
    end
    table.sort(lows)
    t.ok(math.abs(lows[2] - lows[1] - 2) < 1e-6 and math.abs(lows[3] - lows[1] - 10) < 1e-6, "placed where the rig places them")
    rig:place(bs.Assembly("empty"), XY)
    t.raises(function() rig:rhino3dm_bytes() end, "assembly_3dm_bytes: assembly 'empty' places nothing")
    t.raises(function() rig:write_3dm(t.tmp("never.3dm")) end, "assembly 'empty' places nothing")
  end)
  t.test("scaled multiplies every length", function()
    local big = bs.Solid.cuboid(1, 2, 3):scale(2)
    local b = big:bounds_at(0.05)
    t.ok(math.abs(b[2][1] - b[1][1] - 2) < 1e-9 and math.abs(b[2][3] - b[1][3] - 6) < 1e-9, "scaled bounds")
    local e = t.raises(function() return big:scale(0) end, "scaled:")
    t.ok(is_build_error(e))
    big:close()
  end)

  -- ---- transforms: Transform, Quaternion, Solid:transform / convert_to_nurbs, profile maps ----

  local function F(x, y, z) return bs.Frame.xy({ x, y, z }) end

  local function near3(actual, expected, tolerance, message)
    t.ok(type(actual) == "table" and #actual == #expected, (message or "") .. ": wrong shape")
    for i = 1, #expected do
      if math.abs(actual[i] - expected[i]) > (tolerance or 1e-12) then
        error(("%s: expected {%s}, got {%s}"):format(message or "near3", table.concat(expected, ", "),
          table.concat(actual, ", ")), 2)
      end
    end
  end

  local function det3(m)
    local r = m.rows
    return r[1] * (r[6] * r[11] - r[7] * r[10]) - r[2] * (r[5] * r[11] - r[7] * r[9])
      + r[3] * (r[5] * r[10] - r[6] * r[9])
  end

  t.test("a transform is sixteen numbers row-major and composes right to left", function()
    local T = bs.Transform
    local tr = T.translation({ 1, 2, 3 })
    t.ok(same(tr.rows, { 1, 0, 0, 1, 0, 1, 0, 2, 0, 0, 1, 3, 0, 0, 0, 1 }), "translation rows")
    t.eq(tr[4], 1, "a transform indexes as its sixteen numbers")
    local s = T.scale({ 0, 0, 0 }, 2)
    near3(tr:compose(s):point({ 1, 1, 1 }), { 3, 4, 5 }, 1e-12, "t after s, by compose")
    near3(s:compose(tr):point({ 1, 1, 1 }), { 4, 6, 8 }, 1e-12, "s after t, by compose")
    near3((tr * s):point({ 1, 1, 1 }), { 3, 4, 5 }, 1e-12, "t after s, by *")
    near3((s * tr):point({ 1, 1, 1 }), { 4, 6, 8 }, 1e-12, "s after t, by *")
    near3(((tr * s):inverse() * (tr * s)):point({ 3, -4, 5 }), { 3, -4, 5 }, 1e-12, "inverse undoes")
    t.ok(T.from_rows(tr.rows) == tr, "from_rows(t.rows) == t")
    t.ok(T() == T.identity(), "Transform() is the identity")
    local r = tr.rows
    t.ok(T({ { r[1], r[2], r[3], r[4] }, { r[5], r[6], r[7], r[8] }, { r[9], r[10], r[11], r[12] },
      { r[13], r[14], r[15], r[16] } }) == tr, "four rows of four")
    t.ok(not (tr == T.identity()), "different maps are not equal")
    local e = t.raises(function() T({ 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1 }) end,
      "^Transform: the bottom row must be 0 0 0 1 %(a projective map is not affine%)")
    t.ok(is_build_error(e))
    t.raises(function() T({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14 }) end,
      "^Transform: a matrix is 16 numbers, got 15")
    t.raises(function() T({ 1, 0, 0, 1 }) end, "^Transform: a matrix is 16 numbers, got 4")
    t.raises(function() T({ 1, 0, 0, 0 / 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 }) end, "^Transform: not finite")
    e = t.raises(function() T.scale_xyz(XY, 1, 1, 0):inverse() end, "^transform_inverse: the map is singular")
    t.ok(is_build_error(e))
  end)

  t.test("the transform constructors match their closed forms", function()
    local T, Fxy = bs.Transform, bs.Frame.xy()
    near3(T.rotation({ 1, 0, 0 }, { 0, 0, 1 }, pi / 2):point({ 2, 0, 0 }), { 1, 1, 0 }, 1e-12, "rotation")
    near3(T.mirror(F(0, 0, 5)):point({ 1, 2, 3 }), { 1, 2, 7 }, 1e-12, "mirror")
    near3(T.scale_xyz(Fxy, 2, 3, 4):point({ 1, 1, 1 }), { 2, 3, 4 }, 1e-12, "scale_xyz")
    near3(T.scale({ 1, 2, 3 }, 2):point({ 2, 2, 3 }), { 3, 2, 3 }, 1e-12, "scale")
    near3(T.scale({ 1, 2, 3 }, 2):point({ 1, 2, 3 }), { 1, 2, 3 }, 1e-12, "scale fixes its centre")
    near3(T.shear(Fxy, { 5, 0, 0 }, 0.5):point({ 0, 0, 2 }), { 1, 0, 2 }, 1e-12, "shear")
    near3(T.planar_projection(Fxy):point({ 1, 2, 3 }), { 1, 2, 0 }, 1e-12, "planar_projection")
    near3(T.project_along(Fxy, { 1, 0, 1 }):point({ 0, 0, 2 }), { -2, 0, 0 }, 1e-12, "project_along")
    near3(T.plane_to_plane(Fxy, F(1, 2, 3)):point({ 0, 0, 0 }), { 1, 2, 3 }, 1e-12, "plane_to_plane")
    near3(T.change_basis(F(1, 2, 3), Fxy):point({ 0, 0, 0 }), { 1, 2, 3 }, 1e-12, "change_basis")
    local e = t.raises(function() T.shear(Fxy, { 0, 0, 1 }, 0.5) end,
      "^transform_shear: the shear direction must lie in the plane")
    t.ok(is_build_error(e))
    -- The raw twelve numbers: Frame.new would square this one up (or refuse it) first.
    t.raises(function() T.mirror({ 0, 0, 0, 1, 1e-3, 0, 0, 1, 0, 0, 0, 1 }) end,
      "^transform_mirror: the frame is not right%-handed and orthonormal")
  end)

  t.test("maps are told and split", function()
    local T, Fxy = bs.Transform, bs.Frame.xy()
    local turn = T.rotation({ 1, 2, 3 }, { 1, 1, 0 }, 0.7)
    t.ok(turn:is_rigid(), "a turn is rigid")
    t.near(turn:is_similarity(), 1, 1e-9, "a turn's k")
    local big = T.scale({ 0, 0, 0 }, 2.5) * turn
    t.ok(not big:is_rigid(), "a scaled turn is not rigid")
    t.near(big:is_similarity(), 2.5, 1e-9, "a scaled turn's k")
    local split = big:decompose_similarity()
    t.near(split.k, 2.5, 1e-9)
    t.ok(split.orthogonal:is_rigid())
    split = T.scale({ 1, 2, 3 }, 2):decompose_similarity()
    near3(split.translation, { -1, -2, -3 }, 1e-12, "a scale's translation")
    t.near(split.k, 2, 1e-12)
    t.ok(split.orthogonal == T.identity(), "a scale's orthogonal part is the identity")
    local rigid = turn:decompose_rigid()
    local r = turn.rows
    near3(rigid.translation, { r[4], r[8], r[12] }, 1e-12, "a turn's translation")
    t.ok(rigid.orthogonal:is_rigid())
    local stretch = T.scale_xyz(Fxy, 1, 2, 3)
    t.eq(stretch:is_similarity(), nil)
    t.eq(stretch:decompose_rigid(), nil)
    t.eq(stretch:decompose_similarity(), nil)
    local affine = (T.mirror(Fxy) * stretch):decompose_affine()
    near3(affine.stretch, { 3, 2, 1 }, 1e-9, "stretch, largest first")
    t.ok(affine.rotation:is_rigid() and affine.axes:is_rigid())
    t.near(det3(affine.rotation), -1, 1e-9, "rotation carries the mirror")
    t.near(det3(affine.axes), 1, 1e-9, "axes are a proper rotation")
    t.eq(T.planar_projection(Fxy):decompose_affine(), nil)
    local e = t.raises(function() turn:is_rigid(-1) end,
      "^transform_is_rigid: the tolerance must be finite and not negative")
    t.ok(is_build_error(e))
    t.raises(function() turn:is_similarity(-1) end,
      "^transform_is_similarity: the tolerance must be finite and not negative")
  end)

  t.test("a quaternion turns as its transform does", function()
    local Q, T = bs.Quaternion, bs.Transform
    local q = Q.from_axis_angle({ 0, 0, 2 }, pi / 2)
    near3(q:values(), { math.cos(pi / 4), 0, 0, math.sin(pi / 4) }, 1e-12, "from_axis_angle")
    t.near(q.angle, pi / 2, 1e-12)
    near3(q.axis, { 0, 0, 1 }, 1e-12, "axis")
    near3(q:to_transform({ 1, 0, 0 }):point({ 2, 0, 0 }), { 1, 1, 0 }, 1e-12, "about a centre")
    near3(Q(2 * q.w, 2 * q.x, 2 * q.y, 2 * q.z):to_transform():point({ 1, 0, 0 }), { 0, 1, 0 }, 1e-12, "normalised")
    near3(Q.from_transform(q:to_transform()):values(), q:values(), 1e-12, "from_transform")
    t.near(Q.slerp(Q(), q, 0.25).angle, pi / 8, 1e-12, "slerp")
    near3((q * q:conjugate()):values(), { 1, 0, 0, 0 }, 1e-12, "q times its conjugate")
    t.ok(Q(0, 0, 0, 2):normalize() == Q(0, 0, 0, 1), "normalized")
    t.ok(same((Q(1, 2, 3, 4) * Q(5, 6, 7, 8)):values(), { -60, 12, 30, 24 }), "the product, exactly")
    local a = Q.from_axis_angle({ 1, 2, 3 }, 0.7)
    local b = Q.from_axis_angle({ -2, 1, 0.5 }, 1.9)
    t.ok(all_near((a * b):to_transform().rows, (a:to_transform() * b:to_transform()).rows, 1e-12),
      "a * b turns as a's transform after b's")
    near3((Q.from_axis_angle({ 1, 0, 0 }, pi / 2) * Q.from_axis_angle({ 0, 1, 0 }, pi / 2)):values(),
      { 0.5, 0.5, 0.5, 0.5 }, 1e-12, "the product's signs")
    local e = t.raises(function() Q(0, 0, 0, 0):to_transform() end, "^quaternion_to_transform: the quaternion is zero")
    t.ok(is_build_error(e))
    t.raises(function() Q.from_transform(T.mirror(bs.Frame.xy())) end, "^quaternion_from_transform: ")
    t.raises(function() Q(0 / 0, 0, 0, 0) end, "^Quaternion: not finite")
  end)

  t.test("a quaternion far from unit length normalises like the ABI", function()
    local Q = bs.Quaternion
    local h = math.sqrt(0.5)
    for _, k in ipairs({ 1e200, 1e-170 }) do
      t.ok(Q(k, 0, 0, 0):normalize() == Q(1, 0, 0, 0), "(k, 0, 0, 0) at " .. k)
      t.ok(Q(0, 0, 0, -k):normalize() == Q(0, 0, 0, -1), "(0, 0, 0, -k) at " .. k)
      near3(Q(k, k, 0, 0):normalize():values(), { h, h, 0, 0 }, 1e-12, "(k, k, 0, 0) at " .. k)
      local length = Q(k, k, 0, 0).length
      t.ok(math.abs(length - k * math.sqrt(2)) <= 1e-15 * k * math.sqrt(2), "length at " .. k .. ": " .. length)
      t.near(Q(k, k, 0, 0).angle, pi / 2, 1e-12, "angle at " .. k)
      near3(Q(0, k, k, 0).axis, { h, h, 0 }, 1e-12, "axis at " .. k)
    end
    t.eq(Q().axis, nil, "the identity has no axis")
    t.raises(function() Q(0, 0, 0, 0):normalize() end, "^Quaternion.normalized: the quaternion is zero")
  end)

  t.test("a solid takes any affine map", function()
    local T, Fxy = bs.Transform, bs.Frame.xy()
    local box = bs.Solid.cuboid(1, 2, 3)
    t.eq(box.inexact_trims, 0, "a solid no map made has lost nothing")
    local stretched = box:transform(T.scale_xyz(Fxy, 2, 3, 0.5))
    local b = stretched:bounds_at(0.05)
    near3({ b[2][1] - b[1][1], b[2][2] - b[1][2], b[2][3] - b[1][3] }, { 2, 6, 1.5 }, 1e-9, "stretched extents")
    t.eq(stretched.inexact_trims, 0)
    local moved = box:transform(T.translation({ 1, 0, 0 }).rows)
    t.eq(moved.inexact_trims, 0, "sixteen numbers do too")
    t.near(moved:bounds_at(0.05)[1][1], box:bounds_at(0.05)[1][1] + 1, 1e-9, "sixteen numbers move it")
    local sheared = bs.Solid.cylinder(1, 2):transform(T.shear(Fxy, { 1, 0, 0 }, 0.5))
    local volume = sheared:mass(1e-7).volume
    t.ok(math.abs(volume - 2 * pi) <= 1e-6 * 2 * pi, "sheared volume " .. volume)
    t.ok(#count_faces(sheared, "nurbs") > 0, "a shear turns the cylinder into a NURBS")
    local e = t.raises(function() box:transform(T.scale_xyz(Fxy, 1, 1, 0)) end,
      "^solid_transform: a singular map flattens the solid")
    t.ok(is_build_error(e))
  end)

  t.test("a mapped solid keeps its colours and name", function()
    local can = bs.Solid.cylinder(1, 2):coloured("#808080"):named("can")
    local side = count_faces(can, "cylinder")[1]
    can = can:coloured({ 0.2, 0.4, 1.0 }, side)
    local shear = bs.Transform.shear(bs.Frame.xy(), { 1, 0, 0 }, 0.5)
    for _, out in ipairs({ can:transform(shear), can:convert_to_nurbs() }) do
      t.eq(out.face_count, can.face_count)
      t.ok(same(out:face_colour(side), { 0.2, 0.4, 1.0 }), "the side keeps its colour")
      for i = 0, out.face_count - 1 do
        if i ~= side then t.ok(same(out:face_colour(i), can.colour), "face " .. i .. " keeps the solid's colour") end
      end
      t.eq(out.name, "can")
    end
  end)

  t.test("a solid converts to NURBS at each level", function()
    local can = bs.Solid.cylinder(1, 2)
    local every = can:convert_to_nurbs()
    t.eq(#count_faces(every, "nurbs"), every.face_count, "every face a NURBS")
    t.eq(every.inexact_trims, 0)
    local analytic = can:convert_to_nurbs("analytic")
    t.ok(#count_faces(analytic, "plane") > 0 and #count_faces(analytic, "nurbs") > 0, "analytic keeps the planes")
    local e = t.raises(function() can:convert_to_nurbs("some") end,
      "^convert_to_nurbs: level 'some' is not \"procedural\", \"analytic\" or \"all\"")
    t.ok(is_build_error(e))
  end)

  -- ---- shape customisation (OCCT's ShapeCustom, ShapeProcess, PurgeLocations, XCAFDoc_Editor) ----

  -- `process` hands back its report as JSON text (this module reads no JSON): a small
  -- decoder for the checks.
  local function decode_json(text)
    local i = 1
    local function ws() i = text:find("[^ \t\r\n]", i) or #text + 1 end
    local value
    local function str()
      local out, j = {}, i + 1
      while true do
        local c = text:sub(j, j)
        if c == '"' then break end
        if c == "\\" then
          local e = text:sub(j + 1, j + 1)
          out[#out + 1] = ({ n = "\n", t = "\t", r = "\r", b = "\b", f = "\f" })[e] or e
          j = j + 2
        else
          out[#out + 1] = c
          j = j + 1
        end
      end
      i = j + 1
      return table.concat(out)
    end
    function value()
      ws()
      local c = text:sub(i, i)
      if c == "{" then
        local o = {}
        i = i + 1
        ws()
        if text:sub(i, i) == "}" then i = i + 1 return o end
        while true do
          ws()
          local k = str()
          ws()
          i = i + 1 -- ':'
          o[k] = value()
          ws()
          local d = text:sub(i, i)
          i = i + 1
          if d == "}" then return o end
        end
      elseif c == "[" then
        local a = {}
        i = i + 1
        ws()
        if text:sub(i, i) == "]" then i = i + 1 return a end
        while true do
          a[#a + 1] = value()
          ws()
          local d = text:sub(i, i)
          i = i + 1
          if d == "]" then return a end
        end
      elseif c == '"' then
        return str()
      elseif text:sub(i, i + 3) == "true" then i = i + 4 return true
      elseif text:sub(i, i + 4) == "false" then i = i + 5 return false
      elseif text:sub(i, i + 3) == "null" then i = i + 4 return nil
      end
      local s, e = text:find("^-?[%d.eE+-]+", i)
      i = e + 1
      return tonumber(text:sub(s, e))
    end
    return value()
  end

  local function box_near(solid, lo, hi, tolerance, message)
    local b = solid.bounds
    t.ok(all_near(b[1], lo, tolerance) and all_near(b[2], hi, tolerance),
      ("%s: bounds {%s} {%s}"):format(message, table.concat(b[1], ", "), table.concat(b[2], ", ")))
  end

  t.test("a sphere as NURBS restricted to C1", function()
    local ball = bs.Solid.sphere(3):convert_to_nurbs("all")
    local out, r = ball:restrict_bsplines(3, 64, 1, 1e-3)
    t.ok(r.surfaces >= 1, "surfaces " .. r.surfaces)
    t.eq(r.refused, 0, "refused")
    t.ok(r.max_deviation > 0 and r.max_deviation <= 1e-3, "max_deviation " .. r.max_deviation)
    t.eq(r.tolerance, 1e-3, "tolerance")
    -- The box, not the volume: the integrator is slow on a refit of 32 spans each way.
    box_near(out, { -3, -3, -3 }, { 3, 3, 3 }, 2e-3, "restricted")
    local _, again = out:restrict_bsplines(3, 64, 1, 1e-3)
    t.eq(again.surfaces, 0) t.eq(again.curves, 0) t.eq(again.refused, 0)
    local e = t.raises(function() ball:restrict_bsplines(2, nil, 2) end,
      "^restrict_bsplines: the degree cap must be higher")
    t.ok(is_build_error(e))
  end)

  t.test("quadrics spun and recognized back", function()
    local c = bs.Solid.cylinder(2, 5)
    t.eq(c.converted, 0, "a solid no conversion made converted nothing")
    local spun = c:convert_to_revolution()
    t.eq(spun.converted, 1)
    t.eq(#count_faces(spun, "revolution"), 1)
    t.near(spun:mass().volume, c:mass().volume, 1e-6, "volume")
    local back, text = spun:process('[{"op": "recognize", "tolerance": 1e-4, "name": "elementary"}]')
    t.eq(type(text), "string", "the report is JSON text")
    local report = decode_json(text)
    t.eq(#report, 1)
    t.eq(report[1].op, "recognize") t.eq(report[1].name, "elementary") t.eq(report[1].changed, 1)
    t.eq(#count_faces(back, "cylinder"), 1)
  end)

  t.test("a pipeline runs in order and refuses by step", function()
    local box = bs.Solid.cuboid(2, 2, 2)
    local out, text = box:process('{"name": "export", "steps": [{"op": "heal"}, {"op": "convert_to_nurbs", "level": "all"},'
      .. ' {"op": "restrict_bsplines", "max_degree": 3, "continuity": 1}]}')
    local report = decode_json(text)
    t.eq(#report, 3)
    t.eq(report[1].op, "heal") t.eq(report[2].op, "convert_to_nurbs") t.eq(report[3].op, "restrict_bsplines")
    t.eq(report[2].changed, 6) t.eq(report[1].changed, 0)
    t.eq(out.face_count, 6)
    box_near(out, { -1, -1, -1 }, { 1, 1, 1 }, 1e-6, "processed")
    local e = t.raises(function() box:process('[{"op": "heal"}, {"op": "melt"}]') end, "^process: step 1: no operator `melt`")
    t.ok(is_build_error(e))
    t.raises(function() box:process('[{"op": "heal", "size": 1}]') end, "^process: step 0: `heal` has no parameter `size`")
  end)

  t.test("a scaled placement purged", function()
    local box = bs.Solid.cuboid(1, 2, 3)
    local baked, rigid = box:purge_placement({ 2, 0, 0, 1, 0, -1, 0, 1, 0, 0, 1, 1, 0, 0, 0, 1 })
    t.eq(baked.inexact_trims, 0)
    local r = rigid.rows
    local det = r[1] * (r[6] * r[11] - r[7] * r[10]) - r[2] * (r[5] * r[11] - r[7] * r[9])
      + r[3] * (r[5] * r[10] - r[6] * r[9])
    t.ok(rigid:is_rigid(), "the rest is rigid")
    t.near(det, 1, 1e-9, "a proper rotation")
    t.near(baked:transform(rigid):mass().volume, 12, 1e-9, "volume")
    local _, rest = box:purge_placement(bs.Transform.translation({ 1, 2, 3 }))
    t.ok(all_near(rest.rows, { 1, 0, 0, 1, 0, 1, 0, 2, 0, 0, 1, 3, 0, 0, 0, 1 }, 1e-12), "a translation is its own rest")
    local e = t.raises(function() box:purge_placement({ 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1 }) end,
      "^purge_placement: ")
    t.ok(is_build_error(e))
  end)

  t.test("an assembly expands compounds and rescales", function()
    local one = bs.Solid.cuboid(1, 1, 1)
    local two = one:join(one:translate(5, 0, 0))
    local asm = bs.Assembly.new("top")
    asm:place(two, { 10, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, "pair")
    asm:place(one, XY, "one")
    t.eq(asm:expand("one"), 0)
    t.eq(asm:expand(), 1)
    t.ok(same(asm:parts(), { "pair/pair 1", "pair/pair 2", "one" }), table.concat(asm:parts(), ", "))
    t.eq(asm:expand(), 0)
    local e = t.raises(function() asm:expand("nope") end, "^expand: assembly 'top' has no placement named 'nope'")
    t.ok(is_build_error(e))
    asm:rescale(10)
    -- No part_placements here: the placements' x origins as the reader reads them back, in
    -- its own order (sorted: the two expanded parts at 100, the plain cube at 0).
    local scene = asm:to_scene()
    local xs = {}
    for _, p in ipairs(scene.placements) do xs[#xs + 1] = p.transform[1][4] end
    scene:close()
    table.sort(xs)
    t.ok(all_near(xs, { 0, 100, 100 }, 1e-9), "x origins " .. table.concat(xs, ", "))
    t.raises(function() asm:rescale(0) end, "^rescale: the factor must be positive")
  end)

  t.test("a profile turns, scales, mirrors and maps", function()
    local rect = bs.Profile.rect(80, 40)
    -- Spans and centres of the outline: a planar face's mesh keeps a straight-sided
    -- outline's corners exactly.
    local function box2(p)
      local b = bs.Solid.face(p, XY):bounds_at(0.01)
      return b[2][1] - b[1][1], b[2][2] - b[1][2], (b[2][1] + b[1][1]) / 2, (b[2][2] + b[1][2]) / 2
    end
    local sx, sy = box2(rect:rotate({ 0, 0 }, pi / 2))
    t.near(sx, 40, 1e-3) t.near(sy, 80, 1e-3)
    sx, sy = box2(rect:scale({ 0, 0 }, 0.5, 2))
    t.near(sx, 40, 1e-3) t.near(sy, 80, 1e-3)
    local _, _, rx, ry = box2(rect)
    local _, _, cx, cy = box2(rect:rotate({ 10, 20 }, pi / 2))
    t.near(cx, 10 - (ry - 20), 1e-3, "turned centre x") t.near(cy, 20 + (rx - 10), 1e-3, "turned centre y")
    _, _, cx, cy = box2(rect:scale({ 10, 0 }, 0.5, 2))
    t.near(cx, 10 + 0.5 * (rx - 10), 1e-3, "scaled centre x") t.near(cy, 2 * ry, 1e-3, "scaled centre y")
    _, _, cx = box2(rect:mirror({ 100, 0 }, { 0, 1 }))
    t.near(cx, 200, 1e-3, "mirrored centre x")
    sx = box2(rect:transform2d({ 1, 0.5, 0, 0, 1, 0 }))
    t.near(sx, 100, 1e-3, "sheared x span")
    local e = t.raises(function() rect:transform2d({ 1, 2, 0, 2, 4, 0 }) end, "^profile_transform2d: the 2D map is singular")
    t.ok(is_build_error(e))
  end)

  t.test("svg: solid text, a file, several solids' groups, up defaults to z, fov=3.5 rad refused", function()
    local plate = bs.Solid.extrude(plate_outline(), XY, 6)
    local text = plate:svg_text()
    t.ok(text:sub(1, 4) == "<svg", text:sub(1, 40))
    t.ok(text:find("<path", 1, true), "no <path in the solid's svg text")

    local path = t.tmp("plate.svg")
    plate:svg(path)
    local f = assert(io.open(path, "rb"))
    t.eq(f:read("*a"):sub(1, 4), "<svg")
    f:close()

    -- No scene over the kernel: up left out is z, not a scene's convention, so an
    -- explicit y-up still reads differently from the default.
    local z_up, y_up = plate:svg_text({ up = "z" }), plate:svg_text({ up = "y" })
    t.ok(z_up ~= y_up, "z-up and y-up read the same")

    -- Several solids, each its own group -- three, not two: the drawing carries each body's
    -- outline by default, so the curved plate adds a `-silhouettes` group; a cuboid adds none.
    local both = bs.write_svg_text({ plate, bs.Solid.cuboid(1, 1, 1) })
    local _, groups = both:gsub('<g id="', "")
    t.eq(groups, 3)
    local _, outlines = both:gsub('<g id="[^"]*%-silhouettes"', "")
    t.eq(outlines, 1)

    t.raises(function() plate:svg_text({ fov = 3.5 }) end, "fov")
    t.raises(function() plate:svg(t.tmp("no/such/dir/plate.svg"), { fov = 3.5 }) end, "fov")
  end)

  t.test("svg: a profile's own plane, top by default, and a drawing of both kinds", function()
    local outline = plate_outline()
    local top_text = outline:svg_text()
    t.ok(top_text:sub(1, 4) == "<svg", top_text:sub(1, 40))
    t.ok(top_text:find("<path", 1, true), "no <path in the profile's svg text")

    local path = t.tmp("outline.svg")
    outline:svg(path)
    local f = assert(io.open(path, "rb"))
    t.eq(f:read("*a"):sub(1, 4), "<svg")
    f:close()

    -- Pinned against an explicit iso call, not just checked non-empty -- a silently-iso
    -- default would make this equal and the assertion below would fail.
    local iso_text = outline:svg_text({ view = "iso" })
    t.ok(top_text ~= iso_text, "profile svg_text did not default to the top view")

    -- The widened writer: any mix of solids and profiles, each its own group id --
    -- a solids-only call (the test above) still reads exactly as it always did.
    local plate = bs.Solid.extrude(plate_outline(), XY, 6)
    local mixed = bs.write_svg_text({ plate, outline })
    t.ok(mixed:find("<path", 1, true), "no <path in the mixed drawing")
    t.ok(mixed:find('id="solid-0"', 1, true), "no solid-0 group in the mixed drawing")
    t.ok(mixed:find('id="profile-0"', 1, true), "no profile-0 group in the mixed drawing")

    local mixed_path = t.tmp("mixed.svg")
    bs.write_svg(mixed_path, { plate, outline })
    local mf = assert(io.open(mixed_path, "rb"))
    t.eq(mf:read("*a"):sub(1, 4), "<svg")
    mf:close()

    t.raises(function() bs.write_svg_text({ plate, 5 }) end, "svg: only solids and profiles can be drawn")
    plate:close()
  end)

  t.test("step_text resolves schema as none, a built-in name, a path or text", function()
    local solid = bs.Solid.cuboid(1, 2, 3)
    t.ok(solid:step_text():find("CONFIG_CONTROL_DESIGN", 1, true), "no schema is the built-in AP203")
    t.ok(solid:step_text("AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF"):match("^ISO%-10303%-21;"))
    t.raises(function() solid:step_text("NO_SUCH_SCHEMA") end, "no built%-in schema named")
    if SCHEMA_AP203 then t.ok(solid:step_text(SCHEMA_AP203):match("^ISO%-10303%-21;")) end
    -- A long one-line string names no file: it is sent as EXPRESS text, which parses and
    -- is then refused for lacking an entity the writer needs.
    local schema = "SCHEMA x; ENTITY a; s : STRING; END_ENTITY; END_SCHEMA; -- " .. ("x"):rep(300)
    local e = t.raises(function() solid:step_text(schema) end, "^step: the schema has no entity ")
    t.ok(is_build_error(e))
    t.eq(bs.write_step_text({ solid }), solid:step_text())
    solid:close()
  end)

  -- ---- identity: Python's TestIdentity, trimmed to the marshalling ----

  -- A 10-cube centred on the origin and a pin through it (radius 2, along z, z -10..10),
  -- both tracked.
  local function block_and_pin()
    return bs.Solid.cuboid(10, 10, 10):track(), bs.Solid.cylinder(2, 20):translate(0, 0, -10):track()
  end

  -- Face `f`'s outward normal's z, off its reference.
  local function nz(solid, f) return solid:face_ref(f)[7] end

  -- Nested tables compared by value.
  local function deq(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    if #a ~= #b then return false end
    for k, v in pairs(a) do
      if not deq(v, b[k]) then return false end
    end
    for k in pairs(b) do
      if a[k] == nil then return false end
    end
    return true
  end

  local function show(v)
    if type(v) ~= "table" then return tostring(v) end
    local parts = {}
    for i = 1, #v do parts[i] = show(v[i]) end
    return "{" .. table.concat(parts, ", ") .. "}"
  end

  local function deq_ok(actual, expected, message)
    t.ok(deq(actual, expected), (message and (message .. ": ") or "") .. "expected " .. show(expected) .. ", got " .. show(actual))
  end

  t.test("tracking numbers faces and edges, and an untracked solid has no ids", function()
    local plain = bs.Solid.cuboid(1, 2, 3)
    t.eq(plain.is_tracked, false)
    t.eq(plain:face_id(0), nil)
    t.eq(plain:edge_id(0), nil)
    deq_ok(plain:face_origins(0), {})
    local tr = plain:track()
    t.eq(tr.is_tracked, true)
    t.eq(tr:track():face_id(5), 6)
    local faces, edges = {}, {}
    for f = 0, 5 do faces[#faces + 1] = tr:face_id(f) end
    for e = 0, 11 do edges[#edges + 1] = tr:edge_id(e) end
    deq_ok(faces, { 1, 2, 3, 4, 5, 6 })
    deq_ok(edges, { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 })
    t.eq(type(tr:face_id(0)), "number", "ids are Lua numbers")
    t.eq(tr:face_with_id(4), 3)
    t.eq(tr:face_with_id(7), nil)
    t.eq(tr:face_with_id(0), nil)
    t.eq(tr:edge_with_id(12), 11)
    t.eq(tr:edge_with_id(13), nil)
    deq_ok(tr:face_origins(2), { { 0, 3 } })
    deq_ok(tr:edge_origins(11), { { 0, 12 } })
    t.raises(function() tr:face_id(6) end, "^face_id: face 6 of 6$")
    t.raises(function() tr:face_origins(6) end, "^face_origin_count: face 6 of 6$")
    t.raises(function() tr:edge_id(12) end, "^edge_id: edge 12 of 12$")
  end)

  t.test("a cut's origins and history", function()
    local block, pin = block_and_pin()
    local wall
    local caps = {}
    for f = 0, pin.face_count - 1 do
      if pin:face_kind(f) == "cylinder" then wall = f end
    end
    local wall_id = pin:face_id(wall)
    for f = 0, pin.face_count - 1 do
      if f ~= wall then caps[#caps + 1] = { 1, pin:face_id(f) } end
    end
    local cut = block:cut(pin)
    local bore
    for f = 0, cut.face_count - 1 do
      if cut:face_kind(f) == "cylinder" then bore = f end
    end
    deq_ok(cut:face_origins(bore), { { 1, wall_id } }, "the bore came from the pin's wall")
    t.eq(cut:face_id(bore), 7, "renumbered: the wall's id is the box's")
    for f = 0, cut.face_count - 1 do
      if f ~= bore then deq_ok(cut:face_origins(f), { { 0, cut:face_id(f) } }, "the box's own") end
    end
    local h = cut:history(block, pin)
    t.eq(getmetatable(h), bs.History)
    local kept = {}
    for k = 1, 6 do kept[k] = { { 0, k }, k } end
    deq_ok(h.kept, kept, "the box's six kept")
    deq_ok(h.modified, { { { 1, wall_id }, { 7 } } }, "the bore modified")
    deq_ok(h.generated, {})
    deq_ok(h.deleted, caps, "the pin's two caps deleted")
    t.eq(tostring(h), "History(kept=6, modified=1, generated=0, deleted=2)")
    local e = cut:edge_history(block, pin)
    t.eq(#e.kept, 12)
    -- The pin's two rims gone, the bore's two new, the pin's seam cut down to the bore's (re-pinned 2026-11-16: the exact route keeps the pin's seam).
    deq_ok(e.deleted, { { 1, 1 }, { 1, 3 } })
    t.eq(#e.generated, 2)
    deq_ok(e.modified, { { { 1, 2 }, { 15 } } })
    t.raises(function() cut:history(block, bs.Solid.cuboid(1, 1, 1)) end, "^history: input 1 is not tracked$")
    t.raises(function() cut:history(block) end, "^history: face %d+ names operand 1")
    t.raises(function() bs.Solid.cuboid(1, 1, 1):edge_history(block) end, "^edge_history: the result is not tracked$")
  end)

  t.test("a union renumbers the second operand's clashing ids", function()
    local a = bs.Solid.cuboid(10, 10, 10):track()
    local b = bs.Solid.cuboid(10, 10, 10):translate(5, 5, 5):track()
    local joined = a:join(b)
    t.eq(joined.face_count, 12)
    local firsts, seconds, origins_of_seconds = {}, {}, {}
    for f = 0, joined.face_count - 1 do
      local o = joined:face_origins(f)[1]
      if o[1] == 0 then
        t.eq(joined:face_id(f), o[2])
        firsts[#firsts + 1] = o[2]
      else
        seconds[#seconds + 1] = joined:face_id(f)
        origins_of_seconds[#origins_of_seconds + 1] = o[2]
      end
    end
    table.sort(firsts)
    table.sort(origins_of_seconds)
    deq_ok(firsts, { 1, 2, 3, 4, 5, 6 })
    deq_ok(seconds, { 7, 8, 9, 10, 11, 12 }, "renumbered in face order")
    deq_ok(origins_of_seconds, { 1, 2, 3, 4, 5, 6 }, "their origins name operand 1's own ids")
  end)

  t.test("a split halves the sides and its bodies keep the split's origins", function()
    local block = bs.Solid.cuboid(2, 4, 6):track()
    local pieces = block:split_by_plane(XY)
    t.eq(#pieces, 2)
    local halves, n_sides = {}, 0
    for f = 0, 5 do
      if math.abs(nz(block, f)) < 0.5 then
        halves[block:face_id(f)] = {}
        n_sides = n_sides + 1
      end
    end
    t.eq(n_sides, 4)
    local cut_faces, caps = 0, 0
    for _, piece in ipairs(pieces) do
      for f = 0, piece.face_count - 1 do
        local o, id = piece:face_origins(f), piece:face_id(f)
        if #o == 0 then
          t.ok(id > 6, "a cut face is generated, with a fresh id")
          cut_faces = cut_faces + 1
        elseif halves[o[1][2]] then
          deq_ok(o, { { 0, o[1][2] } })
          local list = halves[o[1][2]]
          list[#list + 1] = id
        else
          deq_ok(o, { { 0, id } }, "a cap is kept")
          caps = caps + 1
        end
      end
    end
    t.eq(cut_faces, 2)
    t.eq(caps, 2)
    for s, ids in pairs(halves) do
      local keeping = 0
      for _, id in ipairs(ids) do if id == s then keeping = keeping + 1 end end
      t.ok(#ids == 2 and keeping == 1, "side " .. s .. " in two, one half keeping its id: " .. show(ids))
    end
    for _, piece in ipairs(pieces) do
      local h = piece:history(block)
      t.eq(#h.generated, 1)
      t.eq(#h.deleted, 1)
    end
  end)

  t.test("a fillet's round is generated", function()
    local block = bs.Solid.cuboid(10, 10, 10):track()
    local rounded = block:fillet({ 0 }, 1.0)
    t.eq(rounded.face_count, 7)
    local round
    for f = 0, rounded.face_count - 1 do
      if rounded:face_kind(f) ~= "plane" then round = f end
    end
    deq_ok(rounded:face_origins(round), {})
    t.eq(rounded:face_id(round), 7)
    local h = rounded:history(block)
    deq_ok(h.generated, { 7 })
    t.eq(#h.kept, 6)
    t.eq(rounded:edge_with_id(1), nil, "the rounded edge is gone")
  end)

  t.test("a flush join with merge names one origin per input", function()
    local a = bs.Solid.cuboid(10, 10, 10):track()
    local b = bs.Solid.cuboid(4, 10, 10):translate(7, 0, 0):track()
    local merged = a:join(b, nil, nil, true)
    t.eq(merged.face_count, 6)
    local two = 0
    for f = 0, merged.face_count - 1 do
      local o = merged:face_origins(f)
      if math.abs(merged:face_ref(f)[5]) < 0.5 then
        -- The four faces along x: one origin in each box, (0, id) and (1, id).
        t.ok(#o == 2 and o[1][1] == 0 and o[2][1] == 1, "face " .. f .. ": " .. show(o))
        t.ok(a:face_with_id(o[1][2]) ~= nil and b:face_with_id(o[2][2]) ~= nil)
        two = two + 1
      else
        t.eq(#o, 1, "face " .. f .. ": " .. show(o))
      end
    end
    t.eq(two, 4)
    local h = merged:history(a, b)
    deq_ok(h.generated, {})
    t.eq(#h.deleted, 2, "the two flush faces")
    local ones = 0
    for _, m in ipairs(h.modified) do
      if #m[2] == 1 and m[1][1] == 1 then ones = ones + 1 end
    end
    t.eq(ones, 4)
  end)

  t.test("the same chain twice numbers the same", function()
    local function run()
      local block, pin = block_and_pin()
      local cut = block:cut(pin)
      local line
      for _, e in ipairs(cut.edge_rows) do
        if e.is_line then line = e.index break end
      end
      local r = cut:fillet({ line }, 1.0)
      local faces, edges = {}, {}
      for f = 0, r.face_count - 1 do faces[#faces + 1] = r:face_id(f) end
      for e = 0, #r.edge_rows - 1 do edges[#edges + 1] = r:edge_id(e) end
      return { faces, edges }
    end
    deq_ok(run(), run())
  end)

  t.test("attributes are set, read, listed and refused", function()
    local s = bs.Solid.cuboid(1, 2, 3):with_attribute("material", "steel")
    t.eq(s.is_tracked, true, "an attribute rides with the ids")
    t.eq(s:attribute("material"), "steel")
    t.eq(s:attribute("absent"), nil)
    deq_ok(s.attributes, { { "material", "steel" } })
    local both = s:with_attributes({ zeta = "1", alpha = "2" })
    deq_ok(both.attributes, { { "alpha", "2" }, { "material", "steel" }, { "zeta", "1" } })
    deq_ok(s:with_attributes({ { "zeta", "1" }, { "alpha", "2" } }).attributes, both.attributes, "pairs too")
    local text = "acciaio inossidabile \195\168 \226\152\131 \240\159\148\167"
    t.eq(s:with_attribute("m", text):attribute("m"), text)
    t.eq(s:with_attribute("empty", ""):attribute("empty"), "")
    t.raises(function() s:with_attribute("", "x") end, "^with_attribute: the key is empty$")
    deq_ok(s:without_attribute("absent").attributes, { { "material", "steel" } })
    deq_ok(s:without_attribute("material").attributes, {})
    deq_ok(bs.Solid.cuboid(1, 1, 1).attributes, {})
  end)

  -- PMI on a solid (Python's test_pmi_rides_with_a_solid_through_a_cut): a cube, datum A on
  -- its bottom, flatness 0.05 on its top, a pin cut through the middle -- both items still
  -- there, the flatness on the bored top.
  t.test("PMI rides with a solid through a cut", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local top, bottom = cube:faces():max(bs.Z):one(), cube:faces():min(bs.Z):one()
    local marked = cube:with_datum(bottom, "A"):with_tolerance("flatness", { top }, {}, 0.05)
    local cut = marked:cut(bs.Solid.cylinder(2, 20):translate(0, 0, -10))
    local items = cut:pmi()
    t.eq(#items, 2)
    t.eq(items[1].kind, "datum")
    t.eq(items[1].label, "A")
    t.eq(items[2].type, "flatness")
    t.eq(items[2].callout, "\226\143\165 0.05")
    t.eq(items[2].value, 0.05)
    t.eq(items[2].lower, nil)
    t.eq(#items[2].datums + #items[2].polylines, 0)
    t.eq(#items[1].targets, 1)
    t.eq(items[1].targets[1].element, "face")
    t.eq(items[1].targets[1].index, cut:faces():min(bs.Z):one())
    t.eq(#items[2].targets, 1)
    t.eq(items[2].targets[1].index, cut:faces():max(bs.Z):one(), "the flatness is on the bored top")
    t.eq(items[2].targets[1].node + items[2].targets[1].side, 0)
    t.eq(#cube:pmi(), 0)
    local ends = { cube:faces():min(bs.X):one(), cube:faces():max(bs.X):one() }
    local noted = cube:with_dimension("linear_distance", ends, {}, 1, 10, -0.1, 0.1):with_note({}, { 3 }, "deburr")
    local read = noted:pmi()
    t.eq(read[1].callout, "10 \194\177" .. "0.1")
    t.eq(read[2].callout, "deburr")
    t.eq(read[1].targets[2].index, ends[2])
    t.eq(read[1].targets[2].side, 1)
    t.eq(read[2].targets[1].element, "edge")
    t.eq(read[2].targets[1].index, 3)
    t.eq(noted:without_pmi(0):pmi()[1].kind, "note")
    local framed = marked:with_tolerance("perpendicularity", { ends[1] }, {}, 0.1, { "A" })
    t.eq(framed:pmi()[3].datums[1].label, "A")
    t.raises(function() framed:without_pmi(0) end, "remove the tolerance first")
  end)

  -- Python's test_a_tolerance_held_per_unit.
  t.test("a tolerance held per unit", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local top = cube:faces():max(bs.Z):one()
    local flat = cube:with_tolerance("flatness", { top }, {}, 0.05)
    local square = flat:with_pmi_unit(0, "square", 2.5)
    local item = square:pmi()[1]
    t.eq(item.callout, "\226\143\165 0.05/2.5\195\1512.5")
    t.eq(item.unit_area, "square")
    t.eq(item.unit_size, 2.5)
    t.eq(item.unit_second_size, nil)
    t.eq(flat:with_pmi_unit(0, "rectangular", 2, 4):pmi()[1].callout, "\226\143\165 0.05/2\195\1514")
    t.eq(flat:with_pmi_unit(0, "", 15):pmi()[1].callout, "\226\143\165 0.05/15")
    t.eq(flat:with_pmi_unit(0, "circular", 3):pmi()[1].callout, "\226\143\165 0.05/\226\140\1283")
    local cleared = square:with_pmi_unit(0):pmi()[1]
    t.eq(cleared.callout, "\226\143\165 0.05")
    t.eq(cleared.unit_size, nil)
    t.eq(cleared.unit_area, "")
    t.eq(flat:pmi()[1].unit_size, nil)
    t.eq(flat:pmi()[1].unit_area, "")
    t.raises(function() flat:with_pmi_unit(0, "rectangular", 2) end, "^with_pmi_unit: a rectangle takes a second size")
    t.raises(function() flat:with_pmi_unit(1, "square", 2) end, "^with_pmi_unit: item 1 is not one of")
  end)

  t.test("from_node keeps a per-unit tolerance", function()
    -- This checkout's NIST fixtures, else the main checkout's a worktree's `.git` file leads to.
    local function nist(name)
      local block = t.fixture("samples/pmi-block.stp")
      if block == nil then return nil end
      local root = block:match("^(.*)/samples/pmi%-block%.stp$")
      local function exists(p) local f = io.open(p, "rb") if f then f:close() return true end return false end
      local direct = root .. "/steptools-fixtures/nist-pmi/" .. name
      if exists(direct) then return direct end
      local f = io.open(root .. "/.git", "rb")
      if not f then return nil end
      local gitdir = (f:read("*a"):match("gitdir:%s*([^\r\n]+)") or ""):gsub("\\", "/")
      f:close()
      local c = io.open(gitdir .. "/commondir", "rb")
      if not c then return nil end
      local common = gitdir .. "/" .. c:read("*l"):gsub("%s+$", "")
      c:close()
      local main = common .. "/../steptools-fixtures/nist-pmi/" .. name
      if exists(main) then return main end
      return nil
    end
    local path = nist("nist_ftc_10_asme1_ap242-e2.stp")
    if path == nil then print("  (NIST fixtures not in this checkout)") return end
    local cad = require("cadaclysm")
    local scene = cad.open(path)
    local per
    for _, p in ipairs(scene.pmi) do if per == nil and p.unit_size ~= nil then per = p end end
    t.eq(per.callout, "\226\143\164 0.2/15")
    local solid = bs.Solid.from_node(scene, per.targets[1].node, false)
    scene:close()
    local carried = {}
    for _, p in ipairs(solid:pmi()) do if p.unit_size ~= nil then carried[#carried + 1] = p end end
    t.eq(#carried, 1)
    t.eq(carried[1].callout, "\226\143\164 0.2/15")
    t.eq(carried[1].unit_size, 15)
    t.eq(carried[1].unit_area, "")
  end)

  t.test("PMI refusals name the call", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    t.raises(function() cube:with_tolerance("wobbliness", { 0 }, {}, 0.05) end, '^with_tolerance: "wobbliness"')
    t.raises(function() cube:with_dimension("wobbliness", { 0 }, {}, 0, 1) end, "^with_dimension: ")
    t.raises(function() cube:with_datum(0, "A"):with_datum(1, "A") end, "already defined")
    t.raises(function() cube:with_tolerance("flatness", { 0 }, {}, 0.05, { "B" }) end, "not defined")
    t.raises(function() cube:with_tolerance("flatness", { 0 }, {}, 0.05, "A") end, "^with_tolerance: datums must be a list")
  end)

  t.test("from_node keeps the file's PMI", function()
    local cad = require("cadaclysm")
    local path = t.fixture("samples/pmi-block.stp")
    if path == nil then return end
    local scene = cad.open(path)
    local theirs = scene.pmi
    local solid = bs.Solid.from_node(scene, theirs[1].targets[1].node, false)
    scene:close()
    local ours = solid:pmi()
    t.eq(#ours, 3)
    t.eq(ours[1].callout, "A")
    t.eq(ours[2].callout, "\226\143\165 0.05")
    t.eq(ours[3].callout, "20 \194\177" .. "0.1")
    for i = 1, 3 do
      t.eq(#ours[i].targets, #theirs[i].targets)
      for k, target in ipairs(theirs[i].targets) do
        t.eq(ours[i].targets[k].element, target.element)
        t.eq(ours[i].targets[k].index, target.index)
        t.eq(ours[i].targets[k].side, target.side)
      end
    end
  end)

  -- Saved views on a solid (Python's test_a_saved_view_rides_with_a_solid and its siblings).
  local function near3(a, b) return math.abs(a[1] - b[1]) < 1e-9 and math.abs(a[2] - b[2]) < 1e-9 and math.abs(a[3] - b[3]) < 1e-9 end
  t.test("a saved view rides with a solid", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local top, bottom = cube:faces():max(bs.Z):one(), cube:faces():min(bs.Z):one()
    local marked = cube:with_datum(bottom, "A"):with_tolerance("flatness", { top }, {}, 0.05)
    local viewed = marked:with_pmi_view("MBD_A", { 0, 0, 50 }, { 0, 0, -1 }, { 0, 1, 0 }, {
      view_plane_distance = 40, window_width = 20, window_height = 15, back_clip = 90,
      clip_planes = { { { 0, 0, 0 }, { 2, 0, 0 } } }, items = { 1, 0 },
    })
    local views = viewed:pmi_views()
    t.eq(#views, 1)
    local view = views[1]
    t.eq(view.index, 0)
    t.eq(view.name, "MBD_A")
    t.ok(near3(view.eye, { 0, 0, 50 }) and near3(view.direction, { 0, 0, -1 }) and near3(view.up, { 0, 1, 0 }), "the camera")
    t.eq(view.perspective, false)
    t.eq(view.view_plane_distance, 40)
    t.eq(view.window_width, 20)
    t.eq(view.window_height, 15)
    t.eq(view.front_clip, nil)
    t.eq(view.back_clip, 90)
    t.eq(#view.items, 2)
    t.eq(view.items[1], 0)
    t.eq(view.items[2], 1)
    t.eq(#view.clip_planes, 1)
    t.ok(near3(view.clip_planes[1].point, { 0, 0, 0 }) and near3(view.clip_planes[1].normal, { 1, 0, 0 }), "the normal made unit")
    t.eq(#marked:pmi_views(), 0)
    -- A move moves it; a cut keeps it, showing what is left; removing an item renumbers it.
    local moved = viewed:translate(5, 0, 0):pmi_views()[1]
    t.ok(near3(moved.eye, { 5, 0, 50 }) and near3(moved.clip_planes[1].point, { 5, 0, 0 }), "moved")
    local cut = viewed:cut(bs.Solid.cylinder(2, 20):translate(0, 0, -10))
    t.eq(#cut:pmi_views()[1].items, 2)
    local fewer = viewed:without_pmi(0):pmi_views()[1].items
    t.eq(#fewer, 1)
    t.eq(fewer[1], 0)
    t.eq(#viewed:without_pmi_view(0):pmi_views(), 0)
    t.raises(function() marked:with_pmi_view("x", { 0, 0, 1 }, { 0, 0, -1 }, { 0, 1, 0 }, { items = { 2 } }) end,
      "^with_pmi_view: item 2 is not one of the solid's 2")
    t.raises(function() marked:with_pmi_view("x", { 0, 0, 1 }, { 0, 0, -1 }, { 0, 0, 2 }) end, "^with_pmi_view: up lies along the direction")
    t.raises(function() marked:without_pmi_view(0) end, "^without_pmi_view:")
  end)

  t.test("a saved view is written to STEP and read back", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local top = cube:faces():max(bs.Z):one()
    local viewed = cube:with_tolerance("flatness", { top }, {}, 0.05):with_pmi_view("Section", { 30, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, {
      perspective = true, view_plane_distance = 30, window_width = 12, window_height = 12, front_clip = 1,
      clip_planes = { { point = { 0, 0, 0 }, normal = { 1, 0, 0 } } }, items = { 0 },
    })
    local scene = viewed:to_scene()
    local views = scene.pmi_views
    t.eq(#views, 1)
    local view = views[1]
    t.eq(view.name, "Section")
    t.eq(view.perspective, true)
    t.eq(view.front_clip, 1)
    t.eq(view.back_clip, nil)
    t.ok(near3(view.eye, { 30, 0, 0 }) and near3(view.direction, { -1, 0, 0 }) and near3(view.up, { 0, 0, 1 }), "the camera")
    t.eq(#view.items, 1)
    t.eq(scene.pmi[view.items[1] + 1].callout, "\226\143\165 0.05")
    t.eq(#view.clip_planes, 1)
    t.ok(near3(view.clip_planes[1].normal, { 1, 0, 0 }), "the plane's normal")
    local back = bs.Solid.from_node(scene, scene.pmi[1].targets[1].node)
    scene:close()
    local kept = back:pmi_views()
    t.eq(#kept, 1)
    t.eq(kept[1].name, "Section")
    t.eq(kept[1].items[1], 0)
    t.eq(kept[1].perspective, true)
    t.ok(near3(kept[1].eye, { 30, 0, 0 }) and near3(kept[1].clip_planes[1].normal, { 1, 0, 0 }), "kept")
  end)

  t.test("from_node keeps the file's views", function()
    -- This checkout's NIST fixtures, else the main checkout's a worktree's `.git` file leads to.
    local function nist(name)
      local block = t.fixture("samples/pmi-block.stp")
      if block == nil then return nil end
      local root = block:match("^(.*)/samples/pmi%-block%.stp$")
      local function exists(p) local f = io.open(p, "rb") if f then f:close() return true end return false end
      local direct = root .. "/steptools-fixtures/nist-pmi/" .. name
      if exists(direct) then return direct end
      local f = io.open(root .. "/.git", "rb")
      if not f then return nil end
      local gitdir = (f:read("*a"):match("gitdir:%s*([^\r\n]+)") or ""):gsub("\\", "/")
      f:close()
      local c = io.open(gitdir .. "/commondir", "rb")
      if not c then return nil end
      local common = gitdir .. "/" .. c:read("*l"):gsub("%s+$", "")
      c:close()
      local main = common .. "/../steptools-fixtures/nist-pmi/" .. name
      if exists(main) then return main end
      return nil
    end
    local path = nist("nist_ftc_11_asme1_ap242-e2.stp")
    if path == nil then print("  (NIST fixtures not in this checkout)") return end
    local cad = require("cadaclysm")
    local scene = cad.open(path)
    local theirs = scene.pmi_views
    local solid = bs.Solid.from_node(scene, scene.pmi[1].targets[1].node, false)
    scene:close()
    local ours = solid:pmi_views()
    t.eq(#ours, #theirs)
    local shown, section = 0, nil
    for k, v in ipairs(ours) do
      t.eq(v.name, theirs[k].name)
      shown = shown + #v.items
      if v.name == "MBD_B" then section = v end
    end
    t.ok(shown > 0, "the views show items")
    t.eq(#section.clip_planes, 1)
    t.ok(near3(section.clip_planes[1].normal, { 1, 0, 0 }), "MBD_B's section plane")
  end)

  t.test("face attributes survive a translate and a split", function()
    local block = bs.Solid.cuboid(10, 10, 10)
    local side
    for f = 0, 5 do
      if not side and math.abs(nz(block, f)) < 0.5 then side = f end
    end
    local s = block:with_face_attribute(side, "finish", "ground")
    t.eq(s:face_attribute(side, "finish"), "ground")
    local other = (side + 1) % 6
    t.eq(s:face_attribute(other, "finish"), nil)
    deq_ok(s:face_attributes(other), {})
    deq_ok(s:face_attributes(side), { { "finish", "ground" } })
    local two = s:with_face_attributes(side, { b = "1", a = "2" })
    deq_ok(two:face_attributes(side), { { "a", "2" }, { "b", "1" }, { "finish", "ground" } })
    deq_ok(s:without_face_attribute(side, "finish"):face_attributes(side), {})
    t.eq(s:translate(5, 0, 0):face_attribute(side, "finish"), "ground")
    t.raises(function() s:face_attribute(6, "finish") end, "^face_attribute: face 6 is not one of the solid's 6$")
    t.raises(function() s:with_face_attribute(side, "", "x") end, "^with_face_attribute: the key is empty$")
    -- A split face's pieces keep their parent's attributes.
    local side_id = s:face_id(side)
    local found = {}
    for _, p in ipairs(s:split_by_plane(XY)) do
      for f = 0, p.face_count - 1 do
        for _, o in ipairs(p:face_origins(f)) do
          if o[1] == 0 and o[2] == side_id then found[#found + 1] = p:face_attribute(f, "finish") end
        end
      end
    end
    deq_ok(found, { "ground", "ground" })
  end)

  t.test("a solid's attributes reach STEP", function()
    local text = bs.Solid.cuboid(1, 2, 3):with_attribute("material", "steel"):step_text()
    local n = 0
    for _ in text:gmatch("PROPERTY_DEFINITION%('material','user defined attribute',") do n = n + 1 end
    t.eq(n, 1)
    t.ok(text:find("DESCRIPTIVE_REPRESENTATION_ITEM('material','steel')", 1, true))
    t.ok(text:sub(1, (text:find("ENDSEC;", 1, true))):find("AP242", 1, true), "the header names the AP242 schema")
  end)

  t.test("edges are found again after a stretch and vertices after a move", function()
    local box, long = bs.Solid.cuboid(10, 10, 10), bs.Solid.cuboid(11, 10, 10)
    local n = #box.edge_rows
    local refs, found = {}, {}
    for e = 0, n - 1 do
      refs[e + 1] = box:edge_ref(e)
      t.eq(#refs[e + 1], 15)
      found[e + 1] = long:find_edge(refs[e + 1])
    end
    local sorted = {}
    for i, g in ipairs(found) do sorted[i] = g end
    table.sort(sorted)
    local all = {}
    for e = 0, n - 1 do all[e + 1] = e end
    deq_ok(sorted, all, "a permutation of every edge")
    for i, r in ipairs(refs) do
      local tangent = long:edge_ref(found[i])
      local dot = r[5] * tangent[5] + r[6] * tangent[6] + r[7] * tangent[7]
      t.ok(math.abs(dot) > 0.99, "tangents parallel")
    end
    local bad = {}
    for i = 1, 15 do bad[i] = refs[1][i] end
    bad[2] = 0 / 0
    t.raises(function() box:find_edge(bad) end, "^find_edge: an edge reference is fifteen finite numbers$")
    local short = {}
    for i = 1, 14 do short[i] = refs[1][i] end
    t.raises(function() box:find_edge(short) end, "^find_edge: an edge reference is fifteen finite numbers$")
    t.raises(function() box:edge_ref(12) end, "^edge_ref: edge 12 of 12$")
    t.eq(box.vertex_count, 8)
    local moved = box:translate(1e-4, 0, 0)
    for v = 0, 7 do
      local p = box:vertex_ref(v)
      t.eq(#p, 3)
      t.eq(moved:find_vertex(p), v)
    end
    t.eq(box:find_vertex({ 100, 0, 0 }), nil)
    t.raises(function() box:find_vertex({ 0, 0, 0 / 0 }) end, "^find_vertex: ")
  end)

  t.test("faces and edges are queried, selected, filleted, chamfered and shelled", function()
    local box = bs.Solid.cuboid(20, 20, 10)
    local top = box:faces():max(bs.Z):one()
    t.eq(box:face_kind(top), "plane")
    local frame = box:face_frame(top)
    t.eq(#frame, 12)
    t.near(frame[12], 1, 1e-9)
    t.eq(box:faces():planar():facing(-bs.Z):one(), box:faces():min(bs.Z):one())
    t.ok(is_build_error(t.raises(function() box:faces():kind("sphere"):one() end)))
    local edges = box.edge_rows
    t.eq(#edges, 12)
    local vertical = {}
    for _, e in ipairs(edges) do
      if e.is_line and math.abs(e.direction[3]) > 0.99 then vertical[#vertical + 1] = e end
    end
    t.eq(#vertical, 4)
    for _, e in ipairs(vertical) do
      t.eq(#e.faces, 2)
      t.ok(#e.segments >= 1)
      t.eq(getmetatable(e), bs.Edge)
      t.ok(tostring(e):match("^Edge%(%d+, 'line', faces=%(%d+, %d+%)%)$"), tostring(e))
    end
    t.ok(box:fillet(vertical, 2).face_count > box.face_count)
    local indices = {}
    for i, e in ipairs(vertical) do indices[i] = e.index end
    t.ok(box:chamfer(indices, 1).face_count > box.face_count)
    t.ok(box:shell(1, { top }).face_count > box.face_count)
    t.ok(is_build_error(t.raises(function() box:fillet(vertical, -1) end)))
  end)

  t.test("shell_varied: a floor of its own thickness; refusals", function()
    local block = bs.Solid.cuboid(20, 20, 10)
    local top = block:faces():max(bs.Z):one()
    local floor = block:faces():min(bs.Z):one()
    local tray = block:shell_varied(2.0, { top }, { floor }, { 4.0 })
    local want = 4000 - 16 * 16 * 6
    t.near(tray:mass().volume, want, 0.002 * want, "volume")
    t.ok(is_build_error(t.raises(function() block:shell_varied(2.0, { top }, { top }, { 3.0 }) end, "an open face has no wall")))
    t.ok(is_build_error(t.raises(function() block:shell_varied(2.0, { top }, { floor }, { 4.0, 5.0 }) end, "thicknesses")))
  end)

  t.test("a profile becomes a sheet, and the sheet a solid", function()
    local outline = bs.Profile.rect(80, 40):with_hole(bs.Profile.circle(4))
    local sheet = bs.Solid.face(outline, XY)
    t.eq(sheet.face_count, 1)
    t.eq(sheet:face_kind(0), "plane")
    local f = sheet:face_frame(0)
    t.ok(same({ f[10], f[11], f[12] }, { 0, 0, 1 }))
    t.eq(sheet:extrude_faces(6).face_count, bs.Solid.extrude(outline, XY, 6).face_count)
    t.eq(bs.Solid.face(outline, bs.Frame.xz()).face_count, 1)
  end)

  t.test("a face is pushed and pulled, solids split, rounds and bevels remade", function()
    local box = bs.Solid.cuboid(40, 20, 10)
    local top = box:faces():max(bs.Z):one()
    local taller = box:push_pull(top, 6)
    t.eq(taller.face_count, 6)
    t.ok(taller:is_watertight())
    t.eq(box:push_pull(top, -4).face_count, 6)
    local spring = bs.Solid.coil(bs.Profile.circle(1):translate(10, 0), { { 0, 0, 0 }, { 0, 0, 1 } }, 4, 2)
    t.ok(spring:is_watertight())
    local pipe = bs.Solid.pipe(bs.SweepPath.at({ 0, 0, 0 }):line_to({ 0, 0, 10 }), 2, 0.5)
    t.ok(pipe:is_watertight())
    t.eq(pipe.face_count, 6, "two walls outside, two in the bore, two ends")
    local halves = box:split_by_plane({ { 10, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { 1, 0, 0 } })
    t.eq(#halves, 2)
    t.eq(halves[1].face_count, 6)
    t.eq(halves[2].face_count, 6)
    t.eq(#box:lumps(), 1)
    t.raises(function() box:split_by_plane({ { 0, 0, 50 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }) end,
      "split_by_plane: the plane does not cross")
    -- A rectangle drawn above a sphere cores it: the ball with a square hole, then the core.
    local ball = bs.Solid.sphere(10)
    local cored = ball:split_by_profile(bs.Profile.rect(6, 6), { { 0, 0, 40 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } })
    t.eq(#cored, 2)
    local outside, inside, whole = cored[1]:mass().volume, cored[2]:mass().volume, ball:mass().volume
    t.ok(inside > 0 and inside < outside, "the core is the smaller body: " .. outside .. " " .. inside)
    t.ok(math.abs(outside + inside - whole) < 0.01 * whole, "the hole and the core add up to the ball")
    t.raises(function() ball:split_by_profile(bs.Profile.circle(4), { { 30, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }) end,
      "split_by_profile: ")
    local slab = bs.Solid.cuboid(40, 20, 2)
    local parts = box:split(slab)
    t.ok(#parts >= 2, "a box split by a slab through it is at least two bodies, got " .. #parts)
    local can = bs.Solid.cylinder(5, 10)
    local caps = { [can:faces():max(bs.Z):one()] = true, [can:faces():min(bs.Z):one()] = true }
    local wall
    for i = 0, 2 do if not caps[i] then wall = i end end
    local fatter = can:push_pull(wall, 2)
    t.ok(fatter:is_watertight())
    t.eq(fatter.face_count, 3)
    local block = bs.Solid.cuboid(30, 20, 12)
    local edge
    for _, e in ipairs(block.edge_rows) do
      if edge == nil and e.is_line and math.abs(e.direction[1]) > 0.99 then edge = e.index end
    end
    local rounded = block:fillet({ edge }, 2)
    local band = count_faces(rounded, "cylinder")[1]
    t.eq(rounded:refillet(band, 3).face_count, 7)
    t.eq(rounded:unfillet(band).face_count, 6)
    local walls = bs.Solid.extrude_open(bs.Profile.rect(20, 10), XY, 8)
    local thick = walls:thicken(1)
    t.ok(thick:is_watertight())
    t.eq(thick.face_count, 16)
    t.raises(function() walls:thicken(0) end, "^thicken: ")
    local bevelled = block:chamfer({ edge }, 2)
    local bevel
    for i = 0, bevelled.face_count - 1 do
      local nz = math.floor(bevelled:face_frame(i)[12] * 1e6 + 0.5) / 1e6
      if bevel == nil and bevelled:face_kind(i) == "plane" and nz ~= 0 and nz ~= 1 and nz ~= -1 then bevel = i end
    end
    t.ok(bevel, "a bevel face")
    t.eq(bevelled:rechamfer(bevel, 3).face_count, 7)
    t.eq(bevelled:unchamfer(bevel).face_count, 6)
    local joined = box:join(box:face_sheet(top):extrude_faces(6))
    t.eq(joined.face_count, 10)
    t.eq(joined:merge_flush().face_count, 6)
    t.eq(box:join(box:face_sheet(top):extrude_faces(6), 0.05, nil, true).face_count, 6, "merged as it joins")
  end)

  t.test("an open profile closes with a line back to its start", function()
    local ell = bs.Profile.path({ 0, 0 }):line_to(10, 0):line_to(10, 5):end_open()
    t.eq(bs.Solid.extrude_open(ell, XY, 2).face_count, 2)
    t.eq(bs.Solid.extrude_open(ell:close_loop(), XY, 2).face_count, 3)
  end)

  t.test("open profiles chain into one, in any order and either way round", function()
    local function side(a, b) return bs.Profile.path(a):line_to(b[1], b[2]):end_open() end
    local rect = bs.Profile.chain({ side({ 0, 0 }, { 10, 0 }), side({ 10, 5 }, { 0, 5 }), side({ 0, 0 }, { 0, 5 }),
      side({ 10, 0 }, { 10, 5 }) })
    t.eq(bs.Solid.extrude(rect, XY, 2).face_count, 6)
    t.eq(bs.Solid.extrude_open(bs.Profile.chain({ side({ 0, 0 }, { 10, 0 }), side({ 10, 5 }, { 10, 0 }) }), XY, 2).face_count, 2)
    local e = t.raises(function() bs.Profile.chain({ side({ 0, 0 }, { 1, 0 }), side({ 5, 5 }, { 6, 5 }) }) end)
    t.eq(e.message, "chain: piece 1 does not meet the others")
  end)

  t.test("bezier_segments names each Bezier's segment; a split arc repeats its index", function()
    local circle = bs.Profile.arc({ 0, 0 }, 2, 0, pi * 1.5)
    local segs = circle:bezier_segments()
    t.eq(#segs, #circle:beziers() / 16)
    t.eq(#segs, 3, "a three-quarter arc splits into three Beziers")
    for i = 1, #segs do t.eq(segs[i], segs[1], "one arc: one segment") end
    local tri = bs.Profile.polyline({ { 0, 0 }, { 4, 0 }, { 4, 3 } }, true)
    t.eq(table.concat(tri:bezier_segments(), ","), "0,1,2")
  end)

  t.test("sketch curves are profiles that draw as beziers", function()
    local function volume(p) return bs.Solid.extrude(p, XY, 1):mass().volume end
    local line = bs.Profile.polyline({ { 1, 2 }, { 4, 6 } })
    t.ok(all_near(line:beziers(), { 1, 2, 0, 1, 2, 10 / 3, 0, 1, 3, 14 / 3, 0, 1, 4, 6, 0, 1 }, 1e-9))
    t.eq(#bs.Profile.polyline({ { 0, 0 }, { 4, 0 }, { 4, 3 } }, true):beziers(), 3 * 16)
    local circle = bs.Profile.arc({ 1, 2 }, 3, 0, 0)
    local flat = circle:beziers()
    t.eq(#flat, 4 * 16)
    for k = 1, #flat, 16 do
      t.ok(math.abs(math.sqrt((flat[k] - 1) ^ 2 + (flat[k + 1] - 2) ^ 2) - 3) < 1e-9)
      t.ok(math.abs(flat[k + 3] - 1) < 1e-9 and math.abs(flat[k + 7] - (math.sqrt(0.5) * 2 / 3 + 1 / 3)) < 1e-9)
    end
    local ref = volume(bs.Profile.circle(3))
    t.ok(math.abs(volume(circle) - ref) <= 1e-6 * ref)
    local quarter = bs.Profile.arc({ 0, 0 }, 2, 0, pi / 2):beziers()
    t.ok(math.abs(quarter[13]) < 1e-12 and math.abs(quarter[14] - 2) < 1e-12)
    t.eq(#bs.Profile.ellipse({ 0, 0 }, 3, 1):beziers(), 4 * 16)
    t.ok(math.abs(volume(bs.Profile.ellipse({ 0, 0 }, 3, 1)) - pi * 3) <= 1e-2 * pi * 3)
    local up = bs.Profile.arc_through({ 0, 0 }, { 2, 2 }, { 4, 0 }):beziers()
    local down = bs.Profile.arc_through({ 0, 0 }, { 2, -2 }, { 4, 0 }):beziers()
    local top, bottom = -math.huge, math.huge
    for i = 2, #up, 4 do top = math.max(top, up[i]) end
    for i = 2, #down, 4 do bottom = math.min(bottom, down[i]) end
    t.ok(math.abs(top - 2) < 1e-9 and math.abs(bottom + 2) < 1e-9)
    local on_front = line:beziers({ 0, -5, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0 })
    t.ok(all_near({ on_front[1], on_front[2], on_front[3], on_front[13], on_front[14], on_front[15] }, { 1, -5, 2, 4, -5, 6 }, 1e-9))
    t.ok(all_near(bs.Profile.from_beziers(flat, false):beziers(), flat, 1e-9))
    local again = bs.Solid.extrude(bs.Profile.from_beziers(flat), XY, 1)
    for i = 0, again.face_count - 1 do
      local kind = again:face_kind(i)
      t.ok(kind == "cylinder" or kind == "plane", kind)
    end
    t.raises(function() bs.Profile.arc_through({ 0, 0 }, { 1, 1 }, { 2, 2 }) end,
      "^profile_arc_through: the arc's three points are in a line$")
    t.raises(function() bs.Profile.polyline({ { 0, 0 } }) end, "^profile_polyline: a polyline needs at least two points")
    t.raises(function() bs.Profile.from_beziers({}) end, "^profile_from_beziers: ")
  end)

  t.test("open sketch curves close into loops", function()
    local d_line = bs.Profile.polyline({ { 0, 0 }, { 4, 0 } })
    local d_arc = bs.Profile.arc_through({ 4, 0 }, { 2, 2 }, { 0, 0 })
    local stray = bs.Profile.polyline({ { 9, 9 }, { 10, 9 } })
    local ring = bs.Profile.arc({ 20, 0 }, 1, 0, 0)
    local loops = bs.Profile.loops({ stray, d_line, ring, d_arc })
    t.eq(#loops, 2)
    t.ok(same(loops[1], { 1, 3 }) and same(loops[2], { 2 }))
    local spur = bs.Profile.polyline({ { 0, 0 }, { -3, 0 } })
    t.eq(#bs.Profile.loops({ d_line, d_arc, spur }), 0)
    local order = bs.Profile.chain_order({ d_arc, d_line })
    t.ok(order[1][1] == 0 and order[1][2] == false and order[2][1] == 1 and order[2][2] == false)
    order = bs.Profile.chain_order({ d_line, bs.Profile.polyline({ { 7, 0 }, { 4, 0 } }) })
    t.ok(order[1][1] == 0 and order[1][2] == false and order[2][1] == 1 and order[2][2] == true)
    t.raises(function() bs.Profile.chain_order({ d_line, stray }) end, "^chain: piece 1 does not meet the others$")
    t.raises(function() bs.Profile.loops({ bs.Profile.rect(9, 9):with_hole(bs.Profile.circle(1)) }) end,
      "^profile_loops: piece 0 has holes$")
  end)

  -- The forge's general kernel calls, at parity with Python's tests (holed_document,
  -- test_document_revision_moves_with_the_state_only .. test_profile_fillet_corner_...). They
  -- answer JSON text; these read it with patterns (the module reads no JSON).
  do
    local function add(node) return '{"op": "add", "node": ' .. node .. '}' end
    local function set(id, fields) return '{"op": "set", "id": "' .. id .. '", "fields": ' .. fields .. '}' end
    local function plate()
      local doc = bs.Document.new("mm")
      doc:apply(add('{"id": "r1", "kind": "profile.rect", "w": 10, "h": 10}'))
      doc:apply(add('{"id": "x1", "kind": "solid.extrude", "profile": "r1", "frame": "xy", "distance": 10}'))
      return doc
    end
    local function holed()
      local doc = bs.Document.new("mm")
      doc:apply(add('{"id": "box", "kind": "solid.cuboid", "x": 10, "y": 10, "z": 10}'))
      doc:apply(add('{"id": "pin", "kind": "solid.cylinder", "r": 2, "h": 30, "at": [0, 0, -15]}'))
      doc:apply(add('{"id": "cut", "kind": "solid.cut", "target": "box", "tool": "pin"}'))
      doc:evaluate()
      return doc
    end
    -- The strings of a JSON list of strings, in order.
    local function strings(text)
      local out = {}
      for s in text:gmatch('"([^"]*)"') do out[#out + 1] = s end
      return out
    end
    -- Every `"key": value` of a JSON list of objects, in order.
    local function field(text, key)
      local out = {}
      for v in text:gmatch('"' .. key .. '": ([^,}]+)') do out[#out + 1] = v end
      return out
    end
    -- Each object of a flat JSON list of objects, as its text.
    local function records(text)
      local out = {}
      for r in text:gmatch("%b{}") do out[#out + 1] = r end
      return out
    end

    t.test("document: revision moves with the state only", function()
      local doc = plate()
      local r0 = doc:revision()
      t.ok(type(r0) == "number" and r0 >= 1)
      doc:evaluate()
      doc:save()
      doc:nodes()
      t.eq(doc:revision(), r0, "an evaluation, a save or a read leaves it")
      t.ok(doc:undo())
      t.eq(doc:revision(), r0 + 1)
      doc:apply(set("r1", '{"w": 12}'))
      t.eq(doc:revision(), r0 + 2)
      t.eq(bs.Document.load(doc:save()):revision(), 1, "a loaded document starts at 1")
    end)

    t.test("document: nodes, all or by id", function()
      local doc = plate()
      local all = doc:nodes()
      t.ok(same(field(all, "id"), { '"r1"', '"x1"' }), all)
      t.ok(same(field(all, "kind"), { '"profile.rect"', '"solid.extrude"' }), all)
      t.eq(tonumber(field(all, "w")[1]), 10)
      t.ok(same(field(doc:nodes({ "x1", "r1" }), "id"), { '"x1"', '"r1"' }), "in the order asked")
      t.raises(function() doc:nodes({ "ghost" }) end, "ghost")
    end)

    t.test("document: inputs and readers, direct and transitive", function()
      local doc = holed()
      doc:apply(add('{"id": "m", "kind": "measure.mass", "solid": "cut"}'))
      t.ok(same(strings(doc:inputs("cut")), { "box", "pin" }))
      t.ok(same(strings(doc:inputs("m")), { "cut" }))
      t.ok(same(strings(doc:inputs("m", true)), { "box", "pin", "cut" }))
      t.ok(same(strings(doc:readers("box")), { "cut" }))
      t.ok(same(strings(doc:readers("box", true)), { "cut", "m" }))
      t.eq(#strings(doc:inputs("box")), 0)
      t.eq(#strings(doc:readers("m")), 0)
      t.raises(function() doc:inputs("ghost") end, "ghost")
    end)

    t.test("document: a probe reads through the results and leaves the document", function()
      local doc = holed()
      t.eq(doc:result_solid("cut").face_count, 7)
      local saved, revision = doc:save(), doc:revision()
      local got = doc:probe(set("pin", '{"at": [50, 0, -15]}'), { "cut" }, function(statuses)
        local cut
        for _, r in ipairs(records(statuses)) do
          if r:find('"id": "cut"', 1, true) then cut = r end
        end
        t.ok(cut and cut:find('"state": "ok"', 1, true), statuses)
        t.eq(doc:result_solid("cut").face_count, 6, "the probe's cut: the pin moved clear")
        t.raises(function() doc:apply('{"op": "remove", "id": "cut"}') end, "a probe is open")
        return "body"
      end)
      t.eq(got, "body")
      t.eq(doc:result_solid("cut").face_count, 7, "the document's cut again")
      t.eq(doc:save(), saved)
      t.eq(doc:revision(), revision)
      t.raises(function() doc:probe(set("pin", '{"r": 1}'), { "cut" }, function() error("dropped", 0) end) end, "^dropped$")
      doc:apply(set("pin", '{"r": 1}')) -- not refused: no probe is open
      t.raises(function() doc:probe(set("pin", '{"r": 2}'), { "ghost" }, function() end) end, "no node `ghost`")
    end)

    t.test("document: result_beziers of a curve node", function()
      local doc = bs.Document.new("mm")
      doc:apply(add('{"id": "l", "kind": "curve.line", "x0": 0, "y0": 0, "x1": 10, "y1": 5}'))
      doc:apply(add('{"id": "s", "kind": "solid.cuboid", "x": 1, "y": 1, "z": 1}'))
      local flat = doc:result_beziers("l")
      t.eq(#flat, 16)
      t.ok(same({ flat[1], flat[2], flat[3], flat[4] }, { 0, 0, 0, 1 }) and same({ flat[13], flat[14], flat[15], flat[16] }, { 10, 5, 0, 1 }))
      local lifted = doc:result_beziers("l", { 0, 0, 10, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
      t.ok(same({ lifted[1], lifted[2], lifted[3], lifted[4] }, { 0, 0, 10, 1 }))
      t.ok(same({ lifted[13], lifted[14], lifted[15], lifted[16] }, { 10, 5, 10, 1 }))
      t.raises(function() doc:result_beziers("s") end, "is a solid")
    end)

    t.test("document: meta is per app, undone and saved", function()
      local doc = plate()
      t.eq(doc:meta("forge"), nil)
      local changed = doc:apply('{"op": "meta", "app": "forge", "value": {"grid": 5}}')
      t.ok(changed:find('"meta": ["forge"]', 1, true), changed)
      t.eq(doc:meta("forge"), '{"grid": 5}')
      t.eq(doc:meta("other"), nil)
      t.eq(bs.Document.load(doc:save()):meta("forge"), '{"grid": 5}')
      doc:undo()
      t.eq(doc:meta("forge"), nil)
    end)

    t.test("profile: from_pieces round-trips its pieces", function()
      local closed = bs.Profile.from_pieces('[{"kind": "line", "x0": 0, "y0": 0, "x1": 10, "y1": 0}, '
        .. '{"kind": "arc", "x0": 10, "y0": 0, "xm": 15, "ym": 5, "x1": 10, "y1": 10}, '
        .. '{"kind": "line", "x0": 10, "y0": 10, "x1": 0, "y1": 10}]', true)
      local back = closed:pieces_json()
      local arcs = {}
      for i, r in ipairs(records(back)) do arcs[i] = r:find('"xm"', 1, true) ~= nil end
      t.ok(same(arcs, { false, true, false, false }), "three pieces and the closing side: " .. back)
      t.eq(#records(bs.Profile.from_pieces(back):pieces_json()), 4)
      t.raises(function() bs.Profile.from_pieces('[{"kind": "nope"}]') end, "0")
    end)

    t.test("profile: bounds are the curves' own extremes", function()
      t.ok(all_near(bs.Profile.circle(5):bounds(), { -5, -5, 5, 5 }, 1e-12))
      t.ok(all_near(bs.Profile.rect(4, 2):bounds(), { -2, -1, 2, 1 }, 1e-12))
    end)

    t.test("profile: reversed twice is the profile", function()
      local open = bs.Profile.from_pieces('[{"kind": "line", "x0": 0, "y0": 0, "x1": 10, "y1": 0}, '
        .. '{"kind": "line", "x0": 10, "y0": 0, "x1": 10, "y1": 5}]')
      local turned = open:reversed():pieces_json()
      t.near(tonumber(field(turned, "x0")[1]), 10, 1e-9)
      t.near(tonumber(field(turned, "y0")[1]), 5, 1e-9)
      local function ends(text)
        local out = {}
        for _, r in ipairs(records(text)) do
          for _, k in ipairs({ "x0", "y0", "x1", "y1" }) do out[#out + 1] = tonumber(field(r, k)[1]) end
        end
        return out
      end
      t.ok(all_near(ends(open:reversed():reversed():pieces_json()), ends(open:pieces_json()), 1e-9))
    end)

    t.test("profile: fillet_corner cuts back to the tangent points", function()
      local a = bs.Profile.from_pieces('[{"kind": "line", "x0": 0, "y0": 0, "x1": 10, "y1": 0}]')
      local b = bs.Profile.from_pieces('[{"kind": "line", "x0": 10, "y0": 0, "x1": 10, "y1": 10}]')
      local got = bs.Profile.fillet_corner(a, b, 2)
      local pieces_a = got:match('^{"a": (%b[])')
      local pieces_b = got:match('"b": (%b[])')
      local arc = got:match('"arc": (%b{})')
      t.ok(pieces_a and pieces_b and arc, got)
      local xs = field(pieces_a, "x1")
      t.near(tonumber(xs[#xs]), 8, 1e-9)
      t.near(tonumber(field(pieces_b, "y0")[1]), 2, 1e-9)
      t.ok(all_near({ tonumber(field(arc, "x0")[1]), tonumber(field(arc, "y0")[1]), tonumber(field(arc, "x1")[1]),
        tonumber(field(arc, "y1")[1]) }, { 8, 0, 10, 2 }, 1e-9), arc)
      t.raises(function() bs.Profile.fillet_corner(a, b, 50) end, "^profile_fillet_corner: ")
    end)
  end

  t.test("colours are set, read back and inherited", function()
    local block = bs.Solid.cuboid(10, 10, 10)
    t.eq(block.colour, nil)
    local top = block:faces():max(bs.Z):one()
    local painted = block:coloured("#cc9966"):coloured({ 0.2, 0.4, 1 }, top)
    t.ok(all_near(painted.colour, { 0.8, 0.6, 0.4 }, 1e-12))
    t.ok(all_near(painted:face_colour(top), { 0.2, 0.4, 1 }, 1e-12))
    t.ok(all_near(painted:translate(5, 0, 0):face_colour(top), { 0.2, 0.4, 1 }, 1e-12))
    t.ok(all_near(block:coloured("#fff").colour, { 1, 1, 1 }, 1e-12))
    local cut = painted:cut(bs.Solid.cylinder(2, 20):translate(0, 0, -10):coloured({ 1, 0, 0 }))
    local bore = count_faces(cut, "cylinder")
    t.ok(#bore > 0)
    for _, f in ipairs(bore) do t.ok(all_near(cut:face_colour(f), { 1, 0, 0 }, 1e-12)) end
    t.raises(function() block:coloured({ 1.5, 0, 0 }) end, "coloured: r, g and b must be in 0%.%.1")
    t.raises(function() block:coloured("#fff", -1) end, "coloured: face %-1 is not one of the solid's 6")
    t.raises(function() block:face_colour(6) end, "colour: face 6 is not one of the solid's 6")
    local red = block:coloured("red").colour
    t.eq(red[1], 1); t.eq(red[2], 0); t.eq(red[3], 0)
    local lime = block:coloured("#0f0").colour
    t.eq(lime[2], 1)
    local ok, err = pcall(function() return block:coloured("notacolour") end)
    t.eq(ok, false)
    t.eq(tostring(err):find("a CSS colour name", 1, true) ~= nil, true)
    local svg = block:svg_text({ stroke = "red", background = "navy" })
    t.eq(svg:lower():find("#ff0000", 1, true) ~= nil, true)
  end)

  t.test("profile and edge colours", function()
    local rect = bs.Profile.rect(10, 4)
    t.eq(rect.colour, nil)
    local gold = rect:coloured("#cc9966")
    t.ok(all_near(gold.colour, { 0.8, 0.6, 0.4 }, 1e-12))
    t.eq(rect.colour, nil, "the original is untouched")
    t.ok(all_near(gold:translate(1, 1).colour, { 0.8, 0.6, 0.4 }, 1e-12), "carried by a move")
    t.raises(function() rect:coloured({ 2, 0, 0 }) end, "profile_coloured: r, g and b must be in 0%.%.1")
    t.eq(bs.Solid.extrude(gold, XY, 3).colour, nil, "a profile's colour stays 2D")

    local cube = bs.Solid.cuboid(10, 10, 10)
    t.eq(cube:edge_colour(0), nil)
    t.eq(#cube:edge_polyline_colours(), 0, "no edge paint: nothing to colour")
    local all_gold = cube:edges_coloured("#cc9966")
    local two = all_gold:edges_coloured({ 0.2, 0.4, 1 }, { cube.edge_rows[1], 5 })
    t.ok(all_near(two:edge_colour(5), { 0.2, 0.4, 1 }, 1e-12), "the edge's own")
    t.ok(all_near(two:edge_colour(1), { 0.8, 0.6, 0.4 }, 1e-12), "the all-edges colour")
    t.ok(all_near(two:translate(1, 0, 0):edge_colour(5), { 0.2, 0.4, 1 }, 1e-12))
    -- An empty list colours no edge: it must not become null and colour everything.
    t.ok(all_near(all_gold:edges_coloured({ 1, 0, 0 }, {}):edge_colour(0), { 0.8, 0.6, 0.4 }, 1e-12),
      "an empty list coloured an edge")
    t.raises(function() cube:edges_coloured("#f00", { 12 }) end,
      "edges_coloured: edge 12 is not one of the solid's 12")
    t.raises(function() cube:edge_colour(12) end, "edge_colour: edge 12 is not one of the solid's 12")
    local colours = two:edge_polyline_colours()
    t.eq(#colours, #two:edge_polylines())
    local any_blue = false
    for _, c in ipairs(colours) do
      t.ok(c == false or all_near(c, { 0.8, 0.6, 0.4 }, 1e-12) or all_near(c, { 0.2, 0.4, 1 }, 1e-12))
      if c ~= false and all_near(c, { 0.2, 0.4, 1 }, 1e-12) then any_blue = true end
    end
    t.ok(any_blue, "no polyline read back the edge-specific colour")
    -- One edge painted, no all-edges colour: every other polyline is on no coloured edge.
    local one = cube:edges_coloured({ 0.2, 0.4, 1 }, { 5 })
    local painted, unpainted = 0, 0
    for _, c in ipairs(one:edge_polyline_colours()) do
      if c == false then
        unpainted = unpainted + 1
      else
        t.ok(all_near(c, { 0.2, 0.4, 1 }, 1e-12), "a painted polyline read back another colour")
        painted = painted + 1
      end
    end
    t.ok(painted >= 1, "the painted edge's polyline came back unpainted")
    t.ok(unpainted >= 1, "an unpainted polyline came back as a colour, not false")
    t.raises(function() two:edge_polyline_colours(-1) end,
      "edge_polyline_colours: tolerance must be positive and finite")
  end)

  t.test("a pin sits on a face picked and framed directly", function()
    local plate = bs.Solid.extrude(plate_outline(), XY, 6)
    local pin = bs.Solid.cylinder(4, 10):place(plate:face_frame(plate:faces():max(bs.Z):one()))
    t.near(pin.bounds[1][3], 6, 1e-6, "the pin sits on the top face")
    t.eq(bs.Solid.cuboid(1, 1, 1):translate(1, 2, 3).face_count, 6)
    t.ok(bs.Solid.revolve(bs.Profile.rect(2, 2):translate(5, 0), { { 0, 0, 0 }, { 0, 1, 0 } }, pi * 2).face_count > 0)
  end)

  t.test("a Frame is built, checked and passed where twelve numbers go", function()
    t.ok(same(bs.Frame.xy():values(), XY))
    t.ok(same(bs.Frame.xz():values(), { 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0 }))
    t.ok(same(bs.Frame.yz():values(), { 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0 }))
    t.eq(bs.Frame.xy()[12], 1, "frame[i] reads the twelve numbers")
    t.ok(bs.Frame.at({ 1, 2, 3 }, { 0, 0, 7 }) == bs.Frame.xy({ 1, 2, 3 }))
    t.ok(bs.Frame.at({ 0, 0, 0 }, { 0, -1, 0 }) == bs.Frame.xz())
    t.ok(bs.Frame.at({ 0, 0, 0 }, { 2, 0, 0 }) == bs.Frame.yz())
    local f = bs.Frame.at({ 0, 0, 0 }, { 0, 0, -1 }, { 1, 1, 5 })
    local h = math.sqrt(0.5)
    t.ok(all_near(f.x, { h, h, 0 }) and all_near(f.y, { h, -h, 0 }))
    t.ok(same(f.z, { 0, 0, -1 }))
    t.ok(bs.Frame.xy():offset(5) == bs.Frame.xy({ 0, 0, 5 }))
    t.ok(all_near(bs.Frame.xz():offset(2).origin, { 0, -2, 0 }))
    t.ok(same(bs.Frame.xy():translate(1, 2, 3).origin, { 1, 2, 3 }))
    t.ok(bs.Frame({ 0, 0, 0 }, { 3, 0, 0 }, { 0, 2, 0 }, { 0, 0, 9 }) == bs.Frame.xy(), "normalised")
    t.ok(is_build_error(t.raises(function() bs.Frame.new({ 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 0, 1 }) end, "not square")))
    t.raises(function() bs.Frame.new({ 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, -1 }) end, "left%-handed")
    t.raises(function() bs.Frame.at({ 0, 0, 0 }, { 0, 0, 0 }) end, "no direction")
    t.raises(function() bs.Frame.at({ 0, 0, 0 }, { 0, 0, 1 }, { 0, 0, -2 }) end, "along the normal")
    t.ok(tostring(bs.Frame.xy()):match("^Frame%(origin="))
    local lid = bs.Solid.extrude(bs.Profile.rect(10, 4), bs.Frame.xy({ 0, 0, 5 }), 2)
    t.ok(all_near(lid.bounds[1], { -5, -2, 5 }) and all_near(lid.bounds[2], { 5, 2, 7 }))
    local wall = bs.Solid.extrude(bs.Profile.rect(10, 4), bs.Frame.xz({ 0, 3, 0 }), 1)
    t.near(wall.bounds[1][2], 2, 1e-9)
    t.near(wall.bounds[2][2], 3, 1e-9)
    local top = bs.Frame.of(lid:face_frame(lid:faces():max(bs.Z):one()))
    t.near(top.origin[3], 7, 1e-9)
    t.ok(all_near(top.z, { 0, 0, 1 }))
    -- Four triples go wherever twelve numbers do.
    t.eq(bs.Solid.extrude(bs.Profile.rect(1, 1), { { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }, 1).face_count, 6)
    t.raises(function() bs.Solid.extrude(bs.Profile.rect(1, 1), { 0, 0, 0 }, 1) end, "frame: expected 12 numbers, got 3")
  end)

  t.test("sweep, loft, taper and open sheets", function()
    local sp = bs.SweepPath.at({ 0, 0, 0 }):line_to({ 0, 0, 20 }):arc({ 10, 0, 20 }, { 0, 1, 0 }, pi / 2)
    t.ok(bs.Solid.sweep(bs.Profile.circle(2), XY, sp).face_count > 0)
    t.ok(bs.Solid.sweep_open(bs.Profile.path({ -2, 0 }):line_to(2, 0):end_open(), XY, sp).face_count > 0)
    sp:close()
    sp:close()
    t.raises(function() sp:line_to({ 1, 1, 1 }) end, "sweep_path: closed")
    t.raises(function() bs.Solid.sweep(bs.Profile.circle(2), XY, sp) end, "sweep_path: closed")
    local up = { 0, 0, 10, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
    t.ok(bs.Solid.loft(bs.Profile.rect(10, 10), XY, bs.Profile.polygon({ { -2, -3 }, { 3, -2 }, { 2, 3 }, { -3, 2 } }), up).face_count > 0)
    t.ok(bs.Solid.loft_open(bs.Profile.path({ 0, 0 }):line_to(10, 0):end_open(), XY,
      bs.Profile.path({ 0, 0 }):line_to(10, 0):end_open(), up).face_count > 0)
    t.eq(bs.Solid.extrude_tapered(bs.Profile.rect(10, 10), XY, 5, 0.1).face_count, 6)
    local sheet = bs.Solid.extrude_open(bs.Profile.path({ 0, 0 }):line_to(10, 0):end_open(), XY, 5)
    t.ok(sheet.face_count >= 1)
    t.ok(bs.Solid.extrude_open_tapered(bs.Profile.path({ 0, 0 }):line_to(10, 0):end_open(), XY, 5, 0.1).face_count >= 1)
    t.ok(sheet:extrude_faces(2).face_count > sheet.face_count)
    t.ok(bs.Solid.revolve_open(bs.Profile.path({ 5, 0 }):line_to(6, 0):end_open(), { { 0, 0, 0 }, { 0, 1, 0 } }, pi).face_count >= 1)
    t.ok(bs.Solid.revolve(bs.Profile.rect(2, 2):translate(5, 0), { 0, 0, 0, 0, 1, 0 }, pi).face_count > 0)
    t.eq(getmetatable(bs.SweepPath({ 0, 0, 0 })), bs.SweepPath)
  end)

  t.test("watertightness is checked, and a bad tolerance raises the library reason", function()
    local cube = bs.Solid.cuboid(2, 2, 2)
    t.eq(cube:is_watertight(), true)
    t.eq(cube:leaked_edges(), 0)
    t.eq(cube:unpaired_edges(), 0)
    local sheet = bs.Solid.extrude_open(bs.Profile.rect(4, 4), XY, 2)
    t.eq(sheet:is_watertight(), false)
    t.ok(sheet:leaked_edges(0.05) > 0)
    t.ok(sheet:unpaired_edges(0.05) > 0)
    t.raises(function() cube:leaked_edges(-1) end, "^leaked_edges: tolerance must be positive and finite")
    t.raises(function() cube:unpaired_edges(-1) end, "^unpaired_edges: ")
  end)

  t.test("two circles hit twice, a tangent touches, an overlap runs", function()
    local crossing = bs.Profile.circle(5):hits(bs.Profile.circle(5):translate(6, 0))
    t.eq(#crossing, 2)
    local ys = { crossing[1].start[2], crossing[2].start[2] }
    table.sort(ys)
    t.near(ys[1], -4, 1e-12)
    t.near(ys[2], 4, 1e-12)
    for _, h in ipairs(crossing) do
      t.eq(getmetatable(h), bs.Hit)
      t.eq(getmetatable(h.a_start), bs.Spot)
      t.eq(h.run, false)
      t.eq(h.touch, false)
      t.near(h.start[1], 3, 1e-12)
      t.eq(h.start[3], 0)
      t.eq(h["end"][2], h.start[2])
      t.eq(h.a_start.loop_index, 0)
      t.eq(h.a_start.face, bs.NONE)
      -- (3, 4) is t 0.2952 on the first circle's upper arc, 0.7048 on the moved one's
      local ta, tb = 0.7048, 0.2952
      if h.start[2] > 0 then ta, tb = tb, ta end
      t.near(h.a_start.t, ta, 1e-3)
      t.near(h.b_start.t, tb, 1e-3)
    end
    local touched = bs.Profile.circle(5):hits(bs.Profile.path({ -10, 5 }):line_to(10, 5):end_open())
    t.eq(#touched, 1)
    t.eq(touched[1].touch, true)
    t.eq(touched[1].run, false)
    local runs = 0
    for _, h in ipairs(bs.Profile.rect(10, 10):hits(bs.Profile.rect(10, 10):translate(5, 0))) do
      if h.run then runs = runs + 1 end
    end
    t.eq(runs, 2)
    t.raises(function() bs.Profile.circle(1):hits(bs.Profile.circle(2), -1) end,
      "profile_hits: tolerance must be positive and finite")
    t.eq(#bs.Profile.circle(1):hits(bs.Profile.circle(2):translate(10, 0)), 0)
  end)

  t.test("every edge carries its exact curve", function()
    local function norm(v) return math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3]) end
    local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
    -- A cylinder's rims are circles of its radius about a cap centre, in a unit frame, a whole turn each.
    local cyl = bs.Solid.cylinder(5, 3)
    local rims = {}
    for _, e in ipairs(cyl.edge_rows) do if e.kind == "circle" then rims[#rims + 1] = e.curve end end
    t.ok(#rims >= 2)
    for _, c in ipairs(rims) do
      t.ok(getmetatable(c) == bs.Curve)
      t.eq(c.kind, "circle")
      t.near(c.radius, 5, 1e-9)
      t.near(c.radius2, 5, 1e-9)
      t.near(c.origin[1], 0, 1e-9)
      t.near(c.origin[2], 0, 1e-9)
      t.ok(math.min(math.abs(c.origin[3]), math.abs(c.origin[3] - 3)) < 1e-9)
      t.near(norm(c.x), 1, 1e-9)
      t.near(norm(c.y), 1, 1e-9)
      t.near(dot(c.x, c.y), 0, 1e-9)
      t.near(math.abs(c.t1 - c.t0), 2 * math.pi, 1e-9)
      t.eq(c.degree, 0)
      t.eq(#c.knots, 0)
      t.eq(#c.poles, 0)
      t.eq(c.weights, nil)
      t.ok(tostring(c):find("^Curve%('circle', origin=%(") ~= nil)
    end
    -- A cuboid's edges are lines: `origin + x` is the far end, both ends its own vertices.
    for _, e in ipairs(bs.Solid.cuboid(2, 4, 6).edge_rows) do
      local c = e.curve
      t.eq(c.kind, "line")
      t.eq(c.t0, 0)
      t.eq(c.t1, 1)
      local far = { c.origin[1] + c.x[1], c.origin[2] + c.x[2], c.origin[3] + c.x[3] }
      local at_origin, at_far = false, false
      for _, s in ipairs(e.segments) do
        for _, p in ipairs(s) do
          local d0 = { p[1] - c.origin[1], p[2] - c.origin[2], p[3] - c.origin[3] }
          local d1 = { p[1] - far[1], p[2] - far[2], p[3] - far[3] }
          if norm(d0) < 1e-9 then at_origin = true end
          if norm(d1) < 1e-9 then at_far = true end
        end
      end
      t.ok(at_origin and at_far)
      t.eq(c.radius, 0)
      t.ok(norm(c.y) == 0 and norm(c.z) == 0)
    end
    -- A closed spline extruded: its wall's seam edge is the NURBS itself.
    local square = { { 0, 0 }, { 10, 0 }, { 10, 10 }, { 0, 10 } }
    local loop = bs.Solid.extrude(bs.Profile.spline(square, 3, nil, true), XY, 2)
    local splines = {}
    for _, e in ipairs(loop.edge_rows) do if e.kind == "nurbs" then splines[#splines + 1] = e.curve end end
    t.ok(#splines > 0)
    for _, c in ipairs(splines) do
      t.eq(c.kind, "nurbs")
      t.eq(c.degree, 3)
      t.eq(#c.knots, #c.poles + c.degree + 1)
      t.eq(#c.poles[1], 3)
      t.eq(c.weights, nil)
      t.ok(c.knots[c.degree + 1] <= c.t0 and c.t0 < c.t1 and c.t1 <= c.knots[#c.poles + 1])
    end
    -- A kernel shape's edges all have an exact curve.
    for _, solid in ipairs({ cyl, loop, bs.Solid.sphere(2) }) do
      for _, e in ipairs(solid.edge_rows) do t.ok(e.curve ~= nil) end
    end
  end)

  t.test("a tube swept through itself reports its crossing, a cube nothing", function()
    local tol = 1e-3
    -- A thin rectangle swept open along a path that comes back across its own start: a line
    -- to (10, 0, 0), a 270-degree turn about (10, 3, 0), a line down to (7, -5, 0) -- through
    -- the first leg at (7, 0). The profile's x along world y, its y along world z.
    local back = bs.SweepPath.at({ 0, 0, 0 }):line_to({ 10, 0, 0 }):arc({ 10, 3, 0 }, { 0, 0, 1 }, 1.5 * math.pi):line_to({ 7, -5, 0 })
    local tube = bs.Solid.sweep_open(bs.Profile.rect(0.2, 5), { 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0 }, back)
    local phases = {}
    local found = tube:self_intersections(tol, function(phase) phases[phase] = true end)
    t.ok(getmetatable(found) == bs.Intersection)
    t.ok(#found.chains > 0)
    t.ok(phases.mesh)
    local faces = tube.face_count
    for _, c in ipairs(found.chains) do
      t.ok(c.faces[1] ~= c.faces[2] and c.faces[1] < faces and c.faces[2] < faces)
      t.ok(c.curve ~= nil)
      t.eq(c.curve.kind, "line")
      for _, p in ipairs(c.points) do
        t.ok(math.abs(p[1] - 7) <= 0.1 + tol and math.abs(p[2]) <= 0.1 + tol and math.abs(p[3]) <= 2.5 + tol)
      end
    end
    local clean = bs.Solid.cuboid(4, 6, 8):self_intersections(tol)
    t.eq(#clean.chains, 0)
    t.eq(#clean.overlaps, 0)
    t.raises(function() tube:self_intersections(-1.0) end, "self_intersect: tolerance must be positive and finite")
  end)

  t.test("check finds a tube through itself, its free edges for a cut, nothing wrong with two cubes", function()
    local tol = 1e-3
    local back = bs.SweepPath.at({ 0, 0, 0 }):line_to({ 10, 0, 0 }):arc({ 10, 3, 0 }, { 0, 0, 1 }, 1.5 * math.pi):line_to({ 7, -5, 0 })
    local tube = bs.Solid.sweep_open(bs.Profile.rect(0.2, 5), { 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0 }, back)
    local cube = bs.Solid.cuboid(1, 1, 1)
    t.eq(#cube:check(), 0)
    t.eq(#cube:check(bs.Solid.sphere(2), "join", tol), 0)
    local phases = {}
    local alone = tube:check(nil, nil, tol, function(phase) phases[phase] = true end)
    t.ok(phases.health and phases.mesh)
    t.ok(#alone > 0)
    for _, f in ipairs(alone) do
      t.ok(getmetatable(f) == bs.Finding)
      t.eq(f.kind, "self_intersection")
      t.eq(f.argument, 0)
      t.ok(f.index ~= nil and f.other ~= nil and f.index ~= f.other and f.size > 0.1)
    end
    local as_cut = tube:check(cube, "cut", tol)
    local open = 0
    for _, f in ipairs(as_cut) do
      t.eq(f.argument, 0)
      if f.kind == "open" then
        open = open + 1
        t.ok(f.other ~= nil and f.size > 0)
      end
    end
    t.ok(open > 0)
    local tool_open = false
    for _, f in ipairs(cube:check(tube, "trim", tol)) do
      if f.kind == "open" and f.argument == 1 then tool_open = true end
    end
    t.ok(tool_open)
    local short = false
    for _, f in ipairs(bs.Solid.cuboid(4, 4, 0.01):check(nil, nil, 0.05)) do
      if f.kind == "short_edge" and f.index ~= nil and f.other == nil and f.size < 0.05 then short = true end
    end
    t.ok(short)
    t.raises(function() cube:check(cube, "union") end,
      'check: unknown operation "union" %(join, cut, common, split_sheet, trim, merge or intersect%)')
    t.raises(function() cube:check(nil, nil, -1.0) end, "check: tolerance must be positive and finite")
  end)

  t.test("check names the corners a boolean would weld as a merge vertex on the pair", function()
    local tol = 1e-3
    local d = 0.4 * tol
    local block = bs.Solid.cuboid(4, 4, 4)
    local corner = block:translate(4 + d, 4 + d, 4 + d)
    local phases = {}
    local found = block:check(corner, "join", tol, function(phase) phases[phase] = true end)
    t.ok(phases.pairs)
    t.eq(#found, 1)
    local f = found[1]
    t.eq(f.kind, "merge_vertex")
    t.eq(f.argument, 0)
    local a, b = block:vertex_ref(f.index), corner:vertex_ref(f.other)
    local apart = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
    t.ok(math.abs(apart - f.size) < 1e-12 and math.abs(f.size - d * math.sqrt(3)) < 1e-9)
    t.eq(#block:check(block:translate(4, 4, 4), nil, tol), 0)
  end)

  t.test("two crossed pipes intersect on ellipse chains, coaxial pipes overlap on their wall", function()
    local tol = 1e-3
    local function off_a(p) return math.abs(math.sqrt(p[1] * p[1] + p[2] * p[2]) - 1) end
    local function off_b(p) return math.abs(math.sqrt(p[1] * p[1] + (p[3] - 3) * (p[3] - 3)) - 1) end
    -- Two equal pipes crossing at right angles: `a` up z, `b` along y through a's middle.
    local a = bs.Solid.cylinder(1, 6)
    local b = bs.Solid.cylinder(1, 6):rotate({ 0, 0, 3, 1, 0, 0 }, math.pi / 2)
    local phases = {}
    local found = a:intersect(b, tol, function(phase) phases[phase] = true end)
    t.ok(getmetatable(found) == bs.Intersection)
    -- Two analytic pipes must take the exact route, which reports only "meet" (a
    -- fallback would add the mesh route's "mesh" .. "curve").
    t.ok(phases.meet)
    t.ok(not phases.mesh and not phases.cull and not phases.cross and not phases.snap and not phases.curve)
    t.ok(#found.chains >= 2)
    t.eq(#found.overlaps, 0)
    local ellipses = 0
    for _, c in ipairs(found.chains) do
      t.ok(getmetatable(c) == bs.Chain)
      t.ok(type(c.closed) == "boolean" and type(c.tangent) == "boolean")
      t.ok(c.faces[1] >= 0 and c.faces[1] < a.face_count and c.faces[2] >= 0 and c.faces[2] < b.face_count)
      t.ok(#c.points >= 2 and #c.points[1] == 3)
      for _, p in ipairs(c.points) do t.ok(off_a(p) < 50 * tol and off_b(p) < 50 * tol) end
      if c.curve ~= nil then
        t.ok(getmetatable(c.curve) == bs.Curve)
        t.ok(c.curve.kind == "ellipse" or c.curve.kind == "nurbs")
        if c.curve.kind == "ellipse" then
          ellipses = ellipses + 1
          local cv, tt = c.curve, (c.curve.t0 + c.curve.t1) / 2   -- the curve's own point, mid-chain
          local q = {}
          for k = 1, 3 do q[k] = cv.origin[k] + cv.x[k] * cv.radius * math.cos(tt) + cv.y[k] * cv.radius2 * math.sin(tt) end
          t.ok(off_a(q) < 50 * tol and off_b(q) < 50 * tol)
        end
      end
      t.ok(tostring(c):find("^Chain%(points=") ~= nil)
    end
    t.ok(ellipses > 0)
    -- Apart: nothing, and not an error. A bad tolerance is refused in the kernel's words.
    local apart = a:intersect(b:translate(10, 0, 0))
    t.eq(#apart.chains, 0)
    t.eq(#apart.overlaps, 0)
    t.raises(function() a:intersect(b, -1.0) end, "intersect: tolerance must be positive and finite")
    -- Two coaxial pipes overlapping in height share a wall band: rings on that wall.
    local lower = bs.Solid.cylinder(1, 4)
    local upper = bs.Solid.cylinder(1, 4):translate(0, 0, 2)
    local shared = lower:intersect(upper, tol)
    t.ok(#shared.overlaps >= 1)
    local o = shared.overlaps[1]
    t.ok(getmetatable(o) == bs.Overlap)
    t.ok(o.faces[1] >= 0 and o.faces[1] < lower.face_count and o.faces[2] >= 0 and o.faces[2] < upper.face_count)
    t.ok(#o.loops >= 1)
    for _, ring in ipairs(o.loops) do
      t.ok(#ring >= 3)
      for _, p in ipairs(ring) do t.ok(off_a(p) < 50 * tol and p[3] >= 2 - 50 * tol and p[3] <= 4 + 50 * tol) end
    end
    t.eq(tostring(o), ("Overlap(faces=(%d, %d), loops=%d)"):format(o.faces[1], o.faces[2], #o.loops))
  end)

  t.test("boxes_apart on the 45 degree case", function()
    -- Two unit boxes (bounds_box.rs's own fixture), the second turned 45 degrees about
    -- z: corner to face apart along x by more than sqrt(2) + 1 -> apart; closer -> not
    -- apart, even though their world AABBs already overlap there.
    local unit = bs.Box({ -1, -1, -1 }, { 1, 1, 1 })
    local identity = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
    local function rot_z(degrees, origin)
      local r = math.rad(degrees)
      return { origin[1], origin[2], origin[3], math.cos(r), math.sin(r), 0, -math.sin(r), math.cos(r), 0, 0, 0, 1 }
    end
    t.ok(bs.boxes_apart(unit, identity, unit, rot_z(45, { 2.5, 0, 0 })))
    t.ok(not bs.boxes_apart(unit, identity, unit, rot_z(45, { 2.3, 0, 0 })))
    t.ok(unit:move(identity):overlaps(unit:move(rot_z(45, { 2.3, 0, 0 }))))
    t.ok(not bs.boxes_apart(unit, identity, unit, { 2, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }))
  end)

  t.test("the collider finds overlapping parts and rebuilds the overlap", function()
    local xy0 = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
    local a = bs.Solid.cuboid(2, 2, 2)
    local b = bs.Solid.cuboid(2, 2, 2):translate(1, 0, 0)
    local collider = bs.Collider({ a, b }, 0.05)
    t.eq(collider.group_count, 2)
    local stats0 = collider.stats
    t.eq(stats0.considered, 0)
    local hits = collider:check({ xy0, xy0 })
    t.eq(#hits, 1)
    local hit = hits[1]
    t.ok(getmetatable(hit) == bs.CollisionHit)
    t.ok(hit.overlap and hit.kind == "overlap" and hit.text == "")
    t.eq(hit.a, 0)
    t.eq(hit.b, 1)
    t.ok(hit.depth > 0)
    t.ok(#hit.positions > 0 and #hit.positions[1] == 3)
    t.ok(#hit.normals == #hit.positions)
    local overlap = hit:solid()
    t.ok(getmetatable(overlap) == bs.Solid and overlap.face_count > 0)
    local stats1 = collider.stats
    t.eq(stats1.considered, 1)
    t.ok(stats1.confirmed + stats1.closed_form + stats1.meshed >= 1)
    -- apart: no hits, sharing the group's own frame count
    local far = collider:check({ xy0, { 100, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } })
    t.eq(#far, 0)
    collider:close()
    t.raises(function() collider:check({ xy0, xy0 }) end, "collider: closed")
  end)

  t.test("a collision hit's solid survives the collider closing", function()
    -- solid() keeps the collisions handle (not the collider) alive: closing the
    -- collider itself must not take the hit's own rebuild with it.
    local xy0 = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
    local a = bs.Solid.cuboid(2, 2, 2)
    local b = bs.Solid.cuboid(2, 2, 2):translate(1, 0, 0)
    local collider = bs.Collider({ a, b })
    local hits = collider:check({ xy0, xy0 })
    collider:close()
    t.eq(#hits, 1)
    local overlap = hits[1]:solid()
    t.ok(overlap.face_count > 0)
  end)

  t.test("the collider refuses a part that is not a closed solid", function()
    local sheet = bs.Solid.cuboid(2, 2, 2):face_sheet(0)
    t.raises(function() bs.Collider({ sheet }) end, "collider_new: part 0 is not a closed solid")
  end)

  t.test("the collider refuses a short groups list", function()
    local a = bs.Solid.cuboid(2, 2, 2)
    local b = bs.Solid.cuboid(2, 2, 2):translate(1, 0, 0)
    t.raises(function() bs.Collider({ a, b }, 0.05, { 0 }) end,
      "Collider: groups must have one entry per solid %(2 solids, 1 groups%)")
  end)

  -- ---- clash: test_cadaclysm_blacksmith.py's test_clash_* trimmed to the marshalling, plus the
  -- edge rows (an edge against an edge, and an edge against a face, so a swap of the two sides shows).

  -- The frame at (x, y, z), axes along the world's.
  local function at(x, y, z) return { x, y or 0, z or 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 } end

  local function near_point(p, q, tolerance)
    for i = 1, 3 do
      if math.abs(p[i] - q[i]) > tolerance then return false end
    end
    return true
  end

  t.test("clash: balls within the clearance are too close", function()
    local collider = bs.Collider({ bs.Solid.sphere(1), bs.Solid.sphere(1) }, 1e-3)
    local rows = collider:clash({ at(0), at(2.5) }, 1)
    t.eq(#rows, 1)
    local r = rows[1]
    t.ok(getmetatable(r) == bs.Clash)
    t.eq(r.a, 0)
    t.eq(r.b, 1)
    t.eq(r.kind, "too_close")
    t.ok(math.abs(r.distance - 0.5) <= 1e-3, "distance " .. r.distance)
    t.eq(r.kind_a, "face")
    t.eq(r.kind_b, "face")
    t.eq(type(r.index_a), "number")
    t.eq(type(r.index_b), "number")
    t.eq(r.edge_a, nil)
    t.eq(r.edge_b, nil)
    t.ok(math.abs(r.on_a[1] - 1) <= 2e-3, "on_a " .. table.concat(r.on_a, ", "))
    t.ok(math.abs(r.on_b[1] - 1.5) <= 2e-3, "on_b " .. table.concat(r.on_b, ", "))
    t.eq(r.text, "")
    t.eq(r.depth, 0)
    t.eq(type(r.refined), "boolean")
    t.eq(tostring(r), ("Clash(a=0, b=1, kind='too_close', distance=%.9g)"):format(r.distance))
    t.eq(#collider:clash({ at(0), at(2.5) }, 0.25), 0)
  end)

  t.test("clash: boxes face to face touch and intersect on the shared face", function()
    local collider = bs.Collider({ bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2) })
    local rows = collider:clash({ at(0), at(2) })
    t.eq(#rows, 1)
    local r = rows[1]
    t.eq(r.kind, "touching")
    t.ok(r.distance <= 1e-3, "distance " .. r.distance)
    t.raises(function() r:solid() end, "^clashes_solid: pair %(0, 1%) is not penetrating")
    local x = r:intersect()
    t.ok(getmetatable(x) == bs.Intersection)
    t.eq(#x.overlaps, 1)
    local ring = x.overlaps[1].loops[1]
    t.ok(#ring >= 3)
    local area = 0
    for i, p in ipairs(ring) do
      t.ok(math.abs(p[1] - 1) <= 1e-3, "x " .. p[1])
      local q = ring[i % #ring + 1]
      area = area + p[2] * q[3] - q[2] * p[3]
    end
    t.near(math.abs(area) / 2, 4, 1e-6, "the shared face's area")
  end)

  t.test("clash: interpenetrating boxes report the depth and outlive the collider", function()
    local collider = bs.Collider({ bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2) })
    local rows = collider:clash({ at(0), at(1.75) })
    collider:close()
    t.eq(#rows, 1)
    local r = rows[1]
    rows = nil
    collectgarbage()
    collectgarbage()
    t.eq(r.kind, "penetrating")
    t.ok(math.abs(r.depth - 0.25) < 1e-9, "depth " .. r.depth)
    t.eq(r.distance, 0)
    t.eq(r.kind_a, "none")
    t.eq(r.kind_b, "none")
    t.eq(r.index_a, nil)
    t.eq(r.index_b, nil)
    t.eq(r.edge_a, nil)
    t.eq(r.edge_b, nil)
    t.near(r:solid():mass().volume, 1, 1e-6, "the overlap's volume")
    t.ok(getmetatable(r:intersect()) == bs.Intersection)
  end)

  t.test("clash: the one-shot indexes the second set, and one set with allowed", function()
    local a0, a1 = bs.Solid.sphere(1), bs.Solid.sphere(1):translate(2.05, 0, 0)
    local b0, b1 = bs.Solid.sphere(1):translate(0, 2.5, 0), bs.Solid.sphere(1):translate(10, 0, 0)
    local two = bs.clash({ a0, a1 }, { b0, b1 }, 1, 1e-3)
    t.eq(#two, 1)
    t.eq(two[1].a, 0)
    t.eq(two[1].b, 0)
    t.eq(two[1].kind, "too_close")
    t.ok(math.abs(two[1].distance - 0.5) <= 1e-3, "distance " .. two[1].distance)
    local one = bs.clash({ a0, a1 }, nil, 1, 1e-3)
    t.eq(#one, 1)
    t.eq(one[1].a, 0)
    t.eq(one[1].b, 1)
    t.eq(#bs.clash({ a0, a1 }, nil, 1, 1e-3, { 0, 1 }), 0)
  end)

  t.test("clash: refusals carry the call's prefix", function()
    local a, b = bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2)
    local collider = bs.Collider({ a, b })
    t.raises(function() collider:clash({ at(0), at(1.75) }, -1) end, "^collider_clash: clearance %-1")
    t.raises(function() collider:clash({ at(0) }) end, "^collider_clash: 1 frames for 2 groups")
    t.raises(function() collider:clash({ at(0), at(1.75) }, 0, { 2, 2 }) end, "^collider_clash: share %(2, 2%)")
    t.eq(collider:clash({ at(0), at(1.75) })[1].kind, "penetrating")
    collider:close()
    t.raises(function() bs.clash({ a, b }, nil, -1) end, "^clash: clearance %-1")
    t.raises(function() bs.clash({ a, b }, nil, 0, 0.05, { 5, 0 }) end,
      "^clash: allowed pair %(5, 0%) names a part out of range")
    t.raises(function() bs.clash({ a, b }, nil, 0, 0.05, { 0, 1, 2 }) end, "^clash: allowed is 3 numbers, not pairs$")
    for _, bad in ipairs({ { -1, 0 }, { 0, 2 ^ 32 }, { 0, 0.5 }, { 0, "x" } }) do
      t.raises(function() bs.clash({ a, b }, nil, 0, 0.05, bad) end, "^clash: allowed pair %(.*%) is not two indices$")
    end
    t.raises(function() bs.clash({ a, b }, {}) end, "^clash: an empty set$")
  end)

  -- ---- swept clash: test_cadaclysm_blacksmith.py's test_swept_clash_* trimmed to the marshalling.
  -- A 2-cube moving along x from -5 to 5 through a 2-cube at the origin meets it at t = 0.3 and
  -- leaves at 0.7, at a relative speed of 10 a segment.

  local SWEPT_TOL, SWEPT_RES = 1e-3, 1e-3
  local function through() return { { at(-5), at(0) }, { at(5), at(0) } } end

  -- The time `got` within the first-time tolerance of `want`, and an end within the resolution.
  local function near_start(got, want) return math.abs(got - want) <= SWEPT_TOL / 10 + 1e-9 end
  local function near_end(got, want) return math.abs(got - want) <= SWEPT_RES + SWEPT_TOL / 10 end

  t.test("swept clash: a cube through a cube", function()
    local collider = bs.Collider({ bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2) }, SWEPT_TOL)
    local rows = collider:swept_clash(through())
    collider:close()
    collectgarbage()
    collectgarbage()
    t.eq(#rows, 1)
    local r = rows[1]
    t.ok(getmetatable(r) == bs.SweptClash)
    t.ok(getmetatable(r.first) == bs.Clash)
    t.eq(r.a, 0)
    t.eq(r.b, 1)
    t.ok(near_start(r.first_time, 0.3), "first_time " .. r.first_time)
    t.eq(#r.intervals, 1)
    local span = r.intervals[1]
    t.eq(span[1], r.first_time)
    t.ok(near_end(span[2], 0.7), "end " .. span[2])
    t.eq(r.first.a, 0)
    t.eq(r.first.b, 1)
    t.eq(r.first.kind, "touching")
    t.eq(tostring(r), ("SweptClash(a=0, b=1, first_time=%.9g, kind='touching', intervals={{%.9g, %.9g}})")
      :format(r.first_time, span[1], span[2]))
    -- the first row keeps its own handle: the collider is gone, the contact still rebuilds
    t.raises(function() r.first:solid() end, "^clashes_solid: pair %(0, 1%) is not penetrating")
    local x = r.first:intersect()
    t.eq(#x.overlaps, 1)
    for _, loop in ipairs(x.overlaps[1].loops) do
      for _, p in ipairs(loop) do t.ok(math.abs(p[1] + 1) <= 2 * SWEPT_TOL, "x " .. p[1]) end
    end
  end)

  t.test("swept clash: there and back is two intervals", function()
    local collider = bs.Collider({ bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2) }, SWEPT_TOL)
    local poses = through()
    poses[3] = { at(-5), at(0) }
    local rows = collider:swept_clash(poses)
    collider:close()
    t.eq(#rows, 1)
    local spans = rows[1].intervals
    t.eq(#spans, 2)
    for i, want in ipairs({ { 0.3, 0.7 }, { 1.3, 1.7 } }) do
      t.ok(near_start(spans[i][1], want[1]), ("interval %d starts at %.9g"):format(i, spans[i][1]))
      t.ok(near_end(spans[i][2], want[2]), ("interval %d ends at %.9g"):format(i, spans[i][2]))
    end
  end)

  t.test("swept clash: a miss is seen only within the clearance", function()
    local collider = bs.Collider({ bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2) }, SWEPT_TOL)
    local passing = { { at(-5, 2.5), at(0) }, { at(5, 2.5), at(0) } }
    t.eq(#collider:swept_clash(passing, 0.4), 0)
    local rows = collider:swept_clash(passing, 0.6)
    collider:close()
    t.eq(#rows, 1)
    t.eq(rows[1].first.kind, "too_close")
    local d = rows[1].first.distance
    t.ok(0.5 - SWEPT_TOL <= d and d <= 0.6, "distance " .. d)
    t.eq(#rows[1].intervals, 1)
  end)

  t.test("swept clash: a pair starting inside rebuilds the overlap at its first time", function()
    -- the cubes share a 0.25 slab at t = 0, then a moves clear
    local collider = bs.Collider({ bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2) }, SWEPT_TOL)
    local rows = collider:swept_clash({ { at(1.75), at(0) }, { at(5), at(0) } })
    collider:close()
    t.eq(#rows, 1)
    t.eq(rows[1].first_time, 0)
    t.eq(rows[1].first.kind, "penetrating")
    t.near(rows[1].first:solid():mass().volume, 1, 1e-6, "the overlap's volume")
  end)

  t.test("swept clash: the one-shot indexes the second set, and one set with allowed", function()
    -- set a still at the origin and at y = 20; set b carried along x through them
    local a0, a1 = bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2):translate(0, 20, 0)
    local b0, b1 = bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2)
    local still = { { at(0), at(0) }, { at(0), at(0) } }
    local moving = { { at(-5), at(-5, 20) }, { at(5), at(5, 20) } }
    local two = bs.swept_clash({ a0, a1 }, still, { b0, b1 }, moving, nil, SWEPT_TOL)
    t.eq(#two, 2)
    for i, r in ipairs(two) do
      t.eq(r.a, i - 1)
      t.eq(r.b, i - 1)
      t.eq(r.first.a, i - 1)
      t.eq(r.first.b, i - 1)
      t.ok(near_start(r.first_time, 0.3), "first_time " .. r.first_time)
    end
    local one_poses = { { at(0), at(-5) }, { at(0), at(5) } }
    local one = bs.swept_clash({ a0, b0 }, one_poses, nil, nil, nil, SWEPT_TOL)
    t.eq(#one, 1)
    t.eq(one[1].a, 0)
    t.eq(one[1].b, 1)
    t.eq(#bs.swept_clash({ a0, b0 }, one_poses, nil, nil, nil, SWEPT_TOL, nil, nil, { 0, 1 }), 0)
  end)

  t.test("swept clash: refusals carry the call's prefix", function()
    local a, b = bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2)
    local collider = bs.Collider({ a, b }, SWEPT_TOL)
    local first_only = { through()[1] }
    t.raises(function() collider:swept_clash(first_only) end, "^collider_swept_clash: 1 poses, at least 2 are needed")
    t.raises(function() collider:swept_clash({ { at(0) }, { at(0) } }) end, "^collider_swept_clash: 1 frames for 2 groups")
    t.raises(function() collider:swept_clash({ { at(0), at(0) }, { at(0) } }) end,
      "^collider_swept_clash: 1 frames for 2 groups$")
    t.raises(function() collider:swept_clash(through(), 0, 0) end, "^collider_swept_clash: resolution 0")
    t.raises(function() collider:swept_clash(through(), 0, 1e-3, 0) end,
      "^collider_swept_clash: max_steps must be at least 1")
    t.raises(function() collider:swept_clash(through(), -1) end, "^collider_swept_clash: clearance %-1")
    t.raises(function() collider:swept_clash(through(), 0, 1e-3, 100000, { 2, 2 }) end,
      "^collider_swept_clash: share %(2, 2%)")
    t.eq(#collider:swept_clash(through()), 1)
    collider:close()
    local still = { { at(0) }, { at(0) } }
    t.raises(function() bs.swept_clash({ a }, still, { b }) end, "^swept_clash: others and other_poses go together$")
    t.raises(function() bs.swept_clash({ a }, still, nil, still) end, "^swept_clash: others and other_poses go together$")
    t.raises(function() bs.swept_clash({ a }, still, { b }, { still[1] }) end, "^swept_clash: 2 poses for set a, 1 for set b$")
    t.raises(function() bs.swept_clash({ a }, still, { b }, { { at(0) }, { at(0), at(0) } }) end,
      "^swept_clash: pose 1 of set b has 2 frames for 1 parts$")
    t.raises(function() bs.swept_clash({ a }, still, {}, { {}, {} }) end, "^swept_clash: an empty set$")
    t.raises(function() bs.swept_clash({ a, b }, through(), nil, nil, 0, 0.05, 1e-3, 100000, { 5, 0 }) end,
      "^swept_clash: allowed pair %(5, 0%) names a part out of range")
    t.raises(function() bs.swept_clash({ a, b }, through(), nil, nil, 0, 0.05, 1e-3, 100000, { 0, 1, 2 }) end,
      "^swept_clash: allowed is 3 numbers, not pairs$")
    for _, bad in ipairs({ { -1, 0 }, { 0, 2 ^ 32 }, { 0, 0.5 }, { 0, "x" } }) do
      t.raises(function() bs.swept_clash({ a, b }, through(), nil, nil, 0, 0.05, 1e-3, 100000, bad) end,
        "^swept_clash: allowed pair %(.*%) is not two indices$")
    end
    t.raises(function() bs.swept_clash({ a, b }, through(), nil, nil, 0, 0.05, 1e-3, 0) end,
      "^swept_clash: max_steps must be at least 1")
    t.raises(function() bs.swept_clash({ a, b }, first_only) end, "^swept_clash: 1 poses, at least 2 are needed")
  end)

  -- ---- an assembly's swept clash: test_cadaclysm_blacksmith.py's test_assembly_* swept tests
  -- trimmed to the marshalling, on its rig: a `base` plate on link `ground`; an `arm`,
  -- cuboid(3, 0.2, 0.2) from the hinge out along x, on link `arm`, turning on `hinge` (revolute
  -- about z through the origin); a `carriage` far out on `slide` (cylindrical, two values); and
  -- two cubes in no link, held fixed: `chord` below the hinge, which the chord between the arm's
  -- end poses crosses and its arc never does, and `circle` on the arm's circle at 90 degrees.
  do
    local function rig_of(hand)
      local rig = bs.Assembly("rig")
      rig:place(bs.Solid.cuboid(1, 1, 0.4), at(0, 0, -1), "base")
      if hand == nil then
        rig:place(bs.Solid.cuboid(3, 0.2, 0.2), at(1.5), "arm")
      else
        rig:place(hand, at(1.5), "hand")
      end
      rig:place(bs.Solid.cuboid(0.4, 0.4, 0.4), at(0, -1.2), "chord")
      rig:place(bs.Solid.cuboid(0.4, 0.4, 0.4), at(0, 1.5), "circle")
      rig:place(bs.Solid.cuboid(0.4, 0.4, 0.4), at(20), "carriage")
      rig:link("ground", { "base" })
      rig:link("arm", { hand == nil and "arm" or "hand" })
      rig:link("carriage", { "carriage" })
      for _, j in ipairs({ { "hinge", "arm", "revolute" }, { "slide", "carriage", "cylindrical" } }) do
        rig:joint(j[1], "ground", j[2])
        rig:pair(j[1], j[3], at(0))
      end
      rig:base("ground")
      return rig
    end

    -- a `tip` cube on link `body`, and a `nub` well above it on `nubs`, turning on `turn`
    local function hand_of()
      local hand = bs.Assembly("hand")
      hand:place(bs.Solid.cuboid(0.4, 0.4, 0.4), at(0), "tip")
      hand:place(bs.Solid.cuboid(0.2, 0.2, 0.2), at(0, 0, 2), "nub")
      hand:link("body", { "tip" })
      hand:link("nubs", { "nub" })
      hand:joint("turn", "body", "nubs")
      hand:pair("turn", "revolute", at(0))
      return hand
    end

    -- the hinge at 0, 90 and 180 degrees, the carriage sliding 0, 0.5, 1 unturned; rows, so the
    -- hinge comes first
    local SWING = {
      { { "hinge", 0.0 }, { "slide", { 0.0, 0.0 } } },
      { { "hinge", math.pi / 2 }, { "slide", { 0.5, 0.0 } } },
      { { "hinge", math.pi }, { "slide", { 1.0, 0.0 } } },
    }

    -- The time the arm's leading face (y = 0.1 in its own frame) is `gap` from the circle cube's
    -- corner (0.2, 1.3), the first point it meets, in the first segment.
    local function circle_time(gap)
      local r, phi = math.sqrt(1.3 ^ 2 + 0.2 ^ 2), math.atan2(0.2, 1.3)
      return (math.acos((0.1 + gap) / r) - phi) / (math.pi / 2)
    end

    local function named_rows(names, rows)
      local out = {}
      for i, r in ipairs(rows) do out[i] = names[r.a + 1] .. " x " .. names[r.b + 1] end
      return table.concat(out, ", ")
    end

    t.test("assembly parts are listed depth first and escaped", function()
      local sub = bs.Assembly("pair")
      sub:place(bs.Solid.cuboid(1, 1, 1), at(0), "x")
      sub:place(bs.Solid.cuboid(1, 1, 1), at(2), "y")
      local top = bs.Assembly("top")
      top:place(bs.Solid.cuboid(1, 1, 1), at(0, 5), "p")
      top:place(sub, at(0), "a/b")
      top:place(bs.Solid.cuboid(1, 1, 1), at(0, 9), "q")
      t.eq(table.concat(top:parts(), "|"), "p|a\\/b/x|a\\/b/y|q")
      t.eq(#top:parts(), 4)
      t.eq(#bs.Assembly("empty"):parts(), 0)
    end)

    t.test("assembly swept clash sweeps the arc, not the chord", function()
      local rig = rig_of()
      local names = rig:parts()
      t.eq(table.concat(names, "|"), "base|arm|chord|circle|carriage")
      local rows = rig:swept_clash(SWING, { tolerance = SWEPT_TOL })
      t.eq(named_rows(names, rows), "arm x circle")
      local r = rows[1]
      t.ok(getmetatable(r) == bs.SweptClash)
      t.ok(getmetatable(r.first) == bs.Clash)
      local within, meets = circle_time(SWEPT_TOL), circle_time(0)
      t.ok(within - 1e-9 <= r.first_time and r.first_time <= meets + 1e-9,
        ("first_time %.9g outside [%.9g, %.9g]"):format(r.first_time, within, meets))
      -- a joint key as a list of names, a map, and a number as a one-value list read the same
      local again = {}
      for k, frame in ipairs(SWING) do
        again[k] = { { { "hinge" }, { frame[1][2] } }, { "slide", frame[2][2] } }
      end
      local same = rig:swept_clash(again, { tolerance = SWEPT_TOL })
      t.eq(#same, 1)
      t.eq(same[1].first_time, r.first_time)
      local maps = {}
      for k, frame in ipairs(SWING) do maps[k] = { hinge = frame[1][2], slide = frame[2][2] } end
      local mapped = rig:swept_clash(maps, { tolerance = SWEPT_TOL })
      t.eq(#mapped, 1)
      t.eq(mapped[1].first_time, r.first_time)
    end)

    t.test("assembly swept clash: first is at the posed frames", function()
      -- the arm starts at 1.5 rad, already through the circle cube: penetrating at time 0, and
      -- the overlap rebuilt from the first row lies inside the arm's box turned 1.5 about z
      local rig = rig_of()
      local rows = rig:swept_clash({
        { { "hinge", 1.5 }, { "slide", { 0, 0 } } }, { { "hinge", math.pi }, { "slide", { 0, 0 } } },
      }, { tolerance = SWEPT_TOL })
      t.eq(#rows, 1)
      t.eq(rows[1].a, 1)
      t.eq(rows[1].b, 3)
      t.eq(rows[1].first_time, 0)
      local got = rows[1].first:solid():bounds_box_at(SWEPT_TOL)
      local co, si = math.cos(1.5), math.sin(1.5)
      local want = bs.Solid.cuboid(3, 0.2, 0.2):translate(1.5, 0, 0):bounds_box_at(SWEPT_TOL)
        :move({ 0, 0, 0, co, si, 0, -si, co, 0, 0, 0, 1 })
      for k = 1, 3 do
        t.ok(want.lo[k] - 1e-6 <= got.lo[k] and got.hi[k] <= want.hi[k] + 1e-6,
          ("axis %d: got [%.9g, %.9g], want within [%.9g, %.9g]"):format(k, got.lo[k], got.hi[k], want.lo[k], want.hi[k]))
      end
      t.ok(got.lo[2] >= 1.3 - 4 * SWEPT_TOL and got.hi[2] <= 1.7 + 4 * SWEPT_TOL and got.hi[1] > got.lo[1],
        ("y [%.9g, %.9g], x [%.9g, %.9g]"):format(got.lo[2], got.hi[2], got.lo[1], got.hi[1]))
    end)

    t.test("assembly swept clash tests joined links only when asked", function()
      -- a pin on the arm's link inside a bore on the ground link, the hinge joining them
      local pinned = bs.Assembly("pinned")
      pinned:place(bs.Solid.cuboid(0.6, 0.6, 0.6), at(0), "bore")
      pinned:place(bs.Solid.cuboid(0.2, 0.2, 0.2), at(0), "pin")
      pinned:link("ground", { "bore" })
      pinned:link("arm", { "pin" })
      pinned:joint("hinge", "ground", "arm")
      pinned:pair("hinge", "revolute", at(0))
      local keys = { { hinge = 0.0 }, { hinge = 1.0 } }
      t.eq(#pinned:swept_clash(keys, { tolerance = SWEPT_TOL }), 0)
      local rows = pinned:swept_clash(keys, { tolerance = SWEPT_TOL, joined = true })
      t.eq(#rows, 1)
      t.eq(rows[1].a, 0)
      t.eq(rows[1].b, 1)
      t.eq(rows[1].first_time, 0)
      t.eq(#pinned:swept_clash(keys, { tolerance = SWEPT_TOL, joined = true, allowed = { 0, 1 } }), 0)
    end)

    t.test("assembly swept clash: a sub-assembly rides its placement's link", function()
      local rig = rig_of(hand_of())
      local names = rig:parts()
      t.eq(table.concat(names, "|"), "base|hand/tip|hand/nub|chord|circle|carriage")
      t.eq(named_rows(names, rig:swept_clash(SWING, { tolerance = SWEPT_TOL })), "hand/tip x circle")
    end)

    t.test("assembly swept clash refuses in the kernel's words", function()
      local rig = rig_of(hand_of())
      local two = { { hinge = 0.0 }, { hinge = 1.0 } }
      -- keyframes naming different joints, refused before C is called
      t.raises(function()
        rig:swept_clash({ { hinge = 0.0, slide = { 0, 0 } }, { hinge = 1.0, slide = { 0, 0 } }, { hinge = 2.0 } })
      end, "^swept_clash: joint 'slide' is in keyframe 0 and not in keyframe 2$")
      t.raises(function() rig:swept_clash({ { hinge = 0.0 }, { hinge = 1.0, slide = { 0, 0 } } }) end,
        "^swept_clash: joint 'slide' is in keyframe 1 and not in keyframe 0$")
      t.raises(function() rig:swept_clash({ { hinge = 0.0 }, { { "hinge", 1.0 }, { "hinge", 2.0 } } }) end,
        "^swept_clash: joint 'hinge' is given twice$")
      t.raises(function() rig:swept_clash({ { slide = { 0, 0 } }, { slide = { 1 } } }) end,
        "^swept_clash: joint 'slide' has 2 values in keyframe 0 and 1 in keyframe 1$")
      -- and the kernel's own refusals, passed on
      t.raises(function() rig:swept_clash({ { { { "hand", "turn" }, 0.0 } }, { { { "hand", "turn" }, 1.0 } } }) end,
        "^swept_clash: joint 'hand/turn' is in a sub%-assembly; a sweep moves this assembly's own joints$")
      t.raises(function() rig:swept_clash({ { elbow = 0.0 }, { elbow = 1.0 } }) end,
        "^swept_clash: no joint named 'elbow' in assembly 'rig' or under it$")
      t.raises(function() rig:swept_clash({ { hinge = { 0.0, 0.0 } }, { hinge = { 1.0, 1.0 } } }) end,
        "^swept_clash: joint 'hinge' takes 1 values, but 2 were given$")
      t.raises(function() rig:swept_clash({ two[1] }) end, "^swept_clash: 1 poses, at least 2 are needed$")
      t.raises(function() rig:swept_clash(two, { resolution = 0 }) end, "^swept_clash: resolution 0")
      t.raises(function() rig:swept_clash(two, { max_steps = 0 }) end, "^swept_clash: max_steps must be at least 1$")
      t.raises(function() rig:swept_clash(two, { allowed = { 9, 0 } }) end,
        "^swept_clash: allowed pair %(9, 0%) names a part out of range$")
      t.raises(function() rig:swept_clash(two, { allowed = { 0, 1, 2 } }) end,
        "^swept_clash: allowed is 3 numbers, not pairs$")
      t.raises(function() rig:swept_clash(two, { allowed = { 0, 0.5 } }) end,
        "^swept_clash: allowed pair %(.*%) is not two indices$")
      t.raises(function() rig:swept_clash(two, { ground = "wheel" }) end,
        "^swept_clash: assembly 'rig' has no link named 'wheel'$")
    end)
  end

  -- ---- wall thickness: test_cadaclysm_blacksmith.py's test_thickness_* / test_mesh_thickness_* trimmed
  -- to the marshalling.

  -- The face of body `body` whose reading at `p` lies at `p`.
  local function thickness_face_holding(gauge, solid, body, p)
    for f = 0, solid.face_count - 1 do
      local r = gauge:thickness_at(body, f, p, 100, 0.5)
      if r and near_point(r.point, p, 1e-9) then return f end
    end
    error("no face holds " .. table.concat(p, ", "))
  end

  local function thickness_tube()
    return bs.Solid.extrude(bs.Profile.circle(5):with_hole(bs.Profile.circle(4)), XY, 10)
  end

  t.test("thickness: a plate reads two at every cap vertex", function()
    local plate = bs.Solid.cuboid(10, 10, 2)
    local g = bs.ThicknessGauge({ plate })
    t.eq(getmetatable(g), bs.ThicknessGauge)
    t.eq(g.body_count, 1)
    t.eq(getmetatable(g).__len(g), 1)
    t.eq(g.tolerance, 0.01)
    local rows = g:thickness(10, 0.5)
    local mesh = g:mesh(0)
    local caps = 0
    for _, r in ipairs(rows) do
      t.eq(getmetatable(r), bs.Thickness)
      t.eq(r.body, 0)
      t.eq(type(r.vertex), "number")
      t.eq(#r.point, 3)
      local p = mesh.positions[r.vertex + 1]
      t.ok(p[1] == r.point[1] and p[2] == r.point[2] and p[3] == r.point[3], "the vertex indexes the mesh")
      t.ok(r.sphere == nil or type(r.sphere) == "number")
      if math.abs(math.abs(r.point[3]) - 1) < 1e-9 and math.abs(r.opposite[3] + r.point[3]) < 1e-9 then
        caps = caps + 1
        t.near(r.thickness, 2, 1e-9)
        t.near(r.exact_thickness, 2, 1e-9)
        t.near(r.exact_opposite[3], -r.point[3], 1e-9)
        t.eq(r.knife, false)
        t.eq(r.opposite_body, 0)
      end
    end
    t.ok(caps >= 8, "cap rows " .. caps)
    -- below the wall nothing reads; the sharp angle defaults to 0
    t.eq(#g:thickness(1), 0)
    t.eq(#g:thickness(10), #rows)
    t.ok(tostring(rows[1]):find("^Thickness%(") and tostring(g):find("^ThicknessGauge%(bodies=1"))
    g:close()
  end)

  t.test("thickness: the gauge mesh is a copy that matches the readings", function()
    local plate = bs.Solid.cuboid(10, 10, 2)
    local g = bs.ThicknessGauge({ plate })
    local m = g:mesh(0)
    t.eq(getmetatable(m), bs.ThicknessMesh)
    t.eq(#m.faces, #m.triangles)
    t.ok(#m.faces >= 12)
    t.eq(#m.normals, #m.positions)
    t.ok(#m.positions > 0)
    for _, n in ipairs(m.normals) do
      t.near(math.sqrt(n[1] * n[1] + n[2] * n[2] + n[3] * n[3]), 1, 1e-9)
    end
    for i, tri in ipairs(m.triangles) do
      t.eq(#tri, 3)
      for _, k in ipairs(tri) do t.ok(k >= 0 and k < #m.positions, "index in range") end
      t.ok(m.faces[i] >= 0 and m.faces[i] < plate.face_count)
    end
    local rows = g:thickness(100, 0.5)
    t.eq(#rows, #m.positions)
    for _, r in ipairs(rows) do
      local face
      for i, tri in ipairs(m.triangles) do
        if tri[1] == r.vertex or tri[2] == r.vertex or tri[3] == r.vertex then face = m.faces[i] break end
      end
      t.eq(face, r.face)
    end
    t.raises(function() g:mesh(1) end, "^thickness_gauge_mesh: no body 1 %-%- there are 1$")
    g:close()
    t.eq(#m.positions, #rows) -- copied out: the mesh outlives the gauge, which refuses once closed
    t.raises(function() g:mesh(0) end, "^thickness_gauge: closed$")
    t.ok(tostring(m):find("^ThicknessMesh%(vertices="))
  end)

  t.test("thickness: at a point reads one row with no vertex", function()
    local plate = bs.Solid.cuboid(10, 10, 2)
    local probe = { 1, 2, 1 }
    local g = bs.ThicknessGauge({ plate })
    local top = thickness_face_holding(g, plate, 0, probe)
    local r = g:thickness_at(0, top, probe, 100, 0.5)
    t.eq(getmetatable(r), bs.Thickness)
    t.eq(r.vertex, nil)
    t.eq(r.body, 0)
    t.eq(r.face, top)
    t.eq(r.opposite_body, 0)
    t.ok(r.point[1] == 1 and r.point[2] == 2 and r.point[3] == 1)
    t.near(r.thickness, 2, 1e-9)
    t.near(r.exact_thickness, 2, 1e-9)
    t.near(r.opposite[3], -1, 1e-9)
    t.near(r.exact_opposite[3], -1, 1e-9)
    t.near(r.sphere, 2, 2 * 0.01)
    t.eq(g:thickness_at(0, top, probe, 1, 0.5), nil) -- thicker than the maximum
    t.eq(g:thickness_at(0, top, probe, 100).thickness, r.thickness)
  end)

  t.test("thickness: at a face reads the plate and nil where nothing is found", function()
    local plate = bs.Solid.cuboid(10, 10, 2)
    local g = bs.ThicknessGauge({ plate })
    local top = thickness_face_holding(g, plate, 0, { 1, 2, 1 })
    local f = g:thickness_at_face(0, top, nil, 100)
    t.eq(getmetatable(f), bs.FaceThickness)
    t.near(f.thickness, 2, 1e-9)
    t.eq(f.uniform, true)
    t.near(f.min, 2, 1e-9)
    t.near(f.max, 2, 1e-9)
    local a = g:thickness_at_face(0, top, { 1, 2, 5 }, 100)
    t.near(a.thickness, 2, 1e-9)
    t.ok(a.min == a.max and a.uniform == true)
    t.eq(g:thickness_at_face(0, top, nil, 1), nil)
    t.eq(g:thickness_at_face(0, top, { 50, 2, 5 }, 100), nil)
    t.raises(function() g:thickness_at_face(0, top) end, "^thickness_gauge_face: the maximum is required$")
    -- the one-solid convenience: a gauge of its own
    local s = plate:thickness_at_face(top, nil, 100)
    t.eq(getmetatable(s), bs.FaceThickness)
    t.near(s.thickness, 2, 1e-9)
    t.eq(s.uniform, true)
    t.near(plate:thickness_at_face(top, { 1, 2, 5 }, 100, 0.05).thickness, 2, 1e-9)
    t.eq(plate:thickness_at_face(top, nil, 1), nil)
    t.ok(tostring(f):find("^FaceThickness%("))
  end)

  t.test("thickness: a ball past the maximum is nil", function()
    local wedge = bs.Solid.extrude(bs.Profile.polygon({ { 0, 0 }, { 10, 0 }, { 0, 10 } }), XY, 20)
    local probe = { 5, 0, 10 }
    local g = bs.ThicknessGauge({ wedge })
    local f = thickness_face_holding(g, wedge, 0, probe)
    local wide = g:thickness_at(0, f, probe, 100, 0.5)
    t.near(wide.sphere, 2 * 5 / (1 + math.sqrt(2)), 0.01)
    local narrow = g:thickness_at(0, f, probe, 4, 0.5)
    t.near(narrow.thickness, 5 / math.sqrt(2), 1e-9)
    t.eq(narrow.sphere, nil)
  end)

  t.test("thickness: two bodies read each other and the one-shot agrees", function()
    local slab = bs.Solid.extrude(bs.Profile.polygon({ { 0, 0 }, { 10, 0 }, { 10, 3 }, { 0, 1 } }), XY, 4)
    local tube = thickness_tube()
    local g = bs.ThicknessGauge({ slab, tube })
    t.eq(g.body_count, 2)
    local via = g:thickness(100, 0.5)
    local one = bs.thickness({ slab, tube }, 100, 0.5)
    t.eq(#one, #via)
    local forward, backward = false, false
    for i, r in ipairs(one) do
      local v = via[i]
      t.ok(r.body == v.body and r.vertex == v.vertex and r.face == v.face and r.thickness == v.thickness
        and r.opposite_body == v.opposite_body, "row " .. i)
      forward = forward or (r.body == 0 and r.opposite_body == 1)
      backward = backward or (r.body == 1 and r.opposite_body == 0)
    end
    t.ok(forward, "the slab reads the tube somewhere")
    t.ok(backward, "the tube reads the slab somewhere")
    t.eq(#bs.thickness({ slab }, 0.001), 0)
    t.ok(#bs.thickness({ slab }, 100, nil, 0.05) > 0)
  end)

  t.test("thickness: a body or face that is not a uint32 is refused, not wrapped", function()
    local plate = bs.Solid.cuboid(10, 10, 2)
    local g = bs.ThicknessGauge({ plate })
    local p = { 1, 2, 1 }
    for _, bad in ipairs({ -1, 0.5, 2 ^ 32, "1" }) do
      t.raises(function() g:thickness_at(bad, 0, p, 10) end, "^thickness_gauge_at: body ")
      t.raises(function() g:thickness_at(0, bad, p, 10) end, "^thickness_gauge_at: face ")
      t.raises(function() g:thickness_at_face(bad, 0, nil, 10) end, "^thickness_gauge_face: body ")
      t.raises(function() g:thickness_at_face(0, bad, nil, 10) end, "^thickness_gauge_face: face ")
      t.raises(function() g:mesh(bad) end, "^thickness_gauge_mesh: body ")
      t.raises(function() plate:thickness_at_face(bad, nil, 10) end, "^thickness_gauge_face: face ")
    end
    t.raises(function() g:mesh(0 / 0) end, "^thickness_gauge_mesh: body must be a whole number")
    g:close()
  end)

  local thickness_lower = { { { 0, 0, 0 }, { 0, 1, 0 }, { 1, 0, 0 } }, { { 0, 1, 2 } } }
  local thickness_upper = { { { 0, 0, 1 }, { 1, 0, 1 }, { 0, 1, 1 } }, { { 0, 1, 2 } } }

  t.test("mesh_thickness: two triangles one apart read one across", function()
    local meshes = { thickness_lower, thickness_upper }
    local rows = bs.mesh_thickness(meshes, 10, 0.5)
    t.eq(#rows, 6)
    local order = {}
    for i, r in ipairs(rows) do
      t.eq(getmetatable(r), bs.MeshThickness)
      t.near(r.thickness, 1, 1e-12)
      t.eq(r.knife, false)
      t.eq(r.opposite_mesh, 1 - r.mesh)
      t.eq(r.opposite_triangle, 0)
      local p = meshes[r.mesh + 1][1][r.vertex + 1]
      t.ok(r.point[1] == p[1] and r.point[2] == p[2] and r.point[3] == p[3], "point")
      t.near(r.opposite[3], 1 - r.point[3], 1e-12)
      t.ok(r.opposite[1] == r.point[1] and r.opposite[2] == r.point[2])
      order[i] = r.mesh .. ":" .. r.vertex
    end
    t.eq(table.concat(order, " "), "0:0 0:1 0:2 1:0 1:1 1:2")
    t.eq(#bs.mesh_thickness(meshes, 0.5, 0.5), 0) -- under the gap nothing
    t.eq(#bs.mesh_thickness({}, 1), 0)
    t.eq(#bs.mesh_thickness(meshes, 10), 6)
    t.ok(tostring(rows[1]):find("^MeshThickness%("))
  end)

  t.test("thickness: refusals carry the call's prefix", function()
    local plate = bs.Solid.cuboid(10, 10, 2)
    t.raises(function() bs.ThicknessGauge({ plate }, -1) end, "^thickness_gauge_new: the tolerance must be positive and finite")
    t.raises(function() bs.ThicknessGauge({ 5 }) end, "^thickness_gauge: expected a Solid")
    local g = bs.ThicknessGauge({ plate })
    t.raises(function() g:thickness(0) end, "^thickness_gauge_measure: the maximum must be positive and finite")
    t.raises(function() g:thickness() end, "^thickness_gauge_measure: the maximum is required$")
    t.raises(function() g:thickness(10, -0.1) end,
      "^thickness_gauge_measure: the sharp angle must be zero or positive and finite")
    t.raises(function() g:thickness_at(3, 0, { 1, 2, 1 }, 10) end, "^thickness_gauge_at: no body 3 %-%- there are 1$")
    t.raises(function() g:thickness_at(0, 99, { 1, 2, 1 }, 10) end,
      "^thickness_gauge_at: no face 99 %-%- the solid has 6 %(0 to 5%)$")
    t.raises(function() g:thickness_at(0, 0, { 1, 0 / 0, 1 }, 10) end, "^thickness_gauge_at: the point must be finite")
    t.raises(function() g:thickness_at(0, 0, { 1, 2 }, 10) end, "^thickness_gauge_at: a point is 3 numbers, got 2$")
    t.raises(function() g:thickness_at(0, 0, { 1, 2, "x" }, 10) end, "^thickness_gauge_at: a point is 3 numbers, got 'x'$")
    t.raises(function() g:thickness_at(0, 0, 5, 10) end, "^thickness_gauge_at: a point is 3 numbers, got 5$")
    t.raises(function() g:thickness_at_face(2, 0, nil, 10) end, "^thickness_gauge_face: no body 2 %-%- there are 1$")
    t.raises(function() g:thickness_at_face(0, 99, nil, 10) end,
      "^thickness_gauge_face: no face 99 %-%- the solid has 6 %(0 to 5%)$")
    t.raises(function() g:thickness_at_face(0, 0, { math.huge, 0, 1 }, 10) end,
      "^thickness_gauge_face: the point must be finite")
    t.raises(function() g:thickness_at_face(0, 0, { 1, 2 }, 10) end, "^thickness_gauge_face: a point is 3 numbers, got 2$")
    t.raises(function() g:thickness_at_face(0, 0, nil, 0) end,
      "^thickness_gauge_face: the maximum must be positive and finite")
    g:close()
    g:close() -- twice is a no-op
    t.eq(tostring(g), "ThicknessGauge(closed)")
    t.raises(function() g:thickness(10) end, "^thickness_gauge: closed$")
    t.raises(function() return g.body_count end, "^thickness_gauge: closed$")
    -- the conveniences refuse with the gauge call's own prefix
    t.raises(function() bs.thickness({ plate }, -1) end, "^thickness_gauge_measure: the maximum must be positive and finite")
    t.raises(function() bs.thickness({ plate }, 10, nil, 1 / 0) end,   -- NaN is unset
      "^thickness_gauge_new: the tolerance must be positive and finite")
    t.raises(function() plate:thickness_at_face(99, nil, 10) end, "^thickness_gauge_face: no face 99")
    t.raises(function() plate:thickness_at_face(0, nil) end, "^thickness_gauge_face: the maximum is required$")
    -- mesh_thickness: the kernel's refusals and the module's own
    local meshes = { thickness_lower, thickness_upper }
    local tri = { { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 } }
    t.raises(function() bs.mesh_thickness(meshes, 0) end, "^mesh_thickness: the maximum must be positive and finite")
    t.raises(function() bs.mesh_thickness(meshes, 10, -0.5) end,
      "^mesh_thickness: the sharp angle must be zero or positive and finite")
    t.raises(function() bs.mesh_thickness({ { { { 0, 0, 0 }, { 1, 0, 0 } }, { { 0, 1, 2 } } } }, 10) end,
      "^mesh_thickness: a triangle names a position past the mesh")
    t.raises(function() bs.mesh_thickness({ { { { 0, 0, 0 }, { 1, 0 / 0, 0 }, { 0, 1, 0 } }, { { 0, 1, 2 } } } }, 10) end,
      "^mesh_thickness: a mesh position is not finite")
    t.raises(function() bs.mesh_thickness({ thickness_lower, 5 }, 10) end,
      "^mesh_thickness: mesh 1 is not a %(positions, triangles%) pair$")
    t.raises(function() bs.mesh_thickness({ { tri } }, 10) end,
      "^mesh_thickness: mesh 0 is not a %(positions, triangles%) pair$")
    t.raises(function() bs.mesh_thickness({ { { { 0, 0, 0 }, { 1, 0 } }, { { 0, 1, 2 } } } }, 10) end,
      "^mesh_thickness: mesh 0 position 1 is not three numbers$")
    for _, bad in ipairs({ { 0, 1 }, { 0, 1, -2 }, { 0, 1, 2 ^ 32 }, { 0, 1, 0.5 }, { 0, 1, "x" } }) do
      t.raises(function() bs.mesh_thickness({ { tri, { bad } } }, 10) end,
        "^mesh_thickness: mesh 0 triangle 0 is not three indices$")
    end
    t.raises(function() bs.mesh_thickness(meshes) end, "^mesh_thickness: the maximum is required$")
  end)

  t.test("clash: an edge against an edge, and an edge against a face", function()
    local c = math.sqrt(0.5)
    local s = 0.1 * c
    local a, b = bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(2, 2, 2)
    local collider = bs.Collider({ a, b }, 1e-3)
    local rows = collider:clash({ at(0), { 2 + s, 2 + s, 0, c, -c, 0, 0.5, 0.5, c, -0.5, -0.5, c } }, 0.5)
    t.eq(#rows, 1)
    local r = rows[1]
    t.eq(r.kind, "too_close")
    t.ok(math.abs(r.distance - 0.1) <= 1e-3, "distance " .. r.distance)
    t.ok(near_point(r.on_a, { 1, 1, 0 }, 2e-3), "on_a " .. table.concat(r.on_a, ", "))
    t.eq(r.kind_a, "edge")
    t.eq(r.kind_b, "edge")
    t.eq(type(r.edge_a), "number")
    for _, seg in ipairs(a.edge_rows[r.edge_a + 1].segments) do
      for _, p in ipairs(seg) do
        t.ok(math.abs(p[1] - 1) <= 2e-3 and math.abs(p[2] - 1) <= 2e-3, "edge_a's point " .. table.concat(p, ", "))
      end
    end
    t.eq(type(r.edge_b), "number")
    t.ok(r.edge_b < #b.edge_rows, "edge_b " .. r.edge_b)

    -- A ball whose surface sits 0.2 off the box's x = 1, y = 1 edge: side a an edge, side b a
    -- face, the row as `Solid:closest` names the same pair.
    local d = 1 + 1.2 * c
    local box, ball = bs.Solid.cuboid(2, 2, 2), bs.Solid.sphere(1)
    local mixed = bs.Collider({ box, ball }, 1e-3):clash({ at(0), at(d, d, 0) }, 0.5)
    t.eq(#mixed, 1)
    local m = mixed[1]
    local want = box:closest(ball:translate(d, d, 0), 1e-3)
    t.eq(m.kind, "too_close")
    t.ok(math.abs(m.distance - 0.2) <= 1e-3, "distance " .. m.distance)
    t.eq(m.kind_a, "edge")
    t.eq(m.kind_b, "face")
    t.eq(m.kind_a, want.kind_a)
    t.eq(m.kind_b, want.kind_b)
    t.eq(m.index_a, want.index_a)
    t.eq(m.edge_a, want.edge_a)
    t.eq(m.index_b, want.index_b)
    t.eq(m.edge_b, nil)
    t.ok(near_point(m.on_a, want.on_a, 2e-3), "on_a " .. table.concat(m.on_a, ", "))
  end)

  t.test("a line through a cuboid hits twice and cuts three pieces", function()
    local box = bs.Solid.cuboid(10, 20, 30)
    local line = bs.Profile.path({ -20, 0 }):line_to(20, 0):end_open()
    local phases = {}
    local found = box:hits(line, XY, 0.05, function(phase) phases[phase] = true end)
    t.eq(getmetatable(found), bs.SolidHits)
    t.eq(tostring(found), "SolidHits(hits=2, pieces=3)")
    t.ok(phases.mesh and phases.pieces)
    for k, h in ipairs(found.hits) do
      t.eq(h.run, false)
      t.eq(h.touch, false)
      t.near(h.start[1], ({ -5, 5 })[k], 0.05)
      t.eq(h.a_start.segment, 0)
      t.eq(h.a_start.face, bs.NONE)
      t.ok(h.b_start.face ~= bs.NONE and h.b_start.u == h.b_start.u and h.b_start.v == h.b_start.v)
    end
    local p = found.pieces
    t.eq(getmetatable(p[2]), bs.Piece)
    t.eq(getmetatable(p[2].profile), bs.Profile)
    t.eq(p[1].inside, false)
    t.eq(p[2].inside, true)
    t.eq(p[3].inside, false)
    t.eq(p[1].start.t, 0)
    t.eq(p[3]["end"].t, 1)
    t.eq(p[1]["end"].t, p[2].start.t, "the pieces run head to tail")
    t.eq(p[2]["end"].t, p[3].start.t, "the pieces run head to tail")
    local b = bs.Solid.extrude_open(p[2].profile, XY, 1).bounds
    t.near(b[1][1], -5, 0.05, "the middle piece starts on the box")
    t.near(b[2][1], 5, 0.05, "the middle piece ends on the box")
    t.ok(bs.SweepPath.along(p[2].profile, XY, 0.05, true))
    -- A loop no hit cuts is one piece, outside here; an open sheet has no pieces.
    local far = box:hits(bs.Profile.circle(1), { 100, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    t.eq(#far.hits, 0)
    t.eq(#far.pieces, 1)
    t.eq(far.pieces[1].inside, false)
    local sheet = bs.Solid.face(bs.Profile.rect(20, 20), XY)
    local across = sheet:hits(bs.Profile.path({ 0, -20 }):line_to(0, 20):end_open(), { 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0 })
    t.ok(#across.hits >= 1)
    t.eq(#across.pieces, 0)
    t.raises(function() box:hits(line, XY, -1.0) end, "solid_profile_hits: tolerance must be positive and finite")
  end)

  t.test("two circles share one lens of arcs", function()
    local a = bs.Profile.circle(5)
    local b = bs.Profile.circle(5):translate(6, 0)
    local lenses = a:common(b)
    t.eq(#lenses, 1)
    t.eq(getmetatable(lenses[1]), bs.Profile)
    -- Four arcs (each circle's own seam stays a join) between two caps.
    t.eq(bs.Solid.extrude(lenses[1], XY, 1).face_count, 6)
    t.eq(#a:common(b:translate(100, 0)), 0)
    t.raises(function() a:common(b, -1) end, "profile_common: tolerance must be positive and finite")
  end)

  t.test("manifold is read off the topology of a solid and a sheet", function()
    local m = bs.Solid.cuboid(2, 2, 2).manifold
    t.eq(getmetatable(m), bs.Manifold)
    t.eq(m.faces, 6)
    t.eq(m.edges, 12)
    t.eq(m.vertices, 8)
    t.eq(m.boundary_edges, 0)
    t.eq(m.non_manifold_edges, 0)
    t.eq(m.non_manifold_vertices, 0)
    t.eq(m.is_manifold, true)
    t.eq(m.is_closed, true)
    local sheet = bs.Solid.extrude_open(bs.Profile.rect(4, 4), XY, 2).manifold
    t.eq(sheet.is_manifold, true)
    t.eq(sheet.is_closed, false)
    t.eq(sheet.boundary_edges, 8)
    t.ok(tostring(sheet):match("^Manifold%(faces=4, "), tostring(sheet))
  end)

  t.test("a face tells its round radius and chamfer distance", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local vertical = {}
    for _, e in ipairs(cube.edge_rows) do
      if e.is_line and math.abs(e.direction[3]) > 0.99 then vertical[#vertical + 1] = e end
    end
    local rounded = cube:fillet(vertical, 1.5)
    local zero, round, other = 0, 0, 0
    for f = 0, rounded.face_count - 1 do
      local r = rounded:face_round_radius(f)
      if r == 0 then zero = zero + 1 elseif math.abs(r - 1.5) < 1e-9 then round = round + 1 else other = other + 1 end
      t.eq(rounded:face_chamfer_distance(f), 0)
    end
    t.ok(zero > 0 and other == 0, "the radii are 0 and 1.5")
    t.eq(round, 4, "one round a vertical edge")
    local bevelled = cube:chamfer(vertical, 2.0)
    local bevels = 0
    for f = 0, bevelled.face_count - 1 do
      if math.abs(bevelled:face_chamfer_distance(f) - 2.0) < 1e-9 then bevels = bevels + 1 end
      t.eq(bevelled:face_round_radius(f), 0)
    end
    t.eq(bevels, 4)
    t.ok(is_build_error(t.raises(function() cube:face_round_radius(6) end, "face_round_radius: face 6 of 6")))
    t.raises(function() cube:face_chamfer_distance(6) end, "face_chamfer_distance: face 6 of 6")
  end)

  t.test("edges and isocurves come as Beziers", function()
    local cube = bs.Solid.cuboid(2, 2, 2)
    local edges = cube:edge_beziers()
    t.eq(#edges, 12 * 16, "one straight Bezier an edge")
    for k = 4, #edges, 4 do t.eq(edges[k], 1.0, "a line's weights are one") end
    t.eq(#cube:isocurve_beziers(4), 0, "a flat face draws no isocurve")
    local cylinder = bs.Solid.cylinder(1, 3)
    local rings = cylinder:isocurve_beziers(3)
    t.ok(#rings > 0 and #rings % 16 == 0)
    t.ok(#cylinder:isocurve_beziers(6) > #rings, "a denser grid draws more lines")
    -- A circle's Beziers are exact conics: some weight below one.
    local circles = cylinder:edge_beziers()
    local conic = false
    for k = 4, #circles, 4 do conic = conic or circles[k] < 0.99 end
    t.ok(conic, "a circle's weights dip below one")
    t.raises(function() cube:edge_beziers(-1) end, "tolerance must be positive and finite")
  end)

  t.test("mesh_file writes several solids in each format", function()
    local a, b = bs.Solid.cuboid(2, 2, 2), bs.Solid.cuboid(1, 1, 1):translate(5, 0, 0)
    local stl = bs.mesh_file({ a, b }, "stl")
    local b0, b1, b2, b3 = stl:byte(81, 84)
    t.eq(b0 + 256 * (b1 + 256 * (b2 + 256 * b3)), 24, "two boxes, twelve triangles each")
    t.eq(#stl, 84 + 50 * 24)
    local text = bs.mesh_file({ a, b }, "stl-ascii", { "plate", "pin" })
    t.ok(text:sub(1, 11) == "solid plate", text:sub(1, 40))
    local _, facets = text:gsub("facet normal", "")
    t.eq(facets, 24)
    local obj = bs.mesh_file({ a, b }, "obj", { "plate", "pin" })
    t.ok(obj:find("o plate", 1, true) and obj:find("o pin", 1, true))
    local glb = bs.mesh_file({ a, b }, "glb", nil, { { 1, 0, 0, 1, 0, 0.5 }, { 0, 0, 1, 0.5, 1, 0.2 } })
    t.eq(glb:sub(1, 4), "glTF")
    local gltf = bs.mesh_file({ a, b }, "gltf")
    local node_names = {}
    -- the top-level "nodes" (a scene's "nodes" lists indices, no names)
    for list in gltf:gmatch('"nodes"%s*:%s*(%b[])') do
      for name in list:gmatch('"name"%s*:%s*"([^"]*)"') do node_names[#node_names + 1] = name end
    end
    t.ok(same(node_names, { "Solid 1", "Solid 2" }), table.concat(node_names, ", "))
    t.eq(bs.mesh_file({ a, b }, "3mf"):sub(1, 4), "PK\3\4", "a 3MF is a zip package")
    local ply = bs.mesh_file({ a, b }, "ply")
    t.ok(ply:sub(1, 4) == "ply\n" and ply:find("binary_little_endian", 1, true), ply:sub(1, 40))
    t.ok(bs.mesh_file({ a, b }, "ply-ascii"):find("format ascii 1.0", 1, true), "the ASCII PLY's header")
    t.raises(function() bs.mesh_file({ a }, "step") end, 'mesh_file: format "step" is not one of')
    t.raises(function() bs.mesh_file({}, "stl") end, "mesh_file: no solids")
    t.raises(function() bs.mesh_file({ a }, "obj", { "a", "b" }) end, "2 names for 1 solids")
  end)

  t.test("split_sheet cuts a sheet along a solid's boundary", function()
    local sheet = bs.Solid.extrude_open(bs.Profile.rect(40, 40), XY, 20)
    t.eq(sheet.face_count, 4)
    local tool = bs.Solid.cuboid(10, 10, 10):translate(20, 0, 10)
    t.ok(sheet:split_sheet(tool).face_count > sheet.face_count, "the straddled wall comes out in more than one piece")
    local reported = {}
    sheet:split_sheet(tool, 0.05, function(phase, done, total) reported[#reported + 1] = { phase, done, total } end)
    t.ok(#reported > 0)
    for _, r in ipairs(reported) do t.ok(type(r[1]) == "string" and r[2] <= r[3]) end
    t.raises(function() sheet:split_sheet(tool, -1) end, "^split_sheet: ")
  end)

  t.test("extrude_between takes Slants or bare numbers, and Slant.of_plane reads a plane", function()
    local rect = bs.Profile.rect(80, 40)
    local between = bs.Solid.extrude_between(rect, XY, 0, bs.Slant.flat(6))
    local plain = bs.Solid.extrude(rect, XY, 6)
    t.eq(between.face_count, plain.face_count)
    t.ok(same(between.bounds[1], plain.bounds[1]) and same(between.bounds[2], plain.bounds[2]))
    local flat = bs.Slant.of_plane(XY, { 0, 0, 6 }, { 0, 0, 1 })
    t.eq(getmetatable(flat), bs.Slant)
    t.near(flat.at, 6, 1e-9)
    t.near(flat.grad[1], 0, 1e-9)
    t.near(flat.grad[2], 0, 1e-9)
    local e = t.raises(function() bs.Slant.of_plane(XY, { 0, 0, 6 }, { 1, 0, 0 }) end)
    t.eq(e.message, "slant_of_plane: the plane holds the sweep direction")
    t.raises(function() bs.Slant.of_plane(XY, { 0, 0 }, { 0, 0, 1 }) end, "point: expected 3 numbers")
    local shifted = rect:translate(40, 0)
    local sloped = bs.Solid.extrude_between(shifted, XY, bs.Slant.flat(0), bs.Slant(6, { 0.25, 0 }))
    t.near(sloped.bounds[1][3], 0, 1e-6)
    t.near(sloped.bounds[2][3], 26, 1e-6)
    t.eq(sloped:is_watertight(), true)
    t.raises(function() bs.Solid.extrude_between(rect, XY, 0, bs.Slant.new(6, { 0.25, 0 })) end, "^extrude_between: ")
    local walls = bs.Solid.extrude_open_between(shifted, XY, 0, bs.Slant.new(6, { 0.25, 0 }))
    t.eq(walls.face_count, bs.Solid.extrude_open(shifted, XY, 6).face_count)
    t.eq(walls:is_watertight(), false)
    t.eq(tostring(bs.Slant.new(6, { 0.25, 0 })), "Slant(6, (0.25, 0))")
  end)

  t.test("faces are made, taken, dropped and trimmed; profiles rounded and followed", function()
    local square = bs.Profile.rect(20, 20)
    local sheet = bs.Solid.face(square, XY)
    t.eq(sheet.face_count, 1)
    local peg = bs.Solid.extrude(bs.Profile.circle(4), { 0, 0, -6, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 12)
    local holed = sheet:trim(peg)
    local disc = sheet:trim(peg, "inside")
    t.eq(holed.face_count + disc.face_count, sheet.face_count * 2)
    t.ok(holed.bounds[2][1] > 9.9 and disc.bounds[2][1] < 4.1, "outside keeps the square, inside the disc")
    local reported = {}
    t.eq(sheet:trim(peg, "inside", 0.05, function(phase) reported[#reported + 1] = phase end).face_count, disc.face_count)
    t.ok(#reported > 0)
    t.raises(function() sheet:trim(peg:translate(100, 0, 0), "inside") end, "trim: nothing of the sheet lies inside the tool")
    t.raises(function() sheet:trim(peg, "both") end, "keep must be 'outside' or 'inside', not 'both'")
    local plate = bs.Solid.extrude(square, XY, 6)
    local top = plate:faces():max(bs.Z):one()
    t.eq(plate:face_sheet(top).face_count, 1)
    t.eq(plate:drop_faces({ 0, 1 }).face_count, plate.face_count - 2)
    t.raises(function() plate:face_sheet(6) end, "face_sheet: no face 6 %-%- the solid has 6 %(0 to 5%)")
    t.eq(bs.Solid.extrude(square:round(2), XY, 1).face_count, 10)
    t.eq(bs.Solid.extrude(square:round(2, { 1 }), XY, 1).face_count, 7)
    t.eq(bs.Solid.extrude(square:round(2, {}), XY, 1).face_count, 6, "nothing picked, nothing rounded")
    t.raises(function() square:round(30) end, "round: the radius 30 does not fit corner 0")
    local wave = bs.Profile.path({ 0, 0 }):bezier_to({ 20, 0 }, { 20, 20 }, { 40, 10 }):end_open()
    local along = bs.SweepPath.along(wave, XY, 0.01)
    local tube = bs.Solid.sweep(bs.Profile.circle(1), { 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0 }, along)
    t.ok(tube.face_count > 2 and tube.bounds[2][1] > 40 and tube.bounds[2][1] < 41, "a tube to the end of the curve")
    along:close()
    t.raises(function() bs.SweepPath.along(wave, XY, -1) end, "along: the tolerance must be positive and finite")
  end)

  t.test("a profile turns about an axis drawn beside it, and loose loops make a plate", function()
    local plate = bs.Profile.polygon({ { -8, 0 }, { -5, 0 }, { -5, 10 }, { -8, 10 } })
    local quarter = bs.Solid.revolve_in_plane(plate, XY, { 0, 0 }, { 0, 1 }, pi / 2)
    local lo, hi = quarter.bounds[1], quarter.bounds[2]
    t.near(lo[1], -8, 1e-6)
    t.near(hi[1], 0, 1e-6)
    t.near(lo[3], 0, 1e-6)
    t.near(hi[3], 8, 1e-6)
    local e = t.raises(function() bs.Solid.revolve_in_plane(plate, XY, { -6, 0 }, { -6, 1 }, 1) end)
    t.eq(e.message, "revolve_in_plane: the profile crosses the axis")
    t.eq(bs.Solid.revolve_open_in_plane(bs.Profile.path({ 5, 0 }):line_to(5, 10):end_open(), XY, { 0, 0 }, { 0, 1 }, pi).face_count, 1)
    t.eq(bs.Solid.extrude(bs.Profile.from_loops({ bs.Profile.circle(4), bs.Profile.rect(30, 30) }), XY, 2).face_count, 8)
    e = t.raises(function() bs.Profile.from_loops({ bs.Profile.rect(30, 30), bs.Profile.circle(4):translate(100, 0) }) end)
    t.eq(e.message, "from_loops: loop 1 lies outside loop 0")
  end)

  t.test("a regular polygon and a spline, open and closed", function()
    t.eq(bs.Solid.extrude(bs.Profile.regular_polygon({ 0, 0 }, 10, 6), XY, 2).face_count, 8)
    local square = { { 0, 0 }, { 10, 0 }, { 10, 10 }, { 0, 10 } }
    local loop = bs.Solid.extrude(bs.Profile.spline(square, 3, nil, true), XY, 2)
    t.eq(loop.face_count, 3)
    t.ok(loop:is_watertight())
    t.eq(bs.Solid.extrude_open(bs.Profile.spline(square, 3, { 1, 2, 2, 1 }), XY, 2).face_count, 1)
    local e = t.raises(function() bs.Profile.regular_polygon({ 0, 0 }, 10, 2) end)
    t.eq(e.message, "profile_regular_polygon: a polygon has at least 3 sides, not 2")
    -- A five-pointed star: ten walls and two caps.
    local star = bs.Solid.extrude(bs.Profile.star({ 0, 0 }, 10, 4, 5), XY, 2)
    t.eq(star.face_count, 12)
    t.ok(star:is_watertight())
    e = t.raises(function() bs.Profile.star({ 0, 0 }, 10, 10, 5) end)
    t.eq(e.message, "profile_star: the inner radius must be under the outer")
    -- A count the C call's uint32_t cannot hold is refused before it, never wrapped
    -- (2^32 + 6 would be a hexagon); so is a count that is not whole.
    for _, n in ipairs({ -1, 2 ^ 32 + 6 }) do
      e = t.raises(function() bs.Profile.regular_polygon({ 0, 0 }, 10, n) end)
      t.eq(e.message, ("profile_regular_polygon: sides is out of range: %.14g"):format(n))
      e = t.raises(function() bs.Profile.star({ 0, 0 }, 10, 4, n) end)
      t.eq(e.message, ("profile_star: points is out of range: %.14g"):format(n))
    end
    e = t.raises(function() bs.Profile.regular_polygon({ 0, 0 }, 10, 6.5) end)
    t.eq(e.message, "profile_regular_polygon: sides must be a whole number, got 6.5")
  end)

  t.test("text is set as profiles with curved walls", function()
    -- An `i` is two shapes and an `o` one; the `o` extrudes to a watertight ring
    -- whose walls meet the caps on splines: the font's curves are kept.
    local word = bs.Profile.text("io", 10)
    t.eq(#word, 3)
    local ring = bs.Solid.extrude(word[3], XY, 2)
    t.ok(ring:is_watertight())
    local spline = false
    for _, edge in ipairs(ring.edge_rows) do
      if edge.kind == "nurbs" then spline = true end
    end
    t.ok(spline)
    -- An unknown family sets in the bundled face; the same face as bytes sets the same letter.
    local unknown = bs.Profile.text("g", 10, "No Such Family Anywhere")
    t.eq(#unknown, 1)
    local font = t.fixture("crates/cadaclysm-text/fonts/LiberationSans-Regular.ttf")
    if font then
      local file = assert(io.open(font, "rb"))
      local bytes = file:read("*a")
      file:close()
      local by_bytes = bs.Profile.text("g", 10, nil, nil, nil, nil, nil, bytes)
      t.eq(bs.Solid.extrude(by_bytes[1], XY, 1).face_count, bs.Solid.extrude(unknown[1], XY, 1).face_count)
    end
    t.eq(#bs.Profile.text("", 10), 0)
    local e = t.raises(function() bs.Profile.text("x", 0) end)
    t.eq(e.message, "profile_text: the size must be positive and finite")
    e = t.raises(function() bs.Profile.text("x", 10, nil, nil, nil, nil, nil, "not a font") end)
    t.eq(e.message, "profile_text: the font bytes are not a font")
  end)

  t.test("mesh and edge views own their tessellation: a re-mesh, bounds_at, edge_polyline_colours and the solid's close leave them reading the same numbers", function()
    local ball = bs.Solid.sphere(5)
    local positions, normals, indices = ball:mesh(0.05)
    t.ok(positions.pointer ~= nil)
    local x, y, z = positions:row(0)
    t.near(math.sqrt(x * x + y * y + z * z), 5, 0.06, "a vertex on the sphere")
    local nx, ny, nz = normals:row(0)
    t.near(nx * nx + ny * ny + nz * nz, 1, 1e-4, "a unit normal")
    local last = indices:get(indices.size - 1)
    t.ok(last < positions.shape[1], "indices count from zero into the vertices")
    t.eq(positions.pointer[3], positions:get(3), "the raw pointer reads what get does")
    local kept = indices:copy()
    t.eq(#kept, indices.size)
    local kept_p0, kept_n0, kept_i0 = positions:get(0), normals:get(0), indices:get(0)
    -- The same tolerance again is a fresh held tessellation of its own.
    local again = ball:mesh(0.05)
    t.eq(again.size, positions.size)
    t.eq(positions:get(0), again:get(0))
    t.ok(positions.valid)
    -- Another tolerance re-meshes the solid's own cache; the views held above own their
    -- tessellation, so nothing about them changes.
    local coarse = ball:mesh(0.5)
    t.ok(coarse.size < positions.size, "coarser is fewer vertices")
    t.ok(positions.valid)
    t.eq(positions:get(0), kept_p0)
    t.eq(indices:get(0), kept_i0)
    t.eq(normals:get(0), kept_n0)
    -- Back at 0.05 is yet another held tessellation of its own: the earlier ones read on.
    local back = ball:mesh(0.05)
    t.eq(positions:get(0), kept_p0)
    t.ok(coarse.valid)
    t.eq(back.size, again.size)
    -- bounds_at and edge_polylines mesh the solid's own cache too; views already held
    -- ignore it.
    local runs = ball:edge_polylines(0.05)
    t.ok(back.valid, "the same tolerance keeps reading fine")
    ball:bounds_at(0.2)
    t.ok(back.valid, "bounds_at at another tolerance does not touch a view already held")
    for _, r in ipairs(runs) do t.ok(r.valid) end
    local box = bs.Solid.cuboid(10, 10, 10)
    local edges = box:edge_polylines(0.05)
    t.eq(#edges, 12)
    local points = 0
    for _, r in ipairs(edges) do
      t.ok(r.shape[1] >= 2)
      local ax = r:row(0)
      t.near(math.abs(ax), 5, 1e-6, "an edge of the box runs along its surface")
      points = points + r.shape[1]
    end
    t.ok(#edges[1]:copy() == edges[1].size)
    -- edge_polyline_colours reads the solid's own cache too, at another tolerance, even
    -- where the solid has no edge paint at all (the branch that copies out an empty
    -- colour list): the view held from edge_polylines above owns its own tessellation and
    -- keeps reading regardless.
    local edge0_first = edges[1]:get(0)
    t.ok(edges[1].valid)
    box:edge_polyline_colours(0.5)
    t.ok(edges[1].valid,
      "edge_polyline_colours at a new tolerance touched the earlier edge_polylines view")
    t.eq(edges[1]:get(0), edge0_first)
    -- Closing the solid does not touch a view already held: it owns its tessellation, not
    -- the solid's.
    box:close()
    t.eq(edges[1]:get(0), edge0_first)
    t.ok(edges[1].valid)
    t.eq(#kept, indices.size)
    t.raises(function() box:mesh() end, "solid: closed")
  end)

  t.test("mesh64/bounds_at64 agree with their float twins, from the same cache and generation", function()
    local ball = bs.Solid.sphere(5)
    local p32, n32, i32 = ball:mesh(0.05)
    local p64, n64, i64 = ball:mesh64(0.05)
    t.eq(p64.dtype, "float64")
    t.eq(n64.dtype, "float64")
    t.eq(i64.dtype, "uint32")
    t.eq(p64.shape[1], p32.shape[1])
    t.eq(i64.size, i32.size)
    -- mesh64's index view is the very same tessellation's, so the same generation.
    t.eq(i64:get(0), i32:get(0))
    local x64, y64, z64 = p64:row(0)
    local x32, y32, z32 = p32:row(0)
    t.eq(tonumber(ffi.cast("float", x64)), x32)
    t.eq(tonumber(ffi.cast("float", y64)), y32)
    t.eq(tonumber(ffi.cast("float", z64)), z32)
    local lo64, hi64 = ball:bounds_at64(0.05)[1], ball:bounds_at64(0.05)[2]
    local lo32, hi32 = ball:bounds_at(0.05)[1], ball:bounds_at(0.05)[2]
    for k = 1, 3 do
      t.near(lo64[k], lo32[k], 1e-6)
      t.near(hi64[k], hi32[k], 1e-6)
    end
    -- Another tolerance re-meshes the solid's own cache; mesh64's held tessellation is its
    -- own and keeps reading.
    local kept_p64_0 = p64:get(0)
    ball:mesh(0.5)
    t.eq(p64:get(0), kept_p64_0)
    t.ok(p64.valid)
    ball:close()
    t.raises(function() ball:mesh64() end, "solid: closed")
  end)

  t.test("mesh64/bounds_at64 keep coordinates far from the origin that mesh()/bounds_at cannot", function()
    local far = bs.Solid.cuboid(2, 2, 2):translate(1000000.123456789, -2600000.987654321, 450.5)
    local p64, _, i64 = far:mesh64(0.05)
    local p32, _, i32 = far:mesh(0.05)
    t.eq(i64.size, i32.size)
    t.eq(p64.shape[1], p32.shape[1])
    local kept_y, saw_unfloatable = nil, false
    for i = 0, p64.shape[1] - 1 do
      local _, y = p64:row(i)
      if math.abs(y - (-2600000.987654321 - 1)) < 1e-6 then kept_y = y end
      if math.abs(tonumber(ffi.cast("float", y)) - y) > 1e-3 then saw_unfloatable = true end
    end
    t.ok(kept_y ~= nil, "mesh64 lost the far low-y corner")
    t.ok(saw_unfloatable, "mesh64 carries no coordinate float cannot hold, so this test cannot tell mesh64 from mesh widened")
    local lo64 = far:bounds_at64(0.05)[1]
    local lo32 = far:bounds_at(0.05)[1]
    t.near(lo64[2], -2600001.987654321, 1e-6, "bounds_at64 lost the far corner")
    t.ok(math.abs(lo64[2] - lo32[2]) > 1e-3, "bounds_at64 agrees with bounds_at narrowed to the bit, so it is not exact where float is not")
    far:close()
  end)

  t.test("a view keeps its tessellation alive under collection pressure", function()
    local positions, _, indices = bs.Solid.sphere(3):mesh(0.1)   -- the solid itself is dropped
    local views = {}
    for i = 1, 300 do
      local s = bs.Solid.cuboid(1, 1, 1):translate(i, 0, 0)
      if i % 50 == 0 then views[#views + 1] = { s:mesh(0.1) } end
      bs.Profile.rect(1, 1)
      bs.SweepPath.at({ 0, 0, 0 }):line_to({ 0, 0, 1 })
    end
    for _ = 1, 3 do collectgarbage() end
    t.ok(positions.valid)
    local x, y, z = positions:row(0)
    t.near(math.sqrt(x * x + y * y + z * z), 3, 0.11)
    t.eq(#indices:copy(), indices.size)
    for i, v in ipairs(views) do
      local vx = v[1]:row(0)
      t.near(vx, 50 * i, 0.5 + 1e-6, "the moved cube's first vertex")
    end
    views = nil
    positions, indices = nil, nil
    for _ = 1, 3 do collectgarbage() end
    t.eq(bs.Solid.cuboid(1, 1, 1).face_count, 6, "the library is fine after the collector freed everything")
  end)

  t.test("a progress callback that raises fails the call, not the process", function()
    local box = bs.Solid.cuboid(10, 10, 10)
    local calls = 0
    local e = t.raises(function()
      box:join(bs.Solid.cuboid(5, 5, 5):translate(5, 0, 0), 0.05, function()
        calls = calls + 1
        error("stop here")
      end)
    end, "stop here")
    t.eq(calls, 1, "the callback is not called again once it raised")
    t.ok(not is_build_error(e), "the callback's own error, not a BuildError")
    t.eq(box:join(bs.Solid.cuboid(5, 5, 5):translate(5, 0, 0), 0.05).face_count > 0, true)
    -- Many calls with a callback: every callback slot is given back.
    for _ = 1, 50 do box:shell(1, { 0 }, 1e-6, function() end) end
    t.ok(box:fillet({ 0 }, 1, 1e-6, function() end).face_count > 6)
    t.ok(bs.Solid.extrude_open(bs.Profile.rect(4, 4), XY, 2):thicken(1, 1e-6, function() end).face_count > 0)
    t.eq(#box:split_by_plane(bs.Frame.yz(), 0.05, function() end), 2)
    t.eq(#box:split(bs.Solid.cuboid(20, 20, 2), 0.05, function() end) >= 2, true)
    t.eq(box:push_pull(0, 1, 0.05, function() end).face_count, 6)
    t.ok(box:cut(bs.Solid.cylinder(2, 20):translate(0, 0, -10), 0.05, function() end).face_count > 6)
    t.ok(box:common(bs.Solid.cuboid(5, 5, 5), 0.05, function() end).face_count > 0)
  end)

  t.test("a placement moves a solid, rows or the flat column-major sixteen, and a scale is baked", function()
    local cube = bs.Solid.cuboid(2, 2, 2)
    local moved = bs.Solid.cuboid(2, 2, 2):_placed({ { 1, 0, 0, 10 }, { 0, 1, 0, 20 }, { 0, 0, 1, 30 }, { 0, 0, 0, 1 } }, "t")
    t.ok(all_near(moved.bounds[1], { 9, 19, 29 }, 1e-9))
    local flat = bs.Solid.cuboid(2, 2, 2):_placed({ 0, 1, 0, 0, -1, 0, 0, 0, 0, 0, 1, 0, 5, 0, 0, 1 }, "t")
    t.ok(all_near(flat.bounds[1], { 4, -1, -1 }, 1e-9) and all_near(flat.bounds[2], { 6, 1, 1 }, 1e-9))
    t.eq(cube:_placed({ { 1, 0, 0, 0 }, { 0, 1, 0, 0 }, { 0, 0, 1, 0 }, { 0, 0, 0, 1 } }, "t"), cube, "the identity is itself")
    local stretched = bs.Solid.cuboid(2, 2, 2):_placed({ { 2, 0, 0, 0 }, { 0, 1, 0, 0 }, { 0, 0, 1, 0 }, { 0, 0, 0, 1 } }, "open: x")
    t.ok(all_near(stretched.bounds[1], { -2, -1, -1 }, 1e-9) and all_near(stretched.bounds[2], { 2, 1, 1 }, 1e-9),
      "a scale is baked into the geometry")
    t.raises(function()
      bs.Solid.cuboid(2, 2, 2):_placed({ { 1, 0, 0, 0 }, { 0, 1, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 1 } }, "open: x")
    end, "^open: x: solid_transform: ")
  end)

  t.test("a scaled placement is baked into the geometry", function()
    -- The same placements kept as block instances in the .3dm -- as defined, rotated, scaled,
    -- mirrored: the scale is baked into the body, and each body comes out where Rhino's SAT
    -- export baked it.
    local path = t.fixture("crates/cadaclysm-acis/tests/fixtures/rhino/block-instances.3dm")
    local sat = t.fixture("crates/cadaclysm-acis/tests/fixtures/rhino/block-instances.sat")
    if not path or not sat then return end
    local function volumes(solids)
      local v = {}
      for i, s in ipairs(solids) do v[i] = math.floor(s:mass().volume * 1000 + 0.5) / 1000 end
      table.sort(v)
      return v
    end
    local baked = bs.Solid.open_all(sat)
    local solids = bs.Solid.open_all(path)
    t.eq(#solids, 4)
    t.ok(same(volumes(solids), volumes(baked)),
      table.concat(volumes(solids), ", ") .. " vs " .. table.concat(volumes(baked), ", "))
    for _, s in ipairs(solids) do
      local found = false
      for _, b in ipairs(baked) do
        local sb, bb = s.bounds, b.bounds
        if all_near(sb[1], bb[1], 1e-3) and all_near(sb[2], bb[2], 1e-3) then found = true end
      end
      t.ok(found, "a body where the SAT has one")
    end
  end)

  -- ---- through the reader ----------------------------------------------------------

  t.test("to_scene hands a solid to the reader", function()
    local cad = require("cadaclysm")
    local scene = bs.Solid.cuboid(10, 20, 30):to_scene()
    local meshed
    for _, n in ipairs(scene.nodes) do
      if meshed == nil and n.can_mesh then meshed = n end
    end
    t.ok(meshed, "a node that meshes")
    local size = meshed.bounds.size
    t.ok(all_near(size, { 10, 20, 30 }, 1e-3), "size " .. table.concat(size, ", "))
    scene:close()
    if SCHEMA_AP203 then
      local again = bs.Solid.cuboid(1, 1, 1):to_scene(SCHEMA_AP203)
      t.ok(again.node_count >= 1)
      again:close()
    end
    t.ok(cad)
  end)

  t.test("a read body is a solid sharing the reader brep, and a file opens as its solids", function()
    local cad = require("cadaclysm")
    local plate = bs.Solid.extrude(plate_outline(), XY, 6)
    local file = t.tmp("plate.stp")
    plate:step(file, SCHEMA_AP203)
    local scene = cad.open(file)
    local node
    for _, p in ipairs(scene.placements) do
      local g = p.geometry
      local b = g.brep
      if b ~= nil then
        b:release()
        if node == nil then node = g end
      end
    end
    t.ok(node, "a placement with a brep")
    t.eq(cad.Brep.layout_id(), bs.brep_layout_id(), "one release, one layout")
    local part = bs.Solid.from_node(scene, node)
    local again = bs.Solid.from_node(scene, node.index, false)
    scene:close()
    t.eq(part.face_count, plate.face_count)
    t.eq(again.face_count, plate.face_count, "the scene can close first")
    t.ok(part:cut(bs.Solid.cylinder(2, 20):translate(-30, 0, -5)).face_count > part.face_count)
    t.eq(bs.Solid.open(file).face_count, plate.face_count)
    local all = bs.Solid.open_all(file)
    t.eq(#all, 1)
    t.eq(all[1].face_count, plate.face_count)
    local e = t.raises(function() bs.Solid.open(t.tmp("missing.stp")) end, "^open: ")
    t.ok(is_build_error(e))
    -- Two bodies: body= picks one, from zero.
    local two = t.tmp("two-bodies.stp")
    bs.write_step(two, { bs.Solid.cuboid(1, 1, 1), bs.Solid.cylinder(1, 3):translate(10, 0, 0) })
    t.eq(#bs.Solid.open_all(two), 2)
    local whole = bs.Solid.open(two)
    t.eq(#whole:lumps(), 2, "several bodies open as their compound")
    t.eq(whole.face_count, 9)
    local picked = { bs.Solid.open(two, 0).face_count, bs.Solid.open(two, 1).face_count }
    table.sort(picked)
    t.eq(picked[1], 3)
    t.eq(picked[2], 6)
    t.raises(function() bs.Solid.open(two, 5) end, "has no body 5: it holds 2")
    -- A mesh-only document: no brep to hand across.
    local mesh = cad.open_memory("square(10);", "scad")
    local cube
    for _, n in ipairs(mesh.nodes) do
      if cube == nil and n.brep == nil then cube = n end
    end
    t.ok(cube, "a node with no brep")
    t.raises(function() bs.Solid.from_node(mesh, cube) end, "from_node: node %d+ .*has no brep")
    mesh:close()
    -- A flat OpenSCAD sheet draws no solid; a cube is one exact solid of volume 1000.
    local sheet = t.tmp("sheet.scad")
    local f = assert(io.open(sheet, "w"))
    f:write("square(10);\n")
    f:close()
    t.raises(function() bs.Solid.open(sheet) end, "open: the %.scad file draws no B%-rep body")
    -- A cube is a B-rep only where the reader library was built with the kernel
    -- (`cadaclysm-capi`'s `openscad-brep`); in the formats flavour OpenSCAD is a mesh.
    local probe = cad.open_memory("cube(10);", "scad")
    local exact = probe.nodes[1].brep ~= nil
    probe:close()
    if exact then
      local scad = t.tmp("cube.scad")
      f = assert(io.open(scad, "w"))
      f:write("cube(10);\n")
      f:close()
      t.eq(#bs.Solid.open_all(scad), 1)
      t.ok(math.abs(bs.Solid.open(scad):mass().volume - 1000) <= 1e-6, "the cube's volume")
    end
  end)

  t.test("from_node keeps the node's name and colour", function()
    local cad = require("cadaclysm")
    local file = t.tmp("bracket.stp")
    bs.Solid.cuboid(40, 20, 6):named("bracket"):coloured({ 0.75, 0.125, 0.25 }):step(file)
    local scene = cad.open(file)
    local node
    for _, p in ipairs(scene.placements) do
      local g = p.geometry
      local b = g.brep
      if b ~= nil then
        if b.release then b:release() end
        if node == nil then node = g end
      end
    end
    t.ok(node, "a placement with a brep")
    t.eq(node.name, "bracket")
    local colour = node.colour
    t.ok(colour, "the node has a colour")
    for _, placed in ipairs({ true, false }) do
      local part = bs.Solid.from_node(scene, node, placed)
      t.eq(part.name, "bracket", "the solid takes the node's name")
      local got = part.colour
      t.ok(got, "the solid takes the node's colour")
      for i = 1, 3 do
        t.ok(math.abs(got[i] - colour[i]) <= 1e-6, ("colour component %d: %s vs %s"):format(i, got[i], colour[i]))
      end
      local rig = bs.Assembly("rig")
      t.eq(rig:place(part, XY), "bracket", "the placement defaults to the file's name")
      part:close()
    end
    scene:close()
    os.remove(file)
  end)

  t.test("push_pull on several faces at once", function()
    -- The box's top and +x side pushed together: 5 taller and 5 longer, each face found
    -- again after the other's push; a can's top and wall, taller and fatter.
    local box = bs.Solid.cuboid(40, 20, 10)
    local top = box:faces():max(bs.Z):one()
    local side = box:faces():max(bs.X):one()
    local grown = box:push_pull({ top, side }, 5)
    t.ok(grown:is_watertight())
    t.eq(grown.face_count, 6)
    local lo, hi = grown.bounds[1], grown.bounds[2]
    t.near(hi[1] - lo[1], 45, 1e-6)
    t.near(hi[2] - lo[2], 20, 1e-6)
    t.near(hi[3] - lo[3], 15, 1e-6)
    local can = bs.Solid.cylinder(5, 10)
    local cap, base = can:faces():max(bs.Z):one(), can:faces():min(bs.Z):one()
    local wall
    for i = 0, can.face_count - 1 do
      if i ~= cap and i ~= base then wall = i end
    end
    local both = can:push_pull({ cap, wall }, 2)
    t.ok(both:is_watertight())
    t.eq(both.face_count, 3)
    lo, hi = both.bounds[1], both.bounds[2]
    t.near(hi[3] - lo[3], 12, 1e-6)
    t.near(hi[1] - lo[1], 14, 0.05)
    t.raises(function() box:push_pull({}, 2) end, "^push_pull: no faces to push$")
  end)

  t.test("weights: one per point, refused otherwise", function()
    local square = { { 0, 0 }, { 10, 0 }, { 10, 10 }, { 0, 10 } }
    t.raises(function() bs.Profile.spline(square, 3, { 1, 1 }, true) end,
      "^spline: 2 weights for 4 points; give one per point$")
    t.ok(bs.Profile.spline(square, 3, { 1, 1, 1, 1 }, true) ~= nil)
    t.raises(function()
      bs.Profile.path({ 0, 0 }):nurbs_to({ { 5, 5 }, { 10, 0 } }, { 0, 0, 0, 1, 1, 1 }, 2, { 1, 1 })
    end, "^nurbs_to: 2 weights for 3 control points %(the current point and 2 given%); give one per point$")
  end)

  -- A quarter turn about z then 100 along x, as the twelve numbers a Frame is here
  -- (origin, x, y, z) rather than the reader's sixteen: (x, y, z) -> (100 - y, x, z).
  local TURNED = bs.Frame({ 100, 0, 0 }, { 0, 1, 0 }, { -1, 0, 0 }, { 0, 0, 1 })
  local function turned(x, y, z) return 100 - y, x, z end

  t.test("a solid's FEM mesh: the plate's arrays, its census, its quality and its owned .msh text", function()
    local plate = bs.Solid.extrude(plate_outline(), XY, 6)
    local mesh = plate:fem_mesh(0.05)
    t.eq(getmetatable(mesh), bs.FemMesh)
    t.eq(mesh.face_count, 12)
    -- 2026-09-26, d2f866b6 (filler interior at six rows, 15-degree turn bound): 864 -> 504 nodes, 1732 -> 1012 triangles.
    t.eq(mesh.node_count, 504)
    t.eq(mesh.triangle_count, 1012)
    t.eq(#mesh.edges, 30)
    t.eq(#mesh.vertices, 20)
    t.eq(mesh.watertight, true)
    t.eq(mesh.from_mesh, false, "every solid here has a brep behind it")
    t.eq(#mesh.open_edges, 0)
    t.eq(#mesh.folded_edges, 0)
    t.eq(#mesh.crossings, 0)
    t.ok(mesh.min_angle > 0 and mesh.min_angle < math.pi / 3, tostring(mesh.min_angle))
    t.near(mesh.longest_edge, 80.22468448052632, 1e-9)
    t.ok(mesh.worst_triangle < mesh.triangle_count)
    for i = 0, mesh.triangle_count * 3 - 1 do
      t.ok(mesh.triangles[i] < mesh.node_count, "a triangle index past the nodes")
    end
    for i = 0, mesh.triangle_count - 1 do
      t.ok(mesh.triangle_face[i] < mesh.face_count, "a triangle_face past the faces")
    end
    -- Read once: `edges` and `vertices` are fields computed when read, one ABI call a row.
    local edges, vertices = mesh.edges, mesh.vertices
    local kinds = {}
    for i = 0, mesh.node_count - 1 do
      local kind, entity = mesh.node_kind[i], mesh.node_entity[i]
      kinds[kind] = true
      local bound = (kind == 0 and #vertices) or (kind == 1 and #edges) or (kind == 2 and mesh.face_count)
      t.ok(bound and entity < bound, ("node %d: kind %d entity %d"):format(i, kind, entity))
    end
    t.ok(kinds[0] and kinds[1] and kinds[2], "a solid's nodes lie on vertices, edges and faces")
    -- This library's text is **owned** and released here, where the reader's is a
    -- borrowed slot on its own handle: two asks are two independent strings, so the
    -- second must read the same length and neither may have been freed under the other.
    local msh = mesh:msh_text()
    t.eq(msh:sub(1, 11), "$MeshFormat")
    local again = mesh:msh_text()
    t.eq(#again, #msh, "a second msh_text read a different length: the first was freed under it")
    t.eq(again:sub(1, 11), "$MeshFormat")
    local path = t.tmp("plate-fem.msh")
    mesh:save_msh(path)
    local f = assert(io.open(path, "rb"))
    local written = f:read("*a")
    f:close()
    t.ok(#written >= #msh / 2, ("save_msh wrote %d bytes where msh_text is %d"):format(#written, #msh))
    t.eq(mesh.freed, false)
    mesh:free()
    mesh:free()
    t.eq(mesh.freed, true)
    t.ok(tostring(mesh):match("freed"), tostring(mesh))
    local calls = {
      function() return mesh:msh_text() end,
      function() return mesh:save_msh(t.tmp("never-written.msh")) end,
      function() return mesh.edges end,
      function() return mesh.vertices end,
      function() return mesh.open_edges end,
      function() return mesh.folded_edges end,
      function() return mesh.crossings end,
    }
    t.eq(#calls, 7, "a call that takes the handle was added without being swept here")
    for _, call in ipairs(calls) do
      local err = t.raises(call, "fem mesh: freed")
      t.ok(is_build_error(err), tostring(err))
    end
    -- Not refused, and documented rather than enforced: the arrays and the summary are
    -- plain fields filled when the mesh was built. Nothing here dereferences one.
    -- 864 -> 504 on 2026-09-26, d2f866b6 (filler interior at six rows, 15-degree turn bound).
    t.eq(mesh.node_count, 504, "the counts are Lua numbers of our own and outlive the handle")
    t.ok(mesh.nodes ~= nil, "the pointer field is still there, and now points at freed memory")
    plate:close()
  end)

  t.test("fem crossings through the kernel's own open of a file", function()
    -- `samples/dented-box.stp` is a closed B-rep box whose top dips through its own
    -- floor, 296 pairs measured 2026-09-26 -- the same number the reader test "a FEM
    -- census reads its own count through its own entry point" reads over the same file,
    -- which must agree with it.
    local solid = bs.Solid.open(t.fixture("samples/dented-box.stp"))
    local mesh = solid:fem_mesh()
    t.eq(mesh.watertight, true)
    local crossings = mesh.crossings
    t.eq(#crossings, 296)
    t.ok(crossings[1][1] < crossings[1][2], "the first pair is not a < b")
    mesh:free()
    solid:close()
  end)

  t.test("max_size bounds the boundary and only targets the interior", function()
    local plate = bs.Solid.extrude(plate_outline(), XY, 6)
    local plain = plate:fem_mesh(0.05)
    local capped = plate:fem_mesh(0.05, 3.0)
    t.ok(capped.node_count > plain.node_count,
      ("max_size 3 gave %d nodes against %d"):format(capped.node_count, plain.node_count))
    t.ok(capped.longest_edge < plain.longest_edge)
    -- Loose on purpose: max_size bounds the boundary segments and merely *targets* the
    -- interior (measured at 1.03x on an unevenly parameterised face), so a tighter pin
    -- would assert what the ABI does not promise.
    t.ok(capped.longest_edge <= 3.0 * 1.05, tostring(capped.longest_edge))
    plain:free(); capped:free()
    plate:close()
  end)

  t.test("a cylinder's seam edge, and an open sheet's rim: both faces, and the census not asked", function()
    local cyl = bs.Solid.cylinder(5, 10)
    local mesh = cyl:fem_mesh(0.05)
    t.eq(mesh.face_count, 3)
    t.eq(#mesh.edges, 5)
    t.eq(#mesh.vertices, 4)
    t.eq(mesh.watertight, true)
    local seams = 0
    for i, e in ipairs(mesh.edges) do
      t.ok(e.faces[1] ~= bs.NONE and e.faces[2] ~= bs.NONE,
        ("edge %d of a closed solid bounds only one face"):format(i - 1))
      if e.seam then
        seams = seams + 1
        t.eq(e.faces[1], e.faces[2], "a seam is one face bounding its edge twice")
      end
    end
    t.eq(seams, 1, "a cylinder's wall has one seam")
    for _, v in ipairs(mesh.vertices) do
      t.eq(v.has_position, true)
      t.near(math.sqrt(v.point[1] * v.point[1] + v.point[2] * v.point[2]), 5, 1e-9, "a rim vertex off the cylinder")
    end
    mesh:free()
    cyl:close()
    -- An open sheet: watertight false with **both** censuses empty, which is the trio
    -- that says "not asked", and every rim edge with one real face and NONE beside it.
    local sheet = bs.Solid.face(bs.Profile.rect(40, 20):with_hole(bs.Profile.circle(4)), XY)
    local rim = sheet:fem_mesh(0.05)
    t.eq(rim.face_count, 1)
    t.eq(rim.watertight, false)
    t.eq(#rim.open_edges, 0, "an open body's rim is not a crack, so the census is not run")
    t.eq(#rim.folded_edges, 0)
    t.eq(#rim.edges, 6)
    for i, e in ipairs(rim.edges) do
      t.eq(e.faces[1], 0, ("rim edge %d does not lie on face 0"):format(i - 1))
      t.eq(e.faces[2], bs.NONE, ("rim edge %d reads a second face: 0 is a real face, NONE is the sentinel"):format(i - 1))
    end
    rim:free()
    sheet:close()
  end)

  t.test("a Frame places a solid's FEM mesh, twelve numbers or four triples, and a bad tolerance raises", function()
    -- 20 x 10 x 4, **translated off the axis of the turn in the plane it acts in**: a
    -- cuboid is centred on the origin, and for a quarter turn about z a transposed 3x3
    -- block is then the correct map composed with a 180-degree turn about the frame's
    -- own origin -- a symmetry of a centred, axis-aligned corner set, so the check goes
    -- blind. An offset along z alone does not fix it: it must be in x or y.
    local box = bs.Solid.cuboid(20, 10, 4):translate(30, 7, 5)
    local plain = box:fem_mesh(0.05)
    local function span(mesh)
      local min, max = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
      for i = 0, mesh.node_count - 1 do
        for k = 1, 3 do
          local v = mesh.nodes[3 * i + k - 1]
          min[k], max[k] = math.min(min[k], v), math.max(max[k], v)
        end
      end
      return ("%g %g %g %g %g %g"):format(min[1], min[2], min[3], max[1], max[2], max[3])
    end
    t.eq(plain.node_count, 8)
    t.eq(span(plain), "20 2 3 40 12 7", "the unplaced cuboid is not where translate put it")
    local placed = box:fem_mesh(0.05, 0, TURNED)
    t.eq(placed.node_count, 8)
    -- Every corner at its image. Transposed, the spans are disjoint in x
    -- (102..112 against 88..98), so any one corner catches it; the loop is depth.
    for i = 0, plain.node_count - 1 do
      local x, y, z = plain.nodes[3 * i], plain.nodes[3 * i + 1], plain.nodes[3 * i + 2]
      local ex, ey, ez = turned(x, y, z)
      local found = false
      for k = 0, placed.node_count - 1 do
        if math.abs(placed.nodes[3 * k] - ex) < 1e-9 and math.abs(placed.nodes[3 * k + 1] - ey) < 1e-9
          and math.abs(placed.nodes[3 * k + 2] - ez) < 1e-9 then
          found = true
          break
        end
      end
      t.ok(found, ("the frame did not send (%g, %g, %g) to (%g, %g, %g) -- the placed nodes span %s")
        :format(x, y, z, ex, ey, ez, span(placed)))
    end
    t.eq(span(placed), "88 20 3 98 40 7", "the placed nodes do not span the turn of the box")
    -- The same frame as twelve bare numbers and as four triples: `frame_arg`'s three forms.
    local flat = box:fem_mesh(0.05, 0, { 100, 0, 0, 0, 1, 0, -1, 0, 0, 0, 0, 1 })
    local triples = box:fem_mesh(0.05, 0, { { 100, 0, 0 }, { 0, 1, 0 }, { -1, 0, 0 }, { 0, 0, 1 } })
    t.eq(span(flat), span(placed))
    t.eq(span(triples), span(placed))
    t.raises(function() box:fem_mesh(0.05, 0, { 1, 2, 3 }) end, "frame: expected 12 numbers, got 3")
    plain:free(); placed:free(); flat:free(); triples:free()
    -- Every solid here has a brep, so this side refuses what the reader's mesh-only
    -- path passes through -- in the library's own words.
    t.raises(function() box:fem_mesh(0) end, "tolerance must be finite and > 0")
    t.raises(function() box:fem_mesh(0.05, -1) end, "max_size must be finite and >= 0")
    box:close()
    t.raises(function() box:fem_mesh(0.05) end, "solid: closed")
  end)

  t.test("a FEM mesh progress callback hears meshing and welding, and one that raises fails the call", function()
    local plate = bs.Solid.extrude(plate_outline(), XY, 6)
    local phases = {}
    local mesh = plate:fem_mesh(0.05, 0, nil, function(phase, done, total)
      phases[phase] = true
      t.ok(done <= total, ("%s: %s of %s"):format(phase, tostring(done), tostring(total)))
    end)
    t.ok(phases.meshing, "no meshing phase was reported")
    t.ok(phases.welding, "no welding phase was reported")
    mesh:free()
    local err = t.raises(function()
      plate:fem_mesh(0.05, 0, nil, function() error("stop here") end)
    end, "stop here")
    t.ok(err ~= nil)
    t.eq(plate.face_count, 12, "the library is fine after a callback raised")
    plate:close()
  end)

  t.test("a FEM mesh is its own handle: re-meshing and closing its solid leave it alone", function()
    local plate = bs.Solid.extrude(plate_outline(), XY, 6)
    local positions = plate:mesh(0.05)
    local kept_p0 = positions:get(0)
    local mesh = plate:fem_mesh(0.05)
    local first = mesh.nodes[0]
    -- Meshing again at another tolerance re-meshes the solid's own cache -- asserted here
    -- in the same breath, so the next lines mean something. The tessellation view owns
    -- its tessellation and is untouched by it, exactly as a FEM mesh -- its own handle,
    -- not in that cache -- always was.
    plate:mesh(0.5)
    t.eq(positions:get(0), kept_p0, "the tessellation view should still read")
    t.ok(positions.valid)
    t.eq(mesh.nodes[0], first)
    t.eq(mesh.node_count, 504)  -- 864 -> 504 on 2026-09-26, d2f866b6 (filler interior at six rows, 15-degree turn bound)
    t.ok(#mesh:msh_text() > 0)
    t.eq(#mesh.edges, 30)
    plate:close()
    -- And the solid does not own it: closing the solid neither frees nor stales it.
    t.eq(mesh.nodes[0], first)
    t.eq(mesh.node_count, 504)  -- 864 -> 504 on 2026-09-26, d2f866b6 (filler interior at six rows, 15-degree turn bound)
    t.ok(#mesh:msh_text() > 0, "the mesh stopped writing once its solid closed")
    t.eq(#mesh.vertices, 20)
    mesh:free()
  end)

  t.test("a FEM mesh held keeps its own arrays alive under collection pressure", function()
    local box = bs.Solid.cuboid(10, 10, 10)
    local kept = box:fem_mesh(0.05)
    local first = kept.nodes[0]
    for i = 1, 40 do
      local other = bs.Solid.cuboid(1, 1, 1):translate(i, 0, 0):fem_mesh(0.05)
      if i % 2 == 0 then other:free() end       -- the rest are left to the collector
      bs.Profile.rect(1, 1)
    end
    for _ = 1, 3 do collectgarbage() end
    t.eq(kept.freed, false)
    t.eq(kept.nodes[0], first, "the arrays moved or were freed under a mesh still held")
    t.ok(#kept:msh_text() > 0)
    kept:free()
    box:close()
    t.eq(bs.Solid.cuboid(1, 1, 1).face_count, 6, "the library is fine after the collector freed everything")
  end)

  t.test("FemEdge:chains cuts the chain where runs says, turning the ABI's zero-based offsets into Lua's own slices", function()
    -- Directly, because no fixture here has a broken chain: an edge's `runs` are the
    -- ABI's offsets **from zero** into a Lua array that counts **from one**, and a
    -- single-run edge cannot tell a wrong conversion from a right one (index 0 of a Lua
    -- array is nil, and appending nil appends nothing). Two runs can.
    local function chains(nodes, runs)
      local out = {}
      for _, chain in ipairs(setmetatable({ nodes = nodes, runs = runs }, bs.FemEdge):chains()) do
        out[#out + 1] = table.concat(chain, ",")
      end
      return table.concat(out, " | ")
    end
    t.eq(chains({ 5, 6, 7, 8, 9 }, { 0 }), "5,6,7,8,9", "one run is the whole chain")
    t.eq(chains({ 5, 6, 7, 8, 9 }, { 0, 2 }), "5,6 | 7,8,9", "a break at offset 2 cuts after the second node")
    t.eq(chains({ 5, 6, 7, 8, 9 }, { 0, 1, 4 }), "5 | 6,7,8 | 9")
    t.eq(chains({ 5, 6 }, { 0, 1 }), "5 | 6")
  end)

  t.test("a reflector is drawn and revolved from a parabola", function()
    -- A dish 100 wide, focal length 20, opening up: from rim to rim on the parabola,
    -- closed by the rim line, revolved about the axis -- one NURBS wall, watertight.
    local dish = bs.Profile.parabola({ 0, 0 }, { 0, 1 }, 20, 0, 50):line_to(0, 31.25):line_to(0, 0):end_()
    local bowl = bs.Solid.revolve(dish, { { 0, 0, 0 }, { 0, 1, 0 } }, 2 * pi)
    t.ok(bowl:is_watertight())
    t.eq(#count_faces(bowl, "revolution") > 0, true)
    -- The dish's own arc by vertex, closed by a second parabola through the same rim
    -- points with a focus beyond the chord -- the arch over the top, not the dish again
    -- (a focus at (0, 20) would rebuild the identical arc and retrace it, per
    -- parabola_by_focus's own doc comment on this reflector).
    local p = bs.Profile.path({ -50, 31.25 }):parabola_by_vertex(50, 31.25, { 0, 0 })
      :parabola_by_focus(-50, 31.25, { 0, 40 }):end_()
    t.ok(bs.Solid.extrude(p, XY, 2):is_watertight())
    -- A conic with a quarter circle's weight.
    local q = bs.Profile.path({ 10, 0 }):conic_to(0, 10, { 10, 10 }, math.cos(pi / 4)):line_to(0, 0):line_to(10, 0):end_()
    t.eq(bs.Solid.extrude(q, XY, 2).face_count, 5)
    t.raises(function() bs.Profile.path({ 0, 0 }):conic_to(2, 0, { 1, 0 }, 1) end,
      "^path_conic_to: the control point lies on the chord$")
    t.raises(function() bs.Profile.path({ 0, 0 }):hyperbola_to(2, 0, { 1, 1 }, 1) end,
      "^hyperbola_to: the weight must be over 1 %(1 is a parabola, under 1 an ellipse%)$")
    t.raises(function() bs.Profile.parabola({ 0, 0 }, { 0, 0 }, 1, -1, 1) end,
      "^path_parabola: the axis direction is zero$")
  end)

  -- Solid:with_material and Solid:styled with their readers, at parity with the
  -- Python reference's test_a_material_and_an_outside_style_ride_operations_and_reach_step.
  t.test("a material and an outside style ride operations and reach STEP", function()
    local cube = bs.Solid.cuboid(1, 1, 1)
    t.eq(cube.material, nil)
    local steel = cube:with_material("Steel"):style("materials/steel.mtlx", "BrushedSteel")
    t.eq(steel.material, "Steel")
    t.eq(steel.style_location, "materials/steel.mtlx")
    t.eq(steel.style_identification, "BrushedSteel")
    local cut = steel:cut(cube:with_material("Oak"):translate(0.5, 0.5, 0.5))
    t.eq(cut.material, "Steel")
    t.eq(cube:style(nil, "BrushedSteel").style_location, nil)
    local text = steel:step_text()
    t.eq(text:find("MATERIAL_DESIGNATION('Steel'", 1, true) ~= nil, true)
    t.eq(text:find("EXTERNALLY_DEFINED_STYLE(IDENTIFIER('BrushedSteel')", 1, true) ~= nil, true)
    t.raises(function() cube:with_material(" ") end, "^with_material: a material's name cannot be blank$")
    t.raises(function() cube:style() end, "^styled: a style needs a location or an identification$")
  end)

  -- Assemblies: Assembly, Solid:named and Solid.name, at parity with the Python
  -- reference's _shared_assembly() and the tests built on it.
  t.test("an assembly places parts and sub-assemblies, numbers duplicate names, "
    .. "writes STEP once per part, and refuses a cycle, a duplicate name, a mirrored frame and an empty assembly", function()
    local bolt = bs.Solid.cylinder(1, 6):named("bolt")
    local plate = bs.Solid.cuboid(20, 10, 2):named("plate"):coloured({ 1, 0.5, 0 })
    local bracket = bs.Assembly("bracket")
    local plate_placement = bracket:place(plate, XY)
    local bolt1_placement = bracket:place(bolt, { 5, 5, 2, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    local bolt2_placement = bracket:place(bolt, { 15, 5, 2, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    t.eq(plate_placement, "plate")
    t.eq(bolt1_placement, "bolt")
    t.eq(bolt2_placement, "bolt 2")   -- fact 1

    local frame = bs.Assembly("frame")
    local left_placement = frame:place(bracket, { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, "left")
    local right_placement = frame:place(bracket, { 100, 0, 0, 0, 1, 0, -1, 0, 0, 0, 0, 1 }, "right")
    local root_bolt_placement = frame:place(bolt, { 50, 50, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    t.eq(left_placement, "left")
    t.eq(right_placement, "right")
    t.eq(root_bolt_placement, "bolt")   -- fact 1

    local frame_step_text = frame:step_text()
    local function count_of(haystack, needle)
      local n, start = 0, 1
      while true do
        local from = haystack:find(needle, start, true)
        if not from then return n end
        n, start = n + 1, from + #needle
      end
    end
    t.eq(count_of(frame_step_text, "=MANIFOLD_SOLID_BREP("), 2)
    t.eq(count_of(frame_step_text, "=PRODUCT("), 4)
    t.eq(count_of(frame_step_text, "=NEXT_ASSEMBLY_USAGE_OCCURRENCE("), 6)   -- fact 2
    t.ok(frame_step_text:find("'left'", 1, true) and frame_step_text:find("'right'", 1, true)
      and frame_step_text:find("'bolt 2'", 1, true))   -- fact 3

    -- Read-back, through the same reader door as Solid:to_scene -- structure only, at this
    -- (pre-late-placement) text: one root "frame", two "bracket" containers each holding
    -- plate/bolt/bolt, and one root-level "bolt". The world origins are Python's to check.
    local cad = require("cadaclysm")
    local read_scene = cad.open_memory(frame_step_text, "stp", nil, "frame.stp")
    local roots = read_scene.roots
    t.eq(#roots, 1)
    t.eq(roots[1].name, "frame")
    local root_children = roots[1].children
    t.eq(#root_children, 3)   -- fact 11
    local containers, root_bolts = {}, {}
    for _, c in ipairs(root_children) do
      if c.name == "bracket" then containers[#containers + 1] = c end
      if c.name == "bolt" then root_bolts[#root_bolts + 1] = c end
    end
    t.eq(#containers, 2)
    t.eq(#root_bolts, 1)
    for _, container in ipairs(containers) do
      local names = {}
      for _, c in ipairs(container.children) do names[#names + 1] = c.name end
      table.sort(names)
      t.eq(table.concat(names, ","), "bolt,bolt,plate")
    end

    -- A late placement into bracket shows up wherever bracket is placed (left and right both).
    bracket:place(bolt, { 10, 8, 2, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    t.eq(count_of(frame:step_text(), "=NEXT_ASSEMBLY_USAGE_OCCURRENCE("), 7)   -- fact 4

    -- A cycle, a duplicate placement name, a mirrored raw frame, and an assembly (or one
    -- reachable from it) that places nothing are all refused.
    local e = t.raises(function() bracket:place(frame, XY) end)
    t.ok(is_build_error(e) and e.message:find("bracket → frame → bracket", 1, true), e.message)   -- fact 5
    e = t.raises(function() frame:place(bracket, XY, "left") end)
    t.ok(is_build_error(e) and e.message:find("left", 1, true), e.message)   -- fact 6
    -- A raw twelve-number mirrored frame, not `Frame`, which refuses a left-handed frame
    -- first -- the one way to drive a mirrored frame into the ABI's own check.
    e = t.raises(function() frame:place(bracket, { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, -1 }) end)
    t.ok(is_build_error(e) and e.message:find("right-handed and orthonormal", 1, true), e.message)   -- fact 7
    local x = bs.Assembly("x")
    e = t.raises(function() x:step_text() end)
    t.ok(is_build_error(e))   -- fact 8
    x:close()
    local outer = bs.Assembly("outer")
    local hollow = bs.Assembly("hollow")
    outer:place(hollow, XY)
    e = t.raises(function() outer:step_text() end)
    t.ok(is_build_error(e) and e.message:find("hollow", 1, true), e.message)   -- fact 9
    outer:close()
    hollow:close()

    -- Solid:named/Solid.name: the name rides through a one-source operation (place,
    -- coloured) and is dropped by a two-source one (join) or a fresh primitive.
    t.eq(bolt.name, "bolt")
    local placed_bolt = bolt:place(XY)
    t.eq(placed_bolt.name, "bolt")
    placed_bolt:close()
    local coloured_bolt = bolt:coloured({ 1, 0, 0 })
    t.eq(coloured_bolt.name, "bolt")
    coloured_bolt:close()
    local cube = bs.Solid.cuboid(1, 1, 1)
    local joined_bolt = bolt:join(cube)
    t.eq(joined_bolt.name, nil)
    joined_bolt:close()
    cube:close()
    t.eq(bs.Solid.cuboid(1, 1, 1).name, nil)   -- fact 10

    -- Solid:named, Assembly.new and Assembly:place all require a string name (or, for
    -- place, nil) -- a non-string used to be silently coerced through `tostring` (named,
    -- Assembly.new) or passed raw to the FFI (place).
    e = t.raises(function() bolt:named(nil) end)
    t.ok(is_build_error(e) and e.message:find("expected a string", 1, true), e.message)
    e = t.raises(function() bolt:named(42) end)
    t.ok(is_build_error(e) and e.message:find("expected a string", 1, true), e.message)
    e = t.raises(function() bs.Assembly(nil) end)
    t.ok(is_build_error(e) and e.message:find("expected a string", 1, true), e.message)
    e = t.raises(function() bs.Assembly(42) end)
    t.ok(is_build_error(e) and e.message:find("expected a string", 1, true), e.message)
    e = t.raises(function() bracket:place(bolt, XY, 42) end)
    t.ok(is_build_error(e) and e.message:find("nil or a string", 1, true), e.message)

    frame:close()
    bracket:close()
    bolt:close()
    plate:close()
  end)

  -- Mechanisms: Assembly:link and Assembly:joint, at parity with the Python
  -- reference's _mechanism() and its two mechanism tests in test_cadaclysm_blacksmith.py
  -- (also ported at node/test/blacksmith.test.js).
  local function mechanism()
    local bolt = bs.Solid.cylinder(1, 6):named("bolt")
    local plate = bs.Solid.cuboid(20, 10, 2):named("plate")
    local bracket = bs.Assembly("bracket")
    bracket:place(plate, XY)
    bracket:place(bolt, { 5, 5, 2, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    bracket:place(bolt, { 15, 5, 2, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    bracket:link("fixed", { "plate" })
    bracket:link("bolts", { "bolt", "bolt 2" })
    bracket:joint("screw", "fixed", "bolts")
    local arm = bs.Assembly("arm")
    arm:place(plate, XY, "base")
    arm:place(bracket, { 0, 0, 10, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, "upper")
    arm:place(bolt, { 5, 5, 2, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, "pin")
    arm:link("ground", { "base" })
    arm:link("upper arm", { "upper", "pin" })
    arm:joint("shoulder", "ground", "upper arm")
    return bolt, plate, bracket, arm
  end

  -- `text` with every `FILE_NAME(` line dropped, so the FILE_NAME timestamp does not
  -- make two writes of the same assembly look different.
  local function no_stamp(text)
    local out = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do
      if line:sub(1, 10) ~= "FILE_NAME(" then out[#out + 1] = line end
    end
    return table.concat(out, "\n")
  end

  t.test("a mechanism is written as AP242 kinematic topology, its eleven bad links and "
    .. "joints are refused with their exact message and change nothing, and a bare "
    .. "string is refused before any call", function()
    local bolt, plate, bracket, arm = mechanism()

    local function count_of(haystack, needle)
      local n, start = 0, 1
      while true do
        local from = haystack:find(needle, start, true)
        if not from then return n end
        n, start = n + 1, from + #needle
      end
    end

    -- Fact 1: the default schema (no explicit schema) carries the kinematic entities.
    local arm_step_text = arm:step_text()
    t.ok(arm_step_text:find("AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF", 1, true))
    t.eq(count_of(arm_step_text, "=KINEMATIC_LINK("), 4)
    t.eq(count_of(arm_step_text, "=RIGID_LINK_REPRESENTATION("), 6)
    t.eq(count_of(arm_step_text, "=CONTEXT_DEPENDENT_KINEMATIC_LINK_REPRESENTATION("), 6)
    t.eq(count_of(arm_step_text, "=KINEMATIC_JOINT("), 2)
    t.eq(count_of(arm_step_text, "=KINEMATIC_TOPOLOGY_STRUCTURE("), 2)

    -- Fact 2: an explicit schema without kinematic entities is refused.
    local e = t.raises(function() arm:step_text("config_control_design") end)
    t.ok(is_build_error(e) and e.message:find("no kinematic entities", 1, true), e.message)

    -- Fact 3: each of the eleven refusals raises with exactly its message, and
    -- afterwards the STEP text (with FILE_NAME( lines stripped) is unchanged.
    local before = no_stamp(arm:step_text())
    local refusals = {
      { function() arm:link("", { "base" }) end, "link: a name cannot be empty" },
      { function() arm:link("ground", { "base" }) end, "link: assembly 'arm' already has a link named 'ground'" },
      { function() arm:link("free", {}) end, "link: link 'free' names no placements" },
      { function() arm:link("free", { "base", "base" }) end, "link: link 'free' names placement 'base' twice" },
      { function() arm:link("free", { "bolt" }) end, "link: assembly 'arm' has no placement named 'bolt'" },
      { function() arm:link("free", { "pin" }) end,
        "link: placement 'pin' of assembly 'arm' is already in link 'upper arm'" },
      { function() arm:joint("", "ground", "upper arm") end, "joint: a name cannot be empty" },
      { function() arm:joint("shoulder", "upper arm", "ground") end,
        "joint: assembly 'arm' already has a joint named 'shoulder'" },
      { function() arm:joint("wrist", "ground", "hand") end, "joint: assembly 'arm' has no link named 'hand'" },
      { function() arm:joint("wrist", "ground", "ground") end, "joint: joint 'wrist' joins link 'ground' to itself" },
      { function() arm:joint("wrist", "ground", "upper arm") end,
        "joint: assembly 'arm' already joins 'ground' to 'upper arm'" },
    }
    for _, pair in ipairs(refusals) do
      local call, message = pair[1], pair[2]
      local err = t.raises(call)
      t.ok(is_build_error(err) and err.message == message, err.message)
    end
    t.eq(no_stamp(arm:step_text()), before)

    -- A bare string, not a table, is refused with BuildError before any call -- `link("free",
    -- "base")` would otherwise walk the string's own bytes as if it were `{"b", "a", "s", "e"}`.
    e = t.raises(function() arm:link("free", "base") end)
    t.ok(is_build_error(e) and e.message == "link: placements must be a list of names, not 'base'", e.message)
    -- A bad item is refused by position (1-based, as Lua counts).
    e = t.raises(function() arm:link("free", { "base", 5 }) end)
    t.ok(is_build_error(e) and e.message == "link: placements[2] is not a name: 5", e.message)

    -- Fact 5: read-back through to_scene, once the reader's Scene exposes links and joints
    -- (the reader's kinematics ABI, claude/kinematic-abi, now on this branch). Checked
    -- before fact 4's "back" joint, still on this same arm, so the read-back sees exactly
    -- the two joints the fixture built ("screw", "shoulder"), not a third.
    local scene = arm:to_scene()
    local link_names, node_counts = {}, {}
    for i, l in ipairs(scene.links) do
      link_names[i] = l.name
      node_counts[i] = #l.nodes
    end
    t.eq(table.concat(link_names, ","), "fixed,bolts,ground,upper arm")
    t.eq(table.concat(node_counts, ","), "1,2,1,2")
    local joint_rows = {}
    for i, j in ipairs(scene.joints) do
      joint_rows[i] = j.name .. "," .. j.start.index .. "," .. j.end_.index
    end
    t.eq(table.concat(joint_rows, ";"), "screw,0,1;shoulder,2,3")
    for _, d in ipairs(scene.diagnostics) do
      t.ok(d:sub(1, 11) ~= "kinematics:", d)
    end
    scene:close()

    -- Fact 4: the reverse pair is a new joint.
    arm:joint("back", "upper arm", "ground")

    arm:close()
    bracket:close()
    bolt:close()
    plate:close()
  end)

  -- Assembly:pair, state and base, and M.pair_freedom_count, at parity with the Python
  -- reference's _paired() and its tests in test_cadaclysm_blacksmith.py (spec
  -- 2026-09-28). See Node's test/blacksmith.test.js, Rust's mod tests and Swift's
  -- KernelTests.swift for the same facts worked out.
  t.test("a paired mechanism is written as AP242 kinematic pairs and states, reads back "
    .. "through to_scene, every bad pair/state/base is refused with its exact message "
    .. "and changes nothing, and pair_freedom_count reports kind sizes", function()
    local bolt, plate, bracket, arm = mechanism()
    bracket:pair("screw", "prismatic", bs.Frame.xy({ 1, 2, 3 }), { end_frame = bs.Frame.xy({ 4, 2, 3 }) })
    arm:pair("shoulder", "revolute", bs.Frame.xy({ 0, 0, 10 }), { ranges = { { -1.5, 1.5 } } })
    arm:state("reach", { { "shoulder", { 0.5 } } })
    arm:base("ground")

    local function count_of(haystack, needle)
      local n, start = 0, 1
      while true do
        local from = haystack:find(needle, start, true)
        if not from then return n end
        n, start = n + 1, from + #needle
      end
    end

    -- Fact 1: the written STEP text carries the pairs and the state.
    local step = arm:step_text()
    t.eq(count_of(step, "=MECHANISM_REPRESENTATION("), 2)
    t.eq(count_of(step, "=PAIR_REPRESENTATION_RELATIONSHIP("), 2)
    t.eq(count_of(step, "REVOLUTE_PAIR_WITH_RANGE"), 1)
    t.eq(count_of(step, "PRISMATIC_PAIR"), 1)
    t.eq(count_of(step, "=KINEMATIC_PROPERTY_MECHANISM_REPRESENTATION("), 1)
    t.eq(count_of(step, "=MECHANISM_STATE_REPRESENTATION("), 1)

    -- Facts 2-6, 9: read back through to_scene.
    local scene = arm:to_scene()
    local shoulder, screw
    for _, j in ipairs(scene.joints) do
      if j.name == "shoulder" then shoulder = j end
      if j.name == "screw" then screw = j end
    end
    local shoulder_pair = shoulder.pair
    t.eq(shoulder_pair.kind, "revolute")
    for _, frame in ipairs({ shoulder_pair.frame_start, shoulder_pair.frame_end }) do
      t.ok(all_near({ frame[1][4], frame[2][4], frame[3][4] }, { 0, 0, 10 }, 1e-9))
      t.ok(all_near({ frame[1][3], frame[2][3], frame[3][3] }, { 0, 0, 1 }, 1e-9))
    end
    local shoulder_freedoms = shoulder_pair.freedoms
    t.eq(#shoulder_freedoms, 1)
    t.eq(shoulder_freedoms[1].motion, "rotation")
    t.eq(shoulder_freedoms[1].axis, "z")
    t.near(shoulder_freedoms[1].lower, -1.5, 1e-9)
    t.near(shoulder_freedoms[1].upper, 1.5, 1e-9)

    local screw_pair = screw.pair
    t.eq(screw_pair.kind, "prismatic")
    for _, f in ipairs(screw_pair.freedoms) do
      t.eq(f.lower, nil)
      t.eq(f.upper, nil)
    end
    t.ok(all_near({ screw_pair.frame_start[1][4], screw_pair.frame_start[2][4], screw_pair.frame_start[3][4] },
      { 1, 2, 13 }, 1e-9))
    t.ok(all_near({ screw_pair.frame_end[1][4], screw_pair.frame_end[2][4], screw_pair.frame_end[3][4] },
      { 4, 2, 13 }, 1e-9))

    t.ok(scene.base ~= nil and scene.base.name == "ground")
    local state_names = {}
    for i, s in ipairs(scene.states) do state_names[i] = s.name end
    t.eq(table.concat(state_names, ","), "reach")
    local reach = scene.states[1]
    t.eq(#reach.values, 1)
    t.eq(reach.values[1].joint.name, "shoulder")
    t.ok(all_near(reach.values[1].values, { 0.5 }, 1e-9))

    -- Fact 5: pose_state(reach) carries the pin node (the upper arm node at (5, 5, 2))
    -- to (5cos0.5 - 5sin0.5, 5sin0.5 + 5cos0.5, 2).
    local pose = scene:pose_state(reach)
    local upper_arm
    for _, l in ipairs(scene.links) do if l.name == "upper arm" then upper_arm = l end end
    local pin_node
    for _, n in ipairs(upper_arm.nodes) do
      local tr = n.transform
      if all_near({ tr[1][4], tr[2][4], tr[3][4] }, { 5, 5, 2 }, 1e-9) then pin_node = n end
    end
    t.ok(pin_node ~= nil, "the upper arm node at (5, 5, 2) exists")
    local posed = pose:transform(pin_node)
    t.ok(all_near({ posed[1][4], posed[2][4], posed[3][4] },
      { 5 * math.cos(0.5) - 5 * math.sin(0.5), 5 * math.sin(0.5) + 5 * math.cos(0.5), 2.0 }, 1e-9))

    -- Fact 6: pose([(screw, [3.0])]) leaves every 'bolts' node at rest; [5.0] moves each
    -- by (2, 0, 0).
    local pose3 = scene:pose({ { joint = screw, values = { 3.0 } } })
    local pose5 = scene:pose({ { joint = screw, values = { 5.0 } } })
    local bolts
    for _, l in ipairs(scene.links) do if l.name == "bolts" then bolts = l end end
    for _, node in ipairs(bolts.nodes) do
      local rest = node.transform
      local at3 = pose3:transform(node)
      local at5 = pose5:transform(node)
      for row = 1, 3 do t.near(at3[row][4], rest[row][4], 1e-9) end
      t.near(at5[1][4], rest[1][4] + 2.0, 1e-9)
      t.near(at5[2][4], rest[2][4], 1e-9)
      t.near(at5[3][4], rest[3][4], 1e-9)
    end

    -- Fact 9: no diagnostic names kinematics.
    for _, d in ipairs(scene.diagnostics) do t.ok(d:sub(1, 11) ~= "kinematics:", d) end
    scene:close()

    -- Fact 7: the eight refusals of test_every_bad_pair_state_or_base_is_refused_and_
    -- changes_nothing, each with exactly its message, and the unpaired-'back' trick:
    -- step_text()'s refusal text is identical before and after the batch.
    arm:joint("back", "upper arm", "ground")
    local function unpaired_message()
      local e = t.raises(function() arm:step_text() end)
      return e.message
    end
    local before = unpaired_message()
    local refusals = {
      { function() arm:pair("shoulder", "revolute", bs.Frame.xy({ 0, 0, 10 })) end,
        "pair: joint 'shoulder' already has a pair" },
      { function() arm:pair("back", "orbital", bs.Frame.xy()) end,
        "pair: 'orbital' is not a pair kind (revolute, prismatic, cylindrical, screw, gear, rack_and_pinion, spherical, "
        .. "spherical_with_pin, planar, universal, homokinetic, pin_slot, fully_constrained, unconstrained)" },
      { function() arm:pair("back", "screw", bs.Frame.xy()) end, "pair: a screw needs a non-zero pitch" },
      { function() arm:pair("back", "revolute", bs.Frame.xy(), { ranges = { { -1, 1 }, { -1, 1 } } }) end,
        "pair: 'revolute' has 1 freedoms, but 2 ranges were given" },
      { function() arm:pair("back", "revolute", bs.Frame.xy(), { ranges = { { 1, -1 } } }) end,
        "pair: range 0 of joint 'back' has lower >= upper" },
      { function()
          arm:pair("back", "prismatic", bs.Frame.at({ 0, 0, 0 }, { 0, 0, 1 }, { 0, 1, 0 }), { end_frame = bs.Frame.xy() })
        end,
        "pair: joint 'back' is prismatic, but its end frame is turned 90\xC2\xB0 about -z, "
        .. "which prismatic (does not turn) cannot make" },
      { function() arm:state("overreach", { { "shoulder", { 5.0 } } }) end,
        "state: value 0 of joint 'shoulder' is outside its range" },
      { function() arm:base("upper arm") end, "base: assembly 'arm' already has base 'ground'" },
    }
    for _, r in ipairs(refusals) do
      local call, message = r[1], r[2]
      local e = t.raises(call)
      t.ok(is_build_error(e) and e.message == message, e.message)
    end
    t.eq(unpaired_message(), before)

    -- Fact 8: a joint with no pair is refused at write time.
    local e = t.raises(function() arm:step_text() end)
    t.ok(is_build_error(e) and e.message ==
      "assembly_step: assembly 'arm': joint 'back' has no pair; a mechanism with pairs needs one on every joint (AP242)",
      e.message)

    -- Fact 9: pair_freedom_count.
    t.eq(bs.pair_freedom_count("spherical"), 3)
    t.eq(bs.pair_freedom_count("revolute"), 1)
    t.eq(bs.pair_freedom_count("fully_constrained"), 0)
    t.eq(bs.pair_freedom_count("not_a_kind"), 0)

    -- A rows/ranges argument of the wrong shape is refused with a BuildError before any
    -- C call.
    e = t.raises(function() arm:pair("free", "revolute", bs.Frame.xy(), { ranges = "not a list" }) end)
    t.ok(is_build_error(e) and e.message:find("ranges must be a list", 1, true), e.message)
    e = t.raises(function() arm:state("free", "not a list") end)
    t.ok(is_build_error(e) and e.message:find("rows must be a list", 1, true), e.message)

    arm:close()
    bracket:close()
    bolt:close()
    plate:close()
  end)

  -- Drives plan 4's round trip, as Python's _geared(): a pinion turning on `drive` meshes,
  -- by the gear pair `mesh` (radii 10 and 20, ratio -0.5, bevel 0.25, helical 0.125), with
  -- a wheel turning on `driven` about (30, 0).
  local function geared(mesh)
    local plate = bs.Solid.cuboid(40, 10, 2):named("plate")
    local pin = bs.Solid.cylinder(1, 6):named("pin")
    local hub = bs.Solid.cylinder(2, 4):named("hub")
    local gears = bs.Assembly("gears")
    gears:place(plate, bs.Frame.xy(), "frame")
    gears:place(pin, bs.Frame.xy({ 0, 0, 2 }), "pinion")
    gears:place(hub, bs.Frame.xy({ 35, 0, 2 }), "wheel")
    gears:link("base", { "frame" })
    gears:link("driver", { "pinion" })
    gears:link("follower", { "wheel" })
    gears:joint("drive", "base", "driver")
    gears:joint("driven", "base", "follower")
    gears:joint("mesh", "driver", "follower")
    gears:pair("drive", "revolute", bs.Frame.xy({ 0, 0, 2 }))
    gears:pair("driven", "revolute", bs.Frame.xy({ 30, 0, 2 }))
    if mesh then
      gears:pair_with("mesh", "gear", bs.Frame.xy({ 0, 0, 2 }), nil, { 10, 20, -0.5, 0.25, 0.125 })
    end
    return gears, { plate, pin, hub }
  end

  t.test("a gear pair round trips and poses from its driver", function()
    local gears, parts = geared(true)
    local scene = gears:to_scene()
    local joints = {}
    for _, j in ipairs(scene.joints) do joints[j.name] = j end
    local mesh = joints.mesh.pair
    t.eq(mesh.kind, "other")
    t.eq(mesh.kind_name, "gear")
    local want_params = { 10, 20, -0.5, 0.25, 0.125 }
    t.eq(#mesh.parameters, 5)
    for i = 1, 5 do t.near(mesh.parameters[i], want_params[i], 1e-12) end
    t.eq(joints.drive.pair.kind_name, "revolute")
    t.eq(#joints.drive.pair.parameters, 0)

    -- the driver alone turns the wheel by ratio x 0.4 about (30, 0): nothing to report
    local pose = scene:pose({ { joint = joints.drive, values = { 0.4 } } })
    t.eq(#pose.diagnostics, 0)
    t.eq(#pose.unsolved, 0)
    local wheel = scene.links[3].nodes[1]
    local m = pose:transform(wheel)
    t.near(m[1][4], 30 + 5 * math.cos(-0.2), 1e-9)
    t.near(m[2][4], 5 * math.sin(-0.2), 1e-9)
    t.near(m[3][4], 2.0, 1e-9)

    -- both sides given, against the law: one diagnostic, in the kernel's words
    pose = scene:pose({ { joint = joints.drive, values = { 0.4 } }, { joint = joints.driven, values = { 0.4 } } })
    t.eq(#pose.diagnostics, 1)
    local prefix = "coupling 'mesh': both 'drive' and 'driven' are given and disagree by"
    t.eq(pose.diagnostics[1]:sub(1, #prefix), prefix)
    scene:close()
    gears:close()
    for _, p in ipairs(parts) do p:close() end
  end)

  t.test("pair_with refuses a wrong parameter count", function()
    local gears, parts = geared(false)
    local e = t.raises(function() gears:pair_with("mesh", "gear", bs.Frame.xy(), nil, { 10, 20 }) end)
    t.ok(is_build_error(e), e.message)
    t.eq(e.message, "pair: a gear takes 3 or 5 parameters, not 2")
    gears:pair_with("mesh", "gear", bs.Frame.xy(), nil, { 10, 20, -0.5 })   -- unchanged: it takes one now
    gears:close()
    for _, p in ipairs(parts) do p:close() end
  end)

  -- Python's _paired(): the mechanism's pairs, a state `reach` and a base.
  local function paired()
    local bolt, plate, bracket, arm = mechanism()
    bracket:pair("screw", "prismatic", bs.Frame.xy({ 1, 2, 3 }), { end_frame = bs.Frame.xy({ 4, 2, 3 }) })
    arm:pair("shoulder", "revolute", bs.Frame.xy({ 0, 0, 10 }), { ranges = { { -1.5, 1.5 } } })
    arm:state("reach", { { "shoulder", { 0.5 } } })
    arm:base("ground")
    return arm, { bolt, plate, bracket }
  end

  -- Python's _posed_frame(): two copies of a bracket whose bolt turns on `turn`, placed as
  -- `left` and `right/rear`.
  local function posed_frame()
    local bolt = bs.Solid.cuboid(1, 1, 6):named("bolt")
    local plate = bs.Solid.cuboid(20, 10, 2):named("plate")
    local bracket = bs.Assembly("bracket")
    bracket:place(plate, bs.Frame.xy())
    bracket:place(bolt, bs.Frame.xy({ 5, 5, 2 }))
    bracket:link("fixed", { "plate" })
    bracket:link("bolts", { "bolt" })
    bracket:joint("turn", "fixed", "bolts")
    bracket:pair("turn", "revolute", bs.Frame.xy({ 10, 5, 2 }))
    local frame = bs.Assembly("frame")
    frame:place(bracket, bs.Frame.xy(), "left")
    frame:place(bracket, bs.Frame.xy({ 100, 0, 0 }), "right/rear")
    return frame, { bolt, plate, bracket }
  end

  t.test("posed moves the shoulder and the screw, read back through to_scene", function()
    local arm, keep = paired()
    local rest_scene = arm:to_scene()
    local function link_named(scene, name)
      for _, l in ipairs(scene.links) do if l.name == name then return l end end
    end
    local upper = link_named(rest_scene, "upper arm")
    local pin_i
    for i, n in ipairs(upper.nodes) do
      local tr = n.transform
      if all_near({ tr[1][4], tr[2][4], tr[3][4] }, { 5, 5, 2 }, 1e-9) then pin_i = i end
    end
    t.ok(pin_i ~= nil, "the upper arm node at (5, 5, 2) exists")
    local turned = arm:pose({ shoulder = 0.5 })
    t.eq(turned.name, "arm")
    local scene = turned:to_scene()
    local tr = link_named(scene, "upper arm").nodes[pin_i].transform
    t.ok(all_near({ tr[1][4], tr[2][4], tr[3][4] },
      { 5 * math.cos(0.5) - 5 * math.sin(0.5), 5 * math.sin(0.5) + 5 * math.cos(0.5), 2.0 }, 1e-9))
    -- a key given as a list of names, a row list, and a value as a list
    local slid = arm:pose({ { { "upper", "screw" }, { 5.0 } } }):to_scene()
    local rest_bolts, slid_bolts = link_named(rest_scene, "bolts").nodes, link_named(slid, "bolts").nodes
    t.eq(#slid_bolts, #rest_bolts)
    for i, n in ipairs(slid_bolts) do
      local a, b = n.transform, rest_bolts[i].transform
      t.ok(all_near({ a[1][4], a[2][4], a[3][4] }, { b[1][4] + 2, b[2][4], b[3][4] }, 1e-9))
    end
    slid:close()
    scene:close()
    rest_scene:close()
    turned:close()
    arm:close()
    for _, p in ipairs(keep) do p:close() end
  end)

  t.test("posed refuses an ambiguous name and takes a path with a slash", function()
    local frame, keep = posed_frame()
    local before = no_stamp(frame:step_text())
    local e = t.raises(function() frame:pose({ turn = 0.3 }) end)
    t.ok(is_build_error(e), e.message)
    t.eq(e.message, "posed: 'turn' names 2 joints: left/turn, right\\/rear/turn; give one by its path")
    local posed = frame:pose({ { "right\\/rear/turn", 0.3 } })
    t.eq(posed.name, "frame")
    t.ok(no_stamp(posed:step_text()) ~= before)
    local again = frame:pose({ { { "right/rear", "turn" }, 0.3 } })   -- the list form escapes for us
    t.eq(no_stamp(again:step_text()), no_stamp(posed:step_text()))
    local zero = frame:pose({ ["right\\/rear/turn"] = 0.0 })
    t.eq(no_stamp(zero:step_text()), before)
    t.eq(no_stamp(frame:pose():step_text()), before)   -- no rows at all
    t.eq(no_stamp(frame:step_text()), before)
    zero:close(); again:close(); posed:close(); frame:close()
    for _, p in ipairs(keep) do p:close() end
  end)

  t.test("posed takes a state and a ground and refuses with the kernel's words", function()
    local arm, keep = paired()
    local before = no_stamp(arm:step_text())
    local by_state = arm:pose(nil, "reach")
    local by_row = arm:pose({ shoulder = { 0.5 } })
    t.eq(no_stamp(by_state:step_text()), no_stamp(by_row:step_text()))
    local held = arm:pose({ shoulder = 0.5 }, nil, "upper arm")
    t.ok(no_stamp(held:step_text()) ~= no_stamp(by_row:step_text()))
    local e = t.raises(function() arm:pose({ shoulder = 2.0 }) end)
    t.ok(is_build_error(e), e.message)
    t.eq(e.message, "posed: value 0 of joint 'shoulder' is 2, outside its range")
    e = t.raises(function() arm:pose(nil, "fold") end)
    t.ok(is_build_error(e), e.message)
    t.eq(e.message, "posed: assembly 'arm' has no state named 'fold'")
    t.eq(no_stamp(arm:step_text()), before)
    held:close(); by_row:close(); by_state:close(); arm:close()
    for _, p in ipairs(keep) do p:close() end
  end)

  t.test("posed refuses a gear coupling given on both sides and takes the driver alone", function()
    local gears, parts = geared(true)
    local before = no_stamp(gears:step_text())
    local ok = gears:pose({ drive = 0.4 })
    t.eq(ok.name, "gears")
    local e = t.raises(function() gears:pose({ drive = 0.4, driven = 0.4 }) end)
    t.ok(is_build_error(e), e.message)
    local prefix = "posed: assembly 'gears': coupling 'mesh': both 'drive' and 'driven' are given and disagree by"
    t.eq(e.message:sub(1, #prefix), prefix)
    t.eq(no_stamp(gears:step_text()), before)
    ok:close()
    gears:close()
    for _, p in ipairs(parts) do p:close() end
  end)

  t.test("a sequence is written and reads back, and a bad one is refused exactly", function()
    local bolt, plate, bracket, arm = mechanism()
    arm:pair("shoulder", "revolute", bs.Frame.xy({ 0, 0, 10 }), { ranges = { { -1.5, 1.5 } } })
    bracket:pair("screw", "prismatic", bs.Frame.xy({ 1, 2, 3 }), { end_frame = bs.Frame.xy({ 4, 2, 3 }) })
    arm:state("reach", { { "shoulder", { 0.5 } } })
    arm:state("rest", { { "shoulder", { 0.0 } } })
    arm:sequence("swing", { { "rest", 0.0, "linear" }, { "reach", 1.0, "linear" } }, true)
    local scene = arm:to_scene()
    local sequences = scene.sequences
    t.eq(#sequences, 1)
    local swing = sequences[1]
    t.eq(swing.name, "swing")
    t.eq(swing.closed, true)
    t.eq(swing.seconds_per_unit, 1)
    t.eq(#swing.segments, 2)
    t.eq(swing.segments[1].state.name, "rest")
    t.eq(swing.segments[1].t, 0)
    t.eq(swing.segments[1].interpolation, "linear")
    t.eq(swing.segments[2].state.name, "reach")
    t.eq(swing.segments[2].t, 1)
    t.eq(swing.segments[2].interpolation, "linear")
    scene:close()
    local e = t.raises(function()
      arm:sequence("bad", { { "rest", 0.0, "linear" }, { "nowhere", 1.0, "linear" } })
    end)
    t.ok(is_build_error(e), e.message)
    t.eq(e.message, "sequence: assembly 'arm' has no state named 'nowhere'")
    arm:close()
    bracket:close()
    bolt:close()
    plate:close()
  end)

  -- Controller ruling: fact 10 -- a one-sided range survives the round trip. Without
  -- this, an implementation that sends has_lower/has_upper as always-true would pass
  -- every other fact.
  t.test("a pair's one-sided range survives the round trip", function()
    local plate = bs.Solid.cuboid(20, 10, 2):named("plate")
    local bolt = bs.Solid.cylinder(1, 6):named("bolt")

    local hinge = bs.Assembly("hinge")
    hinge:place(plate, XY, "base")
    hinge:place(bolt, { 0, 0, 2, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, "arm")
    hinge:link("base", { "base" })
    hinge:link("arm", { "arm" })
    hinge:joint("j", "base", "arm")
    hinge:pair("j", "revolute", bs.Frame.xy(), { ranges = { { nil, 1.0 } } })

    local scene = hinge:to_scene()
    local j
    for _, joint in ipairs(scene.joints) do if joint.name == "j" then j = joint end end
    local freedoms = j.pair.freedoms
    t.eq(#freedoms, 1)
    t.eq(freedoms[1].lower, nil)
    t.near(freedoms[1].upper, 1.0, 1e-9)
    scene:close()

    hinge:close()
    bolt:close()
    plate:close()
  end)

  -- One edge, face or corner where a list is taken is refused, named, before the kernel is
  -- asked: this wrapper once read `fillet(edge, 1)` as no edges.
  t.test("a list argument refuses one edge, face or corner, or a bad item, by name", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local edge = cube.edge_rows[1]
    local cases = {
      { "fillet", "edges", true, function(x) return cube:fillet(x, 0.5) end },
      { "chamfer", "edges", true, function(x) return cube:chamfer(x, 0.5) end },
      { "edges_coloured", "edges", true, function(x) return cube:edges_coloured("#f00", x) end },
      { "drop_faces", "faces", false, function(x) return cube:drop_faces(x) end },
      { "shell", "open", false, function(x) return cube:shell(1, x) end },
      { "push_pull", "face", false, function(x) return cube:push_pull(x, 1) end },
      { "round", "corners", false, function(x) return bs.Profile.rect(10, 10):round(1, x) end },
    }
    local function says(err, text)
      local message = type(err) == "table" and err.message or tostring(err)
      if message ~= text then error(("expected %q, got %q"):format(text, message), 2) end
    end
    for _, c in ipairs(cases) do
      local call, param, edges, run = c[1], c[2], c[3], c[4]
      local items = edges and "Edge objects or indices" or "indices"
      local item = edges and "an Edge or an index" or "an index"
      -- push_pull's own single form refuses a non-index by its own message (see
      -- "push_pull's single face is a face index, or refused by name" below), not the
      -- list checker's wording.
      if call == "push_pull" then
        says(t.raises(function() run(edge) end), "push_pull: face must be a face index or a list of indices, not an Edge")
      else
        says(t.raises(function() run(edge) end), ("%s: %s must be a list of %s, not an Edge"):format(call, param, items))
      end
      if call ~= "push_pull" then   -- one face index is push_pull's own single form
        says(t.raises(function() run(5) end), ("%s: %s must be a list of %s, not 5"):format(call, param, items))
      end
      if call == "push_pull" then
        says(t.raises(function() run("abc") end), "push_pull: face must be a face index or a list of indices, not 'abc'")
      else
        says(t.raises(function() run("abc") end), ("%s: %s must be a list of %s, not 'abc'"):format(call, param, items))
      end
      says(t.raises(function() run({ "abc" }) end), ("%s: %s[1] is not %s: 'abc'"):format(call, param, item))
      says(t.raises(function() run({ 0, 2.5 }) end), ("%s: %s[2] is not %s: 2.5"):format(call, param, item))
      says(t.raises(function() run({ -1 }) end), ("%s: %s[1] is not %s: -1"):format(call, param, item))
      says(t.raises(function() run({ 2 ^ 32 }) end), ("%s: %s[1] is not %s: 4294967296"):format(call, param, item))
    end
    if cube:drop_faces({ 0, 1 }).face_count ~= 4 then error("drop_faces({0, 1}) should leave 4 faces") end
    if not (cube:fillet({ edge, 1 }, 0.5).face_count > 6) then error("fillet({edge, 1}) should round two edges") end
    -- An Edge inside a non-edge list names itself "an Edge", not its table repr.
    says(t.raises(function() cube:drop_faces({ edge }) end), "drop_faces: faces[1] is not an index: an Edge")
  end)

  -- push_pull's face is one face index or a list of them; anything else -- a
  -- non-integral number, an out-of-range whole number, a string, an Edge or nil -- is
  -- refused by push_pull's own name, not the list checker's wording.
  t.test("push_pull's single face is a face index, or refused by name", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local edge = cube.edge_rows[1]
    local function says(err, text)
      local message = type(err) == "table" and err.message or tostring(err)
      if message ~= text then error(("expected %q, got %q"):format(text, message), 2) end
    end
    local function message(thing)
      return ("push_pull: face must be a face index or a list of indices, not %s"):format(thing)
    end
    says(t.raises(function() cube:push_pull(2.5, 1) end), message("2.5"))
    says(t.raises(function() cube:push_pull(-1, 1) end), message("-1"))
    says(t.raises(function() cube:push_pull(2 ^ 32, 1) end), message("4294967296"))
    says(t.raises(function() cube:push_pull("abc", 1) end), message("'abc'"))
    says(t.raises(function() cube:push_pull(edge, 1) end), message("an Edge"))
    says(t.raises(function() cube:push_pull(nil, 1) end), message("nil"))
    t.eq(cube:push_pull(0, 1).face_count, 6)
    t.eq(cube:push_pull({ 0 }, 1).face_count, 6)
  end)

  -- Lua's `#` stops at a border, so `{ 5, nil, 7 }` can read as one item and the 7 go
  -- missing without a word; and a list's named keys were ignored. A hole is refused at
  -- its first missing place, a named key as not a list.
  t.test("a list argument with a hole or a named key is refused, not shortened", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local function says(err, text)
      local message = type(err) == "table" and err.message or tostring(err)
      if message ~= text then error(("expected %q, got %q"):format(text, message), 2) end
    end
    for _, c in ipairs({
      { "drop_faces", "faces", "indices", "an index", function(x) return cube:drop_faces(x) end },
      { "fillet", "edges", "Edge objects or indices", "an Edge or an index", function(x) return cube:fillet(x, 0.5) end },
      { "shell", "open", "indices", "an index", function(x) return cube:shell(1, x) end },
      { "round", "corners", "indices", "an index", function(x) return bs.Profile.rect(10, 10):round(1, x) end },
    }) do
      local call, param, items, item, run = c[1], c[2], c[3], c[4], c[5]
      says(t.raises(function() run({ 5, nil, 1 }) end), ("%s: %s[2] is not %s: nil"):format(call, param, item))
      says(t.raises(function() run({ [1] = 0, [3] = 1 }) end), ("%s: %s[2] is not %s: nil"):format(call, param, item))
      -- One stray huge index is a hole at its first missing place, found without walking
      -- to it (or sizing an array by it: a billion would be gigabytes, and a plain Lua error).
      says(t.raises(function() run({ [1] = 0, [1000000000] = 1 }) end), ("%s: %s[2] is not %s: nil"):format(call, param, item))
      local keyed = { 0, 1, foo = "bar" }
      says(t.raises(function() run(keyed) end), ("%s: %s must be a list of %s, not %s"):format(call, param, items, tostring(keyed)))
    end
  end)

  -- ---- machining: to_arcs, offset, section, and a CAM job -----------------------------

  -- The XY footprint of `profile`: extrude it by 1 and read the solid's bounds, as the
  -- shared recipe suggests for a wrapper with no dedicated outline reader for this.
  local function footprint(profile)
    local b = bs.Solid.extrude(profile, XY, 1).bounds
    return b[1][1], b[2][1], b[1][2], b[2][2]
  end

  t.test("offset grows and shrinks a rectangle, an empty table past its own width", function()
    local grown = bs.Profile.rect(20, 10):offset(2)
    t.eq(#grown, 1)
    local x0, x1, y0, y1 = footprint(grown[1])
    t.near(x0, -12, 1e-6) t.near(x1, 12, 1e-6) t.near(y0, -7, 1e-6) t.near(y1, 7, 1e-6)

    local shrunk = bs.Profile.rect(20, 10):offset(-2)
    t.eq(#shrunk, 1)
    x0, x1, y0, y1 = footprint(shrunk[1])
    t.near(x0, -8, 1e-6) t.near(x1, 8, 1e-6) t.near(y0, -3, 1e-6) t.near(y1, 3, 1e-6)

    t.eq(#bs.Profile.rect(20, 10):offset(-6), 0)

    local e = t.raises(function() bs.Profile.rect(20, 10):offset(0 / 0) end, "profile_offset: distance must be finite")
    t.ok(is_build_error(e))
  end)

  t.test("to_arcs fits a closed spline's free-form sides within tolerance", function()
    local spline = bs.Profile.spline({ { 0, 0 }, { 10, 0 }, { 10, 10 }, { 0, 10 } }, 3, nil, true)
    local sx0, sx1, sy0, sy1 = footprint(spline)
    local arcs = spline:to_arcs(0.01)
    local ax0, ax1, ay0, ay1 = footprint(arcs)
    t.ok(math.abs(ax0 - sx0) < 0.011 and math.abs(ax1 - sx1) < 0.011, "to_arcs footprint stays within tolerance")
    t.ok(math.abs(ay0 - sy0) < 0.011 and math.abs(ay1 - sy1) < 0.011, "to_arcs footprint stays within tolerance")

    local e = t.raises(function() bs.Profile.rect(5, 5):to_arcs(-1) end,
      "profile_to_arcs: tolerance must be positive and finite")
    t.ok(is_build_error(e))
  end)

  t.test("section cuts a cuboid at Z, empty past it, refused inside a face", function()
    local cub = bs.Solid.cuboid(20, 10, 5)
    local secs = cub:section(0)
    t.eq(#secs, 1)
    local x0, x1, y0, y1 = footprint(secs[1])
    t.near(x0, -10, 1e-6) t.near(x1, 10, 1e-6) t.near(y0, -5, 1e-6) t.near(y1, 5, 1e-6)

    t.eq(#cub:section(50), 0)

    local e = t.raises(function() cub:section(2.5) end)
    t.ok(is_build_error(e))
    t.ok(e.message:find("solid_section: a face lies in the plane", 1, true) ~= nil, e.message)
  end)

  t.test("a pocketed block reports its four uncut corners, and lists operations", function()
    local part = bs.Solid.cuboid(40, 30, 10):translate(0, 0, 5)
    local cutter = bs.Solid.cuboid(20, 10, 8):translate(0, 0, 6)
    part = part:cut(cutter)

    local flat = bs.Tool.flat(1, 6, 20, 800, 200, 12000)
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    local report = job:machine(part, flat)
    t.eq(#report, 4)
    local lines = 0
    for _ in report.text:gmatch("[^\n]+") do lines = lines + 1 end
    t.eq(lines, 4)
    for _, item in ipairs(report) do
      t.eq(item.kind, "corner")
      t.eq(#item.at, 3)
      t.ok(item.size > 0)
      t.ok(#item.region > 0)
    end
    local ops = job:operations()
    t.ok(#ops > 0)
    for _, op in ipairs(ops) do
      t.eq(type(op.kind), "string")
      t.eq(type(op.tool), "number")
      t.eq(type(op.params), "table")
    end
    job:close()
  end)

  -- Rest machining: a list of end mills, each pass at the first that fits; every item
  -- carries the Z range it covers.
  local function pocketed_block()
    local part = bs.Solid.cuboid(40, 30, 10):translate(0, 0, 5)
    return part:cut(bs.Solid.cuboid(20, 10, 8):translate(0, 0, 6))
  end

  t.test("one end mill's report items carry the Z range they cover", function()
    local part = pocketed_block()
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    local report = job:machine(part, bs.Tool.flat(1, 6, 20, 800, 200, 12000))
    t.eq(#report, 4)
    for _, item in ipairs(report) do
      t.near(item.top, 10, 1e-6)
      t.near(item.bottom, 2, 1e-6)
    end
    job:close()
  end)

  t.test("a list of two end mills rests the corners on the second", function()
    local part = pocketed_block()
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    local big = bs.Tool.flat(1, 6, 20, 800, 200, 12000)
    local small = bs.Tool.flat(2, 2, 20, 800, 200, 12000)
    local report = job:machine(part, { big, small })
    t.eq(#report, 4)
    for _, item in ipairs(report) do
      t.ok(item.reason:find("T2 (2 mm)", 1, true) ~= nil, item.reason)
      t.near(item.top, 10, 1e-6)
      t.near(item.bottom, 2, 1e-6)
    end
    local pocket_with_2 = false
    for _, op in ipairs(job:operations()) do
      if op.kind == "pocket" and op.tool == 2 then pocket_with_2 = true end
    end
    t.ok(pocket_with_2, "operations() has a pocket with tool 2")
    job:close()
  end)

  t.test("corner_relief true notches the corners with the second end mill", function()
    local part = pocketed_block()
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    local big = bs.Tool.flat(1, 6.0, 20.0, 800.0, 200.0, 12000.0)
    local small = bs.Tool.flat(2, 2.0, 20.0, 800.0, 200.0, 12000.0)
    local report = job:machine(part, { big, small }, nil, nil, nil, 0.3, nil, true)
    t.eq(#report, 4)
    for _, item in ipairs(report) do
      t.eq(item.kind, "relief")
      t.ok(item.reason:find("corner relieved by T2 (2 mm): a notch 0.293 mm into the walls", 1, true) == 1, item.reason)
    end
    t.near(report[1].size, 1 - math.sqrt(0.5), 1e-6)
    job:close()
  end)

  t.test("corner_relief true with a single Tool notches its own corners", function()
    local part = pocketed_block()
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    local small = bs.Tool.flat(2, 2.0, 20.0, 800.0, 200.0, 12000.0)
    local report = job:machine(part, small, nil, nil, nil, 0.3, nil, true)
    t.eq(#report, 4)
    for _, item in ipairs(report) do
      t.eq(item.kind, "relief")
      t.ok(item.reason:find("corner relieved by T2 (2 mm): a notch 0.293 mm into the walls", 1, true) == 1, item.reason)
    end
    job:close()
  end)

  t.test("corner_relief false or left out keeps the corners", function()
    local part = pocketed_block()
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    local big = bs.Tool.flat(1, 6.0, 20.0, 800.0, 200.0, 12000.0)
    local small = bs.Tool.flat(2, 2.0, 20.0, 800.0, 200.0, 12000.0)
    local report = job:machine(part, { big, small }, nil, nil, nil, 0.3, nil, false)
    t.eq(#report, 4)
    for _, item in ipairs(report) do t.eq(item.kind, "corner") end
    job:close()
  end)

  t.test("an empty list of end mills is refused and leaves the job as it was", function()
    local part = pocketed_block()
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    local e = t.raises(function() job:machine(part, {}) end)
    t.ok(is_build_error(e))
    t.ok(e.message:find("machine: at least one end mill is needed", 1, true) ~= nil, e.message)
    t.eq(#job:operations(), 0)
    job:close()
  end)

  -- `{ big, nil }` has length 1 and reads as one tool; a list is counted by its keys, so
  -- a hole before the last key is a nil tool, refused at its place.
  t.test("a nil in the list of end mills is refused, not shortened", function()
    local part = pocketed_block()
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    local big = bs.Tool.flat(1, 6, 20, 800, 200, 12000)
    local small = bs.Tool.flat(2, 2, 20, 800, 200, 12000)
    local e = t.raises(function() job:machine(part, { big, [3] = small }) end)
    t.ok(tostring(type(e) == "table" and e.message or e):find("machine: end_mill[2] must be a Tool", 1, true) ~= nil, tostring(e))
    t.eq(#job:operations(), 0)
    job:close()
  end)

  t.test("the plate: faced, pocketed and drilled, an empty report, gcode and camotics files", function()
    local base = bs.Profile.rect(80, 50):round(6)
    local part = bs.Solid.extrude(base, XY, 12)
    local pocket_profile = bs.Profile.rect(40, 24):round(4):with_hole(bs.Profile.circle(5))
    local pocket_frame = { 0, 0, 7, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
    part = part:cut(bs.Solid.extrude(pocket_profile, pocket_frame, 5))
    for _, xy in ipairs({ { 32, 17 }, { 32, -17 }, { -32, 17 }, { -32, -17 } }) do
      part = part:cut(bs.Solid.cylinder(3, 12):translate(xy[1], xy[2], 0))
    end

    local flat = bs.Tool.flat(1, 6, 20, 800, 200, 12000)
    local drill_tool = bs.Tool.drill(2, 6, 30, 150, 3000)
    local job = bs.Job(bs.Stock.around(part, 3), 25, 1.0, 0.01, "plate")
    local report = job:machine(part, flat, { drill_tool })
    t.eq(#report, 0)
    t.eq(report.text, "nothing left uncut")

    local ops = job:operations()
    t.ok(#ops > 0)
    t.eq(ops[1].kind, "face")
    local has_pocket = false
    for _, op in ipairs(ops) do if op.kind == "pocket" then has_pocket = true end end
    t.ok(has_pocket, "operations() contains a pocket")
    local last = ops[#ops]
    t.eq(last.kind, "drill")
    t.eq(last.params.points, 4)
    t.eq(last.params.peck, nil)

    local progs = job:gcode()
    t.eq(#progs, 2)
    for _, p in ipairs(progs) do
      t.eq(type(p.tool), "number")
      t.ok(p.name ~= "")
      t.ok(#p.text > 0)
    end

    local out = t.tmp("plate-camotics/plate.camotics")
    local written = job:write_camotics(out)
    t.ok(#written > 0)
    for _, w in ipairs(written) do
      local f = io.open(w, "rb")
      t.ok(f ~= nil, "write_camotics wrote " .. w)
      if f then f:close() end
    end
    job:close()
  end)

  t.test("write_camotics makes a directory whose name has a single quote and a space", function()
    local part = bs.Solid.cuboid(40, 30, 10)
    local flat = bs.Tool.flat(1, 6, 20, 800, 200, 12000)
    local job = bs.Job(bs.Stock.around(part, 2), 20)
    job:face(flat, 2, 2, 2)

    local out = t.tmp("o'brien's plate/plate.camotics")
    local written = job:write_camotics(out)
    t.ok(#written > 0)
    for _, w in ipairs(written) do
      local f = io.open(w, "rb")
      t.ok(f ~= nil, "write_camotics wrote " .. w)
      if f then f:close() end
    end
    job:close()
  end)

  t.test("a drill as the end mill is refused, and leaves operations() empty", function()
    local part = bs.Solid.cuboid(40, 30, 10)
    local drill_tool = bs.Tool.drill(2, 6, 30, 150, 3000)
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    local e = t.raises(function() job:machine(part, drill_tool) end)
    t.ok(is_build_error(e))
    t.ok(e.message:find("end mill must not be a drill", 1, true) ~= nil, e.message)
    t.eq(#job:operations(), 0)
    job:close()
  end)

  t.test("a NUL in a job name or a CAMotics stem is refused in the kernel's words", function()
    local part = bs.Solid.cuboid(40, 30, 10)
    local nul_name = "job: a name must be non-empty and without brackets, slashes, quotes, control characters, or : * ? < > |"
    local e = t.raises(function() bs.Job(bs.Stock.around(part, 2), 30, 1.0, 0.01, "a\0b") end)
    t.ok(is_build_error(e))
    t.eq(e.message, nul_name)
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    e = t.raises(function() job:write_camotics(t.tmp("nul-stem/a\0b.camotics")) end)
    t.ok(is_build_error(e))
    t.eq(e.message, nul_name)
    job:close()
  end)

  t.test("a closed Job refuses a later call", function()
    local part = bs.Solid.cuboid(40, 30, 10)
    local job = bs.Job(bs.Stock.around(part, 2), 30)
    job:close()
    job:close() -- idempotent
    local e = t.raises(function() job:operations() end, "job: closed")
    t.ok(is_build_error(e))
  end)

  -- A 90-degree V bevelling a hole's rim: width 1, tip offset 0.5 put the tip at
  -- 10 - 1 / tan 45 - 0.5 = 8.5 and the centre on the circle of 8 - 0.5.
  t.test("a chamfer runs the V-bit at its hand-worked depth and offset, and refuses by name", function()
    local vbit = bs.Tool.vbit(4, 6, math.pi / 2, 10, 500, 100, 18000)
    local rim = bs.Profile.circle(8)
    local job = bs.Job(bs.Stock.box({ -15, -10, 0 }, { 15, 10, 10 }), 30)
    job:chamfer(vbit, rim, 10, 1, 0.5, "inside", 2)
    local ops = job:operations()
    t.eq(#ops, 1)
    t.eq(ops[1].kind, "chamfer")
    t.eq(ops[1].params.side, "inside")
    t.near(ops[1].params.bottom, 8.5, 1e-12)
    local text = job:gcode()[1].text
    t.ok(text:find("\nX7.5 Y0\n", 1, true) ~= nil and text:find("Z8.5", 1, true) ~= nil, text)
    local e = t.raises(function() job:chamfer(bs.Tool.flat(1, 6, 20, 800, 200, 12000), rim, 10, 1) end)
    t.ok(is_build_error(e))
    t.eq(e.message, "chamfer: a chamfer needs a V-bit")
    e = t.raises(function() job:chamfer(vbit, rim, 10, 1, 0, "on") end)
    t.eq(e.message, "side must be 'outside' or 'inside'")
    t.eq(#job:operations(), 1)
  end)

  -- Speeds and feeds by rpm = Vc 1000 / (pi D) and F = rpm fz z, capped; a pocket in
  -- aluminium and two drilled holes timed per operation, the drill's time by its
  -- hand-counted moves.
  t.test("a cutting table feeds tools and a job is timed per operation", function()
    local table_ = bs.CuttingTable()
    t.near(table_:rpm("aluminium", "carbide", 6), 300 * 1000 / (math.pi * 6), 1e-9)
    t.near(table_:feed("aluminium", "carbide", 6, 2, 12000), 1200, 1e-9)
    t.near(table_:feed("aluminium", "carbide", 6, 2, 12000, 900), 900, 1e-9)
    local e = t.raises(function() table_:rpm("aluminium", "cobalt", 6) end)
    t.ok(is_build_error(e))
    t.ok(e.message:find('tool material must be "hss" or "carbide"', 1, true) ~= nil, e.message)
    t.ok(is_build_error(t.raises(function() bs.CuttingTable(false):rpm("aluminium", "hss", 6) end)))
    table_:set("aluminium", "hss", 90, 0.04)
    local rpm = 90 * 1000 / (math.pi * 5)
    t.near(table_:rpm("aluminium", "hss", 5), rpm, 1e-9)

    local end_mill = table_:tool(bs.Tool.flat(1, 6, 20, 1, 1, 1), "aluminium", "carbide", 2, 12000)
    local drill = table_:tool(bs.Tool.drill(2, 5, 30, 1, 1), "aluminium", "hss", 2)
    local job = bs.Job(bs.Stock.box({ -20, -15, 0 }, { 20, 15, 20 }), 30)
    job:pocket(end_mill, bs.Profile.rect(20, 10), 20, 15, 2.4, 2)
    job:drill(drill, { { -15, -10 }, { 15, -10 } }, 20, 8)
    local time = job:machining_time(3000, nil, nil, 30)
    t.eq(#time.operations, 2)
    local pocket, hole = time.operations[1], time.operations[2]
    t.eq(pocket.kind, "pocket")
    t.eq(pocket.tool, 1)
    t.eq(hole.kind, "drill")
    t.eq(hole.tool, 2)
    t.eq(time.tool_changes, 1)
    t.near(pocket.rpm, 12000, 1e-6)
    t.near(pocket.feed, 1200, 1e-6)
    local feed = rpm * 0.04 * 2
    t.near(hole.feed, feed, 1e-6)
    t.near(hole.cutting_length, 26, 1e-6)
    t.near(hole.rapid_length, 74, 1e-6)
    t.near(hole.seconds, 26 / feed * 60 + 74 / 3000 * 60 + 30 + 2, 1e-6)
    t.near(time.total, pocket.seconds + hole.seconds, 1e-6)
    local names = {}
    for i, f in ipairs(hole.figures) do names[i] = f.name end
    t.eq(table.concat(names, ","), "diameter,rpm,feed,plunge,cutting_length,rapid_length,cutting_seconds,rapid_seconds,change_seconds,seconds")
    local last
    for line in tostring(time):gmatch("[^\n]+") do last = line end
    t.ok(last:sub(-#"(1 tool change)") == "(1 tool change)", last)
    t.ok(time.sheet:find("pocket", 1, true) ~= nil, time.sheet)
    local slower = job:machining_time(3000, nil, nil, 30, 500)
    t.ok(slower.total > time.total, tostring(slower.total))
    e = t.raises(function() job:machining_time(0) end)
    t.ok(is_build_error(e))
    t.ok(e.message:find("rapid rate must be positive", 1, true) ~= nil, e.message)
  end)

  t.test("job-T1/job-T2: face, contour, pocket and drill driven by hand, side mapping and refusals", function()
    local part = bs.Solid.cuboid(40, 30, 10)
    local flat = bs.Tool.flat(1, 6, 20, 800, 200, 12000)
    local drill_tool = bs.Tool.drill(2, 5, 30, 150, 3000)
    local outline = bs.Profile.rect(20, 10)
    local job = bs.Job(bs.Stock.around(part, 2), 30, 1.0, 0.01, "job", 2.0, 0.1)

    job:face(flat, 4, 4, 2)
    job:contour(flat, outline, 4, 0, "outside", 1.0, true, false)
    job:pocket(flat, outline, 4, 1, 3, 1.0)

    local contour_op
    for _, op in ipairs(job:operations()) do if op.kind == "contour" then contour_op = op end end
    t.ok(contour_op ~= nil)
    t.eq(contour_op.params.side, "outside") -- the library's own 0, read as Python reads it
    t.eq(contour_op.params.climb, true)
    t.eq(contour_op.params.open, false)

    -- a bad side is refused before the job changes, and leaves it unchanged
    local before = #job:operations()
    local e = t.raises(function() job:contour(flat, outline, 4, 0, "left") end)
    t.ok(is_build_error(e))
    t.eq(e.message, "side must be 'outside', 'inside' or 'on'")
    t.eq(#job:operations(), before)

    job:drill(drill_tool, { { 5, 5 }, { -5, -5 } }, 4, -2, 3)

    local ops = job:operations()
    local drill_op
    for _, op in ipairs(ops) do if op.kind == "drill" then drill_op = op end end
    t.ok(drill_op ~= nil)
    t.eq(drill_op.params.points, 2)
    t.eq(drill_op.params.peck, 3)

    local progs = job:gcode()
    t.eq(#progs, 2)
    t.eq(progs[1].text:sub(1, #"(cadaclysm: job-T1, T1 flat D6)\n"), "(cadaclysm: job-T1, T1 flat D6)\n")
    t.eq(progs[2].text:sub(1, #"(cadaclysm: job-T2, T2 drill D5)\n"), "(cadaclysm: job-T2, T2 drill D5)\n")
    job:close()
  end)

  -- ---- Solid:silhouette_beziers ---------------------------------------------------------
  -- The curves where a body's surfaces turn away from the eye. The assertions are on values
  -- that pin the layout, not only on lengths: a stride-16 unpack that reads a weight as a
  -- coordinate, or points shifted by one slice, still gives tables of the right length.

  t.test("a sphere's rim has its end points on it to 1e-9 and its end weights exactly one", function()
    local rim = bs.Solid.sphere(2):silhouette_beziers()
    t.ok(rim.count > 0, "a sphere gave no rim")
    t.eq(#rim.points, rim.count * 12, "three numbers a control point, four a curve")
    t.eq(#rim.weights, rim.count * 4, "four weights a curve")
    for c = 0, rim.count - 1 do
      -- Control points 0 and 3 are the arc's ends: on the sphere to 1e-9, with the end
      -- weights exactly 1. The interior control points are not checked, and the interior weights
      -- only to lie in (0, 1): both move with how the rim is subdivided.
      local o = c * 12
      local first = math.sqrt(rim.points[o + 1] ^ 2 + rim.points[o + 2] ^ 2 + rim.points[o + 3] ^ 2)
      local last = math.sqrt(rim.points[o + 10] ^ 2 + rim.points[o + 11] ^ 2 + rim.points[o + 12] ^ 2)
      t.near(first, 2, 1e-9, "arc " .. c .. ": first control point's radius")
      t.near(last, 2, 1e-9, "arc " .. c .. ": last control point's radius")
      local w = c * 4
      t.eq(rim.weights[w + 1], 1, "arc " .. c .. ": first weight")
      t.eq(rim.weights[w + 4], 1, "arc " .. c .. ": last weight")
      for k = 2, 3 do
        local weight = rim.weights[w + k]
        t.ok(weight > 0 and weight < 1, "arc " .. c .. ": interior weight " .. weight .. " is not in (0, 1)")
      end
    end
  end)

  t.test("a cylinder's rulings are polynomial, on its wall at y = 0, and span its height", function()
    local r, height = 1, 3
    local rulings = bs.Solid.cylinder(r, height):silhouette_beziers({ view = "front" })
    t.ok(rulings.count > 0, "a cylinder gave no rulings")
    t.eq(#rulings.points, rulings.count * 12)
    t.eq(#rulings.weights, rulings.count * 4)
    for k, w in ipairs(rulings.weights) do t.eq(w, 1, "weight " .. k .. " of a ruling is not 1") end
    local low, high = math.huge, -math.huge
    for k = 0, rulings.count * 4 - 1 do
      local x, y, z = rulings.points[k * 3 + 1], rulings.points[k * 3 + 2], rulings.points[k * 3 + 3]
      local where = "control point " .. k .. " (" .. x .. ", " .. y .. ", " .. z .. ")"
      t.near(math.sqrt(x * x + y * y), r, 1e-6, where .. " is off the cylinder's wall")
      -- hypot(x, y) is symmetric in x and y, so it cannot tell them apart. The front view looks
      -- along y and the silhouette of the cylinder sits on the x axis, at y = 0: that is what
      -- pins x against y. Only |x| and |y| are asserted, not the sign of x and not how many
      -- rulings there are.
      t.near(math.abs(x), r, 1e-6, where .. " is not at |x| = " .. r)
      t.ok(math.abs(y) <= 1e-6, where .. " is not at y = 0")
      low, high = math.min(low, z), math.max(high, z)
    end
    -- The rulings run cap to cap, so their z extent is the height: that pins z against x and y.
    t.near(high - low, height, 1e-6, "the rulings span z " .. low .. ".." .. high)
  end)

  t.test("an infinite tolerance is refused, and an all-planar body is the empty answer after it", function()
    local sphere = bs.Solid.sphere(2)
    -- Built BEFORE the refusal, not between it and the empty answer: every call that builds, reads or writes
    -- geometry in the library runs under its `guard` and clears the thread's error as its first act, so
    -- building the cuboid in between would have wiped the reason this test exists to leave behind. The frees
    -- do not clear (they only drop a box, outside the library's guard) and neither does reading the error, so
    -- a finalizer or destructor running between the refusal and the empty answer cannot wipe the slot either:
    -- the ordering holds even under a collection at the worst moment.
    local cuboid = bs.Solid.cuboid(10, 10, 10)
    local e = t.raises(function() sphere:silhouette_beziers({ tolerance = math.huge }) end, "silhouette: ")
    t.ok(is_build_error(e), "a refusal is a BuildError")
    -- The refusal above left its reason in the thread's error slot; the empty answer must not
    -- read it as its own. Nothing clears the slot between the refusal and the native call: this
    -- wrapper's default stroke is the literal 0x000000 (a string stroke would go through
    -- `colour_text` and `cadaclysm_blacksmith_parse_colour`, a `guard`, which would clear it), and
    -- `cadaclysm_blacksmith_svg_options_init` is a bare struct fill. So this pins the library's own
    -- clearing at the call's entry as well as the wrapper's not reading the slot early. Do not
    -- narrow it to the wording of the wrappers whose default stroke is colour text, where packing
    -- does clear the slot: that is not true here.
    local none
    t.ok(pcall(function() none = cuboid:silhouette_beziers() end),
      "an empty silhouette is an answer, not an error")
    t.eq(none.count, 0)
    t.eq(#none.points, 0)
    t.eq(#none.weights, 0)
  end)

  t.test("a silhouette is the caller's own: asking again for another eye leaves it alone", function()
    local sphere = bs.Solid.sphere(2)
    local first = sphere:silhouette_beziers({ view = "front" })
    local kept_points, kept_weights = {}, {}
    for i, v in ipairs(first.points) do kept_points[i] = v end
    for i, v in ipairs(first.weights) do kept_weights[i] = v end
    local second = sphere:silhouette_beziers({ view = "iso" })
    t.ok(second.count > 0, "the second view gave no rim")
    t.ok(second ~= first, "the second answer is the first table again")
    t.ok(not same(second.points, kept_points), "the two views gave the same silhouette, so this cannot tell a copy from a reused table")
    t.eq(first.count * 12, #kept_points)
    t.ok(same(first.points, kept_points), "the first answer's points changed under the second ask")
    t.ok(same(first.weights, kept_weights), "the first answer's weights changed under the second ask")
  end)
  -- ---- The Kiln: the SubD cage ----------------------------------------------------------
  -- Python's test_subd_* one for one (the plan's cage facts 1-16), with Lua's spellings: an
  -- edge is `{a, b}`, a selection `{kind = ..., ids = ...}`, positions a list of `{x, y, z}`.

  -- A list of the cages a test makes, every one closed by `keep.close()` (fact 16).
  local function subd_scope()
    local made = {}
    local keep = {}
    setmetatable(keep, { __call = function(_, cage) made[#made + 1] = cage return cage end })
    function keep.close() for _, cage in ipairs(made) do cage:close() end made = {} end
    return keep
  end

  -- A value as text, nested tables included, so two read-backs compare by equality.
  local function show(v)
    if type(v) ~= "table" then return tostring(v) end
    local parts = {}
    for i = 1, #v do parts[i] = show(v[i]) end
    local keys = {}
    for k in pairs(v) do if type(k) ~= "number" then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do parts[#parts + 1] = k .. "=" .. show(v[k]) end
    return "{" .. table.concat(parts, ",") .. "}"
  end

  local function flat_of(points)
    local out = {}
    for _, p in ipairs(points) do out[#out + 1] = p[1] out[#out + 1] = p[2] out[#out + 1] = p[3] end
    return out
  end

  t.test("subd: a cuboid round-trips through its parts, and every read is a copy", function()   -- fact 1
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid())
    local positions = cube.positions
    t.eq(#positions, 8)
    t.eq(#positions[1], 3)
    local sizes = {}
    for i, f in ipairs(cube.faces) do sizes[i] = #f end
    t.eq(show(sizes), show({ 4, 4, 4, 4, 4, 4 }))
    t.eq(#cube.creases, 0)
    t.eq(#cube.pins, 0)
    t.eq(cube.symmetry, nil)
    t.eq(cube.selection, nil)
    local was = positions[1][1]
    positions[1][1] = 99   -- a copy: writing to it changes nothing
    t.eq(cube.positions[1][1], was)
    local again = keep(bs.Subd.from_parts(cube.positions, cube.faces))
    t.eq(show(again.positions), show(cube.positions))
    t.eq(show(again.faces), show(cube.faces))
    -- a flat run of three a vertex is the same cage as `{x, y, z}` each
    t.eq(show(keep(bs.Subd.from_parts(flat_of(cube.positions), cube.faces)).positions), show(cube.positions))
    keep.close()
  end)

  t.test("subd: an edit returns a new cage with its selection and leaves the input alone", function()   -- fact 2
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid())
    local out = keep(cube:extrude({ 1 }, 1))
    t.eq(#out.positions, 12)
    t.eq(show(out.selection), show({ kind = "faces", ids = { 1 } }))
    t.eq(#cube.positions, 8, "the input is untouched")
    keep.close()
  end)

  t.test("subd: creases and pins round-trip", function()   -- fact 3
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid())
    local creased = keep(cube:crease({ { 0, 1 } }))
    local pinned = keep(creased:pin({ 6 }))
    t.eq(show(creased.selection), show({ kind = "edges", ids = { { 0, 1 } } }))
    t.eq(show(pinned.creases), show({ { 0, 1 } }))
    t.eq(show(pinned.pins), show({ 6 }))
    t.eq(show(pinned.selection), show({ kind = "vertices", ids = { 6 } }))
    local again = keep(bs.Subd.from_parts(pinned.positions, pinned.faces, pinned.creases, pinned.pins))
    t.eq(show({ again.creases, again.pins }), show({ { { 0, 1 } }, { 6 } }))
    t.eq(#keep(pinned:crease({ { 0, 1 } }, false)).creases, 0)
    t.eq(#keep(pinned:pin({ 6 }, false)).pins, 0)
    keep.close()
  end)

  t.test("subd: a mirrored half round-trips, and full/mirror_off bake it", function()   -- fact 4
    local keep = subd_scope()
    local whole = keep(bs.Subd.cuboid({ 2, 2, 2 }, { 2, 1, 1 }))
    local half = keep(whole:mirror_on("x"))
    t.eq(half.symmetry.axis, "x")
    t.ok(half.symmetry.tolerance > 0)
    t.eq(half.selection, nil)
    t.ok(#half.positions < #whole.positions)
    local again = keep(bs.Subd.from_parts(half.positions, half.faces, half.creases, half.pins, half.symmetry))
    t.eq(show(again.positions), show(half.positions))
    t.eq(show(again.symmetry), show(half.symmetry))
    t.eq(#keep(half:full()).positions, #whole.positions)
    t.eq(keep(half:mirror_off()).symmetry, nil)
    t.raises(function() whole:mirror_on("w") end, "axis")
    keep.close()
  end)

  t.test("subd: edge_loop lists the loop, the picked edge first", function()   -- fact 5
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid({ 2, 2, 2 }, { 2, 2, 2 }))
    local a, b = cube.faces[1][1], cube.faces[1][2]
    local loop = cube:edge_loop({ a, b })
    t.ok(#loop >= 4)
    for _, e in ipairs(loop) do t.eq(#e, 2) end
    t.eq(show(loop[1]), show({ math.min(a, b), math.max(a, b) }), "the picked edge first")
    keep.close()
  end)

  t.test("subd: edge_loop of a pair that is not an edge is empty, not a refusal", function()   -- fact 5
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid())
    local f = cube.faces[1]
    t.eq(#cube:edge_loop({ f[1], f[3] }), 0, "a face's diagonal is no edge")
    t.eq(#cube:edge_loop({ 0, 99 }), 0, "nor is a pair naming no vertex")
    keep.close()
  end)

  t.test("subd: transform rotates every vertex, or only the selected one", function()   -- fact 6
    -- 90 degrees about Z: (x, y, z) -> (-y, x, z), every corner of the cube; column-major.
    local flat = { 0, 1, 0, 0, -1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 }
    local nested = { { 0, -1, 0, 0 }, { 1, 0, 0, 0 }, { 0, 0, 1, 0 }, { 0, 0, 0, 1 } }   -- row-major
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid())
    local before = cube.positions
    local everything = { kind = "vertices", ids = { 0, 1, 2, 3, 4, 5, 6, 7 } }
    for _, matrix in ipairs({ flat, nested }) do
      local turned = keep(cube:transform(everything, matrix)).positions
      for i = 1, 8 do
        local x, y, z = before[i][1], before[i][2], before[i][3]
        t.near(turned[i][1], -y, 1e-12, "vertex " .. i .. " x")
        t.near(turned[i][2], x, 1e-12, "vertex " .. i .. " y")
        t.near(turned[i][3], z, 1e-12, "vertex " .. i .. " z")
      end
    end
    local one = keep(cube:transform({ kind = "vertices", ids = { 0 } }, flat)).positions
    t.near(one[1][1], -before[1][2], 1e-12)
    t.near(one[1][2], before[1][1], 1e-12)
    t.near(one[1][3], before[1][3], 1e-12)
    for i = 2, 8 do t.eq(show(one[i]), show(before[i]), "only vertex 0 moved") end
    keep.close()
  end)

  t.test("subd: transform translates an edge, inset and insert_loop edit, and bad ones are refused", function()   -- facts 6, 7
    local translate = { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 3, 0, 0, 1 }   -- column-major
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid())
    local moved = keep(cube:transform({ kind = "edges", ids = { { 0, 1 } } }, translate))
    t.eq(moved.positions[1][1], cube.positions[1][1] + 3)
    t.eq(show(moved.selection), show({ kind = "edges", ids = { { 0, 1 } } }))
    t.eq(#keep(cube:inset({ 1 }, 0.25)).faces, 6 + 4)
    local looped = keep(cube:insert_loop({ 0, 1 }))
    t.eq(#looped.positions, 8 + 4)
    t.eq(looped.selection.kind, "edges")
    t.raises(function() cube:insert_loop({ 0, 1 }, 1.5) end, "^bad selection: ")
    t.raises(function() cube:transform({ kind = "bodies", ids = { 0 } }, translate) end, "kind")
    t.raises(function() cube:transform({ kind = "vertices", ids = { 0 } }, { 1, 2, 3 }) end, "matrix")
    keep.close()
  end)

  t.test("subd subdivide: whole, one face, a bad face", function()
    local keep = subd_scope()
    local kiln = keep(bs.Subd.cuboid({ 2, 2, 2 }, { 2, 2, 2 }))
    t.eq(#keep(kiln:subdivide()).faces, 96)
    t.eq(#keep(kiln:subdivide({})).faces, 96)
    local one = keep(kiln:subdivide({ 1 }))
    t.eq(#one.faces, 27)
    t.eq(one.selection.kind, "faces")
    t.eq(#one.selection.ids, 4)
    t.raises(function() kiln:subdivide({ 999 }) end, "subdivide: face 999 is not in the cage")
    t.raises(function() kiln:subdivide({ 1.5 }) end, "subdivide: faces%[1%] is not an index")
    keep.close()
  end)

  t.test("subd: smooth_mesh is consistent, kept per level, and outlives its cage", function()   -- fact 8
    local cube = bs.Subd.cuboid()
    local mesh = cube:smooth_mesh(2)
    t.ok(getmetatable(mesh) == bs.SubdMesh)
    local n = #mesh.positions
    t.ok(n > 8)
    t.eq(#mesh.normals, n)
    for i = 1, n do
      local v = mesh.normals[i]
      t.near(math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3]), 1, 1e-9, "normal " .. i)
    end
    t.eq(#mesh.indices % 3, 0)
    for _, k in ipairs(mesh.indices) do t.ok(k < n) end
    t.eq(#mesh.triangle_face, #mesh.indices / 3)
    for _, f in ipairs(mesh.triangle_face) do t.ok(f < 6) end
    t.ok(#cube:smooth_mesh(1).positions < n)
    t.eq(show(cube:smooth_mesh(2).positions), show(mesh.positions))
    t.eq(#cube:smooth_mesh().positions, #cube:smooth_mesh(3).positions, "levels defaults to 3")
    t.raises(function() cube:smooth_mesh(7) end, "levels")
    cube:close()
    collectgarbage("collect")
    t.eq(#mesh.positions, n, "a mesh is a copy: it outlives its cage")
    t.eq(#mesh.normals, n)
    for _, k in ipairs(mesh.indices) do t.ok(k < n) end
    local v = mesh.normals[n]
    t.near(math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3]), 1, 1e-9)
  end)

  t.test("subd: pick finds the element, nil when nothing is near, and refuses a point not finite", function()   -- fact 9
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid())
    local corner = cube.positions[7]
    local mesh = cube:smooth_mesh(3)
    local best, best_d = 1, math.huge
    for i, p in ipairs(mesh.positions) do
      local d = (p[1] - corner[1]) ^ 2 + (p[2] - corner[2]) ^ 2 + (p[3] - corner[3]) ^ 2
      if d < best_d then best, best_d = i, d end
    end
    local point = mesh.positions[best]
    t.eq(cube:pick(point, "vertex"), 6)
    local edge = cube:pick(point, "edge")
    t.eq(type(edge), "table")
    t.eq(#edge, 2)
    t.ok(edge[1] == 6 or edge[2] == 6, show(edge))
    t.eq(type(cube:pick(point, "face")), "number")
    t.eq(cube:pick({ 100, 100, 100 }, "vertex"), nil, "nothing near is nil, not an error")
    t.raises(function() cube:pick(point, "body") end, "kind")
    t.raises(function() cube:pick({ 0 / 0, 0, 0 }, "face") end, "^bad selection: pick: point is not finite$")
    t.eq(cube:pick({ 100, 100, 100 }, "vertex"), nil, "a refusal before leaves no stale error behind")
    keep.close()
  end)

  t.test("subd: to_solid converts a cube and reports what it did", function()   -- fact 10
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid())
    local solid, report = cube:to_solid()
    t.ok(getmetatable(solid) == bs.Solid)
    t.ok(getmetatable(report) == bs.SubdReport)
    t.eq(report.regular, 0)
    t.eq(report.refined, 24)
    t.ok(report.levels >= 2 and report.steps >= 1)
    t.ok(report.deviation <= 1e-4 and report.g1_angle <= math.rad(0.1), show({ report.deviation, report.g1_angle }))
    t.eq(#report.deviation_at, 3)
    t.eq(#report.g1_at, 3)
    t.ok(solid.manifold.is_closed)
    t.ok(solid:mass().volume > 0)
    -- Packed: the cube's 24 patches are its six sides, four patches each.
    t.eq(report.faces, 6)
    t.eq(report.packed_faces, 6)
    t.eq(solid.face_count, 6)
    solid:close()
    local again = cube:to_solid(1e-4, math.rad(0.1), 6)
    t.ok(getmetatable(again) == bs.Solid)
    again:close()
    keep.close()
  end)

  t.test("subd: to_solid without packing is one face per patch", function()
    local keep = subd_scope()
    local cube = keep(bs.Subd.cuboid())
    local solid, report = cube:to_solid(nil, nil, nil, false)
    t.eq(report.faces, 24)
    t.eq(report.packed_faces, 0)
    t.eq(solid.face_count, 24)
    t.ok(solid.manifold.is_closed)
    local packed, again = cube:to_solid()
    t.eq(again.faces, 6)
    t.eq(again.packed_faces, 6)
    t.eq(packed.face_count, 6)
    -- The same patches either way: the figures agree, and so does the volume.
    t.eq(again.deviation, report.deviation)
    t.ok(math.abs(packed:mass().volume - solid:mass().volume) < 1e-9)
    packed:close()
    solid:close()
    keep.close()
  end)

  t.test("subd: a cage outside a tight tolerance is refused with the figures", function()   -- fact 11
    local cube = bs.Subd.cuboid()
    t.raises(function() cube:to_solid(1e-8) end, "subd:.*tangent break")
    cube:close()
  end)

  t.test("subd: the default cylinder has creased rims and converts", function()   -- fact 12
    local cylinder = bs.Subd.cylinder()
    local solid, report = cylinder:to_solid()
    t.ok(report.deviation <= 1e-4 and report.g1_angle <= math.rad(0.1))
    t.ok(solid.manifold.is_closed and solid:mass().volume > 0)
    solid:close()
    cylinder:close()
  end)

  t.test("subd: the other primitives build and bad ones are refused", function()   -- fact 13
    for _, make in ipairs({
      function() return bs.Subd.cylinder(1, 2, 8, 2, true) end,
      function() return bs.Subd.sphere(1, 2) end,
      function() return bs.Subd.torus(3, 1, 12, 8) end,
    }) do
      local cage = make()
      t.ok(#cage.faces > 0)
      cage:close()
    end
    t.raises(function() bs.Subd.cuboid({ 2, 2, 2 }, { 0, 1, 1 }) end, "^bad selection: cuboid: segments >= 1$")
    t.raises(function() bs.Subd.sphere(1, 2000) end, "1024")
  end)

  t.test("subd: bad parts are refused", function()   -- fact 14
    local cube = bs.Subd.cuboid()
    local positions, faces = cube.positions, cube.faces
    cube:close()
    t.raises(function() bs.Subd.from_parts(positions, faces, { { 0, 6 } }) end, "^bad selection: ")
    t.raises(function() bs.Subd.from_parts({}, faces) end, "vertex_count")
    t.raises(function() bs.Subd.from_parts(positions, faces, {}, {}, { axis = "w", tolerance = 1e-6 }) end, "symmetry")
    local sixteen = {}
    for i = 1, 16 do sixteen[i] = 0 end
    t.raises(function() bs.Subd.from_parts(sixteen, faces) end, "positions")
  end)

  t.test("subd: the pipeline writes STEP the reader opens as one body", function()   -- fact 15
    local keep = subd_scope()
    local inset = keep(keep(keep(bs.Subd.cuboid()):extrude({ 1 }, 0.5)):inset({ 1 }, 0.25))
    local solid, report = inset:to_solid()
    t.ok(solid.manifold.is_closed and report.deviation <= 1e-4)
    local step = solid:step_text()
    solid:close()
    keep.close()
    t.eq(step:sub(1, 13), "ISO-10303-21;")
    t.ok(step:find("ADVANCED_FACE", 1, true))
    local scene = require("cadaclysm").open_memory(step, "stp")
    local meshable = 0
    for _, n in ipairs(scene.nodes) do if n.can_mesh then meshable = meshable + 1 end end
    t.eq(meshable, 1, "the STEP the SubD cage wrote is one body")
    scene:close()
  end)

  t.test("subd: a nil edge or a pair with a hole is refused by name", function()
    local cube = bs.Subd.cuboid()
    t.raises(function() cube:insert_loop(nil) end, "insert_loop: edge%[1%] is not an {a, b} vertex pair: nil")
    t.raises(function() cube:edge_loop(nil) end, "edge_loop: edge%[1%] is not an {a, b} vertex pair: nil")
    t.raises(function() cube:crease({ { nil, 2 } }) end, "crease: .*%[1%] is not an {a, b} vertex pair")
    cube:close()
  end)

  t.test("subd: a closed cage refuses every call, and closing twice is harmless", function()   -- fact 16
    local cube = bs.Subd.cuboid()
    cube:close()
    cube:close()
    t.raises(function() return cube.positions end, "^subd: closed$")
    t.raises(function() cube:extrude({ 1 }, 1) end, "^subd: closed$")
    t.raises(function() cube:smooth_mesh(1) end, "^subd: closed$")
    t.raises(function() cube:pick({ 0, 0, 0 }, "face") end, "^subd: closed$")
    t.raises(function() cube:to_solid() end, "^subd: closed$")
  end)

  -- -- oriented box, lengths, containment and closest: at parity with the Python reference's tests
  -- in test_cadaclysm_blacksmith.py ("oriented box, lengths, containment, closest"), trimmed to what
  -- proves the marshalling -- every field read, every error path's prefix, the classifier's lifetime.

  local function near3(a, b, tolerance)
    if #a ~= 3 then return false end
    for i = 1, 3 do
      if math.abs(a[i] - b[i]) > tolerance then return false end
    end
    return true
  end

  t.test("measure: the oriented box of a turned cuboid", function()   -- 1
    local box = bs.Solid.cuboid(2, 3, 4):rotate({ { 0, 0, 0 }, { 0, 0, 1 } }, pi / 6):oriented_box(1e-9)
    t.eq(getmetatable(box), bs.OrientedBox)
    local half = { box.half[1], box.half[2], box.half[3] }
    table.sort(half)
    for i, w in ipairs({ 1.0, 1.5, 2.0 }) do
      t.ok(half[i] >= w - 1e-9 and half[i] <= w + 1e-3, "half " .. table.concat(box.half, ", "))
    end
    t.eq(#box.centre, 3)
    for i = 1, 3 do t.ok(math.abs(box.centre[i]) <= 1e-3, "centre " .. table.concat(box.centre, ", ")) end
    t.eq(#box.axes, 3)
    for i = 1, 3 do
      t.eq(#box.axes[i], 3)
      for j = 1, 3 do
        local dot = box.axes[i][1] * box.axes[j][1] + box.axes[i][2] * box.axes[j][2] + box.axes[i][3] * box.axes[j][3]
        t.near(dot, i == j and 1 or 0, 1e-9, "axes " .. i .. "." .. j)
      end
    end
  end)

  t.test("measure: the oriented box defaults its accuracy and refuses NaN and an open body", function()   -- 2
    local cylinder = bs.Solid.cylinder(1, 2)
    local own = cylinder:oriented_box(1e-5)
    local function same_box(a, b, label)
      for i = 1, 3 do
        t.eq(a.centre[i], b.centre[i], label .. " centre")
        t.eq(a.half[i], b.half[i], label .. " half")
        for j = 1, 3 do t.eq(a.axes[i][j], b.axes[i][j], label .. " axes") end
      end
    end
    same_box(cylinder:oriented_box(0), own, "accuracy 0")
    same_box(cylinder:oriented_box(-1), own, "accuracy -1")
    same_box(cylinder:oriented_box(), own, "no accuracy")
    local grown = 1 + 1e-9 * math.sqrt(12)  -- the exact half, grown by a billionth of the diagonal
    for i = 1, 3 do t.near(own.half[i], grown, 1e-12, "half " .. i) end
    for _, accuracy in ipairs({1e-4, 1e-7}) do  -- no accuracy loosens or tightens the extents
      local other = cylinder:oriented_box(accuracy)
      for i = 1, 3 do t.near(other.half[i], grown, 1e-12, "accuracy " .. accuracy .. " half " .. i) end
    end
    t.raises(function() cylinder:oriented_box(0 / 0) end, "^oriented_box: .*is not an accuracy")
    t.raises(function() bs.Solid.cuboid(1, 2, 3):face_sheet(0):oriented_box() end, "^oriented_box: ")
  end)

  t.test("measure: a cylinder rim is 5 pi long, and an edge past the end is refused", function()   -- 3
    local cylinder = bs.Solid.cylinder(2.5, 4)
    local circles = 0
    for _, e in ipairs(cylinder.edge_rows) do
      if e.curve ~= nil and e.curve.kind == "circle" then
        circles = circles + 1
        local l = cylinder:edge_length(e.index, 1e-9)
        t.eq(getmetatable(l), bs.Length)
        t.ok(math.abs(l.length - 5 * pi) <= math.max(l.error, 1e-9), ("edge %d: %.15g +- %g"):format(e.index, l.length, l.error))
        t.ok(l.error >= 0 and l.error <= 1e-6 * l.length, ("edge %d's error %g"):format(e.index, l.error))
        t.eq(l.accuracy_met, true)
        t.eq(l.from_polyline, false)
      end
    end
    t.ok(circles >= 1, "the cylinder has a circle edge")
    local cube = bs.Solid.cuboid(1, 1, 1)
    t.raises(function() cube:edge_length(#cube.edge_rows) end, "^edge_length: ")
    t.raises(function() cube:edge_length(1.5) end, "^edge_length: edge must be an index")
  end)

  t.test("measure: a slot profile is 12 + 2 pi long, and a NaN accuracy is refused", function()   -- 4
    local slot = bs.Profile.slot({ 0, 0 }, 8, 1)
    local l = slot:length(1e-9)
    t.eq(getmetatable(l), bs.Length)
    t.ok(math.abs(l.length - (12 + 2 * pi)) <= math.max(l.error, 1e-9), ("slot %.15g +- %g"):format(l.length, l.error))
    t.ok(l.error >= 0 and l.error <= 1e-6 * l.length, "slot error " .. l.error)
    t.eq(l.accuracy_met, true)
    t.near(slot:length(0).length, 12 + 2 * pi, 1e-6)
    t.raises(function() slot:length(0 / 0) end, "^profile_length: ")
  end)

  t.test("measure: containment one-shot and through a classifier agree", function()   -- 5
    local box = bs.Solid.cuboid(2, 3, 4)
    t.eq(box:contains({ 0, 0, 0 }), "inside")
    t.eq(box:contains({ 5, 0, 0 }), "outside")
    t.eq(box:contains({ 0, 0, 2 }), "on")
    local c = box:classifier()
    t.eq(getmetatable(c), bs.Classifier)
    for _, p in ipairs({ { 0, 0, 0 }, { 0.99, 0, 0 }, { 1, 0, 0 }, { 1.2, 0, 0 }, { 0, 1.6, 0 }, { 0, 0, -2 } }) do
      t.eq(c:contains(p), box:contains(p), ("at (%g, %g, %g)"):format(p[1], p[2], p[3]))
    end
    c:close()
    local ball = bs.Solid.sphere(1.5):classifier(1e-3)
    local want = { "outside", "inside", "inside", "inside", "inside", "inside", "outside" }
    for i, x in ipairs({ -2, -1.4, -0.5, 0, 0.5, 1.4, 2 }) do t.eq(ball:contains({ x, 0, 0 }), want[i], "x = " .. x) end
    t.eq(ball:contains({ 1.5, 0, 0 }), "on")
    t.eq(ball:contains({ 0, 0, -1.5 }), "on")
    ball:close()
  end)

  t.test("measure: a classifier outlives its solid", function()   -- 6
    local sphere = bs.Solid.sphere(1.0)
    local c = sphere:classifier(1e-3)
    sphere:close()
    sphere = nil
    collectgarbage()
    collectgarbage()
    t.eq(c:contains({ 0, 0, 0 }), "inside")
    t.eq(c:contains({ 2, 0, 0 }), "outside")
    t.eq(c:contains({ 1, 0, 0 }), "on")
    c:close()
  end)

  t.test("measure: containment refuses a NaN point, a zero tolerance and a closed classifier", function()   -- 7
    local box = bs.Solid.cuboid(2, 3, 4)
    local c = box:classifier()
    t.raises(function() box:contains({ 0 / 0, 0, 0 }) end, "^contains: .*not finite")
    t.raises(function() c:contains({ 0 / 0, 0, 0 }) end, "^classifier_contains: .*not finite")
    t.raises(function() box:contains({ 0, 0, 0 }, -1) end, "^contains: .*positive and finite")
    t.raises(function() box:classifier(-1) end, "^classifier_new: .*positive and finite")
    t.raises(function() box:contains({ 0, 0 }) end, "^contains: ")
    t.raises(function() bs.Solid.cuboid(1, 2, 3):face_sheet(0):classifier() end, "^classifier_new: ")
    t.eq(c.closed, false)
    c:close()
    t.eq(c.closed, true)
    local e = t.raises(function() c:contains({ 0, 0, 0 }) end, "^classifier: closed$")
    t.ok(is_build_error(e), "a closed classifier refuses with a BuildError")
    c:close()   -- closing twice is a no-op
    t.eq(c.closed, true)
  end)

  t.test("measure: the closest points of two spheres", function()   -- 8
    local a = bs.Solid.sphere(1)
    local b = bs.Solid.sphere(1):translate(5, 0, 0)
    local c = a:closest(b, 1e-3)
    t.eq(getmetatable(c), bs.Closest)
    t.ok(math.abs(c.distance - 3) <= 6e-9, "distance " .. c.distance)
    t.eq(c.refined, true)
    t.eq(c.kind_a, "face")
    t.eq(c.kind_b, "face")
    t.eq(c.edge_a, nil)
    t.eq(c.edge_b, nil)
    t.eq(type(c.index_a), "number")
    t.eq(type(c.index_b), "number")
    t.ok(near3(c.on_a, { 1, 0, 0 }, 1e-6), "on_a " .. table.concat(c.on_a, ", "))
    t.ok(near3(c.on_b, { 4, 0, 0 }, 1e-6), "on_b " .. table.concat(c.on_b, ", "))
    local swapped = b:closest(a, 1e-3)
    t.ok(near3(swapped.on_a, c.on_b, 1e-9) and near3(swapped.on_b, c.on_a, 1e-9), "swapping swaps the points")
    t.near(swapped.distance, c.distance, 1e-12)
  end)

  t.test("measure: the closest point of a box names an edge fillet takes", function()   -- 9
    local box = bs.Solid.cuboid(2, 3, 4)
    local c = box:closest(bs.Solid.sphere(1):translate(3, 0, 4), 1e-3)
    t.ok(math.abs(c.distance - (2 * math.sqrt(2) - 1)) <= 2e-3, "distance " .. c.distance)
    t.eq(c.kind_a, "edge")
    t.eq(type(c.edge_a), "number", "edge_a " .. tostring(c.edge_a))
    t.eq(c.kind_b, "face")
    t.eq(c.edge_b, nil)
    t.eq(box:fillet({ c.edge_a }, 0.2).face_count, box.face_count + 1)
  end)

  t.test("measure: closest refuses a zero tolerance and reports its progress", function()   -- 10
    local a = bs.Solid.sphere(1)
    local b = bs.Solid.sphere(1):translate(5, 0, 0)
    t.raises(function() a:closest(b, -1) end, "^closest: ")
    local phases, heard = {}, 0
    local c = a:closest(b, 1e-3, function(phase) phases[phase] = true heard = heard + 1 end)
    t.ok(math.abs(c.distance - 3) <= 6e-9)
    t.ok(phases.meshing, "phases heard: " .. heard)
    -- A raise inside the callback surfaces after the call, not through the library's frames.
    t.raises(function() a:closest(b, 1e-3, function() error("stop") end) end, "stop")
    b:close()
    t.raises(function() a:closest(b) end, "solid: closed")
  end)

  -- ---- closest point from a point: the cube's face, edge and vertex feet and the sphere's pinned to
  -- their closed forms (literals, not read back through the wrapper), max_distance on both sides,
  -- the projector equal to the one-shot (uv included) after its solid is closed, and the refusals.
  do
    local SQRT_HALF, INV_SQRT3 = 0.7071067811865476, 0.5773502691896258
    -- query, point, distance, kind, uv (nil off a face), normal
    local CUBE_FEET = {
      { { 20, 0, 0 }, { 5, 0, 0 }, 15, "face", { 5, 5 }, { 1, 0, 0 } },
      { { 8, 8, 0 }, { 5, 5, 0 }, 4.242640687119285, "edge", nil, { SQRT_HALF, SQRT_HALF, 0 } },
      { { 8, 8, 8 }, { 5, 5, 5 }, 5.196152422706632, "vertex", nil, { INV_SQRT3, INV_SQRT3, INV_SQRT3 } },
      { { 1, 0, 0 }, { 5, 0, 0 }, 4, "face", { 5, 5 }, { 1, 0, 0 } },
      { { 0, -7, 2 }, { 0, -5, 2 }, 2, "face", { 5, 7 }, { 0, -1, 0 } },
      { { 5, 1, 2 }, { 5, 1, 2 }, 0, "face", { 6, 7 }, { 1, 0, 0 } },
    }
    local function foot_is(foot, row)
      local what = tostring(foot)
      t.eq(getmetatable(foot), bs.PointFoot, what)
      t.ok(all_near(foot.point, row[2]) and math.abs(foot.distance - row[3]) <= 1e-9, what)
      t.ok(foot.kind == row[4] and foot.refined == true and all_near(foot.normal, row[6]), what)
      if row[5] == nil then t.eq(foot.uv, nil, what) else t.ok(foot.uv ~= nil and all_near(foot.uv, row[5]), what) end
      if row[4] == "edge" then
        t.ok(type(foot.edge) == "number" and foot.edge >= 0 and foot.edge < 12, what)
      else
        t.eq(foot.edge, nil, what)
      end
    end

    t.test("closest point: a cube names its face, edge and vertex in closed form", function()
      local cube = bs.Solid.cuboid(10, 10, 10)
      for _, row in ipairs(CUBE_FEET) do foot_is(cube:closest_point(row[1]), row) end
      local p = CUBE_FEET[1][1]
      t.ok(cube:closest_point(p, 0 / 0, 0 / 0) == cube:closest_point(p), "NaN is nil: no limit, unset tolerance")
      local sphere = bs.Solid.sphere(2)
      local foot = sphere:closest_point({ 0, 3, 4 })
      t.near(foot.distance, 3)
      t.ok(all_near(foot.point, { 0, 1.2, 1.6 }) and all_near(foot.normal, { 0, 0.6, 0.8 }), tostring(foot))
      t.eq(foot.kind, "face")
      local inside = sphere:closest_point({ 0, 0, 0.5 })
      t.near(inside.distance, 1.5)
      t.ok(all_near(inside.point, { 0, 0, 2 }), tostring(inside))
    end)

    t.test("closest point: the edge is the public edge number", function()
      local cube = bs.Solid.cuboid(10, 10, 10)
      local p = { 8, 8, 1 }
      local edge = cube:closest_point(p).edge
      local tp, point, distance = cube:edge_closest_point(edge, p)
      t.ok(all_near(point, { 5, 5, 1 }), "edge_closest_point point")
      t.near(distance, 4.242640687119285)
      -- A straight edge: the arc length to the foot is the chord from the edge's start.
      local start = cube:edge_point_at_length(edge, 0).point
      local s = math.sqrt((start[1] - point[1]) ^ 2 + (start[2] - point[2]) ^ 2 + (start[3] - point[3]) ^ 2)
      local at = cube:edge_point_at_length(edge, s)
      t.ok(all_near(at.point, point), "the point at that arc length")
      t.near(at.parameter, tp)
      t.raises(function() cube:edge_closest_point(99, p) end, "^edge_closest_point: edge 99 of 12$")
    end)

    t.test("closest point: max_distance on both sides", function()
      local cube = bs.Solid.cuboid(10, 10, 10)
      local far = { 20, 0, 0 }
      t.eq(cube:closest_point(far, 14.9), nil)
      t.near(cube:closest_point(far, 15.1).distance, 15)
      t.ok(cube:closest_point(far, math.huge) ~= nil, "math.huge is no limit")
      t.ok(cube:closest_point({ 5, 1, 2 }, 0) ~= nil, "0 keeps a point on the body")
      t.eq(cube:closest_point({ 5.5, 1, 2 }, 0), nil)
      local e = t.raises(function() cube:closest_point({ 0, 0, 0 }, -1) end,
        "^closest_point: the max distance must not be negative$")
      t.ok(is_build_error(e), "a refusal is a BuildError")
      t.raises(function() cube:closest_point({ 0, 0, 0 }, nil, -1) end, "^closest_point: ")
      t.raises(function() cube:closest_point({ 0, 0, 0 }, nil, math.huge) end, "^closest_point: ")
      t.raises(function() cube:closest_point({ 0 / 0, 0, 0 }) end, "^closest_point: ")
      t.raises(function() cube:closest_point({ 0, 0 }) end, "^closest_point: ")
    end)

    t.test("closest point: a projector answers as the one-shot and outlives its solid", function()
      local points = { { 20, 0, 0 }, { 8, 8, 0 }, { 8, 8, 8 }, { 1, 0, 0 }, { 0, -7, 2 }, { 5, 1, 2 } }
      local cube = bs.Solid.cuboid(10, 10, 10)
      local want = {}
      for i, p in ipairs(points) do want[i] = cube:closest_point(p) end
      local projector = cube:projector()
      t.eq(getmetatable(projector), bs.Projector)
      cube:close()
      cube = nil
      collectgarbage()
      collectgarbage()
      for i, p in ipairs(points) do
        local got = projector:closest_point(p)
        t.ok(got == want[i], ("%s ~= %s"):format(tostring(got), tostring(want[i])))
        foot_is(got, CUBE_FEET[i])
      end
      t.eq(projector:closest_point(points[1], 14.9), nil)
      t.ok(projector:closest_point(points[1], 15.1) == want[1], "within 15.1")
      t.raises(function() projector:closest_point({ 0, 0, 0 }, -1) end,
        "^projector_closest_point: the max distance must not be negative$")
      t.raises(function() bs.Solid.sphere(1):projector(-1) end, "^projector_new: ")
      t.eq(projector.closed, false)
      projector:close()
      t.eq(projector.closed, true)
      projector:close()   -- closing twice is a no-op
      local e = t.raises(function() projector:closest_point({ 0, 0, 0 }) end, "^projector: closed$")
      t.ok(is_build_error(e), "a closed projector refuses with a BuildError")
    end)

    t.test("closest point: face_closest_point stays on its face", function()
      local cube = bs.Solid.cuboid(10, 10, 10)
      local top
      for f = 0, cube.face_count - 1 do
        if cube:face_ref(f)[7] > 0.5 then top = f end
      end
      local foot = cube:face_closest_point(top, { 20, 0, 0 })
      t.ok(all_near(foot.point, { 5, 0, 5 }), tostring(foot))
      t.near(foot.distance, 15.811388300841896)
      t.ok(foot.kind == "edge" and foot.refined, tostring(foot))
      local inner = cube:face_closest_point(top, { 1, 2, 9 })
      t.ok(all_near(inner.point, { 1, 2, 5 }) and all_near(inner.normal, { 0, 0, 1 }), tostring(inner))
      t.ok(inner.kind == "face" and inner.index == top and inner.edge == nil and inner.uv ~= nil, tostring(inner))
      t.raises(function() cube:face_closest_point(99, { 0, 0, 0 }) end, "^face_closest_point: face 99 of 6$")
      t.raises(function() cube:face_closest_point(-1, { 0, 0, 0 }) end, "^face_closest_point: face must be an index")
    end)

    t.test("closest point: a NURBS curve's foot and its axis", function()
      local circle = bs.Circle(bs.Frame.xy(), 2):to_nurbs()
      local foot = circle:closest_point({ 0, 5, 0 })
      t.eq(getmetatable(foot), bs.CurveFoot)
      t.ok(all_near(foot.point, { 0, 2, 0 }) and foot.unique == true, tostring(foot))
      t.ok(all_near(circle:point(foot.t), foot.point, 1e-12), "the foot's parameter")
      local axis = circle:closest_point({ 0, 0, 3 })
      t.eq(axis.unique, false, tostring(axis))
      t.near(math.sqrt(axis.point[1] ^ 2 + axis.point[2] ^ 2 + axis.point[3] ^ 2), 2)
      t.raises(function() circle:closest_point({ math.huge, 0, 0 }) end, "^nurbs_curve_closest_point: ")
    end)
  end

  -- ---- closest points from a curve: a point within reach of a line, two skew lines and a line
  -- through or past the 2-cube pinned to their closed forms (literals, not read back through the
  -- wrapper), max_distance on both sides, the projector equal to the one-shot, the nearest object
  -- naming its item with a curve's and a point's answer, and the refusals' words.
  do
    local SHIFTS = { { 0, 0, 0 }, { 1e4, -1e4, 5e3 }, { 1e6, -1e6, 5e5 } }
    local function plus(s, p) return { s[1] + p[1], s[2] + p[2], s[3] + p[3] } end
    local function segment(a, b) return bs.NurbsCurve.new({ a, b }, 1) end
    -- 1e-12 (or `base`) relative to the shift's largest coordinate, as the other wrappers' tests take it.
    local function scaled(s, base)
      return (base or 1e-12) * (1 + math.max(math.abs(s[1]), math.abs(s[2]), math.abs(s[3])))
    end

    t.test("curve closest points: a point within reach of a line", function()
      for _, s in ipairs(SHIFTS) do
        local line = segment(s, plus(s, { 10, 0, 0 }))
        local p = plus(s, { 3, 4, 0 })
        local foot = line:closest_point(p, 4.1)
        t.ok(foot ~= nil, "found within 4.1")
        t.near(foot.t, 0.3, 1e-12)
        t.ok(all_near(foot.point, plus(s, { 3, 0, 0 }), scaled(s)) and foot.unique, tostring(foot))
        t.eq(line:closest_point(p, 3.9), nil)
        local unlimited = line:closest_point(p)
        t.ok(line:closest_point(p, 0 / 0) == unlimited, "NaN is no limit")
        t.ok(line:closest_point(p, math.huge) == unlimited, "math.huge is no limit")
      end
      local line = segment({ 0, 0, 0 }, { 10, 0, 0 })
      local e = t.raises(function() line:closest_point({ 3, 4, 0 }, -1) end,
        "^nurbs_curve_closest_point_within: the max distance must not be negative$")
      t.ok(is_build_error(e), "a refusal is a BuildError")
    end)

    t.test("curve closest points: two skew lines meet at their closed form", function()
      for _, s in ipairs(SHIFTS) do
        local a = segment(s, plus(s, { 10, 0, 0 }))
        local b = segment(plus(s, { 3, -5, 2 }), plus(s, { 3, 5, 2 }))
        for _, limit in ipairs({ 2.1, 0 / 0, math.huge, false }) do
          local pair = a:closest_points(b, limit or nil)
          t.eq(getmetatable(pair), bs.CurvePair, "limit " .. tostring(limit))
          t.near(pair.distance, 2)
          t.near(pair.t_a, 0.3, 1e-12)
          t.near(pair.t_b, 0.5, 1e-12)
          t.ok(all_near(pair.point_a, plus(s, { 3, 0, 0 }), scaled(s)), tostring(pair))
          t.ok(all_near(pair.point_b, plus(s, { 3, 0, 2 }), scaled(s)), tostring(pair))
        end
        local swapped = b:closest_points(a)
        t.near(swapped.t_a, 0.5, 1e-12)
        t.near(swapped.t_b, 0.3, 1e-12)
        t.ok(all_near(swapped.point_a, plus(s, { 3, 0, 2 }), scaled(s)), tostring(swapped))
        t.eq(a:closest_points(b, 1.9), nil)
        t.raises(function() a:closest_points(b, -1) end, "^nurbs_curve_closest_points: the max distance must not be negative$")
        t.raises(function() a:closest_points({ 0, 0, 0 }) end, "^nurbs_curve_closest_points: expected a NurbsCurve")
      end
    end)

    t.test("curve closest points: a line through the cube crosses its first face", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local through = segment({ -3, 0.1, 0.2 }, { 3, 0.1, 0.2 })
      local foot = cube:curve_closest_points(through)
      t.eq(getmetatable(foot), bs.CurveBodyFoot)
      t.ok(foot.crossing == true and foot.distance == 0, tostring(foot))
      t.near(foot.t, 1 / 3)
      t.ok(all_near(foot.point_on_curve, { -1, 0.1, 0.2 }) and all_near(foot.point_on_body, { -1, 0.1, 0.2 }), tostring(foot))
      t.ok(foot.kind == "face" and foot.edge == nil and foot.uv ~= nil and all_near(foot.normal, { -1, 0, 0 }), tostring(foot))
      local projector = cube:projector()
      t.ok(projector:curve_closest_points(through) == foot, "the projector answers as the one-shot")
      for _, bad in ipairs({ -1, math.huge }) do
        t.raises(function() cube:curve_closest_points(through, nil, bad) end,
          "^curve_closest_points: tolerance must be positive and finite$")
      end
      t.ok(cube:curve_closest_points(through, nil, 0) ~= nil, "0 is an unset tolerance")
      t.raises(function() cube:curve_closest_points(through, -1) end, "^curve_closest_points: the max distance must not be negative$")
      t.raises(function() projector:curve_closest_points(through, -1) end,
        "^projector_curve_closest_points: the max distance must not be negative$")
      projector:close()
      t.raises(function() projector:curve_closest_points(through) end, "^projector: closed$")
    end)

    t.test("curve closest points: a line past an edge, and a projector answering as the one-shot", function()
      for _, s in ipairs(SHIFTS) do
        local tol = scaled(s, 1e-9)
        local cube = bs.Solid.cuboid(2, 2, 2):translate(s[1], s[2], s[3])
        local line = segment(plus(s, { 2, -0.5, 2 }), plus(s, { 2.5, 0.5, 2.5 }))
        local projector = cube:projector()
        local foot = cube:curve_closest_points(line, 1.5)
        t.ok(foot ~= nil and not foot.crossing and foot.kind == "edge" and foot.uv == nil, tostring(foot))
        t.near(foot.distance, math.sqrt(2), tol)
        t.near(foot.t, 0)
        t.ok(all_near(foot.point_on_curve, plus(s, { 2, -0.5, 2 }), tol), tostring(foot))
        t.ok(all_near(foot.point_on_body, plus(s, { 1, -0.5, 1 }), tol), tostring(foot))
        t.eq(type(foot.edge), "number")
        local _, at, distance = cube:edge_closest_point(foot.edge, foot.point_on_curve)
        t.ok(all_near(at, foot.point_on_body, tol), "the public edge's foot")
        t.near(distance, foot.distance, tol)
        t.eq(cube:curve_closest_points(line, 1.4), nil)
        t.eq(projector:curve_closest_points(line, 1.4), nil)
        t.ok(projector:curve_closest_points(line, 1.5) == foot, "within 1.5")
        t.ok(projector:curve_closest_points(line) == cube:curve_closest_points(line), "no limit")
        t.ok(cube:curve_closest_points(line, 0 / 0) == cube:curve_closest_points(line, math.huge), "NaN and math.huge")
      end
    end)

    t.test("curve closest points: the nearest object names its item", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local line = segment({ 2, -0.5, 2 }, { 2.5, 0.5, 2.5 })
      local other = segment({ 2, -0.5, 2.3 }, { 2, 5, 2.3 })   -- sqrt(0.045) off `line`, at t 0.3
      local projector = cube:projector()

      -- A curve wins (answer kind 1): its pair.
      local near = line:closest_object({ { 0, 0, 10 }, cube, other, projector, { 9, 9, 9 } })
      local pair = line:closest_points(other)
      t.eq(getmetatable(near), bs.NearestObject)
      t.eq(near.which, 2)
      t.eq(getmetatable(near.answer), bs.CurvePair)
      t.ok(near.answer == pair, tostring(near.answer))
      t.near(near.distance, math.sqrt(0.045))
      t.near(near.t, 0.3)
      t.ok(near.distance == pair.distance and near.t == pair.t_a, tostring(near))
      t.ok(same(near.point_on_curve, pair.point_a) and same(near.point_on_item, pair.point_b), tostring(near))

      -- A point wins (answer kind 2): no answer of its own.
      local point = line:closest_object({ cube, { 2.5, 0.6, 2.5 } })
      t.eq(point.which, 1)
      t.eq(point.answer, nil)
      t.near(point.distance, 0.1)
      t.near(point.t, 1)
      t.ok(same(point.point_on_item, { 2.5, 0.6, 2.5 }) and all_near(point.point_on_curve, { 2.5, 0.5, 2.5 }), tostring(point))

      -- A solid or a projector alone: the body's answer.
      local solid = line:closest_object({ cube })
      t.eq(solid.which, 0)
      t.ok(solid.answer == cube:curve_closest_points(line), tostring(solid.answer))
      local prepared = line:closest_object({ projector }, nil, nil)
      t.ok(prepared.answer == projector:curve_closest_points(line), tostring(prepared.answer))

      t.eq(line:closest_object({ cube, other }, 0.2), nil)
      t.eq(line:closest_object({ cube, other }, 0.25).which, 1)
      t.eq(line:closest_object({}), nil)
      t.raises(function() line:closest_object({ cube }, -1) end, "^nurbs_curve_closest_object: the max distance must not be negative$")
      t.raises(function() line:closest_object({ cube, "hello" }) end, "^nurbs_curve_closest_object: item 1: ")
      t.raises(function() line:closest_object({ { 0 / 0, 0, 0 } }) end, "^nurbs_curve_closest_object: ")
    end)
  end

  -- ---- Sketch: the 2D constraint sketcher -- facts S1-S8 and S10-S12 of the sketch-constraints
  -- plan, the values of test_cadaclysm_blacksmith.py's test_a_sketch_* tests (S9 is finalize_test's).

  local function ids_text(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = tostring(v) end
    return "{" .. table.concat(out, ", ") .. "}"
  end
  local function ids_eq(actual, expected, message)
    t.ok(type(actual) == "table", (message or "ids") .. ": not a table but " .. tostring(actual))
    t.eq(ids_text(actual), ids_text(expected), message)
  end
  local function sorted(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = v end
    table.sort(out)
    return out
  end
  -- The BuildError `fn` raises (failing when it raises none, or anything else).
  local function refusal(fn, pattern)
    local e = t.raises(fn, pattern)
    t.ok(is_build_error(e), "not a BuildError: " .. tostring(e))
    return e
  end

  t.test("sketch: dimensions a plate and extrudes it", function()   -- S1
    local s = bs.Sketch.new()
    local corners, sides = s:add_rect_at({ 0, 0 }, { 40, 30 })
    t.eq(#corners, 4)
    t.eq(#sides, 4)
    s:fix(corners[1])
    local width = s:length(sides[1], 60)
    s:length(sides[2], 30)
    local hole = s:add_circle(s:add_point(30, 15), 5)
    s:radius_of(hole, 5)
    local report = s:solve()
    t.eq(getmetatable(report), bs.SolveReport)
    t.eq(report.converged, true)
    t.eq(report.status, "converged")
    ids_eq(report.ids, {})
    t.eq(type(report.iterations), "number")
    t.eq(type(report.max_residual), "number")
    local x, y = s:point(corners[2])
    t.near(x, 60, 1e-9)
    t.near(y, 0, 1e-9)
    t.eq(s:constraint_kind(width), "length")
    t.eq(s:constraint_value(width), 60)
    local dof = s:diagnose()
    t.eq(getmetatable(dof), bs.Dof)
    t.eq(dof.free, 2)
    t.eq(dof.state, "under")
    local profiles = s:profiles(1e-9)
    t.eq(#profiles, 1)
    t.ok(bs.Solid.extrude(profiles[1], XY, 10):mass().volume > 0)
    s:close()
  end)

  t.test("sketch: add_circle_at and add_arc_at make their points with the curve", function()
    local s = bs.Sketch.new()
    local centre, circle = s:add_circle_at({ 30, 15 }, 5)
    t.eq(s:kind(centre), "point")
    t.eq(s:kind(circle), "circle")
    local x, y = s:point(centre)
    t.eq(x, 30)
    t.eq(y, 15)
    t.eq(s:radius(circle), 5)
    t.eq(s:centre(circle), centre)
    local c, start, end_, arc = s:add_arc_at({ 0, 0 }, { 5, 0 }, { 0, 5 })
    t.eq(s:kind(c), "point")
    t.eq(s:kind(start), "point")
    t.eq(s:kind(end_), "point")
    t.eq(s:kind(arc), "arc")
    ids_eq(s:ends(arc), { start, end_ })
    t.eq(s:centre(arc), c)
    local before = #s:entities()
    refusal(function() s:add_circle_at({ 0, 0 }, 0) end, "^sketch_add_circle_at: ")
    refusal(function() s:add_circle_at({ 0, 0 }, -1) end, "^sketch_add_circle_at: ")
    refusal(function() s:add_arc_at({ 0, 0 }, { 0, 0 }, { 0, 5 }) end, "^sketch_add_arc_at: ")
    refusal(function() s:add_circle_at({ 0, 0, 0 }, 1) end, "^sketch_add_circle_at: expected 2 numbers")
    t.eq(#s:entities(), before, "a refusal leaves the sketch unchanged")
    s:close()
  end)

  t.test("sketch entities: ellipse_at, elliptical_arc_at and a major_radius dimension", function()
    local s = bs.Sketch.new()
    local c, major, minor, e = s:add_ellipse_at({ 0, 0 }, { 5, 0 }, 2)
    t.eq(s:kind(e), "ellipse")
    t.eq(s:kind(c), "point")
    ids_eq(s:ends(e), { c, major, minor })
    s:fix(c)
    local d = s:major_radius(e, 4)
    t.eq(s:constraint_kind(d), "major_radius")
    t.ok(s:solve().converged, "the major radius solves")
    local x, y = s:point(major)
    t.near(x, 4, 1e-9, "the major point moved in to 4")
    t.near(y, 0, 1e-9)
    t.eq(s:constraint_kind(s:minor_radius(e, 1.5)), "minor_radius")
    local ac, am, an, as, ae, arc = s:add_elliptical_arc_at({ 20, 0 }, { 25, 0 }, 2, { 25, 0 }, { 20, 2 })
    t.eq(s:kind(arc), "elliptical_arc")
    ids_eq(s:ends(arc), { ac, am, an, as, ae })
    -- the id forms on existing points
    local p0, p1, p2 = s:add_point(40, 0), s:add_point(43, 0), s:add_point(40, 1)
    t.eq(s:kind(s:add_ellipse(p0, p1, p2)), "ellipse")
    local q1, q2 = s:add_point(43, 0), s:add_point(40, 1)
    t.eq(s:kind(s:add_elliptical_arc(p0, p1, p2, q1, q2)), "elliptical_arc")
    -- a concentric distance between two circles about one point
    local k, inner = s:add_circle_at({ 0, 30 }, 5)
    local outer = s:add_circle(k, 7)
    s:radius_of(inner, 5)
    t.eq(s:constraint_kind(s:concentric_distance(inner, outer, 2.5)), "concentric_distance")
    s:solve()
    t.near(s:radius(outer), 7.5, 1e-9)
    s:close()
  end)

  t.test("sketch entities: fitted_spline_at with a start handle", function()
    local s = bs.Sketch.new()
    local spline, sh, eh, points = s:add_fitted_spline_at({ { 0, 0 }, { 3, 2 }, { 6, 0 } }, { 1, 1 })
    t.eq(s:kind(spline), "fitted_spline")
    t.eq(#points, 3)
    t.eq(s:kind(sh), "point")
    t.eq(eh, nil)
    local hs, he = s:spline_handles(spline)
    t.eq(hs, sh)
    t.eq(he, nil)
    ids_eq(s:ends(spline), points)
    local x, y = s:point(points[2])
    t.eq(x, 3)
    t.eq(y, 2)
    -- the id form, no handles
    local a, b = s:add_point(10, 0), s:add_point(12, 1)
    local plain = s:add_fitted_spline({ a, b })
    local ps, pe = s:spline_handles(plain)
    t.eq(ps, nil)
    t.eq(pe, nil)
    refusal(function() s:add_fitted_spline_at({ { 0, 0 } }) end, "^sketch_add_fitted_spline_at: ")
    s:close()
  end)

  t.test("sketch entities: text_at round-trips its string and adds profiles", function()
    local s = bs.Sketch.new()
    local before = #s:profiles(1e-9)
    local anchor, top, text = s:add_text_at({ 0, 0 }, 10, "O")
    t.eq(s:kind(text), "text")
    ids_eq(s:ends(text), { anchor, top })
    local x, y = s:point(top)
    t.near(x, 0, 1e-9)
    t.near(y, 10, 1e-9)
    t.eq(s:text(text), "O")
    t.eq(s:text_font(text), "")
    t.ok(#s:profiles(1e-9) > before, "the glyph is a closed loop")
    s:set_text(text, "I")
    t.eq(s:text(text), "I")
    local p, q = s:add_point(20, 0), s:add_point(20, 5)
    t.eq(s:text(s:add_text(p, q, "Hi")), "Hi")
    refusal(function() s:add_text_at({ 0, 0 }, 0, "A") end, "^sketch_add_text_at: ")
    s:close()
  end)

  t.test("equation_curves: a helix, a parabola, a circle in degrees, a frame, a profile, a sketch, refusals", function()
    local function near3(p, q, tol, what)
      for i = 1, 3 do t.near(p[i], q[i], tol, what) end
    end
    local helix = bs.NurbsCurve.from_equation("r * cos(2 * pi * t)", "r * sin(2 * pi * t)", "pitch * t", { 0, 2 }, { r = 5, pitch = 3 })
    t.ok(helix.fit_error <= 1e-4, "helix fit " .. tostring(helix.fit_error))
    t.ok(helix.samples > 100, "helix samples " .. tostring(helix.samples))
    t.eq(helix.domain[1], 0)
    t.eq(helix.domain[2], 2)
    near3(helix:point(0.25), { 0, 5, 0.75 }, 1e-4, "helix at 0.25")
    local length = helix:length(1e-9).length
    t.ok(math.abs(length / 63.11768183667508 - 1) <= 1e-6, "helix length " .. tostring(length))
    t.eq(bs.NurbsCurve.fit({ { 0, 0, 0 }, { 1, 1, 0 }, { 2, 0, 0 } }, 2).samples, nil)

    local parabola = bs.NurbsCurve.from_equation("t", "t^2", nil, { -1, 2 })
    t.ok(parabola.fit_error < 1e-12, "parabola fit " .. tostring(parabola.fit_error))
    near3(parabola:point(1.5), { 1.5, 2.25, 0 }, 1e-12, "parabola at 1.5")

    local circle = bs.NurbsCurve.from_equation("4 * cos(deg(t))", "4 * sin(deg(t))", nil, { 0, 360 })
    near3(circle:point(90), { 0, 4, 0 }, 1e-4, "circle at 90")
    near3(circle:point(0), circle:point(360), 1e-12, "circle's seam")

    local framed = bs.NurbsCurve.from_equation("t", "t^2", nil, { 0, 2 }, nil, nil, nil, nil, nil,
      { 10, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0 })
    near3(framed:point(2), { 10, 2, 4 }, 1e-12, "framed at 2")

    local ellipse, err = bs.Profile.equation("2 * cos(deg(t))", "sin(deg(t))", { 0, 360 })
    t.ok(err <= 1e-4, "ellipse fit " .. tostring(err))
    t.near(ellipse:area_properties().area, 2 * math.pi, 1e-3, "ellipse area")

    local s = bs.Sketch.new()
    local start, finish, curve = s:add_equation_curve_at("r * cos(pi * t)", "r * sin(pi * t)", { 0, 1 }, { r = 5 })
    t.ok(start ~= finish and finish ~= curve and start ~= curve, "three ids")
    t.eq(s:kind(curve), "equation_curve")
    s:solve()
    local x, y = s:point(start)
    t.near(x, 5, 1e-6, "start x")
    t.near(y, 0, 1e-6, "start y")
    s:close()

    refusal(function() bs.NurbsCurve.from_equation("t", "sqrt(0.5 - t)", nil, { 0, 1 }) end,
      "^nurbs_curve_from_equation: y at t = 0%.5: sqrt of a negative number$")
    refusal(function() bs.NurbsCurve.from_equation("30 deg", "t", nil, { 0, 1 }) end,
      "^nurbs_curve_from_equation: x at t = 0: expected a length, got an angle$")
    refusal(function() bs.Profile.equation("t", "sqrt(t - 1)", { 0, 2 }) end, "^profile_equation: y at t = 0: ")
  end)

  t.test("equation_solids: a torus, a sphere's poles, an open surface, height fields, refusals", function()
    local torus = { R = 10, r = 3 }
    local tx, ty, tz = "(R + r * cos(v)) * cos(u)", "(R + r * cos(v)) * sin(u)", "r * sin(v)"
    local turn = { 0, 2 * math.pi }
    local sheet, fit = bs.NurbsSurface.from_equation(tx, ty, tz, { u = turn, v = turn, params = torus, tolerance = 1e-4 })
    t.ok(fit.closed[1] and fit.closed[2] and fit.periodic[1] and fit.periodic[2], tostring(fit))
    t.ok(fit.error <= 1e-4 and fit.samples > 100, tostring(fit))
    t.eq(sheet.fit_error, fit.error)
    local body, bfit = bs.Solid.from_equation(tx, ty, tz, { u = turn, v = turn, params = torus, tolerance = 1e-4 })
    local want = 2 * math.pi ^ 2 * 10 * 9
    t.ok(math.abs(body:mass(1e-6).volume / want - 1) <= 1e-4, "torus volume " .. tostring(body:mass(1e-6).volume))
    t.eq(body.fit_error, bfit.error)

    local ball, pfit = bs.Solid.from_equation("4 * sin(v) * cos(u)", "4 * sin(v) * sin(u)", "4 * cos(v)", { u = turn, v = { 0, math.pi } })
    t.ok(not pfit.poles[1] and not pfit.poles[2] and pfit.poles[3] and pfit.poles[4], tostring(pfit))
    t.ok(math.abs(ball:mass(1e-6).volume / (4 / 3 * math.pi * 64) - 1) <= 1e-3, "sphere volume")

    refusal(function() bs.Solid.from_equation("u", "v", "u * v / 4", { u = { 0, 4 }, v = { 0, 3 } }) end,
      "^solid_from_equation: the surface is open along u and v: give a thickness")
    local plate = bs.Solid.from_equation("u", "v", "u * v / 4", { u = { 0, 4 }, v = { 0, 3 }, thickness = 0.5 })
    -- to first order in the thickness, the sheet's area (a midpoint sum of |r_u x r_v|) times the thickness
    local area = 0
    for i = 0, 399 do
      for j = 0, 399 do
        local a, b = (i + 0.5) / 400, (j + 0.5) * 0.75 / 400
        area = area + math.sqrt(1 + a * a + b * b)
      end
    end
    area = area * 12 / 160000
    t.ok(math.abs(plate:mass(1e-6).volume / (area * 0.5) - 1) <= 0.02, "plate volume " .. tostring(plate:mass(1e-6).volume))

    local _, hfit = bs.NurbsSurface.from_height("x^2 + x * y - y^3 / 4", { x = { -1, 2 }, y = { 0, 1 } })
    t.ok(hfit.error < 1e-9 and not hfit.closed[1] and not hfit.closed[2], tostring(hfit))
    local block = bs.Solid.from_height("3 + x * y / 10 + sin(x) * sin(y)", { x = { 0, math.pi }, y = { 0, math.pi }, tolerance = 1e-5 })
    t.near(block:mass(1e-6).volume, 3 * math.pi ^ 2 + (math.pi ^ 2 / 2) ^ 2 / 10 + 4, 1e-3, "block volume")

    refusal(function() bs.Solid.from_height("sin(x)", { x = { 0, 6 } }) end, "^solid_from_height: the surface reaches the base z = 0")
    refusal(function() bs.NurbsSurface.from_equation("u", "sqrt(0.5 - v)") end, "^nurbs_surface_from_equation: ")
  end)

  t.test("implicit_fields: a sphere, a box's planes, half a gyroid, lattice infills, refusals", function()
    local ball, r = bs.TriangleMesh.from_implicit("sqrt(x^2 + y^2 + z^2) - r", { -12, -12, -12, 12, 12, 12 }, 1.0, { params = { r = 10 } })
    t.ok(r.closed and r.deviation < 0.1 and r.triangles > 1000 and r.samples > 1000, tostring(r))
    t.ok(math.abs(r.volume / (4 / 3 * math.pi * 1000) - 1) <= 1e-2, "sphere volume " .. tostring(r.volume))
    -- written out: binary STL, fifty bytes a triangle after the 84-byte head; a 3MF zip
    t.eq(#ball:file(), 84 + 50 * r.triangles)
    t.eq(ball:file("3mf", "ball"):sub(1, 2), "PK")
    refusal(function() ball:file("step") end, '^triangle_mesh_file: format "step"')

    local cube, c = bs.Solid.from_implicit("-1", { { 0, 0, 0 }, { 8, 6, 4 } }, 0.7, { mode = "planes" })
    t.eq(cube.face_count, 6)
    t.near(c.volume, 192, 1e-6, "box volume")
    local _, g = bs.Solid.from_implicit("gyroid(x, y, z, 10)", { -10, -10, -10, 10, 10, 10 }, 0.8)
    t.near(g.volume / 8000, 0.5, 5e-3, "half the box")

    refusal(function() bs.Solid.from_implicit("-1", { 0, 0, 0, 1, 1, 1 }, 0.5, { mode = "smooth" }) end, "^solid_from_implicit: mode")
    refusal(function() bs.TriangleMesh.from_implicit("-1", { 0, 0, 0, 100, 100, 100 }, 0.01, { max_voxels = 1000 }) end,
      "^triangle_mesh_from_implicit: ")

    local box = bs.Solid.cuboid(20, 20, 20)
    local _, infill = box:lattice_infill_mesh(1.5, 8, 1, 0.8)
    t.ok(infill.closed and infill.volume > 2000 and infill.volume < 8000, tostring(infill))
    local solid, d = box:lattice_infill(1.5, 8, 1, 0.8, { lattice = "diamond" })
    t.ok(d.closed, tostring(d))
    t.ok(math.abs(solid:mass(1e-6).volume / d.volume - 1) <= 1e-6, "diamond infill volume")
    refusal(function() box:lattice_infill_mesh(1.5, 8, 1, 0.8, { lattice = "honeycomb" }) end, "^triangle_mesh_lattice_infill: lattice")
    refusal(function() box:lattice_infill_mesh(0, 8, 1, 0.8) end, "^triangle_mesh_lattice_infill: wall 0 is not a positive length")
  end)

  t.test("sketch entities: straight and arc slots", function()
    local s = bs.Sketch.new()
    local slot = s:add_slot_at({ 0, 0 }, { 10, 0 }, 4)
    t.eq(#slot.centres, 2)
    t.eq(#slot.arcs, 2)
    t.eq(#slot.sides, 2)
    t.eq(s:kind(slot.arcs[1]), "arc")
    t.eq(s:kind(slot.sides[1]), "line")
    t.ok(s:is_construction(slot.centreline), "the centreline is construction")
    t.eq(#s:profiles(1e-9), 1)
    t.eq(#s:add_slot_centre_at({ 5, 20 }, { 9, 20 }, 2).points, 1)
    t.eq(#s:add_slot_overall_at({ 0, 40 }, { 10, 40 }, 2).points, 2)
    local arc_slot = s:add_arc_slot_at({ 0, 60 }, { 10, 60 }, { 0, 70 }, 2)
    local ids = { arc_slot.centre, arc_slot.ends[1], arc_slot.ends[2], arc_slot.centreline, arc_slot.outer, arc_slot.inner,
      arc_slot.caps[1], arc_slot.caps[2] }
    local seen = {}
    for _, id in ipairs(ids) do seen[id] = true end
    local distinct = 0
    for _ in pairs(seen) do distinct = distinct + 1 end
    t.eq(distinct, 8, "eight distinct ids")
    t.eq(s:kind(arc_slot.outer), "arc")
    t.eq(s:kind(s:add_arc_slot_through_at({ 30, 60 }, { 35, 65 }, { 40, 60 }, 1).inner), "arc")
    s:close()
  end)

  t.test("sketch entities: a circle tangent to two lines solves to its corner", function()
    local s = bs.Sketch.new()
    local x_axis = s:add_line(s:add_point(0, 0), s:add_point(10, 0))
    local y_axis = s:add_line(s:add_point(0, 0), s:add_point(0, 10))
    local c = s:add_circle_two_tangents(x_axis, y_axis, 2, { 3, 3 })
    t.eq(#c.tangents, 2)
    t.eq(s:kind(c.circle), "circle")
    t.eq(s:constraint_kind(c.radius), "radius")
    local x, y = s:point(c.centre)
    t.near(x, 2, 1e-9)
    t.near(y, 2, 1e-9)
    -- the incircle of a 3-4-5 triangle
    local u = bs.Sketch.new()
    local a = u:add_line(u:add_point(0, 0), u:add_point(4, 0))
    local b = u:add_line(u:add_point(4, 0), u:add_point(0, 3))
    local d = u:add_line(u:add_point(0, 3), u:add_point(0, 0))
    local three = u:add_circle_three_tangents(a, b, d, { 1.2, 0.9 })
    t.eq(#three.tangents, 3)
    t.eq(three.radius, nil)
    t.near(u:radius(three.circle), 1, 1e-9)
    u:close()
    s:close()
  end)

  t.test("sketch entities: split, break, trim, extend and offset", function()
    local s = bs.Sketch.new()
    local l = s:add_line(s:add_point(0, 0), s:add_point(10, 0))
    local joint, second = s:split(l, { 4, 0 })
    local x, y = s:point(joint)
    t.near(x, 4, 1e-9, "the joint at (4, 0)")
    t.near(y, 0, 1e-9)
    t.eq(s:kind(second), "line")
    -- break: a line crossed at x = 3 and x = 7 comes apart in three
    local m = s:add_line(s:add_point(0, 10), s:add_point(10, 10))
    s:add_line(s:add_point(3, 5), s:add_point(3, 15))
    s:add_line(s:add_point(7, 5), s:add_point(7, 15))
    t.eq(#s:break_curve(m, { 5, 10 }), 3)
    -- trim: the end piece past x = 7 goes
    local n = s:add_line(s:add_point(0, 12), s:add_point(10, 12))
    ids_eq(s:trim(n, { 9, 12 }), { n })
    -- trim a lone curve: it goes whole, nothing left
    ids_eq(s:trim(s:add_line(s:add_point(50, 0), s:add_point(60, 0)), { 55, 0 }), {})
    -- extend a line on to a wall
    local e = s:add_line(s:add_point(0, 30), s:add_point(3, 31))
    local wall = s:add_line(s:add_point(6, 25), s:add_point(6, 35))
    local p, target = s:extend(e)
    t.eq(target, wall)
    x, y = s:point(p)
    t.near(x, 6, 1e-9)
    t.near(y, 32, 1e-9)
    s:close()
    -- offset a rectangle outward
    local r = bs.Sketch.new()
    local _, sides = r:add_rect_at({ 0, 0 }, { 10, 6 })
    local o = r:offset(sides, -1)
    t.eq(#o.copies, 1)
    t.eq(#o.copies[1], 4)
    t.eq(#o.connectors, 0)
    t.eq(r:dimension_name(o.dimensions[1]), "offset1")
    r:close()
  end)

  t.test("sketch entities: a refusal names its call", function()
    local s = bs.Sketch.new()
    refusal(function() s:add_slot_at({ 0, 0 }, { 10, 0 }, 0) end, "sketch_add_slot_at")
    refusal(function() s:extend(0, "middle") end, "^sketch_extend: end must be one of")
    local lone = s:add_line(s:add_point(0, 0), s:add_point(1, 0))
    refusal(function() s:break_curve(lone, { 0.5, 0 }) end, "^sketch_break: ")
    t.eq(#s:entities(), 3, "the refusals left the sketch as it was")
    s:close()
  end)

  t.test("sketch: refuses a conflict, and the refusal carries the ids", function()   -- S2
    local s = bs.Sketch()
    local corners, sides = s:add_rect_at({ 0, 0 }, { 40, 30 })
    s:fix(corners[1])
    s:length(sides[1], 40)
    s:length(sides[2], 30)
    local over = refusal(function() s:distance(corners[1], corners[3], 10) end, "^sketch_constrain: over%-constrained")
    ids_eq(over.ids, { 0, 1, 5, 6 }, "the constraints the distance fights")
    t.eq(#s:constraints(), 7)
    local held = refusal(function() s:remove_entity(corners[1]) end, "^sketch_remove_entity: point")
    ids_eq(sorted(held.ids), sorted({ sides[1], sides[4] }), "the sides still on the corner")
    local unknown = refusal(function() s:kind(9999) end, "sketch_kind")
    ids_eq(unknown.ids, {}, "a refusal that names no ids carries none, not the last conflict's")
    ids_eq(refusal(function() bs.Profile.rect(0, 1) end).ids, {}, "an error outside a sketch")
    s:close()
    refusal(function() s:solve() end, "^sketch: closed$")
    s:close()   -- a second close is a no-op
  end)

  t.test("sketch: drag moves the point it holds", function()   -- S3
    local s = bs.Sketch.new()
    local corners = s:add_rect_at({ 0, 0 }, { 40, 30 })
    local r = s:drag({ [corners[1]] = { 5, 5 } })
    t.ok(r.converged, r.status)
    ids_eq(r.ids, {})
    local x, y = s:point(corners[1])
    t.near(x, 5, 1e-9)
    t.near(y, 5, 1e-9)
    local _, y1 = s:point(corners[2])
    t.near(y1, 5, 1e-9)
    t.ok(s:drag({}).converged, "no moves at all (a count of 0) is a plain solve")
    refusal(function() s:drag({ [corners[1]] = { 1, 2, 3 } }) end, "sketch_drag")
    refusal(function() s:drag(nil) end, "^sketch_drag: moves must be")
    refusal(function() s:drag({ [1.5] = { 1, 2 } }) end, "^sketch_drag: id must be an id")
    refusal(function() s:add_nurbs(corners[1], { { 1 } }, { 0, 0, 1, 1 }, 1) end, "sketch_add_nurbs")
  end)

  t.test("sketch: a reference follows its source", function()   -- S4
    local plate = bs.Sketch.new()
    local corners, sides = plate:add_rect_at({ 0, 0 }, { 40, 30 })
    plate:fix(corners[1])
    local width = plate:length(sides[1], 40)
    plate:length(sides[2], 30)
    local boss = bs.Sketch.new()
    local edge = boss:reference(plate, sides[2])
    t.ok(boss:is_reference(edge) and boss:is_construction(edge))
    local o = boss:add_point(130, 15)
    local hole = boss:add_circle(o, 12)
    boss:radius_of(hole, 12)
    boss:point_line_distance(o, edge, 100)
    t.near((boss:point(o)), 140, 1e-9)
    t.eq(#boss:profiles(1e-9), 1)
    t.ok(plate:set_value(width, 60).converged)
    local r = boss:update_reference(edge, plate)
    t.ok(r.converged, r.status)
    ids_eq(r.ids, {})
    t.near((boss:point(o)), 160, 1e-9)
    local not_one = refusal(function() boss:update_reference(o, plate) end, "^sketch_update_reference: entity")
    ids_eq(not_one.ids, {})
    refusal(function() boss:reference(boss, o) end, "cannot reference itself")
  end)

  t.test("sketch: projects a block's top face onto a plane below it", function()
    local block = bs.Solid.cuboid(10, 6, 4)
    local top = block:faces():max(bs.Z):one()
    local below = { 0, 0, -20, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
    local s = bs.Sketch.new()
    local ids = s:project_faces(block, { top }, below)
    t.eq(#ids, 4)
    for _, id in ipairs(ids) do
      t.ok(s:is_reference(id), "reference " .. id)
      t.ok(not s:is_construction(id), "not construction " .. id)
      t.eq(s:kind(id), "line")
    end
    t.eq(#s:profiles(1e-9), 1)
  end)

  t.test("sketch: projects every edge, the upright ones end-on as points", function()
    local block = bs.Solid.cuboid(10, 6, 4)
    local below = { 0, 0, -20, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
    local s = bs.Sketch.new()
    local ids = s:project_edges(block, block.edge_rows, below, true)
    t.eq(#ids, #block.edge_rows)
    local points = 0
    for _, id in ipairs(ids) do
      if s:kind(id) == "point" then points = points + 1 end
    end
    t.eq(points, 4)
    t.eq(#s:profiles(1e-9), 0)
    refusal(function() s:project_edges(block, { 999 }, below) end, "sketch_project_edges")
  end)

  t.test("sketch: intersects a block with its mid plane", function()
    local block = bs.Solid.cuboid(10, 6, 4)
    local b = block.bounds
    local zmid = (b[1][3] + b[2][3]) / 2
    local s = bs.Sketch.new()
    t.eq(#s:intersect_plane(block, { 0, 0, zmid, 1, 0, 0, 0, 1, 0, 0, 0, 1 }), 4)
  end)

  t.test("sketch: surfaces, parabolas, text boxes and paths, images and blocks", function()
    local s = bs.Sketch.new()
    local cyl = bs.Solid.cylinder(3, 10)
    local xz = { 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0 }
    t.eq(#s:project_silhouette(cyl, xz, nil, true), 2)
    local surf
    for f = 0, cyl.face_count - 1 do
      surf = s:reference_face(cyl, f, xz)
      t.eq(s:kind(surf), "surface")
    end
    local p = s:add_point(1, 20)
    t.eq(s:constraint_kind(s:on_surface(p, surf)), "on_surface")
    -- a parabola
    local pts = {}
    for i, xy in ipairs({ { 0, 0 }, { 0, 1 }, { 2, 1 }, { -2, 1 } }) do pts[i] = s:add_point(xy[1], xy[2]) end
    local par = s:add_parabola(pts[1], pts[2], pts[3], pts[4])
    t.eq(s:kind(par), "parabola")
    -- a text box and a text on the parabola
    local a, b = s:add_point(0, 30), s:add_point(40, 50)
    t.eq(s:kind(s:add_text_box(a, b, "AB\nC", nil, 5, "centre", "middle")), "text_box")
    t.raises(function() s:add_text_box(a, b, "X", nil, 5, "justified") end, "sketch_add_text_box: halign")
    t.raises(function() s:add_text_box(a, b, "X", nil, 5, "left", "centre") end, "sketch_add_text_box: valign")
    t.eq(s:kind(s:add_text_path(par, "P", nil, 1, true)), "text_path")
    -- an image 2 x 1 pixels on a bottom edge 4 long
    local px = ("\255"):rep(8)
    local img = s:add_image(s:add_point(100, 0), s:add_point(104, 0), px, 2, 1)
    t.eq(s:kind(img), "image")
    local w, h = s:image_size(img)
    t.eq(w, 2)
    t.eq(h, 1)
    t.eq(s:image_rgba(img), px)
    t.raises(function() s:add_image(pts[1], pts[2], "abc", 2, 1) end, "sketch_add_image: rgba holds 3 bytes")
    local corners = s:image_corners(img, { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    local want = { 100, 0, 0, 104, 0, 0, 104, 2, 0, 100, 2, 0 }
    t.eq(#corners, 12)
    for i = 1, 12 do t.eq(corners[i], want[i], "corner " .. i) end
    -- a block of the parabola, placed once
    local blk = s:define_block("par", { par }, pts[1])
    local inst = s:insert_block(blk, 50, 0)
    t.eq(#inst, 3)
    t.eq(s:kind(inst[3]), "parabola")
    t.eq(s:block_instance_count(blk), 1)
    t.eq(table.concat(s:block_instance(blk, 0), ","), table.concat(inst, ","))
    t.eq(table.concat(s:block_definition(blk), ","), pts[1] .. "," .. par)
    t.eq(table.concat(s:blocks(), ","), tostring(blk))
    t.eq(s:block_name(blk), "par")
    refusal(function() s:define_block("par", { par }, pts[1]) end, "^sketch_define_block")
    refusal(function() s:block_name(blk + 1) end, "^sketch_block_name")
    -- edges piercing a plane: the cylinder's seam crosses z = 5 once
    t.ok(#s:pierce_edges(cyl, cyl.edge_rows, { 0, 0, 5, 1, 0, 0, 0, 1, 0, 0, 0, 1 }) >= 1, "pierce points")
    -- svg
    t.eq(#bs.svg_profiles("<svg><circle r=\"2\"/></svg>"), 1)
    t.raises(function() bs.svg_profiles(5) end, "svg_profiles: expected SVG text")
  end)

  t.test("sketch: centreline and rho dimensions", function()
    local s = bs.Sketch.new()
    local axis = s:add_line(s:add_point(0, 0), s:add_point(10, 0))
    s:fix(axis)
    local p = s:add_point(3, 4)
    local d = s:centreline_distance(p, axis, 20)
    t.eq(s:constraint_kind(d), "centreline_distance")
    local _, y = s:point(p)
    t.near(y, 10, 1e-9)
    local f = s:add_conic(s:add_point(0, 0), { 5, 5 }, { 10, 0 }, 0.5)
    local r = s:rho(f, 0.5)
    t.eq(s:constraint_kind(r), "rho")
    t.near(s:measure(r), 0.5, 1e-12)
  end)

  t.test("NurbsCurve.from_two_views: the space curve two lines are views of", function()
    local a = bs.NurbsCurve.new({ { 0, 0, 0 }, { 10, 10, 0 } }, 1)
    local b = bs.NurbsCurve.new({ { 0, 0, 0 }, { 10, 0, 20 } }, 1)
    local got = bs.NurbsCurve.from_two_views(a, { 0, 0, 1 }, b, { 0, 1, 0 }, 1e-6)
    t.eq(#got, 1)
    t.ok(not got[1].exact)
    t.ok(got[1].error < 1e-6, "error " .. got[1].error)
    local c = got[1].curve
    local p = c:point(c.domain[2])
    t.near(p[1], 10, 1e-6)
    t.near(p[2], 10, 1e-6)
    t.near(p[3], 20, 1e-6)
    refusal(function() bs.NurbsCurve.from_two_views(a, { 0, 0, 1 }, b, { 0, 0, 2 }, 1e-6) end, "nurbs_curve_from_two_views")
  end)

  t.test("sketch: comes from a profile and keeps its tangents", function()   -- S5
    local s = bs.Sketch.from_profile(bs.Profile.slot({ 0, 0 }, 60, 8), true, 1e-9)
    local tangents = {}
    for _, c in ipairs(s:constraints()) do
      if s:constraint_kind(c) == "tangent" then tangents[#tangents + 1] = c end
    end
    t.eq(#tangents, 4)
    for _, c in ipairs(tangents) do t.ok(s:is_joint_tangent(c), "joint tangent " .. c) end
    t.eq(s:diagnose().free, 4)
    t.ok(#bs.Sketch.from_profile(bs.Profile.rect(2, 2)):entities() > 0, "the defaults infer at 1e-6")
  end)

  t.test("sketch: reads back what it holds", function()   -- S6 and S7
    local s = bs.Sketch.new()
    local a = s:add_point(0, 0)
    local b = s:add_point(10, 0)
    local line = s:add_line(a, b)
    t.eq(s:kind(a), "point")
    t.eq(s:kind(line), "line")
    ids_eq(s:entities(), sorted({ a, b, line }))
    ids_eq(s:ends(line), { a, b })
    local c = s:add_circle(s:add_point(0, 20), 3)
    t.eq(s:kind(c), "circle")
    t.eq(s:radius(c), 3)
    t.eq(s:kind(s:centre(c)), "point")
    s:set_radius(c, 4)
    t.eq(s:radius(c), 4)
    s:set_point(b, 12, 0)
    local bx, by = s:point(b)
    t.eq(bx, 12)
    t.eq(by, 0)
    s:set_construction(c)
    t.ok(s:is_construction(c))
    t.ok(not s:is_reference(c))
    s:set_construction(c, false)
    t.ok(not s:is_construction(c))
    s:set_construction(c)
    t.ok(not s:is_construction(9999) and not s:is_reference(9999), "an unknown id is neither")
    local h = s:horizontal(a, b)
    t.eq(s:constraint_kind(h), "horizontal")
    ids_eq(s:constraint_refs(h), { a, b })
    t.eq(s:constraint_value(h), nil)
    t.eq(s:constraint_driving(h), false)
    t.eq(s:constraint_sense(h), "auto")
    local d = s:distance(a, b, 15, false)
    t.eq(s:constraint_value(d), 15)
    t.eq(s:constraint_driving(d), false)
    t.near(s:measure(d), 12, 1e-12)
    local driven = s:set_driving(d, true)
    t.ok(driven.converged, driven.status)
    t.eq(s:constraint_driving(d), true)
    t.eq(s:constraint_value(d), 12)
    t.ok(s:set_value(d, 20).converged)
    t.near(s:measure(d), 20, 1e-9)
    local dragged = s:drag({ [b] = { 25, 5 } })
    t.ok(dragged.status == "converged" or dragged.status == "conflicting" or dragged.status == "diverged", dragged.status)
    t.eq(type(dragged.ids), "table")
    ids_eq(s:constraints(), sorted({ h, d }))
    s:remove(h)
    ids_eq(s:constraints(), { d })
    ids_eq(s:remove_entity(line), { d })
    for _, e in ipairs(s:entities()) do t.ok(e ~= a, "a went with its line") end
    ids_eq(s:constraints(), {})
    local bez = s:add_bezier(s:add_point(0, 0), { 1, 1 }, { 2, 1 }, { 3, 0 })
    t.eq(s:kind(bez), "free_curve")
    t.eq(#s:ends(bez), 4)
    t.eq(#s:open_chains(1e-9), 1)
    refusal(function() s:kind(9999) end, "sketch_kind")
    local sideways = refusal(function() s:tangent(bez, c, "sideways") end)
    t.eq(sideways.message, "tangent: sense must be one of 'auto', 'positive', 'negative', not 'sideways'")
    local middle = refusal(function() s:tangent_at_end(bez, c, "middle") end)
    t.eq(middle.message, "tangent_at_end: end must be one of 'start', 'end', not 'middle'")

    -- S7: tangent_at_end reads back its end
    local p = s:add_point(0, 0)
    local q = s:add_point(4, 0)
    local seg = s:add_line(p, q)
    local curve = s:add_bezier(q, { 5, 0 }, { 6, 1 }, { 7, 1 })
    t.eq(s:constraint_end(s:tangent_at_end(curve, seg, "end")), "end")
    t.eq(s:constraint_end(s:tangent_at_end(curve, seg)), "start")
    t.eq(s:constraint_end(s:length(seg, 4)), "start")
    refusal(function() s:constraint_end(999) end, "^sketch_constraint_end: no constraint 999")
  end)

  t.test("sketch: nurbs weights are counted, and coordinates must be finite", function()   -- S8
    local s = bs.Sketch.new()
    local start = s:add_point(0, 0)
    local points = { { 1, 2 }, { 3, 2 }, { 4, 0 } }
    local knots = { 0, 0, 0, 0.5, 1, 1, 1 }
    local three = refusal(function() s:add_nurbs(start, points, knots, 2, { 1, 1, 1 }) end)
    t.eq(three.message, "sketch_add_nurbs: 3 weights for 4 control points (the start and 3 given); give one per point")
    local curve = s:add_nurbs(start, points, knots, 2, { 1, 0.5, 0.5, 1 })
    t.eq(s:kind(curve), "free_curve")
    local ends = s:ends(curve)
    t.eq(#ends, 4)
    t.eq(ends[1], start)
    t.eq(s:kind(s:add_nurbs(start, points, knots, 2)), "free_curve", "no weights is a plain B-spline")
    refusal(function() s:add_nurbs(start, points, knots, -1) end, "^sketch_add_nurbs: degree must not be negative")
    refusal(function() s:add_nurbs(start, points, knots, 2.5) end, "^sketch_add_nurbs: degree must be a whole number")
    local u = bs.Sketch.new()
    refusal(function() u:add_point(0 / 0, 0) end, "^sketch_add_point: the coordinates must be finite")
    ids_eq(u:entities(), {})
  end)

  t.test("sketch: a sense picks the side, and unknown dimensions are refused", function()   -- S10
    for _, case in ipairs({ { "positive", 3 }, { "negative", -3 } }) do
      local sense, side = case[1], case[2]
      local s = bs.Sketch.new()
      local a = s:add_point(0, 0)
      local b = s:add_point(10, 0)
      local line = s:add_line(a, b)
      s:fix(a)
      s:fix(b)
      local p = s:add_point(4, side > 0 and 1 or -1)
      local d = s:point_line_distance(p, line, 3, true, sense)
      t.ok(s:solve().converged, sense)
      local _, y = s:point(p)
      t.near(y, side, 1e-6, sense)
      t.eq(s:constraint_sense(d), sense)
    end
    local s = bs.Sketch.new()
    refusal(function() s:constraint_value(999) end, "999")
    refusal(function() s:constraint_driving(999) end, "999")
  end)

  t.test("sketch: the diagnosis names the redundant and the conflicting apart", function()   -- S11
    local s = bs.Sketch.new()
    local corners, sides = s:add_rect_at({ 0, 0 }, { 40, 30 })
    s:fix(corners[1])
    s:length(sides[1], 40)
    s:length(sides[2], 30)
    local h = s:horizontal(corners[4], corners[3])
    t.eq(h, 7)
    local dof = s:diagnose()
    t.eq(dof.free, 0)
    t.eq(dof.state, "full")
    ids_eq(dof.redundant, { 7 }, "redundant")
    ids_eq(dof.conflicting, {}, "conflicting")
    t.eq(type(dof.free_entities), "table")
    t.eq(#dof.parts, 1)
    local part = dof.parts[1]
    t.eq(getmetatable(part), bs.PartDof)
    t.eq(type(part.params), "number")
    t.eq(part.free, 0)
    t.eq(part.state, "full")
    ids_eq(part.redundant, { 7 }, "part redundant")
    ids_eq(part.conflicting, {}, "part conflicting")
    ids_eq(part.constraints, { 0, 1, 2, 3, 5, 6, 7 }, "part constraints")
    t.eq(type(part.free_entities), "table")
  end)

  t.test("sketch: set_value that cannot converge is refused with its ids", function()   -- S12
    local s = bs.Sketch.new()
    local a, b, c = s:add_point(0, 0), s:add_point(1, 0), s:add_point(0, 1)
    s:distance(a, b, 1)
    s:distance(b, c, 1)
    local d3 = s:distance(a, c, 1)
    local diverged = refusal(function() s:set_value(d3, 10) end, "^sketch_set_value: the solve did not converge")
    ids_eq(diverged.ids, { 2, 0, 1 }, "the diverged refusal's ids, in the library's order")
    t.ok(s:solve().converged, "the refused edit was reverted")
    s:close()
  end)

  t.test("sketch: drag sends its point ids in ascending order", function()
    -- built in a scrambled order and large enough that a hash walk has no reason to be sorted
    local moves = {}
    for _, id in ipairs({ 40, 7, 1000, 3, 21, 512, 0, 99, 64, 8 }) do moves[id] = { id, -id } end
    ids_eq(bs._sketch_drag_ids(moves), { 0, 3, 7, 8, 21, 40, 64, 99, 512, 1000 }, "the ids drag sends")
    refusal(function() bs._sketch_drag_ids({ [1.5] = { 0, 0 } }) end, "^sketch_drag: id must be an id")
    -- and the real call with such a table is a plain solve of its moves
    local s = bs.Sketch.new()
    local corners = s:add_rect_at({ 0, 0 }, { 40, 30 })
    local report = s:drag({ [corners[3]] = { 41, 31 }, [corners[1]] = { -1, -1 }, [corners[2]] = { 41, -1 } })
    t.ok(report.converged, "the drag converges")
    s:close()
  end)

  t.test("sketch: a hole in a list is refused, not read as a shorter list", function()
    local s = bs.Sketch.new()
    local start = s:add_point(0, 0)
    local knots = { 0, 0, 0, 0.5, 1, 1, 1 }
    refusal(function() s:add_nurbs(start, { { 1, 2 }, nil, { 4, 0 } }, knots, 2) end, "sketch_add_nurbs")
    refusal(function() s:add_nurbs(start, { { 1, 2 }, { 3, 2 }, { 4, 0 } }, { 0, 0, 0, nil, 1, 1, 1 }, 2) end, "sketch_add_nurbs")
    refusal(function() s:add_nurbs(start, { { 1, 2 }, { 3, 2 }, { 4, 0 } }, knots, 2, { 1, nil, 0.5, 1 }) end, "sketch_add_nurbs")
    ids_eq(s:entities(), { start }, "no refused call added anything")
    local curve = s:add_nurbs(start, { { 1, 2 }, { 3, 2 }, { 4, 0 } }, knots, 2)
    t.eq(s:kind(curve), "free_curve")
    s:close()
  end)

  t.test("sketch: every constraint method and entity adder reads back its kind and refs", function()
    local s = bs.Sketch.new()
    local ox = 0
    local function pt(x, y) return s:add_point(ox + x, y) end
    local function line(x0, y0, x1, y1) return s:add_line(pt(x0, y0), pt(x1, y1)) end
    local function circle(x, y, r) return s:add_circle(pt(x, y), r) end
    -- Each on geometry of its own (a fresh place along x): none fights another, so none is refused.
    local ffi = require("ffi")
    local raw = ffi.load(bs.library_path())
    -- The header's codes, when the repository is here (an SDK checkout has no header: the raw
    -- code check is skipped there, the kind and refs checks still run).
    local header_path = t.fixture("crates/cadaclysm-blacksmith-capi/include/cadaclysm_blacksmith.h")
    local codes
    if header_path then
      local file = assert(io.open(header_path, "rb"))
      local header = file:read("*a")
      file:close()
      local ncodes = 0
      codes = {}
      for name, code in header:gmatch("#define CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_(%w[%w_]*) (%d+)") do
        codes[name] = tonumber(code)
        ncodes = ncodes + 1
      end
      t.eq(ncodes, 41)
    end
    local function check(kind, refs, add, value, sense)
      local id = add((table.unpack or unpack)(refs))
      t.eq(s:constraint_kind(id), kind)
      -- the name round-trips through the wrapper's own table, so also ask the library for the raw code
      if codes then
        t.eq(tonumber(raw.cadaclysm_blacksmith_sketch_constraint_kind(s:_h(), id)), codes[kind:upper()], kind .. " raw code")
      end
      ids_eq(s:constraint_refs(id), refs, kind .. " refs")
      t.eq(s:constraint_value(id), value, kind .. " value")
      if sense then t.eq(s:constraint_sense(id), sense) end
      t.ok(s:solve().converged, kind .. " solves")
      return refs
    end
    local function place() ox = ox + 100 end
    place()
    check("coincident", { pt(0, 0), pt(1, 1) }, function(p, q) return s:coincident(p, q) end)
    place()
    check("point_on_line", { pt(3, 2), line(0, 0, 10, 0) }, function(p, l) return s:point_on_line(p, l) end)
    place()
    check("point_on_circle", { pt(6, 1), circle(0, 0, 5) }, function(p, c) return s:point_on_circle(p, c) end)
    place()
    local hr = check("horizontal", { pt(0, 0), pt(5, 1) }, function(p, q) return s:horizontal(p, q) end)
    t.ok(math.abs(select(2, s:point(hr[1])) - select(2, s:point(hr[2]))) < 1e-9, "the wire code really is horizontal")
    place()
    local vr = check("vertical", { pt(0, 0), pt(1, 5) }, function(p, q) return s:vertical(p, q) end)
    t.ok(math.abs(s:point(vr[1]) - s:point(vr[2])) < 1e-9, "the wire code really is vertical")
    place()
    check("parallel", { line(0, 0, 10, 0), line(0, 5, 10, 7) }, function(p, q) return s:parallel(p, q) end)
    place()
    check("perpendicular", { line(0, 0, 10, 0), line(3, 5, 4, 15) }, function(p, q) return s:perpendicular(p, q) end)
    place()
    check("collinear", { line(0, 0, 10, 0), line(12, 1, 20, 2) }, function(p, q) return s:collinear(p, q) end)
    place()
    check("tangent", { circle(0, 5, 3), line(-10, 0, 10, 0) }, function(p, q) return s:tangent(p, q) end)
    place()
    check("tangent", { circle(0, 0, 3), circle(7, 0, 3) }, function(p, q) return s:tangent(p, q, "positive") end, nil, "positive")
    place()
    local ln = line(0, 0, 4, 0)
    local bez = s:add_bezier(s:ends(ln)[2], { ox + 5, 0 }, { ox + 6, 1 }, { ox + 7, 1 })
    check("tangent_at_end", { bez, ln }, function(p, q) return s:tangent_at_end(p, q, "end") end)
    t.eq(s:constraint_end(s:constraints()[#s:constraints()]), "end")
    place()
    check("concentric", { circle(0, 0, 3), circle(1, 1, 5) }, function(p, q) return s:concentric(p, q) end)
    place()
    check("equal_length", { line(0, 0, 10, 0), line(0, 5, 7, 5) }, function(p, q) return s:equal_length(p, q) end)
    place()
    check("equal_radius", { circle(0, 0, 3), circle(9, 0, 5) }, function(p, q) return s:equal_radius(p, q) end)
    place()
    check("midpoint", { pt(4, 1), line(0, 0, 10, 0) }, function(p, q) return s:midpoint(p, q) end)
    place()
    check("symmetric", { pt(-3, 2), pt(4, 3), line(0, 0, 0, 10) }, function(p, q, r) return s:symmetric(p, q, r) end)
    place()
    check("fix", { pt(2, 2) }, function(p) return s:fix(p) end)
    place()
    check("distance", { pt(0, 0), pt(5, 1) }, function(p, q) return s:distance(p, q, 7) end, 7)
    place()
    check("point_line_distance", { pt(3, 2), line(0, 0, 10, 0) }, function(p, q) return s:point_line_distance(p, q, 3) end, 3)
    place()
    check("line_distance", { line(0, 0, 10, 0), line(0, 5, 10, 5) }, function(p, q) return s:line_distance(p, q, 4) end, 4)
    place()
    check("circle_line_distance", { circle(0, 10, 2), line(-10, 0, 10, 0) }, function(p, q) return s:circle_line_distance(p, q, 3) end, 3)
    place()
    check("circle_distance", { circle(0, 0, 2), circle(10, 0, 3) }, function(p, q) return s:circle_distance(p, q, 3) end, 3)
    place()
    check("horizontal_distance", { pt(0, 0), pt(5, 1) }, function(p, q) return s:horizontal_distance(p, q, 6) end, 6)
    place()
    check("vertical_distance", { pt(0, 0), pt(5, 1) }, function(p, q) return s:vertical_distance(p, q, 6) end, 6)
    place()
    check("length", { line(0, 0, 10, 0) }, function(p) return s:length(p, 12) end, 12)
    place()
    check("angle", { line(0, 0, 10, 0), line(0, 5, 10, 7) }, function(p, q) return s:angle(p, q, 0.5) end, 0.5)
    place()
    check("radius", { circle(0, 0, 3) }, function(p) return s:radius_of(p, 4) end, 4)
    place()
    check("diameter", { circle(0, 0, 3) }, function(p) return s:diameter(p, 9) end, 9)
    t.eq(#s:constraints(), 28)
    place()
    check("concentric_distance", { circle(0, 0, 3), circle(1, 1, 5) }, function(p, q) return s:concentric_distance(p, q, 2) end, 2)
    place()
    check("major_radius", { s:add_ellipse(pt(0, 0), pt(5, 0), pt(0, 2)) }, function(p) return s:major_radius(p, 4) end, 4)
    place()
    check("minor_radius", { s:add_ellipse(pt(0, 0), pt(5, 0), pt(0, 2)) }, function(p) return s:minor_radius(p, 1) end, 1)
    -- the surface kinds, on a cuboid's face seen from a plane square to none of its faces
    local h = math.sqrt(0.5)
    local box = bs.Solid.cuboid(10, 6, 4)
    local surf = s:reference_face(box, 0, { 0, 0, 0, h, h, 0, 0, 0, 1, h, -h, 0 })
    t.eq(s:kind(surf), "surface")
    place()
    check("on_surface", { pt(1, 1), surf }, function(p, q) return s:on_surface(p, q) end)
    place()
    local anchor = pt(0, 0)
    s:fix(anchor)
    check("parallel_to_surface", { s:add_line(anchor, pt(3, 1)), surf }, function(p, q) return s:parallel_to_surface(p, q) end)
    place()
    anchor = pt(0, 0)
    s:fix(anchor)
    check("perpendicular_to_surface", { s:add_line(anchor, pt(3, 1)), surf },
      function(p, q) return s:perpendicular_to_surface(p, q) end)
    place()
    check("surface_distance", { pt(1, 1), surf }, function(p, q) return s:surface_distance(p, q, 2) end, 2)
    place()
    check("centreline_distance", { pt(3, 4), line(0, 0, 10, 0) }, function(p, q) return s:centreline_distance(p, q, 20) end, 20)
    place()
    check("rho", { s:add_conic(pt(0, 0), { ox + 5, 5 }, { ox + 10, 0 }, 0.5) }, function(p) return s:rho(p, 0.5) end, 0.5)
    place()
    check("tangent_distance", { pt(5, 0), circle(0, 0, 2) }, function(p, q) return s:tangent_distance(p, q, 6) end, 6,
      "positive")
    place()
    check("placed", { pt(0, 0), pt(10, 0), pt(0, 1), pt(10, 1), pt(11, 1) },
      function(a, b, base, at, dir) return s:placed(a, b, base, at, dir) end)
    local arc = s:add_arc(s:add_point(0, -30), s:add_point(5, -30), s:add_point(0, -25))
    local conic = s:add_conic(s:add_point(0, -60), { 1, -58 }, { 3, -60 }, 0.7)
    t.eq(s:kind(arc), "arc")
    t.eq(s:kind(conic), "free_curve")
    refusal(function() s:add_line(-1, 0) end, "^sketch_add_line: a must be an id")
    local b = s:add_point(10, -90)
    refusal(function() s:add_line("1", b) end, "^sketch_add_line: a must be an id")
    refusal(function() s:fix(nil) end, "^fix: id must be an id")
    refusal(function() s:kind(2 ^ 32) end, "^sketch_kind: id must be an id")
  end)

  -- Sketch expressions: the four cases every wrapper runs; radii read through `radius`.
  local function two_circles()
    local s = bs.Sketch()
    s:set_param("r", 5)
    local a = s:add_circle(s:add_point(0, 0), 5)
    local b = s:add_circle(s:add_point(40, 0), 10)
    local d1 = s:radius_of(a, "=r", true, "d1")
    local d2 = s:radius_of(b, "=2 * d1")
    return s, a, b, d1, d2
  end

  t.test("sketch expressions: two circles follow a sketch parameter", function()
    local s, a, b = two_circles()
    s:set_param("r", 8)
    t.near(s:radius(a), 8, 1e-6)
    t.near(s:radius(b), 16, 1e-6)
    s:set_param("s", "=r * 2")
    t.eq(s:params(), '{"r": 8, "s": "=r * 2"}')
  end)

  t.test("sketch expressions: a cycle is refused with its words and no ids", function()
    local s, a, _, d1, d2 = two_circles()
    s:set_dimension_name(d2, "d2")
    local cycle = refusal(function() s:set_expression(d1, "=d2 / 2") end,
      "^sketch_set_expression: `d1` and `d2` read each other$")
    ids_eq(cycle.ids, {}, "a cycle names no ids")
    t.near(s:radius(a), 5, 1e-6)
    local before = #s:constraints()
    refusal(function() s:radius_of(a, "=nope") end, "unknown name `nope`")
    t.eq(#s:constraints(), before, "a refused text verb leaves no constraint")
    refusal(function() s:radius_of(a, "=r", false) end, "^an expression drives")
  end)

  t.test("sketch expressions: save and load keep them", function()
    local s, a, b = two_circles()
    local back = bs.Sketch.load(s:save())
    back:set_param("r", 3)
    t.near(back:radius(a), 3, 1e-6)
    t.near(back:radius(b), 6, 1e-6)
    refusal(function() bs.Sketch.load("{") end, "^sketch_from_json: ")
  end)

  t.test("sketch expressions: names, and rename rewrites what reads them", function()
    local s, a, _, d1, d2 = two_circles()
    local plain = s:diameter(a, 10, false)
    t.eq(s:dimension_name(d2), nil)
    t.eq(s:expression(plain), nil)
    t.eq(s:dimension_name(d1), "d1")
    s:rename("d1", "small")
    t.eq(s:expression(d2), "2 * small")
    refusal(function() s:expression(99) end, "^sketch_expression: no constraint 99$")
  end)

  -- Sketch count expressions: Python's _flange, driven by holes, radius and bore.
  do
    local function flange(holes, radius, bore)
      local s = bs.Sketch()
      s:set_param("holes", holes)
      s:set_param("radius", radius)
      s:set_param("bore", bore)
      local c = s:add_point(0, 0)
      s:fix(c)
      s:radius_of(s:add_circle(c, radius), "=radius")
      s:radius_of(s:add_circle(c, bore), "=bore")
      local p = s:add_point((radius + bore) / 2, 0)
      s:distance(c, p, "=(radius + bore) / 2")
      local hole = s:add_circle(p, (radius - bore) / 8)
      s:radius_of(hole, "=(radius - bore) / 8")
      return s, hole, s:pattern_circular({ hole }, c, "=holes", "=deg(360) / holes")
    end

    t.test("sketch counts: the flange follows its three parameters", function()
      local s, hole, pattern = flange(4, 55, 15)
      local f = pattern.feature
      ids_eq(s:features(), { f }, "features lists the pattern")
      t.eq(s:feature_kind(f), "circular")
      t.eq(s:count_expression(f), "holes")
      t.eq(s:expression(pattern.dimensions[1]), "deg(360) / holes")
      for _, v in ipairs({ { 4, 55, 15 }, { 6, 70, 28 }, { 8, 85, 40 }, { 5, 62, 12 }, { 10, 90, 52 }, { 12, 80, 30 } }) do
        local holes, radius, bore = v[1], v[2], v[3]
        s:set_param("holes", holes)
        s:set_param("radius", radius)
        s:set_param("bore", bore)
        local now = s:feature(f)
        t.eq(#now.copies, holes - 1, "copies == holes - 1")
        t.eq(s:count(f), holes, "count == holes")
        local circles = { hole }
        for _, copy in ipairs(now.copies) do circles[#circles + 1] = copy[1] end
        local angles = {}
        for i, circle in ipairs(circles) do
          local x, y = s:point(s:centre(circle))
          t.near(math.sqrt(x * x + y * y), (radius + bore) / 2, 1e-7)
          angles[i] = math.atan2(y, x)
        end
        for i = 2, #angles do
          t.near((angles[i] - angles[i - 1]) % (2 * math.pi), 2 * math.pi / holes, 1e-7)
        end
      end
      s:set_count(f, 0, 7)
      t.eq(s:count_expression(f), nil, "a number count holds no expression")
      t.eq(#s:feature(f).copies, 6, "set_count 7 makes 6 copies")
      refusal(function() s:set_count(f, 0, "=1") end, "circular pattern 0")
      refusal(function() s:set_count(f, 0, 1) end, "circular pattern 0")
      t.eq(s:count(f), 7, "a refused count leaves the count")
      refusal(function() s:set_count(f, 0, -1) end, "^sketch_set_count: value must be an id")
      s:set_count(f, 0, "=holes")
      local back = bs.Sketch.load(s:save())
      local features = back:features()
      t.eq(#features, 1, "load keeps the feature")
      t.eq(back:count_expression(features[1]), "holes", "load keeps the count expression")
      back:set_param("holes", 7)
      t.eq(#back:feature(features[1]).copies, 6, "a loaded flange follows holes")
    end)

    t.test("sketch counts: polygon, rectangular grid and set_count", function()
      local s = bs.Sketch()
      s:set_param("n", 6)
      local hexagon = s:add_polygon_at({ 0, 0 }, { 5, 0 }, "=n")
      t.eq(#hexagon.sides, 6)
      t.eq(s:feature_kind(hexagon.feature), "polygon")
      s:set_param("n", 8)
      local octagon = s:feature(hexagon.feature)
      t.eq(#octagon.corners, 8)
      t.eq(octagon.sides[1], hexagon.sides[1], "side 0 is kept")
      s:set_count(hexagon.feature, 0, 5)
      t.eq(s:count_expression(hexagon.feature), nil)
      t.eq(#s:feature(hexagon.feature).sides, 5)
      local dot = s:add_circle(s:add_point(20, 0), 1)
      local grid = s:pattern_rectangular({ dot }, { 4, 0 }, "=n - 3", { 0, 4 }, 2)
      t.eq(#grid.copies, 2 * 5 - 1)
      t.eq(s:count(grid.feature, 1), 2)
      s:set_count(grid.feature, 1, "=n - 4")
      t.eq(#s:feature(grid.feature).copies, 5 * 4 - 1)
      refusal(function() s:set_param("n", 3.5) end, "rectangular pattern 1")
      refusal(function() s:set_count(hexagon.feature, 0, 2) end, "polygon 0")
      refusal(function() s:count(hexagon.feature, 1) end, "^sketch_count: ")
      refusal(function() s:feature_kind(9) end, "^sketch_feature_kind: no feature 9")
      t.eq(s:pattern_circular({ dot }, s:add_point(0, 0), 3, math.pi / 2).feature, 2, "a plain verb returns its feature")
    end)
  end

  t.test("sketch: a closed sketch refuses every call", function()
    local s = bs.Sketch.new()
    s:add_point(1, 2)
    local other = bs.Sketch.new()
    s:close()
    for i, call in ipairs({
      function() s:add_point(0, 0) end, function() s:entities() end, function() s:diagnose() end,
      function() s:drag({}) end, function() other:reference(s, 0) end, function() other:update_reference(0, s) end,
    }) do
      local e = refusal(call)
      t.eq(e.message, "sketch: closed", "call " .. i)
    end
    other:close()
  end)

  t.test("sketch2: smooth, translated, rotated, polygon, chamfer, patterns, auto_constrain", function()
    local function at(s, id, x, y, message)
      local px, py = s:point(id)
      t.near(px, x, 1e-9, message .. " x")
      t.near(py, y, 1e-9, message .. " y")
    end
    -- smooth
    local s = bs.Sketch.new()
    local c, a0, a1 = s:add_point(0, 0), s:add_point(5, 0), s:add_point(0, 5)
    local arc = s:add_arc(c, a0, a1)
    local bezier = s:add_bezier(a1, { -2, 5.3 }, { -4, 4 }, { -6, 1 })
    s:fix(arc)
    local sm = s:smooth(arc, bezier)
    t.eq(s:constraint_kind(sm), "smooth")
    s:close()
    -- translated and rotated
    s = bs.Sketch.new()
    local p, q, f, to = s:add_point(1, 1), s:add_point(0, 0), s:add_point(0, 0), s:add_point(3, 4)
    s:fix(p); s:fix(f); s:fix(to)
    local tr = s:translated(p, q, f, to)
    t.eq(s:constraint_kind(tr), "translated")
    t.ok(s:solve().converged, "translated solves")
    at(s, q, 4, 5, "translated q")
    local rc, rf, rt, rp, rq = s:add_point(0, 0), s:add_point(2, 0), s:add_point(0, 7), s:add_point(3, 1), s:add_point(0, 0.5)
    for _, id in ipairs({ rc, rf, rt, rp }) do s:fix(id) end
    local ro = s:rotated(rp, rq, rc, rf, rt)
    t.eq(s:constraint_kind(ro), "rotated")
    t.ok(s:solve().converged, "rotated solves")
    at(s, rq, -1, 3, "rotated q")
    s:close()
    -- polygon
    s = bs.Sketch.new()
    local poly = s:add_polygon_at({ 0, 0 }, { 5, 0 }, 6)
    t.eq(#poly.corners, 6)
    t.eq(#poly.sides, 6)
    for i = 1, 6 do
      local x0, y0 = s:point(poly.corners[i])
      local x1, y1 = s:point(poly.corners[i % 6 + 1])
      t.near(math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2), 5, 1e-9, "side " .. i)
    end
    t.eq(s:diagnose().free, 4)
    s:close()
    -- chamfer
    s = bs.Sketch.new()
    local corners, sides = s:add_rect_at({ 0, 0 }, { 10, 10 })
    local ch = s:chamfer(sides[1], sides[2], 2, 3)
    at(s, ch.points[1], 8, 0, "chamfer point a")
    at(s, ch.points[2], 10, 3, "chamfer point b")
    t.eq(ch.corner, corners[2])
    local loops = s:profiles(1e-9)
    t.eq(#loops, 1)
    t.near(loops[1]:area_properties().area, 97, 1e-9, "chamfered area")
    local e = refusal(function() s:chamfer(sides[1], sides[2], 20, 3) end, "sketch_chamfer: ")
    t.ok(e.message:find("sketch_chamfer: ", 1, true) == 1, "the refusal names the call")
    s:close()
    -- patterns
    s = bs.Sketch.new()
    local circle = s:add_circle(s:add_point(10, 0), 1)
    local centre = s:add_point(0, 0)
    local pat = s:pattern_circular({ circle }, centre, 6, math.pi / 3)
    t.eq(#pat.copies, 5)
    at(s, s:centre(pat.copies[1][1]), 5, 8.660254037844386, "copy 1 centre")
    t.eq(#pat.steps, 2)
    t.eq(#pat.dimensions, 1)
    s:close()
    s = bs.Sketch.new()
    local pt = s:add_point(0, 0)
    local grid = s:pattern_rectangular({ pt }, { 2, 0 }, 3, { 0, 0 }, 1)
    t.eq(#grid.copies, 2)
    at(s, grid.copies[1][1], 2, 0, "grid copy 1")
    at(s, grid.copies[2][1], 4, 0, "grid copy 2")
    t.eq(#grid.dimensions, 2)
    s:close()
    -- auto_constrain
    s = bs.Sketch.from_profile(bs.Profile.rect(10, 6), false)
    local added = s:auto_constrain(0, true)
    t.ok(#added > 0, "auto_constrain adds constraints")
    t.eq(s:diagnose().free, 0)
    s:close()
  end)

  t.test("sketch fillet: rounds a corner with a tangent arc, driven by its radius", function()
    local s = bs.Sketch.new()
    local corners, sides = s:add_rect_at({ 0, 0 }, { 40, 30 })
    local rounds = {}
    for i = 1, 4 do rounds[i] = s:fillet(sides[i], sides[i % 4 + 1], 5) end
    local f = rounds[1]
    t.eq(s:kind(f.arc), "arc")
    t.eq(s:centre(f.arc), f.centre)
    t.eq(f.corner, corners[2])
    t.eq(#f.points, 2)
    t.eq(#f.tangents, 2)
    local cx, cy = s:point(f.centre)
    t.near(cx, 35, 1e-9, "centre x")
    t.near(cy, 5, 1e-9, "centre y")
    t.near(s:radius(f.arc), 5, 1e-9, "radius")
    t.ok(s:solve().converged, "the filleted rect solves")
    local solid = bs.Solid.extrude(s:profiles(1e-9)[1], bs.Frame.xy(), 10)
    t.eq(solid.face_count, 10)
    t.eq(#count_faces(solid, "cylinder"), 4)
    -- the radius changed re-solves
    s:fix(corners[1])
    s:fix(corners[3])
    s:set_value(f.radius, 8)
    t.near(s:radius(f.arc), 8, 1e-6, "radius 8")
    cx, cy = s:point(f.centre)
    t.near(cx, 32, 1e-6, "centre x after")
    t.near(cy, 8, 1e-6, "centre y after")
    s:close()
    -- the radius as an expression
    s = bs.Sketch.new()
    s:set_param("r", "=3")
    local _, sides2 = s:add_rect_at({ 0, 0 }, { 40, 30 })
    local g = s:fillet(sides2[1], sides2[2], "=r * 2")
    t.near(s:radius(g.arc), 6, 1e-9, "radius from r")
    t.eq(s:expression(g.radius), "r * 2")
    -- too large for the side of 30: refused, the sketch unchanged
    local entities, constraints = s:entities(), s:constraints()
    local e = refusal(function() s:fillet(sides2[2], sides2[3], 31) end, "sketch_fillet: ")
    t.ok(e.message:find("sketch_fillet: ", 1, true) == 1, "the refusal names the call")
    t.ok(same(s:entities(), entities), "entities unchanged")
    t.ok(same(s:constraints(), constraints), "constraints unchanged")
    s:close()
  end)

  t.test("sketch mirror: a triangle reflected across a construction line", function()
    -- A triangle with side a-b on the vertical construction line x = 0: (the free point c,
    -- side b-c, side c-a), the line.
    local function triangle(s)
      local line = s:add_line(s:add_point(0, 0), s:add_point(0, 10))
      s:set_construction(line)
      local a, b, c = s:add_point(0, 2), s:add_point(0, 8), s:add_point(5, 5)
      s:add_line(a, b)
      return { c, s:add_line(b, c), s:add_line(c, a) }, line
    end
    local s = bs.Sketch.new()
    local ents, axis = triangle(s)
    local m = s:mirror(ents, axis)
    t.eq(#m.copies, 3)
    t.eq(s:kind(m.copies[1]), "point")
    t.eq(s:kind(m.copies[2]), "line")
    t.eq(s:kind(m.copies[3]), "line")
    local x, y = s:point(m.copies[1])
    t.near(x, -5, 1e-9, "the free point's copy x")
    t.near(y, 5, 1e-9, "the free point's copy y")
    t.ok(m.constraints ~= nil and #m.constraints > 0, "mirror adds constraints")
    for _, c in ipairs(m.constraints) do
      local kind = s:constraint_kind(c)
      t.ok(kind == "symmetric" or kind == "equal_radius" or kind == "point_on_line", "constraint kind " .. kind)
    end
    s:close()
    s = bs.Sketch.new()
    ents, axis = triangle(s)
    local before = #s:entities()
    refusal(function() s:mirror({ ents[1], ents[2], ents[3], axis }, axis) end, "mirror line must not be among")
    t.eq(#s:entities(), before)
    s:close()
  end)

  -- ---- arc-length sampling: point at length, divide by count, divide by length ----

  local function dist(a, b)
    return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
  end

  t.test("arc length: a cylinder rim a quarter of the way round is a quarter turn", function()
    local cylinder = bs.Solid.cylinder(2.5, 4)
    local rims = 0
    for _, e in ipairs(cylinder.edge_rows) do
      if e.curve ~= nil and e.curve.kind == "circle" then
        rims = rims + 1
        local c, i = e.curve, e.index
        local start = cylinder:edge_point_at_length(i, 0)
        t.eq(getmetatable(start), bs.At)
        t.near(start.parameter, c.t0, 1e-12)
        local a = cylinder:edge_point_at_length(i, 2.5 * pi / 2)
        t.near(a.parameter, c.t0 + pi / 2, 1e-9)
        t.near(dist(a.point, c.origin), 2.5, 1e-9)
        t.near(math.sqrt(a.tangent[1] ^ 2 + a.tangent[2] ^ 2 + a.tangent[3] ^ 2), 1, 1e-12)
        t.eq(a.segment, nil)
        t.eq(a.from_polyline, false)
        t.ok(a.error >= 0 and a.error < math.huge, "error " .. tostring(a.error))
        local four = cylinder:edge_divide_by_count(i, 4)
        t.eq(#four, 4)
        for k = 1, 4 do
          t.near(dist(four[k].point, four[k % 4 + 1].point), 2.5 * math.sqrt(2), 1e-9)
        end
        t.ok(all_near(four[1].point, start.point, 1e-9), "the first sample is the start")
        t.eq(#cylinder:edge_divide_by_length(i, 2.5 * pi / 2), 4)
      end
    end
    t.ok(rims >= 2, "the cylinder has two circle edges")
  end)

  t.test("arc length: an open edge has both its ends", function()
    local box = bs.Solid.cuboid(2, 3, 4)
    local checked = 0
    for _, e in ipairs(box.edge_rows) do
      if e.kind == "line" and math.abs(box:edge_length(e.index).length - 4) <= 1e-9 and checked == 0 then
        checked = checked + 1
        local five = box:edge_divide_by_count(e.index, 4)
        t.eq(#five, 5)
        for k = 1, 5 do t.near(dist(five[k].point, five[1].point), k - 1, 1e-9) end
        t.near(five[1].parameter, e.curve.t0, 1e-12)
        t.near(five[5].parameter, e.curve.t1, 1e-12)
        local by = box:edge_divide_by_length(e.index, 1.5)
        t.eq(#by, 3)
        for k = 1, 3 do t.near(dist(by[k].point, by[1].point), 1.5 * (k - 1), 1e-9) end
      end
    end
    t.eq(checked, 1)
  end)

  t.test("arc length: a slot profile reports the side", function()
    local slot = bs.Profile.slot({ 0, 0 }, 8, 1)
    local at = slot:point_at_length(6 + pi / 2)
    t.eq(getmetatable(at), bs.At)
    t.ok(all_near(at.point, { 4, 0, 0 }, 1e-9), "point " .. at.point[1] .. ", " .. at.point[2])
    t.eq(at.segment, 1)
    local eight = slot:divide_by_count(8)
    t.eq(#eight, 8)
    for _, a in ipairs(eight) do t.ok(a.segment >= 0 and a.segment <= 4, "segment " .. tostring(a.segment)) end
    local by = slot:divide_by_length(3)
    t.eq(#by, math.floor((12 + 2 * pi) / 3) + 1)
    t.eq(#by, 7)
    for k = 1, #by do
      local own = slot:point_at_length(3 * (k - 1))
      t.ok(all_near(by[k].point, own.point, 1e-12), "sample " .. k)
      t.eq(by[k].segment, own.segment)
    end
    t.ok(dist(by[#by].point, by[1].point) > 0.1)
  end)

  t.test("arc length: refusals name the call", function()
    local cylinder = bs.Solid.cylinder(2.5, 4)
    local rim
    for _, e in ipairs(cylinder.edge_rows) do
      if e.kind == "circle" then rim = e.index break end
    end
    local slot = bs.Profile.slot({ 0, 0 }, 8, 1)
    t.raises(function() cylinder:edge_point_at_length(rim, -1) end, "^edge_point_at_length: ")
    t.raises(function() cylinder:edge_point_at_length(rim, 100) end, "^edge_point_at_length: ")
    t.raises(function() cylinder:edge_point_at_length(#cylinder.edge_rows, 1) end, "^edge_point_at_length: ")
    t.raises(function() cylinder:edge_divide_by_count(rim, 0) end, "^edge_divide_by_count: .*not at least 1")
    t.raises(function() cylinder:edge_divide_by_count(rim, 1000001) end, "^edge_divide_by_count: .*not at most 1000000")
    t.raises(function() cylinder:edge_divide_by_length(rim, 0) end, "^edge_divide_by_length: ")
    t.raises(function() slot:point_at_length(-1) end, "^profile_point_at_length: ")
    t.raises(function() slot:divide_by_count(0) end, "^profile_divide_by_count: ")
    t.raises(function() slot:divide_by_length(-1) end, "^profile_divide_by_length: ")
    t.raises(function() cylinder:edge_point_at_length(rim, 1, 0 / 0) end, "^edge_point_at_length: .*is not an accuracy")
    t.raises(function() cylinder:edge_divide_by_count(rim, -1) end, "^edge_divide_by_count: n is out of range: %-1$")
    t.raises(function() cylinder:edge_divide_by_count(rim, 2 ^ 32 + 4) end, "^edge_divide_by_count: n is out of range: 4294967300$")
    t.raises(function() cylinder:edge_divide_by_count(rim, 4.5) end, "^edge_divide_by_count: n must be a whole number")
    t.raises(function() slot:divide_by_count(-1) end, "^profile_divide_by_count: n is out of range: %-1$")
    t.raises(function() slot:divide_by_count(2 ^ 32 + 4) end, "^profile_divide_by_count: n is out of range: 4294967300$")
    t.raises(function() slot:divide_by_count(4.5) end, "^profile_divide_by_count: n must be a whole number")
  end)

  t.test("arc length: accuracy 0 or less is the default", function()
    local slot = bs.Profile.slot({ 0, 0 }, 8, 1)
    local own = slot:point_at_length(5)
    for _, accuracy in ipairs({ 0, -1 }) do
      local a = slot:point_at_length(5, accuracy)
      t.ok(all_near(a.point, own.point, 0) and all_near(a.tangent, own.tangent, 0), "accuracy " .. accuracy)
      t.eq(a.parameter, own.parameter)
      t.eq(a.segment, own.segment)
      t.eq(a.error, own.error)
      t.eq(a.from_polyline, own.from_polyline)
    end
  end)

  -- ---- NurbsCurve: curves in space (the Python reference's tests from
  -- test_a_nurbs_curve_reads_back_what_it_was_built_from to test_nurbs_curve_refusals_name_the_call,
  -- and test_a_curve_maps_by_its_control_points).

  local function quarter_circle(r)
    r = r or 2.0
    return bs.NurbsCurve({ { r, 0, 0 }, { r, r, 0 }, { 0, r, 0 } }, 2, { 1, math.sqrt(0.5), 1 })
  end

  local function whole_circle(r, z)
    z = z or 0
    local h = math.sqrt(0.5)
    local pts = { { r, 0, z }, { r, r, z }, { 0, r, z }, { -r, r, z }, { -r, 0, z }, { -r, -r, z }, { 0, -r, z },
      { r, -r, z }, { r, 0, z } }
    return bs.NurbsCurve(pts, 2, { 1, h, 1, h, 1, h, 1, h, 1 }, { 0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1 })
  end

  local function ends_of(c)
    local d = c.domain
    return c:point(d[1]), c:point(d[2])
  end

  local function ends_blended(a, b, tweens, tol)
    local a0, a1 = ends_of(a)
    local b0, b1 = ends_of(b)
    for i, tw in ipairs(tweens) do
      local f = i / (#tweens + 1)
      local function mix(p, q) return { p[1] + f * (q[1] - p[1]), p[2] + f * (q[2] - p[2]), p[3] + f * (q[3] - p[3]) } end
      local t0, t1 = ends_of(tw)
      t.ok(dist(t0, mix(a0, b0)) < tol and dist(t1, mix(a1, b1)) < tol, "tween " .. i .. " ends")
    end
  end

  t.test("nurbs curve: reads back what it was built from", function()
    local c = quarter_circle()
    t.eq(getmetatable(c), bs.NurbsCurve)
    t.eq(c.degree, 2)
    t.ok(c.is_rational, "rational")
    t.ok(not c.is_closed, "open")
    t.eq(c.fit_error, nil)
    local cp = c.control_points
    t.eq(#cp, 3)
    t.ok(same(cp[1], { 2, 0, 0 }) and same(cp[2], { 2, 2, 0 }) and same(cp[3], { 0, 2, 0 }), "control points")
    t.ok(same(c.weights, { 1, math.sqrt(0.5), 1 }), "weights")
    t.ok(same(c.knots, { 0, 0, 0, 1, 1, 1 }), "knots")
    t.ok(same(c.domain, { 0, 1 }), "domain")
    t.near(dist(c:point(0.37), { 0, 0, 0 }), 2, 1e-12)
    local k = c:curvature(0.5)
    t.eq(getmetatable(k), bs.Curvature)
    t.near(k.kappa, 0.5, 1e-12)
    t.near(dist(k.centre, { 0, 0, 0 }), 0, 1e-12)
    local len = c:length()
    t.eq(getmetatable(len), bs.Length)
    t.near(len.length, pi, 1e-9)
    local at = c:point_at_length(pi / 2)
    t.eq(getmetatable(at), bs.At)
    t.near(dist(at.point, { math.sqrt(2), math.sqrt(2), 0 }), 0, 1e-9)
    t.eq(at.segment, nil)
    t.eq(#c:divide_by_count(4), 5)
    t.eq(#c:divide_by_length(1.0), 4)
    local d = c:derivatives(0.0, 2)
    t.eq(#d, 3)
    t.ok(same(d[1], { 2, 0, 0 }), "C(0)")
    t.ok(math.abs(d[2][1]) < 1e-12 and d[2][2] > 0, "C'(0)")
    t.ok(tostring(c):find("NurbsCurve(degree=2", 1, true) ~= nil, tostring(c))
    local line = bs.NurbsCurve({ { 0, 0, 0 }, { 1, 0, 0 } }, 1)
    local flat = line:curvature(0.5)
    t.eq(flat.centre, nil)
    t.eq(flat.kappa, 0)
  end)

  t.test("nurbs curve: through points and its edits", function()
    local ring = {}
    for i = 0, 9 do
      local a = 2 * pi * i / 10
      ring[#ring + 1] = { math.cos(a), math.sin(a), 0.2 * math.sin(3 * a) }
    end
    local closed = bs.NurbsCurve.through(ring, 3, true)
    t.ok(closed.is_closed, "closed ring")
    t.eq(#closed:divide_by_count(6), 6)
    local pts = { { 0, 0, 0 }, { 1, 2, 0.5 }, { 3, 1, -0.5 }, { 4, 3, 1 }, { 6, 2, 0 } }
    local c = bs.NurbsCurve.through(pts, 3, false, { 0, 0, 5 })
    local lo, hi = c.domain[1], c.domain[2]
    local d = c:derivatives(lo, 1)[2]
    t.ok(math.abs(d[1]) < 1e-9 and math.abs(d[2]) < 1e-9 and d[3] > 0, "start tangent")
    local samples = {}
    for i = 0, 199 do samples[#samples + 1] = { i / 50, math.sin(i / 50), 0 } end
    local fit = bs.NurbsCurve.fit(samples, 3, 1e-4)
    t.ok(fit.fit_error >= 0 and fit.fit_error <= 1e-4, "fit within 1e-4: " .. tostring(fit.fit_error))
    t.eq(c.fit_error, nil)
    t.ok(dist(c:reverse():point(lo), c:point(hi)) < 1e-12, "reversed")
    local mid = 0.5 * (lo + hi)
    local cut = c:trim(lo, mid).domain
    t.ok(cut[1] == lo and cut[2] == mid, "trimmed domain")
    local longer = c:extend(0.5)
    t.ok(longer.domain[2] > hi and dist(longer:point(hi), c:point(hi)) < 1e-9, "extended at the end")
    local before = c:extend(0.5, true)
    t.ok(before.domain[1] < lo and dist(before:point(lo), c:point(lo)) < 1e-9, "extended at the start")
    t.eq(c:elevate(2).degree, 5)
    t.eq(c:elevate().degree, 4)
    local copy = c:clone()
    t.ok(copy ~= c and dist(copy:point(mid), c:point(mid)) == 0, "clone")
  end)

  t.test("nurbs curve: split, extended by a kind, to objects, trimmed by them and on a face", function()
    -- Split: the pieces join back exactly and sum to the length.
    local c = bs.NurbsCurve({ { 0, 0, 0 }, { 1, 2, 0.5 }, { 3, -1, 1 }, { 4, 1, 0 }, { 6, 0.5, -1 } }, 3)
    local pieces = c:split({ 0.6, 0.15, 0.4 })
    t.eq(#pieces, 4)
    t.ok(pieces[2].domain[1] == 0.15 and pieces[2].domain[2] == 0.4, "the second piece is 0.15..0.4")
    local sum = 0
    for _, p in ipairs(pieces) do sum = sum + p:length().length end
    t.near(sum, c:length().length, 1e-9)
    t.raises(function() c:split({ 2.0 }) end, "nurbs_curve_split: parameter 2")
    -- A quarter of the circle of radius 5: a line on from (0, 5) along (-1, 0), the circle on
    -- itself (G2), and an arc of radius 2 at the start about (3, 0) to (1, 0) after a half turn.
    local arc = quarter_circle(5)
    local line = arc:extend_kind("line", 3)
    t.ok(dist(line:point(line.domain[2]), { -3, 5, 0 }) < 1e-9 and line.joint.level >= 1, "a line on")
    t.eq(getmetatable(line.joint), bs.CurveJoint)
    local more = arc:extend_kind("arc", 5 * pi / 2)
    t.ok(dist(more:point(more.domain[2]), { -5, 0, 0 }) < 1e-9, "the circle on itself")
    t.eq(more.joint.level, 2)
    local start = arc:extend_kind("arc", 2 * pi, { radius = 2, at_start = true })
    t.ok(dist(start:point(start.domain[1]), { 1, 0, 0 }) < 1e-9, "an arc of radius 2 at the start")
    t.near(arc:extend_kind("line", nil, { to_parameter = 1.5 }).domain[2], 1.5, 1e-12)
    t.raises(function() bs.NurbsCurve({ { 0, 0, 0 }, { 1, 0, 0 } }, 1):extend_kind("arc", 1, { radius = 1 }) end,
      "the end is straight")
    -- Extended to the nearest of a box and a sphere: the sphere at x = -7; then a sheet first.
    local ray = bs.NurbsCurve({ { -20, 0, 0 }, { -15, 0, 0 } }, 1)
    local cube, ball = bs.Solid.cuboid(10, 10, 10), bs.Solid.sphere(7)
    local hit = ray:extend_to({ solids = { cube, ball } }, 50, { tolerance = 1e-7 })
    t.ok(dist(hit:point(hit.domain[2]), { -7, 0, 0 }) < 1e-6, "the sphere at x = -7")
    t.eq(hit.reached.kind, "solid")
    t.eq(hit.reached.index, 1)
    t.near(hit.reached.length, 8, 1e-6)
    t.ok(dist(hit.reached.point, { -7, 0, 0 }) < 1e-6, "the reached point")
    local sheet = bs.NurbsSurface.new({ { -12, -5, -5 }, { -12, -5, 5 }, { -12, 5, -5 }, { -12, 5, 5 } }, { 2, 2 }, 1, 1)
    hit = ray:extend_to({ surfaces = { sheet }, solids = { { ball, 0 } } }, 50)
    t.eq(hit.reached.kind, "surface")
    t.ok(dist(hit:point(hit.domain[2]), { -12, 0, 0 }) < 1e-6, "the sheet at x = -12")
    t.raises(function() ray:extend_to({ solids = { ball } }, 5) end, "none of solid 0 is met within 5 of the end")
    -- Trimmed by the sphere: three pieces summing to 40; the one inside picked; the rest.
    local through = bs.NurbsCurve({ { -20, 0, 0 }, { 20, 0, 0 } }, 1)
    local parts = through:trim_by({ solids = { ball } }, { tolerance = 1e-7 })
    t.eq(#parts, 3)
    sum = 0
    for _, p in ipairs(parts) do sum = sum + p:length().length end
    t.near(sum, 40, 1e-9)
    local inside = through:trim_by({ solids = { ball } }, { picks = { { 0, 3, 0 } } })
    t.eq(#inside, 1)
    t.near(inside[1]:length().length, 14, 1e-6)
    t.eq(#through:trim_by({ solids = { ball } }, { picks = { 1 }, keep = false }), 2)
    -- A helix stretch on a cylinder's wall carried on along it stays at the radius.
    local can = bs.Solid.cylinder(3, 10)
    local wall = count_faces(can, "cylinder")[1]
    local helix = bs.NurbsCurve({ { 0, 2, 0 }, { 1, 4, 0 } }, 1):push_up(can, wall, 1e-8)
    local on = helix:extend_on_face(can, wall, 5, { kind = "line", tolerance = 1e-6 })
    local lo, hi = on.domain[1], on.domain[2]
    for i = 0, 50 do
      local p = on:point(lo + (hi - lo) * i / 50)
      t.near(math.sqrt(p[1] ^ 2 + p[2] ^ 2), 3, 1e-5)
    end
    t.near(on:length().length - helix:length().length, 5, 1e-4)
    t.ok(on.fit_error < 1e-5, "the fit error")
    t.raises(function() bs.NurbsCurve({ { 5, 0, 1 }, { 5, 0, 3 } }, 1):extend_on_face(can, wall, 1) end, "not on the surface")
  end)

  t.test("nurbs curve: curves join end to end", function()
    local lead = bs.NurbsCurve({ { 2, -3, 0 }, { 2, 0, 0 } }, 1)
    local arc = quarter_circle()
    local tail = bs.NurbsCurve({ { 0, 2, 0 }, { -1, 2.5, 0 }, { -2, 2, 1 }, { -3, 3, 0 }, { -4, 2, 0 }, { -5, 2, 2 } }, 5)
    local j = bs.NurbsCurve.join({ lead, arc:reverse(), tail })
    t.eq(j.degree, 5)
    t.ok(same(j.domain, { 0, 3 }), "domain")
    for _, row in ipairs({ { 0, { 2, -3, 0 } }, { 1, { 2, 0, 0 } }, { 2, { 0, 2, 0 } }, { 3, { -5, 2, 2 } } }) do
      t.ok(dist(j:point(row[1]), row[2]) < 1e-12, "joint at " .. row[1])
    end
    for i = 0, 20 do
      t.ok(math.abs(dist(j:point(1 + i / 20), { 0, 0, 0 }) - 2) < 1e-12, "arc part " .. i)
      t.ok(dist(j:point(2 + i / 20), tail:point(i / 20)) < 1e-12, "tail part " .. i)
    end
    local one, want = bs.NurbsCurve.join({ arc }).control_points, arc.control_points
    t.eq(#one, #want)
    for i = 1, #want do t.ok(same(one[i], want[i]), "one curve is a copy: " .. i) end
    t.raises(function() bs.NurbsCurve.join({ lead, tail }) end, "^nurbs_curve_joined: curve 1 .* curve 0")
    t.raises(function() bs.NurbsCurve.join({}) end, "^nurbs_curve_joined: ")
  end)

  t.test("nurbs curve: tweens blend from one curve to another", function()
    local a = bs.NurbsCurve({ { 0, 0, 0 }, { 3, 2, 0 }, { 6, -1, 0 }, { 10, 0, 0 } }, 3)
    local b = bs.NurbsCurve({ { 0, 1, 5 }, { 4, 4, 5 }, { 7, -3, 6 }, { 10, 1, 5 } }, 3)
    local plain = a:tween(b, 3, "plain")
    t.eq(#plain, 3)
    ends_blended(a, b, plain, 1e-12)
    t.ok(dist(plain[2].control_points[2], { 3.5, 3, 2.5 }) < 1e-12, "plain blends control points")
    local matching = a:tween(b, 2, "matching")
    t.eq(#matching, 2)
    ends_blended(a, b, matching, 1e-12)
    local sampled = a:tween(b, 4, "sampling", 20)
    t.eq(#sampled, 4)
    for _, s in ipairs(sampled) do t.eq(s.degree, 3) end
    ends_blended(a, b, sampled, 1e-9)
    t.eq(#a:tween(b, 1, nil, nil, nil, 0.0), 1)
    t.eq(#a:tween(b, 3, "corresponded", 20), 3)
    t.eq(#a:tween(b, 3, "rigid", 20), 3)
    local q = bs.NurbsCurve({ { 0, 1, 5 }, { 5, 4, 5 }, { 10, 1, 5 } }, 2)
    t.raises(function() a:tween(q, 2, "plain") end, "^nurbs_curve_tween: .*compatible")
    local mixed = a:tween(q, 2, "matching")
    t.eq(mixed[1].degree, 3)
    ends_blended(a, q, mixed, 1e-12)
    t.raises(function() a:tween(b, 0) end, "^nurbs_curve_tween: ")
    -- The default is rigid at 64 samples: an open pair of two degrees tweens, each starting
    -- where the starts blend.
    local open = a:tween(q, 3)
    t.eq(#open, 3)
    local a0, q0 = a:point(a.domain[1]), q:point(q.domain[1])
    for i, tw in ipairs(open) do
      local f = i / 4
      local want = { a0[1] + f * (q0[1] - a0[1]), a0[2] + f * (q0[2] - a0[2]), a0[3] + f * (q0[3] - a0[3]) }
      t.ok(dist(tw:point(tw.domain[1]), want) < 1e-9, "default tween " .. i .. " starts where the starts blend")
    end
  end)

  t.test("nurbs curve: tween samples and method are checked", function()
    local a = bs.NurbsCurve({ { 0, 0, 0 }, { 3, 2, 0 }, { 6, -1, 0 }, { 10, 0, 0 } }, 3)
    local b = bs.NurbsCurve({ { 0, 1, 5 }, { 4, 4, 5 }, { 7, -3, 6 }, { 10, 1, 5 } }, 3)
    t.raises(function() a:tween(b, 2, "sampling") end, "^nurbs_curve_tween: sampling needs samples$")
    t.raises(function() a:tween(b, 2, "matching", 10) end, "^nurbs_curve_tween: samples is read only by sampling, corresponded and rigid, not matching$")
    t.raises(function() a:tween(b, 2, "loft") end,
      "^nurbs_curve_tween: method must be one of plain, matching, sampling, corresponded, rigid, not 'loft'$")
    t.raises(function() a:tween(b, 2, "sampling", 1) end, "^nurbs_curve_tween: sampling needs at least")
    t.raises(function() a:tween(b, 2, "rigid", 2) end, "^nurbs_curve_tween: rigid needs at least 3 samples")
    t.eq(#a:tween(b, 2, "rigid"), 2)
  end)

  t.test("nurbs curve: tweens of two circles are closed circles", function()
    local small, big = whole_circle(2), whole_circle(4, 6)
    for _, row in ipairs({ { "plain", nil, 1e-12 }, { "matching", nil, 1e-12 }, { "sampling", 40, 1e-4 } }) do
      local method, samples, tol = row[1], row[2], row[3]
      local tweens = small:tween(big, 3, method, samples)
      t.eq(#tweens, 3)
      for i, tw in ipairs(tweens) do
        local f = i / 4
        t.ok(tw.is_closed, method .. " " .. i .. " closed")
        local lo, hi = tw.domain[1], tw.domain[2]
        for k = 0, 23 do
          local p = tw:point(lo + (hi - lo) * k / 24)
          t.ok(math.abs(math.sqrt(p[1] ^ 2 + p[2] ^ 2) - (2 + 2 * f)) < tol and math.abs(p[3] - 6 * f) < tol,
            method .. " " .. i .. " " .. k)
        end
      end
    end
    -- On a closed pair the default is rigid's at 64 samples, not matching's.
    local by_default, rigid, exact = small:tween(big, 3), small:tween(big, 3, "rigid", 64), small:tween(big, 3, "matching")
    for i, tw in ipairs(by_default) do
      t.ok(tw.is_closed, "default ring " .. i .. " closed")
      t.ok(#tw.control_points ~= #exact[i].control_points, "default ring " .. i .. " is not matching's")
      local lo, hi = tw.domain[1], tw.domain[2]
      for k = 0, 23 do
        local u = lo + (hi - lo) * k / 24
        t.ok(dist(tw:point(u), rigid[i]:point(u)) < 1e-12, "default ring " .. i .. " is rigid's at " .. k)
      end
    end
  end)

  t.test("nurbs curve: from an edge, a plane and a sphere", function()
    local cyl = bs.Solid.cylinder(2.5, 4)
    local rims = {}
    for _, e in ipairs(cyl.edge_rows) do
      if e.kind == "circle" then rims[#rims + 1] = bs.NurbsCurve.from_edge(cyl, e) end
    end
    t.ok(#rims >= 2, "rims")
    for _, rim in ipairs(rims) do
      local lo, hi = rim.domain[1], rim.domain[2]
      for _, p in ipairs({ lo, 0.5 * (lo + hi), hi }) do
        local x = rim:point(p)
        t.ok(math.abs(math.sqrt(x[1] ^ 2 + x[2] ^ 2) - 2.5) < 1e-12, "rim radius")
      end
    end
    local by_index
    for _, e in ipairs(cyl.edge_rows) do
      if e.kind == "circle" then by_index = bs.NurbsCurve.from_edge(cyl, e.index) break end
    end
    t.eq(by_index.degree, rims[1].degree)
    local sphere = bs.Solid.sphere(3)
    local line = bs.NurbsCurve({ { -2, 0.5, 10 }, { 2, -0.5, 10 } }, 1)
    local on = line:project_to_face(sphere, 0, { 0, 0, -1 }, 1e-4)
    t.ok(on.fit_error <= 1e-4, "projection fit " .. tostring(on.fit_error))
    local lo, hi = on.domain[1], on.domain[2]
    t.ok(math.abs(dist(on:point(0.5 * (lo + hi)), { 0, 0, 0 }) - 3) < 1e-4, "on the sphere")
    local pulled = line:pull_to_face(sphere, 0, 1e-4)
    t.ok(math.abs(dist(pulled:point(pulled.domain[1]), { 0, 0, 0 }) - 3) < 1e-4, "pulled onto the sphere")
    t.ok(pulled.fit_error ~= nil, "pulled has a fit error")
    local through = bs.NurbsCurve({ { -5, 1, 1 }, { 5, 1, 1 } }, 1)
    local hits = through:face_hits(sphere, 0, 1e-6)
    t.eq(#hits, 2)
    t.ok(math.abs(hits[1].point[1] + math.sqrt(7)) < 1e-6, "first hit")
    local crossing = through:plane_hits({ 0, 0, 0 }, { 1, 0, 0 })
    t.eq(#crossing, 1)
    t.ok(dist(crossing[1].point, { 0, 1, 1 }) < 1e-12, "plane hit")
    local flat = line:project_to_plane({ 0, 0, 1 }, { 0, 0, 1 })
    t.ok(same(flat:point(0), { -2, 0.5, 1 }), "projected to the plane")
    local blend = bs.NurbsCurve.blend(quarter_circle(), true, through, false, 2)
    t.eq(blend.degree, 5)
    t.ok(math.abs(blend:curvature(0).kappa - 0.5) < 1e-9, "blend keeps the curvature")
    local teeth = quarter_circle():comb(8)
    t.eq(#teeth, 9)
    for _, tooth in ipairs(teeth) do t.ok(math.abs(dist(tooth[1], tooth[2]) - 0.5) < 1e-9, "tooth") end
  end)

  t.test("nurbs curve: refusals name the call", function()
    local q = quarter_circle()
    local cube = bs.Solid.cuboid(1, 1, 1)
    for _, row in ipairs({
      { function() bs.NurbsCurve({ { 0, 0, 0 }, { 1, 0, 0 } }, 9) end, "nurbs_curve_new" },
      { function() bs.NurbsCurve({ { 0, 0, 0 }, { 1, 0, 0 } }, 1, { 1, -1 }) end, "nurbs_curve_new" },
      { function() bs.NurbsCurve.through({ { 0, 0, 0 }, { 1, 0, 0 } }, 3) end, "nurbs_curve_through" },
      { function() bs.NurbsCurve.fit({ { 0, 0, 0 }, { 1, 0, 0 } }, 1, -1) end, "nurbs_curve_fit" },
      { function() bs.NurbsCurve.from_edge(cube, 999) end, "nurbs_curve_from_edge" },
      { function() bs.NurbsCurve.isocurve(cube, 99, true, 0.5) end, "nurbs_curve_from_face_isocurve" },
      { function() bs.NurbsCurve.blend(q, true, q, true, 3) end, "nurbs_curve_blend" },
      { function() q:project_to_plane({ 0, 0, 0 }, { 0, 0, 1 }, { 1, 0, 0 }) end, "nurbs_curve_projected_to_plane" },
      { function() q:trim(0.5, 0.2) end, "nurbs_curve_trimmed" },
      { function() q:extend(0) end, "nurbs_curve_extended" },
      { function() q:point(2) end, "nurbs_curve_point" },
      { function() q:derivatives(0.5, 9) end, "nurbs_curve_derivatives" },
      { function() q:divide_by_count(0) end, "nurbs_curve_divide_by_count" },
      { function() q:plane_hits({ 0, 0, 0 }, { 0, 0, 1 }) end, "nurbs_curve_plane_hits" },
    }) do
      local err = t.raises(row[1], "^" .. row[2] .. ": ")
      t.ok(is_build_error(err), row[2] .. " raises a BuildError")
    end
    -- any face kind has an isocurve now: the cuboid's planar face 0 too
    t.ok(bs.NurbsCurve.isocurve(cube, 0, true, 0.5).degree >= 1, "a planar face's isocurve")
    t.raises(function() bs.NurbsCurve({ { 0, 0, 0 }, { 1, 0, 0 }, { 2, 0, 0 } }, 1, { 1, 1 }) end,
      "^nurbs_curve_new: 2 weights for 3 points; give one per point$")
  end)

  t.test("curves as objects: a helix, fractions, divisions, a length mass, isocurves, sections and contours", function()
    local function near(a, b, tol) return math.abs(a - b) <= (tol or 1e-9) end
    local function length(c) local d = c.domain return c:length_between(d[1], d[2], 1e-12).length end
    -- the helix about z from (2, 0, 0), pitch 1, two turns, ends at (2, 0, 2)
    local h = bs.NurbsCurve.spiral({ 0, 0, 0, 0, 0, 1 }, { 2, 0, 0 }, 1, 2)
    t.ok(h.fit_error > 0 and h.fit_error <= 1e-6, "helix fit error " .. tostring(h.fit_error))
    local e = h:point(h.domain[2])
    t.ok(near(e[1], 2, 1e-12) and near(e[2], 0, 1e-12) and near(e[3], 2, 1e-12), "helix end")
    t.ok(bs.NurbsCurve.spiral({ { 0, 0, 0 }, { 0, 0, 1 } }, { 2, 0, 0 }, 0, 1, 4).fit_error >= 0, "flat spiral, axis as a pair")
    -- the line (0,0,0)-(10,0,0) over [0, 1]
    local line = bs.NurbsCurve({ { 0, 0, 0 }, { 10, 0, 0 } }, 1, nil, { 0, 0, 1, 1 })
    t.ok(near(line:length_between(0.2, 0.5).length, 3, 1e-12), "length between")
    t.ok(near(line:point_at_normalized_length(0.25).point[1], 2.5, 1e-12), "a quarter of the length")
    local fs = line:points_at_normalized_lengths({ 1, 0, 0.5 })
    t.eq(#fs, 3)
    t.ok(near(fs[1].point[1], 10) and near(fs[2].point[1], 0) and near(fs[3].point[1], 5), "fractions in the order given")
    t.eq(#line:points_at_normalized_lengths({}), 0)
    local steps = line:divide_equidistant(3)
    t.eq(#steps, 4)
    for k, a in ipairs(steps) do t.ok(near(a.point[1], 3 * (k - 1)), "equidistant " .. k) end
    local cuts = line:divide_as_contour({ 0, 0, 0 }, { 10, 0, 0 }, 2.5)
    t.eq(#cuts, 5)
    t.ok(near(cuts[5].point[1], 10, 1e-12), "the last plane at x = 10")
    -- its length mass: L^3 / 12 about the middle, the line's own axis first
    local m = line:mass()
    t.eq(getmetatable(m), bs.LengthMass)
    t.ok(near(m.length, 10, 1e-12) and m.accuracy_met and not m.from_polyline, "mass length")
    t.ok(near(m.centroid[1], 5, 1e-12) and near(m.centroid[2], 0, 1e-12) and near(m.centroid[3], 0, 1e-12), "centroid")
    t.ok(near(m.principal_moments[1], 0) and near(m.principal_moments[2], 1000 / 12) and near(m.principal_moments[3], 1000 / 12), "principal moments")
    t.ok(near(m.inertia[2][2], 1000 / 12) and near(math.abs(m.principal_axes[1][1]), 1, 1e-12), "inertia and axes")
    -- a unit cube's face 0 along u at 0: one exact piece of length 1, isoparametric along u
    local cube = bs.Solid.cuboid(1, 1, 1)
    local iv = cube:face_iso_intervals(0, true, 0)
    t.ok(#iv >= 1 and iv[#iv][2] > iv[1][1], "iso intervals")
    local isos = bs.NurbsCurve.face_isocurves(cube, 0, true, 0, 0)
    t.eq(#isos, 1)
    t.eq(isos[1].fit_error, 0)
    t.ok(near(length(isos[1]), 1, 1e-12), "the isocurve is the face's side")
    local kind, at = isos[1]:is_isoparametric(cube, 0, 0)
    t.eq(kind, "u")
    t.ok(near(at, 0), "held v")
    t.eq(line:is_isoparametric(cube, 0), nil)
    t.eq(#bs.NurbsCurve.face_isocurves(cube, 0, true, 1e6, 0), 0)
    -- a 40 x 30 x 20 box cut at z = 3: one closed exact rectangle of length 140
    local box = bs.Solid.cuboid(40, 30, 20)
    local cut = box:section_curves({ 0, 0, 3 }, { 0, 0, 1 })
    t.eq(#cut, 1)
    t.eq(getmetatable(cut[1]), bs.SectionCurve)
    t.ok(cut[1].closed and cut[1].exact and cut[1].error == 0 and cut[1].plane == 0, "closed exact section")
    t.ok(near(length(cut[1].curve), 140), "perimeter 140")
    t.eq(#box:section_curves({ 0, 0, 50 }, { 0, 0, 1 }), 0)
    -- contours from z = -10 to 10 every 5: one loop on each of the five planes, in plane order
    local rings = box:contour_curves({ 0, 0, -10 }, { 0, 0, 10 }, 5)
    t.eq(#rings, 5)
    for k, r in ipairs(rings) do
      t.eq(r.plane, k - 1)
      t.ok(r.closed and r.exact and near(r.curve:point(r.curve.domain[1])[3], -10 + 5 * (k - 1), 1e-12), "ring " .. k)
    end
    -- every refusal by its call's own name
    for _, row in ipairs({
      { function() bs.NurbsCurve.spiral({ 0, 0, 0, 0, 0, 1 }, { 2, 0, 0 }, 1, 0) end, "nurbs_curve_spiral" },
      { function() line:length_between(0.5, 0.2) end, "nurbs_curve_length_between" },
      { function() line:point_at_normalized_length(1.5) end, "nurbs_curve_point_at_normalized_length" },
      { function() line:divide_equidistant(0) end, "nurbs_curve_divide_equidistant" },
      { function() line:divide_as_contour({ 0, 0, 0 }, { 0, 0, 0 }, 1) end, "nurbs_curve_divide_as_contour" },
      { function() line:mass(0 / 0) end, "nurbs_curve_mass" },
      { function() bs.NurbsCurve.face_isocurves(cube, 99, true, 0) end, "nurbs_curve_face_isocurves" },
      { function() cube:face_iso_intervals(99, true, 0) end, "face_iso_intervals" },
      { function() line:is_isoparametric(cube, 99) end, "nurbs_curve_is_isoparametric" },
      { function() box:section_curves({ 0, 0, 0 }, { 0, 0, 0 }) end, "solid_section_curves" },
      { function() box:contour_curves({ 0, 0, 0 }, { 0, 0, 1 }, 0) end, "solid_contour_curves" },
    }) do
      local err = t.raises(row[1], "^" .. row[2] .. ": ")
      t.ok(is_build_error(err), row[2] .. " raises a BuildError")
    end
  end)

  t.test("nurbs curve: maps by its control points, and a curve value becomes one", function()
    local c = bs.NurbsCurve({ { 0, 0, 0 }, { 1, 1, 1 }, { 2, 0, 0 } }, 2, { 1, 0.5, 1 })
    local moved = c:transform(bs.Transform.translation({ 1, 2, 3 }))
    local was, now = c:point(0.5), moved:point(0.5)
    t.ok(dist(now, { was[1] + 1, was[2] + 2, was[3] + 3 }) < 1e-12, "moved point")
    t.ok(all_near(moved.weights, c.weights, 1e-12), "weights kept")
    local line = bs.Line({ 0, 0, 0 }, { 2, 0, 0 }):to_nurbs()
    t.eq(getmetatable(line), bs.NurbsCurve)
    t.eq(line.degree, 1)
    local ld = line.domain
    t.ok(dist(line:point(0.5 * (ld[1] + ld[2])), { 1, 0, 0 }) < 1e-12, "line mid")
    local centre = { 1, 2, 3 }
    local circle = bs.Circle({ 1, 2, 3, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 3):to_nurbs()
    t.ok(circle.is_rational and circle.is_closed, "circle is rational and closed")
    local cd = circle.domain
    for k = 0, 15 do
      t.ok(math.abs(dist(circle:point(cd[1] + (cd[2] - cd[1]) * k / 16), centre) - 3) < 1e-12, "circle point " .. k)
    end
  end)

  t.test("nurbs curve: a tween list and an edge curve outlive what they came from", function()
    local a = bs.NurbsCurve({ { 0, 0, 0 }, { 3, 2, 0 }, { 6, -1, 0 }, { 10, 0, 0 } }, 3)
    local b = bs.NurbsCurve({ { 0, 1, 5 }, { 4, 4, 5 }, { 7, -3, 6 }, { 10, 1, 5 } }, 3)
    local tweens = a:tween(b, 3, "plain")
    local rim
    do
      local cyl = bs.Solid.cylinder(2.5, 4)
      for _, e in ipairs(cyl.edge_rows) do
        if e.kind == "circle" then rim = bs.NurbsCurve.from_edge(cyl, e) break end
      end
      cyl:close()
    end
    a, b = nil, nil
    for _ = 1, 4 do collectgarbage("collect") end
    t.eq(#tweens, 3)
    for _, tw in ipairs(tweens) do
      t.ok(dist(tw:point(tw.domain[1]), { 0, 0, 0 }) < 6, "tween still reads")
    end
    local x = rim:point(rim.domain[1])
    t.ok(math.abs(math.sqrt(x[1] ^ 2 + x[2] ^ 2) - 2.5) < 1e-12, "edge curve still reads")
  end)

  -- ---- Sheets from curves (the Python reference's test_surfaces_from_curves_are_sheets,
  -- test_a_curve_trims_a_hole_and_an_island_and_they_join_back, test_an_open_curve_keeps_its_left_or_right,
  -- test_six_sheets_join_into_a_box_the_kernel_measures_cuts_and_writes, test_join_sheets_sews_a_t_junction,
  -- test_trim_by_curve_and_join_refuse_by_name, test_continuity_match_and_blend,
  -- test_n_sided_patch_fills_a_pentagon_of_strips, test_fillet_surfaces_rolls_a_ball_between_two_sheets,
  -- test_fillet_rounds_a_spline_edge_at_a_constant_and_a_varying_radius). The box's STEP write is read
  -- back as the text `step_text` makes, as Python's is.

  do
    local function line(a, b) return bs.NurbsCurve({ a, b }, 1) end

    -- The rectangle `w` by `h` centred at `origin` in the plane of `x`, `y`, facing `x cross y`.
    local function rect_sheet(origin, x, y, w, h)
      local z = { x[2] * y[3] - x[3] * y[2], x[3] * y[1] - x[1] * y[3], x[1] * y[2] - x[2] * y[1] }
      return bs.Solid.face(bs.Profile.rect(w, h), { origin, x, y, z })
    end

    -- The circle of radius `r` about `centre` in its z plane: nine rational quadratic points.
    local function exact_circle(centre, r)
      local cx, cy, cz = centre[1], centre[2], centre[3]
      local s = math.sqrt(0.5)
      local ab = { { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 }, { 0, -1 }, { 1, -1 }, { 1, 0 } }
      local pts = {}
      for i, p in ipairs(ab) do pts[i] = { cx + r * p[1], cy + r * p[2], cz } end
      return bs.NurbsCurve(pts, 2, { 1, s, 1, s, 1, s, 1, s, 1 }, { 0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1 })
    end

    local function coons_square(x0, y0, x1, y1)
      local c = { { x0, y0, 0 }, { x1, y0, 0 }, { x1, y1, 0 }, { x0, y1, 0 } }
      return bs.Solid.edge_surface({ line(c[1], c[2]), line(c[2], c[3]), line(c[3], c[4]), line(c[4], c[1]) })
    end

    t.test("sheets from curves: loft, sweeps, edge and network surfaces", function()
      local c = { { -1, -1, 1 }, { 1, -1, -1 }, { 1, 1, 1 }, { -1, 1, -1 } }
      local coons = bs.Solid.edge_surface({ line(c[1], c[2]), line(c[2], c[3]), line(c[3], c[4]), line(c[4], c[1]) }, 1e-9)
      t.eq(coons.face_count, 1)
      t.eq(coons.sheet_error, 0.0)
      local loft = bs.Solid.loft_curves({ line({ 0, 0, 0 }, { 2, 0, 0 }), line({ 0, 1, 1 }, { 2, 1, -1 }) })
      t.eq(loft.face_count, 1)
      t.eq(loft.sheet_error, nil)
      t.eq(loft.patch_report, nil)
      t.eq(bs.Solid.cuboid(1, 1, 1).sheet_error, nil)
      local ring = {}
      for i = 0, 7 do
        local a = 2 * pi * i / 8
        ring[#ring + 1] = { math.cos(a), math.sin(a), 0 }
      end
      local circle = bs.NurbsCurve.through(ring, 3, true)
      local rail = line({ 0, 0, 0 }, { 0, 0, 4 })
      local tube = bs.Solid.sweep_rail(rail, { circle }, nil, nil, 1e-5)
      t.eq(tube.face_count, 1)
      t.ok(tube.sheet_error ~= nil and tube.sheet_error >= 0 and tube.sheet_error <= 1e-5, "tube error")
      t.eq(bs.Solid.sweep_rail(rail, { circle }, "rmf", nil, 1e-5).face_count, 1)
      local upright = bs.Solid.sweep_rail(rail, { circle }, "fixed", { 0, 1, 0 }, 1e-5)
      t.eq(upright.face_count, 1)
      t.ok(upright.sheet_error ~= nil, "fixed error")
      local band = bs.Solid.sweep_two_rails(line({ -1, 0, 0 }, { -1, 5, 0 }), line({ 1, 0, 0 }, { 1, 5, 0 }),
        { line({ -1, 0, 0 }, { 1, 0, 0 }) }, 1e-6)
      t.eq(band.face_count, 1)
      t.ok(band.sheet_error ~= nil, "band error")
      local us, vs = {}, {}
      for _, y in ipairs({ -1, 0.2, 1 }) do us[#us + 1] = line({ -1, y, -y }, { 1, y, y }) end
      for _, x in ipairs({ -1, 0.3, 1 }) do vs[#vs + 1] = line({ x, -1, -x }, { x, 1, x }) end
      local net = bs.Solid.network_surface(us, vs, 1e-9)
      t.eq(net.face_count, 1)
      t.ok(net.sheet_error ~= nil and net.sheet_error <= 1e-9, "net error")
      t.raises(function() bs.Solid.loft_curves({ circle }) end, "^loft_curves: ")
      t.raises(function() bs.Solid.edge_surface({ line({ 0, 0, 0 }, { 1, 0, 0 }) }) end, "^edge_surface: ")
      t.raises(function() bs.Solid.network_surface({ line({ 0, 0, 0 }, { 1, 0, 0 }) }, { line({ 0, 0, 0 }, { 0, 1, 0 }) }) end,
        "^network_surface: ")
      -- The wrapper's own refusals, in Python's words.
      local e = t.raises(function() bs.Solid.sweep_rail(rail, { circle }, "twisty") end,
        "^sweep_rail: frame is 'rmf' or 'fixed', not 'twisty'$")
      t.ok(is_build_error(e))
      t.raises(function() bs.Solid.loft_curves({ circle, 5 }) end, "expected a NurbsCurve")
    end)

    t.test("sweep_along: sweep_along, pipe_along and loft_along close into solids", function()
      local function square()
        return bs.NurbsCurve({ { 1, 1, 0 }, { -1, 1, 0 }, { -1, -1, 0 }, { 1, -1, 0 }, { 1, 1, 0 } }, 1, nil,
          { 0, 0, 0.25, 0.5, 0.75, 1, 1 })
      end
      local rail = line({ 0, 0, 0 }, { 0, 0, 10 })
      local twisted = bs.Solid.sweep_along(rail, { square() }, nil, '{"twist": 1.5707963267948966}')
      t.eq(twisted.face_count, 3)
      t.near(twisted:mass().volume, 40, 40e-6, "twisted volume")
      local flared = bs.Solid.sweep_along(rail, { square() }, nil, '{"scale": 2}', 1e-6)
      t.near(flared:mass().volume, 280 / 3, 280 / 3 * 1e-6, "flared volume")
      t.eq(bs.Solid.sweep_along(rail, { square() }, nil, '{"solid": false}').face_count, 1)
      local hollow = bs.Solid.pipe_along(rail, 1, 0.25, '{"section": "square"}')
      t.eq(hollow.face_count, 4)
      t.near(hollow:mass().volume, 17.5, 17.5e-6, "hollow volume")
      local pyramid = bs.Solid.loft_along({ square() }, nil, nil, '{"degree": 1, "end": {"condition": "point", "point": [0, 0, 3]}}')
      t.eq(pyramid.face_count, 2)
      t.eq(pyramid.sheet_error, 0.0)
      t.near(pyramid:mass().volume, 4, 4e-6, "pyramid volume")
      t.ok(is_build_error(t.raises(function() bs.Solid.sweep_along(rail, { square() }, nil, '{"frame": "frenet"}') end, "^sweep_along: ")))
      t.raises(function() bs.Solid.pipe_along(rail, 1, 1) end, "^pipe_along: ")
      t.raises(function() bs.Solid.loft_along({ square() }, {}, nil, '{"closed": true, "end": "normal"}') end, "^loft_along: ")
      t.raises(function() bs.Solid.sweep_along(rail, { square() }, nil, { twist = 90 }) end, "^sweep_along: options_json must be JSON text")
    end)

    t.test("varsweep: a sketch re-solved along a path", function()
      local function rect(width, h)
        return '{"entities": [{"id": "p0", "point": [0, 0]}, {"id": "p1", "point": [2, 0]}, {"id": "p2", "point": [2, 1]}, {"id": "p3", "point": [0, 1]}, '
          .. '{"id": "l4", "line": ["p0", "p1"]}, {"id": "l5", "line": ["p1", "p2"]}, {"id": "l6", "line": ["p2", "p3"]}, {"id": "l7", "line": ["p3", "p0"]}], '
          .. '"constraints": [{"kind": "fix", "entity": "p0"}, {"kind": "horizontal", "a": "p0", "b": "p1"}, {"kind": "horizontal", "a": "p3", "b": "p2"}, '
          .. '{"kind": "vertical", "a": "p1", "b": "p2"}, {"kind": "vertical", "a": "p0", "b": "p3"}, ' .. width
          .. '{"kind": "vertical_distance", "a": "p1", "b": "p2", "value": ' .. h .. '}]}'
      end
      local path = line({ 0, 0, 0 }, { 0, 0, 10 })
      local grown = bs.Solid.varsweep(path, rect('{"kind": "horizontal_distance", "a": "p0", "b": "p1", "value": "=2 + 2 * s"}, ', 2), nil, nil, 1e-6)
      t.eq(grown.face_count, 3)
      t.near(grown:mass().volume, 60, 60e-6, "grown volume")
      local guided = bs.Solid.varsweep(path, rect('', 1), { line({ 2, 0, 0 }, { 4, 0, 10 }) }, '{"guide_points": ["p1"]}', 1e-6)
      t.near(guided:mass().volume, 30, 30e-6, "guided volume")
      local circle = '{"entities": [{"id": "p0", "point": [0, 0]}, {"id": "c1", "circle": ["p0", 1]}], "constraints": [{"kind": "fix", "entity": "p0"}, {"kind": "radius", "circle": "c1", "value": "=1 - 2 * s"}]}'
      t.raises(function() bs.Solid.varsweep(path, circle) end, "^varsweep: at s = ")
    end)

    t.test("sheets from curves: a curve trims a hole and an island and they join back", function()
      local sheet = rect_sheet({ 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, 20, 20)
      local ring = exact_circle({ 1, -2, 0 }, 5)
      local holed = sheet:trim_by_curve(ring, "outside", { 0, 0, -1 }, 0.01)
      local island = sheet:trim_by_curve(ring, "inside", nil, 0.01)
      t.ok(math.abs(island:mass().area - 25 * pi) < 1e-6, "island area")
      t.ok(math.abs(holed:mass().area - (400 - 25 * pi)) < 1e-6, "holed area")
      t.eq(sheet:split_by_curve(ring, nil, 0.01).face_count, 2)
      local back, report = bs.Solid.join_sheets({ holed, island })
      t.ok(report.sewn >= 1, "sewn")
      t.eq(report.naked_after, report.naked_before - 2 * report.sewn)
      t.eq(report.closed, false)
      t.eq(back.face_count, 2)
      t.ok(tostring(report):find("JoinReport(sewn=", 1, true) ~= nil, tostring(report))
      t.eq(getmetatable(report), bs.JoinReport)
    end)

    t.test("sheets from curves: an open curve keeps its left or right", function()
      local sheet = rect_sheet({ 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, 20, 20)
      local ln = bs.NurbsCurve.through({ { -5, 1, 0 }, { 5, 1, 0 } }, 1)
      local left = sheet:trim_by_curve(ln, "left", { 0, 0, 1 }, 0.01)
      local right = sheet:trim_by_curve(ln, "right", { 0, 0, 1 }, 0.01)
      t.ok(math.abs(left:mass().area - 180) < 1e-9, "left")
      t.ok(math.abs(right:mass().area - 220) < 1e-9, "right")
      t.ok(math.abs(sheet:trim_by_curve(ln, "inside", { 0, 0, -1 }, 0.01):mass().area - 220) < 1e-9, "inside, flipped")
    end)

    t.test("sheets from curves: six sheets join into a box the kernel measures, cuts and writes", function()
      local x, y, z = { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }
      local faces = { rect_sheet({ 5, 10, 0 }, x, y, 10, 20), rect_sheet({ 5, 10, 30 }, x, y, 10, 20),
        rect_sheet({ 0, 10, 15 }, y, z, 20, 30), rect_sheet({ 10, 10, 15 }, y, z, 20, 30),
        rect_sheet({ 5, 0, 15 }, z, x, 30, 10), rect_sheet({ 5, 20, 15 }, x, z, 10, 30) }
      local box, report = bs.Solid.join_sheets(faces)
      t.eq(report.sewn, 12)
      t.eq(report.naked_before, 24)
      t.eq(report.naked_after, 0)
      t.eq(report.turned, 4)
      t.eq(report.closed, true)
      local m = box:mass()
      t.ok(m.closed, "closed")
      t.ok(math.abs(m.volume - 6000) < 1e-6, "volume")
      local bored = box:cut(bs.Solid.cylinder(2, 50):translate(5, 10, -10), 0.01)
      t.ok(math.abs(bored:mass().volume - (6000 - pi * 4 * 30)) < 0.05, "bored")
      t.ok(box:step_text():find("CLOSED_SHELL", 1, true) ~= nil, "step text")
      -- Two of the faces, one moved a thousandth away: sewn only at a tolerance that covers it.
      local moved = faces[4]:translate(0, 0, 1e-3)
      local _, apart = bs.Solid.join_sheets({ faces[2], moved })
      local _, loose = bs.Solid.join_sheets({ faces[2], moved }, 2e-3)
      t.eq(apart.sewn, 0)
      t.eq(loose.sewn, 1)
      t.ok(math.abs(loose.worst_gap - 1e-3) < 1e-9, "worst gap")
    end)

    t.test("sheets from curves: join_sheets sews a T-junction", function()
      local big, a, b = coons_square(0, 0, 2, 1), coons_square(0, 1, 1, 2), coons_square(1, 1, 2, 2)
      local _, exact = bs.Solid.join_sheets({ big, a, b })
      t.eq(exact.sewn, 1)
      local shell, report = bs.Solid.join_sheets({ big, a, b }, 1e-3)
      t.eq(report.sewn, 3)
      t.eq(report.naked_before, 13)
      t.eq(report.naked_after, 7)
      t.eq(report.closed, false)
      t.eq(shell.face_count, 3)
    end)

    t.test("fill_cells: six crossing sheets bound one cube", function()
      local square, sheets = bs.Profile.rect(4, 4), {}
      for _, s in ipairs({ -1, 1 }) do
        sheets[#sheets + 1] = bs.Solid.face(square, bs.Frame.yz({ s, 0, 0 }))
        sheets[#sheets + 1] = bs.Solid.face(square, bs.Frame.xz({ 0, s, 0 }))
        sheets[#sheets + 1] = bs.Solid.face(square, bs.Frame.xy({ 0, 0, s }))
      end
      local cube = bs.Solid.fill_cells(sheets)
      t.eq(#cube:lumps(), 1)
      t.near(cube:mass().volume, 8, 8e-6, "volume")
      t.raises(function() bs.Solid.fill_cells({}) end, "^fill_cells: no bodies")
      t.raises(function() bs.Solid.fill_cells(sheets, { { 5, 0, 0 } }) end, "^fill_cells: ")
    end)

    t.test("sheet_tool: a curved sheet splits, trims and imprints", function()
      -- the open wall of a cylinder of radius 1.2 about x = 1, z from -2 to 2: through the box
      -- [-1, 1]^3 by its faces y = -1 and y = 1
      local r = 1.2
      local function rel(got, want, tol, what) t.near(got, want, tol * math.abs(want), what) end
      local tube = bs.Solid.cylinder(r, 4):translate(1, 0, -2)
      local face = 0
      while math.abs(tube:face_frame(face)[12]) >= 0.5 do face = face + 1 end
      local wall = tube:face_sheet(face)
      local box = bs.Solid.cuboid(2, 2, 2)
      local pieces = box:split_by_sheet(wall)
      t.eq(#pieces, 2)
      local v1, v2 = pieces[1]:mass().volume, pieces[2]:mass().volume
      local inside = 2 * (math.sqrt(0.44) + r * r * math.asin(1 / r))
      rel(v1 + v2, 8, 1e-6, "volumes")
      t.ok(math.abs(v1 - inside) <= 1e-5 * inside or math.abs(v2 - inside) <= 1e-5 * inside, ("%s, %s holds %s"):format(v1, v2, inside))
      t.raises(function() box:split_by_sheet(wall:translate(10, 0, 0)) end, "^split_by_sheet: .*extend")
      local split = box:split_faces_by_sheet(wall)
      t.eq(#split:lumps(), 1)
      t.ok(split.face_count > 6, "faces " .. split.face_count)
      rel(split:mass().volume, 8, 1e-9, "split volume")
      t.eq(box:split_faces_by_plane(bs.Frame.xy({ 0, 0, 0.25 })).face_count, 10)
      local a, b = box:imprint_bodies(box:translate(1, 0.5, 0.25))
      t.ok(a.face_count > 6 and b.face_count > 6, ("faces %d, %d"):format(a.face_count, b.face_count))
      rel(a:mass().volume, 8, 1e-9, "imprinted volume")
      -- a square 6 across at z = 0 trimmed by the wall: the disc inside, or the rest
      local square = bs.Solid.face(bs.Profile.rect(6, 6), bs.Frame.xy({ 0, 0, 0 }))
      local disc = square:trim_by_sheet(wall, nil, { 1, 0, 0 })
      rel(disc:mass().area, math.pi * r * r, 1e-5, "disc")
      rel(square:trim_by_sheet(wall, "front"):mass().area + square:trim_by_sheet(wall, "back"):mass().area, 36, 1e-6, "front + back")
      t.raises(function() square:trim_by_sheet(wall, "up") end, "^trim_by_sheet: keep must be 'front' or 'back'")
      local ta, tb = square:mutual_trim(wall, nil, { 1, 0, 0 }, nil, { 1, 1, 1.5 })
      rel(ta:mass().area, math.pi * r * r, 1e-5, "trimmed square")
      rel(tb:mass().area, 4 * math.pi * r, 1e-5, "trimmed wall")
    end)

    -- topology ops: the gluer, compsolids, curves against a solid, periodic shapes, mixed solid x
    -- sheet booleans and the fuzzy value (Python's TestTopologyOps, trimmed)
    t.test("topology_ops: glue drops the shared face, compsolid keeps it as a wall", function()
      local function box(x0, x1) return bs.Solid.cuboid(x1 - x0, 1, 1):translate((x0 + x1) / 2, 0.5, 0.5) end
      local a, b = box(0, 1), box(1, 3)
      local glued = bs.Solid.glue({ a, b }, 1e-7)
      t.eq(glued.face_count, 10)
      t.near(glued:mass().volume, 3, 1e-9, "glued volume")
      t.eq(glued:cell_count(), 1)
      local cs = bs.Solid.compsolid({ a, b }, 1e-7)
      t.eq(cs.face_count, 11)
      t.eq(cs:cell_count(), 2)
      local volumes = {}
      for i, c in ipairs(cs:cells()) do volumes[i] = c:mass().volume end
      table.sort(volumes)
      t.eq(#volumes, 2)
      t.near(volumes[1], 1, 1e-9, "cell 1")
      t.near(volumes[2], 2, 1e-9, "cell 2")
      t.raises(function() cs:cell(2) end, "^cell: ")
      t.raises(function() bs.Solid.glue({ a, box(5, 6) }, 1e-7) end, "share no whole face")
      local whole = bs.Solid.compound({ a, b, box(10, 11) })
      t.eq(whole.face_count, 18)
      t.eq(#whole:lumps(), 3, "the touching pair stays two bodies")
      t.near(whole:mass().volume, 4, 1e-9, "compound volume")
      t.raises(function() bs.Solid.compound({}) end, "^compound: no solids")
    end)

    t.test("topology_ops: curves_boolean keeps a line inside or outside a cube", function()
      local box = bs.Solid.cuboid(2, 2, 2)
      local line = bs.NurbsCurve({ { -3, 0, 0 }, { 3, 0, 0 } }, 1)
      local inner = box:curves_boolean({ line }, "common", 1e-7)
      t.eq(#inner, 1)
      t.near(inner[1]:length().length, 2, 1e-6, "inner length")
      local total = 0
      for _, c in ipairs(box:curves_boolean({ line }, "cut", 1e-7)) do total = total + c:length().length end
      t.near(total, 4, 1e-6, "outer length")
      t.raises(function() box:curves_boolean({ line }, "xor") end, "^curves_boolean: op must be")
      t.raises(function() box:curves_boolean({ bs.NurbsCurve({ { -3, 5, 0 }, { 3, 5, 0 } }, 1) }, "common") end, "^curves_boolean: ")
    end)

    t.test("topology_ops: make_periodic trims a bar to one period, repeat lays it out again", function()
      local bar = bs.Solid.cuboid(6, 1, 1)
      local cell = bar:make_periodic({ 2, 0, 0 }, { 0, 0, 0 }, 1e-6)
      t.near(cell:mass().volume, 2, 1e-9, "cell volume")
      local row = cell:repeat_({ 2, 0, 0 }, { 3, 1, 1 }, 1e-6)
      t.eq(row.face_count, 14)
      t.near(row:mass().volume, 6, 1e-9, "row volume")
      t.eq(cell["repeat"](cell, { 2, 0, 0 }, { 3, 1, 1 }, 1e-6).face_count, 14)
      t.raises(function() bar:make_periodic({ 0, 0, 0 }) end, "^make_periodic: ")
      t.raises(function() cell:repeat_({ 2, 0, 0 }, { 0, 1, 1 }) end, "^repeat: ")
    end)

    t.test("topology_ops: a solid against a sheet, and the fuzzy value", function()
      local box = bs.Solid.cuboid(2, 2, 2)
      local sheet = bs.Solid.face(bs.Profile.rect(4, 4), bs.Frame.xy())
      t.near(box:common(sheet, 1e-6):mass().area, 4, 1e-6, "common area")
      local halves = box:cut(sheet, 1e-6):lumps()
      t.eq(#halves, 2)
      for i, h in ipairs(halves) do t.near(h:mass().volume, 4, 1e-6, "half " .. i) end
      local a = bs.Solid.cuboid(1, 1, 1):translate(0.5, 0.5, 0.5)
      local b = bs.Solid.cuboid(1 - 1e-4, 1, 1):translate((3 + 1e-4) / 2, 0.5, 0.5)
      bs.set_option("boolean.fuzzy_value", 1e-3)
      local ok, err = pcall(function() return #a:join(b, 1e-6):lumps() end)
      bs.set_option("boolean.fuzzy_value", 0)
      if not ok then error(err, 0) end
      t.eq(err, 1)
      t.eq(#a:join(b, 1e-6):lumps(), 2)
    end)

    t.test("sheets from curves: recess sets a square window into a flat sheet", function()
      local sheet = rect_sheet({ 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, 20, 20)
      local square = bs.NurbsCurve.through({ { -5, -5, 0 }, { 5, -5, 0 }, { 5, 5, 0 }, { -5, 5, 0 }, { -5, -5, 0 } }, 1)
      local window, faces = sheet:recess(square, 3, 0, 0, true, 0.01)
      t.eq(table.concat(faces, ","), "1,0,4,1")
      t.eq(window.face_count, 6)
    end)

    t.test("sheets from curves: mirror_join squares a half roof to its mirror", function()
      -- Half a roof domed both ways, lofted out from the centre plane y = 0, leaning as it leaves
      -- the plane: mirrored as it is, the seam is a crease; squared first, it is smooth.
      local sections = {}
      for _, y in ipairs({ 0, 10, 20, 30 }) do
        local row = {}
        for x = 0, 80, 10 do
          row[#row + 1] = { x, y, 20 * math.sin(math.pi * x / 80) - 0.01 * y * y + 0.05 * y + 0.002 * x * y }
        end
        sections[#sections + 1] = bs.NurbsCurve.through(row)
      end
      local half = bs.Solid.loft_curves(sections)
      local plane = { 0, 0, 0, 1, 0, 0, 0, 0, -1, 0, 1, 0 }
      local creased, r = half:mirror_join(plane, 0, 0.01)
      t.eq(("%d %d %d %g"):format(creased.face_count, r.seams, r.squared, r.moved), "2 1 0 0")
      t.ok(r.gap < 1e-9 and r.angle > math.rad(5) and r.curvature > 1e-4, tostring(r))
      local smooth, s = half:mirror_join(plane, 0.5, 0.01)
      t.eq(("%d %d %d %d"):format(smooth.face_count, s.seams, s.squared, s.naked), "2 1 1 6")
      t.ok(s.moved > 0 and s.gap < 1e-9 and s.angle < 1e-9 and s.curvature < 1e-9, tostring(s))
      -- Only the first two rows moved: the body is near twice the half.
      local body, one = smooth:mass().area, half:mass().area
      t.ok(math.abs(body - 2 * one) < 0.01 * one, body .. " against " .. one)
      t.raises(function() smooth:mirror_join(plane) end, "^mirror_join: the half lies on both sides of the plane")
    end)

    t.test("holes, ribs and webs, patterns: drill, pattern, rib and web pinned to literals", function()
      local function rows(tr)
        local r = {}
        for i = 1, 16 do r[i] = tr[i] end
        return r
      end
      -- A hole through a block, down from its top face.
      local blk = bs.Solid.cuboid(40, 30, 20):translate(20, 15, 10)
      local holed, hr = blk:hole({ 10, 15, 20 }, 4)
      t.near(holed:mass().volume, 24000 - 80 * pi, 1e-6 * 24000, "hole volume")
      t.eq(holed.face_count, 7)
      t.eq(("%d %d %d"):format(hr.holes, hr.faces_added, #hr.bottoms), "1 1 1")
      t.near(hr.bottoms[1], 20, 1e-9, "hole bottom")
      t.ok(getmetatable(hr) == bs.HoleReport, tostring(hr))
      t.ok(blk:hole_tool({ 10, 15, 20 }, 4):mass().volume > 80 * pi)
      -- Twelve holes cut into a plate by one pattern of features.
      local plate = bs.Solid.cuboid(100, 60, 10):translate(50, 30, 5)
      local tool = bs.Solid.cylinder(3, 30):translate(10, 10, -10)
      local grid = bs.Pattern.rectangular({ 1, 0, 0 }, 4, 20, { 0, 1, 0 }, 3, 20)
      t.eq(#grid, 12)
      local drilled, pr = plate:pattern_feature(tool, "cut", grid)
      t.near(drilled:mass().volume, 60000 - 1080 * pi, 1e-6 * 60000, "pattern_feature volume")
      t.eq(("%d %d %d"):format(pr.instances, pr.booleans, pr.missed), "12 1 0")
      t.ok(getmetatable(pr) == bs.PatternReport, tostring(pr))
      -- The placements themselves, row-major.
      local row = bs.Pattern.rectangular({ 1, 0, 0 }, 3, 10)
      t.eq(#row, 3)
      t.ok(getmetatable(row[1]) == bs.Transform)
      t.ok(same(rows(row[1]), { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 }), table.concat(rows(row[1]), " "))
      t.ok(same(rows(row[2]), { 1, 0, 0, 10, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 }), table.concat(rows(row[2]), " "))
      local two = bs.Pattern.rectangular({ 1, 0, 0 }, 2, 8)
      local bodies, br = blk:pattern({ two[1], two[2] })
      t.eq(("%d %d"):format(br.instances, br.booleans), "2 1")
      t.near(bodies:mass().volume, 28800, 1e-6 * 28800, "pattern volume")
      local ring = bs.Pattern.circular({ 0, 0, 0 }, { 0, 0, 1 }, 6)
      t.eq(#ring, 6)
      t.near(ring[2][1], 0.5, 1e-12, "circular cos 60")
      local along = bs.Pattern.along(bs.NurbsCurve.through({ { 0, 0, 0 }, { 30, 0, 0 } }, 1), 4)
      t.eq(#along, 4)
      t.near(along[4][4], 30, 1e-9, "along translation")
      -- The mirror placements: the identity and the reflection across the YZ plane at x = 5.
      local at5 = { 5, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0 }
      local pair = bs.Pattern.mirror(at5)
      t.eq(#pair, 2)
      t.ok(same(rows(pair[1]), rows(bs.Transform.identity())), table.concat(rows(pair[1]), " "))
      local image = pair[2]:point({ 7, 1, 2 })
      t.near(image[1], 3, 1e-12, "mirror x")
      t.near(image[2], 1, 1e-12, "mirror y")
      t.near(image[3], 2, 1e-12, "mirror z")
      local yz = { 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0 }
      t.ok(same(rows(bs.Pattern.mirror(yz)[2]), rows(bs.Transform.mirror(yz))), "Pattern.mirror at the origin is Transform.mirror")
      t.raises(function() bs.Pattern.mirror({ 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0 }) end, "^pattern_mirror: the plane's normal is zero")
      -- A rib in the corner of an L, across its diagonal.
      local l = bs.Solid.cuboid(40, 30, 5):translate(20, 15, 2.5):join(bs.Solid.cuboid(5, 30, 40):translate(2.5, 15, 20))
      t.near(l:mass().volume, 11250, 1e-6 * 11250, "L volume")
      local diag = bs.NurbsCurve.through({ { 30, 15, 5 }, { 5, 15, 30 } }, 1)
      local plane = { 0, 15, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0 }
      t.near(l:rib(diag, plane, 4):mass().volume, 11250 + 1250, 1e-6 * 12500, "rib volume")
      t.near(l:rib_tool(diag, plane, 4, { side = "front" }):mass().volume, 1250, 1e-6 * 1250, "rib_tool volume")
      -- A revolved rib on a hub: a 30-degree gusset between the flange and the boss (Pappus).
      local hub = bs.Solid.cylinder(20, 10):join(bs.Solid.cylinder(5, 30))
      local flank = bs.NurbsCurve.through({ { 15, 0, 10 }, { 5, 0, 25 } }, 1)
      local gusset = 75 * 25 / 3 * pi / 6
      t.near(hub:rib_revolved(flank, { 0, 0, 0 }, { 0, 0, 1 }, pi / 6):mass().volume - hub:mass().volume, gusset, 1e-3 * gusset,
        "rib_revolved added")
      t.near(hub:rib_revolved_tool(flank, { 0, 0, 0 }, { 0, 0, 1 }, pi / 6):mass().volume, gusset, 1e-3 * gusset,
        "rib_revolved_tool volume")
      t.raises(function() hub:rib_revolved(flank, { 0, 0, 0 }, { 0, 0, 1 }, 0) end, "^rib_revolved: angle 0 is not in %(0, 2 pi%)")
      -- A web across an open tray, down from its rim to the floor.
      local tray = bs.Solid.cuboid(60, 40, 20):translate(30, 20, 10):cut(bs.Solid.cuboid(56, 36, 18):translate(30, 20, 11))
      local down = { 0, 0, 10, 1, 0, 0, 0, -1, 0, 0, 0, -1 }
      local line = bs.NurbsCurve.through({ { 10, 20, 10 }, { 50, 20, 10 } }, 1)
      local webbed = tray:web({ line }, down, 3)
      t.near(webbed:mass().volume - tray:mass().volume, 1344, 1e-6 * 1344, "web volume")
      t.ok(tray:web_tool(line, down, 3, { depth = 6 }):mass().volume > 0)
      -- Refusals, in the library's words, and the wrapper's own for a choice it does not know.
      t.raises(function() blk:hole({ 10, 15, 20 }, 0) end, "^hole: diameter 0 is not positive and finite")
      t.raises(function() bs.Pattern.rectangular({ 1, 0, 0 }, 0, 10) end, "^pattern_rectangular: count1 is 0")
      t.raises(function() blk:hole({ 10, 15, 20 }, 4, { extent = "deep" }) end, "^hole: extent 'deep' is not one of")
      t.raises(function() blk:hole({ 10, 15, 20 }, 4, { dept = 5 }) end, "^hole: opts has no 'dept'")
    end)

    t.test("threads: the size table, an M10 on a rod, a tapped M8 and a cosmetic round trip pinned to literals", function()
      -- The size table.
      local sizes = bs.thread_sizes()
      t.eq(#sizes, 128)
      local unf = sizes[108]
      t.eq(("%s|%s|%s|%s"):format(sizes[1].designation, unf.designation, unf.size, unf.family), "M1|1-1/2-12 UNF|1-1/2|unf")
      t.near(unf.clearance.medium, 1.5312 * 25.4, 1e-9, "1-1/2-12 UNF medium clearance")
      local last = sizes[#sizes]
      t.eq(("%s|%s"):format(last.designation, last.family), "R2|bspt")
      t.eq(next(last.clearance), nil)
      t.eq(bs.thread_size("1/2 NPT").family, "npt")
      local m10 = bs.thread_size("M10")
      t.ok(getmetatable(m10) == bs.ThreadSize, tostring(m10))
      t.eq(("%s|%s|%s"):format(m10.family, m10.designation, m10.size), "iso_metric_coarse|M10|M10")
      t.eq(m10.major, 10)
      t.eq(m10.pitch, 1.5)
      t.eq(m10.tap_drill, 8.5)
      t.near(m10.minor, 10 - 1.25 * math.sqrt(3) / 2 * 1.5, 1e-12, "minor")
      t.eq(("%.6g %.6g %.6g"):format(m10.clearance.fine, m10.clearance.medium, m10.clearance.coarse), "10.5 11 12")
      t.eq(bs.thread_size("1/4-20").designation, "1/4-20 UNC")
      t.eq(bs.thread_size("m10 x 1.25").designation, "M10x1.25")
      t.raises(function() bs.thread_size("M7x9") end, '^thread_size_find: "M7x9" is not a size in the table$')
      -- An M10 the rod's whole length: P1's analytic groove, measured to 1e-4.
      local rod = bs.Solid.cylinder(5, 12)
      local cyl = 0
      while rod:face_kind(cyl) ~= "cylinder" do cyl = cyl + 1 end
      local threaded, tr = rod:thread(cyl, "M10")
      t.near(pi * 25 * 12 - threaded:mass(1e-4).volume, 160.77942917686894, 1e-4 * 160.77942917686894, "thread removed")
      t.ok(getmetatable(tr) == bs.ThreadReport, tostring(tr))
      t.eq(tr.internal, false)
      t.eq(tr.major, 10)
      t.eq(tr.pitch, 1.5)
      t.near(tr.length, 12, 1e-9, "length")
      t.near(tr.turns, 10, 1e-9, "turns")
      t.near(tr.start[3], 0, 1e-9, "start")
      t.near(tr.direction[3], 1, 1e-9, "direction")
      t.ok(tr.faces_added > 0)
      t.ok(rod:thread_tool(cyl, m10):mass().volume > 0)
      -- A tapped M8 through hole, modelled and not.
      local blk = bs.Solid.cuboid(40, 30, 20):translate(20, 15, 10)
      local tapped, hr = blk:hole({ 10, 15, 20 }, 0, { thread = "M8" })
      t.near(24000 - tapped:mass(1e-4).volume, 833.1391195130168, 1e-4 * 833.1391195130168, "tapped hole removed")
      t.eq(hr.holes, 1)
      t.eq(#hr.thread_depths, 1)
      t.near(hr.thread_depths[1], 20, 1e-9, "thread depth")
      local bare = blk:hole({ 10, 15, 20 }, 0, { thread = bs.thread_size("M8"), thread_modelled = false })
      local recs = bare:thread_records()
      t.eq(#recs, 1)
      local r8 = recs[1][2]
      t.eq(("%s %.6g %.6g %s %s"):format(r8.designation, r8.major, r8.pitch, tostring(r8.internal), tostring(r8.left_handed)), "M8 8 1.25 true false")
      t.near(r8.length, 20, 1e-9, "record length")
      t.ok(blk:hole_tool({ 10, 15, 20 }, 0, { thread = "M8" }):mass().volume > 0)
      t.raises(function() blk:hole({ 10, 15, 20 }, 9, { thread = "M8" }) end,
        "^hole_threaded: the diameter 9 is not in the thread's band %[6%.491, 7%.188%]$")
      -- A cosmetic thread round-trips through the face's attributes.
      local marked = rod:cosmetic_thread(cyl, "m10", { length = 8, offset = 1, reverse = true, left_handed = true })
      t.eq(marked.face_count, rod.face_count)
      local rec = marked:thread_record(cyl)
      t.ok(getmetatable(rec) == bs.ThreadRecord, tostring(rec))
      t.eq(("%s %.6g %.6g %.6g %.6g %s %s %s"):format(rec.designation, rec.major, rec.pitch, rec.length, rec.offset, tostring(rec.internal),
        tostring(rec.left_handed), tostring(rec.reverse)), "M10 10 1.5 8 1 false true true")
      t.eq(#marked:thread_records(), 1)
      t.eq(marked:thread_records()[1][1], cyl)
      t.eq(rod:thread_record(cyl), nil)
      -- Refusals, in the library's words.
      t.raises(function() rod:thread_record(3) end, "^thread_record: face 3 is not one of the solid's 3$")
      t.raises(function() rod:thread(cyl) end, "^thread: neither a size nor a pitch is given$")
      t.raises(function() rod:thread_tool(cyl, "M10", { length = 6, offset = 8 }) end,
        "^thread_tool: offset 8 and length 6 run past the face's length 12$")
    end)

    t.test("threads: a two-start M10 and its record", function()
      local rod = bs.Solid.cylinder(5, 12)
      local cyl = 0
      while rod:face_kind(cyl) ~= "cylinder" do cyl = cyl + 1 end
      local out = rod:thread(cyl, "M10", { starts = 2 })
      local removed = pi * 25 * 12 - out:mass(1e-4).volume
      t.near(removed, 160.78, 0.02 * 160.78, "two-start removed")
      local rec = rod:cosmetic_thread(cyl, "M10", { starts = 3 }):thread_record(cyl)
      t.eq(rec.starts, 3)
      t.eq(rec.taper, 0)
      t.eq(rod:cosmetic_thread(cyl, "M10"):thread_record(cyl).starts, 1)
      t.raises(function() rod:thread(cyl, "M10", { starts = 0 }) end, "^thread: starts 0 is not a whole number from 1 to 255$")
    end)

    t.test("emboss: a square raised and sunk on a can, a line wrapped, a ring scribed", function()
      local can = bs.Solid.cylinder(10, 30)
      local f = 0
      while can:face_kind(f) ~= "cylinder" do f = f + 1 end
      local square = bs.Profile.rect(12, 8)
      local base = can:mass().volume
      local raised, r = can:emboss(f, square, 1.5, { anchor = { 0, 10, 15 } })
      t.ok(getmetatable(r) == bs.EmbossReport, tostring(r))
      t.eq(r.kind, "exact")
      t.eq(("%.9g %.9g %.9g"):format(r.stretch[1], r.stretch[2], r.stretch[3]), "1 1 1")
      t.ok(r.faces_added >= 5, tostring(r))
      local gain = 12 * 8 * (1.5 + 1.5 ^ 2 / 20)
      t.near(raised:mass().volume - base, gain, 2e-3 * gain, "emboss gain")
      local sunk = can:emboss(f, square, -1.5, { anchor = { 0, 10, 15 } })
      local loss = 12 * 8 * (1.5 - 1.5 ^ 2 / 20)
      t.near(base - sunk:mass().volume, loss, 2e-3 * loss, "emboss loss")
      local line = bs.NurbsCurve.through({ { -12, -6, 0 }, { 14, 9, 0 } }, 1)
      local wrapped, w = can:wrap_curve(f, line, { anchor = { 0, 10, 15 } })
      t.ok(getmetatable(w) == bs.WrapReport, tostring(w))
      t.eq(w.kind, "exact")
      t.near(wrapped:length().length, math.sqrt(26 ^ 2 + 15 ^ 2), 1e-4 * math.sqrt(26 ^ 2 + 15 ^ 2), "wrapped length")
      local ring = bs.NurbsCurve.through({ { -5, -3, 0 }, { 5, -3, 0 }, { 5, 3, 0 }, { -5, 3, 0 }, { -5, -3, 0 } }, 1)
      local scribed = can:scribe(f, ring, { anchor = { 0, 10, 15 } })
      t.eq(scribed.face_count, can.face_count + 1)
      local sheet, sr = can:wrap_profiles(f, square, { anchor = { 0, 10, 15 } })
      t.eq(sheet.face_count, 1)
      t.eq(sr.kind, "exact")
      local plane = { { 30, 0, 15 }, { 0, 1, 0 }, { 0, 0, 1 }, { 1, 0, 0 } }
      local _, p = can:emboss_tool(f, square, 1.0, { plane = plane, direction = { -1, 0, 0 } })
      t.eq(p.kind, "projected")
      t.raises(function() can:emboss(f, square, 1.0, { anchor = { 0, 10, 15 }, plane = plane }) end, "^emboss: an anchor is")
      t.raises(function() can:emboss(f, square, 0.0) end, "^emboss: height 0 is not a length")
    end)

    t.test("indent: a ball presses a plate", function()
      local plate = bs.Solid.cuboid(40, 40, 2):translate(0, 0, 1)
      local ball = bs.Solid.sphere(5):translate(0, 0, 4)
      local out, r = plate:indent(ball, 0.5, 1.0, { direction = { 0, 0, -1 } })
      t.ok(getmetatable(r) == bs.IndentReport, tostring(r))
      t.eq(r.bulges, 1)
      t.eq(r.dropped, 1)
      t.near(r.direction[3], -1, 1e-12, "press direction")
      local function cap(rr, h) return pi * h * h * (3 * rr - h) / 3 end
      local want = 3200 - (cap(5.5, 3.5) - cap(5.5, 1.5)) + (cap(6.5, 2.5) - cap(5.5, 1.5))
      t.near(out:mass().volume, want, 2e-3 * want, "indented volume")
    end)

    t.test("hole_stack: an advanced hole with a far-side counterbore, a tapped stack", function()
      local plate = bs.Solid.cuboid(40, 40, 20):translate(0, 0, -10)
      local E = bs.HoleElement
      local near = { E.bore(12, 5), E.bore(6.6) }
      local far = { E.bore(10, 3) }
      local out, r = plate:hole_stack({ 0, 0, 0 }, near, far, { direction = { 0, 0, -1 } })
      t.ok(getmetatable(r) == bs.StackReport, tostring(r))
      t.eq(r.holes, 1)
      t.eq(#r.exits, 1)
      t.near(r.exits[1], 20, 1e-9, "exit")
      local removed = pi * (36 * 5 + 3.3 ^ 2 * 12 + 25 * 3)
      t.near(plate:mass().volume - out:mass().volume, removed, 1e-6 * removed, "stack removed")
      t.ok(plate:hole_stack_tool({ 0, 0, 0 }, near, far, { direction = { 0, 0, -1 } }):mass().volume > 0)
      local tapped = plate:hole_stack({ 0, 0, 0 }, { E.tapped("M8", 8), E.bore(6) }, { E.tapped("1/8-27 NPT", 6) },
        { direction = { 0, 0, -1 } })
      t.ok(tapped:mass().volume < plate:mass().volume)
      t.eq(E.countersink(10).numbers[4], pi / 2)
      t.eq(E.taper(8, 0.1, 4).numbers[1], 2)
      t.eq(E.tapped("M8", nil, { starts = 2, left_handed = true }).numbers[7], 2 * 256 + 1)
      t.raises(function() plate:hole_stack({ 0, 0, 0 }, { E.bore(6) }, far, { direction = { 0, 0, -1 }, extent = "blind", depth = 5 }) end,
        "^hole_stack: a blind hole has no far side")
      t.raises(function() plate:hole_stack({ 0, 0, 0 }, { 6 }) end, "^hole_stack: a stack element is a HoleElement")
    end)

    t.test("sheets from curves: a ring on a square offsets, splits and parts with a panel gap", function()
      local sq = rect_sheet({ 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, 40, 40)
      local pts = {}
      for i = 0, 47 do
        local a = 2 * math.pi * i / 48
        pts[#pts + 1] = { 8 * math.cos(a), 8 * math.sin(a), 0 }
      end
      local ring = bs.NurbsCurve.through(pts, 3, true)
      local inner = ring:offset_on_sheet(sq, 2, 1e-3)
      local p0 = inner:point(inner.domain[1])
      t.ok(inner.fit_error <= 1e-3 and math.abs(math.sqrt(p0[1] ^ 2 + p0[2] ^ 2) - 6) < 1e-3)
      t.eq(sq:split_along_curve(ring, 1e-3).face_count, 2)
      local island, rest = sq:panel_gap(ring, 4, -10, 1e-3)
      t.eq(island.face_count, 3)
      t.eq(rest.face_count, 3)
    end)

    t.test("curves on a surface: a uv curve pushed up onto a sphere and pulled back, the short path a great-circle arc", function()
      local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
      local sphere = bs.Solid.sphere(3)
      local uv = bs.NurbsCurve.new({ { 0.1, 0.2, 0 }, { 0.7, 0.5, 0 }, { 1.3, 0.1, 0 }, { 1.9, -0.3, 0 } }, 3)
      local up = uv:push_up(sphere, 0, 1e-4)
      local back = up:pull_back(sphere, 0, 1e-4)
      local lo, hi = up.domain[1], up.domain[2]
      for k = 0, 20 do
        local u = lo + (hi - lo) * k / 20
        t.ok(math.abs(dist(up:point(u), { 0, 0, 0 }) - 3) <= 1e-4, "off the sphere at " .. u)
        local p, q = back:point(u), uv:point(u)
        t.ok(dist(p, q) <= 1e-3 and p[3] == 0, "the uv curve strays at " .. u)
      end
      -- the sphere's point at (u, v) is 3 (cos v cos u, cos v sin u, sin v)
      local function on(u, v) return { 3 * math.cos(v) * math.cos(u), 3 * math.cos(v) * math.sin(u), 3 * math.sin(v) } end
      local path = bs.NurbsCurve.short_path(sphere, 0, { 0, 0.3 }, { 1.2, -0.4 }, 1e-4)
      local plo, phi = path.domain[1], path.domain[2]
      local function at(k) return path:point(plo + (phi - plo) * k / 2000) end
      local length = 0
      for k = 0, 1999 do length = length + dist(at(k + 1), at(k)) end
      local angle = math.acos(math.cos(0.3) * math.cos(-0.4) * math.cos(1.2) + math.sin(0.3) * math.sin(-0.4))
      t.ok(dist(at(0), on(0, 0.3)) <= 1e-4 and dist(at(2000), on(1.2, -0.4)) <= 1e-4, "the short path's ends")
      t.ok(math.abs(length - 3 * angle) <= 1e-4, ("the short path is %.9f long, not %.9f"):format(length, 3 * angle))
      t.raises(function() bs.NurbsCurve.short_path(sphere, 0, { 0, 0.3 }, { 0, 0.3 }, 1e-4) end, "^nurbs_curve_short_path_on_face: ")
    end)

    t.test("composite curve: a chain of three lines walked as one curve", function()
      local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
      local a = bs.NurbsCurve.new({ { 0, 0, 0 }, { 1, 0, 0 } }, 1)
      local b = bs.NurbsCurve.new({ { 1, 0, 0 }, { 1, 2, 0 } }, 1)
      local c = bs.NurbsCurve.new({ { 0, 2, 0 }, { 1, 2, 0 } }, 1)   -- runs into b's end: walked reversed
      local chain = bs.CompositeCurve.new({ b, c, a }, 1e-9)
      t.eq(chain.count, 3)
      t.eq(chain.domain[1], 0)
      t.eq(chain.domain[2], 3)
      local r = chain:piece_range(1)
      t.eq(r[1], 1)
      t.eq(r[2], 2)
      t.ok(dist(chain:point(0), { 0, 0, 0 }) < 1e-12, "point(0)")
      t.ok(dist(chain:point(1.5), { 1, 1, 0 }) < 1e-12, "point(1.5)")
      t.ok(dist(chain:point(3), { 0, 2, 0 }) < 1e-12, "point(3)")
      t.eq(chain.is_closed, false)
      t.near(chain:length().length, 4, 1e-9, "length")
      local foot = chain:closest_point({ 1.5, 1.2, 3 })
      t.eq(getmetatable(foot), bs.CompositeFoot)
      t.eq(foot.piece, 1)
      t.near(foot.t, 1.6, 1e-9, "foot t")
      t.near(foot.distance, math.sqrt(0.25 + 9), 1e-9, "foot distance")
      t.ok(dist(chain:derivatives(2.5, 1)[2], { -1, 0, 0 }) < 1e-12, "derivative at 2.5")
      local joined = chain:to_nurbs()
      t.ok(dist(joined:point(joined.domain[2]), { 0, 2, 0 }) < 1e-12, "the joined curve's end")
      local pieces = chain.pieces
      t.eq(#pieces, 3)
      for _, p in ipairs(pieces) do t.eq(p.degree, 1) end
      local far = bs.NurbsCurve.new({ { 5, 5, 5 }, { 6, 5, 5 } }, 1)
      t.raises(function() bs.CompositeCurve.new({ a, far }, 1e-6) end, "composite_curve_new: .*curve 1 is")
      chain:close()
      chain:close()
      t.raises(function() return chain.domain end, "composite_curve: closed")
    end)

    t.test("composite curve: a cylinder rim as a closed chain pipes round it", function()
      local cyl = bs.Solid.cylinder(3, 5)
      local rim
      for _, e in ipairs(cyl.edge_rows) do if e.kind == "circle" then rim = e break end end
      t.ok(rim ~= nil, "the cylinder has no rim")
      local ring = bs.CompositeCurve.from_edges(cyl, { rim })
      t.eq(ring.is_closed, true)
      t.near(ring:length().length, 6 * math.pi, 1e-9, "the rim's length")
      local path = bs.SweepPath.along_composite(ring, 1e-6)
      local volume = bs.Solid.pipe(path, 0.5):mass().volume
      t.ok(math.abs(volume - math.pi * 0.25 * 6 * math.pi) < 1e-3 * volume, "the tube's volume " .. volume)
    end)

    t.test("composite curve: a wire projected onto a solid's faces", function()
      local box = bs.Solid.cuboid(10, 10, 10)
      local line = bs.CompositeCurve.new({ bs.NurbsCurve.new({ { -10, -2, 20 }, { 10, 2, 20 } }, 1) })
      local down = line:projected(box, { along = { 0, 0, -1 }, tolerance = 1e-6 })
      -- onto the top and the bottom face, cut at their edges, exact
      t.eq(#down, 2)
      for _, r in ipairs(down) do
        t.eq(getmetatable(r), bs.ProjectedCurve)
        t.ok(r.exact and r.error == 0, "down: exact " .. tostring(r.exact) .. ", error " .. r.error)
        local d = r.curve.domain
        local p, q = r.curve:point(d[1]), r.curve:point(d[2])
        t.ok(math.sqrt((p[1] + 5) ^ 2 + (p[2] + 1) ^ 2) < 1e-9 and math.sqrt((q[1] - 5) ^ 2 + (q[2] - 1) ^ 2) < 1e-9, "down: its ends")
      end
      local normal = line:projected(box, { max_distance = 16, tolerance = 1e-6 })
      t.eq(#normal, 1)
      t.near(normal[1].curve:point(normal[1].curve.domain[1])[3], 5, 1e-9, "along the normals: at z 5")
      t.ok(#line:projected(box, { faces = { down[1].face }, eye = { 0, 0, 35 }, tolerance = 1e-6 }) <= 1, "from the eye")
      local cyl = bs.Solid.cylinder(3, 5)
      local wall = count_faces(cyl, "cylinder")[1]
      local across = bs.CompositeCurve.new({ bs.NurbsCurve.new({ { -10, 1, 1 }, { -10, -1, 4 } }, 1) })
      local hits = across:projected(cyl, { faces = { wall }, along = { 1, 0, 0 }, tolerance = 1e-6 })
      t.eq(#hits, 2)
      for _, r in ipairs(hits) do
        t.ok(not r.exact and r.error <= 1e-6 and r.face == wall, "wall: exact " .. tostring(r.exact) .. ", error " .. r.error .. ", face " .. r.face)
        local d = r.curve.domain
        for k = 0, 10 do
          local p = r.curve:point(d[1] + (d[2] - d[1]) * k / 10)
          t.ok(math.abs(math.sqrt(p[1] ^ 2 + p[2] ^ 2) - 3) < 2e-6, "wall: off radius 3 at " .. k)
        end
      end
      t.raises(function() line:projected(box, { along = { 0, 0, 1 }, eye = { 0, 0, 1 } }) end, "give `along` or `eye`")
      t.raises(function() line:projected(box, { faces = { 99 }, along = { 0, 0, -1 } }) end, "composite_curve_projected: .*face 99 of 6")
    end)

    t.test("fit to face: a slanted line projected across a cylinder is parametrised by the side's height", function()
      local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
      local cyl = bs.Solid.cylinder(3, 5)
      local line = bs.NurbsCurve.new({ { 4, 1, 5 }, { 4, -1, 0 } }, 1)
      local side, fit = -1, nil
      for f = 0, 2 do
        local ok, got = pcall(function() return line:fit_to_face(cyl, f, { -1, 0, 0 }, { 1.25, 2.5 }, 1e-4) end)
        if ok and fit == nil then side, fit = f, got end
      end
      t.ok(fit ~= nil, "no face of the cylinder took the line")
      t.ok(fit.fit_error <= 1e-4, "fit error " .. tostring(fit.fit_error))
      t.eq(fit.domain[1], 0)
      t.eq(fit.domain[2], 5)
      local has125, has25 = false, false
      for _, k in ipairs(fit.knots) do
        if k == 1.25 then has125 = true end
        if k == 2.5 then has25 = true end
      end
      t.ok(has125 and has25, "the knots miss 1.25 or 2.5")
      for _, u in ipairs({ 0, 1.3, 3.7, 5 }) do
        local y = -1 + 2 * u / 5
        t.ok(dist(fit:point(u), { math.sqrt(9 - y * y), y, u }) <= 1e-4, "off the trace at " .. u)
      end
      local short = bs.NurbsCurve.new({ { 3, 0, 1 }, { 3, 0, 4 } }, 1)
      t.raises(function() short:fit_to_face(cyl, side) end, "has to cross the face")
    end)

    t.test("offsets: a line and an arc exactly, a wavy bicubic within its tolerance, an arc on a quarter wall, a cube and its top face", function()
      local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
      local z = { 0, 0, 1 }
      local line = bs.NurbsCurve.new({ { 0, 0, 0 }, { 10, 0, 0 } }, 1)
      local o = line:offset(2, z)
      t.eq(o.fit_error, 0)
      t.ok(dist(o:point(o.domain[1]), { 0, -2, 0 }) <= 1e-12, "the line's start")
      t.ok(dist(o:point(o.domain[2]), { 10, -2, 0 }) <= 1e-12, "the line's end")
      local h = math.sqrt(0.5)
      local arc = bs.NurbsCurve.new({ { 2, 0, 0 }, { 2, 2, 0 }, { 0, 2, 0 } }, 2, { 1, h, 1 })
      local out = arc:offset(1, z, 1e-6)
      t.eq(out.fit_error, 0)
      t.near(dist(out:point(0.5), { 0, 0, 0 }), 3, 1e-12, "the arc's mid point")
      t.raises(function() arc:offset(-2, z, 1e-6) end, "^nurbs_curve_offset: ")

      local pts = {}
      for i = 0, 3 do
        for j = 0, 3 do pts[#pts + 1] = { i, j, math.sin(i) * math.cos(j) / 4 } end
      end
      local k = { 0, 0, 0, 0, 3, 3, 3, 3 }
      local s = bs.NurbsSurface.new(pts, { 4, 4 }, 3, 3, nil, k, k)
      t.eq(s.fit_error, nil)
      local so = s:offset(0.2, 1e-6)
      t.ok(so.fit_error >= 0 and so.fit_error <= 1e-6, "the bicubic's fit error " .. tostring(so.fit_error))
      local p, n = s:point_at(1.5, 1.5), s:normal_at(1.5, 1.5)
      t.ok(dist(so:point_at(1.5, 1.5), { p[1] + 0.2 * n[1], p[2] + 0.2 * n[2], p[3] + 0.2 * n[3] }) <= 1e-6, "the bicubic at (1.5, 1.5)")

      local wall = bs.NurbsSurface.new({ { 2, 0, 0 }, { 2, 0, 5 }, { 2, 2, 0 }, { 2, 2, 5 }, { 0, 2, 0 }, { 0, 2, 5 } }, { 3, 2 }, 2, 1,
        { 1, 1, h, h, 1, 1 }, { 0, 0, 0, 1, 1, 1 }, { 0, 0, 1, 1 }):to_sheet()
      local on_wall = bs.NurbsCurve.new({ { 2, 0, 2 }, { 2, 2, 2 }, { 0, 2, 2 } }, 2, { 1, h, 1 })
      for _, case in ipairs({ { on_wall:offset_normal_to_sheet(wall, 1, 1e-6), 3, 2 }, { on_wall:offset_tangent_to_sheet(wall, 1, 1e-6), 2, 3 } }) do
        local c, r, height = case[1], case[2], case[3]
        t.ok(c.fit_error <= 1e-6, "fit error " .. tostring(c.fit_error))
        local a, b = c.domain[1], c.domain[2]
        for i = 0, 20 do
          local q = c:point(a + (b - a) * i / 20)
          t.ok(math.abs(math.sqrt(q[1] ^ 2 + q[2] ^ 2) - r) <= 2e-6 and math.abs(q[3] - height) <= 2e-6,
            ("(%g, %g, %g) is off r %g, z %g"):format(q[1], q[2], q[3], r, height))
        end
      end

      local cube = bs.Solid.cuboid(10, 10, 10)
      t.near(cube:offset(1, 1e-6):mass().volume, 1728, 1e-6, "the grown cube")
      t.near(cube:offset(-1, 1e-6):mass().volume, 512, 1e-6, "the shrunk cube")
      local top = cube:offset_face(1, 1, 1e-6)
      t.eq(top.face_count, 1)
      t.near(top:mass().area, 100, 1e-6, "the top's area")
      local box = top:bounds_at64(0.05)
      t.near(box[1][3], 6, 1e-9, "the top's lowest z")
      t.near(box[2][3], 6, 1e-9, "the top's highest z")
      t.raises(function() cube:offset(0) end, "^solid_offset: ")
      t.raises(function() cube:offset_face(1, 0) end, "^solid_offset_face: ")
    end)

    t.test("face split: a box's top split by a line across it, a sphere along its silhouette", function()
      local cube = bs.Solid.cuboid(10, 10, 10)
      local across = bs.NurbsCurve.new({ { -8, -2, 5 }, { 8, 3, 5 } }, 1)
      for _, faces in ipairs({ { nil }, { { 1 } }, { { false } } }) do
        local out = cube:split_faces({ across }, faces[1])
        t.eq(out.face_count, 7)
        local m = out:mass()
        t.ok(m.closed, "split_faces: closed")
        t.near(m.volume, 1000, 1e-6, "split_faces: volume")
        t.near(m.area, 600, 1e-6, "split_faces: area")
        local tops = 0
        for f = 0, out.face_count - 1 do
          if math.abs(out:face_inner_point(f).point[3] - 5) < 1e-9 then tops = tops + 1 end
        end
        t.eq(tops, 2)
      end
      t.raises(function() cube:split_faces({}) end, "^split_faces: ")
      t.raises(function() cube:split_faces({ across }, { 1, 2 }) end, "^split_faces: ")
      local r = 5
      local halves = bs.Solid.sphere(r):split_along_silhouette({ 0, 0, 1 })
      t.eq(halves.face_count, 2)
      local m = halves:mass()
      t.ok(m.closed, "split_along_silhouette: closed")
      t.near(m.area, 4 * math.pi * r * r, 1e-6 * m.area, "split_along_silhouette: area")
      t.raises(function() cube:split_along_silhouette({ 0, 0, 1 }) end, "^split_along_silhouette: ")
    end)

    t.test("surface edits: untrim, unstitch, ruled faces and seams keep paint and ids; merges, tweens, refusals", function()
      local RED, BLUE = { 1, 0, 0 }, { 0, 0, 1 }
      local function patch(x0, x1, z)
        z = z or 0
        return bs.NurbsSurface.new({ { x0, 0, z }, { x0, 1, z }, { x1, 0, z }, { x1, 1, z } }, { 2, 2 }, 1, 1)
      end
      local cube = bs.Solid.cuboid(10, 10, 10):coloured(BLUE):coloured(RED, 1):track()
      local ids = {}
      for f = 0, 5 do ids[f + 1] = cube:face_id(f) end
      for _, which in ipairs({ "holes", "outer", "all" }) do
        local out = cube:untrim(1, which)
        t.eq(out.face_count, 6)
        local m = out:mass()
        t.ok(m.closed, "untrim: closed")
        t.near(m.volume, 1000, 1e-6, "untrim: volume")
        t.ok(same(out:face_colour(1), RED), "untrim: the top stays red")
        for f = 0, 5 do t.eq(out:face_id(f), ids[f + 1]) end
      end
      local sheets = cube:unstitch()
      t.eq(#sheets, 6)
      local reds = 0
      for _, s in ipairs(sheets) do
        t.eq(s.face_count, 1)
        t.near(s:mass().area, 100, 1e-6, "unstitch: area")
        if same(s:face_colour(0), RED) then reds = reds + 1 end
      end
      t.eq(reds, 1)
      local alone = cube:unstitch({ 1 })
      t.eq(#alone, 2)
      t.eq(alone[1].face_count, 1)
      t.eq(alone[2].face_count, 5)
      t.ok(same(alone[1]:face_colour(0), RED), "unstitch: the listed face first")
      local edge
      for _, e in ipairs(cube.edge_rows) do
        for _, f in ipairs(e.faces) do if f == 1 then edge = edge or e end end
      end
      local colours = {}
      for _, alternate in ipairs({ false, true }) do
        local ruled = cube:ruled_from_edges({ edge }, "normal", 2, 0, nil, alternate)
        t.eq(ruled.face_count, 1)
        t.near(ruled:mass().area, 20, 1e-6, "ruled_from_edges: area")
        colours[#colours + 1] = ruled:face_colour(0)
      end
      t.ok((same(colours[1], RED) and same(colours[2], BLUE)) or (same(colours[1], BLUE) and same(colours[2], RED)),
        "ruled_from_edges: each face's colour")
      local up = cube:ruled_from_edges({ edge.index }, "direction", 3, 0, { 0, 0, 1 })
      t.near(up:mass().area, 30, 1e-6, "ruled_from_edges: along a direction")
      local r, h = 2, 5
      local can = bs.Solid.cylinder(r, h)
      local wall
      for f = 0, can.face_count - 1 do
        local p = can:face_inner_point(f).point
        if math.abs(math.sqrt(p[1] * p[1] + p[2] * p[2]) - r) < 1e-9 and p[3] > 0 and p[3] < h then wall = f end
      end
      local moved = can:coloured(RED, wall):change_seam(wall, 1.0)
      t.eq(moved.face_count, can.face_count)
      t.near(moved:mass().volume, math.pi * r * r * h, 1e-9 * math.pi * r * r * h, "change_seam: volume")
      t.ok(same(moved:face_colour(wall), RED), "change_seam: the wall stays red")
      local left, right = patch(0, 1), patch(1, 2)
      local merged = left:merge(right)
      local d = merged.domain
      local far = merged:point_at(d[1][2], d[2][2])
      t.near(far[1], 2, 1e-12, "merge: far x")
      t.near(far[2], 1, 1e-12, "merge: far y")
      local sheet = left:to_sheet():coloured(RED):merge_surfaces(right:to_sheet():coloured(BLUE))
      t.eq(sheet.face_count, 1)
      t.near(sheet:mass().area, 2, 1e-9, "merge_surfaces: area")
      t.ok(same(sheet:face_colour(0), RED), "merge_surfaces: the first sheet's colour")
      local tweens = left:tween(patch(0, 1, 4), 3)
      t.eq(#tweens, 3)
      for i, s in ipairs(tweens) do t.near(s:point_at(0.5, 0.5)[3], i, 1e-12, "tween " .. i) end
      local plain = bs.Solid.cuboid(10, 10, 10)
      t.raises(function() plain:untrim(99) end, "^untrim: ")
      t.raises(function() plain:untrim(1, "edges") end, "^untrim: ")
      t.raises(function() plain:unstitch({ 99 }) end, "^unstitch: ")
      t.raises(function() plain:unstitch({ 1, 1 }) end, "^unstitch: ")
      t.raises(function() plain:ruled_from_edges({}, "normal") end, "^ruled_from_edges: ")
      t.raises(function() plain:ruled_from_edges({ 999 }, "normal") end, "^ruled_from_edges: ")
      t.raises(function() plain:ruled_from_edges({ 0 }, "normal", 0) end, "^ruled_from_edges: ")
      t.raises(function() plain:ruled_from_edges({ 0 }, "tangent", 1, 0 / 0) end, "^ruled_from_edges: ")
      t.raises(function() plain:ruled_from_edges({ 0 }, "sideways") end, "^ruled_from_edges: ")
      t.raises(function() plain:ruled_from_edges({ 0 }, "normal", 1, 0, { 0, 0, 1 }) end, "^ruled_from_edges: ")
      t.raises(function() plain:ruled_from_edges({ 0 }, "direction") end, "^ruled_from_edges: ")
      t.raises(function() plain:ruled_from_edges({ 0 }, "direction", 1, 0, { 0, 0, 0 }) end, "^ruled_from_edges: ")
      t.raises(function() plain:change_seam(99, 1.0) end, "^change_seam: ")
      t.raises(function() plain:change_seam(1, 1.0) end, "^change_seam: ")
      t.raises(function() plain:merge_surfaces(patch(0, 1):to_sheet()) end, "^merge_surfaces: ")
      t.raises(function() patch(0, 1):merge(patch(5, 6)) end, "^nurbs_surface_merge: ")
      t.raises(function() patch(0, 1):tween(patch(5, 6), 0) end, "^nurbs_surface_tween: ")
      -- Python's test_tween_with_lines_up_and_samples: `b` a twisted net above `a`, `b_raw` it
      -- with u and v swapped.
      do
        local a = patch(0, 1)
        local b = bs.NurbsSurface.new({ { 0, 0, 4 }, { 0, 1, 5 }, { 1, 0, 6 }, { 1, 1, 8 } }, { 2, 2 }, 1, 1)
        local b_raw = bs.NurbsSurface.new({ { 0, 0, 4 }, { 1, 0, 6 }, { 0, 1, 5 }, { 1, 1, 8 } }, { 2, 2 }, 1, 1)
        local function corner_near(s, want, what)
          local dom = s.domain
          local p = s:point_at(dom[1][2], dom[2][1])
          for k = 1, 3 do t.near(p[k], want[k], 1e-9, what .. " [" .. k .. "]") end
        end
        local lined, orientation = b_raw:lined_up_with(a)
        t.eq(orientation, 4, "lined_up_with: swapped")
        corner_near(lined, { 1, 0, 6 }, "lined_up_with: corner")
        local _, as_given = b:lined_up_with(a)
        t.eq(as_given, 0, "lined_up_with: as given")
        for _, case in ipairs({ { "plain" }, { "matching" }, { "sampling", 4 }, { "arc_length", 4 } }) do
          local method, samples = case[1], case[2]
          corner_near(a:tween(b_raw, 3, method, samples, true)[2], { 1, 0, 3 }, method .. " aligned")
          corner_near(a:tween(b_raw, 3, method, samples)[2], { 0.5, 0.5, 2.5 }, method .. " as given")
        end
        t.raises(function() a:tween(b, 1, "sampling", 2) end, "^nurbs_surface_tween_with: .*at least 3 samples")
        t.raises(function() a:tween(b, 0, "matching", nil, true) end, "^nurbs_surface_tween_with: ")
        t.raises(function() a:tween(b, 1, "rigid") end,
          "^nurbs_surface_tween_with: method must be one of plain, matching, sampling, arc_length, not 'rigid'$")
        t.raises(function() a:tween(b, 1, "sampling") end, "^nurbs_surface_tween_with: sampling needs samples$")
        t.raises(function() a:tween(b, 1, "matching", 4) end,
          "^nurbs_surface_tween_with: samples is read only by sampling and arc_length, not matching$")
      end
    end)

    t.test("face divide, small solids, reshape: walls in pieces, a crumb removed or kept, a top put back; refusals", function()
      local RED = { 1, 0, 0 }
      local r, h = 2, 5
      local v = math.pi * r * r * h
      local can = bs.Solid.cylinder(r, h)
      for _, c in ipairs({ { "closed", nil, 4 }, { "closed", 3, 5 }, { "angle", math.pi / 2, 6 } }) do
        local out = can:divide_faces(c[1], c[2])
        t.eq(out.face_count, c[3])
        local m = out:mass()
        t.ok(m.closed, "divide_faces: closed")
        t.near(m.volume, v, 1e-9 * v, "divide_faces: volume")
      end
      t.eq(bs.Solid.cuboid(10, 4, 2):divide_faces("area", 10).face_count, 14)
      t.eq(can:divide_faces("continuity").face_count, 3)
      local cube = bs.Solid.cuboid(10, 10, 10)
      local crumb = bs.Solid.cuboid(0.1, 0.1, 0.1):translate(20, 0, 0)
      local body = cube:join(crumb, 1e-6)
      t.eq(#body:lumps(), 2)
      local healed = body:heal_small_solids(1)
      t.eq(healed.removed, 1)
      t.eq(healed.merged, 0)
      t.eq(healed.kept, 0)
      t.eq(healed.solid.face_count, 6)
      t.near(healed.solid:mass().volume, 1000, 1e-6, "heal_small_solids: volume")
      local kept = body:heal_small_solids(1, nil, "merge")
      t.eq(kept.kept, 1)
      t.eq(kept.removed + kept.merged, 0)
      t.eq(kept.solid.face_count, 12)
      local thin = body:heal_small_solids(nil, 0.5, "remove")
      t.eq(thin.removed, 1)
      local none = body:heal_small_solids(1e-6, nil, "remove")
      t.eq(none.removed + none.merged + none.kept, 0)
      t.eq(none.solid.face_count, 12)
      local top
      for f = 0, 5 do
        if math.abs(cube:face_inner_point(f).point[3] - 5) < 1e-9 then top = f end
      end
      local painted = cube:coloured(RED, top)
      local open = painted:reshape({ remove_faces = { top } })
      t.eq(open.face_count, 5)
      t.ok(not open:mass().closed, "reshape: open without its top")
      local back = painted:reshape({ replace_faces = { { top, bs.Solid.cuboid(10, 10, 10):face_sheet(top) } } })
      t.eq(back.face_count, 6)
      local m = back:mass()
      t.ok(m.closed, "reshape: closed again")
      t.near(m.volume, 1000, 1e-6, "reshape: volume")
      local reds = 0
      for f = 0, 5 do
        local c = back:face_colour(f)
        if c and same(c, RED) then reds = reds + 1 end
      end
      t.eq(reds, 1)
      t.raises(function() can:divide_faces("closed", 1) end, "^divide_faces: ")
      t.raises(function() can:divide_faces("closed", 65) end, "^divide_faces: ")
      t.raises(function() can:divide_faces("angle") end, "^divide_faces: ")
      t.raises(function() can:divide_faces("spiral") end, "^divide_faces: ")
      t.raises(function() cube:heal_small_solids() end, "^heal_small_solids: ")
      t.raises(function() cube:heal_small_solids(1, nil, "drop") end, "^heal_small_solids: ")
      t.raises(function() crumb:heal_small_solids(1, nil, "remove") end, "^heal_small_solids: ")
      t.raises(function() cube:reshape() end, "^reshape: ")
      t.raises(function() cube:reshape({ remove_faces = { 9 } }) end, "^reshape: ")
      t.raises(function() cube:reshape({ remove_faces = { 1, 1 } }) end, "^reshape: ")
      t.raises(function() cube:reshape({ remove_edges = { cube.edge_rows[1] } }) end, "^reshape: ")
      t.raises(function() cube:reshape({ replace_vertices = { { 0, { 100, 100, 100 } } } }) end, "^reshape: ")
      t.raises(function() cube:reshape({ replace_faces = { 1 } }) end, "^reshape: ")
    end)

    t.test("replace faces: a cube top replaced by a raised face, the new face last in its paint; refusals", function()
      local RED, BLUE = { 1, 0, 0 }, { 0, 0, 1 }
      local cube = bs.Solid.cuboid(10, 10, 10):coloured(BLUE):coloured(RED, 1)
      local block = bs.Solid.cuboid(2, 2, 2):translate(0, 0, 7)
      local out = cube:replace_faces({ 1 }, block, 1)
      t.eq(out.face_count, 6)
      local m = out:mass()
      t.ok(m.closed, "replace_faces: closed")
      t.near(m.volume, 1300, 1e-6 * 1300, "replace_faces: volume")
      local c = out:face_colour(5)
      t.ok(c[1] == 1 and c[2] == 0 and c[3] == 0, "replace_faces: the new face last, red")
      local plain = bs.Solid.cuboid(10, 10, 10)
      t.raises(function() plain:replace_faces({}, block, 1) end, "^replace_faces: ")
      t.raises(function() plain:replace_faces({ 99 }, block, 1) end, "^replace_faces: ")
      t.raises(function() plain:replace_faces({ 1 }, block, 99) end, "^replace_faces: ")
      t.raises(function() plain:extend_faces_to_connect(0, 0) end, "^extend_faces_to_connect: ")
      t.raises(function() plain:extend_faces_to_connect(0, 99) end, "^extend_faces_to_connect: ")
    end)

    t.test("face edits: delete, move, resize, offset, detect, remove and pattern faces; refusals by name", function()
      local pi = math.pi
      local block = bs.Solid.cuboid(20, 20, 10)
      local drilled = block:cut(bs.Solid.cylinder(2, 20):translate(-4, 5, -10))
      local hole = count_faces(drilled, "cylinder")
      t.ok(#hole > 0, "a hole")
      t.near(drilled:mass().volume, 4000 - 40 * pi, 1e-6, "drilled volume")

      local healed = drilled:delete_faces(hole)
      t.eq(healed.face_count, 6)
      t.near(healed:mass().volume, 4000, 1e-9 * 4000, "heal volume")
      t.near(drilled:delete_faces(hole, "patch"):mass().volume, 4000, 1e-9 * 4000, "patch volume")
      t.ok(not drilled:delete_faces(hole, "open"):mass().closed, "open is not closed")
      t.raises(function() drilled:delete_faces(hole, "fill") end, "^delete_faces: ")

      local moved = drilled:move_faces(hole, bs.Transform.translation({ 7, -3, 0 }))
      t.near(moved:mass().volume, 4000 - 40 * pi, 1e-9 * 4000, "move volume")
      t.near(drilled:scale_faces(hole, bs.Transform.scale({ -4, 5, 0 }, 1.5)):mass().volume, 4000 - 90 * pi, 1e-9 * 4000, "scale volume")
      local cube = bs.Solid.cuboid(20, 20, 10)
      local top
      for f = 0, cube.face_count - 1 do
        if cube:face_inner_point(f).point[3] > 5 - 1e-9 then top = f end
      end
      local net = cube:face_poles(top, 2, 2, 1, 1)
      t.eq(net.counts[1], 3)
      t.eq(net.counts[2], 3)
      t.near(cube:move_face_poles(top, { { 1, 1 } }, { { 0, 0, 6 } }, nil, 2, 2, 1, 1):mass().volume, 4000 + 400 * 6 / 9, 1e-9 * 4000, "dome volume")
      t.raises(function() cube:move_face_poles(top, { { 0, 1 } }, { { 0, 0, 6 } }, nil, 2, 2, 1, 1) end, "^move_face_poles: pole %(0, 1%) is held")
      t.near(drilled:resize_faces(hole, 3):mass().volume, 4000 - 90 * pi, 1e-9 * 4000, "resize volume")
      t.near(drilled:offset_faces(hole, 0.5):mass().volume, 4000 - 22.5 * pi, 1e-9 * 4000, "offset volume")

      local found = drilled:detect_features()
      t.eq(#found, 1)
      t.eq(found[1].kind, "hole")
      t.near(found[1].size, 4, 1e-9, "hole size")
      t.eq(#found[1].faces, #hole)
      t.eq(found[1].faces[1], hole[1])
      t.eq(#drilled:detect_features({ "hole" }, 3), 0)
      t.eq(#drilled:detect_features({ "hole" }, 5), 1)
      t.near(drilled:remove_features({ "hole" }):mass().volume, 4000, 1e-9 * 4000, "remove volume")
      t.raises(function() drilled:detect_features({ "nut" }) end, "^detect_features: ")

      local patterned = drilled:pattern_faces(hole, {
        bs.Transform.translation({ 8, 0, 0 }), bs.Transform.translation({ 8, -10, 0 }) })
      t.near(patterned:mass().volume, 4000 - 120 * pi, 1e-9 * 4000, "pattern volume")

      local plain = bs.Solid.cuboid(20, 20, 10)
      t.raises(function() plain:delete_faces({ 1 }) end, "^delete_faces: ")
      t.raises(function() plain:delete_faces({ 99 }) end, "^delete_faces: ")
      t.raises(function() plain:move_faces({ 99 }, bs.Transform.translation({ 1, 0, 0 })) end, "^move_faces: ")
      t.raises(function() plain:offset_faces({ 99 }, 1) end, "^offset_faces: ")
      t.raises(function() plain:resize_faces({ 99 }, 1) end, "^resize_faces: ")
      t.raises(function() plain:pattern_faces({ 99 }, { bs.Transform.translation({ 1, 0, 0 }) }) end, "^pattern_faces: ")
    end)

    t.test("faces related and dimensions that drive faces; refusals by name", function()
      local pi = math.pi
      -- the block with boss A (x 0..4, y -6..0, z 5..8) and boss B (x 0..6, y 3..7, z 5..10)
      local part = bs.Solid.cuboid(20, 20, 10):join(bs.Solid.cuboid(4, 6, 3):translate(2, -3, 6.5))
        :join(bs.Solid.cuboid(6, 4, 5):translate(3, 5, 7.5))
      local function at(test)
        local found = {}
        for f = 0, part.face_count - 1 do
          if part:face_kind(f) == "plane" and test(part:face_inner_point(f).point) then found[#found + 1] = f end
        end
        t.eq(#found, 1)
        return found[1]
      end
      local v0 = 4000 + 72 + 120
      local a_right = at(function(p) return math.abs(p[1] - 4) < 1e-6 and p[2] < 0 end)
      local b_right = at(function(p) return math.abs(p[1] - 6) < 1e-6 and p[2] > 0 end)
      local a_left = at(function(p) return math.abs(p[1]) < 1e-6 and p[2] < 0 and p[3] > 5 end)
      local a_top = at(function(p) return math.abs(p[3] - 8) < 1e-6 end)
      local b_top = at(function(p) return math.abs(p[3] - 10) < 1e-6 end)
      local top = at(function(p) return math.abs(p[3] - 5) < 1e-6 end)

      t.near(part:relate_faces({ a_right }, b_right, "coplanar"):mass().volume, v0 + 36, 1e-9 * v0, "coplanar side")
      t.near(part:relate_faces({ a_top }, b_top, "coplanar"):mass().volume, v0 + 48, 1e-9 * v0, "coplanar top")
      t.near(part:relate_faces({ a_top }, top, "parallel", 7):mass().volume, v0 + 96, 1e-9 * v0, "parallel at 7")
      local mid = { { 5.5, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { 1, 0, 0 } }
      t.near(part:relate_faces({ a_right }, b_right, "symmetric", nil, mid):mass().volume, v0 + 18, 1e-9 * v0, "symmetric")
      t.raises(function() part:relate_faces({ a_top }, b_top, "coplanar", 1) end, "^relate_faces: only parallel takes a distance")
      t.raises(function() part:relate_faces({ a_top }, b_top, "flush") end, "^relate_faces: ")

      t.near(part:face_dimension("linear", a_top, top), 3, 1e-12 * 3, "linear dimension")
      t.near(part:face_dimension("angular", a_top, a_right), pi / 2, 1e-12 * pi, "angular dimension")
      t.raises(function() part:face_dimension("radial", a_top) end, "^face_dimension: ")

      local taller = part:drive_dimension("linear", { a_top }, { top }, 7)
      t.near(taller:mass().volume, v0 + 96, 1e-9 * v0, "driven linear")
      t.near(taller:face_dimension("linear", a_top, top), 7, 1e-12 * 7, "driven to 7")
      t.near(part:drive_dimension("linear", { a_right }, { a_left }, 6, "both"):mass().volume, v0 + 36, 1e-9 * v0, "driven both")
      t.near(part:drive_dimension("angular", a_top, a_right, pi / 2 + 0.2):mass().volume, v0 - 48 * math.tan(0.2), 1e-9 * v0, "driven angle")
      t.raises(function() part:drive_dimension("linear", { a_top }, { a_right }, 2) end, "^drive_dimension: .*not parallel")
    end)

    t.test("gear profiles: an involute gear's report, centre distances, a cycloidal pinion's leaf, refusals by name", function()
      local g = bs.Profile.gear_involute(1, 20)
      t.ok(getmetatable(g.profile) == bs.Profile, "a Profile")
      t.near(g.pitch_radius, 10, 1e-9, "I1 pitch_radius")
      t.near(g.base_radius, 9.396926208, 1e-9, "I1 base_radius")
      t.near(g.tip_radius, 11, 1e-9, "I1 tip_radius")
      t.near(g.root_radius, 8.75, 1e-9, "I1 root_radius")
      t.near(g.thickness, 1.570796327, 1e-6, "I1 thickness")
      t.eq(g.undercut, false)

      t.near(bs.gear_centre_distance_involute(1, 20, 40), 30, 1e-9, "I5")
      local a = bs.gear_centre_distance_involute(1, 20, 40, { shift_first = 0.25, shift_second = 0.25 })
      t.ok(a > 30.4 and a < 30.5, "I5 shifted: " .. tostring(a))

      local pinion = bs.Profile.gear_pinion_cycloidal(1, 8, 60)
      t.near(pinion.thickness, 1.05, 1e-9, "C2 leaf thickness")
      t.eq(pinion.base_radius, nil)
      local wheel = bs.Profile.gear_wheel_cycloidal(1, 60, 8)
      t.eq(wheel.base_radius, nil)
      t.near(wheel.pitch_radius, 30, 1e-9, "the wheel's pitch radius")
      t.ok(bs.Profile.gear_pinion_cycloidal(1, 8, 60, { tip = "ogive" }).tip_radius > 0, "an ogive pinion")

      t.raises(function() bs.Profile.gear_involute(1, 3) end, "^profile_gear_involute: ")
      t.raises(function() bs.Profile.gear_pinion_cycloidal(1, 8, 60, { tip = "pointy" }) end, "^profile_gear_pinion_cycloidal: ")
      t.raises(function() bs.Profile.gear_involute(1, 20, { pitch = 2 }) end, "^profile_gear_involute: ")
      t.raises(function() bs.gear_centre_distance_involute(0, 20, 40) end, "^gear_centre_distance_involute: ")
    end)

    t.test("naca airfoils: codes both ways, A1, A5, the spline and the profile, refusals by name", function()
      local n = bs.Naca.parse("2412")
      t.ok(getmetatable(n) == bs.Naca, "a Naca")
      t.ok(n == bs.Naca.four(0.02, 0.4, 0.12), tostring(n))
      t.ok(bs.Naca.parse("23112") == bs.Naca.five(0.3, 0.15, 0.12, true), tostring(bs.Naca.parse("23112")))
      t.eq(bs.Naca.parse("23012").series, 5)

      -- A1: 0012's open-edge ordinate at x = 0.5, the middle station of 201 points.
      local pts = bs.Naca.parse("0012"):points(1, 201, false)
      t.eq(#pts, 201)
      t.ok(pts[101][1] == 0 and pts[101][2] == 0, "A1: the leading edge in the middle")
      t.near(pts[51][1], 0.5, 1e-15, "A1 x")
      t.near(pts[51][2], 0.052940252, 1e-9, "A1 y")
      -- A5: seven points, the leading edge in the middle, the upper surface first.
      local seven = n:points(1, 7)
      t.eq(#seven, 7)
      t.ok(seven[4][1] == 0 and seven[4][2] == 0, "A5: the middle point is (0, 0)")
      t.ok(seven[2][2] > 0 and seven[6][2] < 0, "A5: upper surface first")
      t.ok(seven[1][1] == 1 and seven[1][2] == 0 and seven[7][1] == 1 and seven[7][2] == 0, "a closed trailing edge")

      local f = bs.Naca.parse("4412")
      local controls, err = f:spline(50)
      t.eq(#controls, 32)
      t.ok(controls[1][1] == 50 and controls[1][2] == 0 and controls[32][1] == 50 and controls[32][2] == 0, "the ends")
      t.ok(err > 0 and err < 1e-4 * 50, "spline error " .. tostring(err))
      local p, perr = f:profile(50, false)
      t.ok(getmetatable(p) == bs.Profile, "a Profile")
      t.ok(perr > 0 and perr <= 5e-4, "profile error " .. tostring(perr))

      t.raises(function() bs.Naca.parse("12") end, "^naca_parse: ")
      t.eq(t.raises(function() bs.Naca.parse("26012") end).message, "naca_parse: 5-digit positions are 1 to 5")
      t.raises(function() n:points(0) end, "^naca_points: ")
      t.raises(function() n:points(1, 8) end, "^naca_points: ")
      t.raises(function() n:points(1, 7.5) end, "^naca_points: ")
      t.raises(function() n:spline(1, 7) end, "^naca_spline: ")
      t.raises(function() n:profile(1, true, -1) end, "^profile_naca: ")
      t.raises(function() bs.Naca.four(0.02, 0.4, 0.5):points(1) end, "^naca_points: ")
    end)

    -- Clockwork plan 3's hand-computed check figures: the driver a unit disc at local (3, 0) about
    -- (5, 0), turned to pi (world (2, 0)); the follower a unit disc at local (2, 0) about the origin.
    t.test("contact settle: S1, S5, S6, the default tolerance, the refusal by name", function()
      local d, f = bs.Profile.circle(1):translate(3, 0), bs.Profile.circle(1):translate(2, 0)
      local h = math.sqrt(3) / 2
      -- S1: clockwise from pi to pi/3.
      local s = bs.contact_settle(d, { 5, 0 }, math.pi, f, { 0, 0 }, math.pi, -1, { tolerance = 1e-11 })
      t.ok(getmetatable(s) == bs.Settle and getmetatable(s.contact) == bs.SettleContact, tostring(s))
      t.near(s.value, math.pi / 3, 1e-9, "S1 value")
      t.eq(s.recoiled, false)
      t.ok(s.steps > 0, "S1 steps: " .. tostring(s.steps))
      t.near(s.contact.point[1], 1.5, 1e-9, "S1 point x")
      t.near(s.contact.point[2], h, 1e-9, "S1 point y")
      t.near(s.contact.normal[1], -0.5, 1e-9, "S1 normal x")
      t.near(s.contact.normal[2], h, 1e-9, "S1 normal y")
      t.eq(s.contact.driver[1], 0)
      t.eq(s.contact.follower[1], 0)
      -- S5: counter-clockwise to the limit 3 pi / 2 without contact.
      s = bs.contact_settle(d, { 5, 0 }, math.pi, f, { 0, 0 }, math.pi, 1, { limit = 1.5 * math.pi, tolerance = 1e-11 })
      t.eq(s.value, 1.5 * math.pi)
      t.eq(s.contact, nil)
      t.eq(s.recoiled, false)
      -- S6: from pi/6 (overlapping): recoiled to pi/3.
      s = bs.contact_settle(d, { 5, 0 }, math.pi, f, { 0, 0 }, math.pi / 6, -1, { tolerance = 1e-11 })
      t.near(s.value, math.pi / 3, 1e-9, "S6 value")
      t.ok(s.contact ~= nil, "S6 touches")
      t.eq(s.recoiled, true)
      -- No tolerance is the default: 1e-9 of either placed disc's diagonal, 2 sqrt 2.
      local plain = bs.contact_settle(d, { 5, 0 }, math.pi, f, { 0, 0 }, math.pi, -1)
      local given = bs.contact_settle(d, { 5, 0 }, math.pi, f, { 0, 0 }, math.pi, -1, { tolerance = 2e-9 * math.sqrt(2) })
      t.eq(plain.value, given.value)
      t.eq(plain.steps, given.steps)

      t.raises(function() bs.contact_settle(d, { 5, 0 }, math.pi, f, { 0, 0 }, math.pi, 0) end, "^contact_settle: ")
      t.raises(function() bs.contact_settle(d, { 5, 0 }, math.pi, f, { 0, 0 }, math.pi, -1, { tol = 1 }) end, "^contact_settle: ")
    end)

    t.test("sheets from curves: trim_by_curve and join refuse by name", function()
      local sheet = rect_sheet({ 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, 20, 20)
      local ring = exact_circle({ 0, 0, 0 }, 5)
      t.raises(function() sheet:trim_by_curve(ring, "middle") end,
        "^trim_by_curve: keep must be 'outside', 'inside', 'left' or 'right', not 'middle'$")
      t.raises(function() sheet:trim_by_curve(exact_circle({ 100, 0, 0 }, 5), "inside") end,
        "^trim_by_curve: .*nothing of the sheet lies inside")
      t.raises(function() sheet:split_by_curve(ring, { 0, 0, 0 }) end, "^split_by_curve: .*direction is zero")
      t.raises(function() bs.Solid.join_sheets({}) end, "^join_sheets: no sheets")
      t.raises(function() bs.Solid.join_sheets({ sheet }, -1) end, "^join_sheets: .*tolerance")
    end)

    t.test("sheets from curves: continuity, match and blend", function()
      local a = bs.Solid.loft_curves({ line({ -1, 0, 0 }, { 0, 0, 0 }), line({ -1, 1, 0 }, { 0, 1, 0 }) }, 1)
      local b = bs.Solid.loft_curves({ line({ 0, 0, 0 }, { 0, 0, 1 }), line({ 0, 1, 0 }, { 0, 1, 1 }) }, 1)
      local r = a:continuity("u1", b, "u0", nil, nil, 32)
      t.ok(r.gap <= 1e-12, "gap")
      t.ok(math.abs(r.angle - pi / 2) <= 1e-9, "angle")
      t.ok(r.samples >= 33, "samples")
      t.eq(#r.gap_at, 3)
      t.eq(#r.angle_at, 3)
      t.eq(#r.curvature_at, 3)
      t.eq(getmetatable(r), bs.Continuity)
      t.ok(tostring(r):find("Continuity(gap=", 1, true) ~= nil, tostring(r))
      -- Where each worst is found: a tilted, lifted b leaves the widest gap at one end of the seam
      -- (y = 1) and the widest angle at the other (y = 0, where it stands square to a).
      local tilted = bs.Solid.loft_curves({ line({ 0, 0, 0 }, { 0, 0, 1 }), line({ 0, 1, 0.5 }, { 0.5, 1, 1.5 }) }, 1)
      local k = a:continuity("u1", tilted, "u0")
      t.ok(k.gap > 0.3 and k.gap_at[2] > 0.9, "the gap is widest at y = 1: " .. tostring(k.gap_at[2]))
      t.ok(k.angle > 1.0 and k.angle_at[2] < 0.1, "the angle is widest at y = 0: " .. tostring(k.angle_at[2]))
      t.eq(#k.curvature_at, 3)
      local m = a:match("u1", b, "u0", 1)
      r = m:continuity("u1", b, "u0")
      t.ok(r.gap <= 1e-10 and r.angle <= 1e-8, "matched")
      local blend = bs.Solid.blend_sides(a, "u0", b, "u1", 2)
      r = blend:continuity("v0", a, "u0")
      t.ok(r.gap <= 1e-10 and r.angle <= 1e-8 and r.curvature <= 1e-6, "blended")
      t.raises(function() a:continuity("w2", b, "u0") end, "^a side is 'u0', 'u1', 'v0' or 'v1', not 'w2'$")
      t.raises(function() a:match("u1", b, "x") end, "^a side is 'u0'")
      t.raises(function() bs.Solid.blend_sides(a, "u0", b, nil) end, "^a side is 'u0'")
      t.raises(function() a:match("u1", b, "u0", 3) end, "^match_side: ")
    end)

    -- The Python reference's test_a_traced_roof_faired_has_no_inflection_past_the_header.
    t.test("fair: a traced roof faired has no inflection past the header", function()
      local roof_xz = { { 1717, 1110 }, { 1848, 1191 }, { 1979, 1262 }, { 2110, 1330 }, { 2242, 1356 }, { 2504, 1367 },
        { 2767, 1369 }, { 3029, 1364 }, { 3160, 1354 }, { 3423, 1304 }, { 3554, 1251 }, { 3686, 1207 }, { 3817, 1165 },
        { 3948, 1123 }, { 4079, 1078 } }
      local pts = {}
      for i, p in ipairs(roof_xz) do pts[i] = { p[1], 0.0, p[2] } end
      local function d3(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) end
      -- the parameter of the curve's nearest of 400 even samples to point 4 (the header)
      local function header(c)
        local best
        for _, a in ipairs(c:divide_by_count(400)) do
          if best == nil or d3(a.point, pts[5]) < d3(best.point, pts[5]) then best = a end
        end
        return best.parameter
      end
      local through = bs.NurbsCurve.through(pts)
      local t_header = header(through)
      local wobbles = {}
      for _, a in ipairs(through:inflections()) do
        if a.parameter > t_header then wobbles[#wobbles + 1] = a end
      end
      t.ok(#wobbles >= 3, "wobbles past the header: " .. #wobbles)
      for _, a in ipairs(wobbles) do
        t.ok(d3(through:point(a.parameter), a.point) < 1e-9 and a.error == 0, "an inflection lies on the curve")
      end
      local tolerance = 5.25   -- two pixels of the drawing
      local roof = bs.NurbsCurve.fair(pts, nil, tolerance, { 4, nil })
      t.eq(roof.degree, 5)
      t.ok(roof.fit_error >= 0 and roof.fit_error <= tolerance, "fit_error " .. tostring(roof.fit_error))
      t_header = header(roof)
      local past = 0
      for _, a in ipairs(roof:inflections()) do
        if a.parameter > t_header + 1e-6 then past = past + 1 end
      end
      t.eq(past, 0, "no inflection past the header")
      local k = roof:knot_continuity()
      t.eq(getmetatable(k), bs.KnotContinuity)
      t.ok(k.angle < 1e-6 and k.curvature < 1e-9, tostring(k))
      t.eq(#k.angle_at, 3)
      t.eq(#k.curvature_at, 3)
      t.ok(tostring(k):find("KnotContinuity(angle=", 1, true) ~= nil, tostring(k))
      -- Too tight to hold: refused in the library's words, not a curve that turns over.
      t.raises(function() bs.NurbsCurve.fair(pts, nil, 0.05, true) end, "^nurbs_curve_fair: .*no curve free of inflections")
      t.raises(function() bs.NurbsCurve.fair(pts, 2, tolerance) end, "^nurbs_curve_fair: .*degree 2")
      -- Faired from the wobbly curve itself, its own parameters naming the span.
      local faired = through:faired(nil, 1.5 * tolerance, through.domain)
      t.eq(#faired:inflections(), 0)
      t.ok(faired.fit_error <= 1.6 * tolerance, "faired fit_error " .. tostring(faired.fit_error))
    end)

    -- The Python reference's test_edge_continuity_reads_a_crease_and_a_fillet_seam.
    t.test("edge continuity: reads a crease and a fillet seam", function()
      local block = bs.Solid.cuboid(40, 30, 20)
      local r = block:edge_continuity(0, 16)
      t.eq(getmetatable(r), bs.Continuity)
      t.ok(math.abs(r.angle - pi / 2) < 1e-9 and r.gap < 1e-9 and r.curvature < 1e-9, tostring(r))
      t.eq(r.samples, 17)
      local rounded = block:fillet({ 0 }, 4.0)
      local seams = {}
      for _, e in ipairs(rounded.edge_rows) do
        local ok, k = pcall(function() return rounded:edge_continuity(e) end)
        if ok then
          if k.angle < 1e-6 then seams[#seams + 1] = k end
        else
          t.eq(getmetatable(k), bs.BuildError, "an edge of one face")
        end
      end
      -- The fillet's two tangent seams, its curvature a quarter where the flat faces' is zero.
      t.eq(#seams, 2)
      for _, k in ipairs(seams) do t.ok(math.abs(k.curvature - 0.25) < 1e-4, tostring(k.curvature)) end
      t.raises(function() block:edge_continuity(999) end, "^edge_continuity: ")
    end)

    -- The Python reference's test_a_wobbly_loft_faired_turns_no_curvature_over.
    t.test("surface fairing: a wobbly loft faired turns no curvature over", function()
      -- Eleven lines across a shallow arch, each lifted or dropped by 0.4 in turn: a loft
      -- through them ripples between every pair.
      local lines = {}
      for k = 0, 10 do
        local x = 10.0 * k
        local z = -0.01 * (x - 50.0) ^ 2 + (k % 2 == 0 and 0.4 or -0.4)
        lines[#lines + 1] = line({ x, 0.0, z }, { x, 40.0, z })
      end
      local loft = bs.Solid.loft_curves(lines, 3)
      local tt = loft:curvature_turns(nil, 32)
      t.eq(getmetatable(tt), bs.CurvatureTurns)
      t.eq(tt.samples, 32)
      t.ok(#tt.mean_turns > 0 and tt.mean_positive + tt.mean_negative > 1, tostring(tt))
      for _, a in ipairs(tt.mean_turns) do
        local n = math.sqrt(a.tangent[1] ^ 2 + a.tangent[2] ^ 2 + a.tangent[3] ^ 2)
        t.ok(math.abs(n - 1) < 1e-9 and a.point[1] >= 0 and a.point[1] <= 100 and a.point[3] > -26 and a.point[3] < 1, "a turn on the sheet")
      end
      t.ok(tostring(tt):find("CurvatureTurns(gaussian=", 1, true) ~= nil, tostring(tt))
      -- The lines run along u, the loft's v across them: the end lines kept, held along v.
      local faired = loft:faired(1.0, nil, nil, { u0 = false, u1 = false, v0 = 0, v1 = 0 }, "v")
      t.ok(faired.sheet_error >= 0 and faired.sheet_error <= 1.05, "sheet_error " .. tostring(faired.sheet_error))
      local f = faired:curvature_turns()
      t.eq(#f.mean_turns, 0)
      t.eq(f.mean_positive + f.mean_negative, 1)
      -- The same levels in side order.
      local same = loft:faired(1.0, nil, nil, { false, false, 0, 0 }, "v")
      t.ok(math.abs(same.sheet_error - faired.sheet_error) < 1e-12, "the list form reads the same")
      local coarse = loft:faired(1.0, nil, { 6, 8 }, { false, false, 0, 0 }, "v")
      t.ok(coarse.sheet_error <= 1.05 and #coarse:curvature_turns().mean_turns == 0, "on a coarse net")
      t.raises(function() loft:faired(1.0, 2) end, "^surface_faired: .*degree 2")
      t.raises(function() loft:faired(0.01, nil, nil, { false, false, 0, 0 }, "v") end, "^surface_faired: .*no fair free of inflections")
      t.raises(function() loft:faired(nil, nil, nil, { w0 = 0 }) end, "'u0', 'u1', 'v0' or 'v1'")
      t.raises(function() loft:faired(nil, nil, nil, nil, "w") end, "no_inflection")
      t.raises(function() loft:curvature_turns(7) end, "^curvature_turns: ")
    end)

    -- The Python reference's test_highlight_kink_runs_straight_across_planes_and_kinks_at_a_fillet_seam.
    t.test("highlight kink: runs straight across planes and kinks at a fillet seam", function()
      local block = bs.Solid.cuboid(2, 2, 2)
      local k = block:highlight_kink(0, 16)
      t.eq(getmetatable(k), bs.HighlightKink)
      t.ok(k.angle < 1e-9, tostring(k))
      t.eq(k.samples, 17)
      t.eq(#k.at, 3)
      local rounded = block:fillet({ 0 }, 0.5)
      local worst
      for _, e in ipairs(rounded.edge_rows) do
        local ok, kk = pcall(function() return rounded:highlight_kink(e) end)
        if ok then
          if worst == nil or kk.angle > worst.angle then worst = kk end
        else
          t.eq(getmetatable(kk), bs.BuildError, "an edge of one face")
        end
      end
      -- Where the fillet's curvature meets a flat face's, the highlight lines break.
      t.ok(worst.angle > math.rad(45), tostring(worst))
      local d = worst.light_direction
      t.ok(math.abs(math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2) - 1) < 1e-9, "a unit light direction")
      t.raises(function() block:highlight_kink(999) end, "^highlight_kink: ")
    end)

    do
    -- The Python reference's draft tests: a 2 x 3 x 4 box's +x side drafted 5 degrees about its
    -- bottom loses a wedge of h^2 w tan(5)/2; the box's analysis reads its six kinds.
    local function draft_plane(z) return { 0, 0, z, 1, 0, 0, 0, 1, 0, 0, 0, 1 } end
    local function draft_facing(s, n)
      for f = 0, s.face_count - 1 do
        local fr = s:face_frame(f)
        local z = fr._v and { fr._v[10], fr._v[11], fr._v[12] } or { fr[10], fr[11], fr[12] }
        if math.abs(z[1] - n[1]) < 1e-9 and math.abs(z[2] - n[2]) < 1e-9 and math.abs(z[3] - n[3]) < 1e-9 then return f end
      end
      error("no face facing " .. table.concat(n, ", "))
    end

    t.test("draft: a box side drafted 5 degrees to the closed form, two-sided, the angle at a point", function()
      local a = math.rad(5)
      local block = bs.Solid.cuboid(2, 3, 4)
      local side = draft_facing(block, { 1, 0, 0 })
      local out = block:draft({ side }, draft_plane(-2), a)
      t.eq(out.face_count, 6)
      local want = 24 - 16 * 3 * math.tan(a) / 2
      t.ok(math.abs(out:mass().volume - want) <= 1e-9 * want, "volume " .. out:mass().volume)
      local at = out:draft_angle_at(side, { 5, 0, 0 }, { 0, 0, 2 })
      t.eq(getmetatable(at), bs.DraftPoint)
      t.ok(math.abs(at.angle - a) <= 1e-12 and at.uv ~= nil, tostring(at))
      t.ok(math.abs(at.normal[1] - math.cos(a)) <= 1e-12 and math.abs(at.normal[3] - math.sin(a)) <= 1e-12, tostring(at))
      -- One face as a number reads as the list of it.
      t.ok(math.abs(block:draft(side, draft_plane(-2), a, 0):mass().volume - want) <= 1e-9 * want, "one face as a number")
      local both = block:draft_two_sided({ side }, draft_plane(0), a, a)
      local want_both = 24 - 2 * (4 * 3 * math.tan(a) / 2)
      t.ok(math.abs(both:mass().volume - want_both) <= 1e-9 * want_both, "two-sided volume " .. both:mass().volume)
    end)

    t.test("draft analysis: a box reads its six kinds, a drafted side reads positive", function()
      local block = bs.Solid.cuboid(2, 3, 4)
      local top, bottom = draft_facing(block, { 0, 0, 1 }), draft_facing(block, { 0, 0, -1 })
      local side = draft_facing(block, { 1, 0, 0 })
      local rows = block:draft_analysis({ 0, 0, 1 })
      t.eq(#rows, 6)
      for i, r in ipairs(rows) do
        t.eq(getmetatable(r), bs.FaceDraft)
        t.eq(r.face, i - 1)
        t.eq(r.kind, r.face == top and "positive" or r.face == bottom and "negative" or "vertical")
        t.ok(r.undercut == 0 and r.area > 0, tostring(r))
      end
      local tp = rows[top + 1]
      t.ok(math.abs(tp.min - math.pi / 2) <= 1e-9 and math.abs(tp.area - 6) <= 1e-9 and tp.positive == tp.area, tostring(tp))
      local drafted = block:draft({ side }, draft_plane(-2), math.rad(5)):draft_analysis({ 0, 0, 1 }, math.rad(1), nil)
      t.eq(drafted[side + 1].kind, "positive")
      t.ok(math.abs(drafted[side + 1].min - math.rad(5)) <= 1e-9, tostring(drafted[side + 1]))
    end)

    t.test("draft: refusals are named", function()
      local block = bs.Solid.cuboid(2, 3, 4)
      local top = draft_facing(block, { 0, 0, 1 })
      t.raises(function() block:draft({ top }, draft_plane(0), 0.1) end, "^draft: ")
      t.raises(function() block:draft({}, draft_plane(0), 0.1) end, "^draft: ")
      t.raises(function() block:draft_two_sided({ 0, 0 }, draft_plane(0), 0.1, 0.1) end, "^draft: ")
      t.raises(function() block:draft_angle_at(9, { 0, 0, 0 }, { 0, 0, 1 }) end, "^draft_angle_at: face 9 of 6")
      t.raises(function() block:draft_angle_at(0, { 0, 0, 0 }, { 0, 0, 0 }) end, "^draft_angle_at: ")
      t.raises(function() block:draft_analysis({ 0, 0, 1 }, 2.0) end, "^draft_analysis: ")
      t.raises(function() block:draft("0", draft_plane(0), 0.1) end, "^draft: face must be a list")
    end)
    end

    do
    -- The Python reference's parting-line tools: a face's exact area, curvature rates, split
    -- edges, isoclines and the body draft, to the same numbers.
    local function parting_edges_at_z(solid, z)
      local out = {}
      for _, e in ipairs(solid.edge_rows) do
        local all = true
        for _, seg in ipairs(e.segments) do
          for _, p in ipairs(seg) do
            if math.abs(p[3] - z) >= 1e-9 then all = false end
          end
        end
        if all then out[#out + 1] = e.index end
      end
      return out
    end

    t.test("face area: a box and a can read each face exactly, a face past the end is refused", function()
      local block = bs.Solid.cuboid(40, 30, 20)
      local areas = {}
      for f = 0, block.face_count - 1 do
        local r = block:face_area(f)
        t.eq(getmetatable(r), bs.FaceArea)
        t.ok(r.accuracy_met == true and r.from_mesh == false, tostring(r))
        areas[#areas + 1] = r.area
      end
      table.sort(areas)
      local want = { 600, 600, 800, 800, 1200, 1200 }
      t.eq(#areas, 6)
      for i = 1, 6 do t.near(areas[i], want[i], 1e-9, "box face " .. i) end
      local can = bs.Solid.cylinder(5, 8)
      local can_areas, sum = {}, 0
      for f = 0, can.face_count - 1 do
        can_areas[#can_areas + 1] = can:face_area(f, 1e-12).area
        sum = sum + can_areas[#can_areas]
      end
      table.sort(can_areas)
      local can_want = { 25 * math.pi, 25 * math.pi, 80 * math.pi }
      t.eq(#can_areas, 3)
      for i = 1, 3 do t.near(can_areas[i], can_want[i], 1e-10 * can_want[i], "can face " .. i) end
      t.near(sum, can:mass().area, 1e-9 * sum, "the faces add up to the body")
      t.raises(function() block:face_area(6) end, "^face_area: face 6 of 6")
      t.raises(function() block:face_area(0, 0 / 0) end, "^face_area: ")
    end)

    t.test("faces_mass: a can's wall measures as a shell, its rims as a wire, bad sets are refused", function()
      -- test_cadaclysm_blacksmith.py's figures: a can of radius 5, height 8.
      local can = bs.Solid.cylinder(5, 8)
      local function rel(got, want, r, what) t.near(got, want, r * math.abs(want), what) end
      local wall = {}
      for f = 0, can.face_count - 1 do
        if math.abs(can:face_area(f).area - 80 * math.pi) <= 1e-6 then wall[#wall + 1] = f end
      end
      t.eq(#wall, 1)
      local shell = can:faces_mass(wall, 1e-9)
      t.eq(getmetatable(shell), bs.AreaMass)
      t.eq(shell.accuracy_met, true)
      t.eq(shell.from_polyline, nil)
      rel(shell.area, 80 * math.pi, 1e-9, "wall area")
      local across = 80 * math.pi * (12.5 + 64 / 12)
      local moments = { across, across, 80 * math.pi * 25 }
      for i = 1, 3 do rel(shell.principal_moments[i], moments[i], 1e-8, "wall moment " .. i) end
      rel(shell.radii[3], 5, 1e-8, "wall radius of gyration")
      local rims = {}
      for _, e in ipairs(can.edge_rows) do
        if math.abs(can:edge_length(e.index).length - 10 * math.pi) <= 1e-6 then rims[#rims + 1] = e end
      end
      t.eq(#rims, 2)
      local wire = can:edges_mass(rims, 1e-9)
      t.eq(getmetatable(wire), bs.LengthMass)
      rel(wire.length, 20 * math.pi, 1e-9, "rims length")
      local wire_moments = { 20 * math.pi * 25, 20 * math.pi * 28.5, 20 * math.pi * 28.5 }
      for i = 1, 3 do rel(wire.principal_moments[i], wire_moments[i], 1e-9, "rims moment " .. i) end
      rel(can:edges_mass({ rims[1].index, rims[2].index }, 1e-9).length, 20 * math.pi, 1e-9, "rims by index")
      t.raises(function() can:faces_mass({}) end, "^faces_mass: no faces to measure")
      t.raises(function() can:faces_mass({ 0, 0 }) end, "^faces_mass: face 0 named twice")
      t.raises(function() can:edges_mass({ 99 }) end, "^edges_mass: edge 99 of ")
      t.raises(function() can:faces_mass(0) end, "^faces_mass: faces must be a list")
    end)

    t.test("curvature rates: a torus surface's third derivatives and rates match differences", function()
      local s = bs.Solid.torus(10, 3):face_surface(0)
      local dom = s.domain
      local u0, u1, v0, v1 = dom[1][1], dom[1][2], dom[2][1], dom[2][2]
      local u, v = u0 + 0.37 * (u1 - u0), v0 + 0.21 * (v1 - v0)
      local d3 = { s:third_derivatives(u, v) }
      t.eq(#d3, 10)
      local d2 = { s:second_derivatives(u, v) }
      for i = 1, 6 do
        for j = 1, 3 do t.near(d3[i][j], d2[i][j], 1e-9, ("derivative %d.%d"):format(i, j)) end
      end
      local most = 0
      local steps = { { 1e-5 * (u1 - u0), 0 }, { 0, 1e-5 * (v1 - v0) } }
      for k = 1, 2 do
        local du, dv = steps[k][1], steps[k][2]
        local along = d3[1 + k]
        local n = math.sqrt(along[1] ^ 2 + along[2] ^ 2 + along[3] ^ 2)
        local c = s:curvature_derivative(u, v, along)
        t.eq(getmetatable(c), bs.CurvatureDerivative)
        t.eq(c.umbilic, false)
        for j = 1, 3 do t.near(c.direction[j], along[j] / n, 1e-12, "direction " .. j) end
        local h = du + dv
        local lo, hi = s:curvature(u - du, v - dv), s:curvature(u + du, v + dv)
        local fd_g = (hi.gaussian - lo.gaussian) / (2 * h * n)
        local fd_m = (hi.mean - lo.mean) / (2 * h * n)
        t.near(c.d_gaussian, fd_g, 1e-5 * (1e-3 + math.abs(fd_g)), "d_gaussian along " .. k)
        t.near(c.d_mean, fd_m, 1e-5 * (1e-3 + math.abs(fd_m)), "d_mean along " .. k)
        local gd, md = 0, 0
        for j = 1, 3 do
          gd = gd + c.grad_gaussian[j] * c.direction[j]
          md = md + c.grad_mean[j] * c.direction[j]
        end
        t.near(gd, c.d_gaussian, 1e-9 * (1 + math.abs(c.d_gaussian)), "grad_gaussian . direction")
        t.near(md, c.d_mean, 1e-9 * (1 + math.abs(c.d_mean)), "grad_mean . direction")
        most = math.max(most, math.abs(c.d_gaussian))
      end
      t.ok(most > 1e-4, "the Gaussian curvature changes along one of the two: " .. most)
      t.raises(function() s:curvature_derivative(u, v, s:normal_at(u, v)) end, "^nurbs_surface_curvature_derivative: ")
      t.raises(function() s:third_derivatives(u1 + 1, v) end, "^nurbs_surface_third_derivatives: ")
    end)

    t.test("curvature rates: a sphere is umbilic everywhere, its rates zero", function()
      local s = bs.Solid.sphere(4):face_surface(0)
      local dom = s.domain
      local c = s:curvature_derivative((dom[1][1] + dom[1][2]) / 2, dom[2][1] + 0.3 * (dom[2][2] - dom[2][1]), { 1, 1, 1 })
      t.eq(c.umbilic, true)
      t.near(math.abs(c.k1), 0.25, 1e-12, "k1")
      t.near(c.k1, c.k2, 1e-12, "k1 == k2")
      for _, x in ipairs({ c.d_k1, c.d_k2, c.d_gaussian, c.d_mean }) do t.ok(math.abs(x) < 1e-9, tostring(c)) end
    end)

    t.test("split edge: a box edge cut into three, refusals named", function()
      local block = bs.Solid.cuboid(40, 30, 20)
      local long
      for _, e in ipairs(block.edge_rows) do
        if math.abs(block:edge_length(e.index).length - 40) < 1e-9 then long = e break end
      end
      t.ok(long ~= nil, "a 40 long edge")
      local out = block:split_edge(long, { 0.75, 0.25 })
      t.eq(#out.edge_rows, 14)
      t.eq(out.face_count, 6)
      t.near(out:mass().volume, 24000, 24000 * 1e-12, "volume")
      local tens = 0
      for e = 0, 13 do
        if math.abs(out:edge_length(e).length - 10) < 1e-9 then tens = tens + 1 end
      end
      t.eq(tens, 2)
      t.eq(#block:split_edge(long.index, 0.5).edge_rows, 13)
      t.raises(function() block:split_edge(12, { 0.5 }) end, "^split_edge: edge 12 of 12")
      t.raises(function() block:split_edge(0, {}) end, "^split_edge: no fractions")
      t.raises(function() block:split_edge(0, { 0.5, 0.5 }) end, "^split_edge: the fraction 0%.5 is given twice")
    end)

    t.test("isoclines: a ball's 30 degree isocline is the circle at z = 5, the split along it", function()
      local ball = bs.Solid.sphere(10)
      local curves = ball:isoclines({ 0, 0, 1 }, math.rad(30))
      t.ok(#curves >= 1, "at least one curve")
      for _, c in ipairs(curves) do
        t.eq(getmetatable(c), bs.Isocline)
        t.ok(c.exact == true and c.error == 0, tostring(c))
        t.ok(c.face >= 0 and c.face < ball.face_count, tostring(c))
        local d = c.curve.domain
        for k = 0, 8 do
          local p = c.curve:point(d[1] + (d[2] - d[1]) * k / 8)
          t.near(math.sqrt(p[1] ^ 2 + p[2] ^ 2 + p[3] ^ 2), 10, 1e-9, "on the ball")
          t.near(p[3], 5, 1e-9, "at z = 5")
        end
      end
      local split = ball:split_along_isocline({ 0, 0, 1 }, math.rad(30))
      t.ok(split.face_count > ball.face_count, "more faces: " .. split.face_count)
      local vol = ball:mass().volume
      t.near(split:mass().volume, vol, 1e-8 * vol, "volume kept")
      t.raises(function() ball:isoclines({ 0, 0, 0 }, 0.1) end, "^isoclines: ")
      t.raises(function() ball:isoclines({ 0, 0, 1 }, math.pi / 2) end, "^isoclines: ")
      t.raises(function() ball:split_along_isocline({ 0, 0, 1 }, 0 / 0) end, "^split_along_isocline: ")
    end)

    t.test("body draft: a box drafted about its bottom is the frustum, refusals named", function()
      local block = bs.Solid.cuboid(40, 30, 20)
      local bottom = parting_edges_at_z(block, -10)
      t.eq(#bottom, 4)
      local a = math.rad(5)
      local out = block:body_draft(bottom, { 0, 0, 1 }, a, a)
      local tt = 20 * math.tan(a)
      local want = 20 / 6 * (40 * 30 + 4 * (40 - tt) * (30 - tt) + (40 - 2 * tt) * (30 - 2 * tt))
      t.eq(out.face_count, 6)
      t.near(out:mass().volume, want, 1e-8 * want, "frustum volume")
      local edges, as_edges = block.edge_rows, {}
      for i, e in ipairs(bottom) do as_edges[i] = edges[e + 1] end
      t.near(block:body_draft(as_edges, { 0, 0, 1 }, a, a):mass().volume, want, 1e-8 * want, "Edge objects")
      t.raises(function() block:body_draft({}, { 0, 0, 1 }, a, a) end, "^body_draft: no parting edges")
      t.raises(function() block:body_draft({ bottom[1], parting_edges_at_z(block, 10)[1] }, { 0, 0, 1 }, a, a) end,
        "^body_draft: the parting edges do not lie in one plane")
      t.raises(function() block:body_draft(0, { 0, 0, 1 }, a, a) end, "^body_draft: edges must be a list")
    end)
    end

    do
    -- The Python reference's sheet-metal and unroll tests: a 60 x 40 plate of 1 flanged 15 up all
    -- round reads its four bends, unfolds to the closed form and folds back; a can unrolls.
    local function sheet_face_at(s, n, z)
      for f = 0, s.face_count - 1 do
        local fr = s:face_frame(f)
        if math.abs(fr[10] - n[1]) < 1e-9 and math.abs(fr[11] - n[2]) < 1e-9 and math.abs(fr[12] - n[3]) < 1e-9
            and math.abs(fr[3] - z) < 1e-9 then
          return f
        end
      end
      error("no face facing " .. table.concat(n, ", ") .. " at z " .. z)
    end
    local function sheet_tray()
      local rule = bs.SheetRule(1.0)
      local plate = bs.Solid.sheet_base(bs.Profile.rect(60, 40), rule)
      local top = sheet_face_at(plate, { 0, 0, 1 }, 0)
      local edges = {}
      for _, e in ipairs(plate.edge_rows) do
        if e.faces[1] == top or e.faces[2] == top then edges[#edges + 1] = e end
      end
      t.eq(#edges, 4)
      return rule, plate, plate:sheet_flange(edges, pi / 2, 15, rule)
    end
    local function rel(a, b, r, message) t.ok(math.abs(a - b) <= r * math.abs(b), (message or "") .. ": " .. a .. " vs " .. b) end

    t.test("sheet metal: a tray reads, unfolds and folds back", function()
      local rule, plate, tray = sheet_tray()
      rel(plate:mass().volume, 2400, 1e-12, "plate")
      t.ok(tray:is_sheet_metal() and not bs.Solid.cuboid(10, 10, 10):is_sheet_metal(), "is_sheet_metal")
      local info = tray:sheet_info()
      t.eq(getmetatable(info), bs.SheetInfo)
      t.near(info.thickness, 1, 1e-9)
      t.eq(#info.bends, 4)
      for _, b in ipairs(info.bends) do
        t.eq(getmetatable(b), bs.BendInfo)
        t.near(b.radius, 1, 1e-9)
        t.near(math.abs(b.angle), pi / 2, 1e-9, tostring(b))
      end
      t.eq(#tray:sheet_bend_faces(), 8)
      local flat = tray:flat_pattern(sheet_face_at(tray, { 0, 0, 1 }, 0), rule)
      t.eq(getmetatable(flat), bs.FlatPattern)
      local allowance = pi / 2 * (1 + 0.44)
      t.eq(#flat.bends, 4)
      for _, b in ipairs(flat.bends) do
        t.ok(b.up, tostring(b))
        t.near(b.allowance, allowance, 1e-9, tostring(b))
      end
      t.eq(#flat.frame, 12)
      local want = 2400 - pi + 2 * (58 + 38) * (15 - 2 + allowance)
      rel(flat.body:mass().volume, want, 1e-6, "flat body")
      local text = flat:dxf("mm", true, true, true)
      for _, layer in ipairs({ "OUTLINE", "BEND_UP", "BEND_EXTENT", "BEND_TABLE", "B4 UP 90" }) do
        t.ok(text:find(layer, 1, true) ~= nil, layer)
      end
      t.ok(flat:dxf():find("BEND_TABLE", 1, true) ~= nil, "dxf's table on by default")
      t.ok(flat:dxf("mm", true, false, true):find("BEND_TABLE", 1, true) == nil, "no table")
      local page = bs.Page("mm")
      page:add_flat_pattern(flat, nil, false, false, false)
      local plain = page.entity_count
      t.ok(plain > 0, "entities")
      page:add_flat_pattern(flat, { 200, 0 }, true, false, false)
      t.eq(page.entity_count - plain, plain + 8, "two zone edges a bend")
      -- The drawing view: a note a bend, a ruled table (6 + 8 rules, 35 cells), two dimensions of six.
      for _, v in ipairs({ { true, false, false, 4 }, { false, true, false, 6 + 8 + 35 }, { false, false, true, 12 } }) do
        local before = page.entity_count
        page:add_flat_pattern(flat, { 400, 0 }, false, v[2], false, v[1], v[3], false)
        t.eq(page.entity_count - before, plain + v[4], "the drawing view's entities")
      end
      local drawn = flat:dxf("mm", true, true, true, true, true, true)
      for _, layer in ipairs({ "BEND_NOTE", "DIMENSION", "FOLDED", "K-FACTOR", "DEDUCTION" }) do
        t.ok(drawn:find(layer, 1, true) ~= nil, layer)
      end
      local again = bs.Solid.fold_flat(flat.profile, flat.fold_bends, rule, flat.frame)
      rel(again:mass().volume, tray:mass().volume, 1e-6, "folded back")
      flat:close()
      t.raises(function() return flat.body end, "flat_pattern: closed")
    end)

    t.test("drawing_views: sections, details, breaks, dimensions and the hole table", function()
      local block = bs.Solid.cuboid(40, 20, 10)
      for _, x in ipairs({ -10, 10 }) do block = block:cut(bs.Solid.cylinder(3, 20):translate(x, 0, -10), 1e-3) end
      local page = bs.Page("mm")
      local top = page:add_model_view({ block }, { view = "top", at = { 100, 150 }, tolerance = 1e-4 })
      t.eq(top, 0)
      local a = page:add_derived_view(top, "section", { line = { { -30, 0 }, { 30, 0 } }, letter = "A" })
      -- The page's info is JSON text: the n-th view object's field, read by position.
      local function views(p)
        local text = p:info():match('"views":(%b[])')
        local out = {}
        for v in text:sub(2, -2):gmatch("%b{}") do out[#out + 1] = v end
        return out
      end
      local vs = views(page)
      t.near(tonumber(vs[a + 1]:match('"hatch_area":([%d%.eE+-]+)')), 280, 280e-6)
      t.ok(vs[a + 1]:find('"label":"SECTION A-A"', 1, true) ~= nil, "section label")
      local front = page:add_model_view({ block }, { at = { 300, 100 }, tolerance = 1e-4 })
      local above = page:add_derived_view(front, "projected", { side = "above" })
      local d = page:add_derived_view(above, "detail", { centre = { -10, 0 }, radius = 4, letter = "B" })
      t.eq(page:add_view_break(front, -10, 10), 0)
      vs = views(page)
      t.ok(vs[d + 1]:find('"label":"DETAIL B SCALE 2:1"', 1, true) ~= nil, "detail label")
      local x0, _, x1 = vs[front + 1]:match('"paper":%[([%d%.eE+-]+),([%d%.eE+-]+),([%d%.eE+-]+)')
      t.near(tonumber(x1) - tonumber(x0), 26, 1e-6)
      t.ok(page:svg():find("SECTION A-A", 1, true) ~= nil, "svg")
      t.ok(page:dxf():find("SECTION A-A", 1, true) ~= nil, "dxf")
      t.raises(function() page:add_derived_view(top, "section", { line = { { -30, 0 }, { 30, 0 } }, letter = "A" }) end, "already used")
      t.raises(function() page:add_derived_view(top, "projected", { sid = "above" }) end, "unknown option")

      local p2 = bs.Page("mm")
      local f2 = p2:add_model_view({ block }, { at = { 100, 100 }, tolerance = 1e-4 })
      local t2 = p2:add_derived_view(f2, "projected", { side = "above" })
      t.eq(p2:add_dimension(f2, "horizontal", { a = { -20, -10, -5 }, b = { point = { 20, -10, -5 } } }), 1)
      t.eq(p2:add_dimension(f2, "angular", { vertex = { -20, -10, -5 }, a = { 20, -10, -5 }, b = { -20, -10, 5 } }), 1)
      local texts = {}
      for text in p2:info():match('"dimensions":(%b[])'):gmatch('"text":"(.-)"') do texts[#texts + 1] = text end
      t.eq(table.concat(texts, "|"), "40|90\xC2\xB0")
      t.eq(p2:add_dimension(t2, "auto"), 7)
      t.eq(p2:add_hole_table(t2), 2)
      local info = p2:info()
      t.ok(info:find("\xC3\x986 THRU", 1, true) ~= nil, "table text")
      t.ok(info:find('"A1"', 1, true) ~= nil and info:find('"A2"', 1, true) ~= nil, "table rows")

      local s = bs.Sketch.new()
      local p0, p1, pp = s:add_point(-20, -10), s:add_point(20, -10), s:add_point(20, 10)
      local line = s:add_line(p0, p1)
      s:length(line, 40)
      s:vertical_distance(p1, pp, 20)
      s:distance(p0, pp, 44.72135955, false)
      local sk = bs.Page("mm")
      local view = sk:add_model_view({ block }, { view = "top", tolerance = 1e-4 })
      t.eq(sk:add_sketch_dimensions(view, s), 2)
      t.eq(sk:add_sketch_dimensions(view, s, { driven = true }), 3)
    end)

    t.test("drawing_completion: paper, layers, annotations, tables, parts list and PDF", function()
      local block = bs.Solid.cuboid(40, 20, 10)
      for _, x in ipairs({ -10, 10 }) do block = block:cut(bs.Solid.cylinder(3, 20):translate(x, 0, -10), 1e-3) end
      block = block:with_property("name", "Bracket"):with_property("part_number", "BR-7")
      local page = bs.Page("mm")
      t.eq(page:set_paper({ size = "iso-a4", title_block = { fields = { revision = "B" } } }), page)
      t.eq(page:set_layer("visible", { colour = { 0, 0, 1 }, weight = 0.35 }), page)
      local v = page:add_model_view({ block }, { view = "top", at = { 120, 140 }, scale = 2, tolerance = 1e-4, centre_marks = true })
      t.eq(v, 0)
      t.eq(page:add_annotation(v, "note", { text = "2 HOLES THRU", leader = { point = { 10, 3, 5 } } }), 1)
      t.eq(page:add_annotation(v, "gdt", { characteristic = "position", tolerance = 0.1, diameter = true, datums = { "A" },
        leader = { point = { -10, 3, 5 } } }), 1)
      t.eq(page:add_table("revision", { { rev = "B", description = "Holes moved", date = "2026-11-30", by = "RD" } }), 1)
      -- The page's info is JSON text: the paper's fields and the annotations' kinds, read by pattern.
      local info = page:info()
      local fields = info:match('"paper":%b{}'):match('"fields":(%b{})')
      for key, want in pairs({ title = "Bracket", number = "BR-7", revision = "B", scale = "2:1" }) do
        t.eq(fields:match('"' .. key .. '":"(.-)"'), want, key)
      end
      local kinds = {}
      for kind in info:match('"annotations":(%b[])'):gmatch('"kind":"(.-)"') do kinds[#kinds + 1] = kind end
      t.eq(table.concat(kinds, "|"), "centre_mark|centre_mark|note|gdt")

      local asm = bs.Assembly("top")
      asm:place(block, { { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } })
      t.eq(page:add_parts_list(asm, { balloons = 0, columns = { "part_number", "name" } }), 1)
      info = page:info()
      t.eq(info:match('"balloons":(%b[])'):match('"item":"(.-)"'), "1")
      local tables = {}
      for tbl in info:match('"tables":(%b[])'):sub(2, -2):gmatch("%b{}") do tables[#tables + 1] = tbl end
      local rows = {}
      for row in tables[2]:match('"rows":(%b[])'):sub(2, -2):gmatch("%b[]") do rows[#rows + 1] = row end
      t.eq(rows[2], '["1","1","BR-7","Bracket"]')

      local svg = page:svg()
      t.ok(svg:find('viewBox="0 0 297 210"', 1, true) ~= nil, "the A4 sheet")
      t.ok(svg:find("2 HOLES THRU", 1, true) ~= nil, "the note")
      local pdf = page:pdf()
      t.eq(pdf:sub(1, 8), "%PDF-1.7")
      t.ok(pdf:find("/MediaBox [0 0 841.8898 595.2756]", 1, true) ~= nil, "the A4 media box")

      local second = bs.Page("mm"):set_paper({ size = "ansi-b" })
      local both = bs.pages_pdf({ page, second })
      t.ok(both:find("/Count 2", 1, true) ~= nil, "two pages")
      t.ok(both:find("/MediaBox [0 0 1224 792]", 1, true) ~= nil, "the ANSI B media box")

      t.raises(function() page:set_paper({ size = "A9" }) end, "^page_set_paper: size")
      t.raises(function() page:add_annotation(5, "note", { text = "x" }) end, "no view 5")
      t.raises(function() bs.pages_pdf({}) end, "no pages")
    end)

    t.test("sheet metal: a hem, a fold, a contour and the library's default rule", function()
      local rule = bs.SheetRule(1.0)
      local plate = bs.Solid.sheet_base(bs.Profile.rect(60, 40), rule)
      local top = sheet_face_at(plate, { 0, 0, 1 }, 0)
      local edge
      for _, e in ipairs(plate.edge_rows) do
        if e.faces[1] == top or e.faces[2] == top then edge = e break end
      end
      local hemmed = plate:sheet_hem({ edge }, "open", 8, rule)
      t.ok(hemmed:is_sheet_metal(), "hemmed")
      t.eq(#hemmed:sheet_info().bends, 1)
      local folded = plate:sheet_fold(top, { { 0, -30, 0 }, { 0, 30, 0 } }, pi / 2, rule)
      t.eq(#folded:sheet_info().bends, 1)
      local u = bs.Solid.sheet_contour({ { 0, 0 }, { 30, 0 }, { 30, 20 } }, 10, rule, { 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0 })
      t.eq(#u:sheet_info().bends, 1)
      t.eq(#plate:sheet_hem({ edge }, "rope", 0, rule, 2):sheet_info().bends, 2, "a rope hem's curl in two halves")
      t.eq(#plate:sheet_hem({ edge }, "double", 8, rule):sheet_info().bends, 2)
      t.raises(function() plate:sheet_hem({ edge }, "folded", 8, rule) end, "^sheet_hem: kind ")
      t.raises(function() bs.Solid.sheet_base(bs.Profile.rect(10, 10), bs.SheetRule(1.0, { relief = "wavy" })) end, "^sheet_base: relief ")
      local d = bs.SheetRule.default(2)
      t.eq(getmetatable(d), bs.SheetRule)
      t.ok(d.thickness == 2 and d.bend_radius == 2 and math.abs(d.k_factor - 0.44) < 1e-12, tostring(d))
      t.ok(d.relief == "rectangular" and d.corner == "round", d.relief .. " " .. d.corner)
      t.raises(function() bs.SheetRule.default(-1) end, "^sheet_rule_default: ")
    end)

    t.test("sheet metal: a lofted flange unfolds", function()
      local rule = bs.SheetRule(1.0)
      local bottom = { { -10, -10, 0 }, { 10, -10, 0 }, { 10, 10, 0 }, { -10, 10, 0 } }
      local top = { { -15, -15, 20 }, { 15, -15, 20 }, { 15, 15, 20 }, { -15, 15, 20 } }
      local hopper = bs.Solid.sheet_lofted_flange(bottom, top, rule)
      local info = hopper:sheet_info()
      t.eq(#info.bends, 2)
      local flat = hopper:flat_pattern(info.fixed_face, rule)
      local again = bs.Solid.fold_flat(flat.profile, flat.fold_bends, rule, flat.frame)
      rel(again:mass().volume, hopper:mass().volume, 1e-6, "folded back")
      t.raises(function() bs.Solid.sheet_lofted_flange({ { 0, 0, 0 } }, top, rule) end, "^sheet_lofted_flange: ")
    end)

    t.test("sheet metal: rips, a join and corner breaks", function()
      local rule = bs.SheetRule(1.0)
      local plate = bs.Solid.sheet_base(bs.Profile.rect(60, 40), rule)
      local top, bottom = sheet_face_at(plate, { 0, 0, 1 }, 0), sheet_face_at(plate, { 0, 0, -1 }, -1)
      rel(plate:sheet_rip_points(top, { 0, -20, 0 }, { 0, 20, 0 }, 0.5):mass().volume, 2400 - 40 * 0.5, 1e-6, "ripped")
      t.raises(function() bs.Solid.cuboid(10, 10, 10):sheet_rip_face(0) end, "^sheet_rip_face: ")
      local across, rims = {}, {}
      for _, e in ipairs(plate.edge_rows) do
        local on_top = e.faces[1] == top or e.faces[2] == top
        local on_bottom = e.faces[1] == bottom or e.faces[2] == bottom
        if on_top then rims[#rims + 1] = e end
        if not on_top and not on_bottom then across[#across + 1] = e end
      end
      t.eq(#across, 4)
      local round = plate:sheet_fillet(across, 3, rule)
      t.ok(round:is_sheet_metal(), "rounded is sheet metal")
      rel(round:mass().volume, 2400 - (4 - pi) * 9, 1e-6, "rounded")
      rel(plate:sheet_chamfer({ across[1], across[2] }, 2, rule):mass().volume, 2400 - 4, 1e-6, "chamfered")
      t.raises(function() plate:sheet_join(rims[1], rims[1], rule) end, "^sheet_join: ")
    end)

    t.test("sheet metal: jogs, closed corners, trims and forms", function()
      local rule, plate, tray = sheet_tray()
      local top = sheet_face_at(plate, { 0, 0, 1 }, 0)
      local line = { { 10, -20, 0 }, { 10, 20, 0 } }
      local function flat_volume(s) return s:flat_pattern(s:sheet_info().fixed_face, rule).body:mass().volume end
      -- A jog of 5 at right angles: two bends; the flat keeps its length, or grows by what the jog
      -- takes over its projected advance (2 allowances and a run of 2, against 3).
      local jog = plate:sheet_jog(top, line, 5, rule)
      t.ok(jog:is_sheet_metal(), "a jog is sheet metal")
      t.eq(#jog:sheet_info().bends, 2)
      rel(flat_volume(jog), 2400, 1e-9, "jog flat")
      local kept = plate:sheet_jog(top, line, 5, rule, 0, "faces", true)
      rel(flat_volume(kept), 2400 + 40 * (pi * 1.44 + 2 - 3), 1e-9, "fixed length flat")
      t.raises(function() plate:sheet_jog(top, line, 5, rule, 0, "sideways") end, "^sheet_jog: dimension")
      t.raises(function() plate:sheet_jog(top, line, 1, rule) end, "^sheet_jog: ")
      -- Closed corners, butt: each wall runs on the set-back and R, less the gap (1.9), 13 high.
      local open_flat = tray:flat_pattern(tray:sheet_info().fixed_face, rule)
      local open_v = open_flat.body:mass().volume
      rel(flat_volume(tray:sheet_close_corners(rule)) - open_v, 4 * 2 * 1.9 * 13, 1e-6, "closed corners")
      t.raises(function() plate:sheet_close_corners(rule) end, "^sheet_close_corners: ")
      t.raises(function() tray:sheet_close_corners(rule, "glued") end, "^sheet_close_corners: closure")
      -- The blank trimmed: the eight flange tips chamfered 2, the bends kept.
      local trimmed = open_flat:trim("none", 0, "chamfer", 2)
      rel(trimmed.body:mass().volume, open_v - 16, 1e-9, "trimmed")
      t.eq(#trimmed.bends, 4)
      for i, b in ipairs(trimmed.bends) do
        t.eq(b.allowance, open_flat.bends[i].allowance)
        t.eq(b.centre[1][1], open_flat.bends[i].centre[1][1])
      end
      t.raises(function() open_flat:trim("none", 0, "rounded", 2) end, "^flat_pattern_trim: corner_break")
      -- A dimple: the blank keeps the material, the flat lists the footprint.
      local dimpled = plate:sheet_form(top, { -15, 0, 0 }, { 1, 0, 0 }, "dimple", rule, 12, 3)
      t.ok(dimpled:mass().volume > 2400, "a dimple adds material")
      local fp = dimpled:flat_pattern(sheet_face_at(dimpled, { 0, 0, 1 }, 0), rule)
      rel(fp.body:mass().volume, 2400, 1e-9, "dimpled flat")
      t.eq(#fp.forms, 1)
      local g = fp.forms[1]
      t.eq(g.kind, "dimple")
      t.eq(g.lanced, false)
      t.ok(math.abs(g.centre[1] + 15) < 1e-6 and math.abs(g.centre[2]) < 1e-6, "dimple centre")
      t.ok(#g.outline > 0, "dimple outline")
      for _, q in ipairs(g.outline) do
        t.ok(math.abs(math.sqrt((q[1] + 15) ^ 2 + q[2] ^ 2) - 6) < 1e-6, "outline point 6 from the centre")
      end
      local dxf = fp:dxf("mm", true, true, true)
      t.ok(dxf:find("FORM", 1, true) ~= nil and dxf:find("F1 DIMPLE", 1, true) ~= nil, "dxf draws the form")
      t.raises(function() plate:sheet_form(top, { 0, 0, 0 }, { 1, 0, 0 }, "bead", rule, 8, 2) end, "^sheet_form: kind")
      t.raises(function() plate:sheet_form(top, { 29, 0, 0 }, { 1, 0, 0 }, "dimple", rule, 12, 3) end, "^sheet_form: ")
    end)

    t.test("sheet metal: gussets, punches and standing forms", function()
      local rule = bs.SheetRule(1.0)
      local plate = bs.Solid.sheet_base(bs.Profile.rect(60, 40), rule)
      local top = sheet_face_at(plate, { 0, 0, 1 }, 0)
      local edge
      for _, e in ipairs(plate.edge_rows) do
        if e.faces[1] == top or e.faces[2] == top then edge = e break end
      end
      local bracket = plate:sheet_flange({ edge }, pi / 2, 20, rule)
      local bend = bracket:sheet_info().bends[1]
      local a, b = bend.line[1], bend.line[2]
      local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
      -- Two gussets 6 wide and 3 deep, 10 apart: the blank stays the plain bracket's, the flat
      -- outlines both, and they cannot stand on the flat.
      local g = bracket:sheet_gusset(bend.a_face, len / 2 - 5, rule, 6, 3, 0, false, 2, 10)
      t.ok(g:is_sheet_metal() and g:mass().volume > bracket:mass().volume, "gussets add material")
      local flat = g:flat_pattern(sheet_face_at(g, { 0, 0, 1 }, 0), rule)
      local plain = bracket:flat_pattern(sheet_face_at(bracket, { 0, 0, 1 }, 0), rule)
      rel(flat.body:mass().volume, plain.body:mass().volume, 1e-9, "gusset flat")
      t.eq(#flat.forms, 2)
      t.eq(flat.forms[1].kind, "gusset")
      t.eq(flat.forms[2].kind, "gusset")
      t.raises(function() flat:formed_body({ 0 }) end, "^flat_pattern_formed_body: ")
      t.raises(function() bracket:sheet_gusset(bend.a_face, len / 2, rule, 6, 0.5) end, "^sheet_gusset: ")
      t.raises(function() plate:sheet_form(top, { 0, 0, 0 }, { 1, 0, 0 }, "gusset", rule, 6, 3) end, "^sheet_form: kind")
      -- A frustum standing on the top (radius 8 to 5, 4 high) punches its form: the blank keeps
      -- the material, the flat lists a punch, and it stands on the flat when asked.
      local tool = bs.Solid.extrude_tapered(bs.Profile.circle(8), XY, 4, -math.atan(0.75))
      local p = plate:sheet_punch(top, tool, rule)
      t.ok(p:is_sheet_metal() and p:mass().volume > 2400, "a punch adds material")
      local fp = p:flat_pattern(sheet_face_at(p, { 0, 0, 1 }, 0), rule)
      rel(fp.body:mass().volume, 2400, 1e-9, "punched flat")
      t.eq(#fp.forms, 1)
      t.eq(fp.forms[1].kind, "punch")
      rel(fp:formed_body():mass().volume, p:mass().volume, 1e-6, "standing punch")
      rel(fp:formed_body({ 0 }):mass().volume, p:mass().volume, 1e-6, "standing punch {0}")
      t.raises(function() fp:formed_body({ 3 }) end, "^flat_pattern_formed_body: ")
      t.raises(function() plate:sheet_punch(top, tool, rule, { 99 }) end, "^sheet_punch: ")
    end)

    t.test("sheet metal: bend tables, overrides and gauges", function()
      local rule, _, tray = sheet_tray()
      local inside = sheet_face_at(tray, { 0, 0, 1 }, 0)
      local k_allowance = pi / 2 * 1.44
      local v0 = tray:flat_pattern(inside, rule).body:mass().volume
      -- A deduction of 1.9 at T 1, R 1, 90 degrees: every zone 4 - 1.9 = 2.1 wide.
      local tbl = bs.BendTable("# kind: deduction\nthickness,radius,angle_deg,deduction\n1,1,90,1.9\n")
      t.eq(tbl.kind, "deduction")
      local ba, bd, k = tbl:lookup(1, 1, pi / 2)
      t.near(ba, 2.1, 1e-12, "allowance")
      t.near(bd, 1.9, 1e-12, "deduction")
      t.near(k, 2.1 / (pi / 2) - 1, 1e-12, "k_factor")
      t.near((tbl:lookup(1, 1, pi / 4)), 1.05, 1e-12, "half the allowance at 45")
      local tabled = tray:flat_pattern(inside, bs.SheetRule(1.0, { bend_table = tbl }))
      t.eq(#tabled.bends, 4)
      for _, b in ipairs(tabled.bends) do
        t.near(b.deduction, 1.9, 1e-9, "zone deduction")
        t.near(b.allowance, 2.1, 1e-9, "zone allowance")
      end
      local vt = tabled.body:mass().volume
      rel(vt, v0 + 2 * (58 + 38) * (2.1 - k_allowance), 1e-6, "tabled flat")
      t.eq(tray:flat_pattern(inside, rule, nil, tbl).body:mass().volume, vt)
      local rows = bs.BendTable.from_rows("allowance", { { 1, 1, pi / 2, 2.1 } })
      t.eq(rows.kind, "allowance")
      rel(tray:flat_pattern(inside, rule, nil, rows).body:mass().volume, vt, 1e-12, "rows flat")
      -- One bend's own allowance wins; the other three keep the K-factor.
      local bend = tray:sheet_info(inside).bends[1]
      local over = tray:flat_pattern(inside, rule, nil, nil, { { bend.a_face, "allowance", 3.0 } })
      local widths = {}
      for _, b in ipairs(over.bends) do widths[#widths + 1] = b.allowance end
      table.sort(widths)
      t.eq(#widths, 4)
      for i, want in ipairs({ k_allowance, k_allowance, k_allowance, 3.0 }) do t.near(widths[i], want, 1e-9, "override " .. i) end
      -- Refusals.
      t.raises(function() bs.BendTable("thickness,radius,angle\n1,1,1\n") end, "^bend_table_kind: ")
      t.raises(function() tbl:lookup(2, 1, pi / 2) end, "^bend_table_lookup: ")
      t.raises(function() tray:flat_pattern(inside, rule, nil, nil, { { bend.a_face, "allowance", 0.5 } }) end, "^flat_pattern_with: ")
      t.raises(function() tray:flat_pattern(inside, rule, nil, nil, { { bend.a_face, "sideways", 1.0 } }) end, "^flat_pattern: override kind")
      -- Gauges: built in, and from CSV.
      local steel = bs.GaugeTable("steel")
      t.eq(#steel.names, 28)
      t.eq(steel.names[14], "16")
      local sixteen = steel:rule("16ga")
      t.eq(sixteen.thickness, 0.0598 * 25.4)
      t.eq(sixteen.bend_radius, 0.0598 * 25.4)
      t.eq(sixteen.k_factor, 0.44)
      local brass = bs.GaugeTable("gauge,thickness,k_factor\nA,2,0.4\n")
      t.eq(#brass.names, 1)
      t.eq(brass.names[1], "A")
      local a = brass:rule("A")
      t.eq(a.thickness, 2)
      t.eq(a.bend_radius, 2)
      t.eq(a.k_factor, 0.4)
      t.raises(function() steel:rule("99") end, "^gauge_rule: ")
      t.raises(function() bs.GaugeTable("unobtainium") end, "^gauge_count: ")
      t.eq(bs.SheetRule.gauge("aluminium", "10").thickness, 0.1019 * 25.4)
      t.eq(bs.SheetRule.gauge("aluminium", "10", { corner = "square" }).corner, "square")
    end)

    t.test("sheet metal: refusals are named", function()

      local rule = bs.SheetRule(1.0)
      local cube = bs.Solid.cuboid(10, 10, 10)
      t.raises(function() cube:sheet_info() end, "^sheet_info: ")
      -- The header says `sheet_bend_faces: `; the library says `bend_faces: ` today.
      t.raises(function() cube:sheet_bend_faces() end, "bend_faces: ")
      t.raises(function() cube:flat_pattern(0, rule) end, "^flat_pattern: ")
      t.raises(function() bs.Solid.sheet_base(bs.Profile.rect(10, 10), bs.SheetRule(-1.0)) end, "^sheet_base: ")
      t.raises(function() bs.Solid.sphere(5):unroll() end, "^unroll: ")
      t.raises(function() cube:sheet_flange(0, pi / 2, 5, rule) end, "^sheet_flange: edges must be a list")
    end)

    t.test("unroll: a cylinder with points and its rim", function()
      local can = bs.Solid.cylinder(5, 10)
      local flat = can:unroll(nil, nil, { { 5, 0, 1 }, { 50, 50, 50 } })
      t.eq(getmetatable(flat), bs.Unrolled)
      local faces = { unpack(flat.faces) }
      table.sort(faces)
      t.ok(same(faces, { 0, 1, 2 }), table.concat(faces, ","))
      t.eq(#flat.not_developable, 0)
      t.ok(#flat.cuts >= 1, "cuts")
      rel(flat.sheet:mass().area, 2 * pi * 5 * 10 + 2 * pi * 25, 1e-6, "area")
      t.eq(#flat.curves, 0)
      t.ok(flat.points[1] and math.abs(flat.points[1][3]) <= 1e-9, "point found")
      t.eq(flat.points[2], false)
      local exploded = can:unroll(nil, nil, nil, true)
      t.ok(#exploded.cuts >= #flat.cuts, "exploded")
      local rim = bs.NurbsCurve.from_edge(can, 0)
      local followed = can:unroll(nil, { rim })
      t.ok(#followed.curves == 1 and #followed.curves[1] >= 1, "rim pieces")
      local piece = followed.curves[1][1]
      t.eq(getmetatable(piece), bs.NurbsCurve)
      local dom = piece.domain
      t.near(piece:point((dom[1] + dom[2]) / 2)[3], 0, 1e-9, "the rim lies on the flat")
    end)
    end

    do
    -- The kernel C ABI's squish_abi.rs: a half ball (a sphere r 5 with the half below z = 0 cut
    -- away) squishes its disk exactly and its dome with its distortion; the dome alone carries a
    -- point; both faces joined close on themselves and are refused.
    local function half_ball()
      return bs.Solid.sphere(5):cut(bs.Solid.cuboid(20, 20, 10):translate(0, 0, -5), 0)
    end

    t.test("squish: a half ball with its distortion and a point", function()
      local half = half_ball()
      t.eq(half.face_count, 2)
      local q = half:squish(nil, nil, nil, true)
      t.eq(getmetatable(q), bs.Squished)
      t.eq(#q.faces, 2)
      t.eq(#q.distortion, 2)
      t.eq(#q.exact, 1, "the disk alone is developable")
      t.eq(q.sheet.face_count, 2)
      local disk = q.faces[1] == q.exact[1] and 1 or 2
      local dome = 3 - disk
      t.near(q.distortion[disk].area[3], 1, 1e-6, "the disk's area kept")
      local a = q.distortion[dome].area
      t.ok(a[1] > 0 and a[1] <= a[3] and a[3] <= a[2], ("%g %g %g"):format(a[1], a[2], a[3]))
      t.ok(a[3] >= 0.45 and a[3] <= 0.7, "dome area mean " .. a[3])

      -- The dome alone, compress-only: the pole lands, a point far off does not.
      local alone = half:squish({ q.faces[dome] }, nil, { { 0, 0, 5 }, { 50, 50, 50 } }, false, "compress_only", false)
      t.ok(alone.distortion[1].length[1] >= 1, "compress only: every length at least its 3D one")
      t.ok(alone.points[1] and math.abs(alone.points[1][3]) <= 1e-9, "the pole lands")
      t.eq(alone.points[2], false)
      t.eq(#alone.curves, 0)
    end)

    t.test("squish: refusals are named", function()
      local half = half_ball()
      local err = t.raises(function() half:squish() end, "^squish: ")
      t.ok(tostring(err):find("closed", 1, true), tostring(err))
      t.raises(function() half:squish({ 9 }, nil, nil, true) end, "^squish: ")
      t.raises(function() half:squish(nil, nil, nil, true, "squash") end, "^squish: deformation")
    end)
    end

    do
    -- The kernel C ABI's from_mesh, as test_cadaclysm_blacksmith.py's from_mesh tests: a unit
    -- cube's mesh merged and faceted, one triangle short, refused, read through the reader from
    -- a STEP cube's node, and a bored block's bore coming back a cylinder.
    local CUBE_POSITIONS = { { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { 1, 0, 1 }, { 1, 1, 1 }, { 0, 1, 1 } }
    local function cube_triangles()
      return { { 0, 2, 1 }, { 0, 3, 2 }, { 4, 5, 6 }, { 4, 6, 7 }, { 0, 1, 5 }, { 0, 5, 4 }, { 1, 2, 6 }, { 1, 6, 5 },
        { 2, 3, 7 }, { 2, 7, 6 }, { 3, 0, 4 }, { 3, 4, 7 } }
    end

    t.test("from_mesh: a cube is a closed solid, merged or faceted", function()
      local cube, r = bs.Solid.from_mesh(CUBE_POSITIONS, cube_triangles())
      t.eq(getmetatable(r), bs.FromMeshReport)
      t.eq(r.closed, true)
      t.eq(r.faces, 6, "a CAD box's mesh is 6 faces")
      t.eq(r.edges, 12)
      t.eq(r.vertices, 8)
      t.eq(r.holes + r.boundary_edges + r.non_manifold_edges + r.flipped + r.dropped, 0, tostring(r))
      t.eq(r.planes, 6, "prismatic by default: " .. tostring(r))
      t.eq(r.cylinders + r.cones + r.spheres + r.tori, 0, "no curved faces: " .. tostring(r))
      t.eq(cube.face_count, 6)
      t.eq(#cube.edge_rows, 12)
      t.near(cube:mass().volume, 1, 1e-9, "volume")
      local _, p = bs.Solid.from_mesh(CUBE_POSITIONS, cube_triangles(), { mode = "planes" })
      t.eq(p.closed, true)
      t.eq(p.faces, 6)
      t.eq(p.edges, 12)
      t.eq(p.planes, 6)
      local faceted, f = bs.Solid.from_mesh(CUBE_POSITIONS, cube_triangles(), { mode = "faceted", angle_tolerance = 0 / 0 })
      t.eq(f.closed, true)
      t.eq(f.faces, 12)
      t.eq(f.edges, 18)
      t.eq(f.vertices, 8)
      t.eq(f.planes, 0)
      t.eq(faceted.face_count, 12)
      t.near(faceted:mass().volume, 1, 1e-9, "faceted volume")
    end)

    t.test("from_mesh: a cube missing a triangle is an open shell", function()
      local tris = cube_triangles()
      table.remove(tris, 1)
      local sheet, r = bs.Solid.from_mesh(CUBE_POSITIONS, tris)
      t.eq(r.closed, false)
      t.eq(r.holes, 1)
      t.eq(r.boundary_edges, 3)
      t.eq(r.non_manifold_edges, 0)
      t.eq(sheet.face_count, 6, "the open bottom is still one plane's face, less a triangle")
    end)

    t.test("from_mesh: refusals are named", function()
      t.raises(function() bs.Solid.from_mesh(CUBE_POSITIONS, {}) end, "^from_mesh: no triangles")
      t.raises(function() bs.Solid.from_mesh(CUBE_POSITIONS, { { 0, 1, 8 } }) end, "^from_mesh: a triangle index is out of range")
      t.raises(function() bs.Solid.from_mesh(CUBE_POSITIONS, cube_triangles(), { weld_tolerance = -1 }) end,
        "^from_mesh: a tolerance is negative")
      t.raises(function() bs.Solid.from_mesh({ { 0, 0 } }, cube_triangles()) end, "^from_mesh: vertex 0")
      t.raises(function() bs.Solid.from_mesh(CUBE_POSITIONS, cube_triangles(), { mode = "curved" }) end,
        "^from_mesh: mode 'curved' is not one of faceted, planes, prismatic")
      t.raises(function() bs.Solid.from_mesh(CUBE_POSITIONS, cube_triangles(), { mode = 1 }) end,
        "^from_mesh: mode 1 is not one of")
      t.raises(function() bs.Solid.from_mesh_node(0) end, "^from_mesh_node: node must be")
    end)

    t.test("from_mesh_node: a STEP cube's node mesh made back into a box", function()
      -- The desktop reader library registers no STL reader: a STEP cube's tessellation, two
      -- triangles a side.
      local cad = require("cadaclysm")
      local file = t.tmp("from_mesh_cube.stp")
      bs.Solid.cuboid(1, 1, 1):step(file, SCHEMA_AP203)
      local scene = cad.open(file)
      local node
      for _, n in ipairs(scene.nodes) do
        if node == nil and n.mesh64.index_count > 0 then node = n end
      end
      t.ok(node, "a node with triangles")
      local cube, r = bs.Solid.from_mesh_node(node)
      t.eq(r.closed, true)
      t.eq(r.faces, 6)
      t.eq(r.edges, 12)
      t.near(cube:mass().volume, 1, 1e-6, "volume")
      local _, f = bs.Solid.from_mesh_node(node, { mode = "faceted" })
      t.eq(f.closed, true)
      t.eq(f.faces, 12)
      t.eq(f.edges, 18)
      local _, p = bs.Solid.from_mesh_node(node, { mode = "planes" })
      t.eq(p.faces, 6)
      t.eq(p.planes, 6)
      t.raises(function() bs.Solid.from_mesh_node(node, { mode = "merged" }) end, "^from_mesh_node: mode 'merged' is not one of")
      scene:close()
    end)

    t.test("from_mesh: a bored block's bore comes back a cylinder", function()
      -- A 4 x 4 x 2 block less a radius-1 pin through it, meshed at 0.01 and converted in the
      -- default (prismatic) mode: the bore as cylinder faces, the 6 sides as planes.
      local pin = bs.Solid.cylinder(1, 4):translate(0, 0, -2)
      local bored = bs.Solid.cuboid(4, 4, 2):cut(pin, 1e-4)
      local xyz, _, ids = bored:mesh64(0.01)
      local positions, triangles = {}, {}
      for i = 0, xyz.shape[1] - 1 do positions[i + 1] = { xyz:row(i) } end
      for i = 0, ids.size / 3 - 1 do triangles[i + 1] = { ids:get(3 * i), ids:get(3 * i + 1), ids:get(3 * i + 2) } end
      local made, r = bs.Solid.from_mesh(positions, triangles)
      t.eq(r.closed, true, tostring(r))
      t.eq(r.planes, 6, tostring(r))
      t.ok(r.cylinders >= 1, "the bore is a cylinder: " .. tostring(r))
      t.eq(r.faces, 6 + r.cylinders, tostring(r))
      t.near(made:mass().volume, 32 - 2 * pi, 0.01, "volume")
    end)
    end

    t.test("sheets from curves: an n-sided patch fills a pentagon of strips", function()
      local corners = {}
      for k = 0, 4 do
        local a = 2 * pi * k / 5 + 0.1 * math.sin(3 * k)
        corners[k + 1] = { math.cos(a), math.sin(a), 0.0 }
      end
      local function out(p) return { 1.6 * p[1], 1.6 * p[2], 0.0 } end
      local strips = {}
      for i = 1, 5 do
        local j = i % 5 + 1
        strips[i] = bs.Solid.loft_curves({ line(corners[i], corners[j]), line(out(corners[i]), out(corners[j])) }, 1)
      end
      local edge = line(corners[4], corners[5])
      local boundaries = { { strips[1], "v0" }, { strips[2], "v0", 1 }, { sheet = strips[3], side = "v0", range = { 1.0, 0.0 } },
        edge, { sheet = strips[5], side = "v0", level = 2, face = 0 } }
      local fill = bs.Solid.n_sided_patch(boundaries, nil, 1e-6)
      local r = fill.patch_report
      t.eq(fill.face_count, 5)
      t.eq(r.faces, 5)
      t.eq(getmetatable(r), bs.PatchReport)
      t.ok(r.boundary.gap <= 1e-9 and r.boundary.angle <= 1e-6 and r.internal.angle <= 1e-6 and r.corner_angle <= 1e-9,
        tostring(r))
      t.ok(r.boundary.samples > 0 and r.internal.samples > 0 and #r.boundary.gap_at == 3, tostring(r))
      -- Face 0 meets strip 0's second half along its v0 side, face 4 the first half along u1.
      for _, fs in ipairs({ { 0, "v0" }, { 4, "u1" } }) do
        local k = fill:continuity(fs[2], strips[1], "v0", fs[1])
        t.ok(k.gap <= 1e-9 and k.angle <= 1e-6, "face " .. fs[1] .. ": " .. tostring(k))
      end
      -- Into the ring: watertight round the hole but where the curve stood in for strip 3.
      local joined, report = bs.Solid.join_sheets({ strips[1], strips[2], strips[3], strips[5], fill }, 1e-6)
      t.eq(report.refused, 0)
      t.eq(report.naked_after, 4 + 2 + 2)
      t.eq(joined.patch_report, nil)
      -- Every boundary a sheet's side: the curve's place taken by strip 4.
      local whole = {}
      for i = 1, 5 do whole[i] = { strips[i], "v0" } end
      t.eq(bs.Solid.n_sided_patch(whole, nil, 1e-6).face_count, 5)
      t.raises(function() bs.Solid.n_sided_patch({ boundaries[1], boundaries[2] }) end, "^n_sided_patch: ")
      t.raises(function() bs.Solid.n_sided_patch({ { strips[1], "v0", 3 }, { strips[1], "v0", 3 }, { strips[1], "v0", 3 } }) end,
        "^n_sided_patch: ")
      t.raises(function()
        local odd = { sheet = strips[1], side = "v0", bulge = 2 }
        bs.Solid.n_sided_patch({ odd, odd, odd })
      end, "unknown keys {bulge}")
      t.raises(function() bs.Solid.n_sided_patch({ { strips[1], "x" }, { strips[1], "v0" }, { strips[1], "v0" } }) end,
        "^a side is 'u0'")
    end)

    t.test("sheets from curves: each patch boundary's level reaches the library", function()
      -- Five strips rising off the hole's plane: the patch against them is free at G0, only tangent at
      -- G1 (a corner of the hole then leaves the neighbours at an angle) and curved at G2, so the
      -- report tells the three apart -- and the dict, the positional and the default forms apart.
      local corners = {}
      for k = 0, 4 do
        local a = 2 * pi * k / 5 + 0.1 * math.sin(3 * k)
        corners[k + 1] = { math.cos(a), math.sin(a), 0.0 }
      end
      local strips = {}
      for i = 1, 5 do
        local j = i % 5 + 1
        local function up(p) return { 1.6 * p[1], 1.6 * p[2], 0.8 } end
        strips[i] = bs.Solid.loft_curves({ line(corners[i], corners[j]), line(up(corners[i]), up(corners[j])) }, 1)
      end
      local function at(level, form)
        local b = {}
        for i = 1, 5 do
          if form == "positional" then b[i] = { strips[i], "v0", level }
          elseif form == "default" then b[i] = { strips[i], "v0" }
          else b[i] = { sheet = strips[i], side = "v0", level = level } end
        end
        return bs.Solid.n_sided_patch(b, nil, 1e-6).patch_report
      end
      local g0, g1, g2 = at(0, "dict"), at(1, "positional"), at(2, "default")
      t.ok(g0.boundary.angle == 0 and g0.boundary.curvature == 0 and g0.corner_angle == 0, "G0 asks for no tangent: " .. tostring(g0))
      t.ok(g1.boundary.angle > 0.5 and g1.boundary.curvature == 0 and g1.corner_angle > 0.5, "G1: " .. tostring(g1))
      t.ok(g2.boundary.curvature > 1, "G2: " .. tostring(g2))
      t.ok(at(2, "dict").boundary.curvature > 1, "G2 spelled out")
    end)

    -- ---- Surface continuity (the Python reference's test_n_sided_patch_guided_passes_through_a_point_and_a_curve,
    -- test_a_loft_matched_to_a_sphere_meets_it_at_g2, test_a_network_matched_to_a_cylinder_meets_it,
    -- test_face_curvature_is_exact_on_a_torus, test_face_slope_deviation_and_tangent_plane_on_a_cylinder,
    -- test_curvature_rate_and_a_g3_blend).
    do
      local function face_of_kind(solid, kind)
        for f = 0, solid.face_count - 1 do
          if solid:face_kind(f) == kind then return f end
        end
      end

      t.test("surface continuity: a guided n-sided patch passes through a point and a curve", function()
        local corners = {}
        for k = 0, 4 do
          local a = 2 * pi * k / 5 + 0.1 * math.sin(3 * k)
          corners[k + 1] = { math.cos(a), math.sin(a), 0.0 }
        end
        local function out(p) return { 1.6 * p[1], 1.6 * p[2], 0.0 } end
        local boundaries = {}
        for i = 1, 5 do
          local j = i % 5 + 1
          boundaries[i] = { bs.Solid.loft_curves({ line(corners[i], corners[j]), line(out(corners[i]), out(corners[j])) }, 1), "v0", 1 }
        end
        local top = { 0.0, 0.0, 0.2 }
        local fill = bs.Solid.n_sided_patch_guided(boundaries, nil, { top }, nil, 1e-6)
        local r = fill.patch_report
        t.eq(fill.face_count, 5)
        t.eq(r.faces, 5)
        t.ok(r.guides < 1e-3 and r.boundary.angle < math.rad(0.1), tostring(r))
        local nearest = math.huge
        for f = 0, 4 do nearest = math.min(nearest, fill:points_deviation(f, { top }, 1e-3).max) end
        t.ok(nearest < 1e-3, "through the point: " .. nearest)
        local guide = bs.NurbsCurve.through({ { -0.5, -0.1, 0.05 }, { 0.0, 0.0, 0.2 }, { 0.5, 0.1, 0.05 } }, 2)
        local fill2 = bs.Solid.n_sided_patch_guided(boundaries, { guide }, nil, nil, 1e-6)
        t.ok(fill2.patch_report.guides < 1e-3, tostring(fill2.patch_report))
        -- No guides: the plain patch, its report's `guides` 0.
        t.eq(bs.Solid.n_sided_patch_guided(boundaries, nil, nil, nil, 1e-6).patch_report.guides, 0.0)
        t.eq(bs.Solid.n_sided_patch(boundaries, nil, 1e-6).patch_report.guides, 0.0)
        t.raises(function() bs.Solid.n_sided_patch_guided(boundaries, nil, { { 0 / 0, 0, 0 } }, nil, 1e-6) end,
          "^n_sided_patch_guided: ")
      end)

      t.test("surface continuity: a loft and a network matched to faces meet them", function()
        local function arc(r, z, sweep)
          local pts = {}
          for i = 0, 24 do
            local a = sweep * i / 24
            pts[i + 1] = { r * math.cos(a), r * math.sin(a), z }
          end
          return bs.NurbsCurve.through(pts)
        end
        local ball = bs.Solid.sphere(50)
        local face = face_of_kind(ball, "sphere")
        local lat, sweep = math.rad(30), math.rad(120)
        local sections = { arc(50 * math.cos(lat), 50 * math.sin(lat), sweep), arc(28, 62, sweep), arc(16, 85, sweep) }
        for _, level in ipairs({ 1, 2 }) do
          local sheet = bs.Solid.loft_matched(sections, { solid = ball, face = face, level = level })
          local start, finish = sheet.match_report[1], sheet.match_report[2]
          t.eq(getmetatable(start), bs.Continuity)
          t.ok(start.gap < 0.01 and start.angle < math.rad(0.1), tostring(start))
          if level == 2 then t.ok(start.curvature < 0.1 / 50, tostring(start)) end
          t.eq(finish.samples, 0)
          t.eq(finish.gap, 0.0)
        end
        t.ok(bs.Solid.loft_matched(sections, { ball, face, 2 }).match_report[1].gap < 0.01, "positional match")
        local free = bs.Solid.loft_matched(sections)
        t.ok(free.match_report[1].samples == 0 and free.match_report[2].samples == 0, "free ends")
        t.eq(bs.Solid.cuboid(1, 1, 1).match_report, nil)
        t.raises(function() bs.Solid.loft_matched(sections, { ball, 99 }) end, "^loft_matched: ")
        t.raises(function() bs.Solid.loft_matched(sections, { solid = ball, face = face, g = 2 }) end, "unknown keys {g}")

        local r = 40.0
        local can = bs.Solid.cylinder(r, 100)
        local wall = face_of_kind(can, "cylinder")
        local function x(y) return math.sqrt(r * r - y * y) end
        local heights = { 10.0, 50.0, 90.0 }
        local us, vs = {}, {}
        for i, h in ipairs(heights) do
          local pts = {}
          for k = 0, 8 do pts[k + 1] = { x(25 * k / 8), 25 * k / 8, h } end
          vs[i] = bs.NurbsCurve.through(pts)
        end
        for i, y in ipairs({ 0.0, 12.5, 25.0 }) do
          local pts = {}
          for k, h in ipairs(heights) do pts[k] = { x(y), y, h } end
          us[i] = bs.NurbsCurve.through(pts, 2)
        end
        local sheet = bs.Solid.network_surface_matched(us, vs, { { can, wall, 2 } }, 1e-6)
        local side = sheet.match_report[1]
        t.ok(side.gap < 0.01 and side.angle < math.rad(0.1) and side.curvature < 0.1 / r, tostring(side))
        for k = 2, 4 do t.eq(sheet.match_report[k].samples, 0) end
        t.ok(sheet.sheet_error < 0.01, "sheet_error " .. sheet.sheet_error)
        t.raises(function() bs.Solid.network_surface_matched(us, vs, { false, false, false, false, false }) end, "at most four")
      end)

      t.test("surface continuity: face curvature is exact on a torus and a cylinder", function()
        local ring = bs.Solid.torus(40, 10)
        local face = face_of_kind(ring, "torus")
        local outer = ring:face_curvature_at(face, { 60, 0, 0 })
        t.eq(getmetatable(outer), bs.FaceCurvature)
        t.near(outer.max, 1 / 10, 1e-9, "torus max")
        t.near(outer.min, 1 / 50, 1e-9, "torus min")
        t.near(outer.gaussian, 1 / 500, 1e-12, "torus gaussian")
        t.near(outer.normal[1], 1, 1e-9, "torus normal")
        local inner = ring:face_curvature_at(face, { 0, 25, 0 })
        t.ok(math.abs(inner.min + 1 / 30) < 1e-9 and inner.gaussian < 0, tostring(inner))
        local m = ring:face_curvature_map(face, 48)
        t.eq(getmetatable(m), bs.FaceCurvatureMap)
        t.eq(getmetatable(m.max), bs.ValueRange)
        t.ok(m.samples > 1000, tostring(m))
        t.ok(math.abs(m.max.min - 0.1) < 1e-9 and math.abs(m.max.max - 0.1) < 1e-9 and math.abs(m.radius - 10) < 1e-9, tostring(m))
        t.ok(m.gaussian.min < 0 and m.gaussian.max > 0, tostring(m))
        t.raises(function() ring:face_curvature_at(99, { 0, 0, 0 }) end, "^face_curvature_at: ")

        local can = bs.Solid.cylinder(10, 30)
        local wall = face_of_kind(can, "cylinder")
        local k = can:face_curvature_at(wall, { 20, 0, 12 })
        t.ok(math.abs(k.max - 0.1) < 1e-9 and math.abs(k.min) < 1e-9 and math.abs(k.mean - 0.05) < 1e-9, tostring(k))
        t.near(k.point[1], 10, 1e-9, "the nearest point")
        local cm = can:face_curvature_map(wall, 0)
        t.ok(math.abs(cm.max.min - 0.1) < 1e-9 and math.abs(cm.max.max - 0.1) < 1e-9 and math.abs(cm.radius - 10) < 1e-9, tostring(cm))
      end)

      t.test("surface continuity: slope, deviation and the tangent plane at an edge on a cylinder", function()
        local r = 10.0
        local can = bs.Solid.cylinder(r, 30)
        local wall = face_of_kind(can, "cylinder")
        local s = can:face_slope(wall, { 0, 0, 1 }, 8)
        t.eq(getmetatable(s), bs.FaceSlope)
        t.ok(math.abs(s.angle.min - pi / 2) < 1e-9 and math.abs(s.angle.max - pi / 2) < 1e-9 and s.samples > 0, tostring(s))
        local d = can:points_deviation(wall, { { r + 0.5, 0, 5 }, { 0, r - 0.5, 10 } }, 0.1)
        t.eq(getmetatable(d), bs.FaceDeviation)
        t.eq(d.count, 2)
        t.eq(d.within, 0)
        t.ok(math.abs(d.high - 0.5) < 1e-9 and math.abs(d.low + 0.5) < 1e-9, tostring(d))
        local wider = bs.Solid.cylinder(r + 0.25, 30)
        local g = can:faces_deviation(wall, wider, face_of_kind(wider, "cylinder"), 8)
        t.ok(math.abs(g.max - 0.25) < 1e-9 and math.abs(g.high + 0.25) < 1e-9 and g.angle < 1e-9, tostring(g))
        local plane
        for _, e in ipairs(can.edge_rows) do
          local ok, p = pcall(can.face_tangent_plane_at_edge, can, wall, e, 0.5)
          if ok then plane = p break end
        end
        t.ok(plane ~= nil, "a rim of the wall")
        t.eq(getmetatable(plane), bs.EdgeTangentPlane)
        t.ok(math.abs(plane.normal[3]) < 1e-9 and math.abs(plane.tangent[3]) < 1e-9 and math.abs(math.abs(plane.inward[3]) - 1) < 1e-9,
          tostring(plane))
        t.raises(function() can:face_slope(wall, { 0, 0, 0 }) end, "^face_slope: ")
        t.raises(function() can:points_deviation(wall, {}) end, "^points_deviation: ")
      end)

      t.test("surface continuity: the curvature's rate and a G3 blend", function()
        local parabola = bs.NurbsCurve({ { -1, 1, 0 }, { 0, -1, 0 }, { 1, 1, 0 } }, 2)
        t.near(parabola:curvature_derivative(0.75), -1.5, 1e-9, "dk/ds of y = x^2 at x = 0.5")
        local a = bs.NurbsCurve.through({ { 0, 0, 0 }, { 2, 0.5, 0.2 }, { 4, 1.5, 1.0 }, { 5, 3, 2 } })
        local b = bs.NurbsCurve.through({ { 9, 6, 1 }, { 9.5, 8, 0 }, { 11, 9, -1.5 }, { 13, 9.5, -1 } })
        local g = bs.NurbsCurve.blend(a, true, b, false, 3)
        t.eq(g.degree, 7)
        local da, dg = a:curvature_derivative(a.domain[2]), g:curvature_derivative(g.domain[1])
        t.ok(math.abs(da - dg) < 1e-9 * math.max(math.abs(da), 1e-6), da .. " vs " .. dg)
        t.raises(function() a:curvature_derivative(99) end, "^nurbs_curve_curvature_derivative: ")
      end)
    end

    t.test("sheets from curves: fillet_surfaces rolls a ball between two sheets", function()
      local floor = bs.Solid.loft_curves({ line({ 0, 0, 0 }, { 4, 0, 0 }), line({ 0, 3, 0 }, { 4, 3, 0 }) }, 1)
      local wall = bs.Solid.loft_curves({ line({ 0, 0, 0 }, { 0, 3, 0 }), line({ 0, 0, 4 }, { 0, 3, 4 }) }, 1)
      local found
      for _, flips in ipairs({ { false, false }, { true, false }, { false, true }, { true, true } }) do
        local ok, sheet, ra, rb = pcall(bs.Solid.fillet_surfaces, floor, wall, 1.0, nil, flips[1], flips[2], 1e-4)
        if ok then
          local p = ra:point(ra.domain[1])
          if p[1] > 0 and math.abs(p[3]) <= 1e-9 then
            found = { sheet, ra, rb }
            break
          end
        end
      end
      t.ok(found ~= nil, "a side with the ball in the corner")
      local sheet, ra, rb = found[1], found[2], found[3]
      t.eq(sheet.face_count, 1)
      t.ok(sheet.sheet_error ~= nil and sheet.sheet_error >= 0 and sheet.sheet_error <= 1e-4, "error")
      t.ok(math.abs(ra:point(ra.domain[1])[1] - 1.0) <= 1e-4, "contact on the floor")
      t.ok(math.abs(rb:point(rb.domain[1])[3] - 1.0) <= 1e-4, "contact on the wall")
      t.raises(function() bs.Solid.fillet_surfaces(floor, wall, 0.0) end, "^fillet_surfaces: ")
    end)

    t.test("sheets from curves: the rails of a surface fillet outlive the sheets", function()
      local floor = bs.Solid.loft_curves({ line({ 0, 0, 0 }, { 4, 0, 0 }), line({ 0, 3, 0 }, { 4, 3, 0 }) }, 1)
      local wall = bs.Solid.loft_curves({ line({ 0, 0, 0 }, { 0, 3, 0 }), line({ 0, 0, 4 }, { 0, 3, 4 }) }, 1)
      local sheet, ra, rb
      for _, flips in ipairs({ { false, false }, { true, false }, { false, true }, { true, true } }) do
        local ok, s, a, b = pcall(bs.Solid.fillet_surfaces, floor, wall, 1.0, nil, flips[1], flips[2], 1e-4)
        if ok then sheet, ra, rb = s, a, b break end
      end
      t.ok(sheet ~= nil, "a fillet")
      local before_a, before_b = ra:point(ra.domain[1]), rb:point(rb.domain[1])
      sheet:close()
      floor:close()
      wall:close()
      sheet, floor, wall = nil, nil, nil
      for _ = 1, 4 do collectgarbage("collect") end
      t.ok(all_near(ra:point(ra.domain[1]), before_a, 1e-12), "rail a still reads")
      t.ok(all_near(rb:point(rb.domain[1]), before_b, 1e-12), "rail b still reads")
    end)

    -- A floor in two patches (x from -2 to 1.25 and 1.25 to 4, y 0 to 10) joined into one body,
    -- and a wall x = 0 (z from -2 to 4) crossing it.
    local function blend_floor_and_wall()
      local halves = {}
      for i, xs in ipairs({ { -2, 1.25 }, { 1.25, 4 } }) do
        halves[i] = bs.Solid.loft_curves({ line({ xs[1], 0, 0 }, { xs[1], 10, 0 }), line({ xs[2], 0, 0 }, { xs[2], 10, 0 }) }, 1)
      end
      local floor, report = bs.Solid.join_sheets(halves, 1e-6)
      t.eq(report.sewn, 1)
      local wall = bs.Solid.loft_curves({ line({ 0, 0, -2 }, { 0, 10, -2 }), line({ 0, 0, 4 }, { 0, 10, 4 }) }, 1)
      return floor, wall
    end

    t.test("sheets from curves: a face blend rolls across a set along a law, held and styled", function()
      local floor, wall = blend_floor_and_wall()
      local found
      for _, flips in ipairs({ { false, false }, { true, false }, { false, true }, { true, true } }) do
        local ok, _, ra, rb = pcall(bs.Solid.face_blend, floor, { 0, 1 }, wall, { 0 }, 1.0, flips[1], flips[2], nil, nil, 1e-3)
        if ok and ra:point(ra.domain[1])[1] > 0 and rb:point(rb.domain[1])[3] > 0 then
          found = flips
          break
        end
      end
      t.ok(found ~= nil, "a side with the ball in the corner")
      local fa, fb = found[1], found[2]
      -- a radius from 1 to 1.5: the rail on the floor runs 1 to 1.5 from the wall, past the patches' seam at 1.25
      local sheet, ra = bs.Solid.face_blend(floor, { 0, 1 }, wall, { 0 }, { { 0, 1 }, { 1, 1.5 } }, fa, fb, nil, nil, 1e-3)
      local xs = { ra:point(ra.domain[1])[1], ra:point(ra.domain[2])[1] }
      table.sort(xs)
      t.near(xs[1], 1.0, 1e-3, "the law's first radius")
      t.near(xs[2], 1.5, 1e-3, "the law's last radius")
      t.ok(sheet.sheet_error >= 0 and sheet.sheet_error <= 1e-3, "error " .. tostring(sheet.sheet_error))
      -- a hold line on the floor at x = 1.5 sets the radius: 1.5
      local hold = line({ 1.5, 1, 0 }, { 1.5, 9, 0 })
      local _, _, rb = bs.Solid.hold_line_blend(floor, { 0, 1 }, hold, wall, { 0 }, fa, fb, 1e-3)
      t.near(rb:point(rb.domain[1])[3], 1.5, 1e-3, "the wall rail's start")
      t.near(rb:point(rb.domain[2])[3], 1.5, 1e-3, "the wall rail's end")
      -- the styled blend between two hold lines leaves each face along it
      local other = line({ 0, 1, 1.5 }, { 0, 9, 1.5 })
      t.eq(bs.Solid.styled_blend(floor, { 0, 1 }, hold, wall, { 0 }, other, 2).face_count, 1)
      t.raises(function() bs.Solid.styled_blend(floor, { 0, 1 }, hold, wall, { 0 }, other, 3) end, "^styled_blend: ")
      t.raises(function() bs.Solid.face_blend(floor, { 0, 1 }, wall, { 0 }, { { 0, 1 }, { 0, 2 } }) end, "^face_blend: ")
      t.raises(function() bs.Solid.face_blend(floor, 0, wall, { 0 }, 1.0) end, "^face_blend: faces_a must be a list")
    end)

    t.test("blends labelled and made again in the other order; notch is a feature kind", function()
      -- The straight edge whose `axis_of_edge` starts on the line through `position` (NaN: any)
      -- and runs along `direction` (either way).
      local function line_edge(solid, position, direction)
        for e = 0, #solid.edge_rows - 1 do
          local ok, ax = pcall(solid.axis_of_edge, solid, e)
          if ok then
            local p, d, on = ax.position, ax.direction, true
            for i = 1, 3 do
              if position[i] == position[i] and math.abs(p[i] - position[i]) >= 1e-9 then on = false end
            end
            if on and math.abs(math.abs(d[1] * direction[1] + d[2] * direction[2] + d[3] * direction[3]) - 1) < 1e-9 then return e end
          end
        end
        error("no such edge")
      end
      local nan = 0 / 0
      local block = bs.Solid.cuboid(30, 20, 12)
      local rounded = block:fillet({ line_edge(block, { nan, -10, 6 }, { 1, 0, 0 }) }, 3)
      local two = rounded:fillet({ line_edge(rounded, { nan, 10, -6 }, { 1, 0, 0 }) }, 1)
      local rounds = count_faces(two, "cylinder")
      t.eq(#rounds, 2)
      local labelled = two:label_blends()
      local sizes = {}
      for i, f in ipairs(rounds) do
        t.eq(labelled:face_attribute(f, "blend"), "round")
        sizes[i] = tonumber(labelled:face_attribute(f, "blend_size"))
      end
      table.sort(sizes)
      t.near(sizes[1], 1.0, 1e-9, "the small round's size")
      t.near(sizes[2], 3.0, 1e-9, "the large round's size")
      for f = 0, two.face_count - 1 do
        if f ~= rounds[1] and f ~= rounds[2] then t.eq(labelled:face_attribute(f, "blend"), nil) end
      end
      t.eq(two:label_blends({ "chamfer" }):face_attribute(rounds[1], "blend"), nil)
      t.eq(two:label_blends({ "notch" }):face_attribute(rounds[1], "blend"), nil)
      t.raises(function() two:label_blends({ "hole" }) end, "^label_blends: ")
      t.raises(function() two:label_blends({ "nut" }) end, "^label_blends: ")
      t.eq(#two:detect_features({ "notch" }), 0)
      local swapped = two:reorder_blends(rounds[1], rounds[2])
      t.ok(swapped:is_watertight())
      t.eq(swapped.face_count, two.face_count)
      local v = two:mass().volume
      t.near(swapped:mass().volume, v, 1e-9 * v, "the volume")
      t.raises(function() two:reorder_blends(rounds[1], rounds[1]) end, "^reorder_blends: ")
      t.raises(function() two:reorder_blends(-1, rounds[1]) end, "^reorder_blends: first is out of range")
    end)

    t.test("sheets from curves: a spline edge rounds at a constant and a varying radius", function()
      local length = 400.0
      local a_rows, b_rows = {}, {}
      for _, y in ipairs({ 0.0, length / 3, 2 * length / 3, length }) do
        local s = math.sin(pi * y / length)
        local c = { 150.0 + 8.0 * s, y, 6.0 * s }
        a_rows[#a_rows + 1] = bs.NurbsCurve({ { 0.0, y, 10.0 }, { 50.0, y, 14.0 }, { 100.0, y, 12.0 }, c }, 3)
        b_rows[#b_rows + 1] = bs.NurbsCurve({ c, { c[1] + 14, y, c[3] - 60 }, { c[1] + 10, y, c[3] - 130 },
          { c[1] - 4, y, c[3] - 200 } }, 3)
      end
      local a = bs.Solid.loft_curves(a_rows, 3, true)
      local b = bs.Solid.loft_curves(b_rows, 3, true)
      local shell, report = bs.Solid.join_sheets({ a, b }, 1e-6)
      t.eq(report.sewn, 1)
      local crease = {}
      for _, e in ipairs(shell.edge_rows) do
        if #e.faces == 2 then crease[#crease + 1] = e end
      end
      t.eq(#crease, 1)
      t.eq(crease[1].kind, "nurbs")
      local constant = shell:fillet(crease, 12.0, 1e-3)
      local varying = shell:fillet(crease, 8.0, 1e-3, nil, 20.0)
      t.eq(constant.face_count, 3)
      t.eq(varying.face_count, 3)
      local function area(s) return s:mass(1e-6).area end
      t.ok(area(varying) < area(constant) and area(constant) < area(shell), "the larger ball takes more")
      -- A radius_end equal to the radius is the constant fillet.
      t.eq(shell:fillet(crease, 12.0, 1e-3, nil, 12.0).face_count, 3)
      -- A straight edge takes a varying radius too, on the general rolling ball.
      t.ok(bs.Solid.cuboid(10, 10, 10):fillet({ 0 }, 1.0, nil, nil, 2.0):mass(1e-6).volume < 1000,
        "a varying radius on a box takes material")
      -- A chain of one with two stations at its ends is the varying fillet (fillet_law).
      local lawed = shell:fillet_law(crease, { { 0, 8 }, { 1, 20 } }, 1e-3)
      t.eq(lawed.face_count, 3)
      t.ok(math.abs(area(lawed) - area(varying)) < 1e-3, "fillet_law matches the varying fillet")
      -- A swell in the middle takes more than 8 all along and less than 20 all along.
      local swell = area(shell:fillet_law({ crease[1].index }, { { 0, 8 }, { 0.5, 20 }, { 1, 8 } }, 1e-3))
      t.ok(swell < area(shell:fillet(crease, 8.0, 1e-3)) and swell > area(shell:fillet(crease, 20.0, 1e-3)),
        "the swell lies between 8 and 20")
      t.raises(function() shell:fillet_law(crease, {}, 1e-3) end, "at least one station")
      -- A straight edge takes a law on the general rolling ball.
      t.ok(bs.Solid.cuboid(10, 10, 10):fillet_law({ 0 }, { { 0, 1 }, { 1, 2 } }):mass(1e-6).volume < 1000,
        "a radius law on a box takes material")
    end)

    t.test("fillet_chord and fillet_asymmetric round a box edge to their closed forms", function()
      local box = bs.Solid.cuboid(40, 30, 20)
      local edge
      for _, e in ipairs(box.edge_rows) do
        if e.kind == "line" and #e.faces == 2 then
          edge = e
          break
        end
      end
      t.ok(edge ~= nil, "a box has a line edge")
      local length = box:edge_length(edge.index, 1e-9).length
      local quarter, r = 1 - math.pi / 4, 4 / math.sqrt(2)
      local want_chord = 24000 - length * r * r * quarter
      t.near(box:fillet_chord({ edge }, 4.0):mass(1e-6).volume, want_chord, 1e-6 * want_chord, "fillet_chord's volume")
      local want_asym = 24000 - length * 6 * 2 * quarter
      t.near(box:fillet_asymmetric({ edge.index }, edge.faces[1], 6.0, 2.0):mass(1e-6).volume, want_asym, 1e-6 * want_asym,
        "fillet_asymmetric's volume")
      t.raises(function() box:fillet_chord({ edge }, 0.0) end, "the chord must be positive")
      t.raises(function() box:fillet_asymmetric({ edge }, edge.faces[1], 6.0, 0.0) end, "distances must be positive")
      -- A conic of the quarter circle's rho is the round itself.
      local round = box:fillet({ edge }, 4.0):mass(1e-6).volume
      local rho = math.sqrt(0.5) / (1 + math.sqrt(0.5))
      t.near(box:fillet_shaped({ edge }, 4.0, "conic", rho, 1e-5):mass(1e-6).volume, round, 1e-6 * round, "fillet_shaped's conic volume")
      t.raises(function() box:fillet_shaped({ edge }, 4.0, "conic", 1.5) end, "rho")
      -- Every edge with each corner set back 5; one edge rounded from 5 past its start to 8 short of its end.
      t.eq(box:fillet_setback(box.edge_rows, 2.0, 5.0).face_count, 66, "fillet_setback's faces")
      t.eq(box:fillet_partial({ edge }, 2.0, 5.0, 8.0).face_count, 9, "fillet_partial's faces")
      -- An ellipse 6 by 2 across the right angle; a radius law "2 + 2 s" along the edge.
      t.near(box:fillet_elliptical({ edge }, edge.faces[1], 6.0, 2.0):mass(1e-6).volume, want_asym, 1e-6 * want_asym,
        "fillet_elliptical's volume")
      local want_law = 24000 - length * quarter * 28 / 3
      -- The ball's envelope leans out of the sections by the square of the law's slope: to 1e-5.
      t.near(box:fillet_law_expr({ edge }, "=2 + 2 * s"):mass(1e-6).volume, want_law, 1e-5 * want_law, "fillet_law_expr's volume")
      t.raises(function() box:fillet_law_expr({ edge }, "=2 - 4 * s") end, "a radius must be positive")
      -- A run-out: 2 short of the start and 3 of the end, each over 4 -- the smoothstep's 13/35 there.
      local want_run = 24000 - quarter * 4 * (length - 13 + 8 * 13 / 35)
      t.near(box:fillet_run_out({ edge }, 2.0, 2.0, 3.0, 4.0, 1e-4):mass(1e-6).volume, want_run, 1e-6 * want_run, "fillet_run_out's volume")
      -- Chamfers on the edge at y = -15, z = 10: varying 2 to 6, the same by a law, by face offset, a corner, two faces.
      local front
      for _, e in ipairs(box.edge_rows) do
        local at = e.kind == "line"
        for _, seg in ipairs(e.segments) do
          for _, p in ipairs(seg) do at = at and math.abs(p[2] + 15) < 1e-9 and math.abs(p[3] - 10) < 1e-9 end
        end
        if at then front = e break end
      end
      t.ok(front ~= nil, "the box has an edge at y = -15, z = 10")
      local varying = box:chamfer_varying({ front }, 2.0, 6.0):mass(1e-6).volume
      local want_varying = 24000 - 40 * (4 + 12 + 36) / 6
      t.near(varying, want_varying, 1e-4 * want_varying, "chamfer_varying's volume")
      t.near(box:chamfer_law({ front }, { { 0, 2 }, { 1, 6 } }):mass(1e-6).volume, varying, 1e-6 * varying, "chamfer_law's volume")
      t.near(box:chamfer_offset(box.edge_rows, 2.0):mass(1e-6).volume, box:chamfer(box.edge_rows, 2.0):mass(1e-6).volume, 1e-9,
        "chamfer_offset's volume")
      local corner = box:find_vertex({ 20, 15, 10 }, 1e-6)
      t.near(box:chamfer_vertex(corner, { 2, 3, 4 }):mass(1e-6).volume, 23996, 1e-7, "chamfer_vertex's volume")
      t.near(box:chamfer_faces(front.faces[1], front.faces[2], 6.0, 2.0):mass(1e-6).volume, 23760, 1e-6 * 23760,
        "chamfer_faces's volume")
    end)

    t.test("fillet_full_round rounds a box top; fillet_rule rounds a plate and boss's ridges", function()
      local rib = bs.Solid.cuboid(40, 6, 12)
      local top = rib:faces():planar():facing(bs.Z):one()
      local front = rib:faces():planar():facing(-bs.Y):one()
      local back = rib:faces():planar():facing(bs.Y):one()
      local want = 40 * 6 * 12 - 40 * 9 * (2 - math.pi / 2)
      t.near(rib:fillet_full_round(front, top, back):mass(1e-6).volume, want, 1e-3 * want, "fillet_full_round's volume")
      t.raises(function() rib:fillet_full_round(front, rib.face_count + 3, back) end, "no such face")
      local body = bs.Solid.cuboid(40, 30, 5):join(bs.Solid.cylinder(6, 8):translate(0, 0, 2.5))
      local every = {}
      for f = 0, body.face_count - 1 do every[#every + 1] = f end
      local before = body:mass(1e-6).volume
      local ridged = body:fillet_rule(every, 1.0, nil, "convex", 0.05):mass(1e-6).volume
      t.ok(ridged < before, ("fillet_rule convex left volume %s from %s"):format(ridged, before))
      t.raises(function() rib:fillet_rule({ 0, 1, 2, 3, 4, 5 }, 1.0, nil, "concave") end, "no edge between the faces matches the rule")
      t.raises(function() rib:fillet_rule({ 0 }, 1.0, nil, "ridges") end, "fillet_rule: rule")
    end)

    -- ---- flange and extrude_to (the Python reference's _holed_sheet,
    -- test_a_flange_turns_a_hole_under_and_carries_it_inward,
    -- test_a_liner_runs_a_hole_down_to_a_tilted_floor, test_flange_and_extrude_to_refuse_by_name).

    -- Whether every segment end of `e` lies on the circle of radius 5 about (1, -2) within `tol`
    -- (and in z = 0 within `ztol` when given).
    local function on_hole(e, tol, ztol)
      for _, s in ipairs(e.segments) do
        local a = s[1]
        if math.abs(math.sqrt((a[1] - 1) ^ 2 + (a[2] + 2) ^ 2) - 5) >= tol then return false end
        if ztol and math.abs(a[3]) >= ztol then return false end
      end
      return true
    end

    -- The 20 x 20 square in z = 0 facing +z with a round hole of radius 5 about (1, -2), and the
    -- hole's rim edges.
    local function holed_sheet()
      local sheet = rect_sheet({ 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, 20, 20)
      local holed = sheet:trim_by_curve(exact_circle({ 1, -2, 0 }, 5), "outside", { 0, 0, -1 }, 0.01)
      local rim = {}
      for _, e in ipairs(holed.edge_rows) do
        if #e.faces == 1 and on_hole(e, 1e-6) then rim[#rim + 1] = e end
      end
      t.ok(#rim > 0, "the hole has a rim")
      return holed, rim
    end

    t.test("sheets from curves: a flange turns a hole under and carries it inward", function()
      local holed, rim = holed_sheet()
      local under = bs.NurbsCurve({ { 0, 0, 0 }, { 0, -3, 0 } }, 1)
      -- Turned under 3 along the face's normal (+z): the hole's own cylinder, 3 deep, below the sheet.
      local wall = holed:flange(rim, under, 1e-3, false)
      t.eq(wall.face_count, #rim)
      t.ok(wall.sheet_error <= 1e-3, "flange error " .. tostring(wall.sheet_error))
      t.ok(math.abs(wall:mass().area - 2 * pi * 5 * 3) < 0.05, "wall area " .. wall:mass().area)
      local lo, hi = wall.bounds[1], wall.bounds[2]
      t.ok(math.abs(lo[3] + 3) < 1e-3 and math.abs(hi[3]) < 1e-3, "wall depth")
      t.ok(math.abs(lo[1] - (1 - 5)) < 1e-2 and math.abs(hi[1] - (1 + 5)) < 1e-2, "wall width")
      -- Carried on outward from the face 2: into the hole, an annulus from radius 5 in to 3.
      local ids = {}
      for i, e in ipairs(rim) do ids[i] = e.index end
      local ring = holed:flange(ids, bs.NurbsCurve({ { 0, 0, 0 }, { 2, 0, 0 } }, 1), nil, false)
      t.ok(math.abs(ring:mass().area - pi * (25 - 9)) < 0.05, "annulus area " .. ring:mass().area)
      -- Joined, the sheet's faces come first and the flange is sewn on.
      local joined = holed:flange(rim, under)
      t.eq(joined.face_count, holed.face_count + #rim)
      t.ok(math.abs(joined:mass().area - (holed:mass().area + 2 * pi * 5 * 3)) < 0.05, "joined area")
      -- The rim is sewn all the way round: every edge on the hole's circle borders the sheet and the flange.
      local on_rim = 0
      for _, e in ipairs(joined.edge_rows) do
        if on_hole(e, 1e-3, 1e-6) then
          on_rim = on_rim + 1
          local f = { e.faces[1], e.faces[2] }
          table.sort(f)
          t.ok(#e.faces == 2 and f[1] == 0 and f[2] == 1, "rim edge " .. e.index .. " borders faces 0 and 1")
        end
      end
      t.ok(on_rim > 0, "rim edges in the joined sheet")
    end)

    t.test("sheets from curves: a liner runs a hole down to a tilted floor", function()
      local holed, rim = holed_sheet()
      -- The floor z = -7 + 0.1 x, wide enough to catch every point: the wall is 7 - 0.1 x deep,
      -- 6.9 on average round a hole centred at x = 1.
      local floor = bs.Solid.edge_surface({ line({ -20, -20, -9 }, { 20, -20, -5 }), line({ 20, -20, -5 }, { 20, 20, -5 }),
        line({ 20, 20, -5 }, { -20, 20, -9 }), line({ -20, 20, -9 }, { -20, -20, -9 }) })
      local wall = holed:extrude_to(rim, { 0, 0, -1 }, floor, 1e-3, false)
      t.eq(wall.face_count, #rim)
      t.ok(wall.sheet_error <= 1e-3, "liner error " .. tostring(wall.sheet_error))
      t.ok(math.abs(wall:mass().area - 2 * pi * 5 * 6.9) < 0.05, "liner area " .. wall:mass().area)
      local lo, hi = wall.bounds[1], wall.bounds[2]
      t.ok(math.abs(lo[3] - (-7 + 0.1 * (1 - 5))) < 1e-2 and math.abs(hi[3]) < 1e-6, "liner depth")
      local joined = holed:extrude_to(rim, { 0, 0, -1 }, floor)
      t.eq(joined.face_count, holed.face_count + #rim)
      t.ok(joined:step_text():find("SURFACE_OF_LINEAR_EXTRUSION", 1, true) ~= nil, "a linear extrusion in the STEP")
    end)

    t.test("sheets from curves: flange and extrude_to refuse by name", function()
      local holed, rim = holed_sheet()
      local under = bs.NurbsCurve({ { 0, 0, 0 }, { 0, -3, 0 } }, 1)
      local e = t.raises(function() holed:flange(rim, bs.NurbsCurve({ { 1, 0, 0 }, { 1, -3, 0 } }, 1)) end,
        "^flange: the section starts at")
      t.ok(is_build_error(e))
      t.raises(function() holed:flange({}, under) end, "^flange: no edges given")
      t.raises(function() holed:flange({ 999 }, under) end, "^flange: no edge 999")
      t.raises(function() holed:flange(rim[1], under) end, "^flange: edges must be a list")
      t.raises(function() bs.Solid.cuboid(10, 10, 10):flange({ 0 }, under) end, "^flange: edge 0 borders 2 faces")
      local floor = rect_sheet({ 0, 0, -7 }, { 1, 0, 0 }, { 0, 1, 0 }, 40, 40)
      t.raises(function() holed:extrude_to(rim, { 0, 0, 1 }, floor) end, "^extrude_to: edge .* misses the target")
      t.raises(function() holed:extrude_to(rim, { 0, 0, 0 }, floor) end, "^extrude_to: the direction has no length")
      t.raises(function() holed:extrude_to(rim, nil, floor) end, "^extrude_to: null direction")
    end)
  end

  -- ---- the R-tree (r-tree plan 3), at parity with the Python reference's test_rtree_*,
  -- test_closest_points_and_k_neighbors_match_brute_force and
  -- test_k_neighbors_reports_a_bad_point_before_a_bad_k, trimmed to what proves the marshalling:
  -- every field read, every refusal's prefix, the lists' length and order, the handle's lifetime.

  -- The 10 x 10 x 10 grid of unit boxes as {id, {min, max}}, id 100 i + 10 j + k, ascending.
  local function rtree_grid()
    local cells = {}
    for i = 0, 9 do
      for j = 0, 9 do
        for k = 0, 9 do
          cells[#cells + 1] = { 100 * i + 10 * j + k, { { i, j, k }, { i + 1, j + 1, k + 1 } } }
        end
      end
    end
    return cells
  end

  -- Two lists of rows (or of numbers) equal, element by element.
  local function rows_same(a, b)
    if #a ~= #b then return false end
    for n = 1, #a do
      if type(a[n]) == "table" then
        if type(b[n]) ~= "table" or not same(a[n], b[n]) then return false end
      elseif a[n] ~= b[n] then
        return false
      end
    end
    return true
  end

  local function pairs_ascending(list)
    for n = 2, #list do
      local p, q = list[n - 1], list[n]
      if not (p[1] < q[1] or (p[1] == q[1] and p[2] <= q[2])) then return false end
    end
    return true
  end

  local function refused(fn, pattern)
    local e = t.raises(fn, pattern)
    t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
    return e
  end

  t.test("rtree: a grid packed or grown answers alike", function()
    local cells = rtree_grid()
    local packed = bs.RTree.from_boxes(cells)
    local grown = bs.RTree()
    t.eq(getmetatable(grown), bs.RTree)
    -- grown backwards, each box shape in turn: {min, max}, a Box, 6 numbers
    for n = #cells, 1, -1 do
      local id, lo, hi = cells[n][1], cells[n][2][1], cells[n][2][2]
      local shapes = { { lo, hi }, bs.Box(lo, hi), { lo[1], lo[2], lo[3], hi[1], hi[2], hi[3] } }
      grown:insert(id, shapes[n % 3 + 1])
    end
    local corner = {}
    for _, c in ipairs(cells) do
      local id = c[1]
      if math.floor(id / 100) <= 2 and math.floor(id / 10) % 10 <= 2 and id % 10 <= 2 then corner[#corner + 1] = id end
    end
    t.eq(#corner, 27)
    local answers = {}
    for _, named in ipairs({ { "from_boxes", packed }, { "insert", grown } }) do
      local name, tree = named[1], named[2]
      t.eq(tree:count(), 1000, name)
      local b = tree.bounds
      t.ok(same(b[1], { 0, 0, 0 }) and same(b[2], { 10, 10, 10 }), name .. ": bounds")
      t.ok(same(tree:search({ { 0, 0, 0 }, { 2, 2, 2 } }), corner), name .. ": search")
      local near = tree:nearest({ -1, -1, -1 }, 1)
      t.eq(#near, 1, name)
      t.eq(near[1][1], 0, name)
      t.near(near[1][2], math.sqrt(3), 1e-12, name)
      t.ok(rows_same(tree:within({ 0, 0, 0 }, 0), { { 0, 0 } }), name .. ": within 0")
      local ids = {}
      for _, h in ipairs(tree:within({ -1, -1, -1 }, 2.5)) do ids[#ids + 1] = h[1] end
      t.ok(same(ids, { 0, 1, 10, 100 }), name .. ": by distance then id")
      local list = tree:self_overlaps()
      t.eq(#list, (28 ^ 3 - 1000) / 2, name)
      for _, p in ipairs(list) do
        if not (p[1] < p[2]) then t.ok(false, name .. ": the smaller id first") end
      end
      t.ok(pairs_ascending(list), name .. ": pairs ascending")
      t.ok(rows_same(tree:self_overlaps(0.5), list), name .. ": unit gaps paired at slack 0.5")
      answers[#answers + 1] = list
    end
    t.ok(rows_same(answers[1], answers[2]), "both trees answer alike")
  end)

  t.test("rtree: two trees, and one tree against itself", function()
    local grid = bs.RTree.from_boxes(rtree_grid())
    local one = bs.RTree.from_boxes({ { 7, { { 4.5, 4.5, 4.5 }, { 5.5, 5.5, 5.5 } } } })
    local ids = { 444, 445, 454, 455, 544, 545, 554, 555 }
    local forward, backward = {}, {}
    for n, id in ipairs(ids) do
      forward[n] = { id, 7 }
      backward[n] = { 7, id }
    end
    t.ok(rows_same(grid:overlaps(one), forward), "grid against one")
    t.ok(rows_same(one:overlaps(grid, 0), backward), "one against grid")
    local twice = grid:overlaps(grid)
    t.eq(#twice, 1000 + 2 * 10476)
    t.ok(pairs_ascending(twice))
  end)

  t.test("rtree: points, insert and remove", function()
    local points = bs.RTree.from_points({ { 0, 0, 0 }, { 5, 0, 0 }, { 1, 0, 0 }, { 0, 3, 0 } })
    t.eq(points:count(), 4)
    t.ok(same(points:search({ { 0.9, -0.1, -0.1 }, { 1.1, 0.1, 0.1 } }), { 2 }))
    t.ok(rows_same(points:nearest({ 4, 0, 0 }, 2), { { 1, 1 }, { 2, 3 } }))

    local tree = bs.RTree()
    local unit = { { 3, 3, 3 }, { 4, 4, 4 } }
    tree:insert(7, unit)
    tree:insert(7, unit)
    t.ok(same(tree:search(unit), { 7, 7 }))
    t.eq(tree:remove(7, unit), true)
    t.eq(tree:remove(7, unit), true)
    t.eq(tree:remove(7, unit), false)
    tree:insert(7, unit)
    t.eq(tree:remove(8, unit), false, "another id")
    t.eq(tree:remove(7, { { 3, 3, 3 }, { 4, 4, 4.5 } }), false, "another box")
    tree:insert(9, { 1, 2, 3 })
    t.eq(tree:count(), 2)
    local b = tree.bounds
    t.ok(same(b[1], { 1, 2, 3 }) and same(b[2], { 4, 4, 4 }), "bounds")
    t.eq(tree:remove(9, { 1, 2, 3 }), true, "a point is removed by the same point")
    t.eq(tree:remove(7, bs.Box(unit[1], unit[2])), true)
    t.eq(tree:count(), 0)
    t.eq(tree.bounds, nil)
    local largest = 2 ^ 32 - 1
    tree:insert(largest, { 1, 2, 3 })
    t.ok(same(tree:search({ 0, 0, 0, 5, 5, 5 }), { largest }))
    t.eq(tree:remove(largest, { 1, 2, 3 }), true)
  end)

  t.test("rtree: closest_points and k_neighbors match a brute force", function()
    local state = 5
    local function next_number()
      state = (state * 1664525 + 1013904223) % 4294967296
      return state / 4294967296
    end
    local function points_of(n)
      local out = {}
      for i = 1, n do out[i] = { 10 * next_number(), 10 * next_number(), 10 * next_number() } end
      return out
    end
    local hay, needles = points_of(30), points_of(5)
    local function by_distance(q)
      local order = {}
      for i = 1, #hay do order[i] = i - 1 end
      table.sort(order, function(x, y)
        local dx, dy = dist(hay[x + 1], q), dist(hay[y + 1], q)
        if dx ~= dy then return dx < dy end
        return x < y
      end)
      return order
    end
    local closest = bs.closest_points(hay, needles, 3)
    local knn = bs.k_neighbors(hay, needles, 4)
    t.eq(#closest, 5)
    t.eq(#knn, 5)
    local some, all = false, true
    for n, q in ipairs(needles) do
      local order = by_distance(q)
      local in_limit, first = {}, {}
      for _, i in ipairs(order) do
        if dist(hay[i + 1], q) <= 3 then in_limit[#in_limit + 1] = i end
      end
      for m = 1, 4 do first[m] = order[m] end
      t.ok(same(closest[n], in_limit), "closest points, needle " .. (n - 1))
      t.ok(same(knn[n], first), "k neighbors, needle " .. (n - 1))
      some = some or #in_limit > 0
      all = all and #in_limit == #hay
    end
    t.ok(some and not all, "the limit chose nothing or everything")
    t.ok(same(bs.k_neighbors(hay, { needles[1], needles[2] }, 500)[2], by_distance(needles[2])),
      "k over the hay count is every point")
    local empty = bs.k_neighbors({}, { needles[1], needles[2] }, 3)
    t.eq(#empty, 2, "an empty hay")
    t.eq(#empty[1], 0)
    t.eq(#empty[2], 0)
  end)

  t.test("rtree: refusals name their call, and ids and k are checked before the call", function()
    local nan, inf = 0 / 0, math.huge
    local tree = bs.RTree()
    refused(function() tree:insert(1, { { 0, 0, 0 }, { nan, 1, 1 } }) end, "^rtree_insert: .*is not a box$")
    refused(function() tree:insert(1, { { 1, 0, 0 }, { 0, 1, 1 } }) end, "^rtree_insert: .*is not a box$")
    refused(function() tree:insert(1, { inf, 0, 0 }) end, "^rtree_insert_point: .*is not finite$")
    t.eq(tree:count(), 0, "a refused insert changed the tree")
    refused(function() tree:remove(1, { { 1, 0, 0 }, { 0, 1, 1 } }) end, "^rtree_remove: ")
    t.eq(tree:remove(1, { { 0, 0, 0 }, { 1, 1, 1 } }), false, "absent right after a refusal")
    refused(function() tree:search({ { 0, 0, 0 }, { nan, 1, 1 } }) end, "^rtree_search: ")
    refused(function() tree:within({ nan, 0, 0 }, 1) end, "^rtree_within: .*is not finite$")
    refused(function() tree:nearest({ nan, 0, 0 }, 1) end, "^rtree_nearest: .*is not finite$")
    refused(function() tree:within({ 0, 0, 0 }, -1) end, "^rtree_within: radius %-1 is not a distance$")
    refused(function() tree:self_overlaps(nan) end, "^rtree_self_overlaps: slack NaN is not a distance$")
    refused(function() tree:overlaps(tree, -0.5) end, "^rtree_overlaps: ")
    refused(function() tree:nearest({ 0, 0, 0 }, 1000001) end, "^rtree_nearest: k 1000001 is not at most 1000000$")
    refused(function() bs.RTree.from_boxes({ { 1, { { 0, 0, 0 }, { 1, 1, 1 } } }, { 2, { { 2, 0, 0 }, { 1, 1, 1 } } } }) end,
      "^rtree_from_boxes: entry 1")
    refused(function() bs.RTree.from_points({ { 0, 0, 0 }, { 0, nan, 0 } }) end, "^rtree_from_points: point 1 is not finite$")
    -- the shapes, refused here
    refused(function() tree:insert(1, "box") end, "^rtree_insert: a box is ")
    refused(function() tree:insert(1, { 0, 0 }) end, "^rtree_insert: a box is ")
    refused(function() tree:within({ 0, 0 }, 1) end, "^rtree_within: a point is 3 numbers")
    refused(function() tree:within({ 0, 0, 0 }, "1") end, "^rtree_within: radius .* is not a number$")
    refused(function() bs.RTree.from_boxes({ 7 }) end, "^rtree_from_boxes: entry 0 is not an {id, box} pair")
    refused(function() tree:overlaps({}) end, "^rtree_overlaps: other must be an RTree")

    local origin = { { 0, 0, 0 } }
    refused(function() bs.closest_points(origin, origin, -1) end, "^closest_points: limit %-1 is not a distance$")
    refused(function() bs.closest_points({ { 0, 0, 0 }, { nan, 0, 0 } }, { { inf, 0, 0 } }, -1) end,
      "^closest_points: limit %-1 is not a distance$")
    refused(function() bs.closest_points(origin, { { nan, 0, 0 } }, 1) end, "^closest_points: needle point 0 is not finite$")
    refused(function() bs.closest_points({ { 0, 0, 0 }, { 0, 0, nan } }, { { nan, 0, 0 } }, 1) end,
      "^closest_points: hay point 1 is not finite$")
    refused(function() bs.k_neighbors({ { 0, 0, 0 }, { inf, 0, 0 } }, origin, 1000001) end, "^k_neighbors: hay point 1 is not finite$")
    refused(function() bs.k_neighbors(origin, origin, 1000001) end, "^k_neighbors: k 1000001 is not at most 1000000$")
    -- the limit as Rust's {} prints an f64: the shortest round-trip digits, never an exponent
    for _, c in ipairs({
      { -1e-7, "-0.0000001" }, { -1e20, "-100000000000000000000" }, { -1.5, "-1.5" }, { -(0.1 + 0.2), "-0.30000000000000004" },
      { nan, "NaN" }, { -inf, "-inf" }, { -5e-324, "-0." .. ("0"):rep(323) .. "5" }, { -1e-323, "-0." .. ("0"):rep(322) .. "1" },
      { -1e16, "-10000000000000000" }, { -1.2345678901234568e17, "-123456789012345680" }, { -1e21, "-1000000000000000000000" },
      { -0.000123, "-0.000123" }, { -2.5e-5, "-0.000025" },
    }) do
      refused(function() bs.closest_points(origin, origin, c[1]) end,
        "^closest_points: limit " .. c[2]:gsub("[%-%.]", "%%%0") .. " is not a distance$")
    end

    -- a number is not a uint32_t: refused before the FFI could wrap it
    for _, id in ipairs({ -1, 2 ^ 32 }) do
      local shown = ("%.14g"):format(id):gsub("%-", "%%-")
      refused(function() tree:insert(id, { 0, 0, 0 }) end, "^rtree_insert: id is out of range: " .. shown .. "$")
      refused(function() tree:insert(id, { { 0, 0, 0 }, { 1, 1, 1 } }) end, "^rtree_insert: id is out of range: " .. shown .. "$")
      refused(function() tree:remove(id, { 0, 0, 0 }) end, "^rtree_remove: id is out of range: " .. shown .. "$")
      refused(function() bs.RTree.from_boxes({ { id, { 0, 0, 0 } } }) end,
        "^rtree_from_boxes: entry 0: id is out of range: " .. shown .. "$")
      refused(function() tree:nearest({ 0, 0, 0 }, id) end, "^rtree_nearest: k is out of range: " .. shown .. "$")
      refused(function() bs.k_neighbors(origin, origin, id) end, "^k_neighbors: k is out of range: " .. shown .. "$")
    end
    t.eq(tree:count(), 0, "an id out of range reached the tree")
    refused(function() tree:insert(1.5, { 0, 0, 0 }) end, "^rtree_insert: id must be a whole number")
    refused(function() tree:insert("1", { 0, 0, 0 }) end, "^rtree_insert: id must be a whole number")
    refused(function() tree:nearest({ 0, 0, 0 }, 1.5) end, "^rtree_nearest: k must be a whole number")
    refused(function() bs.k_neighbors(origin, origin, nan) end, "^k_neighbors: k must be a whole number")
    -- a NaN is no whole number; an infinity is one out of range
    refused(function() tree:insert(nan, { 1, 2, 3 }) end, "^rtree_insert: id must be a whole number, got nan$")
    refused(function() tree:insert(inf, { 1, 2, 3 }) end, "^rtree_insert: id is out of range: inf$")
    refused(function() tree:nearest({ 0, 0, 0 }, -inf) end, "^rtree_nearest: k is out of range: %-inf$")
    t.eq(tree:count(), 0, "a refused id reached the tree")
  end)

  t.test("rtree: an empty tree answers nothing, and a closed one refuses", function()
    local other = bs.RTree.from_boxes(rtree_grid())
    local empty = bs.RTree()
    t.eq(empty:count(), 0)
    t.eq(empty.bounds, nil)
    t.eq(#empty:search({ { 0, 0, 0 }, { 1, 1, 1 } }), 0)
    t.eq(#empty:within({ 0, 0, 0 }, 10), 0)
    t.eq(#empty:nearest({ 0, 0, 0 }, 3), 0)
    t.eq(#empty:self_overlaps(), 0)
    t.eq(#empty:overlaps(other), 0)
    t.eq(#other:overlaps(empty), 0)
    t.eq(#other:nearest({ 0, 0, 0 }, 0), 0)
    t.eq(bs.RTree.from_boxes({}):count(), 0)
    t.eq(bs.RTree.from_points({}):count(), 0)
    t.eq(empty.closed, false)
    empty:close()
    empty:close()
    t.eq(empty.closed, true)
    local closed = "^rtree: closed$"
    refused(function() return empty:count() end, closed)
    refused(function() return empty.bounds end, closed)
    refused(function() empty:insert(1, { 0, 0, 0 }) end, closed)
    refused(function() empty:remove(1, { 0, 0, 0 }) end, closed)
    refused(function() empty:search({ 0, 0, 0 }) end, closed)
    refused(function() empty:within({ 0, 0, 0 }, 1) end, closed)
    refused(function() empty:nearest({ 0, 0, 0 }, 1) end, closed)
    refused(function() empty:self_overlaps() end, closed)
    refused(function() other:overlaps(empty) end, closed)
    refused(function() empty:overlaps(other) end, closed)
    other:close()
    t.eq(other.closed, true)
  end)

  -- ---- the interpolator, the circumscribed polygon, merge and regions, at parity with the
  -- Python reference's test_interpolator_*, test_circumscribed_polygon_touches_its_circle,
  -- test_merge_* and test_a_merged_body_is_refused_*, trimmed to what proves the marshalling:
  -- every field read, every refusal's prefix, the lists' length and order, the handle's lifetime.

  local SQUARES = { 0, 1, 4, 9, 16 }
  local INTERPOLATOR_MODES = { "nearest", "linear", "cosine", "cubic", "catmull_rom" }
  local MERGE_TOL = 1e-6

  local function fails(fn, pattern)
    local e = t.raises(fn, pattern)
    t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
    return e
  end

  -- Two answers of an interpolator equal exactly: numbers, or lists of numbers.
  local function values_same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) == "number" then return a == b end
    return same(a, b)
  end

  -- ---- the expression language on its own, at parity with the Python reference's
  -- test_expression_values_names_and_spans: a value with an environment, the unit, the names,
  -- each error's span (and one with none), the handle's lifetime.
  t.test("expression: values, the unit, names, spans and lifetime", function()
    local x = bs.Expression("w + 600 mm")
    t.eq(getmetatable(x), bs.Expression)
    t.eq(x:evaluate('{"w": 400}'), "1000")
    x:close()
    t.eq(bs.Expression("1 m"):evaluate(), "1000", "no environment, lengths in mm")
    t.eq(bs.Expression.parse("1 m", "m"):evaluate(""), "1")
    t.eq(bs.Expression("racks.kw"):evaluate('{"racks": [{"kw": 40}, {"kw": 12}]}'), "[40, 12]")
    local rack = bs.Expression("u * 44.45 mm + base")
    t.ok(same(rack:names(), { "u", "base" }), "names")
    for u, want in ipairs({ "100", "144.45", "188.9" }) do
      t.eq(rack:evaluate(('{"u": %d, "base": 100}'):format(u - 1)), want)
    end

    local e = fails(function() bs.Expression("1 + * 2") end, "^expression_parse: expected a value, found `%*`$")
    t.eq(e.start, 4); t.eq(e.end_, 5); t.ok(same(e.span, { 4, 5 }), "the parse error's span")
    e = fails(function() bs.Expression("a + b * 2"):evaluate('{"a": 1}') end, "^expression_evaluate: unknown name `b`$")
    t.eq(e.start, 4); t.eq(e.end_, 5)
    e = fails(function() bs.Expression("1 / 0"):evaluate() end, "^expression_evaluate: division by zero$")
    t.eq(e.start, nil); t.eq(e.end_, nil); t.eq(e.span, nil)

    t.eq(rack.closed, false)
    rack:close()
    rack:close()
    t.eq(rack.closed, true)
    fails(function() rack:evaluate() end, "^expression: closed$")
    for _ = 1, 2000 do   -- no leak: each parse and value is freed as it goes
      local y = bs.Expression("a * 2")
      t.eq(y:evaluate('{"a": 1}'), "2")
      y:close()
    end
  end)

  -- ---- a part document evaluated as a part in one call, at parity with the Rust SDK's
  -- tests/part.rs and the Python reference's evaluate_part: bodies with their solids, the rest as
  -- JSON; a configuration, params laid over and read back; the refusals in the kernel's words.
  t.test("evaluate_part: bodies, a configuration, params read back, refusals", function()
    local cabinet = [[{"format": "cadaclysm-blacksmith", "version": 7, "units": "mm", "params": {"w": 600, "n": 3, "finish": "grey"},
  "nodes": [
    {"id": "case", "kind": "solid.cuboid", "x": "=w", "y": 400, "z": 20, "anchor": "base"},
    {"id": "shelf", "kind": "solid.cuboid", "x": "=w - 40", "y": 380, "z": 5, "anchor": "base", "at": "=zip(range(n) * 0, range(n) * 0, 100 + range(n) * 200)"},
    {"id": "door", "kind": "solid.cuboid", "x": "=w", "y": 10, "z": 800, "anchor": "base", "at": [0, -205, 0]},
    {"id": "case_body", "kind": "part.body", "body": "='case|' + finish", "solids": ["case", "shelf"]},
    {"id": "door_body", "kind": "part.body", "body": "door|white", "solids": ["door"]},
    {"id": "hinge", "kind": "frame.xy", "origin": ["=w / 2", -210, 0]},
    {"id": "j", "kind": "part.joint", "joint": "door", "type": "revolute", "parent": "case_body", "child": "door_body", "frame": "hinge", "range": ["0 deg", "100 deg"]},
    {"id": "top", "kind": "frame.xy", "origin": [0, 0, 20]},
    {"id": "ports", "kind": "part.connector", "connector": "ports", "type": "power", "body": "case_body", "frames": ["top"], "depth": 0, "length": 0}
  ],
  "configurations": [{"name": "frame only", "params": {}, "suppressed": {"door": true, "door_body": true, "j": true}}],
  "meta": {"dc": {"name": "Cabinet {w}"}},
  "commits": [{"id": "c0", "parents": [], "ops": [], "inverses": []}], "branches": {"main": "c0"}, "branch": "main", "head": "c0"}]]
    local function shape(e)
      local out = {}
      for i, b in ipairs(e.bodies) do out[i] = b.name .. " x" .. #b.solids end
      return table.concat(out, ", ")
    end
    local function contains(s, part) return s:find(part, 1, true) ~= nil end

    local e = bs.evaluate_part(cabinet)
    t.eq(shape(e), "case|grey x4, door|white x1", "bodies with their solids")
    t.eq(getmetatable(e.bodies[2].solids[1]), bs.Solid)
    local box = e.bodies[2].solids[1].bounds
    t.ok(math.abs(box[2][3] - box[1][3] - 800) < 1e-3, "the door is 800 tall")
    t.ok(contains(e.json, '"connectors": [{"name": "ports", "frame": [0, 0, 20, 1, 0, 0, 0, 1, 0, 0, 0, 1]}]'), e.json)
    t.ok(contains(e.json, '"joints": [{"child": "door|white", "type": "revolute", "frame": [300, -210, 0, '), e.json)
    local tail = '"params": {}, "meta": {"dc": {"name": "Cabinet {w}"}}, "errors": []}'
    t.eq(e.json:sub(-#tail), tail)
    for _, b in ipairs(e.bodies) do for _, s in ipairs(b.solids) do s:close() end end

    e = bs.evaluate_part(cabinet, "frame only", [[{"w": 800, "n": 5, "finish": "='black'"}]], { "w", "finish" })
    t.eq(shape(e), "case|black x6", "a configuration and params laid over")
    t.ok(contains(e.json, '"joints": [], "params": {"w": 800, "finish": "black"}'), e.json)

    fails(function() bs.evaluate_part(cabinet, "huge") end, "^part_evaluate: ")
    fails(function() bs.evaluate_part(cabinet, nil, "[1]") end, "^part_evaluate: params: not a JSON object$")
    fails(function() bs.evaluate_part(cabinet, nil, nil, { "nope" }) end, "`nope` is not a param")
  end)

  t.test("interpolator: closed forms on the squares", function()
    local sq = bs.Interpolator(SQUARES)
    t.eq(getmetatable(sq), bs.Interpolator)
    t.eq(sq:count(), 5)
    t.eq(sq.dimension, 1)
    t.eq(sq.cyclic, false)
    for _, mode in ipairs(INTERPOLATOR_MODES) do
      for k, y in ipairs(SQUARES) do
        local v = sq:at(k - 1, mode)
        t.eq(type(v), "number", mode)
        t.near(v, y, 1e-12, mode .. " at " .. (k - 1))
      end
      -- open: clamped to the end samples
      t.near(sq:at(-2, mode), 0, 1e-12, mode .. " at -2")
      t.near(sq:at(7, mode), 16, 1e-12, mode .. " at 7")
    end
    t.eq(sq:nearest(1.5), 4)
    t.eq(sq:nearest(1.49), 1)
    t.near(sq:linear(1.5), 2.5, 1e-12)
    t.near(sq:cosine(1.5), 2.5, 1e-12)
    t.near(sq:cosine(1.25), 1 + 3 * (1 - math.cos(pi / 4)) / 2, 1e-12)
    t.near(sq:cubic(1.5), 2.0, 1e-12)
    t.near(sq:catmull_rom(1.5), 2.25, 1e-12)
    t.eq(sq:at(1.5), sq:linear(1.5), "linear by default")
    local ring = bs.Interpolator(SQUARES, true)
    t.eq(ring.cyclic, true)
    t.near(ring:catmull_rom(5), ring:catmull_rom(0), 1e-12)
    t.near(ring:linear(-0.5), 8.0, 1e-12, "halfway from the last sample back to the first")
    ring:close()
  end)

  t.test("interpolator: points answer lists, and sample is a loop of at", function()
    local helix = {}
    for k = 0, 8 do helix[k + 1] = { math.cos(0.7 * k), math.sin(0.7 * k), 0.3 * k } end
    local h = bs.Interpolator(helix)
    t.eq(h:count(), 9)
    t.eq(h.dimension, 3)
    t.ok(all_near(h:at(2), helix[3], 1e-12), "at a whole t, the sample")
    local v = h:catmull_rom(2.5)
    t.eq(type(v), "table")
    t.eq(#v, 3)
    local ts = {}
    for k = 0, 49 do ts[k + 1] = -1.0 + 10.0 * k / 49 end
    for _, mode in ipairs(INTERPOLATOR_MODES) do
      local list = h:sample(ts, mode)
      t.eq(#list, #ts, mode)
      for k, x in ipairs(ts) do
        t.ok(values_same(list[k], h:at(x, mode)), mode .. ": sample " .. (k - 1) .. " is at's")
      end
    end
    local none = h:sample({})
    t.eq(type(none), "table")
    t.eq(#none, 0)
    local square = bs.Interpolator({ { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }, true)
    t.ok(all_near(square:linear(-0.5), { 0, 0.5 }, 1e-12), "wraps")
    local two = square:sample({ 0.5, 1.5 })
    t.eq(#two, 2)
    t.ok(all_near(two[1], { 0.5, 0 }, 1e-12) and all_near(two[2], { 1, 0.5 }, 1e-12), "two 2D values in order")
    local scalars = bs.Interpolator(SQUARES):sample({ 0, 1.5, 4 }, "linear")
    t.ok(same(scalars, { 0, 2.5, 16 }), "numbers at dimension 1")
  end)

  t.test("interpolator: refusals, and a closed one refuses", function()
    local nan, inf = 0 / 0, math.huge
    fails(function() bs.Interpolator({}) end, "^interpolator_new: no samples")
    fails(function() bs.Interpolator({ 0, 1, nan }) end, "^interpolator_new: sample 2 is not finite")
    fails(function() bs.Interpolator({ { 0, 1 }, { 2, 3, 4 } }) end, "^interpolator: samples differ in length %(2, 3%)$")
    fails(function() bs.Interpolator({ 1, { 2 } }) end, "^interpolator: samples are all numbers or all lists of numbers")
    fails(function() bs.Interpolator({ { 1 }, 2 }) end, "^interpolator: samples are all numbers or all lists of numbers")
    local sq = bs.Interpolator(SQUARES)
    local names = "is not one of nearest, linear, cosine, cubic, catmull_rom$"
    fails(function() sq:at(1, "spline") end, "^interpolator: mode 'spline' " .. names)
    fails(function() sq:sample({ 1 }, "bezier") end, "^interpolator: mode 'bezier' " .. names)
    fails(function() sq:sample({}, "bezier") end, "^interpolator: mode 'bezier' " .. names)
    fails(function() sq:at(1, 3) end, "^interpolator: mode 3 " .. names)
    fails(function() sq:linear(nan) end, "^interpolator_at: t NaN is not finite")
    fails(function() sq:sample({ 0, inf }) end, "^interpolator_sample: t 1 %(inf%) is not finite")
    fails(function() sq:linear("1") end, "^interpolator_at: t '1' is not a number$")
    t.eq(sq.closed, false)
    sq:close()
    sq:close()
    t.eq(sq.closed, true)
    t.eq(tostring(sq), "Interpolator(closed)")
    local closed = "^interpolator: closed$"
    fails(function() sq:linear(1) end, closed)
    fails(function() sq:sample({ 1 }) end, closed)
    fails(function() return sq:count() end, closed)
    fails(function() return sq.dimension end, closed)
    fails(function() return sq.cyclic end, closed)
  end)

  t.test("circumscribed polygon: its sides touch its circle", function()
    local cx, cy, r, n = 2, -1, 5, 6
    local hex = bs.Profile.circumscribed_polygon({ cx, cy }, r, n, 0.3)
    t.eq(getmetatable(hex), bs.Profile)
    -- perimeter 2 n r tan(pi/n) through the library's own length (there is no area call)
    local perimeter = 2 * n * r * math.tan(pi / n)
    t.near(hex:length().length, perimeter, 1e-9 * perimeter)
    -- 2n points evenly round it by arc length, from the first corner: corners on the circle
    -- of r / cos(pi/n) alternating with the sides' midpoints on the circle of r
    local points = hex:divide_by_count(2 * n)
    t.ok(#points >= 2 * n, "points: " .. #points)
    for k = 1, 2 * n do
      local p = points[k].point
      local want = (k % 2 == 1) and r / math.cos(pi / n) or r
      t.near(math.sqrt((p[1] - cx) ^ 2 + (p[2] - cy) ^ 2), want, 1e-6 * r, "point " .. (k - 1))
    end
    local first = points[1].point
    t.near(math.atan2(first[2] - cy, first[1] - cx), 0.3, 1e-9, "the first corner at angle")
    local e = fails(function() bs.Profile.circumscribed_polygon({ 0, 0 }, 10, 2) end)
    t.eq(e.message, "profile_circumscribed_polygon: a polygon has at least 3 sides, not 2")
    -- a number is not a uint32_t: refused before the FFI could wrap it
    fails(function() bs.Profile.circumscribed_polygon({ 0, 0 }, 10, -1) end,
      "^profile_circumscribed_polygon: sides is out of range: %-1$")
    fails(function() bs.Profile.circumscribed_polygon({ 0, 0 }, 10, 2 ^ 32 + 6) end,
      "^profile_circumscribed_polygon: sides is out of range: 4294967302$")
    fails(function() bs.Profile.circumscribed_polygon({ 0, 0 }, 10, 6.5) end,
      "^profile_circumscribed_polygon: sides must be a whole number, got 6.5$")
  end)

  t.test("merge: two cubes at a corner are the outside and three cells", function()
    local a = bs.Solid.cuboid(1, 1, 1)
    local b = a:translate(0.5, 0.5, 0.5)
    local phases = {}
    local m = a:merge(b, MERGE_TOL, function(phase) phases[phase] = true end)
    t.eq(getmetatable(m), bs.Solid)
    t.ok(phases.imprint and phases.select and phases.check, "the merge's phases reach progress")
    t.eq(m.face_count, 18)
    local regions = m:regions()
    t.eq(#regions, 4)
    local total, finite_faces = 0, {}
    for i, r in ipairs(regions) do
      t.eq(getmetatable(r), bs.Region)
      t.eq(r.index, i - 1, "indices from 0, in order")
      t.eq(r.finite, i > 1, "region " .. (i - 1) .. " finite")
      t.eq(r.shells, 1)
      t.eq(getmetatable(r.box), bs.Box)
      for k, s in ipairs(r.sides) do
        t.eq(getmetatable(s), bs.FaceSide)
        t.ok(s.sense == 1 or s.sense == -1, "a sense is +1 or -1, not " .. tostring(s.sense))
        if k > 1 then
          local p = r.sides[k - 1]
          t.ok(p.face < s.face or (p.face == s.face and p.sense < s.sense), "sides ascending by face then sense")
        end
        if r.finite then finite_faces[s.face] = true end
      end
      total = total + #r.sides
    end
    t.eq(total, 2 * m.face_count, "each face's two sides")
    for f = 0, m.face_count - 1 do t.ok(finite_faces[f], "face " .. f .. " bounds a cell") end
    local volumes, small = {}, nil
    for i = 2, 4 do
      local v = m:region_solid(i - 1):mass().volume
      volumes[#volumes + 1] = v
      if math.abs(v - 0.125) < 1e-6 then small = regions[i] end
    end
    table.sort(volumes)
    t.ok(all_near(volumes, { 0.125, 0.875, 0.875 }, 1e-6), "cell volumes")
    t.ok(small ~= nil, "the 1/8 cell")
    t.eq(#small.sides, 6)
    for _, s in ipairs(small.sides) do t.eq(s.sense, -1, "inside both, behind its walls") end
    t.ok(all_near(small.box.lo, { 0, 0, 0 }, 1e-6) and all_near(small.box.hi, { 0.5, 0.5, 0.5 }, 1e-6), "its box")
    -- value records: equal by value
    local again = m:regions()
    t.eq(#again, #regions)
    for i = 1, #regions do
      t.ok(again[i] == regions[i], "region " .. (i - 1) .. " equal by value")
      t.ok(rawequal(again[i], regions[i]) == false)
    end
    t.ok(not (again[2] == again[3]), "two cells differ")
    t.ok(regions[1].sides[1] == again[1].sides[1], "a face side equal by value")
    t.ok(not (regions[1].sides[1] == regions[1].sides[2]), "two face sides differ")
  end)

  t.test("merge: a ball in a box is a box cell with a void", function()
    local m = bs.Solid.cuboid(1, 1, 1):merge(bs.Solid.sphere(0.3), MERGE_TOL)
    local regions = m:regions()
    t.eq(#regions, 3)
    local ball = 4.0 / 3.0 * pi * 0.3 ^ 3
    local v1, v2 = m:region_solid(1):mass().volume, m:region_solid(2):mass().volume
    local box, inner = 2, 3
    if v2 > v1 then box, inner = 3, 2 end
    t.near(math.max(v1, v2), 1 - ball, 1e-6)
    t.near(math.min(v1, v2), ball, 1e-6)
    t.eq(regions[box].shells, 2)
    t.eq(regions[inner].shells, 1)
  end)

  t.test("merge: its body is refused by the manifold verbs, and its cells are not", function()
    local a = bs.Solid.cuboid(1, 1, 1)
    local m = a:merge(a:translate(0.5, 0.5, 0.5), MERGE_TOL)
    fails(function() m:join(a, MERGE_TOL) end,
      "^join: the join needs a manifold solid, and this one has edges of three or more faces")
    fails(function() m:mass() end, "^mass_properties: the mass needs a manifold solid")
    fails(function() m:region_solid(0) end, "^region_solid: region 0 is the infinite region$")
    fails(function() m:region_solid(4) end, "^region_solid: region 4 is not below 4$")
    fails(function() a:merge(a, -1.0) end, "^merge: tolerance must be positive and finite")
    fails(function() a:merge("a") end, "^merge: expected a Solid")
    -- a number is not a uint32_t: refused before the FFI could wrap it
    fails(function() m:region_solid(-1) end, "^region_solid: region is out of range: %-1$")
    fails(function() m:region_solid(2 ^ 32 + 1) end, "^region_solid: region is out of range: 4294967297$")
    fails(function() m:region_solid(1.5) end, "^region_solid: region must be a whole number, got 1.5$")
    -- a cell is an ordinary solid again
    t.ok(m:region_solid(1):join(a, MERGE_TOL).face_count > 0)
    -- an ordinary solid has two regions: outside in front of every face, inside behind
    local regions = a:regions()
    t.eq(#regions, 2)
    t.eq(regions[1].finite, false)
    t.eq(regions[2].finite, true)
    t.eq(#regions[1].sides, 6)
    for _, s in ipairs(regions[1].sides) do t.eq(s.sense, 1, "outside") end
    for _, s in ipairs(regions[2].sides) do t.eq(s.sense, -1, "inside") end
    m:close()
    fails(function() m:regions() end, "^solid: closed$")
  end)

  -- ---- rays, triangle trees and a solid's face tree (r-tree plan 6): Python's
  -- test_rtree_ray_*, test_rtree_from_triangles_* and test_solid_face_tree_*, trimmed.

  t.test("rtree: a ray through a row", function()
    local cells = {}
    for i = 0, 9 do cells[i + 1] = { i, { { i, 0, 0 }, { i + 1, 1, 1 } } } end
    local row = bs.RTree.from_boxes(cells)
    local start = { -1, 0.5, 0.5 }
    local along = {}
    for i = 0, 9 do along[i + 1] = { i, i + 1 } end
    t.ok(rows_same(row:ray(start, { 1, 0, 0 }), along), "entry t per box")
    t.ok(rows_same(row:ray(start, { 2, 0, 0 }, 1), { { 0, 0.5 }, { 1, 1 } }), "t in units of the direction")
    t.ok(rows_same(row:ray(start, { 1, 0, 0 }, 3), { { 0, 1 }, { 1, 2 }, { 2, 3 } }), "max_t cuts the row")
    t.ok(rows_same(row:ray({ 2.5, 0.5, 0.5 }, { 1, 0, 0 }, 1), { { 2, 0 }, { 3, 0.5 } }), "from inside: 0")
    t.ok(rows_same(row:ray({ 11, 0.5, 0.5 }, { -1, 0, 0 }, 2), { { 9, 1 }, { 8, 2 } }), "backwards")
    t.eq(#row:ray({ -1, 1, 0.5 }, { 1, 0, 0 }), 10, "grazing the top face counts")
    t.eq(#row:ray({ -1, 1 + 1e-12, 0.5 }, { 1, 0, 0 }), 0)
    t.eq(#row:ray(start, { 1, 0, 0 }, math.huge), 10)
    t.eq(#row:ray(start, { 1, 0, 0 }, nil), 10, "nil max_t is infinity")
    t.eq(#bs.RTree():ray(start, { 1, 0, 0 }), 0, "an empty tree")
    local nan, inf = 0 / 0, math.huge
    refused(function() row:ray({ 0, 0, 0 }, { 0, 0, 0 }) end, "^rtree_ray: direction %(0, 0, 0%) is not a direction$")
    refused(function() row:ray({ 0, 0, 0 }, { 1, 0, 0 }, -1) end, "^rtree_ray: max_t %-1 is not a distance$")
    refused(function() row:ray({ 0, 0, 0 }, { 1, 0, 0 }, nan) end, "^rtree_ray: max_t NaN is not a distance$")
    refused(function() row:ray({ nan, 0, 0 }, { 1, 0, 0 }) end, "^rtree_ray: origin %(NaN, 0, 0%) is not finite$")
    refused(function() row:ray({ 0, 0, 0 }, { inf, 0, 0 }) end, "^rtree_ray: direction %(inf, 0, 0%) is not finite$")
    -- the shapes, refused here
    refused(function() row:ray({ 0, 0 }, { 1, 0, 0 }) end, "^rtree_ray: an origin is 3 numbers")
    refused(function() row:ray({ 0, 0, 0 }, "x") end, "^rtree_ray: a direction is 3 numbers")
    refused(function() row:ray({ 0, 0, 0 }, { 1, 0, 0 }, "1") end, "^rtree_ray: max_t .* is not a number$")
    row:close()
    refused(function() row:ray(start, { 1, 0, 0 }) end, "^rtree: closed$")
  end)

  t.test("rtree: from_triangles boxes each triangle", function()
    local nan, inf = 0 / 0, math.huge
    local positions = { { 0, 0, 0 }, { 2, 0, 0 }, { 0, 3, 0 }, { nan, 0, 0 }, { 5, 1, 4 } }
    local tree = bs.RTree.from_triangles(positions, { { 0, 1, 2 }, { 1, 4, 1 } })
    t.eq(tree:count(), 2)
    local b = tree.bounds
    t.ok(same(b[1], { 0, 0, 0 }) and same(b[2], { 5, 3, 4 }), "point 3 is used by no triangle")
    t.ok(same(tree:search({ 1, 1, 0 }), { 0 }), "ids are the triangle indices")
    t.ok(same(tree:search({ 4, 0.5, 2 }), { 1 }))
    t.ok(rows_same(tree:ray({ -1, 0.5, 0 }, { 1, 0, 0 }), { { 0, 1 }, { 1, 3 } }))
    t.eq(bs.RTree.from_triangles({}, {}):count(), 0)
    local four = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }
    refused(function() bs.RTree.from_triangles(four, { { 0, 1, 2 }, { 0, 4, 1 } }) end,
      "^rtree_from_triangles: triangle 1 names point 4 of 4$")
    refused(function() bs.RTree.from_triangles({ { 0, 0, 0 }, { 0, inf, 0 } }, { { 0, 1, 0 } }) end,
      "^rtree_from_triangles: triangle 0 point 1 is not finite$")
    -- the shapes and the index range, refused here
    refused(function() bs.RTree.from_triangles({ { 0, 0, 0 }, { 1, 1 } }, { { 0, 0, 0 } }) end,
      "^rtree_from_triangles: point 1 is not 3 numbers")
    refused(function() bs.RTree.from_triangles(four, { { 0, 1, 2 }, { 0, 1 } }) end,
      "^rtree_from_triangles: triangle 1 is not 3 indices")
    refused(function() bs.RTree.from_triangles(four, "x") end, "^rtree_from_triangles: expected a list of triangles")
    for _, k in ipairs({ { -1, "%-1" }, { 2 ^ 32, "4294967296" } }) do
      refused(function() bs.RTree.from_triangles(four, { { 0, 1, 2 }, { 0, k[1], 1 } }) end,
        "^rtree_from_triangles: triangle 1's index is out of range: " .. k[2] .. "$")
    end
    refused(function() bs.RTree.from_triangles(four, { { 0, 1.5, 2 } }) end,
      "^rtree_from_triangles: triangle 0's index must be a whole number")
  end)

  t.test("rtree: a cuboid's face tree", function()
    local cuboid = bs.Solid.cuboid(3, 4, 5)
    local faces = cuboid:face_tree()
    t.eq(getmetatable(faces), bs.RTree)
    t.eq(faces:count(), 6)
    local grow = 5 * 1e-3
    local b = faces.bounds
    t.ok(all_near(b[1], { -1.5 - grow, -2 - grow, -2.5 - grow }) and all_near(b[2], { 1.5 + grow, 2 + grow, 2.5 + grow }),
      "bounds grown by a thousandth of the extent")
    t.eq(#faces:search({ { 1.4, 1.9, 2.4 }, { 1.6, 2.1, 2.6 } }), 3, "three faces at a corner")
    local shot = faces:ray({ 10, 0, 0 }, { -1, 0, 0 })
    t.eq(#shot, 2)
    t.near(shot[1][2], 8.5 - grow, 1e-9)
    t.near(shot[2][2], 11.5 - grow, 1e-9)
    -- The +x face is the one the ray met first: a face call by that index agrees.
    local frame = cuboid:face_frame(shot[1][1])
    t.ok(all_near({ frame[10], frame[11], frame[12] }, { 1, 0, 0 }), "the +x face first")
    -- The tree is its own: it outlives the solid.
    cuboid:close()
    t.eq(faces:count(), 6)
    refused(function() cuboid:face_tree() end, "^solid: closed$")
    faces:close()
  end)

  -- ---- health and healing (Python's test_health_* / test_healed_* and its two decoder tests)
  do
    local function rel(actual, expected, r, message)
      t.ok(math.abs(actual - expected) <= r * math.abs(expected),
        ("%sexpected %.17g (rel %g), got %.17g"):format(message and (message .. ": ") or "", expected, r, actual))
    end
    local function row_of(e)
      return ("%s,%s,%s,%s,%s,%s,%g,%g"):format(e.trim, tostring(e.edge), e.face, e.wire, tostring(e.partner),
        e.shared_ends, e.length, e.gap)
    end

    t.test("health of a closed cuboid has nothing free and cracks only on request", function()
      local box = bs.Solid.cuboid(10, 10, 10)
      local report = box:health()
      t.eq(getmetatable(report), bs.HealthReport)
      t.eq(#report.free_edges, 0)
      t.eq(#report.wires, 0)
      t.eq(#report.small, 0)
      t.eq(report.cracks, nil)
      rel(report.extent, 10 * math.sqrt(3), 1e-12, "extent")
      rel(report.rounding, 1e-7 * report.extent, 1e-12, "rounding")
      rel(report.tolerance, 1e-4 * report.extent, 1e-12, "tolerance")
      t.eq(report.loose_edges, 0)
      t.eq(report.worst_loose, 0)
      t.eq(report.sew_pairs, 0)
      t.eq(report.sew_refused, 0)
      t.eq(report.sew_worst_gap, 0)
      local cracks = box:health(nil, true).cracks
      t.eq(getmetatable(cracks), bs.Cracks)
      t.eq(cracks.watertight, true)
      t.eq(cracks.open, 0)
      t.eq(cracks.folded, 0)
      t.eq(cracks.crossings, 0)
      t.eq(#cracks.edges, 0)
      t.eq(box:health(0.5).tolerance, 0.5)
      t.eq(box:health(-1).tolerance, report.tolerance)
    end)

    t.test("health of a cuboid without a face is one open rim of four edges", function()
      local hole = bs.Solid.cuboid(10, 10, 10):drop_faces({ 0 })
      local report = hole:health()
      t.eq(#report.free_edges, 4)
      t.eq(#report.wires, 1)
      local wire = report.wires[1]
      t.eq(getmetatable(wire), bs.FreeWire)
      t.eq(wire.first, 0)
      t.eq(wire.count, 4)
      t.eq(wire.closed, true)
      t.near(wire.length, 40, 1e-9)
      -- (trim, edge, face, partner): the partner a row of this list, never a face or edge id
      local expected = { { 4, 3, 1, 2 }, { 16, 2, 4, 3 }, { 11, 1, 2, 0 }, { 15, 0, 3, 1 } }
      for i, e in ipairs(report.free_edges) do
        t.eq(getmetatable(e), bs.FreeEdge)
        t.eq(("%s %s %s %s"):format(e.trim, e.edge, e.face, e.partner), table.concat(expected[i], " "), "row " .. i)
        t.eq(e.wire, 0)
        t.eq(e.shared_ends, 0)
        t.near(e.length, 10, 1e-9)
        t.near(e.gap, 10, 1e-9)
        t.eq(report.free_edges[e.partner + 1].partner, i - 1, "partners pair up")
      end
      t.near(report.worst_gap, 10, 1e-9)
      local rows = report:wire_edges(0)
      t.eq(#rows, 4)
      for i = 1, 4 do t.eq(rows[i], report.free_edges[i]) end
      t.eq(report.sew_pairs, 0)
      t.eq(report.sew_refused, 0)
      t.eq(report.sew_worst_gap, 0)
      local cracks = hole:health(nil, true).cracks
      t.ok(cracks ~= nil and not cracks.watertight)
      t.eq(cracks.open + cracks.folded + cracks.crossings + #cracks.edges, 0)
    end)

    t.test("health lists a thin plate's small features by kind, index and size", function()
      local report = bs.Solid.cuboid(10, 10, 0.001):health(0.01)
      local got = {}
      for i, s in ipairs(report.small) do
        t.eq(getmetatable(s), bs.SmallFeature)
        got[i] = s.kind .. " " .. s.index
      end
      t.eq(table.concat(got, ", "), "short_edge 8, short_edge 9, short_edge 10, short_edge 11, "
        .. "sliver_face 2, sliver_face 3, sliver_face 4, sliver_face 5")
      for i = 1, 4 do t.near(report.small[i].size, 0.001, 1e-9) end
      for i = 5, 8 do rel(report.small[i].size, 0.0009999, 1e-3, "sliver width") end
    end)

    t.test("health reports a tiny body and its tiny faces", function()
      local report = bs.Solid.cuboid(0.0005, 0.0005, 0.0005):health(0.01)
      local kinds = {}
      for _, s in ipairs(report.small) do
        kinds[s.kind] = kinds[s.kind] or {}
        table.insert(kinds[s.kind], s)
      end
      t.eq(#kinds.short_edge, 12)
      t.eq(#kinds.tiny_face, 6)
      t.eq(#kinds.tiny_body, 1)
      t.eq(#report.small, 19)
      for i, s in ipairs(kinds.tiny_face) do
        t.eq(s.index, i - 1)
        t.near(s.size, 2.5e-7, 1e-12)
      end
      t.eq(kinds.tiny_body[1].index, 0)
      rel(kinds.tiny_body[1].size, 0.0005 * math.sqrt(3), 1e-9, "tiny body")
    end)

    t.test("healed cuboid heals to itself as a new solid", function()
      local box = bs.Solid.cuboid(10, 10, 10)
      local healed, report = box:heal()
      t.eq(getmetatable(healed), bs.Solid)
      t.eq(getmetatable(report), bs.HealReport)
      t.ok(healed:_h() ~= box:_h(), "a new solid")
      t.eq(#report.fixes, 0)
      t.eq(#report.refused, 0)
      t.eq(report.guarded, false)
      t.eq(("%d %d %d %d"):format(report.small_before, report.small_after, report.free_before, report.free_after), "0 0 0 0")
      t.eq(report.closed_before, true)
      t.eq(report.closed_after, true)
      t.eq(report.nonmanifold_before, 0)
      t.eq(report.nonmanifold_after, 0)
      rel(report.tolerance, box:health().tolerance, 1e-12, "tolerance")
      t.eq(report.moved, 0)
      t.eq(healed.face_count, 6)
      t.near(healed:mass().volume, 1000, 1e-6)
      local _, half = box:heal(0.5)
      t.eq(half.tolerance, 0.5)
      for e = 0, 11 do t.eq(healed:edge_tolerance(e), 0, "edge " .. e) end
      t.eq(healed:edge_tolerance(0xFFFFFFF0), nil)
      refused(function() healed:edge_tolerance(-1) end, "^edge_tolerance: ")
      refused(function() healed:edge_tolerance(1.5) end, "^edge_tolerance: ")
    end)

    t.test("healed with every kind off refuses each small feature as toggled", function()
      local plate = bs.Solid.cuboid(10, 10, 0.001)
      local _, report = plate:heal(0.01, false, false, false)
      t.eq(#report.fixes, 0)
      t.eq(report.small_before, 8)
      t.eq(report.small_after, 8)
      local got = {}
      for i, r in ipairs(report.refused) do
        t.eq(getmetatable(r), bs.HealRefusal)
        got[i] = ("%s %d %s %g"):format(r.kind, r.index, r.why, r.figure)
      end
      t.eq(table.concat(got, ", "), "short_edge 8 toggled 0, short_edge 9 toggled 0, short_edge 10 toggled 0, "
        .. "short_edge 11 toggled 0, sliver_face 2 toggled 0, sliver_face 3 toggled 0, sliver_face 4 toggled 0, "
        .. "sliver_face 5 toggled 0")
      -- one kind off at a time: only that kind's features are toggled
      for _, off in ipairs({ { false, true, true, "short_edge" }, { true, false, true, "sliver_face" } }) do
        local _, one = plate:heal(0.01, off[1], off[2], off[3])
        local toggled = 0
        for _, r in ipairs(one.refused) do
          if r.why == "toggled" then
            t.eq(r.kind, off[4])
            toggled = toggled + 1
          end
        end
        t.eq(toggled, 4, off[4] .. " toggled")
      end
      local _, on = plate:heal(0.01)
      t.eq(on.small_before, 8)
      for _, r in ipairs(on.refused) do
        t.ok(r.why ~= "toggled")
        if on.guarded then t.eq(r.why, "body_guard") end
      end
    end)

    t.test("healed drops a sheet's pinhole unless holes is switched off", function()
      -- a 0.002-wide hole in a flat sheet: an inner loop whose edges are all free, below 0.01
      local sheet = bs.Solid.face(bs.Profile.rect(10, 10):with_hole(bs.Profile.circle(0.002)), XY)
      local holes = {}
      for _, s in ipairs(sheet:health(0.01).small) do
        if s.kind == "small_hole" then holes[#holes + 1] = s.index end
      end
      t.eq(table.concat(holes, " "), "1")
      local _, on = sheet:heal(0.01)
      t.eq(#on.fixes, 1)
      t.eq(on.fixes[1].kind .. " " .. on.fixes[1].index, "small_hole 1")
      t.eq(#on.refused, 0)
      t.eq(on.small_after, 0)
      local _, off = sheet:heal(0.01, true, true, false)
      t.eq(#off.fixes, 0)
      local got = {}
      for _, x in ipairs(off.refused) do
        if x.why == "toggled" then got[#got + 1] = x.kind .. " " .. x.index end
      end
      t.eq(table.concat(got, ", "), "small_hole 1")
    end)

    t.test("health, healed and edge_tolerance of a closed solid raise", function()
      local box = bs.Solid.cuboid(1, 1, 1)
      box:close()
      refused(function() box:health() end, "closed")
      refused(function() box:heal() end, "closed")
      refused(function() box:edge_tolerance(0) end, "closed")
    end)

    t.test("the health decoder reads every column of distinct rows", function()
      local none = 0xFFFFFFFF
      local counts = { 2, 1, 1, 2, 1, 0, 0, 1, 0, 3, 4, 5, 1, 0, 11, 12, 13, 2 }
      local sizes = { 0.5, 0.25, 9.0, 7.5, 6.5, 5.5, 4.5, 3.5 }
      local r = bs._health_report(counts, sizes, { 10, 20, 30, 40, 1, 2, 11, none, 31, 41, none, 0 },
        { 1.5, 2.5, 3.5, math.huge }, { 0, 2, 1 }, { 8.5, 2.5 }, { 1, 77, 4, 99 }, { 0.125, 0.0625 }, { 5, 6 })
      t.eq(("%g %g %g %g"):format(r.tolerance, r.rounding, r.extent, r.worst_gap), "0.5 0.25 9 7.5")
      t.eq(("%d %g %d %d %g"):format(r.loose_edges, r.worst_loose, r.sew_pairs, r.sew_refused, r.sew_worst_gap),
        "3 6.5 4 5 5.5")
      t.eq(#r.free_edges, 2)
      t.eq(row_of(r.free_edges[1]), "10,20,30,40,1,2,1.5,2.5")
      t.eq(row_of(r.free_edges[2]), "11,nil,31,41,nil,0,3.5,inf")
      t.eq(#r.wires, 1)
      local w = r.wires[1]
      t.eq(("%d %d %s %g %g"):format(w.first, w.count, tostring(w.closed), w.length, w.widest_gap), "0 2 true 8.5 2.5")
      t.eq(#r.small, 2)
      t.eq(("%s %d %g"):format(r.small[1].kind, r.small[1].index, r.small[1].size), "collapsed_edge 77 0.125")
      t.eq(("%s %d %g"):format(r.small[2].kind, r.small[2].index, r.small[2].size), "tiny_body 99 0.0625")
      local c = r.cracks
      t.eq(("%s %d %d %d %s"):format(tostring(c.watertight), c.open, c.folded, c.crossings, table.concat(c.edges, " ")),
        "false 11 12 13 5 6")
      -- counts[12] 0: not meshed, so no cracks however the other counts read
      counts[13] = 0
      local unmeshed = bs._health_report(counts, sizes, {}, {}, {}, {}, { 5, 1 }, { 1 }, {})
      t.eq(unmeshed.cracks, nil)
      t.eq(unmeshed.small[1].kind, "small_hole")
    end)

    t.test("the heal decoder reads every column of distinct rows", function()
      local r = bs._heal_report({ 2, 3, 1, 9, 8, 7, 6, 1, 0, 5, 4 }, { 0.5, 0.25 }, { 5, 11, 0, 12 },
        { 1.5, 0.125, 2.5, 0.0625 }, { 3, 21, 9, 4, 22, 3, 2, 23, 10 }, { 0.0, 7.5, 0.0 })
      t.eq(("%g %g %s"):format(r.tolerance, r.moved, tostring(r.guarded)), "0.5 0.25 true")
      t.eq(("%d %d %d %d"):format(r.small_before, r.small_after, r.free_before, r.free_after), "9 8 7 6")
      t.eq(("%s %s %d %d"):format(tostring(r.closed_before), tostring(r.closed_after), r.nonmanifold_before,
        r.nonmanifold_after), "true false 5 4")
      local fixes = {}
      for i, f in ipairs(r.fixes) do
        t.eq(getmetatable(f), bs.HealFix)
        fixes[i] = ("%s %d %g %g"):format(f.kind, f.index, f.size, f.moved)
      end
      t.eq(table.concat(fixes, ", "), "small_hole 11 1.5 0.125, short_edge 12 2.5 0.0625")
      local refusals = {}
      for i, x in ipairs(r.refused) do refusals[i] = ("%s %d %s %g"):format(x.kind, x.index, x.why, x.figure) end
      t.eq(table.concat(refusals, ", "), "tiny_face 21 toggled 0, tiny_body 22 chain 7.5, sliver_face 23 unsupported 0")
      local whys = {}
      for why = 0, 10 do
        local one = bs._heal_report({ 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0 }, {}, {}, { 0, 0, why }, { 0 })
        whys[#whys + 1] = one.refused[1].why
      end
      t.eq(table.concat(whys, " "), "would_empty_loop closed seam chain neighbours_part uneven non_manifold "
        .. "has_holes body_guard toggled unsupported")
    end)

    -- ---- recognition (Python's test_recognize_* and its decoder test)

    t.test("recognize takes a NURBS cylinder back to planes and a cylinder", function()
      local made = bs.Solid.cylinder(2, 5)
      local nurbs = made:convert_to_nurbs("all")
      local back, report = nurbs:recognize()
      t.eq(getmetatable(back), bs.Solid)
      t.eq(getmetatable(report), bs.RecognizeReport)
      t.ok(back ~= nurbs and back:_h() ~= nurbs:_h(), "a new solid")
      t.eq(back.face_count, 3)
      local kinds, faces = {}, {}
      for i, f in ipairs(report.faces) do
        t.eq(getmetatable(f), bs.RecognizedFace)
        kinds[i], faces[i] = f.kind, f.face
      end
      table.sort(kinds)
      table.sort(faces)
      t.eq(table.concat(kinds, " "), "cylinder plane plane")
      t.eq(table.concat(faces, " "), "0 1 2")
      t.eq(#report.refused, 0)
      t.eq(report.edges_left, 0)
      local circles = 0
      for _, e in ipairs(report.edges) do
        t.eq(getmetatable(e), bs.RecognizedEdge)
        t.ok(e.kind == "line" or e.kind == "circle", "edge " .. e.edge .. " is " .. e.kind)
        if e.kind == "circle" then circles = circles + 1 end
      end
      t.ok(circles >= 2, "at least two circles, got " .. circles)
      t.ok(report.tolerance > 0, "a tolerance")
      t.ok(report.worst_face <= report.tolerance and report.worst_edge <= report.tolerance, "worst within it")
      rel(back:mass().volume, made:mass().volume, 1e-6, "volume")
      local _, half = nurbs:recognize(0.5)
      t.eq(half.tolerance, 0.5)
      -- A body already analytic comes back as it was, nothing taken.
      local _, plain = made:recognize()
      t.eq(#plain.faces, 0)
      t.eq(#plain.refused, 0)
    end)

    t.test("the recognize decoder reads every column of distinct rows", function()
      -- counts 10 (faces per kind, faces left, edges per kind, edges left), sizes 3
      -- (tolerance, worst face, worst edge), each row two items and one size. Every figure
      -- different, so a swapped column cannot read back.
      local r = bs._recognize_report({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 11 }, { 0.5, 0.25, 0.125 },
        { 10, 4, 12, 0 }, { 1.5, 2.5 }, { 20, 0, 21, 3 }, { 7.5, 0 / 0 },
        { 30, 2, 31, 1, 32, 0 }, { 0.75, 0.0625, 0.03125 })
      t.eq(("%g %g %g %d"):format(r.tolerance, r.worst_face, r.worst_edge, r.edges_left), "0.5 0.25 0.125 11")
      local faces = {}
      for i, f in ipairs(r.faces) do faces[i] = ("%d %s %g"):format(f.face, f.kind, f.deviation) end
      t.eq(table.concat(faces, ", "), "10 torus 1.5, 12 plane 2.5")
      local refused = {}
      for i, x in ipairs(r.refused) do
        t.eq(getmetatable(x), bs.RecognizeRefusal)
        refused[i] = ("%d %s %s"):format(x.face, x.why, tostring(x.closest))
      end
      t.eq(table.concat(refused, ", "), "20 no_kind 7.5, 21 too_few_samples nil")
      local edges = {}
      for i, e in ipairs(r.edges) do edges[i] = ("%d %s %g"):format(e.edge, e.kind, e.deviation) end
      t.eq(table.concat(edges, ", "), "30 ellipse 0.75, 31 circle 0.0625, 32 line 0.03125")
      local kinds = {}
      for kind = 0, 4 do
        kinds[#kinds + 1] = bs._recognize_report({ 1, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0 },
          { 0, kind }, { 0 }, {}, {}, {}, {}).faces[1].kind
      end
      t.eq(table.concat(kinds, " "), "plane cylinder cone sphere torus")
      local whys = {}
      for why = 0, 3 do
        whys[#whys + 1] = bs._recognize_report({ 0, 0, 0, 0, 0, 1, 0, 0, 0, 0 }, { 0, 0, 0 }, {}, {},
          { 0, why }, { 0 }, {}, {}).refused[1].why
      end
      t.eq(table.concat(whys, " "), "no_kind mixed_normals parameter_trims too_few_samples")
    end)
  end

  -- ---- value geometry (plan B3): Interval, the frame verbs, the feet and the nine values ----------
  --
  -- Python's TestInterval, TestFrameVerbs, TestCurveValues, TestSurfaceValues and TestCuboidValue,
  -- figure for figure. The Rhino records are the file B1's crates/cadaclysm/tests/rhino_values.rs
  -- reads, found from this file's own path: in a checkout a missing file fails; the SDK ships this
  -- folder without it, so there the record tests say "skipped:" and the rest still run.
  do
    local V_XY = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
    --- Right-handed and exact: x = world y, y = world z, z = world x, off the origin.
    local YZX = { 1, 2, 3, 0, 1, 0, 0, 0, 1, 1, 0, 0 }
    local EXACT, NURBS_FOOT = 1e-12, 1e-7

    -- The records file and whether this copy is the repository's (its crates/cadaclysm/Cargo.toml
    -- beside the resolved root), from this test file's own path, never the working directory.
    local function vectors_path()
      local source = debug.getinfo(1, "S").source
      local file = (source:sub(1, 1) == "@" and source:sub(2) or "blacksmith_test.lua"):gsub("\\", "/")
      local dir = file:match("^(.*)/[^/]*$") or "."
      local root = dir .. "/../../../../.."   -- test, luajit, examples, cadaclysm-capi, crates
      local cargo = io.open(root .. "/crates/cadaclysm/Cargo.toml", "rb")
      if cargo then cargo:close() end
      return root .. "/crates/cadaclysm/tests/fixtures/rhino/value_vectors.txt", cargo ~= nil
    end

    local records
    -- The records by (case, what), or nil (and a "skipped:" line) in an SDK layout without them.
    local function vectors(test)
      if records == nil then
        local path, in_repo = vectors_path()
        local f = io.open(path, "rb")
        if not f then
          if in_repo then error("the Rhino records are missing from the checkout: " .. path, 2) end
          records = false
        else
          local text = f:read("*a")
          f:close()
          records = {}
          for line in (text .. "\n"):gmatch("([^\n]*)\n") do
            line = line:gsub("\r", ""):match("^%s*(.-)%s*$")
            assert(not line:find("ERROR", 1, true), line)
            if line ~= "" and line:sub(1, 1) ~= "#" then
              local words = {}
              for w in line:gmatch("%S+") do words[#words + 1] = w end
              local key = words[1] .. " " .. words[2]
              assert(records[key] == nil, "a record twice: " .. key)
              records[key] = { unpack(words, 3) }
            end
          end
        end
      end
      if not records then
        print("skipped: " .. test .. ": no value_vectors.txt beside this copy (an SDK layout)")
        return nil
      end
      return records
    end

    local function words(r, case, what)
      local w = r[case .. " " .. what]
      if not w then error("no record " .. case .. " " .. what, 2) end
      return w
    end

    local function nums(r, case, what)
      local out = {}
      for i, w in ipairs(words(r, case, what)) do out[i] = assert(tonumber(w), w) end
      return out
    end

    local function sub(a, i, j)
      local out = {}
      for k = i, j do out[#out + 1] = a[k] end
      return out
    end

    local function close(got, want, tol, label)
      if #got ~= #want then error(("%s: %d numbers, want %d"):format(label, #got, #want), 2) end
      for i = 1, #want do
        if not (math.abs(got[i] - want[i]) <= tol) then
          error(("%s: got {%s}, want {%s}"):format(label, table.concat(got, ", "), table.concat(want, ", ")), 2)
        end
      end
    end

    local function dist(a, b)
      return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
    end

    local function queries(r, shape)
      local out = {}
      for i = 0, 11 do
        local case = ("%s_%02d"):format(shape, i)
        out[#out + 1] = { case, nums(r, case, "query") }
      end
      return out
    end

    -- A foot Rhino found by iteration on a NURBS form: the distance to 1e-12, never beaten by
    -- Rhino's, the point to 1e-7 -- as B1's `nurbs_foot`.
    local function nurbs_foot(label, q, ours, rhino)
      local d, dr = dist(q, ours), dist(q, rhino)
      t.ok(d <= dr + EXACT and math.abs(d - dr) <= EXACT, ("%s: %.17g vs %.17g"):format(label, d, dr))
      close(ours, rhino, NURBS_FOOT, label)
    end

    -- Raised with exactly the library's (or the wrapper's) sentence.
    local function refused(fn, text)
      local e = t.raises(fn)
      t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
      t.eq(tostring(e), text)
    end

    local function is(v, cls) return type(v) == "table" and getmetatable(v) == cls end

    -- ---- Interval ----

    t.test("an Interval's measures keep the orientation", function()
      local I = bs.Interval
      local up, down = I(2, 6), I(6, 2)
      t.eq(up.length, 4.0)
      t.eq(down.length, -4.0)
      t.eq(up.mid, 4.0)
      t.eq(down.mid, 4.0)
      t.ok(up.min == 2 and up.max == 6 and down.min == 2 and down.max == 6)
      t.ok(up.is_increasing and not down.is_increasing and not I(3, 3).is_increasing)
      t.ok(I(3, 3).is_singleton and not up.is_singleton)
      t.ok(up:swap() == down and down:swap() == up)
      t.ok(down[1] == 6 and down[2] == 2 and down.t0 == 6 and down.t1 == 2)
      t.ok(same(down:values(), { 6, 2 }))
    end)

    t.test("an Interval's set operations answer increasing, and touching is a singleton", function()
      local i = bs.Interval
      local up, down = i(2, 6), i(6, 2)
      t.ok(up:grown(9) == i(2, 9) and down:grown(-1) == i(-1, 6) and down:grown(3) == up)
      t.ok(up:union(i(8, 7)) == i(2, 8) and down:union({ 1, 3 }) == i(1, 6))
      t.ok(down:intersect(i(9, 4)) == i(4, 6) and up:intersect(i(3, 5)) == i(3, 5))
      t.ok(up:intersect(i(7, 9)) == nil and down:intersect(i(1, 1.5)) == nil)
      t.ok(i(0, 1):intersect(i(1, 2)) == i(1, 1) and i(2, 1):intersect(i(0, 1)) == i(1, 1), "touching")
      for _, x in ipairs({ up, down }) do
        t.ok(x:contains(2) and x:contains(6) and x:contains(4.5))
        t.ok(not x:contains(1.999) and not x:contains(6.001))
      end
    end)

    t.test("an Interval's parameters round-trip", function()
      local i = bs.Interval
      t.eq(i(2, 6):parameter_at(0.25), 3.0)
      t.eq(i(6, 2):parameter_at(0.25), 5.0)
      for _, x in ipairs({ i(2, 6), i(6, 2), i(-1.5, 0.7) }) do
        for _, s in ipairs({ -0.5, 0.0, 0.3, 1.0, 2.0 }) do
          t.near(x:normalized_parameter_at(x:parameter_at(s)), s, 1e-15)
        end
      end
      t.eq(i(3, 3):normalized_parameter_at(3), nil)
    end)

    t.test("an Interval is a frozen value", function()
      local a = bs.Interval(1, 2)
      t.ok(a == bs.Interval(1.0, 2.0) and a ~= bs.Interval(2, 1))
      t.ok(a ~= { 1.0, 2.0 }, "not equal to a plain pair")
      t.eq(tostring(a), "Interval(1, 2)")
      t.raises(function() a.t0 = 5 end, "Interval is immutable: cannot set t0")
      t.raises(function() a.extra = 5 end, "Interval is immutable: cannot set extra")
      refused(function() bs.Interval(0 / 0, 1) end, "Interval: not finite")
      refused(function() bs.Interval(1, math.huge) end, "Interval: not finite")
      refused(function() bs.Interval.of({ 1, 2, 3 }) end, "Interval: an interval is 2 numbers, got 3")
      t.eq(bs.Interval.of(a), a)
      t.ok(bs.Interval.of({ 3, 4 }) == bs.Interval(3, 4))
    end)

    t.test("an Interval matches Rhino", function()
      local r = vectors("an Interval matches Rhino")
      if not r then return end
      for _, name in ipairs({ "apart", "dec_dec", "inc_dec", "inc_inc", "touch" }) do
        local case = "interval_" .. name
        local args = nums(r, case, "args")
        local a, b = bs.Interval(args[1], args[2]), bs.Interval(args[3], args[4])
        t.ok(same(a:union(b):values(), nums(r, case, "union")), case)
        local got = a:intersect(b)
        if words(r, case, "intersection")[1] == "none" then
          t.eq(got, nil, case)
        else
          t.ok(got ~= nil and same(got:values(), nums(r, case, "intersection")), case)
        end
      end
      for _, name in ipairs({ "inc_inside", "inc_out", "dec_low", "dec_inside" }) do
        local args = nums(r, "grow_" .. name, "args")
        t.ok(same(bs.Interval(args[1], args[2]):grown(args[3]):values(), nums(r, "grow_" .. name, "grown")), name)
      end
      for _, name in ipairs({ "inc", "dec" }) do
        for k = 0, 3 do
          local case = ("param_%s_%d"):format(name, k)
          local args = nums(r, case, "args")
          local x, s = bs.Interval(args[1], args[2]), args[3]
          close({ x:parameter_at(s) }, nums(r, case, "parameter_at"), EXACT, case)
          close({ x:normalized_parameter_at(2.5 + s) }, nums(r, case, "normalized_at"), EXACT, case)
        end
      end
    end)

    -- ---- the frame verbs ----

    t.test("the plane verbs match Rhino", function()
      local r = vectors("the plane verbs match Rhino")
      if not r then return end
      local p = bs.Frame.of(nums(r, "plane", "frame"))
      t.ok(is(p:flip(), bs.Frame))
      close(p:flip():values(), nums(r, "plane", "flip"), EXACT, "flip")
      close(p:rotate(0.6, { 1, -1, 0.5 }):values(), nums(r, "plane", "rotate"), EXACT, "rotate")
      for _, cq in ipairs(queries(r, "plane")) do
        local case, q = cq[1], cq[2]
        close(p:to_local(q), nums(r, case, "remap"), EXACT, case)
        close(p:closest_point(q), nums(r, case, "closest"), EXACT, case)
        close({ p:distance_to(q) }, nums(r, case, "distance"), EXACT, case)
      end
    end)

    t.test("Frame.fit matches Rhino and refuses in the library's words", function()
      refused(function() bs.Frame.fit({ { 0, 0, 0 }, { 1, 0, 0 } }) end, "frame_fit: needs three points")
      refused(function() bs.Frame.fit({ { 0, 0, 0 }, { 1, 1, 1 }, { 2, 2, 2 } }) end, "frame_fit: the points lie on one line")
      local r = vectors("Frame.fit matches Rhino")
      if not r then return end
      local flat = nums(r, "fit", "points")
      local pts = {}
      for k = 1, #flat, 3 do pts[#pts + 1] = { flat[k], flat[k + 1], flat[k + 2] } end
      local got, deviation = bs.Frame.fit(pts)
      t.ok(is(got, bs.Frame))
      local want = bs.Frame.of(nums(r, "fit", "frame"))
      local gz, wz = got.z, want.z
      local sign = (gz[1] * wz[1] + gz[2] * wz[2] + gz[3] * wz[3]) < 0 and -1.0 or 1.0
      close({ sign * gz[1], sign * gz[2], sign * gz[3] }, wz, EXACT, "normal")
      close({ want:distance_to(got.origin), got:distance_to(want.origin) }, { 0, 0 }, EXACT, "origins")
      close({ deviation }, nums(r, "fit", "deviation"), EXACT, "deviation")
      refused(function() bs.Frame.fit({ pts[1], pts[2] }) end, "frame_fit: needs three points")
    end)

    -- ---- curves ----

    t.test("a bad curve value is refused by value_check", function()
      refused(function() bs.Circle(V_XY, 0) end, "value_check: the radius must be positive")
      refused(function() bs.Line({ 1, 1, 1 }, { 1, 1, 1 }) end, "value_check: the line has no length")
      refused(function() bs.Arc(V_XY, 1, { 0, 7 }) end, "value_check: the angle must increase by at most a full turn")
      refused(function() bs.Arc(V_XY, 1, bs.Interval(1, 0)) end,
        "value_check: the angle must increase by at most a full turn")
      refused(function() bs.Ellipse(V_XY, 3, -1) end, "value_check: the second radius must be positive")
      refused(function() bs.Circle({ 0, 0, 0, 1, 1e-3, 0, 0, 1, 0, 0, 0, 1 }, 1) end,
        "value_check: the frame is not right-handed and orthonormal")
      -- A wrong count is refused before the call, in the library's sentence (value_size).
      refused(function() bs.Circle.from_array(sub(V_XY, 1, 12)) end, "value_check: a circle is 13 numbers, got 12")
      t.ok(bs.Circle.from_array({ 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 2 }) == bs.Circle(V_XY, 2))
      -- 1e-7 off square is squared up, not refused.
      local near = bs.Circle({ 0, 0, 0, 1, 1e-7, 0, 0, 1, 0, 0, 0, 1 }, 1)
      local x, y = near.frame.x, near.frame.y
      t.ok(math.abs(x[1] * y[1] + x[2] * y[2] + x[3] * y[3]) < 1e-15 and x[2] ~= 0)
    end)

    t.test("each curve call answers B1's figures", function()
      local unit = bs.Circle(V_XY, 1)
      near3(unit:point_at(pi / 2), { 0, 1, 0 }, 1e-15, "point_at")
      near3(unit:tangent_at(0), { 0, 1, 0 }, 1e-15, "tangent_at")
      local line = bs.Line({ 0, 0, 0 }, { 1, 2, 3 })
      t.ok(same(line:point_at(0.5), { 0.5, 1.0, 1.5 }))
      t.eq(line:length(), math.sqrt(14))
      t.ok(same(line.start, { 0, 0, 0 }) and same(line.end_, { 1, 2, 3 }) and same(line["end"], { 1, 2, 3 }))
      near3(line:tangent_at(0), { 1 / math.sqrt(14), 2 / math.sqrt(14), 3 / math.sqrt(14) }, 1e-15, "line tangent")
      local quarter = bs.Arc(V_XY, 2, { 0, pi / 2 })
      t.eq(quarter:length(), pi)
      t.ok(quarter.angle == bs.Interval(0, pi / 2))
      near3(quarter.start, { 2, 0, 0 }, 1e-15, "start")
      near3(quarter.end_, { 0, 2, 0 }, 1e-15, "end")
      near3(quarter.mid, { math.sqrt(2), math.sqrt(2), 0 }, 1e-15, "mid")
      -- On the axis the foot is a pick: t = 0, not unique.
      t.ok(unit:closest_point({ 2, 0, 5 }) == bs.CurveFoot(0.0, { 1.0, 0.0, 0.0 }, true), "off the axis")
      local pick = unit:closest_point({ 0, 0, 5 })
      t.ok(is(pick, bs.CurveFoot))
      t.ok(pick == bs.CurveFoot(0.0, { 1.0, 0.0, 0.0 }, false), "on the axis: " .. tostring(pick))
      t.near(unit:distance_to({ 2, 0, 5 }), math.sqrt(26), 1e-12)
      local lo, hi = bs.Line({ 1, 5, 0 }, { 0, 2, 3 }):bounds()
      t.ok(same(lo, { 0, 2, 0 }) and same(hi, { 1, 5, 3 }), "line bounds")
      t.near(bs.Ellipse(V_XY, 3, 1):length(), 13.364893220555258, 13.364893220555258 * 1e-12)
      refused(function() bs.Line({ 0, 0 }, { 1, 1, 1 }) end, "Line: a point is 3 numbers, got 2")
    end)

    t.test("curve constructors and transforms", function()
      local a, b, c = { 1, 0, 0 }, { 0, 1, 0 }, { -1, 0, 0 }
      local circle = bs.Circle.through(a, b, c)
      t.ok(is(circle, bs.Circle))
      local want = sub(V_XY, 1, 12)
      want[13] = 1
      near3(circle:values(), want, 1e-15, "circle through")
      want[14], want[15] = 0, pi
      near3(bs.Arc.through(a, b, c):values(), want, 1e-15, "arc through")
      local arc = bs.Arc.from_start_tangent_end(a, { 0, 1, 0 }, c)
      t.ok(is(arc, bs.Arc))
      near3(arc:values(), want, 1e-15, "arc from start, tangent, end")
      refused(function() bs.Circle.through(a, a, c) end, "circle_through: the points are coincident or collinear")
      refused(function() bs.Arc.from_start_tangent_end(a, { 0, 0, 0 }, c) end,
        "arc_from_start_tangent_end: the tangent is zero or the end lies on the tangent line")
      t.ok(bs.Ellipse.from_circle(bs.Circle(V_XY, 2)) == bs.Ellipse(V_XY, 2, 2))
      t.ok(bs.Circle(V_XY, 1):transform(bs.Transform.scale({ 0, 0, 0 }, 2)) == bs.Circle(V_XY, 2))
      local stretch = bs.Transform.scale_xyz(bs.Frame.xy(), 1, 3, 1)
      refused(function() bs.Circle(V_XY, 1):transform(stretch) end,
        "value_transform: a circle takes only a similarity (use ellipse_from_circle)")
      local e = bs.Ellipse.from_circle(bs.Circle(V_XY, 1)):transform(stretch.rows)
      t.ok(is(e, bs.Ellipse))
      near3({ e.r1, e.r2 }, { 3, 1 }, 1e-15, "stretched radii")
      local moved = bs.Line({ 0, 0, 0 }, { 1, 0, 0 }):transform(bs.Transform.translation({ 0, 0, 2 }))
      t.ok(moved == bs.Line({ 0, 0, 2 }, { 1, 0, 2 }))
    end)

    t.test("values are immutable, compare by kind and array, and index as their array", function()
      local c = bs.Circle(YZX, 2)
      local want = sub(YZX, 1, 12)
      want[13] = 2
      t.ok(same(c:values(), want) and c[13] == 2 and c.radius == 2.0 and c.frame == bs.Frame.of(YZX))
      t.eq(c.kind, "circle")
      t.ok(c == bs.Circle(bs.Frame.of(YZX), 2.0))
      t.ok(c ~= bs.Sphere(YZX, 2), "a circle is not the sphere of the same numbers")
      t.ok(bs.Sphere(YZX, 2) == bs.Sphere(YZX, 2))
      local s = tostring(c)
      t.ok(s:find("^Circle%(frame=Frame%(origin=%(1, 2, 3%)") and s:find("radius=2%)$"), s)
      t.raises(function() c.radius = 3 end, "Circle is immutable: cannot set radius")
      t.raises(function() c.extra = 3 end, "Circle is immutable: cannot set extra")
    end)

    t.test("lines, circles and arcs match Rhino", function()
      local r = vectors("lines, circles and arcs match Rhino")
      if not r then return end
      local ends = nums(r, "line", "ends")
      local line = bs.Line(sub(ends, 1, 3), sub(ends, 4, 6))
      close({ line:length() }, nums(r, "line", "length"), EXACT, "line length")
      close(line:tangent_at(0.5), nums(r, "line", "tangent"), EXACT, "line tangent")
      for k = 0, 4 do
        local n = nums(r, "line_at_" .. k, "point")
        close(line:point_at(n[1]), sub(n, 2, 4), EXACT, "line_at_" .. k)
      end
      for _, cq in ipairs(queries(r, "line")) do
        close(line:closest_point(cq[2]).point, nums(r, cq[1], "closest"), EXACT, cq[1])
      end

      local circle = bs.Circle(nums(r, "circle", "frame"), nums(r, "circle", "radius")[1])
      close({ circle:length() }, nums(r, "circle", "length"), EXACT, "circle length")
      for k = 0, 4 do
        local n = nums(r, "circle_at_" .. k, "point")
        close(circle:point_at(n[1]), sub(n, 2, 4), EXACT, "circle_at_" .. k)
        close(circle:tangent_at(n[1]), sub(n, 5, 7), EXACT, "circle_at_" .. k .. " tangent")
      end
      for _, cq in ipairs(queries(r, "circle")) do
        local case = cq[1]
        local want, foot = nums(r, case, "closest"), circle:closest_point(cq[2])
        t.ok(foot.unique, case)
        close({ foot.t }, { want[1] % (2 * pi) }, EXACT, case)
        close(foot.point, sub(want, 2, 4), EXACT, case)
      end

      local arc = bs.Arc(nums(r, "arc", "frame"), nums(r, "arc", "radius")[1], nums(r, "arc", "angle"))
      close({ arc:length() }, nums(r, "arc", "length"), EXACT, "arc length")
      for k = 0, 3 do
        local n = nums(r, "arc_at_" .. k, "point")
        close(arc:point_at(n[1]), sub(n, 2, 4), EXACT, "arc_at_" .. k)
        close(arc:tangent_at(n[1]), sub(n, 5, 7), EXACT, "arc_at_" .. k .. " tangent")
      end
      for _, cq in ipairs(queries(r, "arc")) do
        local case = cq[1]
        local want, foot = nums(r, case, "closest"), arc:closest_point(cq[2])
        close({ foot.t }, sub(want, 1, 1), EXACT, case)
        close(foot.point, sub(want, 2, 4), EXACT, case)
      end
    end)

    t.test("an edge's curve is its value", function()
      local function key(p)
        local parts = {}
        for i = 1, 3 do
          local s = ("%.9f"):format(p[i])
          if s:match("^%-0%.0+$") then s = s:sub(2) end
          parts[i] = s
        end
        return table.concat(parts, " ")
      end
      local rims = 0
      for _, rim in ipairs(bs.Solid.cylinder(5, 3).edge_rows) do
        if rim.kind == "circle" then
          rims = rims + 1
          local v = rim.curve.value
          t.ok(is(v, bs.Circle), "a rim is a Circle: " .. tostring(v))
          t.near(v.radius, 5, 1e-9)
          local z = v.frame.origin[3]
          t.ok(math.abs(z) < 1e-9 or math.abs(z - 3) < 1e-9, "a rim's height")
        end
      end
      t.eq(rims, 2)
      for _, e in ipairs(bs.Solid.cuboid(2, 4, 6).edge_rows) do
        local v = e.curve.value
        t.ok(is(v, bs.Line), "a box edge is a Line")
        local ends = {}
        for _, seg in ipairs(e.segments) do
          for _, p in ipairs(seg) do ends[key(p)] = true end
        end
        t.ok(ends[key(v.start)] and ends[key(v.end_)], "a line's ends are its edge's")
      end
      local cube = bs.Solid.cuboid(10, 10, 10)
      local upright = {}
      for _, e in ipairs(cube.edge_rows) do
        local d = e.direction
        if d and math.abs(math.abs(d[3]) - 1) < 1e-9 then upright[#upright + 1] = e end
      end
      local rounded = cube:fillet({ upright[1] }, 2.0)
      local arcs = {}
      for _, e in ipairs(rounded.edge_rows) do
        if e.kind == "circle" then arcs[#arcs + 1] = e end
      end
      t.eq(#arcs, 2)
      for _, e in ipairs(arcs) do
        local v = e.curve.value
        t.ok(is(v, bs.Arc), "a fillet's rim is an Arc: " .. tostring(v))
        t.near(v.radius, 2, 1e-9)
        t.near(v.angle.length, pi / 2, 1e-9)
        local vertices = { e.segments[1][1], e.segments[#e.segments][2] }
        local function on_a_vertex(p) return dist(p, vertices[1]) < 1e-9 or dist(p, vertices[2]) < 1e-9 end
        t.ok(on_a_vertex(v.start) and on_a_vertex(v.end_), "the arc ends on its edge's vertices")
      end
      local spline = bs.Solid.extrude(bs.Profile.spline({ { 0, 0 }, { 10, 0 }, { 10, 10 }, { 0, 10 } }, 3, nil, true),
        bs.Frame.xy(), 2)
      local nurbs = 0
      for _, e in ipairs(spline.edge_rows) do
        if e.kind == "nurbs" then
          nurbs = nurbs + 1
          t.eq(e.curve.value, nil)
        end
      end
      t.ok(nurbs > 0, "the spline has nurbs edges")
    end)

    -- ---- surfaces ----

    t.test("a bad surface value is refused by value_check", function()
      refused(function() bs.Cylinder(V_XY, 1, { 2, 1 }) end, "value_check: the height must increase")
      refused(function() bs.Torus(V_XY, 1, 1) end, "value_check: the minor radius must be less than the major")
      refused(function() bs.Cone(V_XY, 1, 0) end, "value_check: the height must be positive")
      refused(function() bs.Sphere(V_XY, 0 / 0) end, "value_check: not finite")
    end)

    t.test("each surface call answers B1's figures", function()
      local sphere = bs.Sphere(V_XY, 2)
      near3(sphere:point_at(0, pi / 2), { 0, 0, 2 }, 1e-15, "sphere point")
      local cyl = bs.Cylinder(V_XY, 1, { -1, 2 })
      t.ok(cyl.height == bs.Interval(-1, 2))
      near3(cyl:normal_at(pi / 2, 0), { 0, 1, 0 }, 1e-15, "cylinder normal")
      near3(bs.Torus(V_XY, 3, 1):point_at(0, 0), { 4, 0, 0 }, 1e-15, "torus point")
      local foot = sphere:closest_point({ 0, 0, 5 })
      t.ok(is(foot, bs.SurfaceFoot) and foot.unique)
      near3({ foot.u, foot.v, foot.point[1], foot.point[2], foot.point[3] }, { 0, pi / 2, 0, 0, 2 }, 1e-15, "foot")
      t.ok(not sphere:closest_point({ 0, 0, 0 }).unique, "the centre is a pick")
      t.near(sphere:distance_to({ 0, 0, 5 }), 3, 1e-12)
      local u, v = cyl:domain()
      t.ok(u == bs.Interval(0, 2 * pi) and v == bs.Interval(-1, 2), "cylinder domain")
      u, v = bs.Cone(V_XY, 1, 2):domain()
      t.ok(u == bs.Interval(0, 2 * pi) and v == bs.Interval(0, 2), "cone domain")
      t.ok(math.abs(sphere:volume() - 32 * pi / 3) < 1e-13 and math.abs(sphere:area() - 16 * pi) < 1e-13)
      t.ok(bs.Torus(V_XY, 3, 1):contains({ 3, 0, 0.5 }) and not sphere:contains({ 0, 0, 2.5 }))
      t.ok(sphere:contains({ 0, 0, 2.5 }, 0.5))
      refused(function() sphere:contains({ 0, 0, 0 }, -1) end,
        "solid_value_contains: the tolerance must be finite and not negative")
      local lo, hi = sphere:bounds()
      t.ok(same(lo, { -2, -2, -2 }) and same(hi, { 2, 2, 2 }), "sphere bounds")
      refused(function() sphere:transform(bs.Transform.scale_xyz(bs.Frame.xy(), 1, 3, 1)) end,
        "value_transform: a sphere takes only a similarity")
      t.ok(sphere:transform(bs.Transform.translation({ 1, 0, 0 })) == bs.Sphere(bs.Frame.xy({ 1, 0, 0 }), 2))
      local sheet = cyl:to_nurbs_sheet()
      t.ok(is(sheet, bs.Solid))
      t.eq(sheet.face_count, 1)
    end)

    t.test("each shape becomes a solid of its volume", function()
      for _, sv in ipairs({ { bs.Sphere(V_XY, 2), 32 * pi / 3 }, { bs.Cylinder(V_XY, 1, { -1, 2 }), 3 * pi },
        { bs.Cone(V_XY, 1, 2), 2 * pi / 3 }, { bs.Torus(V_XY, 3, 1), 6 * pi ^ 2 },
        { bs.Cuboid(YZX, { 0, 1 }, { 0, 2 }, { 0, 3 }), 6.0 } }) do
        local shape, volume = sv[1], sv[2]
        local solid = shape:to_solid()
        t.ok(is(solid, bs.Solid))
        t.near(solid:mass(1e-9).volume, volume, volume * 1e-6, tostring(shape))
        t.near(shape:volume(), volume, volume * 1e-12, tostring(shape))
      end
    end)

    t.test("spheres, tori, cylinders and cones match Rhino", function()
      local r = vectors("spheres, tori, cylinders and cones match Rhino")
      if not r then return end
      local sphere = bs.Sphere(nums(r, "sphere", "frame"), nums(r, "sphere", "radius")[1])
      for _, cq in ipairs(queries(r, "sphere")) do
        local case = cq[1]
        local want, foot = nums(r, case, "closest"), sphere:closest_point(cq[2])
        close({ foot.u, foot.v }, { want[1] % (2 * pi), want[2] }, EXACT, case)
        close(foot.point, sub(want, 3, 5), EXACT, case)
      end
      local radii = nums(r, "torus", "radii")
      local torus = bs.Torus(nums(r, "torus", "frame"), radii[1], radii[2])
      for _, cq in ipairs(queries(r, "torus")) do
        local foot = torus:closest_point(cq[2])
        t.ok(foot.unique, cq[1])
        nurbs_foot(cq[1], cq[2], foot.point, nums(r, cq[1], "closest"))
      end
      local cyl = bs.Cylinder(nums(r, "cylinder", "frame"), nums(r, "cylinder", "radius")[1],
        nums(r, "cylinder", "height"))
      for _, cq in ipairs(queries(r, "cylinder")) do
        nurbs_foot(cq[1], cq[2], cyl:closest_point(cq[2]).point, nums(r, cq[1], "closest"))
      end
      local size = nums(r, "cone", "size")
      local cone = bs.Cone(nums(r, "cone", "frame"), size[1], size[2])
      for _, cq in ipairs(queries(r, "cone")) do
        nurbs_foot(cq[1], cq[2], cone:closest_point(cq[2]).point, nums(r, cq[1], "closest"))
      end
    end)

    -- ---- the cuboid ----

    t.test("a cuboid's construction, bounds and around", function()
      local box = bs.Cuboid(YZX, { 0, 1 }, { 0, 2 }, bs.Interval(0, 3))
      t.ok(box.x == bs.Interval(0, 1) and box.y == bs.Interval(0, 2) and box.z == bs.Interval(0, 3))
      -- x along world y (0..1), y along world z (0..2), z along world x (0..3), from (1, 2, 3).
      local lo, hi = box:bounds()
      t.ok(same(lo, { 1, 2, 3 }) and same(hi, { 4, 3, 5 }), "tilted bounds")
      t.ok(bs.Cuboid.from_bounds({ 0, 0, 0 }, { 1, 2, 3 }) == bs.Cuboid(V_XY, { 0, 1 }, { 0, 2 }, { 0, 3 }))
      refused(function() bs.Cuboid.from_bounds({ 0, 0, 0 }, { 1, 0, 3 }) end,
        "cuboid_from_bounds: the bounds must increase along every axis")
      refused(function() bs.Cuboid(V_XY, { 0, 1 }, { 2, 2 }, { 0, 1 }) end, "value_check: the y range must increase")
      local pts = { { 0, 0, 0 }, { 1, 2, 3 }, { 0.5, -1, 0.25 } }
      t.ok(bs.Cuboid.around(bs.Frame.xy(), pts) == bs.Cuboid(V_XY, { 0, 1 }, { -1, 2 }, { 0, 3 }))
      refused(function() bs.Cuboid.around(V_XY, { { 0, 0, 0 }, { 1, 1, 0 } }) end,
        "cuboid_around: the points are flat along an axis of the frame")
      refused(function() bs.Cuboid.around(V_XY, {}) end, "cuboid_around: no points")
    end)

    t.test("each cuboid call answers B1's figures", function()
      local box = bs.Cuboid(V_XY, { 0, 1 }, { 0, 2 }, { 0, 3 })
      t.eq(box:area(), 22.0)
      t.eq(box:volume(), 6.0)
      t.ok(box:contains({ 0.5, 0.5, 0.5 }) and not box:contains({ 1.5, 0.5, 0.5 }, 0.4)
        and box:contains({ 1.5, 0.5, 0.5 }, 0.5))
      local tilted = bs.Cuboid(YZX, { 0, 1 }, { 0, 2 }, { 0, 3 })
      t.ok(same(tilted:closest_point({ 9, 9, 9 }), { 4, 3, 5 }))
      near3(tilted:point_at(0.5, 0.5, 0.5), { 2.5, 2.5, 4 }, 1e-15, "point_at")
      local corners = box:corners()
      t.eq(#corners, 8)
      t.ok(same(corners[1], { 0, 0, 0 }) and same(corners[3], { 1, 2, 0 }) and same(corners[7], { 1, 2, 3 }),
        "corners 0, 2 and 6")
      local moved = box:transform(bs.Transform.translation({ 0, 0, 1 }))
      t.ok(is(moved, bs.Cuboid))
      local lo, hi = moved:bounds()
      t.ok(same(lo, { 0, 0, 1 }) and same(hi, { 1, 2, 4 }), "moved bounds")
    end)

    t.test("boxes match Rhino", function()
      local r = vectors("boxes match Rhino")
      if not r then return end
      local ranges = nums(r, "box", "ranges")
      local box = bs.Cuboid(nums(r, "box", "frame"), sub(ranges, 1, 2), sub(ranges, 3, 4), sub(ranges, 5, 6))
      local corners = nums(r, "box", "corners")
      for k, c in ipairs(box:corners()) do
        close(c, sub(corners, 3 * k - 2, 3 * k), EXACT, "corner " .. (k - 1))
      end
      for k = 0, 3 do
        local n = nums(r, "box_at_" .. k, "point")
        close(box:point_at(n[1], n[2], n[3]), sub(n, 4, 6), EXACT, "box_at_" .. k)
      end
      for _, cq in ipairs(queries(r, "box")) do
        close(box:closest_point(cq[2]), nums(r, cq[1], "closest"), EXACT, cq[1])
      end
    end)

    -- ---- the rectangle, the triangle and the ray (plan B4): Python's TestPlanarValues ----

    local SHEAR = { 1, 0.5, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 }

    t.test("a rectangle is a curve with calls of its own", function()
      local r = bs.Rectangle(V_XY, { 1, 4 }, bs.Interval(0, 4))
      t.ok(r.x == bs.Interval(1, 4) and r.y == bs.Interval(0, 4), "the ranges")
      t.ok(same(r.frame.origin, { 0, 0, 0 }) and same(r.frame.z, { 0, 0, 1 }), "the frame")
      t.eq(r.kind, "rectangle")
      t.ok(same(r:point_at(2.25), { 3.25, 4, 0 }) and same(r:point_at(9), { 1, 0, 0 }), "clamped to 4")
      t.ok(same(r:tangent_at(1.5), { 0, 1, 0 }))
      t.eq(r:length(), 14.0)
      t.ok(r:closest_point({ 2, -1, 7 }) == bs.CurveFoot(1 / 3, { 2.0, 0.0, 0.0 }, true), tostring(r:closest_point({ 2, -1, 7 })))
      t.eq(bs.Rectangle(V_XY, { 0, 2 }, { 0, 2 }):closest_point({ 1, 1, 0 }).unique, false, "the centre is a pick")
      local c = r:corners()
      t.ok(#c == 4 and same(c[1], { 1, 0, 0 }) and same(c[2], { 4, 0, 0 }) and same(c[3], { 4, 4, 0 }) and same(c[4], { 1, 4, 0 }),
        "the corners")
      t.eq(r:area(), 12.0)
      t.ok(same(r:closest_point_in({ 2, 1, 5 }), { 2, 1, 0 }) and same(r:closest_point_in({ 2, 1, 5 }, false), { 1, 1, 0 }))
      local lo, hi = r:bounds()
      t.ok(same(lo, { 1, 0, 0 }) and same(hi, { 4, 4, 0 }), "bounds")
      refused(function() bs.Rectangle(V_XY, { 1, 1 }, { 0, 4 }) end, "value_check: the x range must increase")
      local fifteen = { unpack(V_XY) }
      fifteen[13], fifteen[14], fifteen[15] = 1, 4, 0
      refused(function() bs.Rectangle.from_array(fifteen) end, "value_check: a rectangle is 16 numbers, got 15")
      refused(function() r:transform(SHEAR) end,
        "value_transform: a rectangle takes only a map that keeps its sides square (no shear in its plane)")
      t.ok(r:transform(bs.Transform.scale_xyz(V_XY, 2, 3, 1)) == bs.Rectangle(V_XY, { 2, 8 }, { 0, 12 }), "scaled")
      local sheet = r:to_sheet()
      t.eq(sheet.face_count, 1)
      t.ok(math.abs(sheet:mass(1e-9).area - 12) <= 1e-9 * 12, "the sheet's area")
      local ring = r:to_nurbs()
      local rd = ring.domain
      t.ok(ring.degree == 1 and ring.is_closed and not ring.is_rational and rd[1] == 0 and rd[2] == 4, "the boundary's curve")
      local rp = ring:point(2.25)
      t.ok(math.abs(rp[1] - 3.25) + math.abs(rp[2] - 4) + math.abs(rp[3]) <= 1e-12, "its parameter is t")
    end)

    t.test("a rectangle's contains takes nil as its effective tolerance and zero as exact", function()
      local r = bs.Rectangle(V_XY, { 1, 4 }, { 0, 4 })   -- diagonal 5: effective 5e-4
      t.eq(r:contains({ 2, 2, 9 }, 0), "inside")
      t.eq(r:contains({ 0, 2, 0 }, 0), "outside")
      t.eq(r:contains({ 1, 2, 0 }, 0), "on")
      local near = { 1 - 4e-4, 2, 0 }
      t.eq(r:contains(near, 0), "outside")
      t.eq(r:contains(near, 1e-3), "on")
      t.eq(r:contains(near), "on")
      t.eq(r:contains(near, 0 / 0), "on")
      t.eq(r:contains({ 1 - 6e-4, 2, 0 }), "outside")
      refused(function() r:contains({ 0, 0, 0 }, -1) end, "rectangle_contains: the tolerance must be finite and not negative")
      local eff = 1e-4 * 4 * math.sqrt(3)
      local ball = bs.Sphere(V_XY, 2)
      t.ok(ball:contains({ 2 + 0.9 * eff, 0, 0 }, 0 / 0) and not ball:contains({ 2 + 0.9 * eff, 0, 0 })
        and not ball:contains({ 2 + 1.1 * eff, 0, 0 }, 0 / 0), "a sphere's contains takes NaN as unset")
    end)

    t.test("a triangle answers its closed forms", function()
      local tri = bs.Triangle({ 0, 0, 0 }, { 4, 0, 0 }, { 0, 3, 0 })
      t.ok(same(tri.a, { 0, 0, 0 }) and same(tri.b, { 4, 0, 0 }) and same(tri.c, { 0, 3, 0 }), "the vertices")
      t.eq(tri:area(), 6.0)
      t.eq(tri:perimeter(), 12.0)
      close(tri:centroid(), { 4 / 3, 1, 0 }, 1e-15, "centroid")
      local cc = tri:circumcircle()
      t.ok(is(cc, bs.Circle))
      close({ cc.frame.origin[1], cc.frame.origin[2], cc.frame.origin[3], cc.radius }, { 2, 1.5, 0, 2.5 }, 1e-15, "circumcircle")
      t.ok(same(tri:point_at(0.5, 0.25, 0.25), { 1, 0.75, 0 }))
      close(tri:barycentric({ 1, 0.75, 5 }), { 0.5, 0.25, 0.25 }, 1e-15, "barycentric")
      t.ok(same(tri:closest_point({ 2, -1, 0 }), { 2, 0, 0 }) and same(tri:closest_point({ 1, 1, 3 }), { 1, 1, 0 }))
      t.eq(tri:distance_to({ 1, 1, 3 }), 3.0)
      t.ok(tri:edge(1) == bs.Line({ 4, 0, 0 }, { 0, 3, 0 }), tostring(tri:edge(1)))
      refused(function() tri:edge(3) end, "triangle_edge: edge 3 is not 0, 1 or 2")
      refused(function() bs.Triangle({ 0, 0, 0 }, { 1, 1, 1 }, { 2, 2, 2 }) end,
        "value_check: the triangle is degenerate (its points are collinear or coincident)")
      refused(function() bs.Triangle.from_array({ 0, 0, 0, 4, 0, 0, 0, 3 }) end, "value_check: a triangle is 9 numbers, got 8")
      t.ok(tri:transform(SHEAR) == bs.Triangle({ 0, 0, 0 }, { 4, 0, 0 }, { 1.5, 3, 0 }), "any affine map")
      t.ok(math.abs(tri:to_sheet():mass(1e-9).area - 6) <= 1e-9 * 6, "the sheet's area")
      t.ok(tri ~= bs.Triangle({ 0, 0, 0 }, { 0, 3, 0 }, { 4, 0, 0 }), "a reordered triangle differs")
      t.ok(tostring(tri):match("^Triangle%(a=") ~= nil, tostring(tri))
      t.ok(not pcall(function() tri.a = { 1, 1, 1 } end), "immutable")
    end)

    t.test("a ray holds to its half-line only in closest_point", function()
      local ray = bs.Ray({ 1, 2, 3 }, { 0, 0, 2 })
      t.ok(same(ray:values(), { 1, 2, 3, 0, 0, 2 }) and same(ray.position, { 1, 2, 3 }) and same(ray.direction, { 0, 0, 2 }), "kept as given")
      t.ok(same(ray:point_at(1.5), { 1, 2, 6 }) and same(ray:point_at(-1), { 1, 2, 1 }))
      t.ok(ray:closest_point({ 5, 2, 7 }) == bs.CurveFoot(2.0, { 1.0, 2.0, 7.0 }, true), tostring(ray:closest_point({ 5, 2, 7 })))
      t.ok(ray:closest_point({ 5, 2, -7 }) == bs.CurveFoot(0.0, { 1.0, 2.0, 3.0 }, true), "behind: the start")
      t.ok(math.abs(ray:distance_to({ 5, 2, -7 }) - math.sqrt(116)) <= 1e-12)
      refused(function() ray:bounds() end, "value_bounds: a ray has no box (it is unbounded)")
      refused(function() bs.Ray({ 0, 0, 0 }, { 0, 0, 0 }) end, "value_check: the ray's direction is zero")
      refused(function() bs.Ray.from_array({ 0, 0, 0, 1, 0, 0, 0 }) end, "value_check: a ray is 6 numbers, got 7")
      t.ok(ray:transform(bs.Transform.scale_xyz(V_XY, 1, 1, 3)) == bs.Ray({ 1, 2, 9 }, { 0, 0, 6 }), "scaled")
    end)

    t.test("rectangles, triangles and rays match Rhino", function()
      local r = vectors("rectangles, triangles and rays match Rhino")
      if not r then return end
      local ranges = nums(r, "rectangle", "ranges")
      local rect = bs.Rectangle(nums(r, "rectangle", "frame"), sub(ranges, 1, 2), sub(ranges, 3, 4))
      local corners = nums(r, "rectangle", "corners")
      for k, c in ipairs(rect:corners()) do close(c, sub(corners, 3 * k - 2, 3 * k), EXACT, "corner " .. (k - 1)) end
      close({ rect:area(), rect:length() }, { nums(r, "rectangle", "area")[1], nums(r, "rectangle", "circumference")[1] }, EXACT, "area")
      for k = 0, 8 do
        local n = nums(r, "rectangle_at_" .. k, "point")
        close(rect:point_at(n[1]), sub(n, 2, 4), EXACT, "rectangle_at_" .. k)
      end
      local said = { Inside = "inside", Outside = "outside", Coincident = "on" }
      for _, shape in ipairs({ "rectangle", "rectangle_in" }) do
        for _, cq in ipairs(queries(r, shape)) do
          close(rect:closest_point(cq[2]).point, nums(r, cq[1], "boundary"), EXACT, cq[1])
          close(rect:closest_point_in(cq[2], true), nums(r, cq[1], "filled"), EXACT, cq[1])
          t.eq(rect:contains(cq[2], 0), said[words(r, cq[1], "contains")[1]], cq[1])
        end
      end
      local p = nums(r, "triangle", "points")
      local tri = bs.Triangle(sub(p, 1, 3), sub(p, 4, 6), sub(p, 7, 9))
      close({ tri:area(), tri:perimeter() }, { nums(r, "triangle", "area")[1], nums(r, "triangle", "perimeter")[1] }, EXACT, "triangle")
      close(tri:centroid(), nums(r, "triangle", "centroid"), EXACT, "centroid")
      close(tri:circumcircle():values(), nums(r, "triangle", "circumcircle"), EXACT, "circumcircle")
      for _, shape in ipairs({ "triangle", "triangle_in" }) do
        for _, cq in ipairs(queries(r, shape)) do
          local w = tri:barycentric(cq[2])
          close({ w[2], w[3] }, sub(nums(r, cq[1], "barycentric"), 1, 2), EXACT, cq[1])
          close(tri:point_at(w[1], w[2], w[3]), nums(r, cq[1], "projected"), EXACT, cq[1])
          if math.min(w[1], w[2], w[3]) < 0 then close(tri:closest_point(cq[2]), nums(r, cq[1], "boundary"), EXACT, cq[1]) end
        end
      end
      local rn = nums(r, "ray", "ray")
      local ray = bs.Ray(sub(rn, 1, 3), sub(rn, 4, 6))
      for k = 0, 3 do
        local n = nums(r, "ray_at_" .. k, "point")
        close(ray:point_at(n[1]), sub(n, 2, 4), EXACT, "ray_at_" .. k)
      end
    end)
  end

  -- ---- closest points against a triangle mesh: a unit square's face, shared edge, outer edge and
  -- corner, and a line through a tetrahedron, pinned to their closed forms (literals, not read back
  -- through the wrapper) at the origin and shifted far out; max_distance on both sides, a solid's
  -- own mesh, the nearest object naming a mesh item, and the refusals' words.
  do
    local SHIFTS = { { 0, 0, 0 }, { 1e4, -1e4, 5e3 }, { 1e6, -1e6, 5e5 } }
    local function plus(s, p) return { s[1] + p[1], s[2] + p[2], s[3] + p[3] } end
    local function segment(a, b) return bs.NurbsCurve.new({ a, b }, 1) end
    local function scaled(s, base)
      return (base or 1e-12) * (1 + math.max(math.abs(s[1]), math.abs(s[2]), math.abs(s[3])))
    end
    local function ids(list) return "{" .. table.concat(list, ", ") .. "}" end
    local SQUARE = { { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 } }
    local SQUARE_TRIANGLES = { { 0, 1, 2 }, { 0, 2, 3 } }   -- sharing the diagonal 0-2
    local TETRA = { { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
    local TETRA_TRIANGLES = { { 0, 2, 1 }, { 0, 1, 3 }, { 0, 3, 2 }, { 1, 2, 3 } }   -- 0 the z = 0 floor
    local function mesh_of(points, triangles, s)
      local moved = {}
      for i, p in ipairs(points) do moved[i] = plus(s, p) end
      return bs.TriangleMesh.new(moved, triangles)
    end

    t.test("mesh closest points: a triangle mesh names its face, edge and vertex feet", function()
      for _, s in ipairs(SHIFTS) do
        local tol = scaled(s)
        local mesh = mesh_of(SQUARE, SQUARE_TRIANGLES, s)
        t.eq(mesh.vertex_count, 4)
        t.eq(mesh.triangle_count, 2)
        local box = mesh.bounds
        t.ok(all_near(box[1], s, 0) and all_near(box[2], plus(s, { 1, 1, 0 }), 0), "the box")
        local face = mesh:closest_point(plus(s, { 0.75, 0.25, 2 }))
        t.eq(getmetatable(face), bs.MeshPoint)
        t.ok(face.triangle == 0 and face.kind == "face" and #face.vertices == 0, tostring(face))
        t.ok(all_near(face.point, plus(s, { 0.75, 0.25, 0 }), tol), tostring(face))
        t.near(face.distance, 2)
        t.ok(all_near(face.barycentric, { 0.25, 0.5, 0.25 }), tostring(face))
        local diagonal = mesh:closest_point(plus(s, { 0.5, 0.5, 1 }))
        t.ok(diagonal.triangle == 0 and diagonal.kind == "edge" and ids(diagonal.vertices) == "{0, 2}", tostring(diagonal))
        t.near(diagonal.distance, 1)
        t.ok(all_near(diagonal.barycentric, { 0.5, 0, 0.5 }), tostring(diagonal))
        local outer = mesh:closest_point(plus(s, { 0.5, -1, 0 }))
        t.ok(outer.triangle == 0 and outer.kind == "edge" and ids(outer.vertices) == "{0, 1}", tostring(outer))
        t.ok(all_near(outer.barycentric, { 0.5, 0.5, 0 }), tostring(outer))
        local corner = mesh:closest_point(plus(s, { 2, 2, 0 }))
        t.ok(corner.triangle == 0 and corner.kind == "vertex" and ids(corner.vertices) == "{2}", tostring(corner))
        t.ok(all_near(corner.point, plus(s, { 1, 1, 0 }), tol), tostring(corner))
        t.near(corner.distance, math.sqrt(2))
        t.ok(all_near(corner.barycentric, { 0, 0, 1 }), tostring(corner))
      end
    end)

    t.test("mesh closest points: a point's max_distance on both sides", function()
      for _, s in ipairs(SHIFTS) do
        local mesh = mesh_of(SQUARE, SQUARE_TRIANGLES, s)
        local p = plus(s, { 0.75, 0.25, 2 })
        local unlimited = mesh:closest_point(p)
        t.ok(unlimited ~= nil, "found with no limit")
        t.ok(mesh:closest_point(p, 2.1) == unlimited, "within 2.1")
        t.eq(mesh:closest_point(p, 1.9), nil)
        t.ok(mesh:closest_point(p, 0 / 0) == unlimited, "NaN is no limit")
        t.ok(mesh:closest_point(p, math.huge) == unlimited, "math.huge is no limit")
      end
      local mesh = mesh_of(SQUARE, SQUARE_TRIANGLES, { 0, 0, 0 })
      t.ok(mesh:closest_point({ 0.5, 0.5, 0 }, 0) ~= nil, "a point on the mesh is within 0")
      local e = t.raises(function() mesh:closest_point({ 0.5, 0.5, 1 }, -1) end,
        "^triangle_mesh_closest_point: the max distance must not be negative$")
      t.ok(is_build_error(e), "a refusal is a BuildError")
    end)

    t.test("mesh closest points: a line through a tetrahedron crosses its floor first", function()
      for _, s in ipairs(SHIFTS) do
        local tol = scaled(s, 1e-9)
        local mesh = mesh_of(TETRA, TETRA_TRIANGLES, s)
        local line = segment(plus(s, { 0.2, 0.2, -1 }), plus(s, { 0.2, 0.2, 2 }))
        local foot = mesh:curve_closest_points(line)
        t.eq(getmetatable(foot), bs.CurveMeshFoot)
        t.ok(foot.crossing == true and foot.distance == 0, tostring(foot))
        t.ok(foot.triangle == 0 and foot.kind == "face" and #foot.vertices == 0, tostring(foot))
        t.near(foot.t, 1 / 3)
        t.ok(all_near(foot.point_on_curve, plus(s, { 0.2, 0.2, 0 }), tol), tostring(foot))
        t.ok(all_near(foot.point_on_mesh, plus(s, { 0.2, 0.2, 0 }), tol), tostring(foot))
        t.ok(all_near(foot.barycentric, { 0.6, 0.2, 0.2 }), tostring(foot))
        local beside = segment(plus(s, { 2, 0, 0 }), plus(s, { 3, 0, 0 }))
        local near = mesh:curve_closest_points(beside, 1.1)
        t.ok(near ~= nil and near.crossing == false, tostring(near))
        t.ok(near.triangle == 0 and near.kind == "vertex" and ids(near.vertices) == "{1}", tostring(near))
        t.near(near.distance, 1, tol)
        t.near(near.t, 0)
        t.ok(all_near(near.point_on_mesh, plus(s, { 1, 0, 0 }), tol), tostring(near))
        t.eq(mesh:curve_closest_points(beside, 0.9), nil)
        t.ok(mesh:curve_closest_points(beside) == near, "no limit")
        t.ok(mesh:curve_closest_points(beside, 0 / 0) == near and mesh:curve_closest_points(beside, math.huge) == near,
          "NaN and math.huge")
        t.raises(function() mesh:curve_closest_points(beside, -1) end,
          "^triangle_mesh_curve_closest_points: the max distance must not be negative$")
      end
    end)

    t.test("mesh closest points: a bad index and a closed mesh are refused", function()
      t.raises(function() bs.TriangleMesh.new(SQUARE, { { 0, 1, 4 } }) end,
        "^triangle_mesh_new: triangle 0 names vertex 4, past the vertex count$")
      local mesh = bs.TriangleMesh(SQUARE, SQUARE_TRIANGLES)
      t.eq(mesh.closed, false)
      mesh:close()
      mesh:close()
      t.eq(mesh.closed, true)
      t.raises(function() mesh:closest_point({ 0, 0, 1 }) end, "^triangle_mesh: closed$")
      local line = segment({ 0, 0, 1 }, { 1, 0, 1 })
      t.raises(function() line:closest_object({ mesh }) end, "^triangle_mesh: closed$")
    end)

    t.test("mesh closest points: a solid's triangle mesh is its measuring tessellation", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local mesh = cube:triangle_mesh()
      t.ok(mesh.triangle_count >= 12 and mesh.vertex_count >= 8, tostring(mesh))
      local box = mesh.bounds
      t.ok(all_near(box[1], { -1, -1, -1 }) and all_near(box[2], { 1, 1, 1 }), "the 2-cube's box")
      t.eq(cube:triangle_mesh(0).triangle_count, mesh.triangle_count, "0 is an unset tolerance")
      for _, bad in ipairs({ -1, math.huge }) do
        t.raises(function() cube:triangle_mesh(bad) end, "^solid_triangle_mesh: tolerance must be positive and finite$")
      end
      cube:close()
      local foot = mesh:closest_point({ 5, 0.1, 0.2 })
      t.near(foot.distance, 4)
      t.ok(all_near(foot.point, { 1, 0.1, 0.2 }), tostring(foot))
    end)

    t.test("mesh closest points: the nearest object to a curve takes a triangle mesh", function()
      local mesh = mesh_of(TETRA, TETRA_TRIANGLES, { 0, 0, 0 })
      local line = segment({ 0.2, 0.2, -1 }, { 0.2, 0.2, 2 })
      local nearest = line:closest_object({ { 9, 9, 9 }, mesh })
      local own = mesh:curve_closest_points(line)
      t.eq(nearest.which, 1)
      t.ok(getmetatable(nearest.answer) == bs.CurveMeshFoot and nearest.answer == own, tostring(nearest))
      t.ok(nearest.distance == own.distance and nearest.t == own.t, tostring(nearest))
      t.ok(all_near(nearest.point_on_curve, own.point_on_curve, 0) and all_near(nearest.point_on_item, own.point_on_mesh, 0),
        tostring(nearest))
      local beside = segment({ 2, 0, 0 }, { 3, 0, 0 })
      local after = beside:closest_object({ mesh, { 2.5, 0.5, 0 } })
      t.ok(after.which == 1 and after.answer == nil, tostring(after))
      t.near(after.distance, 0.5)
      -- 1 from vertex 0 and from the point (0, 0, 0) alike: the earlier item answers.
      local short = segment({ -2, 0, 0 }, { -1, 0, 0 })
      local tie = short:closest_object({ mesh, { 0, 0, 0 } })
      t.ok(tie.which == 0 and tie.distance == 1, tostring(tie))
      t.ok(getmetatable(tie.answer) == bs.CurveMeshFoot and ids(tie.answer.vertices) == "{0}", tostring(tie))
      local second = short:closest_object({ { 0, 0, 0 }, mesh })
      t.ok(second.which == 0 and second.answer == nil, tostring(second))
      t.eq(beside:closest_object({ mesh }, 0.9), nil)
    end)
  end

  -- ---- mesh repair (2026-11-26): the unit cube missing its top checked, filled, repaired,
  -- shelled and smoothed, two crossing triangles, and the refusals -- the other wrappers' figures.
  do
    local CUBE = { { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { 1, 0, 1 }, { 1, 1, 1 }, { 0, 1, 1 } }
    local OPEN_CUBE = { { 0, 2, 1 }, { 0, 3, 2 }, { 0, 1, 5 }, { 0, 5, 4 }, { 3, 7, 6 }, { 3, 6, 2 }, { 0, 4, 7 }, { 0, 7, 3 },
      { 1, 2, 6 }, { 1, 6, 5 } }
    -- The signed volume the triangles enclose (the divergence theorem), read back through
    -- `positions` and `indices`.
    local function volume(mesh)
      local p, v = mesh.positions, 0
      for _, tri in ipairs(mesh.indices) do
        local a, b, c = p[tri[1] + 1], p[tri[2] + 1], p[tri[3] + 1]
        v = v + a[1] * (b[2] * c[3] - b[3] * c[2]) - a[2] * (b[1] * c[3] - b[3] * c[1]) + a[3] * (b[1] * c[2] - b[2] * c[1])
      end
      return v / 6
    end
    local function same_rows(a, b)
      if #a ~= #b then return false end
      for i = 1, #a do
        for k = 1, 3 do
          if a[i][k] ~= b[i][k] then return false end
        end
      end
      return true
    end

    t.test("mesh repair: the open cube checks one hole and reads its arrays back", function()
      local mesh = bs.TriangleMesh(CUBE, OPEN_CUBE)
      local c = mesh:check()
      t.eq(getmetatable(c), bs.MeshCheck)
      t.ok(c.vertices == 8 and c.triangles == 10, tostring(c))
      t.ok(c.unused_vertices == 0 and c.degenerate_triangles == 0 and c.duplicate_triangles == 0, tostring(c))
      t.eq(c.boundary_edges, 4)
      t.eq(c.boundary_loops, 1)
      t.ok(c.non_manifold_edges == 0 and c.disoriented_edges == 0 and c.components == 1, tostring(c))
      t.eq(c.closed, false)
      t.eq(c.oriented, true)
      t.ok(same_rows(mesh.positions, CUBE), "positions read back")
      t.ok(same_rows(mesh.indices, OPEN_CUBE), "indices read back")
    end)

    t.test("mesh repair: the hole filled closes the cube, and repairing it changes nothing", function()
      local mesh = bs.TriangleMesh(CUBE, OPEN_CUBE)
      local filled, n = mesh:holes_filled()
      t.eq(n, 1)
      local c = filled:check()
      t.ok(c.closed and c.oriented and c.boundary_edges == 0, tostring(c))
      t.near(volume(filled), 1, 1e-9)
      local repaired, report = filled:repaired()
      t.eq(getmetatable(report), bs.MeshRepairReport)
      t.ok(report.welded_vertices == 0 and report.unused_vertices == 0 and report.degenerate_triangles == 0
        and report.duplicate_triangles == 0 and report.flipped_triangles == 0, tostring(report))
      t.eq(filled.triangle_count, 12)
      t.eq(repaired.triangle_count, 12)
      t.eq(mesh.triangle_count, 10, "the input is unchanged")
    end)

    t.test("mesh repair: the closed cube shelled inward and smoothed", function()
      local cube = bs.TriangleMesh(CUBE, OPEN_CUBE):holes_filled(0)
      local shell = cube:shelled(0.1, "inside")
      local c = shell:check()
      t.ok(c.closed, tostring(c))
      t.eq(c.components, 2)
      t.near(volume(shell), 1 - 0.8 ^ 3, 1e-9)
      t.eq(#shell:self_intersections(), 0)
      local smooth = cube:smoothed(2, 0.5, "taubin", false)
      t.eq(smooth.vertex_count, cube.vertex_count)
    end)

    t.test("mesh repair: two crossing triangles cross once", function()
      local mesh = bs.TriangleMesh({ { 0, 0, 0 }, { 2, 0, 0 }, { 0, 2, 0 }, { 0.5, 0.5, -1 }, { 0.5, 0.5, 1 }, { 1.5, 1.5, 0 } },
        { { 0, 1, 2 }, { 3, 4, 5 } })
      local x = mesh:self_intersections()
      t.eq(#x, 1)
      t.eq(getmetatable(x[1]), bs.MeshCrossing)
      t.ok(x[1].a == 0 and x[1].b == 1 and x[1].overlap == false, tostring(x[1]))
      local function at(p, q)
        for k = 1, 3 do
          if math.abs(p[k] - q[k]) > 1e-9 then return false end
        end
        return true
      end
      local lo, hi = { 0.5, 0.5, 0 }, { 1, 1, 0 }
      t.ok((at(x[1].p, lo) and at(x[1].q, hi)) or (at(x[1].p, hi) and at(x[1].q, lo)), "the crossing segment")
    end)

    t.test("mesh repair: the refusals", function()
      local mesh = bs.TriangleMesh(CUBE, OPEN_CUBE)
      t.raises(function() mesh:shelled(0, "inside") end, "^triangle_mesh_shell: thickness is not positive and finite$")
      t.raises(function() mesh:repaired(-1) end, "^triangle_mesh_repair: weld_tolerance is negative or infinite$")
      t.raises(function() mesh:smoothed(1, 0.5, "jacobi") end,
        "^triangle_mesh_smooth: method must be one of laplacian, taubin, not 'jacobi'$")
      t.raises(function() mesh:shelled(0.1, "sideways") end,
        "^triangle_mesh_shell: direction must be one of inside, outside, both, not 'sideways'$")
      mesh:close()
      t.raises(function() mesh:check() end, "^triangle_mesh: closed$")
      t.raises(function() return mesh.positions end, "^triangle_mesh: closed$")
    end)
  end

  -- ---- point, edge and face queries (2026-11-12): the Python reference's tests, their closed
  -- forms as literals -- a 2 x 2 x 2 cube about the origin, the same with a bore of radius 0.5
  -- along z, its fillet, a cylinder, a sphere, a 6 x 2 plate with and without a hole.
  do
    local function top_face(solid)
      local best, z = nil, -math.huge
      for f = 0, solid.face_count - 1 do
        local h = solid:face_inner_point(f).point[3]
        if h > z then best, z = f, h end
      end
      return best
    end
    local function bored_cube()
      return bs.Solid.cuboid(2, 2, 2):cut(bs.Solid.cylinder(0.5, 4):translate(0, 0, -2))
    end
    local function range(n)
      local out = {}
      for i = 0, n - 1 do out[#out + 1] = i end
      return out
    end

    t.test("inspect: a point on a face reads inside, boundary or off", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local top = top_face(cube)
      local inner = cube:face_inner_point(top)
      t.ok(getmetatable(inner) == bs.FacePoint and inner.where == "inside" and inner.distance < 1e-12, tostring(inner))
      t.eq(cube:face_point(top, { 0.2, 0.1, 1.0 }).where, "inside")
      t.eq(cube:face_point(top, { 1.0, 0.1, 1.0 }, 1e-6).where, "boundary")
      local off = cube:face_point(top, { 0.2, 0.1, 1.5 })
      t.ok(off.where == "off" and math.abs(off.distance - 0.5) < 1e-12 and math.abs(off.point[3] - 1.0) < 1e-12, tostring(off))
      t.ok(all_near(off.point, { 0.2, 0.1, 1.0 }, 1e-12) and #off.uv == 2, tostring(off))
      -- 1e-3 above the face: off at 1e-4, on at 1e-2.
      t.eq(cube:face_point(top, { 0.2, 0.1, 1.001 }, 1e-4).where, "off")
      t.eq(cube:face_point(top, { 0.2, 0.1, 1.001 }, 1e-2).where, "inside")
      local w, h = cube:face_size(top)
      t.ok(math.abs(w - 2) < 1e-9 and math.abs(h - 2) < 1e-9, tostring(w) .. " x " .. tostring(h))
      -- The bored cube's top face: a point in the hole is on the plane but off the face.
      local bored = bored_cube()
      local btop = top_face(bored)
      t.eq(bored:face_point(btop, { 0.0, 0.0, 1.0 }).where, "off")
      t.eq(bored:face_point(btop, { 0.5, 0.0, 1.0 }, 1e-6).where, "boundary")
      t.raises(function() cube:face_point(99, { 0, 0, 0 }) end, "^face_point: face 99 of ")
      t.raises(function() cube:face_point(0, { 0, 0, 0 }, -1) end, "^face_point: tolerance must be positive and finite")
      t.raises(function() cube:face_inner_point(6) end, "^face_inner_point: face 6 of 6")
      t.raises(function() cube:face_size(6) end, "^face_size: face 6 of 6")
    end)

    t.test("inspect: a point on an edge and its parameter", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local edge = cube.edge_rows[1]
      local mid = cube:edge_inner_point(edge)
      t.ok(getmetatable(mid) == bs.EdgePoint and mid.on == true and mid.distance == 0, tostring(mid))
      t.ok(cube:edge_point(0, mid.point).on, "the middle is on the edge")
      local far = { 3 * mid.point[1] + 1, 3 * mid.point[2] + 1, 3 * mid.point[3] + 1 }
      local e = cube:edge_point(edge, far)
      t.ok(e.on == false and e.distance > 0.5, tostring(e))
      local tt, point, distance = cube:edge_closest_point(0, far)
      t.ok(e.t == tt and same(e.point, point) and e.distance == distance, "edge_point agrees with edge_closest_point")
      t.raises(function() cube:edge_point(12, far) end, "^edge_point: edge 12 of 12")
      t.raises(function() cube:edge_inner_point(12) end, "^edge_inner_point: edge 12 of 12")
    end)

    t.test("inspect: edge convexity on a box and a pocket", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local kinds = cube:edges_convexity()
      t.eq(#kinds, 12)
      for i = 1, 12 do t.eq(kinds[i], "convex") end
      t.ok(same(cube:edges():convex():all(), range(12)) and #cube:edges():concave():all() == 0, "every edge convex")
      local c = cube:edge_convexity(cube.edge_rows[4], 0.0)
      t.ok(getmetatable(c) == bs.EdgeConvexity and c.kind == "convex" and c.samples == 16, tostring(c))
      t.ok(math.abs(c.angle_min - pi / 2) < 1e-12 and math.abs(c.angle_max - pi / 2) < 1e-12, tostring(c))
      t.ok(#c.at_min == 3 and #c.at_max == 3, tostring(c))
      -- A pocket's floor edges and its inside corners are concave: four and four.
      local block = bs.Solid.cuboid(40, 30, 10):translate(0, 0, 5)
      local pocketed = block:cut(bs.Solid.cuboid(20, 10, 8):translate(0, 0, 6))
      t.eq(#pocketed:edges():concave():all(), 8)
      t.raises(function() cube:edges_convexity(-0.1) end, "^edges_convexity: the angular tolerance %-0.1 is not in %[0, pi/2%)")
      t.raises(function() cube:edge_convexity(12) end, "^edge_convexity: edge 12 of 12")
    end)

    t.test("inspect: tangent chains split a box and join a filleted one", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local groups = cube:tangent_face_groups()
      t.eq(#groups, 6)
      for f = 1, 6 do t.ok(#groups[f] == 1 and groups[f][1] == f - 1, "a face to a group") end
      t.ok(same(cube:tangent_faces(2), { 2 }), "a box face alone")
      t.ok(same(cube:tangent_edges(cube.edge_rows[5]), { 4 }), "a box edge alone")
      local rounded = cube:fillet(range(12), 0.3)
      local all = rounded:tangent_face_groups()
      t.ok(#all == 1 and same(all[1], range(rounded.face_count)), "one group of " .. rounded.face_count)
      local reached = rounded:tangent_faces(0)
      table.sort(reached)
      t.ok(same(reached, range(rounded.face_count)), "every face reached")
      t.raises(function() cube:tangent_faces(6) end, "^tangent_faces: face 6 of 6")
      t.raises(function() cube:tangent_face_groups(2) end, "^tangent_face_groups: the angular tolerance 2 is not in %[0, pi/2%)")
    end)

    t.test("inspect: angles between faces, edges and points", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local angles = {}
      for f = 0, 5 do angles[#angles + 1] = cube:angle_to("face", 0, cube, "face", f).angle end
      table.sort(angles)
      t.ok(all_near(angles, { 0, pi / 2, pi / 2, pi / 2, pi / 2, pi }, 1e-12), table.concat(angles, ", "))
      local a = cube:angle_to("edge", cube.edge_rows[1], cube, "face", 0)
      t.ok(getmetatable(a) == bs.Angle and a.kind == "line_plane", tostring(a))
      -- A cylinder's axis to its cap: square.
      local rod = bs.Solid.cylinder(1, 3)
      local side, cap
      for f = 0, rod.face_count - 1 do
        if side == nil and rod:face_minimum_radius(f).radius < math.huge then side = f end
      end
      for f = 0, rod.face_count - 1 do
        if cap == nil and f ~= side then cap = f end
      end
      local sq = rod:angle_to("face", side, rod, "face", cap)
      t.ok(sq.kind == "line_plane" and math.abs(sq.angle - pi / 2) < 1e-12, tostring(sq))
      t.ok(math.abs(bs.angle({ 1, 0, 0 }, { 0, 0, 0 }, { 0, 3, 0 }) - pi / 2) < 1e-15, "a right angle")
      t.ok(math.abs(bs.angle({ 1, 0, 0 }, { 0, 0, 0 }, { -2, 0, 0 }) - pi) < 1e-15, "a straight angle")
      t.raises(function() bs.angle({ 0, 0, 0 }, { 0, 0, 0 }, { 1, 0, 0 }) end, "^angle_points: ")
      t.raises(function() cube:angle_to("vertex", 0, cube, "face", 0) end, "^angle_between: a kind is 'face' or 'edge'")
      t.raises(function() bs.Solid.sphere(1):angle_to("face", 0, cube, "face", 0) end,
        "^angle_between: face 0 is neither planar nor has an axis")
    end)

    t.test("inspect: minimum radius of a bore and a plane", function()
      local bored = bored_cube()
      local wall
      for f = 0, bored.face_count - 1 do
        if wall == nil and bored:face_minimum_radius(f).radius < math.huge then wall = f end
      end
      local r = bored:face_minimum_radius(wall)
      t.ok(getmetatable(r) == bs.MinimumRadius and math.abs(r.radius - 0.5) < 1e-9 and math.abs(r.curvature + 2) < 1e-9, tostring(r))
      t.ok(#r.at == 3 and #r.uv == 2 and #r.direction == 3, tostring(r))
      local flat = bs.Solid.cuboid(2, 2, 2):face_minimum_radius(0)
      t.ok(flat.radius == math.huge and flat.curvature == 0, tostring(flat))
      t.raises(function() bs.Solid.cuboid(2, 2, 2):face_minimum_radius(6) end, "^face_minimum_radius: face 6 of 6")
    end)

    t.test("inspect: area properties of a plate with a hole", function()
      local rect = bs.Profile.rect(6, 2):area_properties()
      t.ok(getmetatable(rect) == bs.AreaProperties and rect.accuracy_met == true, tostring(rect))
      t.ok(math.abs(rect.area - 12) < 1e-12 and math.abs(rect.perimeter - 16) < 1e-12, tostring(rect))
      t.ok(all_near(rect.second_moments, { 4, 36, 0 }, 1e-12), table.concat(rect.second_moments, ", "))
      t.ok(all_near(rect.principal_moments, { 4, 36 }, 1e-12), table.concat(rect.principal_moments, ", "))
      t.ok(all_near(rect.centroid, { 0, 0 }, 1e-12), table.concat(rect.centroid, ", "))
      -- The first principal axis is x (Ixx the smaller), the second it turned +90 degrees.
      t.ok(math.abs(math.abs(rect.principal_axes[1][1]) - 1) < 1e-12 and math.abs(rect.principal_axes[1][2]) < 1e-12, "x first")
      t.ok(math.abs(rect.principal_axes[2][1] + rect.principal_axes[1][2]) < 1e-12
        and math.abs(rect.principal_axes[2][2] - rect.principal_axes[1][1]) < 1e-12, "the second turned +90 degrees")
      local holed = bs.Profile.rect(6, 2):with_hole(bs.Profile.circle(0.5)):area_properties()
      t.ok(math.abs(holed.area - (12 - pi / 4)) < 1e-9, tostring(holed))
      t.ok(math.abs(holed.perimeter - (16 + pi)) < 1e-9, tostring(holed))
      t.ok(math.abs(holed.second_moments[1] - (4 - pi * 0.5 ^ 4 / 4)) < 1e-9, tostring(holed.second_moments[1]))
      t.ok(all_near(holed.centroid, { 0, 0 }, 1e-12), table.concat(holed.centroid, ", "))
      t.raises(function() bs.Profile.rect(6, 2):area_properties(2) end, "^profile_area_properties: accuracy 2 is not in %(0, 1%)")
    end)
  end

  -- ---- closest points against an untrimmed NURBS surface: a flat 2 x 2 sheet's interior,
  -- beyond-an-edge and beyond-a-corner feet, a line through it and a line beside its edge, pinned
  -- to their closed forms (literals, not read back through the wrapper) at the origin and shifted
  -- far out; max_distance on both sides, a weighted net's read-backs, a solid's face surfaces, a
  -- surface's sheet, the nearest object naming a surface item, and the refusals' words.
  do
    local SHIFTS = { { 0, 0, 0 }, { 1e4, -1e4, 5e3 }, { 1e6, -1e6, 5e5 } }
    local function plus(s, p) return { s[1] + p[1], s[2] + p[2], s[3] + p[3] } end
    local function segment(a, b) return bs.NurbsCurve.new({ a, b }, 1) end
    local function scaled(s, base)
      return (base or 1e-12) * (1 + math.max(math.abs(s[1]), math.abs(s[2]), math.abs(s[3])))
    end
    local SHEET = { { 0, 0, 0 }, { 0, 1, 0 }, { 1, 0, 0 }, { 1, 1, 0 } }   -- S(u, v) = (u, v, 0)
    local function sheet_of(s)
      local moved = {}
      for i, p in ipairs(SHEET) do moved[i] = plus(s, p) end
      return bs.NurbsSurface.new(moved, { 2, 2 }, 1, 1)
    end

    t.test("surface closest points: a nurbs surface holds its net and reads back", function()
      for _, s in ipairs(SHIFTS) do
        local sheet = sheet_of(s)
        t.ok(sheet.degree_u == 1 and sheet.degree_v == 1, tostring(sheet))
        t.ok(sheet.counts[1] == 2 and sheet.counts[2] == 2, tostring(sheet))
        local d = sheet.domain
        t.ok(d[1][1] == 0 and d[1][2] == 1 and d[2][1] == 0 and d[2][2] == 1, "the domain")
        t.ok(all_near(sheet:point_at(0.25, 0.75), plus(s, { 0.25, 0.75, 0 }), scaled(s)), "point_at")
        t.ok(all_near(sheet:normal_at(0.25, 0.75), { 0, 0, 1 }, 1e-12), "normal_at")
      end
      -- weights and knots reach the surface: a 3 x 2 net over u in [2, 6], v in [-1, 1]
      local net = { { 0, 0, 0 }, { 0, 1, 0 }, { 1, 0, 1 }, { 1, 1, 1 }, { 2, 0, 0 }, { 2, 1, 0 } }
      local w = bs.NurbsSurface(net, { 3, 2 }, 2, 1, { 1, 1, 2, 2, 1, 1 }, { 2, 2, 2, 6, 6, 6 }, { -1, -1, 1, 1 })
      t.ok(w.counts[1] == 3 and w.counts[2] == 2 and w.degree_u == 2, tostring(w))
      local d = w.domain
      t.ok(d[1][1] == 2 and d[1][2] == 6 and d[2][1] == -1 and d[2][2] == 1, "the weighted net's domain")
      t.ok(all_near(w:point_at(4, -1), { 1, 0, 2 / 3 }, 1e-12), "the weights reach the surface")
      t.raises(function() w:point_at(1, 0) end, "^nurbs_surface_point_at: ")
      -- the refusals, exactly: a bad grid count (the wrapper's), a degree out of range (the library's)
      local e = t.raises(function() bs.NurbsSurface.new(SHEET, { 2, 3 }, 1, 1) end,
        "^nurbs_surface_new: 2 x 3 points take 18 numbers, got 12$")
      t.ok(is_build_error(e), "a refusal is a BuildError")
      t.raises(function() bs.NurbsSurface.new(SHEET, { 2, 2 }, 0, 1) end, "^nurbs_surface_new: u degree 0 is not 1 to 7$")
      t.raises(function() bs.NurbsSurface.new(SHEET, { 2, 2 }, 1, 1, { 1, 1 }) end, "^nurbs_surface_new: 2 weights for 4 points$")
      -- the wrapper's own argument shapes, each refused by name
      t.raises(function() bs.NurbsSurface.new(5, { 2, 2 }, 1, 1) end, "^nurbs_surface_new: expected a list of points, got 5$")
      t.raises(function() bs.NurbsSurface.new(SHEET, 4, 1, 1) end, "^nurbs_surface_new: counts is {n_u, n_v}, got 4$")
      t.raises(function() bs.NurbsSurface.new(SHEET, { 4 }, 1, 1) end, "^nurbs_surface_new: counts is {n_u, n_v}, got table")
      t.raises(function() bs.NurbsSurface.new(SHEET, { 2, 2 }, 1, 1, 5) end,
        "^nurbs_surface_new: weights: expected a list of numbers, got 5$")
      t.raises(function() bs.NurbsSurface.new(SHEET, { 2, 2 }, 1, 1, nil, "abc") end,
        "^nurbs_surface_new: knots_u: expected a list of numbers, got 'abc'$")
      t.raises(function() bs.NurbsSurface.new(SHEET, { 2, 2 }, 1, 1, nil, nil, { 0, 0, "x", 1 }) end,
        "^nurbs_surface_new: 'x' is not a number$")
      t.eq(tostring(sheet_of({ 0, 0, 0 })), "NurbsSurface(degrees 1 x 1, 2 x 2 points)")
    end)

    t.test("surface closest points: a surface point names its boundary and normal", function()
      for _, s in ipairs(SHIFTS) do
        local tol = scaled(s, 1e-9)
        local sheet = sheet_of(s)
        local inside = sheet:closest_point(plus(s, { 0.3, 0.4, 1 }))
        t.eq(getmetatable(inside), bs.SurfacePoint)
        t.ok(inside.boundary == false, tostring(inside))
        t.ok(all_near(inside.point, plus(s, { 0.3, 0.4, 0 }), tol), tostring(inside))
        t.near(inside.distance, 1, tol)
        t.near(inside.u, 0.3)
        t.near(inside.v, 0.4)
        t.ok(all_near(inside.normal, { 0, 0, 1 }), tostring(inside))
        local edge = sheet:closest_point(plus(s, { 2, 0.5, -1 }))
        t.ok(edge.boundary == true and edge.u == 1, tostring(edge))
        t.near(edge.v, 0.5)
        t.near(edge.distance, math.sqrt(2), tol)
        t.ok(all_near(edge.point, plus(s, { 1, 0.5, 0 }), tol), tostring(edge))
        local corner = sheet:closest_point(plus(s, { 2, 2, 0 }))
        t.ok(corner.boundary == true and corner.u == 1 and corner.v == 1, tostring(corner))
        t.near(corner.distance, math.sqrt(2), tol)
        t.ok(all_near(corner.point, plus(s, { 1, 1, 0 }), tol), tostring(corner))
        -- the limit on both sides; nil, NaN and math.huge are none
        local p = plus(s, { 0.3, 0.4, 1 })
        t.ok(sheet:closest_point(p, 1.1) == inside, "within 1.1")
        t.eq(sheet:closest_point(p, 0.9), nil)
        t.ok(sheet:closest_point(p, 0 / 0) == inside, "NaN is no limit")
        t.ok(sheet:closest_point(p, math.huge) == inside, "math.huge is no limit")
      end
      local sheet = sheet_of({ 0, 0, 0 })
      t.ok(sheet:closest_point({ 0.5, 0.5, 0 }, 0) ~= nil, "a point on the surface is within 0")
      t.raises(function() sheet:closest_point({ 0.5, 0.5, 1 }, -1) end,
        "^nurbs_surface_closest_point: the max distance must not be negative$")
      t.raises(function() sheet:closest_point({ 0 / 0, 0, 0 }) end, "^nurbs_surface_closest_point: not finite$")
    end)

    t.test("surface closest points: a line through crosses and a line beside answers the edge", function()
      for _, s in ipairs(SHIFTS) do
        local tol = scaled(s, 1e-9)
        local sheet = sheet_of(s)
        local through = segment(plus(s, { 0.25, 0.5, -1 }), plus(s, { 0.25, 0.5, 1 }))
        local foot = sheet:curve_closest_points(through)
        t.eq(getmetatable(foot), bs.CurveSurfaceFoot)
        t.ok(foot.crossing == true and foot.distance == 0 and foot.boundary == false, tostring(foot))
        t.near(foot.t, 0.5)
        t.near(foot.u, 0.25)
        t.near(foot.v, 0.5)
        t.ok(all_near(foot.point_on_curve, plus(s, { 0.25, 0.5, 0 }), tol), tostring(foot))
        t.ok(all_near(foot.point_on_surface, plus(s, { 0.25, 0.5, 0 }), tol), tostring(foot))
        t.ok(all_near(foot.normal, { 0, 0, 1 }), tostring(foot))
        -- a line beside the u = 1 edge: the edge answers, boundary true, 1 away at t 0.5
        local beside = segment(plus(s, { 2, 0.5, -1 }), plus(s, { 2, 0.5, 1 }))
        local side = sheet:curve_closest_points(beside, 1.1)
        t.ok(side ~= nil, "found within 1.1")
        t.ok(side.crossing == false and side.boundary == true and side.u == 1, tostring(side))
        t.near(side.distance, 1, tol)
        t.near(side.t, 0.5)
        t.near(side.v, 0.5)
        t.ok(all_near(side.point_on_surface, plus(s, { 1, 0.5, 0 }), tol), tostring(side))
        t.ok(all_near(side.point_on_curve, plus(s, { 2, 0.5, 0 }), tol), tostring(side))
        t.eq(sheet:curve_closest_points(beside, 0.9), nil)
        t.ok(sheet:curve_closest_points(beside) == side, "nil is no limit")
        t.ok(sheet:curve_closest_points(beside, 0 / 0) == side, "NaN is no limit")
        t.ok(sheet:curve_closest_points(beside, math.huge) == side, "math.huge is no limit")
        t.raises(function() sheet:curve_closest_points(beside, -1) end,
          "^nurbs_surface_curve_closest_points: the max distance must not be negative$")
      end
    end)

    t.test("surface closest points: a solid's face surface and a surface's sheet", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local faces = {}
      for f = 0, 5 do faces[#faces + 1] = cube:face_surface(f) end
      t.raises(function() cube:face_surface(99) end, "^solid_face_surface: ")
      cube:close()
      for f, face in ipairs(faces) do
        t.near(face:closest_point({ 0, 0, 0 }).distance, 1, 1e-12, "face " .. (f - 1) .. " after the solid is closed")
      end
      local wide = bs.NurbsSurface.new({ { 0, 0, 0 }, { 0, 2, 0 }, { 3, 0, 0 }, { 3, 2, 0 } }, { 2, 2 }, 1, 1, nil,
        { 5, 5, 9, 9 }, { -1, -1, 1, 1 })
      local d = wide.domain
      t.ok(d[1][1] == 5 and d[1][2] == 9 and d[2][1] == -1 and d[2][2] == 1, "the wide surface's domain")
      local sheet = wide:to_sheet()
      t.eq(sheet.face_count, 1)
      local own = sheet:face_surface(0).domain
      t.ok(own[1][1] == 0 and own[1][2] == 1 and own[2][1] == 0 and own[2][2] == 1, "the sheet is over [0, 1]^2")
    end)

    t.test("surface closest points: a closed surface is refused", function()
      local sheet = sheet_of({ 0, 0, 0 })
      t.eq(sheet.closed, false)
      sheet:close()
      sheet:close()
      t.eq(sheet.closed, true)
      t.raises(function() sheet:closest_point({ 0, 0, 1 }) end, "^nurbs_surface: closed$")
      local line = segment({ 0, 0, 1 }, { 1, 0, 1 })
      t.raises(function() line:closest_object({ sheet }) end, "^nurbs_surface: closed$")
    end)

    t.test("surface closest points: the nearest object takes a nurbs surface", function()
      local sheet = sheet_of({ 0, 0, 0 })
      local beside = segment({ 2, 0.5, -1 }, { 2, 0.5, 1 })
      local near = beside:closest_object({ { 9, 9, 9 }, sheet })
      local own = sheet:curve_closest_points(beside)
      t.eq(near.which, 1)
      t.eq(getmetatable(near.answer), bs.CurveSurfaceFoot)
      t.ok(near.answer == own, tostring(near))
      t.ok(near.distance == own.distance and near.t == own.t, tostring(near))
      t.ok(all_near(near.point_on_curve, own.point_on_curve, 0) and all_near(near.point_on_item, own.point_on_surface, 0),
        tostring(near))
      local after = beside:closest_object({ sheet, { 2.5, 0.5, 0 } })
      t.ok(after.which == 1 and after.answer == nil, tostring(after))
      t.near(after.distance, 0.5)
      t.eq(beside:closest_object({ sheet }, 0.9), nil)
    end)

    t.test("surface closest points: an unknown answer kind is an error, never a point", function()
      local raw = ffi.new("CadaclysmBlacksmithNearestObject")
      raw.answer_kind = 5
      t.raises(function() bs._nearest_object_of(raw) end,
        "^nurbs_curve_closest_object: the library answered kind 5, not 0 to 4$")
      raw.answer_kind = 2
      t.eq(bs._nearest_object_of(raw).answer, nil)
    end)
  end

  -- ---- mechanical drawings: hidden lines, the projected outline, pages, DXF profiles ----

  t.test("a cube on its diagonal shows nine lines and hides three", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local view = bs.hlr({ cube }, { direction = { -1, -1, -1 } })
    t.ok(getmetatable(view) == bs.Hlr)
    t.eq(#view:visible(), 9)
    t.eq(#view:hidden(), 3)
    local seen, unseen = 0, 0
    for _, line in ipairs(view.lines) do
      t.eq(line.kind, "sharp")
      t.eq(line.source[1], "edge")
      t.eq(line.solid, 0)
      t.ok(line.beziers2d.count >= 1 and line.beziers2d.count == line.beziers3d.count)
      t.eq(#line.beziers2d.points, 12 * line.beziers2d.count)
      for k = 3, #line.beziers2d.points, 3 do t.eq(line.beziers2d.points[k], 0) end
      for _, w in ipairs(line.beziers3d.weights) do t.ok(w > 0) end
      if line.visible then seen = seen + line.length3d else unseen = unseen + line.length3d end
    end
    t.near(seen, 90, 1e-6)
    t.near(unseen, 30, 1e-6)
    -- The three hidden edges meet at the far corner.
    for _, line in ipairs(view:hidden()) do
      local p, n = line.beziers3d.points, #line.beziers3d.points
      local function corner(x, y, z) return math.abs(x + 5) < 1e-9 and math.abs(y + 5) < 1e-9 and math.abs(z + 5) < 1e-9 end
      t.ok(corner(p[1], p[2], p[3]) or corner(p[n - 2], p[n - 1], p[n]))
    end
    t.eq(view.report.unsettled, 0)
    t.near(view.tolerance, bs.effective_tolerance(cube), 1e-12)
    view:close()
    view:close()
    t.raises(function() bs.Page.new():add_view(view) end, "hlr: closed")
  end)

  t.test("a cube in perspective and as a mesh shows nine and hides three", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local seen = bs.hlr({ cube }, { eye = { 30, 25, 20 }, target = { 0, 0, 0 } })
    t.eq(#seen:visible(), 9)
    t.eq(#seen:hidden(), 3)
    local positions = { { -5, -5, -5 }, { 5, -5, -5 }, { 5, 5, -5 }, { -5, 5, -5 }, { -5, -5, 5 }, { 5, -5, 5 }, { 5, 5, 5 }, { -5, 5, 5 } }
    local triangles = { { 0, 2, 1 }, { 0, 3, 2 }, { 4, 5, 6 }, { 4, 6, 7 }, { 0, 1, 5 }, { 0, 5, 4 },
      { 3, 7, 6 }, { 3, 6, 2 }, { 0, 4, 7 }, { 0, 7, 3 }, { 1, 2, 6 }, { 1, 6, 5 } }
    local view = bs.hlr_mesh({ bs.TriangleMesh(positions, triangles) }, { direction = { -1, -1, -1 } })
    t.eq(#view:visible(), 9)
    t.eq(#view:hidden(), 3)
    for _, line in ipairs(view.lines) do
      t.eq(line.source[1], "mesh_edge")
      t.eq(#line.source, 3)
      t.ok(line.source[2] < 8 and line.source[3] < 8 and line.source[2] ~= line.source[3])
    end
  end)

  t.test("hidden-line words are refused naming the call", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    t.raises(function() bs.hlr({ cube }, { direction = { 0, 0, -1 } }) end, "hlr: up is along the view")
    t.raises(function() bs.hlr({}) end, "hlr: no solids")
    t.raises(function() bs.hlr({ cube }, { tolerance = -1 }) end, "hlr: tolerance must be 0 or more")
    t.raises(function() bs.hlr({ cube }, { direction = { 1, 0, 0 }, eye = { 5, 5, 5 } }) end, "direction %(parallel%) or eye")
    t.raises(function() bs.Page("furlongs") end, "page_new: units")
  end)

  t.test("a plate outlines as one profile with its hole", function()
    local plate = bs.Solid.cuboid(40, 30, 5):cut(bs.Solid.cylinder(5, 20):translate(0, 0, -10), 0)
    local profiles = bs.projected_outline({ plate }, { direction = { 0, 0, -1 }, up = { 0, 1, 0 } })
    t.eq(#profiles, 1)
    local flat = profiles[1]:beziers()
    local widest = 0
    for k = 1, #flat, 4 do widest = math.max(widest, math.abs(flat[k])) end
    t.near(widest, 20, 1e-6)
    t.ok(#flat / 16 > 4, "the rectangle's four sides, then the hole's pieces")
    -- The hole is a hole: the outline extruded holds the plate's area less the hole's.
    t.near(bs.Solid.extrude(profiles[1], XY, 1):mass().volume, 40 * 30 - pi * 25, 0.5)
  end)

  t.test("rail revolve scales a tube round an elliptic rail", function()
    -- The full circle as nine rational quadratic points.
    local function circle(centre, x, y, r)
      local h = math.sqrt(0.5)
      local rows = { { 1, 0, 1 }, { 1, 1, h }, { 0, 1, 1 }, { -1, 1, h }, { -1, 0, 1 }, { -1, -1, h }, { 0, -1, 1 }, { 1, -1, h }, { 1, 0, 1 } }
      local pts, weights = {}, {}
      for i, row in ipairs(rows) do
        pts[i] = { centre[1] + r * (row[1] * x[1] + row[2] * y[1]), centre[2] + r * (row[1] * x[2] + row[2] * y[2]),
          centre[3] + r * (row[1] * x[3] + row[2] * y[3]) }
        weights[i] = row[3]
      end
      return bs.NurbsCurve.new(pts, 2, weights, { 0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1 })
    end
    local tube = circle({ 3, 0, 0 }, { 1, 0, 0 }, { 0, 0, 1 }, 1)
    local rail = circle({ 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, 6)
    local surface = bs.NurbsSurface.rail_revolve(tube, rail, { 0, 0, 0, 0, 0, 1 })
    t.eq(surface.fit_error, nil)
    local sheet = bs.Solid.rail_revolve(tube, rail, { { 0, 0, 0 }, { 0, 0, 1 } })
    local body = bs.Solid.rail_revolve(tube, rail, { 0, 0, 0, 0, 0, 1 }, false, true)
    -- The torus 3 / 1 scaled 1.5 across the axis: 1.5^2 of 2 pi^2 R r^2.
    local want = 2 * pi ^ 2 * 3 * 2.25
    t.near(body:mass().volume, want, 1e-6 * want, "the body's volume")
    t.eq(sheet.face_count, 1)
    t.raises(function()
      bs.Solid.rail_revolve(bs.NurbsCurve.new({ { 4, 0, -1 }, { 4, 0, 1 } }, 1), rail, { 0, 0, 0, 0, 0, 1 }, false, true)
    end, "^rail_revolve: a solid wants a closed profile")
    t.raises(function() bs.NurbsSurface.rail_revolve(tube, rail, { 0, 0, 0, 0, 0, 0 }) end, "^nurbs_surface_rail_revolve: ")
  end)

  t.test("a box spins to a rectangle exactly", function()
    local box = bs.Solid.cuboid(1, 1, 1):translate(1.5, 0, 0.5)
    local spun = bs.spun_profile({ box }, { 0, 0, 0, 0, 0, 1 }, { 1, 0, 0 })
    t.eq(#spun.profiles, 1)
    t.eq(spun.fitted, 0)
    t.eq(spun.deviation, 0)
    t.near(spun.profiles[1]:area_properties().area, math.sqrt(4.25) - 1, 1e-10, "the rectangle's area")
    t.raises(function() bs.spun_profile({ box }, { 0, 0, 0, 0, 0, 1 }, { 0, 0, 3 }) end, "^spun_profile: the direction runs along the axis")
    t.raises(function() bs.spun_profile({}, { 0, 0, 0, 0, 0, 1 }, { 1, 0, 0 }) end, "^spun_profile: no solids")
  end)

  t.test("svg draws hidden lines removed or dashed", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local el = math.atan(1 / math.sqrt(2))
    local function group(svg, id)
      local start = svg:find('<g id="' .. id .. '"', 1, true)
      if not start then return nil end
      local stop = svg:find("</g>", start, true)
      return svg:sub(start, stop)
    end
    local removed = bs.write_svg_text({ cube }, { az = math.pi / 4, el = el, hidden = "removed" })
    local drawn = bs.write_svg_text({ cube }, { az = math.pi / 4, el = el })
    t.ok(group(removed, "solid-0") ~= nil)
    t.eq(group(removed, "solid-0-hidden"), nil)
    -- Removed leaves the three hidden edges out of the solid's own group.
    t.ok(group(removed, "solid-0") ~= group(drawn, "solid-0"))
    local dashed = bs.write_svg_text({ cube }, { az = math.pi / 4, el = el, hidden = "dashed" })
    local hidden = group(dashed, "solid-0-hidden")
    t.ok(hidden ~= nil and hidden:find("stroke-dasharray", 1, true) ~= nil)
    local _, moves = hidden:gsub("M", "")
    t.eq(moves, 3)
    t.raises(function() bs.write_svg_text({ cube }, { hidden = "faint" }) end, "hidden")
  end)

  t.test("a page writes R2000 DXF that reads back as its profiles", function()
    local cube = bs.Solid.cuboid(10, 10, 10)
    local plate = bs.Profile.rect(40, 20)
    local page = bs.Page("mm")
    t.ok(getmetatable(page) == bs.Page)
    page:add_view(bs.hlr({ cube }, { direction = { -1, -1, -1 } }), { 50, 50 }, 2)
    t.eq(page.entity_count, 12)
    page:add_profile(plate, { 150, 50 }, "parts"):add_hatch(plate, "ANSI31", 0, 1, { 150, 50 })
      :add_text("PLATE", { 150, 30 }, 3.5, 0, "center")
    t.eq(page.entity_count, 15)
    local dxf = page:dxf()
    local header = "  0\nSECTION\n  2\nHEADER\n  9\n$ACADVER\n  1\nAC1015\n"
    t.eq(dxf:sub(1, #header), header)
    t.eq(dxf, page:dxf())
    for _, layer in ipairs({ "visible", "hidden", "parts", "hatch", "text" }) do
      t.ok(dxf:find("\n  8\n" .. layer .. "\n", 1, true) ~= nil, layer)
    end
    local svg = page:svg()
    t.ok(svg:find("<svg", 1, true) ~= nil and svg:find("PLATE", 1, true) ~= nil)

    -- The rectangle alone round-trips: one profile, where it was put.
    local back = bs.dxf_profiles(bs.Page("mm"):add_profile(plate, { 150, 50 }):dxf())
    t.eq(#back, 1)
    local flat = back[1]:beziers()
    local lo_x, lo_y, hi_x, hi_y = math.huge, math.huge, -math.huge, -math.huge
    for k = 1, #flat, 4 do
      lo_x, lo_y = math.min(lo_x, flat[k]), math.min(lo_y, flat[k + 1])
      hi_x, hi_y = math.max(hi_x, flat[k]), math.max(hi_y, flat[k + 1])
    end
    t.near(lo_x, 130, 1e-6)
    t.near(lo_y, 40, 1e-6)
    t.near(hi_x, 170, 1e-6)
    t.near(hi_y, 60, 1e-6)
    t.raises(function() bs.dxf_profiles("not a DXF file") end, "dxf_profiles: line ")
    t.raises(function() page:add_hatch(plate, "BRICK") end, "page_add_hatch: pattern")
    page:close()
    t.raises(function() return page.entity_count end, "page: closed")
  end)

  t.test("a drawing file reads a DXF: layers, skipped, layouts, svg, dxf and profiles", function()
    local tokens = { "0", "SECTION", "2", "ENTITIES", "0", "LWPOLYLINE", "8", "WALLS", "90", "4", "70", "1",
      "10", "0", "20", "0", "10", "2", "20", "0", "10", "2", "20", "2", "10", "0", "20", "2",
      "0", "POINT", "8", "Defpoints", "10", "1", "20", "1", "0", "ENDSEC", "0", "EOF" }
    local file = bs.DrawingFile.from_bytes(table.concat(tokens, "\n") .. "\n")
    t.eq(file.entity_count, 1)
    t.eq(table.concat(file.layers, ","), "0,WALLS")
    t.eq(file.skipped["on a layer that does not plot"], 1)
    local n = 0
    for _ in pairs(file.skipped) do n = n + 1 end
    t.eq(n, 1)
    t.eq(table.concat(file.layouts, ","), "Model")
    t.eq(#file.images, 0)
    t.eq(#file:profiles(), 1)
    t.eq(file:svg(), file:svg("Model"))
    t.ok(file:svg():find("<svg", 1, true) ~= nil)
    t.ok(file:dxf():find("LWPOLYLINE", 1, true) ~= nil)
    t.raises(function() file:svg("Sheet9") end, "drawing_file_svg: no layout \"Sheet9\"")
    t.raises(function() bs.DrawingFile.from_bytes("not a drawing") end, "drawing_file_read: DXF")
    file:close()
    file:close()
    t.ok(file.closed)
    t.raises(function() return file.entity_count end, "drawing_file: closed")
  end)

  -- ---- animation tracks, at parity with the Python reference's test_animation_*

  do
    local IDENTITY = { { 1, 0, 0, 0 }, { 0, 1, 0, 0 }, { 0, 0, 1, 0 }, { 0, 0, 0, 1 } }

    -- Point `p` through the column-major placement `m` (`m[col][row]`).
    local function moved(m, p)
      local q, out = { p[1], p[2], p[3], 1 }, {}
      for row = 1, 3 do
        local s = 0
        for col = 1, 4 do s = s + m[col][row] * q[col] end
        out[row] = s
      end
      return out
    end

    local function flat(m)
      local out = {}
      for c = 1, #m do
        for r = 1, #m[c] do out[#out + 1] = m[c][r] end
      end
      return out
    end

    t.test("animation: the turntable through rotate", function()
      local a = bs.Animation()
      t.eq(getmetatable(a), bs.Animation)
      t.eq(a:count(), 0)
      t.eq(a.duration, 0)
      t.eq(#a.targets, 0)
      t.eq(#a:values_at(1.0), 0)
      local k = a:rotate("nut", { { 0, 0 }, { 4, 2 * math.pi } }, { pivot = { 1, 2, 0 } })
      t.eq(k, 0)
      t.eq(a:count(), 1)
      t.eq(a.targets[1], "nut")
      t.eq(a.duration, 4)
      local m = a:placement_at("nut", 1.0)
      t.eq(#m, 4)
      for c = 1, 4 do t.eq(#m[c], 4) end
      t.ok(all_near(moved(m, { 2, 2, 0 }), { 1, 3, 0 }, 1e-12), "a quarter turn about the pivot")
      t.ok(all_near(flat(a:placement_at(0, 1.0)), flat(m), 0), "by name or by index")
      t.ok(all_near(flat(a:placement_at("nut", 4.0)), flat(IDENTITY), 1e-12), "a full turn is the identity")
      t.near(a:value_at(0, 1.0), math.pi / 2, 1e-9)
      t.eq(type(a:value_at(0, 1.0)), "number")
      local tr = a:track(0)
      t.eq(tr.channel, "rotate")
      t.eq(tr.mode, "linear")
      t.ok(same(tr.pivot, { 1, 2, 0 }) and same(tr.axis, { 0, 0, 1 }), "pivot and axis read back")
      -- a target with no placement track answers the identity
      a:colour("lamp", { { 0, { 1, 0, 0 } } })
      t.ok(all_near(flat(a:placement_at("lamp", 2.0)), flat(IDENTITY), 0))
      fails(function() a:placement_at("nobody", 0.0) end, "^animation: no target nobody$")
      -- translate and scale, composed T * R * S
      a:translate("box", { { 0, { 0, 0, 0 } }, { 2, { 10, 0, 0 } } })
      a:scale("box", { { 0, { 2, 2, 2 } } }, { pivot = { 1, 0, 0 } })
      t.ok(all_near(moved(a:placement_at("box", 1.0), { 2, 0, 0 }), { 8, 0, 0 }, 1e-12), "T * S")
      -- a tracks's axis: a quarter turn about x takes y to z
      a:rotate("arm", { { 0, 0 }, { 1, math.pi / 2 } }, { axis = { 2, 0, 0 } })
      t.ok(all_near(moved(a:placement_at("arm", 1.0), { 0, 1, 0 }), { 0, 0, 1 }, 1e-12), "the axis is normalised")
      a:close()
    end)

    t.test("animation: a track reads back every field", function()
      local a = bs.Animation()
      t.eq(a:value("dial", { { 0, { 1, 2 } }, { 1, { 3, 5 } }, { 3, { 8, 13 } } }, "cubic"), 0)
      t.eq(a:colour("lamp", { { 0.5, { 1, 0, 0 } }, { 2, { 0, 0.5, 1 } } }), 1)
      local tr = a:track(0)
      t.eq(getmetatable(tr), bs.AnimationTrack)
      t.eq(tr.target, "dial")
      t.eq(tr.channel, "value")
      t.eq(tr.mode, "cubic")
      t.eq(tr.dimension, 2)
      t.ok(same(tr.times, { 0, 1, 3 }), "times")
      t.ok(#tr.values == 3 and same(tr.values[1], { 1, 2 }) and same(tr.values[2], { 3, 5 }) and same(tr.values[3], { 8, 13 }),
        "values, a list a key")
      t.ok(same(tr.pivot, { 0, 0, 0 }) and same(tr.axis, { 0, 0, 1 }), "the default pivot and axis")
      local lamp = a:track(1)
      t.eq(lamp.target, "lamp")
      t.eq(lamp.channel, "colour")
      t.eq(lamp.dimension, 3)
      t.ok(same(lamp.values[1], { 1, 0, 0 }) and same(lamp.values[2], { 0, 0.5, 1 }), "colour keys")
      a:visible("lamp", { { 0, 1 }, { 2, 0 } })
      local vis = a:track(2)
      t.eq(vis.dimension, 1)
      t.ok(same(vis.values, { 1, 0 }), "dimension 1 reads numbers")
      t.eq(vis.mode, "nearest")
      t.ok(vis == a:track(2), "a track is equal to another by value")
      t.ok(vis ~= a:track(1), "and unequal when a field differs")
      t.ok(same(a.targets, { "dial", "lamp" }), "targets in order of first appearance")
      t.eq(a.duration, 3)
      fails(function() a:track(9) end, "^animation_track_target: track 9 is not below 3")
      a:close()
    end)

    t.test("animation: values_at shapes", function()
      local a = bs.Animation()
      a:value("speed", { { 0, 0 }, { 2, 4 } })
      a:translate("box", { { 0, { 0, 0, 0 } }, { 2, { 2, 4, 6 } } })
      a:ghost("box", { { 0, 0 }, { 1, 1 } })
      local v = a:values_at(1.0)
      t.eq(#v, 3)
      t.eq(type(v[1]), "number")
      t.near(v[1], 2.0, 1e-12)
      t.eq(type(v[2]), "table")
      t.ok(all_near(v[2], { 1, 2, 3 }, 1e-12), "the translate track is a list of 3")
      t.eq(type(v[3]), "number")
      t.eq(v[3], 1)
      for k = 0, 2 do
        local one = a:value_at(k, 1.0)
        if type(one) == "table" then
          t.ok(same(v[k + 1], one), "values_at is value_at, track " .. k)
        else
          t.eq(v[k + 1], one)
        end
      end
      a:close()
    end)

    t.test("animation: nearest holds, and the modes differ on uneven keys", function()
      local a = bs.Animation()
      a:value("step", { { 0, 0 }, { 2, 10 }, { 3, 20 } }, "nearest")
      local got, ts = {}, { -1, 0, 1.99, 2, 2.5, 3, 9 }
      for i = 1, #ts do got[i] = a:value_at(0, ts[i]) end
      t.ok(same(got, { 0, 0, 0, 10, 10, 20, 20 }), "a hold: a key takes effect at its time")
      -- visible and ghost hold whatever mode was asked, and read the mode back as given
      a:add_track("flag", "visible", { { 0, 0 }, { 1, 1 } }, "linear")
      t.eq(a:value_at(1, 0.9), 0)
      t.eq(a:track(1).mode, "linear")
      local keys = { { 0, 0 }, { 1, 1 }, { 3, 0 } }
      local cubic, catmull = a:value("c", keys, "cubic"), a:value("r", keys, "catmull_rom")
      local cosine = a:value("o", { { 0, 0 }, { 2, 10 } }, "cosine")
      t.near(a:value_at(cubic, 2.0), 0.625, 1e-12)
      t.near(a:value_at(catmull, 2.0), 0.5625, 1e-12)
      t.near(a:value_at(cosine, 0.5), 10 * (1 - math.cos(pi / 4)) / 2, 1e-12)
      t.eq(a:track(cubic).mode, "cubic")
      t.eq(a:track(catmull).mode, "catmull_rom")
      t.eq(a:track(cosine).mode, "cosine")
      a:close()
    end)

    t.test("animation: refusals, and a refused call leaves the animation as it was", function()
      local a = bs.Animation()
      fails(function() a:add_track("x", "spin", { { 0, 1 } }) end,
        "^animation: channel spin is not one of translate, rotate, scale, visible, colour, ghost, value, eye, look$")
      fails(function() a:add_track("x", "value", { { 0, 1 } }, "x") end,
        "^animation: mode x is not one of nearest, linear, cosine, cubic, catmull_rom$")
      fails(function() a:value("x", { { 0, { 1, 2 } }, { 1, { 1, 2, 3 } } }) end, "^animation: key values differ in length$")
      fails(function() a:value("x", { { 0, 0 }, { 1.5, 1 }, { 1, 2 } }) end,
        "^animation_add_track: times must increase: key 2 at 1 after 1%.5")
      fails(function() a:translate("x", { { 0, 1 } }) end, "^animation_add_track: ")
      fails(function() a:rotate("x", { { 0, 0 } }, { axis = { 0, 0, 0 } }) end, "^animation_set_pivot: the axis is too short$")
      t.eq(a:count(), 0)
      local k = a:value("x", { { 0, 0 } })
      fails(function() a:set_pivot(k, { 0, 0, 0 }) end, "^animation_set_pivot: track 0 is value: only rotate and scale have a pivot")
      fails(function() a:value_at(k, 0 / 0) end, "^animation_track_value_at: t NaN is not finite")
      a:value("y", { { 0, 1 } })
      fails(function() a:value_at(9, 0.0) end, "^animation_track_value_at: track 9 is not below 2$")
      fails(function() a:track(2) end, "^animation_track_target: track 2 is not below 2$")
      -- a pivot or axis not 3 numbers is refused before the track is added
      fails(function() a:rotate("r", { { 0, 0 } }, { pivot = { 1, 2 } }) end, "^animation: pivot is 2 numbers, not 3$")
      fails(function() a:rotate("r", { { 0, 0 } }, { axis = { 0, 0, 1, 0 } }) end, "^animation: axis is 4 numbers, not 3$")
      fails(function() a:scale("s", { { 0, { 1, 1, 1 } } }, { pivot = { 1, 2 } }) end, "^animation: pivot is 2 numbers, not 3$")
      t.eq(a:count(), 2)
      t.ok(same(a.targets, { "x", "y" }), "a refused pivot leaves no stray track")
      a:close()
    end)

    t.test("animation: a camera from eye and look tracks", function()
      local a = bs.Animation()
      t.eq(a:camera_at(0.0), nil)
      t.eq(a:eye("camera", { { 0, { 0, -10, 2 } }, { 2, { 4, -10, 2 } } }), 0)
      t.eq(a:camera_at(0.5), nil)
      t.eq(a:look("camera", { { 0, { 0, 0, 1 } } }, "nearest"), 1)
      local eye, look = a:camera_at(0.5)
      t.ok(same(eye, { 1, -10, 2 }) and same(look, { 0, 0, 1 }), "exact at t 0.5")
      t.eq((a:camera_at(1.5))[1], 3)
      t.eq(a:track(0).channel, "eye")
      t.eq(a:track(0).dimension, 3)
      t.eq(a:track(1).channel, "look")
      fails(function() a:camera_at(0 / 0) end, "^animation_camera_at: t NaN is not finite")
      a:close()
    end)

    t.test("animation: a camera path along a curve", function()
      local line = bs.NurbsCurve({ { 0, 0, 1 }, { 10, 0, 1 } }, 1, nil, { 0, 0, 1, 1 })
      local a = bs.Animation()
      t.eq(a:camera_path("camera", line, 1, 5, 5, 0.2), 0)
      t.eq(a:count(), 2)
      t.eq(a:track(0).channel, "eye")
      t.eq(a:track(1).channel, "look")
      local eye, look = a:camera_at(2)
      t.ok(all_near(eye, { 2.5, 0, 1 }, 1e-9) and all_near(look, { 4.5, 0, 1 }, 1e-9), "a quarter of the way")
      eye, look = a:camera_at(5)
      t.ok(all_near(eye, { 10, 0, 1 }, 1e-9) and all_near(look, { 12, 0, 1 }, 1e-9), "past the end along the tangent")
      fails(function() a:camera_path("other", line, 2, 1, 5) end, "the end 1 is not after the start 2")
      fails(function() a:camera_path("other", line, 0, 1, 5, 0, "x") end, "^animation: mode x is not one of")
      t.eq(a:count(), 2)
      t.eq(a:camera_path("eye_only", line, 0, 1, 3), 2)
      t.eq(a:count(), 3)
      a:close()
    end)

    t.test("animation: a clone is independent, and close twice is a no-op", function()
      local a = bs.Animation()
      a:translate("box", { { 0, { 0, 0, 0 } }, { 1, { 1, 0, 0 } } })
      local b = a:clone()
      b:value("dial", { { 0, 5 }, { 7, 6 } })
      t.eq(a:count(), 1)
      t.eq(b:count(), 2)
      t.eq(a.duration, 1)
      t.eq(b.duration, 7)
      t.ok(same(a.targets, { "box" }) and same(b.targets, { "box", "dial" }), "targets")
      t.eq(a.closed, false)
      a:close()
      t.eq(b:track(0).target, "box")
      a:close()
      t.eq(a.closed, true)
      t.eq(tostring(a), "Animation(closed)")
      fails(function() return a:count() end, "animation: closed")
      fails(function() return a:values_at(0.0) end, "^animation: closed$")
      fails(function() return a.duration end, "^animation: closed$")
      b:close()
    end)
  end

  -- the profile toolkit: every figure below is worked out by hand in the spec
  -- (docs/superpowers/specs/2026-11-16-profile-2d-toolkit-design.md); Python's
  -- test_profile_union_difference_and_regions_are_exact and its three siblings
  do
    local function area(p) return p:area_properties().area end
    local function sides(p) return #p:beziers() / 16 end   -- a straight-sided profile: one Bezier a side

    t.test("the profile toolkit: union, difference and regions are exact", function()
      local a = bs.Profile.rect(10, 10)
      local b = a:translate(5, 5)
      local u = a:union(b)
      t.eq(#u, 1)
      t.near(area(u[1]), 175, 1e-9, "union")
      local d = a:difference(b)
      t.eq(#d, 1)
      t.near(area(d[1]), 75, 1e-9, "difference")
      local ring = bs.Profile.circle(5):difference(bs.Profile.circle(2))[1]
      t.near(area(ring), 21 * pi, 21 * pi * 1e-9, "ring")
      local regions = bs.Profile.regions({ a, b })
      local areas = {}
      for i, r in ipairs(regions) do areas[i] = area(r) end
      table.sort(areas)
      t.ok(all_near(areas, { 25, 75, 75 }, 1e-9), "region areas " .. table.concat(areas, ", "))
      local shared = regions[1]
      for _, r in ipairs(regions) do if area(r) < area(shared) then shared = r end end
      t.eq(shared:relationship(a), "a_inside_b")
      t.eq(shared:relationship(b), "a_inside_b")
    end)

    t.test("the profile toolkit: containment, relationship and deviation", function()
      local sq = bs.Profile.rect(10, 10)
      t.eq(sq:contains({ 0, 0 }), "inside")
      t.eq(sq:contains({ 5, 0 }), "on")
      t.eq(sq:contains({ 6, 0 }), "outside")
      t.eq(sq:relationship(sq:translate(20, 0)), "disjoint")
      t.eq(sq:relationship(sq:translate(10, 0)), "touching")
      t.eq(sq:relationship(sq:translate(5, 0)), "overlapping")
      t.eq(bs.Profile.circle(2):relationship(sq), "a_inside_b")
      t.eq(sq:relationship(bs.Profile.circle(2)), "b_inside_a")
      t.eq(sq:relationship(bs.Profile.rect(10, 10)), "equal")
      local dev = bs.Profile.circle(5):deviation(bs.Profile.circle(6), 1e-6)
      t.eq(getmetatable(dev), bs.Deviation)
      t.near(dev.max_distance, 1, 1e-6, "circles max")
      t.near(dev.min_distance, 1, 1e-6, "circles min")
      dev = sq:deviation(bs.Profile.circle(5), 1e-6)
      t.near(dev.max_distance, 5 * math.sqrt(2) - 5, 1e-6, "square max")
      t.near(dev.min_distance, 0, 1e-6, "square min")
      t.eq(#dev.max_a, 2)
      t.near(math.sqrt(dev.max_a[1] ^ 2 + dev.max_a[2] ^ 2), 5 * math.sqrt(2), 1e-5, "the farthest point is a corner")
      t.raises(function() return sq:contains({ 0 / 0, 0 }) end, "^profile_contains: ")
    end)

    t.test("the profile toolkit: offset corner and end styles", function()
      local sq = bs.Profile.rect(10, 10)
      t.near(area(sq:offset(1, 1e-3, "sharp")[1]), 144, 144e-9, "sharp")
      t.near(area(sq:offset(1, 1e-3, "chamfer")[1]), 142, 142e-9, "chamfer")
      t.near(area(sq:offset(1, 1e-3, "smooth")[1]), 144 - 4 / 6, (144 - 4 / 6) * 1e-6, "smooth")
      t.near(area(sq:offset(1, 1e-3, "round")[1]), 140 + pi, (140 + pi) * 1e-4, "round")
      local line = bs.Profile.polyline({ { 0, 0 }, { 10, 0 } })
      t.near(area(line:offset_open(1, 1e-3, "round", "flat")[1]), 20, 20e-9, "flat ends")
      t.near(area(line:offset_open(1, 1e-3, "round", "round")[1]), 20 + pi, (20 + pi) * 1e-4, "round ends")
      local bz = line:offset_open(1, 1e-3)[1]:beziers()   -- x y z w per control point
      t.ok(#bz > 0, "the one-sided offset has a side")
      for i = 2, #bz, 4 do t.near(bz[i] / bz[i + 2], -1, 1e-6, "the one-sided offset runs right of travel") end
      local err = tostring(t.raises(function() return sq:offset(1, 0.01, "mitre") end, "^offset: corner must be one of"))
      t.eq(err, "offset: corner must be one of 'round', 'sharp', 'smooth', 'chamfer', not 'mitre'")
      t.raises(function() return line:offset_open(1, 0.01, "round", "square") end, "^offset_open: end must be one of")
    end)

    t.test("the profile toolkit: polyline tools, closing and the seam", function()
      local zig = bs.Profile.polyline({ { 0, 0 }, { 1, 0.001 }, { 2, 0 }, { 3, 0.001 }, { 4, 0 }, { 4, 4 }, { 0, 4 } }, true)
      t.eq(sides(zig:reduce_segments(0.01)), 4)
      t.eq(sides(zig:reduce_segments(0.0001)), 7, "a tolerance under the wiggle keeps every vertex")
      local colinear = bs.Profile.polyline({ { 0, 0 }, { 2, 0 }, { 4, 0 }, { 4, 4 }, { 0, 4 } }, true)
      t.eq(sides(colinear:merge_colinear(1e-9)), 4)
      t.eq(#bs.Profile.rect(10, 10):break_at_kinks(0.1), 4)
      t.eq(#bs.Profile.circle(3):break_at_kinks(0.1), 1)
      t.eq(bs.Profile.rect(4, 2):is_convex(), true)
      t.eq(bs.Profile.polygon({ { 0, 0 }, { 4, 0 }, { 4, 4 }, { 2, 1 }, { 0, 4 } }):is_convex(), false)
      t.eq(colinear:is_convex(), true)
      t.eq(colinear:is_convex(true), false)
      local gap = bs.Profile.polyline({ { 0, 0 }, { 4, 0 }, { 4, 4 }, { 0, 4 }, { 0, 0.0005 } })
      t.near(area(gap:make_closed(0.001)), 16, 0.01, "closed")
      t.raises(function() return gap:make_closed(1e-5) end, "^profile_make_closed: the ends are 0%.0005 apart")
      local seamed = bs.Profile.rect(10, 10):with_seam({ 0, -5 })
      local start = seamed:beziers()
      t.near(start[1], 0, 1e-9, "seam x")
      t.near(start[2], -5, 1e-9, "seam y")
      t.near(area(seamed), 100, 1e-9, "seamed area")
      t.eq(sides(seamed), 5)
    end)
  end

  -- ---- the NURBS toolbox: knots inserted, refined and removed on a quarter circle, the forms
  -- (reparametrised, non-rational, compatible, uniform), Greville and periodic, directions, the
  -- mean and the conic kinds; a Hermite surface's knots, elevation, extension and second
  -- derivatives against the bicubic it reproduces, and a quarter cylinder's curvature -- every
  -- figure a closed form worked by hand, not read back through the wrapper.
  do
    local R = math.sqrt(2) / 2
    local QUARTER = { { 2, 0, 0 }, { 2, 2, 0 }, { 0, 2, 0 } }
    local function quarter() return bs.NurbsCurve(QUARTER, 2, { 1, R, 1 }) end
    local function line(a, b) return bs.NurbsCurve({ a, b }, 1) end

    t.test("nurbs toolbox: knots inserted, removed and refined on a quarter circle", function()
      local q = quarter()
      local k = q:insert_knot(0.5)
      t.ok(all_near(k.knots, { 0, 0, 0, 0.5, 1, 1, 1 }, 1e-14), "inserted knots")
      t.ok(all_near(k.control_points[2], { 2, 2 * math.sqrt(2) - 2, 0 }, 1e-14), "control point 1")
      t.near(k.weights[2], (2 + math.sqrt(2)) / 4, 1e-14, "weight 1")
      for _, at in ipairs({ 0, 0.2, 0.5, 0.77, 1 }) do
        t.ok(all_near(q:point(at), k:point(at), 1e-14), "the same curve at " .. at)
      end
      local back, removed = k:remove_knot(0.5, 1, 1e-9)
      t.eq(removed, 1)
      t.eq(getmetatable(back), bs.NurbsCurve)
      t.ok(all_near(back.control_points[2], { 2, 2, 0 }, 1e-12), "control point 1 back")
      t.near(back.weights[2], R, 1e-12, "weight 1 back")
      local corner = bs.NurbsCurve({ { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 } }, 1)
      local kept, none = corner:remove_knot(0.5, 1, 1e-6)
      t.eq(none, 0)
      t.eq(#kept.control_points, 3)
      t.ok(all_near(q:refine_knots({ 0.25, 0.5, 0.75 }).knots, { 0, 0, 0, 0.25, 0.5, 0.75, 1, 1, 1 }, 1e-14), "refined")
      local e = t.raises(function() q:insert_knot(0.5, 3) end, "^nurbs_curve_knot_inserted: ")
      t.ok(is_build_error(e), "a refusal is a BuildError")
      t.raises(function() q:refine_knots(0.5) end, "^nurbs_curve_knots_refined: expected a list of numbers")
    end)

    t.test("nurbs toolbox: reparametrised, non-rational, compatible and uniform", function()
      local q = quarter()
      local r = q:reparametrize(10, 20)
      t.ok(all_near(r.domain, { 10, 20 }, 1e-14), "the domain")
      t.ok(all_near(r:point(15), q:point(0.5), 1e-14), "point(15)")
      t.ok(all_near(q:non_rational():point(0.5), { 1.5, 1.5, 0 }, 1e-14), "non-rational")
      local straight = bs.NurbsCurve({ { 0, 0, 1 }, { 4, 0, 1 } }, 1, nil, { 3, 3, 5, 5 })
      local both = bs.NurbsCurve.make_compatible({ q, straight })
      t.eq(#both, 2)
      t.eq(both[1].degree, 2)
      t.eq(both[2].degree, 2)
      t.ok(all_near(both[1].domain, { 0, 1 }, 1e-14) and all_near(both[2].domain, { 0, 1 }, 1e-14), "the domains")
      t.ok(all_near(both[1].knots, both[2].knots, 0), "equal knots")
      t.ok(all_near(both[1]:point(0.5), q:point(0.5), 1e-14), "the arc is unchanged")
      t.ok(all_near(both[2]:point(0.25), { 1, 0, 1 }, 1e-14), "the line is unchanged")
      t.raises(function() bs.NurbsCurve.make_compatible({}) end, "^nurbs_curve_compatible: ")
      local pts = {}
      for i = 0, 5 do pts[i + 1] = { i, i % 2, 0 } end
      local cubic = bs.NurbsCurve(pts, 3, nil, { 0, 0, 0, 0, 0.1, 0.9, 1, 1, 1, 1 })
      t.ok(all_near(cubic:make_uniform().knots, { 0, 0, 0, 0, 1 / 3, 2 / 3, 1, 1, 1, 1 }, 1e-14), "uniform")
    end)

    t.test("nurbs toolbox: Greville parameters and points, a periodic square", function()
      local pts = {}
      for i = 0, 5 do pts[i + 1] = { i, i % 2, 0 } end
      local cubic = bs.NurbsCurve(pts, 3, nil, { 0, 0, 0, 0, 1, 2, 3, 3, 3, 3 })
      t.ok(all_near(cubic:greville_parameters(), { 0, 1 / 3, 1, 2, 8 / 3, 3 }, 1e-14), "greville parameters")
      local at = cubic:greville_points()
      t.eq(#at, 6)
      t.ok(all_near(at[2], cubic:point(1 / 3), 1e-14) and all_near(at[6], { 5, 1, 0 }, 1e-14), "greville points")
      local square = bs.NurbsCurve({ { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 } }, 3)
      local p = square:periodic(false)
      t.eq(#p.control_points, 7)
      t.ok(all_near(p.domain, { 0, 4 }, 1e-14), "the domain")
      t.ok(all_near(p:point(0), { 5 / 6, 1 / 6, 0 }, 1e-14), "point(0)")
      t.ok(square:periodic().is_closed, "smooth is closed")
    end)

    t.test("nurbs toolbox: directions, lined up, the mean and the conic kinds", function()
      local a = line({ 0, 0, 0 }, { 10, 0, 0 })
      local b = line({ 0, 1, 0 }, { 10, 1, 0 })
      t.eq(a:directions_match(b), true)
      t.eq(a:directions_match(b:reverse()), false)
      local turned = b:reverse():lined_up_with(a)
      t.ok(all_near(turned:point(0), { 0, 1, 0 }, 1e-14), "lined up runs with a")
      local q = quarter()
      local big = bs.NurbsCurve({ { 4, 0, 0 }, { 4, 4, 0 }, { 0, 4, 0 } }, 2, { 1, R, 1 }):reverse()
      local m = q:mean(big)
      for i = 0, 10 do
        local p = m:point(i / 10)
        t.near(math.sqrt(p[1] * p[1] + p[2] * p[2] + p[3] * p[3]), 3, 1e-12, "the mean at " .. i / 10)
      end
      t.eq(q:conic_type(1e-6), "circle")
      t.eq(q:elevate(3):conic_type(1e-6), "circle")
      t.eq(bs.NurbsCurve({ { 4, 0, 0 }, { 4, 2, 0 }, { 0, 2, 0 } }, 2, { 1, R, 1 }):conic_type(1e-6), "ellipse")
      t.eq(bs.NurbsCurve(QUARTER, 2, { 1, 2, 1 }):conic_type(1e-6), "hyperbola")
      t.eq(q:non_rational():conic_type(1e-6), "parabola")
      t.eq(a:conic_type(1e-6), nil)
    end)

    -- f(u, v) = (u, v, u^2 v + u v^3): bicubic, so the Hermite surface reproduces it exactly.
    local function f(u, v) return { u, v, u * u * v + u * v * v * v } end
    local function hermite()
      local us, vs = { 0, 0.5, 2 }, { 0, 1, 1.5 }
      local points, du, dv, twists = {}, {}, {}, {}
      for _, u in ipairs(us) do
        for _, v in ipairs(vs) do
          points[#points + 1] = f(u, v)
          du[#du + 1] = { 1, 0, 2 * u * v + v * v * v }
          dv[#dv + 1] = { 0, 1, u * u + 3 * u * v * v }
          twists[#twists + 1] = { 0, 0, 2 * u + 3 * v * v }
        end
      end
      return bs.NurbsSurface.hermite(us, vs, points, du, dv, twists)
    end

    t.test("nurbs toolbox: a Hermite surface, its knots, elevation, extension and derivatives", function()
      local s = hermite()
      t.ok(same(s.counts, { 6, 6 }), "counts")
      t.ok(all_near(s:knots("u"), { 0, 0, 0, 0, 0.5, 0.5, 2, 2, 2, 2 }, 1e-14), "u knots")
      t.ok(all_near(s:knots("v"), { 0, 0, 0, 0, 1, 1, 1.5, 1.5, 1.5, 1.5 }, 1e-14), "v knots")
      t.eq(#s:control_points(), 36)
      t.ok(all_near(s:weights(), { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1 }, 0), "weights")
      t.ok(all_near(s:point_at(1.3, 0.7), f(1.3, 0.7), 1e-13), "point_at")
      local p, su, sv, suu, suv, svv = s:second_derivatives(1.3, 0.7)
      t.ok(all_near(p, f(1.3, 0.7), 1e-12), "S")
      t.ok(all_near(su, { 1, 0, 2 * 1.3 * 0.7 + 0.7 ^ 3 }, 1e-12), "Su")
      t.ok(all_near(sv, { 0, 1, 1.3 ^ 2 + 3 * 1.3 * 0.7 ^ 2 }, 1e-12), "Sv")
      t.ok(all_near(suu, { 0, 0, 2 * 0.7 }, 1e-12), "Suu")
      t.ok(all_near(suv, { 0, 0, 2 * 1.3 + 3 * 0.7 * 0.7 }, 1e-12), "Suv")
      t.ok(all_near(svv, { 0, 0, 6 * 1.3 * 0.7 }, 1e-12), "Svv")
      local e = s:elevate("u")
      t.ok(e.degree_u == 4 and e.degree_v == 3, tostring(e))
      t.ok(all_near(e:point_at(1.3, 0.7), f(1.3, 0.7), 1e-12), "elevated: the same points")
      local ins = s:insert_knot("u", 1.0)
      t.ok(same(ins.counts, { 7, 6 }), "inserted counts")
      t.ok(same(s:refine_knots("v", { 0.25, 1.25 }).counts, { 6, 8 }), "refined counts")
      local back, removed = ins:remove_knot("u", 1.0, 1, 1e-9)
      t.eq(removed, 1)
      t.ok(same(back.counts, { 6, 6 }), "removed counts")
      local x = s:extend("u_end", 0.5)
      t.ok(x.domain[1][2] > 2, "the u domain grew")
      t.ok(all_near(x:point_at(1.3, 0.7), s:point_at(1.3, 0.7), 1e-12), "extended: the same point")
      t.raises(function() s:knots("w") end, '^nurbs_surface_knots: direction is "u" or "v", not ')
      t.raises(function() s:extend("u_middle", 1) end, '^nurbs_surface_extended: side is "u_start"')
      t.raises(function() bs.NurbsSurface.hermite({ 0, 1 }, { 0, 1 }, {}, {}, {}, {}) end,
        "^nurbs_surface_hermite: points: expected 4 points, got 0$")
    end)

    t.test("nurbs toolbox: a quarter cylinder's curvature", function()
      local net = { { 2, 0, 0 }, { 2, 0, 5 }, { 2, 2, 0 }, { 2, 2, 5 }, { 0, 2, 0 }, { 0, 2, 5 } }
      local s = bs.NurbsSurface.new(net, { 3, 2 }, 2, 1, { 1, 1, R, R, 1, 1 })
      t.ok(all_near(s:control_points()[4], { 2, 2, 5 }, 0), "the net reads back")
      t.ok(all_near(s:weights(), { 1, 1, R, R, 1, 1 }, 0), "the weights read back")
      local c = s:curvature(0.5, 0.3)
      t.eq(getmetatable(c), bs.SurfaceCurvature)
      t.near(c.k1, 0, 1e-12, "k1")
      t.near(c.k2, -0.5, 1e-12, "k2")
      t.near(c.gaussian, 0, 1e-12, "gaussian")
      t.near(c.mean, -0.25, 1e-12, "mean")
      t.ok(all_near(c.normal, { R, R, 0 }, 1e-12), "normal")
      t.ok(all_near(c.dir1, { 0, 0, 1 }, 1e-12) or all_near(c.dir1, { 0, 0, -1 }, 1e-12), "dir1 along the axis")
      t.near(math.abs(c.dir2[1] * c.normal[1] + c.dir2[2] * c.normal[2] + c.dir2[3] * c.normal[3]), 0, 1e-12, "dir2 tangent")
      t.raises(function() s:curvature(2.0, 0.3) end, "^nurbs_surface_curvature: ")
    end)
  end

  -- ---- 2D polygon sets: at parity with the Python reference's test_polygon_set_*, the same
  -- figures bit for bit (the library answers; the wrapper only carries values across).
  do
    local function box(x0, y0, x1, y1)
      return bs.PolygonSet.from_rings({ { x0, y0 }, { x1, y0 }, { x1, y1 }, { x0, y1 } })
    end
    -- Nested lists of numbers, compared all the way down.
    local function deep(a, b)
      if type(a) ~= "table" or type(b) ~= "table" then return a == b end
      if #a ~= #b then return false end
      for i = 1, #a do
        if not deep(a[i], b[i]) then return false end
      end
      return true
    end
    local function rings_of(polygons)
      local out = {}
      for i, p in ipairs(polygons) do out[i] = p[1] end
      return out
    end

    t.test("polygon set: booleans and measures", function()
      local a, b = box(0, 0, 2, 2), box(1, 1, 3, 3)
      t.eq(a:union(b).area, 7.0)
      t.eq(a:intersection(b).area, 1.0)
      t.eq(a:difference(b).area, 3.0)
      t.eq(a:symmetric_difference(b).area, 6.0)
      t.eq(a:intersection_area(b), 1.0)
      t.eq(a:difference_area(b), 3.0)
      local tiles = {}
      for i = 0, 3 do
        for j = 0, 2 do tiles[#tiles + 1] = box(i, j, i + 1, j + 1) end
      end
      local u = bs.PolygonSet.union_all(tiles)
      t.eq(#u.polygons, 1)
      t.eq(u:count(), 1)
      t.eq(u.area, 12.0)
      t.eq(u.perimeter, 14.0)
      t.ok(deep(u.bounds, { 0, 0, 4, 3 }), "bounds")
      t.near(u.centroid[1], 2.0, 1e-12, "centroid x")
      t.near(u.centroid[2], 1.5, 1e-12, "centroid y")
      local empty = bs.PolygonSet()
      t.ok(empty.is_empty, "empty")
      t.eq(empty.bounds, nil)
      t.eq(empty.centroid, nil)
      t.ok(deep(empty.polygons, {}), "no polygons")
      t.ok(bs.PolygonSet.union_all({}).is_empty, "the union of nothing")
      t.ok(tostring(u):match("^PolygonSet%(1 polygons, area 12%)$"), tostring(u))
    end)

    t.test("polygon set: rings come back as shapely gives them", function()
      -- Kept as written; a verb's result as shapely (GEOS 3.13) gives it, corner for corner.
      local room = bs.PolygonSet.from_rings({ { 0, 0 }, { 4, 0 }, { 4, 3 }, { 0, 3 }, { 0, 0 } })
      t.ok(deep(room.polygons, { { { { 0, 0 }, { 4, 0 }, { 4, 3 }, { 0, 3 } }, {} } }), "as written")
      t.ok(deep(room:cleaned().polygons[1][1], { { 0, 0 }, { 0, 3 }, { 4, 3 }, { 4, 0 } }), "cleaned")
      local cut = room:difference(box(1, -1, 2, 4))
      t.ok(deep(rings_of(cut.polygons), { { { 0, 0 }, { 0, 3 }, { 1, 3 }, { 1, 0 } }, { { 4, 3 }, { 4, 0 }, { 2, 0 }, { 2, 3 } } }), "cut")
      local holed = box(0, 0, 10, 10):difference(box(4, 4, 6, 6))
      local polygons = holed.polygons
      t.eq(#polygons, 1)
      local outer, holes = polygons[1][1], polygons[1][2]
      t.ok(deep({ outer[1], outer[2] }, { { 0, 10 }, { 10, 10 } }), "outer")
      t.ok(deep({ holes[1][1], holes[1][2] }, { { 6, 4 }, { 6, 6 } }), "hole")
      t.eq(holed.area, 96.0)
      local framed = bs.PolygonSet.from_polygons({
        { { { 0, 0 }, { 10, 0 }, { 10, 10 }, { 0, 10 } }, { { { 4, 4 }, { 6, 4 }, { 6, 6 }, { 4, 6 } } } },
        { { { 20, 0 }, { 21, 0 }, { 21, 1 } } },
      })
      t.eq(framed:count(), 2)
      t.eq(framed.area, 96.5)
      t.eq(#framed.polygons[1][2], 1)
    end)

    t.test("polygon set: the buffer is shapely's", function()
      -- shapely 2.1 / GEOS 3.13: these areas, to the last few bits.
      local sq = box(0, 0, 10, 10)
      t.near(sq:buffer(-2).area, 36.0, 1e-12, "shrunk square")
      t.ok(sq:buffer(-6).is_empty, "shrunk away")
      local dumbbell = bs.PolygonSet.union_all({ box(0, 0, 4, 4), box(4, 1.5, 8, 2.5), box(8, 0, 12, 4) })
      local shrunk = dumbbell:buffer(-1)
      t.eq(shrunk:count(), 2)
      t.near(shrunk.area, 8.088436436788012, 1e-9, "shrunk dumbbell")
      local gap = bs.PolygonSet.union_all({ box(0, 0, 1, 1), box(1.5, 0, 2.5, 1) })
      t.near(gap:buffer(0.3):buffer(-0.3).area, 2.4057536390037235, 1e-9, "closed gap")
      t.near(box(0, 0, 4, 3):buffer(1, nil, "mitre").area, 30.0, 1e-9, "mitred")
      t.eq(box(0, 0, 4, 3):buffer(1, { join = "mitre" }).area, box(0, 0, 4, 3):buffer(1, 16, "mitre", 5).area)
      local flat = bs.PolygonSet.buffer_polyline({ { 0, 0 }, { 4, 0 } }, 0.5, { cap = "flat" })
      t.ok(deep(flat.bounds, { 0, -0.5, 4, 0.5 }), "flat cap")
      t.ok(deep(bs.PolygonSet.buffer_polyline({ { 0, 0 }, { 4, 0 } }, 0.5, nil, nil, nil, "flat").bounds, flat.bounds), "positional cap")
      t.raises(function() sq:buffer(1, nil, "wobbly") end,
        "^polygon_set_buffer: join must be one of 'round', 'mitre', 'miter', 'bevel', not 'wobbly'$")
      t.raises(function() bs.PolygonSet.buffer_polyline({ { 0, 0 }, { 1, 0 } }, 1, { cap = "pointy" }) end,
        "^polygon_set_buffer_polyline: cap")
    end)

    t.test("polygon set: across to profiles and back", function()
      local washer = bs.Profile.circle(10):with_hole(bs.Profile.circle(4))
      local s = bs.PolygonSet.from_profile(washer, 1e-3)
      local exact = math.pi * (100 - 16)
      t.ok(math.abs(s.area - exact) < exact * 1e-3, tostring(s.area))
      t.eq(#s.polygons[1][2], 1)
      local backs = s:to_profiles()
      t.eq(#backs, 1)
      t.near(bs.PolygonSet.from_profile(backs[1], 1e-3).area, s.area, 1e-9, "round trip")
      -- A floor plan grown into walls: the room's outline thickened, then extruded.
      local room = box(0, 0, 4, 3)
      local walls = room:buffer(0.1, nil, "mitre"):difference(room)
      local rings = walls:to_profiles()
      t.eq(#rings, 1)
      local volume = bs.Solid.extrude(rings[1], XY, 2.5):mass().volume
      t.near(volume, walls.area * 2.5, 1e-6 * walls.area * 2.5, "extruded walls")
      t.eq(#bs.PolygonSet():to_profiles(), 0)
      -- A stadium (a polyline buffered with round ends) has its arcs found again: one cylinder face
      -- per end instead of a wall a side. nil or 0 is straight sides, a negative tolerance is refused.
      local stadium = bs.PolygonSet.buffer_polyline({ { 0, 0 }, { 10, 0 } }, 0.5, 8)
      local function stadium_faces(tol)
        return bs.Solid.extrude(stadium:to_profiles(tol)[1], XY, 1).face_count
      end
      local straight_faces = stadium_faces()
      t.eq(stadium_faces(1e-6), 6)
      t.ok(stadium_faces(1e-6) < straight_faces, "fewer faces with arcs")
      t.eq(stadium_faces(0), straight_faces)
      t.raises(function() stadium:to_profiles(-1) end, "polygon_set_profiles_arcs: ")
      t.raises(function() bs.PolygonSet.from_profile(washer, -1) end, "profile_polygon_set: tolerance")
      t.ok(bs.PolygonSet.from_profile(washer).area > 0, "nil: the profile's own tolerance")
    end)

    t.test("polygon set: the questions", function()
      local room = box(0, 0, 10, 10):difference(box(4, 4, 6, 6))
      t.ok(deep(room:locate({ { 1, 1 }, { 4, 5 }, { 5, 5 } }), { 1, 0, -1 }), "locate")
      t.ok(deep(room:locate({}), {}), "locate nothing")
      t.ok(room:contains_point({ 1, 1 }) and not room:contains_point({ 4, 5 }), "contains_point")
      t.ok(room:contains(box(0, 0, 1, 1)) and not room:contains(box(3, 3, 7, 7)), "contains")
      t.ok(not room:contains(box(4, 4, 6, 8)) and room:contains(box(4, 6, 6, 8)), "contains, flush")
      t.ok(room:intersects(box(10, 0, 12, 1)) and not room:intersects(box(4.5, 4.5, 5.5, 5.5)), "intersects")
      t.ok(room:contains_polyline({ { 1, 1 }, { 9, 1 } }) and not room:contains_polyline({ { 1, 5 }, { 9, 5 } }), "contains_polyline")
      t.ok(not room:contains_polyline({ { 0, 0 }, { 10, 0 } }), "along the outline")
      t.ok(room:intersects_polyline({ { -1, 5 }, { 11, 5 } }), "intersects_polyline")
      t.eq(room:distance(box(12, 0, 13, 1)), 2.0)
      t.eq(room:distance_to_point({ 5, 5 }), 1.0)
      t.eq(room:boundary_distance({ 1, 1 }), 1.0)
      t.eq(room:distance_to_polyline({ { 13, 0 }, { 13, 10 } }), 3.0)
      t.ok(deep(room:clip_polyline({ { -1, 5 }, { 11, 5 } }), { { { 0, 5 }, { 4, 5 } }, { { 6, 5 }, { 10, 5 } } }), "clip")
      t.ok(deep(room:clip_polyline({ { 20, 20 }, { 30, 30 } }), {}), "clip outside")
      local moved = room:transformed(0, -1, 1, 0, 1, 2)
      t.eq(moved.area, 96.0)
      t.ok(deep(moved.bounds, { -9, 2, 1, 12 }), "moved bounds")
      t.raises(function() bs.PolygonSet.from_rings({ { 0, 0 }, { 1, 0 } }) end, "ring 0 has 2 points")
      t.raises(function() room:locate({ { 0, 0 }, { 0 / 0, 0 } }) end, "point 1 is not finite")
      t.raises(function() room:locate({ { 0, 0 }, { 1 } }) end, "^polygon_set_locate: point 1 is not an {x, y} pair")
      t.raises(function() room:contains_polyline({}) end, "polygon_set_contains_polyline")
      t.raises(function() room:union("room") end, "^polygon_set_union: expected a PolygonSet, got 'room'$")
    end)

    t.test("polygon set: a closed set refuses, and closing twice is fine", function()
      local s = box(0, 0, 1, 1)
      t.eq(s.closed, false)
      s:close()
      s:close()
      t.eq(s.closed, true)
      t.raises(function() return s.area end, "^PolygonSet: used after close%(%)$")
      t.raises(function() box(0, 0, 1, 1):union(s) end, "^PolygonSet: used after close%(%)$")
    end)
  end

  -- ---- space morphs, at parity with the Python reference's test_morph_*, trimmed to what
  -- proves the marshalling.
  do
    local function near3(a, b, tolerance, what)
      for i = 1, 3 do t.near(a[i], b[i], tolerance, what .. " [" .. i .. "]") end
    end

    t.test("morph: a twist turns points by the closed form", function()
      local m = bs.Morph.twist({ 0, 0, 0 }, { 0, 0, 10 }, pi / 2)
      t.eq(getmetatable(m), bs.Morph)
      t.eq(m.kind, "twist")
      local a = pi / 4
      near3(m:point({ 1, 0, 5 }), { math.cos(a), math.sin(a), 5 }, 1e-14, "(1, 0, 5)")
      near3(m:point({ 1, 1, 10 }), { -1, 1, 10 }, 1e-14, "(1, 1, 10)")
      local below = m:points({ { 2, 0, -1 } })
      t.eq(#below, 1)
      t.ok(same(below[1], { 2, 0, -1 }), "below the start stays")
      near3(bs.Morph.twist({ 0, 0, 0 }, { 0, 0, 1 }, 0.5, true):point({ 1, 0, 3 }), { math.cos(1.5), math.sin(1.5), 3 }, 1e-12, "infinite")
    end)

    t.test("morph: every kind", function()
      local line = bs.NurbsCurve({ { 0, 0, 0 }, { 1, 0, 0 } }, 1)
      local other = bs.NurbsCurve({ { 0, 0, 0 }, { 0, 2, 0 } }, 1)
      local s0 = bs.NurbsSurface({ { 0, 0, 0 }, { 0, 1, 0 }, { 1, 0, 0 }, { 1, 1, 0 } }, { 2, 2 }, 1, 1)
      local s1 = bs.NurbsSurface({ { 0, 0, 1 }, { 0, 1, 1 }, { 1, 0, 1 }, { 1, 1, 1 } }, { 2, 2 }, 1, 1)
      local made = {
        { "bend", bs.Morph.bend({ 0, 0, 0 }, { 0, 0, 1 }, { 1, 0, 0 }, 0.5) },
        { "taper", bs.Morph.taper({ 0, 0, 0 }, { 0, 0, 1 }, 1, 2) },
        { "stretch", bs.Morph.stretch({ 0, 0, 0 }, { 0, 0, 1 }, 2) },
        { "flow", bs.Morph.flow(line, other) },
        { "splop", bs.Morph.splop(XY, s1, 0.5, 0.5) },
        { "sporph", bs.Morph.sporph(s0, s1) },
        { "maelstrom", bs.Morph.maelstrom(XY, 1, 2, 1) },
      }
      for _, row in ipairs(made) do
        t.eq(row[2].kind, row[1])
        t.eq(row[2]:with_options(1e-3, true).kind, row[1])
      end
      near3(made[6][2]:point({ 0.25, 0.5, 0.1 }), { 0.25, 0.5, 1.1 }, 1e-9, "sporph")
    end)

    t.test("morph: a bent rod keeps its length", function()
      local bend = bs.Morph.bend({ 0, 0, 0 }, { 10, 0, 0 }, { 0, 1, 0 }, pi / 2):with_options(1e-6)
      local rod = bend:curve(bs.NurbsCurve({ { 0, 0, 0 }, { 10, 0, 0 } }, 1))
      t.ok(rod.fit_error > 0 and rod.fit_error <= 1e-6, "fit_error in (0, 1e-6]: " .. tostring(rod.fit_error))
      local r = 10 / (pi / 2)
      near3(rod:point(1.0), { r, r, 0 }, 1e-12, "the rod's end")
    end)

    t.test("morph: a stretched box is exact", function()
      local box = bs.Morph.stretch({ 0, 0, -5 }, { 0, 0, 5 }, 20):solid(bs.Solid.cuboid(2, 2, 2))
      t.eq(box.fit_error, 0)
      t.near(box:mass().volume, 16, 1e-9, "volume")
      t.eq(bs.Solid.cuboid(1, 1, 1).fit_error, nil)
    end)

    t.test("morph: a mesh is refined unless quick", function()
      local positions = { { -1, 0, 0 }, { 1, 0, 0 }, { 1, 0, 10 }, { -1, 0, 10 } }
      local triangles = { { 0, 1, 2 }, { 0, 2, 3 } }
      local twist = bs.Morph.twist({ 0, 0, 0 }, { 0, 0, 10 }, pi)
      local p, tri = twist:with_options(0.01, true):mesh(positions, triangles)
      t.eq(#tri, 2)
      t.ok(same(tri[1], triangles[1]) and same(tri[2], triangles[2]), "the quick mesh keeps its triangles")
      near3(p[3], { -1, 0, 10 }, 1e-12, "quick vertex 2")
      p, tri = twist:with_options(0.01):mesh(positions, triangles)
      t.ok(#tri > 100, "refined to " .. #tri .. " triangles")
      for _, f in ipairs(tri) do
        for k = 1, 3 do t.ok(f[k] < #p, "an index inside the vertices") end
      end
    end)

    t.test("morph: refusals name the call", function()
      local function refused(fn, words)
        local e = t.raises(fn, words)
        t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
      end
      refused(function() bs.Morph.twist({ 0, 0, 0 }, { 0, 0, 0 }, 1) end, "morph_twist: the axis start and end are the same point")
      refused(function() bs.Morph.stretch({ 0, 0, 0 }, { 1, 0, 0 }, -1) end, "morph_stretch: the new length must be positive")
      local m = bs.Morph.twist({ 0, 0, 0 }, { 0, 0, 1 }, 1)
      refused(function() m:with_options(-1) end, "morph_with_options: the tolerance must be 0")
      refused(function() m:mesh({ { 0, 0, 0 } }, { { 0, 1, 2 } }) end, "morph_mesh: a triangle index is past")
      m:close()
      m:close()
      t.eq(m.closed, true)
      refused(function() return m.kind end, "morph: closed")
    end)
  end
  do
    -- The Python reference's frames-and-weldments tests: the section table, an 800 x 500 table
    -- top of SHS 40x40x3 mitred with an RHS 40x20x2 stretcher, its cut list, joints, caps,
    -- gussets and welds, every figure computed by hand.
    -- EN 10219's hollow section area: outer corner radius 2t, inner t.
    local function hollow(h, b, th)
      local ro, ri = 2 * th, th
      return 2 * th * (h + b - 2 * th) - (4 - pi) * (ro * ro - ri * ri)
    end
    local function rel(a, b, r, message) t.ok(math.abs(a - b) <= r * math.abs(b), (message or "") .. ": " .. a .. " vs " .. b) end
    local function top_frame()
      local c = { { 0, 0, 0 }, { 800, 0, 0 }, { 800, 500, 0 }, { 0, 500, 0 } }
      local lines = {}
      for i = 1, 4 do lines[i] = { c[i], c[i % 4 + 1] } end
      local w = bs.Weldment()
      t.eq(w:add(bs.Profile.section("SHS 40x40x3"), lines), 0)
      t.eq(w:add(bs.Profile.section("rhs 40 x 20 x 2"), { { { 400, 0, 0 }, { 400, 500, 0 } } }), 4)
      return w
    end
    local function refused(fn, words)
      local e = t.raises(fn, words)
      t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
    end

    t.test("weldment: the section table draws its sections", function()
      local names = bs.section_names()
      local has = {}
      for _, n in ipairs(names) do has[n] = true end
      t.ok(#names > 40 and has["SHS 40x40x3"] and has["IPE 100"], #names .. " sections")
      local s = bs.section("shs40x40x3")
      t.eq(getmetatable(s), bs.Section)
      t.eq(s.kind, "square_tube")
      t.eq(s.h, 40)
      t.eq(s.b, 40)
      t.eq(s.t, 3)
      t.eq(s.r1, 6)
      local area = bs.Profile.section("SHS 40x40x3"):area_properties().area
      rel(area, hollow(40, 40, 3), 1e-9, "SHS 40x40x3 area")
      t.near(bs.Profile.section("IPE 100"):area_properties().area, 1032.3, 0.5, "IPE 100's tabulated area")
      rel(bs.Profile.section_custom("square_tube", 40, 40, 3, 0, 6, 3):area_properties().area, area, 1e-9, "custom")
      refused(function() bs.section("SHS 1x1x1") end, "^section_dimensions: ")
      refused(function() bs.Profile.section("nothing") end, "^section_profile: ")
      refused(function() bs.Profile.section_custom("tube", 1, 1, 0.1) end, "kind")
    end)

    t.test("weldment: a table top frame matches a hand calculation", function()
      local w = top_frame()
      local m = w:members()
      t.eq(w:member_count(), 5)
      t.eq(#m, 5)
      for i, span in ipairs({ 800, 500, 800, 500 }) do
        t.eq(getmetatable(m[i]), bs.Member)
        t.near(m[i].length, span + 40, 1e-9, "length " .. i)
        t.near(m[i].angles[1], pi / 4, 1e-12, "start angle " .. i)
        t.near(m[i].angles[2], pi / 4, 1e-12, "end angle " .. i)
        t.ok(m[i].rests_on[1] == nil and m[i].rests_on[2] == nil, "rests on nothing")
        t.eq(m[i].group, 0)
        rel(w:member(i - 1):mass().volume, hollow(40, 40, 3) * span, 1e-7, "volume " .. i)
      end
      local s = m[5]
      t.near(s.length, 460, 1e-9, "stretcher length")
      t.ok(s.angles[1] == 0 and s.angles[2] == 0, "square ends")
      t.ok(s.rests_on[1] == 0 and s.rests_on[2] == 2, "rests on 0 and 2")
      t.eq(s.group, 1)
      t.ok(same(s.start, { 400, 0, 0 }) and same(s["end"], { 400, 500, 0 }), "its line")
      t.eq(getmetatable(s.frame), bs.Frame)
      t.ok(all_near({ s.frame[10], s.frame[11], s.frame[12] }, { 0, 1, 0 }, 1e-12), "z along the member")
      t.ok(all_near({ s.frame[7], s.frame[8], s.frame[9] }, { 0, 0, 1 }, 1e-12), "y up")
      rel(w:member(4):mass().volume, hollow(40, 20, 2) * 460, 1e-7, "stretcher volume")

      -- The cut list: two long rails, two short ones, the stretcher.
      local solids = w:solids()
      local cl = bs.cut_list(solids, { "rail", "rail", "rail", "rail", "stretcher" })
      t.eq(getmetatable(cl), bs.CutList)
      t.eq(#cl.groups, 3)
      local by = {}
      for _, g in ipairs(cl.groups) do
        t.eq(getmetatable(g), bs.CutGroup)
        by[table.concat(g.bodies, ",")] = g
      end
      t.ok(by["0,2"] and by["1,3"] and by["4"], "groups {0,2}, {1,3}, {4}")
      t.near(by["0,2"].length, 840, 1e-6)
      t.near(by["1,3"].length, 540, 1e-6)
      t.near(by["0,2"].angles[1], pi / 4, 1e-9)
      t.near(by["0,2"].angles[2], pi / 4, 1e-9)
      t.near(by["4"].length, 460, 1e-6)
      t.near(by["4"].angles[1], 0, 1e-9)
      t.near(by["4"].angles[2], 0, 1e-9)
      t.eq(by["4"].tag, "stretcher")
      t.eq(by["1,3"].tag, "rail")
      local csv = {}
      for line in cl.csv:gmatch("[^\r\n]+") do csv[#csv + 1] = line end
      t.eq(csv[1], "item,quantity,tag,length,angle1,angle2,volume,bodies")
      t.eq(#csv, 4)
      refused(function() bs.cut_list(solids, { "a" }) end, "tags")

      -- Body matching: the far long rail is the near one turned half round.
      local f = solids[1]:coincidence_transform(solids[3])
      t.eq(getmetatable(f), bs.Frame)
      local c, want = solids[1]:mass().centroid, solids[3]:mass().centroid
      local moved = {}
      for k = 1, 3 do moved[k] = f[k] + f[3 + k] * c[1] + f[6 + k] * c[2] + f[9 + k] * c[3] end
      t.ok(want[2] > 500 and all_near(moved, want, 1e-6), "the centroid lands on the far rail's")
      t.eq(solids[1]:coincidence_transform(solids[2]), nil)
      w:close()
      w:close()
      refused(function() w:member_count() end, "^weldment: closed")
    end)

    t.test("weldment: joints, caps, gussets and welds", function()
      local w = top_frame()
      -- The stretcher's end weld on rail 0: round the RHS 40x20x2 outline (corner radius 4).
      local straight = 2 * (40 - 8) + 2 * (20 - 8)
      local bead, length = w:weld(0, 4, 3)
      rel(length, straight + 2 * pi * 4, 1e-9, "weld length")
      rel(bead:mass().volume, 4.5 * (straight + 2 * pi * 5), 1e-6, "weld volume")
      refused(function() w:weld(1, 4, 3) end, "^weldment_weld: ")
      local g = w:gusset(0, 4, 100, 100, 4, 10)
      rel(g:mass().volume, (100 * 100 / 2 - 10 * 10 / 2) * 4, 1e-9, "gusset volume")
      -- Butt the first corner: rail 0 runs through to rail 3's far face, rail 3 stops on it.
      t.eq(w:trim(0, 3, "butt"), w)
      local m = w:members()
      t.near(m[1].length, 840, 1e-9)
      t.eq(m[1].angles[1], 0)
      t.eq(m[4].rests_on[2], 0)
      t.near(m[4].length, 500, 1e-9)
      -- A square end takes an end cap; a mitred one does not.
      w:trim(1, 2, "square")
      rel(w:end_cap(1, 1, 5):mass().volume, 5 * (40 * 40 - (4 - pi) * 36), 1e-7, "end cap volume")
      refused(function() w:end_cap(2, 1, 5) end, "^weldment_end_cap: ")
      refused(function() w:trim(0, 0, "butt") end, "^weldment_trim: ")
      refused(function() w:trim(0, 1, "weld") end, "kind")
      refused(function() w:member(9) end, "^weldment_member: ")
      refused(function() w:add(bs.Profile.section("SHS 20x20x2"), { { { 0, 0, 0 }, { 0, 0, 0 } } }) end, "^weldment_add: ")
      refused(function() w:add(bs.Profile.section("SHS 20x20x2"), { { { 0, 0, 0 }, { 0, 0, 100 } } }, { anchor = "middle" }) end,
        "anchor")
    end)

    t.test("weldment: a weld bead runs along a concave edge", function()
      local plate = bs.Solid.extrude(bs.Profile.rect(100, 100), XY, 10)
      local block = bs.Solid.extrude(bs.Profile.rect(20, 20), { 0, 0, 10, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 20)
      local body = plate:join(block)
      local edges = {}
      for e, kind in ipairs(body:edges_convexity()) do
        if kind == "concave" then edges[#edges + 1] = e - 1 end
      end
      t.eq(#edges, 4)
      local bead, length = body:weld_bead(edges[1], 4)
      rel(length, 20, 1e-9, "bead length")
      rel(bead:mass().volume, 8 * 20, 1e-6, "bead volume")
      refused(function() plate:weld_bead(0, 4) end, "^weld_bead: ")
    end)
  end
  do
    -- The Python reference's mechanisms-plus tests: a pin-slot pair, joint inference on a
    -- shaft in a holed plate, and an exploded box, every figure computed by hand.
    local function at(x, y, z) return { x, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1 } end
    local function close_to(got, want, tolerance, message)
      t.eq(#got, #want, (message or "") .. ": length")
      for i = 1, #want do t.near(got[i], want[i], tolerance, (message or "") .. "[" .. i .. "]") end
    end
    local function refused(fn, words)
      local e = t.raises(fn, words)
      t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
      t.eq(tostring(e.message or e):match(words) ~= nil, true)
    end
    local function exactly(text) return "^" .. text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0") .. "$" end

    t.test("mechanisms plus: a pin-slot pair slides along x then turns about z", function()
      local cube = bs.Solid.cuboid(1, 1, 1)
      local arm = bs.Assembly("arm")
      arm:place(cube, at(0, 0, 0), "g")
      arm:place(cube, at(2, 0, 0), "m")
      arm:link("ground", { "g" })
      arm:link("moving", { "m" })
      arm:joint("j", "ground", "moving")
      arm:pair("j", "pin_slot", at(0, 0, 0), { ranges = { { -10, 10 }, {} } })
      t.eq(getmetatable(arm:pose({ j = { 5, pi / 2 } })), bs.Assembly)
      refused(function() arm:pose({ j = { 11, 0 } }) end, exactly("posed: value 0 of joint 'j' is 11, outside its range"))
    end)

    t.test("mechanisms plus: a shaft in a plate infers a cylindrical joint and applies it", function()
      local plate = bs.Solid.cuboid(40, 40, 10):translate(0, 0, 5)
      local holed = plate:cut(bs.Solid.cylinder(5, 30):translate(0, 0, -10))
      local shaft = bs.Solid.cylinder(5, 30)
      local found = bs.infer_joints(shaft, holed, at(0, 0, -10))
      local want = { { "cylindrical", 0.9 }, { "revolute", 0.9 }, { "revolute", 0.9 }, { "revolute", 0.8 },
        { "cylindrical", 0.7 }, { "cylindrical", 0.7 } }
      t.eq(#found, 6)
      for i, w in ipairs(want) do
        t.eq(getmetatable(found[i]), bs.JointCandidate)
        t.eq(found[i].kind, w[1])
        t.eq(found[i].score, w[2])
      end
      for i, z in ipairs({ 5, 0, 10, 5, 0, 10 }) do t.near(found[i].frame[3], z, 1e-9, "origin z " .. i) end
      for _, i in ipairs({ 2, 3, 5, 6 }) do t.ok(found[i].edge_b ~= nil and found[i].face_b == nil, "candidate " .. i .. " on a rim edge") end
      t.ok(found[4].reason:sub(-#"held from sliding") == "held from sliding", found[4].reason)
      local best = found[1]
      t.ok(best.reason:sub(1, #"concentric cylinders") == "concentric cylinders", best.reason)
      close_to({ best.frame[1], best.frame[2], best.frame[3] }, { 0, 0, 5 }, 1e-9, "best origin")
      t.near(math.abs(best.frame[12]), 1, 1e-12, "|frame[12]|")
      t.ok(best.face_a ~= nil and best.face_b ~= nil and best.edge_a == nil and best.edge_b == nil, "faces, no edges")
      local picked = bs.infer_joints(shaft, holed, at(0, 0, -10), nil, best.face_a)
      t.eq(#picked, 6)
      for i, w in ipairs(want) do t.ok(picked[i].kind == w[1] and picked[i].score == w[2], "picked " .. i) end
      local on_b = bs.infer_joints(shaft, holed, at(0, 0, -10), nil, nil, { "face", best.face_b })
      t.eq(#on_b, 2)
      t.ok(on_b[1].kind == "cylindrical" and on_b[2].kind == "revolute", "kinds on b's face")
      local rig = bs.Assembly("rig")
      rig:place(holed, at(0, 0, 0), "plate")
      rig:place(shaft, at(0, 0, -10), "shaft")
      rig:link("ground", { "plate" })
      rig:link("moving", { "shaft" })
      rig:joint("j", "ground", "moving")
      rig:pair_candidate("j", best)
      t.eq(getmetatable(rig:pose({ j = { 3, 0 } })), bs.Assembly)
      refused(function() bs.infer_joints(shaft, holed, nil, nil, 50) end, exactly("infer_joints: face 50 of 3 on a"))
    end)

    t.test("mechanisms plus: an explode lifts then turns the lid and plays as an animation", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local box = bs.Assembly("box")
      box:place(cube, at(0, 0, 0), "base")
      box:place(cube, at(0, 0, 2), "lid")
      t.eq(box:explode_step("e", { "lid" }, "translate", { 0, 0, 1 }, 10), 0)
      t.eq(box:explode_step("e", "lid", "rotate", { 0, 0, 1 }, pi / 2, { -1, 0, 3 }), 1)
      t.eq(box:explode_step_count("e"), 2)
      local half = box:exploded_placements("e", 0.5)
      close_to({ half[2][1], half[2][2], half[2][3] }, { 0, 0, 7 }, 1e-12, "half way")
      local done = box:exploded_placements("e", 2)
      t.eq(#done, 2)
      close_to(done[1], at(0, 0, 0), 1e-12, "part 0")
      close_to(done[2], { -1, 1, 12, 0, 1, 0, -1, 0, 0, 0, 0, 1 }, 1e-12, "part 1")
      local trails = box:explode_trails("e")
      t.eq(#trails[1], 1)
      t.eq(#trails[2], 20)
      close_to(trails[2][1], { 0, 0, 2 }, 1e-12, "first")
      close_to(trails[2][2], { 0, 0, 12 }, 1e-12, "second")
      close_to(trails[2][20], { -1, 1, 12 }, 1e-12, "last")
      close_to(box:explode_trail("e", 1)[20], { -1, 1, 12 }, 1e-12, "explode_trail")
      local anim = box:explode_animation("e", 2)
      t.eq(getmetatable(anim), bs.Animation)
      t.eq(#anim.targets, 1)
      t.eq(anim.targets[1], "lid")
      t.eq(anim:count(), 2)
      local m = anim:placement_at("lid", 4)
      close_to({ m[3][1] * 2 + m[4][1], m[3][2] * 2 + m[4][2], m[3][3] * 2 + m[4][3] }, { -1, 1, 12 }, 1e-12, "lid at t=4")
      anim:close()
      box:place(cube, at(6, 0, 0), "side")
      box:explode_step("r", { "base", "side" }, "radial", { 0, 0, 1 }, 4, { 0, 0, 0 })
      local radial = box:exploded_placements("r", 1)
      close_to({ radial[1][1], radial[1][2], radial[1][3] }, { 0, 0, 0 }, 1e-12, "base")
      close_to({ radial[3][1], radial[3][2], radial[3][3] }, { 10, 0, 0 }, 1e-12, "side")
    end)

    t.test("mechanisms plus: explodes refuse in their own words", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local box = bs.Assembly("box")
      box:place(cube, at(0, 0, 0), "base")
      box:place(cube, at(0, 0, 2), "lid")
      refused(function() box:explode_step("r", { "lid" }, "radial", { 0, 0, 1 }, 1) end, exactly("explode_step: a radial step needs a pivot"))
      refused(function() box:explode_step_count("e") end, exactly("explode_step_count: assembly 'box' has no explode named 'e'"))
      refused(function() box:explode_step("e", { "lid" }, "sideways", { 0, 0, 1 }, 1) end, "^explode_step: 'sideways' is not an explode kind")
      box:explode_step("e", { "lid" }, "translate", { 0, 0, 1 }, 10)
      refused(function() box:exploded_placements("e", 1.5) end, exactly("exploded_placements: t is 1.5, outside [0, 1]"))
      refused(function() box:explode_animation("e", 0) end, exactly("explode_animation: seconds_per_step must be positive and finite"))
    end)
  end
  do
    -- Dome, fill pattern, hole series, half-space, point cloud and edge rows: the Python
    -- reference's test (test_dome_fill_series_half_space_cloud_and_edge_rows), figure for figure.
    local function rel(a, b, r, message) t.ok(math.abs(a - b) <= r * math.abs(b), (message or "") .. ": " .. a .. " vs " .. b) end
    local function top_of(solid)
      local best, z = 0, -math.huge
      for f = 0, solid.face_count - 1 do
        local h = solid:face_inner_point(f).point[3]
        if h > z then best, z = f, h end
      end
      return best
    end

    t.test("dome: a spherical cap and an elliptical dish on a disc", function()
      local puck = bs.Solid.cylinder(10, 5)
      local top = top_of(puck)
      local rho = (100 + 16) / 8
      local cap = pi * 16 * (3 * rho - 4) / 3
      rel(puck:dome(top, 4, { tolerance = 1e-3 }):mass().volume, pi * 500 + cap, 1e-6, "spherical dome")
      rel(puck:dome(top, 3, { shape = "elliptical", inward = true, tolerance = 1e-3 }):mass().volume, pi * 500 - 2 / 3 * pi * 300, 1e-6,
        "elliptical dish")
      t.raises(function() puck:dome(top, 4, { shape = "flat" }) end, "^dome: shape 'flat' is not one of")
    end)

    t.test("fill_pattern: eight pegs cut through a plate", function()
      local plate = bs.Solid.cuboid(40, 20, 5)
      local peg = bs.Solid.cylinder(2, 10):translate(-15, -5, -5)
      local out, r = plate:fill_pattern(top_of(plate), peg, "cut", 10, { margin = 1, origin = { -15, -5, 2.5 }, tolerance = 1e-3 })
      t.eq(r.instances, 8)
      t.eq(r.skipped, 0)
      t.eq(r.missed, 0)
      t.ok(r.booleans >= 1, tostring(r))
      rel(out:mass().volume, 4000 - 8 * pi * 4 * 5, 1e-6, "filled plate")
      t.raises(function() plate:fill_pattern(top_of(plate), peg, "cut", 10, { layout = "spiral" }) end, "^fill_pattern: layout 'spiral'")
    end)

    t.test("hole_series: start, middle and end, a body aside missed", function()
      local function slab(z) return bs.Solid.cuboid(20, 20, 5):translate(0, 0, z) end
      local aside = bs.Solid.cuboid(4, 4, 4):translate(40, 0, 0)
      local res = bs.hole_series({ slab(2.5), aside, slab(12.5), slab(7.5) }, { 0, 0, 15 }, { 0, 0, -1 }, 6, 6, 4,
        { end_depth = 3, tip_angle = pi, tolerance = 1e-3 })
      t.ok(same(res.roles, { "end", "missed", "start", "middle" }), table.concat(res.roles, ", "))
      t.ok(res.entries[2] ~= res.entries[2], "a missed body's entry is NaN")
      t.near(res.entries[1], 10, 1e-9)
      rel(res.bodies[1]:mass().volume, 2000 - pi * 4 * 3, 1e-6, "blind end")
      rel(res.bodies[4]:mass().volume, 2000 - pi * 9 * 5, 1e-6, "middle")
      t.raises(function() bs.hole_series({ slab(2.5), aside }, { 0, 0, 15 }, { 0, 0, -1 }, 6, 6, 4) end, "enters 1 of the 2 bodies")
    end)

    t.test("coil: sections, a spiral, a taper, and the taper's refusal", function()
      local sq = bs.Profile.coil_section("square", 2, 30, "on")
      local axis = { { 0, 0, 0 }, { 0, 0, 1 } }
      rel(bs.Solid.coil(sq, axis, 4, 2):mass().volume, 240 * pi, 1e-4, "straight coil")
      local flat = bs.Solid.coil_shaped(sq, axis, 0, 2, 0, 4)
      t.ok(flat:is_watertight(), "the spiral is watertight")
      rel(flat:mass().volume, 304 * pi, 1e-4, "flat spiral")
      rel(bs.Solid.coil_shaped(sq, axis, 4, 2, math.atan(0.25), 0):mass().volume, 256 * pi, 1e-4, "tapering out")
      rel(bs.Solid.coil_shaped(sq, axis, 4, 2, -math.atan(0.25), 0):mass().volume, 224 * pi, 1e-4, "tapering in")
      t.raises(function() bs.Solid.coil_shaped(sq, axis, 4, 2, pi / 2, 0) end, "^coil_shaped: the taper must be finite and inside")
      t.raises(function() bs.Profile.coil_section("hexagon", 2, 30) end, "^profile_coil_section: kind 'hexagon' is not one of")
      t.raises(function() bs.Profile.coil_section("circle", 2, 30, "beside") end, "^profile_coil_section: placement 'beside'")
    end)

    t.test("dome: continuous, on a block and on a puck's side", function()
      local block = bs.Solid.cuboid(20, 20, 10)
      local top = 0
      for f = 0, block.face_count - 1 do
        if block:face_inner_point(f).point[3] > 5 - 1e-9 then top = f end
      end
      rel(block:dome(top, 3, { shape = "elliptical", continuous = true, tolerance = 1e-3 }):mass().volume, 4800, 1e-6, "continuous dome")
      local puck = bs.Solid.cylinder(10, 5)
      local side = 0
      for f = 0, puck.face_count - 1 do
        if puck:face_kind(f) == "cylinder" then side = f end
      end
      rel(puck:dome(side, 1.5, { shape = "elliptical", tolerance = 1e-3 }):mass().volume,
        500 * pi + (pi * 5 * 1.5 / 4) * 2 * pi * (10 + 4 * 1.5 / (3 * pi)), 1e-6, "dome on a curved face")
    end)

    t.test("hole_series: a tapped end, and through an assembly", function()
      local function slab(z) return bs.Solid.cuboid(20, 20, 5):translate(0, 0, z) end
      local res = bs.hole_series({ slab(12.5), slab(7.5), slab(2.5) }, { 0, 0, 15 }, { 0, 0, -1 }, 5.5, 5.5, 0,
        { thread = "M5", thread_modelled = false, tolerance = 1e-3 })
      t.ok(same(res.roles, { "start", "middle", "end" }), table.concat(res.roles, ", "))
      rel(res.bodies[3]:mass().volume, 2000 - pi * 2.1 ^ 2 * 5, 1e-6, "tapped end")
      t.near(res.thread_depths[3], 5, 1e-9)
      t.ok(res.thread_depths[1] ~= res.thread_depths[1], "only the end has a thread depth")
      local plate, spacer = bs.Solid.cuboid(20, 20, 5), bs.Solid.cuboid(16, 16, 5)
      local asm = bs.Assembly("stack")
      asm:place(plate, { 0, 0, 10, 0, 1, 0, -1, 0, 0, 0, 0, 1 }, "top")
      asm:place(spacer, { 0, 0, 5, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, "middle")
      asm:place(plate, { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, "bottom")
      local out = asm:hole_series({ 4, 0, 20 }, { 0, 0, -1 }, 3, 3, 2, { tolerance = 1e-3 })
      t.eq(table.concat(out.parts, ","), "top,middle,bottom")
      t.eq(table.concat(out.roles, ","), "start,middle,end")
      t.near(out.entries[1], 7.5, 1e-9)
      t.near(out.entries[3], 17.5, 1e-9)
      local volumes = {}
      local mass = asm:mass_properties(1)
      for part in mass:match('"parts":%s*(%b[])'):gmatch("%b{}") do volumes[#volumes + 1] = tonumber(part:match('"volume":%s*([-%deE.+]+)')) end
      local drilled = 2000 - pi * (1.5 ^ 2 + 1) * 5
      rel(volumes[1], drilled, 1e-6, "top plate")
      rel(volumes[3], drilled, 1e-6, "bottom plate")
      rel(volumes[2], 1280 - pi * 1.5 ^ 2 * 5, 1e-6, "spacer")
      t.raises(function() asm:hole_series({ 40, 0, 20 }, { 0, 0, -1 }, 3, 3, 2) end, "^assembly_hole_series: the axis enters 0 of the 3")
    end)

    t.test("slot and groove: sections cut into a block and round a shaft", function()
      local block = bs.Solid.cuboid(80, 40, 20)
      local top, left, right, lx, rx = 0, 0, 0, math.huge, -math.huge
      for f = 0, block.face_count - 1 do
        local p = block:face_inner_point(f).point
        if p[3] > 10 - 1e-9 then top = f end
        if p[1] < lx then left, lx = f, p[1] end
        if p[1] > rx then right, rx = f, p[1] end
      end
      rel(block:slot(top, { 0, 0, 10 }, { 1, 0, 0 }, 40, "rectangular", { 6, 4 }, 1e-3):mass().volume, 64000 - 24 * 34 - 36 * pi, 1e-6,
        "rectangular slot")
      local tee = block:slot_through(top, { 0, 5, 10 }, { 1, 0, 0 }, left, right, "t", { 4, 3, 10, 4 }, 1e-3)
      t.ok(tee:is_watertight(), "the thru slot is watertight")
      rel(tee:mass().volume, 64000 - 52 * 80, 1e-6, "T slot through")
      local dove = block:slot(top, { 0, 0, 10 }, { 1, 0, 0 }, 40, "dovetail", { 6, 4, math.rad(60) }, 1e-3)
      t.ok(dove:is_watertight() and dove:mass().volume < 64000 - 24 * 34, "dovetail")
      local shaft = bs.Solid.cylinder(20, 30)
      local side = 0
      for f = 0, shaft.face_count - 1 do
        if shaft:face_kind(f) == "cylinder" then side = f end
      end
      rel(shaft:groove(side, { 0, 0, 15 }, "rectangular", { 4, 2 }, 1e-3):mass().volume, 12000 * pi - 304 * pi, 1e-6, "groove")
      t.raises(function() block:slot(top, { 0, 0, 10 }, { 1, 0, 0 }, 5, "rectangular", { 6, 4 }) end,
        "^slot: the length 5 is no longer than the width 6")
      t.raises(function() block:slot(top, { 0, 0, 10 }, { 1, 0, 0 }, 40, "v", { 6, 4 }) end, "^slot: kind 'v' is not one of")
    end)

    t.test("half_space: a plane's upper half cuts the reach at the plane", function()
      local reach, small = bs.Solid.cuboid(10, 10, 10), bs.Solid.cuboid(2, 2, 2)
      local above = small:half_space(top_of(small), { 0, 0, 5 }, reach, 1e-3)
      rel(reach:cut(above, 1e-3):mass().volume, 600, 1e-9, "cut by the upper half")
      t.raises(function() small:half_space(top_of(small), { 7, 7, 1 }, reach) end, "names no side")
    end)

    t.test("point_cloud and edge_deviations: points on a box, its edges exact", function()
      local small = bs.Solid.cuboid(2, 2, 2)
      local cloud = small:point_cloud({ count = 600, seed = 7, tolerance = 1e-5 })
      local again = small:point_cloud({ count = 600, seed = 7, tolerance = 1e-5 })
      t.eq(#cloud, 600)
      for i, c in ipairs(cloud) do
        t.ok(same(c.point, again[i].point), "a seed repeats")
        local m = math.max(math.abs(c.point[1]), math.abs(c.point[2]), math.abs(c.point[3]))
        t.ok(math.abs(m - 1) < 1e-12, "on the box")
        t.ok(math.abs(c.point[1] * c.normal[1] + c.point[2] * c.normal[2] + c.point[3] * c.normal[3] - 1) < 1e-12, "outward normal")
        t.ok(c.face >= 0 and c.face < small.face_count, "a face of the box")
      end
      t.eq(#small:point_cloud({ density = 10, seed = 1, tolerance = 1e-5 }), 240)
      t.raises(function() small:point_cloud({ count = 10, density = 1 }) end, "^point_cloud: give a count or a density")
      local rows = small:edge_deviations()
      t.eq(#rows, 24)
      for _, r in ipairs(rows) do t.ok(r.deviation < 1e-9, "edge " .. r.edge .. " on face " .. r.face) end
    end)
  end
  do
    -- The Python reference's structure-system, nesting and mesh-silhouette tests: a portal frame
    -- of SHS 40x40x3 with each member given a different way, rectangles packed by hand count, a
    -- cube's outline, every figure computed by hand.
    local function rel(a, b, r, message) t.ok(math.abs(a - b) <= r * math.abs(b), (message or "") .. ": " .. a .. " vs " .. b) end
    local function refused(fn, words)
      local e = t.raises(fn, words)
      t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
    end
    -- The left column by two points, the beam by a sketch line laid in the XZ plane, the right
    -- column along a block's vertical edge at (1500, 0).
    local function portal()
      local shs = bs.Profile.section("SHS 40x40x3")
      local s = bs.StructureSystem()
      t.eq(s:add_points(shs, { 0, 0, 0 }, { 0, 0, 800 }, { tag = "column", up = { 0, 1, 0 } }), 0)
      local sk = bs.Sketch()
      local line = sk:add_line(sk:add_point(0, 800), sk:add_point(1500, 800))
      local xz = { 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0 }   -- the sketch point (u, v) at (u, 0, v)
      t.eq(s:add_sketch_line(shs, sk, line, xz, { tag = "beam" }), 1)
      local block = bs.Solid.extrude(bs.Profile.rect(10, 10), { 1495, 5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, 800)
      local edge
      for _, e in ipairs(block.edge_rows) do
        local a, b = e.segments[1][1], e.segments[1][2]
        if e.is_line and math.abs(a[1] - 1500) < 1e-9 and math.abs(a[2]) < 1e-9 and math.abs(b[1] - 1500) < 1e-9
            and math.abs(b[2]) < 1e-9 and math.abs(math.abs(a[3] - b[3]) - 800) < 1e-9 then
          edge = e.index
        end
      end
      t.ok(edge ~= nil, "the block's edge at (1500, 0)")
      t.eq(s:add_edge(shs, block, edge, { tag = "column", up = { 0, 1, 0 } }), 2)
      return s
    end
    local function corner_at(s, point)
      for i, c in ipairs(s:corners()) do
        if all_near(c.point, point, 1e-9) then return i - 1 end
      end
      error("no corner at " .. table.concat(point, ", "))
    end

    t.test("structure: a portal frame's corner table matches a hand calculation", function()
      local s = portal()
      t.eq(s:member_count(), 3)
      t.eq(s:source(0), "points")
      t.eq(s:source(1), "sketch_line")
      t.eq(s:source(2), "edge")
      t.eq(s:tag(0), "column")
      t.eq(s:tag(1), "beam")
      t.eq(s:tag(2), "column")
      local corners = s:corners()
      t.eq(#corners, 4)
      local rules = {}
      for i, c in ipairs(corners) do
        t.eq(getmetatable(c), bs.StructureCorner)
        rules[i] = c.rule
      end
      table.sort(rules)
      t.eq(table.concat(rules, ","), "miter,miter,open,open")
      local knee = corners[corner_at(s, { 0, 0, 800 }) + 1]
      local ms = {}
      for i, m in ipairs(knee.members) do ms[i] = m[1] .. ":" .. m[2] end
      table.sort(ms)
      t.eq(table.concat(ms, ","), "0:end,1:start")
      t.ok(knee.top == nil and knee.cap == nil, "no top, no cap")
      local m = s:members()
      t.eq(getmetatable(m[1]), bs.Member)
      t.near(m[1].length, 820, 1e-9, "left column")
      t.near(m[2].length, 1540, 1e-9, "beam")
      t.near(m[3].length, 820, 1e-9, "right column")
      t.near(m[2].angles[1], pi / 4, 1e-12)
      t.near(m[2].angles[2], pi / 4, 1e-12)
      local cl = s:cut_list()
      t.eq(getmetatable(cl), bs.CutList)
      t.eq(#cl.groups, 2)
      local by = {}
      for _, g in ipairs(cl.groups) do by[table.concat(g.bodies, ",")] = g.tag end
      t.eq(by["0,2"], "column")
      t.eq(by["1"], "beam")
      s:close()
      s:close()
      refused(function() s:member_count() end, "^structure: closed")
    end)

    t.test("structure: butt, end cap and refused rules", function()
      local s = portal()
      local knee, foot = corner_at(s, { 0, 0, 800 }), corner_at(s, { 0, 0, 0 })
      -- The beam on top: the column stops under it.
      t.eq(s:set_corner(knee, "butt", { top = 1 }), s)
      local m = s:members()
      t.near(m[1].length, 780, 1e-9, "column under the beam")
      t.eq(m[1].rests_on[2], 1)
      t.eq(s:corner(knee).rule, "butt")
      t.eq(s:corner(knee).top, 1)
      -- A 6-thick cap under the left foot: the section's outline (outer radius 6) times 6.
      s:set_corner(foot, "end_cap", { thickness = 6 })
      local cap = s:corner(foot).cap
      t.ok(cap.thickness == 6 and cap.offset == 0 and cap.inward == false, "the cap's record")
      local bodies = s:bodies()
      t.eq(#bodies, 4)
      rel(bodies[4]:mass().volume, 6 * (1600 - (4 - pi) * 36), 1e-7, "end cap volume")
      local capped = false
      for _, g in ipairs(s:cut_list().groups) do
        if g.tag == "end cap" and table.concat(g.bodies, ",") == "3" then capped = true end
      end
      t.ok(capped, "the cap's cut-list group")
      refused(function() s:set_corner(foot, "miter") end, "^structure_set_corner: ")
      refused(function() s:set_corner(knee, "end_cap", { thickness = 6 }) end, "^structure_set_corner: ")
      refused(function() s:set_corner(foot, "weld") end, "rule")
      refused(function() s:add_points(bs.Profile.section("SHS 40x40x3"), { 5, 5, 5 }, { 5, 5, 5 }) end, "^structure_add_points: ")
      local z = { { 0, 0, 0 }, { 0, 0, 1 } }
      refused(function() s:add_planes(bs.Profile.section("SHS 40x40x3"), z, { { 0, 0, 9 }, { 0, 0, -1 } }, z, z) end,
        "^structure_add_planes: ")
      t.eq(s:member_count(), 3)
      t.eq(#s:bodies(), 4)
      refused(function() s:member(7) end, "^structure_member: ")
    end)

    -- Each placed w x h rectangle (centred on its own origin) as its sheet box.
    local function boxes(placements, w, h)
      local out = {}
      for i, p in ipairs(placements) do
        local a, b, c, d, e, f = unpack(p.transform)
        local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
        for _, x in ipairs({ -w / 2, w / 2 }) do
          for _, y in ipairs({ -h / 2, h / 2 }) do
            local px, py = a * x + b * y + c, d * x + e * y + f
            x0, y0, x1, y1 = math.min(x0, px), math.min(y0, py), math.max(x1, px), math.max(y1, py)
          end
        end
        out[i] = { p.sheet, x0, y0, x1, y1 }
      end
      return out
    end
    local function apart(a, b)
      return a[1] ~= b[1] or a[4] <= b[2] + 1e-9 or b[4] <= a[2] + 1e-9 or a[5] <= b[3] + 1e-9 or b[5] <= a[3] + 1e-9
    end

    t.test("nest: rectangles pack by hand count", function()
      local rect = bs.Profile.rect(100, 50)
      local options = { quantities = { 20 }, max_sheets = 1, rotations = 1, resolution = 1 }
      -- On a grid of 1, a 100 x 50 part takes 101 x 51 cells: four across 420, four up 220.
      local n = bs.nest({ rect }, 420, 220, options)
      t.eq(getmetatable(n), bs.Nest)
      t.eq(#n.placements, 16)
      t.eq(n.sheets, 1)
      t.eq(#n.unplaced, 4)
      for i, u in ipairs(n.unplaced) do
        t.eq(u[1], 0)
        t.eq(u[2], 15 + i)
      end
      rel(n.utilisation, 16 * 5000 / (420 * 220), 1e-9, "utilisation")
      t.eq(#n.sheet_utilisation, 1)
      rel(n.sheet_utilisation[1], n.utilisation, 1e-12, "sheet utilisation")
      t.eq(getmetatable(n.placements[1]), bs.NestPlacement)
      local b = boxes(n.placements, 100, 50)
      for i, box in ipairs(b) do
        t.ok(box[1] == 0 and box[2] >= -1e-9 and box[3] >= -1e-9 and box[4] <= 420 + 1e-9 and box[5] <= 220 + 1e-9,
          "box " .. i .. " inside the sheet")
        for j = 1, i - 1 do t.ok(apart(box, b[j]), ("boxes %d and %d apart"):format(i, j)) end
      end
      -- The same answer every run.
      local again = bs.nest({ rect }, 420, 220, options)
      for i, p in ipairs(n.placements) do
        local q = again.placements[i]
        t.ok(p.part == q.part and p.copy == q.copy and p.sheet == q.sheet and p.angle == q.angle and same(p.transform, q.transform),
          "placement " .. i .. " again")
      end
      -- No sheet limit: the rest open a second sheet.
      local two = bs.nest({ rect }, 420, 220, { quantities = { 20 }, rotations = 1, resolution = 1 })
      t.eq(two.sheets, 2)
      t.eq(#two.unplaced, 0)
      t.eq(#two.placements, 20)
      refused(function() bs.nest({ rect }, 100, 100, { rotations = 0 }) end, "^nest: ")
      refused(function() bs.nest({ rect }, 100, 100, { quantities = { 1, 2 } }) end, "quantities")
    end)

    t.test("nest: a small part drops into a hole", function()
      local ring = bs.Profile.rect(200, 200):with_hole(bs.Profile.rect(150, 150))
      local square = bs.Profile.rect(40, 40)
      local n = bs.nest({ square, ring }, 205, 205, { max_sheets = 1, rotations = 1, resolution = 1 })
      t.eq(#n.placements, 2)
      t.eq(#n.unplaced, 0)
      t.eq(n.placements[1].part, 1)   -- larger area first
      local r, q = n.placements[1].transform, n.placements[2].transform
      t.ok(math.abs(q[3] - r[3]) <= 55 + 1e-9 and math.abs(q[6] - r[6]) <= 55 + 1e-9, "the square inside the hole")
      local first = bs.nest({ square, ring }, 205, 205, { priorities = { 1, 0 }, max_sheets = 1, rotations = 1, resolution = 1 })
      t.eq(first.placements[1].part, 0)
      t.ok(#first.unplaced == 1 and first.unplaced[1][1] == 1 and first.unplaced[1][2] == 0, "the ring unplaced")
    end)

    t.test("silhouette: a cube's outline and an open sheet's rim", function()
      local corners = {}
      for _, x in ipairs({ 0, 1 }) do
        for _, y in ipairs({ 0, 1 }) do
          for _, z in ipairs({ 0, 1 }) do corners[#corners + 1] = { x, y, z } end
        end
      end
      local cube = bs.TriangleMesh.new(corners, { { 0, 1, 3 }, { 0, 3, 2 }, { 4, 6, 7 }, { 4, 7, 5 }, { 0, 4, 5 }, { 0, 5, 1 },
        { 2, 3, 7 }, { 2, 7, 6 }, { 0, 2, 6 }, { 0, 6, 4 }, { 1, 5, 7 }, { 1, 7, 3 } })
      -- Along the long diagonal: the hexagon through the six corners off the diagonal.
      local rings = cube:silhouette({ 1, 1, 1 })
      t.eq(#rings, 1)
      t.eq(getmetatable(rings[1]), bs.Silhouette)
      t.ok(rings[1].closed, "closed")
      local pts = rings[1].points
      t.eq(#pts, 7)
      t.ok(same(pts[1], pts[7]), "the first point repeated last")
      local seen = {}
      for i = 1, 6 do seen[table.concat(pts[i], ",")] = true end
      local want = { "0,0,1", "0,1,0", "0,1,1", "1,0,0", "1,0,1", "1,1,0" }
      for _, k in ipairs(want) do t.ok(seen[k], "corner " .. k) end
      t.ok(not seen["0,0,0"] and not seen["1,1,1"], "not the diagonal's ends")
      t.eq(#rings[1].curve.control_points, 7)
      -- Projected onto the plane through the origin square to the view: a regular hexagon of
      -- circumradius sqrt(2/3).
      for _, p in ipairs(cube:silhouette({ 1, 1, 1 }, true, { { 0, 0, 0 }, { 1, 1, 1 } })[1].points) do
        t.near(p[1] + p[2] + p[3], 0, 1e-12)
        t.near(math.sqrt(p[1] * p[1] + p[2] * p[2] + p[3] * p[3]), math.sqrt(2 / 3), 1e-12)
      end
      -- From an eye above the top face: the top square (the sides lean away).
      local top = cube:silhouette_from({ 0.5, 0.5, 10 })
      t.eq(#top, 1)
      for _, p in ipairs(top[1].points) do t.eq(p[3], 1) end
      -- An open sheet seen face on: its rim, or nothing without it.
      local sheet = bs.TriangleMesh.new({ { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 } }, { { 0, 1, 2 }, { 0, 2, 3 } })
      local rim = sheet:silhouette({ 0, 0, -1 })
      t.eq(#rim, 1)
      t.ok(rim[1].closed, "the rim is closed")
      t.eq(#rim[1].points, 5)
      t.eq(#sheet:silhouette({ 0, 0, -1 }, false), 0)
      refused(function() cube:silhouette({ 0, 0, 0 }) end, "^mesh_silhouette: ")
      refused(function() cube:silhouette({ 1, 0, 0 }, true, { { 0, 0, 0 }, { 0, 0, 1 } }) end, "^mesh_silhouette: ")
    end)
  end
  do
    -- Mid-surface, middle path and contiguous edges: the Python reference's figures.
    local function extreme_face(solid, sign)
      local best, z = 0, -math.huge
      for f = 0, solid.face_count - 1 do
        local h = sign * solid:face_inner_point(f).point[3]
        if h > z then best, z = f, h end
      end
      return best
    end

    t.test("mid_surface: an open tray's five walls at their mid-planes", function()
      local block = bs.Solid.cuboid(100, 60, 40)
      local tray = block:shell(2, { extreme_face(block, 1) }, 1e-3)
      local m = tray:mid_surface(nil, 1e-3)
      t.eq(#m.patches, 5)
      t.eq(#m.unmatched, 0)
      local area = 0
      for _, p in ipairs(m.patches) do
        t.near(p.thickness, 2, 1e-9)
        area = area + p.area
      end
      local want = 98 * 58 + 2 * (98 + 58) * 39
      t.ok(math.abs(area - want) <= 1e-9 * want, "area " .. area .. " vs " .. want)
      t.eq(m.sheet.face_count, 5)
      refused(function() bs.Solid.cuboid(10, 10, 10):mid_surface(2) end, "^mid_surface: ")
    end)

    t.test("middle_path: a prism's spine joins its end faces' centroids", function()
      local prism = bs.Solid.cuboid(10, 6, 80)
      local bottom, top = extreme_face(prism, -1), extreme_face(prism, 1)
      local c = prism:middle_path(bottom, top, 1e-3)
      local d = c.domain
      local a, b = c:point(d[1]), c:point(d[2])
      for k = 1, 3 do
        t.near(a[k], ({ 0, 0, -40 })[k], 1e-9)
        t.near(b[k], ({ 0, 0, 40 })[k], 1e-9)
      end
      t.ok(c.fit_error < 1e-9, "fit error " .. c.fit_error)
      refused(function() prism:middle_path(bottom, bottom) end, "^middle_path: ")
    end)

    t.test("contiguous_edges: a box's six loose faces meet along twelve edges", function()
      local faces = bs.Solid.cuboid(2, 2, 2):unstitch()
      t.eq(#faces, 6)
      local pairs_ = bs.contiguous_edges(faces, 1e-6)
      t.eq(#pairs_, 12)
      for _, p in ipairs(pairs_) do
        t.ok(p.full, "a whole pair")
        t.ok(p.gap < 1e-12, "gap " .. p.gap)
        t.near(p.overlap, 2, 1e-9)
      end
      t.eq(#bs.contiguous_edges({ bs.Solid.cuboid(2, 2, 2) }, 1e-6), 0)
    end)
  end
  do
    -- Planar constructions: the Python reference's test_profile_through_and_fit,
    -- test_profile_medial_axis and test_draft_sheet_and_evolved, figure for figure.
    local function rel(a, b, r, message) t.ok(math.abs(a - b) <= r * math.abs(b), (message or "") .. ": " .. a .. " vs " .. b) end
    local function refused(fn, words)
      local e = t.raises(fn, words)
      t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
    end

    t.test("planar constructions: a 2D spline through points and one fitted to them", function()
      local p = bs.Profile.through({ { 0, 0 }, { 1, 2 }, { 3, 3 }, { 5, 1 }, { 6, 4 } }, 3, false, { 1, 0 }, { 0, 1 })
      local start = p:point_at_length(0).point
      t.near(start[1], 0, 1e-12, "start x")
      t.near(start[2], 0, 1e-12, "start y")
      local ring = bs.Profile.through({ { 0, 0 }, { 4, 0 }, { 4, 3 }, { 0, 3 } }, 3, true)
      t.ok(ring:area_properties().area > 10, "the closed spline's area")
      refused(function() bs.Profile.through({ { 0, 0 }, { 4, 0 }, { 4, 3 } }, 3, true, { 1, 0 }) end, "^profile_through: ")
      local wave = {}
      for i = 0, 60 do wave[i + 1] = { i * 0.1, math.sin(i * 0.1) + 0.002 * math.sin(i * 1.7) } end
      local fitted, err = bs.Profile.fit(wave, 3, 0.01)
      t.ok(getmetatable(fitted) == bs.Profile, "fit gives a Profile")
      t.ok(err > 0 and err <= 0.01, "fit error " .. tostring(err))
      refused(function() bs.Profile.fit(wave, 3, 0) end, "^profile_fit: ")
    end)

    t.test("planar constructions: the medial axis of a rectangle and of a ring", function()
      local axis = bs.Profile.rect(10, 4):medial_axis(1e-4)
      t.eq(#axis, 5)
      local function has(x, y, r)
        for _, b in ipairs(axis) do
          for _, i in ipairs({ 1, #b.points }) do
            local q = b.points[i]
            if math.sqrt((q[1] - x) ^ 2 + (q[2] - y) ^ 2) < 1e-9 and math.abs(b.radii[i] - r) < 1e-9 then return true end
          end
        end
        return false
      end
      t.ok(has(-3, 0, 2) and has(3, 0, 2), "the spine's ends at (+-3, 0), radius 2")
      for _, c in ipairs({ { -5, -2 }, { 5, -2 }, { 5, 2 }, { -5, 2 } }) do t.ok(has(c[1], c[2], 0), "an end at a corner") end
      for _, b in ipairs(axis) do
        t.ok(b.error <= 1e-4 and not b.closed, "branch error " .. b.error)
        t.eq(#b.radii, #b.points)
        t.ok(getmetatable(b.curve) == bs.Profile, "the branch's curve is a Profile")
      end
      local ring = bs.Profile.from_loops({ bs.Profile.circle(10), bs.Profile.circle(4) }):medial_axis(1e-4)
      t.eq(#ring, 1)
      t.ok(ring[1].closed, "the ring's axis closes")
      for i, q in ipairs(ring[1].points) do
        t.near(math.sqrt(q[1] * q[1] + q[2] * q[2]), 7, 1e-9)
        t.near(ring[1].radii[i], 3, 1e-9)
      end
      refused(function() bs.Profile.rect(1, 1):medial_axis(-1) end, "^profile_medial_axis: ")
    end)

    t.test("planar constructions: a draft sheet and evolved solids", function()
      local sq = bs.Profile.rect(10, 10)
      local a = math.rad(10)
      local sheet = bs.Solid.draft_sheet(sq, XY, a, 5)
      rel(sheet:mass().area, 4 * 0.5 * (10 + 10 + 10 * math.tan(a)) * 5 / math.cos(a), 1e-6, "draft sheet area")
      local slab = bs.Solid.cuboid(100, 100, 1):translate(0, 0, 3.5)
      local stopped = bs.Solid.draft_sheet(sq, XY, a, 1, slab)
      rel(stopped:mass().area, 4 * 0.5 * (10 + 10 + 6 * math.tan(a)) * 3 / math.cos(a), 1e-4, "stopped draft sheet area")
      refused(function() bs.Solid.draft_sheet(sq, XY, a, 0) end, "^draft_sheet: ")
      local band = bs.Profile.polyline({ { 0, 0 }, { 1, 0 }, { 1, 2 }, { 0, 2 } }, true)
      rel(bs.Solid.evolved(sq, XY, band):mass().volume, 88, 1e-6, "evolved band volume")
      local chamfer = bs.Profile.polyline({ { 0, 0 }, { 1, 0 }, { 0, 1 } }, true)
      rel(bs.Solid.evolved(sq, XY, chamfer, true):mass().volume, 20 + 4 / 3, 1e-6, "evolved chamfer volume")
      local outside = bs.Profile.polyline({ { 1, 0 }, { 2, 0 }, { 2, 3 }, { 1, 3 } }, true)
      rel(bs.Solid.evolved(sq, XY, outside, true, "round"):mass().volume, (40 + 3 * pi) * 3, 1e-4, "evolved round volume")
      refused(function() bs.Solid.evolved(sq, XY, chamfer, true, "mitre") end, "^evolved: unknown join 'mitre' %(sharp or round%)")
      refused(function() bs.Solid.evolved(sq, XY, chamfer, true, "round") end, "^evolved: round joins")
    end)
  end
  do
    -- The mesh toolbox: the Python reference's figures exactly.
    local function refused(fn, words)
      local e = t.raises(fn, words)
      t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
    end
    local function cross(u, v) return { u[2] * v[3] - u[3] * v[2], u[3] * v[1] - u[1] * v[3], u[1] * v[2] - u[2] * v[1] } end
    local function sub(u, v) return { u[1] - v[1], u[2] - v[2], u[3] - v[3] } end
    local function dot(u, v) return u[1] * v[1] + u[2] * v[2] + u[3] * v[3] end
    local function volume(m)
      local p, sum = m.positions, 0
      for _, tri in ipairs(m.indices) do
        sum = sum + dot(p[tri[1] + 1], cross(p[tri[2] + 1], p[tri[3] + 1])) / 6
      end
      return sum
    end
    local function area(m)
      local p, sum = m.positions, 0
      for _, tri in ipairs(m.indices) do
        local a = p[tri[1] + 1]
        local c = cross(sub(p[tri[2] + 1], a), sub(p[tri[3] + 1], a))
        sum = sum + math.sqrt(dot(c, c)) / 2
      end
      return sum
    end
    local M = bs.TriangleMesh

    t.test("mesh_toolbox: booleans, split and contains on two boxes", function()
      local a = M.box({ 0, 0, 0 }, { 1, 1, 1 })
      local b = M.box({ 0.5, 0.5, 0.5 }, { 1.5, 1.5, 1.5 })
      t.near(volume(a:union(b)), 1.875, 1e-9, "union")
      t.near(volume(a:difference(b)), 0.875, 1e-9, "difference")
      t.near(volume(a:intersection(b)), 0.125, 1e-9, "intersection")
      local outside, inside = a:split(b)
      t.near(volume(outside), 0.875, 1e-9, "split outside")
      t.near(volume(inside), 0.125, 1e-9, "split inside")
      local far = M.box({ 5, 5, 5 }, { 6, 6, 6 })
      local o, i = a:split(far)
      t.near(volume(o), 1.0, 1e-9, "split far outside")
      t.eq(i, nil)
      refused(function() a:intersection(far) end, "^triangle_mesh_boolean: the result is empty")
      t.eq(a:contains({ 0.5, 0.5, 0.5 }), "inside")
      t.eq(a:contains({ 1.5, 0.5, 0.5 }), "outside")
    end)

    t.test("mesh_toolbox: primitives, polylines and a pipe", function()
      t.eq(M.ico_sphere({ 0, 0, 0 }, 1, 2).triangle_count, 320)
      t.eq(M.quad_sphere({ 0, 0, 0 }, 1, 3).triangle_count, 108)
      t.near(volume(M.cylinder({ 0, 0, 0 }, { 0, 0, 2 }, 1, 8)), 8 * math.sqrt(0.5), 1e-9, "cylinder")
      local holed = M.from_polylines({ { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 } },
        { { { 0.25, 0.25, 0 }, { 0.25, 0.75, 0 }, { 0.75, 0.75, 0 }, { 0.75, 0.25, 0 } } })
      t.eq(holed.vertex_count, 8)
      t.eq(holed.triangle_count, 8)
      t.near(area(holed), 0.75, 1e-12, "from_polylines area")
      local axis = bs.NurbsCurve({ { 0, 0, 0 }, { 0, 0, 4 } }, 1)
      t.near(volume(M.pipe(axis, 1, 8)), 16 * math.sqrt(0.5), 1e-9, "pipe")
    end)

    t.test("mesh_toolbox: editing, evaluation and unwrap on a cube", function()
      local cube = M.box({ 0, 0, 0 }, { 2, 2, 2 })
      local fine = cube:subdivided(1, false)
      t.eq(fine.triangle_count, 48)
      t.near(volume(fine), 8, 1e-9, "subdivided volume")
      t.eq(cube:unwelded().vertex_count, 36)
      local _, collapsed = cube:collapsed_short_edges(0.1)
      t.eq(collapsed, 0)
      local _, healed = cube:naked_edges_healed(0.1)
      t.eq(healed, 0)
      local p = cube:point_at(0, { 1, 0, 0 })
      local first = cube.positions[cube.indices[1][1] + 1]
      for k = 1, 3 do t.eq(p[k], first[k]) end
      local n = cube:normal_at(0, { 1, 1, 1 })
      t.near(math.sqrt(dot(n, n)), 1, 1e-12, "normal length")
      local u = cube:unwrapped()
      t.eq(u.chart_count, 6)
      t.eq(#u.charts, 12)
      for _, c in ipairs(u.charts) do t.ok(c >= 0 and c < 6, "chart " .. c) end
      t.eq(#u.uvs, 12)
      for _, tri in ipairs(u.uvs) do
        for _, uv in ipairs(tri) do
          t.ok(uv[1] >= 0 and uv[1] <= 1 and uv[2] >= 0 and uv[2] <= 1, ("uv %s %s"):format(uv[1], uv[2]))
        end
      end
      refused(function() cube:offset(0) end, "^triangle_mesh_offset: ")
    end)

    -- A PNG of `w` x `h` RGB pixels (`rgb` a flat byte list, rows top first), deflate-stored so no
    -- zlib is needed: the CRC32 and Adler-32 by hand.
    local function png(w, h, rgb)
      local bit = require("bit")
      local crc_table = {}
      for n = 0, 255 do
        local c = n
        for _ = 1, 8 do
          if bit.band(c, 1) ~= 0 then c = bit.bxor(0xEDB88320, bit.rshift(c, 1)) else c = bit.rshift(c, 1) end
        end
        crc_table[n] = c
      end
      local function crc(s)
        local c = 0xFFFFFFFF
        for i = 1, #s do c = bit.bxor(crc_table[bit.band(bit.bxor(c, s:byte(i)), 0xFF)], bit.rshift(c, 8)) end
        return bit.bxor(c, 0xFFFFFFFF)
      end
      local function be32(v)
        return string.char(bit.band(bit.rshift(v, 24), 0xFF), bit.band(bit.rshift(v, 16), 0xFF), bit.band(bit.rshift(v, 8), 0xFF),
          bit.band(v, 0xFF))
      end
      local function chunk(kind, data) return be32(#data) .. kind .. data .. be32(crc(kind .. data)) end
      local raw = {}
      for y = 0, h - 1 do
        raw[#raw + 1] = string.char(0)
        for x = 0, 3 * w - 1 do raw[#raw + 1] = string.char(rgb[3 * w * y + x + 1]) end
      end
      raw = table.concat(raw)
      local a, b = 1, 0
      for i = 1, #raw do
        a = (a + raw:byte(i)) % 65521
        b = (b + a) % 65521
      end
      local n = #raw
      local zlib = string.char(0x78, 0x01, 0x01, n % 256, math.floor(n / 256), 255 - n % 256, 255 - math.floor(n / 256)) .. raw
        .. be32(b * 65536 + a)
      return "\137PNG\r\n\26\n" .. chunk("IHDR", be32(w) .. be32(h) .. string.char(8, 2, 0, 0, 0)) .. chunk("IDAT", zlib)
        .. chunk("IEND", "")
    end

    t.test("mesh_toolbox: colours from an image on a unit square", function()
      -- Top row red, green; bottom row blue, white.
      local quad = png(2, 2, { 255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 255 })
      local sq = M.plane({ 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 })
      local uvs = sq:projected_uvs("planar")
      t.eq(#uvs, sq.triangle_count)
      local p = sq.positions
      for i, tri in ipairs(sq.indices) do
        for k = 1, 3 do
          t.near(uvs[i][k][1], p[tri[k] + 1][1], 1e-12, "u")
          t.near(uvs[i][k][2], p[tri[k] + 1][2], 1e-12, "v")
        end
      end
      local function want(right, upper)
        if not right and not upper then return { 0, 0, 1, 1 } end -- blue
        if right and not upper then return { 1, 1, 1, 1 } end -- white
        if not right and upper then return { 1, 0, 0, 1 } end -- red
        return { 0, 1, 0, 1 } -- green
      end
      local function same(got, expected, message)
        for k = 1, 4 do t.near(got[k], expected[k], 1e-9, message) end
      end
      local got = sq:vertex_colours(quad, uvs, "nearest", "clamp")
      t.eq(#got, sq.vertex_count)
      for i, q in ipairs(p) do same(got[i], want(q[1] > 0.5, q[2] > 0.5), "nearest bottom") end
      -- Top origin: the rows swap.
      local top = sq:vertex_colours(quad, uvs, "nearest", "clamp", "top")
      for i, q in ipairs(p) do same(top[i], want(q[1] > 0.5, q[2] <= 0.5), "nearest top") end
      -- One coordinate a vertex: the image's centre blends all four texels equally.
      local centre = {}
      for i = 1, sq.vertex_count do centre[i] = { 0.5, 0.5 } end
      for _, c in ipairs(sq:vertex_colours(quad, centre)) do same(c, { 0.5, 0.5, 0.5, 1 }, "bilinear centre") end
      local ply = sq:coloured_file(got, "ply-ascii")
      t.ok(ply:find("property uchar red", 1, true) ~= nil, "ply has colours")
      t.ok(ply:find(" 0 255 0 255", 1, true) ~= nil, "ply has green")
      t.ok(sq:coloured_file(got, "gltf"):find("COLOR_0", 1, true) ~= nil, "gltf has COLOR_0")
      refused(function() sq:projected_uvs(7) end, "^triangle_mesh_project_uvs: projection 7")
      refused(function() sq:vertex_colours("not a png", uvs) end, "^triangle_mesh_vertex_colours: the image could not be decoded")
      refused(function() sq:vertex_colours(quad, uvs, "bilinear", "mirror") end, "^triangle_mesh_vertex_colours: wrap must be one of")
      refused(function() sq:coloured_file({ got[1] }, "ply") end, "^triangle_mesh_coloured_file: ")
    end)

  end
  do
    -- Feature extents: the Python reference's test (test_feature_extents), figure for figure.
    local function rel(a, b, r, message) t.ok(math.abs(a - b) <= r * math.abs(b), (message or "") .. ": " .. a .. " vs " .. b) end
    local function refused(fn, words)
      local e = t.raises(fn, words)
      t.ok(is_build_error(e), "a BuildError: " .. tostring(e))
    end

    t.test("feature_extents: up to next, thin walls, up to a face, to a vertex, to a plane", function()
      local B, S = bs.FeatureBound, bs.FeatureSpec
      -- A plate z in [0, 10]: a 10 x 10 pocket cut down from its top up to next goes through it.
      local rect = bs.Profile.rect(10, 10)
      local plate = bs.Solid.cuboid(40, 40, 10):translate(0, 0, 5)
      local down = { 0, 0, 10, 1, 0, 0, 0, -1, 0, 0, 0, -1 }
      local cut = bs.Solid.extrude_feature(rect, down, S.new(B.to_next(), { operation = "cut" }), plate, nil, 1e-3)
      rel(cut:mass().volume, 16000 - 1000, 1e-9, "up to next")
      -- Thin mid-plane walls, 1 in and 2 out, 3 each side of the sketch.
      local thin = bs.Solid.extrude_feature(rect, XY, S.symmetric(6, { thin_inside = 1, thin_outside = 2 }))
      rel(thin:mass().volume, (196 - 64) * 6, 1e-9, "thin walls")
      -- Up to the underside of a lid z in [12, 20], 2 short of it.
      local lid = bs.Solid.cuboid(60, 60, 8):translate(0, 0, 16)
      local under, low = 0, math.huge
      for f = 0, lid.face_count - 1 do
        local z = lid:face_inner_point(f).point[3]
        if z < low then under, low = f, z end
      end
      local boss = bs.Solid.extrude_feature(rect, XY, S(B.to_face(under, -2)), nil, lid, 1e-3)
      rel(boss:mass().volume, 1000, 1e-9, "up to a face")
      -- A quarter revolution to a vertex: +x turns toward -z about +y.
      local square = bs.Profile.rect(2, 2)
      local quarter = bs.Solid.revolve_feature(square, XY, { -6, 0 }, { -6, 1 }, S.new(B.to_point({ -6, 5, -3 })))
      rel(quarter:mass().volume, 12 * math.pi, 1e-6, "to a vertex")
      -- A sweep up a line to the plane z = 7.
      local path = bs.SweepPath.at({ 0, 0, 0 }):line_to({ 0, 0, 20 })
      local swept = bs.Solid.sweep_feature(square, XY, path, S.new(B.to_plane({ 0, 0, 7 }, { 0, 0, 1 })))
      rel(swept:mass().volume, 28, 1e-9, "to a plane")
      t.eq(B.new().kind, "none")
      t.eq(getmetatable(B()), B)
      refused(function() bs.Solid.extrude_feature(rect, XY, S.new(B.distance(1), { operation = "join" })) end,
        "^extrude_feature: a join, cut or intersect needs a target body")
      refused(function() bs.Solid.extrude_feature(rect, XY, S.new(B.new("sideways"))) end, "^feature: bound ")
    end)
  end
  do
    -- Curve-curve hits and deviation, curve and ray against a body's faces, ray shoot, surface
    -- intersection and mesh line/plane/inside: the Python reference's figures.
    local TOL = 1e-6
    local function line(a, b) return bs.NurbsCurve.new({ a, b }, 1) end
    local function polyline_length(points)
      local s = 0
      for i = 2, #points do
        local a, b = points[i - 1], points[i]
        s = s + math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
      end
      return s
    end

    t.test("intersection_queries: curve hits and deviation", function()
      local a = line({ 0, 0, 0 }, { 4, 0, 0 })
      local hits = a:curve_hits(line({ 1, 0, 0 }, { 3, 0, 0 }), TOL)
      t.eq(#hits, 1)
      t.eq(hits[1].overlap, true)
      t.near(hits[1].a0, 0.25, 1e-8)
      t.near(hits[1].a1, 0.75, 1e-8)
      t.near(hits[1].b0, 0, 1e-8)
      t.near(hits[1].b1, 1, 1e-8)
      hits = a:curve_hits(line({ 1, -1, 0 }, { 1, 1, 0 }), TOL)
      t.eq(#hits, 1)
      t.eq(hits[1].overlap, false)
      t.near(hits[1].a0, 0.25, 1e-9)
      t.near(hits[1].b0, 0.5, 1e-9)
      t.ok(all_near(hits[1].point_a0, { 1, 0, 0 }, 1e-9), "point_a0")
      t.eq(#a:curve_hits(line({ 1, -1, 1 }, { 1, 1, 1 }), TOL), 0)
      t.raises(function() a:curve_hits(line({ 1, -1, 0 }, { 1, 1, 0 }), -1) end, "^nurbs_curve_curve_hits: ")
      local d = line({ 0, 0, 0 }, { 1, 0, 0 }):deviation(line({ 0, 1, 0 }, { 1, 2, 0 }), 1e-9)
      t.near(d.max_distance, 2, 1e-9)
      t.near(d.max_t_a, 1, 1e-6)
      t.near(d.max_t_b, 1, 1e-6)
      t.near(d.min_distance, 1, 1e-9)
      t.near(d.min_t_a, 0, 1e-6)
      t.near(d.min_t_b, 0, 1e-6)
    end)

    t.test("intersection_queries: curve and ray hits, ray shoot, a point inside", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local hits = cube:curve_hits(line({ -3, 0.3, 0.2 }, { 3, 0.3, 0.2 }), TOL)
      t.eq(#hits, 2)
      t.eq(hits[1].kind, "cross")
      t.eq(hits[2].kind, "cross")
      t.near(hits[1].t0, 1 / 3, 1e-9)
      t.near(hits[2].t0, 2 / 3, 1e-9)
      t.ok(all_near(hits[1].normal, { -1, 0, 0 }, 1e-9), "first normal")
      t.eq(#cube:curve_hits(line({ -3, 0.3, 0.2 }, { 3, 0.3, 0.2 }), TOL, hits[1].face), 1)
      t.raises(function() cube:curve_hits(line({ -3, 0.3, 0.2 }, { 3, 0.3, 0.2 }), TOL, 99) end, "^solid_curve_hits: ")
      local rays = cube:ray_hits({ 0.3, 0.2, 5 }, { 0, 0, -1 }, TOL)
      t.eq(#rays, 2)
      t.near(rays[1].t0, 4, 1e-9)
      t.near(rays[2].t0, 6, 1e-9)
      t.eq(#cube:ray_hits({ 0.3, 0.2, 5 }, { 0, 0, 1 }, TOL), 0)
      local bounces = bs.ray_shoot({ cube, cube:translate(-10, 0, 0) }, { -5, 0, 0 }, { 1, 0, 0 }, 3, TOL)
      t.eq(#bounces, 3)
      local xs, bodies = { -1, -9, -1 }, { 0, 1, 0 }
      for i = 1, 3 do
        t.near(bounces[i].point[1], xs[i], 1e-8)
        t.eq(bounces[i].body, bodies[i])
      end
      t.raises(function() bs.ray_shoot({ cube }, { -5, 0, 0 }, { 0, 0, 0 }, 3, TOL) end, "^ray_shoot: ")
      t.eq(cube:contains(cube:point_inside()), "inside")
    end)

    t.test("intersection_queries: two flat surfaces meet on a line", function()
      local flat = bs.NurbsSurface.new({ { -1, -1, 0 }, { 1, -1, 0 }, { -1, 1, 0 }, { 1, 1, 0 } }, { 2, 2 }, 1, 1)
      local wall = bs.NurbsSurface.new({ { 0, -1, -1 }, { 0, 1, -1 }, { 0, -1, 1 }, { 0, 1, 1 } }, { 2, 2 }, 1, 1)
      local x = flat:intersect(wall, TOL)
      t.ok(#x.chains > 0, "chains")
      t.eq(#x.overlaps, 0)
      local total = 0
      for _, c in ipairs(x.chains) do total = total + polyline_length(c.points) end
      t.near(total, 2, 1e-6)
    end)

    t.test("modelling_extras: flip, two-distance and angle chamfers, tolerances, booleans over lists, minimal box", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      t.eq(cube:flip():mass().inverted, true)
      local back = cube:flip():flip()
      t.near(back:mass().volume, 8, 1e-9, "volume")
      t.eq(back:mass().inverted, false)
      t.raises(function() cube:flip({ 9 }) end, "^flip: face 9 of 6")

      local c = bs.Solid.cuboid(10, 10, 10)
      local face = c.edge_rows[1].faces[1]
      local two = c:chamfer_two_distances({ 0 }, face, 1, 2)
      t.eq(two.face_count, 7)
      t.near(two:mass().volume, 990, 1e-6, "two distances")
      t.near(c:chamfer_two_distances({ 0 }, face, 2, 1):mass().volume, 990, 1e-6, "swapped")
      t.near(c:chamfer_angle({ 0 }, face, 1, math.atan(2)):mass().volume, 990, 1e-6, "angle")
      t.raises(function() c:chamfer_angle({ 0 }, face, 1, 3.0) end, "^chamfer: ")

      t.eq(cube:is_tolerant(0), false)
      t.eq(cube:reset_tolerances():is_tolerant(0), false)
      t.raises(function() cube:is_tolerant(99) end, "^edge_is_tolerant: edge 99 of ")

      local plate = bs.Solid.cuboid(10, 10, 1)
      local pegs = {}
      for _, x in ipairs({ -2.5, 2.5 }) do
        for _, y in ipairs({ -2.5, 2.5 }) do pegs[#pegs + 1] = bs.Solid.cylinder(1, 3):translate(x, y, -1.5) end
      end
      local cut = bs.Solid.boolean_many({ plate }, pegs, "cut", 1e-5)
      t.eq(#cut, 1)
      t.near(cut[1]:mass().volume, 100 - 4 * math.pi, 1e-6, "plate")
      local cubes = {}
      for i = 0, 3 do cubes[#cubes + 1] = bs.Solid.cuboid(1, 1, 1):translate(i, 0, 0) end
      local joined = bs.Solid.boolean_many(cubes, {}, "join", 1e-5)
      t.eq(#joined, 1)
      t.near(joined[1]:mass().volume, 4, 1e-9, "join")
      local far = bs.Solid.cuboid(1, 1, 1):translate(50, 50, 50)
      t.raises(function() bs.Solid.boolean_many({ cubes[1], far }, { cubes[1] }, "common", 1e-5) end, "^boolean_many: target 1: ")
      t.raises(function() bs.Solid.boolean_many({}, cubes, "cut") end, "^boolean_many: no targets")
      t.raises(function() bs.Solid.boolean_many({ plate }, pegs, "xor") end, "^boolean_many: op ")

      local n = math.sqrt(14)
      local block = bs.Solid.cuboid(6, 4, 2):rotate({ { 0, 0, 0 }, { 1 / n, 2 / n, 3 / n } }, 0.7)
      local m = block:minimal_box(1e-6)
      t.eq(getmetatable(m), bs.OrientedBox)
      local h = m.half
      t.near(8 * h[1] * h[2] * h[3] / 48, 1, 1e-3, "minimal box volume")
      t.ok(h[1] >= h[2] and h[2] >= h[3], "half " .. table.concat(h, ", "))
      t.raises(function() block:minimal_box(0 / 0) end, "^minimal_box: ")
    end)

    t.test("curve_mesh_extras: ellipsoid, Hermite spline, torsion, perpendicular frames, mesh measure", function()
      local e = bs.Solid.ellipsoid(1, 2, 3)
      t.eq(e.face_count, 1)
      t.near(e:mass().volume, 8 * math.pi, 1e-6, "ellipsoid volume")
      t.raises(function() bs.Solid.ellipsoid(1, 0, 1) end, "^ellipsoid: ")

      -- the twisted cubic (t, t^2, t^3): torsion 3 at t = 0 and 3/19 at t = 1
      local c = bs.NurbsCurve.hermite({ { 0, 0, 0 }, { 1, 1, 1 } }, { { 1, 0, 0 }, { 1, 2, 3 } })
      local p = c:point(0.5)
      t.near(p[1], 0.5, 1e-12, "x")
      t.near(p[2], 0.25, 1e-12, "y")
      t.near(p[3], 0.125, 1e-12, "z")
      t.near(c:torsion(0), 3, 1e-12, "torsion at 0")
      t.near(c:torsion(1), 3 / 19, 1e-12, "torsion at 1")
      t.raises(function() c:torsion(2) end, "^nurbs_curve_torsion: ")
      t.raises(function() bs.NurbsCurve.hermite({ { 0, 0, 0 } }, { { 1, 0, 0 } }) end, "^nurbs_curve_hermite: ")
      t.raises(function() bs.NurbsCurve.hermite({ { 0, 0, 0 }, { 1, 1, 1 } }, { { 1, 0, 0 } }) end,
        "^nurbs_curve_hermite: 2 points need 2 tangents, got 1")

      local frames = c:perpendicular_frames({ 0, 0.3, 0.9 })
      t.eq(#frames, 3)
      t.eq(getmetatable(frames[1]), bs.Frame)
      local at = c:point(0.3)
      for i = 1, 3 do t.near(frames[2].origin[i], at[i], 1e-12, "frame 2 origin") end
      local alone = c:perpendicular_frames({ 0.9 })[1]
      for i = 1, 3 do t.near(frames[3].y[i], alone.y[i], 1e-9, "frame 3 y") end
      t.raises(function() c:perpendicular_frames({ 1.5 }) end, "^nurbs_curve_perpendicular_frames: ")
      t.eq(#c:perpendicular_frames({}), 0)

      local positions = {}
      for k = 0, 7 do
        positions[k + 1] = { 10 + bit.band(k, 1), 20 + bit.band(bit.rshift(k, 1), 1), 30 + bit.band(bit.rshift(k, 2), 1) }
      end
      local triangles = {}
      for _, q in ipairs({ { 0, 2, 3, 1 }, { 4, 5, 7, 6 }, { 0, 1, 5, 4 }, { 2, 6, 7, 3 }, { 0, 4, 6, 2 }, { 1, 3, 7, 5 } }) do
        triangles[#triangles + 1] = { q[1], q[2], q[3] }
        triangles[#triangles + 1] = { q[1], q[3], q[4] }
      end
      local m = bs.TriangleMesh.new(positions, triangles):measure()
      t.near(m.area, 6, 1e-12, "cube area")
      t.near(m.volume, 1, 1e-12, "cube volume")
      local want = { 10.5, 20.5, 30.5 }
      for i = 1, 3 do t.near(m.centroid[i], want[i], 1e-12, "cube centroid") end
      local flat = bs.TriangleMesh.new({ { 0, 0, 0 }, { 3, 0, 0 }, { 0, 3, 0 } }, { { 0, 1, 2 } }):measure()
      t.near(flat.area, 4.5, 1e-12, "flat area")
      t.near(flat.volume, 0, 1e-12, "flat volume")
      local fc = { 1, 1, 0 }
      for i = 1, 3 do t.near(flat.centroid[i], fc[i], 1e-12, "flat centroid") end
    end)

    t.test("intersection_queries: mesh line, polyline, plane and inside", function()
      local mesh = bs.TriangleMesh.new({ { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { 1, 0, 1 }, { 1, 1, 1 }, { 0, 1, 1 } },
        { { 0, 2, 1 }, { 0, 3, 2 }, { 4, 5, 6 }, { 4, 6, 7 }, { 0, 1, 5 }, { 0, 5, 4 }, { 1, 2, 6 }, { 1, 6, 5 }, { 2, 3, 7 }, { 2, 7, 6 },
          { 3, 0, 4 }, { 3, 4, 7 } })
      local hits = mesh:line_hits({ 0.25, 0.6, 5 }, { 0, 0, -1 })
      t.eq(#hits, 2)
      t.near(hits[1].t, 4, 1e-12)
      t.near(hits[2].t, 5, 1e-12)
      hits = mesh:polyline_hits({ { 0.25, 0.6, 2 }, { 0.25, 0.6, 0.5 }, { 2, 0.6, 0.5 } })
      t.eq(#hits, 2)
      t.near(hits[1].t, 1 / 1.5, 1e-12)
      t.near(hits[2].t, 1 + 0.75 / 1.75, 1e-12)
      local sections = mesh:plane_section({ 0, 0, 0.5 }, { 0, 0, 1 })
      t.eq(#sections, 1)
      t.eq(sections[1].closed, true)
      t.near(polyline_length(sections[1].points), 4, 1e-9)
      t.eq(#mesh:plane_section({ 0, 0, 2 }, { 0, 0, 1 }), 0)
      t.raises(function() mesh:plane_section({ 0, 0, 0.5 }, { 0, 0, 0 }) end, "^triangle_mesh_plane_section: ")
      t.eq(mesh:contains({ 0.5, 0.4, 0.3 }), "inside")
      t.eq(mesh:contains({ 1.5, 0.4, 0.3 }), "outside")
      t.eq(mesh:contains({ 1, 0.4, 0.3 }, 1e-9), "on")
    end)
  end

  -- ---- assembly mass, units (the mass report and the unit list are JSON text) ----

  -- A top-level number of the mass report (the parts' rows taken out first).
  local function mass_figure(report, key)
    local top = report:gsub('"parts":%s*%b[]', "")
    return tonumber(top:match('"' .. key .. '":%s*([-%deE.+]+)'))
  end

  t.test("assembly mass properties by the parallel-axis theorem", function()
    local cube = bs.Solid.cuboid(2, 2, 2):named("brick")
    local pair = bs.Assembly("pair")
    pair:place(cube, XY, "a")
    pair:place(cube, { 10, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, "b")
    local m = pair:mass_properties(2.7, { a = 7.85 })
    local mass = mass_figure(m, "mass")
    t.near(mass, 8 * (7.85 + 2.7), 1e-9 * 84.4)
    local cx = tonumber(m:gsub('"parts":%s*%b[]', ""):match('"centroid":%s*%[%s*([-%deE.+]+)'))
    t.near(cx, 10 * 2.7 / 10.55, 1e-9 * cx)
    local parts = m:match('"parts":%s*(%b[])')
    local paths = {}
    for p in parts:gmatch('"path":%s*"([^"]*)"') do paths[#paths + 1] = p end
    t.eq(table.concat(paths, ","), "a,b")
    t.near(tonumber(parts:match('"density":%s*([-%deE.+]+)')), 7.85, 1e-12)
    t.ok(parts:find('"name":%s*"brick"') ~= nil, parts)
    t.ok(m:find('"accuracy_met":%s*true') ~= nil, m)
    t.near(mass_figure(pair:mass_properties(nil, { brick = 1 }), "mass"), 16, 1e-9 * 16)
    t.raises(function() pair:mass_properties(1, { c = 1 }) end, "assembly_mass: 'c' names no placement or part")
    t.raises(function() bs.Assembly("empty"):mass_properties() end, "assembly_mass: the assembly has no parts")
  end)

  t.test("units convert, evaluate, format and list", function()
    t.near(bs.Units.convert(1, "in", "mm"), 25.4, 1e-12)
    t.near(bs.Units.convert(1, "cm^2", "mm^2"), 100, 1e-12)
    t.near(bs.Units.convert(180, "deg", "rad"), pi, 1e-12)
    t.raises(function() bs.Units.convert(1, "mm^2", "in") end, "convert: `mm%^2` is an area, `in` a length")
    t.near(bs.Units.evaluate("1 in + 3 mm", "mm"), 28.4, 1e-12)
    t.near(bs.Units.evaluate("2 + 1 in", "in"), 3, 1e-12)
    t.raises(function() bs.Units.evaluate("w + 1", "mm") end, "evaluate: unknown name `w`")
    t.eq(bs.Units.format(12.7, "mm", 2), "12.70 mm")
    t.eq(bs.Units.format(12.7, "mm"), "12.700 mm")
    t.eq(bs.Units.format(0.1, "in", -1), "0.1 in")
    local names = {}
    for n in bs.Units.list():gmatch('"name":%s*"([^"]*)"') do names[#names + 1] = n end
    t.ok(#names >= 7, tostring(#names))
    t.eq(table.concat(names, ",", 1, 7), "mm,cm,m,in,ft,deg,rad")
    local all = "," .. table.concat(names, ",") .. ","
    for _, n in ipairs({ "kg", "s", "N" }) do t.ok(all:find("," .. n .. ",", 1, true) ~= nil, n .. " is listed") end
  end)

  t.test("units mass, time and quantities", function()
    t.near(bs.Units.convert(1, "kg", "g"), 1000, 1e-9)
    t.near(bs.Units.convert(1, "h", "s"), 3600, 1e-9)
    t.eq(bs.Units.simplify("mm*mm/s"), "mm^2/s")
    t.eq(bs.Units.simplify("(N*m)/(N)"), "m")
    local q = bs.Units.parse("3 N*m/m")
    t.eq(q.value, 3)
    t.eq(q.unit, "N")
    q = bs.Units.parse("1 in + 3 mm")
    t.near(q.value, 28.4, 1e-9)
    t.eq(q.unit, "mm")
    t.raises(function() bs.Units.parse("w + 1") end, "parse")
  end)

  t.test("nurbs curve recognize and reduce degree", function()
    local h = math.sqrt(0.5)
    local arc = bs.NurbsCurve.new({ { 2, 0, 0 }, { 2, 2, 0 }, { 0, 2, 0 } }, 2, { 1, h, 1 })
    local r = arc:recognize(1e-9)
    t.eq(r.kind, "arc")
    t.near(r.radius, 2, 1e-9)
    t.near(r.normal[3], 1, 1e-9)
    t.near(r.angles[2] - r.angles[1], pi / 2, 1e-9)
    t.ok(r.plane ~= nil)
    local line = bs.NurbsCurve.new({ { 0, 0, 0 }, { 1, 0, 0 }, { 2, 0, 0 }, { 3, 0, 0 } }, 3)
    r = line:recognize(1e-9)
    t.eq(r.kind, "line")
    t.near(r.radius, 3, 1e-9)
    local free = bs.NurbsCurve.new({ { 0, 0, 0 }, { 1, 2, 0 }, { 2, -1, 1 }, { 3, 0, 0 } }, 3)
    r = free:recognize(1e-6)
    t.eq(r.kind, "none")
    t.eq(r.deviation, nil)
    t.eq(r.plane, nil)
    local cubic = bs.NurbsCurve.new({ { 0, 0, 0 }, { 2 / 3, 4 / 3, 0 }, { 5 / 3, 4 / 3, 1 / 3 }, { 3, 0, 1 } }, 3)
    local q = cubic:reduce_degree(2, 1e-9)
    t.eq(q.degree, 2)
    t.ok(q.fit_error ~= nil and q.fit_error < 1e-9, tostring(q.fit_error))
    t.raises(function() cubic:reduce_degree(3, 1e-9) end, "nurbs_curve_reduce_degree")
  end)

  -- Python's test_nurbs_surface_reduce_degree_and_curve_end_condition.
  t.test("nurbs surface reduce degree and curve end condition", function()
    -- A surface quadratic in u (z = 2u(1-u) at its middle control point), linear in v.
    local net = { { 0, 0, 0 }, { 0, 1, 0 }, { 1, 0, 1 }, { 1, 1, 1 }, { 2, 0, 0 }, { 2, 1, 0 } }
    local s = bs.NurbsSurface.new(net, { 3, 2 }, 2, 1)
    local e = s:elevate("u")
    local r = e:reduce_degree("u", 2, 1e-9)
    t.eq(r.degree_u, 2)
    t.eq(r.degree_v, 1)
    t.ok(r.fit_error ~= nil and r.fit_error < 1e-9, tostring(r.fit_error))
    t.ok(all_near(r:point_at(0.3, 0.6), s:point_at(0.3, 0.6), 1e-9), "the lowered surface keeps its points")
    local flat = s:reduce_degree("u", 1, 0.05)
    t.eq(flat.degree_u, 1)
    t.ok(flat.counts[1] > 2, tostring(flat.counts[1]))
    t.eq(flat.counts[2], 2)
    t.ok(flat.fit_error <= 0.05, tostring(flat.fit_error))
    local fd, sd = flat.domain, s.domain
    t.ok(same(fd[1], sd[1]) and same(fd[2], sd[2]), "the domain kept")
    local err = t.raises(function() e:reduce_degree("u", 3, 1e-9) end, "nurbs_surface_reduce_degree: ")
    t.ok(is_build_error(err), tostring(err))
    local rational = bs.NurbsSurface.new(net, { 3, 2 }, 2, 1, { 1, 1, 2, 2, 1, 1 })
    t.raises(function() rational:reduce_degree("u", 1, 0.1) end, "nurbs_surface_reduce_degree: .*rational")
    -- A cubic Bezier's ends set: only the nearest control points move, the other end holds.
    local cubic = bs.NurbsCurve.new({ { 0, 0, 0 }, { 1, 1, 0 }, { 2, 1, 0 }, { 3, 0, 0 } }, 3)
    local lo, hi = cubic.domain[1], cubic.domain[2]
    local p = cubic:set_end_condition("start", { 0, -1, 0 })
    local pc, cc = p.control_points, cubic.control_points
    t.eq(#pc, 4)
    t.ok(all_near(p:point(lo), { 0, -1, 0 }, 1e-12), "the start moved")
    for i = 2, 4 do t.ok(same(pc[i], cc[i]), "control point " .. i .. " unchanged") end
    local c = cubic:set_end_condition("end", { 3, 0, 1 }, { 0, 0, 1 }, { 0, 1, 0 })
    t.eq(#c.control_points, 6)
    t.ok(all_near(c:point(hi), { 3, 0, 1 }, 1e-12), "the end moved")
    t.ok(all_near(c:point(lo), { 0, 0, 0 }, 1e-12), "the start held")
    t.near(c:curvature(hi).kappa, 1, 1e-9)
    t.near(c:curvature(lo).kappa, cubic:curvature(lo).kappa, 1e-9)
    local line = bs.NurbsCurve.new({ { 0, 0, 0 }, { 1, 0, 0 } }, 1)
    t.raises(function() line:set_end_condition("start", { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }) end, "nurbs_curve_set_end_condition: ")
    t.raises(function() cubic:set_end_condition("middle", { 0, 0, 0 }) end, "nurbs_curve_set_end_condition: ")
    t.raises(function() cubic:set_end_condition("end", { 0, 0, 0 }, nil, { 0, 1, 0 }) end,
      "nurbs_curve_set_end_condition: a curvature needs a tangent")
  end)

  t.test("points projected onto solids and meshes", function()
    local cube = bs.Solid.cuboid(2, 2, 2)
    local hits = bs.project_points_to_solids({ cube }, { { 0, 0, 10 }, { 5, 5, 10 } }, { 0, 0, -1 })
    t.eq(#hits, 2)
    t.eq(hits[1].index, 0)
    t.eq(hits[2].index, 0)
    t.near(hits[1].t, 9, 1e-9)
    t.near(hits[1].point[3], 1, 1e-9)
    t.near(hits[2].t, 11, 1e-9)
    t.near(hits[2].point[3], -1, 1e-9)
    t.raises(function() bs.project_points_to_solids({ cube }, { { 0, 0, 10 } }, { 0, 0, 0 }) end, "project_points_to_solids")
    local square = bs.TriangleMesh.new({ { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 } }, { { 0, 1, 2 }, { 0, 2, 3 } })
    hits = bs.project_points_to_meshes({ square }, { { 0.25, 0.5, 5 } }, { 0, 0, 1 })
    t.eq(#hits, 1)
    t.eq(hits[1].target, 0)
    t.near(hits[1].t, -5, 1e-9)
  end)

  t.test("mesh sample points and profile hatch lines", function()
    local square = bs.TriangleMesh.new({ { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 } }, { { 0, 1, 2 }, { 0, 2, 3 } })
    local a, b = square:sample_points(50, 7), square:sample_points(50, 7)
    t.eq(#a, 50)
    for i = 1, 50 do
      local p = a[i]
      t.ok(p.point[1] >= 0 and p.point[1] <= 1 and p.point[2] >= 0 and p.point[2] <= 1, "inside the square")
      t.ok(p.triangle == 0 or p.triangle == 1, "triangle 0 or 1")
      t.ok(all_near(p.point, b[i].point, 0) and p.triangle == b[i].triangle, "the same seed, the same points")
    end
    local lines = bs.Profile.rect(10, 10):hatch_lines("ANSI31")
    t.ok(#lines > 3, tostring(#lines))
    t.raises(function() bs.Profile.rect(10, 10):hatch_lines("NOPE") end, "profile_hatch_lines")
  end)

  -- ---- part properties, the bill of materials, materials (JSON text) ----

  t.test("part properties are typed, carried and refused by name", function()
    local box = bs.Solid.cuboid(10, 10, 10)
    t.eq(box:properties(), "{}")
    local part = box:with_property("part_number", "BRKT-001"):with_property("qty", 2)
    local props = part:properties()
    t.eq(props:match('"part_number":%s*"([^"]*)"'), "BRKT-001")
    t.eq(tonumber(props:match('"qty":%s*([-%deE.+]+)')), 2)
    t.eq(select(2, props:gsub('":', "")), 2, props)
    t.eq(part:without_property("qty"):properties(), '{"part_number":"BRKT-001"}')
    local dated = part:with_property("released", { date = "2026-11-29" }):properties()
    t.ok(dated:find('"released":%s*{%s*"date":%s*"2026%-11%-29"%s*}') ~= nil, dated)
    t.ok(part:with_property_json("due", '{"date": "2026-12-01"}'):properties():find('"2026%-12%-01"') ~= nil)
    -- a boolean keeps its first operand's
    t.ok(part:cut(bs.Solid.cylinder(2, 30)):properties():find('"BRKT%-001"') ~= nil)
    t.eq(box:with_file_properties({ { "part:vendor", "Acme" }, { "colour", "red" } }):properties(), '{"vendor":"Acme"}')
    t.raises(function() box:with_property("d", { date = "2026-02-30" }) end, "^with_property")
    t.raises(function() box:with_property("flag", true) end, "^with_property: a property value is text")
  end)

  t.test("assembly properties and the bill of materials", function()
    local steel = bs.Solid.cuboid(10, 10, 10):with_property("part_number", "P-1"):with_property("material", "Steel S235")
    local top = bs.Assembly("top")
    top:place(steel, XY)
    top:place(steel, { 20, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 })
    top:set_property("part_number", "ASM-1")
    t.eq(top:properties(), '{"part_number":"ASM-1"}')
    top:set_property("revision", "A")
    top:remove_property("revision")
    t.eq(top:properties(), '{"part_number":"ASM-1"}')
    local flat = top:bom("parts")
    local rows = flat:match('"rows":%s*(%b[])')
    t.eq(select(2, rows:gsub('"item":', "")), 1, rows)
    t.eq(tonumber(rows:match('"quantity":%s*([-%deE.+]+)')), 2)
    -- 1000 mm^3 x 7.85e-6 kg/mm^3
    t.near(tonumber(rows:match('"unit_mass":%s*([-%deE.+]+)')), 7.85e-3, 1e-6 * 7.85e-3)
    local csv = top:bom_csv("top", nil, { "part_number" })
    t.eq(csv:match("^([^\r\n]*)\r\n"), "item,quantity,part_number,unit_mass,total_mass")
    t.eq(csv:sub(-2), "\r\n")
    t.raises(function() top:bom("sideways") end, "bom")
    t.raises(function() top:set_property("", "x") end, "^assembly_set_property")
  end)

  t.test("the materials table and user materials", function()
    local table_ = bs.materials()
    local names = {}
    for n in table_:gmatch('"name":%s*"([^"]*)"') do names[#names + 1] = n end
    t.eq(names[1], "Steel S235")
    t.ok(#names >= 20, #names)
    t.eq(tonumber(bs.material("steel"):match('"density":%s*([-%deE.+]+)')), 7850)
    bs.define_material("Test alloy luajit", 5000, 1e11)
    local ok, err = pcall(function()
      local m = bs.material("test alloy luajit")
      t.eq(tonumber(m:match('"density":%s*([-%deE.+]+)')), 5000)
      t.eq(tonumber(m:match('"youngs_modulus":%s*([-%deE.+]+)')), 1e11)
    end)
    t.eq(bs.forget_material("Test alloy luajit"), true)
    if not ok then error(err, 0) end
    t.eq(bs.forget_material("Test alloy luajit"), false)
    t.raises(function() bs.material("Test alloy luajit") end, "^material: no material")
    t.raises(function() bs.define_material("Bad", -1) end, "define_material")
  end)
  do
    -- A face's surface as data, exact surface pairs, distance between chosen sub-entities and
    -- reference planes, axes and points: the Python reference's figures.
    local nan = 0 / 0
    local function close(a, b, tolerance)
      for i = 1, #b do
        if not (math.abs(a[i] - b[i]) <= tolerance) then return false end
      end
      return true
    end
    -- The face whose outward normal (by `face_frame`) leans furthest along `direction`.
    local function face_toward(solid, direction)
      local best, lean = 0, -math.huge
      for f = 0, solid.face_count - 1 do
        local fr = solid:face_frame(f)
        local l = fr[10] * direction[1] + fr[11] * direction[2] + fr[12] * direction[3]
        if l > lean then best, lean = f, l end
      end
      return best
    end
    -- The straight edge whose `axis_of_edge` starts on the line through `position` (NaN: any) and
    -- runs along `direction` (either way).
    local function line_edge(solid, position, direction)
      for e = 0, #solid.edge_rows - 1 do
        local ok, ax = pcall(solid.axis_of_edge, solid, e)
        if ok then
          local p, d, on = ax.position, ax.direction, true
          for i = 1, 3 do
            if position[i] == position[i] and math.abs(p[i] - position[i]) >= 1e-9 then on = false end
          end
          if on and math.abs(math.abs(d[1] * direction[1] + d[2] * direction[2] + d[3] * direction[3]) - 1) < 1e-9 then return e end
        end
      end
      error("no such edge")
    end
    local function kinds_of(solid)
      local kinds = {}
      for f = 0, solid.face_count - 1 do kinds[f + 1] = solid:face_geometry(f).kind end
      return kinds
    end
    local function index_of(list, value)
      for i, v in ipairs(list) do
        if v == value then return i - 1 end
      end
    end

    t.test("face_geometry_references: a face's surface as data", function()
      local cyl = bs.Solid.cylinder(2.5, 4)
      local kinds = kinds_of(cyl)
      local sorted = { unpack(kinds) }
      table.sort(sorted)
      t.eq(table.concat(sorted, ","), "cylinder,plane,plane")
      local wall, plane = index_of(kinds, "cylinder"), index_of(kinds, "plane")
      local g = cyl:face_geometry(wall)
      t.near(g.radius, 2.5, 1e-12)
      t.near(math.abs(g.frame.z[3]), 1, 1e-12)
      t.eq(g.half_angle, nil)
      local ax = cyl:axis_of_face(wall)
      t.ok(close(ax.position, { 0, 0 }, 1e-12), "axis through the origin")
      t.near(math.abs(ax.direction[3]), 1, 1e-12)
      t.ok(g.axis ~= nil, "a cylinder has an axis")
      t.eq(cyl:face_geometry(plane).axis, nil)
      t.raises(function() cyl:face_geometry(99) end, "^face_geometry: ")
      t.raises(function() cyl:axis_of_face(plane) end, "^axis_of_face: ")
    end)

    t.test("face_geometry_references: exact surface pairs", function()
      local xy, c45 = bs.Frame.xy(), math.cos(math.pi / 4)
      local hits = bs.Surface.plane(xy):intersect(bs.Surface.plane(bs.Frame.xz()), 1e-9)
      t.eq(#hits, 1)
      t.eq(hits[1].kind, "line")
      t.near(math.abs(hits[1].direction[1]), 1, 1e-12)
      t.ok(close(hits[1].point, { 0, 0, 0 }, 1e-9), "line through the origin")
      t.ok(hits[1].curve ~= nil, "the line's curve")
      local tilted = bs.Frame.new({ 0, 0, 0 }, { 1, 0, 0 }, { 0, c45, c45 }, { 0, -c45, c45 })
      hits = bs.Surface.plane(tilted):intersect(bs.Surface.cylinder(xy, 2), 1e-9)
      t.eq(#hits, 1)
      t.eq(hits[1].kind, "ellipse")
      t.near(math.max(hits[1].r1, hits[1].r2), 2 / c45, 1e-9)
      t.near(math.min(hits[1].r1, hits[1].r2), 2, 1e-9)
      local ball = bs.Surface.sphere(xy, 5)
      hits = bs.Surface.plane(bs.Frame.xy({ 0, 0, 3 })):intersect(ball, 1e-9)
      t.eq(#hits, 1)
      t.eq(hits[1].kind, "circle")
      t.near(hits[1].radius, 4, 1e-9)
      t.near(hits[1].frame.origin[3], 3, 1e-9)
      hits = bs.Surface.plane(bs.Frame.xy({ 0, 0, 5 })):intersect(ball, 1e-9)
      t.eq(#hits, 1)
      t.eq(hits[1].kind, "point")
      t.ok(close(hits[1].point, { 0, 0, 5 }, 1e-6), "the tangent point")
      t.eq(hits[1].tangent, true)
      t.eq(#bs.Surface.plane(bs.Frame.xy({ 0, 0, 6 })):intersect(ball, 1e-9), 0)
      hits = ball:intersect(bs.Surface.sphere(bs.Frame.xy({ 0, 0, 6 }), 5), 1e-9)
      t.eq(#hits, 1)
      t.eq(hits[1].kind, "circle")
      t.near(hits[1].radius, 4, 1e-9)
      hits = bs.Surface.plane(xy):intersect(bs.Surface.plane(xy), 1e-9)
      t.eq(#hits, 1)
      t.eq(hits[1].kind, "coincident")
      t.raises(function() bs.Surface.sphere(xy, -1):intersect(ball, 1e-9) end, "^surface_intersect: ")
    end)

    t.test("face_geometry_references: distance between chosen faces, edges and vertices", function()
      local a = bs.Solid.cuboid(2, 2, 2)
      local b = a:translate(5, 0, 0)
      local fa, fb = face_toward(a, { 1, 0, 0 }), face_toward(b, { -1, 0, 0 })
      local d = a:entity_distance("face", fa, b, "face", fb, 1e-6)
      t.near(d.distance, 3, 1e-6)
      t.near(d.point_a[1], 1, 1e-9)
      t.near(d.point_b[1], 4, 1e-9)
      t.ok(d.parameters_a[1] == d.parameters_a[1], "face parameters")
      t.eq(d.refined, true)
      t.near(a:entity_distance("face", fa, a, "face", face_toward(a, { -1, 0, 0 }), 1e-6).distance, 2, 1e-6)
      local side = line_edge(a, { 1, nan, nan }, { 0, 0, 1 })
      d = a:entity_distance("edge", side, b, "face", fb, 1e-6)
      t.near(d.distance, 3, 1e-9)
      t.ok(d.parameters_a[1] == d.parameters_a[1], "edge parameter")
      t.near(a:entity_distance("body", 0, b, "body", 0, 1e-6).distance, 3, 1e-6)
      t.raises(function() a:entity_distance("face", 99, b, "body", 0) end, "^entity_distance: ")
    end)

    t.test("face_geometry_references: reference planes, axes and points", function()
      local cube = bs.Solid.cuboid(2, 2, 2)
      local top = face_toward(cube, { 0, 0, 1 })
      local e = line_edge(cube, { nan, 1, 1 }, { 1, 0, 0 })
      local f = cube:frame_at_angle(e, 0, top)
      t.ok(close(f.z, { 0, 0, 1 }, 1e-12), "frame_at_angle 0")
      f = cube:frame_at_angle(e, math.pi / 2, top)
      t.near(math.abs(f.z[2]), 1, 1e-12)
      t.near(f.origin[2], 1, 1e-12)
      local tf = cube:frame_tangent(top, { 0.3, 0.2, 5 })
      t.near(tf.origin[3], 1, 1e-12)
      t.ok(close(tf.z, { 0, 0, 1 }, 1e-12), "frame_tangent top")
      local other = line_edge(cube, { nan, -1, 1 }, { 1, 0, 0 })
      f = cube:frame_through_edges(e, other)
      t.near(math.abs(f.z[3]), 1, 1e-12)
      t.near(f.origin[3], 1, 1e-12)
      t.near(math.abs(cube:frame_normal_to_edge(e, 0.5).z[1]), 1, 1e-12)
      local ax = bs.Frame.axis_of_planes(bs.Frame.xy({ 0, 0, 1 }), bs.Frame.xz({ 0, 2, 0 }))
      t.near(ax.position[2], 2, 1e-12)
      t.near(ax.position[3], 1, 1e-12)
      t.near(math.abs(ax.direction[1]), 1, 1e-12)
      t.raises(function() bs.Frame.axis_of_planes(bs.Frame.xy(), bs.Frame.xy({ 0, 0, 1 })) end, "^axis_of_planes: ")
      t.near(cube:axis_normal(top, { 0.1, 0.1, 9 }).direction[3], 1, 1e-12)
      local p = bs.Frame.point_three_planes(bs.Frame.xy({ 0, 0, 1 }), bs.Frame.yz({ 2, 0, 0 }), bs.Frame.xz({ 0, 3, 0 }))
      t.ok(close(p, { 2, 3, 1 }, 1e-12), "point_three_planes")
      t.ok(close(cube:point_edge_plane(e, bs.Frame.yz({ 0.25, 0, 0 })), { 0.25, 1, 1 }, 1e-12), "point_edge_plane")
      local across = line_edge(cube, { 1, nan, 1 }, { 0, 1, 0 })
      t.ok(close(cube:point_edge_edge(e, across, 1e-9), { 1, 1, 1 }, 1e-12), "point_edge_edge")
      t.raises(function() cube:point_edge_edge(e, other, 1e-9) end, "parallel")
      local tube = bs.Solid.cylinder(2, 3)
      local circle
      for _, edge in ipairs(tube.edge_rows) do
        if circle == nil and edge.kind == "circle" then circle = edge.index end
      end
      t.ok(close(tube:point_centre(circle), { 0, 0 }, 1e-12), "point_centre")
      t.near(math.abs(tube:axis_of_edge(circle).direction[3]), 1, 1e-12)
      local tw = index_of(kinds_of(tube), "cylinder")
      tf = tube:frame_tangent(tw, { 5, 0, 1 })
      t.near(tf.origin[1], 2, 1e-9)
      t.ok(close(tf.z, { 1, 0, 0 }, 1e-9), "frame_tangent wall")
    end)
  end
  do
    -- wrap, Solid:wrapped and mesh_clash: the Python reference's figures.
    t.test("wrap_mesh_clash: wrap hulls bodies, offset and split", function()
      local a = bs.Solid.cuboid(1, 1, 1)
      local b = a:translate(3, 0, 0)
      t.near(bs.wrap({ a, b }):mass().volume, 4, 1e-9)
      t.near(bs.wrap({ a, b }, 0.5):mass().volume, 20, 1e-9)
      t.near(a:wrapped(0.5):mass().volume, 8, 1e-9)
      local bar_x = bs.Solid.cuboid(3, 1, 1):translate(1.5, 0.5, 0.5)
      local bar_y = bs.Solid.cuboid(1, 2, 1):translate(0.5, 2, 0.5)
      t.near(bs.wrap({ bar_x, bar_y }):mass().volume, 7, 1e-9)
      t.near(bs.wrap({ bar_x, bar_y }, 0, nil, { { { 0, 1, 0 }, { 0, 1, 0 } } }):mass().volume, 5, 1e-9)
      t.raises(function() bs.wrap({}) end, "^wrap: no bodies")
      t.raises(function() bs.wrap({ a }, -1) end, "^wrap: offset %-1")
    end)

    t.test("wrap_mesh_clash: mesh clash reads every field", function()
      local function box(lo, hi)
        local points = {}
        for i = 0, 7 do
          points[i + 1] = { bit.band(i, 1) ~= 0 and hi[1] or lo[1], bit.band(i, 2) ~= 0 and hi[2] or lo[2], bit.band(i, 4) ~= 0 and hi[3] or lo[3] }
        end
        return bs.TriangleMesh.new(points, { { 0, 2, 1 }, { 1, 2, 3 }, { 4, 5, 6 }, { 5, 7, 6 }, { 0, 1, 4 }, { 1, 5, 4 }, { 2, 6, 3 },
          { 3, 6, 7 }, { 0, 4, 2 }, { 2, 4, 6 }, { 1, 3, 5 }, { 3, 7, 5 } })
      end
      local m0, m1 = box({ 0, 0, 0 }, { 1, 1, 1 }), box({ 0.5, 0.5, 0.5 }, { 1.5, 1.5, 1.5 })
      local rows = bs.mesh_clash({ m0, m1 })
      t.eq(#rows, 1)
      t.eq(rows[1].a, 0)
      t.eq(rows[1].b, 1)
      t.eq(rows[1].kind, "penetrating")
      t.near(rows[1].depth, 0.5, 1e-12)
      t.ok(rows[1].crossings > 0, "crossings")
      local near = box({ 1.2, 0, 0 }, { 2.2, 1, 1 })
      rows = bs.mesh_clash({ m0 }, { near }, 0.5)
      t.eq(#rows, 1)
      t.eq(rows[1].a, 0)
      t.eq(rows[1].b, 0)
      t.eq(rows[1].kind, "too_close")
      t.near(rows[1].distance, 0.2, 1e-12)
      t.near(rows[1].on_a[1], 1, 1e-12)
      t.near(rows[1].on_b[1], 1.2, 1e-12)
      t.ok(rows[1].triangle_a ~= nil, "triangle_a")
      t.eq(#bs.mesh_clash({ m0 }, { near }, 0.1), 0)
      t.eq(#bs.mesh_clash({ m0, m1 }, nil, 0, nil, { { 0, 1 } }), 0)
      rows = bs.mesh_clash({ box({ 0, 0, 0 }, { 4, 4, 4 }), box({ 1, 1, 1 }, { 2, 2, 2 }) })
      t.eq(#rows, 1)
      t.eq(rows[1].kind, "penetrating")
      t.eq(rows[1].crossings, 0)
      t.near(rows[1].depth, 2, 1e-12)
      t.raises(function() bs.mesh_clash({}) end, "^triangle_mesh_clash: an empty set")
      t.raises(function() bs.mesh_clash({ m0, m1 }, nil, -1) end, "^triangle_mesh_clash: clearance %-1")
    end)
  end
  do
    -- Topology (shells, loops, coedges, flags) and the B-rep builder (faces, edges, wires, solids
    -- from faces): the Python reference's figures.
    local function sorted(list)
      local out = { unpack(list) }
      table.sort(out)
      return out
    end
    local function line(a, b) return bs.NurbsCurve.new({ a, b }, 1) end
    local function contains(list, v)
      for _, x in ipairs(list) do
        if x == v then return true end
      end
      return false
    end
    local function refusal(fn)
      local ok, err = pcall(fn)
      t.ok(not ok, "expected a refusal")
      return tostring(err)
    end

    t.test("topology_builder", function()
      -- 1. a plate with a hole
      local plate = bs.Solid.extrude(bs.Profile.rect(10, 6):with_hole(bs.Profile.circle(1)), XY, 2)
      local shells = plate.shells
      t.eq(#shells, 1)
      t.eq(shells[1].kind, "outer")
      t.eq(#shells[1].faces, plate.face_count)
      local top = plate:faces():planar():max(bs.Z):one()
      local loops = plate:face_loops(top)
      t.eq(#loops, 2)
      local kinds, inner, outer = {}, nil, nil
      for i, l in ipairs(loops) do
        kinds[i] = l.kind
        if l.kind == "inner" then inner = l else outer = l end
      end
      table.sort(kinds)
      t.eq(table.concat(kinds, ","), "inner,outer")
      local holes = plate:edges():inner_loops(bs.Query.faces():planar():max(bs.Z)):all()
      t.eq(table.concat(sorted(inner.edges), ","), table.concat(holes, ","))
      t.eq(plate:face_flags(top).cap, "end")
      t.eq(plate:face_flags(plate:faces():planar():min(bs.Z):one()).cap, "start")
      t.eq(#plate:faces():cap("any"):all(), 2)
      t.eq(plate:face_shell(top), 0)
      local n = #outer.coedges
      for k, c in ipairs(outer.coedges) do
        t.ok(c.edge ~= nil, "coedge has an edge")
        t.eq(c.trim_type, "mated")
        t.eq(c.end_, outer.coedges[k % n + 1].start)
      end
      local e = outer.coedges[1].edge
      local vs = plate:edge_vertices(e)
      t.eq(#vs, 2)
      for _, v in ipairs(vs) do t.ok(contains(plate:vertex_edges(v), e), "vertex_edges holds the edge") end
      t.eq(plate:edge_flags(e).faces, 2)

      -- 2. a cylinder's side
      local cyl = bs.Solid.cylinder(1, 2)
      local side = cyl:faces():cylindrical():one()
      local f = cyl:face_flags(side)
      t.eq(f.periodic_u, true)
      t.near(f.period_u, 2 * pi, 1e-12)
      t.eq(f.periodic_v, false)
      t.eq(f.period_v, nil)
      local seam = false
      for _, l in ipairs(cyl:face_loops(side)) do
        for _, c in ipairs(l.coedges) do
          if c.trim_type == "seam" then seam = true end
        end
      end
      t.ok(seam, "a seam coedge")

      -- 3. a cone's apex
      local cone = bs.Solid.cone(1, 2)
      local apex = false
      for face = 0, cone.face_count - 1 do
        for _, l in ipairs(cone:face_loops(face)) do
          for _, c in ipairs(l.coedges) do
            if c.degenerate and c.trim_type == "singular" and c.edge == nil then apex = true end
          end
        end
      end
      t.ok(apex, "a singular coedge")

      -- 4. a plane face with a hole, from curves
      local s2 = math.sqrt(2) / 2
      local r = 0.5
      local circle = bs.NurbsCurve.new({ { r, 0, 0 }, { r, r, 0 }, { 0, r, 0 }, { -r, r, 0 }, { -r, 0, 0 }, { -r, -r, 0 },
        { 0, -r, 0 }, { r, -r, 0 }, { r, 0, 0 } }, 2, { 1, s2, 1, s2, 1, s2, 1, s2, 1 },
        { 0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1 })
      local nan = 0 / 0
      local rect = { line({ -2, -1, 0 }, { 2, -1, 0 }), line({ 2, -1, 0 }, { 2, 1, 0 }), line({ 2, 1, 0 }, { -2, 1, 0 }),
        line({ -2, 1, 0 }, { -2, -1, 0 }) }
      local face = bs.Solid.face_from_surface(0, { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, nan, nan }, { rect, { circle } })
      t.eq(face.face_count, 1)
      t.near(face:face_area(0).area, 8 - pi / 4, 1e-9 * 8)
      t.eq(bs.Solid.face_from_surface("plane", { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, nan, nan }, { rect }).face_count, 1)

      -- 5. a cube taken apart and sewn together
      local box = bs.Solid.cuboid(2, 2, 2)
      local sheets = {}
      for fc = 0, box.face_count - 1 do
        local cs = {}
        for li, l in ipairs(box:face_loops(fc)) do
          cs[li] = {}
          for ci, c in ipairs(l.coedges) do cs[li][ci] = c:curve() end
        end
        sheets[fc + 1] = bs.Solid.face_from_face(box, fc, cs)
      end
      local rebuilt = bs.Solid.solid_from_faces(sheets)
      t.eq(rebuilt.face_count, 6)
      t.eq(#rebuilt:edges():all(), 12)
      t.eq(rebuilt.vertex_count, 8)
      t.eq(#rebuilt.shells, 1)
      t.eq(rebuilt.shells[1].kind, "outer")
      t.near(rebuilt:mass().volume, 8, 8e-9)
      t.eq(bs.Solid.shell_from_faces(sheets).face_count, 6)

      -- 6. one face short
      local short = { unpack(sheets, 1, 5) }
      t.ok(refusal(function() bs.Solid.solid_from_faces(short) end):find("solid_from_faces: 4 edges are unpaired", 1, true) ~= nil)

      -- 7. wire bodies
      local wire = bs.Solid.wire_from({ line({ -1, 0, 0 }, { 0, 0, 0 }), line({ 0, 0, 0 }, { 1, 0, 0 }), line({ 0, 0, 0 }, { 0, 1, 0 }) })
      t.eq(#wire:edges():all(), 3)
      t.eq(wire.vertex_count, 4)
      t.eq(#wire.shells, 0)
      t.eq(wire:edge_flags(0).faces, 0)
      t.ok(refusal(function() wire:join(box) end):find("a wire body (edges, no faces) cannot take part in a boolean", 1, true) ~= nil)
      local piece = bs.Solid.edge_from(line({ 0, 0, 0 }, { 4, 0, 0 }), 0.25, 0.75)
      t.eq(#piece:edges():all(), 1)
      t.eq(piece.vertex_count, 2)

      -- 8. the query steps, as the kernel writes them
      local Q = bs.Query
      local cases = {
        { Q.edges():inner_loops(Q.faces():planar()), '{"edges":[{"inner_loops":{"faces":[{"kind":"plane"}]}}]}' },
        { Q.vertices():outer_loop(Q.faces():planar()), '{"vertices":[{"outer_loop":{"faces":[{"kind":"plane"}]}}]}' },
        { Q.faces():shell("void"), '{"faces":[{"shell":"void"}]}' },
        { Q.faces():cap("end"), '{"faces":[{"cap":"end"}]}' },
        { Q.vertices():shell(0), '{"vertices":[{"shell":0}]}' },
      }
      for _, case in ipairs(cases) do
        t.eq(case[1]:to_json(), case[2])
        t.eq(Q.from_json(case[2]):to_json(), case[2])
      end
    end)
  end
  do
    -- Typed attributes on every holder, topology walks and collections, concavity at a parameter,
    -- face coincidence and mesh topology: the C ABI test's figures (topology_walk_abi.rs).
    local AV = bs.AttributeValue
    local function top_of(s) return s:faces():planar():max(bs.Z):one() end

    t.test("typed attributes on every holder", function()
      local b = bs.Solid.cuboid(1, 2, 3)
      local s1 = b:with_attribute("mass", AV.number(2.5))
      t.eq(s1:attribute("mass"), "2.5", "the string reader reads the text form")
      local v = s1:attribute_value("mass")
      t.eq(v.kind, "number")
      t.eq(v.value, 2.5)
      t.ok(v == AV.number(2.5))
      local s4 = s1:with_edge_attribute(11, "role", "datum")
        :with_vertex_attribute(7, "at", AV.point({ 1, 2, 3 }))
        :with_face_attribute(2, "normal", AV.vector({ 0, 0, 1 }))
      t.eq(s4:edge_attribute(11, "role"), AV.text("datum"))
      local at = s4:vertex_attribute(7, "at")
      t.eq(at.kind, "point")
      t.eq(at.text, "[1,2,3]")
      t.ok(at ~= AV.vector({ 1, 2, 3 }), "a point is not a vector")
      t.eq(s4:face_attribute_value(2, "normal"), AV.vector({ 0, 0, 1 }))
      t.eq(s4:face_attribute(2, "normal"), "[0,0,1]")
      t.eq(s4:edge_attribute(0, "role"), nil)
      local all = s4:edge_attributes(11)
      t.eq(all.role, AV.text("datum"))
      t.eq(s4:vertex_attributes(7).at, AV.point({ 1, 2, 3 }))
      local n = 0
      for _ in pairs(s4:edge_attributes(0)) do n = n + 1 end
      t.eq(n, 0)
      -- the face query reads a text value through the old call too
      t.eq(b:with_face_attribute(3, "tag", AV.text("x")):face_attribute(3, "tag"), "x")
      -- the queries read them
      t.eq(table.concat(s4:edges():has_attribute("role"):all(), ","), "11")
      t.eq(table.concat(s4:edges():has_attribute("role", "datum"):all(), ","), "11")
      t.eq(#s4:edges():has_attribute("role", "other"):all(), 0)
      t.eq(table.concat(s4:edges():has_attribute_matching("role", "da*"):all(), ","), "11")
      t.eq(table.concat(s4:vertices():has_attribute("at", { 1, 2, 3 }):all(), ","), "7")
      -- removed
      local s5 = s4:without_edge_attribute(11, "role"):without_vertex_attribute(7, "at")
      t.eq(s5:edge_attribute(11, "role"), nil)
      t.eq(s5:vertex_attribute(7, "at"), nil)
      -- refusals by name
      t.raises(function() b:with_edge_attribute(12, "role", "datum") end, "^with_entity_attribute: edge 12 is not one of the solid's 12")
      t.raises(function() b:with_attribute("m", AV.number(0 / 0)) end, "^AttributeValue.number: ")
      t.raises(function() b:edge_attribute(0, 3) end, "^edge_attribute: key must be text")
    end)

    t.test("walks and collections round a box", function()
      local b = bs.Solid.cuboid(2, 3, 4)
      local top = top_of(b)
      t.eq(#b:face_adjacent_faces(top), 4)
      t.eq(#b:face_edges(top), 4)
      t.eq(#b:vertex_faces(0), 3)
      local partners = b:coedge_partners(top, 0, 0)
      t.eq(#partners, 1)
      t.ok(partners[1].face ~= top)
      local back = b:coedge_partners(partners[1].face, partners[1].loop, partners[1].coedge)
      t.eq(#back, 1)
      t.eq(back[1].face, top)
      t.eq(back[1].loop, 0)
      t.eq(back[1].coedge, 0)
      t.eq(#b:topology_collect("edge", "solid"), 12, "the solid's edges")
      t.eq(#b:topology_collect(7, 3, top), 4, "the top's vertices")
      local coedges = b:topology_collect("coedge", "shell", 0)
      t.eq(#coedges, 24, "the shell's coedges")
      t.ok(coedges[1].coedge ~= nil)
      local loops = b:topology_collect("loop", "lump", 0)
      t.eq(#loops, 6)
      for i, l in ipairs(loops) do
        t.eq(l.face, i - 1)
        t.eq(l.loop, 0)
      end
      t.raises(function() b:topology_collect("face", "edge") end, "^topology_collect: topology: an edge holds no faces")
      t.raises(function() b:topology_collect(9, 0) end, "^topology_collect: 9 is not a topology kind")
      t.raises(function() b:topology_collect("ring", 0) end, "ring.* is not a topology kind")
      t.raises(function() b:face_edges(6) end, "^face_edges: topology: no face 6")
      -- coincidence
      local half, far, up = b:translate(1, 0, 0), b:translate(10, 0, 0), b:translate(0, 0, 1)
      t.eq(b:faces_coincident(top, half, top_of(half)), true)
      t.eq(b:faces_same_surface(top, far, top_of(far)), true)
      t.eq(b:faces_coincident(top, far, top_of(far)), false)
      t.eq(b:faces_same_surface(top, up, top_of(up)), false)
      t.raises(function() b:faces_coincident(6, half, 0) end, "^faces_coincident: the first face 6 is not one of the solid's 6")
      -- concavity at a parameter: every box edge is convex, a right angle
      local c = b.edge_rows[1].curve
      local kind, angle = b:edge_convexity_at(0, 0.5 * (c.t0 + c.t1))
      t.eq(kind, "convex")
      t.near(angle, pi / 2, 1e-6)
      t.eq(b:edge_is_smooth_manifold(0), false)
      t.raises(function() b:edge_is_smooth_manifold(12) end, "^edge_is_smooth_manifold: edge 12 of 12")
    end)

    t.test("mesh topology of an unwelded square and a lone triangle", function()
      local m = bs.TriangleMesh.new({ { 0, 0, 0 }, { 1, 0, 0 }, { 1, 1, 0 }, { 1, 1, 0 }, { 0, 1, 0 }, { 0, 0, 0 },
        { 5, 0, 0 }, { 6, 0, 0 }, { 5, 1, 0 } }, { { 0, 1, 2 }, { 3, 4, 5 }, { 6, 7, 8 } })
      t.eq(#m:topology_vertices(), 7)
      local of = m:topology_vertex_of()
      t.eq(#of, 9)
      t.eq(of[3], of[4])
      t.eq(of[6], of[1])
      local edges = m:topology_edges()
      t.eq(#edges, 8)
      local diagonal
      for i, e in ipairs(edges) do
        if e.count == 2 then diagonal = i - 1 end
      end
      t.eq(table.concat(m:edge_triangles(diagonal), ","), "0,1")
      t.eq(#m:naked_edges(), 7)
      t.eq(m:disjoint_count(), 2)
      t.raises(function() m:edge_triangles(8) end, "^triangle_mesh_edge_triangles: edge 8 of 8")
    end)

    t.test("query steps: within, lines, planes, matching, has_attribute", function()
      local Q = bs.Query
      local cases = {
        { Q.faces():within({ 1, 2, 3 }, 0.5), '{"faces":[{"within":{"to":[1,2,3],"radius":0.5}}]}' },
        { Q.vertices():contains_point({ 0, 0, 0 }), '{"vertices":[{"within":{"to":[0,0,0],"radius":0}}]}' },
        { Q.edges():intersects_line({ 0, 0, 0 }, { 0, 0, 1 }), '{"edges":[{"intersects_line":{"origin":[0,0,0],"dir":[0,0,1]}}]}' },
        { Q.faces():on_axis({ 0, 0, 0 }, { 0, 0, 1 }, 0.01), '{"faces":[{"on_axis":{"origin":[0,0,0],"dir":[0,0,1],"tol":0.01}}]}' },
        { Q.faces():intersects_plane({ 0, 0, 1 }, { 0, 0, 1 }), '{"faces":[{"intersects_plane":{"origin":[0,0,1],"normal":[0,0,1]}}]}' },
        { Q.edges():on_plane({ 0, 0, 0 }, { 1, 0, 0 }, 0.5), '{"edges":[{"on_plane":{"origin":[0,0,0],"normal":[1,0,0],"tol":0.5}}]}' },
        { Q.vertices():in_front_of({ 0, 0, 0 }, { 0, 1, 0 }), '{"vertices":[{"in_front_of":{"origin":[0,0,0],"normal":[0,1,0]}}]}' },
        { Q.faces():matching(Q.faces():planar()), '{"faces":[{"matching":{"faces":[{"kind":"plane"}]}}]}' },
        { Q.edges():has_attribute("role"), '{"edges":[{"has_attribute":{"key":"role"}}]}' },
        { Q.edges():has_attribute("role", "datum"), '{"edges":[{"has_attribute":{"key":"role","value":"datum"}}]}' },
        { Q.faces():has_attribute("mass", 2.5), '{"faces":[{"has_attribute":{"key":"mass","value":2.5}}]}' },
        { Q.vertices():has_attribute("at", AV.point({ 1, 2, 3 })), '{"vertices":[{"has_attribute":{"key":"at","value":[1,2,3]}}]}' },
        { Q.edges():has_attribute_matching("role", "d*"), '{"edges":[{"has_attribute":{"key":"role","pattern":"d*"}}]}' },
      }
      for _, case in ipairs(cases) do
        t.eq(case[1]:to_json(), case[2])
        t.eq(Q.from_json(case[2]):to_json(), case[2])
      end
      t.raises(function() Q.faces():within({ 0, 0, 0 }, -1):to_json() end, "radius must not be negative")
      t.raises(function() Q.faces():on_plane({ 0, 0, 0 }, { 0, 0, 0 }):to_json() end, "normal must not be zero")
      t.raises(function() Q.faces():matching(Q.edges()):to_json() end, "needs a query of faces, not edges")
      t.raises(function() Q.from_json('{"faces":[{"matching":{"edges":[]}}]}') end, "needs a query of faces, not edges")
      t.raises(function() Q.from_json('{"edges":[{"has_attribute":{"key":"a","value":"x","pattern":"y"}}]}') end, "not both")
      t.raises(function() Q.from_json('{"edges":[{"intersects_line":{"origin":[0,0,0],"dir":[0,0,0]}}]}') end, '"dir" must not be zero')
      -- the steps run: the box's top through its centre, the faces round the z axis line
      local b = bs.Solid.cuboid(2, 2, 2)
      t.eq(#b:faces():intersects_line({ 0.5, 0.5, 0 }, { 0, 0, 1 }):all(), 2)
      t.eq(#b:faces():matching(Q.faces():planar():max(bs.Z)):all(), 1)
    end)
  end

  -- ---- cancelling a call ----

  local function cancel_pair()
    return bs.Solid.sphere(10), bs.Solid.sphere(10):translate(8, 0, 0)
  end

  local function volume_of(solid) return solid:mass(1e-4).volume end

  t.test("cancel: a token triggered from a boolean's progress cancels it, the inputs unchanged", function()
    local a, b = cancel_pair()
    local va, vb = volume_of(a), volume_of(b)
    local cancel = bs.Cancel()
    t.eq(cancel.triggered, false)
    local reports = 0
    local err = t.raises(function()
      a:join(b, nil, { cancel = cancel, progress = function()
        reports = reports + 1
        cancel:trigger()
      end })
    end, "^cancelled")
    t.ok(reports > 0, "the join reported progress")
    t.ok(bs.is_cancelled(err), "is_cancelled")
    t.ok(is_build_error(err), "a BuildError")
    t.eq(err.cancelled, true)
    t.eq(cancel.triggered, true)
    t.eq(volume_of(a), va)
    t.eq(volume_of(b), vb)
    -- disarmed after: the same join, no token, succeeds
    t.ok(volume_of(a:join(b)) > va)
  end)

  t.test("cancel: an untriggered token gives the same result, any way it is passed", function()
    local a, b = cancel_pair()
    local plain = volume_of(a:join(b))
    local cancel = bs.Cancel()
    t.eq(volume_of(a:join(b, nil, { cancel = cancel })), plain)
    t.eq(volume_of(cancel:run(a.join, a, b)), plain)
    t.eq(a:mass(1e-4, { cancel = cancel }).volume, volume_of(a))
    t.eq(cancel.triggered, false)
    t.ok(not bs.is_cancelled(t.raises(function() bs.Solid.cuboid(1, 1, 1):faces():kind("sphere"):one() end)))
  end)

  t.test("cancel: a token triggered before the call cancels it whichever way it is passed", function()
    local a, b = cancel_pair()
    local cancel = bs.Cancel()
    cancel:trigger()
    t.ok(bs.is_cancelled(t.raises(function() cancel:run(a.cut, a, b) end, "^cancelled")))
    t.ok(bs.is_cancelled(t.raises(function() a:mesh(0.5, { cancel = cancel }) end, "^cancelled")))
    t.ok(bs.is_cancelled(t.raises(function() a:mass(0, { cancel = cancel }) end, "^cancelled")))
    -- a progress-less call armed through the options table
    t.ok(bs.is_cancelled(t.raises(function() a:common(b, nil, { cancel = cancel }) end, "^cancelled")))
    t.raises(function() a:join(b, nil, { cancel = "no" }) end, "expected a Cancel")
    t.eq(volume_of(a:join(b)) > 0, true)
  end)

  t.test("cancel: a timeout triggers the token; a document evaluation stops", function()
    local timed = bs.Cancel(0.01)
    local t0 = os.clock()
    while not timed.triggered and os.clock() - t0 < 5 do end
    t.eq(timed.triggered, true)
    local doc = bs.Document("mm")
    doc:apply('{"op": "add", "node": {"id": "a", "kind": "solid.sphere", "r": 10}}')
    doc:apply('{"op": "add", "node": {"id": "b", "kind": "solid.sphere", "r": 10, "at": [8, 0, 0]}}')
    doc:apply('{"op": "add", "node": {"id": "j", "kind": "solid.join", "solids": ["a", "b"]}}')
    local cancel = bs.Cancel()
    t.ok(bs.is_cancelled(t.raises(function()
      doc:evaluate_with({ cancel = cancel, progress = function() cancel:trigger() end })
    end, "^cancelled")))
    t.ok(not doc:evaluate():find('"error"', 1, true), "a later evaluation resumes")
    local pre = bs.Cancel()
    pre:trigger()
    t.ok(bs.is_cancelled(t.raises(function() doc:evaluate(false, { cancel = pre }) end, "^cancelled")))
  end)

  -- ---- structured diagnostics ----

  -- `entries` (Diagnostic values) and the plain tables `rows` hold the same fields.
  local function same_entries(entries, rows)
    if #entries ~= #rows then return false end
    for i = 1, #rows do
      local a, b = entries[i], rows[i]
      if a.level ~= b.level or a.code ~= b.code or a.message ~= b.message then return false end
      if not same(a.faces, b.faces) or not same(a.edges, b.edges) or not same(a.nodes, b.nodes) then return false end
    end
    return true
  end

  t.test("diagnostics: a thin slab's check gives its slivers as warnings with their faces", function()
    local thin = bs.Solid.cuboid(4, 4, 0.01)
    local found = thin:check(nil, nil, 0.05)
    local report = thin:check_diagnostics(nil, nil, 0.05)
    t.eq(getmetatable(report), bs.Diagnostics)
    t.eq(#report, #found)
    local slivers, faces = 0, {}
    for i, d in ipairs(report) do
      if d.code == "sliver_face" then
        slivers = slivers + 1
        t.eq(getmetatable(d), bs.Diagnostic)
        t.eq(d.level, "warning")
        t.eq(found[i].kind, "sliver_face")
        t.ok(same(d.faces, { found[i].index }), tostring(d))
        t.eq(#d.edges, 0)
        t.eq(#d.nodes, 0)
        t.eq(d.message:sub(1, #("sliver_face: the first solid, face " .. found[i].index)), "sliver_face: the first solid, face " .. found[i].index)
        faces[d.faces[1]] = true
      end
    end
    t.eq(slivers, 4, tostring(report))
    local distinct = 0
    for _ in pairs(faces) do distinct = distinct + 1 end
    t.eq(distinct, 4, "four distinct faces")
    t.ok(same_entries(report, require("cadaclysm").diagnostics_from_json(report.json)), "the JSON is the same entries")
    t.raises(function() thin:check_diagnostics(nil, nil, -1) end, "^check: tolerance must be positive and finite$")
  end)

  t.test("diagnostics: a failed document node is an error entry naming it", function()
    local doc = bs.Document("mm")
    doc:apply('{"op": "add", "node": {"id": "fine", "kind": "solid.sphere", "r": 10}}')
    doc:apply('{"op": "param", "name": "k", "value": -1}')
    doc:apply('{"op": "add", "node": {"id": "bad", "kind": "solid.sphere", "r": "=k"}}')
    t.eq(#doc:diagnostics(), 0, "not evaluated yet")
    doc:evaluate()
    local report = doc:diagnostics()
    t.eq(#report, 1, tostring(report))
    t.eq(report[1].level, "error")
    t.eq(report[1].code, "node_error")
    t.ok(same(report[1].nodes, { "bad" }), tostring(report[1]))
    t.ok(report[1].message ~= "")
    t.ok(report.json:find('"nodes":["bad"]', 1, true), report.json)
    t.ok(same_entries(report, require("cadaclysm").diagnostics_from_json(report.json)), "the JSON is the same entries")
  end)

  do
    -- ---- hatches as values (the figures test_cadaclysm_blacksmith.py pins) ----

    local MINE = "*MINE, dash dot\n0, 0,0, 0,4, 6,-2,0,-2\n90, 1,0, 0,8\n"

    local function hatch_plate()
      return bs.Profile.rect(100, 60):translate(50, 30):with_hole(bs.Profile.circle(10):translate(30, 30))
    end

    local function hatch_total(h)
      local segs, sum = h:segments(), 0
      for _, s in ipairs(segs) do
        local a, b = s[1], s[2]
        sum = sum + math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
      end
      return #segs, sum
    end

    local function rel(got, want, what)
      t.near(got, want, 1e-9 * math.max(math.abs(want), 1), what)
    end

    t.test("hatch values: the plate, a custom pattern, transforms and refusals", function()
      local plate = hatch_plate()
      local h = plate:hatch("ANSI31")
      t.eq(getmetatable(h), bs.Hatch)
      local n, len = hatch_total(h)
      t.eq(n, 43)
      rel(len, 1789.8485299343522, "ANSI31 total")
      local ap = h:area_properties()
      rel(ap.area, 5685.84073464102, "area")
      rel(ap.area, 6000 - 100 * math.pi, "area = 6000 - 100 pi")
      rel(ap.centroid[1], 51.10505826673956, "centroid x")
      rel(ap.centroid[2], 30, "centroid y")
      rel(ap.perimeter, 382.8318530717958, "perimeter")
      t.eq(#h:curves_3d(), 2)
      t.eq(getmetatable(h:curves_3d()[1]), bs.NurbsCurve)
      t.eq(#h:explode(), 45)
      local info = h:info():gsub("%s", "")
      for _, want in ipairs({ '"pattern":"ANSI31"', '"loops":2', '"outer_loops":1', '"segments":43', '"solid":false' }) do
        t.ok(info:find(want, 1, true), want .. " in " .. info)
      end
      rel(h:profile():area_properties().area, 5685.84073464102, "profile area")

      local names = bs.Hatch.pat_names(MINE)
      t.eq(#names, 1)
      t.eq(names[1], "MINE")
      local mine = plate:hatch("MINE", 0.5, 2.0, MINE)
      n, len = hatch_total(mine)
      t.eq(n, 89)
      rel(len, 783.5973511041998, "MINE total")
      t.eq(mine:pattern_pat(), "*MINE, dash dot\n0, 0,0, 0,4, 6, -2, 0, -2\n90, 1,0, 0,8\n")

      local moved = h:transform(bs.Transform.translation({ 10, 20, 5 }))
      n, len = hatch_total(moved)
      t.eq(n, 43)
      rel(len, 1789.8485299343522, "moved total")
      local f = moved:frame()
      local want = { 10, 20, 5, 1, 0, 0, 0, 1, 0, 0, 0, 1 }
      for i = 1, 12 do t.near(f[i], want[i], 1e-12, "frame " .. i) end
      local big = h:transform(bs.Transform.scale({ 0, 0, 0 }, 2))
      n, len = hatch_total(big)
      t.eq(n, 43)
      rel(len, 3579.6970598687044, "scaled total")
      rel(big:area_properties().area, 4 * 5685.84073464102, "scaled area")

      t.raises(function() plate:hatch("BRICK") end, "BRICK")
      t.raises(function() plate:hatch("ANSI31", 0, 0) end, "hatch_new")
    end)

    t.test("hatches read from a .3dm", function()
      local path = t.fixture("crates/cadaclysm-rhino3dm/tests/models/hatches.3dm")
      if not path then return end
      local file = assert(io.open(path, "rb"))
      local data = file:read("*a")
      file:close()
      t.eq(bs.Hatch.count_3dm(data), 6)
      local ap = bs.Hatch.read_3dm(data, 0):area_properties()
      rel(ap.area, 5293.141652942297, "plate area")
      rel(ap.area, 6000 - 225 * math.pi, "plate area = 6000 - 225 pi")
      rel(ap.centroid[1], 50, "plate centroid x")
      rel(ap.centroid[2], 30, "plate centroid y")
      rel(bs.Hatch.read_3dm(data, 5):area_properties().area, 3000, "dashes area")
      t.raises(function() bs.Hatch.read_3dm(data, 99) end)
    end)

    t.test("sketch region and boundary hatches, a custom pattern on a page", function()
      local s = bs.Sketch.new()
      local p = {}
      for i, q in ipairs({ { 0, 0 }, { 100, 0 }, { 100, 60 }, { 0, 60 } }) do p[i] = s:add_point(q[1], q[2]) end
      for i = 1, 4 do s:add_line(p[i], p[i % 4 + 1]) end
      local circle = s:add_circle(s:add_point(30, 30), 10)
      t.eq(s:add_region_hatch({ 80, 30 }, "ANSI31"), 0)
      local n, len = hatch_total(s:hatch(0))
      t.eq(n, 43)
      rel(len, 1789.8485299343522, "region total")
      t.eq(s:add_boundary_hatch({ circle }, "ANSI37", 0, 2), 1)
      rel(s:hatch(1):area_properties().area, 100 * math.pi, "boundary area")
      t.eq(s:hatch_count(), 2)
      s:remove_hatch(0)
      t.eq(s:hatch_count(), 1)

      local page = bs.Page("mm")
      t.eq(page:add_hatch_value(hatch_plate():hatch("MINE", 0.5, 2.0, MINE)), page)
      local lines = {}
      for line in page:dxf():gmatch("[^\r\n]+") do lines[#lines + 1] = line:match("^%s*(.-)%s*$") end
      local at
      for i = 1, #lines - 1 do
        if lines[i] == "2" and lines[i + 1] == "MINE" then at = i break end
      end
      t.ok(at, "group 2 MINE")
      local custom = false
      for i = at or #lines, #lines - 1 do
        if lines[i] == "76" and lines[i + 1] == "2" then custom = true break end
      end
      t.ok(custom, "group 76 = 2 after MINE")
    end)
  end
end
