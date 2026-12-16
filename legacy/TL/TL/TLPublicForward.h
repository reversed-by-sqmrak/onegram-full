#ifndef TG_LEGACY_TL_TLPUBLICFORWARD_H
#define TG_LEGACY_TL_TLPUBLICFORWARD_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLMessage;
@class TLPeer;
@class TLStoryItem;

@interface TLPublicForward : NSObject <TLObject>


@end

@interface TLPublicForward$publicForwardMessage : TLPublicForward

@property (nonatomic, retain) TLMessage *message;

@end

@interface TLPublicForward$publicForwardStory : TLPublicForward

@property (nonatomic, retain) TLPeer *peer;
@property (nonatomic, retain) TLStoryItem *story;

@end

#endif
