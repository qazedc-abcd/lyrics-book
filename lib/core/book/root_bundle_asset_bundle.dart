// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';

import 'book_asset_bundle.dart';

/// 从 Flutter 打包资源（`rootBundle`）读取歌词本离线资产。
///
/// 打包后的资源 key 与 `pubspec.yaml` 中声明的一致，例如
/// `assets/fonts/LXGWNeoXiHei.ttf`、`assets/js/paged.polyfill.js`。
class RootBundleAssetBundle extends BookAssetBundle {
  const RootBundleAssetBundle({AssetBundle? bundle}) : _bundle = bundle;

  final AssetBundle? _bundle;

  AssetBundle get _assets => _bundle ?? rootBundle;

  @override
  Future<Uint8List?> load(String key) async {
    try {
      final data = await _assets.load(key);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } on FlutterError {
      return null;
    }
  }
}
