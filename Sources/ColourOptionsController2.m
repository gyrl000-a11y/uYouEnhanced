#import "ColourOptionsController2.h"

// Same picker as ColourOptionsController, stored under the LowContrastMode tint colour key.
@implementation ColourOptionsController2

- (NSString *)colourDefaultsKey {
    return @"kCustomUIColor";
}

- (NSString *)colourTitle {
    return @"Custom Tint Color";
}

@end
