import itertools
import threading
from onegram import events, execution, mvel, scope
try:
    import _onegram
except ImportError:
    _onegram = None

class _MenuEntry(object):
    __slots__ = ('identifier', 'record', 'data', 'sequence', 'context', 'generation')

    def __init__(self, identifier, record, data, sequence, context):
        self.identifier = identifier
        self.record = record
        self.data = data
        self.sequence = sequence
        self.context = context
        self.generation = getattr(record, 'thread_generation', None)

def _active(entry):
    return entry.generation is getattr(entry.record, 'thread_generation', None)

def _invoke(entry, account, callback, *arguments, operation='menu callback'):

    def call():
        if not _active(entry):
            raise execution.PluginExecutionError('Menu item belongs to an inactive plugin generation')
        with scope.account(account):
            with scope.plugin(entry.record):
                from onegram import execution
                return execution.invoke(entry.record, operation, callback, *arguments, failure_key=(operation, entry.identifier))
    return entry.context.copy().run(call)

class MenuRegistry(object):

    def __init__(self, manager):
        self._manager = manager
        self._lock = threading.RLock()
        self._entries = {}
        self._counter = itertools.count(1)
        self._published = None

    def add(self, record, data):
        from onegram.plugin_api import MenuItemData
        if not isinstance(data, MenuItemData):
            raise TypeError('add_menu_item expects MenuItemData')
        with self._lock:
            sequence = next(self._counter)
            identifier = str(data.item_id) if data.item_id else '%s:%d' % (record.id, sequence)
            self._entries[record.id, identifier] = _MenuEntry(identifier, record, data, sequence, scope.capture())
        if record.platform == 'exteragram' and data.menu_type.name in ('MESSAGE_CONTEXT_MENU', 'CHAT_ACTION_MENU'):
            from onegram import ui_bridge
            ui_bridge.prepare_conversation()
        self._changed(data.menu_type.name)
        return identifier

    def remove(self, record, identifier):
        with self._lock:
            entry = self._entries.pop((record.id, str(identifier)), None)
        if entry is not None:
            self._changed(entry.data.menu_type.name)
        return entry is not None

    def remove_all(self, record):
        with self._lock:
            keys = [key for key in self._entries if key[0] == record.id]
            removed = [self._entries.pop(key) for key in keys]
        for name in sorted({entry.data.menu_type.name for entry in removed}):
            self._changed(name)

    def refresh(self):
        with self._lock:
            types = sorted({entry.data.menu_type.name for entry in self._entries.values() if entry.record.loaded if _active(entry)})
            if types == self._published:
                return False
            self._published = types
        if _onegram is not None:
            _onegram.set_menu_types(types)
        return True

    def _changed(self, name):
        self.refresh()
        events.post('menus', name)

    def _visible(self, entry, variables):
        if not _active(entry):
            return False
        condition = entry.data.condition
        if not condition:
            return True
        try:
            if callable(condition):
                value = _invoke(entry, variables.get('account'), condition, variables, operation='menu condition')
            else:
                from onegram import jvm
                value = _invoke(entry, variables.get('account'), mvel.evaluate, condition, dict(variables), jvm.resolve_qualified_name, operation='menu condition')
            return bool(mvel._truth(value))
        except (Exception, execution.PluginTimeoutError):
            entry.record.logger.exception('Menu item condition failed: %s', condition)
            return False

    def items(self, menu_type, context=None):
        name = getattr(menu_type, 'name', menu_type)
        with self._lock:
            entries = [entry for entry in self._entries.values() if entry.data.menu_type.name == name if entry.record.loaded if _active(entry)]
        entries.sort(key=lambda entry: (-entry.data.priority, entry.sequence))
        variables = context or {}
        return [entry for entry in entries if self._visible(entry, variables)]

    def describe(self, menu_type, context=None):
        return [{'id': entry.identifier, 'plugin': entry.record.id, 'text': entry.data.text, 'subtext': entry.data.subtext or '', 'icon': entry.data.icon or ''} for entry in self.items(menu_type, context)]

    def click(self, plugin_id, identifier, context):
        with self._lock:
            entry = self._entries.get((str(plugin_id), str(identifier)))
        if entry is None or not entry.record.loaded or (not _active(entry)):
            return False
        context = context if context is not None else {}
        try:
            _invoke(entry, context.get('account'), entry.data.on_click, context)
        except (Exception, execution.PluginTimeoutError):
            entry.record.logger.exception('Menu item %r failed', entry.data.text)
        return True
