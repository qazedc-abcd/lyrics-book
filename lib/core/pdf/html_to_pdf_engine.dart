// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:typed_data';

import '../book/book_asset_bundle.dart';

/// 阶段一（HTML → 逻辑单页 PDF）的输入。
class HtmlToPdfRequest {
  const HtmlToPdfRequest({
    required this.html,
    required this.pageWidthMm,
    required this.pageHeightMm,
    required this.assets,
    this.documentTitle,
  });

  /// 完整 HTML 文档（含 `@page` 尺寸与 Paged.js 启动脚本）。
  final String html;

  /// 目标逻辑页尺寸（用于校验输出，HTML 的 `@page size` 应与之一致）。
  final double pageWidthMm;
  final double pageHeightMm;

  /// HTML 中引用的离线资源（字体 / JS）。
  final BookAssetBundle assets;

  final String? documentTitle;
}

/// 阶段一输出。
class HtmlToPdfResult {
  const HtmlToPdfResult({
    required this.pdfBytes,
    required this.pagedSignalReceived,
    this.reportedPageCount,
    this.browserPath,
    this.diagnostics = '',
  });

  /// 逻辑单页矢量 PDF。
  final Uint8List pdfBytes;

  /// 是否收到了页面发出的 Paged 渲染完成回调（`PAGED_RENDER_DONE`）。
  final bool pagedSignalReceived;

  /// 页面自报的 `.pagedjs_page` 数量（用于和 PDF 页数交叉校验）。
  final int? reportedPageCount;

  final String? browserPath;

  /// 浏览器输出诊断（出错时便于排查）。
  final String diagnostics;
}

/// 阶段一引擎接口：HTML 字符串 + 目标逻辑页尺寸 → 矢量 PDF。
abstract class HtmlToPdfEngine {
  Future<HtmlToPdfResult> render(HtmlToPdfRequest request);
}
