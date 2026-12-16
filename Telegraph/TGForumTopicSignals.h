#import <Foundation/Foundation.h>

@class SSignal;
@class TLMetaRpc;
@class TLRPCmessages_editForumTopic;

@interface TGForumTopicSignals : NSObject

+ (NSArray *)iconColors;
+ (SSignal *)updatesSignal:(TLMetaRpc *)rpc;
+ (SSignal *)defaultIconDocumentIds;
+ (SSignal *)createTopicWithTitle:(NSString *)title iconColor:(int32_t)iconColor iconEmojiId:(int64_t)iconEmojiId peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (TLRPCmessages_editForumTopic *)editRequestForTopicId:(int32_t)topicId peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)editTopicId:(int32_t)topicId title:(NSString *)title iconEmojiId:(int64_t)iconEmojiId peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)setTopicId:(int32_t)topicId closed:(bool)closed peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)setTopicId:(int32_t)topicId hidden:(bool)hidden peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)setTopicId:(int32_t)topicId pinned:(bool)pinned peerId:(int64_t)peerId accessHash:(int64_t)accessHash;
+ (SSignal *)deleteTopicId:(int32_t)topicId peerId:(int64_t)peerId accessHash:(int64_t)accessHash;

@end
