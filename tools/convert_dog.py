#!/usr/bin/env python3
"""Perro de Bogotown ("Dog rigged", Nyilonelycompany, CC BY 4.0) → data/dog.bin + textura. Uso: convert_dog.py <repo bogotown>"""
import gzip, struct, json, sys, os, zlib, io, numpy as np
from PIL import Image
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); b = open(sys.argv[1] + "/dist/calle/perro.bin", "rb").read(); b = gzip.decompress(b) if b[:2] == b"\x1f\x8b" else b; n = struct.unpack("<I", b[4:8])[0]; h = json.loads(b[8:8 + n]); al = lambda x: x + (-x) % 4; o = 8 + n
ix = np.frombuffer(b, "<u2", h["i"], o).astype(np.int32); o += al(h["i"] * 2); uv = np.frombuffer(b, "<u2", h["v"] * 2, o).astype(np.float32) / 65535; o += al(h["v"] * 4); N = h["v"] * 3; F = h["cuadros"]
qp = np.frombuffer(b, "<i2", N * F, o).reshape(F, N).astype(np.int64); o += al(N * F * 2); qn = np.frombuffer(b, "i1", N * F, o).reshape(F, N).astype(np.int64); o += al(N * F); Image.open(io.BytesIO(b[o:o + h["tex"]])).convert("RGB").save(R + "/assets/props/street/perro.png")
lo, hi = np.array(h["min"]), np.array(h["max"]); out = []; cyc = {}
for name, ini, cnt, step in h["ciclos"]:
    a = ((np.cumsum(qp[ini:ini + cnt], 0) + 32768) % 65536 - 32768); m = ((np.cumsum(qn[ini:ini + cnt], 0) + 128) % 256 - 128); k = max(1, round(cnt / 14)); sel = list(range(0, cnt, k)); cyc[name] = [len(out), len(sel), step, cnt]
    for f in sel: P = (lo + (a[f].reshape(-1, 3) + 32768) / 65535 * (hi - lo)).astype(np.float32); M = (m[f].reshape(-1, 3) / 127).astype(np.float32); out.append(P.tobytes() + M.tobytes())
raw = uv.tobytes() + ix.tobytes() + b"".join(out); z = zlib.compress(raw, 9); hd = json.dumps(dict(v=h["v"], i=h["i"], frames=len(out), cycles=cyc, h=h["alto"], raw=len(raw))).encode(); open(R + "/data/dog.bin", "wb").write(struct.pack("<I", len(hd)) + hd + z); print(h["v"], "vértices", len(out), "cuadros", cyc, len(z) // 1024, "KB", "min", lo, "max", hi)
