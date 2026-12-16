import threading
from onegram import objc
from onegram.native import native_views, uikit
_lock = threading.RLock()
_active = {}
_delegate_class = None

def _dismissed(dialog):
    with _lock:
        _active.pop(dialog.pointer, None)

def _delegate():
    global _delegate_class
    with _lock:
        if _delegate_class is not None:
            return _delegate_class
        encoding = 'v@:@q' if objc.encoding.POINTER_SIZE == 8 else 'v@:@i'
        @objc.define('OGOnegramSDKDialogDelegate', 'NSObject', protocols=('UIAlertViewDelegate', 'UIActionSheetDelegate'))
        class DialogDelegate(objc.ObjCPeer):
            handler = None
            @objc.method(encoding)
            def alertView_clickedButtonAtIndex_(self, alert, index):
                self.handler(int(index))

            @objc.method(encoding)
            def actionSheet_clickedButtonAtIndex_(self, sheet, index):
                self.handler(int(index))

            @objc.method(encoding)
            def alertView_didDismissWithButtonIndex_(self, alert, index):
                _dismissed(alert)

            @objc.method(encoding)
            def actionSheet_didDismissWithButtonIndex_(self, sheet, index):
                _dismissed(sheet)

            @objc.method('v@:@')
            def alertViewCancel_(self, alert):
                self.handler(-1)

            @objc.method('v@:@')
            def actionSheetCancel_(self, sheet):
                self.handler(-1)


        _delegate_class = DialogDelegate
        return DialogDelegate

def _show(title, message, actions, callback, *, action_sheet=False, text_value=None):
    if not native_views.available():
        raise RuntimeError('UIKit is unavailable')
    delegate_class = _delegate()
    done = [False]
    def choose(index):
        if done[0]:
            return
        done[0] = True
        index(index if 0 <= index < len(actions) else None)

    owner = delegate_class.create()
    owner_peer = objc.peer(owner)
    owner_peer.handler = choose
    if action_sheet:
        view = uikit.key_window()
        if view is None:
            raise RuntimeError('No active window for the action sheet')
        dialog = uikit.cls('UIActionSheet').send('alloc').send('initWithTitle:delegate:cancelButtonTitle:destructiveButtonTitle:otherButtonTitles:', objc.ns_string(title), owner, None, None, None)
    else:
        dialog = uikit.cls('UIAlertView').send('alloc').send('initWithTitle:message:delegate:cancelButtonTitle:otherButtonTitles:', objc.ns_string(title), objc.ns_string(message), owner, None, None)
    for action in actions:
        dialog.send('addButtonWithTitle:', objc.ns_string(str(action)))
    if text_value is not None:
        dialog.send('setAlertViewStyle:', 2)
        dialog.send('textFieldAtIndex:', 0).send('setText:', objc.ns_string(str(text_value)))
    if action_sheet:
        dialog.send('addButtonWithTitle:', objc.ns_string(uikit.localized('Common.Cancel', 'Cancel')))
        dialog.send('setCancelButtonIndex:', len(actions))
    with _lock:
        _active[dialog.pointer] = dialog, owner, owner_peer
    if action_sheet:
        dialog.send('showInView:', view)
    else:
        dialog.send('show')
    return dialog

def alert(title, message, buttons, callback):
    return _show(title, message, buttons, callback)

def sheet(title, buttons, callback):
    return _show(title, None, buttons, callback, action_sheet=True)

def input(title, value, callback):
    if not uikit.at_least(5):
        raise RuntimeError('Text-entry alerts require iOS 5 or later')
    active = [None]
    def selected(index):
        if index == 0:
            field = active[0].send('textFieldAtIndex:', 0)
            callback(objc.to_python(field.send('text')))
            return
        callback(None)

    dialog = _show(title, '', (uikit.localized('Common.OK', 'OK'), uikit.localized('Common.Cancel', 'Cancel')), selected, text_value=value)
    active[0] = dialog
    return dialog

def progress(title, message, on_cancel=None):
    actions = (uikit.localized('Common.Cancel', 'Cancel'),) if on_cancel is not None else ()
    dialog = _show(title, message, actions, (lambda index: on_cancel() if index == 0 and on_cancel is not None else None))
    indicator = uikit.cls('UIActivityIndicatorView').send('alloc').send('initWithActivityIndicatorStyle:', 0)
    bounds = dialog.send('bounds')
    indicator.send('setCenter:', objc.CGPoint(bounds.size.width / 2, bounds.size.height - 26))
    dialog.send('addSubview:', indicator)
    indicator.send('startAnimating')
    return dialog

def update_progress(dialog, message):
    if dialog is None:
        return
    with _lock:
        if dialog.pointer not in _active:
            return
    dialog.send('setMessage:', objc.ns_string(str(message)))

def dismiss(dialog):
    if dialog is None:
        return
    with _lock:
        current = _active.get(dialog.pointer)
        if current is None or current[0] is not dialog:
            return
    dialog.send('dismissWithClickedButtonIndex:animated:', -1, True)

def toast(text, icon=None):
    if icon is not None:
        raise RuntimeError('Native bulletin icons require a UIKit image, not an Android drawable identifier')
    if not native_views.available():
        raise RuntimeError('UIKit is unavailable')
    window = uikit.key_window()
    if window is None:
        raise RuntimeError('No active window for the banner')
    bounds = window.send('bounds')
    width = min(bounds.size.width - 32, 340)
    label = uikit.cls('UILabel').send('alloc').send('initWithFrame:', objc.CGRect.make((bounds.size.width - width) / 2, bounds.size.height - 112, width, 68))
    label.send('setText:', objc.ns_string(str(text)))
    label.send('setTextAlignment:', 1)
    label.send('setNumberOfLines:', 3)
    label.send('setTextColor:', uikit.color(4294967295))
    label.send('setBackgroundColor:', uikit.color(3709870112))
    layer = label.send('layer')
    layer.send('setCornerRadius:', 12.0)
    layer.send('setMasksToBounds:', True)
    window.send('addSubview:', label)
    native_views.post((lambda: label.send('removeFromSuperview')), 2.5, system=True)
    return True

