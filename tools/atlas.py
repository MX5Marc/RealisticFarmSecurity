from pathlib import Path
from PIL import Image
import numpy as np
p=Path(__file__).resolve().parents[1]/'art'
rng=np.random.default_rng(61)
rgb=np.zeros((512,512,3))
spec=np.zeros_like(rgb)
for k,c in enumerate([(46,54,60),(21,25,29),(112,124,128),(191,197,198),(0,126,126),(240,110,26),(235,244,243),(254,231,156),(186,204,208)]):
    y,x=128*(k//4),128*(k%4)
    grain=rng.normal(0,1.8,(128,128,1))
    if k in (2,3):grain+=rng.normal(0,4,(128,1,1))
    rgb[y:y+128,x:x+128]=np.array(c)+grain
    spec[y:y+128,x:x+128]=[162,255,190] if k in (2,3) else [70,255,0]
for tag,data in [('diffuse',rgb),('normal',np.broadcast_to([128,128,255],rgb.shape)),('specular',spec)]:
    Image.fromarray(data.clip(0,255).astype('uint8')).save(p/('kit_'+tag+'.png'))
