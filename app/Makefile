TARGET := iphone:clang:latest:16.0
ARCHS := arm64 arm64e
THEOS_PACKAGE_SCHEME = roothide

APPLICATION_NAME = DeltaProbeApp
DeltaProbeApp_FILES = main.m
DeltaProbeApp_CFLAGS = -fobjc-arc -O2
DeltaProbeApp_FRAMEWORKS = UIKit Foundation QuartzCore
DeltaProbeApp_RESOURCE_FILES = Info.plist
DeltaProbeApp_CODESIGN_FLAGS = -Sentitlements.plist

PACKAGE_NAME = com.deltaprobe.research.app
PACKAGE_VERSION = 0.2.2
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/application.mk
