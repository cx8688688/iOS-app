# 拾城 TestFlight 内部测试

北京版 0.3.0（3）已通过[原生回归与无签名归档](https://github.com/cx8688688/iOS-app/actions/runs/50009667357)。[只读核对](https://github.com/cx8688688/iOS-app/actions/runs/50016779304/job/154179928883)确认应用名称与套装 ID 匹配，同时发现有自动接收构建的内部测试员。流程在查验构建号前停止，已[恢复仅校验](https://github.com/cx8688688/iOS-app/actions/runs/50017022412)。本次未签名、未上传，没有改动群组、邀请测试员或提交审核。

## 现在可做的检查

1. 打开 [App Store Connect](https://appstoreconnect.apple.com/apps)，进入「拾城 → TestFlight → 内部测试」，逐个查看内部群组的自动分发设置和测试员。按 [Apple 的说明](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/add-internal-testers/)，启用自动分发的群组会把新构建提供给组内所有测试员。只新建一个手动群组并不能消除原组的自动分发。
2. 当前结果表明至少有一人可自动接收，检查未返回具体人数或身份。无需共享姓名、邮箱或密钥。先确认接收范围。若保持原定的零自动接收人条件，须等该条件满足后重新只读检查，再核对构建号 3 是否可用。不要重跑旧任务。
3. 手机上已确认安装[泉州版 0.2.0（2）](https://github.com/cx8688688/iOS-app/actions/runs/49992270591)。保留现有安装与护照。北京版目前可在 Mac 模拟器或[浏览器体验版](Preview/README.md)试走，浏览器记录与手机分开保存。

## 上传成功后的检查

1. **核对构建。** 在「拾城 → TestFlight → iOS」找到相应构建。核对套装 ID 为 `com.chenghao.shicheng`，处理结果为 `VALID`，分发范围为 `INTERNAL_ONLY`。另行核实内部可用状态。App Store 版本页面中的 1.0 由商店单独管理。
2. **核对出口合规。** 如出现缺少出口合规信息的提示，在构建旁点「管理」，由负责账号按实际功能回答。当前工程使用系统框架，核查 App 与 Core 源码及依赖未发现自带加密库或自定义加密算法。若只使用 Apple 操作系统提供的加密功能，[Apple 说明无需上传加密文稿](https://developer.apple.com/cn/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/)。问卷仍需有权限的账号确认并保存，详见[内测构建的合规操作](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/provide-export-compliance-information-for-beta-builds/)。
3. **手动分发。** 需确认接收范围后再操作。若沿用仅供本人使用的手动组，可在群组内点「添加构建版本」，选择已核对的版本并填写测试重点。用已接受邀请的账号在 iPhone 的 TestFlight 中更新，无需卸载旧版。若未见更新，检查 Apple 处理与合规状态、群组中的可用构建和登录账号，避免重复上传。

## 更新后先试这几步

1. **保留旧护照。** 版本可用后，从 TestFlight 直接更新，保留本机数据。打开「护照」右上角的关于页，核对 0.3.0（3）。先确认原泉州路线、手记和收藏还在，再点「发现」右上角的城市名切到北京。全新护照直接进入北京。
2. **任选一种玩法。** 寻古线在东北角楼找金顶，到神武门数门洞，最后走到景山南门外。摄影线在鼓楼、烟袋斜街和银锭桥各选一个镜头，走完后在护照里制作纪念票。寻味线在鲜鱼口从炒肝切换到驴打滚，点右上角书签可单独收藏。拍照、定位和消费都可以跳过。
3. **恢复与分享。** 给一站写一句测试手记，切到泉州再重启，回北京确认进度。对照[真机清单](UITests/README.md)核对地图、位置授权、换封面与系统分享。反馈时附机型、系统版本、构建号与复现步骤，请遮住私人位置或照片。

## 后续维护

- 已有 Apple Developer 精确标识 `ShiCheng iOS` 和拾城的 [App Store Connect 分发描述文件](https://developer.apple.com/cn/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)。证书同名时以指纹和私钥签名测试为准。不要撤销其他应用仍在用的证书。
- 远程签名、只读查询和上传分别执行，见[发布脚本与操作条件](Release/README.md)。签名材料和团队密钥原件应在仓库外妥善备份，禁止将密钥、证书、私钥、密码或其编码放进聊天、日志与 Git 历史。
- 后续[上传新构建](https://developer.apple.com/cn/help/app-store-connect/manage-builds/upload-builds/)前核对新版本、可用构建号和分发范围，另行确认上传授权。仅供内部使用的构建不能用于外测或公开发布。
