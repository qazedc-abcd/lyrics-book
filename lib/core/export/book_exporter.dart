// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:typed_data';

import '../book/book_asset_bundle.dart';
import '../book/book_layout_options.dart';
import '../book/html_book_template.dart';
import '../imposition/imposition_options.dart';
import '../imposition/imposition_plan.dart';
import '../imposition/imposition_planner.dart';
import '../models/song_lyrics.dart';
import '../pdf/html_to_pdf_engine.dart';
import '../pdf/pdf_imposition_engine.dart';
import '../pdf/pdf_structure.dart';
import 'headless_pdf_engine.dart';

/// 一次歌词本导出（直出或拼版）的结果。
class BookExportResult {
  const BookExportResult({
    required this.finalPdfBytes,
    required this.logicalPdfBytes,
    required this.logicalPageCount,
    required this.logicalSummary,
    required this.finalSummary,
    required this.html,
    this.renderResult,
    this.plan,
    this.warnings = const <String>[],
  });

  /// 最终输出 PDF（直出模式 = 逻辑单页 PDF；拼版模式 = 拼版后 PDF）。
  final Uint8List finalPdfBytes;

  /// 阶段一产出的逻辑单页 PDF（始终保留，便于对照与排查）。
  final Uint8List logicalPdfBytes;

  /// 逻辑总页数 N（拼版前）。
  final int logicalPageCount;

  final PdfDocumentSummary logicalSummary;
  final PdfDocumentSummary finalSummary;

  /// 渲染所用的完整 HTML。
  final String html;

  final HtmlToPdfResult? renderResult;

  /// 拼版方案；直出模式为 null。
  final ImpositionPlan? plan;

  final List<String> warnings;
}

/// 两阶段导出编排：HTML 模板 → 阶段一（无头浏览器）→ 阶段二（可选拼版）。
class BookExporter {
  BookExporter({
    required this.assets,
    HtmlToPdfEngine? htmlEngine,
    this.impositionEngine,
  }) : htmlEngine = htmlEngine ?? DesktopHeadlessPdfEngine();

  final BookAssetBundle assets;
  final HtmlToPdfEngine htmlEngine;
  final PdfImpositionEngine? impositionEngine;

  /// 逻辑尺寸与目标页尺寸的允许偏差（pt）。浏览器会把 mm 取整到整数 pt。
  static const double pageSizeTolerancePt = 2.0;

  /// 阶段一：生成 HTML 并导出逻辑单页 PDF（A5 直出单页模式）。
  Future<BookExportResult> exportLogical({
    required List<SongLyrics> songs,
    BookLayoutOptions layout = const BookLayoutOptions(),
  }) async {
    _validateInputs(songs, layout);
    final template = HtmlBookTemplate(options: layout);
    final html = template.build(songs: songs, assetBaseUrl: '');

    final render = await htmlEngine.render(
      HtmlToPdfRequest(
        html: html,
        pageWidthMm: layout.pageWidthMm,
        pageHeightMm: layout.pageHeightMm,
        assets: assets,
        documentTitle: layout.documentTitle,
      ),
    );
    final summary = PdfStructureInspector.inspect(render.pdfBytes);
    final warnings = <String>[];

    if (!render.pagedSignalReceived) {
      warnings.add('未收到 Paged.js 渲染完成回调（PAGED_RENDER_DONE），请检查页面脚本与控制台日志');
    }
    if (render.reportedPageCount != null &&
        render.reportedPageCount != summary.pageCount) {
      warnings.add(
        '页面自报页数 ${render.reportedPageCount} 与 PDF 实际页数 ${summary.pageCount} 不一致',
      );
    }
    if (summary.pageCount < 1) {
      warnings.add('输出的 PDF 没有任何页面');
    }

    final expectedWidthPt = layout.pageWidthMm / 25.4 * 72;
    final expectedHeightPt = layout.pageHeightMm / 25.4 * 72;
    final size = summary.uniformPageSize;
    if (size == null) {
      warnings.add('PDF 各页尺寸不一致: ${summary.pages.map((p) => p.toString()).toSet()}');
    } else if ((size.widthPt - expectedWidthPt).abs() > pageSizeTolerancePt ||
        (size.heightPt - expectedHeightPt).abs() > pageSizeTolerancePt) {
      warnings.add(
        'PDF 页面尺寸 ${size.toString()} 与期望 '
        '${layout.pageWidthMm}×${layout.pageHeightMm}mm 不一致',
      );
    }

    return BookExportResult(
      finalPdfBytes: render.pdfBytes,
      logicalPdfBytes: render.pdfBytes,
      logicalPageCount: summary.pageCount,
      logicalSummary: summary,
      finalSummary: summary,
      html: html,
      renderResult: render,
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  /// 两阶段：导出逻辑 PDF 后按 [imposition] 拼版并输出最终 PDF。
  Future<BookExportResult> exportImposed({
    required List<SongLyrics> songs,
    BookLayoutOptions layout = const BookLayoutOptions(),
    ImpositionOptions imposition = const ImpositionOptions(),
  }) async {
    if (imposition.mode == BindingMode.directPages) {
      throw ArgumentError(
        'directPages 模式属于直出单页，请使用 exportLogical 并配置出血/角线',
      );
    }
    final engine = impositionEngine;
    if (engine == null) {
      throw StateError('未配置 pdf 拼版引擎（PdfImpositionEngine）');
    }

    final logical = await exportLogical(songs: songs, layout: layout);
    final plan = ImpositionPlanner.plan(
      logical.logicalPageCount,
      options: imposition,
    );
    final imposedBytes = await engine.impose(
      sourcePdf: logical.logicalPdfBytes,
      plan: plan,
    );
    final summary = PdfStructureInspector.inspect(imposedBytes);

    final warnings = <String>[...logical.warnings];
    if (summary.pageCount != plan.sheets.length) {
      warnings.add(
        '拼版 PDF 页数 ${summary.pageCount} 与方案面数 ${plan.sheets.length} 不一致',
      );
    }
    final expectedWidthPt = plan.sheetWidthMm / 25.4 * 72;
    final expectedHeightPt = plan.sheetHeightMm / 25.4 * 72;
    final size = summary.uniformPageSize;
    if (size == null) {
      warnings.add('拼版 PDF 各页尺寸不一致');
    } else if ((size.widthPt - expectedWidthPt).abs() > pageSizeTolerancePt ||
        (size.heightPt - expectedHeightPt).abs() > pageSizeTolerancePt) {
      warnings.add(
        '拼版 PDF 页面尺寸 ${size.toString()} 与期望 '
        '${plan.sheetWidthMm}×${plan.sheetHeightMm}mm 不一致',
      );
    }

    return BookExportResult(
      finalPdfBytes: imposedBytes,
      logicalPdfBytes: logical.logicalPdfBytes,
      logicalPageCount: logical.logicalPageCount,
      logicalSummary: logical.logicalSummary,
      finalSummary: summary,
      html: logical.html,
      renderResult: logical.renderResult,
      plan: plan,
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  /// 厂印直出单页：逻辑顺序 1..N；[bleedMm] > 0 时每页放进带出血的
  /// 单槽位纸张并可选绘制四角裁切角线（走阶段二执行层做矢量平移）。
  Future<BookExportResult> exportDirectPages({
    required List<SongLyrics> songs,
    BookLayoutOptions layout = const BookLayoutOptions(),
    double bleedMm = 0,
    bool cornerCropMarks = false,
  }) async {
    final logical = await exportLogical(songs: songs, layout: layout);
    if (bleedMm <= 0) return logical;
    final engine = impositionEngine;
    if (engine == null) {
      throw StateError('未配置 pdf 拼版引擎（PdfImpositionEngine）');
    }
    final plan = ImpositionPlanner.plan(
      logical.logicalPageCount,
      options: ImpositionOptions.directPages(
        pageWidthMm: layout.pageWidthMm,
        pageHeightMm: layout.pageHeightMm,
        bleedMm: bleedMm,
        cornerCropMarks: cornerCropMarks,
      ),
    );
    final bytes = await engine.impose(
      sourcePdf: logical.logicalPdfBytes,
      plan: plan,
    );
    final summary = PdfStructureInspector.inspect(bytes);
    final warnings = <String>[...logical.warnings];
    if (summary.pageCount != logical.logicalPageCount) {
      warnings.add(
        '直出 PDF 页数 ${summary.pageCount} 与逻辑页数 ${logical.logicalPageCount} 不一致',
      );
    }
    final expectedWidthPt = (layout.pageWidthMm + bleedMm * 2) / 25.4 * 72;
    final expectedHeightPt = (layout.pageHeightMm + bleedMm * 2) / 25.4 * 72;
    final size = summary.uniformPageSize;
    if (size == null) {
      warnings.add('直出 PDF 各页尺寸不一致');
    } else if ((size.widthPt - expectedWidthPt).abs() > pageSizeTolerancePt ||
        (size.heightPt - expectedHeightPt).abs() > pageSizeTolerancePt) {
      warnings.add(
        '直出 PDF 页面尺寸 ${size.toString()} 与期望 '
        '${layout.pageWidthMm + bleedMm * 2}×${layout.pageHeightMm + bleedMm * 2}mm 不一致',
      );
    }

    return BookExportResult(
      finalPdfBytes: bytes,
      logicalPdfBytes: logical.logicalPdfBytes,
      logicalPageCount: logical.logicalPageCount,
      logicalSummary: logical.logicalSummary,
      finalSummary: summary,
      html: logical.html,
      renderResult: logical.renderResult,
      plan: plan,
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  static void _validateInputs(
    List<SongLyrics> songs,
    BookLayoutOptions layout,
  ) {
    if (songs.isEmpty) {
      throw ArgumentError.value(songs, 'songs', '没有可导出的歌曲');
    }
    if (layout.columns < 1 || layout.columns > 2) {
      throw ArgumentError.value(layout.columns, 'columns', '栏数只能是 1 或 2');
    }
    if (layout.pageWidthMm <= 0 || layout.pageHeightMm <= 0) {
      throw ArgumentError('页面尺寸必须为正数');
    }
  }
}
