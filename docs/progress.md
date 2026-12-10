# 项目进度

## 当前状态（2026-12-10）

- **当前分支**：`native/ios-app`（私有仓库）
- **当前阶段**：**M3（M3-1 / M3-2 / M3-3）全部本地代码与双端工程配置已完成，即将一次性推送触发 GitHub Actions `macos-15` 进行 iOS + watchOS 双端编译与全量单元测试验收**。

## 已完成

- [x] **M1**：iPhone 核心训练闭环（含热身/正式/递减/力竭组、练中动态调整、悬浮倒计时、AirPods 播报、模板回写）+ 单元测试。
- [x] **M2**：浅色液态玻璃风、可插拔 AI 引擎（Keychain + 默认视觉模型）、AI 随手记训练、AI 语音/文字制作训练模板、饮食热量动态上限（身体档案 + 运动加成 + 减脂/维持/增肌模式）+ 单元测试。
- [x] **M3**：
  - 首页多卡片仪表盘与个性化状态评估卡：[HomeWorkoutView.swift](../ios/TrainLog/Views/HomeWorkoutView.swift)、[AssessmentDetailSheet.swift](../ios/TrainLog/Views/AssessmentDetailSheet.swift)
  - 原生语音转文字一键录入：[SpeechRecognizerService.swift](../ios/TrainLog/Services/SpeechRecognizerService.swift)（已接入 [AITemplateGeneratorSheet.swift](../ios/TrainLog/Views/AITemplateGeneratorSheet.swift) 与 [AIWorkoutLogSheet.swift](../ios/TrainLog/Views/AIWorkoutLogSheet.swift)）
  - 多场景内置模板库（5 个健身房 + 3 个居家模板）：[TemplateLibrary.swift](../ios/TrainLog/Services/TemplateLibrary.swift)、[TemplateLibrarySheet.swift](../ios/TrainLog/Views/TemplateLibrarySheet.swift)
  - 苹果健康多维读取与个性化评估引擎：[HealthKitService.swift](../ios/TrainLog/Services/HealthKitService.swift)、[PersonalAssessmentEngine.swift](../ios/TrainLog/Services/PersonalAssessmentEngine.swift)
  - Apple Watch 伴随端（`TrainLogWatch` watchOS 10+）：[WatchSyncModels.swift](../ios/Shared/WatchSyncModels.swift)、[WatchWorkoutManager.swift](../ios/TrainLogWatch/WatchWorkoutManager.swift)、[WatchContentView.swift](../ios/TrainLogWatch/WatchContentView.swift)、[ios/project.yml](../ios/project.yml)
  - M3 全量单元测试：[M3CoreTests.swift](../ios/TrainLogTests/M3CoreTests.swift)
  - 双端 CI（iOS 单元测试 + watchOS 编译）：[.github/workflows/ios-ci.yml](../.github/workflows/ios-ci.yml)

## 下一步计划

- [ ] **确认 M3 双端 CI 绿勾**：查看 GitHub Actions `iOS Build & Test` 验证 iOS + watchOS 双端编译与全部单元测试通过。
- [ ] **可视化与联动验收**：择机租 1 小时云 Mac，在 Xcode 中同时打开 iPhone + Apple Watch 模拟器验收浅色液态玻璃多卡片首页、模板库、个性化评估与手表联动。
