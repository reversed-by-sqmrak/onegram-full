#import "TGCollectionMenuController.h"

@class TGConversation;

@interface TGMessageStatsController : TGCollectionMenuController

- (instancetype)initWithConversation:(TGConversation *)conversation messageId:(int)messageId datacenterId:(int)datacenterId;

@end
