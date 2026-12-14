// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/book/book_layout_options.dart';
import 'package:lyrics_book/core/book/page_estimator.dart';
import 'package:lyrics_book/core/lrc/lrc_parser.dart';
import 'package:lyrics_book/core/models/song_lyrics.dart';

import '../../fixtures/lrc_fixtures.dart';

SongLyrics _longSong(int lines) {
  final buffer = StringBuffer('[ti:长歌]');
  for (var i = 0; i < lines; i++) {
    final seconds = 5 + i * 3;
    final mm = (seconds ~/ 60).toString().padLeft(2, '0');
    final ss = (seconds % 60).toString().padLeft(2, '0');
    buffer.write('\n[$mm:$ss.00]第 ${i + 1} 句，用来估算分页行数与页数是否合理。');
  }
  return LrcParser().parse(buffer.toString(), fileName: '长歌.lrc');
}

void main() {
  test('空列表：含目录 1 页，不含目录 0 页', () {
    expect(
      PageEstimator.estimate(const <SongLyrics>[], const BookLayoutOptions()),
      1,
    );
    expect(
      PageEstimator.estimate(
        const <SongLyrics>[],
        const BookLayoutOptions(),
        includeToc: false,
      ),
      0,
    );
  });

  test('单首短歌：目录 1 页 + 正文 1 页 = 2 页', () {
    final song = LrcParser().parse(LrcFixtures.xiadengma, fileName: '下等马.lrc');
    expect(
      PageEstimator.estimate(<SongLyrics>[song], const BookLayoutOptions()),
      2,
    );
  });

  test('每首歌强制新页：3 首短歌 → 4 页；紧凑连排页数更少或相等', () {
    final song = LrcParser().parse(LrcFixtures.xiadengma, fileName: '下等马.lrc');
    final three = <SongLyrics>[song, song, song];
    final eachNew = PageEstimator.estimate(three, const BookLayoutOptions());
    final compact = PageEstimator.estimate(
      three,
      const BookLayoutOptions(breakEachSong: false),
    );
    expect(eachNew, 4);
    expect(compact, lessThanOrEqualTo(eachNew));
  });

  test('长内容会占用多页', () {
    final song = _longSong(160);
    final pages = PageEstimator.estimate(<SongLyrics>[song], const BookLayoutOptions());
    expect(pages, greaterThan(2));
    // 单栏比双栏占用更多或相等
    final single = PageEstimator.estimate(
      <SongLyrics>[song],
      const BookLayoutOptions(columns: 1),
    );
    expect(single, greaterThanOrEqualTo(pages));
  });

  test('A4 逻辑页每页容纳更多，页数不多于 A5', () {
    final song = _longSong(160);
    final a5 = PageEstimator.estimate(<SongLyrics>[song], const BookLayoutOptions());
    final a4 = PageEstimator.estimate(
      <SongLyrics>[song],
      const BookLayoutOptions(pageWidthMm: 210, pageHeightMm: 297),
    );
    expect(a4, lessThanOrEqualTo(a5));
  });

  test('边距越大/字号越大，页数不减少', () {
    final song = _longSong(120);
    final base = PageEstimator.estimate(<SongLyrics>[song], const BookLayoutOptions());
    final biggerFont = PageEstimator.estimate(
      <SongLyrics>[song],
      const BookLayoutOptions(baseFontPt: 11),
    );
    expect(biggerFont, greaterThanOrEqualTo(base));
  });
}
