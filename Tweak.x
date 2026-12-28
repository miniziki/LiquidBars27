// LiquidBars27: iOS 27 style floating glass bars for iOS 18.
//
// Every hook runs UIKit's own code first and then hands over to LBBars, which
// only moves and adds views. Nothing here asks UIKit for another layout pass
// from inside layoutSubviews, so the hooks cannot start a layout loop.
#import "LBBars.h"
#import "LBHeaders.h"
#import "LBSettings.h"

%group TabBar

%hook UITabBar
- (void)layoutSubviews {
    %orig;
    LBUpdateTabBar(self);
}
- (void)setSelectedItem:(UITabBarItem *)item {
    %orig;
    [self setNeedsLayout];
}
// UIKit derives scroll view insets from this height.
- (CGSize)sizeThatFits:(CGSize)size {
    CGSize result = %orig;
    result.height += LBTabBarExtraHeight(self);
    return result;
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = %orig;
    return hit && LBTabBarPassesThrough(self, point, hit) ? nil : hit;
}
%end

%end

%group NavigationBar

%hook UINavigationBar
- (void)layoutSubviews {
    %orig;
    LBUpdateNavigationBar(self);
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = %orig;
    return hit && LBNavigationBarPassesThrough(self, point, hit) ? nil : hit;
}
%end

%hook _UIButtonBarStackView
- (void)layoutSubviews {
    %orig;
    LBUpdateNavigationCluster((UIView *)self);
}
%end

%hook _UIButtonBarButton
- (void)layoutSubviews {
    %orig;
    UIView *parent = self.superview;
    // Grouped buttons share the cluster's glass; the back button has its own.
    if ([parent isKindOfClass:objc_getClass("_UIButtonBarStackView")]) LBUpdateNavigationCluster(parent);
    else if (self.backButton) LBUpdateNavigationCluster(self);
}
%end

%end

%group Toolbar

%hook UIToolbar
- (void)layoutSubviews {
    %orig;
    LBUpdateToolbar(self);
}
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    return %orig && !LBToolbarPassesThrough(self, point);
}
%end

%hook _UIToolbarContentView
- (void)setPadding:(NSDirectionalEdgeInsets)padding {
    NSDirectionalEdgeInsets adjusted = LBToolbarPadding((UIView *)self, padding);
    if (!NSDirectionalEdgeInsetsEqualToDirectionalEdgeInsets(adjusted, self.padding)) %orig(adjusted);
}
%end

%end

%group Background

%hook _UIBarBackground
- (void)layoutSubviews {
    %orig;
    LBUpdateBarForBackground((UIView *)self);
}
- (void)transitionBackgroundViews {
    %orig;
    LBUpdateBarForBackground((UIView *)self);
}
- (void)updateBackground {
    %orig;
    LBUpdateBarForBackground((UIView *)self);
}
%end

%end

%ctor {
    @autoreleasepool {
        if (!LBLoadSettings()) return;
        if (gLB.tabBar) %init(TabBar);
        if (gLB.navButtons) %init(NavigationBar);
        if (gLB.toolbars) %init(Toolbar);
        if (gLB.tabBar || gLB.navButtons || gLB.toolbars) %init(Background);
    }
}
