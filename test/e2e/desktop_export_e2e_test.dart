// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/book/book_asset_bundle.dart';
import 'package:lyrics_book/core/book/book_layout_options.dart';
import 'package:lyrics_book/core/export/book_exporter.dart';
import 'package:lyrics_book/core/export/browser_locator.dart';
import 'package:lyrics_book/core/export/headless_pdf_engine.dart';
import 'package:lyrics_book/core/imposition/imposition_options.dart';
import 'package:lyrics_book/core/lrc/lrc_parser.dart';
import 'package:lyrics_book/core/models/song_lyrics.dart';
import 'package:lyrics_book/core/pdf/pdf_imposition_engine.dart';

import '../fixtures/lrc_fixtures.dart';
import '../support/flutter_js_bridge.dart';

/// 生成一首 160 句的长歌，用来验证歌曲内部的跨页分栏与目录页码。
String _longSongLrc() {
  final buffer = StringBuffer('[ti:长歌测试]\n');
  for (var i = 0; i < 160; i++) {
    final seconds = 5 + i * 4;
    final mm = (seconds ~/ 60).toString().padLeft(2, '0');
    final ss = (seconds % 60).toString().padLeft(2, '0');
    buffer.writeln('[$mm:$ss.00]第 ${i + 1} 句歌词，用来测试跨页分栏排版是否稳定。');
  }
  return buffer.toString();
}

void main() {
  final browser = BrowserLocator.locate();
  final bridge = Platform.isWindows ? preloadQuickJsBridge() : null;
  final skipReason = !Platform.isWindows
      ? '桌面端端到端导出仅在 Windows 本地验证（其它平台/CI 跳过）'
      : (browser == null
            ? '未找到可用的 Chromium 内核浏览器'
            : (bridge == null ? 'QuickJS 桥接库不可用' : null));

  test(
    '桌面端端到端：夹具 LRC → A5 直出单页 PDF + A4 骑马钉拼版 PDF',
    () async {
      final parser = LrcParser();
      final songs = <SongLyrics>[
        parser.parse(LrcFixtures.xiadengma, fileName: '下等马.lrc'),
        parser.parse(LrcFixtures.avid, fileName: 'Avid.lrc'),
        parser.parse(LrcFixtures.chineseWithPinyin, fileName: '拼音测试.lrc'),
        parser.parse(
          LrcFixtures.englishWithTranslation,
          fileName: 'English Test.lrc',
        ),
        parser.parse(_longSongLrc(), fileName: '长歌测试.lrc'),
      ];

      final assets = DirectoryAssetBundle('.');
      final exporter = BookExporter(
        assets: assets,
        htmlEngine: const DesktopHeadlessPdfEngine(),
        impositionEngine: FlutterJsPdfImpositionEngine(assets: assets),
      );

      // ---- 阶段一：A5 直出单页 ----
      final direct = await exporter.exportLogical(
        songs: songs,
        layout: const BookLayoutOptions(documentTitle: '歌词本 · Phase 2 验证'),
      );

      final outDir = Directory('build/e2e')..createSync(recursive: true);
      File(
        '${outDir.path}/lyrics_book_direct_a5.pdf',
      ).writeAsBytesSync(direct.finalPdfBytes);
      File('${outDir.path}/lyrics_book_direct_a5.html').writeAsStringSync(
        direct.html,
      );

      print('A5 direct pages=${direct.logicalPageCount} '
          'size=${direct.logicalSummary.firstPageSize} '
          'pagedSignal=${direct.renderResult?.pagedSignalReceived} '
          'reportedPages=${direct.renderResult?.reportedPageCount}');
      if (direct.warnings.isNotEmpty) {
        print('A5 warnings: ${direct.warnings}');
      }

      expect(direct.renderResult!.pagedSignalReceived, isTrue);
      expect(direct.renderResult!.reportedPageCount, direct.logicalPageCount);
      expect(direct.warnings, isEmpty);
      expect(direct.logicalPageCount, greaterThanOrEqualTo(7));
      expect(direct.logicalSummary.firstPageSize.widthMm, closeTo(148, 1.0));
      expect(direct.logicalSummary.firstPageSize.heightMm, closeTo(210, 1.0));

      // ---- 阶段二：A4 骑马钉拼版（短边翻转）----
      final imposed = await exporter.exportImposed(
        songs: songs,
        layout: const BookLayoutOptions(documentTitle: '歌词本 · Phase 2 验证'),
        imposition: const ImpositionOptions(
          mode: BindingMode.saddleStitch,
          flipMode: FlipMode.shortEdge,
        ),
      );

      File(
        '${outDir.path}/lyrics_book_saddle_a4.pdf',
      ).writeAsBytesSync(imposed.finalPdfBytes);
      File('${outDir.path}/lyrics_book_saddle_logical.pdf').writeAsBytesSync(
        imposed.logicalPdfBytes,
      );

      final plan = imposed.plan!;
      print('A4 saddle pages=${imposed.finalSummary.pageCount} '
          'size=${imposed.finalSummary.firstPageSize} '
          'N=${imposed.logicalPageCount} P=${plan.paddedPageCount} '
          'sheets=${plan.sheetCount} faces=${plan.sheets.length}');
      if (imposed.warnings.isNotEmpty) {
        print('A4 warnings: ${imposed.warnings}');
      }

      expect(imposed.warnings, isEmpty);
      expect(imposed.finalSummary.pageCount, plan.sheets.length);
      expect(
        imposed.finalSummary.firstPageSize.widthMm,
        closeTo(297, 1.0),
      );
      expect(
        imposed.finalSummary.firstPageSize.heightMm,
        closeTo(210, 1.0),
      );
      expect(plan.sheetCount, plan.paddedPageCount ~/ 4);
    },
    skip: skipReason,
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
