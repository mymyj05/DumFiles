//
//  DumDesign.m
//  Dum Files
//

#import "DumDesign.h"
#import "WQDumUI.h"

#import <math.h>

static UIColor *DumRGB(CGFloat r, CGFloat g, CGFloat b, CGFloat a)
{
    return [UIColor colorWithRed:r green:g blue:b alpha:a];
}

UIColor *DumInk(void)      { return DumRGB(0.020, 0.027, 0.047, 1.0); }
UIColor *DumSurface(void)  { return DumRGB(0.055, 0.078, 0.122, 1.0); }
UIColor *DumMint(void)     { return DumRGB(0.549, 0.961, 0.796, 1.0); }
UIColor *DumIon(void)      { return DumRGB(0.482, 0.831, 1.000, 1.0); }
UIColor *DumViolet(void)   { return DumRGB(0.718, 0.612, 1.000, 1.0); }
UIColor *DumSolar(void)    { return DumRGB(1.000, 0.827, 0.478, 1.0); }
UIColor *DumText(void)     { return DumRGB(0.957, 0.973, 1.000, 1.0); }
UIColor *DumTextDim(void)  { return DumRGB(0.576, 0.627, 0.722, 1.0); }
UIColor *DumStroke(void)   { return [UIColor colorWithWhite:1.0 alpha:0.14]; }

UIColor *DumTone(NSString *tone)
{
    if ([tone isEqualToString:@"mint"]) return DumMint();
    if ([tone isEqualToString:@"ion"]) return DumIon();
    if ([tone isEqualToString:@"violet"]) return DumViolet();
    if ([tone isEqualToString:@"solar"]) return DumSolar();
    if ([tone isEqualToString:@"rose"]) return DumRGB(1.000, 0.565, 0.722, 1.0);
    if ([tone isEqualToString:@"gray"]) return DumTextDim();
    return DumIon();
}

NSString *DumHexColor(NSString *tone)
{
    if ([tone isEqualToString:@"mint"]) return @"#8CF5CB";
    if ([tone isEqualToString:@"ion"]) return @"#7BD4FF";
    if ([tone isEqualToString:@"violet"]) return @"#B79CFF";
    if ([tone isEqualToString:@"solar"]) return @"#FFD37A";
    if ([tone isEqualToString:@"rose"]) return @"#FF90B8";
    return @"#93A0B8";
}

UIFont *DumDisplay(CGFloat size, UIFontWeight weight)
{
    UIFont *base = [UIFont systemFontOfSize:size weight:weight];
    UIFontDescriptor *descriptor = [base.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
    return descriptor ? [UIFont fontWithDescriptor:descriptor size:size] : base;
}

UIFont *DumMono(CGFloat size, UIFontWeight weight)
{
    return [UIFont monospacedSystemFontOfSize:size weight:weight];
}

UILabel *DumLabel(NSString *text, UIFont *font, UIColor *color)
{
    UILabel *label = [UILabel new];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = text;
    label.font = font;
    label.textColor = color;
    label.numberOfLines = 0;
    return label;
}

UILabel *DumMicro(NSString *text)
{
    UILabel *label = [UILabel new];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.attributedText = [[NSAttributedString alloc] initWithString:[text uppercaseString] attributes:@{
        NSFontAttributeName: DumMono(10.0, UIFontWeightSemibold),
        NSForegroundColorAttributeName: DumTextDim(),
        NSKernAttributeName: @1.7,
    }];
    return label;
}

#pragma mark - Aurora

@implementation DumAuroraView {
    CAGradientLayer *_base;
    NSMutableArray<CAGradientLayer *> *_blobs;
    BOOL _animating;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    if (!(self = [super initWithFrame:frame])) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.userInteractionEnabled = NO;
    self.layer.masksToBounds = YES;

    _base = [CAGradientLayer layer];
    _base.colors = @[
        (id)DumInk().CGColor,
        (id)DumRGB(0.027, 0.051, 0.086, 1.0).CGColor,
        (id)DumRGB(0.020, 0.025, 0.044, 1.0).CGColor,
    ];
    _base.locations = @[@0.0, @0.45, @1.0];
    _base.startPoint = CGPointMake(0.0, 0.0);
    _base.endPoint = CGPointMake(1.0, 1.0);
    [self.layer addSublayer:_base];

    _blobs = [NSMutableArray new];
    NSArray<UIColor *> *colors = @[DumMint(), DumIon(), DumViolet(), DumSolar()];
    for (NSUInteger i = 0; i < colors.count; i++) {
        CAGradientLayer *blob = [CAGradientLayer layer];
        blob.type = kCAGradientLayerRadial;
        UIColor *c = colors[i];
        blob.colors = @[
            (id)[c colorWithAlphaComponent:i == 3 ? 0.20 : 0.52].CGColor,
            (id)[c colorWithAlphaComponent:i == 3 ? 0.06 : 0.16].CGColor,
            (id)UIColor.clearColor.CGColor,
        ];
        blob.locations = @[@0.0, @0.55, @1.0];
        blob.startPoint = CGPointMake(0.5, 0.5);
        blob.endPoint = CGPointMake(1.0, 1.0);
        [self.layer addSublayer:blob];
        [_blobs addObject:blob];
    }
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    _base.frame = self.bounds;
    CGSize size = self.bounds.size;
    if (size.width <= 0 || size.height <= 0) return;
    NSArray<NSValue *> *anchors = @[
        [NSValue valueWithCGPoint:CGPointMake(0.08, 0.16)],
        [NSValue valueWithCGPoint:CGPointMake(0.96, 0.20)],
        [NSValue valueWithCGPoint:CGPointMake(0.58, 0.88)],
        [NSValue valueWithCGPoint:CGPointMake(0.02, 0.78)],
    ];
    CGFloat side = MAX(size.width, size.height) * (size.width > 700 ? 0.62 : 0.94);
    for (NSUInteger i = 0; i < _blobs.count; i++) {
        CGPoint anchor = anchors[i].CGPointValue;
        _blobs[i].bounds = CGRectMake(0, 0, side, side);
        _blobs[i].position = CGPointMake(size.width * anchor.x, size.height * anchor.y);
        _blobs[i].cornerRadius = side * 0.5;
    }
    if (!_animating) {
        _animating = YES;
        for (NSUInteger i = 0; i < _blobs.count; i++) {
            CAGradientLayer *blob = _blobs[i];
            CABasicAnimation *drift = [CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
            drift.fromValue = @(-42.0 - i * 8.0);
            drift.toValue = @(42.0 + i * 8.0);
            drift.duration = 22.0 + i * 7.0;
            drift.autoreverses = YES;
            drift.repeatCount = INFINITY;
            drift.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            [blob addAnimation:drift forKey:@"dum.drift.x"];

            CABasicAnimation *rise = [CABasicAnimation animationWithKeyPath:@"transform.translation.y"];
            rise.fromValue = @(18.0);
            rise.toValue = @(-32.0);
            rise.duration = 27.0 + i * 5.0;
            rise.autoreverses = YES;
            rise.repeatCount = INFINITY;
            rise.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            [blob addAnimation:rise forKey:@"dum.drift.y"];
        }
    }
}

@end

#pragma mark - Glass

@implementation DumGlassView {
    UIVisualEffectView *_effect;
    CAGradientLayer *_sheen;
}

- (instancetype)initWithRadius:(CGFloat)radius
{
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.layer.cornerRadius = radius;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.clipsToBounds = YES;
    self.backgroundColor = [DumInk() colorWithAlphaComponent:0.34];

    _effect = [[UIVisualEffectView alloc] initWithEffect:WQDumGlassEffect()];
    _effect.translatesAutoresizingMaskIntoConstraints = NO;
    _effect.userInteractionEnabled = NO;
    [self addSubview:_effect];

    UIView *sheenView = [UIView new];
    sheenView.translatesAutoresizingMaskIntoConstraints = NO;
    sheenView.userInteractionEnabled = NO;
    sheenView.backgroundColor = UIColor.clearColor;
    _sheen = [CAGradientLayer layer];
    _sheen.colors = @[
        (id)[UIColor colorWithWhite:1.0 alpha:0.12].CGColor,
        (id)[UIColor colorWithWhite:1.0 alpha:0.02].CGColor,
        (id)UIColor.clearColor.CGColor,
    ];
    _sheen.locations = @[@0.0, @0.36, @1.0];
    _sheen.startPoint = CGPointMake(0.0, 0.0);
    _sheen.endPoint = CGPointMake(0.7, 1.0);
    [sheenView.layer addSublayer:_sheen];
    [self addSubview:sheenView];

    _contentView = [UIView new];
    _contentView.translatesAutoresizingMaskIntoConstraints = NO;
    _contentView.backgroundColor = UIColor.clearColor;
    [self addSubview:_contentView];

    [NSLayoutConstraint activateConstraints:@[
        [_effect.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_effect.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_effect.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_effect.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [sheenView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [sheenView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [sheenView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [sheenView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_contentView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_contentView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_contentView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_contentView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
    ]];

    self.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.13].CGColor;
    self.layer.borderWidth = 0.8;
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _sheen.frame = self.bounds;
    [CATransaction commit];
}

@end

#pragma mark - Orbit

@implementation DumOrbitView {
    UIView *_ringView;
    CAShapeLayer *_dashRing;
    CAShapeLayer *_mintArc;
    CAShapeLayer *_violetArc;
    DumGlassView *_core;
    UIImageView *_drop;
    UILabel *_status;
    UILabel *_detail;
    BOOL _animated;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    if (!(self = [super initWithFrame:frame])) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;

    _ringView = [UIView new];
    _ringView.userInteractionEnabled = NO;
    [self addSubview:_ringView];

    _dashRing = [CAShapeLayer layer];
    _dashRing.fillColor = nil;
    _dashRing.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.20].CGColor;
    _dashRing.lineWidth = 1.0;
    _dashRing.lineDashPattern = @[@2, @7];
    [_ringView.layer addSublayer:_dashRing];

    _mintArc = [CAShapeLayer layer];
    _mintArc.fillColor = nil;
    _mintArc.strokeColor = DumMint().CGColor;
    _mintArc.lineWidth = 2.0;
    _mintArc.lineCap = kCALineCapRound;
    [_ringView.layer addSublayer:_mintArc];

    _violetArc = [CAShapeLayer layer];
    _violetArc.fillColor = nil;
    _violetArc.strokeColor = [DumViolet() colorWithAlphaComponent:0.85].CGColor;
    _violetArc.lineWidth = 1.5;
    _violetArc.lineCap = kCALineCapRound;
    [_ringView.layer addSublayer:_violetArc];

    _core = [[DumGlassView alloc] initWithRadius:46];
    _core.userInteractionEnabled = NO;
    [self addSubview:_core];
    _drop = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"drop.fill"]];
    _drop.translatesAutoresizingMaskIntoConstraints = NO;
    _drop.contentMode = UIViewContentModeScaleAspectFit;
    _drop.tintColor = DumMint();
    [_core.contentView addSubview:_drop];
    [NSLayoutConstraint activateConstraints:@[
        [_drop.centerXAnchor constraintEqualToAnchor:_core.contentView.centerXAnchor],
        [_drop.centerYAnchor constraintEqualToAnchor:_core.contentView.centerYAnchor],
        [_drop.widthAnchor constraintEqualToConstant:34],
        [_drop.heightAnchor constraintEqualToConstant:34],
    ]];

    _status = [UILabel new];
    _status.textAlignment = NSTextAlignmentCenter;
    _status.font = DumDisplay(17.0, UIFontWeightSemibold);
    _status.textColor = DumText();
    _status.numberOfLines = 1;
    [self addSubview:_status];

    _detail = [UILabel new];
    _detail.textAlignment = NSTextAlignmentCenter;
    _detail.font = DumMono(9.5, UIFontWeightMedium);
    _detail.textColor = DumTextDim();
    _detail.numberOfLines = 2;
    [self addSubview:_detail];
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat orbit = MIN(190.0, MAX(150.0, w - 30.0));
    _ringView.frame = CGRectMake((w - orbit) / 2.0, 0, orbit, orbit);
    CGFloat radius = orbit / 2.0;
    CGPoint center = CGPointMake(radius, radius);

    UIBezierPath *dash = [UIBezierPath bezierPathWithArcCenter:center radius:radius - 10.0
                                                       startAngle:0 endAngle:M_PI * 2 clockwise:YES];
    _dashRing.frame = _ringView.bounds;
    _dashRing.path = dash.CGPath;

    UIBezierPath *mint = [UIBezierPath bezierPathWithArcCenter:center radius:radius - 24.0
                                                       startAngle:-0.85 endAngle:1.55 clockwise:YES];
    _mintArc.frame = _ringView.bounds;
    _mintArc.path = mint.CGPath;

    UIBezierPath *violet = [UIBezierPath bezierPathWithArcCenter:center radius:radius - 40.0
                                                         startAngle:1.9 endAngle:4.4 clockwise:YES];
    _violetArc.frame = _ringView.bounds;
    _violetArc.path = violet.CGPath;

    CGFloat core = 92.0;
    _core.frame = CGRectMake((w - core) / 2.0, (orbit - core) / 2.0, core, core);
    _status.frame = CGRectMake(0, orbit + 6.0, w, 24.0);
    _detail.frame = CGRectMake(0, orbit + 34.0, w, 36.0);

    if (!_animated) {
        _animated = YES;
        CABasicAnimation *spin = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
        spin.fromValue = @0.0;
        spin.toValue = @(M_PI * 2.0);
        spin.duration = 34.0;
        spin.repeatCount = INFINITY;
        spin.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear];
        [_ringView.layer addAnimation:spin forKey:@"dum.orbit.spin"];
    }
}

- (void)setStatus:(NSString *)status detail:(NSString *)detail color:(UIColor *)color
{
    _status.text = status;
    _status.textColor = color ?: DumText();
    _detail.text = detail;
    _drop.tintColor = color ?: DumMint();
    _mintArc.strokeColor = [(color ?: DumMint()) colorWithAlphaComponent:0.95].CGColor;
}

- (void)setActive:(BOOL)active
{
    self.alpha = active ? 1.0 : 0.72;
}

@end

#pragma mark - Lens

@implementation DumLensButton {
    DumGlassView *_lens;
    UIImageView *_icon;
    UILabel *_title;
    UILabel *_detail;
}

- (instancetype)initWithTitle:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol tone:(UIColor *)tone
{
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.accessibilityLabel = title;

    _lens = [[DumGlassView alloc] initWithRadius:37];
    _lens.userInteractionEnabled = NO;
    [self addSubview:_lens];
    _icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    _icon.translatesAutoresizingMaskIntoConstraints = NO;
    _icon.contentMode = UIViewContentModeScaleAspectFit;
    _icon.tintColor = tone;
    [_lens.contentView addSubview:_icon];

    _title = DumLabel(title, DumDisplay(11.5, UIFontWeightSemibold), DumText());
    _title.textAlignment = NSTextAlignmentCenter;
    _title.numberOfLines = 1;
    _title.adjustsFontSizeToFitWidth = YES;
    _title.minimumScaleFactor = 0.72;
    [self addSubview:_title];

    _detail = DumLabel(detail, DumMono(8.0, UIFontWeightMedium), DumTextDim());
    _detail.textAlignment = NSTextAlignmentCenter;
    _detail.numberOfLines = 1;
    _detail.adjustsFontSizeToFitWidth = YES;
    _detail.minimumScaleFactor = 0.7;
    [self addSubview:_detail];

    [NSLayoutConstraint activateConstraints:@[
        [_lens.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_lens.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [_lens.widthAnchor constraintEqualToConstant:74],
        [_lens.heightAnchor constraintEqualToConstant:74],
        [_icon.centerXAnchor constraintEqualToAnchor:_lens.contentView.centerXAnchor],
        [_icon.centerYAnchor constraintEqualToAnchor:_lens.contentView.centerYAnchor],
        [_icon.widthAnchor constraintEqualToConstant:26],
        [_icon.heightAnchor constraintEqualToConstant:26],
        [_title.topAnchor constraintEqualToAnchor:_lens.bottomAnchor constant:7],
        [_title.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:1],
        [_title.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-1],
        [_detail.topAnchor constraintEqualToAnchor:_title.bottomAnchor constant:1],
        [_detail.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_detail.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_detail.bottomAnchor constraintLessThanOrEqualToAnchor:self.bottomAnchor],
        [self.heightAnchor constraintEqualToConstant:124],
    ]];
    return self;
}

- (void)setHighlighted:(BOOL)highlighted
{
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:0.14 animations:^{
        self.transform = highlighted ? CGAffineTransformMakeScale(0.93, 0.93) : CGAffineTransformIdentity;
        self.alpha = highlighted ? 0.82 : 1.0;
    }];
}

@end

#pragma mark - Dock

@implementation DumDockButton {
    UIView *_pill;
    UIImageView *_icon;
    UILabel *_label;
}

- (instancetype)initWithTitle:(NSString *)title symbol:(NSString *)symbol
{
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.accessibilityLabel = title;

    _pill = [UIView new];
    _pill.translatesAutoresizingMaskIntoConstraints = NO;
    _pill.layer.cornerRadius = 18;
    _pill.layer.cornerCurve = kCACornerCurveContinuous;
    _pill.backgroundColor = [DumMint() colorWithAlphaComponent:0.12];
    _pill.hidden = YES;
    _pill.userInteractionEnabled = NO;
    [self addSubview:_pill];

    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 3;
    stack.userInteractionEnabled = NO;
    _icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    _icon.contentMode = UIViewContentModeScaleAspectFit;
    _icon.tintColor = DumTextDim();
    [_icon.widthAnchor constraintEqualToConstant:20].active = YES;
    [_icon.heightAnchor constraintEqualToConstant:20].active = YES;
    _label = [UILabel new];
    _label.text = [title uppercaseString];
    _label.font = DumMono(8.5, UIFontWeightSemibold);
    _label.textColor = DumTextDim();
    _label.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:_icon];
    [stack addArrangedSubview:_label];
    [self addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [_pill.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:3],
        [_pill.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-3],
        [_pill.topAnchor constraintEqualToAnchor:self.topAnchor constant:3],
        [_pill.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-3],
        [stack.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:2],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-2],
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:56],
    ]];
    return self;
}

- (void)setSelected:(BOOL)selected
{
    [super setSelected:selected];
    _pill.hidden = !selected;
    _icon.tintColor = selected ? DumMint() : DumTextDim();
    _label.textColor = selected ? DumText() : DumTextDim();
}

@end

#pragma mark - Row

@implementation DumRowButton {
    UIImageView *_icon;
    UIImageView *_chevron;
}

- (instancetype)initWithTitle:(NSString *)title subtitle:(NSString *)subtitle symbol:(NSString *)symbol tone:(UIColor *)tone
{
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.accessibilityLabel = title;
    self.layer.cornerRadius = 14;
    self.layer.cornerCurve = kCACornerCurveContinuous;

    UIView *tile = [UIView new];
    tile.translatesAutoresizingMaskIntoConstraints = NO;
    tile.layer.cornerRadius = 12;
    tile.layer.cornerCurve = kCACornerCurveContinuous;
    tile.backgroundColor = [tone colorWithAlphaComponent:0.16];
    tile.userInteractionEnabled = NO;
    [self addSubview:tile];

    _icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    _icon.translatesAutoresizingMaskIntoConstraints = NO;
    _icon.contentMode = UIViewContentModeScaleAspectFit;
    _icon.tintColor = tone;
    [tile addSubview:_icon];

    _titleLabel = DumLabel(title, DumDisplay(14.5, UIFontWeightSemibold), DumText());
    _titleLabel.numberOfLines = 1;
    [self addSubview:_titleLabel];

    _subtitleLabel = DumLabel(subtitle, DumMono(9.5, UIFontWeightMedium), DumTextDim());
    _subtitleLabel.numberOfLines = 2;
    _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [self addSubview:_subtitleLabel];

    _chevron = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
    _chevron.translatesAutoresizingMaskIntoConstraints = NO;
    _chevron.tintColor = [DumTextDim() colorWithAlphaComponent:0.7];
    _chevron.contentMode = UIViewContentModeScaleAspectFit;
    [self addSubview:_chevron];

    [NSLayoutConstraint activateConstraints:@[
        [tile.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:4],
        [tile.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [tile.widthAnchor constraintEqualToConstant:36],
        [tile.heightAnchor constraintEqualToConstant:36],
        [_icon.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],
        [_icon.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],
        [_icon.widthAnchor constraintEqualToConstant:17],
        [_icon.heightAnchor constraintEqualToConstant:17],
        [_titleLabel.leadingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:10],
        [_titleLabel.topAnchor constraintEqualToAnchor:self.topAnchor constant:10],
        [_titleLabel.trailingAnchor constraintEqualToAnchor:_chevron.leadingAnchor constant:-8],
        [_subtitleLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
        [_subtitleLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:1],
        [_subtitleLabel.trailingAnchor constraintEqualToAnchor:_titleLabel.trailingAnchor],
        [_subtitleLabel.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-10],
        [_chevron.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-8],
        [_chevron.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_chevron.widthAnchor constraintEqualToConstant:11],
        [_chevron.heightAnchor constraintEqualToConstant:11],
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:58],
    ]];
    return self;
}

- (void)setHighlighted:(BOOL)highlighted
{
    [super setHighlighted:highlighted];
    self.backgroundColor = highlighted ? [UIColor colorWithWhite:1.0 alpha:0.06] : UIColor.clearColor;
}

@end
