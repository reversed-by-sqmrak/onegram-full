#import <Foundation/Foundation.h>

#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"

@class TLMetaRpc;
@class TLInputChannel;
@class TLStatsGraph;

@interface TGStatsSignals : NSObject

+ (SSignal *)request:(TLMetaRpc *)request datacenterId:(int)datacenterId;
+ (SSignal *)request:(TLMetaRpc *)request peerId:(int64_t)peerId datacenterId:(int)datacenterId;
+ (TLInputChannel *)inputChannel:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)datacenterIdForPeerId:(int64_t)peerId;
+ (SSignal *)broadcastStatsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash datacenterId:(int)datacenterId dark:(bool)dark;
+ (SSignal *)megagroupStatsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash datacenterId:(int)datacenterId dark:(bool)dark;
+ (SSignal *)messageStatsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash messageId:(int)messageId datacenterId:(int)datacenterId dark:(bool)dark;
+ (SSignal *)publicForwardsForPeerId:(int64_t)peerId accessHash:(int64_t)accessHash messageId:(int)messageId offset:(NSString *)offset datacenterId:(int)datacenterId;
+ (SSignal *)graph:(TLStatsGraph *)graph peerId:(int64_t)peerId datacenterId:(int)datacenterId;

@end
