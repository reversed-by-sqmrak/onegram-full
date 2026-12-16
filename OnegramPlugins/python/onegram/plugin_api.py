import enum

class AppEvent(str, enum.Enum):
    START = 'START'
    STOP = 'STOP'
    PAUSE = 'PAUSE'
    RESUME = 'RESUME'
    LOW_MEMORY = 'LOW_MEMORY'
    def __str__(self):
        return self.value

    @classmethod
    def from_java(cls, event):
        name = str(event).removeprefix('app_').upper()
        return cls.__members__.get(name)


class HookStrategy(str, enum.Enum):
    DEFAULT = 'DEFAULT'
    NONE = 'DEFAULT'
    CANCEL = 'CANCEL'
    MODIFY = 'MODIFY'
    MODIFY_FINAL = 'MODIFY_FINAL'
    def __str__(self):
        return self.value


class HookResult(object):
    __slots__ = ('strategy', 'request', 'response', 'update', 'updates', 'params', 'result')
    def __init__(self, strategy=HookStrategy.DEFAULT, request=None, response=None, update=None, updates=None, params=None, result=None):
        self.strategy = strategy
        self.request = request
        self.response = response
        self.update = update
        self.updates = updates
        self.params = params
        self.result = result

    def __repr__(self):
        return 'HookResult(strategy=%s)' % getattr(self.strategy, 'name', self.strategy)


class MenuItemType(str, enum.Enum):
    MESSAGE_CONTEXT_MENU = 'MESSAGE_CONTEXT_MENU'
    CHAT_CONTEXT = 'MESSAGE_CONTEXT_MENU'
    DRAWER_MENU = 'DRAWER_MENU'
    MAIN_MENU = 'MAIN_MENU'
    CHAT_ACTION_MENU = 'CHAT_ACTION_MENU'
    PROFILE_ACTION_MENU = 'PROFILE_ACTION_MENU'
    def __str__(self):
        return self.value


class MenuItemData(object):
    __slots__ = ('menu_type', 'text', 'on_click', 'item_id', 'icon', 'subtext', 'condition', 'priority')
    def __init__(self, menu_type, text, on_click, item_id=None, icon=None, subtext=None, condition=None, priority=0):
        if not isinstance(menu_type, MenuItemType):
            try:
                menu_type = MenuItemType.__members__.get(str(menu_type)) or MenuItemType(menu_type)
            except (ValueError, TypeError):
                raise ValueError(f'Unknown menu type {menu_type!r}') from None
        if not callable(on_click):
            raise TypeError('on_click must be callable')
        self.menu_type = menu_type
        self.text = str(text)
        self.on_click = on_click
        self.item_id = item_id
        self.icon = icon
        self.subtext = subtext
        self.condition = condition
        self.priority = int(priority or 0)

    def __repr__(self):
        return f'MenuItemData({self.menu_type.name!s}, {self.text!r})'


