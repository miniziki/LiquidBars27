#import <Foundation/Foundation.h>

#define LB_DOMAIN "com.miniziki.liquidbars27"

typedef struct {
    BOOL tabBar, navButtons, toolbars;
    double rim;   // 0 ... 1
    double inset; // 8 ... 32 points
} LBSettings;

extern LBSettings gLB;

// Returns NO when the tweak must stay out of this process.
BOOL LBLoadSettings(void);
