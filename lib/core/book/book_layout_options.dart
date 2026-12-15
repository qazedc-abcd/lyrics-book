// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import '../app_info.dart';

/// 歌词本 HTML 版式参数（与 SPEC 第 4 节默认值一致）。
///
/// 所有数值都直接写入 HTML 的 CSS，不依赖任何远程资源。
class BookLayoutOptions {
  const BookLayoutOptions({
    this.pageWidthMm = 148,
    this.pageHeightMm = 210,
    this.columns = 2,
    this.columnGapMm = 3,
    this.marginTopMm = 6,
    this.marginBottomMm = 6,
    this.marginLeftMm = 8,
    this.marginRightMm = 8,
    this.mirrorGutter = false,
    this.gutterMm = 2,
    this.breakEachSong = true,
    this.microPageNumbers = true,
    this.fontFamily = defaultFontFamily,
    this.fontAssetPath = defaultFontAssetPath,
    this.baseFontPt = 8,
    this.songTitleFontPt = 9,
    this.tocTitleFontPt = 10,
    this.tocEntryFontPt = 8,
    this.romanizationFontPt = 6.5,
    this.pinyinFontPt = 7,
    this.translationFontPt = 7.5,
    this.pronunciationInline = true,
    this.documentTitle = '歌词本',
    this.textColorHex = defaultTextColor,
    this.mutedColorHex = defaultMutedColor,
    this.translationColorHex = defaultTranslationColor,
    this.lineHeight = 1.35,
  });

  /// 逻辑页尺寸（默认 A5 竖版）。
  final double pageWidthMm;
  final double pageHeightMm;

  /// 正文栏数（1 或 2）。
  final int columns;

  final double columnGapMm;

  final double marginTopMm;
  final double marginBottomMm;
  final double marginLeftMm;
  final double marginRightMm;

  /// 镜像装订边距：奇偶页内侧额外留 [gutterMm]。
  final bool mirrorGutter;
  final double gutterMm;

  /// 每首歌强制新页开始；关闭后为紧凑连排。
  final bool breakEachSong;

  /// 底边距外角的微距页码。
  final bool microPageNumbers;

  final String fontFamily;
  final String fontAssetPath;

  final double baseFontPt;
  final double songTitleFontPt;
  final double tocTitleFontPt;
  final double tocEntryFontPt;

  /// 日文罗马音字号（中灰）。
  final double romanizationFontPt;

  /// 普通话拼音 / 粤拼字号（中灰，独立行）。
  final double pinyinFontPt;

  /// 译文（中文翻译）字号（靛蓝，独立行）。
  final double translationFontPt;

  /// 日文罗马音是否与日文原词同行显示。
  final bool pronunciationInline;

  final String documentTitle;

  /// 原词颜色（#RRGGBB）。
  final String textColorHex;

  /// 注音 / 罗马音颜色（#RRGGBB）。
  final String mutedColorHex;

  /// 译文颜色（#RRGGBB）。
  final String translationColorHex;

  /// 行高倍数。
  final double lineHeight;

  static const String defaultFontFamily = AppInfo.defaultFontFamily;
  static const String defaultFontAssetPath = AppInfo.defaultFontAsset;
  static const String ipaFontFamily = AppInfo.originalIpaFontFamily;
  static const String ipaFontAssetPath = AppInfo.originalIpaFontAsset;

  static const String defaultTextColor = '#1A1A1A';
  static const String defaultMutedColor = '#646464';
  static const String defaultTranslationColor = '#323296';
  static const String leaderColor = '#999999';

  /// 界面里可选的纸墨色预设。
  static const List<String> inkColorPresets = <String>[
    '#1A1A1A',
    '#2B2A27',
    '#3B2F2A',
    '#1F2A44',
  ];
  static const List<String> mutedColorPresets = <String>[
    '#646464',
    '#7A7267',
    '#5F6B73',
    '#6E6A82',
  ];
  static const List<String> translationColorPresets = <String>[
    '#323296',
    '#2C4A6E',
    '#2F5D5A',
    '#5A4A6B',
  ];

  /// 运行时修改参数后的副本。
  BookLayoutOptions copyWith({
    double? pageWidthMm,
    double? pageHeightMm,
    int? columns,
    double? columnGapMm,
    double? marginTopMm,
    double? marginBottomMm,
    double? marginLeftMm,
    double? marginRightMm,
    bool? mirrorGutter,
    double? gutterMm,
    bool? breakEachSong,
    bool? microPageNumbers,
    String? fontFamily,
    String? fontAssetPath,
    double? baseFontPt,
    double? songTitleFontPt,
    double? tocTitleFontPt,
    double? tocEntryFontPt,
    double? romanizationFontPt,
    double? pinyinFontPt,
    double? translationFontPt,
    bool? pronunciationInline,
    String? documentTitle,
    String? textColorHex,
    String? mutedColorHex,
    String? translationColorHex,
    double? lineHeight,
  }) => BookLayoutOptions(
    pageWidthMm: pageWidthMm ?? this.pageWidthMm,
    pageHeightMm: pageHeightMm ?? this.pageHeightMm,
    columns: columns ?? this.columns,
    columnGapMm: columnGapMm ?? this.columnGapMm,
    marginTopMm: marginTopMm ?? this.marginTopMm,
    marginBottomMm: marginBottomMm ?? this.marginBottomMm,
    marginLeftMm: marginLeftMm ?? this.marginLeftMm,
    marginRightMm: marginRightMm ?? this.marginRightMm,
    mirrorGutter: mirrorGutter ?? this.mirrorGutter,
    gutterMm: gutterMm ?? this.gutterMm,
    breakEachSong: breakEachSong ?? this.breakEachSong,
    microPageNumbers: microPageNumbers ?? this.microPageNumbers,
    fontFamily: fontFamily ?? this.fontFamily,
    fontAssetPath: fontAssetPath ?? this.fontAssetPath,
    baseFontPt: baseFontPt ?? this.baseFontPt,
    songTitleFontPt: songTitleFontPt ?? this.songTitleFontPt,
    tocTitleFontPt: tocTitleFontPt ?? this.tocTitleFontPt,
    tocEntryFontPt: tocEntryFontPt ?? this.tocEntryFontPt,
    romanizationFontPt: romanizationFontPt ?? this.romanizationFontPt,
    pinyinFontPt: pinyinFontPt ?? this.pinyinFontPt,
    translationFontPt: translationFontPt ?? this.translationFontPt,
    pronunciationInline: pronunciationInline ?? this.pronunciationInline,
    documentTitle: documentTitle ?? this.documentTitle,
    textColorHex: textColorHex ?? this.textColorHex,
    mutedColorHex: mutedColorHex ?? this.mutedColorHex,
    translationColorHex: translationColorHex ?? this.translationColorHex,
    lineHeight: lineHeight ?? this.lineHeight,
  );

  /// 按是否启用原始授权字体 IPAexGothic 切换字体族与字体资源路径。
  BookLayoutOptions withOriginalIpaFont(bool useOriginal) => copyWith(
    fontFamily: useOriginal ? ipaFontFamily : defaultFontFamily,
    fontAssetPath: useOriginal ? ipaFontAssetPath : defaultFontAssetPath,
  );

  /// 解析 `#RRGGBB` 为 ARGB 值（解析失败时返回 fallback）。
  static int parseColorHex(String hex, int fallback) {
    final cleaned = hex.replaceAll('#', '').trim();
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return fallback;
    if (cleaned.length == 6) return 0xFF000000 | value;
    if (cleaned.length == 8) return value;
    return fallback;
  }

  /// 去尾斜杠的地址前缀（可为空字符串，表示相对当前页面根路径）。
  static String normalizeBaseUrl(String value) {
    var v = value.trim();
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    return v;
  }

  String get pageSizeCss => '${_num(pageWidthMm)}mm ${_num(pageHeightMm)}mm';

  /// 生成整页样式。
  String buildCss({required String assetBaseUrl}) {
    final base = normalizeBaseUrl(assetBaseUrl);
    final family = fontFamily;
    final columnCount = columns < 1 ? 1 : columns;

    final pageNumberBox = microPageNumbers
        ? '''
    @bottom-right {
      content: counter(page);
      font-family: "$family";
      font-size: 6pt;
      line-height: 1;
      color: #6B6B6B;
      vertical-align: bottom;
      /* 1.95mm + 行盒下降部 ≈ 2.2mm，实测文字底边距纸张底边 2.2mm */
      padding-bottom: 1.95mm;
    }
    @bottom-left {
      content: counter(page);
      font-family: "$family";
      font-size: 6pt;
      line-height: 1;
      color: #6B6B6B;
      vertical-align: bottom;
      /* 1.95mm + 行盒下降部 ≈ 2.2mm，实测文字底边距纸张底边 2.2mm */
      padding-bottom: 1.95mm;
    }'''
        : '''
    @bottom-right { content: none; }
    @bottom-left { content: none; }''';

    final pageNumberSideRules = microPageNumbers
        ? '''
@page :left { @bottom-right { content: none; } }
@page :right { @bottom-left { content: none; } }
@page front-matter { @bottom-right { content: none; } @bottom-left { content: none; } }
'''
        : '''
@page front-matter { @bottom-right { content: none; } @bottom-left { content: none; } }
''';

    final mirrorRules = mirrorGutter
        ? '''
/* 镜像装订边距：左页书脊在右、右页书脊在左 */
@page :left {
  margin-left: ${_num(marginLeftMm)}mm;
  margin-right: ${_num(marginRightMm + gutterMm)}mm;
}
@page :right {
  margin-left: ${_num(marginLeftMm + gutterMm)}mm;
  margin-right: ${_num(marginRightMm)}mm;
}
'''
        : '';

    final songBreakRule = breakEachSong
        ? '''
.song { break-before: page; }
'''
        : '''
.song { break-before: auto; }
.song + .song {
  margin-top: 4mm;
  padding-top: 2mm;
  border-top: 0.5pt solid #C9C6BF;
}
''';

    return '''
@font-face {
  font-family: "$family";
  src: url("$base/$fontAssetPath") format("truetype");
  font-display: block;
}

@page {
  size: $pageSizeCss;
  margin: ${_num(marginTopMm)}mm ${_num(marginRightMm)}mm ${_num(marginBottomMm)}mm ${_num(marginLeftMm)}mm;
$pageNumberBox
}
$pageNumberSideRules$mirrorRules
html, body { margin: 0; padding: 0; }
body {
  font-family: "$family", sans-serif;
  font-size: ${_num(baseFontPt)}pt;
  line-height: ${_num(lineHeight)};
  color: $textColorHex;
  -webkit-print-color-adjust: exact;
  print-color-adjust: exact;
}
p { margin: 0; }

/* 目录页：不显示页码 */
.toc-page {
  page: front-matter;
  break-after: page;
}
.toc-title {
  font-size: ${_num(tocTitleFontPt)}pt;
  font-weight: 700;
  text-align: center;
  margin: 0 0 2mm 0;
}
.toc-columns {
  columns: 2;
  column-gap: ${_num(columnGapMm)}mm;
}
.toc-entry {
  display: flex;
  align-items: baseline;
  font-size: ${_num(tocEntryFontPt)}pt;
  line-height: 1.6;
  color: $textColorHex;
  text-decoration: none;
  break-inside: avoid;
}
.toc-label { flex: 0 1 auto; }
.toc-leader {
  flex: 1 1 auto;
  min-width: 1.5mm;
  margin: 0 1mm;
  border-bottom: 0.6pt dotted $leaderColor;
  transform: translateY(-0.7mm);
}
/* 真实页码：Paged.js 解析 target-counter，指向歌曲标题所在页 */
.toc-entry::after {
  content: target-counter(attr(href), page);
  flex: 0 0 auto;
}
$songBreakRule
.song-title {
  font-size: ${_num(songTitleFontPt)}pt;
  font-weight: 700;
  text-align: center;
  margin: 0 0 2mm 0;
  break-after: avoid;
}
.lyrics-columns {
  columns: $columnCount;
  column-gap: ${_num(columnGapMm)}mm;
  /* 默认 balance：短歌两栏均衡排布，长歌由 Paged.js 按页拆分后继续均衡 */
  column-fill: balance;
}
.lyric-group {
  break-inside: avoid;
  margin: 0 0 3pt 0;
}
.line { margin: 0; }
.line.primary { font-size: ${_num(baseFontPt)}pt; color: $textColorHex; }
.line.pronunciation { font-size: ${_num(romanizationFontPt)}pt; color: $mutedColorHex; }
.line.pronunciation.pinyin { font-size: ${_num(pinyinFontPt)}pt; color: $mutedColorHex; }
.line.translation { font-size: ${_num(translationFontPt)}pt; color: $translationColorHex; }
.pron.inline {
  font-size: ${_num(romanizationFontPt)}pt;
  color: $mutedColorHex;
  margin-left: 1.5mm;
}
''';
  }

  /// 运行脚本里用于 `document.fonts.load()` 的字体描述。
  String get fontLoadSpec =>
      '$baseFontPt${fontFamily.isEmpty ? "" : " \"$fontFamily\""}';

  static String _num(double value) {
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    var text = value.toStringAsFixed(3);
    while (text.endsWith('0')) {
      text = text.substring(0, text.length - 1);
    }
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
    return text;
  }
}
