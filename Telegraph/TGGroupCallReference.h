#import <Foundation/Foundation.h>

@interface TGGroupCallReference : NSObject

@property (nonatomic, readonly) int64_t callId;
@property (nonatomic, readonly) int64_t accessHash;

- (instancetype)initWithCallId:(int64_t)callId accessHash:(int64_t)accessHash;

- (id)inputGroupCall;

+ (TGGroupCallReference *)referenceWithInputGroupCall:(id)inputGroupCall;

@end
