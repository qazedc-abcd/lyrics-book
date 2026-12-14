// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

/// 装订方式。
enum BindingMode {
  /// 骑马钉：薄本对折后沿中缝订合。
  saddleStitch('SADDLE_STITCH', '骑马钉'),

  /// 分帖锁线 / 分帖胶装：按帖分别对折后摞齐穿线或刷胶。
  signatureBooklet('SIGNATURE_BOOKLET', '分帖锁线'),

  /// 中裁叠放：双面打印后从正中裁开成两叠，叠放后页码连续。
  cutAndStack('CUT_AND_STACK', '中裁叠放'),

  /// 单面折页（筒子页）：单面打印后对折，无需双面打印机。
  frenchFoldSingleSided('FRENCH_FOLD_SINGLE_SIDED', '单面折页'),

  /// 厂印直出单页：跳过拼版，按 1、2、3 … N 逐页输出（可选出血与裁切角线）。
  directPages('DIRECT_PAGES', '单页直出');

  const BindingMode(this.id, this.label);

  /// 与 `assets/js/impose.js` 交互的稳定标识。
  final String id;

  /// 界面展示名。
  final String label;

  static BindingMode fromId(String? id) {
    for (final value in BindingMode.values) {
      if (value.id == id) return value;
    }
    return BindingMode.saddleStitch;
  }
}

/// 双面打印的翻转方式。
enum FlipMode {
  /// 短边翻转：背面不旋转（家用打印机默认）。
  shortEdge('SHORT_EDGE', '短边翻转'),

  /// 长边翻转：背面整页旋转 180°。
  longEdge('LONG_EDGE', '长边翻转');

  const FlipMode(this.id, this.label);

  final String id;
  final String label;

  static FlipMode fromId(String? id) {
    for (final value in FlipMode.values) {
      if (value.id == id) return value;
    }
    return FlipMode.shortEdge;
  }
}

/// 物理纸的正反面。
enum SheetSide {
  front('FRONT', '正面'),
  back('BACK', '背面');

  const SheetSide(this.id, this.label);

  final String id;
  final String label;
}

/// 空白补页的插入位置。
enum BlankPagePlacement {
  /// 补齐页放在文档末尾。
  end('END', '文档末尾'),

  /// 补齐页插在独立封底之前（需要 [ImpositionOptions.backCoverPageCount] > 0）。
  beforeBackCover('BEFORE_BACK_COVER', '封底之前');

  const BlankPagePlacement(this.id, this.label);

  final String id;
  final String label;
}

/// 爬移（Creep）补偿参数。
///
/// 骑马钉装订时，内层纸张被外层包裹，折口处对齐后内层会向中缝收缩，
/// 因此内层页面向中缝内缩的补偿量逐张递增：
/// `offset_i = i × 单张纸厚`（`i` 从最外张 0 开始）。
class CreepOptions {
  const CreepOptions({
    this.enabled = false,
    this.paperWeightGsm = 80,
    this.manualSheetThicknessMm,
  });

  /// 是否启用爬移补偿。
  final bool enabled;

  /// 纸张克重（g/m²），默认 80g。
  final double paperWeightGsm;

  /// 手动指定单张纸厚（mm），为空时按克重估算。
  final double? manualSheetThicknessMm;

  /// 80g 胶版纸约 0.1016mm。
  static const double _mmPerGsm = 0.00127;

  /// 单张纸厚（mm）。
  double get sheetThicknessMm =>
      manualSheetThicknessMm ?? paperWeightGsm * _mmPerGsm;

  CreepOptions copyWith({
    bool? enabled,
    double? paperWeightGsm,
    double? manualSheetThicknessMm,
  }) => CreepOptions(
    enabled: enabled ?? this.enabled,
    paperWeightGsm: paperWeightGsm ?? this.paperWeightGsm,
    manualSheetThicknessMm:
        manualSheetThicknessMm ?? this.manualSheetThicknessMm,
  );
}

/// 印刷辅助标记（由 JS 执行层绘制）。
class SheetMarks {
  const SheetMarks({
    this.centerFoldTick = true,
    this.centerCutLine = false,
    this.cornerCropMarks = false,
    this.bleedMm = 0,
  });

  /// 中缝折痕短刻度。
  final bool centerFoldTick;

  /// 中裁叠放的整条裁切虚线。
  final bool centerCutLine;

  /// 四角裁切角线（配合 [bleedMm]）。
  final bool cornerCropMarks;

  /// 出血位（mm）。
  final double bleedMm;

  SheetMarks copyWith({
    bool? centerFoldTick,
    bool? centerCutLine,
    bool? cornerCropMarks,
    double? bleedMm,
  }) => SheetMarks(
    centerFoldTick: centerFoldTick ?? this.centerFoldTick,
    centerCutLine: centerCutLine ?? this.centerCutLine,
    cornerCropMarks: cornerCropMarks ?? this.cornerCropMarks,
    bleedMm: bleedMm ?? this.bleedMm,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'centerFoldTick': centerFoldTick,
    'centerCutLine': centerCutLine,
    'cornerCropMarks': cornerCropMarks,
    'bleedMm': bleedMm,
  };

  /// 各装订模式的推荐标记组合：
  /// * 对折类（骑马钉 / 分帖锁线）→ 中缝折痕刻度；
  /// * 中裁叠放 → 整条裁切虚线（不用折痕刻度）；
  /// * 单面折页 / 厂印直出 → 不画中缝标记。
  factory SheetMarks.forMode(BindingMode mode) => switch (mode) {
    BindingMode.saddleStitch ||
    BindingMode.signatureBooklet => const SheetMarks(),
    BindingMode.cutAndStack => const SheetMarks(centerFoldTick: false, centerCutLine: true),
    BindingMode.frenchFoldSingleSided ||
    BindingMode.directPages => const SheetMarks(centerFoldTick: false),
  };
}

/// 拼版参数。
class ImpositionOptions {
  const ImpositionOptions({
    this.mode = BindingMode.saddleStitch,
    this.flipMode = FlipMode.shortEdge,
    this.sheetWidthMm = 297,
    this.sheetHeightMm = 210,
    this.pageWidthMm = 148.5,
    this.pageHeightMm = 210,
    this.signaturePageCount = 16,
    this.creep = const CreepOptions(),
    this.marks,
    this.blankPagePlacement = BlankPagePlacement.beforeBackCover,
    this.backCoverPageCount = 0,
    this.foldOnRight = false,
  });

  final BindingMode mode;
  final FlipMode flipMode;

  /// 物理纸张宽（默认 A4 横向 297mm）。
  final double sheetWidthMm;

  /// 物理纸张高（默认 A4 横向 210mm）。
  final double sheetHeightMm;

  /// 单个逻辑页宽（默认 A5 148.5mm）。
  final double pageWidthMm;

  /// 单个逻辑页高（默认 A5 210mm）。
  final double pageHeightMm;

  /// 分帖锁线的每帖逻辑页数（8 / 12 / 16 / 20 / 24 / 32）。
  final int signaturePageCount;

  final CreepOptions creep;

  /// 印刷辅助标记；为空时按装订模式取 [SheetMarks.forMode] 的推荐值。
  final SheetMarks? marks;

  final BlankPagePlacement blankPagePlacement;

  /// 解析后的标记组合。
  SheetMarks get effectiveMarks => marks ?? SheetMarks.forMode(mode);

  /// 独立封底的页数（0 表示无独立封底）。
  final int backCoverPageCount;

  /// 单面折页的折口位置：`true` 为折口在右（中式线装），`false` 为折口在左。
  final bool foldOnRight;

  /// 分帖页数白名单。
  static const List<int> allowedSignaturePageCounts = <int>[
    8,
    12,
    16,
    20,
    24,
    32,
  ];

  /// 厂印直出单页预设：纸张 = 成品尺寸 + 2 × 出血，四角裁切角线默认开启。
  factory ImpositionOptions.directPages({
    double pageWidthMm = 148,
    double pageHeightMm = 210,
    double bleedMm = 0,
    bool cornerCropMarks = false,
  }) => ImpositionOptions(
    mode: BindingMode.directPages,
    sheetWidthMm: pageWidthMm + bleedMm * 2,
    sheetHeightMm: pageHeightMm + bleedMm * 2,
    pageWidthMm: pageWidthMm,
    pageHeightMm: pageHeightMm,
    marks: SheetMarks(
      centerFoldTick: false,
      centerCutLine: false,
      cornerCropMarks: cornerCropMarks,
      bleedMm: bleedMm,
    ),
  );

  ImpositionOptions copyWith({
    BindingMode? mode,
    FlipMode? flipMode,
    double? sheetWidthMm,
    double? sheetHeightMm,
    double? pageWidthMm,
    double? pageHeightMm,
    int? signaturePageCount,
    CreepOptions? creep,
    SheetMarks? marks,
    BlankPagePlacement? blankPagePlacement,
    int? backCoverPageCount,
    bool? foldOnRight,
  }) => ImpositionOptions(
    mode: mode ?? this.mode,
    flipMode: flipMode ?? this.flipMode,
    sheetWidthMm: sheetWidthMm ?? this.sheetWidthMm,
    sheetHeightMm: sheetHeightMm ?? this.sheetHeightMm,
    pageWidthMm: pageWidthMm ?? this.pageWidthMm,
    pageHeightMm: pageHeightMm ?? this.pageHeightMm,
    signaturePageCount: signaturePageCount ?? this.signaturePageCount,
    creep: creep ?? this.creep,
    marks: marks ?? this.marks,
    blankPagePlacement: blankPagePlacement ?? this.blankPagePlacement,
    backCoverPageCount: backCoverPageCount ?? this.backCoverPageCount,
    foldOnRight: foldOnRight ?? this.foldOnRight,
  );

  /// 参数校验，非法组合直接抛 [ArgumentError]，避免静默产生错版。
  void validate() {
    if (sheetWidthMm <= 0 || sheetHeightMm <= 0) {
      throw ArgumentError('纸张尺寸必须为正数: $sheetWidthMm × $sheetHeightMm');
    }
    if (pageWidthMm <= 0 || pageHeightMm <= 0) {
      throw ArgumentError('逻辑页尺寸必须为正数: $pageWidthMm × $pageHeightMm');
    }
    if (mode == BindingMode.signatureBooklet &&
        !allowedSignaturePageCounts.contains(signaturePageCount)) {
      throw ArgumentError.value(
        signaturePageCount,
        'signaturePageCount',
        '每帖页数只能是 ${allowedSignaturePageCounts.join(" / ")}',
      );
    }
    if (backCoverPageCount < 0) {
      throw ArgumentError.value(backCoverPageCount, 'backCoverPageCount', '不能为负数');
    }
    if (creep.paperWeightGsm <= 0) {
      throw ArgumentError.value(creep.paperWeightGsm, 'paperWeightGsm', '必须为正数');
    }
    final marks = effectiveMarks;
    if (marks.bleedMm < 0) {
      throw ArgumentError.value(marks.bleedMm, 'bleedMm', '不能为负数');
    }
  }
}
