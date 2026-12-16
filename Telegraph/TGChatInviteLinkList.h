#import <Foundation/Foundation.h>

@interface TGChatInviteLinkList : NSObject

@property (nonatomic, strong, readonly) NSArray *links;
@property (nonatomic, readonly) int32_t count;

- (instancetype)initWithCount:(int32_t)count links:(NSArray *)links;

@end
