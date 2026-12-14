// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/book/book_asset_bundle.dart';
import 'package:lyrics_book/core/export/book_exporter.dart';
import 'package:lyrics_book/core/imposition/imposition_plan.dart';
import 'package:lyrics_book/core/lrc/lrc_parser.dart';
import 'package:lyrics_book/core/models/song_lyrics.dart';
import 'package:lyrics_book/core/pdf/html_to_pdf_engine.dart';
import 'package:lyrics_book/core/pdf/method_channel_html_to_pdf_engine.dart';
import 'package:lyrics_book/core/pdf/pdf_imposition_engine.dart';
import 'package:lyrics_book/core/pdf/pdf_structure.dart';

import '../../fixtures/lrc_fixtures.dart';
import '../../support/minimal_pdf.dart';

const MethodChannel _channel = MethodChannel(
  MethodChannelHtmlToPdfEngine.channelName,
);

/// 从本机 HTTP 服务读取字节（测试内验证 LocalBookServer 确实在托管页面）。
Future<({int status, List<int> bytes})> _httpGet(Uri uri) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(uri);
    final response = await request.close();
    final bytes = await response.fold<List<int>>(
      <int>[],
      (acc, chunk) => acc..addAll(chunk),
    );
    return (status: response.statusCode, bytes: bytes);
  } finally {
    client.close(force: true);
  }
}

class _EmptyBundle extends BookAssetBundle {
  const _EmptyBundle();

  @override
  Future<Uint8List?> load(String key) async => null;
}

/// 阶段二替身：按方案面数产出同样尺寸的空白 PDF，不调用 JS 运行时。
class _IdentityImpositionEngine implements PdfImpositionEngine {
  int imposeCalls = 0;

  @override
  Future<Uint8List> impose({
    required Uint8List sourcePdf,
    required ImpositionPlan plan,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    imposeCalls++;
    return buildMinimalPdf(
      plan.sheets.length,
      widthPt: plan.sheetWidthMm / 25.4 * 72,
      heightPt: plan.sheetHeightMm / 25.4 * 72,
    );
  }

  @override
  void dispose() {}
}

HtmlToPdfRequest _request({BookAssetBundle assets = const _EmptyBundle()}) =>
    HtmlToPdfRequest(
      html: '<!DOCTYPE html><html><body>test</body></html>',
      pageWidthMm: 148,
      pageHeightMm: 210,
      assets: assets,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(_channel, null);
    HttpOverrides.global = null;
  });

  setUp(() {
    // flutter_test 默认用假的 HttpClient（所有请求返回 400）；这里需要真实访问 LocalBookServer
    HttpOverrides.global = null;
  });

  test('阶段一 MethodChannel：托管 HTML/资源、接收 /__book/done、返回 PDF', () async {
    const html = '<!DOCTYPE html><html><body>歌词本桥接测试</body></html>';
    final bundle = MemoryAssetBundle(<String, List<int>>{
      'assets/js/impose.js': utf8.encode('// test asset'),
      'assets/fonts/test.ttf': <int>[1, 2, 3, 4],
    });
    Uri? capturedUrl;

    messenger.setMockMethodCallHandler(_channel, (MethodCall call) async {
      expect(call.method, MethodChannelHtmlToPdfEngine.methodRender);
      final args = Map<String, Object?>.from(call.arguments as Map);
      final url = Uri.parse(args['url']! as String);
      capturedUrl = url;
      expect(url.host, '127.0.0.1');
      expect(url.port, greaterThan(0));
      expect(args['pageWidthMm'], 148.0);
      expect(args['pageHeightMm'], 210.0);
      expect(args['timeoutMs'], 120000);

      // 原生 WebView 会加载这个地址：验证 Dart 侧服务器确实在托管 HTML 与离线资源
      final page = await _httpGet(url);
      expect(page.status, 200);
      expect(utf8.decode(page.bytes), html);
      final asset = await _httpGet(url.resolve('/assets/js/impose.js'));
      expect(asset.status, 200);
      expect(utf8.decode(asset.bytes), '// test asset');

      // 模拟页面脚本 fetch('/__book/done?pages=3')
      final done = await _httpGet(url.resolve('/__book/done?pages=3'));
      expect(done.status, 200);
      return buildMinimalPdf(3);
    });

    final engine = MethodChannelHtmlToPdfEngine();
    final result = await engine.render(
      HtmlToPdfRequest(
        html: html,
        pageWidthMm: 148,
        pageHeightMm: 210,
        assets: bundle,
      ),
    );

    final summary = PdfStructureInspector.inspect(result.pdfBytes);
    expect(summary.pageCount, 3);
    expect(result.pagedSignalReceived, isTrue);
    expect(result.reportedPageCount, 3);
    expect(result.diagnostics, contains('localServer'));

    // 服务器端口在 render 结束后立即释放
    await expectLater(
      _httpGet(capturedUrl!),
      throwsA(isA<SocketException>()),
    );
  });

  test('原生返回空字节时抛出错误', () async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      await _httpGet(Uri.parse((call.arguments as Map)['url'] as String));
      return Uint8List(0);
    });
    await expectLater(
      MethodChannelHtmlToPdfEngine().render(_request()),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('没有返回 PDF 数据'),
        ),
      ),
    );
  });

  test('原生 PlatformException 转为带原因的 StateError', () async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      await _httpGet(Uri.parse((call.arguments as Map)['url'] as String));
      throw PlatformException(code: 'PDF_RENDER_FAILED', message: '渲染超时');
    });
    await expectLater(
      MethodChannelHtmlToPdfEngine().render(_request()),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('渲染超时'),
        ),
      ),
    );
  });

  test('未注册原生桥接时给出明确错误', () async {
    // 不设置 mock handler：invokeMethod 抛 MissingPluginException
    await expectLater(
      MethodChannelHtmlToPdfEngine().render(_request()),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('未注册'),
        ),
      ),
    );
  });

  test('没有 /__book/done 回调时 pagedSignalReceived 为 false，仍返回 PDF', () async {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final url = Uri.parse((call.arguments as Map)['url'] as String);
      await _httpGet(url);
      return buildMinimalPdf(2);
    });
    final engine = MethodChannelHtmlToPdfEngine();
    final result = await engine.render(_request());
    expect(result.pagedSignalReceived, isFalse);
    expect(result.reportedPageCount, isNull);
    expect(result.pdfBytes, isNotEmpty);
  });

  test('BookExporter 走 MethodChannel 引擎导出逻辑 PDF 与拼版', () async {
    final song = LrcParser().parse(LrcFixtures.xiadengma, fileName: '下等马.lrc');
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final url = Uri.parse((call.arguments as Map)['url'] as String);
      await _httpGet(url);
      await _httpGet(url.resolve('/__book/done?pages=4'));
      return buildMinimalPdf(4);
    });
    final imposition = _IdentityImpositionEngine();
    final exporter = BookExporter(
      assets: const _EmptyBundle(),
      htmlEngine: MethodChannelHtmlToPdfEngine(),
      impositionEngine: imposition,
    );

    final result = await exporter.exportLogical(songs: <SongLyrics>[song]);
    expect(result.logicalPageCount, 4);
    expect(result.renderResult?.pagedSignalReceived, isTrue);
    expect(result.warnings, isEmpty);

    final imposed = await exporter.exportImposed(songs: <SongLyrics>[song]);
    expect(imposition.imposeCalls, 1);
    expect(imposed.plan, isNotNull);
    expect(imposed.plan!.logicalPageCount, 4);
    expect(imposed.plan!.paddedPageCount, 4);
    expect(imposed.finalSummary.pageCount, imposed.plan!.sheets.length);
    expect(imposed.warnings, isEmpty);
  });
}
