// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../pdf/html_to_pdf_engine.dart';
import 'browser_locator.dart';
import 'local_book_server.dart';

/// 无头浏览器导出失败。
class HeadlessPdfException implements Exception {
  HeadlessPdfException(this.message);

  final String message;

  @override
  String toString() => 'HeadlessPdfException: $message';
}

/// 桌面端阶段一引擎：本地 HTTP 服务 + Chromium 无头浏览器 + DevTools 协议打印。
///
/// 流程：
/// 1. 用 [LocalBookServer] 在 `127.0.0.1` 随机端口托管 HTML、字体与离线 JS；
/// 2. 启动浏览器 `--headless=new --remote-debugging-port=0`；
/// 3. 通过 CDP 导航到本地页面，轮询 `data-paged-done` / `data-paged-error`
///    等待 Paged.js 渲染完成（与页面脚本 `PAGED_RENDER_DONE` 同一信号源）；
/// 4. 收到完成信号后才调用 `Page.printToPDF`（`preferCSSPageSize`），拿到
///    与 DOM 页数一致的矢量 PDF；
/// 5. `finally` 中关闭连接、结束进程、释放端口并删除临时 profile。
///
/// 说明：未使用 `--virtual-time-budget` + `--print-to-pdf` 的组合，
/// 因为实测 Chromium 会在 Paged.js 异步分页完成前就落盘（少最后一页）；
/// CDP 方案能严格等到完成信号。
class DesktopHeadlessPdfEngine implements HtmlToPdfEngine {
  const DesktopHeadlessPdfEngine({
    this.browserPath,
    this.timeout = const Duration(seconds: 120),
    this.pollInterval = const Duration(milliseconds: 120),
  });

  /// 用户手动指定的浏览器路径；为空时自动探测。
  final String? browserPath;

  /// 整体超时（启动 + 导航 + 渲染 + 打印）。
  final Duration timeout;

  /// 轮询页面完成信号的间隔。
  final Duration pollInterval;

  @override
  Future<HtmlToPdfResult> render(HtmlToPdfRequest request) async {
    final browser = BrowserLocator.locate(customPath: browserPath);
    if (browser == null) {
      throw HeadlessPdfException(
        '未找到可用的 Chromium 内核浏览器（Edge / Chrome / Chromium / Brave）。'
        '可在设置中手动指定浏览器可执行文件路径。',
      );
    }

    final server = LocalBookServer(
      bundle: request.assets,
      html: request.html,
    );
    await server.start();

    Directory? tempDir;
    Process? process;
    _CdpConnection? cdp;
    final diagnostics = StringBuffer()..writeln('browser: $browser');

    try {
      tempDir = await Directory.systemTemp.createTemp('lyrics_book_pdf_');
      final profileDir = '${tempDir.path}${Platform.pathSeparator}profile';

      final args = <String>[
        '--headless=new',
        '--disable-gpu',
        // 注意：不要传 --no-pdf-header-footer，实测在 Edge 159 headless=new +
        // CDP 模式下会让渲染进程崩溃（Render process gone）。
        // 打印时通过 Page.printToPDF 的 displayHeaderFooter=false 控制页眉页脚。
        '--no-first-run',
        '--no-default-browser-check',
        '--disable-extensions',
        '--disable-background-networking',
        '--disable-component-update',
        '--disable-sync',
        '--disable-features=Translate,MediaRouter',
        '--metrics-recording-only',
        '--mute-audio',
        '--hide-scrollbars',
        '--remote-debugging-port=0',
        '--remote-allow-origins=*',
        '--user-data-dir=$profileDir',
        'about:blank',
      ];

      process = await Process.start(browser, args);

      final stdOutBuffer = StringBuffer();
      final stdErrBuffer = StringBuffer();
      final browserWsCompleter = Completer<String>();
      final devToolsPattern = RegExp(r'DevTools listening on (ws://\S+)');

      final outSub = process.stdout
          .transform(const Utf8Decoder(allowMalformed: true))
          .listen(stdOutBuffer.write);
      final errSub = process.stderr
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .listen((line) {
            stdErrBuffer.writeln(line);
            final match = devToolsPattern.firstMatch(line);
            if (match != null && !browserWsCompleter.isCompleted) {
              browserWsCompleter.complete(match.group(1)!);
            }
          });
      unawaited(outSub.asFuture<void>().catchError((Object _) {}));
      unawaited(errSub.asFuture<void>().catchError((Object _) {}));

      final String browserWsUrl;
      try {
        browserWsUrl = await browserWsCompleter.future.timeout(timeout);
      } on TimeoutException {
        throw HeadlessPdfException(
          '等待浏览器 DevTools 端点超时（${timeout.inSeconds}s）\n'
          '${_tail(stdErrBuffer.toString())}',
        );
      }

      cdp = await _CdpConnection.connect(browserWsUrl);

      // 新开空白标签页并 attach（flatten 模式用 sessionId 路由消息）。
      final created = await cdp.send('Target.createTarget', <String, Object?>{
        'url': 'about:blank',
      });
      final targetId = (created['targetId'] as String?)!;
      final attached = await cdp.send('Target.attachToTarget', <String, Object?>{
        'targetId': targetId,
        'flatten': true,
      });
      final sessionId = attached['sessionId'] as String;

      await cdp.send('Page.enable', null, sessionId);
      await cdp.send('Runtime.enable', null, sessionId);

      // 记录页面控制台日志，便于排查。
      cdp.onEvent = (event) {
        final method = event['method'] as String?;
        if (method == 'Runtime.consoleAPICalled') {
          final params = event['params'] as Map?;
          final args = (params?['args'] as List?) ?? const <Object?>[];
          final text = args
              .map((arg) {
                final map = arg as Map?;
                return map?['value'] ?? map?['description'] ?? '';
              })
              .join(' ');
          stdOutBuffer.writeln('console: $text');
        }
      };

      final navigate = await cdp.send('Page.navigate', <String, Object?>{
        'url': '${server.baseUrl}/',
      }, sessionId);
      if (navigate['errorText'] != null) {
        throw HeadlessPdfException(
          '页面加载失败: ${navigate['errorText']}',
        );
      }

      // 轮询页面完成信号（与 data-paged-done / PAGED_RENDER_DONE 同源）。
      final deadline = DateTime.now().add(timeout);
      var done = false;
      int? reportedPages;
      String? pageError;
      _RenderState lastState = const _RenderState();
      while (DateTime.now().isBefore(deadline)) {
        final state = await _pollRenderState(cdp, sessionId);
        lastState = state;
        if (state.error != null) {
          pageError = state.error;
          break;
        }
        if (state.done) {
          done = true;
          reportedPages = state.pages;
          break;
        }
        await Future<void>.delayed(pollInterval);
      }
      if (!done) {
        throw HeadlessPdfException(
          pageError == null
              ? '等待 Paged.js 渲染完成超时（${timeout.inSeconds}s）；'
                  'lastState=$lastState；'
                  'console=${_tail(stdOutBuffer.toString())}；'
                  'stderr=${_tail(stdErrBuffer.toString())}'
              : 'Paged.js 渲染失败: $pageError',
        );
      }

      final pdfResult = await cdp.send('Page.printToPDF', <String, Object?>{
        'printBackground': true,
        'preferCSSPageSize': true,
        'displayHeaderFooter': false,
        'scale': 1,
        'paperWidth': request.pageWidthMm / 25.4,
        'paperHeight': request.pageHeightMm / 25.4,
        'marginTop': 0,
        'marginBottom': 0,
        'marginLeft': 0,
        'marginRight': 0,
      }, sessionId);

      final data = pdfResult['data'] as String?;
      if (data == null || data.isEmpty) {
        throw HeadlessPdfException('Page.printToPDF 未返回数据');
      }
      final bytes = base64Decode(data);

      diagnostics
        ..writeln('pagedSignal: done=true reportedPages=$reportedPages')
        ..writeln('stdout/stderr tail:\n${_tail(stdErrBuffer.toString())}');
      if (stdOutBuffer.isNotEmpty) {
        diagnostics.writeln('console/stdout:\n${_tail(stdOutBuffer.toString())}');
      }

      return HtmlToPdfResult(
        pdfBytes: Uint8List.fromList(bytes),
        pagedSignalReceived: true,
        reportedPageCount: reportedPages,
        browserPath: browser,
        diagnostics: diagnostics.toString(),
      );
    } on TimeoutException catch (error) {
      throw HeadlessPdfException('导出超时: $error');
    } finally {
      try {
        await cdp?.close();
      } on Object {
        // ignore
      }
      final proc = process;
      if (proc != null) {
        try {
          proc.kill();
        } on Object {
          // ignore
        }
        try {
          await proc.exitCode.timeout(const Duration(seconds: 5));
        } on Object {
          // ignore
        }
      }
      await server.stop();
      final dir = tempDir;
      if (dir != null) {
        try {
          await dir.delete(recursive: true);
        } on FileSystemException {
          // Windows 上浏览器子进程可能仍短暂占用临时 profile，忽略清理失败。
        }
      }
    }
  }

  static Future<_RenderState> _pollRenderState(
    _CdpConnection cdp,
    String sessionId,
  ) async {
    const expression =
        'JSON.stringify({done: document.documentElement.getAttribute("data-paged-done"),'
        'pages: document.documentElement.getAttribute("data-paged-pages"),'
        'error: document.documentElement.getAttribute("data-paged-error"),'
        'readyState: document.readyState,'
        'paged: typeof window.PagedPolyfill,'
        'url: location.href})';
    final response = await cdp.send('Runtime.evaluate', <String, Object?>{
      'expression': expression,
      'returnByValue': true,
    }, sessionId);
    // send 已经解包了 CDP 消息的 result：这里 response['result'] 是远端对象本身。
    final remote = response['result'];
    if (remote is! Map) return const _RenderState();
    final value = remote['value'];
    if (value is! String) return const _RenderState();
    try {
      final decoded = jsonDecode(value) as Map<String, dynamic>;
      return _RenderState(
        done: decoded['done'] == '1',
        pages: int.tryParse('${decoded['pages']}'),
        error: decoded['error'] as String?,
        readyState: decoded['readyState'] as String?,
        pagedType: decoded['paged'] as String?,
        url: decoded['url'] as String?,
      );
    } on Object {
      return const _RenderState();
    }
  }

  static String _tail(String text, {int max = 4000}) {
    final trimmed = text.trim();
    if (trimmed.length <= max) return trimmed;
    return trimmed.substring(trimmed.length - max);
  }
}

class _RenderState {
  const _RenderState({
    this.done = false,
    this.pages,
    this.error,
    this.readyState,
    this.pagedType,
    this.url,
  });

  final bool done;
  final int? pages;
  final String? error;
  final String? readyState;
  final String? pagedType;
  final String? url;

  @override
  String toString() =>
      'done=$done pages=$pages error=$error readyState=$readyState '
      'paged=$pagedType url=$url';
}

/// 极简 Chrome DevTools Protocol 客户端（浏览器级 WebSocket + flatten session）。
class _CdpConnection {
  _CdpConnection._(this._socket) {
    _subscription = _socket.listen(
      _onMessage,
      onDone: _onDone,
      onError: (Object error) => _onDone(),
    );
  }

  final WebSocket _socket;
  late final StreamSubscription<dynamic> _subscription;

  int _nextId = 0;
  final Map<int, Completer<Map<String, dynamic>>> _pending = {};
  Map<String, dynamic>? _lastError;
  void Function(Map<String, dynamic> event)? onEvent;

  static Future<_CdpConnection> connect(String wsUrl) async {
    final socket = await WebSocket.connect(wsUrl);
    return _CdpConnection._(socket);
  }

  Future<Map<String, dynamic>> send(
    String method,
    Map<String, Object?>? params, [
    String? sessionId,
  ]) {
    final id = ++_nextId;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    final message = <String, Object?>{
      'id': id,
      'method': method,
      'params': ?params,
      'sessionId': ?sessionId,
    };
    _socket.add(jsonEncode(message));
    return completer.future.timeout(
      const Duration(seconds: 90),
      onTimeout: () {
        _pending.remove(id);
        throw TimeoutException('CDP 调用超时: $method');
      },
    );
  }

  void _onMessage(dynamic data) {
    if (data is! String) return;
    final Map<String, dynamic> message;
    try {
      message = jsonDecode(data) as Map<String, dynamic>;
    } on Object {
      return;
    }
    final id = message['id'];
    if (id is int) {
      final completer = _pending.remove(id);
      if (completer == null || completer.isCompleted) return;
      final error = message['error'];
      if (error != null) {
        completer.completeError(StateError('CDP error: $error'));
        return;
      }
      final result = message['result'];
      completer.complete(
        result is Map<String, dynamic> ? result : <String, dynamic>{},
      );
      return;
    }
    onEvent?.call(message);
  }

  void _onDone() {
    _lastError = <String, dynamic>{'closed': true};
    for (final completer in _pending.values) {
      if (!completer.isCompleted) {
        completer.completeError(
          StateError('CDP 连接已关闭 $_lastError'),
        );
      }
    }
    _pending.clear();
  }

  Future<void> close() async {
    await _subscription.cancel();
    await _socket.close();
  }
}
