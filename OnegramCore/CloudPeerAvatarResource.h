#import <Foundation/Foundation.h>

@class TLInputFileLocation;

@interface CloudPeerAvatarResource : NSObject

@property (nonatomic, readonly) int datacenterId;
@property (nonatomic, readonly) int64_t peerId;
@property (nonatomic, readonly) int64_t accessHash;
@property (nonatomic, readonly) int64_t photoId;
@property (nonatomic, readonly) int peerType;
@property (nonatomic, readonly) bool big;
@property (nonatomic, readonly) id mediaType;
@property (nonatomic, readonly) int64_t identifier;

- (instancetype)initWithDatacenterId:(int)datacenterId
                             ownerId:(int64_t)ownerId
                     ownerAccessHash:(int64_t)ownerAccessHash
                           pictureId:(int64_t)pictureId
                           ownerKind:(int)ownerKind
                             isLarge:(bool)isLarge
                           mediaType:(id)mediaType
                  resourceIdentifier:(int64_t)identifier;
- (BOOL)isEqual:(id)object;
- (id)resourceId;
- (TLInputFileLocation *)apiInputLocation;

@end
