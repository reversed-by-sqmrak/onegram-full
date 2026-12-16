#import "AWGBundle.h"
#import "OGCoreJSON.h"
#import "VLESSEncoding.h"
#include <zlib.h>
#include <string.h>

@implementation AWGBundle

+ (BOOL)isBundleText:(id)text {
    if (![text isKindOfClass:[NSString class]]) return NO;
    NSCharacterSet *whitespace = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *trimmed = [text stringByTrimmingCharactersInSet:whitespace];
    if ([trimmed hasPrefix:@"\uFEFF"]) {
        trimmed = [[trimmed substringFromIndex:1] stringByTrimmingCharactersInSet:whitespace];
    }
    if ([trimmed rangeOfString:@"vpn://" options:NSCaseInsensitiveSearch | NSAnchoredSearch].location == 0) {
        return trimmed.length > [@"vpn://" length];
    }
    if (![trimmed hasPrefix:@"{"]) return NO;
    if ([trimmed rangeOfString:@"\"containers\""].location != NSNotFound) return YES;
    if ([trimmed rangeOfString:@"\"last_config\""].location != NSNotFound) return YES;
    return [trimmed rangeOfString:@"\"auth_data\""].location != NSNotFound;
}

+ (NSDictionary *)documentFromData:(NSData *)data {
    if (data.length == 0 || data.length > 4 * 1024 * 1024) return nil;
    NSData *jsonData = nil;
    if (((const uint8_t *)data.bytes)[0] == '{') {
        jsonData = data;
    } else if (data.length >= 6) {
        const uint8_t *bytes = data.bytes;
        uint32_t declared = ((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) |
                            ((uint32_t)bytes[2] << 8) | (uint32_t)bytes[3];
        NSUInteger capacity = 1024;
        if (declared >= 1024) capacity = declared > 4 * 1024 * 1024 ? 4 * 1024 * 1024 : declared;
        NSMutableData *out = [NSMutableData dataWithLength:capacity];
        z_stream stream;
        memset(&stream, 0, sizeof(stream));
        stream.next_in = (Bytef *)(bytes + 4);
        stream.avail_in = (uInt)(data.length - 4);
        int status = inflateInit(&stream);
        if (status != Z_OK) return nil;
        do {
            stream.next_out = (Bytef *)out.mutableBytes + stream.total_out;
            stream.avail_out = (uInt)(out.length - stream.total_out);
            status = inflate(&stream, Z_NO_FLUSH);
            if (!(status == Z_OK || status == Z_BUF_ERROR) || stream.avail_out != 0 || (out.length >> 22) != 0) {
                break;
            }
            NSUInteger nextLength = out.length * 2;
            if (nextLength >= 4 * 1024 * 1024) nextLength = 4 * 1024 * 1024;
            [out setLength:nextLength];
        } while (1);
        uLong totalOut = stream.total_out;
        inflateEnd(&stream);
        if (status != Z_STREAM_END || totalOut == 0) return nil;
        [out setLength:(NSUInteger)totalOut];
        jsonData = out;
    }
    if (!jsonData) return nil;
    id object = OGCoreJSONObjectWithData(jsonData, NULL);
    return [object isKindOfClass:[NSDictionary class]] ? object : nil;
}

+ (NSDictionary *)documentFromText:(NSString *)text {
    if (![self isBundleText:text]) return nil;
    NSCharacterSet *whitespace = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *trimmed = [text stringByTrimmingCharactersInSet:whitespace];
    if ([trimmed hasPrefix:@"\uFEFF"]) {
        trimmed = [[trimmed substringFromIndex:1] stringByTrimmingCharactersInSet:whitespace];
    }
    if (trimmed.length > 4 * 1024 * 1024) return nil;
    NSData *data = nil;
    if ([trimmed hasPrefix:@"{"]) {
        data = [trimmed dataUsingEncoding:NSUTF8StringEncoding];
    } else {
        NSString *encoded = [trimmed substringFromIndex:[@"vpn://" length]];
        NSData *ascii = [encoded dataUsingEncoding:NSASCIIStringEncoding allowLossyConversion:NO];
        if (!ascii) return nil;
        NSMutableData *decoded = [NSMutableData dataWithLength:ascii.length];
        size_t length = 0;
        if (!VLDecodeBase64Bytes(ascii.bytes, ascii.length, decoded.mutableBytes, decoded.length, &length)) {
            return nil;
        }
        [decoded setLength:length];
        data = decoded;
    }
    return [self documentFromData:data];
}

@end
