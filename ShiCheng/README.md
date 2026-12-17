# 拾城 · ShiCheng

拾城 0.3.0（3）提供北京和泉州的六条步行路线。第一次打开从北京开始。已有护照会保留上次的路线。点「发现」右上角的城市名，选择北京的任意一条路线即可切换。北京版已通过模拟器回归，因检测到自动接收人而在签名前停止。已安装的 TestFlight 0.2.0（2）仅含泉州，详见[内测状态](TestFlight.md)。

这是独立的 SwiftUI 工程，目标为 iOS 17 及以上，仅使用系统框架。与其他应用分开构建，无需账号、后端或 API 密钥。[开发进度与限制](progress.md)汇总已完成检查及待验收项。

## 在 Mac 上打开

解压 `ShiCheng-iOS.zip`，双击 [ShiCheng.xcodeproj](ShiCheng.xcodeproj)。用带 iOS SDK 的 Xcode 16 或更新版本，选择 `ShiCheng` 方案和 iOS 17 及以上 iPhone 模拟器。按 ⌘R 运行，按 ⌘U 执行测试。工程已生成，首次打开无需额外安装 XcodeGen。

若压缩包在下载目录，并已解压出 `ShiCheng` 文件夹，可以使用终端。

```bash
cd "$HOME/Downloads/ShiCheng"
open ShiCheng.xcodeproj
```

用 Xcode 在真机调试时，在 Signing & Capabilities 中选择自己的开发团队。当前工程使用 `com.chenghao.shicheng`。Windows 开发者可先看[远程构建与检查](Release/README.md)，再按[拾城内测指南](TestFlight.md)核对 TestFlight 的构建状态及真机安装步骤。

## 两座城市的漫游路线

| 城市 | 主题 | 路线 | 依次经过 | 从容节奏 | 完成徽章 |
| --- | --- | --- | --- | --- | --- |
| 北京 | 寻古 | 从角楼到景山 | 故宫东北角楼、神武门外、景山公园南门 | 60 分钟 | 金顶入画 |
| 北京 | 摄影 | 什刹海的三张底片 | 北京鼓楼、烟袋斜街、什刹海银锭桥 | 75 分钟 | 银锭晚照 |
| 北京 | 寻味 | 前门的两种味道 | 前门大街、鲜鱼口、大栅栏商业街 | 80 分钟 | 京味一口 |
| 泉州 | 初见 | 古城慢半拍 | 泉州钟楼、西街、开元寺双塔 | 90 分钟 | 双塔晴日 |
| 泉州 | 摄影 | 骑楼里的光 | 中山路骑楼、金鱼巷、泉州府文庙 | 75 分钟 | 金鱼入镜 |
| 泉州 | 寻味 | 从粽叶到汤勺 | 东街烧肉粽、金鱼巷元宵圆、水门巷面线糊 | 105 分钟 | 一碗烟火 |

时间均为编辑估算，包含步行与停留，不含排队。北京寻古线沿故宫外侧走，结束于景山公园南门外。入园登高另查票务与开放安排，另计用时。各路线分别保留当前站、收藏和到访，切换主题不会丢失上次进度。金鱼巷在两条线上有不同的探索内容。美食线指向街巷，不保证具体店铺营业或供应。

## 体验路径

1. **发现**　点城市名可换城，点主题可切换路线。放大镜可以搜索当前城市三条路线的地名、拼音和美食。「沿途发现」只展示本路线的内容。浏览或收藏其他路线的地点时，仍保留当前路线。
2. **按时间排**　北京寻古线还没打卡时，设为 45 分钟并预留 15 分钟。默认从东北角楼走到神武门，约 30 分钟。选「保留终点」后，从神武门走到景山南门，约 25 分钟。两种方案都不含到起点的时间。点选方案才会应用。路上可以按实际剩余时间重排，调整节奏或手动选到本次行程外的站点可恢复完整路线。
3. **约朋友**　从「看看怎么走」生成邀请卡。卡上列出该行程选定的站点和建议用时，不含队友信息、手记或打卡状态。
4. **漫游**　在寻古线找屋脊上的鎏金宝顶，在摄影线每站任选一个镜头，或在鲜鱼口挑炒肝与驴打滚。可跳过互动，无需消费或拍照。「稍后再来」只换站，黄色按钮才记录到访。走完短线会保存到访，走完全线才点亮徽章。
5. **地图**　应用按名称及范围筛选地图结果。有唯一匹配才提供直接导航，相邻站匹配时可预览步行线路。仅主动点「显示我的位置」才申请使用期间定位。无定位也可手动打卡。
6. **城市护照**　查看当前城市的三枚徽章，编辑每站手记，确认后可撤销单站打卡并删除对应手记。整线完成后可制作纪念票，选过的镜头或口味可印上票面。选用个人照片只影响当前制作页，输出不附手记、到访时间或用户坐标。

## 工程与测试

| 入口 | 职责 |
| --- | --- |
| [App](App/README.md) | SwiftUI、地图、位置权限、图片与分享 |
| [Core](Core/README.md) | 城市资料、路线计算、记录与存储 |
| [Tests](Tests/README.md) | SwiftPM 和 Xcode 共用的核心测试 |
| [UITests](UITests/README.md) | 模拟器交互用例及真机验收 |
| [Release](Release/README.md) | GitHub Actions 模拟器、签名归档、内部上传与状态核对 |
| [内测指南](TestFlight.md) | App Store Connect、内部测试组与真机验收 |
| [Preview](Preview/README.md) | 从相同资料和图片构建离线 HTML，运行双引擎交互与布局回归 |
| [Package.swift](Package.swift) | 独立运行核心测试 |
| [project.yml](project.yml) | 重新生成 Xcode 工程所用的配置 |

在 Mac 的工程目录运行以下命令检查核心逻辑。SwiftPM 只编译 Core 和 Tests。

```bash
cd "$HOME/Downloads/ShiCheng"
swift test
swift test -c release
```

使用 Xcode 已安装的 iPhone 模拟器运行完整方案。先查看可用设备，下面的命令采用列表中的第一台可用 iPhone。

```bash
cd "$HOME/Downloads/ShiCheng"
xcodebuild -project ShiCheng.xcodeproj -scheme ShiCheng -showdestinations
SIM_ID="$(xcodebuild -project ShiCheng.xcodeproj -scheme ShiCheng -showdestinations 2>/dev/null | sed -nE '/platform:[[:space:]]*iOS Simulator/ { /name:[[:space:]]*iPhone/s/.*id:[[:space:]]*([[:xdigit:]-]{36}).*/\1/p; }' | head -n 1)"
test -n "$SIM_ID" && xcodebuild test -project ShiCheng.xcodeproj -scheme ShiCheng -configuration Debug -destination "platform=iOS Simulator,id=$SIM_ID" -derivedDataPath "$PWD/DerivedData" -parallel-testing-enabled NO
```

若没有可用设备，在 Xcode 中安装兼容的模拟器运行时。保留 Xcode 的测试报告，查看其中的界面附件。

修改源文件列表、资源或工程配置后，可在已安装 [XcodeGen](https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md) 的 Mac 上运行 `xcodegen generate --spec project.yml`。重新生成前把需要保留的工程设置写回配置。当前工程由 xcodeproj 1.27.0 按同一份配置生成。

## 使用边界

六条路线均可完整体验。先在北京实测玩法和用时，定价待验证。景点和美食资料来自公开来源，图片为概念示意，现场出入口、路线、拍摄限制和时长待复核。没有接入云端 AI、后台定位、广告、内购或真实支付。地图、系统导航和外部资料需要联网。
