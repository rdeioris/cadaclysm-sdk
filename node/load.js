// The one backend all three areas share: native (koffi over the platform library) or wasm.
// `await load()` once, before any other call, in Node and in a browser alike.
import * as host from './host.js';

export class LoadError extends Error { constructor(m) { super(m); this.name = 'LoadError'; } }

let state = null;
let loading = null;
const modules = { reader: null, view: null };

async function initWasm(mod) {
  // A module its page already instantiated (a worker's own `init()`), marked so: not again.
  if (mod.__cadaclysmReady) return;
  if (typeof mod.initSync === 'function' && mod.wasmUrl && host.isNode) {
    mod.initSync({ module: host.readWasm(mod.wasmUrl) });
  } else if (typeof mod.default === 'function') {
    await mod.default(mod.wasmUrl ? { module_or_path: mod.wasmUrl } : undefined);
  } // else: a module already initialised (wasm-bindgen's nodejs target): nothing to do
}

async function nativeFound(library) {
  if (library) {
    // A path that exists and, for a directory, holds a cadaclysm library: the native package.
    try {
      if (!host.fs.existsSync(library)) return false;
      if (!host.fs.statSync(library).isDirectory()) return true;
      return host.fs.readdirSync(library).some((f) => /cadaclysm|kernel/i.test(f));
    } catch { return false; }
  }
  const bs = await import('./cadaclysm_blacksmith.js');
  try { bs.libraryPath(); return true; } catch { return false; }
}

async function applyLicense(license) {
  let text = String(license);
  if (!text.trimStart().startsWith('-----BEGIN')) {
    if (host.isNode && !/^https?:/.test(text)) text = host.fs.readFileSync(text, 'utf8');
    else { const r = await fetch(license); if (!r.ok) throw new LoadError(`license: HTTP ${r.status}`); text = await r.text(); }
  }
  const bs = await import('./cadaclysm_blacksmith.js');
  bs.license(text);
  // Natively the reader holds its own license slot (a separate library in some flavours).
  if (modules.reader && state?.kind === 'native') modules.reader.license(text);
}

export function load(options = {}) {
  if (loading) return loading;
  loading = (async () => {
    const { backend: wanted = 'auto', wasm, license, library = null, files } = options;
    if (!['auto', 'native', 'wasm'].includes(wanted)) throw new LoadError("backend must be 'auto', 'native' or 'wasm'");
    if (files) host.setFiles(files);
    let kind = wanted;
    if (kind === 'auto') {
      kind = 'native';
      if (!host.isNode) kind = 'wasm';
      else if (!(await nativeFound(library))) {
        if (wasm || (await host.importOptional('@cadaclysm/wasm'))) kind = 'wasm';
        else throw new LoadError('no native library and no wasm build found: install the platform package (npm install cadaclysm, or @cadaclysm/<platform>) or set CADACLYSM_LIBRARY, or install the wasm build (npm install @cadaclysm/wasm) or pass load({ wasm })');
      }
    }
    if (kind === 'native' && !host.isNode) throw new LoadError('the native backend runs only in Node.js');
    let mod = null;
    if (kind === 'wasm') {
      if (!wasm && !host.isNode) throw new LoadError("in a browser pass the wasm package: load({ backend: 'wasm', wasm: await import('@cadaclysm/wasm') })");
      mod = wasm ?? (await host.importOptional('@cadaclysm/wasm'));
      if (!mod) throw new LoadError('the wasm backend needs a wasm package: npm install @cadaclysm/wasm, or pass load({ wasm })');
      await initWasm(mod);
    }
    state = { kind, library, wasm: mod };
    if (host.isNode && kind === 'native') {
      // A file copied without its siblings (the reader alone, say) loads without them.
      const sibling = (p, file) => p.catch((e) => {
        if (e?.code === 'ERR_MODULE_NOT_FOUND' && String(e.message).includes(file)) return null;
        throw e;
      });
      modules.reader = await sibling(import('./cadaclysm.js'), 'cadaclysm.js');
      modules.view = await sibling(import('./cadaclysm_view.js'), 'cadaclysm_view.js');
    }
    if (license !== undefined && license !== null) {
      try { await applyLicense(license); }
      catch (e) { console.warn(`cadaclysm: license not loaded -- ${e?.message ?? e}; running unlicensed`); }
    }
    return { kind };
  })();
  loading.catch(() => { loading = null; state = null; });
  return loading;
}

export function loaded() { return state !== null; }

export function backend() {
  if (!state) throw new LoadError('call await load() before using cadaclysm');
  return state;
}

export function wasmModule() { return state?.wasm ?? null; }

function area(name) {
  const m = modules[name];
  if (m) return m;
  const what = name === 'reader' ? 'the reader' : 'the view';
  if (name === 'view' && (state?.kind === 'wasm' || !host.isNode)) throw new LoadError('the browser view is not made through this call: use await View.create(canvas) and view.showSolid(solid) (cadaclysm/view)');
  if (state?.kind === 'wasm') throw new LoadError(`${what} is not available over the wasm yet`);
  throw new LoadError(host.isNode ? 'call await load() before using cadaclysm' : `${what} is not available in the browser yet`);
}
export function readerModule() { return area('reader'); }
export function viewModule() { return area('view'); }

export function _resetForTests() { state = null; loading = null; modules.reader = null; modules.view = null; }
