# LoneEcho iOS

LoneEcho 的 iOS 移植：SwiftUI 界面 + 复用 `sodam-core`（Rust），支持 CarPlay 音频模板。

## 架构

```
┌───────────────────────────────────────────────┐
│ iOS App (SwiftUI, iOS 16+)                    │
│  Views/          推荐 / 音乐库 / 搜索 / 设置   │
│  Services/       SessionService (Keychain)     │
│                  PlayerService + AudioEngine   │
│  CarPlay/        CPListTemplate + Now Playing  │
├───────────────────────────────────────────────┤
│ UniFFI 生成层    loneecho.swift (Swift)        │
│                  loneechoFFI.modulemap (C)     │
├───────────────────────────────────────────────┤
│ loneecho-ffi (Rust, staticlib)                 │
│  LoneEchoSession → sodam_core::Session         │
│  LoneEchoQueue   → sodam_core::Queue           │
├───────────────────────────────────────────────┤
│ sodam-core (Rust, 原样复用)                    │
│  libresoda: 搜索 / 歌单 / 取流 / 解密           │
└───────────────────────────────────────────────┘
```

与桌面版的差异：

| 模块 | 桌面版 | iOS 版 |
| --- | --- | --- |
| UI | GPUI | SwiftUI（全新） |
| 音频输出 | rodio 播放线程 | AVAudioEngine + AVAudioSession |
| 系统集成 | 托盘 / 菜单 | Now Playing / 锁屏 / CarPlay |
| 配置存储 | `~/.config/sodam/config.json` | Keychain + UserDefaults |

`sodam-core` 的登录、队列、搜索、取流、缓存逻辑全部复用；仅播放输出层和 UI 重写。

## 功能

- 推荐流（播放全部 / 换一批 / 加载更多）、探索电台与歌单卡、听歌模式
- 搜索（歌曲 / 音乐人 / 专辑 / 歌单）、我喜欢的音乐、我的歌单
- 艺人页（热门歌曲分页 + 专辑）、专辑页
- 播放器：播放 / 暂停 / 上一首 / 下一首 / 拖动进度 / 音量 / 三种播放模式
- 歌词页：逐行滚动、当前行高亮（保留逐字时间轴数据）
- 红心收藏 / 取消收藏、音质档位切换（立即生效）
- 歌单管理：新建歌单、添加到歌单、移除歌曲、删除歌单
- 后台播放、锁屏与控制中心控制、Now Playing 元数据
- 听歌时长上报（`played_media`），推荐/电台请求带上播放历史
- CarPlay：正在播放、播放队列、我喜欢的音乐、我的歌单、随机 / 循环
- 队列下两首后台预取，减少切歌等待

## 前置条件

- macOS + Xcode 15+
- Rust 工具链（`rustup`）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)：`brew install xcodegen`
- Apple Developer 账号（CarPlay 需要单独申请 entitlement）

> 工程通过 `SWIFT_OBJC_BRIDGING_HEADER` 引入 `Generated/loneechoFFI.h`。
> UniFFI 的 Swift 绑定同时支持 module map 与桥接头两种方式；桥接头在 XcodeGen 工程里更稳。

## 构建步骤

1. **编译 Rust 静态库并生成 Swift 绑定**

   ```bash
   cd ios
   ./build-ios.sh release        # 真机
   # 或 ./build-ios.sh simulator  # 模拟器（Apple Silicon）
   ```

   产物：
   - `loneecho-ffi/target/aarch64-apple-ios/release/libloneecho_ffi.a`
   - `LoneEcho/LoneEcho/Generated/loneecho.swift`
   - `LoneEcho/LoneEcho/Generated/loneechoFFI.h` + `.modulemap`

2. **生成 Xcode 工程**

   ```bash
   cd ios/LoneEcho
   xcodegen generate
   open LoneEcho.xcodeproj
   ```

3. **签名与运行**
   - 选择你的开发团队
   - 插入设备运行（CarPlay 只在真机 + 车机上验证）
   - 首次启动进入「设置 → 登录」填写：
     - 汽水音乐 Cookie
     - 签名服务 URL / Token（VIP 整曲解密必需）
     - 设备指纹（与签名器配置一致）

## 无 Mac 构建（GitHub Actions）

没有 macOS 时，仓库内置的 `.github/workflows/ios.yml` 用两个 job 完成构建：

- **`device`（`macos-15-intel`）**：安装 Rust `aarch64-apple-ios`，`ios/build-ios.sh release`，`xcodegen generate`，构建 Release 未签名 `.app` 并上传 `LoneEcho-device-unsigned`
- **`simulator`（`macos-15`，Apple Silicon）**：`ios/build-ios.sh simulator`，构建 Debug 模拟器 `.app`，启动模拟器安装并冷启动 App，存活检查通过后截图并上传 `ios-simulator-screenshot`

说明：

- 真机目标 `aarch64-apple-ios` 可在 Intel Mac 上交叉编译，所以主构建放在容量更稳定的 Intel runner
- 模拟器需要宿主机同架构的 Rust 目标（Rust 已移除 `x86_64-apple-ios-sim`），只能在 Apple Silicon runner 上构建；该 job 设为 `continue-on-error`，macOS arm64 容量不足时不阻塞真机产物
- 模拟器 job 仅在 `arm64` 宿主机上执行；`ios/build-ios.sh simulator` 在 Intel Mac 上会明确报错提示
- 产物是**未签名** `.app`，不能直接装到 iPhone；真机安装仍需签名（免费 Apple ID 需在 Mac 上的 Xcode 操作，CI 签名需加入 Apple Developer Program 并把证书放进 Secrets）
- 公开仓库的 macOS runner 免费；私有仓库按 10 倍分钟数计费
- Rust 依赖通过 `Cargo.toml` + `Cargo.lock` 缓存，二次构建会快很多

## CarPlay

- `Info.plist` 已声明 `CPTemplateApplicationSceneSessionRoleApplication` 场景
- `CarPlaySceneDelegate` 提供：正在播放、播放队列列表、上一首/下一首、随机/循环按钮
- entitlement：`com.apple.developer.carplay-audio`（见 `LoneEcho.entitlements`）
- **上架/真车测试前需要向 Apple 申请 CarPlay Audio entitlement**（开发者后台 → Certificates, Identifiers & Profiles → 申请 CarPlay 能力，审批通常数周）
- 未获得 entitlement 时仍可用模拟器/数据线调试 CarPlay 界面（Xcode 的 CarPlay Simulator）

## 当前限制

- 歌单写操作（创建歌单 / 加歌 / 取消收藏歌单）已支持；批量管理与排序未做
- 播放前需完整下载并解密整曲（与桌面版同一策略），首次播放有等待；已对下两首做后台预取
- App 进入后台后不保证下载任务完成（未接入 background URLSession）
- CarPlay 未做搜索与「艺人/专辑」浏览（仅正在播放、队列、喜欢、歌单）

## 目录

```
ios/
├── build-ios.sh                  # Rust 构建 + 绑定生成
├── loneecho-ffi/                 # Rust FFI crate（独立 workspace）
│   ├── Cargo.toml
│   └── src/lib.rs                # UniFFI 导出
└── LoneEcho/
    ├── project.yml               # XcodeGen 工程定义
    └── LoneEcho/
        ├── LoneEchoApp.swift
        ├── Info.plist
        ├── LoneEcho.entitlements
        ├── CarPlay/CarPlayScene.swift
        ├── Generated/            # uniffi-bindgen 产物（loneecho.swift 等）
        ├── Models/Extensions.swift
        ├── Services/             # Session / Player / AudioEngine / Keychain
        └── Views/                # 推荐 / 音乐库 / 搜索 / 设置 / 播放器 / 歌词 / 艺人专辑
```
