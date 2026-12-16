#import "TGForumTopicSignals.h"

#import "../submodules/LegacyComponents/SSignalKitCompat/SSignalKit.h"
#import "TGTLDynamic.h"
#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"

#import "TLDocument.h"
#import "TLRPCmessages_createForumTopic.h"
#import "TLRPCmessages_editForumTopic.h"
#import "TLRPCmessages_updatePinnedForumTopic.h"
#import "TLRPCmessages_deleteTopicHistory.h"
#import "TLmessages_AffectedHistory.h"

@implementation TGForumTopicSignals

+ (NSArray *)iconColors
{
    return @[@0x6FB9F0, @0xFFD67E, @0xCB86DB, @0x8EEE98, @0xFF93B2, @0xFB6F5F];
}

+ (SSignal *)updatesSignal:(TLMetaRpc *)rpc
{
    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(id updates)
    {
        [[TGTelegramNetworking instance] addUpdates:updates];
        return [SSignal complete];
    }];
}

+ (SSignal *)defaultIconDocumentIds
{
    TGTLDynamicObject *stickerset = [TGTLDynamicObject objectWithConstructor:@"inputStickerSetEmojiDefaultTopicIcons" fields:@{}];
    NSDictionary *parameters = @{@"stickerset": stickerset, @"hash": @0};
    return [[TGTLDynamicRpc requestSignalWithMethod:@"messages.getStickerSet" parameters:parameters] map:^id(TGTLDynamicObject *result)
    {
        NSMutableArray *documentIds = [[NSMutableArray alloc] init];
        for (id document in [result arrayField:@"documents"])
        {
            if ([document isKindOfClass:[TLDocument class]])
                [documentIds addObject:@(((TLDocument *)document).n_id)];
            else if ([document isKindOfClass:[TGTLDynamicObject class]])
                [documentIds addObject:@([(TGTLDynamicObject *)document int64Field:@"id"])];
        }
        return documentIds;
    }];
}

+ (SSignal *)createTopicWithTitle:(NSString *)title iconColor:(int32_t)iconColor iconEmojiId:(int64_t)iconEmojiId peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_createForumTopic$messages_createForumTopic *rpc = [[TLRPCmessages_createForumTopic$messages_createForumTopic alloc] init];
    rpc.peer = [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
    rpc.title = title;
    rpc.icon_color = iconColor;
    int32_t flags = 1;
    if (iconEmojiId != 0)
    {
        rpc.icon_emoji_id = iconEmojiId;
        flags = 9;
    }
    rpc.flags = flags;
    int64_t randomId = 0;
    arc4random_buf(&randomId, 8);
    rpc.random_id = randomId;
    return [self updatesSignal:rpc];
}

+ (TLRPCmessages_editForumTopic *)editRequestForTopicId:(int32_t)topicId peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_editForumTopic$messages_editForumTopic *rpc = [[TLRPCmessages_editForumTopic$messages_editForumTopic alloc] init];
    rpc.peer = [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
    rpc.topic_id = topicId;
    return rpc;
}

+ (SSignal *)editTopicId:(int32_t)topicId title:(NSString *)title iconEmojiId:(int64_t)iconEmojiId peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_editForumTopic *rpc = [self editRequestForTopicId:topicId peerId:peerId accessHash:accessHash];
    rpc.flags = 3;
    rpc.title = title;
    rpc.icon_emoji_id = iconEmojiId;
    return [self updatesSignal:rpc];
}

+ (SSignal *)setTopicId:(int32_t)topicId closed:(bool)closed peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_editForumTopic *rpc = [self editRequestForTopicId:topicId peerId:peerId accessHash:accessHash];
    rpc.flags = 4;
    rpc.closed = closed;
    return [self updatesSignal:rpc];
}

+ (SSignal *)setTopicId:(int32_t)topicId hidden:(bool)hidden peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_editForumTopic *rpc = [self editRequestForTopicId:topicId peerId:peerId accessHash:accessHash];
    rpc.flags = 8;
    rpc.hidden = hidden;
    return [self updatesSignal:rpc];
}

+ (SSignal *)setTopicId:(int32_t)topicId pinned:(bool)pinned peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_updatePinnedForumTopic$messages_updatePinnedForumTopic *rpc = [[TLRPCmessages_updatePinnedForumTopic$messages_updatePinnedForumTopic alloc] init];
    rpc.peer = [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
    rpc.topic_id = topicId;
    rpc.pinned = pinned;
    return [self updatesSignal:rpc];
}

+ (SSignal *)deleteTopicId:(int32_t)topicId peerId:(int64_t)peerId accessHash:(int64_t)accessHash
{
    TLRPCmessages_deleteTopicHistory$messages_deleteTopicHistory *rpc = [[TLRPCmessages_deleteTopicHistory$messages_deleteTopicHistory alloc] init];
    rpc.peer = [TGTelegraphInstance createInputPeerForConversation:peerId accessHash:accessHash];
    rpc.top_msg_id = topicId;
    return [[[TGTelegramNetworking instance] requestSignal:rpc] mapToSignal:^SSignal *(TLmessages_AffectedHistory *affectedHistory)
    {
        if (affectedHistory.offset < 1)
            return [SSignal complete];
        return [TGForumTopicSignals deleteTopicId:topicId peerId:peerId accessHash:accessHash];
    }];
}

@end
