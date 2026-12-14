# Lyrics Book v2 跨平台开发规格书（Flutter + Material 3）

## 1. 项目背景与目标
将现有的 Python-docx 单文件歌词本脚本重构为跨平台桌面与移动应用 **Lyrics Book**。保留原版「霞鹜新晰黑 + A5 紧凑双栏 + 多语言对照」的核心排版手感，彻底修复旧版 LRC 解析缺陷，并实现「HTML 排版 → 逻辑矢量 PDF → 专业书籍装订拼版」全自动流水线。

- **目标平台与发布产物**：
  - **Windows (x64)**：便携版 `.zip`（优先）及安装包
  - **Linux (x64)**：`.AppImage` / `.tar.gz`
  - **Android (arm64-v8a / universal)**：`.apk`（同时覆盖 HarmonyOS 4.x 及通过卓易通运行的环境）
  - **iOS (arm64)**：通过 GitHub Actions `macos-latest` 打包未签名 `.ipa`（供用户自签侧载）

---

## 2. 技术选型与架构分层

### 2.1 框架与核心依赖
- **UI 框架**：Flutter 3.x + **Material 3** (`useMaterial3: true`)
- **状态管理**：`riverpod` 或 `provider`（保持轻量，避免过度封装）
- **内置字体**：`assets/fonts/LXGWNeoXiHei.ttf`（霞鹜新晰黑），同时用于应用预览与 HTML `@font-face` 嵌入，用户无需系统安装字体。
- **阶段一（HTML → 逻辑单页 PDF）**：
  - 定义统一接口 `HtmlToPdfEngine`，输入 HTML 字符串与目标逻辑页尺寸，输出矢量 PDF `Uint8List`。
  - HTML 模板内嵌离线版 `paged.polyfill.js`（MIT），用于精确计算双栏分页、真实目录页码（`target-counter`）与边注页码。
  - **Android**：原生 `MethodChannel` 调用 `android.webkit.WebView` + `PrintDocumentAdapter` 导出矢量 PDF（等待 JS 发出 `PAGED_RENDER_DONE` 信号后再打印）。
  - **iOS**：原生 `MethodChannel` 调用 `WKWebView` + `UIPrintPageRenderer` 渲染到 `UIGraphicsPDFRenderer`（同样等待 `PAGED_RENDER_DONE` 信号）。
  - **Windows / Linux**：自动探测本机 Edge / Chrome / Chromium / Brave 可执行路径（支持用户在设置页手动指定），通过 `--headless=new --disable-gpu --no-pdf-header-footer --virtual-time-budget=10000 --print-to-pdf=...` 生成矢量 PDF（利用临时本地 HTTP/File 服务加载内嵌字体与 `paged.polyfill.js`）。
- **阶段二（PDF 矢量拼版引擎）**：
  - **拼版规划层（纯 Dart）**：`ImpositionPlanner` 为纯函数模块，根据总页数、装订模式、翻面方式、爬移补偿等生成确定性的 `ImpositionPlan`（每张物理纸正反面的源页码、坐标、缩放比例、旋转角度、裁切线坐标），编写 100% 单元测试。
  - **PDF 执行层（内置 `pdf-lib`）**：将离线版 `pdf-lib.min.js`（MIT）置于 `assets/js/`，通过 `flutter_js`（Win/Linux/Android 使用 QuickJS，iOS 使用系统 JavaScriptCore）执行 `PDFDocument.load()` → `embedPdf()` → `drawPage()`（PDF Form XObject 无损矢量嵌入，严禁转位图）。

### 2.2 强制去“AI 味” Material 3 设计规范（严格执行）
1. **克制的纸墨配色**：
   - 使用 `ColorScheme.fromSeed` 配合极低饱和度靛蓝/青墨种子色（如 `#3A4E6C`），并手动覆写 `surface` 系列为温润纸感中性色：
     - 浅色底：`#F8F7F4`，卡片/容器底：`#F1EFEA`，边框分割线：`#E2DFD7`，主字色：`#1C1B19`。
     - 深色底：`#141413`，容器底：`#1D1D1B`，边框分割线：`#2E2D2A`。
   - **严禁**：紫蓝霓虹渐变、发光描边、高饱和彩色背景卡片、拟态毛玻璃叠层。
2. **克制的层级与组件**：
   - 卡片默认 `elevation: 0`，使用 `1px` 细描边（`outlineVariant`）与合理留白建立视觉层级，不使用重阴影。
   - **严禁**：在界面中使用任何 Emoji 充当图标；所有图标统一使用 `Icons.*_outlined`（线性图标）。
   - **严禁**：空洞的欢迎横幅、营销口号、假统计仪表盘、多余装饰标签。
3. **响应式布局**：
   - 桌面宽屏（宽度 >= 840dp）：左侧紧凑 `NavigationRail`（歌曲导入与管理 / 排版样式 / 装订与导出）+ 中间配置工作区 + 右侧实时排版/拼版示意图预览。
   - 移动窄屏（宽度 < 840dp）：底部 3 标签 `NavigationBar`，预览页独立全屏查看。

---

## 3. LRC 解析引擎升级规范（修复原版所有已知 Bug）

### 3.1 兼容输入源
- 支持批量选择多个 `.lrc` 文件、选择整个文件夹（桌面端/Android）、拖拽导入（桌面端），并保留自定义排序（支持拖拽调序、按文件名排序、按语言分组排序）。
- 兼容 `163MusicLyrics` 导出的所有格式：标准时间戳 `[mm:ss.xx]` / `[mm:ss.xxx]` / `[mm:ss:xx]`、同行多时间戳 `[00:12.00][01:34.00]歌词`、以及 UTF-8 / UTF-8 BOM / GBK 编码容错。

### 3.2 纯音乐与制作人员元数据过滤（修复 V 家曲 Bug）
- **纯音乐自动跳过**（但在导入报告中列出被跳过曲目，支持取消跳过）：匹配 `纯音乐，请欣赏`、`纯音乐，请您欣赏`、`此歌曲为没有填词的纯音乐` 等。
- **元数据行过滤**：
  - 跳过 `[ti:] [ar:] [al:] [by:] [offset:]` 等标准 ID3 标签（同时可提取 `ti`/`ar` 作为可选歌曲元信息，默认标题取去除扩展名的文件名）。
  - 跳过含制作人员前缀的行（正则匹配，支持用户在设置中自定义增删关键字）：
    `^\s*(作词|填词|词|作曲|曲|编曲|制作人|调教|调校|调音|混音|母带|曲绘|绘师|美工|PV|视频|策划|统筹|监制|和声|吉他|贝斯|鼓|弦乐|录音|发行|出品|OP|SP|Vocal|Lyrics|Composed|Arranged|Mix|Mixing|Mastering|Tuning|Illust|by)\s*[:：]`

### 3.3 精准语言检测（修复《下等马》误判 Bug）
- 统计正文（已去时间戳与元数据）的字符分布：
  - `kanaCount`：平假名 + 片假名（`\u3040-\u309F\u30A0-\u30FF`）
  - `hanziCount`：汉字（`\u4E00-\u9FFF`）
  - `latinCount`：英文字母（`[A-Za-z]`）
- 判定规则：
  - **日文 (`japanese`)**：含假名的行数 >= 3（或占总行数 >= 15%）且 `kanaCount / (kanaCount + hanziCount + 1) >= 0.12`。避免中文歌里偶发一句“すみません”触发误判。
  - **中文 (`chinese`)**：不满足日文条件，且 `hanziCount` 占主要比例（含普通话与粤语）。
  - **英文 (`english`)**：不满足日文条件，且原词行以拉丁字母为主（即使附带中文翻译行，依据每个时间戳组的首行语言判定）。
- **人工纠偏**：歌曲列表每条均显示识别出的语言标签（日 / 中 / 英），点击可直接手动切换并立即生效。

### 3.4 时间戳聚合解析（修复《Avid》中日英混排错位 Bug）
- **核心原则**：按时间戳（允许 `<= 20ms` 误差容忍）将同一时刻的多行归为同一个 `LyricGroup`，**彻底抛弃原版“每 3 行硬切”逻辑**。
- **组内角色分类**：
  - **日文模式**：
    - 含假名 → `primary`（日文原词）
    - 若组内尚无含假名行，且存在纯英文/拉丁行 + 中文行 → 英文行作 `primary`（兼容《Avid》类纯英乐句），中文行作 `translation`，`pronunciation` 为空（绝不错位）。
    - 若组内已有日文 `primary`，纯拉丁/罗马音行 → `pronunciation`（罗马音），无假名汉字行 → `translation`（中文译文）。
  - **中文模式**：
    - 含汉字行 → `primary`（中文/粤语歌词）
    - 纯字母/数字/声调符号行（如普通话拼音或粤拼 `jyutping`）→ `pronunciation`
  - **英文模式**：
    - 以拉丁字母为主的行 → `primary`（英文原词）
    - 含汉字行 → `translation`（中文译文）
- **无时间戳/错开时间戳兜底**：若整首歌所有行时间戳均不重复，自动回退到基于相邻行字符集特征的启发式配对，仍禁止固定 3 行硬切。

---

## 4. HTML 排版模板规范（还原并增强原版手感）

- **逻辑页面默认规格**：A5 竖版（`148mm × 210mm`），可切换为 A4 竖版（`210mm × 297mm`）。
- **默认紧凑参数**（与原版 Python 脚本一脉相承，均开放滑块/输入框微调）：
  - 栏数：默认 **2 栏**（可切换 1 栏 / 2 栏），栏间距 `3mm`（紧凑）。
  - 页边距：左右 `8mm`，上下 `6mm`（支持开启**镜像装订边距**，奇偶页内侧额外增加 `gutter` 留白，默认 `2mm`）。
  - 字体：默认内嵌 `霞鹜新晰黑 (LXGWNeoXiHei)`，支持导入自定义 `.ttf/.otf`。
  - 字号与配色默认预设：
    - 目录标题：`10pt` 居中加粗；目录条目：`8pt` 双栏，右侧自动填真实页码 + 引导点线（`leader('.') target-counter(attr(href), page)`）。
    - 歌曲标题：`9pt` 加粗，跨双栏居中（`column-span: all`）。
    - 原词（日/中/英）：`8pt`，炭黑 `#1A1A1A`。
    - 罗马音（日文模式）：与日文同行显示（可选改为独立换行显示），`6.5pt`，中灰 `#646464`。
    - 拼音/粤拼（中文模式）：独立行，`7pt`，中灰 `#646464`。
    - 中文译文（日/英模式）：独立行，`7.5pt`，靛蓝 `#323296`，组后间距 `3pt`。
- **换页策略**：
  - 支持选择「每首歌强制新页开始」（默认，便于查阅）或「紧凑连排」（省纸模式，歌曲间仅留分隔线与间距）。
  - 每组歌词（原词+注音+译文）设置 `break-inside: avoid`，杜绝同一句歌词被拦腰截断到下一栏或下一页。
- **不占正文的微距页码**：
  - 默认开启，渲染在底边距外角（奇数页右下、偶数页左下），字号 `6pt`，距离纸张底边 `2.2mm`，封面与目录页自动隐藏，**不额外增加页脚高度、不挤占歌词行数**。

---

## 5. 输出模式、装订拼版算法与动态矢量图例

### 5.1 输出模式开关
1. **书本装订拼版模式（默认勾选 `impositionEnabled = true`，可随时修改/关闭）**：
   - 默认目标物理纸张：**A4 横向（`297mm × 210mm`）**，将逻辑页等比 **1/2 缩放为 A5（`148.5mm × 210mm`）**，左右 2-up 排布。
   - 必须提供 **双面打印翻转方式** 选项：
     - `SHORT_EDGE`（短边翻转，默认）：背面不旋转（`0°`）。
     - `LONG_EDGE`（长边翻转）：背面整页旋转 `180°`，适配只支持或默认长边翻转的家用打印机。
2. **第三方厂印/直出单页模式（关闭拼版 `impositionEnabled = false`）**：
   - 跳过阶段二拼版，直接输出逻辑顺序单页 PDF（第 `1, 2, 3, ..., N` 页）。
   - 支持直接选择输出 **实际 A5（`148mm × 210mm`）** 或 **实际 A4（`210mm × 297mm`）**。
   - 可选印厂辅助选项：奇偶页镜像内边距（Gutter）、`3mm` 出血位与四角裁切线（供专业印厂裁切）。

### 5.2 四种装订方式精确算法
设阶段一产出的逻辑总页数为 `N`（页码从 `1` 开始；超出 `N` 的页码为空白页）。空白补页默认插入在封底之前（如果启用了独立封底）或文档末尾（可配置）。

1. **骑马钉装订（`SADDLE_STITCH`，默认）**
   - 适用：薄本（建议 `N <= 48`，超出时在 UI 显示温和提示，建议切换「分帖锁线」或「中裁叠放」）。
   - 补白：`P = ceil(N / 4) * 4`，物理 A4 张数 `S = P / 4`。
   - 第 `i` 张 A4（`i = 0 .. S-1`，从最外张到最内张）：
     - 正面：`[左 = P - 2*i, 右 = 2*i + 1]`
     - 背面：`[左 = 2*i + 2, 右 = P - 2*i - 1]`
   - 可选进阶参数：**爬移补偿（Creep）**，按总张数与纸张克重（默认 80g）微调内层页面向中缝内缩。
      - **默认关闭**，作为可选开关放在「装订与导出」面板：家庭打印不裁书口时用不到。
      - 开关需附提示：内层页面向中缝内缩、内层缩得比外层多，仅在成品要统一修边（切齐书口）时开启；若交给印厂做骑马钉，建议先询问对方是否需要你提供爬移补偿，多数情况下直接提供 A5 单页 PDF 让对方拼版更合适。

2. **分帖锁线 / 分帖胶装（`SIGNATURE_BOOKLET`）**
   - 适用：厚歌词本（替代旧版手工拆小册子），按帖分别对折后再摞齐穿线或刷胶。
   - 参数：每帖逻辑页数 `Q`（可选 `8 / 12 / 16 / 20 / 24 / 32`，默认 `16` 页即 4 张 A4）。
   - 逻辑：将 `1..N` 按每 `Q` 页切分为若干帖（最后一帖若不足 `Q` 页，仅需补齐到 4 的倍数即可，避免末尾塞入过多空白页），每帖内部独立套用骑马钉公式，按帖顺序拼接输出。

3. **中裁叠放装订（`CUT_AND_STACK`，适用无线胶装 / 活页打孔 / 线圈装）**
   - 适用：A4 双面打印完从正中一刀裁开成两叠 A5，左叠直接叠放在右叠上方即页码全连续。
   - 补白：`P = ceil(N / 4) * 4`，半本页数 `H = P / 2`，物理张数 `S = P / 4`。
   - 第 `i` 张 A4（`i = 0 .. S-1`）：
     - 正面：`[左 = 2*i + 1, 右 = H + 2*i + 1]`
     - 背面：`[左 = H + 2*i + 2, 右 = 2*i + 2]`
   - 默认在正反面中缝顶部/底部绘制极细裁切对位线（可关闭）。

4. **单面折页 / 筒子页（`FRENCH_FOLD_SINGLE_SIDED`，无需双面打印机）**
   - 适用：单面打印后对折，空白面朝内隐藏，无双面打印机或偏好中式线装手感用户使用。
   - 补白：`P = ceil(N / 2) * 2`，每张 A4 仅印单面：第 `i` 张为 `[左 = 2*i + 2, 右 = 2*i + 1]`（支持选择折口在右侧中式线装或折口在左侧现代装订）。

### 5.3 交互式装订图例组件（核心 UI 需求）
在「装订与导出」面板中，必须使用 Flutter `CustomPainter` 绘制清晰、随浅/深色主题自适应的**矢量装订图例卡片**，包含两部分：
1. **装订结构示意图**：直观画出纸张对折虚线、订书针位置（骑马钉）、多帖叠加形态（分帖锁线）、中缝剪刀裁切线与叠放箭头（中裁叠放）、单面折合形态（单面折页）。
2. **动态纸张落位预览**：根据当前歌曲列表预估（或已渲染）的实际总页数 `N`，实时算出所需 A4 纸张数 `S`、补白页数，并用缩略纸片直观展示 **第 1 张 A4 正面 `[左页 | 右页]` 与 背面 `[左页 | 右页]`** 及对应的打印机翻面箭头（短边/长边切换时箭头实时变化）。

---

## 6. GitHub Actions 四端自动构建（`.github/workflows/build.yml`）
需随项目一并生成完整可用的 CI 工作流，触发条件为 `workflow_dispatch` 与 `v*` Tag 推送，输出四个 Job 产物：
1. `build-windows` (`windows-latest`)：`flutter build windows --release` → 打包便携版 `.zip`。
2. `build-linux` (`ubuntu-latest`)：安装 GTK/Ninja 依赖，`flutter build linux --release` → 打包 `.tar.gz`（可选 AppImage）。
3. `build-android` (`ubuntu-latest`)：`flutter build apk --release` → 上传 `.apk`。
4. `build-ios-unsigned-ipa` (`macos-latest`)：
   - 运行 `flutter build ios --release --no-codesign`
   - 在 `build/ios/iphoneos/` 下创建 `Payload/`，拷贝 `Runner.app` 进去，压缩为 `LyricsBook-iOS-unsigned.ipa` 并上传 Artifact（无需 Apple Developer 付费证书）。

---

## 7. 分阶段开发里程碑（严格按顺序交付）
- **Phase 1：纯 Dart 核心引擎 + 完整单元测试**
  - 完成工程初始化、数据模型、新版 LRC 解析器（必须内置单元测试覆盖：《下等马》单句夹杂假名、《Avid》中日英混排无罗马音、V 家“调教”元数据、纯音乐跳过、同行多时间戳）。
  - 完成 `ImpositionPlanner` 四种装订模式 + 长短边翻转 + 爬移偏移的纯 Dart 算法，并编写 `N = 1, 3, 4, 5, 8, 12, 16, 20, 50` 的全矩阵单元测试。
  - 全部 `flutter test` 通过后再进入下一阶段。
- **Phase 2：HTML 模板 + 两阶段 PDF 引擎（桌面端先跑通）**
  - 完成 HTML 模板生成器（内置 `LXGWNeoXiHei.ttf` + `paged.polyfill.js` 真实目录页码与微距页码）。
  - 完成 Windows/Linux 无头浏览器 PDF 导出与 `flutter_js` + `pdf-lib` 矢量拼版执行层，端到端实测生成可打开的 A4 骑马钉 PDF 与 A5 单页 PDF。
- **Phase 3：MD3 完整界面 + 动态矢量装订图例**
  - 按 2.2 节反 AI 味规范实现完整桌面/移动自适应界面、歌曲导入/排序/语言手动纠偏、排版参数配置、交互式装订图例组件。
- **Phase 4：Android / iOS 原生桥接 + GitHub Actions CI**
  - 补全 Android (`WebView` + `PrintDocumentAdapter`) 与 iOS (`WKWebView` + `UIPrintPageRenderer`) 的原生 PDF 桥接代码。
  - 编写并验证 `.github/workflows/build.yml`，确保四端 Artifact 全部编译通过。




## 另注

下面这套脚手架直接定义了 **Dart 规划层 → JS 执行层** 的 JSON 契约和完整的 `assets/js/impose.js`。把它直接附进 `SPEC.md` 末尾（或先放进仓库），能避开 Agent 写 `pdf-lib` 时最容易翻车的三个坑：

1. **PDF 原点在左下角 + 旋转锚点偏移**：`pdf-lib` 旋转 180° 时绕 `(x, y)` 锚点转，不补回宽高页面会直接飞出画布。
2. **长边翻转左右槽位未对调**：整页旋转 180° 时，左右两页必须同时互换位置且倒置，且不能依赖容易被打印机驱动忽略的 PDF `/Rotate` 元数据。
3. **QuickJS 缺少 `atob` / `btoa**`：内置轻量纯 JS Base64 编解码，保证 Windows / Linux / Android（QuickJS）与 iOS（JavaScriptCore）行为 100% 一致。

---

### 一、Dart 传入 JS 的 `ImpositionPlan` JSON 契约

Dart 的 `ImpositionPlanner` 只负责算出下面这个确定性 JSON（100% 纯逻辑可单测），不碰任何 PDF 二进制细节：

```json
{
  "sheetWidthMm": 297.0,
  "sheetHeightMm": 210.0,
  "marks": {
    "centerFoldTick": true,
    "centerCutLine": false,
    "cornerCropMarks": false,
    "bleedMm": 0.0
  },
  "sheets": [
    {
      "rotate180": false,
      "slots": [
        { "pageNumber": 16, "xMm": 0.0, "yMm": 0.0, "widthMm": 148.5, "heightMm": 210.0, "offsetXMm": 0.0, "offsetYMm": 0.0, "rotation": 0 },
        { "pageNumber": 1,  "xMm": 148.5, "yMm": 0.0, "widthMm": 148.5, "heightMm": 210.0, "offsetXMm": 0.0, "offsetYMm": 0.0, "rotation": 0 }
      ]
    },
    {
      "rotate180": false,
      "slots": [
        { "pageNumber": 2,  "xMm": 0.0, "yMm": 0.0, "widthMm": 148.5, "heightMm": 210.0, "offsetXMm": 0.0, "offsetYMm": 0.0, "rotation": 0 },
        { "pageNumber": 15, "xMm": 148.5, "yMm": 0.0, "widthMm": 148.5, "heightMm": 210.0, "offsetXMm": 0.0, "offsetYMm": 0.0, "rotation": 0 }
      ]
    }
  ]
}

```

* **`pageNumber`**：1-based 逻辑页码；`null` 或超出源 PDF 总页数时自动留空（补白页）。
* **`rotate180`**：当用户选择 **长边翻转 (`LONG_EDGE`)** 时，Dart 只需把背面纸张的 `rotate180` 设为 `true`，无需自己手动颠倒槽位和爬移方向。
* **`offsetXMm`**：用于爬移补偿（Creep），正值向右、负值向左，由 Dart 按纸张序号与克重计算传入。
* **厂印直出单页模式**：若不需要加出血/裁切线，可直接跳过 JS 输出阶段一 PDF；若用户开启了 3mm 出血与裁切角线，只需把 `sheetWidthMm/HeightMm` 设为 `成品尺寸 + 2 * bleedMm`、每张放 1 个槽位并开启 `cornerCropMarks: true`，一套引擎通吃。

---

### 二、`assets/js/impose.js` 完整脚手架

先在运行时加载官方离线版 `assets/js/pdf-lib.min.js`（确保 `globalThis.PDFLib` 可用），再加载本文件：

```javascript
/**
 * Lyrics Book - Vector PDF Imposition Bridge (pdf-lib)
 * Compatible with QuickJS (Windows/Linux/Android via flutter_js) & JavaScriptCore (iOS).
 * Requires globalThis.PDFLib to be evaluated beforehand.
 */
(function (global) {
  'use strict';

  const MM_TO_PT = 72.0 / 25.4;
  const B64_CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  const B64_LOOKUP = new Uint8Array(256);
  for (let i = 0; i < B64_CHARS.length; i++) {
    B64_LOOKUP[B64_CHARS.charCodeAt(i)] = i;
  }

  function base64ToUint8Array(base64) {
    const clean = base64.replace(/[\r\n\s]/g, '');
    const len = clean.length;
    let pad = 0;
    if (len >= 2 && clean[len - 1] === '=') pad++;
    if (len >= 2 && clean[len - 2] === '=') pad++;
    const out = new Uint8Array(((len * 3) >> 2) - pad);

    let p = 0;
    for (let i = 0; i < len; i += 4) {
      const a = B64_LOOKUP[clean.charCodeAt(i)];
      const b = B64_LOOKUP[clean.charCodeAt(i + 1)];
      const c = B64_LOOKUP[clean.charCodeAt(i + 2)];
      const d = B64_LOOKUP[clean.charCodeAt(i + 3)];
      const triple = (a << 18) | (b << 12) | (c << 6) | d;
      if (p < out.length) out[p++] = (triple >> 16) & 0xff;
      if (p < out.length) out[p++] = (triple >> 8) & 0xff;
      if (p < out.length) out[p++] = triple & 0xff;
    }
    return out;
  }

  function uint8ArrayToBase64(bytes) {
    const chunks = [];
    const len = bytes.length;
    for (let i = 0; i < len; i += 3) {
      const b0 = bytes[i];
      const b1 = i + 1 < len ? bytes[i + 1] : 0;
      const b2 = i + 2 < len ? bytes[i + 2] : 0;
      const triple = (b0 << 16) | (b1 << 8) | b2;
      chunks.push(
        B64_CHARS[(triple >> 18) & 63],
        B64_CHARS[(triple >> 12) & 63],
        i + 1 < len ? B64_CHARS[(triple >> 6) & 63] : '=',
        i + 2 < len ? B64_CHARS[triple & 63] : '='
      );
    }
    return chunks.join('');
  }

  function drawGuideMarks(page, sheetW, sheetH, marks, rgb) {
    if (!marks) return;
    const markColor = rgb(0.5, 0.5, 0.5);
    const midX = sheetW / 2;

    // 骑马钉/分帖中缝折痕短刻度（顶部与底部各 4mm，不侵入文字区）
    if (marks.centerFoldTick) {
      const tick = 4.0 * MM_TO_PT;
      page.drawLine({ start: { x: midX, y: 0 }, end: { x: midX, y: tick }, thickness: 0.4, color: markColor });
      page.drawLine({ start: { x: midX, y: sheetH - tick }, end: { x: midX, y: sheetH }, thickness: 0.4, color: markColor });
    }

    // 中裁叠放中缝虚线裁切线
    if (marks.centerCutLine) {
      page.drawLine({
        start: { x: midX, y: 0 },
        end: { x: midX, y: sheetH },
        thickness: 0.35,
        color: markColor,
        dashArray: [3, 3],
      });
    }

    // 厂印四角裁切角线（配合 bleedMm 使用）
    if (marks.cornerCropMarks && marks.bleedMm > 0) {
      const b = marks.bleedMm * MM_TO_PT;
      const gap = 1.0 * MM_TO_PT;
      const drawCorner = (cx, cy, dx, dy) => {
        page.drawLine({
          start: { x: cx + dx * gap, y: cy },
          end: { x: cx + dx * b, y: cy },
          thickness: 0.4,
          color: markColor,
        });
        page.drawLine({
          start: { x: cx, y: cy + dy * gap },
          end: { x: cx, y: cy + dy * b },
          thickness: 0.4,
          color: markColor,
        });
      };
      drawCorner(b, b, -1, -1);
      drawCorner(sheetW - b, b, 1, -1);
      drawCorner(b, sheetH - b, -1, 1);
      drawCorner(sheetW - b, sheetH - b, 1, 1);
    }
  }

  /**
   * 核心入口：由 Dart 通过 flutter_js 调用
   * @param {string} srcPdfBase64 阶段一生成的逻辑单页 PDF (Base64)
   * @param {string} planJson     ImpositionPlan 序列化 JSON
   * @returns {Promise<string>}   拼版后的矢量 PDF (Base64)
   */
  async function imposePdfBase64(srcPdfBase64, planJson) {
    if (!global.PDFLib) {
      throw new Error('PDFLib is not loaded. Evaluate pdf-lib.min.js first.');
    }
    const { PDFDocument, degrees, rgb } = global.PDFLib;
    const plan = typeof planJson === 'string' ? JSON.parse(planJson) : planJson;

    const srcBytes = base64ToUint8Array(srcPdfBase64);
    const srcDoc = await PDFDocument.load(srcBytes);
    const outDoc = await PDFDocument.create();

    // 将源 PDF 所有页一次性嵌入为 PDF Form XObject（纯矢量、零重复流）
    const embeddedPages = await outDoc.embedPages(srcDoc.getPages());
    const totalSrcPages = embeddedPages.length;

    const sheetW = plan.sheetWidthMm * MM_TO_PT;
    const sheetH = plan.sheetHeightMm * MM_TO_PT;

    for (const sheet of plan.sheets) {
      const outPage = outDoc.addPage([sheetW, sheetH]);
      const flipSheet180 = Boolean(sheet.rotate180);

      for (const slot of sheet.slots) {
        const idx = slot.pageNumber ? slot.pageNumber - 1 : -1;
        if (idx < 0 || idx >= totalSrcPages) continue; // 空白补页直接跳过

        const embedded = embeddedPages[idx];
        const slotW = slot.widthMm * MM_TO_PT;
        const slotH = slot.heightMm * MM_TO_PT;

        // 等比适配槽位：源页为 A4 自动按 0.7071 缩进 A5 槽位；源页为 A5 则 1:1 居中贴合
        const scale = Math.min(slotW / embedded.width, slotH / embedded.height);
        const drawW = embedded.width * scale;
        const drawH = embedded.height * scale;

        // 未旋转状态下的左下角坐标（含居中对齐与爬移偏移）
        let bx = slot.xMm * MM_TO_PT + (slotW - drawW) / 2 + (slot.offsetXMm || 0) * MM_TO_PT;
        let by = slot.yMm * MM_TO_PT + (slotH - drawH) / 2 + (slot.offsetYMm || 0) * MM_TO_PT;
        let rot = ((slot.rotation || 0) % 360 + 360) % 360;

        // 长边翻转：整张纸绕中心点精确旋转 180°（左右互换 + 内容倒置，兼容所有打印机驱动）
        if (flipSheet180) {
          bx = sheetW - bx - drawW;
          by = sheetH - by - drawH;
          rot = (rot + 180) % 360;
        }

        // pdf-lib 绕 (x, y) 锚点旋转，180° 需将锚点移至盒体右上角
        let anchorX = bx;
        let anchorY = by;
        if (rot === 180) {
          anchorX = bx + drawW;
          anchorY = by + drawH;
        }

        outPage.drawPage(embedded, {
          x: anchorX,
          y: anchorY,
          xScale: scale,
          yScale: scale,
          rotate: degrees(rot),
        });
      }

      drawGuideMarks(outPage, sheetW, sheetH, plan.marks, rgb);
    }

    const outBytes = await outDoc.save();
    return uint8ArrayToBase64(outBytes);
  }

  global.imposePdfBase64 = imposePdfBase64;
})(globalThis);

```

---

### 三、给 Agent 接 Dart 时的 3 条硬约束（附在规格书 Phase 2 下）

1. **JS 引擎初始化顺序**：先加载 `assets/js/pdf-lib.min.js`，再加载 `assets/js/impose.js`，避免在每次导出时重复初始化运行时（可做成单例懒加载）。
2. **异步 Promise 调用**：在 `flutter_js` 中调用 `imposePdfBase64` 必须走 `evaluateAsync` + `handlePromise`（并触发事件循环），禁止用同步 `evaluate`，否则只能拿到 `[object Promise]`。
3. **传参安全**：把 `srcPdfBase64` 和 `planJson` 通过 `jsonEncode` 安全转义后再拼进 JS 调用语句，或先挂到 `globalThis.__SRC_PDF` / `globalThis.__PLAN_JSON` 上执行，执行完立即 `delete` 释放内存，防止超大歌词本导致字符串解析溢出。