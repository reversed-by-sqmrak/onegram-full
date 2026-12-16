#import "TGCollectionMenuController.h"

@interface TGGroupsInCommonController : TGCollectionMenuController

- (instancetype)initWithUserId:(int64_t)userId;
- (void)applyCommonGroups:(NSArray *)groups;

@end
