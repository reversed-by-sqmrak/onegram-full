#import "TGInviteLinkCollectionItem.h"

#import "../OnegramRuntime/OGRemoteClock.h"
#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"
#import "TGChatInviteLink.h"
#import "TGInviteLinkCollectionItemView.h"

static NSMutableDictionary *TGInviteLinkIconCache(void)
{
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        cache = [[NSMutableDictionary alloc] init];
    });
    return cache;
}

@implementation TGInviteLinkCollectionItem

- (instancetype)initWithLink:(TGChatInviteLink *)link selected:(void (^)(TGChatInviteLink *link))selected
{
    self = [super init];
    if (self != nil)
    {
        _link = link;
        _selected = [selected copy];
        self.deselectAutomatically = true;
    }
    return self;
}

- (Class)itemViewClass
{
    return [TGInviteLinkCollectionItemView class];
}

- (CGSize)itemSizeForContainerSize:(CGSize)containerSize
{
    return CGSizeMake(containerSize.width, 58.0f);
}

- (void)bindView:(TGInviteLinkCollectionItemView *)view
{
    [super bindView:view];

    int32_t time = (int32_t)OGRemoteClockTime();
    int32_t state = [TGInviteLinkCollectionItem stateForLink:_link time:time];
    UIColor *color = [TGInviteLinkCollectionItem colorForState:state];
    UIImage *icon = [TGInviteLinkCollectionItem iconWithColor:color diameter:36.0f];
    NSString *status = [TGInviteLinkCollectionItem statusForLink:_link time:time];
    [view setIcon:icon title:[_link displayTitle] subtitle:status];
}

- (void)itemSelected:(id)actionTarget
{
    if (_selected != nil)
        _selected(_link);
}

+ (int32_t)stateForLink:(TGChatInviteLink *)link time:(int32_t)time
{
    if (link.revoked)
        return 3;
    if ([link isExpiredAtTime:time])
        return 2;
    if ([link isExhausted])
        return 2;
    if (link.expireDate != 0 && link.expireDate - time < 86400)
        return 1;
    return 0;
}

+ (UIColor *)colorForState:(int32_t)state
{
    if (state == 3)
        return [[UIColor alloc] initWithRed:0.55686277f green:0.55686277f blue:0.5764706f alpha:1.0f];
    if (state == 2)
        return [[UIColor alloc] initWithRed:1.0f green:0.23137255f blue:0.1882353f alpha:1.0f];
    if (state == 1)
        return [[UIColor alloc] initWithRed:1.0f green:0.58431375f blue:0.0f alpha:1.0f];
    return [[UIColor alloc] initWithRed:0.20392157f green:0.78039217f blue:0.3490196f alpha:1.0f];
}

+ (NSString *)statusForLink:(TGChatInviteLink *)link time:(int32_t)time
{
    NSMutableArray *components = [[NSMutableArray alloc] init];

    if (link.usage != 0)
    {
        [components addObject:[effectiveLocalization() getPluralized:@"InviteLink.PeopleJoinedShort" count:link.usage]];
    }
    else if (link.requestNeeded && link.requested != 0)
    {
        [components addObject:[effectiveLocalization() getPluralized:@"InviteLink.PeopleRequestedShort" count:link.requested]];
    }
    else
    {
        [components addObject:TGLocalized(@"InviteLink.PeopleJoinedShortNone")];
    }

    if (link.revoked)
    {
        [components addObject:TGLocalized(@"InviteLink.Revoked")];
    }
    else if ([link isExpiredAtTime:time])
    {
        [components addObject:TGLocalized(@"InviteLink.Expired")];
    }
    else if ([link isExhausted])
    {
        [components addObject:TGLocalized(@"InviteLink.UsageLimitReached")];
    }
    else
    {
        if (link.usageLimit != 0)
        {
            [components addObject:[effectiveLocalization() getPluralized:@"InviteLink.PeopleCanJoin" count:link.usageLimit - link.usage]];
        }
        if (link.expireDate != 0)
        {
            NSString *duration = [TGInviteLinkCollectionItem durationString:link.expireDate - time];
            [components addObject:[NSString stringWithFormat:TGLocalized(@"InviteLink.ExpiresIn"), duration]];
        }
    }

    return [components componentsJoinedByString:@" • "];
}

+ (NSString *)durationString:(int32_t)duration
{
    if (duration >= 3600)
    {
        if (duration > 86400)
            return [effectiveLocalization() getPluralized:@"InviteLink.Days" count:duration / 86400];
        return [effectiveLocalization() getPluralized:@"InviteLink.Hours" count:duration / 3600];
    }
    return [effectiveLocalization() getPluralized:@"InviteLink.Minutes" count:duration / 60];
}

+ (UIImage *)iconWithColor:(UIColor *)color diameter:(CGFloat)diameter
{
    NSString *key = [NSString stringWithFormat:@"%@_%d", color, (int32_t)diameter];
    UIImage *image = TGInviteLinkIconCache()[key];
    if (image != nil)
        return image;

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(diameter, diameter), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(context, color.CGColor);
    CGContextFillEllipseInRect(context, CGRectMake(0.0f, 0.0f, diameter, diameter));

    CGContextTranslateCTM(context, diameter * 0.5f, diameter * 0.5f);
    CGContextRotateCTM(context, (CGFloat)-M_PI_4);
    CGContextSetStrokeColorWithColor(context, [UIColor whiteColor].CGColor);
    CGContextSetLineWidth(context, diameter / 36.0f * 2.4f);

    CGFloat linkWidth = diameter * 8.5f;
    CGFloat linkHeight = diameter * 13.0f;
    CGFloat cornerRadius = linkWidth * 0.5f;

    UIBezierPath *firstLink = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(-linkWidth * 0.5f, -linkHeight * 0.5f - diameter * 4.6f, linkWidth, linkHeight) cornerRadius:cornerRadius];
    UIBezierPath *secondLink = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(-linkWidth * 0.5f, diameter * 4.6f - linkHeight * 0.5f, linkWidth, linkHeight) cornerRadius:cornerRadius];
    CGContextAddPath(context, firstLink.CGPath);
    CGContextStrokePath(context);
    CGContextAddPath(context, secondLink.CGPath);
    CGContextStrokePath(context);

    image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (image != nil)
        TGInviteLinkIconCache()[key] = image;
    return image;
}

@end
