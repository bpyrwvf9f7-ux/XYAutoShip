//
//  XYASRuntimeProbe.h
//  XYAutoShip
//
//  运行时自适应探针：不依赖任何私有类/方法，纯遍历 view 层级 + 关键词匹配。
//
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "XYASModels.h"

@interface XYASRuntimeProbe : NSObject

+ (instancetype)shared;

// 关键词（来自 resources/probe_keywords.plist，可用设置页覆盖）
@property (nonatomic, strong) NSArray<NSString *> *pendingStatusKeywords;
@property (nonatomic, strong) NSArray<NSString *> *paidExcludeKeywords;
@property (nonatomic, strong) NSArray<NSString *> *nickMarkers;
@property (nonatomic, strong) NSArray<NSString *> *inputPlaceholders;
@property (nonatomic, strong) NSArray<NSString *> *sendTitles;
@property (nonatomic, strong) NSArray<NSString *> *refreshTitles;

- (void)loadKeywords;

// 当前 key window 的顶层 viewController
- (UIViewController *)topViewController;

// 扫描当前页面，返回所有「已付款待发货」订单
- (NSArray<XYASDetectedOrder *> *)detectPendingOrders;

// 扫描当前页面，返回已上架商品（标题/价格）
- (NSArray<NSDictionary *> *)detectListedProducts;

// 在订单卡片视图里找买家昵称
- (NSString *)nicknameInView:(UIView *)view;

// 找到聊天输入框（UITextView / UITextField）
- (UIView *)findChatInputInView:(UIView *)root;

// 找到发送按钮
- (UIButton *)findSendButtonInView:(UIView *)root;

// 往输入框填文字并触发发送
- (BOOL)sendText:(NSString *)text inView:(UIView *)root;

// 通用：深度优先遍历所有 subview
- (void)walkViews:(UIView *)root visit:(void (^)(UIView *v))visit;

@end
