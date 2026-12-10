# M3 详细规格：Apple Watch 伴随端、HealthKit 闭环与首页多卡片升级

日期：2026-12-10。对应阶段：`M3-1`。目标平台：**iOS 17.0+ / watchOS 10.0+**（纯苹果原生框架：`SwiftUI`、`SwiftData`、`WatchConnectivity`、`HealthKit`，零第三方依赖）。

## 1. 首页多卡片仪表盘升级（Liquid Glass Bento Grid）

将 `HomeWorkoutView` 从单一纵向列表升级为多卡片仪表盘布局（延续浅色液态玻璃风）：
- **顶部双列数据卡片（2-Column Bento Grid）**：
  - **左卡（今日饮食热量）**：显示今日剩余/超标大卡、当前模式标签（减脂/维持/增肌），点击直达「饮食」Tab。
  - **右卡（本周训练与今日容量）**：显示本周已完成训练次数、今日正式容量或运动消耗，点击直达「历史」Tab。
- **进行中横幅**：存在未结束训练时置顶高亮，一键继续。
- **中部双列快捷操作卡片**：并排展示「空白自由开练」与「AI 随手记训练」。
- **底部模板卡片区**：展示常用训练模板（含正式/热身组数标签与一键开练）。

## 2. Apple Watch 伴随端（`TrainLogWatch`）

采用独立 watchOS 伴随端（不依赖受限的原生 `WorkoutKit` 模板推送），与 iPhone 共用 `ios/Shared/WatchSyncModels.swift` 数据协议。

### 2.1 手表端高频界面（小屏极简操作）
- **未开练态**：显示 iPhone 同步过来的模板列表，一键在手表开练，或显示“等待 iPhone 同步进行中的训练”。
- **训练执行态**：
  - 顶部状态栏：实时心率（BPM）+ 组类型彩色徽标（`热身` 琥珀橙 / `正式` 科技蓝 / `递减` 紫 / `力竭` 红）。
  - 中部核心区：动作名、当前组序号、大字号等宽重量与次数；支持**旋转数码表冠（Digital Crown）**快调重量（±2.5 kg）或切换调次数（±1）。
  - 底部操作区：大号主按钮 **「完成本组」** + 快捷 **「+ 加一组」** / **「切换热身/正式」**。
- **组间休息倒计时**：完成本组后自动弹出倒计时视图，结束时触发手表触感震动（`WKInterfaceDevice.current().play(.notification)`）并提示下一组动作与目标。

### 2.2 手机 ↔ 手表实时双向同步（`WatchConnectivity`）
- 共享轻量 `WatchSyncSnapshot`（Codable JSON）：
  - `sessionId`、`title`、`startedAt`、`exercises`（含每组 `SetType` / `weightKg` / `reps` / `isCompleted`）、`restEndDate`、`updatedAt`。
- 同步策略：
  - 前台可达时用 `sendMessage` 实时双向同步；
  - 后台/离线时用 `updateApplicationContext` 保底，重连后按 `updatedAt` 合并，不丢数据。

## 3. HealthKit 完整闭环（iPhone + Apple Watch）

- **Apple Watch 端（`HKWorkoutSession` + `HKLiveWorkoutBuilder`）**：
  - 开练时启动 `.traditionalStrengthTraining` 力量训练会话，实时采集心率（`heartRate`）与活动消耗（`activeEnergyBurned`），结束后正式写入苹果健康。
- **iPhone 端（`HealthKitService`）**：
  - **读取当日真实活动热量**：在「饮食」页优先使用 HealthKit 当日真实活动消耗作为运动加成；若未授权或无手表数据，自动优雅回退到 M2 的 `NutritionCalculator` 训练估算，绝不报错或归零。
  - **写入膳食能量**：保存饮食记录时，若用户已授权 HealthKit，自动同步写入 `dietaryEnergyConsumed`（kcal）。
- **权限与安全**：所有 HealthKit 读写均在用户点击“连接苹果健康”后按需请求，并在 Info.plist 中提供清晰的中文权限用途说明。

## 4. M3 子阶段拆分与验收标准

| 子阶段 | 交付内容 | 核验方式 |
| :--- | :--- | :--- |
| **M3-1**（本阶段） | 本规格文档 + CI 路径过滤优化（防改文档消耗私有库 macOS 分钟数） | 文档审阅确认 |
| **M3-2** | 首页多卡片仪表盘升级 + `Shared/WatchSyncModels.swift` + `WatchConnectivity` 同步服务 + `HealthKitService` + 单元测试 | GitHub Actions macOS CI 绿勾 |
| **M3-3** | `project.yml` 新增 `TrainLogWatch` watchOS Target + 手表完整 SwiftUI 界面（心率/热身正式组/表冠调重/震动倒计时）+ CI 双端编译验收 | GitHub Actions iOS + watchOS 双端绿勾，随后租云 Mac 联合验收 |
