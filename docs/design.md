# 训练随手记：原生 iOS / watchOS 总体架构设计

日期：2026-12-09。路线：原生 SwiftUI（iOS + watchOS）+ AirPods 语音交互 + 可插拔 AI 引擎。开发方式：Windows 规划与编码 + Git 同步 + 远程 macOS / Xcode 编译与真机部署。

## 1. 产品定位与核心差异化

针对现有健身 App（如 Msats）在力量训练中的两处典型痛点——**模板配置不够细（缺少热身组等组类型）**与**运动中难以动态调整**，本应用以“练前灵活模板 + 练中随时可调 + AirPods/Watch 低摩擦互动 + AI 降摩擦记录”为核心，覆盖训练与饮食热量闭环。

## 2. 四层总体架构

```text
┌───────────────────────────────────────────────────────────┐
│ 1. 多端交互层                                              │
│   • iPhone 主端 (SwiftUI)：模板管理、训练执行、饮食、复盘    │
│   • Apple Watch 伴随端 (watchOS)：热身/正式组、表冠调重     │
│   • AirPods 交互 (AVFoundation)：压低音乐播报、语音录入     │
├───────────────────────────────────────────────────────────┤
│ 2. 核心业务层                                              │
│   • 训练模板：动作库、组类型(热身/正式/递减/力竭)、休息时长  │
│   • 实时训练：从模板深拷贝独立 Session，练中任意增删改       │
│   • 饮食热量：文字/拍照估算热量与三大营养素，每日汇总        │
│   • 历史复盘：训练记录、正式容量统计(剔除热身组)、模板回写   │
├───────────────────────────────────────────────────────────┤
│ 3. AI 能力层 (可插拔 AIProvider)                           │
│   • 主力引擎：OpenAI 兼容云端 API (千问/豆包/硅基流动/GPT)   │
│   • 预留接口：LocalAIProvider (国行端侧模型后续接入位)       │
│   • 统一约束：结构化 JSON 输出 + 校验 + 人工确认后再入库     │
├───────────────────────────────────────────────────────────┤
│ 4. 数据与系统底座                                          │
│   • SwiftData：iPhone 本地主库                             │
│   • WatchConnectivity：iPhone ↔ Apple Watch 实时双向同步    │
│   • HealthKit：心率、训练消耗、膳食热量读写                  │
│   • Keychain：安全存储用户个人 API Key                      │
└───────────────────────────────────────────────────────────┘
```

## 3. 核心数据模型

底层以 5 个核心实体支撑全部业务，保证模板、实时执行、手表同步与 AI 解析共用同一套语义：

1. **WorkoutTemplate（训练模板）**
   - `id`, `name`, `muscleGroups`, `exercises: [TemplateExercise]`, `notes`, `updatedAt`
2. **WorkoutSession（单次训练实例）**
   - `id`, `templateId?`, `startedAt`, `endedAt?`, `status`（进行中 / 已完成）, `exercises: [ExerciseEntry]`, `notes`, `sourceText?`
   - **解耦原则**：每次开练从 `WorkoutTemplate` 深拷贝生成独立 `WorkoutSession`。训练中增删组、切换热身/正式组、改重量次数、临时换动作均只改当前 Session；结束后若存在差异，提示用户是否**回写更新原模板**。
3. **ExerciseEntry（动作条目）**
   - `id`, `name`, `order`, `defaultRestSeconds`, `sets: [SetEntry]`, `notes`
4. **SetEntry（单组数据）**
   - `id`, `order`, `type: SetType`（`warmup` 热身 / `working` 正式 / `dropset` 递减 / `failure` 力竭）, `weightKg: Double?`, `reps: Int?`, `restSeconds: Int?`, `isCompleted: Bool`, `completedAt?`
   - **统计口径**：每组独立记录，不用统一次数覆盖；计算正式训练容量与估算 1RM 时默认剔除 `warmup` 组。
5. **MealEntry（饮食条目）**
   - `id`, `loggedAt`, `mealType`（早/午/晚/加餐）, `items: [FoodItem]`, `totalKcal`, `proteinG?`, `carbsG?`, `fatG?`, `rawInput?`, `photoRef?`

## 4. 关键子系统设计

### 4.1 AirPods 音频与语音交互
- 组间休息倒计时结束（或最后 5 秒）时，通过 `AVAudioSession`（`.playback` + `.duckOthers`）自动压低背景音乐音量，使用 `AVSpeechSynthesizer` 播报下一组动作与目标重量次数。
- M2 阶段结合语音听写与 AI 解析，支持在练中通过 AirPods 口述微调记录。

### 4.2 Apple Watch 伴随端（M3）
- 采用独立 watchOS 伴随端 + `HKWorkoutSession` 记录心率与热量，避免受限于原生 `WorkoutKit` 对力量训练热身组与动态改组的约束。
- 通过 `WatchConnectivity` 与 iPhone 实时同步当前 Session；手表界面聚焦高频操作：区分热身/正式组、数码表冠快调重量/次数、一键完成并启动震动倒计时、一键临时加组。

### 4.3 可插拔 AI 引擎（M2）
- 统一定义 `AIProvider` 协议，接收标准上下文并输出待校验的结构化草稿（训练整理草稿 / 饮食热量草稿）。
- **OpenAICompatibleProvider（主力）**：用户自备 API Key（BYOK），配置 Base URL、Key、文本模型与视觉模型，兼容通义千问、豆包火山方舟、硅基流动、OpenAI、DeepSeek 等。
- **LocalAIProvider（预留）**：保留端侧模型协议插槽，待国行 iPhone 端侧模型可用或引入本地小模型时无痛接入。
- **数据校验底线**：保留原文，缺失值不编造，所有 AI 解析结果必须经用户确认后才写入正式记录。

## 5. 安全、权限与平台边界

- API Key 仅存系统 Keychain，不写入源码、日志、配置文件或 Git 历史。
- HealthKit、麦克风/语音识别、相机/相册权限按模块按需申请，并说明用途。
- 最低系统版本（暂定 iOS 17+ / watchOS 10+，以支持 SwiftData）待核对远程 Mac 的 Xcode 与 SDK 版本后最终确认。
- 所有 iOS / watchOS 编译、模拟器运行、签名和真机验收均在远程 Mac / Xcode 完成；Windows 仅用于文档与源码编写。
