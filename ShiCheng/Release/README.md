# 拾城原生验证、分发签名与内部测试

## 普通构建

[GitHub Actions](https://github.com/cx8688688/iOS-app/blob/codex/shicheng-ios/.github/workflows/shicheng-ios.yml) 对独立分支的应用、测试、工程及检查脚本变动执行两项验证。工作流只读仓库，不读取签名凭据。

- `simulator` 使用共享方案，在 macOS 15 上分别使用 iOS 26 大屏浅色和较早系统的 iPhone SE 第三代深色。两台模拟器都运行完整的单元和界面测试。每台单独保存测试摘要与 PNG，包括模拟器截图和应用渲染的分享卡。附件保留七天。
- `archive` 使用 iPhoneOS SDK 生成无签名 Release 归档，检查应用标识、版本字段、架构、设备族、资源与权限声明。归档留在临时运行环境，无法用于安装或上传。

[ci.py](ci.py) 使用 Python 标准库。`device` 从 simctl 列出的可用 iOS 26 及以上运行时选设备，加 `--compact` 会选择预装的第三代 iPhone SE，要求系统满足应用最低版本并早于 iOS 26，用于覆盖旧版材质和短屏布局。`audit` 读取 .app 内的资源和架构。模拟器可加载工程的 `ShiChengTests.xctest`，并校验其 ID。真机归档禁止内嵌测试包、扩展和手表应用。`shots` 按 xcresulttool 导出清单筛选 PNG，并对照两个测试目录中按 `func test名称()` 声明的 XCTest 方法数复核测试摘要。测试未执行、跳过或失败都需排查。

## 独立签名验证

[签名工作流](https://github.com/cx8688688/iOS-app/blob/codex/shicheng-ios/.github/workflows/shicheng-signing.yml)只监听拾城分支上的请求文件、签名和内测脚本、对应测试及该工作流。常态为 [`verify`](request.txt)。Linux 先运行回归测试，再按 [signing.py](signing.py) 检查事件与提交，普通校验不接触签名材料。

1. **单独授权签名。** 先审查当前分支代码及工作流。仅限仓库所有者在 `codex/shicheng-ios` 推送一个新提交，只把 `ShiCheng/Release/request.txt` 从 `verify` 改为 `sign`。合并、强推、多提交推送、混有其他文件或重新运行旧任务都不能触发该签名步骤。
2. **核验归档。** 专用环境 `shicheng-signing` 的三项机密只注入签名步骤。远程 Mac 临时导入证书和描述文件，核对团队、有效期、分发类型、套装 ID 与证书，然后手动签名生成 Release 归档。
3. **核验导出。** 使用 `app-store-connect`、`destination=export` 与 `testFlightInternalTestingOnly=true` 导出。对归档和解包后的 IPA 分别验证代码签名、签发证书、权限、描述文件原文、架构、版本、隐私声明和路线。验收需同时看到归档通过、IPA 通过、清理完成三项记录以及任务成功状态。`sign` 模式不上传 Apple。工作流不发布 IPA 附件。
4. **恢复校验。** 单独将请求文件改回 `verify` 并推送。核对 `verify` 成功、`signed` 跳过。若签名失败，先恢复校验并修复问题。确需再次签名时按授权发起新请求。

### Windows 侧材料核对

[SetupSigning.ps1](SetupSigning.ps1) 适用于 Windows 上运行的 PowerShell 7.5 或更高版本、STA 模式和已登录的 GitHub CLI。签名环境只允许名为 `codex/shicheng-ios` 的分支。更换签名材料前核对账号、仓库、远端完整提交号和环境保护规则，勿把证书、描述文件、密码或它们的编码加入 Git。维护者应控制此分支的写权限，尤其是对工作流和构建脚本的修改。

脚本参数 `-ProvisioningProfile` 和 `-CertificateBundle` 接收仓库外原件的路径，`-ExpectedCommit` 接收已审查的 40 位提交号。默认只检查描述文件、P12 文件属性和远端配置。仅在明确允许初始化或更换材料时添加 `-Install`，通过本机密码框输入导出密码。脚本以临时密钥方式打开 P12，在内存中完成证书指纹匹配和私钥签名测试。通过后经标准输入交给 [GitHub CLI 在本机加密](https://cli.github.com/manual/gh_secret_set)并写入以下环境机密。

| 机密名称 | 用途 |
| --- | --- |
| `SHICHENG_P12_BASE64` | 与描述文件匹配的 P12 |
| `SHICHENG_IOS_PROFILE_BASE64` | 拾城专属分发描述文件 |
| `SHICHENG_P12_PASSWORD` | 解锁 P12 |

三个值分别写入。若中途失败，先检查环境和已写入的名称，不要发起签名。确认原因后再次配置会更新同名项。本机校验不查询在线吊销状态。密钥名称齐全仅说明配置存在，实际签名和导出仍需远程 Mac 验证。

## TestFlight 内部构建

[发布脚本](testflight.py)和[工作流](https://github.com/cx8688688/iOS-app/blob/codex/shicheng-ios/.github/workflows/shicheng-signing.yml)使用同一套所有者和单提交检查。每次请求须由 `verify` 单独切换，执行后单独恢复 `verify`。不支持从查询直接切换到上传，也不接受对旧任务的重跑。

| 请求 | 允许的操作 |
| --- | --- |
| `verify` | 运行回归测试和请求检查。签名、查询和上传任务均跳过 |
| `sign` | 仅签名与验证临时 IPA，具体步骤见上文 |
| `status` | 只向 Apple 发出 GET 请求。对照应用名称、套装 ID、内部群组、自动接收人、指定构建及其处理状态。只读步骤不注入分发签名材料 |
| `upload-internal` | 单独授权后，签名并校验内部测试包。上传前再次检查自动分发和构建号。只允许一次 Xcode 内部上传，随后查询 Apple 的处理结果 |

上传用的团队密钥、密钥 ID 与签发者 ID 分别经 GitHub CLI 加密写入环境机密 `SHICHENG_ASC_PRIVATE_KEY_BASE64`、`SHICHENG_ASC_KEY_ID`、`SHICHENG_ASC_ISSUER_ID`。本机签名准备脚本只更新前文的三项分发签名材料。团队密钥在 Apple 端的权限适用于团队内所有 App。此流程固定查询拾城的精确套装 ID，验证名称后使用返回的应用记录。私钥、认证令牌、测试员身份和原始诊断不得用于输出或附件。

- 发现自动接收新构建的内部测试员、群组信息不完整、应用不匹配或构建号已占用时停止。工作流不管理测试员、不创建群组、不提交审核。
- 上传前用 `altool --validate-app` 验证 IPA。Xcode 保留工程的版本与构建号，并强制 `testFlightInternalTestingOnly=true`。Apple 处理、分发范围和内部状态都要单独核对。仅上传成功不能证明已经可以安装。
- 上传开始后若回执缺失、处理超时或状态不明，先恢复 `verify`，再使用 `status` 或进入 App Store Connect 查看。不要重新上传。新版本先核对可用构建号，同步检查 [project.yml](../project.yml)、[工程](../ShiCheng.xcodeproj/project.pbxproj) 和发布脚本的版本约束，另行取得上传授权。

## 本机回归

从 Windows 仓库根目录使用项目虚拟环境运行下列命令。[构建检查](test_ci.py)、[签名检查](test_signing.py)及[内测检查](test_testflight.py)使用临时数据与模拟响应。[Windows 检查](TestSetupSigning.ps1)使用内存生成的证书和模拟的 GitHub 接口，不打开密码框、不读取真实 P12，也不联网。

```powershell
. .\.venv\Scripts\Activate.ps1
python -B -m unittest discover -s ShiCheng/Release -v
& .\ShiCheng\Release\TestSetupSigning.ps1
```

## 复核结果

打开[拾城分支运行记录](https://github.com/cx8688688/iOS-app/actions?query=branch%3Acodex%2Fshicheng-ios)，确认提交号。展开模拟器任务中的运行和导出步骤，可以查看失败的用例、行号与统计。下载对应外观的附件后先看 `summary.json` 的设备、系统及执行总数，再对照截图。即使有附件，也应检查两台模拟器和归档的最终状态。仅修改说明文档不触发新构建。

实际 iOS 构建和测试须使用 Mac 与 Xcode。详见[工程入口](../README.md)、[内测指南](../TestFlight.md)和[真机验收](../UITests/README.md)。
