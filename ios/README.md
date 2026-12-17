# Vigor 原生工程

工程配置以 [project.yml](project.yml) 为准。iOS 17.0+、watchOS 10.0+，SwiftUI 和 SwiftData，系统框架实现。无需在 Windows 安装 Swift，也不需要把源码拖进另建的空项目。

| 入口 | 职责 |
| --- | --- |
| [TrainLogApp.swift](TrainLog/TrainLogApp.swift) 与 [RootTabView.swift](TrainLog/Views/RootTabView.swift) | 模型容器、服务注入、四个标签页、手表消息和健康刷新 |
| [Models](TrainLog/Models) | 模板、训练、周计划、餐食及本地身体档案 |
| [Services](TrainLog/Services) | AI 接口与校验、保存、训练、热量、健康、音频和同步 |
| [Views](TrainLog/Views) 与 [Theme](TrainLog/Theme) | 主界面和草稿编辑组件、浅色卡片与暖黄强调色 |
| [Shared](Shared) 与 [TrainLogWatch](TrainLogWatch) | 双端共享消息格式与隐私清单、手表训练和本地待回传记录 |
| [TrainLogTests](TrainLogTests) | 解析、网络替身、图片、SwiftData、热量、同步及 SwiftUI 布局测试 |
| [TrainLogUITests](TrainLogUITests) | 四个标签页、计划、饮食、健康、自评和体能年龄的界面测试，截图流程使用相同的用例 |
| [ci_scripts](ci_scripts) | 双端安装包检查、Windows 证书准备、GitHub Actions 归档、Apple 上传状态查询及可选的 Xcode Cloud 初始化 |

## 在 Mac 上启动与复现测试

需要已安装 iOS 和 watchOS 模拟器运行时的 Xcode。GitHub 工作流通过 `DEVELOPER_DIR` 在 [xcode-27 运行机](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md)上选用 Xcode 27.2。最低系统版本仍为 iOS 17 和 watchOS 10。本机可在 Xcode 的 Locations 中选择对应命令行工具。若需要通过 TestFlight 安装，还需核对 [Apple 的构建工具与 SDK 要求](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a)。以下命令从仓库根目录运行，首次缺少 XcodeGen 时可用 `brew install xcodegen`。

```bash
git status -sb
cd ios
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcrun --sdk watchos --show-sdk-version
xcodegen generate
xcodebuild -list -project TrainLog.xcodeproj
open TrainLog.xcodeproj
```

在 Xcode 选择 `TrainLog` 和可用 iPhone，使用 Run 启动。终端可在同一 `ios` 目录用下面的命令复现无签名测试。[模拟器选择脚本](ci_scripts/select_simulator.py)和两项自动化测试使用相同的选择顺序。在普通 iPhone 中优先使用最新系统，同版本优先 iPhone 17。仅有 iPhone Duo 可用时才使用侧边导航布局。

```bash
SIM_ID="$(xcrun simctl list devices available -j | python3 -B ci_scripts/select_simulator.py)"
test -n "$SIM_ID" &&
xcodebuild test -project TrainLog.xcodeproj -scheme TrainLog \
  -destination "platform=iOS Simulator,id=$SIM_ID" CODE_SIGNING_ALLOWED=NO &&
xcodebuild build -project TrainLog.xcodeproj -scheme TrainLogWatch \
  -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO
```

[构建工作流](../.github/workflows/ios-ci.yml)在推送 `ios/**` 或该工作流本身时运行。使用空白模拟器测试，避免在本机测试附件中留下真实数据。[手动截图工作流](../.github/workflows/ios-preview-screenshots.yml)先等模拟器启动就绪，再和常规构建一样使用 `TrainLog` 运行单元和界面测试，导出 `trainlog-ios-screenshots` 附件并检查 19 个编号。常规构建不发布截图。本地已启动的模拟器可用 `TrainLogPreview` 单跑界面测试。构建成功不证明签名、真机授权或网络服务可用。

[双端检查脚本](ci_scripts/check_app.py)读取生成的 `TrainLog.app` 和内嵌的 `Watch/TrainLogWatch.app`，检查双端版本、显示名称、配对标识、权限用途说明与隐私清单。模拟器测试和 Release 归档共用这项检查。

## 从 Windows 准备真机安装

按[签名和装机指南](../docs/testflight-setup.md)准备 Apple 账号和 GitHub 环境。[Vigor TestFlight 工作流](../.github/workflows/ios-testflight.yml)在 `native/ios-app` 上修改工程配置、`ci_scripts/` 或该工作流时只做无签名归档。其他代码改动可手动选 `verify`。它还会检查真机平台和架构、构建号、HealthKit 授权文件及两套描述文件的选择规则。仅仓库所有者手动选择 `sign` 或 `upload-internal` 才会启动签名任务。

在 Windows 的仓库根目录可用项目虚拟环境复测模拟器选择和签名规则。测试采用构造数据，不读取个人签名文件。

```powershell
cd H:\document\IOSAPP
.\.venv\Scripts\Activate.ps1
python -B -m unittest discover -s ios/ci_scripts -v
```

[上传状态查询](../.github/workflows/ios-testflight-status.yml)单独手动运行，只访问当前 App 及指定构建号。使用运行机自带的 Node.js，通过内置模块签发短时、仅允许指定 GET 请求的令牌。可在激活虚拟环境的仓库根目录用 Node.js 22 运行 `node --test ios/ci_scripts/test_app_store_status.mjs`，测试使用临时生成的密钥和模拟响应。

在 Mac 完成前面的工程生成后，可在 `ios` 目录复测无签名归档。示例构建号仅在本次命令中生效。

```bash
RUNNER_TEMP="${TMPDIR:-/tmp}" GITHUB_RUN_NUMBER=1 python3 -B ci_scripts/testflight.py verify
```

## 配置 AI 与本机权限

1. 「自己」→「AI 引擎与视觉模型」，选择「云端 API」和服务商，或输入兼容地址。可填写 HTTPS 基础路径，或以 `/chat/completions` 结尾的完整路径。不要把 Key 放在地址里。
2. 输入服务商分配的文本模型 ID。拍照估算和图片导入需要可接收图片的视觉模型 ID。预设仅用作起点，实际可用范围取决于账号与模型。
3. 在本机输入 Key，先分别点「测试文本模型」「测试视觉模型」，核对结果后保存。测试会向所示地址发送固定短句或应用生成的色块，每次点按可能消耗服务商额度。已有配置的旧模型可点「填入当前预设模型」再测试。凭据按规范化接口地址分别保存，切换地址后检查密钥状态。旧版通用 Key 需重新输入，可单独清除。手动记录与本机健康分析无需 Key。
4. 在「Apple 智能 · 本机」检查模型是否就绪，分别点「测试本机文字」和「测试本机图片」并保存。系统框架从 iOS 26 起可用，[中国大陆版要求](https://support.apple.com/zh-cn/127035)还包括兼容设备、iOS 27.3 或更新版本与支持的语言。实际以系统返回的[可用性](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel)为准。本机模式不需要 API Key。本机图片需要 iOS 27 及系统模型支持视觉输入。能力不满足时，用户可核对后仅本次改用云端。每次生成前检查处理方式、地址、内容和图片。使用系统相机、听写、苹果健康时按提示单独授权。食物识别结果是估算，修改份量描述时需同时核对数值。
5. [心理自评](../docs/m3-spec.md#心理状态)沿用已有授权。[身体年龄](../docs/m3-spec.md#身体年龄)可离线手填，也可在表单点「从苹果健康自动填入」另行申请读取。保存前核对日期、来源和单位，补充缺项。点开影响因素可看换算规则，心肺对照与旧版记录另列。模拟器用构造数据测试，请使用空白设备。

[当前进度](../docs/progress.md) · [架构边界](../docs/design.md) · [设备安装与验收](../docs/testflight-setup.md)
