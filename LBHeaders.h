// Members verified against iOS 18.2 runtime headers.
#import <UIKit/UIKit.h>

@interface _UIBarBackgroundLayout : NSObject
@property (nonatomic, readonly) NSArray *bg1Effects, *bg2Effects;
@property (nonatomic, readonly) UIColor *bg1Color, *bg2Color;
@property (nonatomic, readonly) UIImage *bg1Image, *bg2Image;
@property (nonatomic, readonly) double bg1Alpha, bg2Alpha;
@property (nonatomic, readonly) bool bg2Enabled;
@end

@interface _UIBarBackground : UIView
@property (nonatomic, retain) UIView *customBackgroundView;
@property (nonatomic, retain) _UIBarBackgroundLayout *layout;
@end

@interface _UIButtonBarButton : UIControl
@property (getter=isBackButton, nonatomic, readonly) bool backButton;
@end

@interface _UIButtonBarStackView : UIStackView
@end

@interface _UIToolbarContentView : UIView
@property (nonatomic) NSDirectionalEdgeInsets padding;
@end
