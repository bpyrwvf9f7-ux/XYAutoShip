//
//  XYASProductsVC.m
//  XYAutoShip
//
#import "XYASProductsVC.h"
#import "XYASCardConfigVC.h"
#import "XYASDataStore.h"
#import "XYASRuntimeProbe.h"
#import "XYASModels.h"

@interface XYASProductsVC ()
@property (nonatomic, strong) NSArray<XYASProduct *> *products;
@end

@implementation XYASProductsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"商品管理";
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];
    [self.tableView registerClass:[UITableViewCell class] forCellReuseIdentifier:@"cell"];
    self.navigationItem.rightBarButtonItems = @[
        [[UIBarButtonItem alloc] initWithTitle:@"刷新已上架" style:UIBarButtonItemStylePlain
                                        target:self action:@selector(refreshListed)],
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                       target:self action:@selector(addProduct)]
    ];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.products = [[XYASDataStore shared] products];
    [self.tableView reloadData];
}

#pragma mark - 刷新已上架商品
- (void)refreshListed {
    // 提示用户先切到"我发布的"页面
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"刷新已上架商品"
        message:@"请先切到闲鱼的「我发布的 / 宝贝管理」页面，再点确定。插件会扫描当前界面的商品。"
        preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weak = self;
    [confirm addAction:[UIAlertAction actionWithTitle:@"确定扫描" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        // 关掉菜单窗口让用户能操作 App，扫描当前页
        NSArray<NSDictionary *> *found = [[XYASRuntimeProbe shared] detectListedProducts];
        NSInteger added = 0;
        for (NSDictionary *d in found) {
            XYASProduct *p = [[XYASDataStore shared] addOrUpdateProductWithItemId:d[@"itemId"]
                                                                            title:d[@"title"]
                                                                            price:d[@"price"]];
            if (p) added++;
        }
        [[XYASDataStore shared] log:@"刷新已上架商品：发现 %lu，入库 %ld",
                                    (unsigned long)found.count, (long)added];
        weak.products = [[XYASDataStore shared] products];
        [weak.tableView reloadData];
        [weak showResult:[NSString stringWithFormat:@"扫描到 %lu 个商品，已入库 %ld 个",
                          (unsigned long)found.count, (long)added]];
    }]];
    [self presentViewController:confirm animated:YES completion:nil];
}

#pragma mark - 手动新增
- (void)addProduct {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"新增商品"
        message:@"填写商品标题（用于识别订单）" preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *t) { t.placeholder = @"商品标题"; }];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *t) { t.placeholder = @"商品ID（可选）"; }];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"添加" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *title = ac.textFields[0].text;
        NSString *itemId = ac.textFields[1].text.length ? ac.textFields[1].text : [NSUUID UUID].UUIDString;
        if (title.length) {
            [[XYASDataStore shared] addOrUpdateProductWithItemId:itemId title:title price:@""];
            weak.products = [[XYASDataStore shared] products];
            [weak.tableView reloadData];
        }
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)showResult:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"扫描结果"
        message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - TableView
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.products.count; }

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [tv dequeueReusableCellWithIdentifier:@"cell" forIndexPath:ip];
    XYASProduct *p = self.products[ip.row];
    c.textLabel.text = p.title;
    c.detailTextLabel.text = [NSString stringWithFormat:@"卡密 %lu 张 · %@",
                              (unsigned long)p.cards.count, p.enabled ? @"启用" : @"停用"];
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return c;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    XYASCardConfigVC *vc = [XYASCardConfigVC new];
    vc.product = self.products[ip.row];
    [self.navigationController pushViewController:vc animated:YES];
}

- (BOOL)tableView:(UITableView *)tv canEditRowAtIndexPath:(NSIndexPath *)ip { return YES; }

- (void)tableView:(UITableView *)tv commitEditingStyle:(UITableViewCellEditingStyle)style
                                    forRowAtIndexPath:(NSIndexPath *)ip {
    if (style == UITableViewCellEditingStyleDelete) {
        XYASProduct *p = self.products[ip.row];
        [[XYASDataStore shared] removeProductWithItemId:p.itemId];
        self.products = [[XYASDataStore shared] products];
        [tv deleteRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationAutomatic];
    }
}

@end
