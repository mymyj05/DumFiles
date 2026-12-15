//
//  WQScopeLab.m
//  Dum Files
//
//  A reversible read/write probe. It asks the configured escape (hotd0g
//  first, worse_query as fallback) for a sandbox extension, lists or reads
//  the target, creates one uniquely named temporary file, reads it back and
//  unlinks it. Existing files are never touched.
//

#import "WQScopeLab.h"
#import "DumDesign.h"
#import "WQAccess.h"
#import "WQHotdog.h"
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

@interface WQScopeLabViewController () <UITextFieldDelegate>
- (void)buildHeader;
- (void)buildTarget;
- (void)buildResults;
- (void)refreshRoute;
- (void)updateRunButton;
- (void)pathChanged;
- (void)runTest;
- (void)showResults:(NSArray<WQScopeResult *> *)results;
- (UIView *)rowForResult:(WQScopeResult *)result;
- (UIButton *)pillButton:(NSString *)title tone:(UIColor *)tone action:(UIAction *)action;
- (void)setPath:(NSString *)path;
@end

@implementation WQScopeLabViewController {
    UIScrollView *_scroll;
    UIStackView *_stack;
    UITextField *_pathField;
    UIButton *_runButton;
    UILabel *_summaryLabel;
    UILabel *_routeLabel;
    UIStackView *_resultsStack;
    UIActivityIndicatorView *_spinner;
    BOOL _running;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;

    DumAuroraView *aurora = [[DumAuroraView alloc] initWithFrame:CGRectZero];
    [self.view addSubview:aurora];
    [NSLayoutConstraint activateConstraints:@[
        [aurora.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [aurora.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [aurora.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [aurora.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];

    _scroll = [[UIScrollView alloc] initWithFrame:CGRectZero];
    _scroll.translatesAutoresizingMaskIntoConstraints = NO;
    _scroll.alwaysBounceVertical = YES;
    _scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:_scroll];
    _stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    _stack.translatesAutoresizingMaskIntoConstraints = NO;
    _stack.axis = UILayoutConstraintAxisVertical;
    _stack.alignment = UIStackViewAlignmentFill;
    _stack.spacing = 16;
    [_scroll addSubview:_stack];
    [NSLayoutConstraint activateConstraints:@[
        [_scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [_scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_stack.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor constant:10],
        [_stack.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor constant:-110],
        [_stack.leadingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.leadingAnchor constant:16],
        [_stack.trailingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.trailingAnchor constant:-16],
    ]];

    [self buildHeader];
    [self buildTarget];
    [self buildResults];

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *group = wq_app_group();
        NSURL *url = group.length ? [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:group] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *start = url.path ?: NSHomeDirectory();
            _pathField.text = start;
            [self updateRunButton];
        });
    });
    [self refreshRoute];
}

- (void)buildHeader
{
    UIStackView *titleStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    titleStack.axis = UILayoutConstraintAxisVertical;
    titleStack.spacing = 5;
    [titleStack addArrangedSubview:DumMicro(@"SCOPE // PROBE")];
    UILabel *title = DumLabel(WQLocalizedNullable(@"Read / Write Scope Lab"), DumDisplay(30.0, UIFontWeightBold), DumText());
    title.numberOfLines = 2;
    [titleStack addArrangedSubview:title];
    [titleStack addArrangedSubview:DumLabel(@"hotd0g extension → list → write → read back → unlink",
                                            DumMono(9.2, UIFontWeightMedium), DumTextDim())];
    [_stack addArrangedSubview:titleStack];

    DumGlassView *signal = [[DumGlassView alloc] initWithRadius:20];
    _routeLabel = DumLabel(@"", DumMono(9.2, UIFontWeightMedium), DumTextDim());
    _routeLabel.numberOfLines = 2;
    _routeLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [_routeLabel.widthAnchor constraintGreaterThanOrEqualToConstant:0].active = YES;
    [_routeLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *signalRow = [[UIStackView alloc] initWithArrangedSubviews:@[DumMicro(@"LINK"), _routeLabel]];
    signalRow.axis = UILayoutConstraintAxisHorizontal;
    signalRow.alignment = UIStackViewAlignmentCenter;
    signalRow.spacing = 10;
    signalRow.translatesAutoresizingMaskIntoConstraints = NO;
    [signal.contentView addSubview:signalRow];
    [NSLayoutConstraint activateConstraints:@[
        [signalRow.topAnchor constraintEqualToAnchor:signal.contentView.topAnchor constant:10],
        [signalRow.bottomAnchor constraintEqualToAnchor:signal.contentView.bottomAnchor constant:-10],
        [signalRow.leadingAnchor constraintEqualToAnchor:signal.contentView.leadingAnchor constant:14],
        [signalRow.trailingAnchor constraintEqualToAnchor:signal.contentView.trailingAnchor constant:-14],
    ]];
    [_stack addArrangedSubview:signal];
}

- (void)buildTarget
{
    DumGlassView *card = [[DumGlassView alloc] initWithRadius:28];
    UIStackView *content = [[UIStackView alloc] initWithFrame:CGRectZero];
    content.axis = UILayoutConstraintAxisVertical;
    content.spacing = 10;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [content addArrangedSubview:DumMicro(@"TARGET // PATH")];

    _pathField = [UITextField new];
    _pathField.translatesAutoresizingMaskIntoConstraints = NO;
    _pathField.backgroundColor = [DumSurface() colorWithAlphaComponent:0.62];
    _pathField.layer.cornerRadius = 15;
    _pathField.layer.cornerCurve = kCACornerCurveContinuous;
    _pathField.layer.borderColor = DumStroke().CGColor;
    _pathField.layer.borderWidth = 0.8;
    _pathField.textColor = DumText();
    _pathField.tintColor = DumMint();
    _pathField.font = DumMono(11.0, UIFontWeightMedium);
    _pathField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _pathField.autocorrectionType = UITextAutocorrectionTypeNo;
    _pathField.spellCheckingType = UITextSpellCheckingTypeNo;
    _pathField.clearButtonMode = UITextFieldViewModeWhileEditing;
    _pathField.returnKeyType = UIReturnKeyGo;
    _pathField.delegate = self;
    UIView *pad = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 1)];
    _pathField.leftView = pad;
    _pathField.leftViewMode = UITextFieldViewModeAlways;
    _pathField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"/private/var/mobile/Containers/…" attributes:@{
        NSFontAttributeName: DumMono(10.5, UIFontWeightMedium),
        NSForegroundColorAttributeName: [DumTextDim() colorWithAlphaComponent:0.7],
    }];
    [_pathField addTarget:self action:@selector(pathChanged) forControlEvents:UIControlEventEditingChanged];
    [_pathField.heightAnchor constraintEqualToConstant:44].active = YES;
    [content addArrangedSubview:_pathField];

    UIStackView *presets = [[UIStackView alloc] initWithFrame:CGRectZero];
    presets.axis = UILayoutConstraintAxisHorizontal;
    presets.spacing = 8;
    presets.distribution = UIStackViewDistributionFillEqually;
    UIButton *sandbox = [self pillButton:@"Sandbox" tone:DumIon() action:[UIAction actionWithHandler:^(UIAction *__unused a) {
        [self setPath:NSHomeDirectory()];
    }]];
    UIButton *group = [self pillButton:@"App Group" tone:DumViolet() action:[UIAction actionWithHandler:^(UIAction *__unused a) {
        NSString *g = wq_app_group();
        NSString *p = g.length ? [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:g].path : nil;
        if (p.length) [self setPath:p];
    }]];
    UIButton *clear = [self pillButton:@"Clear" tone:DumTextDim() action:[UIAction actionWithHandler:^(UIAction *__unused a) {
        [self setPath:@""];
    }]];
    [presets addArrangedSubview:sandbox];
    [presets addArrangedSubview:group];
    [presets addArrangedSubview:clear];
    [content addArrangedSubview:presets];

    UIButtonConfiguration *runCfg = [UIButtonConfiguration filledButtonConfiguration];
    runCfg.title = WQLocalizedNullable(@"Run Scope Test");
    runCfg.image = [UIImage systemImageNamed:@"play.fill"];
    runCfg.imagePadding = 6;
    runCfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    runCfg.baseBackgroundColor = DumMint();
    runCfg.baseForegroundColor = DumInk();
    _runButton = [UIButton buttonWithConfiguration:runCfg primaryAction:nil];
    [_runButton addTarget:self action:@selector(runTest) forControlEvents:UIControlEventTouchUpInside];
    [_runButton.heightAnchor constraintEqualToConstant:48].active = YES;
    [content addArrangedSubview:_runButton];

    _summaryLabel = DumLabel(WQLocalizedNullable(@"Each run creates one temporary file, reads it back and removes it. The result below is a snapshot of the current sandbox scope."),
                            DumMono(9.0, UIFontWeightMedium), DumTextDim());
    _summaryLabel.numberOfLines = 0;
    [content addArrangedSubview:_summaryLabel];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.translatesAutoresizingMaskIntoConstraints = NO;
    _spinner.hidesWhenStopped = YES;
    _spinner.color = DumMint();
    [card.contentView addSubview:content];
    [card.contentView addSubview:_spinner];
    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:card.contentView.topAnchor constant:16],
        [content.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor constant:-16],
        [content.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor constant:16],
        [content.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor constant:-16],
        [_spinner.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor constant:-16],
        [_spinner.topAnchor constraintEqualToAnchor:card.contentView.topAnchor constant:16],
    ]];
    [_stack addArrangedSubview:card];
}

- (void)buildResults
{
    DumGlassView *card = [[DumGlassView alloc] initWithRadius:28];
    _resultsStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    _resultsStack.axis = UILayoutConstraintAxisVertical;
    _resultsStack.spacing = 12;
    _resultsStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_resultsStack addArrangedSubview:DumMicro(@"RESULT // PROBE")];
    [_resultsStack addArrangedSubview:DumLabel(WQLocalizedNullable(@"No probe has run yet."), DumMono(9.5, UIFontWeightMedium), DumTextDim())];
    [card.contentView addSubview:_resultsStack];
    [NSLayoutConstraint activateConstraints:@[
        [_resultsStack.topAnchor constraintEqualToAnchor:card.contentView.topAnchor constant:16],
        [_resultsStack.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor constant:-16],
        [_resultsStack.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor constant:16],
        [_resultsStack.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor constant:-16],
    ]];
    [_stack addArrangedSubview:card];
}

- (UIButton *)pillButton:(NSString *)title tone:(UIColor *)tone action:(UIAction *)action
{
    UIButtonConfiguration *cfg = [UIButtonConfiguration plainButtonConfiguration];
    cfg.title = title;
    cfg.contentInsets = NSDirectionalEdgeInsetsMake(8, 8, 8, 8);
    cfg.baseForegroundColor = tone;
    cfg.background.backgroundColor = [tone colorWithAlphaComponent:0.12];
    cfg.background.cornerRadius = 15;
    cfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary<NSAttributedStringKey, id> *out = [incoming mutableCopy];
        out[NSFontAttributeName] = DumMono(9.5, UIFontWeightSemibold);
        return out;
    };
    return [UIButton buttonWithConfiguration:cfg primaryAction:action];
}

- (void)refreshRoute
{
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *group = wq_app_group();
        BOOL hotdog = wq_hotdog_available();
        BOOL worse = wq_worse_query_available();
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) strongSelf = weakSelf;
            if (!strongSelf) return;
            if (hotdog) strongSelf->_routeLabel.text = [NSString stringWithFormat:@"hotd0g preferred · %@", group.length ? group : @"no app group"];
            else if (worse) strongSelf->_routeLabel.text = @"worse_query fallback";
            else strongSelf->_routeLabel.text = @"no sandbox route";
        });
    });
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
    _runButton.alpha = _runButton.enabled ? 1.0 : 0.45;
}

- (BOOL)textFieldShouldReturn:(UITextField *)__unused textField
{
    [self runTest];
    return NO;
}

- (BOOL)pathIsInsideMobileContainers:(NSString *)path
{
    NSArray<NSString *> *roots = @[@"/private/var/mobile", @"/private/var/containers", @"/var/mobile", @"/var/containers"];
    NSString *standard = path.stringByStandardizingPath;
    for (NSString *root in roots)
        if ([standard isEqualToString:root] || [standard hasPrefix:[root stringByAppendingString:@"/"]]) return YES;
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
    [self updateRunButton];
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

- (WQScopeResult *)pass:(NSString *)title detail:(NSString *)detail { return [self result:title detail:detail state:WQScopeStatePass]; }
- (WQScopeResult *)fail:(NSString *)title detail:(NSString *)detail { return [self result:title detail:detail state:WQScopeStateFail]; }
- (WQScopeResult *)skip:(NSString *)title detail:(NSString *)detail { return [self result:title detail:detail state:WQScopeStateSkip]; }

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
                                detail:[NSString stringWithFormat:@"%@: %@", WQLocalizedNullable(@"Cannot stat the path"), [self describeError:nil number:statErrno]]]];
        return results;
    }
    [results addObject:[self pass:WQLocalizedNullable(@"Target")
                            detail:[NSString stringWithFormat:@"%@%@ · %lld B", target, isDirectory ? @" · 📁" : (isRegular ? @" · 📄" : @""), (long long)st.st_size]]];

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
                                    detail:[NSString stringWithFormat:@"%lu %@ · %@", (unsigned long)entries.count, WQLocalizedNullable(@"items"), preview]]];
        } else {
            [results addObject:[self fail:WQLocalizedNullable(@"Read directory") detail:[self describeError:error number:errno]]];
        }
    } else if (isRegular) {
        error = nil;
        NSData *data = wq_read(target, 4096, &error);
        if (data) [results addObject:[self pass:WQLocalizedNullable(@"Read file") detail:[NSString stringWithFormat:@"%lu B", (unsigned long)data.length]]];
        else [results addObject:[self fail:WQLocalizedNullable(@"Read file") detail:[self describeError:error number:errno]]];
    } else {
        [results addObject:[self skip:WQLocalizedNullable(@"Read target") detail:WQLocalizedNullable(@"Target is neither a regular file nor a directory.")]];
    }

    NSString *probeDir = isDirectory ? target : target.stringByDeletingLastPathComponent;
    NSString *probeName = [NSString stringWithFormat:@"dumfiles-scope-%d-%@.tmp", getpid(), [NSUUID UUID].UUIDString];
    NSString *probePath = [probeDir stringByAppendingPathComponent:probeName];
    NSData *payload = [@"Dum Files scope probe: hotd0g / worse_query read/write OK\n" dataUsingEncoding:NSUTF8StringEncoding];

    error = nil;
    BOOL created = wq_create_file(probePath, payload, &error);
    if (!created) {
        [results addObject:[self fail:WQLocalizedNullable(@"Write") detail:[self describeError:error number:errno]]];
    } else {
        [results addObject:[self pass:WQLocalizedNullable(@"Write") detail:[NSString stringWithFormat:@"%@ (%lu B)", probeName, (unsigned long)payload.length]]];
        error = nil;
        NSData *readback = wq_read(probePath, 1024, &error);
        if (readback && [readback isEqualToData:payload])
            [results addObject:[self pass:WQLocalizedNullable(@"Read back") detail:WQLocalizedNullable(@"The temporary file matches the probe payload.")]];
        else
            [results addObject:[self fail:WQLocalizedNullable(@"Read back") detail:readback ? WQLocalizedNullable(@"The read-back bytes did not match.") : [self describeError:error number:errno]]];
        BOOL removed = unlink(probePath.fileSystemRepresentation) == 0;
        if (removed)
            [results addObject:[self pass:WQLocalizedNullable(@"Cleanup") detail:WQLocalizedNullable(@"The temporary file was removed.")]];
        else
            [results addObject:[self fail:WQLocalizedNullable(@"Cleanup") detail:[NSString stringWithFormat:@"%@ — %@", WQLocalizedNullable(@"Remove this file manually:"), probePath]]];
    }
    return results;
}

- (void)showResults:(NSArray<WQScopeResult *> *)results
{
    for (UIView *view in _resultsStack.arrangedSubviews) {
        [_resultsStack removeArrangedSubview:view];
        [view removeFromSuperview];
    }
    [_resultsStack addArrangedSubview:DumMicro(@"RESULT // PROBE")];
    NSUInteger passes = 0, fails = 0;
    for (WQScopeResult *result in results) {
        if (result.state == WQScopeStatePass) passes++;
        else if (result.state == WQScopeStateFail) fails++;
        [_resultsStack addArrangedSubview:[self rowForResult:result]];
    }
    NSString *summary;
    if (fails == 0) summary = [NSString stringWithFormat:@"%@ · %lu %@", WQLocalizedNullable(@"All checks passed"), (unsigned long)passes, WQLocalizedNullable(@"passed")];
    else summary = [NSString stringWithFormat:@"%@ · %lu %@ · %lu %@", WQLocalizedNullable(@"Scope probe finished"), (unsigned long)passes, WQLocalizedNullable(@"passed"), (unsigned long)fails, WQLocalizedNullable(@"failed")];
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
                    : result.state == WQScopeStateSkip ? @"minus.circle.fill" : @"info.circle.fill";
    UIColor *color = result.state == WQScopeStatePass ? DumMint()
                  : result.state == WQScopeStateFail ? [UIColor colorWithRed:1.0 green:0.36 blue:0.42 alpha:1.0]
                  : DumTextDim();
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
    [text addArrangedSubview:DumLabel(result.title, DumDisplay(13.5, UIFontWeightSemibold), DumText())];
    [text addArrangedSubview:DumLabel(result.detail, DumMono(9.0, UIFontWeightMedium), DumTextDim())];
    [row addArrangedSubview:icon];
    [row addArrangedSubview:text];
    [text setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    return row;
}

@end
