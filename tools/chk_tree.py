from PIL import Image
import numpy as np
im = np.array(Image.open(r"F:\Game porject\whale_realm\tmp_preview\treevid\frames24\raw_001.png"))
print("shape", im.shape)
print("corner TL", im[0,0,:3], "TR", im[0,-1,:3], "BL", im[-1,0,:3], "BR", im[-1,-1,:3])
print("center", im[im.shape[0]//2, im.shape[1]//2, :3])
