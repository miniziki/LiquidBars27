#import <UIKit/UIKit.h>

// A capsule of blurred glass with a lit rim and a soft shadow. It never takes
// touches, so it can sit behind any control.
@interface LBGlassView : UIView
- (instancetype)initWithBlurStyle:(UIBlurEffectStyle)style;
@end

// Keeps titles readable over scrolling content: a blur that fades out towards
// the bottom of the navigation bar.
@interface LBEdgeFadeView : UIVisualEffectView
@property (nonatomic) CGFloat strength; // 0 ... 1
@end
