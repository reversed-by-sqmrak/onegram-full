#import <Foundation/Foundation.h>

#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"

@class TGGroupCallReference;
@class TGGroupCallSession;
@class TGGroupCallSummary;
@class TLUpdate;
@class SVariable;

@interface TGGroupCallManager : NSObject

@property (nonatomic, strong, readonly) TGGroupCallSession *currentSession;
@property (nonatomic, copy) void (^sessionEnded)(TGGroupCallSession *session, int reason, id error);

- (SSignal *)currentSessionSignal;
- (SVariable *)summaryVariableForPeerId:(int64_t)peerId;
- (void)setSummary:(TGGroupCallSummary *)summary forPeerId:(int64_t)peerId;
- (SSignal *)groupCallSummaryForPeerId:(int64_t)peerId;
- (TGGroupCallReference *)activeGroupCallReferenceForPeerId:(int64_t)peerId;
- (int64_t)defaultJoinAsPeerIdForPeerId:(int64_t)peerId;
- (void)removeGroupCallForPeerId:(int64_t)peerId;
- (void)updateGroupCallReference:(TGGroupCallReference *)reference defaultJoinAsPeerId:(int64_t)defaultJoinAsPeerId forPeerId:(int64_t)peerId;
- (void)refreshGroupCallForPeerId:(int64_t)peerId;
- (void)fetchSummaryForPeerId:(int64_t)peerId force:(bool)force;
- (int64_t)peerIdForCallId:(int64_t)callId;
- (void)handleGroupCallUpdate:(TLUpdate *)update;
- (void)handleGroupCallParticipantsUpdate:(TLUpdate *)update;
- (SSignal *)createGroupCallForPeerId:(int64_t)peerId title:(NSString *)title scheduleDate:(int32_t)scheduleDate;
- (TGGroupCallSession *)startSessionWithPeerId:(int64_t)peerId reference:(TGGroupCallReference *)reference joinAsPeerId:(int64_t)joinAsPeerId inviteHash:(NSString *)inviteHash;
- (void)reset;

@end
