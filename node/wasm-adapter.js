// The generic half of a wasm backend: a wasm-bindgen module's exports, shaped so a wrapper's
// `_lib().name(...)` call sites run unchanged over the wasm as over koffi and the C library.
//
// A wasm export takes the C call's arguments minus the ones a JS value carries in itself (an
// array's count, the progress `user` pointer, the out-arguments); it returns what C wrote
// through an out-argument; and it throws an `Error` -- whose message is the C ABI's own text --
// where C returns null and leaves `last_error`. A library's tables say which is which, per entry
// point (argument positions being its C header's):
//
//   DROP           name -> argument positions the export does not take (counts, out-arguments)
//   OUT            name -> the out-array the export's returned array is copied into; `true` back
//   SCALARS        name -> the one-element out-array the export's returned number goes into
//   LISTS          name -> the `size_t *count` slot filled with the returned list's length;
//                  the list itself comes back as the "pointer"
//   BOOLS          names returning C's bool: `true` back, `false` where the export throws
//   FAILS          name -> what a failing call returns where that is not 0 (or `false`)
//   U64_ARGS       name -> positions (after DROP) passed as a `BigInt`
//   U64_RETURNS    names whose returned `u64` comes back as a Number
//   OPTIONAL_ARGS  name -> positions (after DROP) where C's NULL crosses as `undefined`
//
// Everything a library needs beyond those -- arguments the export takes in another shape, records
// written into out-structs, readers answered in JS -- is its own `special` shims and `back`.

/** A `WebAssembly.RuntimeError`: the wasm trapped (a panic aborts, the tables stay borrowed), which no `last_error` can stand for. */
const trapped = (e) => typeof WebAssembly !== 'undefined' && e instanceof WebAssembly.RuntimeError;
/** One C argument as the wasm takes it: a handle array as a `Uint32Array`, anything else as it is. */
const arg = (a) => (Array.isArray(a) ? Uint32Array.from(a, Number) : a);

/**
 * The library object over `exports`: `lib.name(...args)` calls the export `prefix + name` with
 * the C call's arguments shaped by `tables` (see above), and answers as the C call would --
 * the out-arguments filled, a failure as C's null/false/NONE with its message kept for the
 * library's `last_error` shim (`ctx.error`).
 *
 * `special` maps a name to a hand-written shim used instead of the generic path. It is a record,
 * or a function `(ctx) => record` when the shims need the adapter: `ctx.exports`, `ctx.lib` (the
 * library object itself), `ctx.error` (the last failure's message, or null; read and written),
 * `ctx.call(name, args, { strings, asIs })` (the generic path, after a shim has reshaped the
 * arguments: `strings`/`asIs` are positions after DROP passed as a string array / untouched
 * instead of as a handle array), `ctx.back(name, args, result)` (the generic return handling)
 * and `ctx.trapped(e)`.
 *
 * `options`: `exportName(name)` (default `prefix + name`), `back(name, args, result, ctx)` (the
 * library's own return handling, falling back on `ctx.back`; default `ctx.back`) and
 * `errorClass` (thrown when the module has no such export; default `Error`).
 */
export function makeWasmLibrary(exports, tables, prefix, special = {}, options = {}) {
  const {
    BOOLS = new Set(), LISTS = {}, FAILS = {}, OUT = {}, SCALARS = {}, U64_ARGS = {}, OPTIONAL_ARGS = {},
    U64_RETURNS = new Set(), DROP = {},
  } = tables;
  const exportName = options.exportName ?? ((short) => prefix + short);
  const Failure = options.errorClass ?? Error;
  const libraryBack = options.back ?? ((short, args, result, ctx) => ctx.back(short, args, result));

  /** The export behind `short`, or a throw naming it. */
  function resolve(short) {
    const name = exportName(short);
    const fn = exports[name];
    if (typeof fn !== 'function') throw new Failure(`the wasm module has no ${name}: rebuild it with \`sh web/build.sh\``);
    return fn;
  }

  /** The generic return: a list's length into its count slot, a number or an array into its out-argument, a bool's `true`. */
  function genericBack(short, args, result) {
    if (short in LISTS) {
      // the ids as the "pointer", their count into the dropped `size_t *count` slot
      const count = args[LISTS[short]];
      count[0] = typeof count[0] === 'bigint' ? BigInt(result.length) : result.length;
      return result;
    }
    if (U64_RETURNS.has(short)) return Number(result);
    if (short in SCALARS) { args[SCALARS[short]][0] = Number(result); return true; }
    if (short in OUT) { args[OUT[short]].set(result); return true; }
    if (BOOLS.has(short)) return true;
    return result;
  }

  /** The generic path: `args` (the C call's) into the export's, the call, the failure value or the return. */
  function call(short, args, how = {}, fn = resolve(short)) {
    const { strings = [], asIs = [] } = how;
    ctx.error = null;
    const dropped = DROP[short] ?? [];
    const passed = args.filter((_, i) => !dropped.includes(i))
      .map((a, i) => (asIs.includes(i) ? a : strings.includes(i) && a != null ? Array.from(a, String) : arg(a)));
    // the optional `up` / `direction`: NULL natively, undefined over the wasm -- never an empty array
    if (short in OPTIONAL_ARGS) for (const i of OPTIONAL_ARGS[short]) if (passed[i] === null) passed[i] = undefined;
    if (short in U64_ARGS) for (const i of U64_ARGS[short]) passed[i] = BigInt(passed[i]);
    let result;
    try { result = fn(...passed); } catch (e) {
      if (trapped(e)) throw e;   // not a refusal: the module is dead, and the page reboots it
      ctx.error = String(e && e.message ? e.message : e).replace(/^Error: /, '');
      return short in FAILS ? FAILS[short] : BOOLS.has(short) ? false : 0;
    }
    return libraryBack(short, args, result, ctx);
  }

  const ctx = {
    exports,
    lib: null,
    error: null,
    trapped,
    call: (short, args, how) => call(short, args, how),
    back: genericBack,
  };
  const shims = { ...(typeof special === 'function' ? special(ctx) : special) };
  const lib = new Proxy(shims, {
    get(target, short) {
      if (short in target || typeof short !== 'string') return target[short];
      const fn = resolve(short);   // a missing export throws here, where the call site asks for it
      const generic = (...args) => call(short, args, {}, fn);
      target[short] = generic;   // resolved once; `Solid.close` asks for `solid_free` per solid
      return generic;
    },
  });
  ctx.lib = lib;
  return lib;
}
