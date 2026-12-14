// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/imposition/imposition_options.dart';
import '../../core/imposition/imposition_plan.dart';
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
  });

  final BindingMode mode;
  final FlipMode flipMode;
  final int logicalPageCount;
  final int paddedPageCount;
  final int sheetCount;
  final int blankPageCount;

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
    );
  }

  bool get hasBackSide => backPages.isNotEmpty;
}

/// 把 [左, 右] 页码格式化为 `8 | 1`（空白显示“空白”）。
String formatLegendPages(List<int?> pages) {
  if (pages.isEmpty) return '—';
  return pages.map((p) => p?.toString() ?? '空白').join(' | ');
}

/// 交互式矢量装订图例（CustomPainter，随浅/深色主题自适应）。
///
/// 上方：4 种装订模式的结构示意图，点选切换；
/// 下方：第 1 张纸的正/反面槽位页码，以及随短边/长边翻转变化的翻面箭头。
class BindingLegend extends StatelessWidget {
  const BindingLegend({super.key, required this.data, this.onModeSelected});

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
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final smallStrong = textTheme.bodySmall?.copyWith(color: scheme.onSurface);

    return PaperCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.layers_outlined,
            title: '装订图例',
            subtitle: '点选上方示意图切换装订方式',
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 300,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    final rects = BindingLegendPainter.thumbnailRects(
                      constraints.biggest,
                    );
                    for (var i = 0; i < rects.length && i < modes.length; i++) {
                      if (rects[i].contains(details.localPosition)) {
                        onModeSelected?.call(modes[i]);
                        break;
                      }
                    }
                  },
                  child: CustomPaint(
                    painter: BindingLegendPainter(data: data, colors: scheme),
                    child: SizedBox.expand(
                      child: Semantics(
                        label: '装订结构与纸张落位示意图',
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '第 1 张纸 正面 [左 | 右]  ${formatLegendPages(data.frontPages)}',
            style: smallStrong,
          ),
          if (data.hasBackSide) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              '第 1 张纸 背面 [左 | 右]  ${formatLegendPages(data.backPages)}',
              style: smallStrong,
            ),
          ] else ...<Widget>[
            const SizedBox(height: 2),
            Text('单面折页：每张纸只打印正面，背面留空', style: small),
          ],
          const SizedBox(height: 2),
          Text(
            '纸张 ${data.sheetCount} 张 · 补白 ${data.blankPageCount} 页 · '
            '逻辑总页数 N = ${data.logicalPageCount}（预估）',
            style: small,
          ),
          const SizedBox(height: 2),
          Text(
            data.flipMode == FlipMode.longEdge
                ? '翻面：长边翻转（背面整页旋转 180°）'
                : '翻面：短边翻转（背面不旋转）',
            style: small,
          ),
        ],
      ),
    );
  }
}

/// 装订图例画笔。
class BindingLegendPainter extends CustomPainter {
  BindingLegendPainter({required this.data, required this.colors});

  final BindingLegendData data;
  final ColorScheme colors;

  static const double _thumbTop = 4;
  static const double _thumbHeight = 96;
  static const double _bottomTop = 104;

  /// 四个缩略图的位置（同时用于点击命中测试）。
  static List<Rect> thumbnailRects(Size size) {
    const gap = 6.0;
    const padH = 4.0;
    final width = math.max(0.0, (size.width - padH * 2 - gap * 3) / 4);
    return List<Rect>.generate(
      4,
      (i) => Rect.fromLTWH(
        padH + i * (width + gap),
        _thumbTop,
        width,
        _thumbHeight,
      ),
    );
  }

  static const List<String> _modeLabels = <String>[
    '骑马钉',
    '分帖锁线',
    '中裁叠放',
    '单面折页',
  ];

  static const List<BindingMode> _modeOrder = <BindingMode>[
    BindingMode.saddleStitch,
    BindingMode.signatureBooklet,
    BindingMode.cutAndStack,
    BindingMode.frenchFoldSingleSided,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final ink = colors.onSurface;
    final line = colors.outline;
    final paper = colors.surfaceContainerLowest;
    final accent = colors.primary;

    // ---- 上方：4 种装订模式缩略图 ----
    final rects = thumbnailRects(size);
    for (var i = 0; i < rects.length; i++) {
      final rect = rects[i];
      final mode = _modeOrder[i];
      final selected = mode == data.mode;
      final rr = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      final fill = selected ? accent.withValues(alpha: 0.10) : colors.surface;
      canvas.drawRRect(rr, Paint()..color = fill);
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 1.6 : 1
          ..color = selected ? accent : colors.outlineVariant,
      );

      final diagram = Rect.fromLTRB(
        rect.left + 5,
        rect.top + 6,
        rect.right - 5,
        rect.bottom - 20,
      );
      canvas.save();
      canvas.clipRect(diagram);
      switch (mode) {
        case BindingMode.saddleStitch:
          _drawSaddleThumb(canvas, diagram, paper, line, accent);
        case BindingMode.signatureBooklet:
          _drawSignatureThumb(canvas, diagram, paper, line, accent);
        case BindingMode.cutAndStack:
          _drawCutThumb(canvas, diagram, paper, line, accent);
        case BindingMode.frenchFoldSingleSided:
          _drawFrenchThumb(canvas, diagram, paper, line, accent);
        case BindingMode.directPages:
          break;
      }
      canvas.restore();

      _paintText(
        canvas,
        _modeLabels[i],
        Offset(rect.center.dx, rect.bottom - 12),
        fontSize: 10,
        color: selected ? accent : ink,
        weight: selected ? FontWeight.w600 : FontWeight.w400,
        maxWidth: rect.width - 4,
      );
    }

    // ---- 下方：第 1 张纸正反面槽位 + 翻面箭头 ----
    final bottomTop = _bottomTop;
    _paintText(
      canvas,
      '第 1 张纸的落位',
      Offset(6, bottomTop + 6),
      fontSize: 10,
      color: ink,
      center: false,
      maxWidth: size.width - 12,
    );

    final labelY = bottomTop + 26;
    final hasBack = data.hasBackSide;
    const gap = 34.0;
    const padH = 6.0;
    final sheetWidth = hasBack
        ? math.max(20.0, (size.width - padH * 2 - gap) / 2)
        : math.max(20.0, size.width - padH * 2);
    final sheetHeight = sheetWidth * 210 / 297;
    final sheetTop = labelY + 8;

    final frontRect = Rect.fromLTWH(
      hasBack ? padH : (size.width - sheetWidth) / 2,
      sheetTop,
      sheetWidth,
      sheetHeight,
    );
    _paintText(
      canvas,
      '正面',
      Offset(frontRect.center.dx, labelY),
      fontSize: 10,
      color: ink,
      maxWidth: frontRect.width,
    );
    _drawSheet(
      canvas,
      frontRect,
      data.frontPages,
      paper: paper,
      line: line,
      ink: ink,
      muted: colors.onSurfaceVariant,
      showFoldTick: data.mode != BindingMode.frenchFoldSingleSided,
    );

    if (hasBack) {
      final backRect = Rect.fromLTWH(
        padH + sheetWidth + gap,
        sheetTop,
        sheetWidth,
        sheetHeight,
      );
      _paintText(
        canvas,
        '背面',
        Offset(backRect.center.dx, labelY),
        fontSize: 10,
        color: ink,
        maxWidth: backRect.width,
      );
      _drawSheet(
        canvas,
        backRect,
        data.backPages,
        paper: paper,
        line: line,
        ink: ink,
        muted: colors.onSurfaceVariant,
        showFoldTick: data.mode != BindingMode.frenchFoldSingleSided,
      );

      // 翻面方向箭头：短边翻转 = 横向双向箭头；长边翻转 = 纵向双向箭头。
      final center = Offset(
        padH + sheetWidth + gap / 2,
        sheetTop + sheetHeight / 2,
      );
      final vertical = data.flipMode == FlipMode.longEdge;
      _drawDoubleArrow(
        canvas,
        center,
        vertical: vertical,
        color: accent,
        halfLength: vertical ? 14 : 11,
      );
      _paintText(
        canvas,
        vertical ? '长' : '短',
        Offset(center.dx, center.dy + 16),
        fontSize: 9,
        color: colors.onSurfaceVariant,
      );
    } else {
      _paintText(
        canvas,
        '仅打印正面（单面）',
        Offset(frontRect.center.dx, frontRect.bottom + 14),
        fontSize: 9,
        color: colors.onSurfaceVariant,
        maxWidth: size.width - 12,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 缩略示意图
  // ---------------------------------------------------------------------------

  void _drawSaddleThumb(
    Canvas canvas,
    Rect area,
    Color paper,
    Color line,
    Color accent,
  ) {
    // 内层纸（两张略小的偏移矩形）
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
      vertical: true,
    );
    // 两个订书针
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
    // 三帖摞齐：每帖一张对折纸 + 中缝订书针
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
        vertical: true,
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
      vertical: true,
    );
    // 剪刀（两个圆环 + 两条交叉线）
    final sc = Offset(sheet.center.dx, sheet.top - 1);
    final scissor = Paint()
      ..color = accent
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(sc.translate(-2.5, -4), 2.2, scissor);
    canvas.drawCircle(sc.translate(2.5, -4), 2.2, scissor);
    canvas.drawLine(sc.translate(-1.5, -2), sc.translate(1.5, 4), scissor);
    canvas.drawLine(sc.translate(1.5, -2), sc.translate(-1.5, 4), scissor);
    // 叠放方向：从右半叠到左半上方（箭头弧线）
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
    // 内页空白面（略窄的浅色带）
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
      vertical: true,
    );
    // 折合箭头：右半向左半折过去
    final arrow = Paint()
      ..color = accent
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final start = Offset(
      sheet.right - 3,
      sheet.center.dy + sheet.height * 0.28,
    );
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
    final slotGap = 4.0;
    final slotPad = 10.0;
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
      canvas.drawRRect(rrect, Paint()..color = colors.surfaceContainerLow);
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = colors.outlineVariant,
      );
      final page = i < pages.length ? pages[i] : null;
      final label = page?.toString() ?? '空白';
      _paintText(
        canvas,
        label,
        slot.center,
        fontSize: page == null ? 8 : 13,
        color: page == null ? muted : ink,
        weight: FontWeight.w600,
        maxWidth: slot.width - 4,
      );
      // 槽位序号（左 / 右）
      _paintText(
        canvas,
        i == 0 ? '左' : '右',
        Offset(slot.center.dx, slot.top + 8),
        fontSize: 8,
        color: muted,
        maxWidth: slot.width - 2,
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

  void _dashedLine(
    Canvas canvas,
    Offset a,
    Offset b,
    Color color, {
    required bool vertical,
  }) {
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
    final len = 4.5;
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

  void _paintText(
    Canvas canvas,
    String text,
    Offset anchor, {
    required double fontSize,
    required Color color,
    bool center = true,
    double? maxWidth,
    FontWeight weight = FontWeight.w400,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'LXGWNeoXiHei',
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

  @override
  bool shouldRepaint(covariant BindingLegendPainter oldDelegate) {
    final a = oldDelegate.data;
    final b = data;
    return oldDelegate.colors != colors ||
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
