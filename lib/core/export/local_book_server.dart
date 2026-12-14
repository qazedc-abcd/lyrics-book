// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../book/book_asset_bundle.dart';
import '../book/html_book_template.dart';

/// 来自页面的渲染完成 / 失败回调。
class BookRenderCallback {
  const BookRenderCallback({
    required this.success,
    required this.receivedAt,
    this.pageCount,
    this.error,
  });

  final bool success;
  final DateTime receivedAt;

  /// 页面自报的 `.pagedjs_page` 数量。
  final int? pageCount;

  /// 失败原因（页面 `data-paged-error`）。
  final String? error;
}

/// 桌面端本地资源服务器。
///
/// 监听 `127.0.0.1` 的随机端口，托管：
/// * `/`              —— 本次导出的 HTML 文档；
/// * `/assets/...`    —— 字体与离线 JS（paged.polyfill.js / pdf-lib.min.js / impose.js）；
/// * `/__book/done`   —— 页面渲染完成回调（Paged.js preview 完成）；
/// * `/__book/failed` —— 页面渲染失败回调。
///
/// 使用 HTTP 而非 `file://`，避免 Chromium 对本地文件的 CORS 限制导致字体加载失败。
class LocalBookServer {
  LocalBookServer({required this.bundle, required this.html});

  final BookAssetBundle bundle;
  final String html;

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _subscription;
  BookRenderCallback? _callback;
  final Completer<BookRenderCallback> _callbackCompleter =
      Completer<BookRenderCallback>();

  /// 启动服务，返回站点根地址（形如 `http://127.0.0.1:54321`）。
  Future<Uri> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    _subscription = server.listen(
      _handle,
      onError: (Object error) {
        // 单个连接异常不影响整体服务（例如浏览器提前关闭连接）。
      },
    );
    return rootUri;
  }

  bool get isRunning => _server != null;

  int? get port => _server?.port;

  Uri get rootUri => Uri.parse('http://127.0.0.1:$port/');

  /// 资源前缀（无尾斜杠），用于生成 HTML 中的资源地址。
  String get baseUrl => 'http://127.0.0.1:$port';

  /// 最近收到的页面回调。
  BookRenderCallback? get callback => _callback;

  /// 等待页面渲染回调；超时返回 null。
  Future<BookRenderCallback?> waitForCallback(Duration timeout) async {
    if (_callback != null) return _callback;
    try {
      return await _callbackCompleter.future.timeout(timeout);
    } on TimeoutException {
      return null;
    }
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final path = request.uri.path;
      if (path == '/') {
        await _sendBytes(
          request,
          const Utf8Encoder().convert(html),
          'text/html; charset=utf-8',
        );
        return;
      }
      if (path == BookRenderSignal.donePath) {
        _record(
          BookRenderCallback(
            success: true,
            receivedAt: DateTime.now(),
            pageCount: int.tryParse(request.uri.queryParameters['pages'] ?? ''),
          ),
        );
        await _sendBytes(request, const <int>[], 'text/plain; charset=utf-8');
        return;
      }
      if (path == BookRenderSignal.failedPath) {
        _record(
          BookRenderCallback(
            success: false,
            receivedAt: DateTime.now(),
            error: request.uri.queryParameters['message'],
          ),
        );
        await _sendBytes(request, const <int>[], 'text/plain; charset=utf-8');
        return;
      }
      if (path.startsWith('/assets/')) {
        final key = path.substring(1); // 去掉前导 '/'，得到打包路径
        final data = await bundle.load(key);
        if (data == null) {
          await _sendNotFound(request);
          return;
        }
        await _sendBytes(request, data, _contentTypeFor(key));
        return;
      }
      await _sendNotFound(request);
    } on Object {
      // 客户端断开、写失败等：静默结束，不拖垮服务。
      try {
        await request.response.close();
      } on Object {
        // ignore
      }
    }
  }

  void _record(BookRenderCallback callback) {
    if (_callback != null) return;
    _callback = callback;
    if (!_callbackCompleter.isCompleted) {
      _callbackCompleter.complete(callback);
    }
  }

  Future<void> _sendBytes(
    HttpRequest request,
    List<int> bytes,
    String contentType,
  ) async {
    final response = request.response;
    response.statusCode = HttpStatus.ok;
    response.headers.set(HttpHeaders.contentTypeHeader, contentType);
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    response.headers.set(HttpHeaders.contentLengthHeader, bytes.length);
    response.add(bytes);
    await response.close();
  }

  Future<void> _sendNotFound(HttpRequest request) async {
    final response = request.response;
    response.statusCode = HttpStatus.notFound;
    response.headers.set(HttpHeaders.contentTypeHeader, 'text/plain; charset=utf-8');
    response.write('Not Found');
    await response.close();
  }

  static String _contentTypeFor(String key) {
    final lower = key.toLowerCase();
    if (lower.endsWith('.js')) return 'application/javascript; charset=utf-8';
    if (lower.endsWith('.css')) return 'text/css; charset=utf-8';
    if (lower.endsWith('.html')) return 'text/html; charset=utf-8';
    if (lower.endsWith('.json')) return 'application/json; charset=utf-8';
    if (lower.endsWith('.ttf')) return 'font/ttf';
    if (lower.endsWith('.otf')) return 'font/otf';
    if (lower.endsWith('.woff')) return 'font/woff';
    if (lower.endsWith('.woff2')) return 'font/woff2';
    return 'application/octet-stream';
  }

  /// 释放端口与监听。可重复调用。
  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    final server = _server;
    _server = null;
    if (server != null) {
      await server.close(force: true);
    }
  }
}
