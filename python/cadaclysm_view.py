"""Draw SDK objects through a view library -- `solid.show()`, `scene.view()`.

A view library implements `cadaclysm_view.h`. The one in use is, in order: the last
`use(library)`; the library named by `CADACLYSM_VIEW`; the default -- the GPU library
(`cadaclysm_view`, a window drawn through compushady) where it is found, else the terminal
library bundled with the SDK (`cadaclysm_terminal`). The default falls back by itself: when
the GPU library cannot open a window of its own here -- no display (an SSH session, CI, a
container), no GPU that presents to one -- the terminal library draws instead, from that
view on, and one line on stderr says why. A library chosen by `use()` or `CADACLYSM_VIEW`
never falls back. `use()` takes the words `"gpu"` (`"wgpu"`, its older name, too) and
`"terminal"`, a path to a view library, or -- for tests -- an object implementing the
contract's functions directly; `CADACLYSM_VIEW` takes the same words or a path. Importing
this module loads no library.

`View`/`pump` are elsewhere; nothing here is needed directly except `use()`.

The objects' `show`/`view` methods call `present()`, by handle on every library: on the GPU
library into the one shared window (or a fresh one for `view()`); on the terminal (or a library of
your own) `show` prints one still from a fresh view, `view` runs it.
"""

from __future__ import annotations

import atexit
import contextlib
import ctypes
import dataclasses
import json
import math
import numbers
import os
import sys
import threading
import time
import weakref
from ctypes import POINTER, c_bool, c_char_p, c_double, c_float, c_size_t, c_uint32, c_void_p
from typing import TYPE_CHECKING, Any, Callable, Dict, Iterable, Iterator, List, NamedTuple, Optional, Sequence, Tuple, TypedDict, Union

if TYPE_CHECKING:
    from pathlib import Path

    import numpy as np

ABI_MAJOR = 1
# 1.5: `cadaclysm_view_parse_colour`, which every colour argument's text goes through.
# 1.6: text -- `cadaclysm_view_load_font`, `_show_text`, `_set_text`.
# 1.7: the machining and timeline calls (`show_machining`, `Machining`, the transport).
# 1.8: the pick's `clicks` and `point`, `cadaclysm_view_set_double_click_frames`, `_focus`, `_navigation`.
# 1.9: `cadaclysm_view_set_lighting` and `_lighting` (headlight or studio).
# 1.10: the viewport cameras -- cadaclysm_view_viewport_camera, _set_viewport_camera, _set_viewport_rects, _aim, _set_pivot, _set_tap and the _in camera calls (bound; Python's own API for them comes later).
# 1.11: `cadaclysm_view_show_points` (a point cloud as one item, a disc a point).
# 1.13: `cadaclysm_view_set_occluded` (an item's hidden lines and points: off, solid or dashed).
# 1.14: `cadaclysm_view_set_analysis` and `_analysis` (zebra, isophotes, curvature colour).
# 1.15: `CADACLYSM_VIEW_LIGHTING_SHOWROOM`, a showroom mirrored in a clear coat.
# 1.16: `cadaclysm_view_set_item_layer`, `cadaclysm_view_set_user_layer`, `CadaclysmViewViewport::layer_mask`.
# 1.17: `CADACLYSM_VIEW_WINDOW_KMS` (drawn straight onto a Linux display; not a Python window kind).
# 1.18: `cadaclysm_view_set_finish` (an item's finish: gloss, satin or matte).
# 1.19: `cadaclysm_view_kms_info` and `_kms_probe` (how a KMS view draws onto its display).
# 1.20: `cadaclysm_view_set_occluded_style` and `_occluded_style` (hidden lines' dash, gap, dim, colour).
# 1.21: `cadaclysm_view_show_solid_faces` (a solid in a material and an opacity, all or some of its faces).
# 1.22: snapping -- `cadaclysm_view_set_snap`, `_request_snap_in`, `_snap_result`, `_clear_snap`, `_set_work_plane`, `_clear_work_plane`.
# 1.23: `cadaclysm_view_set_line_colour`, `_line_colour`, `_set_item_line_colour` (edge, curve and isocurve colours).
# 1.24: overlays -- `cadaclysm_view_show_overlay`, `_show_overlay_image`, `_move_overlay`, screen text
#       (`CADACLYSM_VIEW_TEXT_SCREEN`, `CadaclysmViewText.order`) and the pick's `overlay` flag.
# 1.25: `cadaclysm_view_stats` (frames drawn, the last frame's CPU and GPU time, triangles, draw calls).
# 1.26: `cadaclysm_view_next_event` and `cadaclysm_view_close` (the own window's input events, read one
#       at a time or handed to `run(on_event)`).
# 1.27: kernel animations on the timeline -- `cadaclysm_view_play_animation`, `_timeline_remove`,
#       `_set_item_visible`, `_set_node_ghosts` and the "timeline" event.
# 1.28: the drafting styles (set_line_style, set_point_style, set_point_states, set_point_state_colours, set_viewport_label, set_viewport_border, set_on_top) and the pick's viewport_label.
# 1.29: live geometry (set_lines, set_curves, set_points, set_mesh_positions) and show_glyphs.
# 1.30: picking and snapping -- `cadaclysm_view_set_pick_aperture`, `_pick_rect`, `_set_snap_points`,
#       `_set_snap_base`; the pick's `segment` and `distance_px`, the snap's label, lock and guides, the
#       snap kinds END, INTERSECTION, POINT and ALIGNMENT, and the input event's tail.
# 1.31: `cadaclysm_view_set_clip_plane` and `_clip_plane` (six view-wide clip planes, each with an
#       optional cap and hatch).
# 1.32: clip sets -- the cut's outline (`CadaclysmViewClipPlane` grew to 120 bytes),
#       `cadaclysm_view_set_clip_mode` and `_clip_mode` (the cutaway), and viewports' own sets:
#       `_set_viewport_clip_plane`, `_viewport_clip_plane`, `_set_viewport_clip_mode`, `_viewport_clip_mode`.
# 1.33: `cadaclysm_view_set_textures` and `_textures`: a material's base-colour texture drawn.
# 1.34: `cadaclysm_view_image_of` (not bound here).
# 1.35: a read scene's PMI -- `cadaclysm_view_show_pmi`, `_hide_pmi`, `_pmi_at`, `_set_pmi_highlight`
#       (`Item.show_pmi`, `.hide_pmi`, `.set_pmi_highlight`, `View.pmi_at`) and `CADACLYSM_VIEW_PMI_NONE`.
# 1.37: `cadaclysm_view_item_count` and `_items` (`View.item_count`, `.items`) and `_set_grid_style`
#       (`View.set_grid`).
# 1.40: instances -- `cadaclysm_view_show_instances`, `_set_instances`, `_instance_count` (`View.show_instances`,
#       `Item.set_instances`, `.instance_count`); `_set_look` (`Item.set_look`, `show_mesh(..., material=, opacity=)`);
#       `_show_decal` with `CadaclysmViewDecal` (`View.show_decal`); `_look_at` and `_looking_at` (`View.set_camera`,
#       `View.camera`); `CadaclysmViewClipPlane.cap_alpha` (128 bytes: `set_clip_plane(cap=, cap_alpha=)`).
# 1.41: compiled (shadewire) materials -- `cadaclysm_view_set_material`, `_set_material_value`,
#       `_set_material_texture` (`View.set_material`, `.set_material_value`, `.set_material_texture`;
#       `materials.compile` makes what they take) -- and averaged stills, `_set_samples` and `_samples`
#       (`View.set_samples`, `.samples`).
# 1.42: `cadaclysm_view_set_line_width` (`Item.set_line_width`): a lines or curves item drawn wider.
# 1.43: an XR host's frame -- `cadaclysm_view_create_on_native` and `_draw_into_native` (`View.on_native`,
#       `View.draw_into`: drawing into a compushady texture with no copy); the stereo and parts calls are not bound here.
# 1.44: `cadaclysm_view_project_in` (`View.project`): a world point's pixel on a viewport; and
#       `CadaclysmViewMesh.colours` (`show_mesh(colours=)`): a colour a vertex; and
#       `cadaclysm_view_clear` (`View.clear`): every item taken away in one call.
# 1.45: finite-element meshes -- `cadaclysm_view_show_fe_mesh` with `CadaclysmViewFeMesh` (`View.show_fe_mesh`):
#       a mesh's outer faces coloured by a value a node or an element through a ramp; `_ramp_colour`
#       (`ramp_colour`) and `_show_colour_scale` with `CadaclysmViewColourScale` (`View.show_colour_scale`);
#       `_show_fe_vectors` with `CadaclysmViewFeVectors` (`View.show_fe_vectors`): an arrow a point.
ABI_MINOR = 45

#: Finite-element kinds by name (`CADACLYSM_VIEW_FE_*`, 1.45), nodes numbered as VTK's linear cells.
FE_KINDS = {"tri3": 0, "quad4": 1, "tet4": 2, "hex8": 3, "wedge6": 4, "pyramid5": 5,
            "tri6": 6, "quad8": 7, "tet10": 8, "hex20": 9, "wedge15": 10, "pyramid13": 11}

#: Colour ramps by name (`CADACLYSM_VIEW_RAMP_*`, 1.45).
RAMPS = {"rainbow": 0, "viridis": 1, "grey": 2, "gray": 2, "cool-warm": 3}
#: The view cube's faces (CADACLYSM_VIEW_CUBE_*, 1.45), as a pick over the cube answers them in
#: `face` and `View.aim_cube_face` takes them.
CUBE_FACES = {"top": 1, "bottom": 2, "front": 3, "back": 4, "right": 5, "left": 6}

#: No PMI item (`CADACLYSM_VIEW_PMI_NONE`, 1.35): `show_pmi`'s failure, `pmi_at`'s "nothing".
PMI_NONE = 0xFFFFFFFF

#: The number of clip-plane slots (`CADACLYSM_VIEW_CLIP_PLANES`, 1.31).
CLIP_PLANES = 6

#: The viewports that may have a clip set of their own (`CADACLYSM_VIEW_CLIP_VIEWPORTS`, 1.32).
CLIP_VIEWPORTS = 8

#: A colour: text -- "#rgb", "#rrggbb" (the "#" optional) or one of the 148 CSS colour names,
#: any case, read by the view library's own `cadaclysm_view_parse_colour`, so the forms are
#: the same in every wrapper -- or three numbers in 0..1. Where a call takes an alpha as well
#: (`set_node_colour`, `set_node_highlight`, `set_face_colours`), numbers may be three or four, and text
#: (or three numbers) means an alpha of 1.
Colour = Union[str, Sequence[float]]
#: The named views as (azimuth, elevation) in radians: azimuth about the up axis from +X,
#: elevation above the horizon. `iso` is -50 degrees, 28 degrees.
VIEWS = {"front": (-math.pi / 2, 0.0), "back": (math.pi / 2, 0.0), "left": (math.pi, 0.0), "right": (0.0, 0.0),
         "top": (-math.pi / 2, math.pi / 2), "bottom": (-math.pi / 2, -math.pi / 2),
         "iso": (math.radians(-50.0), math.radians(28.0))}
NO_EDGES = 1

_RADIANS_PER_PIXEL = 0.01   # cadaclysm_view::view::ORBIT_PER_PIXEL: a drag's turn per pixel
_ZOOM_PER_STEP = 0.9        # cadaclysm_view::view::ZOOM_PER_STEP: one wheel step's distance ratio
_STANDARD_TOP, _STANDARD_FRONT = 0, 1

_OPEN, _CLOSED = 1, 2
_INPUT_CLOSE, _INPUT_PICKED = 1, 2
_WINDOW_KINDS = {"win32": 1, "xlib": 2, "xcb": 3, "wayland": 4, "appkit": 5, "kms": 6}
_SURFACES = {"exact": 0, "triangles": 1}
_GRID_FITS = {"steady": 0, "follow": 1, "hold": 2}
_LIGHTING = {"headlight": 0, "studio": 1, "showroom": 2}
_ANALYSIS = {"zebra": 1, "isophotes": 2, "gaussian": 3, "mean": 4, "min": 5, "max": 6}
_OCCLUDED = {"off": 0, "solid": 1, "dashed": 2}
_CLIP_MODES = {"intersection": 0, "cutaway": 1}  # CADACLYSM_VIEW_CLIP_INTERSECTION, _CUTAWAY (1.32)
_CLIP_INHERIT = 2                                 # CADACLYSM_VIEW_CLIP_INHERIT (1.32): a viewport's
_POINT_SHAPES = {"disc": 0, "ring": 1, "square": 2, "diamond": 3}
_GLYPH_KINDS = {name: code for code, name in enumerate((
    "arrow", "tick", "cross", "square", "triangle", "parallel", "perpendicular",
    "coincident", "tangent", "fixed", "horizontal", "vertical"))}
_POINT_STATES = {"normal": 0, "hover": 1, "selected": 2, "first": 3}
_FINISH = {"gloss": 0, "satin": 1, "matte": 2}
#: A shown solid's material (`show_solid(..., material=)`, 1.21): CADACLYSM_VIEW_MATERIAL_*.
_MATERIAL = {"default": 0, "plastic": 1, "metal": 2, "matte": 3, "paint": 4, "brushed": 5, "glass": 6}
#: `CADACLYSM_VIEW_DECAL_PLANAR`, `_CYLINDRICAL` and `_OVERLAY`, `_REPLACE` (1.40), by `show_decal`'s names.
_DECAL_PROJECTIONS = {"planar": 0, "cylindrical": 1}
_DECAL_MODES = {"overlay": 0, "replace": 1}
#: The `CADACLYSM_VIEW_SNAP_*` bits, by the names `View.set_snap` takes and `Snap.kind` reports.
_SNAP_KINDS = {"vertex": 1 << 0, "midpoint": 1 << 1, "centre": 1 << 2, "quadrant": 1 << 3,
               "edge": 1 << 4, "face": 1 << 5, "grid": 1 << 6, "plane": 1 << 7,
               "end": 1 << 8, "intersection": 1 << 9, "point": 1 << 10, "alignment": 1 << 11}
_SNAP_ALL = 0xFFF        # CADACLYSM_VIEW_SNAP_ALL (1.30): every kind
_SNAP_DEFAULT = 0x4FF    # CADACLYSM_VIEW_SNAP_DEFAULT (1.30): 1.22's eight and "point"
_SNAP_NONE = 0xFFFFFFFF  # CadaclysmViewSnap.edge where the snap is on no edge; CadaclysmViewPick.segment's none
#: The `CADACLYSM_VIEW_HIT_*` kinds of a `pick_rect` hit (1.30), by the names `RectHit.kind` reports.
_HIT_KINDS = {"face": 1, "node": 2, "segment": 3, "edge": 4, "point": 5}
_LOD_MOTION = {"detailed": 0, "smooth": 1}
_STANDARD = {"top": 0, "front": 1, "right": 2, "iso": 3}
_LAYERS = {"surfaces": 0, "edges": 1, "curves": 2, "isocurves": 3, "grid": 4, "text": 5}
_ALIGN = {"top-left": 0, "top": 1, "top-right": 2, "left": 3, "centre": 4, "center": 4, "right": 5,
          "bottom-left": 6, "bottom": 7, "bottom-right": 8}
_TEXT_MODES = {"label": 0, "world": 1}
_TEXT_SCREEN = 2  # CADACLYSM_VIEW_TEXT_SCREEN (1.24): an overlay's text
_GRIDS = {"none": 0, "top": 1, "front": 2, "right": 3}
_EVENTS = {"pointer_down": 1, "pointer_move": 2, "pointer_up": 3, "pointer_cancel": 4, "wheel": 5, "key": 6}
_POINTERS = {"mouse": 0, "touch": 1, "pen": 2}
#: CADACLYSM_VIEW_INPUT_EVENT_* (1.26) by the "type" `next_event` reports.
_INPUT_EVENTS = {1: "pointer_down", 2: "pointer_move", 3: "pointer_up", 4: "wheel", 5: "key_down", 6: "key_up",
                 7: "resize", 8: "pick", 9: "snap", 10: "close", 11: "timeline"}
#: CADACLYSM_VIEW_MOD_* (1.26).
_MODS = {"shift": 1, "ctrl": 2, "alt": 4, "meta": 8}


class ViewError(RuntimeError):
    """A view library could not be found, loaded or could not draw."""


class _Options(ctypes.Structure):
    #: CadaclysmViewOptions, cadaclysm_view.h 1.4.
    _fields_ = [("size", c_uint32), ("surfaces", c_uint32), ("backend", c_uint32), ("y_up", c_uint32),
                ("title", c_char_p), ("width", c_uint32), ("height", c_uint32), ("offscreen", c_uint32)]


class _Window(ctypes.Structure):
    _fields_ = [("size", c_uint32), ("kind", c_uint32), ("window", c_void_p), ("window_id", ctypes.c_uint64),
                ("display", c_void_p), ("width", c_uint32), ("height", c_uint32)]


class _Image(ctypes.Structure):
    _fields_ = [("size", c_uint32), ("corners", c_float * 12), ("rgba", POINTER(ctypes.c_uint8)),
                ("width", c_uint32), ("height", c_uint32), ("opacity", c_float), ("flip_x", c_uint32), ("flip_y", c_uint32)]


class _Event(ctypes.Structure):
    _fields_ = [("size", c_uint32), ("kind", c_uint32), ("pointer_id", c_uint32), ("pointer", c_uint32),
                ("button", c_uint32), ("shift", c_uint32), ("x", c_float), ("y", c_float), ("wheel_y", c_float),
                ("key", c_char_p), ("key_down", c_uint32), ("time_ms", c_double), ("alt", c_uint32)]


class _Viewport(ctypes.Structure):
    _fields_ = [("size", c_uint32), ("rect", c_uint32 * 4), ("view", c_float * 16), ("projection", c_float * 16),
                ("eye", c_float * 3), ("grid", c_uint32), ("layer_mask", c_uint32)]


class _Mesh(ctypes.Structure):
    #: CadaclysmViewMesh, cadaclysm_view.h 1.1 (1.44: `colours`, a colour a vertex).
    _fields_ = [("size", c_uint32), ("positions", POINTER(c_float)), ("vertex_count", c_uint32),
                ("normals", POINTER(c_float)), ("indices", POINTER(c_uint32)), ("index_count", c_uint32),
                ("edges", POINTER(c_float)), ("edge_count", c_uint32), ("rgb", POINTER(c_float)),
                ("colours", POINTER(c_float))]


class _FeMesh(ctypes.Structure):
    #: CadaclysmViewFeMesh, cadaclysm_view.h 1.45.
    _fields_ = [("size", c_uint32), ("node_count", c_uint32), ("nodes", POINTER(c_float)),
                ("elements", POINTER(c_uint32)), ("element_count", c_uint32), ("element_kind", c_uint32),
                ("element_kinds", POINTER(c_uint32)), ("values", POINTER(c_float)),
                ("element_values", POINTER(c_float)), ("ramp", c_uint32), ("edges", c_uint32),
                ("range", c_float * 2), ("displacements", POINTER(c_float)), ("deform_scale", c_float),
                ("bands", c_uint32)]


class _FeVectors(ctypes.Structure):
    #: CadaclysmViewFeVectors, cadaclysm_view.h 1.45.
    _fields_ = [("size", c_uint32), ("point_count", c_uint32), ("points", POINTER(c_float)),
                ("vectors", POINTER(c_float)), ("ramp", c_uint32), ("has_rgb", c_uint32), ("rgb", c_float * 3),
                ("scale", c_float), ("range", c_float * 2)]


class _Orientation(ctypes.Structure):
    #: CadaclysmViewOrientation, cadaclysm_view.h 1.45.
    _fields_ = [("size", c_uint32), ("anchor", c_uint32), ("offset", c_float * 2), ("side", c_float),
                ("order", ctypes.c_int32)]


class _FePick(ctypes.Structure):
    #: CadaclysmViewFePick, cadaclysm_view.h 1.45.
    _fields_ = [("size", c_uint32), ("element", c_uint32), ("node", c_uint32), ("node_point", c_float * 3),
                ("distance", c_float)]


class _ColourScale(ctypes.Structure):
    #: CadaclysmViewColourScale, cadaclysm_view.h 1.45.
    _fields_ = [("size", c_uint32), ("ramp", c_uint32), ("range", c_float * 2), ("anchor", c_uint32),
                ("labels", c_uint32), ("offset", c_float * 2), ("bar", c_float * 2), ("text_height", c_float),
                ("order", ctypes.c_int32), ("title", c_char_p), ("bands", c_uint32)]


class _Decal(ctypes.Structure):
    #: CadaclysmViewDecal, cadaclysm_view.h 1.40.
    _fields_ = [("size", c_uint32), ("image", POINTER(ctypes.c_uint8)), ("image_len", c_uint32),
                ("projection", c_uint32), ("centre", c_double * 3), ("right", c_double * 3), ("up", c_double * 3),
                ("width", c_double), ("height", c_double), ("depth", c_double), ("mode", c_uint32),
                ("repeat", c_float * 2), ("faces", POINTER(c_uint32)), ("face_count", c_uint32)]


class _Camera(ctypes.Structure):
    #: CadaclysmViewCamera, cadaclysm_view.h 1.2.
    _fields_ = [("size", c_uint32), ("eye", c_float * 3), ("target", c_float * 3), ("up", c_float * 3),
                ("orthographic", c_uint32)]


class Pick(TypedDict):
    """What a pick answers: the item hit, its node and face, `clicks` (2 for a double click,
    else 1) and `point` -- where the ray met the model, or None where no depth was read --
    and `overlay` (1.24): True where the item is an overlay, over the pixel, so nothing of the
    scene beneath it was picked (`face` a text overlay's line, else 0). `viewport_label`
    (1.28) is the viewport whose label was hit (`item` 0), else None. `segment` (1.30) is the
    wire hit: a line's segment, a curve's Bezier, a solid's kernel edge; None for a face, a
    point or a glyph. `distance_px` (1.30) is how far the cursor was from the wire or point hit
    (0 for a face). `t` (1.36) is the curve parameter at the hit on a `show_nurbs` item, else
    None."""
    item: int
    node: int
    face: int
    clicks: int
    point: Optional[Tuple[float, float, float]]
    overlay: bool
    viewport_label: Optional[int]
    segment: Optional[int]
    distance_px: float
    t: Optional[float]


class RectHit(TypedDict):
    """One thing `View.pick_rect` found in its rectangle: the item, the `kind` of part --
    "face", "node" (an item with no face ranges), "segment" (a line's segment or a curve's
    Bezier), "edge" (a solid's or scene's kernel edge) or "point" (a point or a glyph) --
    and that part's `index`."""
    item: int
    kind: str
    index: int


class _EventPick(ctypes.Structure):
    #: CadaclysmViewEventPick: the pick inside an input event, CadaclysmViewPick as 1.24-1.27 laid
    #: it out (40 bytes), frozen there so the event keeps its 1.26 layout.
    _fields_ = [("size", c_uint32), ("item", c_uint32), ("node", c_uint32), ("face", c_uint32),
                ("clicks", c_uint32), ("has_point", c_uint32), ("point", c_float * 3), ("overlay", c_uint32)]


class _Pick(ctypes.Structure):
    #: CadaclysmViewPick, cadaclysm_view.h 1.36: 64 bytes (1.0 had the first four fields, 1.8 clicks and the
    #: point, 1.24 overlay, 1.28 viewport_label, 1.30 segment and distance_px, 1.36 has_t and t).
    _fields_ = _EventPick._fields_ + [("viewport_label", ctypes.c_int32), ("segment", c_uint32), ("distance_px", c_float),
                                         ("has_t", c_uint32), ("t", ctypes.c_double)]

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        if not args and "viewport_label" not in kwargs:
            self.viewport_label = -1   # "no label hit", until the library writes it
        if not args and "segment" not in kwargs:
            self.segment = _SNAP_NONE  # "no segment", until the library writes it


class Snap(TypedDict):
    """What a snap answers: its `kind` ("vertex", "midpoint", "centre", "quadrant", "edge",
    "face", "grid" or "plane"), the `point` snapped to, in the coordinates the items were shown
    in, the item, node and face it lies on, its `edge` (None for a face, grid or plane snap),
    the edge's unit `tangent` there, a circular edge's `axis` and `radius` (zeros otherwise),
    how many pixels the cursor was from it, and `clicks`: 0 for `snap` and a hover, 1 for a
    click's snap, 2 for a double click's. 1.30 adds the kinds "end", "intersection", "point" and
    "alignment"; `edge` is the pick's `segment` number for the same edge (a line's segment, a
    curve's Bezier, a solid's kernel edge). `label` is a "point" snap's label (`set_snap_points`),
    else the kind's own name; `locked_angle` the angle, in radians (0..2π), an angle lock
    (`set_snap_base`) turned the snap onto, else None; `guides` the alignment or lock guides it
    lies on, as (from, to) world points, 0 to 2 of them."""
    kind: str
    point: Tuple[float, float, float]
    item: int
    node: int
    face: int
    edge: Optional[int]
    tangent: Tuple[float, float, float]
    axis: Tuple[float, float, float]
    radius: float
    distance_px: float
    clicks: int
    label: str
    locked_angle: Optional[float]
    guides: List[Tuple[Tuple[float, float, float], Tuple[float, float, float]]]


class _SnapSettings(ctypes.Structure):
    #: CadaclysmViewSnapSettings, cadaclysm_view.h 1.22.
    _fields_ = [("size", c_uint32), ("kinds", c_uint32), ("aperture_px", c_float), ("marker", c_uint32)]


_EVENT_SNAP_FIELDS = [("size", c_uint32), ("kind", c_uint32), ("point", c_double * 3), ("item", c_uint32), ("node", c_uint32),
                      ("face", c_uint32), ("edge", c_uint32), ("tangent", c_float * 3), ("axis", c_float * 3),
                      ("radius", c_double), ("distance_px", c_float), ("clicks", c_uint32)]


class _EventSnap(ctypes.Structure):
    #: CadaclysmViewEventSnap: the 1.22 snap, frozen inside the input event.
    _fields_ = _EVENT_SNAP_FIELDS


class _Snap(ctypes.Structure):
    #: CadaclysmViewSnap, cadaclysm_view.h 1.30 (1.22's fields, then the label, the lock and the guides).
    _fields_ = _EVENT_SNAP_FIELDS + [("label", ctypes.c_char * 32), ("locked", c_uint32), ("locked_angle", c_float),
                                     ("guide_count", c_uint32), ("pad0", c_uint32), ("guides", c_double * 12)]


class _RectHit(ctypes.Structure):
    #: CadaclysmViewRectHit, cadaclysm_view.h 1.30.
    _fields_ = [("item", c_uint32), ("kind", c_uint32), ("index", c_uint32)]


class _Lod(ctypes.Structure):
    #: CadaclysmViewLod, cadaclysm_view.h 1.4.
    _fields_ = [("size", c_uint32), ("min_triangles", c_uint32), ("motion", c_uint32)]


class _Analysis(ctypes.Structure):
    #: CadaclysmViewAnalysis, cadaclysm_view.h 1.14.
    _fields_ = [("size", c_uint32), ("mode", c_uint32), ("count", c_uint32), ("angle", c_float), ("width", c_float),
                ("light", c_float * 3), ("range", c_double)]


class _OccludedStyle(ctypes.Structure):
    #: CadaclysmViewOccludedStyle, cadaclysm_view.h 1.20.
    _fields_ = [("size", c_uint32), ("dash", c_float), ("gap", c_float), ("dim", c_float),
                ("has_colour", c_uint32), ("colour", c_float * 3)]


@dataclasses.dataclass(frozen=True)
class OccludedStyle:
    """How every "dashed" item's hidden lines and points look (`View.occluded_style`): a dash
    and a gap in points, the share of coverage kept (0..1, above 0), and optionally one colour
    for all of them -- text ("#rgb", a CSS name) or 3 numbers in 0..1."""
    dash: float = 6.0
    gap: float = 4.0
    dim: float = 0.5
    colour: Optional[Any] = None


class _ClipPlane(ctypes.Structure):
    #: CadaclysmViewClipPlane, cadaclysm_view.h 1.40: 128 bytes, no padding (1.31's 96, then the outline,
    #: then 1.40's cap_alpha).
    _fields_ = [("size", c_uint32), ("cap", c_uint32), ("point", c_double * 3), ("normal", c_double * 3),
                ("cap_colour", c_float * 3), ("hatch", c_uint32), ("hatch_colour", c_float * 3),
                ("hatch_angle", c_float), ("hatch_spacing", c_float), ("hatch_width", c_float),
                ("outline", c_uint32), ("outline_colour", c_float * 3), ("outline_width", c_float), ("reserved", c_uint32),
                ("cap_alpha", c_float), ("reserved_1_40", c_uint32)]


@dataclasses.dataclass(frozen=True)
class ClipPlane:
    """A clip-plane slot as `View.clip_plane` reads it back: a point on the plane and its unit
    normal (the side it points to is hidden), the cap's colour or None, the hatch's colour or
    None, and the hatch's angle in radians, spacing in the scene's units (0: automatic, a
    fiftieth of the scene's size) and width in points. With no hatch the last three are the
    defaults (π/4, 0, 1). 1.32: the outline's colour or None, and its width in points (1 with
    no outline). 1.40: the cap's opacity in (0, 1] (1: opaque, and with no cap)."""
    point: Tuple[float, float, float]
    normal: Tuple[float, float, float]
    cap: Optional[Tuple[float, float, float]] = None
    hatch: Optional[Tuple[float, float, float]] = None
    hatch_angle: float = math.pi / 4
    hatch_spacing: float = 0.0
    hatch_width: float = 1.0
    outline: Optional[Tuple[float, float, float]] = None
    outline_width: float = 1.0
    cap_alpha: float = 1.0


@dataclasses.dataclass(frozen=True)
class LineColour:
    """The colour every edge, curve or isocurve draws in (`View.edge_colour`, `curve_colour`,
    `isocurve_colour`): `colour` (3 numbers in 0..1) and whether each part's own colour is
    drawn instead (`from_part`)."""
    colour: Tuple[float, float, float]
    from_part: bool


class _Text(ctypes.Structure):
    #: CadaclysmViewText, cadaclysm_view.h 1.6.
    _fields_ = [("size", c_uint32), ("text", c_char_p), ("mode", c_uint32), ("at", c_float * 3), ("right", c_float * 3),
                ("up", c_float * 3), ("height", c_float), ("rgb", c_float * 3), ("align", c_uint32), ("offset", c_float * 2),
                ("box_rgba", c_float * 4), ("box_padding", c_float), ("on_top", c_uint32), ("font", c_uint32),
                ("order", ctypes.c_int32)]


class _Overlay(ctypes.Structure):
    #: CadaclysmViewOverlay, cadaclysm_view.h 1.24.
    _fields_ = [("size", c_uint32), ("anchor", c_uint32), ("beziers", POINTER(c_float)), ("curve_count", c_uint32),
                ("order", ctypes.c_int32), ("offset", c_float * 2), ("has_fill", c_uint32), ("fill_rgba", c_float * 4),
                ("has_stroke", c_uint32), ("stroke_rgba", c_float * 4), ("stroke_width", c_float)]


class _OverlayImage(ctypes.Structure):
    #: CadaclysmViewOverlayImage, cadaclysm_view.h 1.24.
    _fields_ = [("size", c_uint32), ("anchor", c_uint32), ("rgba", POINTER(ctypes.c_uint8)), ("width", c_uint32),
                ("height", c_uint32), ("offset", c_float * 2), ("extent", c_float * 2), ("opacity", c_float),
                ("order", ctypes.c_int32)]


class _Program(ctypes.Structure):
    #: CadaclysmViewProgram, cadaclysm_view.h 1.7.
    _fields_ = [("size", c_uint32), ("tool_number", c_uint32), ("tool_shape", c_uint32),
                ("tool_diameter", c_double), ("tool_flute_length", c_double), ("tool_angle", c_double),
                ("tool_corner_radius", c_double), ("gcode", c_char_p)]


class _Machining(ctypes.Structure):
    #: CadaclysmViewMachining, cadaclysm_view.h 1.7.
    _fields_ = [("size", c_uint32), ("program_count", c_uint32), ("programs", POINTER(_Program)),
                ("stock_min", c_double * 3), ("stock_max", c_double * 3),
                ("part_positions", POINTER(c_float)), ("part_indices", POINTER(c_uint32)),
                ("part_vertex_count", c_uint32), ("part_index_count", c_uint32),
                ("cell", c_double), ("tolerance", c_double), ("skin", c_double), ("rapid_rate", c_double),
                ("skin_set", c_uint32)]


class _MachiningInfo(ctypes.Structure):
    #: CadaclysmViewMachiningInfo, cadaclysm_view.h 1.7.
    _fields_ = [("size", c_uint32), ("moves", c_uint32), ("move", c_uint32), ("nx", c_uint32), ("ny", c_uint32),
                ("cell", c_float), ("min", c_float * 2), ("cycle_time", c_double)]


class _Stats(ctypes.Structure):
    #: CadaclysmViewStats, cadaclysm_view.h 1.25: 40 bytes, padded explicitly.
    _fields_ = [("size", c_uint32), ("pad0", c_uint32), ("frames_drawn", ctypes.c_uint64),
                ("last_frame_ms", c_float), ("last_gpu_ms", c_float), ("triangles", ctypes.c_uint64),
                ("draw_calls", c_uint32), ("pad1", c_uint32)]


class _InputEvent(ctypes.Structure):
    #: CadaclysmViewInputEvent, cadaclysm_view.h 1.36: 440 bytes, padded explicitly (1.26's 272, the
    #: snap frozen at its 1.22 layout, then 1.30's tail: the pick's segment and distance, the snap's
    #: label, lock and guides; 1.36 adds the pick t).
    _fields_ = [("size", c_uint32), ("kind", c_uint32), ("time_ms", c_double), ("x", c_float), ("y", c_float),
                ("wheel_y", c_float), ("button", c_uint32), ("modifiers", c_uint32), ("pointer", c_uint32),
                ("pointer_id", c_uint32), ("width", c_uint32), ("height", c_uint32), ("repeat", c_uint32),
                ("dropped", c_uint32), ("pad0", c_uint32), ("key", ctypes.c_char * 32), ("pick", _EventPick),
                ("snap", _EventSnap), ("camera", _Camera), ("pick_viewport_label", ctypes.c_int32),
                ("pick_segment", c_uint32), ("pick_distance_px", c_float), ("snap_label", ctypes.c_char * 32),
                ("snap_locked", c_uint32), ("snap_locked_angle", c_float), ("snap_guide_count", c_uint32),
                ("pad1", c_uint32), ("snap_guides", c_double * 12),
                ("pick_has_t", c_uint32), ("pad2", c_uint32), ("pick_t", c_double)]


class _AnimationBinding(ctypes.Structure):
    #: CadaclysmViewAnimationBinding, cadaclysm_view.h 1.27: 16 bytes on a 64-bit target.
    _fields_ = [("target", c_char_p), ("item", c_uint32), ("node", c_uint32)]


#: CADACLYSM_VIEW_ALL_NODES (1.27): a binding's node where it binds the item itself.
_ALL_NODES = 0xFFFFFFFF


@dataclasses.dataclass(frozen=True)
class AnimationBinding:
    """Where `View.play_animation` plays one target of a kernel `Animation`: `target` (the
    animation's target name) drives shown `item` (an `Item` or its id) -- the item whole, or with
    `node` (a `Node` or its index in the item's scene) that node and its subtree, rigidly.
    `(target, item)` and `(target, item, node)` tuples are taken in its place."""
    target: str
    item: Any
    node: Optional[Any] = None


class _KmsInfo(ctypes.Structure):
    #: CadaclysmViewKmsInfo, cadaclysm_view.h 1.19.
    _fields_ = [("size", c_uint32), ("path", c_uint32), ("modifier", ctypes.c_uint64), ("connector", c_uint32),
                ("width", c_uint32), ("height", c_uint32), ("refresh", c_uint32), ("fourcc", c_uint32),
                ("connector_name", ctypes.c_char * 32), ("card", ctypes.c_char * 64), ("adapter", ctypes.c_char * 128)]


class _ViewportCamera(ctypes.Structure):
    #: CadaclysmViewViewportCamera, cadaclysm_view.h 1.10.
    _fields_ = [("size", c_uint32), ("kind", c_uint32), ("rect", c_uint32 * 4), ("view", c_float * 16),
                ("projection", c_float * 16), ("eye", c_float * 3), ("target", c_float * 3), ("distance", c_float),
                ("yaw", c_float), ("pitch", c_float), ("orthographic", c_uint32), ("speed", c_float), ("radius", c_float),
                ("height", c_float), ("axis_view", c_float * 3), ("axis_right", c_float * 3), ("axis_up", c_float * 3)]


class _NativeLock(ctypes.Structure):
    #: CadaclysmViewNativeLock, cadaclysm_view.h 1.43: compushady's NativeLock.
    _fields_ = [("ctx", c_void_p), ("lock", c_void_p), ("unlock", c_void_p)]


class _NativeDevice(ctypes.Structure):
    #: CadaclysmViewNativeDevice, cadaclysm_view.h 1.43: compushady's NativeDevice, the 104 bytes of
    #: its `Device.export_native()`.
    _fields_ = [("version", c_uint32), ("backend", c_uint32), ("handles", ctypes.c_uint64 * 8),
                ("features", ctypes.c_uint64), ("queue_lock", _NativeLock)]


class _CompushadyResource(ctypes.Structure):
    #: compushady's NativeResource, the 40 bytes of its `Resource.export_native()`.
    _fields_ = [("version", c_uint32), ("handles", ctypes.c_uint64 * 2), ("offset", ctypes.c_uint64), ("state", c_uint32)]


class _NativeTexture(ctypes.Structure):
    #: CadaclysmViewNativeTexture, cadaclysm_view.h 1.43.
    _fields_ = [("version", c_uint32), ("state", c_uint32), ("handles", ctypes.c_uint64 * 2), ("offset", ctypes.c_uint64),
                ("width", c_uint32), ("height", c_uint32), ("layers", c_uint32), ("format", c_uint32)]


class _TargetShot(ctypes.Structure):
    #: CadaclysmViewTargetShot, cadaclysm_view.h 1.43.
    _fields_ = [("size", c_uint32), ("layer", c_uint32), ("colour", _NativeTexture), ("depth", _NativeTexture),
                ("rect", c_uint32 * 4), ("view", c_float * 16), ("projection", c_float * 16), ("eye", c_float * 3),
                ("layer_mask", c_uint32), ("has_background", c_uint32), ("background", c_float * 3)]


_NATIVE_VERSION = 1
#: Textures the view adopts and keeps without a reference of its own (cadaclysm_view.h: "until 16
#: others have been seen since"): the last this many a View drew into are kept alive here.
_ADOPTED_KEPT = 17
#: CADACLYSM_VIEW_NATIVE_STATE_*: where a texture is, and where every draw leaves it.
_NATIVE_STATES = {"common": 0, "render_target": 1, "depth_write": 2}
#: CADACLYSM_VIEW_FORMAT_*: DXGI numbers, as compushady.formats numbers them.
_NATIVE_FORMATS = (28, 29, 87, 91, 10, 24)
_D32_FLOAT = 40


def _native_bytes(obj, name: str, size: int) -> bytes:
    """`obj` as the `size` bytes of compushady's native struct: bytes as they are, or what its
    `export_native()` gives (a compushady Device or Resource)."""
    data = obj.export_native() if hasattr(obj, "export_native") else obj
    if not isinstance(data, (bytes, bytearray)) or len(data) != size:
        raise ViewError(f"{name}: {size} bytes of compushady's export_native(), or an object that has export_native()")
    return bytes(data)


def _native_texture(texture, name: str, state: str, width=None, height=None, format=None, layers: int = 1) -> _NativeTexture:
    """A CadaclysmViewNativeTexture of a compushady Texture2D (its own size and format), or of the
    40 bytes of a NativeResource with `width`, `height` and `format` given."""
    raw = _native_bytes(texture, name, ctypes.sizeof(_CompushadyResource))
    r = _CompushadyResource.from_buffer_copy(raw)
    t = _NativeTexture()
    t.version, t.handles[0], t.handles[1], t.offset = r.version, r.handles[0], r.handles[1], r.offset
    if state not in _NATIVE_STATES:
        raise ValueError(f"state {state!r}: one of {', '.join(_NATIVE_STATES)}")
    t.state = _NATIVE_STATES[state]
    t.width = int(width if width is not None else texture.width)
    t.height = int(height if height is not None else texture.height)
    t.format = int(format if format is not None else texture.format)
    t.layers = int(layers if layers is not None else getattr(texture, "slices", 1))
    return t


V = c_void_p
F = POINTER(c_float)

_SIGNATURES = {
    "cadaclysm_view_abi_version": (c_uint32, []),
    "cadaclysm_view_last_error": (c_char_p, []),
    "cadaclysm_view_name": (c_char_p, []),
    "cadaclysm_view_parse_colour": (c_bool, [c_char_p, F]),
    "cadaclysm_view_create": (V, [POINTER(_Window), POINTER(_Options)]),
    "cadaclysm_view_destroy": (None, [V]),
    "cadaclysm_view_pump": (c_uint32, [V, c_uint32]),
    "cadaclysm_view_run": (c_bool, [V, POINTER(_Camera), POINTER(_Pick)]),
    "cadaclysm_view_resize": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_needs_draw": (c_bool, [V]),
    "cadaclysm_view_draw": (c_bool, [V]),
    "cadaclysm_view_size": (c_bool, [V, POINTER(c_uint32), POINTER(c_uint32)]),
    "cadaclysm_view_image": (c_bool, [V, POINTER(ctypes.c_uint8), ctypes.c_size_t]),
    "cadaclysm_view_show": (c_uint32, [V, V]),
    "cadaclysm_view_remove": (c_bool, [V, c_uint32]),
    "cadaclysm_view_clear": (c_bool, [V]),
    "cadaclysm_view_item_count": (c_uint32, [V]),
    "cadaclysm_view_items": (c_uint32, [V, POINTER(c_uint32), c_uint32]),
    "cadaclysm_view_set_grid_style": (c_bool, [V, c_uint32, c_double, c_double, c_uint32]),
    "cadaclysm_view_set_surfaces": (c_bool, [V, c_uint32]),
    "cadaclysm_view_surfaces": (c_uint32, [V]),
    "cadaclysm_view_set_lighting": (c_bool, [V, c_uint32]),
    "cadaclysm_view_lighting": (c_uint32, [V]),
    "cadaclysm_view_set_textures": (c_bool, [V, c_bool]),
    "cadaclysm_view_textures": (c_bool, [V]),
    "cadaclysm_view_set_analysis": (c_bool, [V, POINTER(_Analysis)]),
    "cadaclysm_view_set_occluded_style": (c_bool, [V, POINTER(_OccludedStyle)]),
    "cadaclysm_view_set_snap": (c_bool, [V, POINTER(_SnapSettings)]),
    "cadaclysm_view_request_snap_in": (None, [V, c_uint32, c_uint32, c_uint32]),
    "cadaclysm_view_snap_result": (c_bool, [V, POINTER(_Snap)]),
    "cadaclysm_view_clear_snap": (None, [V]),
    "cadaclysm_view_set_work_plane": (c_bool, [V, POINTER(c_double), POINTER(c_double), POINTER(c_double), c_double]),
    "cadaclysm_view_clear_work_plane": (c_bool, [V]),
    "cadaclysm_view_occluded_style": (c_bool, [V, POINTER(_OccludedStyle)]),
    "cadaclysm_view_set_clip_plane": (c_bool, [V, c_uint32, POINTER(_ClipPlane)]),
    "cadaclysm_view_clip_plane": (c_bool, [V, c_uint32, POINTER(_ClipPlane)]),
    "cadaclysm_view_set_clip_mode": (c_bool, [V, c_uint32]),
    "cadaclysm_view_clip_mode": (c_uint32, [V]),
    "cadaclysm_view_set_viewport_clip_plane": (c_bool, [V, c_uint32, c_uint32, POINTER(_ClipPlane)]),
    "cadaclysm_view_viewport_clip_plane": (c_bool, [V, c_uint32, c_uint32, POINTER(_ClipPlane)]),
    "cadaclysm_view_set_viewport_clip_mode": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_viewport_clip_mode": (c_uint32, [V, c_uint32]),
    "cadaclysm_view_analysis": (c_bool, [V, POINTER(_Analysis)]),
    "cadaclysm_view_orbit": (None, [V, c_float, c_float]),
    "cadaclysm_view_pan": (None, [V, c_float, c_float]),
    "cadaclysm_view_zoom": (None, [V, c_float]),
    "cadaclysm_view_frame": (c_bool, [V, c_uint32]),
    "cadaclysm_view_standard": (c_bool, [V, c_uint32]),
    "cadaclysm_view_set_orthographic": (None, [V, c_bool]),
    "cadaclysm_view_set_layer": (c_bool, [V, c_uint32, c_bool]),
    "cadaclysm_view_set_background": (None, [V, F]),
    "cadaclysm_view_set_node_visible": (c_bool, [V, c_uint32, c_uint32, c_bool]),
    "cadaclysm_view_set_node_color": (c_bool, [V, c_uint32, c_uint32, F]),
    "cadaclysm_view_set_node_highlight": (c_bool, [V, c_uint32, c_uint32, F]),
    "cadaclysm_view_set_viewports": (c_bool, [V, POINTER(_Viewport), c_uint32]),
    "cadaclysm_view_request_pick": (None, [V, c_uint32, c_uint32]),
    "cadaclysm_view_request_pick_in": (None, [V, c_uint32, c_uint32, c_uint32]),
    "cadaclysm_view_pick_result": (c_bool, [V, POINTER(_Pick)]),
    "cadaclysm_view_frame_node": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_look": (None, [V, c_float, c_float]),
    "cadaclysm_view_dolly": (None, [V, c_float]),
    "cadaclysm_view_input": (c_uint32, [V, POINTER(_Event)]),
    "cadaclysm_view_show_mesh": (c_uint32, [V, POINTER(_Mesh)]),
    "cadaclysm_view_show_lines": (c_uint32, [V, F, c_uint32, F]),
    "cadaclysm_view_show_points": (c_uint32, [V, F, c_uint32, F, c_float]),
    "cadaclysm_view_show_curves": (c_uint32, [V, F, c_uint32, F]),
    "cadaclysm_view_show_nurbs": (c_uint32, [V, POINTER(c_uint32), POINTER(c_uint32), c_uint32, POINTER(c_double),
                                             POINTER(c_double), F]),
    "cadaclysm_view_show_profiles": (c_uint32, [V, POINTER(c_double), c_uint32, POINTER(c_uint32), POINTER(c_uint32),
                                                c_uint32, F]),
    "cadaclysm_view_show_image": (c_uint32, [V, POINTER(_Image)]),
    "cadaclysm_view_set_colour": (c_bool, [V, c_uint32, F]),
    "cadaclysm_view_set_xray": (c_bool, [V, c_uint32, c_bool]),
    "cadaclysm_view_set_occluded": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_set_item_layer": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_set_item_line_colour": (c_bool, [V, c_uint32, c_uint32, POINTER(c_float)]),
    "cadaclysm_view_set_line_colour": (c_bool, [V, c_uint32, POINTER(c_float), c_uint32]),
    "cadaclysm_view_line_colour": (c_bool, [V, c_uint32, POINTER(c_float), POINTER(c_uint32)]),
    "cadaclysm_view_set_user_layer": (c_bool, [V, c_uint32, c_bool]),
    "cadaclysm_view_set_finish": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_set_face_colours": (c_bool, [V, c_uint32, POINTER(c_uint32), F, c_uint32]),
    "cadaclysm_view_set_placement": (c_bool, [V, c_uint32, POINTER(c_double)]),
    "cadaclysm_view_set_node_transforms": (c_bool, [V, c_uint32, POINTER(c_double), c_uint32]),
    "cadaclysm_view_set_lod": (c_bool, [V, POINTER(_Lod)]),
    "cadaclysm_view_wake_ms": (c_uint32, [V]),
    "cadaclysm_view_show_solid": (c_uint32, [V, V, c_double, F]),
    "cadaclysm_view_show_solid_faces": (c_uint32, [V, V, c_double, F, c_uint32, c_float, POINTER(c_uint32), c_uint32]),
    "cadaclysm_view_load_font": (c_uint32, [POINTER(ctypes.c_uint8), ctypes.c_size_t]),
    "cadaclysm_view_show_text": (c_uint32, [V, POINTER(_Text)]),
    "cadaclysm_view_set_text": (c_bool, [V, c_uint32, c_char_p]),
    "cadaclysm_view_show_overlay": (c_uint32, [V, POINTER(_Overlay)]),
    "cadaclysm_view_show_overlay_image": (c_uint32, [V, POINTER(_OverlayImage)]),
    "cadaclysm_view_move_overlay": (c_bool, [V, c_uint32, c_uint32, c_float, c_float]),
    "cadaclysm_view_stats": (c_bool, [V, POINTER(_Stats)]),
    "cadaclysm_view_next_event": (c_bool, [V, POINTER(_InputEvent)]),
    "cadaclysm_view_close": (c_bool, [V]),
    "cadaclysm_view_show_machining": (c_uint32, [V, POINTER(_Machining)]),
    "cadaclysm_view_machining_seek": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_machining_colour_by": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_machining_overlays": (c_bool, [V, c_uint32, c_bool, c_bool]),
    "cadaclysm_view_machining_info": (c_bool, [V, c_uint32, POINTER(_MachiningInfo)]),
    "cadaclysm_view_machining_heights": (c_bool, [V, c_uint32, F, ctypes.c_size_t]),
    "cadaclysm_view_timeline_play": (c_bool, [V, c_double]),
    "cadaclysm_view_timeline_pause": (c_bool, [V]),
    "cadaclysm_view_timeline_seek": (c_bool, [V, c_double]),
    "cadaclysm_view_timeline_set_loop": (c_bool, [V, c_bool]),
    "cadaclysm_view_timeline_time": (c_double, [V]),
    "cadaclysm_view_timeline_duration": (c_double, [V]),
    "cadaclysm_view_timeline_playing": (c_bool, [V]),
    "cadaclysm_view_timeline_status": (ctypes.c_size_t, [V, c_char_p, ctypes.c_size_t]),
    "cadaclysm_view_set_double_click_frames": (None, [V, c_bool]),
    "cadaclysm_view_focus": (c_bool, [V, F]),
    "cadaclysm_view_navigation": (c_uint32, [V]),
    "cadaclysm_view_viewport_camera": (c_bool, [V, c_uint32, POINTER(_ViewportCamera)]),
    "cadaclysm_view_create_on_native": (V, [POINTER(_NativeDevice), c_uint32, c_uint32, POINTER(_Options)]),
    "cadaclysm_view_draw_into_native": (c_bool, [V, POINTER(_TargetShot), c_uint32]),
    "cadaclysm_view_set_viewport_camera": (c_bool, [V, c_uint32, POINTER(_ViewportCamera)]),
    "cadaclysm_view_set_viewport_rects": (c_bool, [V, POINTER(c_uint32), c_uint32]),
    "cadaclysm_view_aim": (c_bool, [V, c_uint32, F, F]),
    "cadaclysm_view_set_pivot": (c_bool, [V, c_uint32, F]),
    "cadaclysm_view_set_tap": (c_bool, [V, c_float, c_double]),
    "cadaclysm_view_orbit_in": (None, [V, c_uint32, c_float, c_float]),
    "cadaclysm_view_pan_in": (None, [V, c_uint32, c_float, c_float]),
    "cadaclysm_view_zoom_in": (None, [V, c_uint32, c_float]),
    "cadaclysm_view_look_in": (None, [V, c_uint32, c_float, c_float]),
    "cadaclysm_view_dolly_in": (None, [V, c_uint32, c_float]),
    "cadaclysm_view_frame_in": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_standard_in": (c_bool, [V, c_uint32, c_uint32]),
    "cadaclysm_view_kms_info": (c_bool, [V, POINTER(_KmsInfo)]),
    "cadaclysm_view_kms_probe": (c_bool, [POINTER(_Window), POINTER(_KmsInfo)]),
    "cadaclysm_view_set_item_visible": (c_bool, [V, c_uint32, c_bool]),
    "cadaclysm_view_set_node_ghosts": (c_bool, [V, c_uint32, POINTER(c_uint32), c_uint32]),
    "cadaclysm_view_set_line_style": (c_bool, [V, c_uint32, c_float, c_float]),
    "cadaclysm_view_set_point_style": (c_bool, [V, c_uint32, c_uint32, c_bool]),
    "cadaclysm_view_set_point_states": (c_bool, [V, c_uint32, POINTER(ctypes.c_uint8), ctypes.c_size_t]),
    "cadaclysm_view_set_point_state_colours": (None, [V, POINTER(c_float), POINTER(c_float), POINTER(c_float)]),
    "cadaclysm_view_set_viewport_label": (c_bool, [V, c_uint32, c_char_p, POINTER(c_float)]),
    "cadaclysm_view_set_viewport_border": (c_bool, [V, c_uint32, POINTER(c_float)]),
    "cadaclysm_view_set_on_top": (c_bool, [V, c_uint32, c_bool]),
    "cadaclysm_view_set_lines": (c_bool, [V, c_uint32, POINTER(c_float), c_size_t]),
    "cadaclysm_view_set_curves": (c_bool, [V, c_uint32, POINTER(c_float), c_size_t]),
    "cadaclysm_view_set_points": (c_bool, [V, c_uint32, POINTER(c_float), c_size_t]),
    "cadaclysm_view_set_mesh_positions": (c_bool, [V, c_uint32, POINTER(c_float), POINTER(c_float), c_size_t]),
    "cadaclysm_view_show_glyphs": (c_uint32, [V, POINTER(c_float), POINTER(c_float), c_size_t, c_uint32, c_float, POINTER(c_float)]),
    "cadaclysm_view_set_pick_aperture": (c_bool, [V, c_float]),
    "cadaclysm_view_pick_rect": (c_size_t, [V, c_uint32, c_float, c_float, c_float, c_float, c_bool, POINTER(_RectHit), c_size_t]),
    "cadaclysm_view_set_snap_points": (c_bool, [V, c_uint32, POINTER(c_float), c_size_t, c_char_p]),
    "cadaclysm_view_set_snap_base": (c_bool, [V, POINTER(c_float), c_float]),
    "cadaclysm_view_play_animation": (c_uint32, [V, V, POINTER(_AnimationBinding), c_uint32]),
    "cadaclysm_view_timeline_remove": (c_bool, [V, c_uint32]),
    "cadaclysm_view_show_pmi": (c_uint32, [V, c_uint32, F]),
    "cadaclysm_view_hide_pmi": (c_bool, [V, c_uint32]),
    "cadaclysm_view_pmi_at": (c_uint32, [V, c_uint32, c_uint32, POINTER(c_uint32)]),
    "cadaclysm_view_set_pmi_highlight": (c_bool, [V, c_uint32, c_uint32, F]),
    "cadaclysm_view_show_instances": (c_uint32, [V, c_uint32, POINTER(c_double), c_uint32, F]),
    "cadaclysm_view_set_instances": (c_bool, [V, c_uint32, POINTER(c_double), c_uint32, F]),
    "cadaclysm_view_instance_count": (ctypes.c_int64, [V, c_uint32]),
    "cadaclysm_view_set_look": (c_bool, [V, c_uint32, c_uint32, c_float]),
    "cadaclysm_view_show_decal": (c_uint32, [V, c_uint32, POINTER(_Decal)]),
    "cadaclysm_view_look_at": (c_bool, [V, c_uint32, POINTER(c_double), POINTER(c_double), POINTER(c_float)]),
    "cadaclysm_view_looking_at": (c_bool, [V, c_uint32, POINTER(c_double), POINTER(c_double), POINTER(c_float)]),
    "cadaclysm_view_set_material": (c_bool, [V, c_uint32, c_char_p, c_char_p, c_char_p]),
    "cadaclysm_view_set_material_value": (c_bool, [V, c_uint32, c_char_p, F, c_uint32]),
    "cadaclysm_view_set_material_texture": (c_bool, [V, c_uint32, c_char_p, POINTER(ctypes.c_uint8), c_size_t]),
    "cadaclysm_view_set_samples": (c_bool, [V, c_uint32]),
    "cadaclysm_view_samples": (c_uint32, [V]),
    "cadaclysm_view_set_line_width": (c_bool, [V, c_uint32, c_float]),
    "cadaclysm_view_project_in": (c_bool, [V, c_uint32, POINTER(c_double), POINTER(c_double)]),
    "cadaclysm_view_show_fe_mesh": (c_uint32, [V, POINTER(_FeMesh), F]),
    "cadaclysm_view_ramp_colour": (c_bool, [c_uint32, c_float, c_float, c_float, F]),
    "cadaclysm_view_show_colour_scale": (c_uint32, [V, POINTER(_ColourScale)]),
    "cadaclysm_view_show_fe_vectors": (c_uint32, [V, POINTER(_FeVectors), F]),
    "cadaclysm_view_fe_pick": (c_bool, [V, c_uint32, F, POINTER(_FePick)]),
    "cadaclysm_view_show_view_cube": (c_uint32, [V, POINTER(_Orientation)]),
    "cadaclysm_view_show_trihedron": (c_uint32, [V, POINTER(_Orientation)]),
    "cadaclysm_view_aim_cube_face": (c_bool, [V, c_uint32]),
}

_TOOL_SHAPES = {"flat": 0, "ball": 1, "drill": 2, "vbit": 3, "bullnose": 4}
#: CadaclysmViewKmsInfo.path (1.19).
_KMS_PATHS = {1: "gbm", 2: "gpu", 3: "copy"}
_COLOUR_BY = {"height": 0, "tool": 1, "deviation": 2}


class Library:
    """A loaded view library."""

    path: Optional[str]
    name: str

    def __init__(self, library: Any, path: Optional[str] = None):
        self._library, self.path = library, path
        version = library.cadaclysm_view_abi_version()
        major, minor = version >> 16, version & 0xFFFF
        if major != ABI_MAJOR or minor < ABI_MINOR:
            raise ViewError(f"{path or library}: view ABI {major}.{minor}, this SDK needs "
                             f"{ABI_MAJOR}.{ABI_MINOR} or a later {ABI_MAJOR}.x")
        self.name = _text(library.cadaclysm_view_name())

    @property
    def kind(self) -> str:
        """"gpu" (cadaclysm_view, which drew through wgpu before compushady and answered "wgpu"),
        "terminal" (cadaclysm_terminal), or "other" (a library of your own)."""
        if self.name.startswith("cadaclysm-view "):
            return "gpu"
        return "terminal" if self.name.startswith("cadaclysm-terminal ") else "other"

    def __repr__(self) -> str:
        return f"<Library {self.name}>"


_current = None


def _text(raw) -> str:
    return raw.decode("utf-8", "replace") if isinstance(raw, bytes) else str(raw or "")


def _load(path) -> Library:
    try:
        library = ctypes.CDLL(str(path))
    except OSError as e:
        raise ViewError(f"{path}: could not load the view library: {e}") from None
    # The ABI version first: a real 1.2 library has every symbol here except
    # `cadaclysm_view_name` (added in 1.3), so binding in table order would raise "not a
    # view library" for it instead of the ABI message. Checking the version before
    # binding the rest reports the true reason.
    try:
        abi_version = library.cadaclysm_view_abi_version
    except AttributeError:
        raise ViewError(f"{path}: not a view library (no cadaclysm_view_abi_version)") from None
    abi_version.restype, abi_version.argtypes = _SIGNATURES["cadaclysm_view_abi_version"]
    version = abi_version()
    major, minor = version >> 16, version & 0xFFFF
    if major != ABI_MAJOR or minor < ABI_MINOR:
        raise ViewError(f"{path}: view ABI {major}.{minor}, this SDK needs "
                         f"{ABI_MAJOR}.{ABI_MINOR} or a later {ABI_MAJOR}.x")
    for name, (restype, argtypes) in _SIGNATURES.items():
        try:
            function = getattr(library, name)
        except AttributeError:
            raise ViewError(f"{path}: not a view library (no {name})") from None
        function.restype, function.argtypes = restype, argtypes
    return Library(library, str(path))


def _library_file(stem: str) -> str:
    if sys.platform == "win32":
        return f"{stem}.dll"
    return f"lib{stem}.dylib" if sys.platform == "darwin" else f"lib{stem}.so"


def gpu_library_path() -> Path:
    """Where `cadaclysm_view` (the GPU library) is: CADACLYSM_VIEW_LIBRARY (the library, or a
    directory holding it; authoritative), beside this module, its parent (the wheel's package),
    then `lib/`, `target/release/` or `target/debug/` in an ancestor (a checkout)."""
    from pathlib import Path

    name = _library_file("cadaclysm_view")
    override = os.environ.get("CADACLYSM_VIEW_LIBRARY")
    if override:
        candidate = Path(override) / name if Path(override).is_dir() else Path(override)
        if candidate.is_file():
            return candidate
        raise ViewError(f"CADACLYSM_VIEW_LIBRARY={override} names nothing that exists")
    here = Path(__file__).resolve().parent
    candidates = [here / name, here.parent / name]
    for folder in (here, *here.parents):
        candidates += [folder / "lib" / name, folder / "target" / "release" / name, folder / "target" / "debug" / name]
    for c in candidates:
        if c.is_file():
            return c
    searched = ", ".join(str(c) for c in candidates)
    error = ViewError(f"no view library: {name} was not found (searched: {searched}) "
                      "-- reinstall cadaclysm, set CADACLYSM_VIEW_LIBRARY to it, or use('terminal')")
    error.searched = searched  # not found by the search: the default may fall back (_default)
    raise error


wgpu_library_path = gpu_library_path  # its name before the GPU library drew through compushady


#: `use`'s words for the GPU library: "gpu", and "wgpu", its name before it drew through compushady.
_GPU_WORDS = ("gpu", "wgpu")


def _resolve(word):
    """A path for `use`'s argument: the words, else the path itself."""
    if word == "terminal":
        path = _bundled()
        if not path:
            raise _no_library("nothing")
        return path
    if word in _GPU_WORDS:
        return gpu_library_path()
    return word


def use(library: Union[str, os.PathLike[str], Any]) -> Library:
    """Draw with `library` from now on, with no fallback: "gpu" (cadaclysm_view, a GPU window; "wgpu"
    too), "terminal", a path to a view library, or (tests) an object with the contract's functions.
    Nothing chosen, the GPU library is the default and falls back to the terminal where it cannot
    open a window (see the module docstring)."""
    global _current, _defaulted
    if isinstance(library, (str, os.PathLike)):
        _current = _load(_resolve(library) if library in ("terminal", *_GPU_WORDS) else library)
    else:
        _current = Library(library)
    _defaulted = False
    return _current


def _no_library(searched: str) -> ViewError:
    error = ViewError(f"no view library: the terminal library was not found (searched: {searched}) "
                      "-- reinstall cadaclysm, set CADACLYSM_TERMINAL_LIBRARY to the library, "
                      "or set CADACLYSM_VIEW")
    error.searched = searched  # not found by the search: the default may fall back (_default)
    return error


def _default(platform: str = "") -> Any:
    """The default library's path, when nothing was chosen and CADACLYSM_VIEW is unset: the GPU
    library where it is found, else the terminal, on every platform -- a GPU library that then
    opens no window falls back to the terminal at that window (`_fall_back`). Only a library the
    search did not find falls back here: a CADACLYSM_VIEW_LIBRARY or CADACLYSM_TERMINAL_LIBRARY
    naming nothing, or a library that will not import, raises. `platform` stands in for
    sys.platform (tests; the order no longer depends on it)."""
    order = ("gpu", "terminal")
    searched = []
    for word in order:
        try:
            return _resolve(word)
        except ViewError as e:
            if getattr(e, "searched", None) is None:
                raise
            searched.append(e.searched)
    raise ViewError(f"no view library: neither {_library_file('cadaclysm_view')} nor the terminal library was "
                    f"found (searched: {'; '.join(searched)}) -- reinstall cadaclysm, set CADACLYSM_VIEW_LIBRARY "
                    "or CADACLYSM_TERMINAL_LIBRARY to a library, or set CADACLYSM_VIEW")


def _bundled():
    """The terminal library shipped with the SDK.

    Only its absence is quiet about the cause: no terminal module, or a default search
    that found no library, raises the no-library message naming where it looked. A wrong
    CADACLYSM_TERMINAL_LIBRARY, or a library that is there and will not load, raises
    its own error -- those are not "no view library", they are a broken one.
    """
    try:
        try:
            from cadaclysm import terminal  # the wheel
        except ImportError as e:
            if e.name not in ("cadaclysm", "cadaclysm.terminal"):
                raise
            import cadaclysm_terminal as terminal  # a checkout
        return terminal.library_path()
    except ModuleNotFoundError as e:
        if e.name not in ("cadaclysm_terminal", "cadaclysm.terminal"):  # the latter: the wheel's shim
            raise
        raise _no_library("no cadaclysm.terminal or cadaclysm_terminal module is installed") from None
    except FileNotFoundError as e:
        searched = getattr(e, "searched", None)
        if searched is None:  # CADACLYSM_TERMINAL_LIBRARY named something that is not there
            raise ViewError(str(e)) from None
        raise _no_library(", ".join(str(c) for c in searched)) from None


def current() -> Library:
    """The view library `show`/`view` draw with (see the module docstring for the order)."""
    global _current, _defaulted
    if _current is None:
        if sys.platform == "emscripten":
            raise ViewError("in the notebook, draw with show(obj)")
        chosen = os.environ.get("CADACLYSM_VIEW")
        _current = _load(_resolve(chosen) if chosen else _default())
        _defaulted = not chosen
    return _current


_defaulted = False  # `_current` is the default library, not one `use()` or CADACLYSM_VIEW chose


def _fall_back(error: ViewError) -> Optional[Library]:
    """The terminal library, made the one in use, when the default GPU library could not open a
    window of its own (`error`, the create's): a window `show`/`view`/`View()` asked for. None --
    the caller raises `error` -- where the library was chosen (`use`, CADACLYSM_VIEW), is not the
    GPU one, or no terminal library is here. Said once on stderr: the picture moved to the terminal."""
    global _current, _defaulted
    if not _defaulted or _current is None or _current.kind != "gpu":
        return None
    try:
        terminal = _load(_resolve("terminal"))
    except ViewError:
        return None
    print(f"cadaclysm.view: no window here ({error}); drawing in the terminal "
          "-- cadaclysm.view.use(\"gpu\") makes this an error instead", file=sys.stderr)
    _current, _defaulted = terminal, False
    return terminal


_said_terminal = False


def _say_terminal(refused: str) -> None:
    """Once on stderr: the GPU library opened no window (`refused`, why) and prints to the terminal."""
    global _said_terminal
    if not _said_terminal:
        print(f"cadaclysm.view: no window here ({refused}); the GPU's picture goes to the terminal "
              "-- CADACLYSM_VIEW_TERMINAL=0 makes this an error instead", file=sys.stderr)
        _said_terminal = True


def _reset() -> None:
    """Forget the view library in use, and every window-keeping state Task 6 adds
    (`_hook`, `_windows`, `_shared`, `_atexit_registered`, `_repl_function`): tests
    must pass whatever order they run in, so nothing of this module's own leaks between
    them (P12)."""
    global _current, _defaulted, _hook, _repl_function, _atexit_registered, _shared, _said_terminal
    _said_terminal = False
    _remove_hook()   # a REPL/IPython/Jupyter hook a test installed must not outlive it
    _current, _defaulted = None, False
    _hook = None
    _repl_function = None
    _atexit_registered = False
    _shared = None
    _windows.clear()


def options(default_view: Union[str, Tuple[float, float]], view: Union[str, Tuple[float, float], None] = None,
            az: Optional[float] = None, el: Optional[float] = None, zoom: Optional[float] = None,
            up: Optional[str] = None, edges: bool = True, width: Optional[int] = None,
            height: Optional[int] = None, hint: Optional[str] = None, default_up: str = "z") -> Dict[str, Any]:
    """The common keywords as the contract's fields."""
    name = view or default_view
    if isinstance(name, str):
        if name not in VIEWS:
            raise ValueError(f"view {name!r}: one of {', '.join(VIEWS)}")
        base_az, base_el = VIEWS[name]
    else:
        base_az, base_el = name
    width, height = int(width or 0), int(height or 0)
    if width < 0 or height < 0:
        raise ValueError(f"width={width}, height={height}: a size is pixels, 0 or more (0 = the library decides)")
    up = (up or default_up).lower()
    if up not in ("y", "z"):
        raise ValueError(f"up {up!r}: 'y' or 'z'")
    return {"up": 1 if up == "y" else 0,
            "azimuth": float(base_az if az is None else az),
            "elevation": float(base_el if el is None else el),
            "zoom": math.nan if zoom is None else float(zoom),
            "width": width, "height": height,
            "flags": 0 if edges else NO_EDGES, "hint": hint}


def _deref(p):
    """The structure behind a structure, a `ctypes.byref()` or a `POINTER`."""
    if hasattr(p, "_obj"):  # ctypes.byref(...)
        return p._obj
    if hasattr(p, "contents"):  # a POINTER
        return p.contents
    return p


def _floats(a):
    import numpy as np

    a = np.ascontiguousarray(a, dtype=np.float32).reshape(-1)
    return a, a.ctypes.data_as(POINTER(c_float))


def _matrix(m):
    """A column-major 4x4 as 16 doubles; a short `m` raises before building the array (a
    ctypes fixed array silently zero-pads a short initializer instead of refusing it)."""
    if m is None:
        return None
    values = [float(v) for v in m]
    if len(values) != 16:
        raise ValueError(f"16 numbers, not {len(values)}")
    return (c_double * 16)(*values)


def _colour(value: Colour, lib: Any = None) -> List[float]:
    """A colour's numbers: text read by the library's `cadaclysm_view_parse_colour` (three, in
    0..1; ValueError naming the text where it is not a colour), anything else as given, each a
    float. `lib` is the loaded library (`View._lib`); None: the one in use."""
    if isinstance(value, str):
        lib = current()._library if lib is None else lib
        out = (c_float * 3)()
        if not lib.cadaclysm_view_parse_colour(value.encode("utf-8"), out):
            raise ValueError(_text(lib.cadaclysm_view_last_error()) or f"colour {value!r}")
        return list(out)
    return [float(x) for x in value]


def _text_bytes(text: str) -> bytes:
    """`text` as the C string `show_text`/`set_text` take: UTF-8, NUL-terminated by ctypes --
    so a NUL inside it would cut the string short there, silently. ValueError instead, as the
    Rust SDK refuses it."""
    if "\0" in text:
        raise ValueError(f"text {text!r}: a NUL character cannot be shown (the C string ends there)")
    return text.encode("utf-8")


def load_font(font: Union[bytes, str, "os.PathLike[str]"]) -> int:
    """A font for every view of the library in use, from TTF/OTF bytes or a file; its id
    for `View.show_text(font=)`. 0 is the bundled font and needs no loading."""
    from pathlib import Path

    data = bytes(font) if isinstance(font, (bytes, bytearray)) else Path(font).read_bytes()
    lib = current()._library
    buffer = (ctypes.c_uint8 * len(data)).from_buffer_copy(data)
    font_id = lib.cadaclysm_view_load_font(buffer, len(data))
    if not font_id:
        raise ValueError(_text(lib.cadaclysm_view_last_error()) or "load_font: refused")
    return int(font_id)


def _ramp(ramp: str, name: str) -> int:
    """A ramp's `CADACLYSM_VIEW_RAMP_*` code by name (`RAMPS`)."""
    key = ramp.replace("_", "-") if isinstance(ramp, str) else ramp
    if key not in RAMPS:
        raise ValueError(f"{name}: ramp {ramp!r}: one of {', '.join(k for k in RAMPS if k != 'gray')}")
    return RAMPS[key]


def ramp_colour(value: float, low: float, high: float, ramp: str = "rainbow") -> Tuple[float, float, float]:
    """The colour (three floats in 0..1) `value` takes on `ramp` ("rainbow", "viridis", "grey",
    "cool-warm") from `low`, the ramp's start, to `high`, its end -- what `View.show_fe_mesh`
    paints a node of that value (view ABI 1.45). Past the range clamped, NaN grey, `low ==
    high` the ramp's middle. ValueError for an unknown ramp or a range not finite or reversed."""
    code = _ramp(ramp, "ramp_colour")
    lib = current()._library
    out = (c_float * 3)()
    if not lib.cadaclysm_view_ramp_colour(code, float(low), float(high), float(value), out):
        raise ValueError(_text(lib.cadaclysm_view_last_error()) or "ramp_colour: refused")
    return (out[0], out[1], out[2])


def _rgb3(rgb: Optional[Colour], lib: Any = None):
    if rgb is None:
        return None
    array = _f32(_colour(rgb, lib), 3)
    return array, ctypes.cast(array, POINTER(c_float))


def _on_a_terminal(library: Library) -> None:
    """Refuse, for the terminal library, a process whose output is not a terminal's.

    Jupyter's kernel and IDLE replace `sys.stdout` with an object that is not file
    descriptor 1, so the escape codes would go past it into the kernel's or IDLE's own
    stdout. A redirected script (`python x.py > out.six`) keeps fd 1 and still writes the
    picture. Other libraries -- a window, say -- are not the terminal's business here.
    """
    if not library.name.startswith("cadaclysm-terminal "):
        return
    if "ipykernel" in sys.modules:
        where = "this is a Jupyter kernel, which is not one"
    else:
        try:
            fd = sys.stdout.fileno()
        except Exception:
            fd = None
        if fd == 1:
            return
        where = "sys.stdout here is not the process's standard output (IDLE, pythonw, a captured stream)"
    raise ViewError(f"the terminal library draws on a terminal: {where} -- run the script from a terminal "
                     "(redirecting its output to a file works too), or select another view library")


def _aim(lib, v, opts) -> None:
    """The camera the options ask for: the top view straight down the up axis
    (`standard`), any other angle an orbit from the front (az -π/2, el 0), then the fit.
    The zoom (`_zoom`) is a separate step, applied by the caller after whichever framing
    -- this one's `frame(0)`, or (for a `Node`) `item.frame_node()` -- runs last, since
    framing resets the distance zoom sets."""
    az, el = opts["azimuth"], opts["elevation"]
    if el >= math.pi / 2 - 1e-9 and abs(az + math.pi / 2) < 1e-9:
        lib.cadaclysm_view_standard(v, _STANDARD_TOP)
    else:
        lib.cadaclysm_view_standard(v, _STANDARD_FRONT)
        dx = -(az + math.pi / 2) / _RADIANS_PER_PIXEL   # the view's yaw is az + π/2; a drag right turns it back
        dy = el / _RADIANS_PER_PIXEL
        if dx or dy:
            lib.cadaclysm_view_orbit(v, dx, dy)
    lib.cadaclysm_view_frame(v, 0)


def _zoom(lib, v, opts) -> None:
    """The zoom the options ask for -- a multiple of the fit, as wheel steps. Must run
    after the last framing step (`_aim`'s `frame(0)`, or a `Node`'s `frame_node()`)."""
    zoom = opts["zoom"]
    if not math.isnan(zoom) and zoom > 0:
        lib.cadaclysm_view_zoom(v, math.log(zoom) / -math.log(_ZOOM_PER_STEP))


def _pick_dict(pick: Any, label: Optional[int] = None, segment: Optional[int] = None,
               distance: Optional[float] = None, t: Optional[float] = None,
               has_t: Optional[bool] = None) -> "Pick":
    """A hit as the dict every pick answer carries: the item, node and face, `clicks` (2 for a
    double click, else 1) and `point` -- where the ray met the model, in the coordinates the
    items were shown in, or None where the library read no depth (no hit to place, a
    machining stock, the terminal library) -- and `viewport_label`: the viewport whose label
    was hit (`item` 0), else None; and, 1.30, `segment` (a line's segment, a curve's Bezier, a
    solid's kernel edge; None for a face or a point) and `distance_px`; and, 1.36, `t` (a NURBS
    curve hit's parameter, else None). `label`, `segment`, `distance`, `t` and `has_t` are an
    event pick's, which carries them in the event's tail."""
    raw = pick.viewport_label if label is None else label
    seg = pick.segment if segment is None else segment
    if has_t is None:
        has_t, t = pick.has_t, pick.t
    return {"item": pick.item, "node": pick.node, "face": pick.face, "clicks": pick.clicks,
            "point": tuple(pick.point) if pick.has_point else None, "overlay": bool(pick.overlay),
            "viewport_label": None if raw < 0 else raw,
            "segment": None if seg == _SNAP_NONE else seg,
            "distance_px": pick.distance_px if distance is None else distance,
            "t": float(t) if has_t else None}


def _event_dict(e: _InputEvent, y_up: bool) -> Dict[str, Any]:
    """A `CadaclysmViewInputEvent` as the dict `View.next_event` returns (see there)."""
    kind = _INPUT_EVENTS.get(e.kind, str(e.kind))
    out: Dict[str, Any] = {"type": kind, "time_ms": e.time_ms, "dropped": e.dropped}
    mods = {name: bool(e.modifiers & bit) for name, bit in _MODS.items()}
    if kind.startswith("pointer_"):
        pointer = next((name for name, code in _POINTERS.items() if code == e.pointer), str(e.pointer))
        out.update(x=e.x, y=e.y, button=e.button, pointer=pointer, pointer_id=e.pointer_id, **mods)
    elif kind == "wheel":
        out.update(x=e.x, y=e.y, wheel_y=e.wheel_y, **mods)
    elif kind in ("key_down", "key_up"):
        out.update(key=e.key.decode("utf-8", "replace"), repeat=bool(e.repeat), **mods)
    elif kind == "resize":
        out.update(width=e.width, height=e.height)
    elif kind == "pick":
        out["pick"] = (_pick_dict(e.pick, e.pick_viewport_label, e.pick_segment, e.pick_distance_px,
                              e.pick_t, bool(e.pick_has_t))
                       if e.pick.item or e.pick_viewport_label >= 0 else None)
    elif kind == "snap":
        out["snap"] = _snap_dict(e.snap, tail=e) if e.snap.kind else None
    elif kind == "close":
        out["camera"] = _camera(e.camera, _Pick(), y_up)
    return out


def _anchor(anchor: str) -> int:
    """An overlay's anchor by name -- "top-left", "top", "top-right", "left", "centre",
    "right", "bottom-left", "bottom", "bottom-right" ("_" for "-" and "center" taken too) --
    as its `CADACLYSM_VIEW_ALIGN_*` code."""
    key = anchor.replace("_", "-") if isinstance(anchor, str) else anchor
    if key not in _ALIGN:
        raise ValueError(f"anchor {anchor!r}: one of {', '.join(k for k in _ALIGN if k != 'center')}")
    return _ALIGN[key]


def _fe_kind(kind: str) -> str:
    if kind not in FE_KINDS:
        raise ValueError(f"show_fe_mesh: element kind {kind!r}: one of {', '.join(FE_KINDS)}")
    return kind


def _anchor_name(code: int) -> str:
    return next(name for name, c in _ALIGN.items() if c == code)


def _snap_dict(snap: Any, tail: Any = None) -> "Snap":
    """A snap's answer as the dict `View.snap` and `View.last_snap` return (see `Snap`); `tail`
    is the input event whose `snap_*` fields carry what its frozen 1.22 snap lacks."""
    get = (lambda f: getattr(snap, f)) if tail is None else (lambda f: getattr(tail, "snap_" + f))
    kind = next((name for name, bit in _SNAP_KINDS.items() if bit == snap.kind), str(snap.kind))
    raw = get("guides")
    guides = [(tuple(raw[6 * g:6 * g + 3]), tuple(raw[6 * g + 3:6 * g + 6])) for g in range(min(get("guide_count"), 2))]
    return {"kind": kind, "point": tuple(snap.point), "item": snap.item, "node": snap.node, "face": snap.face,
            "edge": None if snap.edge == _SNAP_NONE else snap.edge, "tangent": tuple(snap.tangent),
            "axis": tuple(snap.axis), "radius": snap.radius, "distance_px": snap.distance_px, "clicks": snap.clicks,
            "label": get("label").decode("utf-8", "replace"),
            "locked_angle": get("locked_angle") if get("locked") else None, "guides": guides}


def _camera(cam: _Camera, pick: _Pick, y_up: bool) -> dict:
    """What `run` handed back, with the azimuth and elevation `show(az=, el=)` takes:
    the eye's direction from the target in the drawing's Z-up orbit frame.

    At either pole the eye sits directly over (or under) the target, so that direction
    is exactly zero (and, at `pitch = +-PI/2` in f32, the library's own eye/target may
    already have rounded it away entirely) -- `atan2` on it would return an arbitrary
    angle, breaking the round trip through `announce()`/`show(az=, el=)` for a top or
    bottom view. There the azimuth instead comes from the up vector, which stays well
    defined at the pole (`Camera::basis` builds it from `yaw` alone): the eye's
    horizontal direction there is `-up` for the north pole and `+up` for the south
    one -- the camera looks along `-up`/`+up` respectively once pitch is +-90."""
    eye, target, up = tuple(cam.eye), tuple(cam.target), tuple(cam.up)
    d = [e - t for e, t in zip(eye, target)]
    up_o = up
    if y_up:
        d = [d[0], -d[2], d[1]]      # cadaclysm_view::camera::to_orbit
        up_o = (up[0], -up[2], up[1])
    length = math.sqrt(sum(c * c for c in d)) or 1.0
    d = [c / length for c in d]
    if math.hypot(d[0], d[1]) < 1e-4:
        sign = -1.0 if d[2] < 0.0 else 1.0
        azimuth = math.atan2(-sign * up_o[1], -sign * up_o[0])
    else:
        azimuth = math.atan2(d[1], d[0])
    elevation = math.asin(max(-1.0, min(1.0, d[2])))
    return {"eye": eye, "target": target, "up": up, "orthographic": bool(cam.orthographic),
            "azimuth": azimuth, "elevation": elevation,
            "pick": _pick_dict(pick) if pick.item or pick.viewport_label >= 0 else None}


_shared = None   # the one window `obj.show()` draws into, on the GPU library


@contextlib.contextmanager
def _hint(hint):
    """`hint=` ("sixel", "kitty", "blocks") as CADACLYSM_TERMINAL_GRAPHICS around a create only."""
    with _environ("CADACLYSM_TERMINAL_GRAPHICS", hint):
        yield


@contextlib.contextmanager
def _environ(name, value):
    """`name` set to `value` (None or "": left as it is) for the library's reads in the block."""
    old = os.environ.get(name)
    if value:
        os.environ[name] = value
    try:
        yield
    finally:
        if value:
            if old is None:
                os.environ.pop(name, None)
            else:
                os.environ[name] = old


def _shared_view(opts, title):
    global _shared
    if _shared is not None and (_shared._v is None or _shared._closed or _shared._up != opts["up"]):
        _shared.close()
        _shared = None
    if _shared is None:
        with _hint(opts["hint"]):
            view = View(title=title, width=opts["width"], height=opts["height"], up="y" if opts["up"] else "z")
        if view._terminal:
            return view  # it prints to the terminal (no window here): not kept as the shared window
        _shared = view
    return _shared


_views = weakref.WeakSet()   # every live View, walked by `_release()`; weak so a View
                              # dropped without close() still reaches __del__/GC and
                              # destroys its native view instead of leaking it


def _release(obj) -> None:
    """Remove every item that shows `obj` -- directly, or (a node item, shown through its
    scene) by keeping it -- from every live view, before `obj`'s own handle is freed.

    `cadaclysm_view.h` requires whatever an item shows by handle -- a scene, and a solid,
    which `show_solid` does not copy either -- to stay open until the item is removed or the
    view is destroyed; a caller whose handle is about to be freed (`Scene.close()`) calls
    this first so a view never reads a freed one.

    The order, safest first: every view of this thread is dealt with before anything can
    raise -- an open one has the items removed; one whose window the user closed (closed,
    not yet destroyed: its items refuse every call) is destroyed now, the destroy it owed
    anyway, which drops all its items at once. A view made on another thread cannot be called
    from this one, and freeing a scene it still draws would have it read freed memory -- so
    when one still shows `obj`, this raises after the thread's own views are done, and the
    caller keeps `obj` open (it leaks rather than crashes; close it again once that thread has
    closed its view).
    """
    me = threading.get_ident()
    foreign = []
    for view in list(_views):
        if view._v is None or not any(i._keeps is obj for i in view._items.values()):
            continue
        if view._thread != me:
            foreign.append(view)
        elif view._closed:
            view.close()
        else:
            for item in [i for i in view._items.values() if i._keeps is obj]:
                item.remove()
    if foreign:
        raise ViewError(f"{len(foreign)} view(s) made on another thread still show this -- close "
                        "them from their own thread first; it stays open until then")


def present(mode: str, obj: Any, *, name: str, default_view: Union[str, Tuple[float, float]],
            keywords: Dict[str, Any], owner: str, tolerance: float = 0.05,
            transforms: Optional[Iterable[Sequence[float]]] = None,
            machining: Optional[Dict[str, Any]] = None) -> Optional[Dict[str, Any]]:
    """`obj.show()` / `obj.view()`, by handle on every library. The GPU library: `show`
    replaces what the shared window shows and returns. The terminal (or a library of your
    own): `show` prints one still from a fresh view. `view` everywhere: a fresh view, run until
    closed; the camera and last pick come back and `announce` prints them. `transforms`, for a
    scene: one posed world transform per node (`Pose.show`), set on its item before drawing.
    `machining`, for a `Job`: `View.show_machining`'s keywords; the job plays from its start at
    real time, not looping, its stock coloured by deviation from the part where one is given --
    `show` returns at once, `view` until the window closes."""
    library = current()
    _refuse_machining(library, machining, owner, mode)
    _on_a_terminal(library)
    opts = options(default_view, **keywords)
    shared = library.kind == "gpu" and mode == "show"
    if shared:
        view = _shared_view(opts, name)
        if view._terminal:
            # No window here: this view prints to the terminal (the GPU library's own, or the
            # terminal library's after a fall back), and `show` prints a still and closes it.
            shared = False
            _refuse_machining(view._library, machining, owner, mode, view)
        else:
            view._clear()
    else:
        for stream in (sys.stdout, sys.stderr):
            try:
                stream.flush()
            except Exception:
                pass
        with _hint(opts["hint"]):
            view = View(title=name, width=opts["width"], height=opts["height"], up="y" if opts["up"] else "z")
        _refuse_machining(view._library, machining, owner, mode, view)
    try:
        kind = type(obj).__name__
        if machining is not None:
            item = view.show_machining(**machining)
            if machining.get("part") is not None:
                item.set_colour_by("deviation")
        elif kind == "Profile":
            item = view._show_profile(obj, tolerance=tolerance)
        elif kind == "Solid":
            item = view.show_solid(obj, tolerance=tolerance)
        else:
            item = view.show(obj)
        if transforms is not None:
            item.set_node_transforms(transforms)
        view.set_layer("edges", not (opts["flags"] & NO_EDGES))
        _aim(view._lib, view._v, opts)
        if kind == "Node":
            item.frame_node(obj)
        _zoom(view._lib, view._v, opts)
        if machining is not None:
            # The shared window's timeline keeps its loop flag: an L pressed for an earlier
            # job must not carry over to this one.
            view.set_loop(False)
            view.play(1.0)
        if mode == "show":
            view.draw()
            return None
        last = view.run()
    finally:
        if not shared:
            view.close()
    announce(owner, last)
    return last


def _refuse_machining(library, machining, owner, mode, view=None) -> None:
    """A job played (`machining`) needs the GPU library: refused on the terminal, `view` (one the
    fall back made) closed first."""
    if machining is None or library.kind != "terminal":
        return
    if view is not None:
        view.close()
    raise ViewError(f"{owner}.{mode} needs the GPU view library, which opened no window here: "
                    "the terminal library draws on the CPU and cannot cut a stock")


def announce(owner: str, last: Optional[Dict[str, Any]]) -> None:
    """After `view()`: the call that shows where the user left the camera."""
    if last:
        print(f"{owner}.show(az={last['azimuth']:.4f}, el={last['elevation']:.4f})")


# ---- views ----------------------------------------------------------------------


_windows = []      # windows of the views' own on the GPU library, open, in the order made
_hook = None       # what keeps them live: "repl", "ipython", "jupyter", "script" or None
_repl_function = None
_HOOK_TYPE = ctypes.CFUNCTYPE(ctypes.c_int)   # PyOS_InputHook runs without the GIL; CFUNCTYPE takes it
_atexit_registered = False


def _opened(view) -> None:
    """A window of the view's own was made: tracked so `pump()` and the exit wait reach it,
    and -- for the first one -- a hook is installed to keep it live wherever it was made
    (the REPL, IPython, Jupyter or a script)."""
    _windows.append(view)
    if _hook is None:
        _install_hook(_where())


def _forget(view) -> None:
    """A view's window closed or the view was destroyed. Removed from `_windows` so `pump()`
    and the exit wait stop reaching it; the last window gone drops the REPL/IPython/Jupyter
    hook (a script's `atexit` hook stays -- a later window may still open). The shared window
    `present()` draws `show()` into is forgotten when it goes: a closed-but-not-yet-destroyed
    one is also destroyed here, so the next `show()` opens a fresh one instead of reusing a
    dead handle."""
    global _shared
    if view in _windows:
        _windows.remove(view)
    if _shared is view:
        _shared = None
        if view._v is not None and view._closed:
            view.close()
    if not _windows and _hook in ("repl", "ipython", "jupyter"):
        _remove_hook()


def _own_windows() -> list:
    """The open windows the calling thread made: the ones its `pump()` reaches."""
    me = threading.get_ident()
    return [v for v in _windows if v._v is not None and not v._closed and v._thread == me]


def pump(timeout: float = 0.0) -> int:
    """Handles every open window's events, draws what is owed, waits at most `timeout`
    seconds; the number of windows still open. For a script's own loop: the REPL, IPython and
    Jupyter pump by themselves.

    Only windows belonging to the calling thread are pumped here -- a view made on another
    thread is pumped from that thread's own call, not skipped as an error. With none of its
    own, the call just waits `timeout` (a loop around it does not spin). Every pumped
    window's state is handled (a `_CLOSED` one closes it) before any error is raised, so one
    failing window cannot stop a later one in the same call from being noticed."""
    alive = _own_windows()
    if not alive:
        if timeout and timeout > 0:
            time.sleep(float(timeout))
        return sum(1 for v in _windows if not v._closed)
    states = [alive[0]._call("cadaclysm_view_pump", int(max(0.0, float(timeout)) * 1000))]
    states += [v._call("cadaclysm_view_pump", 0) for v in alive[1:]]
    errors = []
    for v, state in zip(alive, states):
        if state == _CLOSED:
            v._window_closed()
        elif state != _OPEN:
            errors.append(v._error())
    if errors:
        raise errors[0]
    return sum(1 for v in _windows if not v._closed)


def _shell():
    ipython = sys.modules.get("IPython")
    get = getattr(ipython, "get_ipython", None)
    return get() if get else None


def _where() -> str:
    """Which loop keeps a window live here, detected as matplotlib detects it."""
    shell = _shell()
    if shell is not None:
        return "jupyter" if getattr(shell, "kernel", None) is not None else "ipython"
    if hasattr(sys, "ps1") or sys.flags.interactive:
        return "repl"
    return "script"


def _notice(loop: str) -> None:
    print(f"cadaclysm.view: {loop} already runs the event loop -- call cadaclysm.view.pump() from it "
          "to keep the view's windows live", file=sys.stderr)


def _stdin_ready() -> bool:
    if sys.platform == "win32":
        import msvcrt
        return msvcrt.kbhit()
    import select
    return bool(select.select([sys.stdin], [], [], 0)[0])


def _stdin_is_a_console() -> bool:
    try:
        return sys.stdin is not None and sys.stdin.isatty()
    except (AttributeError, ValueError, OSError):
        return False


def _input_hook_slot():
    return ctypes.c_void_p.in_dll(ctypes.pythonapi, "PyOS_InputHook")


def _repl_loop() -> int:
    try:
        while _own_windows() and not _stdin_ready():
            pump(0.016)
    except BaseException as e:   # nothing may cross back into the interpreter's C
        print(f"cadaclysm.view: {e!r}", file=sys.stderr)
    return 0


def _ipython_loop(context) -> None:
    try:
        while _own_windows() and not context.input_is_ready():
            pump(0.016)
    except BaseException as e:   # nothing may cross back into IPython's own loop (it would
                                  # either kill the session or, logged and not rescheduled,
                                  # leave windows frozen with `_hook` stuck on "ipython")
        print(f"cadaclysm.view: {e!r}", file=sys.stderr)
        _remove_hook()


def _jupyter_loop(kernel) -> None:
    """ipykernel calls this between its own iterations while it is the kernel's event loop."""
    interval = float(getattr(kernel, "_poll_interval", 0.05))
    try:
        pump(interval)   # with no window of this thread's own, it just waits `interval`
    except BaseException as e:   # as `_ipython_loop`: ipykernel>=6 calls this again and again
                                  # (Ruling 7) -- a failure left uncaught would either escape
                                  # into the kernel or leave `_hook` stuck on "jupyter" forever
        print(f"cadaclysm.view: {e!r}", file=sys.stderr)
        _remove_hook()


def _wait_for_windows() -> None:
    """A script's end: wait for every window of this thread's to be closed; Ctrl-C closes
    them. A window the user closes (Escape, the close button) stops the wait -- `pump()`/
    `input()` already took it out of `_windows` -- but still owes a destroy (spec's "destroy
    is still owed"), which this pays before the script actually exits.

    Only this thread's windows are waited on and destroyed: one made on another thread (by
    now a finished or daemon thread -- `threading` joins the rest before `atexit`) is never
    pumped from here, so waiting on it would never end, and closing it from here is refused.
    Nothing escapes: a failing pump is reported and ends the wait, and a second Ctrl-C while
    the windows are being destroyed does not stop them from being destroyed."""
    me = threading.get_ident()
    tracked = _own_windows()
    try:
        while _own_windows():
            pump(0.1)
            tracked += [v for v in _own_windows() if v not in tracked]
    except KeyboardInterrupt:
        pass
    except Exception as e:
        print(f"cadaclysm.view: {e!r}", file=sys.stderr)
    for v in tracked:
        while v._v is not None and v._thread == me:
            try:
                v.close()
            except KeyboardInterrupt:
                continue   # the destroy is still owed: try again
            except Exception as e:
                print(f"cadaclysm.view: {e!r}", file=sys.stderr)
                break


def _install_hook(where) -> None:
    global _hook, _repl_function, _atexit_registered
    if where == "repl":
        if sys.platform == "win32" and not _stdin_is_a_console():
            # msvcrt.kbhit() polls the console, never a pipe or file: under `python -i < file`
            # the hook would pump on, waiting for a key that is not coming.
            print("cadaclysm.view: the REPL reads from a pipe or file, so no window is kept live "
                  "between its lines -- call cadaclysm.view.pump() to keep them live", file=sys.stderr)
            return
        slot = _input_hook_slot()
        if slot.value:
            _notice("another input hook (tkinter or a GUI toolkit)")
            return
        _repl_function = _HOOK_TYPE(_repl_loop)
        slot.value = ctypes.cast(_repl_function, ctypes.c_void_p).value
        _hook = "repl"
    elif where == "ipython":
        shell = _shell()
        if getattr(shell, "active_eventloop", None) not in (None, "cadaclysm"):
            _notice(f"%gui {shell.active_eventloop}")
            return
        from IPython.terminal.pt_inputhooks import register
        register("cadaclysm", _ipython_loop)
        shell.enable_gui("cadaclysm")
        _hook = "ipython"
    elif where == "jupyter":
        shell = _shell()
        running = getattr(shell.kernel, "eventloop", None)
        if running is not None and running is not _jupyter_loop:
            _notice(f"%gui {getattr(running, '__name__', running)}")
            return
        from ipykernel.eventloops import register_integration
        register_integration("cadaclysm")(_jupyter_loop)
        shell.enable_gui("cadaclysm")
        _hook = "jupyter"
    elif where == "script":
        if not _atexit_registered:
            atexit.register(_wait_for_windows)
            _atexit_registered = True
        _hook = "script"


def _remove_hook() -> None:
    global _hook
    if _hook == "repl":
        slot = _input_hook_slot()
        if slot.value == ctypes.cast(_repl_function, ctypes.c_void_p).value:
            slot.value = None
    elif _hook in ("ipython", "jupyter"):
        shell = _shell()
        if shell is not None:
            shell.enable_gui(None)
    _hook = None


def _f64(values, n):
    """`n` numbers as a ctypes double array; a short `values` raises before building it."""
    values = list(values)
    if len(values) < n:
        raise ValueError(f"{n} numbers, not {len(values)}")
    return (c_double * n)(*[float(x) for x in values[:n]])


def _f32(values, n):
    """`n` numbers as a ctypes float array; a short `values` raises before building it."""
    values = list(values)
    if len(values) < n:
        raise ValueError(f"{n} numbers, not {len(values)}")
    return (c_float * n)(*[float(x) for x in values[:n]])


def _rgba(rgb: Colour, lib: Any = None):
    """A colour as four floats: text, or 3 or 4 numbers (alpha 1 where there is none)."""
    values = _colour(rgb, lib)
    return _f32(values + [1.0] if len(values) == 3 else values, 4)


def _png(rgba) -> bytes:
    """`rgba` (h, w, 4) uint8 as a PNG: filter 0 rows, zlib, the chunk CRCs. No Pillow."""
    import struct
    import zlib
    h, w = rgba.shape[:2]
    raw = b"".join(b"\x00" + rgba[y].tobytes() for y in range(h))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def _node_index(node: Any) -> int:
    return int(getattr(node, "index", node))


def _item_id(item: Any) -> int:
    """An `Item` or an item id, as the id the library takes."""
    return int(item.id if isinstance(item, Item) else item)


def _u32(value: int, what: str) -> int:
    if not 0 <= value <= 0xFFFFFFFF:
        raise ValueError(f"{what} {value}: not in 0..4294967295")
    return value


def _material(material: str, call: str) -> int:
    """A material's name (`_MATERIAL`) as its `CADACLYSM_VIEW_MATERIAL_*` number; ValueError naming it."""
    if material not in _MATERIAL:
        raise ValueError(f"{call}: material {material!r} is not 'default', 'plastic', 'metal', 'matte', "
                         "'paint', 'brushed' or 'glass'")
    return _MATERIAL[material]


def _instances(placements: Any, colours: Any, lib: Any, call: str) -> Tuple[Any, int, Any]:
    """`show_instances`'/`set_instances`' placements (16 numbers each, column-major) as the C
    doubles, their count, and `colours` (None, or one colour or None an instance) as the C floats
    -- a negative red for an instance with no colour of its own."""
    values: List[float] = []
    for k, m in enumerate(placements):
        m = [float(v) for v in m]
        if len(m) != 16:
            raise ValueError(f"{call}: placement {k}: 16 numbers, not {len(m)}")
        values += m
    count = len(values) // 16
    rgb = None
    if colours is not None:
        colours = list(colours)
        if len(colours) != count:
            raise ValueError(f"{call}: {count} placements but {len(colours)} colours")
        flat: List[float] = []
        for c in colours:
            flat += [-1.0, 0.0, 0.0] if c is None else _colour(c, lib)[:3]
        rgb = ctypes.cast((c_float * max(len(flat), 1))(*flat), POINTER(c_float))
    doubles = None if count == 0 else ctypes.cast((c_double * len(values))(*values), POINTER(c_double))
    return doubles, count, rgb


def _material_value(value: Any, name: str) -> Union[float, List[float]]:
    """A material uniform's value: a number, or a list of numbers."""
    if isinstance(value, numbers.Real):
        return float(value)
    try:
        return [float(v) for v in value]
    except TypeError:
        raise ValueError(f"material value {name!r}: a number or a list of numbers, not {value!r}") from None


def _vec3(value: Any, what: str) -> List[float]:
    v = [float(x) for x in value]
    if len(v) != 3:
        raise ValueError(f"show_decal: {what} is 3 numbers, not {len(v)}")
    return v


def _bindings(bindings) -> Tuple[Any, list]:
    """`play_animation`'s bindings as the C array, and what must stay alive while it is read."""
    rows = []
    for k, b in enumerate(bindings):
        if not isinstance(b, AnimationBinding):
            if not isinstance(b, (tuple, list)) or len(b) not in (2, 3):
                raise ValueError(f"binding {k}: an AnimationBinding or a (target, item[, node]) tuple, not {b!r}")
            b = AnimationBinding(*b)
        if not isinstance(b.target, str):
            raise ValueError(f"binding {k}: the target is a name, not {b.target!r}")
        node = _ALL_NODES if b.node is None else _u32(_node_index(b.node), f"binding {k}: node")
        rows.append((_text_bytes(b.target), _u32(_item_id(b.item), f"binding {k}: item"), node))
    if not rows:
        return None, []
    array = (_AnimationBinding * len(rows))()
    for slot, (target, item, node) in zip(array, rows):
        slot.target, slot.item, slot.node = target, item, node
    return array, rows


def _program(tool, gcode) -> _Program:
    """One `(tool, gcode)` as the struct; the text is kept alive by the caller's list."""
    if any(tool.get(k) is None for k in ("number", "shape", "diameter")):
        raise ValueError("tool needs number, shape and diameter")
    if int(tool["number"]) < 0:
        raise ValueError(f"tool number {tool['number']} is negative")
    shape = tool["shape"]
    if shape not in _TOOL_SHAPES:
        raise ValueError(f"shape {shape!r}: one of {', '.join(_TOOL_SHAPES)}")
    p = _Program()
    p.size, p.tool_number, p.tool_shape = ctypes.sizeof(_Program), int(tool["number"]), _TOOL_SHAPES[shape]
    p.tool_diameter = float(tool["diameter"])
    p.tool_flute_length = float(tool.get("flute_length") or 0.0)
    p.tool_angle = float(tool.get("angle") or 0.0)
    p.tool_corner_radius = float(tool.get("corner_radius") or 0.0)
    p.gcode = str(gcode).encode("utf-8")
    return p


def _ptr(array, kind):
    """A pointer to an array's data: a numpy array's own buffer, or a ctypes array."""
    if hasattr(array, "ctypes"):
        return array.ctypes.data_as(ctypes.POINTER(kind))
    return array


def _part_arrays(positions, indices):
    """A part's `(positions, indices)` checked and as contiguous arrays (numpy where it is
    installed, used in place when already float32 / uint32), with the vertex and index
    counts. Positions are x y z triples; indices make whole triangles and are not negative."""
    try:
        import numpy as np
    except ImportError:
        np = None
    if np is not None:
        p = np.ascontiguousarray(positions, dtype=np.float32).reshape(-1)
        raw = np.asarray(indices).reshape(-1)
        if raw.dtype.kind not in "iu" and raw.size and not bool((raw == np.floor(raw)).all()):
            raise ValueError("part indices must be whole numbers")
        if raw.size and raw.min() < 0:
            raise ValueError("part indices must not be negative")
        top, i = int(raw.max()) if raw.size else -1, np.ascontiguousarray(raw, dtype=np.uint32)
    else:
        flat, idx = _flat(positions, float), _flat(indices, float)
        if any(k != int(k) for k in idx):
            raise ValueError("part indices must be whole numbers")
        idx = [int(k) for k in idx]
        if any(k < 0 for k in idx):
            raise ValueError("part indices must not be negative")
        top = max(idx) if idx else -1
        p, i = (c_float * len(flat))(*flat), (c_uint32 * len(idx))(*idx)
    if len(p) % 3:
        raise ValueError(f"part positions: {len(p)} numbers is not a whole number of x y z triples")
    if len(i) % 3:
        raise ValueError(f"part indices: {len(i)} is not a whole number of triangles")
    if top >= len(p) // 3:
        raise ValueError(f"part indices: {top} is past the last of {len(p) // 3} vertices")
    return p, i, len(p) // 3, len(i)


def _flat(values, kind):
    """Nested or flat numbers as one flat list of `kind`."""
    out = []
    for v in values:
        if hasattr(v, "__len__") and not isinstance(v, (str, bytes)):
            out.extend(kind(x) for x in v)
        else:
            out.append(kind(v))
    return out


class Item:
    """One thing shown in a `View`. Holds what it shows (a `Solid`, a `Scene`), whose handle the
    view reads in place."""

    __slots__ = ("view", "id", "_keeps")
    view: View
    id: int

    def __init__(self, view: View, item_id: int, keeps: Any = None):
        self.view, self.id, self._keeps = view, item_id, keeps

    def __repr__(self) -> str:
        return f"<Item {self.id}>"

    def set_text(self, text: str) -> None:
        """This text item's string replaced, nothing else changed."""
        self.view._ok("cadaclysm_view_set_text", self.id, _text_bytes(text))

    def remove(self) -> None:
        self.view._ok("cadaclysm_view_remove", self.id)
        self.view._items.pop(self.id, None)
        self._keeps = None

    def set_colour(self, rgb: Colour) -> None:
        """Recolours the item in place: text ("#rgb", "#rrggbb", a CSS name) or 3 numbers in 0..1."""
        self.view._ok("cadaclysm_view_set_colour", self.id, _f32(_colour(rgb, self.view._lib), 3))

    def set_placement(self, matrix: Optional[Sequence[float]]) -> None:
        """A column-major 4x4 as 16 numbers; None takes it back."""
        self.view._ok("cadaclysm_view_set_placement", self.id, _matrix(matrix))

    def set_node_transforms(self, transforms: Optional[Iterable[Sequence[float]]]) -> None:
        """Poses a shown scene: one world transform per node (column-major 4x4s as 16 numbers
        each, `Pose.raw_transform`'s layout -- every node of the scene, in index order),
        drawn in place of each node's rest transform. None restores the rest pose."""
        if transforms is None:
            self.view._ok("cadaclysm_view_set_node_transforms", self.id, None, 0)
            return
        values = []
        for k, m in enumerate(transforms):
            m = [float(v) for v in m]
            if len(m) != 16:
                raise ValueError(f"transform {k}: 16 numbers, not {len(m)}")
            values += m
        count = len(values) // 16
        self.view._ok("cadaclysm_view_set_node_transforms", self.id, (c_double * len(values))(*values), count)

    def set_face_colours(self, faces: Iterable[int], rgba: Iterable[Colour]) -> None:
        """Colours faces (the item's pick numbers): one colour a face, `rgba[i]` for `faces[i]` --
        text, or 3 or 4 numbers in 0..1 (the alpha is not drawn)."""
        faces = [int(f) for f in faces]
        lib = self.view._lib
        values = [c for quad in rgba for c in _rgba(quad, lib)]
        if len(values) != 4 * len(faces):
            raise ValueError(f"{4 * len(faces)} numbers (rgba, 4 a face), not {len(values)}")
        colours = (c_float * len(values))(*values)
        self.view._ok("cadaclysm_view_set_face_colours", self.id, (c_uint32 * len(faces))(*faces), colours, len(faces))

    def set_xray(self, on: bool = True) -> None:
        self.view._ok("cadaclysm_view_set_xray", self.id, bool(on))

    def set_line_style(self, dash: float = 0, gap: float = 0) -> None:
        """Draw the item's lines in its own dash: `dash` points on, `gap` off; a dash of 0 (the
        default) is solid. A hidden line it draws "solid" (`set_occluded`) takes the same dash;
        a "dashed" item's hidden stretch keeps the view-wide occluded style."""
        self.view._ok("cadaclysm_view_set_line_style", self.id, float(dash), float(gap))

    def set_line_width(self, width: float = 0) -> None:
        """A lines or curves item's lines `width` points wide (1.42), scaled like a point's
        size; 0 (the default) is 1, at most 64. Wider than a point, a lines item's segments
        are round-capped, and a pick reaches the whole width. A negative, NaN or infinite
        width, one past 64, or an item of another kind is refused in the library's words."""
        self.view._ok("cadaclysm_view_set_line_width", self.id, float(width))

    def set_point_style(self, shape: str = "disc", hollow: bool = False) -> None:
        """A points item's marker: "disc" (the default), "ring", "square" or "diamond", filled
        or `hollow`."""
        if shape not in _POINT_SHAPES:
            raise ValueError(f"point style: {shape!r} is not 'disc', 'ring', 'square' or 'diamond'")
        self.view._ok("cadaclysm_view_set_point_style", self.id, _POINT_SHAPES[shape], bool(hollow))

    def set_point_states(self, states: Sequence[Union[str, int]]) -> None:
        """One state a point, in the order shown: "normal", "hover", "selected" or "first" (or
        0..3). Hover and selected draw the point in their colour (`View.set_point_state_colours`);
        first rings it."""
        states = list(states)   # a generator is read once, for the codes and for the bad one
        codes = [int(s) if isinstance(s, numbers.Integral) and not isinstance(s, bool) else _POINT_STATES.get(s, -1)
                 for s in states]
        bad = next((s for s, c in zip(states, codes) if not 0 <= c <= 3), None)
        if bad is not None:
            raise ValueError(f"point states: {bad!r} is not 'normal', 'hover', 'selected' or 'first'")
        array = (ctypes.c_uint8 * max(1, len(codes)))(*codes)
        self.view._ok("cadaclysm_view_set_point_states", self.id, ctypes.cast(array, POINTER(ctypes.c_uint8)), len(codes))

    def set_on_top(self, on: bool = True) -> None:
        """Draw the item after every other, depth testing off; picked ahead of what is under it."""
        self.view._ok("cadaclysm_view_set_on_top", self.id, bool(on))

    def set_lines(self, segments: Any) -> None:
        """Replace a `show_lines` item's segments ((n, 6) or (n, 2, 3)) under the same id:
        colour, layer, dash, placement and on top kept, the camera not re-framed."""
        s, sp = _floats(segments)
        if s.size % 6:
            raise ValueError(f"set_lines takes six numbers a segment, not {s.size}")
        self.view._ok("cadaclysm_view_set_lines", self.id, sp, s.size // 6)

    def set_curves(self, beziers: Any) -> None:
        """Replace a `show_curves` item's curves ((n, 4, 4): x, y, z, w control points)."""
        import numpy as np
        b = np.ascontiguousarray(beziers, dtype=np.float32)
        if b.ndim == 2 and b.shape == (4, 4):
            b = b[None]
        if b.size and (b.ndim != 3 or b.shape[1:] != (4, 4)):
            raise ValueError(f"set_curves takes (n, 4, 4) control points, not {b.shape}")
        self.view._ok("cadaclysm_view_set_curves", self.id, b.ctypes.data_as(POINTER(c_float)), len(b) if b.size else 0)

    def set_points(self, positions: Any) -> None:
        """Replace a points item's points ((n, 3) or a flat run). The same count keeps the
        point states; a new count keeps them by index, new points normal."""
        p, pp = _floats(positions)
        if p.size % 3:
            raise ValueError(f"set_points takes three numbers a point, not {p.size}")
        self.view._ok("cadaclysm_view_set_points", self.id, pp, p.size // 3)

    def set_snap_points(self, points: Any, label: Optional[str] = None) -> None:
        """Points a "point" snap lands on ((n, 3) or a flat run, in the coordinates the item was
        shown in, moving with its node 0), each answering `label` (at most 31 bytes of UTF-8;
        None or "": "point"). An empty `points` clears them; they also go with the item's
        removal. A label with a NUL raises ValueError before the call. The library refuses, and
        this raises ViewError for, text, glyph, image and machining items, a label past 31 bytes
        and a value that is not finite; the terminal and render view libraries refuse it."""
        p, pp = _floats(points)
        if p.size % 3:
            raise ValueError(f"set_snap_points takes three numbers a point, not {p.size}")
        self.view._ok("cadaclysm_view_set_snap_points", self.id, pp if p.size else None, p.size // 3,
                      None if label is None else _text_bytes(label))

    def set_mesh_positions(self, positions: Any, normals: Any = None) -> None:
        """Move a `show_mesh` item's vertices: as many as it was shown with, its triangles
        kept. `normals` the same shape, or None to recompute them in the mesh's own shading
        (facet for a mesh shown without normals, smooth for one shown with)."""
        p, pp = _floats(positions)
        if p.size % 3:
            raise ValueError(f"set_mesh_positions takes three numbers a vertex, not {p.size}")
        nrm = None
        if normals is not None:
            n, nrm = _floats(normals)
            if n.size != p.size:
                raise ValueError(f"set_mesh_positions has {p.size // 3} positions but {n.size // 3} normals")
        self.view._ok("cadaclysm_view_set_mesh_positions", self.id, pp, nrm, p.size // 3)

    def set_occluded(self, mode: str) -> None:
        """How the item's lines and points draw where a surface hides them: "off" (not
        drawn; an item shows with this until it is set), "solid" (drawn through) or "dashed"
        (dashed and dimmed; a point as a dimmed ring)."""
        if mode not in _OCCLUDED:
            raise ValueError(f"occluded: {mode!r} is not 'off', 'solid' or 'dashed'")
        self.view._ok("cadaclysm_view_set_occluded", self.id, _OCCLUDED[mode])

    def set_finish(self, finish: str) -> None:
        """The item's finish: "gloss" (an item shows with this until it is set) -- under the
        showroom lighting a clear coat mirroring the room, silver at a grazing angle -- "satin"
        (a weaker, blurred coat) or "matte" (no mirror, a faint sheen: rubber, cloth). Uploads
        the scene again, as a show does: give it to `show_solid(..., finish=)` as each item is
        shown rather than over a finished scene item by item."""
        if finish not in _FINISH:
            raise ValueError(f"finish: {finish!r} is not 'gloss', 'satin' or 'matte'")
        self.view._ok("cadaclysm_view_set_finish", self.id, _FINISH[finish])

    def set_look(self, material: str = "default", opacity: float = 1.0) -> None:
        """The item shaded in `material` (1.40): "default", "plastic", "metal", "matte", "paint",
        "brushed" or "glass", at `opacity` 0..1 (1 opaque) -- any shaded item: a mesh, a scene, a
        solid, an instanced item. The opacity scales the alphas the item was shown with. Uploads
        again, as a show does. ValueError for another material; ViewError where the library
        refuses (not a shaded item, an opacity outside 0..1, a library that does not shade it)."""
        self.view._ok("cadaclysm_view_set_look", self.id, _material(material, "set_look"), float(opacity))

    def set_instances(self, placements: Iterable[Sequence[float]],
                      colours: Optional[Iterable[Optional[Colour]]] = None) -> None:
        """This instanced item's (`View.show_instances`) placements and colours replaced, its
        mesh kept (1.40): 16 numbers a placement, column-major; `colours` None, or one colour (or
        None: the item's own) a placement. ViewError where the item is not an instanced item or
        a placement does not fit."""
        doubles, count, rgb = _instances(placements, colours, self.view._lib, "set_instances")
        self.view._ok("cadaclysm_view_set_instances", self.id, doubles, count, rgb)

    def instance_count(self) -> Optional[int]:
        """How many instances this item draws (1.40); None where it is not an instanced item."""
        n = int(self.view._call("cadaclysm_view_instance_count", self.id))
        return None if n < 0 else n

    def frame(self) -> None:
        self.view._ok("cadaclysm_view_frame", self.id)

    def set_node_visible(self, node: Any, on: bool = True) -> None:
        self.view._ok("cadaclysm_view_set_node_visible", self.id, _node_index(node), bool(on))

    def set_node_colour(self, node: Any, rgba: Optional[Colour]) -> None:
        """Colours `node` (a `Node` or its index) and its subtree: text, or 3 or 4 numbers in
        0..1 (the alpha is not drawn); None clears."""
        self.view._ok("cadaclysm_view_set_node_color", self.id, _node_index(node),
                      None if rgba is None else _rgba(rgba, self.view._lib))

    def set_node_highlight(self, node: Any, rgba: Optional[Colour]) -> None:
        """Tints `node` and its subtree toward the colour by its alpha (0 leaves it, 1 is the
        colour): text (alpha 1), or 3 or 4 numbers; None clears."""
        self.view._ok("cadaclysm_view_set_node_highlight", self.id, _node_index(node),
                      None if rgba is None else _rgba(rgba, self.view._lib))

    def frame_node(self, node: Any) -> None:
        self.view._ok("cadaclysm_view_frame_node", self.id, _node_index(node))

    def show_pmi(self, rgb: Optional[Colour] = None) -> int:
        """Draws this shown scene's PMI (1.35): every PMI item's presentation polylines in `rgb`
        (None: a drafting blue), on top of the parts, and its callout as a label. The number of
        PMI items the scene has (0: none, nothing drawn). Showing it again replaces what was
        drawn; removing the item takes it away. Raises ViewError where the library refuses
        (not a scene, a colour not finite, a reader older than PMI)."""
        packed = _rgb3(rgb, self.view._lib)
        count = self.view._call("cadaclysm_view_show_pmi", self.id, None if packed is None else packed[1])
        if count == PMI_NONE:
            raise self.view._error()
        return int(count)

    def hide_pmi(self) -> bool:
        """Takes away the PMI `show_pmi` drew, and its highlight: False where none was drawn."""
        return bool(self.view._call("cadaclysm_view_hide_pmi", self.id))

    def set_pmi_highlight(self, index: Optional[int], rgb: Optional[Colour] = None) -> None:
        """Lights PMI item `index` (as `pmi_at` and the reader number it) in `rgb` (None:
        orange): the faces and edges it targets, its polylines and label; one at a time, so this
        replaces the last. `index` None clears. Raises ViewError where no PMI is drawn for this
        item or `index` is past the last."""
        pmi = PMI_NONE if index is None else _u32(int(index), "index")
        packed = _rgb3(rgb, self.view._lib)
        self.view._ok("cadaclysm_view_set_pmi_highlight", self.id, pmi, None if packed is None else packed[1])


class FeMesh(Item):
    """A finite-element mesh shown (`View.show_fe_mesh`, view ABI 1.45): a mesh item, with
    `range` the (low, high) its values were coloured over -- the given one, or the values' own
    -- for `View.show_colour_scale` to match."""

    __slots__ = ("range",)

    def __init__(self, view: View, item_id: int, value_range: Tuple[float, float]):
        super().__init__(view, item_id)
        self.range = value_range

    def __repr__(self) -> str:
        return f"<FeMesh {self.id} {self.range[0]:g}..{self.range[1]:g}>"

    def pick(self, point: Sequence[float]) -> "FePick":
        """Where world `point` -- a `Pick.point` -- falls on this mesh (view ABI 1.45, OCCT's
        MeshVS node and element selection): the element whose drawn faces lie nearest it, that
        element's node nearest it (both numbered as given to `show_fe_mesh`), the node where it
        is drawn (deformed and placed as the item is), and the distance to the faces. ViewError
        for a point not finite, or a library that shows no finite-element meshes."""
        out = _FePick()
        out.size = ctypes.sizeof(_FePick)
        p = _f32(point, 3)
        self.view._ok("cadaclysm_view_fe_pick", self.id, p, ctypes.byref(out))
        return FePick(out.element, out.node, (out.node_point[0], out.node_point[1], out.node_point[2]), out.distance)


class FePick(NamedTuple):
    """Where a point falls on a finite-element mesh (`FeMesh.pick`)."""
    element: int
    node: int
    node_point: Tuple[float, float, float]
    distance: float


class Overlay(Item):
    """An overlay shown (view ABI 1.24): a shape, text or an image hung from an anchor of the
    window, drawn over everything, untouched by the camera. `remove`, `View.set_item_layer`,
    `set_colour` (a shape's fill and stroke, or text's glyphs, in place) and, for text,
    `set_text` work as on any item; the item calls that mean nothing for an overlay --
    `set_colour` on an image, `set_placement`, `set_xray`, the line and node colours, `frame` --
    raise ViewError saying it is an overlay."""

    __slots__ = ("_anchor",)

    def __init__(self, view: View, item_id: int, anchor: int, keeps: Any = None):
        super().__init__(view, item_id, keeps)
        self._anchor = anchor

    def __repr__(self) -> str:
        return f"<Overlay {self.id} {self.anchor}>"

    @property
    def anchor(self) -> str:
        """The anchor it hangs from now ("top-left", ..., "bottom-right")."""
        return _anchor_name(self._anchor)

    def move_to(self, x: float, y: float, anchor: Optional[str] = None) -> None:
        """Moved to `x`, `y` pixels inward from its anchor -- or from `anchor` instead, which it
        then hangs from (`cadaclysm_view_move_overlay`): cheap, for a HUD element that moves
        every frame."""
        code = self._anchor if anchor is None else _anchor(anchor)
        self.view._ok("cadaclysm_view_move_overlay", self.id, code, float(x), float(y))
        self._anchor = code


class Machining(Item):
    """A CAM job shown in a `View` (`View.show_machining`): the stock is this item; the view's
    timeline plays it (`View.play`). `remove()` takes the job and its track away."""

    __slots__ = ()

    def __repr__(self) -> str:
        return f"<Machining {self.id}>"

    def seek_move(self, move: int) -> None:
        """Jump the timeline to the end of move `move` (0: the untouched stock)."""
        self.view._ok("cadaclysm_view_machining_seek", self.id, int(move))

    def set_colour_by(self, mode: str) -> None:
        """"height", "tool" or "deviation" (needs a part)."""
        if mode not in _COLOUR_BY:
            raise ValueError(f"mode {mode!r}: one of {', '.join(_COLOUR_BY)}")
        self.view._ok("cadaclysm_view_machining_colour_by", self.id, _COLOUR_BY[mode])

    def set_overlays(self, path: bool = True, tool: bool = True) -> None:
        """The toolpath and the tool, on or off."""
        self.view._ok("cadaclysm_view_machining_overlays", self.id, bool(path), bool(tool))

    def info(self) -> Dict[str, Any]:
        """`moves`, `move` (done, as of the last draw), the heights' grid (`nx`, `ny`, `cell`,
        `min`) and the job's `cycle_time` in seconds."""
        i = _MachiningInfo()
        i.size = ctypes.sizeof(_MachiningInfo)
        self.view._ok("cadaclysm_view_machining_info", self.id, ctypes.byref(i))
        return {"moves": i.moves, "move": i.move, "nx": i.nx, "ny": i.ny, "cell": i.cell,
                "min": (i.min[0], i.min[1]), "cycle_time": i.cycle_time}

    def heights(self) -> np.ndarray:
        """The stock's heights now, (ny, nx) float32, row y then x; waits for the GPU."""
        import numpy as np
        i = self.info()
        z = np.zeros((i["ny"], i["nx"]), np.float32)
        self.view._ok("cadaclysm_view_machining_heights", self.id, z.ctypes.data_as(POINTER(c_float)), z.size)
        return z


def _window_struct(window, display, kind, width, height):
    if kind == "kms":
        # A Linux display through KMS: the connector (0 the first connected), the DRM fd the
        # host's seat manager gave it (None: the view opens the display itself), the mode
        # (0 x 0 the preferred one). The fd's int is kept on the struct until create has read it.
        w = _Window()
        w.size, w.kind = ctypes.sizeof(_Window), _WINDOW_KINDS["kms"]
        w.window_id = int(window or 0)
        if display is not None:
            w._fd = ctypes.c_int(int(display))
            w.display = ctypes.addressof(w._fd)
        w.width, w.height = int(width), int(height)
        return w
    if not width or not height:
        raise ValueError("a host's window needs width= and height=: its client size in physical pixels")
    kind = kind or {"win32": "win32", "darwin": "appkit"}.get(sys.platform, "xlib")
    if kind not in _WINDOW_KINDS:
        raise ValueError(f"kind {kind!r}: one of {', '.join(_WINDOW_KINDS)}")
    if kind in ("xlib", "xcb", "wayland") and not display:
        raise ValueError(f"kind {kind!r} needs display= (the Display*, xcb_connection_t* or wl_display*)")
    w = _Window()
    w.size, w.kind = ctypes.sizeof(_Window), _WINDOW_KINDS[kind]
    if kind in ("xlib", "xcb"):
        w.window_id = int(window)
    else:
        w.window = int(window)
    w.display = int(display) if display else None
    w.width, w.height = int(width), int(height)
    return w


def _kms_dict(i: _KmsInfo) -> Dict[str, Any]:
    return {"path": _KMS_PATHS.get(i.path, str(i.path)), "connector": i.connector,
            "connector_name": i.connector_name.decode("utf-8", "replace"), "width": i.width, "height": i.height,
            "refresh": i.refresh, "fourcc": i.fourcc.to_bytes(4, "little").decode("ascii", "replace"),
            "modifier": i.modifier, "card": i.card.decode("utf-8", "replace"),
            "adapter": i.adapter.decode("utf-8", "replace")}


def kms_probe(connector: int = 0, fd: Optional[int] = None, width: int = 0, height: int = 0) -> Dict[str, Any]:
    """How `View(kind="kms", window=connector, display=fd, width=width, height=height)` would draw
    onto its display, found without taking it: the dict `View.kms_info()` gives, or `ViewError` with
    the reason the view would be refused (another master such as a compositor, no connected output,
    no Vulkan device). The defaults are the display a window of the view's own takes at a console.
    Linux and the GPU library only; slow, as it enumerates the Vulkan devices."""
    lib = current()._library
    w = _window_struct(connector, fd, "kms", width, height)
    i = _KmsInfo()
    i.size = ctypes.sizeof(_KmsInfo)
    if not lib.cadaclysm_view_kms_probe(ctypes.byref(w), ctypes.byref(i)):
        raise ViewError(_text(lib.cadaclysm_view_last_error()))
    return _kms_dict(i)


class View:
    """A view of `cadaclysm_view.h`: a window of its own (no `window`; at a Linux console
    with no window system, the GPU library's is the whole display, driven by its keyboard and
    mouse -- `use("gpu")`; where the default GPU library opens no window, the terminal library draws it), a host's
    window (`window=` its handle), a Linux display with no window system (`kind="kms"`: `window=` the
    connector id, `display=` a DRM fd, `width`/`height` a mode -- each optional; feed it input
    with `input()`), or `View.offscreen(width, height)`. Belongs to the thread that made it."""

    def __init__(self, window: Optional[int] = None, display: Optional[int] = None, *, kind: Optional[str] = None,
                 title: Optional[str] = None, width: int = 0, height: int = 0, surfaces: str = "exact",
                 up: str = "z", _offscreen: bool = False, _native: Any = None):
        if surfaces not in _SURFACES:
            raise ValueError(f"surfaces {surfaces!r}: 'exact' or 'triangles'")
        if up not in ("y", "z"):
            raise ValueError(f"up {up!r}: 'y' or 'z'")
        self._v = None
        library = current()
        if not _offscreen and window is None and kind != "kms" and library.kind == "terminal":
            _on_a_terminal(library)
        self._library, self._lib = library, library._library
        self._thread = threading.get_ident()
        self._items, self._closed, self._up, self._drawn = {}, False, 1 if up == "y" else 0, False
        self._own = window is None and not _offscreen and kind != "kms" and _native is None
        # Whether it prints to the terminal rather than to a window: the terminal library's own
        # view, or the GPU library's where no window opens. Not a window: no exit wait, no hook.
        self._terminal = self._own and library.kind == "terminal"
        self._device = _native  # kept alive as long as the view: the device it draws on
        self._adopted: List[Any] = []  # the textures it drew into, kept alive while it may hold them
        self._texture: Any = None      # texture()'s own, a compushady Texture2D
        o = _Options()
        o.size, o.surfaces, o.y_up = ctypes.sizeof(_Options), _SURFACES[surfaces], self._up
        o.title = (title or "Cadaclysm").encode("utf-8", "replace")
        o.width, o.height, o.offscreen = int(width), int(height), 1 if _offscreen else 0
        if _native is not None:
            d = _NativeDevice.from_buffer_copy(_native_bytes(_native, "View.on_native: device", ctypes.sizeof(_NativeDevice)))
            self._device_struct = d
            v = self._lib.cadaclysm_view_create_on_native(ctypes.byref(d), int(width), int(height), ctypes.byref(o))
        else:
            w = None if window is None and kind != "kms" else _window_struct(window, display, kind, width, height)
            if self._own and library.kind == "gpu" and os.environ.get("CADACLYSM_VIEW_TERMINAL", "").strip() != "0":
                # A window first, the terminal refused: so the wrapper knows which it made.
                with _environ("CADACLYSM_VIEW_TERMINAL", "0"):
                    v = self._lib.cadaclysm_view_create(None, ctypes.byref(o))
                if not v:
                    # No window here: the GPU library prints its picture to the terminal where
                    # standard input and output are one (a library before that refuses again).
                    refused = _text(self._lib.cadaclysm_view_last_error())
                    v = self._lib.cadaclysm_view_create(None, ctypes.byref(o))
                    if v:
                        self._terminal = True
                        _say_terminal(refused)
            else:
                v = self._lib.cadaclysm_view_create(None if w is None else ctypes.byref(w), ctypes.byref(o))
        if not v and self._own and library.kind == "gpu":
            # The default GPU library made no view of its own here: the terminal library draws it.
            terminal = _fall_back(ViewError(_text(self._lib.cadaclysm_view_last_error())))
            if terminal is not None:
                _on_a_terminal(terminal)
                library, self._library, self._lib = terminal, terminal, terminal._library
                v = self._lib.cadaclysm_view_create(None, ctypes.byref(o))
                self._terminal = True
        if not v:
            message = _text(self._lib.cadaclysm_view_last_error())
            if "no display" in message:
                message += " -- draw without a display with View.offscreen(width, height), or use('terminal')"
            raise ViewError(message)
        self._v = v
        _views.add(self)
        if self._own and not self._terminal:
            _opened(self)

    @classmethod
    def offscreen(cls, width: int, height: int, *, surfaces: str = "exact", up: str = "z") -> View:
        """A view with no window and no display, read with `image()`/`save()`."""
        return cls(width=width, height=height, surfaces=surfaces, up=up, _offscreen=True)

    @classmethod
    def on_native(cls, device: Any, width: int, height: int, *, surfaces: str = "exact", up: str = "z") -> View:
        """A view on a host's own GPU device (`cadaclysm_view_create_on_native`), drawing into the
        host's textures with `draw_into` -- no copy, no texture of its own. `device`: a compushady
        Device (`compushady.get_current_device()`) or the 104 bytes of its `export_native()`; it
        is kept referenced, and the view shares its queues, so what the host submits after a
        `draw_into` runs after it. `width` x `height` is the view's own size: its picks, its
        `image()`, and the aspect its camera frames for. Needs the GPU library built with
        compushady (the default on Windows, macOS and Linux)."""
        return cls(width=width, height=height, surfaces=surfaces, up=up, _native=device)

    def draw_into(self, texture: Any, rect: Optional[Sequence[int]] = None, *, depth: Any = None,
                  state: str = "common", layer: int = 0, background: Optional[Colour] = None,
                  camera: Optional[Dict[str, Sequence[float]]] = None, width: Optional[int] = None,
                  height: Optional[int] = None, format: Optional[int] = None) -> None:
        """Draw the view into `rect` (x, y, width, height from the top left; the whole texture
        by default) of the host's `texture`, on the device `on_native` was given, with no copy
        (`cadaclysm_view_draw_into_native`). `texture`: a compushady Texture2D -- RGBA8 or BGRA8
        (plain or sRGB), RGBA16F or RGB10A2, one sample -- or the 40 bytes of a resource's
        `export_native()` with `width`, `height` and `format` given. `state`: where the texture
        is and stays, "common" (a compushady texture exported to Python rests there) or
        "render_target". `depth`: none, or a D32_FLOAT texture of the same size that gets the
        picture's depth, reversed (1 near, 0 where nothing is drawn). The camera is the view's
        own (`orbit`, `zoom`, `frame` and `input` move it), the view resized to the rect so it
        frames for the rect's aspect; `camera=` a dict of "view" and "projection" (16 floats,
        column-major; depth 0 near, 1 far) and "eye" draws through that one instead.
        `background`: the clear colour; the view's own by default. The view clears the whole
        layer, not only the rect, so a host drawing its own things into the same texture draws
        them after this call. Synchronous: submitted on the device's queue before it returns,
        and what the host submits after it runs after it."""
        t = _native_texture(texture, "View.draw_into: texture", state, width, height, format)
        if t.format not in _NATIVE_FORMATS:
            raise ViewError(f"View.draw_into: texture format {t.format}: RGBA8 or BGRA8 (plain or sRGB), RGBA16F or RGB10A2")
        x, y, w, h = (0, 0, t.width, t.height) if rect is None else (int(c) for c in rect)
        shot = _TargetShot()
        shot.size, shot.layer, shot.colour = ctypes.sizeof(_TargetShot), int(layer), t
        if depth is not None:
            shot.depth = _native_texture(depth, "View.draw_into: depth", "depth_write", t.width, t.height, _D32_FLOAT)
        shot.rect[:] = [x, y, w, h]
        if camera is None:
            if self.size != (w, h):
                self.resize(w, h)
            c = _ViewportCamera()
            c.size = ctypes.sizeof(_ViewportCamera)
            if not self._call("cadaclysm_view_viewport_camera", 0, ctypes.byref(c)):
                raise self._error()
            shot.view[:], shot.projection[:], shot.eye[:] = c.view[:], c.projection[:], c.eye[:]
        else:
            shot.view[:] = [float(f) for f in camera["view"]]
            shot.projection[:] = [float(f) for f in camera["projection"]]
            shot.eye[:] = [float(f) for f in camera["eye"]]
        if background is not None:
            shot.has_background = 1
            shot.background[:] = _colour(background, self._lib)[:3]
        self._ok("cadaclysm_view_draw_into_native", ctypes.byref(shot), 1)
        # The view keeps what it adopted, unreferenced: keep the objects alive as long as it may.
        for kept in (texture, depth):
            if kept is not None and not isinstance(kept, (bytes, bytearray)) and not any(k is kept for k in self._adopted):
                self._adopted.append(kept)
        del self._adopted[:-_ADOPTED_KEPT]

    def texture(self, format: Optional[int] = None, *, draw: bool = True) -> Any:
        """The view's picture as a compushady Texture2D on the device `on_native` was given --
        the view's own, view-sized, drawn into with no copy (`draw_into`), for the host to
        sample, copy or present. `draw=False` hands it back as last drawn. A new texture after
        `resize` (the old one stays valid, as it was last drawn); the same one otherwise.
        `format`: a compushady.formats number, R8G8B8A8_UNORM by default (any `draw_into`
        takes). Rests in compushady's COMMON state, as every compushady texture between
        submissions. Drawn as `draw_into` draws: no ground grid, which `image()` has. Needs
        `on_native` given the compushady Device, not its bytes."""
        device = self._device
        if device is None or not hasattr(device, "export_native") or not hasattr(device, "name"):
            raise ViewError("View.texture: a view made by View.on_native(compushady Device, ...)")
        import compushady
        from compushady.formats import R8G8B8A8_UNORM
        fmt = R8G8B8A8_UNORM if format is None else int(format)
        w, h = self.size
        t = self._texture
        if t is None or (t.width, t.height, t.format) != (w, h, fmt):
            t = compushady.Texture2D(w, h, fmt, device=device)
            self._texture = t
            draw = True
        if draw:
            self.draw_into(t)
        return t

    def __repr__(self) -> str:
        return f"<View {self._library.name}{' closed' if self._v is None else ''}>"

    # -- the calls --
    def _call(self, name, *args):
        if threading.get_ident() != self._thread:
            raise ViewError(f"{name}: a view belongs to the thread that made it")
        if self._v is None:
            raise ViewError(f"{name}: the view is closed")
        if self._closed:
            raise ViewError(f"{name}: the window is closed")
        return getattr(self._lib, name)(self._v, *args)

    def _error(self):
        return ViewError(_text(self._lib.cadaclysm_view_last_error()) or "the view library failed")

    def _ok(self, name, *args):
        result = self._call(name, *args)
        if not result:
            raise self._error()
        return result

    def _void(self, name, *args):
        self._call(name, *args)
        if _text(self._lib.cadaclysm_view_last_error()):
            raise self._error()

    def _item(self, item_id, keeps=None):
        item = Item(self, item_id, keeps)
        self._items[item_id] = item
        return item

    # -- showing --
    def show_text(self, text: str, at: Sequence[float], *, mode: str = "label", size: float = 12.0,
                  colour: Colour = "white", align: str = "bottom-left", offset: Sequence[float] = (0.0, 0.0),
                  box: Optional[Colour] = None, padding: float = 4.0, on_top: bool = False, font: int = 0,
                  right: Optional[Sequence[float]] = None, up: Optional[Sequence[float]] = None) -> Item:
        """Text in the scene, at the point `at`. `mode="label"` (default) is a screen label:
        `size` is its height in pixels, always facing the viewer, placed by `align` (which
        corner or edge of the text sits on the point) and nudged by `offset` pixels.
        `mode="world"` is a quad in the scene: `size` is the height in world units, laid along
        `right` and `up` (default x and y), so it turns and shrinks with the camera.
        `colour` and `box` take text or numbers (text colours are opaque, numbers may carry an
        alpha). `box`, `padding` and `on_top` are a label's alone: `box` an optional backing
        rectangle `padding` pixels larger than the text, `on_top` drawing the label even where
        its point is hidden; world text has no box. `font` is a `load_font` id (0 the bundled
        font). `Item.set_text` changes the string later. ValueError for a text holding NUL."""
        if mode not in _TEXT_MODES:
            raise ValueError(f"mode {mode!r}: one of {', '.join(_TEXT_MODES)}")
        if align not in _ALIGN:
            raise ValueError(f"align {align!r}: one of {', '.join(_ALIGN)}")
        t = _Text()
        t.size = ctypes.sizeof(_Text)
        encoded = _text_bytes(text)
        t.text = encoded
        t.mode = _TEXT_MODES[mode]
        t.at[:] = _f32(at, 3)
        if right is not None:
            t.right[:] = _f32(right, 3)
        if up is not None:
            t.up[:] = _f32(up, 3)
        t.height = float(size)
        t.rgb[:] = _colour(colour, self._lib)[:3]
        t.align = _ALIGN[align]
        t.offset[:] = _f32(offset, 2)
        if box is not None:
            t.box_rgba[:] = _rgba(box, self._lib)
        t.box_padding = float(padding)
        t.on_top = 1 if on_top else 0
        t.font = int(font)
        return self._item(self._ok("cadaclysm_view_show_text", ctypes.byref(t)), keeps=encoded)

    # -- overlays (1.24): a HUD over the whole window --
    def _overlay(self, item_id: int, anchor: int, keeps: Any = None) -> Overlay:
        item = Overlay(self, item_id, anchor, keeps)
        self._items[item_id] = item
        return item

    def show_overlay(self, shape: Any, anchor: str, x: float = 0.0, y: float = 0.0, *,
                     fill: Optional[Colour] = None, stroke: Optional[Colour] = None,
                     stroke_width: float = 1.0, order: int = 0) -> Overlay:
        """A 2D shape over the window, in pixels (one profile unit a pixel, y up), its origin hung
        `x`, `y` pixels inward from `anchor` ("top-left", "top", "top-right", "left", "centre",
        "right", "bottom-left", "bottom", "bottom-right": x away from the left edge for the left
        column and from the right edge for the right one, y down from the top for the top row and
        up from the bottom for the bottom one). `shape` is a blacksmith `Profile`, a list of them
        (one overlay, filled together by the even-odd rule), or rational cubic Beziers ((n, 4, 4)
        or sixteen numbers each, a profile's `beziers()`). A profile is a sketch, so it draws as
        its outline by default: the stroke is `stroke` where given ("none" for no stroke), else the
        profile's own colour, else white, `stroke_width` pixels wide; the fill only where `fill` is
        given ("none" for no fill) -- a panel needs one. Fill only: a `fill` and `stroke="none"`;
        neither a fill nor a stroke is refused. Lower `order` draws first (shapes, text and images share it).
        Drawn after everything else, never moved by the camera; a click on it picks it
        (`Pick["overlay"]`) and nothing beneath."""
        import numpy as np
        if hasattr(shape, "beziers") and callable(shape.beziers):
            profiles = [shape]
        elif isinstance(shape, (list, tuple)) and shape and all(hasattr(p, "beziers") and callable(p.beziers) for p in shape):
            profiles = list(shape)
        else:
            profiles = None
        own = None
        if profiles is not None:
            b = np.ascontiguousarray([v for p in profiles for v in p.beziers()], dtype=np.float32)
            own = next((p.colour for p in profiles if getattr(p, "colour", None) is not None), None)
        else:
            b = np.ascontiguousarray(shape, dtype=np.float32).reshape(-1)
        if b.size == 0 or b.size % 16:
            raise ValueError(f"show_overlay: 16 numbers a curve, at least one, not {b.size}")
        def _none(c):
            return isinstance(c, str) and c.strip().lower() == "none"
        if _none(stroke):
            stroke_rgba = None
        elif stroke is not None:
            stroke_rgba = _rgba(stroke, self._lib)
        elif own is not None:
            stroke_rgba = _f32(list(own)[:3] + [1.0], 4)
        else:
            stroke_rgba = _f32((1.0, 1.0, 1.0, 1.0), 4)
        fill_rgba = None if fill is None or _none(fill) else _rgba(fill, self._lib)
        if fill_rgba is None and stroke_rgba is None:
            raise ValueError("show_overlay: neither a fill nor a stroke")
        code = _anchor(anchor)
        o = _Overlay()
        o.size, o.anchor = ctypes.sizeof(_Overlay), code
        o.beziers, o.curve_count = b.ctypes.data_as(POINTER(c_float)), b.size // 16
        o.order = int(order)
        o.offset[:] = (float(x), float(y))
        if fill_rgba is not None:
            o.has_fill, o.fill_rgba = 1, fill_rgba
        if stroke_rgba is not None:
            o.has_stroke, o.stroke_rgba = 1, stroke_rgba
        o.stroke_width = float(stroke_width)
        return self._overlay(self._ok("cadaclysm_view_show_overlay", ctypes.byref(o)), code,
                             keeps=shape if profiles is not None else None)

    def show_overlay_text(self, text: str, anchor: str, x: float = 0.0, y: float = 0.0, *, size: float = 12.0,
                          colour: Colour = "white", box: Optional[Colour] = None, padding: float = 4.0,
                          font: int = 0, order: int = 0) -> Overlay:
        """Text over the window: its box hangs from `anchor` by the same point (its top-right
        corner for "top-right"), `x`, `y` pixels inward -- the box's padding included where it
        has one. `size`, `colour`, `box`, `padding` and `font` as `show_text`'s, in pixels;
        `set_text` changes it cheaply (a frame counter)."""
        code = _anchor(anchor)
        t = _Text()
        t.size = ctypes.sizeof(_Text)
        encoded = _text_bytes(text)
        t.text, t.mode, t.height = encoded, _TEXT_SCREEN, float(size)
        t.rgb[:] = _colour(colour, self._lib)[:3]
        t.align = code
        t.offset[:] = (float(x), float(y))
        if box is not None:
            t.box_rgba[:] = _rgba(box, self._lib)
        t.box_padding, t.on_top, t.font, t.order = float(padding), 1, int(font), int(order)
        return self._overlay(self._ok("cadaclysm_view_show_text", ctypes.byref(t)), code, keeps=encoded)

    def show_overlay_image(self, rgba: Any, width: int, height: int, anchor: str, x: float = 0.0, y: float = 0.0, *,
                           draw_width: float = 0.0, draw_height: float = 0.0, opacity: float = 1.0,
                           order: int = 0) -> Overlay:
        """An image over the window: `rgba` (`width` x `height` x 4 bytes -- bytes or an (h, w, 4)
        uint8 array -- rows top first, straight alpha), its box hanging from `anchor` by the same
        point, `x`, `y` pixels inward, drawn `draw_width` x `draw_height` pixels (0: its own size)
        at `opacity` (more than 0, at most 1)."""
        import numpy as np
        pixels = np.ascontiguousarray(np.frombuffer(rgba, dtype=np.uint8) if isinstance(rgba, (bytes, bytearray))
                                      else rgba, dtype=np.uint8)
        w, h = int(width), int(height)
        if pixels.size != w * h * 4:
            raise ValueError(f"show_overlay_image: {w} x {h} pixels need {w * h * 4} bytes (w * h * 4), not {pixels.size}")
        if not opacity > 0:
            raise ValueError(f"show_overlay_image: opacity {opacity}: more than 0, at most 1 (0 would be the library's 1)")
        code = _anchor(anchor)
        image = _OverlayImage()
        image.size, image.anchor = ctypes.sizeof(_OverlayImage), code
        image.rgba, image.width, image.height = pixels.ctypes.data_as(POINTER(ctypes.c_uint8)), w, h
        image.offset[:] = (float(x), float(y))
        image.extent[:] = (float(draw_width), float(draw_height))
        image.opacity, image.order = float(opacity), int(order)
        return self._overlay(self._ok("cadaclysm_view_show_overlay_image", ctypes.byref(image)), code)

    def show(self, obj: Any, rgb: Optional[Colour] = None) -> Item:
        """A `Solid`, `Scene` or `Node` by handle, a `Profile` or `NurbsCurve` (or a list of them) as its exact curves, an (n, 3) array as a
        triangle soup, or `(positions, indices)` as a mesh. `rgb`: text ("#rgb", "#rrggbb", a
        CSS name) or 3 numbers in 0..1; not for a scene or node, which keep their own."""
        kind = type(obj).__name__
        if kind == "Solid" and hasattr(obj, "_h"):
            return self.show_solid(obj, rgb=rgb)
        if kind == "Scene" and hasattr(obj, "placements"):
            return self.show_scene(obj)
        if kind == "Node" and hasattr(obj, "scene"):
            return self._show_node(obj)
        if self._is_nurbs(obj):
            return self.show_nurbs(obj, rgb=rgb)
        if isinstance(obj, (list, tuple)) and obj and all(self._is_nurbs(c) for c in obj):
            return self.show_nurbs(list(obj), rgb=rgb)
        if kind == "Profile" and hasattr(obj, "beziers"):
            return self.show_profiles(obj, rgb=rgb)
        if isinstance(obj, (list, tuple)) and obj and all(type(p).__name__ == "Profile" for p in obj):
            return self.show_profiles(list(obj), rgb=rgb)
        if isinstance(obj, tuple) and len(obj) == 2:
            return self.show_mesh(obj[0], obj[1], rgb=rgb)
        import numpy as np
        points = np.ascontiguousarray(obj, dtype=np.float32).reshape(-1, 3)
        if len(points) % 3:
            raise ValueError(f"a triangle soup is three points a triangle, not {len(points)}")
        return self.show_mesh(points, np.arange(len(points), dtype=np.uint32), rgb=rgb)

    def show_solid(self, solid: Any, tolerance: float = 0.05, rgb: Optional[Colour] = None,
                   finish: Optional[str] = None, material: Optional[str] = None,
                   opacity: Optional[float] = None, faces: Optional[Iterable[int]] = None) -> Item:
        """A kernel solid, read in place; `finish` "gloss", "satin" or "matte" (`Item.set_finish`),
        None the gloss every item shows with. `material` (1.21) "default", "plastic", "metal",
        "matte", "paint", "brushed" or "glass"; `opacity` 0..1 (1 opaque); `faces` the solid's
        face numbers to show alone, with no edges -- a trim's ghost (None: every face). The
        item's faces are numbered as the solid numbers them, `faces` or not."""
        if finish is not None and finish not in _FINISH:
            raise ValueError(f"finish: {finish!r} is not 'gloss', 'satin' or 'matte'")
        if material is not None and material not in _MATERIAL:
            raise ValueError(f"material: {material!r} is not 'default', 'plastic', 'metal', 'matte', "
                             "'paint', 'brushed' or 'glass'")
        packed = _rgb3(rgb, self._lib)
        rgb_arg = None if packed is None else packed[1]
        if material is None and opacity is None and faces is None:
            shown = self._ok("cadaclysm_view_show_solid", solid._h(), float(tolerance), rgb_arg)
        else:
            numbers = None if faces is None else [int(f) for f in faces]
            array = None if numbers is None else (c_uint32 * max(len(numbers), 1))(*numbers)
            shown = self._ok("cadaclysm_view_show_solid_faces", solid._h(), float(tolerance), rgb_arg,
                             _MATERIAL[material or "default"], 1.0 if opacity is None else float(opacity),
                             None if array is None else ctypes.cast(array, POINTER(c_uint32)),
                             0 if numbers is None else len(numbers))
        item = self._item(shown, solid)
        if finish not in (None, "gloss"):
            try:
                item.set_finish(finish)
            except BaseException:
                item.remove()
                raise
        return item

    def show_scene(self, scene: Any) -> Item:
        return self._item(self._ok("cadaclysm_view_show", scene._handle), scene)

    def _show_node(self, node):
        """The node's scene by handle with the siblings along the path from its root hidden:
        the other roots, and at every ancestor the children not on the path. The ancestors'
        own geometry stays visible; the node's subtree is untouched."""
        item = self.show_scene(node.scene)
        path = []
        n = node
        while n is not None:
            path.append(n)
            n = n.parent
        path.reverse()
        for root in node.scene.roots:
            if root.index != path[0].index:
                item.set_node_visible(root, False)
        for parent, child in zip(path, path[1:]):
            for sibling in parent.children:
                if sibling.index != child.index:
                    item.set_node_visible(sibling, False)
        return item

    def _show_profile(self, profile: Any, tolerance: float = 0.05, rgb: Optional[Colour] = None) -> Item:
        import numpy as np
        runs = profile.polylines(tolerance)
        pairs = [np.hstack((r[:-1], r[1:])) for r in runs if len(r) > 1]
        colour = rgb if rgb is not None else profile.colour
        return self.show_lines(np.concatenate(pairs) if pairs else np.empty((0, 6), "f4"), rgb=colour)

    def show_mesh(self, positions: Any, indices: Any, normals: Any = None, edges: Any = None,
                  rgb: Optional[Colour] = None, material: Optional[str] = None,
                  opacity: Optional[float] = None, colours: Any = None) -> Item:
        """`positions`/`indices`/`normals`/`edges` are read into the C struct via `.ctypes.data_as`
        pointers; the backing numpy arrays (`p`, `i`, `n`, `e`) are kept alive by staying local
        variables in scope for the whole call (no separate `keep` list is needed).

        The library has no field for a normals count -- it reads `vertex_count` of them, so a
        short `normals` would be read past its end; checked against `positions`, as the old
        `draw()` path did. `edges` carries no outside count either: `edge_count` is derived from
        its own size, so a short array cannot be over-read, but one that is not a whole number of
        segments (two points, six numbers, each) is refused rather than silently truncated.

        `material` (1.40: "default", "plastic", "metal", "matte", "paint", "brushed" or "glass")
        and `opacity` (0..1): where either is given the mesh is shaded so (`Item.set_look`) as it
        is shown -- refused, the mesh is taken away again and the refusal raised.

        `colours` (1.44): None, or one RGB (three numbers, 0..1) a vertex, painted over `rgb`,
        which stays the item's colour for a pick or a hover; checked against `positions` like
        `normals`. A component not finite is refused in the library's words."""
        import numpy as np
        if material is not None:
            _material(material, "show_mesh")
        p, pp = _floats(positions)
        i = np.ascontiguousarray(indices, dtype=np.uint32).reshape(-1)
        m = _Mesh()
        m.size, m.positions, m.vertex_count = ctypes.sizeof(_Mesh), pp, p.size // 3
        m.indices, m.index_count = i.ctypes.data_as(POINTER(c_uint32)), i.size
        if normals is not None:
            n, m.normals = _floats(normals)
            if n.size != p.size:
                raise ValueError(f"a mesh has {p.size // 3} positions but {n.size // 3} normals")
        if colours is not None:
            c, m.colours = _floats(colours)
            if c.size != p.size:
                raise ValueError(f"a mesh has {p.size // 3} positions but {c.size / 3:g} colours")
        if edges is not None:
            e, m.edges = _floats(edges)
            if e.size % 6:
                raise ValueError(f"edges is two points a segment (6 numbers), not {e.size}")
            m.edge_count = e.size // 6
        packed = _rgb3(rgb, self._lib)
        if packed is not None:
            m.rgb = packed[1]
        item = self._item(self._ok("cadaclysm_view_show_mesh", ctypes.byref(m)))
        if material is not None or opacity is not None:
            try:
                item.set_look(material or "default", 1.0 if opacity is None else float(opacity))
            except BaseException:
                item.remove()
                raise
        return item

    def show_fe_mesh(self, nodes: Any, elements: Any, kind: str = "tri3", *, kinds: Optional[Sequence[str]] = None,
                     values: Any = None, element_values: Any = None, ramp: str = "rainbow",
                     range: Optional[Sequence[float]] = None, edges: bool = False, displacements: Any = None,
                     deform_scale: Optional[float] = None, bands: int = 0) -> FeMesh:
        """A finite-element mesh (view ABI 1.45, OCCT's MeshVS): `nodes` an (n, 3) array, `elements`
        its elements' node numbers ((m, k) or flat) of `kind` ("tri3", "quad4", "tet4", "hex8",
        "wedge6", "pyramid5", numbered as VTK's linear cells; or the quadratic "tri6", "quad8",
        "tet10", "hex20", "wedge15", "pyramid13", numbered as VTK's quadratic cells and drawn
        curved through their edge nodes) -- or `kinds`, one a element, for a
        mesh of mixed kinds with `elements` flat. Its outer faces are drawn (a volume element's
        where no other element shares them), each corner in the colour its node's value (`values`,
        one a node, smooth between nodes) or its element's (`element_values`, one an element, each
        element flat) takes on `ramp` over `range` (low, high; None: the values' own); NaN grey,
        neither array the default colour. `edges`: each outer face's own edges drawn. A `FeMesh`
        item whose `range` is the one used. `displacements` (an (n, 3) array, one row a node): the
        mesh drawn deformed (OCCT's MeshVS_DeformedDataSource), each node moved by its row times
        `deform_scale` (None: the largest displacement a tenth of the nodes' extent); show the
        mesh again without them for the undeformed shape. `bands` (up to 256): banded contours,
        the range cut into that many even bands, each face split where a band ends and each piece
        flat in its band's middle colour. ViewError where the library draws no
        vertex colours (the render view library) or refuses the mesh."""
        import numpy as np
        if values is not None and element_values is not None:
            raise ValueError("show_fe_mesh: give values a node or element_values, not both")
        p, pp = _floats(nodes)
        if p.size == 0 or p.size % 3:
            raise ValueError(f"show_fe_mesh: nodes is three numbers a node, not {p.size}")
        e = np.ascontiguousarray(elements, dtype=np.uint32).reshape(-1)
        m = _FeMesh()
        m.size, m.node_count, m.nodes = ctypes.sizeof(_FeMesh), p.size // 3, pp
        m.elements = e.ctypes.data_as(POINTER(c_uint32))
        if kinds is not None:
            k = np.ascontiguousarray([FE_KINDS[_fe_kind(x)] for x in kinds], dtype=np.uint32)
            m.element_kinds, m.element_count = k.ctypes.data_as(POINTER(c_uint32)), k.size
        else:
            code = FE_KINDS[_fe_kind(kind)]
            per = (3, 4, 4, 8, 6, 5, 6, 8, 10, 20, 15, 13)[code]
            if e.size == 0 or e.size % per:
                raise ValueError(f"show_fe_mesh: {e.size} node numbers are no whole {kind} elements of {per}")
            m.element_kind, m.element_count = code, e.size // per
        if values is not None:
            v, m.values = _floats(values)
            if v.size != m.node_count:
                raise ValueError(f"show_fe_mesh: {v.size} values for {m.node_count} nodes")
        if element_values is not None:
            ev, m.element_values = _floats(element_values)
            if ev.size != m.element_count:
                raise ValueError(f"show_fe_mesh: {ev.size} element values for {m.element_count} elements")
        m.ramp = _ramp(ramp, "show_fe_mesh")
        m.edges = 1 if edges else 0
        if displacements is not None:
            dv, m.displacements = _floats(displacements)
            if dv.size != p.size:
                raise ValueError(f"show_fe_mesh: {dv.size} displacement numbers for {m.node_count} nodes: three a node")
        if deform_scale is not None:
            if not float(deform_scale) > 0 or float(deform_scale) == float("inf"):
                raise ValueError(f"show_fe_mesh: deform_scale {deform_scale}: finite and positive, or None for the automatic one")
            m.deform_scale = float(deform_scale)
        if not 0 <= int(bands) <= 256:
            raise ValueError(f"show_fe_mesh: {bands} bands: 0 (smooth) to 256")
        m.bands = int(bands)
        if range is not None:
            low, high = (float(x) for x in range)
            if not low < high:
                raise ValueError(f"show_fe_mesh: range {low:g}..{high:g}: the smaller first, not equal")
            m.range[:] = (low, high)
        out = (c_float * 2)()
        item_id = self._ok("cadaclysm_view_show_fe_mesh", ctypes.byref(m), out)
        item = FeMesh(self, item_id, (out[0], out[1]))
        self._items[item_id] = item
        return item

    def show_fe_vectors(self, points: Any, vectors: Any, *, ramp: str = "rainbow", colour: Optional[Colour] = None,
                        scale: Optional[float] = None, range: Optional[Sequence[float]] = None) -> FeMesh:
        """Vectors as arrows (view ABI 1.45, OCCT's MeshVS_VectorPrsBuilder): from each of
        `points` (an (n, 3) array: nodes, element centres) along its row of `vectors` ((n, 3)),
        `|v| * scale` model units long (`scale` None: the longest arrow a tenth of the points'
        bounding box diagonal), a solid shaft and cone head, each arrow in the colour its magnitude
        takes on `ramp` over `range` (low, high; None: the magnitudes' own) -- or every arrow in
        `colour`. A zero or NaN vector draws nothing. A `FeMesh` item whose `range` is the
        magnitudes' range used, for `show_colour_scale`. ViewError where the library draws no
        vertex colours (the render view library) or refuses them (no vector has a length)."""
        p, pp = _floats(points)
        if p.size == 0 or p.size % 3:
            raise ValueError(f"show_fe_vectors: points is three numbers a point, not {p.size}")
        d, dp = _floats(vectors)
        if d.size != p.size:
            raise ValueError(f"show_fe_vectors: {d.size // 3 if d.size % 3 == 0 else d.size} vectors for {p.size // 3} points")
        m = _FeVectors()
        m.size, m.point_count, m.points, m.vectors = ctypes.sizeof(_FeVectors), p.size // 3, pp, dp
        m.ramp = _ramp(ramp, "show_fe_vectors")
        if colour is not None:
            m.has_rgb = 1
            m.rgb[:] = _colour(colour, self._lib)[:3]
        if scale is not None:
            if not float(scale) > 0:
                raise ValueError(f"show_fe_vectors: scale {scale}: positive, or None for the automatic one")
            m.scale = float(scale)
        if range is not None:
            low, high = (float(x) for x in range)
            if not low < high:
                raise ValueError(f"show_fe_vectors: range {low:g}..{high:g}: the smaller first, not equal")
            m.range[:] = (low, high)
        out = (c_float * 2)()
        item_id = self._ok("cadaclysm_view_show_fe_vectors", ctypes.byref(m), out)
        item = FeMesh(self, item_id, (out[0], out[1]))
        self._items[item_id] = item
        return item

    def show_colour_scale(self, range: Sequence[float], anchor: str = "top-right", x: float = 0.0, y: float = 0.0, *,
                          ramp: str = "rainbow", title: Optional[str] = None, labels: Optional[int] = None,
                          bar: Sequence[float] = (18.0, 200.0), text_size: float = 12.0, order: int = 0,
                          bands: int = 0) -> Overlay:
        """A colour scale over the window (view ABI 1.45, OCCT's AIS_ColorScale): `ramp`'s bar,
        `range[0]` at its bottom and `range[1]` at its top (a `FeMesh`'s `range`), `labels`
        values beside it (2 to 64), `title` over it, white on a dark box hung `x`, `y` pixels
        inward from `anchor`; `bar` its width and height and `text_size` the text's height, in
        pixels. `bands`: the bar in that many even steps (up to 256), as a banded `show_fe_mesh`'s;
        `labels` None: 5, or a value at each step's end with `bands`. An `Overlay`: moved and
        removed as one. ViewError where the library draws no overlay images (the terminal and
        render view libraries)."""
        code = _anchor(anchor)
        s = _ColourScale()
        s.size, s.ramp, s.anchor = ctypes.sizeof(_ColourScale), _ramp(ramp, "show_colour_scale"), code
        s.range[:] = _f32(range, 2)
        s.labels, s.order, s.bands = 0 if labels is None else int(labels), int(order), int(bands)
        s.offset[:] = (float(x), float(y))
        s.bar[:] = _f32(bar, 2)
        s.text_height = float(text_size)
        encoded = None if title is None else _text_bytes(title)
        s.title = encoded
        return self._overlay(self._ok("cadaclysm_view_show_colour_scale", ctypes.byref(s)), code)

    def _orientation(self, call: str, anchor: str, x: float, y: float, side: Optional[float], order: int) -> Overlay:
        code = _anchor(anchor)
        s = _Orientation()
        s.size, s.anchor, s.order = ctypes.sizeof(_Orientation), code, int(order)
        s.offset[:] = (float(x), float(y))
        s.side = 0.0 if side is None else float(side)
        return self._overlay(self._ok(call, ctypes.byref(s)), code)

    def show_view_cube(self, anchor: str = "top-right", x: float = 0.0, y: float = 0.0, *,
                       side: Optional[float] = None, order: int = 0) -> Overlay:
        """A view cube over the window (view ABI 1.45, OCCT's AIS_ViewCube): a cube in the world's
        axes, each face named, turning with the camera, `side` pixels square (None: 96) hung `x`,
        `y` pixels inward from `anchor`. A `View.pick` over one of its faces answers the cube's id
        with `overlay` True and `face` the face's number (`CUBE_FACES`; pass it to
        `aim_cube_face`); beside its faces a pick goes through. An `Overlay`: moved and removed
        as one. ViewError where the library draws no overlay images (the terminal and render
        view libraries)."""
        return self._orientation("cadaclysm_view_show_view_cube", anchor, x, y, side, order)

    def show_trihedron(self, anchor: str = "bottom-left", x: float = 0.0, y: float = 0.0, *,
                       side: Optional[float] = None, order: int = 0) -> Overlay:
        """The world's axes over the window (view ABI 1.45, OCCT's AIS_Trihedron as a corner
        widget): X red, Y green, Z blue, turning with the camera, `side` pixels square (None:
        80) hung `x`, `y` pixels inward from `anchor`. A pick goes through it. An `Overlay`.
        ViewError where the library draws no overlay images."""
        return self._orientation("cadaclysm_view_show_trihedron", anchor, x, y, side, order)

    def aim_cube_face(self, face: Union[int, str]) -> None:
        """Viewport 0's camera turned to look square into view cube face `face` -- a name of
        `CUBE_FACES` or the number a pick over the cube answered (view ABI 1.45). ValueError for
        an unknown name; ViewError for a camera that cannot be aimed or a number past the six."""
        if isinstance(face, str):
            if face not in CUBE_FACES:
                raise ValueError(f"aim_cube_face: face {face!r}: one of {', '.join(CUBE_FACES)}")
            face = CUBE_FACES[face]
        self._ok("cadaclysm_view_aim_cube_face", int(face))

    def show_instances(self, source: Any, placements: Iterable[Sequence[float]],
                       colours: Optional[Iterable[Optional[Colour]]] = None) -> Item:
        """Item `source`'s (an `Item` or its id) triangles drawn at each placement as one new
        item (1.40), uploaded once: 16 numbers a placement, column-major, world from the source's
        own coordinates (the source's placement is not applied). `colours` None, or one colour a
        placement -- None for one with no colour of its own. The source's material and opacity
        (`Item.set_look`) are the instances'; the source stays shown. Picked, the item answers
        the instance hit as `node`. ViewError where the library draws no instances (the
        terminal), the source has no triangles, or a placement is not invertible."""
        doubles, count, rgb = _instances(placements, colours, self._lib, "show_instances")
        shown = self._ok("cadaclysm_view_show_instances", _u32(_item_id(source), "source"), doubles, count, rgb)
        return self._item(shown, source if isinstance(source, Item) else None)

    def show_decal(self, target: Any, image: Union[bytes, bytearray, memoryview], *, centre: Sequence[float],
                   width: float, height: float, projection: str = "planar",
                   right: Optional[Sequence[float]] = None, up: Optional[Sequence[float]] = None,
                   axis: Optional[Sequence[float]] = None, towards: Optional[Sequence[float]] = None,
                   depth: float = 0.0, mode: str = "overlay", repeat: Sequence[float] = (1.0, 1.0),
                   faces: Optional[Iterable[int]] = None) -> Item:
        """An encoded image (PNG, JPEG, WebP or KTX2 bytes) laid on item `target`'s (an `Item`
        or its id) faces as a new item (1.40), in the target's own coordinates: it follows the
        target's placement, visibility and layer, and goes when the target goes.

        `projection` "planar": the image centred at `centre`, its x along `right`, its y along
        `up`, `width` by `height` model units; only surface within `depth / 2` of its plane
        takes it (0: any). "cylindrical": `centre` a point on the axis level with the image,
        `axis` (the image's y) and `towards` (from the axis to the image's centre) -- `right`
        and `up` are taken in their place too -- and `width` the arc length at the surface.
        `mode` "overlay" (printed over the faces) or "replace" (in place of the triangles it
        covers, the image repeating, a texel under half alpha a hole); `repeat` how often the
        image repeats across and up; `faces` the face numbers that take it (None: every face).
        ValueError for an unknown projection or mode; ViewError where the library refuses."""
        if projection not in _DECAL_PROJECTIONS:
            raise ValueError(f"show_decal: projection {projection!r} is not 'planar' or 'cylindrical'")
        if mode not in _DECAL_MODES:
            raise ValueError(f"show_decal: mode {mode!r} is not 'overlay' or 'replace'")
        x = right if right is not None else axis
        y = up if up is not None else towards
        names = ("right", "up") if projection == "planar" else ("axis", "towards")
        if x is None or y is None:
            raise ValueError(f"show_decal: a {projection} decal needs {names[0]} and {names[1]}")
        data = bytes(image)
        buffer = (ctypes.c_uint8 * max(len(data), 1)).from_buffer_copy(data or b"\0")
        d = _Decal()
        d.size, d.image, d.image_len = ctypes.sizeof(_Decal), ctypes.cast(buffer, POINTER(ctypes.c_uint8)), len(data)
        d.projection, d.mode = _DECAL_PROJECTIONS[projection], _DECAL_MODES[mode]
        d.centre[:], d.right[:], d.up[:] = _vec3(centre, "centre"), _vec3(x, names[0]), _vec3(y, names[1])
        d.width, d.height, d.depth = float(width), float(height), float(depth)
        r = [float(v) for v in repeat]
        if len(r) != 2:
            raise ValueError(f"show_decal: repeat is 2 numbers, not {len(r)}")
        d.repeat[:] = r
        if faces is not None:
            numbers = [_u32(int(f), "face") for f in faces]
            array = (c_uint32 * max(len(numbers), 1))(*numbers)
            d.faces, d.face_count = ctypes.cast(array, POINTER(c_uint32)), len(numbers)
        shown = self._ok("cadaclysm_view_show_decal", _u32(_item_id(target), "target"), ctypes.byref(d))
        return self._item(shown)

    def set_material(self, item: Any, wgsl: Optional[str] = None, reflection: Union[str, Dict[str, Any], None] = None,
                     values: Optional[Dict[str, Any]] = None, textures: Optional[Dict[Any, Any]] = None) -> None:
        """Item `item` (an `Item` or its id) drawn through a compiled material (1.41): `wgsl` and
        `reflection` (its JSON text, or the dict) as shadewire writes them for WGSL --
        `materials.compile` makes both: `view.set_material(item, **materials.compile(...))` --
        `values` None or uniform names to a number or a list of numbers, `textures` None or a
        texture's reflection `file` (or its index) to its encoded image bytes, each given after
        with `set_material_texture`. `wgsl` None draws the item as before. ViewError where the
        library refuses (the item not shown or with no triangles, a reflection or value that
        does not fit, a library that draws no compiled materials), in its words."""
        target = _u32(_item_id(item), "item")
        if wgsl is None:
            self._ok("cadaclysm_view_set_material", target, None, None, None)
            return
        if reflection is None:
            raise ValueError("set_material: a material needs its reflection (shadewire's JSON) with its wgsl")
        text = reflection if isinstance(reflection, str) else json.dumps(reflection)
        packed = None
        if values:
            packed = json.dumps({str(k): _material_value(v, str(k)) for k, v in values.items()})
        self._ok("cadaclysm_view_set_material", target, _text_bytes(wgsl), _text_bytes(text),
                 None if packed is None else packed.encode("utf-8"))
        for name, data in (textures or {}).items():
            self.set_material_texture(target, name, data)

    def set_material_value(self, item: Any, name: str, value: Union[float, Sequence[float]]) -> None:
        """One uniform of item `item`'s material set (1.41): a number, or a list of numbers (3 for
        a colour3) -- its pipeline kept, only its block written. ViewError where the item has no
        material, the material has no uniform `name` (the error names those it has) or it takes
        another count."""
        value = _material_value(value, str(name))
        floats = [value] if isinstance(value, float) else value
        array = (c_float * max(len(floats), 1))(*floats)
        self._ok("cadaclysm_view_set_material_value", _u32(_item_id(item), "item"), _text_bytes(str(name)),
                 array, len(floats))

    def set_material_texture(self, item: Any, name: Union[str, int], data: Union[bytes, bytearray, memoryview]) -> None:
        """One texture of item `item`'s material given an encoded image (PNG, JPEG, WebP or KTX2
        bytes), by its reflection `file` or its index (1.41), replacing one given before.
        ViewError where the item has no material, the material has no such texture or the image
        does not decode."""
        raw = bytes(data)
        buffer = (ctypes.c_uint8 * max(len(raw), 1)).from_buffer_copy(raw or b"\0")
        self._ok("cadaclysm_view_set_material_texture", _u32(_item_id(item), "item"), _text_bytes(str(name)),
                 ctypes.cast(buffer, POINTER(ctypes.c_uint8)), len(raw))

    def set_samples(self, samples: int) -> None:
        """How many frames a resting view and an image average (1.41), at most 256: translucency
        (a hashed alpha) converges to the exact blend and edges are anti-aliased. 0 (the
        default): 16 where something is translucent, one where nothing is. ViewError above 256
        or where the library draws no averaged stills (the terminal)."""
        self._ok("cadaclysm_view_set_samples", _u32(int(samples), "samples"))

    def samples(self) -> int:
        """The frames `set_samples` set (0: automatic)."""
        return int(self._call("cadaclysm_view_samples"))

    def show_lines(self, segments: Any, rgb: Optional[Colour] = None) -> Item:
        """Segments as (n, 6) or (n, 2, 3): two points each."""
        s, sp = _floats(segments)
        packed = _rgb3(rgb, self._lib)
        return self._item(self._ok("cadaclysm_view_show_lines", sp, s.size // 6, None if packed is None else packed[1]))

    def show_points(self, positions: Any, colour: Optional[Colour] = None, size_px: float = 8.0) -> Item:
        """Points as (n, 3) or a flat run of three numbers each: a disc `size_px` device pixels
        across (1 to 64) at each, in `colour` (default: the edge colour), as one item. A point
        does not pick; the item is framed by its points' box. The library refuses a number that
        is not finite and a size outside 1..64, and the refusal is raised here."""
        p, pp = _floats(positions)
        if p.size % 3:
            raise ValueError(f"show_points takes three numbers a point, not {p.size}")
        packed = _rgb3(colour, self._lib)
        return self._item(self._ok("cadaclysm_view_show_points", pp, p.size // 3, None if packed is None else packed[1],
                                   float(size_px)))

    def show_curves(self, beziers: Any, rgb: Optional[Colour] = None) -> Item:
        """(n, 4, 4): n rational cubic Béziers, four `x, y, z, w` control points each."""
        import numpy as np
        b = np.ascontiguousarray(beziers, dtype=np.float32)
        if b.ndim == 2 and b.shape == (4, 4):
            b = b[None]
        if b.ndim != 3 or b.shape[1:] != (4, 4):
            raise ValueError(f"show_curves takes (n, 4, 4) control points, not {b.shape}")
        packed = _rgb3(rgb, self._lib)
        return self._item(self._ok("cadaclysm_view_show_curves", b.ctypes.data_as(POINTER(c_float)), len(b),
                                   None if packed is None else packed[1]))

    def show_profiles(self, profiles: Any, rgb: Optional[Colour] = None) -> Item:
        """One profile or a list of them, drawn exact as their curves (`Profile.beziers()`) in
        their plane at z = 0: one item in one colour (`rgb`, else the curve colour)."""
        def is_profile(p: Any) -> bool:
            return type(p).__name__ == "Profile" and hasattr(p, "beziers")
        shapes = [profiles] if is_profile(profiles) else list(profiles) if isinstance(profiles, (list, tuple)) else None
        if shapes is None or not all(is_profile(p) for p in shapes):
            raise ValueError("show_profiles takes profiles")
        if not shapes:
            raise ValueError("show_profiles: no profiles")
        import numpy as np
        beziers = [np.asarray(p.beziers(), dtype=np.float64) for p in shapes]
        seg_lists = [np.asarray(p.bezier_segments(), dtype=np.uint32) for p in shapes]
        for i, (b, sg) in enumerate(zip(beziers, seg_lists)):
            if len(b) != 16 * len(sg):
                raise ValueError(f"show_profiles: profile {i}: {len(b)} Bezier numbers for {len(sg)} segment indices")
        flat = np.ascontiguousarray(np.concatenate(beziers))
        segs = np.ascontiguousarray(np.concatenate(seg_lists))
        counts = np.ascontiguousarray([len(b) // 16 for b in beziers], dtype=np.uint32)
        packed = _rgb3(rgb, self._lib)
        return self._item(self._ok("cadaclysm_view_show_profiles", flat.ctypes.data_as(POINTER(c_double)),
                                   len(segs), segs.ctypes.data_as(POINTER(c_uint32)),
                                   counts.ctypes.data_as(POINTER(c_uint32)), len(counts),
                                   None if packed is None else packed[1]))

    @staticmethod
    def _is_nurbs(c: Any) -> bool:
        return type(c).__name__ == "NurbsCurve" and hasattr(c, "knots")

    def show_nurbs(self, curves: Any, rgb: Optional[Colour] = None) -> Item:
        """One kernel `NurbsCurve` or a list of them, drawn exact, as one item in one colour
        (`rgb`, else the curve colour). Curve i is node i; a pick's `segment` is the Bezier piece
        hit and `t` the curve parameter there."""
        shapes = [curves] if self._is_nurbs(curves) else list(curves) if isinstance(curves, (list, tuple)) else None
        if shapes is None or not all(self._is_nurbs(c) for c in shapes):
            raise ValueError("show_nurbs takes NURBS curves")
        if not shapes:
            raise ValueError("show_nurbs: no curves")
        import numpy as np
        degrees, counts, controls, knots = [], [], [], []
        for i, c in enumerate(shapes):
            pts, w, ks, degree = list(c.control_points), list(c.weights), list(c.knots), c.degree
            if isinstance(degree, bool) or not isinstance(degree, int) or not 0 <= degree <= 0xFFFFFFFF:
                raise ValueError(f"show_nurbs: curve {i}: degree {degree!r}")
            if not pts:
                raise ValueError(f"show_nurbs: curve {i}: no control points")
            if any(len(p) != 3 for p in pts):
                raise ValueError(f"show_nurbs: curve {i}: a control point is not 3 numbers")
            if len(w) != len(pts):
                raise ValueError(f"show_nurbs: curve {i}: {len(w)} weights for {len(pts)} control points")
            if len(ks) != len(pts) + degree + 1:
                raise ValueError(f"show_nurbs: curve {i}: {len(ks)} knots, not {len(pts) + degree + 1} (control points + degree + 1)")
            degrees.append(degree)
            counts.append(len(pts))
            controls.extend(v for p, wt in zip(pts, w) for v in (*p, wt))
            knots.extend(ks)
        d = np.ascontiguousarray(degrees, dtype=np.uint32)
        n = np.ascontiguousarray(counts, dtype=np.uint32)
        cp = np.ascontiguousarray(controls, dtype=np.float64)
        kn = np.ascontiguousarray(knots, dtype=np.float64)
        packed = _rgb3(rgb, self._lib)
        return self._item(self._ok("cadaclysm_view_show_nurbs", d.ctypes.data_as(POINTER(c_uint32)),
                                   n.ctypes.data_as(POINTER(c_uint32)), len(shapes), cp.ctypes.data_as(POINTER(c_double)),
                                   kn.ctypes.data_as(POINTER(c_double)), None if packed is None else packed[1]))

    def show_glyphs(self, at: Any, kind: str, size_pt: float = 12.0, colour: Optional[Colour] = None,
                    dir: Any = None) -> Item:
        """Drafting symbols of one `kind` -- "arrow", "tick", "cross", "square", "triangle",
        "parallel", "perpendicular", "coincident", "tangent", "fixed", "horizontal" or
        "vertical" -- at the points `at` ((n, 3)), each `size_pt` points across at any zoom,
        in `colour` (default: the edge colour), turned to `dir` ((n, 3), as projected on
        the screen; None: unturned). Glyph i is node i: it picks as the item and node i."""
        if kind not in _GLYPH_KINDS:
            raise ValueError(f"show glyphs: {kind!r} is not a glyph kind ({', '.join(_GLYPH_KINDS)})")
        a, ap = _floats(at)
        if a.size % 3:
            raise ValueError(f"show_glyphs takes three numbers a point, not {a.size}")
        dp = None
        if dir is not None:
            d, dp = _floats(dir)
            if d.size != a.size:
                raise ValueError(f"show_glyphs has {a.size // 3} points but {d.size // 3} directions")
        packed = _rgb3(colour, self._lib)
        return self._item(self._ok("cadaclysm_view_show_glyphs", ap, dp, a.size // 3, _GLYPH_KINDS[kind], float(size_pt),
                                   None if packed is None else packed[1]))

    def show_image(self, corners: Any, rgba: Any, opacity: float = 1.0) -> Item:
        """`rgba` (h, w, 4) uint8, rows top first, on the quad `corners` (bottom-left,
        bottom-right, top-right, top-left)."""
        import numpy as np
        pixels = np.ascontiguousarray(rgba, dtype=np.uint8)
        if pixels.ndim != 3 or pixels.shape[2] != 4:
            raise ValueError(f"show_image takes (h, w, 4) rgba, not {pixels.shape}")
        image = _Image()
        image.size, image.corners = ctypes.sizeof(_Image), _f32(np.asarray(corners, float).reshape(-1), 12)
        image.rgba = pixels.ctypes.data_as(POINTER(ctypes.c_uint8))
        image.height, image.width = pixels.shape[:2]
        image.opacity = float(opacity)
        return self._item(self._ok("cadaclysm_view_show_image", ctypes.byref(image)))

    def show_machining(self, programs: Sequence[Tuple[Dict[str, Any], str]],
                       stock: Tuple[Sequence[float], Sequence[float]],
                       part: Optional[Tuple[Any, Any]] = None, *, cell: Optional[float] = None,
                       tolerance: Optional[float] = None, skin: Optional[float] = None,
                       rapid_rate: Optional[float] = None) -> Machining:
        """A CAM job on a stock, paused at its start: `programs` in run order as
        `(tool, gcode)` -- `tool` a dict of `number`, `shape` ("flat", "ball", "drill",
        "vbit", "bullnose"), `diameter`, and `flute_length`, `angle` (a V-bit's included angle, radians), `corner_radius`
        (a bull-nose's) where given; `stock` as `(min, max)`; `part` as `(positions, indices)`
        for colouring by deviation. `cell`, `tolerance` (0.05), `skin` (0.3) and `rapid_rate`
        (5000 mm/min) default as the library's. Play it with `play()`."""
        made = [_program(tool, gcode) for tool, gcode in programs]
        array = (_Program * len(made))(*made)
        m = _Machining()
        m.size, m.program_count, m.programs = ctypes.sizeof(_Machining), len(made), array
        (x0, y0, z0), (x1, y1, z1) = stock
        m.stock_min[:], m.stock_max[:] = (float(x0), float(y0), float(z0)), (float(x1), float(y1), float(z1))
        keep = [array, made]
        if part is not None:
            p, i, vertices, count = _part_arrays(*part)
            keep += [p, i]
            m.part_positions, m.part_indices = _ptr(p, c_float), _ptr(i, c_uint32)
            m.part_vertex_count, m.part_index_count = vertices, count
        m.cell, m.tolerance, m.rapid_rate = float(cell or 0.0), float(tolerance or 0.0), float(rapid_rate or 0.0)
        if skin is not None:
            m.skin, m.skin_set = float(skin), 1
        item_id = self._ok("cadaclysm_view_show_machining", ctypes.byref(m))
        item = Machining(self, item_id)
        self._items[item_id] = item
        return item

    # -- the timeline --
    def play(self, speed: float = 1.0) -> None:
        """Play the timeline at `speed` times real time. It stops at its end unless `set_loop()` is
        on; `play` at the end starts it again from 0."""
        self._ok("cadaclysm_view_timeline_play", float(speed))

    def pause(self) -> None:
        self._ok("cadaclysm_view_timeline_pause")

    def seek(self, seconds: float) -> None:
        """Set the clock, clamped to [0, duration]."""
        self._ok("cadaclysm_view_timeline_seek", float(seconds))

    def set_loop(self, on: bool = True) -> None:
        self._ok("cadaclysm_view_timeline_set_loop", bool(on))

    @property
    def time(self) -> float:
        return float(self._call("cadaclysm_view_timeline_time"))

    @property
    def duration(self) -> float:
        return float(self._call("cadaclysm_view_timeline_duration"))

    @property
    def playing(self) -> bool:
        return bool(self._call("cadaclysm_view_timeline_playing"))

    def status(self) -> List[str]:
        """One line per track at the clock's time, e.g. "move 370 of 638 · T1 flat 6 mm · X12.3 Y-4.0 Z7.0"."""
        n = self._call("cadaclysm_view_timeline_status", None, 0)
        while n:
            buf = ctypes.create_string_buffer(n + 1)
            got = self._call("cadaclysm_view_timeline_status", buf, n + 1)
            if got < n + 1:
                n = got  # 0: the line emptied between the two calls
                break
            n = got      # the line grew between the two calls: ask again with room for it
        if not n:
            return []
        return buf.value.decode("utf-8", "replace").split("\n")

    def play_animation(self, animation: Any, bindings: Iterable[Any]) -> int:
        """Plays a kernel `Animation` (cadaclysm_blacksmith's) on the timeline: each binding an
        `AnimationBinding` (or a `(target, item)` / `(target, item, node)` tuple) driving shown
        items or their nodes by one of the animation's targets -- placement, visibility, colour
        and ghosting, as the animation's tracks say. The view plays its own copy: the animation
        may be changed or closed after. Answers the track's id, for `remove_track`; the clock is
        `play`, `seek` and `pause`'s. Raises ViewError with the library's reason (an unknown
        item or node, a target bound twice, a node scaled, no kernel loaded, a library with no
        timeline)."""
        array, keep = _bindings(bindings)
        handle = None if animation is None else animation._h()  # None: the library's own refusal
        track = self._ok("cadaclysm_view_play_animation", handle, array, len(keep))
        return int(track)

    def remove_track(self, track: int) -> None:
        """Takes animation track `track` (`play_animation`'s id) off the timeline, putting back
        what it drove as it was when it began to play. ViewError for no such track."""
        self._ok("cadaclysm_view_timeline_remove", _u32(int(track), "track"))

    def set_item_visible(self, item: Any, visible: bool) -> None:
        """Hides an item (an `Item` or its id) whole, or shows it again: hidden, it draws
        nothing, is never picked or snapped and is left out of every framing; shown, it draws
        only while its layer is shown too."""
        self._ok("cadaclysm_view_set_item_visible", _u32(_item_id(item), "item"), bool(visible))

    def set_node_ghosts(self, item: Any, nodes: Optional[Iterable[Any]]) -> None:
        """Draws exactly `nodes` (`Node`s or indices) of `item` (an `Item` or its id) x-ray,
        each node alone (the render view library: its subtree), replacing the item's previous ghosts; None (or no nodes) clears them."""
        item_id = _u32(_item_id(item), "item")
        if nodes is None:
            self._ok("cadaclysm_view_set_node_ghosts", item_id, None, 0)
            return
        indices = [_u32(_node_index(n), "node") for n in nodes]
        array = (c_uint32 * max(len(indices), 1))(*indices)
        self._ok("cadaclysm_view_set_node_ghosts", item_id, ctypes.cast(array, POINTER(c_uint32)), len(indices))

    def set_point_state_colours(self, hover: Optional[Colour] = None, selected: Optional[Colour] = None,
                                first: Optional[Colour] = None) -> None:
        """The colours hover, selected and first points draw in; None restores that state's
        default (hover #9CD3FF, selected and first #378ADD)."""
        args = [None if c is None else _f32(_colour(c, self._lib), 3) for c in (hover, selected, first)]
        self._void("cadaclysm_view_set_point_state_colours", *args)

    def set_viewport_label(self, index: int, text: Optional[str], colour: Optional[Colour] = None) -> None:
        """Name viewport `index`: `text` top left inside it at 12 points in `colour` (white by
        default); None clears it. Kept across `set_viewport_rects`, and across `set_viewports`
        while viewport `index` still exists (`set_viewports(None)` keeps index 0's).
        A pick on it answers `viewport_label`."""
        raw = None if text is None else _text_bytes(text)
        self._ok("cadaclysm_view_set_viewport_label", _u32(index, "viewport"), raw,
                 None if colour is None else _f32(_colour(colour, self._lib), 3))

    def set_viewport_border(self, index: int, colour: Optional[Colour]) -> None:
        """Frame viewport `index` in `colour`, one point wide inside its edge; None clears it."""
        self._ok("cadaclysm_view_set_viewport_border", _u32(index, "viewport"),
                 None if colour is None else _f32(_colour(colour, self._lib), 3))

    def _clear(self):
        for item in list(self._items.values()):
            item.remove()

    # -- the camera --
    def orbit(self, dx: float, dy: float) -> None: self._void("cadaclysm_view_orbit", float(dx), float(dy))
    def pan(self, dx: float, dy: float) -> None: self._void("cadaclysm_view_pan", float(dx), float(dy))
    def zoom(self, steps: float) -> None: self._void("cadaclysm_view_zoom", float(steps))
    def look(self, dx: float, dy: float) -> None: self._void("cadaclysm_view_look", float(dx), float(dy))
    def dolly(self, ratio: float) -> None: self._void("cadaclysm_view_dolly", float(ratio))
    def set_orthographic(self, on: bool = True) -> None: self._void("cadaclysm_view_set_orthographic", bool(on))
    def frame(self) -> None: self._ok("cadaclysm_view_frame", 0)

    def set_camera(self, eye: Sequence[float], target: Sequence[float], up: Optional[Sequence[float]] = None,
                   viewport: int = 0) -> None:
        """Puts viewport `viewport`'s camera at `eye` looking at `target` (world; 1.40), keeping
        its projection: an orbit camera orbits `target` at the eye's distance, its up the
        scene's; a fly camera stands at `eye`; an ortho camera turns square to the view, centred
        on `target`, `up` (3 numbers; None: the scene's up) its screen up -- `up` is read by an
        ortho camera only. ViewError for `eye` on `target`, a value not finite, a fixed camera or
        no such viewport; the render view library refuses it."""
        e, t = _f64(eye, 3), _f64(target, 3)
        u = None if up is None else _f32(up, 3)
        self._ok("cadaclysm_view_look_at", _u32(viewport, "viewport"), e, t, u)

    def camera(self, viewport: int = 0) -> Tuple[Tuple[float, float, float], Tuple[float, float, float],
                                                    Tuple[float, float, float]]:
        """Viewport `viewport`'s camera as `set_camera` takes it (1.40): `(eye, target, up)`,
        world, `up` of unit length -- an orbit camera's target, a fly camera's point ahead, an
        ortho camera's centre. ViewError past the last viewport."""
        e, t, u = (c_double * 3)(), (c_double * 3)(), (c_float * 3)()
        self._ok("cadaclysm_view_looking_at", _u32(viewport, "viewport"), e, t, u)
        return tuple(e), tuple(t), tuple(u)

    def project(self, point: Sequence[float], viewport: int = 0) -> Optional[Tuple[float, float]]:
        """Where world `point` (3 numbers) is on viewport `viewport` (1.44): `(x, y)` in
        physical pixels from the viewport's top left, y down -- the pixel `pick(x, y, viewport)`
        reads at the point -- as the next frame will draw it (a camera moved since counts). Not
        clipped to the viewport. None for a point behind the eye. ViewError past the last
        viewport or for a point that is not finite."""
        out = (c_double * 2)()
        self._ok("cadaclysm_view_project_in", _u32(viewport, "viewport"), _f64(point, 3), out)
        if math.isnan(out[0]) or math.isnan(out[1]):
            return None
        return out[0], out[1]

    def set_double_click_frames(self, on: bool) -> None:
        """Whether a double click frames what it hit (off by default: it is a pick answered
        with `clicks` 2 and the camera stays). Applies where the view takes the pick itself
        (its own window, `pump`, `run`); a host reading `last_pick` frames if it chooses."""
        self._void("cadaclysm_view_set_double_click_frames", bool(on))

    def focus(self, point: Sequence[float]) -> None:
        """Moves the orbit point to `point` (x, y, z, as a pick's "point"): the eye keeps its
        direction and distance from it, so the camera moves sideways and does not turn. Leaves
        fly mode. Raises `ValueError` for fewer than three numbers and `ViewError` for a point
        that is not finite, or while viewports are set."""
        self._ok("cadaclysm_view_focus", _f32(point, 3))

    @property
    def navigation(self) -> str:
        """How a left drag moves the camera: "orbit" (about the target) or "fly" (the view
        turns about the eye). A fly key (W, A, S, D, E, Q) sent through `input` enters fly
        mode and it stays after the key is let go; Tab toggles it; `frame`, `standard` and
        `focus` leave it."""
        return "fly" if self._call("cadaclysm_view_navigation") == 1 else "orbit"

    def set_item_layer(self, item: int, layer: int) -> None:
        """Put an item on user layer `layer` (0-31; new items are on layer 0)."""
        self._ok("cadaclysm_view_set_item_layer", int(item), int(layer))

    def set_user_layer(self, layer: int, on: bool) -> None:
        """Show or hide user layer `layer` (0-31) for every viewport; all start shown."""
        self._ok("cadaclysm_view_set_user_layer", int(layer), bool(on))

    def standard(self, name: str) -> None:
        if name not in _STANDARD:
            raise ValueError(f"standard view {name!r}: one of {', '.join(_STANDARD)}")
        self._ok("cadaclysm_view_standard", _STANDARD[name])

    def set_viewports(self, panes: Optional[Sequence[Dict[str, Any]]]) -> None:
        if not panes:
            self._ok("cadaclysm_view_set_viewports", None, 0)
            return
        array = (_Viewport * len(panes))()
        for slot, pane in zip(array, panes):
            slot.size = ctypes.sizeof(_Viewport)
            slot.rect[:] = [int(x) for x in pane["rect"]]
            slot.view[:] = [float(x) for x in pane["view"]]
            slot.projection[:] = [float(x) for x in pane["projection"]]
            slot.eye[:] = [float(x) for x in pane["eye"]]
            slot.grid = _GRIDS[pane.get("grid", "none")]
            slot.layer_mask = int(pane.get("layer_mask", 0xFFFFFFFF))
        self._ok("cadaclysm_view_set_viewports", array, len(panes))

    # -- the rest --
    def pick(self, x: int, y: int, viewport: int = 0) -> Optional[Pick]:
        """What is under pixel (x, y) of `viewport`, as a `Pick`, or None. Lines, curves, points and
        glyphs within the pick aperture (`set_pick_aperture`) come ahead of the face under it.

        A view never drawn is drawn first: the library answers a pick from the frame it has
        drawn, so one asked before any draw finds nothing. A failure other than "no answer
        yet" raises at once with the library's own message."""
        if not self._drawn:
            self.draw()
        self._void("cadaclysm_view_request_pick_in", int(viewport), int(x), int(y))
        out = _Pick()
        out.size = ctypes.sizeof(_Pick)
        waiting = ""
        for _ in range(200):
            self.draw()
            if self._call("cadaclysm_view_pick_result", ctypes.byref(out)):
                return _pick_dict(out) if out.item or out.viewport_label >= 0 else None
            waiting = _text(self._lib.cadaclysm_view_last_error())
            if waiting and not waiting.endswith("no pick result"):
                raise ViewError(waiting)
            time.sleep(0.01)
        raise ViewError(f"pick: the answer never landed ({waiting or 'no error reported'})")

    def last_pick(self) -> Optional[Pick]:
        """The newest pick answer that has landed since the last call, without waiting: a tap
        or click in the view's own window (`pump()` lands them as it draws), or a double
        click's, or one asked with `pick`'s request. None while none has landed; `{}` when
        the pick found nothing under the pixel; else {"item", "node", "face", "clicks", "point"}
        (`clicks` 2 for a double click; `point` a 3-tuple in the coordinates the items were
        shown in, or None where the library read no depth). Each answer is read once, and a
        newer one replaces one not read yet."""
        out = _Pick()
        out.size = ctypes.sizeof(_Pick)
        if self._call("cadaclysm_view_pick_result", ctypes.byref(out)):
            return _pick_dict(out) if out.item or out.viewport_label >= 0 else {}
        waiting = _text(self._lib.cadaclysm_view_last_error())
        if waiting and not waiting.endswith("no pick result"):
            raise ViewError(waiting)
        return None

    def pmi_at(self, pick: Optional[Pick]) -> Optional[Tuple[Item, int]]:
        """The PMI item a pick (a `Pick` from `pick`, `last_pick` or an event) landed on (1.35):
        (the scene's `Item`, the PMI index as the reader numbers it) where it hit a scene's PMI
        lines, label or highlight; None for anything else, or no pick."""
        if not pick:
            return None
        segment = pick.get("segment")
        scene = c_uint32(0)
        index = self._call("cadaclysm_view_pmi_at", _u32(int(pick["item"]), "item"),
                           PMI_NONE if segment is None else _u32(int(segment), "segment"), ctypes.byref(scene))
        if index == PMI_NONE or not scene.value:
            return None
        item = self._items.get(scene.value) or self._item(scene.value)
        return item, int(index)

    def set_snap(self, kinds: Union[str, Iterable[str], None] = "default", aperture_px: float = 0.0,
                 marker: bool = True) -> None:
        """What a snap may land on: "default", "all", one kind's name, several, or None to switch
        snapping off -- the kinds are "vertex", "midpoint", "centre" (a circular edge's),
        "quadrant", "edge", "face", "grid" and "plane", and 1.30's "end" (every segment's and
        Bezier's ends), "intersection" (where two edges cross), "point" (the points
        `Item.set_snap_points` registered) and "alignment" (the guides through recent snaps).
        "default" is the first eight and "point"; "end", "intersection" and "alignment" are on
        only when asked for ("all" is all twelve). `aperture_px` is how far from the cursor a point
        kind may lie (0: the library's default, 10 pixels); `marker` whether the view draws the
        marker at the snap. A view starts with snapping off. Once on, a mouse hovering over a
        view in its own window snaps, and so does a click (`last_snap` reads them); `snap` asks
        one at any pixel. Where kinds compete, a corner beats the face it sits on."""
        if kinds is None:
            bits = 0
        elif kinds == "all":
            bits = _SNAP_ALL
        elif kinds == "default":
            bits = _SNAP_DEFAULT
        else:
            bits = 0
            for name in [kinds] if isinstance(kinds, str) else kinds:
                if name not in _SNAP_KINDS:
                    raise ValueError(f"snap kind {name!r}: one of {', '.join(_SNAP_KINDS)}")
                bits |= _SNAP_KINDS[name]
        s = _SnapSettings(ctypes.sizeof(_SnapSettings), bits, float(aperture_px), int(bool(marker)))
        self._ok("cadaclysm_view_set_snap", ctypes.byref(s))

    def snap(self, x: int, y: int, viewport: int = 0) -> Optional[Snap]:
        """The snap under pixel (x, y) of `viewport` (see `Snap`), or None where nothing in the
        kinds `set_snap` chose lies there -- and always None while snapping is off. Draws until
        the answer lands, as `pick` does, a never-drawn view first. A failure other than "no
        answer yet" raises at once with the library's own message."""
        if not self._drawn:
            self.draw()
        self._void("cadaclysm_view_request_snap_in", int(viewport), int(x), int(y))
        out = _Snap()
        out.size = ctypes.sizeof(_Snap)
        waiting = ""
        for _ in range(200):
            self.draw()
            if self._call("cadaclysm_view_snap_result", ctypes.byref(out)):
                return _snap_dict(out) if out.kind else None
            waiting = _text(self._lib.cadaclysm_view_last_error())
            if waiting and not waiting.endswith("no snap result"):
                raise ViewError(waiting)
            time.sleep(0.01)
        raise ViewError(f"snap: the answer never landed ({waiting or 'no error reported'})")

    def last_snap(self) -> Optional[Snap]:
        """The newest snap answer that has landed since the last call, without waiting: a hover
        or click in the view's own window (`pump()` lands them as it draws), or one asked with
        `snap`'s request. None while none has landed; `{}` when the snap found nothing; else a
        `Snap`. Each answer is read once; a hover's never replaces a click's not read yet."""
        out = _Snap()
        out.size = ctypes.sizeof(_Snap)
        if self._call("cadaclysm_view_snap_result", ctypes.byref(out)):
            return _snap_dict(out) if out.kind else {}
        waiting = _text(self._lib.cadaclysm_view_last_error())
        if waiting and not waiting.endswith("no snap result"):
            raise ViewError(waiting)
        return None

    def clear_snap(self) -> None:
        """Hides the snap marker and drops any snap asked or answered and not yet read."""
        self._void("cadaclysm_view_clear_snap")

    def set_snap_base(self, point: Optional[Sequence[float]], step: float = math.radians(15.0)) -> None:
        """The angle lock: snaps that land on no point kind turn about `point` (world, three
        numbers) onto the nearest multiple of `step` radians (0 < step <= π; 15 degrees by default), in the work plane's
        directions or the plane facing the eye; the answer is kind "plane" with its
        `locked_angle`. `None` clears it (`step` then ignored). Fewer than three numbers raise
        ValueError; a point that is not finite or a step out of range raises ViewError. The
        terminal and render view libraries refuse it."""
        xyz = None if point is None else _f32(point, 3)
        self._ok("cadaclysm_view_set_snap_base", xyz, float(step))

    def set_pick_aperture(self, points: float) -> None:
        """How far a pick reaches for lines, curves, points and glyphs, in points (times the
        screen density): 0 restores the default, 4; others clamp to 1..32; a negative size or one
        that is not finite raises ViewError. Faces are always the pixel's. The terminal and
        render view libraries keep it, but their picks are face picks."""
        self._ok("cadaclysm_view_set_pick_aperture", float(points))

    def pick_rect(self, x: float, y: float, w: float, h: float, crossing: bool = True,
                  viewport: int = 0) -> List[RectHit]:
        """What lies in a rectangle of `viewport` (device pixels from its top left; a negative `w`
        or `h` flips it), CPU only: with `crossing`, everything with a visible part inside, else
        what lies wholly inside and is visible. Hidden things come only drawn x-ray or on top.
        Text, images, overlays, viewport labels, machining stocks and isocurves are left out.

        Each hit is a `RectHit`, {"item", "kind", "index"}, sorted by item, kind, index: "face"
        (numbered as `pick` numbers it), "node" (an item with no face ranges), "segment" (a
        lines item's segment or a curves item's Bezier), "edge" (a kernel solid's or read
        scene's kernel edge index) or "point" (a point's or glyph's index). An exact item shown
        with no mesh has no faces here, only edges. A rectangle wholly off the viewport, and a
        lost device, answer []; a rectangle that is not finite or an unknown viewport raises
        ViewError. The render view library refuses it."""
        args = (int(viewport), float(x), float(y), float(w), float(h), bool(crossing))
        buf = (_RectHit * 64)()
        n = self._call("cadaclysm_view_pick_rect", *args, buf, 64)
        if n == 0 and _text(self._lib.cadaclysm_view_last_error()):
            raise self._error()   # this call's own refusal: the library cleared the error first
        if n > 64:
            buf = (_RectHit * n)()
            n = self._call("cadaclysm_view_pick_rect", *args, buf, n)
        names = {code: name for name, code in _HIT_KINDS.items()}
        return [{"item": r.item, "kind": names.get(r.kind, str(r.kind)), "index": r.index} for r in buf[:n]]

    def item_count(self) -> int:
        """How many items are shown (1.37): meshes, scenes, solids, lines, curves, points, text,
        images, stocks and overlays, whatever `Item.remove` takes. What `show_pmi` draws is
        not counted."""
        return int(self._call("cadaclysm_view_item_count"))

    def items(self) -> List[Item]:
        """The shown items in drawing order (1.37): the scene's items in the order they were
        shown, then the overlays. An item this wrapper made is the object it returned; one it
        has no object for (a machining's stock the library re-showed) is an `Item` made from
        the id."""
        while True:
            total = int(self._call("cadaclysm_view_items", None, 0))
            buf = (c_uint32 * max(total, 1))()
            got = int(self._call("cadaclysm_view_items", buf, total))
            if got <= total:
                ids = list(buf[:got])
                break
        return [self._items.get(i) or self._item(i) for i in ids]

    def clear(self) -> None:
        """Takes every item away in one call (1.44), overlays too: a fresh start -- the next item
        shown is framed as a new view's first. The camera, style, lighting and viewports stay."""
        self._ok("cadaclysm_view_clear")
        for item in self._items.values():
            item._keeps = None
        self._items.clear()

    def set_grid(self, axes: bool = False, step: Optional[float] = None, extent: Optional[float] = None,
                 fit: str = "steady") -> None:
        """The ground grid's look (1.37): `axes` marks the two lines through the world origin, `step` is the
        line spacing and `extent` its half-size in world units (None: automatic, from the
        scene), and `fit` is how automatic values follow the scene: "steady" (the default),
        "follow" (re-fitted as items come and go) or "hold" (kept as first fitted). A
        negative or non-finite `step` or `extent` and an unknown `fit` raise."""
        if fit not in _GRID_FITS:
            raise ValueError(f"set_grid: fit {fit!r}: 'steady', 'follow' or 'hold'")
        self._ok("cadaclysm_view_set_grid_style", 1 if axes else 0,
                 0.0 if step is None else float(step), 0.0 if extent is None else float(extent), _GRID_FITS[fit])

    def set_work_plane(self, origin: Optional[Sequence[float]], x_axis: Sequence[float] = (1.0, 0.0, 0.0),
                       normal: Sequence[float] = (0.0, 0.0, 1.0), step: float = 0.0) -> None:
        """The plane "grid" and "plane" snaps land on, in place of the ground grid: through
        `origin`, its grid lines along `x_axis` and across it, `step` apart (0: the ground grid's
        spacing). `x_axis` and `normal` need not be unit length, but must not be parallel. None
        as `origin` puts the ground grid back."""
        if origin is None:
            self._ok("cadaclysm_view_clear_work_plane")
            return
        o, x, n = (_f64(v, 3) for v in (origin, x_axis, normal))
        self._ok("cadaclysm_view_set_work_plane", o, x, n, float(step))

    @property
    def closed(self) -> bool:
        """True once the view's own window has closed (its close button, Escape, the end of
        `run`) or `close()` destroyed the view: what a loop around `pump()` stops on."""
        return self._v is None or self._closed

    def draw(self) -> None:
        self._ok("cadaclysm_view_draw")
        self._drawn = True

    def next_event(self) -> Optional[Dict[str, Any]]:
        """The oldest input event the view's own window handled and has not handed out yet, without
        waiting; None while there is none. The window still orbits, zooms and closes on its own --
        the events report what it handled, they do not stop it. Each is a dict with "type",
        "time_ms" (the library's clock) and "dropped" (events a full queue dropped before it), and:

        - "pointer_down", "pointer_move", "pointer_up": "x", "y" (physical pixels), "button"
          (0 left, 1 middle, 2 right), "pointer" ("mouse", "touch", "pen"), "pointer_id";
        - "wheel": "x", "y", "wheel_y" (a DOM deltaY: negative forward);
        - "key_down", "key_up": "key" (the DOM code: "KeyR", "Digit1", "Space", "Escape",
          "ArrowUp"...), "repeat";
        - the pointer, wheel and key events also "shift", "ctrl", "alt", "meta";
        - "resize": "width", "height";
        - "pick": "pick" -- a click's answer, as `last_pick` also returns it (None for nothing);
        - "snap": "snap" -- a hover's or click's snap with snapping on (None for nothing);
        - "close": "camera" -- the window closed; the camera it closed on, as `run` returns it;
        - "timeline": nothing more -- the timeline's clock moved this frame (it played, or was
          sought, played or paused); `time` reads where it is.

        A view in a host's window, or offscreen, queues nothing. Still read after the window closed."""
        if threading.get_ident() != self._thread:
            raise ViewError("cadaclysm_view_next_event: a view belongs to the thread that made it")
        if self._v is None:
            raise ViewError("cadaclysm_view_next_event: the view is closed")
        e = _InputEvent()
        e.size = ctypes.sizeof(_InputEvent)
        e.pick_viewport_label, e.pick_segment = -1, _SNAP_NONE   # the none values, until the library writes them
        if self._lib.cadaclysm_view_next_event(self._v, ctypes.byref(e)):
            return _event_dict(e, self._up == 1)
        waiting = _text(self._lib.cadaclysm_view_last_error())
        if waiting and not waiting.endswith("no event"):
            raise ViewError(waiting)
        return None

    def events(self) -> Iterator[Dict[str, Any]]:
        """Every event waiting now, oldest first (`next_event` until None): `for e in view.events():`
        between `pump()` calls."""
        while True:
            e = self.next_event()
            if e is None:
                return
            yield e

    def close_window(self) -> None:
        """Closes the view's own window as its close button does: `closed` turns true, a "close"
        event is queued, a loop around `pump()` ends; the view lives on until `close()`. Nothing
        for a window already closed. A view in a host's window or offscreen has none: refused."""
        if self._v is not None and self._closed:
            return
        self._ok("cadaclysm_view_close")
        self._window_closed()

    def run(self, on_event: Optional[Callable[[Dict[str, Any]], Any]] = None) -> Dict[str, Any]:
        """Blocks until the window is closed; the camera and the last pick, as `view()` returns them.

        With `on_event`, each input event (`next_event`'s dicts) is handed to it on this thread as
        the window handles it, between pumps -- it may change the scene or the camera. Returning
        False closes the window and ends the run; anything else (None too) goes on. The "close"
        event is handed over last, whatever closed the window."""
        if on_event is None:
            return self._run_blocking()
        picked: Optional[Pick] = None
        camera: Optional[Dict[str, Any]] = None
        stopping = False
        while camera is None:
            state = self._call("cadaclysm_view_pump", 16) if not self._closed else _CLOSED
            if state not in (_OPEN, _CLOSED):
                raise self._error()
            for e in self.events():
                if e["type"] == "pick":
                    picked = e["pick"]
                if e["type"] == "close":
                    camera = e["camera"]
                    if not stopping:
                        on_event(e)
                    break
                if not stopping and on_event(e) is False:
                    stopping = True
                    self.close_window()
            if state == _CLOSED and camera is None:
                raise ViewError("run: the window closed with no close event")
        # The answer the last click left for `last_pick`, taken as `run` takes it; else the last pick event's.
        out = _Pick()
        out.size = ctypes.sizeof(_Pick)
        if self._lib.cadaclysm_view_pick_result(self._v, ctypes.byref(out)):
            picked = _pick_dict(out) if out.item or out.viewport_label >= 0 else None
        self._window_closed()
        camera["pick"] = picked
        return camera

    def _run_blocking(self) -> Dict[str, Any]:
        cam, pick = _Camera(), _Pick()
        cam.size, pick.size = ctypes.sizeof(_Camera), ctypes.sizeof(_Pick)
        self._ok("cadaclysm_view_run", ctypes.byref(cam), ctypes.byref(pick))
        self._window_closed()
        return _camera(cam, pick, self._up == 1)

    def image(self) -> np.ndarray:
        """One frame, (height, width, 4) uint8 RGBA, rows top first."""
        import numpy as np
        w, h = self.size
        img = np.zeros((h, w, 4), np.uint8)
        self._ok("cadaclysm_view_image", img.ctypes.data_as(POINTER(ctypes.c_uint8)), img.nbytes)
        return img

    def save(self, path: Union[str, os.PathLike[str]]) -> None:
        """The frame as a PNG."""
        from pathlib import Path
        Path(path).write_bytes(_png(self.image()))

    def input(self, event: Dict[str, Any]) -> int:
        """One event as a dict of `CadaclysmViewEvent`'s fields: "type" (pointer_down,
        pointer_move, pointer_up, pointer_cancel, wheel, key), x, y, button, shift, pointer,
        pointer_id, wheel_y, key, key_down, time_ms. The `CADACLYSM_VIEW_INPUT_*` bits; on a window
        of the view's own, the close bit (Escape) ends it as the user closing the window does
        (closed state, items raise "window closed") -- `close()` still owes the destroy."""
        e = _Event()
        e.size, e.kind = ctypes.sizeof(_Event), _EVENTS[event["type"]]
        e.pointer_id, e.pointer = int(event.get("pointer_id", 0)), _POINTERS[event.get("pointer", "mouse")]
        e.button, e.shift = int(event.get("button", 0)), 1 if event.get("shift") else 0
        e.x, e.y, e.wheel_y = float(event.get("x", 0)), float(event.get("y", 0)), float(event.get("wheel_y", 0))
        key = event.get("key")
        e.key = None if key is None else key.encode()
        e.key_down = 1 if event.get("key_down", True) else 0
        e.time_ms = float(event.get("time_ms", time.monotonic() * 1000.0))
        bits = self._call("cadaclysm_view_input", ctypes.byref(e))
        if not bits and _text(self._lib.cadaclysm_view_last_error()):
            raise self._error()
        if bits & _INPUT_CLOSE and self._own:
            self._window_closed()
        return bits

    def resize(self, width: int, height: int) -> None:
        self._ok("cadaclysm_view_resize", int(width), int(height))

    def stats(self) -> Dict[str, Any]:
        """What the view has drawn, for an FPS counter that stays right while the scene is still:
        `frames_drawn` (every frame drawn to the window, and every `image()` rendered; a pump
        or draw that owes nothing adds none), and the last frame's `last_frame_ms` (CPU),
        `last_gpu_ms` (the GPU's clock, -1 where it cannot be measured), `triangles` and
        `draw_calls`."""
        s = _Stats()
        s.size = ctypes.sizeof(_Stats)
        self._ok("cadaclysm_view_stats", ctypes.byref(s))
        return {"frames_drawn": s.frames_drawn, "last_frame_ms": s.last_frame_ms, "last_gpu_ms": s.last_gpu_ms,
                "triangles": s.triangles, "draw_calls": s.draw_calls}

    def kms_info(self) -> Dict[str, Any]:
        """How this view draws onto a Linux display through KMS (`kind="kms"`, or a window of its
        own at a console): `path` -- "gbm" (the display's buffers, drawn into by a second device,
        as on a Raspberry Pi), "gpu" (the GPU's own buffers, the display being the same device) or
        "copy" (drawn offscreen and copied by the CPU each frame) -- the `connector` and its
        `connector_name`, the mode's `width`, `height` and `refresh` (Hz), the buffers' `fourcc`
        ("XB24") and `modifier`, the display's `card` and the Vulkan `adapter` that draws.
        `ViewError` for any other view."""
        i = _KmsInfo()
        i.size = ctypes.sizeof(_KmsInfo)
        self._ok("cadaclysm_view_kms_info", ctypes.byref(i))
        return _kms_dict(i)

    @property
    def size(self) -> Tuple[int, int]:
        """(width, height): what `image()` reads, in physical pixels."""
        w, h = c_uint32(), c_uint32()
        self._ok("cadaclysm_view_size", ctypes.byref(w), ctypes.byref(h))
        return w.value, h.value

    @property
    def needs_draw(self) -> bool:
        return bool(self._call("cadaclysm_view_needs_draw"))

    @property
    def surfaces(self) -> str:
        return "exact" if self._call("cadaclysm_view_surfaces") == 0 else "triangles"

    @surfaces.setter
    def surfaces(self, value: str) -> None:
        self._ok("cadaclysm_view_set_surfaces", _SURFACES[value])

    @property
    def lighting(self) -> str:
        """How plain parts are lit: "headlight" (the default: whatever faces the camera is
        bright), "studio" (a key light fixed above the model, ambient and a fill from the
        camera, so a top reads brighter than its sides) or "showroom" (a room fixed in the
        world -- floor, horizon, ceiling, softboxes -- mirrored in a clear coat over the
        colours, so paint reads by its reflections as a car's does; a terminal view draws
        it as studio)."""
        return {1: "studio", 2: "showroom"}.get(self._call("cadaclysm_view_lighting"), "headlight")

    @lighting.setter
    def lighting(self, value: str) -> None:
        if value not in _LIGHTING:
            raise ValueError(f"lighting {value!r}: 'headlight', 'studio' or 'showroom'")
        self._ok("cadaclysm_view_set_lighting", _LIGHTING[value])

    @property
    def textures(self) -> bool:
        """Whether parts whose material has a base-colour texture (a glTF's, `Node.material`)
        draw it -- True, the default -- or draw in their colour, the material's base colour
        factor, as every CAD part does (1.33). The terminal and render-view libraries draw
        colours either way."""
        return bool(self._call("cadaclysm_view_textures"))

    @textures.setter
    def textures(self, on: bool) -> None:
        self._ok("cadaclysm_view_set_textures", bool(on))

    @property
    def analysis(self) -> Optional[str]:
        """The surface analysis drawn over every surface in place of the lighting, for judging
        it as a surfacer does: "zebra", "isophotes", or curvature colour -- "gaussian", "mean",
        "min", "max" -- or None (the default: lit). Setting a name draws it at its defaults;
        `zebra()`, `isophotes()` and `curvature()` take its settings."""
        out = _Analysis(ctypes.sizeof(_Analysis))
        self._ok("cadaclysm_view_analysis", ctypes.byref(out))
        return next((name for name, mode in _ANALYSIS.items() if mode == out.mode), None)

    @analysis.setter
    def analysis(self, value: Optional[str]) -> None:
        if value is None:
            self._ok("cadaclysm_view_set_analysis", None)
            return
        if value not in _ANALYSIS:
            raise ValueError(f"analysis {value!r}: one of {', '.join(_ANALYSIS)} or None")
        self._analyse(_ANALYSIS[value])

    def _analyse(self, mode: int, count: int = 0, angle: float = 0.0, width: float = 0.0,
                 light: Sequence[float] = (0.0, 0.0, 0.0), range: float = 0.0) -> None:
        a = _Analysis(ctypes.sizeof(_Analysis), mode, int(count), float(angle), float(width), _f32(light, 3), float(range))
        self._ok("cadaclysm_view_set_analysis", ctypes.byref(a))

    def zebra(self, stripes: int = 16, angle: float = 0.0, width: float = 0.5) -> None:
        """Zebra stripes: every surface a mirror in a cylinder of light bands fixed to the camera
        -- `stripes` black bands round the turn, upright on screen at `angle` 0 (radians; π/2 lays
        them flat), each `width` of its period (inside 0..1). A G0 joint breaks the stripes, a G1
        joint kinks them, a G2 joint carries them smoothly."""
        self._analyse(_ANALYSIS["zebra"], stripes, angle, width)

    def isophotes(self, light: Sequence[float] = (0.0, 0.0, 1.0), lines: int = 9) -> None:
        """Isophotes: a dark line every `90 / lines` degrees of the angle between the normal and
        `light`, the direction towards the light in the camera's frame (x right, y up, z towards
        the viewer; the default is a headlight)."""
        self._analyse(_ANALYSIS["isophotes"], lines, light=light)

    def curvature(self, kind: str = "mean", range: float = 0.0) -> None:
        """Curvature as false colour -- `kind` "gaussian", "mean", "min" or "max", signed against
        the outward normal -- blue at `-range`, green at zero, red at `+range` (in 1/length, or
        1/length^2 for "gaussian"); `range` 0 is automatic, from the scene's size."""
        if kind not in ("gaussian", "mean", "min", "max"):
            raise ValueError(f"curvature {kind!r}: one of gaussian, mean, min, max")
        self._analyse(_ANALYSIS[kind], range=range)

    @property
    def occluded_style(self) -> OccludedStyle:
        """How every "dashed" item's hidden lines and points look, view-wide (see
        `OccludedStyle`); None sets the default back: 6 points on, 4 off, half the coverage,
        each line's own colour. "solid" and "off" items never use it."""
        out = _OccludedStyle(ctypes.sizeof(_OccludedStyle))
        self._ok("cadaclysm_view_occluded_style", ctypes.byref(out))
        colour = tuple(out.colour) if out.has_colour else None
        return OccludedStyle(out.dash, out.gap, out.dim, colour)

    @occluded_style.setter
    def occluded_style(self, value: Optional[OccludedStyle]) -> None:
        if value is None:
            self._ok("cadaclysm_view_set_occluded_style", None)
            return
        has = value.colour is not None
        rgb = _f32(_colour(value.colour, self._lib), 3) if has else (c_float * 3)()
        s = _OccludedStyle(ctypes.sizeof(_OccludedStyle), float(value.dash), float(value.gap), float(value.dim), int(has), rgb)
        self._ok("cadaclysm_view_set_occluded_style", ctypes.byref(s))

    def set_clip_plane(self, slot: int, point: Sequence[float], normal: Sequence[float], cap: Optional[Colour] = None,
                       hatch: Optional[Colour] = None, hatch_angle: float = math.pi / 4, hatch_spacing: float = 0.0,
                       hatch_width: float = 1.0, outline: Optional[Colour] = None, outline_width: float = 1.0,
                       cap_alpha: Optional[float] = None) -> None:
        """Sets clip-plane slot `slot` (0..CLIP_PLANES-1), view-wide (1.31): what lies on the side
        `normal` points to is hidden, from every item, edge, curve, line, point, pick and snap (not
        the grid, text, images or overlays). A point is drawn only where every set plane keeps it,
        so two make a slab and six a box. `cap` (a colour, or None) fills the cut of every closed
        body; `hatch` (a colour, needs `cap`) draws lines over the cap at `hatch_angle` radians
        from the plane's first axis, `hatch_spacing` apart in the scene's units (0: a fiftieth of
        the scene's size) and `hatch_width` points wide. `outline` (a colour, or None; 1.32) draws
        the cut as a line `outline_width` points wide (0: 1), capped or not. `set_clip_mode`
        ("cutaway") hides only where every plane hides. Translucent items are clipped, never
        capped. 1.40: the cap's opacity is `cap_alpha` (in (0, 1]; below 1 a screen-door
        translucent cap), else a four-number `cap`'s fourth, else 1; text means 1. The library refuses (ViewError) a slot past the last, a zero or non-finite
        normal, a hatch without a cap, a negative spacing or a width above 100 points; the
        terminal library refuses every plane."""
        p = self._clip_plane_struct(point, normal, cap, hatch, hatch_angle, hatch_spacing, hatch_width, outline, outline_width,
                                    cap_alpha)
        self._ok("cadaclysm_view_set_clip_plane", int(slot), ctypes.byref(p))

    def _clip_plane_struct(self, point, normal, cap, hatch, hatch_angle, hatch_spacing, hatch_width, outline, outline_width,
                           cap_alpha=None):
        p = _ClipPlane(ctypes.sizeof(_ClipPlane))
        p.point[:] = list(_f64(point, 3))
        p.normal[:] = list(_f64(normal, 3))
        alpha = 1.0
        if cap is not None:
            p.cap = 1
            rgb = _colour(cap, self._lib)
            p.cap_colour[:] = list(_f32(rgb, 3))
            if len(rgb) > 3:
                alpha = float(rgb[3])
        if cap_alpha is not None:
            alpha = float(cap_alpha)
        if not 0.0 < alpha <= 1.0:
            raise ValueError(f"cap_alpha: a number in (0, 1], not {alpha!r}")
        p.cap_alpha = alpha
        if hatch is not None:
            p.hatch = 1
            p.hatch_colour[:] = list(_f32(_colour(hatch, self._lib), 3))
        p.hatch_angle, p.hatch_spacing, p.hatch_width = float(hatch_angle), float(hatch_spacing), float(hatch_width)
        if outline is not None:
            p.outline = 1
            p.outline_colour[:] = list(_f32(_colour(outline, self._lib), 3))
        p.outline_width = float(outline_width)
        return p

    @staticmethod
    def _clip_plane_record(out) -> ClipPlane:
        cap = tuple(out.cap_colour) if out.cap else None
        outline = tuple(out.outline_colour) if out.outline else None
        width = out.outline_width if out.outline else 1.0
        alpha = out.cap_alpha if out.cap and out.cap_alpha > 0 else 1.0
        if not out.hatch:
            return ClipPlane(tuple(out.point), tuple(out.normal), cap, outline=outline, outline_width=width, cap_alpha=alpha)
        return ClipPlane(tuple(out.point), tuple(out.normal), cap, tuple(out.hatch_colour), out.hatch_angle,
                         out.hatch_spacing, out.hatch_width, outline, width, alpha)

    def clear_clip_plane(self, slot: int) -> None:
        """Clears clip-plane slot `slot` (1.31); an empty slot stays empty."""
        self._ok("cadaclysm_view_set_clip_plane", int(slot), None)

    def clip_plane(self, slot: int) -> Optional[ClipPlane]:
        """Clip-plane slot `slot` as set (1.31), with the normal of unit length and a zero width
        resolved to 1; None for an empty slot (and always on the terminal library). A slot past
        the last raises ViewError."""
        out = _ClipPlane(ctypes.sizeof(_ClipPlane))
        if not self._call("cadaclysm_view_clip_plane", int(slot), ctypes.byref(out)):
            if 0 <= int(slot) < CLIP_PLANES:
                return None
            raise self._error()
        return self._clip_plane_record(out)

    def set_clip_mode(self, mode: str) -> None:
        """How the view-wide planes combine (1.32): "intersection" (the default: drawn where every
        plane keeps) or "cutaway" (hidden only where every plane hides: two planes cut a quarter
        away). Kept as the planes are. The terminal library refuses "cutaway" (ViewError)."""
        if mode not in _CLIP_MODES:
            raise ValueError(f"clip mode {mode!r}: 'intersection' or 'cutaway'")
        self._ok("cadaclysm_view_set_clip_mode", _CLIP_MODES[mode])

    def clip_mode(self) -> str:
        """The view-wide planes' mode (1.32): "intersection" or "cutaway"."""
        return "cutaway" if self._call("cadaclysm_view_clip_mode") == _CLIP_MODES["cutaway"] else "intersection"

    def set_viewport_clip_plane(self, viewport: int, slot: int, point: Sequence[float], normal: Sequence[float],
                                cap: Optional[Colour] = None, hatch: Optional[Colour] = None, hatch_angle: float = math.pi / 4,
                                hatch_spacing: float = 0.0, hatch_width: float = 1.0, outline: Optional[Colour] = None,
                                outline_width: float = 1.0, cap_alpha: Optional[float] = None) -> None:
        """Sets slot `slot` of viewport `viewport`'s own clip set (1.32), as `set_clip_plane` sets
        the view-wide one, in that viewport only: the first gives the viewport a set of its own
        (every other slot empty, mode "intersection"), which it then draws, picks and snaps with
        instead of the view-wide set. With no viewports set, viewport 0 is the window. Kept while
        the viewport exists. Refused (ViewError) as `set_clip_plane` is, and for a viewport past
        the last or past CLIP_VIEWPORTS-1."""
        p = self._clip_plane_struct(point, normal, cap, hatch, hatch_angle, hatch_spacing, hatch_width, outline, outline_width,
                                    cap_alpha)
        self._ok("cadaclysm_view_set_viewport_clip_plane", _u32(viewport, "viewport"), int(slot), ctypes.byref(p))

    def clear_viewport_clip_plane(self, viewport: int, slot: int) -> None:
        """Clears slot `slot` of viewport `viewport`'s own clip set (1.32); the set stays its own
        (`set_viewport_clip_mode(viewport, None)` drops it)."""
        self._ok("cadaclysm_view_set_viewport_clip_plane", _u32(viewport, "viewport"), int(slot), None)

    def viewport_clip_plane(self, viewport: int, slot: int) -> Optional[ClipPlane]:
        """Slot `slot` of viewport `viewport`'s own clip set (1.32), as `clip_plane` answers the
        view-wide one; None for an empty slot or a viewport with no set of its own (it draws with
        the view-wide planes). A slot past the last raises ViewError."""
        out = _ClipPlane(ctypes.sizeof(_ClipPlane))
        if not self._call("cadaclysm_view_viewport_clip_plane", _u32(viewport, "viewport"), int(slot), ctypes.byref(out)):
            if 0 <= int(slot) < CLIP_PLANES:
                return None
            raise self._error()
        return self._clip_plane_record(out)

    def set_viewport_clip_mode(self, viewport: int, mode: Optional[str]) -> None:
        """Viewport `viewport`'s clip mode (1.32): "intersection" or "cutaway" sets its own set's
        mode, giving it a set of its own if it had none (with no planes: that viewport is then
        not clipped while the others are); None (or "inherit") drops its set, back to the
        view-wide one. Refused (ViewError) for a viewport as `set_viewport_clip_plane` refuses one."""
        if mode is None or mode == "inherit":
            code = _CLIP_INHERIT
        elif mode in _CLIP_MODES:
            code = _CLIP_MODES[mode]
        else:
            raise ValueError(f"viewport clip mode {mode!r}: 'intersection', 'cutaway' or None (inherit)")
        self._ok("cadaclysm_view_set_viewport_clip_mode", _u32(viewport, "viewport"), code)

    def viewport_clip_mode(self, viewport: int) -> Optional[str]:
        """Viewport `viewport`'s own set's mode (1.32), "intersection" or "cutaway"; None where it
        has no set of its own (it inherits the view-wide one)."""
        code = self._call("cadaclysm_view_viewport_clip_mode", _u32(viewport, "viewport"))
        return {0: "intersection", 1: "cutaway"}.get(code)

    def _set_line_colour(self, layer: str, rgb: Colour, from_part: bool) -> None:
        self._ok("cadaclysm_view_set_line_colour", _LAYERS[layer], _f32(_colour(rgb, self._lib), 3), int(bool(from_part)))

    def _line_colour(self, layer: str) -> LineColour:
        rgb, from_part = (c_float * 3)(), c_uint32()
        self._ok("cadaclysm_view_line_colour", _LAYERS[layer], rgb, ctypes.byref(from_part))
        return LineColour(tuple(rgb), bool(from_part.value))

    def _set_item_line_colour(self, item: Any, layer: str, rgb: Optional[Colour]) -> None:
        rgb_ = None if rgb is None else _f32(_colour(rgb, self._lib), 3)
        self._ok("cadaclysm_view_set_item_line_colour", int(getattr(item, "id", item)), _LAYERS[layer], rgb_)

    def set_edge_colour(self, rgb: Colour, from_part: bool = False) -> None:
        """The colour every edge draws in: `rgb` (text, or 3 numbers in 0..1), or with
        `from_part` each part's own colour, brightened so an edge reads over its faces (`rgb` kept
        for when it is turned off). An item's `set_item_edge_colour` draws over it."""
        self._set_line_colour("edges", rgb, from_part)

    def edge_colour(self) -> LineColour:
        """The edges' colour in use (`set_edge_colour`)."""
        return self._line_colour("edges")

    def set_item_edge_colour(self, item: Any, rgb: Optional[Colour]) -> None:
        """Draws item `item`'s (an `Item` or its id) edges in `rgb` (text, or 3 numbers in 0..1),
        over `set_edge_colour`, the item's colour and a solid's own edge paint; None takes the
        view's colour again."""
        self._set_item_line_colour(item, "edges", rgb)

    def set_curve_colour(self, rgb: Colour, from_part: bool = False) -> None:
        """The colour every curve (a curves or lines item's) draws in: `rgb`, or with `from_part`
        each part's own colour -- the default."""
        self._set_line_colour("curves", rgb, from_part)

    def curve_colour(self) -> LineColour:
        """The curves' colour in use (`set_curve_colour`)."""
        return self._line_colour("curves")

    def set_item_curve_colour(self, item: Any, rgb: Optional[Colour]) -> None:
        """Draws item `item`'s curves in `rgb`, over `set_curve_colour` and the item's colour;
        None takes the view's colour again."""
        self._set_item_line_colour(item, "curves", rgb)

    def set_isocurve_colour(self, rgb: Colour, from_part: bool = False) -> None:
        """The colour every isocurve draws in: `rgb`, or with `from_part` each part's own colour."""
        self._set_line_colour("isocurves", rgb, from_part)

    def isocurve_colour(self) -> LineColour:
        """The isocurves' colour in use (`set_isocurve_colour`)."""
        return self._line_colour("isocurves")

    def set_item_isocurve_colour(self, item: Any, rgb: Optional[Colour]) -> None:
        """Draws item `item`'s isocurves in `rgb`, over `set_isocurve_colour` and the item's
        colour; None takes the view's colour again."""
        self._set_item_line_colour(item, "isocurves", rgb)

    def set_layer(self, name: str, on: bool = True) -> None:
        if name not in _LAYERS:
            raise ValueError(f"layer {name!r}: one of {', '.join(_LAYERS)}")
        self._ok("cadaclysm_view_set_layer", _LAYERS[name], bool(on))

    def set_background(self, rgb: Colour) -> None:
        """The colour the view is cleared to: text ("#rgb", "#rrggbb", a CSS name) or 3 numbers in 0..1."""
        self._void("cadaclysm_view_set_background", _f32(_colour(rgb, self._lib), 3))

    def set_lod(self, motion: Optional[str] = "detailed", min_triangles: int = 0) -> None:
        """Levels of detail for this view: parts of `min_triangles` or more (0: the library's
        default, 2,048) get coarser levels, built in the background after each show, and a
        moving frame draws as `motion` says -- "detailed" keeps every frame whole but for
        levels within half a pixel, "smooth" holds the frame rate while moving and refines
        once the camera rests (see `wake_ms`). `motion=None` turns levels off (the default)."""
        if motion is None:
            self._ok("cadaclysm_view_set_lod", None)
            return
        if motion not in _LOD_MOTION:
            raise ValueError(f"motion {motion!r}: one of {', '.join(_LOD_MOTION)} or None")
        lod = _Lod(ctypes.sizeof(_Lod), int(min_triangles), _LOD_MOTION[motion])
        self._ok("cadaclysm_view_set_lod", ctypes.byref(lod))

    @property
    def wake_ms(self) -> Optional[int]:
        """Milliseconds until `needs_draw` turns true by itself (a resting frame refining the
        picture); 0 when one is owed now, None when none is coming."""
        ms = self._call("cadaclysm_view_wake_ms")
        return None if ms == 0xFFFFFFFF else int(ms)

    def _window_closed(self):
        """The window closed (its close button, Escape, the end of `run`)."""
        self._closed = True
        _forget(self)

    def close(self) -> None:
        """Destroys the view (and closes its window). Safe to call twice."""
        if self._v is None:
            return
        if threading.get_ident() != self._thread:
            raise ViewError("close: a view belongs to the thread that made it")
        v, self._v = self._v, None
        try:
            _views.discard(self)
            _forget(self)
            for item in self._items.values():
                item._keeps = None  # P2: the kept reference dies on close() too, not only remove()
            self._items.clear()
        finally:   # once `_v` is gone nothing else can destroy it: not even a Ctrl-C skips this
            self._lib.cadaclysm_view_destroy(v)

    def __del__(self) -> None:
        try:
            if getattr(self, "_v", None) is not None and threading.get_ident() == self._thread:
                self.close()
        except Exception:
            pass


# -- compiled materials (1.41) --

#: The models the View lights (`cadaclysm_view_set_material`): what `materials.compile` asks shadewire for.
MATERIAL_MODELS = ("open_pbr_surface", "gltf_pbr")
#: The bind group the View gives a compiled material's uniforms and textures.
MATERIAL_GROUP = 2


class ShadewireMissing(ImportError):
    """`materials.compile` found neither the shadewire Python package nor its C library."""


class _SwMtlxOptions(ctypes.Structure):
    _fields_ = [("struct_size", c_uint32), ("models", POINTER(c_char_p)), ("model_count", c_size_t),
                ("working_colorspace", c_char_p), ("values_as_uniforms", c_bool), ("reserved", ctypes.c_uint8 * 7),
                ("resolve", c_void_p), ("resolve_user_data", c_void_p), ("distill", c_bool),
                ("reserved2", ctypes.c_uint8 * 7)]


class _SwTarget(ctypes.Structure):
    _fields_ = [("kind", c_uint32), ("version", c_uint32)]


class _SwCompileOptions(ctypes.Structure):
    _fields_ = [("struct_size", c_uint32), ("group", c_uint32), ("first_binding", c_uint32),
                ("reserve_uniform_binding", c_bool), ("flip_v", c_bool), ("optimize", c_bool),
                ("implicit_derivatives", c_bool)]


_SW_SIGNATURES = {
    "shadewire_mtlx_options_default": (None, [POINTER(_SwMtlxOptions)]),
    "shadewire_compile_options_default": (None, [POINTER(_SwCompileOptions)]),
    "shadewire_mtlx_to_ir": (c_uint32, [c_char_p, c_size_t, c_char_p, c_char_p, POINTER(_SwMtlxOptions),
                                        POINTER(c_void_p), POINTER(c_void_p)]),
    "shadewire_compile": (c_uint32, [c_void_p, _SwTarget, POINTER(_SwCompileOptions), POINTER(c_void_p),
                                     POINTER(c_void_p)]),
    "shadewire_compiled_code": (ctypes.c_void_p, [c_void_p, POINTER(c_size_t)]),
    "shadewire_compiled_reflection_json": (ctypes.c_void_p, [c_void_p, POINTER(c_size_t)]),
    "shadewire_compiled_free": (None, [c_void_p]),
    "shadewire_ir_free": (None, [c_void_p]),
    "shadewire_error_message": (ctypes.c_void_p, [c_void_p, POINTER(c_size_t)]),
    "shadewire_error_free": (None, [c_void_p]),
}


class _ShadewireC:
    """shadewire through its C library (`shadewire.h`), for a Python without the package."""

    kind = "capi"

    def __init__(self, path: str):
        try:
            lib = ctypes.CDLL(path)
        except OSError as e:
            raise ShadewireMissing(f"{path}: could not load the shadewire_capi library: {e} -- pip install "
                                   "shadewire, or set SHADEWIRE_CAPI to the shadewire_capi library") from None
        for name, (restype, argtypes) in _SW_SIGNATURES.items():
            try:
                function = getattr(lib, name)
            except AttributeError:
                raise ShadewireMissing(f"{path}: not the shadewire_capi library (no {name})") from None
            function.restype, function.argtypes = restype, argtypes
        self._lib, self.path = lib, path

    def _text(self, function, handle) -> str:
        n = c_size_t(0)
        p = function(handle, ctypes.byref(n))
        return ctypes.string_at(p, n.value).decode("utf-8") if p else ""

    def _fail(self, what: str, err) -> ValueError:
        message = self._text(self._lib.shadewire_error_message, err) or "failed"
        self._lib.shadewire_error_free(err)
        return ValueError(f"materials.compile: {what}: {message}")

    def compile(self, text: str, location: Optional[str], material: Optional[str]) -> Tuple[str, str]:
        lib = self._lib
        o = _SwMtlxOptions()
        lib.shadewire_mtlx_options_default(ctypes.byref(o))
        models = (c_char_p * len(MATERIAL_MODELS))(*(m.encode() for m in MATERIAL_MODELS))
        o.models, o.model_count, o.values_as_uniforms = ctypes.cast(models, POINTER(c_char_p)), len(MATERIAL_MODELS), True
        data = text.encode("utf-8")
        ir, err = c_void_p(), c_void_p()
        if lib.shadewire_mtlx_to_ir(data, len(data), None if location is None else location.encode("utf-8"),
                                    None if material is None else material.encode("utf-8"), ctypes.byref(o),
                                    ctypes.byref(ir), ctypes.byref(err)) != 0:
            raise self._fail("MaterialX", err)
        try:
            c = _SwCompileOptions()
            lib.shadewire_compile_options_default(ctypes.byref(c))
            c.group = MATERIAL_GROUP
            compiled, err = c_void_p(), c_void_p()
            if lib.shadewire_compile(ir, _SwTarget(0, 0), ctypes.byref(c), ctypes.byref(compiled), ctypes.byref(err)) != 0:
                raise self._fail("WGSL", err)
        finally:
            lib.shadewire_ir_free(ir)
        try:
            return (self._text(lib.shadewire_compiled_code, compiled),
                    self._text(lib.shadewire_compiled_reflection_json, compiled))
        finally:
            lib.shadewire_compiled_free(compiled)


class _ShadewirePy:
    """shadewire through its Python package (`pip install shadewire`)."""

    kind = "python"

    def __init__(self, module):
        self._sw = module

    def compile(self, text: str, location: Optional[str], material: Optional[str]) -> Tuple[str, str]:
        import shadewire.mtlx  # noqa: F401 -- the submodules, should the package not import them itself
        import shadewire.wgsl  # noqa: F401
        ir = self._sw.mtlx.to_ir(text, location=location, material=material, models=list(MATERIAL_MODELS))
        compiled = self._sw.wgsl.compile(ir, group=MATERIAL_GROUP)
        reflection = compiled.reflection
        return compiled.code, reflection if isinstance(reflection, str) else json.dumps(reflection)


class _Materials:
    """`materials.compile`: a MaterialX document made into what `View.set_material` takes, by
    shadewire -- its Python package where it imports, else its C library through ctypes
    (SHADEWIRE_CAPI names it; else shadewire_capi.dll / libshadewire_capi.so / .dylib on the
    loader's path). Loaded at the first compile."""

    def __init__(self):
        self._backend = None

    def _load(self):
        if self._backend is not None:
            return self._backend
        try:
            import shadewire
            self._backend = _ShadewirePy(shadewire)
            return self._backend
        except ImportError:
            pass
        path = os.environ.get("SHADEWIRE_CAPI")
        if path:
            self._backend = _ShadewireC(path)
            return self._backend
        name = _library_file("shadewire_capi")
        try:
            self._backend = _ShadewireC(name)
        except ShadewireMissing:
            raise ShadewireMissing(f"materials.compile: shadewire not found (no shadewire module, no {name}) -- "
                                   "pip install shadewire, or set SHADEWIRE_CAPI to the shadewire_capi library") from None
        return self._backend

    @property
    def backend(self) -> str:
        """"python" (the pip package) or "capi" (the C library); loads shadewire if not yet."""
        return self._load().kind

    def compile(self, source: Union[str, bytes, "os.PathLike[str]"], format: str = "mtlx", material: Optional[str] = None,
                values: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
        """A MaterialX document (its text, bytes, or a path to it) compiled for the View: a dict
        {"wgsl", "reflection", "values"} -- `view.set_material(item, **materials.compile(...))`.
        `material` names one of the document's materials (None: its only one); `values` is
        handed on as `set_material`'s. Models open_pbr_surface and gltf_pbr, bind group 2.
        ShadewireMissing (an ImportError) where shadewire is not found; ValueError where it
        refuses the document."""
        if format != "mtlx":
            raise ValueError(f"materials.compile: format {format!r} is not 'mtlx'")
        location = None
        if isinstance(source, os.PathLike) or (isinstance(source, str) and "<" not in source and os.path.isfile(source)):
            location = os.fspath(source)
            with open(location, "rb") as f:
                source = f.read()
        text = source.decode("utf-8") if isinstance(source, (bytes, bytearray)) else str(source)
        wgsl, reflection = self._load().compile(text, location, material)
        return {"wgsl": wgsl, "reflection": reflection, "values": None if values is None else dict(values)}


#: `materials.compile(source, format="mtlx", material=None, values=None)` (1.41).
materials = _Materials()
