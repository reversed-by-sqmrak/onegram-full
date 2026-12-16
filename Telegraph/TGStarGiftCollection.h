#import <Foundation/Foundation.h>

@interface TGStarGiftCollection : NSObject

@property (nonatomic, readonly) int collectionId;
@property (nonatomic, strong, readonly) NSString *title;
@property (nonatomic, readonly) int giftsCount;

- (instancetype)initWithCollectionId:(int)collectionId title:(NSString *)title giftsCount:(int)giftsCount;

@end
