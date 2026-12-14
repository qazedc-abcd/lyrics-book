// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';

import 'app.dart';
import 'ui/services/app_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(LyricsBookApp(preferences: SharedPreferencesStore()));
}
