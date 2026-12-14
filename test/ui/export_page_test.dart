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

  testWidgets('默认：书本装订拼版开启、爬移补偿关闭、装订图例实时展示', (tester) async {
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

    expect(find.byType(BindingLegend), findsOneWidget);
    expect(find.text('装订图例'), findsOneWidget);
    expect(find.textContaining('第 1 张纸 正面'), findsOneWidget);
    expect(find.textContaining('翻面：短边翻转'), findsOneWidget);
    expect(find.textContaining('短边翻转（背面不旋转）'), findsOneWidget);

    // 两首歌预估 3 页 → P=4：第 1 张正面 [空白, 1]、背面 [2, 3]
    final legend = tester.widget<BindingLegend>(find.byType(BindingLegend));
    final data = legend.data;
    expect(data.logicalPageCount, 3);
    expect(data.paddedPageCount, 4);
    expect(data.frontPages.length, 2);
    expect(data.frontPages[0], isNull);
    expect(data.frontPages[1], 1);
    expect(data.backPages, <int?>[2, 3]);
  });

  testWidgets('打开爬移补偿后显示克重与 CreepGuidance 家用/印厂说明', (tester) async {
    final ctx = await openExportPage(tester);

    expect(CreepGuidance.homeHint, contains('关闭'));
    expect(find.text(CreepGuidance.summary), findsOneWidget);
    expect(find.text(CreepGuidance.homeHint), findsOneWidget);
    expect(find.text(CreepGuidance.vendorHint), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('creep-compensation-switch')));
    await tester.pumpAndSettle();

    expect(ctx.state.creep.enabled, isTrue);
    expect(find.byKey(const ValueKey('creep-weight-slider')), findsOneWidget);
    expect(find.textContaining(CreepGuidance.thicknessText(const CreepOptions())), findsOneWidget);
  });

  testWidgets('切换长边翻转：图例文案与箭头数据立即更新', (tester) async {
    final ctx = await openExportPage(tester);

    await tapVisible(tester, find.text('长边翻转'));
    await tester.pumpAndSettle();

    expect(ctx.state.flipMode, FlipMode.longEdge);
    expect(find.textContaining('翻面：长边翻转'), findsOneWidget);
    final legend = tester.widget<BindingLegend>(find.byType(BindingLegend));
    expect(legend.data.flipMode, FlipMode.longEdge);
  });

  testWidgets('切换装订方式：分帖每帖页数、单面折页折口开关按模式出现', (tester) async {
    final ctx = await openExportPage(tester);

    await tapVisible(tester, find.text('分帖锁线'));
    await tester.pumpAndSettle();
    expect(ctx.state.bindingMode, BindingMode.signatureBooklet);
    expect(find.byKey(const ValueKey('signature-page-count-dropdown')), findsOneWidget);
    expect(ctx.state.buildPlan().mode, BindingMode.signatureBooklet);

    await tapVisible(tester, find.text('单面折页'));
    await tester.pumpAndSettle();
    expect(ctx.state.bindingMode, BindingMode.frenchFoldSingleSided);
    expect(find.byKey(const ValueKey('fold-right-switch')), findsOneWidget);
    final legend = tester.widget<BindingLegend>(find.byType(BindingLegend));
    expect(legend.data.hasBackSide, isFalse);

    await tapVisible(tester, find.text('中裁叠放'));
    await tester.pumpAndSettle();
    expect(ctx.state.bindingMode, BindingMode.cutAndStack);
    expect(ctx.state.buildPlan().mode, BindingMode.cutAndStack);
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

    await tapVisible(tester, find.byKey(const ValueKey('open-export-directory-button')));
    await tester.pumpAndSettle();
    expect(ctx.launcher.openedDirectories, <String>['C:/out']);
  });

  testWidgets('直出单页模式：出血开关生效并走直出桥接', (tester) async {
    final ctx = await openExportPage(tester);

    await tapVisible(tester, find.byKey(const ValueKey('imposition-enabled-switch')));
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

    await tapVisible(tester, find.text('分帖锁线'));
    await tester.pumpAndSettle();
    expect(ctx.state.showsSaddleReminder, isFalse);
    expect(find.byKey(const ValueKey('saddle-reminder')), findsNothing);
  });
}
