// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:shared_preferences/shared_preferences.dart';

/// 偏好存储键。
class PrefKeys {
  const PrefKeys._();

  static const String onboardingCompleted = 'onboarding_completed';
  static const String themeMode = 'theme_mode';
  static const String customBrowserPath = 'custom_browser_path';
  static const String useOriginalIpaFont = 'use_original_ipa_font';
}

/// 轻量偏好存储抽象（真实运行时用 shared_preferences，测试用内存实现）。
abstract class AppPreferencesStore {
  Future<bool?> getBool(String key);

  Future<void> setBool(String key, bool value);

  Future<String?> getString(String key);

  /// [value] 为 null 时删除该键。
  Future<void> setString(String key, String? value);
}

/// 内存实现：Widget 测试与存储不可用时的兜底。
class InMemoryPreferencesStore implements AppPreferencesStore {
  InMemoryPreferencesStore([Map<String, Object?>? initial])
    : _values = <String, Object?>{...?initial};

  final Map<String, Object?> _values;

  /// 当前全部键值（测试断言用）。
  Map<String, Object?> get values => Map<String, Object?>.unmodifiable(_values);

  @override
  Future<bool?> getBool(String key) async {
    final value = _values[key];
    return value is bool ? value : null;
  }

  @override
  Future<void> setBool(String key, bool value) async {
    _values[key] = value;
  }

  @override
  Future<String?> getString(String key) async {
    final value = _values[key];
    return value is String ? value : null;
  }

  @override
  Future<void> setString(String key, String? value) async {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
  }
}

/// 基于 shared_preferences 的持久化实现（Windows / Linux / Android / iOS）。
class SharedPreferencesStore implements AppPreferencesStore {
  SharedPreferencesStore([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  @override
  Future<bool?> getBool(String key) => _prefs.getBool(key);

  @override
  Future<void> setBool(String key, bool value) => _prefs.setBool(key, value);

  @override
  Future<String?> getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String? value) =>
      value == null ? _prefs.remove(key) : _prefs.setString(key, value);
}
