import os
import threading
from onegram.emulation.android_graphics_drawable import Drawable
from onegram.emulation.android_view import Gravity
from onegram.emulation.android_widget import (FrameLayout, LinearLayout, ScrollView, TextView)
from onegram.emulation.telegram_bottomsheet import BottomSheet
from onegram.emulation.telegram_image import BackupImageView, ImageReceiver
from onegram.emulation.telegram_media import ImageLocation, MediaDataController
from onegram.jvm import (JavaObject, java_class, signature)
_document_lock = threading.RLock()
_documents = {}

def _document(account, identifier):
    with _document_lock:
        result = _documents.get((int(account), int(identifier)))
    if result is not None:
        return result
    media = MediaDataController.getInstance(account)
    with media._lock:
        for group in media._sets.values():
            for document in getattr(group, 'documents', ()) or ():
                if int(getattr(document, 'id', 0)) == int(identifier):
                    with _document_lock:
                        _documents[int(account), int(identifier)] = document
                    return document
        for items in media._recent.values():
            for document in items:
                if int(getattr(document, 'id', 0)) == int(identifier):
                    with _document_lock:
                        _documents[int(account), int(identifier)] = document
                    return document

def _fetch_document(account, identifier, completion):
    from onegram.emulation.telegram_tgnet import ConnectionsManager
    from onegram import tl
    from onegram.native import native_views
    request = tl.containers()['TLRPC']['TL_messages_getCustomEmojiDocuments'](document_id=[int(identifier)])
    def finished(result, error):
        document = next((item for item in result if int(getattr(item, 'id', 0)) == int(identifier)), None) if result is not None else None
        if document is not None:
            with _document_lock:
                _documents[int(account), int(identifier)] = document
        native_views.post((lambda: completion(document)))

    ConnectionsManager.getInstance(int(account)).sendRequest(request, finished)

@java_class('org.telegram.ui.Components.AnimatedEmojiDrawable')
class AnimatedEmojiDrawable(Drawable):
    CACHE_TYPE_MESSAGES = 0
    CACHE_TYPE_KEYBOARD = 1
    CACHE_TYPE_ALERT_PREVIEW = 2
    CACHE_TYPE_EMOJI_STATUS = 4
    def __init__(self, cache_type, account, document):
        Drawable.__init__(self)
        self.cacheType = int(cache_type)
        self.currentAccount = int(account)
        self.documentId = int(getattr(document, 'id', document))
        self.document = document if hasattr(document, 'id') else _document(account, self.documentId)
        self._receiver = ImageReceiver(self)
        self._receiver.setCurrentAccount(self.currentAccount)
        self._views = set()
        self._alpha = 255
        self._size = 32
        self._lottie = None
        self._animation_generation = 0
        if self.document is not None:
            self._set_document(self.document)
            return
        if self.documentId:
            _fetch_document(account, self.documentId, self._set_document)

    @staticmethod
    def findDocument(account, identifier):
        return _document(account, identifier)

    @staticmethod
    def make(account, cache_type, document):
        return AnimatedEmojiDrawable(cache_type, account, document)

    def _set_document(self, document):
        if document is None:
            return
        self.document = document
        self._receiver.setImage(ImageLocation.getForDocument(document), '%d_%d' % (self._size, self._size), document)
        if 'tgsticker' in str(getattr(document, 'mime_type', '')):
            from onegram.emulation.telegram_media import FileLoader
            from onegram.native import native_views
            path = str(FileLoader.getInstance(self.currentAccount).getPathToAttach(document, True))
            if os.path.exists(path):
                self._prepare_lottie(path)
            else:
                from onegram.emulation import telegram_core
                telegram_core.download(document, path, (lambda loaded, total: None), (lambda loaded_path, error: native_views.post((lambda: self._prepare_lottie(loaded_path))) if loaded_path else None))
        self.invalidateSelf()
        self.invalidate()

    def _prepare_lottie(self, path):
        from onegram import objc
        if not path or not objc.available():
            return
        from onegram.emulation.telegram_lottie import RLottieDrawable
        animation = RLottieDrawable(path, self._size, self._size)
        if animation.getFramesCount() <= 0:
            return
        self._lottie = animation
        self._animation_generation += 1
        self._animate(self._animation_generation)

    def _animate(self, generation):
        if not self._views or self._lottie is None or self._animation_generation != generation:
            return
        from onegram.native import native_views
        animation = self._lottie
        count = animation.getFramesCount()
        if count < 1:
            return
        frame = (getattr(self, '_frame', -1) + 1) % count
        self._frame = frame
        animation.setCurrentFrame(frame)
        self.invalidate()
        delay = max(0.03333333333333333, animation.getDuration() / (1000.0 * count))
        native_views.post((lambda: self._animate(generation)), delay)

    def invalidate(self):
        for view in tuple(self._views):
            view.invalidate()
        self.invalidateSelf()

    def addView(self, view):
        self._views.add(view)
        if self._lottie is not None and len(self._views) == 1:
            self._animation_generation += 1
            self._animate(self._animation_generation)

    def removeView(self, view):
        self._views.discard(view)
        if not self._views:
            self._animation_generation += 1

    def draw(self, canvas):
        bounds = self.getBounds()
        if self._lottie is not None:
            self._lottie.setBounds(bounds)
            return self._lottie.draw(canvas)
        self._receiver.setImageCoords(bounds.left, bounds.top, bounds.width(), bounds.height())
        return self._receiver.draw(canvas)

    def setAlpha(self, alpha):
        self._alpha = int(alpha)
        self._receiver.setAlpha(self._alpha / 255.0)

    def getAlpha(self):
        return self._alpha

    def setColorFilter(self, color_filter):
        self._receiver.setColorFilter(color_filter)

    def getOpacity(self):
        return -3

    def getIntrinsicWidth(self):
        return self._size

    def getIntrinsicHeight(self):
        return self._size


@java_class('org.telegram.ui.Components.AnimatedEmojiDrawable$SwapAnimatedEmojiDrawable')
class SwapAnimatedEmojiDrawable(Drawable):
    def __init__(self, view, size, *arguments):
        Drawable.__init__(self)
        self._view = view
        self._size = int(size)
        self._drawable = None
        from onegram.emulation.telegram_core import selected_account
        self._account = selected_account()
        self._attached = False

    def set(self, document, animated=False):
        if self._drawable is not None and isinstance(self._drawable, AnimatedEmojiDrawable):
            self._drawable.removeView(self._view)
        if isinstance(document, Drawable):
            self._drawable = document
        elif document is None:
            self._drawable = None
        else:
            self._drawable = AnimatedEmojiDrawable(0, self._account, document)
        if isinstance(self._drawable, AnimatedEmojiDrawable):
            self._drawable.addView(self._view)
        self.invalidateSelf()
        if self._view is not None:
            self._view.invalidate()

    def draw(self, canvas):
        if self._drawable is not None:
            self._drawable.setBounds(self.getBounds())
            self._drawable.draw(canvas)

    def attach(self):
        self._attached = True
        if isinstance(self._drawable, AnimatedEmojiDrawable):
            self._drawable._receiver.onAttachedToWindow()

    def detach(self):
        self._attached = False
        if isinstance(self._drawable, AnimatedEmojiDrawable):
            self._drawable._receiver.onDetachedFromWindow()

    def play(self):
        if self._view is not None:
            self._view.invalidate()

    def setAlpha(self, alpha):
        if self._drawable is not None:
            self._drawable.setAlpha(alpha)

    def setColorFilter(self, color_filter):
        if self._drawable is not None:
            self._drawable.setColorFilter(color_filter)

    def getOpacity(self):
        return -3

    def getIntrinsicWidth(self):
        return self._size

    def getIntrinsicHeight(self):
        return self._size


AnimatedEmojiDrawable.SwapAnimatedEmojiDrawable = SwapAnimatedEmojiDrawable

@java_class('org.telegram.ui.Components.StickersAlert')
class StickersAlert(BottomSheet):
    @signature('android.content.Context', 'org.telegram.ui.ActionBar.BaseFragment', 'org.telegram.tgnet.TLRPC$InputStickerSet')
    def __init__(self, context, fragment, input_set):
        BottomSheet.__init__(self, context, False)
        self.fragment = fragment
        self.inputStickerSet = input_set
        self._content = LinearLayout(context)
        self._content.setOrientation(LinearLayout.VERTICAL)
        self._content.setPadding(16, 8, 16, 16)
        scrolling = ScrollView(context)
        scrolling.addView(self._content, FrameLayout.LayoutParams(-1, -2))
        self.setCustomView(scrolling)
        self.setTitle('Stickers', True)
        self._populate()

    def _populate(self):
        from onegram.native import native_views
        from onegram.emulation.telegram_messenger import AndroidUtilities
        account = int(getattr(self.fragment, 'currentAccount', 0))
        media = MediaDataController.getInstance(account)
        def display(sticker_set):
            if sticker_set is None:
                return
            label = getattr(getattr(sticker_set, 'set', None), 'title', None)
            if label:
                self.setTitle(label, True)
            self._content.removeAllViews()
            row = None
            for index, document in enumerate(getattr(sticker_set, 'documents', ()) or ()):
                if index % 4 == 0:
                    row = LinearLayout(self.getContext())
                    row.setOrientation(LinearLayout.HORIZONTAL)
                    self._content.addView(row, LinearLayout.LayoutParams(-1, AndroidUtilities.dp(88)))
                image = BackupImageView(self.getContext())
                image.getImageReceiver().setCurrentAccount(account)
                image.setImage(ImageLocation.getForDocument(document), '80_80', document)
                row.addView(image, LinearLayout.LayoutParams(0, -1, 1.0))
                continue

        cached = media.getStickerSet(self.inputStickerSet, (lambda result: native_views.post((lambda: display(result)))))
        if cached is not None:
            display(cached)


