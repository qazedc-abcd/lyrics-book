// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/ui/app_state.dart';

import '../fixtures/lrc_fixtures.dart';
import 'test_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('宽屏（>=840dp）：左侧 NavigationRail + 工作区 + 右侧实时预览', (tester) async {
    final h = buildHarness(
      initialFiles: <LrcSourceFile>[
        lrcSource('下等马.lrc', LrcFixtures.xiadengma),
      ],
    );
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));

    expect(find.byKey(const ValueKey('navigation-rail')), findsOneWidget);
    expect(find.byKey(const ValueKey('navigation-bar')), findsNothing);
    expect(find.byKey(const ValueKey('preview-panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('song-paper-preview')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏（<840dp）：底部 NavigationBar，预览走独立页面', (tester) async {
    final h = buildHarness(
      initialFiles: <LrcSourceFile>[
        lrcSource('下等马.lrc', LrcFixtures.xiadengma),
      ],
    );
    await pumpBookApp(tester, h.state, size: const Size(500, 800));

    expect(find.byKey(const ValueKey('navigation-bar')), findsOneWidget);
    expect(find.byKey(const ValueKey('navigation-rail')), findsNothing);
    expect(find.byKey(const ValueKey('preview-panel')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('open-preview-button')));
    await tester.pumpAndSettle();
    expect(find.text('排版预览'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('fullscreen-song-paper-preview')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('底部三标签切换工作区', (tester) async {
    final h = buildHarness();
    await pumpBookApp(tester, h.state, size: const Size(500, 800));

    await tester.tap(find.text('装订与导出'));
    await tester.pumpAndSettle();
    expect(h.state.tab, ActiveTab.export);
    expect(find.text('书本装订拼版'), findsOneWidget);

    await tester.tap(find.text('排版样式'));
    await tester.pumpAndSettle();
    expect(h.state.tab, ActiveTab.layout);
    expect(find.text('纸张与分栏'), findsOneWidget);
  });

  testWidgets('主题可在浅色 / 深色 / 跟随系统之间切换', (tester) async {
    final h = buildHarness();
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));

    expect(h.state.themeMode, ThemeMode.system);

    await tester.tap(find.byKey(const ValueKey('theme-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-option-dark')));
    await tester.pumpAndSettle();
    expect(h.state.themeMode, ThemeMode.dark);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);

    await tester.tap(find.byKey(const ValueKey('theme-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-option-light')));
    await tester.pumpAndSettle();
    expect(h.state.themeMode, ThemeMode.light);

    await tester.tap(find.byKey(const ValueKey('theme-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-option-system')));
    await tester.pumpAndSettle();
    expect(h.state.themeMode, ThemeMode.system);
  });

  testWidgets('多种窗口尺寸下三个页面均无布局溢出', (tester) async {
    for (final size in const <Size>[
      Size(360, 700),
      Size(600, 800),
      Size(840, 650),
      Size(1280, 800),
    ]) {
      final h = buildHarness(
        initialFiles: <LrcSourceFile>[
          lrcSource('下等马.lrc', LrcFixtures.xiadengma),
          lrcSource('Avid.lrc', LrcFixtures.avid),
          lrcSource('某纯音乐.lrc', LrcFixtures.instrumental),
        ],
      );
      await pumpBookApp(tester, h.state, size: size);
      for (final tab in ActiveTab.values) {
        h.state.selectTab(tab);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'size=$size tab=$tab',
        );
        await tester.pump();
      }
    }
  });

  testWidgets('中等宽度 900dp 仍为宽屏布局，无溢出', (tester) async {
    final h = buildHarness(
      initialFiles: <LrcSourceFile>[
        lrcSource('下等马.lrc', LrcFixtures.xiadengma),
      ],
    );
    await pumpBookApp(tester, h.state, size: const Size(900, 700));
    expect(find.byKey(const ValueKey('navigation-rail')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
