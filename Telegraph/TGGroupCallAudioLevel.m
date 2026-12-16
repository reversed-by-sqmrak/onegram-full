#import "TGGroupCallAudioLevel.h"

@interface TGGroupCallAudioLevel ()

@property (nonatomic) uint32_t ssrc;
@property (nonatomic) float level;
@property (nonatomic) bool hasVoice;

@end

@implementation TGGroupCallAudioLevel

- (instancetype)initWithSsrc:(uint32_t)ssrc level:(float)level hasVoice:(bool)hasVoice
{
    self = [super init];
    if (self != nil)
    {
        _ssrc = ssrc;
        _level = level;
        _hasVoice = hasVoice;
    }
    return self;
}

@end
