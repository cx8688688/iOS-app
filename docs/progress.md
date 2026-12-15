# 训练应用进度

本页保留训练应用在分支起点 d13c454 的进度。独立减重应用的当前状态和下一步见[Poise 验收进度](../LightDay/progress.md)。

## 当前状态（2026-12-10）

- 训练应用的最新状态见 [`native/ios-app` 分支的进度页](https://github.com/cx8688688/iOS-app/blob/native/ios-app/docs/progress.md)。
- **当前阶段**：**M4（M4-1 / M4-2 / M4-3）全部完成并已推送触发 GitHub Actions `macos-15` 双端 CI 验收（iOS 全量单元测试 + `TrainLogWatch` watchOS 编译）**。

## 已完成

- [x] **M1 / M2 / M3**：iPhone 训练闭环、AirPods 播报、可插拔 AI、饮食热量动态上限、原生语音录入、8 套场景模板库、苹果健康多维读取与评估、`TrainLogWatch` Apple Watch 伴随端，CI 五连绿勾通过。
- [x] **M4（Msats 级浅白暖黄 Bento 视觉 + AI 周计划 + 减肥定制方案 + 图片导入计划）**：
  - 视觉体系升级为极净浅雾白底 + 纯白圆角 Bento 卡 + 活力暖黄 `#F5C518` + 浅黄 AI 便签卡 + 深黑底肌肉恢复对比卡：[AppTheme.swift](../ios/TrainLog/Theme/AppTheme.swift)
  - 4 Tab 全面升级（`主页 / 计划 / 记录 / 自己`）：[RootTabView.swift](../ios/TrainLog/Views/RootTabView.swift)、[HomeWorkoutView.swift](../ios/TrainLog/Views/HomeWorkoutView.swift)、[TemplatesView.swift](../ios/TrainLog/Views/TemplatesView.swift)、[RecordsView.swift](../ios/TrainLog/Views/RecordsView.swift)、[ProfileView.swift](../ios/TrainLog/Views/ProfileView.swift)
  - 肌肉恢复度引擎与周统计：[MuscleRecoveryEngine.swift](../ios/TrainLog/Services/MuscleRecoveryEngine.swift)
  - AI 个性化周计划 + 减肥专属问答方案向导（训练+饮食+每日热量）：[WeeklyPlanModels.swift](../ios/TrainLog/Models/WeeklyPlanModels.swift)、[AIWeeklyPlanSheet.swift](../ios/TrainLog/Views/AIWeeklyPlanSheet.swift)
  - 图片/手写计划视觉识别转模板：[AIImagePlanImportSheet.swift](../ios/TrainLog/Views/AIImagePlanImportSheet.swift)
  - **Apple Watch 离线完整体验补强**：完整模板缓存（无手机离线开练）+ `transferUserInfo` 离线完练回传 iPhone 历史 + 手表端动作列表自由切换 + `TrainLogWatch` 嵌入主 App 与双端 `HealthKit` Entitlements：[WatchWorkoutManager.swift](../ios/TrainLogWatch/WatchWorkoutManager.swift)、[WatchContentView.swift](../ios/TrainLogWatch/WatchContentView.swift)、[project.yml](../ios/project.yml)
  - **循证科学依据卡片 + AI 知识库动态等待动效**：新增 [ScienceEvidenceModels.swift](../ios/TrainLog/Models/ScienceEvidenceModels.swift)（热量计算、科学减肥、分化频次、热身与恢复 4 大主题与权威文献依据）与 [AIThinkingAndEvidenceViews.swift](../ios/TrainLog/Views/Components/AIThinkingAndEvidenceViews.swift)（多色旋转光环 + 运动营养/CFCT/RAMP/TDEE 知识库专业术语动态轮播）。
  - 目标模式扩展为 **减脂 / 减肥 / 维持 / 增肌** 四档，并补齐 M3/M4 全量单元测试。

- [x] **TestFlight / Xcode Cloud 上线前置配置**：
  - 生成并配置 iOS/watchOS 双端 `1024×1024` 无透明通道暖黄哑铃图标（`Assets.xcassets/AppIcon.appiconset`）；
  - 升级为专属唯一 Bundle ID（`com.chenghao.trainlog` / `com.chenghao.trainlog.watchkitapp`）并配置 `ITSAppUsesNonExemptEncryption: false` 免出口合规弹窗；
  - 新增 Xcode Cloud 自动脚本 [ci_post_clone.sh](../ios/ci_scripts/ci_post_clone.sh) 与配置指南 [testflight-setup.md](testflight-setup.md)。

## 下一步计划

- [ ] **完成开发者账号付款激活**：在 App Store Connect 建好 `com.chenghao.trainlog` 记录并绑定 Xcode Cloud → TestFlight，无线装到真机 iPhone + Apple Watch 实测打磨。
