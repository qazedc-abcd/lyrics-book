// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

/// 一个时间戳标签的解析结果（含在原行中的位置）。
class LrcTimestampTag {
  const LrcTimestampTag({
    required this.time,
    required this.start,
    required this.end,
  });

  final Duration time;

  /// 标签在行内的起始下标。
  final int start;

  /// 标签结束下标（开区间）。
  final int end;

  @override
  String toString() => 'LrcTimestampTag(${time.inMilliseconds}ms @$start-$end)';
}

/// 一行歌词剥离时间戳后的结果。
class LrcLineContent {
  const LrcLineContent({required this.timestamps, required this.text});

  /// 行首连续出现的时间戳（同行多时间戳逐条展开）。
  final List<Duration> timestamps;

  /// 剥离全部时间戳后剩余的歌词文本（未 trim）。
  final String text;

  bool get hasTimestamps => timestamps.isNotEmpty;
}

/// 时间戳解析器。
///
/// 兼容 163MusicLyrics 导出的全部写法：
/// * `[mm:ss.xx]`、`[mm:ss.xxx]`、`[mm:ss:xx]`、`[mm:ss]`
/// * 同行多时间戳 `[00:12.00][01:34.00]歌词`
/// * 分钟位最多 3 位（长音频）
class LrcTimestampParser {
  const LrcTimestampParser._();

  /// 时间戳正则。冒号与点号都可用于分隔小数部分。
  static final RegExp pattern = RegExp(
    r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]',
  );

  /// 解析行首连续的时间戳，并返回剩余文本。
  static LrcLineContent parseLine(String rawLine) {
    final timestamps = <Duration>[];
    var cursor = 0;
    var searchFrom = 0;

    while (true) {
      final match = pattern.matchAsPrefix(rawLine, searchFrom);
      if (match == null) break;
      timestamps.add(_toDuration(match));
      cursor = match.end;
      searchFrom = match.end;
    }

    final text = timestamps.isEmpty ? rawLine : rawLine.substring(cursor);
    return LrcLineContent(timestamps: timestamps, text: text);
  }

  /// 在整行任意位置查找时间戳标签（用于容错处理前置空格的脏数据）。
  static List<LrcTimestampTag> findTags(String line) {
    final tags = <LrcTimestampTag>[];
    for (final match in pattern.allMatches(line)) {
      tags.add(
        LrcTimestampTag(
          time: _toDuration(match),
          start: match.start,
          end: match.end,
        ),
      );
    }
    return tags;
  }

  /// 将匹配结果换算为 [Duration]。
  ///
  /// 小数部分的位数决定毫秒倍率：1 位 → ×100，2 位 → ×10，3 位 → ×1。
  static Duration _toDuration(Match match) {
    final minutes = int.parse(match.group(1)!);
    final seconds = int.parse(match.group(2)!);
    final fraction = match.group(3);
    var milliseconds = 0;
    if (fraction != null && fraction.isNotEmpty) {
      final value = int.parse(fraction);
      milliseconds = switch (fraction.length) {
        1 => value * 100,
        2 => value * 10,
        _ => value,
      };
    }
    return Duration(
      minutes: minutes,
      seconds: seconds,
      milliseconds: milliseconds,
    );
  }

  /// 把 [Duration] 格式化为 `mm:ss.xx`（写回 LRC 时使用）。
  static String format(Duration time) {
    final totalMs = time.inMilliseconds < 0 ? 0 : time.inMilliseconds;
    final minutes = totalMs ~/ 60000;
    final seconds = (totalMs % 60000) ~/ 1000;
    final centis = (totalMs % 1000) ~/ 10;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    final cs = centis.toString().padLeft(2, '0');
    return '$mm:$ss.$cs';
  }
}
