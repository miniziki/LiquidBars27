#import "LBRootListController.h"
#import <Preferences/PSSpecifier.h>
#import <dlfcn.h>
#import <spawn.h>

extern char **environ;

@implementation LBRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        NSMutableArray *specifiers = [[self loadSpecifiersFromPlistName:@"Root" target:self] mutableCopy];
        // The app picker needs AltList. Without it, bundle IDs can be typed in.
        BOOL hasAltList = dlopen("/var/jb/Library/Frameworks/AltList.framework/AltList", RTLD_LAZY) != NULL;
        if (!hasAltList || !NSClassFromString(@"ATLApplicationListMultiSelectionController")) {
            for (PSSpecifier *specifier in [specifiers copy]) {
                if ([specifier.identifier isEqualToString:@"blacklist"]) [specifiers removeObject:specifier];
            }
        }
        _specifiers = specifiers;
    }
    return _specifiers;
}

- (void)respring {
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"Respring?"
                                            message:@"The screen will go black for a few seconds."
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Respring"
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *action) { [self runSbreload]; }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)runSbreload {
    const char *path = "/var/jb/usr/bin/sbreload";
    char *const args[] = {(char *)path, NULL};
    pid_t pid;
    int error = posix_spawn(&pid, path, NULL, NULL, args, environ);
    if (error == 0) return;

    NSString *message = [NSString stringWithFormat:@"sbreload could not start: %s", strerror(error)];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Respring failed"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
