#!/usr/bin/env python3
# Copyright (C) 2025 qazedc-abcd
# SPDX-License-Identifier: GPL-3.0-only
"""从应用图标原图生成全平台所需的图标资源。

用法：python tool/generate_icons.py <原图路径>

产出（assets/icon/）：
- app_icon.png：1024×1024 不透明整图（iOS / Windows / Android 传统 mipmap 使用）；
- app_icon_foreground.png：1024×1024 透明前景，内容缩放后落在 Android
  Adaptive Icon 的 66dp 安全区（108dp 画布的约 61%）以内，按原图背景色
  做颜色距离抠图并还原边缘颜色，避免白边与裁切；
- app_icon_256.png：256×256 Linux 桌面/窗口图标。
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ICON_DIR = ROOT / "assets" / "icon"
APP_ICON = ICON_DIR / "app_icon.png"
FOREGROUND = ICON_DIR / "app_icon_foreground.png"
ICON_256 = ICON_DIR / "app_icon_256.png"

FULL_SIZE = 1024
# 原图深墨蓝背景的基准色，用于抠出透明前景。
BACKGROUND = np.array([57, 76, 106], dtype=np.float32)
# Adaptive Icon 安全区：66dp / 108dp ≈ 0.611，取内容对角线占画布 0.58 留余量。
SAFE_DIAGONAL_RATIO = 0.58


def load_source(path: Path) -> Image.Image:
    image = Image.open(path).convert("RGB")
    width, height = image.size
    side = min(width, height)
    left = (width - side) // 2
    top = (height - side) // 2
    return image.crop((left, top, left + side, top + side))


def build_full_icon(source: Image.Image) -> Image.Image:
    return source.resize((FULL_SIZE, FULL_SIZE), Image.LANCZOS)


def build_foreground(source: Image.Image) -> Image.Image:
    pixels = np.asarray(source).astype(np.float32)
    red, green, blue = pixels[..., 0], pixels[..., 1], pixels[..., 2]
    distance = np.sqrt(
        (red - BACKGROUND[0]) ** 2
        + (green - BACKGROUND[1]) ** 2
        + (blue - BACKGROUND[2]) ** 2
    )

    # 用四边 24px 的样本估计背景噪声，阈值取 99.5 分位再留余量。
    strip = 24
    border = np.concatenate(
        (
            distance[:strip, :].ravel(),
            distance[-strip:, :].ravel(),
            distance[:, :strip].ravel(),
            distance[:, -strip:].ravel(),
        )
    )
    low = float(max(12.0, np.percentile(border, 99.5) + 4.0))
    high = low + 28.0
    alpha = np.clip((distance - low) / (high - low), 0.0, 1.0)

    # 还原半透明边缘的颜色：源像素 = alpha * 前景 + (1 - alpha) * 背景。
    safe_alpha = np.maximum(alpha, 1e-3)[..., None]
    foreground_rgb = (
        (pixels - (1.0 - alpha[..., None]) * BACKGROUND) / safe_alpha
    )
    foreground_rgb = np.clip(foreground_rgb, 0.0, 255.0)

    rows, cols = np.where(alpha > 0.5)
    top, bottom = int(rows.min()), int(rows.max()) + 1
    left, right = int(cols.min()), int(cols.max()) + 1
    cropped = np.dstack(
        (foreground_rgb[top:bottom, left:right], alpha[top:bottom, left:right] * 255.0)
    ).astype(np.uint8)
    content = Image.fromarray(cropped, mode="RGBA")

    content_width, content_height = content.size
    diagonal = (content_width**2 + content_height**2) ** 0.5
    safe_diagonal = FULL_SIZE * SAFE_DIAGONAL_RATIO
    scale = min(
        safe_diagonal / diagonal,
        FULL_SIZE * 0.62 / max(content_width, content_height),
    )
    scaled_width = max(1, round(content_width * scale))
    scaled_height = max(1, round(content_height * scale))
    content = content.resize((scaled_width, scaled_height), Image.LANCZOS)

    canvas = Image.new("RGBA", (FULL_SIZE, FULL_SIZE), (0, 0, 0, 0))
    canvas.alpha_composite(
        content,
        ((FULL_SIZE - scaled_width) // 2, (FULL_SIZE - scaled_height) // 2),
    )
    return canvas


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 1
    source_path = Path(sys.argv[1])
    if not source_path.is_file():
        print(f"找不到原图: {source_path}")
        return 1

    source = load_source(source_path)
    ICON_DIR.mkdir(parents=True, exist_ok=True)

    full_icon = build_full_icon(source)
    full_icon.save(APP_ICON, optimize=True)
    full_icon.resize((256, 256), Image.LANCZOS).save(ICON_256, optimize=True)

    foreground = build_foreground(source)
    foreground.save(FOREGROUND, optimize=True)
    content_box = foreground.getbbox()
    print(f"app_icon.png: {full_icon.size} RGB")
    print(f"app_icon_foreground.png: {foreground.size} RGBA, content bbox={content_box}")
    print(f"app_icon_256.png: 256x256 RGB")
    print(f"输出目录: {ICON_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
