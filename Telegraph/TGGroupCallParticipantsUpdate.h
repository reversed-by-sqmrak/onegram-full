#import <Foundation/Foundation.h>

@interface TGGroupCallParticipantsUpdate : NSObject

@property (nonatomic, strong) NSArray *participants;
@property (nonatomic) int32_t version;

@end
