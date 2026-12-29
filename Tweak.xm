// 最小侵入测试：只打印越狱/注入痕迹可见性，不做 hook、不读游戏内存、不修改游戏。
// 把下面占位符替换为三角洲手游真实的 bundle id（用 frida-ps -Uai 查）。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <os/log.h>
#import <mach-o/dyld.h>
#import <unistd.h>
#import <dlfcn.h>
#import <string.h>
#include <roothide.h>

#define EXPECTED_BUNDLE_ID @"com.tencent.tmgp.dfm"

static void DP(NSString *s) {
    NSLog(@"[DeltaProbe] %@", s);
    os_log(OS_LOG_DEFAULT, "[DeltaProbe] %{public}@", s);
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

__attribute__((constructor))
static void DeltaProbeCtor(void) {
    @autoreleasepool {
        NSString *bid = NSBundle.mainBundle.bundleIdentifier;
        if (![bid isEqualToString:EXPECTED_BUNDLE_ID]) return; // 防止注入到别的进程
        DP([NSString stringWithFormat:@"loaded pid=%d bundle=%@", getpid(), bid]);
        DP([NSString stringWithFormat:@"executable=%@", NSBundle.mainBundle.executablePath]);

        uint32_t count = _dyld_image_count();
        uint32_t suspicious = 0;
        for (uint32_t i = 0; i < count; i++) {
            const char *name = _dyld_get_image_name(i);
            if (name == NULL) continue;
            NSString *s = [NSString stringWithUTF8String:name];
            if (containsSuspicious(s)) {
                suspicious++;
                DP([NSString stringWithFormat:@"SUSPICIOUS_IMAGE %@ base=%p", s, _dyld_get_image_header(i)]);
            }
        }
        DP([NSString stringWithFormat:@"images=%u suspicious=%u", count, suspicious]);

        // RootHide: jailbreak files live under a randomized jbroot, so map them with jbroot().
        NSArray *jbPaths = @[@"/usr/bin/sileo", @"/usr/lib/ellekit", @"/usr/lib/TweakInject.dylib",
                             @"/usr/lib/libsubstitute.dylib", @"/usr/lib/libhooker.dylib",
                             @"/usr/sbin/sshd", @"/usr/bin/frida-server", @"/usr/bin/bash", @"/bin/bash",
                             @"/usr/lib/libroothide.dylib", @"/.procursus_strapped"];
        for (NSString *p in jbPaths) {
            NSString *real = jbroot(p);
            if (real != nil && access(real.fileSystemRepresentation, F_OK) == 0) {
                DP([NSString stringWithFormat:@"VISIBLE_JB_PATH %@ -> %@", p, real]);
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
            if (access(p.fileSystemRepresentation, F_OK) == 0) DP([NSString stringWithFormat:@"VISIBLE_ROOTFS_PATH %@", p]);
        }
        DP([NSString stringWithFormat:@"jbrand=0x%llx", jbrand()]);

        NSDictionary *env = NSProcessInfo.processInfo.environment;
        for (NSString *k in env) {
            if ([k rangeOfString:@"DYLD|FRIDA|JB|TROLL|SUBSTRATE|THEOS" options:NSRegularExpressionSearch].location != NSNotFound) {
                DP([NSString stringWithFormat:@"ENV %@=%@", k, env[k]]);
            }
        }

        // 仅探测符号是否存在，不调用、不挂钩。
        const char *sigs[] = {"MSHookFunction", "MSHookMessageEx", "FRIDA_AGENT", "frida_gum", NULL};
        for (int i = 0; sigs[i]; i++) {
            if (dlsym(RTLD_DEFAULT, sigs[i]) != NULL) DP([NSString stringWithFormat:@"VISIBLE_SYMBOL %s", sigs[i]]);
        }
        DP(@"probe finished");
    }
}
