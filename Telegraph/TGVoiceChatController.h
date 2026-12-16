#import "../submodules/LegacyComponents/LegacyComponents/TGOverlayController.h"

@class TGGroupCallSession;
@class TGGroupCallSessionState;
@class TGVoiceChatParticipantItem;
@class TGVoiceChatParticipantCell;
@class TGVoiceChatInviteCell;

@interface TGVoiceChatController : TGOverlayController <UITableViewDataSource, UITableViewDelegate, UIScrollViewDelegate>

@property (nonatomic, strong, readonly) TGGroupCallSession *session;

- (instancetype)initWithSession:(TGGroupCallSession *)session;
- (UIStatusBarStyle)preferredStatusBarStyle;
- (BOOL)shouldAutorotate;
- (void)loadView;
- (float)contentWidthForSize:(CGSize)size;
- (void)layoutViews;
- (void)layoutDecorations;
- (void)layoutTitle;
- (void)scrollViewDidScroll:(UIScrollView *)scrollView;
- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate;
- (void)presentController;
- (void)minimize;
- (void)animateOutWithCompletion:(void (^)(void))completion;
- (void)dismissWithLeave;
- (void)dimTapped;
- (void)closePressed;
- (NSDictionary *)peerInfoForPeerId:(int64_t)peerId;
- (NSString *)membersStringForCount:(int)count;
- (void)applyState:(TGGroupCallSessionState *)state;
- (void)presentToastWithText:(NSString *)text;
- (void)updateButtonsAnimated:(bool)animated;
- (TGVoiceChatParticipantItem *)itemForParticipant:(id)participant state:(TGGroupCallSessionState *)state;
- (void)updateItems;
- (void)applyAudioLevels:(NSDictionary *)levels;
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView;
- (bool)canInvite;
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section;
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath;
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath;
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath;
- (id)presentMenuWithTitle:(NSString *)title actions:(NSArray *)actions sourceView:(UIView *)sourceView;
- (id)action:(NSString *)title type:(int)type block:(void (^)(void))block;
- (void)audioPressed;
- (void)leavePressed;
- (void)leave;
- (void)confirmEndVoiceChat;
- (void)optionsPressed;
- (void)presentJoinAsOptions;
- (void)editTitle;
- (void)shareInviteLink;
- (void)presentActionsForPeerId:(int64_t)peerId sourceView:(UIView *)sourceView;
- (void)confirmRemovePeerId:(int64_t)peerId;
- (void)openChatWithPeerId:(int64_t)peerId;
- (void)actionButtonPress:(UILongPressGestureRecognizer *)gesture;
- (void)pressTimerFired;
- (void)dealloc;

@end
