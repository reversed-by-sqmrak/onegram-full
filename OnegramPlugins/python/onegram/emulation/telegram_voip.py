from onegram.jvm import (JavaObject, java_class, signature)

def _unsupported(feature):
    from onegram.emulation.java_lang import UnsupportedOperationException
    raise UnsupportedOperationException(feature + ' is not exposed by the native TGPluginHost bridge')

@java_class('org.telegram.ui.Components.voip.VoIPHelper')
class VoIPHelper(JavaObject):
    @staticmethod
    @signature('org.telegram.tgnet.TLRPC$User', 'boolean', 'boolean', 'android.app.Activity', 'org.telegram.tgnet.TLRPC$UserFull', 'org.telegram.messenger.AccountInstance', 'boolean')
    def startCall(*args):
        _unsupported('Native Telegram call setup')

    @staticmethod
    def startGroupCall(*args):
        _unsupported('Native Telegram group call setup')


