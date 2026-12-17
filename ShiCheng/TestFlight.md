# 从 Windows 到拾城真机内测

在[开发进度](progress.md)核对最近一次成功构建及尚待完成的步骤。已有的拾城标识和 App 记录可以继续使用。以下操作不涉及其他应用。

## 已有记录

| 位置 | 已核对的信息 |
| --- | --- |
| [Apple Developer 标识符](https://developer.apple.com/account/resources/identifiers/list) | `ShiCheng iOS`，精确套装 ID 为 `com.chenghao.shicheng`，只含 iPhone 应用 |
| [App Store Connect](https://appstoreconnect.apple.com/apps) | 账户页面已有「拾城」，截图显示商店版本 iOS 1.0 准备提交。上传前在「App 信息」再次对照套装 ID |
| [工程](project.yml) | 内部验证版本 0.2.0，构建号 2。商店页面的版本号不代表此构建已经上传 |

## 分发签名

拾城使用单独的 [App Store Connect 描述文件](https://developer.apple.com/cn/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)。证书同名时核对描述文件中允许的证书与本机 P12 内的证书指纹，再通过私钥签名测试。只在到期、换证或标识与能力发生变化时按需更新。不要为了拾城撤销其他应用正在使用的证书。

Windows 侧准备和远程验证步骤见[签名与归档](Release/README.md)。签名任务在临时 Mac 上归档、导出并解包复核，随后清理临时文件。它没有上传步骤，也不会给测试员发邀请。请保管好自己的签名材料，勿将内容、密码、密钥或其编码粘贴到聊天、日志、截图或仓库。

## 首次内部测试

1. **上传前单独确认。** 核对拾城的 App 记录、预期内测版本、可用构建号和上传权限。若要对应商店 1.0 版本，先统一工程的版本设置并重做验证。Apple 根据套装 ID 和版本号关联记录，[构建版本号用于区分上传](https://developer.apple.com/cn/help/app-store-connect/manage-builds/upload-builds/)。
2. **授权后再打包上传。** 重新生成并验证供内部测试的包，留存上传回执。若上传中断，先查看 App Store Connect 的处理状态再决定是否重试。构建经过 Apple 处理才会显示，按实际情况处理出口合规等提示。
3. **手动加入内部组。** 进入「拾城 → TestFlight → 内部测试」，按 [Apple 内部测试员说明](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/add-internal-testers/)选择或建立内部组，首次建议关闭自动分发。确认测试范围后添加构建并用有权限的本人账号安装。仅供内部使用的构建不能用于外部测试或公开发布。
4. **真机验收。** 在「护照」右上角的关于页长按复制版本与构建号，依照[真机清单](UITests/README.md)检查定位、步行导航、断点续走、选图和分享。反馈时附机型、iOS 版本和复现步骤，避免提供私人位置与照片。TestFlight 可验证后续修复，实时断点调试另需配对的 Xcode 环境。
