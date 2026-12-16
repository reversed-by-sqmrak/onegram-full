#import "TGPeerAppearanceSignals.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TL/TLMetaScheme.h"

#import "TGPeerColorOption.h"
#import "TGTelegramNetworking.h"

static NSMutableDictionary *TGPeerAppearanceSignalsCache(void)
{
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        cache = [[NSMutableDictionary alloc] init];
    });
    return cache;
}

@implementation TGPeerAppearanceSignals

+ (NSArray *)colorsFromSet:(id)colorSet
{
    if ([colorSet isKindOfClass:[TLhelp_PeerColorSet$help_peerColorSet class]])
        return ((TLhelp_PeerColorSet$help_peerColorSet *)colorSet).colors;
    if ([colorSet isKindOfClass:[TLhelp_PeerColorSet$help_peerColorProfileSet class]])
        return ((TLhelp_PeerColorSet$help_peerColorProfileSet *)colorSet).palette_colors;
    return nil;
}

+ (NSArray *)optionsFromResult:(id)result
{
    if (![result isKindOfClass:[TLhelp_PeerColors$help_peerColors class]])
        return nil;
    
    NSMutableArray *options = [[NSMutableArray alloc] init];
    for (id optionObject in ((TLhelp_PeerColors$help_peerColors *)result).colors)
    {
        if (![optionObject isKindOfClass:[TLhelp_PeerColorOption class]])
            continue;
        
        TLhelp_PeerColorOption *option = (TLhelp_PeerColorOption *)optionObject;
        NSArray *colors = [self colorsFromSet:option.colors];
        if (colors.count == 0)
            continue;
        
        NSArray *darkColors = [self colorsFromSet:option.dark_colors];
        int channelMinLevel = (option.flags & 8) != 0 ? option.channel_min_level : 0;
        int groupMinLevel = (option.flags & 0x10) != 0 ? option.group_min_level : 0;
        TGPeerColorOption *colorOption = [[TGPeerColorOption alloc] initWithColorId:option.color_id hidden:(option.flags & 1) != 0 colors:colors darkColors:darkColors channelMinLevel:channelMinLevel groupMinLevel:groupMinLevel];
        [options addObject:colorOption];
    }
    return options;
}

+ (SSignal *)cachedSignalWithKey:(NSString *)key request:(TLMetaRpc *)request
{
    NSMutableDictionary *cache = TGPeerAppearanceSignalsCache();
    NSArray *cached = nil;
    @synchronized (cache)
    {
        cached = cache[key];
    }
    if (cached != nil)
        return [SSignal single:cached];
    
    return [[[TGTelegramNetworking instance] requestSignal:request] map:^id(id result)
    {
        NSArray *options = [self optionsFromResult:result];
        if (options == nil)
            options = @[];
        @synchronized (cache)
        {
            cache[key] = options;
        }
        return options;
    }];
}

+ (SSignal *)nameColors
{
    TLRPChelp_getPeerColors *request = [[TLRPChelp_getPeerColors$help_getPeerColors alloc] init];
    return [self cachedSignalWithKey:@"name" request:request];
}

+ (SSignal *)profileColors
{
    TLRPChelp_getPeerProfileColors *request = [[TLRPChelp_getPeerProfileColors$help_getPeerProfileColors alloc] init];
    return [self cachedSignalWithKey:@"profile" request:request];
}

+ (SSignal *)channelDefaultEmojiStatusIds
{
    TLRPCaccount_getChannelDefaultEmojiStatuses *request = [[TLRPCaccount_getChannelDefaultEmojiStatuses$account_getChannelDefaultEmojiStatuses alloc] init];
    return [[[TGTelegramNetworking instance] requestSignal:request] map:^id(TLaccount_EmojiStatuses *result)
    {
        NSMutableArray *documentIds = [[NSMutableArray alloc] init];
        if ([result isKindOfClass:[TLaccount_EmojiStatuses$account_emojiStatuses class]])
        {
            for (id statusObject in ((TLaccount_EmojiStatuses$account_emojiStatuses *)result).statuses)
            {
                if ([statusObject isKindOfClass:[TLEmojiStatus$emojiStatus class]])
                    [documentIds addObject:@(((TLEmojiStatus$emojiStatus *)statusObject).document_id)];
            }
        }
        return documentIds;
    }];
}

@end
