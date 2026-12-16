#import "TGCollectionItem.h"

@interface TGVLESSSubscriptionCollectionItem : TGCollectionItem

@property (nonatomic, strong) NSString *title;
@property (nonatomic, strong) NSString *expiry;
@property (nonatomic) bool expiryIsWarning;
@property (nonatomic, strong) NSString *traffic;
@property (nonatomic) float trafficProgress;
@property (nonatomic, strong) NSString *status;
@property (nonatomic) bool statusIsError;
@property (nonatomic, strong) NSString *announce;
@property (nonatomic, copy) void (^pressed)(void);

- (instancetype)init;
- (void)setPressed:(void (^)(void))pressed;
- (void)itemSelected:(id)actionTarget;
- (Class)itemViewClass;
- (CGSize)itemSizeForContainerSize:(CGSize)containerSize;
- (CGSize)itemSizeForContainerSize:(CGSize)containerSize safeAreaInset:(UIEdgeInsets)safeAreaInset;
- (void)bindView:(TGCollectionItemView *)view;

@end
