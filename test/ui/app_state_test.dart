// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/book/book_layout_options.dart';
import 'package:lyrics_book/core/imposition/imposition_options.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/core/models/song_language.dart';

import '../fixtures/lrc_fixtures.dart';
import 'test_harness.dart';

void main() {
  group('排序与重排', () {
    test('按文件名 / 按语言排序', () {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('b.lrc', LrcFixtures.avid),
          lrcSource('A.lrc', LrcFixtures.xiadengma),
          lrcSource('c.lrc', LrcFixtures.englishWithTranslation),
        ],
      );
      final state = h.state;
      expect(state.records.map((r) => r.fileName), <String>['b.lrc', 'A.lrc', 'c.lrc']);

      state.sortByFileName();
      expect(state.records.map((r) => r.fileName).first, 'A.lrc');

      state.sortByLanguage();
      // 日 → 中 → 英
      expect(
        state.records.map((r) => r.song!.language).toList(),
        <SongLanguage>[SongLanguage.japanese, SongLanguage.chinese, SongLanguage.english],
      );
    });

    test('拖拽重排（reorderRecord）', () {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('a.lrc', LrcFixtures.xiadengma),
          lrcSource('b.lrc', LrcFixtures.avid),
          lrcSource('c.lrc', LrcFixtures.englishWithTranslation),
        ],
      );
      final state = h.state;
      state.reorderRecord(0, 3); // 把第一项拖到最后
      expect(
        state.records.map((r) => r.fileName),
        <String>['b.lrc', 'c.lrc', 'a.lrc'],
      );
      state.reorderRecord(2, 0);
      expect(
        state.records.map((r) => r.fileName),
        <String>['a.lrc', 'b.lrc', 'c.lrc'],
      );
    });
  });

  group('语言覆写 / 过滤词 / 纯音乐', () {
    test('手动覆写语言会重新分组分类', () {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
          lrcSource('Avid.lrc', LrcFixtures.avid),
        ],
      );
      final state = h.state;
      final before = state.records[1].song!;
      expect(before.language, SongLanguage.japanese);

      state.overrideLanguage('Avid.lrc', SongLanguage.chinese);
      final after = state.records[1].song!;
      expect(after.language, SongLanguage.chinese);
      expect(after.detection!.forced, isTrue);
      expect(state.records[1].forcedLanguage, SongLanguage.chinese);
      // 中文模式下，「我不知道该怎么办」这类含汉字行会成为原词
      expect(
        after.groups.any((g) => g.primary == '我不知道该怎么办'),
        isTrue,
      );
    });

    test('过滤词增删与会重解析', () {
      final lrc = <String>[
        '[ti:过滤测试]',
        '[00:00.00]作词：某某',
        '[00:00.00]调教：某某P',
        '[00:00.00]特别鸣谢：某工作室',
        '[00:01.00]如果我下手太重',
      ].join('\n');
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[lrcSource('过滤测试.lrc', lrc)],
      );
      final state = h.state;
      expect(state.records.single.song!.groups.length, 2); // 特别鸣谢 + 正文

      state.addFilterPrefix('特别鸣谢');
      expect(state.records.single.song!.groups.length, 1);
      expect(state.effectiveFilterPrefixes, contains('特别鸣谢'));

      // 移除默认词「调教」后，调教行不再被过滤
      state.removeFilterPrefix('调教');
      expect(state.effectiveFilterPrefixes, isNot(contains('调教')));
      expect(
        state.records.single.song!.groups.any((g) => g.primary.contains('调教')),
        isTrue,
      );

      state.resetFilterPrefixes();
      expect(state.effectiveFilterPrefixes, contains('调教'));
      // 自定义词被移除后，「特别鸣谢」那一行重新回到正文（t=0 行 + t=1 行）
      expect(state.records.single.song!.groups.length, 2);
    });

    test('纯音乐默认跳过，可取消跳过且保持重排后状态', () {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('某纯音乐.lrc', LrcFixtures.instrumental),
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
        ],
      );
      final state = h.state;
      expect(state.includedSongs.length, 1);
      expect(state.instrumentalRecords.single.fileName, '某纯音乐.lrc');

      state.setInstrumentalIncluded('某纯音乐.lrc', true);
      expect(state.includedSongs.length, 2);

      state.sortByFileName();
      expect(
        state.records.firstWhere((r) => r.fileName == '某纯音乐.lrc').entry.includeInstrumental,
        isTrue,
      );
    });
  });

  group('排版与装订参数', () {
    test('A5 默认拼版参数：297×210 纸张 + 148.5×210 槽位', () {
      final h = buildHarness();
      final options = h.state.buildImpositionOptions();
      expect(options.sheetWidthMm, 297);
      expect(options.sheetHeightMm, 210);
      expect(options.pageWidthMm, 148.5);
      expect(options.pageHeightMm, 210);
      expect(options.mode, BindingMode.saddleStitch);
      expect(options.creep.enabled, isFalse);
      expect(options.creep.sheetThicknessMm, closeTo(0.1016, 1e-9));
    });

    test('A4 逻辑页切换后拼版纸张变为 A3 横向', () {
      final h = buildHarness();
      h.state.setPaperSize(widthMm: 210, heightMm: 297);
      final options = h.state.buildImpositionOptions();
      expect(options.sheetWidthMm, 420);
      expect(options.sheetHeightMm, 297);
      expect(options.pageWidthMm, 210);
      expect(options.pageHeightMm, 297);
    });

    test('主题模式切换', () {
      final h = buildHarness();
      expect(h.state.themeMode, ThemeMode.system);
      h.state.setThemeMode(ThemeMode.dark);
      expect(h.state.themeMode, ThemeMode.dark);
    });

    test('自定义浏览器路径为空时回退 null', () {
      final h = buildHarness();
      h.state.setCustomBrowserPath('  D:\\tools\\chrome.exe ');
      expect(h.state.customBrowserPath, 'D:\\tools\\chrome.exe');
      h.state.setCustomBrowserPath('   ');
      expect(h.state.customBrowserPath, isNull);
    });
  });

  group('导入来源', () {
    test('拖拽路径可以是文件或文件夹，非 .lrc 被忽略', () async {
      final temp = await Directory.systemTemp.createTemp('lb_import_');
      try {
        await File('${temp.path}${Platform.pathSeparator}a.lrc')
            .writeAsString(LrcFixtures.xiadengma);
        await File('${temp.path}${Platform.pathSeparator}b.LRC')
            .writeAsString(LrcFixtures.avid);
        await File('${temp.path}${Platform.pathSeparator}c.txt')
            .writeAsString('ignore me');

        final h = buildHarness();
        await h.state.importDroppedPaths(<String>[
          temp.path,
          '${temp.path}${Platform.pathSeparator}c.txt',
        ]);
        expect(h.state.records.length, 2);
        expect(
          h.state.records.map((r) => r.fileName).toSet(),
          <String>{'a.lrc', 'b.LRC'},
        );
      } finally {
        await temp.delete(recursive: true);
      }
    });

    test('重复文件名不会再次导入', () {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('a.lrc', LrcFixtures.xiadengma),
        ],
      );
      h.state.importSources(<LrcSourceFile>[
        lrcSource('a.lrc', LrcFixtures.avid),
      ]);
      expect(h.state.records.length, 1);
      expect(h.state.records.single.song!.title, '下等马');
    });
  });

  group('导出编排', () {
    test('拼版导出调用桥接并保存字节', () async {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
        ],
      );
      await h.state.exportPdf();
      expect(h.bridge.imposedCalls, 1);
      expect(h.save.payloads.length, 1);
      expect(utf8.decode(h.save.payloads.first.sublist(0, 5)), '%PDF-');
      expect(h.state.lastExport, isNotNull);
      expect(h.state.lastExportPath, startsWith('C:/out/'));
      expect(h.state.busy, isFalse);
    });

    test('直出模式（无出血）走 exportLogical', () async {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
        ],
      );
      h.state.setImpositionEnabled(false);
      await h.state.exportPdf();
      expect(h.bridge.logicalCalls, 1);
      expect(h.bridge.imposedCalls, 0);
    });

    test('直出 + 出血走 exportDirectPages(3mm)', () async {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
        ],
      );
      h.state
        ..setImpositionEnabled(false)
        ..setDirectBleed(true);
      await h.state.exportPdf();
      expect(h.bridge.directCalls, 1);
      expect(h.bridge.lastBleed, 3);
      expect(h.bridge.lastCropMarks, isTrue);
    });

    test('没有歌曲时给出提示且不调用桥接', () async {
      final h = buildHarness();
      await h.state.exportPdf();
      expect(h.bridge.logicalCalls + h.bridge.imposedCalls + h.bridge.directCalls, 0);
      expect(h.state.errorMessage, contains('还没有可导出的歌曲'));
    });

    test('平台不支持时给出提示且不保存文件', () async {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
        ],
        bridge: FakeExportBridge(supported: false),
      );
      await h.state.exportPdf();
      expect(h.state.errorMessage, contains('没有可用的 PDF 导出桥接'));
      expect(h.save.payloads, isEmpty);
    });
  });

  group('BookLayoutOptions', () {
    test('配色 / 行高可配置并进入 CSS', () {
      const options = BookLayoutOptions(
        textColorHex: '#1F2A44',
        mutedColorHex: '#5F6B73',
        translationColorHex: '#2C4A6E',
        lineHeight: 1.5,
      );
      final css = options.buildCss(assetBaseUrl: '');
      expect(css, contains('color: #1F2A44;'));
      expect(css, contains('color: #5F6B73;'));
      expect(css, contains('color: #2C4A6E;'));
      expect(css, contains('line-height: 1.5;'));
    });

    test('parseColorHex 容错', () {
      expect(BookLayoutOptions.parseColorHex('#1A1A1A', 0), 0xFF1A1A1A);
      expect(BookLayoutOptions.parseColorHex('abc', 0x123456), 0x123456);
    });
  });
}
