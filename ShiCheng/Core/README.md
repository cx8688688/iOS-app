# 旅行核心

这里使用 Foundation 和 Observation。SwiftPM 与 iOS 应用共用同一份代码和 [Guidebook.json](Guidebook.json)。两端都在读取时校验目录版本、路线和地点标识、题目答案、时间、坐标范围与来源链接。

## 内容维护

- `cityID` 表示城市，`id` 在路线层全局唯一。`theme` 指定初见（`classic`）、寻古（`heritage`）、摄影（`photo`）或寻味（`taste`）。新增同城或其他城市路线时追加 `trails`。城市选择按城市分组，搜索、时间建议与徽章册只看当前城市，收藏可以跨城打开。
- 站点和小吃标识在同一路线内唯一。鲜鱼口和西街的小吃可以分别收藏，选择小吃只会跳到关联街区。它不产生额外的打卡站或商户地图坐标。
- 内容修改保留已使用过的标识。每个地点提供图片名、资料链接、说明与搜索词。新增图片时放入 App 的资源目录。更换站点或增加必经站可能改变旧护照的完成条件，发布前需决定是否沿用原路线标识。
- `center` 只用于设定地图初始范围和过滤明显异地的结果。地图地点由系统按市、区和站名查询，跨区路线优先用站点的 `district` 覆盖路线默认区名，名称需命中 `mapNames`。步行预览按系统返回的实际线路绘制。
- `minutes` 是从容节奏的编辑建议值。轻快和细逛按原时长的三分之二和三分之四分配，四舍五入到五分钟。剩余时间只统计未打卡站点，不依据真实速度推算。

## 选段与重排

[Outing.swift](Outing.swift) 从当前未到站起列出后方未打卡站点。如果当前站已打卡，就从整线首个未到站开始。默认保留开头，「保留终点」则保留这段中最后一个未到站。按路线原顺序输出。先让能去的站点数尽量多，在站数相同的方案中选最宽松的节奏。给定 15 至 240 分钟和 0 或 15 分钟预留，连一站都放不下时禁止开始。预留属于总预算，去起点的路程不计入路线时长。

例如初见线有 65 分钟并预留 15 分钟，默认建议钟楼、西街，从容节奏共 50 分钟。保留终点时建议西街、开元寺，各 25 分钟。在西街打卡后打开重排，建议剩余预算为 40 分钟，仍包含 15 分钟预留。重排采用建议用时，用户可以按实际时间修正。

[Journey.swift](Journey.swift) 只激活与当前路线、节奏和站点匹配的方案。换到选段之外、选整线节奏或完成选段时取消短线约束。地图优先使用当前选段中相邻的前站。未到的站点不会因重排或完成短线自动打卡。选段和保留终点标记均支持缺省值，旧护照可以继续使用。

## 本机记录

`featuredID` 指向新用户首屏的 `beijing.roofline`。已选路线优先于默认值。未写明所选路线、只留有旧泉州初见记录的护照仍打开原路线。保留泉州的全部标识和原有文件格式。

护照按路线管理当前站、偏好、收藏顺序、线索选择和到访记录。重复打卡保留首次时间和已有手记。徽章按当前路线的全部站点判定，跳过线索不影响完成。

[TravelStore.swift](TravelStore.swift) 在主线程串行处理本机变化。从跨路线收藏出发或应用另一条路线的时间方案时，目标路线和当前站一起保存。普通写入失败保留内存草稿并提示重试。手记编辑先尝试写入候选副本，成功后才替换原内容，失败时可继续编辑或放弃。临时模式不写文件。

[PassportFile.swift](PassportFile.swift) 使用 Application Support 下的 `ShiCheng/Passport.json`。版本 1 以 JSON 原子写入，iOS 使用首次解锁后可访问的文件保护。读取失败、未来版本或已检测到外部改动时不覆盖原文件。它不提供跨进程并发写入或云同步。

[Souvenir.swift](Souvenir.swift) 的邀请卡只使用选定行程的公开资料和建议用时，已到站的状态变化不影响相同行程的卡片。仅向纪念票提供城市、标题、徽章、路线站名、小吃选择和选中的镜头文字，不传入手记、时间戳、定位或收藏列表。

北京摄影路线每站用 `frames` 指定一组可选镜头。同站的观察题、口味和镜头互斥，选项按稳定标识保存。取消选择或略过不影响打卡。制作纪念票时按站序拼接选中的镜头，未选时保留默认短句，不访问相机。

## 北京资料

- 寻古线根据故宫博物院的[角楼](https://www.dpm.org.cn/explore/building/236522.html)、[神武门](https://www.dpm.org.cn/explore/building/236456.html)及[参观导览](https://www.dpm.org.cn/Visit.html)设计门外观察题。终点在景山公园南门外，[万春亭](https://gygl.beijing.gov.cn/whgy/whgy_wsgc/201912/t20191206_885562.html)属于入园延伸。门票、开放和现场通行以当日公告为准。
- 摄影线根据[鼓楼](https://www.beijing.gov.cn/renwen/rwzyd/qxdw/zmzhzhpgj/zhgl/202309/t20230919_3262298.html)、[烟袋斜街](https://www.bjxch.gov.cn/rwxc/xxxq/pnidpv954519.html)和[银锭桥](https://tyj.beijing.gov.cn/bjsports/ztzl/tywhxxlyyzlxtj/tblx/10902463/index.html)设计取景提示。看不到远山时可选水面反光。
- 寻味线参考[前门步行路线](https://www.bjdch.gov.cn/ztzl/cyqn/dklzh/202407/t20240705_3738840.html)、[鲜鱼口](https://www.bjdch.gov.cn/ywdt/xdcb/202403/P020240327399239566493.pdf#page=4)、[炒肝](https://japanese.beijing.gov.cn/travellinginbeijing/dining/202007/t20200727_1962188.html)、[驴打滚](https://nyncj.beijing.gov.cn/nyj/zwgk/ztgk/hlgdn_xqjjx/743927398/index.html)和[大栅栏老字号](https://www.bjxch.gov.cn/xcsj/sjx/sjyl/pnidpv31.html)。口味可选，不指定商家，站点顺序、停留和备选由项目编辑，尚待试走。

## 泉州资料

- [泉州市政府的古城游览资料](https://www.quanzhou.gov.cn/lyb/lytj/lyrxtj/201810/t20181031_785574.htm)用于安排体验顺序。[泉州网钟楼报道](https://www.qzwb.com/gb/content/2019-12/31/content_7015909.htm)和[市政府双塔资料](https://www.quanzhou.gov.cn/lyb/qzzz/200407/t20040726_3125.htm)支持两道观察题。
- 特色小吃参考[泉州美食路线](https://www.quanzhou.gov.cn/lyb/lyxw/202601/t20260119_3258243.htm)、[润饼介绍](https://www.quanzhou.gov.cn/lyb/tstc/tsxc/201510/t20151025_177006.htm)、[满煎糕介绍](https://www.qzwb.com/spec/content/2020-03/19/content_7025454.htm)和[西街西报道](https://szb.qzwb.com/qzwb/pad/cons/202511/27/content_162439.html)。体验中不承诺具体摊位、营业日期、价格或配料。
- 摄影线的取景提示参考[中山路骑楼](https://gzw.quanzhou.gov.cn/gzdt/gqdt/202211/t20221111_2798571.htm)、[金鱼巷石板与拱桥栏杆](https://szb.qzwb.com/qzwb/pc/cons/202505/09/content_133733.html)、[街巷旧貌](https://www.qzwb.com/gb/content/2018-04/19/content_5805988.htm)和[府文庙建筑](https://www.quanzhou.gov.cn/lyb/lysy/zjsm/200805/t20080515_3489.htm)。现场景观、进入和拍摄条件待复核。
- 寻味线参考[泉州美食路线](https://www.quanzhou.gov.cn/gastronomy/ch/scdt/sdxw/202604/t20260428_3287022.htm)、[东街肉粽](https://quanzhou.gov.cn/gastronomy/ch/msjy/fypx/202501/t20250104_3126948.htm)、[金鱼巷元宵圆](https://www.quanzhou.gov.cn/gastronomy/ch/scdt/sdxw/202512/t20251210_3239626.htm)、[水门巷](https://www.qzwb.com/gb/content/2022-01/07/content_7122629.htm)、[面线糊](https://www.quanzhou.gov.cn/gastronomy/ch/msjy/fypx/202501/t20250104_3126950.htm)和[油条搭配](https://quanzhou.gov.cn/lyb/tstc/qzlzh/200504/t20050422_3237.htm)。三条线的顺序、预算和观察题由本项目编辑，资料链接不代表官方推荐本应用的整条路线。
