// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:math' as math;

import 'imposition_options.dart';
import 'imposition_plan.dart';

/// 拼版规划层：纯函数，输入逻辑页数与装订参数，输出确定性的 [ImpositionPlan]。
///
/// 四种装订公式（SPEC 5.2）：
///
/// | 模式 | 补白 | 第 i 张正面 | 第 i 张背面 |
/// | --- | --- | --- | --- |
/// | 骑马钉 | `ceil(N/4)*4` | `[P-2i, 2i+1]` | `[2i+2, P-2i-1]` |
/// | 分帖锁线 | 每帖 `ceil(Q/4)*4` | 帖内套用骑马钉 | 帖内套用骑马钉 |
/// | 中裁叠放 | `ceil(N/4)*4` | `[2i+1, H+2i+1]` | `[H+2i+2, 2i+2]` |
/// | 单面折页 | `ceil(N/2)*2` | `[2i+2, 2i+1]`（仅单面） | — |
///
/// 长边翻转只影响背面的 [ImpositionSheet.rotate180]（由 JS 执行层整页旋转），
/// 槽位顺序与爬移方向不变，避免「Dart 和 JS 各转一次」的经典错版。
class ImpositionPlanner {
  const ImpositionPlanner._();

  /// 生成拼版方案。
  ///
  /// [logicalPageCount] 为阶段一输出的逻辑总页数 N（从 1 开始计数）。
  static ImpositionPlan plan(
    int logicalPageCount, {
    ImpositionOptions options = const ImpositionOptions(),
  }) {
    if (logicalPageCount < 0) {
      throw ArgumentError.value(logicalPageCount, 'logicalPageCount', '页数不能为负数');
    }
    options.validate();

    final backCover = math.min(options.backCoverPageCount, logicalPageCount);
    final signaturePads = options.mode == BindingMode.signatureBooklet
        ? _signaturePads(logicalPageCount, options.signaturePageCount)
        : const <int>[];

    final paddedPageCount = switch (options.mode) {
      BindingMode.saddleStitch => _padToMultiple(logicalPageCount, 4),
      BindingMode.cutAndStack => _padToMultiple(logicalPageCount, 4),
      BindingMode.frenchFoldSingleSided => _padToMultiple(logicalPageCount, 2),
      BindingMode.signatureBooklet =>
        signaturePads.fold<int>(0, (sum, value) => sum + value),
      BindingMode.directPages => logicalPageCount,
    };

    final mapper = _PageMapper(
      logicalPageCount: logicalPageCount,
      paddedPageCount: paddedPageCount,
      backCoverPageCount: backCover,
      placement: options.blankPagePlacement,
    );

    final layout = _SheetLayout.fromOptions(options);

    return switch (options.mode) {
      BindingMode.saddleStitch =>
        _saddleStitch(logicalPageCount, paddedPageCount, options, mapper, layout),
      BindingMode.cutAndStack =>
        _cutAndStack(logicalPageCount, paddedPageCount, options, mapper, layout),
      BindingMode.frenchFoldSingleSided =>
        _frenchFold(logicalPageCount, paddedPageCount, options, mapper, layout),
      BindingMode.signatureBooklet => _signatureBooklet(
        logicalPageCount,
        paddedPageCount,
        options,
        mapper,
        layout,
        signaturePads,
      ),
      BindingMode.directPages =>
        _directPages(logicalPageCount, options, layout),
    };
  }

  // ---------------------------------------------------------------------------
  // 四种装订 + 直出
  // ---------------------------------------------------------------------------

  static ImpositionPlan _saddleStitch(
    int n,
    int p,
    ImpositionOptions options,
    _PageMapper mapper,
    _SheetLayout layout,
  ) {
    final sheetCount = p ~/ 4;
    final sheets = <ImpositionSheet>[];
    for (var i = 0; i < sheetCount; i++) {
      final creep = _creepFor(i, sheetCount, options.creep);
      sheets.add(
        layout.face(
          index: sheets.length,
          signatureIndex: 0,
          sheetInSignature: i,
          side: SheetSide.front,
          pageNumbers: <int?>[mapper.at(p - 2 * i), mapper.at(2 * i + 1)],
          creepMm: creep,
        ),
      );
      sheets.add(
        layout.face(
          index: sheets.length,
          signatureIndex: 0,
          sheetInSignature: i,
          side: SheetSide.back,
          pageNumbers: <int?>[mapper.at(2 * i + 2), mapper.at(p - 2 * i - 1)],
          creepMm: creep,
        ),
      );
    }
    return ImpositionPlan(
      logicalPageCount: n,
      paddedPageCount: p,
      sheetCount: sheetCount,
      sheetWidthMm: options.sheetWidthMm,
      sheetHeightMm: options.sheetHeightMm,
      pageWidthMm: options.pageWidthMm,
      pageHeightMm: options.pageHeightMm,
      mode: options.mode,
      flipMode: options.flipMode,
      marks: options.effectiveMarks,
      sheets: List<ImpositionSheet>.unmodifiable(sheets),
    );
  }

  static ImpositionPlan _cutAndStack(
    int n,
    int p,
    ImpositionOptions options,
    _PageMapper mapper,
    _SheetLayout layout,
  ) {
    final sheetCount = p ~/ 4;
    final half = p ~/ 2;
    final sheets = <ImpositionSheet>[];
    for (var i = 0; i < sheetCount; i++) {
      sheets.add(
        layout.face(
          index: sheets.length,
          signatureIndex: 0,
          sheetInSignature: i,
          side: SheetSide.front,
          pageNumbers: <int?>[
            mapper.at(2 * i + 1),
            mapper.at(half + 2 * i + 1),
          ],
        ),
      );
      sheets.add(
        layout.face(
          index: sheets.length,
          signatureIndex: 0,
          sheetInSignature: i,
          side: SheetSide.back,
          pageNumbers: <int?>[
            mapper.at(half + 2 * i + 2),
            mapper.at(2 * i + 2),
          ],
        ),
      );
    }
    return ImpositionPlan(
      logicalPageCount: n,
      paddedPageCount: p,
      sheetCount: sheetCount,
      sheetWidthMm: options.sheetWidthMm,
      sheetHeightMm: options.sheetHeightMm,
      pageWidthMm: options.pageWidthMm,
      pageHeightMm: options.pageHeightMm,
      mode: options.mode,
      flipMode: options.flipMode,
      marks: options.effectiveMarks,
      sheets: List<ImpositionSheet>.unmodifiable(sheets),
    );
  }

  static ImpositionPlan _frenchFold(
    int n,
    int p,
    ImpositionOptions options,
    _PageMapper mapper,
    _SheetLayout layout,
  ) {
    final sheetCount = p ~/ 2;
    final sheets = <ImpositionSheet>[];
    for (var i = 0; i < sheetCount; i++) {
      // 折口在左：[2i+2 | 2i+1]；折口在右（中式线装）镜像为 [2i+1 | 2i+2]。
      final pages = options.foldOnRight
          ? <int?>[mapper.at(2 * i + 1), mapper.at(2 * i + 2)]
          : <int?>[mapper.at(2 * i + 2), mapper.at(2 * i + 1)];
      sheets.add(
        layout.face(
          index: sheets.length,
          signatureIndex: 0,
          sheetInSignature: i,
          side: SheetSide.front,
          pageNumbers: pages,
        ),
      );
    }
    return ImpositionPlan(
      logicalPageCount: n,
      paddedPageCount: p,
      sheetCount: sheetCount,
      sheetWidthMm: options.sheetWidthMm,
      sheetHeightMm: options.sheetHeightMm,
      pageWidthMm: options.pageWidthMm,
      pageHeightMm: options.pageHeightMm,
      mode: options.mode,
      flipMode: options.flipMode,
      marks: options.effectiveMarks,
      sheets: List<ImpositionSheet>.unmodifiable(sheets),
    );
  }

  static ImpositionPlan _signatureBooklet(
    int n,
    int p,
    ImpositionOptions options,
    _PageMapper mapper,
    _SheetLayout layout,
    List<int> signaturePads,
  ) {
    final sheets = <ImpositionSheet>[];
    var base = 0;
    for (var sig = 0; sig < signaturePads.length; sig++) {
      final signaturePages = signaturePads[sig];
      final sheetsInSignature = signaturePages ~/ 4;
      for (var i = 0; i < sheetsInSignature; i++) {
        final creep = _creepFor(i, sheetsInSignature, options.creep);
        sheets.add(
          layout.face(
            index: sheets.length,
            signatureIndex: sig,
            sheetInSignature: i,
            side: SheetSide.front,
            pageNumbers: <int?>[
              mapper.at(base + signaturePages - 2 * i),
              mapper.at(base + 2 * i + 1),
            ],
            creepMm: creep,
          ),
        );
        sheets.add(
          layout.face(
            index: sheets.length,
            signatureIndex: sig,
            sheetInSignature: i,
            side: SheetSide.back,
            pageNumbers: <int?>[
              mapper.at(base + 2 * i + 2),
              mapper.at(base + signaturePages - 2 * i - 1),
            ],
            creepMm: creep,
          ),
        );
      }
      base += signaturePages;
    }
    return ImpositionPlan(
      logicalPageCount: n,
      paddedPageCount: p,
      sheetCount: p ~/ 4,
      sheetWidthMm: options.sheetWidthMm,
      sheetHeightMm: options.sheetHeightMm,
      pageWidthMm: options.pageWidthMm,
      pageHeightMm: options.pageHeightMm,
      mode: options.mode,
      flipMode: options.flipMode,
      marks: options.effectiveMarks,
      sheets: List<ImpositionSheet>.unmodifiable(sheets),
      signaturePaddedCounts: List<int>.unmodifiable(signaturePads),
    );
  }

  static ImpositionPlan _directPages(
    int n,
    ImpositionOptions options,
    _SheetLayout layout,
  ) {
    final sheets = <ImpositionSheet>[];
    for (var i = 0; i < n; i++) {
      sheets.add(
        layout.face(
          index: i,
          signatureIndex: 0,
          sheetInSignature: i,
          side: SheetSide.front,
          pageNumbers: <int?>[i + 1],
          singleSlot: true,
        ),
      );
    }
    return ImpositionPlan(
      logicalPageCount: n,
      paddedPageCount: n,
      sheetCount: n,
      sheetWidthMm: options.sheetWidthMm,
      sheetHeightMm: options.sheetHeightMm,
      pageWidthMm: options.pageWidthMm,
      pageHeightMm: options.pageHeightMm,
      mode: options.mode,
      flipMode: options.flipMode,
      marks: options.effectiveMarks,
      sheets: List<ImpositionSheet>.unmodifiable(sheets),
    );
  }

  // ---------------------------------------------------------------------------
  // 辅助计算
  // ---------------------------------------------------------------------------

  /// 向上补齐到 [multiple] 的整数倍。
  static int _padToMultiple(int value, int multiple) {
    if (value <= 0) return 0;
    return ((value + multiple - 1) ~/ multiple) * multiple;
  }

  /// 分帖锁线：把 `1..N` 按每帖 Q 页切分，最后一帖只补齐到 4 的倍数。
  static List<int> _signaturePads(int pageCount, int signaturePageCount) {
    final pads = <int>[];
    var remaining = pageCount;
    while (remaining > 0) {
      final take = remaining >= signaturePageCount
          ? signaturePageCount
          : remaining;
      pads.add(_padToMultiple(take, 4));
      remaining -= take;
    }
    return pads;
  }

  /// 爬移补偿：外层最小、内层最大，逐张递增一个纸厚。
  ///
  /// `i` 为帖内张序号（0 = 最外张），`sheetCount` 为该帖总张数。
  /// 只有对折类装订（骑马钉 / 分帖锁线）才需要补偿。
  static double _creepFor(int i, int sheetCount, CreepOptions creep) {
    if (!creep.enabled || sheetCount <= 1) return 0;
    final thickness = creep.sheetThicknessMm;
    if (thickness <= 0) return 0;
    return i * thickness;
  }
}

/// 逻辑页序号 → 源页码的映射（处理空白补页与独立封底）。
class _PageMapper {
  _PageMapper({
    required this.logicalPageCount,
    required this.paddedPageCount,
    required this.backCoverPageCount,
    required this.placement,
  });

  final int logicalPageCount;
  final int paddedPageCount;
  final int backCoverPageCount;
  final BlankPagePlacement placement;

  /// [seq] 为补齐序列中的序号（1-based）。返回 null 表示该位置为空白页。
  int? at(int seq) {
    if (seq < 1 || seq > paddedPageCount) return null;

    final useBackCoverChunk =
        placement == BlankPagePlacement.beforeBackCover && backCoverPageCount > 0;
    if (!useBackCoverChunk) {
      return seq <= logicalPageCount ? seq : null;
    }

    final contentPages = logicalPageCount - backCoverPageCount;
    if (seq <= contentPages) return seq;
    final backCoverStart = paddedPageCount - backCoverPageCount + 1;
    if (seq >= backCoverStart) {
      return contentPages + (seq - backCoverStart) + 1;
    }
    return null;
  }
}

/// 槽位几何计算：纸张内的起始坐标、旋转标记、爬移方向。
class _SheetLayout {
  const _SheetLayout({
    required this.options,
    required this.startX,
    required this.startY,
  });

  factory _SheetLayout.fromOptions(ImpositionOptions options) {
    final twoPageWidth = options.pageWidthMm * 2;
    return _SheetLayout(
      options: options,
      startX: (options.sheetWidthMm - twoPageWidth) / 2,
      startY: (options.sheetHeightMm - options.pageHeightMm) / 2,
    );
  }

  final ImpositionOptions options;

  /// 左侧槽位的 X（mm），使两页整体在纸张内水平居中。
  final double startX;

  /// 槽位的 Y（mm），垂直居中。
  final double startY;

  /// 构造一张纸的一面。
  ///
  /// [singleSlot] 为 true 时（厂印直出）只有一个居中槽位。
  ImpositionSheet face({
    required int index,
    required int signatureIndex,
    required int sheetInSignature,
    required SheetSide side,
    required List<int?> pageNumbers,
    double creepMm = 0,
    bool singleSlot = false,
  }) {
    final rotate180 =
        !singleSlot && options.flipMode == FlipMode.longEdge && side == SheetSide.back;

    final slots = <ImpositionSlot>[];
    for (var column = 0; column < pageNumbers.length; column++) {
      final pageNumber = pageNumbers[column];
      final x = singleSlot
          ? (options.sheetWidthMm - options.pageWidthMm) / 2
          : startX + column * options.pageWidthMm;
      slots.add(
        ImpositionSlot(
          column: column,
          pageNumber: pageNumber,
          xMm: x,
          yMm: startY,
          widthMm: options.pageWidthMm,
          heightMm: options.pageHeightMm,
          offsetXMm: pageNumber == null
              ? 0
              : (column == 0 ? creepMm : -creepMm),
          offsetYMm: 0,
          rotation: 0,
        ),
      );
    }

    return ImpositionSheet(
      index: index,
      signatureIndex: signatureIndex,
      sheetInSignature: sheetInSignature,
      side: side,
      rotate180: rotate180,
      slots: List<ImpositionSlot>.unmodifiable(slots),
    );
  }
}
