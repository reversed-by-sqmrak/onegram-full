from onegram.jvm import (JavaObject, java_class, signature)

@java_class('org.telegram.ui.Components.Forum.ForumUtilities')
class ForumUtilities(JavaObject):
    @staticmethod
    @signature('org.telegram.ui.ActionBar.BaseFragment', 'long', 'org.telegram.tgnet.TLRPC$TL_forumTopic', 'int', returns='void')
    def openTopic(fragment, chat_id, topic, message_id):
        from onegram.emulation.java_lang import UnsupportedOperationException
        raise UnsupportedOperationException('Opening a forum topic requires native thread navigation unavailable in the Onegram plugin host')


