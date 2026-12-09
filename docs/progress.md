# 项目进度

## 当前状态（2026-12-09）

- **当前分支**：`native/ios-app`
- **当前阶段**：**M2-2 核心引擎与单元测试已完成并准备推送 GitHub Actions `macos-15` CI 验证；通过后进入 M2-3（M2 界面编写）**。
- **验收策略**：利用免费 GitHub Actions `macos-15` CI 逐步把 M2 编译与单测全部跑通，再一次性租云 Mac 联合验收 M1 + M2 界面交互。

## 已完成

- [x] 切换至 `native/ios-app` 分支并清理旧网页原型代码。
- [x] 完成新版原生应用总体架构设计（[design.md](design.md)）与分期计划（[plan.md](plan.md)）。
- [x] **M1（M1-1 / M1-2 / M1-3）**：完成 iPhone 训练闭环 + AirPods 播报全部源码与单元测试，并在 GitHub Actions `macos-15`（`ddb5e46`）一次绿勾通过编译与单元测试（`4m 22s`）。
- [x] **M2-1**：完成 M2 详细规格（[m2-spec.md](m2-spec.md)），并纳入用户需求：饮食聚焦热量识别 + 个人身体档案/当日运动消耗/增肌减脂维持模式动态计算每日最多建议摄入大卡。
- [x] **M2-2**：完成 M2 核心数据模型、业务引擎与单元测试编码：
  - 饮食与身体档案模型：[MealModels.swift](../ios/TrainLog/Models/MealModels.swift)
  - 每日热量预算与运动消耗联动计算：[NutritionCalculator.swift](../ios/TrainLog/Services/NutritionCalculator.swift)
  - Keychain API Key 安全存储：[KeychainService.swift](../ios/TrainLog/Services/KeychainService.swift)
  - 可插拔 AI 协议、OpenAI 兼容主力与端侧占位：[AIProvider.swift](../ios/TrainLog/Services/AIProvider.swift)、[OpenAICompatibleProvider.swift](../ios/TrainLog/Services/OpenAICompatibleProvider.swift)
  - AI 严格 JSON 校验与实体转换：[AIDraftParser.swift](../ios/TrainLog/Services/AIDraftParser.swift)
  - M2 单元测试（热量预算、运动消耗、训练/饮食 AI 校验、端侧占位）：[M2CoreTests.swift](../ios/TrainLogTests/M2CoreTests.swift)

## 下一步计划

- [ ] **验证 M2-2 CI**：推送 M2-2 至 GitHub，确认 `macos-15` 编译与全部单元测试（M1 + M2）绿勾通过。
- [ ] **M2-3**：实现饮食热量页（含身体档案/增肌减脂维持切换 + AI 文字/拍照识热量 + 手动录入）、AI 训练随手记草稿确认页与 AI 服务商配置页，并再次通过免费 CI。
- [ ] **联合验收 M1 + M2**：租 1–2 小时云 Mac 在 Xcode 模拟器一次性验收 M1 + M2 完整界面，验收完成后将仓库切回 Private。
