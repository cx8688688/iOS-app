# Poise 发布工具

仅服务于 iPhone 应用 Poise，工程和 scheme 是 `LightDay`。操作顺序见 [Windows 与 TestFlight](../TestFlight.md)。

- `PoiseSigning.ps1` 在 Windows 当前用户的本地应用数据目录中生成签名请求和受保护的配对私钥。收到 Apple Distribution 证书后，可在同一台电脑导出带密码的 `.p12`。
- `testflight.py` 由 Poise Release 工作流在 macOS 上运行。它检查 iPhone Release 归档，并在收到单独发布请求时校验签名材料。
- `store_status.py` 仅在内部上传时通过系统 CryptoKit 生成短期、限指定查询的只读令牌。它按 Poise 的套装 ID 核对应用，拦截重复构建号，并跟踪苹果处理结果。状态暂时不可用时先查 App Store Connect，避免重复提交。
- `request.txt` 默认值为 `verify`。只有仓库所有者向 `codex/lightday-ios` 正常推送一笔仅改此文件的新提交，才能请求 `sign` 或 `upload-internal`。重跑、合并、强制推送、其他文件改动均不会重用发布请求。
- `test_release.py` 使用合成数据校验发布条件、描述文件、归档信息和内部上传限制。在项目虚拟环境中进入 `LightDay` 后运行 `python -B -m unittest discover -s Release -v`。
- 不在本目录保存证书、密钥、口令或用户数据。
