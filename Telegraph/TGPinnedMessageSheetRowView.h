#import "../submodules/LegacyComponents/LegacyComponents/TGMenuSheetButtonItemView.h"

@interface TGPinnedMessageSheetRowView : TGMenuSheetButtonItemView

- (instancetype)initWithSnippet:(NSString *)snippet number:(NSUInteger)number selectionHandler:(void (^)(void))selectionHandler;

@end
