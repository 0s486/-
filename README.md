# RootHide Task-Port 自检（仅测试自有进程）

这是一个独立 RootHide App，不给游戏注入 dylib，不枚举或读取其它 App，也不包含游戏数据/偏移。

## 一键安装

安装 `com.deltaprobe.research.app_0.2.2_iphoneos-arm64e.deb`（通过 GitHub Actions Artifact 下载后，在 iPhone 的 Sileo 里打开安装）。安装完成后桌面出现 **RootHide Task-Port 自检**。

打开 App，点 **运行自有 helper 测试**。它会：

1. 启动同一个 App 包里的 helper 子进程；
2. helper 通过本地 pipe 回报自己的 PID、一个进程内标记地址和预期值；
3. 主 App 只对这个自己启动的 helper 调 `task_for_pid`；
4. 若取得 task port，只读回 helper 自己的标记并比较；
5. 结束 helper，把结果写到 App 的 Documents，并在屏幕显示；
6. 点右上角系统分享按钮导出测试报告。

测试对象仅为 RootHide 自己启动的 helper，**不连接、不枚举、不读取三角洲或任何第三方进程**。不会产生物资/游戏透视数据。

## 结果怎么看

- `RESULT=PASS`：RootHide 环境允许本 App 读取自己创建的子进程；只证明自有 task-port 权限链可用。
- `task_for_pid_kr` 非零：取得 task port 被系统/RootHide 拒绝；报告会保留 Mach 错误码。
- `helper_payload=missing`：helper 启动或 IPC 传值失败，先排本 App 构建/运行，不代表 task-port 结论。
- `mach_vm_read_overwrite_kr` 非零或 `matches=no`：task port 或只读标记验证失败。

## 构建

GitHub Actions 使用 `roothide/theos` 和 `THEOS_PACKAGE_SCHEME=roothide`，产物为 `com.deltaprobe.research.app_0.2.1_iphoneos-arm64e.deb`。日志通过手机 App 的分享按钮导出，无须开电脑 SSH，也不用抓全量 syslog。

## 已构建包

- 文件：`dist-selftest/com.deltaprobe.research.app_0.2.0_iphoneos-arm64e.deb`
- SHA-256：`15E4390D8D54BB7ABC02448797CCDB313B498D302E0BDAB78E5C9BA4C892F345`
- 安装 deb 后打开桌面 App，点按钮即可；报告可从右上角直接分享导出。

### 卡住时更新

- `0.2.2` 在 helper IPC 等待处加了 5 秒超时；`0.2.3` 进一步把 task-port 只读调用放进独立 worker，并设 3 秒 watchdog。如果界面停在“已获得 task port，正在只读取校验标记”，请装 `dist-selftest-023/com.deltaprobe.research.app_0.2.3_iphoneos-arm64e.deb` 覆盖升级。
- 点击后状态会依次提示“启动 helper / 等 helper 回报 / 请求自有 task port / 只读标记”。helper 不回报时 5 秒后会清理并显示错误报告，不会无限卡住。
