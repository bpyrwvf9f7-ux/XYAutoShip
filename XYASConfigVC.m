//
//  XYASConfigVC.m
//  XYAutoShip
//
#import "XYASConfigVC.h"
#import "XYASDataStore.h"
#import "XYASDeliveryEngine.h"
#import "XYASModels.h"

@interface XYASConfigVC ()
@property (nonatomic, strong) UISwitch *mainSwitch;
@property (nonatomic, strong) UISwitch *drySwitch;
@property (nonatomic, strong) UITextField *intervalField;
@property (nonatomic, strong) UITextField *tplField;
@property (nonatomic, strong) NSArray<XYASOrder *> *orders;
@property (nonatomic, strong) NSArray<NSString *> *logs;
@end

@implementation XYASConfigVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.showOrders ? @"订单记录" : @"设置";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];
    [self.tableView registerClass:[UITableViewCell class] forCellReuseIdentifier:@"cell"];
    if (!self.showOrders) {
        self.navigationItem.rightBarButtonItem =
            [[UIBarButtonItem alloc] initWithTitle:@"立即扫描" style:UIBarButtonItemStylePlain
                                            target:self action:@selector(scanNow)];
    } else {
        self.navigationItem.rightBarButtonItem =
            [[UIBarButtonItem alloc] initWithTitle:@"清空" style:UIBarButtonItemStylePlain
                                            target:self action:@selector(clearOrders)];
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.orders = [[XYASDataStore shared] orders];
    self.logs = [[XYASDataStore shared] logs];
    [self.tableView reloadData];
}

#pragma mark - 动作
- (void)scanNow {
    dispatch_async(dispatch_get_global_queue(0, 0), ^{
        NSDictionary *r = [[XYASDeliveryEngine shared] runOnce];
        dispatch_async(dispatch_get_main_queue(), ^{
            UIAlertController *a = [UIAlertController alertControllerWithTitle:@"扫描完成"
                message:[NSString stringWithFormat:@"检测 %@ · 发货 %@ · 跳过 %@ · 失败 %@",
                         r[@"detected"], r[@"shipped"], r[@"skipped"], r[@"failed"]]
                preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:a animated:YES completion:nil];
        });
    });
}

- (void)clearOrders {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"清空订单记录"
        message:@"仅清空记录，卡密池不受影响" preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"清空" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        [[XYASDataStore shared] clearOrders];
        self.orders = @[];
        [self.tableView reloadData];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)switchChanged:(UISwitch *)s {
    XYASDataStore *d = [XYASDataStore shared];
    if (s == self.mainSwitch) {
        d.autoShipEnabled = s.on;
        [d saveSettings];
        if (s.on) [[XYASDeliveryEngine shared] start]; else [[XYASDeliveryEngine shared] stop];
        [d log:@"自动发货总开关 -> %@", s.on ? @"开" : @"关"];
    } else if (s == self.drySwitch) {
        d.dryRun = s.on;
        [d saveSettings];
        [d log:@"演练模式 -> %@", s.on ? @"开" : @"关"];
    }
}

- (void)intervalChanged:(UITextField *)t {
    NSInteger v = [t.text integerValue];
    if (v < 5) v = 5;
    [XYASDataStore shared].pollInterval = v;
    [[XYASDataStore shared] saveSettings];
    t.text = [NSString stringWithFormat:@"%ld", (long)v];
    [[XYASDeliveryEngine shared] refreshInterval];
}

- (void)tplChanged:(UITextField *)t {
    [XYASDataStore shared].globalTemplate = t.text.length ? t.text : @"（%@）您的卡密为（%@）";
    [[XYASDataStore shared] saveSettings];
}

#pragma mark - TableView
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return self.showOrders ? 2 : 3; }

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    if (self.showOrders) return s == 0 ? self.orders.count : self.logs.count;
    if (s == 0) return 3;
    if (s == 1) return 1;
    return self.logs.count;
}

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    if (self.showOrders) return s == 0 ? @"发货记录" : @"运行日志";
    return @[@"自动发货", @"全局模板", @"运行日志"][s];
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [tv dequeueReusableCellWithIdentifier:@"cell" forIndexPath:ip];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    c.accessoryView = nil;
    c.textLabel.font = [UIFont systemFontOfSize:14];
    if (self.showOrders) {
        if (ip.section == 0) {
            XYASOrder *o = self.orders[ip.row];
            NSString *st = @[@"待处理", @"已发货", @"失败", @"跳过"][o.status];
            c.textLabel.text = [NSString stringWithFormat:@"%@ · %@ · %@", st, o.buyerNick ?: @"", o.productTitle ?: @""];
            c.detailTextLabel.text = o.error.length ? o.error : (o.cardCode ?: o.shippedAt ?: @"");
            c.textLabel.numberOfLines = 1;
        } else {
            c.textLabel.text = self.logs[ip.row];
            c.textLabel.font = [UIFont fontWithName:@"Menlo" size:11];
            c.textLabel.numberOfLines = 0;
        }
        return c;
    }

    XYASDataStore *d = [XYASDataStore shared];
    if (ip.section == 0) {
        if (ip.row == 0) {
            c.textLabel.text = @"自动发货总开关";
            if (!self.mainSwitch) {
                self.mainSwitch = [UISwitch new];
                [self.mainSwitch addTarget:self action:@selector(switchChanged:)
                          forControlEvents:UIControlEventValueChanged];
            }
            self.mainSwitch.on = d.autoShipEnabled;
            c.accessoryView = self.mainSwitch;
        } else if (ip.row == 1) {
            c.textLabel.text = @"演练模式（只记录不发送）";
            if (!self.drySwitch) {
                self.drySwitch = [UISwitch new];
                [self.drySwitch addTarget:self action:@selector(switchChanged:)
                         forControlEvents:UIControlEventValueChanged];
            }
            self.drySwitch.on = d.dryRun;
            c.accessoryView = self.drySwitch;
        } else {
            c.textLabel.text = @"轮询间隔（秒）";
            if (!self.intervalField) {
                self.intervalField = [[UITextField alloc] initWithFrame:CGRectMake(0,0,70,30)];
                self.intervalField.keyboardType = UIKeyboardTypeNumberPad;
                self.intervalField.textAlignment = NSTextAlignmentRight;
                [self.intervalField addTarget:self action:@selector(intervalChanged:)
                          forControlEvents:UIControlEventEditingDidEnd];
            }
            self.intervalField.text = [NSString stringWithFormat:@"%ld", (long)d.pollInterval];
            c.accessoryView = self.intervalField;
        }
    } else if (ip.section == 1) {
        c.textLabel.text = @"全局模板";
        if (!self.tplField) {
            self.tplField = [[UITextField alloc] initWithFrame:CGRectMake(0,0,200,30)];
            self.tplField.font = [UIFont systemFontOfSize:12];
            self.tplField.textAlignment = NSTextAlignmentRight;
            [self.tplField addTarget:self action:@selector(tplChanged:)
                    forControlEvents:UIControlEventEditingDidEnd];
        }
        self.tplField.text = d.globalTemplate;
        c.accessoryView = self.tplField;
    } else {
        c.textLabel.text = self.logs[ip.row];
        c.textLabel.font = [UIFont fontWithName:@"Menlo" size:11];
        c.textLabel.numberOfLines = 0;
    }
    return c;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    if (!self.showOrders && ip.section == 2) return 44;
    return 52;
}

@end
