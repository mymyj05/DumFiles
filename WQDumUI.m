//
//  WQDumUI.m
//  Dum Files
//

#import "WQDumUI.h"
#import <objc/message.h>

UIVisualEffect *WQDumGlassEffect(void)
{
    Class glassClass = NSClassFromString(@"UIGlassEffect");
    if (glassClass) {
        SEL factory = NSSelectorFromString(@"effectWithStyle:");
        if ([glassClass respondsToSelector:factory]) {
            id (*make)(id, SEL, NSInteger) = (id (*)(id, SEL, NSInteger))[glassClass methodForSelector:factory];
            if (make) {
                id effect = make((id)glassClass, factory, 0);   // UIGlassEffectStyleRegular
                if (effect) {
                    SEL interactive = NSSelectorFromString(@"setInteractive:");
                    if ([effect respondsToSelector:interactive]) {
                        void (*setInteractive)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))[effect methodForSelector:interactive];
                        if (setInteractive) setInteractive(effect, interactive, YES);
                    }
                    return effect;
                }
            }
        }
        id allocated = [glassClass alloc];
        if (allocated && [allocated respondsToSelector:@selector(init)])
            return [allocated init];
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial];
}

UIColor *WQDumAccentColor(void)
{
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *trait) {
        return trait.userInterfaceStyle == UIUserInterfaceStyleDark
            ? [UIColor colorWithRed:0.32 green:0.86 blue:0.96 alpha:1.0]
            : [UIColor colorWithRed:0.05 green:0.48 blue:0.72 alpha:1.0];
    }];
}
