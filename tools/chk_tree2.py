from PIL import Image
import numpy as np
import os
D = r"F:\Game porject\whale_realm\tmp_preview\treevid\frames24"
files = sorted(os.listdir(D))
prev = None
for i, f in enumerate(files):
    if i % 10 != 0:
        continue
    im = np.array(Image.open(os.path.join(D, f)).convert("RGB")).astype(np.int16)
    # 非绿背景 mask（背景 ~134,155,91）
    diff = np.abs(im - np.array([134, 155, 91])).sum(axis=2)
    mask = diff > 90
    ys, xs = np.where(mask)
    area = len(xs)
    bbox = (xs.min(), ys.min(), xs.max(), ys.max()) if area else (0,0,0,0)
    print(f, "area", area, "bbox", bbox)
