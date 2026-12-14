// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

/// 生成一个合法的最小多页 PDF（空白页 + 空内容流），用于单元测试与探针。
///
/// 页面尺寸默认 A5 420×595pt，xref 偏移量按实际字节数计算。
/// 每页都带 `/Contents`（pdf-lib 的 embedPages 需要），内容流为空操作。
Uint8List buildMinimalPdf(
  int pageCount, {
  double widthPt = 420,
  double heightPt = 595,
}) {
  final contentBytes = 'BT ET';
  final firstPageObject = 4; // 1 catalog, 2 pages, 3 content stream
  final kids = List<String>.generate(
    pageCount,
    (i) => '${firstPageObject + i} 0 R',
  ).join(' ');
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [$kids] /Count $pageCount >>',
    '<< /Length ${contentBytes.length} >>\nstream\n$contentBytes\nendstream',
    for (var i = 0; i < pageCount; i++)
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $widthPt $heightPt] '
          '/Contents 3 0 R >>',
  ];

  final buffer = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(buffer.length);
    buffer.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final xrefStart = buffer.length;
  buffer.write('xref\n0 ${objects.length + 1}\n');
  buffer.write('0000000000 65535 f \n');
  for (final offset in offsets) {
    buffer.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  buffer
    ..write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n')
    ..write('startxref\n$xrefStart\n%%EOF\n');

  return Uint8List.fromList(latin1.encode(buffer.toString()));
}
