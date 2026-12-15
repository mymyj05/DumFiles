//
//  DumAppsViewController.m
//  Dum Files
//

#import "DumAppsViewController.h"
#import "DumDesign.h"
#import "DumAppDirectory.h"
#import "DumRootController.h"
#import "DumBridge.h"
#import "WQUI.h"

@interface DumAppsViewController () <UITableViewDataSource, UITableViewDelegate>
- (void)startScan;
- (void)rescan;
- (void)updateButton;
- (void)updateReadoutWithNote:(NSString *)note;
- (void)rebuildVisibleApps;
- (UIView *)emptyView:(NSString *)title detail:(NSString *)detail;
- (void)filterChanged;
@end

@interface DumAppCell : UITableViewCell
- (void)configureWithEntry:(DumAppEntry *)entry;
@end

@implementation DumAppCell {
    UIImageView *_icon;
    UILabel *_name;
    UILabel *_bundle;
    UILabel *_size;
    UIImageView *_chevron;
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

    _bundle = DumLabel(@"", DumMono(9.2, UIFontWeightMedium), DumTextDim());
    _bundle.numberOfLines = 1;
    _bundle.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [self.contentView addSubview:_bundle];

    _size = DumLabel(@"", DumMono(10.0, UIFontWeightMedium), DumTextDim());
    _size.textAlignment = NSTextAlignmentRight;
    [self.contentView addSubview:_size];

    _chevron = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
    _chevron.translatesAutoresizingMaskIntoConstraints = NO;
    _chevron.tintColor = [DumTextDim() colorWithAlphaComponent:0.65];
    _chevron.contentMode = UIViewContentModeScaleAspectFit;
    [self.contentView addSubview:_chevron];

    [NSLayoutConstraint activateConstraints:@[
        [_icon.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:6],
        [_icon.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_icon.widthAnchor constraintEqualToConstant:44],
        [_icon.heightAnchor constraintEqualToConstant:44],
        [_name.leadingAnchor constraintEqualToAnchor:_icon.trailingAnchor constant:10],
        [_name.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:10],
        [_name.trailingAnchor constraintLessThanOrEqualToAnchor:_size.leadingAnchor constant:-8],
        [_bundle.leadingAnchor constraintEqualToAnchor:_name.leadingAnchor],
        [_bundle.topAnchor constraintEqualToAnchor:_name.bottomAnchor constant:2],
        [_bundle.trailingAnchor constraintEqualToAnchor:_name.trailingAnchor],
        [_size.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-26],
        [_size.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_size.widthAnchor constraintLessThanOrEqualToConstant:74],
        [_chevron.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
        [_chevron.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_chevron.widthAnchor constraintEqualToConstant:11],
        [_chevron.heightAnchor constraintEqualToConstant:11],
    ]];
    return self;
}

- (void)configureWithEntry:(DumAppEntry *)entry
{
    if (entry.icon) {
        _icon.image = entry.icon;
        _icon.tintColor = nil;
        _icon.contentMode = UIViewContentModeScaleAspectFit;
    } else {
        _icon.image = [UIImage systemImageNamed:@"app.dashed"];
        _icon.tintColor = DumIon();
        _icon.contentMode = UIViewContentModeCenter;
    }
    _name.text = entry.name;
    _bundle.text = entry.hasAccess ? (entry.bundleID.length ? entry.bundleID : @"unknown identifier")
                                   : [NSString stringWithFormat:@"%@ · limited", entry.bundleID.length ? entry.bundleID : @"unknown"];
    _size.text = entry.sizeKnown ? wq_size_text(entry.bytes) : @"—";
    self.accessibilityLabel = entry.name;
}

- (void)setHighlighted:(BOOL)highlighted
{
    [super setHighlighted:highlighted];
    self.contentView.backgroundColor = highlighted ? [UIColor colorWithWhite:1.0 alpha:0.06] : UIColor.clearColor;
}

@end

@implementation DumAppsViewController {
    UITableView *_table;
    DumGlassView *_panel;
    DumGlassView *_readout;
    UILabel *_countLabel;
    UILabel *_bytesLabel;
    UILabel *_noteLabel;
    UILabel *_statusLabel;
    UITextField *_filterField;
    UIButton *_refreshButton;
    NSArray<DumAppEntry *> *_apps;
    NSArray<DumAppEntry *> *_visibleApps;
    NSString *_filterText;
    BOOL _loading;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;
    _apps = @[];
    _visibleApps = @[];
    _filterText = @"";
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
    UIStackView *titles = [[UIStackView alloc] initWithFrame:CGRectZero];
    titles.axis = UILayoutConstraintAxisVertical;
    titles.spacing = 2;
    [titles addArrangedSubview:DumMicro(@"APPS // SCAN")];
    [titles addArrangedSubview:DumLabel(@"App containers", DumDisplay(28.0, UIFontWeightBold), DumText())];
    [titles addArrangedSubview:DumLabel(@"hotd0g direct listing when available.", DumMono(9.2, UIFontWeightMedium), DumTextDim())];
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

    _readout = [[DumGlassView alloc] initWithRadius:24];
    UIStackView *readoutRow = [[UIStackView alloc] initWithFrame:CGRectZero];
    readoutRow.translatesAutoresizingMaskIntoConstraints = NO;
    readoutRow.axis = UILayoutConstraintAxisHorizontal;
    readoutRow.alignment = UIStackViewAlignmentCenter;
    readoutRow.distribution = UIStackViewDistributionFillEqually;
    readoutRow.spacing = 10;
    _countLabel = DumLabel(@"0", DumDisplay(26.0, UIFontWeightBold), DumText());
    _bytesLabel = DumLabel(@"0 B", DumDisplay(26.0, UIFontWeightBold), DumText());
    UIStackView *countStack = [[UIStackView alloc] initWithArrangedSubviews:@[DumMicro(@"CONTAINERS"), _countLabel]];
    countStack.axis = UILayoutConstraintAxisVertical;
    countStack.spacing = 0;
    UIStackView *bytesStack = [[UIStackView alloc] initWithArrangedSubviews:@[DumMicro(@"TOTAL BYTES"), _bytesLabel]];
    bytesStack.axis = UILayoutConstraintAxisVertical;
    bytesStack.spacing = 0;
    [readoutRow addArrangedSubview:countStack];
    [readoutRow addArrangedSubview:bytesStack];
    [readoutRow.heightAnchor constraintEqualToConstant:64].active = YES;
    _noteLabel = DumLabel(@"", DumMono(9.0, UIFontWeightMedium), DumTextDim());
    _noteLabel.numberOfLines = 2;
    UIStackView *readoutStack = [[UIStackView alloc] initWithArrangedSubviews:@[readoutRow, _noteLabel]];
    readoutStack.axis = UILayoutConstraintAxisVertical;
    readoutStack.spacing = 0;
    readoutStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_readout.contentView addSubview:readoutStack];
    [NSLayoutConstraint activateConstraints:@[
        [readoutStack.topAnchor constraintEqualToAnchor:_readout.contentView.topAnchor constant:12],
        [readoutStack.bottomAnchor constraintEqualToAnchor:_readout.contentView.bottomAnchor constant:-12],
        [readoutStack.leadingAnchor constraintEqualToAnchor:_readout.contentView.leadingAnchor constant:16],
        [readoutStack.trailingAnchor constraintEqualToAnchor:_readout.contentView.trailingAnchor constant:-16],
    ]];
    [header addArrangedSubview:_readout];

    DumGlassView *searchGlass = [[DumGlassView alloc] initWithRadius:21];
    UIImageView *searchIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"magnifyingglass"]];
    searchIcon.translatesAutoresizingMaskIntoConstraints = NO;
    searchIcon.tintColor = DumTextDim();
    [searchGlass.contentView addSubview:searchIcon];
    _filterField = [UITextField new];
    _filterField.translatesAutoresizingMaskIntoConstraints = NO;
    _filterField.font = DumMono(11.0, UIFontWeightMedium);
    _filterField.textColor = DumText();
    _filterField.tintColor = DumMint();
    _filterField.backgroundColor = UIColor.clearColor;
    _filterField.borderStyle = UITextBorderStyleNone;
    _filterField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _filterField.autocorrectionType = UITextAutocorrectionTypeNo;
    _filterField.returnKeyType = UIReturnKeyDone;
    _filterField.clearButtonMode = UITextFieldViewModeWhileEditing;
    _filterField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"filter apps…" attributes:@{
        NSFontAttributeName: DumMono(10.5, UIFontWeightMedium),
        NSForegroundColorAttributeName: [DumTextDim() colorWithAlphaComponent:0.8],
    }];
    [_filterField addTarget:self action:@selector(filterChanged) forControlEvents:UIControlEventEditingChanged];
    [searchGlass.contentView addSubview:_filterField];
    [NSLayoutConstraint activateConstraints:@[
        [searchIcon.leadingAnchor constraintEqualToAnchor:searchGlass.contentView.leadingAnchor constant:12],
        [searchIcon.centerYAnchor constraintEqualToAnchor:searchGlass.contentView.centerYAnchor],
        [searchIcon.widthAnchor constraintEqualToConstant:14],
        [searchIcon.heightAnchor constraintEqualToConstant:14],
        [_filterField.leadingAnchor constraintEqualToAnchor:searchIcon.trailingAnchor constant:8],
        [_filterField.trailingAnchor constraintEqualToAnchor:searchGlass.contentView.trailingAnchor constant:-10],
        [_filterField.centerYAnchor constraintEqualToAnchor:searchGlass.contentView.centerYAnchor],
        [searchGlass.heightAnchor constraintEqualToConstant:42],
    ]];
    [header addArrangedSubview:searchGlass];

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
    _table.rowHeight = 70;
    _table.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    _table.dataSource = self;
    _table.delegate = self;
    [_table registerClass:DumAppCell.class forCellReuseIdentifier:@"DumAppCell"];
    [_panel.contentView addSubview:_table];
    [NSLayoutConstraint activateConstraints:@[
        [_table.topAnchor constraintEqualToAnchor:_panel.contentView.topAnchor constant:6],
        [_table.bottomAnchor constraintEqualToAnchor:_panel.contentView.bottomAnchor constant:-6],
        [_table.leadingAnchor constraintEqualToAnchor:_panel.contentView.leadingAnchor constant:2],
        [_table.trailingAnchor constraintEqualToAnchor:_panel.contentView.trailingAnchor constant:-2],
    ]];
}

- (void)startScan
{
    _loading = YES;
    [self updateButton];
    _statusLabel.text = @"SCANNING…";
    _table.backgroundView = [self emptyView:@"READING APP DIRECTORY" detail:@"hotd0g is trying the direct listing first."];
    [_table reloadData];
    __weak typeof(self) weakSelf = self;
    [DumAppDirectory.shared scanWithProgress:^(NSString *status) {
        typeof(self) strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_statusLabel.text = [status uppercaseString];
    } completion:^(NSArray<DumAppEntry *> *apps, NSString *note) {
        typeof(self) strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_loading = NO;
        strongSelf->_apps = apps ?: @[];
        [strongSelf rebuildVisibleApps];
        [strongSelf updateReadoutWithNote:note];
        [strongSelf updateButton];
    }];
}

- (void)rescan
{
    [DumAppDirectory.shared invalidate];
    [self startScan];
}

- (void)updateReadoutWithNote:(NSString *)note
{
    unsigned long long total = 0;
    for (DumAppEntry *entry in _apps) total += entry.bytes;
    _countLabel.text = [NSString stringWithFormat:@"%lu", (unsigned long)_apps.count];
    _bytesLabel.text = wq_size_text(total);
    _noteLabel.text = note.length ? note.uppercaseString : @"";
}

- (void)updateButton
{
    _refreshButton.enabled = !_loading;
    _refreshButton.alpha = _loading ? 0.35 : 1.0;
}

- (void)filterChanged
{
    _filterText = _filterField.text ?: @"";
    [self rebuildVisibleApps];
}

- (void)rebuildVisibleApps
{
    if (_filterText.length) {
        _visibleApps = [_apps filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(DumAppEntry *entry, NSDictionary *__unused bindings) {
            return [entry.name rangeOfString:self->_filterText options:NSCaseInsensitiveSearch].location != NSNotFound
                || [entry.bundleID rangeOfString:self->_filterText options:NSCaseInsensitiveSearch].location != NSNotFound;
        }]];
    } else {
        _visibleApps = _apps;
    }
    _statusLabel.text = _loading ? @"SCANNING…" : [NSString stringWithFormat:@"%lu VISIBLE  //  %lu TOTAL", (unsigned long)_visibleApps.count, (unsigned long)_apps.count];
    _table.backgroundView = (!_loading && !_visibleApps.count) ? [self emptyView:@"NO CONTAINERS" detail:@"Nothing matches this scan or filter."] : nil;
    [_table reloadData];
}

- (UIView *)emptyView:(NSString *)title detail:(NSString *)detail
{
    UIView *view = [UIView new];
    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 8;
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"square.stack.3d.up"]];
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
    return (NSInteger)_visibleApps.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    DumAppCell *cell = [tableView dequeueReusableCellWithIdentifier:@"DumAppCell" forIndexPath:indexPath];
    [cell configureWithEntry:_visibleApps[(NSUInteger)indexPath.row]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if ((NSUInteger)indexPath.row >= _visibleApps.count) return;
    DumAppEntry *entry = _visibleApps[(NSUInteger)indexPath.row];
    [self.dumRootController openFilesAtPath:entry.containerPath];
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)__unused tableView contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath point:(CGPoint)__unused point
{
    if ((NSUInteger)indexPath.row >= _visibleApps.count) return nil;
    DumAppEntry *entry = _visibleApps[(NSUInteger)indexPath.row];
    __weak typeof(self) weakSelf = self;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *__unused suggested) {
        return [UIMenu menuWithChildren:@[
            [UIAction actionWithTitle:@"Open in Files" image:[UIImage systemImageNamed:@"folder"] identifier:nil handler:^(UIAction *__unused action) {
                [weakSelf.dumRootController openFilesAtPath:entry.containerPath];
            }],
            [UIAction actionWithTitle:@"Open in Advanced" image:[UIImage systemImageNamed:@"wrench.and.screwdriver"] identifier:nil handler:^(UIAction *__unused action) {
                DumPresentAdvancedBrowser(weakSelf, entry.containerPath);
            }],
            [UIAction actionWithTitle:@"Copy Path" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil handler:^(UIAction *__unused action) {
                UIPasteboard.generalPasteboard.string = entry.containerPath;
            }],
            [UIAction actionWithTitle:@"Copy Identifier" image:[UIImage systemImageNamed:@"number"] identifier:nil handler:^(UIAction *__unused action) {
                UIPasteboard.generalPasteboard.string = entry.bundleID;
            }],
        ]];
    }];
}

@end
