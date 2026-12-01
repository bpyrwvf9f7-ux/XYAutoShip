//
//  XYASRuntimeProbe.m
//  XYAutoShip
//
#import "XYASRuntimeProbe.h"

@implementation XYASRuntimeProbe

+ (instancetype)shared {
    static XYASRuntimeProbe *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [XYASRuntimeProbe new]; });
    return inst;
}

- (instancetype)init {
    if (self = [super init]) [self loadKeywords];
    return self;
}

- (void)loadKeywords {
    NSString *path = [[NSBundle mainBundle] pathForResource:@"probe_keywords" ofType:@"plist"];
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:path] ?: @{};
    // 允许外部覆盖：/var/mobile/Documents/XYAutoShip/probe_keywords.plist
    NSString *ext = @"/var/mobile/Documents/XYAutoShip/probe_keywords.plist";
    if ([[NSFileManager defaultManager] fileExistsAtPath:ext]) {
        NSDictionary *e = [NSDictionary dictionaryWithContentsOfFile:ext];
        if (e) d = e;
    }
    _pendingStatusKeywords = d[@"pending_status"] ?: @[@"待发货", @"买家已付款", @"已付款"];
    _paidExcludeKeywords   = d[@"paid_exclude"]   ?: @[@"待付款", @"已关闭", @"已取消", @"已退款"];
    _nickMarkers           = d[@"nick_markers"]   ?: @[@"昵称", @"买家", @"用户"];
    _inputPlaceholders     = d[@"input_placeholders"] ?: @[@"输入", @"发送消息", @"说点什么"];
    _sendTitles            = d[@"send_titles"]    ?: @[@"发送", @"send"];
    _refreshTitles         = d[@"refresh_titles"] ?: @[@"刷新", @"已上架", @"我发布的", @"宝贝管理"];
}

#pragma mark - 顶层 VC
- (UIViewController *)topViewController {
    UIWindow *win = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.isKeyWindow && w.windowLevel == UIWindowLevelNormal) { win = w; break; }
    }
    if (!win) win = [UIApplication sharedApplication].keyWindow;
    UIViewController *vc = win.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    if ([vc isKindOfClass:[UINavigationController class]]) {
        vc = ((UINavigationController *)vc).visibleViewController ?: vc;
    } else if ([vc isKindOfClass:[UITabBarController class]]) {
        vc = ((UITabBarController *)vc).selectedViewController ?: vc;
    }
    return vc;
}

#pragma mark - 遍历
- (void)walkViews:(UIView *)root visit:(void (^)(UIView *))visit {
    if (!root) return;
    visit(root);
    for (UIView *sub in root.subviews) [self walkViews:sub visit:visit];
}

- (NSString *)textOfView:(UIView *)v {
    if ([v isKindOfClass:[UILabel class]]) return ((UILabel *)v).text;
    if ([v isKindOfClass:[UIButton class]]) return ((UIButton *)v).currentTitle;
    if ([v isKindOfClass:[UITextField class]]) return ((UITextField *)v).text;
    if ([v isKindOfClass:[UITextView class]]) return ((UITextView *)v).text;
    return nil;
}

- (BOOL)string:(NSString *)s containsAny:(NSArray<NSString *> *)keywords {
    if (!s.length) return NO;
    for (NSString *k in keywords) {
        if (k.length && [s rangeOfString:k].location != NSNotFound) return YES;
    }
    return NO;
}

#pragma mark - 命中卡片
// 找出同时包含"待发货关键词"且不含"排除关键词"的最小容器视图
- (NSArray<UIView *> *)orderCardViewsInView:(UIView *)root {
    NSMutableArray<UIView *> *cards = [NSMutableArray array];
    [self walkViews:root visit:^(UIView *v) {
        NSString *t = [self aggregateTextOfView:v];
        if (!t.length) return;
        BOOL hitPending = [self string:t containsAny:self.pendingStatusKeywords];
        BOOL excluded   = [self string:t containsAny:self.paidExcludeKeywords];
        if (!hitPending || excluded) return;
        // 只要"刚好包含状态文案"的最小视图：内部不再有其它也命中的子视图
        BOOL childAlsoHit = NO;
        for (UIView *sub in v.subviews) {
            NSString *st = [self aggregateTextOfView:sub];
            if ([self string:st containsAny:self.pendingStatusKeywords]) { childAlsoHit = YES; break; }
        }
        if (!childAlsoHit && v.frame.size.width > 100 && v.frame.size.height > 40) {
            [cards addObject:v];
        }
    }];
    return cards;
}

- (NSString *)aggregateTextOfView:(UIView *)v {
    NSMutableString *s = [NSMutableString string];
    [self walkViews:v visit:^(UIView *x) {
        NSString *t = [self textOfView:x];
        if (t.length) { [s appendString:t]; [s appendString:@" "]; }
    }];
    return s;
}

#pragma mark - 检测待发货订单
- (NSArray<XYASDetectedOrder *> *)detectPendingOrders {
    UIViewController *vc = [self topViewController];
    NSMutableArray<XYASDetectedOrder *> *result = [NSMutableArray array];
    NSArray<UIView *> *cards = [self orderCardViewsInView:vc.view];
    for (UIView *card in cards) {
        NSString *raw = [self aggregateTextOfView:card];
        XYASDetectedOrder *o = [XYASDetectedOrder new];
        o.view = card;
        o.rawText = raw;
        o.statusText = [self matchedKeyword:self.pendingStatusKeywords inText:raw] ?: @"待发货";
        o.buyerNick = [self nicknameInView:card];
        o.productTitle = [self titleInView:card];
        o.orderId = [self orderIdInText:raw];
        [result addObject:o];
    }
    return result;
}

- (NSString *)matchedKeyword:(NSArray<NSString *> *)keywords inText:(NSString *)text {
    for (NSString *k in keywords) {
        if (k.length && [text rangeOfString:k].location != NSNotFound) return k;
    }
    return nil;
}

// 订单号：优先 16~20 位连续数字
- (NSString *)orderIdInText:(NSString *)text {
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"\\b\\d{15,22}\\b"
                                                                        options:0 error:nil];
    NSTextCheckingResult *m = [re firstMatchInString:text options:0 range:NSMakeRange(0, text.length)];
    if (m) return [text substringWithRange:m.range];
    // 兜底：label 文字里带"订单号"
    __block NSString *found = nil;
    [self walkViews:[self topViewController].view visit:^(UIView *v) {
        if (found) return;
        NSString *t = [self textOfView:v];
        if (t && [t rangeOfString:@"订单号"].location != NSNotFound) {
            NSRegularExpression *r2 = [NSRegularExpression regularExpressionWithPattern:@"\\d{10,22}"
                                                                                options:0 error:nil];
            NSTextCheckingResult *m2 = [r2 firstMatchInString:t options:0 range:NSMakeRange(0, t.length)];
            if (m2) found = [t substringWithRange:m2.range];
        }
    }];
    return found;
}

#pragma mark - 商品标题
- (NSString *)titleInView:(UIView *)v {
    __block NSString *title = nil;
    [self walkViews:v visit:^(UIView *x) {
        if (title || ![x isKindOfClass:[UILabel class]]) return;
        NSString *t = ((UILabel *)x).text;
        if (t.length >= 4 && t.length <= 80 &&
            ![self string:t containsAny:self.pendingStatusKeywords] &&
            [t rangeOfString:@"¥"].location == NSNotFound) {
            title = t;
        }
    }];
    return title;
}

#pragma mark - 昵称
- (NSString *)nicknameInView:(UIView *)view {
    // 策略1：caption 里跟在"昵称/买家/用户"后面的短串
    NSString *raw = [self aggregateTextOfView:view];
    for (NSString *marker in self.nickMarkers) {
        NSRange r = [raw rangeOfString:marker];
        if (r.location != NSNotFound && NSMaxRange(r) <= raw.length) {
            NSUInteger remain = raw.length - NSMaxRange(r);
            NSString *tail = [[raw substringFromIndex:NSMaxRange(r)]
                substringToIndex:MIN(30, remain)];
            tail = [tail stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            NSArray *parts = [tail componentsSeparatedByCharactersInSet:
                              [NSCharacterSet characterSetWithCharactersInString:@"：: 　"]];
            for (NSString *p in parts) if (p.length >= 1 && p.length <= 20) return p;
        }
    }
    // 策略2：找小字号、短文本的 label（昵称通常比商品标题短）
    __block NSString *candidate = nil;
    [self walkViews:view visit:^(UIView *v) {
        if (candidate || ![v isKindOfClass:[UILabel class]]) return;
        UILabel *l = (UILabel *)v;
        NSString *t = l.text;
        if (t.length >= 1 && t.length <= 16 &&
            l.font.pointSize <= 14 &&
            ![self string:t containsAny:self.pendingStatusKeywords]) {
            candidate = t;
        }
    }];
    return candidate ?: @"";
}

#pragma mark - 已上架商品
- (NSArray<NSDictionary *> *)detectListedProducts {
    UIViewController *vc = [self topViewController];
    NSMutableArray<NSDictionary *> *result = [NSMutableArray array];
    // 找包含价格符号的卡片
    [self walkViews:vc.view visit:^(UIView *v) {
        NSString *t = [self aggregateTextOfView:v];
        if ([t rangeOfString:@"¥"].location == NSNotFound &&
            [t rangeOfString:@"￥"].location == NSNotFound) return;
        BOOL childHasPrice = NO;
        for (UIView *sub in v.subviews) {
            NSString *st = [self aggregateTextOfView:sub];
            if ([st rangeOfString:@"¥"].location != NSNotFound) { childHasPrice = YES; break; }
        }
        if (childHasPrice) return;
        NSString *title = [self titleInView:v];
        if (!title) return;
        // 提取价格
        NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"[¥￥]\\s*([0-9.]+)"
                                                                            options:0 error:nil];
        NSTextCheckingResult *m = [re firstMatchInString:t options:0 range:NSMakeRange(0, t.length)];
        NSString *price = m ? [t substringWithRange:[m rangeAtIndex:1]] : @"";
        NSString *itemId = [self itemIdInView:v];
        [result addObject:@{@"title":title, @"price":price, @"itemId":itemId ?: [NSUUID UUID].UUIDString}];
    }];
    return result;
}

- (NSString *)itemIdInView:(UIView *)v {
    __block NSString *found = nil;
    [self walkViews:v visit:^(UIView *x) {
        if (found || !x.accessibilityIdentifier) return;
        NSString *a = x.accessibilityIdentifier;
        NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"\\d{8,}"
                                                                            options:0 error:nil];
        NSTextCheckingResult *m = [re firstMatchInString:a options:0 range:NSMakeRange(0, a.length)];
        if (m) found = [a substringWithRange:m.range];
    }];
    return found;
}

#pragma mark - 聊天输入/发送
- (UIView *)findChatInputInView:(UIView *)root {
    __block UIView *input = nil;
    [self walkViews:root visit:^(UIView *v) {
        if (input) return;
        if ([v isKindOfClass:[UITextView class]] || [v isKindOfClass:[UITextField class]]) {
            NSString *ph = @"";
            if ([v isKindOfClass:[UITextView class]]) ph = ((UITextView *)v).text ?: @"";
            else ph = ((UITextField *)v).placeholder ?: @"";
            if ([self string:ph containsAny:self.inputPlaceholders] ||
                v.frame.size.height >= 30) {
                input = v;
            }
        }
    }];
    return input;
}

- (UIButton *)findSendButtonInView:(UIView *)root {
    __block UIButton *send = nil;
    [self walkViews:root visit:^(UIView *v) {
        if (send || ![v isKindOfClass:[UIButton class]]) return;
        UIButton *b = (UIButton *)v;
        NSString *t = b.currentTitle ?: b.accessibilityLabel ?: @"";
        if ([self string:t containsAny:self.sendTitles]) send = b;
    }];
    return send;
}

- (BOOL)sendText:(NSString *)text inView:(UIView *)root {
    UIView *input = [self findChatInputInView:root];
    if (!input) return NO;
    if ([input isKindOfClass:[UITextView class]]) ((UITextView *)input).text = text;
    else if ([input isKindOfClass:[UITextField class]]) ((UITextField *)input).text = text;
    // 通知代理（让 App 内部状态同步）
    [[NSNotificationCenter defaultCenter]
        postNotificationName:UITextViewTextDidChangeNotification object:input];
    UIButton *send = [self findSendButtonInView:root];
    if (send) {
        [send sendActionsForControlEvents:UIControlEventTouchUpInside];
        return YES;
    }
    // 兜底：模拟回车
    if ([input isKindOfClass:[UITextView class]]) {
        NSString *newline = [((UITextView *)input).text stringByAppendingString:@"\n"];
        ((UITextView *)input).text = newline;
        return YES;
    }
    return NO;
}

@end
