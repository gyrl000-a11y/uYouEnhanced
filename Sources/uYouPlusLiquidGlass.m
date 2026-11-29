#import "uYouPlusLiquidGlass.h"

#define UYOU_HAS_GLASS_SDK (__IPHONE_OS_VERSION_MAX_ALLOWED >= 260000)

static const NSInteger kGlassBackgroundTag = 0x75594C47; // 'uYLG'

BOOL uYouPlusLiquidGlassAvailable(void) {
#if UYOU_HAS_GLASS_SDK
    if (@available(iOS 26.0, *)) return YES;
#endif
    return NO;
}

UIVisualEffect *uYouPlusGlassEffect(BOOL interactive, UIColor *tint) {
#if UYOU_HAS_GLASS_SDK
    if (@available(iOS 26.0, *)) {
        UIGlassEffect *glass = [UIGlassEffect effectWithStyle:UIGlassEffectStyleRegular];
        glass.interactive = interactive;
        glass.tintColor = tint;
        return glass;
    }
#endif
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
}

static void uYouPlusApplyCorners(UIVisualEffectView *view, CGFloat cornerRadius) {
#if UYOU_HAS_GLASS_SDK
    if (@available(iOS 26.0, *)) {
        view.cornerConfiguration = cornerRadius < 0
            ? [UICornerConfiguration capsuleConfiguration]
            : [UICornerConfiguration configurationWithUniformRadius:[UICornerRadius fixedRadius:cornerRadius]];
        return;
    }
#endif
    CGRect b = view.bounds;
    view.layer.cornerRadius = cornerRadius < 0 ? MIN(CGRectGetWidth(b), CGRectGetHeight(b)) / 2.0 : cornerRadius;
    view.layer.cornerCurve = kCACornerCurveContinuous;
    view.clipsToBounds = YES;
}

UIVisualEffectView *uYouPlusInstallGlassBackground(UIView *host, CGFloat cornerRadius, BOOL interactive) {
    // This runs from layoutSubviews, so it only touches the view when something actually changed.
    UIVisualEffectView *glass = (UIVisualEffectView *)[host viewWithTag:kGlassBackgroundTag];
    BOOL needsCorners = NO;
    if (![glass isKindOfClass:[UIVisualEffectView class]] || glass.superview != host) {
        glass = [[UIVisualEffectView alloc] initWithEffect:uYouPlusGlassEffect(interactive, nil)];
        glass.tag = kGlassBackgroundTag;
        glass.userInteractionEnabled = NO;
        glass.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        glass.frame = host.bounds;
        [host insertSubview:glass atIndex:0];
        needsCorners = YES;
    } else if (host.subviews.firstObject != glass) {
        [host sendSubviewToBack:glass];
    }
    if (!CGRectEqualToRect(glass.frame, host.bounds)) {
        glass.frame = host.bounds;
        // cornerConfiguration adapts to size by itself; the blur fallback needs its radius recomputed.
        needsCorners = needsCorners || !uYouPlusLiquidGlassAvailable();
    }
    if (needsCorners) uYouPlusApplyCorners(glass, cornerRadius);
    return glass;
}

void uYouPlusRemoveGlassBackground(UIView *host) {
    UIView *glass = [host viewWithTag:kGlassBackgroundTag];
    if (glass.superview == host) [glass removeFromSuperview];
}

UIBarButtonItem *uYouPlusGlassBarButtonItem(UIImage *image, NSString *title, id target, SEL action) {
    UIButtonConfiguration *config = nil;
#if UYOU_HAS_GLASS_SDK
    if (@available(iOS 26.0, *)) config = [UIButtonConfiguration glassButtonConfiguration];
#endif
    if (!config) config = [UIButtonConfiguration tintedButtonConfiguration];
    config.image = image;
    config.title = title;
    config.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    config.preferredSymbolConfigurationForImage = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold];
    config.contentInsets = NSDirectionalEdgeInsetsMake(8, 10, 8, 10);

    UIButton *button = [UIButton buttonWithConfiguration:config primaryAction:nil];
    [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    button.pointerInteractionEnabled = YES;

    UIBarButtonItem *item = [[UIBarButtonItem alloc] initWithCustomView:button];
#if UYOU_HAS_GLASS_SDK
    if (@available(iOS 26.0, *)) item.hidesSharedBackground = YES;
#endif
    return item;
}

void uYouPlusApplyGlassChrome(UIViewController *controller, UIScrollView *scrollView) {
    controller.view.backgroundColor = [UIColor systemGroupedBackgroundColor];

    UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
    if (uYouPlusLiquidGlassAvailable()) {
        // On iOS 26+ a transparent bar lets the system Liquid Glass bar items and the scroll edge effect show through.
        [appearance configureWithTransparentBackground];
    } else {
        [appearance configureWithDefaultBackground];
    }
    UIFont *titleFont = [UIFont fontWithName:@"YTSans-Bold" size:17] ?: [UIFont systemFontOfSize:17 weight:UIFontWeightBold];
    appearance.titleTextAttributes = @{NSFontAttributeName: titleFont, NSForegroundColorAttributeName: [UIColor labelColor]};
    controller.navigationItem.standardAppearance = appearance;
    controller.navigationItem.scrollEdgeAppearance = appearance;
    controller.navigationItem.compactAppearance = appearance;

#if UYOU_HAS_GLASS_SDK
    if (@available(iOS 26.0, *)) {
        scrollView.topEdgeEffect.style = [UIScrollEdgeEffectStyle softStyle];
    }
#endif
}

UIImage *uYouPlusResizedImage(UIImage *image, CGSize size) {
    if (!image || size.width <= 0 || size.height <= 0) return image;
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
    UIImage *resized = [renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *ctx) {
        [image drawInRect:CGRectMake(0, 0, size.width, size.height)];
    }];
    return image.renderingMode == UIImageRenderingModeAutomatic ? resized : [resized imageWithRenderingMode:image.renderingMode];
}
