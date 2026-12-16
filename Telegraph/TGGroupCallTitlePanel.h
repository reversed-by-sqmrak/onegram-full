#import "TGModernConversationTitlePanel.h"

@class TGPresentation;

@class TGGroupCallSummary;

@interface TGGroupCallTitlePanel : TGModernConversationTitlePanel

@property (nonatomic, copy) void (^joinPressed)(void);

- (void)dealloc;
- (void)setPresentation:(TGPresentation *)presentation;
- (void)joinButtonHighlighted;
- (void)joinButtonUnhighlighted;
- (void)joinButtonPressed;
- (void)tapGesture:(id)gesture;
- (UIImage *)scheduledGradientImage;
- (NSString *)countdownString;
- (void)updateJoinButton;
- (void)countdownTimerEvent;
- (void)setSummary:(TGGroupCallSummary *)summary;
- (void)layoutSubviews;

@end
