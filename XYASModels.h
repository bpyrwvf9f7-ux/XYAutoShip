//
//  XYASModels.h
//  XYAutoShip
//
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#pragma mark - 商品
@interface XYASProduct : NSObject <NSCoding>
@property (nonatomic, copy)   NSString *itemId;      // 闲鱼商品 id（唯一）
@property (nonatomic, copy)   NSString *title;
@property (nonatomic, copy)   NSString *price;
@property (nonatomic, assign) BOOL      enabled;      // 是否参与自动发货
@property (nonatomic, copy)   NSString *messageTemplate; // 该商品专属模板；空则用全局
@property (nonatomic, assign) BOOL      useGlobalTemplate;
@property (nonatomic, strong) NSMutableArray<NSString *> *cards; // 未使用卡密
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *usedCards; // 已发记录
@property (nonatomic, copy)   NSString *createdAt;
- (BOOL)hasCard;
- (NSString *)takeCard;              // 取一张未使用卡密（FIFO）
- (void)returnLastCard:(NSString *)card; // 发货失败归还
@end

#pragma mark - 订单
@interface XYASOrder : NSObject <NSCoding>
@property (nonatomic, copy)   NSString *orderId;     // 订单号（去重键）
@property (nonatomic, copy)   NSString *buyerNick;   // 买家昵称
@property (nonatomic, copy)   NSString *productTitle;
@property (nonatomic, copy)   NSString *itemId;
@property (nonatomic, copy)   NSString *cardCode;    // 发出的卡密
@property (nonatomic, copy)   NSString *message;     // 实际发送内容
@property (nonatomic, assign) NSInteger status;      // 0待处理 1已发 2失败 3跳过
@property (nonatomic, copy)   NSString *error;
@property (nonatomic, copy)   NSString *createdAt;
@property (nonatomic, copy)   NSString *shippedAt;
@end

#pragma mark - 探测到的运行时订单（瞬时）
@interface XYASDetectedOrder : NSObject
@property (nonatomic, strong) UIView *view;          // 订单卡片视图
@property (nonatomic, copy)   NSString *statusText;  // 状态文案
@property (nonatomic, copy)   NSString *buyerNick;   // 昵称
@property (nonatomic, copy)   NSString *orderId;     // 订单号（可能为空）
@property (nonatomic, copy)   NSString *productTitle;
@property (nonatomic, copy)   NSString *rawText;     // 卡片全文
@end
