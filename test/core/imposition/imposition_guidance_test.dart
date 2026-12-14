// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/imposition/imposition_guidance.dart';
import 'package:lyrics_book/core/imposition/imposition_options.dart';
import 'package:lyrics_book/core/imposition/imposition_planner.dart';

void main() {
  group('爬移补偿默认关闭', () {
    test('CreepOptions 默认 enabled = false', () {
      expect(const CreepOptions().enabled, isFalse);
      expect(CreepGuidance.defaultEnabled, isFalse);
    });

    test('界面初始化用的参数默认关闭、80g', () {
      final creep = CreepGuidance.defaults();
      expect(creep.enabled, isFalse);
      expect(creep.paperWeightGsm, 80);
      expect(creep.sheetThicknessMm, closeTo(0.1016, 1e-9));
    });

    test('默认参数下拼版不产生任何偏移', () {
      final plan = ImpositionPlanner.plan(
        32,
        options: ImpositionOptions(creep: CreepGuidance.defaults()),
      );
      for (final sheet in plan.sheets) {
        for (final slot in sheet.slots) {
          expect(slot.offsetXMm, 0.0);
        }
      }
    });

    test('打开后按「内缩」方向偏移：左页右移、右页左移', () {
      final plan = ImpositionPlanner.plan(
        16,
        options: ImpositionOptions(
          creep: CreepGuidance.defaults().copyWith(enabled: true),
        ),
      );
      // 最内张（第 4 张，index 6/7）内缩 3 个纸厚。
      final expected = 3 * 0.1016;
      expect(plan.sheets[6].slots[0].offsetXMm, closeTo(expected, 1e-9));
      expect(plan.sheets[6].slots[1].offsetXMm, closeTo(-expected, 1e-9));
    });
  });

  group('提示文案', () {
    test('标题与说明说明「内缩」这一方向', () {
      expect(CreepGuidance.label, contains('内缩'));
      expect(CreepGuidance.summary, contains('中缝内缩'));
      expect(CreepGuidance.summary, contains('修边'));
    });

    test('家庭场景提示：不裁书口就关闭', () {
      expect(CreepGuidance.homeHint, contains('关闭'));
      expect(CreepGuidance.homeHint, contains('修边'));
    });

    test('印厂提示：先询问，并建议直接给 A5 单页', () {
      expect(CreepGuidance.vendorHint, contains('问清'));
      expect(CreepGuidance.vendorHint, contains('骑马钉'));
      expect(CreepGuidance.vendorHint, contains('A5 单页'));
    });

    test('detail 汇总三条信息', () {
      final detail = CreepGuidance.detail;
      expect(detail, contains(CreepGuidance.summary));
      expect(detail, contains(CreepGuidance.homeHint));
      expect(detail, contains(CreepGuidance.vendorHint));
    });

    test('纸厚展示带克重与两位小数', () {
      expect(CreepGuidance.thicknessText(const CreepOptions()), '约 0.10 mm / 张（80g）');
      expect(
        CreepGuidance.thicknessText(const CreepOptions(paperWeightGsm: 120)),
        '约 0.15 mm / 张（120g）',
      );
    });
  });
}
