#import <Foundation/Foundation.h>

@interface TGGroupCallParticipantsPage : NSObject

@property (nonatomic, strong, readonly) NSArray *participants;
@property (nonatomic, strong, readonly) NSString *nextOffset;
@property (nonatomic, readonly) int32_t totalCount;
@property (nonatomic, readonly) int32_t version;

- (instancetype)initWithParticipants:(NSArray *)participants nextOffset:(NSString *)nextOffset totalCount:(int32_t)totalCount version:(int32_t)version;

@end
