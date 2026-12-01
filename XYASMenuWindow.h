//
//  XYASMenuWindow.h
//  XYAutoShip
//
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface XYASMenuWindow : UIWindow
+ (instancetype)shared;
- (void)show;
- (void)hide;
- (void)toggle;
@end
