//// Promises for Python's asyncio runtime.
////
//// This module mirrors `gleam/javascript/promise`. A `Promise(a)` is backed by
//// a Python `asyncio.Future`; the combinators register callbacks rather than
//// generating `async`/`await` Python code, so they work with macabre-compiled
//// Gleam unchanged. Bindings to asyncio frameworks (e.g. Starlette) can `await`
//// a promise inside their own `async def` handlers.
////
//// The error model follows `gleam/javascript/promise`: a promise is not generic
//// over an error type. A failure (an exception raised while settling) rejects
//// the promise; `rescue` recovers from it. Use a `Result` *inside* the promise
//// value for typed success/failure with `map_try` and `try_await`.
////
//// Promises only work within an event loop. `run` provides one for a standalone
//// program, `await_sync` is a synchronous bridge for tests, and a hosted
//// asyncio server (via bindings) provides its own running loop.

import gleam/dynamic.{type Dynamic}
import gleam/result

pub opaque type Promise(value)

/// Create a promise that resolves immediately with a value.
///
@external(python, "macabre_asyncio.promise_bindings", "resolve")
pub fn resolve(a: a) -> Promise(a)

/// Create a new promise and its resolve function. The first time the resolve
/// function is called the promise resolves with that value.
///
/// This function is useful in cases where a reference to the promise and
/// resolver are needed.
///
@external(python, "macabre_asyncio.promise_bindings", "start")
pub fn start() -> #(Promise(a), fn(a) -> Nil)

/// Create a new promise from a callback function. The callback function itself
/// takes a second function as an argument, and when that second function is
/// called with a value then the promise resolves with that value.
///
/// This function is useful for converting code that uses callbacks into code
/// that uses promises.
///
@external(python, "macabre_asyncio.promise_bindings", "new")
pub fn new(a: fn(fn(a) -> Nil) -> Nil) -> Promise(a)

/// Run a function on the value a promise resolves to, after it has resolved.
/// The value returned becomes the new value contained by the promise.
///
@external(python, "macabre_asyncio.promise_bindings", "map")
pub fn map(a: Promise(a), b: fn(a) -> b) -> Promise(b)

/// Run a function on the value a promise resolves to, after it has resolved.
/// The value returned is discarded.
///
@external(python, "macabre_asyncio.promise_bindings", "tap")
pub fn tap(a: Promise(a), b: fn(a) -> c) -> Promise(a)

/// Chain a second asynchronous operation onto a promise, so it runs after the
/// promise has resolved.
///
/// This is the equivalent of the `promise.then` JavaScript method.
///
@external(python, "macabre_asyncio.promise_bindings", "await_")
pub fn await(a: Promise(a), b: fn(a) -> Promise(b)) -> Promise(b)

/// Run a function on the value a promise resolves to, after it has resolved.
///
/// The function is only called if the value is `Ok`, and the returned value
/// becomes the new value contained by the promise.
///
pub fn map_try(
  p: Promise(Result(a, e)),
  callback: fn(a) -> Result(b, e),
) -> Promise(Result(b, e)) {
  map(p, fn(value) { result.try(value, callback) })
}

/// Run a promise returning function on the value a promise resolves to, after
/// it has resolved.
///
/// The function is only called if the value is `Ok`, and the returned promise
/// becomes the new value contained by the promise.
///
pub fn try_await(
  p: Promise(Result(a, e)),
  callback: fn(a) -> Promise(Result(b, e)),
) -> Promise(Result(b, e)) {
  await(p, fn(value) {
    case value {
      Ok(a) -> callback(a)
      Error(e) -> resolve(Error(e))
    }
  })
}

/// If the promise is in an error state then apply a function to convert the
/// error value back into a valid value, making the promise healthy again.
///
/// This is the equivalent of the `promise.catch` JavaScript method.
///
@external(python, "macabre_asyncio.promise_bindings", "rescue")
pub fn rescue(a: Promise(a), b: fn(Dynamic) -> a) -> Promise(a)

/// Chain an asynchronous operation onto a list of promises, so it runs after
/// the promises have resolved.
///
/// This is the equivalent of the `Promise.all` JavaScript static method.
///
@external(python, "macabre_asyncio.promise_bindings", "await_list")
pub fn await_list(xs: List(Promise(a))) -> Promise(List(a))

/// Wait for the first promise to settle. Any promise settling after the first
/// one is ignored.
///
/// This is the equivalent of the `Promise.race` JavaScript static method.
///
@external(python, "macabre_asyncio.promise_bindings", "race_list")
pub fn race_list(a: List(Promise(a))) -> Promise(a)

/// Create a promise that will resolve after a delay. The delay is specified in
/// milliseconds, matching `gleam/javascript/promise`.
///
@external(python, "macabre_asyncio.promise_bindings", "wait")
pub fn wait(delay: Int) -> Promise(Nil)

/// Run a standalone program: run an event loop, call `main`, and wait for the
/// promise it returns. Background tasks not reachable from the returned promise
/// are not awaited before the loop stops.
///
@external(python, "macabre_asyncio.promise_bindings", "run")
pub fn run(main: fn() -> Promise(a)) -> Nil

/// A synchronous bridge to an event loop: block until the promise settles and
/// return its value, or the error it rejected with. Intended for tests and
/// command line tools, not for use inside a running event loop.
///
@external(python, "macabre_asyncio.promise_bindings", "await_sync")
pub fn await_sync(a: Promise(a)) -> Result(a, Dynamic)