// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

/// 字符集统计与判定工具。
///
/// 所有语言检测、组内角色分类（原词 / 注音 / 译文）都基于这里的能力，
/// 保证解析器与 `ImpositionPlanner` 一样是可 100% 单测的纯逻辑。
///
/// 字符区间严格按 SPEC 第 3.3 节定义：
/// * 假名：`\u3040-\u309F`（平假名）+ `\u30A0-\u30FF`（片假名，含长音符「ー」）
/// * 汉字：`\u4E00-\u9FFF`
/// * 拉丁：`[A-Za-z]`
class CharStats {
  const CharStats({
    this.kana = 0,
    this.hanzi = 0,
    this.latin = 0,
    this.digits = 0,
    this.spaces = 0,
    this.others = 0,
  });

  /// 平假名 + 片假名字符数。
  final int kana;

  /// 汉字字符数。
  final int hanzi;

  /// 拉丁字母（`A-Z` / `a-z`）字符数。
  final int latin;

  /// ASCII 数字字符数。
  final int digits;

  /// 空白字符数（半角空格、制表符、全角空格）。
  final int spaces;

  /// 其它字符数（标点、符号、注音、全角拉丁等）。
  final int others;

  /// 统计一段文本。
  factory CharStats.of(String text) {
    var kana = 0;
    var hanzi = 0;
    var latin = 0;
    var digits = 0;
    var spaces = 0;
    var others = 0;
    for (final rune in text.runes) {
      if (_isKana(rune)) {
        kana++;
      } else if (_isHanzi(rune)) {
        hanzi++;
      } else if (_isAsciiLetter(rune)) {
        latin++;
      } else if (rune >= 0x30 && rune <= 0x39) {
        digits++;
      } else if (_isSpace(rune)) {
        spaces++;
      } else {
        others++;
      }
    }
    return CharStats(
      kana: kana,
      hanzi: hanzi,
      latin: latin,
      digits: digits,
      spaces: spaces,
      others: others,
    );
  }

  CharStats operator +(CharStats other) => CharStats(
    kana: kana + other.kana,
    hanzi: hanzi + other.hanzi,
    latin: latin + other.latin,
    digits: digits + other.digits,
    spaces: spaces + other.spaces,
    others: others + other.others,
  );

  bool get hasKana => kana > 0;

  bool get hasHanzi => hanzi > 0;

  bool get hasLatin => latin > 0;

  bool get hasCjk => hanzi > 0 || kana > 0;

  /// 仅在文本存在实际内容（拉丁字母 / 汉字 / 假名 / 数字之一）时为真。
  bool get hasContent => kana + hanzi + latin + digits > 0;

  /// 纯拉丁行：只有英文字母，没有汉字也没有假名。
  bool get isPureLatin => latin > 0 && hanzi == 0 && kana == 0;

  /// 拉丁字母为主（无假名，且拉丁字母不少于汉字）。
  bool get isLatinDominant => latin > 0 && kana == 0 && latin >= hanzi;

  /// 汉字为主（无假名，且汉字不少于拉丁字母）。
  bool get isHanziDominant => hanzi > 0 && kana == 0 && hanzi >= latin;

  /// 假名占比（分母 +1 防止除零，与 SPEC 3.3 的判定式一致）。
  double get kanaRatio => kana / (kana + hanzi + 1);

  static bool _isKana(int rune) =>
      (rune >= 0x3040 && rune <= 0x309F) ||
      (rune >= 0x30A0 && rune <= 0x30FF);

  static bool _isHanzi(int rune) => rune >= 0x4E00 && rune <= 0x9FFF;

  static bool _isAsciiLetter(int rune) =>
      (rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A);

  static bool _isSpace(int rune) => rune == 0x20 || rune == 0x09 || rune == 0x3000;

  /// 文本是否包含假名。
  static bool containsKana(String text) => _anyRune(text, _isKana);

  /// 文本是否包含汉字。
  static bool containsHanzi(String text) => _anyRune(text, _isHanzi);

  static bool _anyRune(String text, bool Function(int) test) {
    for (final rune in text.runes) {
      if (test(rune)) return true;
    }
    return false;
  }
}

/// 判断一行是否为「注音行」（罗马音 / 普通话拼音 / 粤拼）。
///
/// 典型形态：
/// * 日文罗马音：`watashi wa kimi no koto ga suki`
/// * 普通话拼音：`wǒ xià shǒu tài zhòng`
/// * 粤拼：`nei5 hou2 ma3 jau5`（用数字标调）
///
/// 判定原则：不含汉字与假名，至少出现一个拉丁字母，
/// 且整行字符只由字母（可带声调附加符）/ 数字 / 空格 / 撇号 / 连字符 / 轻标点组成。
/// 这条规则同时避免把 `2024` 这类纯数字行、表情符号行误判为注音。
bool looksLikeRomanization(String text) {
  var hasLatinish = false;
  for (final rune in text.runes) {
    if (_isLatinLike(rune)) {
      hasLatinish = true;
      continue;
    }
    if (rune >= 0x30 && rune <= 0x39) continue; // 粤拼声调数字
    if (rune == 0x20 || rune == 0x09 || rune == 0x3000) continue;
    if (rune == 0x27 || rune == 0x2019 || rune == 0x02BC) continue; // ' ’ ʼ
    if (rune == 0x2D || rune == 0x2010 || rune == 0x2013 || rune == 0x2014) {
      continue;
    }
    if (rune == 0xB7 || rune == 0x30FB || rune == 0x2022) continue; // · ・ •
    if (rune == 0x2E || rune == 0x2C || rune == 0x21 || rune == 0x3F) continue;
    if (rune == 0x2F || rune == 0x3A || rune == 0x3B) continue;
    if (rune == 0x28 || rune == 0x29 || rune == 0x22) continue;
    if (rune >= 0x0300 && rune <= 0x036F) continue; // 组合声调符号
    return false;
  }
  return hasLatinish;
}

/// 文本是否带声调标记（拼音 `ǎ` / 越南语 / 组合附加符）。
bool hasToneMark(String text) {
  for (final rune in text.runes) {
    if (rune >= 0x01CD && rune <= 0x01DC) return true;
    if (rune >= 0x00C0 && rune <= 0x00FF && rune != 0x00D7 && rune != 0x00F7) {
      return true;
    }
    if (rune >= 0x0100 && rune <= 0x017F) return true;
    if (rune >= 0x0300 && rune <= 0x036F) return true;
  }
  return false;
}

bool _isLatinLike(int rune) {
  if ((rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A)) {
    return true;
  }
  // Latin-1 Supplement / Latin Extended-A / Latin Extended-B：
  // 覆盖拼音与粤拼常用带调字母（ā á ǎ à ē é ě è ī í ǐ ì ō ó ǒ ò ū ú ǔ ù ǖ ǘ ǚ ǜ）。
  return rune >= 0x00C0 && rune <= 0x024F;
}
