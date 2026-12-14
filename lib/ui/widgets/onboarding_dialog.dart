// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';

import '../app_state.dart';

/// 163MusicLyrics 发布页（引导中的外链）。
const String kMusicLyricsReleasesUrl =
    'https://github.com/jitwxs/163MusicLyrics/releases';

/// 弹出首次使用说明（首次启动自动弹出，也可从帮助按钮随时打开）。
Future<void> showOnboardingDialog(BuildContext context, AppState state) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => OnboardingDialog(state: state),
  );
}

/// 紧凑的 3 步使用说明对话框（纸墨 MD3：elevation 0、细描边、线性图标）。
class OnboardingDialog extends StatefulWidget {
  const OnboardingDialog({super.key, required this.state});

  final AppState state;

  @override
  State<OnboardingDialog> createState() => _OnboardingDialogState();
}

class _OnboardingDialogState extends State<OnboardingDialog> {
  bool _dontShowAgain = true;

  Future<void> _start() async {
    await widget.state.completeOnboarding(dontShowAgain: _dontShowAgain);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _loadSamples() async {
    await widget.state.completeOnboarding(dontShowAgain: _dontShowAgain);
    await widget.state.loadSampleSongs();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      height: 1.5,
    );
    final screenWidth = MediaQuery.sizeOf(context).width;
    final contentWidth = screenWidth >= 600
        ? 480.0
        : (screenWidth - 88).clamp(200.0, 480.0);

    Widget step(String number, String title, String body, {Widget? extra}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text(
                number,
                style: textTheme.labelSmall?.copyWith(color: scheme.onSurface),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(body, style: small),
                  ?extra,
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AlertDialog(
      elevation: 0,
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      title: Row(
        children: <Widget>[
          Icon(Icons.help_outline, size: 20, color: scheme.onSurface),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '使用说明',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: contentWidth,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              step(
                '1',
                '准备歌词',
                '支持 .lrc 歌词文件，可带中文、日文、英文原文，以及罗马音、拼音和中文译文。'
                '推荐用 163MusicLyrics 批量下载歌单歌词。',
                extra: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: const ValueKey('onboarding-link-163'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () =>
                          widget.state.openExternalUrl(kMusicLyricsReleasesUrl),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(Icons.open_in_new_outlined, size: 16),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '163MusicLyrics 下载页',
                              softWrap: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              step(
                '2',
                '导入与微调',
                '把 .lrc 文件拖进窗口，或用「导入 .lrc」「导入文件夹」批量选择。'
                '列表右侧点语言标签可手动纠偏（日 / 中 / 英）；'
                '纯音乐默认跳过，可在列表或跳过报告里随时恢复。',
              ),
              step(
                '3',
                '预览与导出',
                '默认输出 A4 骑马钉 2 合 1 拼版，打印时选择短边翻转。'
                '交给图文店或印厂时关闭拼版，直出 A5 / A4 单页 PDF，'
                '可加 3mm 出血与裁切角线。',
              ),
              Row(
                children: <Widget>[
                  Checkbox(
                    key: const ValueKey('onboarding-dont-show-checkbox'),
                    value: _dontShowAgain,
                    visualDensity: VisualDensity.compact,
                    onChanged: (value) =>
                        setState(() => _dontShowAgain = value ?? false),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () =>
                          setState(() => _dontShowAgain = !_dontShowAgain),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text('下次启动不再自动显示', style: small),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  key: const ValueKey('onboarding-about'),
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.asset(
                        'assets/icon/app_icon_256.png',
                        width: 28,
                        height: 28,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Lyrics Book · GPL-3.0-only', style: small),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(12, 4, 16, 12),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: <Widget>[
        TextButton(
          key: const ValueKey('onboarding-load-samples'),
          onPressed: _loadSamples,
          child: const Text('载入示例歌词体验'),
        ),
        FilledButton(
          key: const ValueKey('onboarding-start'),
          onPressed: _start,
          child: const Text('开始使用'),
        ),
      ],
    );
  }
}
