# M1 iPhone 训练与 AirPods 播报

训练支持 iOS 17 及以上，使用 SwiftUI、SwiftData 和 AVFoundation。原型中的三标签与深色方案已由 [M4 界面规范](m4-spec.md)更新。本文保留训练模型、逐组操作和统计约定。

## 1. 导航

- 「主页」可继续当前训练、空白开练、用 AI 整理训练或调整播报设置。
- 「计划」提供模板新建、编辑、复制、删除、场景模板库和按日开练。初次安装不主动写示例训练。
- 「记录」展示已完成的训练，详情提供逐组修正和确认删除。「自己」也能调整播报方式。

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
- **随时增删组**：每个动作底部“+ 加一组”（默认继承上一组的类型、重量与次数）；删除组时确认。
- **实时改数据**：重量支持小数（如 `62.5`），次数为非负整数，缺失允许留空（`nil`），不强行填 0。
- **动态改动作**：训练中支持“+ 添加动作”、修改/替换动作名、删除动作（二次确认）。
- **组间休息倒计时**：勾选完成某组时，若该动作 `defaultRestSeconds > 0` 且后面仍有未完成组，自动触发悬浮倒计时条；支持 `+15s`、`-15s`、`跳过`。

### 3.3 AirPods 音频闪避与语音播报
- **播报方式**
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
  - 同步展示 `正式组数` 与 `热身组数`。
- **模板回写**：
  - 仅当 `templateId` 存在且对应原模板仍存在、且本次训练的动作/组结构/重量次数与原模板存在差异时，在结束确认弹窗中显示开关：**“将本次调整同步更新到模板《xxx》”**。
  - 回写开关默认关闭。用户主动勾选后，先按完整安排更新模板，再根据选择从历史移除未完成组。保存失败可重试。

## 4. 验收方式

使用 [WorkoutEngineTests](../ios/TrainLogTests/WorkoutEngineTests.swift) 和 [WatchReliabilityTests](../ios/TrainLogTests/WatchReliabilityTests.swift) 检查深拷贝、组别、容量、回写和重复完练。按[真机指南](testflight-setup.md)验证耳机切换、音乐恢复与锁屏倒计时。
