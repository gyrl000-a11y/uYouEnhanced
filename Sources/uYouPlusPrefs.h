#import <Foundation/Foundation.h>

// Cached, thread-safe preference reads.
// Hooks such as layoutSubviews / didMoveToWindow / elementData run thousands of times per
// scroll, so reading NSUserDefaults (which takes a CFPreferences lock) on every call adds up.
// Values are cached per key and the cache is dropped whenever NSUserDefaults changes.

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT BOOL uYouPlusPrefBool(NSString *key);
FOUNDATION_EXPORT NSInteger uYouPlusPrefInteger(NSString *key);
FOUNDATION_EXPORT void uYouPlusPrefsInvalidate(void);

NS_ASSUME_NONNULL_END
