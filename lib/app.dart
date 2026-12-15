// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_info.dart';
import 'core/app_licenses.dart';
import 'ui/app_state.dart';
import 'ui/home_shell.dart';
import 'ui/services/app_preferences.dart';
import 'ui/theme.dart';

/// Lyrics Book 应用入口（Material 3，纸墨主题）。
class LyricsBookApp extends StatefulWidget {
  const LyricsBookApp({super.key, this.state, this.preferences});

  /// 可注入的状态（测试用）；为空时内部创建并在销毁时释放。
  final AppState? state;

  /// 偏好存储；仅在未传入 [state] 时用于创建内部状态。
  final AppPreferencesStore? preferences;

  @override
  State<LyricsBookApp> createState() => _LyricsBookAppState();
}

class _LyricsBookAppState extends State<LyricsBookApp> {
  late final AppState _state;
  late final bool _ownsState;

  @override
  void initState() {
    super.initState();
    AppLicenses.ensureRegistered();
    _ownsState = widget.state == null;
    _state = widget.state ?? AppState(preferences: widget.preferences);
    // 读取「是否已完成首次教程」、主题与自定义浏览器路径；读完后若首次启动会自动弹引导。
    _state.loadPreferences();
  }

  @override
  void dispose() {
    if (_ownsState) _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: _state,
      child: Consumer<AppState>(
        builder: (context, state, _) => MaterialApp(
          title: AppInfo.appName,
          debugShowCheckedModeBanner: false,
          theme: LyricsBookTheme.light(cjkFontFamily: state.activeFontFamily),
          darkTheme: LyricsBookTheme.dark(
            cjkFontFamily: state.activeFontFamily,
          ),
          themeMode: state.themeMode,
          home: const HomeShell(),
        ),
      ),
    );
  }
}
