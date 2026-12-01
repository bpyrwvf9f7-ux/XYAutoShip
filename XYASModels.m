//
//  XYASModels.m
//  XYAutoShip
//
#import "XYASModels.h"

static NSString *XYASNow(void) {
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = @"yyyy-MM-dd HH:mm:ss";
    return [f stringFromDate:[NSDate date]];
}

@implementation XYASProduct

- (instancetype)init {
    if (self = [super init]) {
        _enabled = YES;
        _useGlobalTemplate = YES;
        _cards = [NSMutableArray array];
        _usedCards = [NSMutableArray array];
        _createdAt = XYASNow();
    }
    return self;
}

- (void)encodeWithCoder:(NSCoder *)c {
    [c encodeObject:self.itemId forKey:@"itemId"];
    [c encodeObject:self.title forKey:@"title"];
    [c encodeObject:self.price forKey:@"price"];
    [c encodeBool:self.enabled forKey:@"enabled"];
    [c encodeObject:self.messageTemplate forKey:@"messageTemplate"];
    [c encodeBool:self.useGlobalTemplate forKey:@"useGlobalTemplate"];
    [c encodeObject:self.cards forKey:@"cards"];
    [c encodeObject:self.usedCards forKey:@"usedCards"];
    [c encodeObject:self.createdAt forKey:@"createdAt"];
}

- (instancetype)initWithCoder:(NSCoder *)c {
    if (self = [super init]) {
        _itemId = [c decodeObjectForKey:@"itemId"];
        _title = [c decodeObjectForKey:@"title"];
        _price = [c decodeObjectForKey:@"price"];
        _enabled = [c decodeBoolForKey:@"enabled"];
        _messageTemplate = [c decodeObjectForKey:@"messageTemplate"];
        _useGlobalTemplate = [c decodeBoolForKey:@"useGlobalTemplate"];
        _cards = [[c decodeObjectForKey:@"cards"] mutableCopy] ?: [NSMutableArray array];
        _usedCards = [[c decodeObjectForKey:@"usedCards"] mutableCopy] ?: [NSMutableArray array];
        _createdAt = [c decodeObjectForKey:@"createdAt"] ?: XYASNow();
    }
    return self;
}

- (BOOL)hasCard { return self.cards.count > 0; }

- (NSString *)takeCard {
    if (!self.cards.count) return nil;
    NSString *card = [self.cards.firstObject copy];
    [self.cards removeObjectAtIndex:0];
    [self.usedCards addObject:@{@"card":card, @"at":XYASNow()}];
    return card;
}

- (void)returnLastCard:(NSString *)card {
    if (!card) return;
    for (NSDictionary *d in [self.usedCards reverseObjectEnumerator]) {
        if ([d[@"card"] isEqualToString:card]) {
            [self.usedCards removeObject:d];
            break;
        }
    }
    [self.cards insertObject:card atIndex:0];
}

@end

@implementation XYASOrder

- (void)encodeWithCoder:(NSCoder *)c {
    [c encodeObject:self.orderId forKey:@"orderId"];
    [c encodeObject:self.buyerNick forKey:@"buyerNick"];
    [c encodeObject:self.productTitle forKey:@"productTitle"];
    [c encodeObject:self.itemId forKey:@"itemId"];
    [c encodeObject:self.cardCode forKey:@"cardCode"];
    [c encodeObject:self.message forKey:@"message"];
    [c encodeInteger:self.status forKey:@"status"];
    [c encodeObject:self.error forKey:@"error"];
    [c encodeObject:self.createdAt forKey:@"createdAt"];
    [c encodeObject:self.shippedAt forKey:@"shippedAt"];
}

- (instancetype)initWithCoder:(NSCoder *)c {
    if (self = [super init]) {
        _orderId = [c decodeObjectForKey:@"orderId"];
        _buyerNick = [c decodeObjectForKey:@"buyerNick"];
        _productTitle = [c decodeObjectForKey:@"productTitle"];
        _itemId = [c decodeObjectForKey:@"itemId"];
        _cardCode = [c decodeObjectForKey:@"cardCode"];
        _message = [c decodeObjectForKey:@"message"];
        _status = [c decodeIntegerForKey:@"status"];
        _error = [c decodeObjectForKey:@"error"];
        _createdAt = [c decodeObjectForKey:@"createdAt"];
        _shippedAt = [c decodeObjectForKey:@"shippedAt"];
    }
    return self;
}

@end

@implementation XYASDetectedOrder
@end
