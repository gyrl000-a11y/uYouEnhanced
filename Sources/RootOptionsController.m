#import "RootOptionsController.h"
#import "ColourOptionsController.h"
#import "ColourOptionsController2.h"
#import "uYouPlusLiquidGlass.h"

// Sums the allocated size of everything under url. Uses prefetched resource values from the
// enumerator instead of one attributesOfItemAtPath: call per file.
static unsigned long long uYouPlusDirectorySize(NSURL *url) {
    NSArray<NSURLResourceKey> *keys = @[NSURLIsRegularFileKey, NSURLTotalFileAllocatedSizeKey, NSURLFileAllocatedSizeKey];
    NSDirectoryEnumerator<NSURL *> *enumerator = [[NSFileManager defaultManager] enumeratorAtURL:url includingPropertiesForKeys:keys options:0 errorHandler:nil];
    unsigned long long total = 0;
    for (NSURL *fileURL in enumerator) {
        NSDictionary<NSURLResourceKey, id> *values = [fileURL resourceValuesForKeys:keys error:nil];
        if (![values[NSURLIsRegularFileKey] boolValue]) continue;
        NSNumber *size = values[NSURLTotalFileAllocatedSizeKey] ?: values[NSURLFileAllocatedSizeKey];
        total += size.unsignedLongLongValue;
    }
    return total;
}

static NSURL *uYouPlusCachesURL(void) {
    return [[NSFileManager defaultManager] URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject;
}

@interface RootOptionsController ()
@property (copy, nonatomic) NSString *cacheSizeText;
@property (assign, nonatomic) BOOL clearingCache;
@end

@implementation RootOptionsController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = @"uYouEnhanced Extras Menu";
    [self setupTableView];
    uYouPlusApplyGlassChrome(self, self.tableView);

    // Glass back button. The system back chevron is hidden so the two don't overlap.
    self.navigationItem.hidesBackButton = YES;
    self.navigationItem.leftBarButtonItem = uYouPlusGlassBarButtonItem([UIImage systemImageNamed:@"chevron.backward"], nil, self, @selector(back));

    [self refreshCacheSize];
}

- (void)setupTableView {
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.cellLayoutMarginsFollowReadableWidth = YES;
    [self.view addSubview:self.tableView];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
}

// The cache size used to be computed synchronously on the main thread in cellForRow, i.e. on
// every reload and every light/dark switch. It is now computed once in the background.
- (void)refreshCacheSize {
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSString *text = [NSByteCountFormatter stringFromByteCount:(long long)uYouPlusDirectorySize(uYouPlusCachesURL()) countStyle:NSByteCountFormatterCountStyleFile];
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.cacheSizeText = text;
            weakSelf.clearingCache = NO;
            [weakSelf.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:0 inSection:1]] withRowAnimation:UITableViewRowAnimationNone];
        });
    });
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (section == 0) ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section != 0) return nil;
    return @"Custom Theme Color needs Settings > uYouEnhanced > Dark Mode set to 'Custom Dark Mode'. Custom Tint Color needs LowContrastMode enabled with its selector set to 'Custom'.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const CellIdentifier = @"RootTableViewCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellIdentifier] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellIdentifier];

    UIListContentConfiguration *content = [UIListContentConfiguration valueCellConfiguration];
    content.imageProperties.tintColor = [UIColor labelColor];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 0) {
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        if (indexPath.row == 0) {
            content.text = @"Custom Theme Color";
            content.image = [UIImage systemImageNamed:@"paintpalette"];
        } else {
            content.text = @"Custom Tint Color";
            content.image = [UIImage systemImageNamed:@"drop.fill"];
        }
    } else {
        content.text = @"Clear Cache";
        content.image = [UIImage systemImageNamed:@"trash"];
        content.imageProperties.tintColor = [UIColor systemRedColor];
        if (self.clearingCache || !self.cacheSizeText) {
            UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
            [spinner startAnimating];
            cell.accessoryView = spinner;
        } else {
            content.secondaryText = self.cacheSizeText;
        }
    }

    cell.contentConfiguration = content;
    // Semantic colours follow light/dark automatically, so no reload is needed on trait changes.
    cell.backgroundConfiguration = [UIBackgroundConfiguration listCellConfiguration];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        UIViewController *picker = (indexPath.row == 0) ? [[ColourOptionsController alloc] init] : [[ColourOptionsController2 alloc] init];
        UINavigationController *navigationController = [[UINavigationController alloc] initWithRootViewController:picker];
        // A sheet keeps the content behind visible through the glass instead of covering it.
        navigationController.modalPresentationStyle = UIModalPresentationPageSheet;
        [self presentViewController:navigationController animated:YES completion:nil];
        return;
    }

    if (self.clearingCache) return;
    self.clearingCache = YES;
    [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSURL *cachesURL = uYouPlusCachesURL();
        NSArray<NSURL *> *contents = [[NSFileManager defaultManager] contentsOfDirectoryAtURL:cachesURL includingPropertiesForKeys:nil options:0 error:nil];
        for (NSURL *itemURL in contents) {
            [[NSFileManager defaultManager] removeItemAtURL:itemURL error:nil];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
            [weakSelf refreshCacheSize];
        });
    });
}

@end

@implementation RootOptionsController (Privates)

- (void)back {
    [self.navigationController popViewControllerAnimated:YES];
}

@end
