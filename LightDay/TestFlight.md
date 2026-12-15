# 从 Windows 把 Poise 装到自己的 iPhone

先完成前两步。它们只需要浏览器，不用连接 iPhone，也不用把 Apple 账户交给 GitHub。等可以在 App Store Connect 看到 Poise 的 TestFlight 页，再准备签名。可先只做 Poise。

## 1　确认会员资格和应用标识

登录 [Apple Developer 账户](https://developer.apple.com/account/)，选对团队，在会员资格详情中确认 Apple Developer Program 已生效，记下 10 位 [Team ID](https://developer.apple.com/cn/help/glossary/team-id/)。如果仍在处理或需要接受新版协议，先由账户持有人核对状态。不要重复付费。

进入 [Certificates, Identifiers & Profiles → Identifiers](https://developer.apple.com/account/resources/identifiers/list)，先按下表搜索。已有同团队的精确标识就打开核对。没有时按「＋ → App IDs → App → Continue」操作，填写 Description，选择 **Explicit**，粘贴对应的 Bundle ID，勾选 **HealthKit**，检查后注册。当前工程不使用临床健康记录。

| 设备 | 描述示例 | Bundle ID | 对应应用 |
| --- | --- | --- | --- |
| Poise · iPhone | Poise iPhone | `com.chenghao.lightday` | Poise |
| Vigor · iPhone | Vigor iPhone | `com.chenghao.trainlog` | Vigor |
| Vigor · Apple Watch | Vigor Watch | `com.chenghao.trainlog.watchkitapp` | 随 Vigor 一起上传 |

Poise 的工程名、scheme 都叫 `LightDay`，由 [project.yml](project.yml) 生成，桌面名是 **Poise**。它仅读取获准的活动能量。Vigor 的正式配置在 [训练分支的 project.yml](https://github.com/cx8688688/iOS-app/blob/native/ios-app/ios/project.yml)，手表目标需要关联 iPhone 主应用。若遇标识符不可用，先核对当前团队及已有记录，再统一调整相应工程和签名配置，不能只改网页中的值。

[注册 App ID](https://developer.apple.com/cn/help/account/identifiers/register-an-app-id/) · [启用功能](https://developer.apple.com/cn/help/account/identifiers/enable-app-capabilities/) · [配对的手表 App](https://developer.apple.com/cn/help/app-store-connect/create-an-app-record/add-watchos-app-information/)

## 2　在 App Store Connect 建立记录

打开 [App Store Connect → App](https://appstoreconnect.apple.com/apps)，先查有无现成记录。有则沿用，确认套装 ID。新建时点「＋ → 新建 App」，平台选 iOS，主要语言选简体中文。个人团队按需限制用户访问。

| 名称 | 套装 ID | SKU 示例 |
| --- | --- | --- |
| Poise | `com.chenghao.lightday` | `POISE-IOS-001` |
| Vigor | `com.chenghao.trainlog` | `VIGOR-IOS-001` |

商店名称以苹果实际校验为准。若单词已被占用，可尝试「Poise 饮食与体重记录」作为商店名，iPhone 桌面仍可只显示 Poise。SKU 仅供内部识别，创建后无法修改。首次上传构建后，套装 ID 也不能更改。

**完成标志**　点开 Poise，能看到 TestFlight 标签页，初次没有构建版本是正常的。创建应用记录不会公开上架。

[添加新 App](https://developer.apple.com/cn/help/app-store-connect/create-an-app-record/add-a-new-app/) · [名称、套装 ID 与 SKU](https://developer.apple.com/cn/help/app-store-connect/reference/app-information/app-information/)

## 3　在 Windows 准备分发证书和描述文件

只在准备签名时做这一步。苹果的[分发证书属于开发团队](https://developer.apple.com/cn/help/account/certificates/certificates-overview/)。同一团队已有有效 Apple Distribution 证书、配对私钥组成的加密 `.p12` 和口令，就直接准备描述文件。不要为了第二个 App 撤销原有证书，也不要为同一申请重复生成私钥。

### 首次申请分发证书

项目已有 [Windows 签名工具](https://github.com/cx8688688/iOS-app/blob/native/ios-app/ios/ci_scripts/prepare_signing.py)。工具在本机调用 OpenSSL，使用独立配置，拒绝覆盖已有密钥。文件名沿用 Vigor，证书可以供同一团队的 Poise 使用。

下面两段命令都在 **Vigor 的 `native/ios-app` 工作树** 里执行，需要已有 `.venv` 和 OpenSSL。保留 Poise 工作树及其分支。进入 Vigor 目录后，在 PowerShell 中运行以下命令，按提示输入证书联系邮箱和自设的强口令，保存在密码管理器中。口令与 Apple 账户密码分开。

```powershell
Set-Location -LiteralPath (git rev-parse --show-toplevel)
. .\.venv\Scripts\Activate.ps1
.\.venv\Scripts\python.exe -B .\ios\ci_scripts\prepare_signing.py csr
```

1. 在文件资源管理器地址栏输入 `%LOCALAPPDATA%\VigorSigning`。应能看到 `Vigor.certSigningRequest` 和 `Vigor.key`。后者是私钥，只留在安全位置。
2. 打开 [Certificates](https://developer.apple.com/account/resources/certificates/list)，点「＋」，选择 **Apple Distribution**。只向苹果提交 `Vigor.certSigningRequest`。若名额已满，先核对已有证书及配对私钥。
3. 下载签发的证书，另存为同一目录中的 `distribution.cer`。如果只中断了下载，可重新下载同一张证书。
4. 运行下方命令并输入上一步创建请求时的口令。成功后同一目录中会出现 `Vigor.p12`。生成失败时先检查证书是否与原来的私钥配对，保留已有文件。

```powershell
Set-Location -LiteralPath (git rev-parse --show-toplevel)
. .\.venv\Scripts\Activate.ps1
.\.venv\Scripts\python.exe -B .\ios\ci_scripts\prepare_signing.py p12
```

[苹果的签名请求说明](https://developer.apple.com/cn/help/account/certificates/create-a-certificate-signing-request/)介绍了 Mac 钥匙串操作。这个项目在 Windows 上使用 OpenSSL 创建同类文件。临时样本验证了本机转换、错误口令和防覆盖逻辑，苹果签发与 macOS 导入需用真实团队另行验证。

### 创建分发描述文件

打开 [Profiles](https://developer.apple.com/account/resources/profiles/list)，点「＋」，在 Distribution 下选 **App Store Connect**。选择 Poise 的精确 App ID 和有效的分发证书，命名如 `Poise App Store`，下载 `.mobileprovision`。核对 HealthKit 已启用。后续如更改能力或证书，重新生成相关描述文件。Vigor 的手机和手表目标分别需要匹配各自 ID 的描述文件。参见[苹果的分发描述文件步骤](https://developer.apple.com/cn/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)。

## 4　配置上传权限，隔离两个应用

仅在准备启用签名上传时操作。进入 [App Store Connect → 用户和访问](https://appstoreconnect.apple.com/access/users) → 集成 → App Store Connect API。若首次使用，由账户持有人申请访问权限。若采用团队密钥自动上传，生成用于上传的密钥，仅上传构建可采用 Developer 职能。记录 Issuer ID 和 Key ID，下载一次性的 `.p8` 文件并安全备份。Team ID 用于签名，Issuer ID 与 Key ID 用于 API 认证，三者不能互换。

**团队密钥作用于团队中的全部 App**。独立 Git 分支和环境只能限制哪些工作流可取到密钥，无法把团队密钥变成仅限 Poise 的权限。若要求账号层面的单 App 隔离，先评估限制了 App 访问权限的用户和个人 API 密钥是否与所选上传工具兼容。参见[苹果 API 访问与密钥说明](https://developer.apple.com/cn/help/app-store-connect/get-started/app-store-connect-api/)及[上传所需职能](https://developer.apple.com/cn/help/app-store-connect/manage-builds/upload-builds/)。

在 [GitHub 仓库的 Environments](https://github.com/cx8688688/iOS-app/settings/environments) 中分别配置受保护的环境。先限制允许部署的分支，配置运行前人工审批并核对工作流，再存入环境密钥。单人团队要保留自己批准部署的能力。公开仓库不可将发布凭据暴露给来自拉取请求或不受信任分支的代码。

| 环境建议名 | 仅允许的分支 | 目标 |
| --- | --- | --- |
| `poise-testflight` | `codex/lightday-ios` | `LightDay/LightDay.xcodeproj` → `LightDay` |
| `vigor-testflight` | `native/ios-app` | `ios/TrainLog.xcodeproj` → `TrainLog`，嵌入手表 |

建议发布流程采用下表中的环境密钥名称。签名团队由描述文件内的 Team ID 确定，需与会员资格页一致。

| 环境密钥 | 来源 |
| --- | --- |
| `P12_BASE64` | 带配对私钥的加密分发证书，按二进制文件做 Base64 编码 |
| `P12_PASSWORD` | 上一步设置的 `.p12` 导出口令 |
| `IOS_PROFILE_BASE64` | 对应 iPhone App 的分发描述文件，按二进制文件编码 |
| `WATCH_PROFILE_BASE64` | 仅 Vigor 有手表目标，Poise 不填 |
| `ASC_PRIVATE_KEY_BASE64` | 上传用的 `.p8` 文件内容编码 |
| `ASC_KEY_ID`、`ASC_ISSUER_ID` | App Store Connect 的 Key ID 和 Issuer ID 原文 |

Base64 只改变表示格式，不提供保密性。不要把 Apple 账号密码、验证码或任何私钥交给聊天、仓库、构建日志和截图。每次对外传递签名材料前确认接收环境可信。

## 5　从签名构建到手机安装

当前 [Poise 的 GitHub 测试](https://github.com/cx8688688/iOS-app/blob/codex/lightday-ios/.github/workflows/poise-ci.yml) 只在 iPhone 模拟器验证应用，关闭了代码签名。即使填写了 GitHub Secrets，也不会自动上传。Poise 所在分支不是仓库默认分支。GitHub [手动运行按钮](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)要求工作流已在默认分支注册。不要用 Vigor 的工作流发布 Poise。后续启用独立发布流程时按下面的顺序验收。

1. 在托管 macOS 上检查目标分支与已通过测试的提交，按[苹果的 SDK 要求](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/)选用合规的 Xcode 及 iOS SDK，在 `LightDay` 目录运行 `xcodegen generate --spec project.yml`。
2. 将分发证书导入临时钥匙串，安装匹配的描述文件。构建目标选 `generic/platform=iOS`，使用 `LightDay` scheme 做 Release 归档。导出 App Store Connect 分发包，核对签名、HealthKit、套装 ID 和显示名。每次新上传使用未用过的构建号。流程结束清理临时密钥与证书。
3. 用 App Store Connect API 凭据经受支持的上传工具验证并上传构建。仅用于内部测试时，保留人工选择测试组的步骤，不提交公开审核。上传中断后先到 TestFlight 核对构建号和处理状态，再决定是否重试。
4. 在 [App Store Connect](https://appstoreconnect.apple.com/apps) 进入「Poise → TestFlight」。等苹果处理完成，如提示出口合规，按实际加密功能作答。点「内部测试」旁的「＋」，建立自用组，把能访问该 App 的自己加入测试员，再添加构建版本。
5. 在 iPhone 安装苹果的 [TestFlight](https://apps.apple.com/app/testflight/id899247664)，用邀请邮件接受测试并安装。首次打开应是空白日记，设置页应显示 Poise 和实际版本号。用一条虚构记录检查重启与后续覆盖安装，再按[设备验收清单](UITests/README.md)核对权限。每个 TestFlight 构建可测试 90 天。

[GitHub 签名材料配置](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications) · [环境保护](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments) · [上传构建版本](https://developer.apple.com/cn/help/app-store-connect/manage-builds/upload-builds/) · [添加内部测试员](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/add-internal-testers/)
