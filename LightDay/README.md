# Poise

Poise 是从 Vigor 减重与饮食模块拆出的独立 iPhone 应用，支持 iOS 17 及以上。打开「今天」先看当前减重计划，再看所选日期的心情、身体状态与饮食。初次启动为空白日记，可以制定计划，也能直接开始记录，无需账户、训练设备或网络连接。

[交互预览](Preview/index.html)　·　[工程配置](project.yml)　·　[验收进度](progress.md)　·　[Windows 与 TestFlight](TestFlight.md)　·　[发布工具](Release/README.md)　·　[图标与插图](App/README.md)

iPhone 桌面与应用内名称为 **Poise**。工程、目录与 scheme 沿用 `LightDay`，应用标识、钥匙串服务名和日记文件路径保持不变。

## 先体验

在电脑上用浏览器打开 `Preview/index.html`，保留相邻目录。单文件版 `Poise-Preview.html` 可单独复制。两者均使用虚构数据，刷新即重置。预览设置里可以切换到空白日记。请勿在预览中填写真实健康资料。

| 页面 | 使用方法 |
| --- | --- |
| 今天 | 顶部制定或查看当前计划。点日期切换日记，点心情、身体评估、体重或饮水卡记录。点热量标题查看明细，底部加号可以快速记餐。 |
| 饮食 | 按早餐、午餐、晚餐、加餐管理记录。手动填写、按克数查食物或复用最近整餐。可将常吃的组合安排进每周餐单。 |
| 趋势 | 按 7、30、90 天查看体重或摄入，点按图表查看日期。均值只统计实际记录日。相邻两段 7 天各有至少两天称重才比较均重。 |
| 计划 | 自选目标、复盘周期和习惯。达到目标或周期结束后暂停热量缺口。调整计划从当天生效，保留以前日期的数据。 |

**制定与查看计划。** 点首页顶部的「制定减重计划」，填写身体资料和阶段目标。每次启用或调整计划前，都要阅读适用条件并由本人勾选确认，点整行即可切换。也可以跳过计划，直接开始记录。

首页进度按本周期从起点到目标的体重变化计算，超出起点时显示 0%。首次达到目标后，本周期保留达成状态并暂停热量缺口。切换日期只影响下方日记，顶部始终显示当前计划。点击卡片进入计划详情，可调整下一阶段的目标。

**记录心情。** 轻点心情卡，再选一个表情即可保存。每天保留一个心情，重新选择可更改，删除前会确认。可在「趋势 → 逐日记录」回看。Poise 不给心情打分，也不据此调整热量目标。

**评估身体状态。** 点「身体评估」，按当天感受选精力或恢复感，任一项都能单独保存。可选填已有的最大摄氧量 VO₂max，单位为 mL/kg/min。可在 [iPhone 健康 → 浏览 → 心脏 → 有氧适能](https://support.apple.com/zh-cn/108790) 查看设备估算值。比较时单独选择测量时的年龄段和参考性别组，不需要启用计划。保存后点击原位置的「心肺体能参考」可修改或删除。没有 VO₂max 时不推算年龄。

**试一次餐单。** 打开「饮食 → 每周餐单」，选今天的星期和一个还没记的餐次，加入食物并保存。回到日记，点「按餐单记」，核对份量后确认。只排进餐单的食物不计入摄入。后来修改餐单也不会改写历史。

## 在 Mac 上启动原生应用

使用安装了 iOS SDK 和 iPhone 模拟器的 Xcode。建议用 Xcode 26 或更新版本，以便在 iOS 26 上检查系统 [Liquid Glass 控件](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)。较早系统使用系统材质，开启降低透明度后改用实色。应用只依赖系统框架。

**使用交付包**　把 `Poise-iOS.zip` 解压到「下载」目录。随包工程已包含共享的 `LightDay` scheme，可直接打开。

```bash
cd "$HOME/Downloads/LightDay"
open LightDay.xcodeproj
```

在 Xcode 选择 `LightDay` 和 iOS 17 或更高版本的 iPhone 模拟器，按 ⌘R 启动，按 ⌘U 运行测试。真机需在 Signing & Capabilities 选择开发团队，核对 HealthKit 能力和可用的独立 Bundle ID。`com.chenghao.lightday` 是工程预设值，注册状态以开发者后台为准。

**从仓库源码生成**　在本地分支 `codex/lightday-ios` 的仓库根目录运行以下命令。仓库以 [XcodeGen 配置](https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md) 为准，生成的工程不入 Git。修改源文件列表或工程配置后请重新生成。

```bash
cd "$(git rev-parse --show-toplevel)/LightDay"
xcodegen generate --spec project.yml
open LightDay.xcodeproj
```

Poise 只面向 iPhone。`project.yml` 在应用目标上显式指定 `TARGETED_DEVICE_FAMILY = 1`，以覆盖 XcodeGen 的 iOS 平台默认值。压缩包内附的工程已同步新增 Swift 文件，并回读核对目标成员、设备类型与共享 scheme。云端构建使用 XcodeGen 重新生成的工程。

## 自动化验证

[Poise 模拟器测试](https://github.com/cx8688688/iOS-app/blob/codex/lightday-ios/.github/workflows/poise-ci.yml) 仅在 `codex/lightday-ios` 分支的原生代码、测试、工程配置或该工作流变动后触发。云端通过 XcodeGen 生成工程，编译 iPhone 模拟器版本，核对 Poise 显示名、应用标识、权限说明与隐私清单，再运行单元和界面测试。流程不使用 Apple 证书，不上传 TestFlight。只修改预览或 Markdown 不触发原生测试。

[Poise Release](https://github.com/cx8688688/iOS-app/blob/codex/lightday-ios/.github/workflows/poise-testflight.yml) 单独处理 `LightDay/Release` 工具、工程配置及发布工作流的变化，跳过 Markdown。默认执行无签名的 iPhone Release 归档，核对 arm64、设备类型、应用标识、版本、权限说明和隐私清单。签名和内部上传由独立请求控制，详见 [Windows 与 TestFlight](TestFlight.md)。

在 `LightDay` 目录，使用 Swift 5.9 或更高版本验证 [Core](Core/README.md)。`Package.swift` 只编译 Foundation 代码。

```bash
swift test
swift test -c release
```

在上述 Mac 工程目录，先列出可用设备，再用当前工程支持的首台 iPhone 模拟器运行单元与界面测试。如果没有符合条件的设备，请在 Xcode 的 Platforms 或 Components 中安装相应模拟器。

```bash
xcodebuild -project LightDay.xcodeproj -scheme LightDay -showdestinations
SIM_ID="$(xcodebuild -project LightDay.xcodeproj -scheme LightDay -showdestinations | sed -nE '/platform:[[:space:]]*iOS Simulator/ { /name:[[:space:]]*iPhone/s/.*id:[[:space:]]*([[:xdigit:]-]{36}).*/\1/p; }' | head -n 1)"
test -n "$SIM_ID" && xcodebuild test -project LightDay.xcodeproj -scheme LightDay -configuration Debug -destination "platform=iOS Simulator,id=$SIM_ID" -derivedDataPath "$PWD/DerivedData" -parallel-testing-enabled NO
```

[核心用例](Tests/README.md)与[设备端用例](UITests/README.md)分开维护。系统相机、苹果健康授权、密钥读取和服务商响应还需单独验收。

## 本机数据与可选服务

- 日记文件为独立沙盒下的 `Application Support/LightDay-v1.json`。日记按记录时当地日期归档。保存时校验副本、在后台原子写入，再更新界面。iOS 使用完整文件保护。无法读取旧文件时停止写入并提供重试。卸载应用会移除本机日记。
- 应用没有 Vigor 数据迁移、训练课程、手表伴随端或自建云同步。饮水目标和服务配置放在应用偏好中。API 密钥按完整服务地址分开存入设备钥匙串。代码和预览不内置任何凭据。
- 心情和身体评估按日分开保存，旧日记可以直接读取。精力、恢复感及 VO₂max 均可留空。自评不会写入苹果健康、参与热量计算或发送给饮食识别服务。
- 「设置 → 连接苹果健康」使用 [HealthKit 读取授权](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data)，仅查询所选日期的活动能量。无可用数据时使用计划的基础值。不会写入健康，返回的活动能量只在内存使用。
- 「设置 → 饮食识别设置」可自行配置兼容 Chat Completions 的 HTTPS 地址、文本或视觉模型 ID 和密钥。基础地址自动补齐 `/chat/completions`。相机和系统照片选择器仅在点按后启用。照片在本机重新编码为最长边不超过 1600 像素、文件不超过 2 MB 的 JPEG。
- 发送前显示实际服务地址、模型、描述和所选照片。确认后仅向所选服务发送本次输入和估算指令，服务商可能收费。身体档案、日记和苹果健康数据不随请求发送。估算结果先进入可编辑草稿，确认保存后才入账。原图不写入日记。已发送内容的处理由所选服务商决定。

## 估算依据与边界

心肺体能对照采用 [Huang 等，2024](https://pubmed.ncbi.nlm.nih.gov/38488145/) 的中国健康成人跑台测试样本。Poise 将录入值与同性别 20–29、30–39、40–49、50–59 岁组的相对峰值摄氧量 VO₂peak 均值比较，显示绝对差值最小的年龄组，等距时并列。高于或低于所有组均值时只提示方向。测量时不在 20–59 岁范围内只保留数值，不收集性别组。1–100、最多两位小数是输入限制，不代表正常范围。

设备估算的 VO₂max 与实验室跑台 VO₂peak 测量方式不同，各年龄组的个体数值也会重叠。这里的年龄组比较仅作参考，不能用于推算生物年龄、诊断或决定减重速度。

自动计划仅供符合应用条件的成年人参考。孕期、哺乳期、有进食障碍史或需要专业饮食指导时，使用单纯记录模式并咨询专业人员。适用范围参考 [NIDDK](https://www.niddk.nih.gov/bwp)、[国家卫生健康委《体重管理指导原则（2024 年版）》](https://www.nhc.gov.cn/wjw/ylyjs/202412/b3d40e0141834897808ce6c9dce76a60/files/1736390749000_59785.pdf)和 [CDC 关于渐进减重的说明](https://www.cdc.gov/healthy-weight-growth/losing-weight/index.html)。

静息消耗沿用 Vigor 的 [Mifflin–St Jeor 估算](https://pubmed.ncbi.nlm.nih.gov/2305711/)。日常消耗按活动系数推算。若选择苹果健康，额外活动只取超过日常活动估值的部分，避免同一消耗重复计入。体重和计划资料不参与识别请求。

18–79 岁、目标 BMI 至少 18.5、每周目标不超过 0.9 公斤、按每公斤约 7700 千卡粗算、每日调整量不超过 500 千卡和日常消耗的 15%、基础参考值不低于 1500 千卡及估计静息消耗，均为本版本的适用条件和计算约束。无法生成正缺口时继续单纯记录。估算存在个体误差，复盘日期不保证达标。

24 种常用食物按每 100 克可食部换算，依据[广州市教育局手册附录 1 的食物成分表](https://jyj.gz.gov.cn/attachment/7/7151/7151444/8532594.pdf#page=103)和[米饭、馒头热量资料](https://www.bjcc.gov.cn/article/600329823.html)。后两项仅收录热量。未填的营养素保留未知，部分已知时标记 ≥。实际份量和烹调油需自行核对。
