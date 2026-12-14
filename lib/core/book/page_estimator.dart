// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:math' as math;

import '../models/song_language.dart';
import '../models/song_lyrics.dart';
import 'book_layout_options.dart';

/// 纯 Dart 的页数估算（用于装订图例与预览的“预估总页数 N”）。
///
/// 不是渲染引擎：按栏宽对每行文字做近似折行（CJK 全角宽、拉丁半角宽），
/// 逐组累加高度后除以每页可用高度。真实分页仍以 Paged.js 渲染结果为准。
class PageEstimator {
  const PageEstimator._();

  static const double _mmToPt = 72.0 / 25.4;

  /// 估算逻辑总页数 N（含 1 页目录，目录过长时按条数估算多页）。
  static int estimate(
    List<SongLyrics> songs,
    BookLayoutOptions options, {
    bool includeToc = true,
  }) {
    final columns = options.columns.clamp(1, 2);
    final contentHeightPt =
        (options.pageHeightMm - options.marginTopMm - options.marginBottomMm) *
        _mmToPt;
    final sidebarGutter = options.mirrorGutter ? options.gutterMm : 0.0;
    final contentWidthMm =
        options.pageWidthMm -
        options.marginLeftMm -
        options.marginRightMm -
        sidebarGutter;
    final columnWidthPt =
        (contentWidthMm - options.columnGapMm * (columns - 1)) /
        columns *
        _mmToPt;
    if (contentHeightPt <= 1 || columnWidthPt <= 1) return 0;

    final capacityPerPage = contentHeightPt * columns;
    var total = 0;

    if (includeToc) {
      final entryHeight = options.tocEntryFontPt * 1.6;
      final perPage = (capacityPerPage / entryHeight).floor();
      final entries = songs.length;
      final tocPages = entries == 0
          ? 1
          : math.max(1, (entries / math.max(1, perPage)).ceil());
      total += tocPages;
    }

    if (options.breakEachSong) {
      for (final song in songs) {
        final height = _songHeightPt(song, options, columnWidthPt);
        total += math.max(1, (height / capacityPerPage).ceil());
      }
    } else {
      var height = 0.0;
      for (final song in songs) {
        height += _songHeightPt(song, options, columnWidthPt);
      }
      total += math.max(1, (height / capacityPerPage).ceil());
    }
    return total;
  }

  /// 单首歌的内容高度（pt）。
  static double _songHeightPt(
    SongLyrics song,
    BookLayoutOptions options,
    double columnWidthPt,
  ) {
    var height = options.songTitleFontPt * options.lineHeight + 2 * _mmToPt;
    for (final group in song.groups) {
      if (group.isEmpty) continue;
      final primaries = <String>[group.primary, ...group.primaryExtraLines];
      final pronunciations = List<String>.of(group.pronunciationLines);
      String? inlinePron;
      if (song.language == SongLanguage.japanese &&
          options.pronunciationInline &&
          pronunciations.isNotEmpty) {
        inlinePron = pronunciations.removeAt(0);
      }

      for (var i = 0; i < primaries.length; i++) {
        var width = _textWidthPt(primaries[i], options.baseFontPt);
        if (i == 0 && inlinePron != null) {
          width += 1.5 * _mmToPt + _textWidthPt(inlinePron, options.romanizationFontPt);
        }
        final lines = math.max(1, (width / columnWidthPt).ceil());
        height += lines * options.baseFontPt * options.lineHeight;
      }
      for (final pron in pronunciations) {
        final size = song.language == SongLanguage.chinese
            ? options.pinyinFontPt
            : options.romanizationFontPt;
        final lines = math.max(
          1,
          (_textWidthPt(pron, size) / columnWidthPt).ceil(),
        );
        height += lines * size * options.lineHeight;
      }
      for (final translation in group.translationLines) {
        final lines = math.max(
          1,
          (_textWidthPt(translation, options.translationFontPt) / columnWidthPt)
              .ceil(),
        );
        height += lines * options.translationFontPt * options.lineHeight;
      }
      height += 3; // 组后间距 3pt
    }
    return height;
  }

  /// 一行文字在给定字号下的排版宽度（pt）。
  static double _textWidthPt(String text, double fontPt) {
    var width = 0.0;
    for (final rune in text.runes) {
      if (rune == 0x20) {
        width += fontPt * 0.3;
      } else if (_isWide(rune)) {
        width += fontPt;
      } else {
        width += fontPt * 0.55;
      }
    }
    return width;
  }

  static bool _isWide(int rune) =>
      (rune >= 0x2E80 && rune <= 0x9FFF) || // CJK + 假名 + 标点
      (rune >= 0xF900 && rune <= 0xFAFF) ||
      (rune >= 0xFF00 && rune <= 0xFFEF); // 全角形式
}
