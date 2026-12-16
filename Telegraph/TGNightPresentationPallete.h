#import "TGPresentationPallete.h"

@interface TGNightPresentationPallete : TGPresentationPallete

+ (NSUInteger)surfaceToneCount;
+ (uint32_t)surfaceColorForTone:(NSUInteger)tone;
+ (void)setSurfaceTone:(NSInteger)tone;

- (instancetype)init;
- (instancetype)initWithSurfaceTone:(int)surfaceTone;
- (uint32_t)surfaceRGB;

@end
