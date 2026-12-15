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

  /// 行内任意位置的方括号标签（如时间戳后的 `[by:某某]`）。
  ///
  /// 键必须以字母开头，因此 `[00:12.00]` 这类时间戳不会被误删。
  static final RegExp inlinePattern = RegExp(
    r'\[\s*([A-Za-z][A-Za-z0-9_#-]*)\s*:\s*([^\]]*)\]',
  );

  /// 提取行内嵌的所有方括号标签（按出现顺序）。
  static List<LrcBracketTag> extractInline(String line) {
    final tags = <LrcBracketTag>[];
    for (final match in inlinePattern.allMatches(line)) {
      tags.add(
        LrcBracketTag(
          key: match.group(1)!.toLowerCase(),
          value: match.group(2)!.trim(),
        ),
      );
    }
    return tags;
  }

  /// 去掉行内嵌的所有方括号标签，时间戳与正文保留。
  static String stripInline(String line) => line.replaceAll(inlinePattern, '');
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
/// 默认关键字来自 SPEC 3.2，并扩充了常见演职员 / 乐器 / 美术角色。
/// 判定不局限于「关键词打头且紧跟冒号」：
/// * 冒号前是角色标签，任意 `/`、`、`、`&` 等分隔的角色段命中即过滤，
///   如 `作曲/编曲/制作人：人形兎`、`混音师 Mixing Engineer：宫奇Gon`；
/// * 无冒号的职员表行（`编曲/混音 胧`、`演唱 洛天依`、`调教 周小蚕`、`和声 胧`）
///   在角色段全部命中且以空白分隔值时同样过滤；
/// * 词 / 曲 / 鼓等单字关键字后直接跟汉字时视为普通词语，不误伤；
/// * `By the way, I still love you` 一类英文句子与「汪：」「合：」这类歌手提示保留。
class LyricMetadataFilter {
  LyricMetadataFilter({
    Iterable<String> extraPrefixes = const <String>[],
    Iterable<String> removedPrefixes = const <String>[],
  }) : prefixes = _resolvePrefixes(extraPrefixes, removedPrefixes);

  /// 参与匹配的关键字（已按长度降序排列，避免「作曲」被「曲」抢先截断）。
  final List<String> prefixes;

  /// 默认关键字：先列 SPEC 3.2 原有清单，再追加演职员 / 乐器 / 美术 / 英文补充。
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
    // ---- 补充：常见演职员 / 乐器 / 美术角色 ----
    '词曲',
    '歌手',
    '演唱',
    '伴唱',
    '和音',
    '人声',
    '女声',
    '男声',
    '主唱',
    '合唱',
    '原唱',
    '翻唱',
    '演奏',
    '乐器',
    '乐队',
    '制谱',
    '音源',
    '制作',
    '企划',
    '宣传',
    '营销',
    '推广',
    '编辑',
    '总监',
    '后期',
    '画师',
    '插画',
    '封面',
    '题字',
    '贝司',
    '架子鼓',
    '笛子',
    '长笛',
    '小提琴',
    '中提琴',
    '大提琴',
    '曼陀林',
    '钢琴',
    '键盘',
    '合成器',
    '古筝',
    '琵琶',
    '二胡',
    '打击乐',
    // ---- 补充：英文角色（大小写不敏感） ----
    'Producer',
    'Produced',
    'Production',
    'Composer',
    'Lyricist',
    'Arranger',
    'Arranged',
    'Vocals',
    'Recorded',
    'Engineered',
    'Mixed',
    'Mastered',
    'Written',
    'Performed',
    'Guitar',
    'Bass',
    'Drums',
    'Strings',
    'Recording',
    'Engineer',
    'Studio',
    'Artwork',
    'Design',
    'Illustration',
  ];

  static List<String> _resolvePrefixes(
    Iterable<String> extra,
    Iterable<String> removed,
  ) {
    final removedSet = removed.map((item) => item.toLowerCase()).toSet();
    final result =
        <String>{
            ...defaultPrefixes.where(
              (item) => !removedSet.contains(item.toLowerCase()),
            ),
            ...extra,
          }.where((item) => item.trim().isNotEmpty).toList()
          ..sort((a, b) => b.length.compareTo(a.length));
    return result;
  }

  static final RegExp _segmentSeparator = RegExp(r'[/、,，&|;；]');
  static final RegExp _whitespace = RegExp(r'\s');
  static final RegExp _cjk = RegExp(r'[\u3400-\u9FFF\uF900-\uFAFF]');
  static final RegExp _cjkOrKana = RegExp(
    r'[\u3040-\u30FF\u3400-\u9FFF\uF900-\uFAFF]',
  );
  static final RegExp _sentenceStop = RegExp(r'[。！？!?；;]');
  static final RegExp _englishByline = RegExp(
    r'\b(?:recorded|engineered|mixed|mastered|produced|arranged|performed|conducted)\s+by\b',
    caseSensitive: false,
  );
  static final List<RegExp> _boilerplatePatterns = <RegExp>[
    RegExp(r'未经.{0,16}(许可|授权).{0,24}(不得|禁止)'),
    RegExp(r'不得.{0,12}(翻唱|翻录|转载|复制)'),
    RegExp(r'版权所有'),
    RegExp(r'all\s+rights\s+reserved', caseSensitive: false),
  ];

  /// 无冒号角色段允许的常见后缀（录音师 / 录音棚 / 混音室 / 弦乐团 / 弦乐演奏…）。
  static const Set<String> _roleSuffixes = <String>{
    '',
    '师',
    '棚',
    '室',
    '组',
    '团',
    '演奏',
    '指挥',
    '编写',
    '编辑',
    '制作',
    '演唱',
  };
  static const int _maxColonLabelLength = 60;

  /// 该段是否以某个关键字开头；返回命中的关键字（最长优先）。
  ///
  /// 两处防误伤：
  /// * `by` 单独成段才匹配（`By: 某人`），`By the way…` 不命中；
  /// * 单字中文关键字（词 / 曲 / 鼓）后紧跟中文 / 假名时视为普通词语的一部分
  ///   （`曲终人散：…`、`鼓声响起的时候：…` 不命中）。
  String? _keywordAtSegmentStart(String segment) {
    final trimmed = segment.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    for (final prefix in prefixes) {
      final lowerPrefix = prefix.toLowerCase();
      if (!lower.startsWith(lowerPrefix)) continue;
      if (lowerPrefix == 'by' && lower != 'by') continue;
      if (prefix.length == 1 && _cjk.hasMatch(prefix) && trimmed.length > 1) {
        final next = trimmed.substring(1, 2);
        if (_cjkOrKana.hasMatch(next)) continue;
      }
      return prefix;
    }
    return null;
  }

  static int _firstColonIndex(String line) {
    final half = line.indexOf(':');
    final full = line.indexOf('：');
    if (half < 0) return full;
    if (full < 0) return half;
    return half < full ? half : full;
  }

  /// 冒号规则：
  /// 1. 冒号前的标签按 `/`、`、`、`&` 等拆段，任一段以关键字开头即命中
  ///    （`作曲/编曲/制作人：`、`混音师 Mixing Engineer：`）；
  /// 2. 中文关键字出现在标签任意位置也命中，覆盖带修饰词的角色
  ///    （`女声和声：`、`首席小提琴：`、`其他录音：`、`作编曲：`、`音频编辑：`）；
  ///    英文关键字只做段首匹配，避免 `op` / `sp` 等短词误伤英文歌词。
  String? _matchBeforeColon(String label) {
    final trimmed = label.trim();
    if (trimmed.isEmpty || trimmed.length > _maxColonLabelLength) return null;
    for (final segment in trimmed.split(_segmentSeparator)) {
      final hit = _keywordAtSegmentStart(segment);
      if (hit != null) return hit;
    }
    final lower = trimmed.toLowerCase();
    for (final prefix in prefixes) {
      if (prefix.length < 2 || !_cjk.hasMatch(prefix)) continue;
      if (lower.contains(prefix.toLowerCase())) return prefix;
    }
    return null;
  }

  /// 无冒号职员表规则：`编曲/混音 胧`、`演唱 洛天依`、`调教 周小蚕`、`和声 胧`。
  ///
  /// 首段空白之前是角色段（每段都必须是至少两个字的 CJK 关键字），
  /// 空白之后是名字；带句末标点或拉丁角色（如 `By`）的行不按此规则处理。
  String? _matchWithoutColon(String line) {
    final whitespace = _whitespace.firstMatch(line);
    if (whitespace == null || whitespace.start == 0) return null;
    final head = line.substring(0, whitespace.start);
    final rest = line.substring(whitespace.end).trim();
    if (rest.isEmpty) return null;
    if (_sentenceStop.hasMatch(line)) return null;
    String? firstHit;
    var hasCjkRole = false;
    for (final segment in head.split(_segmentSeparator)) {
      final trimmedSegment = segment.trim();
      final hit = _keywordAtSegmentStart(trimmedSegment);
      if (hit == null || hit.length < 2) return null;
      // 角色段只允许「关键字 + 少量角色后缀」，避免「琵琶声动荡… 谁在唱」
      // 这类以乐器名开头的歌词行被当成无冒号职员表。
      final remainder = trimmedSegment.substring(hit.length);
      if (!_roleSuffixes.contains(remainder)) return null;
      firstHit ??= hit;
      if (_cjk.hasMatch(hit)) hasCjkRole = true;
    }
    if (firstHit == null || !hasCjkRole) return null;
    return firstHit;
  }

  /// 命中时返回关键字，否则返回 null。
  String? _matchCredit(String text) {
    final line = text.trim();
    if (line.isEmpty) return null;
    // 真方括号标签行由解析器处理，不按歌词制作人员行判断。
    if (line.startsWith('[')) return null;
    // 版权 / 授权声明等固定样板行（不是歌词内容）。
    for (final pattern in _boilerplatePatterns) {
      if (pattern.hasMatch(line)) return '版权声明';
    }
    final colonIndex = _firstColonIndex(line);
    if (colonIndex >= 0) {
      if (colonIndex == 0) return null;
      return _matchBeforeColon(line.substring(0, colonIndex));
    }
    // 英文演职员行（无冒号）：`Engineered by …`、`… recorded by …`
    final hasByKeyword = prefixes.any((p) => p.toLowerCase() == 'by');
    if (hasByKeyword && _englishByline.hasMatch(line)) return 'by';
    return _matchWithoutColon(line);
  }

  /// 该行是否为制作人员 / 元数据行。
  ///
  /// 判定前请先剥离时间戳，例如 `[00:00.00]调教：某某` 也应当被过滤。
  bool isCreditLine(String text) => _matchCredit(text) != null;

  /// 该行命中的关键字（未命中返回 null），便于导入报告提示。
  String? matchedPrefix(String text) => _matchCredit(text);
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
