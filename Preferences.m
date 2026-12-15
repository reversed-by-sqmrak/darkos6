// Нейтрализуем современные макросы для старого SDK
#define API_AVAILABLE(...)
#define API_UNAVAILABLE(...)

#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <CoreFoundation/CoreFoundation.h>

#define kPrefsID CFSTR("com.example.darkos6")
#define kNotifyName CFSTR("com.example.darkos6/settingschanged")

static BOOL ReadBool(CFStringRef key, BOOL def) {
    CFPropertyListRef v = CFPreferencesCopyAppValue(key, kPrefsID);
    BOOL out = def;
    if (v && CFGetTypeID(v) == CFBooleanGetTypeID()) {
        out = CFBooleanGetValue((CFBooleanRef)v);
    }
    if (v) CFRelease(v);
    return out;
}

static NSInteger ReadInt(CFStringRef key, NSInteger def) {
    CFPropertyListRef v = CFPreferencesCopyAppValue(key, kPrefsID);
    NSInteger out = def;
    if (v && CFGetTypeID(v) == CFNumberGetTypeID()) {
        CFNumberGetValue((CFNumberRef)v, kCFNumberNSIntegerType, &out);
    }
    if (v) CFRelease(v);
    return out;
}

static void WriteValue(CFStringRef key, CFPropertyListRef value) {
    CFPreferencesSetAppValue(key, value, kPrefsID);
    CFPreferencesAppSynchronize(kPrefsID);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), kNotifyName, NULL, NULL, YES);
}

@interface DarkOS6PrefsListController : PSListController
@end

@implementation DarkOS6PrefsListController

- (NSArray *)specifiers {
    if (_specifiers) return _specifiers;

    NSMutableArray *list = [NSMutableArray array];

    PSSpecifier *group = [PSSpecifier preferenceSpecifierNamed:@"" target:self set:NULL get:NULL detail:NULL cell:PSGroupCell edit:NULL];
    [group setProperty:@"DarkOS6 — глобальная тёмная тема для iOS 6. Изменения применяются без респринга." forKey:@"footerText"];
    [list addObject:group];

    PSSpecifier *sw = [PSSpecifier preferenceSpecifierNamed:@"Включить DarkOS6" target:self set:@selector(setEnabledValue:specifier:) get:@selector(enabledValue:) detail:NULL cell:PSSwitchCell edit:NULL];
    [list addObject:sw];

    PSSpecifier *seg = [PSSpecifier preferenceSpecifierNamed:@"Авто-режим" target:self set:@selector(setAutoModeValue:specifier:) get:@selector(autoModeValue:) detail:NULL cell:PSSegmentCell edit:NULL];
    [seg setProperty:[NSArray arrayWithObjects:[NSNumber numberWithInt:0], [NSNumber numberWithInt:1], [NSNumber numberWithInt:2], nil] forKey:@"validValues"];
    [seg setProperty:[NSArray arrayWithObjects:@"Выкл", @"Ночь", @"Блокировка", nil] forKey:@"validTitles"];
    [list addObject:seg];

    PSSpecifier *sw2 = [PSSpecifier preferenceSpecifierNamed:@"Тонировка иконок" target:self set:@selector(setIconTintValue:specifier:) get:@selector(iconTintValue:) detail:NULL cell:PSSwitchCell edit:NULL];
    [list addObject:sw2];

    _specifiers = list;
    return _specifiers;
}

- (id)enabledValue:(PSSpecifier *)specifier {
    return [NSNumber numberWithBool:ReadBool(CFSTR("Enabled"), YES)];
}

- (void)setEnabledValue:(id)value specifier:(PSSpecifier *)specifier {
    WriteValue(CFSTR("Enabled"), [value boolValue] ? kCFBooleanTrue : kCFBooleanFalse);
}

- (id)autoModeValue:(PSSpecifier *)specifier {
    return [NSNumber numberWithInteger:ReadInt(CFSTR("AutoMode"), 0)];
}

- (void)setAutoModeValue:(id)value specifier:(PSSpecifier *)specifier {
    NSInteger n = [value integerValue];
    CFNumberRef num = CFNumberCreate(NULL, kCFNumberNSIntegerType, &n);
    WriteValue(CFSTR("AutoMode"), num);
    CFRelease(num);
}

- (id)iconTintValue:(PSSpecifier *)specifier {
    return [NSNumber numberWithBool:ReadBool(CFSTR("IconTint"), NO)];
}

- (void)setIconTintValue:(id)value specifier:(PSSpecifier *)specifier {
    WriteValue(CFSTR("IconTint"), [value boolValue] ? kCFBooleanTrue : kCFBooleanFalse);
}

@end
