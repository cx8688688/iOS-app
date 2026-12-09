# TrainLog 原生 iOS 工程

本目录存放「训练随手记」原生 SwiftUI（iOS 17+）M1 阶段全部源码、主题样式、核心服务与单元测试。

## 目录结构

- `project.yml`：XcodeGen 工程配置（含 `TrainLog` 主目标、`TrainLogTests` 测试目标与后台音频权限）。
- `TrainLog/TrainLogApp.swift`：App 入口与 SwiftData 容器配置。
- `TrainLog/Theme/`：深色机能风与浮起玻璃卡片视觉体系（借鉴 Msats 风格）。
- `TrainLog/Models/`：SwiftData 核心模型（模板、训练实例、动作与组类型）。
- `TrainLog/Services/`：训练引擎（深拷贝/回写/容量统计）、组间倒计时管理、AirPods 音频闪避与播报服务。
- `TrainLog/Views/`：训练首页、模板管理与编辑、实时训练执行（含悬浮毛玻璃倒计时）、历史复盘与播报设置。
- `TrainLogTests/`：核心业务逻辑 XCTest 单元测试。

## 在云 Mac 上编译与验收（推荐 XcodeGen）

1. 检查环境：
   ```bash
   sw_vers
   xcodebuild -version
   ```
2. 克隆仓库并切换到 `native/ios-app` 分支：
   ```bash
   git clone https://github.com/cx8688688/iOS-app.git
   cd iOS-app/ios
   git checkout native/ios-app
   ```
3. 生成 Xcode 工程并运行单元测试：
   ```bash
   brew install xcodegen
   xcodegen generate
   xcodebuild test -project TrainLog.xcodeproj -scheme TrainLog -destination 'platform=iOS Simulator,name=iPhone 16'
   ```
   *(若模拟器名称不同，可用 `xcrun simctl list devices available` 查看可用 iPhone 机型名称替换。)*
4. 打开 Xcode 运行界面验收：
   ```bash
   open TrainLog.xcodeproj
   ```

## 备用方式（不装 XcodeGen）

1. 在 Xcode 新建 iOS App 工程 `TrainLog`（Interface: SwiftUI，Minimum Deployments: iOS 17.0）。
2. 将 `TrainLog/` 下全部 `.swift` 文件拖入主目标，将 `TrainLogTests/` 拖入测试目标。
3. 在 Signing & Capabilities 中开启 `Background Modes -> Audio, AirPlay, and Picture in Picture`。
