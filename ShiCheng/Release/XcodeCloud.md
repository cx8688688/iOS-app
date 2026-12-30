# 拾城接入 Xcode Cloud 指南

本文说明如何在 App Store Connect 中为 **拾城（`com.chenghao.shicheng`）** 开启 Xcode Cloud，并在同一仓库托管三个 App（Vigor / Poise / 拾城）时合理分配每月 25 小时免费计算额度。

## 工程已就绪的前置项

- 共享 Scheme：`ShiCheng/ShiCheng.xcodeproj/xcshareddata/xcschemes/ShiCheng.xcscheme`（`ArchiveAction` 为 `Release`）。
- 自动签名兼容：`ShiCheng` target 默认 `CODE_SIGN_STYLE = Automatic`，无需在 Xcode Cloud 中手动上传 P12 或描述文件。
- 无需安装 XcodeGen：仓库已直接包含生成的 `ShiCheng.xcodeproj`。
- 免出口合规弹窗：`ShiCheng/App/Info.plist` 已写入 `ITSAppUsesNonExemptEncryption = false`，上传后无需每次手动点合规确认。
- 自动质量门禁：`ShiCheng/ci_scripts/ci_post_clone.sh` 与 `ci_post_xcodebuild.sh` 已配置 LF 换行与 `+x` 可执行权限，归档后自动校验架构、隐私清单与指南数据。

## 三个 App 共用 25 小时/月免费额度的推荐分工

- **GitHub Actions**：负责日常双模拟器 UI 回归与无签名校验（不消耗 Apple 的 25 小时额度）。
- **Xcode Cloud**：专职负责 **Archive → TestFlight 内部测试分发**（纯归档约 3–5 分钟/次，三个 App 每月可覆盖数十次内测发版）。

## 在 App Store Connect 中接入拾城（逐屏步骤）

1. 打开 [App Store Connect](https://appstoreconnect.apple.com/apps) → 进入 **拾城** → 顶部切换到 **Xcode Cloud** 标签。
2. 点击 **开始使用（Get Started）**，关联 GitHub 仓库 `cx8688688/iOS-app`（三个 App 只需在首次接入时向 GitHub 授权一次 Xcode Cloud App，后两个 App 直接复用该仓库连接）。
3. **选择工程与 Scheme**：
   - Xcode Project：`ShiCheng/ShiCheng.xcodeproj`
   - Scheme：`ShiCheng`
4. **配置 Start Conditions（触发条件，防止与其他两个 App 互相触发）**：
   - **Branch Changes** → Branch 选 **Custom Branches** → 填 `codex/shicheng-ios`；
   - **Files and Folders** → 只勾选 **Custom Conditions** → 仅监听 `ShiCheng/` 目录；
   - *省额度建议*：如果希望完全由你掌控发版时机、不让每次小提交都触发构建，可把触发条件设为仅监听 Tag（例如 `shicheng-v*`），或关闭自动分支触发，每次需要发 TestFlight 时直接在网页点 **Start Build**。
5. **配置 Environment（环境）**：
   - Xcode Version：选 `Latest Release`（或与当前一致的 Xcode 27.x）；
   - macOS Version：选 `Latest Release`。
6. **配置 Actions（操作）**：
   - 保留 **Archive - iOS**，Deployment Preparation 选 **TestFlight (Internal Testing Only)**；
   - 如不需要在 Xcode Cloud 重复跑长耗时 UI 测试，可先移除默认的 Test Action（留给 GitHub Actions 跑）。
7. **配置 Post-Actions（分发到你的手动测试组）**：
   - 点 **+** → 选 **TestFlight Internal Testing** → 勾选刚才建好的 **「个人手动测试」** 群组。
8. **设置构建号起点（首次必做）**：
   - 在 **Xcode Cloud → Settings → Build Number** 中，将 **Next Build Number** 设为 `4`（因为构建号 `3` 已通过 GitHub Actions 上传），之后 Xcode Cloud 会自动递增（4、5、6…），无需手工修改工程里的 `CURRENT_PROJECT_VERSION`。
9. 点击 **Save** 后，点一次 **Start Build**（选 `codex/shicheng-ios` 分支）即可验证整条链路。
