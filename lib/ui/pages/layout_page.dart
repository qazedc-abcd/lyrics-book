// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/book/book_layout_options.dart';
import '../app_state.dart';
import '../widgets/common.dart';

/// 排版样式：映射 [BookLayoutOptions] 全部参数；右侧/独立预览实时联动。
class LayoutPage extends StatelessWidget {
  const LayoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final options = state.layout;
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    void update(BookLayoutOptions next) => state.updateLayout(next);

    final isA4 = options.pageWidthMm > 160;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PaperCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionHeader(
                  icon: Icons.description_outlined,
                  title: '纸张与分栏',
                ),
                const SizedBox(height: 12),
                _ChoiceRow(
                  label: '页面尺寸',
                  child: SegmentedButton<String>(
                    key: const ValueKey('paper-size-segment'),
                    showSelectedIcon: false,
                    segments: const <ButtonSegment<String>>[
                      ButtonSegment<String>(value: 'a5', label: Text('A5 竖版')),
                      ButtonSegment<String>(value: 'a4', label: Text('A4 竖版')),
                    ],
                    selected: <String>{isA4 ? 'a4' : 'a5'},
                    onSelectionChanged: (selected) {
                      if (selected.contains('a4')) {
                        state.setPaperSize(widthMm: 210, heightMm: 297);
                      } else {
                        state.setPaperSize(widthMm: 148, heightMm: 210);
                      }
                    },
                  ),
                ),
                _ChoiceRow(
                  label: '栏数',
                  child: SegmentedButton<int>(
                    key: const ValueKey('columns-segment'),
                    showSelectedIcon: false,
                    segments: const <ButtonSegment<int>>[
                      ButtonSegment<int>(value: 1, label: Text('单栏')),
                      ButtonSegment<int>(value: 2, label: Text('双栏')),
                    ],
                    selected: <int>{options.columns},
                    onSelectionChanged: (selected) =>
                        update(options.copyWith(columns: selected.first)),
                  ),
                ),
                _CompactSliderColumn(
                  children: <Widget>[
                    LabeledSlider(
                      key: const ValueKey('slider-column-gap'),
                      label: '栏间距 (mm)',
                      value: options.columnGapMm,
                      min: 0,
                      max: 8,
                      divisions: 16,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} mm',
                      onChanged: (v) =>
                          update(options.copyWith(columnGapMm: v)),
                    ),
                    LabeledSlider(
                      key: const ValueKey('slider-margin-top'),
                      label: '上边距 (mm)',
                      value: options.marginTopMm,
                      min: 3,
                      max: 20,
                      divisions: 34,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} mm',
                      onChanged: (v) =>
                          update(options.copyWith(marginTopMm: v)),
                    ),
                    LabeledSlider(
                      label: '下边距 (mm)',
                      value: options.marginBottomMm,
                      min: 3,
                      max: 20,
                      divisions: 34,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} mm',
                      onChanged: (v) =>
                          update(options.copyWith(marginBottomMm: v)),
                    ),
                    LabeledSlider(
                      label: '左边距 (mm)',
                      value: options.marginLeftMm,
                      min: 3,
                      max: 20,
                      divisions: 34,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} mm',
                      onChanged: (v) =>
                          update(options.copyWith(marginLeftMm: v)),
                    ),
                    LabeledSlider(
                      label: '右边距 (mm)',
                      value: options.marginRightMm,
                      min: 3,
                      max: 20,
                      divisions: 34,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} mm',
                      onChanged: (v) =>
                          update(options.copyWith(marginRightMm: v)),
                    ),
                  ],
                ),
                ToggleRow(
                  key: const ValueKey('mirror-gutter-switch'),
                  title: '镜像装订边距',
                  subtitle: '奇偶页内侧额外留出装订线',
                  value: options.mirrorGutter,
                  onChanged: (v) => update(options.copyWith(mirrorGutter: v)),
                ),
                if (options.mirrorGutter)
                  LabeledSlider(
                    key: const ValueKey('slider-gutter'),
                    label: '装订线 (mm)',
                    value: options.gutterMm,
                    min: 0,
                    max: 10,
                    divisions: 20,
                    valueFormatter: (v) => '${v.toStringAsFixed(1)} mm',
                    onChanged: (v) => update(options.copyWith(gutterMm: v)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PaperCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionHeader(
                  icon: Icons.text_fields_outlined,
                  title: '字号与配色',
                ),
                const SizedBox(height: 10),
                _CompactSliderColumn(
                  children: <Widget>[
                    LabeledSlider(
                      key: const ValueKey('slider-base-font'),
                      label: '原词字号',
                      value: options.baseFontPt,
                      min: 5,
                      max: 12,
                      divisions: 14,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} pt',
                      onChanged: (v) => update(options.copyWith(baseFontPt: v)),
                    ),
                    LabeledSlider(
                      label: '歌曲标题',
                      value: options.songTitleFontPt,
                      min: 6,
                      max: 14,
                      divisions: 16,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} pt',
                      onChanged: (v) =>
                          update(options.copyWith(songTitleFontPt: v)),
                    ),
                    LabeledSlider(
                      label: '目录标题',
                      value: options.tocTitleFontPt,
                      min: 7,
                      max: 14,
                      divisions: 14,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} pt',
                      onChanged: (v) =>
                          update(options.copyWith(tocTitleFontPt: v)),
                    ),
                    LabeledSlider(
                      label: '目录条目',
                      value: options.tocEntryFontPt,
                      min: 6,
                      max: 12,
                      divisions: 12,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} pt',
                      onChanged: (v) =>
                          update(options.copyWith(tocEntryFontPt: v)),
                    ),
                    LabeledSlider(
                      label: '日文罗马音',
                      value: options.romanizationFontPt,
                      min: 4,
                      max: 10,
                      divisions: 12,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} pt',
                      onChanged: (v) =>
                          update(options.copyWith(romanizationFontPt: v)),
                    ),
                    LabeledSlider(
                      label: '中文拼音 / 粤拼',
                      value: options.pinyinFontPt,
                      min: 5,
                      max: 11,
                      divisions: 12,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} pt',
                      onChanged: (v) =>
                          update(options.copyWith(pinyinFontPt: v)),
                    ),
                    LabeledSlider(
                      label: '中文译文',
                      value: options.translationFontPt,
                      min: 5,
                      max: 11,
                      divisions: 12,
                      valueFormatter: (v) => '${v.toStringAsFixed(1)} pt',
                      onChanged: (v) =>
                          update(options.copyWith(translationFontPt: v)),
                    ),
                    LabeledSlider(
                      label: '行高倍数',
                      value: options.lineHeight,
                      min: 1.1,
                      max: 1.8,
                      divisions: 14,
                      valueFormatter: (v) => v.toStringAsFixed(2),
                      onChanged: (v) => update(options.copyWith(lineHeight: v)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                _SwatchRow(
                  label: '原词配色',
                  presets: BookLayoutOptions.inkColorPresets,
                  selectedHex: options.textColorHex,
                  onSelected: (hex) =>
                      update(options.copyWith(textColorHex: hex)),
                ),
                _SwatchRow(
                  label: '注音 / 拼音配色',
                  presets: BookLayoutOptions.mutedColorPresets,
                  selectedHex: options.mutedColorHex,
                  onSelected: (hex) =>
                      update(options.copyWith(mutedColorHex: hex)),
                ),
                _SwatchRow(
                  label: '译文配色',
                  presets: BookLayoutOptions.translationColorPresets,
                  selectedHex: options.translationColorHex,
                  onSelected: (hex) =>
                      update(options.copyWith(translationColorHex: hex)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PaperCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionHeader(icon: Icons.tune_outlined, title: '排版行为'),
                const SizedBox(height: 4),
                ToggleRow(
                  key: const ValueKey('break-each-song-switch'),
                  title: '每首歌强制新页开始',
                  subtitle: '关闭后为紧凑连排（歌曲间只留分隔线）',
                  value: options.breakEachSong,
                  onChanged: (v) => update(options.copyWith(breakEachSong: v)),
                ),
                ToggleRow(
                  key: const ValueKey('micro-page-number-switch'),
                  title: '微距页码',
                  subtitle: '底边距外角 6pt，不挤占歌词行数',
                  value: options.microPageNumbers,
                  onChanged: (v) =>
                      update(options.copyWith(microPageNumbers: v)),
                ),
                ToggleRow(
                  key: const ValueKey('roman-inline-switch'),
                  title: '罗马音与日文同行',
                  subtitle: '关闭后罗马音独立成行',
                  value: options.pronunciationInline,
                  onChanged: (v) =>
                      update(options.copyWith(pronunciationInline: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PaperCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionHeader(
                  icon: Icons.public_outlined,
                  title: '浏览器完整预览',
                  subtitle: '复用本地服务与 Paged.js，查看真实分页与目录页码',
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey('browser-preview-button'),
                  onPressed: state.busy || state.htmlPreviewActive
                      ? null
                      : state.toggleHtmlPreview,
                  icon: const Icon(Icons.open_in_new_outlined, size: 18),
                  label: const Text('用系统浏览器预览完整 HTML'),
                ),
                if (state.htmlPreviewActive) ...<Widget>[
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          state.htmlPreviewUrl ?? '',
                          style: small,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('stop-browser-preview-button'),
                        onPressed: state.toggleHtmlPreview,
                        child: const Text('停止'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (state.errorMessage != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              state.errorMessage!,
              style: textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 84,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactSliderColumn extends StatelessWidget {
  const _CompactSliderColumn({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: children);
  }
}

class _SwatchRow extends StatelessWidget {
  const _SwatchRow({
    required this.label,
    required this.presets,
    required this.selectedHex,
    required this.onSelected,
  });

  final String label;
  final List<String> presets;
  final String selectedHex;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: textTheme.bodySmall)),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final hex in presets)
                Semantics(
                  button: true,
                  label: '颜色 $hex',
                  child: InkWell(
                    key: ValueKey('swatch-$label-$hex'),
                    customBorder: const CircleBorder(),
                    onTap: () => onSelected(hex),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Color(
                          BookLayoutOptions.parseColorHex(hex, 0xFF000000),
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: hex == selectedHex
                              ? scheme.primary
                              : scheme.outlineVariant,
                          width: hex == selectedHex ? 2.5 : 1,
                        ),
                      ),
                      child: hex == selectedHex
                          ? Icon(
                              Icons.check_outlined,
                              size: 14,
                              color:
                                  ThemeData.estimateBrightnessForColor(
                                        Color(
                                          BookLayoutOptions.parseColorHex(
                                            hex,
                                            0xFF000000,
                                          ),
                                        ),
                                      ) ==
                                      Brightness.dark
                                  ? Colors.white
                                  : Colors.black,
                            )
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
