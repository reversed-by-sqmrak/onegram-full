#import "CloudThumbSizedResource.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGMediaOriginInfo.h"
#import <objc/runtime.h>

@interface OGCompatResourceIdBase : NSObject
@end

@interface OGCompatThumbResourceId : OGCompatResourceIdBase
- (instancetype)initWithMediaId:(int64_t)mediaId sizeTag:(NSString *)sizeTag;
@end

@interface OGCompatPhotoResourceId : OGCompatThumbResourceId
@end

static void OGCloudThumbSizedDestruct(id self, SEL _cmd) {
    static const char *names[] = {"_size", "_fileReference", "_thumbSize", "_mediaType", "_originInfo"};
    Class cls = object_getClass(self);
    for (unsigned int i = 0; i < sizeof(names) / sizeof(names[0]); i++) {
        Ivar ivar = class_getInstanceVariable(cls, names[i]);
        if (!ivar) continue;
        id value = object_getIvar(self, ivar);
        if (value) {
            object_setIvar(self, ivar, nil);
            [value release];
        }
    }
}

@implementation CloudThumbSizedResource {
    NSNumber *_size;
    NSData *_fileReference;
    NSString *_thumbSize;
    int64_t _identifier;
    id _mediaType;
    int _datacenterId;
    int64_t _accessHash;
    TGMediaOriginInfo *_originInfo;
    int64_t _fileId;
}

- (instancetype)initWithDatacenterId:(int)datacenterId
                             mediaId:(int64_t)mediaId
                          accessHash:(int64_t)accessHash
                       fileReference:(NSData *)fileReference
                           thumbSize:(NSString *)thumbSize
                            byteSize:(NSNumber *)byteSize
                           mediaType:(id)mediaType
                              origin:(TGMediaOriginInfo *)origin
                  resourceIdentifier:(int64_t)identifier {
    self = [super init];
    if (self) {
        _datacenterId = datacenterId;
        _fileId = mediaId;
        _accessHash = accessHash;
        _fileReference = [fileReference retain];
        _thumbSize = [thumbSize retain];
        _size = [byteSize retain];
        _mediaType = [mediaType retain];
        _originInfo = [origin retain];
        _identifier = identifier;
    }
    return self;
}

+ (void)initialize {
    if (self == [CloudThumbSizedResource class]) {
        class_addMethod(self, sel_registerName(".cxx_destruct"), (IMP)OGCloudThumbSizedDestruct, "v@:");
    }
}

- (void)dealloc {
    [_originInfo release];
    [_mediaType release];
    [_thumbSize release];
    [_fileReference release];
    [_size release];
    [super dealloc];
}

- (BOOL)isEqual:(id)object {
    if (![object isMemberOfClass:[self class]]) return NO;
    CloudThumbSizedResource *other = object;
    if (!(_thumbSize == other->_thumbSize || [_thumbSize isEqual:other->_thumbSize])) return NO;
    if (_fileId != other->_fileId) return NO;
    if (_accessHash != other->_accessHash) return NO;
    return _datacenterId == other->_datacenterId;
}

- (NSString *)thumbSizeOrEmpty {
    return _thumbSize ? [[_thumbSize retain] autorelease] : @"";
}

- (NSData *)effectiveFileReference {
    NSData *originReference = [_originInfo fileReference];
    if (originReference.length != 0) return [[originReference retain] autorelease];
    if (_fileReference) return [[_fileReference retain] autorelease];
    return [NSData data];
}

- (int)datacenterId { return _datacenterId; }
- (int64_t)fileId { return _fileId; }
- (int64_t)accessHash { return _accessHash; }
- (NSData *)fileReference { return _fileReference; }
- (NSString *)thumbSize { return _thumbSize; }
- (NSNumber *)size { return _size; }
- (id)mediaType { return _mediaType; }
- (TGMediaOriginInfo *)originInfo { return _originInfo; }
- (int64_t)identifier { return _identifier; }

@end
