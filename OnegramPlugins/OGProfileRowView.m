#import "OGProfileRowView.h"
#import <QuartzCore/QuartzCore.h>

#if OG_PLUGINS_AVAILABLE

#import "OGProfileRowItem.h"
#import "OGProfileSupport.h"
#import "OGProfileMediaController.h"
#import "../Telegraph/TGPresentation.h"
#import "../Telegraph/TGPresentationPallete.h"

@implementation OGProfileRowView

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        self.clipsToBounds = true;

        self.titleLabel = [[UILabel alloc] init];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        self.titleLabel.font = [UIFont systemFontOfSize:16.0f];
        [self addSubview:self.titleLabel];

        self.detailLabel = [[UILabel alloc] init];
        self.detailLabel.backgroundColor = [UIColor clearColor];
        self.detailLabel.font = [UIFont systemFontOfSize:13.0f];
        self.detailLabel.numberOfLines = 0;
        [self addSubview:self.detailLabel];

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped:)];
        UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(pressed:)];
        longPress.minimumPressDuration = 0.45;
        [tap requireGestureRecognizerToFail:longPress];
        [self addGestureRecognizer:tap];
        [self addGestureRecognizer:longPress];
    }
    return self;
}

static NSArray *OGProfileRowScenes(NSDictionary *rowData)
{
    id scenesValue = [rowData objectForKeyedSubscript:@"scenes"];
    if ([scenesValue isKindOfClass:[NSArray class]])
        return scenesValue;
    id sceneValue = [rowData objectForKeyedSubscript:@"scene"];
    if ([sceneValue isKindOfClass:[NSDictionary class]])
        return @[sceneValue];
    return @[];
}

- (void)renderRow:(OGProfileRowItem *)rowItem
{
    if (self.profileItem == rowItem && self.scenePlanes.count != 0)
        return;

    for (OGPluginSceneView *scene in self.scenePlanes)
    {
        [(id<OGPluginSceneViewAccess>)scene stop];
        [(UIView *)scene removeFromSuperview];
    }
    self.scenePlanes = [[NSMutableArray alloc] init];
    self.scene = nil;
    self.profileItem = rowItem;

    NSDictionary *rowData = rowItem.rowData;
    for (id value in OGProfileRowScenes(rowData))
    {
        if (![value isKindOfClass:[NSDictionary class]])
            continue;
        OGPluginSceneView *scene = OGProfileSceneViewWithDescription(value);
        if (scene == nil)
            continue;
        UIView *sceneView = (UIView *)scene;
        sceneView.userInteractionEnabled = false;
        sceneView.clipsToBounds = true;
        sceneView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:sceneView];
        [self.scenePlanes addObject:scene];
    }

    self.scene = [self.scenePlanes firstObject];
    BOOL hidden = self.scenePlanes.count == 0;
    self.titleLabel.hidden = hidden;
    self.detailLabel.hidden = hidden;
    self.titleLabel.text = rowData[@"title"];
    self.detailLabel.text = rowData[@"subtitle"];
    [self setNeedsLayout];
}

- (void)setPresentation:(TGPresentation *)presentation
{
    [super setPresentation:presentation];
    self.titleLabel.textColor = presentation.pallete.collectionMenuTextColor;
    self.detailLabel.textColor = [presentation.pallete.collectionMenuTextColor colorWithAlphaComponent:0.65f];
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGFloat width = self.bounds.size.width;
    CGFloat height = self.bounds.size.height;

    if (self.scenePlanes.count != 0)
    {
        NSArray *scenes = OGProfileRowScenes(self.profileItem.rowData);
        NSUInteger index = 0;
        for (OGPluginSceneView *scene in self.scenePlanes)
        {
            NSDictionary *sceneDescription = nil;
            if (index < scenes.count && [scenes[index] isKindOfClass:[NSDictionary class]])
                sceneDescription = scenes[index];
            CGFloat sceneHeight = height;
            id sizeValue = [sceneDescription objectForKeyedSubscript:@"size"];
            if ([sizeValue isKindOfClass:[NSArray class]] && [(NSArray *)sizeValue count] == 2)
            {
                id value = [(NSArray *)sizeValue objectAtIndexedSubscript:1];
                if ([value isKindOfClass:[NSNumber class]])
                    sceneHeight = MIN(height, (CGFloat)[value doubleValue]);
            }
            [(UIView *)scene setFrame:CGRectMake(0.0f, 0.0f, width, sceneHeight)];
            index++;
        }
    }

    self.titleLabel.frame = CGRectMake(16.0f, 5.0f, MAX(1.0f, width - 32.0f), 25.0f);
    self.detailLabel.frame = CGRectMake(16.0f, 29.0f, MAX(1.0f, width - 32.0f), MAX(18.0f, height - 32.0f));
}

- (void)sendGesture:(NSString *)gesture
{
    OGProfileRowItem *item = self.profileItem;
    if (item == nil)
        return;
    UIViewController *controller = item.controller;
    if (controller == nil)
        return;

    id identifier = [item.rowData objectForKeyedSubscript:@"id"];
    if (![identifier isKindOfClass:[NSString class]])
        return;

    id<OGProfileStateAccess> state = OGProfileStateForController(controller);
    if (state.editing && ![identifier isEqualToString:@"cpb_workshop_link"])
    {
        OGPluginUIProfileEditEvent(controller, @{
            @"target": @"blocks",
            @"id": identifier,
            @"gesture": gesture
        });
    }
    else
    {
        OGPluginUIProfileAction(controller, [@"row:" stringByAppendingString:identifier], gesture, false);
    }

    if ([gesture isEqualToString:@"tap"] && !state.editing && controller.presentedViewController == nil)
    {
        id mediaPath = [item.rowData objectForKeyedSubscript:@"media_path"];
        id mediaFormat = [item.rowData objectForKeyedSubscript:@"media_format"];
        if ([mediaPath isKindOfClass:[NSString class]] && [mediaFormat isKindOfClass:[NSString class]])
        {
            OGProfileMediaController *mediaController = [[OGProfileMediaController alloc] init];
            mediaController.mediaPath = mediaPath;
            mediaController.mediaFormat = mediaFormat;
            [controller presentViewController:mediaController animated:true completion:nil];
        }
    }
}

- (void)tapped:(UITapGestureRecognizer *)recognizer
{
    if (recognizer.state == UIGestureRecognizerStateEnded)
        [self sendGesture:@"tap"];
}

- (void)pressed:(UILongPressGestureRecognizer *)recognizer
{
    OGProfileRowItem *item = self.profileItem;
    UIViewController *controller = item.controller;
    id<OGProfileStateAccess> state = OGProfileStateForController(controller);

    if (!state.editing || item == nil)
    {
        if (recognizer.state == UIGestureRecognizerStateBegan)
            [self sendGesture:@"long_press"];
        return;
    }

    if (recognizer.state == UIGestureRecognizerStateBegan)
    {
        CGPoint location = [recognizer locationInView:self];
        self.rowDragging = true;
        self.dragStart = location;
        self.rowResizing = (location.x >= self.bounds.size.width - 32.0f && location.y >= self.bounds.size.height - 32.0f);

        self.layer.borderWidth = 1.5f;
        self.layer.borderColor = [UIColor colorWithRed:0.23f green:0.61f blue:1.0f alpha:0.9f].CGColor;
    }

    if (!self.rowDragging)
        return;

    if (recognizer.state == UIGestureRecognizerStateEnded)
    {
        CGPoint location = [recognizer locationInView:self];
        CGFloat deltaY = location.y - self.dragStart.y;
        id identifier = [item.rowData objectForKeyedSubscript:@"id"];
        if (fabs(deltaY) < 8.0f)
        {
            [self sendGesture:@"tap"];
        }
        else if (self.rowResizing)
        {
            CGFloat height = MIN(1600.0f, MAX(12.0f, (CGFloat)self.bounds.size.height + deltaY));
            OGPluginUIProfileEditEvent(controller, @{
                @"target": @"blocks",
                @"id": identifier,
                @"gesture": @"resize",
                @"height": @(height)
            });
        }
        else
        {
            id collectionView = [(id)controller collectionView];
            CGPoint target = [self convertPoint:CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds) + deltaY) toView:(UIView *)collectionView];
            NSUInteger index = 0;
            for (OGProfileRowItem *row in state.installedRows)
            {
                id rowIdentifier = [row.rowData objectForKeyedSubscript:@"id"];
                if ([rowIdentifier isEqualToString:@"cpb_workshop_link"])
                    continue;
                UIView *boundView = (UIView *)[row boundView];
                if (boundView == nil)
                    continue;
                CGPoint midPoint = [boundView convertPoint:CGPointMake(CGRectGetMidX(boundView.bounds), CGRectGetMidY(boundView.bounds)) toView:(UIView *)collectionView];
                if (midPoint.y < target.y)
                    index++;
            }
            NSUInteger count = state.installedRows.count;
            if (count > 0)
                count--;
            if (index > count)
                index = count;
            OGPluginUIProfileEditEvent(controller, @{
                @"target": @"blocks",
                @"id": identifier,
                @"gesture": @"move",
                @"to_index": @(index)
            });
        }
    }

    if (recognizer.state == UIGestureRecognizerStateEnded || recognizer.state == UIGestureRecognizerStateCancelled || recognizer.state == UIGestureRecognizerStateFailed)
    {
        self.rowDragging = false;
        self.layer.borderWidth = 0.0f;
    }
}

- (void)prepareForReuse
{
    [super prepareForReuse];

    for (OGPluginSceneView *scene in self.scenePlanes)
    {
        [(id<OGPluginSceneViewAccess>)scene stop];
        [(UIView *)scene removeFromSuperview];
    }
    [self.scenePlanes removeAllObjects];
    self.scene = nil;
    self.profileItem = nil;
}

@end

#endif
