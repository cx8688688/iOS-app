# Vigor · 训练随手记

用 iPhone 做计划、逐组记训练、拍照或手动记饮食，并在设备上查看健康与训练趋势。支持热身、正式、递减、力竭组，练中可调动作和重量，休息结束可通过 AirPods 播报。配对的 Apple Watch 可以从缓存模板开练。

- 代码位于[native/ios-app 分支](https://github.com/cx8688688/iOS-app/tree/native/ios-app)。工程名为 `TrainLog`，设备上的显示名为 Vigor。
- [当前进度与待验证事项](docs/progress.md)区分自动化结果、实机测试与发布状态。
- [原生工程指南](ios/README.md)包含工程生成、启动、模拟器测试与 AI 设置。[Windows 装机指南](docs/testflight-setup.md)覆盖 Apple 账号配置、TestFlight 内测和真机验收。

## 开始使用

1. 在「自己」里确认身体档案。未填写时可先记录饮食与训练。连接苹果健康后，App 只在本机分析读到的指标。
2. 在「计划」里新建空白模板、导入场景模板，或让 AI 根据填写的要求排一周。先调换训练日期并核对动作、组别和休息时间，再启用。
3. 主页的「记一餐」可以拍照、选图、输入描述或手动录入。确认食物、份量、热量与时间后保存。
4. 在「记录」里看每日摄入、运动和本周训练。在本机评估页向 AI 提问时，App 只发送你填写的问题和任务指令。
5. 在主页点「心理状态」记录心情、压力和精力，查看近 7 或 28 天的睡眠与训练对照。「身体年龄」按自选的睡眠、活动、心肺和身体指标计算[生活方式参考年龄](docs/m3-spec.md#身体年龄)，可看各项加减和八周趋势，心肺体能单独对照。两项都能离线使用，记录保存在本机，换机或卸载后可能无法恢复。

在「自己 → AI 引擎与视觉模型」选择 Apple 智能在手机上处理，或自行配置兼容的 HTTPS 服务、模型和 API Key。两种模式都能单独测试文字和图片。本机图片识别需要 iOS 27 及支持视觉输入的系统模型。处理前先确认文字、照片和处理方式，云端请求另展示发送地址。App 不会自动发送健康数据、评分、热量预算或训练历史。旧版通用 Key 不会自动用于新地址。

## 开发与验证

Windows 可编辑 Swift 和文档，本地 Python 检查使用 `.venv`。原生编译需要 macOS、Xcode 和 XcodeGen。已检出本分支时，从仓库根目录执行以下命令。

```bash
cd ios
xcodegen generate
open TrainLog.xcodeproj
```

选择 `TrainLog` 和 iPhone 模拟器运行。[常规构建](.github/workflows/ios-ci.yml)对 `ios/` 或构建工作流的改动执行 iOS 模拟器单元及界面测试和 watchOS 模拟器构建。[Vigor TestFlight](.github/workflows/ios-testflight.yml)提供双端真机架构归档检查。推送只运行无签名任务，签名和内部上传需要仓库所有者手动选择。只更新根说明与 `docs/` 不触发构建。

[架构与数据流](docs/design.md) · [阶段目标](docs/plan.md) · [文档索引](docs/README.md) · [协作规则](AGENT.md)
