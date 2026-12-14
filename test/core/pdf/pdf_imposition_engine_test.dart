// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/book/book_asset_bundle.dart';
import 'package:lyrics_book/core/imposition/imposition_options.dart';
import 'package:lyrics_book/core/imposition/imposition_planner.dart';
import 'package:lyrics_book/core/pdf/pdf_imposition_engine.dart';
import 'package:lyrics_book/core/pdf/pdf_structure.dart';

import '../../support/flutter_js_bridge.dart';
import '../../support/minimal_pdf.dart';

void main() {
  final bridge = Platform.isWindows ? preloadQuickJsBridge() : null;
  final skipReason = !Platform.isWindows
      ? '仅 Windows 环境验证 QuickJS 桥接（dart test 动态库）'
      : (bridge == null ? '未找到 flutter_js 的 quickjs_c_bridge.dll' : null);

  test(
    'QuickJS + pdf-lib：4 页 A5 → 骑马钉 A4 2 面',
    () async {
      final engine = FlutterJsPdfImpositionEngine(
        assets: DirectoryAssetBundle('.'),
      );
      try {
        final source = buildMinimalPdf(4);
        final plan = ImpositionPlanner.plan(
          4,
          options: const ImpositionOptions(mode: BindingMode.saddleStitch),
        );
        final out = await engine.impose(sourcePdf: source, plan: plan);

        final summary = PdfStructureInspector.inspect(out);
        expect(summary.pageCount, 2);
        expect(summary.firstPageSize.widthMm, closeTo(297, 0.5));
        expect(summary.firstPageSize.heightMm, closeTo(210, 0.5));
        // 输出应为 PDF 文件头
        expect(latin1.decode(out.sublist(0, 5)), '%PDF-');
      } finally {
        engine.dispose();
      }
    },
    skip: skipReason,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'QuickJS + pdf-lib：长边翻转与分帖锁线（N=20,Q=16 → 5 张纸 10 面）',
    () async {
      final engine = FlutterJsPdfImpositionEngine(
        assets: DirectoryAssetBundle('.'),
      );
      try {
        final source = buildMinimalPdf(20);
        final plan = ImpositionPlanner.plan(
          20,
          options: const ImpositionOptions(
            mode: BindingMode.signatureBooklet,
            flipMode: FlipMode.longEdge,
            signaturePageCount: 16,
          ),
        );
        expect(plan.sheetCount, 5);
        expect(plan.sheets.length, 10);

        final out = await engine.impose(sourcePdf: source, plan: plan);
        final summary = PdfStructureInspector.inspect(out);
        expect(summary.pageCount, plan.sheets.length);
        expect(summary.firstPageSize.widthMm, closeTo(297, 0.5));
        expect(summary.firstPageSize.heightMm, closeTo(210, 0.5));
      } finally {
        engine.dispose();
      }
    },
    skip: skipReason,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'QuickJS + pdf-lib：非法源 PDF 抛出 PdfImpositionException',
    () async {
      final engine = FlutterJsPdfImpositionEngine(
        assets: DirectoryAssetBundle('.'),
      );
      try {
        final plan = ImpositionPlanner.plan(4);
        await expectLater(
          engine.impose(
            sourcePdf: Uint8List.fromList(utf8.encode('this is not a pdf')),
            plan: plan,
          ),
          throwsA(isA<PdfImpositionException>()),
        );
      } finally {
        engine.dispose();
      }
    },
    skip: skipReason,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
