#import <Foundation/Foundation.h>

@class PSKeyValueCoder;

@interface TGMessageReactionDigestContentProperty : NSObject

@property (nonatomic, strong, readonly) NSString *chosenReaction;
@property (nonatomic, strong, readonly) NSString *summary;

- (instancetype)initWithSummaryText:(NSString *)summary selectedReaction:(NSString *)selectedReaction;
- (instancetype)initWithKeyValueCoder:(PSKeyValueCoder *)coder;
- (void)encodeWithKeyValueCoder:(PSKeyValueCoder *)coder;

@end
