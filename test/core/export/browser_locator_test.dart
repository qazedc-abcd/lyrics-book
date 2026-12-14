// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/export/browser_locator.dart';


void main() {
  group('BrowserLocator.locate', () {
    test('Windows：命中 Edge 默认路径', () {
      const edgeX86 =
          r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';
      final found = BrowserLocator.locate(
        platformName: 'windows',
        environment: const <String, String>{
          'PROGRAMFILES': r'C:\Program Files',
          'PROGRAMFILES(X86)': r'C:\Program Files (x86)',
        },
        exists: (path) => path == edgeX86,
      );
      expect(found, edgeX86);
    });

    test('Windows：同时存在时优先 Edge，其次 Chrome', () {
      const edge = r'C:\Program Files\Microsoft\Edge\Application\msedge.exe';
      const chrome = r'C:\Program Files\Google\Chrome\Application\chrome.exe';
      final found = BrowserLocator.locate(
        platformName: 'windows',
        environment: const <String, String>{'PROGRAMFILES': r'C:\Program Files'},
        exists: (path) => path == edge || path == chrome,
      );
      expect(found, edge);
    });

    test('自定义路径优先于自动探测', () {
      const custom = r'D:\Tools\Chromium\chrome.exe';
      final found = BrowserLocator.locate(
        customPath: custom,
        platformName: 'windows',
        environment: const <String, String>{
          'PROGRAMFILES(X86)': r'C:\Program Files (x86)',
        },
        exists: (path) => path == custom ||
            path ==
                r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
      );
      expect(found, custom);
    });

    test('自定义路径不存在时回退自动探测', () {
      const edgeX86 =
          r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe';
      final found = BrowserLocator.locate(
        customPath: r'D:\NotHere\chrome.exe',
        platformName: 'windows',
        environment: const <String, String>{
          'PROGRAMFILES(X86)': r'C:\Program Files (x86)',
        },
        exists: (path) => path == edgeX86,
      );
      expect(found, edgeX86);
    });

    test('环境变量 CHROME_EXECUTABLE 优先于默认路径', () {
      const fromEnv = r'D:\env\chrome.exe';
      final found = BrowserLocator.locate(
        platformName: 'windows',
        environment: const <String, String>{
          'CHROME_EXECUTABLE': fromEnv,
          'PROGRAMFILES(X86)': r'C:\Program Files (x86)',
        },
        exists: (path) => path == fromEnv ||
            path ==
                r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
      );
      expect(found, fromEnv);
    });

    test('Linux：命中 chromium-browser', () {
      final found = BrowserLocator.locate(
        platformName: 'linux',
        environment: const <String, String>{},
        exists: (path) => path == '/usr/bin/chromium-browser',
      );
      expect(found, '/usr/bin/chromium-browser');
    });

    test('macOS：命中 Chrome', () {
      final found = BrowserLocator.locate(
        platformName: 'macos',
        environment: const <String, String>{},
        exists: (path) =>
            path == '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
      );
      expect(found, '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome');
    });

    test('一个都找不到返回 null', () {
      final found = BrowserLocator.locate(
        platformName: 'windows',
        environment: const <String, String>{},
        exists: (_) => false,
      );
      expect(found, isNull);
    });

    test('平台候选列表包含 Edge / Chrome / Chromium / Brave', () {
      final win = BrowserLocator.candidatesFor('windows', <String, String>{});
      expect(win.any((p) => p.contains('msedge.exe')), isTrue);
      expect(win.any((p) => p.contains('chrome.exe')), isTrue);
      expect(win.any((p) => p.contains('brave.exe')), isTrue);

      final linux = BrowserLocator.candidatesFor('linux', <String, String>{});
      expect(linux.any((p) => p.contains('google-chrome')), isTrue);
      expect(linux.any((p) => p.contains('chromium')), isTrue);

      final mac = BrowserLocator.candidatesFor('macos', <String, String>{});
      expect(mac.any((p) => p.contains('Google Chrome')), isTrue);
    });
  });
}
