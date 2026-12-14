// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/app.dart';
import 'package:lyrics_book/ui/services/app_preferences.dart';

void main() {
  testWidgets('应用启动进入歌曲管理页（已完成引导时的空状态）', (WidgetTester tester) async {
    await tester.pumpWidget(
      LyricsBookApp(
        preferences: InMemoryPreferencesStore(<String, Object?>{
          PrefKeys.onboardingCompleted: true,
        }),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('歌曲管理'), findsWidgets);
    expect(find.text('还没有导入歌曲'), findsOneWidget);
    expect(find.text('载入示例歌词'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
