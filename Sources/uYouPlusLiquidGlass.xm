// Liquid Glass UI for YouTube (opt-in: Settings > uYouEnhanced > UI Interface Options > Liquid Glass UI)
// Uses UIGlassEffect (iOS 26+) on the bottom tab bar and on the video player's transport buttons.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "uYouPlusPrefs.h"
#import "uYouPlusLiquidGlass.h"

// Kept minimal on purpose: this file does not import YouTubeHeader, so the declarations
// below cannot clash with it.
@interface YTPivotBarView : UIView
@end

@interface YTMainAppControlsOverlayView : UIView
@end

// Reads an object ivar by name without crashing when YouTube renames it.
static UIView *uYouPlusIvarView(id object, const char *name) {
    Ivar ivar = class_getInstanceVariable(object_getClass(object), name);
    if (!ivar) return nil;
    const char *type = ivar_getTypeEncoding(ivar);
    if (!type || type[0] != '@') return nil;
    id value = object_getIvar(object, ivar);
    return [value isKindOfClass:[UIView class]] ? value : nil;
}

static void uYouPlusGlassifyButton(UIView *button) {
    if (!button || button.hidden || CGRectIsEmpty(button.bounds)) return;
    // YouTube draws a dark translucent circle as the button's background; the glass replaces it.
    if (button.backgroundColor) button.backgroundColor = nil;
    uYouPlusInstallGlassBackground(button, -1, YES);
}

%group gLiquidGlass

// Bottom tab bar
%hook YTPivotBarView
- (void)layoutSubviews {
    %orig;
    uYouPlusInstallGlassBackground(self, 0, NO);
}
- (void)setBackgroundColor:(UIColor *)color {
    %orig([UIColor clearColor]);
}
%end

// Player play/pause, previous, next and seek buttons
%hook YTMainAppControlsOverlayView
- (void)layoutSubviews {
    %orig;
    static const char *const kButtonIvars[] = {
        "_playPauseButton",
        "_previousButtonView",
        "_nextButtonView",
        "_seekBackwardAccessibilityButtonView",
        "_seekForwardAccessibilityButtonView",
    };
    for (size_t i = 0; i < sizeof(kButtonIvars) / sizeof(kButtonIvars[0]); i++) {
        uYouPlusGlassifyButton(uYouPlusIvarView(self, kButtonIvars[i]));
    }
}
%end

%end

%ctor {
    if (uYouPlusLiquidGlassAvailable() && uYouPlusPrefBool(kLiquidGlassUI)) {
        %init(gLiquidGlass);
    }
}
