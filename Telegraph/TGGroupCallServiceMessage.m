#import "TGGroupCallServiceMessage.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"


@implementation TGGroupCallServiceMessage

+ (bool)isGroupCallAction:(TGActionMediaAttachment *)action
{
    int32_t actionType = action.actionType;
    return actionType == TGMessageActionGroupCall || actionType == 42 || actionType == 43;
}

+ (NSString *)scheduledTextWithDate:(int32_t)date authorName:(NSString *)authorName isBroadcastChannel:(bool)isBroadcastChannel
{
    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDate *dateValue = [NSDate dateWithTimeIntervalSince1970:(NSTimeInterval)date];
    NSDate *now = [NSDate date];
    NSDateComponents *dateComponents = [calendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:dateValue];
    NSDateComponents *todayComponents = [calendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:now];
    NSDateComponents *tomorrowComponents = [calendar components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:[now dateByAddingTimeInterval:86400.0]];

    NSString *dayString = @"";
    NSString *timeString = nil;
    if ([dateComponents isEqual:todayComponents])
    {
        dayString = @"Today";
        timeString = [TGDateUtils stringForShortTime:date];
    }
    else if ([dateComponents isEqual:tomorrowComponents])
    {
        dayString = @"Tomorrow";
        timeString = [TGDateUtils stringForShortTime:date];
    }
    else
    {
        timeString = [TGDateUtils stringForPreciseDate:date];
    }

    if (isBroadcastChannel || authorName.length == 0)
    {
        NSString *format = [NSString stringWithFormat:@"Notification.VoiceChatScheduled%@Channel", dayString];
        return [[NSString alloc] initWithFormat:TGLocalized(format), timeString];
    }

    NSString *format = [NSString stringWithFormat:@"Notification.VoiceChatScheduled%@", dayString];
    return [[NSString alloc] initWithFormat:TGLocalized(format), authorName, timeString];
}

+ (NSString *)textForAction:(TGActionMediaAttachment *)action authorName:(NSString *)authorName isBroadcastChannel:(bool)isBroadcastChannel invitedNames:(NSArray *)invitedNames invitedSelf:(bool)invitedSelf
{
    NSString *safeAuthorName = authorName != nil ? authorName : @"";
    int32_t actionType = action.actionType;

    if (actionType == 43)
    {
        NSNumber *scheduleDate = action.actionData[@"scheduleDate"];
        return [self scheduledTextWithDate:[scheduleDate intValue] authorName:safeAuthorName isBroadcastChannel:isBroadcastChannel];
    }

    if (actionType == 42)
    {
        if (invitedSelf)
            return [[NSString alloc] initWithFormat:TGLocalized(@"Notification.VoiceChatInvitationForYou"), safeAuthorName];
        NSString *names = [invitedNames componentsJoinedByString:@", "];
        return [[NSString alloc] initWithFormat:TGLocalized(@"Notification.VoiceChatInvitation"), safeAuthorName, names];
    }

    if (actionType == TGMessageActionGroupCall)
    {
        NSNumber *duration = action.actionData[@"duration"];
        if (duration != nil)
        {
            int32_t durationValue = [duration intValue];
            if (durationValue <= 0)
                durationValue = 0;
            NSString *durationString = [TGStringUtils stringForCallDurationSeconds:(NSUInteger)durationValue];
            if (isBroadcastChannel || safeAuthorName.length == 0)
                return [[NSString alloc] initWithFormat:TGLocalized(@"Notification.VoiceChatEnded"), durationString];
            return [[NSString alloc] initWithFormat:TGLocalized(@"Notification.VoiceChatEndedGroup"), safeAuthorName, durationString];
        }

        if (isBroadcastChannel || safeAuthorName.length == 0)
            return TGLocalized(@"Notification.VoiceChatStartedChannel");
        return [[NSString alloc] initWithFormat:TGLocalized(@"Notification.VoiceChatStarted"), safeAuthorName];
    }

    return @"";
}

@end
