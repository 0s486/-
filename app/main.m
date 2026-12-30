#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <mach/mach.h>
#import <spawn.h>
#import <signal.h>
#import <stdint.h>
#import <stdio.h>
#import <stdlib.h>
#import <poll.h>
#import <sys/wait.h>
#import <unistd.h>
#import <errno.h>

extern char **environ;

static const uint64_t DPMarkerValue = UINT64_C(0x4450544553543031); // "DPTEST01"
static volatile uint64_t DPChildMarker = UINT64_C(0x4450544553543031);

static int DPHelperMain(int fd) {
    struct {
        uint64_t address;
        uint64_t expected;
    } payload;
    payload.address = (uint64_t)(uintptr_t)&DPChildMarker;
    payload.expected = DPMarkerValue;
    const uint8_t *bytes = (const uint8_t *)&payload;
    size_t remaining = sizeof(payload);
    while (remaining > 0) {
        ssize_t n = write(fd, bytes, remaining);
        if (n <= 0) return 20;
        bytes += n;
        remaining -= (size_t)n;
    }
    close(fd);
    for (;;) sleep(60);
}

@interface DPTaskPortViewController : UIViewController
@property (nonatomic, strong) UITextView *textView;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, copy) NSString *reportText;
@property (nonatomic, strong) UIButton *runButton;
- (void)updateStatus:(NSString *)text;
@end

@implementation DPTaskPortViewController

- (instancetype)init {
    self = [super init];
    if (self) self.title = @"RootHide Task-Port 自检";
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    UILabel *explanation = [[UILabel alloc] initWithFrame:CGRectZero];
    explanation.translatesAutoresizingMaskIntoConstraints = NO;
    explanation.numberOfLines = 0;
    explanation.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    explanation.textColor = UIColor.secondaryLabelColor;
    explanation.text = @"只测试本应用自己启动的临时 helper 进程：申请 task port，并只读一个已知标记。不会连接、枚举或读取其他 App/游戏进程。";
    [self.view addSubview:explanation];

    self.runButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.runButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.runButton setTitle:@"运行自有 helper 测试" forState:UIControlStateNormal];
    [self.runButton setTitle:@"正在测试…" forState:UIControlStateDisabled];
    [self.runButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [self.runButton setTitleColor:UIColor.whiteColor forState:UIControlStateDisabled];
    self.runButton.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    self.runButton.backgroundColor = UIColor.systemBlueColor;
    self.runButton.layer.cornerRadius = 12;
    self.runButton.clipsToBounds = YES;
    [self.runButton addTarget:self action:@selector(runTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.runButton];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.statusLabel.textColor = UIColor.secondaryLabelColor;
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.text = @"尚未运行";
    [self.view addSubview:self.statusLabel];

    self.textView = [[UITextView alloc] initWithFrame:CGRectZero];
    self.textView.translatesAutoresizingMaskIntoConstraints = NO;
    self.textView.editable = NO;
    self.textView.selectable = YES;
    self.textView.alwaysBounceVertical = YES;
    self.textView.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    self.textView.textContainerInset = UIEdgeInsetsMake(12, 10, 12, 10);
    self.textView.layer.cornerRadius = 10;
    self.textView.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    [self.view addSubview:self.textView];

    UILayoutGuide *guide = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [explanation.topAnchor constraintEqualToAnchor:guide.topAnchor constant:12],
        [explanation.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor constant:16],
        [explanation.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor constant:-16],
        [self.runButton.topAnchor constraintEqualToAnchor:explanation.bottomAnchor constant:12],
        [self.runButton.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor constant:16],
        [self.runButton.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor constant:-16],
        [self.runButton.heightAnchor constraintGreaterThanOrEqualToConstant:52],
        [self.statusLabel.topAnchor constraintEqualToAnchor:self.runButton.bottomAnchor constant:10],
        [self.statusLabel.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor constant:16],
        [self.statusLabel.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor constant:-16],
        [self.textView.topAnchor constraintEqualToAnchor:self.statusLabel.bottomAnchor constant:8],
        [self.textView.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor constant:12],
        [self.textView.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor constant:-12],
        [self.textView.bottomAnchor constraintEqualToAnchor:guide.bottomAnchor constant:-8],
    ]];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(shareTapped)];
}

- (void)setReport:(NSString *)report success:(BOOL)success {
    self.reportText = report ?: @"";
    self.textView.text = self.reportText;
    self.statusLabel.text = success ? @"测试完成：已成功读回自有 helper 的标记。" : @"测试完成：task port 或只读步骤未通过；请看下方错误码。";
    self.statusLabel.textColor = success ? UIColor.systemGreenColor : UIColor.systemOrangeColor;
    self.runButton.enabled = YES;
    [self.runButton setTitle:@"重新运行自有 helper 测试" forState:UIControlStateNormal];

    NSArray<NSString *> *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *dir = [[dirs firstObject] stringByAppendingPathComponent:@"RootHideTaskPortCheck"];
    [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *path = [dir stringByAppendingPathComponent:@"report.txt"];
    NSError *writeError = nil;
    BOOL wrote = [self.reportText writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&writeError];
    self.reportText = [self.reportText stringByAppendingFormat:@"\nreport_write=%@ %@", wrote ? @"ok" : @"failed", path];
    self.textView.text = self.reportText;
}

- (void)updateStatus:(NSString *)text {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.statusLabel.text = text;
        self.statusLabel.textColor = UIColor.secondaryLabelColor;
    });
}

- (void)runTapped {
    self.runButton.enabled = NO;
    [self.runButton setTitle:@"正在测试…" forState:UIControlStateDisabled];
    self.statusLabel.text = @"正在启动自有 helper 并测试 task port…";
    self.textView.text = @"请稍候…";
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableString *report = [NSMutableString string];
        NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
        fmt.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss'Z'";
        fmt.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
        [report appendFormat:@"RootHide Task-Port Self-Test\nUTC=%@\napp_pid=%d\napp_bundle=%@\n", [fmt stringFromDate:NSDate.date], getpid(), NSBundle.mainBundle.bundleIdentifier];
        [report appendString:@"scope=self-owned child process only; no third-party app target\n"];

        int pipes[2] = {-1, -1};
        int spawnStatus = -1;
        pid_t child = -1;
        mach_port_t task = MACH_PORT_NULL;
        BOOL readOK = NO;
        uint64_t actual = 0;
        vm_size_t outSize = 0;
        kern_return_t kr = KERN_FAILURE;

        if (pipe(pipes) != 0) {
            [report appendFormat:@"pipe=failed errno=%d\n", errno];
            dispatch_async(dispatch_get_main_queue(), ^{ [self setReport:report success:NO]; });
            return;
        }

        posix_spawn_file_actions_t actions;
        posix_spawn_file_actions_init(&actions);
        const int childFD = 198;
        posix_spawn_file_actions_adddup2(&actions, pipes[1], childFD);
        posix_spawn_file_actions_addclose(&actions, pipes[0]);
        posix_spawn_file_actions_addclose(&actions, pipes[1]);

        NSString *exe = NSBundle.mainBundle.executablePath;
        char fdString[16] = {0};
        snprintf(fdString, sizeof(fdString), "%d", childFD);
        char *argv[] = {(char *)exe.fileSystemRepresentation, "--deltaprobe-self-helper", fdString, NULL};
        spawnStatus = posix_spawn(&child, exe.fileSystemRepresentation, &actions, NULL, argv, environ);
        posix_spawn_file_actions_destroy(&actions);
        close(pipes[1]);

        if (spawnStatus != 0) {
            close(pipes[0]);
            [report appendFormat:@"posix_spawn=failed errno=%d\n", spawnStatus];
            dispatch_async(dispatch_get_main_queue(), ^{ [self setReport:report success:NO]; });
            return;
        }

        [self updateStatus:@"helper 已启动，等待它回报自有内存标记…"];
        struct {
            uint64_t address;
            uint64_t expected;
        } payload;
        uint8_t *dst = (uint8_t *)&payload;
        size_t need = sizeof(payload);
        BOOL timedOut = NO;
        while (need > 0) {
            struct pollfd pfd = { .fd = pipes[0], .events = POLLIN | POLLHUP, .revents = 0 };
            int pollResult = poll(&pfd, 1, 5000);
            if (pollResult == 0) {
                timedOut = YES;
                break;
            }
            if (pollResult < 0) {
                [report appendFormat:@"helper_pipe_poll=failed errno=%d\n", errno];
                break;
            }
            ssize_t n = read(pipes[0], dst, need);
            if (n <= 0) break;
            dst += n;
            need -= (size_t)n;
        }
        close(pipes[0]);

        if (timedOut && child > 0) {
            kill(child, SIGTERM);
            int status = 0;
            waitpid(child, &status, 0);
            child = -1;
            [report appendString:@"helper_timeout=5 seconds; child produced no IPC payload\n"];
        }

        if (timedOut) [self updateStatus:@"helper 没有在 5 秒内回报；已停止 helper 并生成失败报告。"];
        else if (need > 0) [self updateStatus:@"helper IPC 返回不完整；正在收尾并生成报告。"];
        else [self updateStatus:@"helper 回报完成，正在验证 task port…"];

        [report appendFormat:@"helper_pid=%d\nhelper_payload=%@\n", child, need == 0 ? @"received" : @"missing"];
        if (need == 0) {
            [report appendFormat:@"marker_address=0x%llx expected=0x%llx\n", payload.address, payload.expected];
            [self updateStatus:@"helper 回报完成，正在请求自有 task port…"];
            kr = task_for_pid(mach_task_self(), child, &task);
            [report appendFormat:@"task_for_pid_kr=%d (%s)\n", kr, mach_error_string(kr)];
            if (kr == KERN_SUCCESS && task != MACH_PORT_NULL) {
                [self updateStatus:@"已获得 task port，正在只读校验标记…"];
                dispatch_semaphore_t readFinished = dispatch_semaphore_create(0);
                __block kern_return_t readKR = KERN_FAILURE;
                __block vm_size_t readBytes = 0;
                __block uint64_t readValue = 0;
                dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                    readKR = vm_read_overwrite(task, (vm_address_t)payload.address, (vm_size_t)sizeof(readValue), (vm_address_t)&readValue, &readBytes);
                    mach_port_deallocate(mach_task_self(), task);
                    dispatch_semaphore_signal(readFinished);
                });
                long waitResult = dispatch_semaphore_wait(readFinished, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC));
                if (waitResult != 0) {
                    [report appendString:@"vm_read_overwrite_timeout_seconds=3\n"];
                    [self updateStatus:@"只读调用 3 秒未返回；正在结束自有 helper 并生成超时报告…"];
                    if (child > 0) {
                        kill(child, SIGKILL);
                        int timeoutStatus = 0;
                        waitpid(child, &timeoutStatus, 0);
                        [report appendFormat:@"helper_cleanup_after_read_timeout=terminated status=%d\n", timeoutStatus];
                        child = -1;
                    }
                    kr = KERN_OPERATION_TIMED_OUT;
                    outSize = 0;
                    actual = 0;
                    readOK = NO;
                } else {
                    kr = readKR;
                    outSize = readBytes;
                    actual = readValue;
                    readOK = (kr == KERN_SUCCESS && outSize == sizeof(actual) && actual == payload.expected);
                }
                [report appendFormat:@"vm_read_overwrite_kr=%d (%s) bytes=%zu actual=0x%llx matches=%@\n", kr, mach_error_string(kr), (size_t)outSize, actual, readOK ? @"yes" : @"no"];
            }
        }

        if (child > 0) {
            kill(child, SIGTERM);
            int status = 0;
            waitpid(child, &status, 0);
            [report appendFormat:@"helper_cleanup=terminated status=%d\n", status];
        }
        BOOL success = (need == 0 && readOK);
        [report appendFormat:@"RESULT=%@\n", success ? @"PASS" : @"FAIL"];
        dispatch_async(dispatch_get_main_queue(), ^{ [self setReport:report success:success]; });
    });
}

- (void)shareTapped {
    if (self.reportText.length == 0) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"暂无测试报告" message:@"先点击“运行自有 helper 测试”。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    UIActivityViewController *vc = [[UIActivityViewController alloc] initWithActivityItems:@[self.reportText] applicationActivities:nil];
    if (vc.popoverPresentationController != nil) vc.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:vc animated:YES completion:nil];
}

@end

@interface DPAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation DPAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:[[DPTaskPortViewController alloc] init]];
    self.window.rootViewController = nav;
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        if (argc >= 3 && strcmp(argv[1], "--deltaprobe-self-helper") == 0) {
            int fd = atoi(argv[2]);
            return DPHelperMain(fd);
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([DPAppDelegate class]));
    }
}
