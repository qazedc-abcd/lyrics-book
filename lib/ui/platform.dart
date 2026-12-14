// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/foundation.dart';

/// 当前运行目标是否为移动端（Android / iOS）。
///
/// 用 [defaultTargetPlatform] 而不是 dart:io Platform，方便 Widget 测试通过
/// `debugDefaultTargetPlatformOverride` 覆盖，验证移动端 UI 分支。
bool get isMobilePlatform {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

/// 是否桌面端（Windows / Linux / macOS，不含 Web）。
bool get isDesktopPlatform {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS;
}
