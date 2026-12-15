// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/app_info.dart';
import '../core/book/book_layout_options.dart';
import '../core/book/page_estimator.dart';
import '../core/export/book_exporter.dart';
import '../core/imposition/imposition_guidance.dart';
import '../core/imposition/imposition_options.dart';
import '../core/imposition/imposition_plan.dart';
import '../core/imposition/imposition_planner.dart';
import '../core/lrc/lrc_metadata.dart';
import '../core/lrc/lrc_parser.dart';
import '../core/lrc/sample_lyrics.dart';
import '../core/models/song_import.dart';
import '../core/models/song_language.dart';
import '../core/models/song_lyrics.dart';
import 'platform.dart';
import 'services/app_preferences.dart';
import 'services/book_export_bridge.dart';
import 'services/html_preview_service.dart';
import 'services/lrc_file_picker.dart';
import 'services/platform_launcher.dart';
import 'services/share_service.dart';

/// 三个工作页。
enum ActiveTab { songs, layout, export }

/// 保存 PDF 的回调：返回写入后的路径，用户取消时返回 null。
typedef PdfSaveCallback =
    Future<String?> Function(String suggestedName, Uint8List bytes);

/// 一首导入歌曲的运行时记录。
class SongRecord {
  SongRecord({required this.source, required this.entry, this.forcedLanguage});

  final LrcSourceFile source;
  SongImportEntry entry;

  /// 用户手动覆写的语言（空表示使用自动检测）。
  SongLanguage? forcedLanguage;

  String get fileName => source.fileName;

  SongLyrics? get song => entry.song;

  String get title => entry.displayTitle;
}

/// 应用级状态与动作（ChangeNotifier，轻量、无隐藏副作用）。
class AppState extends ChangeNotifier {
  AppState({
    LrcFilePicker? picker,
    BookExportBridge? exportBridge,
    PdfSaveCallback? savePdf,
    SharePdfCallback? sharePdf,
    PlatformLauncher? launcher,
    HtmlPreviewService? previewService,
    ThemeMode themeMode = ThemeMode.system,
    bool? mobilePlatform,
    AppPreferencesStore? preferences,
    List<LrcSourceFile> initialFiles = const <LrcSourceFile>[],
  }) : _picker = picker ?? const SystemLrcFilePicker(),
       _preferences = preferences ?? InMemoryPreferencesStore(),
       _savePdf = savePdf ?? _systemSavePdf,
       _sharePdf = sharePdf ?? sharePdfWithSystem,
       _launcher = launcher ?? const SystemPlatformLauncher(),
       _previewService =
           previewService ??
           LocalHtmlPreviewService(
             launcher: launcher ?? const SystemPlatformLauncher(),
           ),
       _themeMode = themeMode,
       _mobilePlatform = mobilePlatform ?? isMobilePlatform {
    _exportBridge =
        exportBridge ??
        defaultBookExportBridge(browserPathProvider: () => _customBrowserPath);
    if (initialFiles.isNotEmpty) {
      importSources(initialFiles);
    }
  }

  final LrcFilePicker _picker;
  final AppPreferencesStore _preferences;
  final bool _mobilePlatform;
  late final BookExportBridge _exportBridge;
  final PdfSaveCallback _savePdf;
  final SharePdfCallback _sharePdf;
  final PlatformLauncher _launcher;
  final HtmlPreviewService _previewService;

  // ---- 页面/主题 ----
  ThemeMode _themeMode;
  ActiveTab _tab = ActiveTab.songs;

  // ---- 偏好/引导 ----
  bool _preferencesLoaded = false;
  bool _onboardingCompleted = false;
  bool _onboardingPromptPending = false;

  // ---- 歌曲 ----
  final List<SongRecord> _records = <SongRecord>[];
  int _selectedRecordIndex = 0;
  final Set<String> _extraFilterPrefixes = <String>{};
  final Set<String> _removedFilterPrefixes = <String>{};

  // ---- 排版 ----
  BookLayoutOptions _layout = const BookLayoutOptions();
  bool _useOriginalIpaFont = false;

  // ---- 装订 ----
  bool _impositionEnabled = true;
  BindingMode _bindingMode = BindingMode.saddleStitch;
  FlipMode _flipMode = FlipMode.shortEdge;
  CreepOptions _creep = CreepGuidance.defaults();
  int _signaturePageCount = 16;
  bool _foldOnRight = false;
  bool _directBleed = false;
  String? _customBrowserPath;

  // ---- 运行态 ----
  bool _busy = false;
  String? _statusMessage;
  String? _errorMessage;
  BookExportResult? _lastExport;
  String? _lastExportPath;
  String? _lastExportFileName;
  bool _htmlPreviewActive = false;
  String? _htmlPreviewUrl;

  // ---------------------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------------------

  ThemeMode get themeMode => _themeMode;

  ActiveTab get tab => _tab;

  List<SongRecord> get records => List<SongRecord>.unmodifiable(_records);

  int get selectedRecordIndex => _selectedRecordIndex;

  SongRecord? get selectedRecord => _records.isEmpty
      ? null
      : _records[_selectedRecordIndex.clamp(0, _records.length - 1)];

  SongLyrics? get selectedSong => selectedRecord?.song;

  /// 进入排版的歌曲（已解析 + 用户取消跳过的纯音乐）。
  List<SongLyrics> get includedSongs => <SongLyrics>[
    for (final record in _records)
      if (record.entry.isIncluded && record.song != null) record.song!,
  ];

  List<SongRecord> get instrumentalRecords => _records
      .where((r) => r.entry.status == SongImportStatus.skippedInstrumental)
      .toList();

  int get skippedCount => _records.where((r) => !r.entry.isIncluded).length;

  BookLayoutOptions get layout => _layout;

  /// 是否使用原始授权字体 IPAexGothic（默认 false，使用霞鹜新晰黑 LXGWNeoXiHei）。
  bool get useOriginalIpaFont => _useOriginalIpaFont;

  /// 当前全局生效的字体族名称（UI CJK 回退、纸张预览、HTML/PDF 导出统一使用）。
  String get activeFontFamily => _useOriginalIpaFont
      ? AppInfo.originalIpaFontFamily
      : AppInfo.defaultFontFamily;

  /// 当前全局生效的本地字体资产路径。
  String get activeFontAssetPath => _useOriginalIpaFont
      ? AppInfo.originalIpaFontAsset
      : AppInfo.defaultFontAsset;

  bool get impositionEnabled => _impositionEnabled;

  BindingMode get bindingMode => _bindingMode;

  FlipMode get flipMode => _flipMode;

  CreepOptions get creep => _creep;

  int get signaturePageCount => _signaturePageCount;

  bool get foldOnRight => _foldOnRight;

  bool get directBleed => _directBleed;

  String? get customBrowserPath => _customBrowserPath;

  bool get busy => _busy;

  String? get statusMessage => _statusMessage;

  String? get errorMessage => _errorMessage;

  BookExportResult? get lastExport => _lastExport;

  String? get lastExportPath => _lastExportPath;

  bool get htmlPreviewActive => _htmlPreviewActive;

  String? get htmlPreviewUrl => _htmlPreviewUrl;

  bool get exportSupported => _exportBridge.isSupported;

  /// 首次启动引导是否待弹出（只弹一次，由外壳消费后置为 false）。
  bool get onboardingPromptPending => _onboardingPromptPending;

  bool get onboardingCompleted => _onboardingCompleted;

  bool get preferencesLoaded => _preferencesLoaded;

  /// 当前是否走移动端 UI 分支（Android / iOS；测试可注入）。
  bool get mobilePlatform => _mobilePlatform;

  Set<String> get extraFilterPrefixes =>
      Set<String>.unmodifiable(_extraFilterPrefixes);

  Set<String> get removedFilterPrefixes =>
      Set<String>.unmodifiable(_removedFilterPrefixes);

  /// 当前生效的制作人员过滤关键字（默认 - 删除 + 新增），按长度降序。
  List<String> get effectiveFilterPrefixes {
    final removed = _removedFilterPrefixes.map((e) => e.toLowerCase()).toSet();
    final result = <String>{
      ...LyricMetadataFilter.defaultPrefixes.where(
        (p) => !removed.contains(p.toLowerCase()),
      ),
      ..._extraFilterPrefixes,
    }.toList();
    result.sort((a, b) => b.length.compareTo(a.length));
    return result;
  }

  /// 预估逻辑总页数 N（含目录），用于装订图例与导出摘要。
  int get estimatedLogicalPageCount =>
      PageEstimator.estimate(includedSongs, _layout);

  /// 选中歌曲的预估起始页码（含目录页）；无选中歌曲返回 null。
  int? get estimatedStartPageForSelected {
    final current = selectedRecord;
    if (current == null || current.song == null) return null;
    if (!current.entry.isIncluded) return null;
    var page = 1; // 目录页
    for (final record in _records) {
      if (identical(record, current)) return page;
      if (record.entry.isIncluded && record.song != null) {
        page += PageEstimator.estimate(
          <SongLyrics>[record.song!],
          _layout,
          includeToc: false,
        );
      }
    }
    return null;
  }

  /// 按当前设置生成的拼版参数。
  ImpositionOptions buildImpositionOptions() {
    final isA5 = _layout.pageWidthMm <= 160;
    final pageWidth = isA5 ? 148.5 : _layout.pageWidthMm;
    final pageHeight = _layout.pageHeightMm;
    final sheetWidth = isA5 ? 297.0 : _layout.pageWidthMm * 2;
    final sheetHeight = pageHeight;
    return ImpositionOptions(
      mode: _bindingMode,
      flipMode: _flipMode,
      sheetWidthMm: sheetWidth,
      sheetHeightMm: sheetHeight,
      pageWidthMm: pageWidth,
      pageHeightMm: pageHeight,
      signaturePageCount: _signaturePageCount,
      creep: _creep,
      blankPagePlacement: BlankPagePlacement.beforeBackCover,
      backCoverPageCount: 0,
      foldOnRight: _foldOnRight,
    );
  }

  /// 按预估页数生成的拼版方案（N=0 时为空方案）。
  ImpositionPlan buildPlan() => ImpositionPlanner.plan(
    estimatedLogicalPageCount,
    options: buildImpositionOptions(),
  );

  /// 骑马钉厚度提醒：N > 48 时建议换分帖锁线或中裁叠放。
  bool get showsSaddleReminder =>
      _impositionEnabled &&
      _bindingMode == BindingMode.saddleStitch &&
      estimatedLogicalPageCount > 48;

  // ---------------------------------------------------------------------------
  // 主题 / 页签 / 选择
  // ---------------------------------------------------------------------------

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    unawaited(_preferences.setString(PrefKeys.themeMode, mode.name));
  }

  // ---------------------------------------------------------------------------
  // 偏好加载与首次使用引导
  // ---------------------------------------------------------------------------

  /// 读取持久化的引导状态、主题与自定义浏览器路径（应用启动时调用一次）。
  Future<void> loadPreferences() async {
    if (_preferencesLoaded) return;
    _preferencesLoaded = true;
    try {
      final themeName = await _preferences.getString(PrefKeys.themeMode);
      if (themeName != null) {
        for (final mode in ThemeMode.values) {
          if (mode.name == themeName) {
            _themeMode = mode;
            break;
          }
        }
      }
      final browser = await _preferences.getString(PrefKeys.customBrowserPath);
      if (browser != null && browser.trim().isNotEmpty) {
        _customBrowserPath = browser.trim();
      }
      final useIpa =
          await _preferences.getBool(PrefKeys.useOriginalIpaFont) ?? false;
      _useOriginalIpaFont = useIpa;
      _layout = _layout.withOriginalIpaFont(useIpa);
      final completed =
          await _preferences.getBool(PrefKeys.onboardingCompleted) ?? false;
      _onboardingCompleted = completed;
      if (!completed) {
        _onboardingPromptPending = true;
      }
    } on Object {
      // 偏好存储不可用时不再自动打扰
      _onboardingCompleted = true;
    }
    notifyListeners();
  }

  /// 应用外壳弹出引导后调用，避免同一次会话内重复弹出。
  void markOnboardingPromptHandled() {
    if (!_onboardingPromptPending) return;
    _onboardingPromptPending = false;
    notifyListeners();
  }

  /// 关闭引导：记住「不再自动显示」的勾选结果。
  Future<void> completeOnboarding({bool dontShowAgain = true}) async {
    _onboardingCompleted = dontShowAgain;
    _onboardingPromptPending = false;
    notifyListeners();
    try {
      await _preferences.setBool(PrefKeys.onboardingCompleted, dontShowAgain);
    } on Object {
      // 写入失败不影响本次会话
    }
  }

  /// 载入内置的三首示例歌词（走与普通 .lrc 相同的解析管道）。
  Future<void> loadSampleSongs() async {
    final sources = <LrcSourceFile>[
      for (final sample in SampleLyrics.samples)
        LrcSourceFile(
          fileName: sample.fileName,
          bytes: Uint8List.fromList(utf8.encode(sample.content)),
          path: null,
        ),
    ];
    final added = importSources(sources);
    if (added > 0) {
      _selectedRecordIndex = _records.length - added;
      _statusMessage = '已载入 $added 首示例歌词';
      _tab = ActiveTab.songs;
    }
    notifyListeners();
  }

  /// 用系统浏览器打开外部链接（引导里的 163MusicLyrics 下载页等）。
  Future<void> openExternalUrl(String url) async {
    try {
      await _launcher.openUrl(url);
    } on Object catch (error) {
      _errorMessage = '打开链接失败: $error';
      notifyListeners();
    }
  }

  void selectTab(ActiveTab tab) {
    if (_tab == tab) return;
    _tab = tab;
    notifyListeners();
  }

  void selectRecord(int index) {
    if (index < 0 || index >= _records.length) return;
    if (_selectedRecordIndex == index) return;
    _selectedRecordIndex = index;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 歌曲导入与管理
  // ---------------------------------------------------------------------------

  LrcParser _buildParser(SongLanguage? forced) => LrcParser(
    options: LrcParseOptions(
      metadataFilter: LyricMetadataFilter(
        extraPrefixes: _extraFilterPrefixes,
        removedPrefixes: _removedFilterPrefixes,
      ),
      forcedLanguage: forced,
    ),
  );

  SongImportEntry _parseRecord(SongRecord record, SongLanguage? forced) =>
      LrcImporter(parser: _buildParser(forced)).importOne(record.source);

  Future<void> importFromPicker({bool directory = false}) async {
    if (_busy) return;
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final files = directory
          ? await _picker.pickDirectory()
          : await _picker.pickFiles();
      importSources(files);
    } on Object catch (error) {
      _errorMessage = '导入失败: $error';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// 直接导入（拖拽或其它来源给到的文件字节）；返回新增数量。
  int importSources(List<LrcSourceFile> files) {
    if (files.isEmpty) return 0;
    final importer = LrcImporter(parser: _buildParser(null));
    var added = 0;
    for (final file in files) {
      if (!file.fileName.toLowerCase().endsWith('.lrc')) continue;
      if (_records.any((r) => r.fileName == file.fileName)) continue;
      final entry = importer.importOne(file);
      _records.add(SongRecord(source: file, entry: entry));
      added++;
    }
    _statusMessage = added == 0 ? '没有新增的 .lrc 文件' : '已导入 $added 首';
    if (_records.isNotEmpty && _selectedRecordIndex >= _records.length) {
      _selectedRecordIndex = 0;
    }
    notifyListeners();
    return added;
  }

  /// 拖拽导入：桌面端把拖入的文件 / 文件夹路径交给这里。
  Future<void> importDroppedPaths(List<String> paths) async {
    final sources = <LrcSourceFile>[];
    for (final path in paths) {
      final type = FileSystemEntity.typeSync(path);
      if (type == FileSystemEntityType.directory) {
        sources.addAll(await SystemLrcFilePicker.readLrcDirectory(path));
      } else if (type == FileSystemEntityType.file &&
          path.toLowerCase().endsWith('.lrc')) {
        final file = File(path);
        final bytes = await file.readAsBytes();
        final name = file.uri.pathSegments.isEmpty
            ? path
            : file.uri.pathSegments.last;
        sources.add(LrcSourceFile(fileName: name, bytes: bytes, path: path));
      }
    }
    importSources(sources);
  }

  void reorderRecord(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _records.length) return;
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    target = target.clamp(0, _records.length - 1);
    final item = _records.removeAt(oldIndex);
    _records.insert(target, item);
    notifyListeners();
  }

  void sortByFileName() {
    _records.sort(
      (a, b) => a.fileName.toLowerCase().compareTo(b.fileName.toLowerCase()),
    );
    notifyListeners();
  }

  void sortByLanguage() {
    int rank(SongRecord r) {
      switch (r.song?.language ?? SongLanguage.unknown) {
        case SongLanguage.japanese:
          return 0;
        case SongLanguage.chinese:
          return 1;
        case SongLanguage.english:
          return 2;
        case SongLanguage.unknown:
          return 3;
      }
    }

    _records.sort((a, b) {
      final byLang = rank(a).compareTo(rank(b));
      if (byLang != 0) return byLang;
      return a.fileName.toLowerCase().compareTo(b.fileName.toLowerCase());
    });
    notifyListeners();
  }

  /// 纯音乐条目的“取消跳过 / 恢复跳过”。
  void setInstrumentalIncluded(String fileName, bool include) {
    final record = _records.where((r) => r.fileName == fileName).firstOrNull;
    if (record == null) return;
    if (record.entry.status != SongImportStatus.skippedInstrumental) return;
    record.entry = record.entry.copyWith(includeInstrumental: include);
    notifyListeners();
  }

  /// 手动覆写某首歌的语言（日 / 中 / 英），立即重新分组分类。
  void overrideLanguage(String fileName, SongLanguage language) {
    final record = _records.where((r) => r.fileName == fileName).firstOrNull;
    if (record == null) return;
    record.forcedLanguage = language;
    final reparsed = _parseRecord(record, language);
    record.entry = reparsed.copyWith(
      includeInstrumental:
          record.entry.includeInstrumental &&
          reparsed.status == SongImportStatus.skippedInstrumental,
    );
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 元数据过滤词管理
  // ---------------------------------------------------------------------------

  void addFilterPrefix(String prefix) {
    final value = prefix.trim();
    if (value.isEmpty) return;
    final lower = value.toLowerCase();
    if (LyricMetadataFilter.defaultPrefixes.any(
      (p) => p.toLowerCase() == lower,
    )) {
      _removedFilterPrefixes.removeWhere((p) => p.toLowerCase() == lower);
    } else {
      _extraFilterPrefixes.add(value);
    }
    _reparseAll();
  }

  void removeFilterPrefix(String prefix) {
    final lower = prefix.toLowerCase();
    final fromExtra = _extraFilterPrefixes
        .where((p) => p.toLowerCase() == lower)
        .toList();
    if (fromExtra.isNotEmpty) {
      _extraFilterPrefixes.removeAll(fromExtra);
    } else if (LyricMetadataFilter.defaultPrefixes.any(
      (p) => p.toLowerCase() == lower,
    )) {
      _removedFilterPrefixes.add(prefix);
    }
    _reparseAll();
  }

  void resetFilterPrefixes() {
    _extraFilterPrefixes.clear();
    _removedFilterPrefixes.clear();
    _reparseAll();
  }

  void _reparseAll() {
    for (final record in _records) {
      final reparsed = _parseRecord(record, record.forcedLanguage);
      record.entry = reparsed.copyWith(
        includeInstrumental:
            record.entry.includeInstrumental &&
            reparsed.status == SongImportStatus.skippedInstrumental,
      );
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 排版参数
  // ---------------------------------------------------------------------------

  void updateLayout(BookLayoutOptions next) {
    _layout = next;
    _useOriginalIpaFont = next.fontFamily == AppInfo.originalIpaFontFamily;
    notifyListeners();
  }

  /// 切换排版与界面 CJK 字体：false 为霞鹜新晰黑（默认），true 为原始 IPAexGothic。
  void setUseOriginalIpaFont(bool value) {
    final targetFamily = value
        ? AppInfo.originalIpaFontFamily
        : AppInfo.defaultFontFamily;
    final targetAsset = value
        ? AppInfo.originalIpaFontAsset
        : AppInfo.defaultFontAsset;
    if (_useOriginalIpaFont == value &&
        _layout.fontFamily == targetFamily &&
        _layout.fontAssetPath == targetAsset) {
      return;
    }
    _useOriginalIpaFont = value;
    _layout = _layout.withOriginalIpaFont(value);
    notifyListeners();
    unawaited(_preferences.setBool(PrefKeys.useOriginalIpaFont, value));
  }

  void setPaperSize({required double widthMm, required double heightMm}) {
    _layout = _layout.copyWith(pageWidthMm: widthMm, pageHeightMm: heightMm);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 装订参数
  // ---------------------------------------------------------------------------

  void setImpositionEnabled(bool value) {
    if (_impositionEnabled == value) return;
    _impositionEnabled = value;
    notifyListeners();
  }

  void setBindingMode(BindingMode mode) {
    if (_bindingMode == mode) return;
    _bindingMode = mode;
    notifyListeners();
  }

  void setFlipMode(FlipMode mode) {
    if (_flipMode == mode) return;
    _flipMode = mode;
    notifyListeners();
  }

  void setCreepEnabled(bool value) {
    _creep = _creep.copyWith(enabled: value);
    notifyListeners();
  }

  void setCreepPaperWeight(double gsm) {
    _creep = _creep.copyWith(paperWeightGsm: gsm);
    notifyListeners();
  }

  void setSignaturePageCount(int count) {
    if (_signaturePageCount == count) return;
    _signaturePageCount = count;
    notifyListeners();
  }

  void setFoldOnRight(bool value) {
    if (_foldOnRight == value) return;
    _foldOnRight = value;
    notifyListeners();
  }

  void setDirectBleed(bool value) {
    if (_directBleed == value) return;
    _directBleed = value;
    notifyListeners();
  }

  void setCustomBrowserPath(String? path) {
    final trimmed = path?.trim();
    final next = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    if (_customBrowserPath == next) return;
    _customBrowserPath = next;
    notifyListeners();
    unawaited(_preferences.setString(PrefKeys.customBrowserPath, next));
  }

  // ---------------------------------------------------------------------------
  // 浏览器 HTML 预览
  // ---------------------------------------------------------------------------

  Future<void> toggleHtmlPreview() async {
    if (_htmlPreviewActive) {
      await _previewService.stop();
      _htmlPreviewActive = false;
      _htmlPreviewUrl = null;
      notifyListeners();
      return;
    }
    final songs = includedSongs;
    if (songs.isEmpty) {
      _errorMessage = '还没有可预览的歌曲';
      notifyListeners();
      return;
    }
    try {
      final url = await _previewService.start(songs: songs, layout: _layout);
      _htmlPreviewActive = true;
      _htmlPreviewUrl = url;
      _errorMessage = null;
    } on Object catch (error) {
      _errorMessage = '打开浏览器预览失败: $error';
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 导出
  // ---------------------------------------------------------------------------

  Future<void> exportPdf() async {
    if (_busy) return;
    final songs = includedSongs;
    if (songs.isEmpty) {
      _errorMessage = '还没有可导出的歌曲';
      notifyListeners();
      return;
    }
    if (!_exportBridge.isSupported) {
      _errorMessage = '当前平台没有可用的 PDF 导出桥接，导出按钮已禁用';
      notifyListeners();
      return;
    }
    _busy = true;
    _errorMessage = null;
    _statusMessage = '正在导出 PDF…';
    notifyListeners();
    try {
      final BookExportResult result;
      if (_impositionEnabled) {
        result = await _exportBridge.exportImposed(
          songs: songs,
          layout: _layout,
          imposition: buildImpositionOptions(),
        );
      } else if (_directBleed) {
        result = await _exportBridge.exportDirectPages(
          songs: songs,
          layout: _layout,
          bleedMm: 3,
          cornerCropMarks: true,
        );
      } else {
        result = await _exportBridge.exportLogical(
          songs: songs,
          layout: _layout,
        );
      }
      final suggested = _impositionEnabled
          ? 'lyrics-book-${_bindingMode.id.toLowerCase()}.pdf'
          : 'lyrics-book-direct.pdf';
      final path = await _savePdf(suggested, result.finalPdfBytes);
      _lastExport = result;
      _lastExportPath = path;
      _lastExportFileName = suggested;
      _statusMessage = path == null ? '导出完成（未保存到磁盘）' : '已导出到 $path';
    } on Object catch (error) {
      _errorMessage = '导出失败: $error';
      _statusMessage = null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// 把最近一次导出的 PDF 交给系统分享面板（移动端按钮使用）。
  Future<void> shareLastExport() async {
    final result = _lastExport;
    if (result == null) {
      _errorMessage = '还没有可分享的导出结果';
      notifyListeners();
      return;
    }
    final fileName = _lastExportFileName ?? 'lyrics-book.pdf';
    try {
      await _sharePdf(fileName, result.finalPdfBytes);
    } on Object catch (error) {
      _errorMessage = '分享失败: $error';
      notifyListeners();
    }
  }

  Future<void> openExportDirectory() async {
    final path = _lastExportPath;
    if (path == null) return;
    try {
      await _launcher.openDirectory(_directoryOf(path));
    } on Object catch (error) {
      _errorMessage = '打开目录失败: $error';
      notifyListeners();
    }
  }

  static String _directoryOf(String filePath) {
    final slash = filePath.lastIndexOf('/');
    final backslash = filePath.lastIndexOf('\\');
    final index = slash > backslash ? slash : backslash;
    return index <= 0 ? filePath : filePath.substring(0, index);
  }

  static Future<String?> _systemSavePdf(
    String suggestedName,
    Uint8List bytes,
  ) async {
    final uri = await FilePicker.saveFile(
      dialogTitle: '导出 PDF',
      fileName: suggestedName,
      mimeType: 'application/pdf',
      bytes: bytes,
    );
    if (uri == null) return null;
    return uri.scheme == 'file' ? uri.toFilePath() : uri.toString();
  }

  @override
  void dispose() {
    _previewService.stop();
    _exportBridge.dispose();
    super.dispose();
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull {
    for (final item in this) {
      return item;
    }
    return null;
  }
}
