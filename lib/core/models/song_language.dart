// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

/// 歌曲语言分类。
///
/// 与旧版 Python 脚本 `detect_lrc_type` 的字符串返回值一一对应，
/// 但类型安全，且额外保留 [unknown] 供空文件 / 纯符号文件兜底。
enum SongLanguage {
  /// 日文（含假名歌词，通常带中文翻译与罗马音）。
  japanese('japanese', '日'),

  /// 中文（含普通话与粤语）。
  chinese('chinese', '中'),

  /// 英文（通常带中文翻译行）。
  english('english', '英'),

  /// 无法判定（无有效正文行）。
  unknown('unknown', '?');

  const SongLanguage(this.id, this.badge);

  /// 稳定序列化标识，供缓存 / JSON 使用。
  final String id;

  /// 界面上的单字语言标签（人工纠偏入口）。
  final String badge;

  static SongLanguage fromId(String? id) {
    for (final value in SongLanguage.values) {
      if (value.id == id) return value;
    }
    return SongLanguage.unknown;
  }
}
