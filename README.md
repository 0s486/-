# iPhone 13 Pro Max · iOS 16.3.1 · RootHide（Dopamine 隐藏变体）研究骨架

目标游戏：App Store 原版三角洲手游国服（包体不改动）。

- Bundle ID：`com.tencent.tmgp.dfm`
- 测试版本：`1.201.37119`

## 文件
- `jb_shell_check.sh`：在手机 SSH（root）里跑的越狱痕迹盘点。
- `jb_probe.js`：Frida 注入游戏进程后，从游戏内视角检查可见的库/路径/线程痕迹。
- `Makefile` / `DeltaProbe.plist` / `Tweak.xm`：Theos roothide 最小诊断 tweak；构造器只打日志，无 hook、无读写游戏内存。路径探测使用 `jbroot()` API，并同时检查 rootfs 下本应隐藏的 `/var/jb` 等痕迹。

## 使用步骤
1. 手机端确认 OpenSSH 和 Frida 服务可用（RootHide 重启越狱后安装；越狱根目录是随机路径，命令行工具里用 `jbroot`/`rootfs` 转换）。
2. 把脚本传到手机后在 root SSH 里 `sh /var/mobile/jb_shell_check.sh`，得到全局痕迹清单。
3. 电脑装 Frida：`py -m pip install frida-tools`。用 `frida-ps -Uai` 找游戏 bundle id 和版本。
4. 仅在测试小号/测试机运行：`frida -U -f GAME_BUNDLE_ID -l jb_probe.js`（或先手动启动游戏，再 `frida -U -n <进程名> -l jb_probe.js`）。Frida 注入本身会留下明显特征，这一轮只做诊断，不作为最终方案。
5. 构建 tweak（Bundle 过滤已填 `com.tencent.tmgp.dfm`）：GitHub Actions 已改为安装 `https://github.com/roothide/theos`，并以 `THEOS_PACKAGE_SCHEME=roothide` 构建，产物名 `*_iphoneos-arm64e.deb`。本机构建等价命令：
   `export THEOS=$HOME/theos; make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide`。
6. 安装 `.deb`/注入后重启游戏，通过 Console / `idevicesyslog` 看 `[DeltaProbe]` 日志。若只加载空 tweak 就被踢，说明游戏检测注入的镜像/线程；若不被踢，再进入只读对象结构阶段。

> 版本说明：目标为 `1.201.37119`；游戏更新后需重测检测面和偏移。

## 判定口径
- 空 tweak 不被踢 ≠ 永久安全；后续 hook/读取会增加暴露面。
- 用主号测试有封号风险，先备份账号凭据并只用测试账号。
