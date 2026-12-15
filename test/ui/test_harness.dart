// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';

import 'package:flutter/foundation.dart' show UniqueKey;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/app.dart';
import 'package:lyrics_book/core/book/book_layout_options.dart';
import 'package:lyrics_book/core/export/book_exporter.dart';
import 'package:lyrics_book/core/imposition/imposition_options.dart';
import 'package:lyrics_book/core/imposition/imposition_plan.dart';
import 'package:lyrics_book/core/imposition/imposition_planner.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/core/models/song_lyrics.dart';
import 'package:lyrics_book/core/pdf/pdf_structure.dart';
import 'package:lyrics_book/ui/app_state.dart';
import 'package:lyrics_book/ui/services/app_preferences.dart';
import 'package:lyrics_book/ui/services/book_export_bridge.dart';
import 'package:lyrics_book/ui/services/html_preview_service.dart';
import 'package:lyrics_book/ui/services/lrc_file_picker.dart';
import 'package:lyrics_book/ui/services/platform_launcher.dart';

import '../support/minimal_pdf.dart';

/// 加载真实字体，避免测试里的方块字体把文本宽度放大导致假溢出。
Future<void> loadAppFonts() async {
  for (final entry in const <(String, String)>[
    ('LXGWNeoXiHei', 'assets/fonts/LXGWNeoXiHei.ttf'),
    ('IPAexGothic', 'assets/fonts/ipaexg.ttf'),
  ]) {
    try {
      final loader = FontLoader(entry.$1)..addFont(rootBundle.load(entry.$2));
      await loader.load();
    } on Object {
      // 字体不可用时退回测试默认字体
    }
  }
}

class FakeLrcFilePicker implements LrcFilePicker {
  FakeLrcFilePicker({
    List<LrcSourceFile>? files,
    List<LrcSourceFile>? directory,
  }) : files = files ?? const <LrcSourceFile>[],
       directory = directory ?? const <LrcSourceFile>[];

  List<LrcSourceFile> files;
  List<LrcSourceFile> directory;
  int pickCalls = 0;
  int directoryCalls = 0;

  @override
  Future<List<LrcSourceFile>> pickFiles() async {
    pickCalls++;
    return files;
  }

  @override
  Future<List<LrcSourceFile>> pickDirectory() async {
    directoryCalls++;
    return directory;
  }
}

class FakeExportBridge implements BookExportBridge {
  FakeExportBridge({this.supported = true});

  final bool supported;

  @override
  bool get isSupported => supported;

  int logicalCalls = 0;
  int imposedCalls = 0;
  int directCalls = 0;
  ImpositionOptions? lastImposition;
  BookLayoutOptions? lastLayout;
  double? lastBleed;
  bool lastCropMarks = false;

  BookExportResult _result({
    required int pages,
    required double widthMm,
    required double heightMm,
    required int logicalPages,
    ImpositionPlan? plan,
  }) {
    final bytes = buildMinimalPdf(
      pages,
      widthPt: widthMm / 25.4 * 72,
      heightPt: heightMm / 25.4 * 72,
    );
    final summary = PdfStructureInspector.inspect(bytes);
    return BookExportResult(
      finalPdfBytes: bytes,
      logicalPdfBytes: bytes,
      logicalPageCount: logicalPages,
      logicalSummary: summary,
      finalSummary: summary,
      html: '<html></html>',
      plan: plan,
    );
  }

  @override
  Future<BookExportResult> exportLogical({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
  }) async {
    logicalCalls++;
    lastLayout = layout;
    return _result(
      pages: 3,
      widthMm: layout.pageWidthMm,
      heightMm: layout.pageHeightMm,
      logicalPages: 3,
    );
  }

  @override
  Future<BookExportResult> exportImposed({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required ImpositionOptions imposition,
  }) async {
    imposedCalls++;
    lastImposition = imposition;
    lastLayout = layout;
    final plan = ImpositionPlanner.plan(5, options: imposition);
    return _result(
      pages: plan.sheets.length,
      widthMm: plan.sheetWidthMm,
      heightMm: plan.sheetHeightMm,
      logicalPages: 5,
      plan: plan,
    );
  }

  @override
  Future<BookExportResult> exportDirectPages({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
    required double bleedMm,
    required bool cornerCropMarks,
  }) async {
    directCalls++;
    lastBleed = bleedMm;
    lastCropMarks = cornerCropMarks;
    lastLayout = layout;
    return _result(
      pages: 3,
      widthMm: layout.pageWidthMm + bleedMm * 2,
      heightMm: layout.pageHeightMm + bleedMm * 2,
      logicalPages: 3,
    );
  }

  @override
  void dispose() {}
}

class FakeHtmlPreviewService implements HtmlPreviewService {
  int startCalls = 0;
  int stopCalls = 0;
  bool _running = false;
  String? _url;

  @override
  bool get isRunning => _running;

  @override
  String? get url => _url;

  @override
  Future<String> start({
    required List<SongLyrics> songs,
    required BookLayoutOptions layout,
  }) async {
    startCalls++;
    _running = true;
    _url = 'http://127.0.0.1:9999';
    return _url!;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _running = false;
    _url = null;
  }
}

class FakePlatformLauncher implements PlatformLauncher {
  final List<String> openedUrls = <String>[];
  final List<String> openedDirectories = <String>[];

  @override
  Future<void> openUrl(String url) async {
    openedUrls.add(url);
  }

  @override
  Future<void> openDirectory(String path) async {
    openedDirectories.add(path);
  }
}

class RecordingShare {
  final List<String> names = <String>[];
  final List<Uint8List> payloads = <Uint8List>[];

  Future<void> call(String name, Uint8List bytes) async {
    names.add(name);
    payloads.add(bytes);
  }
}

class RecordingSave {
  final List<String> names = <String>[];
  final List<Uint8List> payloads = <Uint8List>[];

  Future<String?> call(String name, Uint8List bytes) async {
    names.add(name);
    payloads.add(bytes);
    return 'C:/out/$name';
  }
}

LrcSourceFile lrcSource(String name, String content) => LrcSourceFile(
  fileName: name,
  bytes: Uint8List.fromList(utf8.encode(content)),
  path: '/music/$name',
);

/// 组装一个带全部假服务的 AppState。
({AppState state, FakeExportBridge bridge, FakeLrcFilePicker picker, FakeHtmlPreviewService preview, FakePlatformLauncher launcher, RecordingSave save, RecordingShare share})
buildHarness({
  List<LrcSourceFile> initialFiles = const <LrcSourceFile>[],
  FakeLrcFilePicker? picker,
  FakeExportBridge? bridge,
  FakeHtmlPreviewService? preview,
  FakePlatformLauncher? launcher,
  AppPreferencesStore? preferences,
  bool mobilePlatform = false,
}) {
  final fakeBridge = bridge ?? FakeExportBridge();
  final fakePicker = picker ?? FakeLrcFilePicker();
  final fakePreview = preview ?? FakeHtmlPreviewService();
  final fakeLauncher = launcher ?? FakePlatformLauncher();
  final recorder = RecordingSave();
  final shareRecorder = RecordingShare();
  final store =
      preferences ??
      InMemoryPreferencesStore(<String, Object?>{
        PrefKeys.onboardingCompleted: true,
      });
  final state = AppState(
    picker: fakePicker,
    exportBridge: fakeBridge,
    previewService: fakePreview,
    launcher: fakeLauncher,
    preferences: store,
    mobilePlatform: mobilePlatform,
    initialFiles: initialFiles,
    savePdf: recorder.call,
    sharePdf: shareRecorder.call,
  );
  return (
    state: state,
    bridge: fakeBridge,
    picker: fakePicker,
    preview: fakePreview,
    launcher: fakeLauncher,
    save: recorder,
    share: shareRecorder,
  );
}

Future<void> pumpBookApp(
  WidgetTester tester,
  AppState state, {
  Size size = const Size(1280, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(LyricsBookApp(key: UniqueKey(), state: state));
  await tester.pumpAndSettle();
}

/// 先滚动到可见再点击（ListView 中下部的控件）。
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
