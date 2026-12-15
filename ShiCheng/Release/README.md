# 拾城原生验证

[GitHub Actions](https://github.com/cx8688688/iOS-app/blob/codex/shicheng-ios/.github/workflows/shicheng-ios.yml) 对独立分支的应用、测试、工程及检查脚本变动执行两项验证。工作流只读仓库，不读取签名凭据。

- `simulator` 使用共享方案，自动选取可用的 iOS 26 及以上 iPhone 模拟器，构建并运行单元和界面测试。仅将模拟器测试摘要与 PNG 截图保存为七天期附件。
- `archive` 使用 iPhoneOS SDK 生成无签名 Release 归档，检查应用标识、版本字段、架构、设备族、资源与权限声明。归档留在临时运行环境，无法用于安装或上传。

[ci.py](ci.py) 使用 Python 标准库。三个子命令分别从 simctl JSON 选设备、读取 .app 内的资源和架构、按 xcresulttool 导出清单筛选截图。[test_ci.py](test_ci.py) 使用临时测试数据，无需证书。Windows 下从项目虚拟环境执行以下检查。

```powershell
cd H:\document\IOSAPP
. .\.venv\Scripts\Activate.ps1
python -B -m unittest discover -s ShiCheng/Release -v
```

实际 iOS 构建和测试须使用 Mac 与 Xcode。详见[工程入口](../README.md)和[真机验收](../UITests/README.md)。
