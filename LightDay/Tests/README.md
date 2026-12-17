# 核心回归测试

在 LightDay 目录运行 swift test 和 swift test -c release。使用合成输入与独立临时文件，不连接 AI 服务或读取苹果健康。

| 文件 | 用例数 | 主要验证内容 |
| --- | ---: | --- |
| DiaryTests.swift | 13 | 本地日期、跨月跨年、重试、编辑、未知营养素、相邻两周均重、份量换算、后台写入失败与损坏文件 |
| PlanTests.swift | 7 | 活动去重、计划适用条件、计算上限、到期和达标暂停、计划版本与打卡 |
| CheckInTests.swift | 8 | 首页与计划进度、删除称重后的起点、跨日补记、重试、旧日记读写与回滚、重复日期、心肺对照均值与边界 |
| MenuTests.swift | 4 | 餐单与实际摄入分离、同一天防止重复、历史保留、旧格式读取 |
| RecognitionTests.swift | 5 | 地址和密钥隔离、文本与图片请求体、可选营养素、异常响应 |

设备相关场景见 [UITests](../UITests/README.md)。Swift Package 只运行上述 37 项。
