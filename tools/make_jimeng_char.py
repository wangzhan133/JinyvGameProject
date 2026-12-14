# -*- coding: utf-8 -*-
"""即梦视频 12 帧 → 游戏人物帧（抠背景 + 去边缘残影 + 固定窗口对齐）"""
import os

import numpy as np
from PIL import Image, ImageDraw

SRC = r"F:\Game porject\whale_realm\tmp_preview\jimeng\frames12"
OUT = r"F:\Game porject\whale_realm\assets\pixels\jimeng"
os.makedirs(OUT, exist_ok=True)
SIZE_W = 96
SIZE_H = 64
TARGET_H = 60
WIN = (280, 80, 1100, 700)  # 固定裁剪窗口（含尾巴和尾焰）


def key_bg(im: Image.Image) -> Image.Image:
    rgb = im.convert("RGB")
    w, h = rgb.size
    for corner in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        try:
            ImageDraw.floodfill(rgb, corner, (255, 0, 255), thresh=55)
        except Exception:
            pass
    arr = np.array(rgb)
    mask = (arr[:, :, 0] > 250) & (arr[:, :, 1] < 8) & (arr[:, :, 2] > 250)
    rgba = np.array(im.convert("RGBA"))
    rgba[mask, 3] = 0
    return Image.fromarray(rgba)


def clean_edges(im: Image.Image) -> Image.Image:
    arr = np.array(im)
    alpha = arr[:, :, 3].astype(int)
    rgb = arr[:, :, :3].astype(int)
    h, w = alpha.shape
    edge = np.zeros((h, w), dtype=bool)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dx == 0 and dy == 0:
                continue
            yy = np.clip(np.arange(h) + dy, 0, h - 1)
            xx = np.clip(np.arange(w) + dx, 0, w - 1)
            shifted = alpha[np.ix_(yy, xx)]
            edge |= (shifted == 0)
    edge &= (alpha > 0)
    gray = (np.abs(rgb[:, :, 0] - rgb[:, :, 1]) < 20) & (np.abs(rgb[:, :, 1] - rgb[:, :, 2]) < 20) & (rgb[:, :, 0] > 140)
    whiteish = (rgb[:, :, 0] > 232) & (rgb[:, :, 1] > 232) & (rgb[:, :, 2] > 232)
    arr[(edge & gray) | whiteish | gray, 3] = 0
    # 底部浅色反光条清理
    bottom = np.zeros((h, w), dtype=bool)
    bottom[int(h * 0.88):, :] = True
    bright = (rgb[:, :, 0] + rgb[:, :, 1] + rgb[:, :, 2] > 460)
    arr[bottom & bright, 3] = 0
    return Image.fromarray(arr)


def process(path: str) -> Image.Image:
    im = key_bg(Image.open(path))
    im = clean_edges(im)
    im = im.crop(WIN)
    w, h = im.size
    s = TARGET_H / h
    nw = max(1, int(round(w * s)))
    im2 = im.resize((nw, TARGET_H), Image.LANCZOS)
    out = Image.new("RGBA", (SIZE_W, SIZE_H), (0, 0, 0, 0))
    out.paste(im2, ((SIZE_W - nw) // 2, SIZE_H - TARGET_H), im2)
    return out


frames = []
for i in range(1, 30):
    f = process(os.path.join(SRC, "raw_%02d.png" % i))
    f.save(os.path.join(OUT, "frame_%02d.png" % i))
    frames.append(f)

sheet = Image.new("RGBA", (SIZE_W * len(frames), SIZE_H), (40, 44, 52, 255))
for i, f in enumerate(frames):
    sheet.paste(f, (i * SIZE_W, 0), f)
sheet.save(os.path.join(OUT, "sheet.png"))
print("done", len(frames))
