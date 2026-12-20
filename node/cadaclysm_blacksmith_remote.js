// The kernel in a worker: the core both halves share. The page half (`connect`) hands out
// proxies whose calls are recorded and sent to the worker in one batch per microtask; the
// worker half (`serve`) runs them, in order, against the SDK's sync wrapper
// (cadaclysm_blacksmith.js) and keeps what they return in a table by id. `await` on a
// recorded call fetches its result: plain data by value (typed arrays a call returns whole
// are moved; a field read is copied), a wrapper object as a remote handle whose calls are
// recorded the same way. A class instance with no methods (a mesh's arrays) is plain data.
// Spec: docs/superpowers/specs/2026-11-07-async-kernel-in-a-worker-design.md.
//
// Transport-free: an endpoint is `{ post(message, transfer), listen(fn), close() }`, which
// `endpointOf` makes from a MessagePort, a Worker or a worker's `self`. An ES module with no
// imports: it runs as it is in Node and in a browser.
//
// The protocol, page to worker:
//   { kind: "batch", ops: [{ id, op: "get"|"call"|"apply"|"new", target, name?, args? }] }
//       target is { root: name } (an export) or { id } (an earlier result)
//   { kind: "fetch", id }  -> { kind: "result", id, ok, value? | error? }
//   { kind: "abort", sid }  the page's AbortSignal `sid` aborted: handled at once, not queued
//   { kind: "release", ids, dispose }
//       dispose true (an explicit dispose): each object is freed ([Symbol.dispose]) once no
//       id holds it; false (a collection): only the ids go, the objects are left to the
//       worker's own GC -- a live object may still hold one as its own
// Worker to page:
//   { kind: "hello", exports: [{ name, kind: "function"|"object"|"data"|"error", value?, parent? }] }
//   { kind: "fail", error }      the worker cannot serve (`failServe`): connect rejects
//   { kind: "event", cb, args }  a progress callback's call
//   { kind: "drop", cbs }        the call those callbacks belonged to is over
// A reference inside an argument or a value is tagged: { __cadaclysmRef: id, cls?, snapshot?,
// items? }, { __cadaclysmRoot: name }, { __cadaclysmFn: cb }, { __cadaclysmSignal: sid, aborted, flag }.
//
// Cancelling: an AbortSignal in an argument (the wrapper's `{ progress, signal }` options) crosses
// as a stand-in the worker turns into a signal of its own, which the sync wrapper arms a kernel
// cancel token on. Aborting the page's signal posts `abort`, and -- where a SharedArrayBuffer
// can cross -- sets the stand-in's shared `flag`, which the worker reads at each progress report
// of the call, so a call already running in the worker is cancelled at its next report, not
// after it. Either way the page's promise rejects with an `AbortError` (its `cause` the signal's
// `reason`) once the worker's answer is in -- never by terminating the worker.

const REF = '__cadaclysmRef';
const ROOT = '__cadaclysmRoot';
const FN = '__cadaclysmFn';
const SIGNAL = '__cadaclysmSignal';
// As the wrapper names them (cadaclysm_blacksmith.js), so `[DISPOSE]` reaches its objects.
const DISPOSE = typeof Symbol.dispose === 'symbol' ? Symbol.dispose : Symbol.for('nodejs.dispose');
const ASYNC_DISPOSE = typeof Symbol.asyncDispose === 'symbol' ? Symbol.asyncDispose : Symbol.for('nodejs.asyncDispose');
const INSPECT = Symbol.for('nodejs.util.inspect.custom');
// The kernel object's own members, and those the shells add (plans 2, 3): no export may
// take one of these names (`then` too: a thenable kernel object would be awaited away).
const RESERVED = new Set(['then', 'name', 'terminate', 'isA', 'transfer', 'Terminated', 'files', 'show', 'attachViewer', 'viewerPort', 'clear']);
// Frames from this file are cut from an error's stack, so it starts at the caller's line.
const CORE_FILE = 'cadaclysm_blacksmith_remote';
// Every proxy any kernel made -> its node; a node's `owner` is the kernel object.
const NODES = new WeakMap();
let connected = 0;

class Terminated extends Error {
  constructor(message) { super(message); this.name = 'Terminated'; }
}

/** `kernel.transfer(view)`: an argument whose buffer is moved, not copied. */
class Transfer {
  constructor(value) {
    if (!(ArrayBuffer.isView(value) || value instanceof ArrayBuffer)) throw new TypeError('transfer: pass a typed array or an ArrayBuffer');
    this.value = value;
  }
}

/** An endpoint over a MessagePort (Node's or the web's), a Worker, or a worker's `self`. */
function endpointOf(port) {
  const node = typeof port.on === 'function';
  return {
    post(message, transfer = []) { port.postMessage(message, transfer); },
    listen(fn) {
      if (node) { port.on('message', fn); return; }
      port.addEventListener('message', (event) => fn(event.data));
      if (typeof port.start === 'function') port.start();
    },
    close() { if (typeof port.close === 'function') port.close(); },
  };
}

// ---- shared ----

const isPrimitive = (v) => v === null || (typeof v !== 'object' && typeof v !== 'function' && typeof v !== 'symbol');

/** What crosses by value whole: primitives, typed arrays, buffers, arrays and plain objects of those. */
function isPlainData(value) {
  if (isPrimitive(value)) return true;
  if (typeof value !== 'object') return false;
  if (ArrayBuffer.isView(value) || value instanceof ArrayBuffer) return true;
  if (Array.isArray(value)) return value.every(isPlainData);
  const proto = Object.getPrototypeOf(value);
  return (proto === Object.prototype || proto === null) && Object.keys(value).every((k) => isPlainData(value[k]));
}

/** A container walked through: an array or a plain object. */
function isContainer(value) {
  if (value === null || typeof value !== 'object' || ArrayBuffer.isView(value) || value instanceof ArrayBuffer) return false;
  if (Array.isArray(value)) return true;
  const proto = Object.getPrototypeOf(value);
  return proto === Object.prototype || proto === null;
}

/**
 * A class instance that is only data: no method up its prototype chain (a function-valued
 * property other than `constructor`; getters are data) and no `[DISPOSE]`. It crosses by value,
 * its own fields and its getters' values (the wrapper's SubdMesh, Curve, Chain).
 */
function isDataClass(value) {
  if (value === null || typeof value !== 'object' || ArrayBuffer.isView(value) || value instanceof ArrayBuffer || isContainer(value)) return false;
  if (typeof value[DISPOSE] === 'function') return false;
  for (let p = Object.getPrototypeOf(value); p && p !== Object.prototype; p = Object.getPrototypeOf(p)) {
    for (const key of Reflect.ownKeys(p)) {
      if (key === 'constructor') continue;
      const d = Object.getOwnPropertyDescriptor(p, key);
      if ('value' in d && typeof d.value === 'function') return false;
    }
  }
  return true;
}

/** An object the worker keeps and the page gets a handle on: anything else that is not a primitive. */
function isWrapper(value) {
  if (isPrimitive(value) || typeof value === 'symbol') return false;
  if (typeof value === 'function') return true;
  return !(ArrayBuffer.isView(value) || value instanceof ArrayBuffer || isContainer(value) || isDataClass(value));
}

/** The constructor names up `value`'s prototype chain, nearest first. */
function classChain(value) {
  const names = [];
  for (let p = Object.getPrototypeOf(value); p && p !== Object.prototype && p !== Function.prototype; p = Object.getPrototypeOf(p)) {
    if (p.constructor && p.constructor.name) names.push(p.constructor.name);
  }
  if (!names.length) names.push(typeof value === 'function' ? 'Function' : 'Object');
  return names;
}

/** A function's parameter names, as written (`progress = null` -> "progress"); "" where unnamed (destructured). */
function paramNames(fn) {
  const src = Function.prototype.toString.call(fn);
  let at;
  if (/^class[\s{]/.test(src)) {
    at = src.indexOf('constructor(');
    if (at < 0) return [];
    at += 'constructor'.length;
  } else {
    at = src.indexOf('(');
    const arrow = src.indexOf('=>');
    if (arrow >= 0 && (at < 0 || arrow < at)) {
      const m = /^\s*(?:async\s+)?([A-Za-z_$][\w$]*)\s*=>/.exec(src);
      return m ? [m[1]] : [];
    }
  }
  const pieces = [];
  let depth = 0;
  let piece = '';
  let quote = null;
  for (let i = at + 1; i < src.length; i++) {
    const c = src[i];
    if (quote) {
      piece += c;
      if (c === '\\') piece += src[++i];
      else if (c === quote) quote = null;
      continue;
    }
    if (c === '"' || c === "'" || c === '`') { quote = c; piece += c; continue; }
    if (c === '(' || c === '[' || c === '{') depth++;
    else if (c === ')' || c === ']' || c === '}') {
      if (depth === 0) { if (piece.trim()) pieces.push(piece); break; }
      depth--;
    } else if (c === ',' && depth === 0) { pieces.push(piece); piece = ''; continue; }
    piece += c;
  }
  return pieces.map((p) => ((/^\s*(?:\.\.\.)?\s*([A-Za-z_$][\w$]*)/.exec(p) || [])[1] || ''));
}

/** An error as it crosses: its class, name, message, plain own fields and the worker's stack. */
function encodeError(error) {
  const e = error instanceof Error ? error : new Error(String(error));
  const props = {};
  for (const k of Object.keys(e)) if (k !== 'stack' && k !== 'message' && isPlainData(e[k])) props[k] = e[k];
  return { cls: classChain(e)[0], name: e.name, message: e.message, props, stack: String(e.stack || '') };
}

/** An error rebuilt on the page as its class from `errors`; its stack the call's site when recorded. */
function rebuildError(error, errors, recordedAt) {
  let e;
  if (error.name === 'AbortError') e = abortError(error.message, undefined);   // its name is the class's own
  else {
    const C = errors[error.cls] || Error;
    e = new C(error.message);
    if (e.name !== error.name) e.name = error.name;
  }
  Object.assign(e, error.props);
  e.kernelStack = error.stack;
  if (recordedAt && typeof recordedAt.stack === 'string') {
    const frames = recordedAt.stack.split('\n').slice(1).filter((line) => !line.includes(CORE_FILE));
    try { e.stack = `${e.name}: ${e.message}\n${frames.join('\n')}`; } catch (_) { /* a read-only stack */ }
  }
  return e;
}
const BUILTIN_ERRORS = { Error, TypeError, RangeError, ReferenceError, SyntaxError };

const isAbortSignal = (v) => typeof AbortSignal === 'function' && v instanceof AbortSignal;
/** The `AbortError` a cancelled call rejects with: a `DOMException` where there is one, `cause` set. */
function abortError(message, cause) {
  const e = typeof DOMException === 'function' ? new DOMException(message, 'AbortError') : Object.assign(new Error(message), { name: 'AbortError' });
  Object.defineProperty(e, 'cause', { value: cause, writable: true, configurable: true });
  return e;
}

// ---- the worker half ----

/** Serve the wrapper's `exports` over `endpoint`: post the hello, then answer the page. */
function serve(endpoint, exports) {
  const table = new Map();   // id -> { ok, value | error, op, delivered }
  const counts = new Map();  // wrapper object -> how many table entries hold it
  const wanted = new WeakSet(); // wrapper objects the page disposed explicitly: freed at count 0
  const moved = new WeakSet();  // buffers already moved to the page: never transferred twice
  let nextId = -1;           // ids for wrapper objects found inside a fetched value
  const live = new Map();    // page signal id -> the worker's AbortControllers standing in for it now
  const abortedSids = new Set(); // page signals that have aborted (an abort may beat its batch here)
  const polls = new WeakMap(); // a stand-in signal -> { flag, controller }: polled at each progress report

  const hello = [];
  for (const name of Object.keys(exports)) {
    if (name.startsWith('_')) continue;
    const value = exports[name];
    if (typeof value === 'function' && (value === Error || value.prototype instanceof Error)) {
      const parent = Object.getPrototypeOf(value);
      hello.push({ name, kind: 'error', parent: parent !== Error && exports[parent.name] === parent ? parent.name : null });
    } else if (typeof value === 'function') hello.push({ name, kind: 'function' });
    else if (isPlainData(value)) hello.push({ name, kind: 'data', value });
    else hello.push({ name, kind: 'object' });
  }
  endpoint.post({ kind: 'hello', exports: hello });

  let chain = Promise.resolve();
  endpoint.listen((message) => {
    // an abort is not queued behind the batches: those still waiting see their signal aborted
    if (message.kind === 'abort') { abortSignal(message.sid); return; }
    chain = chain.then(() => handle(message)).catch((error) => { if (typeof console !== 'undefined') console.error(error); });
  });

  const abortReason = () => abortError('aborted on the page', undefined);
  function abortSignal(sid) {
    abortedSids.add(sid);
    for (const c of live.get(sid) || []) if (!c.signal.aborted) c.abort(abortReason());
  }
  /** The worker's own signal for the page's stand-in, aborted already where the page's is. */
  function signalOf(stand, scope) {
    const sid = stand[SIGNAL];
    const c = new AbortController();
    if (stand.aborted || abortedSids.has(sid) || (stand.flag && Atomics.load(stand.flag, 0))) c.abort(abortReason());
    let set = live.get(sid);
    if (!set) live.set(sid, set = new Set());
    set.add(c);
    scope.push([sid, c]);
    if (stand.flag) polls.set(c.signal, { flag: stand.flag, controller: c });
    return c.signal;
  }
  function forget(scope) {
    for (const [sid, c] of scope) {
      const set = live.get(sid);
      if (set) { set.delete(c); if (!set.size) live.delete(sid); }
    }
  }
  /** A progress callback that posts the page's callback `cb` its call. */
  function forward(cb) {
    return (...a) => { try { endpoint.post({ kind: 'event', cb, args: a }); } catch (_) { /* an uncloneable argument is dropped */ } };
  }

  async function handle(message) {
    if (message.kind === 'batch') { for (const op of message.ops) await run(op); }
    else if (message.kind === 'fetch') fetch(message.id);
    else if (message.kind === 'release') { for (const id of message.ids) release(id, message.dispose === true); }
  }

  /**
   * Every wrapper object in `value`, through arrays, plain objects and data-class instances (their
   * own fields only: a getter may make a new object each read, and retain and drop must agree).
   */
  function each(value, fn) {
    if (isWrapper(value)) fn(value);
    else if (Array.isArray(value)) { for (const v of value) each(v, fn); }
    else if (isContainer(value) || isDataClass(value)) { for (const k of Object.keys(value)) each(value[k], fn); }
  }
  function retain(object) { counts.set(object, (counts.get(object) || 0) + 1); }
  // An object leaves the table at count 0, but is freed only if the page asked: one it merely
  // collected may still be held by a live object as its own.
  function drop(object) {
    const left = counts.get(object) - 1;
    if (left > 0) { counts.set(object, left); return; }
    counts.delete(object);
    if (wanted.has(object) && typeof object[DISPOSE] === 'function') {
      try { object[DISPOSE](); } catch (_) { /* freeing is best effort: the page has let go */ }
    }
  }
  function store(id, slot) {
    table.set(id, slot);
    if (slot.ok) each(slot.value, retain);
  }
  function release(id, dispose) {
    const slot = table.get(id);
    if (!slot) return;
    table.delete(id);
    if (!slot.ok) return;
    if (dispose) each(slot.value, (object) => wanted.add(object));
    each(slot.value, drop);
  }

  function valueOf(id) {
    const slot = table.get(id);
    if (!slot) throw new Error(`#${id} was released`);
    if (!slot.ok) throw slot.error;
    if (slot.delivered) throw new Error(`#${id}'s value was moved to the page; pass the page's copy`);
    return slot.value;
  }
  function target(t) {
    if ('root' in t) {
      if (t.root.startsWith('_') || !Object.prototype.hasOwnProperty.call(exports, t.root)) throw new ReferenceError(`no export ${t.root}`);
      return exports[t.root];
    }
    return valueOf(t.id);
  }
  function label(op) {
    let base;
    if ('root' in op.target) base = op.target.root;
    else {
      const slot = table.get(op.target.id);
      base = slot && slot.ok ? classChain(slot.value)[0] : `#${op.target.id}`;
    }
    return op.name === undefined ? base : `${base}.${op.name}`;
  }

  async function run(op) {
    // Every progress callback the page sent with this op, collected before anything can throw:
    // the page drops them on a `drop`, which is sent whatever the outcome.
    const cbs = [];
    for (const arg of op.args || []) {
      if (arg !== null && typeof arg === 'object' && FN in arg && arg[FN]) cbs.push(arg[FN]);
      // the options object's own `progress` (`{ progress, signal }`)
      else if (isContainer(arg) && !Array.isArray(arg) && isContainer(arg.progress) && FN in arg.progress && arg.progress[FN]) cbs.push(arg.progress[FN]);
    }
    const scope = [];   // the signals this op stands in for, forgotten when it is over
    try {
      const where = label(op);
      let value;
      if (op.op === 'get') value = target(op.target)[op.name];
      else if (op.op === 'call') {
        const self = target(op.target);
        const fn = self == null ? undefined : self[op.name];
        if (typeof fn !== 'function') throw new TypeError(`${where} is not a function`);
        value = fn.apply(self, decodeArgs(op.args, fn, where, scope));
      } else if (op.op === 'apply') {
        const fn = target(op.target);
        if (typeof fn !== 'function') throw new TypeError(`${where} is not a function`);
        value = fn(...decodeArgs(op.args, fn, where, scope));
      } else {
        const C = target(op.target);
        value = Reflect.construct(C, decodeArgs(op.args, C, where, scope));
      }
      if (value !== null && typeof value === 'object' && typeof value.then === 'function') value = await value;
      store(op.id, { ok: true, value, op: op.op });
    } catch (error) {
      store(op.id, { ok: false, error, op: op.op });
    }
    forget(scope);
    if (cbs.length) endpoint.post({ kind: 'drop', cbs });
  }

  function decodeArgs(args, fn, where, scope) {
    let names = null;
    return (args || []).map((arg, i) => {
      if (arg !== null && typeof arg === 'object' && FN in arg) {
        names = names || paramNames(fn);
        if (!/^(progress|onProgress)$/.test(names[i] || '')) {
          throw new TypeError(`${where}: argument ${i + 1} is a function; only progress callbacks cross to the kernel worker`);
        }
        return forward(arg[FN]);
      }
      return decode(arg, where, scope, true);
    });
  }
  function decode(value, where, scope, top = false) {
    if (!isContainer(value)) return value;
    if (Array.isArray(value)) return value.map((v) => decode(v, where, scope));
    if (REF in value) return valueOf(value[REF]);
    if (ROOT in value) return target({ root: value[ROOT] });
    if (SIGNAL in value) return signalOf(value, scope);
    if (FN in value) throw new TypeError(`${where}: a function inside an argument cannot cross to the kernel worker`);
    const out = {};
    for (const k of Object.keys(value)) {
      const v = value[k];
      // an argument's options object may carry its progress callback (`{ progress, signal }`)
      out[k] = top && k === 'progress' && isContainer(v) && FN in v && v[FN] ? forward(v[FN]) : decode(v, where, scope);
    }
    // a signal whose abort can be read while the call runs: read it at each progress report
    const polled = top && isAbortSignal(out.signal) ? polls.get(out.signal) : undefined;
    if (polled) {
      const inner = typeof out.progress === 'function' ? out.progress : null;
      out.progress = (...a) => {
        if (!polled.controller.signal.aborted && Atomics.load(polled.flag, 0)) polled.controller.abort(abortReason());
        if (inner) inner(...a);
      };
    }
    return out;
  }

  /** A handle's description: its id, class chain and, for a frozen (value) object, its data. */
  function describe(object, id) {
    const desc = { [REF]: id, cls: classChain(object) };
    if (typeof object === 'object' && Object.isFrozen(object)) {
      const snapshot = {};
      for (const k of Object.keys(object)) {
        const v = object[k];
        if (isPrimitive(v) || ArrayBuffer.isView(v) || (Array.isArray(v) && v.every(isPrimitive))) snapshot[k] = v;
      }
      desc.snapshot = snapshot;
      if (typeof object[Symbol.iterator] === 'function') {
        const items = [...object];
        if (items.every(isPrimitive)) desc.items = items;
      }
    }
    return desc;
  }
  /**
   * A typed array moved, not copied: one that is the whole of a buffer of its own (never a view
   * into wasm memory) and has not been moved before.
   */
  function movable(view) {
    return !(typeof SharedArrayBuffer !== 'undefined' && view.buffer instanceof SharedArrayBuffer)
      && view.byteOffset === 0 && view.byteLength === view.buffer.byteLength && !moved.has(view.buffer);
  }
  /**
   * `value` as it crosses. `ctx.move`: a call's result, whose typed arrays may move -- a field
   * read (`get`) may return an array its object still holds, so it is copied. `ctx.made`
   * collects the ids given to the wrapper objects found inside.
   */
  function out(value, ctx) {
    if (isWrapper(value)) {
      const id = nextId--;
      store(id, { ok: true, value, op: 'get' });
      ctx.made.push(id);
      return describe(value, id);
    }
    if (ArrayBuffer.isView(value)) {
      if (ctx.move && movable(value) && !ctx.transfer.includes(value.buffer)) ctx.transfer.push(value.buffer);
      return value;
    }
    if (Array.isArray(value)) return value.map((v) => out(v, ctx));
    if (isContainer(value)) {
      const o = {};
      for (const k of Object.keys(value)) o[k] = out(value[k], ctx);
      return o;
    }
    if (isDataClass(value)) {
      // Its own fields, then its getters' values, nearest class first.
      const o = {};
      for (const k of Object.keys(value)) o[k] = out(value[k], ctx);
      for (let p = Object.getPrototypeOf(value); p && p !== Object.prototype; p = Object.getPrototypeOf(p)) {
        for (const k of Object.getOwnPropertyNames(p)) {
          const d = Object.getOwnPropertyDescriptor(p, k);
          if (d.get && !Object.prototype.hasOwnProperty.call(o, k)) o[k] = out(value[k], ctx);
        }
      }
      return o;
    }
    return value;
  }
  function fetch(id) {
    const slot = table.get(id);
    const made = [];
    try {
      const value = valueOf(id);
      const transfer = [];
      const move = slot.op === 'call' || slot.op === 'apply' || slot.op === 'new';
      const encoded = isWrapper(value) ? describe(value, id) : out(value, { transfer, made, move });
      endpoint.post({ kind: 'result', id, ok: true, value: encoded }, transfer);
      for (const buffer of transfer) moved.add(buffer);
      if (transfer.length) slot.delivered = true;
    } catch (error) {
      // The page never got the ids `out` made for this value: drop them again.
      for (const m of made) release(m, false);
      endpoint.post({ kind: 'result', id, ok: false, error: encodeError(error) });
    }
  }
}

/** Tell the page this worker cannot serve (its library did not load): `connect` rejects with `error`. */
function failServe(endpoint, error) {
  endpoint.post({ kind: 'fail', error: encodeError(error) });
}

// ---- the page half ----

/** Connect to a worker half over `endpoint`: resolves to the kernel once the hello arrives. */
function connect(endpoint, options = {}) {
  const name = options.name || `kernel ${++connected}`;
  const traces = options.traces !== false;
  return new Promise((resolve, reject) => {
    let receive = null;
    endpoint.listen((message) => {
      if (receive) { receive(message); return; }
      if (message.kind === 'fail') { reject(rebuildError(message.error, BUILTIN_ERRORS, null)); return; }
      if (message.kind !== 'hello') return;
      try {
        const made = makeKernel(endpoint, message.exports, { name, traces, onTerminate: options.onTerminate });
        receive = made.receive;
        resolve(made.kernel);
      } catch (error) { reject(error); }
    });
  });
}

function errorClass(name, Parent) {
  return { [name]: class extends Parent { constructor(message) { super(message); this.name = name; } } }[name];
}

function deepFreeze(value) {
  if (value !== null && typeof value === 'object' && !ArrayBuffer.isView(value)) {
    for (const k of Object.keys(value)) deepFreeze(value[k]);
    Object.freeze(value);
  }
  return value;
}

function makeKernel(endpoint, exports, { name, traces, onTerminate }) {
  const pending = new Map();    // id -> { resolve, reject, node }
  const callbacks = new Map();  // cb -> the page's function
  const errors = { ...BUILTIN_ERRORS };
  let queue = [];
  let transfers = [];
  let scheduled = false;
  let releases = [];
  let releaseScheduled = false;
  let nextId = 1;
  let nextCb = 1;
  let nextSignal = 1;
  const signalIds = new WeakMap(); // the page's AbortSignal -> { sid, flag }
  let encodingSignals = null;      // the signals the op being recorded carries
  let dead = null;
  const registry = new FinalizationRegistry((id) => {
    releases.push(id);
    if (releaseScheduled) return;
    releaseScheduled = true;
    queueMicrotask(() => {
      releaseScheduled = false;
      const ids = releases;
      releases = [];
      if (dead || !ids.length) return;
      flush();
      // A collection only lets go of the ids: the worker frees nothing it may still hold.
      endpoint.post({ kind: 'release', ids, dispose: false });
    });
  });

  const kernel = { name, terminate: () => end(new Terminated(`${name} was terminated`), true), isA, transfer: (v) => new Transfer(v), Terminated };
  Object.defineProperty(kernel, '_fail', { value: (error) => end(error, false) });

  for (const e of exports) if (RESERVED.has(e.name)) throw new Error(`the wrapper exports ${e.name}, a name reserved for the kernel object`);
  const errorExports = exports.filter((e) => e.kind === 'error');
  while (errorExports.length) {
    const before = errorExports.length;
    for (let i = 0; i < errorExports.length; i++) {
      const e = errorExports[i];
      if (e.parent && !errors[e.parent]) continue;
      kernel[e.name] = errors[e.name] = errorClass(e.name, e.parent ? errors[e.parent] : Error);
      errorExports.splice(i--, 1);
    }
    if (errorExports.length === before) throw new Error('the wrapper\'s error classes name parents it does not export');
  }
  const trace = () => (traces ? new Error('recorded here') : null);
  const readOnly = () => { throw new TypeError('remote values are read-only: call a method that returns a new one'); };

  for (const e of exports) {
    if (e.kind === 'data') kernel[e.name] = deepFreeze(e.value);
    else if (e.kind === 'function' || e.kind === 'object') kernel[e.name] = proxyOf({ root: e.name });
  }

  function tag(node) {
    if (node.handle) return `Remote ${node.handle.cls[0]} #${node.slot.id}`;
    if (node.root) return `Remote ${node.root}`;
    if (node.slot) return `Remote #${node.slot.id}`;
    return `Remote .${String(node.name)}`;
  }

  // Only what may be called is a function: an export (a class, a function) and a property
  // read (it may be a method). A call's result and a handle are plain objects, so code that
  // asks `typeof x === 'function'` (assert.rejects, Promise libraries) treats them as values.
  function proxyOf(node) {
    node.owner = kernel;
    const callable = !!(node.root || (node.parent && !node.slot));
    const shell = callable ? function remote() {} : {};
    // Node's util.inspect formats a proxy's target without running its traps: the hook goes there.
    shell[INSPECT] = () => `[${tag(node)}]`;
    const proxy = new Proxy(shell, {
      get: (_, prop) => get(node, prop),
      apply: (_, __, args) => {
        const lazy = node.parent && !node.slot;
        // A lazy node is a property read called as a method: its read's trace is the call's.
        const op = lazy ? { op: 'call', target: targetOf(node.parent), name: node.name, args } : { op: 'apply', target: targetOf(node), args };
        return proxyOf(record(op, lazy ? node.trace : trace()));
      },
      construct: (_, args) => proxyOf(record({ op: 'new', target: targetOf(node), args }, trace())),
      set: readOnly,
      defineProperty: readOnly,
      deleteProperty: readOnly,
    });
    NODES.set(proxy, node);
    return proxy;
  }

  // `then`, `dispose`, `[Symbol.asyncDispose]`, `toString` and the inspect hook are the
  // proxy's own: a wrapper member of one of those names is not reachable remotely.
  function get(node, prop) {
    if (prop === 'then') return node.root || node.handle ? undefined : (resolve, reject) => settle(node).then(resolve, reject);
    if (prop === 'dispose' || prop === ASYNC_DISPOSE) return node.root ? undefined : () => dispose(node);
    if (prop === Symbol.toStringTag) return tag(node);
    if (prop === INSPECT || prop === 'toString') return () => `[${tag(node)}]`;
    const h = node.handle;
    if (h && h.snapshot && Object.prototype.hasOwnProperty.call(h.snapshot, prop)) return h.snapshot[prop];
    if (prop === Symbol.iterator && h && h.items) return function* items() { yield* h.items; };
    if (typeof prop === 'symbol') return undefined;
    return proxyOf({ parent: node, name: prop, trace: trace() });
  }

  function record(op, recordedAt) {
    const slot = { id: nextId++, disposed: false };
    const node = { slot, trace: recordedAt };
    if (dead) return node;
    op.id = slot.id;
    const signals = [];
    encodingSignals = signals;
    try {
      if (op.args) op.args = op.args.map((a) => encode(a, true));
    } finally { encodingSignals = null; }
    if (signals.length) slot.signals = signals;
    queue.push(op);
    registry.register(slot, slot.id, slot);
    if (!scheduled) { scheduled = true; queueMicrotask(flush); }
    return node;
  }

  function slotOf(node) {
    if (!node.slot) node.slot = record({ op: 'get', target: targetOf(node.parent), name: node.name }, node.trace).slot;
    if (node.slot.disposed) throw new TypeError(`[${tag(node)}] was disposed`);
    return node.slot;
  }
  function targetOf(node) {
    return node.root ? { root: node.root } : { id: slotOf(node).id };
  }

  /** The stand-in for `signal`: its id, whether it has aborted, and a shared flag where one can cross. */
  function signalRef(signal) {
    let entry = signalIds.get(signal);
    if (!entry) {
      const flag = typeof SharedArrayBuffer === 'function' ? new Int32Array(new SharedArrayBuffer(4)) : null;
      entry = { sid: nextSignal++, flag };
      signalIds.set(signal, entry);
      const onAbort = () => {
        if (entry.flag) Atomics.store(entry.flag, 0, 1);
        if (dead) return;
        flush(); // what was recorded with this signal goes first, so the abort finds it
        try { endpoint.post({ kind: 'abort', sid: entry.sid }); } catch (_) { /* closed */ }
      };
      if (signal.aborted) { if (entry.flag) Atomics.store(entry.flag, 0, 1); } else signal.addEventListener('abort', onAbort, { once: true });
    }
    if (encodingSignals) encodingSignals.push(signal);
    return { [SIGNAL]: entry.sid, aborted: signal.aborted, flag: entry.flag };
  }

  function encode(value, top) {
    const node = (typeof value === 'function' || (value !== null && typeof value === 'object')) ? NODES.get(value) : undefined;
    if (node) {
      if (node.owner !== kernel) throw new TypeError(`a value from ${node.owner.name} cannot be passed to ${name}: move it through a file`);
      return node.root ? { [ROOT]: node.root } : { [REF]: slotOf(node).id };
    }
    if (value instanceof Transfer) {
      const buffer = ArrayBuffer.isView(value.value) ? value.value.buffer : value.value;
      if (!transfers.includes(buffer)) transfers.push(buffer);
      return value.value;
    }
    if (isAbortSignal(value)) return signalRef(value);
    if (typeof value === 'function') {
      if (!top) return { [FN]: 0 };
      const cb = nextCb++;
      callbacks.set(cb, value);
      return { [FN]: cb };
    }
    if (!isContainer(value)) return value;
    if (Array.isArray(value)) return value.map((v) => encode(v, false));
    const o = {};
    // an argument's options object may carry its progress callback (`{ progress, signal }`)
    for (const k of Object.keys(value)) o[k] = encode(value[k], top === true && k === 'progress');
    return o;
  }

  function flush() {
    scheduled = false;
    if (dead || !queue.length) return;
    const ops = queue;
    const moved = transfers;
    queue = [];
    transfers = [];
    endpoint.post({ kind: 'batch', ops }, moved);
  }

  function settle(node) {
    if (node.result) return node.result;
    if (dead) return Promise.reject(dead);
    let slot;
    try { slot = slotOf(node); } catch (error) { return Promise.reject(error); }
    flush();
    node.result = new Promise((resolve, reject) => pending.set(slot.id, { resolve, reject, node }));
    endpoint.post({ kind: 'fetch', id: slot.id });
    return node.result;
  }

  function adopt(id) {
    const slot = { id, disposed: false };
    registry.register(slot, id, slot);
    return slot;
  }
  function handleOf(slot, desc) {
    return proxyOf({ slot, trace: null, handle: { cls: desc.cls, snapshot: desc.snapshot ? Object.freeze(desc.snapshot) : null, items: desc.items || null } });
  }
  function decodeValue(value, node) {
    if (!isContainer(value)) return value;
    if (Array.isArray(value)) return value.map((v) => decodeValue(v, node));
    if (REF in value) return handleOf(value[REF] === node.slot.id ? node.slot : adopt(value[REF]), value);
    const o = {};
    for (const k of Object.keys(value)) o[k] = decodeValue(value[k], node);
    return o;
  }

  function receive(message) {
    if (message.kind === 'result') {
      const entry = pending.get(message.id);
      if (!entry) return;
      pending.delete(message.id);
      // a signal of this call aborted before its answer came: the answer is not wanted
      const aborted = entry.node.slot && entry.node.slot.signals ? entry.node.slot.signals.find((s) => s.aborted) : undefined;
      if (message.ok && aborted) entry.reject(abortError('cancelled: aborted', aborted.reason));
      else if (message.ok) entry.resolve(decodeValue(message.value, entry.node));
      else {
        const error = rebuildError(message.error, errors, entry.node.trace);
        if (error.name === 'AbortError' && aborted) error.cause = aborted.reason;
        entry.reject(error);
      }
    } else if (message.kind === 'event') {
      const fn = callbacks.get(message.cb);
      if (fn) {
        try { fn(...message.args); } catch (error) { if (typeof console !== 'undefined') console.error(error); }
      }
    } else if (message.kind === 'drop') {
      for (const cb of message.cbs) callbacks.delete(cb);
    } else if (message.kind === 'fail') {
      end(rebuildError(message.error, errors, null), false);
    }
  }

  function dispose(node) {
    if (!node.slot || node.slot.disposed) return Promise.resolve();
    node.slot.disposed = true;
    registry.unregister(node.slot);
    flush(); // what was recorded before the dispose still runs
    if (!dead) endpoint.post({ kind: 'release', ids: [node.slot.id], dispose: true });
    return Promise.resolve();
  }

  function isA(value, className) {
    const node = (typeof value === 'function' || (value !== null && typeof value === 'object')) ? NODES.get(value) : undefined;
    return !!(node && node.owner === kernel && node.handle && node.handle.cls.includes(className));
  }

  function end(error, hook) {
    if (dead) return;
    dead = error;
    for (const entry of pending.values()) entry.reject(error);
    pending.clear();
    callbacks.clear();
    queue = [];
    transfers = [];
    try { endpoint.close(); } catch (_) { /* already closed */ }
    if (hook && onTerminate) onTerminate();
  }

  return { kernel, receive };
}

export { endpointOf, serve, failServe, connect, Terminated, paramNames as _paramNames };
