#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

@interface ColourOptionsController : UIColorPickerViewController <UIColorPickerViewControllerDelegate>

// Overridden by subclasses to store a different colour.
- (NSString *)colourDefaultsKey;
- (NSString *)colourTitle;

@end
