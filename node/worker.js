/**
 * The thread the `*Async` twins run on. One worker per library, started at the
 * first async call and kept; `unref`'d between calls so an idle one never
 * keeps the process alive.
 *
 * Why a worker rather than koffi's own `func.async()`: `cadaclysm_last_error`
 * is thread-local, so a failure's reason has to be read on the thread that
 * failed. Here every op is "the call, then `last_error`, on this thread".
 * Handles cross as their address (a BigInt) -- sound because the scene is
 * `Sync` and a solid is only ever touched by one thread at a time under the
 * owner's `_busy` lock.
 */
import { workerThreads, koffi } from './host.js';
import { load, backend } from './load.js';

const { Worker, isMainThread, parentPort, workerData } = workerThreads;

const workers = new Map(); // module name -> { worker, pending: Map<id, {resolve, reject, onProgress, onOrphan, failed}>, next }

/** Drop `id` from `entry.pending`, and let the worker go idle once nothing is left. */
function settle(entry, id) {
  entry.pending.delete(id);
  if (!entry.pending.size) entry.worker.unref();
}

function get(module) {
  let entry = workers.get(module);
  if (entry) return entry;
  // The worker binds the backend this thread did, before it imports a wrapper.
  const { kind, library } = backend();
  // Not `new Worker(new URL(...))` in one expression: Vite takes that for a browser worker and bundles it.
  const workerUrl = new URL('./worker.js', import.meta.url);
  const worker = new Worker(workerUrl, { workerData: { module, backend: kind, library } });
  entry = { worker, pending: new Map(), next: 1 };
  worker.on('message', (m) => {
    const p = entry.pending.get(m.id);
    if (!p) return;
    if (m.progress) {
      // A caller's callback is arbitrary code; if it throws, the call it was
      // watching is done for -- but the worker is still inside the C call,
      // reading the handles the caller's lock protects. So the entry stays
      // pending (the promise settles only when the worker's own reply lands,
      // and the owner's `finally` releases the lock then, not now); later
      // progress for this id is ignored, and the reply is rejected with the
      // callback's error, its result handed to `onOrphan` so the owning
      // module can free what nobody will ever hold.
      if (p.failed) return;
      try { p.onProgress?.(...m.progress); }
      catch (e) { p.failed = e; }
      return;
    }
    settle(entry, m.id);
    if (p.failed) {
      if ('result' in m) { try { p.onOrphan?.(m.result); } catch (_) { /* the reason below matters more */ } }
      p.reject(p.failed);
    } else if ('error' in m) p.reject(Object.assign(new Error(m.error), { workerErrorName: m.name, cancelled: m.cancelled === true }));
    else p.resolve(m.result);
  });
  // Both handlers only drop *this* entry: after an 'error' has already
  // replaced it, the stale 'exit' that follows must not delete the successor.
  worker.on('error', (e) => {
    for (const p of entry.pending.values()) p.reject(e);
    entry.pending.clear();
    if (workers.get(module) === entry) workers.delete(module);
  });
  // The worker dying outright (crash, forced termination) fires 'exit'
  // without ever firing 'error' for calls already in flight -- without this,
  // those promises would hang forever.
  worker.on('exit', (code) => {
    for (const p of entry.pending.values()) p.reject(new Error(`worker exited with code ${code}`));
    entry.pending.clear();
    if (workers.get(module) === entry) workers.delete(module);
  });
  worker.unref();
  workers.set(module, entry);
  return entry;
}

/**
 * Run `message` (`{ op, ... }`) on the `module` worker; typed-array buffers in
 * `transfer` move rather than copy. `onProgress` receives the worker's
 * progress messages; `onOrphan` receives a result that arrives after
 * `onProgress` threw (the call is rejected with that throw), so its owner can
 * free what the worker built.
 */
export function run(module, message, transfer = [], onProgress = null, onOrphan = null) {
  const entry = get(module);
  const id = entry.next++;
  return new Promise((resolve, reject) => {
    entry.pending.set(id, { resolve, reject, onProgress, onOrphan, failed: null });
    entry.worker.ref();
    try {
      entry.worker.postMessage({ id, ...message }, transfer);
    } catch (e) {
      // A non-cloneable value in `message` (an options object holding a
      // function, say) throws synchronously from `postMessage` itself --
      // the worker never sees this call, so undo the bookkeeping above.
      settle(entry, id);
      reject(e);
    }
  });
}

if (!isMainThread) {
  await load({ backend: workerData.backend, library: workerData.library });
  const mod = workerData.module === 'reader' ? await import('./cadaclysm.js') : await import('./cadaclysm_blacksmith.js');
  const buffersOf = (obj) => [...new Set(Object.values(obj).filter((v) => ArrayBuffer.isView(v)).map((v) => v.buffer))];

  const ops = workerData.module === 'reader' ? {
    open({ path: p, options }) { const { pointer, schemaPath } = mod._openRaw(p, options); return { address: koffi.address(pointer), schemaPath }; },
    openMemory({ bytes, format, options }) {
      const l = mod._lib();
      const pointer = l.open_memory(bytes, bytes.length, format, mod._options(options));
      if (!pointer) throw new mod.CadaclysmError(mod._lastError() || 'open_memory');
      return { address: koffi.address(pointer) };
    },
    // `address` (a BigInt) is accepted directly by koffi wherever a pointer argument
    // is expected -- `koffi.as()` cannot rebuild an external pointer from a raw
    // address (it only tags an existing value for a call), so there is nothing to
    // convert here.
    realizeAll({ address }) { return mod._lib().realize_all(address); },
    mesh({ address, node }) { return plain(mod._meshOf(mod._lib().node_mesh(address, node))); },
    // `mesh64` copies the document's own f64 mesh out (the exact values `mesh`'s
    // narrowed floats come from), and is null where the node has nothing to mesh
    // (`Node.mesh64`'s own check on `positions`).
    mesh64({ address, node }) {
      const raw = mod._lib().node_mesh64(address, node);
      return raw.positions == null ? null : plain(mod._mesh64Of(raw));
    },
    meshLod({ address, node, level }) { return plain(mod._meshOf(mod._lib().node_mesh_lod(address, node, level))); },
    saveMesh({ address, node, path: p, format }) {
      if (!mod._lib().node_save_mesh(address, node, p, format)) throw new mod.CadaclysmError(mod._lastError() || `could not write ${p}`);
      return true;
    },
    save({ address, path: p, format }) {
      if (!mod._lib().scene_save(address, p, format)) throw new mod.CadaclysmError(mod._lastError() || `could not write ${p}`);
      return true;
    },
    // `node` is only present for `Node.svgAsync`; `Scene.svgAsync` leaves it out.
    svg({ address, node, options }) {
      const l = mod._lib();
      const ptr = node === undefined ? l.scene_svg_text(address, options) : l.node_svg_text(address, node, options);
      if (ptr == null) throw new mod.CadaclysmError(mod._lastError() || 'svg');
      return mod._text(ptr);
    },
  } : {
    // `a`/`b`/`handles` are BigInt addresses, which koffi accepts directly
    // wherever a `CadaclysmBlacksmithSolid *` argument is expected -- no cast needed.
    combine({ which, a, b, tolerance }, progress) {
      const r = mod._lib()[which](a, b, tolerance, progress, null);
      if (!r) throw new mod.BuildError(mod._lastError() || which);
      return { address: koffi.address(r) };
    },
    trim({ a, b, keepInside, tolerance }, progress) {
      const r = mod._lib().trim(a, b, keepInside, tolerance, progress, null);
      if (!r) throw new mod.BuildError(mod._lastError() || 'trim');
      return { address: koffi.address(r) };
    },
    fillet({ a, edges, radius, tolerance }, progress) {
      const r = mod._lib().fillet(a, edges, edges.length, radius, tolerance, progress, null);
      if (!r) throw new mod.BuildError(mod._lastError() || 'fillet');
      return { address: koffi.address(r) };
    },
    chamfer({ a, edges, distance, tolerance }) {
      const r = mod._lib().chamfer(a, edges, edges.length, distance, tolerance);
      if (!r) throw new mod.BuildError(mod._lastError() || 'chamfer');
      return { address: koffi.address(r) };
    },
    shell({ a, thickness, open, tolerance }, progress) {
      const r = mod._lib().shell(a, thickness, open, open.length, tolerance, progress, null);
      if (!r) throw new mod.BuildError(mod._lastError() || 'shell');
      return { address: koffi.address(r) };
    },
    thicken({ a, thickness, tolerance }, progress) {
      const r = mod._lib().thicken(a, thickness, tolerance, progress, null);
      if (!r) throw new mod.BuildError(mod._lastError() || 'thicken');
      return { address: koffi.address(r) };
    },
    mesh({ a, tolerance }) {
      const m = mod._lib().mesh(a, tolerance);
      if (m.positions == null) throw new mod.BuildError(mod._lastError() || 'mesh');
      const n = m.vertex_count;
      return {
        positions: mod._floats(m.positions, n * 3) ?? new Float32Array(0),
        normals: mod._floats(m.normals, n * 3) ?? new Float32Array(0),
        indices: mod._uint32s(m.indices, m.index_count) ?? new Uint32Array(0),
        vertexCount: n, indexCount: m.index_count,
      };
    },
    // `mesh64`: the same tessellation's own double positions/normals, from the same cache.
    mesh64({ a, tolerance }) {
      const m = mod._lib().mesh64(a, tolerance);
      if (m.positions == null) throw new mod.BuildError(mod._lastError() || 'mesh64');
      const n = m.vertex_count;
      return {
        positions: mod._doublesAt(m.positions, n * 3) ?? new Float64Array(0),
        normals: mod._doublesAt(m.normals, n * 3) ?? new Float64Array(0),
        indices: mod._uint32s(m.indices, m.index_count) ?? new Uint32Array(0),
        vertexCount: n, indexCount: m.index_count,
      };
    },
    step({ handles, schemaText, unit }) {
      const text = mod._lib().step(handles, handles.length, schemaText, unit);
      if (text == null) throw new mod.BuildError(mod._lastError() || 'step');
      return text;
    },
    sat({ handles, unit }) {
      const text = mod._lib().sat_text(handles, handles.length, unit);
      if (text == null) throw new mod.BuildError(mod._lastError() || 'sat_text');
      return text;
    },
    // `handles` (solids) and `profileHandles` are each BigInt addresses; either may be
    // left out (a bare `Solid.svgAsync`, a bare `Profile.svgAsync`). Always
    // `drawing_svg_text`, same as the sync `writeSvgText` -- it refuses in the same words
    // `svg_text` always did.
    svg({ handles = [], profileHandles = [], options }) {
      const text = mod._lib().drawing_svg_text(handles, handles.length, profileHandles, profileHandles.length, options);
      if (text == null) throw new mod.BuildError(mod._lastError() || 'svg_text');
      return text;
    },
  };

  /** A `Mesh` as a plain object of typed arrays, for the structured clone. */
  function plain(mesh) { return { positions: mesh.positions, normals: mesh.normals, uvs: mesh.uvs, colors: mesh.colors, indices: mesh.indices, vertexCount: mesh.vertexCount, indexCount: mesh.indexCount }; }

  parentPort.on('message', (m) => {
    const progress = (phase, done, total) => parentPort.postMessage({ id: m.id, progress: [String(phase), Number(done), Number(total)] });
    // `cancel`: the address of a kernel cancel token the caller's thread made and triggers on
    // abort -- armed here, on the thread making the call, around it
    const l = m.cancel != null ? mod._lib() : null;
    if (l) l.cancel_arm(m.cancel);
    try {
      const result = ops[m.op](m, m.withProgress ? progress : null);
      const transfer = result && typeof result === 'object' ? buffersOf(result).filter((b) => b.byteLength) : [];
      parentPort.postMessage({ id: m.id, result }, transfer);
    } catch (e) {
      const cancelled = l != null && Boolean(l.last_error_cancelled());
      parentPort.postMessage({ id: m.id, error: e.message || e.name, name: e.name, cancelled });
    } finally {
      if (l) l.cancel_disarm();
    }
  });
}
