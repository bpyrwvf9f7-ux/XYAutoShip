//
//  XYASDataStore.h
//  XYAutoShip
//
#import <Foundation/Foundation.h>
#import "XYASModels.h"

@interface XYASDataStore : NSObject

+ (instancetype)shared;

#pragma mark 设置
@property (nonatomic, assign) BOOL   autoShipEnabled;   // 自动发货总开关
@property (nonatomic, assign) NSInteger pollInterval;   // 轮询间隔（秒）
@property (nonatomic, copy)   NSString *globalTemplate; // 全局默认模板
@property (nonatomic, assign) BOOL   dryRun;            // 演练模式：只记录不真发
- (void)saveSettings;

#pragma mark 商品
- (NSArray<XYASProduct *> *)products;
- (XYASProduct *)productWithItemId:(NSString *)itemId;
- (XYASProduct *)productWithTitle:(NSString *)title;
- (XYASProduct *)addOrUpdateProductWithItemId:(NSString *)itemId
                                        title:(NSString *)title
                                        price:(NSString *)price;
- (void)removeProductWithItemId:(NSString *)itemId;
- (void)saveProducts;

#pragma mark 订单
- (NSArray<XYASOrder *> *)orders;
- (XYASOrder *)orderWithId:(NSString *)orderId;
- (BOOL)hasOrderId:(NSString *)orderId;
- (void)addOrder:(XYASOrder *)order;
- (void)updateOrder:(XYASOrder *)order;
- (void)clearOrders;

#pragma mark 日志
- (NSArray<NSString *> *)logs;
- (void)log:(NSString *)fmt, ...;

@end
