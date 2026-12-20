# cadaclysm for Node.js

The two cadaclysm C ABIs -- the CAD readers (`cadaclysm_*`) and the
blacksmith B-rep builder (`cadaclysm_blacksmith_*`) -- as JavaScript objects,
over the shipped library, `cadaclysm`, in any of its flavours. No compiled addon: the one dependency,
[`koffi`](https://koffi.dev), loads the same `.dll` / `.so` / `.dylib` every
other language uses. Node 18.18 or later (`Symbol.dispose`, and the `using`
declarations that call it, need it).

## Install

```bash
npm install cadaclysm
```

The platform package (`@cadaclysm/win32-x64`, `linux-x64`, `linux-arm64`,
`darwin-arm64` or `darwin-x64`) comes with it and carries the native libraries
for the machine. The package is ES modules; a CommonJS file uses
`await import('cadaclysm')`. Every program calls `await load()` once, before
anything else:

```js
import { load, open } from 'cadaclysm';
import { Profile, Solid } from 'cadaclysm/blacksmith';

await load();
```

`load(options)` binds the backend: the native libraries, or the WebAssembly
build. Every field is optional.

| option | meaning |
| --- | --- |
| `backend` | `'auto'` (default): native in Node when the platform library is found, else wasm. `'native'` or `'wasm'` force one. |
| `wasm` | A wasm package's module (`await import('@cadaclysm/wasm-kernel')`). Node only: defaults to `@cadaclysm/wasm`. In a browser it is required. |
| `license` | The license's text, a path (Node) or a URL. |
| `library` | Node: a directory or file holding the native library, searched first. |
| `files` | Browser: a `Map` of the files paths name, by base name; writes land here too. |

It resolves to `{ kind: 'native' | 'wasm' }` and throws a `LoadError` when
nothing can be bound. The wasm packages are `@cadaclysm/wasm`,
`@cadaclysm/wasm-kernel-view`, `-formats-view`, `-view`, `-kernel-formats`, `-kernel` and `-formats`.

In a browser the kernel and the View work (`cadaclysm/blacksmith`, with
`backend: 'wasm'`; see [In the browser](#in-the-browser) below); only the reader
follows. `host.js` uses top-level
`await`, so a bundler must target `es2022` or later: with Vite, `build: { target: 'es2022' }`
and `optimizeDeps.esbuildOptions.target: 'es2022'` for the dev server.

Or skip the install and import the files by path (they need `koffi`, so run
`npm install` once in `cadaclysm-sdk/node`; `host.js`, `load.js`,
`wasm-adapter.js` and `worker.js` stay beside them):

```js
import { load, open } from '/path/to/cadaclysm-sdk/node/cadaclysm.js';
import * as bs from '/path/to/cadaclysm-sdk/node/cadaclysm_blacksmith.js';
await load();
```

The wrappers find the libraries on their own: beside themselves, then in
`lib/` of any directory above (the SDK layout), then in `target/release` of
any directory above (the repository layout). Anywhere else, point them at the
libraries:

```bash
CADACLYSM_LIBRARY=/path/to/cadaclysm.dll node my-script.js
```

Each variable takes the library itself or the directory holding it.

## In the browser

The kernel and the View run in a page from the npm packages alone. With an import map and a
CDN, no install and no bundler:

```html
<canvas id="view" style="width: 100%; height: 100vh; touch-action: none"></canvas>
<script type="importmap">
{ "imports": {
  "cadaclysm/": "https://cdn.jsdelivr.net/npm/cadaclysm@VERSION/",
  "@cadaclysm/wasm": "https://cdn.jsdelivr.net/npm/@cadaclysm/wasm@VERSION/index.js"
} }
</script>
```

**On the page** -- every call synchronous after `View.create`:

```js
import * as wasm from "@cadaclysm/wasm";
import { load, Profile, Solid } from "cadaclysm/cadaclysm_blacksmith.js";
import { View } from "cadaclysm/cadaclysm_view.js";

await load({ backend: "wasm", wasm, license: "./cadaclysm.lic" });
const view = await View.create(document.getElementById("view"));
const nut = Solid.extrude(Profile.circumscribedPolygon([0, 0], 8.5, 6), [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1], 8)
  .cut(Solid.cylinder(5, 20).translate(0, 0, -6));
view.showSolid(nut, 0.05, "#c8ccd2", { material: "metal" });
```

**In a worker** -- the page stays live while the kernel works; the same calls, awaited:

```js
import { startBlacksmith } from "cadaclysm/cadaclysm_blacksmith_async.js";

const { kernel, view } = await startBlacksmith({ canvas: document.getElementById("view"), license: "./cadaclysm.lic" });
const { Profile, Solid } = kernel;
const nut = Solid.extrude(Profile.circumscribedPolygon([0, 0], 8.5, 6), [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1], 8)
  .cut(Solid.cylinder(5, 20).translate(0, 0, -6));
await view.showSolid(nut, 0.05, "#c8ccd2", { material: "metal" });
```

The View is Node's: the same members, with `pick`, `snap` and `image` answering Promises.
`new View`, `View.inWindow`, `View.offscreen`, `run`, `nextEvent`, `closeWindow` and `save` are Node's alone; `showMachining` and
`Item.setFinish` are not in the browser yet; `showScene`, `showNode` and the scene calls on an
item need the reader, which the browser does not load yet. `startBlacksmith` finds its worker
beside its own file, so a bundler cannot carry it: serve the `cadaclysm` and `@cadaclysm/wasm`
package folders as static files (for example copy them into the public folder), import
`startBlacksmith` from the served `cadaclysm` folder's URL instead of through the bundler, and pass
`wasm: "<served URL of @cadaclysm/wasm's index.js>"`. `View.create` on the page bundles normally.

Through the worker the view's properties (`surfaces`, `lighting`, `textures`, `occludedStyle`,
`clipMode`) are read-only: choose surfaces, lighting and background at start with
`startBlacksmith({ view: { surfaces: "exact", lighting: "studio", background: [1, 1, 1] } })`. The
`set*` methods all work, awaited.

## The license

No license is needed to try it: without one the libraries run in full, with
a notice printed to stderr on every file opened (`open`, `openMemory`) and
every file written (a mesh export -- STL, Gmsh -- through `Node.saveMesh`,
a whole-scene glTF or OBJ through `Scene.save`, or the kernel's STEP export) -- never on meshing, walking, or a kernel
operation in the middle of a modelling loop. Developing and testing are free;
when it runs in production, under a product, server or website license, put
the file where the library looks -- `CADACLYSM_LICENSE` naming it, or
`cadaclysm.lic` beside the executable or in the working directory -- or pass
it in:

```js
import { load, license, licenseInfo } from 'cadaclysm';
await load({ license: '/path/to/cadaclysm.lic' });   // the text of the file works too
license('/path/to/cadaclysm.lic');                   // or later, by itself
console.log(licenseInfo());          // never null: the license line, or `unlicensed`
```

## Reading a file

```js
import { load, open } from 'cadaclysm';
await load();

const scene = open('model.stp');
for (const node of scene.walk()) {
  console.log('  '.repeat(node.depth) + node.label);
}
for (const node of scene.nodes()) {
  if (!node.canMesh) continue;
  const mesh = node.mesh();               // Float32Array positions/normals, Uint32Array indices
  console.log(node.label, mesh.triangleCount, 'triangles', node.bounds.size);
  node.saveMesh(`${node.index}.stl`);
}
scene.save('model.glb');                  // the whole scene: 'glb', 'gltf', 'obj', 'usda', '3mf', 'ply' or '3dm'
scene.close();
```

Iterate `scene.placements()` to *draw* -- a block placed six times is one
node and six placements -- and nodes to build a tree. Every array is a copy;
keep it as long as you like.

### Double precision

Every `float`-based reader member -- `mesh()`, `edgeBeziers()`/`curveBeziers()`/
`isocurveBeziers()`, `bounds`, `boundsPlaced()` -- has a `64` twin on `Node` and
`Scene` (`mesh64()`, `edgeBeziers64()`, `bounds64`, `boundsPlaced64()`) returning
`Float64Array`s in double precision, and the kernel's `Solid` has `mesh64(tolerance)`
and `bounds64`/`boundsAt64(tolerance)`. They matter far from the origin, where
`float` cannot hold a coordinate exactly:

```js
const mesh64 = node.mesh64();       // null where node.mesh() is empty
console.log(mesh64.positions[1]);   // -2600000.987654321, not -2600001
```

**`mesh64()` returns the document's own f64 mesh's positions/normals/uvs, copied
out at call time** -- the exact values `mesh()`'s `Float32Array`s are narrowed
from, same indices. Like `mesh()`'s copy, a `Mesh64` survives `scene.forgetMeshes()`
and `scene.close()`. The kernel's `mesh64(tolerance)` reads from the same
tessellation cache as `mesh(tolerance)` -- meshing at another tolerance through
either refills that cache, but a `Mesh64` (or `SolidMesh64`) already copied out
is unaffected. `meshAsync64()` (reader `Node`, kernel `Solid`) is the
worker-thread twin of `meshAsync()`.

Every schema the project ships -- the IFC releases, the STEP application
protocols -- is built into the library, so STEP and IFC open with no schema
given. `{ schema: 'house.exp' }` (or a directory of `.exp` files, matched
against what the file declares) adds to that set: a house schema, a newer IFC,
replacing a built-in of the same name.

## Building a solid

```js
import { Frame, Profile, Solid, Z, load } from 'cadaclysm/blacksmith';
await load();

const outline = Profile.rect(80, 40).withHole(Profile.circle(4)).withHole(Profile.slot([25, 0], 24, 5));
const plate = Solid.extrude(outline, Frame.xy(), 6);
const pin = Solid.cylinder(4, 10).place(plate.faceFrame(plate.faces().max(Z)));
const part = plate.join(pin);
const corners = part.edges().linear().parallel(Z);
part.fillet(corners, 1).step('plate.stp');
```

Every call returns a new `Solid`; `close()` frees one early. `join`, `cut`
and `common` take a tolerance (default `0.05`) and a progress callback.

Writing STEP -- `step()`, `stepText()`, `writeStep`, `writeStepText`,
`toScene()` -- takes a `schema` argument that is one of four things: left
out (or `null`), the kernel writes against its own built-in AP203; the bare
name of a built-in schema (case-insensitive, e.g.
`"AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF"` -- an unknown name
throws); the path of a schema file, read and sent as its text; or a custom
schema's own EXPRESS text. `defaultSchema()` still finds `ap203.exp` as
`$CADACLYSM_SCHEMAS/ap203.exp`, else `schemas/ap203.exp` in any directory
above the wrapper, for compatibility -- nothing here calls it to write STEP
any more.

Writing SAT -- `sat()`, `satText()`, `satAsync()`, `writeSat`,
`writeSatText` -- needs no schema: the analytic surfaces go out as their own
ACIS records, splines and swept surfaces as exact NURBS, in the layout Rhino's
own exporter writes. `sat()` and `writeSat` have the library write the file,
so a refusal names it.

Writing a Rhino `.3dm` -- `rhino3dmBytes()` and `write3dm()` on a solid or an
assembly, `bs.rhino3dmBytes` and `bs.write3dm` over several solids -- gives each
solid's exact brep (its mesh where a body has no exact form there), named and
coloured; an assembly's parts become blocks. The bytes come back as a `Buffer`.
Anything the writer could not write as itself is said as one
`process.emitWarning('3dm: ...')` per line.

## A mesh for a solver

`node.femMesh()` on the reader and `solid.femMesh()` on the kernel give a
`FemMesh`: nodes welded by bits, triangles wound outward, every node tagged with
the lowest-dimension B-rep entity it lies on, every crack reported rather than
closed, and Gmsh 4.1 `.msh` out.

```js
const fem = solid.femMesh(0.01);            // the default: FemOptions::default()'s, not mesh()'s 0.05
try {
  console.log(fem.nodes().length / 3, 'nodes,', fem.triangles().length / 3, 'triangles');
  console.log(fem.watertight, fem.openEdges(), fem.foldedEdges());   // the "not asked" trio is all three
  for (const edge of fem.edges()) for (const chain of edge.chains()) drawPolyline(chain);
  fem.saveMsh('part.msh');
} finally { fem.free(); }
```

Three things worth knowing:

* **It is a handle of your own**, not a product of the scene or of the solid's
  tessellation cache: `free()` it (or `using` it), and neither `scene.close()`,
  `solid.close()` nor meshing the body again at another tolerance touches it.
* **Every array is a copy**, decoded at call time as `mesh()`'s are -- this
  binding hands out no views at all -- so what you hold survives the free and
  needs no `slice()`. Each ask copies again, so hold the array rather than
  calling `nodes()` inside a loop.
* **The reader and the kernel differ on purpose.** The reader's `placement` is sixteen
  column-major numbers, the kernel's a `Frame` or twelve; the reader prints the
  unlicensed notice when the mesh is built and the kernel when the `.msh` is
  written; and the kernel's `.msh` text is an owned string this wrapper
  releases, where the reader's is a slot borrowed from the handle. Neither shows
  in a signature, and both are documented on the members themselves.

## Drawing SVG

`Scene.svgText(options)`/`Scene.svg(path, options)` (and `Node`'s own, in its
own frame) draw the library's own camera, not a viewer -- every field of
`options` is optional and falls back to `svgOptionsDefaults()`'s (the
viewer's `iso`, orthographic, a 1000-square page, a black one-unit stroke on
nothing, edges alone):

```js
const svg = scene.svgText({ view: 'front', stroke: '#000000', background: '#ffffff' });
scene.svg('model.svg', { view: 'iso', curves: true, isocurves: true });
```

`view` is one of `SvgView`'s names (`'front' | 'back' | 'left' | 'right' |
'top' | 'bottom' | 'iso'`), which fills `azimuth`/`elevation` in radians
unless they are given directly; `up` ('y' or 'z') falls back to the scene's
own convention (a solid -- `Solid.svgText`/`Solid.svg`/`writeSvgText`/
`writeSvg` in `cadaclysm/blacksmith`, drawing several at once -- always 'z',
carrying no convention of its own). `stroke` and `background` take `'#rgb'`,
`'#rrggbb'`, a CSS colour name or an `[r, g, b]` triple (0..255); `background` left out is no
`<rect>` at all, the page left transparent. A refused option (`fov` outside
1° to 179° in radians, say) throws with the field named. `svgAsync()` is the worker-thread
twin of `svgText`, on `Scene`, `Node` and the kernel's `Solid` alike.

## Drawing

`import { View, useWgpu } from 'cadaclysm/view'` draws through `cadaclysm_view.h`: by default the GPU window on
Windows and the terminal elsewhere (each falling back to the other where it is not found), a GPU
window of its own with `useWgpu()`, a host's window with `View.inWindow`, or offscreen with
`View.offscreen` (no display: SSH, CI). Solids and scenes are drawn by handle, exactly.

```js
import * as view from 'cadaclysm/view';
view.useWgpu();
part.show();                       // the shared window shows the part; returns at once
scene.show({ view: 'top' });       // replaces what the shared window shows
const camera = part.view();        // a window of its own, until it is closed

const v = view.View.offscreen(800, 600);
const item = v.showSolid(part, 0.05, [0.9, 0.3, 0.1]);
v.standard('iso'); v.frame();
v.save('part.png');
item.remove(); v.close();
```

`v.showMachining(programs, stock, part?, { cell, tolerance, skin, rapidRate })` shows a CAM job
on a stock: `programs` are `[tool, gcode]` in run order (`tool` is `{ number, shape, diameter,
flute_length?, angle?, corner_radius? }`), `stock` is `[[minX, minY, minZ], [maxX, maxY, maxZ]]`,
and `part` (`{ positions, indices }`) colours by deviation. It returns a `Machining` item
(`seekMove`, `setColourBy`, `setOverlays`, `info`, `heights`); the view's timeline plays it with
`play(speed)`, `pause()`, `seek(seconds)`, `setLoop()`, `time`, `duration`, `playing` and `status()`.

While a window is open, a 16 ms timer keeps it live and keeps the process running; the process
ends when the last window is closed. `view.pump()` serves a loop of your own. The library is
found through `CADACLYSM_TERMINAL_LIBRARY` / `CADACLYSM_VIEW_LIBRARY`, then beside this
package, in a `lib/` above it and in a `target/release` or `target/debug` above it;
`CADACLYSM_VIEW` (`terminal`, `wgpu` or a path) picks one without code. An `Item` holds the
object it shows; do not `close()` a solid while an item still shows it (`scene.close()`
removes the items that show the scene first). Choosing a library that prints (the terminal, or
one of your own) makes `process.stdout` and `process.stderr` block, so a still never overtakes
what was printed before it; output already queued in a full pipe at that moment can still trail
the first still, since Node has no way to drain it.

## Off the event loop

Opening a big file, `realizeAll()`, a heavy `mesh()`, and the builder's
booleans, fillets and shells can take seconds to minutes. Each has an
`...Async` twin returning a Promise and running on a worker thread:

```js
const scene = await openAsync('big.stp')   // import { openAsync } from 'cadaclysm';
const building = scene.realizeAllAsync();
const poll = setInterval(() => console.log(scene.realized, 'of', scene.realizeTotal), 500);
await building;                           // scene.cancel() stops it from the main thread
clearInterval(poll);
const mesh = await scene.node(3).meshAsync();
const part = await plate.joinAsync(pin, 0.05, (phase, done, total) => console.log(phase, done, total));
```

While an async call is in flight the scene (or solid) is locked: any other
call on it throws `busy: ... in progress`, `close()` included -- the promise
settles first. The exceptions are the three the library allows from another
thread: `cancel()`, and `realized` / `realizeTotal`, which is how a
`realizeAllAsync` is polled for progress. A progress callback that throws
rejects the call with its error, but the lock holds until the worker's own
reply arrives -- the C call is still reading those handles until then.

## Cancelling

Every kernel call that hears progress takes, in its progress slot, the callback
or `{ progress, signal, cancel, timeout }` (`mesh`, `mass` and
`Document.evaluate` take the same options without `progress`). Aborting the
`AbortSignal` cancels the call: it throws, or rejects, a `DOMException` named
`AbortError` whose `cause` is `signal.reason`; a signal already aborted throws
before the call. The inputs are left as they were.

```js
const controller = new AbortController();
const part = await plate.joinAsync(pin, 0.05, { signal: controller.signal });
// elsewhere: controller.abort()
```

A plain call runs synchronously on the calling thread, so nothing else on that
thread can abort it while it runs: abort from its own progress callback, give a
`timeout` (seconds), or trigger a `Cancel` from another thread. The `...Async`
twins and the kernel in a worker (`startBlacksmith`) are aborted from the main
thread while they run: the abort triggers a cancel token armed on the worker's
thread (the worker is never terminated), and the promise rejects once the
worker's call has returned.

In the web build (the wasm route) the kernel has no clock: the wrapper keeps a
`timeout`'s deadline itself and checks it at each of the call's progress reports
(with a callback of its own where you gave none), and before and after the call.
A timeout there takes effect at the next progress report, not between them; a
call that reports no progress (`mesh`, `mass`) is checked only before and after.

## Structured diagnostics

`solid.checkDiagnostics(other, operation, tolerance)` is `check` as `Diagnostics`: one
`Diagnostic` per finding -- `level` (`'info'`, `'warning'` or `'error'`), `code` (the finding's
kind), `message`, and the `faces`, `edges` and document `nodes` it names. `doc.diagnostics()`
gives a `Document`'s last evaluation the same way (a failed node a `node_error` naming it), and
a reader `Scene`'s `diagnosticEntries()` gives `diagnostics()` structured. `Diagnostics` is
iterable, has `length`, `at(i)` and `json` (the library's own JSON text), and holds no handle.

```js
for (const d of thin.checkDiagnostics(null, null, 0.05)) {
  if (d.level === 'error') console.log(d.code, d.faces, d.message);
}
```

## TypeScript

Typings ship beside the modules: `import * as cad from 'cadaclysm'`,
`import * as bs from 'cadaclysm/blacksmith'` and `import * as view from 'cadaclysm/view'`.

## Tests and the smoke program

```bash
npm test
node smoke.js [sample] [license]
```

`npm test` runs against the built libraries (`cargo build --release -p cadaclysm-capi -p cadaclysm-blacksmith-capi`
in the repository) with the CI license; it skips when they are not there.
`smoke.js` is the program the release pipeline runs against every release
and the SDK ships in `samples/`: `sample` defaults to `samples/cube.scad`
(relative to the working directory, as the Java and Go smokes do) and
`license` loads into both modules. It prints the version and build date,
opens `sample` with the reader and prints its bounds and meshed triangle
count -- checking both exactly when `sample` is a `cube.scad` -- then builds
a cuboid with the blacksmith, writes it as STEP, and opens that text back
with the reader to print its node count and bounds -- exiting non-zero on
any error. Read it for the smallest complete use of both modules.
