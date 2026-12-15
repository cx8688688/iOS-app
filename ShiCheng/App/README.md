# 拾城 iPhone 应用

[ShiChengApp.swift](ShiChengApp.swift) 装载随包内容与本机护照，管理发现、漫游、收藏、护照四个入口，以及路线、详情、地图和手记的跳转。运行与测试方法见[工程说明](../README.md)。

## 界面

- [Style.swift](Style.swift) 定义系统分组背景、圆角卡片、黄色主按钮、照片扇面和浮动底栏。新 SDK 与 iOS 26 可用时启用[玻璃效果](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)，旧版回落到系统材质，降低透明度时使用实色。支持深色与减少动态效果。
- [DiscoverScreen.swift](DiscoverScreen.swift)、[Places.swift](Places.swift) 和 [PlanScreen.swift](PlanScreen.swift) 负责切换主题、跨路线搜索与收藏、查看详情和选择节奏。
- [OutingScreen.swift](OutingScreen.swift) 展示各路线在同一时间预算下的建议。可以预留排队时间、保留终点。未按出发按钮前不切换路线。
- [WalkScreen.swift](WalkScreen.swift) 展示到达建议、替代安排、可选问题和手动打卡。用收藏或口味选择记录偏好，无需消费。
- [PassportScreen.swift](PassportScreen.swift) 与 [JournalScreen.swift](JournalScreen.swift) 展示足迹、三枚城市徽章、手记及撤销确认。
- [PostcardScreen.swift](PostcardScreen.swift) 使用 ImageRenderer 制作 1080 × 1440 邀请卡和纪念票，交由系统分享。手记、用户定位和到访时间不进入票面。

## 地图与权限

[WalkMap.swift](WalkMap.swift) 进入时按市、区、站名和路线区域发起 [MapKit 地点搜索](https://developer.apple.com/documentation/mapkit/mklocalsearch)。名称及范围均符合且只有一个匹配时标出目的地。匹配不确定时让用户在系统地图搜索。前后两站都有匹配，用户可点按查询两站之间的步行路线。地图返回的结果仍需现场核实。

只有主动点「显示我的位置」才会申请[使用期间定位](https://developer.apple.com/documentation/corelocation/cllocationmanager/requestwheninuseauthorization())。位置标注交由系统地图处理。应用不记录用户坐标，不申请后台定位，也不以定位检查打卡。文字行程和护照可以离线使用。上线前结合 Xcode 的隐私报告和实际数据流复核 [PrivacyInfo.xcprivacy](PrivacyInfo.xcprivacy)。

## 纪念票选图

通过系统 [PhotosPicker](https://developer.apple.com/documentation/photosui/photospicker) 选一张照片。应用只接收选择项，读入后检查 32 MiB 上限，使用 ImageIO 按方向生成最长边 1800 像素的缩略图，再把像素重新排版。用户取消或读取失败时保留上一张预览。没有相册扫描、原图写盘、自动保存到相册或应用服务器上传。原图在云端时系统可能需要联网。退出制作页即丢弃临时封面，已导出或已分享的图片由用户管理。图片中的人脸和可见文字不会自动隐藏。

## 图片

[Assets.xcassets](Assets.xcassets) 中初见路线的六张概念图片来自本项目早期的泉州原型，沿用原始图片。封面和双塔共用 `quanzhou`，钟楼为 `clock`，西街为 `alley`，两张食物卡为 `runbing` 与 `cake`，徽章为 `badge`。图片只用于体验视觉设计。发布前应复核图像所示地貌、食物特征与现场实际情况。

## 应用图标

[AppIcon.png](Assets.xcassets/AppIcon.appiconset/AppIcon.png) 使用内置 imagegen 生成，保存为 1024 × 1024 的不透明 RGB PNG。使用折叠地图、闽南红屋檐和太阳作为识别元素。

<details>
<summary>最终生成提示词</summary>

Create the one final full-bleed square 1:1 bitmap artwork for a premium iPhone travel journal app called ShiCheng. NO mockup, no surrounding surface, do not draw an app tile or rounded square. Art extends to all four edges. An iconic high-design miniature enamel souvenir pin shaped like a simplified folded street map, with just one big vivid golden-yellow sun half-rising over red-orange, gracefully upturned traditional southern Chinese roof eaves, and a single tiny ivory four point glint in the rich cobalt blue sky of the map. The map has a strong three-panel zig-zag silhouette like an open paper map standing up, thick polished pale silver edging, two decisive folds, rich blue vitreous enamel and red enamel, not photographic. No map pins or words. The red roof is a SINGLE simple shape spanning the folds, fills lower third; single sun upper right. The relaxed front-facing mark is large (68 percent overall canvas width), centered in both axes, floating with a very soft small contact shadow. Background is solid luminous butter-yellow sunflower #FFD63F from edge to edge, with only a slight natural light falloff. Modern restrained product photography, crafted metal, clear smooth highlights, strong crisp boundaries, readable as a distinctive silhouette at 40 pixels, no small decorative clutter, no skyline, no illustrative details, no gradients on the enamel surfaces apart from light reflection. No text, letters, labels, watermark, phone, border, outer square, rounded corners or frame. Entire 1024 x 1024 is opaque.

</details>

## 第二版素材

以下八张图片均使用内置 imagegen 生成，保留原始 PNG。六张街巷、美食与建筑图片为竖幅概念示意。两枚新徽章参照[双塔晴日](Assets.xcassets/badge.imageset/badge.png)的圆形珐琅质感生成，保留透明背景。下方按工程路径列出成品和实际提示词。

### [中山路骑楼](Assets.xcassets/arcade.imageset/arcade.png)

<details>
<summary>生成提示词</summary>

photorealistic-natural. High-end contemporary editorial travel photography from a Quanzhou walking journal, Southern Fujian in China. An original documentary-style concept image for a city travel interface, edge to edge portrait aspect 4:5, true-to-life, beautifully observed light, quiet rich colors of Minnan, fine restrained analog film grain, medium-format clarity, nothing cinematic or artificial. Use the central safe square for the focal point, composed to survive a wide crop. Looking obliquely down a shaded sidewalk of the heritage shophouses lining Zhongshan Road in Quanzhou. Layers of sturdy pale ivory stucco square piers and rounded archways repeat down a long colonnade with an elegantly deep teal-green wooden shuttered storefront to one side. Warm ochre tiles and large trapezoids of golden light alternating with cool shadows across old grey granite paving. The architecture is the subject. A single tiny backlit adult seen from behind, midway down the covered walk, white shirt, black trousers and small vermilion shoulder bag. Comfortable human scale, vivid emerald green and warm cream, elegant, realistic street photograph. Canon 35 mm, straight verticals. The upper quarter remains in shadow for layout. No European church, no modern towers, no canal or grand arcade. No overlaid text, letters, words, calligraphy, labels, watermarks, logo, person identifiable in the foreground, UI, matting or frame. Full photographic image only.

</details>

### [金鱼巷石板](Assets.xcassets/fishstone.imageset/fishstone.png)

<details>
<summary>生成提示词</summary>

photorealistic-natural. High-end contemporary editorial travel photography from a Quanzhou walking journal, Southern Fujian in China. An original documentary-style concept image for a city travel interface, edge to edge portrait aspect 4:5, true-to-life, beautifully observed light, quiet rich colors of Minnan, fine restrained analog film grain, medium-format clarity, nothing cinematic or artificial. Use the central safe square for the focal point, composed to survive a wide crop. A close-up downward street photograph of small weathered cast bronze goldfish inlays sunk flush into the grey granite paving near Jinyu Lane in Quanzhou. Two or three sculpted small fantail goldfish with flowing tails in an uneven shoal over large rectangular stone pavement slabs. Copper highlights and a little verdigris, angled fine flecks of sun filtered through a tree; a few bright fallen cerise bougainvillea petals collecting in the joints add scale. Restrained, celebrate human traces on the stone. The ground fills the frame. No water, no pond, no live fish, no silver coins, no person, no shoes. No overlaid text, letters, words, calligraphy, labels, watermarks, logo, person identifiable in the foreground, UI, matting or frame. Full photographic image only.

</details>

### [府文庙檐角](Assets.xcassets/wenmiao.imageset/wenmiao.png)

<details>
<summary>生成提示词</summary>

photorealistic-natural. High-end contemporary editorial travel photography from a Quanzhou walking journal, Southern Fujian in China. An original documentary-style concept image for a city travel interface, edge to edge portrait aspect 4:5, true-to-life, beautifully observed light, quiet rich colors of Minnan, fine restrained analog film grain, medium-format clarity, nothing cinematic or artificial. Use the central safe square for the focal point, composed to survive a wide crop. Upward close architectural study, viewed from the quiet courtyard of an old red Confucian temple in Quanzhou, Fujian. Layered, fitted sun-bleached timber dougong brackets under deep overhanging double eaves with terracotta red barrel roof tiles and slightly upturned corners. Strong diagonal sweeping across a clear pale cyan sky, gray granite stone column cropped in foreground, carved timber in umber, aged muted vermilion and jade, one softly blurred green banyan branch at top left. Tight fragment, honest weathering, fine wooden joinery. No signs, no writing, no lanterns, no gilded dragon, no pagoda. No overlaid text, letters, words, calligraphy, labels, watermarks, logo, person identifiable in the foreground, UI, matting or frame. Full photographic image only.

</details>

### [东街烧肉粽](Assets.xcassets/meatzong.imageset/meatzong.png)

<details>
<summary>生成提示词</summary>

photorealistic-natural. Upscale candid magazine food photography from a humble traditional noodle shop in old Quanzhou, southern Fujian. Vertical 4:5 portrait image, edge to edge with dish fully in center square, large and intimate from a high three-quarter angle. Dark walnut table, warm side sunlight and dappled soft texture, glazed local crockery, delicate contrast and fine grain, detailed documentary realism. One partly unwrapped Quanzhou shaorouzong 烧肉粽. A pyramidal glistening tawny soy-seasoned sticky rice dumpling, triangular ridges, one corner gently opened to expose richly braised warm pork belly and brown shiitake mushroom, vivid individual plump rice grains. Served on dark olive-green unfolded bamboo leaves on a blue-rimmed shallow white porcelain plate. A thin generous spoonful of light tan peanut sauce and a hint of red chili sauce over a side. Unstaged. A pair of dark bamboo chopsticks at the edge. Quiet dark upper third. No sushi, no seaweed, no egg garnish, no rice ball sweets, no string. No overlaid text, letters, words, calligraphy, labels, watermarks, logo, person identifiable in the foreground, UI, matting or frame. Full photographic image only.

</details>

### [金鱼巷元宵圆](Assets.xcassets/riceballs.imageset/riceballs.png)

<details>
<summary>生成提示词</summary>

photorealistic-natural. Upscale candid magazine food photography from a humble traditional noodle shop in old Quanzhou, southern Fujian. Vertical 4:5 portrait image, edge to edge with dish fully in center square, large and intimate from a high three-quarter angle. Dark walnut table, warm side sunlight and dappled soft texture, glazed local crockery, delicate contrast and fine grain, detailed documentary realism. Close, simple image of five handmade traditional FUJIAN YUANXIAO balls, slightly rustic round white glutinous rice flour spheres in clear almost colorless sugar broth, in an off-white small porcelain bowl with one fine blue double band. A pale ivory Chinese ceramic soup spoon rests inside supporting ONE dumpling neatly opened to reveal the sandy dark sesame and peanut sugar filling. A few flecks of crushed peanuts only. Narrow patch of golden light on the dumplings, rich shadows, beautiful reflective surface. Sweet and delicate. No giant mochi, no leaf garnish, no colored balls. No overlaid text, letters, words, calligraphy, labels, watermarks, logo, person identifiable in the foreground, UI, matting or frame. Full photographic image only.

</details>

### [水门巷面线糊](Assets.xcassets/thread.imageset/thread.png)

<details>
<summary>生成提示词</summary>

photorealistic-natural. Upscale candid magazine food photography from a humble traditional noodle shop in old Quanzhou, southern Fujian. Vertical 4:5 portrait image, edge to edge with dish fully in center square, large and intimate from a high three-quarter angle. Dark walnut table, warm side sunlight and dappled soft texture, glazed local crockery, delicate contrast and fine grain, detailed documentary realism. Quanzhou mianxianhu 面线糊 as locals eat for breakfast. A deep ivory porcelain bowl with a thin double cobalt line, full of steaming translucent pale thick broth with MANY extremely thin soft short wheat vermicelli threads barely visible in the starchy soup, a few small cubes of amber fried pork, and bright green chopped scallion. Three chopped golden airy youtiao segments floating on one side, and a wide flat white ceramic spoon rests against the rim. A dim, soft-focus tall steamer behind. Darker top of frame. Focus on the textures of the fine strands and fried dough. No ramen, no long noodles, no eggs, no chopstick tricks or flying food. No overlaid text, letters, words, calligraphy, labels, watermarks, logo, person identifiable in the foreground, UI, matting or frame. Full photographic image only.

</details>

### [金鱼入镜](Assets.xcassets/lensBadge.imageset/lensBadge.png)

<details>
<summary>生成提示词</summary>

product-mockup. A single new transparent PNG collector pin for the ShiCheng iPhone travel passport. Treat the provided round pin only as a reference for craftsmanship, framing, scale and thickness. Preserve the almost full-bleed complete circular shape, single slender polished warm silver outer rim centered with 3 percent clear margin on all sides, straight orthographic front-on view, bright vitreous hard enamel, cast raised outlines and soft studio reflections on convex enamel. Make a completely NEW motif and color scheme. Replace all reference architecture and sky. Deep lush malachite/teal green enamel ground. Large iconic warm ivory miniature vintage rangefinder camera, front view, centered. The lens contains ONE brilliant orange flowing fantail goldfish against a rich blue-green pool, the emblem of Quanzhou Goldfish Lane. Its tail curves up boldly. A little golden yellow shutter release, and a single ivory four-point glint above. Clear simple silhouette, generous camera size. Timeless high-end museum merchandise, beautiful dimensional metal detailing but strong broad areas of flat enamel, unmistakable at small size in a passport. No words, numbers, logo, watermark, borders outside the object, pin backs, hardware, hands, mockups or surface. No towers, no buildings, no clouds. Transparent outside the perfectly round pin, opaque inside. Square aspect ratio; include the entire circle without cropping.

</details>

### [一碗烟火](Assets.xcassets/tasteBadge.imageset/tasteBadge.png)

<details>
<summary>生成提示词</summary>

product-mockup. A single new transparent PNG collector pin for the ShiCheng iPhone travel passport. Treat the provided round pin only as a reference for craftsmanship, framing, scale and thickness. Preserve the almost full-bleed complete circular shape, single slender polished warm silver outer rim centered with 3 percent clear margin on all sides, straight orthographic front-on view, bright vitreous hard enamel, cast raised outlines and soft studio reflections on convex enamel. Make a completely NEW motif and color scheme. Replace all reference architecture and sky. Glossy bright tomato vermilion red enamel ground. Large warm ivory porcelain bowl with a thin cobalt double stripe and cobalt floral decoration on the front, filled with fine southern Chinese miànxiànhú noodles and a pair of golden youtiao croutons, 3 small jade-green scallion circles. Two generous ivory S-curve steam trails rise gracefully above the bowl. A tiny golden four-point twinkle. Simple large silhouette. No spoon, no chopsticks. Timeless high-end museum merchandise, beautiful dimensional metal detailing but strong broad areas of flat enamel, unmistakable at small size in a passport. No words, numbers, logo, watermark, borders outside the object, pin backs, hardware, hands, mockups or surface. No towers, no buildings, no clouds. Transparent outside the perfectly round pin, opaque inside. Square aspect ratio; include the entire circle without cropping.

</details>
