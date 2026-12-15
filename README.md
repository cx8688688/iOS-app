# Poise · 饮食与体重记录

本分支 [`codex/lightday-ios`](https://github.com/cx8688688/iOS-app/tree/codex/lightday-ios/LightDay) 用于独立 iPhone 减重应用 **Poise**。源码、资源、配置和测试集中在 [LightDay](LightDay/README.md)，可单独取出。训练应用在 [`native/ios-app`](https://github.com/cx8688688/iOS-app/tree/native/ios-app) 分支继续开发。两个工作树分别推送到各自的同名分支，共享仓库的可见范围。训练端的自动构建不会因 Poise 分支的推送而启动。

- [Poise 启动、环境与测试](LightDay/README.md) · [验收进度](LightDay/progress.md) · [Windows 与 TestFlight](LightDay/TestFlight.md) · [Poise 模拟器测试](.github/workflows/poise-ci.yml) · [Poise Release 归档](.github/workflows/poise-testflight.yml) · [离线预览](LightDay/Preview/index.html)
- 进入 `LightDay` 目录后用 `swift test` 验证核心逻辑。在 Mac 上用 `xcodegen generate --spec project.yml` 生成工程，打开 `LightDay.xcodeproj` 运行。

## 训练随手记（Native iOS / watchOS）

面向力量训练与饮食热量记录的原生苹果生态应用，聚焦 **含热身组的精细训练模板、运动中随时动态调整、AirPods 语音播报、Apple Watch 伴随端** 以及 **可插拔 AI 整理与热量估算**。

- 仓库：<https://github.com/cx8688688/iOS-app>（公开）
- 训练应用开发分支：`native/ios-app`
- 通用协作规则：[AGENT.md](AGENT.md)

## 开发方式

- **规划与编码**：可在 Windows 环境编写文档与 Swift 源码，通过 Git 同步。
- **编译与真机验收**：在远程 macOS 上使用 Xcode 完成 iOS / watchOS 编译、模拟器测试、签名与真机部署。

## 分期路线

1. **M0**：核对远程 Mac Xcode 环境与签名方案，初始化原生工程骨架。
2. **M1**：iPhone 核心训练闭环（含热身/正式/递减组模板、练中动态增删改、AirPods 休息语音播报、历史记录与模板回写）。
3. **M2**：可插拔 AI 引擎（OpenAI 兼容云端 API 为主力 + 预留端侧本地接口）与 AI 饮食热量记录。
4. **M3**：Apple Watch 伴随端（`HKWorkoutSession` 心率/消耗 + `WatchConnectivity` 实时同步 + 表冠调重）。

## 项目文档

- [总体架构设计](docs/design.md)
- [分阶段研发计划](docs/plan.md)
- [当前进度](docs/progress.md)
- [文档索引](docs/README.md)
- [开源参考](docs/references.md)
