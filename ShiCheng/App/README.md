# 拾城 iPhone 应用

[ShiChengApp.swift](ShiChengApp.swift) 装载随包内容与本机护照，管理发现、漫游、收藏、护照四个入口，以及路线、详情、地图和手记的跳转。运行与测试方法见[工程说明](../README.md)。

## 界面

- [Style.swift](Style.swift) 定义系统分组背景、圆角卡片、黄色主按钮、照片扇面和浮动底栏。新 SDK 与 iOS 26 可用时启用[玻璃效果](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)，旧版回落到系统材质，降低透明度时使用实色。支持深色与减少动态效果。
- [DiscoverScreen.swift](DiscoverScreen.swift)、[Places.swift](Places.swift) 和 [PlanScreen.swift](PlanScreen.swift) 负责按城市切换路线、同城搜索与跨城收藏、查看详情和选择节奏。
- [OutingScreen.swift](OutingScreen.swift) 展示当前城市各路线在同一时间预算下的建议。可以预留排队时间、保留终点。未按出发按钮前不切换路线。
- [WalkScreen.swift](WalkScreen.swift) 展示到达建议、替代安排、可选问题和手动打卡。可在北京摄影线上选择或取消每站镜头，在小吃站选择口味。互动都可跳过，无需消费或拍照。
- [PassportScreen.swift](PassportScreen.swift) 与 [JournalScreen.swift](JournalScreen.swift) 展示足迹、当前城市的三枚徽章、手记及撤销确认。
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

## 北京素材

十四张北京图片均由 imagegen 生成，保留原始 PNG。三条路线各用一张站点图作封面，摄影线可以把选中的镜头文字印在分享图上。九张地点图和两张小吃图用于概念示意，画面不承担现场识路、鉴别商家和核对建筑细节的功能。三枚徽章使用透明背景。

| 主题 | 地点与小吃 | 徽章 |
| --- | --- | --- |
| 寻古 | [故宫东北角楼](Assets.xcassets/bjCorner.imageset/bjCorner.png)、[神武门外](Assets.xcassets/bjGate.imageset/bjGate.png)、[景山公园南门](Assets.xcassets/bjJingshan.imageset/bjJingshan.png) | [金顶入画](Assets.xcassets/bjRoofPin.imageset/bjRoofPin.png) |
| 摄影 | [北京鼓楼](Assets.xcassets/bjDrum.imageset/bjDrum.png)、[烟袋斜街](Assets.xcassets/bjHutong.imageset/bjHutong.png)、[什刹海银锭桥](Assets.xcassets/bjLake.imageset/bjLake.png) | [银锭晚照](Assets.xcassets/bjLakePin.imageset/bjLakePin.png) |
| 寻味 | [前门大街](Assets.xcassets/bjQianmen.imageset/bjQianmen.png)、[鲜鱼口](Assets.xcassets/bjLane.imageset/bjLane.png)、[炒肝](Assets.xcassets/bjStew.imageset/bjStew.png)、[驴打滚](Assets.xcassets/bjRoll.imageset/bjRoll.png)、[大栅栏商业街](Assets.xcassets/bjDashilan.imageset/bjDashilan.png) | [京味一口](Assets.xcassets/bjBitePin.imageset/bjBitePin.png) |

<details>
<summary>北京素材生成提示词</summary>

**故宫东北角楼**

角楼屋脊轮廓参考 Yiannis Theologos Michellis 的 [China 20150427 014823](https://commons.wikimedia.org/wiki/File:China_20150427_014823_%2817888206875%29.jpg)（[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)）。生成时调整了视角、季节、光线和前景。原照片不在安装包中。

Use case: photorealistic-natural. Create a full bleed portrait 4:5 editorial photograph concept for a Beijing walking guide. The subject is the iconic Beijing Forbidden City corner tower, 紫禁城角楼. Use the attached CC0 archival photograph only as a precise architectural guide to the high corner tower on the left: preserve its exact distinctive nested silhouette of intersecting golden hip-and-gable roof sections, the miniature zigzag reentrant eaves of the two lower tiers, numerous triangular gables on two sides, double horn tips, and gilt bottle-shaped finial of the uppermost crossed ridge, the many sweeping roof edges and old green painted wood brackets. Keep its small red wood lattice-window room and a stone parapet below. The resulting roof must match that exact complex structure. Please do not simplify it into three rectangular stacked roofs or a pagoda. Exclude the separate modern low gallery in front of the wall. Change the camera position, framing, season, weather and light. This is a close three-quarter over-the-moat view, vivid natural color, an early clear morning, glowing ochre and honey yellow glazed roof tiles against cool clean blue sky, dark red traditional painted walls, silver stone base, sparse gold late-autumn willows framing the edges. The tower sits right at the bend of two long red walls, reflected in the dark blue moat below. The whole tower should be about 49 percent of the total image width, horizontally centered at 61 percent from the left. Let the very top finial be at 29 percent from the very top, with ample blue sky overhead for cropping. The red wall forms a strong graphic corner in the middle, textured stone waterline and reflection at the bottom. One sharply resolved architectural focal point. Small drape of golden willow leaves at the upper left corner only, no leaves over the tower. High-end quiet, vivid but realistic medium format travel editorial photography, rich warm color, crisp natural detail, gentle fine grain. No text or signage, no line drawing or graphics, no labels or watermarks, no people, no boats or bridges. No interface, no composite, no framing.

**神武门外**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. A highly specific detail from the public north forecourt of Shenwumen, the northern gate of the Forbidden City Beijing, on a bright autumn afternoon. Restrained, graphic close oblique composition of one single very tall arch cut into a vermilion brick wall, a partially open thick traditional red gate with rows of convex gilded brass studs and a bronze lion ring, much of the gate in the shadow of the arch. White stone footings and a slant of honey sunlight on the stone paving, hard shadow echoed on the red paint. At the very top just a cropped glimpse of blue and green painted dougong and gold glazed roof tiles. No lettering, plaques, no humans, no modern detail. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**景山公园南门**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. The unmistakable elevated south-facing view towards the Forbidden City, Beijing, from Wanchun Pavilion on the summit in Jingshan Park, clear late autumn honey afternoon. A symphony of long overlapping golden ochre glazed roof lines and vermilion palace courtyards, strongest central axis with uniform one-story halls and a distant low city haze under a pale blue sky, photographed with a short telephoto lens, pine tree silhouettes frame the near lower left. No viewing pavilion in the foreground, no people, no mountain behind the palace, no dramatic modern high rises. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**金顶入画**

Use case: product-mockup. A single premium enamel souvenir badge for a Chinese city travel journal, orthographic straight-on view, exact circle with a narrow polished pale gold rim. Rounded warm metallic gilt outlines between bold areas of opaque glossy hard enamel, rich cobalt blue, vermilion, butter yellow, forest jade and warm ivory with subtle highlights. A very tactile collector pin, crisp shapes simple enough to read even at 72 px, a restrained contemporary museum shop object. On the round badge: A single stylized corner tower of the Forbidden City with three interlocking upturned gold roofs and a single finial on the corner of a red wall, round ivory moon on a deep blue sky, two curved jade and ivory reflections in the moat. Frontal, architecturally elegant. No other buildings. The disk fills 89% of a square 1:1 image, with clear even transparent margins around the entire circle. Interior is fully opaque, everything beyond the gold rim must be fully transparent. No written characters, no text, no dates, no letters, no ribbon or clasp, no stands, no shadow or background, no extra objects.

**北京鼓楼**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. The red Drum Tower of Beijing (Gulou) at the north end of the street centered on the Beijing axis, seen from a safe sidewalk on Di’anmen Outer Street. A warm red solid rectangular high masonry base with three dark archways and grey stone base, above a long red wooden hall with grey-tiled three-tiered sweeping eaves edged in muted green. High pale blue clear winter sky, branches of an old leafless tree make a natural frame on the upper right. Small distant silhouettes of adults pedaling bicycles and the edge of a pale painted road line at the bottom provide scale. Stylized travel journal grade, amber late afternoon light, 85mm lens. No prominent signs, no other towers, no yellow roofs or pagoda. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**烟袋斜街**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. Yandai xiejie, Shichahai, Beijing. A narrow diagonal pedestrian alley with low traditional Beijing gray-tiled shop roofs, dark gray bricks, weathered green-painted lintels and red wooden lattice storefronts on one side of a flagstone lane, sunlit red paper cuttings in a shop window. Near right edge one large out-of-focus red paper lantern, the alley curves away in gentle warm morning light, occasional small distant pedestrians with backs to camera. Restrained vermilion touches, shadows, slant of golden sun on stone, sophisticated, lived in northern China. No canal, no European balconies, no legible signs, not a night market. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**什刹海银锭桥**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. A summer evening photograph from the lakeshore near Yinding Bridge at Shichahai in Beijing. Clear air, beautifully quiet, looking west over the rippled surface of Houhai towards soft distant low blue mountains and a low gray Beijing roofline in a bed of green trees. One small traditional Chinese red wooden boat with a low green canopy seen slightly from above, just right of the center, leaving a soft V wake in golden reflections. Fresh willow leaves elegantly drape from upper left. Cool jade, cobalt and coral color harmony. A luminous apricot sunset reflected on the lake, no skyscrapers, no pagodas, no dramatic mountains, no close buildings. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**银锭晚照**

Use case: product-mockup. A single premium enamel souvenir badge for a Chinese city travel journal, orthographic straight-on view, exact circle with a narrow polished pale gold rim. Rounded warm metallic gilt outlines between bold areas of opaque glossy hard enamel, rich cobalt blue, vermilion, butter yellow, forest jade and warm ivory with subtle highlights. A very tactile collector pin, crisp shapes simple enough to read even at 72 px, a restrained contemporary museum shop object. On the round badge: A tiny red wooden pleasure boat with jade canopy leaving a white trail on deep blue Houhai lake, a sweeping golden willow branch frames the upper left, a pale ivory setting sun above two low blue hills, minimal joyous graphic shapes, no buildings. The disk fills 89% of a square 1:1 image, with clear even transparent margins around the entire circle. Interior is fully opaque, everything beyond the gold rim must be fully transparent. No written characters, no text, no dates, no letters, no ribbon or clasp, no stands, no shadow or background, no extra objects.

**前门大街**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. A nostalgic forest green and cream vintage electric sightseeing tram with dark framing and a small brass lamp rolling along parallel metal rails in the stone-paved Beijing Qianmen pedestrian avenue in a clear early morning, viewed from the sidewalk at a three quarter angle. Tall warm grey stone and Chinese timber shopfronts with traditional northern grey tiled eaves and subtle red accents on either side, clean blue sky, a few tiny anonymous distant adults, utterly Chinese architectural details. The tram is the focal point occupying the central third. Pale sunlight falls from the left, make all shop signs out of focus or oblique. No high rises, no European architecture, no legible lettering or flags. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**鲜鱼口**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. Close travel photo from a Beijing Xianyukou snack shop window. A foreground stack of well-used blond bamboo steamers with several plump ivory pleated northern Chinese steamed buns in the open top basket, an understated ribbon of fine steam drifting through golden light. Behind a glimpse through the serving counter of a busy out-of-focus old Beijing food street of grey brick and deep red painted wood. Framed by the window. A lively place to stop for a quick bite, morning light, color magazine photography. Large heading-free borderless photo, no hands. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**大栅栏商业街**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. A rich and textural close view looking along the second-storey facades of time-honored shops in historic Dashilan in central Beijing China. Stately ornate Republican era gray stone and dark-painted Chinese wooden carved shopfronts with fluted columns, iron tracery, geometric lattice designs and elaborate cornice under a clear powder-blue autumn sky. Warm morning sunlight breaks diagonally across rich materials, window reflections. Only a small edge of a red awning at lower left. No readable shop names or characters, no European cathedral, no people. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**驴打滚**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. Authentic Beijing sweet snack 驴打滚 lǘdagun doumian gao on a small plain ivory plate. Four small squat thick slices of sticky white glutinous rice cake rolled around dark reddish adzuki sweet bean paste, a distinct spiral visible in the cut ends, liberally dusted in dry pale golden roasted soybean flour, pillowy matte slightly uneven handrolled texture, no sponge cake, no garnish, no cream. A blurred white porcelain teacup at the upper edge, dark wooden tabletop, soft diagonal window light. Elegantly composed three-quarter view. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**炒肝**

Use case: photorealistic-natural. A premium independent Beijing city guide's original editorial photograph, full bleed, 4:5 portrait frame with focal point within the central square to work in a horizontal crop too. Authentic northern China architecture or cuisine, beautifully observed natural light, tactile details, lightly grainy medium-format film, clear warm colors, restrained contrast. Realistic traditional Beijing 炒肝 chaogan breakfast in a small low round blue and white porcelain bowl filled almost to brim with glossy, translucent rich brown thick gravy, thin pieces of tender pork liver and curled slices of pork intestine partially visible, a little finely minced ivory garlic suspended in the gravy, no greens. Two pleated Beijing steamed buns on a blurred plate further back, on a simple warm wood table, one elegant diagonal of window light on the bowl rim, cozy unpretentious northern Chinese breakfast, appetizing three-quarter overhead close-up. No rice or chopsticks. No overlaid text, no legible signs, no titles, logos, watermarks, frames, graphics or collages. No foreground faces, only small anonymous people if any. Clean, grounded documentary photography. This is the photo alone, no interface.

**京味一口**

Use case: product-mockup. A single premium enamel souvenir badge for a Chinese city travel journal, orthographic straight-on view, exact circle with a narrow polished pale gold rim. Rounded warm metallic gilt outlines between bold areas of opaque glossy hard enamel, rich cobalt blue, vermilion, butter yellow, forest jade and warm ivory with subtle highlights. A very tactile collector pin, crisp shapes simple enough to read even at 72 px, a restrained contemporary museum shop object. On the round badge: Three little cream glutinous rice roll slices with one thick red bean spiral on each (Beijing ludagun, not sushi), a low cobalt saucer, a small amber cup of tea with a single white curl of steam. Contrasting deep vermilion backdrop and ivory top, bright enamel, simple graphic shapes. No buildings. The disk fills 89% of a square 1:1 image, with clear even transparent margins around the entire circle. Interior is fully opaque, everything beyond the gold rim must be fully transparent. No written characters, no text, no dates, no letters, no ribbon or clasp, no stands, no shadow or background, no extra objects.

</details>

## 泉州摄影与寻味素材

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
