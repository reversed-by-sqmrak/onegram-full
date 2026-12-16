#import "TGGroupCallReference.h"

#import "TL/TLMetaScheme.h"

@implementation TGGroupCallReference

- (instancetype)initWithCallId:(int64_t)callId accessHash:(int64_t)accessHash
{
    self = [super init];
    if (self != nil)
    {
        _callId = callId;
        _accessHash = accessHash;
    }
    return self;
}

+ (TGGroupCallReference *)referenceWithInputGroupCall:(TLInputGroupCall *)inputGroupCall
{
    if ([inputGroupCall isKindOfClass:[TLInputGroupCall$inputGroupCall class]])
    {
        TLInputGroupCall$inputGroupCall *concreteInputGroupCall = (TLInputGroupCall$inputGroupCall *)inputGroupCall;
        return [[TGGroupCallReference alloc] initWithCallId:concreteInputGroupCall.n_id accessHash:concreteInputGroupCall.access_hash];
    }
    return nil;
}

- (TLInputGroupCall *)inputGroupCall
{
    TLInputGroupCall$inputGroupCall *inputGroupCall = [[TLInputGroupCall$inputGroupCall alloc] init];
    inputGroupCall.n_id = _callId;
    inputGroupCall.access_hash = _accessHash;
    return inputGroupCall;
}

- (id)copyWithZone:(NSZone *)zone
{
    return self;
}

- (BOOL)isEqual:(id)object
{
    if ([object isKindOfClass:[TGGroupCallReference class]])
        return ((TGGroupCallReference *)object).callId == _callId;
    return NO;
}

- (NSUInteger)hash
{
    return (NSUInteger)((uint32_t)(_callId >> 32) ^ (uint32_t)_callId);
}

@end
