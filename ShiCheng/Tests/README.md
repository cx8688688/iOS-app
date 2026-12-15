# 核心测试

使用项目根目录的 [SwiftPM 或 Xcode 命令](../README.md#工程与测试)。共 48 个核心用例，不依赖网络或定位。存储测试为每个用例创建独立临时目录，用完清理。测试城市仅在内存里合成。

- [GuidebookTests](GuidebookTests.swift) 核对泉州数据、搜索、跨城市记录隔离、无效内容拒绝和地图名称过滤。
- [JourneyTests](JourneyTests.swift) 覆盖六种打卡顺序、重复操作、跳过与改选、收藏、字数限制、节奏预算和撤销。
- [StorageTests](StorageTests.swift) 核对重启恢复、原件保护、文件变动、临时模式、保存失败后重试和放弃草稿。
- [SouvenirTests](SouvenirTests.swift) 核对纪念票解锁条件、口味与分享字段，确认私人内容不影响纪念票数据。
- [OutingTests](OutingTests.swift) 核对三线内容、短线与整线判定、保留终点、重排扣时、变更后拒绝过期方案、地图相邻站、收藏、缩短行程的邀请卡、旧护照兼容与跨路线重启恢复。两项穷举测试分别覆盖 3 条路线、8 种打卡组合、3 个起点、46 个时间档和 2 种预留，共 13,248 个组合。

在 iOS 测试目标中，[SouvenirTests.swift](SouvenirTests.swift) 还包含 3 个原生图片用例。SwiftPM 不编译这部分。它们用应用的实际渲染方法生成三条路线的邀请卡和纪念票，核对 1080 × 1440 像素、改手记前后 PNG 是否一致，以及换封面和还原的结果。使用带模拟 GPS 和拍摄时间的合成 JPEG，检查方向与下采样、重绘 PNG 中的元数据，并验证无效和超过 32 MiB 的图片无法用作封面。

以上检查覆盖系统分享前的图像。相册访问、真实分享操作和接收端文件另按[真机清单](../UITests/README.md)单独核实。
