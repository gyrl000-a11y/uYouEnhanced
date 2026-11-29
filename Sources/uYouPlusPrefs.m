#import "uYouPlusPrefs.h"
#import <os/lock.h>

static os_unfair_lock sPrefsLock = OS_UNFAIR_LOCK_INIT;
static NSMutableDictionary<NSString *, id> *sPrefsCache;
static uint64_t sPrefsGeneration;

static void uYouPlusPrefsSetup(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sPrefsCache = [NSMutableDictionary dictionaryWithCapacity:128];
        [[NSNotificationCenter defaultCenter] addObserverForName:NSUserDefaultsDidChangeNotification
                                                          object:nil
                                                           queue:nil
                                                      usingBlock:^(__unused NSNotification *note) {
            uYouPlusPrefsInvalidate();
        }];
    });
}

void uYouPlusPrefsInvalidate(void) {
    uYouPlusPrefsSetup();
    os_unfair_lock_lock(&sPrefsLock);
    [sPrefsCache removeAllObjects];
    sPrefsGeneration++;
    os_unfair_lock_unlock(&sPrefsLock);
}

// Returns the stored NSNumber / NSString for key, or nil when unset (NSNull is cached for "unset").
static id uYouPlusPrefValue(NSString *key) {
    if (key.length == 0) return nil;
    uYouPlusPrefsSetup();

    os_unfair_lock_lock(&sPrefsLock);
    id cached = sPrefsCache[key];
    uint64_t generation = sPrefsGeneration;
    os_unfair_lock_unlock(&sPrefsLock);
    if (cached) return cached == (id)kCFNull ? nil : cached;

    id raw = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    if (![raw isKindOfClass:[NSNumber class]] && ![raw isKindOfClass:[NSString class]]) raw = nil;

    os_unfair_lock_lock(&sPrefsLock);
    // Skip the store if the defaults changed while we were reading, so a stale value never sticks.
    if (generation == sPrefsGeneration) sPrefsCache[key] = raw ?: (id)kCFNull;
    os_unfair_lock_unlock(&sPrefsLock);
    return raw;
}

BOOL uYouPlusPrefBool(NSString *key) {
    return [uYouPlusPrefValue(key) boolValue];
}

NSInteger uYouPlusPrefInteger(NSString *key) {
    return [uYouPlusPrefValue(key) integerValue];
}
