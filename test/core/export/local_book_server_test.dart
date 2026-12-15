// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/book/book_asset_bundle.dart';
import 'package:lyrics_book/core/export/local_book_server.dart';

Future<(int, String?, String)> _get(Uri uri) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(uri);
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    return (
      response.statusCode,
      response.headers.contentType?.mimeType,
      body,
    );
  } finally {
    client.close(force: true);
  }
}

void main() {
  late LocalBookServer server;
  late MemoryAssetBundle bundle;
  const html = '<!DOCTYPE html><html><body>歌词本</body></html>';

  setUp(() async {
    bundle = MemoryAssetBundle(<String, List<int>>{
      'assets/js/paged.polyfill.js': utf8.encode('console.log("paged");'),
      'assets/css/site.css': utf8.encode('body {}'),
      'assets/fonts/LXGWNeoXiHei.ttf': <int>[0, 1, 2, 3, 0xAB, 0xCD],
    });
    server = LocalBookServer(bundle: bundle, html: html);
    await server.start();
  });

  tearDown(() async {
    await server.stop();
  });

  group('LocalBookServer', () {
    test('只监听 127.0.0.1 的随机端口', () {
      expect(server.isRunning, isTrue);
      expect(server.port, isNotNull);
      expect(server.port, greaterThan(0));
      expect(server.baseUrl, startsWith('http://127.0.0.1:'));
      expect(server.rootUri.toString(), '${server.baseUrl}/');
    });

    test('根路径返回 HTML', () async {
      final (status, mime, body) = await _get(Uri.parse('${server.baseUrl}/'));
      expect(status, 200);
      expect(mime, 'text/html');
      expect(body, html);
    });

    test('JS 资源返回 application/javascript', () async {
      final (status, mime, body) = await _get(
        Uri.parse('${server.baseUrl}/assets/js/paged.polyfill.js'),
      );
      expect(status, 200);
      expect(mime, 'application/javascript');
      expect(body, contains('paged'));
    });

    test('CSS 资源返回 text/css', () async {
      final (status, mime, _) = await _get(
        Uri.parse('${server.baseUrl}/assets/css/site.css'),
      );
      expect(status, 200);
      expect(mime, 'text/css');
    });

    test('字体以二进制原样返回', () async {
      final client = HttpClient();
      try {
        final request = await client.getUrl(
          Uri.parse('${server.baseUrl}/assets/fonts/LXGWNeoXiHei.ttf'),
        );
        final response = await request.close();
        final bytes = await response.fold<List<int>>(
          <int>[],
          (acc, chunk) => acc..addAll(chunk),
        );
        expect(response.statusCode, 200);
        expect(response.headers.contentType?.mimeType, 'font/ttf');
        expect(bytes, <int>[0, 1, 2, 3, 0xAB, 0xCD]);
      } finally {
        client.close(force: true);
      }
    });

    test('未知资源 404，未知路径 404', () async {
      final missing = await _get(
        Uri.parse('${server.baseUrl}/assets/js/nope.js'),
      );
      expect(missing.$1, 404);
      final other = await _get(Uri.parse('${server.baseUrl}/unknown'));
      expect(other.$1, 404);
    });

    test('路径穿越不会被解析到 assets 之外', () async {
      final (status, _, body) = await _get(
        Uri.parse('${server.baseUrl}/assets/../../etc/passwd'),
      );
      // Uri 规范化后落到 /etc/passwd → 404；即便原样送达也会因 key 校验返回 404
      expect(status, 404);
      expect(body, isNot(contains('root:')));
    });

    test('渲染完成回调记录页数', () async {
      final (status, _, _) = await _get(
        Uri.parse('${server.baseUrl}/__book/done?pages=7'),
      );
      expect(status, 200);
      final cb = await server.waitForCallback(const Duration(seconds: 1));
      expect(cb, isNotNull);
      expect(cb!.success, isTrue);
      expect(cb.pageCount, 7);
      expect(server.callback?.pageCount, 7);
    });

    test('等待回调支持先等待后触发', () async {
      final waiting = server.waitForCallback(const Duration(seconds: 2));
      await _get(Uri.parse('${server.baseUrl}/__book/done?pages=3'));
      final cb = await waiting;
      expect(cb?.success, isTrue);
      expect(cb?.pageCount, 3);
    });

    test('渲染失败回调携带错误信息', () async {
      await _get(
        Uri.parse(
          '${server.baseUrl}/__book/failed?message=${Uri.encodeQueryComponent('字体加载失败')}',
        ),
      );
      final cb = await server.waitForCallback(const Duration(seconds: 1));
      expect(cb?.success, isFalse);
      expect(cb?.error, '字体加载失败');
    });

    test('超时没有回调时返回 null', () async {
      final cb = await server.waitForCallback(const Duration(milliseconds: 150));
      expect(cb, isNull);
    });

    test('stop 之后端口释放', () async {
      final port = server.port!;
      await server.stop();
      expect(server.isRunning, isFalse);
      await expectLater(
        _get(Uri.parse('http://127.0.0.1:$port/')),
        throwsA(isA<SocketException>()),
      );
    });
  });

  group('BookAssetBundle', () {
    test('MemoryAssetBundle 缺失资源返回 null', () async {
      expect(await bundle.load('assets/missing'), isNull);
      expect(await bundle.loadString('assets/css/site.css'), 'body {}');
      await expectLater(
        bundle.loadString('assets/missing'),
        throwsStateError,
      );
    });

    test('DirectoryAssetBundle 阻断路径穿越与非规范 key', () async {
      final dir = DirectoryAssetBundle('.');
      expect(await dir.load('../pubspec.yaml'), isNull);
      expect(await dir.load('/etc/passwd'), isNull);
      expect(await dir.load('${'..'}/pubspec.yaml'), isNull);
      expect(await dir.load('assets/js/missing.js'), isNull);
    });

    test('DirectoryAssetBundle 读取项目离线资源', () async {
      final dir = DirectoryAssetBundle('.');
      final paged = await dir.load('assets/js/paged.polyfill.js');
      expect(paged, isNotNull);
      expect(paged!.length, greaterThan(100000));
      final impose = await dir.loadString('assets/js/impose.js');
      expect(impose, contains('imposePdfBase64'));
      final pdfLib = await dir.load('assets/js/pdf-lib.min.js');
      expect(pdfLib, isNotNull);

      final ipaFont = await dir.load('assets/fonts/ipaexg.ttf');
      expect(ipaFont, isNotNull);
      expect(ipaFont!.length, greaterThan(1000000));
      // TrueType SFNT 头 0x00010000
      expect(ipaFont.sublist(0, 4), <int>[0x00, 0x01, 0x00, 0x00]);
    });

    test('LocalBookServer 可托管原始授权字体 /assets/fonts/ipaexg.ttf', () async {
      final ipaBundle = MemoryAssetBundle(<String, List<int>>{
        'assets/fonts/ipaexg.ttf': <int>[0x00, 0x01, 0x00, 0x00, 0x12, 0x34],
      });
      final ipaServer = LocalBookServer(bundle: ipaBundle, html: html);
      await ipaServer.start();
      try {
        final client = HttpClient();
        try {
          final req = await client.getUrl(
            Uri.parse('${ipaServer.baseUrl}/assets/fonts/ipaexg.ttf'),
          );
          final resp = await req.close();
          final bytes = await resp.expand((chunk) => chunk).toList();
          expect(resp.statusCode, HttpStatus.ok);
          expect(resp.headers.contentType?.mimeType, 'font/ttf');
          expect(bytes, <int>[0x00, 0x01, 0x00, 0x00, 0x12, 0x34]);
        } finally {
          client.close(force: true);
        }
      } finally {
        await ipaServer.stop();
      }
    });

    test('CompositeAssetBundle 按顺序回退', () async {
      final composite = CompositeAssetBundle(<BookAssetBundle>[
        MemoryAssetBundle(<String, List<int>>{'a': <int>[1]}),
        MemoryAssetBundle(<String, List<int>>{'a': <int>[2], 'b': <int>[3]}),
      ]);
      expect(await composite.load('a'), <int>[1]);
      expect(await composite.load('b'), <int>[3]);
      expect(await composite.load('c'), isNull);
    });
  });
}
