#!/usr/bin/env python3
"""Fija la importación de texturas: compresión de GPU, mipmaps, mapas normales y tope de tamaño por uso."""
import os, re
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/assets"; n = 0
SMALL = ("/roof/", "/wood/", "/tropical_ground/", "/metal/", "/concrete/")
for d, _, fs in os.walk(R):
    for f in fs:
        if not f.endswith((".jpg.import", ".png.import", ".hdr.import")): continue
        p = os.path.join(d, f); s = open(p).read(); o = s; norm = bool(re.search(r"(_n|_nor_gl(_1k)?|_nor)\.(jpg|png)\.import$", f)); hdr = f.endswith(".hdr.import")
        lim = 0
        if "/pbr/facade" in d and re.search(r"_(n|r)\.jpg", f): lim = 1024
        elif any(k in d + "/" for k in SMALL): lim = 1024
        elif "_orm.jpg" in f: lim = 1024
        for k, v in (("compress/mode", 2), ("mipmaps/generate", "true"), ("compress/normal_map", 1 if norm else 2 if not hdr else 0), ("detect_3d/compress_to", 0), ("process/size_limit", lim), ("compress/high_quality", "false")): s = re.sub(rf"^{k}=.*$", f"{k}={v}", s, flags=re.M)
        if s != o: open(p, "w").write(s); n += 1
print("ajustados", n)
