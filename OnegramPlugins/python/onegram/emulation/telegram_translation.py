from onegram.jvm import JavaObject, java_class

def _unsupported(feature):
    from onegram.emulation.java_lang import UnsupportedOperationException
    raise UnsupportedOperationException(feature + ' is not exposed by the native TGPluginHost bridge')

@java_class('org.telegram.messenger.TranslateController')
class TranslateController(JavaObject):
    def __init__(self, account=0):
        self.currentAccount = int(account)

    def isTranslatingDialog(self, dialog_id):
        return False

    def isTranslateDialogHidden(self, dialog_id):
        return False

    def setDialogTranslateTo(self, dialog_id, language):
        _unsupported('Telegram chat translation')

    def setChatTranslateEnabled(self, enabled):
        _unsupported('Telegram chat translation')

    def isChatTranslateEnabled(self):
        return False

    def translateMessage(self, *args):
        _unsupported('Telegram message translation')


