--[[
Drawing through cadaclysm_view.h: by default the GPU window on Windows (where its library is
found, else the terminal) and the terminal elsewhere (else the GPU window); the GPU window with
`use_wgpu()`, a host's window with `View.in_window`, or offscreen with `View.offscreen`.

    local view = require("cadaclysm_view")
    view.use_wgpu()
    part:show()                                  -- blocks until the window is closed
    local v = view.View.offscreen(800, 600)      -- no display needed
    v:show_solid(part); v:standard("iso"); v:frame(); v:save("part.png")

Solids and scenes are shown by handle; an Item holds the object it shows, so a solid
dropped by the caller stays drawable until the item is removed or the view closed. A
scene must stay open while an item shows it: `scene:close()` removes those items first.
A view nobody holds is destroyed by the garbage collector; `v:close()` does it at once.

The library is loaded on first use, and the reader and the kernel are not: a script that
only draws meshes or curves loads the view library alone.

A window of a view's own on the wgpu library is kept live by `v:run()` (which blocks until
it is closed), `view.pump(ms)` from the script's own loop, or `obj:show()` / `obj:view()`,
which run it for you. There is no background timer: a Lua state is one thread, and a host
(LOVE, LOVR) has a loop of its own to call `pump` from.

**Errors** are `ViewError` values: `tostring(err)` is the message, `getmetatable(err) ==
view.ViewError` identifies one. A refusal carries the library's own reason, as Python's does.
]]
local ffi = require("ffi")
local bit = require("bit")

-- The declarations, once per LuaJIT state, through the same prefix logic as cadaclysm.lua so
-- a host that requires this module as `lib.cadaclysm_view` (LOVE, LOVR) finds its siblings.
local prefix = (...) and (...):match("^(.-)[^%.]*$") or ""
if not pcall(ffi.typeof, "struct CadaclysmViewOptions") then
  ffi.cdef(require(prefix .. "cadaclysm_view_cdef"))
end

local M = {}

-- 1.6: text -- cadaclysm_view_show_text, _set_text, _load_font and the text layer.
-- 1.7: the machining and timeline calls (View:show_machining, Machining, the transport).
-- 1.8: the pick's `clicks` and `point`, cadaclysm_view_set_double_click_frames, _focus, _navigation.
-- 1.9: cadaclysm_view_set_lighting and _lighting (headlight or studio).
-- 1.10: the viewport cameras -- each move's trailing viewport, camera/set_camera, viewport_rects, aim, pivot, tap.
-- 1.11: cadaclysm_view_show_points.
-- 1.13: cadaclysm_view_set_occluded.
-- 1.18: cadaclysm_view_set_finish.
-- 1.20: cadaclysm_view_set_occluded_style and _occluded_style (View:occluded_style).
-- 1.21: cadaclysm_view_show_solid_faces (a solid in a material and an opacity, all or some faces).
-- 1.22: snapping -- cadaclysm_view_set_snap, _request_snap_in, _snap_result, _clear_snap, _set_work_plane, _clear_work_plane.
-- 1.23: cadaclysm_view_set_line_colour, _line_colour (View:set_edge_colour, :edge_colour and the curve and
-- isocurve pairs) and _set_item_line_colour (Item:set_edge_colour, :set_curve_colour, :set_isocurve_colour).
-- 1.24: overlays (show_overlay, show_overlay_image, move_overlay, screen text); 1.25: stats.
-- 1.26: cadaclysm_view_next_event and cadaclysm_view_close (View:next_event, :events, :close_window, :run(on_event)).
-- 1.27: animations -- cadaclysm_view_play_animation, _timeline_remove, _set_item_visible, _set_node_ghosts and the
-- "timeline" event (View:play_animation, :remove_track, Item:set_visible, Item:set_node_ghosts).
-- 1.28: the drafting styles and the pick's viewport_label.
-- 1.29: live geometry (Item:set_lines, :set_curves, :set_points, :set_mesh_positions) and View:show_glyphs.
-- 1.30: picking and snapping -- View:set_pick_aperture, :pick_rect, :set_snap_base, Item:set_snap_points, the
-- pick's segment, the snap's label, lock and guides, and the input event's tail.
-- 1.31: clip planes -- cadaclysm_view_set_clip_plane and _clip_plane (View:set_clip_plane, :clear_clip_plane,
-- :clip_plane).
-- 1.32: clip sets -- the cut's outline, cadaclysm_view_set_clip_mode and _clip_mode (the cutaway), and
-- viewports' own sets (View:set_viewport_clip_plane, :clear_viewport_clip_plane, :viewport_clip_plane,
-- :set_viewport_clip_mode, :viewport_clip_mode).
-- 1.33: cadaclysm_view_set_textures and _textures (View:textures, :set_textures): a material's base-colour
-- texture drawn.
-- 1.34: cadaclysm_view_image_of (not bound here).
-- 1.35: a read scene's PMI -- cadaclysm_view_show_pmi, _hide_pmi, _pmi_at, _set_pmi_highlight (Item:show_pmi,
-- :hide_pmi, :set_pmi_highlight, View:pmi_at) and CADACLYSM_VIEW_PMI_NONE (M.PMI_NONE).
-- 1.36: show_nurbs and show_profiles (View:show_nurbs, :show_profiles), the pick's `t`.
-- 1.37: cadaclysm_view_item_count, _items and _set_grid_style (View:item_count, :items, :set_grid).
-- 1.40: instances -- cadaclysm_view_show_instances, _set_instances, _instance_count (View:show_instances,
-- Item:set_instances, :instance_count); cadaclysm_view_set_look (Item:set_look, show_mesh's `material` and
-- `opacity`); cadaclysm_view_show_decal and CadaclysmViewDecal (View:show_decal); cadaclysm_view_look_at and
-- _looking_at (View:set_camera(eye, target, up, viewport), :look_of, camera()'s `up`); CadaclysmViewClipPlane's
-- cap_alpha (128 bytes: set_clip_plane's `cap` with a fourth number, or `cap_alpha`).
-- 1.41: compiled (shadewire) materials -- cadaclysm_view_set_material, _set_material_value, _set_material_texture
-- (View:set_material, :set_material_value, :set_material_texture) -- and averaged stills, cadaclysm_view_set_samples
-- and _samples (View:set_samples, :samples).
-- 1.42: cadaclysm_view_set_line_width (Item:set_line_width): a lines or curves item drawn wider.
-- 1.43: an XR host's frame -- cadaclysm_view_create_on_native, _draw_into_native and the rest (not bound here).
-- 1.44: cadaclysm_view_project_in (View:project): a world point's pixel; CadaclysmViewMesh's `colours`
-- (show_mesh's `colours`): a colour a vertex; cadaclysm_view_clear (View:clear): every item taken
-- away in one call.
-- 1.45: finite-element meshes -- cadaclysm_view_show_fe_mesh with CadaclysmViewFeMesh (View:show_fe_mesh): a
-- mesh's outer faces coloured by a value a node or an element through a ramp; _ramp_colour (M.ramp_colour) and
-- _show_colour_scale with CadaclysmViewColourScale (View:show_colour_scale); cadaclysm_view_show_fe_vectors with
-- CadaclysmViewFeVectors (View:show_fe_vectors): an arrow a point, coloured by its magnitude; cadaclysm_view_fe_pick
-- with CadaclysmViewFePick (FeMesh:pick): a pick's element and nearest node; cadaclysm_view_show_view_cube and
-- _show_trihedron with CadaclysmViewOrientation (View:show_view_cube, View:show_trihedron): the view cube and the
-- axes over the window; _aim_cube_face (View:aim_cube_face): the camera square into a cube face.
local ABI_MAJOR, ABI_MINOR = 1, 45
local NAVIGATION_FLY = 1   -- CADACLYSM_VIEW_NAVIGATION_FLY (ORBIT is 0)
local OPEN, CLOSED = 1, 2
local INPUT_CLOSE, NONE_COMING = 1, 0xFFFFFFFF
local UINT_MAX = 4294967295

-- Names to numbers, with their order kept for the messages that list them.
local function names(list)
  local t = { _list = list }
  for i, n in ipairs(list) do t[n] = i - 1 end
  return t
end
local STANDARD = names({ "top", "front", "right", "iso" })
local LAYERS = names({ "surfaces", "edges", "curves", "isocurves", "grid", "text" })
local GRIDS = names({ "none", "top", "front", "right" })
local LOD_MOTION = names({ "detailed", "smooth" })
local SURFACES = names({ "exact", "triangles" })
local LIGHTING = names({ "headlight", "studio" })
local GRID_FIT = names({ "steady", "follow", "hold" })   -- CADACLYSM_VIEW_GRID_FIT_STEADY 0, _FOLLOW 1, _HOLD 2
local ALIGN = names({ "top-left", "top", "top-right", "left", "centre", "right", "bottom-left", "bottom", "bottom-right" })
ALIGN.center = ALIGN.centre   -- the American spelling is taken too (and named in the message)
ALIGN._list = { "top-left", "top", "top-right", "left", "centre", "center", "right", "bottom-left", "bottom", "bottom-right" }
local TEXT_MODES = names({ "label", "world" })
local OCCLUDED = names({ "off", "solid", "dashed" })
local FINISH = names({ "gloss", "satin", "matte" })
local MATERIAL = names({ "default", "plastic", "metal", "matte", "paint", "brushed", "glass" })
-- CADACLYSM_VIEW_DECAL_PLANAR 0, _CYLINDRICAL 1 and _OVERLAY 0, _REPLACE 1 (1.40), by show_decal's names.
local DECAL_PROJECTIONS = names({ "planar", "cylindrical" })
local DECAL_MODES = names({ "overlay", "replace" })
local POINTERS = names({ "mouse", "touch", "pen" })
local CAMERA_KINDS = names({ "orbit", "fly", "ortho", "fixed" })
local EVENTS = { pointer_down = 1, pointer_move = 2, pointer_up = 3, pointer_cancel = 4, wheel = 5, key = 6,
  _list = { "pointer_down", "pointer_move", "pointer_up", "pointer_cancel", "wheel", "key" } }
local WINDOWS = { win32 = 1, xlib = 2, xcb = 3, wayland = 4, appkit = 5,
  _list = { "win32", "xlib", "xcb", "wayland", "appkit" } }
-- (azimuth, elevation) in radians; iso is -50 and 28 degrees.
local VIEWS = { front = { -math.pi / 2, 0 }, back = { math.pi / 2, 0 }, left = { math.pi, 0 }, right = { 0, 0 },
  top = { -math.pi / 2, math.pi / 2 }, bottom = { -math.pi / 2, -math.pi / 2 }, iso = { math.rad(-50), math.rad(28) } }
local VIEW_LIST = { "front", "back", "left", "right", "top", "bottom", "iso" }
local ORBIT_PER_PIXEL, ZOOM_PER_STEP = 0.01, 0.9   -- cadaclysm_view::view
M.OPEN, M.CLOSED, M.VIEWS = OPEN, CLOSED, VIEWS

---@class ViewError
---@field message string
local ViewError = { __tostring = function(e) return e.message end }
ViewError.__index = ViewError
M.ViewError = ViewError
local function fail(message, level)
  error(setmetatable({ message = message }, ViewError), (level or 1) + 1)
end

local function describe(v)
  if v == nil then return "nil" end
  if type(v) == "string" then return ("%q"):format(v) end
  return type(v)
end

-- ---- clocks and sleeping -----------------------------------------------------------------

-- A blocking sleep (pump's wait with no window of its own, pick's retry) and a millisecond
-- clock for input events. Declared with pcall: another module may have declared them, and
-- whatever a platform lacks falls back to what plain Lua has.
local sleep_impl, now_impl
if ffi.os == "Windows" then
  pcall(ffi.cdef, "void Sleep(uint32_t ms);")
  pcall(ffi.cdef, "uint64_t GetTickCount64(void);")
  sleep_impl = function(ms) ffi.C.Sleep(ms) end
  if pcall(function() return ffi.C.GetTickCount64 end) then
    now_impl = function() return tonumber(ffi.C.GetTickCount64()) end
  end
else
  pcall(ffi.cdef, "int usleep(uint32_t usec);")
  pcall(ffi.cdef, "int clock_gettime(int clock, void *ts);")
  sleep_impl = function(ms) ffi.C.usleep(ms * 1000) end
  if pcall(function() return ffi.C.clock_gettime end) then
    local ts, clock = ffi.new("long[2]"), ffi.os == "OSX" and 6 or 1   -- CLOCK_MONOTONIC
    now_impl = function()
      if ffi.C.clock_gettime(clock, ts) ~= 0 then return os.clock() * 1000 end
      return tonumber(ts[0]) * 1000 + tonumber(ts[1]) / 1e6
    end
  end
end
now_impl = now_impl or function() return os.clock() * 1000 end

local function sleep_ms(ms)
  if not ms or ms ~= ms or ms <= 0 then return end
  ms = math.floor(ms)
  while ms > 0 do   -- usleep refuses a second or more on some systems
    local slice = math.min(ms, 500)
    sleep_impl(slice)
    ms = ms - slice
  end
end

-- ---- argument checks: this module's own errors, never a raw Lua one -----------------------

local function number(v, what)
  if type(v) ~= "number" or v ~= v then fail(what .. ": a number, not " .. describe(v), 3) end
  return v
end

-- `level`: how many calls up the caller to blame is, counted from uint's caller (default 1).
local function uint(v, what, level)
  if type(v) ~= "number" or v ~= math.floor(v) or v < 0 or v > UINT_MAX then
    fail(what .. ": a whole number from 0 to " .. UINT_MAX .. ", not " .. describe(v), 2 + (level or 1))
  end
  return v
end

local function name_of(table_, value, what)
  local n = type(value) == "string" and table_[value]
  if not n then
    fail(("%s %s: one of %s"):format(what, describe(value), table.concat(table_._list, ", ")), 3)
  end
  return n
end

local function table_of(v, what)
  if type(v) ~= "table" then fail(what .. ": a table of numbers, not " .. describe(v), 3) end
  return v
end

-- A Lua array as a C array that is never NULL, even empty (an empty list must reach the
-- library as an empty list, not as the NULL that means "none"). Returns the array and its count.
local function carray(ctype, t, what)
  table_of(t, what)
  local whole = ctype == "uint8_t" and 255 or ctype:sub(1, 4) == "uint" and UINT_MAX or nil
  local n = #t
  local a = ffi.new(ctype .. "[?]", math.max(n, 1))
  for i = 1, n do
    local v = t[i]
    if type(v) ~= "number" then fail(("%s: item %d is %s, not a number"):format(what, i, describe(v)), 3) end
    if whole and (v ~= math.floor(v) or v < 0 or v > whole) then
      fail(("%s: item %d is %s, not a whole number from 0 to %d"):format(what, i, tostring(v), whole), 3)
    end
    a[i - 1] = v
  end
  return a, n
end

-- Exactly `n` numbers as a C array (a colour: C reads three; a matrix: sixteen).
local function exactly(ctype, t, n, what)
  if t == nil then return nil end
  local a, count = carray(ctype, t, what)
  if count ~= n then fail(("%s: %d numbers, not %d"):format(what, n, count), 3) end
  return a
end

-- A colour's numbers (Python's `_colour`): text -- "#rgb", "#rrggbb" (the "#" optional) or one
-- of the 148 CSS colour names, any case -- read by the library's own cadaclysm_view_parse_colour
-- (three, in 0..1; a ViewError with the library's message where it is no colour), anything else
-- as given. `lib`: the view's library.
local function colour_of(lib, value)
  if type(value) ~= "string" then return value end
  local out = ffi.new("float[3]")
  if not lib.C.cadaclysm_view_parse_colour(value, out) then
    local why = ffi.string(lib.C.cadaclysm_view_last_error())
    fail(why ~= "" and why or ("colour " .. describe(value)), 3)
  end
  return { out[0], out[1], out[2] }
end

-- A colour as three floats: text (through the library), or exactly three numbers; nil stays nil.
local function floats3(t, what, lib) return exactly("float", colour_of(lib, t), 3, what) end

-- A colour as four floats: text (alpha 1), or three or four numbers (alpha 1 where only three
-- were given); nil stays nil.
local function rgba4(c, what, lib)
  if c == nil then return nil end
  local a, n = carray("float", colour_of(lib, c), what)
  if n ~= 3 and n ~= 4 then fail(("%s: 3 or 4 numbers, not %d"):format(what, n), 3) end
  local out = ffi.new("float[4]", a[0], a[1], a[2], n == 4 and a[3] or 1)
  return out
end

-- A node argument: an index (from zero) or anything with an `index`.
local function node_index(node, what)
  if type(node) == "table" then
    if node.index == nil then fail(what .. ": a node (or its index), not a table without an index", 3) end
    node = node.index
  end
  return uint(node, what)
end

-- ---- finding a library -------------------------------------------------------------------

local function file_name(base)
  if ffi.os == "Windows" then return base .. ".dll" end
  if ffi.os == "OSX" then return "lib" .. base .. ".dylib" end
  return "lib" .. base .. ".so"
end

local function is_dir(p)
  local f = io.open(p, "rb")
  if f then
    local _, _, code = f:read(1)
    f:close()
    return code == 21 -- EISDIR: POSIX opens a directory and fails the read
  end
  return os.rename(p, p) and true or false -- Windows refuses to open one at all
end

local function exists(p)
  local f = io.open(p, "rb")
  if f then f:close() return true end
  return false
end

local function module_dir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) ~= "@" then return nil end
  return (source:sub(2):gsub("\\", "/"):match("^(.*)/[^/]*$")) or "."
end

local function parent_of(dir) return dir:match("^(.*)/[^/]+$") end

-- `override` and `here` stand in for the variable's value and this file's folder (tests; ""
-- for no variable).
local function find(base, variable, override, here)
  local name = file_name(base)
  local terminal = base:sub(-9) == "_terminal"
  if override == nil then override = os.getenv(variable) end
  if override and override ~= "" then
    override = override:gsub("\\", "/")
    local directory = is_dir(override)
    if directory and exists(override .. "/" .. name) then return override .. "/" .. name end
    if not directory and exists(override) then return override end
    -- Python's words: the terminal's variable also says which file a directory lacks.
    fail(variable .. "=" .. override .. " names nothing that exists"
      .. ((terminal and directory) and (" (no " .. name .. " in that directory)") or ""), 3)
  end
  local searched = {}
  if here == nil then here = module_dir() end
  if here then searched[#searched + 1] = here .. "/" .. name end
  local dirs, dir = {}, here
  while dir and dir ~= "" do dirs[#dirs + 1] = dir; dir = parent_of(dir) end
  for _, d in ipairs(dirs) do searched[#searched + 1] = d .. "/lib/" .. name end
  for _, d in ipairs(dirs) do
    searched[#searched + 1] = d .. "/target/release/" .. name
    searched[#searched + 1] = d .. "/target/debug/" .. name
  end
  for _, c in ipairs(searched) do if exists(c) then return c end end
  local where = table.concat(searched, ", ")
  local message = terminal
    and ("no view library: the terminal library was not found (searched: " .. where .. ") "
      .. "-- reinstall cadaclysm, set CADACLYSM_TERMINAL_LIBRARY to the library, or set CADACLYSM_VIEW")
    or ("no view library: " .. name .. " was not found (searched: " .. where .. ") "
      .. "-- reinstall cadaclysm, set " .. variable .. " to it, or use_terminal()")
  -- `searched`: not found by the search, so the default may fall back (find_default).
  error(setmetatable({ message = message, searched = where }, ViewError), 2)
end
M._find = find

-- The default library's path, when nothing was chosen and CADACLYSM_VIEW is unset: on Windows the
-- GPU window library where it is found, else the terminal; elsewhere the terminal, else the GPU
-- window library. Only a library the search did not find falls back: CADACLYSM_VIEW_LIBRARY or
-- CADACLYSM_TERMINAL_LIBRARY naming nothing is its own error. `windows` and `find_one` ("terminal"
-- or "wgpu" to its path) stand in for the platform and find (tests).
local function find_default(windows, find_one)
  if windows == nil then windows = ffi.os == "Windows" end
  find_one = find_one or function(which)
    if which == "wgpu" then return find("cadaclysm_view", "CADACLYSM_VIEW_LIBRARY") end
    return find("cadaclysm_terminal", "CADACLYSM_TERMINAL_LIBRARY")
  end
  local searched = {}
  for _, which in ipairs(windows and { "wgpu", "terminal" } or { "terminal", "wgpu" }) do
    local ok, got = pcall(find_one, which)
    if ok then return got end
    if getmetatable(got) ~= ViewError or got.searched == nil then error(got, 0) end
    searched[#searched + 1] = got.searched
  end
  fail("no view library: neither " .. file_name("cadaclysm_view") .. " nor the terminal library was found (searched: "
    .. table.concat(searched, "; ") .. ") -- reinstall cadaclysm, set CADACLYSM_VIEW_LIBRARY or "
    .. "CADACLYSM_TERMINAL_LIBRARY to a library, or set CADACLYSM_VIEW", 2)
end
M._find_default = find_default

-- Every function this module calls, checked at load: LuaJIT resolves a symbol on first use,
-- so a library missing one would otherwise fail in the middle of a draw.
local ENTRY_POINTS = {
  "cadaclysm_view_last_error", "cadaclysm_view_name", "cadaclysm_view_create", "cadaclysm_view_destroy",
  "cadaclysm_view_pump", "cadaclysm_view_run", "cadaclysm_view_resize", "cadaclysm_view_needs_draw",
  "cadaclysm_view_draw", "cadaclysm_view_show", "cadaclysm_view_remove", "cadaclysm_view_set_surfaces",
  "cadaclysm_view_surfaces", "cadaclysm_view_orbit", "cadaclysm_view_pan", "cadaclysm_view_zoom",
  "cadaclysm_view_frame", "cadaclysm_view_standard", "cadaclysm_view_set_orthographic", "cadaclysm_view_set_layer",
  "cadaclysm_view_set_item_layer", "cadaclysm_view_set_user_layer", "cadaclysm_view_set_background", "cadaclysm_view_set_node_visible", "cadaclysm_view_set_node_color",
  "cadaclysm_view_set_node_highlight", "cadaclysm_view_set_viewports", "cadaclysm_view_request_pick",
  "cadaclysm_view_request_pick_in", "cadaclysm_view_pick_result", "cadaclysm_view_frame_node", "cadaclysm_view_look",
  "cadaclysm_view_dolly", "cadaclysm_view_input", "cadaclysm_view_show_mesh", "cadaclysm_view_show_lines",
  "cadaclysm_view_show_points", "cadaclysm_view_show_curves", "cadaclysm_view_show_nurbs", "cadaclysm_view_show_profiles", "cadaclysm_view_show_image", "cadaclysm_view_set_colour", "cadaclysm_view_set_xray", "cadaclysm_view_set_occluded", "cadaclysm_view_set_finish",
  "cadaclysm_view_set_face_colours", "cadaclysm_view_set_placement", "cadaclysm_view_show_solid",
  "cadaclysm_view_show_solid_faces", "cadaclysm_view_image",
  "cadaclysm_view_size", "cadaclysm_view_set_lod", "cadaclysm_view_wake_ms", "cadaclysm_view_set_node_transforms",
  "cadaclysm_view_show_machining", "cadaclysm_view_machining_seek", "cadaclysm_view_machining_colour_by",
  "cadaclysm_view_machining_overlays", "cadaclysm_view_machining_info", "cadaclysm_view_machining_heights",
  "cadaclysm_view_timeline_play", "cadaclysm_view_timeline_pause", "cadaclysm_view_timeline_seek",
  "cadaclysm_view_timeline_set_loop", "cadaclysm_view_timeline_time", "cadaclysm_view_timeline_duration",
  "cadaclysm_view_timeline_playing", "cadaclysm_view_timeline_status",
  "cadaclysm_view_play_animation", "cadaclysm_view_timeline_remove", "cadaclysm_view_set_item_visible",
  "cadaclysm_view_set_node_ghosts",
  "cadaclysm_view_parse_colour", "cadaclysm_view_load_font", "cadaclysm_view_show_text", "cadaclysm_view_set_text",
  "cadaclysm_view_set_double_click_frames", "cadaclysm_view_focus", "cadaclysm_view_navigation",
  "cadaclysm_view_set_lighting", "cadaclysm_view_lighting",
  "cadaclysm_view_set_occluded_style", "cadaclysm_view_occluded_style",
  "cadaclysm_view_set_line_style", "cadaclysm_view_set_point_style", "cadaclysm_view_set_point_states",
  "cadaclysm_view_set_point_state_colours", "cadaclysm_view_set_viewport_label", "cadaclysm_view_set_viewport_border",
  "cadaclysm_view_set_on_top",
  "cadaclysm_view_set_lines", "cadaclysm_view_set_curves", "cadaclysm_view_set_points", "cadaclysm_view_set_mesh_positions",
  "cadaclysm_view_show_glyphs",
  "cadaclysm_view_set_line_colour", "cadaclysm_view_line_colour", "cadaclysm_view_set_item_line_colour",
  "cadaclysm_view_viewport_camera", "cadaclysm_view_set_viewport_camera", "cadaclysm_view_set_viewport_rects",
  "cadaclysm_view_aim", "cadaclysm_view_set_pivot", "cadaclysm_view_set_tap", "cadaclysm_view_orbit_in",
  "cadaclysm_view_pan_in", "cadaclysm_view_zoom_in", "cadaclysm_view_look_in", "cadaclysm_view_dolly_in",
  "cadaclysm_view_frame_in", "cadaclysm_view_standard_in",
  "cadaclysm_view_set_snap", "cadaclysm_view_request_snap_in", "cadaclysm_view_snap_result",
  "cadaclysm_view_clear_snap", "cadaclysm_view_set_work_plane", "cadaclysm_view_clear_work_plane",
  "cadaclysm_view_show_overlay", "cadaclysm_view_show_overlay_image", "cadaclysm_view_move_overlay",
  "cadaclysm_view_stats", "cadaclysm_view_next_event", "cadaclysm_view_close",
  "cadaclysm_view_set_pick_aperture", "cadaclysm_view_pick_rect", "cadaclysm_view_set_snap_points",
  "cadaclysm_view_set_snap_base", "cadaclysm_view_set_clip_plane", "cadaclysm_view_clip_plane",
  "cadaclysm_view_set_clip_mode", "cadaclysm_view_clip_mode", "cadaclysm_view_set_viewport_clip_plane",
  "cadaclysm_view_viewport_clip_plane", "cadaclysm_view_set_viewport_clip_mode", "cadaclysm_view_viewport_clip_mode",
  "cadaclysm_view_set_textures", "cadaclysm_view_textures",
  "cadaclysm_view_show_pmi", "cadaclysm_view_hide_pmi", "cadaclysm_view_pmi_at", "cadaclysm_view_set_pmi_highlight",
  "cadaclysm_view_item_count", "cadaclysm_view_items", "cadaclysm_view_set_grid_style",
  "cadaclysm_view_show_instances", "cadaclysm_view_set_instances", "cadaclysm_view_instance_count",
  "cadaclysm_view_set_look", "cadaclysm_view_show_decal", "cadaclysm_view_look_at", "cadaclysm_view_looking_at",
  "cadaclysm_view_set_material", "cadaclysm_view_set_material_value", "cadaclysm_view_set_material_texture",
  "cadaclysm_view_set_samples", "cadaclysm_view_samples",
  "cadaclysm_view_set_line_width",
  "cadaclysm_view_project_in", "cadaclysm_view_clear",
  "cadaclysm_view_show_fe_mesh", "cadaclysm_view_ramp_colour", "cadaclysm_view_show_colour_scale",
  "cadaclysm_view_fe_pick", "cadaclysm_view_show_fe_vectors",
  "cadaclysm_view_show_view_cube", "cadaclysm_view_show_trihedron", "cadaclysm_view_aim_cube_face",
}

local open_views = {}   -- windows of a view's own on the wgpu library, in the order made

-- "wgpu" (cadaclysm_view), "terminal" (cadaclysm_terminal) or "other" -- Python's Library.kind.
local function library_kind(name)
  return name:sub(1, 15) == "cadaclysm-view " and "wgpu" or name:sub(1, 19) == "cadaclysm-terminal " and "terminal" or "other"
end

-- Every library ever loaded, by path: a clib that is collected unloads its library, and a
-- level-of-detail thread of a view made with it may still run in its code after another
-- library is chosen. So none is let go while this module lives.
local loaded_clibs = {}

-- A loaded library `C` (a clib, or a table of functions standing in for one) checked as a view
-- library: its ABI version first, so a library missing a newer call says its version, not "no
-- symbol"; then every entry point; then its name.
local function bound(path, C)
  if not pcall(function() return C.cadaclysm_view_abi_version end) then
    fail(path .. ": not a view library (no abi version)", 3)
  end
  local version = C.cadaclysm_view_abi_version()
  local major, minor = bit.rshift(version, 16), bit.band(version, 0xFFFF)
  if major ~= ABI_MAJOR or minor < ABI_MINOR then
    fail(("%s: view ABI %d.%d, this wrapper needs %d.%d or a later %d.x"):format(path, major, minor, ABI_MAJOR, ABI_MINOR, ABI_MAJOR), 3)
  end
  for _, name in ipairs(ENTRY_POINTS) do
    if not pcall(function() return C[name] end) then fail(path .. ": not a view library (no " .. name .. ")", 3) end
  end
  local name = ffi.string(C.cadaclysm_view_name())
  return { C = C, path = path, name = name, kind = library_kind(name) }
end
M._bound = bound

local function load(path)
  local ok, C = pcall(ffi.load, path)
  if not ok then fail(path .. ": could not load the view library: " .. tostring(C), 3) end
  loaded_clibs[path] = C
  return bound(path, C)
end

local current

--- Draw with the terminal library (the default off Windows) from now on.
function M.use_terminal() current = load(find("cadaclysm_terminal", "CADACLYSM_TERMINAL_LIBRARY")); return current end
--- Draw with the GPU window library, cadaclysm_view, from now on.
function M.use_wgpu() current = load(find("cadaclysm_view", "CADACLYSM_VIEW_LIBRARY")); return current end
--- Draw with the view library at `path` from now on. (For tests, a table `{ C = functions by their
--- header names, name = the library's name }` stands in for a loaded library.)
function M.use(path)
  if type(path) == "table" and type(path.C) == "table" then
    local name = tostring(path.name or "other")
    current = { C = path.C, path = nil, name = name, kind = library_kind(name) }
    return current
  end
  if type(path) ~= "string" then fail("use: the path of a view library, not " .. describe(path), 2) end
  current = load(path)
  return current
end
--- The library in use: the last use*(), else CADACLYSM_VIEW (terminal, wgpu or a path), else on Windows
--- the GPU window library where it is found, else the terminal; elsewhere the terminal, else the GPU window.
function M.current()
  if current then return current end
  local chosen = os.getenv("CADACLYSM_VIEW")
  if chosen == "wgpu" then return M.use_wgpu() end
  if chosen == "terminal" then return M.use_terminal() end
  if not chosen or chosen == "" then current = load(find_default()); return current end
  return M.use(chosen)
end

--- Forget the library in use and the window list (tests).
function M._reset() current = nil; open_views = {} end
--- The library in use, or nil -- without loading one (tests: closing a scene must not).
function M._loaded() return current end

-- The library's own reason, bare (Python's `_error`).
local function last_error(lib) return ffi.string(lib.C.cadaclysm_view_last_error()) end
local function failure(lib, level)
  local why = last_error(lib)
  fail(why ~= "" and why or "the view library failed", (level or 1) + 1)
end

--- A TTF/OTF font for every view of the library in use: a string naming an existing file is
--- read as a path, any other string is the font's own bytes (so a misspelt path is the
--- library's "not a font", not a file error). Its id is show_text's `font`; font 0 is the
--- bundled Liberation Sans. Choose the library first (use_wgpu/use_terminal/use): a font id
--- belongs to the library that loaded it, and means nothing -- or another font -- to a library
--- chosen afterwards.
function M.load_font(font)
  if type(font) ~= "string" then fail("load_font: a path or the font's bytes, not " .. describe(font), 2) end
  local bytes = font
  local f = #font < 4096 and not font:find(string.char(0), 1, true) and io.open(font, "rb")   -- a long string, or one with a NUL, is bytes, never a path
  if f then
    local read = f:read("*a")   -- nil for a directory
    f:close()
    bytes = read or font
  end
  local lib = M.current()
  local id = lib.C.cadaclysm_view_load_font(bytes, #bytes)
  if id == 0 then failure(lib, 2) end
  return tonumber(id)
end

-- ---- View and Item -----------------------------------------------------------------------

local View, Item = {}, {}
View.__index, Item.__index = View, Item
View.__tostring = function(v)
  return ("<View %s%s>"):format(v._lib.name, rawget(v, "_ptr") == nil and " closed" or "")
end
M.View, M.Item = View, Item
local live_views = setmetatable({}, { __mode = "k" })   -- every live view, weakly: M._release walks it

local function new_view(opts, window, offscreen, w, h)
  if opts ~= nil and type(opts) ~= "table" then fail("view: options are a table, not " .. describe(opts), 3) end
  opts = opts or {}
  local lib = M.current()
  local surfaces = name_of(SURFACES, opts.surfaces or "exact", "surfaces")
  local up = tostring(opts.up or "z"):lower()
  if up ~= "y" and up ~= "z" then fail("up " .. describe(opts.up) .. ": 'y' or 'z'", 3) end
  local title = opts.title ~= nil and tostring(opts.title) or "Cadaclysm"
  if title == "" then title = "Cadaclysm" end
  local o = ffi.new("CadaclysmViewOptions", {
    size = ffi.sizeof("CadaclysmViewOptions"), surfaces = surfaces,
    backend = uint(opts.backend or 0, "backend"), y_up = up == "y" and 1 or 0, title = title,
    width = uint(w or 0, "width"), height = uint(h or 0, "height"), offscreen = offscreen and 1 or 0,
  })
  local p = lib.C.cadaclysm_view_create(window, o)
  local keep = title   -- the string `o.title` points into: kept past the call
  if p == nil then
    local why = last_error(lib)
    if why == "" then why = "the view library failed" end
    if why:find("no display", 1, true) then
      why = why .. " -- draw without a display with View.offscreen(width, height), or use_terminal()"
    end
    fail(why, 3)
  end
  local C = lib.C
  local self = setmetatable({ _lib = lib, _ptr = ffi.gc(p, function(q) C.cadaclysm_view_destroy(q) end),
    _items = {}, _y_up = up == "y", _own = window == nil and not offscreen, _drawn = false, _title = keep }, View)
  live_views[self] = true
  if self._own and lib.kind == "wgpu" then open_views[#open_views + 1] = self end
  return self
end

--- A window of the library's own: { title, width, height, surfaces, up, backend }.
function View.new(opts)
  if opts ~= nil and type(opts) ~= "table" then fail("view: options are a table, not " .. describe(opts), 2) end
  opts = opts or {}
  return new_view(opts, nil, false, opts.width, opts.height)
end
--- A view with no window and no display, `width` x `height` pixels.
function View.offscreen(w, h, opts)
  if w == nil or h == nil then fail("offscreen: a width and a height in pixels, not " .. describe(w) .. " and " .. describe(h), 2) end
  return new_view(opts, nil, true, w, h)
end
--- A host's window: { kind = "win32"|"xlib"|"xcb"|"wayland"|"appkit", window = cdata or number, window_id,
--- display = cdata, width, height }.
function View.in_window(window, opts)
  if type(window) ~= "table" then fail("in_window: a table describing the host's window, not " .. describe(window), 2) end
  if not window.width or not window.height or window.width == 0 or window.height == 0 then
    fail("a host's window needs width and height: its client size in physical pixels", 2)
  end
  local kind = window.kind or (ffi.os == "Windows" and "win32" or ffi.os == "OSX" and "appkit" or "xlib")
  local which = name_of(WINDOWS, kind, "kind")
  if which >= 2 and which <= 4 and window.display == nil then
    fail(("kind %q needs display (the Display*, xcb_connection_t* or wl_display*)"):format(kind), 2)
  end
  local function pointer(v) if type(v) == "number" then return ffi.cast("void *", v) end return v end
  local id = window.window_id
  if id == nil and (kind == "xlib" or kind == "xcb") and type(window.window) == "number" then id = window.window end
  local raw = ffi.new("CadaclysmViewWindow", {
    size = ffi.sizeof("CadaclysmViewWindow"), kind = which,
    window = (kind ~= "xlib" and kind ~= "xcb") and pointer(window.window) or nil,
    window_id = id or 0, display = pointer(window.display),
    width = uint(window.width, "width"), height = uint(window.height, "height"),
  })
  return new_view(opts, raw, false, window.width, window.height)
end

--- The live pointer, refusing a closed view or a closed window. `call` names the library call
--- for the message, as Python's does.
function View:_live(call)
  call = call or "view"
  local p = rawget(self, "_ptr")
  if p == nil then fail(call .. ": the view is closed", 3) end
  if self._window_closed then fail(call .. ": the window is closed", 3) end
  return p
end

function View:_item(id, shown)
  if id == 0 then failure(self._lib, 3) end
  local item = setmetatable({ view = self, id = id, shown = shown }, Item)
  self._items[id] = item
  return item
end

-- Text for a C string: a NUL would end it early, so it is refused rather than cut.
local function text_of(text)
  if type(text) ~= "string" then fail(("text: a string, not %s"):format(type(text)), 3) end
  if text:find("\0", 1, true) then
    fail(("text %q: a NUL character cannot be shown (the C string ends there)"):format(text), 3)
  end
  return text
end

-- A vector of exactly n numbers (never colour text); nil is refused, naming the field.
local function vector(t, n, what)
  if t == nil then fail(("%s: %d numbers, not nil"):format(what, n), 3) end
  return exactly("float", t, n, what)
end

local function ok(self, done) if not done then failure(self._lib, 3) end end

-- After a call with no result: a refusal is the library's last error (Python's `_void`).
local function void_ok(self)
  local why = last_error(self._lib)
  if why ~= "" then fail(why, 3) end
end

--- Whether the view is closed or its window was.
function View:closed() return rawget(self, "_ptr") == nil or self._window_closed == true end

-- What an object is, by metatable, from the modules already loaded: an object of one of the
-- wrapper classes means its module is loaded, so nothing is required here and no library opens.
local function kind_of(obj)
  local mt = type(obj) == "table" and getmetatable(obj) or nil
  if mt == nil then return nil end
  local bs = package.loaded[prefix .. "cadaclysm_blacksmith"]
  if type(bs) == "table" and mt == bs.Solid then return "solid" end
  local cad = package.loaded[prefix .. "cadaclysm"]
  if type(cad) == "table" then
    if mt == cad.Scene then return "scene" end
    if mt == cad.Node then return "node" end
  end
  return nil
end

-- A blacksmith Profile: a table with a kernel handle and curves to give.
local function is_profile(p)
  return type(p) == "table" and rawget(p, "_handle") ~= nil and type(p.beziers) == "function"
end

-- A blacksmith NurbsCurve: a handle and a knot vector to read (a Profile has no `knots`).
local function is_nurbs(c)
  if type(c) ~= "table" or (rawget(c, "_ptr") == nil and rawget(c, "_handle") == nil) or is_profile(c) then return false end
  local ok, knots = pcall(function() return c.knots end)
  return ok and knots ~= nil
end

--- A blacksmith Solid, a Scene or a Node, by handle; a Profile, or a list of them, as curves.
function View:show(obj, rgb, tolerance)
  local kind = kind_of(obj)
  if kind == "solid" then return self:show_solid(obj, tolerance, rgb) end
  if kind == "scene" then return self:show_scene(obj) end
  if kind == "node" then return self:show_node(obj) end
  if is_profile(obj) or (type(obj) == "table" and getmetatable(obj) == nil and is_profile(obj[1])) then
    return self:show_profiles(obj, rgb)
  end
  if is_nurbs(obj) or (type(obj) == "table" and getmetatable(obj) == nil and is_nurbs(obj[1])) then
    return self:show_nurbs(obj, rgb)
  end
  fail("show: a Solid, Scene, Node, Profile or NurbsCurve, not " .. describe(obj), 2)
end

-- `opts` (view ABI 1.21, each optional): `material` "default", "plastic", "metal", "matte",
-- "paint", "brushed" or "glass"; `opacity` 0..1 (1 opaque); `faces` the solid's face numbers to
-- show alone, with no edges -- a trim's ghost (nil: every face). None of them: the 1.4 call. The
-- item's faces are numbered as the solid numbers them.
function View:show_solid(solid, tolerance, rgb, opts)
  if kind_of(solid) ~= "solid" then fail("show_solid: a Solid, not " .. describe(solid), 2) end
  tolerance = tolerance == nil and 0.05 or number(tolerance, "show_solid tolerance")
  local colour = floats3(rgb, "show_solid rgb", self._lib)
  if opts ~= nil and type(opts) ~= "table" then fail("show_solid opts: a table, not " .. describe(opts), 2) end
  if opts == nil or (opts.material == nil and opts.opacity == nil and opts.faces == nil) then
    return self:_item(self._lib.C.cadaclysm_view_show_solid(self:_live("cadaclysm_view_show_solid"), solid:_h(), tolerance, colour), solid)
  end
  local m = opts.material == nil and 0 or MATERIAL[opts.material]
  if type(m) ~= "number" then
    fail(("material: '%s' is not 'default', 'plastic', 'metal', 'matte', 'paint', 'brushed' or 'glass'"):format(tostring(opts.material)), 2)
  end
  local opacity = opts.opacity == nil and 1 or number(opts.opacity, "show_solid opacity")
  local faces, n = nil, 0
  if opts.faces ~= nil then faces, n = carray("uint32_t", opts.faces, "show_solid faces") end
  return self:_item(self._lib.C.cadaclysm_view_show_solid_faces(self:_live("cadaclysm_view_show_solid_faces"), solid:_h(), tolerance,
    colour, m, opacity, faces, n), solid)
end

function View:show_scene(scene, shown)
  if kind_of(scene) ~= "scene" then fail("show_scene: a Scene, not " .. describe(scene), 2) end
  return self:_item(self._lib.C.cadaclysm_view_show(self:_live("cadaclysm_view_show"), scene:handle()), shown or scene)
end

--- The node's scene by handle, with the siblings along the path from its root hidden: the
--- other roots, and at every ancestor the children not on the path. The ancestors' own
--- geometry stays visible; the node's subtree is untouched.
function View:show_node(node)
  if kind_of(node) ~= "node" then fail("show_node: a Node, not " .. describe(node), 2) end
  local item = self:show_scene(node.scene, node)
  local chain, at = {}, node
  while at do table.insert(chain, 1, at); at = at.parent end
  local level = node.scene.roots
  for _, on in ipairs(chain) do
    for _, other in ipairs(level) do if other.index ~= on.index then item:set_node_visible(other.index, false) end end
    level = on.children
  end
  return item
end

--- { positions = {...}, indices = {...}, normals = ?, edges = ?, rgb = ?, material = ?, opacity = ? }:
--- three floats a vertex, three indices a triangle, six floats an edge. `material` (1.40:
--- `Item:set_look`'s names) and `opacity` (0..1): where either is given the mesh is shaded so as it
--- is shown -- refused, the mesh is taken away again and the refusal raised. `colours` (1.44): nil,
--- or three floats (RGB, 0..1) a vertex, painted over `rgb`, which stays the item's colour for a pick
--- or a hover; a component not finite is the library's refusal.
function View:show_mesh(mesh)
  if type(mesh) ~= "table" or mesh.positions == nil or mesh.indices == nil then
    fail("show_mesh: positions and indices are required", 2)
  end
  if mesh.material ~= nil and type(MATERIAL[mesh.material]) ~= "number" then
    fail(("show_mesh: material '%s' is not 'default', 'plastic', 'metal', 'matte', 'paint', 'brushed' or 'glass'"):format(tostring(mesh.material)), 2)
  end
  local positions, np = carray("float", mesh.positions, "show_mesh positions")
  if np % 3 ~= 0 then fail(("show_mesh: positions are 3 numbers a vertex, not %d"):format(np), 2) end
  local indices, ni = carray("uint32_t", mesh.indices, "show_mesh indices")
  local normals, edges, ne
  if mesh.normals ~= nil then
    local nn
    normals, nn = carray("float", mesh.normals, "show_mesh normals")
    if nn ~= np then fail(("show_mesh: %d positions but %d normals"):format(np / 3, nn / 3), 2) end
  end
  if mesh.edges ~= nil then
    edges, ne = carray("float", mesh.edges, "show_mesh edges")
    if ne % 6 ~= 0 then fail(("show_mesh: edges are two points a segment (6 numbers), not %d"):format(ne), 2) end
  end
  local colours
  if mesh.colours ~= nil then
    local nc
    colours, nc = carray("float", mesh.colours, "show_mesh colours")
    if nc ~= np then fail(("show_mesh: %d positions but %d colour numbers, not three a vertex"):format(np / 3, nc), 2) end
  end
  local rgb = floats3(mesh.rgb, "show_mesh rgb", self._lib)
  local m = ffi.new("CadaclysmViewMesh", {
    size = ffi.sizeof("CadaclysmViewMesh"), positions = positions, vertex_count = math.floor(np / 3), normals = normals,
    indices = indices, index_count = ni, edges = edges, edge_count = ne and ne / 6 or 0,
    rgb = rgb, colours = colours,
  })
  local item = self._lib.C.cadaclysm_view_show_mesh(self:_live("cadaclysm_view_show_mesh"), m)
  local _ = { positions, indices, normals, edges, rgb, colours }   -- held to here: the library read them in place
  item = self:_item(item, nil)
  if mesh.material ~= nil or mesh.opacity ~= nil then
    local done, e = pcall(item.set_look, item, mesh.material or "default", mesh.opacity == nil and 1 or mesh.opacity)
    if not done then
      item:remove()
      error(e, 2)
    end
  end
  return item
end

-- ---- finite-element meshes (1.45). In a `do` block: no new main-chunk locals.
do
  --- Finite-element kinds by name (CADACLYSM_VIEW_FE_*), nodes numbered as VTK's linear cells,
  --- or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells, drawn curved.
  local FE_KINDS = names({ "tri3", "quad4", "tet4", "hex8", "wedge6", "pyramid5",
    "tri6", "quad8", "tet10", "hex20", "wedge15", "pyramid13" })
  local FE_NODES = { [0] = 3, 4, 4, 8, 6, 5, 6, 8, 10, 20, 15, 13 }
  --- Colour ramps by name (CADACLYSM_VIEW_RAMP_*); "gray" and "cool_warm" are taken too.
  local RAMPS = names({ "rainbow", "viridis", "grey", "cool-warm" })
  RAMPS.gray = RAMPS.grey
  M.FE_KINDS, M.RAMPS = FE_KINDS, RAMPS

  -- A ramp's CADACLYSM_VIEW_RAMP_* code by name.
  local function ramp_of(ramp, what)
    local key = type(ramp) == "string" and ramp:gsub("_", "-") or ramp
    local n = type(key) == "string" and RAMPS[key]
    if type(n) ~= "number" then fail(("%s: ramp %s: one of %s"):format(what, describe(ramp), table.concat(RAMPS._list, ", ")), 3) end
    return n
  end
  M._ramp_of = ramp_of

  --- 1.45: the colour { r, g, b } (0..1) `value` takes on `ramp` ("rainbow", the default, "viridis", "grey",
  --- "cool-warm") from `low`, the ramp's start, to `high`, its end -- what View:show_fe_mesh paints a node of that
  --- value. Past the range clamped, NaN grey, `low == high` the ramp's middle. No view needed: the library in use
  --- answers. An unknown ramp, or a range not finite or reversed, raises.
  function M.ramp_colour(value, low, high, ramp)
    local code = ramp_of(ramp or "rainbow", "ramp_colour")
    if type(value) ~= "number" then fail("ramp_colour value: a number, not " .. describe(value), 2) end
    local lib = M.current()
    local out = ffi.new("float[3]")
    if not lib.C.cadaclysm_view_ramp_colour(code, number(low, "ramp_colour low"), number(high, "ramp_colour high"), value, out) then
      failure(lib, 2)
    end
    return { out[0], out[1], out[2] }
  end

  --- A finite-element mesh shown (View:show_fe_mesh): a mesh item, with `range` the { low, high } its values were
  --- coloured over -- the given one, or the values' own -- for View:show_colour_scale to match.
  local FeMesh = setmetatable({}, { __index = Item })
  FeMesh.__index = FeMesh
  M.FeMesh = FeMesh

  -- Numbers flat, or rows of them ({ { x, y, z }, ... }) flattened.
  local function flat(t, what)
    if type(t) ~= "table" then fail(what .. ": a table of numbers, not " .. describe(t), 3) end
    if type(t[1]) ~= "table" then return t end
    local out = {}
    for _, row in ipairs(t) do for _, v in ipairs(row) do out[#out + 1] = v end end
    return out
  end

  --- 1.45: a finite-element mesh (OCCT's MeshVS): `nodes` three numbers a node (flat, or { x, y, z } rows),
  --- `elements` its elements' node numbers (flat, or one table an element) of `kind` ("tri3", the default, "quad4",
  --- "tet4", "hex8", "wedge6", "pyramid5", numbered as VTK's linear cells,
  --- or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells, drawn curved) -- or `opts.kinds`, one an element, for a
  --- mesh of mixed kinds. Its outer faces are drawn (a volume element's where no other element shares them), each
  --- corner in the colour its node's value (`opts.values`, one a node, smooth between nodes) or its element's
  --- (`opts.element_values`, one an element, each element flat) takes on `opts.ramp` ("rainbow") over `opts.range`
  --- ({ low, high }; nil: the values' own); NaN grey, neither the default colour. `opts.edges`: each outer face's own
  --- edges drawn. `opts.displacements` (three numbers a node, flat or { x, y, z } rows): the mesh drawn deformed (OCCT's
  --- MeshVS_DeformedDataSource), each node moved by its displacement times `opts.deform_scale` (nil or 0: the largest
  --- displacement a tenth of the nodes' bounding box diagonal). `opts.bands` (nil or 0: smooth; up to 256): banded
  --- contours, the range cut into that many even bands, each face split where a band ends and each piece flat in its
  --- band's middle colour. A FeMesh item whose `range` is the one used. The library refuses where it draws no vertex
  --- colours.
  function View:show_fe_mesh(nodes, elements, kind, opts)
    opts = opts or {}
    kind = kind or "tri3"
    local what = "show_fe_mesh"
    if opts.values ~= nil and opts.element_values ~= nil then fail(what .. ": give values a node or element_values, not both", 2) end
    local p, np = carray("float", flat(nodes, what .. " nodes"), what .. " nodes")
    if np == 0 or np % 3 ~= 0 then fail(("%s: nodes is three numbers a node, not %d"):format(what, np), 2) end
    local e, ne = carray("uint32_t", flat(elements, what .. " elements"), what .. " elements")
    local m = ffi.new("CadaclysmViewFeMesh")
    m.size, m.node_count, m.nodes, m.elements = ffi.sizeof("CadaclysmViewFeMesh"), np / 3, p, e
    local kinds, count
    if opts.kinds ~= nil then
      table_of(opts.kinds, what .. " kinds")
      local codes = {}
      for i, k in ipairs(opts.kinds) do codes[i] = name_of(FE_KINDS, k, what .. " element kind") end
      kinds, count = carray("uint32_t", codes, what .. " kinds")
      m.element_kinds = kinds
    else
      local code = name_of(FE_KINDS, kind, what .. " element kind")
      local per = FE_NODES[code]
      if ne == 0 or ne % per ~= 0 then fail(("%s: %d node numbers are no whole %s elements of %d"):format(what, ne, kind, per), 2) end
      m.element_kind, count = code, ne / per
    end
    m.element_count = count
    local values, element_values, n
    if opts.values ~= nil then
      values, n = carray("float", opts.values, what .. " values")
      if n ~= np / 3 then fail(("%s: %d values for %d nodes"):format(what, n, np / 3), 2) end
      m.values = values
    end
    if opts.element_values ~= nil then
      element_values, n = carray("float", opts.element_values, what .. " element_values")
      if n ~= count then fail(("%s: %d element values for %d elements"):format(what, n, count), 2) end
      m.element_values = element_values
    end
    m.ramp = ramp_of(opts.ramp or "rainbow", what)
    m.edges = opts.edges and 1 or 0
    if opts.range ~= nil then
      local r = exactly("float", opts.range, 2, what .. " range")
      if not (r[0] < r[1]) then fail(("%s: range %s..%s: the smaller first, not equal"):format(what, tostring(r[0]), tostring(r[1])), 2) end
      m.range[0], m.range[1] = r[0], r[1]
    end
    local displacements
    if opts.displacements ~= nil then
      displacements, n = carray("float", flat(opts.displacements, what .. " displacements"), what .. " displacements")
      if n ~= np then fail(("%s: %d displacement numbers for %d nodes, not three a node"):format(what, n, np / 3), 2) end
      m.displacements = displacements
    end
    if opts.deform_scale ~= nil then
      local k = number(opts.deform_scale, what .. " deform_scale")
      if not (k >= 0) or k == math.huge then fail(("%s: deform_scale %s: 0 (auto) or more, not negative"):format(what, tostring(k)), 2) end
      m.deform_scale = k
    end
    if opts.bands ~= nil then
      local b = uint(opts.bands, what .. " bands")
      if b > 256 then fail(("%s: %d bands: 0 (smooth) to 256"):format(what, b), 2) end
      m.bands = b
    end
    local out = ffi.new("float[2]")
    local id = self._lib.C.cadaclysm_view_show_fe_mesh(self:_live("cadaclysm_view_show_fe_mesh"), m, out)
    local _ = { p, e, kinds, values, element_values, displacements }   -- held to here: the library read them in place
    local item = self:_item(id, nil)
    item.range = { out[0], out[1] }
    return setmetatable(item, FeMesh)
  end

  --- 1.45: a vector a point as arrows (OCCT's MeshVS_VectorPrsBuilder): from each of `points` (three numbers a point,
  --- flat, or { x, y, z } rows) along its one of `vectors` (as many), `|v| * opts.scale` long (nil or 0: the longest
  --- arrow a tenth of the points' bounding box diagonal), each in the colour its magnitude takes on `opts.ramp`
  --- ("rainbow") over `opts.range` ({ low, high }; nil: the magnitudes' own) -- or every arrow in `opts.colour`. A zero
  --- or NaN vector draws nothing. A FeMesh item whose `range` is the magnitudes' range used. The library refuses where
  --- it draws no vertex colours.
  function View:show_fe_vectors(points, vectors, opts)
    opts = opts or {}
    local what = "show_fe_vectors"
    local p, np = carray("float", flat(points, what .. " points"), what .. " points")
    if np == 0 or np % 3 ~= 0 then fail(("%s: points is three numbers a point, not %d"):format(what, np), 2) end
    local d, nd = carray("float", flat(vectors, what .. " vectors"), what .. " vectors")
    if nd ~= np then fail(("%s: %d vectors for %d points"):format(what, nd / 3, np / 3), 2) end
    local m = ffi.new("CadaclysmViewFeVectors")
    m.size, m.point_count, m.points, m.vectors = ffi.sizeof("CadaclysmViewFeVectors"), np / 3, p, d
    m.ramp = ramp_of(opts.ramp or "rainbow", what)
    if opts.colour ~= nil then
      local c = floats3(opts.colour, what .. " colour", self._lib)
      m.has_rgb, m.rgb[0], m.rgb[1], m.rgb[2] = 1, c[0], c[1], c[2]
    end
    if opts.scale ~= nil then
      local k = number(opts.scale, what .. " scale")
      if not (k >= 0) then fail(("%s: scale %s: 0 (auto) or more, not negative"):format(what, tostring(k)), 2) end
      m.scale = k
    end
    if opts.range ~= nil then
      local r = exactly("float", opts.range, 2, what .. " range")
      if not (r[0] < r[1]) then fail(("%s: range %s..%s: the smaller first, not equal"):format(what, tostring(r[0]), tostring(r[1])), 2) end
      m.range[0], m.range[1] = r[0], r[1]
    end
    local out = ffi.new("float[2]")
    local id = self._lib.C.cadaclysm_view_show_fe_vectors(self:_live("cadaclysm_view_show_fe_vectors"), m, out)
    local _ = { p, d }   -- held to here: the library read them in place
    local item = self:_item(id, nil)
    item.range = { out[0], out[1] }
    return setmetatable(item, FeMesh)
  end
end

-- show_instances' and set_instances' placements (sixteen numbers each, column-major) as one C
-- array of doubles and their count, and `colours` (nil, or one colour -- or false for none of its
-- own -- a placement) as three floats each, a negative red for none.
local function instances_of(placements, colours, what, lib)
  table_of(placements, what .. " placements")
  local n = #placements
  local flat = ffi.new("double[?]", math.max(16 * n, 1))
  for k, m in ipairs(placements) do
    if type(m) ~= "table" or #m ~= 16 then
      fail(("%s: placement %d: 16 numbers, not %s"):format(what, k, type(m) == "table" and tostring(#m) or describe(m)), 3)
    end
    for j = 1, 16 do
      if type(m[j]) ~= "number" then fail(("%s: placement %d: item %d is %s, not a number"):format(what, k, j, describe(m[j])), 3) end
      flat[16 * (k - 1) + j - 1] = m[j]
    end
  end
  local rgb = nil
  if colours ~= nil then
    table_of(colours, what .. " colours")
    -- A Lua list cannot hold a nil, so `false` is an instance with no colour of its own; the count
    -- is the placements', checked against the highest index given.
    local most = 0
    for k in pairs(colours) do if type(k) == "number" and k > most then most = k end end
    if most ~= n then fail(("%s: %d placements but %d colours"):format(what, n, most), 3) end
    rgb = ffi.new("float[?]", math.max(3 * n, 1))
    for k = 1, n do
      local c = colours[k]
      if c == nil or c == false then
        rgb[3 * (k - 1)], rgb[3 * (k - 1) + 1], rgb[3 * (k - 1) + 2] = -1, 0, 0
      else
        local f = floats3(c, ("%s colour %d"):format(what, k), lib)
        rgb[3 * (k - 1)], rgb[3 * (k - 1) + 1], rgb[3 * (k - 1) + 2] = f[0], f[1], f[2]
      end
    end
  end
  return n > 0 and flat or nil, n, rgb, flat
end

--- 1.40: item `source`'s (an Item or its id) triangles drawn at each placement as one new item,
--- uploaded once: sixteen numbers a placement, column-major, world from the source's own
--- coordinates (the source's placement is not applied). `colours` nil, or one colour a placement
--- -- `false` for one with no colour of its own. The source's material and opacity
--- (`Item:set_look`) are the instances'; the source stays shown. Picked, the item answers the
--- instance hit as `node`. The library refuses where it draws no instances (the terminal), the
--- source has no triangles or a placement is not invertible. Python's `View.show_instances`.
function View:show_instances(source, placements, colours)
  local id = uint(type(source) == "table" and source.id or source, "show_instances source")
  local flat, n, rgb, held = instances_of(placements, colours, "show_instances", self._lib)
  local item = self._lib.C.cadaclysm_view_show_instances(self:_live("cadaclysm_view_show_instances"), id, flat, n, rgb)
  local _ = { held, rgb }   -- held to here: the library read them in place
  return self:_item(item, type(source) == "table" and source or nil)
end

-- Exactly three numbers as a Lua list (show_decal's centre and axes).
local function vec3(t, what)
  if type(t) ~= "table" or #t ~= 3 then
    fail(("show_decal: %s is 3 numbers, not %s"):format(what, type(t) == "table" and tostring(#t) or describe(t)), 3)
  end
  for j = 1, 3 do if type(t[j]) ~= "number" then fail(("show_decal: %s: item %d is %s, not a number"):format(what, j, describe(t[j])), 3) end end
  return t
end

--- 1.40: an encoded image (PNG, JPEG, WebP or KTX2 bytes, a Lua string) laid on item `target`'s
--- (an Item or its id) faces as a new item, in the target's own coordinates: it follows the
--- target's placement, visibility and layer, and goes when the target goes. `opts`: `projection`
--- "planar" (the default: the image centred at `centre`, its x along `right`, its y along `up`,
--- `width` by `height` model units; only surface within `depth / 2` of its plane takes it, 0 any)
--- or "cylindrical" (`centre` a point on the axis level with the image, `axis` the image's y and
--- `towards` from the axis to the image's centre -- `right` and `up` are taken in their place too
--- -- `width` the arc length at the surface); `mode` "overlay" (the default: printed over the
--- faces) or "replace" (in place of the triangles it covers, a texel under half alpha a hole);
--- `repeat` { across, up } (default { 1, 1 }); `faces` the face numbers that take it (nil: every
--- face). Python's `View.show_decal`.
function View:show_decal(target, image, opts)
  local id = uint(type(target) == "table" and target.id or target, "show_decal target")
  if type(image) ~= "string" then fail("show_decal: the image is a string of bytes, not " .. describe(image), 2) end
  if type(opts) ~= "table" then fail("show_decal opts: a table, not " .. describe(opts), 2) end
  local projection = opts.projection or "planar"
  local p = DECAL_PROJECTIONS[projection]
  if type(p) ~= "number" then fail(("show_decal: projection '%s' is not 'planar' or 'cylindrical'"):format(tostring(projection)), 2) end
  local mode = opts.mode or "overlay"
  local m = DECAL_MODES[mode]
  if type(m) ~= "number" then fail(("show_decal: mode '%s' is not 'overlay' or 'replace'"):format(tostring(mode)), 2) end
  local x, y = "right", "up"
  if projection == "cylindrical" then x, y = "axis", "towards" end
  local right, up = opts.right or opts.axis, opts.up or opts.towards
  if right == nil or up == nil then fail(("show_decal: a %s decal needs %s and %s"):format(projection, x, y), 2) end
  local centre = vec3(opts.centre, "centre")
  right, up = vec3(right, x), vec3(up, y)
  local repeat_ = opts["repeat"] or { 1, 1 }
  if type(repeat_) ~= "table" or #repeat_ ~= 2 then fail("show_decal: repeat is 2 numbers", 2) end
  local bytes = ffi.new("uint8_t[?]", math.max(#image, 1))
  ffi.copy(bytes, image, #image)
  local faces, nf = nil, 0
  if opts.faces ~= nil then faces, nf = carray("uint32_t", opts.faces, "show_decal faces") end
  local d = ffi.new("CadaclysmViewDecal", {
    size = ffi.sizeof("CadaclysmViewDecal"), image = bytes, image_len = #image, projection = p,
    centre = centre, right = right, up = up,
    width = number(opts.width, "show_decal width"), height = number(opts.height, "show_decal height"),
    depth = opts.depth == nil and 0 or number(opts.depth, "show_decal depth"), mode = m,
    ["repeat"] = { number(repeat_[1], "show_decal repeat"), number(repeat_[2], "show_decal repeat") },
    faces = faces, face_count = nf,
  })
  local item = self._lib.C.cadaclysm_view_show_decal(self:_live("cadaclysm_view_show_decal"), id, d)
  local _ = { bytes, faces }   -- held to here: the library read them in place
  return self:_item(item, nil)
end

-- The 1.41 compiled materials and averaged stills. A block of its own: it adds no local to the main chunk.
do
  -- A material uniform's value as a Lua list of numbers: a number, or a list of numbers.
  local function material_floats(value, what)
    if type(value) == "number" and value == value then return { value } end
    if type(value) ~= "table" then fail(what .. ": a number or a list of numbers, not " .. describe(value), 4) end
    for i = 1, #value do
      if type(value[i]) ~= "number" or value[i] ~= value[i] then
        fail(("%s: item %d is %s, not a number"):format(what, i, describe(value[i])), 4)
      end
    end
    return value
  end
  local function json_string(s)
    return '"' .. s:gsub('[%c"\\]', function(c) return ("\\u%04x"):format(c:byte()) end) .. '"'
  end
  local function json_number(x)
    if x ~= x or x == math.huge or x == -math.huge then fail("set_material values: " .. tostring(x) .. " is not a finite number", 5) end
    return ("%.9g"):format(x)
  end
  -- `values` ({ name = number | { numbers } }) as the JSON object set_material takes, names in order.
  local function values_json(values)
    if type(values) ~= "table" then fail("set_material values: a table of names to numbers, not " .. describe(values), 4) end
    local names = {}
    for k in pairs(values) do
      if type(k) ~= "string" then fail("set_material values: a uniform's name is a string, not " .. describe(k), 4) end
      names[#names + 1] = k
    end
    if #names == 0 then return nil end
    table.sort(names)
    local parts = {}
    for i, k in ipairs(names) do
      local v = values[k]
      local text
      if type(v) == "number" then
        text = json_number(v)
      else
        local list = material_floats(v, "set_material values " .. k)
        local each = {}
        for j = 1, #list do each[j] = json_number(list[j]) end
        text = "[" .. table.concat(each, ",") .. "]"
      end
      parts[i] = json_string(k) .. ":" .. text
    end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  local function target_of(item, what) return uint(type(item) == "table" and item.id or item, what, 2) end

  --- 1.41: item `item` (an Item or its id) drawn through a compiled material: `material` a table
  --- { wgsl = text, reflection = JSON text, values = { name = number | { numbers } } or nil,
  --- textures = { [file or index] = image bytes } or nil } -- wgsl and reflection as shadewire
  --- writes them for WGSL; each texture is given after with set_material_texture -- or nil: the
  --- item's own shading again. A refusal (the item not shown or with no triangles, a reflection or
  --- value that does not fit, a library that draws no compiled materials) raises a ViewError in
  --- the library's words. Python's `View.set_material`.
  function View:set_material(item, material)
    local id = target_of(item, "set_material item")
    if material == nil then
      ok(self, self._lib.C.cadaclysm_view_set_material(self:_live("cadaclysm_view_set_material"), id, nil, nil, nil))
      return
    end
    if type(material) ~= "table" then fail("set_material: a table { wgsl, reflection, values, textures } or nil, not " .. describe(material), 2) end
    if type(material.wgsl) ~= "string" then fail("set_material: wgsl is the material's WGSL text, not " .. describe(material.wgsl), 2) end
    if type(material.reflection) ~= "string" then
      fail("set_material: a material needs its reflection (shadewire's JSON text) with its wgsl, not " .. describe(material.reflection), 2)
    end
    local values = material.values ~= nil and values_json(material.values) or nil
    ok(self, self._lib.C.cadaclysm_view_set_material(self:_live("cadaclysm_view_set_material"), id, material.wgsl, material.reflection, values))
    if material.textures ~= nil then
      if type(material.textures) ~= "table" then fail("set_material textures: a table of names to image bytes, not " .. describe(material.textures), 2) end
      for name, bytes in pairs(material.textures) do self:set_material_texture(id, name, bytes) end
    end
  end

  --- 1.41: one uniform of item `item`'s material set -- a number, or a list of numbers (3 for a
  --- colour3): its pipeline kept, only its block written. A ViewError where the item has no
  --- material, the material has no uniform `name` (the error names those it has) or it takes
  --- another count.
  function View:set_material_value(item, name, value)
    local id = target_of(item, "set_material_value item")
    if type(name) ~= "string" then fail("set_material_value: the uniform's name is a string, not " .. describe(name), 2) end
    local list = material_floats(value, "set_material_value " .. name)
    local floats = ffi.new("float[?]", math.max(#list, 1))
    for i = 1, #list do floats[i - 1] = list[i] end
    ok(self, self._lib.C.cadaclysm_view_set_material_value(self:_live("cadaclysm_view_set_material_value"), id, name, floats, #list))
  end

  --- 1.41: one texture of item `item`'s material given an encoded image (PNG, JPEG, WebP or KTX2
  --- bytes, a Lua string) by its reflection `file`, or its index (a number). A ViewError where the
  --- item has no material, the material has no such texture or the image does not decode.
  function View:set_material_texture(item, name, image)
    local id = target_of(item, "set_material_texture item")
    if type(name) == "number" then name = ("%d"):format(name) end
    if type(name) ~= "string" then fail("set_material_texture: the texture's name is a string or an index, not " .. describe(name), 2) end
    if type(image) ~= "string" then fail("set_material_texture: the image is a string of bytes, not " .. describe(image), 2) end
    local bytes = ffi.new("uint8_t[?]", math.max(#image, 1))
    ffi.copy(bytes, image, #image)
    ok(self, self._lib.C.cadaclysm_view_set_material_texture(self:_live("cadaclysm_view_set_material_texture"), id, name, bytes, #image))
  end

  --- 1.41: how many frames a resting view and an image average, at most 256: translucency (a
  --- hashed alpha) converges to the exact blend and edges are anti-aliased. 0 (the default): 16
  --- where something is translucent, one where nothing is. A ViewError above 256 or where the
  --- library draws no averaged stills.
  function View:set_samples(samples)
    ok(self, self._lib.C.cadaclysm_view_set_samples(self:_live("cadaclysm_view_set_samples"), uint(samples, "set_samples")))
  end

  --- 1.41: the frames set_samples set (0: automatic).
  function View:samples()
    return tonumber(self._lib.C.cadaclysm_view_samples(self:_live("cadaclysm_view_samples")))
  end

  M._values_json = values_json
end

--- Six floats a segment: { x0, y0, z0, x1, y1, z1, ... }.
function View:show_lines(segments, rgb)
  local s, n = carray("float", segments, "show_lines")
  if n % 6 ~= 0 then fail(("show_lines: 6 numbers a segment, not %d"):format(n), 2) end
  return self:_item(self._lib.C.cadaclysm_view_show_lines(self:_live("cadaclysm_view_show_lines"), s, n / 6, floats3(rgb, "show_lines rgb", self._lib)), nil)
end

--- Three numbers a point: { x0, y0, z0, x1, y1, z1, ... }, each drawn as a disc `size_px` device
--- pixels across (1 to 64, default 8) in `rgb` (nil: the edge colour), as one item. A point does
--- not pick; the item is framed by its points' box. The library refuses a value that is not
--- finite and a size out of range; the terminal library refuses points.
function View:show_points(positions, rgb, size_px)
  local p, n = carray("float", positions, "show_points")
  if n % 3 ~= 0 then fail(("show_points: three numbers a point, not %d"):format(n), 2) end
  if size_px == nil then size_px = 8 end
  if type(size_px) ~= "number" then fail("show_points size_px: a number, not " .. describe(size_px), 2) end
  return self:_item(self._lib.C.cadaclysm_view_show_points(self:_live("cadaclysm_view_show_points"), p, n / 3, floats3(rgb, "show_points rgb", self._lib), size_px), nil)
end

--- Sixteen numbers a rational cubic: four control points as x, y, z, w.
function View:show_curves(beziers, rgb)
  local b, n = carray("float", beziers, "show_curves")
  if n % 16 ~= 0 then fail(("show_curves: 16 numbers a curve, not %d"):format(n), 2) end
  return self:_item(self._lib.C.cadaclysm_view_show_curves(self:_live("cadaclysm_view_show_curves"), b, n / 16, floats3(rgb, "show_curves rgb", self._lib)), nil)
end

--- Kernel profiles drawn exact as their curves, in their plane at z = 0: one item, in `rgb` (nil:
--- the curve colour). `profiles`: a Profile, or a list of them. Profile i is the item's node i and a
--- pick's `segment` is the profile's own segment (1.36).
function View:show_profiles(profiles, rgb)
  local list = is_profile(profiles) and { profiles } or profiles
  if type(list) ~= "table" or (not is_profile(profiles) and getmetatable(profiles) ~= nil) then fail("show_profiles takes profiles", 2) end
  if #list == 0 then fail("show_profiles: no profiles", 2) end
  local floats, segs, counts = {}, {}, {}
  for i, p in ipairs(list) do
    if not is_profile(p) then fail("show_profiles takes profiles", 2) end
    local b, s = p:beziers(), p:bezier_segments()
    if #b ~= 16 * #s then fail(("show_profiles: profile %d: %d Bezier numbers for %d segments, not 16 each"):format(i - 1, #b, #s), 2) end
    for _, x in ipairs(b) do floats[#floats + 1] = x end
    for _, x in ipairs(s) do segs[#segs + 1] = x end
    counts[i] = #b / 16
  end
  local C = self._lib.C
  local bz = carray("double", floats, "show_profiles")
  local sg = carray("uint32_t", segs, "show_profiles")
  local cn = carray("uint32_t", counts, "show_profiles")
  return self:_item(C.cadaclysm_view_show_profiles(self:_live("cadaclysm_view_show_profiles"), bz, #segs, sg, cn, #counts,
    floats3(rgb, "show_profiles rgb", self._lib)), nil)
end

--- Kernel NurbsCurves drawn exact as their curves: one item in `rgb` (nil: the curve colour).
--- `curves`: a NurbsCurve, or a list of them. Curve i is the item's node i; a pick's `segment` is
--- the Bezier piece hit and `t` the curve parameter there (1.36).
function View:show_nurbs(curves, rgb)
  local list = is_nurbs(curves) and { curves } or curves
  if type(list) ~= "table" or (not is_nurbs(curves) and getmetatable(curves) ~= nil) then fail("show_nurbs takes NURBS curves", 2) end
  for _, c in ipairs(list) do
    if not is_nurbs(c) then fail("show_nurbs takes NURBS curves", 2) end
  end
  if #list == 0 then fail("show_nurbs: no curves", 2) end
  local degrees, counts, controls, knots = {}, {}, {}, {}
  for i, c in ipairs(list) do
    local pts, w, ks = c.control_points, c.weights, c.knots
    local what = "show_nurbs: curve " .. (i - 1) .. ": "
    if type(pts) ~= "table" or type(w) ~= "table" or type(ks) ~= "table" or type(c.degree) ~= "number" then fail(what .. "no degree, control points, weights or knots", 2) end
    if c.degree < 0 or c.degree ~= math.floor(c.degree) or c.degree > 4294967295 then fail(what .. "degree " .. tostring(c.degree) .. " is not a whole number from 0", 2) end
    if #pts == 0 then fail(what .. "no control points", 2) end
    if #w ~= #pts then fail(what .. ("%d weights for %d control points"):format(#w, #pts), 2) end
    if #ks ~= #pts + c.degree + 1 then fail(what .. ("%d knots, not %d (points + degree + 1)"):format(#ks, #pts + c.degree + 1), 2) end
    for _, p in ipairs(pts) do
      if type(p) ~= "table" or type(p[1]) ~= "number" or type(p[2]) ~= "number" or type(p[3]) ~= "number" then fail(what .. "a control point is not three numbers", 2) end
    end
    degrees[i], counts[i] = c.degree, #pts
    for j, p in ipairs(pts) do
      controls[#controls + 1], controls[#controls + 2], controls[#controls + 3], controls[#controls + 4] = p[1], p[2], p[3], w[j]
    end
    for _, k in ipairs(c.knots) do knots[#knots + 1] = k end
  end
  local d = carray("uint32_t", degrees, "show_nurbs")
  local n = carray("uint32_t", counts, "show_nurbs")
  local cp = carray("double", controls, "show_nurbs")
  local kn = carray("double", knots, "show_nurbs")
  return self:_item(self._lib.C.cadaclysm_view_show_nurbs(self:_live("cadaclysm_view_show_nurbs"), d, n, #list, cp, kn,
    floats3(rgb, "show_nurbs rgb", self._lib)), nil)
end

--- corners: twelve numbers (bottom-left, bottom-right, top-right, top-left); rgba: a string,
--- an array of bytes (a table, or a uint8_t array cdata) of w * h * 4, rows from the top.
function View:show_image(corners, rgba, w, h, opacity)
  local c, nc = carray("float", corners, "show_image corners")
  if nc ~= 12 then fail(("show_image: corners are 12 numbers, not %d"):format(nc), 2) end
  uint(w, "show_image width")
  uint(h, "show_image height")
  local need = w * h * 4
  local pixels, have
  if type(rgba) == "string" then
    pixels, have = rgba, #rgba
  elseif type(rgba) == "table" then
    pixels, have = carray("uint8_t", rgba, "show_image rgba")
    have = #rgba
  elseif type(rgba) == "cdata" and tostring(ffi.typeof(rgba)):find("%[") and not tostring(ffi.typeof(rgba)):find("%*") then
    pixels, have = rgba, ffi.sizeof(rgba)
  else
    fail("show_image: rgba is a string, a table of bytes or a uint8_t array, not " .. describe(rgba), 2)
  end
  if need ~= have then fail(("show_image: %d x %d pixels need %d bytes (w * h * 4), not %d"):format(w, h, need, have), 2) end
  local img = ffi.new("CadaclysmViewImage", { size = ffi.sizeof("CadaclysmViewImage"),
    rgba = type(pixels) == "string" and ffi.cast("const uint8_t *", pixels) or pixels,
    width = w, height = h, opacity = opacity == nil and 1 or number(opacity, "show_image opacity") })
  for k = 0, 11 do img.corners[k] = c[k] end
  local item = self._lib.C.cadaclysm_view_show_image(self:_live("cadaclysm_view_show_image"), img)
  local _ = pixels   -- held to here: the library read it in place
  return self:_item(item, nil)
end

-- ---- the camera

-- 1.10: every move takes a trailing optional viewport (default 0). Viewport 0 is the plain
-- call, as before (the library's plain calls are viewport 0's); any other the `_in` form.
-- A bad viewport is reported at the caller of the View method, not at the method.
local function viewport_of(viewport, what)
  if viewport == nil then return 0 end
  return (uint(viewport, what .. " viewport", 2))
end

function View:orbit(dx, dy, viewport)
  number(dx, "orbit dx"); number(dy, "orbit dy")
  local vp = viewport_of(viewport, "orbit")
  if vp == 0 then
    self._lib.C.cadaclysm_view_orbit(self:_live("cadaclysm_view_orbit"), dx, dy)
  else
    self._lib.C.cadaclysm_view_orbit_in(self:_live("cadaclysm_view_orbit_in"), vp, dx, dy)
  end
  void_ok(self)
end
function View:pan(dx, dy, viewport)
  number(dx, "pan dx"); number(dy, "pan dy")
  local vp = viewport_of(viewport, "pan")
  if vp == 0 then
    self._lib.C.cadaclysm_view_pan(self:_live("cadaclysm_view_pan"), dx, dy)
  else
    self._lib.C.cadaclysm_view_pan_in(self:_live("cadaclysm_view_pan_in"), vp, dx, dy)
  end
  void_ok(self)
end
function View:zoom(steps, viewport)
  number(steps, "zoom steps")
  local vp = viewport_of(viewport, "zoom")
  if vp == 0 then
    self._lib.C.cadaclysm_view_zoom(self:_live("cadaclysm_view_zoom"), steps)
  else
    self._lib.C.cadaclysm_view_zoom_in(self:_live("cadaclysm_view_zoom_in"), vp, steps)
  end
  void_ok(self)
end
function View:look(dx, dy, viewport)
  number(dx, "look dx"); number(dy, "look dy")
  local vp = viewport_of(viewport, "look")
  if vp == 0 then
    self._lib.C.cadaclysm_view_look(self:_live("cadaclysm_view_look"), dx, dy)
  else
    self._lib.C.cadaclysm_view_look_in(self:_live("cadaclysm_view_look_in"), vp, dx, dy)
  end
  void_ok(self)
end
function View:dolly(ratio, viewport)
  number(ratio, "dolly ratio")
  local vp = viewport_of(viewport, "dolly")
  if vp == 0 then
    self._lib.C.cadaclysm_view_dolly(self:_live("cadaclysm_view_dolly"), ratio)
  else
    self._lib.C.cadaclysm_view_dolly_in(self:_live("cadaclysm_view_dolly_in"), vp, ratio)
  end
  void_ok(self)
end
function View:set_orthographic(on)
  self._lib.C.cadaclysm_view_set_orthographic(self:_live("cadaclysm_view_set_orthographic"), on ~= false)
  void_ok(self)
end
--- Whether a double click frames what it hit (off by default: it is a pick answered with
--- `clicks` 2 and the camera stays). Applies where the view takes the pick itself (its own
--- window, pump, run); a host reading picks frames if it chooses.
function View:set_double_click_frames(on)
  self._lib.C.cadaclysm_view_set_double_click_frames(self:_live("cadaclysm_view_set_double_click_frames"), on and true or false)
  void_ok(self)
end
--- Moves the orbit point to `point` ({x, y, z}, as a pick's `point`): the eye keeps its direction
--- and distance from it, so the camera moves sideways and does not turn. Leaves fly mode. Other
--- than three numbers is refused before the call; the library refuses a point that is not
--- finite, or while viewports are set, with its own reason.
function View:focus(point)
  if point == nil then fail("focus: 3 numbers, not nil", 2) end
  local at = exactly("float", point, 3, "focus")
  ok(self, self._lib.C.cadaclysm_view_focus(self:_live("cadaclysm_view_focus"), at))
end
--- How a left drag moves the camera: "orbit" (about the target) or "fly" (the view turns about
--- the eye). A fly key (W, A, S, D, E, Q) sent through `input` enters fly mode and it stays after
--- the key is let go; Tab toggles it; frame, standard and focus leave it.
function View:navigation()
  return self._lib.C.cadaclysm_view_navigation(self:_live("cadaclysm_view_navigation")) == NAVIGATION_FLY and "fly" or "orbit"
end
function View:standard(name, viewport)
  local which = name_of(STANDARD, name, "standard view")
  local vp = viewport_of(viewport, "standard")
  if vp == 0 then
    ok(self, self._lib.C.cadaclysm_view_standard(self:_live("cadaclysm_view_standard"), which))
  else
    ok(self, self._lib.C.cadaclysm_view_standard_in(self:_live("cadaclysm_view_standard_in"), vp, which))
  end
end
--- Fit the camera (of `viewport`, default 0) to everything shown.
function View:frame(viewport)
  local vp = viewport_of(viewport, "frame")
  if vp == 0 then
    ok(self, self._lib.C.cadaclysm_view_frame(self:_live("cadaclysm_view_frame"), 0))
  else
    ok(self, self._lib.C.cadaclysm_view_frame_in(self:_live("cadaclysm_view_frame_in"), vp, 0))
  end
end

-- The fields of CadaclysmViewViewportCamera that are arrays, with their lengths, and its numbers.
local CAMERA_ARRAYS = {
  { "view", 16 }, { "projection", 16 }, { "eye", 3 }, { "target", 3 },
  { "axis_view", 3 }, { "axis_right", 3 }, { "axis_up", 3 },
}
local CAMERA_NUMBERS = { "distance", "yaw", "pitch", "speed", "radius", "height" }

--- Viewport `viewport`'s camera (default 0; with no viewports set, the built-in orbit camera):
--- { kind = "orbit"|"fly"|"ortho"|"fixed", rect = {x, y, w, h}, view = 16, projection = 16,
--- eye, target, distance, yaw, pitch, orthographic (a boolean), speed, radius, height,
--- axis_view, axis_right, axis_up }, arrays 1-based, matrices column-major. set_camera takes it back.
--- 1.40: and `up`, the screen up of unit length, as look_of reads it (absent where the library
--- refuses look_of, as the render view library does).
function View:camera(viewport)
  local vp = viewport == nil and 0 or uint(viewport, "camera viewport")
  local out = ffi.new("CadaclysmViewViewportCamera", { size = ffi.sizeof("CadaclysmViewViewportCamera") })
  ok(self, self._lib.C.cadaclysm_view_viewport_camera(self:_live("cadaclysm_view_viewport_camera"), vp, out))
  local c = {
    kind = CAMERA_KINDS._list[out.kind + 1] or out.kind,
    rect = { out.rect[0], out.rect[1], out.rect[2], out.rect[3] },
    orthographic = out.orthographic ~= 0,
  }
  for _, f in ipairs(CAMERA_ARRAYS) do
    local name, n = f[1], f[2]
    local a = {}
    for k = 0, n - 1 do a[k + 1] = out[name][k] end
    c[name] = a
  end
  for _, name in ipairs(CAMERA_NUMBERS) do c[name] = out[name] end
  local e, t, u = ffi.new("double[3]"), ffi.new("double[3]"), ffi.new("float[3]")
  if self._lib.C.cadaclysm_view_looking_at(self:_live("cadaclysm_view_looking_at"), vp, e, t, u) then
    c.up = { u[0], u[1], u[2] }
  end
  return c
end

--- Viewport `viewport`'s camera (default 0) as the look-at set_camera takes it (1.40): three
--- tables -- eye, target (world) and up (unit) -- an orbit camera's target, a fly camera's point
--- ahead, an ortho camera's centre. Raises past the last viewport.
function View:look_of(viewport)
  local vp = viewport == nil and 0 or uint(viewport, "look_of viewport")
  local e, t, u = ffi.new("double[3]"), ffi.new("double[3]"), ffi.new("float[3]")
  ok(self, self._lib.C.cadaclysm_view_looking_at(self:_live("cadaclysm_view_looking_at"), vp, e, t, u))
  return { e[0], e[1], e[2] }, { t[0], t[1], t[2] }, { u[0], u[1], u[2] }
end

--- Where world point `point` (three numbers) is on viewport `viewport` (default 0; 1.44): x, y in
--- physical pixels from the viewport's top left, y down -- the pixel `pick(x, y, viewport)` reads at
--- the point -- as the next frame draws it. Not clipped to the viewport; nil behind the eye. A
--- viewport past the last or a point not finite is the library's refusal.
function View:project(point, viewport)
  local p = exactly("double", point, 3, "project point")
  if p == nil then fail("project: a point of three numbers, not nil", 2) end
  local vp = viewport == nil and 0 or uint(viewport, "project viewport")
  local out = ffi.new("double[2]")
  ok(self, self._lib.C.cadaclysm_view_project_in(self:_live("cadaclysm_view_project_in"), vp, p, out))
  if out[0] ~= out[0] or out[1] ~= out[1] then return nil end
  return out[0], out[1]
end

--- Gives viewport `viewport` a camera from table `t` (as `camera` returns it): `kind` by name;
--- an ortho camera's basis is `axis_view`, `axis_right`, `axis_up`; a fixed camera's `view`,
--- `projection` and `eye`. Any other field may be left out (zero: the library's default).
--- `rect` is not read (`viewport_rects` moves a viewport).
---
--- 1.40: `set_camera(eye, target, up, viewport)` -- a table of three numbers first -- puts
--- viewport `viewport`'s (default 0) camera at `eye` looking at `target` (world), keeping its
--- projection: an orbit camera orbits `target` at the eye's distance, its up the scene's; a fly
--- camera stands at `eye`; `up` (three numbers; nil: the scene's up) is read by an ortho camera
--- only. `eye` on `target`, a value not finite, a fixed camera or no such viewport is the
--- library's refusal. look_of reads it back.
function View:set_camera(viewport, t, up, vp)
  if type(viewport) == "table" then
    local eye = exactly("double", viewport, 3, "set_camera eye")
    local target = exactly("double", t, 3, "set_camera target")
    if target == nil then fail("set_camera: a target, three numbers", 2) end
    local u = exactly("float", up, 3, "set_camera up")
    ok(self, self._lib.C.cadaclysm_view_look_at(self:_live("cadaclysm_view_look_at"),
      vp == nil and 0 or uint(vp, "set_camera viewport"), eye, target, u))
    return
  end
  uint(viewport, "set_camera viewport")
  if type(t) ~= "table" then fail("set_camera: a camera table, not " .. describe(t), 2) end
  local raw = ffi.new("CadaclysmViewViewportCamera", { size = ffi.sizeof("CadaclysmViewViewportCamera") })
  raw.kind = name_of(CAMERA_KINDS, t.kind, "camera kind")
  for _, f in ipairs(CAMERA_ARRAYS) do
    local name, n = f[1], f[2]
    local a = exactly("float", t[name], n, "camera " .. name)
    if a then for k = 0, n - 1 do raw[name][k] = a[k] end end
  end
  for _, name in ipairs(CAMERA_NUMBERS) do
    if t[name] ~= nil then raw[name] = number(t[name], "camera " .. name) end
  end
  local o = t.orthographic
  raw.orthographic = (o == true or (type(o) == "number" and o ~= 0)) and 1 or 0
  ok(self, self._lib.C.cadaclysm_view_set_viewport_camera(self:_live("cadaclysm_view_set_viewport_camera"), viewport, raw))
end

--- Moves the viewports: one { x, y, w, h } (physical pixels) per viewport set, their cameras kept.
function View:set_viewport_rects(rects)
  table_of(rects, "viewport_rects")
  local flat = {}
  for i, r in ipairs(rects) do
    if type(r) ~= "table" or #r ~= 4 then fail(("viewport_rects: rect %d is { x, y, w, h }, not %s"):format(i, describe(r)), 2) end
    for k = 1, 4 do flat[#flat + 1] = uint(r[k], ("viewport_rects: rect %d's %s"):format(i, ({ "x", "y", "w", "h" })[k]), 1) end
  end
  local a = carray("uint32_t", flat, "viewport_rects")
  ok(self, self._lib.C.cadaclysm_view_set_viewport_rects(self:_live("cadaclysm_view_set_viewport_rects"), a, #rects))
end

--- Turns viewport `viewport`'s camera to look along `direction` (world); `up`, an ortho
--- camera's screen up, defaults to +Z (+Y for a look along Z). True, or raises with the library's reason.
function View:aim(viewport, direction, up)
  uint(viewport, "aim viewport")
  local d = vector(direction, 3, "aim direction")
  local u = up ~= nil and vector(up, 3, "aim up") or nil
  ok(self, self._lib.C.cadaclysm_view_aim(self:_live("cadaclysm_view_aim"), viewport, d, u))
  return true
end

--- The point (world) Alt and the left button orbit viewport `viewport` about; nil: its own target again.
function View:set_pivot(viewport, point)
  uint(viewport, "pivot viewport")
  local p = point ~= nil and vector(point, 3, "pivot point") or nil
  ok(self, self._lib.C.cadaclysm_view_set_pivot(self:_live("cadaclysm_view_set_pivot"), viewport, p))
end

--- A click's most travel (`px`, physical pixels) and longest press (`ms`; 0: no limit) for `input` to pick.
function View:set_tap(px, ms)
  number(px, "tap px"); number(ms, "tap ms")
  ok(self, self._lib.C.cadaclysm_view_set_tap(self:_live("cadaclysm_view_set_tap"), px, ms))
end

--- { { rect = {x, y, w, h}, view = 16, projection = 16, eye = 3, grid = "none"|"top"|"front"|"right",
--- layer_mask = the user layers drawn, bit n for layer n (Item:user_layer; every layer when absent) }, ... },
--- matrices column-major. An empty list clears them (the view draws one pane again), as Python's does.
function View:set_viewports(list)
  table_of(list, "viewports")
  local p = self:_live("cadaclysm_view_set_viewports")
  if #list == 0 then
    ok(self, self._lib.C.cadaclysm_view_set_viewports(p, nil, 0))
    return
  end
  local raw = ffi.new("CadaclysmViewViewport[?]", #list)
  for i, v in ipairs(list) do
    if type(v) ~= "table" then fail(("viewports: pane %d is a table, not %s"):format(i, describe(v)), 2) end
    local slot = raw[i - 1]
    slot.size = ffi.sizeof("CadaclysmViewViewport")
    local rect = exactly("uint32_t", v.rect, 4, "viewport rect")
    local view = exactly("float", v.view, 16, "viewport view")
    local projection = exactly("float", v.projection, 16, "viewport projection")
    local eye = exactly("float", v.eye, 3, "viewport eye")
    if not (rect and view and projection and eye) then fail("viewports: each pane needs rect, view, projection and eye", 2) end
    for k = 0, 3 do slot.rect[k] = rect[k] end
    for k = 0, 15 do slot.view[k] = view[k]; slot.projection[k] = projection[k] end
    for k = 0, 2 do slot.eye[k] = eye[k] end
    slot.grid = name_of(GRIDS, v.grid or "none", "grid")
    if v.layer_mask ~= nil then number(v.layer_mask, "viewport layer_mask") end
    slot.layer_mask = v.layer_mask or 0xFFFFFFFF -- every user layer
  end
  ok(self, self._lib.C.cadaclysm_view_set_viewports(p, raw, #list))
end
function View:set_layer(name, on)
  local which = name_of(LAYERS, name, "layer")
  ok(self, self._lib.C.cadaclysm_view_set_layer(self:_live("cadaclysm_view_set_layer"), which, on ~= false))
end
--- User layer `layer`, 0..31, on or off in every viewport (all start on); see Item:user_layer.
--- A layer past 31 is refused.
function View:set_user_layer(layer, on)
  number(layer, "user_layer layer")
  ok(self, self._lib.C.cadaclysm_view_set_user_layer(self:_live("cadaclysm_view_set_user_layer"), layer, on ~= false))
end
--- Text shown as one item (cadaclysm_view_show_text): a label anchored to `at`, or world text
--- (`opts.mode = "world"`) in the plane of `opts.right` and `opts.up` through `at`. `opts`: mode
--- ("label"/"world"), size, colour, align (nine names, "centre"/"center"), offset {x, y}, box
--- (a colour, or 3-4 numbers), padding, on_top, font (from load_font), right, up.
function View:show_text(text, at, opts)
  opts = opts or {}
  local s = text_of(text)
  local lib = self._lib
  local t = ffi.new("CadaclysmViewText")
  t.size = ffi.sizeof("CadaclysmViewText")
  t.text = s
  t.mode = name_of(TEXT_MODES, opts.mode or "label", "mode")
  local a = vector(at, 3, "show_text at")
  local size = opts.size == nil and 12 or opts.size
  local padding = opts.padding == nil and 4 or opts.padding
  local font = opts.font == nil and 0 or opts.font
  if type(size) ~= "number" or size ~= size then fail("show_text size: a number, not " .. describe(size), 2) end
  if type(padding) ~= "number" or padding ~= padding then fail("show_text padding: a number, not " .. describe(padding), 2) end
  uint(font, "show_text font")
  local offset = opts.offset ~= nil and vector(opts.offset, 2, "show_text offset") or nil
  local right = opts.right ~= nil and vector(opts.right, 3, "show_text right") or nil
  local up = opts.up ~= nil and vector(opts.up, 3, "show_text up") or nil
  local rgb = floats3(opts.colour or "white", "show_text colour", lib)
  for k = 0, 2 do t.at[k], t.rgb[k] = a[k], rgb[k] end
  if right then for k = 0, 2 do t.right[k] = right[k] end end
  if up then for k = 0, 2 do t.up[k] = up[k] end end
  t.height = size
  t.align = name_of(ALIGN, opts.align or "bottom-left", "align")
  if offset then t.offset[0], t.offset[1] = offset[0], offset[1] end
  if opts.box then local b = rgba4(opts.box, "show_text box", lib); for k = 0, 3 do t.box_rgba[k] = b[k] end end
  t.box_padding = padding
  t.on_top = opts.on_top and 1 or 0
  t.font = font
  local id = lib.C.cadaclysm_view_show_text(self:_live("cadaclysm_view_show_text"), t)
  return self:_item(id, s)   -- the item holds the string while C reads it (it copies; belt and braces)
end

-- ---- overlays (1.24): a HUD over the whole window. In a `do` block: no new main-chunk locals.
do
  --- An overlay shown: a shape, text or an image hung from an anchor of the window, drawn over
  --- everything, untouched by the camera. Every Item method works on it (remove, set_text for
  --- text, user_layer); `anchor` is the anchor it hangs from now.
  local Overlay = setmetatable({}, { __index = Item })
  Overlay.__index = Overlay
  M.Overlay = Overlay

  -- An anchor by name ("top-left", "top", "top-right", "left", "centre", "right", "bottom-left",
  -- "bottom", "bottom-right"; "_" for "-" and "center" taken too) as its CADACLYSM_VIEW_ALIGN_* code.
  local function anchor_of(anchor, what)
    local key = type(anchor) == "string" and anchor:gsub("_", "-") or anchor
    local n = type(key) == "string" and ALIGN[key]
    if not n then fail(("%s anchor %s: one of %s"):format(what, describe(anchor), table.concat(ALIGN._list, ", ")), 3) end
    return n, key == "center" and "centre" or key
  end

  local function overlay(self, id, anchor, shown)
    local item = self:_item(id, shown)
    item.anchor = anchor
    return setmetatable(item, Overlay)
  end

  --- A 2D shape over the window, in pixels (one profile unit a pixel, y up), its origin hung
  --- `x`, `y` pixels inward from `anchor` (x away from the left edge for the left column and from
  --- the right edge for the right one; y down from the top for the top row and up from the bottom
  --- for the bottom one). `shape`: a blacksmith Profile, a list of them (one overlay, filled
  --- together by the even-odd rule), or Beziers (sixteen numbers each, a profile's `beziers()`).
  --- `opts`: fill (a colour, or "none"), stroke (a colour, or "none"), stroke_width (1), order (0).
  --- A profile is a sketch, so it draws as its outline by default: the stroke is `stroke` where
  --- given, else the profile's own colour, else white; the fill only where `fill` is given -- a
  --- panel needs one. Fill only is a `fill` and `stroke = "none"`; neither a fill nor a stroke is
  --- refused. A click on it picks it (`pick.overlay`), nothing beneath.
  function View:show_overlay(shape, anchor, x, y, opts)
    opts = opts or {}
    local lib = self._lib
    local code, name = anchor_of(anchor, "show_overlay")
    local flat, own = shape, nil
    if is_profile(shape) or (type(shape) == "table" and is_profile(shape[1])) then
      local list = is_profile(shape) and { shape } or shape
      flat = {}
      for i, p in ipairs(list) do
        if not is_profile(p) then fail(("show_overlay: item %d is %s, not a Profile"):format(i, describe(p)), 2) end
        for _, v in ipairs(p:beziers()) do flat[#flat + 1] = v end
        if own == nil then own = p.colour end
      end
    end
    local b, n = carray("float", flat, "show_overlay")
    if n == 0 or n % 16 ~= 0 then fail(("show_overlay: 16 numbers a curve, at least one, not %d"):format(n), 2) end
    local function none(c) return type(c) == "string" and c:lower():match("^%s*none%s*$") ~= nil end
    local stroke
    if none(opts.stroke) then
      stroke = nil
    elseif opts.stroke ~= nil then
      stroke = rgba4(opts.stroke, "show_overlay stroke", lib)
    elseif own ~= nil then
      stroke = ffi.new("float[4]", own[1], own[2], own[3], 1)
    else
      stroke = ffi.new("float[4]", 1, 1, 1, 1)
    end
    local fill
    if opts.fill ~= nil and not none(opts.fill) then
      fill = rgba4(opts.fill, "show_overlay fill", lib)
    end
    if fill == nil and stroke == nil then fail("show_overlay: neither a fill nor a stroke", 2) end
    local width = opts.stroke_width == nil and 1 or number(opts.stroke_width, "show_overlay stroke_width")
    local order = opts.order == nil and 0 or number(opts.order, "show_overlay order")
    local o = ffi.new("CadaclysmViewOverlay")
    o.size, o.anchor, o.beziers, o.curve_count = ffi.sizeof("CadaclysmViewOverlay"), code, b, n / 16
    o.order = order
    o.offset[0], o.offset[1] = number(x or 0, "show_overlay x"), number(y or 0, "show_overlay y")
    if fill ~= nil then o.has_fill = 1; for k = 0, 3 do o.fill_rgba[k] = fill[k] end end
    if stroke ~= nil then o.has_stroke = 1; for k = 0, 3 do o.stroke_rgba[k] = stroke[k] end end
    o.stroke_width = width
    local id = lib.C.cadaclysm_view_show_overlay(self:_live("cadaclysm_view_show_overlay"), o)
    local _ = b   -- held to here: the library read it in place
    return overlay(self, id, name, shape)
  end

  --- Text over the window: its box hangs from `anchor` by the same point (its top-right corner
  --- for "top-right"), `x`, `y` pixels inward -- the box's padding included where it has one.
  --- `opts`: size (12), colour ("white"), box, padding (4), font, order (0), as show_text's in pixels.
  --- `set_text` changes it cheaply (a frame counter).
  function View:show_overlay_text(text, anchor, x, y, opts)
    opts = opts or {}
    local lib = self._lib
    local s = text_of(text)
    local code, name = anchor_of(anchor, "show_overlay_text")
    local t = ffi.new("CadaclysmViewText")
    t.size, t.text, t.mode = ffi.sizeof("CadaclysmViewText"), s, 2   -- CADACLYSM_VIEW_TEXT_SCREEN
    t.height = opts.size == nil and 12 or number(opts.size, "show_overlay_text size")
    local rgb = floats3(opts.colour or "white", "show_overlay_text colour", lib)
    for k = 0, 2 do t.rgb[k] = rgb[k] end
    t.align = code
    t.offset[0], t.offset[1] = number(x or 0, "show_overlay_text x"), number(y or 0, "show_overlay_text y")
    if opts.box then local bx = rgba4(opts.box, "show_overlay_text box", lib); for k = 0, 3 do t.box_rgba[k] = bx[k] end end
    t.box_padding = opts.padding == nil and 4 or number(opts.padding, "show_overlay_text padding")
    t.on_top = 1
    t.font = opts.font == nil and 0 or uint(opts.font, "show_overlay_text font")
    t.order = opts.order == nil and 0 or number(opts.order, "show_overlay_text order")
    return overlay(self, lib.C.cadaclysm_view_show_text(self:_live("cadaclysm_view_show_text"), t), name, s)
  end

  --- An image over the window: `rgba` (a string, a table of bytes or a uint8_t array of
  --- w * h * 4, rows from the top, straight alpha), its box hanging from `anchor` by the same
  --- point, `x`, `y` pixels inward. `opts`: draw_width, draw_height (0: its own size), opacity
  --- (more than 0, at most 1), order (0).
  function View:show_overlay_image(rgba, w, h, anchor, x, y, opts)
    opts = opts or {}
    uint(w, "show_overlay_image width")
    uint(h, "show_overlay_image height")
    local code, name = anchor_of(anchor, "show_overlay_image")
    local need, pixels, have = w * h * 4, nil, nil
    if type(rgba) == "string" then
      pixels, have = rgba, #rgba
    elseif type(rgba) == "table" then
      pixels = carray("uint8_t", rgba, "show_overlay_image rgba")
      have = #rgba
    elseif type(rgba) == "cdata" and tostring(ffi.typeof(rgba)):find("%[") and not tostring(ffi.typeof(rgba)):find("%*") then
      pixels, have = rgba, ffi.sizeof(rgba)
    else
      fail("show_overlay_image: rgba is a string, a table of bytes or a uint8_t array, not " .. describe(rgba), 2)
    end
    if need ~= have then fail(("show_overlay_image: %d x %d pixels need %d bytes (w * h * 4), not %d"):format(w, h, need, have), 2) end
    local opacity = opts.opacity == nil and 1 or number(opts.opacity, "show_overlay_image opacity")
    if not (opacity > 0) then fail(("show_overlay_image: opacity %s: more than 0, at most 1 (0 would be the library's 1)"):format(tostring(opacity)), 2) end
    local img = ffi.new("CadaclysmViewOverlayImage")
    img.size, img.anchor = ffi.sizeof("CadaclysmViewOverlayImage"), code
    img.rgba = type(pixels) == "string" and ffi.cast("const uint8_t *", pixels) or pixels
    img.width, img.height = w, h
    img.offset[0], img.offset[1] = number(x or 0, "show_overlay_image x"), number(y or 0, "show_overlay_image y")
    img.extent[0] = opts.draw_width == nil and 0 or number(opts.draw_width, "show_overlay_image draw_width")
    img.extent[1] = opts.draw_height == nil and 0 or number(opts.draw_height, "show_overlay_image draw_height")
    img.opacity = opacity
    img.order = opts.order == nil and 0 or number(opts.order, "show_overlay_image order")
    local id = self._lib.C.cadaclysm_view_show_overlay_image(self:_live("cadaclysm_view_show_overlay_image"), img)
    local _ = pixels   -- held to here: the library copied it
    return overlay(self, id, name, nil)
  end

  --- 1.45: a colour scale over the window (OCCT's AIS_ColorScale): `opts.ramp`'s bar ("rainbow"), `range[1]` at its
  --- bottom and `range[2]` at its top (a FeMesh's `range`), `opts.labels` values beside it (2 to 64; nil: 5, or a
  --- value at each step's end with `opts.bands`, the bar in that many even steps, up to 256, as a banded
  --- show_fe_mesh's), `opts.title` over it, white on a dark box hung `x`, `y` pixels inward from `anchor`
  --- ("top-right"); `opts.bar` its { width, height } ({ 18, 200 }) and `opts.text_size` the text's height (12), in
  --- pixels; `opts.order` as an overlay's. An Overlay: moved and removed as one. The library refuses where it draws no overlay images (the terminal).
  function View:show_colour_scale(range, anchor, x, y, opts)
    opts = opts or {}
    local what = "show_colour_scale"
    local code, name = anchor_of(anchor or "top-right", what)
    local s = ffi.new("CadaclysmViewColourScale")
    s.size, s.ramp, s.anchor = ffi.sizeof("CadaclysmViewColourScale"), M._ramp_of(opts.ramp or "rainbow", what), code
    local r = vector(range, 2, what .. " range")
    s.range[0], s.range[1] = r[0], r[1]
    s.labels = opts.labels == nil and 0 or uint(opts.labels, what .. " labels")
    s.bands = opts.bands == nil and 0 or uint(opts.bands, what .. " bands")
    s.offset[0], s.offset[1] = number(x or 0, what .. " x"), number(y or 0, what .. " y")
    local bar = exactly("float", opts.bar or { 18, 200 }, 2, what .. " bar")
    s.bar[0], s.bar[1] = bar[0], bar[1]
    s.text_height = opts.text_size == nil and 12 or number(opts.text_size, what .. " text_size")
    s.order = opts.order == nil and 0 or number(opts.order, what .. " order")
    local title = opts.title ~= nil and text_of(opts.title) or nil
    s.title = title
    local id = self._lib.C.cadaclysm_view_show_colour_scale(self:_live("cadaclysm_view_show_colour_scale"), s)
    local _ = title   -- held to here: the library copied it
    return overlay(self, id, name, nil)
  end

  --- The view cube's faces by name (CADACLYSM_VIEW_CUBE_*, 1.45): a pick over the cube answers one in `face`;
  --- View:aim_cube_face takes one.
  local CUBE_FACES = { top = 1, bottom = 2, front = 3, back = 4, right = 5, left = 6 }
  local CUBE_FACE_LIST = { "top", "bottom", "front", "back", "right", "left" }
  M.CUBE_FACES = CUBE_FACES

  -- show_view_cube's and show_trihedron's CadaclysmViewOrientation, and the anchor's name.
  local function orientation(what, anchor, x, y, opts)
    opts = opts or {}
    local code, name = anchor_of(anchor, what)
    local s = ffi.new("CadaclysmViewOrientation")
    s.size, s.anchor = ffi.sizeof("CadaclysmViewOrientation"), code
    s.offset[0], s.offset[1] = number(x or 0, what .. " x"), number(y or 0, what .. " y")
    s.side = opts.side == nil and 0 or number(opts.side, what .. " side")
    s.order = opts.order == nil and 0 or number(opts.order, what .. " order")
    return s, name
  end

  --- 1.45: a view cube over the window (OCCT's AIS_ViewCube): a cube in the world's axes, each face named, turning
  --- with the camera, `opts.side` pixels square (nil: 96) hung `x`, `y` pixels inward from `anchor` ("top-right"),
  --- `opts.order` as an overlay's. A pick over one of its faces answers the cube's id with `overlay` true and `face`
  --- the face's number (M.CUBE_FACES; pass it to View:aim_cube_face); beside its faces a pick goes through. An
  --- Overlay: moved and removed as one. The library refuses where it draws no overlay images (the terminal).
  function View:show_view_cube(anchor, x, y, opts)
    local s, name = orientation("show_view_cube", anchor or "top-right", x, y, opts)
    local id = self._lib.C.cadaclysm_view_show_view_cube(self:_live("cadaclysm_view_show_view_cube"), s)
    return overlay(self, id, name, nil)
  end

  --- 1.45: the world's axes over the window (OCCT's AIS_Trihedron as a corner widget): X red, Y green, Z blue,
  --- turning with the camera, `opts.side` pixels square (nil: 80) hung `x`, `y` pixels inward from `anchor`
  --- ("bottom-left"). A pick goes through it. An Overlay. The library refuses where it draws no overlay images.
  function View:show_trihedron(anchor, x, y, opts)
    local s, name = orientation("show_trihedron", anchor or "bottom-left", x, y, opts)
    local id = self._lib.C.cadaclysm_view_show_trihedron(self:_live("cadaclysm_view_show_trihedron"), s)
    return overlay(self, id, name, nil)
  end

  --- 1.45: viewport 0's camera turned to look square into view cube face `face` -- a name of M.CUBE_FACES or the
  --- number a pick over the cube answered. An unknown name is refused here; a number past the six or a camera that
  --- cannot be aimed (a fixed one) by the library.
  function View:aim_cube_face(face)
    local n = face
    if type(face) == "string" then
      n = CUBE_FACES[face]
      if n == nil then fail(("aim_cube_face: face %s: one of %s"):format(describe(face), table.concat(CUBE_FACE_LIST, ", ")), 2) end
    end
    ok(self, self._lib.C.cadaclysm_view_aim_cube_face(self:_live("cadaclysm_view_aim_cube_face"), uint(n, "aim_cube_face face")))
  end

  --- Moved to `x`, `y` pixels inward from its anchor -- or from `anchor` instead, which it then
  --- hangs from (cadaclysm_view_move_overlay): cheap, for a HUD element that moves every frame.
  function Overlay:move_to(x, y, anchor)
    local code, name = anchor_of(anchor or self.anchor, "move_to")
    local view = self.view
    if not view._lib.C.cadaclysm_view_move_overlay(view:_live("cadaclysm_view_move_overlay"), self.id, code,
        number(x, "move_to x"), number(y, "move_to y")) then
      failure(view._lib, 2)
    end
    self.anchor = name
  end
end

--- The clear colour: text ("#rgb", "#rrggbb", a CSS colour name) or three numbers in 0..1.
function View:set_background(rgb)
  if rgb == nil then fail("background: 3 numbers, not nil", 2) end
  local c = floats3(rgb, "background", self._lib)
  self._lib.C.cadaclysm_view_set_background(self:_live("cadaclysm_view_set_background"), c)
  void_ok(self)
end
--- "exact" or "triangles": how surfaces are drawn (`set_surfaces` sets it).
function View:surfaces()
  return self._lib.C.cadaclysm_view_surfaces(self:_live("cadaclysm_view_surfaces")) == 1 and "triangles" or "exact"
end
--- Sets how surfaces are drawn: "exact" or "triangles".
function View:set_surfaces(name)
  ok(self, self._lib.C.cadaclysm_view_set_surfaces(self:_live("cadaclysm_view_set_surfaces"), name_of(SURFACES, name, "surfaces")))
end
--- "headlight" or "studio": how plain parts are lit, as Python's View.lighting -- the headlight
--- (the default) brightens whatever faces the camera; studio is a key light fixed above the scene
--- with an ambient and a camera fill. `set_lighting` sets it.
function View:lighting()
  return self._lib.C.cadaclysm_view_lighting(self:_live("cadaclysm_view_lighting")) == 1 and "studio" or "headlight"
end
--- Sets how plain parts are lit: "headlight" or "studio"; another name is refused before C.
function View:set_lighting(name)
  ok(self, self._lib.C.cadaclysm_view_set_lighting(self:_live("cadaclysm_view_set_lighting"), name_of(LIGHTING, name, "lighting")))
end
--- How many items are shown (1.37): every one a `show` call returned and `Item:remove` has not
--- taken, overlays included. What `Item:show_pmi` draws is its scene's, not counted. Python's
--- `View.item_count`.
function View:item_count()
  local n = self._lib.C.cadaclysm_view_item_count(self:_live("cadaclysm_view_item_count"))
  if n == 0 then void_ok(self) end
  return n
end
--- The items shown (1.37), in drawing order -- the scene's items in show order, then the
--- overlays -- as a list of the `Item`s `show` returned (an item shown by another route is made
--- for its id). Read as a count then a list, and read again if the count grew in between.
--- Python's `View.items`.
function View:items()
  local C = self._lib.C
  local p = self:_live("cadaclysm_view_items")
  while true do
    local n = C.cadaclysm_view_item_count(p)
    if n == 0 then void_ok(self) end
    local ids = ffi.new("uint32_t[?]", n > 0 and n or 1)
    local total = C.cadaclysm_view_items(p, ids, n)
    if total == 0 then void_ok(self) end
    if total <= n then
      local list = {}
      for i = 1, total do
        local id = ids[i - 1]
        list[i] = self._items[id] or self:_item(id)
      end
      return list
    end
  end
end
--- Takes every item away in one call (1.44), overlays too: a fresh start -- the next item shown
--- is framed as a new view's first. The camera, style, lighting and viewports stay.
function View:clear()
  ok(self, self._lib.C.cadaclysm_view_clear(self:_live("cadaclysm_view_clear")))
  for _, item in pairs(self._items) do item.shown = nil end
  self._items = {}
end
--- Lays the ground grid out (1.37), as the web View's `setGrid`: `options.axes` marks the two
--- lines through the world origin (default false); `options.step` is a fixed step between
--- lines in model units, `options.extent` a fixed half-width -- with one, the grid is the
--- world's: centred on the origin, on the world's floor, never moved by editing or animating
--- the model -- each nil (or false) for automatic, sized to the model; `options.fit` is how an
--- automatic grid keeps up with the model: "steady" (the default; a part an animation turns
--- leaves the grid as it was), "follow" (laid again every frame) or "hold" (laid once, kept).
--- All four are set at once and the grid is laid anew. Another fit name is refused before C; the
--- library refuses a step or extent that is negative, not finite or past a float. Python's
--- `View.set_grid`.
function View:set_grid(options)
  if options == nil then options = {} end
  if type(options) ~= "table" then fail("set_grid: a table of axes, step, extent and fit, not " .. describe(options), 2) end
  local fit = options.fit
  if fit == nil then fit = "steady" end
  local how = name_of(GRID_FIT, fit, "set_grid fit")
  local step, extent = options.step, options.extent
  step = (step == nil or step == false) and 0 or number(step, "set_grid step")
  extent = (extent == nil or extent == false) and 0 or number(extent, "set_grid extent")
  ok(self, self._lib.C.cadaclysm_view_set_grid_style(self:_live("cadaclysm_view_set_grid_style"),
    options.axes and 1 or 0, step, extent, how))
end
--- Whether parts whose material has a base-colour texture (a glTF's, Node:material()) draw it --
--- true, the default -- or draw in their colour, as every CAD part does (1.33), as Python's
--- View.textures. The terminal and render-view libraries draw colours either way.
function View:textures()
  return self._lib.C.cadaclysm_view_textures(self:_live("cadaclysm_view_textures")) == true
end
--- Sets whether textured parts draw their texture (true) or their colour (false).
function View:set_textures(on)
  ok(self, self._lib.C.cadaclysm_view_set_textures(self:_live("cadaclysm_view_set_textures"), on and true or false))
end
--- How every "dashed" item's hidden lines and points look, view-wide: `t.dash` and `t.gap`
--- in points (6, 4), `t.dim` the coverage kept (0.5), `t.colour` one colour for all of them
--- (text or three numbers; nil: each line's own). Every key is optional. `false` sets the
--- default back. `occluded_style()` reads the style back: { dash, gap, dim, colour = nil | {r, g, b} }.
function View:set_occluded_style(t)
  local C = self._lib.C
  if t == nil then fail("set_occluded_style: a table or false", 2) end
  if t == false then
    ok(self, C.cadaclysm_view_set_occluded_style(self:_live("cadaclysm_view_set_occluded_style"), nil))
    return
  end
  if type(t) ~= "table" then fail("set_occluded_style: a table or false", 2) end
  local s = ffi.new("CadaclysmViewOccludedStyle", { size = ffi.sizeof("CadaclysmViewOccludedStyle"),
    dash = t.dash or 6, gap = t.gap or 4, dim = t.dim or 0.5, has_colour = t.colour ~= nil and 1 or 0 })
  if t.colour ~= nil then
    local rgb = floats3(t.colour, "occluded_style colour", self._lib)
    s.colour[0], s.colour[1], s.colour[2] = rgb[0], rgb[1], rgb[2]
  end
  ok(self, C.cadaclysm_view_set_occluded_style(self:_live("cadaclysm_view_set_occluded_style"), s))
end
--- How every "dashed" item's hidden lines and points look now: { dash, gap, dim, colour = nil | {r, g, b} }.
function View:occluded_style()
  local C = self._lib.C
  local out = ffi.new("CadaclysmViewOccludedStyle", { size = ffi.sizeof("CadaclysmViewOccludedStyle") })
  ok(self, C.cadaclysm_view_occluded_style(self:_live("cadaclysm_view_occluded_style"), out))
  local colour = out.has_colour ~= 0 and { out.colour[0], out.colour[1], out.colour[2] } or nil
  return { dash = out.dash, gap = out.gap, dim = out.dim, colour = colour }
end
-- The colour every line on `layer` (CADACLYSM_VIEW_LAYER_EDGES, _CURVES or _ISOCURVES) draws
-- in: `rgb` (text or three numbers in 0..1), or with `from_part` each part's own colour.
function View:_set_line_colour(layer, rgb, from_part, what)
  if rgb == nil then fail(what .. ": a colour, not nil", 3) end
  local c = floats3(rgb, what, self._lib)
  ok(self, self._lib.C.cadaclysm_view_set_line_colour(self:_live("cadaclysm_view_set_line_colour"), layer, c, from_part and 1 or 0))
end
function View:_line_colour(layer)
  local out, part = ffi.new("float[3]"), ffi.new("uint32_t[1]")
  ok(self, self._lib.C.cadaclysm_view_line_colour(self:_live("cadaclysm_view_line_colour"), layer, out, part))
  return { colour = { out[0], out[1], out[2] }, from_part = part[0] ~= 0 }
end
--- The colour every edge draws in: `rgb` (text or three numbers in 0..1), or with `from_part`
--- true each part's own colour, brightened so an edge reads over its faces. An item's
--- Item:set_edge_colour draws over it.
function View:set_edge_colour(rgb, from_part) self:_set_line_colour(1, rgb, from_part, "set_edge_colour") end
--- The edges' colour in use: { colour = {r, g, b}, from_part }.
function View:edge_colour() return self:_line_colour(1) end
--- The colour every curve (a curves or lines item's) draws in: `rgb`, or with `from_part` each
--- part's own colour -- the default.
function View:set_curve_colour(rgb, from_part) self:_set_line_colour(2, rgb, from_part, "set_curve_colour") end
--- The curves' colour in use: { colour = {r, g, b}, from_part }.
function View:curve_colour() return self:_line_colour(2) end
--- The colour every isocurve draws in: `rgb`, or with `from_part` each part's own colour.
function View:set_isocurve_colour(rgb, from_part) self:_set_line_colour(3, rgb, from_part, "set_isocurve_colour") end
--- The isocurves' colour in use: { colour = {r, g, b}, from_part }.
function View:isocurve_colour() return self:_line_colour(3) end
function View:needs_draw() return self._lib.C.cadaclysm_view_needs_draw(self:_live("cadaclysm_view_needs_draw")) end
--- What the view has drawn (cadaclysm_view_stats, 1.25): { frames_drawn, last_frame_ms, last_gpu_ms, triangles,
--- draw_calls }. `frames_drawn` counts every frame drawn to the window and every image() rendered -- a pump or
--- draw that owes nothing adds none, so an FPS counter read from it stays right while the scene is still;
--- `last_gpu_ms` is -1 where the GPU's time cannot be measured.
function View:stats()
  local out = ffi.new("CadaclysmViewStats")
  out.size = ffi.sizeof("CadaclysmViewStats")
  ok(self, self._lib.C.cadaclysm_view_stats(self:_live("cadaclysm_view_stats"), out))
  return { frames_drawn = tonumber(out.frames_drawn), last_frame_ms = tonumber(out.last_frame_ms),
    last_gpu_ms = tonumber(out.last_gpu_ms), triangles = tonumber(out.triangles), draw_calls = tonumber(out.draw_calls) }
end

-- A hit as every pick answer carries it (Python's `_pick_dict`): the item, node and face,
-- `clicks` (2 for a double click, else 1) and `point` -- where the ray met the model, in the
-- coordinates the items were shown in -- or nil where the library read no depth (no hit to
-- place, a machining stock, the terminal library), and `overlay` (1.24): true where the item is
-- an overlay, over the pixel, so nothing of the scene beneath it was picked. Nil for no item.
-- `label`: the viewport whose label was hit (a raw -1 is none). 1.30: `segment` -- a lines item's
-- segment, a curves item's Bezier, a kernel solid's or read scene's kernel edge index; nil (a raw
-- 0xFFFFFFFF) for a face, a point, a glyph, a label or an overlay -- and `distance_px`, how far the
-- cursor was from the wire (0 for a face). 1.36: `t`, the curve parameter at the hit on a show_nurbs
-- item, nil (has_t 0) elsewhere. Omit `label`, `segment`, `distance`, `has_t` and `t` only for a 64-byte
-- CadaclysmViewPick (its own fields are read); the event's 40-byte pick has none, so the event path
-- passes its tail's.
local function pick_of(raw, label, segment, distance, has_t, t)
  if label == nil then label, segment, distance, has_t, t = raw.viewport_label, raw.segment, raw.distance_px, raw.has_t, raw.t end
  if raw.item == 0 and label < 0 then return nil end
  return { item = raw.item, node = raw.node, face = raw.face, clicks = raw.clicks,
    point = raw.has_point ~= 0 and { raw.point[0], raw.point[1], raw.point[2] } or nil,
    overlay = raw.overlay ~= 0, viewport_label = label >= 0 and label or nil,
    segment = segment ~= 0xFFFFFFFF and segment or nil, distance_px = distance,
    t = has_t ~= 0 and t or nil }
end
-- A pick buffer for the library to fill: its size set, "no label hit" and "no segment" until it writes them.
function View._new_pick()
  return ffi.new("CadaclysmViewPick", { size = ffi.sizeof("CadaclysmViewPick"), viewport_label = -1, segment = 0xFFFFFFFF })
end

--- What is under pixel (x, y) of `viewport` (default 0): { item, node, face, clicks, point, overlay, viewport_label }, or nil for nothing.
--- `viewport_label` (1.28) is the viewport whose label (set_viewport_label) was hit -- `item` is then 0 -- else nil.
--- A view never drawn is drawn first: the library answers a pick from the frame it has drawn.
--- A failure other than "no answer yet" raises at once with the library's own message.
function View:pick(x, y, viewport)
  uint(x, "pick x"); uint(y, "pick y")
  viewport = viewport == nil and 0 or uint(viewport, "pick viewport")
  if not self._drawn then self:draw() end
  local p = self:_live(viewport == 0 and "cadaclysm_view_request_pick" or "cadaclysm_view_request_pick_in")
  if viewport == 0 then
    self._lib.C.cadaclysm_view_request_pick(p, x, y)
  else
    self._lib.C.cadaclysm_view_request_pick_in(p, viewport, x, y)
  end
  void_ok(self)
  local out = View._new_pick()
  local waiting = ""
  for _ = 1, 200 do
    self:draw()
    if self._lib.C.cadaclysm_view_pick_result(p, out) then return pick_of(out) end
    waiting = last_error(self._lib)
    if waiting ~= "" and waiting:sub(-14) ~= "no pick result" then fail(waiting, 2) end
    sleep_ms(10)
  end
  fail("pick: the answer never landed (" .. (waiting ~= "" and waiting or "no error reported") .. ")", 2)
end

--- The newest pick answer that has landed, without asking or waiting (Python's `last_pick`): a
--- click or tap in the view's own window (`pump` lands them as it draws), a double click's
--- (`clicks` 2), or one an `input` asked for, landed by the draws after it. nil while none has;
--- false for a click on nothing; else { item, node, face, clicks, point, overlay, viewport_label }. Each answer is read
--- once, and a newer one replaces one not read yet. A failure other than "no answer yet" raises
--- the library's own message.
function View:last_pick()
  local p = self:_live("cadaclysm_view_pick_result")
  local out = View._new_pick()
  if self._lib.C.cadaclysm_view_pick_result(p, out) then return pick_of(out) or false end
  local waiting = last_error(self._lib)
  if waiting ~= "" and waiting:sub(-14) ~= "no pick result" then fail(waiting, 2) end
  return nil
end

-- ---- snapping (view ABI 1.22) ----------------------------------------------------------------
-- A block of its own: it adds no local to the main chunk (LuaJIT allows 200).
do
  -- The CADACLYSM_VIEW_SNAP_* bits by the names set_snap takes and a snap's `kind` reports:
  -- bit n is the nth name (1.30 added "end", "intersection", "point" and "alignment").
  local SNAP_KINDS = names({ "vertex", "midpoint", "centre", "quadrant", "edge", "face", "grid", "plane",
    "end", "intersection", "point", "alignment" })
  local SNAP_ALL, SNAP_DEFAULT = 0xFFF, 0x4FF   -- CADACLYSM_VIEW_SNAP_ALL and _DEFAULT
  local SNAP_NONE = 0xFFFFFFFF   -- CadaclysmViewSnap.edge where the snap is on no edge

  -- A snap answer as Python's `_snap_dict`; nil for kind 0 (nothing snapped). `tail`: the input
  -- event whose `snap_*` fields carry what its frozen 1.22 snap (CadaclysmViewEventSnap) lacks.
  local function snap_of(raw, tail)
    if raw.kind == 0 then return nil end
    local kind = tostring(raw.kind)
    for i, n in ipairs(SNAP_KINDS._list) do
      if raw.kind == bit.lshift(1, i - 1) then kind = n break end
    end
    local label, locked, angle, count, g
    if tail then
      label, locked, angle, count, g = tail.snap_label, tail.snap_locked, tail.snap_locked_angle, tail.snap_guide_count, tail.snap_guides
    else
      label, locked, angle, count, g = raw.label, raw.locked, raw.locked_angle, raw.guide_count, raw.guides
    end
    local guides = {}
    for k = 0, math.min(count, 2) - 1 do
      guides[k + 1] = { { g[6 * k], g[6 * k + 1], g[6 * k + 2] }, { g[6 * k + 3], g[6 * k + 4], g[6 * k + 5] } }
    end
    return { kind = kind, point = { raw.point[0], raw.point[1], raw.point[2] }, item = raw.item, node = raw.node,
      face = raw.face, edge = raw.edge ~= SNAP_NONE and raw.edge or nil,
      tangent = { raw.tangent[0], raw.tangent[1], raw.tangent[2] }, axis = { raw.axis[0], raw.axis[1], raw.axis[2] },
      radius = raw.radius, distance_px = raw.distance_px, clicks = raw.clicks,
      label = ffi.string(label, 32):match("^[^%z]*"), locked_angle = locked ~= 0 and angle or nil, guides = guides }
  end
  View._snap_of = snap_of   -- the input events' block reads a SNAP event's snap with it

  --- What a snap may land on (Python's `set_snap`): "default" (or no argument: the first eight and
  --- "point"), "all", one kind's name, a list of names, or false to switch snapping off -- "vertex",
  --- "midpoint", "centre" (a circular edge's), "quadrant", "edge", "face", "grid", "plane", and (1.30)
  --- "end", "intersection", "point" (the points Item:set_snap_points gave) and "alignment".
  --- `opts.aperture_px`: how far from the cursor a point kind may lie (0, the default: the library's
  --- 10 points); `opts.marker` (default true): whether the view draws its marker at the snap. A view
  --- starts with snapping off. Once on, a mouse over a view in its own window snaps, and so does a
  --- click (`last_snap` reads them); `snap` asks one at any pixel. Where kinds compete, a corner
  --- beats the face it is on.
  function View:set_snap(kinds, opts)
    local bits = 0
    if kinds == nil or kinds == "default" then
      bits = SNAP_DEFAULT
    elseif kinds == "all" then
      bits = SNAP_ALL
    elseif kinds ~= false then
      for _, n in ipairs(type(kinds) == "table" and kinds or { kinds }) do
        bits = bit.bor(bits, bit.lshift(1, name_of(SNAP_KINDS, n, "snap kind")))
      end
    end
    if opts ~= nil and type(opts) ~= "table" then fail("set_snap options: a table, not " .. describe(opts), 2) end
    opts = opts or {}
    local aperture = opts.aperture_px == nil and 0 or number(opts.aperture_px, "set_snap aperture_px")
    local s = ffi.new("CadaclysmViewSnapSettings", { size = ffi.sizeof("CadaclysmViewSnapSettings"),
      kinds = bits, aperture_px = aperture, marker = opts.marker == false and 0 or 1 })
    ok(self, self._lib.C.cadaclysm_view_set_snap(self:_live("cadaclysm_view_set_snap"), s))
  end

  --- The snap under pixel (x, y) of `viewport` (default 0): { kind, point, item, node, face, edge,
  --- tangent, axis, radius, distance_px, clicks, label, locked_angle, guides } (1.30: `label` the
  --- point's label for a "point" snap, else the kind's name; `locked_angle` the lock's angle in
  --- radians (0..2π), else nil; `guides` the 0-2 guides drawn, each { from, to }), or nil where nothing in the kinds set_snap chose
  --- lies there -- always nil while snapping is off. Draws until the answer lands, as `pick` does
  --- (a never-drawn view first). A failure other than "no answer yet" raises the library's message.
  function View:snap(x, y, viewport)
    uint(x, "snap x"); uint(y, "snap y")
    viewport = viewport == nil and 0 or uint(viewport, "snap viewport")
    if not self._drawn then self:draw() end
    local p = self:_live("cadaclysm_view_request_snap_in")
    self._lib.C.cadaclysm_view_request_snap_in(p, viewport, x, y)
    void_ok(self)
    local out = ffi.new("CadaclysmViewSnap", { size = ffi.sizeof("CadaclysmViewSnap") })
    local waiting = ""
    for _ = 1, 200 do
      self:draw()
      if self._lib.C.cadaclysm_view_snap_result(p, out) then return snap_of(out) end
      waiting = last_error(self._lib)
      if waiting ~= "" and waiting:sub(-14) ~= "no snap result" then fail(waiting, 2) end
      sleep_ms(10)
    end
    fail("snap: the answer never landed (" .. (waiting ~= "" and waiting or "no error reported") .. ")", 2)
  end

  --- The newest snap answer that has landed, without asking or waiting (Python's `last_snap`): a
  --- hover or click in the view's own window (`pump` lands them as it draws), or one `snap` asked.
  --- nil while none has; false for a snap that found nothing; else a snap table. Each answer is
  --- read once; a hover's never replaces a click's not read yet.
  function View:last_snap()
    local out = ffi.new("CadaclysmViewSnap", { size = ffi.sizeof("CadaclysmViewSnap") })
    if self._lib.C.cadaclysm_view_snap_result(self:_live("cadaclysm_view_snap_result"), out) then return snap_of(out) or false end
    local waiting = last_error(self._lib)
    if waiting ~= "" and waiting:sub(-14) ~= "no snap result" then fail(waiting, 2) end
    return nil
  end

  --- Hides the snap marker and drops any snap asked or answered and not yet read.
  function View:clear_snap()
    self._lib.C.cadaclysm_view_clear_snap(self:_live("cadaclysm_view_clear_snap"))
    void_ok(self)
  end

  --- The plane "grid" and "plane" snaps land on, in place of the ground grid: through `origin`,
  --- its grid lines along `x_axis` ({1, 0, 0}) and across it, `step` apart (0: the ground grid's
  --- spacing), facing `normal` ({0, 0, 1}). nil or false as `origin` puts the ground grid back.
  function View:set_work_plane(origin, x_axis, normal, step)
    local C = self._lib.C
    if origin == nil or origin == false then
      ok(self, C.cadaclysm_view_clear_work_plane(self:_live("cadaclysm_view_clear_work_plane")))
      return
    end
    local o = exactly("double", origin, 3, "set_work_plane origin")
    local x = exactly("double", x_axis or { 1, 0, 0 }, 3, "set_work_plane x_axis")
    local n = exactly("double", normal or { 0, 0, 1 }, 3, "set_work_plane normal")
    step = step == nil and 0 or number(step, "set_work_plane step")
    ok(self, C.cadaclysm_view_set_work_plane(self:_live("cadaclysm_view_set_work_plane"), o, x, n, step))
  end
end

function View:draw() ok(self, self._lib.C.cadaclysm_view_draw(self:_live("cadaclysm_view_draw"))); self._drawn = true end

--- The camera `run` left, with `azimuth`/`elevation` in radians as `show` takes them (Python's `_camera`).
local function camera_of(cam, pick, y_up)
  local eye = { cam.eye[0], cam.eye[1], cam.eye[2] }
  local target = { cam.target[0], cam.target[1], cam.target[2] }
  local up = { cam.up[0], cam.up[1], cam.up[2] }
  local d = { eye[1] - target[1], eye[2] - target[2], eye[3] - target[3] }
  local u = up
  if y_up then d = { d[1], -d[3], d[2] }; u = { up[1], -up[3], up[2] } end
  local length = math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
  if length == 0 then length = 1 end
  d = { d[1] / length, d[2] / length, d[3] / length }
  local azimuth
  if math.sqrt(d[1] ^ 2 + d[2] ^ 2) < 1e-4 then
    local sign = d[3] < 0 and -1 or 1
    azimuth = math.atan2(-sign * u[2], -sign * u[1])
  else
    azimuth = math.atan2(d[2], d[1])
  end
  local elevation = math.asin(math.max(-1, math.min(1, d[3])))
  return { eye = eye, target = target, up = up, orthographic = cam.orthographic ~= 0, azimuth = azimuth,
    elevation = elevation, pick = pick_of(pick) }
end

-- ---- input events (view ABI 1.26) -----------------------------------------------------------
-- A block of its own: it adds no local to the main chunk (LuaJIT allows 200).
do
  -- CADACLYSM_VIEW_INPUT_EVENT_* by number: the `type` next_event reports.
  local INPUT_EVENTS = { [1] = "pointer_down", [2] = "pointer_move", [3] = "pointer_up", [4] = "wheel",
    [5] = "key_down", [6] = "key_up", [7] = "resize", [8] = "pick", [9] = "snap", [10] = "close", [11] = "timeline" }
  -- CADACLYSM_VIEW_MOD_* by the names an event's modifier fields carry.
  local MODS = { shift = 1, ctrl = 2, alt = 4, meta = 8 }
  M._INPUT_EVENTS, M._MODS = INPUT_EVENTS, MODS   -- the tests hold them to the header

  local function mods(t, raw)
    for name, b in pairs(MODS) do t[name] = bit.band(raw.modifiers, b) ~= 0 end
    return t
  end

  -- A CadaclysmViewInputEvent as the table next_event returns (Python's `_event_dict`).
  local function event_of(raw, y_up)
    local kind = INPUT_EVENTS[tonumber(raw.kind)] or tostring(raw.kind)
    local e = { type = kind, time_ms = tonumber(raw.time_ms), dropped = tonumber(raw.dropped) }
    if kind == "pointer_down" or kind == "pointer_move" or kind == "pointer_up" then
      e.x, e.y, e.button, e.pointer_id = raw.x, raw.y, tonumber(raw.button), tonumber(raw.pointer_id)
      e.pointer = POINTERS._list[tonumber(raw.pointer) + 1] or tostring(raw.pointer)
      mods(e, raw)
    elseif kind == "wheel" then
      e.x, e.y, e.wheel_y = raw.x, raw.y, raw.wheel_y
      mods(e, raw)
    elseif kind == "key_down" or kind == "key_up" then
      e.key, e.key_down = ffi.string(raw.key), kind == "key_down"
      e["repeat"] = raw["repeat"] ~= 0   -- `repeat` is a Lua keyword: e["repeat"] reads it
      mods(e, raw)
    elseif kind == "resize" then
      e.width, e.height = tonumber(raw.width), tonumber(raw.height)
    elseif kind == "pick" then
      e.pick = pick_of(raw.pick, raw.pick_viewport_label, raw.pick_segment, raw.pick_distance_px, raw.pick_has_t, raw.pick_t)
    elseif kind == "snap" then
      e.snap = View._snap_of(raw.snap, raw)
    elseif kind == "close" then
      e.camera = camera_of(raw.camera, View._new_pick(), y_up)
    end
    return e
  end

--- The oldest input event the view's own window handled and has not handed out yet, without
--- waiting; nil while there is none. The window still orbits, zooms and closes on its own -- the
--- events report what it handled, they do not stop it. Each is a table with `type`, `time_ms` (the
--- library's clock) and `dropped` (events a full queue dropped before it), and:
--- "pointer_down", "pointer_move", "pointer_up": `x`, `y` (physical pixels), `button` (0 left,
--- 1 middle, 2 right), `pointer` ("mouse", "touch", "pen"), `pointer_id`; "wheel": `x`, `y`,
--- `wheel_y` (a DOM deltaY: negative forward); "key_down", "key_up": `key` (the DOM code: "KeyR",
--- "Digit1", "Space", "Escape", "ArrowUp"...), `key_down`, `repeat`; the pointer, wheel and key
--- events also `shift`, `ctrl`, `alt`, `meta`; "resize": `width`, `height`; "pick": `pick` -- a
--- click's answer as `last_pick` also returns it (nil for nothing); "snap": `snap` -- a hover's or
--- click's snap with snapping on (nil for nothing); "close": `camera` -- the window closed, the
--- camera it closed on as `run` returns it; "timeline": nothing more (the timeline clock moved in a
--- drawn frame: read it with `time`). A view in a host's window, or offscreen, queues
--- nothing. Still read after the window closed. A failure other than "no event" raises the
--- library's own message.
function View:next_event()
  local p = rawget(self, "_ptr")
  if p == nil then fail("cadaclysm_view_next_event: the view is closed", 2) end
  local raw = ffi.new("CadaclysmViewInputEvent")
  raw.size = ffi.sizeof("CadaclysmViewInputEvent")
  raw.pick_viewport_label = -1   -- "no label hit", until the library writes one
  raw.pick_segment = 0xFFFFFFFF  -- "no segment": a 1.29 library leaves the 1.30 tail as it was
  if self._lib.C.cadaclysm_view_next_event(p, raw) then return event_of(raw, self._y_up) end
  local waiting = last_error(self._lib)
  if waiting ~= "" and waiting:sub(-8) ~= "no event" then fail(waiting, 2) end
  return nil
end

--- Every event waiting now, oldest first (`next_event` until nil): `for e in v:events() do ... end`
--- between pumps.
function View:events()
  return function() return self:next_event() end
end

--- Closes the view's own window as its close button does: `closed()` turns true, a "close" event
--- is queued, a loop around `pump` ends; the view lives on until `close()`. Nothing for a window
--- already closed. A view in a host's window or offscreen has none: the library refuses it.
function View:close_window()
  if rawget(self, "_ptr") ~= nil and self._window_closed then return end
  ok(self, self._lib.C.cadaclysm_view_close(self:_live("cadaclysm_view_close")))
  self:_mark_closed()
end

--- Blocks until the window is closed; the camera it ended on and the last pick.
---
--- With `on_event`, a function, each input event (`next_event`'s tables) is handed to it on this
--- thread as the window handles it, between pumps -- it may change the scene or the camera.
--- Returning false closes the window and ends the run; anything else (nil too) goes on. The
--- "close" event is handed over last, whatever closed the window.
function View:run(on_event)
  local C = self._lib.C
  if on_event == nil then
    local cam = ffi.new("CadaclysmViewCamera", { size = ffi.sizeof("CadaclysmViewCamera") })
    local pick = View._new_pick()
    ok(self, C.cadaclysm_view_run(self:_live("cadaclysm_view_run"), cam, pick))
    self:_mark_closed()
    return camera_of(cam, pick, self._y_up)
  end
  if type(on_event) ~= "function" then fail("run: a function to hand each event to, not " .. describe(on_event), 2) end
  local p = rawget(self, "_ptr")
  if p == nil then fail("cadaclysm_view_pump: the view is closed", 2) end
  local picked, camera, stopping = nil, nil, false
  while camera == nil do
    local state = CLOSED
    if not self._window_closed then
      state = C.cadaclysm_view_pump(p, 16)
      if state ~= OPEN and state ~= CLOSED then failure(self._lib, 2) end
    end
    for e in self:events() do
      if e.type == "pick" then picked = e.pick end
      if e.type == "close" then
        camera = e.camera
        if not stopping then on_event(e) end
        break
      end
      if not stopping and on_event(e) == false then
        stopping = true
        self:close_window()
      end
    end
    if state == CLOSED and camera == nil then fail("run: the window closed with no close event", 2) end
  end
  -- The answer the last click left for `last_pick`, taken as the blocking run takes it; else the
  -- last pick event's.
  local out = View._new_pick()
  if C.cadaclysm_view_pick_result(p, out) then picked = pick_of(out) end
  self:_mark_closed()
  camera.pick = picked
  return camera
end
end

--- One frame read back: { width, height, rgba = uint8_t cdata (0-based) }, rows from the top.
function View:image()
  local p = self:_live("cadaclysm_view_image")
  local w, h = ffi.new("uint32_t[1]"), ffi.new("uint32_t[1]")
  if not self._lib.C.cadaclysm_view_size(p, w, h) then failure(self._lib, 2) end   -- the size the next frame is drawn at
  local width, height = tonumber(w[0]), tonumber(h[0])
  local n = width * height * 4
  if n > 0x7fffffff then fail(("image: %d x %d pixels (%d bytes) is too large to read back"):format(width, height, n), 2) end
  local made, rgba = pcall(ffi.new, "uint8_t[?]", math.max(n, 1))
  if not made then fail(("image: %d x %d pixels (%d bytes) is too large to read back"):format(width, height, n), 2) end
  if not self._lib.C.cadaclysm_view_image(p, rgba, n) then failure(self._lib, 2) end
  return { width = width, height = height, rgba = rgba }
end

-- PNG: stored (uncompressed) deflate blocks, so no zlib is needed.
local CRC = {}
for n = 0, 255 do
  local c = n
  for _ = 1, 8 do
    if bit.band(c, 1) ~= 0 then c = bit.bxor(0xEDB88320, bit.rshift(c, 1)) else c = bit.rshift(c, 1) end
  end
  CRC[n] = c
end
local function crc32(s)
  local c = 0xFFFFFFFF
  for i = 1, #s do c = bit.bxor(CRC[bit.band(bit.bxor(c, s:byte(i)), 0xFF)], bit.rshift(c, 8)) end
  return bit.bxor(c, 0xFFFFFFFF)
end
local function be32(n)
  return string.char(bit.band(bit.rshift(n, 24), 255), bit.band(bit.rshift(n, 16), 255), bit.band(bit.rshift(n, 8), 255), bit.band(n, 255))
end
local function chunk(kind, data) return be32(#data) .. kind .. data .. be32(crc32(kind .. data)) end

--- The frame as a PNG file.
function View:save(path)
  if type(path) ~= "string" then fail("save: a path, not " .. describe(path), 2) end
  local img = self:image()
  local stride = img.width * 4
  local rows = {}
  for y = 0, img.height - 1 do rows[#rows + 1] = "\0" .. ffi.string(img.rgba + y * stride, stride) end
  local raw = table.concat(rows)
  local a, b = 1, 0
  for i = 1, #raw do a = (a + raw:byte(i)) % 65521; b = (b + a) % 65521 end
  local z = { "\120\1" }
  local at = 1
  repeat
    local piece = raw:sub(at, at + 65534)
    at = at + #piece
    local last = at > #raw and 1 or 0
    z[#z + 1] = string.char(last, bit.band(#piece, 255), bit.rshift(#piece, 8),
      bit.band(bit.bnot(#piece), 255), bit.band(bit.rshift(bit.bnot(#piece), 8), 255)) .. piece
  until at > #raw
  z[#z + 1] = be32(bit.bor(bit.lshift(b, 16), a))
  local ihdr = be32(img.width) .. be32(img.height) .. "\8\6\0\0\0"
  local f, why = io.open(path, "wb")
  if not f then fail("save: " .. tostring(why), 2) end
  f:write("\137PNG\r\n\26\n", chunk("IHDR", ihdr), chunk("IDAT", table.concat(z)), chunk("IEND", ""))
  f:close()
end

--- { type = "pointer_down"|"pointer_move"|"pointer_up"|"pointer_cancel"|"wheel"|"key", x, y, button, shift,
--- pointer_id, pointer = "mouse"|"touch"|"pen", wheel_y, key, key_down (default true), time_ms (default now) }
--- -> the INPUT_* bits. On a window of the view's own, the close bit (Escape) ends it as the user
--- closing it does.
function View:input(e)
  if type(e) ~= "table" then fail("input: an event table, not " .. describe(e), 2) end
  local kind = name_of(EVENTS, e.type, "event type")
  local key = e.key
  if key ~= nil and type(key) ~= "string" then fail("input key: a string, not " .. describe(key), 2) end
  local raw = ffi.new("CadaclysmViewEvent", {
    size = ffi.sizeof("CadaclysmViewEvent"), kind = kind, pointer_id = uint(e.pointer_id or 0, "pointer_id"),
    pointer = name_of(POINTERS, e.pointer or "mouse", "pointer"), button = uint(e.button or 0, "button"),
    shift = e.shift and 1 or 0, x = number(e.x or 0, "x"), y = number(e.y or 0, "y"),
    wheel_y = number(e.wheel_y or 0, "wheel_y"), key = key, key_down = (e.key_down ~= false) and 1 or 0,
    time_ms = number(e.time_ms or now_impl(), "time_ms"),
  })
  local bits = self._lib.C.cadaclysm_view_input(self:_live("cadaclysm_view_input"), raw)
  local _ = key   -- the string `raw.key` points into: held past the call
  if bits == 0 and last_error(self._lib) ~= "" then failure(self._lib, 2) end
  if bit.band(bits, INPUT_CLOSE) ~= 0 and self._own then self:_mark_closed() end
  return bits
end

function View:resize(w, h)
  uint(w, "resize width"); uint(h, "resize height")
  ok(self, self._lib.C.cadaclysm_view_resize(self:_live("cadaclysm_view_resize"), w, h))
end

--- width, height: what image() reads, in physical pixels.
function View:size()
  local w, h = ffi.new("uint32_t[1]"), ffi.new("uint32_t[1]")
  ok(self, self._lib.C.cadaclysm_view_size(self:_live("cadaclysm_view_size"), w, h))
  return tonumber(w[0]), tonumber(h[0])
end

--- Levels of detail: parts of `min_triangles` or more (0: the library's 2,048) get coarser
--- levels, built in the background after each show; a moving frame draws as `motion` says --
--- "detailed" (the default) or "smooth" (refines once the camera rests, see `wake_ms`).
--- `motion` false turns levels off.
function View:set_lod(motion, min_triangles)
  if motion == false then
    ok(self, self._lib.C.cadaclysm_view_set_lod(self:_live("cadaclysm_view_set_lod"), nil))
    return
  end
  local m = name_of(LOD_MOTION, motion == nil and "detailed" or motion, "motion")
  local lod = ffi.new("CadaclysmViewLod", { size = ffi.sizeof("CadaclysmViewLod"),
    min_triangles = uint(min_triangles or 0, "lod min_triangles"), motion = m })
  ok(self, self._lib.C.cadaclysm_view_set_lod(self:_live("cadaclysm_view_set_lod"), lod))
end

--- Milliseconds until needs_draw turns true by itself; 0 when a draw is owed now, nil when none is coming.
function View:wake_ms()
  local ms = self._lib.C.cadaclysm_view_wake_ms(self:_live("cadaclysm_view_wake_ms"))
  if ms == NONE_COMING then return nil end
  return tonumber(ms)
end

--- The window closed (its close button, Escape, the end of `run`): closed state; the destroy
--- is still owed to `close()` (or the collector).
function View:_mark_closed() self._window_closed = true end

--- Destroy the view and its window. Idempotent.
function View:close()
  local p = rawget(self, "_ptr")
  if p == nil then return end
  self._ptr = nil
  live_views[self] = nil
  for i = #open_views, 1, -1 do if open_views[i] == self then table.remove(open_views, i) end end
  ffi.gc(p, nil)
  self._lib.C.cadaclysm_view_destroy(p)
  -- Only once the library has let go: what an item shows must outlive the view's use of it.
  for _, item in pairs(self._items) do item.shown = nil end
  self._items = {}
end

--- Handles every open window's events, draws what is owed, waits at most `timeout_ms` (on the
--- first window only); how many are still open. With no window open it just waits `timeout_ms`,
--- so a loop around it does not spin. A negative wait is no wait. Every window's state is taken
--- (a closed one is marked closed; a window whose pump failed stays open, as Python's) before
--- the first refusal is raised.
function M.pump(timeout_ms)
  if timeout_ms ~= nil then number(timeout_ms, "pump timeout") end
  local wait = math.min(math.max(timeout_ms or 0, 0), UINT_MAX)
  local alive = {}
  for _, v in ipairs(open_views) do
    if rawget(v, "_ptr") ~= nil and not v._window_closed then alive[#alive + 1] = v end
  end
  if #alive == 0 then
    open_views = {}
    sleep_ms(wait)
    return 0
  end
  local still, first_error = {}, nil
  for _, v in ipairs(alive) do
    local answer = v._lib.C.cadaclysm_view_pump(rawget(v, "_ptr"), math.floor(wait))
    wait = 0
    if answer == CLOSED then v:_mark_closed()
    else
      still[#still + 1] = v
      if answer ~= OPEN then
        local why = last_error(v._lib)
        first_error = first_error or (why ~= "" and why or "the view library failed")
      end
    end
  end
  open_views = still
  if first_error then fail(first_error, 2) end
  return #still
end

--- Removes every item that shows `obj` (a Scene, directly or through one of its nodes) from
--- every live view before its handle is freed: a shown scene must stay open until its item is
--- removed or the view destroyed. `Scene:close()` calls it first, and only once this module is
--- loaded, so closing a scene opens no library. A view whose window the user closed is
--- destroyed instead. (A Lua state runs on one thread, so Python's other-thread rule has
--- nothing to guard here.)
function M._release(obj)
  local views = {}
  for v in pairs(live_views) do views[#views + 1] = v end
  for _, v in ipairs(views) do
    if rawget(v, "_ptr") ~= nil then
      local showing = {}
      for _, item in pairs(v._items) do
        if item.shown == obj or (type(item.shown) == "table" and rawget(item.shown, "scene") == obj) then
          showing[#showing + 1] = item
        end
      end
      if #showing > 0 then
        if v._window_closed then v:close() else for _, item in ipairs(showing) do item:remove() end end
      end
    end
  end
end

local function item_ok(item, done) if not done then failure(item.view._lib, 3) end end

-- The 1.28 drafting styles. A block of its own: it adds no local to the main chunk (LuaJIT allows 200).
do
  -- CADACLYSM_VIEW_POINT_* and CADACLYSM_VIEW_POINT_STATE_* by name.
  local SHAPES = { disc = 0, ring = 1, square = 2, diamond = 3 }
  local STATES = { normal = 0, hover = 1, selected = 2, first = 3 }
  M._POINT_SHAPES, M._POINT_STATES = SHAPES, STATES   -- the tests hold them to the header

  -- A colour as three floats, or nil for none (nil restores a default).
  local function rgb_or_nil(c, what, lib) return c ~= nil and floats3(c, what, lib) or nil end

  --- Draws the item's lines dashed: `dash` points on, `gap` off; no arguments (or a dash of 0)
  --- is solid. The library refuses a dash with no gap.
  function Item:set_line_style(dash, gap)
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_line_style(view:_live("cadaclysm_view_set_line_style"), self.id, dash or 0, gap or 0))
  end

  --- 1.42: a lines or curves item's lines `width` points wide, scaled like a point's size; no
  --- argument (or 0) is the default, 1, at most 64. Wider than a point, a lines item's segments
  --- are round-capped, and a pick reaches the whole width. The library refuses a negative, NaN
  --- or infinite width, one past 64, or an item of another kind, in its words.
  function Item:set_line_width(width)
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_line_width(view:_live("cadaclysm_view_set_line_width"), self.id, width or 0))
  end

  --- A points item's marker: "disc" (the default), "ring", "square" or "diamond", filled or `hollow`.
  function Item:set_point_style(shape, hollow)
    local s = SHAPES[shape == nil and "disc" or shape]
    if type(s) ~= "number" then
      error(("point style: '%s' is not 'disc', 'ring', 'square' or 'diamond'"):format(tostring(shape)), 2)
    end
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_point_style(view:_live("cadaclysm_view_set_point_style"), self.id, s, hollow and true or false))
  end

  --- One state a point, in the order shown: "normal", "hover", "selected" or "first" (or 0..3).
  function Item:set_point_states(states)
    if type(states) ~= "table" then fail("point states: a table, not " .. describe(states), 2) end
    local n = #states
    local raw = ffi.new("uint8_t[?]", math.max(1, n))
    for i = 1, n do
      local s = states[i]
      local c = type(s) == "number" and s or STATES[s]
      if type(c) ~= "number" or c < 0 or c > 3 or c ~= math.floor(c) then
        error(("point states: '%s' is not 'normal', 'hover', 'selected' or 'first'"):format(tostring(s)), 2)
      end
      raw[i - 1] = c
    end
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_point_states(view:_live("cadaclysm_view_set_point_states"), self.id, raw, n))
  end

  --- Draws the item after every other, depth testing off. False for overlays, text, images,
  --- exact-surface items and show_curves items.
  function Item:set_on_top(on)
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_on_top(view:_live("cadaclysm_view_set_on_top"), self.id, on ~= false))
  end

  --- The colours hover, selected and first points draw in; nil restores that state's default.
  function View:set_point_state_colours(c)
    c = c or {}
    local h = rgb_or_nil(c.hover, "point state hover", self._lib)
    local s = rgb_or_nil(c.selected, "point state selected", self._lib)
    local f = rgb_or_nil(c.first, "point state first", self._lib)
    self._lib.C.cadaclysm_view_set_point_state_colours(self:_live("cadaclysm_view_set_point_state_colours"), h, s, f)
    void_ok(self)
  end

  --- Names viewport `index`: `text` top left inside it in `colour` (white by default); nil clears it.
  --- A NUL in the text is refused, not cut. A pick on the label answers `viewport_label`.
  function View:set_viewport_label(index, text, colour)
    local raw = text ~= nil and text_of(text) or nil
    local i = uint(index, "viewport")
    ok(self, self._lib.C.cadaclysm_view_set_viewport_label(self:_live("cadaclysm_view_set_viewport_label"), i, raw,
      rgb_or_nil(colour, "viewport label colour", self._lib)))
  end

  --- Frames viewport `index` in `colour`, one point wide inside its edge; nil clears it.
  function View:set_viewport_border(index, colour)
    local i = uint(index, "viewport")
    ok(self, self._lib.C.cadaclysm_view_set_viewport_border(self:_live("cadaclysm_view_set_viewport_border"), i,
      rgb_or_nil(colour, "viewport border colour", self._lib)))
  end
end

-- The 1.29 live geometry and glyphs. A block of its own: it adds no local to the main chunk (LuaJIT allows 200).
do
  -- CADACLYSM_VIEW_GLYPH_*, in the header's order.
  local GLYPH_KINDS = { "arrow", "tick", "cross", "square", "triangle", "parallel", "perpendicular",
                        "coincident", "tangent", "fixed", "horizontal", "vertical" }
  M.GLYPH_KINDS = GLYPH_KINDS
  local glyph_code = {}
  for i, name in ipairs(GLYPH_KINDS) do glyph_code[name] = i - 1 end

  -- A flat table of numbers as a C float array and its count of records of `k` numbers each.
  local function floats(t, what, k)
    local a, n = carray("float", t, what)
    if n % k ~= 0 then fail(("%s takes %d numbers each, not %d"):format(what, k, n), 3) end
    return a, n / k
  end

  --- Replaces a show_lines item's segments (six numbers each) under the same id: colour, layer, dash,
  --- placement and on top kept, the camera not re-framed.
  function Item:set_lines(segments)
    local a, n = floats(segments, "set_lines", 6)
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_lines(view:_live("cadaclysm_view_set_lines"), self.id, a, n))
  end

  --- Replaces a show_curves item's curves (sixteen numbers each: four control points as x, y, z, w).
  function Item:set_curves(beziers)
    local a, n = floats(beziers, "set_curves", 16)
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_curves(view:_live("cadaclysm_view_set_curves"), self.id, a, n))
  end

  --- Replaces a show_points item's points (three numbers each). The same count keeps the point states;
  --- a new count keeps them by index, new points normal.
  function Item:set_points(positions)
    local a, n = floats(positions, "set_points", 3)
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_points(view:_live("cadaclysm_view_set_points"), self.id, a, n))
  end

  --- Moves a show_mesh item's vertices (as many as it was shown with), its triangles kept. `normals`: the
  --- same numbers, or nil to recompute them.
  function Item:set_mesh_positions(positions, normals)
    local a, n = floats(positions, "set_mesh_positions", 3)
    local nrm = nil
    if normals ~= nil then
      local nn
      nrm, nn = floats(normals, "set_mesh_positions normals", 3)
      if nn ~= n then fail(("set_mesh_positions has %d positions but %d normals"):format(n, nn), 2) end
    end
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_mesh_positions(view:_live("cadaclysm_view_set_mesh_positions"), self.id, a, nrm, n))
  end

  --- Drafting symbols of one `kind` (GLYPH_KINDS) at the points `at` (three numbers each), `size_pt`
  --- points across at any zoom (default 12), in `colour` (nil: the edge colour), turned to `dir`
  --- (three numbers a point, as projected on the screen; nil: unturned). Glyph i is node i.
  function View:show_glyphs(at, kind, size_pt, colour, dir)
    local code = glyph_code[kind]
    if code == nil then
      fail("show glyphs: '" .. tostring(kind) .. "' is not a glyph kind (" .. table.concat(GLYPH_KINDS, ", ") .. ")", 2)
    end
    local a, n = floats(at, "show_glyphs", 3)
    local d = nil
    if dir ~= nil then
      local dn
      d, dn = floats(dir, "show_glyphs dir", 3)
      if dn ~= n then fail(("show_glyphs has %d points but %d directions"):format(n, dn), 2) end
    end
    if size_pt == nil then size_pt = 12 end
    if type(size_pt) ~= "number" then fail("show_glyphs size_pt: a number, not " .. describe(size_pt), 2) end
    local rgb = colour ~= nil and floats3(colour, "show_glyphs colour", self._lib) or nil
    return self:_item(self._lib.C.cadaclysm_view_show_glyphs(self:_live("cadaclysm_view_show_glyphs"), a, d, n, code, size_pt, rgb), nil)
  end
end

-- The 1.30 picking and snapping calls. A block of its own: it adds no local to the main chunk (LuaJIT allows 200).
do
  -- CADACLYSM_VIEW_HIT_* by number: the `kind` a pick_rect hit reports.
  local HIT_KINDS = { [1] = "face", [2] = "node", [3] = "segment", [4] = "edge", [5] = "point" }

  --- How far a pick reaches for lines, curves, points and glyphs, in points (times the screen density):
  --- 0 restores the default, 4; others clamp to 1..32. Faces are always the pixel's. A negative size or
  --- one that is not finite is the library's refusal. The terminal and render view libraries keep it,
  --- but their picks are face picks.
  function View:set_pick_aperture(points)
    ok(self, self._lib.C.cadaclysm_view_set_pick_aperture(self:_live("cadaclysm_view_set_pick_aperture"),
      number(points, "set_pick_aperture")))
  end

  --- What lies in a rectangle of `viewport` (default 0; device pixels from its top left, a negative `w`
  --- or `h` flipping it), CPU only: with `crossing` (default true), everything with a visible part
  --- inside, else what lies wholly inside and is visible. Hidden things come only drawn x-ray or on
  --- top; text, images, overlays, viewport labels, machining stocks and isocurves are left out. Every
  --- hit, sorted by item, kind and index, as { item, kind, index }: "face" (numbered as `pick` numbers
  --- it), "node" (an item with no face ranges), "segment" (a lines item's segment or a curves item's
  --- Bezier), "edge" (a kernel solid's or read scene's kernel edge index) or "point" (a point's or
  --- glyph's index). An exact item shown with no mesh has edges here, no faces. A rectangle wholly off
  --- the viewport, and a lost device, answer {}; a rectangle that is not finite or an unknown viewport
  --- is the library's refusal. The render view library refuses the call.
  function View:pick_rect(x, y, w, h, crossing, viewport)
    number(x, "pick_rect x"); number(y, "pick_rect y"); number(w, "pick_rect w"); number(h, "pick_rect h")
    viewport = viewport == nil and 0 or uint(viewport, "pick_rect viewport")
    crossing = crossing ~= false
    local p = self:_live("cadaclysm_view_pick_rect")
    local C = self._lib.C
    local cap = 64
    local buf = ffi.new("CadaclysmViewRectHit[?]", cap)
    local n = tonumber(C.cadaclysm_view_pick_rect(p, viewport, x, y, w, h, crossing, buf, cap))
    if n == 0 then void_ok(self) end   -- this call's own refusal: the library cleared the error first
    if n > cap then
      -- The count rule: asked again with a buffer of the total, never a cut list.
      cap = n
      buf = ffi.new("CadaclysmViewRectHit[?]", cap)
      n = tonumber(C.cadaclysm_view_pick_rect(p, viewport, x, y, w, h, crossing, buf, cap))
    end
    local hits = {}
    for i = 0, math.min(n, cap) - 1 do
      local r = buf[i]
      hits[i + 1] = { item = r.item, kind = HIT_KINDS[r.kind] or tostring(r.kind), index = r.index }
    end
    return hits
  end

  --- The angle lock: snaps that land on no point kind turn about `point` (world, three numbers) onto
  --- the nearest multiple of `step` radians (default 15 degrees, 0.2618; 0 < step <= π), in the work plane's
  --- directions or the plane facing the eye; the answer is kind "plane" with its `locked_angle` and the
  --- lock's ray as its guide. nil clears it (a NULL point goes to the library, the step ignored).
  --- Other than three numbers is refused before the call; a point that is not finite or a step out of
  --- range is the library's refusal. The terminal and render view libraries refuse it.
  function View:set_snap_base(point, step)
    step = step == nil and math.rad(15) or number(step, "set_snap_base step")
    local xyz = point ~= nil and exactly("float", point, 3, "set_snap_base point") or nil
    ok(self, self._lib.C.cadaclysm_view_set_snap_base(self:_live("cadaclysm_view_set_snap_base"), xyz, step))
  end

  --- Points a "point" snap lands on: three numbers each (a flat list, or a list of { x, y, z }), in the
  --- coordinates the item was shown in, moving with its node 0, each answering `label` (at most 31 bytes
  --- of UTF-8; nil or "": "point"). An empty list clears them; they also go with the item's removal.
  --- nil goes to the library as NULL, never as "". A count not a multiple of three and a label holding
  --- a NUL are refused before the call; text, glyph, image and machining items, a label past 31 bytes
  --- and a value that is not finite are the library's refusal. The terminal and render view libraries
  --- refuse it.
  function Item:set_snap_points(points, label)
    table_of(points, "set_snap_points")
    local flat = points
    if type(points[1]) == "table" then
      flat = {}
      for k, xyz in ipairs(points) do
        if type(xyz) ~= "table" or #xyz ~= 3 then fail(("set_snap_points: point %d is not 3 numbers"):format(k), 2) end
        flat[#flat + 1], flat[#flat + 2], flat[#flat + 3] = xyz[1], xyz[2], xyz[3]
      end
    end
    local a, n = carray("float", flat, "set_snap_points")
    if n % 3 ~= 0 then fail(("set_snap_points takes 3 numbers each, not %d"):format(n), 2) end
    if label ~= nil and type(label) ~= "string" then fail("snap point label: a string, not " .. describe(label), 2) end
    if label ~= nil and label:find("\0", 1, true) then
      fail(("snap point label %q: a NUL character cannot be shown (the C string ends there)"):format(label), 2)
    end
    local text = label
    local view = self.view
    item_ok(self, view._lib.C.cadaclysm_view_set_snap_points(view:_live("cadaclysm_view_set_snap_points"), self.id,
      n > 0 and a or nil, n / 3, text))
  end
end

-- The 1.31 clip planes and the 1.32 clip sets. A block of its own: it adds no local to the main chunk (LuaJIT allows 200).
do
  local CLIP_PLANES = 6   -- CADACLYSM_VIEW_CLIP_PLANES
  M.CLIP_PLANES = CLIP_PLANES

  local CLIP_MODES = names({ "intersection", "cutaway" })            -- CADACLYSM_VIEW_CLIP_INTERSECTION, _CUTAWAY
  local VIEWPORT_CLIP_MODES = names({ "intersection", "cutaway", "inherit" })   -- and _INHERIT (2)
  M.CLIP_VIEWPORTS = 8   -- CADACLYSM_VIEW_CLIP_VIEWPORTS

  -- A CadaclysmViewClipPlane from the arguments `what` (the caller's name) took.
  local function clip_plane_of(self, what, point, normal, opts)
    if opts ~= nil and type(opts) ~= "table" then fail(what .. " opts: a table or nil, not " .. describe(opts), 3) end
    opts = opts or {}
    local p = ffi.new("CadaclysmViewClipPlane", { size = ffi.sizeof("CadaclysmViewClipPlane") })
    local at = exactly("double", point, 3, what .. " point")
    local n = exactly("double", normal, 3, what .. " normal")
    if at == nil or n == nil then fail(what .. ": a point and a normal, three numbers each", 3) end
    for k = 0, 2 do p.point[k], p.normal[k] = at[k], n[k] end
    local alpha = 1
    if opts.cap ~= nil then
      local c = rgba4(opts.cap, what .. " cap", self._lib)
      p.cap = 1
      for k = 0, 2 do p.cap_colour[k] = c[k] end
      alpha = c[3]
    end
    if opts.cap_alpha ~= nil then alpha = number(opts.cap_alpha, what .. " cap_alpha") end
    if not (alpha > 0 and alpha <= 1) then fail(("%s cap_alpha: a number in (0, 1], not %s"):format(what, tostring(alpha)), 3) end
    p.cap_alpha = alpha
    if opts.hatch ~= nil then
      local c = floats3(opts.hatch, what .. " hatch", self._lib)
      p.hatch = 1
      for k = 0, 2 do p.hatch_colour[k] = c[k] end
    end
    p.hatch_angle = opts.hatch_angle == nil and math.pi / 4 or number(opts.hatch_angle, what .. " hatch_angle")
    p.hatch_spacing = opts.hatch_spacing == nil and 0 or number(opts.hatch_spacing, what .. " hatch_spacing")
    p.hatch_width = opts.hatch_width == nil and 1 or number(opts.hatch_width, what .. " hatch_width")
    if opts.outline ~= nil then
      local c = floats3(opts.outline, what .. " outline", self._lib)
      p.outline = 1
      for k = 0, 2 do p.outline_colour[k] = c[k] end
    end
    p.outline_width = opts.outline_width == nil and 1 or number(opts.outline_width, what .. " outline_width")
    return p
  end

  -- The plane record of a filled CadaclysmViewClipPlane.
  local function clip_record(out)
    local function three(a) return { a[0], a[1], a[2] } end
    local r = { point = three(out.point), normal = three(out.normal), hatch_angle = math.pi / 4, hatch_spacing = 0, hatch_width = 1,
                outline_width = 1 }
    if out.cap ~= 0 then r.cap = three(out.cap_colour) end
    r.cap_alpha = (out.cap ~= 0 and out.cap_alpha > 0) and out.cap_alpha or 1
    if out.hatch ~= 0 then
      r.hatch = three(out.hatch_colour)
      r.hatch_angle, r.hatch_spacing, r.hatch_width = out.hatch_angle, out.hatch_spacing, out.hatch_width
    end
    if out.outline ~= 0 then r.outline, r.outline_width = three(out.outline_colour), out.outline_width end
    return r
  end

  --- Sets clip-plane slot `slot` (0..5), view-wide: what lies on the side `normal` points to is
  --- hidden from every item, edge, curve, line, point, pick and snap (not the grid, text, images or
  --- overlays). A point is drawn only where every set plane keeps it: two make a slab, six a box.
  --- `point` and `normal` are three numbers each. `opts` (optional): `cap`, a colour (text or three
  --- numbers in 0..1; 1.40: or four, the fourth its opacity) filling the cut of every closed body;
  --- 1.40: `cap_alpha` over that opacity, in (0, 1] (1; below 1 a screen-door translucent cap); `hatch`, a colour (needs `cap`) for lines
  --- over the cap at `hatch_angle` radians (π/4) from the plane's first axis, `hatch_spacing` apart in
  --- the scene's units (0, the default: a fiftieth of the scene's size) and `hatch_width` points wide
  --- (1). 1.32: `outline`, a colour drawing the cut as a line `outline_width` points wide (1; 0
  --- reads back 1), capped or not. Translucent items are clipped, never capped. A zero normal, a
  --- hatch without a cap, a slot past the last, an outline width above 100 and the like are the
  --- library's refusal; the terminal library refuses every plane.
  function View:set_clip_plane(slot, point, normal, opts)
    local p = clip_plane_of(self, "set_clip_plane", point, normal, opts)
    ok(self, self._lib.C.cadaclysm_view_set_clip_plane(self:_live("cadaclysm_view_set_clip_plane"),
      uint(slot, "set_clip_plane slot"), p))
  end

  --- Clears clip-plane slot `slot`; an empty slot stays empty.
  function View:clear_clip_plane(slot)
    ok(self, self._lib.C.cadaclysm_view_set_clip_plane(self:_live("cadaclysm_view_set_clip_plane"),
      uint(slot, "clear_clip_plane slot"), nil))
  end

  --- Clip-plane slot `slot` as set, with the normal of unit length and a zero width resolved to 1:
  --- { point = {x, y, z}, normal = {x, y, z}, cap = nil | {r, g, b}, hatch = nil | {r, g, b},
  --- hatch_angle, hatch_spacing, hatch_width, outline = nil | {r, g, b}, outline_width, cap_alpha } (with no
  --- hatch, the defaults 45, 0, 1; with no outline, a width of 1); nil for an empty slot (and always
  --- on the terminal library). A slot past the last raises.
  function View:clip_plane(slot)
    slot = uint(slot, "clip_plane slot")
    local out = ffi.new("CadaclysmViewClipPlane", { size = ffi.sizeof("CadaclysmViewClipPlane") })
    if not self._lib.C.cadaclysm_view_clip_plane(self:_live("cadaclysm_view_clip_plane"), slot, out) then
      if slot < CLIP_PLANES then return nil end
      failure(self._lib, 1)
    end
    return clip_record(out)
  end

  --- How the view-wide planes combine (1.32): "intersection" (the default: drawn where every plane
  --- keeps) or "cutaway" (hidden only where every plane hides). Another name is refused before C;
  --- the terminal library refuses "cutaway".
  function View:set_clip_mode(mode)
    ok(self, self._lib.C.cadaclysm_view_set_clip_mode(self:_live("cadaclysm_view_set_clip_mode"),
      name_of(CLIP_MODES, mode, "clip mode")))
  end

  --- The view-wide planes' mode (1.32): "intersection" or "cutaway".
  function View:clip_mode()
    return self._lib.C.cadaclysm_view_clip_mode(self:_live("cadaclysm_view_clip_mode")) == 1 and "cutaway" or "intersection"
  end

  --- Sets slot `slot` of viewport `viewport`'s own clip set (1.32), taking what set_clip_plane takes,
  --- in that viewport only: the first gives the viewport a set of its own (every other slot empty,
  --- mode "intersection"), which it then draws, picks and snaps with instead of the view-wide set.
  --- With no viewports set, viewport 0 is the window. A viewport past the last (or past
  --- CLIP_VIEWPORTS - 1) is the library's refusal.
  function View:set_viewport_clip_plane(viewport, slot, point, normal, opts)
    local p = clip_plane_of(self, "set_viewport_clip_plane", point, normal, opts)
    ok(self, self._lib.C.cadaclysm_view_set_viewport_clip_plane(self:_live("cadaclysm_view_set_viewport_clip_plane"),
      uint(viewport, "set_viewport_clip_plane viewport"), uint(slot, "set_viewport_clip_plane slot"), p))
  end

  --- Clears slot `slot` of viewport `viewport`'s own clip set (1.32); the set stays its own
  --- (set_viewport_clip_mode(viewport, nil) drops it).
  function View:clear_viewport_clip_plane(viewport, slot)
    ok(self, self._lib.C.cadaclysm_view_set_viewport_clip_plane(self:_live("cadaclysm_view_set_viewport_clip_plane"),
      uint(viewport, "clear_viewport_clip_plane viewport"), uint(slot, "clear_viewport_clip_plane slot"), nil))
  end

  --- Slot `slot` of viewport `viewport`'s own clip set (1.32), as clip_plane answers; nil for an
  --- empty slot or a viewport with no set of its own (it draws with the view-wide planes). A slot
  --- past the last raises.
  function View:viewport_clip_plane(viewport, slot)
    viewport, slot = uint(viewport, "viewport_clip_plane viewport"), uint(slot, "viewport_clip_plane slot")
    local out = ffi.new("CadaclysmViewClipPlane", { size = ffi.sizeof("CadaclysmViewClipPlane") })
    if not self._lib.C.cadaclysm_view_viewport_clip_plane(self:_live("cadaclysm_view_viewport_clip_plane"), viewport, slot, out) then
      if slot < CLIP_PLANES then return nil end
      failure(self._lib, 1)
    end
    return clip_record(out)
  end

  --- Viewport `viewport`'s clip mode (1.32): "intersection" or "cutaway" sets its own set's mode,
  --- giving it a set of its own if it had none; nil (or "inherit") drops its set, back to the
  --- view-wide one. Another name is refused before C.
  function View:set_viewport_clip_mode(viewport, mode)
    local code = mode == nil and VIEWPORT_CLIP_MODES.inherit or name_of(VIEWPORT_CLIP_MODES, mode, "viewport clip mode")
    ok(self, self._lib.C.cadaclysm_view_set_viewport_clip_mode(self:_live("cadaclysm_view_set_viewport_clip_mode"),
      uint(viewport, "set_viewport_clip_mode viewport"), code))
  end

  --- Viewport `viewport`'s own set's mode (1.32): "intersection" or "cutaway"; nil where it has no
  --- set of its own (it inherits the view-wide one).
  function View:viewport_clip_mode(viewport)
    local code = self._lib.C.cadaclysm_view_viewport_clip_mode(self:_live("cadaclysm_view_viewport_clip_mode"),
      uint(viewport, "viewport_clip_mode viewport"))
    return VIEWPORT_CLIP_MODES._list[code + 1] ~= "inherit" and VIEWPORT_CLIP_MODES._list[code + 1] or nil
  end
end

-- The 1.35 PMI of a read scene. A block of its own: it adds no local to the main chunk (LuaJIT allows 200).
do
  local PMI_NONE = 0xFFFFFFFF   -- CADACLYSM_VIEW_PMI_NONE
  M.PMI_NONE = PMI_NONE

  --- Draws this shown scene's PMI: every PMI item's presentation polylines in `rgb` (text or three
  --- numbers; nil: a drafting blue), on top of the parts, and its callout as a label. The number of
  --- PMI items the scene has (0: none, nothing drawn). Showing it again replaces what was drawn;
  --- removing the item takes it away. Not a scene, a colour not finite or a reader older than PMI is
  --- the library's refusal.
  function Item:show_pmi(rgb)
    local view = self.view
    local c = rgb ~= nil and floats3(rgb, "show_pmi", view._lib) or nil
    local count = view._lib.C.cadaclysm_view_show_pmi(view:_live("cadaclysm_view_show_pmi"), self.id, c)
    if count == PMI_NONE then failure(view._lib, 2) end
    return count
  end

  --- Takes away the PMI show_pmi drew, and its highlight: false where none was drawn.
  function Item:hide_pmi()
    local view = self.view
    return view._lib.C.cadaclysm_view_hide_pmi(view:_live("cadaclysm_view_hide_pmi"), self.id) == true
  end

  --- Lights PMI item `index` (as pmi_at and the reader number it, from 0) in `rgb` (nil: orange): the
  --- faces and edges it targets, its polylines and label; one at a time, so this replaces the last.
  --- `index` nil clears. No PMI drawn for this item, or an index past the last, is the library's refusal.
  function Item:set_pmi_highlight(index, rgb)
    local view = self.view
    local pmi = index == nil and PMI_NONE or uint(index, "set_pmi_highlight index")
    local c = rgb ~= nil and floats3(rgb, "set_pmi_highlight", view._lib) or nil
    item_ok(self, view._lib.C.cadaclysm_view_set_pmi_highlight(view:_live("cadaclysm_view_set_pmi_highlight"), self.id, pmi, c))
  end

  --- The PMI item a pick (from pick, last_pick or an event) landed on: the scene's Item and the PMI
  --- index (as the reader numbers it) where it hit a scene's PMI lines, label or highlight; nil for
  --- anything else, or no pick.
  function View:pmi_at(pick)
    if not pick then return nil end
    local scene = ffi.new("uint32_t[1]")
    local index = self._lib.C.cadaclysm_view_pmi_at(self:_live("cadaclysm_view_pmi_at"), uint(pick.item, "pmi_at item"),
      pick.segment == nil and PMI_NONE or uint(pick.segment, "pmi_at segment"), scene)
    if index == PMI_NONE or scene[0] == 0 then return nil end
    return self._items[scene[0]] or self:_item(scene[0]), index
  end
end

function Item:remove()
  item_ok(self, self.view._lib.C.cadaclysm_view_remove(self.view:_live("cadaclysm_view_remove"), self.id))
  self.view._items[self.id] = nil
  self.shown = nil
end

--- Poses a shown scene: one world transform per node (sixteen numbers each, column-major,
--- `Pose:raw_transform`'s layout -- every node of the scene, in index order), drawn in place of
--- each node's rest transform. nil restores the rest pose; an empty list is not that: it is a
--- count the library refuses.
function Item:set_node_transforms(transforms)
  if transforms == nil then
    item_ok(self, self.view._lib.C.cadaclysm_view_set_node_transforms(self.view:_live("cadaclysm_view_set_node_transforms"), self.id, nil, 0))
    return
  end
  table_of(transforms, "node_transforms")
  local flat = ffi.new("double[?]", math.max(16 * #transforms, 1))
  for k, m in ipairs(transforms) do
    if type(m) ~= "table" or #m ~= 16 then
      fail(("transform %d: 16 numbers, not %s"):format(k, type(m) == "table" and tostring(#m) or describe(m)), 2)
    end
    for j = 1, 16 do
      if type(m[j]) ~= "number" then fail(("transform %d: item %d is %s, not a number"):format(k, j, describe(m[j])), 2) end
      flat[16 * (k - 1) + j - 1] = m[j]
    end
  end
  item_ok(self, self.view._lib.C.cadaclysm_view_set_node_transforms(self.view:_live("cadaclysm_view_set_node_transforms"), self.id, flat, #transforms))
end
--- Recolours the item: text ("#rgb", "#rrggbb", a CSS colour name, any case) or three numbers in 0..1.
function Item:set_colour(rgb)
  if rgb == nil then fail("colour: 3 numbers, not nil", 2) end
  local c = floats3(rgb, "colour", self.view._lib)
  item_ok(self, self.view._lib.C.cadaclysm_view_set_colour(self.view:_live("cadaclysm_view_set_colour"), self.id, c))
end
--- The text item's string replaced, nothing else changed (cadaclysm_view_set_text).
function Item:set_text(text)
  local view = self.view
  item_ok(self, view._lib.C.cadaclysm_view_set_text(view:_live("cadaclysm_view_set_text"), self.id, text_of(text)))
end
--- Sixteen numbers, column-major; nil puts it back.
function Item:set_placement(m)
  local raw = exactly("double", m, 16, "placement")
  item_ok(self, self.view._lib.C.cadaclysm_view_set_placement(self.view:_live("cadaclysm_view_set_placement"), self.id, raw))
end
--- `faces` (pick numbers) coloured by `rgba`: four numbers a face, flat, or one colour a face --
--- colour text (alpha 1) or a { r, g, b, a } table; `faces` nil clears every face's colour; an
--- empty list colours none, which clears them too (Python's).
function Item:set_face_colours(faces, rgba)
  local view = self.view
  if faces == nil then
    item_ok(self, view._lib.C.cadaclysm_view_set_face_colours(view:_live("cadaclysm_view_set_face_colours"), self.id, nil, nil, 0))
    return
  end
  local f, n = carray("uint32_t", faces, "face_colours faces")
  local flat = {}
  for _, q in ipairs(table_of(rgba or {}, "face_colours rgba")) do
    if type(q) == "string" then
      local c = colour_of(view._lib, q)
      flat[#flat + 1], flat[#flat + 2], flat[#flat + 3], flat[#flat + 4] = c[1], c[2], c[3], 1
    elseif type(q) == "table" then for _, c in ipairs(q) do flat[#flat + 1] = c end else flat[#flat + 1] = q end
  end
  local c, nc = carray("float", flat, "face_colours rgba")
  if nc ~= 4 * n then fail(("face_colours: %d numbers (rgba, 4 a face), not %d"):format(4 * n, nc), 2) end
  item_ok(self, view._lib.C.cadaclysm_view_set_face_colours(view:_live("cadaclysm_view_set_face_colours"), self.id, f, c, n))
end
function Item:frame() item_ok(self, self.view._lib.C.cadaclysm_view_frame(self.view:_live("cadaclysm_view_frame"), self.id)) end
function Item:set_xray(on)
  item_ok(self, self.view._lib.C.cadaclysm_view_set_xray(self.view:_live("cadaclysm_view_set_xray"), self.id, on ~= false))
end
function Item:set_occluded(mode)
  local m = mode ~= nil and OCCLUDED[mode] or nil
  if type(m) ~= "number" then error(("occluded: '%s' is not 'off', 'solid' or 'dashed'"):format(tostring(mode)), 2) end
  item_ok(self, self.view._lib.C.cadaclysm_view_set_occluded(self.view:_live("cadaclysm_view_set_occluded"), self.id, m))
end
-- The item's finish: "gloss" (an item shows with this until it is set) -- under the showroom
-- lighting a clear coat mirroring the room, silver at a grazing angle -- "satin" (a weaker,
-- blurred coat) or "matte" (no mirror, a faint sheen: rubber, cloth). Uploads the scene again,
-- as a show does: set it as each item is shown rather than over a finished scene item by item.
function Item:set_finish(finish)
  local f = finish ~= nil and FINISH[finish] or nil
  if type(f) ~= "number" then error(("finish: '%s' is not 'gloss', 'satin' or 'matte'"):format(tostring(finish)), 2) end
  item_ok(self, self.view._lib.C.cadaclysm_view_set_finish(self.view:_live("cadaclysm_view_set_finish"), self.id, f))
end
--- 1.40: shaded in `material` -- "default", "plastic", "metal", "matte", "paint", "brushed" or
--- "glass" (nil: "default") -- at `opacity` 0..1 (nil: 1, opaque): any shaded item, a mesh, a
--- scene, a solid or an instanced item. The opacity scales the alphas the item was shown with.
--- Uploads again, as a show does. Another material is refused before the library; the library
--- refuses an item it does not shade and an opacity outside 0..1. Python's `Item.set_look`.
function Item:set_look(material, opacity)
  material = material or "default"
  local m = MATERIAL[material]
  if type(m) ~= "number" then
    fail(("set_look: material '%s' is not 'default', 'plastic', 'metal', 'matte', 'paint', 'brushed' or 'glass'"):format(tostring(material)), 2)
  end
  opacity = opacity == nil and 1 or number(opacity, "set_look opacity")
  item_ok(self, self.view._lib.C.cadaclysm_view_set_look(self.view:_live("cadaclysm_view_set_look"), self.id, m, opacity))
end
--- 1.40: this instanced item's (`View:show_instances`) placements and colours replaced, its mesh
--- kept: sixteen numbers a placement, column-major; `colours` nil, or one colour (`false`: the
--- item's own) a placement. The library refuses an item that is not instanced and a placement
--- that does not fit. Python's `Item.set_instances`.
function Item:set_instances(placements, colours)
  local flat, n, rgb, held = instances_of(placements, colours, "set_instances", self.view._lib)
  item_ok(self, self.view._lib.C.cadaclysm_view_set_instances(self.view:_live("cadaclysm_view_set_instances"), self.id, flat, n, rgb))
  local _ = { held, rgb }
end
--- 1.40: how many instances this item draws; nil where it is not an instanced item. Python's
--- `Item.instance_count`.
function Item:instance_count()
  local n = tonumber(self.view._lib.C.cadaclysm_view_instance_count(self.view:_live("cadaclysm_view_instance_count"), self.id))
  if n < 0 then return nil end
  return n
end
-- The item's lines on `layer` (CADACLYSM_VIEW_LAYER_EDGES, _CURVES or _ISOCURVES) in `rgb`;
-- nil takes the view's colour again.
function Item:_line_colour(layer, rgb, what)
  local c = rgb ~= nil and floats3(rgb, what, self.view._lib) or nil
  item_ok(self, self.view._lib.C.cadaclysm_view_set_item_line_colour(self.view:_live("cadaclysm_view_set_item_line_colour"), self.id, layer, c))
end
--- Draws the item's edges in `rgb` (text or three numbers in 0..1), over the view's
--- View:set_edge_colour, the item's colour and a solid's own edge paint; nil takes the view's
--- colour again.
function Item:set_edge_colour(rgb) self:_line_colour(1, rgb, "set_edge_colour") end
--- The item's curves in `rgb`, over the view's curve colour and its colour; nil clears.
function Item:set_curve_colour(rgb) self:_line_colour(2, rgb, "set_curve_colour") end
--- The item's isocurves in `rgb`, over the view's isocurve colour and its colour; nil clears.
function Item:set_isocurve_colour(rgb) self:_line_colour(3, rgb, "set_isocurve_colour") end
-- The user layer the item is on, 0..31 (every item starts on 0): it draws while the layer is
-- on (View:user_layer) and in the viewports whose layer_mask has its bit. A layer past 31 is
-- refused.
function Item:set_user_layer(layer)
  number(layer, "user_layer layer")
  item_ok(self, self.view._lib.C.cadaclysm_view_set_item_layer(self.view:_live("cadaclysm_view_set_item_layer"), self.id, layer))
end
function Item:set_node_visible(node, on)
  local index = node_index(node, "node_visible node")
  item_ok(self, self.view._lib.C.cadaclysm_view_set_node_visible(self.view:_live("cadaclysm_view_set_node_visible"), self.id, index, on ~= false))
end
--- Colours `node` and its subtree: text (alpha 1) or three or four numbers; nil clears.
function Item:set_node_colour(node, rgba)
  local index = node_index(node, "node_colour node")
  local c = rgba4(rgba, "node_colour", self.view._lib)
  item_ok(self, self.view._lib.C.cadaclysm_view_set_node_color(self.view:_live("cadaclysm_view_set_node_color"), self.id, index, c))
end
--- Tint `node` toward rgba's colour by its alpha (text: alpha 1, the colour itself); nil clears.
function Item:set_node_highlight(node, rgba)
  local index = node_index(node, "node_highlight node")
  local c = rgba4(rgba, "node_highlight", self.view._lib)
  item_ok(self, self.view._lib.C.cadaclysm_view_set_node_highlight(self.view:_live("cadaclysm_view_set_node_highlight"), self.id, index, c))
end
function Item:frame_node(node)
  local index = node_index(node, "frame_node node")
  item_ok(self, self.view._lib.C.cadaclysm_view_frame_node(self.view:_live("cadaclysm_view_frame_node"), self.id, index))
end

-- ---- animations (view ABI 1.27) --------------------------------------------------------------
-- A block of its own: it adds no local to the main chunk (LuaJIT allows 200).
do
  local ALL_NODES = 4294967295   -- CADACLYSM_VIEW_ALL_NODES

  --- A binding of the animation's target `target` to `item` (an Item or its id), or to one of its
  --- `node`s (a node or its index; nil is the whole item). `play_animation` takes these, or plain
  --- tables of the same fields, or arrays `{ target, item [, node] }`.
  function M.AnimationBinding(target, item, node)
    return { target = target, item = item, node = node }
  end

  -- An item or an item's id as the id, refusing anything else, before the library.
  local function item_id(item, what)
    if type(item) == "table" then
      if item.id == nil then fail(what .. ": an item (or its id), not a table without an id", 4) end
      item = item.id
    end
    return uint(item, what, 2)
  end

  --- Plays `animation` (the kernel's `Animation`) on this view's timeline against `bindings`, a
  --- list of `AnimationBinding`s (or tables `{ target = , item = , node = }`, or arrays
  --- `{ target, item [, node] }`); returns the new track's id (1 or more). The view plays its own
  --- copy, so the animation may be closed at once. A nil animation or a refusal (no such item or
  --- node, a target bound twice...) raises the library's own message.
  function View:play_animation(animation, bindings)
    local h = nil
    if animation ~= nil then
      if type(animation) ~= "table" or animation._h == nil then
        fail("play_animation: an Animation, not " .. describe(animation), 2)
      end
      h = animation:_h()
    end
    if type(bindings) ~= "table" then fail("play_animation: a list of bindings, not " .. describe(bindings), 2) end
    local n = #bindings
    local raw = ffi.new("CadaclysmViewAnimationBinding[?]", math.max(n, 1))
    local keep = {}   -- the C strings, held until the call returns
    for k = 1, n do
      local b = bindings[k]
      if type(b) ~= "table" then fail(("binding %d: a binding, not %s"):format(k, describe(b)), 2) end
      local target, item, node = b.target, b.item, b.node
      if target == nil and item == nil then target, item, node = b[1], b[2], b[3] end
      if type(target) ~= "string" then fail(("binding %d: the target is a string, not %s"):format(k, describe(target)), 2) end
      if target:find("\0", 1, true) then fail(("binding %d: the target %q holds a NUL character"):format(k, target), 2) end
      if item == nil then fail(("binding %d: an item (or its id), not nil"):format(k), 2) end
      keep[k] = ffi.new("char[?]", #target + 1, target)
      raw[k - 1].target = keep[k]
      raw[k - 1].item = item_id(item, ("binding %d item"):format(k))
      raw[k - 1].node = node == nil and ALL_NODES or node_index(node, ("binding %d node"):format(k))
    end
    local id = tonumber(self._lib.C.cadaclysm_view_play_animation(self:_live("cadaclysm_view_play_animation"), h,
      n > 0 and raw or nil, n))
    if id == 0 then failure(self._lib, 2) end
    return id
  end

  --- Removes the track `track` (as `play_animation` returned it): what it animated goes back to
  --- the rest state. An unknown track raises the library's message.
  function View:remove_track(track)
    uint(track, "remove_track track")
    ok(self, self._lib.C.cadaclysm_view_timeline_remove(self:_live("cadaclysm_view_timeline_remove"), track))
  end

  --- Shows (nil or true) or hides (false) the item: a hidden item draws nothing, is not picked or
  --- snapped and is left out of what `frame` fits.
  function Item:set_visible(on)
    item_ok(self, self.view._lib.C.cadaclysm_view_set_item_visible(self.view:_live("cadaclysm_view_set_item_visible"), self.id, on ~= false))
  end

  --- Draws `nodes` (a list of nodes or indices) of the item x-ray, replacing its earlier ghosts;
  --- nil (or an empty list) clears them.
  function Item:set_node_ghosts(nodes)
    local a, n = nil, 0
    if nodes ~= nil then
      table_of(nodes, "set_node_ghosts nodes")
      n = #nodes
      a = ffi.new("uint32_t[?]", math.max(n, 1))
      for i = 1, n do a[i - 1] = node_index(nodes[i], ("set_node_ghosts node %d"):format(i)) end
    end
    item_ok(self, self.view._lib.C.cadaclysm_view_set_node_ghosts(self.view:_live("cadaclysm_view_set_node_ghosts"), self.id, a, n))
  end
end

-- ---- Machining and the timeline (1.7) ----------------------------------------------------

local TOOL_SHAPES = names({ "flat", "ball", "drill", "vbit", "bullnose" })
local COLOUR_BY = names({ "height", "tool", "deviation" })

local Machining = setmetatable({}, { __index = Item })
Machining.__index = Machining
M.Machining = Machining

-- A finite number, refused naming the field.
local function finite(v, what)
  if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
    fail(what .. ": a finite number, not " .. describe(v), 3)
  end
  return v
end

-- One `{ tool, gcode }` as the struct (Python's `_program`); the gcode text is kept in `keep`.
local function program_of(p, entry, keep)
  if type(p) ~= "table" then fail("programs: { tool, gcode } pairs, not " .. describe(p), 3) end
  local tool, gcode = p[1], p[2]
  if type(tool) ~= "table" or tool.number == nil or tool.shape == nil or tool.diameter == nil then
    fail("tool needs number, shape and diameter", 3)
  end
  local number_ = finite(tool.number, "tool number")
  if number_ ~= math.floor(number_) then fail(("tool number %s is not a whole number"):format(tostring(number_)), 3) end
  if number_ < 0 then fail(("tool number %d is negative"):format(number_), 3) end
  if number_ > UINT_MAX then fail(("tool number %d is past %d"):format(number_, UINT_MAX), 3) end
  local shape = type(tool.shape) == "string" and TOOL_SHAPES[tool.shape]
  if type(shape) ~= "number" then
    fail(("shape '%s': one of %s"):format(tostring(tool.shape), table.concat(TOOL_SHAPES._list, ", ")), 3)
  end
  entry.size, entry.tool_number, entry.tool_shape = ffi.sizeof("CadaclysmViewProgram"), number_, shape
  entry.tool_diameter = finite(tool.diameter, "tool diameter")
  entry.tool_flute_length = finite(tool.flute_length or 0, "tool flute_length")
  entry.tool_angle = finite(tool.angle or 0, "tool angle")
  entry.tool_corner_radius = finite(tool.corner_radius or 0, "tool corner_radius")
  if type(gcode) ~= "string" then fail("gcode: a string, not " .. describe(gcode), 3) end
  if gcode:find("\0", 1, true) then fail("gcode: a NUL character cannot be sent (the C string ends there)", 3) end
  keep[#keep + 1] = ffi.new("char[?]", #gcode + 1, gcode)
  entry.gcode = keep[#keep]
end

-- A part's `{ positions, indices }` as C arrays (Python's `_part_arrays`' checks and words).
local function part_of(part)
  if type(part) ~= "table" then fail("part: { positions = ..., indices = ... }, not " .. describe(part), 3) end
  local positions, indices = table_of(part.positions, "part positions"), table_of(part.indices, "part indices")
  local np, ni = #positions, #indices
  for k = 1, ni do
    local i = indices[k]
    if type(i) ~= "number" or i ~= math.floor(i) then fail("part indices must be whole numbers", 3) end
    if i < 0 then fail("part indices must not be negative", 3) end
    if i > UINT_MAX then fail(("part indices: %d is past %d"):format(i, UINT_MAX), 3) end
  end
  for k = 1, np do finite(positions[k], ("part positions: item %d"):format(k)) end
  if np % 3 ~= 0 then fail(("part positions: %d numbers is not a whole number of x y z triples"):format(np), 3) end
  if ni % 3 ~= 0 then fail(("part indices: %d is not a whole number of triangles"):format(ni), 3) end
  local top = -1
  for k = 1, ni do if indices[k] > top then top = indices[k] end end
  if top >= np / 3 then fail(("part indices: %d is past the last of %d vertices"):format(top, np / 3), 3) end
  local p, i = carray("float", positions, "part positions"), carray("uint32_t", indices, "part indices")
  return p, i, np / 3, ni
end

--- A CAM job on a stock, paused at its start, as Python's View.show_machining: `programs` a list of
--- `{ tool, gcode }` in run order -- `tool` a table of number, shape ("flat", "ball", "drill", "vbit",
--- "bullnose"), diameter and, where given, flute_length, angle (a V-bit's included angle, radians), corner_radius (a bull-nose's);
--- `stock` `{ {x, y, z}, {x, y, z} }` (min, max); `part` nil or `{ positions = {...}, indices = {...} }`
--- (flat lists, three numbers a vertex and three indices a triangle) for colouring by deviation;
--- `options` nil or a table of cell, tolerance, skin and rapid_rate (absent: the library's defaults).
--- Play it with View:play().
function View:show_machining(programs, stock, part, options)
  table_of(programs, "programs")
  if options ~= nil and type(options) ~= "table" then fail("show_machining options: a table, not " .. describe(options), 2) end
  options = options or {}
  local n = #programs
  local raw = ffi.new("CadaclysmViewProgram[?]", math.max(n, 1))
  local keep = {}   -- the locals raw, keep, pp and pi hold the arrays the struct points into across the call
  for k = 1, n do program_of(programs[k], raw[k - 1], keep) end
  local m = ffi.new("CadaclysmViewMachining")
  m.size, m.program_count, m.programs = ffi.sizeof("CadaclysmViewMachining"), n, raw
  if type(stock) ~= "table" or type(stock[1]) ~= "table" or type(stock[2]) ~= "table" then
    fail("stock: { {minX, minY, minZ}, {maxX, maxY, maxZ} }, not " .. describe(stock), 2)
  end
  if #stock[1] ~= 3 or #stock[2] ~= 3 then fail("stock: three numbers a corner", 2) end
  for a = 1, 3 do
    m.stock_min[a - 1] = finite(stock[1][a], "stock min")
    m.stock_max[a - 1] = finite(stock[2][a], "stock max")
  end
  local pp, pi
  if part ~= nil then
    local vertices, count
    pp, pi, vertices, count = part_of(part)
    m.part_positions, m.part_indices, m.part_vertex_count, m.part_index_count = pp, pi, vertices, count
  end
  m.cell = finite(options.cell or 0, "show_machining cell")
  m.tolerance = finite(options.tolerance or 0, "show_machining tolerance")
  m.rapid_rate = finite(options.rapid_rate or 0, "show_machining rapid_rate")
  if options.skin ~= nil then m.skin, m.skin_set = finite(options.skin, "show_machining skin"), 1 end
  local id = self._lib.C.cadaclysm_view_show_machining(self:_live("cadaclysm_view_show_machining"), m)
  local item = setmetatable(self:_item(id, nil), Machining)
  return item
end

--- Jumps the timeline to the end of move `move` (0: the untouched stock).
function Machining:seek_move(move)
  if type(move) ~= "number" or move ~= math.floor(move) or move < 0 or move > UINT_MAX then
    fail("seek_move: a whole number of moves, 0 or more, not " .. describe(move), 2)
  end
  item_ok(self, self.view._lib.C.cadaclysm_view_machining_seek(self.view:_live("cadaclysm_view_machining_seek"), self.id, move))
end
--- "height", "tool" or "deviation" (the last needs a part).
function Machining:set_colour_by(mode)
  local m = type(mode) == "string" and COLOUR_BY[mode]
  if type(m) ~= "number" then
    fail(("mode '%s': one of %s"):format(tostring(mode), table.concat(COLOUR_BY._list, ", ")), 2)
  end
  item_ok(self, self.view._lib.C.cadaclysm_view_machining_colour_by(self.view:_live("cadaclysm_view_machining_colour_by"), self.id, m))
end
--- The toolpath and the tool, on or off (nil is on).
function Machining:set_overlays(path, tool)
  item_ok(self, self.view._lib.C.cadaclysm_view_machining_overlays(self.view:_live("cadaclysm_view_machining_overlays"), self.id, path ~= false, tool ~= false))
end
--- `moves`, `move` (done, as of the last draw), the heights' grid (`nx`, `ny`, `cell`, `min`) and the
--- job's `cycle_time` in seconds.
--- 1.45: where world `point` ({ x, y, z }, a pick's `point`) falls on this finite-element mesh (OCCT's MeshVS node
--- and element selection): { element, node, node_point = { x, y, z }, distance } -- the element whose drawn faces lie
--- nearest it, that element's node nearest it (both numbered from 0, as given to View:show_fe_mesh), the node where it
--- is drawn (deformed and placed as the item is), and the distance to the faces. The library refuses a point not
--- finite, or where it shows no finite-element meshes, in its own words.
function M.FeMesh:pick(point)
  if point == nil then fail("pick point: 3 numbers, not nil", 2) end
  local p = exactly("float", point, 3, "pick point")
  local out = ffi.new("CadaclysmViewFePick")
  out.size = ffi.sizeof("CadaclysmViewFePick")
  item_ok(self, self.view._lib.C.cadaclysm_view_fe_pick(self.view:_live("cadaclysm_view_fe_pick"), self.id, p, out))
  return { element = tonumber(out.element), node = tonumber(out.node),
    node_point = { tonumber(out.node_point[0]), tonumber(out.node_point[1]), tonumber(out.node_point[2]) },
    distance = tonumber(out.distance) }
end

function Machining:info()
  local out = ffi.new("CadaclysmViewMachiningInfo")
  out.size = ffi.sizeof("CadaclysmViewMachiningInfo")
  item_ok(self, self.view._lib.C.cadaclysm_view_machining_info(self.view:_live("cadaclysm_view_machining_info"), self.id, out))
  return { moves = tonumber(out.moves), move = tonumber(out.move), nx = tonumber(out.nx), ny = tonumber(out.ny),
    cell = tonumber(out.cell), min = { tonumber(out.min[0]), tonumber(out.min[1]) }, cycle_time = tonumber(out.cycle_time) }
end
--- The stock's heights now: a 1-based table of nx * ny numbers, row y then x (z[j * nx + i + 1]); waits for the GPU.
function Machining:heights()
  local info = self:info()
  local n = info.nx * info.ny
  local z = ffi.new("float[?]", math.max(n, 1))
  item_ok(self, self.view._lib.C.cadaclysm_view_machining_heights(self.view:_live("cadaclysm_view_machining_heights"), self.id, z, n))
  local out = {}
  for k = 0, n - 1 do out[k + 1] = z[k] end
  return out
end

--- Plays the timeline at `speed` (default 1) times real time; it stops at its end unless loop() is on.
function View:play(speed)
  ok(self, self._lib.C.cadaclysm_view_timeline_play(self:_live("cadaclysm_view_timeline_play"), finite(speed == nil and 1 or speed, "play speed")))
end
function View:pause() ok(self, self._lib.C.cadaclysm_view_timeline_pause(self:_live("cadaclysm_view_timeline_pause"))) end
--- Sets the clock, clamped to [0, duration].
function View:seek(seconds)
  ok(self, self._lib.C.cadaclysm_view_timeline_seek(self:_live("cadaclysm_view_timeline_seek"), finite(seconds, "seek seconds")))
end
--- Loops the timeline (nil is on; false is off).
function View:set_loop(on) ok(self, self._lib.C.cadaclysm_view_timeline_set_loop(self:_live("cadaclysm_view_timeline_set_loop"), on ~= false)) end
function View:time() return tonumber(self._lib.C.cadaclysm_view_timeline_time(self:_live("cadaclysm_view_timeline_time"))) end
function View:duration() return tonumber(self._lib.C.cadaclysm_view_timeline_duration(self:_live("cadaclysm_view_timeline_duration"))) end
function View:playing() return self._lib.C.cadaclysm_view_timeline_playing(self:_live("cadaclysm_view_timeline_playing")) == true end
--- One line per track at the clock's time, e.g. "move 370 of 638 · T1 flat 6 mm · X12.3 Y-4.0 Z7.0".
function View:status()
  local p = self:_live("cadaclysm_view_timeline_status")
  local n = tonumber(self._lib.C.cadaclysm_view_timeline_status(p, nil, 0))
  while n > 0 do
    local buf = ffi.new("char[?]", n + 1)
    local got = tonumber(self._lib.C.cadaclysm_view_timeline_status(p, buf, n + 1))
    if got < n + 1 then
      local lines = {}
      if got == 0 then return lines end   -- the line emptied between the two calls
      for line in (ffi.string(buf, got) .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
      return lines
    end
    n = got   -- the line grew between the two calls: ask again with room for it
  end
  return {}
end

-- ---- show() and view() on the objects ------------------------------------------------------

-- The camera the options ask for: the top view straight down, any other angle an orbit from the
-- front, then the fit -- `frame(0)`, and for a node `frame_node` -- and only then the zoom, since
-- framing resets the distance a zoom sets (Python's `_aim` and `_zoom`). The camera calls here are
-- not checked, as Python's are; `fit`'s own refusals (a node's) are.
local function aim(v, o, fit)
  local C, p = v._lib.C, v:_live("cadaclysm_view_standard")
  if o.elevation >= math.pi / 2 - 1e-9 and math.abs(o.azimuth + math.pi / 2) < 1e-9 then
    C.cadaclysm_view_standard(p, STANDARD.top)
  else
    C.cadaclysm_view_standard(p, STANDARD.front)
    local dx = -(o.azimuth + math.pi / 2) / ORBIT_PER_PIXEL
    local dy = o.elevation / ORBIT_PER_PIXEL
    if dx ~= 0 or dy ~= 0 then C.cadaclysm_view_orbit(p, dx, dy) end
  end
  C.cadaclysm_view_frame(p, 0)
  fit()
  if o.zoom and o.zoom > 0 then C.cadaclysm_view_zoom(p, math.log(o.zoom) / -math.log(ZOOM_PER_STEP)) end
end

local function title_of(obj, kind)
  local scene = kind == "node" and obj.scene or obj
  if kind == "scene" or kind == "node" then
    local file = tostring(rawget(scene, "path") or ""):match("[^/\\]*$")
    if file and file ~= "" then return file end
    return "Cadaclysm"
  end
  return "Solid"
end

--- obj:show() (`orbit` false) and obj:view() (true), by handle on every library: a fresh view.
--- On the wgpu library both run until the window is closed (show returns nothing, view the
--- camera and last pick); elsewhere (the terminal, a library of your own) show prints a still.
--- `transforms`, for a scene (Pose:show): one posed world transform per node, set on its item first.
--- options: view ("front", "back", "left", "right", "top", "bottom", "iso", or { azimuth, elevation }),
--- azimuth/az, elevation/el (radians), zoom, up ("y"|"z"), edges, width, height, title, rgb (colour text or three
--- numbers), tolerance (a Solid's).
function M._present(obj, opts, orbit, transforms)
  if opts ~= nil and type(opts) ~= "table" then fail("options are a table, not " .. describe(opts), 2) end
  opts = opts or {}
  local kind = kind_of(obj)
  if kind == nil then fail("show: a Solid, Scene or Node, not " .. describe(obj), 2) end
  local owner = transforms ~= nil and "Pose" or kind == "solid" and "Solid" or kind == "scene" and "Scene" or "Node"
  local mode = orbit and "view" or "show"
  if opts.tolerance ~= nil and kind ~= "solid" then
    fail(("%s.%s takes no tolerance: a document is drawn at the tolerance it was read with"):format(owner, mode), 2)
  end
  local base = opts.view or "iso"
  local base_az, base_el
  if type(base) == "table" then
    base_az, base_el = base[1], base[2]
    if #base ~= 2 or type(base_az) ~= "number" or type(base_el) ~= "number" then
      fail("view: an { azimuth, elevation } pair, or one of " .. table.concat(VIEW_LIST, ", "), 2)
    end
  else
    local named = type(base) == "string" and VIEWS[base]
    if not named then fail(("view %s: one of %s"):format(describe(base), table.concat(VIEW_LIST, ", ")), 2) end
    base_az, base_el = named[1], named[2]
  end
  local up = tostring(opts.up or "z"):lower()
  if up ~= "y" and up ~= "z" then fail("up " .. describe(opts.up) .. ": 'y' or 'z'", 2) end
  local width, height = opts.width or 0, opts.height or 0
  if type(width) ~= "number" or type(height) ~= "number" or width < 0 or height < 0 then
    fail(("width=%s, height=%s: a size is pixels, 0 or more (0 = the library decides)"):format(tostring(width), tostring(height)), 2)
  end
  local o = {
    azimuth = number(opts.azimuth or opts.az or base_az, "azimuth"),
    elevation = number(opts.elevation or opts.el or base_el, "elevation"),
    zoom = opts.zoom ~= nil and number(opts.zoom, "zoom") or nil,
    edges = opts.edges ~= false,
  }
  local tolerance = kind == "solid" and opts.tolerance or nil
  local lib = M.current()
  pcall(io.stdout.flush, io.stdout)
  pcall(io.stderr.flush, io.stderr)
  local v = View.new({ title = opts.title or title_of(obj, kind), width = width, height = height, up = up })
  local result
  local done, err = pcall(function()
    local item = v:show(obj, opts.rgb, tolerance)
    if transforms ~= nil then item:set_node_transforms(transforms) end
    v:set_layer("edges", o.edges)
    aim(v, o, kind == "node" and function() item:frame_node(obj.index) end or function() end)
    if not orbit and lib.kind ~= "wgpu" then v:draw() return end
    result = v:run()
  end)
  v:close()
  if not done then error(err, 0) end
  if orbit then return result end
end

return M
