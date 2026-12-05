from PIL import Image, ImageOps, ImageFilter
import numpy as np, cv2
Z='/home/claude/imgs/z/'; I='/home/claude/imgs/'
O='out/'
# 1. mural Chorro (CC0)
a=Image.open(Z+'mural_chorro_cc0.jpg').convert('RGB')
a.crop((0,1290,3120,2695)).resize((2048,922),Image.LANCZOS).save(O+'mural_chorro.jpg',quality=92)
# 2. mural Portal Suba (La Pepita 1)
g=Image.open(Z+'grafiti_pepita_1.jpg').convert('RGB')
g.crop((0,380,3000,380+2045)).resize((2048,1396),Image.LANCZOS).save(O+'mural_flores.jpg',quality=92)
# 3. zocalo: banda de letras, espejo para que repita sin costura
b=g.crop((0,1560,1920,2040)).resize((2048,256),Image.LANCZOS)
w=Image.new('RGB',(4096,256)); w.paste(b,(0,0)); w.paste(ImageOps.mirror(b),(2048,0))
w.resize((4096,512),Image.LANCZOS).save(O+'grafiti_zocalo.png')
# 4. SUPERCADE rectificado
c=cv2.imread(I+'crop_cade.png')
src=np.float32([[97,115],[1492,285],[1482,520],[97,392]])
W,H=2048,int(2048*275/1400)
dst=np.float32([[0,0],[W,0],[W,H],[0,H]])
M=cv2.getPerspectiveTransform(src,dst)
r=cv2.warpPerspective(c,M,(W,H),flags=cv2.INTER_CUBIC)
cv2.imwrite(O+'letrero_supercade.jpg',r,[cv2.IMWRITE_JPEG_QUALITY,93]); print('cade',W,H)
# 5. Portal Suba: 3 carteles reales del pórtico
s=Image.open(Z+'portal_suba_salida.jpg').convert('RGB')
boxes=[(465,147,953,386),(1129,209,1560,420),(1708,245,2102,449)]  # SALIDA BUSES, logo TM, PORTAL SUBA (orden real del portico)
hh=300; tiles=[]
for bx in boxes:
    t=s.crop(bx); t=t.resize((int(t.width*hh/t.height),hh),Image.LANCZOS); tiles.append(t)
gap=24; Wt=sum(t.width for t in tiles)+gap*4
can=Image.new('RGB',(Wt,hh+2*gap),(120,125,130)); x=gap
for t in tiles: can.paste(t,(x,gap)); x+=t.width+gap
can.save(O+'letrero_portal_v4.jpg',quality=93); print('portal',can.size)
# 6. SITP logo
l=Image.open(Z+'logo_sitp.png').convert('RGBA')
bg=Image.new('RGBA',(512,256),(255,255,255,255))
l.thumbnail((470,230)); bg.alpha_composite(l,((512-l.width)//2,(256-l.height)//2))
bg.convert('RGB').save(O+'letrero_sitp.jpg',quality=93)
