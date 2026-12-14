# Copyright (C) 2025 qazedc-abcd
# SPDX-License-Identifier: GPL-3.0-only
"""从 SPEC.md 中抽取约定的 impose.js 脚手架到 assets/js/impose.js。"""

import io
import pathlib

root = pathlib.Path(__file__).resolve().parents[1]
lines = (root / "SPEC.md").read_text(encoding="utf-8").split("\n")

start = None
found = None
for i, line in enumerate(lines):
    if line.strip() == "```javascript":
        start = i + 1
    elif start is not None and line.strip() == "```" and i > start:
        block = lines[start:i]
        if any("imposePdfBase64" in item for item in block):
            found = block
            break
        start = None

if found is None:
    raise SystemExit("impose.js block not found in SPEC.md")

out = root / "assets" / "js" / "impose.js"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text("\n".join(found) + "\n", encoding="utf-8", newline="\n")
print("written", out, len(found), "lines")
