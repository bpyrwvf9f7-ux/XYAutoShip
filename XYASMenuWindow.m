//
//  XYASMenuWindow.m
//  XYAutoShip
//
#import "XYASMenuWindow.h"
#import "XYASProductsVC.h"
#import "XYASConfigVC.h"
#import "XYASDataStore.h"
#import "XYASDeliveryEngine.h"
#import "XYASRuntimeProbe.h"

@interface XYASMenuWindow () <UIGestureRecognizerDelegate>
@property (nonatomic, strong) UIView *ball;
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, assign) BOOL panelShown;
@end

@implementation XYASMenuWindow

+ (instancetype)shared {
    static XYASMenuWindow *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        inst = [[XYASMenuWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    });
    return inst;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        self.windowLevel = UIWindowLevelAlert + 100;
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = YES;
        [self makeKeyAndVisible];
        [self buildBall];
    }
    return self;
}

- (void)buildBall {
    CGFloat size = 56;
    _ball = [[UIView alloc] initWithFrame:CGRectMake([UIScreen mainScreen].bounds.size.width - size - 12,
                                                     160, size, size)];
    _ball.backgroundColor = [UIColor colorWithRed:0.07 green:0.72 blue:0.62 alpha:0.95];
    _ball.layer.cornerRadius = size/2;
    _ball.layer.shadowColor = [UIColor blackColor].CGColor;
    _ball.layer.shadowOpacity = 0.35;
    _ball.layer.shadowRadius = 6;
    _ball.layer.shadowOffset = CGSizeMake(0, 3);
    _ball.userInteractionEnabled = YES;

    UILabel *label = [[UILabel alloc] initWithFrame:_ball.bounds];
    label.text = @"发";
    label.textColor = [UIColor whiteColor];
    label.font = [UIFont boldSystemFontOfSize:20];
    label.textAlignment = NSTextAlignmentCenter;
    [_ball addSubview:label];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(onPan:)];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTap)];
    tap.delegate = self;
    [_ball addGestureRecognizer:pan];
    [_ball addGestureRecognizer:tap];
    [self addSubview:_ball];
}

- (void)onPan:(UIPanGestureRecognizer *)g {
    CGPoint p = [g translationInView:self];
    g.view.center = CGPointMake(g.view.center.x + p.x, g.view.center.y + p.y);
    [g setTranslation:CGPointZero inView:self];
    if (g.state == UIGestureRecognizerStateEnded) {
        CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
        CGRect f = g.view.frame;
        f.origin.x = MAX(6, MIN(w - f.size.width - 6, f.origin.x));
        f.origin.y = MAX(60, MIN(h - f.size.height - 60, f.origin.y));
        [UIView animateWithDuration:0.2 animations:^{ g.view.frame = f; }];
    }
}

- (void)onTap {
    if (self.panelShown) [self hide]; else [self show];
}

- (void)show {
    [self buildPanel];
    self.panelShown = YES;
}

- (void)hide {
    [self.panel removeFromSuperview];
    self.panel = nil;
    self.panelShown = NO;
}

- (void)toggle { self.panelShown ? [self hide] : [self show]; }

- (void)buildPanel {
    [self.panel removeFromSuperview];
    CGFloat w = 280, rowH = 52, count = 6;
    CGFloat x = MIN(self.ball.frame.origin.x, [UIScreen mainScreen].bounds.size.width - w - 12);
    CGFloat y = self.ball.frame.origin.y + 70;
    _panel = [[UIView alloc] initWithFrame:CGRectMake(MAX(12, x), y, w, rowH*count + 16)];
    _panel.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.97];
    _panel.layer.cornerRadius = 14;
    _panel.layer.shadowColor = [UIColor blackColor].CGColor;
    _panel.layer.shadowOpacity = 0.4;
    _panel.layer.shadowRadius = 10;

    NSArray *items = @[
        @{@"t":@"商品管理（刷新/配置）", @"a":@"products"},
        @{@"t":@"自动发货：开/关",        @"a":@"toggle"},
        @{@"t":@"立即扫描一轮",           @"a":@"scan"},
        @{@"t":@"订单记录",               @"a":@"orders"},
        @{@"t":@"设置",                   @"a":@"settings"},
        @{@"t":@"关闭菜单",               @"a":@"close"}
    ];
    for (NSInteger i = 0; i < items.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(8, 8 + i*rowH, w - 16, rowH - 6);
        [b setTitle:items[i][@"t"] forState:UIControlStateNormal];
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:15];
        b.backgroundColor = [UIColor colorWithWhite:0.2 alpha:1];
        b.layer.cornerRadius = 8;
        b.tag = i;
        [b addTarget:self action:@selector(onItem:) forControlEvents:UIControlEventTouchUpInside];
        [_panel addSubview:b];
    }
    [self addSubview:_panel];
}

- (void)onItem:(UIButton *)sender {
    NSArray *acts = @[@"products", @"toggle", @"scan", @"orders", @"settings", @"close"];
    NSString *act = acts[sender.tag];
    [self hide];

    UIViewController *top = [[XYASRuntimeProbe shared] topViewController];
    if ([act isEqualToString:@"products"]) {
        XYASProductsVC *vc = [XYASProductsVC new];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
        [top presentViewController:nav animated:YES completion:nil];
    } else if ([act isEqualToString:@"settings"]) {
        XYASConfigVC *vc = [XYASConfigVC new];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
        [top presentViewController:nav animated:YES completion:nil];
    } else if ([act isEqualToString:@"toggle"]) {
        XYASDataStore *s = [XYASDataStore shared];
        s.autoShipEnabled = !s.autoShipEnabled;
        [s saveSettings];
        if (s.autoShipEnabled) [[XYASDeliveryEngine shared] start]; else [[XYASDeliveryEngine shared] stop];
        [s log:@"自动发货总开关 -> %@", s.autoShipEnabled ? @"开" : @"关"];
    } else if ([act isEqualToString:@"scan"]) {
        dispatch_async(dispatch_get_global_queue(0, 0), ^{
            [[XYASDeliveryEngine shared] runOnce];
        });
    } else if ([act isEqualToString:@"orders"]) {
        // 复用设置页里的订单记录区
        XYASConfigVC *vc = [XYASConfigVC new];
        vc.showOrders = YES;
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
        [top presentViewController:nav animated:YES completion:nil];
    }
}

#pragma mark - 穿透：菜单之外不拦截点击
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    if (hit == self) return nil;
    return hit;
}

@end
