//
//  DumBridge.h
//  Dum Files
//
//  Narrow bridges from the Dum UI into the proven WQ Files engines.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

void DumPresentAdvancedFile(UIViewController *host, NSString *path);
void DumPresentAdvancedBrowser(UIViewController *host, NSString *path);
void DumPresentAdvancedSettings(UIViewController *host);
void DumPresentRecentlyDeleted(UIViewController *host);
void DumPresentHotdogSetup(UIViewController *host);

NS_ASSUME_NONNULL_END
