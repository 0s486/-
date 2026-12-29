TARGET := iphone:clang:latest:16.0
ARCHS := arm64e arm64
THEOS_PACKAGE_SCHEME = roothide

TWEAK_NAME = DeltaProbe
DeltaProbe_FILES = Tweak.xm
DeltaProbe_CFLAGS = -fobjc-arc -O2
DeltaProbe_FRAMEWORKS = Foundation
DeltaProbe_LIBRARIES = roothide

PACKAGE_NAME = com.deltaprobe.research
PACKAGE_VERSION = 0.0.1
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/tweak.mk
