// Typings for cadaclysm_blacksmith_remote.js, the kernel-in-a-worker core. `Kernel<typeof
// the wrapper>` is the sync wrapper's own types, made remote: a call returns a `Ref` (chain
// on it, or await it); a wrapper object resolves to a `Handle`; plain data to itself. Every
// field is typed as awaitable -- right for both kinds of object (a frozen value object also
// reads its fields synchronously at runtime, a convenience the types do not promise).

type Primitive = string | number | boolean | bigint | null | undefined;
type AnyFunction = (...args: never[]) => unknown;
type HasMethods<T> = { [K in keyof T]-?: T[K] extends AnyFunction ? true : never }[keyof T] extends never ? false : true;

/** True for a type the worker keeps (an object with methods); false for plain data. */
export type IsWrapper<T> = T extends Primitive ? false
  : T extends ArrayBufferView | ArrayBuffer ? false
  : T extends readonly unknown[] ? false
  : HasMethods<T>;

/** What `await` gives for a value of type `T` in the worker. */
export type Resolved<T> = IsWrapper<T> extends true ? Handle<T>
  : T extends readonly (infer E)[] ? Resolved<E>[]
  : T extends Primitive | ArrayBufferView | ArrayBuffer ? T
  : { [K in keyof T]: Resolved<T[K]> };

interface RemoteCommon {
  /** Free it in the worker now (the wrapper object's own dispose runs there). */
  dispose(): Promise<void>;
  [Symbol.asyncDispose](): Promise<void>;
}

/** An argument: the value itself, a Ref or Handle on one -- inside arrays and objects too. */
type Arg<T> = T | Ref<T> | (IsWrapper<T> extends true ? Handle<T>
  : T extends readonly (infer E)[] ? readonly Arg<E>[]
  : T extends object ? { [K in keyof T]: Arg<T[K]> }
  : never);
type Args<A extends readonly unknown[]> = { [I in keyof A]: Arg<A[I]> };

/** `T`'s members, remote: methods return Refs, fields are awaitable. Read-only. */
export type Members<T> = {
  readonly [K in keyof T as K extends symbol ? never : K]:
    T[K] extends (...args: infer A) => infer R ? (...args: Args<A>) => Ref<Awaited<R>> : Ref<T[K]>;
};

/** A value in the worker, before it resolves: await it, or chain on it. */
export type Ref<T> = PromiseLike<Resolved<T>> & (IsWrapper<T> extends true ? Members<T> : unknown) & RemoteCommon;

/** A wrapper object the worker keeps. Not thenable. */
export type Handle<T> = Members<T> & RemoteCommon;

/** A wrapper class, remote: `new` and its static methods return Refs. */
export type RemoteClass<C> =
  (C extends abstract new (...args: infer A) => infer I ? new (...args: Args<A>) => Ref<I> : unknown)
  & { readonly [K in keyof C as K extends 'prototype' ? never : K]: C[K] extends (...args: infer A) => infer R ? (...args: Args<A>) => Ref<Awaited<R>> : C[K] };

/** The wrapper's exports, remote. Error classes and plain data stay as they are; `_` names are not served. */
export type Remote<M> = {
  readonly [K in keyof M as K extends `_${string}` ? never : K]:
    M[K] extends abstract new (...args: never[]) => Error ? M[K]
    : M[K] extends abstract new (...args: never[]) => unknown ? RemoteClass<M[K]>
    : M[K] extends (...args: infer A) => infer R ? (...args: Args<A>) => Ref<Awaited<R>>
    // A class with a private constructor (Solid, Profile): no `new`, its static methods remote.
    : M[K] extends { readonly prototype: object } ? RemoteClass<M[K]>
    : M[K];
};

export class Terminated extends Error {}

export interface KernelBase {
  readonly name: string;
  /** End the worker: everything pending, and every later call, rejects with `Terminated`. */
  terminate(): void;
  /** Whether `value` is a handle on an object of class `className` (or a subclass) in this kernel. */
  isA(value: unknown, className: string): boolean;
  /**
   * Mark a buffer to be moved into the call, not copied: the page's copy is detached. Returns a
   * marker to pass straight into a call; do not use it locally.
   */
  transfer<T extends ArrayBufferView | ArrayBuffer>(value: T): T;
  readonly Terminated: typeof Terminated;
}

export type Kernel<M> = Remote<M> & KernelBase;

export interface Endpoint {
  post(message: unknown, transfer?: unknown[]): void;
  listen(fn: (message: any) => void): void;
  close(): void;
}

export type PortLike = { postMessage(message: unknown, transfer?: readonly unknown[]): void } & (
  | { on(event: 'message', listener: (data: any) => void): unknown }
  | { addEventListener(type: 'message', listener: (event: { data: any }) => void): void; start?(): void }
);

export interface ConnectOptions {
  /** Names this kernel in errors ("a value from <name> cannot be passed to ..."). */
  name?: string;
  /** Record each call's site so an error's stack starts at the caller's line. Default true. */
  traces?: boolean;
  /** Called once by `terminate()`, for the shell to end its worker. */
  onTerminate?: () => void;
}

export function endpointOf(port: PortLike): Endpoint;
export function serve(endpoint: Endpoint, exports: object): void;
/** In the worker, instead of `serve` when loading failed: the page's `connect` rejects with `error`. */
export function failServe(endpoint: Endpoint, error: unknown): void;
export function connect<M>(endpoint: Endpoint, options?: ConnectOptions): Promise<Kernel<M>>;
