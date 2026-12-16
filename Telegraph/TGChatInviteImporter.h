#import <Foundation/Foundation.h>

@class TLChatInviteImporter;

@interface TGChatInviteImporter : NSObject

@property (nonatomic, readonly) int64_t userId;
@property (nonatomic, readonly) int32_t date;
@property (nonatomic, strong, readonly) NSString *about;
@property (nonatomic, readonly) int64_t approvedBy;
@property (nonatomic, readonly) bool requested;
@property (nonatomic, readonly) bool viaChatlist;

- (instancetype)initWithTL:(TLChatInviteImporter *)importer;

@end
