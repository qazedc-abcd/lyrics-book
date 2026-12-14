// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/core/models/song_language.dart';
import 'package:lyrics_book/ui/services/app_preferences.dart';
import 'package:lyrics_book/ui/widgets/onboarding_dialog.dart';
import 'package:lyrics_book/ui/widgets/song_paper_preview.dart';

import '../fixtures/lrc_fixtures.dart';
import 'test_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('首次启动自动弹出三步使用说明，默认勾选不再显示', (tester) async {
    final store = InMemoryPreferencesStore();
    final h = buildHarness(preferences: store);
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));

    expect(find.byType(OnboardingDialog), findsOneWidget);
    expect(find.text('使用说明'), findsOneWidget);
    expect(find.text('准备歌词'), findsOneWidget);
    expect(find.text('导入与微调'), findsOneWidget);
    expect(find.text('预览与导出'), findsOneWidget);
    expect(find.text('开始使用'), findsOneWidget);
    expect(find.text('载入示例歌词体验'), findsOneWidget);
    expect(find.textContaining('163MusicLyrics'), findsWidgets);
    // 简洁的关于行：小图标 + 许可证标识，不堆放大图。
    expect(find.byKey(const ValueKey('onboarding-about')), findsOneWidget);
    expect(find.text('Lyrics Book · GPL-3.0-only'), findsOneWidget);

    final checkbox = tester.widget<Checkbox>(
      find.byKey(const ValueKey('onboarding-dont-show-checkbox')),
    );
    expect(checkbox.value, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击「开始使用」后记住状态，再次构建不再自动弹出', (tester) async {
    final store = InMemoryPreferencesStore();
    final h = buildHarness(preferences: store);
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));
    expect(find.byType(OnboardingDialog), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-start')));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingDialog), findsNothing);
    expect(await store.getBool(PrefKeys.onboardingCompleted), isTrue);

    // 用同一存储重建整个应用：不再自动弹出
    final h2 = buildHarness(preferences: store);
    await pumpBookApp(tester, h2.state, size: const Size(1280, 800));
    expect(find.byType(OnboardingDialog), findsNothing);
    expect(find.text('还没有导入歌曲'), findsOneWidget);
  });

  testWidgets('取消勾选「下次启动不再自动显示」后，下次启动仍会弹出', (tester) async {
    final store = InMemoryPreferencesStore();
    final h = buildHarness(preferences: store);
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));

    await tester.tap(
      find.byKey(const ValueKey('onboarding-dont-show-checkbox')),
    );
    await tester.pumpAndSettle();
    final checkbox = tester.widget<Checkbox>(
      find.byKey(const ValueKey('onboarding-dont-show-checkbox')),
    );
    expect(checkbox.value, isFalse);

    await tester.tap(find.byKey(const ValueKey('onboarding-start')));
    await tester.pumpAndSettle();
    expect(await store.getBool(PrefKeys.onboardingCompleted), isFalse);

    final h2 = buildHarness(preferences: store);
    await pumpBookApp(tester, h2.state, size: const Size(1280, 800));
    expect(find.byType(OnboardingDialog), findsOneWidget);
  });

  testWidgets('宽屏：顶栏帮助按钮可随时重新打开使用说明', (tester) async {
    final h = buildHarness(
      initialFiles: <LrcSourceFile>[
        lrcSource('下等马.lrc', LrcFixtures.xiadengma),
      ],
    );
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));
    expect(find.byType(OnboardingDialog), findsNothing);

    await tester.tap(find.byKey(const ValueKey('help-button')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingDialog), findsOneWidget);
    expect(find.text('使用说明'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-start')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingDialog), findsNothing);
  });

  testWidgets('窄屏：AppBar 主题按钮旁帮助按钮可重新打开使用说明', (tester) async {
    final h = buildHarness();
    await pumpBookApp(tester, h.state, size: const Size(500, 800));
    expect(find.byType(OnboardingDialog), findsNothing);

    await tester.tap(find.byKey(const ValueKey('help-button')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingDialog), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-start')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingDialog), findsNothing);
  });

  testWidgets('空态卡片：点击「载入示例歌词」载入 3 首并刷新预览', (tester) async {
    final h = buildHarness();
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));

    expect(find.text('还没有导入歌曲'), findsOneWidget);
    expect(find.text('载入示例歌词'), findsOneWidget);
    expect(find.byKey(const ValueKey('song-paper-preview')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('empty-load-samples-button')));
    await tester.pumpAndSettle();

    expect(h.state.records.length, 3);
    expect(h.state.includedSongs.length, 3);
    expect(
      h.state.records.map((r) => r.song!.language).toList(),
      <SongLanguage>[
        SongLanguage.chinese,
        SongLanguage.japanese,
        SongLanguage.english,
      ],
    );
    expect(h.state.records[0].song!.title, '纸灯');
    expect(h.state.records[1].song!.title, '朝の駅');
    expect(h.state.records[2].song!.title, 'Narrow Street');

    final preview = tester.widget<SongPaperPreview>(
      find.byKey(const ValueKey('song-paper-preview')),
    );
    expect(preview.song, isNotNull);
    expect(preview.song!.title, '纸灯');
    expect(find.text('载入示例歌词'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('引导内「载入示例歌词体验」：关闭弹窗并载入 3 首', (tester) async {
    final store = InMemoryPreferencesStore();
    final h = buildHarness(preferences: store);
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));
    expect(find.byType(OnboardingDialog), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-load-samples')));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingDialog), findsNothing);
    expect(h.state.records.length, 3);
    expect(h.state.includedSongs.length, 3);
    expect(await store.getBool(PrefKeys.onboardingCompleted), isTrue);
    expect(
      tester
          .widget<SongPaperPreview>(
            find.byKey(const ValueKey('song-paper-preview')),
          )
          .song!
          .title,
      '纸灯',
    );
  });

  testWidgets('第 1 步外链按钮用系统浏览器打开 163MusicLyrics 发布页', (tester) async {
    final h = buildHarness(preferences: InMemoryPreferencesStore());
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));

    await tester.tap(find.byKey(const ValueKey('onboarding-link-163')));
    await tester.pumpAndSettle();

    expect(
      h.launcher.openedUrls,
      contains('https://github.com/jitwxs/163MusicLyrics/releases'),
    );
    expect(kMusicLyricsReleasesUrl,
        'https://github.com/jitwxs/163MusicLyrics/releases');
  });

  testWidgets('窄屏与宽屏下引导弹窗均无 RenderFlex overflow', (tester) async {
    for (final size in const <Size>[
      Size(360, 640),
      Size(640, 480),
      Size(1280, 800),
    ]) {
      final h = buildHarness(preferences: InMemoryPreferencesStore());
      await pumpBookApp(tester, h.state, size: size);
      expect(find.byType(OnboardingDialog), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'size=$size');
    }
  });

  test('偏好持久化：主题与自定义浏览器路径可恢复', () async {
    final store = InMemoryPreferencesStore(<String, Object?>{
      PrefKeys.onboardingCompleted: true,
    });
    final h = buildHarness(preferences: store);
    h.state.setThemeMode(ThemeMode.dark);
    h.state.setCustomBrowserPath(r'D:\tools\chrome.exe');
    await Future<void>.delayed(const Duration(milliseconds: 10));

    final h2 = buildHarness(preferences: store);
    await h2.state.loadPreferences();
    expect(h2.state.themeMode, ThemeMode.dark);
    expect(h2.state.customBrowserPath, r'D:\tools\chrome.exe');
    expect(h2.state.onboardingPromptPending, isFalse);

    // 清除自定义浏览器路径也会写回存储（移除键）
    h2.state.setCustomBrowserPath(null);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(await store.getString(PrefKeys.customBrowserPath), isNull);
  });
}
