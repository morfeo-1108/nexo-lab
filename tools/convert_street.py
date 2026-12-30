#!/usr/bin/env python3
"""Convierte vehículos de Bogotown (mallas CC BY 4.0, cada una con su autor) a GLB para el juego. Uso: convert_street.py <repo bogotown>"""
import json, gzip, struct, sys, os, numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); S = sys.argv[1] + "/dist/autos/"; I = json.load(open(S + "indice.json"))
M = {"moto_trabajo": "boxer", "moto_barrio": "crypton", "moto_trail": "xr150", "buseta": "buseta", "intermunicipal": "intermunicipal", "camion_reparto": "nhr", "bicicleta": "biciurbana", "taxi_base": "logan2", "compacto": "twingo"}
lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
MAT = {"chapa": dict(name="paint", pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=.35, roughnessFactor=.34)), "moldura": dict(name="street_trim", pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=.1, roughnessFactor=.62)), "luna": dict(name="glass_street", pbrMetallicRoughness=dict(baseColorFactor=[.03, .05, .06, .55], metallicFactor=0, roughnessFactor=.05), alphaMode="BLEND"), "faro": dict(name="lights", pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=.1, roughnessFactor=.18)), "rin": dict(name="street_wheel", pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=.25, roughnessFactor=.6))}
spec = {}; cred = []; os.makedirs(R + "/assets/props/street", exist_ok=True)
for out, k in M.items():
    m = I[k]; m["credito"] = m.get("credito") or ["Julián Núñez y colaboradores de Bogotown (hecho en código)", "MIT", "https://github.com/juliannunezbarrero/bogotown"]; raw = open(S + k + ".bin", "rb").read(); raw = gzip.decompress(raw) if raw[:2] == b"\x1f\x8b" else raw; g = dict(asset=dict(version="2.0", copyright="%s, %s, %s" % tuple(m["credito"])), scene=0, scenes=[dict(nodes=[])], nodes=[], meshes=[], materials=[], accessors=[], bufferViews=[], buffers=[]); B = bytearray(); mi = {}
    def acc(a, t, ct, mm=False):
        while len(B) % 4: B.append(0)
        g["bufferViews"].append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes)); B.extend(a.tobytes()); d = dict(bufferView=len(g["bufferViews"]) - 1, componentType=ct, count=len(a) if a.ndim > 1 else a.size, type=t)
        if mm: d["min"] = a.min(0).tolist(); d["max"] = a.max(0).tolist()
        g["accessors"].append(d); return len(g["accessors"]) - 1
    def read(part):
        o, nv, ni = m["cerca"][part]; v = np.frombuffer(raw, np.uint8, nv * 16, o).reshape(nv, 16); p = v[:, :6].copy().view("<i2").astype(np.float32) / m["escala"]; n = v[:, 6:9].copy().view("i1").astype(np.float32); n /= np.maximum(1e-6, np.linalg.norm(n, axis=1, keepdims=True)); c = lin(v[:, 10:13] / 255.0).astype(np.float32); return p, n, c, np.frombuffer(raw, "<u2", ni, o + nv * 16).astype(np.int64).reshape(-1, 3)
    def badge(p, t): # quita emblemas de fabricante: piezas sueltas pequeñas en el centro de la trompa o la cola
        if m.get("ruedas") == 2: return t
        _, w = np.unique(np.round(p, 3), axis=0, return_inverse=True); w = w.ravel(); tw = w[t]; nn = w.max() + 1; g_ = coo_matrix((np.ones(len(t) * 2), (np.r_[tw[:, 0], tw[:, 1]], np.r_[tw[:, 1], tw[:, 2]])), shape=(nn, nn)); _, lb = connected_components(g_, directed=False); L = lb[tw[:, 0]]; keep = np.ones(len(t), bool); (x0, _, z0), (x1, y1, z1) = m["caja"]
        for q in np.unique(L):
            f = L == q; P = p[t[f].ravel()]; lo, hi = P.min(0), P.max(0); d = hi - lo; c = (lo + hi) / 2
            if abs(c[0]) < .07 and .025 < d[0] < .24 and .02 < d[1] < .22 and d[2] < .14 and c[1] > .3 and min(c[2] - z0, z1 - c[2]) < .55: keep[f] = False; print("   sin emblema:", out, "en", c.round(2), "tamaño", d.round(3), int(f.sum()), "tri")
        return t[keep]
    def prim(part, sel=None, off=(0, 0, 0)):
        p, n, c, t = read(part)
        if part != "rin": t = badge(p, t)
        else: cz = p[t].mean(1); t = t[sel(cz)]
        u, ix = np.unique(t.ravel(), return_inverse=True); p, n, c = p[u] - np.array(off, np.float32), n[u], c[u]; ix = ix.astype(np.uint32).ravel()
        if part not in mi: mi[part] = len(g["materials"]); g["materials"].append(MAT[part])
        return dict(attributes=dict(POSITION=acc(p, "VEC3", 5126, True), NORMAL=acc(n, "VEC3", 5126), COLOR_0=acc(np.hstack([c, np.ones((len(u), 1), np.float32)]), "VEC4", 5126)), indices=acc(ix, "SCALAR", 5125), material=mi[part])
    def node(nm, prims, t=(0, 0, 0)): g["meshes"].append(dict(name=nm, primitives=prims)); g["nodes"].append(dict(name=nm, mesh=len(g["meshes"]) - 1, translation=[float(x) for x in t])); g["scenes"][0]["nodes"].append(len(g["nodes"]) - 1)
    node("Body", [prim("chapa")]); node("Trim", [prim(q) for q in m["cerca"] if q not in ("rin", "chapa")]); ht, r, zf, zr = m["ejes"]
    zm = (zf + zr) / 2
    if m.get("ruedas") == 2: node("Wheel_F", [prim("rin", lambda c: c[:, 2] < zm, (0, r, zf))], (0, r, zf)); node("Wheel_R", [prim("rin", lambda c: c[:, 2] >= zm, (0, r, zr))], (0, r, zr))
    else:
        for n, sx, z in (("FL", -1, zf), ("FR", 1, zf), ("RL", -1, zr), ("RR", 1, zr)): node("Wheel_" + n, [prim("rin", lambda c, sx=sx, z=z: (c[:, 0] * sx > 0) & ((c[:, 2] < zm) == (z == zf)), (sx * ht, r, z))], (sx * ht, r, z))
    while len(B) % 4: B.append(0)
    g["buffers"] = [dict(byteLength=len(B))]; j = json.dumps(g, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    open(R + "/assets/props/street/%s.glb" % out, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(B)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(B), b"BIN\0") + bytes(B))
    (x0, _, z0), (x1, y1, z1) = m["caja"]; spec[out] = dict(r=r, track=ht, wf=zf, wr=zr, len=round(z1 - z0, 2), h=y1, w=round(x1 - x0, 2), mid=round((z0 + z1) / 2, 2), mount=m.get("montura")); cred.append((out, m["credito"])); print(out, os.path.getsize(R + "/assets/props/street/%s.glb" % out) // 1024, "KB", spec[out], [q for q in m["cerca"]])
json.dump(spec, open(R + "/data/street.json", "w"), indent=1); json.dump(cred, open("/tmp/cred.json", "w"))
