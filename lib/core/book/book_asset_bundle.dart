// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// 歌词本离线资产（字体、Paged.js、pdf-lib、impose.js）的读取抽象。
///
/// [key] 统一为打包路径，例如 `assets/js/pdf-lib.min.js`。
abstract class BookAssetBundle {
  const BookAssetBundle();

  Future<Uint8List?> load(String key);

  /// 读取 UTF-8 文本资源，不存在时抛出 [StateError]。
  Future<String> loadString(String key) async {
    final data = await load(key);
    if (data == null) {
      throw StateError('缺少资源: $key');
    }
    return utf8.decode(data);
  }
}

/// 从磁盘目录读取资源（桌面端开发态、端到端验证使用）。
class DirectoryAssetBundle extends BookAssetBundle {
  DirectoryAssetBundle(this.rootPath);

  /// 资源根目录（其下应有 `assets/` 子目录）。
  final String rootPath;

  @override
  Future<Uint8List?> load(String key) async {
    final normalized = key.replaceAll('\\', '/');
    if (normalized.isEmpty ||
        normalized.startsWith('/') ||
        normalized.contains('..') ||
        normalized.contains('%')) {
      return null;
    }
    final filePath =
        '$rootPath${Platform.pathSeparator}${normalized.replaceAll('/', Platform.pathSeparator)}';
    final file = File(filePath);
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }
}

/// 内存资源（单元测试使用）。
class MemoryAssetBundle extends BookAssetBundle {
  MemoryAssetBundle(Map<String, List<int>> files)
    : _files = <String, Uint8List>{
        for (final entry in files.entries)
          entry.key: Uint8List.fromList(entry.value),
      };

  final Map<String, Uint8List> _files;

  @override
  Future<Uint8List?> load(String key) async => _files[key];
}

/// 合并多个 bundle，按顺序查找（例如 内置资源 + 用户自定义字体）。
class CompositeAssetBundle extends BookAssetBundle {
  CompositeAssetBundle(this.bundles);

  final List<BookAssetBundle> bundles;

  @override
  Future<Uint8List?> load(String key) async {
    for (final bundle in bundles) {
      final data = await bundle.load(key);
      if (data != null) return data;
    }
    return null;
  }
}
