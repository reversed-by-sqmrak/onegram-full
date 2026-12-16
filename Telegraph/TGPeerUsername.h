#import <Foundation/Foundation.h>

@class PSKeyValueCoder;

@interface TGPeerUsername : NSObject

@property (nonatomic, strong, readonly) NSString *username;
@property (nonatomic, readonly) bool editable;
@property (nonatomic, readonly) bool active;

- (instancetype)initWithUsername:(NSString *)username editable:(bool)editable active:(bool)active;

- (TGPeerUsername *)withActive:(bool)active;

- (instancetype)initWithKeyValueCoder:(PSKeyValueCoder *)coder;
- (void)encodeWithKeyValueCoder:(PSKeyValueCoder *)coder;

@end
