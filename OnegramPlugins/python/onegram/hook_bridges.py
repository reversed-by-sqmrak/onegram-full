NATIVE_METHOD_BRIDGES = {'org.telegram.ui.ChatActivity': frozenset(('<init>', 'onFragmentCreate', 'createView', 'onResume', 'onTransitionAnimationStart', 'onTransitionAnimationEnd', 'onBecomeFullyVisible', 'onBecomeFullyHidden', 'onPause', 'onFragmentDestroy')), 'org.telegram.ui.ProfileActivity': frozenset(('<init>', 'onFragmentCreate', 'createView', 'onResume', 'onTransitionAnimationStart', 'onTransitionAnimationEnd', 'onBecomeFullyVisible', 'onBecomeFullyHidden', 'onPause', 'onFragmentDestroy')), 'org.telegram.ui.SettingsActivity': frozenset(('<init>', 'onFragmentCreate', 'createView', 'onResume', 'onTransitionAnimationStart', 'onTransitionAnimationEnd', 'onBecomeFullyVisible', 'onBecomeFullyHidden', 'onPause', 'onFragmentDestroy')), 'org.telegram.ui.DialogsActivity': frozenset(('<init>', 'onFragmentCreate', 'createView', 'onResume', 'onTransitionAnimationStart', 'onTransitionAnimationEnd', 'onBecomeFullyVisible', 'onBecomeFullyHidden', 'onPause', 'onFragmentDestroy')), 'org.telegram.ui.Components.ChatAvatarContainer': frozenset(('updateSubtitle', 'onAvatarClick', 'openProfile')), 'org.telegram.ui.Cells.ChatMessageCell': frozenset(('<init>', 'setMessageObject', 'setMessageObjectInternal', 'setMessageContent')), 'org.telegram.messenger.browser.Browser': frozenset(('openUrl',)), 'org.telegram.ui.LaunchActivity': frozenset(('onActivityResult',)), 'org.telegram.messenger.SendMessagesHelper': frozenset(('sendMessage',))}

def is_bridged(class_name, method_name=None):
    if class_name in NATIVE_METHOD_BRIDGES:
        return method_name is None or method_name in NATIVE_METHOD_BRIDGES[class_name]
    if method_name is None:
        class_name, separator, method_name = class_name.rpartition('.')
        return bool(separator and method_name in NATIVE_METHOD_BRIDGES.get(class_name, ()))
    return False

