import contextlib
import contextvars
_account = contextvars.ContextVar('onegram_hook_account', default=None)
_plugin = contextvars.ContextVar('onegram_plugin', default=None)
_generation = contextvars.ContextVar('onegram_plugin_generation', default=None)

def current_account():
    return _account.get()

def current_plugin():
    from onegram import plugins
    return plugins.current_plugin() or _plugin.get()

def current_generation():
    record = current_plugin()
    if record is not None and record is not _plugin.get():
        return record.thread_generation
    return _generation.get()

@contextlib.contextmanager
def account(value):
    token = _account.set(value)
    try:
        yield
    finally:
        _account.reset(token)

@contextlib.contextmanager
def plugin(record, generation=None):
    previous = _plugin.get()
    if generation is None:
        generation = _generation.get() if previous is record else None
    if record is not None and generation is None:
        generation = record.thread_generation
    token = _plugin.set(record)
    generation_token = _generation.set(generation)
    try:
        yield None
    finally:
        _generation.reset(generation_token)
        _plugin.reset(token)

def capture():
    context = contextvars.copy_context()
    record = current_plugin()
    if record is not None and record is not _plugin.get():
        context.run(_plugin.set, record)
        context.run(_generation.set, record.thread_generation)
    return context
