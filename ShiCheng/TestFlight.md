# 从 Windows 到拾城真机内测

现有[远程工作流](https://github.com/cx8688688/iOS-app/blob/codex/shicheng-ios/.github/workflows/shicheng-ios.yml)在临时 Mac 上执行自动构建、模拟器测试和无签名归档。它没有 Apple 账户权限，无法安装到手机。当前注册与签名进度以[开发进度](progress.md)为准。

## 首次注册

| 位置 | 填写建议 |
| --- | --- |
| Apple Developer 的 Identifiers | App IDs → App → Explicit，描述可用 `ShiCheng iOS`，Bundle ID 填 `com.chenghao.shicheng` |
| App Store Connect 的 App → 新建 App | 平台选 iOS，名称暂用「拾城」，主要语言选简体中文，套装 ID 选刚注册的一项，SKU 建议 `SHICHENG-IOS-001` |
| 用户访问权限 | 按团队需要限定能管理此 App 的成员。内部测试员在 TestFlight 里单独添加 |

1. 先在正确团队的[标识符页面](https://developer.apple.com/account/resources/identifiers/list)按 Apple 的[精确 App ID 注册说明](https://developer.apple.com/cn/help/account/identifiers/register-an-app-id/)检查可用性。当前仅有一个 iPhone 应用目标，不用为单元测试或 UI 测试单独注册。它没有手表扩展、健康数据、推送或后台定位功能。
2. 在 [App Store Connect](https://appstoreconnect.apple.com/apps) 依照[添加新 App](https://developer.apple.com/cn/help/app-store-connect/create-an-app-record/add-a-new-app/)创建记录。若无法新建，检查是否有账户持有人、管理或 App 管理权限，以及账户持有人是否已在「商务」接受最新协议。名称、标识和 SKU 均须在创建页面确认可用性。若只需改商店名称，先核对中文展示名。若套装 ID 被占用，先定下替代值，再同步 [project.yml](project.yml)、[Xcode 工程](ShiCheng.xcodeproj/project.pbxproj)中应用与两项测试的标识、[检查脚本](Release/ci.py)和[测试](Release/test_ci.py)，重跑远程验证。
3. 后续只需告知标识和记录是否创建成功。不要把账号密码、私钥、证书、描述文件或它们的 Base64 内容发到聊天、截图或仓库里。

## 内测准备

- Apple 侧若采用手动签名，使用同一团队有效的 Apple Distribution 证书及配对的私钥，给拾城的精确 App ID 单独生成一份 [App Store Connect 分发描述文件](https://developer.apple.com/cn/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)。先确认可用证书的私钥仍由本人保管，不要撤销其他应用正在使用的证书。其他应用的描述文件不匹配拾城的 ID。
- 远程签名和上传需要另外授权并配置独立的受保护环境。届时先仅签名和验证导出包，再按授权使用未上传过的构建号[上传内部版本](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)。当前分支只执行无签名验证，普通推送不会发布。
- 构建完成处理后，按 Apple [内部测试员说明](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/add-internal-testers/)创建手动分发的内部组，先用有访问权限的本人账号安装。执行[真机清单](UITests/README.md)，从「护照」右上角的关于页长按复制版本与构建号。记录机型、系统、操作顺序及预期与实际差异。TestFlight 适合通过新构建验证修复。需要实时断点时，另需与测试设备配对的 Xcode 调试环境。
