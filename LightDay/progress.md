# Poise 开发与验收

## 当前进度（2026-12-17）

- [x] 以训练项目 d13c454 为起点，在独立工作树中拆出减重、记餐、份量换算、相机和活动能量去重。新工程不依赖训练端、手表或旧日记。Poise 源码位于公开分支 [`codex/lightday-ios`](https://github.com/cx8688688/iOS-app/tree/codex/lightday-ios/LightDay)，与 Vigor 的 `native/ios-app` 分别同步。
- [x] 实现今天、饮食、趋势、计划及每周餐单。采用独立日记、后台原子读写和按服务地址隔离的钥匙串。苹果健康读取与照片或文字估算均可跳过。
- [x] 完成应用图标、三套屏幕倍率的餐碗插图、浅深色玻璃控件和离线交互预览。工程配置和启动方式见 [README](README.md)。
- [x] 统一桌面、设置、计划、日记错误提示及预览中的 Poise 名称。工程仍为 `LightDay`，应用标识和存储位置不变。
- [x] 配置独立的 iPhone 模拟器测试及 Release 归档。发布流程与证书申请见 [Windows 与 TestFlight](TestFlight.md)。
- [x] 已完成 App ID 和 App Store Connect 记录。分发证书、App Store Connect 描述文件与 HealthKit 已核对。签名环境 `poise-testflight` 仅允许分支 `codex/lightday-ios`，允许的标签数量为 0。已核对该环境的 6 项密钥名称，签名和上传均通过。

## 验证结果

| 项目 | 验证结果与边界 |
| --- | --- |
| Swift 核心 | 本机 WSL 隔离环境使用 Swift 6.0.3。Debug 与 Release 各通过 29/29 项 XCTest。Debug 在亚洲上海、美国洛杉矶和太平洋基里蒂马蒂三个时区分别通过 29/29。核心代码通过严格并发类型检查。 |
| 合成数据 | 30、365、1095 天各生成每天 4 餐、4 杯饮水与一次称重。最大样本 4380 餐，写入后读回内容一致。仅验证本机数据层，不推算 iPhone 耗时。 |
| 工程静态检查 | 回读三个目标和共享 scheme，核对 24 个应用源文件、4 个单元测试文件、1 个设备测试文件、资源、权限声明及隐私清单。所有 Swift 文件通过语法解析。 |
| 浏览器交互 | 本机无头 Chromium，使用合成数据。饮食 16 项、记录和趋势及计划 25 项、空白日记与限制 18 项、每周餐单 14 项，共 73/73 个检查点通过。两端 24 种常用食物数值一致。 |
| 浏览器布局 | 320×568、375×667、390×844、393×852、430×932、1220×1000，4 页 × 6 个窗口 × 浅深色共 48 组检查。未发现页面横向溢出或滚到底部后最后一个控件被导航遮挡。 |
| 更名与离线体验 | 浏览器在源码版和单文件版各核对 3 种窗口的标题、辅助标签、设置、热量明细和空白计划，共 60/60 个检查点通过。断网后可切换四页并进入设置。 |
| iPhone 模拟器 | [GitHub Actions · e5e861e](https://github.com/cx8688688/iOS-app/actions/runs/49986543186) 在 Xcode 26.3、iOS 26.2 和 iPhone 17 Pro Max 模拟器上完成无签名编译并检查隐私资源，包括两项 HealthKit 用途说明。29 项单元测试与 6 项界面测试全部通过。 |
| iPhone Release | [无签名归档 · e5e861e](https://github.com/cx8688688/iOS-app/actions/runs/49986543286) 在标准 macOS 26 运行器上使用 Xcode 26.3 验证了 iPhoneOS arm64、套装 ID、图标、竖屏和隐私清单。归档和模拟器都检查两项 HealthKit 用途说明。Poise 仅申请读取活动能量，写入授权列表为空。 |
| Windows 签名准备 | 已在 Windows 本机核验申请与证书配对，导出带密码的分发证书包，并核对描述文件的签名、开发团队、应用标识、证书和 HealthKit。签名材料保存在仓库外。 |
| 分发签名 | [签名与导出 · 9cea8b4](https://github.com/cx8688688/iOS-app/actions/runs/49503945756) 在 GitHub 标准 macOS 运行器上验证了 Poise 1.0.0（构建 7）的分发签名、签名中的 HealthKit 权限和临时 IPA 导出。构建 7 仅用于核验，没有保留安装包。 |
| 发布保护 | 17 项 macOS 测试通过，覆盖应用与构建号匹配、仅供单项查询的短期令牌、签名权限、用途说明、IPA 预验证和日志脱敏。只有新的单文件发布请求可以触发签名或内部上传。[构建 19](https://github.com/cx8688688/iOS-app/actions/runs/49987829664) 已确认恢复到 `verify`，无签名归档通过，未再次上传。 |
| TestFlight 内部测试 | [Poise 1.0.0（构建 18）· 341b27c](https://github.com/cx8688688/iOS-app/actions/runs/49986861263) 已通过 iPhone 归档、分发签名与 HealthKit 检查，Xcode 已上传内部测试构建。苹果已处理完成（VALID），仅供内部测试（INTERNAL_ONLY）。需要开发者确认出口合规信息。未发起外部测试或提交上架。 |
| 真机验收 | 系统玻璃效果、动态字体、真机权限、钥匙串、联网识别及安装待验证。 |

## 下一步

在 [App Store Connect](https://appstoreconnect.apple.com/apps) 点构建 18 旁的「管理」并完成出口合规问答。按[内部测试安装步骤](TestFlight.md#install)检查内部测试资格，将自己的账号和该构建加入同一个内部群组，再在 iPhone 上安装并完成[设备验收](UITests/README.md)。
