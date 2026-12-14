# Vigor 真机安装与验收指南

开发者账号激活后，可以先用 Mac 上的 Xcode 直接安装到 iPhone 和配对的 Apple Watch。需要在 Windows 开发后无线安装时，再配置 TestFlight。当前的 [GitHub Actions](../.github/workflows/ios-ci.yml) 只运行无签名测试与构建，无法直接安装到真机。

## 一、先检查签名和工程

1. 在 Mac 检出仓库的 `native/ios-app` 分支，对照[当前进度](progress.md)记录版本。按[工程指南](../ios/README.md)生成并打开 `ios/TrainLog.xcodeproj`，先在空白模拟器运行测试。
2. 在 Xcode 的 Accounts 中登录自己的开发者账号。在 `TrainLog` 和 `TrainLogWatch` 的 Signing & Capabilities 同时选择相同 Team 和自动签名。核对两个 App ID 的可用性、签名描述文件、[HealthKit 能力](https://developer.apple.com/help/account/identifiers/enable-app-capabilities/)以及工程内的 [iPhone](../ios/TrainLog/TrainLog.entitlements) 和 [Watch](../ios/TrainLogWatch/TrainLogWatch.entitlements) 授权文件。
3. [project.yml](../ios/project.yml) 中预设手机 `com.chenghao.trainlog`，手表 `com.chenghao.trainlog.watchkitapp`。能否注册以开发者账号为准。若有冲突，先统一修改两端标识和手表的 `WKCompanionAppBundleIdentifier`，重新生成工程。生成目录中的手动设置可能在下次生成时丢失。升级测试需使用相同应用身份。
4. 私钥、证书、描述文件、账号密码、服务商 Key 均不入库。使用临时 Mac 时不要把长期凭据、设备数据或账号会话留在机器上。

## 二、安装到自己的设备

- **能把设备连接到 Mac 时**，解锁并信任电脑，按照 [Apple 真机运行说明](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)和[开发者模式说明](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)完成配对及授权。选择 `TrainLog` 和自己的 iPhone，点击 Run。再检查配对 Apple Watch 上是否安装 Vigor，必要时选择 `TrainLogWatch` 与配对的手表运行。
- **通过 TestFlight 安装时**，先按第四节上传签名构建并添加内部测试员。iPhone 接受邀请后在 TestFlight 安装，确认手表上的版本也已更新。记录系统版本、机型、App 版本与构建号。
- 第一次运行可先不配置 AI、不连接苹果健康。用虚构的模板和饮食数据走通手工记录。进行旧版升级测试时使用独立的测试数据，保留旧版安装，避免卸载后丢失本地记录。

## 三、真机验收清单

每项记录设备、版本、操作、预期与实际结果。先用虚构内容和不含个人信息的照片，真实服务商请求可能产生费用。反馈时隐藏密钥、原始照片、身份和健康信息。

| 检查 | 操作 | 预期结果 |
| --- | --- | --- |
| 启动和升级 | 空白安装一次，另用有周计划、训练和餐食的旧版覆盖安装 | 空库没有虚构记录。升级保留七天、模板、历史和餐食，旧版通用 Key 需在确认地址后重新输入 |
| 发送边界 | 无 Key 打开周计划，取消发送。配置测试用接口后检查预览，切换接口 | 无 Key 时不能发送，取消不请求。切换地址不串用密钥。计划和健康提问不会附带苹果健康读数、本机评分、预算或历史 |
| 周计划 | 选每周 3 天，填「周三休息」，生成后调换两天，编辑动作、组别和休息，再启用 | 逐一核对七天、训练天数及自然语言要求。替换前有确认，取消保留原计划。重启后从训练日打开对应模板 |
| 减重方案与异常 | 用测试档案尝试只启用本机目标，再分别模拟服务拒绝、无效结果和第二次请求失败 | 本机模式不联网。无效计划不能启用，饮食建议失败仍能核对已生成的训练计划 |
| 记一餐 | 拒绝相机后改选相册，试竖拍、横拍、无网、移除图片与纯文字。估算后选半份，再选一份 | 拍照或选图后先预览。按原估算换算，半份再切回一份可恢复数值，不知道的营养素仍为空。手动方式可独立使用 |
| 保存及删除 | 补记昨天的一餐，快速重复点击保存。分别测试允许及拒绝写膳食能量，删除本机测试记录 | 只入库一次且日期正确。健康写入失败提示本机已保存。删除需确认，已写入健康 App 的记录单独管理 |
| 健康分析 | 拒绝、部分授权、撤回授权后刷新，切换到前台并跨过零点；核对重叠睡眠与七日柱图 | 无记录与记录为 0 可区分。重叠睡眠只计一次，均值只含有记录的日期。缺睡眠或静息心率不评分，健康体重不覆盖档案 |
| 热量预算 | 对照[计算示例](design.md)，切换有样本、零值、无样本三种情况。核对主页、记录、饮食和今日状态 | 日常已计 335、健康活动 500 时补 165。健康活动为 0 时补 0。无样本才采用训练估算。未确认档案和未成年人只看已记录摄入 |
| 摄入显示 | 在独立测试环境关闭健康写入，用已确认的成人测试档案，先记一条 0 千卡饮料，再补至参考目标，最后补 150 千卡 | 有 0 千卡记录时显示餐数。达到目标时显示持平。超过 150 千卡后百分比继续增加，进度条保持满格 |
| 训练与音频 | 补记昨天训练，再做一场今天的训练。改重量、加组并回写模板，分别试跳过休息、锁屏、切耳机、听写取消 | 补记不会增加今天的训练消耗。已完成非热身组计入正式容量，回写需主动勾选。核对播报、音乐恢复和麦克风释放 |
| 手表健康采集 | 分别测试拒绝健康权限、正常完练、锁屏结束和快速开始下一场 | 采集失败时能在手表看到提示，逐组记录仍保留。授权后核对健康 App 中的训练数量和结束时间，下一场不混入上一场心率 |
| 手表重连 | 同步后断连开练，完成几组并结束，重启手表应用后重连。再测手机已有训练、双端改同组 | 旧进度不会覆盖待确认的手表编辑。历史每场只有一条，其他训练不被结束。相同组已在手机完成时保留手机结果，离线记录在收到保存回执后移除 |
| 易用性 | 小屏、大字号、长动作名、多项餐食、VoiceOver、键盘和返回操作 | 主要操作可见可点，日期与数值可读，取消编辑不改原记录，保存失败可继续修改重试 |

### 三组可复测的输入

| 路径 | 示例输入 | 检查重点 |
| --- | --- | --- |
| 计划 → AI 排一周 | 选择居家、每周 3 天，填写「只有一对哑铃，周三休息，每次 30 分钟」 | 核对确认页和实际生成结果。训练天数不对时拒绝启用。器械、周三休息和时长由本人核对，必要时调换日期或编辑动作 |
| 主页 → 记一餐 | 拍一碗面和一个鸡蛋，填写「午餐，面吃了一半，鸡蛋吃完了」 | 核对模型是否已按半份估算，避免对半份再减半。修改其中一种食物时，另一种的热量和营养素应保持原值 |
| 主页 → 今日状态 | 在「单独向 AI 提问」里输入「明天只有半小时，如何安排训练？」 | 未联网也能查看本机数据。提问预览只包含自己输入的问题。先取消，核对没有新答复，确认服务商与费用后再决定是否发送 |

## 四、需要无线更新时再配置 TestFlight

1. 用已验证的手机 Bundle ID 在 App Store Connect [创建 App 记录](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/)，核对名称、主语言、SKU 和角色权限。商店名称可用性需在账号里确认。
2. 按 [Apple SDK 要求](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a)使用 Xcode 26 或更高版本及相应 SDK。检查 `MARKETING_VERSION` 和 `CURRENT_PROJECT_VERSION`，同一版本后续上传增加构建号。工程最低支持 iOS 17 和 watchOS 10。
3. 选择主应用 `TrainLog` 和真机通用目的地，执行 Product → Archive。在 Organizer 核查签名、嵌入的手表端和权限说明。验证通过后，按 [Apple 指南上传构建](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)。
4. 待处理完成，在 TestFlight 创建内部测试组，选择构建并[添加符合条件的 App Store Connect 用户](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/)。账号激活、邀请和上传都需要实际操作。
5. 若采用 Xcode Cloud，按 [Apple 设置流程](https://developer.apple.com/documentation/Xcode/Configuring-Your-First-Xcode-Cloud-Workflow)另行确认仓库访问、分支、工程入口、共享方案、签名及发布动作。已有 [ci_post_clone.sh](../ios/ci_scripts/ci_post_clone.sh) 仅负责生成工程，不能据此认定云工作流已启用。

分发前检查 [PrivacyInfo.xcprivacy](../ios/Shared/PrivacyInfo.xcprivacy) 中 `UserDefaults` 的[声明原因](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons)、实际第三方 AI 数据处理、隐私说明和权限文案。双端配置了 [ITSAppUsesNonExemptEncryption](https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption) 为 `false`，上传前仍需依据实际功能核对出口合规答案。
