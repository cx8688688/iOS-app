# Poise iPhone 界面

SwiftUI 入口位于 LightDayApp.swift，页面共用本机日记。系统相机和照片选择器只在主动操作时使用。苹果健康仅读取活动能量。

RootView.swift 将当前减重计划放在日期选择器之前。TodayView.swift 展示计划进度和每日摘要，PlanView.swift 提供详情与调整入口。CheckInView.swift 按所选日期分别记录心情和身体评估，TrendsView.swift 的逐日列表可回到原日期。心肺体能使用手动输入，不申请额外权限。

RecognitionView.swift 负责本机食物表、Apple 智能和用户自选接口的切换。AppleMealService.swift 检查系统模型与简体中文能力，使用结构化生成整理食物。AISettingsView.swift 支持本机与 API 的独立文字和图片测试。图片样例只从应用资源读取，正式识别的照片由 AIImagePreparation.swift 缩小并转码。KeychainService.swift 按规范化后的完整地址保存密钥。使用方法见[识别设置](../README.md#选择估算方式)。

## 素材

图标和主卡插图由内置 imagegen 生成，存放在 [AppIcon.appiconset](Assets.xcassets/AppIcon.appiconset/LightDay.png) 和 [Bowl.imageset](Assets.xcassets/Bowl.imageset/Bowl.png) 中。图标为不透明 1024 像素 PNG。餐碗保留透明背景，按 1×、2×、3× 提供 220、440、660 像素图像。装饰图不代表用户的实际饮食。

<details><summary>生成提示词</summary>

Use case: final original app icon art. Square 1024x1024 opaque asset with full bleed warm sunshine yellow (#FFCF27) to light buttery gold gradient background fully reaching the four square corners. Large centered minimalist emblem for a weight diary app called LightDay, no lettering. A single glossy milky white opal glass half bowl forming the bottom of a round orange silhouette, a glossy translucent amber orange hemisphere rising like a sun just above it, a single sculptural rich green leaf tilted slightly to the right floating above the sun. The two halves separated by a narrow band of background, together instantly read like a fresh round fruit, bowl, and sunrise. Straight-on orthographic, extremely simple and iconic, boldly legible silhouette, gorgeous tactile thick dimensional liquid glass material with a precise white rim highlight, soft ambient occlusion in golden yellow. Emblem centered occupying 69% of canvas with clean generous breathing space. Tiny premium details only in the lighting. No rounded outer square, no inset tile or frame, no extra decorative objects, no citrus slices, no seeds, no outlined shapes, no gradients to dark, no text, no numbers, no apple logo, no watermark.

Use case: premium editorial food photography for an iPhone nutrition app. Generate ONE transparent cutout suitable for the right part of a yellow calorie summary card. Square composition, straight overhead perfectly top-down studio photograph of a single perfectly round matte ivory ceramic shallow rice bowl, fully in frame, centered, filling 92 percent of frame, circular rim visible all the way around. Art-directed vibrant healthy Japanese lunch bowl arranged in five distinct sections: seared salmon with crisp caramel edges and a tiny scattering of black sesame, fanned fresh lime green avocado slices, vivid green edamame beans, two ruby cherry tomato halves, pink shaved radish and a little frilly leafy green, hints of pearly short grain brown rice beneath. Lively asymmetry, visually clean, warm soft daylight from upper left, delicious and tactile, crisp legible shapes at small size, Apple premium wellness editorial, natural and photorealistic. Realistic soft self-shadows on the food. Entire exterior outside the bowl is fully transparent, clean cutout, no table, no cast shadow, no garnish outside the bowl, no flatware, no text, no logo, no graphic circles, no UI, no mockup, no human.

</details>
