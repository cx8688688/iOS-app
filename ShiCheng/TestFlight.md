# 拾城 TestFlight 内部测试

在[开发进度](progress.md)核对最新构建、Apple 处理状态和待验收项。[签名与上传记录](https://github.com/cx8688688/iOS-app/actions/runs/49992270591)只用于核对本次操作。请从 TestFlight 安装，不需要自行下载 IPA。

## 在 iPhone 上安装

1. **核对构建。** 在 [App Store Connect](https://appstoreconnect.apple.com/apps) 打开「拾城 → TestFlight → iOS」，找到版本 0.2.0 下的构建 2。核对套装 ID 为 `com.chenghao.shicheng`，分发范围为仅供内部使用。商店版本 1.0 由 App Store 的版本页面单独管理。
2. **核对出口合规。** 如出现缺少出口合规信息的提示，在构建旁点「管理」，由负责账号按实际功能回答。当前工程使用系统框架，核查 App 与 Core 源码及依赖未发现自带加密库或自定义加密算法。若只使用 Apple 操作系统提供的加密功能，[Apple 说明无需上传加密文稿](https://developer.apple.com/cn/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/)。问卷仍需有权限的账号确认并保存，详见[内测构建的合规操作](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/provide-export-compliance-information-for-beta-builds/)。
3. **建立手动分发的内部组。** 构建可分发后，点「内部测试」旁的加号，建立测试组，取消「启用自动分发」。若已有仅供本人使用的手动组可直接沿用。在组内点「添加构建版本」，选择 0.2.0（2），按提示填写测试重点并保存。按 [Apple 内部测试员说明](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/add-internal-testers/)只选择本人有拾城访问权限的账号。
4. **接受邀请并安装。** 在 iPhone 打开内部测试邀请邮件，在 TestFlight 接受邀请并安装。若只见「兑换」或列表为空，先检查 Apple 处理状态、合规信息、组内构建、测试员邮箱及邀请是否已接受。不需要重新上传同一构建。
5. **验收。** 在「护照」右上角的关于页长按复制版本和构建号。先不允许定位，走完钟楼、西街、开元寺三站，重启核对打卡与徽章。再按[真机清单](UITests/README.md)验证定位、路线重排、选图和分享。反馈问题时附机型、iOS 版本及复现步骤，避免提供私人位置与照片。

## 后续维护

- 已有 Apple Developer 精确标识 `ShiCheng iOS` 和拾城的 [App Store Connect 分发描述文件](https://developer.apple.com/cn/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)。证书同名时以指纹和私钥签名测试为准。不要撤销其他应用仍在用的证书。
- 远程签名、只读查询和上传分别执行，见[发布脚本与操作条件](Release/README.md)。签名材料和团队密钥原件应在仓库外妥善备份，禁止将密钥、证书、私钥、密码或其编码放进聊天、日志与 Git 历史。
- 后续[上传新构建](https://developer.apple.com/cn/help/app-store-connect/manage-builds/upload-builds/)前核对新版本、可用构建号和分发范围，另行确认上传授权。仅供内部使用的构建不能用于外测或公开发布。
