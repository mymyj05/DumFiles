//
//  DumAppDirectory.m
//  Dum Files
//

#import "DumAppDirectory.h"
#import "WQAccess.h"
#import "WQUI.h"
#import "WQLaunchServices.h"
#import "WQHotdog.h"

@implementation DumAppEntry
@end

@interface DumAppDirectory ()
- (void)performScan;
- (void)postProgress:(NSString *)status;
- (void)finishWithApps:(NSArray<DumAppEntry *> *)apps note:(NSString *)note;
@end

@implementation DumAppDirectory {
    NSArray<DumAppEntry *> *_apps;
    NSString *_note;
    NSDate *_date;
    BOOL _scanning;
    WQScanCancellation *_cancellation;
    NSMutableArray<void (^)(NSString *)> *_progressHandlers;
    NSMutableArray<void (^)(NSArray<DumAppEntry *> *, NSString *)> *_completionHandlers;
}

+ (instancetype)shared
{
    static DumAppDirectory *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [DumAppDirectory new]; });
    return shared;
}

- (instancetype)init
{
    if ((self = [super init])) {
        _apps = @[];
        _note = @"";
        _progressHandlers = [NSMutableArray new];
        _completionHandlers = [NSMutableArray new];
    }
    return self;
}

- (NSArray<DumAppEntry *> *)apps
{
    @synchronized (self) { return [_apps copy] ?: @[]; }
}

- (NSString *)note
{
    @synchronized (self) { return [_note copy] ?: @""; }
}

- (BOOL)loaded
{
    @synchronized (self) { return _apps != nil && _date != nil; }
}

- (void)scanWithProgress:(void (^)(NSString *))progress
              completion:(void (^)(NSArray<DumAppEntry *> *, NSString *))completion
{
    BOOL start = NO;
    NSArray<DumAppEntry *> *cached = nil;
    NSString *cachedNote = nil;
    @synchronized (self) {
        if (_apps && _date && -[_date timeIntervalSinceNow] < 180.0) {
            cached = [_apps copy];
            cachedNote = [_note copy];
        } else {
            if (progress) [_progressHandlers addObject:[progress copy]];
            if (completion) [_completionHandlers addObject:[completion copy]];
            if (!_scanning) {
                _scanning = YES;
                _cancellation = [WQScanCancellation new];
                start = YES;
            }
        }
    }
    if (cachedNote != nil) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (progress) progress(@"Using cached app scan");
            if (completion) completion(cached, cachedNote);
        });
        return;
    }
    if (!start) return;
    dispatch_async(wq_scan_queue(), ^{ [self performScan]; });
}

- (void)invalidate
{
    @synchronized (self) {
        [_cancellation cancel];
        _cancellation = nil;
        _apps = @[];
        _note = @"";
        _date = nil;
        _scanning = NO;
        [_progressHandlers removeAllObjects];
        [_completionHandlers removeAllObjects];
    }
}

- (void)postProgress:(NSString *)status
{
    NSArray<void (^)(NSString *)> *handlers;
    @synchronized (self) { handlers = [_progressHandlers copy]; }
    dispatch_async(dispatch_get_main_queue(), ^{
        for (void (^handler)(NSString *) in handlers) handler(status);
    });
}

- (void)finishWithApps:(NSArray<DumAppEntry *> *)apps note:(NSString *)note
{
    NSArray<void (^)(NSString *)> *progressHandlers;
    NSArray<void (^)(NSArray<DumAppEntry *> *, NSString *)> *completionHandlers;
    @synchronized (self) {
        _apps = [apps copy] ?: @[];
        _note = [note copy] ?: @"";
        _date = [NSDate date];
        _scanning = NO;
        _cancellation = nil;
        progressHandlers = [_progressHandlers copy];
        completionHandlers = [_completionHandlers copy];
        [_progressHandlers removeAllObjects];
        [_completionHandlers removeAllObjects];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        for (void (^handler)(NSString *) in progressHandlers) handler(@"Scan complete");
        for (void (^handler)(NSArray<DumAppEntry *> *, NSString *) in completionHandlers)
            handler(apps ?: @[], note ?: @"");
    });
}

- (void)performScan
{
    WQScanCancellation *cancellation;
    @synchronized (self) { cancellation = _cancellation; }
    if (cancellation.isCancelled) return;

    [self postProgress:@"Locating app containers…"];
    NSString *containersPath = @"/private/var/mobile/Containers/Data/Application";
    NSArray<NSString *> *containers = nil;
    BOOL hotdog = NO;

    // hotd0g reaches the container parent directly when its FileProvider
    // carrier is configured. That is the fast path and the one this build
    // prefers.
    if (wq_hotdog_available()) {
        [self postProgress:@"hotd0g: listing app containers…"];
        containers = wq_hotdog_list_dir(containersPath);
        hotdog = containers != nil;
    }
    if (!containers) {
        [self postProgress:@"Reading the container index…"];
        containers = wq_enumerate(containersPath, 0, cancellation, ^(int64_t done, int64_t total, NSUInteger __unused found) {
            if (total > 0) {
                NSString *status = [NSString stringWithFormat:@"Indexing filesystem… %lld%%", (long long)(done * 100 / total)];
                [self postProgress:status];
            }
        });
    }
    if (cancellation.isCancelled) return;
    if (!containers) {
        NSString *note = hotdog ? @"hotd0g could not list the app containers."
                                : [NSString stringWithFormat:@"App containers could not be listed. %@", wq_hotdog_status()];
        [self finishWithApps:@[] note:note];
        return;
    }

    if (!wq_display_names_loaded()) {
        [self postProgress:@"Reading app names…"];
        wq_load_display_names();
    }

    NSString *ownHome = [NSHomeDirectory() stringByResolvingSymlinksInPath];
    NSMutableArray<DumAppEntry *> *apps = [NSMutableArray new];
    NSUInteger index = 0;
    for (NSString *container in containers) {
        if (cancellation.isCancelled) return;
        index++;
        if ([[container stringByResolvingSymlinksInPath] isEqualToString:ownHome]) continue;
        NSString *shortName = container.lastPathComponent;
        [self postProgress:[NSString stringWithFormat:@"Opening %@ (%lu/%lu)…",
                             shortName, (unsigned long)index, (unsigned long)containers.count]];

        BOOL granted = wq_grant(container);
        NSString *bundleID = wq_container_label(container);
        NSString *name = bundleID.length ? (wq_display_name(bundleID) ?: bundleID) : shortName;
        DumAppEntry *entry = [DumAppEntry new];
        entry.name = name ?: shortName;
        entry.bundleID = bundleID ?: @"";
        entry.containerPath = container;
        entry.hasAccess = granted;
        entry.icon = entry.bundleID.length ? wq_app_icon(entry.bundleID) : nil;
        entry.bytes = 0;
        entry.sizeKnown = NO;

        if (granted) {
            unsigned long long bytes = 0;
            WQMeasureResult result = wq_measure_tree(container, cancellation, &bytes);
            if (result == WQMeasureResultCancelled) return;
            entry.bytes = bytes;
            entry.sizeKnown = result == WQMeasureResultKnown;
        }
        [apps addObject:entry];
    }

    [apps sortUsingComparator:^NSComparisonResult(DumAppEntry *a, DumAppEntry *b) {
        if (a.bytes > b.bytes) return NSOrderedAscending;
        if (a.bytes < b.bytes) return NSOrderedDescending;
        return [a.name localizedCaseInsensitiveCompare:b.name];
    }];

    NSString *note = @"";
    if (!containers.count) note = @"No app containers were found.";
    else if (!wq_hotdog_available() && !wq_worse_query_available()) {
        note = @"hotd0g is not answering on this device.";
    } else if (hotdog) {
        note = [NSString stringWithFormat:@"%lu app containers · hotd0g direct listing", (unsigned long)apps.count];
    }
    [self finishWithApps:apps note:note];
}

@end
