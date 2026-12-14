// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_js/flutter_js.dart';

import '../book/book_asset_bundle.dart';
import '../imposition/imposition_plan.dart';

/// 矢量拼版失败。
class PdfImpositionException implements Exception {
  PdfImpositionException(this.message);

  final String message;

  @override
  String toString() => 'PdfImpositionException: $message';
}

/// 阶段二执行层接口：逻辑单页 PDF + 拼版方案 → 拼版 PDF。
abstract class PdfImpositionEngine {
  Future<Uint8List> impose({
    required Uint8List sourcePdf,
    required ImpositionPlan plan,
    Duration timeout,
  });

  void dispose();
}

/// 阶段二执行层：flutter_js（Android/Windows/Linux 用 QuickJS，iOS/macOS 用
/// JavaScriptCore）+ 离线 pdf-lib 拼版。
///
/// 依次加载 `assets/js/pdf-lib.min.js` 与 `assets/js/impose.js`，把阶段一的
/// 逻辑单页 PDF 与 [ImpositionPlan] 的 JSON 交给 `imposePdfBase64()`：
/// * 传参走 `globalThis.__LB_SRC` / `globalThis.__LB_PLAN`，避免把超大 Base64
///   字符串直接拼进 JS 表达式；
/// * 异步 Promise 用 `evaluateAsync` + `handlePromise` 驱动 QuickJS 事件循环；
/// * 编解码全部使用纯 Dart 的 `dart:convert`（`base64Encode` / `base64Decode`），
///   JS 侧使用 impose.js 自带的 Base64 实现，不依赖 QuickJS 缺失的 `atob/btoa`；
/// * 180° 旋转锚点修正保留在 impose.js 中（按 SPEC 契约）。
class FlutterJsPdfImpositionEngine implements PdfImpositionEngine {
  FlutterJsPdfImpositionEngine({
    required this.assets,
    this.stackSize = 8 * 1024 * 1024,
  });

  final BookAssetBundle assets;

  /// QuickJS 栈大小（字节）。pdf-lib 解析大 PDF 时默认 1MB 偏小。
  final int stackSize;

  /// 替换 pdf-lib 内部 hn() 的全局兼容实现：
  /// base64 解码（纯 JS 查表，不依赖 atob）→ pako.inflate → 二进制字符串。
  static const String _hnShimScript = '''
(function () {
  var CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  var TABLE = {};
  for (var i = 0; i < CHARS.length; i++) { TABLE[CHARS.charAt(i)] = i; }
  globalThis.__LB_HN = function (t) {
    var a = 0.75 * t.length;
    var c1 = t.charAt(t.length - 1);
    var c2 = t.charAt(t.length - 2);
    if (c1 === '=') { a--; if (c2 === '=') { a--; } }
    var outLen = Math.floor(a);
    var bytes = new Uint8Array(outLen);
    var l = 0;
    for (var e = 0; e < t.length; e += 4) {
      var n = TABLE[t.charAt(e)] || 0;
      var r = TABLE[t.charAt(e + 1)] || 0;
      var i2 = TABLE[t.charAt(e + 2)] || 0;
      var o = TABLE[t.charAt(e + 3)] || 0;
      if (l < outLen) bytes[l++] = (n << 2) | (r >> 4);
      if (l < outLen) bytes[l++] = ((r & 15) << 4) | (i2 >> 2);
      if (l < outLen) bytes[l++] = ((i2 & 3) << 6) | (o & 63);
    }
    var inflated = globalThis.pako.inflate(bytes);
    var s = '';
    for (var k = 0; k < inflated.length; k++) { s += String.fromCharCode(inflated[k]); }
    return s;
  };
})();
''';

  JavascriptRuntime? _runtime;
  Future<void>? _initialization;

  /// 懒加载 JS 运行时与两份离线脚本（只需初始化一次）。
  Future<JavascriptRuntime> _ensureRuntime() async {
    final existing = _runtime;
    if (existing != null) return existing;
    final pending = _initialization ??= _initialize();
    await pending;
    return _runtime!;
  }

  Future<void> _initialize() async {
    final pako = await assets.loadString('assets/js/pako.min.js');
    final pdfLib = await assets.loadString('assets/js/pdf-lib.min.js');
    final impose = await assets.loadString('assets/js/impose.js');

    // 按平台自动选择运行时：Android / Windows / Linux 用 QuickJS，iOS / macOS 用 JavaScriptCore。
    final runtime = getJavascriptRuntime(
      xhr: false,
      extraArgs: <String, dynamic>{'stackSize': stackSize},
    );
    // UMD 包装会用 self / window 作为全局对象兜底。
    runtime.evaluate(
      'if (typeof globalThis.self === "undefined") { globalThis.self = globalThis; }'
      'if (typeof globalThis.window === "undefined") { globalThis.window = globalThis; }'
      '1;',
    );

    // QuickJS 兼容性处理：flutter_js 自带的旧版 QuickJS 在 pdf-lib 内联的
    // 标准字体数据解压路径（base64 解码 + 内联 pako）上会抛
    // "out-of-bound numeric index"。这里先加载独立的 pako 1.0.11（同一份
    // MIT 代码，QuickJS 下实测可用），并用全局函数 __LB_HN 替换 pdf-lib 的
    // 内部 hn()（base64 解码 → inflate → 字符串）。
    // 不改动仓库中的 pdf-lib.min.js 原文；替换前先校验起止标记唯一。
    final pakoLoad = runtime.evaluate(pako, sourceUrl: 'pako.min.js');
    if (pakoLoad.isError) {
      runtime.dispose();
      throw PdfImpositionException('加载 pako.min.js 失败: ${pakoLoad.stringResult}');
    }
    runtime.evaluate(_hnShimScript);
    final shimProbe = runtime.evaluate('typeof globalThis.__LB_HN');
    if (shimProbe.stringResult.trim() != 'function') {
      runtime.dispose();
      throw PdfImpositionException('__LB_HN 初始化失败');
    }

    const startMarker = 'hn=function(t){';
    const endMarker = ',un={Courier:';
    final start = pdfLib.indexOf(startMarker);
    final end = start < 0 ? -1 : pdfLib.indexOf(endMarker, start);
    final hasSingleStart =
        start >= 0 && pdfLib.indexOf(startMarker, start + 1) < 0;
    if (!hasSingleStart || end < 0) {
      runtime.dispose();
      throw PdfImpositionException(
        'pdf-lib.min.js 结构与预期不符：找不到唯一的 hn=function(t){ 定义',
      );
    }
    final patchedPdfLib =
        '${pdfLib.substring(0, start)}hn=globalThis.__LB_HN'
        '${pdfLib.substring(end)}';

    final libResult = runtime.evaluate(patchedPdfLib, sourceUrl: 'pdf-lib.min.js');
    if (libResult.isError) {
      runtime.dispose();
      throw PdfImpositionException(
        '加载 pdf-lib.min.js 失败: ${libResult.stringResult}',
      );
    }
    final imposeResult = runtime.evaluate(impose, sourceUrl: 'impose.js');
    if (imposeResult.isError) {
      runtime.dispose();
      throw PdfImpositionException(
        '加载 impose.js 失败: ${imposeResult.stringResult}',
      );
    }
    final probe = runtime.evaluate(
      'typeof (globalThis.PDFLib && globalThis.PDFLib.PDFDocument) + ":" + '
      'typeof globalThis.imposePdfBase64',
    );
    if (probe.stringResult.trim() != 'function:function') {
      runtime.dispose();
      throw PdfImpositionException(
        '拼版脚本初始化异常，期望 function:function，实际 ${probe.stringResult}',
      );
    }
    _runtime = runtime;
  }

  /// 把阶段一 PDF 按 [plan] 矢量拼版，返回新的 PDF 字节。
  @override
  Future<Uint8List> impose({
    required Uint8List sourcePdf,
    required ImpositionPlan plan,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    final runtime = await _ensureRuntime();

    final sourceBase64 = base64Encode(sourcePdf);
    final planJson = jsonEncode(plan.toJson());

    final setup = runtime.evaluate(
      'globalThis.__LB_SRC = ${jsonEncode(sourceBase64)}; '
      'globalThis.__LB_PLAN = ${jsonEncode(planJson)}; 1;',
    );
    if (setup.isError) {
      throw PdfImpositionException('注入拼版参数失败: ${setup.stringResult}');
    }

    JsEvalResult result;
    try {
      final evaluated = await runtime.evaluateAsync(
        'imposePdfBase64(globalThis.__LB_SRC, globalThis.__LB_PLAN)',
      );
      result = await runtime.handlePromise(evaluated, timeout: timeout);
    } on TimeoutException {
      throw PdfImpositionException('拼版超时（${timeout.inSeconds}s）');
    } on Object catch (error) {
      throw PdfImpositionException('拼版执行失败: $error');
    } finally {
      runtime.evaluate(
        'globalThis.__LB_SRC = null; globalThis.__LB_PLAN = null; 1;',
      );
    }

    if (result.isError) {
      throw PdfImpositionException('拼版执行失败: ${result.stringResult}');
    }

    final text = result.stringResult.trim();
    if (text.isEmpty ||
        text.startsWith('[object') ||
        text.startsWith('Error') ||
        text.startsWith('TypeError')) {
      throw PdfImpositionException('拼版返回异常: ${result.stringResult}');
    }
    try {
      return base64Decode(text);
    } on FormatException catch (error) {
      throw PdfImpositionException('拼版结果不是有效 Base64: $error');
    }
  }

  /// 释放 QuickJS 运行时。
  @override
  void dispose() {
    _runtime?.dispose();
    _runtime = null;
    _initialization = null;
  }
}
