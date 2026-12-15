# 从 Windows 把 Poise 装到自己的 iPhone

**已有 App ID 和 App Store Connect 记录，可直接从第 3 步继续。** 如果本机已有 `Poise.certSigningRequest`，直接把这个文件提交给苹果。请保留同目录的私钥，整套流程无需在聊天中提供密码、验证码或签名文件。

## 1　核对 Poise 的应用标识

在 [Apple Developer](https://developer.apple.com/account/) 确认会员有效，打开 [Identifiers](https://developer.apple.com/account/resources/identifiers/list)，核对已注册的显式 App ID。首次配置时选择「＋ → App IDs → App」，启用 **HealthKit**，与 [工程设置](project.yml) 一致。

| iPhone 名称 | Bundle ID | 工程与 Scheme |
| --- | --- | --- |
| Poise | `com.chenghao.lightday` | `LightDay` |

Poise 仅读取用户授权的活动能量。所有签名步骤只需要这一款 iPhone 应用的描述文件。

## 2　确认 App Store Connect 记录

打开 [我的 App](https://appstoreconnect.apple.com/apps)，进入 Poise。核对套装 ID，并确认能看到 **TestFlight** 标签页。首次上传前，构建列表可以为空。

若尚未创建，在「我的 App」中点「＋ → 新建 App」，选择 iOS、简体中文及上方的套装 ID。商店名称以苹果的校验结果为准。SKU 可用 `POISE-IOS-001` 等内部唯一值。已有记录请继续使用，避免重复新建。

## 3　申请分发证书和描述文件

在文件资源管理器地址栏输入 `%LOCALAPPDATA%\PoiseSigning`。如果文件已生成，就从下面的「向苹果申请」开始。Windows 账户保护着配对私钥，请在创建请求的这台电脑和同一 Windows 账户下继续操作。

### 仅首次生成请求时使用

在 Poise 仓库的 `codex/lightday-ios` 工作树内打开 PowerShell 7，运行以下命令，并在本机输入联系邮箱。脚本位于 [Poise 发布工具](Release/README.md)。若已确认使用 Git 邮箱，可在最后加 `-UseGitEmail`。

```powershell
Set-Location -LiteralPath (git rev-parse --show-toplevel)
& .\LightDay\Release\PoiseSigning.ps1 -Action csr
```

### 向苹果申请

1. 打开 [Certificates](https://developer.apple.com/account/resources/certificates/list)，点「＋」，选择 **Apple Distribution**，再点「Continue」。
2. 选择 `%LOCALAPPDATA%\PoiseSigning\Poise.certSigningRequest`，只上传这个申请文件。保留 `Poise.private.dpapi` 在本机。参见[苹果的证书签名请求说明](https://developer.apple.com/cn/help/account/certificates/create-a-certificate-signing-request/)。
3. 下载证书，保存为 `%LOCALAPPDATA%\PoiseSigning\distribution.cer`，检查文件名没有重复的 `.cer` 扩展名。
4. 打开 [Profiles](https://developer.apple.com/account/resources/profiles/list)，点「＋」，在 Distribution 下选择 **App Store Connect**。选择 `com.chenghao.lightday` 和刚签发的证书，名称可填 `Poise App Store`。下载后在同一目录保存为 `Poise.mobileprovision`。如更换证书或能力，按[描述文件说明](https://developer.apple.com/cn/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)重新生成。

### 在本机导出加密的分发证书

证书下载后，在同一工作树中运行以下命令。按提示在自己的终端输入两次相同的密码，至少 16 个字符。妥善保存这个密码，后续导入分发证书会用到它。

```powershell
Set-Location -LiteralPath (git rev-parse --show-toplevel)
& .\LightDay\Release\PoiseSigning.ps1 -Action p12
```

检查目录中已生成 `Poise.p12`。工具会核对证书类型、有效期、配对私钥和口令。遇到不匹配时请先检查下载的证书，保留原有申请和私钥。现有 `.p12` 不会被覆盖。

## 4　在 Poise 专属环境中准备签名

[Poise Release](https://github.com/cx8688688/iOS-app/blob/codex/lightday-ios/.github/workflows/poise-testflight.yml) 默认仅在标准 macOS 运行器上执行无签名 Release 归档。这一步不读取环境密钥。下一阶段启用实际签名前，到 [GitHub 环境设置](https://github.com/cx8688688/iOS-app/settings/environments) 打开 `poise-testflight`，核对部署规则为 **Selected branches and tags**，仅有 Branch 类型的 `codex/lightday-ios`，允许 0 个标签。

只有在同意向 GitHub 提供签名材料并审查工作流后，才在该环境的 **Environment secrets** 中配置下表。Base64 是编码，仍须当作密钥保管。不要把值写入仓库、工单、聊天、普通变量或日志。参见 [GitHub 的 Xcode 签名指南](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications)与[环境保护规则](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)。

| 使用阶段 | 环境密钥名称 | 本机来源 |
| --- | --- | --- |
| 分发签名 | `POISE_P12_BASE64` | `Poise.p12` 的 Base64 内容 |
| 分发签名 | `POISE_P12_PASSWORD` | 导出时设置的密码 |
| 分发签名 | `POISE_IOS_PROFILE_BASE64` | `Poise.mobileprovision` 的 Base64 内容 |
| 内部上传 | `POISE_ASC_PRIVATE_KEY_BASE64` | 上传用的 `.p8` 文件的 Base64 内容 |
| 内部上传 | `POISE_ASC_KEY_ID` | API 密钥的 Key ID |
| 内部上传 | `POISE_ASC_ISSUER_ID` | App Store Connect 的 Issuer ID |

**签名验证只用前三项。** 实际上传时才需要后三项。当前上传工具使用 App Store Connect 团队密钥，可在[用户和访问](https://appstoreconnect.apple.com/access/users)的「集成」中按需申请。仅上传构建可选 Developer 职能。团队密钥会作用于团队内的全部 App。GitHub 分支限制无法缩小苹果端的授权范围。请先确认接受这一范围，妥善备份仅可下载一次的密钥。参见[苹果的 API 权限说明](https://developer.apple.com/cn/help/app-store-connect/get-started/app-store-connect-api/)与[上传所需职能](https://developer.apple.com/cn/help/app-store-connect/manage-builds/upload-builds/)。

## 5　验证构建并安装内部测试版

发布入口是 Poise 分支中的 [request.txt](Release/request.txt)。该工作流使用分支推送触发，无需改动仓库默认分支。普通提交即使保留旧的发布值，也不会重复签名或上传。

| 文件的唯一内容 | 实际操作 |
| --- | --- |
| `verify` | 运行保护规则测试，检查无签名 iPhone Release 归档 |
| `sign` | 归档检查通过后验证分发签名，临时导出 IPA，完成后清理，不上传 |
| `upload-internal` | 归档检查通过后签名并上传，仅允许 TestFlight 内部测试 |

1. 准备好签名材料并确认授权后，由仓库所有者在 `codex/lightday-ios` 上调整请求。每次只推送一笔仅修改该文件的普通提交。先用 `sign` 检查，在 [GitHub Actions](https://github.com/cx8688688/iOS-app/actions?query=branch%3Acodex%2Flightday-ios) 确认签名通过后，再单独决定是否请求 `upload-internal`。
2. 流程使用运行序号作为构建号。上传结果不明确时，先到 App Store Connect 检查构建号和处理状态。重新运行旧任务只会执行无签名检查。如需重新申请同一操作，先独立提交 `verify`，再提交所需请求。
3. 等苹果处理完成，进入 [App Store Connect](https://appstoreconnect.apple.com/apps) 的「Poise → TestFlight」，按实际情况完成出口合规问答。建立[内部测试组](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/add-internal-testers/)，加入有权访问 Poise 的自己，再添加构建版本。
4. 在 iPhone 安装 [TestFlight](https://apps.apple.com/app/testflight/id899247664)，接受邀请并安装 Poise。按[设备验收清单](UITests/README.md)检查权限、离线记录和再次启动后的数据。内部测试版不用于公开上架。
