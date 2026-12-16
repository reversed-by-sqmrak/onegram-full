#import "TGPeerColorOption.h"

@implementation TGPeerColorOption

- (instancetype)initWithColorId:(int)colorId hidden:(bool)hidden colors:(NSArray *)colors darkColors:(NSArray *)darkColors channelMinLevel:(int)channelMinLevel groupMinLevel:(int)groupMinLevel
{
    self = [super init];
    if (self != nil)
    {
        _colorId = colorId;
        _hidden = hidden;
        _colors = colors;
        _darkColors = darkColors;
        _channelMinLevel = channelMinLevel;
        _groupMinLevel = groupMinLevel;
    }
    return self;
}

- (NSArray *)colorsForDark:(bool)dark
{
    if (dark && _darkColors.count != 0)
        return _darkColors;
    return _colors;
}

- (int)minLevelForBroadcast:(bool)broadcast
{
    if (broadcast)
        return _channelMinLevel;
    return _groupMinLevel;
}

@end
