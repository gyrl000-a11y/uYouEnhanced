#import <UIKit/UIKit.h>

// Liquid Glass helpers (UIGlassEffect, iOS 26+).
// Built against the iOS 27 SDK these use the real glass material; built against an older SDK
// they fall back to a system blur material so the code still compiles and runs.

NS_ASSUME_NONNULL_BEGIN

static NSString *const kLiquidGlassUI = @"liquidGlassUI_enabled";

// YES when the running OS (and the SDK the tweak was built with) provides UIGlassEffect.
FOUNDATION_EXPORT BOOL uYouPlusLiquidGlassAvailable(void);

// A glass effect (or a blur fallback). tint may be nil.
FOUNDATION_EXPORT UIVisualEffect *uYouPlusGlassEffect(BOOL interactive, UIColor * _Nullable tint);

// Installs (or reuses) a glass background view as the bottom-most subview of host.
// cornerRadius < 0 makes it a capsule. The view never takes touches.
FOUNDATION_EXPORT UIVisualEffectView *uYouPlusInstallGlassBackground(UIView *host, CGFloat cornerRadius, BOOL interactive);
FOUNDATION_EXPORT void uYouPlusRemoveGlassBackground(UIView *host);

// A glass capsule button for navigation bars, wrapped in a bar button item that hides the
// bar's own shared glass background so the two don't stack.
FOUNDATION_EXPORT UIBarButtonItem *uYouPlusGlassBarButtonItem(UIImage * _Nullable image, NSString * _Nullable title, id target, SEL action);

// Applies the tweak's Liquid Glass look to its own screens (grouped background, glass-friendly
// navigation bar, soft scroll edge effect).
FOUNDATION_EXPORT void uYouPlusApplyGlassChrome(UIViewController *controller, UIScrollView * _Nullable scrollView);

// Fast UIGraphicsImageRenderer-based resize (replaces UIGraphicsBeginImageContext).
FOUNDATION_EXPORT UIImage * _Nullable uYouPlusResizedImage(UIImage * _Nullable image, CGSize size);

NS_ASSUME_NONNULL_END
