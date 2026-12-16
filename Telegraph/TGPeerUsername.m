#import "TGPeerUsername.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

@implementation TGPeerUsername

- (instancetype)initWithUsername:(NSString *)username editable:(bool)editable active:(bool)active
{
    self = [super init];
    if (self != nil)
    {
        _username = username;
        _editable = editable;
        _active = active;
    }
    return self;
}

- (TGPeerUsername *)withActive:(bool)active
{
    return [[TGPeerUsername alloc] initWithUsername:_username editable:_editable active:active];
}

- (instancetype)initWithKeyValueCoder:(PSKeyValueCoder *)coder
{
    return [self initWithUsername:[coder decodeStringForCKey:"u"] editable:[coder decodeInt32ForCKey:"e"] != 0 active:[coder decodeInt32ForCKey:"a"] != 0];
}

- (void)encodeWithKeyValueCoder:(PSKeyValueCoder *)coder
{
    [coder encodeString:_username forCKey:"u"];
    [coder encodeInt32:_editable forCKey:"e"];
    [coder encodeInt32:_active forCKey:"a"];
}

- (BOOL)isEqual:(id)object
{
    if (![object isKindOfClass:[TGPeerUsername class]])
        return NO;
    TGPeerUsername *other = (TGPeerUsername *)object;
    if (!((_username == nil && other.username == nil) || [_username isEqualToString:other.username]))
        return NO;
    return _editable == other.editable && _active == other.active;
}

- (NSUInteger)hash
{
    return _username.hash;
}

@end
