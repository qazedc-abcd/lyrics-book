// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/app_info.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/ui/pages/about_page.dart';
import 'package:lyrics_book/ui/services/app_preferences.dart';
import 'package:lyrics_book/ui/widgets/onboarding_dialog.dart';

import '../fixtures/lrc_fixtures.dart';
import 'test_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('宽屏与窄屏入口：点击 info_outline 推入关于软件页，不增加第 4 个导航标签', (
    tester,
  ) async {
    // 宽屏 NavigationRail
    final wide = buildHarness();
    await pumpBookApp(tester, wide.state, size: const Size(1280, 800));
    final rail = tester.widget<NavigationRail>(
      find.byKey(const ValueKey('navigation-rail')),
    );
    expect(rail.destinations.length, 3);
    expect(find.byKey(const ValueKey('about-button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('about-button')));
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
    expect(find.text('关于软件'), findsOneWidget);
    expect(find.text(AppInfo.projectAndVersion), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsNothing);

    // 窄屏 AppBar + 底部 3 标签 NavigationBar
    final narrow = buildHarness();
    await pumpBookApp(tester, narrow.state, size: const Size(390, 844));
    final navBar = tester.widget<NavigationBar>(
      find.byKey(const ValueKey('navigation-bar')),
    );
    expect(navBar.destinations.length, 3);
    expect(find.byKey(const ValueKey('about-button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('about-button')));
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('多种窗口尺寸下 AboutPage 渲染完整且无布局溢出', (tester) async {
    for (final size in const <Size>[
      Size(360, 640),
      Size(600, 800),
      Size(840, 650),
      Size(1280, 800),
    ]) {
      final h = buildHarness();
      await pumpBookApp(tester, h.state, size: size);
      await tester.tap(find.byKey(const ValueKey('about-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('about-app-icon')), findsOneWidget);
      expect(find.text(AppInfo.appName), findsOneWidget);
      expect(find.text(AppInfo.projectAndVersion), findsOneWidget);
      expect(find.text('项目信息'), findsOneWidget);
      expect(find.text('字体授权与切换'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('about-open-license-page')),
      );
      await tester.pumpAndSettle();
      expect(find.text('开源许可证'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'size=$size');
    }
  });

  testWidgets('项目信息外链、IPA 官网外链与重开使用说明入口正常响应', (tester) async {
    final h = buildHarness();
    await pumpBookApp(tester, h.state, size: const Size(1280, 900));
    await tester.tap(find.byKey(const ValueKey('about-button')));
    await tester.pumpAndSettle();

    await tapVisible(tester, find.byKey(const ValueKey('about-repo-tile')));
    expect(h.launcher.openedUrls, contains(AppInfo.repositoryUrl));

    await tapVisible(tester, find.byKey(const ValueKey('about-issues-tile')));
    expect(h.launcher.openedUrls, contains(AppInfo.issuesUrl));

    await tapVisible(tester, find.byKey(const ValueKey('about-ipa-website')));
    expect(h.launcher.openedUrls, contains(AppInfo.ipaFontOfficialUrl));

    await tapVisible(
      tester,
      find.byKey(const ValueKey('about-onboarding-tile')),
    );
    expect(find.byType(OnboardingDialog), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboarding-start')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingDialog), findsNothing);
  });

  testWidgets('字体切换联动主题回退字体、实时预览、导出参数并持久化保存', (tester) async {
    final store = InMemoryPreferencesStore(<String, Object?>{
      PrefKeys.onboardingCompleted: true,
    });
    final h = buildHarness(
      preferences: store,
      initialFiles: <LrcSourceFile>[
        lrcSource('下等马.lrc', LrcFixtures.xiadengma),
      ],
    );
    await pumpBookApp(tester, h.state, size: const Size(1280, 900));

    // 默认：霞鹜新晰黑
    expect(h.state.useOriginalIpaFont, isFalse);
    expect(h.state.layout.fontFamily, AppInfo.defaultFontFamily);
    expect(h.state.layout.fontAssetPath, AppInfo.defaultFontAsset);
    var materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(
      materialApp.theme!.textTheme.bodyMedium!.fontFamilyFallback,
      contains('LXGWNeoXiHei'),
    );
    final previewFinder = find.byKey(const ValueKey('song-paper-preview'));
    final defaultTitleText = tester.widget<Text>(
      find.descendant(of: previewFinder, matching: find.text('下等马')),
    );
    expect(defaultTitleText.style?.fontFamily, 'LXGWNeoXiHei');

    // 进入关于页切换至原始授权字体 IPAexGothic
    await tester.tap(find.byKey(const ValueKey('about-button')));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('IPAexGothic（原始授权字体）'));

    expect(h.state.useOriginalIpaFont, isTrue);
    expect(h.state.layout.fontFamily, 'IPAexGothic');
    expect(h.state.layout.fontAssetPath, 'assets/fonts/ipaexg.ttf');
    expect(await store.getBool(PrefKeys.useOriginalIpaFont), isTrue);
    expect(
      find.text('当前生效：IPAexGothic（assets/fonts/ipaexg.ttf）'),
      findsOneWidget,
    );

    materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(
      materialApp.theme!.textTheme.bodyMedium!.fontFamilyFallback,
      contains('IPAexGothic'),
    );

    // 返回主界面：验证预览组件与导出桥接均已切换为 IPAexGothic
    await tester.pageBack();
    await tester.pumpAndSettle();
    final ipaTitleText = tester.widget<Text>(
      find.descendant(of: previewFinder, matching: find.text('下等马')),
    );
    expect(ipaTitleText.style?.fontFamily, 'IPAexGothic');

    await h.state.exportPdf();
    expect(h.bridge.lastLayout?.fontFamily, 'IPAexGothic');
    expect(h.bridge.lastLayout?.fontAssetPath, 'assets/fonts/ipaexg.ttf');

    // 使用同一存储重建 AppState：持久化状态恢复为 IPAexGothic，且可切回默认
    final h2 = buildHarness(preferences: store);
    await h2.state.loadPreferences();
    expect(h2.state.useOriginalIpaFont, isTrue);
    expect(h2.state.layout.fontFamily, 'IPAexGothic');
    expect(h2.state.layout.fontAssetPath, 'assets/fonts/ipaexg.ttf');

    h2.state.setUseOriginalIpaFont(false);
    await tester.pump();
    expect(h2.state.useOriginalIpaFont, isFalse);
    expect(h2.state.layout.fontFamily, 'LXGWNeoXiHei');
    expect(h2.state.layout.fontAssetPath, 'assets/fonts/LXGWNeoXiHei.ttf');
    expect(await store.getBool(PrefKeys.useOriginalIpaFont), isFalse);
  });

  testWidgets('离线弹窗可查看 IPA Font License v1.0 与 GPL-3.0-only 完整协议文本', (
    tester,
  ) async {
    final h = buildHarness();
    await pumpBookApp(tester, h.state, size: const Size(1280, 900));
    await tester.tap(find.byKey(const ValueKey('about-button')));
    await tester.pumpAndSettle();

    // IPA 字体协议弹窗
    await tapVisible(
      tester,
      find.byKey(const ValueKey('about-view-ipa-license')),
    );
    expect(find.byKey(const ValueKey('license-text-dialog')), findsOneWidget);
    expect(
      find.textContaining('IPA Font License Agreement v1.0'),
      findsWidgets,
    );
    await tester.tap(find.byKey(const ValueKey('license-dialog-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('license-text-dialog')), findsNothing);

    // GPL-3.0 COPYING 协议弹窗
    await tapVisible(
      tester,
      find.byKey(const ValueKey('about-view-gpl-license')),
    );
    expect(find.byKey(const ValueKey('license-text-dialog')), findsOneWidget);
    expect(
      find.textContaining('GNU GENERAL PUBLIC LICENSE'),
      findsWidgets,
    );
    await tester.tap(find.byKey(const ValueKey('license-dialog-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('license-text-dialog')), findsNothing);
  });

  testWidgets('点击开源软件许可打开 Flutter LicensePage 并展示注册组件', (tester) async {
    final h = buildHarness();
    await pumpBookApp(tester, h.state, size: const Size(1280, 900));
    await tester.tap(find.byKey(const ValueKey('about-button')));
    await tester.pumpAndSettle();

    await tapVisible(
      tester,
      find.byKey(const ValueKey('about-open-license-page')),
    );
    expect(find.byType(LicensePage), findsOneWidget);
    expect(find.text(AppInfo.appName), findsWidgets);
    expect(find.text(AppInfo.versionTag), findsWidgets);
    expect(find.text('Paged.js'), findsOneWidget);
    expect(find.text('pdf-lib'), findsOneWidget);
    expect(find.text('pako'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
