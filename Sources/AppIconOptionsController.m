#import "AppIconOptionsController.h"
#import "uYouPlusLiquidGlass.h"
#import <notify.h>

static NSString *const kPrefDomain = @"com.arichornlover.uYouEnhanced";
static NSString *const kPrefEnableIconOverride = @"appIconCustomization_enabled";
static NSString *const kPrefIconName = @"customAppIcon_name";
static NSString *const kPrefNotifyName = @"com.arichornlover.uYouEnhanced.prefschanged";
static NSString *const kSupportIconsPath = @"/Library/Application Support/uYouEnhanced/AppIcons";

static NSString *BundlePath(void) {
    NSString *path = [[NSBundle mainBundle] pathForResource:@"uYouPlus" ofType:@"bundle"];
    if (path) return path;
    return @"/Library/Application Support/uYouEnhanced";
}

static NSString *PrefsPath(void) {
    return [NSString stringWithFormat:@"/var/mobile/Library/Preferences/%@.plist", kPrefDomain];
}

// Directories searched for icons, in priority order.
static NSArray<NSString *> *IconSearchDirectories(void) {
    NSMutableArray<NSString *> *dirs = [NSMutableArray arrayWithCapacity:2];
    NSString *bundlePath = [NSBundle bundleWithPath:BundlePath()].bundlePath;
    if (bundlePath) [dirs addObject:[bundlePath stringByAppendingPathComponent:@"AppIcons"]];
    [dirs addObject:kSupportIconsPath];
    return dirs;
}

// Path of the preview image for iconName (a folder of PNGs or a single PNG), or nil.
static NSString *PreviewPathForIcon(NSString *iconName) {
    static NSArray<NSString *> *candidates;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        candidates = @[@"AppIcon60x60@3x.png", @"AppIcon60x60@2x.png", @"Icon@3x.png", @"Icon@2x.png", @"Icon.png"];
    });
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *base in IconSearchDirectories()) {
        NSString *dir = [base stringByAppendingPathComponent:iconName];
        BOOL isDir = NO;
        if ([fm fileExistsAtPath:dir isDirectory:&isDir] && isDir) {
            for (NSString *candidate in candidates) {
                NSString *path = [dir stringByAppendingPathComponent:candidate];
                if ([fm fileExistsAtPath:path]) return path;
            }
            for (NSString *file in [fm contentsOfDirectoryAtPath:dir error:nil]) {
                if ([file.pathExtension.lowercaseString isEqualToString:@"png"]) return [dir stringByAppendingPathComponent:file];
            }
        } else {
            NSString *png = [base stringByAppendingPathComponent:[iconName stringByAppendingPathExtension:@"png"]];
            if ([fm fileExistsAtPath:png]) return png;
        }
    }
    return nil;
}

@interface AppIconOptionsController ()

@property (strong, nonatomic) UITableView *tableView;
@property (strong, nonatomic) NSArray<NSString *> *appIcons;
@property (assign, nonatomic) NSInteger selectedIconIndex;
@property (strong, nonatomic) NSCache<NSString *, UIImage *> *previewCache;

@end

@implementation UIImage (CustomImages)

+ (UIImage *)customBackButtonImage {
    NSBundle *bundle = [NSBundle bundleWithPath:BundlePath()];
    return [UIImage imageNamed:@"Back.png" inBundle:bundle compatibleWithTraitCollection:nil];
}

@end

@implementation AppIconOptionsController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = @"Change App Icon";
    self.selectedIconIndex = -1;
    self.previewCache = [[NSCache alloc] init];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.sectionHeaderTopPadding = 0;
    self.tableView.rowHeight = 80.0;
    [self.view addSubview:self.tableView];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];

    uYouPlusApplyGlassChrome(self, self.tableView);

    self.navigationItem.hidesBackButton = YES;
    UIBarButtonItem *backItem = uYouPlusGlassBarButtonItem([UIImage systemImageNamed:@"chevron.backward"], nil, self, @selector(back));
    self.backButton = (UIButton *)backItem.customView;
    self.navigationItem.leftBarButtonItem = backItem;

    self.appIcons = [self discoverIcons];

    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:PrefsPath()] ?: @{};
    NSString *savedIcon = prefs[kPrefIconName];
    if (savedIcon && [prefs[kPrefEnableIconOverride] boolValue]) {
        NSUInteger idx = [self.appIcons indexOfObject:savedIcon];
        if (idx != NSNotFound) self.selectedIconIndex = (NSInteger)idx;
    }

    if (self.appIcons.count == 0) {
        UIContentUnavailableConfiguration *empty = [UIContentUnavailableConfiguration emptyConfiguration];
        empty.image = [UIImage systemImageNamed:@"app.dashed"];
        empty.text = @"No custom icons found";
        empty.secondaryText = @"Place PNGs or icon folders in uYouPlus.bundle/AppIcons/ or /Library/Application Support/uYouEnhanced/AppIcons/";
        self.contentUnavailableConfiguration = empty;
    }
}

- (NSArray<NSString *> *)discoverIcons {
    NSMutableSet<NSString *> *iconNames = [NSMutableSet set];
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *base in IconSearchDirectories()) {
        BOOL isDir = NO;
        if (![fm fileExistsAtPath:base isDirectory:&isDir] || !isDir) continue;
        for (NSString *entry in [fm contentsOfDirectoryAtPath:base error:nil]) {
            BOOL entryIsDir = NO;
            if (![fm fileExistsAtPath:[base stringByAppendingPathComponent:entry] isDirectory:&entryIsDir]) continue;
            if (entryIsDir) {
                [iconNames addObject:entry];
            } else if ([entry.pathExtension.lowercaseString isEqualToString:@"png"]) {
                NSString *name = entry.stringByDeletingPathExtension;
                if (name.length > 0) [iconNames addObject:name];
            }
        }
    }
    return [iconNames.allObjects sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.appIcons.count + 1;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const CellId = @"AppIconCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:CellId] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];

    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.imageProperties.cornerRadius = 14.0;
    content.imageProperties.maximumSize = CGSizeMake(60, 60);
    content.imageProperties.reservedLayoutSize = CGSizeMake(60, 60);

    if (indexPath.row == 0) {
        content.text = @"Reset to default";
        content.secondaryText = @"Restore the original app icon";
        content.image = [UIImage systemImageNamed:@"arrow.counterclockwise.circle"];
        content.imageProperties.tintColor = [UIColor labelColor];
        cell.accessoryType = (self.selectedIconIndex == -1) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    } else {
        NSString *iconName = self.appIcons[indexPath.row - 1];
        content.text = iconName;
        content.secondaryText = @"Tap to apply this icon";
        content.image = [self previewForIcon:iconName];
        cell.accessoryType = ((indexPath.row - 1) == self.selectedIconIndex) ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    }

    cell.contentConfiguration = content;
    cell.backgroundConfiguration = [UIBackgroundConfiguration listCellConfiguration];
    return cell;
}

// Previews used to be looked up on disk (several stat calls + a directory listing) every time
// a cell scrolled into view; now each one is loaded once.
- (UIImage *)previewForIcon:(NSString *)iconName {
    UIImage *cached = [self.previewCache objectForKey:iconName];
    if (cached) return cached;
    NSString *path = PreviewPathForIcon(iconName);
    UIImage *image = path ? [UIImage imageWithContentsOfFile:path] : nil;
    image = uYouPlusResizedImage(image, CGSizeMake(60, 60));
    if (image) [self.previewCache setObject:image forKey:iconName];
    return image;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tv deselectRowAtIndexPath:indexPath animated:YES];

    NSString *prefsPath = PrefsPath();
    NSMutableDictionary *prefs = [[NSMutableDictionary alloc] initWithContentsOfFile:prefsPath] ?: [NSMutableDictionary dictionary];

    if (indexPath.row == 0) {
        self.selectedIconIndex = -1;
        prefs[kPrefEnableIconOverride] = @NO;
        [prefs writeToFile:prefsPath atomically:YES];
        notify_post([kPrefNotifyName UTF8String]);
        [self.tableView reloadData];
        [self showAlertWithTitle:@"Requested" message:@"Icon reset requested."];
        return;
    }

    NSInteger newIndex = indexPath.row - 1;
    NSString *iconName = self.appIcons[newIndex];
    prefs[kPrefEnableIconOverride] = @YES;
    prefs[kPrefIconName] = iconName;

    if (![prefs writeToFile:prefsPath atomically:YES]) {
        [self showAlertWithTitle:@"Error" message:@"Failed to save preference"];
        return;
    }

    self.selectedIconIndex = newIndex;
    notify_post([kPrefNotifyName UTF8String]);
    [self.tableView reloadData];
    [self showAlertWithTitle:@"Requested" message:@"Icon change requested."];
}

- (void)showAlertWithTitle:(NSString *)title message:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)back {
    [self.navigationController popViewControllerAnimated:YES];
}

@end
