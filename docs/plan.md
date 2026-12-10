# 原生 iOS / watchOS 分阶段研发计划

**目标**：分期交付可长期自用的原生健身与饮食记录 App，先跑通 iPhone 训练核心闭环与 AirPods 播报，再接入可插拔 AI 与饮食热量，最后补齐 Apple Watch 伴随端。

**参考架构**：[design.md](design.md)

## M0：远程 Mac 环境核对与工程初始化

- [ ] 核对远程 Mac 的 macOS 版本、Xcode 版本、可用 iOS / watchOS SDK 与真机签名方案（个人免费证书 7 天重签 vs 付费开发者账号）。
- [ ] 拍板最低系统版本目标（建议 iOS 17+ / watchOS 10+）及目录规范（如 `ios/`）。
- [ ] 在远程 Mac 创建 Xcode 工程并推送初始骨架，验证 Windows 写代码 → Git 推送 → Mac 拉取编译的工作流。

## M1：iPhone 核心训练闭环 + AirPods 语音播报

**目标**：不依赖 AI 也能直接带去健身房稳定使用，解决“模板缺热身组”与“练中不能改”两大痛点。

- [x] 建立 SwiftData 核心模型：`WorkoutTemplate`、`WorkoutSession`、`ExerciseEntry`、`SetEntry`（含 `SetType`）。
- [x] 模板管理页：新建/编辑/复制/删除训练模板，支持配置热身组、正式组、递减组、力竭组与默认组间休息时长。
- [x] 实时训练页：从模板深拷贝启动 `WorkoutSession`，支持练中随时加减组、切换组类型、修改重量/次数、临时换动作、跳过或完成单组。
- [x] 组间休息倒计时与 AirPods 播报：支持 `.duckOthers` 压低音乐并语音提示下一组动作与目标。
- [x] 历史记录与复盘：查看历史训练、统计正式组容量（默认剔除热身组）、练后差异检测与一键回写模板。
- [x] 编写核心逻辑单元测试（模型深拷贝、组类型容量统计、模板回写与播报格式化）。
- [x] 在 GitHub Actions `macos-15` 完成真实 Xcode 编译与 `WorkoutEngineTests` 单元测试验收（`ddb5e46`，一次绿勾通过）。
- [ ] 在云 Mac / 真机完成 M1 界面交互可视化验收。

## M2：可插拔 AI 引擎 + 饮食热量记录

**目标**：用 AI 降低训练补充记录与饮食热量录入摩擦，并结合个人身体档案、当日运动消耗与增肌/减脂/维持模式动态计算每日最多建议摄入大卡。

- [x] 实现 `AIProvider` 协议、`OpenAICompatibleProvider`（兼容千问/豆包/硅基流动/DeepSeek/ChatGPT）及 `LocalAIProvider` 预留占位。
- [x] Keychain 凭据管理与多服务商配置页（Base URL、API Key、文本模型、视觉模型）。
- [x] AI 训练随手记整理与可编辑草稿确认入库。
- [x] 饮食热量模块：`MealEntry` 存储、个人身体档案 + 增肌/减脂/维持模式 + 当日训练消耗联动预算、AI 文字/拍照识热量与手动录入。
- [x] 在 GitHub Actions `macos-15` 通过 M2 完整编译与测试（`6310e44`，绿勾通过）。
- [ ] 在云 Mac 模拟器联合验收 M1 + M2 界面交互。

## M3：Apple Watch 伴随端 + HealthKit 完整闭环 + 体验补强

**目标**：训练中减少掏手机，实现手表抬腕打卡与健康数据闭环，并补齐原生语音录入、多场景模板库与个性化恢复评估。

- [x] 首页升级为浅色液态玻璃多卡片仪表盘（今日热量 / 本周训练 / 今日个性化评估 / 快捷操作 / 模板）。
- [x] 新增原生 `SpeechRecognizerService` 一键语音转文字（接入 AI 制作模板与 AI 随手记训练）。
- [x] 新增多场景内置模板库 `TemplateLibrary`（5 个健身房器械分化 + 3 个居家/徒手模板，均含热身/正式组）。
- [x] 扩展 `HealthKitService` 读取活动热量、睡眠、静息心率、体重并实现 `PersonalAssessmentEngine` 个性化恢复评估（支持离线评估 + AI 深度建议）。
- [x] 新建 `TrainLogWatch` watchOS 10+ 伴随端 Target，接入 `HKWorkoutSession` 心率/消耗、`WatchConnectivity` 双向同步、数码表冠调重与震动倒计时。
- [x] 通过 GitHub Actions `macos-15` iOS + watchOS 双端 CI 编译与全量单元测试（`af62907`，`5m 8s`，一次绿勾通过）。
- [ ] 在云 Mac / 真机完成 M3（浅色液态玻璃多卡片首页 + 语音模板 + 场景模板库 + 个性化评估 + Apple Watch 伴随端）可视化与真机联动验收。
