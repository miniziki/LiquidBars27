export THEOS_PACKAGE_SCHEME = rootless
# App Store apps run as arm64; system apps run as arm64e.
export ARCHS = arm64 arm64e
export TARGET = iphone:clang:16.5:16.0
INSTALL_TARGET_PROCESSES = SpringBoard

# Theos' Linux clang 11 emits the pre-iOS 14 arm64e ABI, which iOS 18 will not
# load. The distribution's clang (20 or newer) emits the current one.
ifeq ($(shell uname -s),Linux)
LB27_LD := $(THEOS)/toolchain/linux/iphone/bin/ld
export TARGET_CC := clang
export TARGET_CXX := clang++
export TARGET_LD := clang --ld-path=$(LB27_LD) -mlinker-version=609
endif

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LiquidBars27

LiquidBars27_FILES = Tweak.x LBGlassView.m LBBars.m LBSettings.m
LiquidBars27_CFLAGS = -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Werror
LiquidBars27_FRAMEWORKS = UIKit QuartzCore CoreGraphics

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
