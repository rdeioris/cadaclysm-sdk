// view.hpp -- draw through a view library (cadaclysm_view.h), opened at run time: by
// default the GPU window (cadaclysm_view, on wgpu) on Windows where it is found, else the
// terminal (cadaclysm_terminal), and elsewhere the terminal, else the GPU window; the GPU
// window after view::use_wgpu(), the terminal after view::use_terminal(), any other with
// view::use(path). Python's cadaclysm.view, in C++: View, Item, the library choice, pump, text (show_text, set_text, load_font), and show()/view()
// on Solid, Scene, Node and Pose.
//
// Header-only; nothing of the view is linked. CMake: link cadaclysm::view_loader (the
// include directories, the library directory compiled in as CADACLYSM_VIEW_LIBRARY_DIR,
// dlopen) and cadaclysm::blacksmith (this header includes cadaclysm_blacksmith.hpp).
// cadaclysm::view is the linked C library instead, for hosts calling cadaclysm_view.h
// directly. On Windows this header includes <windows.h>, through view_loader.h, with
// WIN32_LEAN_AND_MEAN and NOMINMAX (wingdi's macros, ERROR among them, remain).
//
// Every call that can fail returns a Result (Origin::view); nothing throws. A View belongs
// to the thread that made it (on macOS the main thread): another thread's call is refused.
// Lifetimes: an item of a Solid or a Scene keeps it alive, and Scene::close() first removes
// the items of this thread's views that show it; an item of a Node borrows from the Node's
// Scene, as everything in cadaclysm.hpp does -- keep the Scene while it is shown. show() and
// view() draw in a view of their own that Scene::close() does not see while they run: do not
// close the Scene they draw (a Node's or a Pose's included) from another thread meanwhile.
//
// show() flushes C stdio (fflush(NULL)) before a terminal still; std::cout shares that
// buffer unless std::ios::sync_with_stdio(false), which needs its own std::cout.flush().
// view_loader.h's functions are static inline (CVL_API), called from this header's inline
// functions: each translation unit has its own copies, which is harmless (they keep no state).
#ifndef CADACLYSM_VIEW_HPP
#define CADACLYSM_VIEW_HPP

#include "cadaclysm_blacksmith.hpp"
#include "view_loader.h"

#include <algorithm>
#include <array>
#include <cctype>
#include <cmath>
#include <cstddef>
#include <functional>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <limits>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <string_view>
#include <thread>
#include <type_traits>
#include <utility>
#include <vector>

#ifndef CADACLYSM_VIEW_LIBRARY_DIR
#define CADACLYSM_VIEW_LIBRARY_DIR ""
#endif

// The level-of-detail struct as the library reads it: three u32, 12 bytes.
static_assert(sizeof(CadaclysmViewLod) == 12, "CadaclysmViewLod is size, min_triangles, motion: 12 bytes");
static_assert(offsetof(CadaclysmViewLod, min_triangles) == 4 && offsetof(CadaclysmViewLod, motion) == 8,
              "CadaclysmViewLod's fields are at 0, 4 and 8");
// The pick answer as 1.30 writes it: size, item, node, face, clicks, has_point, point[3] (1.8),
// overlay (1.24), viewport_label (1.28), segment and distance_px (1.30), has_t and t (1.36).
static_assert(sizeof(CadaclysmViewPick) == 64, "CadaclysmViewPick (1.36) is 64 bytes");
static_assert(offsetof(CadaclysmViewPick, clicks) == 16 && offsetof(CadaclysmViewPick, has_point) == 20 &&
                  offsetof(CadaclysmViewPick, point) == 24 && offsetof(CadaclysmViewPick, overlay) == 36 &&
                  offsetof(CadaclysmViewPick, viewport_label) == 40 && offsetof(CadaclysmViewPick, segment) == 44 &&
                  offsetof(CadaclysmViewPick, distance_px) == 48 && offsetof(CadaclysmViewPick, has_t) == 52 &&
                  offsetof(CadaclysmViewPick, t) == 56,
              "CadaclysmViewPick's fields are at 16, 20, 24, (1.24's overlay) 36, (1.28's viewport_label) 40, (1.30's segment, distance_px) 44, 48 and (1.36's has_t, t) 52, 56");
static_assert(sizeof(CadaclysmViewEventPick) == 40, "the event's pick, frozen at 1.26");
// The overlay structs as 1.24 reads them: 80 and 48 bytes; CadaclysmViewText's order at 112.
static_assert(sizeof(CadaclysmViewOverlay) == 80 && offsetof(CadaclysmViewOverlay, offset) == 24 &&
                  offsetof(CadaclysmViewOverlay, stroke_width) == 72,
              "CadaclysmViewOverlay (1.24) is 80 bytes, offset at 24, stroke_width at 72");
static_assert(sizeof(CadaclysmViewOverlayImage) == 48 && offsetof(CadaclysmViewOverlayImage, order) == 44,
              "CadaclysmViewOverlayImage (1.24) is 48 bytes, order at 44");
static_assert(offsetof(CadaclysmViewText, order) == 112, "CadaclysmViewText's order (1.24) is at 112");
// The animation binding as 1.27 reads it: target (a pointer), item, node -- 16 bytes on 64-bit.
static_assert(sizeof(void*) != 8 || (sizeof(CadaclysmViewAnimationBinding) == 16 &&
                                     offsetof(CadaclysmViewAnimationBinding, item) == 8 &&
                                     offsetof(CadaclysmViewAnimationBinding, node) == 12),
              "CadaclysmViewAnimationBinding (1.27) is 16 bytes, item at 8, node at 12");
// The snap structs as 1.22 reads and writes them: settings size, kinds, aperture_px, marker
// (16 bytes); the answer size, kind, point[3] (doubles), item, node, face, edge, tangent[3],
// axis[3], radius, distance_px, clicks (88 bytes; the event's frozen copy), and 1.30's label[32],
// locked, locked_angle, guide_count, pad0, guides[12] (232 bytes).
static_assert(sizeof(CadaclysmViewSnapSettings) == 16 && offsetof(CadaclysmViewSnapSettings, aperture_px) == 8 &&
                  offsetof(CadaclysmViewSnapSettings, marker) == 12,
              "CadaclysmViewSnapSettings (1.22) is 16 bytes, aperture_px at 8, marker at 12");
static_assert(sizeof(CadaclysmViewEventSnap) == 88 && offsetof(CadaclysmViewEventSnap, point) == 8 &&
                  offsetof(CadaclysmViewEventSnap, item) == 32 && offsetof(CadaclysmViewEventSnap, tangent) == 48 &&
                  offsetof(CadaclysmViewEventSnap, radius) == 72 && offsetof(CadaclysmViewEventSnap, clicks) == 84,
              "CadaclysmViewEventSnap (1.22) is 88 bytes, point at 8, item at 32, tangent at 48, radius at 72, clicks at 84");
static_assert(sizeof(CadaclysmViewSnap) == 232 && offsetof(CadaclysmViewSnap, point) == 8 &&
                  offsetof(CadaclysmViewSnap, item) == 32 && offsetof(CadaclysmViewSnap, tangent) == 48 &&
                  offsetof(CadaclysmViewSnap, radius) == 72 && offsetof(CadaclysmViewSnap, clicks) == 84 &&
                  offsetof(CadaclysmViewSnap, label) == 88 && offsetof(CadaclysmViewSnap, guides) == 136,
              "CadaclysmViewSnap (1.30) is 232 bytes, its 1.22 fields where they were, label at 88, guides at 136");
static_assert(sizeof(CadaclysmViewRectHit) == 12, "CadaclysmViewRectHit (1.30) is 12 bytes");
// The clip plane as 1.40 reads and writes it: size, cap, point[3], normal[3], cap_colour[3],
// hatch, hatch_colour[3], hatch_angle, hatch_spacing, hatch_width (1.31's 96 bytes), then
// outline, outline_colour[3], outline_width, reserved (1.32's 120), then cap_alpha,
// reserved_1_40 -- 128 bytes, no padding.
static_assert(sizeof(CadaclysmViewClipPlane) == 128 && offsetof(CadaclysmViewClipPlane, point) == 8 &&
                  offsetof(CadaclysmViewClipPlane, normal) == 32 && offsetof(CadaclysmViewClipPlane, cap_colour) == 56 &&
                  offsetof(CadaclysmViewClipPlane, hatch) == 68 && offsetof(CadaclysmViewClipPlane, hatch_colour) == 72 &&
                  offsetof(CadaclysmViewClipPlane, hatch_width) == 92 && offsetof(CadaclysmViewClipPlane, outline) == 96 &&
                  offsetof(CadaclysmViewClipPlane, outline_colour) == 100 &&
                  offsetof(CadaclysmViewClipPlane, outline_width) == 112 && offsetof(CadaclysmViewClipPlane, reserved) == 116 &&
                  offsetof(CadaclysmViewClipPlane, cap_alpha) == 120 &&
                  offsetof(CadaclysmViewClipPlane, reserved_1_40) == 124,
              "CadaclysmViewClipPlane (1.40) is 128 bytes, point at 8, normal at 32, cap_colour at 56, hatch at 68, outline at 96, "
              "cap_alpha at 120");
// The decal as 1.40 reads it (64-bit): size, image, image_len, projection, centre[3], right[3],
// up[3], width, height, depth, mode, repeat[2], faces, face_count -- 152 bytes.
static_assert(sizeof(void*) != 8 || (sizeof(CadaclysmViewDecal) == 152 && offsetof(CadaclysmViewDecal, image) == 8 &&
                                     offsetof(CadaclysmViewDecal, centre) == 24 && offsetof(CadaclysmViewDecal, mode) == 120 &&
                                     offsetof(CadaclysmViewDecal, repeat) == 124 && offsetof(CadaclysmViewDecal, faces) == 136 &&
                                     offsetof(CadaclysmViewDecal, face_count) == 144),
              "CadaclysmViewDecal (1.40) is 152 bytes, centre at 24, mode at 120, faces at 136");
// The FE mesh and colour scale as 1.45 reads them (64-bit): size, node_count, nodes, elements,
// element_count, element_kind, element_kinds, values, element_values, ramp, edges, range[2] --
// 72 bytes, displacements, deform_scale, bands -- 88; size, ramp, range[2], anchor, labels,
// offset[2], bar[2], text_height, order, title, bands -- 64 bytes.
static_assert(sizeof(void*) != 8 || (sizeof(CadaclysmViewFeMesh) == 88 && offsetof(CadaclysmViewFeMesh, nodes) == 8 &&
                                     offsetof(CadaclysmViewFeMesh, element_count) == 24 &&
                                     offsetof(CadaclysmViewFeMesh, element_kinds) == 32 &&
                                     offsetof(CadaclysmViewFeMesh, ramp) == 56 && offsetof(CadaclysmViewFeMesh, range) == 64 &&
                                     offsetof(CadaclysmViewFeMesh, displacements) == 72 &&
                                     offsetof(CadaclysmViewFeMesh, deform_scale) == 80 &&
                                     offsetof(CadaclysmViewFeMesh, bands) == 84),
              "CadaclysmViewFeMesh (1.45) is 88 bytes, nodes at 8, element_count at 24, ramp at 56, range at 64, "
              "displacements at 72, deform_scale at 80, bands at 84");
// The FE vectors as 1.45 reads them (64-bit): size, point_count, points, vectors, ramp, has_rgb,
// rgb[3], scale, range[2] -- 56 bytes.
static_assert(sizeof(void*) != 8 || (sizeof(CadaclysmViewFeVectors) == 56 && offsetof(CadaclysmViewFeVectors, points) == 8 &&
                                     offsetof(CadaclysmViewFeVectors, vectors) == 16 &&
                                     offsetof(CadaclysmViewFeVectors, ramp) == 24 && offsetof(CadaclysmViewFeVectors, rgb) == 32 &&
                                     offsetof(CadaclysmViewFeVectors, scale) == 44 && offsetof(CadaclysmViewFeVectors, range) == 48),
              "CadaclysmViewFeVectors (1.45) is 56 bytes, points at 8, ramp at 24, rgb at 32, scale at 44, range at 48");
// The FE pick as 1.45 writes it: size, element, node, node_point[3], distance -- 28 bytes.
static_assert(sizeof(CadaclysmViewFePick) == 28 && offsetof(CadaclysmViewFePick, node_point) == 12 &&
                  offsetof(CadaclysmViewFePick, distance) == 24,
              "CadaclysmViewFePick (1.45) is 28 bytes, node_point at 12, distance at 24");
static_assert(sizeof(void*) != 8 || (sizeof(CadaclysmViewColourScale) == 64 &&
                                     offsetof(CadaclysmViewColourScale, anchor) == 16 &&
                                     offsetof(CadaclysmViewColourScale, offset) == 24 &&
                                     offsetof(CadaclysmViewColourScale, order) == 44 &&
                                     offsetof(CadaclysmViewColourScale, title) == 48 &&
                                     offsetof(CadaclysmViewColourScale, bands) == 56),
              "CadaclysmViewColourScale (1.45) is 64 bytes, anchor at 16, offset at 24, order at 44, title at 48, bands at 56");
static_assert(sizeof(CadaclysmViewOrientation) == 24 && offsetof(CadaclysmViewOrientation, offset) == 8 &&
                  offsetof(CadaclysmViewOrientation, side) == 16 && offsetof(CadaclysmViewOrientation, order) == 20,
              "CadaclysmViewOrientation (1.45) is 24 bytes, offset at 8, side at 16, order at 20");

namespace cadaclysm {
inline namespace CADACLYSM_ABI {

// How a View is made: its own window's title and size (0: the library's), the surfaces
// (exact or triangles), and Y up.
struct ViewOptions {
    std::string title;
    std::uint32_t width = 0, height = 0;
    bool triangles = false;
    bool y_up = false;
};

// show()/view()'s keywords, as Python's: view (front, back, left, right, top, bottom, iso;
// "" the object's default, iso), azimuth/elevation (radians) over it, zoom (a multiple of the fit; 0
// the fit), up ("y" or "z"; unset: the scene's own up axis, "z" for a solid), edges, the
// window's size (0: the library's), hint (the terminal's graphics protocol for this draw),
// title ("": the scene's file name, "Solid" for a solid), and a solid's tolerance (unset:
// 0.05; refused for a Scene, Node or Pose, which is drawn at the tolerance it was read with).
struct ShowOptions {
    std::string view;
    std::optional<double> azimuth, elevation;
    double zoom = 0.0;
    std::optional<std::string> up;
    bool edges = true;
    std::uint32_t width = 0, height = 0;
    std::string hint;
    std::string title;
    std::optional<double> tolerance;
};

// What a pick found: the item, the scene node (or the solid's 0) and the face; `clicks` 2
// for a double click's pick, else 1; `point` where the ray met the model, in the coordinates
// the items were shown in -- std::nullopt where the library read no depth (no hit, a
// machining stock, the terminal library). `overlay` (1.24): the item is an overlay -- it was over
// the pixel, so nothing of the scene beneath it was picked (`face` a text overlay's line, else 0).
struct ViewPick {
    std::uint32_t item = 0, node = 0, face = 0;
    std::uint32_t clicks = 0;
    std::optional<std::array<float, 3>> point;
    bool overlay = false;
    // 1.28: the viewport whose label (View::set_viewport_label) was over the pixel -- `item` is
    // 0 then -- else -1.
    std::int32_t viewport_label = -1;
    // 1.30: the wire hit's segment -- a show_lines segment, a show_curves Bezier, a kernel
    // solid's edge index -- or std::nullopt for a face, a point, a glyph or a label; and the
    // cursor's distance to the hit in device pixels (0 for a face).
    std::optional<std::uint32_t> segment;
    float distance_px = 0.0f;
    // 1.36: the curve parameter at the hit of a show_nurbs curve; std::nullopt for anything else.
    std::optional<double> t;
};

// What a rectangle pick hit (View::pick_rect, view ABI 1.30): CADACLYSM_VIEW_HIT_*.
enum class HitKind : std::uint32_t {
    Face = CADACLYSM_VIEW_HIT_FACE,
    Node = CADACLYSM_VIEW_HIT_NODE,
    Segment = CADACLYSM_VIEW_HIT_SEGMENT,
    Edge = CADACLYSM_VIEW_HIT_EDGE,
    Point = CADACLYSM_VIEW_HIT_POINT,
};

// One thing View::pick_rect found: its item, what it is -- a face (numbered as pick numbers
// it), a node of an item with no face ranges, a lines item's segment or a curves item's
// Bezier, a kernel solid's or read scene's edge (its kernel edge index), a point's or glyph's
// index -- and that index.
struct RectHit {
    std::uint32_t item = 0;
    HitKind kind = HitKind::Face;
    std::uint32_t index = 0;
};

// What a snap found, as Python's Snap: its kind ("vertex", "midpoint", "centre", "quadrant",
// "edge", "face", "grid", "plane", and 1.30's "end", "intersection", "point" and "alignment"; "" where nothing in the kinds set_snap chose lay within
// the aperture, or snapping is off), the point snapped to, in world coordinates, the item,
// node and face it lies on, its edge (std::nullopt for a face, grid or plane snap), the
// edge's unit tangent there, a circular edge's axis and radius (zeros otherwise), how many
// pixels the cursor was from it, and `clicks`: 0 for snap() and a hover, 1 for a click's
// snap, 2 for a double click's.
struct ViewSnap {
    std::string kind;
    std::array<double, 3> point{};
    std::uint32_t item = 0, node = 0, face = 0;
    std::optional<std::uint32_t> edge;
    std::array<float, 3> tangent{}, axis{};
    double radius = 0.0;
    float distance_px = 0.0f;
    std::uint32_t clicks = 0;
    // 1.30: a "point" snap's label (Item::set_snap_points), else the kind's name; the lock's
    // angle in radians (0..2pi) where View::set_snap_base turned the point, else std::nullopt;
    // and 0 to 2 guides, each its start then end (x, y, z twice) in world coordinates: alignment
    // guides, or the lock's ray.
    std::string label;
    std::optional<float> locked_angle;
    std::vector<std::array<double, 6>> guides;
};

// How a left drag moves the camera: about the target (orbit) or turning about the eye (fly).
// A fly key (W, A, S, D, E, Q) through View::input enters fly mode and it stays after the key
// is let go; Tab toggles it; frame(), standard() and focus() leave it.
enum class Navigation : std::uint32_t { orbit = CADACLYSM_VIEW_NAVIGATION_ORBIT, fly = CADACLYSM_VIEW_NAVIGATION_FLY };

namespace detail {
// A library's pick answer as a ViewPick.
inline ViewPick pick_of(const CadaclysmViewPick& raw) {
    ViewPick p;
    p.item = raw.item;
    p.node = raw.node;
    p.face = raw.face;
    p.clicks = raw.clicks;
    if (raw.has_point) p.point = std::array<float, 3>{raw.point[0], raw.point[1], raw.point[2]};
    p.overlay = raw.overlay != 0;
    p.viewport_label = raw.viewport_label;
    if (raw.segment != 0xFFFFFFFFu) p.segment = raw.segment;
    p.distance_px = raw.distance_px;
    if (raw.has_t) p.t = raw.t;
    return p;
}
// A raw pick buffer that says nothing: item 0, -1 (no label hit) and segment UINT32_MAX (1.30: no
// wire) as the library writes them -- a library that leaves a field reads as none.
inline CadaclysmViewPick no_raw_pick() {
    CadaclysmViewPick raw{};
    raw.size = sizeof raw;
    raw.viewport_label = -1;
    raw.segment = 0xFFFFFFFFu;
    return raw;
}
// An input event's pick (CadaclysmViewEventPick, the 1.26 layout, 40 bytes) as a ViewPick;
// the label hit is the event's own pick_viewport_label (1.28), passed as `label`, and the
// segment and distance its pick_segment and pick_distance_px (1.30).
inline ViewPick pick_of(const CadaclysmViewEventPick& raw, std::int32_t label, std::uint32_t segment, float distance_px,
                        std::uint32_t has_t = 0, double t = 0.0) {
    ViewPick p;
    p.item = raw.item;
    p.node = raw.node;
    p.face = raw.face;
    p.clicks = raw.clicks;
    if (raw.has_point) p.point = std::array<float, 3>{raw.point[0], raw.point[1], raw.point[2]};
    p.overlay = raw.overlay != 0;
    p.viewport_label = label;
    if (segment != 0xFFFFFFFFu) p.segment = segment;
    p.distance_px = distance_px;
    if (has_t) p.t = t;
    return p;
}
// The CADACLYSM_VIEW_SNAP_* kinds by the names set_snap takes and ViewSnap::kind reports.
struct SnapKindName {
    const char* name;
    std::uint32_t bit;
};
inline constexpr SnapKindName snap_kinds[] = {
    {"vertex", CADACLYSM_VIEW_SNAP_VERTEX}, {"midpoint", CADACLYSM_VIEW_SNAP_MIDPOINT},
    {"centre", CADACLYSM_VIEW_SNAP_CENTRE}, {"quadrant", CADACLYSM_VIEW_SNAP_QUADRANT},
    {"edge", CADACLYSM_VIEW_SNAP_EDGE},     {"face", CADACLYSM_VIEW_SNAP_FACE},
    {"grid", CADACLYSM_VIEW_SNAP_GRID},     {"plane", CADACLYSM_VIEW_SNAP_PLANE},
    {"end", CADACLYSM_VIEW_SNAP_END},       {"intersection", CADACLYSM_VIEW_SNAP_INTERSECTION},
    {"point", CADACLYSM_VIEW_SNAP_POINT},   {"alignment", CADACLYSM_VIEW_SNAP_ALIGNMENT},
};
// The 1.30 fields of a snap answer, from a CadaclysmViewSnap or an input event's snap_* tail:
// the label up to its NUL, the lock's angle where `locked`, and at most two guides (a
// guide_count past 2 never reads past the twelve doubles).
inline void snap_tail(ViewSnap& s, const char (&label)[32], std::uint32_t locked, float locked_angle,
                      std::uint32_t guide_count, const double (&guides)[12]) {
    std::size_t n = 0;
    while (n < sizeof label && label[n]) ++n;
    s.label.assign(label, n);
    if (locked) s.locked_angle = locked_angle;
    const std::uint32_t count = guide_count < 2u ? guide_count : 2u;
    for (std::uint32_t g = 0; g < count; ++g) {
        std::array<double, 6> guide{};
        for (std::size_t k = 0; k < 6; ++k) guide[k] = guides[6 * g + k];
        s.guides.push_back(guide);
    }
}
// A library's snap answer (or an input event's frozen 1.22 snap) as a ViewSnap, without the
// 1.30 fields: snap_tail adds them.
template <class Raw>
inline ViewSnap snap_head(const Raw& raw) {
    ViewSnap s;
    if (raw.kind) {
        s.kind = std::to_string(raw.kind);
        for (const SnapKindName& k : snap_kinds)
            if (k.bit == raw.kind) s.kind = k.name;
    }
    s.point = {raw.point[0], raw.point[1], raw.point[2]};
    s.item = raw.item;
    s.node = raw.node;
    s.face = raw.face;
    if (raw.edge != 0xFFFFFFFFu) s.edge = raw.edge;
    s.tangent = {raw.tangent[0], raw.tangent[1], raw.tangent[2]};
    s.axis = {raw.axis[0], raw.axis[1], raw.axis[2]};
    s.radius = raw.radius;
    s.distance_px = raw.distance_px;
    s.clicks = raw.clicks;
    return s;
}
// A library's snap answer as a ViewSnap.
inline ViewSnap snap_of(const CadaclysmViewSnap& raw) {
    ViewSnap s = snap_head(raw);
    snap_tail(s, raw.label, raw.locked, raw.locked_angle, raw.guide_count, raw.guides);
    return s;
}
// An input event's snap: its frozen 1.22 snap, and the 1.30 fields from its snap_* tail.
inline ViewSnap snap_of(const CadaclysmViewInputEvent& raw) {
    ViewSnap s = snap_head(raw.snap);
    snap_tail(s, raw.snap_label, raw.snap_locked, raw.snap_locked_angle, raw.snap_guide_count, raw.snap_guides);
    return s;
}
}  // namespace detail

// Where run()/view() left the camera (azimuth and elevation in radians, as ShowOptions takes them), and
// what was last clicked.
struct Camera {
    std::array<float, 3> eye{}, target{}, up{};
    bool orthographic = false;
    double azimuth = 0.0, elevation = 0.0;
    std::optional<ViewPick> pick;
};

// What kind of input a view's own window handled (view ABI 1.26; timeline 1.27):
// CADACLYSM_VIEW_INPUT_EVENT_*.
enum class InputKind : std::uint32_t {
    pointer_down = CADACLYSM_VIEW_INPUT_EVENT_POINTER_DOWN,
    pointer_move = CADACLYSM_VIEW_INPUT_EVENT_POINTER_MOVE,
    pointer_up = CADACLYSM_VIEW_INPUT_EVENT_POINTER_UP,
    wheel = CADACLYSM_VIEW_INPUT_EVENT_WHEEL,
    key_down = CADACLYSM_VIEW_INPUT_EVENT_KEY_DOWN,
    key_up = CADACLYSM_VIEW_INPUT_EVENT_KEY_UP,
    resize = CADACLYSM_VIEW_INPUT_EVENT_RESIZE,
    pick = CADACLYSM_VIEW_INPUT_EVENT_PICK,
    snap = CADACLYSM_VIEW_INPUT_EVENT_SNAP,
    close = CADACLYSM_VIEW_INPUT_EVENT_CLOSE,
    timeline = CADACLYSM_VIEW_INPUT_EVENT_TIMELINE,
};

// One input event a view's own window handled (view ABI 1.26, View::next_event and
// View::run(callback)): the window still orbits, zooms and closes by itself -- the events
// report, they do not intercept. `kind` says which fields mean anything:
// - pointer_down, pointer_move, pointer_up: x, y in physical pixels; button (0 left, 1 middle,
//   2 right; 0 for a move); the modifiers held; pointer "mouse", "touch" or "pen", and the
//   touch's pointer_id.
// - wheel: x, y and wheel_y, a DOM deltaY (negative forward, about 100 a notch); the modifiers.
// - key_down, key_up: key, its DOM code ("KeyR", "Digit1", "Space", "Escape", "ArrowUp",
//   "ShiftLeft", "F5") -- every key, the ones the view binds too; the modifiers; repeat for the
//   system's auto-repeat.
// - resize: width x height, the drawing area's new physical size.
// - pick: a click's pick has landed -- `pick`, std::nullopt for nothing; last_pick() gets the
//   same answer.
// - snap: with snapping on, a hover's or a click's snap has landed -- `snap`, std::nullopt for
//   none; last_snap() gets the same answer.
// - close: the window closed (Escape, its close button, close_window()) -- the last event;
//   `camera` the camera it closed on, as run() returns it (its pick std::nullopt).
// - timeline (1.27): a drawn frame moved the timeline's clock (playing, or a play, pause or
//   seek since the last frame) -- no fields of its own; time() reads the clock.
// Every event: time_ms on the library's own clock (only differences mean anything), and
// dropped, how many events a full queue (1024) dropped just before this one.
struct InputEvent {
    InputKind kind = InputKind::pointer_move;
    double time_ms = 0.0;
    std::uint32_t dropped = 0;
    float x = 0.0f, y = 0.0f, wheel_y = 0.0f;
    std::uint32_t button = 0;
    bool shift = false, ctrl = false, alt = false, meta = false;
    std::string pointer;  // a pointer event's: "mouse", "touch" or "pen"
    std::uint32_t pointer_id = 0;
    std::string key;
    bool repeat = false;
    std::uint32_t width = 0, height = 0;
    std::optional<ViewPick> pick;
    std::optional<ViewSnap> snap;
    std::optional<Camera> camera;
};

namespace detail {
// A library's camera as a Camera, azimuth and elevation (radians) in the view's up axis.
inline Camera camera_of(const CadaclysmViewCamera& cam, const CadaclysmViewPick& picked, bool y_up) {
    Camera c;
    for (std::size_t i = 0; i < 3; ++i) {
        c.eye[i] = cam.eye[i];
        c.target[i] = cam.target[i];
        c.up[i] = cam.up[i];
    }
    c.orthographic = cam.orthographic != 0;
    cvl_angles(&cam, y_up ? 1 : 0, &c.azimuth, &c.elevation);
    if (picked.item || picked.viewport_label >= 0) c.pick = detail::pick_of(picked);
    return c;
}
// A library's input event as an InputEvent; a kind this SDK does not know is refused.
inline Result<InputEvent> input_event_of(const CadaclysmViewInputEvent& raw, bool y_up) {
    InputEvent e;
    e.time_ms = raw.time_ms;
    e.dropped = raw.dropped;
    switch (raw.kind) {
        case CADACLYSM_VIEW_INPUT_EVENT_POINTER_DOWN:
        case CADACLYSM_VIEW_INPUT_EVENT_POINTER_MOVE:
        case CADACLYSM_VIEW_INPUT_EVENT_POINTER_UP:
            e.x = raw.x;
            e.y = raw.y;
            e.button = raw.button;
            e.pointer = raw.pointer == CADACLYSM_VIEW_POINTER_MOUSE   ? "mouse"
                        : raw.pointer == CADACLYSM_VIEW_POINTER_TOUCH ? "touch"
                        : raw.pointer == CADACLYSM_VIEW_POINTER_PEN   ? "pen"
                                                                      : std::to_string(raw.pointer);
            e.pointer_id = raw.pointer_id;
            break;
        case CADACLYSM_VIEW_INPUT_EVENT_WHEEL:
            e.x = raw.x;
            e.y = raw.y;
            e.wheel_y = raw.wheel_y;
            break;
        case CADACLYSM_VIEW_INPUT_EVENT_KEY_DOWN:
        case CADACLYSM_VIEW_INPUT_EVENT_KEY_UP: {
            std::size_t n = 0;
            while (n < sizeof raw.key && raw.key[n]) ++n;
            e.key.assign(raw.key, n);
            e.repeat = raw.repeat != 0;
            break;
        }
        case CADACLYSM_VIEW_INPUT_EVENT_RESIZE:
            e.width = raw.width;
            e.height = raw.height;
            break;
        case CADACLYSM_VIEW_INPUT_EVENT_PICK:
            if (raw.pick.item || raw.pick_viewport_label >= 0)
                e.pick = pick_of(raw.pick, raw.pick_viewport_label, raw.pick_segment, raw.pick_distance_px, raw.pick_has_t,
                              raw.pick_t);
            break;
        case CADACLYSM_VIEW_INPUT_EVENT_SNAP:
            if (raw.snap.kind) e.snap = snap_of(raw);
            break;
        case CADACLYSM_VIEW_INPUT_EVENT_CLOSE:
            e.camera = camera_of(raw.camera, no_raw_pick(), y_up);
            break;
        case CADACLYSM_VIEW_INPUT_EVENT_TIMELINE:
            break;
        default:
            return Error{"next_event: kind " + std::to_string(raw.kind) +
                             " is not a CADACLYSM_VIEW_INPUT_EVENT_* this SDK knows",
                         Origin::view};
    }
    e.kind = static_cast<InputKind>(raw.kind);
    if (raw.kind <= CADACLYSM_VIEW_INPUT_EVENT_KEY_UP) {
        e.shift = (raw.modifiers & CADACLYSM_VIEW_MOD_SHIFT) != 0;
        e.ctrl = (raw.modifiers & CADACLYSM_VIEW_MOD_CTRL) != 0;
        e.alt = (raw.modifiers & CADACLYSM_VIEW_MOD_ALT) != 0;
        e.meta = (raw.modifiers & CADACLYSM_VIEW_MOD_META) != 0;
    }
    return e;
}
}  // namespace detail

// RGBA8, rows from the top.
struct ViewImage {
    std::uint32_t width = 0, height = 0;
    std::vector<std::uint8_t> rgba;
};

// One pane of View::viewports: its rectangle (x, y, width, height in pixels), its camera's
// column-major view and projection, the eye, a CADACLYSM_VIEW_GRID_* grid, and which user
// layers it draws (bit n: layer n, see Item::user_layer; every layer by default).
struct Viewport {
    std::array<std::uint32_t, 4> rect{};
    std::array<float, 16> view{}, projection{};
    std::array<float, 3> eye{};
    std::uint32_t grid = 0;
    std::uint32_t layer_mask = 0xFFFFFFFFu;
};

// A host's event, as CadaclysmViewEvent's fields (kind: CADACLYSM_VIEW_EVENT_*).
struct ViewEvent {
    std::uint32_t kind = 0, pointer_id = 0, pointer = 0, button = 0;
    bool shift = false;
    float x = 0, y = 0, wheel_y = 0;
    std::string key;
    bool key_down = true;
    double time_ms = 0;
};

// A host's native window: CADACLYSM_VIEW_WINDOW_* kind, the handle, an X11/XCB id, the
// display, and its client size in physical pixels.
struct ViewWindow {
    std::uint32_t kind = 0;
    void* handle = nullptr;
    std::uint64_t id = 0;
    void* display = nullptr;
    std::uint32_t width = 0, height = 0;
};

// A colour, as every colour argument takes it (Python's Colour): three numbers in 0..1 --
// {r, g, b} or a std::array<float, 3> -- four where a call takes an alpha, or text: "#rgb",
// "#rrggbb" (the "#" optional) or one of the 148 CSS colour names, any case, read by the
// view library's own cadaclysm_view_parse_colour when the colour is used, so the forms are
// those of every wrapper. Text (or three numbers) where an alpha is taken means an alpha of
// 1; text the library refuses is refused with its message.
class Colour {
public:
    Colour(float r, float g, float b) : values_{r, g, b, 1.0f} {}
    Colour(float r, float g, float b, float a) : values_{r, g, b, a} {}
    Colour(const std::array<float, 3>& rgb) : values_{rgb[0], rgb[1], rgb[2], 1.0f} {}
    Colour(const std::array<float, 4>& rgba) : values_{rgba[0], rgba[1], rgba[2], rgba[3]} {}
    Colour(std::string_view text) : text_(text), is_text_(true) {}
    Colour(const std::string& text) : text_(text), is_text_(true) {}
    Colour(const char* text) : text_(text ? text : ""), is_text_(true) {}
    // No colour is std::nullopt (or the argument left out), not a null pointer.
    Colour(std::nullptr_t) = delete;

    bool is_text() const noexcept { return is_text_; }
    // The text as given ("" for numbers).
    const std::string& text() const noexcept { return text_; }
    // The numbers as given, the alpha 1 where there were three ({0, 0, 0, 1} for text).
    const std::array<float, 4>& numbers() const noexcept { return values_; }

private:
    std::array<float, 4> values_{0.0f, 0.0f, 0.0f, 1.0f};
    std::string text_;
    bool is_text_ = false;
};

// show_text's keywords, as Python's: mode "label" (a screen label: `size` its height in
// pixels, facing the viewer, placed by `align` -- which corner or edge of the text sits on
// the point -- and nudged by `offset` pixels, right and up) or "world" (a quad in the scene:
// `size` the height in model units, laid along `right` and `up`, unset: x and y). `set_colour`
// is the glyphs' (an alpha is not drawn); `box`, `padding` and `on_top` are a label's alone:
// `box` an optional backing rectangle (alpha 1 unless four numbers say otherwise) `padding`
// pixels larger than the text, `on_top` drawing the label even where its point is hidden.
// `font` is a view::load_font id (0 the bundled font). align: top-left, top, top-right,
// left, centre (or center), right, bottom-left, bottom, bottom-right.
struct TextOptions {
    std::string mode = "label";
    float size = 12.0f;
    Colour colour = "white";
    std::string align = "bottom-left";
    std::array<float, 2> offset{};
    std::optional<Colour> box;
    float padding = 4.0f;
    bool on_top = false;
    std::uint32_t font = 0;
    std::optional<std::array<float, 3>> right, up;
};

// Where an overlay hangs in the window (view ABI 1.24): a corner, the middle of an edge, or the
// centre -- the CADACLYSM_VIEW_ALIGN_* codes. An overlay's offset is measured inward from it: x
// away from the left edge for the left column and from the right edge for the right one
// (rightward for the middle column); y down from the top edge for the top row and up from the
// bottom edge for the bottom one (upward for the middle row). So (top_right, 10, 10) is 10 pixels
// in from the right and from the top.
enum class Anchor : std::uint32_t {
    top_left = CADACLYSM_VIEW_ALIGN_TOP_LEFT,
    top = CADACLYSM_VIEW_ALIGN_TOP,
    top_right = CADACLYSM_VIEW_ALIGN_TOP_RIGHT,
    left = CADACLYSM_VIEW_ALIGN_LEFT,
    centre = CADACLYSM_VIEW_ALIGN_CENTRE,
    right = CADACLYSM_VIEW_ALIGN_RIGHT,
    bottom_left = CADACLYSM_VIEW_ALIGN_BOTTOM_LEFT,
    bottom = CADACLYSM_VIEW_ALIGN_BOTTOM,
    bottom_right = CADACLYSM_VIEW_ALIGN_BOTTOM_RIGHT,
};

// A glyph's kind (View::show_glyphs, view ABI 1.29), numbered as the header's
// CADACLYSM_VIEW_GLYPH_*. Arrow, tick, cross, square and triangle are marks; the rest are
// the sketch-constraint marks.
enum class GlyphKind : std::uint32_t {
    Arrow = CADACLYSM_VIEW_GLYPH_ARROW,
    Tick = CADACLYSM_VIEW_GLYPH_TICK,
    Cross = CADACLYSM_VIEW_GLYPH_CROSS,
    Square = CADACLYSM_VIEW_GLYPH_SQUARE,
    Triangle = CADACLYSM_VIEW_GLYPH_TRIANGLE,
    Parallel = CADACLYSM_VIEW_GLYPH_PARALLEL,
    Perpendicular = CADACLYSM_VIEW_GLYPH_PERPENDICULAR,
    Coincident = CADACLYSM_VIEW_GLYPH_COINCIDENT,
    Tangent = CADACLYSM_VIEW_GLYPH_TANGENT,
    Fixed = CADACLYSM_VIEW_GLYPH_FIXED,
    Horizontal = CADACLYSM_VIEW_GLYPH_HORIZONTAL,
    Vertical = CADACLYSM_VIEW_GLYPH_VERTICAL,
};

// How View::show_overlay draws a shape (view ABI 1.24). A profile is a sketch, so it draws as
// its outline by default. `stroke`: where set, its colour (see Colour; four numbers for an
// alpha), or the text "none" for no stroke; unset, the profile's own colour (Profile::coloured),
// else white; `stroke_width` pixels wide. `fill`: only where set, its colour, or "none" for no
// fill -- a panel needs one. Fill only is a fill and a stroke of "none"; neither a fill nor a
// stroke is refused. `order`: lower draws first, equal orders in show order (shapes, text and
// images share it).
struct OverlayStyle {
    std::optional<Colour> fill;
    std::optional<Colour> stroke;
    float stroke_width = 1.0f;
    std::int32_t order = 0;
};

// How View::show draws a solid (view ABI 1.21): `material` "default", "plastic", "metal",
// "matte", "paint", "brushed" or "glass" (empty: default); `opacity` 0..1 (1 opaque); `faces`
// the solid's face numbers to show alone, with no edges -- a trim's ghost (none: every face).
// The item's faces are numbered as the solid numbers them, `faces` or not.
struct SolidOptions {
    std::string material;
    std::optional<float> opacity;
    std::optional<std::vector<std::uint32_t>> faces;
};

// How View::show_mesh shades a mesh (view ABI 1.40): `material` one of SolidOptions' seven
// names (empty: as shown, the default) and `opacity` 0..1 (none: opaque). Either given,
// show_mesh calls Item::set_look right after the show, and a refusal there removes the item.
// `colours` (1.44): empty, or three floats (RGB, 0..1) a vertex, painted over the mesh's colour,
// which stays the item's for a pick or a hover; a component not finite is the library's refusal.
struct MeshOptions {
    std::string material;
    std::optional<float> opacity;
    std::vector<float> colours;
};

// How View::show_fe_mesh draws a finite-element mesh (view ABI 1.45), as Python's show_fe_mesh:
// `kind` every element's ("tri3", "quad4", "tet4", "hex8", "wedge6", "pyramid5", numbered as VTK's
// linear cells, or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells, drawn
// curved), or `kinds` one an element for a mesh of mixed kinds (non-empty: `kind` unused);
// `values` one a node (smooth between nodes) or `element_values` one an element (each element in
// one colour), not both, coloured on `ramp` ("rainbow", "viridis", "grey", "cool-warm") over
// `range` (low, high; std::nullopt: the values' own); a NaN draws grey, neither array the default
// colour. `edges`: each outer face's own edges drawn. `displacements` (three numbers a node; empty:
// none): the mesh drawn deformed (OCCT's MeshVS_DeformedDataSource), each node moved by its
// displacement times `deform_scale` (model units a unit of displacement; 0: the largest
// displacement a tenth of the nodes' bounding box diagonal); show the mesh again without them for
// the undeformed shape. `bands` (0: smooth; up to 256): banded contours, the range cut into that
// many even bands, each face split where a band ends and each piece flat in its band's middle
// colour.
struct FeMeshOptions {
    std::string kind = "tri3";
    std::vector<std::string> kinds;
    std::vector<float> values;
    std::vector<float> element_values;
    std::string ramp = "rainbow";
    std::optional<std::array<float, 2>> range;
    bool edges = false;
    std::vector<float> displacements;
    float deform_scale = 0.0f;
    std::uint32_t bands = 0;
};

// How View::show_fe_vectors draws its arrows (view ABI 1.45), as Python's show_fe_vectors: each
// in the colour its magnitude takes on `ramp` (as FeMeshOptions') over `range` (low, high;
// std::nullopt: the magnitudes' own), or every arrow in `colour`; `scale` model units an arrow is
// long a unit of magnitude (std::nullopt: the longest arrow a tenth of the points' bounding box
// diagonal).
struct FeVectorsOptions {
    std::string ramp = "rainbow";
    std::optional<Colour> colour;
    std::optional<float> scale;
    std::optional<std::array<float, 2>> range;
};

// How View::show_colour_scale draws a colour scale (view ABI 1.45): `ramp` as FeMeshOptions';
// `title` written over the bar (std::nullopt: none); `labels` values beside it, 2 to 64 (0: 5, or
// a value at each step's end with `bands`); `bar` its width and height and `text_size` the text's
// height, in pixels; `order` as OverlayStyle's; `bands` the bar drawn in that many even steps (up
// to 256), as a banded show_fe_mesh's (0: smooth).
struct ColourScaleOptions {
    std::string ramp = "rainbow";
    std::optional<std::string> title;
    std::uint32_t labels = 0;
    std::array<float, 2> bar{18.0f, 200.0f};
    float text_size = 12.0f;
    std::int32_t order = 0;
    std::uint32_t bands = 0;
};

// A face of the view cube (CADACLYSM_VIEW_CUBE_*, view ABI 1.45): what a Pick over the cube
// answers in `face`, and what View::aim_cube_face takes.
enum class CubeFace : std::uint32_t {
    top = CADACLYSM_VIEW_CUBE_TOP,
    bottom = CADACLYSM_VIEW_CUBE_BOTTOM,
    front = CADACLYSM_VIEW_CUBE_FRONT,
    back = CADACLYSM_VIEW_CUBE_BACK,
    right = CADACLYSM_VIEW_CUBE_RIGHT,
    left = CADACLYSM_VIEW_CUBE_LEFT,
};

// How View::show_view_cube and View::show_trihedron draw (view ABI 1.45): `side` the square's
// side in pixels, at most 1024 (0: 96 for the cube, 80 for the axes); `order` as OverlayStyle's.
struct OrientationOptions {
    float side = 0.0f;
    std::int32_t order = 0;
};

// An image laid on an item's faces by View::show_decal (view ABI 1.40), in the item's own
// coordinates (before its placement). `projection` "planar" (straight along right x up onto
// the faces looking towards it) or "cylindrical" (wrapped round the axis through `centre`).
// Planar: `centre` is the image's centre, `right` its x and `up` its y (made square to
// `right`). Cylindrical: `right` is the axis (the image's y along it) and `up` points from the
// axis towards the image's centre -- the web View's `axis` and `towards`. `width` and `height`
// are its size in model units (cylindrical: the width is the arc length at the surface);
// planar `depth` keeps it to the surface within depth / 2 of its plane (0: any). `mode`
// "overlay" (printed over the faces, by its alpha) or "replace" (in place of the triangles it
// covers, the image repeating, a texel under half alpha a hole). `repeat`: how often the image
// repeats across and up. `faces`: the face numbers (as a pick answers) that take it; none:
// every face.
struct DecalOptions {
    std::string projection = "planar";
    std::array<double, 3> centre{};
    std::array<double, 3> right{};
    std::array<double, 3> up{};
    double width = 0.0;
    double height = 0.0;
    double depth = 0.0;
    std::string mode = "overlay";
    std::array<float, 2> repeat{1.0f, 1.0f};
    std::optional<std::vector<std::uint32_t>> faces;
};

// A loaded view library. Never unloaded.
class ViewLibrary {
public:
    // cadaclysm_view_name(): "cadaclysm-view <version>", "cadaclysm-terminal <version>", ...
    const std::string& name() const noexcept { return name_; }
    const std::string& path() const noexcept { return path_; }
    bool terminal() const noexcept { return cvl_is_terminal(&table_) != 0; }
    bool wgpu() const noexcept { return cvl_is_wgpu(&table_) != 0; }

private:
    friend struct detail::ViewAccess;
    CvlTable table_{};
    std::string name_, path_;
};

namespace detail {

inline Error view_error(std::string message) { return Error{std::move(message), Origin::view}; }

// What an item shows: the object it keeps alive (a Solid's or a Scene's state; none for a
// Node, which borrows), and the scene it reads in place (for Scene::close's release).
struct ViewShown {
    std::shared_ptr<const void> owner;
    const void* scene = nullptr;
};

struct ViewState;

// The loaded libraries and every live view of every thread. `views` and what each view's
// `handle`, `closed` and `shown` say are read across threads under `views_mutex`; only the
// view's own thread writes them, under it too.
struct ViewRegistry {
    std::mutex mutex;  // the libraries
    std::map<std::string, std::unique_ptr<ViewLibrary>> loaded;
    const ViewLibrary* current = nullptr;
    std::mutex views_mutex;
    std::vector<ViewState*> views;
};
// Immortal: a View, an Item's state or a Scene in static storage may be destroyed after any
// function-local static, and each comes back here (and to a loaded library's table).
inline ViewRegistry& view_registry() {
    static ViewRegistry* registry = new ViewRegistry;
    return *registry;
}

// False once this thread's thread_local destructors have run (a thread's end, or exit():
// on glibc they run before any static's destructor). The view libraries keep thread-local
// state (Rust's), so no view call may be made after that. View::make arms it.
struct ThreadAlive {
    bool* alive;
    ~ThreadAlive() { *alive = false; }
};
inline bool thread_alive() {
    thread_local bool alive = true;  // trivial: still readable after the destructors
    thread_local ThreadAlive sentinel{&alive};
    static_cast<void>(sentinel);
    return alive;
}

struct ViewState {
    const ViewLibrary* library = nullptr;
    const CvlTable* t = nullptr;
    CadaclysmView* handle = nullptr;
    std::thread::id thread = std::this_thread::get_id();
    bool own = false;     // a window of its own
    bool pumped = false;  // a window of its own on the wgpu library: view::pump reaches it
    bool closed = false;  // that window was closed (its button, Escape, the end of run)
    bool y_up = false;
    int drawn = 0;  // drawn once: pick draws a never-drawn view first
    std::map<std::uint32_t, ViewShown> shown;

    ViewState() = default;
    ViewState(const ViewState&) = delete;
    ViewState& operator=(const ViewState&) = delete;
    ~ViewState() {
        {
            ViewRegistry& r = view_registry();
            std::lock_guard<std::mutex> lock(r.views_mutex);
            r.views.erase(std::remove(r.views.begin(), r.views.end(), this), r.views.end());
        }
        // Another thread's view cannot be destroyed from here: it is left, as Python's
        // __del__ leaves it -- and so is what its items keep, which it may still read (leak
        // rather than crash). So is one destroyed after this thread's thread_locals (a View in
        // static storage at exit): the view library's own thread-local state is gone by then,
        // and calling it would abort the process.
        if (thread == std::this_thread::get_id() && thread_alive()) destroy();
        else if (handle && !shown.empty()) static_cast<void>(new std::map<std::uint32_t, ViewShown>(std::move(shown)));
    }
    void enlist() {
        ViewRegistry& r = view_registry();
        std::lock_guard<std::mutex> lock(r.views_mutex);
        r.views.push_back(this);
    }
    void mark_closed() {
        std::lock_guard<std::mutex> lock(view_registry().views_mutex);
        closed = true;
    }
    bool gone() const {
        std::lock_guard<std::mutex> lock(view_registry().views_mutex);
        return !handle || closed;
    }
    // The C view first, then what the items kept (C11).
    void destroy() noexcept {
        CadaclysmView* h = nullptr;
        std::map<std::uint32_t, ViewShown> dropped;
        {
            std::lock_guard<std::mutex> lock(view_registry().views_mutex);
            h = handle;
            handle = nullptr;
            dropped.swap(shown);
        }
        if (h) t->destroy(h);
    }
    // What item `id` keeps; a value it replaces dies after the unlock (as in forget).
    void keep(std::uint32_t id, ViewShown what) {
        std::lock_guard<std::mutex> lock(view_registry().views_mutex);
        std::swap(shown[id], what);
        // `what` (now the old value) is a parameter: it dies after `lock`.
    }
    // Drops what item `id` kept, outside the lock: the last reference to a scene closes it,
    // and its close comes back here for the lock.
    void forget(std::uint32_t id) {
        std::shared_ptr<const void> dropped;
        std::lock_guard<std::mutex> lock(view_registry().views_mutex);
        auto it = shown.find(id);
        if (it == shown.end()) return;
        dropped = std::move(it->second.owner);
        shown.erase(it);
        // `dropped` is declared before `lock`, so it dies after the unlock.
    }
    // Drops what every item kept (View::clear), outside the lock, as forget does.
    void forget_all() {
        std::map<std::uint32_t, ViewShown> dropped;
        std::lock_guard<std::mutex> lock(view_registry().views_mutex);
        dropped.swap(shown);
    }
};

// Another thread's view or a closed view, refused with the C call's name: the refusals of a
// call that a closed window still answers (next_event, close).
inline std::optional<Error> live_refusal(const ViewState* s, const char* call) {
    if (s && s->thread != std::this_thread::get_id())
        return view_error(std::string(call) + ": a view belongs to the thread that made it");
    if (!s || !s->handle) return view_error(std::string(call) + ": the view is closed");
    return std::nullopt;
}

// Python's _call: another thread's view, a closed view, a closed window, each refused with
// the C call's name.
inline std::optional<Error> refusal(const ViewState* s, const char* call) {
    if (auto no = live_refusal(s, call)) return no;
    if (s->closed) return view_error(std::string(call) + ": the window is closed");
    return std::nullopt;
}

inline Error library_error(const ViewState& s) { return view_error(cvl_error(s.t)); }

// show_nurbs' check of one curve's counts before the C call reads them: control points, one weight
// each, and degree + points + 1 knots.
inline std::optional<Error> nurbs_curve_refusal(std::size_t index, std::uint32_t degree, std::size_t points, std::size_t weights,
                                                std::size_t knots) {
    const std::string at = "show_nurbs: curve " + std::to_string(index) + ": ";
    if (points == 0) return view_error(at + "no control points");
    if (weights != points)
        return view_error(at + std::to_string(weights) + " weights for " + std::to_string(points) + " control points");
    if (knots != points + degree + 1)
        return view_error(at + std::to_string(knots) + " knots, not " + std::to_string(points + degree + 1) + " (control points + degree + 1)");
    return std::nullopt;
}

// A colour argument as the library takes it: four floats (r, g, b, a; a C call reading three
// reads the first three), or NULL where none was given.
struct Paint {
    std::array<float, 4> values{};
    bool given = false;
    const float* data() const noexcept { return given ? values.data() : nullptr; }
};

// Python's _colour: text through the library's cadaclysm_view_parse_colour (alpha 1), refused
// with the library's message, else Python's "colour '<text>'"; numbers as given.
inline Result<Paint> paint(const CvlTable& t, const std::optional<Colour>& c) {
    Paint p;
    if (!c) return p;
    p.given = true;
    p.values = c->numbers();
    if (!c->is_text()) return p;
    float rgb[3] = {0.0f, 0.0f, 0.0f};
    if (!t.parse_colour(c->text().c_str(), rgb)) {
        const char* said = t.last_error();
        return view_error(said && said[0] ? std::string(said) : "colour '" + c->text() + "'");
    }
    p.values = {rgb[0], rgb[1], rgb[2], 1.0f};
    return p;
}

// The colour of `call` on view `s`: its refusal first (another thread, a closed view or
// window), then the colour's.
inline Result<Paint> paint_for(const ViewState* s, const char* call, const std::optional<Colour>& c) {
    if (auto no = refusal(s, call)) return *no;
    return paint(*s->t, c);
}

// A non-NULL pointer for an empty array (count 0): NULL means "none" to the library.
template <class T>
inline const T stand_in[1] = {};
template <class T>
const T* non_null(const std::vector<T>& v) {
    return v.empty() ? stand_in<T> : v.data();
}

inline Result<std::uint32_t> count_of(std::size_t n, const char* what) {
    if constexpr (sizeof(std::size_t) > 4) {
        if (n > 0xFFFFFFFFu)
            return view_error(std::string(what) + ": " + std::to_string(n) + " is too many for the library");
    }
    return static_cast<std::uint32_t>(n);
}

// `s` as Python's repr writes a str in a message: in single quotes (double where it holds a
// single quote and no double one), backslash, the quote, \n, \r and \t escaped, any other
// control character as \xNN.
inline std::string quoted(std::string_view s) {
    char q = s.find('\'') != std::string_view::npos && s.find('"') == std::string_view::npos ? '"' : '\'';
    std::string out(1, q);
    for (char c : s) {
        unsigned char u = static_cast<unsigned char>(c);
        if (c == '\\' || c == q) {
            out += '\\';
            out += c;
        } else if (c == '\n') {
            out += "\\n";
        } else if (c == '\r') {
            out += "\\r";
        } else if (c == '\t') {
            out += "\\t";
        } else if (u < 0x20 || u == 0x7f) {
            const char* hex = "0123456789abcdef";
            out += "\\x";
            out += hex[u >> 4];
            out += hex[u & 15];
        } else {
            out += c;
        }
    }
    out += q;
    return out;
}

// The text show_text and set_text pass as a C string: a NUL would end it there, silently --
// refused instead, in Python's words.
inline Result<std::string> text_of(std::string_view text) {
    if (text.find('\0') != std::string_view::npos)
        return view_error("text " + quoted(text) + ": a NUL character cannot be shown (the C string ends there)");
    return std::string(text);
}

// width x height RGBA8 in bytes, checked: no product may wrap.
inline Result<std::uint64_t> pixel_bytes(std::uint32_t width, std::uint32_t height, const char* what) {
    std::uint64_t pixels = static_cast<std::uint64_t>(width) * height;  // < 2^64
    if (pixels > (std::numeric_limits<std::size_t>::max)() / 4u)
        return view_error(std::string(what) + ": " + std::to_string(width) + " x " + std::to_string(height) +
                          " pixels is too large");
    return pixels * 4u;
}

inline std::vector<std::string> view_dirs() {
    std::vector<std::string> dirs;
    if (CADACLYSM_VIEW_LIBRARY_DIR[0]) dirs.emplace_back(CADACLYSM_VIEW_LIBRARY_DIR);
    return dirs;
}

// " -- draw without a display ...": appended to a create failure that says "no display".
inline constexpr const char* view_no_display =
    " -- draw without a display with View::offscreen, or the terminal (cadaclysm::view::use_terminal())";

struct ViewAccess {
    static const CvlTable& table(const ViewLibrary& l) { return l.table_; }

    // cvl_find, for the wrapper's own test of the refusal.
    static Result<std::string> find(const char* stem, const char* variable, const char* what,
                                    const std::vector<std::string>& dirs) {
        std::vector<const char*> c;
        for (const std::string& d : dirs) c.push_back(d.c_str());
        std::vector<char> out(CVL_PATH, 0), err(CVL_ERROR, 0);
        if (!cvl_find(stem, variable, what, c.data(), c.size(), out.data(), out.size(), err.data(), err.size()))
            return view_error(err.data());
        return std::string(out.data());
    }

    // `which` "terminal", "wgpu", a path; nullptr: the default. Remembered when `remember`.
    static Result<const ViewLibrary*> choose(const char* which, bool remember) {
        ViewRegistry& r = view_registry();
        std::lock_guard<std::mutex> lock(r.mutex);
        if (!which && r.current) return r.current;
        std::vector<std::string> dirs = view_dirs();
        std::vector<const char*> c;
        for (const std::string& d : dirs) c.push_back(d.c_str());
        auto library = std::make_unique<ViewLibrary>();
        std::vector<char> err(CVL_ERROR, 0);
        int ok = which ? cvl_use(&library->table_, which, c.data(), c.size(), err.data(), err.size())
                       : cvl_default(&library->table_, c.data(), c.size(), err.data(), err.size());
        if (!ok) return view_error(err.data());
        std::string key = library->table_.path;
        auto found = r.loaded.find(key);
        if (found == r.loaded.end()) {
            library->name_ = library->table_.label;
            library->path_ = key;
            found = r.loaded.emplace(key, std::move(library)).first;
        }
        if (remember || !r.current) r.current = found->second.get();
        return found->second.get();
    }

    static const CadaclysmBlacksmithSolid* handle(const blacksmith::Solid& s) { return s.handle(); }
    // What an item of `s` keeps alive; a test reads it through a weak_ptr.
    static std::shared_ptr<const void> keep(const blacksmith::Solid& s) { return s.state_; }
    static CadaclysmScene* handle(const Scene& s) { return s.h("View"); }
    static std::shared_ptr<const void> keep(const Scene& s) { return s.state_; }
    static const void* identity(const Scene& s) { return s.state_.get(); }
    static std::uint32_t convention(const Scene& s) { return s.convention(); }
    // Python's refusal of a closed scene: "<file name>: the scene is closed".
    static Error closed(const Scene& s) {
        return view_error(s.state_ ? file_name(s.state_->path) + ": the scene is closed" : "the scene is closed");
    }
    static std::string title(const Scene& s) { return file_name(s.path()); }

    static const CadaclysmScene* handle(const Node& n) { return n.h(); }
    static const void* identity(const Node& n) { return n.scene_.identity(); }
    static std::uint32_t convention(const Node& n) { return Access::convention(n); }
    static std::string title(const Node& n) { return file_name(n.scene_.get("Node").path); }

    static const CadaclysmScene* handle(const Link& l) { return l.h(); }
    static std::uint32_t convention(const Link& l) { return l.scene_.get("Pose").convention; }
    static std::string title(const Link& l) { return file_name(l.scene_.get("Pose").path); }

    // Node focus, as Python's _show_node: the siblings along the path from the node's root
    // down to the node -- every other root, then every other child at each level. Nothing
    // on the path is hidden, so nothing has to be shown again.
    static std::vector<std::uint32_t> siblings_along_path(const Node& node) {
        std::vector<std::uint32_t> path{node.index()};  // the node .. its root
        for (std::optional<Node> up = node.parent(); up; up = up->parent()) path.push_back(up->index());
        const CadaclysmScene* scene = node.h();
        std::vector<std::uint32_t> hide;
        std::uint32_t roots = ::cadaclysm_root_count(scene);
        for (std::uint32_t i = 0; i < roots; ++i) {
            std::uint32_t r = ::cadaclysm_root(scene, i);
            if (r != path.back() && r != NONE) hide.push_back(r);
        }
        for (std::size_t level = path.size() - 1; level > 0; --level) {
            std::uint32_t parent = path[level], on_path = path[level - 1];
            std::uint32_t count = ::cadaclysm_node_child_count(scene, parent);
            for (std::uint32_t i = 0; i < count; ++i) {
                std::uint32_t child = ::cadaclysm_node_child(scene, parent, i);
                if (child != on_path && child != NONE) hide.push_back(child);
            }
        }
        return hide;
    }

    // Scene::close's hook (detail::release_shown): the items of this thread's views that
    // show `scene` are removed -- a view whose window the user closed is destroyed, the
    // destroy it owed anyway -- and false when a view of another thread still shows it.
    static bool release(const void* scene) noexcept {
        // After this thread's thread_locals (a Scene in static storage at exit) no view may be
        // called: a scene a view still shows then stays open.
        if (!thread_alive()) {
            std::lock_guard<std::mutex> lock(view_registry().views_mutex);
            for (ViewState* v : view_registry().views)
                if (v->handle)
                    for (const auto& entry : v->shown)
                        if (entry.second.scene == scene) return false;
            return true;
        }
        std::thread::id me = std::this_thread::get_id();
        std::vector<std::pair<ViewState*, std::vector<std::uint32_t>>> mine;
        std::size_t foreign = 0;
        {
            ViewRegistry& r = view_registry();
            std::lock_guard<std::mutex> lock(r.views_mutex);
            for (ViewState* v : r.views) {
                if (!v->handle) continue;
                std::vector<std::uint32_t> ids;
                for (const auto& entry : v->shown)
                    if (entry.second.scene == scene) ids.push_back(entry.first);
                if (ids.empty()) continue;
                if (v->thread != me) ++foreign;
                else mine.emplace_back(v, std::move(ids));
            }
        }
        for (auto& entry : mine) {
            ViewState* v = entry.first;
            if (v->closed) {
                v->destroy();
                continue;
            }
            for (std::uint32_t id : entry.second) {
                if (v->handle) v->t->remove(v->handle, id);
                v->forget(id);
            }
        }
        return foreign == 0;
    }
};

// Scene::close reaches the release through this, set before main.
inline const bool view_release_hooked = (release_shown = &ViewAccess::release, true);

}  // namespace detail

namespace view {
// Draw with the bundled terminal library from now on. Returns it.
inline Result<const ViewLibrary*> use_terminal() { return detail::ViewAccess::choose("terminal", true); }
// Draw with the GPU window (cadaclysm_view, on wgpu) from now on.
inline Result<const ViewLibrary*> use_wgpu() { return detail::ViewAccess::choose("wgpu", true); }
// Draw with "terminal", "wgpu" or the view library at `path` from now on.
inline Result<const ViewLibrary*> use(std::string_view which) {
    if (which.empty()) return detail::view_error("use: \"terminal\", \"wgpu\" or a path");
    std::string owned(which);
    return detail::ViewAccess::choose(owned.c_str(), true);
}
// The library in use: the last use_*; else CADACLYSM_VIEW ("terminal", "wgpu" or a file);
// else on Windows the GPU window where it is found, else the terminal; elsewhere the
// terminal, else the GPU window. A failure is not remembered.
inline Result<const ViewLibrary*> current() { return detail::ViewAccess::choose(nullptr, false); }
// A font for every view of the library in use, from TTF/OTF bytes (copied in); its id for
// TextOptions::font. 0 is the bundled font and needs no loading. Bytes that are no font
// are refused with the library's reason.
inline Result<std::uint32_t> load_font(const std::vector<std::uint8_t>& bytes) {
    auto lib = current();
    if (!lib) return lib.error();
    const CvlTable& t = detail::ViewAccess::table(**lib);
    std::uint32_t id = t.load_font(detail::non_null(bytes), bytes.size());
    if (!id) return detail::view_error(cvl_error(&t));
    return id;
}
// load_font from the file at `path`; a file that cannot be read is refused naming it.
inline Result<std::uint32_t> load_font(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    if (!in) return detail::view_error(path + ": the font could not be read");
    std::vector<std::uint8_t> bytes{std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>()};
    return load_font(bytes);
}
inline Result<std::uint32_t> load_font(const char* path) {
    if (!path) return detail::view_error("load_font: a font path, not null");
    return load_font(std::string(path));
}
// Handles the events of every open window of this thread's own (on the wgpu library),
// draws what is owed, waits at most `seconds` (negative: none); the number of such windows
// of every thread still open -- for a program's own loop. With none of this thread's own it
// just waits `seconds`, so a loop around it does not spin. A window whose pump failed stays
// open; every window is pumped before the first failure is returned.
inline Result<std::uint32_t> pump(double seconds = 0.0);
}  // namespace view

namespace detail {
// A ramp's name (FeMeshOptions, ColourScaleOptions, view::ramp_colour) as its
// CADACLYSM_VIEW_RAMP_*, "_" taken for "-" and "gray" for "grey", as Python's _ramp.
inline Result<std::uint32_t> ramp_of(std::string_view ramp, const char* call) {
    std::string key(ramp);
    std::replace(key.begin(), key.end(), '_', '-');
    static constexpr std::pair<std::string_view, std::uint32_t> ramps[] = {
        {"rainbow", CADACLYSM_VIEW_RAMP_RAINBOW}, {"viridis", CADACLYSM_VIEW_RAMP_VIRIDIS},
        {"grey", CADACLYSM_VIEW_RAMP_GREY},       {"gray", CADACLYSM_VIEW_RAMP_GREY},
        {"cool-warm", CADACLYSM_VIEW_RAMP_COOL_WARM}};
    const auto* found = std::find_if(std::begin(ramps), std::end(ramps), [&](const auto& r) { return r.first == key; });
    if (found == std::end(ramps))
        return view_error(std::string(call) + ": ramp '" + std::string(ramp) +
                          "': one of rainbow, viridis, grey, cool-warm");
    return found->second;
}
// A view cube face's name ("top", "bottom", "front", "back", "right", "left") as its
// CADACLYSM_VIEW_CUBE_*, as Python's CUBE_FACES.
inline Result<std::uint32_t> cube_face_of(std::string_view name) {
    static constexpr std::string_view names[] = {"top", "bottom", "front", "back", "right", "left"};
    for (std::uint32_t k = 0; k < 6; ++k)
        if (names[k] == name) return k + 1;
    return view_error("aim_cube_face: face '" + std::string(name) + "': one of top, bottom, front, back, right, left");
}
// A finite-element kind's name (FeMeshOptions) as its CADACLYSM_VIEW_FE_*.
inline Result<std::uint32_t> fe_kind_of(std::string_view kind) {
    static constexpr std::string_view kinds[] = {"tri3", "quad4", "tet4",  "hex8",  "wedge6",  "pyramid5",
                                                 "tri6", "quad8", "tet10", "hex20", "wedge15", "pyramid13"};
    for (std::uint32_t k = 0; k < 12; ++k)
        if (kinds[k] == kind) return k;
    return view_error("show_fe_mesh: element kind '" + std::string(kind) +
                      "': one of tri3, quad4, tet4, hex8, wedge6, pyramid5, tri6, quad8, tet10, hex20, "
                      "wedge15, pyramid13");
}
// A material name (SolidOptions, MeshOptions, Item::set_look) as its CADACLYSM_VIEW_MATERIAL_*.
inline Result<std::uint32_t> material_of(std::string_view name) {
    static constexpr std::pair<std::string_view, std::uint32_t> materials[] = {
        {"default", CADACLYSM_VIEW_MATERIAL_DEFAULT}, {"plastic", CADACLYSM_VIEW_MATERIAL_PLASTIC},
        {"metal", CADACLYSM_VIEW_MATERIAL_METAL},     {"matte", CADACLYSM_VIEW_MATERIAL_MATTE},
        {"paint", CADACLYSM_VIEW_MATERIAL_PAINT},     {"brushed", CADACLYSM_VIEW_MATERIAL_BRUSHED},
        {"glass", CADACLYSM_VIEW_MATERIAL_GLASS}};
    const auto* found =
        std::find_if(std::begin(materials), std::end(materials), [&](const auto& m) { return m.first == name; });
    if (found == std::end(materials))
        return view_error("material: '" + std::string(name) +
                          "' is not 'default', 'plastic', 'metal', 'matte', 'paint', 'brushed' or 'glass'");
    return found->second;
}
// Instances as show_instances and set_instances hand them over: the placements flat (16 a
// placement) and, where colours were given, three floats an instance, a negative first one for
// an instance with none of its own. `call` names the refusals of the view and of a colour.
struct InstancesRaw {
    std::vector<double> placements;
    std::vector<float> rgb;
    std::uint32_t count = 0;
    const float* colours() const noexcept { return rgb.empty() ? nullptr : rgb.data(); }
};
inline Result<InstancesRaw> instances_of(const ViewState* s, const char* call,
                                         const std::vector<std::array<double, 16>>& placements,
                                         const std::vector<std::optional<Colour>>& colours) {
    if (auto no = refusal(s, call)) return *no;
    if (!colours.empty() && colours.size() != placements.size())
        return view_error(std::to_string(colours.size()) + " colours for " + std::to_string(placements.size()) +
                          " placements: one an instance, or none");
    auto n = count_of(placements.size(), "placements");
    if (!n) return n.error();
    InstancesRaw raw;
    raw.count = *n;
    raw.placements.reserve(placements.size() * 16);
    for (const auto& m : placements) raw.placements.insert(raw.placements.end(), m.begin(), m.end());
    raw.rgb.reserve(colours.size() * 3);
    for (const std::optional<Colour>& c : colours) {
        if (!c) {
            raw.rgb.insert(raw.rgb.end(), {-1.0f, 0.0f, 0.0f});
            continue;
        }
        auto p = paint(*s->t, c);
        if (!p) return p.error();
        raw.rgb.insert(raw.rgb.end(), {p->values[0], p->values[1], p->values[2]});
    }
    return raw;
}
// 1.41: a compiled material's values as cadaclysm_view_set_material reads them -- a JSON object
// of uniform names to arrays of numbers; empty for none. A value not finite (JSON has no NaN)
// is refused before the library is called.
inline Result<std::string> material_values_json(const std::map<std::string, std::vector<double>>& values) {
    if (values.empty()) return std::string();
    std::string out = "{";
    for (const auto& [name, numbers] : values) {
        if (out.size() > 1) out += ',';
        out += '"';
        for (char c : name) {
            unsigned char u = static_cast<unsigned char>(c);
            if (c == '"' || c == '\\') {
                out += '\\';
                out += c;
            } else if (u < 0x20) {
                char esc[8];
                std::snprintf(esc, sizeof esc, "\\u%04x", static_cast<unsigned>(u));
                out += esc;
            } else {
                out += c;
            }
        }
        out += "\":[";
        for (std::size_t i = 0; i < numbers.size(); ++i) {
            if (!std::isfinite(numbers[i])) return view_error("material value " + detail::quoted(name) + ": not a finite number");
            char number[32];
            std::snprintf(number, sizeof number, "%.9g", numbers[i]);
            if (i) out += ',';
            out += number;
        }
        out += ']';
    }
    out += '}';
    return out;
}
}  // namespace detail

namespace view {
// 1.45: the colour (three floats in 0..1) `value` takes on `ramp` ("rainbow", "viridis", "grey",
// "cool-warm") from `low`, the ramp's start, to `high`, its end -- what View::show_fe_mesh paints
// a node of that value -- through the library in use; no view needed. Past the range clamped, a
// NaN grey, `low == high` the ramp's middle; a range not finite or reversed is the library's
// refusal.
inline Result<std::array<float, 3>> ramp_colour(float value, float low, float high, std::string_view ramp = "rainbow") {
    auto code = detail::ramp_of(ramp, "ramp_colour");
    if (!code) return code.error();
    auto lib = current();
    if (!lib) return lib.error();
    const CvlTable& t = detail::ViewAccess::table(**lib);
    std::array<float, 3> rgb{};
    if (!t.ramp_colour(*code, low, high, value, rgb.data())) return detail::view_error(cvl_error(&t));
    return rgb;
}
}  // namespace view

class View;

// One thing shown in a View. Copyable; it refers to its view, which it does not keep alive.
class Item {
public:
    std::uint32_t id() const noexcept { return id_; }

    Result<void> remove() {
        auto s = view_.lock();
        if (auto no = detail::refusal(s.get(), "cadaclysm_view_remove")) return *no;
        if (!s->t->remove(s->handle, id_)) return detail::library_error(*s);
        s->forget(id_);
        return {};
    }
    // Recolours the item in place: three numbers or text (see Colour).
    Result<void> set_colour(const Colour& rgb) {
        return ok_paint("cadaclysm_view_set_colour", rgb,
                        [&](detail::ViewState& s, const float* c) { return s.t->set_colour(s.handle, id_, c); });
    }
    // A column-major 4x4; std::nullopt takes it back.
    Result<void> set_placement(const std::optional<std::array<double, 16>>& m) {
        return ok("cadaclysm_view_set_placement",
                  [&](detail::ViewState& s) { return s.t->set_placement(s.handle, id_, m ? m->data() : nullptr); });
    }
    // `faces` (pick numbers) in `rgba`, one colour a face (see Colour; the alpha is not
    // drawn); both empty: every face's own colour.
    Result<void> set_face_colours(const std::vector<std::uint32_t>& faces, const std::vector<Colour>& rgba) {
        if (faces.size() != rgba.size())
            return detail::view_error(std::to_string(4 * static_cast<std::uint64_t>(faces.size())) +
                                      " numbers (rgba, 4 a face), not " +
                                      std::to_string(4 * static_cast<std::uint64_t>(rgba.size())));
        auto n = detail::count_of(faces.size(), "face_colours");
        if (!n) return n.error();
        auto s = view_.lock();
        if (auto no = detail::refusal(s.get(), "cadaclysm_view_set_face_colours")) return *no;
        std::vector<float> flat;
        flat.reserve(rgba.size() * 4);
        for (const Colour& c : rgba) {
            auto p = detail::paint(*s->t, c);
            if (!p) return p.error();
            flat.insert(flat.end(), p->values.begin(), p->values.end());
        }
        if (!s->t->set_face_colours(s->handle, id_, detail::non_null(faces), detail::non_null(flat), *n))
            return detail::library_error(*s);
        return {};
    }
    // Numbers only, as before Colour: a std::array<float, 4> (or 3, alpha 1) a face.
    template <std::size_t N>
    Result<void> set_face_colours(const std::vector<std::uint32_t>& faces, const std::vector<std::array<float, N>>& rgba) {
        return set_face_colours(faces, std::vector<Colour>(rgba.begin(), rgba.end()));
    }
    Result<void> frame() {
        return ok("cadaclysm_view_frame", [&](detail::ViewState& s) { return s.t->frame(s.handle, id_); });
    }
    // A text item's string replaced, nothing else changed; a NUL in it is refused.
    Result<void> set_text(std::string_view text) {
        auto shown = detail::text_of(text);
        if (!shown) return shown.error();
        return ok("cadaclysm_view_set_text", [&](detail::ViewState& s) { return s.t->set_text(s.handle, id_, shown->c_str()); });
    }
    Result<void> set_xray(bool on) {
        return ok("cadaclysm_view_set_xray", [&](detail::ViewState& s) { return s.t->set_xray(s.handle, id_, on); });
    }
    // How the item's lines and points draw where a surface hides them: "off" (not drawn, the
    // default), "solid" (drawn through) or "dashed" (dashed and dimmed).
    Result<void> set_occluded(std::string_view mode) {
        std::uint32_t m = 0;
        if (mode == "off") {
            m = CADACLYSM_VIEW_OCCLUDED_OFF;
        } else if (mode == "solid") {
            m = CADACLYSM_VIEW_OCCLUDED_SOLID;
        } else if (mode == "dashed") {
            m = CADACLYSM_VIEW_OCCLUDED_DASHED;
        } else {
            return detail::view_error("occluded: '" + std::string(mode) + "' is not 'off', 'solid' or 'dashed'");
        }
        return ok("cadaclysm_view_set_occluded", [&](detail::ViewState& s) { return s.t->set_occluded(s.handle, id_, m); });
    }
    // Draws the item's lines in its own dash: `dash` points on, `gap` off; 0 is solid.
    Result<void> set_line_style(float dash = 0.0f, float gap = 0.0f) {
        return ok("cadaclysm_view_set_line_style",
                  [&](detail::ViewState& s) { return s.t->set_line_style(s.handle, id_, dash, gap); });
    }
    // 1.42: a lines or curves item's lines `width` points wide, scaled like a point's size; 0 is the
    // default, 1, at most 64. Wider than a point, a lines item's segments are round-capped, and a
    // pick reaches the whole width. A negative, NaN or infinite width, one past 64, or an item of
    // another kind is refused in the library's words.
    Result<void> set_line_width(float width = 0.0f) {
        return ok("cadaclysm_view_set_line_width",
                  [&](detail::ViewState& s) { return s.t->set_line_width(s.handle, id_, width); });
    }
    // A points item's marker: "disc", "ring", "square" or "diamond", filled or hollow.
    Result<void> set_point_style(std::string_view shape = "disc", bool hollow = false) {
        // The numbers are the header's own constants, so the table cannot drift from it.
        static const char* const names[] = {"disc", "ring", "square", "diamond"};
        static const std::uint32_t shape_codes[] = {CADACLYSM_VIEW_POINT_DISC, CADACLYSM_VIEW_POINT_RING,
                                                    CADACLYSM_VIEW_POINT_SQUARE, CADACLYSM_VIEW_POINT_DIAMOND};
        std::uint32_t s = 0;
        while (s < 4 && shape != names[s]) ++s;
        if (s == 4) {
            return detail::view_error("point style: '" + std::string(shape) +
                                      "' is not 'disc', 'ring', 'square' or 'diamond'");
        }
        return ok("cadaclysm_view_set_point_style",
                  [&](detail::ViewState& st) { return st.t->set_point_style(st.handle, id_, shape_codes[s], hollow); });
    }
    // One state a point: "normal", "hover", "selected" or "first".
    Result<void> set_point_states(const std::vector<std::string>& states) {
        static const char* const names[] = {"normal", "hover", "selected", "first"};
        static const std::uint8_t state_codes[] = {CADACLYSM_VIEW_POINT_STATE_NORMAL, CADACLYSM_VIEW_POINT_STATE_HOVER,
                                                   CADACLYSM_VIEW_POINT_STATE_SELECTED, CADACLYSM_VIEW_POINT_STATE_FIRST};
        std::vector<std::uint8_t> codes;
        codes.reserve(states.size());
        for (const std::string& name : states) {
            std::uint8_t c = 0;
            while (c < 4 && name != names[c]) ++c;
            if (c == 4) {
                return detail::view_error("point states: '" + name + "' is not 'normal', 'hover', 'selected' or 'first'");
            }
            codes.push_back(state_codes[c]);
        }
        return ok("cadaclysm_view_set_point_states", [&](detail::ViewState& s) {
            return s.t->set_point_states(s.handle, id_, codes.empty() ? nullptr : codes.data(), codes.size());
        });
    }
    // 1.29: replaces a lines item's segments (six floats each) in place; an empty list empties it.
    Result<void> set_lines(const std::vector<float>& segments) {
        if (segments.size() % 6)
            return detail::view_error("set_lines: segments is two points a segment (6 numbers), not " +
                                      std::to_string(segments.size()));
        return ok("cadaclysm_view_set_lines", [&](detail::ViewState& s) {
            return s.t->set_lines(s.handle, id_, detail::non_null(segments), segments.size() / 6);
        });
    }
    // 1.29: replaces a curves item's rational cubics (sixteen floats each) in place.
    Result<void> set_curves(const std::vector<float>& beziers) {
        if (beziers.size() % 16)
            return detail::view_error("set_curves: four x, y, z, w control points (16 numbers) a curve, not " +
                                      std::to_string(beziers.size()));
        return ok("cadaclysm_view_set_curves", [&](detail::ViewState& s) {
            return s.t->set_curves(s.handle, id_, detail::non_null(beziers), beziers.size() / 16);
        });
    }
    // 1.29: replaces a points item's positions (three floats each) in place; the point states
    // stay, by index.
    Result<void> set_points(const std::vector<float>& positions) {
        if (positions.size() % 3)
            return detail::view_error("set_points: three numbers a point, not " + std::to_string(positions.size()));
        return ok("cadaclysm_view_set_points", [&](detail::ViewState& s) {
            return s.t->set_points(s.handle, id_, detail::non_null(positions), positions.size() / 3);
        });
    }
    // 1.29: moves a mesh item's vertices in place (the same count; three floats each); the
    // normals (std::nullopt: recomputed) take three floats a vertex too.
    Result<void> set_mesh_positions(const std::vector<float>& positions,
                                    const std::optional<std::vector<float>>& normals = std::nullopt) {
        if (positions.size() % 3)
            return detail::view_error("set_mesh_positions: three numbers a vertex, not " + std::to_string(positions.size()));
        if (normals && normals->size() != positions.size())
            return detail::view_error("set_mesh_positions: " + std::to_string(positions.size() / 3) + " positions but " +
                                      std::to_string(normals->size() / 3) + " normals");
        return ok("cadaclysm_view_set_mesh_positions", [&](detail::ViewState& s) {
            return s.t->set_mesh_positions(s.handle, id_, detail::non_null(positions),
                                           normals ? detail::non_null(*normals) : nullptr, positions.size() / 3);
        });
    }
    // 1.30: points a "point" snap lands on, three numbers each, in the coordinates the item was
    // shown in, moving with its node 0, each answering `label` (at most 31 bytes of UTF-8;
    // std::nullopt or "": "point"). No points clear them; they also go with the item's removal.
    // std::nullopt goes to the library as NULL, never as "". A count not a multiple of three and
    // a label holding a NUL are refused before the call; the library refuses text, glyph, image
    // and machining items, a label past 31 bytes and a value that is not finite, in its own words.
    // The terminal library refuses it.
    Result<void> set_snap_points(const std::vector<double>& xyz, const std::optional<std::string>& label = std::nullopt) {
        if (xyz.size() % 3)
            return detail::view_error("set_snap_points: three numbers a point, not " + std::to_string(xyz.size()));
        if (label && label->find('\0') != std::string::npos)
            return detail::view_error("snap point label " + detail::quoted(*label) +
                                      ": a NUL character cannot be shown (the C string ends there)");
        std::vector<float> points;
        points.reserve(xyz.size());
        for (double v : xyz)
            points.push_back(static_cast<float>(v));
        return ok("cadaclysm_view_set_snap_points", [&](detail::ViewState& s) {
            return s.t->set_snap_points(s.handle, id_, points.empty() ? nullptr : points.data(), points.size() / 3,
                                        label ? label->c_str() : nullptr);
        });
    }
    // Draws the item after every other, depth testing off; picked ahead of what is under it.
    Result<void> set_on_top(bool on = true) {
        return ok("cadaclysm_view_set_on_top", [&](detail::ViewState& s) { return s.t->set_on_top(s.handle, id_, on); });
    }
    // The item's finish: "gloss" (an item shows with this until it is set) -- under the
    // showroom lighting a clear coat mirroring the room, silver at a grazing angle -- "satin"
    // (a weaker, blurred coat) or "matte" (no mirror, a faint sheen: rubber, cloth). Uploads
    // the scene again, as a show does: set it as each item is shown rather than over a
    // finished scene item by item.
    Result<void> set_finish(std::string_view finish) {
        std::uint32_t f = 0;
        if (finish == "gloss") {
            f = CADACLYSM_VIEW_FINISH_GLOSS;
        } else if (finish == "satin") {
            f = CADACLYSM_VIEW_FINISH_SATIN;
        } else if (finish == "matte") {
            f = CADACLYSM_VIEW_FINISH_MATTE;
        } else {
            return detail::view_error("finish: '" + std::string(finish) + "' is not 'gloss', 'satin' or 'matte'");
        }
        return ok("cadaclysm_view_set_finish", [&](detail::ViewState& s) { return s.t->set_finish(s.handle, id_, f); });
    }
    // 1.40: the item shaded in `material` -- "default", "plastic", "metal", "matte", "paint",
    // "brushed" or "glass", as SolidOptions names them -- at `opacity` (0..1, 1 opaque): any
    // shaded item, a mesh (whose show takes no material of its own), a scene, a solid, an
    // instanced item. The opacity scales the alphas the item was shown with. Uploads again, as
    // a show does. Another material name is refused before the library is called; the library
    // refuses an overlay, an image, a text or points, an opacity outside 0..1, and (the render
    // view library) all but the default material at full opacity, in its own words.
    Result<void> set_look(std::string_view material = "default", float opacity = 1.0f) {
        auto m = detail::material_of(material);
        if (!m) return m.error();
        return ok("cadaclysm_view_set_look",
                  [&](detail::ViewState& s) { return s.t->set_look(s.handle, id_, *m, opacity); });
    }
    // 1.41: the item drawn through a compiled (shadewire) material, in place of its own colour
    // and finish: `wgsl` and `reflection` as shadewire writes them for the WGSL target, `values`
    // its uniforms by name (a colour3 three numbers, a float one), then each of `textures` (the
    // reflection's `file` for it, or its index as "0", to an encoded PNG, JPEG, WebP or KTX2)
    // given in its own cadaclysm_view_set_material_texture call; until then they sample white.
    // std::nullopt draws the item as before. The library refuses a reflection or a value that
    // does not fit, a contract version it does not read, and (the terminal and render view
    // libraries) every material, in its own words.
    Result<void> set_material(const std::optional<std::string_view>& wgsl, std::string_view reflection = {},
                              const std::map<std::string, std::vector<double>>& values = {},
                              const std::map<std::string, std::vector<std::uint8_t>>& textures = {}) {
        if (!wgsl)
            return ok("cadaclysm_view_set_material",
                      [&](detail::ViewState& s) { return s.t->set_material(s.handle, id_, nullptr, nullptr, nullptr); });
        if (wgsl->find('\0') != std::string_view::npos || reflection.find('\0') != std::string_view::npos)
            return detail::view_error("material: a NUL character cannot be passed (the C string ends there)");
        auto json = detail::material_values_json(values);
        if (!json) return json.error();
        const std::string code(*wgsl), shape(reflection);
        auto done = ok("cadaclysm_view_set_material", [&](detail::ViewState& s) {
            return s.t->set_material(s.handle, id_, code.c_str(), shape.c_str(), json->empty() ? nullptr : json->c_str());
        });
        if (!done) return done;
        for (const auto& [name, bytes] : textures) {
            auto given = set_material_texture(name, bytes);
            if (!given) return given;
        }
        return {};
    }
    // 1.41: one uniform of the item's material set (a float one number, a colour3 three): the
    // pipeline kept, only its block written -- what a slider drives. The library refuses an item
    // with no material, and a name the material has not (naming those it has).
    Result<void> set_material_value(std::string_view name, const std::vector<float>& value) {
        if (name.find('\0') != std::string_view::npos)
            return detail::view_error("material value " + detail::quoted(name) + ": a NUL character cannot be passed");
        auto count = detail::count_of(value.size(), "values");
        if (!count) return count.error();
        const std::string n(name);
        return ok("cadaclysm_view_set_material_value", [&](detail::ViewState& s) {
            return s.t->set_material_value(s.handle, id_, n.c_str(), detail::non_null(value), *count);
        });
    }
    // 1.41: one texture of the item's material given an encoded image (PNG, JPEG, WebP or KTX2),
    // by the reflection's `file` for it or its index as "0", replacing one given before.
    Result<void> set_material_texture(std::string_view name, const std::vector<std::uint8_t>& bytes) {
        if (name.find('\0') != std::string_view::npos)
            return detail::view_error("material texture " + detail::quoted(name) + ": a NUL character cannot be passed");
        const std::string n(name);
        return ok("cadaclysm_view_set_material_texture", [&](detail::ViewState& s) {
            return s.t->set_material_texture(s.handle, id_, n.c_str(), detail::non_null(bytes), bytes.size());
        });
    }
    // 1.40: an instanced item's (View::show_instances) placements and colours replaced, as
    // show_instances takes them: the mesh kept, only the instances written. The library
    // refuses an item that is not an instanced item and a placement that does not fit.
    Result<void> set_instances(const std::vector<std::array<double, 16>>& placements,
                               const std::vector<std::optional<Colour>>& colours = {}) {
        auto s = view_.lock();
        auto raw = detail::instances_of(s.get(), "cadaclysm_view_set_instances", placements, colours);
        if (!raw) return raw.error();
        if (!s->t->set_instances(s->handle, id_, detail::non_null(raw->placements), raw->count, raw->colours()))
            return detail::library_error(*s);
        return {};
    }
    // 1.40: how many instances the item draws; std::nullopt where it is not an instanced item
    // (or not shown).
    Result<std::optional<std::uint32_t>> instance_count() {
        auto s = view_.lock();
        if (auto no = detail::refusal(s.get(), "cadaclysm_view_instance_count")) return *no;
        std::int64_t n = s->t->instance_count(s->handle, id_);
        if (n < 0) return std::optional<std::uint32_t>{};
        return std::optional<std::uint32_t>{static_cast<std::uint32_t>(n)};
    }
    // The item's edges, curves or isocurves in `rgb` (see Colour), over the view's
    // set_edge_colour (set_curve_colour, set_isocurve_colour), the item's colour and a solid's
    // own edge paint; std::nullopt takes the view's colour again.
    Result<void> set_edge_colour(const std::optional<Colour>& rgb) { return line_colour(CADACLYSM_VIEW_LAYER_EDGES, rgb); }
    Result<void> set_curve_colour(const std::optional<Colour>& rgb) { return line_colour(CADACLYSM_VIEW_LAYER_CURVES, rgb); }
    Result<void> set_isocurve_colour(const std::optional<Colour>& rgb) { return line_colour(CADACLYSM_VIEW_LAYER_ISOCURVES, rgb); }
    // The user layer the item is on, 0..31 (every item starts on 0): it draws while the layer
    // is on (View::user_layer) and in the viewports whose layer_mask has its bit. A layer past
    // 31 is refused.
    Result<void> set_user_layer(std::uint32_t layer) {
        return ok("cadaclysm_view_set_item_layer", [&](detail::ViewState& s) { return s.t->set_item_layer(s.handle, id_, layer); });
    }
    // Hides the item whole, or shows it again (view ABI 1.27), Python's set_item_visible:
    // hidden, it draws nothing, is never picked or snapped and is left out of every framing;
    // shown, it draws only while its layer is shown too.
    Result<void> set_visible(bool visible) {
        return ok("cadaclysm_view_set_item_visible",
                  [&](detail::ViewState& s) { return s.t->set_item_visible(s.handle, id_, visible); });
    }
    // Draws exactly the nodes `nodes` (the reader's node indices) x-ray, each node alone
    // (the render view library: its subtree),
    // replacing the item's previous ghosts (view ABI 1.27), Python's set_node_ghosts;
    // std::nullopt (or no nodes) clears them.
    Result<void> set_node_ghosts(const std::optional<std::vector<std::uint32_t>>& nodes) {
        std::uint32_t count = 0;
        if (nodes) {
            Result<std::uint32_t> n = detail::count_of(nodes->size(), "node_ghosts");
            if (!n) return n.error();
            count = *n;
        }
        return ok("cadaclysm_view_set_node_ghosts", [&](detail::ViewState& s) {
            return s.t->set_node_ghosts(s.handle, id_, nodes ? detail::non_null(*nodes) : nullptr, count);
        });
    }
    Result<void> set_node_visible(std::uint32_t node, bool on) {
        return ok("cadaclysm_view_set_node_visible",
                  [&](detail::ViewState& s) { return s.t->set_node_visible(s.handle, id_, node, on); });
    }
    // Colours `node` and its subtree (see Colour; the alpha is not drawn); std::nullopt: the
    // node's own colour.
    Result<void> set_node_colour(std::uint32_t node, const std::optional<Colour>& rgba) {
        return ok_paint("cadaclysm_view_set_node_color", rgba, [&](detail::ViewState& s, const float* c) {
            return s.t->set_node_color(s.handle, id_, node, c);
        });
    }
    // Tint `node` toward rgba's colour by its alpha (text: alpha 1); std::nullopt clears.
    Result<void> set_node_highlight(std::uint32_t node, const std::optional<Colour>& rgba) {
        return ok_paint("cadaclysm_view_set_node_highlight", rgba, [&](detail::ViewState& s, const float* c) {
            return s.t->set_node_highlight(s.handle, id_, node, c);
        });
    }
    Result<void> frame_node(std::uint32_t node) {
        return ok("cadaclysm_view_frame_node", [&](detail::ViewState& s) { return s.t->frame_node(s.handle, id_, node); });
    }
    // Poses a shown scene: one column-major 4x4 per scene node, in index order (Pose's
    // `transforms`, Node::raw_transform's layout), drawn in place of each node's rest
    // transform; std::nullopt restores the rest pose. An empty list reaches the library,
    // which refuses it.
    Result<void> set_node_transforms(const std::optional<std::vector<std::array<double, 16>>>& transforms) {
        std::vector<double> flat;
        std::uint32_t count = 0;
        if (transforms) {
            auto n = detail::count_of(transforms->size(), "node_transforms");
            if (!n) return n.error();
            count = *n;
            flat.reserve(transforms->size() * 16);
            for (const auto& m : *transforms) flat.insert(flat.end(), m.begin(), m.end());
        }
        return ok("cadaclysm_view_set_node_transforms", [&](detail::ViewState& s) {
            return s.t->set_node_transforms(s.handle, id_, transforms ? detail::non_null(flat) : nullptr, count);
        });
    }
    // 1.35: draws this scene's PMI (an item View::show made of a read scene) over it -- every
    // PMI item's presentation polylines as one line item in `rgb` (std::nullopt: the library's
    // blue), each callout a label -- and answers how many PMI items the scene has (0: none,
    // nothing drawn). Showing it again replaces what was drawn; removing the item removes it.
    // The library refuses an item that is not a shown scene, a colour not finite and a reader
    // older than PMI in its own words.
    Result<std::uint32_t> show_pmi(const std::optional<Colour>& rgb = std::nullopt) {
        auto s = view_.lock();
        auto p = detail::paint_for(s.get(), "cadaclysm_view_show_pmi", rgb);
        if (!p) return p.error();
        std::uint32_t count = s->t->show_pmi(s->handle, id_, p->data());
        if (count == CADACLYSM_VIEW_PMI_NONE) return detail::library_error(*s);
        return count;
    }
    // 1.35: takes away the PMI show_pmi drew, and its highlight; false where none was drawn.
    Result<bool> hide_pmi() {
        auto s = view_.lock();
        if (auto no = detail::refusal(s.get(), "cadaclysm_view_hide_pmi")) return *no;
        return s->t->hide_pmi(s->handle, id_);
    }
    // 1.35: lights PMI item `index` (as the reader's PMI calls number it; View::pmi_at answers
    // one) in `rgb` (std::nullopt: the library's orange) -- the faces and edges it targets, its
    // polylines and label; one at a time. std::nullopt for `index` clears it. The library
    // refuses an item with no PMI drawn, an index past the last and a colour not finite.
    Result<void> set_pmi_highlight(std::optional<std::uint32_t> index, const std::optional<Colour>& rgb = std::nullopt) {
        const std::uint32_t pmi = index ? *index : CADACLYSM_VIEW_PMI_NONE;
        return ok_paint("cadaclysm_view_set_pmi_highlight", rgb, [&](detail::ViewState& s, const float* c) {
            return s.t->set_pmi_highlight(s.handle, id_, pmi, c);
        });
    }

private:
    friend class View;
    Item(std::weak_ptr<detail::ViewState> view, std::uint32_t id) : view_(std::move(view)), id_(id) {}

protected:
    template <class F>
    Result<void> ok(const char* call, F&& f) {
        auto s = view_.lock();
        if (auto no = detail::refusal(s.get(), call)) return *no;
        if (!f(*s)) return detail::library_error(*s);
        return {};
    }
    Result<void> line_colour(std::uint32_t layer, const std::optional<Colour>& rgb) {
        return ok_paint("cadaclysm_view_set_item_line_colour", rgb, [&](detail::ViewState& s, const float* c) {
            return s.t->set_item_line_colour(s.handle, id_, layer, c);
        });
    }
    // ok() with a colour: refused as `call` first, then the colour read (detail::paint).
    template <class F>
    Result<void> ok_paint(const char* call, const std::optional<Colour>& c, F&& f) {
        auto s = view_.lock();
        auto p = detail::paint_for(s.get(), call, c);
        if (!p) return p.error();
        if (!f(*s, p->data())) return detail::library_error(*s);
        return {};
    }
    std::weak_ptr<detail::ViewState> view_;
    std::uint32_t id_ = 0;
};

// What View::pmi_at found (view ABI 1.35): the scene item whose PMI the pick landed on, and
// the PMI item's index there (as the reader's PMI calls number it).
struct PmiHit {
    Item item;
    std::uint32_t index = 0;
};

// One binding of View::play_animation (view ABI 1.27), Python's AnimationBinding: the
// animation's target `target` drives `item` (an Item or its id) whole or, with `node` (the
// reader's node index), that node and its subtree, which move rigidly.
struct AnimationBinding {
    std::string target;
    std::uint32_t item = 0;
    std::optional<std::uint32_t> node;  // std::nullopt: the item itself (CADACLYSM_VIEW_ALL_NODES)

    AnimationBinding(std::string target_name, std::uint32_t item_id, std::optional<std::uint32_t> node_index = std::nullopt)
        : target(std::move(target_name)), item(item_id), node(node_index) {}
    AnimationBinding(std::string target_name, const Item& shown, std::optional<std::uint32_t> node_index = std::nullopt)
        : target(std::move(target_name)), item(shown.id()), node(node_index) {}
};

namespace detail {
// play_animation's bindings as the library reads them; the targets stay `bindings`'s own.
inline Result<std::vector<CadaclysmViewAnimationBinding>> bindings_of(const std::vector<AnimationBinding>& bindings) {
    std::vector<CadaclysmViewAnimationBinding> raw;
    raw.reserve(bindings.size());
    for (std::size_t k = 0; k < bindings.size(); ++k) {
        const AnimationBinding& b = bindings[k];
        if (b.target.find('\0') != std::string::npos)
            return view_error("binding " + std::to_string(k) + ": the target holds a NUL");
        CadaclysmViewAnimationBinding row{};
        row.target = b.target.c_str();
        row.item = b.item;
        row.node = b.node ? *b.node : CADACLYSM_VIEW_ALL_NODES;
        raw.push_back(row);
    }
    return raw;
}
}  // namespace detail

// A tool as the machining view takes it: shape "flat", "ball", "drill", "vbit" or "bullnose".
struct MachiningTool {
    std::uint32_t number = 0;
    std::string shape;
    double diameter = 0.0;
    double flute_length = 0.0;
    double angle = 0.0;          // a V-bit's included angle, radians, in (0, pi)
    double corner_radius = 0.0;  // a bull-nose's
};
struct MachiningProgram {
    MachiningTool tool;
    std::string gcode;
};
struct MachiningStock {
    std::array<double, 3> min{};
    std::array<double, 3> max{};
};
struct MachiningPart {
    std::vector<float> positions;       // three a vertex
    std::vector<std::uint32_t> indices; // three a triangle
};
// Absent: the library's own default.
struct MachiningOptions {
    std::optional<double> cell, tolerance, skin, rapid_rate;
};
// What a view has drawn (View::stats, view ABI 1.25): the frames drawn so far -- each frame
// drawn to the window, and each image() rendered; a pump or draw that owes nothing adds none --
// and the last frame's CPU time, GPU time (-1: not measurable), triangles and draw calls.
struct ViewStats {
    std::uint64_t frames_drawn = 0;
    float last_frame_ms = 0.0f;
    float last_gpu_ms = -1.0f;
    std::uint64_t triangles = 0;
    std::uint32_t draw_calls = 0;
};
struct MachiningInfo {
    std::uint32_t moves = 0, move = 0, nx = 0, ny = 0;
    float cell = 0.0f;
    std::array<float, 2> min{};
    double cycle_time = 0.0;
};

// A CAM job shown in a View (View::show_machining): the stock is this item, and the view's
// timeline plays it (View::play, seek, status). Every Item member works on it too.
class Machining : public Item {
public:
    // Jumps the timeline to the end of move `move` (0: the untouched stock).
    Result<void> seek_move(std::uint32_t move) {
        return ok("cadaclysm_view_machining_seek",
                  [&](detail::ViewState& s) { return s.t->machining_seek(s.handle, id_, move); });
    }
    // "height", "tool" or "deviation" (the last needs a part).
    Result<void> set_colour_by(std::string_view mode) {
        std::uint32_t m = 0;
        if (mode == "height") {
            m = CADACLYSM_VIEW_COLOUR_BY_HEIGHT;
        } else if (mode == "tool") {
            m = CADACLYSM_VIEW_COLOUR_BY_TOOL;
        } else if (mode == "deviation") {
            m = CADACLYSM_VIEW_COLOUR_BY_DEVIATION;
        } else {
            return detail::view_error("mode " + detail::quoted(mode) + ": one of height, tool, deviation");
        }
        return ok("cadaclysm_view_machining_colour_by",
                  [&](detail::ViewState& s) { return s.t->machining_colour_by(s.handle, id_, m); });
    }
    // The toolpath and the tool, on or off.
    Result<void> set_overlays(bool path = true, bool tool = true) {
        return ok("cadaclysm_view_machining_overlays",
                  [&](detail::ViewState& s) { return s.t->machining_overlays(s.handle, id_, path, tool); });
    }
    // `moves`, `move` (done, as of the last draw), the heights' grid (`nx`, `ny`, `cell`, `min`)
    // and the job's `cycle_time` in seconds.
    Result<MachiningInfo> info() {
        CadaclysmViewMachiningInfo out{};
        out.size = sizeof out;
        Result<void> done = ok("cadaclysm_view_machining_info",
                               [&](detail::ViewState& s) { return s.t->machining_info(s.handle, id_, &out); });
        if (!done) return done.error();
        MachiningInfo i;
        i.moves = out.moves;
        i.move = out.move;
        i.nx = out.nx;
        i.ny = out.ny;
        i.cell = out.cell;
        i.min = {out.min[0], out.min[1]};
        i.cycle_time = out.cycle_time;
        return i;
    }
    // The stock's heights now, nx * ny floats, row y then x; waits for the GPU.
    Result<std::vector<float>> heights() {
        Result<MachiningInfo> i = info();
        if (!i) return i.error();
        std::vector<float> z(static_cast<std::size_t>(i->nx) * i->ny);
        Result<void> done = ok("cadaclysm_view_machining_heights", [&](detail::ViewState& s) {
            float none = 0.0f;  // never NULL, even for an empty grid
            return s.t->machining_heights(s.handle, id_, z.empty() ? &none : z.data(), z.size());
        });
        if (!done) return done.error();
        return z;
    }

private:
    friend class View;
    explicit Machining(const Item& item) : Item(item) {}
};

// An overlay shown (view ABI 1.24): a shape, text or an image hung from an anchor of the window,
// drawn over everything, untouched by the camera. Every Item member works on it too (remove,
// user_layer, and set_text on text). A copy keeps the anchor it was copied with: move_to through
// the one you keep.
class Overlay : public Item {
public:
    // The anchor it hangs from now.
    Anchor anchor() const noexcept { return anchor_; }
    // Moved to `x`, `y` pixels inward from its anchor (cadaclysm_view_move_overlay): cheap, for a
    // HUD element that moves every frame.
    Result<void> move_to(float x, float y) { return move_to(anchor_, x, y); }
    // Hung from `anchor` instead, `x`, `y` pixels inward from it.
    Result<void> move_to(Anchor anchor, float x, float y) {
        Result<void> done = ok("cadaclysm_view_move_overlay", [&](detail::ViewState& s) {
            return s.t->move_overlay(s.handle, id_, static_cast<std::uint32_t>(anchor), x, y);
        });
        if (done) anchor_ = anchor;
        return done;
    }

private:
    friend class View;
    Overlay(const Item& item, Anchor anchor) : Item(item), anchor_(anchor) {}
    Anchor anchor_ = Anchor::top_left;
};

// Where a point falls on a finite-element mesh (FeMesh::pick, view ABI 1.45), as Python's FePick:
// the element whose drawn faces lie nearest it, that element's node nearest it (both numbered as
// given), the node where it is drawn (deformed and placed as the item is), and the distance to
// the faces.
struct FePick {
    std::uint32_t element = 0;
    std::uint32_t node = 0;
    std::array<float, 3> node_point{};
    float distance = 0.0f;
};

// A finite-element mesh shown (View::show_fe_mesh, view ABI 1.45) or its vectors
// (View::show_fe_vectors): a mesh item, with range() the (low, high) its values (or magnitudes)
// were coloured over -- the given one, or the values' own -- for
// View::show_colour_scale to match. Every Item member works on it.
class FeMesh : public Item {
public:
    std::array<float, 2> range() const noexcept { return range_; }
    // 1.45 (OCCT's MeshVS node and element selection): where world `point` -- a Pick's point --
    // falls on this mesh (see FePick). The library refuses a point not finite, a vectors item,
    // or where it shows no finite-element meshes (the render view library), in its own words.
    Result<FePick> pick(const std::array<float, 3>& point) {
        CadaclysmViewFePick out{};
        out.size = sizeof out;
        Result<void> done = ok("cadaclysm_view_fe_pick",
                               [&](detail::ViewState& s) { return s.t->fe_pick(s.handle, id_, point.data(), &out); });
        if (!done) return done.error();
        FePick p;
        p.element = out.element;
        p.node = out.node;
        p.node_point = {out.node_point[0], out.node_point[1], out.node_point[2]};
        p.distance = out.distance;
        return p;
    }

private:
    friend class View;
    FeMesh(const Item& item, std::array<float, 2> range) : Item(item), range_(range) {}
    std::array<float, 2> range_{};
};

// The colour every edge, curve or isocurve draws in, as Python's LineColour: `set_colour`
// (0..1 RGB), or each part's own colour where `from_part`.
struct LineColour {
    std::array<float, 3> colour{};
    bool from_part = false;
};

// How every "dashed" item's hidden lines and points look, as Python's OccludedStyle: a dash
// and a gap in points, the share of coverage kept (above 0, at most 1), and optionally one
// colour (0..1 RGB) for all of them.
struct OccludedStyle {
    float dash = 6.0f;
    float gap = 4.0f;
    float dim = 0.5f;
    std::optional<std::array<float, 3>> colour;
};

// A viewport's camera in View::set_camera's words (view ABI 1.40): its eye and what it looks at
// (world) and its screen up (unit).
struct CameraLook {
    std::array<double, 3> eye{};
    std::array<double, 3> target{};
    std::array<float, 3> up{};
};

// A clip plane (View::set_clip_plane, view ABI 1.31), as Python's ClipPlane: what lies on the
// side `normal` points to is hidden. `cap` (0..1 RGB) fills the cut of every body; `hatch`
// (0..1 RGB, needs a cap) lines the cap at `hatch_angle` radians from the plane's first axis (default pi/4),
// `hatch_spacing` apart in model units (0: automatic, a fiftieth of the scene's size), each
// `hatch_width` points wide. 1.32: `outline` (0..1 RGB) draws the cut as a line
// `outline_width` points wide (0: 1, at most 100). 1.40: `cap_alpha` (0..1) the cap's opacity,
// below 1 a screen-door translucent cap, the cut body's inside showing through. View::clip_plane
// answers the normal of unit length; the hatch and outline numbers are these defaults where
// there is no hatch or outline, cap_alpha 1 where the cap is opaque or there is none.
struct ClipPlane {
    std::array<double, 3> point{};
    std::array<double, 3> normal{0.0, 0.0, 1.0};
    std::optional<std::array<float, 3>> cap;
    float cap_alpha = 1.0f;
    std::optional<std::array<float, 3>> hatch;
    float hatch_angle = 0.785398163f /* 45 degrees */;
    float hatch_spacing = 0.0f;
    float hatch_width = 1.0f;
    std::optional<std::array<float, 3>> outline;
    float outline_width = 1.0f;
};

// How a clip set's planes combine (view ABI 1.32): `intersection` (the default) draws where
// every plane keeps, `cutaway` hides only where every plane hides (two planes cut a quarter
// away). `inherit` is a viewport's: no set of its own, the view-wide one.
enum class ClipMode : std::uint32_t {
    intersection = CADACLYSM_VIEW_CLIP_INTERSECTION,
    cutaway = CADACLYSM_VIEW_CLIP_CUTAWAY,
    inherit = CADACLYSM_VIEW_CLIP_INHERIT
};

namespace detail {
// The library's clip plane from a wrapper's arguments (128 bytes: the loader needs 1.40), or
// a colour's refusal in `call`'s words. The cap's alpha: `cap_alpha` where given, else the
// cap's fourth number (1 for text or three numbers).
inline Result<CadaclysmViewClipPlane> clip_raw(const ViewState* s, const char* call, const std::array<double, 3>& point,
                                               const std::array<double, 3>& normal, const std::optional<Colour>& cap,
                                               const std::optional<Colour>& hatch, float hatch_angle, float hatch_spacing,
                                               float hatch_width, const std::optional<Colour>& outline,
                                               float outline_width, std::optional<float> cap_alpha) {
    Result<Paint> c = paint_for(s, call, cap);
    if (!c) return c.error();
    Result<Paint> h = paint_for(s, call, hatch);
    if (!h) return h.error();
    Result<Paint> o = paint_for(s, call, outline);
    if (!o) return o.error();
    CadaclysmViewClipPlane raw{};
    raw.size = sizeof raw;
    raw.cap = c->given ? 1u : 0u;
    raw.hatch = h->given ? 1u : 0u;
    raw.outline = o->given ? 1u : 0u;
    for (int i = 0; i < 3; ++i) {
        raw.point[i] = point[i];
        raw.normal[i] = normal[i];
        raw.cap_colour[i] = c->values[i];
        raw.hatch_colour[i] = h->values[i];
        raw.outline_colour[i] = o->values[i];
    }
    raw.hatch_angle = hatch_angle;
    raw.hatch_spacing = hatch_spacing;
    raw.hatch_width = hatch_width;
    raw.outline_width = outline_width;
    raw.cap_alpha = cap_alpha ? *cap_alpha : (c->given ? c->values[3] : 1.0f);
    return raw;
}
// A library's clip-plane answer as a ClipPlane.
inline ClipPlane clip_of(const CadaclysmViewClipPlane& raw) {
    ClipPlane plane;
    for (int i = 0; i < 3; ++i) {
        plane.point[i] = raw.point[i];
        plane.normal[i] = raw.normal[i];
    }
    if (raw.cap) plane.cap = std::array<float, 3>{raw.cap_colour[0], raw.cap_colour[1], raw.cap_colour[2]};
    plane.cap_alpha = raw.cap_alpha;
    if (raw.hatch) {
        plane.hatch = std::array<float, 3>{raw.hatch_colour[0], raw.hatch_colour[1], raw.hatch_colour[2]};
        plane.hatch_angle = raw.hatch_angle;
        plane.hatch_spacing = raw.hatch_spacing;
        plane.hatch_width = raw.hatch_width;
    }
    if (raw.outline) {
        plane.outline = std::array<float, 3>{raw.outline_colour[0], raw.outline_colour[1], raw.outline_colour[2]};
        plane.outline_width = raw.outline_width;
    }
    return plane;
}
// Whether the library's last refusal ends `end` ("is empty": an empty slot; "of its own": a
// viewport with no clip set of its own -- answers, not errors).
inline bool said_ending(const ViewState& s, const std::string& end) {
    const char* said = s.t->last_error();
    const std::string text = said ? said : "";
    return text.size() >= end.size() && text.compare(text.size() - end.size(), end.size(), end) == 0;
}
}  // namespace detail

class View {
public:
    View(View&&) noexcept = default;
    View& operator=(View&&) noexcept = default;
    View(const View&) = delete;
    View& operator=(const View&) = delete;
    ~View() = default;  // the state's destructor destroys the view, on the thread that made it

    // A window of its own (the terminal: drawn in the terminal).
    static Result<View> create(const ViewOptions& o = {}) { return make(nullptr, o, o.width, o.height, 0); }
    // No window and no display: a GPU adapter is enough. 0 x 0: 1280 x 800.
    static Result<View> offscreen(std::uint32_t width, std::uint32_t height, const ViewOptions& o = {}) {
        return make(nullptr, o, width ? width : 1280, height ? height : 800, 1);
    }
    // In a host's native window; the host forwards input(), resize() and draw().
    static Result<View> in_window(const ViewWindow& w, const ViewOptions& o = {}) {
        CadaclysmViewWindow raw{};
        raw.size = sizeof raw;
        raw.kind = w.kind;
        raw.window = w.handle;
        raw.window_id = w.id;
        raw.display = w.display;
        raw.width = w.width;
        raw.height = w.height;
        return make(&raw, o, w.width, w.height, 0);
    }

    // The library it was made with; nullptr for a moved-from View.
    const ViewLibrary* library() const noexcept { return state_ ? state_->library : nullptr; }
    // Destroyed (close()), or its window closed (run() ended, Escape, its close button).
    bool closed() const { return !state_ || state_->gone(); }
    // Destroys the view and its window; what its items kept is let go. Idempotent. Refused
    // on another thread than the one that made it.
    Result<void> close() {
        if (!state_ || !state_->handle) return {};
        if (state_->thread != std::this_thread::get_id())
            return detail::view_error("close: a view belongs to the thread that made it");
        state_->destroy();
        return {};
    }

    // -- showing: each returns the Item
    // A solid by handle; the item keeps it alive. `options` (1.21): a material, an opacity and
    // the faces to show alone (SolidOptions); without any, the 1.4 call.
    Result<Item> show(const blacksmith::Solid& solid, double tolerance = 0.05,
                      const std::optional<Colour>& rgb = std::nullopt, const SolidOptions& options = {}) {
        if (solid.closed()) return detail::view_error("solid: closed");
        std::uint32_t material = CADACLYSM_VIEW_MATERIAL_DEFAULT;
        if (!options.material.empty()) {
            auto found = detail::material_of(options.material);
            if (!found) return found.error();
            material = *found;
        }
        const bool plain = options.material.empty() && !options.opacity && !options.faces;
        const char* call = plain ? "cadaclysm_view_show_solid" : "cadaclysm_view_show_solid_faces";
        auto c = detail::paint_for(state_.get(), call, rgb);
        if (!c) return c.error();
        return add(call, [&](detail::ViewState& s) {
            if (plain) return s.t->show_solid(s.handle, detail::ViewAccess::handle(solid), tolerance, c->data());
            const std::uint32_t* faces = options.faces ? options.faces->data() : nullptr;
            static const std::uint32_t none = 0;
            if (options.faces && options.faces->empty()) faces = &none;
            return s.t->show_solid_faces(s.handle, detail::ViewAccess::handle(solid), tolerance, c->data(), material,
                                         options.opacity.value_or(1.0f), faces,
                                         options.faces ? static_cast<std::uint32_t>(options.faces->size()) : 0u);
        }, detail::ViewShown{detail::ViewAccess::keep(solid), nullptr});
    }
    // A scene by handle; the item keeps it alive.
    Result<Item> show(const Scene& scene) {
        if (scene.closed()) return detail::ViewAccess::closed(scene);
        return add("cadaclysm_view_show", [&](detail::ViewState& s) { return s.t->show(s.handle, detail::ViewAccess::handle(scene)); },
                   detail::ViewShown{detail::ViewAccess::keep(scene), detail::ViewAccess::identity(scene)});
    }
    // A node: its scene by handle with the siblings along its path hidden (Python's
    // _show_node; framing it is the caller's). The item borrows from the Node's Scene: keep
    // the Scene while it is shown.
    Result<Item> show(const Node& node) {
        const CadaclysmScene* scene = detail::ViewAccess::handle(node);
        auto item = add("cadaclysm_view_show", [&](detail::ViewState& s) { return s.t->show(s.handle, scene); },
                        detail::ViewShown{nullptr, detail::ViewAccess::identity(node)});
        if (!item) return item;
        for (std::uint32_t hidden : detail::ViewAccess::siblings_along_path(node)) {
            auto done = item->set_node_visible(hidden, false);
            if (!done) return done.error();
        }
        return item;
    }
    // positions: three floats a point; indices: three a triangle; normals (empty: none):
    // one a position; edges (empty: none): two points a segment. `options` (1.40): a material
    // and an opacity, set with Item::set_look right after the show -- a refusal there removes
    // the item and is returned; a material name not one of the seven is refused before it.
    Result<Item> show_mesh(const std::vector<float>& positions, const std::vector<std::uint32_t>& indices,
                           const std::vector<float>& normals = {}, const std::vector<float>& edges = {},
                           const std::optional<Colour>& rgb = std::nullopt, const MeshOptions& options = {}) {
        const bool look = !options.material.empty() || options.opacity.has_value();
        if (!options.material.empty()) {
            auto m = detail::material_of(options.material);
            if (!m) return m.error();
        }
        if (positions.size() % 3)
            return detail::view_error("positions is three numbers a point, not " + std::to_string(positions.size()));
        if (!normals.empty() && normals.size() != positions.size())
            return detail::view_error("a mesh has " + std::to_string(positions.size() / 3) + " positions but " +
                                      std::to_string(normals.size() / 3) + " normals");
        if (edges.size() % 6)
            return detail::view_error("edges is two points a segment (6 numbers), not " + std::to_string(edges.size()));
        if (!options.colours.empty() && options.colours.size() != positions.size())
            return detail::view_error("a mesh has " + std::to_string(positions.size() / 3) + " positions but " +
                                      std::to_string(options.colours.size()) + " colour numbers, not three a vertex");
        auto vertices = detail::count_of(positions.size() / 3, "show_mesh positions");
        if (!vertices) return vertices.error();
        auto index_count = detail::count_of(indices.size(), "show_mesh indices");
        if (!index_count) return index_count.error();
        auto edge_count = detail::count_of(edges.size() / 6, "show_mesh edges");
        if (!edge_count) return edge_count.error();
        auto c = detail::paint_for(state_.get(), "cadaclysm_view_show_mesh", rgb);
        if (!c) return c.error();
        CadaclysmViewMesh m{};
        m.size = sizeof m;
        m.positions = detail::non_null(positions);
        m.vertex_count = *vertices;
        m.normals = normals.empty() ? nullptr : normals.data();
        m.indices = detail::non_null(indices);
        m.index_count = *index_count;
        m.edges = edges.empty() ? nullptr : edges.data();
        m.edge_count = *edge_count;
        m.rgb = c->data();
        m.colours = options.colours.empty() ? nullptr : options.colours.data();
        Result<Item> item =
            add("cadaclysm_view_show_mesh", [&](detail::ViewState& s) { return s.t->show_mesh(s.handle, &m); }, {});
        if (!item || !look) return item;
        Result<void> shaded =
            item->set_look(options.material.empty() ? "default" : options.material, options.opacity.value_or(1.0f));
        if (!shaded) {
            (void)item->remove();
            return shaded.error();
        }
        return item;
    }
    // 1.40: item `source`'s triangles drawn at each placement as one new item, uploaded once.
    // A placement is a column-major 4x4, world from the source's own coordinates (the source's
    // placement is not applied: the identity draws an instance where the source was shown).
    // `colours`: none (empty), or one an instance -- its own colour (see Colour), std::nullopt for
    // none of its own (the item's colour, Item::set_colour, else the source's). The source's
    // material and opacity are the instances' (Item::set_look). The new item draws triangles
    // only; the source stays shown -- hide or remove it if only the instances should draw. The
    // library refuses a source with no triangles (an overlay, an image, a text, points, an
    // instanced item), a placement not finite or not invertible, and (the terminal and the
    // render view library) instances at all.
    Result<Item> show_instances(std::uint32_t source, const std::vector<std::array<double, 16>>& placements,
                                const std::vector<std::optional<Colour>>& colours = {}) {
        auto raw = detail::instances_of(state_.get(), "cadaclysm_view_show_instances", placements, colours);
        if (!raw) return raw.error();
        return add("cadaclysm_view_show_instances", [&](detail::ViewState& s) {
            return s.t->show_instances(s.handle, source, detail::non_null(raw->placements), raw->count, raw->colours());
        }, {});
    }
    Result<Item> show_instances(const Item& source, const std::vector<std::array<double, 16>>& placements,
                                const std::vector<std::optional<Colour>>& colours = {}) {
        return show_instances(source.id(), placements, colours);
    }
    // 1.40: `image` (the bytes of a PNG, JPEG, WebP or KTX2 file) laid on item `target`'s faces
    // as a new item (see DecalOptions), in the target's material: it takes the target's
    // placement, visibility and layer, and goes when the target goes. A projection or mode name
    // other than DecalOptions' is refused before the library is called; the library refuses a
    // target with no surface, an empty or unreadable image, a size or axis that makes no
    // rectangle, nothing of the target under it, and (the terminal and the render view library)
    // decals at all, in its own words.
    Result<Item> show_decal(std::uint32_t target, const std::vector<std::uint8_t>& image, const DecalOptions& options) {
        CadaclysmViewDecal raw{};
        raw.size = sizeof raw;
        if (options.projection == "planar") {
            raw.projection = CADACLYSM_VIEW_DECAL_PLANAR;
        } else if (options.projection == "cylindrical") {
            raw.projection = CADACLYSM_VIEW_DECAL_CYLINDRICAL;
        } else {
            return detail::view_error("projection: '" + options.projection + "' is not 'planar' or 'cylindrical'");
        }
        if (options.mode == "overlay") {
            raw.mode = CADACLYSM_VIEW_DECAL_OVERLAY;
        } else if (options.mode == "replace") {
            raw.mode = CADACLYSM_VIEW_DECAL_REPLACE;
        } else {
            return detail::view_error("mode: '" + options.mode + "' is not 'overlay' or 'replace'");
        }
        auto bytes = detail::count_of(image.size(), "image");
        if (!bytes) return bytes.error();
        std::uint32_t face_count = 0;
        if (options.faces) {
            auto n = detail::count_of(options.faces->size(), "faces");
            if (!n) return n.error();
            face_count = *n;
            raw.faces = detail::non_null(*options.faces);
        }
        raw.face_count = face_count;
        raw.image = detail::non_null(image);
        raw.image_len = *bytes;
        for (int i = 0; i < 3; ++i) {
            raw.centre[i] = options.centre[i];
            raw.right[i] = options.right[i];
            raw.up[i] = options.up[i];
        }
        raw.width = options.width;
        raw.height = options.height;
        raw.depth = options.depth;
        raw.repeat[0] = options.repeat[0];
        raw.repeat[1] = options.repeat[1];
        return add("cadaclysm_view_show_decal", [&](detail::ViewState& s) { return s.t->show_decal(s.handle, target, &raw); }, {});
    }
    Result<Item> show_decal(const Item& target, const std::vector<std::uint8_t>& image, const DecalOptions& options) {
        return show_decal(target.id(), image, options);
    }
    // Six floats a segment: two points.
    Result<Item> show_lines(const std::vector<float>& segments, const std::optional<Colour>& rgb = std::nullopt) {
        if (segments.size() % 6)
            return detail::view_error("segments is two points a segment (6 numbers), not " + std::to_string(segments.size()));
        auto n = detail::count_of(segments.size() / 6, "show_lines");
        if (!n) return n.error();
        auto c = detail::paint_for(state_.get(), "cadaclysm_view_show_lines", rgb);
        if (!c) return c.error();
        return add("cadaclysm_view_show_lines", [&](detail::ViewState& s) {
            return s.t->show_lines(s.handle, detail::non_null(segments), *n, c->data());
        }, {});
    }
    // Points, three floats each: a disc of `size_px` device pixels across (1 to 64) at each, in
    // `rgb` (none: the edge colour), as one item. A point does not pick; the item is framed by
    // its points' box. The library refuses a value that is not finite and a size out of range;
    // the terminal library refuses points (it has no way to draw a dot).
    Result<Item> show_points(const std::vector<float>& positions, const std::optional<Colour>& rgb = std::nullopt,
                             float size_px = 8.0f) {
        if (positions.size() % 3)
            return detail::view_error("show_points: three numbers a point, not " + std::to_string(positions.size()));
        auto n = detail::count_of(positions.size() / 3, "show_points");
        if (!n) return n.error();
        auto c = detail::paint_for(state_.get(), "cadaclysm_view_show_points", rgb);
        if (!c) return c.error();
        return add("cadaclysm_view_show_points", [&](detail::ViewState& s) {
            return s.t->show_points(s.handle, detail::non_null(positions), *n, c->data(), size_px);
        }, {});
    }
    // 1.29: drafting glyphs of one `kind` at each point of `at` (three floats each), `size_pt`
    // points across (1 to 128), in `colour` (std::nullopt: the edge colour), turned to `dir`
    // (three floats a glyph, as projected on the screen; std::nullopt: unturned; an arrow
    // points along it). Glyph i is node i: it picks as the item and node i. The terminal and
    // render view libraries draw no glyphs and refuse it.
    Result<Item> show_glyphs(const std::vector<float>& at, GlyphKind kind, float size_pt = 12.0f,
                             const std::optional<Colour>& colour = std::nullopt,
                             const std::optional<std::vector<float>>& dir = std::nullopt) {
        if (at.size() % 3)
            return detail::view_error("show_glyphs takes three numbers a point, not " + std::to_string(at.size()));
        if (dir && dir->size() != at.size())
            return detail::view_error("show_glyphs has " + std::to_string(at.size() / 3) + " points but " +
                                      std::to_string(dir->size() / 3) + " directions");
        const char* call = "cadaclysm_view_show_glyphs";
        Result<detail::Paint> c = detail::paint_for(state_.get(), call, colour);
        if (!c) return c.error();
        return add(call, [&](detail::ViewState& s) {
            return s.t->show_glyphs(s.handle, detail::non_null(at), dir ? detail::non_null(*dir) : nullptr, at.size() / 3,
                                    static_cast<std::uint32_t>(kind), size_pt, c->data());
        }, {});
    }
    // A CAM job on a stock, paused at its start, as Python's View.show_machining: `programs` in
    // run order, `stock` as its min and max corners, `part` (std::nullopt: none) to colour by
    // deviation, `options` where the library's defaults (cell, tolerance 0.05, skin 0.3,
    // rapid_rate 5000 mm/min) are not wanted. Play it with play(). A shape that is none of
    // "flat", "ball", "drill", "vbit" or "bullnose", a number that is not finite, a part that
    // is not whole triangles of x y z triples, or an index past its vertices is refused before
    // the library is called.
    Result<Machining> show_machining(const std::vector<MachiningProgram>& programs, const MachiningStock& stock,
                                     const std::optional<MachiningPart>& part = std::nullopt,
                                     const MachiningOptions& options = MachiningOptions()) {
        Result<std::uint32_t> program_count = detail::count_of(programs.size(), "show_machining");
        if (!program_count) return program_count.error();
        std::vector<CadaclysmViewProgram> raw(programs.size());
        for (std::size_t k = 0; k < programs.size(); ++k) {
            const MachiningTool& tool = programs[k].tool;
            std::uint32_t shape = 0;
            if (tool.shape == "flat") {
                shape = CADACLYSM_VIEW_TOOL_FLAT;
            } else if (tool.shape == "ball") {
                shape = CADACLYSM_VIEW_TOOL_BALL;
            } else if (tool.shape == "drill") {
                shape = CADACLYSM_VIEW_TOOL_DRILL;
            } else if (tool.shape == "vbit") {
                shape = CADACLYSM_VIEW_TOOL_VBIT;
            } else if (tool.shape == "bullnose") {
                shape = CADACLYSM_VIEW_TOOL_BULLNOSE;
            } else {
                return detail::view_error("shape " + detail::quoted(tool.shape) +
                                          ": one of flat, ball, drill, vbit, bullnose");
            }
            if (!std::isfinite(tool.diameter) || !std::isfinite(tool.flute_length) || !std::isfinite(tool.angle) || !std::isfinite(tool.corner_radius))
                return detail::view_error("tool: diameter, flute_length, angle and corner_radius are finite numbers");
            if (programs[k].gcode.find('\0') != std::string::npos)
                return detail::view_error("gcode: a NUL character cannot be sent (the C string ends there)");
            CadaclysmViewProgram& p = raw[k];
            p.size = sizeof p;
            p.tool_number = tool.number;
            p.tool_shape = shape;
            p.tool_diameter = tool.diameter;
            p.tool_flute_length = tool.flute_length;
            p.tool_angle = tool.angle;
            p.tool_corner_radius = tool.corner_radius;
            p.gcode = programs[k].gcode.c_str();
        }
        CadaclysmViewMachining m{};
        m.size = sizeof m;
        m.program_count = *program_count;
        m.programs = detail::non_null(raw);
        for (std::size_t a = 0; a < 3; ++a) {
            if (!std::isfinite(stock.min[a]) || !std::isfinite(stock.max[a]))
                return detail::view_error("stock: min and max are finite numbers");
            m.stock_min[a] = stock.min[a];
            m.stock_max[a] = stock.max[a];
        }
        if (part) {
            for (float x : part->positions)
                if (!std::isfinite(x)) return detail::view_error("part positions: finite numbers");
            if (part->positions.size() % 3)
                return detail::view_error("part positions: " + std::to_string(part->positions.size()) +
                                          " numbers is not a whole number of x y z triples");
            if (part->indices.size() % 3)
                return detail::view_error("part indices: " + std::to_string(part->indices.size()) +
                                          " is not a whole number of triangles");
            std::size_t vertices = part->positions.size() / 3;
            for (std::uint32_t i : part->indices)
                if (i >= vertices)
                    return detail::view_error("part indices: " + std::to_string(i) + " is past the last of " +
                                              std::to_string(vertices) + " vertices");
            Result<std::uint32_t> vertex_count = detail::count_of(vertices, "show_machining part");
            if (!vertex_count) return vertex_count.error();
            Result<std::uint32_t> index_count = detail::count_of(part->indices.size(), "show_machining part");
            if (!index_count) return index_count.error();
            m.part_positions = detail::non_null(part->positions);
            m.part_indices = detail::non_null(part->indices);
            m.part_vertex_count = *vertex_count;
            m.part_index_count = *index_count;
        }
        if ((options.cell && !std::isfinite(*options.cell)) || (options.tolerance && !std::isfinite(*options.tolerance)) ||
            (options.skin && !std::isfinite(*options.skin)) || (options.rapid_rate && !std::isfinite(*options.rapid_rate)))
            return detail::view_error("show_machining options: cell, tolerance, skin and rapid_rate are finite numbers");
        m.cell = options.cell.value_or(0.0);
        m.tolerance = options.tolerance.value_or(0.0);
        m.rapid_rate = options.rapid_rate.value_or(0.0);
        if (options.skin) {
            m.skin = *options.skin;
            m.skin_set = 1;
        }
        Result<Item> item = add("cadaclysm_view_show_machining",
                                [&](detail::ViewState& s) { return s.t->show_machining(s.handle, &m); }, {});
        if (!item) return item.error();
        return Machining(*item);
    }
    // Rational cubics, sixteen floats each (four x, y, z, w control points).
    Result<Item> show_curves(const std::vector<float>& beziers, const std::optional<Colour>& rgb = std::nullopt) {
        if (beziers.size() % 16)
            return detail::view_error("show_curves takes four x, y, z, w control points (16 numbers) a curve, not " +
                                      std::to_string(beziers.size()));
        auto n = detail::count_of(beziers.size() / 16, "show_curves");
        if (!n) return n.error();
        auto c = detail::paint_for(state_.get(), "cadaclysm_view_show_curves", rgb);
        if (!c) return c.error();
        return add("cadaclysm_view_show_curves", [&](detail::ViewState& s) {
            return s.t->show_curves(s.handle, detail::non_null(beziers), *n, c->data());
        }, {});
    }
    // NURBS curves drawn exact, as one item in `rgb` (else the curve colour). The pick's node is
    // the curve's index in `curves`, its segment the Bezier piece hit and its `t` the curve parameter there.
    Result<Item> show_nurbs(const std::vector<std::reference_wrapper<const blacksmith::NurbsCurve>>& curves,
                            const std::optional<Colour>& rgb = std::nullopt) {
        if (curves.empty()) return detail::view_error("show_nurbs: no curves");
        std::vector<std::uint32_t> degrees, counts;
        std::vector<double> controls, knots;
        std::size_t index = 0;
        for (const blacksmith::NurbsCurve& curve : curves) {
            Result<std::vector<blacksmith::Vec3>> points = curve.control_points();
            if (!points) return points.error();
            Result<std::vector<double>> weights = curve.weights();
            if (!weights) return weights.error();
            Result<std::vector<double>> ks = curve.knots();
            if (!ks) return ks.error();
            if (std::optional<Error> bad = detail::nurbs_curve_refusal(index, curve.degree(), points->size(), weights->size(), ks->size()))
                return *bad;
            ++index;
            degrees.push_back(curve.degree());
            counts.push_back(static_cast<std::uint32_t>(points->size()));
            for (std::size_t i = 0; i < points->size(); ++i) {
                controls.push_back((*points)[i][0]);
                controls.push_back((*points)[i][1]);
                controls.push_back((*points)[i][2]);
                controls.push_back((*weights)[i]);
            }
            knots.insert(knots.end(), ks->begin(), ks->end());
        }
        Result<std::uint32_t> n = detail::count_of(degrees.size(), "show_nurbs");
        if (!n) return n.error();
        Result<detail::Paint> c = detail::paint_for(state_.get(), "cadaclysm_view_show_nurbs", rgb);
        if (!c) return c.error();
        return add("cadaclysm_view_show_nurbs", [&](detail::ViewState& s) {
            return s.t->show_nurbs(s.handle, detail::non_null(degrees), detail::non_null(counts), *n,
                                   detail::non_null(controls), detail::non_null(knots), c->data());
        }, {});
    }
    Result<Item> show_nurbs(const blacksmith::NurbsCurve& curve, const std::optional<Colour>& rgb = std::nullopt) {
        return show_nurbs(std::vector<std::reference_wrapper<const blacksmith::NurbsCurve>>{std::cref(curve)}, rgb);
    }
    // A NURBS curve by show(): the same as show_nurbs.
    Result<Item> show(const blacksmith::NurbsCurve& curve, const std::optional<Colour>& rgb = std::nullopt) {
        return show_nurbs(curve, rgb);
    }
    // A list of NURBS curves by show(): the same as show_nurbs.
    Result<Item> show(const std::vector<std::reference_wrapper<const blacksmith::NurbsCurve>>& curves,
                      const std::optional<Colour>& rgb = std::nullopt) {
        return show_nurbs(curves, rgb);
    }
    // Profiles drawn exact as their curves in their plane at z = 0: one item in `rgb` (else the
    // curve colour).
    // The pick's node is the profile's index in `profiles`, its segment the profile's own segment.
    Result<Item> show_profiles(const std::vector<std::reference_wrapper<const blacksmith::Profile>>& profiles,
                               const std::optional<Colour>& rgb = std::nullopt) {
        if (profiles.empty()) return detail::view_error("show_profiles: no profiles");
        std::vector<double> beziers;
        std::vector<std::uint32_t> segments, counts;
        for (const blacksmith::Profile& p : profiles) {
            Result<std::vector<double>> b = p.beziers();
            if (!b) return b.error();
            Result<std::vector<std::uint32_t>> g = p.bezier_segments();
            if (!g) return g.error();
            if (b->size() % 16 || g->size() != b->size() / 16)
                return detail::view_error("show_profiles: a profile's Beziers and their segments disagree");
            beziers.insert(beziers.end(), b->begin(), b->end());
            segments.insert(segments.end(), g->begin(), g->end());
            counts.push_back(static_cast<std::uint32_t>(g->size()));
        }
        Result<std::uint32_t> n = detail::count_of(segments.size(), "show_profiles");
        if (!n) return n.error();
        Result<std::uint32_t> pn = detail::count_of(counts.size(), "show_profiles");
        if (!pn) return pn.error();
        Result<detail::Paint> c = detail::paint_for(state_.get(), "cadaclysm_view_show_profiles", rgb);
        if (!c) return c.error();
        return add("cadaclysm_view_show_profiles", [&](detail::ViewState& s) {
            return s.t->show_profiles(s.handle, detail::non_null(beziers), *n, detail::non_null(segments),
                                      detail::non_null(counts), *pn, c->data());
        }, {});
    }
    Result<Item> show_profiles(const blacksmith::Profile& profile, const std::optional<Colour>& rgb = std::nullopt) {
        return show_profiles(std::vector<std::reference_wrapper<const blacksmith::Profile>>{std::cref(profile)}, rgb);
    }
    // A profile by show(): the same as show_profiles.
    Result<Item> show(const blacksmith::Profile& profile, const std::optional<Colour>& rgb = std::nullopt) {
        return show_profiles(profile, rgb);
    }
    // corners: bottom-left, bottom-right, top-right, top-left; rgba (width x height x 4
    // bytes) rows from the top.
    Result<Item> show_image(const std::array<float, 12>& corners, const std::vector<std::uint8_t>& rgba,
                            std::uint32_t width, std::uint32_t height, float opacity = 1.0f) {
        auto need = detail::pixel_bytes(width, height, "show_image");
        if (!need) return need.error();
        if (rgba.size() != *need)
            return detail::view_error("show_image: " + std::to_string(width) + " x " + std::to_string(height) +
                                      " pixels need " + std::to_string(*need) + " bytes (rgba), not " +
                                      std::to_string(rgba.size()));
        CadaclysmViewImage raw{};
        raw.size = sizeof raw;
        for (std::size_t i = 0; i < 12; ++i) raw.corners[i] = corners[i];
        raw.rgba = detail::non_null(rgba);
        raw.width = width;
        raw.height = height;
        raw.opacity = opacity;
        return add("cadaclysm_view_show_image", [&](detail::ViewState& s) { return s.t->show_image(s.handle, &raw); }, {});
    }
    // Text at the point `at`: a label or world text, as TextOptions says (its defaults: a
    // white 12-pixel label, its bottom-left corner on the point). Item::set_text changes the
    // string later. Refused: an unknown mode or align, a NUL in `text`, colour text the
    // library refuses, and what the library refuses (a size not finite and positive, world
    // `right` and `up` parallel, an unknown font), with its reason.
    Result<Item> show_text(std::string_view text, const std::array<float, 3>& at, const TextOptions& o = {}) {
        static const std::pair<const char*, std::uint32_t> modes[] = {{"label", CADACLYSM_VIEW_TEXT_LABEL},
                                                                      {"world", CADACLYSM_VIEW_TEXT_WORLD}};
        static const std::pair<const char*, std::uint32_t> aligns[] = {
            {"top-left", CADACLYSM_VIEW_ALIGN_TOP_LEFT},       {"top", CADACLYSM_VIEW_ALIGN_TOP},
            {"top-right", CADACLYSM_VIEW_ALIGN_TOP_RIGHT},     {"left", CADACLYSM_VIEW_ALIGN_LEFT},
            {"centre", CADACLYSM_VIEW_ALIGN_CENTRE},           {"center", CADACLYSM_VIEW_ALIGN_CENTRE},
            {"right", CADACLYSM_VIEW_ALIGN_RIGHT},             {"bottom-left", CADACLYSM_VIEW_ALIGN_BOTTOM_LEFT},
            {"bottom", CADACLYSM_VIEW_ALIGN_BOTTOM},           {"bottom-right", CADACLYSM_VIEW_ALIGN_BOTTOM_RIGHT}};
        auto named = [](const auto& table, const std::string& value, const char* what) -> Result<std::uint32_t> {
            std::string names;
            for (const auto& entry : table) {
                if (value == entry.first) return entry.second;
                names += (names.empty() ? "" : ", ") + std::string(entry.first);
            }
            return detail::view_error(std::string(what) + " " + detail::quoted(value) + ": one of " + names);
        };
        auto mode = named(modes, o.mode, "mode");
        if (!mode) return mode.error();
        auto align = named(aligns, o.align, "align");
        if (!align) return align.error();
        auto shown = detail::text_of(text);
        if (!shown) return shown.error();
        auto rgb = detail::paint_for(state_.get(), "cadaclysm_view_show_text", o.colour);
        if (!rgb) return rgb.error();
        auto box = detail::paint(*state_->t, o.box);
        if (!box) return box.error();
        CadaclysmViewText raw{};
        raw.size = sizeof raw;
        raw.text = shown->c_str();
        raw.mode = *mode;
        for (std::size_t i = 0; i < 3; ++i) {
            raw.at[i] = at[i];
            raw.right[i] = o.right ? (*o.right)[i] : 0.0f;
            raw.up[i] = o.up ? (*o.up)[i] : 0.0f;
            raw.rgb[i] = rgb->values[i];
        }
        raw.height = o.size;
        raw.align = *align;
        raw.offset[0] = o.offset[0];
        raw.offset[1] = o.offset[1];
        if (box->given)
            for (std::size_t i = 0; i < 4; ++i) raw.box_rgba[i] = box->values[i];
        raw.box_padding = o.padding;
        raw.on_top = o.on_top ? 1u : 0u;
        raw.font = o.font;
        return add("cadaclysm_view_show_text", [&](detail::ViewState& s) { return s.t->show_text(s.handle, &raw); }, {});
    }

    // -- overlays (1.24): a HUD over the whole window

    // A 2D shape over the window: `shape` in pixels (one profile unit a pixel, y up), its origin
    // hung `x`, `y` pixels inward from `anchor` -- stroked, in its own colour or white, and its
    // closed loops filled (holes cut, even-odd) only where the style gives a fill (OverlayStyle).
    // Drawn after everything else, never moved by
    // the camera, kept in place as the window resizes; a click on it picks it (ViewPick::overlay)
    // and nothing beneath.
    Result<Overlay> show_overlay(const blacksmith::Profile& shape, Anchor anchor, float x, float y,
                                 const OverlayStyle& style = {}) {
        std::vector<std::reference_wrapper<const blacksmith::Profile>> one{std::cref(shape)};
        return show_overlay(one, anchor, x, y, style);
    }
    // Several profiles as one overlay -- a crosshair's two strokes, a frame's two loops: their
    // fills together by the even-odd rule. The stroke falls back on the first coloured profile's
    // colour.
    Result<Overlay> show_overlay(const std::vector<std::reference_wrapper<const blacksmith::Profile>>& shapes,
                                 Anchor anchor, float x, float y, const OverlayStyle& style = {}) {
        if (shapes.empty()) return detail::view_error("show_overlay: at least one profile");
        std::vector<float> beziers;
        std::optional<std::array<float, 4>> own;
        for (const blacksmith::Profile& p : shapes) {
            Result<std::vector<double>> b = p.beziers();
            if (!b) return b.error();
            for (double v : *b) beziers.push_back(static_cast<float>(v));
            if (own) continue;
            Result<std::optional<Vec3>> c = p.colour();
            if (!c) return c.error();
            if (*c) own = std::array<float, 4>{static_cast<float>((**c)[0]), static_cast<float>((**c)[1]),
                                               static_cast<float>((**c)[2]), 1.0f};
        }
        return show_overlay_curves(beziers, own, anchor, x, y, style);
    }
    // Rational cubic Beziers, sixteen floats each (x, y, z, w per control point, z not read: a
    // profile's beziers()), in pixels, as one overlay: loops split where a curve does not start
    // where the last ended, closed where one ends where it started.
    Result<Overlay> show_overlay(const std::vector<float>& beziers, Anchor anchor, float x, float y,
                                 const OverlayStyle& style = {}) {
        return show_overlay_curves(beziers, std::nullopt, anchor, x, y, style);
    }
    // Text over the window: its box hangs from `anchor` by the same point (its top-right corner
    // for top_right), `x`, `y` pixels inward -- the box's padding included where it has one.
    // `o` as show_text's, in pixels; its mode, align, offset, on_top, right and up are not read.
    // Item::set_text changes it cheaply (a frame counter).
    Result<Overlay> show_overlay_text(std::string_view text, Anchor anchor, float x, float y,
                                      const TextOptions& o = {}, std::int32_t order = 0) {
        Result<std::string> shown = detail::text_of(text);
        if (!shown) return shown.error();
        Result<detail::Paint> rgb = detail::paint_for(state_.get(), "cadaclysm_view_show_text", o.colour);
        if (!rgb) return rgb.error();
        Result<detail::Paint> box = detail::paint(*state_->t, o.box);
        if (!box) return box.error();
        CadaclysmViewText raw{};
        raw.size = sizeof raw;
        raw.text = shown->c_str();
        raw.mode = CADACLYSM_VIEW_TEXT_SCREEN;
        for (std::size_t i = 0; i < 3; ++i) raw.rgb[i] = rgb->values[i];
        raw.height = o.size;
        raw.align = static_cast<std::uint32_t>(anchor);
        raw.offset[0] = x;
        raw.offset[1] = y;
        if (box->given)
            for (std::size_t i = 0; i < 4; ++i) raw.box_rgba[i] = box->values[i];
        raw.box_padding = o.padding;
        raw.on_top = 1u;
        raw.font = o.font;
        raw.order = order;
        Result<Item> item = add("cadaclysm_view_show_text", [&](detail::ViewState& s) { return s.t->show_text(s.handle, &raw); }, {});
        if (!item) return item.error();
        return Overlay(*item, anchor);
    }
    // An image over the window: `rgba` (width x height x 4 bytes, rows from the top, straight
    // alpha), its box hanging from `anchor` by the same point, `x`, `y` pixels inward, drawn
    // `draw_width` x `draw_height` pixels (0: its own size) at `opacity` (above 0, at most 1).
    Result<Overlay> show_overlay_image(const std::vector<std::uint8_t>& rgba, std::uint32_t width, std::uint32_t height,
                                       Anchor anchor, float x, float y, float draw_width = 0.0f, float draw_height = 0.0f,
                                       float opacity = 1.0f, std::int32_t order = 0) {
        Result<std::uint64_t> need = detail::pixel_bytes(width, height, "show_overlay_image");
        if (!need) return need.error();
        if (rgba.size() != *need)
            return detail::view_error("show_overlay_image: " + std::to_string(width) + " x " + std::to_string(height) +
                                      " pixels need " + std::to_string(*need) + " bytes (w * h * 4), not " +
                                      std::to_string(rgba.size()));
        if (!(opacity > 0.0f))
            return detail::view_error("show_overlay_image: opacity " + std::to_string(opacity) +
                                      ": more than 0, at most 1 (0 would be the library's 1)");
        CadaclysmViewOverlayImage raw{};
        raw.size = sizeof raw;
        raw.anchor = static_cast<std::uint32_t>(anchor);
        raw.rgba = detail::non_null(rgba);
        raw.width = width;
        raw.height = height;
        raw.offset[0] = x;
        raw.offset[1] = y;
        raw.extent[0] = draw_width;
        raw.extent[1] = draw_height;
        raw.opacity = opacity;
        raw.order = order;
        Result<Item> item = add("cadaclysm_view_show_overlay_image",
                                [&](detail::ViewState& s) { return s.t->show_overlay_image(s.handle, &raw); }, {});
        if (!item) return item.error();
        return Overlay(*item, anchor);
    }

    // 1.45 (OCCT's MeshVS): a finite-element mesh, `nodes` three floats a node and `elements` its
    // elements' node numbers, element after element, drawn as its outer faces (a volume element's
    // where no other element shares them) coloured as `options` says (see FeMeshOptions). A FeMesh
    // whose range() is the one used. The render view library refuses it (no vertex colours).
    Result<FeMesh> show_fe_mesh(const std::vector<float>& nodes, const std::vector<std::uint32_t>& elements,
                                const FeMeshOptions& options = {}) {
        if (!options.values.empty() && !options.element_values.empty())
            return detail::view_error("show_fe_mesh: give values a node or element_values, not both");
        if (nodes.empty() || nodes.size() % 3)
            return detail::view_error("show_fe_mesh: nodes is three numbers a node, not " + std::to_string(nodes.size()));
        auto node_count = detail::count_of(nodes.size() / 3, "show_fe_mesh nodes");
        if (!node_count) return node_count.error();
        CadaclysmViewFeMesh m{};
        m.size = sizeof m;
        m.node_count = *node_count;
        m.nodes = nodes.data();
        m.elements = detail::non_null(elements);
        std::vector<std::uint32_t> kinds;
        if (!options.kinds.empty()) {
            kinds.reserve(options.kinds.size());
            for (const std::string& k : options.kinds) {
                auto code = detail::fe_kind_of(k);
                if (!code) return code.error();
                kinds.push_back(*code);
            }
            auto count = detail::count_of(kinds.size(), "show_fe_mesh kinds");
            if (!count) return count.error();
            m.element_kinds = kinds.data();
            m.element_count = *count;
        } else {
            auto code = detail::fe_kind_of(options.kind);
            if (!code) return code.error();
            static constexpr std::size_t per_kind[] = {3, 4, 4, 8, 6, 5, 6, 8, 10, 20, 15, 13};
            std::size_t per = per_kind[*code];
            if (elements.empty() || elements.size() % per)
                return detail::view_error("show_fe_mesh: " + std::to_string(elements.size()) + " node numbers are no whole " +
                                          options.kind + " elements of " + std::to_string(per));
            auto count = detail::count_of(elements.size() / per, "show_fe_mesh elements");
            if (!count) return count.error();
            m.element_kind = *code;
            m.element_count = *count;
        }
        if (!options.values.empty()) {
            if (options.values.size() != m.node_count)
                return detail::view_error("show_fe_mesh: " + std::to_string(options.values.size()) + " values for " +
                                          std::to_string(m.node_count) + " nodes");
            m.values = options.values.data();
        }
        if (!options.element_values.empty()) {
            if (options.element_values.size() != m.element_count)
                return detail::view_error("show_fe_mesh: " + std::to_string(options.element_values.size()) +
                                          " element values for " + std::to_string(m.element_count) + " elements");
            m.element_values = options.element_values.data();
        }
        auto ramp = detail::ramp_of(options.ramp, "show_fe_mesh");
        if (!ramp) return ramp.error();
        m.ramp = *ramp;
        m.edges = options.edges ? 1u : 0u;
        if (!options.displacements.empty()) {
            if (options.displacements.size() != nodes.size())
                return detail::view_error("show_fe_mesh: " + std::to_string(options.displacements.size()) +
                                          " displacement numbers for " + std::to_string(m.node_count) +
                                          " nodes: three a node");
            m.displacements = options.displacements.data();
        }
        if (!std::isfinite(options.deform_scale) || options.deform_scale < 0.0f)
            return detail::view_error("show_fe_mesh: deform_scale " + std::to_string(options.deform_scale) +
                                      ": finite and positive, or 0 for the automatic one");
        m.deform_scale = options.deform_scale;
        if (options.bands > 256)
            return detail::view_error("show_fe_mesh: " + std::to_string(options.bands) + " bands: 0 (smooth) to 256");
        m.bands = options.bands;
        if (options.range) {
            const std::array<float, 2>& r = *options.range;
            if (!(r[0] < r[1]))
                return detail::view_error("show_fe_mesh: range " + std::to_string(r[0]) + ".." + std::to_string(r[1]) +
                                          ": the smaller first, not equal");
            m.range[0] = r[0];
            m.range[1] = r[1];
        }
        std::array<float, 2> used{};
        Result<Item> item = add("cadaclysm_view_show_fe_mesh",
                                [&](detail::ViewState& s) { return s.t->show_fe_mesh(s.handle, &m, used.data()); }, {});
        if (!item) return item.error();
        return FeMesh(*item, used);
    }
    // 1.45 (OCCT's MeshVS_VectorPrsBuilder): vectors as arrows, from each of `points` (three
    // floats a point: nodes, element centres) along its three floats of `vectors`, a solid shaft
    // and cone head, coloured as `options` says (see FeVectorsOptions). A zero or NaN vector draws
    // nothing. A FeMesh whose range() is the magnitudes' range used, for show_colour_scale. The
    // render view library refuses it (no vertex colours).
    Result<FeMesh> show_fe_vectors(const std::vector<float>& points, const std::vector<float>& vectors,
                                   const FeVectorsOptions& options = {}) {
        if (points.empty() || points.size() % 3)
            return detail::view_error("show_fe_vectors: points is three numbers a point, not " +
                                      std::to_string(points.size()));
        if (vectors.size() != points.size())
            return detail::view_error("show_fe_vectors: " +
                                      std::to_string(vectors.size() % 3 ? vectors.size() : vectors.size() / 3) +
                                      " vectors for " + std::to_string(points.size() / 3) + " points");
        auto point_count = detail::count_of(points.size() / 3, "show_fe_vectors points");
        if (!point_count) return point_count.error();
        CadaclysmViewFeVectors m{};
        m.size = sizeof m;
        m.point_count = *point_count;
        m.points = points.data();
        m.vectors = vectors.data();
        auto ramp = detail::ramp_of(options.ramp, "show_fe_vectors");
        if (!ramp) return ramp.error();
        m.ramp = *ramp;
        if (options.scale) {
            if (!(*options.scale > 0.0f))
                return detail::view_error("show_fe_vectors: scale " + std::to_string(*options.scale) +
                                          ": positive, or std::nullopt for the automatic one");
            m.scale = *options.scale;
        }
        if (options.range) {
            const std::array<float, 2>& r = *options.range;
            if (!(r[0] < r[1]))
                return detail::view_error("show_fe_vectors: range " + std::to_string(r[0]) + ".." + std::to_string(r[1]) +
                                          ": the smaller first, not equal");
            m.range[0] = r[0];
            m.range[1] = r[1];
        }
        auto c = detail::paint_for(state_.get(), "cadaclysm_view_show_fe_vectors", options.colour);
        if (!c) return c.error();
        if (c->given) {
            m.has_rgb = 1;
            m.rgb[0] = c->values[0];
            m.rgb[1] = c->values[1];
            m.rgb[2] = c->values[2];
        }
        std::array<float, 2> used{};
        Result<Item> item = add("cadaclysm_view_show_fe_vectors",
                                [&](detail::ViewState& s) { return s.t->show_fe_vectors(s.handle, &m, used.data()); }, {});
        if (!item) return item.error();
        return FeMesh(*item, used);
    }
    // 1.45 (OCCT's AIS_ColorScale): a colour scale over the window, `options.ramp`'s bar with
    // `range[0]` at its bottom and `range[1]` at its top (a FeMesh's range()), values beside it
    // and the title over it, white on a dark box hung `x`, `y` pixels inward from `anchor`. An
    // Overlay: moved and removed as one. The terminal and render view libraries refuse it.
    Result<Overlay> show_colour_scale(const std::array<float, 2>& range, Anchor anchor = Anchor::top_right, float x = 0.0f,
                                      float y = 0.0f, const ColourScaleOptions& options = {}) {
        auto ramp = detail::ramp_of(options.ramp, "show_colour_scale");
        if (!ramp) return ramp.error();
        std::optional<std::string> title;
        if (options.title) {
            Result<std::string> text = detail::text_of(*options.title);
            if (!text) return text.error();
            title = std::move(*text);
        }
        CadaclysmViewColourScale raw{};
        raw.size = sizeof raw;
        raw.ramp = *ramp;
        raw.range[0] = range[0];
        raw.range[1] = range[1];
        raw.anchor = static_cast<std::uint32_t>(anchor);
        raw.labels = options.labels;
        raw.offset[0] = x;
        raw.offset[1] = y;
        raw.bar[0] = options.bar[0];
        raw.bar[1] = options.bar[1];
        raw.text_height = options.text_size;
        raw.order = options.order;
        raw.title = title ? title->c_str() : nullptr;
        raw.bands = options.bands;
        Result<Item> item = add("cadaclysm_view_show_colour_scale",
                                [&](detail::ViewState& s) { return s.t->show_colour_scale(s.handle, &raw); }, {});
        if (!item) return item.error();
        return Overlay(*item, anchor);
    }
    // 1.45 (OCCT's AIS_ViewCube): a view cube over the window, a cube in the world's axes, each
    // face named, turning with the camera, `options.side` pixels square hung `x`, `y` pixels
    // inward from `anchor`. A pick over one of its faces answers the cube's id with `overlay`
    // true and `face` the face (a CubeFace; pass it to aim_cube_face); beside its faces a pick
    // goes through. An Overlay: moved and removed as one. The terminal and render view libraries
    // refuse it.
    Result<Overlay> show_view_cube(Anchor anchor = Anchor::top_right, float x = 0.0f, float y = 0.0f,
                                   const OrientationOptions& options = {}) {
        CadaclysmViewOrientation raw = orientation(anchor, x, y, options);
        Result<Item> item = add("cadaclysm_view_show_view_cube",
                                [&](detail::ViewState& s) { return s.t->show_view_cube(s.handle, &raw); }, {});
        if (!item) return item.error();
        return Overlay(*item, anchor);
    }
    // 1.45 (OCCT's AIS_Trihedron as a corner widget): the world's axes over the window, X red, Y
    // green, Z blue, turning with the camera, `options.side` pixels square hung `x`, `y` pixels
    // inward from `anchor`. A pick goes through it. An Overlay. The terminal and render view
    // libraries refuse it.
    Result<Overlay> show_trihedron(Anchor anchor = Anchor::bottom_left, float x = 0.0f, float y = 0.0f,
                                   const OrientationOptions& options = {}) {
        CadaclysmViewOrientation raw = orientation(anchor, x, y, options);
        Result<Item> item = add("cadaclysm_view_show_trihedron",
                                [&](detail::ViewState& s) { return s.t->show_trihedron(s.handle, &raw); }, {});
        if (!item) return item.error();
        return Overlay(*item, anchor);
    }
    // 1.45: viewport 0's camera turned to look square into view cube face `face`. A camera that
    // cannot be aimed (a fixed one) is the library's refusal.
    Result<void> aim_cube_face(CubeFace face) { return aim_cube_face(static_cast<std::uint32_t>(face)); }
    // As aim_cube_face(CubeFace) with the number a pick over the cube answered in `face`; a number
    // past the six is the library's refusal.
    Result<void> aim_cube_face(std::uint32_t face) {
        return ok("cadaclysm_view_aim_cube_face", [&](detail::ViewState& s) { return s.t->aim_cube_face(s.handle, face); });
    }
    // As aim_cube_face(CubeFace) with the face's name ("top", "front", ...); an unknown name is
    // refused before the library.
    Result<void> aim_cube_face(std::string_view name) {
        auto face = detail::cube_face_of(name);
        if (!face) return face.error();
        return aim_cube_face(*face);
    }

    // -- the camera
    Result<void> orbit(float dx, float dy) {
        return act("cadaclysm_view_orbit", [&](detail::ViewState& s) { s.t->orbit(s.handle, dx, dy); });
    }
    Result<void> pan(float dx, float dy) {
        return act("cadaclysm_view_pan", [&](detail::ViewState& s) { s.t->pan(s.handle, dx, dy); });
    }
    Result<void> zoom(float steps) {
        return act("cadaclysm_view_zoom", [&](detail::ViewState& s) { s.t->zoom(s.handle, steps); });
    }
    Result<void> look(float dx, float dy) {
        return act("cadaclysm_view_look", [&](detail::ViewState& s) { s.t->look(s.handle, dx, dy); });
    }
    Result<void> dolly(float ratio) {
        return act("cadaclysm_view_dolly", [&](detail::ViewState& s) { s.t->dolly(s.handle, ratio); });
    }
    // "top", "front", "right" or "iso".
    Result<void> standard(std::string_view name) {
        std::uint32_t which = name == "top"     ? CADACLYSM_VIEW_STANDARD_TOP
                              : name == "front" ? CADACLYSM_VIEW_STANDARD_FRONT
                              : name == "right" ? CADACLYSM_VIEW_STANDARD_RIGHT
                              : name == "iso"   ? CADACLYSM_VIEW_STANDARD_ISO
                                                : 99u;
        if (which == 99u)
            return detail::view_error("standard view '" + std::string(name) + "': one of top, front, right, iso");
        return ok("cadaclysm_view_standard", [&](detail::ViewState& s) { return s.t->standard(s.handle, which); });
    }
    // Fit the camera to everything shown.
    Result<void> frame() {
        return ok("cadaclysm_view_frame", [&](detail::ViewState& s) { return s.t->frame(s.handle, 0); });
    }
    // Whether a double click frames what it hit (off by default: it is a pick answered with
    // `clicks` 2 and the camera stays). Applies where the view takes the pick itself (its own
    // window, pump, run).
    Result<void> set_double_click_frames(bool on) {
        return act("cadaclysm_view_set_double_click_frames",
                   [&](detail::ViewState& s) { s.t->set_double_click_frames(s.handle, on); });
    }
    // Moves the orbit point to `point` (as a pick's point): the eye keeps its direction and
    // distance from it, so the camera moves sideways and does not turn. Leaves fly mode. A
    // point not finite, or one while viewports are set, is the library's refusal.
    Result<void> focus(const std::array<float, 3>& point) {
        return ok("cadaclysm_view_focus", [&](detail::ViewState& s) { return s.t->focus(s.handle, point.data()); });
    }
    // Puts viewport `viewport`'s camera at `eye` looking at `target` (view ABI 1.40), keeping its
    // kind and projection: an orbit camera orbits `target` at the eye's distance, a fly camera
    // stands at `eye`, an ortho camera turns square to the view, centred on `target`, `up` its
    // screen up (std::nullopt: +Y for a look along Z, else +Z; read only by an ortho camera).
    // The library refuses a value not finite, `eye` on `target`, a fixed camera and no such
    // viewport; the render view library refuses it.
    Result<void> set_camera(const std::array<double, 3>& eye, const std::array<double, 3>& target,
                            const std::optional<std::array<float, 3>>& up = std::nullopt, std::uint32_t viewport = 0) {
        return ok("cadaclysm_view_look_at", [&](detail::ViewState& s) {
            return s.t->look_at(s.handle, viewport, eye.data(), target.data(), up ? up->data() : nullptr);
        });
    }
    // Viewport `viewport`'s camera in set_camera's words (1.40): its eye, what it looks at and
    // its screen up. A viewport past the last is the library's refusal.
    Result<CameraLook> camera(std::uint32_t viewport = 0) {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_looking_at")) return *no;
        CameraLook look;
        if (!state_->t->looking_at(state_->handle, viewport, look.eye.data(), look.target.data(), look.up.data()))
            return detail::library_error(*state_);
        return look;
    }
    // 1.44: where world `point` is on viewport `viewport`: its pixel {x, y} in physical pixels from
    // the viewport's top left, y down -- the pixel a pick there reads at the point -- as the next
    // frame draws it. Not clipped to the viewport; std::nullopt behind the eye. A viewport past
    // the last or a point not finite is the library's refusal.
    Result<std::optional<std::array<double, 2>>> project(const std::array<double, 3>& point, std::uint32_t viewport = 0) {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_project_in")) return *no;
        std::array<double, 2> pixel{};
        if (!state_->t->project_in(state_->handle, viewport, point.data(), pixel.data()))
            return detail::library_error(*state_);
        if (std::isnan(pixel[0]) || std::isnan(pixel[1])) return std::optional<std::array<double, 2>>{};
        return std::optional<std::array<double, 2>>{pixel};
    }
    // How a left drag moves the camera (see Navigation).
    Result<Navigation> navigation() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_navigation")) return *no;
        return state_->t->navigation(state_->handle) == CADACLYSM_VIEW_NAVIGATION_FLY ? Navigation::fly
                                                                                      : Navigation::orbit;
    }
    Result<void> set_orthographic(bool on) {
        return act("cadaclysm_view_set_orthographic", [&](detail::ViewState& s) { s.t->set_orthographic(s.handle, on); });
    }
    // Panes of their own cameras; empty: the one camera again.
    Result<void> set_viewports(const std::vector<Viewport>& list) {
        auto n = detail::count_of(list.size(), "viewports");
        if (!n) return n.error();
        std::vector<CadaclysmViewViewport> raw(list.size());
        for (std::size_t i = 0; i < list.size(); ++i) {
            raw[i] = CadaclysmViewViewport{};
            raw[i].size = sizeof raw[i];
            for (std::size_t k = 0; k < 4; ++k) raw[i].rect[k] = list[i].rect[k];
            for (std::size_t k = 0; k < 16; ++k) {
                raw[i].view[k] = list[i].view[k];
                raw[i].projection[k] = list[i].projection[k];
            }
            for (std::size_t k = 0; k < 3; ++k) raw[i].eye[k] = list[i].eye[k];
            raw[i].grid = list[i].grid;
            raw[i].layer_mask = list[i].layer_mask;
        }
        return ok("cadaclysm_view_set_viewports", [&](detail::ViewState& s) {
            return s.t->set_viewports(s.handle, raw.empty() ? nullptr : raw.data(), *n);
        });
    }
    // The view-wide colours of the hover, selected and first point states; std::nullopt puts
    // that state's default back. Each is three numbers or text (see Colour). A colour not
    // finite is the library's refusal.
    Result<void> set_point_state_colours(const std::optional<Colour>& hover = std::nullopt,
                                         const std::optional<Colour>& selected = std::nullopt,
                                         const std::optional<Colour>& first = std::nullopt) {
        const char* call = "cadaclysm_view_set_point_state_colours";
        Result<detail::Paint> h = detail::paint_for(state_.get(), call, hover);
        if (!h) return h.error();
        Result<detail::Paint> sel = detail::paint_for(state_.get(), call, selected);
        if (!sel) return sel.error();
        Result<detail::Paint> f = detail::paint_for(state_.get(), call, first);
        if (!f) return f.error();
        return act(call, [&](detail::ViewState& s) { s.t->set_point_state_colours(s.handle, h->data(), sel->data(), f->data()); });
    }
    // A caption in the corner of a viewport, picked as `viewport_label`; std::nullopt `text`
    // clears it, std::nullopt `colour` draws it in the default (white); a colour is three
    // numbers or text (see Colour). Text holding a NUL is refused (the C string would end there).
    Result<void> set_viewport_label(std::uint32_t viewport, const std::optional<std::string>& text,
                                    const std::optional<Colour>& colour = std::nullopt) {
        if (text && text->find('\0') != std::string::npos)
            return detail::view_error("viewport label " + detail::quoted(*text) +
                                      ": a NUL character cannot be shown (the C string ends there)");
        const char* call = "cadaclysm_view_set_viewport_label";
        Result<detail::Paint> c = detail::paint_for(state_.get(), call, colour);
        if (!c) return c.error();
        return ok(call, [&](detail::ViewState& s) {
            return s.t->set_viewport_label(s.handle, viewport, text ? text->c_str() : nullptr, c->data());
        });
    }
    // A border round a viewport in `colour` (three numbers or text, see Colour); std::nullopt
    // takes it away.
    Result<void> set_viewport_border(std::uint32_t viewport, const std::optional<Colour>& colour) {
        const char* call = "cadaclysm_view_set_viewport_border";
        Result<detail::Paint> c = detail::paint_for(state_.get(), call, colour);
        if (!c) return c.error();
        return ok(call, [&](detail::ViewState& s) { return s.t->set_viewport_border(s.handle, viewport, c->data()); });
    }
    // Exact surfaces (false) or triangles (true).
    Result<void> set_surfaces(bool triangles) {
        return ok("cadaclysm_view_set_surfaces",
                  [&](detail::ViewState& s) { return s.t->set_surfaces(s.handle, triangles ? 1u : 0u); });
    }
    // CADACLYSM_VIEW_LAYER_*.
    Result<void> set_layer(std::uint32_t which, bool on) {
        return ok("cadaclysm_view_set_layer", [&](detail::ViewState& s) { return s.t->set_layer(s.handle, which, on); });
    }
    // User layer `set_layer`, 0..31, on or off in every viewport (all start on); see
    // Item::user_layer. A layer past 31 is refused.
    Result<void> set_user_layer(std::uint32_t layer, bool on) {
        return ok("cadaclysm_view_set_user_layer", [&](detail::ViewState& s) { return s.t->set_user_layer(s.handle, layer, on); });
    }
    // The clear colour: three numbers or text (see Colour).
    Result<void> set_background(const Colour& rgb) {
        auto c = detail::paint_for(state_.get(), "cadaclysm_view_set_background", rgb);
        if (!c) return c.error();
        return act("cadaclysm_view_set_background", [&](detail::ViewState& s) { s.t->set_background(s.handle, c->data()); });
    }
    // How plain parts are lit, as Python's View.lighting: "headlight" (the default) -- whatever
    // faces the camera is bright -- or "studio", a key light fixed above the scene with an
    // ambient and a camera fill. Another name is refused before the library is called.
    Result<void> set_lighting(const std::string& name) {
        if (name != "headlight" && name != "studio")
            return detail::view_error("lighting '" + name + "': 'headlight' or 'studio'");
        std::uint32_t which = name == "studio" ? CADACLYSM_VIEW_LIGHTING_STUDIO : CADACLYSM_VIEW_LIGHTING_HEADLIGHT;
        return ok("cadaclysm_view_set_lighting", [&](detail::ViewState& s) { return s.t->set_lighting(s.handle, which); });
    }
    // The lighting in use: "headlight" or "studio".
    Result<std::string> lighting() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_lighting")) return *no;
        return std::string(state_->t->lighting(state_->handle) == CADACLYSM_VIEW_LIGHTING_STUDIO ? "studio" : "headlight");
    }
    // Whether a part whose material has a base-colour texture (a glTF's, Node::material) is
    // drawn with it, as Python's View.textures: on (the default), or off, every part drawn in
    // its colour. The terminal and render-view libraries take it and draw colours either way.
    Result<void> set_textures(bool on) {
        return ok("cadaclysm_view_set_textures", [&](detail::ViewState& s) { return s.t->set_textures(s.handle, on); });
    }
    // Whether textures are drawn (see set_textures).
    Result<bool> textures() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_textures")) return *no;
        return state_->t->textures(state_->handle);
    }
    // 1.41: how many frames a resting view and an image average, at most 256: translucency (a
    // hashed alpha test) converges to the exact blend and the edges are anti-aliased. 0, the
    // default: 16 where something is translucent, one where nothing is. The terminal and render
    // view libraries refuse it.
    Result<void> set_samples(std::uint32_t samples) {
        return ok("cadaclysm_view_set_samples", [&](detail::ViewState& s) { return s.t->set_samples(s.handle, samples); });
    }
    // The frames set_samples set (0: automatic).
    Result<std::uint32_t> samples() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_samples")) return *no;
        return state_->t->samples(state_->handle);
    }
    // The colour every edge (curve, isocurve) draws in: `rgb` (see Colour), or with
    // `from_part` each part's own colour (a body's edges brightened). An item's
    // set_edge_colour draws over it.
    Result<void> set_edge_colour(const Colour& rgb, bool from_part = false) { return set_line_colour(CADACLYSM_VIEW_LAYER_EDGES, rgb, from_part); }
    Result<void> set_curve_colour(const Colour& rgb, bool from_part = false) { return set_line_colour(CADACLYSM_VIEW_LAYER_CURVES, rgb, from_part); }
    Result<void> set_isocurve_colour(const Colour& rgb, bool from_part = false) { return set_line_colour(CADACLYSM_VIEW_LAYER_ISOCURVES, rgb, from_part); }
    // The colour in use.
    Result<LineColour> edge_colour() { return line_colour(CADACLYSM_VIEW_LAYER_EDGES); }
    Result<LineColour> curve_colour() { return line_colour(CADACLYSM_VIEW_LAYER_CURVES); }
    Result<LineColour> isocurve_colour() { return line_colour(CADACLYSM_VIEW_LAYER_ISOCURVES); }
    // The view-wide occluded style (see OccludedStyle); "solid" and "off" items never use it.
    Result<void> set_occluded_style(const OccludedStyle& style) {
        CadaclysmViewOccludedStyle raw{};
        raw.size = sizeof raw;
        raw.dash = style.dash;
        raw.gap = style.gap;
        raw.dim = style.dim;
        raw.has_colour = style.colour.has_value() ? 1u : 0u;
        if (style.colour) {
            raw.colour[0] = (*style.colour)[0];
            raw.colour[1] = (*style.colour)[1];
            raw.colour[2] = (*style.colour)[2];
        }
        return ok("cadaclysm_view_set_occluded_style",
                  [&](detail::ViewState& s) { return s.t->set_occluded_style(s.handle, &raw); });
    }
    // The style in use, defaults filled in.
    Result<OccludedStyle> occluded_style() {
        CadaclysmViewOccludedStyle raw{};
        raw.size = sizeof raw;
        Result<void> got = ok("cadaclysm_view_occluded_style",
                              [&](detail::ViewState& s) { return s.t->occluded_style(s.handle, &raw); });
        if (!got) return got.error();
        OccludedStyle style;
        style.dash = raw.dash;
        style.gap = raw.gap;
        style.dim = raw.dim;
        if (raw.has_colour) style.colour = std::array<float, 3>{raw.colour[0], raw.colour[1], raw.colour[2]};
        return style;
    }
    // Clip-plane slot `slot` (0..5, view ABI 1.31; see ClipPlane): what lies on the side
    // `normal` points to is hidden, in every viewport; a point is drawn only where every set
    // plane keeps it. `cap` fills the cut of every body, `hatch` (needs a cap) lines it. Clips the
    // surfaces, edges, curves, lines, points, glyphs, picks and snaps; not the grid, text,
    // images, overlays or the machining stock. The library refuses a slot past the last, a zero
    // or not finite normal, a colour outside 0..1, a hatch without a cap, a negative spacing and
    // a hatch or outline width above 100 points in its own words; the terminal library draws no
    // clip planes and refuses every plane. 1.32: `outline` draws the cut as a line
    // `outline_width` points wide (0: 1). 1.40: the cap's opacity is `cap_alpha` where given,
    // else the cap's fourth number ({r, g, b, a}; text or three numbers: 1); below 1 the cap is
    // screen-door translucent (0 reads as 1; outside 0..1 is the library's refusal).
    Result<void> set_clip_plane(std::uint32_t slot, const std::array<double, 3>& point, const std::array<double, 3>& normal,
                                const std::optional<Colour>& cap = std::nullopt,
                                const std::optional<Colour>& hatch = std::nullopt, float hatch_angle = 0.785398163f /* 45 degrees */,
                                float hatch_spacing = 0.0f, float hatch_width = 1.0f,
                                const std::optional<Colour>& outline = std::nullopt, float outline_width = 1.0f,
                                std::optional<float> cap_alpha = std::nullopt) {
        const char* call = "cadaclysm_view_set_clip_plane";
        Result<CadaclysmViewClipPlane> raw = detail::clip_raw(state_.get(), call, point, normal, cap, hatch, hatch_angle,
                                                              hatch_spacing, hatch_width, outline, outline_width, cap_alpha);
        if (!raw) return raw.error();
        return ok(call, [&](detail::ViewState& s) { return s.t->set_clip_plane(s.handle, slot, &*raw); });
    }
    // The same from a ClipPlane (as clip_plane answers one).
    Result<void> set_clip_plane(std::uint32_t slot, const ClipPlane& plane) {
        std::optional<Colour> cap;
        std::optional<Colour> hatch;
        std::optional<Colour> outline;
        if (plane.cap) cap = Colour(*plane.cap);
        if (plane.hatch) hatch = Colour(*plane.hatch);
        if (plane.outline) outline = Colour(*plane.outline);
        return set_clip_plane(slot, plane.point, plane.normal, cap, hatch, plane.hatch_angle, plane.hatch_spacing,
                              plane.hatch_width, outline, plane.outline_width, plane.cap_alpha);
    }
    // Empties clip-plane slot `slot` (1.31); an empty slot stays so. Every library takes it.
    Result<void> clear_clip_plane(std::uint32_t slot) {
        return ok("cadaclysm_view_set_clip_plane",
                  [&](detail::ViewState& s) { return s.t->set_clip_plane(s.handle, slot, nullptr); });
    }
    // Clip-plane slot `slot` (1.31) as set, the normal of unit length; std::nullopt for an
    // empty slot (always, on the terminal library). A slot past the last is the library's refusal.
    Result<std::optional<ClipPlane>> clip_plane(std::uint32_t slot) {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_clip_plane")) return *no;
        CadaclysmViewClipPlane raw{};
        raw.size = sizeof raw;
        if (!state_->t->clip_plane(state_->handle, slot, &raw)) {
            if (detail::said_ending(*state_, "is empty")) return std::optional<ClipPlane>();
            return detail::library_error(*state_);
        }
        return std::optional<ClipPlane>(detail::clip_of(raw));
    }
    // How the view-wide planes combine (1.32; see ClipMode): intersection (the default) or
    // cutaway. ClipMode::inherit is a viewport's: the library refuses it here. The terminal
    // library takes intersection and refuses cutaway.
    Result<void> set_clip_mode(ClipMode mode) {
        return ok("cadaclysm_view_set_clip_mode", [&](detail::ViewState& s) {
            return s.t->set_clip_mode(s.handle, static_cast<std::uint32_t>(mode));
        });
    }
    // The view-wide planes' mode (1.32).
    Result<ClipMode> clip_mode() {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_clip_mode")) return *no;
        return static_cast<ClipMode>(state_->t->clip_mode(state_->handle));
    }
    // Slot `slot` of viewport `viewport`'s own clip set (1.32), as set_clip_plane sets the
    // view-wide one, in that viewport only: the first gives the viewport a set of its own (every
    // other slot empty, mode intersection), which it draws, picks and snaps with instead of the
    // view-wide set. With no viewports set, viewport 0 is the window. A viewport past the last
    // (or past CADACLYSM_VIEW_CLIP_VIEWPORTS - 1) is the library's refusal, as is what
    // set_clip_plane refuses.
    Result<void> set_viewport_clip_plane(std::uint32_t viewport, std::uint32_t slot, const std::array<double, 3>& point,
                                         const std::array<double, 3>& normal,
                                         const std::optional<Colour>& cap = std::nullopt,
                                         const std::optional<Colour>& hatch = std::nullopt, float hatch_angle = 0.785398163f /* 45 degrees */,
                                         float hatch_spacing = 0.0f, float hatch_width = 1.0f,
                                         const std::optional<Colour>& outline = std::nullopt,
                                         float outline_width = 1.0f, std::optional<float> cap_alpha = std::nullopt) {
        const char* call = "cadaclysm_view_set_viewport_clip_plane";
        Result<CadaclysmViewClipPlane> raw = detail::clip_raw(state_.get(), call, point, normal, cap, hatch, hatch_angle,
                                                              hatch_spacing, hatch_width, outline, outline_width, cap_alpha);
        if (!raw) return raw.error();
        return ok(call, [&](detail::ViewState& s) {
            return s.t->set_viewport_clip_plane(s.handle, viewport, slot, &*raw);
        });
    }
    // The same from a ClipPlane.
    Result<void> set_viewport_clip_plane(std::uint32_t viewport, std::uint32_t slot, const ClipPlane& plane) {
        std::optional<Colour> cap;
        std::optional<Colour> hatch;
        std::optional<Colour> outline;
        if (plane.cap) cap = Colour(*plane.cap);
        if (plane.hatch) hatch = Colour(*plane.hatch);
        if (plane.outline) outline = Colour(*plane.outline);
        return set_viewport_clip_plane(viewport, slot, plane.point, plane.normal, cap, hatch, plane.hatch_angle,
                                       plane.hatch_spacing, plane.hatch_width, outline, plane.outline_width,
                                       plane.cap_alpha);
    }
    // Empties slot `slot` of viewport `viewport`'s own set (1.32); the set stays the viewport's
    // (set_viewport_clip_mode(viewport, ClipMode::inherit) drops it).
    Result<void> clear_viewport_clip_plane(std::uint32_t viewport, std::uint32_t slot) {
        return ok("cadaclysm_view_set_viewport_clip_plane", [&](detail::ViewState& s) {
            return s.t->set_viewport_clip_plane(s.handle, viewport, slot, nullptr);
        });
    }
    // Slot `slot` of viewport `viewport`'s own set (1.32), as clip_plane answers the view-wide
    // one; std::nullopt for an empty slot or a viewport with no set of its own (it draws with
    // the view-wide planes: read those). A slot past the last, or a viewport past the last, is
    // the library's refusal.
    Result<std::optional<ClipPlane>> viewport_clip_plane(std::uint32_t viewport, std::uint32_t slot) {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_viewport_clip_plane")) return *no;
        CadaclysmViewClipPlane raw{};
        raw.size = sizeof raw;
        if (!state_->t->viewport_clip_plane(state_->handle, viewport, slot, &raw)) {
            if (detail::said_ending(*state_, "is empty") || detail::said_ending(*state_, "of its own"))
                return std::optional<ClipPlane>();
            return detail::library_error(*state_);
        }
        return std::optional<ClipPlane>(detail::clip_of(raw));
    }
    // Viewport `viewport`'s clip mode (1.32): intersection or cutaway sets its own set's mode,
    // giving it a set of its own if it had none (with no planes: that viewport is then not
    // clipped while the others are); ClipMode::inherit drops its set, back to the view-wide one.
    Result<void> set_viewport_clip_mode(std::uint32_t viewport, ClipMode mode) {
        return ok("cadaclysm_view_set_viewport_clip_mode", [&](detail::ViewState& s) {
            return s.t->set_viewport_clip_mode(s.handle, viewport, static_cast<std::uint32_t>(mode));
        });
    }
    // Viewport `viewport`'s clip mode (1.32): its own set's, or ClipMode::inherit where it has
    // none (and for a viewport past the last).
    Result<ClipMode> viewport_clip_mode(std::uint32_t viewport) {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_viewport_clip_mode")) return *no;
        return static_cast<ClipMode>(state_->t->viewport_clip_mode(state_->handle, viewport));
    }
    // The timeline of machining jobs and animations. play: at `speed` times real time, stopping at its end
    // unless set_loop() is on (play at the end starts again from 0).
    Result<void> play(double speed = 1.0) {
        if (!std::isfinite(speed)) return detail::view_error("play speed: a finite number");
        return ok("cadaclysm_view_timeline_play", [&](detail::ViewState& s) { return s.t->timeline_play(s.handle, speed); });
    }
    Result<void> pause() {
        return ok("cadaclysm_view_timeline_pause", [&](detail::ViewState& s) { return s.t->timeline_pause(s.handle); });
    }
    // Sets the clock, clamped to [0, duration].
    Result<void> seek(double seconds) {
        if (!std::isfinite(seconds)) return detail::view_error("seek seconds: a finite number");
        return ok("cadaclysm_view_timeline_seek",
                  [&](detail::ViewState& s) { return s.t->timeline_seek(s.handle, seconds); });
    }
    Result<void> set_loop(bool on = true) {
        return ok("cadaclysm_view_timeline_set_loop",
                  [&](detail::ViewState& s) { return s.t->timeline_set_loop(s.handle, on); });
    }
    Result<double> time() {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_timeline_time")) return *no;
        return state_->t->timeline_time(state_->handle);
    }
    Result<double> duration() {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_timeline_duration")) return *no;
        return state_->t->timeline_duration(state_->handle);
    }
    Result<bool> playing() {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_timeline_playing")) return *no;
        return static_cast<bool>(state_->t->timeline_playing(state_->handle));
    }
    // One line per track at the clock's time, e.g. "move 370 of 638 - T1 flat 6 mm"; none when
    // nothing is on the timeline.
    Result<std::vector<std::string>> status() {
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_timeline_status")) return *no;
        std::size_t n = state_->t->timeline_status(state_->handle, nullptr, 0);
        std::vector<std::string> lines;
        while (n > 0) {
            std::vector<char> buffer(n + 1, '\0');
            std::size_t got = state_->t->timeline_status(state_->handle, buffer.data(), buffer.size());
            if (got < buffer.size()) {  // else the line grew between the two calls: ask again with room for it
                if (got == 0) return lines;  // the line emptied between the two calls
                std::string text(buffer.data(), got);
                std::size_t from = 0;
                for (;;) {
                    std::size_t at = text.find('\n', from);
                    lines.push_back(text.substr(from, at == std::string::npos ? std::string::npos : at - from));
                    if (at == std::string::npos) break;
                    from = at + 1;
                }
                return lines;
            }
            n = got;
        }
        return lines;
    }
    // Plays a kernel Animation on the timeline (view ABI 1.27), Python's play_animation: each
    // binding drives a shown item, or a node of it, by one of the animation's targets --
    // placement, visibility, colour and ghosting, as the animation's tracks say. The view plays
    // its own copy: the animation may be changed or closed after (a closed one reaches the
    // library as NULL, "play_animation: the animation is null"). The track's id, for
    // remove_track; the clock is play, seek and pause's. Refused with the library's reason (an
    // unknown item or node, a target bound twice, a node scaled, no kernel loaded, a library
    // with no timeline); a target holding a NUL before the library is called.
    Result<std::uint32_t> play_animation(const blacksmith::Animation& animation,
                                         const std::vector<AnimationBinding>& bindings) {
        Result<std::uint32_t> count = detail::count_of(bindings.size(), "play_animation bindings");
        if (!count) return count.error();
        Result<std::vector<CadaclysmViewAnimationBinding>> raw = detail::bindings_of(bindings);
        if (!raw) return raw.error();
        if (std::optional<Error> no = detail::refusal(state_.get(), "cadaclysm_view_play_animation")) return *no;
        std::uint32_t track = state_->t->play_animation(state_->handle, animation.handle(),
                                                        raw->empty() ? nullptr : raw->data(), *count);
        if (!track) return detail::library_error(*state_);
        return track;
    }
    // Takes animation track `track` (play_animation's id) off the timeline, putting back what
    // it drove as it was when it began to play; refused for no such track.
    Result<void> remove_track(std::uint32_t track) {
        return ok("cadaclysm_view_timeline_remove",
                  [&](detail::ViewState& s) { return s.t->timeline_remove(s.handle, track); });
    }
    // Levels of detail, as Python's View.lod: parts of `min_triangles` or more (0: the
    // library's default, 2,048) get coarser levels, and a moving frame draws as `motion`
    // says -- "detailed" or "smooth" (see wake_ms); std::nullopt turns them off (the default).
    Result<void> set_lod(std::optional<std::string> motion = std::string("detailed"), std::uint32_t min_triangles = 0) {
        if (!motion) return ok("cadaclysm_view_set_lod", [&](detail::ViewState& s) { return s.t->set_lod(s.handle, nullptr); });
        if (*motion != "detailed" && *motion != "smooth")
            return detail::view_error("motion '" + *motion + "': one of detailed, smooth or none");
        CadaclysmViewLod raw{};
        raw.size = sizeof raw;
        raw.min_triangles = min_triangles;
        raw.motion = *motion == "smooth" ? CADACLYSM_VIEW_LOD_SMOOTH : CADACLYSM_VIEW_LOD_DETAILED;
        return ok("cadaclysm_view_set_lod", [&](detail::ViewState& s) { return s.t->set_lod(s.handle, &raw); });
    }
    // Milliseconds until needs_draw() turns true by itself (a resting frame refining the
    // picture); 0 when one is owed now, std::nullopt when none is coming.
    Result<std::optional<std::uint32_t>> wake_ms() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_wake_ms")) return *no;
        std::uint32_t ms = state_->t->wake_ms(state_->handle);
        if (ms == 0xFFFFFFFFu) return std::optional<std::uint32_t>();
        return std::optional<std::uint32_t>(ms);
    }

    // -- the rest
    // What is under (x, y) of `viewport`; item 0 for nothing. Python's pick: a view never
    // drawn is drawn first; the library's own error, or "pick: the answer never landed (...)".
    Result<ViewPick> pick(std::uint32_t x, std::uint32_t y, std::uint32_t viewport = 0) {
        const char* call = state_ && state_->drawn ? "cadaclysm_view_request_pick_in" : "cadaclysm_view_draw";
        if (auto no = detail::refusal(state_.get(), call)) return *no;
        CadaclysmViewPick raw = detail::no_raw_pick();
        std::vector<char> err(CVL_ERROR, 0);
        if (!cvl_pick(state_->t, state_->handle, &state_->drawn, viewport, x, y, &raw, err.data(), err.size()))
            return detail::view_error(err.data());
        return detail::pick_of(raw);
    }
    // The newest pick answer that has landed, without asking or waiting -- Python's
    // last_pick: a click or tap in the view's own window (pump lands them as it draws), a
    // double click's (`clicks` 2), or one an input() asked for, landed by the draws after it.
    // std::nullopt while none has; a ViewPick with item 0 for a click on nothing. Each answer
    // is read once, and a newer one replaces one not read yet. A failure other than "no answer
    // yet" is the library's own message.
    Result<std::optional<ViewPick>> last_pick() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_pick_result")) return *no;
        CadaclysmViewPick raw = detail::no_raw_pick();
        if (state_->t->pick_result(state_->handle, &raw)) return std::optional<ViewPick>(detail::pick_of(raw));
        const char* said = state_->t->last_error();
        const std::string waiting = said ? said : "";
        const std::string none = "no pick result";
        if (!waiting.empty() &&
            (waiting.size() < none.size() || waiting.compare(waiting.size() - none.size(), none.size(), none) != 0))
            return detail::view_error(waiting);
        return std::optional<ViewPick>();
    }
    // What a snap may land on, as Python's set_snap: {"default"} (the default: the first eight
    // and "point"), {"all"}, kind names ("vertex", "midpoint", "centre" -- a circular edge's --
    // "quadrant", "edge", "face", "grid", "plane"; 1.30's "end", "intersection", "point" and
    // "alignment"), or std::nullopt to switch snapping off, as a view starts. `aperture_px` is how far
    // from the cursor a point kind may lie (0: the library's default, 10 points); `marker`
    // whether the view draws the marker at the snap. Once on, a mouse hovering over a view in
    // its own window snaps, and so does a click (last_snap reads them); snap() asks one at any
    // pixel. Where kinds compete, a corner beats the face it sits on.
    Result<void> set_snap(const std::optional<std::vector<std::string>>& kinds = std::vector<std::string>{"default"},
                          float aperture_px = 0.0f, bool marker = true) {
        std::uint32_t bits = 0;
        if (kinds) {
            for (const std::string& name : *kinds) {
                if (name == "all") {
                    bits |= CADACLYSM_VIEW_SNAP_ALL;
                    continue;
                }
                if (name == "default") {
                    bits |= CADACLYSM_VIEW_SNAP_DEFAULT;
                    continue;
                }
                std::uint32_t bit = 0;
                for (const detail::SnapKindName& k : detail::snap_kinds)
                    if (name == k.name) bit = k.bit;
                if (!bit)
                    return detail::view_error("snap kind '" + name +
                                              "': one of vertex, midpoint, centre, quadrant, edge, face, grid, plane, "
                                              "end, intersection, point, alignment");
                bits |= bit;
            }
        }
        CadaclysmViewSnapSettings raw{};
        raw.size = sizeof raw;
        raw.kinds = bits;
        raw.aperture_px = aperture_px;
        raw.marker = marker ? 1u : 0u;
        return ok("cadaclysm_view_set_snap", [&](detail::ViewState& s) { return s.t->set_snap(s.handle, &raw); });
    }
    // The snap under (x, y) of `viewport` (see ViewSnap); kind "" where nothing in the kinds
    // set_snap chose lies there -- always, while snapping is off. Python's snap: a view never
    // drawn is drawn first, then frames until the answer lands; the library's own error, or
    // "snap: the answer never landed (...)".
    Result<ViewSnap> snap(std::uint32_t x, std::uint32_t y, std::uint32_t viewport = 0) {
        const char* call = state_ && state_->drawn ? "cadaclysm_view_request_snap_in" : "cadaclysm_view_draw";
        if (auto no = detail::refusal(state_.get(), call)) return *no;
        CadaclysmViewSnap raw;
        std::vector<char> err(CVL_ERROR, 0);
        if (!cvl_snap(state_->t, state_->handle, &state_->drawn, viewport, x, y, &raw, err.data(), err.size()))
            return detail::view_error(err.data());
        return detail::snap_of(raw);
    }
    // The newest snap answer that has landed, without asking or waiting -- Python's last_snap:
    // a hover or click in the view's own window (pump lands them as it draws), or one an
    // input() asked for. std::nullopt while none has; a ViewSnap of kind "" for one that found
    // nothing. Each answer is read once; a hover's never replaces a click's not read yet. A
    // failure other than "no answer yet" is the library's own message.
    Result<std::optional<ViewSnap>> last_snap() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_snap_result")) return *no;
        CadaclysmViewSnap raw{};
        raw.size = sizeof raw;
        if (state_->t->snap_result(state_->handle, &raw)) return std::optional<ViewSnap>(detail::snap_of(raw));
        const char* said = state_->t->last_error();
        const std::string waiting = said ? said : "";
        const std::string none = "no snap result";
        if (!waiting.empty() &&
            (waiting.size() < none.size() || waiting.compare(waiting.size() - none.size(), none.size(), none) != 0))
            return detail::view_error(waiting);
        return std::optional<ViewSnap>();
    }
    // Hides the snap marker and drops any snap asked or answered and not yet read.
    Result<void> clear_snap() {
        return act("cadaclysm_view_clear_snap", [&](detail::ViewState& s) { s.t->clear_snap(s.handle); });
    }
    // The plane "grid" and "plane" snaps land on, in place of the ground grid: through
    // `origin`, its grid lines along `x_axis` and across it, `step` apart (0: the ground grid's
    // spacing). The axes need not be unit length, but must not be parallel. std::nullopt as
    // `origin` puts the ground grid back.
    Result<void> set_work_plane(const std::optional<std::array<double, 3>>& origin,
                                const std::array<double, 3>& x_axis = {1.0, 0.0, 0.0},
                                const std::array<double, 3>& normal = {0.0, 0.0, 1.0}, double step = 0.0) {
        if (!origin)
            return ok("cadaclysm_view_clear_work_plane",
                      [&](detail::ViewState& s) { return s.t->clear_work_plane(s.handle); });
        return ok("cadaclysm_view_set_work_plane", [&](detail::ViewState& s) {
            return s.t->set_work_plane(s.handle, origin->data(), x_axis.data(), normal.data(), step);
        });
    }
    // How many items are shown (1.37): every one a show call returned and remove has not taken,
    // overlays included. What show_pmi draws is its scene's, not counted. Python's item_count.
    Result<std::uint32_t> item_count() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_item_count")) return *no;
        std::uint32_t n = state_->t->item_count(state_->handle);
        if (!n && said(*state_)) return detail::library_error(*state_);
        return n;
    }
    // The items shown (1.37), in drawing order -- the scene's items in show order, then the
    // overlays -- each as an Item for its id (an overlay comes back as a plain Item: remove, the
    // colour and the visibility calls take it as they take an Overlay). Read as a count then a
    // list, and read again if the count grew in between. Python's items.
    Result<std::vector<Item>> items() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_items")) return *no;
        for (;;) {
            std::uint32_t n = state_->t->item_count(state_->handle);
            if (!n && said(*state_)) return detail::library_error(*state_);
            std::vector<std::uint32_t> ids(n);
            std::uint32_t total = state_->t->items(state_->handle, ids.data(), n);
            if (!total && said(*state_)) return detail::library_error(*state_);
            if (total > n) continue;  // it grew between the two calls
            std::vector<Item> out;
            out.reserve(total);
            for (std::uint32_t k = 0; k < total; ++k) out.push_back(Item(state_, ids[k]));
            return out;
        }
    }
    // Takes every item away in one call (1.44), overlays too: a fresh start -- the next item
    // shown is framed as a new view's first. Camera, style, lighting and viewports stay.
    Result<void> clear() {
        Result<void> done = ok("cadaclysm_view_clear", [&](detail::ViewState& s) { return s.t->clear(s.handle); });
        if (done) state_->forget_all();
        return done;
    }
    // The ground grid's layout (1.37), as the web View's setGrid: `axes` marks the two lines
    // through the world origin; `step` is a fixed step between lines in model units (std::nullopt:
    // the 1/2/5 step sized to the model); `extent` a fixed half-width, with which the grid is the
    // world's -- centred on the origin, on the world's floor, never moved by editing or animating
    // the model (std::nullopt: centred on the model); `fit` how an automatic grid keeps up with
    // the model, "steady" (the default: a part an animation turns leaves the grid as it was),
    // "follow" (laid again every frame) or "hold" (laid once, kept). All four are set at once and
    // the grid is laid anew. Another fit name is refused before the library is called; the library
    // refuses a step or extent that is negative, not finite or past a float in its own words.
    // The render view library refuses a grid style.
    Result<void> set_grid(bool axes = false, const std::optional<double>& step = std::nullopt,
                          const std::optional<double>& extent = std::nullopt, const std::string& fit = "steady") {
        std::uint32_t how = CADACLYSM_VIEW_GRID_FIT_STEADY;
        if (fit == "follow") how = CADACLYSM_VIEW_GRID_FIT_FOLLOW;
        else if (fit == "hold") how = CADACLYSM_VIEW_GRID_FIT_HOLD;
        else if (fit != "steady")
            return detail::view_error("set_grid: fit '" + fit + "': 'steady', 'follow' or 'hold'");
        return ok("cadaclysm_view_set_grid_style", [&](detail::ViewState& s) {
            return s.t->set_grid_style(s.handle, axes ? 1u : 0u, step ? *step : 0.0, extent ? *extent : 0.0, how);
        });
    }
    // The angle lock (1.30): snaps that land on no point kind turn about `point` (world, three
    // numbers) onto the nearest multiple of `step` radians (0 < step <= pi; default 15 degrees), in the work plane's
    // directions or the plane facing the eye; the answer is kind "plane" with its locked_angle
    // and the lock's ray as its guide. Other than three numbers is refused before the call; the
    // library refuses a point that is not finite and a step out of range in its own words. The
    // terminal library refuses it.
    Result<void> set_snap_base(const std::vector<double>& point, float step = 0.261799388f /* 15 degrees */) {
        if (point.size() != 3)
            return detail::view_error("set_snap_base: a point is 3 numbers, not " + std::to_string(point.size()));
        const float xyz[3] = {static_cast<float>(point[0]), static_cast<float>(point[1]), static_cast<float>(point[2])};
        return ok("cadaclysm_view_set_snap_base",
                  [&](detail::ViewState& s) { return s.t->set_snap_base(s.handle, xyz, step); });
    }
    // set_snap_base(nullptr) clears the lock: a NULL point goes to the library, the step ignored.
    // Only nullptr itself: a braced list ({}, {0}) cannot deduce Null and goes to the vector
    // overload, which refuses it; a literal 0 deduces int and does not compile.
    template <class Null, std::enable_if_t<std::is_same<Null, std::nullptr_t>::value, int> = 0>
    Result<void> set_snap_base(Null, float step = 0.261799388f /* 15 degrees */) {
        return ok("cadaclysm_view_set_snap_base",
                  [&](detail::ViewState& s) { return s.t->set_snap_base(s.handle, nullptr, step); });
    }
    // How far a pick reaches for lines, curves, points and glyphs (1.30), in points (times the
    // screen density): 0 restores the default, 4; others clamp to 1..32. Faces are always the
    // pixel's. The library refuses a negative size or one that is not finite, in its own words.
    // The terminal library keeps it, but its picks are face picks.
    Result<void> set_pick_aperture(float points) {
        return ok("cadaclysm_view_set_pick_aperture",
                  [&](detail::ViewState& s) { return s.t->set_pick_aperture(s.handle, points); });
    }
    // What lies in a rectangle of `viewport` (1.30; device pixels from its top left, a negative
    // `w` or `h` flipping it), CPU only: with `crossing`, everything with a visible part inside,
    // else what lies wholly inside and is visible. Hidden things come only drawn x-ray or on top;
    // text, images, overlays, viewport labels, machining stocks and isocurves are left out. Every
    // hit (see RectHit), sorted by item, kind and index; an exact item shown with no mesh has
    // edges here, no faces. A rectangle wholly off the viewport, and a lost device, answer none.
    // The library refuses a rectangle that is not finite and an unknown viewport in its own words.
    Result<std::vector<RectHit>> pick_rect(float x, float y, float w, float h, bool crossing = true,
                                           std::uint32_t viewport = 0) {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_pick_rect")) return *no;
        std::vector<CadaclysmViewRectHit> raw(64);
        std::size_t total = state_->t->pick_rect(state_->handle, viewport, x, y, w, h, crossing, raw.data(), raw.size());
        if (total == 0) {
            // This call's own refusal: the library cleared the last error first.
            const char* said = state_->t->last_error();
            if (said && said[0]) return detail::view_error(said);
        }
        if (total > raw.size()) {
            // The count rule: asked again with a buffer of the total, never a cut list.
            raw.resize(total);
            total = state_->t->pick_rect(state_->handle, viewport, x, y, w, h, crossing, raw.data(), raw.size());
        }
        std::vector<RectHit> hits;
        const std::size_t kept = total < raw.size() ? total : raw.size();
        hits.reserve(kept);
        for (std::size_t i = 0; i < kept; ++i) {
            RectHit h;
            h.item = raw[i].item;
            h.kind = static_cast<HitKind>(raw[i].kind);
            h.index = raw[i].index;
            hits.push_back(h);
        }
        return hits;
    }
    // 1.35: the PMI item a pick (pick, last_pick, a pick event) landed on -- a segment of a
    // scene's PMI lines, its label, or what its highlight lights -- as that scene's Item and the
    // PMI index; std::nullopt for anything else.
    Result<std::optional<PmiHit>> pmi_at(const ViewPick& picked) {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_pmi_at")) return *no;
        std::uint32_t scene = 0;
        const std::uint32_t index =
            state_->t->pmi_at(state_->handle, picked.item, picked.segment ? *picked.segment : 0xFFFFFFFFu, &scene);
        if (index == CADACLYSM_VIEW_PMI_NONE) return std::optional<PmiHit>();
        return std::optional<PmiHit>(PmiHit{Item(state_, scene), index});
    }
    Result<void> draw() {
        auto done = ok("cadaclysm_view_draw", [&](detail::ViewState& s) { return s.t->draw(s.handle); });
        if (done) state_->drawn = 1;
        return done;
    }
    // Blocks until the window is closed; the camera it was left at and the last pick. The
    // window is then closed (as Python's run): every call but close() refuses.
    Result<Camera> run() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_run")) return *no;
        CadaclysmViewCamera cam{};
        cam.size = sizeof cam;
        CadaclysmViewPick pk = detail::no_raw_pick();
        if (!state_->t->run(state_->handle, &cam, &pk)) return detail::library_error(*state_);
        state_->mark_closed();
        return camera_of(cam, pk, state_->y_up);
    }
    // Runs the window on this thread, handing each input event to `on_event` as the window
    // handles it (view ABI 1.26); returning false closes the window and ends the run. The
    // callback may change the scene or the camera: it is called between pumps, never from
    // inside the library. The close event is handed over last when the window closes by itself
    // (Escape, its close button). Returns the camera the window closed on and the last pick, as
    // run() does; the window is then closed.
    Result<Camera> run(const std::function<bool(const InputEvent&)>& on_event) {
        if (auto no = detail::live_refusal(state_.get(), "cadaclysm_view_pump")) return *no;
        if (!on_event) return detail::view_error("run: no callback");
        std::optional<Camera> closed_on;
        std::optional<ViewPick> picked;
        bool stopping = false;
        while (!closed_on) {
            const std::uint32_t state = state_->closed ? static_cast<std::uint32_t>(CADACLYSM_VIEW_CLOSED)
                                                       : state_->t->pump(state_->handle, 16);
            if (state != CADACLYSM_VIEW_OPEN && state != CADACLYSM_VIEW_CLOSED) return detail::library_error(*state_);
            while (!closed_on) {
                Result<std::optional<InputEvent>> next = next_event();
                if (!next) return next.error();
                if (!*next) break;
                const InputEvent& e = **next;
                if (e.kind == InputKind::pick) picked = e.pick;
                if (e.kind == InputKind::close) {
                    closed_on = e.camera;
                    if (!stopping) on_event(e);
                } else if (!stopping && !on_event(e)) {
                    stopping = true;
                    Result<void> closing = close_window();
                    if (!closing) return closing.error();
                }
            }
            if (state == CADACLYSM_VIEW_CLOSED && !closed_on)
                return detail::view_error("run: the window closed with no close event");
        }
        // The answer the last click left for last_pick, taken as run() takes it; else the last
        // pick event's.
        CadaclysmViewPick raw = detail::no_raw_pick();
        if (state_->t->pick_result(state_->handle, &raw))
            picked = raw.item || raw.viewport_label >= 0 ? std::optional<ViewPick>(detail::pick_of(raw)) : std::nullopt;
        state_->mark_closed();
        closed_on->pick = picked;
        return *closed_on;
    }
    // The oldest input event the view's own window handled and has not handed out yet (view
    // ABI 1.26), without waiting: std::nullopt while none waits. Read them between
    // view::pump()s, or let run(callback) hand them over. A view in a host's window, or
    // offscreen, queues nothing. Still answers once the window has closed. A failure other
    // than "no event" is the library's own message.
    Result<std::optional<InputEvent>> next_event() {
        if (auto no = detail::live_refusal(state_.get(), "cadaclysm_view_next_event")) return *no;
        CadaclysmViewInputEvent raw{};
        raw.size = sizeof raw;
        raw.pick_viewport_label = -1;
        raw.pick_segment = 0xFFFFFFFFu;  // 1.30: the none values, should the library leave them
        if (state_->t->next_event(state_->handle, &raw)) {
            Result<InputEvent> e = detail::input_event_of(raw, state_->y_up);
            if (!e) return e.error();
            return std::optional<InputEvent>(std::move(*e));
        }
        const char* said = state_->t->last_error();
        const std::string why = said ? said : "";
        const std::string none = "no event";
        if (!why.empty() && (why.size() < none.size() || why.compare(why.size() - none.size(), none.size(), none) != 0))
            return detail::view_error(why);
        return std::optional<InputEvent>();
    }
    // Closes the view's own window as its close button does (view ABI 1.26): closed() turns
    // true, a close event is queued and a loop around view::pump() ends; close() still owes the
    // destroy. Nothing for a window already closed; a view in a host's window, or offscreen,
    // has none to close: the library's refusal.
    Result<void> close_window() {
        if (auto no = detail::live_refusal(state_.get(), "cadaclysm_view_close")) return *no;
        if (state_->closed) return {};
        if (!state_->t->close(state_->handle)) return detail::library_error(*state_);
        state_->mark_closed();
        return {};
    }
    // What image() reads, in physical pixels: {width, height}.
    Result<std::array<std::uint32_t, 2>> size() {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_size")) return *no;
        std::array<std::uint32_t, 2> wh{};
        if (!state_->t->size(state_->handle, &wh[0], &wh[1])) return detail::library_error(*state_);
        return wh;
    }
    // One frame at the view's current size, read back.
    Result<ViewImage> image() {
        auto wh = size();
        if (!wh) return wh.error();
        auto bytes = detail::pixel_bytes((*wh)[0], (*wh)[1], "image");
        if (!bytes) return bytes.error();
        ViewImage out;
        out.width = (*wh)[0];
        out.height = (*wh)[1];
        out.rgba.assign(static_cast<std::size_t>(*bytes), 0);
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_image")) return *no;
        std::uint8_t none = 0;
        if (!state_->t->image(state_->handle, out.rgba.empty() ? &none : out.rgba.data(), out.rgba.size()))
            return detail::library_error(*state_);
        return out;
    }
    // The frame as a PNG.
    Result<void> save(const std::string& path) {
        auto pixels = image();
        if (!pixels) return pixels.error();
        std::vector<char> err(CVL_ERROR, 0);
        if (!cvl_write_png(path.c_str(), pixels->rgba.data(), pixels->width, pixels->height, err.data(), err.size()))
            return detail::view_error(err.data());
        return {};
    }
    // One forwarded event; the CADACLYSM_VIEW_INPUT_* bits. On a window of the view's own the
    // close bit (Escape) closes it, as the user closing it does; close() still owes the destroy.
    Result<std::uint32_t> input(const ViewEvent& e) {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_input")) return *no;
        CadaclysmViewEvent raw{};
        raw.size = sizeof raw;
        raw.kind = e.kind;
        raw.pointer_id = e.pointer_id;
        raw.pointer = e.pointer;
        raw.button = e.button;
        raw.shift = e.shift ? 1u : 0u;
        raw.x = e.x;
        raw.y = e.y;
        raw.wheel_y = e.wheel_y;
        raw.key = e.key.empty() ? nullptr : e.key.c_str();
        raw.key_down = e.key_down ? 1u : 0u;
        raw.time_ms = e.time_ms;
        std::uint32_t bits = state_->t->input(state_->handle, &raw);
        if (!bits && said(*state_)) return detail::library_error(*state_);
        if ((bits & CADACLYSM_VIEW_INPUT_CLOSE) && state_->own) state_->mark_closed();
        return bits;
    }
    Result<void> resize(std::uint32_t width, std::uint32_t height) {
        return ok("cadaclysm_view_resize", [&](detail::ViewState& s) { return s.t->resize(s.handle, width, height); });
    }
    Result<bool> needs_draw() const {
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_needs_draw")) return *no;
        return state_->t->needs_draw(state_->handle);
    }
    // What the view has drawn (cadaclysm_view_stats, 1.25): an FPS counter read from it stays
    // right while the scene is still.
    Result<ViewStats> stats() {
        CadaclysmViewStats out{};
        out.size = sizeof out;
        Result<void> done = ok("cadaclysm_view_stats", [&](detail::ViewState& s) { return s.t->stats(s.handle, &out); });
        if (!done) return done.error();
        ViewStats st;
        st.frames_drawn = out.frames_drawn;
        st.last_frame_ms = out.last_frame_ms;
        st.last_gpu_ms = out.last_gpu_ms;
        st.triangles = out.triangles;
        st.draw_calls = out.draw_calls;
        return st;
    }

    // -- show()/view() on the objects: what the member templates Solid::show/view,
    // Scene::show/view, Node::show/view and Pose::show/view call (call those). A fresh view;
    // the wgpu library runs its window for both, any other library prints a still for show()
    // (`interactive` false) and runs for view(). The view is destroyed before this returns.
    static Result<Camera> draw(const blacksmith::Solid& solid, const ShowOptions& o, bool interactive) {
        if (solid.closed()) return detail::view_error("solid: closed");
        return object(interactive, "z", "Solid", detail::ViewAccess::handle(solid), o.tolerance.value_or(0.05), nullptr,
                      nullptr, {}, CVL_NO_NODE, o);
    }
    static Result<Camera> draw(const Scene& scene, const ShowOptions& o, bool interactive) {
        if (scene.closed()) return detail::ViewAccess::closed(scene);
        if (auto no = no_tolerance("Scene", o, interactive)) return *no;
        return object(interactive, detail::default_up_of(detail::ViewAccess::convention(scene)),
                      detail::ViewAccess::title(scene), nullptr, 0.0, detail::ViewAccess::handle(scene), nullptr, {},
                      CVL_NO_NODE, o);
    }
    static Result<Camera> draw(const Node& node, const ShowOptions& o, bool interactive) {
        if (auto no = no_tolerance("Node", o, interactive)) return *no;
        return object(interactive, detail::default_up_of(detail::ViewAccess::convention(node)),
                      detail::ViewAccess::title(node), nullptr, 0.0, detail::ViewAccess::handle(node), nullptr,
                      detail::ViewAccess::siblings_along_path(node), node.index(), o);
    }
    // Python's Pose.show: the scene by handle, every node at its posed transform.
    static Result<Camera> draw(const Pose& pose, const ShowOptions& o, bool interactive) {
        if (auto no = no_tolerance("Pose", o, interactive)) return *no;
        return object(interactive, detail::default_up_of(detail::ViewAccess::convention(pose.ground)),
                      detail::ViewAccess::title(pose.ground), nullptr, 0.0, detail::ViewAccess::handle(pose.ground),
                      &pose.transforms, {}, CVL_NO_NODE, o);
    }

private:
    explicit View(std::shared_ptr<detail::ViewState> s) : state_(std::move(s)) {}

    // show_view_cube's and show_trihedron's CadaclysmViewOrientation.
    static CadaclysmViewOrientation orientation(Anchor anchor, float x, float y, const OrientationOptions& options) {
        CadaclysmViewOrientation raw{};
        raw.size = sizeof raw;
        raw.anchor = static_cast<std::uint32_t>(anchor);
        raw.offset[0] = x;
        raw.offset[1] = y;
        raw.side = options.side;
        raw.order = options.order;
        return raw;
    }

    static Result<View> make(const CadaclysmViewWindow* window, const ViewOptions& o, std::uint32_t width,
                             std::uint32_t height, std::uint32_t offscreen) {
        auto lib = view::current();
        if (!lib) return lib.error();
        const CvlTable& t = detail::ViewAccess::table(**lib);
        CadaclysmView* handle = cvl_create(&t, window, o.title.c_str(), width, height, o.triangles ? 1u : 0u,
                                           o.y_up ? 1u : 0u, offscreen);
        if (!handle) {
            std::vector<char> err(CVL_ERROR, 0);
            cvl_create_failed(&t, detail::view_no_display, err.data(), err.size());
            return detail::view_error(err.data());
        }
        auto s = std::make_shared<detail::ViewState>();
        s->library = *lib;
        s->t = &t;
        s->handle = handle;
        s->own = !window && !offscreen;
        s->pumped = s->own && cvl_is_wgpu(&t);
        s->y_up = o.y_up;
        static_cast<void>(detail::thread_alive());  // armed on the thread that will destroy it
        s->enlist();
        return View(std::move(s));
    }

    // A void call refused: the library left a message (Python's _void).
    static bool said(const detail::ViewState& s) {
        const char* text = s.t->last_error();
        return text && text[0];
    }
    template <class F>
    Result<void> ok(const char* call, F&& f) {
        if (auto no = detail::refusal(state_.get(), call)) return *no;
        if (!f(*state_)) return detail::library_error(*state_);
        return {};
    }
    Result<void> set_line_colour(std::uint32_t layer, const Colour& rgb, bool from_part) {
        auto c = detail::paint_for(state_.get(), "cadaclysm_view_set_line_colour", rgb);
        if (!c) return c.error();
        return ok("cadaclysm_view_set_line_colour",
                  [&](detail::ViewState& s) { return s.t->set_line_colour(s.handle, layer, c->data(), from_part ? 1u : 0u); });
    }
    Result<LineColour> line_colour(std::uint32_t layer) {
        std::uint32_t from_part = 0;
        LineColour line;
        Result<void> got = ok("cadaclysm_view_line_colour",
                              [&](detail::ViewState& s) { return s.t->line_colour(s.handle, layer, line.colour.data(), &from_part); });
        if (!got) return got.error();
        line.from_part = from_part != 0;
        return line;
    }
    template <class F>
    Result<void> act(const char* call, F&& f) {
        if (auto no = detail::refusal(state_.get(), call)) return *no;
        f(*state_);
        if (said(*state_)) return detail::library_error(*state_);
        return {};
    }
    // show_overlay's shared half: the style read (OverlayStyle's fill rule), the struct filled.
    Result<Overlay> show_overlay_curves(const std::vector<float>& beziers, const std::optional<std::array<float, 4>>& own,
                                        Anchor anchor, float x, float y, const OverlayStyle& style) {
        if (beziers.empty() || beziers.size() % 16)
            return detail::view_error("show_overlay: 16 numbers a curve, at least one, not " + std::to_string(beziers.size()));
        Result<std::uint32_t> n = detail::count_of(beziers.size() / 16, "show_overlay");
        if (!n) return n.error();
        if (auto no = detail::refusal(state_.get(), "cadaclysm_view_show_overlay")) return *no;
        auto is_none = [](const std::optional<Colour>& c) {
            if (!c || !c->is_text()) return false;
            std::string t = c->text();
            t.erase(0, t.find_first_not_of(" \t"));
            t.erase(t.find_last_not_of(" \t") + 1);
            std::transform(t.begin(), t.end(), t.begin(), [](char ch) { return static_cast<char>(std::tolower(static_cast<unsigned char>(ch))); });
            return t == "none";
        };
        detail::Paint stroke;
        if (!is_none(style.stroke)) {
            if (style.stroke) {
                Result<detail::Paint> s = detail::paint(*state_->t, style.stroke);
                if (!s) return s.error();
                stroke = *s;
            } else {
                stroke.values = own ? *own : std::array<float, 4>{1.0f, 1.0f, 1.0f, 1.0f};
                stroke.given = true;
            }
        }
        detail::Paint fill;
        if (style.fill && !is_none(style.fill)) {
            Result<detail::Paint> f = detail::paint(*state_->t, style.fill);
            if (!f) return f.error();
            fill = *f;
        }
        if (!fill.given && !stroke.given) return detail::view_error("show_overlay: neither a fill nor a stroke");
        CadaclysmViewOverlay raw{};
        raw.size = sizeof raw;
        raw.anchor = static_cast<std::uint32_t>(anchor);
        raw.beziers = beziers.data();
        raw.curve_count = *n;
        raw.order = style.order;
        raw.offset[0] = x;
        raw.offset[1] = y;
        raw.has_fill = fill.given ? 1u : 0u;
        raw.has_stroke = stroke.given ? 1u : 0u;
        for (std::size_t k = 0; k < 4; ++k) {
            raw.fill_rgba[k] = fill.values[k];
            raw.stroke_rgba[k] = stroke.values[k];
        }
        raw.stroke_width = style.stroke_width;
        Result<Item> item = add("cadaclysm_view_show_overlay",
                                [&](detail::ViewState& s) { return s.t->show_overlay(s.handle, &raw); }, {});
        if (!item) return item.error();
        return Overlay(*item, anchor);
    }
    template <class F>
    Result<Item> add(const char* call, F&& f, detail::ViewShown what) {
        if (auto no = detail::refusal(state_.get(), call)) return *no;
        std::uint32_t id = f(*state_);
        if (!id) return detail::library_error(*state_);
        state_->keep(id, std::move(what));
        return Item(state_, id);
    }
    static std::optional<Error> no_tolerance(const char* kind, const ShowOptions& o, bool interactive) {
        if (!o.tolerance) return std::nullopt;
        return detail::view_error(std::string(kind) + (interactive ? ".view" : ".show") +
                                  " takes no tolerance: a document is drawn at the tolerance it was read with");
    }
    static Camera camera_of(const CadaclysmViewCamera& cam, const CadaclysmViewPick& picked, bool y_up) {
        return detail::camera_of(cam, picked, y_up);
    }
    static Result<Camera> object(bool interactive, const std::string& default_up, const std::string& label,
                                 const CadaclysmBlacksmithSolid* solid, double tolerance, const CadaclysmScene* scene,
                                 const std::vector<std::array<double, 16>>* transforms,
                                 const std::vector<std::uint32_t>& hide, std::uint32_t node, const ShowOptions& o) {
        std::string up = o.up ? *o.up : default_up;
        if (up != "y" && up != "z") return detail::view_error("up '" + up + "': 'y' or 'z'");
        std::uint32_t count = 0;
        std::vector<double> flat;
        if (transforms) {
            auto n = detail::count_of(transforms->size(), "node_transforms");
            if (!n) return n.error();
            count = *n;
            flat.reserve(transforms->size() * 16);
            for (const auto& m : *transforms) flat.insert(flat.end(), m.begin(), m.end());
        }
        auto hidden = detail::count_of(hide.size(), "hide");
        if (!hidden) return hidden.error();
        auto lib = view::current();
        if (!lib) return lib.error();
        std::string title = o.title.empty() ? label : o.title;
        CvlShow how{};
        how.view = o.view.c_str();
        how.title = title.c_str();
        how.hint = o.hint.c_str();
        how.width = o.width;
        how.height = o.height;
        how.y_up = up == "y" ? 1u : 0u;
        how.azimuth = o.azimuth ? *o.azimuth : std::nan("");
        how.elevation = o.elevation ? *o.elevation : std::nan("");
        how.zoom = o.zoom;
        how.edges = o.edges ? 1u : 0u;
        how.no_display = detail::view_no_display;
        CadaclysmViewCamera cam{};
        cam.size = sizeof cam;
        CadaclysmViewPick picked = detail::no_raw_pick();
        std::vector<char> err(CVL_ERROR, 0);
        if (!cvl_draw_object(&detail::ViewAccess::table(**lib), interactive ? 1 : 0, "iso", solid, tolerance, scene,
                             transforms ? detail::non_null(flat) : nullptr, count, detail::non_null(hide), *hidden, node,
                             &how, &cam, &picked, err.data(), err.size()))
            return detail::view_error(err.data());
        return camera_of(cam, picked, how.y_up != 0);
    }

    std::shared_ptr<detail::ViewState> state_;
};

namespace view {
inline Result<std::uint32_t> pump(double seconds) {
    // [0, UINT32_MAX] ms: a negative (or NaN) wait is none, as Python's.
    std::uint32_t ms = 0;
    if (seconds > 0) ms = seconds * 1000.0 >= 4294967295.0 ? 0xFFFFFFFFu : static_cast<std::uint32_t>(seconds * 1000.0);
    detail::ViewRegistry& r = detail::view_registry();
    std::thread::id me = std::this_thread::get_id();
    std::vector<detail::ViewState*> alive;
    {
        std::lock_guard<std::mutex> lock(r.views_mutex);
        for (detail::ViewState* v : r.views)
            if (v->pumped && v->handle && !v->closed && v->thread == me) alive.push_back(v);
    }
    std::optional<Error> failure;
    if (alive.empty()) {
        if (ms) cvl_sleep_ms(ms);
    } else {
        bool first = true;
        for (detail::ViewState* v : alive) {
            std::uint32_t got = v->t->pump(v->handle, first ? ms : 0u);
            first = false;
            if (got == CADACLYSM_VIEW_CLOSED) v->mark_closed();
            else if (got != CADACLYSM_VIEW_OPEN && !failure) failure = detail::library_error(*v);
        }
    }
    if (failure) return *failure;
    std::uint32_t open = 0;
    std::lock_guard<std::mutex> lock(r.views_mutex);
    for (detail::ViewState* v : r.views)
        if (v->pumped && v->handle && !v->closed) ++open;
    return open;
}
}  // namespace view

}  // namespace CADACLYSM_ABI
}  // namespace cadaclysm

#endif  // CADACLYSM_VIEW_HPP
