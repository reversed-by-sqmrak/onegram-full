#import "OGPluginProfile.h"

#if OG_PLUGINS_AVAILABLE

#import <QuartzCore/QuartzCore.h>

#import "../submodules/LegacyComponents/LegacyComponents/TGHacks.h"
#import "../Telegraph/TGCollectionMenuController.h"
#import "../Telegraph/TGCollectionMenuSectionList.h"
#import "../Telegraph/TGProfileActionsCollectionItem.h"
#import "OGPluginProfileState.h"
#import "OGProfileActionTarget.h"
#import "OGProfileRowItem.h"
#import "OGProfileSupport.h"
#import "OGPluginUI.h"

static NSHashTable *OGPluginProfileControllers = nil;

static id OGPluginProfileValue(id object, NSString *key)
{
    if (object == nil || key == nil)
        return nil;
    SEL selector = NSSelectorFromString(key);
    if ([object respondsToSelector:selector])
        return ((id (*)(id, SEL))objc_msgSend)(object, selector);
    @try
    {
        return [object valueForKey:key];
    }
    @catch (NSException *exception)
    {
        return nil;
    }
}

static UIColor *OGPluginProfileColor(NSString *value, UIColor *fallback)
{
    if (![value isKindOfClass:[NSString class]] || value.length != 7 || ![value hasPrefix:@"#"])
        return fallback;
    unsigned int color = 0;
    if (![[NSScanner scannerWithString:[value substringFromIndex:1]] scanHexInt:&color])
        return fallback;
    return [UIColor colorWithRed:(CGFloat)((color >> 16) & 0xFF) / 255.0f green:(CGFloat)((color >> 8) & 0xFF) / 255.0f blue:(CGFloat)(color & 0xFF) / 255.0f alpha:1.0f];
}

static OGPluginProfileState *OGPluginProfileStateForController(UIViewController *controller, bool create)
{
    OGPluginProfileState *state = objc_getAssociatedObject(controller, &OGProfileStateAssociationKey);
    if (state != nil || !create)
        return state;
    state = [[OGPluginProfileState alloc] init];
    state.generation = 1;
    state.surfaces = [[NSMutableArray alloc] init];
    state.surfaceColors = [[NSMutableArray alloc] init];
    state.surfaceClips = [[NSMutableArray alloc] init];
    state.maskedSurfaces = TGWeakObjectHashTable();
    state.glassViews = [[NSMutableArray alloc] init];
    state.hiddenViews = [[NSMutableArray alloc] init];
    state.fieldLabels = [[NSMutableArray alloc] init];
    state.fieldOriginalTexts = [[NSMutableArray alloc] init];
    state.fieldOverlays = [[NSMutableArray alloc] init];
    state.installedRows = [[NSMutableArray alloc] init];
    state.removedNativeRows = [[NSMutableArray alloc] init];
    state.removedNativeSections = [[NSMutableArray alloc] init];
    state.cardViews = [[NSMutableDictionary alloc] init];
    state.headerParts = [[NSMutableDictionary alloc] init];
    state.headerFrames = [[NSMutableDictionary alloc] init];
    state.headerMoved = [[NSMutableSet alloc] init];
    state.headerTransforms = [[NSMutableDictionary alloc] init];
    objc_setAssociatedObject(controller, &OGProfileStateAssociationKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (OGPluginProfileControllers == nil)
        OGPluginProfileControllers = TGWeakObjectHashTable();
    [OGPluginProfileControllers addObject:controller];
    return state;
}

static UIView *OGPluginProfileAvatarView(UIViewController *controller)
{
    id item = OGPluginProfileValue(controller, @"userInfoItem");
    id avatar = [item respondsToSelector:@selector(avatarView)] ? [item performSelector:@selector(avatarView)] : nil;
    return [avatar isKindOfClass:[UIView class]] ? avatar : nil;
}

static UIView *OGPluginProfileBoundView(UIViewController *controller)
{
    id item = OGPluginProfileValue(controller, @"userInfoItem");
    return [item respondsToSelector:@selector(boundView)] ? [item performSelector:@selector(boundView)] : nil;
}

static void OGPluginProfileSetLabelText(OGPluginProfileState *state, id label, id value)
{
    if (label == nil || ![value isKindOfClass:[NSString class]])
        return;
    if (state.fieldLabels == nil)
        state.fieldLabels = [[NSMutableArray alloc] init];
    if (state.fieldOriginalTexts == nil)
        state.fieldOriginalTexts = [[NSMutableArray alloc] init];
    id original = OGPluginProfileValue(label, @"text");
    [state.fieldLabels addObject:label];
    [state.fieldOriginalTexts addObject:[original isKindOfClass:[NSString class]] ? original : @""];
    if ([label respondsToSelector:@selector(setText:)])
        [label setValue:value forKey:@"text"];
}

static void OGPluginProfileRestoreFields(OGPluginProfileState *state)
{
    if (state == nil)
        return;
    NSUInteger count = MIN(state.fieldLabels.count, state.fieldOriginalTexts.count);
    for (NSUInteger index = 0; index < count; index++)
    {
        id label = state.fieldLabels[index];
        id text = state.fieldOriginalTexts[index];
        if ([label respondsToSelector:@selector(setText:)])
            [label setValue:text forKey:@"text"];
    }
    [state.fieldLabels removeAllObjects];
    [state.fieldOriginalTexts removeAllObjects];
    for (UIView *view in state.fieldOverlays)
        [view removeFromSuperview];
    [state.fieldOverlays removeAllObjects];
    if (state.actionsItem != nil && [state.actionsItem respondsToSelector:@selector(setExtraActions:)])
        [state.actionsItem setExtraActions:nil];
    state.actionsItem = nil;
}

static TGCollectionMenuSectionList *OGPluginProfileMenuSections(UIViewController *controller)
{
    if (![controller isKindOfClass:[TGCollectionMenuController class]])
        return nil;
    return ((TGCollectionMenuController *)controller).menuSections;
}

static TGCollectionMenuSection *OGPluginProfileNamedSection(UIViewController *controller, NSString *name)
{
    return OGPluginProfileValue(controller, name);
}

static NSArray *OGPluginProfileKeywordsForAnchor(NSString *anchor)
{
    if ([anchor isEqualToString:@"bio"])
        return @[@"bio", @"about"];
    if ([anchor isEqualToString:@"workshop"] || [anchor isEqualToString:@"cpb_workshop_link"])
        return @[@"workshop", @"link"];
    if ([anchor isEqualToString:@"birthday"])
        return @[@"birthday"];
    if ([anchor isEqualToString:@"channel"])
        return @[@"channel"];
    if ([anchor isEqualToString:@"business_hours"] || [anchor isEqualToString:@"business_location"])
        return @[@"business"];
    if ([anchor isEqualToString:@"location"])
        return @[@"location"];
    if ([anchor isEqualToString:@"id_dc"])
        return @[@"id", @"dc"];
    if ([anchor isEqualToString:@"note"])
        return @[@"note"];
    if ([anchor isEqualToString:@"now_playing"])
        return @[@"music", @"playing"];
    return nil;
}

static NSArray *OGPluginProfileAllSections(UIViewController *controller)
{
    TGCollectionMenuSectionList *list = OGPluginProfileMenuSections(controller);
    return list != nil ? list.sections : @[];
}

static bool OGPluginProfileFindAnchor(UIViewController *controller, NSString *anchor, NSInteger *outSection, NSInteger *outItem, bool *outHasItem)
{
    NSArray *sections = OGPluginProfileAllSections(controller);
    if (sections.count == 0)
        return false;
    NSString *sectionName = nil;
    if ([anchor isEqualToString:@"shared_media"] || [anchor isEqualToString:@"sharedMedia"])
        sectionName = @"sharedMediaSection";
    else if ([anchor isEqualToString:@"phone"] || [anchor isEqualToString:@"phones"])
        sectionName = @"phonesSection";
    else if ([anchor isEqualToString:@"username"])
        sectionName = @"usernameSection";
    else if ([anchor isEqualToString:@"actions"])
        sectionName = @"actionsSection";
    if (sectionName != nil)
    {
        TGCollectionMenuSection *section = OGPluginProfileNamedSection(controller, sectionName);
        NSUInteger index = section != nil ? [sections indexOfObjectIdenticalTo:section] : NSNotFound;
        if (index != NSNotFound)
        {
            *outSection = (NSInteger)index;
            *outItem = 0;
            *outHasItem = false;
            return true;
        }
    }
    if ([anchor isEqualToString:@"header"])
    {
        *outSection = 0;
        *outItem = 0;
        *outHasItem = false;
        return true;
    }
    if ([anchor isEqualToString:@"end"])
    {
        *outSection = (NSInteger)sections.count - 1;
        *outItem = 0;
        *outHasItem = false;
        return true;
    }
    NSString *customIdentifier = [anchor hasPrefix:@"custom:"] ? [anchor substringFromIndex:7] : nil;
    NSArray *keywords = OGPluginProfileKeywordsForAnchor(anchor);
    for (NSUInteger sectionIndex = 0; sectionIndex < sections.count; sectionIndex++)
    {
        TGCollectionMenuSection *section = sections[sectionIndex];
        for (NSUInteger itemIndex = 0; itemIndex < section.items.count; itemIndex++)
        {
            id item = section.items[itemIndex];
            NSString *className = NSStringFromClass([item class]);
            if (customIdentifier != nil)
            {
                if ([item isKindOfClass:[OGProfileRowItem class]] && [((OGProfileRowItem *)item).rowData[@"id"] isEqualToString:customIdentifier])
                {
                    *outSection = (NSInteger)sectionIndex;
                    *outItem = (NSInteger)itemIndex;
                    *outHasItem = true;
                    return true;
                }
            }
            for (NSString *keyword in keywords)
            {
                if ([className rangeOfString:keyword options:NSCaseInsensitiveSearch].location != NSNotFound)
                {
                    *outSection = (NSInteger)sectionIndex;
                    *outItem = (NSInteger)itemIndex;
                    *outHasItem = true;
                    return true;
                }
            }
        }
    }
    NSUInteger fallback = NSNotFound;
    TGCollectionMenuSection *username = OGPluginProfileNamedSection(controller, @"usernameSection");
    if (username != nil)
        fallback = [sections indexOfObjectIdenticalTo:username];
    if (fallback == NSNotFound)
        fallback = sections.count - 1;
    *outSection = (NSInteger)fallback;
    *outItem = 0;
    *outHasItem = false;
    return true;
}

static NSArray *OGPluginProfileSortedRows(NSArray *rows, NSArray *order)
{
    if (![rows isKindOfClass:[NSArray class]] || order.count == 0)
        return [rows isKindOfClass:[NSArray class]] ? rows : @[];
    NSMutableDictionary *indices = [[NSMutableDictionary alloc] init];
    for (NSUInteger index = 0; index < order.count; index++)
    {
        id identifier = order[index];
        if ([identifier isKindOfClass:[NSString class]] && indices[identifier] == nil)
            indices[identifier] = @(index);
    }
    return [rows sortedArrayUsingComparator:^NSComparisonResult(id left, id right)
    {
        id leftId = [left isKindOfClass:[NSDictionary class]] ? left[@"id"] : nil;
        id rightId = [right isKindOfClass:[NSDictionary class]] ? right[@"id"] : nil;
        NSNumber *leftIndex = [leftId isKindOfClass:[NSString class]] ? indices[leftId] : nil;
        NSNumber *rightIndex = [rightId isKindOfClass:[NSString class]] ? indices[rightId] : nil;
        if (leftIndex == nil && rightIndex == nil)
            return NSOrderedSame;
        if (leftIndex == nil)
            return NSOrderedDescending;
        if (rightIndex == nil)
            return NSOrderedAscending;
        return [leftIndex compare:rightIndex];
    }];
}

static void OGPluginProfileRemoveInstalledRows(UIViewController *controller, OGPluginProfileState *state)
{
    TGCollectionMenuSectionList *list = OGPluginProfileMenuSections(controller);
    if (list == nil || state.installedRows.count == 0)
        return;
    NSSet *installed = [NSSet setWithArray:state.installedRows];
    NSArray *sections = list.sections;
    for (NSInteger sectionIndex = (NSInteger)sections.count - 1; sectionIndex >= 0; sectionIndex--)
    {
        TGCollectionMenuSection *section = sections[(NSUInteger)sectionIndex];
        for (NSInteger itemIndex = (NSInteger)section.items.count - 1; itemIndex >= 0; itemIndex--)
        {
            if ([installed containsObject:section.items[(NSUInteger)itemIndex]])
                [list deleteItemFromSection:(NSUInteger)sectionIndex atIndex:(NSUInteger)itemIndex];
        }
    }
    [state.installedRows removeAllObjects];
}

static void OGPluginProfileRestoreRemovedRows(UIViewController *controller, OGPluginProfileState *state)
{
    TGCollectionMenuSectionList *list = OGPluginProfileMenuSections(controller);
    if (list == nil)
        return;
    for (NSDictionary *entry in [state.removedNativeSections reverseObjectEnumerator])
    {
        TGCollectionMenuSection *section = entry[@"section"];
        NSUInteger index = [entry[@"index"] unsignedIntegerValue];
        if (section != nil && ![list.sections containsObject:section])
            [list insertSection:section atIndex:MIN(index, list.sections.count)];
    }
    [state.removedNativeSections removeAllObjects];
    for (NSDictionary *entry in [state.removedNativeRows reverseObjectEnumerator])
    {
        TGCollectionMenuSection *section = entry[@"section"];
        TGCollectionItem *item = entry[@"item"];
        NSUInteger sectionIndex = [list.sections indexOfObjectIdenticalTo:section];
        if (sectionIndex == NSNotFound || item == nil)
            continue;
        NSUInteger index = [entry[@"index"] unsignedIntegerValue];
        [list insertItem:item toSection:sectionIndex atIndex:MIN(index, section.items.count)];
    }
    [state.removedNativeRows removeAllObjects];
}

static void OGPluginProfileHideSections(UIViewController *controller, OGPluginProfileState *state)
{
    TGCollectionMenuSectionList *list = OGPluginProfileMenuSections(controller);
    if (list == nil || state.hiddenSections.count == 0)
        return;
    for (NSString *anchor in state.hiddenSections)
    {
        if (![anchor isKindOfClass:[NSString class]] || [anchor isEqualToString:@"header"] || [anchor isEqualToString:@"end"])
            continue;
        NSInteger sectionIndex = 0;
        NSInteger itemIndex = 0;
        bool hasItem = false;
        if (!OGPluginProfileFindAnchor(controller, anchor, &sectionIndex, &itemIndex, &hasItem))
            continue;
        if (sectionIndex < 0 || (NSUInteger)sectionIndex >= list.sections.count)
            continue;
        TGCollectionMenuSection *section = list.sections[(NSUInteger)sectionIndex];
        if (hasItem)
        {
            if (itemIndex < 0 || (NSUInteger)itemIndex >= section.items.count)
                continue;
            id item = section.items[(NSUInteger)itemIndex];
            [state.removedNativeRows addObject:@{@"section": section, @"index": @(itemIndex), @"item": item}];
            [list deleteItemFromSection:(NSUInteger)sectionIndex atIndex:(NSUInteger)itemIndex];
        }
        else if (anchor != nil)
        {
            [state.removedNativeSections addObject:@{@"section": section, @"index": @(sectionIndex)}];
            [list deleteSection:(NSUInteger)sectionIndex];
        }
    }
}

static void OGPluginProfileInstallRows(UIViewController *controller, OGPluginProfileState *state)
{
    TGCollectionMenuSectionList *list = OGPluginProfileMenuSections(controller);
    if (list == nil)
        return;
    NSArray *rows = OGPluginProfileSortedRows(state.profileRows, state.profileOrder);
    NSMutableDictionary *insertionOffsets = [[NSMutableDictionary alloc] init];
    for (NSDictionary *row in rows)
    {
        if (![row isKindOfClass:[NSDictionary class]])
            continue;
        NSString *anchor = [row[@"anchor"] isKindOfClass:[NSString class]] ? row[@"anchor"] : @"username";
        NSString *placement = [row[@"placement"] isKindOfClass:[NSString class]] ? row[@"placement"] : @"after";
        NSInteger sectionIndex = 0;
        NSInteger itemIndex = 0;
        bool hasItem = false;
        if (!OGPluginProfileFindAnchor(controller, anchor, &sectionIndex, &itemIndex, &hasItem))
            continue;
        if (sectionIndex < 0 || (NSUInteger)sectionIndex >= list.sections.count)
            continue;
        TGCollectionMenuSection *section = list.sections[(NSUInteger)sectionIndex];
        NSUInteger base = hasItem ? (NSUInteger)itemIndex : (placement ? 0 : 0);
        if (hasItem && [placement isEqualToString:@"after"])
            base++;
        else if (!hasItem && [placement isEqualToString:@"after"])
            base = section.items.count;
        NSString *offsetKey = [NSString stringWithFormat:@"%ld:%ld:%@", (long)sectionIndex, (long)itemIndex, placement];
        NSUInteger offset = [insertionOffsets[offsetKey] unsignedIntegerValue];
        NSUInteger insertAt = MIN(base + offset, section.items.count);
        insertionOffsets[offsetKey] = @(offset + 1);
        OGProfileRowItem *item = [[OGProfileRowItem alloc] init];
        item.controller = controller;
        item.rowData = row;
        item.presentation = [controller isKindOfClass:[TGCollectionMenuController class]] ? ((TGCollectionMenuController *)controller).presentation : nil;
        [list insertItem:item toSection:(NSUInteger)sectionIndex atIndex:insertAt];
        [state.installedRows addObject:item];
    }
}

static void OGPluginProfileUpdateRows(UIViewController *controller, OGPluginProfileState *state)
{
    if (controller == nil || state == nil)
        return;
    TGCollectionMenuController *menu = [controller isKindOfClass:[TGCollectionMenuController class]] ? (TGCollectionMenuController *)controller : nil;
    TGCollectionMenuSectionList *list = menu.menuSections;
    if (list == nil)
        return;
    [list beginRecordingChanges];
    OGPluginProfileRestoreRemovedRows(controller, state);
    OGPluginProfileRemoveInstalledRows(controller, state);
    OGPluginProfileHideSections(controller, state);
    OGPluginProfileInstallRows(controller, state);
    [list commitRecordedChanges:menu.collectionView];
    [menu updateItemPositions];
    [menu.collectionView reloadData];
}

static void OGPluginProfileApplyAvatarAppearance(UIViewController *controller, OGPluginProfileState *state, NSDictionary *avatarStyle)
{
    UIView *avatar = OGPluginProfileAvatarView(controller);
    if (avatar == nil || ![avatarStyle isKindOfClass:[NSDictionary class]])
        return;
    state.avatar = avatar;
    NSString *shape = [avatarStyle[@"shape"] isKindOfClass:[NSString class]] ? avatarStyle[@"shape"] : @"circle";
    CGFloat width = avatar.bounds.size.width;
    CGFloat height = avatar.bounds.size.height;
    CGFloat cornerRadius = 0.0f;
    if ([shape isEqualToString:@"circle"])
        cornerRadius = MIN(width, height) * 0.5f;
    else if ([shape isEqualToString:@"rounded"] || [shape isEqualToString:@"custom"])
        cornerRadius = [avatarStyle[@"radius"] isKindOfClass:[NSNumber class]] ? [avatarStyle[@"radius"] floatValue] : 14.0f;
    avatar.layer.cornerRadius = cornerRadius;
    avatar.layer.masksToBounds = cornerRadius > 0.0f;
    if ([avatarStyle[@"opacity"] isKindOfClass:[NSNumber class]])
        avatar.alpha = [avatarStyle[@"opacity"] floatValue];
    if ([avatarStyle[@"fade"] boolValue])
    {
        CAGradientLayer *mask = [CAGradientLayer layer];
        mask.frame = avatar.bounds;
        mask.colors = @[(id)[UIColor colorWithWhite:1.0f alpha:1.0f].CGColor, (id)[UIColor colorWithWhite:1.0f alpha:0.0f].CGColor];
        mask.startPoint = CGPointMake(0.5f, 0.0f);
        mask.endPoint = CGPointMake(0.5f, 1.0f);
        avatar.layer.mask = mask;
        state.avatarMask = mask;
    }
}

static UIView *OGPluginProfileSurfaceView(UIView *container, NSDictionary *surface, UIColor *fallbackColor)
{
    if (container == nil || ![surface isKindOfClass:[NSDictionary class]])
        return nil;
    NSString *mode = [surface[@"mode"] isKindOfClass:[NSString class]] ? surface[@"mode"] : @"none";
    if ([mode isEqualToString:@"none"])
        return nil;
    UIView *view = [[UIView alloc] initWithFrame:container.bounds];
    view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    view.userInteractionEnabled = false;
    if ([mode isEqualToString:@"image"])
    {
        UIImageView *imageView = [[UIImageView alloc] initWithFrame:view.bounds];
        imageView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        imageView.contentMode = UIViewContentModeScaleAspectFill;
        imageView.clipsToBounds = true;
        NSString *path = [surface[@"image"] isKindOfClass:[NSString class]] ? surface[@"image"] : nil;
        imageView.image = path != nil ? [UIImage imageWithContentsOfFile:path] : nil;
        [view addSubview:imageView];
    }
    else if ([mode isEqualToString:@"gradient"])
    {
        CAGradientLayer *layer = [CAGradientLayer layer];
        layer.frame = view.bounds;
        NSArray *colorValues = [surface[@"gradient_colors"] isKindOfClass:[NSArray class]] ? surface[@"gradient_colors"] : nil;
        NSMutableArray *colors = [[NSMutableArray alloc] init];
        for (id value in colorValues)
        {
            UIColor *color = OGPluginProfileColor([value isKindOfClass:[NSString class]] ? value : nil, nil);
            if (color != nil)
                [colors addObject:(id)color.CGColor];
        }
        if (colors.count == 0)
            [colors addObject:(id)(fallbackColor ?: [UIColor darkGrayColor]).CGColor];
        layer.colors = colors;
        layer.startPoint = CGPointMake(0.0f, 0.0f);
        layer.endPoint = CGPointMake(1.0f, 1.0f);
        [view.layer addSublayer:layer];
    }
    else
    {
        view.backgroundColor = OGPluginProfileColor([surface[@"color"] isKindOfClass:[NSString class]] ? surface[@"color"] : nil, fallbackColor);
    }
    if ([surface[@"opacity"] isKindOfClass:[NSNumber class]])
        view.alpha = [surface[@"opacity"] floatValue];
    return view;
}

static TGProfileActionsCollectionItem *OGPluginProfileActionsItem(UIViewController *controller)
{
    for (TGCollectionMenuSection *section in OGPluginProfileAllSections(controller))
    {
        for (id item in section.items)
        {
            if ([item isKindOfClass:[TGProfileActionsCollectionItem class]])
                return item;
        }
    }
    return nil;
}

@implementation OGPluginProfile

+ (BOOL)isSectionHidden:(NSString *)section forController:(UIViewController *)controller
{
    OGPluginProfileState *state = OGPluginProfileStateForController(controller, false);
    return state != nil && [state.hiddenSections containsObject:section] ? YES : NO;
}

+ (void)prepareRowsForController:(UIViewController *)controller
{
    if (![NSThread isMainThread])
        return;
    OGPluginProfileState *state = OGPluginProfileStateForController(controller, false);
    if (state == nil || state.profileRows == nil)
        return;
    state.rowUpdateCount++;
    OGPluginProfileUpdateRows(controller, state);
}

+ (void)applyRows:(NSArray *)rows order:(NSArray *)order hiddenSections:(NSArray *)hiddenSections toController:(UIViewController *)controller
{
    if (![NSThread isMainThread] || ![controller isKindOfClass:[TGCollectionMenuController class]])
        return;
    OGPluginProfileState *state = OGPluginProfileStateForController(controller, true);
    state.profileRows = [rows isKindOfClass:[NSArray class]] ? [rows copy] : @[];
    state.profileOrder = [order isKindOfClass:[NSArray class]] ? [order copy] : @[];
    NSArray *hidden = [hiddenSections isKindOfClass:[NSArray class]] ? hiddenSections : @[];
    state.hiddenSections = [NSSet setWithArray:hidden];
    OGPluginProfileUpdateRows(controller, state);
}

+ (void)refreshRowsForController:(UIViewController *)controller
{
    if (![NSThread isMainThread])
        return;
    OGPluginProfileState *state = OGPluginProfileStateForController(controller, false);
    if (state != nil && state.profileRows != nil)
        OGPluginProfileUpdateRows(controller, state);
}

+ (void)resetController:(UIViewController *)controller
{
    if (![NSThread isMainThread] || controller == nil)
        return;
    OGPluginProfileState *state = OGPluginProfileStateForController(controller, false);
    if (state != nil)
    {
        OGPluginProfileRestoreFields(state);
        TGCollectionMenuSectionList *list = OGPluginProfileMenuSections(controller);
        if (list != nil)
        {
            [list beginRecordingChanges];
            OGPluginProfileRestoreRemovedRows(controller, state);
            OGPluginProfileRemoveInstalledRows(controller, state);
            [list commitRecordedChanges:[controller isKindOfClass:[TGCollectionMenuController class]] ? ((TGCollectionMenuController *)controller).collectionView : nil];
        }
        [self resetDecorationForController:controller];
        for (UIView *view in state.hiddenViews)
            view.hidden = false;
        [state.hiddenViews removeAllObjects];
        NSArray *views = @[state.background ?: (id)[NSNull null], state.banner ?: (id)[NSNull null], state.headerSectionBlur ?: (id)[NSNull null], state.header ?: (id)[NSNull null], state.editBar ?: (id)[NSNull null], state.editTopBar ?: (id)[NSNull null], state.cardContainer ?: (id)[NSNull null], state.headerThoughtView ?: (id)[NSNull null], state.emoji ?: (id)[NSNull null]];
        for (id view in views)
        {
            if (view != [NSNull null])
                [view removeFromSuperview];
        }
        if (state.avatarFrameView != nil)
            [state.avatarFrameView removeFromSuperview];
        if (state.headerNameGradient != nil)
            [state.headerNameGradient removeFromSuperlayer];
        if (state.headerNameGlow != nil)
            [state.headerNameGlow removeFromSuperlayer];
        if (state.actionsItem != nil && [state.actionsItem respondsToSelector:@selector(setExtraActions:)])
            [state.actionsItem setExtraActions:nil];
        state.background = nil;
        state.banner = nil;
        state.headerSectionBlur = nil;
        state.header = nil;
        state.editBar = nil;
        state.editTopBar = nil;
        state.cardContainer = nil;
        state.headerThoughtView = nil;
        state.headerNameGlow = nil;
        state.headerNameGradient = nil;
        if (state.avatarMask != nil && state.avatar != nil)
            state.avatar.layer.mask = nil;
        state.avatarFrameView = nil;
        state.avatarMask = nil;
        state.actionsItem = nil;
        state.emoji = nil;
        state.decorationFrame = nil;
        state.decorationEmoji = nil;
        state.decorationName = nil;
        state.decorationNameGradient = nil;
        state.originalNameColor = nil;
        objc_setAssociatedObject(controller, &OGProfileStateAssociationKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [OGPluginProfileControllers removeObject:controller];
    }
}

+ (void)resetDecorationForController:(UIViewController *)controller
{
    if (![NSThread isMainThread])
        return;
    OGPluginProfileState *state = OGPluginProfileStateForController(controller, false);
    if (state == nil)
        return;
    if (state.decorationFrame != nil)
        [state.decorationFrame removeFromSuperview];
    if (state.decorationEmoji != nil)
        [state.decorationEmoji removeFromSuperview];
    if (state.decorationNameGradient != nil)
    {
        [state.decorationNameGradient removeFromSuperlayer];
        if (state.decorationName != nil)
            state.decorationName.layer.mask = nil;
    }
    if (state.decorationName != nil && state.originalNameColor != nil)
        state.decorationName.textColor = state.originalNameColor;
    state.decorationFrame = nil;
    state.decorationEmoji = nil;
    state.decorationName = nil;
    state.decorationNameGradient = nil;
    state.originalNameColor = nil;
}

+ (void)applyAvatarFrameView:(UIView *)frameView nameEmojiView:(UIView *)emojiView nameColor:(UIColor *)nameColor gradient:(NSArray *)gradient toController:(UIViewController *)controller
{
    if (![NSThread isMainThread] || controller == nil)
        return;
    UIView *avatar = OGPluginProfileAvatarView(controller);
    if (avatar == nil || avatar.superview == nil)
        return;
    OGPluginProfileState *state = OGPluginProfileStateForController(controller, true);
    [self resetDecorationForController:controller];
    state.decorationFrame = frameView;
    state.decorationEmoji = emojiView;
    state.decorationName = nil;
    if (frameView != nil)
    {
        CGRect frame = CGRectInset(avatar.frame, -5.0f, -5.0f);
        frameView.frame = frame;
        frameView.userInteractionEnabled = false;
        [avatar.superview addSubview:frameView];
    }
    UIView *boundView = OGPluginProfileBoundView(controller);
    UILabel *nameLabel = OGPluginProfileValue(boundView, @"nameLabel");
    if (![nameLabel isKindOfClass:[UILabel class]])
    {
        nameLabel = OGPluginProfileValue(avatar.superview, @"nameLabel");
    }
    if ([nameLabel isKindOfClass:[UILabel class]])
    {
        if (nameColor != nil || gradient.count >= 2)
        {
            state.decorationName = nameLabel;
            state.originalNameColor = nameLabel.textColor;
            if (gradient.count >= 2)
            {
                NSMutableArray *colors = [[NSMutableArray alloc] initWithCapacity:gradient.count];
                for (UIColor *color in gradient)
                {
                    if ([color isKindOfClass:[UIColor class]])
                        [colors addObject:(id)color.CGColor];
                }
                if (colors.count >= 2)
                {
                    CAGradientLayer *layer = [CAGradientLayer layer];
                    layer.frame = nameLabel.frame;
                    layer.colors = colors;
                    layer.startPoint = CGPointMake(0.0f, 0.5f);
                    layer.endPoint = CGPointMake(1.0f, 0.5f);
                    CATextLayer *mask = [CATextLayer layer];
                    mask.frame = nameLabel.bounds;
                    mask.string = nameLabel.text;
                    mask.font = (__bridge CFTypeRef)nameLabel.font.fontName;
                    mask.fontSize = nameLabel.font.pointSize;
                    mask.contentsScale = [UIScreen mainScreen].scale;
                    mask.alignmentMode = kCAAlignmentLeft;
                    mask.foregroundColor = [UIColor blackColor].CGColor;
                    layer.mask = mask;
                    [nameLabel.superview.layer addSublayer:layer];
                    state.decorationNameGradient = layer;
                    nameLabel.textColor = [UIColor clearColor];
                }
            }
            else
            {
                nameLabel.textColor = nameColor;
            }
        }
        if (emojiView != nil)
        {
            state.decorationEmoji = emojiView;
            emojiView.userInteractionEnabled = false;
            emojiView.frame = CGRectMake(CGRectGetMaxX(nameLabel.frame) + 3.0f, CGRectGetMidY(nameLabel.frame) - 11.0f, 24.0f, 24.0f);
            [nameLabel.superview addSubview:emojiView];
        }
    }
}

+ (void)applyStyle:(NSDictionary *)style toController:(UIViewController *)controller
{
    if (![NSThread isMainThread] || controller == nil || ![style isKindOfClass:[NSDictionary class]])
        return;
    [self resetController:controller];
    OGPluginProfileState *state = OGPluginProfileStateForController(controller, true);
    state.style = [style copy];
    state.generation = 1;
    state.editing = [style[@"inplace_editing"] boolValue];
    if ([style[@"card_actions"] isKindOfClass:[NSArray class]])
        state.hitBlocks = style[@"card_actions"];
    NSDictionary *backgroundStyle = [style[@"background"] isKindOfClass:[NSDictionary class]] ? style[@"background"] : nil;
    NSDictionary *bannerStyle = [style[@"banner"] isKindOfClass:[NSDictionary class]] ? style[@"banner"] : nil;
    UIView *background = OGPluginProfileSurfaceView(controller.view, backgroundStyle, controller.view.backgroundColor);
    if (background != nil)
    {
        [controller.view insertSubview:background atIndex:0];
        state.background = background;
    }
    UIView *banner = OGPluginProfileSurfaceView(controller.view, bannerStyle, background != nil ? background.backgroundColor : nil);
    if (banner != nil)
    {
        NSUInteger index = controller.view.subviews.count > 1 ? 1 : controller.view.subviews.count;
        [controller.view insertSubview:banner atIndex:index];
        state.banner = banner;
    }
    NSDictionary *avatarStyle = [style[@"avatar"] isKindOfClass:[NSDictionary class]] ? style[@"avatar"] : nil;
    OGPluginProfileApplyAvatarAppearance(controller, state, avatarStyle);
    NSDictionary *blocksStyle = [style[@"blocks"] isKindOfClass:[NSDictionary class]] ? style[@"blocks"] : nil;
    if ([blocksStyle[@"enabled"] boolValue])
    {
        UIView *blocks = [[UIView alloc] initWithFrame:controller.view.bounds];
        blocks.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        blocks.userInteractionEnabled = false;
        blocks.backgroundColor = OGPluginProfileColor([blocksStyle[@"color"] isKindOfClass:[NSString class]] ? blocksStyle[@"color"] : nil, [UIColor colorWithWhite:0.12f alpha:1.0f]);
        if ([blocksStyle[@"opacity"] isKindOfClass:[NSNumber class]])
            blocks.alpha = [blocksStyle[@"opacity"] floatValue];
        NSUInteger index = controller.view.subviews.count > 1 ? 1 : controller.view.subviews.count;
        [controller.view insertSubview:blocks atIndex:index];
        state.headerSectionBlur = blocks;
    }
    NSDictionary *emojiStyle = [style[@"emoji_status"] isKindOfClass:[NSDictionary class]] ? style[@"emoji_status"] : nil;
    if ([emojiStyle[@"enabled"] boolValue] && [emojiStyle[@"text"] isKindOfClass:[NSString class]] && [emojiStyle[@"text"] length] != 0)
    {
        UILabel *emoji = [[UILabel alloc] initWithFrame:CGRectMake(16.0f, 16.0f, 128.0f, 28.0f)];
        emoji.backgroundColor = [UIColor clearColor];
        emoji.textColor = [UIColor whiteColor];
        emoji.font = [UIFont systemFontOfSize:20.0f];
        emoji.text = emojiStyle[@"text"];
        emoji.userInteractionEnabled = false;
        [controller.view addSubview:emoji];
        state.emoji = emoji;
    }
    if ([style[@"actions_style"] isKindOfClass:[NSDictionary class]])
    {
        TGProfileActionsCollectionItem *actionsItem = OGPluginProfileActionsItem(controller);
        if ([actionsItem respondsToSelector:@selector(setButtonStyle:)])
            actionsItem.buttonStyle = style[@"actions_style"];
    }
}

+ (UIView *)cardViewForPeer:(int64_t)peerId
{
    if (![NSThread isMainThread] || peerId == 0 || OGPluginProfileControllers == nil)
        return nil;
    for (UIViewController *controller in [OGPluginProfileControllers allObjects])
    {
        if (![controller conformsToProtocol:@protocol(OGPluginUIProfileHost)])
            continue;
        if ([(UIViewController<OGPluginUIProfileHost> *)controller pluginUIProfilePeerId] != peerId)
            continue;
        OGPluginProfileState *state = OGPluginProfileStateForController(controller, false);
        UIView *container = state.cardContainer;
        if (container.window != nil && !container.hidden && state.cardViews.count != 0)
            return container;
        for (OGProfileRowItem *item in state.installedRows)
        {
            UIView *view = item.boundView;
            if (view.window != nil && OGPluginProfileValue(view, @"scene") != nil)
                return view;
        }
    }
    return nil;
}

+ (void)applyFields:(NSDictionary *)fields buttons:(NSArray *)buttons toController:(UIViewController *)controller
{
    if (![NSThread isMainThread] || controller == nil || (![fields isKindOfClass:[NSDictionary class]] && ![buttons isKindOfClass:[NSArray class]]))
        return;
    UIView *avatar = OGPluginProfileAvatarView(controller);
    UIView *container = avatar.superview != nil ? avatar.superview : controller.view;
    OGPluginProfileState *state = OGPluginProfileStateForController(controller, true);
    OGPluginProfileRestoreFields(state);
    if ([fields isKindOfClass:[NSDictionary class]])
    {
        UIView *boundView = OGPluginProfileBoundView(controller);
        if (boundView != nil)
        {
            OGPluginProfileSetLabelText(state, OGPluginProfileValue(boundView, @"nameLabel"), fields[@"name"]);
            id statusLabel = OGPluginProfileValue(boundView, @"statusLabel");
            if (statusLabel == nil)
                statusLabel = OGPluginProfileValue(container, @"statusLabel");
            OGPluginProfileSetLabelText(state, statusLabel, fields[@"status"]);
            id bioLabel = OGPluginProfileValue(boundView, @"aboutLabel");
            if (bioLabel == nil)
                bioLabel = OGPluginProfileValue(boundView, @"bioLabel");
            OGPluginProfileSetLabelText(state, bioLabel, fields[@"bio"]);
        }
        NSString *avatarPath = [fields[@"avatar"] isKindOfClass:[NSString class]] ? fields[@"avatar"] : nil;
        if (avatarPath != nil && avatar != nil && avatar.superview != nil)
        {
            UIImageView *imageView = [[UIImageView alloc] initWithFrame:avatar.frame];
            imageView.contentMode = UIViewContentModeScaleAspectFill;
            imageView.clipsToBounds = true;
            imageView.image = [UIImage imageWithContentsOfFile:avatarPath];
            NSDictionary *avatarStyle = [state.style[@"avatar"] isKindOfClass:[NSDictionary class]] ? state.style[@"avatar"] : nil;
            NSString *shape = [avatarStyle[@"shape"] isKindOfClass:[NSString class]] ? avatarStyle[@"shape"] : nil;
            if ([shape isEqualToString:@"circle"])
                imageView.layer.cornerRadius = MIN(imageView.bounds.size.width, imageView.bounds.size.height) * 0.5f;
            else if ([shape isEqualToString:@"rounded"] || [shape isEqualToString:@"custom"])
                imageView.layer.cornerRadius = [avatarStyle[@"radius"] isKindOfClass:[NSNumber class]] ? [avatarStyle[@"radius"] floatValue] : 14.0f;
            imageView.layer.masksToBounds = imageView.layer.cornerRadius > 0.0f;
            [avatar.superview addSubview:imageView];
            [state.fieldOverlays addObject:imageView];
            [state.hiddenViews addObject:avatar];
            avatar.hidden = true;
        }
        if ([fields[@"gifts"] isKindOfClass:[NSArray class]] && avatar != nil)
        {
            NSMutableArray *gifts = [[NSMutableArray alloc] init];
            for (id gift in fields[@"gifts"])
            {
                if ([gift isKindOfClass:[NSString class]])
                    [gifts addObject:gift];
            }
            if (gifts.count != 0)
            {
                UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(12.0f, CGRectGetMaxY(avatar.frame) + 36.0f, MAX(0.0f, container.bounds.size.width - 24.0f), 24.0f)];
                label.backgroundColor = [UIColor clearColor];
                label.textColor = [UIColor whiteColor];
                label.font = [UIFont systemFontOfSize:12.0f];
                label.textAlignment = NSTextAlignmentCenter;
                label.text = [gifts componentsJoinedByString:@"  "];
                label.userInteractionEnabled = false;
                [container addSubview:label];
                [state.fieldOverlays addObject:label];
            }
        }
    }
    if ([buttons isKindOfClass:[NSArray class]])
    {
        TGProfileActionsCollectionItem *actionsItem = OGPluginProfileActionsItem(controller);
        if (actionsItem != nil)
        {
            OGProfileActionTarget *target = state.actionTarget;
            if (target == nil)
            {
                target = [[OGProfileActionTarget alloc] init];
                target.controller = controller;
                state.actionTarget = target;
            }
            NSMutableArray *actions = [[NSMutableArray alloc] init];
            __weak OGProfileActionTarget *weakTarget = target;
            for (id entry in buttons)
            {
                if (actions.count >= 2)
                    break;
                if (![entry isKindOfClass:[NSDictionary class]])
                    continue;
                id identifier = entry[@"id"];
                if (![identifier isKindOfClass:[NSString class]])
                    continue;
                NSString *title = nil;
                if ([entry[@"count"] isKindOfClass:[NSNumber class]])
                    title = [entry[@"count"] stringValue];
                else if ([entry[@"title"] isKindOfClass:[NSString class]])
                    title = entry[@"title"];
                if (title == nil)
                    title = @"";
                bool selected = [entry[@"selected"] boolValue];
                bool heart = [entry[@"icon"] isEqual:@"heart"];
                TGProfileActionIcon icon = heart ? (selected ? TGProfileActionIconHeartFilled : TGProfileActionIconHeart) : TGProfileActionIconBolt;
                TGProfileAction *action = [[TGProfileAction alloc] initWithTitle:title icon:icon selected:selected handler:^
                {
                    [weakTarget pressAction:identifier];
                }];
                [actions addObject:action];
            }
            actionsItem.extraActions = actions;
            state.actionsItem = actionsItem;
        }
    }
}

@end

#endif
