# 浏览器体验版

这里仅用于在浏览器中试走拾城的界面与流程。它读取与 iOS 相同的路线文件及图片，不加入 Xcode 目标。已经打包好的 HTML 可直接在浏览器打开，无需本地服务。

- `index.html` 是单页外壳，保留所用图形的许可声明。`city.css` 负责浅色、深色、排版与不同屏幕的布局。
- `app.js` 管理两城六线切换、时间建议、护照、手记及卡片制作。`build.cjs` 读取上级目录的 Core 和 App 资源，嵌入数据和代码，计算单文件的脚本摘要。
- 在项目根目录的虚拟环境中可运行 `node ShiCheng/Preview/build.cjs output/ShiCheng-Local.html`。默认模式只需要 Node.js，会原样内嵌图片。可加 `--webp`，使用本机可用的 Playwright 与 Chromium 生成小体积版本。开发者可用环境变量 `CHROME_PATH` 指定浏览器路径。两种模式均不需要上传图片。

只使用当前浏览器的本地存储。全新护照默认北京。同源下的泉州 v1、v2 记录可在首次打开时读入，优先使用较新存档，首次修改时写入 `shicheng.preview.v3`，原始记录不覆盖。浏览器对本地文件隔离方式不同，换路径或换浏览器可能无法恢复记录。体验版与 iPhone 应用不互相同步。

## 构建与回归

当前目录是解压后项目内的 Preview。命令以其上一级 ShiCheng 为起点。普通封装仅需 Node.js，默认内嵌 PNG。下面第一组命令从源码制作新的 HTML，便于和交付版区分。

```bash
cd "$HOME/Downloads/ShiCheng"
node Preview/build.cjs ../ShiCheng-Local.html
```

[check.cjs](check.cjs) 使用 Playwright 的独立浏览器上下文，测试记录不写到日常浏览器。已配备 Node.js、可解析的 Playwright 模块和配套浏览器时，执行以下命令。Chromium 可用 `CHROME_PATH` 指向已有可执行文件，WebKit 使用 Playwright 对应版本的测试引擎。

```bash
cd "$HOME/Downloads/ShiCheng"
node Preview/build.cjs ../ShiCheng-Compact.html --webp
node Preview/check.cjs ../ShiCheng-Compact.html
node Preview/check.cjs ../ShiCheng-Compact.html --webkit
```

两种引擎均打开同一个本地文件，拦截并记录 HTTP 与 HTTPS 请求。Chromium 另启用断网模式，并在回归时关闭硬件加速以便逐字节核对票面。Windows 测试引擎 WebKit 的断网模式会连本地文件一起阻止，因此该配置仅启用请求拦截。脚本检查 130 项交互断言、16 次 PNG 下载、11 种尺寸下的 528 个主页面和 396 个弹层布局。布局断言覆盖横向溢出、底栏和主要操作的位置，纵向内容可滚动。照片测试使用项目内的骑楼图，没有读取系统相册。
