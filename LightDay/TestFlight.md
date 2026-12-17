# 从 Windows 把 Poise 装到自己的 iPhone

先查看[当前进度](progress.md)。已上传的构建版本可从[第 5 步](#install)检查苹果处理状态及安装。首次配置从下面的应用标识开始。请勿在聊天、截图或代码中提供口令、密钥和签名文件。

**已安装 Poise 时直接更新。** 在「TestFlight → Poise」核对构建号，点「更新」。请保留现有应用，卸载会移除本机日记。若尚未看到新版，按第 5 步检查该构建的出口合规状态和原内部群组的分发设置，不用重新申请证书或重复创建群组。参考 [TestFlight 更新说明](https://testflight.apple.com/)。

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

<a id="install"></a>

## 5　验证构建并安装内部测试版

发布入口是 Poise 分支中的 [request.txt](Release/request.txt)。该工作流使用分支推送触发，无需改动仓库默认分支。普通提交即使保留旧的发布值，也不会重复签名或上传。

| 文件的唯一内容 | 实际操作 |
| --- | --- |
| `verify` | 运行保护规则测试，检查无签名 iPhone Release 归档 |
| `sign` | 归档检查通过后验证分发签名，临时导出 IPA，完成后清理，不上传 |
| `upload-internal` | 归档检查通过后签名并上传，仅允许 TestFlight 内部测试 |

1. 准备好签名材料并确认授权后，由仓库所有者在 `codex/lightday-ios` 上调整请求。每次只推送一笔仅修改该文件的普通提交。先用 `sign` 检查，在 [GitHub Actions](https://github.com/cx8688688/iOS-app/actions?query=branch%3Acodex%2Flightday-ios) 确认签名通过后，再单独决定是否请求 `upload-internal`。
2. 流程使用运行序号作为构建号。上传结果不明确时，先到 App Store Connect 检查构建号和处理状态。重新运行旧任务只会执行无签名检查。如需重新申请同一操作，先独立提交 `verify`，再提交所需请求。
3. 打开 [App Store Connect](https://appstoreconnect.apple.com/apps)，进入「Poise → TestFlight → iOS」。在「构建版本上传」中找对应构建号。若[上传状态](https://developer.apple.com/cn/help/app-store-connect/manage-builds/view-builds-and-metadata/)为「正在处理」，等处理完成再继续。若上传失败，先查看原因。不要重复提交同一构建。
4. 展开版本号，核对构建号和「内部」标记。若显示「缺少出口合规证明」，点「管理」，按当前构建实际使用的加密功能回答[苹果的合规问题](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/provide-export-compliance-information-for-beta-builds/)。本版联网采用系统 HTTPS，凭据保存在 iOS 钥匙串，未引入额外的加密算法库。请按[加密说明](https://developer.apple.com/cn/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/)核实当前问题的措辞。如已可供内部测试，直接进入下一步。
5. 在「内部测试」中选一个仅包含自己的群组，或点「＋」创建。若希望每次手动选版本，取消勾选「启用自动分发」。先看现有群组的「构建版本」，若已包含目标构建且显示「正在测试」，可以直接在手机更新。仅在缺少该构建时点「添加构建版本」，选择对应构建并填写测试内容。点「邀请测试员」时只选择自己。如果已加入群组并分发该构建，可跳过相应步骤。详见[添加内部测试员](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/add-internal-testers/)。
6. 已安装旧版时，在 iPhone 的 TestFlight 打开 Poise，点「更新」，保留本机日记。更新后打开 Poise 设置页核对版本和构建号。首次使用时，在 iPhone 上安装 [TestFlight](https://apps.apple.com/app/testflight/id899247664)，在手机上打开邀请邮件并接受，找到 Poise 后点「安装」。首次打开可跳过健康授权，试记一杯水，退出后重新打开确认记录还在。更多检查见[设备验收清单](UITests/README.md)。
