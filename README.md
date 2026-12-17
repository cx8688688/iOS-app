# 拾城 · 城市漫游手册

[本分支](https://github.com/cx8688688/iOS-app/tree/codex/shicheng-ios/ShiCheng)用于独立 iPhone 应用拾城。从北京或泉州的六条路线里挑一条。沿故宫外墙找金顶，在什刹海选三个镜头，或去鲜鱼口挑一种小吃。走完全线后可点亮徽章、制作纪念票。

- 在 Mac 上打开 [ShiCheng.xcodeproj](ShiCheng/ShiCheng.xcodeproj)，选择 `ShiCheng` 方案与 iPhone 模拟器。支持 iOS 17 及以上。按 ⌘R 运行，按 ⌘U 测试。工程使用系统框架，不需要服务端密钥。
- 在 Windows 上可查看[远程验证说明](ShiCheng/Release/README.md)和[开发进度](ShiCheng/progress.md)。[普通构建](.github/workflows/shicheng-ios.yml)执行测试和无签名归档。[内测工作流](.github/workflows/shicheng-signing.yml)默认只校验。签名、只读查询和内部上传都需要独立请求。
- [工程与玩法](ShiCheng/README.md) · [浏览器体验版构建](ShiCheng/Preview/README.md) · [内测准备](ShiCheng/TestFlight.md) · [真机清单](ShiCheng/UITests/README.md)

三款应用分别在独立分支维护。训练应用见 [Vigor](https://github.com/cx8688688/iOS-app/tree/native/ios-app)，饮食与体重记录见 [Poise](https://github.com/cx8688688/iOS-app/tree/codex/lightday-ios/LightDay)。下方保留本分支基线的训练工程说明。

---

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

AI 功能需要自行配置兼容的 HTTPS 服务、模型和 API Key。文字、照片和发送地址先展示给你确认。App 不会自动发送健康数据、评分、热量预算或训练历史。旧版通用 Key 不会自动用于新地址。

## 开发与验证

Windows 可编辑 Swift 和文档，本地 Python 检查使用 `.venv`。原生编译需要 macOS、Xcode 和 XcodeGen。已检出本分支时，从仓库根目录执行以下命令。

```bash
cd ios
xcodegen generate
open TrainLog.xcodeproj
```

选择 `TrainLog` 和 iPhone 模拟器运行。[常规构建](.github/workflows/ios-ci.yml)对 `ios/` 或构建工作流的改动执行 iOS 模拟器单元及界面测试和 watchOS 模拟器构建。[Vigor TestFlight](.github/workflows/ios-testflight.yml)提供双端真机架构归档检查。推送只运行无签名任务，签名和内部上传需要仓库所有者手动选择。只更新根说明与 `docs/` 不触发构建。

[架构与数据流](docs/design.md) · [阶段目标](docs/plan.md) · [文档索引](docs/README.md) · [协作规则](AGENT.md)
