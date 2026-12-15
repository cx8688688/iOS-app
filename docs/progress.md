# Vigor 项目进度

## 当前状态

2026-12-15，[native/ios-app](https://github.com/cx8688688/iOS-app/tree/native/ios-app) 分支。iPhone 和 Apple Watch 已通过签名验证，成功导出 IPA。尚未上传 Apple 或进行真机验收。下一步是通过 TestFlight 在自己的设备上持续使用 Vigor。按[研发计划](plan.md)保留个人 AI 配置，试用后再评估商业化投入。

## 已完成

- [x] [AI 请求](design.md)在发送前展示文字、照片、模型和地址。各接口单独保存 Key，拒绝重定向。苹果健康样本、分析结果和训练历史不自动进入云端请求。
- [x] [周计划](m4-spec.md)核对七天和训练天数，支持调换日期、逐组修改、替换确认和按日开练。按星期更新原日程，保留旧模板与训练历史。减重目标可以单独在本机启用。
- [x] [记一餐](m2-spec.md)支持相机、相册、文字和手动填写。食物份量可按原估算调整，缺失的营养素保持空白。先保存本机，再按授权写入苹果健康。
- [x] [本机分析](m3-spec.md)提供七个完整自然日的活动和静息心率、睡眠去重、体重对照及训练参考。活动只补超过日常估算的部分，无数据才采用训练估算。支持切换饮食记录日期。
- [x] [训练记录](m1-spec.md)与模板分离，回写需勾选。手表完练按编号合并，收到手机保存回执后移除待传记录。健康采集与同步失败分别提示。
- [x] 数据库启动失败时提供重试，保留原文件。单模板、周计划、训练随手记和饮食草稿关闭前检查未保存输入。
- [x] [Windows 装机流程](testflight-setup.md)支持本机生成证书请求、准备 P12，并用 GitHub 的 macOS 运行机归档。无签名检查与手动签名、内部上传分开。
- [x] 两个 App ID 已在 Apple 后台启用 HealthKit，App Store Connect 已创建 iOS App 记录，状态为「准备提交」。设备上的授权和实际读写仍待验证。
- [x] 两份 App Store Connect 描述文件已通过 App ID、HealthKit、有效期和同一张分发证书的核对。四项签名凭据保存在仅允许 `native/ios-app` 分支使用的 GitHub 环境中。

## 验证依据

- [第 22 次双端构建与测试](https://github.com/cx8688688/iOS-app/actions/runs/49487223794)在提交 `ba6f456` 上通过。Xcode 26.3 使用 iOS 和 watchOS 26.2 SDK，iPhone 模拟器的 52 个单元测试和 5 个界面测试全部通过，watchOS 模拟器构建成功。
- [双端无签名归档](https://github.com/cx8688688/iOS-app/actions/runs/49487223771)在 `ba6f456` 上通过。iPhone 为 `arm64`，手表为 `arm64_32 arm64`，两端版本均为 `1.0.0 (8)`。检查了归档结构、配对标识、版本、显示名称、共 7 条权限用途说明、两份隐私清单及 HealthKit 工程声明。
- [双端签名归档与导出](https://github.com/cx8688688/iOS-app/actions/runs/49487569559)在同一提交上通过。Xcode 26.3 生成 `1.0.0 (9)`，两端签名和签名中的 HealthKit 权限均通过校验。`sign` 导出一个临时 IPA 后清理，未向 Apple 上传，未发布 GitHub 附件。
- 回归测试覆盖六类 AI 请求、照片缩放与元数据移除、餐食份量换算、跨日热量、数据库启动重试和旧版 SQLite 测试库升级。AI 接口使用模拟响应，图片、体征、训练和餐食均为构造样本，未接入个人密钥或真实服务。
- Windows 和 macOS 均通过 10 项签名规则测试，覆盖分支与触发人、签名和上传分离、描述文件 UUID 大小写及格式校验、双端签名权限读取、公开日志的错误分类。Windows 另用临时自签证书核对了 CSR、P12、错误密码和防覆盖行为。模拟归档覆盖有效样本及 7 种错误输入。

## 下一步

- [ ] 在 [App Store Connect](https://appstoreconnect.apple.com/apps) 的「App 信息」核对套装 ID 为 `com.chenghao.trainlog`，确认内部测试组的自动分发设置。
- [ ] 确认内部上传后再配置三项 API 凭据，手动运行 `upload-internal`。待 Apple 处理完成后，通过 TestFlight 安装到手机和手表，保留测试数据验证覆盖升级。
- [ ] 首次安装先验证训练和餐食能保存、手表完练能回传。持续试用时核对 AI 周计划、拍照估算、本机健康分析、锁屏和 AirPods 播报，优先修复丢记录、重复记录和数据误发问题。

[启动和复测命令](../ios/README.md) · [文档索引](README.md)
