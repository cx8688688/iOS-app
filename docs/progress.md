# 项目进度

## 当前状态（2026-12-09）

- **当前分支**：`native/ios-app`
- **当前阶段**：**M1 与 M2 全部本地代码（含 4 Tab 界面、可插拔 AI、饮食热量预算与识别）已完成并推送 GitHub Actions `macos-15` CI 终检；绿勾后即可一次性租赁云 Mac 联合验收 M1 + M2**。

## 已完成

- [x] 切换至 `native/ios-app` 分支并清理旧网页原型代码。
- [x] 完成新版原生应用总体架构设计（[design.md](design.md)）与分期计划（[plan.md](plan.md)）。
- [x] **M1（M1-1 / M1-2 / M1-3）**：完成 iPhone 训练闭环 + AirPods 播报全部源码与单元测试，并在 GitHub Actions `macos-15`（`ddb5e46`）绿勾通过。
- [x] **M2-1 & M2-2**：完成饮食热量预算（身体档案 + 当日运动消耗 + 增肌/减脂/维持模式）、Keychain 存储、可插拔 AI 引擎、严格解析校验器与单元测试，并在 GitHub Actions `macos-15`（`4ff1ce3`）绿勾通过。
- [x] **M2-3**：完成 M2 全部 SwiftUI 界面并串联：
  - 饮食热量主页（动态每日上限 + 增肌/减脂/维持一键切换 + 运动加成 + AI 文字/拍照识热量 + 手动录入）：[DietView.swift](../ios/TrainLog/Views/DietView.swift)
  - 身体档案与热量目标页：[BodyProfileSheet.swift](../ios/TrainLog/Views/BodyProfileSheet.swift)
  - AI 训练随手记与草稿确认页：[AIWorkoutLogSheet.swift](../ios/TrainLog/Views/AIWorkoutLogSheet.swift)
  - AI 服务商与 Keychain 设置页：[AISettingsSheet.swift](../ios/TrainLog/Views/AISettingsSheet.swift)
  - 4 Tab 导航与首页入口接入：[RootTabView.swift](../ios/TrainLog/Views/RootTabView.swift)、[HomeWorkoutView.swift](../ios/TrainLog/Views/HomeWorkoutView.swift)

## 下一步计划

- [ ] **确认 M2-3 CI 绿勾**：待 GitHub Actions `macos-15` 完成本次 M2-3 完整编译与测试。
- [ ] **一次性租云 Mac 联合验收 M1 + M2**：按小时租 1–2 小时云 Mac，在 Xcode 模拟器完整体验训练模板/热身组/练中调整/AirPods 播报/AI 随手记/饮食热量上限与识别。
- [ ] **验收收尾**：将 GitHub 仓库从 Public 切回 Private；确认体验满意后再决定是否进入 M3（Apple Watch 伴随端 + HealthKit）。
