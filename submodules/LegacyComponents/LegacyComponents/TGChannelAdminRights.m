#import "TGChannelAdminRights.h"

#import "PSKeyValueCoder.h"

@interface TGChannelAdminRights ()
{
    int32_t _flags;
}

@end

@implementation TGChannelAdminRights

- (instancetype)initWithCanChangeInfo:(bool)canChangeInfo canPostMessages:(bool)canPostMessages canEditMessages:(bool)canEditMessages canDeleteMessages:(bool)canDeleteMessages canBanUsers:(bool)canBanUsers canInviteUsers:(bool)canInviteUsers canChangeInviteLink:(bool)canChangeInviteLink canPinMessages:(bool)canPinMessages canAddAdmins:(bool)canAddAdmins canManageDirectMessages:(bool)canManageDirectMessages canManageCalls:(bool)canManageCalls {
    self = [super init];
    if (self != nil) {
        _canChangeInfo = canChangeInfo;
        _canPostMessages = canPostMessages;
        _canEditMessages = canEditMessages;
        _canDeleteMessages = canDeleteMessages;
        _canBanUsers = canBanUsers;
        _canInviteUsers = canInviteUsers;
        _canChangeInviteLink = canChangeInviteLink;
        _canPinMessages = canPinMessages;
        _canAddAdmins = canAddAdmins;
        _canManageDirectMessages = canManageDirectMessages;
        _canManageCalls = canManageCalls;

        int32_t flags = 0;
        if (canChangeInfo) flags |= (1 << 0);
        if (canPostMessages) flags |= (1 << 1);
        if (canEditMessages) flags |= (1 << 2);
        if (canDeleteMessages) flags |= (1 << 3);
        if (canBanUsers) flags |= (1 << 4);
        if (canInviteUsers) flags |= (1 << 5);
        if (canChangeInviteLink) flags |= (1 << 6);
        if (canPinMessages) flags |= (1 << 7);
        if (canAddAdmins) flags |= (1 << 9);
        if (canManageDirectMessages) flags |= (1 << 17);
        if (canManageCalls) flags |= (1 << 11);
        _flags = flags;
    }
    return self;
}

- (instancetype)initWithCanChangeInfo:(bool)canChangeInfo canPostMessages:(bool)canPostMessages canEditMessages:(bool)canEditMessages canDeleteMessages:(bool)canDeleteMessages canBanUsers:(bool)canBanUsers canInviteUsers:(bool)canInviteUsers canChangeInviteLink:(bool)canChangeInviteLink canPinMessages:(bool)canPinMessages canAddAdmins:(bool)canAddAdmins canManageDirectMessages:(bool)canManageDirectMessages {
    return [self initWithCanChangeInfo:canChangeInfo canPostMessages:canPostMessages canEditMessages:canEditMessages canDeleteMessages:canDeleteMessages canBanUsers:canBanUsers canInviteUsers:canInviteUsers canChangeInviteLink:canChangeInviteLink canPinMessages:canPinMessages canAddAdmins:canAddAdmins canManageDirectMessages:canManageDirectMessages canManageCalls:false];
}

- (instancetype)initWithFlags:(int32_t)flags {
    TGChannelAdminRights *rights = [self initWithCanChangeInfo:flags & (1 << 0) canPostMessages:flags & (1 << 1) canEditMessages:flags & (1 << 2) canDeleteMessages:flags & (1 << 3) canBanUsers:flags & (1 << 4) canInviteUsers:flags & (1 << 5) canChangeInviteLink:flags & (1 << 6) canPinMessages:flags & (1 << 7) canAddAdmins:flags & (1 << 9) canManageDirectMessages:flags & (1 << 17) canManageCalls:flags & (1 << 11)];
    rights->_canManageTopics = (flags & 0x2000) != 0;
    rights->_flags = flags;
    return rights;
}

- (int32_t)tlFlags {
    return _flags;
}

- (bool)isAnonymous {
    return (self->_flags & 0x400) != 0;
}

- (bool)canPostStories {
    return (self->_flags & 0x4000) != 0;
}

- (bool)canEditStories {
    return (self->_flags & 0x8000) != 0;
}

- (bool)canDeleteStories {
    return (self->_flags & 0x10000) != 0;
}

- (bool)hasFlag:(int32_t)flag {
    return (self.tlFlags & flag) != 0;
}

- (instancetype)withFlag:(int32_t)flag enabled:(bool)enabled {
    int32_t flags = self.tlFlags;
    flags = enabled ? (flags | flag) : (flags & ~flag);
    return [[TGChannelAdminRights alloc] initWithFlags:flags];
}

- (NSUInteger)hash {
    return (NSUInteger)self.tlFlags;
}

- (bool)hasAnyRights {
    return [self tlFlags] != 0;
}

- (int32_t)numberOfRights {
    int32_t flags = [self tlFlags];
    int32_t count = 0;
    for (int i = 0; i < 31; i++) {
        if (flags == 0) {
            break;
        }
        if ((flags & 1) != 0) {
            count++;
        }
        flags = flags >> 1;
    }
    return count;
}

- (instancetype)initWithKeyValueCoder:(PSKeyValueCoder *)coder {
    int32_t flags = [coder decodeInt32ForCKey:"f"];
    return [self initWithFlags:flags];
}

- (void)encodeWithKeyValueCoder:(PSKeyValueCoder *)coder {
    [coder encodeInt32:[self tlFlags] forCKey:"f"];
}

- (BOOL)isEqual:(id)object {
    if (![object isKindOfClass:[TGChannelAdminRights class]]) {
        return false;
    }
    TGChannelAdminRights *other = object;
    return [self tlFlags] == [other tlFlags];
}

@end
