//
//  DumRootController.h
//  Dum Files
//
//  The Dum shell: four original tabs in a floating glass dock.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface DumRootController : UIViewController
- (void)selectIndex:(NSInteger)index;
- (void)openFilesAtPath:(NSString *)path;
@end

@interface UIViewController (DumRootLookup)
- (nullable DumRootController *)dumRootController;
@end

NS_ASSUME_NONNULL_END
