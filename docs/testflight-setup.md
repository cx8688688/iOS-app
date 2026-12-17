# Vigor 真机安装与验收指南

只有 Windows、iPhone 和 Apple Watch 时，可以用 GitHub 的 macOS 运行机归档，通过 TestFlight 安装。需要有效的 Apple Developer Program 会员和自己的 GitHub 仓库权限。设备最低为 iOS 17 和 watchOS 10。TestFlight 安装无需登记设备 UDID 或开启[开发者模式](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)。

**首次操作先完成第一节。** 如果两个标识能注册，再准备证书。账号密码、签名文件、密钥和 Base64 内容均不要放入聊天、仓库、截图或日志。签名材料与 Vigor 里填写的 AI 服务商 Key 相互独立。

| 在 [Vigor TestFlight](https://github.com/cx8688688/iOS-app/actions/workflows/ios-testflight.yml) 选择的操作 | 使用的 Apple 凭据 | 结果 |
| --- | --- | --- |
| `verify`（默认） | 无 | 构建并检查 iPhone 和内嵌手表的无签名 Release 归档，不能装机 |
| `sign` | 证书、密码、两份描述文件 | 临时签名、核对两端 HealthKit 权限、导出 IPA 后清理，不上传 |
| `upload-internal` | 签名四项加 API 三项 | 重新归档并上传仅供 TestFlight 内部测试的构建，后续需在 Apple 后台选择测试员 |

[工作流](../.github/workflows/ios-testflight.yml)在 `native/ios-app` 上变更工程配置、归档脚本或该工作流时自动执行无签名检查。普通推送不会触发签名或上传。当前验证结果见[项目进度](progress.md)。

## 一、注册两个 App ID，创建一条 App 记录

1. 登录 [Apple Developer](https://developer.apple.com/account/)，核对会员资格和团队。如有待接受的协议，请账户持有人先阅读并处理。
2. 打开 [Identifiers](https://developer.apple.com/account/resources/identifiers/list)，点「＋ → App IDs → App → Continue」。选 Explicit，按表分别创建两个标识。若同一团队已有对应标识，打开原记录核对即可。[Apple 注册说明](https://developer.apple.com/cn/help/account/identifiers/register-an-app-id/)

| Description 建议 | Bundle ID（逐字填写） | Capabilities |
| --- | --- | --- |
| Vigor iPhone | `com.chenghao.trainlog` | HealthKit |
| Vigor Watch | `com.chenghao.trainlog.watchkitapp` | HealthKit |

两个目标都只用基础 [HealthKit](https://developer.apple.com/documentation/healthkit/setting-up-healthkit)。保留临床记录、后台递送等额外选项为未选。若标识被其他团队占用，先暂停创建 App，统一修改 [project.yml](../ios/project.yml) 的两个 `PRODUCT_BUNDLE_IDENTIFIER` 和手表的 `INFOPLIST_KEY_WKCompanionAppBundleIdentifier`。手表标识以手机标识加 `.watchkitapp` 组成。改完重新跑 `verify`。

在 [App Store Connect → App](https://appstoreconnect.apple.com/apps) 打开已有记录，在「App 信息」核对套装 ID。只有尚未创建记录时才点「＋ → 新建 App」。手表随 iOS 构建上传，只创建一条记录。[新建 App](https://developer.apple.com/cn/help/app-store-connect/create-an-app-record/add-a-new-app/) · [手表 App](https://developer.apple.com/cn/help/app-store-connect/create-an-app-record/add-watchos-app-information/) · [字段与修改限制](https://developer.apple.com/cn/help/app-store-connect/reference/app-information/app-and-compliance-information/)

| 字段 | 建议填写 | 创建前核对 |
| --- | --- | --- |
| 平台 | iOS | 选择手机主应用 |
| 名称 | 使用已选定的商店名称 | 首次提审前可修改。[工程](../ios/project.yml)中手机和手表的显示名均为 `Vigor` |
| 主要语言 | 简体中文 | 用于商店信息 |
| 套装 ID | `com.chenghao.trainlog` | 首次上传构建后无法更改，勿选带 `.watchkitapp` 的标识 |
| SKU | `VIGOR-IOS-001` | 仅供内部识别，团队内唯一，创建记录后无法更改 |
| 用户访问权限 | 仅自己管理的团队可选完全访问权限 | 团队有其他成员时按需限制访问。测试员另在 TestFlight 中添加 |

看到[「准备提交」](https://developer.apple.com/cn/help/app-store-connect/reference/app-information/app-and-submission-statuses/)就说明记录已创建。进行 TestFlight 内测可继续准备证书，无需先提交 App Store 审核。

## 二、在 Windows 准备一张分发证书和两份描述文件

如果已有有效的 Apple Distribution 证书及对应的带私钥 P12，可跳过生成步骤。把 P12 的副本命名为 `Vigor.p12` 放到本机 `%LOCALAPPDATA%\VigorSigning` 目录，沿用它的密码。只持有 `.cer` 无法还原私钥。不要为此撤销其他应用正在使用的证书。

在 PowerShell 中运行以下命令。[本机脚本](../ios/ci_scripts/prepare_signing.py)需要 Python 3.9+ 和 OpenSSL，可使用 Git for Windows 随附的 OpenSSL。它只在本地处理文件。

```powershell
cd H:\document\IOSAPP
.\.venv\Scripts\Activate.ps1
python -B .\ios\ci_scripts\prepare_signing.py csr
```

- 填写邮箱，另设 16 至 128 位签名文件密码，使用不含空格的英文字符、数字或符号。密码输入不回显，保存在自己的密码管理器里。
- 按 Win + R，粘贴 `%LOCALAPPDATA%\VigorSigning` 后回车。也可在 PowerShell 中执行 `explorer.exe "$env:LOCALAPPDATA\VigorSigning"`。只将 `Vigor.certSigningRequest` 提交到 [Certificates → ＋ → Apple Distribution](https://developer.apple.com/account/resources/certificates/list)，下载证书到同一目录并命名为 `distribution.cer`。确认 Windows 已显示文件扩展名。将加密私钥 `Vigor.key` 留在本机并妥善备份。[Apple 的证书请求说明](https://developer.apple.com/cn/help/account/certificates/create-a-certificate-signing-request/)
- 在同一个 PowerShell 窗口继续执行以下命令，输入刚才设置的密码。成功后得到 `Vigor.p12`。脚本会拒绝覆盖已有文件。

```powershell
python -B .\ios\ci_scripts\prepare_signing.py p12
```

打开 [Profiles](https://developer.apple.com/account/resources/profiles/list)，点「＋ → Distribution → App Store Connect」。分别选手机和手表 App ID，**都选刚才同一张分发证书**。给描述文件起不同名称，下载到上述目录，分别重命名为 `iPhone.mobileprovision` 和 `Watch.mobileprovision`。如果之后修改了 HealthKit 能力或证书，重新生成受影响的描述文件。[Apple 描述文件说明](https://developer.apple.com/cn/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)

## 三、配置 GitHub 环境，先只验证签名

1. 打开[仓库 Environments](https://github.com/cx8688688/iOS-app/settings/environments)，新建或编辑 `vigor-testflight`。在 Deployment branches and tags 选择 Selected branches and tags，添加 **Branch** 规则 `native/ios-app`，不要加通配符或 Tag。保存后再配置 Environment secrets。[GitHub 环境设置](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)
2. 这是公开仓库。保护该分支的写入权限，运行前核对提交和工作流。密钥只放在上述环境的 Secrets 里。不要把值放进 Variables、工作流输入、源码或提交信息。Base64 可以还原原文件。
3. 以下命令使用本机 [GitHub CLI](https://cli.github.com/manual/gh_secret_set)，将文件转为单行 Base64 后通过管道传入指定环境。先运行 `gh auth status`，如未登录或登录过期，使用 [浏览器登录](https://cli.github.com/manual/gh_auth_login)命令 `gh auth login --hostname github.com --git-protocol https --web` 登录仓库所有者账号。确认账号和环境后逐行执行，遇到错误先停下。重复执行会替换同名值。

```powershell
cd H:\document\IOSAPP
.\.venv\Scripts\Activate.ps1
$folder = Join-Path $env:LOCALAPPDATA 'VigorSigning'
$repo = 'cx8688688/iOS-app'
$environment = 'vigor-testflight'
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$folder\Vigor.p12")) | gh secret set P12_BASE64 --env $environment --repo $repo
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$folder\iPhone.mobileprovision")) | gh secret set IOS_PROFILE_BASE64 --env $environment --repo $repo
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$folder\Watch.mobileprovision")) | gh secret set WATCH_PROFILE_BASE64 --env $environment --repo $repo
gh secret set P12_PASSWORD --env $environment --repo $repo
gh secret list --env $environment --repo $repo
```

在 `P12_PASSWORD` 提示中输入生成 P12 时用的密码。核对环境中有上述四个名称，无需另填 Team ID。[归档脚本](../ios/ci_scripts/testflight.py)从描述文件读取团队、证书和两个标识，并在临时钥匙串中导入证书。

准备好后，由仓库所有者打开 [Actions → Vigor TestFlight](https://github.com/cx8688688/iOS-app/actions/workflows/ios-testflight.yml)，点击 Run workflow，选择 `native/ios-app`。先用 `verify` 确认当前提交，再单独运行一次 `sign`。核对 **Manual signing and internal TestFlight** 任务显示成功，并看到 `Signed export succeeded`。签名任务显示 `skipped` 说明这次没有执行签名。所有临时安装包会被清理。

## 四、确定要装机时再上传

`sign` 成功后，只有手动运行 `upload-internal` 才会向 Apple 发送构建。先检查是否已有开启自动分发的内部组，避免上传后自动通知其他测试员。核对[权限用途](../ios/project.yml)、[隐私清单](../ios/Shared/PrivacyInfo.xcprivacy)、实际 AI 数据流和出口合规。两端 `ITSAppUsesNonExemptEncryption` 当前均为 `false`，应据实核对 [Apple 的加密声明](https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption)。

1. 进入 [App Store Connect → 用户和访问](https://appstoreconnect.apple.com/access/users)，点「集成 → App Store Connect API」。若看到「请求访问权限」，先由账户持有人处理。
2. 选择「团队密钥 → ＋」，例如取名 `Vigor Internal Upload`，职能选「开发者」。该权限可[上传构建](https://developer.apple.com/cn/help/app-store-connect/manage-builds/upload-builds/)。团队密钥的权限覆盖团队内所有 App，注意控制使用范围。[Apple API 密钥管理](https://developer.apple.com/cn/help/app-store-connect/get-started/app-store-connect-api/)
3. 在「团队密钥」顶部点 [Issuer ID 旁的复制按钮](https://developer.apple.com/documentation/appstoreconnectapi/generating-tokens-for-api-requests)。它是 36 位 UUID，分为 `8-4-4-4-12` 五段。密钥所在行的 Key ID 为 10 位。下载一次性提供的 `.p8`，安全备份，再将本机使用的副本放到 `%LOCALAPPDATA%\VigorSigning\AuthKey.p8`。
4. 用同一个环境保存以下三项。在终端的交互提示中分别填 Key ID 和 Issuer ID。若只需更正 Issuer ID，先设置 `$repo` 和 `$environment`，然后从 `$secure` 开始执行。格式检查不通过时保留环境中的原值。

```powershell
cd H:\document\IOSAPP
.\.venv\Scripts\Activate.ps1
$folder = Join-Path $env:LOCALAPPDATA 'VigorSigning'
$repo = 'cx8688688/iOS-app'
$environment = 'vigor-testflight'
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$folder\AuthKey.p8")) | gh secret set ASC_PRIVATE_KEY_BASE64 --env $environment --repo $repo
gh secret set ASC_KEY_ID --env $environment --repo $repo
$secure = Read-Host -AsSecureString 'Issuer ID (8-4-4-4-12)'
try {
    $issuer = [System.Net.NetworkCredential]::new('', $secure).Password.Trim()
    $id = [Guid]::Empty
    if ($issuer.Length -ne 36 -or -not [Guid]::TryParseExact($issuer, 'D', [ref]$id) -or $id -eq [Guid]::Empty) {
        throw 'Invalid Issuer ID'
    }
    $issuer | gh secret set ASC_ISSUER_ID --env $environment --repo $repo
    if ($LASTEXITCODE -ne 0) { throw 'Could not save Issuer ID' }
} finally {
    $secure.Dispose()
    $issuer = $null
    $id = [Guid]::Empty
}
gh secret list --env $environment --repo $repo
```

核对七个名称和当前提交。确认准备上传后，在 Vigor TestFlight 工作流新开一次 Run workflow，选 `native/ios-app` 和 `upload-internal`。构建号使用本工作流的[运行序号](https://docs.github.com/en/actions/reference/workflows-and-actions/variables)。脚本会在归档前检查三项上传凭据的格式。相同运行的 Re-run 会沿用构建号，脚本会拒绝重复上传。

### 核对上传状态

在 [Vigor TestFlight status](https://github.com/cx8688688/iOS-app/actions/workflows/ios-testflight-status.yml) 选择 `native/ios-app`，填写要查的构建号，如 `10`。此工作流通常向 Apple 发送两次 GET 请求，核对手机的套装 ID 和[该构建的上传记录](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-builduploads)。它不读取签名文件、不上传、不邀请测试员，也不占用上传工作流的构建号。

若上传中断，先查原构建号。`VALID_INTERNAL_ONLY` 表示该构建已处理完成且仅供内测。`PROCESSING` 表示仍在处理。`NOT_FOUND` 只代表查询时没有匹配记录。遇到 `Invalid ASC_ISSUER_ID`，说明查询在发出请求前中止，需从「团队密钥」顶部重新复制 36 位 Issuer ID，单独更新这一项。

若某一步返回 HTTP 5xx，脚本会保留原筛选条件，去掉附加字段再查一次。遇到 HTTP 403 时不重试被拒绝的请求。如果上传记录接口返回 403 或持续返回 5xx，脚本会用相同的权限，按同一 App 和构建号核对[构建列表](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-builds)。整个流程最多六次 GET 请求。`UPLOAD_UNKNOWN_NO_BUILD` 说明列表中没有匹配构建，上传状态仍未知。不要据此重传。

也可以在 [App Store Connect](https://appstoreconnect.apple.com/apps) 打开对应 App，点「TestFlight」，在侧栏选择 iOS，展开「构建上传」，将右上角的筛选切换到「所有状态」。按构建号查找，点状态可查看详情。[Apple 操作说明](https://developer.apple.com/cn/help/app-store-connect/manage-builds/view-builds-and-metadata/) 若查不到或状态不明确，先核对任务日志和邮件通知，暂缓再次上传。

### 首次安装到自己的设备

1. 在 [App Store Connect](https://appstoreconnect.apple.com/apps) 按商店名称打开已有记录，进入「TestFlight」。找到这次上传的构建号，核对「内部」标记。若[构建上传状态](https://developer.apple.com/cn/help/app-store-connect/reference/app-uploads/build-upload-statuses/)仍为「正在处理」，等 Apple 处理完成。若显示「失败」，点开对应记录查看原因，先不要重复上传。
2. 在「内部测试」旁点「＋」，创建个人测试组，取消勾选「启用自动分发」。如已有仅自己的测试组，直接使用。点「添加构建版本」，选刚才核对的构建。如果页面要求填写测试内容，可填「验证手机和手表配对、训练回传、AI 周计划、拍照记餐与本机健康分析」。
3. 在该组点「邀请测试员」，只选择自己的 App Store Connect 用户。若已加入该组，无需再次邀请。[Apple 内部测试说明](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/add-internal-testers/)
4. 在配对手表的 iPhone 上安装 [TestFlight](https://testflight.apple.com/)，从邀请邮件接受测试，先装手机端。再回到 TestFlight 的 App 详情，在「信息」中的 Apple Watch 区域点安装或更新。核对手机及手表上的版本。内部测试构建有效期最长 90 天。

### 遇到问题时

遇到 Xcode 签名错误时，脚本在公开日志里给出失败阶段、退出码及能识别的目标和错误类别，隐藏原始诊断内容。排查时提供运行链接和公开报错即可，签名材料留在自己手中。

| 现象 | 先检查 |
| --- | --- |
| Git 能推送，GitHub CLI 却提示登录失败 | 用 `gh api user --jq .login` 检查。若提示无法解析 `api.github.com`，先检查 GitHub CLI 的网络和 DNS 分流，恢复后再判断是否需要重新登录 |
| 找不到 Run workflow 或签名任务跳过 | 用仓库所有者登录，核对分支为 `native/ios-app`，操作选 `sign`。推送和 `verify` 时跳过签名属于预期行为 |
| 提示 `Missing environment secret` | 在 `vigor-testflight` 下核对缺失名称，检查是否误填成 Variable，核对分支规则 |
| P12 导入失败 | 确认证书和本机私钥配套，`P12_PASSWORD` 与导出密码一致。密码应直接填写，文件需转 Base64 |
| 两端都报 `profile not found` | 检查运行机上安装的描述文件、归档设置和导出配置是否使用了 Apple 原样签发的 UUID，包括字母大小写 |
| `Invalid signed entitlements` | 核对 `codesign --display --entitlements - --xml` 是否返回可解析的权限清单。默认的可读文本不能直接交给 plist 解析器。[Apple 的签名权限说明](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles) |
| 提示描述文件、证书或 HealthKit 不匹配 | 核对两个 App ID、分发类型和证书。修改能力后应下载新描述文件，更新环境中对应的值 |
| 上传成功但手机没有构建 | 先看 App Store Connect 的处理状态和合规提示，再核对内部组、构建版本及邀请邮箱 |

## 五、真机验收清单

**第一次安装**可以先不配置 AI。若已允许向苹果健康写入数据，请用实际餐食和训练进行验证，避免写入虚构记录。

1. 在 iPhone 点「计划 → ＋ → 新建空白模板」，添加一个动作和一组训练后保存。到「主页 → 记一餐 → 手动填写」保存一餐，重新打开手机应用，确认模板和餐食都在。
2. 打开手表上的 Vigor，在手机点「自己 → Apple Watch」同步模板。在手表选刚保存的模板，完成一组，点「结束并同步」。
3. 等待同步后在手机「记录 → 训练历史」核对仅有一场对应的训练。若手表仍显示「待回传」，重连后点「重试」，确认没有重复入库。后续更新保留旧版安装和数据，验证覆盖升级。

**日常试用**时，观察 AI 周计划要改几处才能开练、拍照后哪些食物或份量常需修正、今日状态能否解释热量变化。对照手表断连重连、锁屏及耳机播报的实际体验。平时只需记下卡住的步骤和是否能恢复。

**复现问题**时记录设备、版本和构建号、操作、预期与实际结果。用虚构数据复现时，先关闭对苹果健康的写入权限。测试 AI 时使用不含个人信息的照片，真实服务商请求可能产生费用。反馈时隐藏密钥、原始照片、身份和健康信息。

| 检查 | 操作 | 预期结果 |
| --- | --- | --- |
| 启动和升级 | 空白安装一次，另用有周计划、训练和餐食的旧版覆盖安装 | 空库没有虚构记录。升级保留七天、模板、历史和餐食，旧版通用 Key 需在确认地址后重新输入 |
| 云端测试 | 在「自己 → AI 引擎与视觉模型」选择云端。填写 Key 后先测文本，再测视觉。改动地址、模型，尝试取消测试 | 显示文字或色块识别结果和耗时。改配置清空旧结果，切地址不串用密钥。每次测试可能消耗少量额度。未点保存不改变生效配置 |
| Apple 智能 | 切到本机，重新检查状态。分开测试本机文字和图片，保存后试记餐、计划截图、随手记和周计划。缺少视觉能力时核对提示 | 本机无需 Key，不可用时仍能手工记录。支持图片时可在本机识别。改用云端需显式选择并再次核对确认，下一次回到本机 |
| 发送边界 | 在云端模式无 Key 打开周计划，取消发送。配置测试用接口后从身体年龄打开提问，核对预览 | 无 Key 时不能向云端发送，取消不请求。计划和提问不会附带健康指标、年龄结果、心理自评、预算或历史 |
| 周计划 | 选每周 3 天，填「周三休息」，生成后调换两天，编辑动作、组别和休息，再启用 | 逐一核对七天、训练天数及自然语言要求。替换前有确认，取消保留原计划。重启后从训练日打开对应模板 |
| 减重方案与异常 | 用测试档案尝试只启用本机目标，再分别模拟服务拒绝、无效结果和第二次请求失败 | 本机模式不联网。无效计划不能启用，饮食建议失败仍能核对已生成的训练计划 |
| 记一餐 | 拒绝相机后改选相册，试竖拍、横拍、无网、移除图片与纯文字。估算后选半份，再选一份 | 拍照或选图后先预览。按原估算换算，半份再切回一份可恢复数值，不知道的营养素仍为空。手动方式可独立使用 |
| 保存及删除 | 补记昨天的一餐，快速重复点击保存。分别测试允许及拒绝写膳食能量，删除本机测试记录 | 只入库一次且日期正确。健康写入失败提示本机已保存。删除需确认，已写入健康 App 的记录单独管理 |
| 健康分析 | 拒绝、部分授权、撤回授权后刷新，切换到前台并跨过零点；核对重叠睡眠与七日柱图 | 无记录与记录为 0 可区分。重叠睡眠只计一次，均值只含有记录的日期。缺睡眠或静息心率不评分，健康体重不覆盖档案 |
| 心理状态 | 不连接苹果健康记录三项感受，修改今天，再补记昨天。重开应用，切换 7 天和 28 天。允许睡眠读取后核对同日记录。尝试取消删除 | 一天仅一条，缺项留空。首页只显示是否记录。两组各至少 2 个配对日时显示分组均值，未记录的日期不参与。确认删除后不再计入趋势 |
| 身体年龄 | 从第 16 号直接覆盖升级，查看旧版心肺记录。核对带入的腰围、静息心率和运动问卷，再选部分苹果健康读取权限。手动修改或清空其中一项，刷新 | 旧记录可打开。优先采用较新的可读数据，历史值注明日期，缺项留空，编辑不被覆盖。健康和手表训练重叠时段只计算一次 |
| 生活方式周趋势 | 填入至少两类三项，检查各项、保存后重开。修改当日记录时取消覆盖，再确认更新。隔日复测 | 各项加减之和与档案年龄相加等于显示值。心肺年龄边界独立。取消覆盖不改记录，确认后当天仍只有一份新评估，空周不补值。苹果健康没有新增写入 |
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

## 可选的 Mac 路径

有 Mac 时，按[工程指南](../ios/README.md)生成工程，在 Xcode 的 Accounts 中登录，给 `TrainLog` 和 `TrainLogWatch` 选择同一团队和自动签名，核对两端 HealthKit。按 [Apple 真机运行说明](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)完成配对和开发者模式设置，分别在 iPhone 和手表上 Run。重新生成工程可能重置手动设置。

[Xcode Cloud](https://developer.apple.com/documentation/xcode/configuring-your-first-xcode-cloud-workflow/) 是独立服务。项目里的 [ci_post_clone.sh](../ios/ci_scripts/ci_post_clone.sh) 仅负责生成工程，GitHub 装机流程不依赖该服务。
