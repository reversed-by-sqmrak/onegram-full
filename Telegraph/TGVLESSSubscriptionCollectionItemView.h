#import "TGCollectionItemView.h"

@class TGVLESSSubscriptionCollectionItem;

@interface TGVLESSSubscriptionCollectionItemView : TGCollectionItemView

+ (UIFont *)titleFont;
+ (UIFont *)detailFont;
+ (UIFont *)announceFont;
+ (CGFloat)contentWidthForWidth:(CGFloat)width safeAreaInset:(UIEdgeInsets)safeAreaInset;
+ (CGFloat)heightForItem:(TGVLESSSubscriptionCollectionItem *)item width:(CGFloat)width;

- (void)setItem:(TGVLESSSubscriptionCollectionItem *)item;

@end
