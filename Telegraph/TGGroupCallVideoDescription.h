#import <Foundation/Foundation.h>

@class TLGroupCallParticipantVideo;

@interface TGGroupCallVideoDescription : NSObject

@property (nonatomic, readonly) uint32_t audioSsrc;
@property (nonatomic, strong, readonly) NSArray *sourceGroups;
@property (nonatomic, strong, readonly) NSString *endpointId;
@property (nonatomic, readonly) bool isPaused;

+ (TGGroupCallVideoDescription *)descriptionWithVideo:(TLGroupCallParticipantVideo *)video;

@end
