#import "OGPluginCommentCell.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import "OGPluginCellMetrics.h"

static const char OGPluginCommentTagMarker = 0;
#define OGPluginCommentOverlayTag ((NSInteger)&OGPluginCommentTagMarker + 1)
#define OGPluginCommentLikeTag ((NSInteger)&OGPluginCommentTagMarker + 2)

static NSString *OGPluginCommentString(id object)
{
    return [object isKindOfClass:[NSString class]] ? object : @"";
}

@implementation OGPluginCommentCell

+ (CGFloat)heightForDescription:(NSDictionary *)description width:(CGFloat)width
{
    NSString *text = OGPluginCommentString(description[@"text"]);
    NSInteger depth = [description[@"depth"] integerValue];
    if (depth <= 0)
        depth = 0;
    CGFloat indent = (CGFloat)depth * 12.0f;
    if (depth > 3)
        indent = 36.0f;
    CGFloat textWidth = width - 84.0f - indent;
    if (textWidth < 90.0f)
        textWidth = 90.0f;
    CGSize textSize = [text sizeWithFont:[UIFont systemFontOfSize:15.0f] constrainedToSize:CGSizeMake(textWidth, CGFLOAT_MAX) lineBreakMode:UILineBreakModeWordWrap];
    id replyName = description[@"reply_name"];
    CGFloat replyHeight = 0.0f;
    if ([replyName isKindOfClass:[NSString class]] && [replyName length] != 0)
        replyHeight = 18.0f;
    CGFloat result = 69.0f + ceilf((float)textSize.height) + replyHeight;
    return result > 92.0f ? result : 92.0f;
}

+ (void)configureCell:(id)cell description:(NSDictionary *)description width:(CGFloat)width
{
    CFTimeInterval started = CACurrentMediaTime();
    UIView *contentView = [cell contentView];
    UIView *overlay = [contentView viewWithTag:OGPluginCommentOverlayTag];
    if (overlay == nil || overlay.superview != contentView)
    {
        overlay = [[UIView alloc] initWithFrame:contentView != nil ? contentView.bounds : CGRectZero];
        overlay.tag = OGPluginCommentOverlayTag;
        overlay.backgroundColor = [UIColor clearColor];
        overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [contentView addSubview:overlay];
    }
    for (UIView *subview in [overlay.subviews copy])
        [subview removeFromSuperview];
    NSInteger depth = [description[@"depth"] integerValue];
    if (depth <= 0)
        depth = 0;
    CGFloat indent = (CGFloat)depth * 12.0f;
    if (depth > 3)
        indent = 36.0f;
    CGFloat x = indent + 12.0f;
    CGFloat textWidth = width - x - 72.0f;
    if (textWidth < 90.0f)
        textWidth = 90.0f;
    NSString *name = OGPluginCommentString(description[@"name"]);
    NSString *text = OGPluginCommentString(description[@"text"]);
    id replyName = description[@"reply_name"];
    UIImageView *avatar = [[UIImageView alloc] initWithFrame:CGRectMake(x, 12.0f, 40.0f, 40.0f)];
    avatar.backgroundColor = [UIColor colorWithRed:0.26f green:0.55f blue:0.73f alpha:1.0f];
    avatar.layer.cornerRadius = 20.0f;
    avatar.clipsToBounds = true;
    id avatarPath = description[@"avatar_path"];
    if ([avatarPath isKindOfClass:[NSString class]] && [avatarPath length] != 0)
        avatar.image = [UIImage imageWithContentsOfFile:avatarPath];
    [overlay addSubview:avatar];
    if (avatar.image == nil)
    {
        UILabel *initial = [[UILabel alloc] initWithFrame:avatar.bounds];
        initial.backgroundColor = [UIColor clearColor];
        initial.textColor = [UIColor whiteColor];
        initial.font = [UIFont boldSystemFontOfSize:19.0f];
        initial.textAlignment = NSTextAlignmentCenter;
        if (name.length != 0)
            initial.text = [[name substringWithRange:[name rangeOfComposedCharacterSequenceAtIndex:0]] uppercaseString];
        else
            initial.text = @"?";
        [avatar addSubview:initial];
    }
    CGFloat textX = x + 52.0f;
    UILabel *nameLabel = [[UILabel alloc] initWithFrame:CGRectMake(textX, 9.0f, textWidth, 22.0f)];
    nameLabel.font = [UIFont boldSystemFontOfSize:15.0f];
    nameLabel.textColor = [UIColor colorWithRed:0.16f green:0.40f blue:0.64f alpha:1.0f];
    nameLabel.backgroundColor = [UIColor clearColor];
    nameLabel.text = name;
    [overlay addSubview:nameLabel];
    CGFloat textY = 32.0f;
    if ([replyName isKindOfClass:[NSString class]] && [replyName length] != 0)
    {
        UILabel *replyLabel = [[UILabel alloc] initWithFrame:CGRectMake(textX, 32.0f, textWidth, 17.0f)];
        replyLabel.backgroundColor = [UIColor clearColor];
        replyLabel.font = [UIFont systemFontOfSize:12.0f];
        replyLabel.textColor = [UIColor grayColor];
        replyLabel.text = [NSString stringWithFormat:@"↳ %@", replyName];
        [overlay addSubview:replyLabel];
        textY = 50.0f;
    }
    CGSize textSize = [text sizeWithFont:[UIFont systemFontOfSize:15.0f] constrainedToSize:CGSizeMake(textWidth, CGFLOAT_MAX) lineBreakMode:UILineBreakModeWordWrap];
    CGFloat textHeight = ceilf((float)textSize.height);
    UILabel *textLabel = [[UILabel alloc] initWithFrame:CGRectMake(textX, textY, textWidth, textHeight)];
    textLabel.numberOfLines = 0;
    textLabel.lineBreakMode = UILineBreakModeWordWrap;
    textLabel.font = [UIFont systemFontOfSize:15.0f];
    textLabel.backgroundColor = [UIColor clearColor];
    textLabel.text = text;
    [overlay addSubview:textLabel];
    CGFloat timestampY = textY + textHeight + 7.0f;
    CGFloat timestampWidth = textWidth - 70.0f;
    if (timestampWidth < 0.0f)
        timestampWidth = 0.0f;
    UILabel *timestampLabel = [[UILabel alloc] initWithFrame:CGRectMake(textX, timestampY, timestampWidth, 18.0f)];
    timestampLabel.font = [UIFont systemFontOfSize:12.0f];
    timestampLabel.backgroundColor = [UIColor clearColor];
    timestampLabel.textColor = [UIColor grayColor];
    id timestamp = description[@"timestamp"];
    timestampLabel.text = [timestamp isKindOfClass:[NSString class]] ? timestamp : @"";
    [overlay addSubview:timestampLabel];
    UIButton *likeButton = [UIButton buttonWithType:UIButtonTypeCustom];
    likeButton.tag = OGPluginCommentLikeTag;
    likeButton.frame = CGRectMake(textX + textWidth - 70.0f, timestampY - 6.0f, 70.0f, 32.0f);
    likeButton.titleLabel.font = [UIFont systemFontOfSize:13.0f];
    likeButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;
    bool liked = [description[@"liked"] boolValue];
    NSInteger likes = [description[@"likes"] integerValue];
    if (likes <= 0)
        likes = 0;
    NSString *symbol = liked ? @"♥" : @"♡";
    [likeButton setTitle:[NSString stringWithFormat:@"%@ %ld", symbol, (long)likes] forState:UIControlStateNormal];
    [likeButton setTitleColor:liked ? [UIColor colorWithRed:0.8f green:0.3f blue:0.36f alpha:1.0f] : [UIColor grayColor] forState:UIControlStateNormal];
    likeButton.enabled = [description[@"likeable"] boolValue];
    [overlay addSubview:likeButton];
    [cell setSelectionStyle:UITableViewCellSelectionStyleNone];
    OGPluginCellMetricsRecord(2, (CACurrentMediaTime() - started) * 1000.0);
}

@end

#endif
