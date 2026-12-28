#import "LBSettings.h"

LBSettings gLB = {YES, YES, YES, 0.6, 16};

// Sandboxed apps cannot read another domain through cfprefsd. Rootless
// jailbreaks let them read files under /var/jb, so the plist is the fallback.
static id LBValue(NSString *key, NSDictionary *file) {
    id value = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, CFSTR(LB_DOMAIN)));
    return value ?: file[key];
}

static NSDictionary *LBPreferencesFile(void) {
    for (NSString *dir in @[@"/var/jb/var/mobile/Library/Preferences", @"/var/mobile/Library/Preferences"]) {
        NSString *path = [dir stringByAppendingPathComponent:@LB_DOMAIN ".plist"];
        NSDictionary *file = [NSDictionary dictionaryWithContentsOfFile:path];
        if (file) return file;
    }
    return nil;
}

static BOOL LBBool(NSDictionary *file, NSString *key) {
    id value = LBValue(key, file);
    return [value isKindOfClass:NSNumber.class] ? [value boolValue] : YES;
}

static double LBDouble(NSDictionary *file, NSString *key, double fallback, double low, double high) {
    id value = LBValue(key, file);
    double number = [value isKindOfClass:NSNumber.class] ? [value doubleValue] : fallback;
    return fmin(high, fmax(low, number));
}

static BOOL LBIsExcluded(NSDictionary *file, NSString *identifier) {
    id list = LBValue(@"blacklist", file);
    if ([list isKindOfClass:NSArray.class] && [list containsObject:identifier]) return YES;

    id text = LBValue(@"blacklistIDs", file);
    if (![text isKindOfClass:NSString.class]) return NO;
    NSMutableCharacterSet *separators = [NSMutableCharacterSet whitespaceAndNewlineCharacterSet];
    [separators addCharactersInString:@",;"];
    for (NSString *item in [text componentsSeparatedByCharactersInSet:separators]) {
        if (item.length && [item caseInsensitiveCompare:identifier] == NSOrderedSame) return YES;
    }
    return NO;
}

BOOL LBLoadSettings(void) {
    // Only real apps. SpringBoard is left alone, so a fault in these hooks cannot
    // crash the home screen into a respring loop.
    NSString *identifier = NSBundle.mainBundle.bundleIdentifier;
    if (![NSBundle.mainBundle.bundlePath.pathExtension isEqualToString:@"app"]) return NO;
    if (!identifier || [identifier isEqualToString:@"com.apple.springboard"]) return NO;

    NSDictionary *file = LBPreferencesFile();
    if (!LBBool(file, @"enabled") || LBIsExcluded(file, identifier)) return NO;
    gLB.tabBar = LBBool(file, @"tabBar");
    gLB.navButtons = LBBool(file, @"navButtons");
    gLB.toolbars = LBBool(file, @"toolbars");
    gLB.rim = LBDouble(file, @"rim", 0.6, 0, 1);
    gLB.inset = LBDouble(file, @"inset", 16, 8, 32);
    return YES;
}
