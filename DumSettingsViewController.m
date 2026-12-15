//
//  DumSettingsViewController.m
//  Dum Files
//

#import "DumSettingsViewController.h"
#import "DumDesign.h"
#import "DumBridge.h"
#import "WQAccess.h"
#import "WQHotdog.h"

@interface DumSettingsViewController ()
- (UIStackView *)panelStackInGlass:(DumGlassView *)glass;
- (void)close;
- (void)chooseRoute;
- (void)copyGroup;
- (void)copyHotdogStatus;
- (void)setupCarrier;
- (void)confirmReset;
- (void)openAllSettings;
- (void)toast:(NSString *)text;
@end

static NSString *DumRouteName(WQAccessRoute route)
{
    if (route == WQAccessRoutePreferHotdog) return @"Prefer hotd0g";
    if (route == WQAccessRouteWorseQueryOnly) return @"worse_query only";
    return @"Automatic";
}

@implementation DumSettingsViewController {
    DumRowButton *_routeRow;
    DumRowButton *_groupRow;
    DumRowButton *_hotdogRow;
    UILabel *_creditLabel;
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

    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectZero];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    [self.view addSubview:scroll];
    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentFill;
    stack.spacing = 16;
    [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:10],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-100],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-16],
    ]];

    UIStackView *titleRow = [[UIStackView alloc] initWithFrame:CGRectZero];
    titleRow.axis = UILayoutConstraintAxisHorizontal;
    titleRow.alignment = UIStackViewAlignmentTop;
    titleRow.spacing = 10;
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    close.translatesAutoresizingMaskIntoConstraints = NO;
    close.tintColor = DumText();
    close.backgroundColor = [DumSurface() colorWithAlphaComponent:0.55];
    close.layer.cornerRadius = 21;
    close.layer.cornerCurve = kCACornerCurveContinuous;
    close.layer.borderColor = DumStroke().CGColor;
    close.layer.borderWidth = 0.8;
    [close setImage:[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
    [close addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    [NSLayoutConstraint activateConstraints:@[
        [close.widthAnchor constraintEqualToConstant:42],
        [close.heightAnchor constraintEqualToConstant:42],
    ]];
    [titleRow addArrangedSubview:close];
    UIStackView *titles = [[UIStackView alloc] initWithFrame:CGRectZero];
    titles.axis = UILayoutConstraintAxisVertical;
    titles.spacing = 4;
    [titles addArrangedSubview:DumMicro(@"SYSTEM // CONFIG")];
    [titles addArrangedSubview:DumLabel(@"Access &\nengine.", DumDisplay(30.0, UIFontWeightBold), DumText())];
    [titles addArrangedSubview:DumLabel(@"hotd0g-first, with a worse_query fallback.", DumMono(9.5, UIFontWeightMedium), DumTextDim())];
    [titleRow addArrangedSubview:titles];
    [titles setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [stack addArrangedSubview:titleRow];

    [stack addArrangedSubview:DumMicro(@"ACCESS")];
    DumGlassView *accessPanel = [[DumGlassView alloc] initWithRadius:24];
    UIStackView *accessRows = [self panelStackInGlass:accessPanel];

    _routeRow = [[DumRowButton alloc] initWithTitle:@"Access route"
                                           subtitle:DumRouteName(wq_access_route())
                                             symbol:@"arrow.triangle.branch"
                                               tone:DumMint()];
    [_routeRow addTarget:self action:@selector(chooseRoute) forControlEvents:UIControlEventTouchUpInside];
    [accessRows addArrangedSubview:_routeRow];

    _groupRow = [[DumRowButton alloc] initWithTitle:@"App Group"
                                           subtitle:wq_app_group() ?: @"No App Group"
                                             symbol:@"square.stack.3d.down.right"
                                               tone:DumViolet()];
    [_groupRow addTarget:self action:@selector(copyGroup) forControlEvents:UIControlEventTouchUpInside];
    [accessRows addArrangedSubview:_groupRow];

    _hotdogRow = [[DumRowButton alloc] initWithTitle:@"hotd0g status"
                                            subtitle:wq_hotdog_status() ?: @"not probed yet"
                                              symbol:@"flame.fill"
                                                tone:DumSolar()];
    [_hotdogRow addTarget:self action:@selector(copyHotdogStatus) forControlEvents:UIControlEventTouchUpInside];
    [accessRows addArrangedSubview:_hotdogRow];

    DumRowButton *carrier = [[DumRowButton alloc] initWithTitle:@"hotd0g carrier"
                                                        subtitle:@"choose a folder under On My iPhone"
                                                          symbol:@"folder.badge.gearshape"
                                                            tone:DumIon()];
    [carrier addTarget:self action:@selector(setupCarrier) forControlEvents:UIControlEventTouchUpInside];
    [accessRows addArrangedSubview:carrier];

    DumRowButton *reset = [[DumRowButton alloc] initWithTitle:@"Reset access cache"
                                                      subtitle:@"repair an interrupted token swap"
                                                        symbol:@"arrow.counterclockwise.circle"
                                                          tone:DumTextDim()];
    [reset addTarget:self action:@selector(confirmReset) forControlEvents:UIControlEventTouchUpInside];
    [accessRows addArrangedSubview:reset];
    [stack addArrangedSubview:accessPanel];

    [stack addArrangedSubview:DumMicro(@"ENGINE")];
    DumGlassView *enginePanel = [[DumGlassView alloc] initWithRadius:24];
    UIStackView *engineRows = [self panelStackInGlass:enginePanel];
    DumRowButton *all = [[DumRowButton alloc] initWithTitle:@"All settings"
                                                   subtitle:@"open the full WQ Files preference list"
                                                     symbol:@"slider.horizontal.3"
                                                       tone:DumIon()];
    [all addTarget:self action:@selector(openAllSettings) forControlEvents:UIControlEventTouchUpInside];
    [engineRows addArrangedSubview:all];
    [stack addArrangedSubview:enginePanel];

    [stack addArrangedSubview:DumMicro(@"ABOUT")];
    DumGlassView *aboutPanel = [[DumGlassView alloc] initWithRadius:24];
    _creditLabel = DumLabel(@"Dum Files 1.1.0\nhotd0g by lostfnm · worse_query by forcequitOS\nengine + safety: WQ Files by kolbicz · GPL-3.0-or-later",
                            DumMono(9.0, UIFontWeightMedium), DumTextDim());
    _creditLabel.numberOfLines = 0;
    [_creditLabel.widthAnchor constraintGreaterThanOrEqualToConstant:0].active = YES;
    UIStackView *aboutStack = [[UIStackView alloc] initWithArrangedSubviews:@[_creditLabel]];
    aboutStack.translatesAutoresizingMaskIntoConstraints = NO;
    [aboutPanel.contentView addSubview:aboutStack];
    [NSLayoutConstraint activateConstraints:@[
        [aboutStack.topAnchor constraintEqualToAnchor:aboutPanel.contentView.topAnchor constant:14],
        [aboutStack.bottomAnchor constraintEqualToAnchor:aboutPanel.contentView.bottomAnchor constant:-14],
        [aboutStack.leadingAnchor constraintEqualToAnchor:aboutPanel.contentView.leadingAnchor constant:16],
        [aboutStack.trailingAnchor constraintEqualToAnchor:aboutPanel.contentView.trailingAnchor constant:-16],
    ]];
    [stack addArrangedSubview:aboutPanel];

    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:@"WQAccessRoute"] == nil) {
        wq_set_access_route(WQAccessRoutePreferHotdog);
        _routeRow.subtitleLabel.text = DumRouteName(wq_access_route());
    }

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        (void)wq_hotdog_available();
        NSString *status = wq_hotdog_status();
        dispatch_async(dispatch_get_main_queue(), ^{
            if (status.length && self->_hotdogRow) self->_hotdogRow.subtitleLabel.text = status;
        });
    });
}

- (UIStackView *)panelStackInGlass:(DumGlassView *)glass
{
    UIStackView *rows = [[UIStackView alloc] initWithFrame:CGRectZero];
    rows.translatesAutoresizingMaskIntoConstraints = NO;
    rows.axis = UILayoutConstraintAxisVertical;
    rows.spacing = 2;
    [glass.contentView addSubview:rows];
    [NSLayoutConstraint activateConstraints:@[
        [rows.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor constant:8],
        [rows.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor constant:-8],
        [rows.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor constant:6],
        [rows.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor constant:-6],
    ]];
    return rows;
}

- (void)close
{
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)chooseRoute
{
    WQAccessRoute current = wq_access_route();
    BOOL worseAvailable = wq_worse_query_available();
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Access route"
                                                                   message:@"hotd0g is preferred by this build. Automatic keeps worse_query as the fallback; worse_query only disables hotd0g."
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    const WQAccessRoute routes[] = { WQAccessRouteAuto, WQAccessRoutePreferHotdog, WQAccessRouteWorseQueryOnly };
    for (NSUInteger i = 0; i < 3; i++) {
        WQAccessRoute route = routes[i];
        if (route == WQAccessRouteWorseQueryOnly && !worseAvailable) continue;
        NSString *title = DumRouteName(route);
        if (route == current) title = [title stringByAppendingString:@"  ✓"];
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *__unused action) {
            wq_set_access_route(route);
            self->_routeRow.subtitleLabel.text = DumRouteName(wq_access_route());
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = _routeRow ?: self.view;
    sheet.popoverPresentationController.sourceRect = (_routeRow ?: self.view).bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)copyGroup
{
    NSString *group = wq_app_group();
    if (group.length) {
        UIPasteboard.generalPasteboard.string = group;
        [self toast:@"App Group copied"];
    }
}

- (void)copyHotdogStatus
{
    NSString *status = wq_hotdog_status();
    if (status.length) {
        UIPasteboard.generalPasteboard.string = status;
        [self toast:@"hotd0g status copied"];
    }
}

- (void)setupCarrier
{
    DumPresentHotdogSetup(self);
}

- (void)confirmReset
{
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Reset access cache?"
                                                                    message:@"Repairs Dum Files' own App Group cache folder. Nothing is deleted."
                                                             preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Reset" style:UIAlertActionStyleDefault handler:^(UIAlertAction *__unused action) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSString *error = nil;
            BOOL ok = wq_reset_access_cache(&error);
            dispatch_async(dispatch_get_main_queue(), ^{
                UIAlertController *result = [UIAlertController alertControllerWithTitle:ok ? @"Access cache reset" : @"Reset failed"
                                                                                 message:ok ? @"The next request starts from a clean cache." : (error ?: @"see Log")
                                                                          preferredStyle:UIAlertControllerStyleAlert];
                [result addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                [self presentViewController:result animated:YES completion:nil];
            });
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)openAllSettings
{
    DumPresentAdvancedSettings(self);
}

- (void)toast:(NSString *)text
{
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:nil message:text preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:alert animated:YES completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [alert dismissViewControllerAnimated:YES completion:nil];
    });
}

@end
