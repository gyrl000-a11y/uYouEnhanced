#import "ColourOptionsController.h"
#import "uYouPlus.h"

// Shared by ColourOptionsController (theme colour) and ColourOptionsController2 (tint colour),
// which used to be two copies of the same file.
@implementation ColourOptionsController

- (NSString *)colourDefaultsKey {
    return @"kCustomThemeColor";
}

- (NSString *)colourTitle {
    return @"Custom Theme Color";
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = [self colourTitle];
    self.supportsAlpha = NO;

    // System bar items get Liquid Glass automatically on iOS 26+; Save is the prominent (tinted glass) action.
    UIBarButtonItem *closeButton = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(close)];
    UIBarButtonItem *saveButton = [[UIBarButtonItem alloc] initWithTitle:@"Save" style:UIBarButtonItemStyleProminent target:self action:@selector(save)];
    self.navigationItem.rightBarButtonItems = @[closeButton, saveButton];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Reset" style:UIBarButtonItemStylePlain target:self action:@selector(reset)];

    NSData *colorData = [[NSUserDefaults standardUserDefaults] objectForKey:[self colourDefaultsKey]];
    if (colorData) {
        NSKeyedUnarchiver *unarchiver = [[NSKeyedUnarchiver alloc] initForReadingFromData:colorData error:nil];
        unarchiver.requiresSecureCoding = NO;
        UIColor *color = [unarchiver decodeObjectForKey:NSKeyedArchiveRootObjectKey];
        if ([color isKindOfClass:[UIColor class]]) self.selectedColor = color;
    }

    // Presented as a resizable sheet (was full screen plus a manual iPad scale transform).
    UISheetPresentationController *sheet = self.navigationController.sheetPresentationController;
    sheet.detents = @[[UISheetPresentationControllerDetent mediumDetent], [UISheetPresentationControllerDetent largeDetent]];
    sheet.prefersGrabberVisible = YES;
}

@end

@implementation ColourOptionsController (Privates)

- (void)close {
    [self.presentingViewController dismissViewControllerAnimated:YES completion:nil];
}

- (void)save {
    NSData *colorData = [NSKeyedArchiver archivedDataWithRootObject:self.selectedColor requiringSecureCoding:NO error:nil];
    [[NSUserDefaults standardUserDefaults] setObject:colorData forKey:[self colourDefaultsKey]];

    UIAlertController *alertSaved = [UIAlertController alertControllerWithTitle:@"Color Saved" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alertSaved addAction:[UIAlertAction actionWithTitle:@"Okay" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alertSaved animated:YES completion:nil];
}

- (void)reset {
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:[self colourDefaultsKey]];
}

@end
