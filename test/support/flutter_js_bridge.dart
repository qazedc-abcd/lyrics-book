// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

/// 在 `flutter test` 环境下预加载 flutter_js 自带的 QuickJS 桥接库。
///
/// flutter_js 在 Windows 上用 `DynamicLibrary.open('quickjs_c_bridge.dll')
/// 按名称加载；测试进程不会像打包后的应用那样把插件 DLL 放到可执行文件旁，
/// 所以这里先按绝对路径打开一次，后续同名加载会复用已载入模块。
/// 返回 null 表示当前平台不支持或找不到库（调用方应跳过相关测试）。
String? preloadQuickJsBridge() {
  if (!Platform.isWindows) return null;

  final candidates = <String>[];

  // 1) 通过 .dart_tool/package_config.json 定位 flutter_js 包根目录。
  final packageConfig = File('.dart_tool/package_config.json');
  if (packageConfig.existsSync()) {
    try {
      final data =
          jsonDecode(packageConfig.readAsStringSync()) as Map<String, dynamic>;
      final packages = data['packages'];
      if (packages is List) {
        for (final entry in packages) {
          if (entry is Map && entry['name'] == 'flutter_js') {
            final rootUri = entry['rootUri'] as String?;
            if (rootUri != null) {
              final root = packageConfig.absolute.uri.resolve(rootUri);
              candidates.add(
                '${root.toFilePath()}${Platform.pathSeparator}windows'
                '${Platform.pathSeparator}shared${Platform.pathSeparator}'
                'quickjs_c_bridge.dll',
              );
            }
          }
        }
      }
    } on Object {
      // ignore malformed config
    }
  }

  // 2) 常见 PUB_CACHE 位置兜底。
  final pubCacheCandidates = <String>[
    if (Platform.environment['PUB_CACHE'] != null)
      Platform.environment['PUB_CACHE']!,
    if (Platform.environment['LOCALAPPDATA'] != null)
      '${Platform.environment['LOCALAPPDATA']}${Platform.pathSeparator}Pub'
      '${Platform.pathSeparator}Cache',
    if (Platform.environment['APPDATA'] != null)
      '${Platform.environment['APPDATA']}${Platform.pathSeparator}Pub'
      '${Platform.pathSeparator}Cache',
  ];
  for (final cache in pubCacheCandidates) {
    final hosted = Directory(
      '$cache${Platform.pathSeparator}hosted${Platform.pathSeparator}pub.dev',
    );
    if (!hosted.existsSync()) continue;
    for (final entity in hosted.listSync()) {
      if (entity is Directory &&
          entity.path
              .replaceAll('\\', '/')
              .split('/')
              .last
              .startsWith('flutter_js-')) {
        candidates.add(
          '${entity.path}${Platform.pathSeparator}windows'
          '${Platform.pathSeparator}shared${Platform.pathSeparator}'
          'quickjs_c_bridge.dll',
        );
      }
    }
  }

  for (final candidate in candidates) {
    if (File(candidate).existsSync()) {
      DynamicLibrary.open(candidate);
      return candidate;
    }
  }
  return null;
}
