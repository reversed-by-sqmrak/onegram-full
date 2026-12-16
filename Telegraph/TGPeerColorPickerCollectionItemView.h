#import "TGCollectionItemView.h"

@class TGPeerColorOption;

@interface TGPeerColorPickerCollectionItemView : TGCollectionItemView

@property (nonatomic, copy) void (^optionSelected)(TGPeerColorOption *);

+ (CGFloat)heightForOptionCount:(NSUInteger)optionCount width:(CGFloat)width;
- (void)setOptions:(NSArray *)options selectedColorId:(int)selectedColorId currentLevel:(int)currentLevel broadcast:(bool)broadcast;

@end
