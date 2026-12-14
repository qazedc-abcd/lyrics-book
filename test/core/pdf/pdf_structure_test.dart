// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/pdf/pdf_structure.dart';

import '../../support/minimal_pdf.dart';

/// 构造一个“对象都放在压缩对象流里”的 PDF（pdf-lib 默认的输出形态）。
Uint8List _buildObjectStreamPdf() {
  final pages = '<< /Type /Pages /Kids [4 0 R 5 0 R] /Count 2 >>';
  final page1 =
      '<< /Type /Page /Parent 3 0 R /MediaBox [0 0 420 595] /Contents 7 0 R >>';
  final page2 =
      '<< /Type /Page /Parent 3 0 R /MediaBox [0 0 420 595] /Contents 7 0 R >>';
  final body = '$pages $page1 $page2';
  final offset4 = pages.length + 1;
  final offset5 = offset4 + page1.length + 1;
  final header = '3 0 4 $offset4 5 $offset5 ';
  final first = header.length;
  final streamRaw = utf8.encode(header + body);
  final compressed = ZLibCodec().encode(streamRaw);

  final prefix = latin1.encode(
    '%PDF-1.5\n'
    '1 0 obj << /Type /Catalog /Pages 3 0 R >> endobj\n'
    '6 0 obj << /Type /ObjStm /N 3 /First $first /Filter /FlateDecode '
    '/Length ${compressed.length} >>\nstream\n',
  );
  final suffix = latin1.encode(
    '\nendstream\nendobj\n'
    '7 0 obj << /Length 0 >> stream\n\nendstream endobj\n'
    'trailer << /Root 1 0 R >>\n%%EOF\n',
  );
  final out = BytesBuilder()
    ..add(prefix)
    ..add(compressed)
    ..add(suffix);
  return out.toBytes();
}

void main() {
  group('PdfStructureInspector', () {
    test('未压缩 PDF：页数与 MediaBox', () {
      final summary = PdfStructureInspector.inspect(buildMinimalPdf(4));
      expect(summary.pageCount, 4);
      expect(summary.pages.length, 4);
      expect(summary.firstPageSize.widthPt, 420);
      expect(summary.firstPageSize.heightPt, 595);
      expect(summary.firstPageSize.widthMm, closeTo(148.17, 0.1));
      expect(summary.firstPageSize.heightMm, closeTo(209.9, 0.1));
      expect(summary.uniformPageSize, isNotNull);
    });

    test('不同页面尺寸时 uniformPageSize 为 null', () {
      final mixed = BytesBuilder()
        ..add(buildMinimalPdf(1))
        ..add(
          latin1.encode(
            '\n9 0 obj << /Type /Page /Parent 2 0 R '
            '/MediaBox [0 0 841.89 595.28] >> endobj\n',
          ),
        );
      final summary = PdfStructureInspector.inspect(mixed.toBytes());
      expect(summary.uniformPageSize, isNull);
      expect(summary.pages.length, greaterThanOrEqualTo(2));
    });

    test('压缩对象流（ObjStm + FlateDecode）也能解析', () {
      final summary = PdfStructureInspector.inspect(_buildObjectStreamPdf());
      expect(summary.pageCount, 2);
      expect(summary.pages.length, 2);
      expect(summary.firstPageSize.widthPt, 420);
      expect(summary.firstPageSize.heightPt, 595);
    });

    test('空数据抛 FormatException', () {
      expect(
        () => PdfStructureInspector.inspect(Uint8List(0)),
        throwsFormatException,
      );
    });

    test('非 PDF 数据抛 FormatException', () {
      expect(
        () => PdfStructureInspector.inspect(
          Uint8List.fromList(utf8.encode('not a pdf at all')),
        ),
        throwsFormatException,
      );
    });

    test('PdfPageSizePt 换算与字符串', () {
      const size = PdfPageSizePt(841.89, 595.28);
      expect(size.widthMm, closeTo(297.0, 0.05));
      expect(size.heightMm, closeTo(210.0, 0.05));
      expect(size.toString(), contains('297.0×210.0mm'));
    });
  });
}
