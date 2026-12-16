#import "TGChatInviteLink.h"

#import "TLExportedChatInvite.h"
#import "TLStarsSubscriptionPricing.h"

@interface TLExportedChatInvite$chatInviteExported (TGChatInviteLinkFields)

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) NSString *title;
@property (nonatomic) int64_t admin_id;
@property (nonatomic) int32_t date;
@property (nonatomic) int32_t start_date;
@property (nonatomic) int32_t expire_date;
@property (nonatomic) int32_t usage_limit;
@property (nonatomic) int32_t usage;
@property (nonatomic) int32_t requested;
@property (nonatomic) int32_t subscription_expired;
@property (nonatomic, retain) TLStarsSubscriptionPricing *subscription_pricing;

@end

@implementation TGChatInviteLink

- (instancetype)initWithTL:(TLExportedChatInvite *)invite
{
    self = [super init];
    if (self != nil)
    {
        if ([invite isKindOfClass:[TLExportedChatInvite$chatInviteExported class]])
        {
            TLExportedChatInvite$chatInviteExported *exported = (TLExportedChatInvite$chatInviteExported *)invite;
            _link = exported.link;
            _title = exported.title;
            _adminId = exported.admin_id;
            _date = exported.date;
            _startDate = exported.start_date;
            _expireDate = exported.expire_date;
            _usageLimit = exported.usage_limit;
            _usage = exported.usage;
            _requested = exported.requested;
            _subscriptionExpired = exported.subscription_expired;
            _revoked = (exported.flags & 1) != 0;
            _permanent = (exported.flags & 0x20) != 0;
            _requestNeeded = (exported.flags & 0x40) != 0;
            if ([exported.subscription_pricing isKindOfClass:[TLStarsSubscriptionPricing$starsSubscriptionPricing class]])
            {
                TLStarsSubscriptionPricing$starsSubscriptionPricing *pricing = (TLStarsSubscriptionPricing$starsSubscriptionPricing *)exported.subscription_pricing;
                _subscriptionPeriod = pricing.period;
                _subscriptionAmount = pricing.amount;
            }
        }
        else
        {
            return nil;
        }
    }
    return self;
}

- (bool)isExpiredAtTime:(int32_t)time
{
    return _expireDate != 0 && _expireDate <= time;
}

- (bool)isExhausted
{
    return _usageLimit != 0 && _usage >= _usageLimit;
}

- (bool)isActiveAtTime:(int32_t)time
{
    if (_revoked)
        return false;
    if ([self isExpiredAtTime:time])
        return false;
    return ![self isExhausted];
}

- (NSString *)displayTitle
{
    if (_title.length != 0)
        return _title;
    NSString *result = _link;
    for (NSString *prefix in @[@"https://", @"http://"])
    {
        if ([result hasPrefix:prefix])
        {
            result = [result substringFromIndex:prefix.length];
            break;
        }
    }
    return result;
}

- (BOOL)isEqual:(id)object
{
    if (![object isKindOfClass:[TGChatInviteLink class]])
        return NO;
    return [((TGChatInviteLink *)object).link isEqualToString:_link];
}

- (NSUInteger)hash
{
    return [_link hash];
}

@end
