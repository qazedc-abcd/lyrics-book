// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/book/book_asset_bundle.dart';
import 'package:lyrics_book/core/book/book_layout_options.dart';
import 'package:lyrics_book/core/imposition/imposition_options.dart';
import 'package:lyrics_book/core/imposition/imposition_plan.dart';
import 'package:lyrics_book/core/lrc/lrc_parser.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/core/models/song_lyrics.dart';
import 'package:lyrics_book/core/pdf/html_to_pdf_engine.dart';
import 'package:lyrics_book/core/pdf/pdf_imposition_engine.dart';
import 'package:lyrics_book/ui/platform.dart';
import 'package:lyrics_book/ui/services/book_export_bridge.dart';
import 'package:lyrics_book/ui/services/lrc_file_picker.dart';

import '../fixtures/lrc_fixtures.dart';
import '../support/minimal_pdf.dart';
import 'test_harness.dart';

class _FakeHtmlEngine implements HtmlToPdfEngine {
  int calls = 0;

  @override
  Future<HtmlToPdfResult> render(HtmlToPdfRequest request) async {
    calls++;
    return HtmlToPdfResult(
      pdfBytes: buildMinimalPdf(
        3,
        widthPt: request.pageWidthMm / 25.4 * 72,
        heightPt: request.pageHeightMm / 25.4 * 72,
      ),
      pagedSignalReceived: true,
      reportedPageCount: 3,
    );
  }
}

class _FakeImpositionEngine implements PdfImpositionEngine {
  ImpositionPlan? lastPlan;

  @override
  Future<Uint8List> impose({
    required Uint8List sourcePdf,
    required ImpositionPlan plan,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    lastPlan = plan;
    return buildMinimalPdf(
      plan.sheets.length,
      widthPt: plan.sheetWidthMm / 25.4 * 72,
      heightPt: plan.sheetHeightMm / 25.4 * 72,
    );
  }

  @override
  void dispose() {}
}

void main() {
  setUpAll(loadAppFonts);

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('平台判断：移动端 .lrc 选择器用 FileType.any，桌面端用自定义扩展名过滤', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(isMobilePlatform, isTrue);
    expect(lrcPickerFileType(mobile: isMobilePlatform), FileType.any);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(isMobilePlatform, isTrue);
    expect(isDesktopPlatform, isFalse);
    expect(lrcPickerFileType(mobile: isMobilePlatform), FileType.any);

    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(isMobilePlatform, isFalse);
    expect(isDesktopPlatform, isTrue);
    expect(lrcPickerFileType(mobile: isMobilePlatform), FileType.custom);

    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(isMobilePlatform, isFalse);
  });

  test('默认导出桥接按平台选择：Android/iOS 为 MobileBookExportBridge', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final mobile = defaultBookExportBridge();
    expect(mobile, isA<MobileBookExportBridge>());
    expect(mobile.isSupported, isTrue);
    mobile.dispose();

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final ios = defaultBookExportBridge();
    expect(ios, isA<MobileBookExportBridge>());
    ios.dispose();

    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final desktop = defaultBookExportBridge();
    expect(desktop, isA<DesktopBookExportBridge>());
    desktop.dispose();
  });

  test('MobileBookExportBridge 串起阶段一引擎与阶段二 pdf-lib 拼版引擎', () async {
    final song = LrcParser().parse(LrcFixtures.xiadengma, fileName: '下等马.lrc');
    final html = _FakeHtmlEngine();
    final imposition = _FakeImpositionEngine();
    final bridge = MobileBookExportBridge(
      assets: const _NoAssets(),
      htmlEngine: html,
      impositionEngine: imposition,
    );
    try {
      final logical = await bridge.exportLogical(
        songs: <SongLyrics>[song],
        layout: const BookLayoutOptions(),
      );
      expect(html.calls, 1);
      expect(logical.logicalPageCount, 3);

      final imposed = await bridge.exportImposed(
        songs: <SongLyrics>[song],
        layout: const BookLayoutOptions(),
        imposition: const ImpositionOptions(),
      );
      expect(html.calls, 2);
      expect(imposition.lastPlan, isNotNull);
      expect(imposition.lastPlan!.mode.name, 'saddleStitch');
      expect(imposed.plan!.sheetCount, 1); // N=3 → P=4 → 1 张纸
      expect(imposed.finalSummary.pageCount, 2); // 正反面
      expect(imposed.warnings, isEmpty);
    } finally {
      bridge.dispose();
    }
  });

  testWidgets('移动端导出页：导出后显示「分享 PDF」，不显示打开目录与无头浏览器设置', (tester) async {
    final h = buildHarness(
      mobilePlatform: true,
      initialFiles: <LrcSourceFile>[
        lrcSource('下等马.lrc', LrcFixtures.xiadengma),
      ],
    );
    await pumpBookApp(tester, h.state, size: const Size(390, 844));

    await tester.tap(find.text('装订与导出').last);
    await tester.pumpAndSettle();

    expect(find.text('无头浏览器'), findsNothing);
    expect(find.text('自动探测：'), findsNothing);

    final exportButton = find.byKey(const ValueKey('export-pdf-button'));
    await tester.ensureVisible(exportButton);
    await tester.pumpAndSettle();
    await tester.tap(exportButton);
    await tester.pumpAndSettle();

    expect(h.save.payloads.length, 1);
    expect(
      find.byKey(const ValueKey('open-export-directory-button')),
      findsNothing,
    );
    final shareButton = find.byKey(const ValueKey('share-export-button'));
    expect(shareButton, findsOneWidget);

    await tester.ensureVisible(shareButton);
    await tester.pumpAndSettle();
    await tester.tap(shareButton);
    await tester.pumpAndSettle();

    expect(h.share.payloads.length, 1);
    expect(h.share.payloads.single, same(h.save.payloads.single));
    expect(h.share.names.single, endsWith('.pdf'));
    expect(find.textContaining('分享 PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('移动端歌曲管理：隐藏导入文件夹按钮，保留导入 .lrc / 排序 / 元数据过滤词', (tester) async {
    final h = buildHarness(mobilePlatform: true);
    await pumpBookApp(tester, h.state, size: const Size(390, 844));

    expect(find.byKey(const ValueKey('import-files-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('sort-menu')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('metadata-filter-button')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('import-folder-button')), findsNothing);
    // 空态里的「选择文件夹」同样隐藏，避免调用不支持 SAF 遍历的入口。
    expect(find.text('选择文件夹'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面端歌曲管理保留导入文件夹按钮', (tester) async {
    final h = buildHarness();
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));

    expect(find.byKey(const ValueKey('import-folder-button')), findsOneWidget);
    expect(find.text('选择文件夹'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('iOS 平台同样隐藏无头浏览器设置', (tester) async {
    final h = buildHarness(mobilePlatform: true);
    await pumpBookApp(tester, h.state, size: const Size(430, 932));
    await tester.tap(find.text('装订与导出').last);
    await tester.pumpAndSettle();
    expect(find.text('无头浏览器'), findsNothing);
    expect(find.byKey(const ValueKey('share-export-button')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面端导出页保留无头浏览器设置，不显示移动端分享按钮', (tester) async {
    final h = buildHarness(
      initialFiles: <LrcSourceFile>[
        lrcSource('下等马.lrc', LrcFixtures.xiadengma),
      ],
    );
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));

    await tester.tap(find.text('装订与导出').first);
    await tester.pumpAndSettle();

    expect(find.text('无头浏览器'), findsOneWidget);

    final exportButton = find.byKey(const ValueKey('export-pdf-button'));
    await tester.ensureVisible(exportButton);
    await tester.pumpAndSettle();
    await tester.tap(exportButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('share-export-button')), findsNothing);
    expect(
      find.byKey(const ValueKey('open-export-directory-button')),
      findsOneWidget,
    );
  });
}

class _NoAssets extends BookAssetBundle {
  const _NoAssets();

  @override
  Future<Uint8List?> load(String key) async => null;
}
