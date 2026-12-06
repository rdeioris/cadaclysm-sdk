// The host: what differs between Node.js and a browser, in one place. Nothing else in the
// package touches node:* or `process`. Node's modules are imported with a non-literal
// specifier, so a bundler building for a browser neither resolves nor bundles them.

export const isNode = typeof process === 'object' && !!process?.versions?.node;

const nodeImport = (name) => import(/* @vite-ignore */ /* webpackIgnore: true */ name);

/** `import(name)`, or null when it fails (a package not installed). */
export async function importOptional(name) {
  try { return await nodeImport(name); } catch { return null; }
}

const base = (p) => String(p).split(/[\\/]/).pop();

/** The browser's `fs`: reads and writes `files`, keyed by base name. */
export function browserFs(files) {
  const bytes = (v) => (typeof v === 'string' ? new TextEncoder().encode(v) : v);
  return {
    readFileSync(p, encoding) {
      const v = files.get(base(p));
      if (v == null) throw new Error(`ENOENT: ${base(p)} -- hand the file to load({ files })`);
      if (encoding) return typeof v === 'string' ? v : new TextDecoder().decode(v);
      return bytes(v);
    },
    writeFileSync(p, data) { files.set(base(p), typeof data === 'string' ? data : new Uint8Array(data)); },
    existsSync(p) { return files.has(base(p)); },
    statSync(p) {
      if (!files.has(base(p))) throw new Error(`ENOENT: ${base(p)}`);
      return { isDirectory: () => false, isFile: () => true, size: bytes(files.get(base(p))).length };
    },
  };
}

const browserPath = {
  sep: '/',
  basename: (p, ext) => { const b = base(p); return ext && b.endsWith(ext) ? b.slice(0, -ext.length) : b; },
  extname: (p) => { const b = base(p); const at = b.lastIndexOf('.'); return at > 0 ? b.slice(at) : ''; },
  dirname: (p) => String(p).replace(/[\\/][^\\/]*$/, '') || '.',
  join: (...parts) => parts.join('/'),
  resolve: (...parts) => parts.join('/'),
};

let files = new Map();
export function setFiles(map) { files = map; if (!isNode) fs = browserFs(files); }

export let fs = isNode ? await nodeImport('node:fs') : browserFs(files);
export const path = isNode ? await nodeImport('node:path') : browserPath;
export const workerThreads = isNode ? await nodeImport('node:worker_threads') : null;
const url = isNode ? await nodeImport('node:url') : null;
export const koffi = isNode ? ((await importOptional('koffi'))?.default ?? null) : null;
export const env = isNode ? process.env : {};
const osModule = isNode ? await nodeImport('node:os') : null;
/** The temporary directory: the system's in Node, `/tmp` (the browser fs keys by base name) elsewhere. */
export const tmpdir = () => (isNode ? osModule.tmpdir() : '/tmp');
export const zlib = isNode ? await nodeImport('node:zlib') : null;
export const bufferConstants = isNode ? (await nodeImport('node:buffer')).constants : null;
export const createRequire = isNode ? (await nodeImport('node:module')).createRequire : null;
const cryptoModule = isNode ? await nodeImport('node:crypto') : null;
/** A random UUID: the platform's `crypto.randomUUID`, else Node's `node:crypto` (Node 18 has no global one unflagged). */
export function randomUUID() {
  if (typeof globalThis.crypto?.randomUUID === 'function') return globalThis.crypto.randomUUID();
  if (cryptoModule) return cryptoModule.randomUUID();
  throw new Error('no crypto.randomUUID on this host');
}

let muslAnswer;
/** Whether this is Linux on musl (Alpine and other musl distributions) rather than glibc: Node's
 * own report names the glibc it runs on and says nothing on musl, and musl's dynamic loader in
 * /lib is the second witness. Asked once. */
export function isMusl() {
  if (muslAnswer !== undefined) return muslAnswer;
  muslAnswer = false;
  if (!isNode || process.platform !== 'linux') return muslAnswer;
  try {
    const header = process.report?.getReport?.().header;
    if (header?.glibcVersionRuntime) return muslAnswer;
  } catch { /* no report: ask the file system */ }
  try {
    muslAnswer = fs.readdirSync('/lib').some((name) => /^ld-musl-.*\.so\.1$/.test(name));
  } catch { /* no /lib: not musl as far as anyone can tell */ }
  return muslAnswer;
}

/** This platform's native package: `@cadaclysm/<platform>-<arch>`, with `-musl` on musl Linux. */
export function platformPackageName() {
  return `@cadaclysm/${process.platform}-${process.arch}${isMusl() ? '-musl' : ''}`;
}

/** The folder of this platform's native package (`platformPackageName()`), or null where none is installed. */
export function platformPackageDir() {
  if (!isNode) return null;
  try {
    return path.dirname(createRequire(import.meta.url).resolve(`${platformPackageName()}/package.json`));
  } catch { return null; }
}

/** The directory holding the module at `metaUrl`. */
export function here(metaUrl) {
  return isNode ? path.dirname(url.fileURLToPath(metaUrl)) : new URL('.', metaUrl).href;
}

/** A wasm file's bytes, in Node. */
export function readWasm(wasmUrl) { return fs.readFileSync(wasmUrl); }
