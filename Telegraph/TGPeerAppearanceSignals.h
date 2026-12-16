#import <Foundation/Foundation.h>

#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"

@class TLMetaRpc;

@interface TGPeerAppearanceSignals : NSObject

+ (NSArray *)colorsFromSet:(id)colorSet;
+ (NSArray *)optionsFromResult:(id)result;
+ (SSignal *)cachedSignalWithKey:(NSString *)key request:(TLMetaRpc *)request;
+ (SSignal *)nameColors;
+ (SSignal *)profileColors;
+ (SSignal *)channelDefaultEmojiStatusIds;

@end
