# 拾城原生验证

[GitHub Actions](https://github.com/cx8688688/iOS-app/blob/codex/shicheng-ios/.github/workflows/shicheng-ios.yml) 对独立分支的应用、测试、工程及检查脚本变动执行两项验证。工作流只读仓库，不读取签名凭据。

- `simulator` 使用共享方案，在 macOS 15 上分别使用 iOS 26 大屏浅色和较早系统的 iPhone SE 第三代深色。两台模拟器都运行完整的单元和界面测试。每台单独保存测试摘要与 PNG，包括模拟器截图和应用渲染的分享卡。附件保留七天。
- `archive` 使用 iPhoneOS SDK 生成无签名 Release 归档，检查应用标识、版本字段、架构、设备族、资源与权限声明。归档留在临时运行环境，无法用于安装或上传。

[ci.py](ci.py) 使用 Python 标准库。`device` 从 simctl 列出的可用 iOS 26 及以上运行时选设备，加 `--compact` 会选择预装的第三代 iPhone SE，要求系统满足应用最低版本并早于 iOS 26，用于覆盖旧版材质和短屏布局。`audit` 读取 .app 内的资源和架构。`shots` 按 xcresulttool 导出清单筛选 PNG，并对照两个测试目录中按 `func test名称()` 声明的 XCTest 方法数复核测试摘要。测试未执行、跳过或失败都需排查。

[test_ci.py](test_ci.py) 使用临时测试数据，无需证书。在 Windows 仓库根目录使用已有项目虚拟环境进行以下检查。

```powershell
. .\.venv\Scripts\Activate.ps1
python -B -m unittest discover -s ShiCheng/Release -v
```

## 复核结果

打开[拾城分支运行记录](https://github.com/cx8688688/iOS-app/actions?query=branch%3Acodex%2Fshicheng-ios)，确认提交号。展开模拟器任务中的运行和导出步骤，可以查看失败的用例、行号与统计。下载对应外观的附件后先看 `summary.json` 的设备、系统及执行总数，再对照截图。即使有附件，也应检查两台模拟器和归档的最终状态。仅修改说明文档不触发新构建。

实际 iOS 构建和测试须使用 Mac 与 Xcode。详见[工程入口](../README.md)、[内测指南](../TestFlight.md)和[真机验收](../UITests/README.md)。
