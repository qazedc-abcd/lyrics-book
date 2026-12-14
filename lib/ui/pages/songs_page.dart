// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/song_import.dart';
import '../../core/models/song_language.dart';
import '../app_state.dart';
import '../widgets/common.dart';

/// 歌曲管理：批量导入、拖拽排序、排序、纯音乐跳过报告、语言手动覆写、过滤词管理。
class SongsPage extends StatelessWidget {
  const SongsPage({super.key});

  /// 真实桌面端启用系统文件拖拽；flutter test 环境跳过（避免平台通道调用）。
  static bool get desktopDragDropEnabled {
    if (Platform.environment['FLUTTER_TEST'] == 'true') return false;
    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final records = state.records;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                key: const ValueKey('import-files-button'),
                onPressed: state.busy
                    ? null
                    : () => state.importFromPicker(directory: false),
                icon: const Icon(Icons.folder_open_outlined, size: 18),
                label: const Text('导入 .lrc'),
              ),
              if (!state.mobilePlatform)
                OutlinedButton.icon(
                  key: const ValueKey('import-folder-button'),
                  onPressed: state.busy
                      ? null
                      : () => state.importFromPicker(directory: true),
                  icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                  label: const Text('导入文件夹'),
                ),
              PopupMenuButton<String>(
                key: const ValueKey('sort-menu'),
                tooltip: '排序',
                onSelected: (value) {
                  if (value == 'name') {
                    state.sortByFileName();
                  } else if (value == 'language') {
                    state.sortByLanguage();
                  }
                },
                itemBuilder: (context) => const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    key: ValueKey('sort-by-name'),
                    value: 'name',
                    child: Text('按文件名排序'),
                  ),
                  PopupMenuItem<String>(
                    key: ValueKey('sort-by-language'),
                    value: 'language',
                    child: Text('按语言排序'),
                  ),
                ],
                child: _ToolbarGhost(icon: Icons.sort_outlined, label: '排序'),
              ),
              OutlinedButton.icon(
                key: const ValueKey('metadata-filter-button'),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const MetadataFilterDialog(),
                ),
                icon: const Icon(Icons.filter_alt_outlined, size: 18),
                label: const Text('元数据过滤词'),
              ),
            ],
          ),
        ),
        if (state.errorMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: <Widget>[
                Icon(Icons.error_outlined, size: 16, color: scheme.error),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    state.errorMessage!,
                    style: textTheme.bodySmall?.copyWith(color: scheme.error),
                  ),
                ),
              ],
            ),
          ),
        if (records.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '共 ${records.length} 首 · 纳入 ${state.includedSongs.length} 首'
                    ' · 跳过 ${state.skippedCount} 首',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (state.skippedCount > 0)
                  TextButton(
                    key: const ValueKey('skip-report-button'),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const SkipReportDialog(),
                    ),
                    child: const Text('跳过报告'),
                  ),
              ],
            ),
          ),
        Expanded(
          child: records.isEmpty
              ? _EmptySongs(desktopDragDrop: desktopDragDropEnabled)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: PaperCard(
                    padding: EdgeInsets.zero,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ReorderableListView.builder(
                        key: const ValueKey('song-list'),
                        buildDefaultDragHandles: false,
                        padding: EdgeInsets.zero,
                        itemCount: records.length,
                        onReorder: state.reorderRecord,
                        itemBuilder: (context, index) => _SongTile(
                          key: ValueKey('song-tile-${records[index].fileName}'),
                          index: index,
                          record: records[index],
                          selected: index == state.selectedRecordIndex,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );

    if (!desktopDragDropEnabled) return body;
    return DropTarget(
      onDragDone: (details) => state.importDroppedPaths(
        details.files.map((f) => f.path).toList(growable: false),
      ),
      child: body,
    );
  }
}

class _ToolbarGhost extends StatelessWidget {
  const _ToolbarGhost({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 18, color: scheme.onSurface),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: scheme.onSurface),
          ),
        ],
      ),
    );
  }
}

class _EmptySongs extends StatelessWidget {
  const _EmptySongs({required this.desktopDragDrop});

  final bool desktopDragDrop;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final state = context.read<AppState>();
    final muted = textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final folderImport = !state.mobilePlatform;

    Widget stepLine(String number, String text) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 18,
              child: Text(
                number,
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(child: Text(text, style: muted)),
          ],
        ),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.library_music_outlined,
                size: 40,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              Text('还没有导入歌曲', style: textTheme.titleSmall),
              const SizedBox(height: 6),
              Text(
                desktopDragDrop
                    ? '批量选择 .lrc 文件或整个文件夹，也可以直接把文件拖到这里'
                    : (folderImport ? '批量选择 .lrc 文件或整个文件夹' : '批量选择 .lrc 文件'),
                textAlign: TextAlign.center,
                style: muted,
              ),
              const SizedBox(height: 14),
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    stepLine(
                      '1',
                      '准备 .lrc 歌词，可带译文、罗马音与拼音（可用 163MusicLyrics 批量导出）',
                    ),
                    stepLine('2', '导入后在列表右侧点语言标签手动纠偏，纯音乐默认跳过可恢复'),
                    stepLine('3', '到排版与装订页预览，再导出 A4 骑马钉拼版或 A5 / A4 单页 PDF'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  FilledButton.icon(
                    key: const ValueKey('empty-load-samples-button'),
                    onPressed: state.loadSampleSongs,
                    icon: const Icon(Icons.play_arrow_outlined, size: 18),
                    label: const Text('载入示例歌词'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => state.importFromPicker(directory: false),
                    icon: const Icon(Icons.folder_open_outlined, size: 18),
                    label: const Text('选择文件'),
                  ),
                  if (folderImport)
                    OutlinedButton.icon(
                      onPressed: () => state.importFromPicker(directory: true),
                      icon: const Icon(
                        Icons.create_new_folder_outlined,
                        size: 18,
                      ),
                      label: const Text('选择文件夹'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SongTile extends StatelessWidget {
  const _SongTile({
    super.key,
    required this.index,
    required this.record,
    required this.selected,
  });

  final int index;
  final SongRecord record;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final state = context.read<AppState>();
    final entry = record.entry;
    final song = record.song;
    final status = entry.status;

    String subtitle;
    if (status == SongImportStatus.skippedInstrumental) {
      subtitle = entry.includeInstrumental
          ? '纯音乐 · 已取消跳过，将纳入排版'
          : '纯音乐 · 已跳过（打开右侧开关可纳入）';
    } else if (status == SongImportStatus.skippedEmpty) {
      subtitle = entry.message ?? '没有可排版的歌词行';
    } else if (status == SongImportStatus.failed) {
      subtitle = entry.message ?? '解析失败';
    } else if (song != null) {
      subtitle =
          '${song.groups.length} 组歌词'
          '${song.artist != null && song.artist!.isNotEmpty ? ' · ${song.artist}' : ''}';
    } else {
      subtitle = '未解析';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Material(
          color: selected ? scheme.surfaceContainerHigh : Colors.transparent,
          child: InkWell(
            onTap: () => state.selectRecord(index),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
              child: Row(
                children: <Widget>[
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        Icons.drag_indicator_outlined,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                record.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            if (status == SongImportStatus.skippedInstrumental)
                              _Chip(text: '纯音乐'),
                            if (status == SongImportStatus.skippedEmpty)
                              _Chip(text: '无歌词'),
                            if (status == SongImportStatus.failed)
                              _Chip(text: '解析失败'),
                            if (song != null &&
                                status == SongImportStatus.parsed) ...<Widget>[
                              const SizedBox(width: 6),
                              _LanguageMenu(record: record),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (status == SongImportStatus.skippedInstrumental)
                    Tooltip(
                      message: entry.includeInstrumental ? '恢复跳过' : '取消跳过',
                      child: Switch(
                        key: ValueKey('instrumental-switch-${record.fileName}'),
                        value: entry.includeInstrumental,
                        onChanged: (value) => state.setInstrumentalIncluded(
                          record.fileName,
                          value,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Divider(height: 1, color: scheme.outlineVariant),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}

/// 语言标签：点击后选择 日 / 中 / 英 覆盖自动检测结果。
class _LanguageMenu extends StatelessWidget {
  const _LanguageMenu({required this.record});

  final SongRecord record;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final state = context.read<AppState>();
    final language = record.song?.language ?? SongLanguage.unknown;
    return PopupMenuButton<SongLanguage>(
      key: ValueKey('lang-menu-${record.fileName}'),
      tooltip: '手动切换语言',
      onSelected: (value) => state.overrideLanguage(record.fileName, value),
      itemBuilder: (context) => <PopupMenuEntry<SongLanguage>>[
        for (final language in const <SongLanguage>[
          SongLanguage.japanese,
          SongLanguage.chinese,
          SongLanguage.english,
        ])
          PopupMenuItem<SongLanguage>(
            key: ValueKey('lang-option-${language.name}'),
            value: language,
            child: Text(language.badge),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          language.badge,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: scheme.onSurface),
        ),
      ),
    );
  }
}

/// 跳过报告：列出被跳过的曲目；纯音乐可当场取消跳过。
class SkipReportDialog extends StatelessWidget {
  const SkipReportDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final skipped = state.records
        .where((r) => !r.entry.isIncluded)
        .toList(growable: false);
    return AlertDialog(
      title: const Text('跳过报告'),
      content: SizedBox(
        width: 440,
        child: skipped.isEmpty
            ? const Text('当前没有跳过的曲目')
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final record in skipped)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    record.title,
                                    style: textTheme.bodyMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    record.entry.status ==
                                            SongImportStatus.skippedInstrumental
                                        ? (record.entry.includeInstrumental
                                              ? '纯音乐 · 已纳入'
                                              : '纯音乐 · 已跳过')
                                        : (record.entry.message ?? '已跳过'),
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (record.entry.status ==
                                SongImportStatus.skippedInstrumental)
                              Switch(
                                key: ValueKey(
                                  'report-instrumental-switch-${record.fileName}',
                                ),
                                value: record.entry.includeInstrumental,
                                onChanged: (value) =>
                                    state.setInstrumentalIncluded(
                                      record.fileName,
                                      value,
                                    ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('完成'),
        ),
      ],
    );
  }
}

/// 自定义元数据过滤词管理。
class MetadataFilterDialog extends StatefulWidget {
  const MetadataFilterDialog({super.key});

  @override
  State<MetadataFilterDialog> createState() => _MetadataFilterDialogState();
}

class _MetadataFilterDialogState extends State<MetadataFilterDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    context.read<AppState>().addFilterPrefix(value);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('元数据过滤词'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '行首为“关键字 + 冒号”的歌词行会被跳过（如 作词： / 调教： / Tuning:）。',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const ValueKey('filter-prefix-input'),
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: '新增关键字，例如 特别鸣谢',
                    ),
                    onSubmitted: (_) => _add(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('filter-prefix-add'),
                  onPressed: _add,
                  child: const Text('添加'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final prefix in state.effectiveFilterPrefixes)
                      InputChip(
                        label: Text(prefix),
                        deleteIcon: const Icon(Icons.close_outlined, size: 16),
                        onDeleted: () =>
                            context.read<AppState>().removeFilterPrefix(prefix),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const ValueKey('filter-reset'),
          onPressed: () => context.read<AppState>().resetFilterPrefixes(),
          child: const Text('恢复默认'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
