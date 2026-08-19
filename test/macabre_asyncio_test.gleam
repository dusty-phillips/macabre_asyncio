import macabre_asyncio/promise.{type Promise}
import gleeunit

pub fn main() {
  gleeunit.main()
}

pub fn resolve_test() {
  let assert Ok(1) = promise.resolve(1) |> promise.await_sync
}

pub fn map_test() {
  let assert Ok(2) =
    promise.resolve(1)
    |> promise.map(fn(x) { x + 1 })
    |> promise.await_sync
}

pub fn tap_test() {
  let assert Ok("value") =
    promise.resolve("value")
    |> promise.tap(fn(_) { 42 })
    |> promise.await_sync
}

pub fn new_test() {
  let p = promise.new(fn(resolve) { resolve(5) })
  let assert Ok(5) = promise.await_sync(p)
}

pub fn start_test() {
  let #(p, resolve) = promise.start()
  resolve(7)
  let assert Ok(7) = promise.await_sync(p)
}

pub fn start_idempotent_test() {
  let #(p, resolve) = promise.start()
  resolve(7)
  resolve(8)
  let assert Ok(7) = promise.await_sync(p)
}

pub fn await_test() {
  let p =
    promise.resolve(2)
    |> promise.await(fn(x) { promise.resolve(x * 3) })
  let assert Ok(6) = promise.await_sync(p)
}

pub fn use_await_test() {
  let assert Ok(6) = promise.await_sync(combined())
}

fn combined() -> Promise(Int) {
  use a <- promise.await(promise.resolve(2))
  use b <- promise.await(promise.resolve(3))
  promise.resolve(a * b)
}

pub fn map_try_ok_test() {
  let p =
    promise.resolve(Ok(2))
    |> promise.map_try(fn(x) { Ok(x * 2) })
  let assert Ok(Ok(4)) = promise.await_sync(p)
}

pub fn map_try_error_test() {
  let p =
    promise.resolve(Error("nope"))
    |> promise.map_try(fn(_) { Ok(99) })
  let assert Ok(Error("nope")) = promise.await_sync(p)
}

pub fn try_await_ok_test() {
  let p =
    promise.resolve(Ok(2))
    |> promise.try_await(fn(x) { promise.resolve(Ok(x + 1)) })
  let assert Ok(Ok(3)) = promise.await_sync(p)
}

pub fn try_await_error_test() {
  let p =
    promise.resolve(Error("nope"))
    |> promise.try_await(fn(_) { promise.resolve(Ok(0)) })
  let assert Ok(Error("nope")) = promise.await_sync(p)
}

pub fn rescue_test() {
  let bad: Promise(Int) = promise.tap(promise.resolve(1), fn(_) { panic "boom" })
  let assert Ok(42) =
    bad
    |> promise.rescue(fn(_) { 42 })
    |> promise.await_sync
}

pub fn unhandled_rejection_test() {
  let p = promise.map(promise.resolve(1), fn(_) { panic "boom" })
  let assert Error(_) = promise.await_sync(p)
}

pub fn await_list_test() {
  let p =
    promise.await_list([
      promise.resolve(1),
      promise.resolve(2),
      promise.resolve(3),
    ])
  let assert Ok([1, 2, 3]) = promise.await_sync(p)
}

pub fn await_list_order_test() {
  let p =
    promise.await_list([
      promise.map(promise.wait(30), fn(_) { 1 }),
      promise.map(promise.wait(5), fn(_) { 2 }),
      promise.map(promise.wait(15), fn(_) { 3 }),
    ])
  let assert Ok([1, 2, 3]) = promise.await_sync(p)
}

pub fn await_list_rejects_test() {
  let bad: Promise(Int) = promise.tap(promise.resolve(1), fn(_) { panic "boom" })
  let p = promise.await_list([promise.resolve(1), bad])
  let assert Error(_) = promise.await_sync(p)
}

pub fn race_list_test() {
  let p =
    promise.race_list([
      promise.map(promise.wait(20), fn(_) { "slow" }),
      promise.map(promise.wait(2), fn(_) { "fast" }),
    ])
  let assert Ok("fast") = promise.await_sync(p)
}

pub fn wait_test() {
  let assert Ok(Nil) = promise.wait(5) |> promise.await_sync
}

pub fn run_test() {
  promise.run(fn() { promise.resolve(Nil) })
}

pub fn run_wait_test() {
  promise.run(fn() { promise.wait(1) })
}