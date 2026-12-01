TARGET := iphone:clang:latest:13.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = XYAutoShip

XYAutoShip_FILES = Tweak.xm \
                   XYASModels.m \
                   XYASDataStore.m \
                   XYASRuntimeProbe.m \
                   XYASMenuWindow.m \
                   XYASProductsVC.m \
                   XYASCardConfigVC.m \
                   XYASConfigVC.m \
                   XYASDeliveryEngine.m

XYAutoShip_CFLAGS = -fobjc-arc -Wno-unused-parameter -Wno-deprecated-declarations
XYAutoShip_FRAMEWORKS = UIKit Foundation

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 Runner 2>/dev/null; killall -9 Xianyu 2>/dev/null; echo XYAutoShip installed"
