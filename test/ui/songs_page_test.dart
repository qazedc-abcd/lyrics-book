// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/core/models/song_language.dart';

import '../fixtures/lrc_fixtures.dart';
import 'test_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  group('歌曲管理', () {
    testWidgets('点击导入按钮批量解析 .lrc 并显示语言标签', (tester) async {
      final picker = FakeLrcFilePicker(
        files: <LrcSourceFile>[
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
          lrcSource('Avid.lrc', LrcFixtures.avid),
        ],
      );
      final h = buildHarness(picker: picker);
      await pumpBookApp(tester, h.state, size: const Size(1280, 800));

      await tester.tap(find.byKey(const ValueKey('import-files-button')));
      await tester.pumpAndSettle();

      expect(picker.pickCalls, 1);
      expect(h.state.records.length, 2);
      expect(find.byKey(const ValueKey('song-tile-下等马.lrc')), findsOneWidget);
      expect(find.byKey(const ValueKey('song-tile-Avid.lrc')), findsOneWidget);
      // 下等马判为中文、Avid 判为日文
      expect(h.state.records[0].song!.language, SongLanguage.chinese);
      expect(h.state.records[1].song!.language, SongLanguage.japanese);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lang-menu-下等马.lrc')),
          matching: find.text('中'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('点击语言标签手动覆写为日文并立即重新分类', (tester) async {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
        ],
      );
      await pumpBookApp(tester, h.state, size: const Size(1280, 800));

      await tester.tap(find.byKey(const ValueKey('lang-menu-下等马.lrc')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lang-option-japanese')));
      await tester.pumpAndSettle();

      final song = h.state.records.single.song!;
      expect(song.language, SongLanguage.japanese);
      expect(song.detection!.forced, isTrue);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lang-menu-下等马.lrc')),
          matching: find.text('日'),
        ),
        findsOneWidget,
      );
      // 日文模式下，纯中文句子（无假名、无拉丁）会被归为译文
      final group = song.groups.first;
      expect(group.primary, '如果我下手太重すみません');
    });

    testWidgets('纯音乐默认跳过；开关取消跳过后纳入排版', (tester) async {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('某纯音乐.lrc', LrcFixtures.instrumental),
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
        ],
      );
      await pumpBookApp(tester, h.state, size: const Size(1280, 800));

      expect(h.state.includedSongs.length, 1);
      expect(h.state.skippedCount, 1);

      await tester.tap(
        find.byKey(const ValueKey('instrumental-switch-某纯音乐.lrc')),
      );
      await tester.pumpAndSettle();

      expect(h.state.includedSongs.length, 2);
      expect(h.state.skippedCount, 0);
    });

    testWidgets('跳过报告对话框列出被跳过的曲目', (tester) async {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('某纯音乐.lrc', LrcFixtures.instrumental),
          lrcSource('空.lrc', '[ti:空]'),
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
        ],
      );
      await pumpBookApp(tester, h.state, size: const Size(1280, 800));

      await tester.tap(find.byKey(const ValueKey('skip-report-button')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('某纯音乐'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('空'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('report-instrumental-switch-某纯音乐.lrc')),
      );
      await tester.pumpAndSettle();
      expect(h.state.includedSongs.length, 2);

      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();
    });

    testWidgets('元数据过滤词：新增与恢复默认会重新解析', (tester) async {
      final lrc = <String>[
        '[ti:带旁白]',
        '[00:00.00]作词：某某',
        '[00:00.00]旁白：这是一个新增的过滤词',
        '[00:01.00]如果我说了太重的话',
        '[00:02.00]你会不会原谅我',
      ].join('\n');
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[lrcSource('带旁白.lrc', lrc)],
      );
      await pumpBookApp(tester, h.state, size: const Size(1280, 800));
      expect(h.state.records.single.song!.groups.length, 3);

      await tester.tap(find.byKey(const ValueKey('metadata-filter-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('filter-prefix-input')),
        '旁白',
      );
      await tester.tap(find.byKey(const ValueKey('filter-prefix-add')));
      await tester.pumpAndSettle();

      expect(
        h.state.records.single.song!.groups.any((g) => g.primary.contains('旁白')),
        isFalse,
      );

      await tester.tap(find.byKey(const ValueKey('filter-reset')));
      await tester.pumpAndSettle();
      expect(h.state.records.single.song!.groups.length, 3);

      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();
    });
  });
}
