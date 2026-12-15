// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/models/song_lyrics.dart';
import 'app_state.dart';
import 'pages/about_page.dart';
import 'pages/export_page.dart';
import 'pages/layout_page.dart';
import 'pages/songs_page.dart';
import 'widgets/binding_legend.dart';
import 'widgets/onboarding_dialog.dart';
import 'widgets/song_paper_preview.dart';

/// 响应式外壳：>= 840dp 为「导航栏 + 工作区 + 实时预览」三区；
/// < 840dp 为底部三标签 + 预览独立页。
class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  static const double wideBreakpoint = 840;

  static String titleOf(ActiveTab tab) => switch (tab) {
    ActiveTab.songs => '歌曲管理',
    ActiveTab.layout => '排版样式',
    ActiveTab.export => '装订与导出',
  };

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    // 首次启动（偏好里 onboarding_completed 不是 true）自动弹出一次使用说明。
    if (state.onboardingPromptPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        if (!state.onboardingPromptPending) return;
        state.markOnboardingPromptHandled();
        showOnboardingDialog(context, state);
      });
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= wideBreakpoint;
        return wide ? _WideShell(state: state) : _NarrowShell(state: state);
      },
    );
  }
}

class _WideShell extends StatelessWidget {
  const _WideShell({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: <Widget>[
            NavigationRail(
              key: const ValueKey('navigation-rail'),
              selectedIndex: state.tab.index,
              onDestinationSelected: (index) =>
                  state.selectTab(ActiveTab.values[index]),
              labelType: NavigationRailLabelType.all,
              minWidth: 84,
              backgroundColor: scheme.surface,
              destinations: const <NavigationRailDestination>[
                NavigationRailDestination(
                  icon: Icon(Icons.library_music_outlined),
                  label: Text('歌曲管理'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.tune_outlined),
                  label: Text('排版样式'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.print_outlined),
                  label: Text('装订与导出'),
                ),
              ],
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            key: const ValueKey('help-button'),
                            tooltip: '使用说明',
                            icon: const Icon(Icons.help_outline),
                            onPressed: () =>
                                showOnboardingDialog(context, state),
                          ),
                          IconButton(
                            key: const ValueKey('about-button'),
                            tooltip: '关于软件',
                            icon: const Icon(Icons.info_outline),
                            onPressed: () => openAboutPage(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            VerticalDivider(width: 1, color: scheme.outlineVariant),
            Expanded(
              child: Column(
                children: <Widget>[
                  _TopBar(title: HomeShell.titleOf(state.tab), state: state),
                  Expanded(child: _tabPage(state, showLegend: false)),
                ],
              ),
            ),
            VerticalDivider(width: 1, color: scheme.outlineVariant),
            SizedBox(
              width: 372,
              child: _PreviewPanel(
                key: const ValueKey('preview-panel'),
                state: state,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NarrowShell extends StatelessWidget {
  const _NarrowShell({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(HomeShell.titleOf(state.tab)),
        actions: <Widget>[
          if (state.tab != ActiveTab.export)
            IconButton(
              key: const ValueKey('open-preview-button'),
              tooltip: '排版预览',
              icon: const Icon(Icons.visibility_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const _FullScreenPreviewPage(),
                ),
              ),
            ),
          IconButton(
            key: const ValueKey('help-button'),
            tooltip: '使用说明',
            icon: const Icon(Icons.help_outline),
            onPressed: () => showOnboardingDialog(context, state),
          ),
          IconButton(
            key: const ValueKey('about-button'),
            tooltip: '关于软件',
            icon: const Icon(Icons.info_outline),
            onPressed: () => openAboutPage(context),
          ),
          _ThemeMenu(state: state),
        ],
      ),
      body: SafeArea(child: _tabPage(state, showLegend: true)),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (state.tab == ActiveTab.export) const ExportActionBar(),
          NavigationBar(
            key: const ValueKey('navigation-bar'),
            backgroundColor: scheme.surface,
            selectedIndex: state.tab.index,
            onDestinationSelected: (index) =>
                state.selectTab(ActiveTab.values[index]),
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                label: '歌曲管理',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                label: '排版样式',
              ),
              NavigationDestination(
                icon: Icon(Icons.print_outlined),
                label: '装订与导出',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _tabPage(AppState state, {required bool showLegend}) {
  return switch (state.tab) {
    ActiveTab.songs => const SongsPage(),
    ActiveTab.layout => const LayoutPage(),
    ActiveTab.export => ExportPage(showLegend: showLegend),
  };
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.state});

  final String title;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      height: 52,
      padding: const EdgeInsets.only(left: 16, right: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _ThemeMenu(state: state),
        ],
      ),
    );
  }
}

class _ThemeMenu extends StatelessWidget {
  const _ThemeMenu({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ThemeMode>(
      key: const ValueKey('theme-menu'),
      tooltip: '主题',
      icon: Icon(switch (state.themeMode) {
        ThemeMode.system => Icons.brightness_auto_outlined,
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
      }),
      onSelected: state.setThemeMode,
      itemBuilder: (context) => <PopupMenuEntry<ThemeMode>>[
        const PopupMenuItem<ThemeMode>(
          key: ValueKey('theme-option-system'),
          value: ThemeMode.system,
          child: Text('跟随系统'),
        ),
        const PopupMenuItem<ThemeMode>(
          key: ValueKey('theme-option-light'),
          value: ThemeMode.light,
          child: Text('浅色'),
        ),
        const PopupMenuItem<ThemeMode>(
          key: ValueKey('theme-option-dark'),
          value: ThemeMode.dark,
          child: Text('深色'),
        ),
      ],
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.visibility_outlined,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                '实时预览',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                state.tab == ActiveTab.export ? '装订结构' : '纸张比例',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: state.tab == ActiveTab.export
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: BindingPreviewPanel(
                    data: BindingLegendData.fromPlan(state.buildPlan()),
                  ),
                )
              : _SongPreviewPane(state: state),
        ),
      ],
    );
  }
}

class _SongPreviewPane extends StatelessWidget {
  const _SongPreviewPane({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final SongLyrics? song = state.selectedSong;
    if (song == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '导入歌曲并选中一首后，这里按纸张真实比例显示排版预览',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${song.groups.length} 组',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Center(
              child: SongPaperPreview(
                key: const ValueKey('song-paper-preview'),
                song: song,
                options: state.layout,
                pageNumber: state.estimatedStartPageForSelected ?? 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FullScreenPreviewPage extends StatelessWidget {
  const _FullScreenPreviewPage();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final song = state.selectedSong;
    return Scaffold(
      appBar: AppBar(title: const Text('排版预览')),
      body: SafeArea(
        child: song == null
            ? const Center(child: Text('先在歌曲管理里导入并选中一首歌'))
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: SongPaperPreview(
                    key: const ValueKey('fullscreen-song-paper-preview'),
                    song: song,
                    options: state.layout,
                    pageNumber: state.estimatedStartPageForSelected ?? 2,
                  ),
                ),
              ),
      ),
    );
  }
}
