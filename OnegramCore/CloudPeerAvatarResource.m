#import "CloudPeerAvatarResource.h"
#import <objc/runtime.h>

@interface OGCompatResourceIdBase : NSObject
@end

@interface OGCompatPeerPictureResourceId : OGCompatResourceIdBase
- (instancetype)initWithOwnerId:(int64_t)ownerId
                      pictureId:(int64_t)pictureId
                        isLarge:(bool)isLarge;
@end

@interface TLInputFileLocation : NSObject
@end

@interface TLInputFileLocation$inputPeerPhotoFileLocation : TLInputFileLocation
@property (nonatomic) int64_t peer_id;
@property (nonatomic) int64_t access_hash;
@property (nonatomic) int64_t photo_id;
@property (nonatomic) int peer_type;
@property (nonatomic) bool big;
@end

static void OGCloudPeerAvatarDestruct(id self, SEL _cmd) {
    Ivar ivar = class_getInstanceVariable(object_getClass(self), "_mediaType");
    if (!ivar) return;
    id value = object_getIvar(self, ivar);
    if (value) {
        object_setIvar(self, ivar, nil);
        [value release];
    }
}

@implementation CloudPeerAvatarResource {
    int64_t _identifier;
    id _mediaType;
    bool _big;
    int64_t _photoId;
    int _peerType;
    int64_t _peerId;
    int _datacenterId;
    int64_t _accessHash;
}

- (instancetype)initWithDatacenterId:(int)datacenterId
                             ownerId:(int64_t)ownerId
                     ownerAccessHash:(int64_t)ownerAccessHash
                           pictureId:(int64_t)pictureId
                           ownerKind:(int)ownerKind
                             isLarge:(bool)isLarge
                           mediaType:(id)mediaType
                  resourceIdentifier:(int64_t)identifier {
    self = [super init];
    if (self) {
        _datacenterId = datacenterId;
        _peerId = ownerId;
        _accessHash = ownerAccessHash;
        _photoId = pictureId;
        _peerType = ownerKind;
        _big = isLarge;
        _mediaType = [mediaType retain];
        _identifier = identifier;
    }
    return self;
}

+ (void)initialize {
    if (self == [CloudPeerAvatarResource class]) {
        class_addMethod(self, sel_registerName(".cxx_destruct"), (IMP)OGCloudPeerAvatarDestruct, "v@:");
    }
}

- (void)dealloc {
    [_mediaType release];
    [super dealloc];
}

- (BOOL)isEqual:(id)object {
    if (![object isKindOfClass:[CloudPeerAvatarResource class]]) return NO;
    CloudPeerAvatarResource *other = object;
    if (_big != other->_big) return NO;
    if (_photoId != other->_photoId) return NO;
    return _peerId == other->_peerId;
}

- (id)resourceId {
    OGCompatPeerPictureResourceId *identifier =
        [[OGCompatPeerPictureResourceId alloc] initWithOwnerId:_peerId
                                                     pictureId:_photoId
                                                       isLarge:_big];
    return [identifier autorelease];
}

- (TLInputFileLocation *)apiInputLocation {
    TLInputFileLocation$inputPeerPhotoFileLocation *location =
        [[TLInputFileLocation$inputPeerPhotoFileLocation alloc] init];
    location.big = _big;
    location.peer_type = _peerType;
    location.photo_id = _photoId;
    location.access_hash = _accessHash;
    location.peer_id = _peerId;
    return [location autorelease];
}

- (int)datacenterId { return _datacenterId; }
- (int64_t)peerId { return _peerId; }
- (int64_t)accessHash { return _accessHash; }
- (int64_t)photoId { return _photoId; }
- (int)peerType { return _peerType; }
- (bool)big { return _big; }
- (id)mediaType { return _mediaType; }
- (int64_t)identifier { return _identifier; }

@end
