from onegram.jvm import JavaObject, java_class

@java_class('com.exteragram.messenger.nowplaying.NowPlayingController')
class NowPlayingController(JavaObject):
    @staticmethod
    def shouldShowCard(*arguments):
        from onegram.emulation.telegram_media import MediaController
        return MediaController.getInstance().getPlayingMessageObject() is not None

    @staticmethod
    def getNowPlayingInfo(consumer):
        from onegram.emulation.java_lang import UnsupportedOperationException
        if NowPlayingController.shouldShowCard():
            raise UnsupportedOperationException('The exteraGram NowPlayingInfo model is unavailable for an active iOS music session')
        handler = getattr(consumer, 'accept', None)
        if handler is not None:
            handler(None)
            return
        if callable(consumer):
            consumer(None)
            return
        raise TypeError('NowPlayingInfo consumer must implement accept')


