#import "LBGlassView.h"
#import "LBGeometry.h"
#import "LBSettings.h"

@implementation LBGlassView {
    UIVisualEffectView *_effectView;
    CALayer *_shadow;
    CAShapeLayer *_shadowCutout;
    CAGradientLayer *_rim;
    CALayer *_rimMask;
}

- (instancetype)initWithBlurStyle:(UIBlurEffectStyle)style {
    if ((self = [super initWithFrame:CGRectZero])) {
        self.userInteractionEnabled = NO;
        self.isAccessibilityElement = NO;

        // The shadow is cut out below the glass so the blur does not pick it up.
        _shadow = [CALayer layer];
        _shadow.shadowColor = UIColor.blackColor.CGColor;
        _shadow.shadowRadius = LB_SHADOW_RADIUS;
        _shadow.shadowOffset = CGSizeMake(0, LB_SHADOW_Y);
        _shadowCutout = [CAShapeLayer layer];
        _shadowCutout.fillRule = kCAFillRuleEvenOdd;
        _shadow.mask = _shadowCutout;
        [self.layer addSublayer:_shadow];

        _effectView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:style]];
        _effectView.clipsToBounds = YES;
        _effectView.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_effectView];

        // A bordered layer used as a mask keeps the rim on exactly the same
        // continuous curve as the glass.
        _rim = [CAGradientLayer layer];
        _rim.startPoint = CGPointMake(0.1, 0);
        _rim.endPoint = CGPointMake(0.9, 1);
        _rimMask = [CALayer layer];
        _rimMask.borderColor = UIColor.blackColor.CGColor;
        _rimMask.cornerCurve = kCACornerCurveContinuous;
        _rim.mask = _rimMask;
        [self.layer addSublayer:_rim];
        [self updateColors];
    }
    return self;
}

- (void)updateColors {
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    NSMutableArray *colors = [NSMutableArray array], *locations = [NSMutableArray array];
    for (int i = 0; i < LB_RIM_STOPS; i++) {
        [colors addObject:(id)[UIColor colorWithWhite:1 alpha:LBRimAlpha(i, gLB.rim, dark)].CGColor];
        [locations addObject:@(LBRimLocations[i])];
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _rim.colors = colors;
    _rim.locations = locations;
    _shadow.shadowOpacity = LBShadowAlpha(dark);
    [CATransaction commit];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    [self updateColors];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect bounds = self.bounds;
    CGFloat radius = CGRectGetHeight(bounds) / 2;
    _effectView.frame = bounds;
    _effectView.layer.cornerRadius = radius;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _rim.frame = bounds;
    _rimMask.frame = bounds;
    _rimMask.cornerRadius = radius;
    _rimMask.borderWidth = 1;

    UIBezierPath *capsule = [UIBezierPath bezierPathWithRoundedRect:bounds cornerRadius:radius];
    CGFloat reach = LB_SHADOW_RADIUS * 3 + LB_SHADOW_Y;
    UIBezierPath *outside = [UIBezierPath bezierPathWithRect:CGRectInset(bounds, -reach, -reach)];
    [outside appendPath:capsule];
    _shadow.frame = bounds;
    _shadow.shadowPath = capsule.CGPath;
    _shadowCutout.frame = bounds;
    _shadowCutout.path = outside.CGPath;
    [CATransaction commit];
}

@end

@interface LBGradientMaskView : UIView
@end
@implementation LBGradientMaskView
+ (Class)layerClass {
    return CAGradientLayer.class;
}
@end

@implementation LBEdgeFadeView {
    LBGradientMaskView *_mask;
}

- (instancetype)initWithEffect:(UIVisualEffect *)effect {
    if ((self = [super initWithEffect:effect])) {
        self.userInteractionEnabled = NO;
        _strength = -1;
        _mask = [LBGradientMaskView new];
        self.maskView = _mask;
        self.strength = 0;
    }
    return self;
}

// The strength goes into the mask because a visual effect view stops blurring
// when its own alpha is below 1.
- (void)setStrength:(CGFloat)strength {
    if (fabs(_strength - strength) < 0.005) return;
    _strength = strength;
    CAGradientLayer *gradient = (CAGradientLayer *)_mask.layer;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    gradient.colors = @[(id)[UIColor colorWithWhite:0 alpha:strength].CGColor,
                        (id)[UIColor colorWithWhite:0 alpha:strength * 0.85].CGColor,
                        (id)UIColor.clearColor.CGColor];
    gradient.locations = @[@0, @0.6, @1];
    [CATransaction commit];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _mask.frame = self.bounds;
}

@end
