#import <Foundation/Foundation.h>

@class TGGroupCallContext;

@interface TGGroupCallContextEventRelay : NSObject

@property (nonatomic, weak) TGGroupCallContext *context;

@end
