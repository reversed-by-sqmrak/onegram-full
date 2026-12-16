#import "TGVoiceChatControllerView.h"

@interface TGVoiceChatControllerView () {
    void (^_layoutBlock)(void);
}

@end

@implementation TGVoiceChatControllerView

- (void)layoutSubviews
{
    [super layoutSubviews];
    if (_layoutBlock != nil)
        _layoutBlock();
}

@end
