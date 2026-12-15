// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/imposition/imposition_options.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/ui/app_state.dart';
import 'package:lyrics_book/ui/widgets/binding_legend.dart';

import '../fixtures/lrc_fixtures.dart';
import 'test_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<
    ({
      AppState state,
      FakeExportBridge bridge,
      RecordingShare share,
      RecordingSave save,
    })
  >
  openNarrow(
    WidgetTester tester, {
    Size size = const Size(360, 700),
    List<LrcSourceFile>? files,
  }) async {
    final h = buildHarness(
      mobilePlatform: true,
      initialFiles:
          files ??
          <LrcSourceFile>[
            lrcSource('下等马.lrc', LrcFixtures.xiadengma),
            lrcSource('Avid.lrc', LrcFixtures.avid),
          ],
    );
    await pumpBookApp(tester, h.state, size: size);
    await tester.tap(find.text('装订与导出').last);
    await tester.pumpAndSettle();
    return (state: h.state, bridge: h.bridge, share: h.share, save: h.save);
  }

  testWidgets('360×700 窄屏：底部固定导出栏紧贴 NavigationBar 上方，1px 顶边框且随时可点', (
    tester,
  ) async {
    await openNarrow(tester);
    expect(tester.takeException(), isNull);

    final bar = find.byKey(const ValueKey('export-action-bar'));
    final nav = find.byKey(const ValueKey('navigation-bar'));
    expect(bar, findsOneWidget);
    expect(nav, findsOneWidget);
    final barRect = tester.getRect(bar);
    final navRect = tester.getRect(nav);
    expect((barRect.bottom - navRect.top).abs(), lessThan(0.5));
    expect(barRect.left, 0);
    expect(barRect.right, 360);

    final container = tester.widget<Container>(bar);
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, isNotNull);
    expect(decoration.boxShadow ?? const <BoxShadow>[], isEmpty);
    final border = decoration.border! as Border;
    expect(border.top.width, 1);

    final exportButton = find.byKey(const ValueKey('export-pdf-button'));
    final buttonRect = tester.getRect(exportButton);
    expect(barRect.contains(buttonRect.topLeft), isTrue);
    expect(barRect.contains(buttonRect.bottomRight), isTrue);
    expect(exportButton.hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('export-action-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('share-export-button')), findsNothing);
  });

  testWidgets('360×700 窄屏：4 格选择器等宽不裁切，翻面方式与第 1 张纸落位同屏可见并实时更新', (tester) async {
    final ctx = await openNarrow(tester);

    expect(find.byKey(const ValueKey('binding-mode-segment')), findsNothing);
    final selector = find.byKey(const ValueKey('binding-mode-selector'));
    expect(selector, findsOneWidget);
    final widths = <double>[];
    for (final mode in BindingModeSelector.modes) {
      final option = find.byKey(ValueKey('binding-mode-option-${mode.name}'));
      expect(option, findsOneWidget);
      final rect = tester.getRect(option);
      widths.add(rect.width);
      expect(
        rect.left >= 0 && rect.right <= 360,
        isTrue,
        reason: '${mode.label} 超出屏幕',
      );
      final label = find.text(mode.label);
      expect(label, findsOneWidget);
      final labelRect = tester.getRect(label);
      expect(
        labelRect.left >= rect.left - 0.01 &&
            labelRect.right <= rect.right + 0.01,
        isTrue,
        reason: '${mode.label} 标签被裁切',
      );
    }
    for (final width in widths) {
      expect((width - widths.first).abs(), lessThan(0.5));
    }

    // 第 1 张纸落位图与精简汇总在 360×700 首屏可见（无需滚动）。
    final barRect = tester.getRect(
      find.byKey(const ValueKey('export-action-bar')),
    );
    final diagram = find.byKey(const ValueKey('binding-sheet-diagram'));
    expect(diagram, findsOneWidget);
    final diagramRect = tester.getRect(diagram);
    expect(diagramRect.top, greaterThanOrEqualTo(0));
    expect(diagramRect.bottom, lessThanOrEqualTo(barRect.top + 0.5));
    final summary = find.byKey(const ValueKey('binding-legend-summary'));
    expect(
      tester.getRect(summary).bottom,
      lessThanOrEqualTo(barRect.top + 0.5),
    );

    final placement = tester.widget<BindingSheetPlacement>(
      find.byType(BindingSheetPlacement),
    );
    expect(placement.data.logicalPageCount, 3);
    expect(placement.data.sheetCount, 1);
    expect(placement.data.frontPages, <int?>[null, 1]);
    expect(placement.data.backPages, <int?>[2, 3]);
    expect(find.text(bindingSummaryText(placement.data)), findsOneWidget);
    expect(
      bindingSummaryText(placement.data),
      '需 1 张 A4 · 补白 1 页 · 预估 3 页 · 短边翻转不旋转',
    );

    // 长边翻转：仍同屏可见，精简汇总与落位图数据立即更新。
    await tester.tap(find.text('长边翻转'));
    await tester.pumpAndSettle();
    expect(ctx.state.flipMode, FlipMode.longEdge);
    final updated = tester
        .widget<BindingSheetPlacement>(find.byType(BindingSheetPlacement))
        .data;
    expect(updated.flipMode, FlipMode.longEdge);
    expect(find.textContaining('长边翻转 180°'), findsOneWidget);
    expect(
      tester.getRect(diagram).bottom,
      lessThanOrEqualTo(barRect.top + 0.5),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('360×700 窄屏：固定栏导出与分享无需滚动，导出按钮与分享入口不重复', (tester) async {
    final ctx = await openNarrow(tester);

    await tester.tap(find.byKey(const ValueKey('export-pdf-button')));
    await tester.pumpAndSettle();

    expect(ctx.bridge.imposedCalls, 1);
    expect(ctx.save.payloads, hasLength(1));
    expect(tester.takeException(), isNull);

    final shareButton = find.byKey(const ValueKey('share-export-button'));
    expect(shareButton, findsOneWidget);
    expect(shareButton.hitTestable(), findsOneWidget);
    final barRect = tester.getRect(
      find.byKey(const ValueKey('export-action-bar')),
    );
    expect(
      tester.getRect(shareButton).bottom,
      lessThanOrEqualTo(barRect.bottom + 0.5),
    );
    await tester.tap(shareButton);
    await tester.pumpAndSettle();
    expect(ctx.share.payloads, hasLength(1));
    expect(
      find.byKey(const ValueKey('open-export-directory-button')),
      findsNothing,
    );
    // 导出按钮仍只在固定栏出现一次；滚动区仅保留结果摘要。
    expect(find.byKey(const ValueKey('export-pdf-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('export-result-summary')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('360×700 窄屏：切换全部分帖/单面折页等模式仍无 RenderFlex overflow', (
    tester,
  ) async {
    await openNarrow(tester);
    for (final name in <String>[
      'signatureBooklet',
      'frenchFoldSingleSided',
      'cutAndStack',
      'saddleStitch',
    ]) {
      final option = find.byKey(ValueKey('binding-mode-option-$name'));
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: name);
    }
    expect(find.byType(BindingModeSelector), findsOneWidget);
  });

  testWidgets('360×700 窄屏：切到 IPAexGothic 字体后仍无溢出且首屏可见', (tester) async {
    final ctx = await openNarrow(tester);
    ctx.state.setUseOriginalIpaFont(true);
    await tester.pumpAndSettle();
    expect(ctx.state.useOriginalIpaFont, isTrue);
    expect(ctx.state.activeFontFamily, 'IPAexGothic');
    expect(tester.takeException(), isNull);

    // 装订方式标签显式跟随当前字体，而非仅依赖平台默认主字体。
    final label = tester.widget<Text>(
      find.text(BindingMode.saddleStitch.label),
    );
    expect(label.style?.fontFamily, 'IPAexGothic');

    final barRect = tester.getRect(
      find.byKey(const ValueKey('export-action-bar')),
    );
    final summary = find.byKey(const ValueKey('binding-legend-summary'));
    expect(summary, findsOneWidget);
    expect(
      tester.getRect(summary).bottom,
      lessThanOrEqualTo(barRect.top + 0.5),
    );
  });
}
