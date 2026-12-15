#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>
#import <dispatch/dispatch.h>
#import <objc/runtime.h>

@interface SBApplication : NSObject
- (NSString *)path;
@end
@interface UITableViewCell (DarkOS6Private)
- (int)sectionLocation;
@end
@interface SBIconView : UIView
@end
@interface SBIconLabelView : UILabel
@end
@interface SBNotificationCell : UITableViewCell
@end
@interface SBNotificationCenterViewController : UIViewController
@end

#define kPrefsID CFSTR("com.example.darkos6")
#define kNotifyName CFSTR("com.example.darkos6/settingschanged")

static UIColor *kDarkBg = nil;
static UIColor *kDarkCellBg = nil;
static UIColor *kDarkCellSelectedBg = nil;
static UIColor *kDarkText = nil;
static UIColor *kDarkSeparator = nil;
static UIColor *kDarkAccent = nil;
static UIColor *kIconOverlay = nil;
static UIImage *kDarkBarImage = nil;

static BOOL kEnabled = NO;
static BOOL kLocked = NO;
static BOOL kApplying = NO;
static BOOL kIconTint = NO;
static NSInteger kAutoMode = 0;
static BOOL kIsCamera = NO;

static void InitColors(void) {
    kDarkBg = [UIColor colorWithRed:0.13 green:0.13 blue:0.15 alpha:1.0];
    kDarkCellBg = [UIColor colorWithRed:0.18 green:0.18 blue:0.20 alpha:1.0];
    kDarkCellSelectedBg = [UIColor colorWithRed:0.27 green:0.27 blue:0.29 alpha:1.0];
    kDarkText = [UIColor colorWithRed:0.95 green:0.95 blue:0.97 alpha:1.0];
    kDarkSeparator = [UIColor colorWithRed:0.28 green:0.28 blue:0.30 alpha:1.0];
    kDarkAccent = [UIColor colorWithRed:0.40 green:0.65 blue:1.0 alpha:1.0];
    kIconOverlay = [UIColor colorWithRed:0.42 green:0.48 blue:0.60 alpha:0.38];

    UIGraphicsBeginImageContext(CGSizeMake(1, 1));
    [kDarkBg setFill];
    UIRectFill(CGRectMake(0, 0, 1, 1));
    kDarkBarImage = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
}

static void LoadPreferences(void) {
    CFPropertyListRef e = CFPreferencesCopyAppValue(CFSTR("Enabled"), kPrefsID);
    kEnabled = (e && CFGetTypeID(e) == CFBooleanGetTypeID()) ? CFBooleanGetValue((CFBooleanRef)e) : YES;
    if (e) CFRelease(e);

    CFPropertyListRef m = CFPreferencesCopyAppValue(CFSTR("AutoMode"), kPrefsID);
    NSInteger mode = 0;
    if (m && CFGetTypeID(m) == CFNumberGetTypeID()) {
        CFNumberGetValue((CFNumberRef)m, kCFNumberNSIntegerType, &mode);
    }
    if (m) CFRelease(m);
    kAutoMode = mode;

    CFPropertyListRef t = CFPreferencesCopyAppValue(CFSTR("IconTint"), kPrefsID);
    kIconTint = (t && CFGetTypeID(t) == CFBooleanGetTypeID()) ? CFBooleanGetValue((CFBooleanRef)t) : NO;
    if (t) CFRelease(t);
}

static BOOL IsNightTime(void) {
    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDateComponents *components = [calendar components:NSHourCalendarUnit fromDate:[NSDate date]];
    NSInteger hour = components.hour;
    return hour >= 20 || hour < 7;
}

static BOOL DarkActive(void) {
    if (!kEnabled || kApplying) return NO;
    if (kAutoMode == 1) return IsNightTime();
    if (kAutoMode == 2) return kLocked;
    return YES;
}

static BOOL IsLightColor(UIColor *color) {
    if (!color) return NO;
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) return NO;
    if (a < 0.01) return NO;
    return (r + g + b) / 3.0 > 0.6;
}

static BOOL IsDarkTextColor(UIColor *color) {
    if (!color) return YES;
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) return YES;
    return (r + g + b) / 3.0 < 0.5;
}

static void DarkenLabelsIn(UIView *view) {
    for (UIView *sub in view.subviews) {
        if ([sub isKindOfClass:[UILabel class]]) {
            ((UILabel *)sub).textColor = kDarkText;
        }
    }
}

// Сгруппированную ячейку iOS 6 рисует подложка UIGroupTableViewCellBackground —
// скруглённый блок со светлой рамкой. backgroundColor красит только заливку,
// рамка остаётся белой обводкой, поэтому подложка заменяется своей целиком
// (как в Max-iOS, MAXTheme applyToCell:). Чужие подложки приложений не трогаются.
// Замена приходит уже после раскладки ячейки, поэтому новая подложка берёт рамку
// у старой: с нулевой рамкой блок обрывался перед переключателем. Разделители
// между строками рисовала та же системная подложка, так что у своей он свой.
static const NSInteger kGroupedBgTag = 9002;
static const NSInteger kGroupedSeparatorTag = 9003;

static BOOL ReplaceGroupedCellBackground(UITableViewCell *cell) {
    static Class groupBgClass = Nil;
    if (!groupBgClass) groupBgClass = NSClassFromString(@"UIGroupTableViewCellBackground");
    if (!groupBgClass) return NO;

    BOOL replaced = NO;
    UIViewAutoresizing stretch = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    if ([cell.backgroundView isKindOfClass:groupBgClass]) {
        UIView *bg = [[UIView alloc] initWithFrame:cell.backgroundView.frame];
        bg.autoresizingMask = stretch;
        bg.backgroundColor = kDarkCellBg;
        bg.tag = kGroupedBgTag;
        UIView *separator = [[UIView alloc] init];
        separator.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
        separator.backgroundColor = kDarkSeparator;
        separator.tag = kGroupedSeparatorTag;
        separator.hidden = YES;
        [bg addSubview:separator];
        cell.backgroundView = bg;
        replaced = YES;
    }
    if ([cell.selectedBackgroundView isKindOfClass:groupBgClass]) {
        UIView *selected = [[UIView alloc] initWithFrame:cell.selectedBackgroundView.frame];
        selected.autoresizingMask = stretch;
        selected.backgroundColor = kDarkCellSelectedBg;
        cell.selectedBackgroundView = selected;
        replaced = YES;
    }
    return replaced;
}

static int SectionLocationOf(UITableViewCell *cell) {
    return [cell respondsToSelector:@selector(sectionLocation)] ? [cell sectionLocation] : 0;
}

// sectionLocation на iOS 6: 1 — середина, 2 — верх, 3 — низ, 4 — единственная
// строка, 0 — ещё не задано. Разделитель нужен под всеми, кроме последней.
static void UpdateGroupedSeparator(UITableViewCell *cell, int location) {
    UIView *bg = cell.backgroundView;
    if (bg.tag != kGroupedBgTag) return;
    UIView *separator = [bg viewWithTag:kGroupedSeparatorTag];
    CGFloat hairline = 1.0 / [UIScreen mainScreen].scale;
    separator.frame = CGRectMake(0, bg.bounds.size.height - hairline, bg.bounds.size.width, hairline);
    separator.hidden = !(location == 1 || location == 2);
}

static BOOL IsExcludedProcess(NSString *name) {
    NSString *lower = [name lowercaseString];
    return [lower rangeOfString:@"terminal"].location != NSNotFound
        || [lower isEqualToString:@"addressbook"];
}

// Launch-картинки (Default*.png) — статичные светлые PNG из бандлов, и при
// холодном запуске приложение «выезжает» светлым. Светлая картинка
// приглушается умножением: белый уходит к kDarkCellBg, линии и рамки остаются
// темнее фона — как у самих экранов под твиком. Инверсия яркости не годится:
// тёмные края панелей становились белыми полосами, а фон выходил светлее
// приложения. Тёмные и фотографические заставки остаются как есть.
// Результат запоминается на исходной картинке.
static const char kDarkenedImageKey = 0;

static UIImage *DarkenedLaunchImage(UIImage *image) {
    id cached = objc_getAssociatedObject(image, &kDarkenedImageKey);
    if (cached) return [cached isKindOfClass:[UIImage class]] ? cached : image;

    CGImageRef source = image.CGImage;
    size_t width = source ? CGImageGetWidth(source) : 0;
    size_t height = source ? CGImageGetHeight(source) : 0;
    size_t count = width * height;
    if (!count) return image;

    uint8_t *pixels = (uint8_t *)calloc(count, 4);
    if (!pixels) return image;
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(pixels, width, height, 8, width * 4, space,
                                                 kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (!context) {
        free(pixels);
        return image;
    }
    CGContextDrawImage(context, CGRectMake(0, 0, width, height), source);

    uint64_t lumaSum = 0;
    for (size_t i = 0; i < count; i++) {
        uint8_t *p = pixels + i * 4;
        lumaSum += (77 * p[0] + 150 * p[1] + 29 * p[2]) >> 8;
    }

    UIImage *result = nil;
    if (lumaSum / count > 153) {   // светлее 0.6 — тот же порог, что в IsLightColor
        const int white = 46;      // во что уходит белый: ≈ kDarkCellBg
        for (size_t i = 0; i < count; i++) {
            uint8_t *p = pixels + i * 4;
            for (int c = 0; c < 3; c++) {
                p[c] = (uint8_t)((p[c] * white + 127) / 255);
            }
        }
        CGImageRef dark = CGBitmapContextCreateImage(context);
        if (dark) {
            result = [UIImage imageWithCGImage:dark scale:image.scale orientation:image.imageOrientation];
            CGImageRelease(dark);
        }
    }
    CGContextRelease(context);
    free(pixels);

    objc_setAssociatedObject(image, &kDarkenedImageKey, result ?: (id)[NSNull null],
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return result ?: image;
}

static void DarkenViewRecursive(UIView *view) {
    if (!view) return;
    if (![view isKindOfClass:[UIImageView class]]) {
        if (IsLightColor(view.backgroundColor)) {
            view.backgroundColor = kDarkCellBg;
        }
    }
    if ([view isKindOfClass:[UILabel class]]) {
        ((UILabel *)view).textColor = kDarkText;
        ((UILabel *)view).shadowColor = [UIColor blackColor];
    }
    if ([view isKindOfClass:[UIButton class]]) {
        UIButton *btn = (UIButton *)view;
        [btn setTitleColor:kDarkText forState:UIControlStateNormal];
        if (IsLightColor(btn.backgroundColor)) {
            btn.backgroundColor = kDarkCellBg;
        }
    }
    for (UIView *sub in view.subviews) {
        DarkenViewRecursive(sub);
    }
}

static void DarwinCallback(CFNotificationCenterRef center,
                           void *observer,
                           CFStringRef name,
                           const void *object,
                           CFDictionaryRef userInfo) {
    NSString *n = (__bridge NSString *)name;
    if ([n isEqualToString:(__bridge NSString *)kNotifyName]) {
        LoadPreferences();
    } else if ([n isEqualToString:@"com.apple.springboard.lockcomplete"]) {
        kLocked = YES;
    } else if ([n isEqualToString:@"com.apple.springboard.unlock"]) {
        kLocked = NO;
    }
}

%group SpringBoard

%hook SBIconView
- (void)layoutSubviews {
    %orig;
    if (!DarkActive()) return;
    DarkenLabelsIn(self);
    for (UIView *subview in self.subviews) {
        if ([subview isKindOfClass:[UILabel class]]) {
            ((UILabel *)subview).shadowColor = [UIColor blackColor];
            ((UILabel *)subview).shadowOffset = CGSizeMake(0, 1);
        }
    }
    for (UIView *sub in self.subviews) {
        if ([sub isKindOfClass:[UIImageView class]]) {
            UIView *ov = [sub viewWithTag:9001];
            if (kIconTint) {
                if (!ov) {
                    ov = [[UIView alloc] initWithFrame:sub.bounds];
                    ov.tag = 9001;
                    ov.userInteractionEnabled = NO;
                    ov.backgroundColor = kIconOverlay;
                    [sub addSubview:ov];
                }
                ov.hidden = NO;
                ov.frame = sub.bounds;
            } else {
                if (ov) ov.hidden = YES;
            }
        }
    }
}
%end

%hook SBIconLabelView
- (void)setTextColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkText);
    } else {
        %orig;
    }
}
%end

%hook SBNotificationCenterViewController
- (void)viewDidLoad {
    %orig;
    if (DarkActive() && self.view) {
        self.view.backgroundColor = kDarkBg;
    }
}
%end

%hook SBNotificationCell
- (void)layoutSubviews {
    %orig;
    if (!DarkActive()) return;
    self.backgroundColor = kDarkCellBg;
    self.contentView.backgroundColor = kDarkCellBg;
    DarkenLabelsIn(self);
    DarkenLabelsIn(self.contentView);
}
%end

// Картинку для анимации открытия (+[SBUIController zoomViewForApplication:…])
// SpringBoard берёт здесь: снимок окна, если он есть, иначе launch-картинку.
%hook SBApplication
- (id)defaultImage:(BOOL *)isSnapshot preferredScale:(CGFloat)scale originalOrientation:(int *)originalOrientation currentOrientation:(int *)currentOrientation canUseIOSurface:(BOOL)canUseIOSurface {
    BOOL snapshot = NO;
    id image = %orig(&snapshot, scale, originalOrientation, currentOrientation, canUseIOSurface);
    if (isSnapshot) *isSnapshot = snapshot;
    // Снимок окна — настоящий вид приложения, его не трогаем: темнить светлый
    // снимок значит показать одно, а открыть другое.
    if (snapshot || !DarkActive() || ![image isKindOfClass:[UIImage class]]) return image;
    if ([self respondsToSelector:@selector(path)]
            && IsExcludedProcess([[[self path] lastPathComponent] stringByDeletingPathExtension])) {
        return image;
    }
    return DarkenedLaunchImage(image);
}
%end

%end

%group UIKitHooks

%hook UIApplication
- (UIStatusBarStyle)statusBarStyle {
    return UIStatusBarStyleBlackTranslucent;
}
- (void)setStatusBarStyle:(UIStatusBarStyle)style {
    %orig(UIStatusBarStyleBlackTranslucent);
}
- (void)setStatusBarStyle:(UIStatusBarStyle)style animated:(BOOL)animated {
    %orig(UIStatusBarStyleBlackTranslucent, animated);
}
%end

%hook UIWindow
- (void)becomeKeyWindow {
    %orig;
    if (DarkActive()) {
        self.backgroundColor = kDarkBg;
    }
}
%end

%hook UIView
- (void)setBackgroundColor:(UIColor *)color {
    if (!DarkActive() || !color || [color isEqual:[UIColor clearColor]]) {
        %orig;
        return;
    }
    if ([self isKindOfClass:[UIImageView class]]) {
        %orig;
        return;
    }
    if (IsLightColor(color)) {
        %orig(kDarkCellBg);
        return;
    }
    %orig;
}
%end

%hook UITableView
- (void)setBackgroundColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkBg);
    } else {
        %orig;
    }
}
- (void)setSeparatorColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkSeparator);
    } else {
        %orig;
    }
}
- (void)layoutSubviews {
    %orig;
    if (!DarkActive()) return;
    if (self.backgroundView) {
        self.backgroundView.hidden = YES;
    }
    Class headerClass = NSClassFromString(@"UITableViewHeaderFooterView");
    for (UIView *sub in self.subviews) {
        if (headerClass && [sub isKindOfClass:headerClass]) {
            sub.backgroundColor = kDarkCellBg;
            for (UIView *h in sub.subviews) {
                if ([h isKindOfClass:[UIImageView class]]) {
                    h.hidden = YES;
                }
            }
            DarkenLabelsIn(sub);
        }
    }
    @try {
        [self setValue:kDarkText forKey:@"indexColor"];
        [self setValue:kDarkCellBg forKey:@"indexBackgroundColor"];
    } @catch (NSException *e) {
    }
}
%end

%hook UICollectionView
- (void)setBackgroundColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkBg);
    } else {
        %orig;
    }
}
- (void)setBackgroundView:(UIView *)backgroundView {
    if (DarkActive() && backgroundView) {
        backgroundView.backgroundColor = kDarkBg;
    }
    %orig;
}
- (void)layoutSubviews {
    %orig;
    if (!DarkActive()) return;
    if (self.backgroundView) {
        self.backgroundView.hidden = YES;
        self.backgroundView.backgroundColor = kDarkBg;
    }
}
%end

%hook UICollectionViewCell
- (void)setBackgroundColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkCellBg);
    } else {
        %orig;
    }
}
- (void)layoutSubviews {
    %orig;
    if (!DarkActive()) return;
    self.backgroundColor = kDarkCellBg;
    self.contentView.backgroundColor = kDarkCellBg;
    for (UIView *sub in self.contentView.subviews) {
        if ([sub isKindOfClass:[UILabel class]]) {
            ((UILabel *)sub).textColor = kDarkText;
        }
    }
}
%end

%hook UITableViewCell
- (void)setBackgroundColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkCellBg);
    } else {
        %orig;
    }
}

- (void)setAccessoryType:(UITableViewCellAccessoryType)type {
    if (DarkActive() && type == UITableViewCellAccessoryDisclosureIndicator) {
        %orig(UITableViewCellAccessoryNone);
        UILabel *chevron = [[UILabel alloc] initWithFrame:CGRectMake(self.bounds.size.width - 20, (self.bounds.size.height - 20)/2, 20, 20)];
        chevron.text = @">";
        chevron.textColor = [UIColor colorWithRed:0.6 green:0.6 blue:0.6 alpha:1.0];
        chevron.backgroundColor = [UIColor clearColor];
        chevron.tag = 9999;
        chevron.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        [self.contentView addSubview:chevron];
    } else {
        %orig;
        UIView *oldChevron = [self.contentView viewWithTag:9999];
        if (oldChevron) {
            [oldChevron removeFromSuperview];
        }
    }
}

- (void)setSelected:(BOOL)selected animated:(BOOL)animated {
    %orig;
    if (!DarkActive()) return;
    if (selected) {
        for (UIView *sub in self.subviews) {
            if ([sub respondsToSelector:@selector(setHighlighted:)]) {
                [(id)sub setHighlighted:NO];
            }
        }
    }
}
- (void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {
    %orig;
    if (!DarkActive()) return;
    if (highlighted) {
        for (UIView *sub in self.subviews) {
            if ([sub respondsToSelector:@selector(setHighlighted:)]) {
                [(id)sub setHighlighted:NO];
            }
        }
    }
}
- (void)layoutSubviews {
    %orig;
    if (!DarkActive()) return;
    self.backgroundColor = kDarkCellBg;
    if (self.contentView) {
        self.contentView.backgroundColor = kDarkCellBg;
    }
    if (ReplaceGroupedCellBackground(self)) {
        [self setNeedsLayout];
    }
    UpdateGroupedSeparator(self, SectionLocationOf(self));
    DarkenLabelsIn(self);
    DarkenLabelsIn(self.contentView);

    UIView *chevron = [self.contentView viewWithTag:9999];
    if (chevron) {
        chevron.frame = CGRectMake(self.bounds.size.width - 20, (self.bounds.size.height - 20)/2, 20, 20);
    }
}
// Таблица зовёт это и при вставке или удалении строк, когда раскладки ячейки
// может не быть: бывшая последняя строка становится средней и без этого
// осталась бы без разделителя.
- (void)setSectionLocation:(int)location animated:(BOOL)animated {
    %orig;
    if (DarkActive()) UpdateGroupedSeparator(self, location);
}
%end

%hook UILabel
- (void)setTextColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkText);
    } else {
        %orig;
    }
}
- (void)setShadowColor:(UIColor *)color {
    if (DarkActive()) {
        %orig([UIColor blackColor]);
    } else {
        %orig;
    }
}
- (void)didMoveToWindow {
    %orig;
    if (!DarkActive() || !self.window) return;
    if (IsDarkTextColor(self.textColor)) {
        self.textColor = kDarkText;
    }
}
%end

%hook UIButton
- (void)setTitleColor:(UIColor *)color forState:(UIControlState)state {
    if (DarkActive() && state == UIControlStateNormal) {
        %orig(kDarkText, state);
    } else {
        %orig;
    }
}
%end

%hook UINavigationBar
- (void)setBackgroundImage:(UIImage *)image forBarMetrics:(UIBarMetrics)metrics {
    if (DarkActive()) {
        %orig(kDarkBarImage, metrics);
    } else {
        %orig;
    }
}
- (void)layoutSubviews {
    %orig;
    if (!DarkActive()) return;
    [self setBackgroundImage:kDarkBarImage forBarMetrics:UIBarMetricsDefault];
    self.tintColor = kDarkAccent;
    NSMutableDictionary *attrs = [NSMutableDictionary dictionary];
    attrs[UITextAttributeTextColor] = kDarkText;
    attrs[UITextAttributeTextShadowColor] = [UIColor blackColor];
    self.titleTextAttributes = attrs;
}
%end

%hook UIToolbar
- (void)setBackgroundImage:(UIImage *)image forToolbarPosition:(int)position barMetrics:(UIBarMetrics)metrics {
    if (DarkActive()) {
        %orig(kDarkBarImage, position, metrics);
    } else {
        %orig;
    }
}
- (void)layoutSubviews {
    %orig;
    if (!DarkActive()) return;
    [self setBackgroundImage:kDarkBarImage forToolbarPosition:UIToolbarPositionAny barMetrics:UIBarMetricsDefault];
    self.tintColor = kDarkAccent;
}
%end

%hook UITabBar
- (void)setTintColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkAccent);
    } else {
        %orig;
    }
}
%end

%hook UISearchBar
- (void)setBackgroundImage:(UIImage *)image {
    if (DarkActive()) {
        %orig(kDarkBarImage);
    } else {
        %orig;
    }
}
- (void)layoutSubviews {
    %orig;
    if (!DarkActive()) return;
    [self setBackgroundImage:kDarkBarImage];
    self.tintColor = kDarkAccent;
}
%end

%hook UITextField
- (void)setTextColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkText);
    } else {
        %orig;
    }
}
%end

%hook UIScrollView
- (void)setIndicatorStyle:(UIScrollViewIndicatorStyle)style {
    if (DarkActive()) {
        %orig(UIScrollViewIndicatorStyleWhite);
    } else {
        %orig;
    }
}
%end

%hook UISegmentedControl
- (void)setTintColor:(UIColor *)color {
    if (DarkActive()) {
        %orig(kDarkCellBg);
    } else {
        %orig;
    }
}
%end

%hook UIImageView
- (void)setBackgroundColor:(UIColor *)color {
    %orig;
}
%end

%hook UIViewController
- (void)viewDidLoad {
    %orig;
    if (!DarkActive() || !self.view) return;
    self.view.backgroundColor = kDarkBg;
    if (kIsCamera) {
        DarkenViewRecursive(self.view);
    }
}
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    if (!DarkActive() || !self.view) return;
    self.view.backgroundColor = kDarkBg;
    if (kIsCamera) {
        DarkenViewRecursive(self.view);
    }
}
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (!DarkActive() || !self.view) return;
    if (kIsCamera) {
        DarkenViewRecursive(self.view);
    }
}
%end

%end

%ctor {
    @autoreleasepool {
        NSString *procName = [[NSProcessInfo processInfo] processName];
        if (IsExcludedProcess(procName)) return;

        InitColors();
        LoadPreferences();

        kIsCamera = [procName isEqualToString:@"Camera"];

        CFNotificationCenterRef darwin = CFNotificationCenterGetDarwinNotifyCenter();
        CFNotificationCenterAddObserver(darwin, NULL, DarwinCallback, kNotifyName, NULL, CFNotificationSuspensionBehaviorCoalesce);
        CFNotificationCenterAddObserver(darwin, NULL, DarwinCallback, CFSTR("com.apple.springboard.lockcomplete"), NULL, CFNotificationSuspensionBehaviorCoalesce);
        CFNotificationCenterAddObserver(darwin, NULL, DarwinCallback, CFSTR("com.apple.springboard.unlock"), NULL, CFNotificationSuspensionBehaviorCoalesce);

        %init(UIKitHooks);
        if ([procName isEqualToString:@"SpringBoard"]) {
            %init(SpringBoard);
        }

        UIApplication *app = [UIApplication sharedApplication];
        if (app && DarkActive()) {
            for (UIWindow *window in app.windows) {
                window.backgroundColor = kDarkBg;
            }
        }
    }
}
