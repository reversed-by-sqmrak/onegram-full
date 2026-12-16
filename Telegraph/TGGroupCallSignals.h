#import <Foundation/Foundation.h>

#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"

@class TGGroupCallReference;
@class TGGroupCallParticipantsPage;
@class TLInputPeer;

@interface TGGroupCallSignals : NSObject

+ (TLInputPeer *)inputPeerForPeerId:(int64_t)peerId;
+ (void)processUsers:(NSArray *)users chats:(NSArray *)chats;
+ (NSArray *)updatesFromUpdates:(id)updates;
+ (SSignal *)updatesRequest:(id)request;
+ (TGGroupCallParticipantsPage *)pageWithParticipants:(NSArray *)participants nextOffset:(NSString *)nextOffset totalCount:(int32_t)totalCount version:(int32_t)version;
+ (SSignal *)createGroupCallForPeerId:(int64_t)peerId title:(NSString *)title scheduleDate:(int32_t)scheduleDate;
+ (SSignal *)groupCallWithReference:(TGGroupCallReference *)reference limit:(int32_t)limit;
+ (SSignal *)participantsWithReference:(TGGroupCallReference *)reference sources:(NSArray *)sources offset:(NSString *)offset limit:(int32_t)limit;
+ (SSignal *)joinGroupCallWithReference:(TGGroupCallReference *)reference joinAsPeerId:(int64_t)joinAsPeerId muted:(bool)muted inviteHash:(NSString *)inviteHash payload:(NSString *)payload;
+ (SSignal *)leaveGroupCallWithReference:(TGGroupCallReference *)reference source:(uint32_t)source;
+ (SSignal *)discardGroupCallWithReference:(TGGroupCallReference *)reference;
+ (SSignal *)editParticipantWithReference:(TGGroupCallReference *)reference peerId:(int64_t)peerId muted:(NSNumber *)muted volume:(NSNumber *)volume raiseHand:(NSNumber *)raiseHand;
+ (SSignal *)toggleJoinMutedWithReference:(TGGroupCallReference *)reference joinMuted:(bool)joinMuted;
+ (SSignal *)editTitleWithReference:(TGGroupCallReference *)reference title:(NSString *)title;
+ (SSignal *)joinAsPeerIdsForPeerId:(int64_t)peerId;
+ (SSignal *)checkGroupCallWithReference:(TGGroupCallReference *)reference sources:(NSArray *)sources;
+ (SSignal *)inviteUserIds:(NSArray *)userIds reference:(TGGroupCallReference *)reference;
+ (SSignal *)exportInviteLinkWithReference:(TGGroupCallReference *)reference canSelfUnmute:(bool)canSelfUnmute;
+ (SSignal *)toggleStartSubscriptionWithReference:(TGGroupCallReference *)reference subscribed:(bool)subscribed;
+ (SSignal *)startScheduledGroupCallWithReference:(TGGroupCallReference *)reference;
+ (SSignal *)streamChannelsWithReference:(TGGroupCallReference *)reference;
+ (SSignal *)streamPartWithReference:(TGGroupCallReference *)reference datacenterId:(int32_t)datacenterId timestampMilliseconds:(int64_t)timestampMilliseconds durationMilliseconds:(int64_t)durationMilliseconds;

@end
