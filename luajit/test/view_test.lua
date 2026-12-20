-- The view over a real library, offscreen: a solid by handle, pixels inside its silhouette,
-- an item removed, a closed view refused; a scene, a node and a pose by handle; the argument
-- checks and the pump with a library of fakes. Without the wgpu library or an adapter a case
-- says "skip" and returns -- unless CADACLYSM_REQUIRE_WGPU=1, where that is a failure (as is
-- a missing sample, so a case never passes having checked nothing).
local bs = require("cadaclysm_blacksmith")
local view = require("cadaclysm_view")
local ffi = require("ffi")

local required = os.getenv("CADACLYSM_REQUIRE_WGPU") == "1"

local function offscreen(w, h, opts)
  local ok, err = pcall(view.use_wgpu)
  if not ok then
    if required then error(err, 0) end
    print("  skip: " .. tostring(err):match("^[^\n]*"))
    return nil
  end
  local made, v = pcall(view.View.offscreen, w, h, opts)
  if not made then
    if not required and tostring(v):find("adapter") then print("  skip: " .. tostring(v)) return nil end
    error(v, 0)
  end
  return v
end

local function pixel(img, x, y)
  local i = (y * img.width + x) * 4
  return img.rgba[i], img.rgba[i + 1], img.rgba[i + 2], img.rgba[i + 3]
end

local function same(a, b, x, y)
  local r1, g1, b1, a1 = pixel(a, x, y)
  local r2, g2, b2, a2 = pixel(b, x, y)
  return r1 == r2 and g1 == g2 and b1 == b2 and a1 == a2
end

-- How many pixels of `a` differ from `b` (same size).
local function changed(a, b)
  local n = 0
  for i = 0, a.width * a.height * 4 - 4, 4 do
    if a.rgba[i] ~= b.rgba[i] or a.rgba[i + 1] ~= b.rgba[i + 1] or a.rgba[i + 2] ~= b.rgba[i + 2] then n = n + 1 end
  end
  return n
end

local function is_view_error(err) return getmetatable(err) == view.ViewError end

-- A view library of fakes: every call is recorded; `state.error` is what last_error answers and
-- `state.pump` what pump answers (1 open, 2 closed, anything else a failure).
local function fake(state)
  state.calls, state.waits, state.pick = {}, {}, {}
  local keep, next_id = {}, 0
  local function text(s)
    local c = ffi.new("char[?]", #s + 1, s)
    keep[#keep + 1] = c
    return ffi.cast("const char *", c)
  end
  local function rec(name, answer)
    return function(...)
      state.calls[#state.calls + 1] = name
      if type(answer) == "function" then return answer(...) end
      return answer
    end
  end
  local C = {
    cadaclysm_view_last_error = function() return text(state.error or "") end,
    cadaclysm_view_name = function() return text("cadaclysm-view fake") end,
    cadaclysm_view_create = rec("create", function() next_id = next_id + 1 return ffi.cast("void *", next_id * 16) end),
    cadaclysm_view_destroy = rec("destroy"),
    cadaclysm_view_pump = rec("pump", function(_, ms) state.waits[#state.waits + 1] = ms return state.pump or 1 end),
    cadaclysm_view_draw = rec("draw", true),
    cadaclysm_view_request_pick = rec("request_pick", function(_, x, y) state.pick[#state.pick + 1] = { "request_pick", x, y } end),
    cadaclysm_view_request_pick_in = rec("request_pick_in", function(_, v, x, y) state.pick[#state.pick + 1] = { "request_pick_in", v, x, y } end),
    cadaclysm_view_pick_result = rec("pick_result", function(_, out) out.item, out.node, out.face = 7, 1, 2 return true end),
  }
  return { C = C, name = "cadaclysm-view fake" }
end

-- Runs `fn` with View.new replaced by an offscreen view whose run() answers at once, handing
-- back what it saw: the options, the title, and the frame at the moment the window would open.
local function capture(fn)
  local original = view.View.new
  local seen = { runs = 0 }
  view.View.new = function(opts)
    seen.opts = opts
    local v = view.View.offscreen(opts.width > 0 and opts.width or 96, opts.height > 0 and opts.height or 96,
      { title = opts.title, up = opts.up })
    seen.view = v
    v.run = function(self)
      seen.runs = seen.runs + 1
      seen.image = self:image()
      return { stand_in = true }
    end
    return v
  end
  local ok, err = pcall(fn, seen)
  view.View.new = original
  if not ok then error(err, 0) end
  return seen
end

-- A leaf below a root with geometry, in a real assembly: a case that finds none fails.
local function nested_leaf(t, scene)
  local leaf
  for node in scene:walk() do
    if node.parent ~= nil and #node.children == 0 and node.can_mesh then leaf = leaf or node end
  end
  t.ok(leaf, "mechanism-solid.stp has no leaf below a root with geometry: the node cases would prove nothing")
  return leaf
end

return function(t)
  t.test("a missing view library is worded as Python words it", function()
    local function file(b)
      if ffi.os == "Windows" then return b .. ".dll" end
      return ffi.os == "OSX" and ("lib" .. b .. ".dylib") or ("lib" .. b .. ".so")
    end
    local function words(...)
      local ok, err = pcall(view._find, ...)
      t.ok(not ok, "found a library: " .. tostring(err))
      t.ok(is_view_error(err), "not a ViewError: " .. tostring(err))
      return err.message
    end
    local empty = t.tmp("view-missing-library")
    local windows = package.config:sub(1, 1) == "\\"
    os.execute((windows and 'mkdir "%s"' or 'mkdir -p "%s"'):format(windows and empty:gsub("/", "\\") or empty))
    local nowhere = empty .. "/nowhere"
    t.eq(words("cadaclysm_view", "CADACLYSM_VIEW_LIBRARY", nowhere, empty),
      "CADACLYSM_VIEW_LIBRARY=" .. nowhere .. " names nothing that exists")
    t.eq(words("cadaclysm_terminal", "CADACLYSM_TERMINAL_LIBRARY", nowhere, empty),
      "CADACLYSM_TERMINAL_LIBRARY=" .. nowhere .. " names nothing that exists")
    t.eq(words("cadaclysm_terminal", "CADACLYSM_TERMINAL_LIBRARY", empty, empty),
      "CADACLYSM_TERMINAL_LIBRARY=" .. empty .. " names nothing that exists (no "
        .. file("cadaclysm_terminal") .. " in that directory)")
    for _, c in ipairs({
      { "cadaclysm_terminal", "CADACLYSM_TERMINAL_LIBRARY", "no view library: the terminal library was not found (searched: ",
        ") -- reinstall cadaclysm, set CADACLYSM_TERMINAL_LIBRARY to the library, or set CADACLYSM_VIEW" },
      { "cadaclysm_view", "CADACLYSM_VIEW_LIBRARY", "no view library: " .. file("cadaclysm_view") .. " was not found (searched: ",
        ") -- reinstall cadaclysm, set CADACLYSM_VIEW_LIBRARY to it, or use_terminal()" },
    }) do
      local got = words(c[1], c[2], "", empty)
      local head = c[3] .. empty .. "/" .. file(c[1]) .. ", " .. empty .. "/lib/" .. file(c[1]) .. ", "
      t.eq(got:sub(1, #head), head, "the search's start")
      t.eq(got:sub(-#c[4]), c[4], "the search's advice")
      t.ok(not got:find("\n", 1, true), "one line: " .. got)
    end
    os.remove(empty)
  end)

  t.test("the default: the GPU window first on Windows, the terminal first elsewhere, each falling back", function()
    local function file(b)
      if ffi.os == "Windows" then return b .. ".dll" end
      return ffi.os == "OSX" and ("lib" .. b .. ".dylib") or ("lib" .. b .. ".so")
    end
    local tfile, wfile = file("cadaclysm_terminal"), file("cadaclysm_view")
    local root = t.tmp("view-default-library")
    local host_windows = package.config:sub(1, 1) == "\\"
    local made = {}
    local function dir(name, ...)
      local d = root .. "/" .. name
      os.execute((host_windows and 'mkdir "%s"' or 'mkdir -p "%s"'):format(host_windows and d:gsub("/", "\\") or d))
      for _, f in ipairs({ ... }) do
        local h = assert(io.open(d .. "/" .. f, "wb")); h:write("x"); h:close()
        made[#made + 1] = d .. "/" .. f
      end
      made[#made + 1] = d
      return d
    end
    local both, wonly, tonly, none = dir("both", tfile, wfile), dir("wgpu", wfile), dir("terminal", tfile), dir("none")
    local function at(d, wgpu_override, terminal_override)
      return function(which)
        if which == "wgpu" then return view._find("cadaclysm_view", "CADACLYSM_VIEW_LIBRARY", wgpu_override or "", d) end
        return view._find("cadaclysm_terminal", "CADACLYSM_TERMINAL_LIBRARY", terminal_override or "", d)
      end
    end
    for _, c in ipairs({
      { true, both, wfile }, { true, wonly, wfile }, { true, tonly, tfile },
      { false, both, tfile }, { false, tonly, tfile }, { false, wonly, wfile },
    }) do
      t.eq(view._find_default(c[1], at(c[2])), c[2] .. "/" .. c[3], ("windows %s, %s"):format(tostring(c[1]), c[2]))
    end
    for _, windows in ipairs({ true, false }) do
      local ok, err = pcall(view._find_default, windows, at(none))
      t.ok(not ok and is_view_error(err), "an empty folder found a library: " .. tostring(err))
      local got = err.message
      local head = "no view library: neither " .. wfile .. " nor the terminal library was found (searched: "
      local tail = ") -- reinstall cadaclysm, set CADACLYSM_VIEW_LIBRARY or CADACLYSM_TERMINAL_LIBRARY to a library, or set CADACLYSM_VIEW"
      t.eq(got:sub(1, #head), head, "the message's start")
      t.eq(got:sub(-#tail), tail, "the message's advice")
      local first = none .. "/" .. (windows and wfile or tfile)
      local second = none .. "/" .. (windows and tfile or wfile)
      local semi = got:find("; ", 1, true)
      local i, j = got:find(first, 1, true), got:find(second, 1, true)
      t.ok(semi and i and j and i < semi and semi < j, "the searches in the order tried: " .. got)
    end
    local nowhere = root .. "/nowhere"
    local ok, err = pcall(view._find_default, true, at(tonly, nowhere))
    t.ok(not ok and is_view_error(err), "a wrong wgpu variable fell back: " .. tostring(err))
    t.eq(err.message, "CADACLYSM_VIEW_LIBRARY=" .. nowhere .. " names nothing that exists")
    ok, err = pcall(view._find_default, false, at(wonly, nil, nowhere))
    t.ok(not ok and is_view_error(err), "a wrong terminal variable fell back: " .. tostring(err))
    t.eq(err.message, "CADACLYSM_TERMINAL_LIBRARY=" .. nowhere .. " names nothing that exists")
    for k = #made, 1, -1 do os.remove(made[k]) end
    os.remove(root)
  end)

  t.test("an offscreen view draws a solid by handle, removes it, and refuses once closed", function()
    local v = offscreen(160, 120)
    if not v then return end
    -- Off: the grid lies across the empty view's centre and moves with the camera, so the centre
    -- and corner compare the cube against the background alone.
    v:set_layer("grid", false)
    local empty = v:image()
    t.eq(empty.width * empty.height * 4, 160 * 120 * 4, "image size")
    local solid = bs.Solid.cuboid(20, 20, 20)
    local item = v:show_solid(solid, 0.05, { 0.9, 0.2, 0.1 })
    t.ok(item.id > 0, "item id")
    t.ok(item.shown == solid, "the item holds the solid it shows")
    solid = nil
    collectgarbage()
    collectgarbage()
    v:standard("iso")
    v:frame()
    local drawn = v:image()
    t.ok(not same(drawn, empty, 80, 60), "the centre pixel is still the background")
    t.ok(same(drawn, empty, 0, 0), "a corner outside the cube changed")
    item:remove()
    t.ok(same(v:image(), empty, 80, 60), "a removed item still draws")
    -- Two points on the real library: an item.
    local points = v:show_points({ 0, 0, 0, 1, 1, 1 }, "red")
    t.ok(points.id > 0, "two points: no item")
    points:remove()
    v:close()
    t.raises(function() v:draw() end, "closed")
    t.raises(function() item:set_colour({ 1, 0, 0 }) end, "closed")
  end)

  t.test("pick on a never-drawn view, size, lod and wake_ms answer as Python does", function()
    local v = offscreen(96, 96)
    if not v then return end
    local cube = v:show_solid(bs.Solid.cuboid(20, 20, 20))
    v:standard("front")
    v:frame()
    local hit = v:pick(48, 48)   -- no draw() before: pick must draw first
    t.ok(hit and hit.item == cube.id, "pick on a never-drawn view missed the cube")
    t.eq(v:pick(1, 1), nil, "a corner picked something")
    -- 1.16's user layers: the cube on layer 3, the layer off (nothing to pick) and on again;
    -- layer 32 refused, for an item and for the view.
    cube:set_user_layer(3)
    v:set_user_layer(3, false)
    t.eq(v:pick(48, 48), nil, "an item on a layer switched off was picked")
    v:set_user_layer(3, true)
    local back = v:pick(48, 48)
    t.ok(back and back.item == cube.id, "an item on a layer switched on again was not picked")
    t.raises(function() cube:set_user_layer(32) end, "past 31")
    t.raises(function() v:set_user_layer(32, false) end, "past 31")
    local w, h = v:size()
    t.eq(w * 1000 + h, 96096, "size")
    v:set_lod("smooth")
    local wake = v:wake_ms()
    t.ok(wake == nil or wake >= 0, "wake_ms")
    v:set_lod(false)
    v:close()
  end)

  t.test("closing a scene releases its items; a node shows its path with the siblings hidden", function()
    local cad = require("cadaclysm")
    local file = t.fixture("samples/mechanism-solid.stp")
    if not file then return end
    local v = offscreen(96, 96)
    if not v then return end
    local scene = cad.open(file)
    local item = v:show_scene(scene)
    v:standard("iso")
    v:frame()
    local whole = v:image()
    local leaf = nested_leaf(t, scene)
    -- The siblings along the path, found from the tree itself: the other roots, and at every
    -- ancestor the children not on the path.
    local chain, at = {}, leaf
    while at do table.insert(chain, 1, at); at = at.parent end
    local expected, level = {}, scene.roots
    for _, on in ipairs(chain) do
      for _, other in ipairs(level) do if other.index ~= on.index then expected[#expected + 1] = other.index end end
      level = on.children
    end
    t.ok(#expected > 0, "the leaf has no siblings to hide: the case would prove nothing")
    local hidden, original = {}, view.Item.set_node_visible
    view.Item.set_node_visible = function(self, node, on)
      if on == false then hidden[#hidden + 1] = type(node) == "table" and node.index or node end
      return original(self, node, on)
    end
    local shown
    local ok, err = pcall(function() shown = v:show_node(leaf) end)
    view.Item.set_node_visible = original
    if not ok then error(err, 0) end
    table.sort(hidden)
    table.sort(expected)
    t.eq(table.concat(hidden, ","), table.concat(expected, ","), "the nodes hidden are not the siblings along the path")
    t.ok(shown.shown == leaf, "the node item holds the node")
    item:remove()
    v:frame()
    local one = v:image()
    t.ok(changed(whole, one) > 0, "the node alone looks like the whole scene")
    scene:close()
    t.eq(next(v._items), nil, "an item still shows a closed scene")
    v:draw()
    v:close()
  end)

  t.test("a pose moves the picture, the rest pose puts it back, and a wrong count is the library's refusal", function()
    local cad = require("cadaclysm")
    local file = t.fixture("samples/mechanism-solid.stp")
    if not file then return end
    local v = offscreen(160, 160)
    if not v then return end
    local scene = cad.open(file)
    t.ok(#scene.states > 0, "mechanism-solid.stp records no state: the pose case would prove nothing")
    local pose = scene:pose_state(scene.states[1])
    local transforms = {}
    for i, n in ipairs(scene.nodes) do transforms[i] = pose:raw_transform(n) end
    local item = v:show_scene(scene)
    v:standard("iso")
    v:frame()
    local rest = v:image()
    item:set_node_transforms(transforms)
    t.ok(changed(rest, v:image()) > 0, "the pose moved nothing on screen")
    item:set_node_transforms(nil)
    t.ok(changed(rest, v:image()) < 160 * 160 / 1000, "nil did not restore the rest pose")
    local wrong = t.raises(function() item:set_node_transforms({ transforms[1] }) end)
    t.ok(is_view_error(wrong) and tostring(wrong):find("1 transforms were given", 1, true), "a wrong count: " .. tostring(wrong))
    -- An empty list is a count of zero, refused on it -- not the NULL that restores the rest pose.
    item:set_node_transforms(transforms)
    local posed = v:image()
    local empty = t.raises(function() item:set_node_transforms({}) end)
    t.ok(is_view_error(empty), "an empty transforms list: " .. tostring(empty))
    t.eq(changed(posed, v:image()), 0, "an empty list restored the rest pose")
    scene:close()
    v:close()
  end)

  t.test("Scene:show, Node:show and Pose:show draw by handle; Pose:show moves what Scene:show draws", function()
    local cad = require("cadaclysm")
    local file = t.fixture("samples/mechanism-solid.stp")
    if not file then return end
    if not offscreen(8, 8) then return end
    local scene = cad.open(file)
    local rest = capture(function() t.eq(scene:show({ width = 96, height = 96 }), nil, "show returns nothing") end)
    t.eq(rest.runs, 1, "Scene:show did not run the view")
    t.eq(rest.opts.title, "mechanism-solid.stp", "the scene's file name titles the window")
    t.eq(rest.opts.up, scene:_default_up(), "up defaults from the convention")
    t.eq(scene:_default_up(), "z", "a native-convention scene is z up")
    t.eq(rest.image.width, 96, "no frame was read")
    local pose = scene:pose_state(scene.states[1])
    local posed = capture(function() pose:show({ width = 96, height = 96 }) end)
    t.ok(changed(rest.image, posed.image) > 0, "Pose:show drew what Scene:show draws")
    local unposed = capture(function() scene:pose({}):show({ width = 96, height = 96 }) end)
    t.eq(changed(rest.image, unposed.image), 0, "an unposed pose differs from the scene")
    local camera = capture(function(seen) seen.returned = pose:view({ width = 96, height = 96 }) end)
    t.ok(camera.returned and camera.returned.stand_in, "Pose:view did not return what the view ran to")
    local leaf = nested_leaf(t, scene)
    local node = capture(function() leaf:show({ width = 96, height = 96 }) end)
    t.eq(node.opts.title, "mechanism-solid.stp", "a node is titled by its scene's file, not its own label")
    t.ok(changed(rest.image, node.image) > 0, "Node:show drew the whole scene")
    for _, bad in ipairs({ function() scene:show({ tolerance = 0.1 }) end, function() leaf:view({ tolerance = 0.1 }) end,
        function() pose:show({ tolerance = 0.1 }) end }) do
      local e = t.raises(bad, "takes no tolerance")
      t.ok(is_view_error(e), "a tolerance on a document: " .. tostring(e))
    end
    scene:close()
  end)

  t.test("a scene opened from memory is titled without reading a path, and its up follows its convention", function()
    local cad = require("cadaclysm")
    local file = t.fixture("samples/cube.scad")
    if not file then return end
    if not offscreen(8, 8) then return end
    local f = assert(io.open(file, "rb"))
    local data = f:read("*a")
    f:close()
    local scene = cad.open_memory(data, "scad", nil, nil, cad.Convention.Y_UP)
    local seen = capture(function() scene:show({ width = 64, height = 64 }) end)
    t.ok(type(seen.opts.title) == "string" and seen.opts.title ~= "", "a memory scene has no title")
    t.eq(seen.opts.up, "y", "a y-up scene drew z up")
    -- No options at all (the commonest call) still defaults up from the convention.
    local bare = capture(function() scene:show() end)
    t.eq(bare.opts.up, "y", "scene:show() with no options drew z up")
    local bare_view = capture(function() scene:view() end)
    t.eq(bare_view.opts.up, "y", "scene:view() with no options drew z up")
    local explicit = capture(function() scene:show({ width = 64, height = 64, up = "z", title = "mine" }) end)
    t.eq(explicit.opts.up, "z")
    t.eq(explicit.opts.title, "mine")
    scene:close()
  end)

  t.test("Node:show and Pose:show with no options default up from the convention", function()
    local cad = require("cadaclysm")
    local file = t.fixture("samples/mechanism-solid.stp")
    if not file then return end
    if not offscreen(8, 8) then return end
    local scene = cad.open_memory(assert(io.open(file, "rb")):read("*a"), "step", nil, nil, cad.Convention.Y_UP)
    t.eq(scene:_default_up(), "y")
    local leaf = nested_leaf(t, scene)
    t.eq(capture(function() leaf:show() end).opts.up, "y", "node:show() drew z up")
    t.eq(capture(function() leaf:view() end).opts.up, "y", "node:view() drew z up")
    local pose = scene:pose_state(scene.states[1])
    t.eq(capture(function() pose:show() end).opts.up, "y", "pose:show() drew z up")
    t.eq(capture(function() pose:view() end).opts.up, "y", "pose:view() drew z up")
    scene:close()
  end)

  t.test("Solid:show runs the view on the wgpu library and prints a still elsewhere", function()
    if not offscreen(8, 8) then return end
    local solid = bs.Solid.cuboid(10, 10, 10)
    local seen = capture(function() solid:show({ width = 80, height = 60, zoom = 0.5 }) end)
    t.eq(seen.opts.title, "Solid")
    t.eq(seen.runs, 1, "show did not run the wgpu window")
    local full = capture(function() solid:show({ width = 80, height = 60 }) end)
    t.ok(changed(seen.image, full.image) > 0, "zoom changed nothing")
    local orbit = capture(function(s) s.returned = solid:view({ width = 80, height = 60 }) end)
    t.ok(orbit.returned and orbit.returned.stand_in, "view returned nothing")
    for _, bad in ipairs({ { view = "sideways" }, { up = "x" }, { width = -1 }, "iso", { azimuth = "north" } }) do
      local e = t.raises(function() solid:show(bad) end)
      t.ok(is_view_error(e), "a bad option raised a raw error: " .. tostring(e))
    end
    -- The terminal library draws one frame and does not run.
    local state = {}
    local ok, err = pcall(view.use_terminal)
    if not ok then
      if os.getenv("CADACLYSM_REQUIRE_TERMINAL") == "1" then error(err, 0) end
      print("  skip: " .. tostring(err):match("^[^\n]*"))
      return
    end
    local original = view.View.new
    view.View.new = function(opts)
      local v = original({ title = opts.title, width = 64, height = 48 })
      state.v = v
      v.draw = function() state.drew = true end
      v.run = function() error("show ran a terminal view") end
      return v
    end
    local good, why = pcall(function() solid:show({ width = 64, height = 48 }) end)
    view.View.new = original
    if not good then error(why, 0) end
    t.ok(state.drew, "show drew nothing on the terminal")
    t.ok(state.v:closed(), "the view was left open")
  end)

  t.test("the terminal library shows a solid by handle", function()
    local ok, err = pcall(view.use_terminal)
    if not ok then
      if os.getenv("CADACLYSM_REQUIRE_TERMINAL") == "1" then error(err, 0) end
      print("  skip: " .. tostring(err):match("^[^\n]*"))
      return
    end
    local v = view.View.new({ title = "terminal", width = 64, height = 48 })
    local before = v:image()
    v:show_solid(bs.Solid.cuboid(20, 20, 20))
    v:frame()
    t.ok(not same(v:image(), before, 32, 24), "the terminal drew nothing inside the silhouette")
    v:close()
  end)

  t.test("save writes a PNG of the view", function()
    local v = offscreen(40, 30)
    if not v then return end
    v:show_solid(bs.Solid.sphere(5))
    v:frame()
    local file = t.tmp("view.png")
    v:save(file)
    local f = assert(io.open(file, "rb"))
    local png = f:read("*a")
    f:close()
    t.eq(png:sub(1, 8), "\137PNG\r\n\26\n", "signature")
    t.eq(png:byte(19) * 256 + png:byte(20), 40, "width")
    t.eq(png:byte(23) * 256 + png:byte(24), 30, "height")
    -- The stream is the image, whole: every row after its filter byte, stored.
    local img = v:image()
    local rows = {}
    for y = 0, img.height - 1 do rows[#rows + 1] = "\0" .. ffi.string(img.rgba + y * img.width * 4, img.width * 4) end
    local raw = table.concat(rows)
    t.ok(png:find(raw:sub(1, 65535), 1, true), "the first stored block is not the image's rows")
    v:close()
  end)

  -- 1.10: a viewport given an ortho top camera reads back as one, a viewport-0 orbit pans it,
  -- camera() round-trips through set_camera(), the rects must match the count, a negative tap
  -- is refused.
  t.test("1.33: textures default on, and read back off once set off", function()
    local v = offscreen(32, 32)
    if not v then return end
    t.eq(v:textures(), true)
    v:set_textures(false)
    t.eq(v:textures(), false)
    v:set_textures(true)
    t.eq(v:textures(), true)
    v:close()
  end)

  t.test("1.10: a viewport's camera is set, read back, moved, aimed and pivoted", function()
    local v = offscreen(64, 48)
    if not v then return end
    local id = { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 }
    v:set_viewports({ { rect = { 0, 0, 64, 48 }, view = id, projection = id, eye = { 0, 0, 1 } } })
    v:set_camera(0, { kind = "ortho", axis_view = { 0, 0, -1 }, axis_right = { 1, 0, 0 }, axis_up = { 0, 1, 0 }, height = 3, radius = 1 })
    local c = v:camera(0)
    t.eq(c.kind, "ortho"); t.eq(c.height, 3)
    t.eq(c.axis_view[3], -1, "the basis reads back as given")
    t.eq(c.axis_right[1], 1); t.eq(c.axis_up[2], 1)
    local x0 = c.target[1]
    v:orbit(10, 0, 0)
    local moved = v:camera(0)
    t.ok(moved.target[1] < x0, "an ortho orbit pans: the centre moved left")
    v:set_camera(0, moved)
    local again = v:camera(0)
    t.eq(again.kind, "ortho")
    for k = 1, 3 do
      t.near(again.target[k], moved.target[k], 1e-6, "camera() -> set_camera() keeps the target")
      t.near(again.axis_up[k], moved.axis_up[k], 1e-6, "camera() -> set_camera() keeps the basis")
    end
    t.eq(again.height, moved.height)
    t.raises(function() v:set_viewport_rects({ { 0, 0, 64, 48 }, { 0, 0, 1, 1 } }) end, "cadaclysm_view_set_viewport_rects")
    v:set_viewport_rects({ { 0, 0, 64, 48 } })
    t.raises(function() v:set_viewport_rects({ { 0, 0, 64, -1 } }) end, "viewport_rects: rect 1's h")
    t.raises(function() v:orbit(1, 1, -2) end, "orbit viewport")
    v:set_tap(3, 0)
    t.raises(function() v:set_tap(-1, 0) end, "cadaclysm_view_set_tap")
    t.ok(v:aim(0, { 0, 1, 0 }, { 0, 0, 1 }))
    v:set_pivot(0, { 1, 2, 3 }); v:set_pivot(0, nil)
    v:standard("top", 0)   -- (frame needs something shown: the file's solid cases cover framing)
    -- Another viewport's moves are its own (the `_in` calls): viewport 1's centre moves, 0's stays.
    v:set_viewports({ { rect = { 0, 0, 32, 48 }, view = id, projection = id, eye = { 0, 0, 1 } },
                  { rect = { 32, 0, 32, 48 }, view = id, projection = id, eye = { 0, 0, 1 } } })
    local ortho = { kind = "ortho", axis_view = { 0, 0, -1 }, axis_right = { 1, 0, 0 }, axis_up = { 0, 1, 0 }, height = 3, radius = 1 }
    v:set_camera(0, ortho); v:set_camera(1, ortho)
    local a0, b0 = v:camera(0).target[1], v:camera(1).target[1]
    v:orbit(10, 0, 1)
    t.ok(v:camera(1).target[1] < b0, "orbit(dx, dy, 1) pans viewport 1")
    t.eq(v:camera(0).target[1], a0, "orbit(dx, dy, 1) leaves viewport 0 alone")
    v:close()
  end)

  t.test("a bad argument is the module's own error, never a raw Lua one", function()
    local v = offscreen(32, 32)
    if not v then return end
    local item = v:show_solid(bs.Solid.cuboid(5, 5, 5))
    local cases = {
      function() v:show_solid(nil) end,
      function() v:show_solid({}) end,
      function() v:show(nil) end,
      function() v:show("solid") end,
      function() v:show_scene(nil) end,
      function() v:show_node(nil) end,
      function() v:orbit(nil, 1) end,
      function() v:zoom("a") end,
      function() v:standard(nil) end,
      function() v:set_layer("sky", true) end,
      function() v:set_background(nil) end,
      function() v:set_background({ 1, 2 }) end,
      function() v:pick(nil, 3) end,
      function() v:pick(-1, 3) end,
      function() v:set_lod("fast") end,
      function() v:set_lod("smooth", -1) end,
      function() v:resize(nil, 4) end,
      function() v:input(nil) end,
      function() v:input({ type = "flick" }) end,
      function() v:show_mesh({}) end,
      function() v:show_mesh({ positions = { 0, 0 }, indices = { 0 }, normals = { 0, 0, 0 } }) end,
      function() v:show_mesh({ positions = { 0, 0, 0 }, indices = { 0 }, edges = { 1, 2, 3 } }) end,
      function() v:show_lines({ 1, 2, 3 }) end,
      function() v:show_lines(nil) end,
      function() v:show_curves({ 1, 2, 3 }) end,
      function() v:show_image({ 1, 2 }, "", 0, 0) end,
      function() v:show_image({ 0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0 }, "abc", 1, 1) end,
      function() v:set_viewports({ 5 }) end,
      function() v:set_viewports({ { rect = { 0, 0, 1 }, view = {}, projection = {}, eye = {} } }) end,
      function() item:set_colour(nil) end,
      function() item:set_colour({ 1, 2 }) end,
      function() item:set_placement({ 1, 2, 3 }) end,
      function() item:set_node_colour(nil, { 1, 1, 1 }) end,
      function() item:set_node_highlight(0, { 1, 1 }) end,
      function() item:set_node_visible("a", true) end,
      function() item:set_node_visible({}, true) end,
      function() v:show_image({ 0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0, 9 }, "abcd", 1, 1) end,
      function() v:show_mesh({ positions = { 0, 0, 0, 1 }, indices = { 0 } }) end,
      function() item:frame_node(nil) end,
      function() item:set_node_transforms({ { 1, 2, 3 } }) end,
      function() item:set_node_transforms(5) end,
      function() item:set_face_colours({ 0, 1 }, { { 1, 0, 0, 1 } }) end,
      function() item:set_face_colours({ 0 }, {}) end,
      function() view.pump("soon") end,
      function() view.use(5) end,
      function() view.View.offscreen(nil, 5) end,
      function() view.View.offscreen(8, 8, { up = "x" }) end,
      function() view.View.offscreen(8, 8, { surfaces = "mesh" }) end,
      function() view.View.in_window({ kind = "win32" }) end,
      function() view.View.in_window({ kind = "xlib", width = 1, height = 1 }) end,
      function() view.View.in_window({ kind = "gdi", width = 1, height = 1 }) end,
      function() v:save(nil) end,
    }
    for i, fn in ipairs(cases) do
      local ok, err = pcall(fn)
      t.ok(not ok, "case " .. i .. " raised nothing")
      t.ok(is_view_error(err), "case " .. i .. " raised a raw error: " .. tostring(err))
    end
    v:close()
  end)

  t.test("empty arrays reach the library as empty arrays, never the NULL that means none", function()
    local v = offscreen(32, 32)
    if not v then return end
    local item = v:show_solid(bs.Solid.cuboid(5, 5, 5))
    -- Face colours: nil clears every face; an empty list colours none and is accepted (Python's).
    item:set_face_colours({ 0, 1, 2, 3, 4, 5 }, { { 1, 0, 0, 1 }, { 1, 0, 0, 1 }, { 1, 0, 0, 1 }, { 1, 0, 0, 1 }, { 1, 0, 0, 1 }, { 1, 0, 0, 1 } })
    v:standard("iso")
    v:frame()
    local red = v:image()
    item:set_face_colours({}, {})
    t.eq(changed(red, v:image()) > 0, true, "an empty face list changed nothing (the red faces stayed)")
    item:set_face_colours(nil)
    -- An empty mesh is the library's refusal (or an empty item), never a crash on a NULL.
    local ok, err = pcall(function() v:show_mesh({ positions = {}, indices = {} }) end)
    t.ok(ok or is_view_error(err), "an empty mesh: " .. tostring(err))
    ok, err = pcall(function() v:show_lines({}) end)
    t.ok(ok or is_view_error(err), "no lines: " .. tostring(err))
    -- An empty viewport list clears them, as Python's does.
    v:set_viewports({})
    v:close()
  end)

  -- A fake library that also parses colour text as the real one does (enough of its forms) and
  -- records every colour a call was handed, rounded (Python's `_seen`).
  local function colour_fake(state)
    local lib = fake(state)
    local C, seen = lib.C, {}
    state.seen = seen
    local names = { red = { 255, 0, 0 }, white = { 255, 255, 255 }, steelblue = { 70, 130, 180 }, lime = { 0, 255, 0 }, blue = { 0, 0, 255 } }
    C.cadaclysm_view_parse_colour = function(text, out)
      local s = ffi.string(text)
      local low = s:lower():match("^%s*(.-)%s*$")
      local hex = low:gsub("^#", "")
      local rgb
      if (#hex == 3 or #hex == 6) and not hex:find("[^0-9a-f]") then
        if #hex == 3 then hex = hex:gsub(".", "%0%0") end
        rgb = { tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16) }
      else
        rgb = names[low]
      end
      if not rgb then
        state.error = ("cadaclysm_view_parse_colour: colour: \"#rgb\", \"#rrggbb\" or a CSS colour name, not '%s'"):format(s)
        return false
      end
      for k = 1, 3 do out[k - 1] = rgb[k] / 255 end
      state.error = ""
      return true
    end
    local function note(what, c, n)
      if c == nil then seen[#seen + 1] = what .. " nil" return end
      local parts = {}
      for k = 0, n - 1 do parts[#parts + 1] = ("%.3f"):format(c[k]) end
      seen[#seen + 1] = what .. " " .. table.concat(parts, ",")
    end
    local id = 0
    local function item() id = id + 1 return id end
    C.cadaclysm_view_show_mesh = function(_, m) note("mesh", m.rgb, 3) return item() end
    C.cadaclysm_view_show_lines = function(_, _, _, c) note("lines", c, 3) return item() end
    C.cadaclysm_view_show_curves = function(_, _, _, c) note("curves", c, 3) return item() end
    C.cadaclysm_view_set_colour = function(_, _, c) note("colour", c, 3) return true end
    C.cadaclysm_view_set_background = function(_, c) note("background", c, 3) end
    C.cadaclysm_view_set_node_color = function(_, _, _, c) note("node_colour", c, 4) return true end
    C.cadaclysm_view_set_node_highlight = function(_, _, _, c) note("node_highlight", c, 4) return true end
    C.cadaclysm_view_set_face_colours = function(_, _, _, c, n) note("faces", c, 4 * n) return true end
    return lib
  end

  t.test("show_text fills CadaclysmViewText with the defaults and the options", function()
    local state = { calls = {} }
    local lib = colour_fake(state)
    local seen = {}
    lib.C.cadaclysm_view_show_text = function(v, txt)
      seen.size, seen.text, seen.mode = txt.size, ffi.string(txt.text), txt.mode
      seen.at = { txt.at[0], txt.at[1], txt.at[2] }
      seen.height, seen.align, seen.on_top, seen.font = txt.height, txt.align, txt.on_top, txt.font
      seen.rgb = { txt.rgb[0], txt.rgb[1], txt.rgb[2] }
      seen.box = { txt.box_rgba[0], txt.box_rgba[1], txt.box_rgba[2], txt.box_rgba[3] }
      seen.padding, seen.offset = txt.box_padding, { txt.offset[0], txt.offset[1] }
      seen.right, seen.up = { txt.right[0], txt.right[1], txt.right[2] }, { txt.up[0], txt.up[1], txt.up[2] }
      return 9
    end
    lib.C.cadaclysm_view_set_text = function(v, id, text) seen.set = { id, ffi.string(text) }; return true end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local label = v:show_text("PART-7", { 1, 2, 3 })
    t.eq(label.id, 9)
    t.eq(seen.size, ffi.sizeof("CadaclysmViewText"))
    t.eq(seen.text, "PART-7"); t.eq(seen.mode, 0); t.eq(seen.align, 6)
    t.eq(seen.at[1], 1); t.eq(seen.at[3], 3); t.eq(seen.height, 12)
    t.eq(seen.rgb[1], 1); t.eq(seen.rgb[3], 1); t.eq(seen.box[4], 0); t.eq(seen.padding, 4)
    t.eq(seen.on_top, 0); t.eq(seen.font, 0); t.eq(seen.right[1], 0); t.eq(seen.up[2], 0)
    v:show_text("T", { 0, 0, 0 }, { mode = "world", size = 2, colour = "red", align = "center", offset = { 3, 4 },
      box = "blue", padding = 6, on_top = true, font = 2, right = { 0, 1, 0 }, up = { 0, 0, 1 } })
    t.eq(seen.mode, 1); t.eq(seen.height, 2); t.eq(seen.align, 4)
    t.eq(seen.rgb[1], 1); t.eq(seen.rgb[2], 0); t.eq(seen.box[3], 1); t.eq(seen.box[4], 1)
    t.eq(seen.offset[2], 4); t.eq(seen.padding, 6); t.eq(seen.on_top, 1); t.eq(seen.font, 2)
    t.eq(seen.right[2], 1); t.eq(seen.up[3], 1)
    label:set_text("PART-8")
    t.eq(seen.set[1], 9); t.eq(seen.set[2], "PART-8")
    t.raises(function() v:show_text("x", { 0, 0, 0 }, { mode = "screen" }) end, 'mode "screen": one of')
    t.raises(function() v:show_text("x", { 0, 0, 0 }, { align = "middle" }) end, 'align "middle": one of')
    t.raises(function() v:show_text("a\0b", { 0, 0, 0 }) end, "a NUL character cannot be shown")
    t.raises(function() v:show_text(nil, { 0, 0, 0 }) end, "text: a string, not nil")
    t.raises(function() label:set_text("a\0b") end, "a NUL character cannot be shown")
    t.raises(function() label:set_text(5) end, "text: a string, not number")
    view._reset()
  end)

  t.test("show_text refuses what is not a vector or a number, and nothing reaches the library", function()
    local state = {}
    local lib = colour_fake(state)
    local reached = 0
    lib.C.cadaclysm_view_show_text = function() reached = reached + 1; return 9 end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local function refused(at, opts, pattern)
      local err = t.raises(function() v:show_text("x", at, opts) end, pattern)
      t.ok(is_view_error(err), "a ViewError: " .. tostring(err))
    end
    refused("red", nil, "show_text at")
    refused(nil, nil, "show_text at: 3 numbers, not nil")
    refused({ 1, 2 }, nil, "show_text at")
    refused({ 0, 0, 0 }, { right = "red" }, "show_text right")
    refused({ 0, 0, 0 }, { up = 5 }, "show_text up")
    refused({ 0, 0, 0 }, { offset = 5 }, "show_text offset")
    refused({ 0, 0, 0 }, { offset = { 1 } }, "show_text offset")
    refused({ 0, 0, 0 }, { size = "big" }, "show_text size")
    refused({ 0, 0, 0 }, { padding = {} }, "show_text padding")
    refused({ 0, 0, 0 }, { font = -1 }, "show_text font")
    refused({ 0, 0, 0 }, { font = 1.5 }, "show_text font")
    refused({ 0, 0, 0 }, { font = "a" }, "show_text font")
    t.eq(reached, 0)
    view._reset()
  end)

  t.test("the text layer is layer 5", function()
    local state = {}
    local lib = colour_fake(state)
    local got
    lib.C.cadaclysm_view_set_layer = function(_, which, on) got = { which, on }; return true end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    v:set_layer("text", false)
    t.eq(got[1], 5); t.eq(got[2], false)
    view._reset()
  end)

  t.test("load_font reads an existing file, takes any other string as bytes, refuses a non-string", function()
    local state = {}
    local lib = colour_fake(state)
    local got = {}
    lib.C.cadaclysm_view_load_font = function(bytes, n) got[#got + 1] = ffi.string(bytes, n); return state.font or 3 end
    view.use(lib)
    local path = t.tmp("font.bin")
    local f = assert(io.open(path, "wb")); f:write("FILE\0BYTES"); f:close()
    t.eq(view.load_font(path), 3)
    t.eq(got[1], "FILE\0BYTES")
    t.eq(view.load_font("not a file, just bytes"), 3)
    -- io.open stops at a NUL, so a path with one would open the file: it must be bytes instead.
    t.eq(view.load_font(path .. string.char(0) .. "x"), 3)
    t.eq(got[3], path .. string.char(0) .. "x")
    t.eq(got[2], "not a file, just bytes")
    os.remove(path)
    t.raises(function() view.load_font(nil) end, "load_font: a path or the font's bytes, not nil")
    t.raises(function() view.load_font(12) end, "load_font: a path or the font's bytes, not number")
    state.font, state.error = 0, "cadaclysm_view_load_font: not a font"
    t.raises(function() view.load_font("\1\2\3") end, "cadaclysm_view_load_font")
    view._reset()
  end)

  t.test("a label draws and picks on the real library", function()
    local v = offscreen(64, 64)
    if not v then return end
    v:set_background("black")
    -- Lime glyphs on a red box: a swapped colour/box pair would still show both colours,
    -- so the counts tell them apart (the box is bigger than the glyphs).
    local label = v:show_text("HH", { 0, 0, 0 }, { colour = "lime", size = 24, align = "centre", box = "red", on_top = true })
    local img = v:image()
    local red, lime = 0, 0
    for y = 0, 63 do for x = 0, 63 do
      local r, g, b = pixel(img, x, y)
      if r > 200 and g < 60 and b < 60 then red = red + 1 end
      if g > 200 and r < 60 and b < 60 then lime = lime + 1 end
    end end
    t.ok(lime > 20, ("the glyphs are drawn: %d lime pixels"):format(lime))
    t.ok(red > 50, ("the box is drawn: %d red pixels"):format(red))
    t.ok(red > lime, ("the box (%d red) covers more than the glyphs (%d lime)"):format(red, lime))
    local hit = v:pick(32, 32)
    t.ok(hit and hit.item == label.id and hit.face == 0, "the label picks at its anchor, line 0")
    label:set_text("H")
    t.ok(changed(img, v:image()) > 0, "set_text changed the picture")
    label:remove()
    -- A label with no box has no red in it at all.
    v:show_text("HH", { 0, 0, 0 }, { colour = "lime", size = 24, align = "centre", on_top = true })
    local bare = v:image()
    local bare_red, bare_lime = 0, 0
    for y = 0, 63 do for x = 0, 63 do
      local r, g, b = pixel(bare, x, y)
      if r > 60 and g < 60 and b < 60 then bare_red = bare_red + 1 end
      if g > 200 and r < 60 and b < 60 then bare_lime = bare_lime + 1 end
    end end
    t.eq(bare_red, 0)
    t.ok(bare_lime > 20, "the box-less label still draws its glyphs")
    t.raises(function() view.load_font("\1\2\3") end, "cadaclysm_view_load_font")
    -- Spec 5: the bundled font's bytes load and draw (the runner's cwd is the repository root).
    local font = view.load_font("crates/cadaclysm-text/fonts/LiberationSans-Regular.ttf")
    t.ok(font > 0, "the bundled font loads from its path")
    local before = v:image()
    v:show_text("W", { 0, 0, 0 }, { colour = "red", size = 24, on_top = true, font = font })
    t.ok(changed(before, v:image()) > 0, "text in the loaded font draws")
    v:close()
  end)

  t.test("every colour takes text through the library's cadaclysm_view_parse_colour; text where an alpha is taken means 1", function()
    local state = {}
    view.use(colour_fake(state))
    local v = view.View.new({ width = 8, height = 8 })
    local item = v:show_mesh({ positions = { 0, 0, 0, 1, 0, 0, 0, 1, 0 }, indices = { 0, 1, 2 }, rgb = "red" })
    item:set_colour("#00f")
    v:set_background("SteelBlue")
    item:set_node_colour(0, "white")
    item:set_node_highlight(0, "#f00")
    item:set_face_colours({ 0, 1 }, { "00ff00", { 0, 0, 1, 0.5 } })
    v:show_lines({ 0, 0, 0, 1, 1, 1 }, "#ffffff")
    v:show_curves({ 0, 0, 0, 1, 1, 0, 0, 1, 2, 0, 0, 1, 3, 0, 0, 1 }, "LIME")
    item:set_colour({ 0.5, 0.5, 0.5 })   -- numbers never reach the parser
    t.eq(table.concat(state.seen, " | "), table.concat({
      "mesh 1.000,0.000,0.000", "colour 0.000,0.000,1.000", "background 0.275,0.510,0.706",
      "node_colour 1.000,1.000,1.000,1.000", "node_highlight 1.000,0.000,0.000,1.000",
      "faces 0.000,1.000,0.000,1.000,0.000,0.000,1.000,0.500", "lines 1.000,1.000,1.000", "curves 0.000,1.000,0.000",
      "colour 0.500,0.500,0.500" }, " | "))
    v:close()
    view._reset()
  end)

  t.test("show_profiles hands the library the Beziers, their segments and the per-profile counts; show routes a profile", function()
    local state = {}
    local lib = colour_fake(state)
    local got
    lib.C.cadaclysm_view_show_profiles = function(_, b, n, segs, counts, pc, c)
      local copy, sc, cc = {}, {}, {}
      for i = 0, n * 16 - 1 do copy[i + 1] = b[i] end
      for i = 0, n - 1 do sc[i + 1] = segs[i] end
      for i = 0, pc - 1 do cc[i + 1] = counts[i] end
      got = { b = copy, n = n, segs = sc, counts = cc, pc = pc, c = c ~= nil and { c[0], c[1], c[2] } or nil }
      return 5
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local a, c = bs.Profile.rect(4, 2), bs.Profile.arc({ 0, 0 }, 2, 0, math.pi * 1.5)
    local want, wsegs = {}, {}
    for _, p in ipairs({ a, c }) do
      for _, x in ipairs(p:beziers()) do want[#want + 1] = x end
      for _, x in ipairs(p:bezier_segments()) do wsegs[#wsegs + 1] = x end
    end
    local item = v:show_profiles({ a, c }, "red")
    t.eq(item.id, 5)
    t.eq(got.n, #want / 16)
    for i = 1, #want do t.near(got.b[i], want[i], 1e-12, "double " .. i) end
    t.eq(table.concat(got.segs, ","), table.concat(wsegs, ","), "segments end to end")
    t.eq(table.concat(got.counts, ","), (#a:beziers() / 16) .. "," .. (#c:beziers() / 16), "per-profile counts")
    t.eq(got.pc, 2)
    t.eq(got.c[1], 1); t.eq(got.c[2], 0)
    v:show_profiles(a)
    t.eq(got.n, #a:beziers() / 16)
    t.eq(got.c, nil, "no colour: the curve colour")
    got = nil
    v:show(a)
    t.eq(got.n, #a:beziers() / 16, "show(profile) reaches show_profiles")
    got = nil
    v:show({ a, c })
    t.eq(got.n, #want / 16, "show(list of profiles) reaches show_profiles")
    got = nil
    t.raises(function() v:show_profiles({}) end, "show_profiles: no profiles")
    t.raises(function() v:show_profiles({ 1 }) end, "show_profiles takes profiles")
    t.raises(function() v:show_profiles({ a, 1 }) end, "show_profiles takes profiles")
    t.raises(function() v:show_profiles(5) end, "show_profiles takes profiles")
    t.raises(function() v:show_profiles(bs.Solid.cuboid(1, 1, 1)) end, "show_profiles takes profiles")
    t.raises(function() v:show(5) end, "show: a Solid, Scene, Node, Profile or NurbsCurve, not")
    t.ok(got == nil, "no refused call reached the library")
    v:close()
    view._reset()
  end)

  t.test("show_nurbs packs degrees, counts, controls with weights and knots; show routes a curve; refusals", function()
    local state = {}
    local lib = colour_fake(state)
    local got
    lib.C.cadaclysm_view_show_nurbs = function(_, d, n, count, cp, kn, c)
      local dd, nn, cc, kk = {}, {}, {}, {}
      local points, knots = 0, 0
      for i = 0, count - 1 do
        dd[i + 1], nn[i + 1] = d[i], n[i]
        points, knots = points + n[i], knots + n[i] + d[i] + 1
      end
      for i = 0, points * 4 - 1 do cc[i + 1] = cp[i] end
      for i = 0, knots - 1 do kk[i + 1] = kn[i] end
      got = { d = dd, n = nn, count = count, cp = cc, kn = kk, c = c ~= nil and { c[0], c[1], c[2] } or nil }
      return 9
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local a = bs.NurbsCurve.new({ { 0, 0, 0 }, { 1, 2, 0 }, { 3, 2, 1 }, { 4, 0, 1 } }, 3, { 1, 2, 3, 1 })
    local b = bs.NurbsCurve.new({ { 0, 0, 0 }, { 1, 1, 0 }, { 2, 0, 0 } }, 2)
    local item = v:show_nurbs(a, "red")
    t.eq(item.id, 9)
    t.eq(got.count, 1); t.eq(got.d[1], 3); t.eq(got.n[1], 4)
    t.eq(table.concat(got.cp, ",", 1, 8), "0,0,0,1,1,2,0,2", "the first two control points with their weights")
    t.eq(#got.cp, 16)
    t.eq(table.concat(got.kn, ","), table.concat(a.knots, ","), "the knots")
    t.eq(got.c[1], 1); t.eq(got.c[2], 0)
    v:show_nurbs({ a, b })
    t.eq(got.count, 2)
    t.eq(got.d[1] .. "," .. got.d[2], "3,2")
    t.eq(got.n[1] .. "," .. got.n[2], "4,3")
    t.eq(#got.kn, (4 + 3 + 1) + (3 + 2 + 1), "knots end to end")
    t.eq(got.c, nil, "no colour: the curve colour")
    got = nil
    v:show(a)
    t.ok(got and got.count == 1, "show(curve) reaches show_nurbs")
    got = nil
    v:show({ a, b })
    t.ok(got and got.count == 2, "show(list of curves) reaches show_nurbs")
    got = nil
    t.raises(function() v:show_nurbs({}) end, "show_nurbs: no curves")
    t.raises(function() v:show_nurbs({ 1 }) end, "show_nurbs takes NURBS curves")
    t.raises(function() v:show_nurbs({ a, 1 }) end, "show_nurbs takes NURBS curves")
    t.raises(function() v:show_nurbs(5) end, "show_nurbs takes NURBS curves")
    t.raises(function() v:show_nurbs(bs.Profile.rect(1, 1)) end, "show_nurbs takes NURBS curves")
    t.ok(got == nil, "no refused call reached the library")
    v:close()
    view._reset()
  end)

  t.test("1.37's item_count, items and set_grid: the live items in order, the grid style's four values, refusals", function()
    local state = {}
    local lib = fake(state)
    local live, grid = {}, nil
    lib.C.cadaclysm_view_item_count = function() return #live end
    lib.C.cadaclysm_view_items = function(_, out, capacity)
      for i = 1, math.min(capacity, #live) do out[i - 1] = live[i] end
      return #live
    end
    lib.C.cadaclysm_view_remove = function(_, id)
      for i, x in ipairs(live) do if x == id then table.remove(live, i) return true end end
      return false
    end
    lib.C.cadaclysm_view_set_grid_style = function(_, axes, step, extent, fit)
      if step < 0 then state.error = "cadaclysm_view_set_grid_style: step is negative" return false end
      state.error = ""
      grid = { axes, step, extent, fit }
      return true
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local shown = {}
    for _, id in ipairs({ 11, 12, 13 }) do
      live[#live + 1] = id
      shown[#shown + 1] = v:_item(id)
    end
    t.eq(v:item_count(), 3)
    shown[2]:remove()
    t.eq(v:item_count(), 2, "one removed")
    local list = v:items()
    t.eq(#list, 2)
    t.ok(list[1] == shown[1] and list[2] == shown[3], "the registered Items, the two live ones in order")
    live[#live + 1] = 14
    t.eq(v:items()[3].id, 14, "an item shown another way is made for its id")
    v:set_grid({ step = 1, extent = 10, fit = "hold" })
    t.eq(table.concat(grid, ","), "0,1,10,2")
    v:set_grid({ axes = true, fit = "follow" })
    t.eq(table.concat(grid, ","), "1,0,0,1", "nil step and extent are automatic")
    v:set_grid()
    t.eq(table.concat(grid, ","), "0,0,0,0", "every default")
    grid = nil
    t.raises(function() v:set_grid({ fit = "bogus" }) end, "set_grid fit")
    t.raises(function() v:set_grid({ step = "wide" }) end, "set_grid step")
    t.raises(function() v:set_grid(5) end, "set_grid")
    t.ok(grid == nil, "no refused call reached the library")
    local e = t.raises(function() v:set_grid({ step = -1 }) end, "cadaclysm_view_set_grid_style")
    t.ok(is_view_error(e), "the library's refusal is a ViewError")
    v:close()
    view._reset()
  end)

  t.test("show_nurbs and show_profiles refuse mismatched lengths before the library", function()
    local state = {}
    local lib = colour_fake(state)
    local called = 0
    lib.C.cadaclysm_view_show_nurbs = function() called = called + 1 return 9 end
    lib.C.cadaclysm_view_show_profiles = function() called = called + 1 return 5 end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local function curve(over)
      local c = { _ptr = 1, degree = 1, control_points = { { 0, 0, 0 }, { 1, 0, 0 } }, weights = { 1, 1 }, knots = { 0, 0, 1, 1 } }
      for k, x in pairs(over) do c[k] = x end
      return c
    end
    t.ok(v:show_nurbs(curve({})), "a well-formed fake curve passes")
    called = 0
    t.raises(function() v:show_nurbs({ curve({}), curve({ weights = { 1 } }) }) end, "show_nurbs: curve 1: 1 weights for 2 control points")
    t.raises(function() v:show_nurbs(curve({ knots = { 0, 1 } })) end, "show_nurbs: curve 0: 2 knots, not 4")
    t.raises(function() v:show_nurbs(curve({ degree = -1, knots = { 0, 1 } })) end, "show_nurbs: curve 0: degree %-1")
    t.raises(function() v:show_nurbs(curve({ degree = 1.5, knots = { 0, 0, 0, 1, 1 } })) end, "show_nurbs: curve 0: degree 1.5")
    t.raises(function() v:show_nurbs(curve({ control_points = {}, weights = {}, knots = { 0, 1 } })) end, "show_nurbs: curve 0: no control points")
    t.raises(function() v:show_nurbs(curve({ control_points = { { 0, 0 }, { 1, 0, 0 } } })) end, "a control point is not three numbers")
    local function profile(b, s)
      return { _handle = 1, beziers = function() return b end, bezier_segments = function() return s end }
    end
    local sixteen = {}
    for i = 1, 16 do sixteen[i] = 0 end
    t.ok(v:show_profiles(profile(sixteen, { 0 })), "a well-formed fake profile passes")
    called = 0
    t.raises(function() v:show_profiles({ profile(sixteen, { 0 }), profile(sixteen, { 0, 1 }) }) end, "show_profiles: profile 1: 16 Bezier numbers for 2 segments")
    t.eq(called, 0, "no refused call reached the library")
    v:close()
    view._reset()
  end)

  t.test("a pick carries t where the library set one, nil on a face", function()
    local state = {}
    local f = fake(state)
    local answers = { { 0.75, 1 }, { 0.5, 0 } }
    f.C.cadaclysm_view_pick_result = function(_, out)
      local a = table.remove(answers, 1)
      out.item, out.t, out.has_t = 7, a[1], a[2]
      return true
    end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    t.eq(v:pick(1, 1).t, 0.75, "has_t 1: the parameter")
    t.eq(v:pick(1, 1).t, nil, "has_t 0: nil")
    view._reset()
  end)

  t.test("show_nurbs and show_profiles on the real library: picks carry the node, the segment and t on a curve", function()
    local v = offscreen(96, 96)
    if not v then return end
    local curve = bs.NurbsCurve.new({ { -1, 0, 0 }, { 1, 0, 0 } }, 1)
    local nurbs = v:show_nurbs({ curve }, "#ff0000")
    t.ok(nurbs.id ~= 0, "a NURBS item")
    v:frame()
    local hit
    for x = 8, 87, 2 do
      for y = 40, 56 do
        local p = not hit and v:pick(x, y) or nil
        if p and p.item == nurbs.id then hit = p end
      end
    end
    t.ok(hit ~= nil, "the curve picks")
    t.eq(hit.node, 0, "curve 0 is node 0")
    t.eq(hit.segment, 0, "its first Bezier")
    t.ok(hit.t ~= nil and hit.t >= 0 and hit.t <= 1, "t is the curve parameter at the hit: " .. tostring(hit.t))
    nurbs:remove()
    local prof = v:show_profiles({ bs.Profile.polyline({ { -1, 0 }, { 1, 0 } }) }, "#00ff00")
    t.ok(prof.id ~= 0, "a profiles item")
    v:frame()
    local phit
    for x = 8, 87, 2 do
      for y = 40, 56 do
        local p = not phit and v:pick(x, y) or nil
        if p and p.item == prof.id then phit = p end
      end
    end
    t.ok(phit ~= nil, "the profile picks")
    t.eq(phit.node, 0, "profile 0 is node 0")
    t.eq(phit.t, nil, "a profile hit has no t")
    t.raises(function() v:show_nurbs({}) end, "show_nurbs: no curves")
    v:close()
  end)

  -- 1.11's points: what show_points hands the library, and what it refuses before it.
  t.test("show_points reaches the contract and returns an item", function()
    local state = {}
    local lib = colour_fake(state)
    local got = {}
    lib.C.cadaclysm_view_show_points = function(_, p, n, rgb, size)
      got.calls = (got.calls or 0) + 1
      got.positions = {}
      for k = 0, 3 * n - 1 do got.positions[#got.positions + 1] = p[k] end
      got.count = n
      got.rgb = rgb ~= nil and { rgb[0], rgb[1], rgb[2] } or nil
      got.size = size
      return 17
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local item = v:show_points({ 0, 0, 0, 1, 2, 3 }, "red", 12)
    t.eq(item.id, 17, "the item")
    t.eq(got.calls, 1, "calls")
    t.eq(table.concat(got.positions, ","), "0,0,0,1,2,3", "the positions")
    t.eq(got.count, 2, "the count")
    t.eq(got.rgb and table.concat(got.rgb, ",") or "NULL", "1,0,0", "red reached the library as (1, 0, 0)")
    t.eq(got.size, 12, "the size")
    item = v:show_points({ 1, 2, 3 })
    t.eq(item.id, 17, "one point's item")
    t.eq(got.calls, 2, "calls")
    t.eq(table.concat(got.positions, ","), "1,2,3", "one point")
    t.eq(got.rgb, nil, "no colour is rgb NULL")
    t.eq(got.size, 8, "no size is 8")
    local ok, err = pcall(function() v:show_points({ 1, 2, 3, 4 }) end)
    t.ok(not ok and is_view_error(err), "four numbers: not a ViewError: " .. tostring(err))
    t.eq(tostring(err), "show_points: three numbers a point, not 4")
    ok, err = pcall(function() v:show_points({ 1, 2, 3 }, { 1, 0 }) end)
    t.ok(not ok and is_view_error(err), "a two-number rgb: not a ViewError: " .. tostring(err))
    t.eq(tostring(err), "show_points rgb: 3 numbers, not 2")
    t.eq(got.calls, 2, "a refused show_points reached the library")
    v:close()
    view._reset()
  end)

  t.test("colour text the library refuses raises its message, and nothing reaches the view", function()
    local state = {}
    view.use(colour_fake(state))
    local v = view.View.new({ width = 8, height = 8 })
    local item = v:show_mesh({ positions = { 0, 0, 0, 1, 0, 0, 0, 1, 0 }, indices = { 0, 1, 2 } })
    local before = #state.seen
    for _, case in ipairs({
      { "blurple", function() item:set_colour("blurple") end },
      { "transparent", function() v:set_background("transparent") end },
      { "nope", function() item:set_node_highlight(0, "nope") end },
      { "rgb(1, 2, 3)", function() item:set_face_colours({ 0 }, { "rgb(1, 2, 3)" }) end },
      { "#f00a", function() v:show_lines({ 0, 0, 0, 1, 1, 1 }, "#f00a") end },
    }) do
      local ok, err = pcall(case[2])
      t.ok(not ok and is_view_error(err), case[1] .. ": not a ViewError: " .. tostring(err))
      t.eq(tostring(err), ("cadaclysm_view_parse_colour: colour: \"#rgb\", \"#rrggbb\" or a CSS colour name, not '%s'"):format(case[1]))
    end
    t.eq(#state.seen, before, "a refused colour reached the view")
    v:close()
    view._reset()
  end)

  t.test("colour text draws on the real library; text it refuses raises its own words", function()
    local v = offscreen(64, 48)
    if not v then return end
    v:set_layer("grid", false)
    v:set_background("#ff0")
    local item = v:show_mesh({ positions = { -1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0 }, indices = { 0, 1, 2, 0, 2, 3 }, rgb = "Blue" })
    v:standard("top")
    v:frame()
    local img = v:image()
    local r, g, b = pixel(img, 32, 24)
    t.ok(b > 150 and r < 80 and g < 80, ("the centre is not blue: %d %d %d"):format(r, g, b))
    r, g, b = pixel(img, 1, 1)
    t.ok(r > 150 and g > 150 and b < 80, ("the corner is not the yellow background: %d %d %d"):format(r, g, b))
    item:set_colour("lime")
    r, g, b = pixel(v:image(), 32, 24)
    t.ok(g > 150 and r < 80 and b < 80, ("the centre is not lime: %d %d %d"):format(r, g, b))
    local ok, err = pcall(function() item:set_colour("blurple") end)
    t.ok(not ok and is_view_error(err) and tostring(err):find("^cadaclysm_view_parse_colour: .*not 'blurple'$") ~= nil, tostring(err))
    v:close()
  end)

  t.test("occluded takes the three names on the real library; no mode and another name are refused", function()
    local v = offscreen(64, 48)
    if not v then return end
    local item = v:show_mesh({ positions = { -1, -1, 0, 1, -1, 0, 1, 1, 0 }, indices = { 0, 1, 2 } })
    for _, name in ipairs({ "off", "solid", "dashed" }) do item:set_occluded(name) end
    t.raises(function() item:set_occluded() end, "occluded: 'nil' is not 'off', 'solid' or 'dashed'")
    t.raises(function() item:set_occluded("_list") end, "occluded: '_list' is not 'off', 'solid' or 'dashed'")
    v:close()
  end)

  t.test("1.28's drafting styles on the real library: dashes, point styles and states, marks, on top", function()
    local v = offscreen(64, 48)
    if not v then return end
    t.ok(ffi.sizeof("CadaclysmViewPick") == 64 and ffi.sizeof("CadaclysmViewEventPick") == 40, "the 1.36 pick and the event's")
    local line = v:show_lines({ -1, 0, 0, 1, 0, 0 })
    line:set_line_style(6, 4)
    line:set_line_style()
    t.raises(function() line:set_line_style(6, 0) end)
    line:set_on_top(true)
    line:set_on_top(false)
    local pts = v:show_points({ 0, 0, 0, 1, 0, 0 }, nil, 9)
    pts:set_point_style("diamond", true)
    t.raises(function() pts:set_point_style("star") end, "point style: 'star' is not 'disc', 'ring', 'square' or 'diamond'")
    pts:set_point_states({ "first", "hover" })
    pts:set_point_states({ 0, 2 })
    t.raises(function() pts:set_point_states({ "hover" }) end)
    v:set_point_state_colours{ hover = { 1, 0, 0 } }
    v:set_point_state_colours{}
    v:set_viewport_border(0, { 1, 0, 0 })
    v:set_viewport_label(0, "FRONT")
    t.raises(function() v:set_viewport_label(0, "a\0b") end, "NUL")
    local label
    for _, xy in ipairs({ { 8, 8 }, { 10, 10 }, { 12, 8 }, { 9, 12 }, { 14, 10 }, { 7, 6 } }) do
      local p = not label and v:pick(xy[1], xy[2]) or nil
      if p and p.viewport_label ~= nil then label = p end
    end
    t.ok(label and label.item == 0 and label.viewport_label == 0, "the label picks as viewport 0")
    v:set_viewport_label(0, nil)
    v:set_viewport_border(0, nil)
    t.raises(function() v:set_viewport_border(3, { 1, 0, 0 }) end)
    v:close()
  end)

  t.test("1.29's live geometry and glyphs on the real library: set_lines, set_curves, set_points, set_mesh_positions, show_glyphs", function()
    local v = offscreen(96, 96)
    if not v then return end
    local line = v:show_lines({ -1, 0, 0, 1, 0, 0 }, "#ff0000")
    line:set_lines({ -1, 1, 0, 1, 1, 0, -1, -1, 0, 1, -1, 0 })
    t.raises(function() line:set_lines({ 1, 2, 3, 4, 5 }) end, "set_lines takes 6 numbers each, not 5")
    local pts = v:show_points({ 0, 0, 0, 1, 0, 0 }, nil, 9)
    pts:set_points({ 0, 1, 0, 1, 1, 0 })
    pts:set_point_states({ "selected", "normal" })
    pts:set_points({ 0, 0, 0 })   -- a new count keeps the states by index (D4)
    pts:set_point_states({ "selected" })
    t.raises(function() pts:set_points({ 1, 2 }) end, "set_points takes 3 numbers each, not 2")
    local bez = { -1, 0, 0, 1, -0.3, 0, 0, 1, 0.3, 0, 0, 1, 1, 0, 0, 1 }
    local curves = v:show_curves(bez)
    curves:set_curves(bez)
    for i = 1, 16 do bez[#bez + 1] = bez[i] end
    curves:set_curves(bez)
    t.raises(function() curves:set_curves({ 1, 2, 3 }) end, "set_curves takes 16 numbers each, not 3")
    local mesh = v:show_mesh({ positions = { -1, -1, 0, 1, -1, 0, 0, 1, 0 }, indices = { 0, 1, 2 } })
    mesh:set_mesh_positions({ -1, -1, 1, 1, -1, 1, 0, 1, 1 })
    mesh:set_mesh_positions({ -1, -1, 1, 1, -1, 1, 0, 1, 1 }, { 0, 0, 1, 0, 0, 1, 0, 0, 1 })
    t.raises(function() mesh:set_mesh_positions({ 0, 0, 0, 1, 0, 0 }) end, "positions has 2 vertices")
    t.raises(function() mesh:set_mesh_positions({ 0, 0, 0, 1, 0, 0, 0, 1, 0 }, { 0, 0, 1 }) end, "3 positions but 1 normals")
    local gv = offscreen(96, 96)
    local crosses = gv:show_glyphs({ -1, 0, 0, 1, 0, 0 }, "cross", 16, "#ff0000", { 1, 0, 0, 0, 1, 0 })
    gv:frame()
    local hit
    for x = 8, 87, 3 do
      for y = 42, 53, 2 do
        local p = not hit and gv:pick(x, y) or nil
        if p and p.item == crosses.id and p.node == 1 then hit = p end
      end
    end
    t.ok(hit ~= nil, "a glyph picks as its node 1")
    gv:close()
    local arrow = v:show_glyphs({ 0, 0, 0 }, "arrow")
    t.ok(arrow.id ~= 0, "an arrow with no dir")
    t.raises(function() v:show_glyphs({ 0, 0, 0 }, "star") end, "show glyphs: 'star' is not a glyph kind")
    t.raises(function() v:show_glyphs({ 0, 0, 0 }, "arrow", 12, nil, { 0, 0, 0, 1, 0, 0 }) end, "1 points but 2 directions")
    t.raises(function() v:show_glyphs({ 0, 0, 0 }, "arrow", 12, "notacolour") end)
    v:close()
  end)

  t.test("the glyph kinds are the header's numbers, by name and on the wire; a missing dir and colour reach the library as NULL", function()
    local path = t.fixture("crates/cadaclysm-view-capi/include/cadaclysm_view.h")
    local state = {}
    local lib = colour_fake(state)
    local sent = {}
    lib.C.cadaclysm_view_show_glyphs = function(_, at, dir, n, kind, size, rgb)
      sent = { n = tonumber(n), kind = tonumber(kind), size = size, dir = dir, rgb = rgb, at1 = at[3] }
      return 21
    end
    lib.C.cadaclysm_view_set_mesh_positions = function(_, id, pos, nrm, n) sent.mesh = { nrm = nrm, n = tonumber(n) } return true end
    lib.C.cadaclysm_view_set_lines = function(_, id, p, n) sent.lines = tonumber(n) return true end
    lib.C.cadaclysm_view_set_curves = function(_, id, p, n) sent.curves = tonumber(n) return true end
    lib.C.cadaclysm_view_set_points = function(_, id, p, n) sent.points = tonumber(n) return false end
    lib.C.cadaclysm_view_show_points = function() return 17 end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local header
    if path then
      local f = assert(io.open(path, "rb"))
      header = f:read("*a")
      f:close()
    end
    t.eq(#view.GLYPH_KINDS, 12, "twelve kinds")
    for i, name in ipairs(view.GLYPH_KINDS) do
      if header then
        t.eq(tonumber(header:match("#define CADACLYSM_VIEW_GLYPH_" .. name:upper() .. " (%d+)")), i - 1, "the header's " .. name)
      end
      local item = v:show_glyphs({ 0, 0, 0, 1, 2, 3 }, name)
      t.eq(sent.kind, i - 1, "the wire carries " .. name)
      t.eq(sent.n, 2, "two glyphs")
      t.eq(sent.size, 12, "the default size")
      t.ok(sent.dir == nil, "no dir is NULL, not a zeroed array")
      t.ok(sent.rgb == nil, "no colour is NULL")
    end
    v:show_glyphs({ 0, 0, 0 }, "tick", 20, "red", { 1, 0, 0 })
    t.ok(sent.dir ~= nil and sent.rgb ~= nil and sent.rgb[0] == 1 and sent.size == 20, "a dir and a colour reach the library")
    local item = v:show_points({ 0, 0, 0 })
    item:set_lines({})
    t.eq(sent.lines, 0, "an empty list is a count of 0")
    item:set_curves({ 0, 0, 0, 1, 1, 0, 0, 1, 2, 0, 0, 1, 3, 0, 0, 1 })
    t.eq(sent.curves, 1, "a curve")
    item:set_mesh_positions({ 0, 0, 0, 1, 1, 1 })
    t.ok(sent.mesh.nrm == nil and sent.mesh.n == 2, "no normals is NULL, the count in vertices")
    state.error = "cadaclysm_view_set_points: refused"
    local e = t.raises(function() item:set_points({ 0, 0, 0, 1, 1, 1 }) end, "cadaclysm_view_set_points: refused")
    t.eq(sent.points, 2, "two points")
    v:close()
  end)

  t.test("the point shapes and states are the header's numbers, by name and on the wire", function()
    local path = t.fixture("crates/cadaclysm-view-capi/include/cadaclysm_view.h")
    local state = {}
    local lib = colour_fake(state)
    local sent = {}
    lib.C.cadaclysm_view_show_points = function() return 17 end
    lib.C.cadaclysm_view_set_point_style = function(_, id, shape, hollow) sent.style = { id, shape, hollow } return true end
    lib.C.cadaclysm_view_set_point_states = function(_, id, states, n)
      sent.states = {}
      for i = 0, n - 1 do sent.states[#sent.states + 1] = states[i] end
      sent.n = n
      return true
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local item = v:show_points({ 0, 0, 0, 1, 0, 0, 2, 0, 0, 3, 0, 0 })
    local header
    if path then
      local f = assert(io.open(path, "rb"))
      header = f:read("*a")
      f:close()
    end
    local function number(prefix, name)
      if not header then return nil end
      return tonumber(header:match("#define " .. prefix .. name:upper() .. " (%d+)"))
    end
    for _, name in ipairs({ "disc", "ring", "square", "diamond" }) do
      local code = view._POINT_SHAPES[name]
      if header then t.eq(code, number("CADACLYSM_VIEW_POINT_", name), "the header's " .. name) end
      item:set_point_style(name, false)
      t.eq(sent.style[2], code, "the wire carries " .. name)
      if header then t.eq(tonumber(sent.style[2]), number("CADACLYSM_VIEW_POINT_", name), "the header's number on the wire: " .. name) end
    end
    item:set_point_style("ring", true)
    t.ok(sent.style[3] == true, "hollow reaches the library")
    item:set_point_states({ "normal", "hover", "selected", "first" })
    t.eq(table.concat(sent.states, ","), "0,1,2,3", "the states in order on the wire")
    for i, name in ipairs({ "normal", "hover", "selected", "first" }) do
      if header then t.eq(sent.states[i], number("CADACLYSM_VIEW_POINT_STATE_", name), "the header's number on the wire: " .. name) end
      t.eq(view._POINT_STATES[name], i - 1, name)
    end
    t.raises(function() item:set_point_states({ "normal", 7 }) end)
    t.raises(function() item:set_point_states({ "bogus" }) end)
    v:close()
  end)

  t.test("a NUL in a viewport label is refused before the library sees it; nil clears", function()
    local state = {}
    local lib = colour_fake(state)
    local calls = {}
    lib.C.cadaclysm_view_set_viewport_label = function(_, i, text, rgb)
      calls[#calls + 1] = { i, text == nil and "NULL" or ffi.string(text), rgb ~= nil and rgb[0] or "NULL" }
      return true
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local e = t.raises(function() v:set_viewport_label(0, "FR\0ONT") end, "NUL")
    t.eq(#calls, 0, "no call made")
    v:set_viewport_label(1, "TOP", "red")
    v:set_viewport_label(1, nil)
    t.eq(calls[1][2] .. calls[1][3], "TOP1", "text and colour on the wire")
    t.eq(calls[2][2], "NULL", "nil is NULL")
    v:close()
  end)

  -- A 2 x 2 opaque red PNG, what the decal cases lay on a box; a cube from -1 to 1, twelve
  -- triangles facing out; a column-major translation.
  local RED_PNG = ("89504e470d0a1a0a0000000d494844520000000200000002080600000072b60d24000000114944415478da63f8cfc0"
    .. "f01f8419600c0047ca07f91ab6f1a90000000049454e44ae426082"):gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end)
  local function cube(extra)
    local m = { positions = { -1, -1, -1, 1, -1, -1, 1, 1, -1, -1, 1, -1, -1, -1, 1, 1, -1, 1, 1, 1, 1, -1, 1, 1 },
      indices = { 0, 2, 1, 0, 3, 2, 4, 5, 6, 4, 6, 7, 0, 1, 5, 0, 5, 4, 1, 2, 6, 1, 6, 5, 2, 3, 7, 2, 7, 6, 3, 0, 4, 3, 4, 7 } }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
  end
  local function moved(x, y, z) return { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, x, y or 0, z or 0, 1 } end

  t.test("1.40's instances, looks and decals reach the library; a bad name is refused before it", function()
    local state = {}
    local lib = fake(state)
    local sent, instanced, next_id = {}, {}, 20
    local function last() return sent[#sent] end
    lib.C.cadaclysm_view_parse_colour = function(text, out)
      if ffi.string(text) ~= "red" then state.error = "not a colour" return false end
      out[0], out[1], out[2] = 1, 0, 0
      return true
    end
    lib.C.cadaclysm_view_show_mesh = function() next_id = next_id + 1 return next_id end
    lib.C.cadaclysm_view_remove = function(_, id) sent[#sent + 1] = { "remove", id } return true end
    lib.C.cadaclysm_view_show_instances = function(_, source, placements, count, rgb)
      local flat, colours = {}, nil
      for k = 0, 16 * count - 1 do flat[#flat + 1] = placements[k] end
      if rgb ~= nil then
        colours = {}
        for k = 0, 3 * count - 1 do colours[#colours + 1] = rgb[k] end
      end
      sent[#sent + 1] = { "instances", source, count, flat, colours }
      next_id = next_id + 1
      instanced[next_id] = count
      return next_id
    end
    lib.C.cadaclysm_view_set_instances = function(_, id, placements, count, rgb)
      if not instanced[id] then state.error = "cadaclysm_view_set_instances: not an instanced item" return false end
      instanced[id] = count
      sent[#sent + 1] = { "set_instances", id, count, rgb == nil and "no colours" or "colours" }
      return true
    end
    lib.C.cadaclysm_view_instance_count = function(_, id) return ffi.new("int64_t", instanced[id] or -1) end
    lib.C.cadaclysm_view_set_look = function(_, id, material, opacity)
      if opacity < 0 or opacity > 1 then state.error = ("cadaclysm_view_set_look: opacity %g is not in 0..1"):format(opacity) return false end
      sent[#sent + 1] = { "look", id, material, opacity }
      return true
    end
    lib.C.cadaclysm_view_show_decal = function(_, target, d)
      local faces
      if d.faces ~= nil then
        faces = {}
        for k = 0, d.face_count - 1 do faces[#faces + 1] = d.faces[k] end
      end
      sent[#sent + 1] = { "decal", target, d.size, ffi.string(d.image, d.image_len), d.projection, d.mode,
        { d.centre[0], d.centre[1], d.centre[2] }, { d.right[0], d.right[1], d.right[2] }, { d.up[0], d.up[1], d.up[2] },
        d.width, d.height, d.depth, { d["repeat"][0], d["repeat"][1] }, faces }
      next_id = next_id + 1
      return next_id
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local mesh = v:show_mesh(cube())
    local inst = v:show_instances(mesh, { moved(-4), moved(0), moved(4) }, { false, "red", { 0, 0, 1 } })
    t.eq(last()[1], "instances")
    t.eq(last()[2], mesh.id, "the source's id")
    t.eq(last()[3], 3, "three placements")
    t.eq(last()[4][13], -4, "the first placement's x, column-major")
    t.eq(last()[4][29], 0, "the second's")
    t.eq(table.concat(last()[5], ","), "-1,0,0,1,0,0,0,0,1", "a negative red for none, then each colour")
    t.eq(inst:instance_count(), 3)
    t.eq(mesh:instance_count(), nil, "not an instanced item")
    inst:set_instances({ moved(1), moved(2) })
    t.eq(table.concat(last(), ","), "set_instances," .. inst.id .. ",2,no colours")
    t.eq(inst:instance_count(), 2)
    v:show_instances(mesh.id, {})
    t.eq(last()[3], 0, "no placements")
    t.ok(is_view_error(t.raises(function() mesh:set_instances({ moved(1) }) end, "not an instanced item")), "the library's refusal")
    local before = #sent
    t.raises(function() v:show_instances(mesh, { moved(0), { 1, 2, 3 } }) end, "show_instances: placement 2: 16 numbers, not 3")
    t.raises(function() v:show_instances(mesh, { moved(0), moved(1) }, { "red" }) end, "show_instances: 2 placements but 1 colours")
    t.raises(function() mesh:set_look("chrome") end, "set_look: material 'chrome' is not 'default', 'plastic'")
    t.raises(function() mesh:set_look("_list") end, "set_look: material '_list' is not")
    t.raises(function() v:show_mesh(cube({ material = "chrome" })) end, "show_mesh: material 'chrome' is not")
    local square = { centre = { 0, 0, 0 }, right = { 1, 0, 0 }, up = { 0, 1, 0 }, width = 1, height = 1 }
    t.raises(function() v:show_decal(mesh, RED_PNG, { projection = "spherical", centre = { 0, 0, 0 }, right = { 1, 0, 0 }, up = { 0, 1, 0 }, width = 1, height = 1 }) end, "projection 'spherical'")
    t.raises(function() v:show_decal(mesh, RED_PNG, { mode = "stamp", centre = { 0, 0, 0 }, right = { 1, 0, 0 }, up = { 0, 1, 0 }, width = 1, height = 1 }) end, "mode 'stamp'")
    t.raises(function() v:show_decal(mesh, RED_PNG, { centre = { 0, 0, 0 }, right = { 1, 0, 0 }, width = 1, height = 1 }) end, "a planar decal needs right and up")
    t.raises(function() v:show_decal(mesh, 5, square) end, "the image is a string of bytes")
    t.eq(#sent, before, "nothing refused in the wrapper reached the library")
    for k, name in ipairs({ "default", "plastic", "metal", "matte", "paint", "brushed", "glass" }) do
      mesh:set_look(name, 0.5)
      t.eq(table.concat(last(), ","), "look," .. mesh.id .. "," .. (k - 1) .. ",0.5", name)
    end
    mesh:set_look()
    t.eq(table.concat(last(), ","), "look," .. mesh.id .. ",0,1", "the defaults")
    local shaded = v:show_mesh(cube({ material = "metal", opacity = 0.5 }))
    t.eq(table.concat(last(), ","), "look," .. shaded.id .. ",2,0.5", "show_mesh's look")
    before = #sent
    v:show_mesh(cube())
    t.eq(#sent, before, "no material and no opacity: no set_look")
    t.raises(function() v:show_mesh(cube({ opacity = 2 })) end, "opacity 2 is not in 0..1")
    t.eq(last()[1], "remove", "a refused look takes the mesh away again")
    v:show_decal(mesh, RED_PNG, { centre = { 0, 0, 1 }, right = { 1, 0, 0 }, up = { 0, 1, 0 }, width = 1, height = 1, depth = 0.1 })
    local d = last()
    t.eq(d[2], mesh.id)
    t.eq(d[3], ffi.sizeof("CadaclysmViewDecal"), "the struct's size")
    t.eq(d[4], RED_PNG, "the image's bytes")
    t.eq(d[5] .. "," .. d[6], "0,0", "planar, overlay")
    t.eq(table.concat(d[7], ","), "0,0,1")
    t.eq(d[10] .. "," .. d[11] .. "," .. d[12], "1,1,0.1")
    t.eq(table.concat(d[13], ","), "1,1", "repeat once")
    t.eq(d[14], nil, "every face")
    v:show_decal(mesh.id, RED_PNG, { projection = "cylindrical", centre = { 0, 0, 0 }, axis = { 0, 0, 1 }, towards = { 1, 0, 0 },
      width = 2, height = 1, mode = "replace", ["repeat"] = { 2, 1 }, faces = { 0, 2 } })
    d = last()
    t.eq(d[5] .. "," .. d[6], "1,1", "cylindrical, replace")
    t.eq(table.concat(d[8], ",") .. ";" .. table.concat(d[9], ","), "0,0,1;1,0,0", "the axis and towards")
    t.eq(table.concat(d[13], ","), "2,1")
    t.eq(table.concat(d[14], ","), "0,2")
    v:close()
    view._reset()
  end)

  t.test("the decal struct is the header's 1.40 layout", function()
    if ffi.abi("32bit") then return end
    local offsets = {}
    for _, f in ipairs({ "size", "image", "image_len", "projection", "centre", "right", "up", "width", "height", "depth",
      "mode", "repeat", "faces", "face_count" }) do
      offsets[#offsets + 1] = f .. "=" .. ffi.offsetof("CadaclysmViewDecal", f)
    end
    t.eq(table.concat(offsets, " "), "size=0 image=8 image_len=16 projection=20 centre=24 right=48 up=72 width=96 height=104 depth=112 mode=120 repeat=124 faces=136 face_count=144")
    t.eq(ffi.sizeof("CadaclysmViewDecal"), 152)
  end)

  t.test("1.40's instances, looks and decals on the real library", function()
    local v = offscreen(96, 72)
    if not v then return end
    v:set_layer("grid", false)
    local box = v:show_mesh(cube({ rgb = { 0.8, 0.8, 0.8 } }))
    local inst = v:show_instances(box, { moved(-4), moved(0), moved(4) }, { false, "red", { 0, 0, 1 } })
    t.eq(inst:instance_count(), 3)
    t.eq(box:instance_count(), nil)
    inst:set_instances({ moved(-3), moved(3) })
    t.eq(inst:instance_count(), 2)
    t.ok(is_view_error(t.raises(function() box:set_instances({ moved(1) }) end, "cadaclysm_view_set_instances")), "refused: not instanced")
    local zero = {}
    for k = 1, 16 do zero[k] = 0 end
    t.raises(function() v:show_instances(box, { zero }) end, "cadaclysm_view_show_instances")
    local shaded = v:show_mesh(cube({ material = "metal", opacity = 0.5 }))
    shaded:set_look("glass", 0.25)
    inst:set_look("paint")
    local count = v:item_count()
    t.raises(function() v:show_mesh(cube({ material = "chrome" })) end, "show_mesh: material 'chrome'")
    t.raises(function() shaded:set_look("chrome") end, "set_look: material 'chrome'")
    t.raises(function() v:show_mesh(cube({ opacity = 2 })) end, "cadaclysm_view_set_look")
    t.eq(v:item_count(), count, "a refused look takes the mesh away again")
    v:standard("top")
    v:frame()
    local before = v:image()
    local decal = v:show_decal(box, RED_PNG, { centre = { 0, 0, 1 }, right = { 1, 0, 0 }, up = { 0, 1, 0 }, width = 1, height = 1, depth = 0.1 })
    t.ok(decal.id > 0, "the decal is an item")
    t.eq(v:item_count(), count + 1)
    t.ok(changed(before, v:image()) > 0, "the decal draws")
    t.raises(function() v:show_decal(box, "", { centre = { 0, 0, 1 }, right = { 1, 0, 0 }, up = { 0, 1, 0 }, width = 1, height = 1 }) end, "cadaclysm_view_show_decal")
    t.raises(function() v:show_decal(inst, RED_PNG, { centre = { 0, 0, 1 }, right = { 1, 0, 0 }, up = { 0, 1, 0 }, width = 1, height = 1 }) end, "cadaclysm_view_show_decal")
    v:close()
  end)

  t.test("1.41's compiled materials and samples reach the library; a refusal raises in its words", function()
    local state = {}
    local lib = fake(state)
    local sent, samples = {}, 0
    local function last() return sent[#sent] end
    local function str(p) return p == nil and "nil" or ffi.string(p) end
    lib.C.cadaclysm_view_show_mesh = function() return 20 end
    lib.C.cadaclysm_view_set_material = function(_, id, wgsl, reflection, values)
      sent[#sent + 1] = { "material", id, str(wgsl), str(reflection), str(values) }
      return true
    end
    lib.C.cadaclysm_view_set_material_value = function(_, id, name, value, count)
      if ffi.string(name) == "nope" then state.error = "cadaclysm_view_set_material_value: material: no uniform nope (the material's: base_color)" return false end
      local list = {}
      for k = 0, count - 1 do list[#list + 1] = ("%.3g"):format(value[k]) end
      sent[#sent + 1] = { "value", id, ffi.string(name), table.concat(list, ",") }
      return true
    end
    lib.C.cadaclysm_view_set_material_texture = function(_, id, name, bytes, n)
      sent[#sent + 1] = { "texture", id, ffi.string(name), ffi.string(bytes, n) }
      return true
    end
    lib.C.cadaclysm_view_set_samples = function(_, n)
      if n > 256 then state.error = ("cadaclysm_view_set_samples: set_samples: %d is more than 256"):format(n) return false end
      samples = n
      return true
    end
    lib.C.cadaclysm_view_samples = function() return samples end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local mesh = v:show_mesh(cube())
    v:set_material(mesh, { wgsl = "fn f() {}", reflection = '{"contract":{"version":1}}',
      values = { base_color = { 1, 0, 0 }, coat_weight = 0.5 }, textures = { ["wood.png"] = "png!" } })
    t.eq(table.concat(sent[1], "|"), 'material|20|fn f() {}|{"contract":{"version":1}}|{"base_color":[1,0,0],"coat_weight":0.5}')
    t.eq(table.concat(sent[2], "|"), "texture|20|wood.png|png!")
    v:set_material(20, { wgsl = "w", reflection = "{}" })
    t.eq(table.concat(last(), "|"), "material|20|w|{}|nil", "no values: NULL")
    v:set_material(mesh, nil)
    t.eq(table.concat(last(), "|"), "material|20|nil|nil|nil", "nil: the item's own shading")
    t.raises(function() v:set_material(mesh, { wgsl = "w" }) end, "needs its reflection")
    v:set_material_texture(mesh, 1, "x")
    t.eq(table.concat(last(), "|"), "texture|20|1|x", "an index as its decimal text")
    v:set_material_value(mesh, "base_color", { 0.2, 0.4, 0.6 })
    t.eq(table.concat(last(), "|"), "value|20|base_color|0.2,0.4,0.6")
    v:set_material_value(mesh.id, "coat_weight", 1)
    t.eq(table.concat(last(), "|"), "value|20|coat_weight|1")
    t.ok(is_view_error(t.raises(function() v:set_material_value(mesh, "nope", 1) end, "no uniform nope")), "the library's refusal")
    t.raises(function() v:set_material_value(mesh, "base_color", "red") end, "a number or a list of numbers")
    t.eq(v:samples(), 0)
    v:set_samples(8)
    t.eq(v:samples(), 8)
    t.raises(function() v:set_samples(257) end, "257 is more than 256")
    v:close()
    view._reset()
  end)

  t.test("1.42's set_line_width reaches the library; a refusal raises in its words", function()
    local state = {}
    local lib = fake(state)
    local sent = {}
    lib.C.cadaclysm_view_show_lines = function() return 21 end
    lib.C.cadaclysm_view_set_line_width = function(_, id, width)
      if width > 64 then state.error = ("cadaclysm_view_set_line_width: set_line_width: %g pt is past 64 pt"):format(width) return false end
      sent[#sent + 1] = id .. "|" .. width
      return true
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local line = v:show_lines({ -1, 0, 0, 1, 0, 0 })
    line:set_line_width(3)
    t.eq(sent[#sent], "21|3")
    line:set_line_width()
    t.eq(sent[#sent], "21|0", "no width: the default")
    t.ok(is_view_error(t.raises(function() line:set_line_width(65) end, "65 pt is past 64 pt")), "the library's refusal")
    v:close()
    view._reset()
  end)

  t.test("1.44's project and vertex colours reach the library; a refusal raises in its words", function()
    local state = {}
    local lib = fake(state)
    local sent = {}
    lib.C.cadaclysm_view_project_in = function(_, vp, p, out)
      if vp ~= 0 then state.error = ("cadaclysm_view_project_in: no viewport %d"):format(vp) return false end
      sent[#sent + 1] = ("%d|%g,%g,%g"):format(vp, p[0], p[1], p[2])
      if p[2] < 0 then out[0], out[1] = 0 / 0, 0 / 0 else out[0], out[1] = p[0] * 10, p[1] * 10 end
      return true
    end
    lib.C.cadaclysm_view_show_mesh = function(_, m)
      local c = {}
      if m.colours ~= nil then for k = 0, 3 * m.vertex_count - 1 do c[#c + 1] = m.colours[k] end end
      sent[#sent + 1] = m.colours == nil and "NULL" or table.concat(c, ",")
      return 31
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local x, y = v:project({ 1, 2, 3 })
    t.eq(x, 10) t.eq(y, 20)
    t.eq(sent[#sent], "0|1,2,3")
    t.eq(v:project({ 1, 2, -3 }), nil, "behind the eye")
    t.ok(is_view_error(t.raises(function() v:project({ 0, 0, 0 }, 2) end, "no viewport 2")), "the library's refusal")
    t.raises(function() v:project({ 0, 0 }) end, "3 numbers, not 2")
    v:show_mesh({ positions = { 0, 0, 0, 1, 0, 0, 0, 1, 0 }, indices = { 0, 1, 2 }, colours = { 1, 0, 0, 0, 1, 0, 0, 0, 1 } })
    t.eq(sent[#sent], "1,0,0,0,1,0,0,0,1")
    v:show_mesh({ positions = { 0, 0, 0, 1, 0, 0, 0, 1, 0 }, indices = { 0, 1, 2 } })
    t.eq(sent[#sent], "NULL", "no colours: NULL")
    t.raises(function() v:show_mesh({ positions = { 0, 0, 0, 1, 0, 0, 0, 1, 0 }, indices = { 0, 1, 2 }, colours = { 1, 0, 0 } }) end,
      "3 positions but 3 colour numbers")
    v:close()
    view._reset()
  end)

  t.test("1.44's clear is one call and lets go of every item; a refusal raises in its words", function()
    local state = {}
    local lib = fake(state)
    lib.C.cadaclysm_view_show_mesh = function() return 31 end
    lib.C.cadaclysm_view_clear = function() state.calls[#state.calls + 1] = "clear" state.error = "" return true end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local item = v:show_mesh({ positions = { 0, 0, 0, 1, 0, 0, 0, 1, 0 }, indices = { 0, 1, 2 } })
    t.ok(v._items[item.id] == item, "the mesh is registered")
    v:clear()
    t.eq(state.calls[#state.calls], "clear")
    t.eq(next(v._items), nil, "every item let go")
    lib.C.cadaclysm_view_clear = function() state.error = "cadaclysm_view_clear: refused" return false end
    t.ok(is_view_error(t.raises(function() v:clear() end, "cadaclysm_view_clear: refused")), "the library's refusal")
    v:close()
    view._reset()
  end)

  t.test("1.45's show_fe_mesh fills CadaclysmViewFeMesh and hands back the range the library wrote", function()
    t.eq(ffi.sizeof("CadaclysmViewFeMesh"), 88, "sizeof CadaclysmViewFeMesh")
    t.eq(ffi.offsetof("CadaclysmViewFeMesh", "range"), 64, "range")
    t.eq(ffi.offsetof("CadaclysmViewFeMesh", "displacements"), 72, "displacements")
    t.eq(ffi.offsetof("CadaclysmViewFeMesh", "deform_scale"), 80, "deform_scale")
    t.eq(ffi.offsetof("CadaclysmViewFeMesh", "bands"), 84, "bands, in the former tail padding")
    t.eq(ffi.sizeof("CadaclysmViewColourScale"), 64, "sizeof CadaclysmViewColourScale")
    t.eq(ffi.offsetof("CadaclysmViewColourScale", "title"), 48, "title")
    t.eq(ffi.offsetof("CadaclysmViewColourScale", "bands"), 56, "the scale's bands")
    local state = {}
    local lib = fake(state)
    local sent = {}
    lib.C.cadaclysm_view_show_fe_mesh = function(_, m, out)
      local kinds = {}
      if m.element_kinds ~= nil then for k = 0, m.element_count - 1 do kinds[#kinds + 1] = m.element_kinds[k] end end
      sent[#sent + 1] = ("%d nodes, %d elements, kind %d, kinds %s, values %s, element_values %s, ramp %d, edges %d, range %g..%g, displacements %s, deform_scale %g"):format(
        m.node_count, m.element_count, m.element_kind, table.concat(kinds, ","), m.values == nil and "NULL" or tostring(m.values[3]),
        m.element_values == nil and "NULL" or tostring(m.element_values[0]), m.ramp, m.edges, m.range[0], m.range[1],
        m.displacements == nil and "NULL" or ("%g,%g"):format(m.displacements[5], m.displacements[11]), m.deform_scale)
      state.bands = m.bands
      out[0], out[1] = m.range[0] == m.range[1] and -1 or m.range[0], m.range[0] == m.range[1] and 2 or m.range[1]
      return 41
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local fe = v:show_fe_mesh({ { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }, { 0, 1, 2, 3 }, "tet4",
      { values = { -1, 0, 1, 2 }, edges = true, ramp = "viridis" })
    t.eq(getmetatable(fe), view.FeMesh, "a FeMesh")
    t.eq(fe.id, 41)
    t.eq(fe.range[1], -1) t.eq(fe.range[2], 2)
    t.ok(v._items[41] == fe, "registered")
    t.eq(sent[#sent], "4 nodes, 1 elements, kind 2, kinds , values 2, element_values NULL, ramp 1, edges 1, range 0..0, displacements NULL, deform_scale 0")
    t.eq(state.bands, 0, "smooth by default")
    local mixed = v:show_fe_mesh({ 0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0, 2, 0, 0 }, { 0, 1, 2, 3, 1, 4, 2 }, nil,
      { kinds = { "quad4", "tri3" }, element_values = { 5, 7 }, range = { 0, 10 }, ramp = "cool_warm" })
    t.eq(mixed.range[1], 0) t.eq(mixed.range[2], 10)
    t.eq(sent[#sent], "5 nodes, 2 elements, kind 0, kinds 1,0, values NULL, element_values 5, ramp 3, edges 0, range 0..10, displacements NULL, deform_scale 0")
    local tet = { { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
    v:show_fe_mesh(tet, { 0, 1, 2, 3 }, "tet4", { displacements = { { 0, 0, 0 }, { 0, 0, 0.5 }, { 0, 0, 0 }, { 0, 0, 2 } }, deform_scale = 3 })
    t.eq(sent[#sent], "4 nodes, 1 elements, kind 2, kinds , values NULL, element_values NULL, ramp 0, edges 0, range 0..0, displacements 0.5,2, deform_scale 3")
    v:show_fe_mesh(tet, { 0, 1, 2, 3 }, "tet4", { displacements = { 0, 0, 0, 0, 0, 0.5, 0, 0, 0, 0, 0, 2 } })
    t.eq(sent[#sent], "4 nodes, 1 elements, kind 2, kinds , values NULL, element_values NULL, ramp 0, edges 0, range 0..0, displacements 0.5,2, deform_scale 0")
    v:show_fe_mesh(tet, { 0, 1, 2, 3 }, "tet4", { values = { -1, 0, 1, 2 }, bands = 8 })
    t.eq(state.bands, 8, "bands reach the library")
    -- 1.45's quadratic kinds: a ten-node tet alone, then mixed with a six-node triangle.
    local tet10 = { 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0.5, 0, 0, 0.5, 0.5, 0, 0, 0.5, 0, 0, 0, 0.5, 0.5, 0, 0.5, 0, 0.5, 0.5 }
    v:show_fe_mesh(tet10, { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 }, "tet10")
    t.eq(sent[#sent], "10 nodes, 1 elements, kind 8, kinds , values NULL, element_values NULL, ramp 0, edges 0, range 0..0, displacements NULL, deform_scale 0")
    v:show_fe_mesh(tet10, { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 0, 1, 2, 4, 5, 6 }, nil, { kinds = { "tet10", "tri6" } })
    t.eq(sent[#sent], "10 nodes, 2 elements, kind 0, kinds 8,6, values NULL, element_values NULL, ramp 0, edges 0, range 0..0, displacements NULL, deform_scale 0")
    local before = #sent
    t.raises(function() v:show_fe_mesh(tet, { 0, 1, 2 }, "tri3", { displacements = { 0, 0, 1 } }) end, "3 displacement numbers for 4 nodes, not three a node")
    t.raises(function() v:show_fe_mesh(tet, { 0, 1, 2 }, "tri3", { deform_scale = -1 }) end, "deform_scale %-1: 0 %(auto%) or more")
    t.raises(function() v:show_fe_mesh(tet, { 0, 1, 2 }, "tri3", { deform_scale = math.huge }) end, "deform_scale inf: 0 %(auto%) or more")
    t.raises(function() v:show_fe_mesh(tet, { 0, 1, 2 }, "tri3", { deform_scale = 0 / 0 }) end, "deform_scale: a number")
    t.raises(function() v:show_fe_mesh(tet, { 0, 1, 2 }, "tri3", { bands = 257 }) end, "257 bands: 0 %(smooth%) to 256")
    t.raises(function() v:show_fe_mesh(tet, { 0, 1, 2 }, "tri3", { bands = 2.5 }) end, "bands: a whole number")
    t.raises(function() v:show_fe_mesh({ 0, 0, 0 }, { 0 }, "tri3", { values = { 1 }, element_values = { 1 } }) end, "not both")
    t.raises(function() v:show_fe_mesh({ 0, 0 }, { 0, 1, 2 }) end, "three numbers a node, not 2")
    t.raises(function() v:show_fe_mesh({ 0, 0, 0 }, { 0, 1, 2, 3, 0 }, "tet4") end, "5 node numbers are no whole tet4 elements of 4")
    t.raises(function() v:show_fe_mesh({ 0, 0, 0 }, { 0, 1, 2 }, "hex27") end, "element kind")
    t.raises(function() v:show_fe_mesh({ 0, 0, 0 }, { 0, 1, 2, 3, 0, 1, 2, 3, 0 }, "tet10") end, "9 node numbers are no whole tet10 elements of 10")
    t.raises(function() v:show_fe_mesh({ 0, 0, 0 }, { 0, 1, 2 }, "tri3", { range = { 1, 1 } }) end, "the smaller first, not equal")
    t.raises(function() v:show_fe_mesh({ 0, 0, 0 }, { 0, 1, 2 }, "tri3", { ramp = "jet" }) end, "one of rainbow, viridis, grey, cool%-warm")
    t.eq(#sent, before, "nothing reached the library")
    v:close()
    view._reset()
  end)

  t.test("1.45's show_fe_vectors fills CadaclysmViewFeVectors and hands back the range the library wrote", function()
    t.eq(ffi.sizeof("CadaclysmViewFeVectors"), 56, "sizeof CadaclysmViewFeVectors")
    t.eq(ffi.offsetof("CadaclysmViewFeVectors", "rgb"), 32, "rgb")
    t.eq(ffi.offsetof("CadaclysmViewFeVectors", "range"), 48, "range")
    local state = {}
    local lib = fake(state)
    local sent = {}
    lib.C.cadaclysm_view_show_fe_vectors = function(_, m, out)
      sent[#sent + 1] = ("%d points, last %g, vector %g, ramp %d, has_rgb %d, rgb %g %g %g, scale %g, range %g..%g"):format(
        m.point_count, m.points[m.point_count * 3 - 3], m.vectors[m.point_count * 3 - 2], m.ramp, m.has_rgb,
        m.rgb[0], m.rgb[1], m.rgb[2], m.scale, m.range[0], m.range[1])
      out[0], out[1] = m.range[0] == m.range[1] and 1 or m.range[0], m.range[0] == m.range[1] and 2 or m.range[1]
      return 43
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local a = v:show_fe_vectors({ { 0, 0, 0 }, { 1, 0, 0 } }, { 0, 0, 1, 0, 2, 0 }, { ramp = "viridis" })
    t.eq(getmetatable(a), view.FeMesh, "a FeMesh")
    t.eq(a.id, 43)
    t.eq(a.range[1], 1) t.eq(a.range[2], 2)
    t.ok(v._items[43] == a, "registered")
    t.eq(sent[#sent], "2 points, last 1, vector 2, ramp 1, has_rgb 0, rgb 0 0 0, scale 0, range 0..0")
    local one = v:show_fe_vectors({ 0, 0, 0 }, { { 1, 0, 0 } }, { colour = { 0, 0.5, 1 }, scale = 0.25, range = { 0, 10 } })
    t.eq(one.range[1], 0) t.eq(one.range[2], 10)
    t.eq(sent[#sent], "1 points, last 0, vector 0, ramp 0, has_rgb 1, rgb 0 0.5 1, scale 0.25, range 0..10")
    local before = #sent
    t.raises(function() v:show_fe_vectors({ 0, 0 }, { 0, 0 }) end, "three numbers a point, not 2")
    t.raises(function() v:show_fe_vectors({ 0, 0, 0, 1, 0, 0 }, { 0, 0, 1 }) end, "1 vectors for 2 points")
    t.raises(function() v:show_fe_vectors({ 0, 0, 0 }, { 0, 0, 1 }, { scale = -1 }) end, "0 %(auto%) or more")
    t.raises(function() v:show_fe_vectors({ 0, 0, 0 }, { 0, 0, 1 }, { range = { 1, 1 } }) end, "the smaller first, not equal")
    t.raises(function() v:show_fe_vectors({ 0, 0, 0 }, { 0, 0, 1 }, { ramp = "jet" }) end, "one of rainbow, viridis, grey, cool%-warm")
    t.raises(function() v:show_fe_vectors({ 0, 0, 0 }, { 0, 0, 1 }, { colour = { 1, 0 } }) end, "3 numbers")
    t.eq(#sent, before, "nothing reached the library")
    v:close()
    view._reset()
  end)

  t.test("1.45's FeMesh:pick fills CadaclysmViewFePick and hands back what the library wrote", function()
    t.eq(ffi.sizeof("CadaclysmViewFePick"), 28, "sizeof CadaclysmViewFePick")
    t.eq(ffi.offsetof("CadaclysmViewFePick", "node_point"), 12, "node_point")
    t.eq(ffi.offsetof("CadaclysmViewFePick", "distance"), 24, "distance")
    local state = {}
    local lib = fake(state)
    local sent = {}
    lib.C.cadaclysm_view_show_fe_vectors = function(_, _, out) out[0], out[1] = 0, 1 return 43 end
    lib.C.cadaclysm_view_fe_pick = function(_, item, p, out)
      sent[#sent + 1] = ("item %d, point %g %g %g, size %d"):format(item, p[0], p[1], p[2], out.size)
      if p[0] == 99 then state.error = "cadaclysm_view_fe_pick: item 43 is not a finite-element mesh" return false end
      out.element, out.node, out.distance = 3, 7, 0.5
      out.node_point[0], out.node_point[1], out.node_point[2] = 1, 2, 3
      return true
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local m = v:show_fe_vectors({ 0, 0, 0 }, { 0, 0, 1 })
    local hit = m:pick({ 0.5, 0.25, 0 })
    t.eq(sent[#sent], "item 43, point 0.5 0.25 0, size 28")
    t.eq(hit.element, 3) t.eq(hit.node, 7) t.eq(hit.distance, 0.5)
    t.eq(hit.node_point[1], 1) t.eq(hit.node_point[2], 2) t.eq(hit.node_point[3], 3)
    local before = #sent
    t.raises(function() m:pick({ 0, 0 }) end, "pick point: 3 numbers, not 2")
    t.raises(function() m:pick(nil) end, "pick point: 3 numbers, not nil")
    t.eq(#sent, before, "nothing reached the library")
    t.raises(function() m:pick({ 99, 0, 0 }) end, "not a finite%-element mesh")
    v:close()
    view._reset()
  end)

  t.test("1.45's show_colour_scale and ramp_colour reach the library as given", function()
    local state = {}
    local lib = fake(state)
    local seen
    lib.C.cadaclysm_view_show_colour_scale = function(_, s)
      seen = ("%d %d %g..%g %d %d %g,%g %gx%g %g %d %s %d"):format(s.size, s.ramp, s.range[0], s.range[1], s.anchor, s.labels,
        s.offset[0], s.offset[1], s.bar[0], s.bar[1], s.text_height, s.order, s.title == nil and "NULL" or ffi.string(s.title), s.bands)
      return 52
    end
    lib.C.cadaclysm_view_ramp_colour = function(ramp, low, high, value, rgb)
      if low > high then state.error = "cadaclysm_view_ramp_colour: range reversed" return false end
      rgb[0], rgb[1], rgb[2] = ramp, value, 1
      return true
    end
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    local o = v:show_colour_scale({ -1, 2 })
    t.eq(getmetatable(o), view.Overlay, "an Overlay")
    t.eq(o.anchor, "top-right")
    t.eq(seen, "64 0 -1..2 2 0 0,0 18x200 12 0 NULL 0", "labels unset: 0, the library's 5")
    v:show_colour_scale({ 0, 10 }, "bottom-left", 4, 6, { ramp = "grey", title = "von Mises (MPa)", labels = 3, bar = { 10, 120 }, text_size = 14, order = 2 })
    t.eq(seen, "64 2 0..10 6 3 4,6 10x120 14 2 von Mises (MPa) 0")
    v:show_colour_scale({ 0, 10 }, "top-left", 0, 0, { bands = 8 })
    t.eq(seen, "64 0 0..10 0 0 0,0 18x200 12 0 NULL 8", "bands reach the library, labels left to it")
    t.raises(function() v:show_colour_scale({ 0 }) end, "2 numbers, not 1")
    local rgb = view.ramp_colour(0.5, 0, 1, "cool-warm")
    t.eq(rgb[1], 3) t.eq(rgb[2], 0.5) t.eq(rgb[3], 1)
    t.ok(is_view_error(t.raises(function() view.ramp_colour(0, 1, 0) end, "range reversed")), "the library's refusal")
    t.raises(function() view.ramp_colour(0, 0, 1, "jet") end, "ramp_colour: ramp")
    v:close()
    view._reset()
  end)

  t.test("1.45's show_view_cube and show_trihedron fill CadaclysmViewOrientation; aim_cube_face takes a name or a number", function()
    local state = {}
    local lib = fake(state)
    local seen
    local function spy(kind, id)
      return function(_, s)
        seen = ("%s %d %d %g,%g %g %d"):format(kind, s.size, s.anchor, s.offset[0], s.offset[1], s.side, s.order)
        return id
      end
    end
    lib.C.cadaclysm_view_show_view_cube = spy("cube", 61)
    lib.C.cadaclysm_view_show_trihedron = spy("axes", 62)
    local aimed = {}
    lib.C.cadaclysm_view_aim_cube_face = function(_, face)
      if face < 1 or face > 6 then
        state.error = ("cadaclysm_view_aim_cube_face: face %d is not a CADACLYSM_VIEW_CUBE_* (1 to 6)"):format(face)
        return false
      end
      aimed[#aimed + 1] = face
      return true
    end
    view.use(lib)
    t.eq(ffi.sizeof("CadaclysmViewOrientation"), 24, "sizeof CadaclysmViewOrientation")
    t.eq(ffi.offsetof("CadaclysmViewOrientation", "order"), 20, "order")
    local v = view.View.new({ width = 8, height = 8 })
    local cube = v:show_view_cube(nil, 0, 0, { side = 64, order = 3 })
    t.eq(getmetatable(cube), view.Overlay, "an Overlay")
    t.eq(cube.anchor, "top-right")
    t.eq(seen, "cube 24 2 0,0 64 3")
    local axes = v:show_trihedron(nil, 8, 9)
    t.eq(axes.anchor, "bottom-left")
    t.eq(seen, "axes 24 6 8,9 0 0", "side unset: 0, the library's 80")
    v:aim_cube_face("front")
    v:aim_cube_face(view.CUBE_FACES.top)
    t.eq(#aimed, 2) t.eq(aimed[1], 3) t.eq(aimed[2], 1)
    t.raises(function() v:aim_cube_face("up") end, "face \"up\"")
    t.ok(is_view_error(t.raises(function() v:aim_cube_face(9) end, "face 9")), "the library's refusal")
    v:close()
    view._reset()
  end)

  t.test("1.44's clear on the real library", function()
    local v = offscreen(96, 72)
    if not v then return end
    local square = { -1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0 }
    local tris = { 0, 1, 2, 0, 2, 3 }
    v:show_mesh({ positions = square, indices = tris })
    v:show_mesh({ positions = square, indices = tris })
    v:standard("top")
    v:image()
    t.eq(v:item_count(), 2)
    v:clear()
    t.eq(v:item_count(), 0, "no items after clear")
    t.eq(#v:items(), 0, "none listed")
    v:clear()
    local far = {}
    for i = 1, #square do far[i] = square[i] + ((i % 3 == 0) and 0 or 1000) end
    v:show_mesh({ positions = far, indices = tris })
    v:image()
    local x, y = v:project({ 1000, 1000, 0 })
    t.ok(x and x >= 0 and x < 96 and y >= 0 and y < 72, ("the next item is framed: %s, %s"):format(tostring(x), tostring(y)))
    v:close()
  end)

  t.test("1.44's project and vertex colours on the real library", function()
    local v = offscreen(96, 72)
    if not v then return end
    v:set_layer("grid", false)
    local square = { -1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0 }
    local tris = { 0, 1, 2, 0, 2, 3 }
    local mesh = v:show_mesh({ positions = square, indices = tris, rgb = "blue", colours = { 1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0 } })
    v:standard("top")
    v:frame()
    local x, y = v:project({ 0, 0, 0 })
    t.ok(x and x >= 0 and x < 96 and y >= 0 and y < 72, ("the centre's pixel: %s, %s"):format(tostring(x), tostring(y)))
    local r, _, b = pixel(v:image(), math.floor(x), math.floor(y))
    t.ok(r > 128 and b < 100, ("the vertex colours, not blue: %d %d"):format(r, b))
    local hit = v:pick(math.floor(x), math.floor(y))
    t.ok(hit and hit.item == mesh.id, "a pick at the projected pixel: " .. tostring(hit and hit.item))
    local eye, target = v:look_of()
    t.eq(v:project({ 2 * eye[1] - target[1], 2 * eye[2] - target[2], 2 * eye[3] - target[3] }), nil, "behind the eye")
    t.raises(function() v:project({ 0, 0, 0 }, 3) end, "no viewport 3")
    t.raises(function() v:project({ 0 / 0, 0, 0 }) end, "not finite")
    t.raises(function() v:show_mesh({ positions = square, indices = tris, colours = { math.huge, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0 } }) end,
      "not finite")
    v:close()
  end)

  t.test("1.42's line widths on the real library", function()
    local v = offscreen(96, 72)
    if not v then return end
    v:set_layer("grid", false)
    local line = v:show_lines({ -0.8, 0, 0, 0.8, 0, 0 }, { 1, 0, 0 })
    v:standard("top")
    line:frame()
    local function reds(img)
      local n = 0
      for i = 0, img.width * img.height * 4 - 4, 4 do
        if img.rgba[i] > 128 and img.rgba[i + 1] < 100 then n = n + 1 end
      end
      return n
    end
    local thin = v:image()
    line:set_line_width(1)
    t.eq(changed(v:image(), thin), 0, "1 is the default")
    line:set_line_width(8)
    local wide = v:image()
    t.ok(reds(wide) > 3 * reds(thin), ("8 pt: %d red pixels, 1 pt: %d"):format(reds(wide), reds(thin)))
    line:set_line_width(0)
    t.eq(changed(v:image(), thin), 0, "0 is the default")
    t.raises(function() line:set_line_width(64.5) end, "is past 64 pt")
    t.raises(function() line:set_line_width(-1) end, "not a finite width")
    local mesh = v:show_mesh(cube())
    t.raises(function() mesh:set_line_width(2) end, "is not a lines or curves item")
    v:close()
  end)

  t.test("1.41's compiled materials on the real library", function()
    local function read(rel)
      local f = assert(io.open(t.fixture(rel), "rb"))
      local text = f:read("*a")
      f:close()
      return text
    end
    local wgsl = read("crates/cadaclysm-view/tests/fixtures/materials/powder_coated_steel.wgsl")
    local reflection = read("crates/cadaclysm-view/tests/fixtures/materials/powder_coated_steel.json")
    local v = offscreen(96, 72)
    if not v then return end
    v:set_layer("grid", false)
    local mesh = v:show_mesh(cube({ rgb = { 1, 0, 0 } }))
    v:standard("iso")
    v:frame()
    local before = v:image()
    v:set_material(mesh, { wgsl = wgsl, reflection = reflection, values = { base_color = { 0.1, 0.3, 0.9 } } })
    local drawn = v:image()
    t.ok(changed(before, drawn) > 0, "the material draws")
    v:set_material_value(mesh, "base_color", { 0.9, 0.9, 0.1 })
    t.ok(changed(drawn, v:image()) > 0, "the uniform changed the picture")
    t.ok(is_view_error(t.raises(function() v:set_material_value(mesh, "base_colour", { 1, 0, 0 }) end, "no uniform base_colour")), "named")
    v:set_material(mesh, nil)
    t.raises(function() v:set_material_value(mesh, "base_color", { 1, 0, 0 }) end, "has no material")
    t.raises(function() v:set_material(9999, { wgsl = wgsl, reflection = reflection }) end, "no item 9999 is shown")
    v:set_samples(8)
    t.eq(v:samples(), 8)
    t.raises(function() v:set_samples(257) end, "257 is more than 256")
    v:set_samples(0)
    t.eq(v:samples(), 0)
    v:close()
  end)

  t.test("finish takes the three names on the real library; no finish and another name are refused", function()
    local v = offscreen(64, 48)
    if not v then return end
    local item = v:show_mesh({ positions = { -1, -1, 0, 1, -1, 0, 1, 1, 0 }, indices = { 0, 1, 2 } })
    for _, name in ipairs({ "gloss", "satin", "matte" }) do item:set_finish(name) end
    t.raises(function() item:set_finish() end, "finish: 'nil' is not 'gloss', 'satin' or 'matte'")
    t.raises(function() item:set_finish("_list") end, "finish: '_list' is not 'gloss', 'satin' or 'matte'")
    v:close()
  end)

  t.test("show_solid takes a material, an opacity and faces on the real library; a bad one is refused, named", function()
    local v = offscreen(64, 48)
    if not v then return end
    local cube = bs.Solid.cuboid(1, 1, 1)
    local ghost = v:show_solid(cube, 0.05, nil, { material = "glass", opacity = 0.5, faces = { 0, 1 } })
    t.ok(ghost.id > 0, "a ghost of two faces was not shown")
    ghost:remove()
    t.ok(v:show_solid(cube, nil, nil, { material = "metal" }).id > 0, "a metal cube was not shown")
    t.raises(function() v:show_solid(cube, nil, nil, { material = "chrome" }) end, "material: 'chrome' is not 'default'")
    t.raises(function() v:show_solid(cube, nil, nil, { material = "_list" }) end, "material: '_list' is not")
    t.raises(function() v:show_solid(cube, nil, nil, { faces = { 99 } }) end, "face 99 is not one of the solid's 6 faces")
    v:close()
  end)

  t.test("pick uses request_pick for viewport 0 and request_pick_in for another, and a refusal raises", function()
    local state = {}
    view.use(fake(state))
    local v = view.View.new({ width = 8, height = 8 })
    local hit = v:pick(3, 4)
    t.ok(hit and hit.item == 7 and hit.node == 1 and hit.face == 2, "the answer was not read")
    v:pick(5, 6, 0)
    v:pick(7, 8, 2)
    local names = {}
    for _, p in ipairs(state.pick) do names[#names + 1] = p[1] .. ":" .. table.concat(p, ",", 2) end
    t.eq(table.concat(names, " "), "request_pick:3,4 request_pick:5,6 request_pick_in:2,7,8")
    state.error = "view: no such viewport"
    local e = t.raises(function() v:pick(1, 1, 3) end, "no such viewport")
    t.ok(is_view_error(e))
    t.eq(tostring(e), "view: no such viewport", "the library's own reason, bare")
    state.error = ""
    v:close()
    view._reset()
  end)

  t.test("pump: a negative wait is none, a failing window stays open (Python), and a closed one is let go", function()
    local state = { pump = 1 }
    view.use(fake(state))
    local a = view.View.new({ width = 8, height = 8 })
    local b = view.View.new({ width = 8, height = 8 })
    t.eq(view.pump(-5), 2, "two windows are open")
    t.eq(state.waits[1], 0, "a negative wait reached the library")
    t.eq(state.waits[2], 0, "the second window waits at all")
    t.eq(view.pump(30), 2)
    t.eq(state.waits[3], 30, "the first window carries the wait")
    state.pump = 2
    t.eq(view.pump(0), 0, "closed windows are counted open")
    t.ok(a:closed() and b:closed(), "a closed window is not marked")
    local calls = #state.waits
    t.eq(view.pump(0), 0)
    t.eq(#state.waits, calls, "a closed window was pumped again")
    t.raises(function() a:draw() end, "the window is closed")
    a:close()
    b:close()
    -- A failing pump: the refusal raises, and the window stays open and is pumped again (Python's).
    state.pump = 9
    state.error = "view: the surface was lost"
    local c = view.View.new({ width = 8, height = 8 })
    local e = t.raises(function() view.pump(0) end, "the surface was lost")
    t.ok(is_view_error(e))
    t.eq(tostring(e), "view: the surface was lost", "bare, as Python's")
    t.ok(not c:closed(), "a window whose pump failed was marked closed")
    local before = #state.waits
    t.raises(function() view.pump(0) end, "the surface was lost")
    t.eq(#state.waits, before + 1, "a window whose pump failed was not pumped again")
    state.error = ""
    state.pump = 1
    t.eq(view.pump(0), 1, "the window whose pump recovered is not counted as the one window open")
    c:close()
    -- No window: it waits and answers zero.
    t.eq(view.pump(0), 0)
    view._reset()
  end)

  t.test("a library chosen away from stays loaded (a LOD thread may still run in it)", function()
    local ok = pcall(view.use_wgpu)
    if not ok then ok = pcall(view.use_terminal) end
    if not ok then return end
    local held = setmetatable({ view.current().C }, { __mode = "v" })
    view.use(fake({}))
    collectgarbage()
    collectgarbage()
    t.ok(held[1] ~= nil, "the clib of the library chosen away from was collected (and its library unloaded)")
    view._reset()
  end)

  t.test("closing a scene opens no library, and without the view module loaded it loads none", function()
    local cad = require("cadaclysm")
    local file = t.fixture("samples/cube.scad")
    if not file then return end
    view._reset()
    local scene = cad.open(file)
    scene:close()
    t.eq(view._loaded(), nil, "closing a scene loaded a view library")
    local loaded = package.loaded["cadaclysm_view"]
    package.loaded["cadaclysm_view"] = nil
    local other = cad.open(file)
    local ok, err = pcall(function() other:close() end)
    local after = package.loaded["cadaclysm_view"]
    package.loaded["cadaclysm_view"] = loaded
    if not ok then error(err, 0) end
    t.eq(after, nil, "closing a scene loaded the view module")
  end)

  -- ---- view ABI 1.8: the pick's clicks and point, the double-click opt-in, focus, navigation ----

  t.test("CadaclysmViewPick is the header 1.30 layout: clicks 16, has_point 20, point 24, overlay 36, viewport_label 40, has_t 52, t 56, 64 bytes (1.36)", function()
    t.eq(ffi.sizeof("CadaclysmViewPick"), 64)
    t.eq(ffi.offsetof("CadaclysmViewPick", "has_t"), 52)
    t.eq(ffi.offsetof("CadaclysmViewPick", "t"), 56)
    local at = {}
    for _, f in ipairs({ "size", "item", "node", "face", "clicks", "has_point", "point", "overlay", "viewport_label" }) do at[#at + 1] = ffi.offsetof("CadaclysmViewPick", f) end
    t.eq(table.concat(at, ","), "0,4,8,12,16,20,24,36,40")
  end)

  t.test("a pick answer and run's pick carry clicks, and the point only where the library set one", function()
    local state = {}
    local f = fake(state)
    local answers = { { 3, 4, 5, 2, 1, { 1.5, -2, 0.25 } }, { 3, 4, 5, 1, 0, { 9, 9, 9 } } }
    local function fill(out, a)
      out.item, out.node, out.face, out.clicks, out.has_point = a[1], a[2], a[3], a[4], a[5]
      out.point[0], out.point[1], out.point[2] = a[6][1], a[6][2], a[6][3]
    end
    f.C.cadaclysm_view_pick_result = function(_, out) fill(out, table.remove(answers, 1)) return true end
    f.C.cadaclysm_view_run = function(_, cam, pick)
      cam.eye[2] = 1
      cam.up[1] = 1
      fill(pick, { 7, 0, 0, 2, 0, { 1, 2, 3 } })
      return true
    end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    local hit = v:pick(1, 1)
    t.ok(hit and hit.item == 3 and hit.node == 4 and hit.face == 5 and hit.clicks == 2, "a double click's hit")
    t.ok(hit.point and hit.point[1] == 1.5 and hit.point[2] == -2 and hit.point[3] == 0.25, "the point it hit")
    local flat = v:pick(1, 1)
    t.ok(flat and flat.clicks == 1, "a click's hit")
    t.eq(flat.point, nil, "has_point 0: the point bytes mean nothing")
    local cam = v:run()
    t.ok(cam.pick and cam.pick.item == 7 and cam.pick.clicks == 2, "run's pick carries clicks")
    t.eq(cam.pick.point, nil, "run's pick: no point without has_point")
    view._reset()
  end)

  t.test("a library answering view ABI 1.8 (1.27, 1.34 or 2.28) is refused with its version", function()
    local function answering(version)
      return { cadaclysm_view_abi_version = function() return version end }
    end
    local e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 8)) end, "view ABI 1.8")
    t.eq(tostring(e), "stand-in: view ABI 1.8, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(2 * 65536 + 28)) end, "view ABI 2.28")
    t.eq(tostring(e), "stand-in: view ABI 2.28, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 25)) end, "view ABI 1.25")
    t.eq(tostring(e), "stand-in: view ABI 1.25, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 26)) end, "view ABI 1.26")
    t.eq(tostring(e), "stand-in: view ABI 1.26, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 27)) end, "view ABI 1.27")
    t.eq(tostring(e), "stand-in: view ABI 1.27, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 28)) end, "view ABI 1.28")
    t.eq(tostring(e), "stand-in: view ABI 1.28, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 29)) end, "view ABI 1.29")
    t.eq(tostring(e), "stand-in: view ABI 1.29, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 30)) end, "view ABI 1.30")
    t.eq(tostring(e), "stand-in: view ABI 1.30, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 31)) end, "view ABI 1.31")
    t.eq(tostring(e), "stand-in: view ABI 1.31, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 32)) end, "view ABI 1.32")
    t.eq(tostring(e), "stand-in: view ABI 1.32, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 33)) end, "view ABI 1.33")
    t.eq(tostring(e), "stand-in: view ABI 1.33, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 34)) end, "view ABI 1.34")
    t.eq(tostring(e), "stand-in: view ABI 1.34, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 35)) end, "view ABI 1.35")
    t.eq(tostring(e), "stand-in: view ABI 1.35, this wrapper needs 1.45 or a later 1.x")
    e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + 36)) end, "view ABI 1.36")
    t.eq(tostring(e), "stand-in: view ABI 1.36, this wrapper needs 1.45 or a later 1.x")
    for minor = 37, 44 do
      e = t.raises(function() view._bound("stand-in", answering(1 * 65536 + minor)) end, "view ABI 1." .. minor)
      t.eq(tostring(e), ("stand-in: view ABI 1.%d, this wrapper needs 1.45 or a later 1.x"):format(minor))
    end
    -- 1.45 passes the gate (this stand-in then fails a later check, never the version's).
    local taken, why = pcall(view._bound, "stand-in", answering(1 * 65536 + 45))
    t.ok(not taken and not tostring(why):find("view ABI", 1, true), "1.45 passes the version gate: " .. tostring(why))
  end)

  t.test("stats: the 1.25 layout; an offscreen view's frames are its images, each with its cost", function()
    t.eq(ffi.sizeof("CadaclysmViewStats"), 40, "sizeof CadaclysmViewStats")
    t.eq(ffi.offsetof("CadaclysmViewStats", "frames_drawn"), 8, "frames_drawn")
    t.eq(ffi.offsetof("CadaclysmViewStats", "last_frame_ms"), 16, "last_frame_ms")
    t.eq(ffi.offsetof("CadaclysmViewStats", "last_gpu_ms"), 20, "last_gpu_ms")
    t.eq(ffi.offsetof("CadaclysmViewStats", "triangles"), 24, "triangles")
    t.eq(ffi.offsetof("CadaclysmViewStats", "draw_calls"), 32, "draw_calls")
    local v = offscreen(64, 48)
    if not v then return end
    local s = v:stats()
    t.eq(s.frames_drawn, 0, "a new view drew nothing")
    t.eq(s.triangles, 0, "no triangles yet")
    v:show_solid(bs.Solid.cuboid(20, 20, 20))
    v:draw()
    t.eq(v:stats().frames_drawn, 0, "an offscreen draw renders nothing")
    v:image()
    s = v:stats()
    t.eq(s.frames_drawn, 1, "one frame")
    t.ok(s.last_frame_ms > 0 and s.triangles >= 12 and s.draw_calls >= 1,
      ("its cost: %g ms, %d triangles, %d draw calls"):format(s.last_frame_ms, s.triangles, s.draw_calls))
    t.ok(s.last_gpu_ms == -1 or (s.last_gpu_ms >= 0 and s.last_gpu_ms < 1000), "the GPU time: " .. s.last_gpu_ms)
    v:image()
    t.eq(v:stats().frames_drawn, 2, "each image counts")
    v:close()
  end)

  t.test("overlays: a holed panel, a crosshair, text and an image over the window, picked before the scene", function()
    t.eq(ffi.sizeof("CadaclysmViewOverlay"), 80, "sizeof CadaclysmViewOverlay")
    t.eq(ffi.sizeof("CadaclysmViewOverlayImage"), 48, "sizeof CadaclysmViewOverlayImage")
    t.eq(ffi.offsetof("CadaclysmViewText", "order"), 112, "CadaclysmViewText.order")
    t.eq(ffi.offsetof("CadaclysmViewPick", "overlay"), 36, "CadaclysmViewPick.overlay")
    local v = offscreen(200, 120)
    if not v then return end
    v:set_background("black")
    local under = v:show_solid(bs.Solid.cuboid(80, 80, 20), 0.05, "#808080")
    v:standard("top")
    v:frame()
    local function near(img, x, y, r, g, b)
      local pr, pg, pb = pixel(img, x, y)
      return math.abs(pr - r) < 40 and math.abs(pg - g) < 40 and math.abs(pb - b) < 40
    end
    -- A rounded red panel with a round hole, filled red (an outline by default), at the window's centre.
    local shape = bs.Profile.rect(60, 40):round(6):with_hole(bs.Profile.circle(8)):coloured("red")
    local panel = v:show_overlay(shape, "centre", 0, 0, { fill = "red" })
    t.ok(getmetatable(panel) == view.Overlay and panel.anchor == "centre", "an Overlay at the centre")
    local img = v:image()
    t.ok(near(img, 120, 60, 255, 0, 0), "the panel red right of its hole")
    t.ok(not near(img, 100, 60, 255, 0, 0), "the hole is not filled")
    local hit = v:pick(120, 60)
    t.ok(hit and hit.overlay == true and hit.item == panel.id and hit.point == nil, "a pick on the panel is the overlay")
    hit = v:pick(100, 60)
    t.ok(hit and hit.overlay == false and hit.item == under.id, "a pick in the hole reaches the part")
    -- Moved 30 px right of the centre: the panel and its hole follow.
    panel:move_to(30, 0)
    img = v:image()
    t.ok(near(img, 155, 60, 255, 0, 0) and not near(img, 85, 60, 255, 0, 0), "the panel moved right")
    t.ok(not near(img, 130, 60, 255, 0, 0), "its hole moved with it")
    panel:move_to(0, 0, "centre")
    -- A stroked crosshair of two open profiles, 20 px in from the top left.
    local across = bs.Profile.polyline({ { -8, 0 }, { 8, 0 } })
    local down = bs.Profile.polyline({ { 0, -8 }, { 0, 8 } })
    local cross = v:show_overlay({ across, down }, "top_left", 20, 20, { stroke = "lime", stroke_width = 2 })
    img = v:image()
    t.ok(near(img, 20, 20, 0, 255, 0) and near(img, 26, 20, 0, 255, 0) and near(img, 20, 14, 0, 255, 0), "the crosshair's arms")
    t.ok(not near(img, 25, 25, 0, 255, 0), "between the arms")
    hit = v:pick(26, 21)
    t.ok(hit and hit.overlay and hit.item == cross.id, "a pick on the crosshair")
    -- Text at the top right, its box's corner 4 px in.
    local fps = v:show_overlay_text("FPS 60", "top-right", 4, 4, { size = 14, colour = "white", box = "blue" })
    img = v:image()
    t.ok(near(img, 194, 6, 0, 0, 255) and not near(img, 197, 2, 0, 0, 255), "the text's box hangs from the top-right corner")
    fps:set_text("FPS 120")
    hit = v:pick(194, 6)
    t.ok(hit and hit.overlay and hit.item == fps.id, "a pick on the text")
    -- An image, 2 x 2 yellow pixels drawn 10 x 10, at the bottom left; moved to the bottom right.
    local yellow = string.rep(string.char(255, 255, 0, 255), 4)
    local pic = v:show_overlay_image(yellow, 2, 2, "bottom-left", 4, 4, { draw_width = 10, draw_height = 10 })
    t.ok(near(v:image(), 8, 110, 255, 255, 0), "the image at the bottom left")
    pic:move_to(4, 4, "bottom-right")
    img = v:image()
    t.ok(pic.anchor == "bottom-right" and near(img, 190, 110, 255, 255, 0) and not near(img, 8, 110, 255, 255, 0), "moved to the bottom right")
    pic:move_to(6, 6)
    t.ok(near(v:image(), 188, 108, 255, 255, 0), "moved, the anchor kept")
    -- Order: a green square of order 1 shown first stays over a later blue one of order 0.
    local sq = bs.Profile.rect(20, 20)
    v:show_overlay(sq, "bottom-left", 60, 30, { fill = "lime", order = 1 })
    v:show_overlay(sq, "bottom-left", 65, 30, { fill = "blue" })
    t.ok(near(v:image(), 63, 90, 0, 255, 0), "order 1 over order 0")
    -- An outline only: "none" fills nothing.
    local outline = v:show_overlay(sq, "top", 0, 30, { fill = "none", stroke = "white", stroke_width = 2 })
    img = v:image()
    t.ok(near(img, 110, 30, 255, 255, 255) and not near(img, 100, 30, 255, 255, 255), "an outline, its inside not filled")
    -- Removed: gone, and the part picked there again.
    panel:remove()
    t.ok(not near(v:image(), 120, 60, 255, 0, 0), "a removed overlay draws nothing")
    hit = v:pick(120, 60)
    t.ok(hit and hit.overlay == false, "a removed overlay is not picked")
    outline:remove()
    local fifteen = {}
    for i = 1, 15 do fifteen[i] = 0 end
    t.raises(function() v:show_overlay(fifteen, "top-left", 0, 0) end, "show_overlay: 16 numbers a curve")
    t.raises(function() v:show_overlay(sq, "middle", 0, 0) end, "show_overlay anchor \"middle\"")
    t.raises(function() v:show_overlay(sq, "top-left", 0, 0, { fill = { 1, 0 } }) end, "show_overlay fill: 3 or 4 numbers")
    t.raises(function() cross:move_to(1 / 0, 0) end, "finite")
    t.raises(function() v:show_overlay_image(yellow, 3, 2, "top-left", 0, 0) end, "show_overlay_image: 3 x 2 pixels need 24 bytes")
    v:close()
  end)

  t.test("an overlay profile draws as its outline by default: stroked in its own colour, else white; filled only where given", function()
    local v = offscreen(120, 80)
    if not v then return end
    v:set_background("black")
    local square = bs.Profile.rect(40, 40)   -- x 40..80, y 20..60 at the window's centre
    -- Any pixel of row 40 from x0 to x1 passing ok: a 1 px stroke on the right edge (x 80) may
    -- fall across two columns.
    local function edge(img, x0, x1, ok)
      for x = x0, x1 do
        if ok(pixel(img, x, 40)) then return true end
      end
      return false
    end
    local function white(r, g, b) return r > 100 and g > 100 and b > 100 end
    local function red(r, g, b) return r > 100 and g < 60 and b < 60 end
    local function dark(img, x)
      local r, g, b = pixel(img, x, 40)
      return r < 40 and g < 40 and b < 40
    end
    -- (a) No style: a white edge, an unfilled inside.
    local o = v:show_overlay(square, "centre", 0, 0)
    local img = v:image()
    t.ok(edge(img, 78, 82, white), "no style: the edge is stroked white")
    t.ok(dark(img, 60), "no style: the inside is not filled")
    o:remove()
    -- (b) A coloured profile: stroked in its colour, still not filled.
    o = v:show_overlay(square:coloured("red"), "centre", 0, 0)
    img = v:image()
    t.ok(edge(img, 78, 82, red) and not edge(img, 78, 82, white), "a coloured profile strokes in its colour")
    t.ok(dark(img, 60), "a coloured profile is not filled")
    o:remove()
    -- (c) Fill only: a fill and stroke "none".
    o = v:show_overlay(square, "centre", 0, 0, { fill = "lime", stroke = "none" })
    img = v:image()
    local r, g, b = pixel(img, 60, 40)
    t.ok(g > 200 and r < 60 and b < 60, "fill only: the inside is lime")
    t.ok(not edge(img, 76, 84, function(pr, _, pb) return pr > 60 or pb > 60 end), "fill only: no stroke on the edge")
    o:remove()
    -- Raw Beziers have no colour of their own: white.
    o = v:show_overlay(square:beziers(), "centre", 0, 0)
    img = v:image()
    t.ok(edge(img, 78, 82, white) and dark(img, 60), "raw Beziers: stroked white, not filled")
    o:remove()
    -- (d) Neither a fill nor a stroke: refused.
    t.raises(function() v:show_overlay(square, "centre", 0, 0, { fill = "none", stroke = " NONE " }) end,
      "show_overlay: neither a fill nor a stroke")
    v:close()
  end)

  t.test("line colours: a colour read back, an item's curve colour drawn and cleared", function()
    local v = offscreen(64, 48)
    if not v then return end
    v:set_isocurve_colour("#00ff00", true)
    local s = v:isocurve_colour()
    t.ok(s.from_part and s.colour[1] == 0 and s.colour[2] == 1 and s.colour[3] == 0, "isocurve colour round trip")
    t.ok(v:curve_colour().from_part, "curves follow their part by default")
    v:set_edge_colour("#202020")
    t.ok(not v:edge_colour().from_part, "edge colour round trip")
    t.raises(function() v:set_edge_colour(nil) end, "set_edge_colour: a colour")
    local line = v:show_lines({ -0.8, 0, 0, 0.8, 0, 0 }, "red")
    v:standard("top")
    line:frame()
    local function greens()
      local img = v:image()
      local n = 0
      for k = 0, img.width * img.height - 1 do
        local r, g, b = img.rgba[4 * k], img.rgba[4 * k + 1], img.rgba[4 * k + 2]
        if g > 150 and r < 100 and b < 100 then n = n + 1 end
      end
      return n
    end
    t.eq(greens(), 0, "red first")
    line:set_curve_colour("lime")
    t.ok(greens() > 0, "the segment green")
    line:set_curve_colour(nil)
    t.eq(greens(), 0, "nil: the view's colour again")
    v:close()
  end)

  t.test("occluded style: set, read back, a bad dim refused by the library, false restores the default", function()
    local v = offscreen(64, 64)
    if not v then return end
    v:set_occluded_style{ dash = 10, gap = 5, dim = 0.25, colour = { 0.5, 0.5, 0.5 } }
    local s = v:occluded_style()
    t.ok(s.dash == 10 and s.gap == 5 and math.abs(s.dim - 0.25) < 1e-6 and s.colour[3] == 0.5, "occluded style round trip")
    t.ok(not pcall(function() v:set_occluded_style{ dim = 1.5 } end), "dim 1.5 refused")
    t.eq(v:occluded_style().dash, 10, "a refused style leaves the last one")
    v:set_occluded_style{ colour = "#ff0000" }
    t.eq(v:occluded_style().colour[1], 1, "colour text")
    v:set_occluded_style(false)
    local d = v:occluded_style()
    t.ok(d.colour == nil and d.dash == 6 and d.gap == 4 and math.abs(d.dim - 0.5) < 1e-6, "default")
    v:close()
  end)

  t.test("clip planes: the 1.40 layout, set, read back, refusals as errors, clear", function()
    t.eq(ffi.sizeof("CadaclysmViewClipPlane"), 128, "sizeof CadaclysmViewClipPlane")
    t.eq(ffi.offsetof("CadaclysmViewClipPlane", "cap_alpha"), 120, "offsetof cap_alpha")
    t.eq(ffi.offsetof("CadaclysmViewClipPlane", "reserved_1_40"), 124, "offsetof reserved_1_40")
    t.eq(ffi.offsetof("CadaclysmViewClipPlane", "outline"), 96, "offsetof outline")
    t.eq(ffi.offsetof("CadaclysmViewClipPlane", "outline_colour"), 100, "offsetof outline_colour")
    t.eq(ffi.offsetof("CadaclysmViewClipPlane", "outline_width"), 112, "offsetof outline_width")
    t.eq(ffi.offsetof("CadaclysmViewClipPlane", "reserved"), 116, "offsetof reserved")
    t.eq(view.CLIP_PLANES, 6, "CLIP_PLANES")
    local v = offscreen(64, 64)
    if not v then return end
    for k = 0, 5 do t.eq(v:clip_plane(k), nil, "slot " .. k .. " starts empty") end
    v:set_clip_plane(0, { 1, 2, 3 }, { 0, 0, 2 })
    local p = v:clip_plane(0)
    t.ok(p.point[1] == 1 and p.point[3] == 3 and p.normal[3] == 1 and p.normal[1] == 0, "the normal comes back of unit length")
    t.ok(p.cap == nil and p.hatch == nil and p.hatch_angle == math.pi / 4 and p.hatch_spacing == 0 and p.hatch_width == 1, "defaults")
    v:set_clip_plane(2, { 0, 0, 0 }, { 1, 0, 0 }, { cap = "#ff0000", hatch = { 0, 0, 1 }, hatch_angle = 0.5, hatch_spacing = 0.5, hatch_width = 0 })
    p = v:clip_plane(2)
    t.ok(p.cap[1] == 1 and p.cap[2] == 0 and p.hatch[3] == 1, "cap and hatch colours")
    t.ok(p.hatch_angle == 0.5 and p.hatch_spacing == 0.5 and p.hatch_width == 1, "a zero width resolves to 1")
    v:draw()
    local e = t.raises(function() v:set_clip_plane(1, { 0, 0, 0 }, { 0, 0, 1 }, { hatch = "red" }) end, "hatch needs a cap")
    t.ok(tostring(e):find("cadaclysm_view_set_clip_plane", 1, true), "the library's words: " .. tostring(e))
    t.raises(function() v:set_clip_plane(0, { 0, 0, 0 }, { 0, 0, 0 }) end, "normal is zero")
    t.eq(v:clip_plane(0).point[1], 1, "a refusal changed nothing")
    t.eq(v:clip_plane(1), nil, "a refused slot stays empty")
    t.raises(function() v:set_clip_plane(6, { 0, 0, 0 }, { 0, 0, 1 }) end, "slot 6")
    t.raises(function() v:clip_plane(6) end, "slot 6")
    v:clear_clip_plane(0)
    v:clear_clip_plane(0)
    t.eq(v:clip_plane(0), nil, "cleared")
    t.ok(v:clip_plane(2) ~= nil, "the other slot kept")
    v:close()
  end)

  t.test("1.40: a translucent cap reads back its alpha; set_camera(eye, target) and look_of round-trip", function()
    local v = offscreen(64, 64)
    if not v then return end
    v:set_clip_plane(0, { 0, 0, 0 }, { 1, 0, 0 }, { cap = "#3366ff", cap_alpha = 0.5 })
    local p = v:clip_plane(0)
    t.ok(math.abs(p.cap[1] - 0x33 / 255) < 1e-3 and math.abs(p.cap[2] - 0x66 / 255) < 1e-3 and p.cap[3] == 1, "the cap's colour")
    t.eq(p.cap_alpha, 0.5, "cap_alpha")
    v:draw()
    v:set_clip_plane(0, { 0, 0, 0 }, { 1, 0, 0 }, { cap = { 0, 1, 0, 0.25 } })
    t.eq(v:clip_plane(0).cap_alpha, 0.25, "a fourth number")
    v:set_clip_plane(0, { 0, 0, 0 }, { 1, 0, 0 }, { cap = "navy" })
    t.eq(v:clip_plane(0).cap_alpha, 1, "text alone: opaque")
    t.raises(function() v:set_clip_plane(0, { 0, 0, 0 }, { 1, 0, 0 }, { cap = "red", cap_alpha = 1.5 }) end, "cap_alpha: a number in %(0, 1%]")
    t.raises(function() v:set_clip_plane(0, { 0, 0, 0 }, { 1, 0, 0 }, { cap = "red", cap_alpha = 0 }) end, "cap_alpha: a number in %(0, 1%]")

    local function near(a, b) for k = 1, 3 do if math.abs(a[k] - b[k]) > 1e-3 then return false end end return true end
    v:set_camera({ 3, -4, 2 }, { 0.5, 0.25, 0 })
    local eye, target, up = v:look_of()
    t.ok(near(eye, { 3, -4, 2 }), "the eye round-trips")
    t.ok(near(target, { 0.5, 0.25, 0 }), "the target round-trips")
    t.ok(math.abs(math.sqrt(up[1] ^ 2 + up[2] ^ 2 + up[3] ^ 2) - 1) < 1e-3, "up is of unit length")
    local c = v:camera()
    t.ok(near(c.eye, eye) and near(c.target, target) and near(c.up, up), "camera() agrees, with up")
    t.raises(function() v:set_camera({ 1, 1, 1 }, { 1, 1, 1 }) end, "cadaclysm_view_look_at")
    t.ok(near((v:look_of(0)), { 3, -4, 2 }), "a refusal changed nothing")
    t.raises(function() v:set_camera({ 1, 1 }, { 0, 0, 0 }) end, "set_camera eye: 3 numbers, not 2")
    t.raises(function() v:look_of(5) end, "viewport")
    v:close()
  end)

  t.test("clip sets: the outline, the cutaway, a viewport's own set and inheriting", function()
    t.eq(view.CLIP_VIEWPORTS, 8, "CLIP_VIEWPORTS")
    local v = offscreen(64, 64)
    if not v then return end
    v:set_clip_plane(0, { 0, 0, 0 }, { 0, 0, 1 }, { cap = "#808080", outline = { 1, 0, 0 }, outline_width = 0 })
    local p = v:clip_plane(0)
    t.ok(p.outline[1] == 1 and p.outline[2] == 0 and p.outline_width == 1, "a zero outline width reads back 1")
    v:set_clip_plane(1, { 0, 0, 0 }, { 1, 0, 0 }, { outline = "#0000ff", outline_width = 3 })
    p = v:clip_plane(1)
    t.ok(p.cap == nil and p.outline[3] == 1 and p.outline_width == 3, "an outline with no cap")
    t.eq(v:clip_plane(2), nil, "an empty slot")
    local e = t.raises(function() v:set_clip_plane(1, { 0, 0, 0 }, { 1, 0, 0 }, { outline = "red", outline_width = 200 }) end,
      "outline width 200 is above 100 points")
    t.ok(tostring(e):find("cadaclysm_view_set_clip_plane", 1, true), "the library's words: " .. tostring(e))
    t.eq(v:clip_plane(1).outline_width, 3, "a refusal changed nothing")
    t.eq(v:clip_mode(), "intersection", "the default mode")
    v:set_clip_mode("cutaway")
    t.eq(v:clip_mode(), "cutaway", "the cutaway")
    v:draw()
    t.raises(function() v:set_clip_mode("inherit") end, "clip mode")
    v:set_clip_mode("intersection")
    t.eq(v:clip_mode(), "intersection", "back to the intersection")
    t.eq(v:viewport_clip_mode(0), nil, "viewport 0 inherits")
    t.eq(v:viewport_clip_plane(0, 0), nil, "and has no plane of its own")
    v:set_viewport_clip_plane(0, 2, { 1, 2, 3 }, { 0, 2, 0 }, { outline = "#00ff00" })
    p = v:viewport_clip_plane(0, 2)
    t.ok(p.point[2] == 2 and p.normal[2] == 1 and p.outline[2] == 1 and p.outline_width == 1, "viewport 0's own plane")
    t.eq(v:viewport_clip_mode(0), "intersection", "its own set's mode")
    t.eq(v:viewport_clip_plane(0, 0), nil, "its other slots empty")
    v:draw()
    t.raises(function() v:set_viewport_clip_plane(1, 0, { 0, 0, 0 }, { 0, 0, 1 }) end, "no viewport 1")
    v:set_viewport_clip_mode(0, "cutaway")
    t.eq(v:viewport_clip_mode(0), "cutaway", "the viewport's cutaway")
    v:clear_viewport_clip_plane(0, 2)
    t.eq(v:viewport_clip_plane(0, 2), nil, "cleared")
    t.eq(v:viewport_clip_mode(0), "cutaway", "a clear keeps the own set")
    v:set_viewport_clip_mode(0, nil)
    t.eq(v:viewport_clip_mode(0), nil, "inherit drops the own set")
    t.ok(v:clip_plane(0) ~= nil, "the view-wide set is untouched")
    t.raises(function() v:set_viewport_clip_mode(0, "union") end, "viewport clip mode")
    v:close()
  end)

  -- ---- view ABI 1.9: the lighting ----

  t.test("lighting is set, read back, and another name is refused before the library", function()
    local state = { lighting = 0 }
    local f = fake(state)
    f.C.cadaclysm_view_set_lighting = function(_, which)
      state.calls[#state.calls + 1] = "set_lighting " .. tonumber(which)
      state.lighting = tonumber(which)
      return true
    end
    f.C.cadaclysm_view_lighting = function()
      state.calls[#state.calls + 1] = "lighting"
      return state.lighting
    end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    state.calls = {}
    t.eq(v:lighting(), "headlight")
    v:set_lighting("studio")
    t.eq(v:lighting(), "studio")
    local e = t.raises(function() v:set_lighting("noon") end, "lighting")
    t.ok(tostring(e):find('lighting "noon": one of headlight, studio', 1, true), tostring(e))
    t.eq(v:lighting(), "studio")
    v:set_lighting("headlight")
    t.eq(v:lighting(), "headlight")
    t.eq(table.concat(state.calls, ","), "lighting,set_lighting 1,lighting,lighting,set_lighting 0,lighting")
    view._reset()
  end)

  t.test("last_pick reads a landed answer once without waiting: nil, false for nothing hit, the library error", function()
    local state = {}
    local f = fake(state)
    local answers = { "none", { 3, 4, 5, 2, 1 }, { 0, 0, 0, 1, 0 } }
    f.C.cadaclysm_view_pick_result = function(_, out)
      local a = table.remove(answers, 1)
      if a == nil or a == "none" then state.error = "cadaclysm_view_pick_result: no pick result" return false end
      out.item, out.node, out.face, out.clicks, out.has_point = a[1], a[2], a[3], a[4], a[5]
      out.point[0], out.point[1], out.point[2] = 1, 2, 3
      return true
    end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    local calls = #state.calls
    t.eq(v:last_pick(), nil, "nothing landed yet")
    local hit = v:last_pick()
    t.ok(hit and hit.item == 3 and hit.node == 4 and hit.face == 5 and hit.clicks == 2, "a landed double click")
    t.ok(hit.point and hit.point[1] == 1 and hit.point[2] == 2 and hit.point[3] == 3, "its point")
    t.eq(v:last_pick(), false, "a click on nothing")
    t.eq(v:last_pick(), nil, "each answer is read once")
    state.error = ""
    t.eq(v:last_pick(), nil, "nothing landed, nothing said")
    f.C.cadaclysm_view_pick_result = function() state.error = "boom from pick_result" return false end
    local e = t.raises(function() v:last_pick() end, "boom")
    t.eq(tostring(e), "boom from pick_result", "the library's own message, bare")
    t.eq(#state.calls, calls, "last_pick never asks or draws")
    view._reset()
  end)

  t.test("set_double_click_frames, focus and navigation reach the library with their arguments", function()
    local state = {}
    local f = fake(state)
    local seen, nav = {}, 0
    f.C.cadaclysm_view_set_double_click_frames = function(_, on) seen[#seen + 1] = "dc " .. tostring(on) end
    f.C.cadaclysm_view_focus = function(_, p)
      seen[#seen + 1] = ("focus %g %g %g"):format(p[0], p[1], p[2])
      if p[0] ~= p[0] then state.error = "cadaclysm_view_focus: the point is not finite" return false end
      return true
    end
    f.C.cadaclysm_view_navigation = function() seen[#seen + 1] = "navigation" return nav end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    v:set_double_click_frames(true)
    v:set_double_click_frames(false)
    v:focus({ 1, -2, 3.5 })
    t.eq(v:navigation(), "orbit")
    nav = 1
    t.eq(v:navigation(), "fly")
    t.eq(table.concat(seen, "; "), "dc true; dc false; focus 1 -2 3.5; navigation; navigation")
    local e = t.raises(function() v:focus({ 0 / 0, 0, 0 }) end, "not finite")
    t.eq(tostring(e), "cadaclysm_view_focus: the point is not finite", "the library's own reason, bare")
    state.error = ""
    local before = #seen
    t.raises(function() v:focus({ 1, 2 }) end, "focus: 3 numbers, not 2")
    t.raises(function() v:focus(nil) end, "focus: 3 numbers, not nil")
    t.raises(function() v:focus("123") end, "focus")
    t.eq(#seen, before, "a refused point reached the library")
    view._reset()
  end)

  local SQUARE = { positions = { -1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0 }, indices = { 0, 1, 2, 0, 2, 3 }, rgb = { 1, 0, 0 } }

  -- The square from the top, zoomed out so a framing visibly changes the picture.
  local function framed_square()
    local v = offscreen(64, 48)
    if not v then return nil end
    v:set_layer("grid", false)
    local item = v:show_mesh(SQUARE)
    v:standard("top")
    v:frame()
    v:zoom(-3)
    v:draw()
    return v, item
  end

  -- Down, up, down, up at one pixel within the double-click time.
  local function double_click(v, x, y)
    for _, e in ipairs({ { 0, "pointer_down" }, { 10, "pointer_up" }, { 60, "pointer_down" }, { 70, "pointer_up" } }) do
      v:input({ type = e[2], x = x, y = y, time_ms = 1000 + e[1] })
    end
  end

  -- The answer an input asked for, read through last_pick as the view's draws land it: drawn
  -- for up to ten seconds of wall time (a loaded machine lands it late; a count of draws alone
  -- can run out in milliseconds). false for a click on nothing.
  local function land(v)
    local deadline = os.time() + 10
    while os.time() <= deadline do
      v:draw()
      local answer = v:last_pick()
      if answer ~= nil then return answer end
    end
    error("the pick never landed", 0)
  end

  t.test("a double click answers clicks 2 with its point and leaves the picture (real library)", function()
    local v, item = framed_square()
    if not v then return end
    local before = v:image()
    t.eq(v:last_pick(), nil, "nothing clicked yet")
    double_click(v, 32, 24)
    local hit = land(v)
    t.ok(hit and hit.item == item.id and hit.clicks == 2, "a double click's answer")
    t.ok(hit.point and math.abs(hit.point[3]) < 1e-3 and math.abs(hit.point[1]) < 0.2, "the square's centre, z 0")
    t.eq(changed(before, v:image()), 0, "a double click moves nothing by default")
    t.eq(v:last_pick(), nil, "each answer is read once")
    -- One click on the background, well after: landed, with nothing hit.
    v:input({ type = "pointer_down", x = 1, y = 1, time_ms = 5000 })
    v:input({ type = "pointer_up", x = 1, y = 1, time_ms = 5010 })
    t.eq(land(v), false, "a click on the background")
    v:close()
  end)

  t.test("set_double_click_frames(true) makes the same double click frame (real library)", function()
    local v = framed_square()
    if not v then return end
    local before = v:image()
    v:set_double_click_frames(true)
    double_click(v, 32, 24)
    local hit = land(v)
    t.ok(hit and hit.clicks == 2, "opted in: still a pick of clicks 2")
    t.ok(changed(before, v:image()) > 0, "opted in, the double click framed what it hit")
    v:close()
  end)

  t.test("navigation is fly after a fly key, Tab toggles it, focus leaves it (real library)", function()
    local v = offscreen(64, 48)
    if not v then return end
    local function key(k) v:input({ type = "key", key = k, key_down = true }) v:input({ type = "key", key = k, key_down = false }) end
    t.eq(v:navigation(), "orbit")
    key("KeyW")
    t.eq(v:navigation(), "fly", "the mode outlives the key")
    key("Tab")
    t.eq(v:navigation(), "orbit")
    key("KeyW")
    v:focus({ 1, 2, 3 })
    t.eq(v:navigation(), "orbit", "focus leaves fly mode")
    v:close()
  end)

  t.test("focus moves the orbit point and focus back restores the picture (real library)", function()
    local v = framed_square()
    if not v then return end
    local before = v:image()
    t.ok(math.abs(v:pick(32, 24).point[1]) < 0.2, "the centre looks at the middle of the square")
    v:focus({ 0.5, 0, 0 })
    local hit = v:pick(32, 24)
    t.ok(hit and hit.point and math.abs(hit.point[1] - 0.5) < 0.1, "the centre now looks at x = 0.5")
    t.ok(changed(before, v:image()) > 0, "the picture moved")
    v:focus({ 0, 0, 0 })
    t.eq(changed(before, v:image()), 0, "focus back restores it")
    t.raises(function() v:focus({ 0 / 0, 0, 0 }) end, "cadaclysm_view_focus")
    v:close()
  end)

  -- ---- view ABI 1.22: snapping ---------------------------------------------------------------

  t.test("set_snap hands the library the kinds' bits and refuses an unknown name before it; snap, last_snap, clear_snap and set_work_plane reach it", function()
    local state = {}
    local f = fake(state)
    local seen, answers = {}, {}
    local function draws()
      local n = 0
      for _, c in ipairs(state.calls) do if c == "draw" then n = n + 1 end end
      return n
    end
    f.C.cadaclysm_view_set_snap = function(_, s)
      seen[#seen + 1] = ("settings %d %d %g %d"):format(s.size, s.kinds, s.aperture_px, s.marker)
      return true
    end
    -- A call that succeeds clears the last error, as the real library's do.
    f.C.cadaclysm_view_request_snap_in = function(_, vp, x, y) state.error = "" seen[#seen + 1] = ("request %d %d %d"):format(vp, x, y) end
    f.C.cadaclysm_view_snap_result = function(_, out)
      local a = table.remove(answers, 1)
      if a == nil or a == "none" then state.error = "cadaclysm_view_snap_result: no snap result" return false end
      state.error = ""
      out.kind, out.item, out.node, out.face, out.edge, out.clicks = a[1], a[2] or 0, 0, 4, a[3], a[4] or 0
      out.point[0], out.point[1], out.point[2] = 1, 2, 3
      out.radius, out.distance_px = 0.5, 2.5
      return true
    end
    f.C.cadaclysm_view_clear_snap = function() state.error = "" seen[#seen + 1] = "clear" end
    f.C.cadaclysm_view_set_work_plane = function(_, o, x, n, step)
      seen[#seen + 1] = ("plane %g %g %g / %g %g %g / %g %g %g / %g"):format(o[0], o[1], o[2], x[0], x[1], x[2], n[0], n[1], n[2], step)
      return true
    end
    f.C.cadaclysm_view_clear_work_plane = function() seen[#seen + 1] = "no plane" return true end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })

    v:set_snap()
    v:set_snap({ "vertex", "edge" }, { aperture_px = 6, marker = false })
    v:set_snap("face")
    v:set_snap(false)
    t.eq(table.concat(seen, "; "), "settings 16 1279 0 1; settings 16 17 6 0; settings 16 32 0 1; settings 16 0 0 1")
    local before = #seen
    local e = t.raises(function() v:set_snap({ "vertex", "corner" }) end, "snap kind")
    t.ok(is_view_error(e))
    t.eq(tostring(e), 'snap kind "corner": one of vertex, midpoint, centre, quadrant, edge, face, grid, plane, end, intersection, point, alignment')
    t.eq(#seen, before, "refused before the library")

    answers = { "none", "none", { 1, 3, 7 } }
    local s = v:snap(10, 20)
    t.ok(s and s.kind == "vertex" and s.item == 3 and s.face == 4 and s.edge == 7 and s.clicks == 0, "the answer was not read")
    t.ok(s.point[1] == 1 and s.point[2] == 2 and s.point[3] == 3 and s.radius == 0.5 and s.distance_px == 2.5, "its point, radius, distance")
    t.eq(seen[#seen], "request 0 10 20")
    t.eq(draws(), 4, "drawn first (never drawn), then once a wait")
    answers = { { 32, 3, 0xFFFFFFFF } }
    t.eq(v:snap(1, 1, 2).edge, nil, "a face snap has no edge")
    t.eq(seen[#seen], "request 2 1 1")
    answers = { { 0, 0, 0xFFFFFFFF } }
    t.eq(v:snap(0, 0), nil, "kind 0: nothing snapped")

    local calls, asked = draws(), #seen
    answers = { "none", { 2, 5, 1, 1 }, { 0, 0, 0xFFFFFFFF } }
    t.eq(v:last_snap(), nil, "nothing landed yet")
    local m = v:last_snap()
    t.ok(m and m.kind == "midpoint" and m.item == 5 and m.edge == 1 and m.clicks == 1, "a landed click's snap")
    t.eq(v:last_snap(), false, "a snap that found nothing")
    t.eq(v:last_snap(), nil, "each answer is read once")
    t.eq(draws(), calls, "last_snap never draws")
    t.eq(#seen, asked, "last_snap never asks")

    f.C.cadaclysm_view_snap_result = function() state.error = "cadaclysm_view_snap_result: the device was lost" return false end
    e = t.raises(function() v:snap(1, 1) end, "device was lost")
    t.eq(tostring(e), "cadaclysm_view_snap_result: the device was lost", "the library's own reason, bare, at once")
    t.raises(function() v:last_snap() end, "device was lost")
    state.error = ""

    v:clear_snap()
    v:set_work_plane({ 1, 2, 3 }, { 1, 0, 0 }, { 0, 0, 1 }, 0.5)
    v:set_work_plane({ 0, 0, 0 })
    v:set_work_plane(nil)
    t.eq(table.concat(seen, "; ", #seen - 3), "clear; plane 1 2 3 / 1 0 0 / 0 0 1 / 0.5; plane 0 0 0 / 1 0 0 / 0 0 1 / 0; no plane")
    t.raises(function() v:set_work_plane({ 1, 2 }) end, "set_work_plane origin: 3 numbers, not 2")
    v:close()
    view._reset()
  end)

  -- The square with its four edges, framed from the top. Not zoomed out: the test aims a few
  -- pixels inside a corner.
  local SQUARE_EDGES = { -1, -1, 0, 1, -1, 0, 1, -1, 0, 1, 1, 0, 1, 1, 0, -1, 1, 0, -1, 1, 0, -1, -1, 0 }
  local function edged_square()
    local v = offscreen(64, 48)
    if not v then return nil end
    v:set_layer("grid", false)
    local item = v:show_mesh({ positions = SQUARE.positions, indices = SQUARE.indices, rgb = { 1, 0, 0 }, edges = SQUARE_EDGES })
    v:standard("top")
    v:frame()
    return v, item
  end

  t.test("a snap on the real library finds the square's corner", function()
    local v, item = edged_square()
    if not v then return end
    v:set_snap()
    local img = v:image()
    -- The topmost pixel that is not the background, the leftmost of its row: the top left corner.
    local r0, g0, b0 = pixel(img, 0, 0)
    local cx, cy
    for y = 0, img.height - 1 do
      for x = 0, img.width - 1 do
        local r, g, b = pixel(img, x, y)
        if r ~= r0 or g ~= g0 or b ~= b0 then cx, cy = x, y break end
      end
      if cx then break end
    end
    t.ok(cx, "the square drew nothing")
    local s = v:snap(cx + 3, cy + 3)
    t.ok(s and s.kind == "vertex" and s.item == item.id, "a snap inside the corner: " .. tostring(s and s.kind))
    t.ok(math.abs(s.point[1] + 1) < 1e-6 and math.abs(s.point[2] - 1) < 1e-6 and math.abs(s.point[3]) < 1e-6,
      ("the corner (-1, 1, 0), in the shown coordinates: %g %g %g"):format(s.point[1], s.point[2], s.point[3]))
    t.ok(s.edge ~= nil and s.clicks == 0, "a vertex lies on an edge; snap's own answer is clicks 0")
    v:clear_snap()
    v:close()
  end)

  t.test("snapping is off until set_snap on the real library; false switches it off; an unknown kind is refused", function()
    local v = edged_square()
    if not v then return end
    t.eq(v:snap(32, 24), nil, "a view starts with snapping off")
    v:set_snap("face")
    local s = v:snap(32, 24)
    t.ok(s and s.kind == "face", "a face snap at the centre")
    v:set_snap(false)
    t.eq(v:snap(32, 24), nil, "false switches snapping off")
    local e = t.raises(function() v:set_snap({ "vertex", "corner" }) end, "snap kind")
    t.ok(tostring(e):find('snap kind "corner": one of vertex, midpoint, centre, quadrant, edge, face, grid, plane, end, intersection, point, alignment', 1, true), tostring(e))
    v:close()
  end)

  -- ---- the machining view and the timeline (1.7) ---------------------------------------------

  -- A fake that answers the fourteen machining and timeline calls and notes what it was handed.
  -- `state`: machining_id (default 7), ok (default true), error, status_lines (default one line).
  local function machining_fake(state)
    local lib = fake(state)
    local C = lib.C
    local seen = { calls = {}, shows = 0, asked = 0, heights_capacity = nil }
    state.seen = seen
    local function ok_(name, f)
      C[name] = function(...)
        seen.calls[#seen.calls + 1] = name
        if f then f(...) end
        return state.ok ~= false
      end
    end
    C.cadaclysm_view_show_machining = function(_, m)
      seen.shows = seen.shows + 1
      seen.size, seen.program_count = m.size, m.program_count
      seen.programs = {}
      for k = 0, tonumber(m.program_count) - 1 do
        local p = m.programs[k]
        seen.programs[k + 1] = { p.size, p.tool_number, p.tool_shape, p.tool_diameter, p.tool_flute_length,
          p.tool_angle, p.tool_corner_radius, ffi.string(p.gcode) }
      end
      seen.stock = { m.stock_min[0], m.stock_min[1], m.stock_min[2], m.stock_max[0], m.stock_max[1], m.stock_max[2] }
      seen.part = { tonumber(m.part_vertex_count), tonumber(m.part_index_count) }
      seen.cell, seen.tolerance, seen.skin, seen.skin_set, seen.rapid_rate = m.cell, m.tolerance, m.skin, m.skin_set, m.rapid_rate
      if state.machining_id == 0 then return 0 end
      return state.machining_id or 7
    end
    ok_("cadaclysm_view_machining_seek", function(_, id, to) seen.seek = { id, to } end)
    ok_("cadaclysm_view_machining_colour_by", function(_, id, mode) seen.colour_by = { id, mode } end)
    ok_("cadaclysm_view_machining_overlays", function(_, id, path, tool) seen.overlays = { id, path, tool } end)
    ok_("cadaclysm_view_machining_info", function(_, id, out)
      seen.info_size = out.size
      out.moves, out.move, out.nx, out.ny, out.cell = 9, 3, 4, 2, 0.5
      out.min[0], out.min[1], out.cycle_time = -1, -2, 12.5
    end)
    ok_("cadaclysm_view_machining_heights", function(_, id, z, capacity)
      seen.heights_capacity = tonumber(capacity)
      for k = 0, tonumber(capacity) - 1 do z[k] = k end
    end)
    ok_("cadaclysm_view_timeline_play", function(_, speed) seen.play = speed end)
    ok_("cadaclysm_view_timeline_pause")
    ok_("cadaclysm_view_timeline_seek", function(_, s) seen.seek_time = s end)
    ok_("cadaclysm_view_timeline_set_loop", function(_, on) seen.loop = on end)
    ok_("cadaclysm_view_remove")
    ok_("cadaclysm_view_set_colour", function(_, id, c) seen.colour = { id, c[0], c[1], c[2] } end)
    C.cadaclysm_view_timeline_time = function() return 1.5 end
    C.cadaclysm_view_timeline_duration = function() return 12.5 end
    C.cadaclysm_view_timeline_playing = function() return true end
    C.cadaclysm_view_timeline_status = function(_, buf, capacity)
      local lines = state.status_lines or { "move 3 of 9 \xC2\xB7 T1 flat 6 mm" }
      seen.asked = seen.asked + 1
      local line = lines[math.min(seen.asked, #lines)]
      capacity = tonumber(capacity)
      if buf ~= nil and capacity > 0 then
        local room = math.min(#line, capacity - 1)
        ffi.copy(buf, line, room)
        buf[room] = 0
      end
      return #line
    end
    return lib
  end

  local function machining_view(state)
    local lib = machining_fake(state or {})
    view.use(lib)
    local v = view.View.new({ width = 8, height = 8 })
    return v, lib
  end

  local FLAT = { number = 1, shape = "flat", diameter = 6, flute_length = 20 }
  local VBIT = { number = 3, shape = "vbit", diameter = 6, angle = math.pi / 3 }
  local BOX = { { -1, -2, 0 }, { 1, 2, 3 } }

  t.test("show_machining hands the library the programs, the stock, the part and the options (F1)", function()
    local state = {}
    local v = machining_view(state)
    local m = v:show_machining({ { FLAT, "G0 X0\n" }, { VBIT, "G0 X1\n" } }, BOX,
      { positions = { 0, 0, 0, 1, 0, 0, 0, 1, 0 }, indices = { 0, 1, 2 } }, { cell = 0.25, skin = 0 })
    local s = state.seen
    t.eq(s.program_count, 2)
    t.eq(s.size, 128)
    local want = { { 56, 1, 0, 6, 20, 0, 0, "G0 X0\n" }, { 56, 3, 3, 6, 0, math.pi / 3, 0, "G0 X1\n" } }
    for k = 1, 2 do for f = 1, 8 do t.eq(s.programs[k][f], want[k][f], ("program %d field %d"):format(k, f)) end end
    for k, x in ipairs({ -1, -2, 0, 1, 2, 3 }) do t.eq(s.stock[k], x) end
    t.eq(s.part[1], 3); t.eq(s.part[2], 3)
    t.eq(s.cell, 0.25); t.eq(s.tolerance, 0); t.eq(s.skin_set, 1); t.eq(s.skin, 0); t.eq(s.rapid_rate, 0)
    t.eq(m.id, 7)
    t.eq(v._items[7], m, "the view's item table holds the Machining")
    t.eq(getmetatable(m), view.Machining)
    m:remove()
    t.eq(v._items[7], nil)
    v:close()
  end)

  t.test("show_machining with no part and no options leaves every default to the library (F2)", function()
    local state = {}
    local v = machining_view(state)
    v:show_machining({ { FLAT, "G0 X0\n" } }, BOX)
    local s = state.seen
    t.eq(s.skin_set, 0); t.eq(s.part[1], 0); t.eq(s.part[2], 0)
    t.eq(s.cell, 0); t.eq(s.tolerance, 0); t.eq(s.rapid_rate, 0)
    v:close()
  end)

  t.test("show_machining and colour_by refuse what Python refuses, before the library (F3)", function()
    local state = {}
    local v = machining_view(state)
    local function bad(what, fn, message)
      local err = t.raises(fn, message)
      t.ok(is_view_error(err), what .. ": not a ViewError: " .. tostring(err))
    end
    local function show(tool, part, options, gcode, box)
      return function() v:show_machining({ { tool, gcode or "G0" } }, box or BOX, part, options) end
    end
    bad("missing fields", show({ number = 1, shape = "flat" }), "tool needs number, shape and diameter")
    bad("negative", show({ number = -1, shape = "flat", diameter = 6 }), "tool number %-1 is negative")
    bad("fractional", show({ number = 1.5, shape = "flat", diameter = 6 }), "whole number")
    bad("shape", show({ number = 1, shape = "spade", diameter = 6 }), "shape 'spade': one of flat, ball, drill, vbit, bullnose")
    bad("shape _list", show({ number = 1, shape = "_list", diameter = 6 }), "one of flat, ball")
    bad("nan diameter", show({ number = 1, shape = "flat", diameter = 0 / 0 }), "finite")
    bad("positions", show(FLAT, { positions = { 0, 0, 0, 1 }, indices = {} }), "part positions: 4 numbers is not a whole number of x y z triples")
    bad("indices", show(FLAT, { positions = { 0, 0, 0 }, indices = { 0, 0 } }), "part indices: 2 is not a whole number of triangles")
    bad("negative index", show(FLAT, { positions = { 0, 0, 0 }, indices = { 0, 0, -1 } }), "part indices must not be negative")
    bad("fractional index", show(FLAT, { positions = { 0, 0, 0 }, indices = { 0, 0, 0.5 } }), "part indices must be whole numbers")
    bad("past", show(FLAT, { positions = { 0, 0, 0, 1, 0, 0, 0, 1, 0 }, indices = { 0, 1, 3 } }), "part indices: 3 is past the last of 3 vertices")
    bad("nan position", show(FLAT, { positions = { 0, 0, 0 / 0 }, indices = {} }), "finite")
    bad("nan cell", show(FLAT, nil, { cell = 0 / 0 }), "finite")
    bad("nan stock", show(FLAT, nil, nil, "G0", { { 0, 0, 0 / 0 }, { 1, 1, 1 } }), "finite")
    bad("stock", show(FLAT, nil, nil, "G0", { { 0, 0 }, { 1, 1, 1 } }), "three numbers")
    t.eq(state.seen.shows, 0, "the library was never asked")
    local m = v:show_machining({ { FLAT, "G0" } }, BOX)
    bad("mode", function() m:set_colour_by("rainbow") end, "mode 'rainbow': one of height, tool, deviation")
    bad("mode _list", function() m:set_colour_by("_list") end, "one of height, tool, deviation")
    bad("seek_move negative", function() m:seek_move(-1) end, "seek_move")
    bad("seek_move fractional", function() m:seek_move(1.5) end, "seek_move")
    bad("seek nan", function() v:seek(0 / 0) end, "finite")
    bad("play inf", function() v:play(math.huge) end, "finite")
    v:close()
    bad("closed", function() m:set_colour_by("tool") end, "the view is closed")
  end)

  t.test("the transport and the machining's own calls reach the library as typed (F4)", function()
    local state = {}
    local v = machining_view(state)
    local s = state.seen
    local m = v:show_machining({ { FLAT, "G0" } }, BOX)
    v:play(4); t.eq(s.play, 4)
    v:play(); t.eq(s.play, 1)
    v:pause(); t.eq(s.calls[#s.calls], "cadaclysm_view_timeline_pause")
    v:seek(2.0); t.eq(s.seek_time, 2.0)
    v:set_loop(); t.eq(s.loop, true)
    v:set_loop(false); t.eq(s.loop, false)
    m:seek_move(3); t.eq(s.seek[1], 7); t.eq(s.seek[2], 3)
    m:set_colour_by("tool"); t.eq(s.colour_by[2], 1)
    m:set_colour_by("height"); t.eq(s.colour_by[2], 0)
    m:set_colour_by("deviation"); t.eq(s.colour_by[2], 2)
    m:set_overlays(false); t.eq(s.overlays[1], 7); t.eq(s.overlays[2], false); t.eq(s.overlays[3], true)
    m:set_overlays(); t.eq(s.overlays[2], true); t.eq(s.overlays[3], true)
    t.eq(v:time(), 1.5); t.eq(v:duration(), 12.5); t.eq(v:playing(), true)
    local lines = v:status()
    t.eq(#lines, 1); t.eq(lines[1], "move 3 of 9 \xC2\xB7 T1 flat 6 mm")
    local info = m:info()
    t.eq(s.info_size, ffi.sizeof("CadaclysmViewMachiningInfo"))
    t.eq(info.moves, 9); t.eq(info.move, 3); t.eq(info.nx, 4); t.eq(info.ny, 2); t.eq(info.cell, 0.5)
    t.eq(info.min[1], -1); t.eq(info.min[2], -2); t.eq(info.cycle_time, 12.5)
    local z = m:heights()
    t.eq(s.heights_capacity, 8); t.eq(#z, 8); t.eq(z[1 * 4 + 0 + 1], 4)
    -- Item members still work on a Machining
    m:set_colour({ 1, 0, 0 }); t.eq(s.colour[1], 7); t.eq(s.colour[2], 1)
    m:remove()
    v:close()
  end)

  t.test("status asks again when the line grew, and is empty with no tracks (F5)", function()
    local state = { status_lines = { "move 9 of 9", "move 10 of 10 \xC2\xB7 longer" } }
    local v = machining_view(state)
    local lines = v:status()
    t.eq(#lines, 1); t.eq(lines[1], "move 10 of 10 \xC2\xB7 longer")
    t.eq(state.seen.asked, 3)
    v:close()
    local empty = {}
    empty.status_lines = { "" }
    local w = machining_view(empty)
    t.eq(#w:status(), 0)
    w:close()
    local emptied = { status_lines = { "move 9 of 9", "" } }   -- the line emptied between the two calls
    local e = machining_view(emptied)
    t.eq(#e:status(), 0); t.eq(emptied.seen.asked, 2)
    e:close()
  end)

  t.test("a library refusal is the library's words (F6)", function()
    local state = { machining_id = 0, error = "cadaclysm_view_show_machining: a machining needs at least one program (program_count is 0)" }
    local v = machining_view(state)
    local err = t.raises(function() v:show_machining({ { FLAT, "G0" } }, BOX) end, "a machining needs at least one program %(program_count is 0%)")
    t.eq(err.message, state.error)
    v:close()
    local state2 = {}
    local w = machining_view(state2)
    local m = w:show_machining({ { FLAT, "G0" } }, BOX)
    state2.ok, state2.error = false, "cadaclysm_view_machining_seek: no machining 9 is shown"
    local err2 = t.raises(function() m:seek_move(3) end, "no machining 9 is shown")
    t.eq(err2.message, state2.error)
    w:close()
  end)

  -- web/test/machining-selftest.js's rule, as Python's _compare_at_walls: failed, excused, walls.
  local function compare_at_walls(gpu, oracle, nx, ny)   -- gpu: 1-based table; oracle: 0-based float*
    local failed, excused, walls = 0, 0, 0
    for j = 0, ny - 1 do
      for i = 0, nx - 1 do
        local lo, hi = math.huge, -math.huge
        for b = math.max(0, j - 1), math.min(ny - 1, j + 1) do
          for a = math.max(0, i - 1), math.min(nx - 1, i + 1) do
            local o = oracle[b * nx + a]
            if o < lo then lo = o end
            if o > hi then hi = o end
          end
        end
        local wall = hi - lo > 0.5
        if wall then walls = walls + 1 end
        local g = gpu[j * nx + i + 1]
        if math.abs(g - oracle[j * nx + i]) > 2e-3 then
          local near = false
          if wall then
            for b = math.max(0, j - 1), math.min(ny - 1, j + 1) do
              for a = math.max(0, i - 1), math.min(nx - 1, i + 1) do
                if math.abs(oracle[b * nx + a] - g) <= 2e-3 then near = true end
              end
            end
          end
          if near then excused = excused + 1 else failed = failed + 1 end
        end
      end
    end
    return failed, excused, walls
  end

  local function read_all(path)
    local f = assert(io.open(path, "rb"))
    local data = f:read("*a")
    f:close()
    return data
  end

  -- The plate job of web/test/fixtures/machining-plate/job.json: programs program-0.gcode (T1 flat 6 mm,
  -- flute 20) and program-1.gcode (T2 drill 6 mm, flute 30), stock (-42, -27, 0)-(42, 27, 14), cell 0.5,
  -- rapid_rate 5000. Nil in an SDK checkout without the fixture (a case then says "skip").
  local function plate()
    local first = t.fixture("web/test/fixtures/machining-plate/program-0.gcode")
    if first == nil then
      print("  skip: no machining-plate fixture")
      return nil
    end
    local dir = first:match("^(.*)/[^/]+$")
    return {
      dir = dir,
      programs = {
        { { number = 1, shape = "flat", diameter = 6, flute_length = 20 }, read_all(first) },
        { { number = 2, shape = "drill", diameter = 6, flute_length = 30 }, read_all(dir .. "/program-1.gcode") },
      },
      box = { { -42, -27, 0 }, { 42, 27, 14 } },
      options = { cell = 0.5, rapid_rate = 5000 },
    }
  end

  t.test("the plate plays to the fixture's heights offscreen (F7, real library)", function()
    local job = plate()
    if not job then return end
    local v = offscreen(64, 48)
    if not v then return end
    local m = v:show_machining(job.programs, job.box, nil, job.options)
    t.ok(math.abs(v:duration() - 893.247024) < 1e-3, "duration " .. v:duration())
    local info = m:info()
    t.ok(info.moves > 0)
    m:seek_move(info.moves)
    local gpu = m:heights()
    local data = read_all(job.dir .. "/heights.bin")
    local header = ffi.cast("const uint32_t *", data)
    local nx, ny = tonumber(header[2]), tonumber(header[3])
    t.eq(info.nx, nx); t.eq(info.ny, ny); t.eq(#gpu, nx * ny)
    local oracle = ffi.cast("const float *", ffi.cast("const char *", data) + 28)
    local failed, excused, walls = compare_at_walls(gpu, oracle, nx, ny)
    t.ok(failed == 0 and excused <= math.max(4, math.floor(walls / 100)),
      ("failed %d, excused %d, walls %d"):format(failed, excused, walls))
    v:draw()
    t.ok(v:status()[1]:find("^move " .. info.moves .. " of " .. info.moves) ~= nil, v:status()[1])
    m:remove()
    v:close()
  end)

  t.test("every transport and machining call runs on the real library (F7b)", function()
    local job = plate()
    if not job then return end
    local v = offscreen(64, 48)
    if not v then return end
    local m = v:show_machining(job.programs, job.box, nil, job.options)
    local duration = v:duration()
    t.eq(v:playing(), false)
    v:play(2); t.eq(v:playing(), true)
    v:pause(); t.eq(v:playing(), false)
    v:seek(10); v:draw(); t.ok(math.abs(v:time() - 10) < 1e-6, "time " .. v:time())
    v:seek(duration + 100); v:draw(); t.ok(math.abs(v:time() - duration) < 1e-6, "clamped " .. v:time())
    v:set_loop(); v:set_loop(false)
    t.eq(#v:status() > 0, true)
    m:set_colour_by("tool"); m:set_colour_by("height")
    local err = t.raises(function() m:set_colour_by("deviation") end, "cadaclysm_view_machining_colour_by")
    t.ok(is_view_error(err), "deviation needs a part")
    m:set_overlays(false, false); m:set_overlays()
    v:draw()
    m:remove()
    local part = { positions = { -42, -27, 14, 42, -27, 14, 0, 27, 14 }, indices = { 0, 1, 2 } }
    local with_part = v:show_machining(job.programs, job.box, part, job.options)
    with_part:set_colour_by("deviation")
    v:draw()
    with_part:remove()
    v:close()
  end)

  -- ---- input events (view ABI 1.26): next_event, events, close_window, run(on_event) ----

  -- The header's numbers, written out here: never read back from the wrapper's own tables.
  local KIND = { pointer_down = 1, pointer_move = 2, pointer_up = 3, wheel = 4, key_down = 5, key_up = 6,
    resize = 7, pick = 8, snap = 9, close = 10, timeline = 11 }
  local MOD = { shift = 1, ctrl = 2, alt = 4, meta = 8 }

  -- The fake library's event queue: `state.events` holds raw events as field values (the
  -- header's numbers), oldest first; close queues a CLOSE carrying a camera, as the library does.
  local function with_events(state, f)
    state.events, state.sizes = state.events or {}, {}
    f.C.cadaclysm_view_next_event = function(_, out)
      state.calls[#state.calls + 1] = "next_event"
      state.sizes[#state.sizes + 1] = out.size
      local e = table.remove(state.events, 1)
      if not e then state.error = "cadaclysm_view_next_event: no event" return false end
      out.pick_viewport_label = -1   -- no label hit, unless the event says so
      for k, x in pairs(e) do
        if k == "key" then
          ffi.copy(out.key, x)
        elseif k == "pick" or k == "snap" or k == "camera" then
          for field, value in pairs(x) do
            if type(value) == "table" then
              for i, n in ipairs(value) do out[k][field][i - 1] = n end
            else
              out[k][field] = value
            end
          end
        else
          out[k] = x
        end
      end
      state.error = ""
      return true
    end
    f.C.cadaclysm_view_close = function()
      state.calls[#state.calls + 1] = "close"
      state.events[#state.events + 1] = { kind = KIND.close, camera = { eye = { 1, 2, 3 }, up = { 0, 0, 1 } } }
      return true
    end
    return f
  end

  local function seen_call(state, name)
    for _, c in ipairs(state.calls) do if c == name then return true end end
    return false
  end

  t.test("CadaclysmViewInputEvent is the header 1.36 layout, 440 bytes; the kinds and modifier bits are the header's", function()
    t.eq(ffi.sizeof("CadaclysmViewInputEvent"), 440)
    t.eq(ffi.offsetof("CadaclysmViewInputEvent", "pick_has_t"), 424)
    t.eq(ffi.offsetof("CadaclysmViewInputEvent", "pad2"), 428)
    t.eq(ffi.offsetof("CadaclysmViewInputEvent", "pick_t"), 432)
    t.eq(ffi.sizeof("CadaclysmViewEventPick"), 40)
    t.eq(ffi.sizeof("CadaclysmViewEventSnap"), 88)
    local at = {}
    for _, f in ipairs({ "size", "kind", "time_ms", "x", "y", "wheel_y", "button", "modifiers", "pointer", "pointer_id",
      "width", "height", "repeat", "dropped", "pad0", "key", "pick", "snap", "camera", "pick_viewport_label",
      "pick_segment", "pick_distance_px", "snap_label", "snap_locked", "snap_locked_angle", "snap_guide_count", "pad1",
      "snap_guides" }) do
      at[#at + 1] = ffi.offsetof("CadaclysmViewInputEvent", f)
    end
    t.eq(table.concat(at, ","), "0,4,8,16,20,24,28,32,36,40,44,48,52,56,60,64,96,136,224,268,272,276,280,312,316,320,324,328")
    local n = 0
    for code, name in pairs(view._INPUT_EVENTS) do
      n = n + 1
      t.eq(KIND[name], code, "the wrapper's kind " .. name)
    end
    t.eq(n, 11, "eleven kinds")
    n = 0
    for name, b in pairs(view._MODS) do
      n = n + 1
      t.eq(MOD[name], b, "the wrapper's modifier " .. name)
    end
    t.eq(n, 4, "four modifiers")
    local path = t.fixture("crates/cadaclysm-view-capi/include/cadaclysm_view.h")
    if not path then return end   -- an SDK checkout: no header beside the wrapper
    local f = assert(io.open(path, "rb"))
    local header = f:read("*a")
    f:close()
    for name, code in pairs(KIND) do
      t.ok(header:find("#define CADACLYSM_VIEW_INPUT_EVENT_" .. name:upper() .. " " .. code .. "%s"), "the header's " .. name)
    end
    for name, b in pairs(MOD) do
      t.ok(header:find("#define CADACLYSM_VIEW_MOD_" .. name:upper() .. " " .. b .. "%s"), "the header's " .. name)
    end
  end)

  t.test("a pick carries viewport_label from pick and the event; a raw -1 is nil", function()
    local state = {}
    local f = with_events(state, fake(state))
    local answers = { { 0, 2 }, { 5, -1 }, { 0, -1 }, { 6 } }
    f.C.cadaclysm_view_pick_result = function(_, out)
      local a = table.remove(answers, 1)
      out.item = a[1]
      if a[2] then out.viewport_label = a[2] end   -- { 6 }: the field left as the buffer had it
      return true
    end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    local label = v:pick(1, 1)
    t.ok(label and label.item == 0 and label.viewport_label == 2, "a label hit is a pick with item 0")
    local hit = v:pick(1, 1)
    t.ok(hit.item == 5 and hit.viewport_label == nil, "an item hit has no label")
    t.eq(v:pick(1, 1), nil, "nothing hit: nil")
    t.eq(view.View._new_pick().viewport_label, -1, "a fresh pick buffer says no label hit")
    local bare = v:pick(1, 1)
    t.ok(bare and bare.item == 6 and bare.viewport_label == nil, "a library that leaves the field alone gives no label")
    local queued = f.C.cadaclysm_view_next_event
    f.C.cadaclysm_view_next_event = function(_, out)
      state.seen = out.pick_viewport_label   -- what the wrapper's own buffer holds before the library writes
      out.kind = KIND.pick
      f.C.cadaclysm_view_next_event = queued   -- once
      return true
    end
    v:next_event()
    t.eq(state.seen, -1, "the event buffer starts at no label hit")
    state.events = {
      { kind = KIND.pick, pick_viewport_label = 3 },
      { kind = KIND.pick, pick = { item = 4 } },
      { kind = KIND.pick },
    }
    local got = {}
    for e in v:events() do got[#got + 1] = e end
    t.ok(got[1].pick and got[1].pick.item == 0 and got[1].pick.viewport_label == 3, "the event's label")
    t.ok(got[2].pick and got[2].pick.item == 4 and got[2].pick.viewport_label == nil, "an item, no label")
    t.eq(got[3].pick, nil, "no hit at all")
    v:close()
  end)

  t.test("next_event turns each kind into a table by the header's numbers; nil once none is left", function()
    local state = {}
    local f = with_events(state, fake(state))
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    state.events = {
      { kind = KIND.pointer_down, x = 10, y = 20, button = 2, modifiers = MOD.shift + MOD.alt, time_ms = 5 },
      { kind = KIND.pointer_move, x = 11, y = 21, pointer = 1, pointer_id = 3 },
      { kind = KIND.wheel, x = 1, y = 2, wheel_y = -100, modifiers = MOD.ctrl },
      { kind = KIND.key_down, key = "KeyR", ["repeat"] = 1, modifiers = MOD.meta, dropped = 4 },
      { kind = KIND.key_up, key = "KeyR" },
      { kind = KIND.resize, width = 640, height = 480 },
      { kind = KIND.pick, pick = { item = 3, node = 1, face = 2, clicks = 2, has_point = 1, point = { 1, 2, 3 } } },
      { kind = KIND.pick },
      { kind = KIND.snap, snap = { kind = 1, item = 3, edge = 4, clicks = 1 } },
      { kind = KIND.pointer_up, pointer = 2 },
    }
    local got, types = {}, {}
    for e in v:events() do got[#got + 1] = e; types[#types + 1] = e.type end
    t.eq(table.concat(types, ","), "pointer_down,pointer_move,wheel,key_down,key_up,resize,pick,pick,snap,pointer_up")
    local d = got[1]
    t.ok(d.x == 10 and d.y == 20 and d.button == 2 and d.pointer == "mouse" and d.time_ms == 5 and d.dropped == 0,
      "the press's fields")
    t.ok(d.shift and not d.ctrl and d.alt and not d.meta, "SHIFT 1, ALT 4")
    t.ok(got[2].pointer == "touch" and got[2].pointer_id == 3, "a touch, id 3")
    t.ok(got[3].wheel_y == -100 and got[3].ctrl and not got[3].shift and got[3].x == 1, "CTRL 2 on the wheel")
    t.ok(got[4].key == "KeyR" and got[4].key_down and got[4]["repeat"] and got[4].meta and got[4].dropped == 4, "META 8")
    t.ok(got[5].key == "KeyR" and got[5].key_down == false and got[5]["repeat"] == false, "the key up")
    t.ok(got[6].width == 640 and got[6].height == 480, "the resize")
    local p = got[7].pick
    t.ok(p and p.item == 3 and p.node == 1 and p.face == 2 and p.clicks == 2 and p.overlay == false, "the pick")
    t.ok(p.point and p.point[1] == 1 and p.point[2] == 2 and p.point[3] == 3, "the pick's point")
    t.eq(got[8].pick, nil, "a click on nothing")
    t.ok(got[9].snap and got[9].snap.kind == "vertex" and got[9].snap.edge == 4 and got[9].snap.clicks == 1, "the snap")
    t.eq(got[10].pointer, "pen")
    t.eq(v:next_event(), nil, "none left")
    for _, size in ipairs(state.sizes) do t.eq(size, 440, "the 1.36 struct's size") end
    -- A failure other than "no event" is the library's words.
    state.error = nil
    f.C.cadaclysm_view_next_event = function()
      state.error = "cadaclysm_view_next_event: CadaclysmViewInputEvent.size is 8; this library needs at least 272"
      return false
    end
    local err = t.raises(function() v:next_event() end, "needs at least 272")
    t.ok(is_view_error(err), "a ViewError")
    v:close()
    t.raises(function() v:next_event() end, "the view is closed")
    view._reset()
  end)

  t.test("close_window closes as the close button does; the close event is read after it", function()
    local state = {}
    view.use(with_events(state, fake(state)))
    local v = view.View.new({ width = 8, height = 8 })
    v:close_window()
    t.ok(v:closed(), "closed")
    t.ok(seen_call(state, "close"), "cadaclysm_view_close")
    v:close_window()
    local n = 0
    for _, c in ipairs(state.calls) do if c == "close" then n = n + 1 end end
    t.eq(n, 1, "a closed window is not closed again")
    local e = v:next_event()
    t.ok(e and e.type == "close" and e.camera.eye[3] == 3, "the close event, read on a closed window")
    view._reset()
  end)

  t.test("run(on_event) hands every event over; false closes the window and ends the run", function()
    local state = {}
    local f = with_events(state, fake(state))
    f.C.cadaclysm_view_pick_result = function() state.error = "cadaclysm_view_pick_result: no pick result" return false end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    state.events = {
      { kind = KIND.key_down, key = "KeyR" },
      { kind = KIND.pick, pick = { item = 3, node = 1, face = 2, clicks = 1 } },
      { kind = KIND.key_down, key = "KeyQ" },
      { kind = KIND.key_up, key = "KeyQ" },
    }
    local seen = {}
    local cam = v:run(function(e)
      seen[#seen + 1] = e.type .. ":" .. (e.key or "")
      if e.key == "KeyR" then
        v:draw()   -- the callback may call the view
        return nil
      end
      return e.key ~= "KeyQ"
    end)
    t.eq(table.concat(seen, ","), "key_down:KeyR,pick:,key_down:KeyQ", "false stops: the key up after it is not handed over")
    t.ok(seen_call(state, "close") and v:closed(), "the window closed")
    t.ok(cam.eye[1] == 1 and cam.eye[2] == 2 and cam.eye[3] == 3, "the camera the close event carried")
    t.ok(cam.pick and cam.pick.item == 3, "the last pick event's, none being left for pick_result")
    t.eq(state.waits[1], 16, "pumped 16 ms at a time")
    t.raises(function() v:run(42) end, "a function")
    view._reset()
  end)

  t.test("run(on_event) ends on the window's own close, handing the close event over last", function()
    local state = {}
    local f = with_events(state, fake(state))
    local pumps = 0
    f.C.cadaclysm_view_pump = function()
      pumps = pumps + 1
      if pumps == 2 then
        state.events[#state.events + 1] = { kind = KIND.close, camera = { eye = { 0, -5, 0 }, up = { 0, 0, 1 } } }
        return 2
      end
      return 1
    end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    state.events = { { kind = KIND.resize, width = 5, height = 6 } }
    local seen = {}
    local cam = v:run(function(e) seen[#seen + 1] = e.type end)
    t.eq(table.concat(seen, ","), "resize,close")
    t.ok(cam.eye[2] == -5 and math.abs(cam.azimuth + math.pi / 2) < 1e-9, "the close event's camera")
    t.ok(cam.pick and cam.pick.item == 7, "pick_result's answer, taken as the blocking run takes it")
    t.ok(v:closed() and not seen_call(state, "close"), "closed by itself: never closed by the wrapper")
    view._reset()
  end)

  t.test("an offscreen view queues no event and has no window to close (real library)", function()
    local v = offscreen(32, 24)
    if not v then return end
    t.eq(v:next_event(), nil, "an offscreen view queues nothing")
    t.raises(function() v:close_window() end, "only a view with a window of its own is closed")
    v:close()
  end)

  -- CADACLYSM_VIEW_TEST_QUEUE_INPUT in the process's own environment (the library reads it when
  -- a view is made); nil removes it.
  local function set_queue_input(value)
    if ffi.os == "Windows" then
      pcall(ffi.cdef, "int SetEnvironmentVariableA(const char *name, const char *value);")
      ffi.C.SetEnvironmentVariableA("CADACLYSM_VIEW_TEST_QUEUE_INPUT", value)
    else
      pcall(ffi.cdef, "int setenv(const char *name, const char *value, int overwrite);")
      pcall(ffi.cdef, "int unsetenv(const char *name);")
      if value then ffi.C.setenv("CADACLYSM_VIEW_TEST_QUEUE_INPUT", value, 1)
      else ffi.C.unsetenv("CADACLYSM_VIEW_TEST_QUEUE_INPUT") end
    end
  end

  t.test("under the testing hook the real library queues what an offscreen view is handed", function()
    set_queue_input("1")
    local made, v = pcall(offscreen, 64, 48)
    set_queue_input(nil)
    if not made then error(v, 0) end
    if not v then return end
    local item = v:show_mesh(SQUARE)
    v:standard("top")
    v:frame()
    v:draw()
    v:input({ type = "key", key = "KeyZ", key_down = true })
    v:input({ type = "pointer_down", x = 32, y = 24, shift = true, button = 2, time_ms = 1000 })
    v:input({ type = "pointer_up", x = 32, y = 24, button = 2, time_ms = 1010 })
    v:input({ type = "pointer_down", x = 32, y = 24, time_ms = 2000 })
    v:input({ type = "pointer_up", x = 32, y = 24, time_ms = 2010 })
    v:draw()
    v:input({ type = "wheel", x = 3, y = 4, wheel_y = -100 })
    local got, types = {}, {}
    for e in v:events() do got[#got + 1] = e; types[#types + 1] = e.type end
    t.eq(table.concat(types, ","), "key_down,pointer_down,pointer_up,pointer_down,pointer_up,pick,wheel")
    t.ok(got[1].key == "KeyZ" and got[1].key_down and not got[1].shift, "the key")
    t.ok(got[2].button == 2 and got[2].shift and not got[2].alt and got[2].pointer == "mouse", "a shifted right press")
    t.ok(got[4].button == 0 and not got[4].shift, "a plain left press")
    t.ok(got[7].wheel_y == -100 and got[7].x == 3 and got[7].y == 4, "the wheel")
    local hit = got[6].pick
    t.ok(hit and hit.item == item.id and hit.clicks == 1, "the click's pick: the square")
    local last = v:last_pick()
    t.ok(last and last.item == hit.item and last.face == hit.face, "last_pick still has it")
    t.eq(v:next_event(), nil, "all read")
    v:close()
  end)

  -- ---- view ABI 1.27: animations (play_animation, remove_track, set_visible, set_node_ghosts) ----

  -- A stand-in for a kernel Animation: only its handle reaches the library.
  local function stand_in_animation(handle)
    return { _h = function() return handle end }
  end

  t.test("play_animation hands the library each binding's target, item and node; refusals come before it", function()
    local state = {}
    local f = fake(state)
    local rows, seen = {}, {}
    f.C.cadaclysm_view_play_animation = function(_, animation, bindings, count)
      state.calls[#state.calls + 1] = "play_animation"
      local row = { tostring(tonumber(ffi.cast("intptr_t", animation))) }
      for i = 0, tonumber(count) - 1 do
        row[#row + 1] = ("%s/%d/%d"):format(ffi.string(bindings[i].target), bindings[i].item, bindings[i].node)
      end
      if bindings == nil then row[#row + 1] = "NULL" end
      rows[#rows + 1] = table.concat(row, " ")
      return #rows
    end
    f.C.cadaclysm_view_timeline_remove = function(_, track)
      if track == 2 then
        state.error = "timeline_remove: no track 2"
        return false
      end
      seen[#seen + 1] = "remove " .. track
      state.error = ""
      return true
    end
    f.C.cadaclysm_view_set_item_visible = function(_, id, on) seen[#seen + 1] = ("visible %d %s"):format(id, tostring(on)) return true end
    f.C.cadaclysm_view_set_node_ghosts = function(_, id, nodes, count)
      local row = { "ghosts", tostring(id), tostring(tonumber(count)) }
      if nodes == nil then row[#row + 1] = "NULL" else for i = 0, tonumber(count) - 1 do row[#row + 1] = tostring(nodes[i]) end end
      seen[#seen + 1] = table.concat(row, " ")
      return true
    end
    view.use(f)
    local v = view.View.new({ width = 8, height = 8 })
    local item, other = v:_item(5), v:_item(6)
    local anim = stand_in_animation(ffi.cast("void *", 77))
    local track = v:play_animation(anim, { view.AnimationBinding("lid", item, 3), { target = "spin", item = other.id },
      { "arm", item, { index = 5 } } })
    t.eq(track, 1, "the track's id")
    t.eq(rows[1], "77 lid/5/3 spin/6/4294967295 arm/5/5", "item, node and the whole-item node")
    t.eq(v:play_animation(anim, {}), 2)
    t.eq(rows[2], "77 NULL", "no bindings: a NULL array, count 0")
    local before = #rows
    local bad = {
      { { "spin" } }, { { "a\0b", item } }, { { "spin", -1 } }, { { "spin", item, 1.5 } }, { { 42, item } }, { { "spin", {} } },
    }
    for _, b in ipairs(bad) do t.raises(function() v:play_animation(anim, b) end, "binding 1") end
    t.raises(function() v:play_animation(anim, 7) end, "a list of bindings")
    t.raises(function() v:play_animation({}, { { "spin", item } }) end, "an Animation")
    t.eq(#rows, before, "each refusal came before the library")
    -- A nil animation is the library's NULL, and its refusal text is the error.
    f.C.cadaclysm_view_play_animation = function(_, animation)
      t.ok(animation == nil, "NULL for no animation")
      state.error = "play_animation: the animation is null"
      return 0
    end
    local e = t.raises(function() v:play_animation(nil, { { "spin", item } }) end, "the animation is null")
    t.eq(tostring(e), "play_animation: the animation is null")
    v:remove_track(1)
    e = t.raises(function() v:remove_track(2) end, "no track 2")
    t.eq(tostring(e), "timeline_remove: no track 2")
    item:set_visible(false)
    other:set_visible()
    item:set_node_ghosts({ { index = 2 }, 0 })
    item:set_node_ghosts(nil)
    item:set_node_ghosts({})
    t.raises(function() item:set_node_ghosts({ -1 }) end, "set_node_ghosts node 1")
    t.eq(table.concat(seen, "; "),
      "remove 1; visible 5 false; visible 6 true; ghosts 5 2 2 0; ghosts 5 0 NULL; ghosts 5 0")
    view._reset()
  end)

  t.test("a timeline event is its kind and stamp alone; the binding struct is the header's 16 bytes", function()
    local state = {}
    view.use(with_events(state, fake(state)))
    local v = view.View.new({ width = 8, height = 8 })
    state.events = { { kind = KIND.timeline, time_ms = 9.5, x = 3, width = 7 } }
    local e = v:next_event()
    local keys = {}
    for k in pairs(e) do keys[#keys + 1] = k end
    table.sort(keys)
    t.eq(table.concat(keys, ","), "dropped,time_ms,type", "no field beyond the stamp")
    t.ok(e.type == "timeline" and e.time_ms == 9.5 and e.dropped == 0, "CADACLYSM_VIEW_INPUT_EVENT_TIMELINE is 11")
    t.eq(ffi.sizeof("CadaclysmViewAnimationBinding"), ffi.sizeof("void *") == 8 and 16 or 12, "sizeof the binding")
    t.eq(ffi.offsetof("CadaclysmViewAnimationBinding", "item"), ffi.sizeof("void *"), "item follows the pointer")
    t.eq(ffi.offsetof("CadaclysmViewAnimationBinding", "node"), ffi.sizeof("void *") + 4, "node follows the item")
    view._reset()
  end)

  -- A 4 x 2 x 1 kernel box shown and framed from the top, as the C ABI's turntable test does.
  local function shown_box(v)
    local item = v:show_solid(bs.Solid.cuboid(4, 2, 1))
    v:standard("top")
    item:frame()
    return item
  end
  local function drawn(v) v:draw() return v:image() end
  local function turntable(target)
    local anim = bs.Animation()
    anim:rotate(target or "spin", { { 0, 0 }, { 1, math.pi / 6 } })
    return anim
  end

  t.test("a turntable plays on the real library and removing it restores the rest (real library)", function()
    local v = offscreen(64, 48)
    if not v then return end
    local item = shown_box(v)
    local rest = drawn(v)
    local anim = turntable()
    local track = v:play_animation(anim, { view.AnimationBinding("spin", item) })
    t.eq(track, 1, "the first track")
    anim:close()   -- the view plays its own copy
    v:seek(1)
    t.ok(changed(drawn(v), rest) > 0, "turned 30 degrees, the box draws elsewhere")
    v:remove_track(track)
    t.eq(changed(drawn(v), rest), 0, "removed: the rest pose again, pixel for pixel")
    local e = t.raises(function() v:remove_track(track) end, "no track 1")
    t.eq(tostring(e), "timeline_remove: no track 1")
    v:close()
  end)

  t.test("a binding to an unknown item or node is refused with the library's text (real library)", function()
    local v = offscreen(64, 48)
    if not v then return end
    local item = shown_box(v)
    local anim = turntable()
    local function refused(bindings) return tostring(t.raises(function() v:play_animation(anim, bindings) end, "play_animation")) end
    t.eq(refused({ { "spin", 9999 } }), "play_animation: no item 9999")
    t.eq(refused({ { "spin", item, 1 } }), ("play_animation: item %d has no node 1 (it has 1)"):format(item.id), "a solid is one node")
    t.eq(refused({ { "spin", item }, { "spin", item } }), ('play_animation: target "spin" is bound twice to item %d'):format(item.id))
    t.eq(tostring(t.raises(function() v:play_animation(nil, { { "spin", item } }) end, "the animation is null")),
      "play_animation: the animation is null")
    anim:close()
    v:close()
  end)

  t.test("set_visible hides the item and shows it again (real library)", function()
    local v = offscreen(64, 48)
    if not v then return end
    local item = shown_box(v)
    local rest = drawn(v)
    item:set_visible(false)
    t.ok(changed(drawn(v), rest) > 0, "hidden: the box is gone")
    item:set_visible(true)
    t.eq(changed(drawn(v), rest), 0, "shown again")
    local ghost = setmetatable({ view = v, id = 9999 }, getmetatable(item))
    local e = t.raises(function() ghost:set_visible(false) end, "set_item_visible")
    t.eq(tostring(e), "set_item_visible: no item 9999")
    v:close()
  end)

  t.test("set_node_ghosts sets then clears (real library)", function()
    -- Triangles: the exact surfaces draw an x-ray item as they draw it opaque, alone in the picture.
    local v = offscreen(64, 48, { surfaces = "triangles" })
    if not v then return end
    local item = shown_box(v)
    local rest = drawn(v)
    item:set_xray(true)
    local xray = drawn(v)
    item:set_xray(false)
    item:set_node_ghosts({ 0 })
    local ghosted = drawn(v)
    t.ok(changed(ghosted, rest) > 0, "node 0 drawn x-ray")
    t.eq(changed(ghosted, xray), 0, "a solid's one node ghosted is the item x-ray")
    item:set_node_ghosts(nil)
    t.eq(changed(drawn(v), rest), 0, "cleared")
    local e = t.raises(function() item:set_node_ghosts({ 1 }) end, "set_node_ghosts")
    t.eq(tostring(e), ("set_node_ghosts: item %d has no node 1 (it has 1)"):format(item.id))
    local ghost = setmetatable({ view = v, id = 9999 }, getmetatable(item))
    e = t.raises(function() ghost:set_node_ghosts(nil) end, "set_node_ghosts")
    t.eq(tostring(e), "set_node_ghosts: no item 9999")
    v:close()
  end)

  t.test("a seek and a draw queue one timeline event under the testing hook (real library)", function()
    set_queue_input("1")
    local made, v = pcall(offscreen, 64, 48)
    set_queue_input(nil)
    if not made then error(v, 0) end
    if not v then return end
    local item = shown_box(v)
    local anim = turntable()
    v:play_animation(anim, { { "spin", item } })
    anim:close()   -- the view plays its own copy
    v:draw()
    for _ in v:events() do end
    v:seek(0.5)
    v:draw()
    local got = {}
    for e in v:events() do if e.type == "timeline" then got[#got + 1] = e end end
    t.eq(#got, 1, "one timeline event for the draw after a seek")
    local keys = {}
    for k in pairs(got[1]) do keys[#keys + 1] = k end
    table.sort(keys)
    t.eq(table.concat(keys, ","), "dropped,time_ms,type", "no fields beyond the stamp")
    v:draw()
    for e in v:events() do t.ok(e.type ~= "timeline", "the clock still: none") end
    v:close()
  end)

  -- ---- view ABI 1.30: picking and snapping ---------------------------------------------------
  -- A block of its own: it adds no local to this function (LuaJIT allows 200).
  do
    -- `#define name N` read out of the header itself, never a table read back through the module.
    local function header_text()
      local path = t.fixture("crates/cadaclysm-view-capi/include/cadaclysm_view.h")
      if not path then return nil end
      local f = assert(io.open(path, "rb"))
      local text = f:read("*a")
      f:close()
      return text
    end
    local function define(header, name)
      local n = tonumber(header:match("#define " .. name .. " (%d+)"))
      t.ok(n ~= nil, "the header defines no " .. name)
      return n
    end

    t.test("1.30's layouts: the pick 64 bytes, the snap 232, the event 440 with its snap frozen at 88 and its camera at 224", function()
      t.eq(ffi.sizeof("CadaclysmViewPick"), 64, "sizeof CadaclysmViewPick")
      t.eq(ffi.offsetof("CadaclysmViewPick", "segment"), 44, "segment")
      t.eq(ffi.offsetof("CadaclysmViewPick", "distance_px"), 48, "distance_px")
      t.eq(ffi.sizeof("CadaclysmViewSnap"), 232, "sizeof CadaclysmViewSnap")
      t.eq(ffi.offsetof("CadaclysmViewSnap", "label"), 88, "label")
      t.eq(ffi.offsetof("CadaclysmViewSnap", "guides"), 136, "guides")
      t.eq(ffi.sizeof("CadaclysmViewEventSnap"), 88, "sizeof CadaclysmViewEventSnap")
      t.eq(ffi.sizeof("CadaclysmViewInputEvent"), 440, "sizeof CadaclysmViewInputEvent")
      t.eq(ffi.offsetof("CadaclysmViewPick", "has_t"), 52, "has_t")
      t.eq(ffi.offsetof("CadaclysmViewPick", "t"), 56, "t")
      t.eq(ffi.offsetof("CadaclysmViewInputEvent", "pick_has_t"), 424, "pick_has_t")
      t.eq(ffi.offsetof("CadaclysmViewInputEvent", "pick_t"), 432, "pick_t")
      t.eq(ffi.offsetof("CadaclysmViewInputEvent", "camera"), 224, "camera")
      t.eq(ffi.offsetof("CadaclysmViewInputEvent", "pick_segment"), 272, "pick_segment")
      t.eq(ffi.offsetof("CadaclysmViewInputEvent", "snap_guides"), 328, "snap_guides")
      t.eq(ffi.sizeof("CadaclysmViewRectHit"), 12, "sizeof CadaclysmViewRectHit")
    end)

    t.test("1.30's kinds are the header's numbers on the wire: the snap kinds and sets, the rectangle's hit kinds", function()
      local header = header_text()
      local state = {}
      local f = fake(state)
      local sent, rect = {}, {}
      f.C.cadaclysm_view_set_snap = function(_, s) sent[#sent + 1] = tonumber(s.kinds) return true end
      f.C.cadaclysm_view_pick_rect = function(_, vp, x, y, w, h, crossing, out, cap)
        cap = tonumber(cap)
        rect.caps = rect.caps or {}
        rect.caps[#rect.caps + 1] = cap
        for i = 1, math.min(cap, #rect.hits) do
          out[i - 1].item, out[i - 1].kind, out[i - 1].index = rect.hits[i][1], rect.hits[i][2], rect.hits[i][3]
        end
        return #rect.hits
      end
      view.use(f)
      local v = view.View.new({ width = 8, height = 8 })
      for _, name in ipairs({ "end", "intersection", "point", "alignment" }) do
        v:set_snap(name)
        if header then t.eq(sent[#sent], define(header, "CADACLYSM_VIEW_SNAP_" .. name:upper()), "the wire carries " .. name) end
      end
      if header then
        v:set_snap()
        t.eq(sent[#sent], define(header, "CADACLYSM_VIEW_SNAP_DEFAULT"), "no kinds is the default")
        v:set_snap("default")
        t.eq(sent[#sent], define(header, "CADACLYSM_VIEW_SNAP_DEFAULT"), "\"default\"")
        v:set_snap("all")
        t.eq(sent[#sent], define(header, "CADACLYSM_VIEW_SNAP_ALL"), "\"all\"")
        local names = { "face", "node", "segment", "edge", "point" }
        rect.hits = {}
        for i, name in ipairs(names) do rect.hits[i] = { 9, define(header, "CADACLYSM_VIEW_HIT_" .. name:upper()), i } end
        local hits = v:pick_rect(0, 0, 8, 8)
        t.eq(#hits, 5, "five hits")
        for i, name in ipairs(names) do
          t.ok(hits[i].item == 9 and hits[i].kind == name and hits[i].index == i, "the header's " .. name .. " reads as " .. name)
        end
      end
      -- The count rule: a total past the first buffer is asked again with a buffer of the total.
      rect.caps, rect.hits = {}, {}
      for i = 1, 70 do rect.hits[i] = { 3, 3, i - 1 } end
      local all = v:pick_rect(0, 0, 8, 8)
      t.eq(#all, 70, "every hit, never a cut list")
      t.eq(table.concat(rect.caps, ","), "64,70", "asked again with the total")
      t.eq(all[70].index, 69, "the last hit")
      view._reset()
    end)

    t.test("1.30's none values cross as C's: NULL label, NULL base, NULL points, UINT32_MAX segment, the event buffer", function()
      local state = {}
      local f = fake(state)
      local seen = {}
      f.C.cadaclysm_view_set_snap_base = function(_, xyz, step)
        seen[#seen + 1] = xyz == nil and ("base NULL " .. step) or ("base %g %g %g %g"):format(xyz[0], xyz[1], xyz[2], step)
        return true
      end
      f.C.cadaclysm_view_set_snap_points = function(_, id, xyz, n, label)
        seen[#seen + 1] = ("points %d %s %s %s"):format(id, xyz == nil and "NULL" or ("%g,%g,%g"):format(xyz[0], xyz[1], xyz[2]),
          tostring(tonumber(n)), label == nil and "NULL" or ffi.string(label))
        return true
      end
      f.C.cadaclysm_view_set_pick_aperture = function(_, pt) seen[#seen + 1] = "aperture " .. pt return true end
      f.C.cadaclysm_view_show_lines = function() return 5 end
      local events = {}
      f.C.cadaclysm_view_next_event = function(_, raw)
        local e = table.remove(events, 1)
        if not e then state.error = "cadaclysm_view_next_event: no event" return false end
        state.error = ""
        e(raw)
        return true
      end
      view.use(f)
      local v = view.View.new({ width = 8, height = 8 })
      v:set_snap_base(nil)
      v:set_snap_base({ 1, 2, 3 }, 0.5)
      v:set_snap_base({ 0, 0, 0 })
      v:set_pick_aperture(0)
      local item = v:show_lines({ 0, 0, 0, 1, 0, 0 })
      item:set_snap_points({ { 0.5, 0.5, 0 } })
      item:set_snap_points({ 1, 2, 3 }, "hole")
      item:set_snap_points({})
      t.eq(table.concat(seen, "; "), "base NULL " .. math.rad(15) .. "; base 1 2 3 0.5; base 0 0 0 " .. ("%g"):format(math.rad(15)) .. "; aperture 0; points 5 0.5,0.5,0 1 NULL; "
        .. "points 5 1,2,3 1 hole; points 5 NULL 0 NULL")
      local before = #seen
      t.ok(is_view_error(t.raises(function() v:set_snap_base({ 1, 2 }) end, "3 numbers, not 2")), "a ViewError")
      local nul = t.raises(function() item:set_snap_points({ 0, 0, 0 }, "a\0b") end, "snap point label")
      t.ok(is_view_error(nul) and tostring(nul):find("NUL", 1, true), "a ViewError naming the label: " .. tostring(nul))
      t.ok(is_view_error(t.raises(function() item:set_snap_points({ 0, 0 }) end, "3 numbers each")), "a ViewError")
      t.eq(#seen, before, "refused before the library")
      -- The fake's pick_result writes no segment: the buffer's UINT32_MAX reads as none.
      local hit = v:pick(1, 1)
      t.ok(hit and hit.item == 7 and hit.segment == nil and hit.distance_px == 0, "no segment: nil")
      -- The event's tail: a pick's segment and distance, a snap's label, lock and guides; a library that leaves
      -- the tail alone answers the none values the buffer starts with.
      events = {
        function(raw) raw.kind = 8; raw.pick.item = 3; raw.pick_segment = 2; raw.pick_distance_px = 1.5; raw.pick_has_t = 1; raw.pick_t = 0.25 end,
        function(raw) raw.kind = 8; raw.pick.item = 3 end,
        function(raw)
          raw.kind = 9; raw.snap.kind = bit.lshift(1, 10); raw.snap.item = 3; raw.snap.edge = 0xFFFFFFFF
          ffi.copy(raw.snap_label, "hole")
          raw.snap_locked, raw.snap_locked_angle, raw.snap_guide_count = 1, 0.5, 1
          for i, g in ipairs({ 0, 0, 0, 1, 1, 0 }) do raw.snap_guides[i - 1] = g end
        end,
        -- The cap: a guide_count past 2 reads 2 guides, never past the 12 doubles.
        function(raw) raw.kind = 9; raw.snap.kind = bit.lshift(1, 10); raw.snap_guide_count = 3 end,
      }
      local e1, e2, e3, e4 = v:next_event(), v:next_event(), v:next_event(), v:next_event()
      t.eq(#e4.snap.guides, 2, "a snap event's guide_count 3 reads 2 guides")
      f.C.cadaclysm_view_snap_result = function(_, out) out.kind = bit.lshift(1, 10); out.guide_count = 3 return true end
      t.eq(#v:last_snap().guides, 2, "a snap's guide_count 3 reads 2 guides")
      t.ok(e1.pick.segment == 2 and e1.pick.distance_px == 1.5, "a wire pick's event: its segment and distance")
      t.eq(e1.pick.t, 0.25, "a nurbs pick's event: its t")
      t.eq(e2.pick.t, nil, "has_t 0: no t")
      t.ok(e2.pick.item == 3 and e2.pick.segment == nil and e2.pick.viewport_label == nil, "an untouched tail: the none values")
      local s = e3.snap
      t.ok(s.kind == "point" and s.label == "hole" and s.locked_angle == 0.5 and #s.guides == 1, "a snap event's tail")
      t.ok(s.guides[1][1][1] == 0 and s.guides[1][2][1] == 1 and s.guides[1][2][2] == 1 and s.guides[1][2][3] == 0, "its guide")
      view._reset()
    end)

    t.test("1.30 on the real library, the P3 scene: a line's segment picked, pick_rect past its buffer, a labelled snap point, the lock", function()
      set_queue_input("1")
      local made, gv = pcall(offscreen, 96, 96)
      set_queue_input(nil)
      if not made then error(gv, 0) end
      if not gv then return end
      gv:set_layer("grid", false)
      local sq = gv:show_mesh({ positions = { -1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0 }, indices = { 0, 1, 2, 0, 2, 3 }, rgb = { 1, 0, 0 } })
      local line = gv:show_lines({ -0.8, 0, 0.01, 0.8, 0, 0.01 }, { 1, 1, 1 })
      line:set_snap_points({ { 0.5, 0.5, 0.01 } }, "hole")
      gv:standard("top")
      gv:frame()
      gv:set_pick_aperture(0)
      local e = t.raises(function() gv:set_pick_aperture(-1) end, "is not a finite size of 0 or more points")
      t.ok(is_view_error(e), "the library's refusal")
      local on_line, on_square, y_line
      for y = 36, 59 do
        local p = gv:pick(48, y)
        if p and p.item == line.id and p.segment == 0 and p.distance_px <= 4 then on_line = true; y_line = y_line or y end
        if p and p.item == sq.id and p.segment == nil and p.distance_px == 0 then on_square = true end
      end
      t.ok(on_line, "a wire pick's segment")
      t.ok(on_square, "a face pick has no segment")
      -- The event path: a click on the line queues a pick event with its segment, and last_pick the same answer.
      for _ in gv:events() do end
      gv:input({ type = "pointer_down", x = 48, y = y_line, time_ms = 30000 })
      gv:input({ type = "pointer_up", x = 48, y = y_line, time_ms = 30010 })
      local ev
      for _ = 1, 200 do
        gv:draw()
        for x in gv:events() do if x.type == "pick" and x.pick then ev = x.pick end end
        if ev then break end
      end
      t.ok(ev and ev.item == line.id and ev.segment == 0, "a pick event's segment")
      local last = gv:last_pick()
      t.ok(last and last.item == line.id and last.segment == 0, "last_pick's segment")
      -- pick_rect: 80 short lines, more hits than its first buffer.
      local many = {}
      for i = 0, 79 do
        local x = -0.9 + 1.8 * i / 79
        for _, c in ipairs({ x, -0.6, 0.01, x, -0.5, 0.01 }) do many[#many + 1] = c end
      end
      local lines80 = gv:show_lines(many, { 0, 1, 0 })
      local hits = gv:pick_rect(0, 0, 96, 96)
      local seg, node, n80 = false, false, 0
      for _, h in ipairs(hits) do
        if h.item == line.id and h.kind == "segment" and h.index == 0 then seg = true end
        if h.item == sq.id and h.kind == "node" and h.index == 0 then node = true end
        if h.item == lines80.id then n80 = n80 + 1 end
      end
      t.ok(seg, "pick_rect finds the line")
      t.ok(node, "pick_rect finds the square as a node")
      t.eq(n80, 80, "pick_rect past the first buffer")
      t.ok(is_view_error(t.raises(function() gv:pick_rect(0, 0, 1 / 0, 10) end, "cadaclysm_view_pick_rect")), "a ViewError")
      t.ok(is_view_error(t.raises(function() gv:pick_rect(0, 0, 0 / 0, 10) end, "pick_rect w: a number")), "a ViewError")
      lines80:remove()
      -- A labelled snap point, by the default kinds.
      gv:set_snap()
      local point, sx, sy
      for y = 0, 47, 2 do
        for x = 48, 95, 2 do
          if not point then
            local s = gv:snap(x, y)
            if s and s.kind == "point" then point, sx, sy = s, x, y end
          end
        end
      end
      t.ok(point and point.label == "hole" and point.locked_angle == nil and #point.guides == 0, "a snap point's label")
      -- The event path: a hover over the point queues a snap event with its label, and last_snap the same answer.
      for _ in gv:events() do end
      gv:last_snap()
      gv:input({ type = "pointer_move", x = sx, y = sy, time_ms = 40000 })
      local es
      for _ = 1, 200 do
        gv:draw()
        for x in gv:events() do if x.type == "snap" and x.snap and x.snap.kind == "point" then es = x.snap end end
        if es then break end
      end
      t.ok(es and es.label == "hole", "a snap event's label")
      local ls = gv:last_snap()
      t.ok(ls and ls.label == "hole", "last_snap's label")
      line:set_snap_points({})
      local cleared = gv:snap(sx, sy)
      t.ok(not cleared or cleared.kind ~= "point", "the cleared points no longer snap")
      t.ok(is_view_error(t.raises(function() line:set_snap_points({ { 0, 0, 0 } }, ("x"):rep(32)) end, "at most 31")), "a ViewError")
      -- The lock: face snaps turn onto 45-degree steps about the origin, the lock's ray their guide.
      gv:set_snap_base({ 0, 0, 0 }, math.pi / 4)
      gv:set_snap({ "face", "plane" })
      local locked = 0
      for y = 8, 39, 8 do
        for x = 56, 87, 8 do
          local s = gv:snap(x, y)
          if s then
            t.ok(s.kind == "plane" and s.locked_angle and math.abs(s.locked_angle / (math.pi / 4) - math.floor(s.locked_angle / (math.pi / 4) + 0.5)) < 1e-5 and #s.guides == 1, "a locked snap")
            locked = locked + 1
          end
        end
      end
      t.ok(locked > 0, "some snaps were locked")
      -- Clearing passes a NULL point (Global (c)): the same sweep is no longer locked. A zeroed point would lock about the origin.
      gv:set_snap_base(nil)
      local unlocked, still = 0, {}
      for y = 8, 39, 8 do
        for x = 56, 87, 8 do
          local s = gv:snap(x, y)
          if s then
            unlocked = unlocked + 1
            if s.locked_angle ~= nil or #s.guides > 0 then still[#still + 1] = s.kind .. " " .. tostring(s.locked_angle) end
          end
        end
      end
      t.ok(unlocked > 0 and #still == 0, "the cleared lock turns nothing: " .. table.concat(still, ", "))
      gv:set_snap(false)
      gv:close()
    end)
  end

  -- 1.35: a read scene's PMI. A block of its own: the test function's locals stay under 200.
  do
    t.test("1.35's PMI calls reach the library: colours, PMI_NONE for a clear and a none segment, pmi_at's item", function()
      t.eq(view.PMI_NONE, 0xFFFFFFFF, "CADACLYSM_VIEW_PMI_NONE")
      local path = t.fixture("crates/cadaclysm-view-capi/include/cadaclysm_view.h")
      if path then
        local h = assert(io.open(path, "rb"))
        local text = h:read("*a")
        h:close()
        t.ok(text:find("#define CADACLYSM_VIEW_PMI_NONE UINT32_MAX", 1, true), "the header's PMI_NONE")
      end
      local state = {}
      local f = fake(state)
      local seen = {}
      local function rgb(c) return c == nil and "NULL" or ("%g,%g,%g"):format(c[0], c[1], c[2]) end
      f.C.cadaclysm_view_show_lines = function() return 5 end
      f.C.cadaclysm_view_show_pmi = function(_, id, c)
        seen[#seen + 1] = ("show %d %s"):format(id, rgb(c))
        if id ~= 5 then state.error = "cadaclysm_view_show_pmi: item " .. id .. " is not a shown scene" return 0xFFFFFFFF end
        state.error = ""
        return 3
      end
      f.C.cadaclysm_view_hide_pmi = function(_, id) seen[#seen + 1] = "hide " .. id return id == 5 end
      f.C.cadaclysm_view_set_pmi_highlight = function(_, id, pmi, c)
        seen[#seen + 1] = ("light %d %s %s"):format(id, tostring(pmi), rgb(c))
        if pmi ~= 0xFFFFFFFF and pmi >= 3 then state.error = "cadaclysm_view_set_pmi_highlight: no PMI item " .. pmi return false end
        state.error = ""
        return true
      end
      f.C.cadaclysm_view_pmi_at = function(_, picked, segment, scene)
        seen[#seen + 1] = ("at %d %s"):format(picked, tostring(segment))
        local hit = picked == 40 and segment == 2
        scene[0] = hit and 5 or 0
        return hit and 1 or 0xFFFFFFFF
      end
      view.use(f)
      local v = view.View.new({ width = 8, height = 8 })
      local item = v:show_lines({ 0, 0, 0, 1, 0, 0 })
      t.eq(item:show_pmi(), 3, "the count")
      t.eq(item:show_pmi({ 1, 0, 0 }), 3, "restyled")
      item:set_pmi_highlight(2, { 0, 1, 0 })
      item:set_pmi_highlight(0)
      item:set_pmi_highlight(nil)
      t.eq(table.concat(seen, "; "), "show 5 NULL; show 5 1,0,0; light 5 2 0,1,0; light 5 0 NULL; light 5 4294967295 NULL")
      local e = t.raises(function() item:set_pmi_highlight(3) end, "no PMI item 3")
      t.ok(is_view_error(e), "a ViewError")
      seen = {}
      local scene, index = v:pmi_at({ item = 40, segment = 2 })
      t.ok(scene == item and index == 1, "pmi_at: the scene's Item and the index")
      t.eq(v:pmi_at({ item = 40 }), nil, "no segment: nothing")
      t.eq(v:pmi_at(nil), nil, "no pick: nothing asked")
      t.eq(table.concat(seen, "; "), "at 40 2; at 40 4294967295")
      t.eq(item:hide_pmi(), true, "hidden")
      local other = v:_item(9)
      t.eq(other:hide_pmi(), false, "none drawn: false")
      e = t.raises(function() other:show_pmi() end, "item 9 is not a shown scene")
      t.ok(is_view_error(e), "a ViewError")
      view._reset()
    end)

    t.test("1.35's PMI on the real library: samples/pmi-block.stp's three items drawn, lit, picked and hidden", function()
      local cad = require("cadaclysm")
      local file = t.fixture("samples/pmi-block.stp")
      if not file then return end
      local v = offscreen(160, 120)
      if not v then return end
      v:set_layer("grid", false)
      local scene = cad.open(file)
      local item = v:show_scene(scene)
      v:standard("iso")
      v:frame()
      local before = v:image()
      t.eq(item:show_pmi(), 3, "a datum, a flatness tolerance and a dimension")
      local drawn = v:image()
      t.ok(changed(before, drawn) > 0, "the PMI draws")
      item:set_pmi_highlight(0)
      t.ok(changed(drawn, v:image()) > 0, "the datum lit")
      item:set_pmi_highlight(nil)
      t.ok(is_view_error(t.raises(function() item:set_pmi_highlight(3) end, "cadaclysm_view_set_pmi_highlight")), "past the last")
      local found = 0
      for _, hit in ipairs(v:pick_rect(0, 0, 160, 120)) do
        if hit.item ~= item.id and hit.kind == "segment" then
          local at, index = v:pmi_at({ item = hit.item, segment = hit.index })
          if at then
            t.ok(at == item and index >= 0 and index < 3, "a PMI line names a PMI item of the scene")
            found = found + 1
          end
        end
      end
      t.ok(found > 0, "a PMI line was found in the rectangle")
      t.eq(v:pmi_at({ item = item.id }), nil, "the part itself is no PMI")
      t.eq(item:hide_pmi(), true, "hidden")
      t.eq(item:hide_pmi(), false, "none drawn any more")
      t.ok(is_view_error(t.raises(function() item:set_pmi_highlight(0) end, "")), "no PMI drawn: refused")
      v:close()
      scene:close()
    end)
  end
end
