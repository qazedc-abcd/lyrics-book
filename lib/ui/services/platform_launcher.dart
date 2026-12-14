// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

import 'package:url_launcher/url_launcher.dart';

/// 打开外部地址 / 目录的平台动作（可注入，便于测试）。
abstract class PlatformLauncher {
  Future<void> openUrl(String url);

  Future<void> openDirectory(String path);
}

/// 真实系统实现：浏览器用 url_launcher，目录用系统文件管理器。
class SystemPlatformLauncher implements PlatformLauncher {
  const SystemPlatformLauncher();

  @override
  Future<void> openUrl(String url) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened) {
      throw StateError('系统浏览器未接受打开请求');
    }
  }

  @override
  Future<void> openDirectory(String path) async {
    if (Platform.isWindows) {
      await Process.start('explorer', <String>[path]);
      return;
    }
    if (Platform.isMacOS) {
      await Process.start('open', <String>[path]);
      return;
    }
    if (Platform.isLinux) {
      await Process.start('xdg-open', <String>[path]);
      return;
    }
    throw UnsupportedError('当前平台未提供目录打开入口');
  }
}
