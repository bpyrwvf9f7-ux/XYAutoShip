//
//  XYASCardConfigVC.m
//  XYAutoShip
//
#import "XYASCardConfigVC.h"
#import "XYASDataStore.h"

#pragma mark - 多行文本导入页
@interface XYASTextImportVC : UIViewController
@property (nonatomic, copy) void (^onDone)(NSString *text);
@property (nonatomic, strong) UITextView *tv;
@end
@implementation XYASTextImportVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];
    self.title = @"粘贴卡密";
    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
            target:self action:@selector(cancel)];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
            target:self action:@selector(done)];
    self.tv = [[UITextView alloc] initWithFrame:CGRectInset(self.view.bounds, 16, 80)];
    self.tv.font = [UIFont fontWithName:@"Menlo" size:14];
    self.tv.backgroundColor = [UIColor whiteColor];
    self.tv.layer.cornerRadius = 8;
    self.tv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.tv];
    UILabel *tip = [[UILabel alloc] initWithFrame:CGRectMake(16, 74, self.view.bounds.size.width-32, 40)];
    tip.text = @"一行一个卡密，自动去重。可在此同时粘贴上百张。";
    tip.font = [UIFont systemFontOfSize:13];
    tip.textColor = [UIColor secondaryLabelColor];
    tip.numberOfLines = 0;
    [self.view addSubview:tip];
}
- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)done {
    NSString *t = self.tv.text;
    [self dismissViewControllerAnimated:YES completion:^{ if (self.onDone) self.onDone(t); }];
}
@end

@interface XYASCardConfigVC () <UITextViewDelegate>
@property (nonatomic, strong) NSArray<NSString *> *cards;
@property (nonatomic, strong) UISwitch *enableSwitch;
@property (nonatomic, strong) UISwitch *globalTplSwitch;
@property (nonatomic, strong) UITextField *tplField;
@end

@implementation XYASCardConfigVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.product.title ?: @"商品配置";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];
    [self.tableView registerClass:[UITableViewCell class] forCellReuseIdentifier:@"cell"];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                       target:self action:@selector(importCards)];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.cards = [self.product.cards copy];
    [self.tableView reloadData];
}

#pragma mark - 导入卡密
- (void)importCards {
    XYASTextImportVC *importVC = [XYASTextImportVC new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:importVC];
    __weak typeof(self) weak = self;
    importVC.onDone = ^(NSString *text) {
        NSArray *lines = [text componentsSeparatedByCharactersInSet:
                          [NSCharacterSet newlineCharacterSet]];
        NSInteger added = 0;
        for (NSString *line in lines) {
            NSString *code = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if (!code.length) continue;
            if (![weak.product.cards containsObject:code]) {
                [weak.product.cards addObject:code];
                added++;
            }
        }
        [[XYASDataStore shared] saveProducts];
        weak.cards = [weak.product.cards copy];
        [weak.tableView reloadData];
        [weak toast:[NSString stringWithFormat:@"导入 %ld 张卡密", (long)added]];
    };
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)toast:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:msg
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:a animated:YES completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1.2*NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [a dismissViewControllerAnimated:YES completion:nil];
    });
}

#pragma mark - TableView
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 4; }

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    if (s == 0) return 3;               // 开关/模板
    if (s == 1) return 1;               // 使用说明
    if (s == 2) return self.cards.count;// 卡密池
    return self.product.usedCards.count; // 已发记录
}

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return @[@"发货设置", @"消息格式", @"未使用卡密", @"已发出"][s];
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [tv dequeueReusableCellWithIdentifier:@"cell" forIndexPath:ip];
    c.accessoryType = UITableViewCellAccessoryNone;
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    if (ip.section == 0) {
        if (ip.row == 0) {
            c.textLabel.text = @"为本商品开启自动发货";
            if (!self.enableSwitch) {
                self.enableSwitch = [UISwitch new];
                [self.enableSwitch addTarget:self action:@selector(enableChanged:)
                            forControlEvents:UIControlEventValueChanged];
            }
            self.enableSwitch.on = self.product.enabled;
            c.accessoryView = self.enableSwitch;
        } else if (ip.row == 1) {
            c.textLabel.text = @"使用全局消息模板";
            if (!self.globalTplSwitch) {
                self.globalTplSwitch = [UISwitch new];
                [self.globalTplSwitch addTarget:self action:@selector(globalTplChanged:)
                            forControlEvents:UIControlEventValueChanged];
            }
            self.globalTplSwitch.on = self.product.useGlobalTemplate;
            c.accessoryView = self.globalTplSwitch;
        } else {
            c.textLabel.text = @"专属模板";
            if (!self.tplField) {
                self.tplField = [[UITextField alloc] initWithFrame:CGRectMake(0,0,180,30)];
                self.tplField.placeholder = @"%@昵称 %@卡密";
                self.tplField.font = [UIFont systemFontOfSize:13];
                self.tplField.textAlignment = NSTextAlignmentRight;
                [self.tplField addTarget:self action:@selector(tplChanged:)
                        forControlEvents:UIControlEventEditingDidEnd];
            }
            self.tplField.text = self.product.messageTemplate;
            self.tplField.enabled = !self.product.useGlobalTemplate;
            c.accessoryView = self.tplField;
        }
    } else if (ip.section == 1) {
        c.textLabel.text = @"（昵称）您的卡密为（卡密）";
        c.textLabel.font = [UIFont systemFontOfSize:13];
        c.textLabel.textColor = [UIColor secondaryLabelColor];
    } else if (ip.section == 2) {
        c.textLabel.text = self.cards[ip.row];
        c.textLabel.font = [UIFont fontWithName:@"Menlo" size:13];
    } else {
        NSDictionary *d = self.product.usedCards[ip.row];
        c.textLabel.text = [NSString stringWithFormat:@"%@ · %@", d[@"card"], d[@"at"] ?: @""];
        c.textLabel.font = [UIFont systemFontOfSize:13];
    }
    return c;
}

- (void)enableChanged:(UISwitch *)s { self.product.enabled = s.on; [[XYASDataStore shared] saveProducts]; }
- (void)globalTplChanged:(UISwitch *)s {
    self.product.useGlobalTemplate = s.on;
    [[XYASDataStore shared] saveProducts];
    [self.tableView reloadData];
}
- (void)tplChanged:(UITextField *)t {
    self.product.messageTemplate = t.text;
    [[XYASDataStore shared] saveProducts];
}

- (BOOL)tableView:(UITableView *)tv canEditRowAtIndexPath:(NSIndexPath *)ip { return ip.section == 2; }
- (void)tableView:(UITableView *)tv commitEditingStyle:(UITableViewCellEditingStyle)style
                                    forRowAtIndexPath:(NSIndexPath *)ip {
    if (style == UITableViewCellEditingStyleDelete && ip.section == 2) {
        [self.product.cards removeObjectAtIndex:ip.row];
        [[XYASDataStore shared] saveProducts];
        self.cards = [self.product.cards copy];
        [tv deleteRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationAutomatic];
    }
}

@end
