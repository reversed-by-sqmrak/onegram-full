from onegram import objc
from onegram.emulation.java_lang import IllegalArgumentException, UnsupportedOperationException
from onegram.jvm import JavaObject, java_class

@java_class('org.telegram.ui.Gifts.GiftSheet')
class GiftSheet(JavaObject):
    def __init__(self, activity, account, user_id, *arguments):
        self._account = int(account)
        self._user_id = int(user_id)
        if self._user_id <= 0:
            raise IllegalArgumentException('GiftSheet requires a valid recipient user ID')

    def show(self):
        from onegram.emulation.telegram_core import peer_id_for_dialog
        from onegram.emulation.telegram_messenger import UserConfig
        from onegram.native import native_views, uikit
        if not native_views.available():
            raise UnsupportedOperationException('GiftSheet requires the native Onegram gift catalog')
        if self._account != int(UserConfig.selectedAccount):
            raise UnsupportedOperationException('GiftSheet cannot open a gift catalog for a nonselected account')
        peer_id = peer_id_for_dialog(self._user_id)
        if not peer_id:
            raise IllegalArgumentException('GiftSheet recipient is unavailable')
        def present():
            controller = uikit.top_view_controller()
            if controller is not None:
                objc.ObjCClass('TGStarGiftCatalogController').send('presentForPeerId:fromController:', peer_id, controller)

        objc.run_on_main(present)
        return self


