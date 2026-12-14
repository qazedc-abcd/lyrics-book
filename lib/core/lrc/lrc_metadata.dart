// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

/// LRC 方括号标签（ID3 风格的 `[ti:标题]`、`[ar:艺术家]` 等）。
class LrcBracketTag {
  const LrcBracketTag({required this.key, required this.value});

  /// 小写标签键，例如 `ti` / `ar` / `offset`。
  final String key;

  final String value;

  @override
  String toString() => '[$key:$value]';
}

/// 识别整行只有一个方括号标签的情形（`[ti:xxx]`），与时间戳标签互不干扰。
class LrcBracketTagParser {
  const LrcBracketTagParser._();

  /// 键必须以字母开头，因此 `[00:12.00]` 不会被误判为标签。
  /// `[` 之后、冒号两侧都容忍脏数据里的空格（如 `[ offset : -500 ]`）。
  static final RegExp pattern = RegExp(
    r'^\s*\[\s*([A-Za-z][A-Za-z0-9_#-]*)\s*:\s*([^\]]*)\]\s*$',
  );

  static LrcBracketTag? tryParse(String line) {
    final match = pattern.firstMatch(line);
    if (match == null) return null;
    return LrcBracketTag(
      key: match.group(1)!.toLowerCase(),
      value: match.group(2)!.trim(),
    );
  }
}

/// 收集到的标准标签。
class LrcTagSet {
  const LrcTagSet({
    this.title,
    this.artist,
    this.album,
    this.by,
    this.offset,
    this.other = const <String, String>{},
  });

  final String? title;
  final String? artist;
  final String? album;
  final String? by;

  /// `[offset:±ms]` 标签。
  final Duration? offset;

  final Map<String, String> other;

  bool get isEmpty =>
      title == null &&
      artist == null &&
      album == null &&
      by == null &&
      offset == null &&
      other.isEmpty;

  LrcTagSet merge(LrcBracketTag tag) {
    var nextTitle = title;
    var nextArtist = artist;
    var nextAlbum = album;
    var nextBy = by;
    Duration? nextOffset = offset;
    final nextOther = Map<String, String>.of(other);

    switch (tag.key) {
      case 'ti':
        if (tag.value.isNotEmpty) nextTitle = tag.value;
        break;
      case 'ar':
        if (tag.value.isNotEmpty) nextArtist = tag.value;
        break;
      case 'al':
        if (tag.value.isNotEmpty) nextAlbum = tag.value;
        break;
      case 'by':
        if (tag.value.isNotEmpty) nextBy = tag.value;
        break;
      case 'offset':
        nextOffset = _parseOffset(tag.value) ?? nextOffset;
        break;
      default:
        nextOther[tag.key] = tag.value;
    }

    return LrcTagSet(
      title: nextTitle,
      artist: nextArtist,
      album: nextAlbum,
      by: nextBy,
      offset: nextOffset,
      other: nextOther,
    );
  }

  static Duration? _parseOffset(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null) return null;
    return Duration(milliseconds: parsed);
  }
}

/// 制作人员 / 元数据行过滤器。
///
/// 默认关键字来自 SPEC 3.2，可直接命中 V 家曲的「调教：xxx」行
/// （旧版脚本只删除作词 / 作曲 / 编曲，导致《下等马》把「调教」渲染进正文）。
class LyricMetadataFilter {
  LyricMetadataFilter({
    Iterable<String> extraPrefixes = const <String>[],
    Iterable<String> removedPrefixes = const <String>[],
  }) : prefixes = _resolvePrefixes(extraPrefixes, removedPrefixes),
       _creditPattern = _buildPattern(
         _resolvePrefixes(extraPrefixes, removedPrefixes),
       );

  /// 参与匹配的关键字（已按长度降序排列，避免「作曲」被「曲」抢先截断）。
  final List<String> prefixes;

  final RegExp _creditPattern;

  /// 默认关键字（顺序与 SPEC 3.2 一致）。
  static const List<String> defaultPrefixes = <String>[
    '作词',
    '填词',
    '词',
    '作曲',
    '曲',
    '编曲',
    '制作人',
    '调教',
    '调校',
    '调音',
    '混音',
    '母带',
    '曲绘',
    '绘师',
    '美工',
    'PV',
    '视频',
    '策划',
    '统筹',
    '监制',
    '和声',
    '吉他',
    '贝斯',
    '鼓',
    '弦乐',
    '录音',
    '发行',
    '出品',
    'OP',
    'SP',
    'Vocal',
    'Lyrics',
    'Composed',
    'Arranged',
    'Mix',
    'Mixing',
    'Mastering',
    'Tuning',
    'Illust',
    'by',
  ];

  static List<String> _resolvePrefixes(
    Iterable<String> extra,
    Iterable<String> removed,
  ) {
    final removedSet = removed.map((item) => item.toLowerCase()).toSet();
    final result = <String>{
      ...defaultPrefixes.where((item) => !removedSet.contains(item.toLowerCase())),
      ...extra,
    }.where((item) => item.trim().isNotEmpty).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    return result;
  }

  static RegExp _buildPattern(List<String> prefixes) {
    final alternatives = prefixes.map(RegExp.escape).join('|');
    return RegExp(
      '^\\s*(?:$alternatives)\\s*[:：]',
      caseSensitive: false,
    );
  }

  /// 该行是否为制作人员 / 元数据行。
  ///
  /// 判定前请先剥离时间戳，例如 `[00:00.00]调教：某某` 也应当被过滤。
  bool isCreditLine(String text) => _creditPattern.hasMatch(text);

  /// 该行命中的关键字（未命中返回 null），便于导入报告提示。
  String? matchedPrefix(String text) {
    final match = _creditPattern.firstMatch(text);
    if (match == null) return null;
    final matched = match.group(0) ?? '';
    for (final prefix in prefixes) {
      if (matched.trim().toLowerCase().startsWith(prefix.toLowerCase())) {
        return prefix;
      }
    }
    return matched.trim();
  }
}

/// 纯音乐识别。
class InstrumentalDetector {
  const InstrumentalDetector._();

  /// 163MusicLyrics 对纯音乐曲目导出的固定占位歌词。
  static const List<String> markers = <String>[
    '纯音乐，请欣赏',
    '纯音乐，请您欣赏',
    '纯音乐,请欣赏',
    '纯音乐,请您欣赏',
    '此歌曲为没有填词的纯音乐',
  ];

  static final List<RegExp> _patterns = <RegExp>[
    RegExp(r'纯音乐\s*[，,、]?\s*请\s*您?\s*欣赏'),
    RegExp(r'此歌曲为没有填词的纯音乐'),
    RegExp(r'本歌曲为纯音乐'),
  ];

  /// 文本（整首文件内容或单行）是否命中纯音乐占位。
  static bool isInstrumental(String text) {
    if (text.trim().isEmpty) return false;
    for (final marker in markers) {
      if (text.contains(marker)) return true;
    }
    for (final pattern in _patterns) {
      if (pattern.hasMatch(text)) return true;
    }
    return false;
  }
}
