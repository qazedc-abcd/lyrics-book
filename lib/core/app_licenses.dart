// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/foundation.dart';

import 'app_info.dart';
import 'book/book_asset_bundle.dart';
import 'book/root_bundle_asset_bundle.dart';

/// 一条需注册到 [LicenseRegistry] 的非 pub 内置资产许可声明。
class BundledLicenseSpec {
  const BundledLicenseSpec({required this.packages, required this.assetPath});

  final List<String> packages;
  final String assetPath;
}

/// 项目本体、内置字体与离线 JS 组件的许可证注册器。
class AppLicenses {
  const AppLicenses._();

  static const List<BundledLicenseSpec> specs = <BundledLicenseSpec>[
    BundledLicenseSpec(
      packages: <String>[AppInfo.projectSlug],
      assetPath: AppInfo.gplLicenseAsset,
    ),
    BundledLicenseSpec(
      packages: <String>['Paged.js'],
      assetPath: AppInfo.pagedJsLicenseAsset,
    ),
    BundledLicenseSpec(
      packages: <String>['pdf-lib'],
      assetPath: AppInfo.pdfLibLicenseAsset,
    ),
    BundledLicenseSpec(
      packages: <String>['pako'],
      assetPath: AppInfo.pakoLicenseAsset,
    ),
    BundledLicenseSpec(
      packages: <String>['LXGW Neo XiHei', 'IPAexGothic'],
      assetPath: AppInfo.ipaFontLicenseAsset,
    ),
  ];

  static bool _registered = false;

  /// 从 [bundle] 读取并生成内置资产的 [LicenseEntry] 流。
  static Stream<LicenseEntry> collect({
    BookAssetBundle bundle = const RootBundleAssetBundle(),
  }) async* {
    for (final spec in specs) {
      final text = await bundle.loadString(spec.assetPath);
      yield LicenseEntryWithLineBreaks(spec.packages, text);
    }
  }

  /// 向 Flutter [LicenseRegistry] 幂等注册内置资产协议，供 `showLicensePage` 汇总展示。
  static void ensureRegistered({
    BookAssetBundle bundle = const RootBundleAssetBundle(),
  }) {
    if (_registered) return;
    _registered = true;
    LicenseRegistry.addLicense(() => collect(bundle: bundle));
  }
}
