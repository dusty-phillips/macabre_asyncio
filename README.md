# macabre_asyncio

A Promise library for Python's asyncio runtime, for Gleam code compiled to
Python with [macabre](https://github.com/dusty-phillips/macabre).

It mirrors [`gleam/javascript/promise`](https://hexdocs.pm/gleam_javascript/gleam/javascript/promise.html):
a `Promise(a)` is backed by a Python `asyncio.Future`, and the combinators
register callbacks rather than generating `async`/`await` Python code, so they
work with macabre-compiled Gleam unchanged.

## Usage

Add it as a dependency:

```toml
[dependencies]
macabre_asyncio = { git = "git@github.com:dusty-phillips/macabre_asyncio.git", ref = "main" }
```

```gleam
import macabre_asyncio/promise

pub fn main() {
  promise.run(fn() {
    use response <- promise.await(fetch_user(1))
    use profile <- promise.await(fetch_profile(response))
    promise.resolve(profile)
  })
}
```

`run` drives the event loop for a standalone program. `await_sync` is a
synchronous bridge for tests and command line tools. When writing bindings to
an asyncio framework (e.g. Starlette), `Promise` is just an `asyncio.Future`,
so an `async def` handler can `await` it directly inside the framework's
running loop.

## API

- `resolve`, `start`, `new` — create promises
- `map`, `tap`, `await`, `rescue` — transform values (equivalent of
  `promise.then` and `promise.catch`)
- `map_try`, `try_await` — work with `Promise(Result(a, e))`
- `await_list`, `race_list` — `Promise.all` and `Promise.race`
- `wait(delay)` — resolve after a delay in milliseconds
- `run`, `await_sync` — Python-only drivers

## Error model

A promise is not generic over an error type, matching
`gleam/javascript/promise`. An exception raised while a promise settles rejects
it; `rescue` recovers from a rejection. For typed success/failure, put a
`Result` inside the promise value and use `map_try`/`try_await`.

## Testing

The bindings cannot be type-checked by the stock `gleam` compiler (it does not
recognise the `python` external target). Run the test suite with macabre:

```sh
../macabre/macabre . test
```

or just syntax-check the Python FFI:

```sh
./test.sh
```
