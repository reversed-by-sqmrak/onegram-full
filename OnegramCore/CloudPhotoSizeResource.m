#import "CloudPhotoSizeResource.h"

@interface OGCompatResourceIdBase : NSObject
@end

@interface OGCompatThumbResourceId : OGCompatResourceIdBase
- (instancetype)initWithMediaId:(int64_t)mediaId sizeTag:(NSString *)sizeTag;
@end

@interface OGCompatPhotoResourceId : OGCompatThumbResourceId
@end

@interface TLInputFileLocation : NSObject
@end

@interface TLInputFileLocation$inputPhotoFileLocation : TLInputFileLocation
@property (nonatomic) int64_t n_id;
@property (nonatomic) int64_t access_hash;
@property (nonatomic, retain) NSData *file_reference;
@property (nonatomic, retain) NSString *thumb_size;
@end

@implementation CloudPhotoSizeResource

- (id)resourceId {
    OGCompatPhotoResourceId *identifier = [[OGCompatPhotoResourceId alloc] initWithMediaId:[self fileId]
                                                                                   sizeTag:[self thumbSize]];
    return [identifier autorelease];
}

- (TLInputFileLocation *)apiInputLocation {
    TLInputFileLocation$inputPhotoFileLocation *location =
        [[TLInputFileLocation$inputPhotoFileLocation alloc] init];
    location.n_id = [self fileId];
    location.access_hash = [self accessHash];
    location.file_reference = [self effectiveFileReference];
    location.thumb_size = [self thumbSizeOrEmpty];
    return [location autorelease];
}

@end
