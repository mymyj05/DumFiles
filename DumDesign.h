//
//  DumDesign.h
//  Dum Files
//
//  The Dum design language: ink, aurora, pebble glass and mono telemetry.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

UIColor *DumInk(void);
UIColor *DumSurface(void);
UIColor *DumMint(void);
UIColor *DumIon(void);
UIColor *DumViolet(void);
UIColor *DumSolar(void);
UIColor *DumText(void);
UIColor *DumTextDim(void);
UIColor *DumStroke(void);
UIColor *DumTone(NSString *tone);

UIFont *DumDisplay(CGFloat size, UIFontWeight weight);
UIFont *DumMono(CGFloat size, UIFontWeight weight);
UILabel *DumLabel(NSString *text, UIFont *font, UIColor *color);
UILabel *DumMicro(NSString *text);
NSString *DumHexColor(NSString *tone);

/// Animated ink/aurora canvas. Put it behind a transparent scroll view.
@interface DumAuroraView : UIView
@end

/// A rounded glass pebble with an optional top sheen and hairline.
@interface DumGlassView : UIView
@property (nonatomic, readonly) UIView *contentView;
- (instancetype)initWithRadius:(CGFloat)radius;
@end

/// The access-signal instrument: orbit, core droplet, status and detail.
@interface DumOrbitView : UIView
- (void)setStatus:(NSString *)status detail:(NSString *)detail color:(UIColor *)color;
- (void)setActive:(BOOL)active;
@end

/// A 2x2-like instrument dial used in the Deck's Lenses row.
@interface DumLensButton : UIControl
- (instancetype)initWithTitle:(NSString *)title
                       detail:(NSString *)detail
                       symbol:(NSString *)symbol
                         tone:(UIColor *)tone;
@end

/// One item in the floating dock.
@interface DumDockButton : UIControl
- (instancetype)initWithTitle:(NSString *)title symbol:(NSString *)symbol;
@property (nonatomic, assign, getter=isSelected) BOOL selected;
@end

/// A horizontal glass row: icon tile, title, mono subtitle, chevron.
@interface DumRowButton : UIControl
- (instancetype)initWithTitle:(NSString *)title
                     subtitle:(NSString *)subtitle
                       symbol:(NSString *)symbol
                         tone:(UIColor *)tone;
@property (nonatomic, strong, readonly) UILabel *titleLabel;
@property (nonatomic, strong, readonly) UILabel *subtitleLabel;
@end

NS_ASSUME_NONNULL_END
