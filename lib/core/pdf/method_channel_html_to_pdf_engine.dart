// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';

import 'package:flutter/services.dart';

import '../export/local_book_server.dart';
import 'html_to_pdf_engine.dart';

/// 移动端阶段一引擎：Dart 侧起 [LocalBookServer]，通过统一 MethodChannel
/// `lyrics_book/html_to_pdf` 调用原生 WebView 渲染并导出矢量 PDF。
///
/// 页面脚本仍会向 `/__book/done` 回调页数；Dart 在原生返回后读取该回调，
/// 用于校验 Paged.js 是否真的完成（原生端同时通过 DOM 属性等待完成）。
class MethodChannelHtmlToPdfEngine implements HtmlToPdfEngine {
  MethodChannelHtmlToPdfEngine({
    MethodChannel? channel,
    this.timeout = const Duration(seconds: 120),
  }) : _channel = channel ?? const MethodChannel(channelName);

  /// 统一通道名（Android / iOS 原生侧注册同名 MethodChannel）。
  static const String channelName = 'lyrics_book/html_to_pdf';

  /// 原生渲染方法名。
  static const String methodRender = 'renderHtmlToPdf';

  final MethodChannel _channel;
  final Duration timeout;

  @override
  Future<HtmlToPdfResult> render(HtmlToPdfRequest request) async {
    final server = LocalBookServer(bundle: request.assets, html: request.html);
    await server.start();
    final diagnostics = StringBuffer()..writeln('localServer: ${server.baseUrl}/');
    try {
      final Uint8List? bytes;
      try {
        bytes = await _channel.invokeMethod<Uint8List>(
          methodRender,
          <String, Object?>{
            'url': '${server.baseUrl}/',
            'pageWidthMm': request.pageWidthMm,
            'pageHeightMm': request.pageHeightMm,
            'timeoutMs': timeout.inMilliseconds,
          },
        );
      } on PlatformException catch (error) {
        throw StateError(
          '原生 PDF 导出失败: ${error.message ?? error.code}',
        );
      } on MissingPluginException {
        throw StateError('当前平台未注册 $channelName 原生桥接');
      }

      if (bytes == null || bytes.isEmpty) {
        throw StateError('原生桥接没有返回 PDF 数据');
      }
      diagnostics.writeln('nativeBytes: ${bytes.length}');

      // 页面加载完成后会 fetch('/__book/done?pages=N')，原生返回时通常已经到达。
      final callback = await server.waitForCallback(const Duration(seconds: 2));
      if (callback != null) {
        diagnostics.writeln(
          'pagedCallback: success=${callback.success} '
          'pages=${callback.pageCount} error=${callback.error}',
        );
      } else {
        diagnostics.writeln('pagedCallback: <none>');
      }

      return HtmlToPdfResult(
        pdfBytes: bytes,
        pagedSignalReceived: callback?.success ?? false,
        reportedPageCount: callback?.pageCount,
        diagnostics: diagnostics.toString(),
      );
    } finally {
      await server.stop();
    }
  }
}
