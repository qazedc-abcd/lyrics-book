// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/app_info.dart';
import 'package:lyrics_book/core/app_licenses.dart';
import 'package:lyrics_book/core/book/book_asset_bundle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AppInfo.version 与 pubspec.yaml 的语义化版本号一致', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([^\s+#]+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    expect(AppInfo.version, match!.group(1));
    expect(AppInfo.projectAndVersion, 'lyrics-book · v${AppInfo.version}');
  });

  test('离线协议与字体资产齐全且包含真实上游声明', () async {
    final dir = DirectoryAssetBundle('.');

    final gpl = await dir.loadString(AppInfo.gplLicenseAsset);
    expect(gpl, contains('GNU GENERAL PUBLIC LICENSE'));
    expect(gpl, contains('Version 3, 29 June 2007'));

    final ipa = await dir.loadString(AppInfo.ipaFontLicenseAsset);
    expect(ipa, contains('IPA Font License Agreement v1.0'));
    expect(ipa, contains('IPAフォントライセンスv1.0'));

    final paged = await dir.loadString(AppInfo.pagedJsLicenseAsset);
    expect(paged, contains('MIT License'));
    expect(paged, contains('Adam Hyde'));

    final pdfLib = await dir.loadString(AppInfo.pdfLibLicenseAsset);
    expect(pdfLib, contains('MIT License'));
    expect(pdfLib, contains('Andrew Dillon'));

    final pako = await dir.loadString(AppInfo.pakoLicenseAsset);
    expect(pako, contains('The MIT License'));
    expect(pako, contains('Vitaly Puzrin'));
    expect(pako, contains('Jean-loup Gailly and Mark Adler'));
    expect(pako, contains('zlib license'));
  });

  test('LicenseRegistry.licenses 包含项目本体、离线 JS 库与两套字体协议', () async {
    AppLicenses.ensureRegistered();

    final entries = await LicenseRegistry.licenses.toList();
    final byPackage = <String, List<String>>{};
    for (final entry in entries) {
      final text = entry.paragraphs.map((p) => p.text).join('\n');
      for (final pkg in entry.packages) {
        byPackage.putIfAbsent(pkg, () => <String>[]).add(text);
      }
    }

    expect(byPackage.keys, contains('lyrics-book'));
    expect(byPackage.keys, contains('Paged.js'));
    expect(byPackage.keys, contains('pdf-lib'));
    expect(byPackage.keys, contains('pako'));
    expect(byPackage.keys, contains('LXGW Neo XiHei'));
    expect(byPackage.keys, contains('IPAexGothic'));

    expect(
      byPackage['lyrics-book']!.join('\n'),
      contains('GNU GENERAL PUBLIC LICENSE'),
    );
    expect(byPackage['Paged.js']!.join('\n'), contains('MIT License'));
    expect(byPackage['pdf-lib']!.join('\n'), contains('MIT License'));
    expect(
      byPackage['pako']!.join('\n'),
      allOf(contains('MIT License'), contains('Jean-loup Gailly')),
    );
    expect(
      byPackage['LXGW Neo XiHei']!.join('\n'),
      contains('IPA Font License Agreement v1.0'),
    );
    expect(
      byPackage['IPAexGothic']!.join('\n'),
      contains('IPA Font License Agreement v1.0'),
    );
  });
}
