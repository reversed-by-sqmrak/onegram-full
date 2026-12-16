#import "TGVoiceChatParticipantItem.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

@implementation TGVoiceChatParticipantItem

- (bool)isEqualToItem:(TGVoiceChatParticipantItem *)item
{
    if (item == nil)
        return false;
    if (self->_peerId != item.peerId)
        return false;
    if (!TGStringCompare(self->_title, item.title))
        return false;
    if (!TGStringCompare(self->_avatarUrl, item.avatarUrl))
        return false;
    if (!TGStringCompare(self->_status, item.status))
        return false;
    if (![self->_statusColor isEqual:item.statusColor])
        return false;
    if (self->_icon != item.icon)
        return false;
    if (self->_microphoneMuted != item.microphoneMuted)
        return false;
    if (![self->_microphoneColor isEqual:item.microphoneColor])
        return false;
    if (![self->_wavesColor isEqual:item.wavesColor])
        return false;
    return true;
}

@end
