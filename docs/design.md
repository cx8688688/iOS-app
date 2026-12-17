# Vigor 架构与数据流

项目由一个 iPhone 主应用和一个 Apple Watch 伴随应用组成。iPhone 持有 SwiftData 记录，手表缓存训练，AI 提供待核对的结果。当前验证状态统一见[进度](progress.md)。

## 主要入口与职责

| 层次 | 负责的代码 | 输入与输出 |
| --- | --- | --- |
| 交互 | [RootTabView](../ios/TrainLog/Views/RootTabView.swift) 与 [Views](../ios/TrainLog/Views) | 主页、计划、记录、自己四个入口。视图持有可取消的表单，提交时交给服务层 |
| 数据 | [TrainLogApp](../ios/TrainLog/TrainLogApp.swift)、[Models](../ios/TrainLog/Models)、[RecordStore](../ios/TrainLog/Services/RecordStore.swift) | 管理 SwiftData 对象及其关联。提交前校验，已有未保存更改先单独保存，当前事务失败时回滚并保留表单 |
| AI | [AIProvider](../ios/TrainLog/Services/AIProvider.swift)、[OpenAICompatibleProvider](../ios/TrainLog/Services/OpenAICompatibleProvider.swift)、[AIDraftParser](../ios/TrainLog/Services/AIDraftParser.swift) | 只接收当前任务所需输入，返回草稿或单独的文字答复。[本机生成](../ios/TrainLog/Services/LocalAIProvider.swift)按系统能力处理用户确认的文字和图片，不能自动切换云端 |
| 本机分析 | [HealthKitService](../ios/TrainLog/Services/HealthKitService.swift)、[NutritionCalculator](../ios/TrainLog/Services/NutritionCalculator.swift)、[PersonalAssessmentEngine](../ios/TrainLog/Services/PersonalAssessmentEngine.swift) | 获取系统中可读的样本，按日期汇总，生成热量估值和本机训练参考 |
| 训练和设备 | [WorkoutEngine](../ios/TrainLog/Services/WorkoutEngine.swift)、[WatchSyncManager](../ios/TrainLog/Services/WatchSyncManager.swift)、[WatchWorkoutManager](../ios/TrainLogWatch/WatchWorkoutManager.swift) | 模板复制、逐组修改、按 UUID 合并、完练回执和重试 |

## 云端边界

除设置中的[固定内容测试](m2-spec.md#入口和配置)外，所有 AI 生成任务都经 [AIRequestButton](../ios/TrainLog/Views/Components/AIRequestButton.swift) 预览、确认。Apple 智能通过系统本机模型逐次处理，不访问第三方服务。用户选择云端时，请求还包含所选模型、任务指令和协议所需的认证信息。连接使用 HTTPS，禁用自动重定向，按规范化接口地址从 Keychain 取 Key。错误展示不回显原始服务端响应。用户自行决定发送什么文字和图片，服务商仍能看到这些内容。

| 功能 | 用户确认发送的内容 | 留在本机的内容 |
| --- | --- | --- |
| 周计划 | 每周天数、场景、选择的目标和补充要求 | 身体档案、健康摘要、历史记录、评分 |
| 减重向导 | 训练条件、周期和运动基础。饮食建议单独发送训练天数及填写的饮食习惯 | 当前体重、目标体重、本机估计的热量差和预算 |
| 识别饮食或导入计划图片 | 当前描述和用户确认的缩小版 JPEG | 相册其他项目、原图和原始元数据 |
| 训练随手记、制作单个模板 | 确认的文字，包括用户选择保留的听写文本 | 原始音频不发给配置的 AI。系统听写有独立的权限与处理流程 |
| 今日状态或身体年龄页提问 | 用户在问题框内输入的文字 | 上方健康读数、睡眠、静息心率和本地计算结果 |

用户自行把个人信息写入问题或拍入画面时，服务商同样会收到这些内容。图片经 [AIImagePreparation](../ios/TrainLog/Services/AIImagePreparation.swift) 纠正方向、缩小并重新编码。相机和相册的识别输入不保存到 SwiftData。手表协议传训练字段，不带苹果健康的心率或能量样本。

## 数据关系和失败处理

- 主页和今日状态共用[身心记录入口](../ios/TrainLog/Views/WellbeingShortcuts.swift)。[本机记录](../ios/TrainLog/Services/WellbeingStore.swift)按公历年月日保存自评、旧版体能评估与生活方式记录，在应用支持目录内启用[完整文件保护](https://developer.apple.com/documentation/foundation/nsdata/writingoptions/completefileprotection)，每次保存都标记目录[排除备份](https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup)。系统最终决定备份和恢复行为。先校验再原子写入，成功后才更新界面。读取失败或版本不兼容时禁止覆盖，原有 SwiftData 库仍可使用。
- [自评趋势](../ios/TrainLog/Models/Wellbeing.swift)按需查询已授权的睡眠区间，仅在内存中与训练日期对照。[生活方式统计](../ios/TrainLog/Services/LifestyleSummary.swift)在内存中处理授权数据，按指标填入[可编辑草稿](../ios/TrainLog/Services/FitnessAge.swift)。[生活方式参考年龄](../ios/TrainLog/Services/LifestyleAge.swift)仅在用户确认时保存计算版本、档案快照、指标值和来源。首次保存新评估时本机文件从 v1 升至 v2，旧版心肺记录与自评原样保留。苹果健康原始样本不写入该文件。自评与评估均不进入 AI 请求、手表消息或苹果健康写入。[方法与限制](m3-spec.md#身体年龄)按数据来源分别列出。

- 启动时 [RecordStore.open](../ios/TrainLog/Services/RecordStore.swift) 先准备本机存储目录，再打开已有 SwiftData 数据库。打开失败时显示错误代码和重试按钮，保留原文件。成功后才进入四个标签页。
- `WeeklyPlan` 包含七个 `WeeklyPlanItem`。每个训练日通过 `templateId` 指向独立的 `WorkoutTemplate`。更换计划先确认，按星期原位更新已有日程，保留旧模板和历史。删除模板时解除日程引用。来源和饮食建议使用可选字段，旧版数据升级需要实机复核。
- `WorkoutTemplate → TemplateExercise → TemplateSet` 表示计划。`WorkoutSession → ExerciseEntry → SetEntry` 表示实际执行。开练时复制，已完成的非热身组才计入正式容量。模板回写需勾选，先保留本次调整的完整安排，再按选择从历史移除未完成组。
- `MealEntry → FoodItem` 记录一餐和逐项营养。缺少的单项营养素保持空值。用户确认后先保存本机记录，再按授权写入苹果健康的膳食能量。写入使用餐食 UUID 和版本，失败时保留已保存的餐食。删除本地餐食不会自动删除健康 App 中的数据。
- 身体档案与非敏感配置项使用本机 `UserDefaults`，密钥只存 Keychain。手表在本地保留当前训练和待回传的训练快照。正在编辑的表单存在页面状态中，退出 App 或强制终止前请先保存。
- AI 只是草稿来源。手动录入、模板和周计划共用保存校验。用户取消、JSON 无效、字段冲突或数值异常时不发布新记录。请求不自动重试。

## 热量计算和健康参考

主页、记录、饮食和今日状态按本地日期各取一次餐食与预算汇总，餐数、饮食明细和摄入总量来自同一组记录。页面内的周历与训练图表复用当次统计结果。健康页的 AI 提问框单独持有输入，不读取健康样本与预算。回到前台或发生[重要时间变更](https://developer.apple.com/documentation/uikit/uiapplication/significanttimechangenotification)时更新当天日期。历史活动样本只用于查询时的本地自然日。未确认档案和未成年人只展示实际录入的摄入量。近 30 天体重样本仅作对照，不覆盖用户的身体档案。

1. 按档案估算静息消耗 B，日常总消耗 D 为 B 乘日常活动系数，二者取整。已经包含的日常活动为 `max(0, D - B)`。
2. 当天有有效的[活动能量](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/activeenergyburned) A 时，额外活动为 `max(0, round(A) - max(0, D - B))`。有记录的 0 也走这条路径。无数据、非有限值或负数才回退到当天已完成训练估算，不叠加两种来源。
3. 参考目标为 `max(1200, D + 额外活动 + 目标调整)`，余额为参考目标减当天摄入。程序将 1200 作为计算下限，不能据此判断个人营养需要。估算受活动系数、运动记录完整度、食物份量影响。
4. 示例取 B = 1674、D = 2009、维持目标、已摄入 300。苹果健康记录 500 时，补计 165，目标 2174，余额 1874。即使训练估算为 315 也不再相加。若没有健康记录则补计 315，余额 2024。
5. 没有餐食和有一条 0 千卡记录分开显示。恰好达到目标时显示持平，超过目标时进度条停在终点，百分比仍按实际摄入计算。

睡眠按前一日 18 时至今日中午的已睡区间计算，裁剪到当前时间并合并重叠段。前七个完整自然日的均值只计算有记录的日期。在[今日状态](../ios/TrainLog/Views/AssessmentDetailSheet.swift)切换活动热量和静息心率，点击日期查看数值。柱高按当前指标的七日峰值缩放，横线表示缺失，数值 0 单独标出。

权限请求完成与某个指标可读是两件事，详见 [Apple 的授权说明](https://developer.apple.com/documentation/healthkit/hkhealthstore/requestauthorization%28toshare%3Aread%3Acompletion%3A%29)。缺少睡眠或今日静息心率时不显示参考分。参考分仅按睡眠时长和本周训练次数调整，心率及个人均值供对照，不能用于医学判断。

## 手表、计时与音频

- iPhone 将模板和进行中训练放进同一个最新状态包，手表可达时也发送即时消息。手表进度携带本次编辑编号和改过的组 UUID，避免较早的手机快照覆盖未确认的修改。参见 [Watch Connectivity 的传输方式](https://developer.apple.com/documentation/watchconnectivity/transferring-data-with-watch-connectivity)。
- 手表完练时先保存待传记录，后台排队传输，连接恢复后重试。iPhone 合并同一训练时保留手机已完成的组，补充手表新组及尚未完成的组。另一场手机训练存在时，手表训练可在结束后独立入库。iPhone 只在提交成功后确认，保留最近 64 个结束编号以处理重发。
- 这套合并规则不提供任意双端同时编辑的版本历史。两端都修改同一已完成组时，需核对手机历史。重连、批量回传、杀进程和权限拒绝需按[真机清单](testflight-setup.md)复测。
- 手表结束训练时按 [HealthKit 会话流程](https://developer.apple.com/documentation/healthkit/running-workout-sessions)停止活动，等待 `.stopped`，再结束采集并尝试写入健康 App。健康写入失败有独立提示，Vigor 的逐组记录仍按上述规则回传。
- 休息倒计时按截止时间计算。iPhone 使用系统音频会话和语音合成服务，手表使用本地倒计时和震动。锁屏、耳机切换、音乐压低和恢复效果以实机为准。
