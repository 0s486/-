// 最小侵入诊断探针：只检查本进程可见的越狱/注入痕迹，把报告写到本 App 沙盒的
// Documents/DeltaProbe/report.txt，由配套的 DeltaProbe 诊断 App 读取并导出。
// 无 hook、不读游戏内存、不改游戏代码。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <os/log.h>
#import <mach-o/dyld.h>
#import <unistd.h>
#import <dlfcn.h>
#include <roothide.h>

#define EXPECTED_BUNDLE_ID @"com.tencent.tmgp.dfm"

static void DP(NSMutableArray<NSString *> *lines, NSString *s) {
    if (s == nil) return;
    NSLog(@"[DeltaProbe] %@", s);
    os_log(OS_LOG_DEFAULT, "[DeltaProbe] %{public}@", s);
    [lines addObject:s];
}

static BOOL containsSuspicious(NSString *s) {
    NSString *l = s.lowercaseString;
    NSArray *needles = @[@"var/jb", @"ellekit", @"substitute", @"substrate", @"tweakinject",
                         @"frida", @"gum-js", @"linjector", @"libhooker", @"trollstore",
                         @"trollfools", @"cycript", @"objection", @"sslkill", @"flex",
                         @"roothide", @"deltaprobe", @".jbroot"];
    for (NSString *n in needles) if ([l containsString:n]) return YES;
    return NO;
}

static void writeReport(NSArray<NSString *> *lines) {
    @try {
        NSArray<NSString *> *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        if (docs.count == 0) return;
        NSString *dir = [docs.firstObject stringByAppendingPathComponent:@"DeltaProbe"];
        NSFileManager *fm = NSFileManager.defaultManager;
        if (![fm fileExistsAtPath:dir]) {
            [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        }
        NSString *path = [dir stringByAppendingPathComponent:@"report.txt"];
        NSISO8601DateFormatter *iso = [[NSISO8601DateFormatter alloc] init];
        NSString *header = [NSString stringWithFormat:@"DeltaProbe report\nGenerated(UTC)=%@\n", [iso stringFromDate:NSDate.date]];
        NSString *text = [header stringByAppendingString:[lines componentsJoinedByString:@"\n"]];
        text = [text stringByAppendingString:@"\n"];
        NSError *err = nil;
        BOOL ok = [text writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&err];
        NSLog(@"[DeltaProbe] report_write path=%@ ok=%d err=%@", path, ok, err);
    } @catch (NSException *e) {
        NSLog(@"[DeltaProbe] report_write_exception %@", e);
    }
}

__attribute__((constructor))
static void DeltaProbeCtor(void) {
    @autoreleasepool {
        NSString *bid = NSBundle.mainBundle.bundleIdentifier;
        if (![bid isEqualToString:EXPECTED_BUNDLE_ID]) return; // 只诊断目标游戏进程
        NSMutableArray<NSString *> *lines = [NSMutableArray array];
        DP(lines, [NSString stringWithFormat:@"loaded pid=%d bundle=%@", getpid(), bid]);
        DP(lines, [NSString stringWithFormat:@"executable=%@", NSBundle.mainBundle.executablePath]);
        UIDevice *dev = UIDevice.currentDevice;
        DP(lines, [NSString stringWithFormat:@"device=%@ model=%@ system=%@ %@", dev.name, dev.model, dev.systemName, dev.systemVersion]);
        DP(lines, [NSString stringWithFormat:@"jbrand=0x%llx", jbrand()]);

        uint32_t count = _dyld_image_count();
        uint32_t suspicious = 0;
        for (uint32_t i = 0; i < count; i++) {
            const char *name = _dyld_get_image_name(i);
            if (name == NULL) continue;
            NSString *s = [NSString stringWithUTF8String:name];
            if (containsSuspicious(s)) {
                suspicious++;
                DP(lines, [NSString stringWithFormat:@"SUSPICIOUS_IMAGE %@ base=%p", s, _dyld_get_image_header(i)]);
            }
        }
        DP(lines, [NSString stringWithFormat:@"images=%u suspicious=%u", count, suspicious]);

        // RootHide: jailbreak files live under a randomized jbroot, so map them with jbroot().
        NSArray *jbPaths = @[@"/usr/bin/sileo", @"/usr/lib/ellekit", @"/usr/lib/TweakInject.dylib",
                             @"/usr/lib/libsubstitute.dylib", @"/usr/lib/libhooker.dylib",
                             @"/usr/sbin/sshd", @"/usr/bin/frida-server", @"/usr/bin/bash", @"/bin/bash",
                             @"/usr/lib/libroothide.dylib", @"/.procursus_strapped"];
        for (NSString *p in jbPaths) {
            NSString *real = jbroot(p);
            if (real != nil && access(real.fileSystemRepresentation, F_OK) == 0) {
                DP(lines, [NSString stringWithFormat:@"VISIBLE_JB_PATH %@ -> %@", p, real]);
            }
        }
        // Rootfs-visible paths (should be hidden/absent on a clean RootHide device).
        NSArray *rootfsPaths = @[@"/var/jb", @"/var/jb/.procursus_strapped", @"/var/jb/usr/bin/sileo",
                                 @"/var/jb/usr/lib/ellekit", @"/var/jb/usr/lib/TweakInject.dylib",
                                 @"/var/jb/usr/lib/libsubstitute.dylib", @"/var/jb/usr/lib/libhooker.dylib",
                                 @"/var/jb/usr/sbin/sshd", @"/var/jb/usr/bin/frida-server",
                                 @"/var/jb/usr/bin/bash", @"/bin/bash", @"/usr/sbin/sshd",
                                 @"/usr/lib/libsubstrate.dylib", @"/usr/lib/TweakInject.dylib",
                                 @"/Applications/TrollStore.app",
                                 @"/var/mobile/Library/Preferences/com.opa334.trollstore.plist"];
        for (NSString *p in rootfsPaths) {
            if (access(p.fileSystemRepresentation, F_OK) == 0) {
                DP(lines, [NSString stringWithFormat:@"VISIBLE_ROOTFS_PATH %@", p]);
            }
        }

        NSDictionary *env = NSProcessInfo.processInfo.environment;
        for (NSString *k in env) {
            if ([k rangeOfString:@"DYLD|FRIDA|JB|TROLL|SUBSTRATE|THEOS|ROOTHIDE" options:NSRegularExpressionSearch].location != NSNotFound) {
                DP(lines, [NSString stringWithFormat:@"ENV %@=%@", k, env[k]]);
            }
        }

        // 仅探测符号是否存在，不调用、不挂钩。
        const char *sigs[] = {"MSHookFunction", "MSHookMessageEx", "FRIDA_AGENT", "frida_gum", "jbroot", "jbrand", NULL};
        for (int i = 0; sigs[i]; i++) {
            if (dlsym(RTLD_DEFAULT, sigs[i]) != NULL) {
                DP(lines, [NSString stringWithFormat:@"VISIBLE_SYMBOL %s", sigs[i]]);
            }
        }
        DP(lines, @"probe finished");
        writeReport(lines);
    }
}
