#import <UIKit/UIKit.h>

@class TGAnimatedStickerFrames;

@interface TGVoiceChatAnimationView : UIView

@property (nonatomic, strong, readonly) NSString *currentName;
@property (nonatomic, readonly) bool isPlaying;
@property (nonatomic, copy) void (^completion)(void);

- (instancetype)initWithFrame:(CGRect)frame;
- (void)dealloc;
- (TGAnimatedStickerFrames *)framesForName:(NSString *)name;
- (void)displayFrame:(unsigned int)frame;
- (void)stopTimer;
- (void)stop;
- (void)setStaticFrameOfAnimationNamed:(NSString *)name last:(bool)last;
- (void)showFirstFrameOfAnimationNamed:(NSString *)name;
- (void)showLastFrameOfAnimationNamed:(NSString *)name;
- (void)playAnimationNamed:(NSString *)name;
- (void)timerEvent;
- (void)finishPlayback;

@end
