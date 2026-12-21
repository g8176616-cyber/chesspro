#import "StockfishBridge.h"
#include <thread>
#include <unistd.h>
#include <fcntl.h>
#include <sstream>
#include <string>
#include <vector>

extern int stockfish_main(int argc, char **argv);

@interface StockfishBridge () {
    int _toEngine;
    int _fromEngine;
    BOOL _started;
    dispatch_queue_t _q;
    dispatch_source_t _src;
    NSMutableData *_buf;
    NSMutableDictionary<NSNumber *, NSMutableDictionary *> *_pv;
    void (^_handler)(NSArray *, NSString *);
}
@end

@implementation StockfishBridge

+ (instancetype)shared {
    static StockfishBridge *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [StockfishBridge new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _toEngine = _fromEngine = -1;
        _q = dispatch_queue_create("chesspro.engine", DISPATCH_QUEUE_SERIAL);
        _buf = [NSMutableData data];
        _pv = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)start {
    if (_started) return;
    _started = YES;
    int ip[2], op[2];
    if (pipe(ip) || pipe(op)) { _started = NO; return; }
    _toEngine = ip[1];
    _fromEngine = op[0];

    int inRead = ip[0];
    int outWrite = op[1];
    std::thread t([inRead, outWrite]() {
        dup2(inRead, STDIN_FILENO);
        dup2(outWrite, STDOUT_FILENO);
        char *argv[] = { (char *)"stockfish", NULL };
        stockfish_main(1, argv);
    });
    t.detach();
    close(ip[0]);
    close(op[1]);

    _src = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, _fromEngine, 0, _q);
    __weak typeof(self) ws = self;
    dispatch_source_set_event_handler(_src, ^{ [ws drain]; });
    dispatch_resume(_src);
    [self send:@"uci"];
}

- (BOOL)ready { return _started; }

- (void)send:(NSString *)cmd {
    if (_toEngine < 0) return;
    NSData *d = [[cmd stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
    const uint8_t *p = (const uint8_t *)d.bytes;
    size_t left = d.length;
    while (left) {
        ssize_t w = write(_toEngine, p, left);
        if (w <= 0) break;
        p += w;
        left -= w;
    }
}

- (void)setOption:(NSString *)name value:(NSString *)value {
    [self send:[NSString stringWithFormat:@"setoption name %@ value %@", name, value]];
}

- (void)drain {
    uint8_t tmp[65536];
    ssize_t n = read(_fromEngine, tmp, sizeof(tmp));
    if (n <= 0) return;
    [_buf appendBytes:tmp length:n];
    while (1) {
        uint8_t *base = (uint8_t *)_buf.mutableBytes;
        void *nl = memchr(base, '\n', _buf.length);
        if (!nl) break;
        NSUInteger len = (uint8_t *)nl - base;
        NSString *line = [[NSString alloc] initWithBytes:base length:len encoding:NSUTF8StringEncoding];
        [_buf replaceBytesInRange:NSMakeRange(0, len + 1) withBytes:NULL length:0];
        if (line.length) [self handle:line];
    }
}

- (void)handle:(NSString *)line {
    if ([line isEqualToString:@"uciok"]) { [self send:@"isready"]; return; }
    if ([line hasPrefix:@"bestmove"]) {
        NSArray *t = [line componentsSeparatedByString:@" "];
        NSString *best = t.count > 1 ? t[1] : @"";
        NSMutableArray *out = [NSMutableArray array];
        NSArray *keys = [_pv.allKeys sortedArrayUsingSelector:@selector(compare:)];
        for (NSNumber *k in keys) {
            NSMutableDictionary *d = [_pv[k] mutableCopy];
            NSArray *pv = d[@"pv"];
            d[@"move"] = pv.count ? pv[0] : @"";
            [out addObject:d];
        }
        void (^h)(NSArray *, NSString *) = _handler;
        _handler = nil;
        [_pv removeAllObjects];
        if (h) dispatch_async(dispatch_get_main_queue(), ^{ h(out, best); });
        return;
    }
    if (![line hasPrefix:@"info"] || [line rangeOfString:@" pv "].location == NSNotFound) return;

    NSArray *t = [line componentsSeparatedByString:@" "];
    int depth = 0, multipv = 1;
    NSNumber *cp = nil, *mate = nil;
    NSMutableArray *pv = [NSMutableArray array];
    BOOL inPV = NO;
    for (NSUInteger i = 0; i < t.count; i++) {
        NSString *tok = t[i];
        if ([tok isEqualToString:@"depth"] && i + 1 < t.count) depth = [t[++i] intValue];
        else if ([tok isEqualToString:@"multipv"] && i + 1 < t.count) multipv = [t[++i] intValue];
        else if ([tok isEqualToString:@"score"] && i + 2 < t.count) {
            NSString *type = t[i + 1];
            int v = [t[i + 2] intValue];
            if ([type isEqualToString:@"cp"]) cp = @(v);
            else if ([type isEqualToString:@"mate"]) mate = @(v);
        } else if ([tok isEqualToString:@"pv"]) inPV = YES;
        else if (inPV) [pv addObject:tok];
    }
    if (!pv.count) return;
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    d[@"depth"] = @(depth);
    d[@"pv"] = pv;
    if (cp) d[@"cp"] = cp;
    if (mate) d[@"mate"] = mate;
    _pv[@(multipv)] = d;
}

- (void)analyzeFEN:(NSString *)fen
            multipv:(int)multipv
              depth:(int)depth
            handler:(void (^)(NSArray *, NSString *))handler {
    [self start];
    [self send:@"stop"];
    [_pv removeAllObjects];
    _handler = [handler copy];
    [self setOption:@"MultiPV" value:[NSString stringWithFormat:@"%d", multipv]];
    [self send:[NSString stringWithFormat:@"position fen %@", fen]];
    [self send:[NSString stringWithFormat:@"go depth %d", depth]];
}

- (void)stopSearch { [self send:@"stop"]; }

@end
