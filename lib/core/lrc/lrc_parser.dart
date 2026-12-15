// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:typed_data';

import '../models/lyric_group.dart';
import '../models/song_language.dart';
import '../models/song_lyrics.dart';
import '../text/char_stats.dart';
import 'language_detector.dart';
import 'lrc_decoder.dart';
import 'lrc_metadata.dart';
import 'lrc_timestamp.dart';

/// LRC 解析选项。
class LrcParseOptions {
  const LrcParseOptions({
    this.groupTolerance = const Duration(milliseconds: 20),
    this.applyOffsetTag = false,
    this.metadataFilter,
    this.forcedLanguage,
    this.enableHeuristicPairing = true,
    this.heuristicPairingWindow = const Duration(seconds: 2),
  });

  /// 同一时刻的判定容差，默认 20ms（SPEC 3.4）。
  final Duration groupTolerance;

  /// 是否把 `[offset:±ms]` 应用到全部时间戳（默认关闭，仅提取展示）。
  final bool applyOffsetTag;

  /// 制作人员过滤规则，默认使用 SPEC 3.2 内置关键字。
  final LyricMetadataFilter? metadataFilter;

  /// 人工纠偏：强制指定语言，跳过自动检测。
  final SongLanguage? forcedLanguage;

  /// 当整首时间戳均不重复时，是否启用相邻行特征配对兜底。
  final bool enableHeuristicPairing;

  /// 启发式配对的最大时间邻近窗口。
  ///
  /// 真实 LRC 中同一句的原文 / 注音 / 译文时间戳只差几十毫秒，
  /// 而不同乐句之间通常相隔 1 秒以上。加上这个窗口后，
  /// 「整首时间戳互不重复」的中文歌不会因为被手动指定成日文
  /// 就把每一行都当作上一行的译文吞掉。
  final Duration heuristicPairingWindow;

  LrcParseOptions copyWith({
    Duration? groupTolerance,
    bool? applyOffsetTag,
    LyricMetadataFilter? metadataFilter,
    SongLanguage? forcedLanguage,
    bool? enableHeuristicPairing,
    Duration? heuristicPairingWindow,
  }) => LrcParseOptions(
    groupTolerance: groupTolerance ?? this.groupTolerance,
    applyOffsetTag: applyOffsetTag ?? this.applyOffsetTag,
    metadataFilter: metadataFilter ?? this.metadataFilter,
    forcedLanguage: forcedLanguage ?? this.forcedLanguage,
    enableHeuristicPairing:
        enableHeuristicPairing ?? this.enableHeuristicPairing,
    heuristicPairingWindow:
        heuristicPairingWindow ?? this.heuristicPairingWindow,
  );
}

/// 新版 LRC 解析引擎。
///
/// 与旧版 Python 脚本的区别：
/// * 不再「每 3 行硬切」，改为按时间戳聚合（容差可配置）；
/// * 语言判定使用字符比例而非「出现即命中」；
/// * 制作人员 / 元数据行过滤覆盖 V 家曲的「调教」等关键字，
///   兼容多角色斜杠写法、带英文后缀的标签、无冒号职员表与时间戳后的内嵌标签；
/// * 纯音乐曲目在导入报告中单列，可取消跳过；
/// * 编码容错（UTF-8 / BOM / UTF-16 / GBK）。
class LrcParser {
  LrcParser({this.options = const LrcParseOptions()});

  LrcParseOptions options;

  static final LyricMetadataFilter _defaultMetadataFilter =
      LyricMetadataFilter();

  /// 解析已解码的文本。
  SongLyrics parse(
    String content, {
    required String fileName,
    String? sourcePath,
  }) {
    final filter = options.metadataFilter ?? _defaultMetadataFilter;
    final rawLines = content
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');

    final warnings = <String>[];
    var stats = LyricParseStats(rawLineCount: rawLines.length);

    // ---- 第一遍：收集方括号标签（[ti:] / [ar:] / [offset:] …） ----
    // 整行标签与时间戳后的内嵌标签（如 [00:12.00][by:某某]）都要收集；
    // 内嵌标签在第二遍会从正文里剔除。
    var tags = const LrcTagSet();
    var tagLineCount = 0;
    for (final rawLine in rawLines) {
      final bracket = LrcBracketTagParser.tryParse(rawLine);
      if (bracket != null) {
        tags = tags.merge(bracket);
        tagLineCount++;
        continue;
      }
      final inlineTags = LrcBracketTagParser.extractInline(rawLine);
      if (inlineTags.isEmpty) continue;
      for (final tag in inlineTags) {
        tags = tags.merge(tag);
      }
      if (LrcBracketTagParser.stripInline(rawLine).trim().isEmpty) {
        tagLineCount++;
      }
    }
    stats = stats.copyWith(tagLineCount: tagLineCount);

    // ---- 第二遍：正文行 ----
    final timedLines = <_TimedLine>[];
    final untimedLines = <_UntimedLine>[];
    var emptyLineCount = 0;
    var creditLineCount = 0;
    var order = 0;
    var instrumentalHits = 0;
    var instrumentalContentLines = 0;

    for (final rawLine in rawLines) {
      if (rawLine.trim().isEmpty) {
        emptyLineCount++;
        continue;
      }
      if (LrcBracketTagParser.tryParse(rawLine) != null) {
        continue; // 标签行已在第一遍处理
      }

      // 时间戳之后（或之前）夹杂的 [by:xxx] 等内嵌标签不属于歌词正文，
      // 先剔除再解析时间戳与过滤制作人员行。
      final cleanedLine = LrcBracketTagParser.stripInline(rawLine).trimLeft();
      final parsed = LrcTimestampParser.parseLine(cleanedLine);
      final text = parsed.text.trim();
      if (text.isEmpty) {
        continue; // 只有时间戳、没有歌词的行
      }
      instrumentalContentLines++;
      if (InstrumentalDetector.isInstrumental(text)) {
        instrumentalHits++;
      }
      if (filter.isCreditLine(text)) {
        creditLineCount++;
        continue;
      }

      if (parsed.timestamps.isEmpty) {
        untimedLines.add(_UntimedLine(text: text, order: order++));
        continue;
      }
      for (final stamp in parsed.timestamps) {
        timedLines.add(
          _TimedLine(
            time: _applyOffset(stamp, tags),
            text: text,
            order: order++,
          ),
        );
      }
    }

    final isInstrumental =
        instrumentalHits > 0 &&
        (instrumentalContentLines <= 2 ||
            instrumentalHits / instrumentalContentLines >= 0.5);

    final title = _resolveTitle(tags.title, fileName);
    final baseStats = stats.copyWith(
      emptyLineCount: emptyLineCount,
      creditLineCount: creditLineCount,
      untimedContentLineCount: untimedLines.length,
      timestampedLineCount: timedLines.length,
      contentLineCount: timedLines.length + untimedLines.length,
    );

    if (isInstrumental) {
      return SongLyrics(
        title: title,
        tagTitle: tags.title,
        artist: tags.artist,
        album: tags.album,
        sourcePath: sourcePath,
        language: SongLanguage.unknown,
        groups: const <LyricGroup>[],
        isInstrumental: true,
        stats: baseStats,
        warnings: const <String>['检测到纯音乐占位歌词，默认跳过（可在导入报告中取消）'],
      );
    }

    // ---- 时间戳排序 + 20ms 容差聚合 ----
    timedLines.sort((a, b) {
      final byTime = a.time.compareTo(b.time);
      return byTime != 0 ? byTime : a.order.compareTo(b.order);
    });

    final hasTimestamps = timedLines.isNotEmpty;
    final effectiveLines = hasTimestamps
        ? timedLines
        : <_TimedLine>[
            for (final line in untimedLines)
              _TimedLine(
                time: Duration(milliseconds: line.order * 1000),
                text: line.text,
                order: line.order,
              ),
          ];

    if (hasTimestamps && untimedLines.isNotEmpty) {
      warnings.add(
        '有 ${untimedLines.length} 行正文缺少时间戳，已跳过：'
        '${_preview(untimedLines.map((line) => line.text))}',
      );
    }

    final clusters = _cluster(effectiveLines);
    final duplicateTimestampCount = clusters
        .where((cluster) => cluster.length > 1)
        .length;
    final maxLinesInGroup = clusters.isEmpty
        ? 0
        : clusters
              .map((cluster) => cluster.length)
              .reduce((a, b) => a > b ? a : b);

    // ---- 语言检测（每组首行） ----
    final detection = LanguageDetector.detectGroups(
      clusters
          .map((cluster) => cluster.map((line) => line.text).toList())
          .toList(),
      forcedLanguage: options.forcedLanguage,
    );

    // ---- 组内角色分类 ----
    final allSingleLine = clusters.every((cluster) => cluster.length == 1);
    List<LyricGroup>? heuristicGroups;
    if (options.enableHeuristicPairing &&
        clusters.length > 1 &&
        allSingleLine) {
      // 先跑一遍相邻行配对，只有确实把多行合并成组时才采纳，
      // 避免「每行一个时间戳」的正常中文歌被无谓地标记为启发式解析。
      heuristicGroups = _pairHeuristically(effectiveLines, detection.language);
    }
    final useHeuristic =
        heuristicGroups != null && heuristicGroups.length < clusters.length;
    if (useHeuristic) {
      warnings.add('整首时间戳互不重复，已启用相邻行特征配对兜底');
    } else if (!hasTimestamps && effectiveLines.length > 1) {
      warnings.add('文件没有时间戳，已按行序 + 字符特征配对');
    }

    final groups = useHeuristic
        ? heuristicGroups
        : <LyricGroup>[
            for (final cluster in clusters)
              _buildGroup(
                timestamp: cluster.first.time,
                lines: cluster,
                language: detection.language,
              ),
          ];

    final finalStats = baseStats.copyWith(
      duplicateTimestampCount: duplicateTimestampCount,
      maxLinesInGroup: maxLinesInGroup,
      usedHeuristicPairing: useHeuristic,
    );

    if (groups.isEmpty) {
      warnings.add('没有解析出任何歌词行');
    }
    if (detection.language == SongLanguage.unknown && groups.isNotEmpty) {
      warnings.add('无法判定语言：${detection.reason}');
    }

    return SongLyrics(
      title: title,
      tagTitle: tags.title,
      artist: tags.artist,
      album: tags.album,
      sourcePath: sourcePath,
      language: detection.language,
      groups: List<LyricGroup>.unmodifiable(groups),
      detection: detection,
      stats: finalStats,
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  /// 解析原始字节，自动完成编码识别。
  SongLyrics parseBytes(
    Uint8List bytes, {
    required String fileName,
    String? sourcePath,
  }) {
    final decoded = LrcDecoder.decode(bytes);
    final song = parse(
      decoded.text,
      fileName: fileName,
      sourcePath: sourcePath,
    );
    final extraWarnings = <String>[
      if (decoded.isLossy)
        '文本编码为 ${decoded.encoding.label}，有 ${decoded.replacementCount} 个字节无法映射',
    ];
    if (extraWarnings.isEmpty) return song;
    return song.copyWith(
      warnings: List<String>.unmodifiable(<String>[
        ...extraWarnings,
        ...song.warnings,
      ]),
    );
  }

  Duration _applyOffset(Duration time, LrcTagSet tags) {
    if (!options.applyOffsetTag) return time;
    final offset = tags.offset;
    if (offset == null || offset == Duration.zero) return time;
    final shifted = time.inMilliseconds + offset.inMilliseconds;
    return Duration(milliseconds: shifted < 0 ? 0 : shifted);
  }

  static String _resolveTitle(String? tagTitle, String fileName) {
    final fromTag = tagTitle?.trim();
    if (fromTag != null && fromTag.isNotEmpty) return fromTag;
    return baseNameWithoutExtension(fileName);
  }

  /// 取文件名（去扩展名），同时兼容 `/` 与 `\` 分隔符。
  static String baseNameWithoutExtension(String path) {
    final normalized = path.replaceAll('\\', '/');
    final slash = normalized.lastIndexOf('/');
    final name = slash >= 0 ? normalized.substring(slash + 1) : normalized;
    final dot = name.lastIndexOf('.');
    if (dot > 0) return name.substring(0, dot);
    return name;
  }

  static String _preview(Iterable<String> lines) {
    final list = lines.toList();
    final head = list.take(2).join(' / ');
    return list.length > 2 ? '$head …' : head;
  }

  List<List<_TimedLine>> _cluster(List<_TimedLine> sorted) {
    final clusters = <List<_TimedLine>>[];
    final toleranceMs = options.groupTolerance.inMilliseconds;
    for (final line in sorted) {
      if (clusters.isNotEmpty) {
        final current = clusters.last;
        final delta =
            line.time.inMilliseconds - current.first.time.inMilliseconds;
        if (delta >= 0 && delta <= toleranceMs) {
          current.add(line);
          continue;
        }
        // 容差内的“倒序”时间戳（同一时刻的乱序导出）同样归组
        if (delta < 0 && -delta <= toleranceMs) {
          current.add(line);
          continue;
        }
      }
      clusters.add(<_TimedLine>[line]);
    }
    return clusters;
  }

  // ---------------------------------------------------------------------------
  // 组内角色分类
  // ---------------------------------------------------------------------------

  LyricGroup _buildGroup({
    required Duration timestamp,
    required List<_TimedLine> lines,
    required SongLanguage language,
  }) {
    final texts = lines.map((line) => line.text).toList(growable: false);
    final builder = _GroupBuilder(timestamp: timestamp, texts: texts);
    switch (language) {
      case SongLanguage.japanese:
        _classifyJapanese(builder);
      case SongLanguage.chinese:
        _classifyChinese(builder);
      case SongLanguage.english:
        _classifyEnglish(builder);
      case SongLanguage.unknown:
        _classifyUnknown(builder);
    }
    return builder.build(lines);
  }

  /// 日文模式：
  /// * 含假名行 → 原词
  /// * 有假名原词时，纯拉丁行 → 罗马音；无假名汉字行 → 译文
  /// * 无假名原词时（《Avid》纯英乐句），拉丁行 → 原词，汉字行 → 译文，注音留空
  void _classifyJapanese(_GroupBuilder builder) {
    final kanaLines = <String>[];
    final latinLines = <String>[];
    final hanziLines = <String>[];
    final others = <String>[];

    for (final text in builder.texts) {
      final stats = CharStats.of(text);
      if (stats.hasKana) {
        kanaLines.add(text);
      } else if (stats.hasHanzi) {
        hanziLines.add(text);
      } else if (looksLikeRomanization(text)) {
        latinLines.add(text);
      } else {
        others.add(text);
      }
    }

    if (kanaLines.isNotEmpty) {
      builder.primaries.addAll(kanaLines);
      builder.pronunciations.addAll(latinLines);
      builder.translations.addAll(hanziLines);
      builder.extras.addAll(others);
      return;
    }
    if (latinLines.isNotEmpty) {
      // 纯英文乐句：原文是拉丁行，中文行作译文，绝不错位成“罗马音”。
      builder.primaries.addAll(latinLines);
      builder.translations.addAll(hanziLines);
      builder.extras.addAll(others);
      return;
    }
    if (hanziLines.isNotEmpty) {
      builder.primaries.add(hanziLines.first);
      builder.translations.addAll(hanziLines.skip(1));
      builder.extras.addAll(others);
      return;
    }
    builder.primaries.add(builder.texts.first);
  }

  /// 中文模式：含汉字（可夹假名）行 → 原词，纯拉丁 / 声调行 → 拼音。
  void _classifyChinese(_GroupBuilder builder) {
    final primaryLines = <String>[];
    final pronunciationLines = <String>[];
    final others = <String>[];

    for (final text in builder.texts) {
      final stats = CharStats.of(text);
      if (stats.hasHanzi || stats.hasKana) {
        primaryLines.add(text);
      } else if (looksLikeRomanization(text)) {
        pronunciationLines.add(text);
      } else {
        others.add(text);
      }
    }

    if (primaryLines.isNotEmpty) {
      builder.primaries.addAll(primaryLines);
      builder.pronunciations.addAll(pronunciationLines);
      builder.extras.addAll(others);
      return;
    }
    if (pronunciationLines.isNotEmpty) {
      builder.primaries.add(pronunciationLines.first);
      builder.pronunciations.addAll(pronunciationLines.skip(1));
      builder.extras.addAll(others);
      return;
    }
    builder.primaries.add(builder.texts.first);
  }

  /// 英文模式：拉丁为主的行 → 原词，含汉字行 → 译文。
  void _classifyEnglish(_GroupBuilder builder) {
    final primaryLines = <String>[];
    final translationLines = <String>[];
    final others = <String>[];

    for (final text in builder.texts) {
      final stats = CharStats.of(text);
      if (stats.kana == 0 && stats.latin > 0 && stats.latin >= stats.hanzi) {
        primaryLines.add(text);
      } else if (stats.hasHanzi) {
        translationLines.add(text);
      } else {
        others.add(text);
      }
    }

    if (primaryLines.isNotEmpty) {
      builder.primaries.addAll(primaryLines);
      builder.translations.addAll(translationLines);
      builder.extras.addAll(others);
      return;
    }
    if (translationLines.isNotEmpty) {
      builder.primaries.add(translationLines.first);
      builder.translations.addAll(translationLines.skip(1));
      builder.extras.addAll(others);
      return;
    }
    builder.primaries.add(builder.texts.first);
  }

  void _classifyUnknown(_GroupBuilder builder) {
    final pronunciationLines = <String>[];
    final others = <String>[];
    builder.primaries.add(builder.texts.first);
    for (final text in builder.texts.skip(1)) {
      if (looksLikeRomanization(text)) {
        pronunciationLines.add(text);
      } else {
        others.add(text);
      }
    }
    builder.pronunciations.addAll(pronunciationLines);
    builder.extras.addAll(others);
  }

  // ---------------------------------------------------------------------------
  // 无重复时间戳的相邻行配对兜底
  // ---------------------------------------------------------------------------

  List<LyricGroup> _pairHeuristically(
    List<_TimedLine> lines,
    SongLanguage language,
  ) {
    final groups = <LyricGroup>[];
    _DraftGroup? current;

    void flush() {
      if (current != null) {
        groups.add(current!.build());
        current = null;
      }
    }

    bool withinWindow(_DraftGroup group, Duration time) =>
        (time - group.timestamp).abs() <= options.heuristicPairingWindow;

    void openNew(_TimedLine line) {
      flush();
      current = _DraftGroup(timestamp: line.time, primary: line.text);
      current!.hasKanaPrimary = CharStats.of(line.text).hasKana;
      current!.addSource(line);
    }

    void attach(LyricLineRole role, _TimedLine line) {
      final group = current;
      if (group == null || !withinWindow(group, line.time)) {
        // 超出邻近窗口说明这是另一句，另起一组（内容不丢，作为原词）。
        openNew(line);
        return;
      }
      if (role == LyricLineRole.pronunciation) {
        group.pronunciations.add(line.text);
      } else {
        group.translations.add(line.text);
      }
      group.addSource(line);
    }

    for (final line in lines) {
      final role = _roleForLine(
        line.text,
        language,
        hasOpenGroup: current != null,
        openGroupHasKanaPrimary: current?.hasKanaPrimary ?? false,
      );

      switch (role) {
        case LyricLineRole.primary:
          openNew(line);
        case LyricLineRole.pronunciation:
        case LyricLineRole.translation:
          attach(role, line);
      }
    }
    flush();
    return groups;
  }

  LyricLineRole _roleForLine(
    String text,
    SongLanguage language, {
    required bool hasOpenGroup,
    required bool openGroupHasKanaPrimary,
  }) {
    final stats = CharStats.of(text);
    switch (language) {
      case SongLanguage.japanese:
        if (stats.hasKana) return LyricLineRole.primary;
        if (looksLikeRomanization(text)) {
          // 只有「已开组且原词含假名」时才可能是罗马音，否则视为英文原句。
          if (hasOpenGroup && openGroupHasKanaPrimary) {
            return LyricLineRole.pronunciation;
          }
          return LyricLineRole.primary;
        }
        return LyricLineRole.translation;
      case SongLanguage.chinese:
        if (stats.hasHanzi || stats.hasKana) return LyricLineRole.primary;
        if (looksLikeRomanization(text)) {
          return hasOpenGroup
              ? LyricLineRole.pronunciation
              : LyricLineRole.primary;
        }
        return LyricLineRole.primary;
      case SongLanguage.english:
        if (stats.kana == 0 && stats.latin > 0 && stats.latin >= stats.hanzi) {
          return LyricLineRole.primary;
        }
        if (stats.hasHanzi) return LyricLineRole.translation;
        return LyricLineRole.primary;
      case SongLanguage.unknown:
        return LyricLineRole.primary;
    }
  }
}

class _TimedLine {
  const _TimedLine({
    required this.time,
    required this.text,
    required this.order,
  });

  final Duration time;
  final String text;
  final int order;
}

class _UntimedLine {
  const _UntimedLine({required this.text, required this.order});

  final String text;
  final int order;
}

/// 组装歌词组的可变缓冲。
class _GroupBuilder {
  _GroupBuilder({required this.timestamp, required this.texts});

  final Duration timestamp;
  final List<String> texts;
  final List<String> primaries = <String>[];
  final List<String> pronunciations = <String>[];
  final List<String> translations = <String>[];
  final List<String> extras = <String>[];

  LyricGroup build(List<_TimedLine> lines) {
    final primary = primaries.isEmpty ? texts.first : primaries.first;
    final extra = <String>[...primaries.skip(1), ...extras];
    return LyricGroup(
      timestamp: timestamp,
      primary: primary,
      primaryExtraLines: List<String>.unmodifiable(extra),
      pronunciationLines: List<String>.unmodifiable(pronunciations),
      translationLines: List<String>.unmodifiable(translations),
      sources: List<SourceLyricLine>.unmodifiable(
        lines.map(
          (line) => SourceLyricLine(
            timestamp: line.time,
            text: line.text,
            order: line.order,
          ),
        ),
      ),
    );
  }
}

/// 启发式配对使用的可变草稿组。
class _DraftGroup {
  _DraftGroup({required this.timestamp, required this.primary});

  final Duration timestamp;
  String primary;
  bool hasKanaPrimary = false;
  final List<String> pronunciations = <String>[];
  final List<String> translations = <String>[];
  final List<SourceLyricLine> sources = <SourceLyricLine>[];

  bool get hasPronunciation => pronunciations.isNotEmpty;

  void addSource(_TimedLine line) {
    sources.add(
      SourceLyricLine(timestamp: line.time, text: line.text, order: line.order),
    );
  }

  LyricGroup build() => LyricGroup(
    timestamp: timestamp,
    primary: primary,
    pronunciationLines: List<String>.unmodifiable(pronunciations),
    translationLines: List<String>.unmodifiable(translations),
    sources: List<SourceLyricLine>.unmodifiable(sources),
  );
}
