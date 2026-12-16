#import "TGCollectionItemView.h"

@interface TGOnegramAppIconCollectionItemView : TGCollectionItemView

- (void)setIconImage:(UIImage *)image;
- (void)setTitle:(NSString *)title subtitle:(NSString *)subtitle;
- (void)setIsChecked:(bool)isChecked;

@end
