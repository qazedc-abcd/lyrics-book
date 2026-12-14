// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/ui/app_state.dart';
import 'package:lyrics_book/ui/widgets/song_paper_preview.dart';

import '../fixtures/lrc_fixtures.dart';
import 'test_harness.dart';

SongPaperPreview _preview(WidgetTester tester) =>
    tester.widget<SongPaperPreview>(
      find.byKey(const ValueKey('song-paper-preview')),
    );

void main() {
  setUpAll(loadAppFonts);

  Future<({AppState state, FakeHtmlPreviewService preview})> openLayoutPage(
    WidgetTester tester,
  ) async {
    final h = buildHarness(
      initialFiles: <LrcSourceFile>[
        lrcSource('下等马.lrc', LrcFixtures.xiadengma),
      ],
    );
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));
    await tapVisible(tester, find.text('排版样式'));
    await tester.pumpAndSettle();
    return (state: h.state, preview: h.preview);
  }

  testWidgets('切换单栏 / 双栏立即联动右侧预览', (tester) async {
    final ctx = await openLayoutPage(tester);
    expect(_preview(tester).options.columns, 2);

    await tapVisible(tester, find.text('单栏'));
    await tester.pumpAndSettle();
    expect(ctx.state.layout.columns, 1);
    expect(_preview(tester).options.columns, 1);

    await tapVisible(tester, find.text('双栏'));
    await tester.pumpAndSettle();
    expect(_preview(tester).options.columns, 2);
  });

  testWidgets('A5 / A4 切换联动纸张与预览尺寸', (tester) async {
    final ctx = await openLayoutPage(tester);
    expect(_preview(tester).options.pageWidthMm, 148);

    await tapVisible(tester, find.text('A4 竖版'));
    await tester.pumpAndSettle();
    expect(ctx.state.layout.pageWidthMm, 210);
    expect(ctx.state.layout.pageHeightMm, 297);
    expect(_preview(tester).options.pageHeightMm, 297);

    await tapVisible(tester, find.text('A5 竖版'));
    await tester.pumpAndSettle();
    expect(ctx.state.layout.pageWidthMm, 148);
  });

  testWidgets('拖动滑块（栏间距）零延迟更新参数与预览', (tester) async {
    final ctx = await openLayoutPage(tester);
    final before = ctx.state.layout.columnGapMm;
    final slider = find.byKey(const ValueKey('slider-column-gap'));
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();

    await tester.drag(slider, const Offset(80, 0));
    await tester.pump();

    expect(ctx.state.layout.columnGapMm, greaterThan(before));
    expect(_preview(tester).options.columnGapMm, ctx.state.layout.columnGapMm);
  });

  testWidgets('微距页码与罗马音同行等开关联动', (tester) async {
    final ctx = await openLayoutPage(tester);
    expect(_preview(tester).options.microPageNumbers, isTrue);

    await tapVisible(tester, find.byKey(const ValueKey('micro-page-number-switch')));
    await tester.pumpAndSettle();
    expect(ctx.state.layout.microPageNumbers, isFalse);
    expect(_preview(tester).options.microPageNumbers, isFalse);

    await tapVisible(tester, find.byKey(const ValueKey('roman-inline-switch')));
    await tester.pumpAndSettle();
    expect(ctx.state.layout.pronunciationInline, isFalse);
  });

  testWidgets('镜像装订线开关控制装订线滑块出现', (tester) async {
    final ctx = await openLayoutPage(tester);
    expect(find.byKey(const ValueKey('slider-gutter')), findsNothing);

    await tapVisible(tester, find.byKey(const ValueKey('mirror-gutter-switch')));
    await tester.pumpAndSettle();
    expect(ctx.state.layout.mirrorGutter, isTrue);
    expect(find.byKey(const ValueKey('slider-gutter')), findsOneWidget);
  });

  testWidgets('颜色预设切换写入配色参数', (tester) async {
    final ctx = await openLayoutPage(tester);
    const hex = '#2C4A6E';
    await tapVisible(tester, find.byKey(const ValueKey('swatch-译文配色-$hex')));
    await tester.pumpAndSettle();
    expect(ctx.state.layout.translationColorHex, hex);
  });

  testWidgets('用系统浏览器预览完整 HTML 调用本地预览服务', (tester) async {
    final ctx = await openLayoutPage(tester);

    await tapVisible(tester, find.byKey(const ValueKey('browser-preview-button')));
    await tester.pumpAndSettle();
    expect(ctx.preview.startCalls, 1);
    expect(ctx.state.htmlPreviewActive, isTrue);
    expect(ctx.state.htmlPreviewUrl, 'http://127.0.0.1:9999');
    expect(find.byKey(const ValueKey('stop-browser-preview-button')), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('stop-browser-preview-button')));
    await tester.pumpAndSettle();
    expect(ctx.preview.stopCalls, 1);
    expect(ctx.state.htmlPreviewActive, isFalse);
  });

  testWidgets('字号滑块修改后写入 BookLayoutOptions', (tester) async {
    final ctx = await openLayoutPage(tester);
    final before = ctx.state.layout.baseFontPt;
    final finder = find.byKey(const ValueKey('slider-base-font'));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('slider-base-font')),
      const Offset(60, 0),
    );
    await tester.pump();
    expect(ctx.state.layout.baseFontPt, greaterThan(before));
  });
}
