// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/book/book_layout_options.dart';
import 'package:lyrics_book/core/book/html_book_template.dart';
import 'package:lyrics_book/core/lrc/lrc_parser.dart';
import 'package:lyrics_book/core/models/lyric_group.dart';
import 'package:lyrics_book/core/models/song_language.dart';
import 'package:lyrics_book/core/models/song_lyrics.dart';

import '../../fixtures/lrc_fixtures.dart';

SongLyrics _song(
  String title,
  List<LyricGroup> groups, {
  SongLanguage language = SongLanguage.chinese,
}) => SongLyrics(title: title, language: language, groups: groups);

void main() {
  final parser = LrcParser();
  final songs = <SongLyrics>[
    parser.parse(LrcFixtures.xiadengma, fileName: '下等马.lrc'),
    parser.parse(LrcFixtures.avid, fileName: 'Avid.lrc'),
  ];
  const template = HtmlBookTemplate();
  final html = template.build(songs: songs);

  group('文档结构', () {
    test('完整 HTML 文档，UTF-8 与 viewport', () {
      expect(html, startsWith('<!DOCTYPE html>'));
      expect(html, contains('<meta charset="utf-8">'));
      expect(html, contains('<meta name="generator" content="Lyrics Book v2">'));
      expect(html, contains('</html>'));
    });

    test('不引用任何远程 CDN', () {
      expect(html, isNot(contains('http://')));
      expect(html, isNot(contains('https://')));
      expect(html, contains('/assets/js/paged.polyfill.js'));
      expect(html, contains('/assets/fonts/LXGWNeoXiHei.ttf'));
    });

    test('自定义资源前缀会拼接到资源地址上', () {
      final withBase = template.build(
        songs: songs,
        assetBaseUrl: 'http://127.0.0.1:54321/',
      );
      expect(
        withBase,
        contains('http://127.0.0.1:54321/assets/js/paged.polyfill.js'),
      );
      expect(
        withBase,
        contains('http://127.0.0.1:54321/assets/fonts/LXGWNeoXiHei.ttf'),
      );
      // 尾斜杠被规范化，不会出现双斜杠
      expect(withBase, isNot(contains('127.0.0.1:54321//')));
    });

    test('Paged 配置在 polyfill 之前，且禁止自动启动', () {
      final configIndex = html.indexOf('window.PagedConfig = { auto: false };');
      final polyfillIndex = html.indexOf('paged.polyfill.js');
      expect(configIndex, greaterThan(0));
      expect(polyfillIndex, greaterThan(configIndex));
    });

    test('先等字体就绪再手动 preview，并发出完成信号', () {
      final fontsIndex = html.indexOf('document.fonts.ready');
      final previewIndex = html.indexOf('PagedPolyfill.preview()');
      expect(fontsIndex, greaterThan(0));
      expect(previewIndex, greaterThan(fontsIndex));
      expect(html, contains('PAGED_RENDER_DONE'));
      expect(html, contains('PAGED_RENDER_ERROR'));
      expect(html, contains('data-paged-done'));
      expect(html, contains('data-paged-pages'));
      expect(html, contains('/__book/done'));
      expect(html, contains('/__book/failed'));
      expect(html, contains('document.fonts.load'));
    });

    test('包含 @font-face 指向本地字体', () {
      expect(html, contains('@font-face'));
      expect(html, contains('font-family: "LXGWNeoXiHei"'));
      expect(
        html,
        contains('url("/assets/fonts/LXGWNeoXiHei.ttf") format("truetype")'),
      );
    });
  });

  group('版式 CSS', () {
    test('默认 A5 页面、双栏 3mm 栏距', () {
      expect(html, contains('size: 148mm 210mm;'));
      expect(html, contains('columns: 2;'));
      expect(html, contains('column-gap: 3mm;'));
      expect(html, contains('margin: 6mm 8mm 6mm 8mm;'));
    });

    test('歌曲标题在双栏容器之外，不使用 column-span', () {
      expect(html, isNot(contains('column-span')));
      for (final anchor in <String>['song-1', 'song-2']) {
        final sectionIndex = html.indexOf('<section class="song" id="$anchor">');
        final titleIndex = html.indexOf('<h1 class="song-title">', sectionIndex);
        final columnsIndex = html.indexOf(
          '<div class="lyrics-columns">',
          sectionIndex,
        );
        expect(sectionIndex, greaterThan(0));
        expect(titleIndex, greaterThan(sectionIndex));
        expect(columnsIndex, greaterThan(titleIndex));
      }
    });

    test('歌词组不会被跨栏/跨页截断', () {
      expect(html, contains('break-inside: avoid;'));
      expect(html, contains('.lyric-group'));
    });

    test('每首歌默认强制新页', () {
      expect(html, contains('.song { break-before: page; }'));
    });

    test('紧凑连排模式取消歌曲强制分页并加分隔线', () {
      const compact = HtmlBookTemplate(
        options: BookLayoutOptions(breakEachSong: false),
      );
      final compactHtml = compact.build(songs: songs);
      expect(compactHtml, contains('.song { break-before: auto; }'));
      expect(compactHtml, contains('.song + .song'));
      expect(compactHtml, contains('border-top'));
    });

    test('目录使用真实页码 target-counter 与导引点线', () {
      expect(html, contains('content: target-counter(attr(href), page);'));
      expect(html, contains('.toc-leader'));
      expect(html, contains('border-bottom: 0.6pt dotted'));
      expect(html, contains('.toc-columns'));
    });

    test('微距页码：6pt、距底 2.2mm、奇偶页外角', () {
      expect(html, contains('@bottom-right'));
      expect(html, contains('@bottom-left'));
      expect(html, contains('font-size: 6pt;'));
      expect(html, contains('padding-bottom: 1.95mm;'));
      expect(
        html,
        contains('@page :left { @bottom-right { content: none; } }'),
      );
      expect(
        html,
        contains('@page :right { @bottom-left { content: none; } }'),
      );
      expect(html, contains('@page front-matter'));
    });

    test('关闭微距页码后不再输出 counter(page)', () {
      const noNumbers = HtmlBookTemplate(
        options: BookLayoutOptions(microPageNumbers: false),
      );
      final out = noNumbers.build(songs: songs);
      expect(out, isNot(contains('counter(page)')));
      expect(out, contains('@bottom-right { content: none; }'));
    });

    test('镜像装订边距：左右页内侧各加 gutter', () {
      const mirrored = HtmlBookTemplate(
        options: BookLayoutOptions(mirrorGutter: true, gutterMm: 2),
      );
      final out = mirrored.build(songs: songs);
      expect(out, contains('@page :left {'));
      expect(out, contains('margin-right: 10mm;'));
      expect(out, contains('margin-left: 10mm;'));
    });

    test('单栏与 A4 页面可切换', () {
      const oneColumnA4 = HtmlBookTemplate(
        options: BookLayoutOptions(
          columns: 1,
          pageWidthMm: 210,
          pageHeightMm: 297,
        ),
      );
      final out = oneColumnA4.build(songs: songs);
      expect(out, contains('size: 210mm 297mm;'));
      expect(out, contains('columns: 1;'));
    });

    test('字号层级符合 SPEC：原词 8pt、罗马音 6.5pt、拼音 7pt、译文 7.5pt', () {
      expect(html, contains('.line.primary { font-size: 8pt;'));
      expect(html, contains('font-size: 6.5pt;'));
      expect(html, contains('font-size: 7pt;'));
      expect(html, contains('font-size: 7.5pt;'));
      expect(html, contains('#646464'));
      expect(html, contains('#323296'));
    });
  });

  group('目录与锚点', () {
    test('每首歌一个目录条目，href 与 section id 对应', () {
      for (var i = 0; i < songs.length; i++) {
        final id = HtmlBookTemplate.songAnchorId(i);
        expect(html, contains('<a class="toc-entry" href="#$id">'));
        expect(html, contains('<section class="song" id="$id">'));
        expect(html, contains('href="#$id"'));
      }
      expect(
        '</a>'.allMatches(html).length,
        songs.length,
      );
    });

    test('目录标题编号连续并转义', () {
      expect(html, contains('<span class="toc-label">1. 下等马</span>'));
      expect(html, contains('<span class="toc-label">2. Avid</span>'));
    });

    test('空歌曲列表也能生成结构完整的文档', () {
      final empty = template.build(songs: const <SongLyrics>[]);
      expect(empty, contains('<!DOCTYPE html>'));
      expect(empty, contains('<div class="toc-columns">'));
      expect(empty, contains('PAGED_RENDER_DONE'));
    });
  });

  group('歌词组渲染', () {
    test('日文：罗马音默认与日文同行（inline span）', () {
      final song = _song(
        '日文',
        const <LyricGroup>[
          LyricGroup(
            timestamp: Duration(seconds: 1),
            primary: '君の声が聞こえる',
            pronunciationLines: <String>['kimi no koe ga kikoeru'],
            translationLines: <String>['我能听见你的声音'],
          ),
        ],
        language: SongLanguage.japanese,
      );
      final out = template.build(songs: <SongLyrics>[song]);
      expect(
        out,
        contains(
          '<p class="line primary">君の声が聞こえる'
          '<span class="pron inline">kimi no koe ga kikoeru</span></p>',
        ),
      );
      expect(out, contains('<p class="line translation">我能听见你的声音</p>'));
      expect(out, isNot(contains('class="line pronunciation')));
    });

    test('日文：可切换为独立行的罗马音', () {
      const independent = HtmlBookTemplate(
        options: BookLayoutOptions(pronunciationInline: false),
      );
      final song = _song(
        '日文',
        const <LyricGroup>[
          LyricGroup(
            timestamp: Duration(seconds: 1),
            primary: '君の声が聞こえる',
            pronunciationLines: <String>['kimi no koe ga kikoeru'],
          ),
        ],
        language: SongLanguage.japanese,
      );
      final out = independent.build(songs: <SongLyrics>[song]);
      expect(out, contains('<p class="line pronunciation">kimi no koe ga kikoeru</p>'));
    });

    test('中文：拼音独立行且带 pinyin 类', () {
      final song = _song(
        '中文',
        const <LyricGroup>[
          LyricGroup(
            timestamp: Duration(seconds: 1),
            primary: '如果我下手太重',
            pronunciationLines: <String>['ru guo wo xia shou tai zhong'],
          ),
        ],
        language: SongLanguage.chinese,
      );
      final out = template.build(songs: <SongLyrics>[song]);
      expect(
        out,
        contains('<p class="line pronunciation pinyin">ru guo wo xia shou tai zhong</p>'),
      );
    });

    test('英文：纯英文句无注音、中文译文独立行', () {
      final song = _song(
        'English',
        const <LyricGroup>[
          LyricGroup(
            timestamp: Duration(seconds: 1),
            primary: "I don't know what to do",
            translationLines: <String>['我不知道该怎么办'],
          ),
        ],
        language: SongLanguage.english,
      );
      final out = template.build(songs: <SongLyrics>[song]);
      expect(out, contains("<p class=\"line primary\">I don&#39;t know what to do</p>"));
      expect(out, contains('<p class="line translation">我不知道该怎么办</p>'));
      expect(out, isNot(contains('<p class="line pronunciation')));
    });

    test('多行原词逐行输出，空组被跳过', () {
      final song = _song(
        '多行',
        const <LyricGroup>[
          LyricGroup(
            timestamp: Duration(seconds: 1),
            primary: '第一行',
            primaryExtraLines: <String>['第二行'],
          ),
          LyricGroup(timestamp: Duration(seconds: 2), primary: '   '),
        ],
      );
      final out = template.build(songs: <SongLyrics>[song]);
      expect(out, contains('<p class="line primary">第一行</p>'));
      expect(out, contains('<p class="line primary">第二行</p>'));
      expect('class="lyric-group"'.allMatches(out).length, 1);
    });

    test('HTML 特殊字符被转义，换行转 <br>', () {
      final song = _song(
        '转义',
        const <LyricGroup>[
          LyricGroup(
            timestamp: Duration(seconds: 1),
            primary: '<script>alert("x")</script> & \'quote\'',
          ),
          LyricGroup(
            timestamp: Duration(seconds: 2),
            primary: '第一行\n第二行',
          ),
        ],
      );
      final out = template.build(songs: <SongLyrics>[song]);
      expect(out, isNot(contains('<script>alert')));
      expect(
        out,
        contains('&lt;script&gt;alert(&quot;x&quot;)&lt;/script&gt; &amp; &#39;quote&#39;'),
      );
      expect(out, contains('第一行<br>第二行'));
    });

    test('完整夹具渲染：下等马与 Avid 的正文都在', () {
      expect(html, contains('如果我下手太重すみません'));
      expect(html, contains('涙の味がする'));
      expect(html, contains('I don&#39;t know what to do'));
      expect(html, contains('我不知道该怎么办'));
      expect(html, contains('kimi no koe ga kikoeru'));
      // 旧版被错误渲染进正文的制作人员行不应出现
      expect(html, isNot(contains('调教')));
    });
  });

  group('原始 IPAexGothic 字体切换', () {
    test('withOriginalIpaFont 在霞鹜新晰黑与 IPAexGothic 之间双向切换', () {
      const base = BookLayoutOptions();
      expect(base.fontFamily, 'LXGWNeoXiHei');
      expect(base.fontAssetPath, 'assets/fonts/LXGWNeoXiHei.ttf');

      final ipa = base.withOriginalIpaFont(true);
      expect(ipa.fontFamily, 'IPAexGothic');
      expect(ipa.fontAssetPath, 'assets/fonts/ipaexg.ttf');

      final restored = ipa.withOriginalIpaFont(false);
      expect(restored.fontFamily, 'LXGWNeoXiHei');
      expect(restored.fontAssetPath, 'assets/fonts/LXGWNeoXiHei.ttf');
    });

    test('启用原始字体后 HTML @font-face、正文、页码与字体预加载均指向 ipaexg.ttf', () {
      final ipaTemplate = HtmlBookTemplate(
        options: const BookLayoutOptions().withOriginalIpaFont(true),
      );
      final ipaHtml = ipaTemplate.build(
        songs: songs,
        assetBaseUrl: 'http://127.0.0.1:43210',
      );
      expect(ipaHtml, contains('font-family: "IPAexGothic"'));
      expect(
        ipaHtml,
        contains(
          'url("http://127.0.0.1:43210/assets/fonts/ipaexg.ttf") format("truetype")',
        ),
      );
      expect(ipaHtml, contains('font-family: "IPAexGothic", sans-serif;'));
      expect(ipaHtml, contains('document.fonts.load(\'8.0 "IPAexGothic"\''));
      expect(ipaHtml, isNot(contains('LXGWNeoXiHei')));
    });
  });
}
