# Copyright (C) 2025 qazedc-abcd
# SPDX-License-Identifier: GPL-3.0-only
"""生成 lib/core/lrc/gbk_table.dart。

GBK / GB18030 双字节码表（首字节 0x81-0xFE，尾字节 0x40-0xFE），
纯 Dart 解码 GBK 编码的 LRC 文件时使用，避免引入平台通道依赖。
"""

from __future__ import annotations

import pathlib

ROWS: list[str] = []
for hi in range(0x81, 0xFF):
    chars = []
    for lo in range(0x40, 0xFF):
        if lo == 0x7F:
            chars.append("\u0000")
            continue
        try:
            ch = bytes((hi, lo)).decode("gb18030")
        except UnicodeDecodeError:
            ch = "\u0000"
        chars.append(ch)
    ROWS.append("".join(chars))


def dart_escape(ch: str) -> str:
    code = ord(ch)
    if code == 0:
        return "\\u0000"
    if ch == "\\":
        return "\\\\"
    if ch == "'":
        return "\\'"
    if ch == "$":
        return "\\$"
    if code < 0x20 or code == 0x7F:
        return "\\u%04x" % code
    return ch


lines = [
    "// Copyright (C) 2025 qazedc-abcd",
    "// SPDX-License-Identifier: GPL-3.0-only",
    "",
    "// GENERATED FILE - DO NOT EDIT BY HAND.",
    "// 由 tool/gen_gbk_table.py 生成：GBK/GB18030 双字节码表（0x81-0xFE / 0x40-0xFE）。",
    "",
    "/// GBK 双字节码表。行索引 = 首字节 - 0x81，列索引 = 尾字节 - 0x40。",
    "/// 无效码位以 U+0000 占位。",
    "const List<String> gbkTableRows = <String>[",
]

for index, row in enumerate(ROWS):
    chunks = [row[i : i + 60] for i in range(0, len(row), 60)]
    escaped = ["'%s'" % "".join(dart_escape(c) for c in chunk) for chunk in chunks]
    lines.append("  // 0x%02X" % (index + 0x81))
    lines.append("  " + "\n  ".join(escaped) + ",")

lines.append("];")
lines.append("")

out = pathlib.Path(__file__).resolve().parents[1] / "lib" / "core" / "lrc" / "gbk_table.dart"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text("\n".join(lines), encoding="utf-8")
print("written", out, "bytes", out.stat().st_size)
