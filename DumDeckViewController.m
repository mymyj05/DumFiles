//
//  DumDeckViewController.m
//  Dum Files
//

#import "DumDeckViewController.h"
#import "DumDesign.h"
#import "DumRootController.h"
#import "DumCacheViewController.h"
#import "DumVaultViewController.h"
#import "DumSettingsViewController.h"
#import "DumBridge.h"
#import "WQAccess.h"
#import "WQHotdog.h"
#import "WQHealth.h"

@interface DumDeckViewController ()
- (UIView *)buildHeader;
- (UIView *)buildSignal;
- (UIView *)buildLenses;
- (UIView *)buildScopeCTA;
- (UIView *)buildLayers;
- (UIView *)buildFooter;
- (void)refreshSignal;
- (void)lensTapped:(DumLensButton *)sender;
- (void)layerTapped:(DumRowButton *)sender;
- (void)openScope;
- (void)openSettings;
@end

@implementation DumDeckViewController {
    DumOrbitView *_orbit;
    UILabel *_routeLabel;
    DumGlassView *_hero;
    UIScrollView *_scroll;
    BOOL _checking;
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
    _scroll.showsVerticalScrollIndicator = NO;
    [self.view addSubview:_scroll];

    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentFill;
    stack.spacing = 18;
    [_scroll addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [_scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [_scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor constant:10],
        [stack.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor constant:-110],
        [stack.leadingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.trailingAnchor constant:-16],
    ]];

    [stack addArrangedSubview:[self buildHeader]];
    [stack addArrangedSubview:[self buildSignal]];
    [stack addArrangedSubview:[self buildLenses]];
    [stack addArrangedSubview:[self buildScopeCTA]];
    [stack addArrangedSubview:[self buildLayers]];
    [stack addArrangedSubview:[self buildFooter]];
}

- (UIView *)buildHeader
{
    UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentTop;
    row.spacing = 12;

    UIStackView *titles = [[UIStackView alloc] initWithFrame:CGRectZero];
    titles.axis = UILayoutConstraintAxisVertical;
    titles.spacing = 5;
    [titles addArrangedSubview:DumMicro(@"DUM // DECK")];
    UILabel *title = DumLabel(@"Your device,\nunfolded.", DumDisplay(36.0, UIFontWeightBold), DumText());
    title.numberOfLines = 2;
    [titles addArrangedSubview:title];
    [titles addArrangedSubview:DumLabel(@"hotd0g-first access into every layer.", DumMono(10.0, UIFontWeightMedium), DumTextDim())];
    [row addArrangedSubview:titles];
    [titles setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIButton *gear = [UIButton buttonWithType:UIButtonTypeSystem];
    gear.translatesAutoresizingMaskIntoConstraints = NO;
    gear.tintColor = DumText();
    gear.backgroundColor = [DumSurface() colorWithAlphaComponent:0.55];
    gear.layer.cornerRadius = 21;
    gear.layer.cornerCurve = kCACornerCurveContinuous;
    gear.layer.borderColor = DumStroke().CGColor;
    gear.layer.borderWidth = 1.0;
    [gear setImage:[UIImage systemImageNamed:@"slider.horizontal.3"] forState:UIControlStateNormal];
    gear.accessibilityLabel = @"Settings";
    [gear addTarget:self action:@selector(openSettings) forControlEvents:UIControlEventTouchUpInside];
    [NSLayoutConstraint activateConstraints:@[
        [gear.widthAnchor constraintEqualToConstant:42],
        [gear.heightAnchor constraintEqualToConstant:42],
    ]];
    [row addArrangedSubview:gear];
    return row;
}

- (UIView *)buildSignal
{
    _hero = [[DumGlassView alloc] initWithRadius:30];
    UIStackView *content = [[UIStackView alloc] initWithFrame:CGRectZero];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    content.axis = UILayoutConstraintAxisVertical;
    content.alignment = UIStackViewAlignmentFill;
    content.spacing = 8;
    [content addArrangedSubview:DumMicro(@"ACCESS // SIGNAL")];

    _orbit = [[DumOrbitView alloc] initWithFrame:CGRectZero];
    [content addArrangedSubview:_orbit];
    [_orbit setStatus:@"LINKING" detail:@"reading hotd0g status…" color:DumSolar()];

    _routeLabel = DumLabel(@"", DumMono(9.5, UIFontWeightMedium), DumTextDim());
    _routeLabel.textAlignment = NSTextAlignmentCenter;
    [content addArrangedSubview:_routeLabel];

    UIButtonConfiguration *cfg = [UIButtonConfiguration tintedButtonConfiguration];
    cfg.title = @"RE-LINK";
    cfg.image = [UIImage systemImageNamed:@"arrow.triangle.2.circlepath"];
    cfg.imagePadding = 6;
    cfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    cfg.buttonSize = UIButtonConfigurationSizeSmall;
    UIButton *relink = [UIButton buttonWithConfiguration:cfg primaryAction:nil];
    relink.tintColor = DumMint();
    [relink addTarget:self action:@selector(refreshSignal) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *buttonRow = [[UIStackView alloc] initWithArrangedSubviews:@[relink]];
    buttonRow.alignment = UIStackViewAlignmentCenter;
    [content addArrangedSubview:buttonRow];

    [_hero.contentView addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:_hero.contentView.topAnchor constant:16],
        [content.bottomAnchor constraintEqualToAnchor:_hero.contentView.bottomAnchor constant:-12],
        [content.leadingAnchor constraintEqualToAnchor:_hero.contentView.leadingAnchor constant:12],
        [content.trailingAnchor constraintEqualToAnchor:_hero.contentView.trailingAnchor constant:-12],
        [_orbit.heightAnchor constraintEqualToConstant:250],
    ]];
    return _hero;
}

- (UIView *)buildLenses
{
    UIStackView *section = [[UIStackView alloc] initWithFrame:CGRectZero];
    section.axis = UILayoutConstraintAxisVertical;
    section.spacing = 10;
    [section addArrangedSubview:DumMicro(@"LENSES")];

    NSArray<NSArray *> *items = @[
        @[@"Files", @"LAYERS", @"folder.fill", DumMint()],
        @[@"Apps", @"SCAN", @"square.stack.3d.up.fill", DumIon()],
        @[@"Cache", @"RELEASE", @"sparkles", DumSolar()],
        @[@"Vault", @"RESTORE", @"archivebox.fill", DumViolet()],
    ];
    UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionFillEqually;
    row.alignment = UIStackViewAlignmentTop;
    row.spacing = 6;
    for (NSUInteger i = 0; i < items.count; i++) {
        NSArray *item = items[i];
        DumLensButton *lens = [[DumLensButton alloc] initWithTitle:item[0] detail:item[1] symbol:item[2] tone:item[3]];
        lens.tag = (NSInteger)i;
        [lens addTarget:self action:@selector(lensTapped:) forControlEvents:UIControlEventTouchUpInside];
        [row addArrangedSubview:lens];
    }
    [section addArrangedSubview:row];
    return section;
}

- (UIView *)buildScopeCTA
{
    DumGlassView *glass = [[DumGlassView alloc] initWithRadius:26];
    glass.userInteractionEnabled = YES;
    UIStackView *content = [[UIStackView alloc] initWithFrame:CGRectZero];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    content.axis = UILayoutConstraintAxisVertical;
    content.spacing = 4;
    content.userInteractionEnabled = NO;
    [content addArrangedSubview:DumMicro(@"SCOPE // PROBE")];
    [content addArrangedSubview:DumLabel(@"Probe the read/write\nboundary.", DumDisplay(22.0, UIFontWeightBold), DumText())];
    [content addArrangedSubview:DumLabel(@"grant → list → write → read back → unlink", DumMono(9.5, UIFontWeightMedium), DumTextDim())];

    UIView *arrow = [UIView new];
    arrow.translatesAutoresizingMaskIntoConstraints = NO;
    arrow.backgroundColor = [DumMint() colorWithAlphaComponent:0.16];
    arrow.layer.cornerRadius = 22;
    arrow.layer.cornerCurve = kCACornerCurveContinuous;
    UIImageView *arrowIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.up.right"]];
    arrowIcon.translatesAutoresizingMaskIntoConstraints = NO;
    arrowIcon.tintColor = DumMint();
    [arrow addSubview:arrowIcon];
    [NSLayoutConstraint activateConstraints:@[
        [arrow.widthAnchor constraintEqualToConstant:44],
        [arrow.heightAnchor constraintEqualToConstant:44],
        [arrowIcon.centerXAnchor constraintEqualToAnchor:arrow.centerXAnchor],
        [arrowIcon.centerYAnchor constraintEqualToAnchor:arrow.centerYAnchor],
        [arrowIcon.widthAnchor constraintEqualToConstant:17],
        [arrowIcon.heightAnchor constraintEqualToConstant:17],
    ]];
    [glass.contentView addSubview:content];
    [glass.contentView addSubview:arrow];
    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor constant:16],
        [content.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor constant:-16],
        [content.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor constant:16],
        [content.trailingAnchor constraintEqualToAnchor:arrow.leadingAnchor constant:-10],
        [arrow.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor constant:-16],
        [arrow.centerYAnchor constraintEqualToAnchor:glass.contentView.centerYAnchor],
    ]];
    [glass addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openScope)]];
    return glass;
}

- (UIView *)buildLayers
{
    UIStackView *section = [[UIStackView alloc] initWithFrame:CGRectZero];
    section.axis = UILayoutConstraintAxisVertical;
    section.spacing = 10;
    [section addArrangedSubview:DumMicro(@"LAYERS")];

    DumGlassView *glass = [[DumGlassView alloc] initWithRadius:24];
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

    NSMutableArray *layers = [NSMutableArray arrayWithArray:@[
        @[@"App Data", @"/private/var/mobile/Containers/Data/Application", @"square.stack.3d.up", DumMint()],
        @[@"App Groups", @"/private/var/mobile/Containers/Shared/AppGroup", @"square.stack.3d.down.right", DumViolet()],
        @[@"Extension Data", @"/private/var/mobile/Containers/Data/PluginKitPlugin", @"puzzlepiece.extension", DumSolar()],
        @[@"Internal Daemons", @"/private/var/mobile/Containers/Data/InternalDaemon", @"gearshape.2", DumTextDim()],
    ]];
    if (wq_app_bundles_reachable())
        [layers addObject:@[@"App Bundles", @"/private/var/containers/Bundle/Application", @"app.badge", DumIon()]];
    if (wq_system_areas_reachable())
        [layers addObject:@[@"System Data", @"/private/var/containers/Data/System", @"cpu", DumIon()]];

    for (NSUInteger i = 0; i < layers.count; i++) {
        NSArray *layer = layers[i];
        DumRowButton *row = [[DumRowButton alloc] initWithTitle:layer[0] subtitle:layer[1] symbol:layer[2] tone:layer[3]];
        row.tag = (NSInteger)i;
        row.accessibilityIdentifier = layer[1];
        [row addTarget:self action:@selector(layerTapped:) forControlEvents:UIControlEventTouchUpInside];
        [rows addArrangedSubview:row];
    }
    [section addArrangedSubview:glass];
    return section;
}

- (UIView *)buildFooter
{
    UIStackView *footer = [[UIStackView alloc] initWithFrame:CGRectZero];
    footer.axis = UILayoutConstraintAxisVertical;
    footer.alignment = UIStackViewAlignmentCenter;
    footer.spacing = 3;
    [footer addArrangedSubview:DumLabel(@"DUM FILES 1.1.0  /  HOTD0G-FIRST", DumMono(9.0, UIFontWeightSemibold), DumTextDim())];
    [footer addArrangedSubview:DumLabel(@"engine: WQ Files · GPL-3.0-or-later", DumMono(8.5, UIFontWeightMedium), [DumTextDim() colorWithAlphaComponent:0.75])];
    return footer;
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    if (!_checking) [self refreshSignal];
}

- (void)refreshSignal
{
    if (_checking) return;
    _checking = YES;
    [_orbit setStatus:@"LINKING" detail:@"reading hotd0g status…" color:DumSolar()];
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *group = wq_app_group();
        BOOL hotdog = wq_hotdog_available();
        NSString *hotdogStatus = wq_hotdog_status();
        BOOL worse = wq_worse_query_available();
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf->_checking = NO;
            if (hotdog) {
                [strongSelf->_orbit setStatus:@"HOTD0G LIVE"
                                        detail:[NSString stringWithFormat:@"preferred route · %@", group.length ? group : @"no app group"]
                                         color:DumMint()];
                strongSelf->_routeLabel.text = @"hotd0g preferred · worse_query fallback";
            } else if (worse) {
                [strongSelf->_orbit setStatus:@"WORSE_QUERY LIVE"
                                        detail:hotdogStatus ?: @"hotd0g unavailable"
                                         color:DumIon()];
                strongSelf->_routeLabel.text = @"fallback route active";
            } else {
                [strongSelf->_orbit setStatus:@"NO LINK"
                                        detail:hotdogStatus ?: @"no sandbox route"
                                         color:DumSolar()];
                strongSelf->_routeLabel.text = @"check Settings → hotd0g setup";
            }
        });
    });
}

- (void)lensTapped:(DumLensButton *)sender
{
    switch (sender.tag) {
        case 0: [self.dumRootController selectIndex:1]; break;
        case 1: [self.dumRootController selectIndex:2]; break;
        case 2: [self.navigationController pushViewController:[DumCacheViewController new] animated:YES]; break;
        case 3: [self.navigationController pushViewController:[DumVaultViewController new] animated:YES]; break;
        default: break;
    }
}

- (void)layerTapped:(DumRowButton *)sender
{
    NSString *path = sender.accessibilityIdentifier;
    if (path.length) [self.dumRootController openFilesAtPath:path];
}

- (void)openScope
{
    [self.dumRootController selectIndex:3];
}

- (void)openSettings
{
    DumSettingsViewController *settings = [DumSettingsViewController new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settings];
    nav.navigationBarHidden = YES;
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    if (nav.sheetPresentationController) {
        nav.sheetPresentationController.detents = @[UISheetPresentationControllerDetent.largeDetent];
        nav.sheetPresentationController.prefersGrabberVisible = YES;
        nav.sheetPresentationController.preferredCornerRadius = 32;
    }
    [self presentViewController:nav animated:YES completion:nil];
}

@end
