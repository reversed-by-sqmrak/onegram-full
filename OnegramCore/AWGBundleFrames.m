#import "AWGBundleFrames.h"
#import "AWGCrypto.h"
#import "VLESSEncoding.h"

@implementation AWGBundleFrames {
    NSMutableArray *_parts;
    unsigned int _length;
    unsigned int _received;
    unsigned int _expected;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _parts = [[NSMutableArray alloc] init];
    }
    return self;
}

- (void)dealloc {
    [_parts release];
    [super dealloc];
}

- (void)reset {
    [_parts removeAllObjects];
    _received = 0;
    _expected = 0;
    _length = 0;
}

- (int)addText:(id)text {
    if (![text isKindOfClass:[NSString class]]) return 0;
    NSCharacterSet *whitespace = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *trimmed = [text stringByTrimmingCharactersInSet:whitespace];
    if ([trimmed hasPrefix:@"\uFEFF"]) {
        trimmed = [[trimmed substringFromIndex:1] stringByTrimmingCharactersInSet:whitespace];
    }
    if (trimmed.length < 8 || trimmed.length > 8192) return 0;
    NSData *ascii = [trimmed dataUsingEncoding:NSASCIIStringEncoding allowLossyConversion:NO];
    if (!ascii) return 0;
    NSMutableData *decoded = [NSMutableData dataWithLength:ascii.length];
    size_t written = 0;
    if (!VLDecodeBase64Bytes(ascii.bytes, ascii.length, decoded.mutableBytes, decoded.length, &written)) return 0;
    if (written < 8) return 0;
    [decoded setLength:written];
    const uint8_t *bytes = decoded.bytes;
    unsigned int count = bytes[2];
    unsigned int index = bytes[3];
    if (count == 0 || (((unsigned int)bytes[0] << 8) | bytes[1]) != 0x07C0 || index >= count) return 0;
    uint32_t partLength = ((uint32_t)bytes[4] << 24) | ((uint32_t)bytes[5] << 16) |
                          ((uint32_t)bytes[6] << 8) | (uint32_t)bytes[7];
    if ((uint64_t)partLength != (uint64_t)decoded.length - 8) return 0;
    if (_expected != count) {
        [self reset];
        _expected = count;
        for (unsigned int i = 0; i < count; i++) [_parts addObject:[NSNull null]];
    }
    id existing = [_parts objectAtIndex:index];
    if (existing == [NSNull null]) {
        if ((uint64_t)_length + partLength > 4 * 1024 * 1024) {
            [self reset];
            return 0;
        }
        [_parts replaceObjectAtIndex:index withObject:[decoded subdataWithRange:NSMakeRange(8, partLength)]];
        _length += partLength;
        _received++;
    }
    return _received == _expected ? 2 : 1;
}

- (NSString *)joinedText {
    if (_expected == 0 || _received != _expected || _length == 0) return nil;
    NSMutableData *data = [NSMutableData dataWithCapacity:_length];
    for (id part in _parts) {
        if ([part isKindOfClass:[NSData class]]) [data appendData:part];
    }
    if (data.length == 0) return nil;
    if (((const uint8_t *)data.bytes)[0] == '{') {
        return [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease];
    }
    return [@"vpn://" stringByAppendingString:[AWGCrypto base64Encode:data]];
}

- (unsigned int)received { return _received; }
- (unsigned int)expected { return _expected; }

@end
