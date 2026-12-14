from PIL import Image
import numpy as np
im = np.array(Image.open(r"F:\Game porject\whale_realm\tmp_preview\dun100000001.png").convert("RGB"))
red = (im[:, :, 0] > 200) & (im[:, :, 1] < 80) & (im[:, :, 2] < 80)
# 连通域计数（简单：按行扫描块）
from scipy import ndimage
lbl, n = ndimage.label(red)
print("red blobs:", n)
for i in range(1, n + 1):
    ys, xs = np.where(lbl == i)
    print(i, "size", len(xs), "at", int(xs.mean()), int(ys.mean()))
