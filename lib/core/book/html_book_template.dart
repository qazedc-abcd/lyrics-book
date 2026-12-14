// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import '../models/lyric_group.dart';
import '../models/song_language.dart';
import '../models/song_lyrics.dart';
import 'book_layout_options.dart';

/// 页面渲染完成 / 失败信号的名字（DOM 属性、console 日志与本地回调路径）。
///
/// 桌面端通过本地 HttpServer 的 `/__book/done` 收到回调；
/// Phase 4 的 Android / iOS WebView 复用同一组 DOM 属性与 console 日志。
class BookRenderSignal {
  const BookRenderSignal._();

  static const String doneAttribute = 'data-paged-done';
  static const String pagesAttribute = 'data-paged-pages';
  static const String errorAttribute = 'data-paged-error';
  static const String doneLog = 'PAGED_RENDER_DONE';
  static const String errorLog = 'PAGED_RENDER_ERROR';
  static const String donePath = '/__book/done';
  static const String failedPath = '/__book/failed';
}

/// 歌词本 HTML 模板生成器。
///
/// 输出自包含的离线 HTML：
/// * `window.PagedConfig = { auto: false }`，先等 `document.fonts.ready` 再手动 `preview()`；
/// * 双栏内容在 `.lyrics-columns` 内，歌曲标题放在栏外实现通栏居中；
/// * 目录页码用 `target-counter(attr(href), page)` 由 Paged.js 计算真实页码；
/// * 页面外角微距页码由 `@page` margin box 绘制，目录页用命名页隐藏；
/// * 渲染完成后写入 `data-paged-done` / `data-paged-pages` 并打印 `PAGED_RENDER_DONE`。
class HtmlBookTemplate {
  const HtmlBookTemplate({this.options = const BookLayoutOptions()});

  final BookLayoutOptions options;

  /// 歌曲锚点 id（目录 href 与歌曲 section 共用）。
  static String songAnchorId(int index) => 'song-${index + 1}';

  /// Paged.js 手动启动的运行时脚本模板。
  ///
  /// 占位符：`__BASE__`（资源前缀，可为空）、`__FONT_SPEC__`（如 `8 "LXGWNeoXiHei"`）。
  static const String runtimeScriptTemplate = '''
(async function () {
  var root = document.documentElement;
  function mark(name, value) {
    try { root.setAttribute(name, value); } catch (e) {}
  }
  function signal(path) {
    try {
      if (typeof fetch === 'function') {
        fetch(path, { cache: 'no-store' }).catch(function () {});
      }
    } catch (e) {}
  }
  try {
    if (document.fonts && typeof document.fonts.load === 'function') {
      try { await document.fonts.load('__FONT_SPEC__', '\\u6b4c\\u8bcdAa123'); } catch (e) {}
    }
    if (document.fonts && document.fonts.ready) {
      await document.fonts.ready;
    }
    if (!window.PagedPolyfill || typeof window.PagedPolyfill.preview !== 'function') {
      throw new Error('PagedPolyfill.preview() is not available');
    }
    await window.PagedPolyfill.preview();
    var pages = document.querySelectorAll('.pagedjs_page').length;
    mark('data-paged-done', '1');
    mark('data-paged-pages', String(pages));
    console.log('PAGED_RENDER_DONE', pages);
    signal('__BASE__/__book/done?pages=' + pages);
  } catch (err) {
    var message = String((err && err.message) || err);
    mark('data-paged-error', message);
    console.error('PAGED_RENDER_ERROR', err);
    signal('__BASE__/__book/failed?message=' + encodeURIComponent(message));
  }
})();
''';

  /// 生成完整 HTML 文档。
  ///
  /// [assetBaseUrl] 为空时资源按 `/assets/...` 相对当前站点根路径引用。
  String build({
    required List<SongLyrics> songs,
    String assetBaseUrl = '',
  }) {
    final base = BookLayoutOptions.normalizeBaseUrl(assetBaseUrl);
    final title = _escape(options.documentTitle);
    final toc = StringBuffer();
    final body = StringBuffer();

    for (var i = 0; i < songs.length; i++) {
      final song = songs[i];
      final id = songAnchorId(i);
      final label = '${i + 1}. ${song.title}';
      toc
        ..write('<a class="toc-entry" href="#$id">')
        ..write('<span class="toc-label">${_escape(label)}</span>')
        ..write('<span class="toc-leader"></span>')
        ..write('</a>\n');

      body
        ..writeln('<section class="song" id="$id">')
        ..writeln('<h1 class="song-title">${_escape(label)}</h1>')
        ..writeln('<div class="lyrics-columns">');
      for (final group in song.groups) {
        if (group.isEmpty) continue;
        body.writeln(_groupHtml(group, song.language));
      }
      body
        ..writeln('</div>')
        ..writeln('</section>');
    }

    final runtime = runtimeScriptTemplate
        .replaceAll('__BASE__', base)
        .replaceAll('__FONT_SPEC__', _jsStringEscape(options.fontLoadSpec));

    final html = StringBuffer()
      ..writeln('<!DOCTYPE html>')
      ..writeln('<html lang="zh-CN">')
      ..writeln('<head>')
      ..writeln('<meta charset="utf-8">')
      ..writeln('<meta name="viewport" content="width=device-width, initial-scale=1">')
      ..writeln('<meta name="generator" content="Lyrics Book v2">')
      ..writeln('<title>$title</title>')
      ..writeln('<style>')
      ..writeln(options.buildCss(assetBaseUrl: base))
      ..writeln('</style>')
      ..writeln('<script>window.PagedConfig = { auto: false };</script>')
      ..writeln('<script src="$base/assets/js/paged.polyfill.js"></script>')
      ..writeln('</head>')
      ..writeln('<body>')
      ..writeln('<section class="toc-page">')
      ..writeln('<div class="toc-title">目录</div>')
      ..writeln('<div class="toc-columns">')
      ..write(toc)
      ..writeln('</div>')
      ..writeln('</section>')
      ..write(body)
      ..writeln('</body>')
      ..writeln('<script>')
      ..writeln(runtime)
      ..writeln('</script>')
      ..writeln('</html>');

    return html.toString();
  }

  /// 单个歌词组的 HTML（原词 → 注音/拼音 → 译文）。
  String _groupHtml(LyricGroup group, SongLanguage language) {
    final buffer = StringBuffer('<div class="lyric-group">');

    final primaries = <String>[group.primary, ...group.primaryExtraLines];
    final pronunciations = List<String>.of(group.pronunciationLines);

    // 日文模式默认可选与日文同行显示罗马音（SPEC 第 4 节）。
    String? inlinePronunciation;
    if (language == SongLanguage.japanese &&
        options.pronunciationInline &&
        pronunciations.isNotEmpty) {
      inlinePronunciation = pronunciations.removeAt(0);
    }

    for (var i = 0; i < primaries.length; i++) {
      final text = _escapeMultiline(primaries[i]);
      if (i == 0 && inlinePronunciation != null) {
        buffer.write(
          '<p class="line primary">$text'
          '<span class="pron inline">${_escapeMultiline(inlinePronunciation)}</span>'
          '</p>',
        );
      } else {
        buffer.write('<p class="line primary">$text</p>');
      }
    }

    for (final pronunciation in pronunciations) {
      final classes = language == SongLanguage.chinese
          ? 'line pronunciation pinyin'
          : 'line pronunciation';
      buffer.write('<p class="$classes">${_escapeMultiline(pronunciation)}</p>');
    }

    for (final translation in group.translationLines) {
      buffer.write(
        '<p class="line translation">${_escapeMultiline(translation)}</p>',
      );
    }

    buffer.write('</div>');
    return buffer.toString();
  }

  /// HTML 文本转义；换行转为 `<br>`。
  static String _escapeMultiline(String text) =>
      _escape(text).replaceAll('\r\n', '\n').replaceAll('\n', '<br>');

  static String _escape(String text) => text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  /// 把文本安全地放进 JS 单引号字符串字面量。
  static String _jsStringEscape(String text) => text
      .replaceAll('\\', '\\\\')
      .replaceAll("'", "\\'")
      .replaceAll('\n', '\\n')
      .replaceAll('\r', '\\r');
}
