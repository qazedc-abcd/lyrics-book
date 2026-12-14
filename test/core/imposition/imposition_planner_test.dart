// Copyright (C) 2025 qazedc-abcd
// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lyrics_book/core/imposition/imposition_options.dart';
import 'package:lyrics_book/core/imposition/imposition_plan.dart';
import 'package:lyrics_book/core/imposition/imposition_planner.dart';

const List<int> _pageCounts = <int>[1, 3, 4, 5, 8, 12, 16, 20, 50];

ImpositionOptions _options(
  BindingMode mode, {
  FlipMode flip = FlipMode.shortEdge,
  CreepOptions creep = const CreepOptions(),
  int signaturePageCount = 16,
}) => ImpositionOptions(
  mode: mode,
  flipMode: flip,
  creep: creep,
  signaturePageCount: signaturePageCount,
);

/// 取出某一面的页码（左, 右）。
(int?, int?) _face(ImpositionPlan plan, int sheetIndex) {
  final sheet = plan.sheets[sheetIndex];
  return (sheet.slots[0].pageNumber, sheet.slots[1].pageNumber);
}

List<String> _faces(ImpositionPlan plan) => <String>[
  for (final sheet in plan.sheets)
    '${sheet.side.id}:${sheet.slots.map((s) => s.pageNumber ?? "-").join(",")}',
];

void main() {
  group('全矩阵：覆盖性 / 无重复 / 结构一致性', () {
    for (final mode in <BindingMode>[
      BindingMode.saddleStitch,
      BindingMode.cutAndStack,
      BindingMode.frenchFoldSingleSided,
      BindingMode.signatureBooklet,
    ]) {
      for (final flip in FlipMode.values) {
        for (final n in _pageCounts) {
          test('${mode.id} / ${flip.id} / N=$n', () {
            final plan = ImpositionPlanner.plan(
              n,
              options: _options(mode, flip: flip),
            );

            expect(plan.logicalPageCount, n);
            expect(plan.mode, mode);
            expect(plan.flipMode, flip);

            // 1. 每个逻辑页恰好出现一次，没有丢页也没有重页。
            final printed = List<int>.of(plan.printedPageNumbers)..sort();
            expect(printed, List<int>.generate(n, (index) => index + 1));

            // 2. 补白只在末尾，数量正确。
            expect(plan.paddedPageCount, greaterThanOrEqualTo(n));
            expect(plan.blankPageCount, plan.paddedPageCount - n);

            // 3. 张数与面数一致。
            final expectedSheets = switch (mode) {
              BindingMode.saddleStitch ||
              BindingMode.cutAndStack => plan.paddedPageCount ~/ 4,
              BindingMode.frenchFoldSingleSided => plan.paddedPageCount ~/ 2,
              BindingMode.signatureBooklet => plan.paddedPageCount ~/ 4,
              BindingMode.directPages => n,
            };
            expect(plan.sheetCount, expectedSheets);

            final expectedFaces =
                mode == BindingMode.frenchFoldSingleSided
                ? expectedSheets
                : expectedSheets * 2;
            expect(plan.sheets.length, expectedFaces);
            expect(plan.sideCount, expectedFaces);

            // 4. 每个落位都是两栏 A5 槽位，坐标不越界。
            for (final sheet in plan.sheets) {
              expect(sheet.slots.length, 2);
              expect(sheet.slots[0].column, 0);
              expect(sheet.slots[1].column, 1);
              for (final slot in sheet.slots) {
                expect(slot.widthMm, 148.5);
                expect(slot.heightMm, 210.0);
                expect(slot.xMm, columnX(slot.column));
                expect(slot.yMm, 0.0);
                expect(slot.rotation, 0);
              }
            }

            // 5. 长边翻转只作用于背面。
            for (final sheet in plan.sheets) {
              final expectRotate =
                  flip == FlipMode.longEdge &&
                  mode != BindingMode.frenchFoldSingleSided &&
                  sheet.side == SheetSide.back;
              expect(sheet.rotate180, expectRotate, reason: sheet.toString());
            }

            // 6. 单面折页没有背面。
            if (mode == BindingMode.frenchFoldSingleSided) {
              expect(
                plan.sheets.every((sheet) => sheet.side == SheetSide.front),
                isTrue,
              );
            }
          });
        }
      }
    }
  });

  test('横向居中：纸张宽 297 时左槽 x=0、右槽 x=148.5', () {
    final plan = ImpositionPlanner.plan(8);
    expect(plan.sheets.first.slots[0].xMm, 0.0);
    expect(plan.sheets.first.slots[1].xMm, 148.5);
    expect(plan.sheetWidthMm, 297.0);
    expect(plan.sheetHeightMm, 210.0);
  });

  group('骑马钉公式（N=16、N=5）', () {
    test('N=16 完全按 [P-2i, 2i+1] / [2i+2, P-2i-1]', () {
      final plan = ImpositionPlanner.plan(16);
      expect(plan.paddedPageCount, 16);
      expect(plan.sheetCount, 4);
      expect(_faces(plan), <String>[
        'FRONT:16,1',
        'BACK:2,15',
        'FRONT:14,3',
        'BACK:4,13',
        'FRONT:12,5',
        'BACK:6,11',
        'FRONT:10,7',
        'BACK:8,9',
      ]);
    });

    test('N=5 补白到 8 页（第 6/7/8 页为空白）', () {
      final plan = ImpositionPlanner.plan(5);
      expect(plan.paddedPageCount, 8);
      expect(plan.blankPageCount, 3);
      expect(plan.sheetCount, 2);
      expect(_faces(plan), <String>[
        'FRONT:-,1',
        'BACK:2,-',
        'FRONT:-,3',
        'BACK:4,5',
      ]);
      expect(plan.printedPageNumbers, isNot(contains(8)));
    });

    test('每张纸的四个页码两两配对，和为 P+1（满页不变量）', () {
      final plan = ImpositionPlanner.plan(16);
      for (var i = 0; i < plan.sheetCount; i++) {
        final pair = plan.sheetsForPhysicalSheet(i);
        final pages = <int>{
          pair[0].slots[0].pageNumber!,
          pair[0].slots[1].pageNumber!,
          pair[1].slots[0].pageNumber!,
          pair[1].slots[1].pageNumber!,
        };
        expect(pages.length, 4);
        final sorted = pages.toList()..sort();
        final p = plan.paddedPageCount;
        expect(sorted[0] + sorted[3], p + 1);
        expect(sorted[1] + sorted[2], p + 1);
      }
    });
  });

  group('中裁叠放公式', () {
    test('N=8：正面 [2i+1, H+2i+1]，背面 [H+2i+2, 2i+2]', () {
      final plan = ImpositionPlanner.plan(
        8,
        options: _options(BindingMode.cutAndStack),
      );
      expect(plan.paddedPageCount, 8);
      expect(_faces(plan), <String>[
        'FRONT:1,5',
        'BACK:6,2',
        'FRONT:3,7',
        'BACK:8,4',
      ]);
    });

    test('N=3：补白到 4 页，缺失页留空', () {
      final plan = ImpositionPlanner.plan(
        3,
        options: _options(BindingMode.cutAndStack),
      );
      expect(plan.paddedPageCount, 4);
      expect(_faces(plan), <String>['FRONT:1,3', 'BACK:-,2']);
    });

    test('左叠 / 右叠各自连续（每张纸两块相差 H）', () {
      final plan = ImpositionPlanner.plan(
        16,
        options: _options(BindingMode.cutAndStack),
      );
      final half = plan.paddedPageCount ~/ 2;
      for (var i = 0; i < plan.sheetCount; i++) {
        final pair = plan.sheetsForPhysicalSheet(i);
        final front = pair[0];
        final back = pair[1];
        expect(front.slots[0].pageNumber, 2 * i + 1);
        expect(front.slots[1].pageNumber, half + 2 * i + 1);
        expect(back.slots[0].pageNumber, half + 2 * i + 2);
        expect(back.slots[1].pageNumber, 2 * i + 2);
      }
    });
  });

  group('单面折页公式', () {
    test('折口在左：左 = 2i+2，右 = 2i+1', () {
      final plan = ImpositionPlanner.plan(
        6,
        options: _options(BindingMode.frenchFoldSingleSided),
      );
      expect(plan.paddedPageCount, 6);
      expect(plan.sheetCount, 3);
      expect(_faces(plan), <String>['FRONT:2,1', 'FRONT:4,3', 'FRONT:6,5']);
    });

    test('折口在右（中式线装）：左右镜像', () {
      final plan = ImpositionPlanner.plan(
        6,
        options: const ImpositionOptions(
          mode: BindingMode.frenchFoldSingleSided,
          foldOnRight: true,
        ),
      );
      expect(_faces(plan), <String>['FRONT:1,2', 'FRONT:3,4', 'FRONT:5,6']);
    });

    test('N=5 补白到 6 页', () {
      final plan = ImpositionPlanner.plan(
        5,
        options: _options(BindingMode.frenchFoldSingleSided),
      );
      expect(plan.paddedPageCount, 6);
      expect(plan.blankPageCount, 1);
      expect(_faces(plan).last, 'FRONT:-,5');
    });
  });

  group('分帖锁线', () {
    test('N=20 / Q=16 拆成 16 + 4 两帖', () {
      final plan = ImpositionPlanner.plan(
        20,
        options: _options(
          BindingMode.signatureBooklet,
          signaturePageCount: 16,
        ),
      );
      expect(plan.signaturePaddedCounts, <int>[16, 4]);
      expect(plan.paddedPageCount, 20);
      expect(plan.sheetCount, 5);
      expect(plan.signatureCount, 2);

      // 第 0 帖 4 张，第 1 帖 1 张。
      expect(plan.sheets.where((s) => s.signatureIndex == 0).length, 8);
      expect(plan.sheets.where((s) => s.signatureIndex == 1).length, 2);

      // 第二帖只有 4 页：正面 [20 | 17]，背面 [18 | 19]。
      final secondSignature = plan.sheets
          .where((sheet) => sheet.signatureIndex == 1)
          .toList();
      expect(secondSignature[0].pageNumbers, <int?>[20, 17]);
      expect(secondSignature[1].pageNumbers, <int?>[18, 19]);
    });

    test('最后一帖不足 Q 时只补齐到 4 的倍数', () {
      final plan = ImpositionPlanner.plan(
        50,
        options: _options(
          BindingMode.signatureBooklet,
          signaturePageCount: 16,
        ),
      );
      expect(plan.signaturePaddedCounts, <int>[16, 16, 16, 4]);
      expect(plan.paddedPageCount, 52);
      expect(plan.blankPageCount, 2);
      expect(plan.sheetCount, 13);
      expect(plan.sheets.length, 26);
    });

    test('N 小于一帖时等价于骑马钉', () {
      final booklet = ImpositionPlanner.plan(
        12,
        options: _options(BindingMode.signatureBooklet),
      );
      final saddle = ImpositionPlanner.plan(12);
      expect(booklet.signaturePaddedCounts, <int>[12]);
      expect(_faces(booklet), _faces(saddle));
    });

    test('每帖内部页码区间连续', () {
      final plan = ImpositionPlanner.plan(
        50,
        options: _options(
          BindingMode.signatureBooklet,
          signaturePageCount: 8,
        ),
      );
      expect(plan.signaturePaddedCounts, <int>[8, 8, 8, 8, 8, 8, 4]);
      var expectedStart = 1;
      for (var sig = 0; sig < plan.signaturePaddedCounts.length; sig++) {
        final pad = plan.signaturePaddedCounts[sig];
        final pages = plan.sheets
            .where((sheet) => sheet.signatureIndex == sig)
            .expand((sheet) => sheet.pageNumbers)
            .whereType<int>()
            .toList()
          ..sort();
        final naiveLast = expectedStart + pad - 1;
        final expectedLast = naiveLast <= plan.logicalPageCount
            ? naiveLast
            : plan.logicalPageCount;
        expect(pages.first, expectedStart);
        expect(pages.last, expectedLast);
        expectedStart += pad;
      }
    });

    test('非法每帖页数抛 ArgumentError', () {
      for (final bad in <int>[0, 4, 10, 18, 64]) {
        expect(
          () => ImpositionPlanner.plan(
            20,
            options: _options(
              BindingMode.signatureBooklet,
              signaturePageCount: bad,
            ),
          ),
          throwsArgumentError,
          reason: 'Q=$bad',
        );
      }
    });
  });

  group('爬移补偿（Creep）', () {
    test('默认关闭时偏移全为 0', () {
      final plan = ImpositionPlanner.plan(16);
      for (final sheet in plan.sheets) {
        for (final slot in sheet.slots) {
          expect(slot.offsetXMm, 0.0);
          expect(slot.offsetYMm, 0.0);
        }
      }
    });

    test('骑马钉：内层逐张内缩，左右方向相反', () {
      final plan = ImpositionPlanner.plan(
        16,
        options: _options(
          BindingMode.saddleStitch,
          creep: const CreepOptions(enabled: true),
        ),
      );
      final thickness = const CreepOptions().sheetThicknessMm;
      expect(thickness, closeTo(0.1016, 1e-9));

      // 第 0 张（最外）无偏移，第 3 张（最内）偏移 3 个纸厚。
      expect(_face(plan, 0).$1, 16);
      expect(plan.sheets[0].slots[0].offsetXMm, 0.0);
      expect(plan.sheets[6].slots[0].offsetXMm, closeTo(3 * thickness, 1e-9));
      expect(plan.sheets[6].slots[1].offsetXMm, closeTo(-3 * thickness, 1e-9));

      // 同一张纸正反面偏移一致（不因翻面而变号）。
      expect(plan.sheets[6].slots[0].offsetXMm, plan.sheets[7].slots[0].offsetXMm);
    });

    test('克重越大偏移越大，可手动覆盖纸厚', () {
      final heavy = ImpositionPlanner.plan(
        16,
        options: _options(
          BindingMode.saddleStitch,
          creep: const CreepOptions(enabled: true, paperWeightGsm: 120),
        ),
      );
      final manual = ImpositionPlanner.plan(
        16,
        options: _options(
          BindingMode.saddleStitch,
          creep: const CreepOptions(enabled: true, manualSheetThicknessMm: 0.5),
        ),
      );
      expect(
        heavy.sheets[6].slots[0].offsetXMm,
        greaterThan(const CreepOptions().sheetThicknessMm * 3),
      );
      expect(manual.sheets[6].slots[0].offsetXMm, closeTo(1.5, 1e-9));
    });

    test('分帖锁线按帖内张数计算爬移', () {
      final plan = ImpositionPlanner.plan(
        20,
        options: _options(
          BindingMode.signatureBooklet,
          creep: const CreepOptions(enabled: true),
        ),
      );
      // 第二帖只有 1 张，不产生爬移。
      final second = plan.sheets
          .where((sheet) => sheet.signatureIndex == 1)
          .toList();
      expect(second[0].slots[0].offsetXMm, 0.0);
      // 第一帖 4 张，最内张偏移 3 个纸厚。
      expect(
        plan.sheets[6].slots[0].offsetXMm,
        closeTo(3 * const CreepOptions().sheetThicknessMm, 1e-9),
      );
    });

    test('中裁叠放与单面折页不爬移（不需要折帖补偿）', () {
      for (final mode in <BindingMode>[
        BindingMode.cutAndStack,
        BindingMode.frenchFoldSingleSided,
      ]) {
        final plan = ImpositionPlanner.plan(
          16,
          options: _options(mode, creep: const CreepOptions(enabled: true)),
        );
        for (final sheet in plan.sheets) {
          for (final slot in sheet.slots) {
            expect(slot.offsetXMm, 0.0, reason: mode.id);
          }
        }
      }
    });
  });

  group('空白补页位置', () {
    test('默认补在文档末尾', () {
      final plan = ImpositionPlanner.plan(10);
      expect(plan.paddedPageCount, 12);
      expect(_faces(plan).first, 'FRONT:-,1');
      expect(plan.blankPageCount, 2);
    });

    test('封底之前补白：封底页固定在最外张', () {
      final plan = ImpositionPlanner.plan(
        10,
        options: const ImpositionOptions(
          backCoverPageCount: 2,
          blankPagePlacement: BlankPagePlacement.beforeBackCover,
        ),
      );
      expect(plan.paddedPageCount, 12);
      // 第 0 张正面左上 = 封底最后一页 10，右上 = 第 1 页。
      expect(_faces(plan), <String>[
        'FRONT:10,1',
        'BACK:2,9',
        'FRONT:-,3',
        'BACK:4,-',
        'FRONT:8,5',
        'BACK:6,7',
      ]);
      final printed = List<int>.of(plan.printedPageNumbers)..sort();
      expect(printed, List<int>.generate(10, (index) => index + 1));
    });

    test('没有封底时 beforeBackCover 退化为末尾补白', () {
      final a = ImpositionPlanner.plan(
        10,
        options: const ImpositionOptions(
          blankPagePlacement: BlankPagePlacement.beforeBackCover,
        ),
      );
      final b = ImpositionPlanner.plan(10);
      expect(_faces(a), _faces(b));
    });
  });

  group('厂印直出单页', () {
    test('每页一张，出血扩大纸张并开启角线', () {
      final plan = ImpositionPlanner.plan(
        5,
        options: ImpositionOptions.directPages(
          pageWidthMm: 148,
          pageHeightMm: 210,
          bleedMm: 3,
          cornerCropMarks: true,
        ),
      );
      expect(plan.sheetWidthMm, 154.0);
      expect(plan.sheetHeightMm, 216.0);
      expect(plan.sheetCount, 5);
      expect(plan.sheets.length, 5);
      expect(plan.paddedPageCount, 5);
      expect(plan.blankPageCount, 0);
      expect(plan.marks.bleedMm, 3.0);
      expect(plan.marks.cornerCropMarks, isTrue);

      for (var i = 0; i < plan.sheets.length; i++) {
        final slot = plan.sheets[i].slots.single;
        expect(slot.pageNumber, i + 1);
        expect(slot.xMm, 3.0);
        expect(slot.yMm, 3.0);
        expect(slot.widthMm, 148.0);
        expect(slot.heightMm, 210.0);
        expect(plan.sheets[i].rotate180, isFalse);
      }
    });
  });

  group('边界与非法参数', () {
    test('N=0 时没有任何纸张', () {
      final plan = ImpositionPlanner.plan(0);
      expect(plan.sheetCount, 0);
      expect(plan.sheets, isEmpty);
      expect(plan.paddedPageCount, 0);
      expect(plan.blankPageCount, 0);
    });

    test('负页数抛 ArgumentError', () {
      expect(() => ImpositionPlanner.plan(-1), throwsArgumentError);
    });

    test('纸张尺寸非正抛 ArgumentError', () {
      expect(
        () => ImpositionPlanner.plan(4, options: const ImpositionOptions(sheetWidthMm: 0)),
        throwsArgumentError,
      );
    });

    test('逻辑页尺寸非正抛 ArgumentError', () {
      expect(
        () => ImpositionPlanner.plan(
          4,
          options: const ImpositionOptions(pageHeightMm: -1),
        ),
        throwsArgumentError,
      );
    });

    test('封底页数为负抛 ArgumentError', () {
      expect(
        () => ImpositionPlanner.plan(
          4,
          options: const ImpositionOptions(backCoverPageCount: -1),
        ),
        throwsArgumentError,
      );
    });

    test('出血为负抛 ArgumentError', () {
      expect(
        () => ImpositionPlanner.plan(
          4,
          options: const ImpositionOptions(
            marks: SheetMarks(bleedMm: -2),
          ),
        ),
        throwsArgumentError,
      );
    });

    test('封底页数超过总页数时按总页数截断', () {
      final plan = ImpositionPlanner.plan(
        6,
        options: const ImpositionOptions(
          backCoverPageCount: 99,
          blankPagePlacement: BlankPagePlacement.beforeBackCover,
        ),
      );
      expect(plan.printedPageNumbers.length, 6);
      final printed = List<int>.of(plan.printedPageNumbers)..sort();
      expect(printed, <int>[1, 2, 3, 4, 5, 6]);
    });
  });

  group('默认印刷标记与默认补白位置', () {
    test('骑马钉默认只在上下边画中缝折痕刻度', () {
      final marks = ImpositionPlanner.plan(8).marks;
      expect(marks.centerFoldTick, isTrue);
      expect(marks.centerCutLine, isFalse);
      expect(marks.cornerCropMarks, isFalse);
      expect(marks.bleedMm, 0.0);
    });

    test('中裁叠放默认画整条裁切虚线', () {
      final marks = ImpositionPlanner.plan(
        8,
        options: _options(BindingMode.cutAndStack),
      ).marks;
      expect(marks.centerCutLine, isTrue);
      expect(marks.centerFoldTick, isFalse);
    });

    test('单面折页与厂印直出不画中缝标记', () {
      final french = ImpositionPlanner.plan(
        8,
        options: _options(BindingMode.frenchFoldSingleSided),
      ).marks;
      expect(french.centerFoldTick, isFalse);
      expect(french.centerCutLine, isFalse);

      final direct = ImpositionPlanner.plan(
        8,
        options: ImpositionOptions.directPages(bleedMm: 3, cornerCropMarks: true),
      ).marks;
      expect(direct.centerFoldTick, isFalse);
      expect(direct.cornerCropMarks, isTrue);
      expect(direct.bleedMm, 3.0);
    });

    test('显式 marks 覆盖模式推荐值', () {
      final plan = ImpositionPlanner.plan(
        8,
        options: const ImpositionOptions(
          marks: SheetMarks(centerFoldTick: false, centerCutLine: true),
        ),
      );
      expect(plan.marks.centerFoldTick, isFalse);
      expect(plan.marks.centerCutLine, isTrue);
    });

    test('默认补白位置为封底之前（无封底时退化为末尾）', () {
      expect(
        const ImpositionOptions().blankPagePlacement,
        BlankPagePlacement.beforeBackCover,
      );
      expect(
        _faces(ImpositionPlanner.plan(10)).first,
        'FRONT:-,1',
      );
    });
  });

  group('JSON 契约（供 assets/js/impose.js 消费）', () {
    test('顶层字段与契约一致且可序列化', () {
      final plan = ImpositionPlanner.plan(
        16,
        options: const ImpositionOptions(
          marks: SheetMarks(centerCutLine: true, bleedMm: 3, cornerCropMarks: true),
        ),
      );
      final json = plan.toJson();
      expect(json['sheetWidthMm'], 297.0);
      expect(json['sheetHeightMm'], 210.0);
      expect(json['mode'], 'SADDLE_STITCH');
      expect(json['flipMode'], 'SHORT_EDGE');
      expect(json['logicalPageCount'], 16);
      expect(json['paddedPageCount'], 16);
      expect(json['sheetCount'], 4);
      expect(json['blankPageCount'], 0);

      final marks = json['marks']! as Map<String, Object?>;
      expect(marks['centerFoldTick'], isTrue);
      expect(marks['centerCutLine'], isTrue);
      expect(marks['cornerCropMarks'], isTrue);
      expect(marks['bleedMm'], 3.0);

      final sheets = json['sheets']! as List<Object?>;
      expect(sheets.length, 8);
      final firstSheet = sheets.first! as Map<String, Object?>;
      expect(firstSheet['rotate180'], false);
      expect(firstSheet['side'], 'FRONT');
      final slots = firstSheet['slots']! as List<Object?>;
      expect(slots.length, 2);
      final left = slots[0]! as Map<String, Object?>;
      expect(left['pageNumber'], 16);
      expect(left['xMm'], 0.0);
      expect(left['yMm'], 0.0);
      expect(left['widthMm'], 148.5);
      expect(left['heightMm'], 210.0);
      expect(left['offsetXMm'], 0.0);
      expect(left['offsetYMm'], 0.0);
      expect(left['rotation'], 0);
      final right = slots[1]! as Map<String, Object?>;
      expect(right['pageNumber'], 1);
      expect(right['xMm'], 148.5);

      // 必须能被 jsonEncode 直接编码（JS 桥接前置条件）。
      final encoded = jsonEncode(json);
      expect(encoded, contains('"sheets"'));
      final roundTrip = jsonDecode(encoded) as Map<String, Object?>;
      expect(roundTrip['sheetCount'], 4);
    });

    test('长边翻转时背面 rotate180 = true', () {
      final plan = ImpositionPlanner.plan(
        8,
        options: const ImpositionOptions(flipMode: FlipMode.longEdge),
      );
      final json = plan.toJson();
      final sheets = (json['sheets']! as List<Object?>)
          .cast<Map<String, Object?>>();
      expect(sheets.where((s) => s['side'] == 'BACK').every((s) => s['rotate180'] == true), isTrue);
      expect(sheets.where((s) => s['side'] == 'FRONT').every((s) => s['rotate180'] == false), isTrue);
    });

    test('空白页的 pageNumber 为 null（JS 端跳过绘制）', () {
      final plan = ImpositionPlanner.plan(3);
      final json = plan.toJson();
      final sheets = (json['sheets']! as List<Object?>)
          .cast<Map<String, Object?>>();
      final blanks = <Object?>[
        for (final sheet in sheets)
          for (final slot in (sheet['slots']! as List<Object?>))
            (slot! as Map<String, Object?>)['pageNumber'],
      ].where((page) => page == null);
      // N=3 补白到 4 页：正面 [-, 1]，背面 [2, 3]，只有 1 个空白槽位。
      expect(blanks.length, 1);
    });
  });

  group('ImpositionPlan 辅助查询', () {
    test('sheetAt / sheetsForPhysicalSheet', () {
      final plan = ImpositionPlanner.plan(16);
      expect(plan.sheetAt(0)!.isFront, isTrue);
      expect(plan.sheetAt(1)!.side, SheetSide.back);
      expect(plan.sheetAt(99), isNull);
      final pair = plan.sheetsForPhysicalSheet(2);
      expect(pair.length, 2);
      expect(pair[0].pageNumbers, <int?>[12, 5]);
      expect(pair[1].pageNumbers, <int?>[6, 11]);
    });

    test('toString 带关键信息', () {
      expect(
        ImpositionPlanner.plan(16).toString(),
        contains('SADDLE_STITCH'),
      );
    });
  });
}

/// 左右槽位的期望 X 坐标。
double columnX(int column) => column == 0 ? 0.0 : 148.5;
