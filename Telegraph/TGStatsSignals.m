#import "TGStatsSignals.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TL/TLMetaScheme.h"

#import "TGDatabase.h"
#import "TGStatsGraph.h"
#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"
#import "TGUserDataRequestBuilder.h"
#import "TGCachedConversationData.h"
#import "TGConversationExtendedSettings.h"

#if __has_include("TGPeerSettingsSignals.h")
#import "TGPeerSettingsSignals.h"
#else
@interface TGPeerSettingsSignals : NSObject
+ (void)updateSettingsForPeerId:(int64_t)peerId block:(TGConversationExtendedSettings *(^)(TGConversationExtendedSettings *))block;
+ (void)applyChats:(NSArray *)chats;
@end
#endif

@interface TGCachedConversationData (TGStatsSignals)
- (TGConversationExtendedSettings *)extendedSettings;
@end

@implementation TGStatsSignals

+ (SSignal *)request:(TLMetaRpc *)request datacenterId:(int)datacenterId
{
    if (datacenterId < 1 || [[TGTelegramNetworking instance] masterDatacenterId] == datacenterId)
        return [[TGTelegramNetworking instance] requestSignal:request];
    
    return [[[TGTelegramNetworking instance] downloadWorkerForDatacenterId:datacenterId type:0] mapToSignal:^SSignal *(id worker)
    {
        return [[TGTelegramNetworking instance] requestSignal:request worker:worker];
    }];
}

+ (SSignal *)request:(TLMetaRpc *)request peerId:(int64_t)peerId datacenterId:(int)datacenterId
{
    return [[self request:request datacenterId:datacenterId] catch:^SSignal *(id error)
    {
        NSString *errorType = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
        if ([errorType hasPrefix:@"STATS_MIGRATE_"])
        {
            int migratedDatacenterId = [[errorType substringFromIndex:[@"STATS_MIGRATE_" length]] intValue];
            if (migratedDatacenterId >= 1 && migratedDatacenterId != datacenterId)
            {
                [TGPeerSettingsSignals updateSettingsForPeerId:peerId block:^TGConversationExtendedSettings *(TGConversationExtendedSettings *settings)
                {
                    return [settings withStatsDc:migratedDatacenterId];
                }];
                return [TGStatsSignals request:request datacenterId:migratedDatacenterId];
            }
        }
        return [SSignal fail:error];
    }];
}

+ (TLInputChannel *)inputChannel:(int64_t)peerId accessHash:(int64_t)accessHash
{
    id inputPeer = [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
    TLInputChannel$inputChannel *channel = [[TLInputChannel$inputChannel alloc] init];
    if (TGPeerIdIsChannel(peerId))
        channel.channel_id = TGChannelIdFromPeerId(peerId);
    else
        channel.channel_id = 0;
    
    int64_t channelAccessHash = accessHash;
    if ([inputPeer isKindOfClass:[TLInputPeer$inputPeerChannel class]])
        channelAccessHash = ((TLInputPeer$inputPeerChannel *)inputPeer).access_hash;
    channel.access_hash = channelAccessHash;
    return channel;
}

+ (SSignal *)datacenterIdForPeerId:(int64_t)peerId
{
    return [[[TGDatabaseInstance() channelCachedData:peerId] take:1] map:^id(TGCachedConversationData *data)
    {
        return [NSNumber numberWithInt:[data.extendedSettings statsDc]];
    }];
}

+ (SSignal *)broadcastStatsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash datacenterId:(int)datacenterId dark:(bool)dark
{
    TLRPCstats_getBroadcastStats *request = [[TLRPCstats_getBroadcastStats$stats_getBroadcastStats alloc] init];
    request.flags = dark ? 1 : 0;
    request.channel = [self inputChannel:peerId accessHash:accessHash];
    return [self request:request peerId:peerId datacenterId:datacenterId];
}

+ (SSignal *)megagroupStatsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash datacenterId:(int)datacenterId dark:(bool)dark
{
    TLRPCstats_getMegagroupStats *request = [[TLRPCstats_getMegagroupStats$stats_getMegagroupStats alloc] init];
    request.flags = dark ? 1 : 0;
    request.channel = [self inputChannel:peerId accessHash:accessHash];
    return [[self request:request peerId:peerId datacenterId:datacenterId] map:^id(TLstats_MegagroupStats *result)
    {
        [TGUserDataRequestBuilder executeUserDataUpdate:result.users];
        return result;
    }];
}

+ (SSignal *)messageStatsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash messageId:(int)messageId datacenterId:(int)datacenterId dark:(bool)dark
{
    TLRPCstats_getMessageStats *request = [[TLRPCstats_getMessageStats$stats_getMessageStats alloc] init];
    request.flags = dark ? 1 : 0;
    request.channel = [self inputChannel:peerId accessHash:accessHash];
    request.msg_id = messageId;
    return [self request:request peerId:peerId datacenterId:datacenterId];
}

+ (SSignal *)publicForwardsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash messageId:(int)messageId offset:(NSString *)offset datacenterId:(int)datacenterId
{
    TLRPCstats_getMessagePublicForwards *request = [[TLRPCstats_getMessagePublicForwards$stats_getMessagePublicForwards alloc] init];
    request.channel = [self inputChannel:peerId accessHash:accessHash];
    request.msg_id = messageId;
    request.offset = offset != nil ? offset : @"";
    request.limit = 50;
    return [[self request:request peerId:peerId datacenterId:datacenterId] map:^id(TLstats_PublicForwards *result)
    {
        [TGUserDataRequestBuilder executeUserDataUpdate:result.users];
        [TGPeerSettingsSignals applyChats:result.chats];
        return result;
    }];
}

+ (SSignal *)graph:(TLStatsGraph *)graph peerId:(int64_t)peerId datacenterId:(int)datacenterId
{
    if ([graph isKindOfClass:[TLStatsGraph$statsGraph class]])
    {
        TLStatsGraph$statsGraph *concreteGraph = (TLStatsGraph$statsGraph *)graph;
        TGStatsGraph *result = [TGStatsGraph graphWithJSON:concreteGraph.json.data];
        return result != nil ? [SSignal single:result] : [SSignal fail:nil];
    }
    else if ([graph isKindOfClass:[TLStatsGraph$statsGraphAsync class]])
    {
        TLRPCstats_loadAsyncGraph *request = [[TLRPCstats_loadAsyncGraph$stats_loadAsyncGraph alloc] init];
        request.token = ((TLStatsGraph$statsGraphAsync *)graph).token;
        return [[self request:request peerId:peerId datacenterId:datacenterId] mapToSignal:^SSignal *(TLStatsGraph *result)
        {
            if ([result isKindOfClass:[TLStatsGraph$statsGraphAsync class]])
                return [SSignal fail:nil];
            return [TGStatsSignals graph:result peerId:peerId datacenterId:datacenterId];
        }];
    }
    return [SSignal fail:nil];
}

@end
