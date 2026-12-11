# 项目进度

## 当前状态（2026-12-10）

- **当前分支**：`native/ios-app`（私有仓库）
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

## 下一步计划

- [ ] **确认 M4 双端 CI 绿勾**：查看 GitHub Actions 验证 M1–M4 全量单测与 iOS + watchOS 双端编译通过。
- [ ] **可视化终验**：方便时租 1 小时云 Mac，在 iPhone + Apple Watch 模拟器完整验收全新的浅白暖黄 Bento 界面、AI 周计划、减肥方案向导与手表同步。
