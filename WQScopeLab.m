//
//  WQScopeLab.m
//  Dum Files
//
//  The Scope Lab runs a deliberately small, reversible probe against a path:
//  it asks worse_query for a sandbox extension, lists or reads the target,
//  creates one uniquely named temporary file, reads it back, and removes it.
//  Nothing already at the target is modified.
//

#import "WQScopeLab.h"
#import "WQAccess.h"
#import "WQDumUI.h"
#import "WQLocalization.h"

#import <errno.h>
#import <string.h>
#import <sys/stat.h>
#import <unistd.h>

typedef NS_ENUM(NSInteger, WQScopeState) {
    WQScopeStateInfo = 0,
    WQScopeStatePass,
    WQScopeStateFail,
    WQScopeStateSkip,
};

@interface WQScopeResult : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *detail;
@property (nonatomic, assign) WQScopeState state;
@end

@implementation WQScopeResult
@end

#pragma mark - Glass card

@interface WQScopeGlassView : UIView
@property (nonatomic, readonly) UIView *contentView;
- (instancetype)initWithRadius:(CGFloat)radius;
@end

@implementation WQScopeGlassView {
    UIVisualEffectView *_effect;
}

- (instancetype)initWithRadius:(CGFloat)radius
{
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.layer.cornerRadius = radius;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.clipsToBounds = YES;
    self.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.06];

    _effect = [[UIVisualEffectView alloc] initWithEffect:WQDumGlassEffect()];
    _effect.translatesAutoresizingMaskIntoConstraints = NO;
    _effect.userInteractionEnabled = NO;
    [self addSubview:_effect];

    _contentView = [UIView new];
    _contentView.translatesAutoresizingMaskIntoConstraints = NO;
    _contentView.backgroundColor = UIColor.clearColor;
    [self addSubview:_contentView];

    [NSLayoutConstraint activateConstraints:@[
        [_effect.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_effect.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_effect.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_effect.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_contentView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_contentView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_contentView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_contentView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
    ]];
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat scale = self.traitCollection.displayScale > 0 ? self.traitCollection.displayScale : 3.0;
    self.layer.borderWidth = 1.0 / scale;
    self.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.20].CGColor;
}

@end

#pragma mark - Scope Lab

@interface WQScopeLabViewController () <UITextFieldDelegate>
@end

@implementation WQScopeLabViewController {
    UIScrollView *_scroll;
    UIStackView *_stack;
    UITextField *_pathField;
    UIButton *_runButton;
    UIActivityIndicatorView *_spinner;
    UILabel *_summaryLabel;
    UIStackView *_resultsStack;
    NSArray<WQScopeResult *> *_lastResults;
    BOOL _running;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = WQLocalizedNullable(@"Scope Lab");
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    _scroll = [[UIScrollView alloc] initWithFrame:CGRectZero];
    _scroll.translatesAutoresizingMaskIntoConstraints = NO;
    _scroll.alwaysBounceVertical = YES;
    _scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:_scroll];

    _stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    _stack.translatesAutoresizingMaskIntoConstraints = NO;
    _stack.axis = UILayoutConstraintAxisVertical;
    _stack.alignment = UIStackViewAlignmentFill;
    _stack.spacing = 14;
    [_scroll addSubview:_stack];

    [NSLayoutConstraint activateConstraints:@[
        [_scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_stack.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor constant:16],
        [_stack.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [_stack.leadingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.leadingAnchor constant:16],
        [_stack.trailingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.trailingAnchor constant:-16],
    ]];

    [self buildHero];
    [self buildTargetCard];
    [self buildResultsCard];

    NSString *group = wq_app_group();
    NSString *container = nil;
    if (group.length)
        container = [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:group].path;
    _pathField.text = container.length ? container : NSHomeDirectory();
    [self updateRunButton];
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    _scroll.contentInset = UIEdgeInsetsMake(0, 0, 24, 0);
}

- (UILabel *)label:(NSString *)text font:(UIFont *)font color:(UIColor *)color
{
    UILabel *label = [UILabel new];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = text;
    label.numberOfLines = 0;
    label.font = font;
    label.textColor = color;
    label.adjustsFontForContentSizeCategory = YES;
    return label;
}

- (UIButton *)buttonWithTitle:(NSString *)title image:(NSString *)symbol primary:(BOOL)primary
{
    UIButtonConfiguration *cfg = primary ? [UIButtonConfiguration filledButtonConfiguration]
                                         : [UIButtonConfiguration tintedButtonConfiguration];
    cfg.title = title;
    if (symbol.length) {
        cfg.image = [UIImage systemImageNamed:symbol];
        cfg.imagePadding = 6;
    }
    cfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    cfg.buttonSize = UIButtonConfigurationSizeMedium;
    UIButton *button = [UIButton buttonWithConfiguration:cfg primaryAction:nil];
    if (primary) button.tintColor = WQDumAccentColor();
    return button;
}

- (void)buildHero
{
    WQScopeGlassView *glass = [[WQScopeGlassView alloc] initWithRadius:28];
    UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 14;
    row.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *tile = [UIView new];
    tile.translatesAutoresizingMaskIntoConstraints = NO;
    tile.layer.cornerRadius = 18;
    tile.layer.cornerCurve = kCACornerCurveContinuous;
    tile.backgroundColor = [WQDumAccentColor() colorWithAlphaComponent:0.20];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checklist"]];
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.tintColor = WQDumAccentColor();
    [tile addSubview:icon];
    [NSLayoutConstraint activateConstraints:@[
        [tile.widthAnchor constraintEqualToConstant:62],
        [tile.heightAnchor constraintEqualToConstant:62],
        [icon.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
        [icon.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],
        [icon.widthAnchor constraintEqualToConstant:30],
        [icon.heightAnchor constraintEqualToConstant:30],
    ]];

    UIStackView *text = [[UIStackView alloc] initWithFrame:CGRectZero];
    text.axis = UILayoutConstraintAxisVertical;
    text.spacing = 4;
    [text addArrangedSubview:[self label:@"Read / Write Scope Lab"
                                    font:[UIFont preferredFontForTextStyle:UIFontTextStyleTitle3]
                                   color:UIColor.labelColor]];
    [text addArrangedSubview:[self label:@"Ask worse_query for an extension, then verify listing, reading, writing and cleanup without touching existing files."
                                    font:[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]
                                   color:UIColor.secondaryLabelColor]];

    [row addArrangedSubview:tile];
    [row addArrangedSubview:text];
    [text setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [glass.contentView addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor constant:16],
        [row.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor constant:-16],
        [row.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor constant:16],
        [row.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor constant:-16],
    ]];
    [_stack addArrangedSubview:glass];
}

- (void)buildTargetCard
{
    WQScopeGlassView *glass = [[WQScopeGlassView alloc] initWithRadius:24];
    UIStackView *content = [[UIStackView alloc] initWithFrame:CGRectZero];
    content.axis = UILayoutConstraintAxisVertical;
    content.spacing = 10;
    content.translatesAutoresizingMaskIntoConstraints = NO;

    [content addArrangedSubview:[self label:WQLocalizedNullable(@"Target path")
                                       font:[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline]
                                      color:UIColor.labelColor]];

    _pathField = [[UITextField alloc] initWithFrame:CGRectZero];
    _pathField.translatesAutoresizingMaskIntoConstraints = NO;
    _pathField.borderStyle = UITextBorderStyleRoundedRect;
    _pathField.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.10];
    _pathField.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular];
    _pathField.textColor = UIColor.labelColor;
    _pathField.tintColor = WQDumAccentColor();
    _pathField.placeholder = @"/private/var/mobile/Containers/Data/Application/…";
    _pathField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _pathField.autocorrectionType = UITextAutocorrectionTypeNo;
    _pathField.spellCheckingType = UITextSpellCheckingTypeNo;
    _pathField.returnKeyType = UIReturnKeyGo;
    _pathField.clearButtonMode = UITextFieldViewModeWhileEditing;
    _pathField.delegate = self;
    [_pathField addTarget:self action:@selector(pathChanged) forControlEvents:UIControlEventEditingChanged];
    [content addArrangedSubview:_pathField];

    UIStackView *presets = [[UIStackView alloc] initWithFrame:CGRectZero];
    presets.axis = UILayoutConstraintAxisHorizontal;
    presets.spacing = 8;
    presets.distribution = UIStackViewDistributionFillEqually;

    UIButton *sandbox = [self buttonWithTitle:WQLocalizedNullable(@"Sandbox") image:@"" primary:NO];
    [sandbox addAction:[UIAction actionWithHandler:^(UIAction *__unused action) {
        [self setPath:NSHomeDirectory()];
    }] forControlEvents:UIControlEventTouchUpInside];
    UIButton *group = [self buttonWithTitle:WQLocalizedNullable(@"App Group") image:@"" primary:NO];
    [group addAction:[UIAction actionWithHandler:^(UIAction *__unused action) {
        NSString *g = wq_app_group();
        NSString *url = g.length ? [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:g].path : nil;
        if (url.length) [self setPath:url];
    }] forControlEvents:UIControlEventTouchUpInside];
    UIButton *clear = [self buttonWithTitle:WQLocalizedNullable(@"Clear") image:@"" primary:NO];
    [clear addAction:[UIAction actionWithHandler:^(UIAction *__unused action) {
        [self setPath:@""];
    }] forControlEvents:UIControlEventTouchUpInside];
    [presets addArrangedSubview:sandbox];
    [presets addArrangedSubview:group];
    [presets addArrangedSubview:clear];
    [content addArrangedSubview:presets];

    _runButton = [self buttonWithTitle:WQLocalizedNullable(@"Run Scope Test") image:@"play.fill" primary:YES];
    [_runButton addAction:[UIAction actionWithHandler:^(UIAction *__unused action) {
        [self runTest];
    }] forControlEvents:UIControlEventTouchUpInside];
    [content addArrangedSubview:_runButton];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.hidesWhenStopped = YES;
    _spinner.color = WQDumAccentColor();
    _spinner.translatesAutoresizingMaskIntoConstraints = NO;

    _summaryLabel = [self label:WQLocalizedNullable(@"Each run creates one temporary file, reads it back and removes it. The result below is a snapshot of the current sandbox scope.")
                            font:[UIFont preferredFontForTextStyle:UIFontTextStyleCaption1]
                           color:UIColor.secondaryLabelColor];
    [content addArrangedSubview:_summaryLabel];

    [glass.contentView addSubview:content];
    [glass.contentView addSubview:_spinner];
    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor constant:16],
        [content.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor constant:-16],
        [content.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor constant:16],
        [content.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor constant:-16],
        [_spinner.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor constant:-18],
        [_spinner.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor constant:18],
    ]];
    [_stack addArrangedSubview:glass];
}

- (void)buildResultsCard
{
    WQScopeGlassView *glass = [[WQScopeGlassView alloc] initWithRadius:24];
    _resultsStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    _resultsStack.axis = UILayoutConstraintAxisVertical;
    _resultsStack.spacing = 12;
    _resultsStack.translatesAutoresizingMaskIntoConstraints = NO;

    [_resultsStack addArrangedSubview:[self label:WQLocalizedNullable(@"Results")
                                              font:[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline]
                                             color:UIColor.labelColor]];
    [_resultsStack addArrangedSubview:[self label:WQLocalizedNullable(@"No probe has run yet.")
                                              font:[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline]
                                             color:UIColor.secondaryLabelColor]];

    [glass.contentView addSubview:_resultsStack];
    [NSLayoutConstraint activateConstraints:@[
        [_resultsStack.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor constant:16],
        [_resultsStack.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor constant:-16],
        [_resultsStack.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor constant:16],
        [_resultsStack.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor constant:-16],
    ]];
    [_stack addArrangedSubview:glass];
}

- (void)setPath:(NSString *)path
{
    _pathField.text = path;
    [self updateRunButton];
}

- (void)pathChanged
{
    [self updateRunButton];
}

- (void)updateRunButton
{
    NSString *path = [_pathField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    _runButton.enabled = !_running && [path hasPrefix:@"/"];
}

- (BOOL)textFieldShouldReturn:(UITextField *)__unused textField
{
    [self runTest];
    return NO;
}

- (BOOL)pathIsInsideMobileContainers:(NSString *)path
{
    // Keep the write probe inside the trees the escape is documented to reach.
    NSArray<NSString *> *roots = @[
        @"/private/var/mobile",
        @"/private/var/containers",
        @"/var/mobile",
        @"/var/containers",
    ];
    NSString *standard = path.stringByStandardizingPath;
    for (NSString *root in roots) {
        if ([standard isEqualToString:root] || [standard hasPrefix:[root stringByAppendingString:@"/"]])
            return YES;
    }
    return NO;
}

- (NSString *)describeError:(NSString *)error number:(int)number
{
    if (error.length) return error;
    return [NSString stringWithFormat:@"errno=%d (%s)", number, strerror(number)];
}

- (void)runTest
{
    if (_running) return;
    NSString *path = [_pathField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (![path hasPrefix:@"/"]) {
        [self showResults:@[[self result:@"Target" detail:WQLocalizedNullable(@"Enter an absolute path first.") state:WQScopeStateFail]]];
        return;
    }
    path = path.stringByStandardizingPath;
    if (![self pathIsInsideMobileContainers:path]) {
        [self showResults:@[[self result:@"Target" detail:WQLocalizedNullable(@"The write probe is limited to /private/var/mobile and /private/var/containers.") state:WQScopeStateSkip]]];
        return;
    }

    _running = YES;
    _runButton.enabled = NO;
    [_spinner startAnimating];
    _summaryLabel.text = WQLocalizedNullable(@"Probing the extension, the target, and a temporary file…");
    [_pathField resignFirstResponder];

    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray<WQScopeResult *> *results = [self performProbe:path];
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf->_running = NO;
            [strongSelf->_spinner stopAnimating];
            [strongSelf showResults:results];
        });
    });
}

- (WQScopeResult *)result:(NSString *)title detail:(NSString *)detail state:(WQScopeState)state
{
    WQScopeResult *result = [WQScopeResult new];
    result.title = title;
    result.detail = detail ?: @"";
    result.state = state;
    return result;
}

- (WQScopeResult *)pass:(NSString *)title detail:(NSString *)detail
{
    return [self result:title detail:detail state:WQScopeStatePass];
}

- (WQScopeResult *)fail:(NSString *)title detail:(NSString *)detail
{
    return [self result:title detail:detail state:WQScopeStateFail];
}

- (WQScopeResult *)skip:(NSString *)title detail:(NSString *)detail
{
    return [self result:title detail:detail state:WQScopeStateSkip];
}

- (NSArray<WQScopeResult *> *)performProbe:(NSString *)target
{
    NSMutableArray<WQScopeResult *> *results = [NSMutableArray new];
    NSString *error = nil;
    struct stat st;
    BOOL statOK = wq_stat(target, &st);
    int statErrno = errno;
    BOOL isDirectory = statOK && S_ISDIR(st.st_mode);
    BOOL isRegular = statOK && S_ISREG(st.st_mode);

    if (!statOK) {
        [results addObject:[self fail:WQLocalizedNullable(@"Target")
                                detail:[NSString stringWithFormat:@"%@: %@",
                                        WQLocalizedNullable(@"Cannot stat the path"), [self describeError:nil number:statErrno]]]];
        return results;
    }
    [results addObject:[self pass:WQLocalizedNullable(@"Target")
                            detail:[NSString stringWithFormat:@"%@%@ · %lld B",
                                    target, isDirectory ? @" · 📁" : (isRegular ? @" · 📄" : @""),
                                    (long long)st.st_size]]];

    // The grant is what makes the target reachable when the plain call is
    // refused. It is cached and also repaired by WQAccess on a bad cache.
    BOOL granted = wq_grant(target);
    if (!granted) wq_grant(target.stringByDeletingLastPathComponent);
    [results addObject:[self pass:WQLocalizedNullable(@"Sandbox extension")
                            detail:granted ? WQLocalizedNullable(@"worse_query / hotd0g grant acquired")
                                           : WQLocalizedNullable(@"Parent grant attempted; continuing with direct access")]];

    if (isDirectory) {
        error = nil;
        NSArray<NSString *> *entries = wq_list(target, &error);
        if (entries) {
            NSArray<NSString *> *sample = [entries sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
            NSString *preview = sample.count ? [[sample subarrayWithRange:NSMakeRange(0, MIN(sample.count, (NSUInteger)5))] componentsJoinedByString:@", "] : @"(empty)";
            [results addObject:[self pass:WQLocalizedNullable(@"Read directory")
                                    detail:[NSString stringWithFormat:@"%lu %@ · %@",
                                            (unsigned long)entries.count, WQLocalizedNullable(@"items"), preview]]];
        } else {
            [results addObject:[self fail:WQLocalizedNullable(@"Read directory")
                                    detail:[self describeError:error number:errno]]];
        }
    } else if (isRegular) {
        error = nil;
        NSData *data = wq_read(target, 4096, &error);
        if (data) {
            [results addObject:[self pass:WQLocalizedNullable(@"Read file")
                                    detail:[NSString stringWithFormat:@"%lu B", (unsigned long)data.length]]];
        } else {
            [results addObject:[self fail:WQLocalizedNullable(@"Read file")
                                    detail:[self describeError:error number:errno]]];
        }
    } else {
        [results addObject:[self skip:WQLocalizedNullable(@"Read target")
                                detail:WQLocalizedNullable(@"Target is neither a regular file nor a directory.")]];
    }

    NSString *probeDir = isDirectory ? target : target.stringByDeletingLastPathComponent;
    NSString *probeName = [NSString stringWithFormat:@"dumfiles-scope-%d-%@.tmp", getpid(), [NSUUID UUID].UUIDString];
    NSString *probePath = [probeDir stringByAppendingPathComponent:probeName];
    NSData *payload = [@"Dum Files scope probe: read/write OK\n" dataUsingEncoding:NSUTF8StringEncoding];

    error = nil;
    BOOL created = wq_create_file(probePath, payload, &error);
    if (!created) {
        [results addObject:[self fail:WQLocalizedNullable(@"Write")
                                detail:[self describeError:error number:errno]]];
    } else {
        [results addObject:[self pass:WQLocalizedNullable(@"Write")
                                detail:[NSString stringWithFormat:@"%@ (%lu B)",
                                        probeName, (unsigned long)payload.length]]];
        error = nil;
        NSData *readback = wq_read(probePath, 1024, &error);
        if (readback && [readback isEqualToData:payload]) {
            [results addObject:[self pass:WQLocalizedNullable(@"Read back")
                                    detail:WQLocalizedNullable(@"The temporary file matches the probe payload.")]];
        } else {
            [results addObject:[self fail:WQLocalizedNullable(@"Read back")
                                    detail:readback ? WQLocalizedNullable(@"The read-back bytes did not match.")
                                                    : [self describeError:error number:errno]]];
        }
        error = nil;
        // unlink, not wq_delete: a probe file must not create a permanent
        // backup entry in the app's backup store.
        BOOL removed = unlink(probePath.fileSystemRepresentation) == 0;
        if (removed) {
            [results addObject:[self pass:WQLocalizedNullable(@"Cleanup")
                                    detail:WQLocalizedNullable(@"The temporary file was removed.")]];
        } else {
            [results addObject:[self fail:WQLocalizedNullable(@"Cleanup")
                                    detail:[NSString stringWithFormat:@"%@ — %@",
                                            WQLocalizedNullable(@"Remove this file manually:"), probePath]]];
        }
    }
    return results;
}

- (void)showResults:(NSArray<WQScopeResult *> *)results
{
    _lastResults = results;
    for (UIView *view in _resultsStack.arrangedSubviews) {
        [_resultsStack removeArrangedSubview:view];
        [view removeFromSuperview];
    }
    [_resultsStack addArrangedSubview:[self label:WQLocalizedNullable(@"Results")
                                              font:[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline]
                                             color:UIColor.labelColor]];

    NSUInteger passes = 0, fails = 0;
    for (WQScopeResult *result in results) {
        if (result.state == WQScopeStatePass) passes++;
        else if (result.state == WQScopeStateFail) fails++;
        [_resultsStack addArrangedSubview:[self rowForResult:result]];
    }

    NSString *summary = fails == 0
        ? [NSString stringWithFormat:@"%@ · %lu %@", WQLocalizedNullable(@"All checks passed"), (unsigned long)passes, WQLocalizedNullable(@"passed")]
        : [NSString stringWithFormat:@"%@ · %lu %@ · %lu %@", WQLocalizedNullable(@"Scope probe finished"),
           (unsigned long)passes, WQLocalizedNullable(@"passed"), (unsigned long)fails, WQLocalizedNullable(@"failed")];
    _summaryLabel.text = summary;
    [self updateRunButton];
}

- (UIView *)rowForResult:(WQScopeResult *)result
{
    UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 10;
    row.alignment = UIStackViewAlignmentTop;

    NSString *symbol = result.state == WQScopeStatePass ? @"checkmark.circle.fill"
                    : result.state == WQScopeStateFail ? @"xmark.octagon.fill"
                    : result.state == WQScopeStateSkip ? @"minus.circle.fill"
                    : @"info.circle.fill";
    UIColor *color = result.state == WQScopeStatePass ? UIColor.systemGreenColor
                  : result.state == WQScopeStateFail ? UIColor.systemRedColor
                  : UIColor.secondaryLabelColor;
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.tintColor = color;
    icon.contentMode = UIViewContentModeScaleAspectFit;
    [NSLayoutConstraint activateConstraints:@[
        [icon.widthAnchor constraintEqualToConstant:18],
        [icon.heightAnchor constraintEqualToConstant:18],
    ]];

    UIStackView *text = [[UIStackView alloc] initWithFrame:CGRectZero];
    text.axis = UILayoutConstraintAxisVertical;
    text.spacing = 1;
    [text addArrangedSubview:[self label:result.title
                                    font:[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline]
                                   color:UIColor.labelColor]];
    [text addArrangedSubview:[self label:result.detail
                                    font:[UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular]
                                   color:UIColor.secondaryLabelColor]];

    [row addArrangedSubview:icon];
    [row addArrangedSubview:text];
    [text setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    return row;
}

@end
