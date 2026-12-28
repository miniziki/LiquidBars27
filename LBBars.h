#import <UIKit/UIKit.h>

// Each function is called after UIKit's own layout and may be called again at
// any time. They only read stock layout and place our views, and they ignore
// calls that arrive while the same bar is already being updated.
void LBUpdateTabBar(UITabBar *bar);
void LBUpdateNavigationBar(UINavigationBar *bar);
void LBUpdateToolbar(UIToolbar *bar);

// host is a button cluster or a standalone back button in a navigation bar.
void LBUpdateNavigationCluster(UIView *host);

// The bar that owns a background view, or nil.
void LBUpdateBarForBackground(UIView *background);

// Extra tab bar height, or 0 when this bar keeps its stock look.
CGFloat LBTabBarExtraHeight(UITabBar *bar);

// Padding for a toolbar's content view that keeps its items inside the pill.
NSDirectionalEdgeInsets LBToolbarPadding(UIView *content, NSDirectionalEdgeInsets padding);

// Touch filters: YES when a touch should fall through to the app.
BOOL LBTabBarPassesThrough(UITabBar *bar, CGPoint point, UIView *hit);
BOOL LBNavigationBarPassesThrough(UINavigationBar *bar, CGPoint point, UIView *hit);
BOOL LBToolbarPassesThrough(UIToolbar *bar, CGPoint point);
