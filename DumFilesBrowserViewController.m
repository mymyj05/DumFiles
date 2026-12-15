//
//  DumFilesBrowserViewController.m
//  Dum Files
//

#import "DumFilesBrowserViewController.h"
#import "DumDesign.h"
#import "DumBridge.h"
#import "WQAccess.h"
#import "WQUI.h"
#import "WQLaunchServices.h"

#import <errno.h>
#import <limits.h>
#import <sys/stat.h>
#import <unistd.h>

static NSArray<NSString *> *gDumClipboardPaths;
static BOOL gDumClipboardMove;

static NSString *const kDumShowHiddenPref = @"DumShowHidden";
static NSString *const kDumSortKeyPref = @"DumSortKey";
static NSString *const kDumSortAscendingPref = @"DumSortAscending";

@interface DumFileItem : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *path;
@property (nonatomic, assign) BOOL isDirectory;
@property (nonatomic, assign) BOOL isLink;
@property (nonatomic, assign) unsigned long long size;
@property (nonatomic, strong, nullable) NSDate *date;
@property (nonatomic, assign) mode_t mode;
@end

@implementation DumFileItem
@end

static NSString *DumDateText(NSDate *date)
{
    if (!date) return @"—";
    static NSDateFormatter *formatter;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        formatter = [NSDateFormatter new];
        formatter.dateStyle = NSDateFormatterShortStyle;
        formatter.timeStyle = NSDateFormatterShortStyle;
    });
    return [formatter stringFromDate:date];
}

static NSString *DumFileSymbol(NSString *name, BOOL isDirectory, BOOL isLink, NSString **toneOut)
{
    if (isLink) { *toneOut = @"gray"; return @"link"; }
    if (isDirectory) { *toneOut = @"mint"; return @"folder.fill"; }
    NSString *ext = name.pathExtension.lowercaseString;
    NSSet *images = [NSSet setWithArray:@[@"png", @"jpg", @"jpeg", @"gif", @"webp", @"heic", @"heif", @"tiff", @"bmp"]];
    NSSet *videos = [NSSet setWithArray:@[@"mp4", @"mov", @"m4v", @"mkv", @"avi"]];
    NSSet *archives = [NSSet setWithArray:@[@"zip", @"tar", @"gz", @"tgz", @"7z", @"rar", @"xz", @"bz2"]];
    NSSet *texts = [NSSet setWithArray:@[@"txt", @"md", @"json", @"xml", @"plist", @"strings", @"log", @"csv", @"js", @"css", @"html", @"swift", @"m", @"h", @"sh", @"py", @"conf", @"ini", @"yaml", @"yml"]];
    if ([images containsObject:ext]) { *toneOut = @"violet"; return @"photo.fill"; }
    if ([videos containsObject:ext]) { *toneOut = @"rose"; return @"film.fill"; }
    if ([archives containsObject:ext]) { *toneOut = @"solar"; return @"archivebox.fill"; }
    if ([texts containsObject:ext]) { *toneOut = @"ion"; return @"doc.text.fill"; }
    *toneOut = @"gray";
    return @"doc.fill";
}

#pragma mark - Cell

@interface DumFileCell : UITableViewCell
- (void)configureWithItem:(DumFileItem *)item selected:(BOOL)selected selectionMode:(BOOL)selectionMode;
@end

@implementation DumFileCell {
    UIView *_tile;
    UIImageView *_icon;
    UILabel *_name;
    UILabel *_meta;
    UILabel *_size;
    UIImageView *_chevron;
    UIImageView *_check;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    if (!(self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) return nil;
    self.backgroundColor = UIColor.clearColor;
    self.contentView.backgroundColor = UIColor.clearColor;
    self.selectionStyle = UITableViewCellSelectionStyleNone;

    _tile = [UIView new];
    _tile.translatesAutoresizingMaskIntoConstraints = NO;
    _tile.layer.cornerRadius = 13;
    _tile.layer.cornerCurve = kCACornerCurveContinuous;
    [self.contentView addSubview:_tile];

    _icon = [[UIImageView alloc] initWithImage:nil];
    _icon.translatesAutoresizingMaskIntoConstraints = NO;
    _icon.contentMode = UIViewContentModeScaleAspectFit;
    [_tile addSubview:_icon];

    _name = DumLabel(@"", DumDisplay(15.0, UIFontWeightSemibold), DumText());
    _name.numberOfLines = 1;
    _name.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [self.contentView addSubview:_name];

    _meta = DumLabel(@"", DumMono(9.5, UIFontWeightMedium), DumTextDim());
    _meta.numberOfLines = 1;
    [self.contentView addSubview:_meta];

    _size = DumLabel(@"", DumMono(10.0, UIFontWeightMedium), DumTextDim());
    _size.textAlignment = NSTextAlignmentRight;
    [_size setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [self.contentView addSubview:_size];

    _chevron = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
    _chevron.translatesAutoresizingMaskIntoConstraints = NO;
    _chevron.tintColor = [DumTextDim() colorWithAlphaComponent:0.65];
    _chevron.contentMode = UIViewContentModeScaleAspectFit;
    [self.contentView addSubview:_chevron];

    _check = [[UIImageView alloc] initWithImage:nil];
    _check.translatesAutoresizingMaskIntoConstraints = NO;
    _check.contentMode = UIViewContentModeScaleAspectFit;
    [self.contentView addSubview:_check];

    [NSLayoutConstraint activateConstraints:@[
        [_tile.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:6],
        [_tile.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_tile.widthAnchor constraintEqualToConstant:40],
        [_tile.heightAnchor constraintEqualToConstant:40],
        [_icon.centerXAnchor constraintEqualToAnchor:_tile.centerXAnchor],
        [_icon.centerYAnchor constraintEqualToAnchor:_tile.centerYAnchor],
        [_icon.widthAnchor constraintEqualToConstant:20],
        [_icon.heightAnchor constraintEqualToConstant:20],
        [_name.leadingAnchor constraintEqualToAnchor:_tile.trailingAnchor constant:10],
        [_name.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:10],
        [_name.trailingAnchor constraintLessThanOrEqualToAnchor:_size.leadingAnchor constant:-8],
        [_meta.leadingAnchor constraintEqualToAnchor:_name.leadingAnchor],
        [_meta.topAnchor constraintEqualToAnchor:_name.bottomAnchor constant:2],
        [_meta.trailingAnchor constraintEqualToAnchor:_name.trailingAnchor],
        [_size.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-28],
        [_size.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_size.widthAnchor constraintLessThanOrEqualToConstant:76],
        [_chevron.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
        [_chevron.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_chevron.widthAnchor constraintEqualToConstant:11],
        [_chevron.heightAnchor constraintEqualToConstant:11],
        [_check.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
        [_check.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_check.widthAnchor constraintEqualToConstant:22],
        [_check.heightAnchor constraintEqualToConstant:22],
    ]];
    return self;
}

- (void)configureWithItem:(DumFileItem *)item selected:(BOOL)selected selectionMode:(BOOL)selectionMode
{
    NSString *tone = @"gray";
    NSString *symbol = DumFileSymbol(item.name, item.isDirectory, item.isLink, &tone);
    _icon.image = [UIImage systemImageNamed:symbol];
    _icon.tintColor = DumTone(tone);
    _tile.backgroundColor = [DumTone(tone) colorWithAlphaComponent:0.16];

    _name.text = item.name;
    _meta.text = [NSString stringWithFormat:@"%@%@", item.isLink ? @"symlink · " : @"", DumDateText(item.date)];
    if (item.isDirectory && !item.isLink) {
        _size.text = @"";
        _size.hidden = YES;
        _chevron.hidden = NO;
    } else if (item.isLink) {
        _size.text = @"LINK";
        _size.hidden = NO;
        _chevron.hidden = YES;
    } else {
        _size.text = wq_size_text(item.size);
        _size.hidden = NO;
        _chevron.hidden = YES;
    }

    if (selectionMode) {
        _size.hidden = YES;
        _chevron.hidden = YES;
        _check.hidden = NO;
        _check.image = [UIImage systemImageNamed:selected ? @"checkmark.circle.fill" : @"circle"];
        _check.tintColor = selected ? DumMint() : DumTextDim();
        self.contentView.backgroundColor = selected ? [DumMint() colorWithAlphaComponent:0.08] : UIColor.clearColor;
    } else {
        _check.hidden = YES;
        self.contentView.backgroundColor = UIColor.clearColor;
    }
    self.accessibilityLabel = item.name;
}

- (void)setHighlighted:(BOOL)highlighted
{
    [super setHighlighted:highlighted];
    if (!self.contentView.backgroundColor || CGColorGetAlpha(self.contentView.backgroundColor.CGColor) < 0.01) {
        self.contentView.backgroundColor = highlighted ? [UIColor colorWithWhite:1.0 alpha:0.06] : UIColor.clearColor;
    }
}

@end

#pragma mark - Browser

@interface DumFilesBrowserViewController () <UITableViewDataSource, UITableViewDelegate>
- (void)buildHeader;
- (void)buildPanel;
- (void)buildSelectionBar;
- (UIButton *)roundButtonWithSymbol:(NSString *)symbol action:(SEL)action;
- (UIButton *)smallTextButton:(NSString *)title color:(UIColor *)color action:(SEL)action;
- (void)loadPath:(NSString *)path;
- (void)reloadPath;
- (void)goBack;
- (void)goForward;
- (void)goUp;
- (void)updateChrome;
- (void)updateChromeWithFriendlyTitle:(NSString *)friendly;
- (void)updateBreadcrumbs;
- (void)updateButtons;
- (void)rebuildVisibleItems;
- (void)updateEmptyView;
- (UIView *)emptyViewWithSymbol:(NSString *)symbol title:(NSString *)title detail:(NSString *)detail retry:(BOOL)retry;
- (void)enterSelectionModeWithPath:(NSString *)path;
- (void)exitSelectionMode;
- (void)updateSelectionBar;
- (NSArray<NSString *> *)orderedSelectedPaths;
- (void)copySelected;
- (void)moveSelected;
- (void)deleteSelected;
- (void)copyCurrentPath;
- (void)filterChanged;
- (void)promptNewFolder;
- (void)promptNewFile;
- (void)promptRename:(DumFileItem *)item;
- (void)promptName:(NSString *)title initial:(NSString *)initial message:(NSString *)message completion:(void (^)(NSString *name))completion;
- (void)deleteItems:(NSArray<NSString *> *)paths;
- (void)pasteClipboard;
- (NSString *)uniqueDestinationForName:(NSString *)name inDirectory:(NSString *)directory;
- (void)showInfo:(DumFileItem *)item;
- (void)showAlert:(NSString *)title message:(NSString *)message;
- (void)toast:(NSString *)text;
- (void)buildMoreMenu:(void (^)(NSArray<UIMenuElement *> *))completion;
- (void)showSortMenu;
- (void)showRootsMenu;
- (void)promptGoToPath;
@end

@implementation DumFilesBrowserViewController {
    NSString *_path;
    NSString *_initialPath;
    NSString *_titleOverride;
    NSString *_directoryError;
    NSArray<DumFileItem *> *_allItems;
    NSArray<DumFileItem *> *_items;
    NSMutableArray<NSString *> *_backStack;
    NSMutableArray<NSString *> *_forwardStack;
    NSString *_filterText;
    BOOL _loading;
    BOOL _selectionMode;
    NSMutableSet<NSString *> *_selectedPaths;

    UITableView *_table;
    DumGlassView *_panel;
    UILabel *_titleLabel;
    UILabel *_microLabel;
    UILabel *_statusLabel;
    UIScrollView *_trailScroll;
    UIStackView *_trailStack;
    UITextField *_filterField;
    UIStackView *_headerStack;
    DumGlassView *_selectionBar;
    UILabel *_selectionLabel;
    UIButton *_copyButton;
    UIButton *_moveButton;
    UIButton *_deleteButton;
    UIButton *_backButton;
    UIButton *_forwardButton;
    UIButton *_upButton;
    UIButton *_newButton;
    UIButton *_sortButton;
    UIButton *_moreButton;
    NSArray<NSArray<NSString *> *> *_roots;
}

- (instancetype)initWithPath:(NSString *)path title:(NSString *)title
{
    if (!(self = [super initWithNibName:nil bundle:nil])) return nil;
    _path = path.length ? path.stringByStandardizingPath : NSHomeDirectory();
    _initialPath = [_path copy];
    _titleOverride = [title copy];
    _backStack = [NSMutableArray new];
    _forwardStack = [NSMutableArray new];
    _selectedPaths = [NSMutableSet new];
    _allItems = @[];
    _items = @[];
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.clearColor;
    self.title = _titleOverride ?: (_path.lastPathComponent.length ? _path.lastPathComponent : @"ROOT");

    DumAuroraView *aurora = [[DumAuroraView alloc] initWithFrame:CGRectZero];
    [self.view addSubview:aurora];
    [NSLayoutConstraint activateConstraints:@[
        [aurora.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [aurora.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [aurora.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [aurora.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];

    [self buildHeader];
    [self buildPanel];
    [self buildSelectionBar];

    _table.refreshControl = [UIRefreshControl new];
    _table.refreshControl.tintColor = DumMint();
    [_table.refreshControl addTarget:self action:@selector(reloadPath) forControlEvents:UIControlEventValueChanged];

    [self loadPath:_path];
}

#pragma mark Build

- (UIButton *)roundButtonWithSymbol:(NSString *)symbol action:(SEL)action
{
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.tintColor = DumText();
    button.backgroundColor = [DumSurface() colorWithAlphaComponent:0.55];
    button.layer.cornerRadius = 21;
    button.layer.cornerCurve = kCACornerCurveContinuous;
    button.layer.borderColor = DumStroke().CGColor;
    button.layer.borderWidth = 0.8;
    [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    [NSLayoutConstraint activateConstraints:@[
        [button.widthAnchor constraintEqualToConstant:42],
        [button.heightAnchor constraintEqualToConstant:42],
    ]];
    if (action) [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (UIButton *)smallTextButton:(NSString *)title color:(UIColor *)color action:(SEL)action
{
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button setTitle:title forState:UIControlStateNormal];
    button.titleLabel.font = DumMono(8.5, UIFontWeightSemibold);
    button.tintColor = color;
    [button.widthAnchor constraintEqualToConstant:52].active = YES;
    if (action) [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)buildHeader
{
    _headerStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    _headerStack.translatesAutoresizingMaskIntoConstraints = NO;
    _headerStack.axis = UILayoutConstraintAxisVertical;
    _headerStack.alignment = UIStackViewAlignmentFill;
    _headerStack.spacing = 8;
    [self.view addSubview:_headerStack];
    [NSLayoutConstraint activateConstraints:@[
        [_headerStack.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [_headerStack.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [_headerStack.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
    ]];

    UIStackView *titleRow = [[UIStackView alloc] initWithFrame:CGRectZero];
    titleRow.axis = UILayoutConstraintAxisHorizontal;
    titleRow.alignment = UIStackViewAlignmentCenter;
    titleRow.spacing = 10;
    UIStackView *titles = [[UIStackView alloc] initWithFrame:CGRectZero];
    titles.axis = UILayoutConstraintAxisVertical;
    titles.spacing = 2;
    _microLabel = DumMicro(@"FILES // LAYER");
    [titles addArrangedSubview:_microLabel];
    _titleLabel = DumLabel(@"", DumDisplay(28.0, UIFontWeightBold), DumText());
    _titleLabel.numberOfLines = 1;
    _titleLabel.adjustsFontSizeToFitWidth = YES;
    _titleLabel.minimumScaleFactor = 0.62;
    [titles addArrangedSubview:_titleLabel];
    [titleRow addArrangedSubview:titles];
    [titles setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIButton *copy = [self roundButtonWithSymbol:@"doc.on.doc" action:@selector(copyCurrentPath)];
    copy.accessibilityLabel = @"Copy current path";
    [titleRow addArrangedSubview:copy];
    [_headerStack addArrangedSubview:titleRow];

    _trailStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    _trailStack.translatesAutoresizingMaskIntoConstraints = NO;
    _trailStack.axis = UILayoutConstraintAxisHorizontal;
    _trailStack.alignment = UIStackViewAlignmentCenter;
    _trailStack.spacing = 3;
    _trailScroll = [[UIScrollView alloc] initWithFrame:CGRectZero];
    _trailScroll.translatesAutoresizingMaskIntoConstraints = NO;
    _trailScroll.showsHorizontalScrollIndicator = NO;
    _trailScroll.alwaysBounceHorizontal = YES;
    [_trailScroll addSubview:_trailStack];
    [NSLayoutConstraint activateConstraints:@[
        [_trailStack.topAnchor constraintEqualToAnchor:_trailScroll.contentLayoutGuide.topAnchor],
        [_trailStack.bottomAnchor constraintEqualToAnchor:_trailScroll.contentLayoutGuide.bottomAnchor],
        [_trailStack.leadingAnchor constraintEqualToAnchor:_trailScroll.contentLayoutGuide.leadingAnchor],
        [_trailStack.trailingAnchor constraintEqualToAnchor:_trailScroll.contentLayoutGuide.trailingAnchor],
        [_trailStack.heightAnchor constraintEqualToAnchor:_trailScroll.frameLayoutGuide.heightAnchor],
    ]];
    DumGlassView *trailGlass = [[DumGlassView alloc] initWithRadius:21];
    [trailGlass.contentView addSubview:_trailScroll];
    [NSLayoutConstraint activateConstraints:@[
        [_trailScroll.leadingAnchor constraintEqualToAnchor:trailGlass.contentView.leadingAnchor constant:8],
        [_trailScroll.trailingAnchor constraintEqualToAnchor:trailGlass.contentView.trailingAnchor constant:-8],
        [_trailScroll.topAnchor constraintEqualToAnchor:trailGlass.contentView.topAnchor constant:4],
        [_trailScroll.bottomAnchor constraintEqualToAnchor:trailGlass.contentView.bottomAnchor constant:-4],
        [trailGlass.heightAnchor constraintEqualToConstant:42],
    ]];
    [_headerStack addArrangedSubview:trailGlass];

    DumGlassView *searchGlass = [[DumGlassView alloc] initWithRadius:21];
    UIImageView *searchIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"magnifyingglass"]];
    searchIcon.translatesAutoresizingMaskIntoConstraints = NO;
    searchIcon.tintColor = DumTextDim();
    searchIcon.contentMode = UIViewContentModeScaleAspectFit;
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
    _filterField.spellCheckingType = UITextSpellCheckingTypeNo;
    _filterField.returnKeyType = UIReturnKeyDone;
    _filterField.clearButtonMode = UITextFieldViewModeWhileEditing;
    _filterField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:@"filter this layer…" attributes:@{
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
    [_headerStack addArrangedSubview:searchGlass];

    UIStackView *actions = [[UIStackView alloc] initWithFrame:CGRectZero];
    actions.axis = UILayoutConstraintAxisHorizontal;
    actions.alignment = UIStackViewAlignmentCenter;
    actions.spacing = 7;
    _backButton = [self roundButtonWithSymbol:@"chevron.left" action:@selector(goBack)];
    _forwardButton = [self roundButtonWithSymbol:@"chevron.right" action:@selector(goForward)];
    _upButton = [self roundButtonWithSymbol:@"arrow.up" action:@selector(goUp)];
    _newButton = [self roundButtonWithSymbol:@"folder.badge.plus" action:@selector(promptNewFolder)];
    _sortButton = [self roundButtonWithSymbol:@"arrow.up.arrow.down" action:@selector(showSortMenu)];
    _moreButton = [self roundButtonWithSymbol:@"ellipsis" action:NULL];
    _moreButton.showsMenuAsPrimaryAction = YES;
    __weak typeof(self) weakSelf = self;
    _moreButton.menu = [UIMenu menuWithChildren:@[[UIDeferredMenuElement elementWithUncachedProvider:^(void (^completion)(NSArray<UIMenuElement *> *)) {
        [weakSelf buildMoreMenu:completion];
    }]]];
    for (UIButton *button in @[_backButton, _forwardButton, _upButton, _newButton, _sortButton, _moreButton])
        [actions addArrangedSubview:button];
    [_headerStack addArrangedSubview:actions];

    _statusLabel = DumLabel(@"", DumMono(9.5, UIFontWeightMedium), DumTextDim());
    _statusLabel.numberOfLines = 1;
    _statusLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [_headerStack addArrangedSubview:_statusLabel];
}

- (void)buildPanel
{
    _panel = [[DumGlassView alloc] initWithRadius:28];
    [self.view addSubview:_panel];
    [NSLayoutConstraint activateConstraints:@[
        [_panel.topAnchor constraintEqualToAnchor:_headerStack.bottomAnchor constant:8],
        [_panel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
        [_panel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        [_panel.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-4],
    ]];

    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.translatesAutoresizingMaskIntoConstraints = NO;
    _table.backgroundColor = UIColor.clearColor;
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.rowHeight = 66;
    _table.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    _table.showsVerticalScrollIndicator = YES;
    _table.indicatorStyle = UIScrollViewIndicatorStyleWhite;
    _table.contentInset = UIEdgeInsetsMake(4, 0, 8, 0);
    _table.dataSource = self;
    _table.delegate = self;
    [_table registerClass:DumFileCell.class forCellReuseIdentifier:@"DumFileCell"];
    [_panel.contentView addSubview:_table];
    [NSLayoutConstraint activateConstraints:@[
        [_table.topAnchor constraintEqualToAnchor:_panel.contentView.topAnchor constant:6],
        [_table.bottomAnchor constraintEqualToAnchor:_panel.contentView.bottomAnchor constant:-6],
        [_table.leadingAnchor constraintEqualToAnchor:_panel.contentView.leadingAnchor constant:2],
        [_table.trailingAnchor constraintEqualToAnchor:_panel.contentView.trailingAnchor constant:-2],
    ]];
}

- (void)buildSelectionBar
{
    _selectionBar = [[DumGlassView alloc] initWithRadius:29];
    _selectionBar.hidden = YES;
    [self.view addSubview:_selectionBar];
    [NSLayoutConstraint activateConstraints:@[
        [_selectionBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [_selectionBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [_selectionBar.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-4],
        [_selectionBar.heightAnchor constraintEqualToConstant:58],
    ]];

    _selectionLabel = DumLabel(@"0 SELECTED", DumMono(9.0, UIFontWeightSemibold), DumTextDim());
    _selectionLabel.textAlignment = NSTextAlignmentLeft;
    _selectionLabel.numberOfLines = 1;
    [_selectionLabel.widthAnchor constraintEqualToConstant:76].active = YES;
    _copyButton = [self smallTextButton:@"COPY" color:DumMint() action:@selector(copySelected)];
    _moveButton = [self smallTextButton:@"MOVE" color:DumIon() action:@selector(moveSelected)];
    _deleteButton = [self smallTextButton:@"DELETE" color:[UIColor colorWithRed:1.0 green:0.36 blue:0.42 alpha:1.0] action:@selector(deleteSelected)];
    UIButton *done = [self smallTextButton:@"DONE" color:DumTextDim() action:@selector(exitSelectionMode)];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[_selectionLabel, _copyButton, _moveButton, _deleteButton, done]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 4;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [_selectionBar.contentView addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.leadingAnchor constraintEqualToAnchor:_selectionBar.contentView.leadingAnchor constant:16],
        [row.trailingAnchor constraintEqualToAnchor:_selectionBar.contentView.trailingAnchor constant:-12],
        [row.centerYAnchor constraintEqualToAnchor:_selectionBar.contentView.centerYAnchor],
    ]];
}

#pragma mark Path

- (void)navigateToPath:(NSString *)path
{
    if (!path.length) return;
    path = path.stringByStandardizingPath;
    if (![path hasPrefix:@"/"]) return;
    if ([path isEqualToString:_path]) { [self reloadPath]; return; }
    [_backStack addObject:_path];
    [_forwardStack removeAllObjects];
    [self loadPath:path];
}

- (void)goBack
{
    if (!_backStack.count) return;
    NSString *previous = _backStack.lastObject;
    [_backStack removeLastObject];
    [_forwardStack addObject:_path];
    [self loadPath:previous];
}

- (void)goForward
{
    if (!_forwardStack.count) return;
    NSString *next = _forwardStack.lastObject;
    [_forwardStack removeLastObject];
    [_backStack addObject:_path];
    [self loadPath:next];
}

- (void)goUp
{
    NSString *parent = _path.stringByDeletingLastPathComponent;
    if (!parent.length || [parent isEqualToString:_path]) return;
    [self navigateToPath:parent];
}

- (void)reloadPath
{
    [self loadPath:_path];
}

- (void)loadPath:(NSString *)path
{
    path = path.stringByStandardizingPath;
    _path = path.length ? path : @"/";
    _filterText = @"";
    _filterField.text = @"";
    _directoryError = nil;
    _loading = YES;
    _allItems = @[];
    _items = @[];
    [self updateChrome];
    [self updateEmptyView];
    [_table reloadData];
    [_table.refreshControl beginRefreshing];

    NSString *loadPath = _path;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *error = nil;
        NSArray<NSString *> *names = wq_list(loadPath, &error);
        NSMutableArray<DumFileItem *> *items = [NSMutableArray new];
        if (names) {
            for (NSString *name in names) {
                if (name.length == 0) continue;
                NSString *full = [loadPath stringByAppendingPathComponent:name];
                DumFileItem *item = [DumFileItem new];
                item.name = name;
                item.path = full;
                struct stat st;
                if (wq_stat(full, &st)) {
                    item.mode = st.st_mode;
                    item.isDirectory = S_ISDIR(st.st_mode);
                    item.isLink = S_ISLNK(st.st_mode);
                    item.size = (unsigned long long)st.st_size;
                    item.date = [NSDate dateWithTimeIntervalSince1970:st.st_mtime];
                } else {
                    item.isDirectory = NO;
                    item.isLink = NO;
                    item.size = 0;
                    item.date = nil;
                }
                [items addObject:item];
            }
        }
        NSString *containerLabel = names ? wq_container_label(loadPath) : nil;
        NSString *friendly = containerLabel.length ? (wq_display_name(containerLabel) ?: containerLabel) : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf->_loading = NO;
            [strongSelf->_table.refreshControl endRefreshing];
            strongSelf->_directoryError = names ? nil : (error ?: @"Access denied. The sandbox extension did not open this layer.");
            strongSelf->_allItems = names ? items : @[];
            [strongSelf rebuildVisibleItems];
            [strongSelf updateChromeWithFriendlyTitle:friendly];
            [strongSelf updateEmptyView];
            [strongSelf->_table reloadData];
        });
    });
}

- (void)updateChrome
{
    NSString *title = nil;
    if (_titleOverride.length && [_path isEqualToString:_initialPath]) title = _titleOverride;
    if (!title.length) title = _path.lastPathComponent.length ? _path.lastPathComponent : @"ROOT";
    _titleLabel.text = title;
    self.title = title;
    [self updateBreadcrumbs];
    [_trailScroll setContentOffset:CGPointMake(MAX(0, _trailScroll.contentSize.width - _trailScroll.bounds.size.width), 0) animated:NO];
    [self updateButtons];
}

- (void)updateChromeWithFriendlyTitle:(NSString *)friendly
{
    if (friendly.length) {
        _titleLabel.text = friendly;
        self.title = friendly;
    }
    [self updateBreadcrumbs];
}

- (void)updateBreadcrumbs
{
    for (UIView *view in _trailStack.arrangedSubviews) {
        [_trailStack removeArrangedSubview:view];
        [view removeFromSuperview];
    }
    NSArray<NSString *> *components = _path.pathComponents;
    NSMutableArray<NSString *> *prefixes = [NSMutableArray new];
    NSString *prefix = @"";
    for (NSString *component in components) {
        if ([component isEqualToString:@"/"]) prefix = @"/";
        else if ([prefix isEqualToString:@"/"]) prefix = [@"/" stringByAppendingString:component];
        else prefix = [prefix stringByAppendingPathComponent:component];
        [prefixes addObject:prefix];
    }
    if (!prefixes.count) [prefixes addObject:@"/"];

    __weak typeof(self) weakSelf = self;
    for (NSUInteger i = 0; i < prefixes.count; i++) {
        NSString *p = prefixes[i];
        NSString *title = [p isEqualToString:@"/"] ? @"ROOT" : p.lastPathComponent;
        BOOL current = i + 1 == prefixes.count;
        UIButtonConfiguration *cfg = [UIButtonConfiguration plainButtonConfiguration];
        cfg.title = title;
        cfg.contentInsets = NSDirectionalEdgeInsetsMake(5, 9, 5, 9);
        cfg.baseForegroundColor = current ? DumMint() : DumTextDim();
        cfg.background.backgroundColor = current ? [DumMint() colorWithAlphaComponent:0.14] : [DumSurface() colorWithAlphaComponent:0.45];
        cfg.background.cornerRadius = 12;
        cfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
            NSMutableDictionary<NSAttributedStringKey, id> *out = [incoming mutableCopy];
            out[NSFontAttributeName] = DumMono(9.0, UIFontWeightSemibold);
            return out;
        };
        UIButton *button = [UIButton buttonWithConfiguration:cfg primaryAction:[UIAction actionWithHandler:^(UIAction *__unused action) {
            [weakSelf navigateToPath:p];
        }]];
        [_trailStack addArrangedSubview:button];
        if (i + 1 < prefixes.count) {
            UILabel *slash = [[UILabel alloc] initWithFrame:CGRectZero];
            slash.text = @"/";
            slash.font = DumMono(9.5, UIFontWeightMedium);
            slash.textColor = [DumTextDim() colorWithAlphaComponent:0.5];
            [_trailStack addArrangedSubview:slash];
        }
    }
}

- (void)updateButtons
{
    _backButton.enabled = _backStack.count > 0;
    _backButton.alpha = _backButton.enabled ? 1.0 : 0.35;
    _forwardButton.enabled = _forwardStack.count > 0;
    _forwardButton.alpha = _forwardButton.enabled ? 1.0 : 0.35;
    _upButton.enabled = ![_path isEqualToString:@"/"];
    _upButton.alpha = _upButton.enabled ? 1.0 : 0.35;
}

#pragma mark Items

- (BOOL)showHidden
{
    return [NSUserDefaults.standardUserDefaults boolForKey:kDumShowHiddenPref];
}

- (void)setShowHidden:(BOOL)show
{
    [NSUserDefaults.standardUserDefaults setBool:show forKey:kDumShowHiddenPref];
    [self rebuildVisibleItems];
    [_table reloadData];
}

- (void)rebuildVisibleItems
{
    NSPredicate *predicate = [NSPredicate predicateWithBlock:^BOOL(DumFileItem *item, NSDictionary *__unused bindings) {
        if (![self showHidden] && [item.name hasPrefix:@"."]) return NO;
        if (self->_filterText.length && [item.name rangeOfString:self->_filterText options:NSCaseInsensitiveSearch].location == NSNotFound) return NO;
        return YES;
    }];
    NSMutableArray<DumFileItem *> *visible = [[_allItems filteredArrayUsingPredicate:predicate] mutableCopy];
    NSInteger key = [NSUserDefaults.standardUserDefaults integerForKey:kDumSortKeyPref];
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    BOOL ascending = [defaults objectForKey:kDumSortAscendingPref] == nil ? YES : [defaults boolForKey:kDumSortAscendingPref];
    [visible sortUsingComparator:^NSComparisonResult(DumFileItem *a, DumFileItem *b) {
        if (a.isDirectory != b.isDirectory) return a.isDirectory ? NSOrderedAscending : NSOrderedDescending;
        NSComparisonResult result = NSOrderedSame;
        if (key == 1) {
            result = [a.date compare:b.date ?: NSDate.distantPast];
        } else if (key == 2) {
            if (a.size < b.size) result = NSOrderedAscending;
            else if (a.size > b.size) result = NSOrderedDescending;
        }
        if (result == NSOrderedSame) result = [a.name localizedCaseInsensitiveCompare:b.name];
        return ascending ? result : (NSComparisonResult)(-result);
    }];
    _items = visible;
    NSUInteger total = 0;
    for (DumFileItem *item in _items) if (!item.isDirectory) total += item.size;
    if (_loading) _statusLabel.text = @"READING LAYER…";
    else if (_directoryError.length) _statusLabel.text = @"LAYER UNAVAILABLE";
    else _statusLabel.text = [NSString stringWithFormat:@"%lu ITEMS  //  %@%@", (unsigned long)_items.count,
                              _filterText.length ? @"FILTERED  //  " : @"", wq_size_text(total)];
    [self updateEmptyView];
    [self updateButtons];
}

- (void)updateEmptyView
{
    if (_loading) {
        _table.backgroundView = [self emptyViewWithSymbol:@"hourglass" title:@"READING LAYER" detail:@"waiting for the extension…" retry:NO];
        return;
    }
    if (_directoryError.length) {
        _table.backgroundView = [self emptyViewWithSymbol:@"exclamationmark.triangle" title:@"LAYER UNAVAILABLE" detail:_directoryError retry:YES];
        return;
    }
    if (!_items.count) {
        _table.backgroundView = [self emptyViewWithSymbol:@"tray" title:_filterText.length ? @"NOTHING MATCHES" : @"EMPTY LAYER"
                                                     detail:_filterText.length ? @"Try another filter." : @"No files live here." retry:NO];
        return;
    }
    _table.backgroundView = nil;
}

- (UIView *)emptyViewWithSymbol:(NSString *)symbol title:(NSString *)title detail:(NSString *)detail retry:(BOOL)retry
{
    UIView *view = [UIView new];
    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 8;
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    icon.tintColor = DumTextDim();
    icon.contentMode = UIViewContentModeScaleAspectFit;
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
    if (retry) {
        __weak typeof(self) weakSelf = self;
        UIButtonConfiguration *cfg = [UIButtonConfiguration tintedButtonConfiguration];
        cfg.title = @"RETRY";
        cfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        cfg.buttonSize = UIButtonConfigurationSizeSmall;
        UIButton *button = [UIButton buttonWithConfiguration:cfg primaryAction:[UIAction actionWithHandler:^(UIAction *__unused action) {
            [weakSelf reloadPath];
        }]];
        button.tintColor = DumMint();
        [stack addArrangedSubview:button];
    }
    [view addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:view.centerYAnchor],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:view.leadingAnchor constant:24],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:view.trailingAnchor constant:-24],
    ]];
    return view;
}

#pragma mark Table

- (NSInteger)tableView:(UITableView *)__unused tableView numberOfRowsInSection:(NSInteger)__unused section
{
    return (NSInteger)_items.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    DumFileCell *cell = [tableView dequeueReusableCellWithIdentifier:@"DumFileCell" forIndexPath:indexPath];
    DumFileItem *item = _items[(NSUInteger)indexPath.row];
    [cell configureWithItem:item selected:[_selectedPaths containsObject:item.path] selectionMode:_selectionMode];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:NO];
    if ((NSUInteger)indexPath.row >= _items.count) return;
    DumFileItem *item = _items[(NSUInteger)indexPath.row];
    if (_selectionMode) {
        if ([_selectedPaths containsObject:item.path]) [_selectedPaths removeObject:item.path];
        else [_selectedPaths addObject:item.path];
        [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        [self updateSelectionBar];
        return;
    }
    if (item.isDirectory && !item.isLink) {
        [self navigateToPath:item.path];
    } else {
        DumPresentAdvancedFile(self, item.path);
    }
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath point:(CGPoint)__unused point
{
    if (_selectionMode || (NSUInteger)indexPath.row >= _items.count) return nil;
    DumFileItem *item = _items[(NSUInteger)indexPath.row];
    __weak typeof(self) weakSelf = self;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *__unused suggested) {
        NSMutableArray<UIMenuElement *> *actions = [NSMutableArray new];
        [actions addObject:[UIAction actionWithTitle:item.isDirectory ? @"Open" : @"Open"
                                                image:[UIImage systemImageNamed:item.isDirectory ? @"folder" : @"arrow.up.right.square"]
                                           identifier:nil handler:^(UIAction *__unused action) {
            if (item.isDirectory && !item.isLink) [weakSelf navigateToPath:item.path];
            else DumPresentAdvancedFile(weakSelf, item.path);
        }]];
        [actions addObject:[UIAction actionWithTitle:@"Open in Advanced"
                                                image:[UIImage systemImageNamed:@"wrench.and.screwdriver"]
                                           identifier:nil handler:^(UIAction *__unused action) {
            if (item.isDirectory && !item.isLink) DumPresentAdvancedBrowser(weakSelf, item.path);
            else DumPresentAdvancedFile(weakSelf, item.path);
        }]];
        [actions addObject:[UIAction actionWithTitle:@"Select"
                                                image:[UIImage systemImageNamed:@"checkmark.circle"]
                                           identifier:nil handler:^(UIAction *__unused action) {
            [weakSelf enterSelectionModeWithPath:item.path];
        }]];
        [actions addObject:[UIAction actionWithTitle:@"Copy Path" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil
                                            handler:^(UIAction *__unused action) { UIPasteboard.generalPasteboard.string = item.path; }]];
        [actions addObject:[UIAction actionWithTitle:@"Copy" image:[UIImage systemImageNamed:@"plus.square.on.square"] identifier:nil
                                            handler:^(UIAction *__unused action) {
            gDumClipboardPaths = @[item.path];
            gDumClipboardMove = NO;
            [weakSelf toast:@"Copied to clipboard"];
        }]];
        [actions addObject:[UIAction actionWithTitle:@"Move" image:[UIImage systemImageNamed:@"arrow.right.square"] identifier:nil
                                            handler:^(UIAction *__unused action) {
            gDumClipboardPaths = @[item.path];
            gDumClipboardMove = YES;
            [weakSelf toast:@"Move: open a destination and Paste"];
        }]];
        [actions addObject:[UIAction actionWithTitle:@"Rename" image:[UIImage systemImageNamed:@"pencil"] identifier:nil
                                            handler:^(UIAction *__unused action) { [weakSelf promptRename:item]; }]];
        UIAction *deleteAction = [UIAction actionWithTitle:@"Delete" image:[UIImage systemImageNamed:@"trash"] identifier:nil
                                                   handler:^(UIAction *__unused action) { [weakSelf deleteItems:@[item.path]]; }];
        deleteAction.attributes = UIMenuElementAttributesDestructive;
        [actions addObject:deleteAction];
        [actions addObject:[UIAction actionWithTitle:@"Info" image:[UIImage systemImageNamed:@"info.circle"] identifier:nil
                                            handler:^(UIAction *__unused action) { [weakSelf showInfo:item]; }]];
        return [UIMenu menuWithChildren:actions];
    }];
}

#pragma mark Selection

- (void)enterSelectionModeWithPath:(NSString *)path
{
    _selectionMode = YES;
    if (path) [_selectedPaths addObject:path];
    [self updateSelectionBar];
    [_table reloadData];
}

- (void)exitSelectionMode
{
    _selectionMode = NO;
    [_selectedPaths removeAllObjects];
    [self updateSelectionBar];
    [_table reloadData];
}

- (void)updateSelectionBar
{
    _selectionBar.hidden = !_selectionMode;
    NSUInteger count = _selectedPaths.count;
    _selectionLabel.text = [NSString stringWithFormat:@"%lu SELECTED", (unsigned long)count];
    BOOL has = count > 0;
    _copyButton.enabled = has;
    _moveButton.enabled = has;
    _deleteButton.enabled = has;
    _copyButton.alpha = has ? 1.0 : 0.35;
    _moveButton.alpha = has ? 1.0 : 0.35;
    _deleteButton.alpha = has ? 1.0 : 0.35;
    _table.contentInset = UIEdgeInsetsMake(4, 0, _selectionMode ? 72 : 8, 0);
}

- (NSArray<NSString *> *)orderedSelectedPaths
{
    NSMutableArray<NSString *> *ordered = [NSMutableArray new];
    for (DumFileItem *item in _items)
        if ([_selectedPaths containsObject:item.path]) [ordered addObject:item.path];
    return ordered;
}

- (void)copySelected
{
    NSArray<NSString *> *paths = [self orderedSelectedPaths];
    if (!paths.count) return;
    gDumClipboardPaths = [paths copy];
    gDumClipboardMove = NO;
    [self exitSelectionMode];
    [self toast:@"Copied. Open a destination and Paste."];
}

- (void)moveSelected
{
    NSArray<NSString *> *paths = [self orderedSelectedPaths];
    if (!paths.count) return;
    gDumClipboardPaths = [paths copy];
    gDumClipboardMove = YES;
    [self exitSelectionMode];
    [self toast:@"Move: open a destination and Paste."];
}

- (void)deleteSelected
{
    NSArray<NSString *> *paths = [self orderedSelectedPaths];
    if (!paths.count) return;
    [self deleteItems:paths];
}

#pragma mark Actions

- (void)copyCurrentPath
{
    UIPasteboard.generalPasteboard.string = _path;
    [self toast:@"Path copied"];
}

- (void)filterChanged
{
    _filterText = _filterField.text ?: @"";
    [self rebuildVisibleItems];
    [_table reloadData];
}

- (void)promptNewFolder
{
    [self promptName:@"New Folder" initial:@"" message:@"Create it inside the current layer." completion:^(NSString *name) {
        NSString *path = [_path stringByAppendingPathComponent:name];
        NSString *error = nil;
        if (wq_create_dir(path, &error)) {
            [self reloadPath];
            [self toast:@"Folder created"];
        } else {
            [self showAlert:@"Could not create folder" message:error ?: @"Unknown error"];
        }
    }];
}

- (void)promptNewFile
{
    [self promptName:@"New File" initial:@"" message:@"Create an empty file inside the current layer." completion:^(NSString *name) {
        NSString *path = [_path stringByAppendingPathComponent:name];
        NSString *error = nil;
        if (wq_create_file(path, [NSData data], &error)) {
            [self reloadPath];
            [self toast:@"File created"];
        } else {
            [self showAlert:@"Could not create file" message:error ?: @"Unknown error"];
        }
    }];
}

- (void)promptRename:(DumFileItem *)item
{
    [self promptName:@"Rename" initial:item.name message:nil completion:^(NSString *name) {
        NSString *error = nil;
        if (wq_rename(item.path, name, &error)) {
            [self reloadPath];
            [self toast:@"Renamed"];
        } else {
            [self showAlert:@"Could not rename" message:error ?: @"Unknown error"];
        }
    }];
}

- (void)promptName:(NSString *)title initial:(NSString *)initial message:(NSString *)message completion:(void (^)(NSString *name))completion
{
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = initial;
        field.font = DumMono(13.0, UIFontWeightRegular);
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *__unused action) {
        NSString *name = weakAlert.textFields.firstObject.text;
        name = [name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (!name.length || [name containsString:@"/"]) return;
        if (completion) completion(name);
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)deleteItems:(NSArray<NSString *> *)paths
{
    if (!paths.count) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Delete %lu item%@?", (unsigned long)paths.count, paths.count == 1 ? @"" : @"s"]
                                                                    message:@"The engine keeps a backup before deleting."
                                                             preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *__unused action) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSMutableArray<NSString *> *errors = [NSMutableArray new];
            for (NSString *path in paths) {
                struct stat st;
                BOOL exists = wq_stat(path, &st);
                NSString *error = nil;
                BOOL ok = exists && (S_ISDIR(st.st_mode)
                    ? wq_delete_tree(path, nil, nil, NULL, NULL, &error)
                    : wq_delete(path, &error));
                if (!ok) [errors addObject:[NSString stringWithFormat:@"%@: %@", path.lastPathComponent, error ?: @"failed"]];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                typeof(self) strongSelf = weakSelf;
                if (!strongSelf) return;
                [strongSelf exitSelectionMode];
                [strongSelf reloadPath];
                if (errors.count) [strongSelf showAlert:@"Some items could not be deleted" message:[errors componentsJoinedByString:@"\n"]];
                else [strongSelf toast:@"Deleted"];
            });
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)pasteClipboard
{
    NSArray<NSString *> *paths = gDumClipboardPaths;
    if (!paths.count) { [self toast:@"Clipboard is empty"]; return; }
    BOOL move = gDumClipboardMove;
    NSString *destination = _path;
    __weak typeof(self) weakSelf = self;
    [self toast:move ? @"Moving…" : @"Pasting…"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableArray<NSString *> *errors = [NSMutableArray new];
        NSUInteger done = 0;
        for (NSString *source in paths) {
            struct stat st;
            if (!wq_stat(source, &st)) {
                [errors addObject:[NSString stringWithFormat:@"%@: source missing", source.lastPathComponent]];
                continue;
            }
            BOOL directory = S_ISDIR(st.st_mode);
            NSString *name = source.lastPathComponent;
            NSString *target = nil;
            NSString *error = nil;
            if (move) {
                if (directory) {
                    if (!wq_move(source, destination, &error)) {
                        [errors addObject:[NSString stringWithFormat:@"%@: %@", name, error ?: @"move failed"]];
                        continue;
                    }
                } else {
                    if (!wq_move(source, destination, &error)) {
                        [errors addObject:[NSString stringWithFormat:@"%@: %@", name, error ?: @"move failed"]];
                        continue;
                    }
                }
                done++;
                continue;
            }
            target = [weakSelf uniqueDestinationForName:name inDirectory:destination];
            if (directory) {
                if (!wq_copy_tree_new(source, target, nil, &error)) {
                    [errors addObject:[NSString stringWithFormat:@"%@: %@", name, error ?: @"copy failed"]];
                    continue;
                }
            } else {
                if (!wq_write_from_file(target, source, &error)) {
                    [errors addObject:[NSString stringWithFormat:@"%@: %@", name, error ?: @"copy failed"]];
                    continue;
                }
            }
            done++;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) strongSelf = weakSelf;
            if (!strongSelf) return;
            if (move) { gDumClipboardPaths = nil; gDumClipboardMove = NO; }
            [strongSelf reloadPath];
            if (errors.count) [strongSelf showAlert:@"Paste finished with errors" message:[errors componentsJoinedByString:@"\n"]];
            else [strongSelf toast:[NSString stringWithFormat:@"%lu item(s) pasted", (unsigned long)done]];
        });
    });
}

- (NSString *)uniqueDestinationForName:(NSString *)name inDirectory:(NSString *)directory
{
    NSString *candidate = [directory stringByAppendingPathComponent:name];
    struct stat st;
    if (!wq_stat(candidate, &st)) return candidate;
    NSString *base = name.stringByDeletingPathExtension;
    NSString *ext = name.pathExtension;
    for (NSUInteger i = 1; i < 10000; i++) {
        NSString *next = ext.length ? [NSString stringWithFormat:@"%@ %lu.%@", base, (unsigned long)i, ext]
                                    : [NSString stringWithFormat:@"%@ %lu", base, (unsigned long)i];
        candidate = [directory stringByAppendingPathComponent:next];
        if (!wq_stat(candidate, &st)) return candidate;
    }
    return [directory stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-%@", name, [NSUUID UUID].UUIDString]];
}

- (void)showInfo:(DumFileItem *)item
{
    struct stat st;
    NSString *detail = item.path;
    if (wq_stat(item.path, &st)) {
        detail = [NSString stringWithFormat:@"%@\n\n%@\n%@\n%@\n\n%@",
                  item.path,
                  S_ISDIR(st.st_mode) ? @"type: directory" : (S_ISLNK(st.st_mode) ? @"type: symbolic link" : @"type: file"),
                  [NSString stringWithFormat:@"size: %@ (%llu bytes)", wq_size_text((unsigned long long)st.st_size), (unsigned long long)st.st_size],
                  [NSString stringWithFormat:@"modified: %@", DumDateText([NSDate dateWithTimeIntervalSince1970:st.st_mtime])],
                  [NSString stringWithFormat:@"mode: %o", st.st_mode & 07777]];
        if (S_ISLNK(st.st_mode)) {
            char target[PATH_MAX];
            ssize_t n = readlink(item.path.fileSystemRepresentation, target, sizeof(target) - 1);
            if (n > 0) {
                target[n] = 0;
                detail = [detail stringByAppendingFormat:@"\n\ntarget: %s", target];
            }
        }
    }
    [self showAlert:item.name message:detail];
}

- (void)showAlert:(NSString *)title message:(NSString *)message
{
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)toast:(NSString *)text
{
    if (!text.length) return;
    UIView *box = [UIView new];
    box.translatesAutoresizingMaskIntoConstraints = NO;
    box.backgroundColor = [DumSurface() colorWithAlphaComponent:0.96];
    box.layer.cornerRadius = 18;
    box.layer.cornerCurve = kCACornerCurveContinuous;
    box.layer.borderColor = DumStroke().CGColor;
    box.layer.borderWidth = 0.8;
    UILabel *label = DumLabel(text, DumMono(9.5, UIFontWeightSemibold), DumText());
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 2;
    [box addSubview:label];
    [self.view addSubview:box];
    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:box.topAnchor constant:9],
        [label.bottomAnchor constraintEqualToAnchor:box.bottomAnchor constant:-9],
        [label.leadingAnchor constraintEqualToAnchor:box.leadingAnchor constant:14],
        [label.trailingAnchor constraintEqualToAnchor:box.trailingAnchor constant:-14],
        [box.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [box.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-74],
        [box.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:20],
        [box.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-20],
    ]];
    box.alpha = 0.0;
    [UIView animateWithDuration:0.2 animations:^{ box.alpha = 1.0; }];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [UIView animateWithDuration:0.25 animations:^{ box.alpha = 0.0; } completion:^(BOOL __unused finished) {
            [box removeFromSuperview];
        }];
    });
}

#pragma mark Menus

- (void)buildMoreMenu:(void (^)(NSArray<UIMenuElement *> *))completion
{
    NSMutableArray<UIMenuElement *> *items = [NSMutableArray new];
    __weak typeof(self) weakSelf = self;
    [items addObject:[UIAction actionWithTitle:@"New Folder" image:[UIImage systemImageNamed:@"folder.badge.plus"] identifier:nil
                                       handler:^(UIAction *__unused action) { [weakSelf promptNewFolder]; }]];
    [items addObject:[UIAction actionWithTitle:@"New File" image:[UIImage systemImageNamed:@"doc.badge.plus"] identifier:nil
                                       handler:^(UIAction *__unused action) { [weakSelf promptNewFile]; }]];
    if (gDumClipboardPaths.count) {
        NSString *title = gDumClipboardMove ? [NSString stringWithFormat:@"Paste Move (%lu)", (unsigned long)gDumClipboardPaths.count]
                                            : [NSString stringWithFormat:@"Paste Copy (%lu)", (unsigned long)gDumClipboardPaths.count];
        [items addObject:[UIAction actionWithTitle:title image:[UIImage systemImageNamed:@"doc.on.clipboard"] identifier:nil
                                           handler:^(UIAction *__unused action) { [weakSelf pasteClipboard]; }]];
    }
    [items addObject:[UIAction actionWithTitle:@"Go to Path…" image:[UIImage systemImageNamed:@"arrow.right.circle"] identifier:nil
                                       handler:^(UIAction *__unused action) { [weakSelf promptGoToPath]; }]];
    [items addObject:[UIAction actionWithTitle:@"Jump to…" image:[UIImage systemImageNamed:@"location.circle"] identifier:nil
                                       handler:^(UIAction *__unused action) { [weakSelf showRootsMenu]; }]];
    UIAction *hidden = [UIAction actionWithTitle:@"Show Hidden Files" image:[UIImage systemImageNamed:@"eye"] identifier:nil
                                         handler:^(UIAction *__unused action) { [weakSelf setShowHidden:![weakSelf showHidden]]; }];
    hidden.state = [self showHidden] ? UIMenuElementStateOn : UIMenuElementStateOff;
    [items addObject:hidden];
    [items addObject:[UIAction actionWithTitle:@"Select" image:[UIImage systemImageNamed:@"checkmark.circle"] identifier:nil
                                       handler:^(UIAction *__unused action) { [weakSelf enterSelectionModeWithPath:nil]; }]];
    [items addObject:[UIAction actionWithTitle:@"Open in Advanced" image:[UIImage systemImageNamed:@"wrench.and.screwdriver"] identifier:nil
                                       handler:^(UIAction *__unused action) {
        typeof(self) strongSelf = weakSelf;
        if (strongSelf) DumPresentAdvancedBrowser(strongSelf, strongSelf->_path);
    }]];
    [items addObject:[UIAction actionWithTitle:@"Refresh" image:[UIImage systemImageNamed:@"arrow.clockwise"] identifier:nil
                                       handler:^(UIAction *__unused action) { [weakSelf reloadPath]; }]];
    completion(items);
}

- (void)showSortMenu
{
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSInteger currentKey = [defaults integerForKey:kDumSortKeyPref];
    BOOL currentAsc = [defaults objectForKey:kDumSortAscendingPref] == nil ? YES : [defaults boolForKey:kDumSortAscendingPref];
    NSArray<NSArray *> *options = @[
        @[@"Name A–Z", @0, @YES],
        @[@"Name Z–A", @0, @NO],
        @[@"Newest first", @1, @NO],
        @[@"Oldest first", @1, @YES],
        @[@"Largest first", @2, @NO],
        @[@"Smallest first", @2, @YES],
    ];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Sort Layer" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSArray *option in options) {
        NSInteger key = [option[1] integerValue];
        BOOL asc = [option[2] boolValue];
        NSString *title = option[0];
        if (key == currentKey && asc == currentAsc) title = [title stringByAppendingString:@"  ✓"];
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *__unused action) {
            [defaults setInteger:key forKey:kDumSortKeyPref];
            [defaults setBool:asc forKey:kDumSortAscendingPref];
            [self rebuildVisibleItems];
            [self->_table reloadData];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = _sortButton ?: self.view;
    sheet.popoverPresentationController.sourceRect = (_sortButton ?: self.view).bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)showRootsMenu
{
    NSArray<NSArray<NSString *> *> *roots = @[
        @[@"App Sandbox", NSHomeDirectory()],
        @[@"App Data", @"/private/var/mobile/Containers/Data/Application"],
        @[@"App Groups", @"/private/var/mobile/Containers/Shared/AppGroup"],
        @[@"Extension Data", @"/private/var/mobile/Containers/Data/PluginKitPlugin"],
        @[@"Internal Daemons", @"/private/var/mobile/Containers/Data/InternalDaemon"],
        @[@"Mobile Home", @"/private/var/mobile"],
        @[@"Media", @"/private/var/mobile/Media"],
        @[@"Library", @"/private/var/mobile/Library"],
        @[@"Containers", @"/private/var/containers"],
        @[@"App Bundles", @"/private/var/containers/Bundle/Application"],
        @[@"System Data", @"/private/var/containers/Data/System"],
        @[@"System Groups", @"/private/var/containers/Shared/SystemGroup"],
    ];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Jump to Layer" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSArray<NSString *> *root in roots) {
        [sheet addAction:[UIAlertAction actionWithTitle:root[0] style:UIAlertActionStyleDefault handler:^(UIAlertAction *__unused action) {
            [self navigateToPath:root[1]];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = _moreButton ?: self.view;
    sheet.popoverPresentationController.sourceRect = (_moreButton ?: self.view).bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)promptGoToPath
{
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Go to Path" message:@"An absolute path" preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"/private/var/mobile/…";
        field.font = DumMono(13.0, UIFontWeightRegular);
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"Go" style:UIAlertActionStyleDefault handler:^(UIAlertAction *__unused action) {
        NSString *path = [weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (![path hasPrefix:@"/"]) return;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            struct stat st;
            BOOL exists = wq_stat(path, &st);
            BOOL isDir = exists && S_ISDIR(st.st_mode);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!exists) [self showAlert:@"Not found" message:path];
                else if (isDir) [self navigateToPath:path];
                else DumPresentAdvancedFile(self, path);
            });
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
