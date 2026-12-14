// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// 把导出的 PDF 字节交给系统分享面板（移动端用 share_plus）。
typedef SharePdfCallback =
    Future<void> Function(String fileName, Uint8List bytes);

/// 默认实现：以内存文件形式分享 PDF。
Future<void> sharePdfWithSystem(String fileName, Uint8List bytes) async {
  final file = XFile.fromData(
    bytes,
    name: fileName,
    mimeType: 'application/pdf',
  );
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[file],
      fileNameOverrides: <String>[fileName],
      subject: 'Lyrics Book PDF',
    ),
  );
}
