# M1 详细规格：iPhone 核心训练闭环与 AirPods 播报

日期：2026-12-09。对应阶段：`M1-1`。最低目标平台暂定 **iOS 17.0+**（SwiftUI + SwiftData + AVFoundation），待远程 Mac 核对 Xcode 版本后确认。

## 1. 信息架构与导航

底部采用 3 Tab 结构：

1. **训练（首页）**
   - 若存在进行中的 `WorkoutSession`，顶部置顶“继续当前训练”状态栏。
   - 展示常用模板卡片，一键“开始训练”；底部提供“空白自由开练”入口。
   - 右上角提供轻量设置入口（AirPods 语音播报开关与触发条件）。
2. **模板**
   - 列表展示全部训练模板（名称、动作数、预计正式组/热身组数）。
   - 支持新建、编辑、复制、删除模板；空状态时提供“新建模板”和“载入示例模板（推/拉/腿）”按钮，不强行写入假数据。
3. **历史**
   - 按完成日期倒序展示所有已完成 `WorkoutSession`（初始为空，无伪造记录）。
   - 列表项显示：日期、标题、时长、正式组数（附热身组数）、正式训练容量（kg）。
   - 点击进入详情页，支持查看逐组明细、事后编辑修正、确认删除。

## 2. SwiftData 核心数据模型

为规避 SwiftData 关系数组无序问题，所有子实体均显式维护 `order: Int`，父子关系统一使用 `.cascade` 级联删除。

### 2.1 枚举定义
- `SetType: String, Codable, CaseIterable`
  - `warmup`：热身组（徽标 `热`，默认不计入正式容量）
  - `working`：正式组（徽标 `正`）
  - `dropset`：递减组（徽标 `减`）
  - `failure`：力竭组（徽标 `竭`）
- `SessionStatus: String, Codable`
  - `inProgress`、`completed`

### 2.2 模板实体
- **`WorkoutTemplate`**
  - `id: UUID`, `name: String`, `notes: String`, `createdAt: Date`, `updatedAt: Date`
  - `exercises: [TemplateExercise]`（cascade）
- **`TemplateExercise`**
  - `id: UUID`, `order: Int`, `name: String`, `defaultRestSeconds: Int`（默认 90）, `notes: String`
  - `sets: [TemplateSet]`（cascade）
- **`TemplateSet`**
  - `id: UUID`, `order: Int`, `typeRaw: String`（映射 `SetType`）, `targetWeightKg: Double?`, `targetReps: Int?`

### 2.3 执行与历史实体
- **`WorkoutSession`**
  - `id: UUID`, `templateId: UUID?`, `title: String`, `startedAt: Date`, `endedAt: Date?`, `statusRaw: String`, `notes: String`
  - `exercises: [ExerciseEntry]`（cascade）
- **`ExerciseEntry`**
  - `id: UUID`, `order: Int`, `name: String`, `defaultRestSeconds: Int`, `notes: String`
  - `sets: [SetEntry]`（cascade）
- **`SetEntry`**
  - `id: UUID`, `order: Int`, `typeRaw: String`, `weightKg: Double?`, `reps: Int?`, `restSeconds: Int?`, `isCompleted: Bool`, `completedAt: Date?`

## 3. 核心业务与交互规则

### 3.1 模板 → 实时训练深拷贝
- 从模板开练时，完整深拷贝所有动作与组为新的 `WorkoutSession(status: .inProgress)`，仅保留 `templateId` 用于练后差异比对。
- 同一时刻仅允许存在 1 个进行中的训练（若已有进行中训练，提示“继续”或“先结束当前训练”）。

### 3.2 练中动态调整（核心体验）
- **切换组类型**：点击单组左侧徽标（热/正/减/竭），可直接切换该组类型。
- **随时增删组**：每个动作底部“+ 加一组”（默认继承上一组的类型、重量与次数）；左滑删除任意组。
- **实时改数据**：重量支持小数（如 `62.5`），次数为非负整数，缺失允许留空（`nil`），不强行填 0。
- **动态改动作**：训练中支持“+ 添加动作”、修改/替换动作名、删除动作（二次确认）。
- **组间休息倒计时**：勾选完成某组时，若该动作 `defaultRestSeconds > 0` 且后面仍有未完成组，自动触发悬浮倒计时条；支持 `+15s`、`-15s`、`跳过`。

### 3.3 AirPods 音频闪避与语音播报
- **防社死策略（关键细节）**：设置提供播报模式选项：
  - `仅连接耳机时播报`（默认：检测当前 `AVAudioSession` 音频输出路由包含蓝牙/耳机，如 AirPods）
  - `始终播报`
  - `关闭播报`
- **播报时机**：
  - 倒计时剩 5 秒：短提示“还有 5 秒”（可在设置开关）。
  - 倒计时归零：播报下一组信息，例如：`休息结束，下一组，杠铃卧推，正式组，60 公斤，8 次`（重量或次数为空时自动省略对应片段）。
- **音频闪避（Audio Ducking）**：播报前激活 `AVAudioSession`（`.playback` + `.duckOthers`）自动压低背景音乐；`AVSpeechSynthesizerDelegate.didFinish` 回调中释放激活并传 `.notifyOthersOnDeactivation` 恢复音乐原音量。

### 3.4 结束训练、容量口径与模板回写
- **未完成组处理**：点击“结束训练”时，若存在未勾选完成的组，总结页明确提示数量，并仅将已完成的组计入有效记录（或允许用户在总结页选择“丢弃未完成组”）。
- **正式容量统计口径**：
  - `workingVolumeKg` = 所有 `isCompleted == true` 且 `type != .warmup` 且重量、次数均非空的 `weightKg * Double(reps)` 之和。
  - 同步展示 `正式组数` 与 `热身组数`，避免热身组污染训练容量。
- **模板回写**：
  - 仅当 `templateId` 存在且对应原模板仍存在、且本次训练的动作/组结构/重量次数与原模板存在差异时，在结束确认弹窗中显示开关：**“将本次调整同步更新到模板《xxx》”**。
  - 开关**默认关闭**，防止临时换器械误改长期模板；用户开启确认后才回写覆盖原模板。

## 4. 视觉与 UI 风格规范（借鉴 Msats）

参考 Msats 的现代深色机能风与通透卡片层次，在 `AppTheme.swift` 中统一视觉语言：
- **深色沉浸底色**：纯黑/深炭灰主背景，适应健身房光线并降低 OLED 功耗，确保数字与状态一眼可读。
- **浮起玻璃卡片**：动作块与汇总块采用圆角浮起卡片（半透明深灰底 + 极细高亮描边），组间休息倒计时采用 `.ultraThinMaterial` 悬浮毛玻璃胶囊条。
- **高对比语义色**：
  - 主操作/完成态：活力绿（`#30D158`）
  - 热身组（`warmup`）：琥珀橙（视觉上立刻与正式组区分）
  - 正式组（`working`）：科技蓝
  - 递减组（`dropset`）：活力紫
  - 力竭组（`failure`）：警示红
- **等宽数字排版**：重量、次数、容量与倒计时统一使用 `.monospacedDigit()` 大字号加粗排版，倒计时跳动不抖动。

## 5. M1 子阶段拆分与验收标准

| 子阶段 | 交付内容 | 核验方式 |
| :--- | :--- | :--- |
| **M1-1**（本阶段） | 本规格文档（页面流、SwiftData 字段、动态调整与播报规则） | 文档审阅确认 |
| **M1-2** | `ios/` 工程骨架（含 `project.yml`）+ SwiftData 模型 + 模板深拷贝/回写/容量计算服务 + AirPods 播报服务 + XCTest 单元测试 | 代码结构与逻辑审阅 |
| **M1-3** | SwiftUI 全部 M1 界面（训练首页、模板编辑、实时训练执行、历史复盘、设置）与串联 | 完成代码静态核查后，租赁云 Mac 在 Xcode 模拟器编译验收 |
