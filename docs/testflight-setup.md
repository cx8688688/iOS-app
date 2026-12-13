# TestFlight 真机自用与 Xcode Cloud 配置指南

日期：2026-12-13。本指南用于在苹果个人开发者账号（¥688/年）激活后，将「训练随手记」无线部署到你自己的 **iPhone + Apple Watch** 长期自用与持续迭代。

## 已预置的工程配置
- **专属 Bundle ID**：
  - iPhone 主 App：`com.chenghao.trainlog`
  - Apple Watch 伴随端：`com.chenghao.trainlog.watchkitapp`
- **App 图标**：iOS 与 watchOS 均已配置 `1024×1024` 无透明通道 RGB 图标（暖黄渐变 + 极简哑铃）。
- **免出口加密弹窗**：`ITSAppUsesNonExemptEncryption: false` 已写入双端 `Info.plist`。
- **HealthKit 能力**：已配置 `TrainLog.entitlements` 与 `TrainLogWatch.entitlements`。
- **Xcode Cloud 自动脚本**：`ios/ci_scripts/ci_post_clone.sh`（自动安装并执行 `xcodegen generate`）。

## 激活后的 4 步上线流程

### 第 1 步：在 Apple Developer 后台注册两个 App ID
打开 https://developer.apple.com/account/resources/identifiers/list ：
1. 新建 App ID 1：Bundle ID 填 `com.chenghao.trainlog`，勾选 **HealthKit**；
2. 新建 App ID 2：Bundle ID 填 `com.chenghao.trainlog.watchkitapp`，勾选 **HealthKit**。

### 第 2 步：在 App Store Connect 新建 App 记录
打开 https://appstoreconnect.apple.com → **我的 App** → 点 **`+` 新建 App**：
- 平台：勾选 **iOS**
- 名称：优先填 **`Vigor`**（如果 App Store 提示全球重名，可依次试 `Kinet`、`Forme`，或填 `Vigor Fitness`——手机与手表桌面图标下方仍会干净显示 **`Vigor`**）
- 主要语言：简体中文
- 套装 ID（Bundle ID）：选择刚建的 `com.chenghao.trainlog`
- SKU：填 `trainlog-ios-01`

### 第 3 步：生成并提交一次 `TrainLog.xcodeproj`（供 Xcode Cloud 识别）并绑定 Xcode Cloud
- Xcode Cloud 需要在仓库里看到 `.xcodeproj` 入口文件才能在网页端自动识别工程；
- 下次打开云 Mac（只需 10 分钟）执行 `xcodegen generate` 并把生成的 `ios/TrainLog.xcodeproj` 推入仓库，或者在 Xcode 里直接点 `Product → Xcode Cloud → Create Workflow` 绑定你的 GitHub 仓库 `native/ios-app` 分支：
  - Action 选 **Archive - iOS**
  - Post-Action 选 **TestFlight Internal Testing（内部测试）**

### 第 4 步：在真机安装 TestFlight 无线更新
1. 在 App Store Connect → **TestFlight → 内部测试**，把自己 iPhone 主力 Apple ID 加为测试员（接受邀请邮件）；
2. 在 iPhone 下载官方 **TestFlight** App，点击安装 **训练随手记**，配对的 Apple Watch 会自动同步安装手表端；
3. 以后每次 Windows 改完代码推送到 `native/ios-app`，Xcode Cloud 自动打包，约 5 分钟后真机 TestFlight 直接弹出“有新版本”，点一下即可无线更新！
