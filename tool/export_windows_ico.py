#!/usr/bin/env python3
# Copyright (C) 2025 qazedc-abcd
# SPDX-License-Identifier: GPL-3.0-only
"""把 assets/icon/app_icon.png 重新打包为多分辨率 Windows 图标。

flutter_launcher_icons 0.14.x 在 windows.icon_size 下只写出一张 256×256 图像；
Windows 资源管理器在 16/32/48 等尺寸下会直接缩放它，边缘发糊。本脚本在
`dart run flutter_launcher_icons` 之后执行，写出含 16/24/32/48/64/128/256
七个尺寸的 windows/runner/resources/app_icon.ico（256 使用 PNG 压缩）。

用法：python tool/export_windows_ico.py
"""

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets" / "icon" / "app_icon.png"
TARGET = ROOT / "windows" / "runner" / "resources" / "app_icon.ico"
SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]


def main() -> int:
    if not SOURCE.is_file():
        print(f"找不到图标源图: {SOURCE}")
        return 1
    image = Image.open(SOURCE).convert("RGB")
    if image.size != (1024, 1024):
        image = image.resize((1024, 1024), Image.LANCZOS)
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    image.save(TARGET, format="ICO", sizes=SIZES)
    print(f"已写出多分辨率 ICO: {TARGET} -> {[w for w, _ in SIZES]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
