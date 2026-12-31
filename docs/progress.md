# Vigor 项目进度

## 当前状态

截至 2026-12-31，[native/ios-app](https://github.com/cx8688688/iOS-app/tree/native/ios-app) 已接入 **Apple Xcode Cloud** 并完成 Build 29 首轮真机看图诊断；本轮已完成全站视觉语言重做（极简浅灰画布、凝缩超粗体数字排版、外框锐角便签与打孔叠页台历微工艺、OLED 深黑发光恢复槽、轻量化悬浮快捷条与统一纯白身心卡、计划页内嵌周历槽与微缩引导卡、记录页黄色频谱柱/蓝紫睡眠点阵图/自定义悬浮分段器、线框-实心底栏图标），待推送触发 **Build 30** 并在 iPhone 真机验收。按[研发计划](plan.md)保留个人 AI 配置，试用后再评估商业化投入。

## 第 25 号已实现的功能

- [x] [AI 引擎](m2-spec.md)支持 Apple 智能与自配云端 API，文字和图片分别测试。检查系统模型及其视觉能力，处理失败不会自动切换到云端。云端生成前展示文字、照片、模型和地址。各接口单独保存 Key，拒绝重定向。苹果健康样本、分析结果和训练历史不自动进入请求。
- [x] [周计划](m4-spec.md)核对七天和训练天数，支持调换日期、逐组修改、替换确认和按日开练。按星期更新原日程，保留旧模板与训练历史。减重目标可以单独在本机启用。
- [x] [记一餐](m2-spec.md)支持相机、相册、文字和手动填写。食物份量可按原估算调整，缺失的营养素保持空白。先保存本机，再按授权写入苹果健康。
- [x] [本机分析](m3-spec.md)提供七个完整自然日的活动和静息心率、睡眠去重、体重对照及训练参考。活动只补超过日常估算的部分，无数据才采用训练估算。支持切换饮食记录日期。
- [x] [心理状态](m3-spec.md#心理状态)记录心情、压力和精力，按 7 天与 28 天对照睡眠及已完成的训练。支持补记、修改、删除和重开后继续查看。自评和体能记录独立保存在手机，不进入 AI 请求或手表消息。
- [x] [身体年龄](m3-spec.md#身体年龄)提供生活方式参考年龄、与档案年龄之差、逐项加减、换算说明和八周趋势。保留旧版心肺体能对照。增加可选健康读取，本机可用数据和历史值都能核对、改动或清空，首次缺项留空。
- [x] [训练记录](m1-spec.md)与模板分离，回写需勾选。手表完练按编号合并，收到手机保存回执后移除待传记录。健康采集与同步失败分别提示。
- [x] 数据库启动失败时提供重试，保留原文件。单模板、周计划、训练随手记和饮食草稿关闭前检查未保存输入。
- [x] [Windows 装机流程](testflight-setup.md)支持本机生成证书请求、准备 P12，并用 GitHub 的 macOS 运行机归档。无签名检查与手动签名、内部上传分开。
- [x] 两个 App ID 已启用 HealthKit。已创建 iOS App 记录，核对了手机套装 ID 及内部测试组的自动分发设置。设备上的授权和实际读写仍待验证。
- [x] 两份 App Store Connect 描述文件已通过 App ID、HealthKit、有效期和同一张分发证书的核对。签名和上传凭据保存在仅允许 `native/ios-app` 分支使用的 GitHub 环境中。内部上传和只读状态查询分开运行。

## 新版已实现的界面改动

- 身体年龄结果页保留年龄差刻度，明确标示生活方式参考年龄、档案年龄和计入项数，增加直达影响因素与八周趋势的入口。算法和数据模型沿用现有实现。
- `8dec0e8` 更新启动动画、首页卡片布局、玻璃质感与按压反馈。
- 拍照记餐保留识别动画与结果卡。重新接入发送前确认，允许取消估算，失败保留照片和描述。结果卡可以改时间与餐次，查看提示、修正详情后返回保存。缺少营养素数据时显示未知，已知零值正常显示。快存、详细编辑和手动填写共用同一保存流程。

## 验证依据

- Windows 项目虚拟环境下通过 15 项归档和签名规则测试及 7 项 Apple 状态查询测试。手机验收候选通过 [iPhone 与 Apple Watch 无签名归档 #27](https://github.com/cx8688688/iOS-app/actions/runs/52248541674) 和 [双端 CI #45](https://github.com/cx8688688/iOS-app/actions/runs/52248496365)。iOS 82 项单元测试和 8 项界面测试通过，1 项跳过，0 项失败。界面回归验证记餐发送前取消并保留输入，以及身体年龄影响因素和周趋势的入口。手表模拟器构建通过。
- [第 28 号 TestFlight 内部上传](https://github.com/cx8688688/iOS-app/actions/runs/52254359918)使用 `ccc49f2`。iPhone 与内嵌 Apple Watch 的签名和 HealthKit 权限校验通过，签名归档后仅上传一次。[Apple 只读查询](https://github.com/cx8688688/iOS-app/actions/runs/52255396972)返回 `VALID_INTERNAL_ONLY`，确认已处理完成、仅限内部测试且未过期。
- 同一提交的 [截图回归 #14](https://github.com/cx8688688/iOS-app/actions/runs/52250767348)通过，导出 19 张截图。已检查记餐入口、生活方式参考年龄、跳转链接和各项影响因素的展示。
- 12 月 22 日的 [CI #42](https://github.com/cx8688688/iOS-app/actions/runs/51009085340) 和 [CI #44](https://github.com/cx8688688/iOS-app/actions/runs/51015335347) 因 GitHub 未分配运行机而中止。中间提交的 [CI #43](https://github.com/cx8688688/iOS-app/actions/runs/51010085550) 曾在固定滚动距离后的可见性断言失败，新用例改用用户可点击的跳转入口检查目标。
- [双端构建与测试](https://github.com/cx8688688/iOS-app/actions/runs/50069974341)在 `c88ac0d` 上通过。Xcode 27.2 使用 iOS 27.2 的 iPhone 17 模拟器。82 个单元测试和 8 个界面测试通过，1 个系统模型实测用例因系统对照请求未成功而跳过，0 个失败。watchOS 模拟器构建及双端安装包检查通过。覆盖同日替换、旧版原始记录保护、手动填写、补全问卷、重开回填、睡眠跨夜归组、训练分区去重、长文本和小屏布局。
- [同一提交的截图流程](https://github.com/cx8688688/iOS-app/actions/runs/50070036261)在另一台空白模拟器复测，结果同样为 90 项通过、1 项跳过、0 项失败。导出并核对 19 张 1206 × 2622 截图，覆盖首页、输入和回填、两种 AI、影响因素、周趋势及心肺对照。测试档案设为 25 岁，10 项合计 −1.6 岁，保存后重开仍显示 23.4 岁。问卷估算的峰值摄氧量为 52.2 mL/kg/min，对应约 29 岁，单独展示。
- [无签名归档](https://github.com/cx8688688/iOS-app/actions/runs/50070067446)在 `c88ac0d` 上通过。`1.0.0 (24)` 通过真机架构、配对标识、版本、显示名称、7 条权限用途说明、两份隐私清单及 HealthKit 声明检查。iPhone 为 `arm64`，手表为 `arm64 arm64_32`。签名和上传任务已跳过。
- [第 25 号内部上传](https://github.com/cx8688688/iOS-app/actions/runs/50075513515)使用已通过回归的提交 `c88ac0d`，包含 iPhone 和内嵌 Apple Watch。12 月 17 日北京时间 22:31 签名与上传流程成功。仅上传一次，未更改测试组、邀请测试员或提交审核。
- 12 月 18 日，[第 25 号只读查询](https://github.com/cx8688688/iOS-app/actions/runs/50267847685)返回 `VALID_INTERNAL_ONLY`，确认 Apple 已处理完成、仅限内部测试且未过期。查询结果同时显示在 GitHub 任务通知中。
- AI 回归覆盖六种请求、图片缩放与元数据移除、系统图片输入构造、地址与密钥隔离、响应校验和错误分类。截图模拟器检测到模型，但独立的系统对照请求无法执行，因此跳过真实生成测试。检测到模型只开放对应的测试入口，收到预期回复才显示成功。失败不会自动重试或切换到云端。生成和接口测试使用构造样本，未使用个人密钥，未验证真机推理。
- 餐食编辑不再同步查询苹果健康写权限。页面支持拍照及手动模式来回切换，校验空草稿不可保存。确认后先保存到本机，已连接健康且热量大于零时再检查写入权限。另覆盖份量换算、跨日热量、数据库启动重试和旧版 SQLite 升级。
- Windows 和 macOS 均通过 3 项模拟器选择测试和 12 项签名规则测试，覆盖常规与侧边导航机型的选择顺序、分支与触发人、签名和上传分离、描述文件 UUID 格式、双端权限读取和公开日志的错误分类。Windows 与 Linux 通过 7 项状态查询测试，使用临时密钥和模拟响应，覆盖查询范围、Apple 接口异常和权限被拒时的处理。Windows 另用临时自签证书核对了 CSR、P12、错误密码和防覆盖行为。

## 下一步

- [ ] 在 iPhone 上打开「记一餐」，先在云端确认页取消，再重新估算并在等待时取消，核对输入是否保留。完成一次识别并修改时间或份量，到「记录」确认只保存了一餐。
- [ ] 在「自己 → AI 引擎与视觉模型」分开实测 Apple 智能文字和图片，检查不支持时的提示。用自配云端 API 测试文字与视觉模型、失败提示、修改后重测和取消，确认健康数据不进入请求。
- [ ] 从已装版本原位更新到第 28 号，确认重新启动后保留训练、模板、饮食、自评和原体能记录。
- [ ] 在「主页 → 身体年龄」核对上一次的记录。手机键盘连续点「下一项」，尤其留意从入睡时间波动切换到步数时，输入焦点和数字是否一致。按需授权后，对照近 7 晚的睡眠、此前 7 天的步数、静息心率、训练分区、力量时长以及最近的腰围、体脂率和最大摄氧量。试着修改或清空一项，刷新后检查输入是否保留，核对同日替换和隔日趋势。
- [ ] 打开手表端 Vigor。手机已有模板可直接使用，否则从「计划 → ＋ → 浏览 8 套场景模板库」导入一套。点「自己 → Apple Watch」发送。手机显示「已交给系统」后，以手表出现同名模板为接收成功的依据。仅检查同步时无需点选模板，点选会开始训练。
- [ ] 按[真机验收清单](testflight-setup.md#五真机验收清单)核对餐食和训练保存、手表完练回传及重复记录。持续试用时核对 AI 周计划、拍照估算、本机健康分析、锁屏和 AirPods 播报，优先修复丢记录、重复记录和数据误发问题。

[启动和复测命令](../ios/README.md) · [文档索引](README.md)

<!-- VIGOR-HANDOFF-BEGIN PH-20261231-vigor-01 -->
## 项目交接区（PH-20261231-vigor-01）

- **交接编号**：`PH-20261231-vigor-01`
- **源任务编号**：`03e56455-bdaf-4881-b62d-7f3cd578890d`
- **工作目录**：`h:\document\IOSAPP`
- **分支与提交**：`native/ios-app` @ `2b172b9`（已推送至 `origin/native/ios-app`）；未跟踪目录 `ShiCheng/` 严禁改动或暂存；未跟踪 `docs/xcode-cloud-guide.md` 暂未入库。
- **接手任务编号**：`70dff01c-c304-4b5f-a16c-f10dc34675da`
- **交接状态**：已接手

### 目标与范围
- 当前阶段：**先在真机 iPhone 上打磨 Vigor 手机端视觉质感、动效与交互至满意，再进入 Apple Watch 与 AirPods 真机联调**。
- 关键参考文件：`docs/progress.md`、`ios/project.yml`、`ios/ci_scripts/ci_post_clone.sh`、`ios/TrainLog/Theme/AppTheme.swift`、`ios/TrainLog/TrainLogApp.swift`、`ios/TrainLog/Views/HomeWorkoutView.swift`、`ios/TrainLog/Views/WellbeingShortcuts.swift`、`ios/TrainLog/Views/RecordsView.swift`、`ios/TrainLog/Views/TemplatesView.swift`、`ios/TrainLog/Views/ProfileView.swift`、`ios/TrainLogUITests/PreviewScreenshotUITests.swift`。

### 有效决定与限制
- **构建分发通道（用户已确认）**：已接入 **Apple Xcode Cloud** 替代原先三 App 共用单台 `xcode-27` Mac 排队慢流程。App Store Connect 中 `TrainLog`（`com.chenghao.trainlog`）已配置：Next Build Number = `29`，分支变更 `native/ios-app`（仅限 `ios/` 目录变更触发、勾选自动取消旧构建），操作 `归档 - iOS`（Scheme `TrainLog`，TestFlight 仅限内部测试），后续操作自动分发给内部测试组 `test`。
- **工程生成约定**：`ios/TrainLog.xcodeproj` 为引导工程，`ios/ci_scripts/ci_post_clone.sh`（`100755`，`.gitattributes` 强制 LF）会在 Xcode Cloud 拉码后自动执行 `xcodegen generate`。
- **本机推送限制**：当前 Windows 环境代理 `http://127.0.0.1:55987` 会导致 Agent 终端 `git push` 报 SSL 证书错，后续推送需请用户在自己正常联网的 PowerShell 执行 `git push origin native/ios-app`。
- **UI 回归红线**：`PreviewScreenshotUITests.swift` 强校验首页 `wellbeing.mind` / `wellbeing.fitness` 必须在底栏上方完整可见（`calorieHeroCard` 须保持 `minHeight: 152` + `.glassCard(padding: 14)` = `180pt` 与 `muscleRecoveryDarkCard` 等高）。

### 当前进展与待验证项
- [x] `b3f7dd8`：升级纯白通透卡片、iOS 26 原生 `.glassEffect` Liquid Glass 胶囊/按钮、延长冷启动动画（~1.05s+0.34s）、四页阶梯进场与弹性按压、修复「记录」页双卡等高与 7 天柱状图空柱可见度。
- [x] `e6f5ddc`：修复首页高度回归并优化 GitHub CI 提速。
- [x] `2b172b9`：补齐 Xcode Cloud 引导工程与 LF 约束；Xcode Cloud 首次编译（Build 1，Xcode 27.3）48 秒绿灯通过。
- [x] Xcode Cloud **Build 29**（2026-12-31 13:58 启动）：绿灯归档完成（0 错误、4 警告），已完成手机真机截图与竞品视觉差距诊断。
- [x] 全站视觉质感重做：移除彩虹背景光晕改为极简浅灰画布，全面引入凝缩超粗体数字排版；重做首页四张等高英雄卡（外框锐角便签+胶带、打孔虚线叠页台历、大留白热量卡、深黑 OLED 发光恢复槽）、去套娃悬浮快捷条与纯白身心卡；重做计划页内嵌周历槽/金属拉丝大字卡/微缩空态引导卡；重做记录页定制渐变进度条/黄色胶囊频谱柱/蓝紫睡眠点阵图与自定义悬浮分段器；升级底栏图标与个人页图标徽章。
- [ ] **待验证**：推送触发 Xcode Cloud **Build 30**（与 GitHub Actions 双端 UI 回归），在 iPhone TestFlight 覆盖更新后真机验收整体高级感与交互。

### 接续第一步
1. 向用户确认 Xcode Cloud **Build 29** 是否成功推到手机 TestFlight 并已安装体验；
2. 若 Build 29 归档有报错，直接按日志定位修复并请用户 `git push origin native/ios-app` 触发 Build 30；
3. 若 Build 29 已装机，按用户真机反馈继续逐项打磨手机端体验，手机端满意后再转入 Apple Watch 与 AirPods 真机联调。
<!-- VIGOR-HANDOFF-END PH-20261231-vigor-01 -->
