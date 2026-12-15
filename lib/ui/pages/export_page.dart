// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/export/browser_locator.dart';
import '../../core/export/book_exporter.dart';
import '../../core/imposition/imposition_guidance.dart';
import '../../core/imposition/imposition_options.dart';
import '../../core/imposition/imposition_plan.dart';
import '../app_state.dart';
import '../widgets/binding_legend.dart';
import '../widgets/common.dart';

/// 装订与导出：拼版/直出开关、装订方式选择、翻面与落位图例、爬移开关、导出与结果摘要、浏览器设置。
class ExportPage extends StatelessWidget {
  const ExportPage({super.key, this.showLegend = false});

  /// 窄屏（< 840dp）为 true：落位图与精简汇总内嵌在装订卡片里，
  /// 导出按钮、摘要与分享入口改由底部固定操作栏承担。
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final plan = state.buildPlan();
    final legendData = BindingLegendData.fromPlan(plan);
    final narrow = showLegend;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!state.exportSupported) ...<Widget>[
            PaperCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.info_outlined,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '当前平台没有可用的 PDF 导出桥接，导出按钮已禁用；仍可调整参数并在浏览器里预览 HTML。',
                      style: small,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          // ---- 顶部显眼开关 ----
          PaperCard(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: narrow ? 8 : 10,
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.menu_book_outlined,
                  size: 20,
                  color: scheme.onSurface,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '书本装订拼版',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        state.impositionEnabled
                            ? 'A5 逻辑页 2-up 拼到 A4 纸张（默认开启）'
                            : '厂印直出单页模式：逻辑顺序 1..N',
                        style: small,
                      ),
                    ],
                  ),
                ),
                Switch(
                  key: const ValueKey('imposition-enabled-switch'),
                  value: state.impositionEnabled,
                  onChanged: state.setImpositionEnabled,
                ),
              ],
            ),
          ),
          SizedBox(height: narrow ? 8 : 12),

          if (!state.impositionEnabled)
            _DirectModeCard(state: state)
          else ...<Widget>[
            _BindingSettingsCard(
              state: state,
              data: legendData,
              narrow: narrow,
            ),
            const SizedBox(height: 12),
            // 爬移补偿下沉到落位图例之后，作为进阶可选卡片（默认关闭、说明折叠）。
            _CreepSettingsCard(state: state),
          ],

          // ---- 导出与结果摘要 ----
          if (narrow) ...<Widget>[
            if (state.statusMessage != null ||
                state.errorMessage != null ||
                state.lastExport != null) ...<Widget>[
              const SizedBox(height: 12),
              _NarrowExportFeedback(state: state),
            ],
          ] else ...<Widget>[
            const SizedBox(height: 12),
            _ExportCard(state: state, plan: plan),
          ],
          const SizedBox(height: 12),

          // ---- 浏览器设置（仅桌面端：导出通过无头浏览器） ----
          if (!state.mobilePlatform)
            _BrowserSettingsCard(
              customPath: state.customBrowserPath,
              onChanged: state.setCustomBrowserPath,
            ),
        ],
      ),
    );
  }
}

/// 窄屏固定底部操作栏：位于 NavigationBar 上方，1px 顶边框、无阴影，
/// 导出按钮、简短页数/纸张摘要与导出后的分享入口始终可见。
class ExportActionBar extends StatelessWidget {
  const ExportActionBar({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final plan = state.buildPlan();
    final paperLabel = BindingLegendData.fromPlan(plan).sheetLabel;
    final summary = state.impositionEnabled
        ? '需 ${plan.sheetCount} 张 $paperLabel · 补白 ${plan.blankPageCount} 页 · 预估 ${plan.logicalPageCount} 页'
        : '单页 · 预估 ${state.estimatedLogicalPageCount} 页';

    return Container(
      key: const ValueKey('export-action-bar'),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            summary,
            key: const ValueKey('export-action-summary'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: small,
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              if (state.lastExport != null) ...<Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('share-export-button'),
                    onPressed: state.shareLastExport,
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('分享 PDF'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('export-pdf-button'),
                  onPressed: state.busy || !state.exportSupported
                      ? null
                      : state.exportPdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: Text(state.busy ? '正在导出…' : '导出 PDF'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DirectModeCard extends StatelessWidget {
  const _DirectModeCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final options = state.layout;
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final isA4 = options.pageWidthMm > 160;
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.description_outlined,
            title: '直出单页模式',
            subtitle: '跳过拼版，按逻辑顺序 1..N 输出；可选 3mm 出血与四角裁切角线',
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              SizedBox(width: 84, child: Text('页面尺寸', style: small)),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<String>(
                    key: const ValueKey('export-paper-size-segment'),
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
              ),
            ],
          ),
          const SizedBox(height: 6),
          ToggleRow(
            key: const ValueKey('direct-bleed-switch'),
            title: '3mm 出血与裁切角线',
            subtitle: '供印厂裁切使用：纸张扩为成品 + 6mm，并在四角画角线',
            value: state.directBleed,
            onChanged: state.setDirectBleed,
          ),
        ],
      ),
    );
  }
}

/// 装订方式（4 格唯一选择器）+ 当前模式专属项 + 翻面方式，
/// 窄屏下紧跟第 1 张纸落位图与精简汇总。
class _BindingSettingsCard extends StatelessWidget {
  const _BindingSettingsCard({
    required this.state,
    required this.data,
    required this.narrow,
  });

  final AppState state;
  final BindingLegendData data;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final mode = state.bindingMode;

    return PaperCard(
      padding: narrow
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
          : const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SectionHeader(icon: Icons.layers_outlined, title: '装订方式'),
          const SizedBox(height: 8),
          BindingModeSelector(data: data, onModeSelected: state.setBindingMode),
          const SizedBox(height: 8),
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: 8),
          if (mode == BindingMode.signatureBooklet)
            _LabeledRow(
              label: '每帖页数',
              child: DropdownButton<int>(
                key: const ValueKey('signature-page-count-dropdown'),
                value: state.signaturePageCount,
                underline: const SizedBox.shrink(),
                items: <DropdownMenuItem<int>>[
                  for (final q in ImpositionOptions.allowedSignaturePageCounts)
                    DropdownMenuItem<int>(value: q, child: Text('$q 页')),
                ],
                onChanged: (value) {
                  if (value != null) state.setSignaturePageCount(value);
                },
              ),
            ),
          if (mode == BindingMode.frenchFoldSingleSided)
            ToggleRow(
              key: const ValueKey('fold-right-switch'),
              title: '折口在右侧（中式线装）',
              subtitle: '关闭时折口在左侧（现代装订）',
              value: state.foldOnRight,
              onChanged: state.setFoldOnRight,
            ),
          _LabeledRow(
            label: '翻面方式',
            child: SegmentedButton<FlipMode>(
              key: const ValueKey('flip-mode-segment'),
              showSelectedIcon: false,
              segments: const <ButtonSegment<FlipMode>>[
                ButtonSegment<FlipMode>(
                  value: FlipMode.shortEdge,
                  label: Text('短边翻转'),
                ),
                ButtonSegment<FlipMode>(
                  value: FlipMode.longEdge,
                  label: Text('长边翻转'),
                ),
              ],
              selected: <FlipMode>{state.flipMode},
              onSelectionChanged: (selected) =>
                  state.setFlipMode(selected.first),
            ),
          ),
          if (narrow) ...<Widget>[
            const SizedBox(height: 2),
            BindingSheetPlacement(data: data),
            const SizedBox(height: 6),
            BindingSummaryText(data: data),
          ],
          if (state.showsSaddleReminder) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              key: const ValueKey('saddle-reminder'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.warning_amber_outlined,
                  size: 16,
                  color: scheme.error,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '当前约 ${state.estimatedLogicalPageCount} 页，已超过骑马钉建议的 48 页；'
                    '可以考虑切换到「分帖锁线」或「中裁叠放」。',
                    style: textTheme.bodySmall?.copyWith(color: scheme.error),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 爬移补偿进阶卡片：默认只显示标题、开关与一句简短副标题；
/// 完整说明收进默认折叠的「查看说明」区域，克重滑块仅在开启时出现。
class _CreepSettingsCard extends StatefulWidget {
  const _CreepSettingsCard({required this.state});

  final AppState state;

  @override
  State<_CreepSettingsCard> createState() => _CreepSettingsCardState();
}

class _CreepSettingsCardState extends State<_CreepSettingsCard> {
  bool _showGuidance = false;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final creep = state.creep;

    return PaperCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ToggleRow(
            key: const ValueKey('creep-compensation-switch'),
            title: CreepGuidance.label,
            subtitle: CreepGuidance.shortHint(creep),
            value: creep.enabled,
            onChanged: state.setCreepEnabled,
          ),
          if (creep.enabled) ...<Widget>[
            const SizedBox(height: 4),
            LabeledSlider(
              key: const ValueKey('creep-weight-slider'),
              label: '纸张克重 (g/m²)',
              value: creep.paperWeightGsm,
              min: 60,
              max: 160,
              divisions: 20,
              valueFormatter: (v) => '${v.toStringAsFixed(0)} g',
              onChanged: state.setCreepPaperWeight,
            ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('creep-guidance-toggle'),
              onPressed: () => setState(() => _showGuidance = !_showGuidance),
              icon: Icon(
                _showGuidance
                    ? Icons.expand_less_outlined
                    : Icons.expand_more_outlined,
                size: 18,
              ),
              label: Text(_showGuidance ? '收起说明' : '查看说明'),
            ),
          ),
          if (_showGuidance)
            Padding(
              key: const ValueKey('creep-guidance-details'),
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(CreepGuidance.summary, style: small),
                  const SizedBox(height: 6),
                  Text(CreepGuidance.homeHint, style: small),
                  const SizedBox(height: 6),
                  Text(CreepGuidance.vendorHint, style: small),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LabeledRow extends StatelessWidget {
  const _LabeledRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 84,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// 窄屏滚动区的导出反馈：状态、错误与结果摘要（按钮和分享在底部固定栏）。
class _NarrowExportFeedback extends StatelessWidget {
  const _NarrowExportFeedback({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    return PaperCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (state.statusMessage != null)
            Text(
              state.statusMessage!,
              key: const ValueKey('export-status-text'),
              style: small,
            ),
          if (state.errorMessage != null) ...<Widget>[
            if (state.statusMessage != null) const SizedBox(height: 6),
            Text(
              state.errorMessage!,
              key: const ValueKey('export-error-text'),
              style: textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
          if (state.lastExport != null) ...<Widget>[
            if (state.statusMessage != null || state.errorMessage != null)
              const SizedBox(height: 8),
            _ExportResultSummary(
              result: state.lastExport!,
              path: state.lastExportPath,
              onOpenDirectory: state.openExportDirectory,
              showOpenDirectory: false,
              showShare: false,
            ),
          ],
        ],
      ),
    );
  }
}

/// 宽屏（以及平板横屏）的导出卡片：按钮、摘要、状态与结果。
class _ExportCard extends StatelessWidget {
  const _ExportCard({required this.state, required this.plan});

  final AppState state;
  final ImpositionPlan plan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);

    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.picture_as_pdf_outlined,
            title: '导出 PDF',
            subtitle: '先阶段一生成逻辑单页 PDF，需要时再走阶段二矢量拼版',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              FilledButton.icon(
                key: const ValueKey('export-pdf-button'),
                onPressed: state.busy || !state.exportSupported
                    ? null
                    : state.exportPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: Text(state.busy ? '正在导出…' : '导出 PDF'),
              ),
              if (state.busy)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              Text(
                state.impositionEnabled
                    ? '纸张 ${plan.sheetCount} 张 · 补白 ${plan.blankPageCount} 页'
                    : '单页 ${state.estimatedLogicalPageCount} 页',
                style: small,
              ),
            ],
          ),
          if (state.statusMessage != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              state.statusMessage!,
              key: const ValueKey('export-status-text'),
              style: small,
            ),
          ],
          if (state.errorMessage != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              state.errorMessage!,
              key: const ValueKey('export-error-text'),
              style: textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
          if (state.lastExport != null) ...<Widget>[
            const SizedBox(height: 10),
            _ExportResultSummary(
              result: state.lastExport!,
              path: state.lastExportPath,
              onOpenDirectory: state.openExportDirectory,
              showOpenDirectory: !state.mobilePlatform,
              showShare: state.mobilePlatform,
              onShare: state.shareLastExport,
            ),
          ],
        ],
      ),
    );
  }
}

class _ExportResultSummary extends StatelessWidget {
  const _ExportResultSummary({
    required this.result,
    required this.path,
    required this.onOpenDirectory,
    this.showOpenDirectory = true,
    this.showShare = false,
    this.onShare,
  });

  final BookExportResult result;
  final String? path;
  final Future<void> Function() onOpenDirectory;
  final bool showOpenDirectory;
  final bool showShare;
  final Future<void> Function()? onShare;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final summary = result.finalSummary;
    final size = summary.uniformPageSize;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '导出结果',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            '页数 ${summary.pageCount} 页'
            '${size == null ? '' : ' · 尺寸 ${size.widthMm.toStringAsFixed(1)} × ${size.heightMm.toStringAsFixed(1)} mm'}',
            key: const ValueKey('export-result-summary'),
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            '逻辑页 ${result.logicalPageCount} 页'
            '${result.plan == null ? '' : ' · 纸张 ${result.plan!.sheetCount} 张 · 补白 ${result.plan!.blankPageCount} 页'}',
            style: small,
          ),
          if (path != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              path!,
              style: small,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if ((path != null && showOpenDirectory) || showShare) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (path != null && showOpenDirectory)
                  OutlinedButton.icon(
                    key: const ValueKey('open-export-directory-button'),
                    onPressed: onOpenDirectory,
                    icon: const Icon(Icons.folder_open_outlined, size: 18),
                    label: const Text('打开所在目录'),
                  ),
                if (showShare)
                  OutlinedButton.icon(
                    key: const ValueKey('share-export-button'),
                    onPressed: onShare,
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('分享 PDF'),
                  ),
              ],
            ),
          ],
          for (final warning in result.warnings) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              warning,
              style: textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
        ],
      ),
    );
  }
}

class _BrowserSettingsCard extends StatefulWidget {
  const _BrowserSettingsCard({
    required this.customPath,
    required this.onChanged,
  });

  final String? customPath;
  final ValueChanged<String?> onChanged;

  @override
  State<_BrowserSettingsCard> createState() => _BrowserSettingsCardState();
}

class _BrowserSettingsCardState extends State<_BrowserSettingsCard> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.customPath ?? '');
  }

  @override
  void didUpdateWidget(covariant _BrowserSettingsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final custom = widget.customPath ?? '';
    if (custom != (oldWidget.customPath ?? '') && custom != _controller.text) {
      _controller.text = custom;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final detected = BrowserLocator.locate();
    final effective = BrowserLocator.locate(customPath: widget.customPath);
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeader(
            icon: Icons.settings_outlined,
            title: '无头浏览器',
            subtitle: '桌面端导出 PDF 使用 Edge / Chrome / Chromium 无头模式',
          ),
          const SizedBox(height: 8),
          Text('自动探测：${detected ?? '未找到'}', style: small),
          const SizedBox(height: 2),
          Text(
            '当前使用：${effective ?? '未找到可用浏览器'}',
            key: const ValueKey('browser-effective-path'),
            style: small,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const ValueKey('browser-path-field'),
                  controller: _controller,
                  decoration: const InputDecoration(
                    hintText: '自定义浏览器可执行文件路径（留空则自动探测）',
                  ),
                  onSubmitted: widget.onChanged,
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                key: const ValueKey('browser-path-apply'),
                onPressed: () => widget.onChanged(_controller.text),
                child: const Text('应用'),
              ),
              const SizedBox(width: 4),
              TextButton(
                key: const ValueKey('browser-path-reset'),
                onPressed: () {
                  _controller.clear();
                  widget.onChanged(null);
                },
                child: const Text('恢复自动探测'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
