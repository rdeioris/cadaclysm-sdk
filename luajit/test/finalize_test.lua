-- A wrapper dropped without close() is freed by `ffi.gc`: every owning type, made and
-- dropped, must leave its handle collectable. LuaJIT's finalizer table is weak in its
-- keys only and has no ephemerons, so a finalizer that reaches back to its own cdata
-- (or to the table holding it) keeps both alive for good -- the leak this guards.
local ffi = require("ffi")
local bs = require("cadaclysm_blacksmith")
local cadaclysm = require("cadaclysm")

local DROPPED = 10
local IDENTITY = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }

local function handle_of(o) return o._ptr or o._handle end

-- Calls `make` DROPPED times, each returning a handle cdata it leaves unreachable, and
-- requires every one collected. A cdata with a finalizer is finalized in the first full
-- cycle that finds it unreachable and freed in the next; a weak-valued table loses it
-- then.
local function dropped_are_freed(t, what, make)
  local seen = setmetatable({}, { __mode = "v" })
  for i = 1, DROPPED do
    local h = make()
    t.ok(type(h) == "cdata" and h ~= nil, what .. ": make() returns its handle")
    seen[i] = h
  end
  for _ = 1, 4 do collectgarbage("collect") end
  local left = 0
  for _ in pairs(seen) do left = left + 1 end
  t.eq(left, 0, what .. ": dropped handles still reachable")
end

-- Types an `ffi.new` array element of which is a plain number, not a struct reference.
local SCALAR = { double = true, float = true, int = true, char = true, bool = true, size_t = true, long = true,
  short = true, int8_t = true, int16_t = true, int32_t = true, int64_t = true, uint8_t = true, uint16_t = true,
  uint32_t = true, uint64_t = true, intptr_t = true, uintptr_t = true }

-- `file`'s tail calls that hand on an element of a local struct array (struct_answer_anchor in
-- cadaclysm_blacksmith.lua): each as "line: text".
local function struct_tail_calls(file)
  local found, arrays, n = {}, {}, 0
  for line in io.lines(file) do
    n = n + 1
    line = line:gsub("\r$", "")
    if line:find("function%s*[%w_.:]*%s*%(") then arrays = {} end
    local names, rest = line:match("^%s*local%s+([%w_,%s]-)%s*=%s*(ffi%.new%(.*)$")
    if names then
      local types = {}
      for ty in rest:gmatch('ffi%.new%("([^"]+)"') do types[#types + 1] = ty end
      local i = 0
      for name in names:gmatch("[%w_]+") do
        i = i + 1
        local base = types[i] and types[i]:match("^%s*(.-)%s*%[")
        if base then
          local word = base:gsub("^const%s+", ""):gsub("^unsigned%s+", ""):match("^[%w_]+")
          if not base:find("%*") and not SCALAR[word] then arrays[name] = base end
        end
      end
    end
    local args = line:match("^%s*return%s+[%w_.:]+%((.*)%)%s*$")
    if args then
      args = " " .. args .. ")"
      for name in pairs(arrays) do
        if args:find("[^%w_.]" .. name .. "%[[^%]]+%]%s*[,)]") then found[#found + 1] = n .. ": " .. line end
      end
    end
  end
  return found
end

-- The functions of `file` that call `progress_callback(` ("Solid.join", ...), and those it
-- names in `jit.off(M.X.y)`.
local function callback_users_and_jit_off(file)
  local users, off, current = {}, {}, nil
  for line in io.lines(file) do
    line = line:gsub("\r$", "")
    local name = line:match("^function%s+([%w_.:]+)%s*%(")
    if name then current = name:gsub(":", ".") end
    if current and line:find("progress_callback%(") and not line:find("^local function progress_callback") then
      users[current] = true
    end
    local o = line:match("^jit%.off%(M%.([%w_.]+)%)")
    if o then off[o] = true end
  end
  return users, off
end

-- `file`'s FFI arrays made by `doubles(...)` or `uint32s(...)` and then read back in Lua by a
-- constant index (`d[0]`): each as "line: text".
local function read_back_arrays(file)
  local found, made, n = {}, {}, 0
  for line in io.lines(file) do
    n = n + 1
    line = line:gsub("\r$", "")
    if line:find("function%s*[%w_.:]*%s*%(") then made = {} end
    local first, maker = line:match("^%s*local%s+([%w_]+)[%w_,%s]-=%s*([%w_]+)%(")
    if first and (maker == "doubles" or maker == "uint32s") then made[first] = n end
    for name, at in pairs(made) do
      if at ~= n and line:find("[^%w_.]" .. name .. "%[%d+%]") then found[#found + 1] = at .. "/" .. n .. ": " .. line end
    end
  end
  return found
end

return function(t)
  t.test("no FFI array is filled only to be read back in Lua (LuaJIT may sink it)", function()
    local file = assert(package.searchpath("cadaclysm_blacksmith", package.path))
    local found = read_back_arrays(file)
    t.eq(#found, 0, "cadaclysm_blacksmith.lua: " .. table.concat(found, "; "))
  end)

  t.test("every function that hands the library a Lua callback is kept out of the JIT", function()
    local file = assert(package.searchpath("cadaclysm_blacksmith", package.path))
    local users, off = callback_users_and_jit_off(file)
    local missing, n = {}, 0
    for name in pairs(users) do
      n = n + 1
      if not off[name] then missing[#missing + 1] = name end
    end
    table.sort(missing)
    t.ok(n >= 20, "found " .. n .. " callers of progress_callback")
    t.eq(#missing, 0, "not in the jit.off list: " .. table.concat(missing, ", "))
  end)

  t.test("no tail call hands on an element of a struct array (it would not anchor the array)", function()
    for _, module in ipairs({ "cadaclysm", "cadaclysm_blacksmith", "cadaclysm_view" }) do
      local file = assert(package.searchpath(module, package.path))
      local found = struct_tail_calls(file)
      t.eq(#found, 0, module .. ".lua: " .. table.concat(found, "; "))
    end
  end)

  t.test("every blacksmith owner dropped unclosed is freed", function()
    local a = bs.Solid.cuboid(2, 2, 2)
    local b = bs.Solid.cuboid(2, 2, 2):translate(1, 0, 0)
    local stock = bs.Stock.box({ 0, 0, 0 }, { 10, 10, 10 })
    local collider = bs.Collider.new({ a, b }, 0.05)
    local cases = {
      { "profile", function() return handle_of(bs.Profile.rect(1, 1)) end },
      { "path", function() return handle_of(bs.Profile.path({ 0, 0 }):line_to(1, 0)) end },
      { "sweep_path", function() return handle_of(bs.SweepPath.at({ 0, 0, 0 })) end },
      { "solid", function() return handle_of(bs.Solid.sphere(1)) end },
      { "tool", function() return handle_of(bs.Tool.flat(1, 6, 20, 800, 300, 12000)) end },
      { "stock", function() return handle_of(bs.Stock.box({ 0, 0, 0 }, { 1, 1, 1 })) end },
      { "job", function() return handle_of(bs.Job.new(stock, 20)) end },
      { "assembly", function() return handle_of(bs.Assembly.new("dropped")) end },
      { "subd", function() return handle_of(bs.Subd.cuboid()) end },
      { "nurbs_curve", function() return handle_of(bs.NurbsCurve({ { 0, 0, 0 }, { 1, 1, 0 } }, 1)) end },
      { "composite_curve", function() return handle_of(bs.CompositeCurve({ bs.NurbsCurve({ { 0, 0, 0 }, { 1, 0, 0 } }, 1) })) end },
      { "sketch", function() return handle_of(bs.Sketch.new()) end },
      { "collider", function() return handle_of(bs.Collider.new({ a, b }, 0.05)) end },
      { "thickness_gauge", function() return handle_of(bs.ThicknessGauge.new({ a }, 0.05)) end },
      { "projector", function() return handle_of(a:projector()) end },
      { "triangle_mesh", function() return handle_of(a:triangle_mesh()) end },
      { "nurbs_surface", function() return handle_of(a:face_surface(0)) end },
      { "collisions", function() return collider:check({ IDENTITY, IDENTITY })[1]._collisions end },
      { "fem_mesh", function() return handle_of(a:fem_mesh(0.5)) end },
      { "tessellation", function() return (a:mesh(0.5))._held._ptr end },
      { "document", function() return handle_of(bs.Document.new()) end },
      { "hlr", function() return handle_of(bs.hlr({ a }, { direction = { -1, -1, -1 } })) end },
      { "page", function() return handle_of(bs.Page.new("mm")) end },
      { "polygon_set", function() return handle_of(bs.PolygonSet.from_rings({ { 0, 0 }, { 1, 0 }, { 1, 1 } })) end },
      { "cancel", function() return handle_of(bs.Cancel(5)) end },
      { "morph", function() return handle_of(bs.Morph.twist({ 0, 0, 0 }, { 0, 0, 1 }, 1)) end },
      { "weldment", function() return handle_of(bs.Weldment()) end },
      { "structure", function() return handle_of(bs.StructureSystem()) end },
    }
    for _, case in ipairs(cases) do dropped_are_freed(t, case[1], case[2]) end
    collider:close()
  end)

  t.test("every reader owner dropped unclosed is freed", function()
    local step = t.tmp("cube.stp")
    bs.write_step(step, { bs.Solid.cuboid(2, 2, 2) })
    local scene = cadaclysm.open(step)
    local solid
    for _, n in ipairs(scene.nodes) do
      if n.brep ~= nil then solid = n break end
    end
    t.ok(solid ~= nil, "the written cube has a node with a brep")
    local cases = {
      { "scene", function() return handle_of(cadaclysm.open(step)) end },
      { "brep", function() return handle_of(solid.brep) end },
      { "meshlets", function()
        return handle_of(cadaclysm.Meshlets.build({ 0, 0, 0, 1, 0, 0, 0, 1, 0 }, nil, { 0, 1, 2 }, 3, 3, 128, 256))
      end },
      { "fem_mesh", function() return handle_of(solid:fem_mesh(0.5)) end },
    }
    for _, case in ipairs(cases) do dropped_are_freed(t, case[1], case[2]) end
    scene:close()
  end)
end
