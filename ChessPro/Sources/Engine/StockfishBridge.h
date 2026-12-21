#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

@interface StockfishBridge : NSObject
+ (instancetype)shared;
- (void)start;
- (BOOL)ready;
- (void)setOption:(NSString *)name value:(NSString *)value;
- (void)analyzeFEN:(NSString *)fen
            multipv:(int)multipv
              depth:(int)depth
            handler:(void (^)(NSArray<NSDictionary *> *candidates, NSString *bestMove))handler;
- (void)stopSearch;
@end

NS_ASSUME_NONNULL_END
