// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/book/book_asset_bundle.dart';
import 'package:lyrics_book/core/book/book_layout_options.dart';
import 'package:lyrics_book/core/export/book_exporter.dart';
import 'package:lyrics_book/core/imposition/imposition_options.dart';
import 'package:lyrics_book/core/imposition/imposition_plan.dart';
import 'package:lyrics_book/core/lrc/lrc_parser.dart';
import 'package:lyrics_book/core/models/song_lyrics.dart';
import 'package:lyrics_book/core/pdf/html_to_pdf_engine.dart';
import 'package:lyrics_book/core/pdf/pdf_imposition_engine.dart';

import '../../fixtures/lrc_fixtures.dart';
import '../../support/minimal_pdf.dart';

class _FakeHtmlEngine implements HtmlToPdfEngine {
  _FakeHtmlEngine({
    this.pageCount = 3,
    this.reportedPages,
    this.signalReceived = true,
    this.widthMm,
    this.heightMm,
  });

  int pageCount;
  int? reportedPages;
  bool signalReceived;
  double? widthMm;
  double? heightMm;
  HtmlToPdfRequest? lastRequest;

  @override
  Future<HtmlToPdfResult> render(HtmlToPdfRequest request) async {
    lastRequest = request;
    final widthPt = (widthMm ?? request.pageWidthMm) / 25.4 * 72;
    final heightPt = (heightMm ?? request.pageHeightMm) / 25.4 * 72;
    return HtmlToPdfResult(
      pdfBytes: buildMinimalPdf(pageCount, widthPt: widthPt, heightPt: heightPt),
      pagedSignalReceived: signalReceived,
      reportedPageCount: reportedPages ?? pageCount,
    );
  }
}

class _FakeImpositionEngine implements PdfImpositionEngine {
  _FakeImpositionEngine({this.overrideSheetPages});

  int? overrideSheetPages;
  ImpositionPlan? lastPlan;
  Uint8List? lastSourcePdf;

  @override
  Future<Uint8List> impose({
    required Uint8List sourcePdf,
    required ImpositionPlan plan,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    lastPlan = plan;
    lastSourcePdf = sourcePdf;
    return buildMinimalPdf(
      overrideSheetPages ?? plan.sheets.length,
      widthPt: plan.sheetWidthMm / 25.4 * 72,
      heightPt: plan.sheetHeightMm / 25.4 * 72,
    );
  }

  @override
  void dispose() {}
}

void main() {
  final songs = <SongLyrics>[
    LrcParser().parse(LrcFixtures.xiadengma, fileName: '下等马.lrc'),
    LrcParser().parse(LrcFixtures.avid, fileName: 'Avid.lrc'),
  ];
  final assets = MemoryAssetBundle(const <String, List<int>>{});

  group('BookExporter.exportLogical', () {
    test('直出单页：返回逻辑 PDF 与摘要', () async {
      final engine = _FakeHtmlEngine(pageCount: 5);
      final exporter = BookExporter(assets: assets, htmlEngine: engine);

      final result = await exporter.exportLogical(songs: songs);

      expect(result.logicalPageCount, 5);
      expect(result.finalSummary.pageCount, 5);
      expect(result.plan, isNull);
      expect(result.logicalPdfBytes, result.finalPdfBytes);
      expect(result.warnings, isEmpty);
      expect(result.renderResult?.pagedSignalReceived, isTrue);
      expect(result.html, contains('下等马'));
      expect(engine.lastRequest?.pageWidthMm, 148);
      expect(engine.lastRequest?.pageHeightMm, 210);
      expect(engine.lastRequest?.assets, assets);
    });

    test('未收到 Paged 完成信号时给出告警', () async {
      final exporter = BookExporter(
        assets: assets,
        htmlEngine: _FakeHtmlEngine(signalReceived: false),
      );
      final result = await exporter.exportLogical(songs: songs);
      expect(result.warnings.any((w) => w.contains('PAGED_RENDER_DONE')), isTrue);
    });

    test('页面自报页数与 PDF 实际页数不一致时给出告警', () async {
      final exporter = BookExporter(
        assets: assets,
        htmlEngine: _FakeHtmlEngine(pageCount: 3, reportedPages: 5),
      );
      final result = await exporter.exportLogical(songs: songs);
      expect(result.warnings.any((w) => w.contains('不一致')), isTrue);
    });

    test('输出尺寸与请求尺寸不符时给出告警', () async {
      final exporter = BookExporter(
        assets: assets,
        htmlEngine: _FakeHtmlEngine(widthMm: 200, heightMm: 280),
      );
      final result = await exporter.exportLogical(songs: songs);
      expect(result.warnings.any((w) => w.contains('页面尺寸')), isTrue);
    });

    test('没有歌曲 / 非法栏数 / 非法尺寸 → ArgumentError', () async {
      final exporter = BookExporter(assets: assets, htmlEngine: _FakeHtmlEngine());
      await expectLater(
        exporter.exportLogical(songs: const <SongLyrics>[]),
        throwsArgumentError,
      );
      await expectLater(
        exporter.exportLogical(
          songs: songs,
          layout: const BookLayoutOptions(columns: 3),
        ),
        throwsArgumentError,
      );
      await expectLater(
        exporter.exportLogical(
          songs: songs,
          layout: const BookLayoutOptions(pageWidthMm: 0),
        ),
        throwsArgumentError,
      );
    });
  });

  group('BookExporter.exportImposed', () {
    test('两阶段：阶段一 PDF 按骑马钉拼版', () async {
      final htmlEngine = _FakeHtmlEngine(pageCount: 5);
      final imposition = _FakeImpositionEngine();
      final exporter = BookExporter(
        assets: assets,
        htmlEngine: htmlEngine,
        impositionEngine: imposition,
      );

      final result = await exporter.exportImposed(
        songs: songs,
        imposition: const ImpositionOptions(mode: BindingMode.saddleStitch),
      );

      final plan = imposition.lastPlan!;
      expect(plan.logicalPageCount, 5);
      expect(plan.paddedPageCount, 8);
      expect(plan.sheetCount, 2);
      expect(plan.sheets.length, 4);
      expect(imposition.lastSourcePdf, result.logicalPdfBytes);
      expect(result.logicalPageCount, 5);
      expect(result.plan?.paddedPageCount, 8);
      expect(result.logicalSummary.pageCount, 5);
      expect(result.finalSummary.pageCount, 4);
      expect(result.warnings, isEmpty);
    });

    test('长边翻转与分帖锁线参数透传给 ImpositionPlanner', () async {
      final imposition = _FakeImpositionEngine();
      final exporter = BookExporter(
        assets: assets,
        htmlEngine: _FakeHtmlEngine(pageCount: 20),
        impositionEngine: imposition,
      );
      final result = await exporter.exportImposed(
        songs: songs,
        imposition: const ImpositionOptions(
          mode: BindingMode.signatureBooklet,
          flipMode: FlipMode.longEdge,
          signaturePageCount: 16,
        ),
      );
      expect(result.plan?.mode, BindingMode.signatureBooklet);
      expect(result.plan?.flipMode, FlipMode.longEdge);
      expect(result.plan?.signaturePaddedCounts, <int>[16, 4]);
      expect(
        result.plan!.sheets.where((s) => s.side == SheetSide.back).every((s) => s.rotate180),
        isTrue,
      );
    });

    test('拼版 PDF 页数与方案面数不一致时给出告警', () async {
      final exporter = BookExporter(
        assets: assets,
        htmlEngine: _FakeHtmlEngine(pageCount: 5),
        impositionEngine: _FakeImpositionEngine(overrideSheetPages: 2),
      );
      final result = await exporter.exportImposed(songs: songs);
      expect(result.warnings.any((w) => w.contains('面数')), isTrue);
    });

    test('未配置拼版引擎 → StateError', () async {
      final exporter = BookExporter(assets: assets, htmlEngine: _FakeHtmlEngine());
      await expectLater(
        exporter.exportImposed(songs: songs),
        throwsStateError,
      );
    });

    test('directPages 模式应走 exportLogical，直接拒绝', () async {
      final exporter = BookExporter(
        assets: assets,
        htmlEngine: _FakeHtmlEngine(),
        impositionEngine: _FakeImpositionEngine(),
      );
      await expectLater(
        exporter.exportImposed(
          songs: songs,
          imposition: ImpositionOptions.directPages(bleedMm: 3),
        ),
        throwsArgumentError,
      );
    });
  });
}
