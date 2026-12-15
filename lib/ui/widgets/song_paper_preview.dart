// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/book/book_layout_options.dart';
import '../../core/models/lyric_group.dart';
import '../../core/models/song_language.dart';
import '../../core/models/song_lyrics.dart';

/// 纯 Flutter 的纸张排版预览：按纸张真实比例绘制一个页面（双栏/单栏、
/// 字号、边距、颜色、微距页码都与 BookLayoutOptions 联动）。
///
/// 不使用任何 WebView 插件，刷新只走一次 build，拖动滑块零延迟。
class SongPaperPreview extends StatelessWidget {
  const SongPaperPreview({
    super.key,
    required this.song,
    required this.options,
    this.pageNumber = 2,
  });

  final SongLyrics? song;
  final BookLayoutOptions options;

  /// 预览页码（用于外角页码显示与奇偶左右判断）；为 null 时隐藏页码。
  final int? pageNumber;

  static const Color _paperColor = Color(0xFFFDFCF9);
  static const Color _pageNumberColor = Color(0xFF6B6B6B);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: options.pageWidthMm / options.pageHeightMm,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          if (width <= 0 || height <= 0) return const SizedBox.shrink();
          final scale = math.min(
            width / options.pageWidthMm,
            height / options.pageHeightMm,
          );
          final paperW = options.pageWidthMm * scale;
          final paperH = options.pageHeightMm * scale;
          final current = song;
          final lang = current?.language ?? SongLanguage.unknown;

          double mm(double v) => v * scale;
          double pt(double v) => v * 25.4 / 72 * scale;

          final ink = Color(
            BookLayoutOptions.parseColorHex(
              options.textColorHex,
              BookLayoutOptions.parseColorHex(
                BookLayoutOptions.defaultTextColor,
                0xFF1A1A1A,
              ),
            ),
          );
          final muted = Color(
            BookLayoutOptions.parseColorHex(
              options.mutedColorHex,
              BookLayoutOptions.parseColorHex(
                BookLayoutOptions.defaultMutedColor,
                0xFF646464,
              ),
            ),
          );
          final translation = Color(
            BookLayoutOptions.parseColorHex(
              options.translationColorHex,
              BookLayoutOptions.parseColorHex(
                BookLayoutOptions.defaultTranslationColor,
                0xFF323296,
              ),
            ),
          );

          TextStyle lineStyle(double size, Color color) => TextStyle(
            fontFamily: options.fontFamily,
            fontSize: pt(size),
            height: options.lineHeight,
            color: color,
          );

          final primaryStyle = lineStyle(options.baseFontPt, ink);
          final romanStyle = lineStyle(options.romanizationFontPt, muted);
          final pinyinStyle = lineStyle(options.pinyinFontPt, muted);
          final translationStyle = lineStyle(
            options.translationFontPt,
            translation,
          );

          Widget groupWidget(LyricGroup group) {
            final children = <Widget>[];
            final primaries = group.isEmpty
                ? const <String>[]
                : <String>[group.primary, ...group.primaryExtraLines];
            final pronunciations = List<String>.of(group.pronunciationLines);
            String? inlinePronunciation;
            if (lang == SongLanguage.japanese &&
                options.pronunciationInline &&
                pronunciations.isNotEmpty) {
              inlinePronunciation = pronunciations.removeAt(0);
            }

            for (var i = 0; i < primaries.length; i++) {
              final text = primaries[i];
              if (text.trim().isEmpty) continue;
              if (i == 0 && inlinePronunciation != null) {
                children.add(
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(text: text, style: primaryStyle),
                        TextSpan(
                          text: '  $inlinePronunciation',
                          style: romanStyle,
                        ),
                      ],
                    ),
                  ),
                );
              } else {
                children.add(Text(text, style: primaryStyle));
              }
            }
            final pronStyle = lang == SongLanguage.chinese
                ? pinyinStyle
                : romanStyle;
            for (final pron in pronunciations) {
              if (pron.trim().isEmpty) continue;
              children.add(Text(pron, style: pronStyle));
            }
            for (final t in group.translationLines) {
              if (t.trim().isEmpty) continue;
              children.add(Text(t, style: translationStyle));
            }
            if (children.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: EdgeInsets.only(bottom: pt(3)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: children,
              ),
            );
          }

          Widget column(List<LyricGroup> groups) {
            return ClipRect(
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: <Widget>[
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final group in groups) groupWidget(group),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          final groups = current?.groups ?? const <LyricGroup>[];
          final columnCount = options.columns.clamp(1, 2);
          Widget body;
          if (columnCount <= 1) {
            body = column(groups);
          } else {
            final half = (groups.length + 1) ~/ 2;
            body = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: column(groups.take(half).toList())),
                SizedBox(width: mm(options.columnGapMm)),
                Expanded(child: column(groups.skip(half).toList())),
              ],
            );
          }

          final showNumber =
              options.microPageNumbers && pageNumber != null && current != null;
          final isRightPage = pageNumber == null || pageNumber!.isOdd;

          final page = Container(
            width: paperW,
            height: paperH,
            decoration: BoxDecoration(
              color: _paperColor,
              border: Border.all(color: scheme.outlineVariant, width: 1),
            ),
            child: ClipRect(
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        mm(options.marginLeftMm),
                        mm(options.marginTopMm),
                        mm(options.marginRightMm),
                        mm(options.marginBottomMm),
                      ),
                      child: Column(
                        children: <Widget>[
                          Padding(
                            padding: EdgeInsets.only(bottom: mm(2)),
                            child: Text(
                              current == null ? '' : song!.title,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: lineStyle(
                                options.songTitleFontPt,
                                ink,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Expanded(child: body),
                        ],
                      ),
                    ),
                  ),
                  if (showNumber)
                    Positioned(
                      left: isRightPage ? null : mm(options.marginLeftMm),
                      right: isRightPage ? mm(options.marginRightMm) : null,
                      bottom: mm(2.2),
                      child: Text(
                        '$pageNumber',
                        style: TextStyle(
                          fontFamily: options.fontFamily,
                          fontSize: pt(6),
                          height: 1,
                          color: _pageNumberColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );

          return Center(child: page);
        },
      ),
    );
  }
}
