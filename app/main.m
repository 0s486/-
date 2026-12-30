#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

@interface DPProbeViewController : UIViewController
@property (nonatomic, strong) UITextView *textView;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, copy) NSString *reportText;
@property (nonatomic, copy) NSString *reportSource;
@end

@implementation DPProbeViewController

- (instancetype)init {
    self = [super init];
    if (self) self.title = @"DeltaProbe 诊断";
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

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

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.statusLabel.textColor = UIColor.secondaryLabelColor;
    self.statusLabel.numberOfLines = 0;
    [self.view addSubview:self.statusLabel];

    UILayoutGuide *guide = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.statusLabel.topAnchor constraintEqualToAnchor:guide.topAnchor constant:8],
        [self.statusLabel.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor constant:16],
        [self.statusLabel.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor constant:-16],
        [self.textView.topAnchor constraintEqualToAnchor:self.statusLabel.bottomAnchor constant:8],
        [self.textView.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor constant:12],
        [self.textView.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor constant:-12],
        [self.textView.bottomAnchor constraintEqualToAnchor:guide.bottomAnchor constant:-8],
    ]];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(shareTapped)];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refreshTapped)];
    [self reloadReport];
}

- (NSString *)candidateReportAt:(NSString *)container {
    return [container stringByAppendingPathComponent:@"Documents/DeltaProbe/report.txt"];
}

- (void)reloadReport {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *bestPath = nil;
    NSDate *bestDate = nil;
    NSMutableArray<NSString *> *searched = [NSMutableArray array];
    NSArray<NSString *> *roots = @[@"/var/mobile/Containers/Data/Application", @"/private/var/mobile/Containers/Data/Application"];
    for (NSString *root in roots) {
        NSArray<NSString *> *containers = [fm contentsOfDirectoryAtPath:root error:nil];
        if (containers.count == 0) continue;
        [searched addObject:root];
        for (NSString *name in containers) {
            NSString *candidate = [self candidateReportAt:[root stringByAppendingPathComponent:name]];
            NSDictionary *attrs = [fm attributesOfItemAtPath:candidate error:nil];
            if (attrs == nil) continue;
            NSDate *date = attrs[NSFileModificationDate];
            if (bestDate == nil || [date compare:bestDate] == NSOrderedDescending) {
                bestDate = date;
                bestPath = candidate;
            }
        }
        if (bestPath != nil) break;
    }
    if (bestPath != nil) {
        NSString *text = [NSString stringWithContentsOfFile:bestPath encoding:NSUTF8StringEncoding error:nil];
        if (text.length > 0) {
            self.reportText = text;
            self.reportSource = bestPath;
            NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
            fmt.dateFormat = @"yyyy-MM-dd HH:mm:ss";
            self.statusLabel.text = [NSString stringWithFormat:@"已读取游戏进程探针报告（%@）", [fmt stringFromDate:bestDate]];
            self.textView.text = text;
            return;
        }
    }
    self.reportText = @"";
    self.reportSource = @"";
    self.statusLabel.text = @"还没有报告";
    self.textView.text = @"没有找到报告文件。\n\n必要步骤：\n1. 打开 RootHide 的 Bootstrap App → App List，给三角洲行动打开 tweak 注入开关（RootHide 默认不给第三方 App 注入）。\n2. 完全退出并重新启动三角洲行动，跑 1 分钟以上。\n3. 回到这里点左上角刷新，或重新打开本 App。\n\n若已打开注入开关仍无报告：请确认 Sileo 中 DeltaProbe 已安装，且游戏 Bundle ID 为 com.tencent.tmgp.dfm。";
}

- (void)refreshTapped {
    [self reloadReport];
    UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [g impactOccurred];
}

- (void)shareTapped {
    if (self.reportText.length == 0) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"没有可导出的报告" message:@"先按提示注入并启动游戏，刷新看到报告后再点导出。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    UIActivityViewController *vc = [[UIActivityViewController alloc] initWithActivityItems:@[self.reportText] applicationActivities:nil];
    if (vc.popoverPresentationController != nil) {
        vc.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    }
    [self presentViewController:vc animated:YES completion:nil];
}

@end

@interface DPAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation DPAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:[[DPProbeViewController alloc] init]];
    self.window.rootViewController = nav;
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([DPAppDelegate class]));
    }
}
