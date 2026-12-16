#import "TGCollectionItem.h"

@class TGOnegramAppIcon;

@interface TGOnegramAppIconCollectionItem : TGCollectionItem

@property (nonatomic, strong, readonly) TGOnegramAppIcon *icon;
@property (nonatomic, strong) NSString *subtitle;
@property (nonatomic) bool isChecked;
@property (nonatomic, copy) void (^pressed)(TGOnegramAppIconCollectionItem *item);

- (instancetype)initWithIcon:(TGOnegramAppIcon *)icon;

@end
