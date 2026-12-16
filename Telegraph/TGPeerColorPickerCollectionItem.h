#import "TGCollectionItem.h"

@class TGPeerColorOption;
@class TGCollectionItemView;

@interface TGPeerColorPickerCollectionItem : TGCollectionItem

@property (nonatomic, strong) NSArray *options;
@property (nonatomic) int selectedColorId;
@property (nonatomic) int currentLevel;
@property (nonatomic) bool broadcast;
@property (nonatomic, copy) void (^optionSelected)(TGPeerColorOption *);

- (NSArray *)visibleOptions;

@end
