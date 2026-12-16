#import <Foundation/Foundation.h>

#import "PSCoding.h"

@class TLChannelAdminRights;

@interface TGChannelAdminRights : NSObject <PSCoding>

@property (nonatomic, readonly) bool canChangeInfo;
@property (nonatomic, readonly) bool canPostMessages;
@property (nonatomic, readonly) bool canEditMessages;
@property (nonatomic, readonly) bool canDeleteMessages;
@property (nonatomic, readonly) bool canBanUsers;
@property (nonatomic, readonly) bool canInviteUsers;
@property (nonatomic, readonly) bool canChangeInviteLink;
@property (nonatomic, readonly) bool canPinMessages;
@property (nonatomic, readonly) bool canAddAdmins;
@property (nonatomic, readonly) bool canManageDirectMessages;
@property (nonatomic, readonly) bool canManageCalls;
@property (nonatomic, readonly) bool isAnonymous;
@property (nonatomic, readonly) bool canManageTopics;
@property (nonatomic, readonly) bool canPostStories;
@property (nonatomic, readonly) bool canEditStories;
@property (nonatomic, readonly) bool canDeleteStories;

- (instancetype)initWithCanChangeInfo:(bool)canChangeInfo canPostMessages:(bool)canPostMessages canEditMessages:(bool)canEditMessages canDeleteMessages:(bool)canDeleteMessages canBanUsers:(bool)canBanUsers canInviteUsers:(bool)canInviteUsers canChangeInviteLink:(bool)canChangeInviteLink canPinMessages:(bool)canPinMessages canAddAdmins:(bool)canAddAdmins canManageDirectMessages:(bool)canManageDirectMessages;
- (instancetype)initWithCanChangeInfo:(bool)canChangeInfo canPostMessages:(bool)canPostMessages canEditMessages:(bool)canEditMessages canDeleteMessages:(bool)canDeleteMessages canBanUsers:(bool)canBanUsers canInviteUsers:(bool)canInviteUsers canChangeInviteLink:(bool)canChangeInviteLink canPinMessages:(bool)canPinMessages canAddAdmins:(bool)canAddAdmins canManageDirectMessages:(bool)canManageDirectMessages canManageCalls:(bool)canManageCalls;

- (instancetype)initWithFlags:(int32_t)flags;

- (int32_t)tlFlags;
- (bool)hasFlag:(int32_t)flag;
- (instancetype)withFlag:(int32_t)flag enabled:(bool)enabled;
- (NSUInteger)hash;
- (bool)hasAnyRights;
- (int32_t)numberOfRights;

@end
