"""The cadaclysm C ABI, as Python objects: this file is the whole binding.

    import cadaclysm

    with cadaclysm.open("part.stp") as scene:
        print(scene.version, scene.schema, scene.metres_per_unit)
        for node in scene.roots:
            walk(node)

    def walk(node, depth=0):
        print("  " * depth, node.name, node.kind)
        for child in node.children:
            walk(child, depth + 1)

It uses `ctypes` and the published header, the way any Python program would —
no generated bindings, no Rust, no build system. Drop it beside your own
script and point `CADACLYSM_LIBRARY` at the shared library if it is not in the
place this looks by default.

`numpy` is imported only when triangles, polylines or a FEM mesh's arrays are
actually asked for. A script that walks the tree and reads attributes needs
nothing but the standard library.

## Everything borrows from the scene

Every pointer this ABI hands back — names, ids, attribute text, vertex and
index arrays — points into the open document and dies with it. Nothing here
copies by default, so nothing here is safe after `Scene.close()`, which is
what leaving a `with` block does.

Strings are the easy half: `ctypes` decodes `char *` into a Python `str` on the
way out, so `node.name` is already a copy and outlives anything.

Arrays are the sharp half, and **`node.mesh` and `node.fem_mesh(...)` hand back
read-only numpy views into the library's own memory** rather than copies. That is the deliberate
choice: `ufi.stp` is 90.5M triangles, and copying every mesh to be safe would
cost gigabytes and seconds to hand back arrays most callers upload to the GPU
and drop. Two things make the unsafe use hard to reach by accident:

* The arrays are read-only, so a stray write cannot corrupt the document.
* Each array keeps the `Scene` alive through its `.base`, so a view cannot
  outlive the scene by having merely dropped the last reference to it.

That leaves exactly one way to dangle: keeping a view past an explicit
`close()`. Call `mesh.copy()` for arrays that must outlive the scene, or
finish with them inside the `with`.

A `FemMesh` is a caller-owned handle, as `Meshlets` is -- but it is the one whose
**borrowed arrays** have an owner that is not the scene: they keep the `FemMesh`
alive through their `.base`, and `free()` (or leaving its own `with` block) is
what invalidates them, not `Scene.close()`.
"""

from __future__ import annotations

import ctypes
import datetime
import decimal
import enum
import math
import operator
import os
import platform
import re
import sys
from ctypes import POINTER, c_bool, c_char_p, c_double, c_float, c_size_t, c_uint8, c_uint32, c_uint64, c_void_p
from dataclasses import dataclass, field
from pathlib import Path
from typing import TYPE_CHECKING, Any, Iterable, Iterator, NamedTuple, Tuple, Union, cast, overload

if TYPE_CHECKING:
    # Never imported at run time: numpy stays a lazy import (see `_numpy`), and these
    # names appear only in annotations, which `from __future__ import annotations`
    # keeps from ever being evaluated.
    import numpy
    from numpy.typing import ArrayLike, NDArray
    from typing import Literal, TypedDict
    from typing_extensions import Unpack

    #: A camera direction `VIEWS` names (`cadaclysm_view.VIEWS`).
    _ViewName = Literal["front", "back", "left", "right", "top", "bottom", "iso"]

#: A colour as a parameter takes it: colour text -- `"#rgb"`, `"#rrggbb"` or a CSS
#: colour name, read by the library's own parser -- or an `(r, g, b)` triple. Each
#: parameter's docstring says the triple's range (`Scene.svg`'s is 0..255).
Colour = Union[str, Tuple[float, float, float]]

if TYPE_CHECKING:
    class _ShowWords(TypedDict, total=False):
        """The keywords `Scene.show`, `Scene.view`, `Node.show`/`view` and `Pose.show`/`view` take."""

        view: _ViewName | tuple[float, float]
        az: float | None
        el: float | None
        zoom: float | None
        up: str | None
        edges: bool
        width: int | None
        height: int | None
        hint: str | None

    class _SvgWords(TypedDict, total=False):
        """The keywords `Scene.svg` and `Node.svg` take."""

        view: _ViewName
        az: float | None
        el: float | None
        up: str | None
        fov: float
        size: tuple[float, float]
        margin: float
        tolerance: float
        stroke: Colour
        width: float
        background: Colour | None
        edges: bool
        curves: bool
        isocurves: bool
        polylines: bool
        silhouettes: bool

__all__ = [
    "Attribute",
    "Beziers",
    "Bounds",
    "Brep",
    "CadaclysmError",
    "Collision",
    "CollisionHull",
    "Convention",
    "ElementState",
    "FILE_UNITS",
    "FemEdge",
    "FemMesh",
    "FemVertex",
    "Freedom",
    "Joint",
    "Link",
    "Manifold",
    "SewReport",
    "FreeEdge",
    "FreeWire",
    "SmallFeature",
    "Cracks",
    "HealthReport",
    "HealFix",
    "HealRefusal",
    "HealReport",
    "RecognizedFace",
    "RecognizeRefusal",
    "RecognizedEdge",
    "RecognizeReport",
    "Mesh",
    "Meshlet",
    "Meshlets",
    "NONE",
    "Node",
    "Pair",
    "Placement",
    "Pmi",
    "PmiView",
    "Polylines",
    "Pose",
    "Recurrence",
    "Scene",
    "Segment",
    "Sequence",
    "State",
    "Task",
    "TaskLink",
    "TaskTime",
    "Tolerances",
    "UV_WORLD",
    "ValueKind",
    "WorkCalendar",
    "WorkSchedule",
    "WorkTime",
    "build_date",
    "datetime_of",
    "declared_schema",
    "formats",
    "library_path",
    "license",
    "license_info",
    "license_notice_count",
    "lod_levels",
    "mesh_formats",
    "open",
    "open_memory",
    "pick_file",
    "pick_save",
    "resolve_schema",
    "seconds_of",
    "version",
]

#: What the ABI returns for "no such node": a parent that is a root, an
#: `instance_of` that is not an instance, an index past the end. Spelled
#: `CADACLYSM_NONE` in the header, and `UINT32_MAX` underneath.
NONE = 0xFFFFFFFF


class CadaclysmError(Exception):
    """A call into the library failed, carrying what it said about it."""


class Convention(enum.IntEnum):
    """The coordinate space to open a file into — `CadaclysmConvention`.

    The library converts on the way out, so nothing here rotates anything: a
    caller names the space it draws in and reads geometry already in it.
    `NATIVE` keeps the file's own axes and units, which is what every caller
    got before the parameter existed and what this module still defaults to.
    """

    #: The file's own axes and its own units.
    NATIVE = 0
    #: Z up, left-handed, centimetres.
    UNREAL = 1
    #: Y up, left-handed, metres.
    UNITY = 2
    #: Y up, right-handed, metres — glTF, three.js, Bevy, wgpu.
    Y_UP = 3
    #: Z up, right-handed, metres. `NATIVE`'s axes at Blender's unit, which is
    #: the only difference between the two.
    BLENDER = 4

    @classmethod
    def parse(cls, text: str) -> int:
        """A packed `uint32` from a name a user typed, as a command line takes it.

        `"unreal"`, or `"unreal+file-units"` to keep the file's own units under
        the preset's axes. Raises `ValueError` naming what was accepted, since
        an unrecognised name silently read as `NATIVE` is the one outcome that
        looks like success and draws the wrong space.
        """
        preset, _, rest = text.strip().lower().partition("+")
        packed = {
            "native": cls.NATIVE, "unreal": cls.UNREAL, "unity": cls.UNITY,
            "y-up": cls.Y_UP, "blender": cls.BLENDER,
        }.get(preset)
        if packed is None:
            raise ValueError(f"no convention called {preset!r}: "
                             "native, unreal, unity, y-up or blender")
        packed = int(packed)
        for flag in filter(None, rest.split("+")):
            if flag != "file-units":
                raise ValueError(f"no convention flag called {flag!r}: file-units")
            packed |= FILE_UNITS
        return packed


#: OR into a convention: keep the preset's axes but the file's own units.
#:
#: **A packing of this module's own now, not the ABI's.** The library takes
#: `file_units` as a field of `CadaclysmOpenOptions`, and `open` unpacks this
#: bit into it. The bit survives here because `Convention.parse` returns one
#: integer and every caller passing `unreal+file-units` expects that to keep
#: working.
FILE_UNITS = 0x100

#: OR into a convention: ask for `Mesh.uvs`, at one world unit per unit of `u`.
#: `CADACLYSM_UV_WORLD`. Off by default in the library and so here — a `(u, v)`
#: is eight bytes a vertex, which is not a cost to impose on a caller who never
#: asked. Even with it, `Mesh.uvs` is None for a node whose reader produces
#: none.
#:
#: What it turns on is *generating* coordinates from a surface's own parameters.
#: A format that stores them is a separate matter and is not gated by it:
#: `PartDesignExample-Body.step` yields UVs on 0 nodes without this flag and 1
#: with it, while `extrusion.3dm` yields them on the same 1 node either way,
#: its meshes carrying coordinates the file itself wrote.
#: **Also this module's own packing**, unpacked into the struct's `uvs` field.
UV_WORLD = 0x200


def _options(convention, schema=None, colors=False, source_meters_per_unit=0.0, lightmap_resolution=0,
             recognize_tolerance=0.0, heal=None):
    """A `CadaclysmOpenOptions` built from this module's arguments.

    Returns the struct *and the objects it points into*: ctypes will happily let
    the schema array be collected while the struct still holds its address, so a
    caller has to keep the second value alive across the call.
    """
    options = _OpenOptions()
    _lib().cadaclysm_open_options_init(ctypes.byref(options))
    packed = int(convention)
    options.convention = packed & ~(FILE_UNITS | UV_WORLD)
    options.file_units = bool(packed & FILE_UNITS)
    options.uvs = 1 if packed & UV_WORLD else 0
    options.colors = 1 if colors else 0
    options.source_meters_per_unit = float(source_meters_per_unit)
    texels = lightmap_resolution
    if isinstance(texels, float) and texels.is_integer():
        texels = int(texels)
    try:
        if isinstance(texels, bool):
            raise TypeError
        texels = operator.index(texels)   # int, numpy integers -- not str, bool or 2.5
    except TypeError:
        raise TypeError(f"lightmap_resolution must be a whole number of texels, not {lightmap_resolution!r}") from None
    if texels < 0:
        raise ValueError(f"lightmap_resolution must be 0 (off) or a texel count, not {lightmap_resolution}")
    if texels > 0xFFFFFFFF:
        raise ValueError(f"lightmap_resolution must fit in 32 bits, not {lightmap_resolution}")
    options.lightmap_resolution = texels
    # Not checked here: the library refuses a negative, NaN or infinite tolerance by name.
    options.recognize_tolerance = float(recognize_tolerance)
    held = []
    if heal is not None:
        # The steps as JSON text: a str as it is, lists and dicts dumped. Not checked here: the
        # library refuses an unknown operator or parameter naming the step.
        import json as _json
        text = (heal if isinstance(heal, str) else _json.dumps(heal)).encode()
        held.append(text)
        options.heal = text
    if schema is not None:
        encoded = str(schema).encode()
        array = (c_char_p * 1)(encoded)
        options.schemas = array
        options.schema_count = 1
        held = [encoded, array]
    return options, held


class ValueKind(enum.IntEnum):
    """Which field of an attribute holds its value.

    **One-based, with zero meaning the attribute was not there** — see
    `include/cadaclysm.h`. A zero-based reading of this enum is off by one for
    every kind, which shows up as every text attribute printing an integer.
    """

    NONE = 0
    TEXT = 1
    INTEGER = 2
    REAL = 3
    BOOLEAN = 4
    #: The flat C struct cannot hold a list's elements, so `text` carries a
    #: `[a, b, c]` rendering of them.
    LIST = 5
    #: Another entity, with the id the file gave (`#4`) in `text`. Its own kind
    #: rather than TEXT so a consumer can follow it instead of showing it as
    #: prose.
    REFERENCE = 6


# ---- the structs the ABI returns by value ---------------------------------


class _Bounds(ctypes.Structure):
    _fields_ = [("min", c_float * 3), ("max", c_float * 3)]


class _Bounds64(ctypes.Structure):
    _fields_ = [("min", c_double * 3), ("max", c_double * 3)]


class _Attribute(ctypes.Structure):
    _fields_ = [
        ("name", c_char_p),
        ("kind", ctypes.c_int),
        ("text", c_char_p),
        ("integer", ctypes.c_int64),
        ("real", c_double),
        ("boolean", c_bool),
    ]


class _Mesh(ctypes.Structure):
    #: Field order must match `CadaclysmMesh` in `include/cadaclysm.h` exactly.
    #: `uvs` sits between `normals` and `indices`, which is where the header
    #: puts it; a copy that leaves it out still loads and still runs, and reads
    #: `uvs` as `indices` and the two halves of the real `indices` pointer as
    #: `vertex_count` and `index_count`. Measured on `extrusion.3dm` before this
    #: field was added: every drawn node came back with a null `indices`, a
    #: `vertex_count` of 995677168 and an `index_count` of 430 — the low and
    #: high words of a heap address — so the viewer drew nothing at all and
    #: raised nothing.
    #:
    #: `cadaclysm-capi/tests/bindings.rs` now pins this against the header, by
    #: field order and by whether each field is a pointer. It does not pin the
    #: exact ctypes type, so `c_float` becoming `c_double` is still yours to get
    #: right.
    _fields_ = [
        ("positions", POINTER(c_float)),
        ("normals", POINTER(c_float)),
        ("uvs", POINTER(c_float)),
        ("colors", POINTER(c_float)),
        ("indices", POINTER(c_uint32)),
        ("vertex_count", c_uint32),
        ("index_count", c_uint32),
    ]


class _Mesh64(ctypes.Structure):
    #: `CadaclysmMesh64`: `_Mesh` in `double`, save `colors` which stays float32.
    #: Same field-order contract as `_Mesh`; pinned by `tests/bindings.rs`.
    _fields_ = [
        ("positions", POINTER(c_double)),
        ("normals", POINTER(c_double)),
        ("uvs", POINTER(c_double)),
        ("colors", POINTER(c_float)),
        ("indices", POINTER(c_uint32)),
        ("vertex_count", c_uint32),
        ("index_count", c_uint32),
    ]


class _OpenOptions(ctypes.Structure):
    #: `CadaclysmOpenOptions`. Field order and `size` are the whole contract:
    #: `cadaclysm_open_options_init` fills the library's whole struct, so this
    #: list must match the header field for field -- `tests/bindings.rs` pins
    #: it -- and it may never reorder.
    _fields_ = [
        ("size", c_size_t),
        ("convention", c_uint32),
        ("spec", c_void_p),
        ("file_units", ctypes.c_bool),
        ("uvs", c_uint32),
        ("colors", c_uint32),
        ("source_meters_per_unit", c_double),
        ("schemas", POINTER(c_char_p)),
        ("schema_count", c_size_t),
        ("schema_text", POINTER(ctypes.c_uint8)),
        ("schema_length", c_size_t),
        # The pick hook is not exposed here -- passing null takes the
        # default (shallowest member, ties to archive order). `init` fills
        # the whole struct, so this list must match the header's field
        # order and length.
        ("pick", c_void_p),
        ("pick_user", c_void_p),
        ("lightmap_resolution", c_uint32),
        # Declared because init writes it; exposed on `open` in the next change.
        ("recognize_tolerance", c_double),
        ("heal", ctypes.c_char_p),
    ]


class _SvgOptions(ctypes.Structure):
    #: `CadaclysmSvgOptions`. Field order and `size` are the whole contract, as
    #: `_OpenOptions` above: `cadaclysm_svg_options_init` fills the library's
    #: whole struct, so this list must match the header field for field --
    #: `tests/bindings.rs` pins it -- and it may never reorder.
    _fields_ = [
        ("size", c_uint32),
        ("up", c_uint32),
        ("azimuth", c_double),
        ("elevation", c_double),
        ("fov", c_double),
        ("width", c_double),
        ("height", c_double),
        ("margin", c_double),
        ("tolerance", c_double),
        ("stroke_width", c_double),
        ("stroke", c_uint32),
        ("background", c_uint32),
        ("flags", c_uint32),
    ]


class _Polylines(ctypes.Structure):
    _fields_ = [
        ("positions", POINTER(c_float)),
        ("counts", POINTER(c_uint32)),
        ("polyline_count", c_uint32),
        ("vertex_count", c_uint32),
    ]


class _EdgeColors(ctypes.Structure):
    #: `CadaclysmEdgeColors`: four floats per polyline of the matching `_Polylines`.
    #: Pinned against the header by `tests/bindings.rs`; `Node.edge_colours` /
    #: `surface_edge_colours` read it.
    _fields_ = [
        ("rgba", POINTER(c_float)),
        ("count", c_uint32),
    ]


class _Polylines64(ctypes.Structure):
    #: `CadaclysmPolylines64`: `_Polylines` in float64, for `edges64` / `curves64` /
    #: `isocurves64`. Entry points declared below for the parity gate; a later task
    #: wires the Python wrapper methods themselves.
    _fields_ = [
        ("positions", POINTER(c_double)),
        ("counts", POINTER(c_uint32)),
        ("polyline_count", c_uint32),
        ("vertex_count", c_uint32),
    ]


class _Beziers(ctypes.Structure):
    #: `CadaclysmBeziers`: four control points a curve (`count * 12` floats) and four
    #: weights a curve (`count * 4`). Pinned against the header by `tests/bindings.rs`.
    _fields_ = [
        ("points", POINTER(c_float)),
        ("weights", POINTER(c_float)),
        ("count", c_uint32),
    ]


class _Beziers64(ctypes.Structure):
    #: `CadaclysmBeziers64`: `_Beziers` in `double`. Pinned by `tests/bindings.rs`.
    _fields_ = [
        ("points", POINTER(c_double)),
        ("weights", POINTER(c_double)),
        ("count", c_uint32),
    ]


class _Collision(ctypes.Structure):
    #: `CadaclysmCollision`; `size` first, which the caller fills. Pinned by `tests/bindings.rs`.
    _fields_ = [
        ("size", c_uint32),
        ("shape", c_uint32),
        ("confidence", c_uint32),
        ("axis", c_uint32),
        ("frame", c_double * 16),
        ("half_extent", c_double * 3),
        ("radius", c_double),
        ("height", c_double),
        ("error", c_double),
        ("hull_vertex_count", c_uint32),
        ("hull_index_count", c_uint32),
    ]


class _Material(ctypes.Structure):
    #: `CadaclysmMaterial`: a glTF primitive's PBR material. Pinned by `tests/bindings.rs`;
    #: `Node.material` reads it.
    _fields_ = [
        ("name", c_char_p),
        ("base_color", c_float * 4),
        ("metallic", c_float),
        ("roughness", c_float),
        ("alpha_mode", c_uint32),
        ("alpha_cutoff", c_float),
        ("double_sided", c_bool),
        ("base_color_image", c_uint32),
        ("base_color_uv_set", c_uint32),
        ("uv_offset", c_float * 2),
        ("uv_rotation", c_float),
        ("uv_scale", c_float * 2),
        ("wrap_u", c_uint32),
        ("wrap_v", c_uint32),
        ("mag_filter", c_uint32),
        ("min_filter", c_uint32),
    ]


class _Image(ctypes.Structure):
    #: `CadaclysmImage`: an image a material names, encoded. `Scene.image` reads it.
    _fields_ = [
        ("bytes", POINTER(c_uint8)),
        ("size", c_size_t),
        ("mime", c_char_p),
        ("name", c_char_p),
    ]


class _CollisionHull(ctypes.Structure):
    _fields_ = [
        ("positions", POINTER(c_float)),
        ("indices", POINTER(c_uint32)),
        ("vertex_count", c_uint32),
        ("index_count", c_uint32),
    ]



class _Face(ctypes.Structure):
    #: `CadaclysmFace`. Field order and the fixed array widths are the contract; a
    #: mismatch here reads one face's frame as the next one's domain. Pinned against the
    #: header by `cadaclysm-capi/tests/bindings.rs`.
    _fields_ = [
        ("kind", c_uint32),
        ("reversed", c_uint32),
        ("transposed", c_uint32),
        ("reserved", c_uint32),
        ("origin", c_float * 4),
        ("ax", c_float * 4),
        ("ay", c_float * 4),
        ("az", c_float * 4),
        ("domain", c_float * 4),
        ("scalars", c_float * 4),
        ("loop_start", c_uint32),
        ("loop_count", c_uint32),
        ("profile_start", c_uint32),
        ("profile_count", c_uint32),
        ("profile2_start", c_uint32),
        ("profile2_count", c_uint32),
        ("nurbs_start", c_uint32),
        ("nurbs_count", c_uint32),
    ]


class _Surfaces(ctypes.Structure):
    #: `CadaclysmSurfaces`. The counts are in elements, not floats: `point_count` counts
    #: (u, v) pairs and `profile_count` counts four-float samples, so each array is that
    #: many times its stride.
    _fields_ = [
        ("faces", POINTER(_Face)),
        ("face_count", c_uint32),
        ("loops", POINTER(c_uint32)),
        ("loop_count", c_uint32),
        ("points", POINTER(c_float)),
        ("point_count", c_uint32),
        ("profiles", POINTER(c_float)),
        ("profile_count", c_uint32),
        ("nurbs", POINTER(c_float)),
        ("nurbs_count", c_uint32),
        ("shared", POINTER(c_uint32)),
        ("shared_count", c_uint32),
        ("duplicate", POINTER(c_uint32)),
        ("duplicate_count", c_uint32),
    ]


class _GpuSurfaces(ctypes.Structure):
    #: `CadaclysmGpuSurfaces`: a part's exact faces packed for a GPU surface evaluator, and
    #: its exact edges. Owned by the caller -- freed with `cadaclysm_gpu_surfaces_free`.
    #: Entry points declared below for the parity gate; a later task wires the Python
    #: wrapper methods themselves.
    _fields_ = [
        ("faces", POINTER(_Face)),
        ("face_count", c_uint32),
        ("surface_count", c_uint32),
        ("loops", POINTER(c_uint32)),
        ("loops_len", c_uint32),
        ("points", POINTER(c_float)),
        ("points_len", c_uint32),
        ("profiles", POINTER(c_float)),
        ("profiles_len", c_uint32),
        ("nurbs", POINTER(c_float)),
        ("nurbs_len", c_uint32),
        ("shared", POINTER(c_uint32)),
        ("shared_len", c_uint32),
        ("tiles", POINTER(c_uint32)),
        ("tiles_len", c_uint32),
        ("tile_domains", POINTER(c_float)),
        ("tile_domains_len", c_uint32),
        ("tile_samples", POINTER(c_float)),
        ("tile_samples_len", c_uint32),
        ("tile_boxes", POINTER(c_float)),
        ("tile_boxes_len", c_uint32),
        ("edges", POINTER(c_float)),
        ("edges_len", c_uint32),
        ("bounds", c_double * 6),
        ("about", c_double * 3),
    ]


class _FemOptions(ctypes.Structure):
    #: `CadaclysmFemOptions`. Field order and `size` are the whole contract, as
    #: `_OpenOptions` above: `cadaclysm_fem_options_init` fills the library's whole
    #: struct, so this list must match the header field for field --
    #: `tests/bindings.rs` pins it -- and it may never reorder. A field the library
    #: has and this list does not is written **past** what `Node.fem_mesh`
    #: allocated, which is the `CadaclysmOpenOptions` overrun that pin exists for.
    _fields_ = [
        ("size", c_size_t),
        ("tolerance", c_double),
        ("max_size", c_double),
    ]


class _FemMeshView(ctypes.Structure):
    #: `CadaclysmFemMeshView`. Every pointer here is borrowed from the FEM handle
    #: and dies with it; the counts are in elements, so `nodes` holds
    #: `node_count * 3` doubles and `triangles` `triangle_count * 3` indices.
    #: Pinned against the header by `tests/bindings.rs`, which is the only thing
    #: standing between a missing field here and reading `min_angle` out of
    #: `watertight`.
    _fields_ = [
        ("nodes", POINTER(c_double)),
        ("node_count", c_uint32),
        ("triangles", POINTER(c_uint32)),
        ("triangle_count", c_uint32),
        ("triangle_face", POINTER(c_uint32)),
        ("node_kind", POINTER(c_uint32)),
        ("node_entity", POINTER(c_uint32)),
        ("face_count", c_uint32),
        ("edge_count", c_uint32),
        ("vertex_count", c_uint32),
        ("open_edge_count", c_uint32),
        ("folded_edge_count", c_uint32),
        ("watertight", c_bool),
        ("from_mesh", c_bool),
        ("min_angle", c_double),
        ("worst_triangle", c_uint32),
        ("longest_edge", c_double),
    ]


class _FemEdge(ctypes.Structure):
    #: `CadaclysmFemEdge`: one B-rep edge's node chain. Pinned by `tests/bindings.rs`.
    _fields_ = [
        ("id", c_uint32),
        ("nodes", POINTER(c_uint32)),
        ("node_count", c_uint32),
        ("runs", POINTER(c_uint32)),
        ("run_count", c_uint32),
        ("face_a", c_uint32),
        ("face_b", c_uint32),
        ("end_a", c_uint32),
        ("end_b", c_uint32),
        ("closed", c_bool),
        ("seam", c_bool),
    ]


class _FemVertex(ctypes.Structure):
    #: `CadaclysmFemVertex`. `point` is a fixed array of three doubles, not a
    #: pointer: it is the vertex's own position, copied into the struct.
    #: Pinned by `tests/bindings.rs`.
    _fields_ = [
        ("node", c_uint32),
        ("point", c_double * 3),
        ("has_position", c_bool),
    ]


class _Freedom(ctypes.Structure):
    #: `CadaclysmFreedom`. `motion` and `axis` are `uint32_t`, not the enum types,
    #: as the header's own note on `CadaclysmConvention` explains. Pinned by
    #: `tests/bindings.rs`.
    _fields_ = [
        ("motion", c_uint32),
        ("axis", c_uint32),
        ("has_lower", c_bool),
        ("lower", c_double),
        ("has_upper", c_bool),
        ("upper", c_double),
    ]


class _TaskTime(ctypes.Structure):
    _fields_ = [
        ("has_schedule_start", c_bool),
        ("schedule_start", c_double),
        ("has_schedule_finish", c_bool),
        ("schedule_finish", c_double),
        ("has_early_start", c_bool),
        ("early_start", c_double),
        ("has_early_finish", c_bool),
        ("early_finish", c_double),
        ("has_late_start", c_bool),
        ("late_start", c_double),
        ("has_late_finish", c_bool),
        ("late_finish", c_double),
        ("has_actual_start", c_bool),
        ("actual_start", c_double),
        ("has_actual_finish", c_bool),
        ("actual_finish", c_double),
        ("has_duration", c_bool),
        ("duration", c_double),
    ]


class _ElementState(ctypes.Structure):
    _fields_ = [
        ("node", c_uint32),
        ("phase", c_uint32),
        ("progress", c_double),
        ("has_variance", c_bool),
        ("variance", c_double),
    ]


class _WorkTime(ctypes.Structure):
    _fields_ = [
        ("has_start", c_bool),
        ("start", c_double),
        ("has_finish", c_bool),
        ("finish", c_double),
        ("has_pattern", c_bool),
        ("kind", c_uint32),
        ("has_position", c_bool),
        ("position", ctypes.c_int32),
        ("has_interval", c_bool),
        ("interval", c_uint32),
        ("has_occurrences", c_bool),
        ("occurrences", c_uint32),
    ]


# ---- loading the library --------------------------------------------------

#: Every entry point in `include/cadaclysm.h`, as `(name, restype, argtypes)`.
#:
#: Declared in full, and all of them rather than the few any one caller uses:
#: without a `restype` ctypes assumes `int`, which truncates every pointer
#: these return on a 64-bit build, and a handle truncated to 32 bits is a
#: crash somewhere else entirely.
_ENTRY_POINTS = [
    ("cadaclysm_last_error", c_char_p, []),
    ("cadaclysm_version", c_char_p, []),
    ("cadaclysm_parse_colour", c_bool, [c_char_p, POINTER(c_double)]),
    ("cadaclysm_license_set", ctypes.c_bool, [c_char_p]),
    ("cadaclysm_license_info", c_char_p, []),
    ("cadaclysm_license_notice_count", c_uint64, []),
    ("cadaclysm_build_date", c_char_p, []),
    ("cadaclysm_open", c_void_p, [c_char_p, POINTER(_OpenOptions)]),
    ("cadaclysm_open_memory", c_void_p,
     [POINTER(ctypes.c_uint8), c_size_t, c_char_p, POINTER(_OpenOptions)]),
    ("cadaclysm_open_options_init", None, [POINTER(_OpenOptions)]),
    ("cadaclysm_close", None, [c_void_p]),
    ("cadaclysm_source_name", c_char_p, [c_void_p]),
    ("cadaclysm_node_count", c_uint32, [c_void_p]),
    ("cadaclysm_root_count", c_uint32, [c_void_p]),
    ("cadaclysm_root", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_schema", c_char_p, [c_void_p]),
    ("cadaclysm_schema_read", c_char_p, [c_void_p]),
    ("cadaclysm_metres_per_unit", c_double, [c_void_p]),
    ("cadaclysm_tolerances", c_bool, [c_void_p, POINTER(c_double), POINTER(c_double)]),
    ("cadaclysm_bounds", _Bounds, [c_void_p]),
    ("cadaclysm_bounds64", _Bounds64, [c_void_p]),
    ("cadaclysm_node_parent", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_node_child_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_node_child", c_uint32, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_node_depth", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_node_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_node_kind", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_node_visible", c_bool, [c_void_p, c_uint32]),
    ("cadaclysm_node_save_mesh", c_bool, [c_void_p, c_uint32, c_char_p, c_char_p]),
    ("cadaclysm_scene_save", c_bool, [c_void_p, c_char_p, c_char_p]),
    ("cadaclysm_svg_options_init", None, [POINTER(_SvgOptions)]),
    ("cadaclysm_scene_svg_text", c_char_p, [c_void_p, POINTER(_SvgOptions)]),
    ("cadaclysm_scene_svg", c_bool, [c_void_p, c_char_p, POINTER(_SvgOptions)]),
    ("cadaclysm_node_svg_text", c_char_p, [c_void_p, c_uint32, POINTER(_SvgOptions)]),
    ("cadaclysm_node_svg", c_bool, [c_void_p, c_uint32, c_char_p, POINTER(_SvgOptions)]),
    ("cadaclysm_mesh_format_count", c_uint32, []),
    ("cadaclysm_mesh_format", c_char_p, [c_uint32]),
    ("cadaclysm_mesh_format_extension", c_char_p, [c_uint32]),
    ("cadaclysm_mesh_format_label", c_char_p, [c_uint32]),
    ("cadaclysm_format_count", c_uint32, []),
    ("cadaclysm_format_name", c_char_p, [c_uint32]),
    ("cadaclysm_format_extensions", c_char_p, [c_uint32]),
    ("cadaclysm_query", c_uint32,
     [c_void_p, c_char_p, POINTER(c_uint32), c_uint32]),
    # `NULL` for the parent, which is a `const CadaclysmWindow *`. A viewer with
    # a window of its own should pass one; this binding does not, because pyglet
    # hands out a window handle only through platform-specific attributes and a
    # wrong pointer here reaches a platform API.
    ("cadaclysm_pick_file", c_char_p, [c_void_p]),
    ("cadaclysm_pick_save", c_char_p, [c_void_p, c_char_p]),
    ("cadaclysm_node_id", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_node_color", c_bool, [c_void_p, c_uint32, POINTER(c_float)]),
    ("cadaclysm_node_own_color", c_bool, [c_void_p, c_uint32, POINTER(c_float)]),
    ("cadaclysm_node_transform", None, [c_void_p, c_uint32, POINTER(c_double)]),
    ("cadaclysm_node_attribute_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_node_attribute", _Attribute, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_placement_count", c_uint32, [c_void_p]),
    ("cadaclysm_placement_geometry", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_placement_select", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_placement_transform", None, [c_void_p, c_uint32, POINTER(c_double)]),
    ("cadaclysm_node_can_mesh", c_bool, [c_void_p, c_uint32]),
    ("cadaclysm_node_mesh", _Mesh, [c_void_p, c_uint32]),
    ("cadaclysm_node_mesh_lightmap_uvs", POINTER(c_float), [c_void_p, c_uint32, POINTER(c_uint32)]),
    ("cadaclysm_node_mesh64", _Mesh64, [c_void_p, c_uint32]),
    ("cadaclysm_lod_levels", c_uint32, []),
    ("cadaclysm_node_mesh_lod", _Mesh, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_node_lod_error", c_float, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_node_collision", c_bool, [c_void_p, c_uint32, c_uint32, POINTER(_Collision)]),
    ("cadaclysm_node_material", c_bool, [c_void_p, c_uint32, POINTER(_Material)]),
    ("cadaclysm_image_count", c_uint32, [c_void_p]),
    ("cadaclysm_image", c_bool, [c_void_p, c_uint32, POINTER(_Image)]),
    ("cadaclysm_node_collision_hull", _CollisionHull, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_node_bounds_placed", _Bounds, [c_void_p, c_uint32, POINTER(c_double)]),
    ("cadaclysm_node_bounds_placed64", _Bounds64, [c_void_p, c_uint32, POINTER(c_double)]),
    ("cadaclysm_node_is_meshed", c_bool, [c_void_p, c_uint32]),
    ("cadaclysm_node_surface_edges", _Polylines, [c_void_p, c_uint32]),
    ("cadaclysm_node_surface_edge_beziers", _Beziers, [c_void_p, c_uint32]),
    ("cadaclysm_node_surface_edge_colors", _EdgeColors, [c_void_p, c_uint32]),
    ("cadaclysm_node_surface_isocurves", _Polylines, [c_void_p, c_uint32]),
    ("cadaclysm_node_surface_pick", c_bool,
     [c_void_p, c_uint32, POINTER(c_double), POINTER(c_double), POINTER(c_double)]),
    ("cadaclysm_node_surface_proxy_mesh", _Mesh, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_node_triangle_estimate", ctypes.c_int64, [c_void_p, c_uint32]),
    ("cadaclysm_node_surfaces", _Surfaces, [c_void_p, c_uint32]),
    ("cadaclysm_node_gpu_surfaces", POINTER(_GpuSurfaces), [c_void_p, c_uint32, c_double]),
    ("cadaclysm_gpu_surfaces_free", None, [POINTER(_GpuSurfaces)]),
    ("cadaclysm_node_brep", c_void_p, [c_void_p, c_uint32]),
    ("cadaclysm_brep_release", None, [c_void_p]),
    ("cadaclysm_brep_manifold", c_bool, [c_void_p, POINTER(c_uint32)]),
    ("cadaclysm_brep_sew", c_void_p, [c_void_p, c_double, c_double, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_health", c_void_p, [c_void_p, c_double, c_bool]),
    ("cadaclysm_brep_health_free", None, [c_void_p]),
    ("cadaclysm_brep_health_summary", c_bool, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_health_free_edges", c_uint32, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_health_wires", c_uint32, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_health_small", c_uint32, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_health_crack_edges", c_uint32, [c_void_p, POINTER(c_uint32)]),
    ("cadaclysm_brep_healed", c_void_p, [c_void_p, c_double, c_uint32]),
    ("cadaclysm_brep_heal_body", c_void_p, [c_void_p]),
    ("cadaclysm_brep_heal_free", None, [c_void_p]),
    ("cadaclysm_brep_heal_summary", c_bool, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_heal_fixes", c_uint32, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_heal_refused", c_uint32, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_edge_tolerance", c_double, [c_void_p, c_uint32]),
    ("cadaclysm_brep_recognized", c_void_p, [c_void_p, c_double]),
    ("cadaclysm_brep_recognize_body", c_void_p, [c_void_p]),
    ("cadaclysm_brep_recognize_free", None, [c_void_p]),
    ("cadaclysm_brep_recognize_summary", c_bool, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_recognize_faces", c_uint32, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_recognize_refused", c_uint32, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_recognize_edges", c_uint32, [c_void_p, POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_brep_layout_id", c_char_p, []),
    ("cadaclysm_surface_matrix", None, [c_void_p, POINTER(c_float)]),
    ("cadaclysm_node_bounds", _Bounds, [c_void_p, c_uint32]),
    ("cadaclysm_node_bounds64", _Bounds64, [c_void_p, c_uint32]),
    ("cadaclysm_node_instance_of", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_node_select_as", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_node_generator", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_diagnostic_count", c_uint32, [c_void_p]),
    ("cadaclysm_diagnostic", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_diagnostics_json", c_char_p, [c_void_p]),
    ("cadaclysm_geometry_diagnostic_count", c_uint32, [c_void_p]),
    ("cadaclysm_geometry_diagnostic", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_link_count", c_uint32, [c_void_p]),
    ("cadaclysm_link_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_link_node_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_link_node", c_uint32, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_joint_count", c_uint32, [c_void_p]),
    ("cadaclysm_joint_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_joint_start", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_joint_end", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_joint_pair_kind", ctypes.c_int32, [c_void_p, c_uint32]),
    ("cadaclysm_joint_pair_type", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_joint_pair_kind_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_joint_pair_parameters", c_size_t, [c_void_p, c_uint32, POINTER(c_double), c_size_t]),
    ("cadaclysm_joint_pair_pitch", c_double, [c_void_p, c_uint32]),
    ("cadaclysm_joint_pair_frames", c_bool,
     [c_void_p, c_uint32, POINTER(c_double), POINTER(c_double)]),
    ("cadaclysm_joint_freedom_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_joint_freedom", c_bool, [c_void_p, c_uint32, c_uint32, POINTER(_Freedom)]),
    ("cadaclysm_state_count", c_uint32, [c_void_p]),
    ("cadaclysm_state_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_state_value_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_state_value", c_uint32,
     [c_void_p, c_uint32, c_uint32, POINTER(c_uint32), POINTER(c_double), c_uint32]),
    ("cadaclysm_sequence_count", c_uint32, [c_void_p]),
    ("cadaclysm_sequence_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_sequence_closed", c_bool, [c_void_p, c_uint32]),
    ("cadaclysm_sequence_seconds_per_unit", c_double, [c_void_p, c_uint32]),
    ("cadaclysm_sequence_segment_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_sequence_segment", c_bool,
     [c_void_p, c_uint32, c_uint32, POINTER(c_uint32), POINTER(c_double), POINTER(c_uint32)]),
    ("cadaclysm_schedule_count", c_uint32, [c_void_p]),
    ("cadaclysm_schedule_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_schedule_identification", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_schedule_kind", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_schedule_kind_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_schedule_start", c_bool, [c_void_p, c_uint32, POINTER(c_double)]),
    ("cadaclysm_schedule_finish", c_bool, [c_void_p, c_uint32, POINTER(c_double)]),
    ("cadaclysm_task_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_task_name", c_char_p, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_task_identification", c_char_p, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_task_kind", c_uint32, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_task_kind_name", c_char_p, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_task_status", c_char_p, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_task_milestone", c_bool, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_task_parent", c_bool, [c_void_p, c_uint32, c_uint32, POINTER(c_uint32)]),
    ("cadaclysm_task_time", c_bool, [c_void_p, c_uint32, c_uint32, POINTER(_TaskTime)]),
    ("cadaclysm_task_node_count", c_uint32, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_task_nodes", c_uint32, [c_void_p, c_uint32, c_uint32, POINTER(c_uint32), c_uint32]),
    ("cadaclysm_task_link_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_task_link", c_bool,
     [c_void_p, c_uint32, c_uint32, POINTER(c_uint32), POINTER(c_uint32), POINTER(c_uint32),
      POINTER(c_double), POINTER(c_bool)]),
    ("cadaclysm_task_link_kind_name", c_char_p, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_schedule_at", ctypes.c_int64,
     [c_void_p, c_uint32, c_double, c_uint32, POINTER(_ElementState), c_uint32]),
    ("cadaclysm_calendar_count", c_uint32, [c_void_p]),
    ("cadaclysm_calendar_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_calendar_identification", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_calendar_kind", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_calendar_kind_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_calendar_working_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_calendar_exception_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_calendar_work_time", c_bool, [c_void_p, c_uint32, c_bool, c_uint32, POINTER(_WorkTime)]),
    ("cadaclysm_calendar_work_time_name", c_char_p, [c_void_p, c_uint32, c_bool, c_uint32]),
    ("cadaclysm_calendar_work_time_days", c_uint32,
     [c_void_p, c_uint32, c_bool, c_uint32, POINTER(ctypes.c_uint8), c_uint32]),
    ("cadaclysm_calendar_work_time_weekdays", c_uint32,
     [c_void_p, c_uint32, c_bool, c_uint32, POINTER(ctypes.c_uint8), c_uint32]),
    ("cadaclysm_calendar_work_time_months", c_uint32,
     [c_void_p, c_uint32, c_bool, c_uint32, POINTER(ctypes.c_uint8), c_uint32]),
    ("cadaclysm_calendar_work_time_periods", c_uint32,
     [c_void_p, c_uint32, c_bool, c_uint32, POINTER(c_double), c_uint32]),
    ("cadaclysm_task_calendar", c_bool, [c_void_p, c_uint32, c_uint32, POINTER(c_uint32)]),
    ("cadaclysm_task_duration_kind", c_uint32, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_task_work_duration", c_bool,
     [c_void_p, c_uint32, c_uint32, POINTER(c_double), POINTER(c_double)]),
    ("cadaclysm_calendar_working_periods", c_uint32,
     [c_void_p, c_uint32, c_double, c_double, POINTER(c_double), c_uint32, POINTER(c_uint32)]),
    ("cadaclysm_calendar_working_seconds", c_uint32,
     [c_void_p, c_uint32, c_double, c_double, POINTER(c_double)]),
    ("cadaclysm_calendar_add_work", c_uint32,
     [c_void_p, c_uint32, c_double, c_double, c_double, POINTER(c_double)]),
    ("cadaclysm_calendar_error_message", c_char_p, [c_uint32]),
    ("cadaclysm_pmi_count", c_uint32, [c_void_p]),
    ("cadaclysm_pmi_kind", ctypes.c_int32, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_kind_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_type", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_label", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_text", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_callout", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_value", c_double, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_lower", c_double, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_upper", c_double, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_fit", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_modifier_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_modifier", c_char_p, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_pmi_datum_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_datum_label", c_char_p, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_pmi_datum_modifiers", c_char_p, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_pmi_target_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_target", c_bool,
     [c_void_p, c_uint32, c_uint32, POINTER(c_uint32), POINTER(c_uint32), POINTER(c_uint32), POINTER(c_uint32)]),
    ("cadaclysm_pmi_polyline_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_polyline", c_uint32, [c_void_p, c_uint32, c_uint32, POINTER(c_double), c_uint32]),
    ("cadaclysm_pmi_unit_size", c_double, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_unit_second_size", c_double, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_unit_area", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_view_count", c_uint32, [c_void_p]),
    ("cadaclysm_pmi_view_name", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_view_camera", c_bool, [c_void_p, c_uint32, POINTER(c_double)]),
    ("cadaclysm_pmi_view_perspective", ctypes.c_int32, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_view_item_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_view_item", c_uint32, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_pmi_view_clip_plane_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_pmi_view_clip_plane", c_bool, [c_void_p, c_uint32, c_uint32, POINTER(c_double)]),
    ("cadaclysm_pose", c_void_p,
     [c_void_p, POINTER(c_uint32), POINTER(c_uint32), POINTER(c_double), c_uint32, c_uint32]),
    ("cadaclysm_pose_state", c_void_p, [c_void_p, c_uint32, c_uint32]),
    ("cadaclysm_pose_sequence", c_void_p, [c_void_p, c_uint32, c_double, c_uint32]),
    ("cadaclysm_pose_free", None, [c_void_p]),
    ("cadaclysm_pose_ground", c_uint32, [c_void_p]),
    ("cadaclysm_pose_node_count", c_uint32, [c_void_p]),
    ("cadaclysm_pose_node_transform", None, [c_void_p, c_uint32, POINTER(c_double)]),
    ("cadaclysm_pose_unsolved_count", c_uint32, [c_void_p]),
    ("cadaclysm_pose_unsolved", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_pose_diagnostic_count", c_uint32, [c_void_p]),
    ("cadaclysm_pose_diagnostic", c_char_p, [c_void_p, c_uint32]),
    ("cadaclysm_pose_out_of_range_count", c_uint32, [c_void_p]),
    ("cadaclysm_pose_out_of_range", c_bool,
     [c_void_p, c_uint32, POINTER(c_uint32), POINTER(c_uint32), POINTER(c_double)]),
    ("cadaclysm_kinematics_base", c_uint32, [c_void_p]),
    ("cadaclysm_node_edges", _Polylines, [c_void_p, c_uint32]),
    ("cadaclysm_node_edge_colors", _EdgeColors, [c_void_p, c_uint32]),
    ("cadaclysm_node_curves", _Polylines, [c_void_p, c_uint32]),
    ("cadaclysm_node_isocurves", _Polylines, [c_void_p, c_uint32]),
    ("cadaclysm_node_edges64", _Polylines64, [c_void_p, c_uint32]),
    ("cadaclysm_node_curves64", _Polylines64, [c_void_p, c_uint32]),
    ("cadaclysm_node_isocurves64", _Polylines64, [c_void_p, c_uint32]),
    ("cadaclysm_node_edge_beziers", _Beziers, [c_void_p, c_uint32]),
    ("cadaclysm_node_curve_beziers", _Beziers, [c_void_p, c_uint32]),
    ("cadaclysm_node_isocurve_beziers", _Beziers, [c_void_p, c_uint32]),
    ("cadaclysm_node_edge_beziers64", _Beziers64, [c_void_p, c_uint32]),
    ("cadaclysm_node_curve_beziers64", _Beziers64, [c_void_p, c_uint32]),
    ("cadaclysm_node_isocurve_beziers64", _Beziers64, [c_void_p, c_uint32]),
    ("cadaclysm_node_silhouette_beziers", _Beziers64, [c_void_p, c_uint32, POINTER(_SvgOptions)]),
    ("cadaclysm_realize_all", c_uint32, [c_void_p]),
    ("cadaclysm_realize_meshes", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_realized", c_uint32, [c_void_p]),
    ("cadaclysm_realize_total", c_uint32, [c_void_p]),
    ("cadaclysm_cancel", None, [c_void_p]),
    ("cadaclysm_forget_meshes", None, [c_void_p]),
    ("cadaclysm_meshlets_build", c_void_p,
     [POINTER(c_float), POINTER(c_float), c_size_t, POINTER(c_uint32), c_size_t, c_uint32, c_uint32, ctypes.c_int32]),
    ("cadaclysm_meshlets_count", c_uint32, [c_void_p]),
    ("cadaclysm_meshlets_free", None, [c_void_p]),
    ("cadaclysm_meshlet_triangle_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_meshlet_vertex_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_meshlet_level", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_meshlet_group", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_meshlet_error", c_float, [c_void_p, c_uint32]),
    ("cadaclysm_meshlet_child_count", c_uint32, [c_void_p, c_uint32]),
    ("cadaclysm_meshlet_positions", None, [c_void_p, c_uint32, POINTER(c_float)]),
    ("cadaclysm_meshlet_normals", None, [c_void_p, c_uint32, POINTER(c_float)]),
    ("cadaclysm_meshlet_indices", None, [c_void_p, c_uint32, POINTER(c_uint32)]),
    ("cadaclysm_meshlet_children", None, [c_void_p, c_uint32, POINTER(c_uint32)]),
    # The FEM surface mesh: one handle per meshed body, freed by the caller. The
    # `.msh` text comes back as `c_char_p` and so as a Python `bytes` copy, which
    # is what makes the borrowed-slot lifetime `cadaclysm_fem_mesh_msh_text`
    # documents a non-issue here -- see `FemMesh.msh_text`.
    ("cadaclysm_fem_options_init", None, [POINTER(_FemOptions)]),
    ("cadaclysm_node_fem_mesh", c_void_p,
     [c_void_p, c_uint32, POINTER(c_double), POINTER(_FemOptions)]),
    ("cadaclysm_fem_mesh_free", None, [c_void_p]),
    ("cadaclysm_fem_mesh_view", c_bool, [c_void_p, POINTER(_FemMeshView)]),
    ("cadaclysm_fem_mesh_edge", c_bool, [c_void_p, c_uint32, POINTER(_FemEdge)]),
    ("cadaclysm_fem_mesh_vertex", c_bool, [c_void_p, c_uint32, POINTER(_FemVertex)]),
    ("cadaclysm_fem_mesh_open_edge", c_bool,
     [c_void_p, c_uint32, POINTER(c_uint32), POINTER(c_uint32), POINTER(c_uint32)]),
    ("cadaclysm_fem_mesh_folded_edge", c_bool,
     [c_void_p, c_uint32, POINTER(c_uint32), POINTER(c_uint32), POINTER(c_uint32)]),
    ("cadaclysm_fem_mesh_crossing_count", c_uint32, [c_void_p]),
    ("cadaclysm_fem_mesh_crossing", c_bool,
     [c_void_p, c_uint32, POINTER(c_uint32), POINTER(c_uint32)]),
    ("cadaclysm_fem_mesh_msh_text", c_char_p, [c_void_p]),
    ("cadaclysm_fem_mesh_save_msh", c_bool, [c_void_p, c_char_p]),
]


#: The libraries that carry the node API, in the order they are looked for: the single
#: library's flavours that hold it, then the separate library of earlier releases.
#: As `cadaclysm-capi-rt`'s `READER_STEMS`.
_LIBRARY_STEMS = ['cadaclysm', 'cadaclysm_formats', 'cadaclysm_kernel_reader', 'cadaclysm_reader', 'cadaclysm_capi']


def _library_names() -> list[str]:
    suffix = {"Windows": ".dll", "Darwin": ".dylib"}.get(platform.system(), ".so")
    return [stem + suffix if suffix == ".dll" else "lib" + stem + suffix for stem in _LIBRARY_STEMS]


def library_path() -> Path:
    """Where the shared library is, preferring a release build over a debug one.

    `CADACLYSM_LIBRARY` first: a file, or a directory to look in; then next to this file; then
    a `lib/` directory in any ancestor (the SDK layout); then a `target/release` (or
    `target/debug`) in any ancestor (this repository's layout). Each place is asked for
    every name in `_LIBRARY_STEMS`, in order: one library of any flavour that holds
    the node API, else the separate library of earlier releases.
    """
    names = _library_names()
    P = Path
    override, variable = os.environ.get("CADACLYSM_LIBRARY"), "CADACLYSM_LIBRARY"
    if override:
        candidate = P(override)
        # A directory or the library itself, since both are things to point at.
        if candidate.is_dir():
            for name in names:
                if (candidate / name).exists():
                    return candidate / name
        elif candidate.exists():
            return candidate
        raise CadaclysmError(f"{variable}={override} names nothing that exists"
                      + (f" (looked for {', '.join(names)})" if candidate.is_dir() else ""))

    here = P(__file__).resolve().parent
    # Walking up from this file: an SDK checkout keeps the library in `lib/` beside
    # the wrappers; the repository this example ships in keeps it in `target/release`
    # (or `target/debug`, a fallback for a machine that only built that).
    places = [here]
    places += [ancestor / "lib" for ancestor in [here, *here.parents]]
    for ancestor in [here, *here.parents]:
        places += [ancestor / "target" / profile for profile in ("release", "debug")]
    searched = [place / name for place in places for name in names]
    for candidate in searched:
        if candidate.exists():
            return candidate
    raise CadaclysmError(
        f"none of {', '.join(names)} found. Looked in:\n"
        + "".join(f"    {place}\n" for place in places)
        + "Build one with:\n    cargo build --release -p cadaclysm-capi\n"
        "or run fetch.py in an SDK checkout, or point CADACLYSM_LIBRARY at it."
    )


def _flavour_of(library) -> tuple[str, str] | None:
    """`(flavour, features)` for one of the single library's flavours, or None for a
    separate library of an earlier release, which exports neither call."""
    try:
        flavour, features = library.cadaclysm_flavour, library.cadaclysm_features
    except AttributeError:
        return None
    flavour.restype = features.restype = ctypes.c_char_p
    flavour.argtypes = features.argtypes = []
    return flavour().decode(), features().decode()


def _not_in_flavour(name: str, flavour: str, features: str):
    """What a flavour that leaves `name` out binds in its place: a call that says so."""
    def missing(*_args):
        raise CadaclysmError(f"{_short_name(name)}: not in this library's flavour ('{flavour}', "
                      f"features {features or 'none'}); the full flavour has it")
    missing.__name__ = name
    return missing


def _short_name(name: str) -> str:
    """A C name as this module's errors say it: `cadaclysm_node_count` as `node_count`."""
    return name.removeprefix("cadaclysm_")


_library = None
_flavour: tuple[str, str] = ("", "")


def _lib() -> ctypes.CDLL:
    """The loaded library, declared and cached.

    Cached because `CDLL` on an already-loaded library is cheap but the
    `argtypes` assignment below is not free, and because two `CDLL` objects
    over one library would each re-declare the same function objects.

    A flavour of the single library binds what it has: an entry point it leaves out
    becomes a call that raises, naming the flavour, and only when called. A flavour
    with no node API at all (the kernel flavour) is refused here, at first use. A
    separate library of an earlier release must have every entry point, as before.
    """
    global _library, _flavour
    if _library is None:
        path = library_path()
        library = ctypes.CDLL(str(path))
        flavoured = _flavour_of(library)
        if flavoured is not None and "nodes" not in flavoured[1].split(","):
            raise CadaclysmError(
                f"{path}: the '{flavoured[0]}' flavour has no node API; load cadaclysm "
                "or cadaclysm_formats")
        for name, restype, argtypes in _ENTRY_POINTS:
            # A library older than this file is the likeliest reason a symbol is
            # missing, and `getattr` on a CDLL reports it as a bare AttributeError
            # naming only the symbol -- which reads as a bug in this module rather
            # than as a stale build. Measured: a library built before
            # `cadaclysm_node_isocurves` was added dies here on the *first* ABI
            # call of any kind, because every entry point is bound up front.
            try:
                function = getattr(library, name)
            except AttributeError:
                if flavoured is not None:
                    setattr(library, name, _not_in_flavour(name, *flavoured))
                    continue
                raise CadaclysmError(
                    f"{path} has no {name}: the library is older than this copy of "
                    f"cadaclysm.py, which declares {len(_ENTRY_POINTS)} entry points. "
                    "Rebuild it with `cargo build --release -p cadaclysm-capi`."
                ) from None
            function.restype, function.argtypes = restype, argtypes
        _flavour = flavoured or ("reader", "")
        _library = library
    return _library


def flavour() -> str:
    """Which library this is: `"full"`, `"kernel"` or `"formats"` for a flavour of the
    single library, `"reader"` for the separate `cadaclysm_capi` of earlier releases."""
    _lib()
    return _flavour[0]


def features() -> str:
    """The features the library was built with, comma-separated (`"nodes,kernel,bim"`),
    or `""` for the separate `cadaclysm_capi` of earlier releases."""
    _lib()
    return _flavour[1]


_numpy_module = None


def _numpy():
    """`numpy`, imported on first use.

    Deferred so that reading a file's tree, ids and attributes — which is most
    of what an evaluation does — needs nothing outside the standard library.
    Only `Mesh` and `Polylines` reach this.
    """
    global _numpy_module
    if _numpy_module is None:
        import numpy

        _numpy_module = numpy
    return _numpy_module


def _text(raw: bytes | None) -> str:
    """A borrowed `char *` as a `str`. Null and empty both come back as `""`."""
    return raw.decode("utf-8", "replace") if raw else ""


def _transform_matrix(raw: Iterable[float]) -> NDArray[numpy.float64]:
    """16 ABI doubles (column-major, as `Node.raw_transform` lays them out) as a 4x4
    float64 numpy array, transposed into numpy's row-major convention: `M[:3, :3]` is the
    rotation and scale block and `M[:3, 3]` is the offset. Shared by every `raw_transform`
    that has a `transform` beside it (`Node`, `Placement`, `Pose`), so the two never drift
    apart."""
    numpy = _numpy()
    return numpy.array(raw, numpy.float64).reshape(4, 4).T


def _last_error() -> str:
    return _text(_lib().cadaclysm_last_error())


def _colour_text(text: str) -> tuple[float, float, float] | None:
    """(r, g, b) in 0..1 from colour text -- "#rgb", "#rrggbb" or a CSS colour name --
    read by the library's own parser, so every wrapper takes the same forms; None if
    the library refused it."""
    out = (c_double * 3)()
    if _lib().cadaclysm_parse_colour(text.encode("utf-8"), out):
        return tuple(out)
    return None


def _packed(colour: Colour) -> int:
    """A colour as the ABI's packed `0xRRGGBB`: "#rgb", "#rrggbb", a CSS colour name or
    an `(r, g, b)` triple in 0..255."""
    if isinstance(colour, str):
        rgb = _colour_text(colour)
        if rgb is None:
            raise ValueError(f'colour {colour!r}: a colour is "#rgb", "#rrggbb", a CSS colour name or (r, g, b) in 0..255')
        r, g, b = (round(c * 255) for c in rgb)
    else:
        r, g, b = colour
    return (int(r) << 16) | (int(g) << 8) | int(b)


def _svg_options(default_up: str, *, view: str = "iso", az: float | None = None, el: float | None = None,
                 up: str | None = None, fov: float = 0.0, size: tuple[float, float] = (1000, 1000),
                 margin: float = 0.05, tolerance: float = 0.1, stroke: Colour = "#000000", width: float = 1.0,
                 background: Colour | None = None, edges: bool = True, curves: bool = False,
                 isocurves: bool = False, polylines: bool = False, silhouettes: bool = True) -> _SvgOptions:
    """`Scene.svg`/`Node.svg`'s keywords, packed into `CadaclysmSvgOptions`: `view`
    through the view's own table (`cadaclysm_view.VIEWS`, the one `show` reads
    too), `az`/`el` over it and `fov` in radians, `up` from the scene's convention unless given, colours
    as `"#rgb"`, `"#rrggbb"`, a CSS colour name or an (r, g, b) triple in 0..255."""
    VIEWS = _viewer().VIEWS   # the one table both show() and svg() read, found the way show() finds it

    if view not in VIEWS:
        raise ValueError(f"view {view!r}: one of {', '.join(VIEWS)}")
    base_az, base_el = VIEWS[view]
    o = _SvgOptions()
    _lib().cadaclysm_svg_options_init(ctypes.byref(o))
    o.up = 1 if (up or default_up).lower() == "y" else 0
    o.azimuth = float(base_az if az is None else az)
    o.elevation = float(base_el if el is None else el)
    o.fov = float(fov)
    o.width, o.height = float(size[0]), float(size[1])
    o.margin, o.tolerance, o.stroke_width = float(margin), float(tolerance), float(width)
    o.stroke = _packed(stroke)
    o.background = NONE if background is None else _packed(background)
    # `silhouettes` (16) is a line set in its own right: alone it draws an
    # outline-only page. ON by default, matching `cadaclysm_svg_options_init`,
    # because `edges=` alone cannot draw every body -- a sphere's and a torus's
    # only curves are the seams where their one face meets itself, which are not
    # edges of the body and are never drawn, so those two came back as a blank
    # page. `silhouettes=False` gives the old lines-only drawing.
    o.flags = ((1 if edges else 0) | (2 if curves else 0) | (4 if isocurves else 0)
               | (8 if polylines else 0) | (16 if silhouettes else 0))
    return o


def version() -> str:
    """The version of the library actually loaded, which is the one worth reporting."""
    return _text(_lib().cadaclysm_version())


def license(text_or_path: str | os.PathLike[str]) -> None:
    """Load a license: the certificate text, or the path of a file holding it.

    Without this the library looks in ``CADACLYSM_LICENSE``, then for
    ``cadaclysm.lic`` beside the running executable and in the working
    directory. Raises with the library's reason when the text does not verify;
    the previous license, if any, stays in use.
    """
    text = os.fspath(text_or_path) if not isinstance(text_or_path, str) else text_or_path
    if not _lib().cadaclysm_license_set(text.encode("utf-8")):
        raise CadaclysmError(_last_error() or "license refused")


def license_info() -> str:
    """One line about the license the library is running under.

    Never null: the license line, e.g. ``"customer=Acme Ltd
    expiry=2027-09-15 scope=server"``, or, without one,
    ``"unlicensed"`` (``"unlicensed -- <reason>"`` when a license was found
    but did not verify).
    """
    return _text(_lib().cadaclysm_license_info())


def license_notice_count() -> int:
    """How many unlicensed notices this library has printed to stderr in this
    process. An application without a stderr to watch (a GUI, a game) can
    show its own banner by polling this instead."""
    return int(_lib().cadaclysm_license_notice_count())


def build_date() -> str:
    """When the loaded library was built, ``YYYY-MM-DD``; a paid license covers every build dated on or before its expiry."""
    return _text(_lib().cadaclysm_build_date())


def mesh_formats() -> "list[tuple[str, str, str]]":
    """Every format `Node.save_mesh` writes, as `(name, extension, label)`.

    Ask rather than hard-code: a format added to the library turns up in a menu
    built from this without the client being touched, which is the whole reason
    the ABI enumerates them. The extension is carried because it is not
    derivable -- `stl-ascii` writes a `.stl` -- and the label is what to show
    in that menu: `STL (binary)`, `Gmsh`.
    """
    library = _lib()
    return [
        (_text(library.cadaclysm_mesh_format(i)),
         _text(library.cadaclysm_mesh_format_extension(i)),
         _text(library.cadaclysm_mesh_format_label(i)))
        for i in range(library.cadaclysm_mesh_format_count())
    ]


def lod_levels() -> int:
    """How many coarser levels `Node.mesh_lod` offers above the mesh itself (level 0)."""
    return _lib().cadaclysm_lod_levels()


def formats() -> "list[tuple[str, list[str]]]":
    """Every format this build reads, as `(name, extensions)`: `("IGES", ["iges", "igs"])`.

    What an open dialog's filter is built from, the same way `mesh_formats` feeds
    a save menu. The ABI hands the extensions over semicolon-separated, the way
    dialogs want them; here they are split.
    """
    library = _lib()
    return [
        (_text(library.cadaclysm_format_name(i)),
         [e for e in _text(library.cadaclysm_format_extensions(i)).split(";") if e])
        for i in range(library.cadaclysm_format_count())
    ]


def pick_file() -> "Path | None":
    """Ask the user for a file to open, through the library's own dialog.

    `None` if they cancelled — or if no dialog was available, which on Linux
    means neither an XDG portal nor `zenity`. The ABI cannot tell those two
    apart and neither can this, so a caller treats both as "no file", which is
    the right answer either way.

    The filters come from what this build can read, so a reader added to the
    library turns up in the dialog without anything here being touched. That is
    the same reason `mesh_formats` exists.

    Blocks until the user acts. On macOS it must be called from the main thread.
    """
    raw = _lib().cadaclysm_pick_file(None)
    if not raw:
        return None
    # Borrowed, and only until the next picker call on this thread — so it is
    # copied into a `Path` here rather than held.
    return Path(_text(raw))


def pick_save(suggested_name: str | None = None) -> Path | None:
    """Ask the user where to save, through the library's own dialog.

    `suggested_name` prefills the file name. `None` if they cancelled or no
    dialog was available, as `pick_file`. Blocks until the user acts; on macOS
    it must be called from the main thread.
    """
    raw = _lib().cadaclysm_pick_save(None, None if suggested_name is None else str(suggested_name).encode())
    if not raw:
        return None
    return Path(_text(raw))


# ---- borrowed memory, seen as numpy ---------------------------------------


class _Borrowed:
    """One block of borrowed memory, exposed through the array interface.

    Two properties come out of building views this way rather than with
    `numpy.ctypeslib.as_array`, and both are load-bearing:

    * `data` carries the read-only flag, so `numpy` marks the array
      unwriteable and a stray assignment raises instead of scribbling on the
      document's own vertex buffer.
    * The array `numpy` builds holds this object as its `.base`, and this
      object holds the owner — so no view can outlive what it borrows from by
      having merely dropped the last reference to it. An explicit release still
      invalidates every view, which is the documented sharp edge.

    **The owner is whatever the memory belongs to, not always the `Scene`.** A
    mesh, a polyline set and a collision hull borrow from the open document, so
    the owner is the scene and `Scene.close()` is what invalidates them; a
    `FemMesh`'s arrays borrow from that handle, so the owner is the `FemMesh`
    and its own `free()` is. Passing the scene for a FEM array would let the
    handle die under a live view.
    """

    __slots__ = ("_owner", "__array_interface__")

    def __init__(self, owner: object, pointer: Any, shape: tuple[int, ...], typestr: str):
        self._owner = owner
        self.__array_interface__ = {
            "version": 3,
            "data": (ctypes.cast(pointer, c_void_p).value, True),
            "shape": shape,
            "typestr": typestr,
        }


def _view(owner: object, pointer: Any, shape: tuple[int, ...], dtype: str) -> NDArray[Any] | None:
    """A read-only numpy view of `shape` over memory borrowed from `owner`
    (a `Scene`, or a `FemMesh`), or None if null."""
    if not pointer:
        return None
    numpy = _numpy()
    return numpy.asarray(_Borrowed(owner, pointer, shape, numpy.dtype(dtype).str))


# ---- the values the ABI hands over ----------------------------------------


class Tolerances(NamedTuple):
    """What a file declares about its own precision (`Scene.tolerances`): `absolute`, a length
    in the file's own unit, and `angular`, in radians -- each None where the file said nothing."""

    absolute: float | None
    angular: float | None


class Bounds:
    """An axis-aligned box, or all zeros where there was nothing to bound."""

    __slots__ = ("min", "max")

    #: The low corner, `(x, y, z)`.
    min: tuple[float, float, float]
    #: The high corner, `(x, y, z)`.
    max: tuple[float, float, float]

    def __init__(self, low: Iterable[float], high: Iterable[float]):
        self.min = cast("tuple[float, float, float]", tuple(float(v) for v in low))
        self.max = cast("tuple[float, float, float]", tuple(float(v) for v in high))

    @property
    def is_empty(self) -> bool:
        """Whether this is the all-zero box the ABI uses for "nothing here"."""
        return not any(self.min) and not any(self.max)

    @property
    def size(self) -> tuple[float, float, float]:
        """`max - min` on each axis."""
        return cast("tuple[float, float, float]", tuple(b - a for a, b in zip(self.min, self.max)))

    @property
    def centre(self) -> tuple[float, float, float]:
        """The box's middle point."""
        return cast("tuple[float, float, float]", tuple((a + b) / 2.0 for a, b in zip(self.min, self.max)))

    def __iter__(self) -> Iterator[tuple[float, float, float]]:
        """Unpacks as `low, high`, so `low, high = node.bounds` works."""
        return iter((self.min, self.max))

    def __repr__(self) -> str:
        return f"Bounds(min={self.min}, max={self.max})"


def _decimal_text(value: float) -> str:
    """A float written out the way cadaclysm's own Rust `Display` writes it.

    Rust's `Display for f64` never switches to exponent notation, and prints
    the shortest decimal that round-trips. Python's `repr` gives the same
    digits but does switch — `1e16` and `1e-05` — so the digits are taken from
    `repr` and spelled out through `Decimal`, which for a finite value is
    exactly what the Go client's `strconv.FormatFloat(v, 'f', -1, 64)` does.
    Without this a thickness of 1e-05 metres prints in a form no other client
    shows. The infinities are where Go and Rust part company; this follows
    Rust.
    """
    if value != value or value in (float("inf"), float("-inf")):
        # Decimal("inf") formats as "Infinity"; Rust prints "inf" and "NaN".
        return "NaN" if value != value else ("inf" if value > 0 else "-inf")
    return format(decimal.Decimal(repr(value)).normalize(), "f")


class Attribute:
    """One thing the file said about a node.

    `value` is already the Python type the kind names: `str` for TEXT, LIST and
    REFERENCE, `int` for INTEGER, `float` for REAL, `bool` for BOOLEAN, and
    `None` for NONE. `kind` says which, for a caller that wants to tell a
    reference from prose or total the numbers rather than print them.
    """

    __slots__ = ("name", "kind", "value")

    name: str
    kind: ValueKind
    value: str | int | float | bool | None

    def __init__(self, name: str, kind: ValueKind, value: str | int | float | bool | None):
        self.name = name
        self.kind = kind
        self.value = value

    @property
    def text(self) -> str:
        """The value rendered for display, as cadaclysm's own Rust `Display` does.

        Agrees exactly with what the Go, C# and Java clients print for every
        finite value. The one divergence is the infinities: this prints `inf`
        and `-inf`, which is what Rust writes, where Go's `FormatFloat` writes
        `+Inf` and `-Inf`. Rust is the library's own rendering, so it wins.
        """
        if self.value is None:
            return ""
        if self.kind is ValueKind.REAL:
            return _decimal_text(cast(float, self.value))
        if self.kind is ValueKind.BOOLEAN:
            # Go's "%t" and C#'s bool.ToString() lowercased: "true"/"false",
            # not Python's "True"/"False".
            return "true" if self.value else "false"
        return str(self.value)

    def __repr__(self) -> str:
        return f"Attribute(name={self.name!r}, kind={self.kind.name}, value={self.value!r})"


def _attribute(raw) -> "Attribute | None":
    """A `CadaclysmAttribute` as an `Attribute`, or None for one past the end.

    **The kind picks exactly one field to read.** The others are zero, so
    reading the wrong one is silent: a text attribute read as `integer` gives
    0 for every node in the file and looks like data.
    """
    # Null specifically, as the Go client's `a.name == nil` tests. The header
    # promises only "an all-zero one past the end", so an attribute the file
    # genuinely named `""` is a real attribute and is kept — `not raw.name`
    # would have thrown it away with the terminator.
    if raw.name is None:
        return None
    kind = ValueKind(raw.kind) if raw.kind in _KINDS else ValueKind.NONE
    if kind in (ValueKind.TEXT, ValueKind.LIST, ValueKind.REFERENCE):
        value = _text(raw.text)
    elif kind is ValueKind.INTEGER:
        value = int(raw.integer)
    elif kind is ValueKind.REAL:
        value = float(raw.real)
    elif kind is ValueKind.BOOLEAN:
        value = bool(raw.boolean)
    else:
        value = None
    return Attribute(_text(raw.name), kind, value)


_KINDS = frozenset(int(k) for k in ValueKind)


class Mesh:
    """A node's triangles, in the node's own frame.

    `positions` and `normals` are `(vertex_count, 3)` float32, `uvs` is
    `(vertex_count, 2)` float32 and `indices` is `(index_count,)` uint32, three
    to a triangle. All four are read-only views into the scene — see the module
    docstring — and `normals` is None for a mesh that carries none. From
    `Node.mesh64`, `positions`, `normals` and `uvs` are float64 instead — the
    document's own mesh, unnarrowed — while `colors` stays float32 either way.

    `uvs` is None for a node whose reader produced none — which is most of
    them unless the scene was opened with `UV_WORLD`; see that constant for the
    one case that does not need it. One unit of `u` or `v` is one world unit,
    so faces do not share an origin and their charts overlap: a tiling
    material, not a lightmap.
    """

    __slots__ = ("positions", "normals", "uvs", "colors", "indices",
                 "vertex_count", "index_count")

    #: `(vertex_count, 3)`, float32 (float64 from `Node.mesh64`); None for an empty mesh.
    positions: NDArray[Any] | None
    #: `(vertex_count, 3)` like `positions`, or None for a mesh that carries none.
    normals: NDArray[Any] | None
    #: `(vertex_count, 2)` like `positions`, or None (see `UV_WORLD`).
    uvs: NDArray[Any] | None
    colors: NDArray[numpy.float32] | None
    #: `(index_count,)` uint32, three a triangle.
    indices: NDArray[numpy.uint32] | None
    vertex_count: int
    index_count: int

    def __init__(self, positions: NDArray[Any] | None, normals: NDArray[Any] | None,
                 uvs: NDArray[Any] | None, colors: NDArray[numpy.float32] | None,
                 indices: NDArray[numpy.uint32] | None, vertex_count: int, index_count: int):
        self.positions = positions
        self.normals = normals
        self.uvs = uvs
        #: `(vertex_count, 4)` float32 RGBA, or None -- which is the common
        #: case. Only a body the file painted in more than one colour, opened
        #: with `colors=True`, carries them; otherwise the node's own colour
        #: says everything there is to say.
        self.colors = colors
        self.indices = indices
        self.vertex_count = vertex_count
        self.index_count = index_count

    @property
    def triangle_count(self) -> int:
        return self.index_count // 3

    def __bool__(self) -> bool:
        """False for a node with no triangles, so `if node.mesh:` reads right.

        A node drawn as a *curve* answers `can_mesh` and has an empty mesh,
        having no surface to triangulate.
        """
        return self.index_count > 0 and self.positions is not None

    def copy(self) -> "Mesh":
        """The same triangles in memory of our own, safe to outlive the scene.

        Expensive on purpose to be visible: this is where the gigabytes go on a
        large assembly, and it should be a line a reader can point at.
        """
        return Mesh(
            None if self.positions is None else self.positions.copy(),
            None if self.normals is None else self.normals.copy(),
            None if self.uvs is None else self.uvs.copy(),
            None if self.colors is None else self.colors.copy(),
            None if self.indices is None else self.indices.copy(),
            self.vertex_count,
            self.index_count,
        )

    def __repr__(self) -> str:
        return f"Mesh(vertices={self.vertex_count}, triangles={self.triangle_count})"


def _lent_array(name: str) -> Any:   # a `property`, typed as the `Mesh` field it stands in for
    slot = Mesh.__dict__[name]

    def read(self):
        self._check()
        return slot.__get__(self, Mesh)

    return property(read, doc=f"`Mesh.{name}`, refused once the scene has forgotten its meshes.")


class _LentMesh(Mesh):
    """`Node.mesh64`'s `Mesh`: views over the document's own mesh, which
    `Scene.forget_meshes()` frees, so every array read checks the scene's forget
    count against the one this was made under (and that the scene is still open)
    and raises a stale view rather than reading freed memory. `copy()` reads
    through the same check, and what it returns is a plain `Mesh` of our own."""

    __slots__ = ("_scene", "_forgets")

    positions = _lent_array("positions")
    normals = _lent_array("normals")
    uvs = _lent_array("uvs")
    colors = _lent_array("colors")
    indices = _lent_array("indices")

    def __init__(self, scene, forgets, mesh):
        for name in ("positions", "normals", "uvs", "colors", "indices",
                     "vertex_count", "index_count"):
            Mesh.__dict__[name].__set__(self, getattr(mesh, name))
        self._scene = scene
        self._forgets = forgets

    def _check(self):
        self._scene._handle  # a closed scene raises, as every call does
        if self._scene._forgets != self._forgets:
            raise CadaclysmError(
                "mesh64: stale view: the scene has forgotten its meshes since, freeing "
                "the document's own mesh this lends (ask the node again)")


class Polylines:
    """A node's feature edges or free curves, already flattened to points.

    `positions` is `(vertex_count, 3)` float32 with the runs end to end, and
    `counts` is `(polyline_count,)` uint32 saying **how many points each run
    has** -- not where it ends, so twelve two-point edges read `2, 2, 2, ...`:

        start = 0
        for length in counts:
            run = positions[start:start + length]
            start += length

    Both are read-only views into the scene.
    """

    __slots__ = ("positions", "counts", "polyline_count", "vertex_count")

    #: `(vertex_count, 3)` float32, the runs end to end; None when there are none.
    positions: NDArray[numpy.float32] | None
    #: `(polyline_count,)` uint32: how many points each run has.
    counts: NDArray[numpy.uint32] | None
    polyline_count: int
    vertex_count: int

    def __init__(self, positions: NDArray[numpy.float32] | None, counts: NDArray[numpy.uint32] | None,
                 polyline_count: int, vertex_count: int):
        self.positions = positions
        self.counts = counts
        self.polyline_count = polyline_count
        self.vertex_count = vertex_count

    def __bool__(self) -> bool:
        return self.polyline_count > 0 and self.positions is not None

    def segment_indices(self) -> NDArray[numpy.int64]:
        """Indices into `positions` making line-segment endpoint pairs.

        `GL_LINES` and every other pair-taking API want two endpoints per
        segment, while the ABI hands over runs: a polyline of n points is n - 1
        segments, so each interior point is named twice. Handing back indices
        rather than points lets a caller transform the `vertex_count` positions
        once and expand afterwards, instead of transforming the roughly twice
        as many expanded endpoints.

        Vectorised, because a real assembly has millions of these: `ufi.stp`
        alone carries 4.7M segments, and a Python loop over them costs more
        than reading the 224 MB file did.
        """
        numpy = _numpy()
        empty = numpy.empty(0, numpy.int64)
        if not self:
            return empty
        counts = cast("NDArray[numpy.uint32]", self.counts)   # set whenever `self` is true
        # Where each run starts, and which runs are long enough to have a
        # segment at all: a one-point run is a point, not a line.
        starts = numpy.concatenate(([0], numpy.cumsum(counts[:-1], dtype=numpy.int64)))
        keep = counts >= 2
        if not keep.any():
            return empty
        lengths = counts[keep].astype(numpy.int64) - 1
        # Within each kept run emit 0,1 1,2 2,3 ...: `first` repeats the run's
        # start once per segment and `step` counts 0..n-2 within the run,
        # built for the whole set at once rather than per polyline.
        first = numpy.repeat(starts[keep], lengths)
        step = numpy.arange(len(first)) - numpy.repeat(
            numpy.concatenate(([0], numpy.cumsum(lengths[:-1]))), lengths
        )
        a = first + step
        pairs = numpy.empty(len(a) * 2, numpy.int64)
        pairs[0::2], pairs[1::2] = a, a + 1
        return pairs

    def segments(self) -> NDArray[numpy.float32]:
        """The endpoint pairs themselves, `(2 * segment_count, 3)` in the node's own frame."""
        return self.positions[self.segment_indices()]  # type: ignore[index]  # None only when empty

    def __repr__(self) -> str:
        return f"Polylines(polylines={self.polyline_count}, vertices={self.vertex_count})"


class Beziers:
    """A node's edges, free curves or isocurves as cubic Bézier curves, exact where
    the file's curves were.

    `points` is `(count, 4, 3)` float32 -- four control points a curve -- and
    `weights` is `(count, 4)` float32, all ones for a polynomial curve; a rational
    one (a circle's arc) carries the weights that make it exact. Read-only views
    into the scene, like `Polylines`; `copy()` makes arrays of your own. From
    `Node.edge_beziers64` and its `curve_beziers64`/`isocurve_beziers64` twins,
    both arrays are float64 instead.
    """

    __slots__ = ("points", "weights", "count")

    #: `(count, 4, 3)` float32 (float64 from the `...64` twins); None when there are none.
    points: NDArray[Any] | None
    #: `(count, 4)`, the same dtype as `points`.
    weights: NDArray[Any] | None
    count: int

    def __init__(self, points: NDArray[Any] | None, weights: NDArray[Any] | None, count: int):
        self.points = points
        self.weights = weights
        self.count = count

    def __bool__(self) -> bool:
        return self.count > 0 and self.points is not None

    def copy(self) -> "Beziers":
        return Beziers(
            None if self.points is None else self.points.copy(),
            None if self.weights is None else self.weights.copy(),
            self.count,
        )

    def __repr__(self) -> str:
        return f"Beziers(count={self.count})"


class Collision:
    """What a node turned out to be for a physics engine: a box, sphere, capsule or
    cylinder where one fits within `error`, else a convex hull. `frame` (16 numbers,
    column-major) and `half_extent` are always the true oriented box; `radius`,
    `height` and `axis` mean what the shape needs. Plain data, copied out."""

    __slots__ = ("shape", "confidence", "axis", "frame", "half_extent", "radius", "height",
                 "error", "hull_vertex_count", "hull_index_count")
    _NAMES = ("none", "box", "sphere", "capsule", "cylinder", "hull")

    #: 0 none, 1 box, 2 sphere, 3 capsule, 4 cylinder, 5 hull; `shape_name` names it.
    shape: int
    confidence: int
    axis: int
    #: The oriented box's frame: 16 numbers, column-major.
    frame: tuple[float, ...]
    half_extent: tuple[float, float, float]
    radius: float
    height: float
    error: float
    hull_vertex_count: int
    hull_index_count: int

    def __init__(self, raw: _Collision):
        self.shape = raw.shape
        self.confidence = raw.confidence
        self.axis = raw.axis
        self.frame = tuple(raw.frame)
        self.half_extent = tuple(raw.half_extent)
        self.radius = raw.radius
        self.height = raw.height
        self.error = raw.error
        self.hull_vertex_count = raw.hull_vertex_count
        self.hull_index_count = raw.hull_index_count

    @property
    def shape_name(self) -> str:
        """`none`, `box`, `sphere`, `capsule`, `cylinder` or `hull`."""
        return self._NAMES[self.shape] if self.shape < len(self._NAMES) else str(self.shape)

    def __repr__(self) -> str:
        return f"Collision({self.shape_name}, error={self.error})"


class Material:
    """A part's PBR metallic-roughness material, as glTF 2.0 defines one (`Node.material`).
    Plain data, copied out.

    `base_color` is the base colour factor, RGBA in **linear** light (glTF's own space; the
    node's `colour` is the same factor in display space). `base_color_image` is the
    `Scene.image` index the base colour texture reads, or None for an untextured material (and
    for a texture whose image the library does not read, such as WebP). The texture reads
    texture coordinates set `base_color_uv_set` (0 the mesh's `uvs`) through
    `KHR_texture_transform`: `uv_offset`, `uv_rotation` (radians) and `uv_scale`.
    `alpha_mode` is `"opaque"`, `"mask"` (cut below `alpha_cutoff`) or `"blend"`; `wrap_u` and
    `wrap_v` `"repeat"`, `"mirrored_repeat"` or `"clamp_to_edge"`; `mag_filter` and
    `min_filter` `"linear"` or `"nearest"`."""

    __slots__ = ("name", "base_color", "metallic", "roughness", "alpha_mode", "alpha_cutoff",
                 "double_sided", "base_color_image", "base_color_uv_set", "uv_offset",
                 "uv_rotation", "uv_scale", "wrap_u", "wrap_v", "mag_filter", "min_filter")
    _ALPHA = ("opaque", "mask", "blend")
    _WRAP = ("repeat", "mirrored_repeat", "clamp_to_edge")
    _FILTER = ("linear", "nearest")

    name: str
    base_color: tuple[float, float, float, float]
    metallic: float
    roughness: float
    alpha_mode: str
    alpha_cutoff: float
    double_sided: bool
    base_color_image: int | None
    base_color_uv_set: int
    uv_offset: tuple[float, float]
    uv_rotation: float
    uv_scale: tuple[float, float]
    wrap_u: str
    wrap_v: str
    mag_filter: str
    min_filter: str

    def __init__(self, raw: _Material):
        def named(table: tuple[str, ...], value: int) -> str:
            return table[value] if value < len(table) else str(value)

        self.name = _text(raw.name)
        self.base_color = cast("tuple[float, float, float, float]", tuple(float(v) for v in raw.base_color))
        self.metallic = float(raw.metallic)
        self.roughness = float(raw.roughness)
        self.alpha_mode = named(self._ALPHA, raw.alpha_mode)
        self.alpha_cutoff = float(raw.alpha_cutoff)
        self.double_sided = bool(raw.double_sided)
        self.base_color_image = None if raw.base_color_image == 0xFFFFFFFF else int(raw.base_color_image)
        self.base_color_uv_set = int(raw.base_color_uv_set)
        self.uv_offset = (float(raw.uv_offset[0]), float(raw.uv_offset[1]))
        self.uv_rotation = float(raw.uv_rotation)
        self.uv_scale = (float(raw.uv_scale[0]), float(raw.uv_scale[1]))
        self.wrap_u = named(self._WRAP, raw.wrap_u)
        self.wrap_v = named(self._WRAP, raw.wrap_v)
        self.mag_filter = named(self._FILTER, raw.mag_filter)
        self.min_filter = named(self._FILTER, raw.min_filter)

    def __repr__(self) -> str:
        return f"Material({self.name!r}, base_color={self.base_color}, image={self.base_color_image}, alpha={self.alpha_mode})"


class Image:
    """An image a material names (`Scene.image`), **encoded** as the file held it: `data` the
    PNG, JPEG, WebP or KTX2 bytes (copied out), `mime` `"image/png"`, `"image/jpeg"`, `"image/webp"` or `"image/ktx2"` (for an image the
    library does not read, what the file declared), `name` its name in the file."""

    __slots__ = ("data", "mime", "name")

    data: bytes
    mime: str
    name: str

    def __init__(self, raw: _Image):
        self.data = ctypes.string_at(raw.bytes, raw.size) if raw.bytes and raw.size else b""
        self.mime = _text(raw.mime)
        self.name = _text(raw.name)

    def __repr__(self) -> str:
        return f"Image({self.name!r}, {self.mime}, {len(self.data)} bytes)"


class CollisionHull:
    """A node's convex hull for a physics engine: `positions` `(vertex_count, 3)`
    float32 and `indices` `(index_count,)` uint32, three a triangle. Views into the
    scene, like `Mesh`."""

    __slots__ = ("positions", "indices", "vertex_count", "index_count")

    #: `(vertex_count, 3)` float32; None for a node that draws nothing.
    positions: NDArray[numpy.float32] | None
    #: `(index_count,)` uint32, three a triangle.
    indices: NDArray[numpy.uint32] | None
    vertex_count: int
    index_count: int

    def __init__(self, positions: NDArray[numpy.float32] | None, indices: NDArray[numpy.uint32] | None,
                 vertex_count: int, index_count: int):
        self.positions = positions
        self.indices = indices
        self.vertex_count = vertex_count
        self.index_count = index_count

    def __bool__(self) -> bool:
        return self.vertex_count > 0 and self.positions is not None

    def __repr__(self) -> str:
        return f"CollisionHull(vertices={self.vertex_count}, triangles={self.index_count // 3})"


# ---- placements -----------------------------------------------------------




class Face:
    """One trimmed face: the surface itself, plus the loops that cut it.

    `kind` is 0 plane, 1 cylinder, 2 cone, 3 sphere, 4 torus, 5 revolution, 6 extrusion,
    7 NURBS, 8 sum. `origin`, `ax`, `ay`, `az` are the frame; `scalars` is kind-dependent;
    `domain` is `(u_min, v_min, u_max, v_max)`. `loops` is a list of `(N, 2)` arrays of
    `(u, v)`, each closing implicitly, and `profile` and `nurbs` carry what a swept or
    NURBS surface needs. See `CadaclysmFace` in the header for the whole story.
    """

    __slots__ = ("kind", "reversed", "transposed", "origin", "ax", "ay", "az",
                 "domain", "scalars", "loops", "profile", "profile2", "nurbs")

    #: 0 plane, 1 cylinder, 2 cone, 3 sphere, 4 torus, 5 revolution, 6 extrusion, 7 NURBS, 8 sum.
    kind: int
    reversed: bool
    transposed: bool
    #: The frame's origin, `(3,)` float64.
    origin: NDArray[numpy.float64]
    ax: NDArray[numpy.float64]
    ay: NDArray[numpy.float64]
    az: NDArray[numpy.float64]
    #: `(u_min, v_min, u_max, v_max)`, `(4,)` float64.
    domain: NDArray[numpy.float64]
    #: Kind-dependent, `(4,)` float64.
    scalars: NDArray[numpy.float64]
    #: One `(N, 2)` float32 array of `(u, v)` a loop, each closing implicitly.
    loops: list[NDArray[numpy.float32]]
    #: `(N, 4)` float32 samples a swept surface needs.
    profile: NDArray[numpy.float32]
    profile2: NDArray[numpy.float32]
    #: The flat float32 record a NURBS surface needs.
    nurbs: NDArray[numpy.float32]

    def __init__(self, **fields: Any):
        for name, value in fields.items():
            setattr(self, name, value)

    def __repr__(self) -> str:
        names = ("plane", "cylinder", "cone", "sphere", "torus", "revolution",
                 "extrusion", "nurbs", "sum")
        kind = names[self.kind] if self.kind < len(names) else self.kind
        return f"Face({kind}, {len(self.loops)} loops)"


class Surfaces:
    """A part's faces as surfaces and trims, and the arrays they share.

    Iterate it for `Face` objects. Everything here is **in the file's own frame**, unlike
    every other product this module hands back -- see `Scene.surface_matrix`.
    """

    __slots__ = ("faces",)

    faces: list[Face]

    def __init__(self, faces: list[Face]):
        self.faces = faces

    def __bool__(self) -> bool:
        return bool(self.faces)

    def __len__(self) -> int:
        return len(self.faces)

    def __iter__(self) -> Iterator[Face]:
        return iter(self.faces)

    def __repr__(self) -> str:
        return f"Surfaces({len(self.faces)} faces)"


class Placement:
    """One drawing of one node's geometry, at one place.

    **A node is not a drawing, and the difference is a bug this library shipped.**
    Most nodes are structure and draw nothing; a node that places a block draws
    everything inside that block; and a block's members draw once per placement of
    it rather than once on their own account. A viewer that walks nodes and asks
    each for a mesh draws a Rhino block's contents once, at the definition's own
    frame, and every placement of it not at all -- which is what `instances.3dm`
    looked like here: one tube where the file has six.

    So iterate `scene.placements` to draw, and nodes to build a tree. A handle
    rather than a snapshot, like `Node`, so nothing here goes stale.
    """

    __slots__ = ("scene", "index")

    scene: Scene
    index: int

    def __init__(self, scene: "Scene", index: int):
        self.scene = scene
        self.index = index

    @property
    def geometry(self) -> "Node":
        """The node whose mesh, edges and curves this draws.

        Two drawings of one shape name the same node and so hand back the same
        arrays -- which is what lets a caller upload it once and draw it twice.
        """
        return Node(self.scene,
                    _lib().cadaclysm_placement_geometry(self.scene._handle, self.index))

    @property
    def select(self) -> "Node":
        """What a click on this drawing should select.

        The placement rather than the shape it draws: the shape is somewhere else
        and is shared with every sibling copy, so selecting it would light them
        all up.
        """
        return Node(self.scene,
                    _lib().cadaclysm_placement_select(self.scene._handle, self.index))

    @property
    def transform(self) -> NDArray[numpy.float64]:
        """Where to draw it, as a 4x4 float64 numpy array.

        Already composed through every frame between the document's root and this
        drawing, so nothing is multiplied here. Transposed into numpy's row-major
        convention for the reason `Node.transform` gives, and `raw_transform`
        keeps the ABI's own order.
        """
        return _transform_matrix(self.raw_transform)

    @property
    def raw_transform(self) -> tuple[float, ...]:
        """The same matrix in the ABI's own column-major order, as 16 floats."""
        out = (c_double * 16)()
        _lib().cadaclysm_placement_transform(self.scene._handle, self.index, out)
        return tuple(out)

    def __repr__(self) -> str:
        return f"Placement(index={self.index}, geometry={self.geometry.index})"


class Link:
    """A rigid body of the file's mechanism: the nodes that move together when a joint
    moves it. From `Scene.links`; borrows from the scene like `Node`."""

    __slots__ = ("scene", "index")

    scene: Scene
    index: int

    def __init__(self, scene: "Scene", index: int):
        self.scene = scene
        self.index = index

    def __eq__(self, other: object) -> bool:
        return (
            isinstance(other, Link)
            and other.index == self.index
            and other.scene is self.scene
        )

    def __hash__(self) -> int:
        return hash((id(self.scene), self.index))

    def __repr__(self) -> str:
        return f"<Link {self.index} {self.name}>"

    @property
    def name(self) -> str:
        """The link's name as the file gives it."""
        return _text(_lib().cadaclysm_link_name(self.scene._handle, self.index))

    @property
    def nodes(self) -> "list[Node]":
        """The topmost node of each subtree this link moves, in node order: moving these
        moves everything under them."""
        library, handle = _lib(), self.scene._handle
        return [
            Node(self.scene, library.cadaclysm_link_node(handle, self.index, i))
            for i in range(library.cadaclysm_link_node_count(handle, self.index))
        ]


_PAIR_KIND_NAMES = (
    "revolute",
    "prismatic",
    "cylindrical",
    "spherical",
    "spherical_with_pin",
    "planar",
    "universal",
    "homokinetic",
    "screw",
    "fully_constrained",
    "unconstrained",
    "low_order",
    "other",
)


class Freedom:
    """One degree of freedom of a `Pair`: which motion, about or along which contact-
    frame axis, and its optional range. From `Pair.freedoms`."""

    __slots__ = ("motion", "axis", "lower", "upper")

    #: `"rotation"` or `"translation"`.
    motion: str
    #: `"x"`, `"y"` or `"z"`, of the pair's contact frame.
    axis: str
    #: The range's ends, None where the file gives none.
    lower: float | None
    upper: float | None

    _MOTIONS = ("rotation", "translation")
    _AXES = ("x", "y", "z")

    def __init__(self, motion: str, axis: str, lower: float | None, upper: float | None):
        self.motion = motion
        self.axis = axis
        self.lower = lower
        self.upper = upper

    def __repr__(self) -> str:
        return f"<Freedom {self.motion} {self.axis} [{self.lower}, {self.upper}]>"


class Pair:
    """A kinematic pair: the kind of relative motion a joint allows between its two
    links. From `Joint.pair`."""

    __slots__ = ("_scene", "_joint", "_kind")

    def __init__(self, scene: "Scene", joint: int, kind: int):
        self._scene = scene
        self._joint = joint
        self._kind = kind

    def __repr__(self) -> str:
        return f"<Pair {self.kind}>"

    @property
    def kind(self) -> str:
        """One of the thirteen pair kinds: `"revolute"`, `"prismatic"`,
        `"cylindrical"`, `"spherical"`, `"spherical_with_pin"`, `"planar"`,
        `"universal"`, `"homokinetic"`, `"screw"`, `"fully_constrained"`,
        `"unconstrained"`, `"low_order"`, `"other"`."""
        return _PAIR_KIND_NAMES[self._kind]

    @property
    def type_name(self) -> str | None:
        """For `"other"`: the pair's entity type name (`"GEAR_PAIR"`). None otherwise."""
        raw = _lib().cadaclysm_joint_pair_type(self._scene._handle, self._joint)
        return raw.decode("utf-8", "replace") if raw is not None else None

    @property
    def kind_name(self) -> str:
        """The kind by name, finer than `kind`: the same thirteen names, and `"gear"` and
        `"rack_and_pinion"` for the two coupled pairs `kind` reads as `"other"`."""
        raw = _lib().cadaclysm_joint_pair_kind_name(self._scene._handle, self._joint)
        return raw.decode("utf-8", "replace") if raw is not None else self.kind

    @property
    def parameters(self) -> list[float]:
        """The pair's own numbers, in the order `Assembly.pair_with` takes them:
        `"screw"` `[pitch]`, `"rack_and_pinion"` `[pinion_radius]`, `"gear"`
        `[radius_first, radius_second, ratio, bevel, helical_angle]` (always five, the
        ratio the second link's rotation over the first's); `[]` for every other kind."""
        library, handle = _lib(), self._scene._handle
        count = library.cadaclysm_joint_pair_parameters(handle, self._joint, None, 0)
        out = (c_double * count)()
        library.cadaclysm_joint_pair_parameters(handle, self._joint, out, count)
        return list(out)

    @property
    def pitch(self) -> float | None:
        """For `"screw"`: its pitch, a length per revolution in the scene's units.
        None otherwise."""
        value = _lib().cadaclysm_joint_pair_pitch(self._scene._handle, self._joint)
        return None if math.isnan(value) else value

    def _raw_frames(self) -> tuple[tuple[float, ...], tuple[float, ...]]:
        start, end = (c_double * 16)(), (c_double * 16)()
        _lib().cadaclysm_joint_pair_frames(self._scene._handle, self._joint, start, end)
        return tuple(start), tuple(end)

    @property
    def raw_frame_start(self) -> tuple[float, ...]:
        """`frame_start` in the ABI's own column-major order, as 16 floats -- the same
        layout `Node.raw_transform` uses."""
        return self._raw_frames()[0]

    @property
    def raw_frame_end(self) -> tuple[float, ...]:
        """`frame_end` in the ABI's own column-major order, as 16 floats."""
        return self._raw_frames()[1]

    @property
    def frame_start(self) -> NDArray[numpy.float64]:
        """The pair's contact frame fixed in its joint's `start` link, as a 4x4
        float64 numpy array -- like `Node.transform`."""
        numpy = _numpy()
        return numpy.array(self.raw_frame_start, numpy.float64).reshape(4, 4).T

    @property
    def frame_end(self) -> NDArray[numpy.float64]:
        """The pair's contact frame fixed in its joint's `end` link, as a 4x4 float64
        numpy array."""
        numpy = _numpy()
        return numpy.array(self.raw_frame_end, numpy.float64).reshape(4, 4).T

    @property
    def freedoms(self) -> "list[Freedom]":
        """The pair's degrees of freedom, in the reader's per-kind order. Values on a
        `State` compose in this order."""
        library, handle = _lib(), self._scene._handle
        out = []
        for i in range(library.cadaclysm_joint_freedom_count(handle, self._joint)):
            raw = _Freedom()
            if not library.cadaclysm_joint_freedom(handle, self._joint, i, ctypes.byref(raw)):
                continue
            out.append(Freedom(
                Freedom._MOTIONS[raw.motion],
                Freedom._AXES[raw.axis],
                raw.lower if raw.has_lower else None,
                raw.upper if raw.has_upper else None,
            ))
        return out


class Joint:
    """A connection between two links of the file's mechanism, and, when the file
    names one, the kinematic pair saying how it moves. From `Scene.joints`."""

    __slots__ = ("scene", "index")

    scene: Scene
    index: int

    def __init__(self, scene: "Scene", index: int):
        self.scene = scene
        self.index = index

    def __eq__(self, other: object) -> bool:
        return (
            isinstance(other, Joint)
            and other.index == self.index
            and other.scene is self.scene
        )

    def __hash__(self) -> int:
        return hash((id(self.scene), self.index))

    def __repr__(self) -> str:
        return f"<Joint {self.index} {self.name}>"

    @property
    def name(self) -> str:
        """The joint's name as the file gives it."""
        return _text(_lib().cadaclysm_joint_name(self.scene._handle, self.index))

    @property
    def start(self) -> Link:
        """The link this joint starts at, in the file's order -- not a parent: a
        mechanism may be a network with loops."""
        return Link(self.scene, _lib().cadaclysm_joint_start(self.scene._handle, self.index))

    @property
    def end(self) -> Link:
        """The link this joint ends at."""
        return Link(self.scene, _lib().cadaclysm_joint_end(self.scene._handle, self.index))

    @property
    def pair(self) -> Pair | None:
        """How this joint moves: the kinematic pair naming it, or None when the file
        gives it none."""
        kind = _lib().cadaclysm_joint_pair_kind(self.scene._handle, self.index)
        return None if kind < 0 else Pair(self.scene, self.index, kind)


class State:
    """A named pose of the mechanism: a `MECHANISM_STATE_REPRESENTATION`. From
    `Scene.states`."""

    __slots__ = ("_scene", "index")

    index: int

    def __init__(self, scene: "Scene", index: int):
        self._scene = scene
        self.index = index

    def __eq__(self, other: object) -> bool:
        return (
            isinstance(other, State)
            and other.index == self.index
            and other._scene is self._scene
        )

    def __hash__(self) -> int:
        return hash((id(self._scene), self.index))

    def __repr__(self) -> str:
        return f"<State {self.index} {self.name}>"

    @property
    def name(self) -> str:
        """The state's name as the file gives it."""
        return _text(_lib().cadaclysm_state_name(self._scene._handle, self.index))

    @property
    def values(self) -> "list[tuple[Joint, list[float]]]":
        """One row per joint this state sets, in file order: the joint, then one value
        per freedom of its pair, in the pair's freedom order."""
        library, handle = _lib(), self._scene._handle
        out = []
        for row in range(library.cadaclysm_state_value_count(handle, self.index)):
            joint = c_uint32()
            count = library.cadaclysm_state_value(handle, self.index, row, ctypes.byref(joint), None, 0)
            values = (c_double * count)()
            library.cadaclysm_state_value(handle, self.index, row, ctypes.byref(joint), values, count)
            if joint.value == NONE:
                continue
            out.append((Joint(self._scene, joint.value), list(values)))
        return out


_INTERPOLATIONS = ("undefined", "discontinuous", "synchronous", "linear")


class Segment:
    """One step of a `Sequence`: the `State` it reaches, its parameter `t`, and how the
    motion leaves it for the next -- `interpolation`, one of `"undefined"`,
    `"discontinuous"`, `"synchronous"`, `"linear"`."""

    __slots__ = ("state", "t", "interpolation")

    state: State
    t: float
    interpolation: str

    def __init__(self, state: "State", t: float, interpolation: str):
        self.state = state
        self.t = t
        self.interpolation = interpolation

    def __repr__(self) -> str:
        return f"<Segment {self.state.name} t={self.t} {self.interpolation}>"


class Sequence:
    """A motion the file records: an `INTERPOLATED_CONFIGURATION_SEQUENCE`, its states
    at increasing parameter values. From `Scene.sequences`.

    `pose(t)` poses it at parameter `t`, in the file's own parameter: a segment is a
    keyframe of its state, a `"discontinuous"` segment holds until the next and every
    other kind moves linearly, an open sequence holds its ends and a `closed` one wraps
    (its closing span, last back to first, is the mean of its spans; each joint loops on
    its own keys, so one that only some segments name still comes back round smoothly).
    To play it on a clock:
    with a duration, stretch `start`..`end` (plus the closing span when closed) to
    it; with none, read the parameter as seconds -- times `seconds_per_unit` where the
    file states a time unit."""

    __slots__ = ("_scene", "index")

    index: int

    def __init__(self, scene: "Scene", index: int):
        self._scene = scene
        self.index = index

    def __eq__(self, other: object) -> bool:
        return isinstance(other, Sequence) and other.index == self.index and other._scene is self._scene

    def __hash__(self) -> int:
        return hash((id(self._scene), self.index))

    def __repr__(self) -> str:
        return f"<Sequence {self.index} {self.name}>"

    @property
    def name(self) -> str:
        """The sequence's name: its representation's (`name #2` and on for further
        sequences in one representation)."""
        return _text(_lib().cadaclysm_sequence_name(self._scene._handle, self.index))

    @property
    def closed(self) -> bool:
        """Whether the motion returns to its first segment (its last is not
        discontinuous)."""
        return bool(_lib().cadaclysm_sequence_closed(self._scene._handle, self.index))

    @property
    def seconds_per_unit(self) -> "float | None":
        """Seconds per unit of the parameter where the file states a time unit; None
        where it states none (the parameter is then read as seconds)."""
        value = _lib().cadaclysm_sequence_seconds_per_unit(self._scene._handle, self.index)
        return None if value == 0.0 else value

    @property
    def segments(self) -> "list[Segment]":
        """The segments, in file order (at least two)."""
        library, handle = _lib(), self._scene._handle
        out = []
        for i in range(library.cadaclysm_sequence_segment_count(handle, self.index)):
            state, t, interpolation = c_uint32(), c_double(), c_uint32()
            library.cadaclysm_sequence_segment(
                handle, self.index, i, ctypes.byref(state), ctypes.byref(t), ctypes.byref(interpolation)
            )
            out.append(Segment(State(self._scene, state.value), t.value, _INTERPOLATIONS[interpolation.value]))
        return out

    @property
    def start(self) -> float:
        """The first segment's parameter."""
        return self.segments[0].t

    @property
    def end(self) -> float:
        """The last segment's parameter (the closing span not included)."""
        return self.segments[-1].t

    def pose(self, t: float, ground: "Link | None" = None) -> "Pose":
        """The mechanism posed by this sequence at parameter `t`, with `ground` held
        fixed as `Scene.pose` does. Raises `CadaclysmError` for a `t` that is not
        finite."""
        ground_index = NONE if ground is None else ground.index
        ptr = _lib().cadaclysm_pose_sequence(self._scene._handle, self.index, float(t), ground_index)
        if not ptr:
            raise CadaclysmError(_last_error())
        return _copy_pose(self._scene, ptr)


def datetime_of(seconds: float) -> "datetime.datetime":
    """A schedule date (seconds since 1970-01-01T00:00) as a naive `datetime`."""
    return datetime.datetime(1970, 1, 1) + datetime.timedelta(seconds=seconds)


def seconds_of(when: "datetime.datetime") -> float:
    """A naive `datetime` as a schedule date: seconds since 1970-01-01T00:00."""
    return (when - datetime.datetime(1970, 1, 1)).total_seconds()


# The words of the C enums, indexed by their values.
_SCHEDULE_KINDS = ("planned", "actual", "baseline", "notdefined", "other")
_TASK_KINDS = (
    "attendance", "construction", "demolition", "dismantle", "disposal", "installation",
    "logistic", "maintenance", "move", "operation", "removal", "renovation", "notdefined", "other",
)
_LINK_KINDS = ("finish_start", "start_start", "finish_finish", "start_finish", "notdefined", "other")
_DATES = {"scheduled": 0, "actual": 1}
_PHASES = ("unbuilt", "building", "built", "demolishing", "demolished")
# Calendars use the IFC words, as the core's `word()` spells them.
_CALENDAR_KINDS = ("FIRSTSHIFT", "SECONDSHIFT", "THIRDSHIFT", "NOTDEFINED", "USERDEFINED")
_RECURRENCE_KINDS = (
    "DAILY", "WEEKLY", "MONTHLY_BY_DAY_OF_MONTH", "MONTHLY_BY_POSITION", "BY_DAY_COUNT",
    "BY_WEEKDAY_COUNT", "YEARLY_BY_DAY_OF_MONTH", "YEARLY_BY_POSITION",
)
_DURATION_KINDS = ("ELAPSEDTIME", "WORKTIME", "NOTDEFINED", None)


class ElementState:
    """What one element is doing on a date: `WorkSchedule.at`'s rows.

    `node` is the `Node`; `phase` is `"unbuilt"`, `"building"`, `"built"`, `"demolishing"`
    or `"demolished"`; `progress` is 0..1 through the window that governs the phase; and
    `variance` is the seconds late (positive) or early (negative) against the schedule, or
    None where there is none to give."""

    __slots__ = ("node", "phase", "progress", "variance")

    def __init__(self, node: "Node", phase: str, progress: float, variance: "float | None"):
        self.node = node
        self.phase = phase
        self.progress = progress
        self.variance = variance

    def __repr__(self) -> str:
        return f"<ElementState {self.node.name} {self.phase} {self.progress:.2f}>"


class TaskTime:
    """Every date pair a task gives, each a float (seconds since 1970-01-01T00:00; see
    `datetime_of`) or None where the file gives none: `schedule_start`, `schedule_finish`,
    `early_start`, `early_finish`, `late_start`, `late_finish`, `actual_start`,
    `actual_finish`, and `duration` (seconds).

    `duration_kind` is `"ELAPSEDTIME"`, `"WORKTIME"` or `"NOTDEFINED"`, None where the file
    gives none; `work_duration` is the duration in working time, `(days, seconds)`: that
    many working days, then that many seconds of working time; None where there is none
    (an IFC2X3 task, or no duration)."""

    _FIELDS = (
        "schedule_start", "schedule_finish", "early_start", "early_finish", "late_start",
        "late_finish", "actual_start", "actual_finish", "duration",
    )
    __slots__ = (
        "schedule_start", "schedule_finish", "early_start", "early_finish", "late_start",
        "late_finish", "actual_start", "actual_finish", "duration", "duration_kind", "work_duration",
    )

    def __init__(self, raw: "_TaskTime", duration_kind: "str | None" = None,
                 work_duration: "tuple[float, float] | None" = None):
        for name in self._FIELDS:
            setattr(self, name, getattr(raw, name) if getattr(raw, "has_" + name) else None)
        self.duration_kind = duration_kind
        self.work_duration = work_duration

    def __repr__(self) -> str:
        given = ", ".join(f"{n}={getattr(self, n)}" for n in self.__slots__ if getattr(self, n) is not None)
        return f"<TaskTime {given}>"


class WorkSchedule:
    """A building's programme: an `IfcWorkSchedule` and the tasks it controls. From
    `Scene.schedules`.

    `at(date)` says what each element it names is doing on a date. Dates are floats,
    seconds since 1970-01-01T00:00; `datetime_of` and `seconds_of` convert."""

    __slots__ = ("_scene", "index")

    def __init__(self, scene: "Scene", index: int):
        self._scene = scene
        self.index = index

    def __eq__(self, other: object) -> bool:
        return isinstance(other, WorkSchedule) and other.index == self.index and other._scene is self._scene

    def __hash__(self) -> int:
        return hash((id(self._scene), self.index))

    def __repr__(self) -> str:
        return f"<WorkSchedule {self.index} {self.name}>"

    @property
    def name(self) -> str:
        """Its name, else its identification, else `schedule #k` (k from 1, in file order)."""
        return _text(_lib().cadaclysm_schedule_name(self._scene._handle, self.index))

    @property
    def identification(self) -> str:
        """Its identification, `""` where none."""
        return _text(_lib().cadaclysm_schedule_identification(self._scene._handle, self.index))

    @property
    def kind(self) -> str:
        """`"planned"`, `"actual"`, `"baseline"`, `"notdefined"` or `"other"`."""
        return _SCHEDULE_KINDS[_lib().cadaclysm_schedule_kind(self._scene._handle, self.index)]

    @property
    def kind_name(self) -> str:
        """The text of a user-defined kind (`kind == "other"`); `""` otherwise."""
        return _text(_lib().cadaclysm_schedule_kind_name(self._scene._handle, self.index))

    @property
    def start(self) -> "float | None":
        """The schedule's start, or None where the file gives none."""
        out = c_double()
        return out.value if _lib().cadaclysm_schedule_start(self._scene._handle, self.index, ctypes.byref(out)) else None

    @property
    def finish(self) -> "float | None":
        """The schedule's finish, or None where the file gives none."""
        out = c_double()
        return out.value if _lib().cadaclysm_schedule_finish(self._scene._handle, self.index, ctypes.byref(out)) else None

    @property
    def tasks(self) -> "list[Task]":
        """Its tasks, in file order."""
        return [Task(self, i) for i in range(_lib().cadaclysm_task_count(self._scene._handle, self.index))]

    @property
    def links(self) -> "list[TaskLink]":
        """Its task links (`IfcRelSequence`), in file order."""
        library, handle = _lib(), self._scene._handle
        tasks = self.tasks
        out = []
        for i in range(library.cadaclysm_task_link_count(handle, self.index)):
            origin, target, kind = c_uint32(), c_uint32(), c_uint32()
            lag, has_lag = c_double(), c_bool()
            library.cadaclysm_task_link(
                handle, self.index, i, ctypes.byref(origin), ctypes.byref(target), ctypes.byref(kind),
                ctypes.byref(lag), ctypes.byref(has_lag),
            )
            out.append(TaskLink(self, i, tasks[origin.value], tasks[target.value], kind.value,
                                lag.value if has_lag.value else None))
        return out

    def at(self, date: float, dates: str = "scheduled") -> "list[ElementState]":
        """What each element this schedule names is doing on `date` (seconds since
        1970-01-01T00:00), in node order; elements no task names are not listed. `dates` is
        `"scheduled"` or `"actual"` -- which of a task's dates to play. Raises `ValueError`
        for any other `dates` and `CadaclysmError` for a `date` that is not finite."""
        if dates not in _DATES:
            raise ValueError("dates must be 'scheduled' or 'actual'")
        library, handle = _lib(), self._scene._handle
        which = _DATES[dates]
        count = library.cadaclysm_schedule_at(handle, self.index, float(date), which, None, 0)
        if count < 0:
            raise CadaclysmError(_last_error())
        rows = (_ElementState * count)()
        library.cadaclysm_schedule_at(handle, self.index, float(date), which, rows, count)
        return [
            ElementState(Node(self._scene, r.node), _PHASES[r.phase], r.progress,
                         r.variance if r.has_variance else None)
            for r in rows
        ]


class Task:
    """One task of a `WorkSchedule`. From `WorkSchedule.tasks`.

    `kind` is `"attendance"`, `"construction"`, `"demolition"`, `"dismantle"`,
    `"disposal"`, `"installation"`, `"logistic"`, `"maintenance"`, `"move"`, `"operation"`,
    `"removal"`, `"renovation"`, `"notdefined"` or `"other"`; `kind_name` is the text of
    a user-defined one. `parent` is the summary task nesting it, None at the top. `nodes`
    are the nodes it builds or removes."""

    __slots__ = ("schedule", "index")

    def __init__(self, schedule: "WorkSchedule", index: int):
        self.schedule = schedule
        self.index = index

    def __eq__(self, other: object) -> bool:
        return isinstance(other, Task) and other.index == self.index and other.schedule == self.schedule

    def __hash__(self) -> int:
        return hash((self.schedule, self.index))

    def __repr__(self) -> str:
        return f"<Task {self.index} {self.name}>"

    def _args(self):
        return _lib(), self.schedule._scene._handle, self.schedule.index, self.index

    @property
    def schedule_index(self) -> int:
        """The index of the work schedule this task belongs to (`scene.schedules[i]`)."""
        return self.schedule.index

    @property
    def name(self) -> str:
        library, handle, s, t = self._args()
        return _text(library.cadaclysm_task_name(handle, s, t))

    @property
    def identification(self) -> str:
        """Its identification, `""` where none."""
        library, handle, s, t = self._args()
        return _text(library.cadaclysm_task_identification(handle, s, t))

    @property
    def kind(self) -> str:
        library, handle, s, t = self._args()
        return _TASK_KINDS[library.cadaclysm_task_kind(handle, s, t)]

    @property
    def kind_name(self) -> str:
        """The text of a user-defined kind (`kind == "other"`); `""` otherwise."""
        library, handle, s, t = self._args()
        return _text(library.cadaclysm_task_kind_name(handle, s, t))

    @property
    def status(self) -> str:
        """Its status as the file writes it, `""` where none."""
        library, handle, s, t = self._args()
        return _text(library.cadaclysm_task_status(handle, s, t))

    @property
    def milestone(self) -> bool:
        library, handle, s, t = self._args()
        return bool(library.cadaclysm_task_milestone(handle, s, t))

    @property
    def parent(self) -> "Task | None":
        library, handle, s, t = self._args()
        out = c_uint32()
        return Task(self.schedule, out.value) if library.cadaclysm_task_parent(handle, s, t, ctypes.byref(out)) else None

    @property
    def time(self) -> "TaskTime":
        library, handle, s, t = self._args()
        raw = _TaskTime()
        library.cadaclysm_task_time(handle, s, t, ctypes.byref(raw))
        days, seconds = c_double(), c_double()
        work = library.cadaclysm_task_work_duration(handle, s, t, ctypes.byref(days), ctypes.byref(seconds))
        return TaskTime(raw, _DURATION_KINDS[library.cadaclysm_task_duration_kind(handle, s, t)],
                        (days.value, seconds.value) if work else None)

    @property
    def calendar_index(self) -> "int | None":
        """The index of the work calendar this task works on (`scene.calendars[i]`), None
        where it has none."""
        library, handle, s, t = self._args()
        out = c_uint32()
        return out.value if library.cadaclysm_task_calendar(handle, s, t, ctypes.byref(out)) else None

    @property
    def calendar(self) -> "WorkCalendar | None":
        """The work calendar this task works on, None where it has none."""
        index = self.calendar_index
        return None if index is None else WorkCalendar(self.schedule._scene, index)

    @property
    def nodes(self) -> "list[Node]":
        library, handle, s, t = self._args()
        count = library.cadaclysm_task_node_count(handle, s, t)
        out = (c_uint32 * count)()
        library.cadaclysm_task_nodes(handle, s, t, out, count)
        return [Node(self.schedule._scene, n) for n in out]


class TaskLink:
    """A sequence between two tasks of one schedule. From `WorkSchedule.links`.

    `from_task` is the predecessor, `to_task` the successor; `kind` is `"finish_start"`,
    `"start_start"`, `"finish_finish"`, `"start_finish"`, `"notdefined"` or `"other"`
    (`kind_name` is the text of a user-defined one, `""` otherwise); `lag` is the time lag
    in seconds, or None where the file gives none."""

    __slots__ = ("_schedule", "_index", "from_task", "to_task", "kind", "lag")

    def __init__(self, schedule: "WorkSchedule", index: int, from_task: "Task", to_task: "Task",
                 kind: int, lag: "float | None"):
        self._schedule = schedule
        self._index = index
        self.from_task = from_task
        self.to_task = to_task
        self.kind = _LINK_KINDS[kind]
        self.lag = lag

    @property
    def kind_name(self) -> str:
        return _text(_lib().cadaclysm_task_link_kind_name(
            self._schedule._scene._handle, self._schedule.index, self._index))

    def __repr__(self) -> str:
        return f"<TaskLink {self.from_task.name} -> {self.to_task.name} {self.kind}>"


class Recurrence:
    """A work time's repeating pattern (`IfcRecurrencePattern`). `kind` is the IFC word:
    `"DAILY"`, `"WEEKLY"`, `"MONTHLY_BY_DAY_OF_MONTH"`, `"MONTHLY_BY_POSITION"`,
    `"BY_DAY_COUNT"`, `"BY_WEEKDAY_COUNT"`, `"YEARLY_BY_DAY_OF_MONTH"` or
    `"YEARLY_BY_POSITION"`. `days` (1..31), `weekdays` (1 = Monday .. 7 = Sunday) and
    `months` (1..12) are sorted lists; `position`, `interval` and `occurrences` are ints or
    None; `periods` are `(start, end)` pairs in seconds after midnight, empty for all day."""

    __slots__ = ("kind", "days", "weekdays", "months", "position", "interval", "occurrences", "periods")

    def __init__(self, kind, days, weekdays, months, position, interval, occurrences, periods):
        self.kind = kind
        self.days = days
        self.weekdays = weekdays
        self.months = months
        self.position = position
        self.interval = interval
        self.occurrences = occurrences
        self.periods = periods

    def __repr__(self) -> str:
        return f"<Recurrence {self.kind}>"


class WorkTime:
    """A repeating set of working (or, among a calendar's `exceptions`, non-working)
    periods, valid between two dates (`IfcWorkTime`). `start` and `finish` are midnight of
    their day, in seconds since 1970-01-01T00:00, or None for an open end; the finish day
    is included. `pattern` is a `Recurrence`, or None for every day of the range, all day."""

    __slots__ = ("name", "start", "finish", "pattern")

    def __init__(self, name: str, start: "float | None", finish: "float | None", pattern: "Recurrence | None"):
        self.name = name
        self.start = start
        self.finish = finish
        self.pattern = pattern

    def __repr__(self) -> str:
        return f"<WorkTime {self.name!r}>"


def _calendar_check(status: int) -> None:
    if status != 0:
        raise CadaclysmError(_text(_lib().cadaclysm_calendar_error_message(status)))


class WorkCalendar:
    """When work happens (`IfcWorkCalendar`). From `Scene.calendars` or `Task.calendar`.

    `kind` is `"FIRSTSHIFT"`, `"SECONDSHIFT"`, `"THIRDSHIFT"`, `"NOTDEFINED"` or
    `"USERDEFINED"` (`kind_name` is a user-defined one's text, `""` otherwise). `working`
    and `exceptions` are `WorkTime`s in file order. Dates are floats, seconds since
    1970-01-01T00:00. The queries raise `CadaclysmError` with the library's message for a
    date that is not finite or a `frm` after `to`."""

    __slots__ = ("_scene", "index")

    def __init__(self, scene: "Scene", index: int):
        self._scene = scene
        self.index = index

    def __eq__(self, other: object) -> bool:
        return isinstance(other, WorkCalendar) and other.index == self.index and other._scene is self._scene

    def __hash__(self) -> int:
        return hash((id(self._scene), self.index))

    def __repr__(self) -> str:
        return f"<WorkCalendar {self.index} {self.name}>"

    @property
    def name(self) -> str:
        """Its name, else its identification, else `calendar #k` (k from 1, in file order)."""
        return _text(_lib().cadaclysm_calendar_name(self._scene._handle, self.index))

    @property
    def identification(self) -> str:
        """Its identification, `""` where none."""
        return _text(_lib().cadaclysm_calendar_identification(self._scene._handle, self.index))

    @property
    def kind(self) -> str:
        return _CALENDAR_KINDS[_lib().cadaclysm_calendar_kind(self._scene._handle, self.index)]

    @property
    def kind_name(self) -> str:
        """The text of a user-defined kind (`kind == "USERDEFINED"`); `""` otherwise."""
        return _text(_lib().cadaclysm_calendar_kind_name(self._scene._handle, self.index))

    def _work_times(self, exception: bool, count: int) -> "list[WorkTime]":
        library, handle, c = _lib(), self._scene._handle, self.index

        def numbers(call, w):
            n = call(handle, c, exception, w, None, 0)
            buf = (ctypes.c_uint8 * n)()
            call(handle, c, exception, w, buf, n)
            return list(buf)

        out = []
        for w in range(count):
            raw = _WorkTime()
            library.cadaclysm_calendar_work_time(handle, c, exception, w, ctypes.byref(raw))
            pattern = None
            if raw.has_pattern:
                n = library.cadaclysm_calendar_work_time_periods(handle, c, exception, w, None, 0)
                flat = (c_double * (2 * n))()
                library.cadaclysm_calendar_work_time_periods(handle, c, exception, w, flat, n)
                pattern = Recurrence(
                    _RECURRENCE_KINDS[raw.kind],
                    numbers(library.cadaclysm_calendar_work_time_days, w),
                    numbers(library.cadaclysm_calendar_work_time_weekdays, w),
                    numbers(library.cadaclysm_calendar_work_time_months, w),
                    raw.position if raw.has_position else None,
                    raw.interval if raw.has_interval else None,
                    raw.occurrences if raw.has_occurrences else None,
                    [(flat[2 * i], flat[2 * i + 1]) for i in range(n)],
                )
            out.append(WorkTime(
                _text(library.cadaclysm_calendar_work_time_name(handle, c, exception, w)),
                raw.start if raw.has_start else None,
                raw.finish if raw.has_finish else None,
                pattern,
            ))
        return out

    @property
    def working(self) -> "list[WorkTime]":
        """Its working times, in file order."""
        return self._work_times(False, _lib().cadaclysm_calendar_working_count(self._scene._handle, self.index))

    @property
    def exceptions(self) -> "list[WorkTime]":
        """Its exception (non-working) times, in file order."""
        return self._work_times(True, _lib().cadaclysm_calendar_exception_count(self._scene._handle, self.index))

    def working_periods(self, frm: float, to: float) -> "list[tuple[float, float]]":
        """The working periods overlapping `frm`..`to`, clipped to it, sorted and merged:
        `(start, end)` pairs, no two touching or overlapping."""
        library, handle = _lib(), self._scene._handle
        count = c_uint32()
        _calendar_check(library.cadaclysm_calendar_working_periods(
            handle, self.index, float(frm), float(to), None, 0, ctypes.byref(count)))
        n = count.value
        flat = (c_double * (2 * n))()
        _calendar_check(library.cadaclysm_calendar_working_periods(
            handle, self.index, float(frm), float(to), flat, n, ctypes.byref(count)))
        return [(flat[2 * i], flat[2 * i + 1]) for i in range(n)]

    def working_seconds(self, frm: float, to: float) -> float:
        """The working seconds in `frm`..`to`."""
        out = c_double()
        _calendar_check(_lib().cadaclysm_calendar_working_seconds(
            self._scene._handle, self.index, float(frm), float(to), ctypes.byref(out)))
        return out.value

    def add_work(self, frm: float, days: float, seconds: float = 0.0) -> float:
        """The date `days` working days and then `seconds` of working time after `frm`
        (before it, when negative). A forward result landing at the start of a working day
        is the end of the previous one. Raises `CadaclysmError` when no working time lies
        within 100 years."""
        out = c_double()
        _calendar_check(_lib().cadaclysm_calendar_add_work(
            self._scene._handle, self.index, float(frm), float(days), float(seconds), ctypes.byref(out)))
        return out.value


_PMI_ELEMENTS = ("face", "edge", "body")


def _pmi_number(value: float) -> "float | None":
    return None if math.isnan(value) else value


class Pmi:
    """One item of the file's PMI: a datum, datum target, dimension, geometric tolerance,
    note or surface finish, or drawn presentation that presents none of them. From
    `Scene.pmi`; copied out of the scene when that is read, so it outlives the scene.

    `kind` is `"datum"`, `"datum_target"`, `"dimension"`, `"tolerance"`, `"note"`,
    `"surface_finish"` or `"graphical"`. `value`, `lower` and `upper` are in document
    length units (radians for an angular dimension), None where the file gives none.
    `targets` are `(node, element, index, side)`: the node's index in `Scene.nodes`,
    `"face"`, `"edge"` or `"body"`, the face's position among the node's B-rep faces or
    the B-rep's id for the edge (0 for the body), and 0, or 1 for the second side of a
    location dimension.

    A per-unit tolerance's zone holds over `unit_size` (document length units): a length,
    or, per unit area (`unit_area` `"square"`, `"rectangular"` or `"circular"`), a square's
    side, a rectangle's first side (`unit_second_size` its second), a circle's diameter.
    `unit_size` and `unit_second_size` are None and `unit_area` `""` for a zone over the
    whole feature; the callout writes the unit after the zone (`"⏥ 0.05/25×25"`)."""

    __slots__ = ("index", "kind", "type", "name", "label", "text", "callout", "value", "lower", "upper",
                 "fit", "modifiers", "datums", "targets", "polylines", "unit_size", "unit_second_size",
                 "unit_area")

    def __init__(self, scene: "Scene", index: int):
        library, handle, i = _lib(), scene._handle, index
        self.index = index
        self.kind = _text(library.cadaclysm_pmi_kind_name(handle, i))
        self.type = _text(library.cadaclysm_pmi_type(handle, i))
        self.name = _text(library.cadaclysm_pmi_name(handle, i))
        self.label = _text(library.cadaclysm_pmi_label(handle, i))
        self.text = _text(library.cadaclysm_pmi_text(handle, i))
        self.callout = _text(library.cadaclysm_pmi_callout(handle, i))
        self.value = _pmi_number(library.cadaclysm_pmi_value(handle, i))
        self.lower = _pmi_number(library.cadaclysm_pmi_lower(handle, i))
        self.upper = _pmi_number(library.cadaclysm_pmi_upper(handle, i))
        self.fit = _text(library.cadaclysm_pmi_fit(handle, i))
        self.modifiers = [
            _text(library.cadaclysm_pmi_modifier(handle, i, m))
            for m in range(library.cadaclysm_pmi_modifier_count(handle, i))
        ]
        self.datums = []
        for d in range(library.cadaclysm_pmi_datum_count(handle, i)):
            joined = _text(library.cadaclysm_pmi_datum_modifiers(handle, i, d))
            self.datums.append((_text(library.cadaclysm_pmi_datum_label(handle, i, d)),
                                joined.split(",") if joined else []))
        self.targets = []
        node, element, at, side = c_uint32(), c_uint32(), c_uint32(), c_uint32()
        for k in range(library.cadaclysm_pmi_target_count(handle, i)):
            library.cadaclysm_pmi_target(handle, i, k, ctypes.byref(node), ctypes.byref(element),
                                         ctypes.byref(at), ctypes.byref(side))
            self.targets.append((node.value, _PMI_ELEMENTS[element.value], at.value, side.value))
        self.polylines = []
        for p in range(library.cadaclysm_pmi_polyline_count(handle, i)):
            n = library.cadaclysm_pmi_polyline(handle, i, p, None, 0)
            flat = (c_double * (3 * n))()
            library.cadaclysm_pmi_polyline(handle, i, p, flat, n)
            self.polylines.append([(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2]) for k in range(n)])
        self.unit_size = _pmi_number(library.cadaclysm_pmi_unit_size(handle, i))
        self.unit_second_size = _pmi_number(library.cadaclysm_pmi_unit_second_size(handle, i))
        self.unit_area = _text(library.cadaclysm_pmi_unit_area(handle, i))

    def __repr__(self) -> str:
        return f"<Pmi {self.index} {self.kind} {self.callout!r}>"


class PmiView:
    """One saved view of the file: a named camera and the PMI items it shows. From
    `Scene.pmi_views`; copied out of the scene when that is read, so it outlives the scene.

    `eye` is where the camera stands, in document coordinates; `direction` the unit vector
    it looks along and `up` the unit vector up on the screen. `perspective` is True for a
    central projection, False for a parallel one. `view_plane_distance` runs from the eye
    to the view plane, where the view window is `window_width` by `window_height`;
    `front_clip` and `back_clip` are the clipping planes' distances from the eye, None
    where the view does not clip -- all in document length units. `clip_planes` are the
    view's section planes, each `(point, normal)` -- a point on the plane and its unit
    normal, in document coordinates: the model is shown only behind every one, on the side
    each normal points away from; empty for a view that does not cut. `items` are the
    indices into `Scene.pmi` of the items the view shows, ascending."""

    __slots__ = ("index", "name", "eye", "direction", "up", "perspective", "view_plane_distance",
                 "window_width", "window_height", "front_clip", "back_clip", "clip_planes", "items")

    def __init__(self, scene: "Scene", index: int):
        library, handle, v = _lib(), scene._handle, index
        self.index = index
        self.name = _text(library.cadaclysm_pmi_view_name(handle, v))
        camera = (c_double * 14)()
        library.cadaclysm_pmi_view_camera(handle, v, camera)
        self.eye = (camera[0], camera[1], camera[2])
        self.direction = (camera[3], camera[4], camera[5])
        self.up = (camera[6], camera[7], camera[8])
        self.view_plane_distance = camera[9]
        self.window_width = camera[10]
        self.window_height = camera[11]
        self.front_clip = _pmi_number(camera[12])
        self.back_clip = _pmi_number(camera[13])
        self.perspective = library.cadaclysm_pmi_view_perspective(handle, v) == 1
        self.clip_planes = []
        plane = (c_double * 6)()
        for k in range(library.cadaclysm_pmi_view_clip_plane_count(handle, v)):
            library.cadaclysm_pmi_view_clip_plane(handle, v, k, plane)
            self.clip_planes.append(((plane[0], plane[1], plane[2]), (plane[3], plane[4], plane[5])))
        self.items = [library.cadaclysm_pmi_view_item(handle, v, k)
                      for k in range(library.cadaclysm_pmi_view_item_count(handle, v))]

    def __repr__(self) -> str:
        return f"<PmiView {self.index} {self.name!r} {len(self.items)} items>"


class Pose:
    """A posed mechanism: `Scene.pose`, `Scene.pose_state` or `Sequence.pose`'s answer. The document itself
    is unchanged.

    Copied eagerly out of the C handle at construction time (`_copy_pose`), so a `Pose`
    holds no C pointer and outlives the call that made it -- closing the scene does not
    invalidate it.
    """

    __slots__ = ("_scene", "ground", "unsolved", "out_of_range", "diagnostics", "_transforms")

    ground: Link
    unsolved: list[Joint]
    out_of_range: list[tuple[Joint, int, float]]
    diagnostics: list[str]

    def __init__(self, scene: "Scene", ground: Link, unsolved: "list[Joint]",
                 out_of_range: "list[tuple[Joint, int, float]]", transforms: "list[tuple[float, ...]]",
                 diagnostics: "list[str] | None" = None):
        self._scene = scene
        #: The link held fixed.
        self.ground = ground
        #: Joints that close a loop and were not honoured, in file order.
        self.unsolved = unsolved
        #: `(joint, freedom index, value)` for every given value outside its freedom's range.
        self.out_of_range = out_of_range
        #: What the couplings (gear, rack and pinion, a loop-closing screw) could not
        #: solve, or found disagreeing, in file order, in the kernel's words:
        #: `coupling 'mesh': both 'a' and 'b' are given and disagree by 0.1`.
        self.diagnostics = diagnostics if diagnostics is not None else []
        self._transforms = transforms

    def __repr__(self) -> str:
        return f"<Pose ground={self.ground!r}>"

    def transform(self, node: Node) -> NDArray[numpy.float64]:
        """`node`'s posed transform, as a 4x4 float64 numpy array -- the same type
        `Node.transform` returns."""
        return _transform_matrix(self.raw_transform(node))

    def raw_transform(self, node: Node) -> tuple[float, ...]:
        """The same matrix in the ABI's own column-major order, as 16 floats, exactly as
        `Node.raw_transform` lays them out."""
        return self._transforms[node.index]

    def show(self, **options: Unpack[_ShowWords]) -> None:
        """Draw this pose's scene with the viewer in use, as `Scene.show` does -- the scene by
        handle -- with every node's posed transform handed to the view
        (`cadaclysm_view_set_node_transforms`), which moves each node's geometry by
        `raw_transform(n) · n's rest⁻¹`. A node the pose left exactly where it rests takes no
        move -- so an unposed `Pose` (`scene.pose([])`) draws exactly what `Scene.show` does,
        not merely close to it. Same keywords as `Scene.show`."""
        self._scene._draw("show", options, "Pose", transforms=self._transforms)

    def view(self, **options: Unpack[_ShowWords]) -> dict[str, Any] | None:
        """`Pose.show`'s orbiting twin; returns what `Scene.view` returns."""
        return self._scene._draw("view", options, "Pose", transforms=self._transforms)


def _copy_pose(scene: Scene, pose_ptr: int) -> Pose:
    """Reads everything out of a `CadaclysmPose *` into a `Pose`, then frees it (ruling 2 of
    the posing plan: wrappers copy eagerly, never holding the C pointer). Runs in a
    `try`/`finally` so an exception midway through copying still frees the handle."""
    library = _lib()
    try:
        ground = Link(scene, library.cadaclysm_pose_ground(pose_ptr))
        transforms = []
        for node in range(library.cadaclysm_pose_node_count(pose_ptr)):
            raw = (c_double * 16)()
            library.cadaclysm_pose_node_transform(pose_ptr, node, raw)
            transforms.append(tuple(raw))
        unsolved = []
        for i in range(library.cadaclysm_pose_unsolved_count(pose_ptr)):
            joint = library.cadaclysm_pose_unsolved(pose_ptr, i)
            if joint != NONE:
                unsolved.append(Joint(scene, joint))
        out_of_range = []
        for i in range(library.cadaclysm_pose_out_of_range_count(pose_ptr)):
            joint, freedom, value = c_uint32(), c_uint32(), c_double()
            if library.cadaclysm_pose_out_of_range(
                pose_ptr, i, ctypes.byref(joint), ctypes.byref(freedom), ctypes.byref(value)
            ):
                out_of_range.append((Joint(scene, joint.value), freedom.value, value.value))
        diagnostics = []
        for i in range(library.cadaclysm_pose_diagnostic_count(pose_ptr)):
            raw = library.cadaclysm_pose_diagnostic(pose_ptr, i)
            if raw is not None:
                diagnostics.append(raw.decode("utf-8", "replace"))
        return Pose(scene, ground, unsolved, out_of_range, transforms, diagnostics)
    finally:
        library.cadaclysm_pose_free(pose_ptr)


# ---- drawing ----------------------------------------------------------------


def _release_shown(obj) -> None:
    """Tell the view loader to drop every item showing `obj`, if it was ever imported --
    unlike `_viewer()`, this never imports it itself (`obj` may never have been drawn).
    `Scene.close()` calls this before freeing its handle: `cadaclysm_view.h` requires a
    scene (unlike a solid, copied at show time) to stay open until its item is removed or
    the view destroyed, so a view must drop it first."""
    viewer = sys.modules.get("cadaclysm.view") or sys.modules.get("cadaclysm_view")
    if viewer is not None:
        viewer._release(obj)


def _viewer():
    """The view loader: `cadaclysm.view` in the wheel, `cadaclysm_view` beside this
    module in a checkout. Imported only when something is drawn."""
    try:
        from cadaclysm import view
        return view
    except ImportError:
        pass
    try:
        import cadaclysm_view
        return cadaclysm_view
    except ImportError:
        here = Path(__file__).resolve().parent
        sys.path.insert(0, str(here))
        import cadaclysm_view
        return cadaclysm_view


_Y_UP = {int(Convention.UNITY), int(Convention.Y_UP)}


# ---- nodes ----------------------------------------------------------------


class Brep:
    """A body's exact B-rep -- the trimmed surfaces its mesh is cut from --
    shared with the scene rather than copied: a reference of this object's own,
    given back by `release()` (or leaving a `with` block, or the collector).

    It is for the blacksmith library, which operates on it without a copy
    (`cadaclysm_blacksmith.Solid.from_node`) -- `pointer` and `layout_id` are
    what that hands across -- and for asking whether it is a manifold
    (`manifold`). The brep outlives the scene it came from for as long as
    anything holds it.

    In the node's own frame and **the file's own units and axes**, whatever
    convention the scene was opened with. The blacksmith library must come
    from the same release as this one; it checks `layout_id` and refuses
    otherwise.
    """

    __slots__ = ("_pointer", "__weakref__")

    def __init__(self, pointer: int):
        self._pointer = pointer

    def __enter__(self) -> Brep:
        return self

    def __exit__(self, *_: object) -> None:
        self.release()

    def __del__(self) -> None:
        self.release()

    @property
    def pointer(self) -> int:
        if not self._pointer:
            raise CadaclysmError("brep: released")
        return self._pointer

    @staticmethod
    def layout_id() -> str:
        """How this library lays a brep out in memory: its compiler, target and
        source. The blacksmith library shares a brep only with a library whose
        id equals its own."""
        return _text(_lib().cadaclysm_brep_layout_id())

    @property
    def manifold(self) -> "Manifold":
        """Whether its faces make a manifold -- every edge bordered by one face
        or two, the faces round every vertex one fan -- and whether it is
        closed, as a `Manifold` record. Read off the topology the file wrote,
        not a mesh: faces that name no shared edge (IGES, each surface its own
        sheet; an IFC face written as one polygon) read as open however well
        they meet in space."""
        out = (c_uint32 * 8)()
        if not _lib().cadaclysm_brep_manifold(self.pointer, out):
            raise CadaclysmError(_text(_lib().cadaclysm_last_error()) or "manifold")
        return Manifold(tuple(out))

    def sew(self, tolerance: "float | None" = None, vertex: "float | None" = None) -> "tuple[Brep, SewReport]":
        """This brep with its free edges sewn, and what was sewn, as a new `Brep` and a
        `SewReport`; this one is left as it was. Two free edges become one shared edge
        where both their ends coincide within `vertex` -- by default the rounding
        `manifold` merges vertices at -- and their curves lie within `tolerance` of
        each other, by default `vertex` too, so only edges that are one curve written
        twice are joined. A larger `tolerance` also joins two curves between the same
        two vertices that part by up to it; `vertex` is what decides which edges are
        candidates at all, and raising it is what could close a slot. A value outside the legal range takes the
        default (`vertex` not finite or not positive, `tolerance` negative), and the
        report's `vertex` and `tolerance` show what was used. Nothing moves."""
        out = (c_uint32 * 4)()
        gaps = (c_double * 3)()
        nan = float("nan")
        pointer = _lib().cadaclysm_brep_sew(self.pointer, nan if tolerance is None else float(tolerance),
                                            nan if vertex is None else float(vertex), out, gaps)
        if not pointer:
            raise CadaclysmError(_text(_lib().cadaclysm_last_error()) or "sew")
        return Brep(pointer), SewReport(tuple(out), tuple(gaps))

    def health(self, tolerance: "float | None" = None, mesh: bool = False) -> "HealthReport":
        """What is wrong with this brep, as a `HealthReport`: the free edges (the sides one
        face bounds) and the wires they chain into, with each edge's nearest partner and the
        gap to it; the features below `tolerance`; the loose edges; and what `sew` would
        join and leave. `tolerance` is the length below which a feature is "small" and a
        gap closes -- `None`, or a value that is not finite and positive, takes the default
        (the report shows what was used). `mesh=True` also meshes the brep and reports
        where the mesh cracks (`cracks`); without it `cracks` is `None`. Nothing moves."""
        lib = _lib()
        nan = float("nan")
        handle = lib.cadaclysm_brep_health(self.pointer, nan if tolerance is None else float(tolerance), bool(mesh))
        if not handle:
            raise CadaclysmError(_text(lib.cadaclysm_last_error()) or "health")
        try:
            counts = (c_uint32 * 18)()
            sizes = (c_double * 8)()
            if not lib.cadaclysm_brep_health_summary(handle, counts, sizes):
                raise CadaclysmError(_text(lib.cadaclysm_last_error()) or "health")
            n = lib.cadaclysm_brep_health_free_edges(handle, None, None)
            free_ids, free_sizes = (c_uint32 * (6 * n))(), (c_double * (2 * n))()
            if n:
                lib.cadaclysm_brep_health_free_edges(handle, free_ids, free_sizes)
            n = lib.cadaclysm_brep_health_wires(handle, None, None)
            wire_runs, wire_sizes = (c_uint32 * (3 * n))(), (c_double * (2 * n))()
            if n:
                lib.cadaclysm_brep_health_wires(handle, wire_runs, wire_sizes)
            n = lib.cadaclysm_brep_health_small(handle, None, None)
            small_items, small_sizes = (c_uint32 * (2 * n))(), (c_double * n)()
            if n:
                lib.cadaclysm_brep_health_small(handle, small_items, small_sizes)
            n = lib.cadaclysm_brep_health_crack_edges(handle, None)
            cracks = (c_uint32 * n)()
            if n:
                lib.cadaclysm_brep_health_crack_edges(handle, cracks)
            return _health_report(list(counts), list(sizes), list(free_ids), list(free_sizes), list(wire_runs),
                                  list(wire_sizes), list(small_items), list(small_sizes), list(cracks))
        finally:
            lib.cadaclysm_brep_health_free(handle)

    def heal(self, tolerance: "float | None" = None, edges: bool = True, faces: bool = True,
               holes: bool = True) -> "tuple[Brep, HealReport]":
        """This brep with its small features removed, and what was done, as a new `Brep`
        and a `HealReport`; this one is left as it was. The features are the ones `health`
        lists as small at `tolerance`: short and collapsed edges, sliver and tiny faces,
        small holes. Every fix is a vertex merge, and an edge it moves records how far as
        its `edge_tolerance`. A guard compares the result's health with this one's and
        refuses fixes that made it worse (`guarded`). `edges`, `faces` and `holes` switch
        each kind of fix; a kind switched off is refused as "toggled". `tolerance` `None`,
        or a value that is not finite and positive, takes the default (the report shows
        what was used)."""
        lib = _lib()
        tol = float("nan") if tolerance is None else float(tolerance)
        handle = lib.cadaclysm_brep_healed(self.pointer, tol, _heal_flags(edges, faces, holes))
        if not handle:
            raise CadaclysmError(_text(lib.cadaclysm_last_error()) or "healed")
        try:
            counts = (c_uint32 * 11)()
            sizes = (c_double * 2)()
            if not lib.cadaclysm_brep_heal_summary(handle, counts, sizes):
                raise CadaclysmError(_text(lib.cadaclysm_last_error()) or "healed")
            n = lib.cadaclysm_brep_heal_fixes(handle, None, None)
            fix_items, fix_sizes = (c_uint32 * (2 * n))(), (c_double * (2 * n))()
            if n:
                lib.cadaclysm_brep_heal_fixes(handle, fix_items, fix_sizes)
            n = lib.cadaclysm_brep_heal_refused(handle, None, None)
            refused_items, refused_sizes = (c_uint32 * (3 * n))(), (c_double * n)()
            if n:
                lib.cadaclysm_brep_heal_refused(handle, refused_items, refused_sizes)
            report = _heal_report(list(counts), list(sizes), list(fix_items), list(fix_sizes),
                                  list(refused_items), list(refused_sizes))
            body = lib.cadaclysm_brep_heal_body(handle)
            if not body:
                raise CadaclysmError(_text(lib.cadaclysm_last_error()) or "healed")
            return Brep(body), report
        finally:
            lib.cadaclysm_brep_heal_free(handle)

    def edge_tolerance(self, edge: int) -> "float | None":
        """How far brep edge `edge` (as a `HealFix` names one) may lie off its curve: 0 for
        an exact edge, the distance healing (or sewing) moved it where that is recorded,
        `None` when no trim names the id (an edge healing removed)."""
        t = _lib().cadaclysm_brep_edge_tolerance(self.pointer, int(edge))
        return None if math.isnan(t) else float(t)

    def recognize(self, tolerance: "float | None" = None) -> "tuple[Brep, RecognizeReport]":
        """This brep with its free-form surfaces and edge curves given their analytic kind,
        and what was taken, as a new `Brep` and a `RecognizeReport`; this one is left as it
        was. A NURBS (or revolved, extruded or swept) surface that is a plane, cylinder, cone,
        sphere or torus within `tolerance` of every sample of its faces and every point of
        their edges becomes exactly that, and an edge curve that is a line, circle or ellipse
        within it likewise -- so a file that stored analytic faces as NURBS (a `.3dm`
        especially) comes back as they were made. Faces and edges keep their numbers.
        `tolerance` `None`, or a value that is not finite and positive, takes the default,
        1e-6 of the body's extent -- not the file's declared tolerance, at which a fillet's
        blend reads as a torus (the report shows what was used)."""
        lib = _lib()
        tol = float("nan") if tolerance is None else float(tolerance)
        handle = lib.cadaclysm_brep_recognized(self.pointer, tol)
        if not handle:
            raise CadaclysmError(_text(lib.cadaclysm_last_error()) or "recognized")
        try:
            counts = (c_uint32 * 10)()
            sizes = (c_double * 3)()
            if not lib.cadaclysm_brep_recognize_summary(handle, counts, sizes):
                raise CadaclysmError(_text(lib.cadaclysm_last_error()) or "recognized")
            rows = []
            for read in (lib.cadaclysm_brep_recognize_faces, lib.cadaclysm_brep_recognize_refused,
                         lib.cadaclysm_brep_recognize_edges):
                n = read(handle, None, None)
                items, figures = (c_uint32 * (2 * n))(), (c_double * n)()
                if n:
                    read(handle, items, figures)
                rows += [list(items), list(figures)]
            report = _recognize_report(list(counts), list(sizes), *rows)
            body = lib.cadaclysm_brep_recognize_body(handle)
            if not body:
                raise CadaclysmError(_text(lib.cadaclysm_last_error()) or "recognized")
            return Brep(body), report
        finally:
            lib.cadaclysm_brep_recognize_free(handle)

    def release(self) -> None:
        pointer, self._pointer = getattr(self, "_pointer", None), None
        if pointer and _library is not None:
            _library.cadaclysm_brep_release(pointer)


class Manifold:
    """Whether a brep's faces make a manifold, as plain data (`Brep.manifold`):
    its faces, edges and vertices; the edges one face borders (a sheet's rim),
    the edges three or more do, and the vertices whose faces make more than one
    fan (two solids touching at a corner); `is_manifold` where there are none of
    the last two, and `is_closed` where there is no boundary edge either -- it
    encloses a solid."""

    __slots__ = ("faces", "edges", "vertices", "boundary_edges", "non_manifold_edges", "non_manifold_vertices",
                 "is_manifold", "is_closed")

    faces: int
    edges: int
    vertices: int
    #: Edges one face borders: a sheet's rim.
    boundary_edges: int
    #: Edges three or more faces border.
    non_manifold_edges: int
    #: Vertices whose faces make more than one fan.
    non_manifold_vertices: int
    is_manifold: bool
    is_closed: bool

    def __init__(self, row: tuple[int, ...]):
        (self.faces, self.edges, self.vertices, self.boundary_edges, self.non_manifold_edges,
         self.non_manifold_vertices) = (int(v) for v in row[:6])
        self.is_manifold, self.is_closed = bool(row[6]), bool(row[7])

    def __repr__(self) -> str:
        return (f"Manifold(faces={self.faces}, edges={self.edges}, vertices={self.vertices}, "
                f"boundary_edges={self.boundary_edges}, non_manifold_edges={self.non_manifold_edges}, "
                f"non_manifold_vertices={self.non_manifold_vertices}, is_manifold={self.is_manifold}, "
                f"is_closed={self.is_closed})")


class SewReport:
    """What `Brep.sew` did, as plain data: the edges it joined (`pairs`), the free
    edges before and after, how many groups of free edges between the same two
    vertices it left free (`refused`: too far apart for the tolerance, or more than
    two), the widest gap it sewed, and the two tolerances it used."""

    __slots__ = ("pairs", "free_before", "free_after", "refused", "worst_gap", "tolerance", "vertex")

    pairs: int
    free_before: int
    free_after: int
    refused: int
    worst_gap: float
    tolerance: float
    vertex: float

    def __init__(self, counts: tuple[int, ...], gaps: tuple[float, ...]):
        self.pairs, self.free_before, self.free_after, self.refused = (int(v) for v in counts)
        self.worst_gap, self.tolerance, self.vertex = (float(v) for v in gaps)

    def __repr__(self) -> str:
        return (f"SewReport(pairs={self.pairs}, free_before={self.free_before}, free_after={self.free_after}, "
                f"refused={self.refused}, worst_gap={self.worst_gap:g}, tolerance={self.tolerance:g}, "
                f"vertex={self.vertex:g})")


@dataclass(frozen=True)
class FreeEdge:
    """One side a single face bounds (a free edge): its `trim` (the face's side), the
    `edge` it lies on (`None` for a side with no edge), the `face` and free `wire` it is on,
    its nearest `partner` side across the gap (`None` if there is none), how many of its two
    ends it `shared_ends` with that partner, its `length` and the `gap` to the partner
    (`math.inf` without one)."""

    trim: int
    edge: "int | None"
    face: int
    wire: int
    partner: "int | None"
    shared_ends: int
    length: float
    gap: float


@dataclass(frozen=True)
class FreeWire:
    """A chain of free edges end to end: the rows `free_edges[first:first + count]`, whether
    it `closed` on itself, its total `length` and the `widest_gap` to any partner."""

    first: int
    count: int
    closed: bool
    length: float
    widest_gap: float


@dataclass(frozen=True)
class SmallFeature:
    """Something below the tolerance: `kind` is "short_edge", "collapsed_edge",
    "sliver_face", "tiny_face", "tiny_body" or "small_hole"; `index` its edge, face, body
    or loop number; `size` how small."""

    kind: str
    index: int
    size: float


@dataclass(frozen=True)
class Cracks:
    """What a mesh of the body shows (`health(mesh=True)`): whether it is `watertight`, how
    many mesh edges are `open` or `folded`, how many `crossings`, and the brep `edges` it
    cracks along."""

    watertight: bool
    open: int
    folded: int
    crossings: int
    edges: "tuple[int, ...]"


@dataclass(frozen=True)
class HealthReport:
    """What is wrong with a body, as plain data (`health`): the `tolerance` and `rounding`
    it judged at and the body's `extent`; the free edges, their wires, the features below
    the tolerance; the loose edges (`worst_loose` the farthest from any face); what sewing
    would do (`sew_pairs` joined, `sew_refused`, `sew_worst_gap`); and, if asked for with
    `mesh=True`, the mesh's `cracks`."""

    tolerance: float
    rounding: float
    extent: float
    free_edges: "tuple[FreeEdge, ...]"
    wires: "tuple[FreeWire, ...]"
    small: "tuple[SmallFeature, ...]"
    loose_edges: int
    worst_loose: float
    sew_pairs: int
    sew_refused: int
    sew_worst_gap: float
    cracks: "Cracks | None"
    _worst_gap: float = field(default=math.inf, init=False, repr=False)

    @property
    def worst_gap(self) -> float:
        """The widest gap between a free edge and its partner."""
        return self._worst_gap

    def wire_edges(self, wire: int) -> "tuple[FreeEdge, ...]":
        """The free edges of wire number `wire`, in order."""
        w = self.wires[wire]
        return self.free_edges[w.first:w.first + w.count]


_HEALTH_KINDS = ("short_edge", "collapsed_edge", "sliver_face", "tiny_face", "tiny_body", "small_hole")


def _health_report(counts, sizes, free_ids, free_sizes, wire_runs, wire_sizes, small_items, small_sizes,
                   crack_edges) -> HealthReport:
    """The flat rows of the health C ABI (or the wasm object) as a `HealthReport`."""
    none = 0xFFFFFFFF
    n = len(free_ids) // 6
    free = tuple(
        FreeEdge(int(free_ids[6 * i]), None if free_ids[6 * i + 1] == none else int(free_ids[6 * i + 1]),
                 int(free_ids[6 * i + 2]), int(free_ids[6 * i + 3]),
                 None if free_ids[6 * i + 4] == none else int(free_ids[6 * i + 4]), int(free_ids[6 * i + 5]),
                 float(free_sizes[2 * i]), float(free_sizes[2 * i + 1]))
        for i in range(n))
    wires = tuple(FreeWire(int(wire_runs[3 * i]), int(wire_runs[3 * i + 1]), bool(wire_runs[3 * i + 2]),
                           float(wire_sizes[2 * i]), float(wire_sizes[2 * i + 1]))
                  for i in range(len(wire_runs) // 3))
    small = tuple(SmallFeature(_HEALTH_KINDS[int(small_items[2 * i])], int(small_items[2 * i + 1]),
                               float(small_sizes[i])) for i in range(len(small_sizes)))
    cracks = None
    if counts[12] == 1:
        cracks = Cracks(bool(counts[13]), int(counts[14]), int(counts[15]), int(counts[16]),
                        tuple(int(e) for e in crack_edges))
    report = HealthReport(float(sizes[0]), float(sizes[1]), float(sizes[2]), free, wires, small,
                          int(counts[9]), float(sizes[4]), int(counts[10]), int(counts[11]), float(sizes[5]),
                          cracks)
    object.__setattr__(report, "_worst_gap", float(sizes[3]))
    return report


@dataclass(frozen=True)
class HealFix:
    """One small feature `heal` removed: its `kind` (as `SmallFeature.kind`), its `index`
    in the input (the edge, face or loop number `health` gave it), its `size`, and how far
    the vertex it merged `moved`."""

    kind: str
    index: int
    size: float
    moved: float


@dataclass(frozen=True)
class HealRefusal:
    """One small feature `heal` left, and why: `kind` and `index` as in `HealFix`; `why`
    is "would_empty_loop", "closed", "seam", "chain" (a chain wider than the tolerance),
    "neighbours_part" (a sliver's neighbours part), "uneven" (uneven sliver sides),
    "non_manifold", "has_holes", "body_guard" (the fix made the body's health worse),
    "toggled" (its kind switched off) or "unsupported"; `figure` the chain's width or the
    neighbours' gap, else 0."""

    kind: str
    index: int
    why: str
    figure: float


@dataclass(frozen=True)
class HealReport:
    """What `heal` did, as plain data: the `tolerance` it healed at, the furthest any trim
    `moved`, whether the body guard refused fixes (`guarded`), the `fixes` made and the
    features `refused`; and the body's health before and after at that tolerance -- its small
    features, free edges, whether it is closed, and its non-manifold edges."""

    tolerance: float
    moved: float
    guarded: bool
    fixes: "tuple[HealFix, ...]"
    refused: "tuple[HealRefusal, ...]"
    small_before: int
    small_after: int
    free_before: int
    free_after: int
    closed_before: bool
    closed_after: bool
    nonmanifold_before: int
    nonmanifold_after: int


_HEAL_WHYS = ("would_empty_loop", "closed", "seam", "chain", "neighbours_part", "uneven", "non_manifold",
              "has_holes", "body_guard", "toggled", "unsupported")


def _heal_report(counts, sizes, fix_items, fix_sizes, refused_items, refused_sizes) -> HealReport:
    """The flat rows of the heal C ABI (or the wasm object) as a `HealReport`."""
    fixes = tuple(HealFix(_HEALTH_KINDS[int(fix_items[2 * i])], int(fix_items[2 * i + 1]),
                          float(fix_sizes[2 * i]), float(fix_sizes[2 * i + 1]))
                  for i in range(len(fix_items) // 2))
    refused = tuple(HealRefusal(_HEALTH_KINDS[int(refused_items[3 * i])], int(refused_items[3 * i + 1]),
                                _HEAL_WHYS[int(refused_items[3 * i + 2])], float(refused_sizes[i]))
                    for i in range(len(refused_sizes)))
    return HealReport(float(sizes[0]), float(sizes[1]), bool(counts[2]), fixes, refused,
                      int(counts[3]), int(counts[4]), int(counts[5]), int(counts[6]),
                      bool(counts[7]), bool(counts[8]), int(counts[9]), int(counts[10]))


def _heal_flags(edges: bool, faces: bool, holes: bool) -> int:
    """`heal`'s switches as the C ABI's flag bits: 1 edges, 2 faces, 4 holes."""
    return (1 if edges else 0) | (2 if faces else 0) | (4 if holes else 0)


@dataclass(frozen=True)
class RecognizedFace:
    """One face `recognize` gave an analytic kind: its `face` number (unchanged), its `kind`
    ("plane", "cylinder", "cone", "sphere" or "torus"), and how far any sample of it lies from
    the analytic surface (`deviation`)."""

    face: int
    kind: str
    deviation: float


@dataclass(frozen=True)
class RecognizeRefusal:
    """One face `recognize` left free-form, and why: "no_kind" (no kind fits within the
    tolerance; `closest` the nearest kind's deviation), "mixed_normals", "parameter_trims"
    (a parameter trim cannot be lifted) or "too_few_samples" (`closest` `None`)."""

    face: int
    why: str
    closest: "float | None"


@dataclass(frozen=True)
class RecognizedEdge:
    """One edge whose curve `recognize` gave an analytic kind: its brep `edge` id (as
    `edge_tolerance` takes one), its `kind` ("line", "circle" or "ellipse"), and how far any
    point of the curve or the edge lies from the analytic curve (`deviation`)."""

    edge: int
    kind: str
    deviation: float


@dataclass(frozen=True)
class RecognizeReport:
    """What `recognize` did, as plain data: the `tolerance` it fitted to, the faces given an
    analytic kind and those `refused`, the edges given one, how many edges were left
    free-form (`edges_left`), and the worst deviation of a face and of an edge taken."""

    tolerance: float
    faces: "tuple[RecognizedFace, ...]"
    refused: "tuple[RecognizeRefusal, ...]"
    edges: "tuple[RecognizedEdge, ...]"
    edges_left: int
    worst_face: float
    worst_edge: float


_RECOGNIZE_FACE_KINDS = ("plane", "cylinder", "cone", "sphere", "torus")
_RECOGNIZE_EDGE_KINDS = ("line", "circle", "ellipse")
_RECOGNIZE_WHYS = ("no_kind", "mixed_normals", "parameter_trims", "too_few_samples")


def _recognize_report(counts, sizes, face_items, face_sizes, refused_items, refused_sizes, edge_items,
                      edge_sizes) -> RecognizeReport:
    """The flat rows of the recognition C ABI (or the wasm object) as a `RecognizeReport`:
    counts 10 u32 (faces per kind, faces left, edges per kind, edges left), sizes 3 f64
    (tolerance, worst face, worst edge), each row two u32 and one f64."""
    faces = tuple(RecognizedFace(int(face_items[2 * i]), _RECOGNIZE_FACE_KINDS[int(face_items[2 * i + 1])],
                                 float(face_sizes[i])) for i in range(len(face_sizes)))
    refused = tuple(RecognizeRefusal(int(refused_items[2 * i]), _RECOGNIZE_WHYS[int(refused_items[2 * i + 1])],
                                     None if math.isnan(float(refused_sizes[i])) else float(refused_sizes[i]))
                    for i in range(len(refused_sizes)))
    edges = tuple(RecognizedEdge(int(edge_items[2 * i]), _RECOGNIZE_EDGE_KINDS[int(edge_items[2 * i + 1])],
                                 float(edge_sizes[i])) for i in range(len(edge_sizes)))
    return RecognizeReport(float(sizes[0]), faces, refused, edges, int(counts[9]), float(sizes[1]), float(sizes[2]))


class Meshlet:
    """One meshlet, copied out: its arrays are yours."""

    __slots__ = ("index", "level", "group", "error", "vertex_count", "triangle_count",
                 "positions", "normals", "indices", "children")

    index: int
    level: int
    group: int
    error: float
    vertex_count: int
    triangle_count: int
    positions: NDArray[numpy.float32]
    normals: NDArray[numpy.float32]
    indices: NDArray[numpy.uint32]
    children: NDArray[numpy.uint32]

    def __init__(self, index: int, level: int, group: int, error: float, vertex_count: int, triangle_count: int,
                 positions: NDArray[numpy.float32], normals: NDArray[numpy.float32],
                 indices: NDArray[numpy.uint32], children: NDArray[numpy.uint32]):
        self.index = index
        self.level = level
        self.group = group
        self.error = error
        self.vertex_count = vertex_count
        self.triangle_count = triangle_count
        #: `(vertex_count, 3)` float32.
        self.positions = positions
        #: `(vertex_count, 3)` float32 (zeros where the mesh had none).
        self.normals = normals
        #: `(triangle_count * 3,)` uint32, into this meshlet's own vertices.
        self.indices = indices
        #: `(child_count,)` uint32: the finer meshlets below this one, for a levelled build.
        self.children = children

    def __repr__(self) -> str:
        return f"Meshlet(index={self.index}, level={self.level}, vertices={self.vertex_count}, triangles={self.triangle_count})"


class Meshlets:
    """A mesh split into meshlets, optionally with coarser levels above them, for a
    mesh-shader or meshlet-based renderer. Built from any mesh -- a `Node.mesh` or
    arrays of your own -- and owned by you: `free()` it, or use it as a context
    manager."""

    __slots__ = ("_pointer", "__weakref__")

    def __init__(self, pointer: int):
        self._pointer = pointer

    @staticmethod
    def build(positions: ArrayLike, normals: ArrayLike | None, indices: ArrayLike, max_triangles: int,
              max_vertices: int, levels: int = 0) -> Meshlets:
        """Split `positions` (three floats a vertex), `normals` (the same, or None) and
        `indices` (three a triangle) into meshlets of at most `max_triangles` and
        `max_vertices` each -- the consumer's own limits, with no default: Nanite
        takes 128/256, a mesh-shader pipeline 124/64. `levels` above 0 groups and
        simplifies each level into the next until one meshlet is left; `level(i)`
        and `meshlet(i).children` say which is which."""
        numpy = _numpy()
        if not (max_triangles > 0 and max_vertices > 0):
            raise CadaclysmError("meshlets: max_triangles and max_vertices are required")
        p = numpy.ascontiguousarray(positions, dtype=numpy.float32).reshape(-1)
        i = numpy.ascontiguousarray(indices, dtype=numpy.uint32).reshape(-1)
        n = None if normals is None else numpy.ascontiguousarray(normals, dtype=numpy.float32).reshape(-1)
        if p.size % 3 or i.size % 3:
            raise CadaclysmError("meshlets: positions must hold three floats a vertex and indices three a triangle")
        if n is not None and n.size != p.size:
            raise CadaclysmError("meshlets: normals must hold one per vertex, three floats each")
        pointer = _lib().cadaclysm_meshlets_build(
            p.ctypes.data_as(POINTER(c_float)),
            None if n is None else n.ctypes.data_as(POINTER(c_float)),
            p.size // 3,
            i.ctypes.data_as(POINTER(c_uint32)),
            i.size,
            max_triangles, max_vertices, levels,
        )
        if not pointer:
            raise CadaclysmError(_last_error() or "meshlets: build failed")
        return Meshlets(pointer)

    @property
    def _handle(self) -> int:
        if not self._pointer:
            raise CadaclysmError("meshlets: freed")
        return self._pointer

    @property
    def freed(self) -> bool:
        return not self._pointer

    def free(self) -> None:
        """Give the meshlets back. Idempotent."""
        pointer, self._pointer = self._pointer, None
        if pointer:
            _lib().cadaclysm_meshlets_free(pointer)

    def __enter__(self) -> "Meshlets":
        return self

    def __exit__(self, *_: object) -> None:
        self.free()

    def __del__(self) -> None:
        try:
            self.free()
        except Exception:  # noqa: BLE001 - the interpreter may be going down
            pass

    @property
    def count(self) -> int:
        """How many meshlets, every level counted."""
        return _lib().cadaclysm_meshlets_count(self._handle)

    def __len__(self) -> int:
        return self.count

    def triangle_count(self, i: int) -> int:
        return _lib().cadaclysm_meshlet_triangle_count(self._handle, i)

    def vertex_count(self, i: int) -> int:
        return _lib().cadaclysm_meshlet_vertex_count(self._handle, i)

    def level(self, i: int) -> int:
        """0 for a leaf over the mesh itself, higher for a simplified level above it."""
        return _lib().cadaclysm_meshlet_level(self._handle, i)

    def group(self, i: int) -> int:
        return _lib().cadaclysm_meshlet_group(self._handle, i)

    def error(self, i: int) -> float:
        """How far this meshlet's level moved the surface; zero at level 0."""
        return _lib().cadaclysm_meshlet_error(self._handle, i)

    def child_count(self, i: int) -> int:
        return _lib().cadaclysm_meshlet_child_count(self._handle, i)

    def meshlet(self, i: int) -> Meshlet:
        """One meshlet's arrays and numbers, copied out."""
        numpy = _numpy()
        library, handle = _lib(), self._handle
        vertex_count = library.cadaclysm_meshlet_vertex_count(handle, i)
        triangle_count = library.cadaclysm_meshlet_triangle_count(handle, i)
        child_count = library.cadaclysm_meshlet_child_count(handle, i)
        positions = numpy.zeros(vertex_count * 3, numpy.float32)
        normals = numpy.zeros(vertex_count * 3, numpy.float32)
        indices = numpy.zeros(triangle_count * 3, numpy.uint32)
        children = numpy.zeros(child_count, numpy.uint32)
        library.cadaclysm_meshlet_positions(handle, i, positions.ctypes.data_as(POINTER(c_float)))
        library.cadaclysm_meshlet_normals(handle, i, normals.ctypes.data_as(POINTER(c_float)))
        library.cadaclysm_meshlet_indices(handle, i, indices.ctypes.data_as(POINTER(c_uint32)))
        library.cadaclysm_meshlet_children(handle, i, children.ctypes.data_as(POINTER(c_uint32)))
        return Meshlet(
            i, library.cadaclysm_meshlet_level(handle, i), library.cadaclysm_meshlet_group(handle, i),
            library.cadaclysm_meshlet_error(handle, i), vertex_count, triangle_count,
            positions.reshape(vertex_count, 3), normals.reshape(vertex_count, 3), indices, children,
        )

    def __repr__(self) -> str:
        return "Meshlets(freed)" if self.freed else f"Meshlets(count={self.count})"


class FemEdge:
    """One B-rep edge of a FEM mesh: the chain of nodes along it, and where that
    chain breaks. Plain data, copied out of the handle.

    `nodes` are this mesh's node indices in order along the edge, its end
    vertices included; a closed edge repeats no node. **`runs` says where the
    chain breaks**: read `nodes[runs[i]:runs[i + 1]]` (the last run to the end)
    as one polyline and join nothing across a run boundary. The two ends either
    side of one are two points of the edge with no mesh edge between them -- a
    crack along the edge, or a stretch of it the mesher sampled on one face
    only. `(0,)` is the ordinary answer, and a caller reading `nodes` as one
    polyline without looking here silently jumps the gap.

    `faces` is `(face_a, face_b)` and `ends` is `(end_a, end_b)`, the second of
    each being `NONE` where there is none -- an open body's rim, or both ends at
    one vertex (a closed edge, a circle's rim, a full-turn seam). **`0` is a
    real face and a real vertex, not a sentinel.** Which end comes first is the
    first trim's direction and means nothing else: the pair bounds the edge, it
    does not orient it.

    `closed` where the nodes make one loop -- never where there is more than one
    run. `seam` where one face bounds the edge twice, a closed surface's seam
    rather than a real boundary; both `faces` are then that same face.

    `id` is **the body's own edge id**, not this mesh's edge index: `FemMesh.edges`
    is a densely renumbered subset of the body's edges, ascending by id, with every
    edge collapsed to a point left out, so edge 0 of a STEP body's mesh routinely
    has an `id` in the hundreds. Everything else that names an edge here means the
    index -- a `node_kind` of 1 read through `node_entity`, the third number of an
    `open_edges` or `folded_edges` row, and the `edge_<i>` physical group of
    `msh_text` -- and this is the one way back from any of them to the topology the
    file wrote.
    """

    __slots__ = ("id", "nodes", "runs", "faces", "ends", "closed", "seam")

    id: int
    nodes: tuple[int, ...]
    runs: tuple[int, ...]
    faces: tuple[int, int]
    ends: tuple[int, int]
    closed: bool
    seam: bool

    def __init__(self, id: int, nodes: tuple[int, ...], runs: tuple[int, ...], faces: tuple[int, int],  # noqa: A002
                 ends: tuple[int, int], closed: bool, seam: bool):
        #: The body's own B-rep edge id -- not this mesh's edge index.
        self.id = id
        #: This mesh's node indices, in order along the edge.
        self.nodes = nodes
        #: Where each connected run of `nodes` begins; `(0,)` for one chain.
        self.runs = runs
        #: `(face_a, face_b)`, the second `NONE` on a rim.
        self.faces = faces
        #: `(end_a, end_b)`, the second `NONE` where both ends are one vertex.
        self.ends = ends
        self.closed = closed
        self.seam = seam

    def __repr__(self) -> str:
        return (f"FemEdge(id={self.id}, nodes={len(self.nodes)}, runs={len(self.runs)}, "
                f"faces={self.faces}, ends={self.ends}, closed={self.closed}, seam={self.seam})")


class FemVertex:
    """One B-rep vertex of a FEM mesh: the node the mesh put there, if any, and
    where the topology says it is, if that is known. Plain data.

    `node` is the mesh node at this vertex, or `NONE` where the mesh has none
    there. **A sentinel here is ordinary, not a fault**: the analysis rebuilds a
    vertex wherever two trims meet, and a pole's polyline runs give a sphere 48
    of them where the mesh has 2 points, so a caller walking these skips the
    sentinel rather than treating it as a gap.

    `point` is where the vertex is, in the same space and under the same
    placement as `FemMesh.nodes` -- the file's own vertex rather than a mesh
    node, so the two can differ by the reader's rounding. **Meaningless unless
    `has_position`**: it is `(0.0, 0.0, 0.0)` then, which is a point no geometry
    has and which a solver would take for a node at the origin.
    """

    __slots__ = ("node", "point", "has_position")

    node: int
    point: tuple[float, float, float]
    has_position: bool

    def __init__(self, node: int, point: tuple[float, float, float], has_position: bool):
        self.node = node
        self.point = point
        self.has_position = has_position

    def __repr__(self) -> str:
        return f"FemVertex(node={self.node}, point={self.point}, has_position={self.has_position})"


class FemMesh:
    """One body meshed for a solver: nodes welded by bits, triangles wound
    outward, every node tagged with the lowest-dimension B-rep entity it lies on,
    and every crack reported rather than closed. Built by `Node.fem_mesh`, and
    **owned by you**: `free()` it, or use it as a context manager.

    A handle rather than a snapshot, and its big arrays are **read-only numpy
    views into the library's own memory**, exactly as `Node.mesh`'s are and for
    the same reason: a solver mesh is megabytes, and copying it to hand it over
    would cost that twice. Each array keeps *this object* alive through its
    `.base` -- not the scene, which does not own it and whose `close()` does not
    free it -- so a view cannot outlive the mesh by having merely dropped the
    last reference to it. What still dangles is a view kept past an explicit
    `free()`, or past the end of a `with` block; call `.copy()` on anything that
    must outlive the handle.

    numpy is imported the first time one of those arrays is asked for, as for
    `Node.mesh`. The flags, the counts, the quality figures, the edge and vertex
    records, the crack censuses and the `.msh` text need nothing outside the
    standard library.
    """

    __slots__ = ("_pointer", "_raw", "__weakref__")

    def __init__(self, pointer: int):
        self._pointer = pointer
        # Read once, here. Every pointer in the view is built with the handle and
        # good until it is freed (nothing in this ABI is built lazily), so asking
        # again per property would be one C call per array for the same answer.
        raw = _FemMeshView()
        if not _lib().cadaclysm_fem_mesh_view(pointer, ctypes.byref(raw)):
            why = _last_error() or "fem mesh view"
            self.free()
            raise CadaclysmError(why)
        self._raw = raw

    @property
    def _handle(self) -> int:
        if not self._pointer:
            raise CadaclysmError("fem mesh: freed")
        return self._pointer

    @property
    def _live(self) -> "_FemMeshView":
        """The view, the handle checked first: every pointer in it is the
        handle's, and a freed handle's point at nothing."""
        if not self._pointer:
            raise CadaclysmError("fem mesh: freed")
        return self._raw

    @property
    def freed(self) -> bool:
        return not self._pointer

    def free(self) -> None:
        """Give the mesh back, and with it every view taken from it. Idempotent."""
        pointer, self._pointer = getattr(self, "_pointer", None), None
        if pointer and _library is not None:
            _library.cadaclysm_fem_mesh_free(pointer)

    def __enter__(self) -> "FemMesh":
        return self

    def __exit__(self, *_: object) -> None:
        self.free()

    def __del__(self) -> None:
        try:
            self.free()
        except Exception:  # noqa: BLE001 - the interpreter may be going down
            pass

    # -- the flat arrays, borrowed (never null: a FemMesh has triangles, or was refused)

    @property
    def nodes(self) -> NDArray[numpy.float64]:
        """Every node's position, a read-only float64 `(node_count, 3)` view --
        placed, and in the space `Node.fem_mesh` and `from_mesh` describe."""
        raw = self._live
        return cast("NDArray[numpy.float64]", _view(self, raw.nodes, (raw.node_count, 3), "float64"))

    @property
    def triangles(self) -> NDArray[numpy.uint32]:
        """Three node indices a triangle, wound outward: a read-only uint32
        `(triangle_count, 3)` view."""
        raw = self._live
        return cast("NDArray[numpy.uint32]", _view(self, raw.triangles, (raw.triangle_count, 3), "uint32"))

    @property
    def triangle_face(self) -> NDArray[numpy.uint32]:
        """The brep face each triangle lies on, one per triangle: a read-only
        uint32 `(triangle_count,)` view into `range(face_count)`."""
        raw = self._live
        return cast("NDArray[numpy.uint32]", _view(self, raw.triangle_face, (raw.triangle_count,), "uint32"))

    @property
    def node_kind(self) -> NDArray[numpy.uint32]:
        """What each node lies on -- `0` a vertex, `1` an edge, `2` a face -- one
        per node, as a read-only uint32 view. Gmsh's own classification rule: the
        lowest-dimension entity the node lies on. `node_entity` says which one."""
        raw = self._live
        return cast("NDArray[numpy.uint32]", _view(self, raw.node_kind, (raw.node_count,), "uint32"))

    @property
    def node_entity(self) -> NDArray[numpy.uint32]:
        """Which vertex, edge or face each node lies on, by the matching
        `node_kind`: an index into `vertices`, into `edges`, or into the body's
        faces. One per node, a read-only uint32 view."""
        raw = self._live
        return cast("NDArray[numpy.uint32]", _view(self, raw.node_entity, (raw.node_count,), "uint32"))

    # -- the topology, copied out

    @property
    def face_count(self) -> int:
        """The body's faces; `triangle_face` and a `node_kind` of 2 index them."""
        return self._live.face_count

    @property
    def edges(self) -> "list[FemEdge]":
        """One `FemEdge` per B-rep edge, in the order a `node_kind` of 1 indexes
        them. Empty for a `from_mesh` body, which has no B-rep edges at all.

        **This list's own numbering, not the body's**: each `FemEdge.id` carries the
        body's own edge id."""
        library, handle, raw = _lib(), self._handle, _FemEdge()
        out = []
        for i in range(self._raw.edge_count):
            if not library.cadaclysm_fem_mesh_edge(handle, i, ctypes.byref(raw)):
                raise CadaclysmError(_last_error() or f"fem mesh edge {i}")
            out.append(FemEdge(
                raw.id,
                tuple(raw.nodes[j] for j in range(raw.node_count)),
                tuple(raw.runs[j] for j in range(raw.run_count)),
                (raw.face_a, raw.face_b),
                (raw.end_a, raw.end_b),
                bool(raw.closed),
                bool(raw.seam),
            ))
        return out

    @property
    def vertices(self) -> "list[FemVertex]":
        """One `FemVertex` per B-rep vertex, in the order a `node_kind` of 0
        indexes them. Empty for a `from_mesh` body."""
        library, handle, raw = _lib(), self._handle, _FemVertex()
        out = []
        for i in range(self._raw.vertex_count):
            if not library.cadaclysm_fem_mesh_vertex(handle, i, ctypes.byref(raw)):
                raise CadaclysmError(_last_error() or f"fem mesh vertex {i}")
            out.append(FemVertex(raw.node, tuple(raw.point), bool(raw.has_position)))
        return out

    # -- the crack census

    @property
    def open_edges(self) -> "list[tuple[int, int, int]]":
        """Every crack, as `(a, b, brep_edge)`: a directed mesh edge `(a, b)`
        with no `(b, a)`, and the B-rep edge both nodes lie on or `NONE` where
        they share none.

        **Empty unless the body's topology is closed -- for a B-rep body**, whose
        mesh is otherwise not asked about at all: such a body reports `watertight`
        False with this and `folded_edges` both empty, and *that trio together*
        says "not asked", not "nothing found".

        **A `from_mesh` body is the other case, and the opposite one.** A bare mesh
        carries no topology to say whether it ought to close, so its census always
        runs over the welded triangles: an open render mesh reports its cracks here
        with `watertight` False, a closed one reports `watertight` True, and an
        empty census there really does mean "nothing found"."""
        return self._census(_lib().cadaclysm_fem_mesh_open_edge,
                            self._live.open_edge_count, "open edge")

    @property
    def folded_edges(self) -> "list[tuple[int, int, int]]":
        """Every fold, as `open_edges` reports a crack: a directed mesh edge used
        by more than one triangle.

        **A body can be folded without being open**, and the closure census's own
        pinned rows are folds rather than open cracks -- a solid no thicker than a
        line leaves no hole for an open edge to find. A caller that checks only
        `open_edges` calls such a body sound."""
        return self._census(_lib().cadaclysm_fem_mesh_folded_edge,
                            self._live.folded_edge_count, "folded edge")

    @property
    def crossings(self) -> "list[tuple[int, int]]":
        """Every pair of triangles that pass through each other, as `(a, b)` with `a < b`,
        sorted: an edge of one through the other's interior. Their B-rep faces are
        `triangle_face[a]` and `triangle_face[b]`.

        **Computed for every body, open or closed.** The census `watertight`,
        `open_edges` and `folded_edges` report is topological and cannot see a surface
        passing through itself; a mesh is ready for a volume mesher when it is
        `watertight` **and** this is empty -- Gmsh refuses one that crosses. A copy."""
        handle = self._handle
        count = _lib().cadaclysm_fem_mesh_crossing_count(handle)
        a, b = c_uint32(), c_uint32()
        out = []
        for i in range(count):
            if not _lib().cadaclysm_fem_mesh_crossing(handle, i, ctypes.byref(a), ctypes.byref(b)):
                raise CadaclysmError(_last_error() or f"fem mesh crossing {i}")
            out.append((a.value, b.value))
        return out

    def _census(self, call: Any, count: int, what: str) -> "list[tuple[int, int, int]]":
        """One flattened census, row by row: the shape `open_edges` and
        `folded_edges` share, so the two cannot drift."""
        handle = self._handle
        a, b, edge = c_uint32(), c_uint32(), c_uint32()
        out = []
        for i in range(count):
            if not call(handle, i, ctypes.byref(a), ctypes.byref(b), ctypes.byref(edge)):
                raise CadaclysmError(_last_error() or f"fem mesh {what} {i}")
            out.append((a.value, b.value, edge.value))
        return out

    # -- the summary

    @property
    def watertight(self) -> bool:
        """The welded mesh closes -- and, for a B-rep body, so does the topology
        behind it. **False for every B-rep body whose topology is not closed**,
        whose mesh is then not asked about at all.

        A `from_mesh` body has no topology to ask of, so this says only that its
        triangles close: a closed render mesh reports True with no topology behind
        it at all. `from_mesh` is which of the two you are holding, and `open_edges`
        says what an empty census beside each does and does not mean."""
        return bool(self._live.watertight)

    @property
    def from_mesh(self) -> bool:
        """This came from the scene's own mesh rather than from a brep: one face,
        every node on face 0, no edges and no vertices.

        **It is also which space the mesh is in.** A B-rep body's FEM mesh is in
        the **file's own units and axes**, whatever `Convention` the scene was
        opened with, because it is taken off the brep -- and a brep is in the
        file's own space for the reason `Brep` gives: a convention converts what
        is drawn, and converting a brep would mean rebuilding it. A node with no
        brep falls back to the scene's mesh, which *is* converted, so it comes
        back **in the scene's convention**, wound counter-clockwise about the
        outward normal even where the convention winds the other way.

        Under a non-NATIVE convention those are two different spaces, so a caller
        mixing these nodes with `Node.transform` on a Y-up scene gets a rotated
        part unless it reads this flag.

        **It is also which contract `watertight`, `open_edges` and `folded_edges`
        are reporting under.** A bare mesh has no topology to ask of, so its census
        always runs and speaks from the triangles alone, where a B-rep body's runs
        only if its topology claims to close. Read `open_edges`."""
        return bool(self._live.from_mesh)

    @property
    def min_angle(self) -> float:
        """The smallest interior angle of any triangle, in radians."""
        return self._live.min_angle

    @property
    def worst_triangle(self) -> int:
        """The triangle with that angle: an index into `triangles`."""
        return self._live.worst_triangle

    @property
    def longest_edge(self) -> float:
        """The longest triangle edge, placed.

        **The figure to check against `Node.fem_mesh`'s `max_size`, and the only
        one that says what the mesh actually is**: `max_size` bounds the boundary
        segments and merely targets the interior, and one small enough to hit the
        mesher's own piece and station ceilings is not honoured at all."""
        return self._live.longest_edge

    # -- out

    def msh_text(self) -> str:
        """The mesh as Gmsh 4.1 ASCII `.msh` text: an entity per B-rep vertex,
        edge and face, a volume where the body closes, and a physical group
        naming each.

        **The library's text is borrowed from this handle** and replaced by the
        next call on it -- this ABI's convention, and the opposite of the kernel
        library's, where `cadaclysm_blacksmith_fem_mesh_msh_text` hands over an
        owned string to free. Nothing here has to free anything either way:
        ctypes copies a `char *` into Python on the way out, so what comes back
        is a `str` of your own that outlives the handle.

        **No unlicensed notice is printed here.** `Node.fem_mesh` gave it once
        when the mesh was built, and this ABI deliberately does not repeat it on
        either `.msh` call -- where the kernel library notices on both of its
        writers and *not* on its constructor. Each matches its own siblings, so
        moving the call to look like the other side would break a convention.

        Raises `CadaclysmError` for a mesh the writer refuses, naming the field
        it cannot honour, and for a freed handle."""
        raw = _lib().cadaclysm_fem_mesh_msh_text(self._handle)
        if not raw:
            raise CadaclysmError(_last_error() or "msh text")
        return _text(raw)

    def save_msh(self, path: str | os.PathLike[str]) -> None:
        """`msh_text()` written to `path` by the library itself: the same bytes
        from the same writer, straight to the file rather than through the
        borrowed slot, so a `msh_text()` call on this handle from another thread
        cannot free the text under the write.

        Raises `CadaclysmError` for a mesh the writer refuses or a file it cannot
        write, naming the path. No notice here either; see `msh_text`."""
        if not _lib().cadaclysm_fem_mesh_save_msh(self._handle, str(path).encode()):
            raise CadaclysmError(_last_error() or f"could not write {path}")

    def __repr__(self) -> str:
        if self.freed:
            return "FemMesh(freed)"
        raw = self._raw
        return (f"FemMesh(nodes={raw.node_count}, triangles={raw.triangle_count}, "
                f"watertight={bool(raw.watertight)}, from_mesh={bool(raw.from_mesh)})")


class Node:
    """One node of the document: an assembly, a shape, a placement.

    A handle rather than a snapshot — every property below asks the scene when
    you ask it, so nothing here goes stale and nothing is read that a caller
    never looks at. That matters: `bounds` and `mesh` *build* the geometry, and
    a tree of ten thousand nodes should cost ten thousand names, not ten
    thousand tessellations.
    """

    __slots__ = ("scene", "index")

    scene: Scene
    index: int

    def __init__(self, scene: "Scene", index: int):
        self.scene = scene
        self.index = index

    # Identity is the pair, so a node from one lookup equals the same node from
    # another and can key a dict of, say, what the viewer has uploaded.
    def __eq__(self, other: object) -> bool:
        return (
            isinstance(other, Node)
            and other.index == self.index
            and other.scene is self.scene
        )

    def __hash__(self) -> int:
        return hash((id(self.scene), self.index))

    def __repr__(self) -> str:
        return f"<Node {self.index} {self.name or self.kind or '?'}>"

    @property
    def name(self) -> str:
        return _text(_lib().cadaclysm_node_name(self.scene._handle, self.index))

    @property
    def id(self) -> str:
        """What the file calls it — a STEP `#N`, an IFC GlobalId, a Rhino UUID.

        Text rather than a number because that is what the formats carry: a
        22-character GlobalId does not fit in an integer.
        """
        return _text(_lib().cadaclysm_node_id(self.scene._handle, self.index))

    @property
    def kind(self) -> str:
        """What the file calls it — an IFC type, an openNURBS class, a shape kind."""
        return _text(_lib().cadaclysm_node_kind(self.scene._handle, self.index))

    @property
    def visible(self) -> bool:
        """Whether the file says to show this when it is opened.

        **The file's opening state, and not inherited.** A Rhino layer is a node of
        its own carrying its own switch, and its members carry theirs; hiding a
        subtree means walking it. `visible_now` does that walk.

        `True` where the format says nothing, which is most of them -- so a `False`
        is always something the file actually said.
        """
        return bool(_lib().cadaclysm_node_visible(self.scene._handle, self.index))

    @property
    def visible_now(self) -> bool:
        """`visible`, but with every ancestor consulted.

        A layer switched off hides what hangs under it however the members' own
        switches are set, which is what Rhino shows and what `visible` alone does
        not say.
        """
        node = self
        while node is not None:
            if not node.visible:
                return False
            node = node.parent
        return True

    @property
    def locked(self) -> bool:
        """Whether the file says this cannot be selected or edited.

        Rhino's idea, so it rides as a property rather than a field: an object is
        locked by its own flag or by its layer's, and the reader has already
        combined the two. Formats without the concept answer `False`.

        Locking is not hiding. A locked thing is drawn exactly as any other and only
        refuses to be picked.
        """
        for attribute in self.attributes:
            if attribute.name == "Locked":
                return bool(attribute.value)
        return False

    @property
    def label(self) -> str:
        """Something to put in a tree row: the name, else the kind, else `#index`."""
        return self.name or self.kind or f"#{self.index}"

    @property
    def depth(self) -> int:
        """How far down the tree it sits, a root being zero. For indenting."""
        return _lib().cadaclysm_node_depth(self.scene._handle, self.index)

    @property
    def generator(self) -> str:
        """What its geometry was before it was triangles — `brep`, `mesh`, `csg`.

        Empty for a node that draws nothing, there being no geometry to have
        come from anything.
        """
        return _text(_lib().cadaclysm_node_generator(self.scene._handle, self.index))

    @property
    def parent(self) -> "Node | None":
        """The node containing this one, or None for a root."""
        return self.scene._node_or_none(
            _lib().cadaclysm_node_parent(self.scene._handle, self.index)
        )

    @property
    def children(self) -> "list[Node]":
        library, handle = _lib(), self.scene._handle
        count = library.cadaclysm_node_child_count(handle, self.index)
        return [
            Node(self.scene, library.cadaclysm_node_child(handle, self.index, i))
            for i in range(count)
        ]

    @property
    def instance_of(self) -> "Node | None":
        """The node whose geometry this one is a placement of, or None.

        The point of meshes coming over in their own frame: a shell placed
        seventy-four times is one mesh and seventy-four transforms, and this is
        how a caller knows to upload the buffer once.
        """
        return self.scene._node_or_none(
            _lib().cadaclysm_node_instance_of(self.scene._handle, self.index)
        )

    @property
    def select_as(self) -> "Node":
        """What a click on this node's geometry should select — itself, usually.

        A format that hangs geometry on a child of the object it belongs to
        (IFC: a representation item under its product) points the child back at
        the object.
        """
        chosen = _lib().cadaclysm_node_select_as(self.scene._handle, self.index)
        return self if chosen == NONE else Node(self.scene, chosen)

    @property
    def attributes(self) -> "list[Attribute]":
        """Everything the file said about this node."""
        library, handle = _lib(), self.scene._handle
        count = library.cadaclysm_node_attribute_count(handle, self.index)
        out = []
        for i in range(count):
            attribute = _attribute(library.cadaclysm_node_attribute(handle, self.index, i))
            if attribute is not None:
                out.append(attribute)
        return out

    @property
    def can_mesh(self) -> bool:
        """Whether this node is drawn — whether it has geometry of its own to show.

        Asks for nothing to be built. Most nodes of a model are structure — an
        assembly, a storey, a layer — and answer False.
        """
        return _lib().cadaclysm_node_can_mesh(self.scene._handle, self.index)

    def save_mesh(self, path: str | os.PathLike[str], fmt: str = "stl") -> None:
        """Write this node's mesh to `path` in `fmt`.

        `fmt` is one of `mesh_formats()`. Raises `CadaclysmError` if the node
        draws nothing, which most of them do -- an assembly, a storey, a layer
        -- or if the format is not one the library writes. Ask `can_mesh` first
        if a menu should grey the row out rather than let the click fail.

        The mesh written is this node's own, where it is defined and without its
        placement, so a node instanced six times writes one file wherever it is
        asked from.
        """
        ok = _lib().cadaclysm_node_save_mesh(
            self.scene._handle, self.index, str(path).encode(), fmt.encode()
        )
        if not ok:
            raise CadaclysmError(_last_error() or f"could not write {path}")

    @property
    def material(self) -> "Material | None":
        """This part's PBR material (a glTF primitive's), or None -- every part of every
        other format. Its own, else its shape's, as `colour` resolves."""
        out = _Material()
        if not _lib().cadaclysm_node_material(self.scene._handle, self.index, ctypes.byref(out)):
            return None
        return Material(out)

    @property
    def colour(self) -> tuple[float, float, float, float] | None:
        """`(r, g, b, a)` if the file gave one, else None.

        None rather than a default: most STEP files carry no colour at all, and
        the honest answer lets the caller use its own.
        """
        rgba = (c_float * 4)()
        if not _lib().cadaclysm_node_color(self.scene._handle, self.index, rgba):
            return None
        return cast("tuple[float, float, float, float]", tuple(float(v) for v in rgba))

    @property
    def transform(self) -> NDArray[numpy.float64]:
        """Where this node's geometry sits, as a 4x4 float64 numpy array.

        The ABI writes it column-major, as OpenGL and every engine do; this
        transposes it into the row-major convention numpy and the textbooks
        use, so `M[:3, :3]` is the rotation and scale block and `M[:3, 3]` is
        the offset. Feeding it back to a GL uniform therefore wants
        `M.T.astype("f4")` — or the ABI's own order, which `raw_transform`
        keeps.

        Doubles, while the mesh is floats, on purpose: a building at UTM
        coordinates baked into f32 world positions loses millimetres, where an
        f32 mesh about its own origin under an f64 transform does not.
        """
        return _transform_matrix(self.raw_transform)

    @property
    def raw_transform(self) -> tuple[float, ...]:
        """The same matrix in the ABI's own column-major order, as 16 floats."""
        out = (c_double * 16)()
        _lib().cadaclysm_node_transform(self.scene._handle, self.index, out)
        return tuple(out)

    @property
    def bounds(self) -> Bounds:
        """The extent of the geometry this node draws, **in that geometry's own frame**.

        Builds the geometry if it has not been built. Carry it through
        `transform` for world coordinates, exactly as with the mesh it bounds.
        """
        raw = _lib().cadaclysm_node_bounds(self.scene._handle, self.index)
        return Bounds(raw.min, raw.max)

    @property
    def bounds64(self) -> Bounds:
        """`bounds` in float64: exact far from the origin, where float32 is not."""
        raw = _lib().cadaclysm_node_bounds64(self.scene._handle, self.index)
        return Bounds(raw.min, raw.max)

    @property
    def mesh(self) -> Mesh:
        """Its triangles, in their own frame, built now if they have not been.

        Where the node instances another these are the instanced node's
        triangles in the instanced node's frame, so two occurrences of one
        shape hand back the *same* arrays and two different transforms. Read
        the module docstring on what these views may not outlive.
        """
        return self._mesh_of(_lib().cadaclysm_node_mesh(self.scene._handle, self.index))

    @property
    def lightmap_uvs(self) -> NDArray[numpy.float32] | None:
        """`(vertex_count, 2)` float32 in 0..1, aligned with `mesh`'s vertices, or None.

        Present only when the scene was opened with `lightmap_resolution` and this
        node's mesh came from a B-rep. A view into the scene, like `mesh`'s arrays.
        None for a B-rep body means its charts did not fit at that resolution.
        """
        count = c_uint32(0)
        ptr = _lib().cadaclysm_node_mesh_lightmap_uvs(self.scene._handle, self.index, ctypes.byref(count))
        if not ptr or count.value == 0:
            return None
        return _view(self.scene, ptr, (count.value, 2), "float32")

    @property
    def mesh64(self) -> Mesh:
        """`mesh` in float64: the document's own mesh, lent (the float32 one is this
        narrowed) -- the same indices, for a caller using the mesh as geometry. **A
        `Scene.forget_meshes()` invalidates these views**; ask again after one. The
        `Mesh` is stamped with the scene's forget count, so reading one of its arrays
        after a forget raises `CadaclysmError` ("stale view") rather than reading freed
        memory -- an array already taken out of it before the forget is not caught."""
        forgets = self.scene._forgets
        lent = self._mesh_of(_lib().cadaclysm_node_mesh64(self.scene._handle, self.index), "float64")
        return _LentMesh(self.scene, forgets, lent)

    def _mesh_of(self, raw: Any, real: str = "float32") -> Mesh:
        n = raw.vertex_count
        return Mesh(
            _view(self.scene, raw.positions, (n, 3), real),
            _view(self.scene, raw.normals, (n, 3), real),
            # Two floats a vertex, not three: `uvs` holds `vertex_count * 2`.
            _view(self.scene, raw.uvs, (n, 2), real),
            # Four floats a vertex: `colors` holds `vertex_count * 4`, RGBA -- always float32.
            _view(self.scene, raw.colors, (n, 4), "float32"),
            _view(self.scene, raw.indices, (raw.index_count,), "uint32"),
            n,
            raw.index_count,
        )

    def mesh_lod(self, level: int) -> Mesh:
        """Its triangles at a coarser level of detail: 0 is `mesh` itself, 1 up to
        `lod_levels()` are each about a quarter of the triangles of the one before,
        and past that is empty. **Every level shares the level-0 vertices** -- the
        same `positions` and `vertex_count`, only `indices` differs -- so a caller
        uploads the vertices once and switches level by drawing a different index
        range. Simplifying costs about what meshing did, once per node."""
        return self._mesh_of(_lib().cadaclysm_node_mesh_lod(self.scene._handle, self.index, level))

    def lod_error(self, level: int) -> float:
        """How far `mesh_lod(level)` moved the surface, in the scene's units --
        what to pick a level by against the pixel size on screen. Zero at level 0."""
        return _lib().cadaclysm_node_lod_error(self.scene._handle, self.index, level)

    def fem_mesh(self, tolerance: float = 0.01, max_size: float = 0.0,
                 placement: Iterable[float] | None = None) -> FemMesh:
        """This node's body meshed for a solver, as a `FemMesh`: nodes welded by
        bits, triangles wound outward, each node tagged with the lowest-dimension
        B-rep entity it lies on, and every crack reported rather than closed.

        `tolerance` is the chordal tolerance in model units, finite and above
        zero, and **it alone governs how closely the mesh follows the geometry**.
        `max_size` is a size ceiling, finite and zero or more, `0` being no ceiling
        (curvature alone): **it bounds the boundary and targets the interior**,
        which is not a longest-element-edge guarantee. It adds boundary nodes
        without refining boundary geometry, and `FemMesh.longest_edge` is what the
        mesh actually came to -- the figure to check against it.

        Those two defaults are `FemOptions::default()`'s own, restated here so
        that the signature says what a caller gets. The library's struct is still
        filled by `cadaclysm_fem_options_init` first, so a field added to it later
        defaults without this line being touched; only these two are overwritten.
        `cadaclysm_blacksmith.py`'s `Solid.fem_mesh` restates the same pair, and
        has to -- the wasm kernel has no options-init export to ask.

        `placement` is 16 numbers, column-major, as `bounds_placed` takes them
        (None for the identity), applied in float64 throughout. The kernel
        library's `Solid.fem_mesh` takes **twelve** instead -- origin, x, y, z --
        so a caller moving between the two reformats the placement.

        **The space is the body's, not the scene's, for a B-rep -- and the scene's
        for a mesh**, which `FemMesh.from_mesh` is the flag for; read it there,
        because under a non-NATIVE convention the two are different spaces.

        Meshed in the part's own frame and following the hop from an instance to
        the shape it draws that `mesh` follows, so a node instanced six times
        meshes once, where it is defined.

        **A cracked body is not a failure**: it comes back with `watertight`
        False and its cracks in `open_edges` / `folded_edges`, and nothing is
        welded shut to make it look sound. Raises `CadaclysmError` for a tolerance
        or size the mesher refuses, a placement that is not 16 numbers or is not
        finite and invertible, a node with neither a brep nor a mesh (an assembly,
        a storey, a layer, an empty definition, a curve), and a body that meshes
        to no triangles at all.

        Prints the unlicensed notice once, here, and not again on either of
        `FemMesh`'s `.msh` calls."""
        values = None if placement is None else [float(v) for v in placement]
        if values is not None and len(values) != 16:
            raise CadaclysmError(f"fem_mesh: a placement is 16 numbers, not {len(values)}")
        matrix = None if values is None else (c_double * 16)(*values)
        options = _FemOptions()
        # `init` writes `sizeof(CadaclysmFemOptions)` bytes as the *library* knows
        # that type, into the struct `_FemOptions` declares -- which is why
        # `tests/bindings.rs` pins the two field for field. `size` is then set to
        # this header's own sizeof, which is what the growth rule asks of a caller.
        _lib().cadaclysm_fem_options_init(ctypes.byref(options))
        options.size = ctypes.sizeof(_FemOptions)
        options.tolerance, options.max_size = float(tolerance), float(max_size)
        pointer = _lib().cadaclysm_node_fem_mesh(
            self.scene._handle, self.index, matrix, ctypes.byref(options)
        )
        if not pointer:
            raise CadaclysmError(_last_error() or "fem_mesh")
        return FemMesh(pointer)

    @property
    def surfaces(self) -> Surfaces:
        """Its faces as surfaces and trim loops, where the reader built them.

        The parametric product: each face is the surface it sits on plus the loops that
        cut it, both in that surface's own (u, v). Nothing here was meshed, and nothing
        here costs `Node.mesh` anything -- a body carries both descriptions and builds
        whichever is asked for, so a document can be looked at either way, or both, with
        no decision taken when it was opened. Empty where the reader has no parametric
        read of this body (a tessellated face set, a boolean) or of this format.
        """
        import numpy as np

        raw = _lib().cadaclysm_node_surfaces(self.scene._handle, self.index)
        if not raw.face_count:
            return Surfaces([])
        loops = cast("NDArray[numpy.uint32]", _view(self.scene, raw.loops, (raw.loop_count, 2), "uint32"))
        points = cast("NDArray[numpy.float32]", _view(self.scene, raw.points, (raw.point_count, 2), "float32"))
        profiles = cast("NDArray[numpy.float32]",
                        _view(self.scene, raw.profiles, (raw.profile_count, 4), "float32"))
        nurbs = cast("NDArray[numpy.float32]", _view(self.scene, raw.nurbs, (raw.nurbs_count,), "float32"))

        out = []
        for i in range(raw.face_count):
            f = raw.faces[i]
            rings = []
            for k in range(f.loop_count):
                start, length = loops[f.loop_start + k]
                rings.append(points[start:start + length])
            out.append(Face(
                kind=f.kind,
                reversed=bool(f.reversed),
                transposed=bool(f.transposed),
                origin=np.array(f.origin[:3]),
                ax=np.array(f.ax[:3]),
                ay=np.array(f.ay[:3]),
                az=np.array(f.az[:3]),
                domain=np.array(f.domain[:]),
                scalars=np.array(f.scalars[:]),
                loops=rings,
                profile=profiles[f.profile_start:f.profile_start + f.profile_count],
                profile2=profiles[f.profile2_start:f.profile2_start + f.profile2_count],
                nurbs=nurbs[f.nurbs_start:f.nurbs_start + f.nurbs_count],
            ))
        return Surfaces(out)

    @property
    def brep(self) -> "Brep | None":
        """Its exact B-rep, for `cadaclysm_blacksmith.Solid.from_node` to operate on,
        or `None` where it has none (a mesh, a curve, a CSG body, an open OpenSCAD polyhedron, or an OpenSCAD file read without the kernel). Shared with the scene, not copied; see `Brep`."""
        pointer = _lib().cadaclysm_node_brep(self.scene._handle, self.index)
        return Brep(pointer) if pointer else None

    @property
    def edges(self) -> Polylines:
        """Its feature edges, as polylines to draw an overlay from."""
        return self._polylines(_lib().cadaclysm_node_edges)

    @property
    def edge_colours(self) -> list[tuple[float, float, float, float] | None]:
        """One RGBA per polyline of `edges`, `None` for an edge the file does not style;
        empty when nothing is styled."""
        return self._edge_colours(_lib().cadaclysm_node_edge_colors)

    @property
    def surface_edge_colours(self) -> list[tuple[float, float, float, float] | None]:
        """`edge_colours` for `surface_edges`."""
        return self._edge_colours(_lib().cadaclysm_node_surface_edge_colors)

    def _edge_colours(self, fn: Any) -> list[tuple[float, float, float, float] | None]:
        raw = fn(self.scene._handle, self.index)
        if not raw.rgba or not raw.count:
            return []
        flat = raw.rgba[: raw.count * 4]
        return [None if flat[4 * i + 3] < 0 else tuple(flat[4 * i: 4 * i + 4]) for i in range(raw.count)]

    @property
    def curves(self) -> Polylines:
        """Its free curves, as polylines. A 2D drawing is all of these."""
        return self._polylines(_lib().cadaclysm_node_curves)

    @property
    def isocurves(self) -> Polylines:
        """Its interior surface lines, as polylines.

        Distinct from `edges`: those bound the faces, these rule across them, so
        a curved face reads as curved rather than as a flat patch. A flat face
        still yields its outline here rather than nothing, which is why the two
        can overlap.
        """
        return self._polylines(_lib().cadaclysm_node_isocurves)

    def _polylines(self, function: Any) -> Polylines:
        raw = function(self.scene._handle, self.index)
        return Polylines(
            _view(self.scene, raw.positions, (raw.vertex_count, 3), "float32"),
            _view(self.scene, raw.counts, (raw.polyline_count,), "uint32"),
            raw.polyline_count,
            raw.vertex_count,
        )

    @property
    def edge_beziers(self) -> Beziers:
        """Its feature edges as cubic Bézier curves -- exact where the file's curves
        were, where `edges` is their chords. Builds the geometry if needed."""
        return self._beziers(_lib().cadaclysm_node_edge_beziers)

    @property
    def curve_beziers(self) -> Beziers:
        """Its free curves as cubic Béziers; see `edge_beziers`."""
        return self._beziers(_lib().cadaclysm_node_curve_beziers)

    @property
    def isocurve_beziers(self) -> Beziers:
        """Its isocurves as cubic Béziers; see `edge_beziers`."""
        return self._beziers(_lib().cadaclysm_node_isocurve_beziers)

    @property
    def edge_beziers64(self) -> Beziers:
        """`edge_beziers` in float64, kept beside the float Béziers: a forget leaves it valid, unlike `mesh64`."""
        return self._beziers(_lib().cadaclysm_node_edge_beziers64, "float64")

    @property
    def curve_beziers64(self) -> Beziers:
        """`curve_beziers` in float64; see `edge_beziers64`."""
        return self._beziers(_lib().cadaclysm_node_curve_beziers64, "float64")

    @property
    def isocurve_beziers64(self) -> Beziers:
        """`isocurve_beziers` in float64; see `edge_beziers64`."""
        return self._beziers(_lib().cadaclysm_node_isocurve_beziers64, "float64")

    def _beziers(self, function: Any, real: str = "float32") -> Beziers:
        raw = function(self.scene._handle, self.index)
        return Beziers(
            _view(self.scene, raw.points, (raw.count, 4, 3), real),
            _view(self.scene, raw.weights, (raw.count, 4), real),
            raw.count,
        )

    def silhouette_beziers(self, **words: Unpack[_SvgWords]) -> Beziers:
        """This node's silhouette from the camera the keywords describe -- where
        its surfaces turn away from the eye, which no edge of it lies on.

        `svg`'s own camera words: `view`, `az`, `el`, `up`, `fov`, and `size` and
        `tolerance`, which matter here -- the library reads the tolerance as a
        fraction of the page, `tolerance / size[0]`. `margin`, `stroke`,
        `width` and `background` do not change the curves, and neither do the
        line-set words (`edges`, `curves`, `isocurves`, `polylines`,
        `silhouettes`): none of them is read.

        **The arrays are copies, unlike every other `Beziers` here.** The
        library keeps one silhouette slot per scene and the next silhouette call
        on this scene overwrites it, which is a far shorter life than the views
        `edge_beziers` and its twins hand out (those last as long as the scene).
        Copying is what makes the obvious code safe on one thread:

            first = node.silhouette_beziers(view="iso")
            second = node.silhouette_beziers(view="front")   # replaces the slot `first` borrowed

        `first` still holds its own numbers afterwards. The same goes for
        collecting the silhouettes of several nodes in a loop.

        Threads are another matter: ctypes releases the GIL during the call, so
        a second thread asking the same scene can refill the slot while the
        first is still copying out of it. As the library documents, callers
        sharing a scene across threads must serialise their silhouette calls.

        Do not turn this back into a `_view` call. `ValueError` on a `view`
        name that is not one of the viewer's; `CadaclysmError` on any other
        refused option, a body with no measurable geometry, or a node that
        holds no shape of its own (a container above the parts: `bounds` is all
        zeros there); a falsey `Beziers` with `count` 0 where the body simply
        has no silhouette.
        """
        # This wrapper's `_svg_options` takes the scene's default `up` first --
        # `_svg_options(default_up, *, view="iso", ...)` -- exactly as `svg` calls
        # it. It is NOT the kernel wrapper's same-named helper, which takes only
        # keywords.
        options = _svg_options(self.scene._default_up(), **words)
        raw = _lib().cadaclysm_node_silhouette_beziers(self.scene._handle, self.index, ctypes.byref(options))
        if not raw.points or raw.count == 0:
            # The call clears the thread's error at entry (the ABI says so), and
            # the empty answer sets none: a reason here is this call's own
            # refusal, none is the empty answer.
            message = _last_error()
            if message:
                raise CadaclysmError(message)
            return Beziers(None, None, 0)
        points = _view(self.scene, raw.points, (raw.count, 4, 3), "float64")
        weights = _view(self.scene, raw.weights, (raw.count, 4), "float64")
        # Copied here, not handed out: see the doc comment.
        return Beziers(points.copy(), weights.copy(), raw.count)

    def collision(self, hull_budget: int = 0) -> "Collision | None":
        """The collision body for what this node draws, building its mesh if it is
        not built. `hull_budget` is the most triangles a hull may have; 0 asks for
        the Unity limit (255) and is not clamped to it. `None` for a node that draws
        nothing. Cached per node and budget, so asking twice costs one fit."""
        out = _Collision()
        out.size = ctypes.sizeof(_Collision)
        if not _lib().cadaclysm_node_collision(self.scene._handle, self.index, hull_budget, ctypes.byref(out)):
            return None
        return Collision(out)

    def collision_hull(self, hull_budget: int = 0) -> CollisionHull:
        """The convex hull `collision` counted, as triangles for the physics engine.
        Empty for a node that draws nothing. Views into the scene, good until it closes or
        this node is asked for a different `hull_budget`, which refits and frees them."""
        raw = _lib().cadaclysm_node_collision_hull(self.scene._handle, self.index, hull_budget)
        return CollisionHull(
            _view(self.scene, raw.positions, (raw.vertex_count, 3), "float32"),
            _view(self.scene, raw.indices, (raw.index_count,), "uint32"),
            raw.vertex_count,
            raw.index_count,
        )

    # -- the surface path: for a renderer drawing exact surfaces, never triangles --

    def bounds_placed(self, placement: Iterable[float] | None = None) -> Bounds:
        """The box of what this node draws **under a placement**, for a part drawn
        from its surfaces: every sample is carried through the document's convention
        and then `placement` (16 numbers, column-major, as `Placement.raw_transform`;
        None for the identity) before it is boxed. Tighter than placing the corners of
        `bounds`: the box of a rotated box is bigger than the box of the rotated
        points. All zeros for a part with no surfaces."""
        values = None if placement is None else [float(v) for v in placement]
        if values is not None and len(values) != 16:
            raise CadaclysmError(f"bounds_placed: a placement is 16 numbers, not {len(values)}")
        matrix = None if values is None else (c_double * 16)(*values)
        raw = _lib().cadaclysm_node_bounds_placed(self.scene._handle, self.index, matrix)
        return Bounds(raw.min, raw.max)

    def bounds_placed64(self, placement: Iterable[float] | None = None) -> Bounds:
        """`bounds_placed` in float64; see `bounds64`."""
        values = None if placement is None else [float(v) for v in placement]
        if values is not None and len(values) != 16:
            raise CadaclysmError(f"bounds_placed64: a placement is 16 numbers, not {len(values)}")
        matrix = None if values is None else (c_double * 16)(*values)
        raw = _lib().cadaclysm_node_bounds_placed64(self.scene._handle, self.index, matrix)
        return Bounds(raw.min, raw.max)

    @property
    def is_meshed(self) -> bool:
        """Whether its mesh has been built and is held -- by `Scene.realize_all`, by an
        ask for it, or by anything else that needed it. A renderer drawing the part
        from its surfaces checks it never paid for the triangles."""
        return _lib().cadaclysm_node_is_meshed(self.scene._handle, self.index)

    @property
    def surface_edges(self) -> Polylines:
        """Its face boundaries taken from its trimmed surfaces -- the outline that
        costs no tessellation, where `edges` meshes the part. In the surfaces' own
        frame (see `Scene.surface_matrix`); empty without surfaces. A shared edge
        appears once from each face."""
        return self._polylines(_lib().cadaclysm_node_surface_edges)

    @property
    def surface_edge_beziers(self) -> Beziers:
        """Its edges as the exact curves, where the reader has them without meshing
        -- a Rhino extrusion's rims are its profile -- and empty everywhere else, so
        a caller drawing from surfaces tries this before `surface_edges`, whose trims
        are thinned to the mesh tolerance. The same segments as `edge_beziers`, in
        the same space: not the surfaces' frame, so no `Scene.surface_matrix`."""
        return self._beziers(_lib().cadaclysm_node_surface_edge_beziers)

    @property
    def surface_isocurves(self) -> Polylines:
        """Its isocurves taken from its trimmed surfaces and clipped to the trims,
        without meshing: lines at a surface's bend lines and an even spread where it
        has none; a flat face gets none. In the surfaces' frame; empty without
        surfaces."""
        return self._polylines(_lib().cadaclysm_node_surface_isocurves)

    def surface_pick(self, from_: Iterable[float], to: Iterable[float]) -> tuple[float, float, float] | None:
        """Where the segment `from_`..`to` first meets this part's surfaces, as
        `(x, y, z)`, or None where it meets none (or the part has no surfaces).
        Exact: answers from the surface and tests the trims at the hit's own (u, v).
        **In the surfaces' own frame**: carry a ray from the scene's space through
        the inverse of `Scene.surface_matrix` first."""
        start, end = [float(v) for v in from_], [float(v) for v in to]
        if len(start) != 3 or len(end) != 3:
            raise CadaclysmError("surface_pick: from_ and to are three numbers each")
        a = (c_double * 3)(*start)
        b = (c_double * 3)(*end)
        out = (c_double * 3)()
        if not _lib().cadaclysm_node_surface_pick(self.scene._handle, self.index, a, b, out):
            return None
        return tuple(out)

    def surface_proxy_mesh(self, cells: int) -> Mesh:
        """A coarse mesh over its surfaces for the things that need triangles and not
        a picture -- ray tracing, distance fields: each face gridded `cells` by `cells`
        over its trim window, two triangles a cell whose centre lies inside the trims,
        never welded. Built once per part at the first `cells` asked for. In the
        scene's space, like `mesh`. Empty without surfaces or for `cells` of 0."""
        return self._mesh_of(_lib().cadaclysm_node_surface_proxy_mesh(self.scene._handle, self.index, cells))

    @property
    def triangle_estimate(self) -> int:
        """About how many triangles `mesh` would give, **without building it** -- for
        sizing a budget before meshing. Exact for a stored mesh, within a few tens of
        percent for a B-rep; `-1` where the reader cannot say without doing the work,
        and for a node that draws nothing. Treat `-1` as unknown, never as zero."""
        return _lib().cadaclysm_node_triangle_estimate(self.scene._handle, self.index)

    def walk(self) -> Iterator[Node]:
        """This node and every node under it, parents before children."""
        stack: list[Node] = [self]
        while stack:
            node = stack.pop()
            yield node
            stack.extend(reversed(node.children))

    def show(self, **options: Unpack[_ShowWords]) -> None:
        """Draw this node: its scene with the siblings along the path from its root hidden
        (the ancestors' own geometry stays), framed on the node. Keywords as `Scene.show`."""
        self.scene._draw("show", options, "Node", node=self)

    def view(self, **options: Unpack[_ShowWords]) -> dict[str, Any] | None:
        """Draw this node: its scene with the siblings along the path from its root hidden
        (the ancestors' own geometry stays), framed on the node. Orbit it; returns the camera
        (eye, target, up, orthographic) and the last pick."""
        return self.scene._draw("view", options, "Node", node=self)

    @overload
    def svg(self, path: None = None, **words: Unpack[_SvgWords]) -> str: ...
    @overload
    def svg(self, path: str | os.PathLike[str], **words: Unpack[_SvgWords]) -> None: ...

    def svg(self, path: str | os.PathLike[str] | None = None, **words: Unpack[_SvgWords]) -> str | None:
        """This node's own wireframe as SVG, in its own frame -- `Scene.svg`'s
        words, read from just this node rather than every placement.

        With `path`, writes the file and returns `None`; without, returns the
        SVG text. Raises `CadaclysmError` on a refused option (naming the
        field) or a failed write."""
        o = _svg_options(self.scene._default_up(), **words)
        if path is not None:
            ok = _lib().cadaclysm_node_svg(
                self.scene._handle, self.index, str(path).encode(), ctypes.byref(o)
            )
            if not ok:
                raise CadaclysmError(_last_error() or f"could not write {path}")
            return None
        p = _lib().cadaclysm_node_svg_text(self.scene._handle, self.index, ctypes.byref(o))
        if p is None:
            raise CadaclysmError(_last_error() or "svg")
        return p.decode("utf-8")

# ---- the scene ------------------------------------------------------------


class Scene:
    """An open document. Close it when done, or use it as a context manager.

    Everything it hands back borrows from it — see the module docstring.
    """

    __slots__ = ("_pointer", "path", "schema_path", "convention", "_forgets", "__weakref__")

    path: Path
    schema_path: Path | None
    convention: int

    def __init__(self, pointer: int, path: Path, schema_path: Path | None, convention: int = 0):
        self._pointer = pointer
        # How many times `forget_meshes` has run. Only `Node.mesh64` stamps itself with
        # this: it lends the document's own mesh, which a forget frees, where the float
        # mesh and the line views are the library's own caches and outlive one.
        self._forgets = 0
        #: The file this was read from.
        self.path = path
        #: The `.exp` actually used, or None. Worth reporting when `open` was
        #: given a directory and chose from it.
        self.schema_path = schema_path
        #: The packed `uint32` this was opened with — a `Convention` OR'd with
        #: `FILE_UNITS` and `UV_WORLD`. Kept because nothing the ABI hands back
        #: says what space it is in, and every array out of this scene is in
        #: this one.
        self.convention = convention

    # -- lifetime --

    @property
    def _handle(self) -> int:
        """The raw handle, refusing to hand over a closed one.

        Every call in this module goes through here rather than touching
        `_pointer`, so a use-after-close raises a Python exception at the call
        site instead of passing a dangling pointer into the library.
        """
        if self._pointer is None:
            raise CadaclysmError(f"{self.path.name}: the scene is closed")
        return self._pointer

    @property
    def surface_matrix(self) -> NDArray[numpy.float64]:
        """The 4x4 that puts `Node.surfaces` in the space everything else is already in.

        Only the surfaces need it. Meshes, polylines and Bezier curves arrive in the
        convention the document was opened with; a surface does not, because converting
        one means converting its parameter space too -- a cylinder's `v` is a length and
        scales, a sphere's is an angle and does not -- and getting that wrong slides the
        trim loops off the face they trim. For a document opened NATIVE at the file's own
        units this is the identity.
        """
        import numpy as np

        out = (c_float * 16)()
        _lib().cadaclysm_surface_matrix(self._handle, out)
        # Column-major from the library, as OpenGL and the header both say.
        return np.array(out, dtype="f8").reshape(4, 4, order="F")

    @property
    def closed(self) -> bool:
        return self._pointer is None

    def close(self) -> None:
        """Give the scene back. Idempotent.

        Every borrowed array — every `Mesh` and `Polylines` view still in
        Python's hands — is reading freed memory afterwards. Any view showing
        this scene (directly, or a node of it) has its item removed first: the
        scene must stay open until then.
        """
        if self._pointer is not None:
            _release_shown(self)
            pointer, self._pointer = self._pointer, None
            _lib().cadaclysm_close(pointer)

    def __enter__(self) -> "Scene":
        return self

    def __exit__(self, *exception: object) -> None:
        self.close()

    def __del__(self) -> None:
        # Only reached once nothing refers to the scene, and a borrowed view
        # refers to it through its `.base` — so this cannot pull memory out
        # from under an array that is still alive.
        try:
            self.close()
        except Exception:
            pass

    def __repr__(self) -> str:
        state = "closed" if self.closed else f"{len(self)} nodes"
        return f"<Scene {self.path.name} ({state})>"

    # -- the file --

    @property
    def version(self) -> str:
        """The version of the library that read it."""
        return version()

    @property
    def schema(self) -> str:
        """The schema the file named, or `""` for a format that names none."""
        return _text(_lib().cadaclysm_schema(self._handle))

    @property
    def schema_read(self) -> str:
        """The schema that actually read it, which is not always the one it named.

        A file declaring `IFC4X3_RC2` reads under `IFC4X3_ADD2` where that is what is
        registered -- a release candidate and the finished schema of the same version
        are the same schema. A file whose declared schema nobody registered reads
        under whichever registered one defines the entity types it contains.

        `schema` keeps saying what the file said, so the two differ exactly when a
        substitution happened -- see `substituted`.
        """
        return _text(_lib().cadaclysm_schema_read(self._handle))

    @property
    def substituted(self) -> bool:
        """Whether something other than the file's own schema read it.

        Compared on the *bare* names. A `FILE_SCHEMA` entry may carry a formal
        identifier -- `AUTOMOTIVE_DESIGN { 1 2 10303 214 0 1 1 1 }` -- and the library
        matches on the text before the braces, so comparing the whole entry calls
        every AP214 file substituted when nothing was substituted at all.
        """
        read = self.schema_read
        if not read:
            return False
        bare = lambda entry: entry.split("{")[0].strip().strip(".").casefold()
        return bare(read) not in (bare(part) for part in self.schema.split(","))

    @property
    def metres_per_unit(self) -> float:
        """What one length in the file is worth in metres, or 1 where it did not say."""
        return _lib().cadaclysm_metres_per_unit(self._handle)

    @property
    def tolerances(self) -> Tolerances:
        """What the file declares about its own precision: `Tolerances(absolute, angular)`,
        the absolute tolerance in the file's own unit (beside `metres_per_unit`, whatever
        convention the scene was opened into) and the angular one in radians, None for one it
        does not declare -- a 3dm's units and tolerances, STEP's uncertainty, SAT's `resabs`,
        IGES's resolution; other formats declare nothing. Each body read from the file carries
        a copy, which the kernel's verbs given `tolerance=None` work from."""
        absolute, angular = c_double(), c_double()
        if not _lib().cadaclysm_tolerances(self._handle, ctypes.byref(absolute), ctypes.byref(angular)):
            raise CadaclysmError("tolerances: the scene is closed")
        nan = lambda v: None if math.isnan(v) else float(v)
        return Tolerances(nan(absolute.value), nan(angular.value))

    @property
    def bounds(self) -> Bounds:
        """Everything the model covers, **in world coordinates**.

        The one figure here not in a node's own frame. **This meshes all of
        it**, being the only way to know how far it reaches; a caller that has
        not the time should frame from the nodes it has built.
        """
        raw = _lib().cadaclysm_bounds(self._handle)
        return Bounds(raw.min, raw.max)

    @property
    def bounds64(self) -> Bounds:
        """`bounds` in float64, **in world coordinates**: exact far from the origin,
        where float32 is not. This meshes all of it, as `bounds` does."""
        raw = _lib().cadaclysm_bounds64(self._handle)
        return Bounds(raw.min, raw.max)

    @property
    def image_count(self) -> int:
        """How many images the scene's materials name (`image`); 0 for every format but glTF."""
        return int(_lib().cadaclysm_image_count(self._handle))

    def image(self, index: int) -> Image:
        """Image `index` (0 to `image_count - 1`), encoded as the file held it -- the
        `base_color_image` a `Material` names. Raises `IndexError` past the last."""
        out = _Image()
        if index < 0 or not _lib().cadaclysm_image(self._handle, index, ctypes.byref(out)):
            raise IndexError(f"image {index}: the scene has {self.image_count}")
        return Image(out)

    @property
    def diagnostics(self) -> "list[str]":
        """What this file held that the reader could not build."""
        library, handle = _lib(), self._handle
        return [
            _text(library.cadaclysm_diagnostic(handle, i))
            for i in range(library.cadaclysm_diagnostic_count(handle))
        ]

    @property
    def diagnostic_entries(self) -> "list[dict]":
        """:attr:`diagnostics` structured: one `{"level", "code", "message", "faces", "edges",
        "nodes"}` per line, in order, `message` the line unchanged. The readers write prose, so
        `level` (`"info"` or `"warning"`) and `code` (`"assumed_unit"`, `"unread"`,
        `"dropped"`, `"unbuilt"`, `"schema"`, `"assumed"` or `"note"`) are read off its words."""
        import json as _json
        return _json.loads(_text(_lib().cadaclysm_diagnostics_json(self._handle)))

    @property
    def links(self) -> "list[Link]":
        """The rigid bodies of the file's mechanism, in the file's order; empty for a file
        that records none."""
        return [Link(self, i) for i in range(_lib().cadaclysm_link_count(self._handle))]

    @property
    def joints(self) -> "list[Joint]":
        """The connections between the links, in the file's order; empty for a file that
        records none."""
        return [Joint(self, i) for i in range(_lib().cadaclysm_joint_count(self._handle))]

    @property
    def states(self) -> "list[State]":
        """The file's named mechanism poses, in file order; empty for a file that
        records none."""
        return [State(self, i) for i in range(_lib().cadaclysm_state_count(self._handle))]

    @property
    def schedules(self) -> "list[WorkSchedule]":
        """The file's work schedules (IFC 4D), in file order; empty for a file that
        records none."""
        return [WorkSchedule(self, i) for i in range(_lib().cadaclysm_schedule_count(self._handle))]

    @property
    def calendars(self) -> "list[WorkCalendar]":
        """The file's work calendars (IFC 4D), in file order; empty for a file that
        records none."""
        return [WorkCalendar(self, i) for i in range(_lib().cadaclysm_calendar_count(self._handle))]

    @property
    def pmi(self) -> "list[Pmi]":
        """The file's PMI -- datums, dimensions, geometric tolerances, notes and their
        drawn presentation -- in the reader's order, each a `Pmi`; empty for a file that
        carries none."""
        return [Pmi(self, i) for i in range(_lib().cadaclysm_pmi_count(self._handle))]

    @property
    def pmi_views(self) -> "list[PmiView]":
        """The file's saved views -- named cameras, each showing some of `pmi` -- in the
        file's order, each a `PmiView`; empty for a file that carries none."""
        return [PmiView(self, v) for v in range(_lib().cadaclysm_pmi_view_count(self._handle))]

    @property
    def sequences(self) -> "list[Sequence]":
        """The file's motion sequences, in file order; empty for a file that records
        none."""
        return [Sequence(self, i) for i in range(_lib().cadaclysm_sequence_count(self._handle))]

    @property
    def base(self) -> "Link | None":
        """The link the file declares as the mechanism's base, or None when it declares
        none (the default ground is then the link on the most joints; see `pose`)."""
        index = _lib().cadaclysm_kinematics_base(self._handle)
        return None if index == NONE else Link(self, index)

    def pose(self, values: Iterable[tuple[Joint, Iterable[float]]] = (), ground: Link | None = None) -> Pose:
        """The mechanism posed by `values`: an iterable of `(Joint, sequence of numbers)`
        rows -- exactly `State.values`' row type, so `pose(state.values)` poses like
        `pose_state(state)` -- with `ground` (a `Link`, or None for the default ground)
        held fixed. Values outside a freedom's range are used as given and reported in
        the answer's `out_of_range`.

        Raises `CadaclysmError` on a bad row (a joint given twice, one with the wrong
        number of values, ...) or a file with no mechanism, carrying
        `cadaclysm_last_error`'s text unchanged.
        """
        rows = [(joint.index, list(row_values)) for joint, row_values in values]
        library = _lib()
        n = len(rows)
        joints = (c_uint32 * n)(*(joint for joint, _ in rows))
        counts = (c_uint32 * n)(*(len(row_values) for _, row_values in rows))
        flat = [v for _, row_values in rows for v in row_values]
        flat_values = (c_double * len(flat))(*flat)
        ground_index = NONE if ground is None else ground.index
        ptr = library.cadaclysm_pose(self._handle, joints, counts, flat_values, n, ground_index)
        if not ptr:
            raise CadaclysmError(_last_error())
        return _copy_pose(self, ptr)

    def pose_state(self, state: "State", ground: "Link | None" = None) -> "Pose":
        """The mechanism posed by `state`'s values, with `ground` held fixed as `pose`
        does. Raises `CadaclysmError` as `pose` does."""
        ground_index = NONE if ground is None else ground.index
        ptr = _lib().cadaclysm_pose_state(self._handle, state.index, ground_index)
        if not ptr:
            raise CadaclysmError(_last_error())
        return _copy_pose(self, ptr)

    @property
    def geometry_diagnostics(self) -> "list[str]":
        """What the reader built but the geometry stage could not finish: a face
        that would not trim, a surface that would not mesh. `diagnostics` is what
        the *file* held that could not be read; this is what the geometry did."""
        library, handle = _lib(), self._handle
        return [
            _text(library.cadaclysm_geometry_diagnostic(handle, i))
            for i in range(library.cadaclysm_geometry_diagnostic_count(handle))
        ]

    @property
    def source_name(self) -> "str | None":
        """The archive member this was read from, or None for a plain file.

        `open` on a `.zip` chose one member -- the shallowest it could read --
        and this is the only way to learn which.
        """
        raw = _lib().cadaclysm_source_name(self._handle)
        return _text(raw) if raw else None

    # -- nodes --

    def __len__(self) -> int:
        """How many nodes it has, geometry or not."""
        return _lib().cadaclysm_node_count(self._handle)

    def __getitem__(self, index: int) -> Node:
        count = len(self)
        if index < 0:
            index += count
        if not 0 <= index < count:
            raise IndexError(f"node {index} of {count}")
        return Node(self, index)

    def __iter__(self) -> Iterator[Node]:
        """Every node in index order, without building a list of them."""
        return (Node(self, i) for i in range(len(self)))

    @property
    def nodes(self) -> "list[Node]":
        """Every node, in index order.

        A list, so it can be indexed and measured; iterate the scene itself to
        avoid materialising one object per node on a very large file.
        """
        return list(self)

    def query(self, filter: str) -> "list[int]":  # noqa: A002 - the ABI's own word
        """The indices of the nodes a filter matches, in document order.

        The filter is one boolean expression over a node --
        `class == ON_Brep and within(class == ON_Layer and name == Walls)`.

        Indices rather than `Node`s because that is what the ABI hands back and
        what a caller filtering a tree wants: a set to test membership against,
        not a thousand freshly built objects.

        Raises [`CadaclysmError`] carrying the parser's own message and byte
        offset if the filter will not parse. An empty result is not an error --
        a filter that matches nothing is a perfectly good answer, and the ABI
        distinguishes the two by whether it left a reason behind.
        """
        library, handle = _lib(), self._handle
        encoded = filter.encode()
        # Sized first, then filled: the ABI cannot hand back an allocation this
        # side would have to free, so it counts on request and writes on demand.
        total = library.cadaclysm_query(handle, encoded, None, 0)
        if total == 0:
            reason = _last_error()
            if reason:
                raise CadaclysmError(f"{self.path.name}: {reason}")
            return []
        out = (c_uint32 * total)()
        written = library.cadaclysm_query(handle, encoded, out, total)
        # A second call could in principle see a different document; it cannot
        # here, since nothing between the two calls can mutate the scene.
        return list(out[:min(written, total)])

    @property
    def placements(self) -> "list[Placement]":
        """What this document draws and where -- see [`Placement`].

        **Not the nodes, and the difference is the point.** A node walk draws a
        Rhino block once at its definition's frame and every placement of it not
        at all. This is the list to iterate to draw.
        """
        return [Placement(self, i)
                for i in range(_lib().cadaclysm_placement_count(self._handle))]

    @property
    def roots(self) -> "list[Node]":
        """The nodes nothing else contains."""
        library, handle = _lib(), self._handle
        found = []
        for i in range(library.cadaclysm_root_count(handle)):
            index = library.cadaclysm_root(handle, i)
            if index != NONE:
                found.append(Node(self, index))
        return found

    def _node_or_none(self, index: int) -> "Node | None":
        """A node index as a `Node`, or None for `CADACLYSM_NONE`."""
        return None if index == NONE else Node(self, index)

    def walk(self) -> Iterator[Node]:
        """Every node reachable from the roots, parents before children."""
        for root in self.roots:
            yield from root.walk()

    # -- building geometry --

    def realize_all(self) -> int:
        """Build every mesh now, across threads, and say how many were built.

        Reading is lazy so a caller can put the tree on screen while the shapes
        are still to come. Asking node by node instead meshes them one at a
        time on one core; this does the same work over every core. On a large
        STEP file that is the difference between a demo and a wait.

        Watch it from another thread with `realized` and `realize_total`, or
        stop it with `cancel`.
        """
        return _lib().cadaclysm_realize_all(self._handle)

    def realize_meshes(self, skip_surfaced: bool = True) -> int:
        """`realize_all`, leaving alone every node that carries surfaces when
        `skip_surfaced` is true: a renderer drawing those parts from their surfaces
        never pays for their triangles, and takes their bounds from `bounds` (which
        falls back to the surfaces). Nodes without surfaces are built as usual."""
        return _lib().cadaclysm_realize_meshes(self._handle, 1 if skip_surfaced else 0)

    @property
    def realized(self) -> int:
        """How many nodes `realize_all` has finished with. Safe to read from another thread."""
        return _lib().cadaclysm_realized(self._handle)

    @property
    def realize_total(self) -> int:
        """How many there will be in all — zero until `realize_all` starts."""
        return _lib().cadaclysm_realize_total(self._handle)

    def cancel(self) -> None:
        """Ask a running `realize_all` to stop.

        **One-way, and for the life of the scene.** Nothing clears the flag, so
        every later `realize_all` on this scene returns 0 at once; a UI that
        offers "Cancel" and then "Load anyway" must reopen the file. Meshes
        stay available one node at a time either way.
        """
        _lib().cadaclysm_cancel(self._handle)

    def forget_meshes(self) -> None:
        """Drop every mesh the scene has built; the next ask rebuilds. For a
        viewer that has uploaded them and wants the memory back. What it frees
        is the document's own mesh, which `Node.mesh64` lends: this counts the
        forget, so reading one of those from before it raises a stale view
        rather than reading freed memory. `Node.mesh`, `Polylines` and the
        Béziers are the library's own caches, which a forget does not touch
        and which stay good until the scene closes."""
        _lib().cadaclysm_forget_meshes(self._handle)
        self._forgets += 1

    # -- writing --

    def save(self, path: str | os.PathLike[str], fmt: str = "glb") -> None:
        """Write the whole scene to `path`: `"glb"` (binary glTF), `"gltf"`
        (text glTF, one file either way), `"obj"` (Wavefront, every
        placement baked to its own named object, a `.mtl` beside it under the
        same stem when anything has a colour), `"usda"` (an OpenUSD text
        layer: each shape's triangles once, every placement a prim referencing
        them, a node's MaterialX or MDL material bound in its own format over a
        preview of its colour; the layer states its up axis and metres per unit),
        `"3mf"` (a 3MF package: each shape an object once, every placement a
        build item with its world matrix, a colour per object) or `"ply"`
        (binary little-endian) / `"ply-ascii"` (PLY has no tree: every
        placement baked through its world matrix into one body, a colour a
        vertex where anything has one).

        Every placement of every shape, named and placed as the tree is, with a
        material per colour -- where `Node.save_mesh` writes one node's mesh
        on its own (the same names in `mesh_formats()` are those one-mesh forms).
        A mechanism's moving links hang under pivot nodes on their joints
        (in USD: a UsdPhysics rigid body per link and a joint prim per pair, for
        a simulator such as Isaac Sim); `"glb-skinned"` / `"gltf-skinned"` /
        `"usda-skinned"` write it as a skin instead, one bone per link (in USD a
        UsdSkel skeleton), for engines that move skeletal meshes only.
        Coordinates are the scene's own, in the convention it was opened with
        (`Y_UP` for the Y-up metres glTF specifies); the winding is turned for
        a clockwise convention so the file reads right-side out everywhere.
        Raises `CadaclysmError` on any other format or a failed write.
        """
        ok = _lib().cadaclysm_scene_save(self._handle, str(path).encode(), fmt.encode())
        if not ok:
            raise CadaclysmError(_last_error() or f"could not write {path}")

    # -- drawing --

    def show(self, **options: Unpack[_ShowWords]) -> None:
        """Draw every visible placement with the viewer in use. Keywords: view= (front
        back left right top bottom iso), az=, el= (radians), zoom=, up= (default from the convention
        the scene was opened with), edges= (the B-rep edges over the shapes; on the
        terminal library, edges=False also hides free curves -- the two share one layer
        there), width=, height=, hint=. No tolerance=: a document is drawn at the
        tolerance it was read with."""
        self._draw("show", options, "Scene")

    def view(self, **options: Unpack[_ShowWords]) -> dict[str, Any] | None:
        """Orbit the model with the view library in use; returns the camera (eye,
        target, up, orthographic) and the last pick."""
        return self._draw("view", options, "Scene")

    @overload
    def svg(self, path: None = None, **words: Unpack[_SvgWords]) -> str: ...
    @overload
    def svg(self, path: str | os.PathLike[str], **words: Unpack[_SvgWords]) -> None: ...

    def svg(self, path: str | os.PathLike[str] | None = None, **words: Unpack[_SvgWords]) -> str | None:
        """Every visible placement's wireframe as SVG, from the camera the keywords
        describe -- the same words `show` takes, read by the library itself rather
        than a viewer: view= (front back left right top bottom iso), az=, el= over
        it (radians), up= (default from the convention this scene was opened with), fov= (radians;
        0, the default, is orthographic; else 1 to 179 degrees), size=(width, height), margin= (fraction of
        the content's extent left each side), tolerance= (how far a written curve
        may stray, in page units), stroke=, width= (the stroke's, in page units),
        background= (`None` for transparent), edges=, curves=, isocurves=,
        polylines= (which line sets are drawn; edges by default), silhouettes=
        (also draw where each body's surfaces turn away from the eye -- the
        outline a sphere has no edge for; on by default, since a sphere and a
        torus have no edges but their seams and would otherwise draw a blank
        page. A line set in its own right, so `silhouettes=True` with
        `edges=False` draws the outline alone).

        With `path`, writes the file and returns `None`; without, returns the SVG
        text. Raises `CadaclysmError` on a refused option (naming the field) or a
        failed write."""
        o = _svg_options(self._default_up(), **words)
        if path is not None:
            ok = _lib().cadaclysm_scene_svg(self._handle, str(path).encode(), ctypes.byref(o))
            if not ok:
                raise CadaclysmError(_last_error() or f"could not write {path}")
            return None
        p = _lib().cadaclysm_scene_svg_text(self._handle, ctypes.byref(o))
        if p is None:
            raise CadaclysmError(_last_error() or "svg")
        return p.decode("utf-8")

    def _default_up(self) -> str:
        """`"y"` or `"z"`: which axis is up by default, from the convention this
        scene was opened with. Shared by `_draw` (the viewer) and `svg` (the
        library's own camera), so the two agree without either scene keeping the
        other's notion of "default"."""
        return "y" if (self.convention & 0xFF) in _Y_UP else "z"

    def _draw(self, mode: str, options: Any, owner: str, node: Node | None = None,
              transforms: list[tuple[float, ...]] | None = None) -> Any:
        if "tolerance" in options:
            raise TypeError(f"{owner}.{mode} takes no tolerance: a document is drawn at the "
                            "tolerance it was read with")
        extra: dict[str, Any] = {} if transforms is None else {"transforms": transforms}
        return _viewer().present(mode, self if node is None else node, name=self.path.name, default_view="iso",
                                 keywords=dict(options, default_up=self._default_up()), owner=owner.lower(), **extra)


# ---- opening --------------------------------------------------------------


def declared_schema(model: str | os.PathLike[str]) -> str:
    """The schema a STEP or IFC file says it speaks, from its own header.

    `FILE_SCHEMA(('IFC2X3'))` sits near the top of the file, so a few kilobytes
    is plenty and a 300 MB IFC costs nothing to ask.
    """
    with Path(model).open("rb") as f:
        head = f.read(8192).decode("latin-1")
    found = re.search(r"FILE_SCHEMA\s*\(\s*\(\s*'([^']+)'", head, re.IGNORECASE)
    return found.group(1) if found else ""


def _plain(name: str) -> str:
    return "".join(c for c in name.upper() if c.isalnum())


def resolve_schema(model: str | os.PathLike[str],
                   schema: str | os.PathLike[str] | None) -> tuple[Path | None, list[Path]]:
    """`schema` resolved to `(chosen, fallbacks)` — one `.exp`, or a list to try.

    A file is taken as given. A directory is matched against what the model
    says it speaks: the ABI registers exactly one schema per open, so something
    has to choose, and the file itself is the one that knows. Where the
    declared name resembles no filename the whole directory comes back as
    fallbacks to try in turn — AP203 calls itself CONFIG_CONTROL_DESIGN, and
    there will be others.
    """
    if schema is None:
        return None, []
    schema = Path(schema)
    if schema.is_file():
        return schema, []
    if not schema.is_dir():
        raise CadaclysmError(f"schema {schema} is neither a file nor a directory")
    available = sorted(schema.glob("*.exp"))
    if not available:
        raise CadaclysmError(f"no .exp schemas in {schema}")

    declared = _plain(declared_schema(model))
    matches = [
        exp
        for exp in available
        if declared
        and (declared.startswith(_plain(exp.stem)) or _plain(exp.stem).startswith(declared))
    ]
    if matches:
        # The longest name that still matches is the most specific one.
        return max(matches, key=lambda exp: len(_plain(exp.stem))), []
    return None, available


def open(path: str | os.PathLike[str], schema: str | os.PathLike[str] | None = None,  # noqa: A001 - the verb
         convention: int = Convention.NATIVE, colors: bool = False,
         lightmap_resolution: int = 0, recognize_tolerance: float = 0.0,
         heal: "str | list | dict | None" = None) -> Scene:
    """Open a CAD file.

    `schema` names an EXPRESS schema (`.exp`) beyond the ones built into the
    library — every schema the project ships is compiled in, so a STEP or IFC
    file opens with None, and one is passed only for a schema the library does
    not carry (it replaces a built-in of the same name). A directory is allowed
    and is matched against what the file says it speaks.

    `convention` is the space to read the file into — a `Convention`, optionally
    OR'd with `FILE_UNITS` and `UV_WORLD`. The library does the converting, so
    every array a caller reads out is already in it; there is nothing left for
    the caller to rotate or scale. The default keeps the file's own axes and
    units, so a script written before this parameter existed is unaffected.

    `lightmap_resolution` asks for a lightmap atlas for a texture that many
    texels on a side -- a second set of texture coordinates in 0..1, one chart
    per B-rep face, no two sharing a texel -- read back as `Node.lightmap_uvs`.
    0, the default, is off. Only B-rep bodies are charted (STEP today).

    `recognize_tolerance` recognizes every B-rep body the scene hands out
    (`Node.brep`) at that tolerance -- NURBS faces that are planes, cylinders,
    cones, spheres or tori, and edge curves that are lines, circles or ellipses,
    come back exact, as `Brep.recognize` would make them. 0 (the default) is
    off; 1e-6 is the usual ask. Meshes are unchanged.

    `heal` runs every B-rep body the scene hands out (`Node.brep`) through a
    healing pipeline: a list of steps, or ``{"name": ..., "steps": [...]}``, as
    JSON text or Python lists and dicts, each step ``{"op": ..., parameters}``
    with `op` one of ``"sew"``, ``"heal"``, ``"recognize"``,
    ``"convert_to_nurbs"``, ``"convert_to_revolution"`` and
    ``"restrict_bsplines"`` -- the records `cadaclysm_blacksmith.Solid.process`
    takes. After `recognize_tolerance`'s recognition where both are given. None
    (the default) is off; a body a step refuses comes back as read, the refusal
    among `Scene.geometry_diagnostics`. Meshes are unchanged.

    There is no `surfaces` argument, and there used to be. Every body now carries
    both descriptions -- its triangles and its trimmed surfaces -- and builds
    whichever is asked for, so `Node.mesh` and `Node.surfaces` are both there to
    read on any document, and reading one costs nothing towards the other. A file
    no longer has to be opened twice, or opened again, to be looked at the other
    way.

    A `.zip` (or `.stpZ`, STEP's zip) opens its first readable member;
    `Scene.source_name` says which. A `.gz` is read as the format named before
    it: `part.step.gz` as `.step`.

    Raises `CadaclysmError` on failure, carrying what the library said. An
    unrecognised `convention` is one of the failures it raises on, so a typo
    cannot be mistaken for `NATIVE`. It never returns None, so a null handle
    cannot reach a later call.
    """
    path = Path(path)
    if not path.exists():
        raise CadaclysmError(f"{path}: no such file")

    library = _lib()

    # A directory goes over whole rather than being narrowed to one file here.
    # The library walks it and keys each schema under the name that schema
    # itself *declares*, which is the only authority on the matter: `ap203.exp`
    # declares `config_control_design`, so choosing by filename hands it to a
    # file whose FILE_SCHEMA says AP203 -- and, having matched, leaves nothing
    # to fall back to. `123Block_Color.stp` is refused that way and opens fine
    # when the directory is passed through, its real schema being the one in
    # `ap203e2_mim_lf.exp`.
    if schema is not None and Path(schema).is_dir():
        options, _held = _options(convention, schema, colors, lightmap_resolution=lightmap_resolution,
                                   recognize_tolerance=recognize_tolerance, heal=heal)
        pointer = library.cadaclysm_open(str(path).encode(), ctypes.byref(options))
        if pointer:
            return Scene(pointer, path, Path(schema), int(convention))
        raise CadaclysmError(f"{path.name}: {_last_error()}")

    chosen, fallbacks = resolve_schema(path, schema)
    for candidate in [chosen] if chosen is not None or not fallbacks else fallbacks:
        options, _held = _options(convention, candidate, colors, lightmap_resolution=lightmap_resolution,
                                   recognize_tolerance=recognize_tolerance, heal=heal)
        pointer = library.cadaclysm_open(str(path).encode(), ctypes.byref(options))
        if pointer:
            return Scene(pointer, path, candidate, int(convention))
    raise CadaclysmError(f"{path.name}: {_last_error()}")


def open_memory(data: bytes | bytearray | memoryview, format: str,  # noqa: A002
                schema: str | os.PathLike[str] | None = None, name: str = "<memory>",
                convention: int = Convention.NATIVE, colors: bool = False,
                lightmap_resolution: int = 0, recognize_tolerance: float = 0.0,
                heal: "str | list | dict | None" = None) -> Scene:
    """Open a CAD file already in bytes.

    `format` names the kind as an extension would — `"step"`, `"ifc"`, `"igs"`,
    `"brep"`, `"3dm"`, `"scad"`, `"3mf"`, `"ply"` — since there is no file name
    to take it from.
    A leading dot is allowed and ignored. `schema` must be a path here: there
    is no file on disk to read a `FILE_SCHEMA` line out of. `convention` is as
    `open` takes it.

    `lightmap_resolution` asks for a lightmap atlas for a texture that many
    texels on a side -- a second set of texture coordinates in 0..1, one chart
    per B-rep face, no two sharing a texel -- read back as `Node.lightmap_uvs`.
    0, the default, is off. Only B-rep bodies are charted (STEP today).

    `recognize_tolerance` recognizes every B-rep body the scene hands out
    (`Node.brep`) at that tolerance -- NURBS faces that are planes, cylinders,
    cones, spheres or tori, and edge curves that are lines, circles or ellipses,
    come back exact, as `Brep.recognize` would make them. 0 (the default) is
    off; 1e-6 is the usual ask. Meshes are unchanged.

    `heal` runs every B-rep body the scene hands out (`Node.brep`) through a
    healing pipeline: a list of steps, or ``{"name": ..., "steps": [...]}``, as
    JSON text or Python lists and dicts, each step ``{"op": ..., parameters}``
    with `op` one of ``"sew"``, ``"heal"``, ``"recognize"``,
    ``"convert_to_nurbs"``, ``"convert_to_revolution"`` and
    ``"restrict_bsplines"`` -- the records `cadaclysm_blacksmith.Solid.process`
    takes. After `recognize_tolerance`'s recognition where both are given. None
    (the default) is off; a body a step refuses comes back as read, the refusal
    among `Scene.geometry_diagnostics`. Meshes are unchanged.
    """
    buffer = (ctypes.c_uint8 * len(data)).from_buffer_copy(data)
    options, _held = _options(convention, schema, colors, lightmap_resolution=lightmap_resolution,
                                   recognize_tolerance=recognize_tolerance, heal=heal)
    pointer = _lib().cadaclysm_open_memory(
        buffer,
        len(data),
        str(format).encode(),
        ctypes.byref(options),
    )
    if not pointer:
        raise CadaclysmError(f"{name}: {_last_error()}")
    return Scene(pointer, Path(name), Path(schema) if schema is not None else None,
                 int(convention))


# ---- a look at a file, when run directly ----------------------------------


def _main(argv) -> int:
    """`python cadaclysm.py model.stp [schema]` — the tree and the totals.

    Here so the module can be run against a file without a window, a GPU or
    anything installed beyond the standard library.
    """
    if not argv:
        print(__doc__.strip().splitlines()[0])
        print(f"usage: python {Path(__file__).name} MODEL [SCHEMA]")
        return 2
    with open(argv[0], argv[1] if len(argv) > 1 else None) as scene:
        print(f"cadaclysm {scene.version} - {scene.path.name}")
        if scene.schema_path:
            print(f"  schema: {scene.schema_path.name}")
        print(f"  {scene.schema or '(no schema)'}, {scene.metres_per_unit} m/unit, "
              f"{len(scene)} nodes, {len(scene.roots)} roots")
        for node in scene.walk():
            drawn = " *" if node.can_mesh else ""
            print(f"  {'  ' * node.depth}{node.label}  [{node.kind}]{drawn}")
        for note in scene.diagnostics:
            print(f"  diagnostic: {note}")
    return 0


if __name__ == "__main__":
    sys.exit(_main(sys.argv[1:]))
