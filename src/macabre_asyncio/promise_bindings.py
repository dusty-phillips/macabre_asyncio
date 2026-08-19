import asyncio
import inspect

from gleam_builtins import Error, GleamList, Nil, Ok, to_gleam_list

# A Gleam `macabre_asyncio/promise.Promise(a)` is a Python `asyncio.Future` (a `Task`
# is a subclass of `Future`). Combinators settle one future and register
# callbacks on others; Gleam callbacks are plain Python functions, so nothing
# in the compiled code ever needs `async`/`await` syntax. Every callback
# invoked from the event loop is wrapped so a Gleam panic or raise becomes a
# rejection (like a `throw` in a JavaScript `then` handler) instead of an
# unhandled exception inside the loop.

# All futures must be created on the loop that will drive them. Prefer the
# currently running loop (a hosted asyncio server, or a `run`/`await_sync`
# loop), otherwise reuse one lazily created global loop. Creating a fresh loop
# per call would leave futures bound to a loop that is later closed.
_LOOP = None


def _loop():
    global _LOOP
    try:
        return asyncio.get_running_loop()
    except RuntimeError:
        pass
    if _LOOP is None or _LOOP.is_closed():
        _LOOP = asyncio.new_event_loop()
    return _LOOP


def _settle_value(future, value):
    if not future.done():
        future.set_result(value)


def _settle_error(future, exc):
    if not future.done():
        future.set_exception(exc)


def _when_settled(source, target, on_value=None, on_error=None):
    def done(src):
        try:
            value = src.result()
        except BaseException as exc:
            try:
                if on_error is None:
                    _settle_error(target, exc)
                else:
                    on_error(exc)
            except BaseException as exc2:
                _settle_error(target, exc2)
        else:
            try:
                if on_value is None:
                    _settle_value(target, value)
                else:
                    on_value(value)
            except BaseException as exc:
                _settle_error(target, exc)

    source.add_done_callback(done)


def _follow(source, target):
    _when_settled(source, target)


def _to_promise(value):
    if isinstance(value, asyncio.Future):
        return value
    if inspect.isawaitable(value):
        return _loop().create_task(value)
    return resolve(value)


def resolve(value):
    future = _loop().create_future()
    _settle_value(future, value)
    return future


def start():
    future = _loop().create_future()
    return (future, lambda value: _settle_value(future, value))


def new(executor):
    future = _loop().create_future()
    try:
        executor(lambda value: _settle_value(future, value))
    except BaseException as exc:
        _settle_error(future, exc)
    return future


def _to_py_list(items):
    result = []
    head = items
    while isinstance(head, GleamList):
        result.append(head.value)
        head = head.tail
    return result


def map(promise, callback):
    out = _loop().create_future()
    _when_settled(
        promise,
        out,
        on_value=lambda value: _settle_value(out, callback(value)),
    )
    return out


def tap(promise, callback):
    out = _loop().create_future()

    def on_value(value):
        callback(value)
        _settle_value(out, value)

    _when_settled(promise, out, on_value=on_value)
    return out


def await_(promise, callback):
    out = _loop().create_future()

    def on_value(value):
        _follow(_to_promise(callback(value)), out)

    _when_settled(promise, out, on_value=on_value)
    return out


def rescue(promise, callback):
    out = _loop().create_future()

    def on_error(exc):
        _settle_value(out, callback(exc))

    _when_settled(promise, out, on_error=on_error)
    return out


def await_list(promises):
    loop = _loop()
    out = loop.create_future()
    items = _to_py_list(promises)

    async def collect():
        results = await asyncio.gather(*items, return_exceptions=True)
        for result in results:
            if isinstance(result, BaseException):
                raise result
        return to_gleam_list(results)

    _follow(loop.create_task(collect()), out)
    return out


def race_list(promises):
    out = _loop().create_future()
    for promise in _to_py_list(promises):
        _when_settled(promise, out)
    return out


def wait(delay):
    loop = _loop()
    future = loop.create_future()
    loop.call_later(delay / 1000.0, _settle_value, future, Nil)
    return future


def run(main):
    loop = _loop()

    async def drive():
        await _to_promise(main())

    loop.run_until_complete(drive())


def await_sync(promise):
    loop = _loop()
    try:
        value = loop.run_until_complete(_to_promise(promise))
        return Ok(value)
    except BaseException as exc:
        return Error(exc)