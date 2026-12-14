// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

/// 桌面端 Chromium 内核浏览器的自动探测。
///
/// 探测顺序：用户自定义路径 → 环境变量（CHROME_EXECUTABLE / EDGE_EXECUTABLE）→
/// 平台默认安装位置（Edge → Chrome → Chromium → Brave）。
class BrowserLocator {
  const BrowserLocator._();

  /// 查找可用的浏览器可执行文件；找不到返回 null。
  ///
  /// 参数均可注入，便于单元测试在不同平台布局上验证探测逻辑。
  static String? locate({
    String? customPath,
    String? platformName,
    Map<String, String>? environment,
    bool Function(String path)? exists,
  }) {
    final env = environment ?? Platform.environment;
    final platform = platformName ?? Platform.operatingSystem;
    final existsFn = exists ?? (String path) => File(path).existsSync();

    final custom = customPath?.trim();
    if (custom != null && custom.isNotEmpty && existsFn(custom)) {
      return custom;
    }

    for (final envKey in const <String>[
      'CHROME_EXECUTABLE',
      'EDGE_EXECUTABLE',
    ]) {
      final fromEnv = env[envKey]?.trim();
      if (fromEnv != null && fromEnv.isNotEmpty && existsFn(fromEnv)) {
        return fromEnv;
      }
    }

    for (final candidate in candidatesFor(platform, env)) {
      if (existsFn(candidate)) return candidate;
    }
    return null;
  }

  /// 某平台的默认候选路径（按优先级排序）。
  static List<String> candidatesFor(
    String platform,
    Map<String, String> environment,
  ) {
    final env = environment;
    switch (platform) {
      case 'windows':
        final programFiles = env['PROGRAMFILES'] ?? r'C:\Program Files';
        final programFilesX86 =
            env['PROGRAMFILES(X86)'] ?? r'C:\Program Files (x86)';
        final localAppData = env['LOCALAPPDATA'] ?? '';
        return <String>[
          // Edge（Windows 10/11 自带）
          '$programFilesX86\\Microsoft\\Edge\\Application\\msedge.exe',
          '$programFiles\\Microsoft\\Edge\\Application\\msedge.exe',
          if (localAppData.isNotEmpty)
            '$localAppData\\Microsoft\\Edge\\Application\\msedge.exe',
          // Chrome
          '$programFiles\\Google\\Chrome\\Application\\chrome.exe',
          '$programFilesX86\\Google\\Chrome\\Application\\chrome.exe',
          if (localAppData.isNotEmpty)
            '$localAppData\\Google\\Chrome\\Application\\chrome.exe',
          // Chromium
          if (localAppData.isNotEmpty)
            '$localAppData\\Chromium\\Application\\chrome.exe',
          '$programFiles\\Chromium\\Application\\chrome.exe',
          '$programFilesX86\\Chromium\\Application\\chrome.exe',
          // Brave
          '$programFiles\\BraveSoftware\\Brave-Browser\\Application\\brave.exe',
          '$programFilesX86\\BraveSoftware\\Brave-Browser\\Application\\brave.exe',
        ];
      case 'macos':
        return const <String>[
          '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
          '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
          '/Applications/Chromium.app/Contents/MacOS/Chromium',
          '/Applications/Brave Browser.app/Contents/MacOS/Brave Browser',
        ];
      default: // linux
        return const <String>[
          '/usr/bin/google-chrome',
          '/usr/bin/google-chrome-stable',
          '/usr/bin/chromium',
          '/usr/bin/chromium-browser',
          '/snap/bin/chromium',
          '/usr/bin/microsoft-edge',
          '/usr/bin/microsoft-edge-stable',
          '/usr/bin/brave-browser',
        ];
    }
  }
}
