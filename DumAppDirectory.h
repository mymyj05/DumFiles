//
//  DumAppDirectory.h
//  Dum Files
//
//  Shared App Data scan for the custom Apps and Cache screens. Uses hotd0g's
//  direct listing when it is available and falls back to the engine's inode
//  walk otherwise.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface DumAppEntry : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *containerPath;
@property (nonatomic, assign) unsigned long long bytes;
@property (nonatomic, assign) BOOL hasAccess;
@property (nonatomic, assign) BOOL sizeKnown;
@property (nonatomic, strong, nullable) UIImage *icon;
@end

@interface DumAppDirectory : NSObject
+ (instancetype)shared;
@property (nonatomic, readonly, copy) NSArray<DumAppEntry *> *apps;
@property (nonatomic, readonly, copy) NSString *note;
@property (nonatomic, readonly) BOOL loaded;
- (void)scanWithProgress:(nullable void (^)(NSString *status))progress
              completion:(void (^)(NSArray<DumAppEntry *> *apps, NSString *note))completion;
- (void)invalidate;
@end

NS_ASSUME_NONNULL_END
