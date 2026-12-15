//
//  DumRootController.m
//  Dum Files
//

#import "DumRootController.h"
#import "DumDesign.h"
#import "DumDeckViewController.h"
#import "DumFilesBrowserViewController.h"
#import "DumAppsViewController.h"
#import "WQScopeLab.h"
#import "WQAccess.h"

@interface DumRootController ()
- (void)installHotdogDefault;
- (void)buildDock;
- (void)dockTapped:(DumDockButton *)sender;
- (void)keyboardWillShow:(NSNotification *)note;
- (void)keyboardWillHide:(NSNotification *)note;
@end

@implementation DumRootController {
    UIView *_container;
    DumGlassView *_dock;
    NSArray<UINavigationController *> *_navs;
    NSArray<DumDockButton *> *_dockButtons;
    NSInteger _index;
    BOOL _dockHidden;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.view.backgroundColor = DumInk();
    [self installHotdogDefault];

    DumAuroraView *aurora = [[DumAuroraView alloc] initWithFrame:CGRectZero];
    [self.view addSubview:aurora];
    [NSLayoutConstraint activateConstraints:@[
        [aurora.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [aurora.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [aurora.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [aurora.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];

    _container = [UIView new];
    _container.translatesAutoresizingMaskIntoConstraints = NO;
    _container.backgroundColor = UIColor.clearColor;
    [self.view addSubview:_container];
    [NSLayoutConstraint activateConstraints:@[
        [_container.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_container.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_container.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_container.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];

    NSString *group = wq_app_group();
    NSString *startPath = nil;
    if (group.length)
        startPath = [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:group].path;
    if (!startPath.length) startPath = NSHomeDirectory();

    DumDeckViewController *deck = [DumDeckViewController new];
    DumFilesBrowserViewController *files = [[DumFilesBrowserViewController alloc] initWithPath:startPath title:nil];
    DumAppsViewController *apps = [DumAppsViewController new];
    WQScopeLabViewController *scope = [WQScopeLabViewController new];

    NSArray<UIViewController *> *roots = @[deck, files, apps, scope];
    NSMutableArray<UINavigationController *> *navs = [NSMutableArray new];
    for (UIViewController *root in roots) {
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:root];
        nav.navigationBarHidden = YES;
        nav.view.backgroundColor = UIColor.clearColor;
        nav.additionalSafeAreaInsets = UIEdgeInsetsMake(0, 0, 84, 0);
        [navs addObject:nav];
    }
    _navs = navs;

    [self buildDock];
    [self selectIndex:0];

    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardWillShow:)
                                               name:UIKeyboardWillShowNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardWillHide:)
                                               name:UIKeyboardWillHideNotification object:nil];
}

- (void)installHotdogDefault
{
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if ([defaults objectForKey:@"WQAccessRoute"] == nil) {
        // This build is hotd0g-first. worse_query remains the automatic
        // fallback where the Siri Shortcuts route is unavailable.
        wq_set_access_route(WQAccessRoutePreferHotdog);
    }
}

- (void)buildDock
{
    _dock = [[DumGlassView alloc] initWithRadius:32];
    [self.view addSubview:_dock];
    [NSLayoutConstraint activateConstraints:@[
        [_dock.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [_dock.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [_dock.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-8],
        [_dock.heightAnchor constraintEqualToConstant:64],
    ]];

    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisHorizontal;
    stack.alignment = UIStackViewAlignmentFill;
    stack.distribution = UIStackViewDistributionFillEqually;
    stack.spacing = 0;
    [_dock.contentView addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:_dock.contentView.leadingAnchor constant:4],
        [stack.trailingAnchor constraintEqualToAnchor:_dock.contentView.trailingAnchor constant:-4],
        [stack.topAnchor constraintEqualToAnchor:_dock.contentView.topAnchor constant:4],
        [stack.bottomAnchor constraintEqualToAnchor:_dock.contentView.bottomAnchor constant:-4],
    ]];

    NSArray<NSString *> *titles = @[@"Deck", @"Files", @"Apps", @"Scope"];
    NSArray<NSString *> *symbols = @[@"circle.hexagongrid.fill", @"folder.fill", @"square.stack.3d.up.fill", @"scope"];
    NSMutableArray<DumDockButton *> *buttons = [NSMutableArray new];
    for (NSUInteger i = 0; i < titles.count; i++) {
        DumDockButton *button = [[DumDockButton alloc] initWithTitle:titles[i] symbol:symbols[i]];
        button.tag = (NSInteger)i;
        [button addTarget:self action:@selector(dockTapped:) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:button];
        [buttons addObject:button];
    }
    _dockButtons = buttons;
}

- (void)dockTapped:(DumDockButton *)sender
{
    [self selectIndex:sender.tag];
}

- (void)selectIndex:(NSInteger)index
{
    if (index < 0 || (NSUInteger)index >= _navs.count) return;
    UINavigationController *nav = _navs[(NSUInteger)index];
    if (_index == index && [self.childViewControllers containsObject:nav] && nav.view.superview) {
        [nav popToRootViewControllerAnimated:YES];
        return;
    }
    for (UIViewController *child in self.childViewControllers) {
        [child willMoveToParentViewController:nil];
        [child.view removeFromSuperview];
        [child removeFromParentViewController];
    }
    _index = index;
    [self addChildViewController:nav];
    nav.view.frame = _container.bounds;
    nav.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [_container addSubview:nav.view];
    [nav didMoveToParentViewController:self];
    for (DumDockButton *button in _dockButtons) button.selected = button.tag == index;
    [self setNeedsStatusBarAppearanceUpdate];
}

- (void)openFilesAtPath:(NSString *)path
{
    if (!path.length) return;
    [self selectIndex:1];
    UINavigationController *nav = _navs[1];
    [nav popToRootViewControllerAnimated:NO];
    UIViewController *root = nav.viewControllers.firstObject;
    if ([root isKindOfClass:DumFilesBrowserViewController.class])
        [(DumFilesBrowserViewController *)root navigateToPath:path];
}

- (UIStatusBarStyle)preferredStatusBarStyle
{
    return UIStatusBarStyleLightContent;
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    self.view.window.tintColor = DumMint();
}

- (void)keyboardWillShow:(NSNotification *)note
{
    if (_dockHidden) return;
    _dockHidden = YES;
    _dock.userInteractionEnabled = NO;
    [UIView animateWithDuration:0.22 animations:^{
        self->_dock.alpha = 0.0;
        self->_dock.transform = CGAffineTransformMakeTranslation(0, 24);
    }];
}

- (void)keyboardWillHide:(NSNotification *)__unused note
{
    if (!_dockHidden) return;
    _dockHidden = NO;
    _dock.userInteractionEnabled = YES;
    [UIView animateWithDuration:0.25 animations:^{
        self->_dock.alpha = 1.0;
        self->_dock.transform = CGAffineTransformIdentity;
    }];
}

@end

@implementation UIViewController (DumRootLookup)

- (DumRootController *)dumRootController
{
    UIViewController *controller = self;
    while (controller) {
        if ([controller isKindOfClass:DumRootController.class]) return (DumRootController *)controller;
        controller = controller.parentViewController;
    }
    return nil;
}

@end
