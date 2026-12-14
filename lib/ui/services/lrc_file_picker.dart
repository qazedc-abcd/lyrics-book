// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

import 'package:file_picker/file_picker.dart';

import '../../core/models/song_import.dart';
import '../platform.dart';

/// 移动端文件选择器对自定义扩展名过滤支持不一（常见表现是把 .lrc 置灰），
/// 所以移动端用 [FileType.any] 多选，再在 Dart 层按 `.lrc` 后缀过滤。
FileType lrcPickerFileType({required bool mobile}) =>
    mobile ? FileType.any : FileType.custom;

/// 选择 .lrc 文件 / 文件夹（可注入，测试中用假实现）。
abstract class LrcFilePicker {
  Future<List<LrcSourceFile>> pickFiles();

  Future<List<LrcSourceFile>> pickDirectory();
}

/// 基于 file_picker 的系统实现。
class SystemLrcFilePicker implements LrcFilePicker {
  const SystemLrcFilePicker();

  @override
  Future<List<LrcSourceFile>> pickFiles() async {
    final mobile = isMobilePlatform;
    final result = await FilePicker.pickFiles(
      dialogTitle: '选择 .lrc 歌词文件',
      type: lrcPickerFileType(mobile: mobile),
      allowedExtensions: mobile ? null : const <String>['lrc'],
    );
    final files = <LrcSourceFile>[];
    for (final file in result) {
      if (!file.name.toLowerCase().endsWith('.lrc')) continue;
      final bytes = await file.readAsBytes();
      files.add(
        LrcSourceFile(fileName: file.name, bytes: bytes, path: file.path),
      );
    }
    return files;
  }

  @override
  Future<List<LrcSourceFile>> pickDirectory() async {
    final uri = await FilePicker.pickDirectory(
      dialogTitle: '选择包含 .lrc 文件的文件夹',
    );
    if (uri == null) return const <LrcSourceFile>[];
    if (uri.scheme == 'file') return readLrcDirectory(uri.toFilePath());
    throw UnsupportedError('移动端 SAF 目录导入将在 Phase 4 接入，可先用「导入 .lrc」多选文件');
  }

  /// 读取目录直接包含的 .lrc 文件（按文件名排序）。
  static Future<List<LrcSourceFile>> readLrcDirectory(String path) async {
    final dir = Directory(path);
    if (!await dir.exists()) return const <LrcSourceFile>[];
    final files = <LrcSourceFile>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.isEmpty
          ? entity.path
          : entity.uri.pathSegments.last;
      if (!name.toLowerCase().endsWith('.lrc')) continue;
      final bytes = await entity.readAsBytes();
      files.add(
        LrcSourceFile(
          fileName: name,
          bytes: bytes,
          path: entity.path,
        ),
      );
    }
    files.sort(
      (a, b) => a.fileName.toLowerCase().compareTo(b.fileName.toLowerCase()),
    );
    return files;
  }
}
