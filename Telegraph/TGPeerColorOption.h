#import <Foundation/Foundation.h>

@interface TGPeerColorOption : NSObject

@property (nonatomic, readonly) int colorId;
@property (nonatomic, readonly) bool hidden;
@property (nonatomic, strong, readonly) NSArray *colors;
@property (nonatomic, strong, readonly) NSArray *darkColors;
@property (nonatomic, readonly) int channelMinLevel;
@property (nonatomic, readonly) int groupMinLevel;

- (instancetype)initWithColorId:(int)colorId hidden:(bool)hidden colors:(NSArray *)colors darkColors:(NSArray *)darkColors channelMinLevel:(int)channelMinLevel groupMinLevel:(int)groupMinLevel;

- (NSArray *)colorsForDark:(bool)dark;
- (int)minLevelForBroadcast:(bool)broadcast;

@end
