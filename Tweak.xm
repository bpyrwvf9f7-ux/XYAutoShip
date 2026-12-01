//
//  Tweak.xm
//  XYAutoShip 入口
//
//  只做一件事：App 启动后延迟挂载悬浮菜单 + 启动发货引擎。
//  其余全部走运行时自适应（XYASRuntimeProbe），不 hook 任何私有类。
//
#import <UIKit/UIKit.h>
#import "XYASMenuWindow.h"
#import "XYASDeliveryEngine.h"
#import "XYASDataStore.h"
#import "XYASRuntimeProbe.h"

static void XYASLaunch(void) {
    // 挂悬浮球（单例，幂等）
    [XYASMenuWindow shared];
    // 按开关启动引擎
    if ([XYASDataStore shared].autoShipEnabled) {
        [[XYASDeliveryEngine shared] start];
    }
    [[XYASRuntimeProbe shared] loadKeywords];
    [[XYASDataStore shared] log:@"XYAutoShip 已注入，悬浮球就绪"];
}

%hook UIApplication

- (void)applicationDidBecomeActive:(UIApplication *)application {
    %orig;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1.2 * NSEC_PER_SEC),
                       dispatch_get_main_queue(), ^{ XYASLaunch(); });
    });
}

%end
