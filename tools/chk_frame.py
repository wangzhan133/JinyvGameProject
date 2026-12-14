from PIL import Image
import numpy as np
im = np.array(Image.open(r"F:\Game porject\whale_realm\assets\pixels\jimeng\frame_01.png"))
print("shape", im.shape)
opaque = im[:,:,3] > 0
ys, xs = np.where(opaque)
print("opaque bbox x", xs.min(), xs.max(), "y", ys.min(), ys.max())
# 底部 6 行的不透明像素颜色采样
for y in range(56, 64):
    row = im[y]
    nz = row[row[:, 3] > 0]
    if len(nz):
        print(y, len(nz), nz[:, :3].mean(axis=0).astype(int), nz[0][:3], nz[-1][:3])
