#import "TGCollectionItem.h"

@class TGChatInviteLink;

@interface TGInviteLinkCollectionItem : TGCollectionItem

@property (nonatomic, strong) TGChatInviteLink *link;
@property (nonatomic, copy) void (^selected)(TGChatInviteLink *link);

- (instancetype)initWithLink:(TGChatInviteLink *)link selected:(void (^)(TGChatInviteLink *link))selected;

+ (int32_t)stateForLink:(TGChatInviteLink *)link time:(int32_t)time;
+ (UIColor *)colorForState:(int32_t)state;
+ (NSString *)statusForLink:(TGChatInviteLink *)link time:(int32_t)time;
+ (NSString *)durationString:(int32_t)duration;
+ (UIImage *)iconWithColor:(UIColor *)color diameter:(CGFloat)diameter;

@end
