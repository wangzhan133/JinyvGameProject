from PIL import Image
import numpy as np
base = r"F:\Game porject\whale_realm\tmp_preview"
for f in ("m0a600000000.png", "m0a600000029.png"):
    im = np.array(Image.open(base + "\\" + f).convert("RGB"))
    red = (im[:, :, 0] > 200) & (im[:, :, 1] < 80) & (im[:, :, 2] < 80)
    ys, xs = np.where(red)
    if len(xs):
        print(f, "red bbox", xs.min(), xs.max(), ys.min(), ys.max(), "center", int(xs.mean()), int(ys.mean()))
    else:
        print(f, "no red")
