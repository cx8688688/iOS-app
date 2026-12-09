# M2 详细规格：可插拔 AI 引擎与饮食热量记录

日期：2026-12-09。对应阶段：`M2-1`。目标平台延续 **iOS 17.0+**（纯苹果原生框架：`SwiftUI`、`SwiftData`、`Security`、`PhotosUI`，零第三方依赖）。

## 1. 导航与界面扩展（底部 4 Tab）

在 M1 的 3 Tab 基础上新增「饮食」Tab：
1. **训练**：保留 M1 模板开练与空白开练，新增 **“AI 随手记训练”** 入口（文字或键盘听写 → AI 整理为含热身/正式组的草稿 → 人工微调确认保存为已完成历史记录）。
2. **模板**：保持 M1 不变。
3. **饮食（新增）**：
   - 顶部浮起玻璃汇总卡（借鉴 Msats 风格）：展示 **今日最多建议摄入大卡**、已摄入大卡、剩余可摄入（或超标）大卡，以及热量构成明细（基础日常消耗 + 今日运动加成 ± 目标模式调整）；三大营养素作为辅助参考。
   - **目标模式与身体档案**：用户填写性别、年龄、身高、体重、日常活动水平，并自由切换 **减脂（默认 -400 kcal）/ 维持体重（0 kcal）/ 增肌（默认 +300 kcal）** 模式（支持微调偏移量），结合当日实际训练消耗自动计算每日最多建议摄入热量。
   - 主操作区：**“AI 识别热量（文字 / 拍照）”** 与 **“手动记录”**（无 AI 配置也能正常记录）。
   - 列表区：按日期查看当日各餐次（早/午/晚/加餐）明细，点击可编辑或确认删除。
4. **历史**：保持 M1 训练历史复盘不变。

## 2. 可插拔 AI 引擎设计

### 2.1 统一协议 `AIProvider`
- 统一暴露两个业务能力：
  - `parseWorkout(text: String, referenceDate: Date) async throws -> WorkoutDraft`
  - `estimateMeal(text: String?, imageJPEGData: Data?) async throws -> MealDraft`
- **主力实现：`OpenAICompatibleProvider`**
  - 统一对接标准 OpenAI Chat Completions 协议（`/chat/completions`），内置一键预设：
    - 硅基流动（`https://api.siliconflow.cn/v1`）
    - 通义千问 DashScope（`https://dashscope.aliyuncs.com/compatible-mode/v1`）
    - 豆包火山方舟（`https://ark.cn-beijing.volces.com/api/v3`）
    - DeepSeek（`https://api.deepseek.com/v1`）
    - OpenAI / ChatGPT（`https://api.openai.com/v1`）
    - 自定义 Base URL
  - 支持分别配置 **文本模型 ID**（用于训练整理与文字估热量）与 **视觉模型 ID**（可选，用于拍照估热量；未填时仅开放文字估算并给出明确提示）。
  - 请求超时 60 秒，无自动静默重试，清晰区分：未配置 Key、认证失败（401）、限流（429）、超时与非法 JSON 输出。
- **预留实现：`LocalAIProvider`**
  - 实现同一 `AIProvider` 协议，当前返回明确不可用提示（国行端侧模型暂未开放）；未来系统端侧能力可用时零改动业务层即可接入。

### 2.2 凭据与隐私安全
- API Key **仅存于 iOS 系统 Keychain（`Security.framework`）**，不写入 `UserDefaults`、SwiftData、源码或日志。
- 图片仅在用户明确选择/拍摄后压缩为低体积 JPEG 并在本次请求发送，不自动上传相册或无关记录。

## 3. AI 严格校验与人工确认底线

延续既定规则（参考 `shortcuts/training-ai-v1/prompt.txt` 与 `AGENT.md`）：
- **训练草稿（`WorkoutDraft`）**：
  - 结构：`{title, exercises: [{name, notes, sets: [{type, weight_kg, reps}]}], notes, uncertainties}`。
  - 校验：拒绝空动作列表；重量必须为 `nil` 或非负有限数；次数必须为 `nil` 或非负整数；保留每组差异（如 8/8/6）与热身/正式组区分；绝不编造缺失数据。
  - 保留原始输入文本，用户可在预览页自由增删改后再确认写入 `WorkoutSession(status: .completed)`。
- **饮食草稿（`MealDraft`）**：
  - 结构：`{meal_type, items: [{name, portion, kcal, protein_g, carbs_g, fat_g}], notes, uncertainties}`。
  - 校验：拒绝空食物列表；热量与三大营养素均为非负有限数。
  - 必须经用户预览微调后才写入 `MealEntry`。

## 4. SwiftData 饮食模型

- **`MealType: String, Codable, CaseIterable`**：`breakfast`（早餐）、`lunch`（午餐）、`dinner`（晚餐）、`snack`（加餐）
- **`MealEntry`**：
  - `id: UUID`, `loggedAt: Date`, `mealTypeRaw: String`, `notes: String`, `rawInput: String`, `totalKcal: Double`, `proteinG: Double`, `carbsG: Double`, `fatG: Double`
  - `items: [FoodItem]`（cascade）
- **`FoodItem`**：
  - `id: UUID`, `order: Int`, `name: String`, `portion: String`, `kcal: Double`, `proteinG: Double?`, `carbsG: Double?`, `fatG: Double?`
- **`BodyProfile`（个人身体档案与目标模式，存 `UserDefaults`）**：
  - `sex`（男/女）、`age`、`heightCm`、`weightKg`、`activityLevel`（久坐/轻度/中度/高度）、`dietGoal`（减脂/维持/增肌）、`customDeltaKcal`（可选微调）。
  - 使用 Mifflin-St Jeor 公式计算 BMR 与日常 TDEE，叠加当日已完成训练的估算消耗，再按增肌/减脂/维持模式算出每日最多建议摄入大卡（含安全下限 1200 kcal 保护）。
- *注：HealthKit 膳食与心率统一放到 M3 与 Apple Watch `HKWorkoutSession` 一起开启 Entitlements，避免 M2 阶段引入签名配置复杂度。*

## 5. M2 子阶段拆分与验收标准

| 子阶段 | 交付内容 | 核验方式 |
| :--- | :--- | :--- |
| **M2-1**（本阶段） | 本规格文档（AI 引擎协议、Keychain 安全策略、饮食数据模型与 4 Tab 交互） | 文档审阅确认 |
| **M2-2** | `MealModels.swift`、`KeychainService.swift`、`AIProvider`（含 OpenAI 兼容实现 + 端侧占位）、`AIDraftParser.swift` 及完整 `AIDraftParserTests.swift` 单元测试 | 代码审阅 + GitHub Actions macOS CI 绿勾 |
| **M2-3** | AI 配置页、AI 训练随手记草稿确认页、饮食热量主页面（含 AI 文字/拍照估算与手动录入）并合并至 `RootTabView` | GitHub Actions macOS CI 绿勾，随后租云 Mac 联合验收 M1 + M2 |
