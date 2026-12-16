#import <Foundation/Foundation.h>

@interface AWGBundleFrames : NSObject

@property (nonatomic, readonly) unsigned int received;
@property (nonatomic, readonly) unsigned int expected;

- (instancetype)init;
- (void)dealloc;
- (void)reset;
- (int)addText:(id)text;
- (NSString *)joinedText;
- (unsigned int)received;
- (unsigned int)expected;

@end
