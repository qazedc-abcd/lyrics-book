// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/imposition/imposition_guidance.dart';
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
      FakePlatformLauncher launcher,
      RecordingSave save,
    })
  >
  openExportPage(WidgetTester tester, {List<LrcSourceFile>? files}) async {
    final h = buildHarness(
      initialFiles:
          files ??
          <LrcSourceFile>[
            lrcSource('下等马.lrc', LrcFixtures.xiadengma),
            lrcSource('Avid.lrc', LrcFixtures.avid),
          ],
    );
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));
    await tapVisible(tester, find.text('装订与导出').first);
    await tester.pumpAndSettle();
    return (
      state: h.state,
      bridge: h.bridge,
      launcher: h.launcher,
      save: h.save,
    );
  }

  testWidgets('默认：装订方式只保留 4 格矢量选择器，右侧预览只显示放大结构与落位图', (tester) async {
    final ctx = await openExportPage(tester);

    final impositionSwitch = tester.widget<Switch>(
      find.byKey(const ValueKey('imposition-enabled-switch')),
    );
    expect(impositionSwitch.value, isTrue);
    expect(ctx.state.impositionEnabled, isTrue);

    final creepSwitch = tester.widget<Switch>(
      find.descendant(
        of: find.byKey(const ValueKey('creep-compensation-switch')),
        matching: find.byType(Switch),
      ),
    );
    expect(creepSwitch.value, isFalse);
    expect(ctx.state.creep.enabled, isFalse);

    // 旧文字版装订选择器已移除，4 格矢量选择器是唯一的装订方式选择器。
    expect(find.byKey(const ValueKey('binding-mode-segment')), findsNothing);
    expect(find.byType(BindingModeSelector), findsOneWidget);
    for (final mode in BindingModeSelector.modes) {
      expect(
        find.text(mode.label),
        findsOneWidget,
        reason: '${mode.label} 只应在 4 格选择器里出现一次',
      );
    }

    // 右侧预览面板：只保留放大结构图与第 1 张纸落位图，不含 4 格选择器。
    final previewPanel = find.byKey(const ValueKey('preview-panel'));
    expect(
      find.descendant(
        of: previewPanel,
        matching: find.byType(BindingModeSelector),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: previewPanel,
        matching: find.byType(BindingStructurePreview),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: previewPanel,
        matching: find.byType(BindingSheetPlacement),
      ),
      findsOneWidget,
    );
    expect(find.byType(BindingSheetPlacement), findsOneWidget);
    expect(find.byKey(const ValueKey('binding-legend-summary')), findsNothing);

    // 两首歌预估 3 页 → P=4：第 1 张正面 [空白, 1]、背面 [2, 3]
    final selector = tester.widget<BindingModeSelector>(
      find.byType(BindingModeSelector),
    );
    final data = selector.data;
    expect(data.logicalPageCount, 3);
    expect(data.paddedPageCount, 4);
    expect(data.sheetCount, 1);
    expect(data.blankPageCount, 1);
    expect(data.frontPages, <int?>[null, 1]);
    expect(data.backPages, <int?>[2, 3]);
    expect(data.flipMode, FlipMode.shortEdge);
  });

  testWidgets('爬移补偿：默认折叠完整说明且不显示滑块，展开后含 CreepGuidance 全部文案', (tester) async {
    final ctx = await openExportPage(tester);

    // 默认：只显示标题、精简副标题与开关；滑块与长说明都不出现。
    expect(
      find.text(CreepGuidance.shortHint(const CreepOptions())),
      findsOneWidget,
    );
    expect(find.textContaining('仅需切齐书口时开启'), findsOneWidget);
    expect(find.byKey(const ValueKey('creep-weight-slider')), findsNothing);
    expect(find.byKey(const ValueKey('creep-guidance-details')), findsNothing);
    expect(find.text(CreepGuidance.summary), findsNothing);
    expect(find.text(CreepGuidance.homeHint), findsNothing);
    expect(find.text(CreepGuidance.vendorHint), findsNothing);

    // 展开「查看说明」：完整包含 CreepGuidance 的摘要与家用/印厂提示。
    await tapVisible(
      tester,
      find.byKey(const ValueKey('creep-guidance-toggle')),
    );
    expect(
      find.byKey(const ValueKey('creep-guidance-details')),
      findsOneWidget,
    );
    expect(find.text(CreepGuidance.summary), findsOneWidget);
    expect(find.text(CreepGuidance.homeHint), findsOneWidget);
    expect(find.text(CreepGuidance.vendorHint), findsOneWidget);

    // 打开开关后才出现克重滑块。
    await tapVisible(
      tester,
      find.byKey(const ValueKey('creep-compensation-switch')),
    );
    expect(ctx.state.creep.enabled, isTrue);
    expect(find.byKey(const ValueKey('creep-weight-slider')), findsOneWidget);
  });

  testWidgets('切换长边翻转：落位图数据立即更新', (tester) async {
    final ctx = await openExportPage(tester);

    await tapVisible(tester, find.text('长边翻转'));

    expect(ctx.state.flipMode, FlipMode.longEdge);
    final placement = tester.widget<BindingSheetPlacement>(
      find.byType(BindingSheetPlacement),
    );
    expect(placement.data.flipMode, FlipMode.longEdge);
    expect(placement.data.flipSemantic, '长边翻转（背面旋转 180°）');
    expect(placement.data.hasBackSide, isTrue);
  });

  testWidgets('切换装订方式：分帖每帖页数、单面折页折口开关按模式出现', (tester) async {
    final ctx = await openExportPage(tester);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('binding-mode-option-signatureBooklet')),
    );
    expect(ctx.state.bindingMode, BindingMode.signatureBooklet);
    expect(
      find.byKey(const ValueKey('signature-page-count-dropdown')),
      findsOneWidget,
    );
    expect(ctx.state.buildPlan().mode, BindingMode.signatureBooklet);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('binding-mode-option-frenchFoldSingleSided')),
    );
    expect(ctx.state.bindingMode, BindingMode.frenchFoldSingleSided);
    expect(find.byKey(const ValueKey('fold-right-switch')), findsOneWidget);
    final placement = tester.widget<BindingSheetPlacement>(
      find.byType(BindingSheetPlacement),
    );
    expect(placement.data.hasBackSide, isFalse);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('binding-mode-option-cutAndStack')),
    );
    expect(ctx.state.bindingMode, BindingMode.cutAndStack);
    expect(ctx.state.buildPlan().mode, BindingMode.cutAndStack);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('binding-mode-option-saddleStitch')),
    );
    expect(ctx.state.bindingMode, BindingMode.saddleStitch);
  });

  testWidgets('导出 PDF：调用拼版桥接并展示页数/尺寸/打开目录', (tester) async {
    final ctx = await openExportPage(tester);

    await tapVisible(tester, find.byKey(const ValueKey('export-pdf-button')));
    await tester.pumpAndSettle();

    expect(ctx.bridge.imposedCalls, 1);
    expect(ctx.bridge.lastImposition!.mode, BindingMode.saddleStitch);
    expect(ctx.bridge.lastImposition!.pageWidthMm, 148.5);
    expect(ctx.bridge.lastImposition!.sheetWidthMm, 297);
    expect(ctx.save.payloads, hasLength(1));

    expect(find.byKey(const ValueKey('export-result-summary')), findsOneWidget);
    // plan(5) → P=8、S=2 张纸、4 个面
    expect(find.textContaining('页数 4 页'), findsOneWidget);
    expect(find.textContaining('逻辑页 5 页'), findsOneWidget);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('open-export-directory-button')),
    );
    await tester.pumpAndSettle();
    expect(ctx.launcher.openedDirectories, <String>['C:/out']);
  });

  testWidgets('直出单页模式：出血开关生效并走直出桥接', (tester) async {
    final ctx = await openExportPage(tester);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('imposition-enabled-switch')),
    );
    await tester.pumpAndSettle();
    expect(ctx.state.impositionEnabled, isFalse);
    expect(find.byKey(const ValueKey('direct-bleed-switch')), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('direct-bleed-switch')));
    await tester.pumpAndSettle();
    expect(ctx.state.directBleed, isTrue);

    await tapVisible(tester, find.byKey(const ValueKey('export-pdf-button')));
    await tester.pumpAndSettle();

    expect(ctx.bridge.directCalls, 1);
    expect(ctx.bridge.lastBleed, 3);
    expect(ctx.bridge.lastCropMarks, isTrue);
    expect(ctx.bridge.lastLayout!.pageWidthMm, 148);
  });

  testWidgets('不支持导出的平台：按钮禁用并给出说明', (tester) async {
    final h = buildHarness(
      initialFiles: <LrcSourceFile>[
        lrcSource('下等马.lrc', LrcFixtures.xiadengma),
      ],
      bridge: FakeExportBridge(supported: false),
    );
    await pumpBookApp(tester, h.state, size: const Size(1280, 800));
    await tapVisible(tester, find.text('装订与导出').first);
    await tester.pumpAndSettle();

    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('export-pdf-button')),
    );
    expect(button.onPressed, isNull);
    expect(find.textContaining('没有可用的 PDF 导出桥接'), findsOneWidget);
  });

  testWidgets('骑马钉超过 48 页显示温和提醒', (tester) async {
    final files = <LrcSourceFile>[
      for (var i = 0; i < 50; i++)
        lrcSource('song-$i.lrc', LrcFixtures.xiadengma),
    ];
    final ctx = await openExportPage(tester, files: files);

    expect(ctx.state.estimatedLogicalPageCount, greaterThan(48));
    expect(ctx.state.showsSaddleReminder, isTrue);
    expect(find.byKey(const ValueKey('saddle-reminder')), findsOneWidget);
    expect(find.textContaining('分帖锁线'), findsWidgets);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('binding-mode-option-signatureBooklet')),
    );
    await tester.pumpAndSettle();
    expect(ctx.state.showsSaddleReminder, isFalse);
    expect(find.byKey(const ValueKey('saddle-reminder')), findsNothing);
  });
}
