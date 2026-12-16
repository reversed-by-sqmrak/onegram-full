#import <UIKit/UIKit.h>

@class TGMenuSheetController;

@interface TGMenuSheetSystemSheet : NSObject

@property (nonatomic, readonly) UIActionSheet *sheet;

- (instancetype)initWithOwner:(TGMenuSheetController *)owner title:(NSString *)title itemViews:(NSArray *)itemViews;
- (void)queueItemViews:(NSArray *)itemViews;
- (void)dismissManually:(bool)manual animated:(bool)animated completion:(void (^)(void))completion;
- (bool)dismissIsManualForButtonIndex:(int)buttonIndex;

@end
