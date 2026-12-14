// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import '../../core/book/book_asset_bundle.dart';
import '../../core/book/book_layout_options.dart';
import '../../core/book/html_book_template.dart';
import '../../core/book/root_bundle_asset_bundle.dart';
import '../../core/export/local_book_server.dart';
import '../../core/models/song_lyrics.dart';
import 'platform_launcher.dart';

/// “在系统浏览器中预览完整 HTML”的能力抽象。
abstract class HtmlPreviewService {
  bool get isRunning;

  String? get url;

  Future<String> start({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
  });

  Future<void> stop();
}

/// 复用 Phase 2 的 [LocalBookServer]：本机随机端口托管 HTML、字体与离线 JS，
/// 再用系统浏览器打开（避免 file:// CORS 导致字体加载失败）。
class LocalHtmlPreviewService implements HtmlPreviewService {
  LocalHtmlPreviewService({
    BookAssetBundle? assets,
    PlatformLauncher? launcher,
  }) : assets = assets ?? const RootBundleAssetBundle(),
       launcher = launcher ?? const SystemPlatformLauncher();

  final BookAssetBundle assets;
  final PlatformLauncher launcher;

  LocalBookServer? _server;
  String? _url;

  @override
  bool get isRunning => _server != null;

  @override
  String? get url => _url;

  @override
  Future<String> start({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
  }) async {
    await stop();
    final html = HtmlBookTemplate(
      options: layout,
    ).build(songs: songs, assetBaseUrl: '');
    final server = LocalBookServer(bundle: assets, html: html);
    await server.start();
    _server = server;
    _url = server.baseUrl;
    try {
      await launcher.openUrl(server.baseUrl);
    } on Object {
      await stop();
      rethrow;
    }
    return server.baseUrl;
  }

  @override
  Future<void> stop() async {
    final server = _server;
    _server = null;
    _url = null;
    await server?.stop();
  }
}
