#import "../submodules/MtProtoKit/MTProtoKit/MTMessageService.h"

@interface TGUpdateMessageService : NSObject <MTMessageService>

- (void)updatePts:(int)pts ptsCount:(int)ptsCount seq:(int)seq;
- (void)addUpdates:(id)body;

+ (bool)isGroupCallUpdate:(id)update;
+ (void)dispatchGroupCallUpdates:(NSArray *)updates users:(NSArray *)users chats:(NSArray *)chats;

@end
