#import "CloudThumbSizedResource.h"

@class TLInputFileLocation;

@interface CloudPhotoSizeResource : CloudThumbSizedResource

- (id)resourceId;
- (TLInputFileLocation *)apiInputLocation;

@end
