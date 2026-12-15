//
//  DumVaultViewController.m
//  Dum Files
//

#import "DumVaultViewController.h"
#import "DumDesign.h"
#import "DumRootController.h"
#import "DumBridge.h"
#import "WQAccess.h"

@implementation DumVaultViewController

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
    titles.spacing = 4;
    [titles addArrangedSubview:DumMicro(@"VAULT // RESTORE")];
    [titles addArrangedSubview:DumLabel(@"Keep a way back.", DumDisplay(32.0, UIFontWeightBold), DumText())];
    [titles addArrangedSubview:DumLabel(@"File backups, app backups and recently deleted.", DumMono(9.5, UIFontWeightMedium), DumTextDim())];
    [titleRow addArrangedSubview:titles];
    [titles setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [stack addArrangedSubview:titleRow];

    DumGlassView *panel = [[DumGlassView alloc] initWithRadius:26];
    UIStackView *rows = [[UIStackView alloc] initWithFrame:CGRectZero];
    rows.translatesAutoresizingMaskIntoConstraints = NO;
    rows.axis = UILayoutConstraintAxisVertical;
    rows.spacing = 3;
    [panel.contentView addSubview:rows];
    [NSLayoutConstraint activateConstraints:@[
        [rows.topAnchor constraintEqualToAnchor:panel.contentView.topAnchor constant:8],
        [rows.bottomAnchor constraintEqualToAnchor:panel.contentView.bottomAnchor constant:-8],
        [rows.leadingAnchor constraintEqualToAnchor:panel.contentView.leadingAnchor constant:6],
        [rows.trailingAnchor constraintEqualToAnchor:panel.contentView.trailingAnchor constant:-6],
    ]];

    DumRowButton *fileBackups = [[DumRowButton alloc] initWithTitle:@"File Backups"
                                                           subtitle:wq_backup_root() ?: @"Documents/AppBackups"
                                                             symbol:@"folder.fill"
                                                               tone:DumMint()];
    [fileBackups addTarget:self action:@selector(openFileBackups) forControlEvents:UIControlEventTouchUpInside];
    [rows addArrangedSubview:fileBackups];

    DumRowButton *appBackups = [[DumRowButton alloc] initWithTitle:@"App Backups"
                                                          subtitle:wq_app_backup_root() ?: @"Documents/AppBackups"
                                                            symbol:@"archivebox.fill"
                                                              tone:DumViolet()];
    [appBackups addTarget:self action:@selector(openAppBackups) forControlEvents:UIControlEventTouchUpInside];
    [rows addArrangedSubview:appBackups];

    DumRowButton *recent = [[DumRowButton alloc] initWithTitle:@"Recently Deleted"
                                                       subtitle:@"restore or permanently remove"
                                                         symbol:@"clock.arrow.circlepath"
                                                           tone:DumSolar()];
    [recent addTarget:self action:@selector(openRecentlyDeleted) forControlEvents:UIControlEventTouchUpInside];
    [rows addArrangedSubview:recent];
    [stack addArrangedSubview:panel];

    DumGlassView *note = [[DumGlassView alloc] initWithRadius:24];
    UILabel *noteLabel = DumLabel(@"Deleted and overwritten files are copied to the vault first. The engine keeps these copies until you remove them here.",
                                  DumMono(9.5, UIFontWeightMedium), DumTextDim());
    noteLabel.numberOfLines = 0;
    [note.contentView addSubview:noteLabel];
    [NSLayoutConstraint activateConstraints:@[
        [noteLabel.topAnchor constraintEqualToAnchor:note.contentView.topAnchor constant:14],
        [noteLabel.bottomAnchor constraintEqualToAnchor:note.contentView.bottomAnchor constant:-14],
        [noteLabel.leadingAnchor constraintEqualToAnchor:note.contentView.leadingAnchor constant:16],
        [noteLabel.trailingAnchor constraintEqualToAnchor:note.contentView.trailingAnchor constant:-16],
    ]];
    [stack addArrangedSubview:note];
}

- (void)goBack
{
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)openFileBackups
{
    [NSFileManager.defaultManager createDirectoryAtPath:wq_backup_root() withIntermediateDirectories:YES attributes:nil error:nil];
    [self.dumRootController openFilesAtPath:wq_backup_root()];
}

- (void)openAppBackups
{
    [NSFileManager.defaultManager createDirectoryAtPath:wq_app_backup_root() withIntermediateDirectories:YES attributes:nil error:nil];
    [self.dumRootController openFilesAtPath:wq_app_backup_root()];
}

- (void)openRecentlyDeleted
{
    DumPresentRecentlyDeleted(self);
}

@end
