#import <Foundation/Foundation.h>

@class TGMediaOriginInfo;

@interface CloudThumbSizedResource : NSObject

@property (nonatomic, readonly) int datacenterId;
@property (nonatomic, readonly) int64_t fileId;
@property (nonatomic, readonly) int64_t accessHash;
@property (nonatomic, readonly) NSData *fileReference;
@property (nonatomic, readonly) NSString *thumbSize;
@property (nonatomic, readonly) NSNumber *size;
@property (nonatomic, readonly) id mediaType;
@property (nonatomic, readonly) TGMediaOriginInfo *originInfo;
@property (nonatomic, readonly) int64_t identifier;

- (instancetype)initWithDatacenterId:(int)datacenterId
                             mediaId:(int64_t)mediaId
                          accessHash:(int64_t)accessHash
                       fileReference:(NSData *)fileReference
                           thumbSize:(NSString *)thumbSize
                            byteSize:(NSNumber *)byteSize
                           mediaType:(id)mediaType
                              origin:(TGMediaOriginInfo *)origin
                  resourceIdentifier:(int64_t)identifier;
- (BOOL)isEqual:(id)object;
- (NSString *)thumbSizeOrEmpty;
- (NSData *)effectiveFileReference;

@end
