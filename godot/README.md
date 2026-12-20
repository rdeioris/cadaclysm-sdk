# cadaclysm for Godot

Open CAD files in Godot 4.4 and later, and build exact solids from GDScript: a
GDExtension over the prebuilt cadaclysm libraries. Drop a `.step` into a project and it
imports like a `.glb`; or open files at run time, in the editor or an exported game.

| Where | What it is |
| --- | --- |
| `src/` | The extension, in Rust (godot-rust) over the `cadaclysm-sdk` crate: `CadaclysmScene`, `CadaclysmNode`, `CadaclysmPlacement`, `CadaclysmMesh`, `CadaclysmPolylines`, `CadaclysmBrep`, `CadaclysmFemMesh`, the kernel's `CadaclysmSolid`, `CadaclysmProfile`, `CadaclysmFrame`, `CadaclysmSolidFemMesh`..., and `CadaclysmImporter` |
| `project/addons/cadaclysm/` | The addon to copy into a project: the `.gdextension` file, `CadaclysmOrbitCamera`, and `bin/<platform>/` with the libraries |
| `project/examples/` | `part` (a model turning on a stand), `drawing` (a three-view sheet in 2D), `forge` (a parametric flange built by the kernel), `nut` (the logo's nut, built by the kernel), `viewer` (the file's tree beside the model) |
| `project/test/` | The tests (`run.gd`), and `bench.gd` for timing a big model |
| `build.py` | Builds the extension and puts it and the libraries in `bin/<platform>/`; `--test` runs the tests |

## Installing

Every release carries the addon prebuilt, `cadaclysm-<version>-godot.zip`, on the
[SDK's releases](https://github.com/rdeioris/cadaclysm-sdk/releases): copy its
`addons/cadaclysm/` into a project. It holds the extension and the cadaclysm library (its full flavour) for
Windows x64, macOS (universal) and Linux x64 and arm64, in `bin/<platform>/`, where the
`.gdextension` file looks for them. Building it yourself is below.

## Opening a file

```gdscript
var scene := CadaclysmScene.open("res://part.step")  # Y up, in metres: Godot's own space
add_child(scene.instantiate_with({"edges": true}))  # a MeshInstance3D per body
for node in scene.walk():
	print("  ".repeat(node.depth), node.label)
scene.close()
```

- **`instantiate()`** builds a `Node3D` with one `MeshInstance3D` per placement. A body
  drawn several times (a bolt in every hole) shares one `ArrayMesh`. Options: `edges`,
  `edge_color`, `material`, `tree` (nest them as the file's tree), `double_sided`. Each
  instance carries `cadaclysm_node` metadata, the index of the file node it stands for.
- **Lower down**, `node.array_mesh()`, `node.edge_mesh()`, `node.mesh` (positions,
  normals, indices as packed arrays), `placement.transform` (a `Transform3D`),
  `node.bounds` (an `AABB`), `node.colour` (a `Color`, or `null`).
- **2D**: `scene.drawing("front")` flattens every edge onto a page, as segment pairs for
  `draw_multiline`.
- **Errors**: a call that fails returns `null` (or an empty value, or `false`), reports
  with `push_error`, and leaves the reason in `Cadaclysm.last_error()`.
- **`CadaclysmScene.open_with(path, {convention = "native"})`** reads the file's own axes and
  units instead; `"unity"`, `"unreal"`, `"blender"`, `"+file-units"` as elsewhere.

## Cancelling a long call

A boolean, fillet, shell or mesh can take seconds. The `*_cancellable` methods
(`join_cancellable`, `cut_cancellable`, `common_cancellable`, `fillet_cancellable`,
`shell_cancellable`, `thicken_cancellable`, `mass_cancellable`, `mesh_cancellable`, ...)
take a `CadaclysmCancel`; `trigger()` it and the call returns `null` with
`CadaclysmCancel.last_error_cancelled()` true, its inputs unchanged.
`CadaclysmKernelTask.boolean(a, "join", b, cancel)` runs one on a thread of its own and emits
`finished(solid)`, `cancelled()` or `failed(message)` from `poll()`
(see `examples/cancel/cancellable_boolean.gd`):

```gdscript
var task := CadaclysmKernelTask.boolean(a, "join", b, CadaclysmCancel.new())
task.finished.connect(func(solid): $Part.mesh = solid.array_mesh())
# a Stop button: task.cancel()
func _process(_delta): if task: task.poll()
```

## Structured diagnostics

`solid.check_diagnostics(other, operation, tolerance)` is `check` as a
`CadaclysmDiagnostics`: `entries`, one `CadaclysmDiagnostic` per finding (`level` -- `"info"`,
`"warning"` or `"error"` --, `code`, `message`, `faces`, `edges`, `nodes`), and `json`, the
library's own text. A scene's `diagnostic_entries` gives its `diagnostics` the same way.

```gdscript
for d in part.check_diagnostics(null, "", 0.05).entries:
	if d.level == "error":
		push_warning("%s %s" % [d.code, d.faces])
```

## In the editor

With the addon in a project, `.step`, `.stp`, `.iges`, `.igs`, `.ifc`, `.3dm`, `.sat`,
`.x_t`, `.x_b`, `.brep` and `.scad` files import as scenes. The Import dock's `cadaclysm/` options add the
edges, nest the file's tree, draw both sides of faces, or add world-scale UVs. The
imported scene is Godot's own: an exported game needs no cadaclysm library to draw it.

Godot loads a new extension only after it has scanned the project once, so CAD files
that were in a project before the addon arrived import on the next launch (or
reimport them from the Import dock).

## Building

```bash
python build.py --libs path/to/sdk/lib
```

Needs Rust 1.94 or later. `--libs` names the directory holding the library's full flavour,
`cadaclysm` (an SDK's `lib/`); without it, `CADACLYSM_LIBRARY` (the library or its
directory), then the repository's `target/flavours/host` and `target/release`. Then
`GODOT=path/to/godot python build.py --test` runs the tests headless.

The extension finds the library beside itself (`bin/`, or next to an exported
game's executable, where the `.gdextension` file's `[dependencies]` copies it), of any
flavour; failing that, where `CADACLYSM_LIBRARY` points.
