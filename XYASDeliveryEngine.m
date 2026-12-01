//
//  XYASDeliveryEngine.m
//  XYAutoShip
//
#import "XYASDeliveryEngine.h"
#import "XYASDataStore.h"
#import "XYASRuntimeProbe.h"
#import "XYASModels.h"

@interface XYASDeliveryEngine ()
@property (nonatomic, strong) dispatch_source_t timer;
@property (nonatomic, assign) BOOL isRunning;
@property (nonatomic, assign) BOOL busy;   // 防止上一轮没跑完又触发
@end

@implementation XYASDeliveryEngine

+ (instancetype)shared {
    static XYASDeliveryEngine *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [XYASDeliveryEngine new]; });
    return inst;
}

- (BOOL)running { return self.isRunning; }

#pragma mark - 线程工具
// 在主线程同步执行 block（调用方必须位于后台线程）
- (void)runOnMainSync:(void (^)(void))block {
    if ([NSThread isMainThread]) { block(); return; }
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_main_queue(), ^{
        block();
        dispatch_semaphore_signal(sem);
    });
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC));
}

// 模板渲染：依次把第 1、2 个 %@ 替换为昵称、卡密（避免用户模板里有其它 % 导致崩溃）
- (NSString *)renderTemplate:(NSString *)tpl nick:(NSString *)nick card:(NSString *)card {
    if (!tpl.length) tpl = @"（%@）您的卡密为（%@）";
    NSArray *parts = [tpl componentsSeparatedByString:@"%@"];
    NSMutableString *out = [NSMutableString string];
    for (NSInteger i = 0; i < parts.count; i++) {
        [out appendString:parts[i]];
        if (i == 0) [out appendString:nick ?: @""];
        else if (i == 1) [out appendString:card ?: @""];
        else if (i < parts.count - 1) [out appendString:@"%@"]; // 多余占位原样保留
    }
    return out;
}

#pragma mark - 生命周期
- (void)start {
    if (self.timer) return;
    self.isRunning = YES;
    [self scheduleTimer];
    [[XYASDataStore shared] log:@"自动发货引擎已启动"];
}

- (void)stop {
    if (self.timer) { dispatch_source_cancel(self.timer); self.timer = nil; }
    self.isRunning = NO;
    [[XYASDataStore shared] log:@"自动发货引擎已停止"];
}

- (void)scheduleTimer {
    NSInteger interval = MAX(5, [XYASDataStore shared].pollInterval);
    dispatch_queue_t q = dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0);
    self.timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, q);
    dispatch_source_set_timer(self.timer,
                              dispatch_walltime(NULL, (int64_t)interval * NSEC_PER_SEC),
                              (uint64_t)interval * NSEC_PER_SEC,
                              1 * NSEC_PER_SEC);
    __weak typeof(self) weak = self;
    dispatch_source_set_event_handler(self.timer, ^{
        XYASDeliveryEngine *s = weak;
        if (!s || !s.isRunning) return;
        if (![XYASDataStore shared].autoShipEnabled) return;
        [s runOnce];   // 已在 global queue（后台线程），不会死锁
    });
    dispatch_resume(self.timer);
}

- (void)refreshInterval {
    if (!self.timer) return;
    dispatch_source_cancel(self.timer);
    self.timer = nil;
    [self scheduleTimer];
}

#pragma mark - 一轮
- (NSDictionary *)runOnce {
    // 约定：runOnce 必须在后台线程执行。若被主线程调用，异步转后台避免 semaphore 死锁。
    if ([NSThread isMainThread]) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            [self runOnce];
        });
        return @{@"async":@1};
    }
    if (self.busy) return @{@"error":@"上一轮仍在执行"};
    self.busy = YES;

    XYASDataStore *store = [XYASDataStore shared];
    NSMutableDictionary *stat = [@{@"detected":@0, @"shipped":@0, @"skipped":@0, @"failed":@0} mutableCopy];

    // 扫描当前页面待发货订单（UI 操作，切主线程同步）
    __block NSArray<XYASDetectedOrder *> *orders = @[];
    [self runOnMainSync:^{
        orders = [[XYASRuntimeProbe shared] detectPendingOrders];
    }];
    stat[@"detected"] = @(orders.count);
    [store log:@"扫描到 %lu 个待发货订单", (unsigned long)orders.count];

    for (XYASDetectedOrder *o in orders) {
        NSString *key = o.orderId.length ? o.orderId :
            [NSString stringWithFormat:@"auto_%@_%@", o.buyerNick ?: @"", o.productTitle ?: @""];
        if ([store hasOrderId:key]) {
            stat[@"skipped"] = @([stat[@"skipped"] integerValue] + 1);
            continue;
        }

        XYASProduct *product = [store productWithTitle:o.productTitle];
        if (!product) {
            [store log:@"订单 %@ 未匹配到配置商品，跳过", key];
            [self recordOrder:key nick:o.buyerNick product:o.productTitle card:nil
                       status:3 error:@"未匹配商品"];
            stat[@"skipped"] = @([stat[@"skipped"] integerValue] + 1);
            continue;
        }
        if (!product.enabled) {
            [self recordOrder:key nick:o.buyerNick product:o.productTitle card:nil
                       status:3 error:@"商品已停用"];
            stat[@"skipped"] = @([stat[@"skipped"] integerValue] + 1);
            continue;
        }
        if (![product hasCard]) {
            [store log:@"商品[%@]卡密不足", product.title];
            [self recordOrder:key nick:o.buyerNick product:o.productTitle card:nil
                       status:2 error:@"卡密不足"];
            stat[@"failed"] = @([stat[@"failed"] integerValue] + 1);
            continue;
        }

        // 取卡密 + 生成文案
        NSString *card = [product takeCard];
        [store saveProducts];
        NSString *tpl = product.useGlobalTemplate ? store.globalTemplate : product.messageTemplate;
        NSString *nick = o.buyerNick.length ? o.buyerNick : @"亲";
        NSString *text = [self renderTemplate:tpl nick:nick card:card];

        // 进入买家聊天
        BOOL opened = [self openChatForOrder:o];
        BOOL sent = NO;
        if (opened) {
            sent = [self deliverText:text dryRun:store.dryRun];
        } else {
            [store log:@"订单 %@ 无法进入买家聊天", key];
        }

        if (sent) {
            [self recordOrder:key nick:nick product:o.productTitle card:card
                       status:1 error:nil text:text];
            stat[@"shipped"] = @([stat[@"shipped"] integerValue] + 1);
            [store log:@"订单 %@ 发货成功，卡密尾号 %@", key,
             [card substringFromIndex:MAX(0, (NSInteger)card.length - 4)]];
        } else {
            [product returnLastCard:card];
            [store saveProducts];
            [self recordOrder:key nick:nick product:o.productTitle card:nil
                       status:2 error:@"消息发送失败"];
            stat[@"failed"] = @([stat[@"failed"] integerValue] + 1);
        }

        // 退回订单列表，处理下一单
        [self runOnMainSync:^{
            UIViewController *vc = [[XYASRuntimeProbe shared] topViewController];
            if (vc.navigationController) [vc.navigationController popViewControllerAnimated:NO];
        }];
        [NSThread sleepForTimeInterval:0.6];
    }

    self.busy = NO;
    [store log:@"本轮结束: %@", stat];
    return stat;
}

#pragma mark - 进入聊天
- (BOOL)openChatForOrder:(XYASDetectedOrder *)o {
    __block BOOL ok = NO;
    [self runOnMainSync:^{
        __block UIButton *chatBtn = nil;
        [[XYASRuntimeProbe shared] walkViews:o.view visit:^(UIView *x) {
            if (chatBtn || ![x isKindOfClass:[UIButton class]]) return;
            UIButton *b = (UIButton *)x;
            NSString *t = b.currentTitle ?: @"";
            if ([t rangeOfString:@"聊天"].location != NSNotFound ||
                [t rangeOfString:@"联系"].location != NSNotFound ||
                [t rangeOfString:@"消息"].location != NSNotFound) {
                chatBtn = b;
            }
        }];
        if (chatBtn) {
            [chatBtn sendActionsForControlEvents:UIControlEventTouchUpInside];
            ok = YES;
        } else {
            [[XYASDataStore shared] log:@"订单卡片未找到聊天按钮，请补充 send/聊天 关键词"];
        }
    }];
    [NSThread sleepForTimeInterval:0.8];  // 等聊天页加载
    return ok;
}

#pragma mark - 发送
- (BOOL)deliverText:(NSString *)text dryRun:(BOOL)dryRun {
    if (dryRun) {
        [[XYASDataStore shared] log:@"[演练] 将发送: %@", text];
        return YES;
    }
    __block BOOL sent = NO;
    [self runOnMainSync:^{
        UIViewController *vc = [[XYASRuntimeProbe shared] topViewController];
        sent = [[XYASRuntimeProbe shared] sendText:text inView:vc.view];
    }];
    return sent;
}

// 保留旧签名兼容外部调用
- (BOOL)deliverOrderId:(NSString *)orderId
                  nick:(NSString *)nick
               product:(NSString *)productTitle
                  text:(NSString *)text
               dryRun:(BOOL)dryRun {
    return [self deliverText:text dryRun:dryRun];
}

#pragma mark - 记录
// 不带 text 的便捷重载
- (void)recordOrder:(NSString *)key
                nick:(NSString *)nick
             product:(NSString *)product
                card:(NSString *)card
              status:(NSInteger)status
               error:(NSString *)error {
    [self recordOrder:key nick:nick product:product card:card status:status error:error text:nil];
}

- (void)recordOrder:(NSString *)key
                nick:(NSString *)nick
             product:(NSString *)product
                card:(NSString *)card
              status:(NSInteger)status
               error:(NSString *)error
                text:(NSString *)text {
    XYASOrder *o = [XYASOrder new];
    o.orderId = key;
    o.buyerNick = nick ?: @"";
    o.productTitle = product ?: @"";
    o.cardCode = card ?: @"";
    o.status = status;
    o.error = error ?: @"";
    o.message = text ?: @"";
    o.createdAt = [NSDateFormatter localizedStringFromDate:[NSDate date]
                                                 dateStyle:NSDateFormatterShortStyle
                                                 timeStyle:NSDateFormatterShortStyle];
    if (status == 1) o.shippedAt = o.createdAt;
    [[XYASDataStore shared] addOrder:o];
}

@end
