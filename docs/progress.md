# 项目进度

## 当前状态（2026-12-09）

- **当前分支**：`native/ios-app`（本地尚未提交/推送，待用户确认后推送至 GitHub 供云 Mac 拉取）。
- **当前阶段**：**M1 全部本地代码编写（M1-1 / M1-2 / M1-3）已完成，可以租赁云 Mac 进行 Xcode 编译、单元测试与模拟器验收**。

## 已完成

- [x] 切换至 `native/ios-app` 分支并清理旧网页原型代码。
- [x] 完成新版原生应用总体架构设计（[design.md](design.md)）与分期计划（[plan.md](plan.md)）。
- [x] **M1-1**：完成 M1 详细页面流、SwiftData 实体字段、动态调整规则、AirPods 播报规则与借鉴 Msats 的深色机能风视觉规范（[m1-spec.md](m1-spec.md)）。
- [x] **M1-2**：完成 `ios/` 工程骨架（`project.yml`）、深色主题（`AppTheme.swift`）、SwiftData 模型（`WorkoutModels.swift`）、核心训练引擎（`WorkoutEngine.swift`）、AirPods 播报服务（`AudioCueService.swift`）及单元测试（`WorkoutEngineTests.swift`）。
- [x] **M1-3**：完成 M1 全部 SwiftUI 界面与串联：
  - App 入口与倒计时管理：[TrainLogApp.swift](../ios/TrainLog/TrainLogApp.swift)、[RestTimerManager.swift](../ios/TrainLog/Services/RestTimerManager.swift)
  - 根导航与通用组件：[RootTabView.swift](../ios/TrainLog/Views/RootTabView.swift)、[SetRowControls.swift](../ios/TrainLog/Views/Components/SetRowControls.swift)
  - 训练首页与播报设置：[HomeWorkoutView.swift](../ios/TrainLog/Views/HomeWorkoutView.swift)、[AudioSettingsSheet.swift](../ios/TrainLog/Views/AudioSettingsSheet.swift)
  - 模板列表与编辑器：[TemplatesView.swift](../ios/TrainLog/Views/TemplatesView.swift)、[TemplateEditorView.swift](../ios/TrainLog/Views/TemplateEditorView.swift)
  - 实时训练执行页（含悬浮毛玻璃倒计时与练后回写弹窗）：[ActiveWorkoutView.swift](../ios/TrainLog/Views/ActiveWorkoutView.swift)
  - 历史记录与详情编辑：[HistoryView.swift](../ios/TrainLog/Views/HistoryView.swift)
  - *注：以上源码在 Windows 环境完成编写与静态自查，尚未经 macOS / Xcode 实际编译与模拟器验证。*

## 下一步计划

- [ ] **推送代码**：用户确认后，将 `native/ios-app` 分支提交并推送到私有仓库，便于云 Mac 直接拉取。
- [ ] **租赁云 Mac 并验收 M1**：按小时/按天租赁预装 Xcode 的云 Mac，按 [ios/README.md](../ios/README.md) 执行 `xcodegen generate`、运行 `WorkoutEngineTests` 单元测试并在 iPhone 模拟器完成全流程验收。
- [ ] **进入 M2**：M1 编译验收通过后，接入可插拔 AI 引擎（OpenAI 兼容 API + 预留端侧接口）与饮食热量记录。
