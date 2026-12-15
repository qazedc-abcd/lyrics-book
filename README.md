<p align="center">
  <img src="photos/logo.jpg" width="144" height="144" alt="歌词本生成器 Logo" />
</p>

<h1 align="center">歌词本生成器（Lyrics Book）</h1>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Windows%20x64%20%7C%20Linux%20x64%20%7C%20Android%207.0%2B-38C172" alt="Platform" />
  <img src="https://img.shields.io/badge/Flutter-3.41.5-2F80ED?logo=flutter&logoColor=white" alt="Flutter" />
  <a href="COPYING"><img src="https://img.shields.io/badge/License-GPL--3.0--only-7E57C2" alt="License" /></a>
  <img src="https://img.shields.io/badge/UI-Material%203-00897B" alt="UI" />
  <a href="https://github.com/qazedc-abcd/lyrics-book/releases"><img src="https://img.shields.io/badge/Version-1.0.1-E07A2F" alt="Version" /></a>
</p>

网购歌词本太多歌曲不喜欢怎么办？自己~~纯度太高~~听的歌与他人不太一样怎么办？欢迎使用歌词本生成器，自定义生成自己想要的歌词本吧！

跨平台多语言歌词本排版与书籍装订拼版工具（Flutter + Material 3）。支持**中文（含普通话拼音与粤语粤拼）**、**日语（含罗马音与中文译文）**、**英语（含中文译文）** `.lrc` 歌词批量导入，内置**霞鹜新晰黑**字体与离线分页、矢量拼版引擎，无需安装 Python、Word、字体或 Adobe Acrobat，一键生成可直接双面打印装订或送印的**纯矢量 PDF**。

---

## 核心特性

- **精准多语言 LRC 解析（修复旧版全部已知问题）**
  - **时间戳聚合配对**：按时间戳（`±20ms` 容差）将同一句的原文、注音（罗马音 / 拼音 / 粤拼）与中文译文归组，支持同行多时间戳（如 `[00:12.00][01:34.00]`）及无重复时间戳启发式兜底，彻底解决旧版固定按行数硬切导致的日英混排错位问题（如《Avid》中纯英文乐句无罗马音的场景）。
  - **字符分布语言识别 + 手动纠偏**：综合假名、汉字与拉丁字母比例识别日 / 中 / 英歌曲，避免中文歌曲偶现单句假名（如《下等马》中的“すみません”）被误判为日语歌；列表内点击语言标签即可随时手动切换。
  - **制作人员与纯音乐智能过滤**：自动跳过 ID3 标签及 `作词 / 作曲 / 编曲 / 调教 / 混音 / 母带 / PV / Vocal / Tuning / Mix` 等制作人员行（支持自定义增删过滤关键字）；自动识别纯音乐并汇总至「跳过报告」，可随时一键恢复纳入排版。
  - **编码自适应**：自动兼容 `UTF-8`、`UTF-8 BOM` 与 `GBK` 编码的 `.lrc` 文件。

- **开箱即用的紧凑纸墨排版**
  - **内置霞鹜新晰黑**：应用与导出模板均内嵌 `LXGWNeoXiHei.ttf`，无需在系统安装字体即可获得清晰紧凑的中日英混排效果。
  - **自动双栏目录与不占行微距页码**：基于内置离线 `Paged.js` 自动计算真实页码并生成带引导点线的目录；正文页码以 `6pt` 微距置于底边距外角（奇数页右下、偶数页左下，目录页自动隐藏），不额外挤占正文歌词行数。
  - **防截断与高度可定制版式**：每组「原词 + 注音 + 译文」自动保持同栏不断裂（`break-inside: avoid`）；支持自由调整页面尺寸（A5 / A4 竖版）、单栏 / 双栏、栏间距、四周边距、奇偶页镜像装订线（Gutter）、各元素字号、行高、纸墨配色预设，以及「每首歌强制新页 / 紧凑连排」「罗马音与日文同行 / 独立成行」。
  - **实时双预览**：应用内按真实纸张比例实时渲染单页预览；桌面端还可一键调用系统浏览器查看完整 HTML 分页与目录跳转。

- **专业书籍装订拼版与厂印直出**
  - **全离线无损矢量拼版**：内置 `pdf-lib`（通过 PDF Form XObject 嵌入源页），文字与裁切标记全程保持纯矢量，绝不栅格化为位图。
  - **四种书本装订模式**：支持**骑马钉**（含超页提醒与按纸张克重计算的**爬移补偿 Creep**）、**分帖锁线**、**中裁叠放**、**单面折页（筒子页）**，并适配打印机的**短边翻转**与**长边翻转**（自动完成背面 `180°` 旋转与左右槽位互换）。
  - **厂印 / 图文店单页直出**：关闭拼版即可按 `1..N` 逻辑顺序直接导出 A5 或 A4 单页 PDF，支持附加 **`3mm` 出血位与四角裁切角线**。
  - **交互式矢量装订图例**：实时绘制装订结构示意图、第 1 张物理纸正反面落位与翻面方向，并动态计算所需纸张张数与补白页数。

---

## 下载与运行

前往 [Releases](https://github.com/qazedc-abcd/lyrics-book/releases) 页面下载对应平台的发布包：

**推荐使用桌面端（Windows、Linux）以获得最佳的操作体验。**

| 平台 | 发布文件 | 运行与环境说明 |
| --- | --- | --- |
| **Windows (x64)** | `LyricsBook-Windows-x64-v<版本>.zip` | 免安装便携版，解压后运行 `lyrics_book.exe`。导出 PDF 会自动调用本机 Edge / Chrome / Chromium / Brave 无头模式（Windows 10/11 自带 Microsoft Edge 开箱即用，也可在「装订与导出」页手动指定浏览器路径）。 |
| **Linux (x64)** | `LyricsBook-Linux-x64-v<版本>.tar.gz` | 解压后运行 `bundle/lyrics_book`（包内附带 `bundle/lyrics-book.desktop` 与 `bundle/data/lyrics_book.png`，可按文件内注释配置系统桌面入口）。导出 PDF 需系统已安装 Chrome / Chromium / Edge / Brave 之一。 |
| **Android (7.0+)** | `LyricsBook-Android-v<版本>.apk` | 支持 Android 7.0（API 24）及以上设备。通过系统原生 `WebView` 渲染并离线拼版，导出后可直接保存或调用系统分享。 |

> [!NOTE]
> iOS 工程源码保留在仓库 `ios/` 目录中，当前版本暂缓预编译 `.ipa` 发布，待后续完善原生导出桥接后提供。

---

## 快速上手

首次启动应用会自动弹出简要使用说明，也可点击「载入示例歌词体验」直接预览完整流程。

### 1. 准备 `.lrc` 歌词文件

推荐使用 [163MusicLyrics](https://github.com/jitwxs/163MusicLyrics/releases) 批量下载歌单 `.lrc` 文件。若歌单包含日语、英语或需要拼音/粤拼注音，建议将歌词格式设为「交错」，并在输出设置中按需勾选「原文」「原始译文」「音译文」：

<details>
<summary>查看 163MusicLyrics 导出配置参考截图</summary>

![163MusicLyrics 导出配置参考](photos/method1.png)

</details>

### 2. 导入歌曲与列表微调

- **批量导入**：桌面端可直接把 `.lrc` 文件或文件夹拖入窗口，或点击「导入 .lrc」「导入文件夹」；移动端点击「导入 .lrc」批量选择文件。
- **排序与语言纠偏**：拖动曲目左侧手柄可自由调序，或使用「按文件名排序 / 按语言排序」；点击曲目右侧的 `日` / `中` / `英` 标签即可手动覆盖自动识别结果。
- **元数据过滤与纯音乐开关**：点击「元数据过滤词」可增删需要过滤的制作人员行前缀；被自动跳过的纯音乐可在列表右侧开关或「跳过报告」中随时恢复纳入。

### 3. 调整版式、装订并导出 PDF

在「排版样式」页调整分栏、边距、字号与配色后，前往「装订与导出」页选择输出模式：

- **自己打印装订（开启「书本装订拼版」，默认将 A5 逻辑页 2-up 拼至 A4 横向纸张）**：

  | 装订方式 | 适用场景 | 打印与装订方式 |
  | --- | --- | --- |
  | **骑马钉**（默认） | 薄本（建议 ≤ 48 页） | A4 双面打印后整叠对折，沿中缝折痕刻度装订；若成品需统一裁切书口，可按纸张克重开启「爬移补偿」 |
  | **分帖锁线** | 厚歌词本（> 48 页） | 按每帖页数（`8 / 12 / 16 / 20 / 24 / 32` 页，默认 `16` 页即 4 张 A4）分别对折成帖，再摞齐穿线或刷胶 |
  | **中裁叠放** | 无线胶装 / 活页打孔 / 线圈本 | A4 双面打印后沿中缝裁切虚线一刀切为左右两叠 A5，将左叠直接叠放在右叠上方即全书页码连续 |
  | **单面折页** | 无双面打印机 / 中式线装 | 仅单面打印，每张 A4 对折使空白面朝内（筒子页），支持切换现代左折口或中式线装右折口 |

  > 双面打印时请让应用内的「翻面方式」（默认**短边翻转**，可选**长边翻转**）与打印机驱动中的双面翻转设置保持一致。

- **交给图文店或印厂（关闭「书本装订拼版」）**：
  切换为**直出单页模式**，按 `1..N` 逻辑顺序直接输出 A5 或 A4 单页 PDF；若印厂要求出血裁切，可开启「3mm 出血与裁切角线」，并在「排版样式」中按需开启「镜像装订边距」。

---

## 从源码构建

### 环境要求

- Flutter `3.41.x`（Dart SDK `^3.11.3`）
- 对应目标平台的编译工具链（Windows 需 Visual Studio C++ 桌面开发组件；Linux 需 `clang`、`cmake`、`ninja-build`、`pkg-config`、`libgtk-3-dev`、`liblzma-dev`；Android 需 JDK 17 与 Android SDK）

### 常用命令

```bash
# 安装依赖
flutter pub get

# 静态检查与单元测试
flutter analyze
flutter test

# 构建各平台 Release 产物
flutter build windows --release
flutter build linux --release
flutter build apk --release
```

> 仓库根目录下的 `lyrics_book_maker.py` 与 `requirements.txt` 为 v0.1 旧版 `Python-docx` 脚本归档保留，跨平台新版代码位于 `lib/` 与各平台工程目录。

---

## 致谢

- [霞鹜新晰黑 (LXGW Neo XiHei)](https://github.com/lxgw/LxgwNeoXiHei)：衍生于「IPAexゴシック」的开源中日英多语言黑体字型，针对中国大陆规范字形做了细致调整，小字号紧凑排版清晰舒适。
- [163MusicLyrics](https://github.com/jitwxs/163MusicLyrics)：便捷的歌单 `.lrc` 歌词批量下载工具。
- [Paged.js](https://pagedjs.org/)、[pdf-lib](https://pdf-lib.js.org/) 与 [pako](https://github.com/nodeca/pako)：提供离线分页目录页码计算与无损矢量 PDF 拼版能力。

Copyright © 2025–2026 qazedc-abcd <96916669+qazedc-abcd@users.noreply.github.com>

## 许可证

本项目以 **GNU General Public License v3.0（SPDX：`GPL-3.0-only`）** 发布。你可以自由使用、修改与再分发本软件，但分发（包括修改版与二进制产物）时必须：

- 一并提供完整对应的源代码（含构建脚本与打包所需资源）；
- 保留原有版权声明与许可声明，并随附本协议的完整全文；
- 以同一 GPL-3.0 协议授权衍生作品，不得附加额外限制。

完整协议全文见仓库根目录的 [COPYING](COPYING)，官方文本：<https://www.gnu.org/licenses/gpl-3.0.txt>。

> [!NOTE]
>
> - 内置的霞鹜新晰黑字体（`assets/fonts/LXGWNeoXiHei.ttf`）系基于日本 IPA 发布的 `IPAexGothic` 衍生的开源字体，版权归各自原作者所有，按上游仓库 <https://github.com/lxgw/LxgwNeoXiHei> 声明的 **[IPA Font License Agreement v1.0](https://moji.or.jp/ipafont/license/)**（本地协议全文见 [IPA_Font_License_Agreement_v1.0.txt](assets/fonts/IPA_Font_License_Agreement_v1.0.txt)，官方字体获取页：<https://moji.or.jp/ipafont/ipafontdownload/>）分发，不适用本项目的 GPL-3.0 条款。
> - 为完整落实 IPA Font License v1.0 第 3 条关于派生字体替换机制的合规要求，应用已随包内置官方原版 `IPAexGothic` 字体（`assets/fonts/ipaexg.ttf`），在应用内 **「关于软件 → 字体授权与切换」** 中支持一键恢复为原始 `IPAexGothic` 字体或切回霞鹜新晰黑（界面回退字体、实时预览与 PDF 导出同步生效）；再分发时请一并保留上述字体与许可文件。
> - `assets/js/` 目录内置的第三方离线组件 `paged.polyfill.js`（MIT）、`pdf-lib.min.js`（MIT）与 `pako.min.js`（MIT / Zlib）均按各自上游许可协议分发，对应版权与协议全文保存在 `assets/licenses/` 目录中，也可在应用内「关于软件 → 开源软件许可」离线查阅。
