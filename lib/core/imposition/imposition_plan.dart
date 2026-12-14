// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'imposition_options.dart';

/// 拼版后的一张物理纸上的一个落位（左槽 / 右槽）。
class ImpositionSlot {
  const ImpositionSlot({
    required this.column,
    required this.pageNumber,
    required this.xMm,
    required this.yMm,
    required this.widthMm,
    required this.heightMm,
    this.offsetXMm = 0,
    this.offsetYMm = 0,
    this.rotation = 0,
  });

  /// 0 = 左槽，1 = 右槽。
  final int column;

  /// 1-based 逻辑页码；`null` 表示空白补页（JS 执行层直接跳过）。
  final int? pageNumber;

  /// 槽位左下角 X（mm），PDF 坐标系原点在左下角。
  final double xMm;

  /// 槽位左下角 Y（mm）。
  final double yMm;

  final double widthMm;
  final double heightMm;

  /// 爬移补偿横向偏移（mm），正值向右。
  final double offsetXMm;

  /// 纵向偏移（mm），正值向上。
  final double offsetYMm;

  /// 页面旋转角度（0 / 180）。
  final int rotation;

  bool get isBlank => pageNumber == null;

  bool get isLeftColumn => column == 0;

  Map<String, Object?> toJson() => <String, Object?>{
    'column': column,
    'pageNumber': pageNumber,
    'xMm': xMm,
    'yMm': yMm,
    'widthMm': widthMm,
    'heightMm': heightMm,
    'offsetXMm': offsetXMm,
    'offsetYMm': offsetYMm,
    'rotation': rotation,
  };

  ImpositionSlot copyWith({
    int? column,
    int? pageNumber,
    double? xMm,
    double? yMm,
    double? widthMm,
    double? heightMm,
    double? offsetXMm,
    double? offsetYMm,
    int? rotation,
  }) => ImpositionSlot(
    column: column ?? this.column,
    pageNumber: pageNumber ?? this.pageNumber,
    xMm: xMm ?? this.xMm,
    yMm: yMm ?? this.yMm,
    widthMm: widthMm ?? this.widthMm,
    heightMm: heightMm ?? this.heightMm,
    offsetXMm: offsetXMm ?? this.offsetXMm,
    offsetYMm: offsetYMm ?? this.offsetYMm,
    rotation: rotation ?? this.rotation,
  );

  @override
  String toString() =>
      'Slot(${isLeftColumn ? "L" : "R"}, page=$pageNumber, '
      '${xMm}mm+${offsetXMm}mm)';
}

/// 拼版后的一张物理纸的某一面。
class ImpositionSheet {
  const ImpositionSheet({
    required this.index,
    required this.signatureIndex,
    required this.sheetInSignature,
    required this.side,
    required this.rotate180,
    required this.slots,
  });

  /// 输出顺序（0 起），正面 / 背面交替排列。
  final int index;

  /// 所属帖序号（0 起）；骑马钉 / 中裁叠放 / 单面折页恒为 0。
  final int signatureIndex;

  /// 帖内第几张纸（0 = 该帖最外张）。
  final int sheetInSignature;

  final SheetSide side;

  /// 背面是否整页旋转 180°（长边翻转）。
  final bool rotate180;

  final List<ImpositionSlot> slots;

  bool get isFront => side == SheetSide.front;

  ImpositionSlot? get leftSlot =>
      slots.isEmpty ? null : slots.firstWhere((slot) => slot.isLeftColumn, orElse: () => slots.first);

  ImpositionSlot? get rightSlot => slots.isEmpty
      ? null
      : slots.firstWhere((slot) => !slot.isLeftColumn, orElse: () => slots.last);

  /// 该面的页码列表（从左到右，空白为 null）。
  List<int?> get pageNumbers =>
      slots.map((slot) => slot.pageNumber).toList(growable: false);

  Map<String, Object?> toJson() => <String, Object?>{
    'index': index,
    'signatureIndex': signatureIndex,
    'sheetInSignature': sheetInSignature,
    'side': side.id,
    'rotate180': rotate180,
    'slots': slots.map((slot) => slot.toJson()).toList(growable: false),
  };

  @override
  String toString() =>
      'Sheet(#$index ${side.id}, sig=$signatureIndex/$sheetInSignature, '
      'pages=$pageNumbers, rotate180=$rotate180)';
}

/// 拼版方案：纯 Dart 计算结果，不含任何 PDF 二进制细节。
class ImpositionPlan {
  const ImpositionPlan({
    required this.logicalPageCount,
    required this.paddedPageCount,
    required this.sheetCount,
    required this.sheetWidthMm,
    required this.sheetHeightMm,
    required this.pageWidthMm,
    required this.pageHeightMm,
    required this.mode,
    required this.flipMode,
    required this.marks,
    required this.sheets,
    this.signaturePaddedCounts = const <int>[],
  });

  /// 阶段一输出的逻辑页总数 N。
  final int logicalPageCount;

  /// 补齐空白后的页数 P。
  final int paddedPageCount;

  /// 物理纸张张数 S。
  final int sheetCount;

  final double sheetWidthMm;
  final double sheetHeightMm;
  final double pageWidthMm;
  final double pageHeightMm;

  final BindingMode mode;
  final FlipMode flipMode;
  final SheetMarks marks;

  final List<ImpositionSheet> sheets;

  /// 分帖锁线时每帖补齐后的页数；其它模式为空列表。
  final List<int> signaturePaddedCounts;

  /// 空白补页数量。
  int get blankPageCount => paddedPageCount - logicalPageCount;

  /// 双面打印需要的物理面数（每张纸 2 面）。
  int get sideCount => sheets.length;

  int get signatureCount => signaturePaddedCounts.length;

  /// 所有落位的页码（含空白），按输出顺序。
  List<int?> get allPageNumbers => <int?>[
    for (final sheet in sheets)
      for (final slot in sheet.slots) slot.pageNumber,
  ];

  /// 实际参与绘制的页码（已剔除空白）。
  List<int> get printedPageNumbers =>
      allPageNumbers.whereType<int>().toList(growable: false);

  ImpositionSheet? sheetAt(int index) =>
      index >= 0 && index < sheets.length ? sheets[index] : null;

  /// 某一张物理纸的正反面。
  List<ImpositionSheet> sheetsForPhysicalSheet(int physicalIndex) {
    final frontIndex = physicalIndex * 2;
    final backIndex = frontIndex + 1;
    return <ImpositionSheet>[
      if (frontIndex < sheets.length) sheets[frontIndex],
      if (backIndex < sheets.length) sheets[backIndex],
    ];
  }

  /// 供 `assets/js/impose.js` 消费的 JSON 契约。
  Map<String, Object?> toJson() => <String, Object?>{
    'sheetWidthMm': sheetWidthMm,
    'sheetHeightMm': sheetHeightMm,
    'pageWidthMm': pageWidthMm,
    'pageHeightMm': pageHeightMm,
    'mode': mode.id,
    'flipMode': flipMode.id,
    'logicalPageCount': logicalPageCount,
    'paddedPageCount': paddedPageCount,
    'sheetCount': sheetCount,
    'blankPageCount': blankPageCount,
    'marks': marks.toJson(),
    'sheets': sheets.map((sheet) => sheet.toJson()).toList(growable: false),
  };

  @override
  String toString() =>
      'ImpositionPlan(${mode.id}, N=$logicalPageCount → P=$paddedPageCount, '
      'S=$sheetCount, flip=${flipMode.id})';
}
