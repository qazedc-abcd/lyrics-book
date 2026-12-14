// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/lrc/lrc_decoder.dart';
import 'package:lyrics_book/core/lrc/lrc_parser.dart';
import 'package:lyrics_book/core/models/song_import.dart';
import 'package:lyrics_book/core/models/song_language.dart';
import 'package:lyrics_book/core/models/song_lyrics.dart';

import '../../fixtures/lrc_fixtures.dart';

LrcSourceFile _file(String name, String content) => LrcSourceFile(
  fileName: name,
  bytes: Uint8List.fromList(utf8.encode(content)),
  path: '/music/$name',
);

void main() {
  group('LrcImporter 批量导入', () {
    late LrcImporter importer;
    late SongImportReport report;

    setUp(() {
      importer = LrcImporter();
      report = importer.importAll(<LrcSourceFile>[
        _file('下等马.lrc', LrcFixtures.xiadengma),
        _file('Avid.lrc', LrcFixtures.avid),
        _file('纯音乐.lrc', LrcFixtures.instrumental),
        LrcSourceFile(
          fileName: 'gbk.lrc',
          bytes: LrcFixtures.gbkBytes,
          path: '/music/gbk.lrc',
        ),
        _file('空.lrc', '[ti:空]'),
      ]);
    });

    test('统计各状态数量', () {
      expect(report.entries.length, 5);
      expect(report.parsedCount, 3);
      expect(report.instrumental.length, 1);
      expect(report.failedCount, 0);
      expect(
        report.entries.map((entry) => entry.status),
        containsAll(<SongImportStatus>[
          SongImportStatus.parsed,
          SongImportStatus.skippedInstrumental,
          SongImportStatus.skippedEmpty,
        ]),
      );
    });

    test('纯音乐默认跳过但保留数据', () {
      final entry = report.entries.firstWhere(
        (item) => item.fileName == '纯音乐.lrc',
      );
      expect(entry.status, SongImportStatus.skippedInstrumental);
      expect(entry.isSkipped, isTrue);
      expect(entry.isIncluded, isFalse);
      expect(entry.song, isNotNull);
      expect(entry.song!.isInstrumental, isTrue);
    });

    test('可以取消纯音乐跳过', () {
      final patched = report.withInstrumentalIncluded('纯音乐.lrc');
      final entry = patched.entries.firstWhere(
        (item) => item.fileName == '纯音乐.lrc',
      );
      expect(entry.includeInstrumental, isTrue);
      expect(entry.isIncluded, isTrue);
      expect(patched.included.length, report.included.length + 1);
    });

    test('恢复跳过', () {
      final patched = report
          .withInstrumentalIncluded('纯音乐.lrc')
          .withInstrumentalIncluded('纯音乐.lrc', include: false);
      expect(patched.included.length, report.included.length);
    });

    test('编码被记录', () {
      final gbk = report.entries.firstWhere((item) => item.fileName == 'gbk.lrc');
      expect(gbk.encoding, LrcTextEncoding.gbk);
      expect(gbk.status, SongImportStatus.parsed);
      expect(gbk.song!.title, '如果');
    });

    test('语言统计只算纳入排版的曲目', () {
      final histogram = report.languageHistogram;
      expect(histogram[SongLanguage.chinese], 2); // 下等马 + gbk
      expect(histogram[SongLanguage.japanese], 1); // Avid
      expect(histogram[SongLanguage.unknown], isNull);
    });

    test('空歌词进入 skippedEmpty', () {
      final empty = report.entries.firstWhere((item) => item.fileName == '空.lrc');
      expect(empty.status, SongImportStatus.skippedEmpty);
      expect(empty.isIncluded, isFalse);
    });

    test('displayTitle 回退到文件名', () {
      expect(report.entries.first.displayTitle, '下等马');
    });
  });

  test('解析异常被捕获为 failed 状态', () {
    final importer = LrcImporter(parser: _ThrowingParser());
    final entry = importer.importOne(_file('boom.lrc', 'whatever'));
    expect(entry.status, SongImportStatus.failed);
    expect(entry.message, contains('解析器故意抛错'));
  });
}

/// 故意抛错的解析器替身，用来验证导入器不会让单首失败拖垮整批。
class _ThrowingParser implements LrcParser {
  @override
  LrcParseOptions options = const LrcParseOptions();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('解析器故意抛错');

  @override
  SongLyrics parse(
    String content, {
    required String fileName,
    String? sourcePath,
  }) => throw StateError('解析器故意抛错');

  @override
  SongLyrics parseBytes(
    Uint8List bytes, {
    required String fileName,
    String? sourcePath,
  }) => throw StateError('解析器故意抛错');
}
