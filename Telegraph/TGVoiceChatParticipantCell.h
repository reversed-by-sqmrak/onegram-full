#import <UIKit/UIKit.h>

@class TGVoiceChatParticipantItem;

@interface TGVoiceChatParticipantCell : UITableViewCell

@property (nonatomic, strong, readonly) TGVoiceChatParticipantItem *item;
@property (nonatomic) bool showsSeparator;

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier;
- (void)dealloc;
- (void)prepareForReuse;
- (void)setItem:(TGVoiceChatParticipantItem *)item animated:(bool)animated;
- (void)updateAudioLevel:(float)level;
- (void)silenceTimerEvent;
- (UIView *)avatarSnapshotSourceView;
- (void)setShowsSeparator:(bool)showsSeparator;
- (void)layoutSubviews;

@end
