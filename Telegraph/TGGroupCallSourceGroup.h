#import <Foundation/Foundation.h>

@interface TGGroupCallSourceGroup : NSObject

@property (nonatomic, strong, readonly) NSString *semantics;
@property (nonatomic, strong, readonly) NSArray *sources;

- (instancetype)initWithSemantics:(NSString *)semantics sources:(NSArray *)sources;

@end
