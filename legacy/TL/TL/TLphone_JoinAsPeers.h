#ifndef TG_LEGACY_TL_TLPHONE_JOINASPEERS_H
#define TG_LEGACY_TL_TLPHONE_JOINASPEERS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"


@interface TLphone_JoinAsPeers : NSObject <TLObject>

@property (nonatomic, retain) NSArray *peers;
@property (nonatomic, retain) NSArray *chats;
@property (nonatomic, retain) NSArray *users;

@end

@interface TLphone_JoinAsPeers$phone_joinAsPeers : TLphone_JoinAsPeers


@end

#endif
