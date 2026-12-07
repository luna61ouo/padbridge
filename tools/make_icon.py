#!/usr/bin/env python3
"""Padbridge 圖示：觸控板＋游標＋小彎月。產出手機（adaptive＋傳統）與手錶 mipmap。
用法：python3 tools/make_icon.py（在 repo 根目錄跑）"""
import os
from PIL import Image, ImageDraw
BG=(28,27,58); LAV=(214,200,255); GOLD=(240,200,110)
S=8
def glyph(d,u,bg):
    d.rounded_rectangle([u(30),u(48),u(114),u(104)],radius=u(12),outline=LAV,width=u(5))
    d.line([u(72),u(104),u(72),u(92)],fill=LAV,width=u(4))
    pts=[(56,58),(56,92),(64,84),(70,97),(76,94),(70,81),(81,81)]
    d.polygon([(u(x),u(y)) for x,y in pts],fill=LAV)
    cx,cy,r=u(102),u(38),u(11)
    d.ellipse([cx-r,cy-r,cx+r,cy+r],fill=GOLD); o=r*0.62
    d.ellipse([cx-r+o,cy-r-o*0.35,cx+r+o,cy+r-o*0.35],fill=bg)
def round_icon(px):  # 144 格的設計，圓底
    N=144*S; u=lambda v:int(v*S)
    im=Image.new("RGBA",(N,N),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.ellipse([0,0,N-1,N-1],fill=BG); glyph(d,u,BG)
    return im.resize((px,px),Image.LANCZOS)
def fg(px):  # adaptive 前景：108dp 畫布，圖案縮在中間 66dp 安全區
    N=108*S; k=66/144; off=(108-144*k)/2
    u=lambda v:int((off+v*k)*S)
    im=Image.new("RGBA",(N,N),(0,0,0,0)); d=ImageDraw.Draw(im); glyph(d,u,BG)
    return im.resize((px,px),Image.LANCZOS)
DENS={"mdpi":1,"hdpi":1.5,"xhdpi":2,"xxhdpi":3,"xxxhdpi":4}
for name,k in DENS.items():
    for base in ("res","wear/src/main/res"):
        p=f"{base}/mipmap-{name}"; os.makedirs(p,exist_ok=True)
        round_icon(int(48*k)).save(f"{p}/ic_launcher.png")
    fg(int(108*k)).save(f"res/mipmap-{name}/ic_launcher_fg.png")
os.makedirs("res/mipmap-anydpi-v26",exist_ok=True)
open("res/mipmap-anydpi-v26/ic_launcher.xml","w").write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_bg"/>
    <foreground android:drawable="@mipmap/ic_launcher_fg"/>
</adaptive-icon>
''')
open("res/values/ic_launcher_bg.xml","w").write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_bg">#FF1C1B3A</color>\n</resources>\n')
round_icon(512).save("docs/icon-512.png") if os.path.isdir("docs") else None
print("ok")
