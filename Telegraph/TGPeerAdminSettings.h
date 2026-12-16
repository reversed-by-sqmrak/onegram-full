#import <Foundation/Foundation.h>

@class TGConversation;
@class TGViewController;
@class TGSwitchCollectionItem;
@class SSignal;

@interface TGPeerAdminSettings : NSObject

@property (nonatomic, copy) void (^layoutChanged)(void);
@property (nonatomic, strong, readonly) TGConversation *conversation;
@property (nonatomic, readonly) int64_t peerId;
@property (nonatomic, readonly) int64_t accessHash;

- (instancetype)initWithPeerId:(int64_t)peerId conversation:(TGConversation *)conversation parentController:(TGViewController *)parentController;
- (void)updateConversation:(TGConversation *)conversation;

- (bool)_isChannel;
- (bool)_isBroadcast;
- (bool)_isCreator;
- (bool)_isAdmin;
- (bool)_hasRight:(int32_t)right;
- (NSString *)_countString:(int32_t)count;
- (void)_updateValues;
- (NSArray *)settingsItems;
- (NSArray *)managementItems;
- (void)_push:(TGViewController *)controller;
- (void)_presentModal:(TGViewController *)controller;
- (void)_openType;
- (void)_runToggle:(SSignal *)signal item:(TGSwitchCollectionItem *)item value:(bool)value;

@end
