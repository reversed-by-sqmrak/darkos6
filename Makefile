# Своя копия пропатченного Theos из Max-iOS: правки SDK под DarkOS6 не заденут
# сборку Max-iOS. `:=`, а не `?=`: THEOS обычно уже экспортирован в окружении.
# Где копии нет, берётся обычный $THEOS (или ~/theos).
THEOS_DARKOS6 ?= $(HOME)/theos-darkos6
export THEOS := $(if $(wildcard $(THEOS_DARKOS6)/makefiles),$(THEOS_DARKOS6),$(or $(THEOS),$(HOME)/theos))

# SDK 6.1 в наборе нет; 9.3 — последний с заголовками эпохи iOS 6 и срезом armv7.
TARGET := iphone:9.3:6.0
ARCHS = armv7

# dpkg-deb не пакует каталог с правами 777, а их WSL выдаёт диску Windows.
export THEOS_STAGING_DIR ?= /tmp/theos-darkos6/_

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DarkOS6
DarkOS6_FILES = Tweak.xm
DarkOS6_FRAMEWORKS = UIKit CoreGraphics
DarkOS6_CFLAGS = -fobjc-arc -Wno-deprecated-declarations

# libobjc.tbd в SDK пропатчен (_NSObject снят), см. Max-iOS/Makefile.
DarkOS6_LDFLAGS += -Wl,-U,_OBJC_CLASS_\$$_NSObject
DarkOS6_LDFLAGS += -Wl,-U,_OBJC_METACLASS_\$$_NSObject

BUNDLE_NAME = DarkOS6Prefs
DarkOS6Prefs_FILES = Preferences.m
DarkOS6Prefs_FRAMEWORKS = UIKit
DarkOS6Prefs_PRIVATE_FRAMEWORKS = Preferences
DarkOS6Prefs_INSTALL_PATH = /Library/PreferenceBundles
# Без модулей: иначе #define API_AVAILABLE из Preferences.m не доходит
# до заголовков Preferences, а в SDK 9.3 этого макроса нет.
DarkOS6Prefs_USE_MODULES = 0
DarkOS6Prefs_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
DarkOS6Prefs_LDFLAGS += -Wl,-U,_OBJC_CLASS_\$$_NSObject
DarkOS6Prefs_LDFLAGS += -Wl,-U,_OBJC_METACLASS_\$$_NSObject

include $(THEOS_MAKE_PATH)/tweak.mk
include $(THEOS_MAKE_PATH)/bundle.mk

# Права из WSL приезжают 777 и в каталог сборки в Linux — выставляются заново.
after-stage::
	@find $(THEOS_STAGING_DIR) -type d -exec chmod 755 {} +
	@find $(THEOS_STAGING_DIR) -type f -exec chmod 644 {} +
	@chmod 755 $(THEOS_STAGING_DIR)/Library/MobileSubstrate/DynamicLibraries/$(TWEAK_NAME).dylib
	@chmod 755 $(THEOS_STAGING_DIR)/Library/PreferenceBundles/$(BUNDLE_NAME).bundle/$(BUNDLE_NAME)

before-package::
	@chmod 755 "$(THEOS_STAGING_DIR)/DEBIAN"
	@for script in preinst postinst prerm postrm; do \
		[ -f "$(THEOS_STAGING_DIR)/DEBIAN/$$script" ] && \
			chmod 755 "$(THEOS_STAGING_DIR)/DEBIAN/$$script"; \
	done; true
	@[ -f "$(THEOS_STAGING_DIR)/DEBIAN/control" ] && \
		chmod 644 "$(THEOS_STAGING_DIR)/DEBIAN/control"; true
