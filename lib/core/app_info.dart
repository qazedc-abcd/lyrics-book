// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

/// 应用全局元信息与离线资产路径常量（版本号与 `pubspec.yaml` 保持一致）。
class AppInfo {
  const AppInfo._();

  static const String appName = '歌词本生成器';
  static const String projectSlug = 'lyrics-book';

  /// 与 `pubspec.yaml` 中 `version: 1.0.0+1` 的语义化版本部分一致。
  static const String version = '1.0.1';
  static const String versionTag = 'v$version';
  static const String projectAndVersion = '$projectSlug · $versionTag';
  static const String tagline = '多语言歌词本排版与书籍装订拼版工具';

  static const String repositoryUrl =
      'https://github.com/qazedc-abcd/lyrics-book';
  static const String issuesUrl =
      'https://github.com/qazedc-abcd/lyrics-book/issues';
  static const String ipaFontOfficialUrl =
      'https://moji.or.jp/ipafont/ipafontdownload/';
  static const String lxgwNeoXiHeiUrl =
      'https://github.com/lxgw/LxgwNeoXiHei';

  static const String appIconAsset = 'assets/icon/app_icon.png';
  static const String appIconSmallAsset = 'assets/icon/app_icon_256.png';

  static const String defaultFontFamily = 'LXGWNeoXiHei';
  static const String defaultFontAsset = 'assets/fonts/LXGWNeoXiHei.ttf';
  static const String originalIpaFontFamily = 'IPAexGothic';
  static const String originalIpaFontAsset = 'assets/fonts/ipaexg.ttf';

  static const String ipaFontLicenseAsset =
      'assets/fonts/IPA_Font_License_Agreement_v1.0.txt';
  static const String gplLicenseAsset = 'assets/licenses/COPYING';
  static const String pagedJsLicenseAsset =
      'assets/licenses/pagedjs-LICENSE.txt';
  static const String pdfLibLicenseAsset =
      'assets/licenses/pdf-lib-LICENSE.txt';
  static const String pakoLicenseAsset = 'assets/licenses/pako-LICENSE.txt';
}
