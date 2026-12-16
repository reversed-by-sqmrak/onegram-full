#import <Foundation/Foundation.h>

@interface TGGroupCallAudioLevel : NSObject

@property (nonatomic, readonly) uint32_t ssrc;
@property (nonatomic, readonly) float level;
@property (nonatomic, readonly) bool hasVoice;

- (instancetype)initWithSsrc:(uint32_t)ssrc level:(float)level hasVoice:(bool)hasVoice;

@end
