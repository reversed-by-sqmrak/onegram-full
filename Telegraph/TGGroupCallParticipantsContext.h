#import <Foundation/Foundation.h>

#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"

@class TGGroupCallReference;
@class TGGroupCallParticipantsState;

@interface TGGroupCallParticipantsContext : NSObject

@property (nonatomic, copy) void (^stateUpdated)(TGGroupCallParticipantsState *state);
@property (nonatomic, copy) void (^memberJoined)(int64_t peerId);
@property (nonatomic, strong, readonly) TGGroupCallParticipantsState *state;

- (instancetype)initWithReference:(TGGroupCallReference *)reference myPeerId:(int64_t)myPeerId sortAscending:(bool)sortAscending;

- (void)notifyStateUpdated;
- (int)compareParticipant:(id)participant with:(id)other;
- (void)sortParticipants;
- (int)indexOfPeerId:(int64_t)peerId;
- (void)mergeParticipants:(NSArray *)participants;
- (void)resetWithParticipants:(NSArray *)participants nextOffset:(NSString *)nextOffset totalCount:(int32_t)totalCount version:(int32_t)version;
- (void)setSortAscending:(bool)sortAscending;
- (void)setMyPeerId:(int64_t)myPeerId;
- (void)setTotalCount:(int32_t)totalCount;
- (void)addParticipantsUpdate:(NSArray *)participants version:(int32_t)version;
- (void)processUpdates;
- (void)resetFromServer;
- (void)continueAfterLoading;
- (void)loadMore;
- (void)ensureHaveParticipantsWithSsrcs:(NSArray *)ssrcs;
- (void)loadMissingSsrcs;
- (void)reportSpeakingPeerIds:(NSSet *)peerIds;
- (void)resetStaleActivityRanks;
- (void)updateLocalParticipant:(id)participant;
- (void)removeParticipantWithPeerId:(int64_t)peerId;

@end
