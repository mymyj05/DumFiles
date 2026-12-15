//
//  DumCacheViewController.m
//  Dum Files
//

#import "DumCacheViewController.h"
#import "DumDesign.h"
#import "DumAppDirectory.h"
#import "DumBridge.h"
#import "WQAccess.h"
#import "WQUI.h"

@interface DumCacheEntry : NSObject
@property (nonatomic, strong) DumAppEntry *app;
@property (nonatomic, strong) NSString *cachesPath;
@property (nonatomic, strong) NSString *tmpPath;
@property (nonatomic, assign) unsigned long long cacheBytes;
@property (nonatomic, assign) unsigned long long tempBytes;
@property (nonatomic, assign) BOOL cacheKnown;
@property (nonatomic, assign) BOOL tempKnown;
@property (nonatomic, assign) BOOL selected;
@property (nonatomic, readonly) unsigned long long totalBytes;
@end

@implementation DumCacheEntry
- (unsigned long long)totalBytes { return self.cacheBytes + self.tempBytes; }
@end

@interface DumCacheViewController () <UITableViewDataSource, UITableViewDelegate>
- (void)startScan;
- (void)rescan;
- (void)updateReadout;
- (void)selectAll;
- (void)clearSelected;
- (void)showAlert:(NSString *)title message:(NSString *)message;
- (UIView *)emptyView:(NSString *)title detail:(NSString *)detail;
@end

@interface DumCacheCell : UITableViewCell
- (void)configureWithEntry:(DumCacheEntry *)entry;
@end

@implementation DumCacheCell {
    UIImageView *_icon;
    UILabel *_name;
    UILabel *_detail;
    UILabel *_size;
    UIImageView *_check;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    if (!(self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) return nil;
    self.backgroundColor = UIColor.clearColor;
    self.contentView.backgroundColor = UIColor.clearColor;
    self.selectionStyle = UITableViewCellSelectionStyleNone;

    _icon = [[UIImageView alloc] initWithImage:nil];
    _icon.translatesAutoresizingMaskIntoConstraints = NO;
    _icon.contentMode = UIViewContentModeScaleAspectFit;
    _icon.layer.cornerRadius = 13;
    _icon.layer.cornerCurve = kCACornerCurveContinuous;
    _icon.clipsToBounds = YES;
    _icon.backgroundColor = [DumSurface() colorWithAlphaComponent:0.45];
    [self.contentView addSubview:_icon];

    _name = DumLabel(@"", DumDisplay(15.0, UIFontWeightSemibold), DumText());
    _name.numberOfLines = 1;
    _name.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [self.contentView addSubview:_name];

    _detail = DumLabel(@"", DumMono(9.2, UIFontWeightMedium), DumTextDim());
    _detail.numberOfLines = 1;
    _detail.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [self.contentView addSubview:_detail];

    _size = DumLabel(@"", DumMono(10.0, UIFontWeightMedium), DumTextDim());
    _size.textAlignment = NSTextAlignmentRight;
    [self.contentView addSubview:_size];

    _check = [[UIImageView alloc] initWithImage:nil];
    _check.translatesAutoresizingMaskIntoConstraints = NO;
    _check.contentMode = UIViewContentModeScaleAspectFit;
    [self.contentView addSubview:_check];

    [NSLayoutConstraint activateConstraints:@[
        [_icon.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:6],
        [_icon.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_icon.widthAnchor constraintEqualToConstant:40],
        [_icon.heightAnchor constraintEqualToConstant:40],
        [_name.leadingAnchor constraintEqualToAnchor:_icon.trailingAnchor constant:10],
        [_name.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:10],
        [_name.trailingAnchor constraintLessThanOrEqualToAnchor:_size.leadingAnchor constant:-8],
        [_detail.leadingAnchor constraintEqualToAnchor:_name.leadingAnchor],
        [_detail.topAnchor constraintEqualToAnchor:_name.bottomAnchor constant:2],
        [_detail.trailingAnchor constraintEqualToAnchor:_name.trailingAnchor],
        [_size.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-34],
        [_size.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_size.widthAnchor constraintLessThanOrEqualToConstant:74],
        [_check.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
        [_check.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_check.widthAnchor constraintEqualToConstant:22],
        [_check.heightAnchor constraintEqualToConstant:22],
    ]];
    return self;
}

- (void)configureWithEntry:(DumCacheEntry *)entry
{
    if (entry.app.icon) {
        _icon.image = entry.app.icon;
        _icon.tintColor = nil;
        _icon.contentMode = UIViewContentModeScaleAspectFit;
    } else {
        _icon.image = [UIImage systemImageNamed:@"sparkles"];
        _icon.tintColor = DumSolar();
        _icon.contentMode = UIViewContentModeCenter;
    }
    _name.text = entry.app.name;
    _detail.text = [NSString stringWithFormat:@"caches %@ · tmp %@",
                    entry.cacheKnown ? wq_size_text(entry.cacheBytes) : @"—",
                    entry.tempKnown ? wq_size_text(entry.tempBytes) : @"—"];
    _size.text = wq_size_text(entry.totalBytes);
    _check.image = [UIImage systemImageNamed:entry.selected ? @"checkmark.circle.fill" : @"circle"];
    _check.tintColor = entry.selected ? DumMint() : DumTextDim();
    self.contentView.backgroundColor = entry.selected ? [DumMint() colorWithAlphaComponent:0.07] : UIColor.clearColor;
    self.accessibilityLabel = entry.app.name;
}

- (void)setHighlighted:(BOOL)highlighted
{
    [super setHighlighted:highlighted];
    if (!self.contentView.backgroundColor || CGColorGetAlpha(self.contentView.backgroundColor.CGColor) < 0.01)
        self.contentView.backgroundColor = highlighted ? [UIColor colorWithWhite:1.0 alpha:0.06] : UIColor.clearColor;
}

@end

@implementation DumCacheViewController {
    UITableView *_table;
    DumGlassView *_panel;
    UILabel *_totalLabel;
    UILabel *_selectedLabel;
    UILabel *_statusLabel;
    UIButton *_clearButton;
    UIButton *_selectAllButton;
    UIButton *_refreshButton;
    NSArray<DumCacheEntry *> *_entries;
    BOOL _scanning;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;
    _entries = @[];
    [self buildInterface];
    [self startScan];
}

- (void)buildInterface
{
    DumAuroraView *aurora = [[DumAuroraView alloc] initWithFrame:CGRectZero];
    [self.view addSubview:aurora];
    [NSLayoutConstraint activateConstraints:@[
        [aurora.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [aurora.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [aurora.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [aurora.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];

    UIStackView *header = [[UIStackView alloc] initWithFrame:CGRectZero];
    header.translatesAutoresizingMaskIntoConstraints = NO;
    header.axis = UILayoutConstraintAxisVertical;
    header.alignment = UIStackViewAlignmentFill;
    header.spacing = 8;
    [self.view addSubview:header];
    [NSLayoutConstraint activateConstraints:@[
        [header.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [header.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [header.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
    ]];

    UIStackView *titleRow = [[UIStackView alloc] initWithFrame:CGRectZero];
    titleRow.axis = UILayoutConstraintAxisHorizontal;
    titleRow.alignment = UIStackViewAlignmentCenter;
    titleRow.spacing = 10;

    UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];
    back.translatesAutoresizingMaskIntoConstraints = NO;
    back.tintColor = DumText();
    back.backgroundColor = [DumSurface() colorWithAlphaComponent:0.55];
    back.layer.cornerRadius = 21;
    back.layer.cornerCurve = kCACornerCurveContinuous;
    back.layer.borderColor = DumStroke().CGColor;
    back.layer.borderWidth = 0.8;
    [back setImage:[UIImage systemImageNamed:@"chevron.left"] forState:UIControlStateNormal];
    [back addTarget:self action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];
    [NSLayoutConstraint activateConstraints:@[
        [back.widthAnchor constraintEqualToConstant:42],
        [back.heightAnchor constraintEqualToConstant:42],
    ]];
    [titleRow addArrangedSubview:back];

    UIStackView *titles = [[UIStackView alloc] initWithFrame:CGRectZero];
    titles.axis = UILayoutConstraintAxisVertical;
    titles.spacing = 2;
    [titles addArrangedSubview:DumMicro(@"CACHE // RELEASE")];
    [titles addArrangedSubview:DumLabel(@"Cache layer", DumDisplay(28.0, UIFontWeightBold), DumText())];
    [titles addArrangedSubview:DumLabel(@"Library/Caches + tmp, measured per app.", DumMono(9.2, UIFontWeightMedium), DumTextDim())];
    [titleRow addArrangedSubview:titles];
    [titles setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    _refreshButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _refreshButton.translatesAutoresizingMaskIntoConstraints = NO;
    _refreshButton.tintColor = DumText();
    _refreshButton.backgroundColor = [DumSurface() colorWithAlphaComponent:0.55];
    _refreshButton.layer.cornerRadius = 21;
    _refreshButton.layer.cornerCurve = kCACornerCurveContinuous;
    _refreshButton.layer.borderColor = DumStroke().CGColor;
    _refreshButton.layer.borderWidth = 0.8;
    [_refreshButton setImage:[UIImage systemImageNamed:@"arrow.clockwise"] forState:UIControlStateNormal];
    [_refreshButton addTarget:self action:@selector(rescan) forControlEvents:UIControlEventTouchUpInside];
    [NSLayoutConstraint activateConstraints:@[
        [_refreshButton.widthAnchor constraintEqualToConstant:42],
        [_refreshButton.heightAnchor constraintEqualToConstant:42],
    ]];
    [titleRow addArrangedSubview:_refreshButton];
    [header addArrangedSubview:titleRow];

    DumGlassView *readout = [[DumGlassView alloc] initWithRadius:24];
    UIStackView *values = [[UIStackView alloc] initWithFrame:CGRectZero];
    values.axis = UILayoutConstraintAxisHorizontal;
    values.distribution = UIStackViewDistributionFillEqually;
    values.spacing = 10;
    _totalLabel = DumLabel(@"0 B", DumDisplay(24.0, UIFontWeightBold), DumText());
    _selectedLabel = DumLabel(@"0 B", DumDisplay(24.0, UIFontWeightBold), DumMint());
    UIStackView *left = [[UIStackView alloc] initWithArrangedSubviews:@[DumMicro(@"RELEASABLE"), _totalLabel]];
    left.axis = UILayoutConstraintAxisVertical;
    left.spacing = 0;
    UIStackView *right = [[UIStackView alloc] initWithArrangedSubviews:@[DumMicro(@"SELECTED"), _selectedLabel]];
    right.axis = UILayoutConstraintAxisVertical;
    right.spacing = 0;
    [values addArrangedSubview:left];
    [values addArrangedSubview:right];
    [values.heightAnchor constraintEqualToConstant:62].active = YES;

    _selectAllButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _selectAllButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_selectAllButton setTitle:@"SELECT ALL" forState:UIControlStateNormal];
    _selectAllButton.titleLabel.font = DumMono(8.5, UIFontWeightSemibold);
    _selectAllButton.tintColor = DumTextDim();
    [_selectAllButton addTarget:self action:@selector(selectAll) forControlEvents:UIControlEventTouchUpInside];

    _clearButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _clearButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_clearButton setTitle:@"CLEAR SELECTED" forState:UIControlStateNormal];
    _clearButton.titleLabel.font = DumMono(8.5, UIFontWeightSemibold);
    _clearButton.tintColor = [UIColor colorWithRed:1.0 green:0.36 blue:0.42 alpha:1.0];
    [_clearButton addTarget:self action:@selector(clearSelected) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *actions = [[UIStackView alloc] initWithArrangedSubviews:@[_selectAllButton, _clearButton]];
    actions.axis = UILayoutConstraintAxisHorizontal;
    actions.spacing = 14;
    actions.alignment = UIStackViewAlignmentCenter;
    actions.spacing = 14;

    UIStackView *readoutStack = [[UIStackView alloc] initWithArrangedSubviews:@[values, actions]];
    readoutStack.axis = UILayoutConstraintAxisVertical;
    readoutStack.spacing = 6;
    readoutStack.translatesAutoresizingMaskIntoConstraints = NO;
    [readout.contentView addSubview:readoutStack];
    [NSLayoutConstraint activateConstraints:@[
        [readoutStack.topAnchor constraintEqualToAnchor:readout.contentView.topAnchor constant:12],
        [readoutStack.bottomAnchor constraintEqualToAnchor:readout.contentView.bottomAnchor constant:-10],
        [readoutStack.leadingAnchor constraintEqualToAnchor:readout.contentView.leadingAnchor constant:16],
        [readoutStack.trailingAnchor constraintEqualToAnchor:readout.contentView.trailingAnchor constant:-16],
    ]];
    [header addArrangedSubview:readout];

    _statusLabel = DumLabel(@"", DumMono(9.2, UIFontWeightMedium), DumTextDim());
    _statusLabel.numberOfLines = 1;
    _statusLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [header addArrangedSubview:_statusLabel];

    _panel = [[DumGlassView alloc] initWithRadius:28];
    [self.view addSubview:_panel];
    [NSLayoutConstraint activateConstraints:@[
        [_panel.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:8],
        [_panel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
        [_panel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        [_panel.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-4],
    ]];

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.translatesAutoresizingMaskIntoConstraints = NO;
    _table.backgroundColor = UIColor.clearColor;
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.rowHeight = 66;
    _table.dataSource = self;
    _table.delegate = self;
    [_table registerClass:DumCacheCell.class forCellReuseIdentifier:@"DumCacheCell"];
    [_panel.contentView addSubview:_table];
    [NSLayoutConstraint activateConstraints:@[
        [_table.topAnchor constraintEqualToAnchor:_panel.contentView.topAnchor constant:6],
        [_table.bottomAnchor constraintEqualToAnchor:_panel.contentView.bottomAnchor constant:-6],
        [_table.leadingAnchor constraintEqualToAnchor:_panel.contentView.leadingAnchor constant:2],
        [_table.trailingAnchor constraintEqualToAnchor:_panel.contentView.trailingAnchor constant:-2],
    ]];
    [self updateReadout];
}

- (void)goBack
{
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)startScan
{
    if (_scanning) return;
    _scanning = YES;
    _statusLabel.text = @"SCANNING APPS…";
    _table.backgroundView = [self emptyView:@"MEASURING CACHE" detail:@"reading app containers first."];
    [_table reloadData];
    __weak typeof(self) weakSelf = self;
    [DumAppDirectory.shared scanWithProgress:^(NSString *status) {
        typeof(self) strongSelf = weakSelf;
        if (strongSelf) strongSelf->_statusLabel.text = [status uppercaseString];
    } completion:^(NSArray<DumAppEntry *> *apps, NSString *__unused note) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSMutableArray<DumCacheEntry *> *entries = [NSMutableArray new];
            for (DumAppEntry *app in apps) {
                DumCacheEntry *entry = [DumCacheEntry new];
                entry.app = app;
                entry.cachesPath = [app.containerPath stringByAppendingPathComponent:@"Library/Caches"];
                entry.tmpPath = [app.containerPath stringByAppendingPathComponent:@"tmp"];
                unsigned long long cacheBytes = 0, tempBytes = 0;
                WQMeasureResult c = app.hasAccess ? wq_measure_tree(entry.cachesPath, nil, &cacheBytes) : WQMeasureResultMissing;
                WQMeasureResult t = app.hasAccess ? wq_measure_tree(entry.tmpPath, nil, &tempBytes) : WQMeasureResultMissing;
                entry.cacheBytes = cacheBytes;
                entry.tempBytes = tempBytes;
                entry.cacheKnown = c != WQMeasureResultLimited && c != WQMeasureResultCancelled;
                entry.tempKnown = t != WQMeasureResultLimited && t != WQMeasureResultCancelled;
                entry.selected = entry.cacheKnown && entry.tempKnown && entry.totalBytes > 0;
                if (entry.totalBytes > 0) [entries addObject:entry];
            }
            [entries sortUsingComparator:^NSComparisonResult(DumCacheEntry *a, DumCacheEntry *b) {
                if (a.totalBytes > b.totalBytes) return NSOrderedAscending;
                if (a.totalBytes < b.totalBytes) return NSOrderedDescending;
                return [a.app.name localizedCaseInsensitiveCompare:b.app.name];
            }];
            dispatch_async(dispatch_get_main_queue(), ^{
                typeof(self) strongSelf = weakSelf;
                if (!strongSelf) return;
                strongSelf->_scanning = NO;
                strongSelf->_entries = entries;
                strongSelf->_statusLabel.text = [NSString stringWithFormat:@"%lu APP LAYERS WITH CACHE", (unsigned long)entries.count];
                strongSelf->_table.backgroundView = entries.count ? nil : [strongSelf emptyView:@"NOTHING TO RELEASE" detail:@"No app cache above zero was found."];
                [strongSelf updateReadout];
                [strongSelf->_table reloadData];
            });
        });
    }];
}

- (void)rescan
{
    if (_scanning) return;
    [DumAppDirectory.shared invalidate];
    [self startScan];
}

- (void)updateReadout
{
    unsigned long long total = 0, selected = 0;
    for (DumCacheEntry *entry in _entries) {
        total += entry.totalBytes;
        if (entry.selected) selected += entry.totalBytes;
    }
    _totalLabel.text = wq_size_text(total);
    _selectedLabel.text = wq_size_text(selected);
    _clearButton.enabled = selected > 0;
    _clearButton.alpha = selected > 0 ? 1.0 : 0.35;
    _refreshButton.enabled = !_scanning;
    _refreshButton.alpha = _scanning ? 0.35 : 1.0;
}

- (void)selectAll
{
    for (DumCacheEntry *entry in _entries) entry.selected = entry.totalBytes > 0;
    [self updateReadout];
    [_table reloadData];
}

- (void)clearSelected
{
    NSMutableArray<DumCacheEntry *> *selected = [NSMutableArray new];
    for (DumCacheEntry *entry in _entries) if (entry.selected) [selected addObject:entry];
    if (!selected.count) return;
    unsigned long long bytes = 0;
    for (DumCacheEntry *entry in selected) bytes += entry.totalBytes;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Clear selected caches?"
                                                                    message:[NSString stringWithFormat:@"This removes the contents of Library/Caches and tmp for %lu app layers (%@). It cannot be undone.",
                                                                             (unsigned long)selected.count, wq_size_text(bytes)]
                                                             preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Clear" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *__unused action) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSMutableArray<NSString *> *errors = [NSMutableArray new];
            for (DumCacheEntry *entry in selected) {
                unsigned long long freed = 0;
                if (!wq_purge_contents(entry.cachesPath, &freed))
                    [errors addObject:[NSString stringWithFormat:@"%@: caches", entry.app.name]];
                if (!wq_purge_contents(entry.tmpPath, &freed))
                    [errors addObject:[NSString stringWithFormat:@"%@: tmp", entry.app.name]];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                typeof(self) strongSelf = weakSelf;
                if (!strongSelf) return;
                if (errors.count) [strongSelf showAlert:@"Some caches could not be cleared" message:[errors componentsJoinedByString:@"\n"]];
                else [strongSelf showAlert:@"Cache cleared" message:@"Selected cache layers were emptied."];
                [strongSelf rescan];
            });
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showAlert:(NSString *)title message:(NSString *)message
{
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (UIView *)emptyView:(NSString *)title detail:(NSString *)detail
{
    UIView *view = [UIView new];
    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 8;
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"sparkles"]];
    icon.tintColor = DumTextDim();
    [icon.widthAnchor constraintEqualToConstant:28].active = YES;
    [icon.heightAnchor constraintEqualToConstant:28].active = YES;
    [stack addArrangedSubview:icon];
    UILabel *t = DumLabel(title, DumMono(10.0, UIFontWeightSemibold), DumTextDim());
    t.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:t];
    UILabel *d = DumLabel(detail, DumMono(9.0, UIFontWeightMedium), [DumTextDim() colorWithAlphaComponent:0.8]);
    d.textAlignment = NSTextAlignmentCenter;
    d.numberOfLines = 0;
    [stack addArrangedSubview:d];
    [view addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:view.centerYAnchor],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:view.leadingAnchor constant:24],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:view.trailingAnchor constant:-24],
    ]];
    return view;
}

- (NSInteger)tableView:(UITableView *)__unused tableView numberOfRowsInSection:(NSInteger)__unused section
{
    return (NSInteger)_entries.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    DumCacheCell *cell = [tableView dequeueReusableCellWithIdentifier:@"DumCacheCell" forIndexPath:indexPath];
    [cell configureWithEntry:_entries[(NSUInteger)indexPath.row]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if ((NSUInteger)indexPath.row >= _entries.count) return;
    DumCacheEntry *entry = _entries[(NSUInteger)indexPath.row];
    entry.selected = !entry.selected;
    [self updateReadout];
    [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
}

@end
