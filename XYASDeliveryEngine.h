//
//  XYASDeliveryEngine.h
//  XYAutoShip
//
#import <Foundation/Foundation.h>

@interface XYASDeliveryEngine : NSObject
+ (instancetype)shared;

- (void)start;
- (void)stop;
- (BOOL)running;
- (void)refreshInterval;   // 轮询间隔变化时重建定时器

// 手动/定时触发生效一轮扫描（内部保证在后台线程执行）
- (NSDictionary *)runOnce;

// 发送文案到当前聊天页
- (BOOL)deliverText:(NSString *)text dryRun:(BOOL)dryRun;

// 兼容旧签名
- (BOOL)deliverOrderId:(NSString *)orderId
                  nick:(NSString *)nick
               product:(NSString *)productTitle
                  text:(NSString *)text
               dryRun:(BOOL)dryRun;
@end
