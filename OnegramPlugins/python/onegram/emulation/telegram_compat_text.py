from onegram.emulation.android_text_style import QuoteSpan as AndroidQuoteSpan, StyleSpan
from onegram.jvm import JavaObject, java_class

@java_class('org.telegram.ui.Components.TextStyleSpan$TextStyleRun')
class TextStyleRun(JavaObject):
    FLAG_STYLE_BOLD = 1
    FLAG_STYLE_ITALIC = 2
    FLAG_STYLE_MONO = 4
    FLAG_STYLE_STRIKE = 8
    FLAG_STYLE_UNDERLINE = 16
    FLAG_STYLE_SPOILER = 32
    FLAG_STYLE_QUOTE = 64
    def __init__(self, source=None):
        self.flags = int(getattr(source, 'flags', 0))
        self.urlEntity = getattr(source, 'urlEntity', None)
        self.textColor = getattr(source, 'textColor', 0)
        self.backgroundColor = getattr(source, 'backgroundColor', 0)

    def merge(self, other):
        self.flags |= int(other.flags)


@java_class('org.telegram.ui.Components.TextStyleSpan')
class TextStyleSpan(StyleSpan):
    TextStyleRun = TextStyleRun
    def __init__(self, run, *arguments):
        self._run = run if isinstance(run, TextStyleRun) else TextStyleRun(run)
        StyleSpan.__init__(self, self._run.flags & (TextStyleRun.FLAG_STYLE_BOLD | TextStyleRun.FLAG_STYLE_ITALIC))

    def getStyleFlags(self):
        return int(self._run.flags)

    def getTextStyleRun(self):
        return self._run

    def setTextStyleRun(self, run):
        self._run = run
        self._style = run.flags & (TextStyleRun.FLAG_STYLE_BOLD | TextStyleRun.FLAG_STYLE_ITALIC)

    def updateDrawState(self, paint):
        StyleSpan.updateDrawState(self, paint)
        flags = self._run.flags
        if flags & TextStyleRun.FLAG_STYLE_STRIKE:
            paint.setStrikeThruText(True)
        if flags & TextStyleRun.FLAG_STYLE_UNDERLINE:
            paint.setUnderlineText(True)
        if self._run.textColor:
            paint.setColor(self._run.textColor)


@java_class('org.telegram.ui.Components.QuoteSpan')
class QuoteSpan(AndroidQuoteSpan):
    def __init__(self, is_collapsing=False, expanded=False, resources_provider=None):
        from onegram.emulation.telegram_theme import color_by_name
        color = color_by_name('chat_inReplyLine')
        AndroidQuoteSpan.__init__(self, color, 3, 7)
        self._collapsing = bool(is_collapsing)
        self._expanded = bool(expanded)
        self._resources_provider = resources_provider

    def isCollapsing(self):
        return self._collapsing

    def isExpanded(self):
        return self._expanded

    def setExpanded(self, expanded):
        self._expanded = bool(expanded)


