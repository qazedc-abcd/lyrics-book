// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import '../../core/book/book_asset_bundle.dart';
import '../../core/book/book_layout_options.dart';
import '../../core/book/root_bundle_asset_bundle.dart';
import '../../core/export/book_exporter.dart';
import '../../core/export/headless_pdf_engine.dart';
import '../../core/imposition/imposition_options.dart';
import '../../core/models/song_lyrics.dart';
import '../../core/pdf/html_to_pdf_engine.dart';
import '../../core/pdf/method_channel_html_to_pdf_engine.dart';
import '../../core/pdf/pdf_imposition_engine.dart';
import '../platform.dart';

/// 平台导出桥接的抽象：桌面端走无头浏览器，移动端走原生 WebView，
/// 阶段二统一用 flutter_js + pdf-lib 矢量拼版。
abstract class BookExportBridge {
  bool get isSupported;

  Future<BookExportResult> exportLogical({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
  });

  Future<BookExportResult> exportImposed({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required ImpositionOptions imposition,
  });

  Future<BookExportResult> exportDirectPages({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required double bleedMm,
    required bool cornerCropMarks,
  });

  void dispose();
}

BookExporter _createExporter({
  required BookAssetBundle assets,
  required HtmlToPdfEngine htmlEngine,
  required PdfImpositionEngine? Function() impositionEngineProvider,
}) {
  return BookExporter(
    assets: assets,
    htmlEngine: htmlEngine,
    impositionEngine: impositionEngineProvider(),
  );
}

/// 桌面端（Windows / Linux）：无头浏览器导出 + flutter_js 拼版。
class DesktopBookExportBridge implements BookExportBridge {
  DesktopBookExportBridge({
    BookAssetBundle? assets,
    String? Function()? browserPathProvider,
    Duration timeout = const Duration(seconds: 240),
  }) : assets = assets ?? const RootBundleAssetBundle(),
       _browserPathProvider = browserPathProvider,
       _timeout = timeout;

  final BookAssetBundle assets;
  final String? Function()? _browserPathProvider;
  final Duration _timeout;

  FlutterJsPdfImpositionEngine? _impositionEngine;

  BookExporter _exporter() => _createExporter(
    assets: assets,
    htmlEngine: DesktopHeadlessPdfEngine(
      browserPath: _browserPathProvider?.call(),
      timeout: _timeout,
    ),
    impositionEngineProvider: () =>
        _impositionEngine ??= FlutterJsPdfImpositionEngine(assets: assets),
  );

  @override
  bool get isSupported => true;

  @override
  Future<BookExportResult> exportLogical({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
  }) => _exporter().exportLogical(songs: songs, layout: layout);

  @override
  Future<BookExportResult> exportImposed({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required ImpositionOptions imposition,
  }) => _exporter().exportImposed(
    songs: songs,
    layout: layout,
    imposition: imposition,
  );

  @override
  Future<BookExportResult> exportDirectPages({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required double bleedMm,
    required bool cornerCropMarks,
  }) => _exporter().exportDirectPages(
    songs: songs,
    layout: layout,
    bleedMm: bleedMm,
    cornerCropMarks: cornerCropMarks,
  );

  @override
  void dispose() {
    _impositionEngine?.dispose();
    _impositionEngine = null;
  }
}

/// 移动端（Android / iOS）：阶段一由原生 WebView 导出逻辑单页 PDF，
/// 阶段二与桌面端一致用 flutter_js + 离线 pdf-lib 拼版。
class MobileBookExportBridge implements BookExportBridge {
  MobileBookExportBridge({
    BookAssetBundle? assets,
    HtmlToPdfEngine? htmlEngine,
    PdfImpositionEngine? impositionEngine,
  }) : assets = assets ?? const RootBundleAssetBundle(),
       htmlEngine = htmlEngine ?? MethodChannelHtmlToPdfEngine(),
       _impositionEngine = impositionEngine;

  final BookAssetBundle assets;
  final HtmlToPdfEngine htmlEngine;
  PdfImpositionEngine? _impositionEngine;

  BookExporter _exporter() => _createExporter(
    assets: assets,
    htmlEngine: htmlEngine,
    impositionEngineProvider: () =>
        _impositionEngine ??= FlutterJsPdfImpositionEngine(assets: assets),
  );

  @override
  bool get isSupported => true;

  @override
  Future<BookExportResult> exportLogical({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
  }) => _exporter().exportLogical(songs: songs, layout: layout);

  @override
  Future<BookExportResult> exportImposed({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required ImpositionOptions imposition,
  }) => _exporter().exportImposed(
    songs: songs,
    layout: layout,
    imposition: imposition,
  );

  @override
  Future<BookExportResult> exportDirectPages({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required double bleedMm,
    required bool cornerCropMarks,
  }) => _exporter().exportDirectPages(
    songs: songs,
    layout: layout,
    bleedMm: bleedMm,
    cornerCropMarks: cornerCropMarks,
  );

  @override
  void dispose() {
    _impositionEngine?.dispose();
    _impositionEngine = null;
  }
}

/// 占位桥接：用于不受支持的平台或测试。
class PlaceholderExportBridge implements BookExportBridge {
  const PlaceholderExportBridge(this.reason);

  final String reason;

  @override
  bool get isSupported => false;

  Future<Never> _reject() => Future<Never>.error(UnsupportedError(reason));

  @override
  Future<BookExportResult> exportLogical({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
  }) => _reject();

  @override
  Future<BookExportResult> exportImposed({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required ImpositionOptions imposition,
  }) => _reject();

  @override
  Future<BookExportResult> exportDirectPages({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required double bleedMm,
    required bool cornerCropMarks,
  }) => _reject();

  @override
  void dispose() {}
}

/// 按当前运行平台选择导出桥接。
BookExportBridge defaultBookExportBridge({
  String? Function()? browserPathProvider,
}) {
  if (isMobilePlatform) {
    return MobileBookExportBridge();
  }
  return DesktopBookExportBridge(browserPathProvider: browserPathProvider);
}
