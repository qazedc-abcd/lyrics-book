// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/imposition/imposition_options.dart';
import '../../core/imposition/imposition_plan.dart';
import '../theme.dart';
import 'common.dart';

/// 装订图例所需的数据快照（由 ImpositionPlan 或预估 N 生成）。
class BindingLegendData {
  const BindingLegendData({
    required this.mode,
    required this.flipMode,
    required this.logicalPageCount,
    required this.paddedPageCount,
    required this.sheetCount,
    required this.blankPageCount,
    required this.frontPages,
    required this.backPages,
    this.sheetWidthMm = 297,
    this.sheetHeightMm = 210,
  });

  final BindingMode mode;
  final FlipMode flipMode;
  final int logicalPageCount;
  final int paddedPageCount;
  final int sheetCount;
  final int blankPageCount;

  /// 物理纸张尺寸（mm），用于汇总文案里的纸张名称（如 A4）。
  final double sheetWidthMm;
  final double sheetHeightMm;

  /// 第 1 张纸正面的 [左, 右] 页码（null = 空白）。
  final List<int?> frontPages;

  /// 第 1 张纸背面的 [左, 右] 页码；单面折页为空。
  final List<int?> backPages;

  static const BindingLegendData empty = BindingLegendData(
    mode: BindingMode.saddleStitch,
    flipMode: FlipMode.shortEdge,
    logicalPageCount: 0,
    paddedPageCount: 0,
    sheetCount: 0,
    blankPageCount: 0,
    frontPages: <int?>[],
    backPages: <int?>[],
  );

  factory BindingLegendData.fromPlan(ImpositionPlan plan) {
    final pair = plan.sheetCount == 0
        ? const <ImpositionSheet>[]
        : plan.sheetsForPhysicalSheet(0);
    ImpositionSheet? front;
    ImpositionSheet? back;
    for (final sheet in pair) {
      if (sheet.isFront) {
        front ??= sheet;
      } else {
        back ??= sheet;
      }
    }
    return BindingLegendData(
      mode: plan.mode,
      flipMode: plan.flipMode,
      logicalPageCount: plan.logicalPageCount,
      paddedPageCount: plan.paddedPageCount,
      sheetCount: plan.sheetCount,
      blankPageCount: plan.blankPageCount,
      frontPages: front?.pageNumbers ?? const <int?>[],
      backPages: back?.pageNumbers ?? const <int?>[],
      sheetWidthMm: plan.sheetWidthMm,
      sheetHeightMm: plan.sheetHeightMm,
    );
  }

  bool get hasBackSide => backPages.isNotEmpty;

  /// 纸张名称（A4 / A3 / A5），识别不出时回退为毫米尺寸。
  String get sheetLabel {
    final longSide = math.max(sheetWidthMm, sheetHeightMm);
    final shortSide = math.min(sheetWidthMm, sheetHeightMm);
    bool near(double a, double b) => (a - b).abs() <= 2;
    if (near(longSide, 297) && near(shortSide, 210)) return 'A4';
    if (near(longSide, 420) && near(shortSide, 297)) return 'A3';
    if (near(longSide, 210) && near(shortSide, 148)) return 'A5';
    return '${sheetWidthMm.toStringAsFixed(0)}×${sheetHeightMm.toStringAsFixed(0)} mm';
  }

  /// 精简翻面说明。
  String get flipSummary =>
      flipMode == FlipMode.longEdge ? '长边翻转 180°' : '短边翻转不旋转';

  /// 读屏用翻面说明。
  String get flipSemantic =>
      flipMode == FlipMode.longEdge ? '长边翻转（背面旋转 180°）' : '短边翻转（背面不旋转）';
}

/// 把 [左, 右] 页码格式化为 `8 | 1`（空白显示“空白”）。
String formatLegendPages(List<int?> pages) {
  if (pages.isEmpty) return '—';
  return pages.map((p) => p?.toString() ?? '空白').join(' | ');
}

/// 图例下方的 1~2 行精简汇总，替代原来重复正反面页码的多行文字。
String bindingSummaryText(BindingLegendData data) =>
    '需 ${data.sheetCount} 张 ${data.sheetLabel} · 补白 ${data.blankPageCount} 页 · '
    '预估 ${data.logicalPageCount} 页 · ${data.flipSummary}';

/// 第 1 张纸落位示意图的读屏文案。
String sheetPlacementSemanticLabel(BindingLegendData data) {
  final front = '正面 ${formatLegendPages(data.frontPages)}';
  final back = data.hasBackSide
      ? '背面 ${formatLegendPages(data.backPages)}'
      : '单面打印';
  return '第 1 张纸落位：$front，$back，${data.flipSemantic}';
}

/// 4 格装订方式选择器：4 格等宽自适应，点选即切换装订模式。
class BindingModeSelector extends StatelessWidget {
  const BindingModeSelector({
    super.key,
    required this.data,
    this.onModeSelected,
  });

  final BindingLegendData data;
  final ValueChanged<BindingMode>? onModeSelected;

  static const List<BindingMode> modes = <BindingMode>[
    BindingMode.saddleStitch,
    BindingMode.signatureBooklet,
    BindingMode.cutAndStack,
    BindingMode.frenchFoldSingleSided,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      key: const ValueKey('binding-mode-selector'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (var i = 0; i < modes.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _ModeOption(
              mode: modes[i],
              selected: data.mode == modes[i],
              colors: scheme,
              onTap: onModeSelected == null
                  ? null
                  : () => onModeSelected!(modes[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.mode,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final BindingMode mode;
  final bool selected;
  final ColorScheme colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fallback = Theme.of(context).textTheme.bodyMedium?.fontFamilyFallback;
    final cjk = (fallback != null && fallback.isNotEmpty)
        ? fallback.first
        : LyricsBookTheme.defaultCjkFontFamily;
    final border = selected
        ? BorderSide(color: colors.primary, width: 1.6)
        : BorderSide(color: colors.outlineVariant);
    return Semantics(
      button: true,
      selected: selected,
      label: '装订方式 ${mode.label}',
      child: Material(
        color: selected
            ? colors.primary.withValues(alpha: 0.10)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: border,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('binding-mode-option-${mode.name}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 5, 4, 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  height: 44,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: BindingStructurePainter(
                      mode: mode,
                      colors: colors,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    mode.label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontFamily: cjk,
                      fontFamilyFallback: fallback,
                      fontSize: 11,
                      height: 1.2,
                      color: selected ? colors.primary : colors.onSurface,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 当前选中模式的放大结构图（宽屏右侧预览面板使用）。
class BindingStructurePreview extends StatelessWidget {
  const BindingStructurePreview({super.key, required this.data});

  final BindingLegendData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      key: const ValueKey('binding-structure-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '当前模式 · ${data.mode.label}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '结构放大',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 156,
          child: CustomPaint(
            key: const ValueKey('binding-structure-diagram'),
            painter: BindingStructurePainter(mode: data.mode, colors: scheme),
          ),
        ),
      ],
    );
  }
}

/// 第 1 张纸落位示意图：正反面槽位页码 + 随翻面方式变化的箭头。
class BindingSheetPlacement extends StatelessWidget {
  const BindingSheetPlacement({super.key, required this.data});

  final BindingLegendData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final fallback = textTheme.bodyMedium?.fontFamilyFallback;
    final fontFamily = (fallback != null && fallback.isNotEmpty)
        ? fallback.first
        : LyricsBookTheme.defaultCjkFontFamily;
    return Column(
      key: const ValueKey('binding-sheet-placement'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          '第 1 张纸落位',
          style: textTheme.labelMedium?.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = BindingSheetPainter.preferredHeight(
              width,
              hasBack: data.hasBackSide,
            );
            return Semantics(
              label: sheetPlacementSemanticLabel(data),
              child: SizedBox(
                height: height,
                width: width,
                child: CustomPaint(
                  key: const ValueKey('binding-sheet-diagram'),
                  painter: BindingSheetPainter(
                    data: data,
                    colors: scheme,
                    fontFamily: fontFamily,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// 图例下方的 1~2 行精简汇总。
class BindingSummaryText extends StatelessWidget {
  const BindingSummaryText({super.key, required this.data});

  final BindingLegendData data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      bindingSummaryText(data),
      key: const ValueKey('binding-legend-summary'),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
    );
  }
}

/// 宽屏右侧预览面板：只保留当前模式的放大结构图与第 1 张纸落位图。
class BindingPreviewPanel extends StatelessWidget {
  const BindingPreviewPanel({super.key, required this.data});

  final BindingLegendData data;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('binding-preview-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaperCard(
          padding: const EdgeInsets.all(14),
          child: BindingStructurePreview(data: data),
        ),
        const SizedBox(height: 12),
        PaperCard(
          padding: const EdgeInsets.all(14),
          child: BindingSheetPlacement(data: data),
        ),
      ],
    );
  }
}

/// 单个装订模式的结构示意图（同一套绘图用来画小缩略图与放大图）。
class BindingStructurePainter extends CustomPainter {
  const BindingStructurePainter({required this.mode, required this.colors});

  final BindingMode mode;
  final ColorScheme colors;

  static const Size logicalSize = Size(100, 84);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.min(
      size.width / logicalSize.width,
      size.height / logicalSize.height,
    );
    final dx = (size.width - logicalSize.width * scale) / 2;
    final dy = (size.height - logicalSize.height * scale) / 2;
    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);
    final area = Rect.fromLTWH(
      4,
      4,
      logicalSize.width - 8,
      logicalSize.height - 8,
    );
    final paper = colors.surfaceContainerLowest;
    final line = colors.outline;
    final accent = colors.primary;
    switch (mode) {
      case BindingMode.saddleStitch:
        _drawSaddleThumb(canvas, area, paper, line, accent);
      case BindingMode.signatureBooklet:
        _drawSignatureThumb(canvas, area, paper, line, accent);
      case BindingMode.cutAndStack:
        _drawCutThumb(canvas, area, paper, line, accent);
      case BindingMode.frenchFoldSingleSided:
        _drawFrenchThumb(canvas, area, paper, line, accent);
      case BindingMode.directPages:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant BindingStructurePainter oldDelegate) =>
      oldDelegate.mode != mode || oldDelegate.colors != colors;
}

/// 第 1 张纸正反面落位画笔：正反面槽位页码与翻面箭头。
class BindingSheetPainter extends CustomPainter {
  BindingSheetPainter({
    required this.data,
    required this.colors,
    this.fontFamily = LyricsBookTheme.defaultCjkFontFamily,
  });

  final BindingLegendData data;
  final ColorScheme colors;
  final String fontFamily;

  static const double _padH = 6;
  static const double _gap = 34;
  static const double _sheetTop = 24;
  static const double _bottomPad = 4;
  static const double _singleBottomPad = 20;
  static const double _maxSingleWidth = 170;

  /// 单张纸在该画布宽度下的宽度。
  static double sheetWidthFor(double width, {required bool hasBack}) {
    if (hasBack) {
      return math.max(20.0, (width - _padH * 2 - _gap) / 2);
    }
    return math.min(math.max(20.0, width - _padH * 2), _maxSingleWidth);
  }

  /// 该画布宽度下应分配的高度。
  static double preferredHeight(double width, {required bool hasBack}) {
    final sheetWidth = sheetWidthFor(width, hasBack: hasBack);
    final sheetHeight = sheetWidth * 210 / 297;
    return _sheetTop + sheetHeight + (hasBack ? _bottomPad : _singleBottomPad);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ink = colors.onSurface;
    final line = colors.outline;
    final paper = colors.surfaceContainerLowest;
    final accent = colors.primary;
    final muted = colors.onSurfaceVariant;
    final hasBack = data.hasBackSide;
    final width = sheetWidthFor(size.width, hasBack: hasBack);
    final sheetHeight = width * 210 / 297;
    final frontRect = hasBack
        ? Rect.fromLTWH(_padH, _sheetTop, width, sheetHeight)
        : Rect.fromLTWH(
            (size.width - width) / 2,
            _sheetTop,
            width,
            sheetHeight,
          );

    _paintDiagramText(
      canvas,
      '正面',
      Offset(frontRect.center.dx, 8),
      fontSize: 10,
      color: ink,
      maxWidth: frontRect.width,
      fontFamily: fontFamily,
    );
    _drawSheet(
      canvas,
      frontRect,
      data.frontPages,
      paper: paper,
      line: line,
      ink: ink,
      muted: muted,
      showFoldTick: data.mode != BindingMode.frenchFoldSingleSided,
      slotFill: colors.surfaceContainerLow,
      slotBorder: colors.outlineVariant,
      fontFamily: fontFamily,
    );

    if (hasBack) {
      final backRect = Rect.fromLTWH(
        _padH + width + _gap,
        _sheetTop,
        width,
        sheetHeight,
      );
      _paintDiagramText(
        canvas,
        '背面',
        Offset(backRect.center.dx, 8),
        fontSize: 10,
        color: ink,
        maxWidth: backRect.width,
        fontFamily: fontFamily,
      );
      _drawSheet(
        canvas,
        backRect,
        data.backPages,
        paper: paper,
        line: line,
        ink: ink,
        muted: muted,
        showFoldTick: data.mode != BindingMode.frenchFoldSingleSided,
        slotFill: colors.surfaceContainerLow,
        slotBorder: colors.outlineVariant,
        fontFamily: fontFamily,
      );

      // 短边翻转 = 横向双向箭头；长边翻转 = 纵向双向箭头。
      final center = Offset(
        _padH + width + _gap / 2,
        _sheetTop + sheetHeight / 2,
      );
      final vertical = data.flipMode == FlipMode.longEdge;
      _drawDoubleArrow(
        canvas,
        center,
        vertical: vertical,
        color: accent,
        halfLength: vertical ? 14 : 11,
      );
      _paintDiagramText(
        canvas,
        vertical ? '长' : '短',
        Offset(center.dx, center.dy + 16),
        fontSize: 9,
        color: muted,
        fontFamily: fontFamily,
      );
    } else {
      _paintDiagramText(
        canvas,
        '仅打印正面（单面）',
        Offset(frontRect.center.dx, frontRect.bottom + 11),
        fontSize: 9,
        color: muted,
        maxWidth: size.width - 12,
        fontFamily: fontFamily,
      );
    }
  }

  @override
  bool shouldRepaint(covariant BindingSheetPainter oldDelegate) {
    final a = oldDelegate.data;
    final b = data;
    return oldDelegate.colors != colors ||
        oldDelegate.fontFamily != fontFamily ||
        a.mode != b.mode ||
        a.flipMode != b.flipMode ||
        a.logicalPageCount != b.logicalPageCount ||
        a.paddedPageCount != b.paddedPageCount ||
        a.sheetCount != b.sheetCount ||
        a.blankPageCount != b.blankPageCount ||
        !_listEquals(a.frontPages, b.frontPages) ||
        !_listEquals(a.backPages, b.backPages);
  }

  static bool _listEquals(List<int?> a, List<int?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

// ---------------------------------------------------------------------------
// 缩略示意图（逻辑坐标 100 × 84，由 painter 缩放）
// ---------------------------------------------------------------------------

void _drawSaddleThumb(
  Canvas canvas,
  Rect area,
  Color paper,
  Color line,
  Color accent,
) {
  for (var i = 2; i >= 1; i--) {
    final r = Rect.fromCenter(
      center: area.center.translate(0, i * 2.0),
      width: area.width * 0.56,
      height: area.height * 0.66,
    );
    _rect(
      canvas,
      r,
      fill: paper.withValues(alpha: 0.6),
      stroke: line.withValues(alpha: 0.5),
    );
  }
  final sheet = Rect.fromCenter(
    center: area.center,
    width: area.width * 0.56,
    height: area.height * 0.72,
  );
  _rect(canvas, sheet, fill: paper, stroke: line);
  _dashedLine(
    canvas,
    Offset(sheet.center.dx, sheet.top),
    Offset(sheet.center.dx, sheet.bottom),
    line,
  );
  for (final t in const <double>[0.30, 0.70]) {
    final y = sheet.top + sheet.height * t;
    final half = math.min(6.0, sheet.width * 0.22);
    canvas.drawLine(
      Offset(sheet.center.dx - half, y),
      Offset(sheet.center.dx + half, y),
      Paint()
        ..color = accent
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }
}

void _drawSignatureThumb(
  Canvas canvas,
  Rect area,
  Color paper,
  Color line,
  Color accent,
) {
  for (var i = 0; i < 3; i++) {
    final w = area.width * 0.6;
    final h = area.height * 0.34;
    final left = area.center.dx - w / 2 + (i - 1) * 2.5;
    final top = area.top + 4 + i * (area.height * 0.24);
    final r = Rect.fromLTWH(left, top, w, h);
    _rect(canvas, r, fill: paper, stroke: line);
    _dashedLine(
      canvas,
      Offset(r.center.dx, r.top),
      Offset(r.center.dx, r.bottom),
      line,
    );
    canvas.drawLine(
      Offset(r.center.dx - 4, r.center.dy + 6),
      Offset(r.center.dx + 4, r.center.dy + 6),
      Paint()
        ..color = accent
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }
}

void _drawCutThumb(
  Canvas canvas,
  Rect area,
  Color paper,
  Color line,
  Color accent,
) {
  final sheet = Rect.fromCenter(
    center: area.center.translate(0, 2),
    width: area.width * 0.72,
    height: area.height * 0.60,
  );
  _rect(canvas, sheet, fill: paper, stroke: line);
  _dashedLine(
    canvas,
    Offset(sheet.center.dx, sheet.top),
    Offset(sheet.center.dx, sheet.bottom),
    accent,
  );
  final sc = Offset(sheet.center.dx, sheet.top - 1);
  final scissor = Paint()
    ..color = accent
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;
  canvas.drawCircle(sc.translate(-2.5, -4), 2.2, scissor);
  canvas.drawCircle(sc.translate(2.5, -4), 2.2, scissor);
  canvas.drawLine(sc.translate(-1.5, -2), sc.translate(1.5, 4), scissor);
  canvas.drawLine(sc.translate(1.5, -2), sc.translate(-1.5, 4), scissor);
  final start = Offset(sheet.right - sheet.width * 0.15, sheet.center.dy);
  final end = Offset(sheet.left + sheet.width * 0.15, sheet.top - 4);
  final arrow = Paint()
    ..color = accent
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;
  final path = Path()
    ..moveTo(start.dx, start.dy)
    ..quadraticBezierTo(sheet.center.dx, sheet.top - 16, end.dx, end.dy);
  canvas.drawPath(path, arrow);
  _arrowHead(canvas, end, const Offset(1, 1), arrow);
}

void _drawFrenchThumb(
  Canvas canvas,
  Rect area,
  Color paper,
  Color line,
  Color accent,
) {
  final sheet = Rect.fromCenter(
    center: area.center.translate(0, 3),
    width: area.width * 0.64,
    height: area.height * 0.70,
  );
  _rect(
    canvas,
    sheet.deflate(2),
    fill: paper.withValues(alpha: 0.5),
    stroke: line.withValues(alpha: 0.4),
  );
  _rect(canvas, sheet, fill: paper, stroke: line);
  _dashedLine(
    canvas,
    Offset(sheet.center.dx, sheet.top),
    Offset(sheet.center.dx, sheet.bottom),
    accent,
  );
  final arrow = Paint()
    ..color = accent
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;
  final start = Offset(sheet.right - 3, sheet.center.dy + sheet.height * 0.28);
  final end = Offset(
    sheet.center.dx - 3,
    sheet.center.dy + sheet.height * 0.28,
  );
  canvas.drawLine(start, end, arrow);
  _arrowHead(canvas, end, const Offset(-1, 0), arrow);
}

// ---------------------------------------------------------------------------
// 下方纸张落位
// ---------------------------------------------------------------------------

void _drawSheet(
  Canvas canvas,
  Rect rect,
  List<int?> pages, {
  required Color paper,
  required Color line,
  required Color ink,
  required Color muted,
  required bool showFoldTick,
  required Color slotFill,
  required Color slotBorder,
  required String fontFamily,
}) {
  _rect(canvas, rect, fill: paper, stroke: line);
  if (showFoldTick) {
    final tick = math.max(3.0, rect.height * 0.06);
    canvas.drawLine(
      Offset(rect.center.dx, rect.top),
      Offset(rect.center.dx, rect.top + tick),
      Paint()
        ..color = line
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      Offset(rect.center.dx, rect.bottom - tick),
      Offset(rect.center.dx, rect.bottom),
      Paint()
        ..color = line
        ..strokeWidth = 1,
    );
  }
  final slotCount = pages.isEmpty ? 2 : pages.length;
  const slotGap = 4.0;
  const slotPad = 10.0;
  final slotWidth =
      (rect.width - slotPad * 2 - slotGap * (slotCount - 1)) / slotCount;
  final slotHeight = rect.height - slotPad * 2;
  for (var i = 0; i < slotCount; i++) {
    final slot = Rect.fromLTWH(
      rect.left + slotPad + i * (slotWidth + slotGap),
      rect.top + slotPad,
      slotWidth,
      slotHeight,
    );
    final rrect = RRect.fromRectAndRadius(slot, const Radius.circular(3));
    canvas.drawRRect(rrect, Paint()..color = slotFill);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = slotBorder,
    );
    final page = i < pages.length ? pages[i] : null;
    final label = page?.toString() ?? '空白';
    _paintDiagramText(
      canvas,
      label,
      slot.center,
      fontSize: page == null ? 8 : 13,
      color: page == null ? muted : ink,
      weight: FontWeight.w600,
      maxWidth: slot.width - 4,
      fontFamily: fontFamily,
    );
    _paintDiagramText(
      canvas,
      i == 0 ? '左' : '右',
      Offset(slot.center.dx, slot.top + 8),
      fontSize: 8,
      color: muted,
      maxWidth: slot.width - 2,
      fontFamily: fontFamily,
    );
  }
}

// ---------------------------------------------------------------------------
// 绘图基础
// ---------------------------------------------------------------------------

void _rect(
  Canvas canvas,
  Rect rect, {
  required Color fill,
  required Color stroke,
}) {
  final rr = RRect.fromRectAndRadius(rect, const Radius.circular(2));
  canvas.drawRRect(rr, Paint()..color = fill);
  canvas.drawRRect(
    rr,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = stroke,
  );
}

void _dashedLine(Canvas canvas, Offset a, Offset b, Color color) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 1;
  const dash = 3.0;
  const gap = 2.5;
  final length = (b - a).distance;
  if (length <= 0) return;
  final dir = (b - a) / length;
  var d = 0.0;
  while (d < length) {
    final end = math.min(d + dash, length);
    canvas.drawLine(a + dir * d, a + dir * end, paint);
    d += dash + gap;
  }
}

void _arrowHead(Canvas canvas, Offset tip, Offset dir, Paint paint) {
  const len = 4.5;
  final normal = Offset(-dir.dy, dir.dx);
  final p1 = tip - dir * len + normal * (len * 0.5);
  final p2 = tip - dir * len - normal * (len * 0.5);
  canvas.drawLine(tip, p1, paint);
  canvas.drawLine(tip, p2, paint);
}

void _drawDoubleArrow(
  Canvas canvas,
  Offset center, {
  required bool vertical,
  required Color color,
  required double halfLength,
}) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 1.3
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final a = vertical
      ? center.translate(0, -halfLength)
      : center.translate(-halfLength, 0);
  final b = vertical
      ? center.translate(0, halfLength)
      : center.translate(halfLength, 0);
  canvas.drawLine(a, b, paint);
  _arrowHead(
    canvas,
    b,
    vertical ? const Offset(0, 1) : const Offset(1, 0),
    paint,
  );
  _arrowHead(
    canvas,
    a,
    vertical ? const Offset(0, -1) : const Offset(-1, 0),
    paint,
  );
}

void _paintDiagramText(
  Canvas canvas,
  String text,
  Offset anchor, {
  required double fontSize,
  required Color color,
  String fontFamily = LyricsBookTheme.defaultCjkFontFamily,
  bool center = true,
  double? maxWidth,
  FontWeight weight = FontWeight.w400,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: fontFamily,
        fontSize: fontSize,
        color: color,
        fontWeight: weight,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  );
  painter.layout(maxWidth: maxWidth ?? double.infinity);
  final offset = center
      ? Offset(anchor.dx - painter.width / 2, anchor.dy - painter.height / 2)
      : Offset(anchor.dx, anchor.dy);
  painter.paint(canvas, offset);
}
