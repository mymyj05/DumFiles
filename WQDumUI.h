//
//  WQDumUI.h
//  Dum Files
//
//  Shared Liquid Glass helpers for the Dum Files interface.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Returns the native iOS 26 UIGlassEffect when the runtime has it and falls
/// back to the system material blur on older releases. Resolved dynamically so
/// the binary still runs on the iOS 15 deployment target.
UIVisualEffect *WQDumGlassEffect(void);

/// The cyan / mint accent used by Dum Files' glass cards.
UIColor *WQDumAccentColor(void);

NS_ASSUME_NONNULL_END
