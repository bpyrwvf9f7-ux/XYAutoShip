//
//  XYASDataStore.m
//  XYAutoShip
//
#import "XYASDataStore.h"

static NSString *const kDir  = @"/var/mobile/Documents/XYAutoShip";
static NSString *const kProd = @"products.archive";
static NSString *const kOrd  = @"orders.archive";
static NSString *const kSet  = @"settings.plist";
static NSString *const kLog  = @"runtime.log";

@implementation XYASDataStore {
    NSMutableArray<XYASProduct *> *_products;
    NSMutableArray<XYASOrder *>   *_orders;
    NSMutableArray<NSString *>    *_logs;
    NSRecursiveLock *_lock;
}

+ (instancetype)shared {
    static XYASDataStore *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [XYASDataStore new]; });
    return inst;
}

- (instancetype)init {
    if (self = [super init]) {
        _lock = [NSRecursiveLock new];
        [[NSFileManager defaultManager] createDirectoryAtPath:kDir
                                  withIntermediateDirectories:YES
                                                   attributes:nil error:nil];
        [self load];
    }
    return self;
}

- (NSString *)path:(NSString *)name { return [kDir stringByAppendingPathComponent:name]; }

- (void)load {
    NSString *pp = [self path:kProd];
    NSArray *p = [NSKeyedUnarchiver unarchiveObjectWithFile:pp];
    _products = p ? [p mutableCopy] : [NSMutableArray array];

    NSString *op = [self path:kOrd];
    NSArray *o = [NSKeyedUnarchiver unarchiveObjectWithFile:op];
    _orders = o ? [o mutableCopy] : [NSMutableArray array];

    NSMutableDictionary *s = [NSMutableDictionary dictionaryWithContentsOfFile:[self path:kSet]];
    if (!s) s = [NSMutableDictionary dictionary];
    _autoShipEnabled = [s[@"autoShipEnabled"] boolValue];
    _pollInterval = s[@"pollInterval"] ? [s[@"pollInterval"] integerValue] : 15;
    _globalTemplate = s[@"globalTemplate"] ?: @"（%@）您的卡密为（%@）";
    _dryRun = [s[@"dryRun"] boolValue];

    NSString *lp = [self path:kLog];
    NSString *lt = [NSString stringWithContentsOfFile:lp encoding:NSUTF8StringEncoding error:nil];
    _logs = [NSMutableArray arrayWithArray:[lt componentsSeparatedByString:@"\n"]];
    while (_logs.count > 300) [_logs removeObjectAtIndex:0];
}

#pragma mark - 设置
- (void)saveSettings {
    NSDictionary *s = @{
        @"autoShipEnabled": @(_autoShipEnabled),
        @"pollInterval": @(_pollInterval),
        @"globalTemplate": _globalTemplate ?: @"",
        @"dryRun": @(_dryRun)
    };
    [s writeToFile:[self path:kSet] atomically:YES];
}

#pragma mark - 商品
- (NSArray<XYASProduct *> *)products {
    [_lock lock]; NSArray *r = [_products copy]; [_lock unlock]; return r;
}

- (XYASProduct *)productWithItemId:(NSString *)itemId {
    [_lock lock];
    XYASProduct *found = nil;
    for (XYASProduct *p in _products) {
        if ([p.itemId isEqualToString:itemId]) { found = p; break; }
    }
    [_lock unlock];
    return found;
}

- (XYASProduct *)productWithTitle:(NSString *)title {
    [_lock lock];
    XYASProduct *found = nil;
    for (XYASProduct *p in _products) {
        if ([p.title isEqualToString:title] ||
            (p.title.length && title.length &&
             ([p.title rangeOfString:title].location != NSNotFound ||
              [title rangeOfString:p.title].location != NSNotFound))) {
            found = p; break;
        }
    }
    [_lock unlock];
    return found;
}

- (XYASProduct *)addOrUpdateProductWithItemId:(NSString *)itemId title:(NSString *)title price:(NSString *)price {
    [_lock lock];
    XYASProduct *p = nil;
    for (XYASProduct *x in _products) {
        if ([x.itemId isEqualToString:itemId]) { p = x; break; }
    }
    if (!p) {
        p = [XYASProduct new];
        p.itemId = itemId ?: [NSUUID UUID].UUIDString;
        [_products addObject:p];
    }
    if (title.length) p.title = title;
    if (price.length) p.price = price;
    [self saveProductsLocked];
    [_lock unlock];
    return p;
}

- (void)removeProductWithItemId:(NSString *)itemId {
    [_lock lock];
    [_products removeObject:[self productWithItemId:itemId]];
    [self saveProductsLocked];
    [_lock unlock];
}

- (void)saveProducts {
    [_lock lock]; [self saveProductsLocked]; [_lock unlock];
}

- (void)saveProductsLocked {
    [NSKeyedArchiver archiveRootObject:_products toFile:[self path:kProd]];
}

#pragma mark - 订单
- (NSArray<XYASOrder *> *)orders {
    [_lock lock]; NSArray *r = [_orders copy]; [_lock unlock]; return r;
}

- (XYASOrder *)orderWithId:(NSString *)orderId {
    [_lock lock];
    XYASOrder *found = nil;
    for (XYASOrder *o in _orders) {
        if ([o.orderId isEqualToString:orderId]) { found = o; break; }
    }
    [_lock unlock];
    return found;
}

- (BOOL)hasOrderId:(NSString *)orderId {
    return [self orderWithId:orderId] != nil;
}

- (void)addOrder:(XYASOrder *)order {
    if (!order || !order.orderId.length) return;
    [_lock lock];
    if (![self orderWithId:order.orderId]) {
        [_orders insertObject:order atIndex:0];
        [NSKeyedArchiver archiveRootObject:_orders toFile:[self path:kOrd]];
    }
    [_lock unlock];
}

- (void)updateOrder:(XYASOrder *)order {
    [_lock lock];
    [NSKeyedArchiver archiveRootObject:_orders toFile:[self path:kOrd]];
    [_lock unlock];
}

- (void)clearOrders {
    [_lock lock];
    [_orders removeAllObjects];
    [NSKeyedArchiver archiveRootObject:_orders toFile:[self path:kOrd]];
    [_lock unlock];
}

#pragma mark - 日志
- (NSArray<NSString *> *)logs {
    [_lock lock]; NSArray *r = [_logs copy]; [_lock unlock]; return r;
}

- (void)log:(NSString *)fmt, ... {
    va_list args; va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    NSDateFormatter *df = [NSDateFormatter new];
    df.dateFormat = @"HH:mm:ss";
    NSString *line = [NSString stringWithFormat:@"[%@] %@", [df stringFromDate:[NSDate date]], msg];
    [_lock lock];
    [_logs addObject:line];
    if (_logs.count > 300) [_logs removeObjectAtIndex:0];
    [[_logs componentsJoinedByString:@"\n"] writeToFile:[self path:kLog] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    [_lock unlock];
}

@end
