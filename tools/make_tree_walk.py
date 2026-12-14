# -*- coding: utf-8 -*-
"""树妖走路视频（前 3 秒）→ 走路循环帧：抠绿幕 + 找步态周期 + 固定窗口"""
import glob
import os

import numpy as np
from PIL import Image, ImageDraw

SRC = r"F:\Game porject\whale_realm\tmp_preview\treewalk\frames24"
OUT = r"F:\Game porject\whale_realm\assets\pixels\treewalk"
os.makedirs(OUT, exist_ok=True)

BG = np.array([134, 155, 91], dtype=np.int16)
WIN = (400, 100, 860, 640)
CANVAS = (96, 64)
TARGET_H = 60

files = sorted(glob.glob(os.path.join(SRC, "raw_*.png")))
print("frames", len(files))


def key_green(path: str) -> Image.Image:
    im = Image.open(path).convert("RGBA")
    rgb = im.convert("RGB")
    w, h = rgb.size
    for corner in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        try:
            ImageDraw.floodfill(rgb, corner, (255, 0, 255), thresh=60)
        except Exception:
            pass
    arr = np.array(rgb)
    mask = (arr[:, :, 0] > 250) & (arr[:, :, 1] < 8) & (arr[:, :, 2] > 250)
    rgba = np.array(im)
    rgba[mask, 3] = 0
    return Image.fromarray(rgba)


def clean_green_edges(im: Image.Image) -> Image.Image:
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
    near_bg = (np.abs(rgb[:, :, 0] - BG[0]) < 45) & (np.abs(rgb[:, :, 1] - BG[1]) < 45) & (np.abs(rgb[:, :, 2] - BG[2]) < 45)
    arr[edge & near_bg, 3] = 0
    return Image.fromarray(arr)


def fit(im: Image.Image) -> Image.Image:
    im = im.crop(WIN)
    w, h = im.size
    s = TARGET_H / h
    nw = max(1, int(round(w * s)))
    im2 = im.resize((nw, TARGET_H), Image.LANCZOS)
    out = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    out.paste(im2, ((CANVAS[0] - nw) // 2, CANVAS[1] - TARGET_H), im2)
    return out


small = []
for f in files:
    im = Image.open(f).convert("L").resize((64, 36))
    small.append(np.array(im, dtype=np.float32))
ref = small[0]
diffs = np.array([float(((s - ref) ** 2).mean()) for s in small])
cands = sorted(((diffs[t], t) for t in range(20, 51)))
T = cands[0][1]
print("walk period", T, "frames =", round(T / 24.0, 2), "s")

frames = []
for i in range(T):
    f = fit(clean_green_edges(key_green(files[i])))
    f.save(os.path.join(OUT, "walk_%02d.png" % (i + 1)))
    frames.append(f)

sheet = Image.new("RGBA", (CANVAS[0] * len(frames), CANVAS[1]), (40, 44, 52, 255))
for i, f in enumerate(frames):
    sheet.paste(f, (i * CANVAS[0], 0), f)
sheet.save(os.path.join(OUT, "walk_sheet.png"))
print("saved", len(frames), "walk frames")
