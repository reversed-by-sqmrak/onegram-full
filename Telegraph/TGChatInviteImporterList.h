#import <Foundation/Foundation.h>

@interface TGChatInviteImporterList : NSObject

@property (nonatomic, strong, readonly) NSArray *importers;
@property (nonatomic, readonly) int32_t count;

- (instancetype)initWithCount:(int32_t)count importers:(NSArray *)importers;

@end
