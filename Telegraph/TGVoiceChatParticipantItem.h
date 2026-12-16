#import <UIKit/UIKit.h>

@interface TGVoiceChatParticipantItem : NSObject

@property (nonatomic) int64_t peerId;
@property (nonatomic, strong) NSString *title;
@property (nonatomic, strong) NSString *firstName;
@property (nonatomic, strong) NSString *lastName;
@property (nonatomic, strong) NSString *avatarUrl;
@property (nonatomic) bool isUser;
@property (nonatomic, strong) NSString *status;
@property (nonatomic, strong) UIColor *statusColor;
@property (nonatomic) int icon;
@property (nonatomic) bool microphoneMuted;
@property (nonatomic, strong) UIColor *microphoneColor;
@property (nonatomic, strong) UIColor *wavesColor;

- (bool)isEqualToItem:(TGVoiceChatParticipantItem *)item;

@end
