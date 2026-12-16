#import <UIKit/UIKit.h>

@interface TGVoiceChatControllerView : UIView

@property (nonatomic, copy) void (^layoutBlock)(void);

- (void)layoutSubviews;

@end
