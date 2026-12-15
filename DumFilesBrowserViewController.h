//
//  DumFilesBrowserViewController.h
//  Dum Files
//
//  A Filza-like file browser with the Dum design language: breadcrumb trail,
//  history, copy/move/delete/rename, selection and a path jump menu.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface DumFilesBrowserViewController : UIViewController
- (instancetype)initWithPath:(NSString *)path title:(nullable NSString *)title;
- (void)navigateToPath:(NSString *)path;
@end

NS_ASSUME_NONNULL_END
