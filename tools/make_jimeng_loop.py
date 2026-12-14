# -*- coding: utf-8 -*-
"""从 24fps 帧序列找步态周期，取整周期全部帧做无缝循环"""
import os
import shutil

import numpy as np
from PIL import Image

ALL = r"F:\Game porject\whale_realm\tmp_preview\jimeng\frames24"
DST = r"F:\Game porject\whale_realm\tmp_preview\jimeng\frames12"

files = sorted([os.path.join(ALL, f) for f in os.listdir(ALL) if f.endswith(".png")])
print("frames", len(files))

small = []
for f in files:
    im = Image.open(f).convert("L").resize((64, 36))
    small.append(np.array(im, dtype=np.float32))

ref = small[0]
diffs = np.array([float(((s - ref) ** 2).mean()) for s in small])
cands = sorted(((diffs[t], t) for t in range(20, 121)))
T = cands[0][1]
print("period", T, "frames =", round(T / 24.0, 2), "s (min diff %.1f)" % cands[0][0])

for i in range(T):
    shutil.copy(files[i], os.path.join(DST, "raw_%02d.png" % (i + 1)))
print("copied", T, "raw frames")
