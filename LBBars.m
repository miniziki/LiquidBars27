#import "LBBars.h"
#import "LBGeometry.h"
#import "LBGlassView.h"
#import "LBHeaders.h"
#import "LBSettings.h"
#import <objc/runtime.h>

@interface LBState : NSObject
@property (nonatomic) BOOL busy;
@property (nonatomic) BOOL active;
@property (nonatomic, strong) LBGlassView *glass;
@property (nonatomic, strong) UIView *selection;
@property (nonatomic, strong) LBEdgeFadeView *fade;
@property (nonatomic) BOOL hasPadding;
@property (nonatomic) NSDirectionalEdgeInsets padding; // UIKit's own value
@end
@implementation LBState
@end

static const void *kStateKey = &kStateKey;

static LBState *LBStateFor(UIView *view) {
    LBState *state = objc_getAssociatedObject(view, kStateKey);
    if (!state) {
        state = [LBState new];
        objc_setAssociatedObject(view, kStateKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return state;
}

static LBState *LBExistingState(UIView *view) {
    return objc_getAssociatedObject(view, kStateKey);
}

#pragma mark - Helpers

static CGRect LBToCG(LBRect r) { return CGRectMake(r.x, r.y, r.w, r.h); }
static LBRect LBFromCG(CGRect r) { return (LBRect){r.origin.x, r.origin.y, r.size.width, r.size.height}; }

static void LBSetFrame(UIView *view, CGRect frame) {
    CGFloat scale = view.traitCollection.displayScale ?: 3;
    frame = CGRectMake(round(frame.origin.x * scale) / scale, round(frame.origin.y * scale) / scale,
                       round(frame.size.width * scale) / scale, round(frame.size.height * scale) / scale);
    if (!CGRectEqualToRect(view.frame, frame)) view.frame = frame;
}

static void LBPlaceGlass(LBState *state, UIView *host, NSInteger index, UIBlurEffectStyle style, CGRect frame) {
    if (!state.glass) state.glass = [[LBGlassView alloc] initWithBlurStyle:style];
    [UIView performWithoutAnimation:^{
        if (state.glass.superview != host) {
            state.glass.frame = frame;
            [host insertSubview:state.glass atIndex:index];
        }
    }];
    LBSetFrame(state.glass, frame);
    state.glass.hidden = NO;
}

static _UIBarBackground *LBBackgroundOf(UIView *bar) {
    static Class cls;
    if (!cls) cls = objc_getClass("_UIBarBackground");
    for (UIView *view in bar.subviews) {
        if ([view isKindOfClass:cls]) return (_UIBarBackground *)view;
    }
    return nil;
}

#pragma mark - Which bars to touch

// Sheets, popovers, alerts and keyboard accessories keep their stock bars.
static BOOL LBIsInOverlay(UIView *view) {
    static NSArray<Class> *classes;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *found = [NSMutableArray array];
        for (NSString *name in @[@"UIInputSetContainerView", @"UIInputSetHostView", @"_UIPopoverView",
                                 @"_UIAlertControllerView", @"UITextEffectsWindow", @"UIRemoteKeyboardWindow"]) {
            Class cls = NSClassFromString(name);
            if (cls) [found addObject:cls];
        }
        classes = found;
    });
    for (UIView *ancestor = view; ancestor; ancestor = ancestor.superview) {
        for (Class cls in classes) {
            if ([ancestor isKindOfClass:cls]) return YES;
        }
    }
    // Climb by parent, not by responder: a presented controller's responder
    // chain can continue into the screen that presented it.
    UIResponder *responder = view;
    while (responder && ![responder isKindOfClass:UIViewController.class]) responder = responder.nextResponder;
    UIViewController *controller = (UIViewController *)responder;
    while (controller.parentViewController) controller = controller.parentViewController;
    if (!controller.presentingViewController) return NO;
    switch (controller.modalPresentationStyle) {
        case UIModalPresentationFullScreen:
        case UIModalPresentationOverFullScreen:
        case UIModalPresentationCurrentContext:
        case UIModalPresentationOverCurrentContext:
            return NO;
        default:
            return YES;
    }
}

// An app-drawn background (brand colour or image) means the app's text and
// icons are designed for it, so removing it could make them unreadable.
static BOOL LBIsCustomFill(UIColor *color, UIImage *image, UITraitCollection *traits) {
    if (image && image.size.width > 0 && image.size.height > 0) return YES;
    if (!color) return NO;
    UIColor *resolved = [color resolvedColorWithTraitCollection:traits];
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![resolved getRed:&r green:&g blue:&b alpha:&a]) return YES;
    if (a < 0.05) return NO;
    // Neutral fills that match the current appearance are system-like.
    BOOL neutral = fmax(r, fmax(g, b)) - fmin(r, fmin(g, b)) < 0.05;
    BOOL dark = traits.userInterfaceStyle == UIUserInterfaceStyleDark;
    return !(neutral && (dark ? r < 0.25 : r > 0.85));
}

static BOOL LBHasCustomBackground(UIView *bar) {
    _UIBarBackground *background = LBBackgroundOf(bar);
    if (background.customBackgroundView) return YES;
    _UIBarBackgroundLayout *layout = background.layout;
    if (!layout) return NO;
    UITraitCollection *traits = bar.traitCollection;
    if (LBIsCustomFill(layout.bg1Color, layout.bg1Image, traits)) return YES;
    return layout.bg2Enabled && LBIsCustomFill(layout.bg2Color, layout.bg2Image, traits);
}

static BOOL LBCanStyle(UIView *bar) {
    return bar.window && bar.traitCollection.userInterfaceIdiom == UIUserInterfaceIdiomPhone && !LBIsInOverlay(bar);
}

static BOOL LBNavigationBarIsEligible(UINavigationBar *bar) {
    return gLB.navButtons && LBCanStyle(bar) && !LBHasCustomBackground(bar);
}

#pragma mark - Tab bar

static BOOL LBTabBarIsEligible(UITabBar *bar) {
    // Content stops above an opaque bar, which would leave an empty strip.
    return gLB.tabBar && bar.translucent && LBCanStyle(bar) && !LBHasCustomBackground(bar);
}

CGFloat LBTabBarExtraHeight(UITabBar *bar) {
    return LBTabBarIsEligible(bar) ? LB_TAB_EXTRA_HEIGHT : 0;
}

static NSArray<UIView *> *LBTabButtons(UITabBar *bar) {
    static Class cls;
    if (!cls) cls = objc_getClass("UITabBarButton");
    NSMutableArray *buttons = [NSMutableArray array];
    for (UIView *view in bar.subviews) {
        if ([view isKindOfClass:cls] && !view.hidden) [buttons addObject:view];
    }
    [buttons sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        return [@(CGRectGetMidX(a.frame)) compare:@(CGRectGetMidX(b.frame))];
    }];
    return buttons;
}

static void LBPlaceSelection(UITabBar *bar, LBState *state, LBRect pill, NSArray<UIView *> *buttons) {
    NSUInteger index = bar.selectedItem ? [bar.items indexOfObjectIdenticalTo:bar.selectedItem] : NSNotFound;
    if (bar.items.count != buttons.count || index == NSNotFound) {
        state.selection.hidden = YES;
        return;
    }
    if (bar.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) {
        index = buttons.count - 1 - index;
    }
    CGRect frame = LBToCG(LBTabSelection(pill, LBFromCG(buttons[index].frame)));
    if (!state.selection) {
        state.selection = [UIView new];
        state.selection.userInteractionEnabled = NO;
        state.selection.backgroundColor = UIColor.tertiarySystemFillColor;
        state.selection.layer.cornerCurve = kCACornerCurveContinuous;
    }
    BOOL appearing = state.selection.superview != bar || state.selection.hidden;
    if (state.selection.superview != bar) [bar insertSubview:state.selection aboveSubview:state.glass];
    state.selection.hidden = NO;
    state.selection.layer.cornerRadius = frame.size.height / 2;
    if (appearing || !UIView.areAnimationsEnabled) {
        LBSetFrame(state.selection, frame);
    } else if (!CGRectEqualToRect(CGRectIntegral(state.selection.frame), CGRectIntegral(frame))) {
        [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.8 initialSpringVelocity:0
                            options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                         animations:^{ LBSetFrame(state.selection, frame); }
                         completion:nil];
    }
}

void LBUpdateTabBar(UITabBar *bar) {
    LBState *state = LBStateFor(bar);
    if (state.busy) return;
    state.busy = YES;
    NSArray<UIView *> *buttons = LBTabButtons(bar);
    BOOL active = buttons.count > 0 && LBTabBarIsEligible(bar);
    if (active) {
        LBBackgroundOf(bar).hidden = YES;
        LBRect pill = LBTabPill(bar.bounds.size.width, bar.bounds.size.height, bar.safeAreaInsets.bottom, gLB.inset);
        LBPlaceGlass(state, bar, 0, UIBlurEffectStyleSystemChromeMaterial, LBToCG(pill));
        [buttons enumerateObjectsUsingBlock:^(UIView *button, NSUInteger i, BOOL *stop) {
            LBRect slot = LBTabSlot(pill, (int)i, (int)buttons.count, button.bounds.size.height);
            LBSetFrame(button, LBToCG(slot));
        }];
        LBPlaceSelection(bar, state, pill, buttons);
    } else if (state.active) {
        LBBackgroundOf(bar).hidden = NO;
        state.glass.hidden = YES;
        state.selection.hidden = YES;
    }
    state.active = active;
    state.busy = NO;
}

BOOL LBTabBarPassesThrough(UITabBar *bar, CGPoint point, UIView *hit) {
    LBState *state = LBExistingState(bar);
    if (!state.active || CGRectContainsPoint(CGRectInset(state.glass.frame, -4, -4), point)) return NO;
    // Custom views, such as a raised centre button, keep their touches.
    return hit == bar || [LBTabButtons(bar) containsObject:hit];
}

#pragma mark - Navigation bar

// How visible the stock background would be right now (0 at the scroll edge).
static CGFloat LBStockOpacity(_UIBarBackground *background) {
    _UIBarBackgroundLayout *layout = background.layout;
    if (!layout) return 1;
    CGFloat (^visible)(NSArray *, UIColor *, double) = ^CGFloat(NSArray *effects, UIColor *color, double alpha) {
        CGFloat fill = effects.count ? 1 : (color ? CGColorGetAlpha(color.CGColor) : 0);
        return fill * alpha;
    };
    CGFloat opacity = visible(layout.bg1Effects, layout.bg1Color, layout.bg1Alpha);
    if (layout.bg2Enabled) opacity = MAX(opacity, visible(layout.bg2Effects, layout.bg2Color, layout.bg2Alpha));
    return MIN(1, MAX(0, opacity));
}

void LBUpdateNavigationBar(UINavigationBar *bar) {
    LBState *state = LBStateFor(bar);
    if (state.busy) return;
    state.busy = YES;
    _UIBarBackground *background = LBBackgroundOf(bar);
    BOOL active = background && bar.translucent && LBNavigationBarIsEligible(bar);
    if (active) {
        background.hidden = YES;
        if (!state.fade) {
            UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
            state.fade = [[LBEdgeFadeView alloc] initWithEffect:blur];
        }
        if (state.fade.superview != bar) [bar insertSubview:state.fade atIndex:0];
        LBSetFrame(state.fade, background.frame);
        state.fade.strength = LBStockOpacity(background);
        state.fade.hidden = NO;
    } else if (state.active) {
        background.hidden = NO;
        state.fade.hidden = YES;
    }
    state.active = active;
    state.busy = NO;
}

static UINavigationBar *LBNavigationBarAbove(UIView *view) {
    for (int depth = 0; view && depth < 8; view = view.superview, depth++) {
        if ([view isKindOfClass:UINavigationBar.class]) return (UINavigationBar *)view;
    }
    return nil;
}

// Union of the visible icons and labels below view, in host coordinates.
static CGRect LBContentRect(UIView *view, UIView *host, int depth) {
    if (view.hidden || view.alpha < 0.01 || [view isKindOfClass:LBGlassView.class]) return CGRectNull;
    BOOL leaf = ([view isKindOfClass:UIImageView.class] && ((UIImageView *)view).image) ||
                ([view isKindOfClass:UILabel.class] && ((UILabel *)view).text.length);
    if (leaf) return CGRectIsEmpty(view.bounds) ? CGRectNull : [view convertRect:view.bounds toView:host];
    CGRect content = CGRectNull;
    if (depth < 6) {
        for (UIView *child in view.subviews) content = CGRectUnion(content, LBContentRect(child, host, depth + 1));
    }
    // Views that draw themselves, such as SwiftUI items, only have bounds. Plain
    // views and spacers draw nothing and must not stretch the glass.
    NSString *name = NSStringFromClass(view.class);
    BOOL container = view == host || [view isKindOfClass:UIStackView.class] ||
                     [name isEqualToString:@"UIView"] || [name containsString:@"Spac"];
    if (CGRectIsNull(content) && !container && !CGRectIsEmpty(view.bounds)) {
        content = [view convertRect:view.bounds toView:host];
    }
    return content;
}

void LBUpdateNavigationCluster(UIView *host) {
    UINavigationBar *bar = LBNavigationBarAbove(host.superview);
    LBState *state = LBExistingState(host);
    if (!bar && !state) return;
    if (!state) state = LBStateFor(host);
    if (state.busy) return;
    state.busy = YES;
    BOOL active = NO;
    if (bar && LBNavigationBarIsEligible(bar)) {
        CGRect content = LBContentRect(host, host, 0);
        CGFloat width = bar.bounds.size.width;
        if (!CGRectIsNull(content) && LBNavContentFits(LBFromCG(content), width)) {
            CGFloat offset = [host convertPoint:CGPointZero toView:bar].x;
            LBRect inBar = LBFromCG(CGRectOffset(content, offset, 0));
            LBRect pill = LBNavPill(inBar, CGRectGetMidY(host.bounds), width);
            pill.x -= offset;
            LBPlaceGlass(state, host, 0, UIBlurEffectStyleSystemThinMaterial, LBToCG(pill));
            active = YES;
        }
    }
    if (!active) state.glass.hidden = YES;
    state.active = active;
    state.busy = NO;
}

static BOOL LBGlassContains(UIView *view, UIView *bar, CGPoint point, int depth) {
    if (view.hidden) return NO;
    if ([view isKindOfClass:LBGlassView.class]) return [view pointInside:[bar convertPoint:point toView:view] withEvent:nil];
    if (depth < 8) {
        for (UIView *child in view.subviews) {
            if (LBGlassContains(child, bar, point, depth + 1)) return YES;
        }
    }
    return NO;
}

BOOL LBNavigationBarPassesThrough(UINavigationBar *bar, CGPoint point, UIView *hit) {
    if (!LBExistingState(bar).active || LBGlassContains(bar, bar, point, 0)) return NO;
    if (hit == bar) return YES;
    // Containers without a control under the finger; buttons, titles with menus
    // and search fields are deeper views and keep their touches.
    static NSSet<NSString *> *containers;
    if (!containers) {
        containers = [NSSet setWithObjects:@"_UINavigationBarContentView", @"_UIBarBackground",
                                           @"_UINavigationBarLargeTitleView", nil];
    }
    return [containers containsObject:NSStringFromClass(hit.class)] && !hit.gestureRecognizers.count;
}

#pragma mark - Toolbar

static BOOL LBToolbarIsEligible(UIToolbar *bar) {
    if (!gLB.toolbars || !bar.translucent || !bar.items.count || !LBCanStyle(bar)) return NO;
    // Only full-width bars resting at the bottom of the screen.
    CGRect frame = [bar convertRect:bar.bounds toView:nil];
    CGRect window = bar.window.bounds;
    if (frame.size.width < window.size.width * 0.9) return NO;
    if (CGRectGetMaxY(frame) < window.size.height - 100) return NO;
    return !LBHasCustomBackground(bar);
}

NSDirectionalEdgeInsets LBToolbarPadding(UIView *content, NSDirectionalEdgeInsets padding) {
    LBState *state = LBStateFor(content);
    state.padding = padding;
    state.hasPadding = YES;
    UIView *bar = content.superview;
    if ([bar isKindOfClass:UIToolbar.class] && LBExistingState(bar).active) {
        padding.leading += gLB.inset;
        padding.trailing += gLB.inset;
    }
    return padding;
}

// Runs only when the glass turns on or off, so it cannot cause a layout loop.
static void LBReapplyToolbarPadding(UIToolbar *bar) {
    Class cls = objc_getClass("_UIToolbarContentView");
    for (UIView *view in bar.subviews) {
        if (!cls || ![view isKindOfClass:cls]) continue;
        _UIToolbarContentView *content = (_UIToolbarContentView *)view;
        LBState *state = LBStateFor(content);
        content.padding = state.hasPadding ? state.padding : content.padding;
    }
}

void LBUpdateToolbar(UIToolbar *bar) {
    LBState *state = LBStateFor(bar);
    if (state.busy) return;
    state.busy = YES;
    BOOL active = LBToolbarIsEligible(bar);
    if (active) {
        LBBackgroundOf(bar).hidden = YES;
        LBRect pill = LBToolbarPill(bar.bounds.size.width, bar.bounds.size.height, gLB.inset);
        LBPlaceGlass(state, bar, 0, UIBlurEffectStyleSystemChromeMaterial, LBToCG(pill));
    } else if (state.active) {
        LBBackgroundOf(bar).hidden = NO;
        state.glass.hidden = YES;
    }
    BOOL changed = state.active != active;
    state.active = active;
    if (changed) LBReapplyToolbarPadding(bar);
    state.busy = NO;
}

BOOL LBToolbarPassesThrough(UIToolbar *bar, CGPoint point) {
    LBState *state = LBExistingState(bar);
    return state.active && !CGRectContainsPoint(CGRectInset(state.glass.frame, -4, -4), point);
}

#pragma mark - Background changes

void LBUpdateBarForBackground(UIView *background) {
    UIView *bar = background.superview;
    if (!LBExistingState(bar)) return;
    if ([bar isKindOfClass:UINavigationBar.class]) LBUpdateNavigationBar((UINavigationBar *)bar);
    else if ([bar isKindOfClass:UITabBar.class]) LBUpdateTabBar((UITabBar *)bar);
    else if ([bar isKindOfClass:UIToolbar.class]) LBUpdateToolbar((UIToolbar *)bar);
}
