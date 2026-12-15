// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_info.dart';
import '../../core/book/book_asset_bundle.dart';
import '../../core/book/root_bundle_asset_bundle.dart';
import '../app_state.dart';
import '../widgets/common.dart';
import '../widgets/onboarding_dialog.dart';

/// 推入独立的「关于软件」页面。
Future<void> openAboutPage(
  BuildContext context, {
  BookAssetBundle bundle = const RootBundleAssetBundle(),
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => AboutPage(bundle: bundle),
    ),
  );
}

/// 独立「关于软件」页面：应用信息、字体授权与原始字体恢复开关、离线开源协议查阅。
class AboutPage extends StatelessWidget {
  const AboutPage({
    super.key,
    this.bundle = const RootBundleAssetBundle(),
  });

  final BookAssetBundle bundle;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      height: 1.5,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('关于软件')),
      body: SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('about-scroll-view'),
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // ---- 顶部标识区 ----
                  PaperCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 22,
                    ),
                    child: Column(
                      children: <Widget>[
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(15),
                            child: Image.asset(
                              AppInfo.appIconAsset,
                              key: const ValueKey('about-app-icon'),
                              width: 72,
                              height: 72,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          AppInfo.appName,
                          textAlign: TextAlign.center,
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppInfo.projectAndVersion,
                          key: const ValueKey('about-project-version'),
                          textAlign: TextAlign.center,
                          style: muted,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppInfo.tagline,
                          textAlign: TextAlign.center,
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ---- 项目信息卡片 ----
                  PaperCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const SectionHeader(
                          icon: Icons.code_outlined,
                          title: '项目信息',
                        ),
                        const SizedBox(height: 8),
                        _AboutLinkRow(
                          tileKey: const ValueKey('about-repo-tile'),
                          icon: Icons.account_tree_outlined,
                          title: 'GitHub 仓库',
                          subtitle: AppInfo.repositoryUrl,
                          trailing: Icons.open_in_new_outlined,
                          onTap: () =>
                              state.openExternalUrl(AppInfo.repositoryUrl),
                        ),
                        Divider(height: 1, color: scheme.outlineVariant),
                        _AboutLinkRow(
                          tileKey: const ValueKey('about-issues-tile'),
                          icon: Icons.bug_report_outlined,
                          title: '问题反馈',
                          subtitle: '前往 GitHub Issues 提交问题或改进建议',
                          trailing: Icons.open_in_new_outlined,
                          onTap: () =>
                              state.openExternalUrl(AppInfo.issuesUrl),
                        ),
                        Divider(height: 1, color: scheme.outlineVariant),
                        _AboutLinkRow(
                          tileKey: const ValueKey('about-onboarding-tile'),
                          icon: Icons.help_outline,
                          title: '使用说明',
                          subtitle: '重新打开三步快速上手引导',
                          trailing: Icons.chevron_right_outlined,
                          onTap: () => showOnboardingDialog(context, state),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ---- 字体授权与切换卡片 ----
                  PaperCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const SectionHeader(
                          icon: Icons.font_download_outlined,
                          title: '字体授权与切换',
                          subtitle: '遵循 IPA Font License Agreement v1.0 嵌入与替换规范',
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '默认内置字体为「霞鹜新晰黑 (LXGW Neo XiHei)」，系基于日本 IPA 发布的 '
                          'IPAexGothic 衍生改造而成的开源黑体，遵循 IPA Font License 1.0 分发。',
                          style: muted,
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SegmentedButton<bool>(
                            key: const ValueKey('about-font-segmented'),
                            showSelectedIcon: false,
                            segments: const <ButtonSegment<bool>>[
                              ButtonSegment<bool>(
                                value: false,
                                label: Text('霞鹜新晰黑（默认）'),
                              ),
                              ButtonSegment<bool>(
                                value: true,
                                label: Text('IPAexGothic（原始授权字体）'),
                              ),
                            ],
                            selected: <bool>{state.useOriginalIpaFont},
                            onSelectionChanged: (selected) =>
                                state.setUseOriginalIpaFont(selected.first),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '日文原始字体汉字字形与简体中文规范略有差异，可根据意愿随时恢复或切回。',
                          style: muted,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '当前生效：${state.activeFontFamily}（${state.activeFontAssetPath}）',
                          key: const ValueKey('about-active-font-text'),
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            OutlinedButton.icon(
                              key: const ValueKey('about-view-ipa-license'),
                              onPressed: () => showLicenseTextDialog(
                                context,
                                title: 'IPA Font License Agreement v1.0',
                                assetPath: AppInfo.ipaFontLicenseAsset,
                                bundle: bundle,
                              ),
                              icon: const Icon(
                                Icons.article_outlined,
                                size: 18,
                              ),
                              label: const Text('查看 IPA Font License v1.0 全文'),
                            ),
                            OutlinedButton.icon(
                              key: const ValueKey('about-ipa-website'),
                              onPressed: () => state.openExternalUrl(
                                AppInfo.ipaFontOfficialUrl,
                              ),
                              icon: const Icon(
                                Icons.open_in_new_outlined,
                                size: 18,
                              ),
                              label: const Text('IPA 字体官网'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ---- 开源许可证卡片 ----
                  PaperCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const SectionHeader(
                          icon: Icons.balance_outlined,
                          title: '开源许可证',
                        ),
                        const SizedBox(height: 8),
                        _AboutLinkRow(
                          tileKey: const ValueKey('about-view-gpl-license'),
                          icon: Icons.gavel_outlined,
                          title: '本项目协议：GPL-3.0-only',
                          subtitle: '点击离线查看本地 COPYING 协议全文',
                          trailing: Icons.article_outlined,
                          onTap: () => showLicenseTextDialog(
                            context,
                            title: 'GNU General Public License v3.0',
                            assetPath: AppInfo.gplLicenseAsset,
                            bundle: bundle,
                          ),
                        ),
                        Divider(height: 1, color: scheme.outlineVariant),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(
                                Icons.layers_outlined,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '内置排版组件：Paged.js / pdf-lib / pako（MIT）',
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '分页目录组件 Paged.js（MIT）、矢量拼版引擎 pdf-lib（MIT）与压缩组件 '
                                      'pako（MIT / Zlib）均内置于本地离线运行。',
                                      style: muted,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 1, color: scheme.outlineVariant),
                        _AboutLinkRow(
                          tileKey: const ValueKey('about-open-license-page'),
                          icon: Icons.receipt_long_outlined,
                          title: '开源软件许可',
                          subtitle: '查看全部第三方依赖开源许可及内置字体、离线 JS 组件授权全文',
                          trailing: Icons.chevron_right_outlined,
                          onTap: () => showLicensePage(
                            context: context,
                            applicationName: AppInfo.appName,
                            applicationVersion: AppInfo.versionTag,
                            applicationIcon: Padding(
                              padding: const EdgeInsets.only(top: 8, bottom: 4),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.asset(
                                  AppInfo.appIconSmallAsset,
                                  width: 48,
                                  height: 48,
                                ),
                              ),
                            ),
                            applicationLegalese:
                                'Copyright © 2025–2026 qazedc-abcd · GPL-3.0-only',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AboutLinkRow extends StatelessWidget {
  const _AboutLinkRow({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final IconData trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      key: tileKey,
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(trailing, size: 18, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// 离线协议全文弹窗（可滚动、可选中文本，纸墨 MD3 零阴影细描边）。
Future<void> showLicenseTextDialog(
  BuildContext context, {
  required String title,
  required String assetPath,
  BookAssetBundle bundle = const RootBundleAssetBundle(),
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => LicenseTextDialog(
      title: title,
      assetPath: assetPath,
      bundle: bundle,
    ),
  );
}

class LicenseTextDialog extends StatefulWidget {
  const LicenseTextDialog({
    super.key,
    required this.title,
    required this.assetPath,
    this.bundle = const RootBundleAssetBundle(),
  });

  final String title;
  final String assetPath;
  final BookAssetBundle bundle;

  @override
  State<LicenseTextDialog> createState() => _LicenseTextDialogState();
}

class _LicenseTextDialogState extends State<LicenseTextDialog> {
  late final Future<String> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.bundle.loadString(widget.assetPath);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final size = MediaQuery.sizeOf(context);
    final dialogWidth = size.width >= 640
        ? 560.0
        : (size.width - 64).clamp(220.0, 560.0);
    final dialogHeight = (size.height * 0.65).clamp(220.0, 520.0);

    return AlertDialog(
      key: const ValueKey('license-text-dialog'),
      elevation: 0,
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      title: Row(
        children: <Widget>[
          Icon(Icons.article_outlined, size: 20, color: scheme.onSurface),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: FutureBuilder<String>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  '无法读取协议文件（${widget.assetPath}）：${snapshot.error}',
                  style: textTheme.bodySmall?.copyWith(color: scheme.error),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            }
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Scrollbar(
                child: SingleChildScrollView(
                  key: const ValueKey('license-text-scroll'),
                  child: SelectionArea(
                    child: Text(
                      snapshot.data!,
                      key: const ValueKey('license-text-content'),
                      style: textTheme.bodySmall?.copyWith(
                        height: 1.5,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 16, 12),
      actions: <Widget>[
        TextButton(
          key: const ValueKey('license-dialog-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
