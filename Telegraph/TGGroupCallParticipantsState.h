#import <Foundation/Foundation.h>

@class TGGroupCallParticipant;

@interface TGGroupCallParticipantsState : NSObject

@property (nonatomic, strong, readonly) NSArray *participants;
@property (nonatomic, readonly) int32_t totalCount;
@property (nonatomic, readonly) int32_t version;
@property (nonatomic, readonly) bool hasMore;

- (instancetype)initWithParticipants:(NSArray *)participants totalCount:(int32_t)totalCount version:(int32_t)version hasMore:(bool)hasMore;

- (TGGroupCallParticipant *)participantWithPeerId:(int64_t)peerId;
- (TGGroupCallParticipant *)participantWithSsrc:(uint32_t)ssrc;

@end
