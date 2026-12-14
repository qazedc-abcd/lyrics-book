// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'imposition_options.dart';

/// 爬移补偿（Creep）在产品里的默认值与提示文案。
///
/// 这些常量供 Phase 3 的「装订与导出」面板直接绑定，避免文案散落在 UI 层：
/// * 默认 **关闭** —— 家里打印一般不裁书口，用不到补偿；
/// * 只有成品要统一修边（切齐书口）时才需要打开；
/// * 交给印厂做骑马钉时，先询问对方是否需要该补偿，多数情况直接给 A5 单页更省事。
class CreepGuidance {
  const CreepGuidance._();

  /// 界面开关的默认状态：关闭。
  static const bool defaultEnabled = false;

  /// 开关标题。
  static const String label = '爬移补偿（内缩）';

  /// 开关说明：讲清楚它在做什么、什么时候才需要。
  static const String summary =
      '把内层页面向中缝内缩，内层比外层缩得多，修边后各页留白才一致。'
      '不需要切书口时开着没有意义。';

  /// 家庭打印场景提示。
  static const String homeHint = '在家打印、不裁书口就保持关闭；等成品要切齐书口（修边）时再打开。';

  /// 印厂协作场景提示。
  static const String vendorHint =
      '若交给印厂做骑马钉，建议先问清对方是否需要你提供爬移补偿。'
      '多数情况下直接发 A5 单页 PDF 让对方拼版更合适，能少一轮返工确认。';

  /// 汇总给界面的长提示（`summary + 两条场景提示`）。
  static String get detail => '$summary\n\n$homeHint\n\n$vendorHint';

  /// 当前参数的纸厚展示，例如 `约 0.10 mm / 张（80g）`。
  static String thicknessText(CreepOptions creep) {
    final thickness = creep.sheetThicknessMm;
    final gsm = creep.paperWeightGsm.toStringAsFixed(0);
    return '约 ${thickness.toStringAsFixed(2)} mm / 张（${gsm}g）';
  }

  /// 卡片折叠时的简短副标题，例如 `约 0.10 mm/张（80g），仅需切齐书口时开启`。
  static String shortHint(CreepOptions creep) {
    final thickness = creep.sheetThicknessMm;
    final gsm = creep.paperWeightGsm.toStringAsFixed(0);
    return '约 ${thickness.toStringAsFixed(2)} mm/张（${gsm}g），仅需切齐书口时开启';
  }

  /// 生成一个默认关闭、指定克重的爬移参数（界面初始化用）。
  static CreepOptions defaults({double paperWeightGsm = 80}) =>
      CreepOptions(enabled: defaultEnabled, paperWeightGsm: paperWeightGsm);
}
