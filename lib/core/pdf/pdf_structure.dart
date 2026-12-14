// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

/// 单页尺寸（PDF 点，1pt = 1/72 inch）。
class PdfPageSizePt {
  const PdfPageSizePt(this.widthPt, this.heightPt);

  final double widthPt;
  final double heightPt;

  double get widthMm => widthPt / 72 * 25.4;

  double get heightMm => heightPt / 72 * 25.4;

  @override
  String toString() =>
      '${widthPt.toStringAsFixed(2)}×${heightPt.toStringAsFixed(2)}pt '
      '(${widthMm.toStringAsFixed(1)}×${heightMm.toStringAsFixed(1)}mm)';
}

/// PDF 结构摘要（页数 + 每页 MediaBox）。
class PdfDocumentSummary {
  const PdfDocumentSummary({required this.pageCount, required this.pages});

  final int pageCount;
  final List<PdfPageSizePt> pages;

  PdfPageSizePt get firstPageSize => pages.first;

  /// 所有页面尺寸一致时返回该尺寸，否则返回 null。
  PdfPageSizePt? get uniformPageSize {
    if (pages.isEmpty) return null;
    final first = pages.first;
    for (final page in pages.skip(1)) {
      if ((page.widthPt - first.widthPt).abs() > 0.01 ||
          (page.heightPt - first.heightPt).abs() > 0.01) {
        return null;
      }
    }
    return first;
  }
}

/// 轻量 PDF 结构读取器（纯 Dart，不依赖 PDF 库）。
///
/// 只服务于本应用自检与测试：读取 `/Type /Pages` 的 `/Count` 与各页
/// `/MediaBox`（或页树继承的 MediaBox）。对象存放在压缩对象流
/// （`/Type /ObjStm`，pdf-lib 默认输出格式）时会先用 `ZLibCodec` 解压后
/// 再扫描；对其它未压缩对象同样直接扫描。
class PdfStructureInspector {
  const PdfStructureInspector._();

  static final RegExp _objStm = RegExp(r'/Type\s*/ObjStm');
  static final RegExp _streamLength = RegExp(r'/Length\s+(\d+)');

  static final RegExp _pagesCount = RegExp(
    r'/Type\s*/Pages\b[\s\S]{0,400}?/Count\s+(\d+)',
  );

  static final RegExp _pagesCountAlt = RegExp(
    r'/Count\s+(\d+)[\s\S]{0,400}?/Type\s*/Pages\b',
  );

  static final RegExp _pageObject = RegExp(r'/Type\s*/Page\b(?!s)');

  static final RegExp _mediaBox = RegExp(
    r'/MediaBox\s*\[\s*(-?[\d.]+)\s+(-?[\d.]+)\s+(-?[\d.]+)\s+(-?[\d.]+)\s*\]',
  );

  static PdfDocumentSummary inspect(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw FormatException('PDF 为空');
    }
    // latin1 保证 1 字符 = 1 字节，便于正则扫描对象字典。
    final rawText = latin1.decode(bytes, allowInvalid: true);
    final text = _withDecompressedObjectStreams(bytes, rawText);

    final counts = <int>[];
    for (final match in _pagesCount.allMatches(text)) {
      counts.add(int.parse(match.group(1)!));
    }
    for (final match in _pagesCountAlt.allMatches(text)) {
      counts.add(int.parse(match.group(1)!));
    }

    final pageObjects = _pageObject.allMatches(text).length;
    final pageCount = counts.isNotEmpty
        ? counts.reduce((a, b) => a > b ? a : b)
        : pageObjects;
    if (pageCount <= 0) {
      throw FormatException('无法从 PDF 中识别页数');
    }

    final boxes = <PdfPageSizePt>[];
    for (final match in _mediaBox.allMatches(text)) {
      final x0 = double.parse(match.group(1)!);
      final y0 = double.parse(match.group(2)!);
      final x1 = double.parse(match.group(3)!);
      final y1 = double.parse(match.group(4)!);
      boxes.add(PdfPageSizePt((x1 - x0).abs(), (y1 - y0).abs()));
    }
    if (boxes.isEmpty) {
      throw FormatException('无法从 PDF 中读取 MediaBox');
    }

    return PdfDocumentSummary(pageCount: pageCount, pages: boxes);
  }

  /// 若 PDF 使用压缩对象流，解压每个 `/ObjStm` 并拼接进可扫描文本。
  static String _withDecompressedObjectStreams(Uint8List bytes, String raw) {
    if (_pageObject.hasMatch(raw) &&
        raw.contains('/MediaBox') &&
        (_pagesCount.hasMatch(raw) || _pagesCountAlt.hasMatch(raw))) {
      return raw;
    }
    final buffer = StringBuffer(raw);
    var found = 0;
    for (final match in _objStm.allMatches(raw)) {
      final dictStart = raw.lastIndexOf('<<', match.start);
      final streamIndex = raw.indexOf('stream', match.end);
      if (dictStart < 0 || streamIndex < 0) continue;
      final dict = raw.substring(dictStart, streamIndex);
      final lengthMatch = _streamLength.firstMatch(dict);
      if (lengthMatch == null) continue;
      final length = int.parse(lengthMatch.group(1)!);
      var dataStart = streamIndex + 'stream'.length;
      if (dataStart < raw.length && raw.codeUnitAt(dataStart) == 0x0D) {
        dataStart++;
      }
      if (dataStart < raw.length && raw.codeUnitAt(dataStart) == 0x0A) {
        dataStart++;
      }
      if (dataStart + length > bytes.length) continue;
      try {
        final decoded = ZLibCodec().decode(
          Uint8List.sublistView(bytes, dataStart, dataStart + length),
        );
        buffer
          ..write('\n')
          ..write(latin1.decode(decoded, allowInvalid: true));
        found++;
      } on Object {
        // 非 FlateDecode 或损坏的对象流：跳过，继续扫描其它对象流。
      }
    }
    if (found == 0 && !_pagesCount.hasMatch(raw) && !_pagesCountAlt.hasMatch(raw)) {
      return raw;
    }
    return buffer.toString();
  }
}
