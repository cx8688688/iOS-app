# ShiCheng Xcode Cloud 脚本

Xcode Cloud 会在 `ShiCheng.xcodeproj` 同级目录下自动发现并执行本目录中的钩子脚本：

- `ci_post_clone.sh`：拉取代码后打印分支、提交、构建号与 Xcode 版本，校验 `App/Info.plist`（免出口合规声明）、`App/PrivacyInfo.xcprivacy`、`Core/Guidebook.json` 与 `Core/Beijing.json`。
- `ci_post_xcodebuild.sh`：在 `archive` 动作完成后调用 [ci.py](../Release/ci.py) 核对 `ShiCheng.app` 的架构（`arm64`）、Bundle ID、显示名称、出口合规声明、隐私清单、可选签名描述文件及 481 个北京地点数据，防止异常归档进入 TestFlight。

## 维护要求

- 脚本必须保持 **LF 换行**（由本目录 `.gitattributes` 锁定）与 **可执行权限（`100755`）**；在 Windows 上修改或新增脚本后，用 `git update-index --chmod=+x ShiCheng/ci_scripts/<脚本>` 确认权限。
- 完整接入步骤见 [XcodeCloud.md](../Release/XcodeCloud.md)。
