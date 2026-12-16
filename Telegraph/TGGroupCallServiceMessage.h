#import <Foundation/Foundation.h>

@class TGActionMediaAttachment;

@interface TGGroupCallServiceMessage : NSObject

+ (bool)isGroupCallAction:(TGActionMediaAttachment *)action;
+ (NSString *)scheduledTextWithDate:(int32_t)date authorName:(NSString *)authorName isBroadcastChannel:(bool)isBroadcastChannel;
+ (NSString *)textForAction:(TGActionMediaAttachment *)action authorName:(NSString *)authorName isBroadcastChannel:(bool)isBroadcastChannel invitedNames:(NSArray *)invitedNames invitedSelf:(bool)invitedSelf;

@end
