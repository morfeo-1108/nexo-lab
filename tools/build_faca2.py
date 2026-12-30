#!/usr/bin/env python3
"""Fase 2 de Facatativá: sectores, suelos, volúmenes lejanos y plano. Lee /tmp/faca.pkl (lo escribe build_faca.py)."""
import pickle, json, gzip, math, os, zlib, collections, time, numpy as np, cv2, shapely
from shapely.geometry import *; from shapely.ops import unary_union, nearest_points, substring
from shapely import STRtree
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); D = pickle.load(open("/tmp/faca.pkl", "rb")); t0 = time.time(); CELL = 96.0; SUP = 384.0
def say(*a): print("%5.0fs" % (time.time() - t0), *a, flush=True)
def rnd(*k): return (zlib.crc32(repr(k).encode()) % 100003) / 100003.0
def parts(g): return [q for q in getattr(g, "geoms", [g]) if q.geom_type == "Polygon" and not q.is_empty]
def lparts(g): return [q for q in (g if isinstance(g, list) else getattr(g, "geoms", [g])) if q.geom_type == "LineString" and q.length > 0]
cell = lambda x, z: (int(math.floor(x / CELL)), int(math.floor(z / CELL))); ck = lambda c: "%d_%d" % c
CAR = json.load(gzip.open(R + "/data/src/faca_cartografia.json.gz", "rt")); LA, LO = 4.8137, -74.3545; TH, SC, X0, Z0 = math.radians(49.71033691), 1.00070165, 467.9552487, -426.38851242; c_, s_ = math.cos(TH), math.sin(TH)
def w(p): e, n = (p[0] - LO) * 110934.0, (p[1] - LA) * 110582.0; return (SC * (e * c_ + n * s_) + X0, SC * (e * s_ - n * c_) + Z0)
S, LAY, G, ub, park, church, PED, WX, roads = (D[k] for k in ("S", "LAY", "G", "ub", "park", "church", "PED", "WX", "roads")); T = STRtree(G); W = collections.defaultdict(lambda: collections.defaultdict(list)); shapely.prepare(S); shapely.prepare(ub)
class Tiles: # la geometría de toda la ciudad partida en baldosas de 48 m
    def __init__(s, g, m=14.0):
        s.t = {}; s.m = m; src = STRtree(p := []) if False else None; ps = [q for q in getattr(g, "geoms", [g])]; tr = STRtree(ps)
        for i in range(int(WX[0] // 48) - 1, int(WX[2] // 48) + 2):
            for j in range(int(WX[1] // 48) - 1, int(WX[3] // 48) + 2):
                b = box(i * 48 - m, j * 48 - m, i * 48 + 48 + m, j * 48 + 48 + m); k = tr.query(b)
                if len(k): q = unary_union([shapely.clip_by_rect(ps[n], *b.bounds) for n in k]); shapely.prepare(q); s.t[(i, j)] = q
        s.e = Polygon()
    def at(s, x, z): return s.t.get((int(x // 48), int(z // 48)), s.e)
    def has(s, x, z): return s.at(x, z).contains(Point(x, z))
RELAY = box(-80, -262, -46, -220); C = lambda v: int(round(v * 100))
atrio = church.buffer(9, join_style=2).difference(S).difference(ub); LAY["walk"] = LAY["walk"].union(atrio).buffer(0); LAY["grass"] = LAY["grass"].difference(atrio); LAY["patio"] = LAY["patio"].difference(atrio)
tS, tB, tE = Tiles(S), Tiles(ub, 60.0), Tiles(S.boundary); say('baldosas')
def near_s(p): q = tS.at(p.x, p.y); return nearest_points(p, q)[1] if not q.is_empty else Point(p.x + 9, p.y)
# --- postes oficiales y tendido
PO = [w((x["g"]["x"], x["g"]["y"])) for x in CAR["4"]]; PO = [p for p in PO if WX[0] < p[0] < WX[2] and WX[1] < p[1] < WX[3] and not RELAY.contains(Point(p))]; pp = []
for p in PO:
    q = Point(p)
    if tB.has(q.x, q.y) or park.buffer(-1).contains(q) or church.buffer(2).contains(q) or (abs(p[0]) < 1.8 and -640 < p[1] < 330): continue
    if tS.has(q.x, q.y): # el punto cae en la calzada: se corre al borde
        b = nearest_points(q, tE.at(q.x, q.y))[1]; d = b.distance(q)
        if d > 2.5: continue
        k = (d + .45) / max(d, .01); q = Point(p[0] + (b.x - p[0]) * k, p[1] + (b.y - p[1]) * k)
    if any(math.dist((q.x, q.y), o) < 5 for o in pp[-60:]): continue
    pp.append((q.x, q.y))
A = np.array(pp); from scipy.spatial import cKDTree; K = cKDTree(A); lamp = np.zeros(len(A), bool); links = set(); dirs = []
for i, p in enumerate(A):
    q = near_s(Point(p)); d = np.array([q.x - p[0], q.y - p[1]]); L = np.hypot(*d); dirs.append((d / L if L > .05 else np.array([1.0, 0.0]), L))
    if L < 6 and not any(lamp[j] for j in K.query_ball_point(p, 23)): lamp[i] = True
    c = [j for j in K.query(p, 14, distance_upper_bound=52)[1] if j != i and j < len(A) and math.dist(A[j], p) > 7]; ok = [j for j in c if tB.at(*((p + A[j]) / 2)).intersection(LineString([p, A[j]])).length < 1.5]
    if ok:
        a = ok[0]; u = (A[a] - p) / math.dist(A[a], p); links.add((min(i, a), max(i, a))); bb = [j for j in ok[1:] if np.dot((A[j] - p) / math.dist(A[j], p), u) < -.35]
        if bb: links.add((min(i, bb[0]), max(i, bb[0])))
lk = collections.defaultdict(list)
for a, b in links: lk[a].append(b)
for i, p in enumerate(A): W[cell(*p)]["p"].append([C(p[0]), C(p[1]), round(float(dirs[i][0][0]), 2), round(float(dirs[i][0][1]), 2), int(lamp[i]), [[C(A[j][0]), C(A[j][1])] for j in lk[i]]])
say("postes", len(A), "luminarias", int(lamp.sum()), "tramos de cable", len(links))
for x in CAR["3"]: p = w((x["g"]["x"], x["g"]["y"])); W[cell(*p)]["m"].append([C(p[0]), C(p[1]), int(tS.has(*p))])
# --- muros y cercas
PORTON = box(-17.5, -241, -10.5, -227) # entrada al patio del repetidor: el juego necesita un acceso desde la avenida
nw = 0; ubb = ub.buffer(.35, quad_segs=1); tU = Tiles(unary_union([ubb, S.buffer(.2, quad_segs=1), park.buffer(3), church.buffer(3), RELAY]), 60.0)
for k, t in (("11", "w"), ("10", "f")):
    for x in CAR[k]:
        for q in x["g"]["paths"]:
            if len(q) < 2: continue
            g = LineString([w(p) for p in q]).simplify(.25); g = unary_union([l.difference(tU.at(l.centroid.x, l.centroid.y)) for d in np.arange(0, g.length, 40.0) for l in [substring(g, d, min(g.length, d + 40.0))] if l.length > 0])
            for l in lparts(g):
                c = list(l.coords)
                for a, b in zip(c, c[1:]):
                    L = math.dist(a, b); n = max(1, int(math.ceil(L / 40)))
                    if L < 1.0: continue
                    for i in range(n):
                        u = [a[j] + (b[j] - a[j]) * i / n for j in (0, 1)]; v = [a[j] + (b[j] - a[j]) * (i + 1) / n for j in (0, 1)]
                        for q in lparts(LineString([u, v]).difference(PORTON)): m = q.interpolate(.5, normalized=True); g = q.coords; W[cell(m.x, m.y)][t].append([C(g[0][0]), C(g[0][1]), C(g[-1][0]), C(g[-1][1])]) if q.length > .4 else None; nw += 1
say("tramos de muro y cerca", nw)
# --- árboles: copas fotografiadas
nt = 0; rs = np.random.RandomState(5); sb = unary_union([S, ub, park, church.buffer(3), RELAY]).buffer(.4, quad_segs=1); tT = Tiles(sb, 2.0)
def tree(x, z, h):
    global nt
    if tT.has(x, z): return
    W[cell(x, z)]["t"].append([C(x), C(z), int(h * 10)]); nt += 1
for x in CAR["18"]:
    g = Polygon([w(p) for p in x["g"]["rings"][0]]).buffer(0); a = g.area
    if a < 3: continue
    if a < 130: c = g.representative_point() if not g.contains(g.centroid) else g.centroid; tree(c.x, c.y, min(11, 2.2 + 1.05 * math.sqrt(a)))
    else:
        b = g.bounds; sp = 7.5 if a < 6000 else (11 if a < 40000 else 21); shapely.prepare(g)
        for i in np.arange(b[0], b[2], sp):
            for j in np.arange(b[1], b[3], sp):
                p = Point(i + rs.uniform(0, sp * .8), j + rs.uniform(0, sp * .8))
                if g.contains(p): tree(p.x, p.y, rs.uniform(5.5, 11))
say("árboles", nt)
# --- placas, carros y ejes pintados
car = [r for r in roads if r["k"] not in ("footway", "path", "cycleway", "track", "pedestrian")]; named = [r for r in car if r["n"] and r["k"] != "service"]; NT = STRtree([r["g"] for r in named]); seen = []; np_ = 0; X = []
for i, r in enumerate(named):
    for j in NT.query(r["g"]):
        o = named[j]
        if j <= i or o["n"] == r["n"] or not o["g"].intersects(r["g"]): continue
        q = o["g"].intersection(r["g"]).representative_point()
        if any(math.dist(q.coords[0], s) < 9 for s in seen): continue
        seen.append(q.coords[0]); ta, tb = [np.subtract(l.interpolate(min(l.length, l.project(q) + 2)).coords[0], l.interpolate(max(0, l.project(q) - 2)).coords[0]) for l in (r["g"], o["g"])]; ta = ta / np.hypot(*ta); tb = tb / np.hypot(*tb); k = 0; X.append(q.coords[0])
        for sx, sz in ((1, 1), (-1, -1), (1, -1), (-1, 1)):
            for ex in (0, .8, 1.6):
                p = np.array(q.coords[0]) + ta * sx * (o["w"] / 2 + 1.5 + ex) + tb * sz * (r["w"] / 2 + 1.5 + ex)
                if k < 2 and not tS.has(*p) and not tB.at(*p).dwithin(Point(p), .3): W[cell(*p)]["n"].append([C(p[0]), C(p[1]), round(float(ta[0]), 3), round(float(ta[1]), 3), r["n"], round(float(tb[0]), 3), round(float(tb[1]), 3), o["n"]]); k += 1; np_ += 1; break
XK = cKDTree(np.array(X)); npk = 0; PT = cKDTree(A)
for r in car:
    l = r["g"]; L = l.length
    if r["w"] < 6.0 or L < 30: continue
    for side in (1, -1):
        d = 9.0
        while d < L - 9:
            d += 5.4; q = l.interpolate(d); u = l.interpolate(d + .5); t = np.array([u.x - q.x, u.y - q.y]); h = np.hypot(*t)
            if h < .1 or rnd("c", round(q.x), round(q.y), side) > .20: continue
            t /= h; n = np.array([-t[1], t[0]]) * side; ray = LineString([(q.x, q.y), (q.x + n[0] * 9, q.y + n[1] * 9)]).intersection(tE.at(q.x, q.y))
            if ray.is_empty: continue
            e = Point(q.x, q.y).distance(ray)
            if e < 3.2: continue
            p = np.array([q.x, q.y]) + n * (e - 1.12)
            if XK.query(p)[0] < 13 or abs(p[0]) < 13 and -640 < p[1] < 330 or not all(tS.has(*(p + t * a + n * b)) for a in (-2.4, 2.4) for b in (-.9, .9)): continue
            W[cell(*p)]["c"].append([C(p[0]), C(p[1]), round(math.atan2(-t[0] * side, -t[1] * side), 3)]); npk += 1; d += 1.5
    if r["k"] in ("primary", "secondary", "tertiary") and not (abs(l.centroid.x) < 14 and -640 < l.centroid.y < 330):
        for d in np.arange(3, L - 4, 7.0):
            a, b = l.interpolate(d), l.interpolate(d + 3.0); k = rnd; 
            if tS.has(a.x, a.y) and tS.has(b.x, b.y) and XK.query([a.x, a.y])[0] > 9: W[cell(a.x, a.y)]["d"].append([C(a.x), C(a.y), C(b.x), C(b.y)])
say("placas", np_, "carros parqueados", npk)
# --- calle vivida: remiendos y huecos en la calzada, bolsas junto al poste, ventas en andenes anchos
nh = ng = nv_ = 0
for r in car:
    l = r["g"]; k = 2 if r["k"] in ("primary", "secondary") else 1
    for d in np.arange(6, l.length - 6, 9.0):
        q = l.interpolate(d); a = rnd("h", round(q.x), round(q.y))
        if a > .34 * (1 if k == 1 else .5): continue
        u = l.interpolate(d + .5); t = np.array([u.x - q.x, u.y - q.y]) * 2; e = (rnd("i", round(q.x), round(q.y)) - .5) * r["w"] * .62; p = np.array([q.x - t[1] * e, q.y + t[0] * e]); rr = .35 + 1.0 * rnd("r", round(p[0]), round(p[1]))
        if tE.at(*p).distance(Point(p)) > rr + .3 and tS.has(*p) and not (abs(p[0]) < 12 and -640 < p[1] < 330): W[cell(*p)]["h"].append([C(p[0]), C(p[1]), C(rr), round(math.atan2(t[1], t[0]), 2), 0 if a < .07 else 1]); nh += 1
for i, p in enumerate(A):
    if rnd("g", i) < .16 and dirs[i][1] < 3: q = p + np.array([-dirs[i][0][1], dirs[i][0][0]]) * .75; W[cell(*q)]["g"].append([C(q[0]), C(q[1])]); ng += 1
for r in car:
    l = r["g"]; c = l.centroid
    if r["w"] < 6 and c.distance(park) > 420 or r["k"] == "service": continue
    for d in np.arange(14, l.length - 12, 21.0):
        q = l.interpolate(d); dp = q.distance(park)
        if rnd("v", round(q.x), round(q.y)) > (.42 if dp < 260 else (.16 if dp < 520 else .05)): continue
        u = l.interpolate(d + .5); t = np.array([u.x - q.x, u.y - q.y]) * 2; sd = 1 if rnd("s", round(q.x)) < .5 else -1; n = np.array([-t[1], t[0]]) * sd; ry = LineString([(q.x, q.y), tuple(np.array([q.x, q.y]) + n * 11)]).intersection(tE.at(q.x, q.y))
        if ry.is_empty: continue
        p = np.array([q.x, q.y]) + n * (Point(q.x, q.y).distance(ry) + .62)
        if tS.has(*p) or tB.at(*p).dwithin(Point(p), 1.35) or PT.query(p)[0] < 2.2: continue
        W[cell(*p)]["v"].append([C(p[0]), C(p[1]), round(math.atan2(n[0], n[1]), 3), int(rnd("k", round(p[0]), round(p[1])) * 4)]); nv_ += 1
say("remiendos y huecos", nh, "bolsas", ng, "ventas", nv_)
# --- recorridos peatonales sobre el andén
nwk = 0
for r in car:
    l = r["g"]
    if l.length < 20: continue
    for side in (1, -1):
        run = []
        def flush():
            global nwk
            if len(run) >= 4: m = run[len(run) // 2]; W[cell(*m)]["a"].append([C(v) for q in LineString(run).simplify(.3).coords for v in q]); nwk += 1
            run.clear()
        for d in np.arange(3, l.length - 2, 5.0):
            q = l.interpolate(d); u = l.interpolate(d + .5); t = np.array([u.x - q.x, u.y - q.y]); h = np.hypot(*t)
            if h < .1: flush(); continue
            n = np.array([-t[1], t[0]]) / h * side; ry = LineString([(q.x, q.y), (q.x + n[0] * 11, q.y + n[1] * 11)]).intersection(tE.at(q.x, q.y))
            if ry.is_empty: flush(); continue
            p = np.array([q.x, q.y]) + n * (Point(q.x, q.y).distance(ry) + 1.15)
            if tS.has(*p) or tB.at(*p).dwithin(Point(p), .45): flush(); continue
            if run and math.dist(run[-1], p) > 8.5: flush()
            run.append((float(p[0]), float(p[1])))
            if len(run) > 14: flush()
        flush()
say("recorridos peatonales", nwk)
# --- carrilera
def shift(x, z): # los dos ramales frente a la estación pasan por detrás del edificio, no por dentro
    if -30 < x < -8 and -200 < z < 12: k = 1.0 if z < -72 else max(0.0, (12 - z) / 84.0); return x - 10.5 * k * k * (3 - 2 * k)
    return x
RL = []
for l in D["rail"]:
    pts = [l.interpolate(d).coords[0] for d in np.arange(0, l.length, 4.0)] + [l.coords[-1]]; g = LineString([(shift(*p), p[1]) for p in pts]).simplify(.05); g = g.intersection(box(*WX)).difference(RELAY.buffer(1)); g = shapely.line_merge(unary_union([k.difference(tB.at(k.centroid.x, k.centroid.y).buffer(1.2, quad_segs=1)) for h in lparts(g) for d in np.arange(0, h.length, 40.0) for k in [substring(h, d, min(h.length, d + 40.0))] if k.length > 0]))
    for q in lparts(g):
        if q.length < 5: continue
        for d in np.arange(0, q.length, 24.0):
            s = substring(q, d, min(q.length, d + 24.0)); c = s.interpolate(.5, normalized=True); xing = [[round(max(0, a), 2), round(b, 2)] for a, b in ((min(s.project(Point(i.coords[0])), s.project(Point(i.coords[-1]))), max(s.project(Point(i.coords[0])), s.project(Point(i.coords[-1])))) for i in lparts(s.intersection(tS.at(c.x, c.y))))]; W[cell(c.x, c.y)]["r"].append([[C(v) for p in s.coords for v in p], xing])
        RL.append([[round(v, 1) for v in p] for p in q.simplify(.5).coords])
say("tramos de carrilera", sum(len(v["r"]) for v in W.values()))
# --- bordillos
for q in parts(S):
    for ring in [q.exterior] + list(q.interiors):
        c = list(ring.simplify(.06).coords)
        for a, b in zip(c, c[1:]):
            L = math.dist(a, b); n = max(1, int(math.ceil(L / 30)))
            for i in range(n): u = [a[j] + (b[j] - a[j]) * i / n for j in (0, 1)]; v = [a[j] + (b[j] - a[j]) * (i + 1) / n for j in (0, 1)]; m = Point((u[0] + v[0]) / 2, (u[1] + v[1]) / 2); W[cell(m.x, m.y)]["k"].append([C(u[0]), C(u[1]), C(v[0]), C(v[1])])
for c, l in D["recs"].items(): W[c]["b"] = l
idx = {}; off = 0; f = open(R + "/data/faca/cells.bin", "wb")
for c in sorted(W): raw = json.dumps(W[c], ensure_ascii=False, separators=(",", ":")).encode(); z = zlib.compress(raw, 9); f.write(z); idx[ck(c)] = [off, len(z), len(raw)]; off += len(z)
f.close(); say("sectores", len(idx), off // 1024, "KB")
# --- suelos (siempre visibles): triángulos por supersector y material
gi = {}; off = 0; f = open(R + "/data/faca/ground.bin", "wb"); ntr = 0; Y = {"walk": .16, "floor": .165, "patio": .15, "conc": .16, "grass": .14, "water": .04}
for i in range(int(WX[0] // SUP), int(WX[2] // SUP) + 1):
    for j in range(int(WX[1] // SUP), int(WX[3] // SUP) + 1):
        b = box(i * SUP, j * SUP, (i + 1) * SUP, (j + 1) * SUP); e = {}
        for k, g in LAY.items():
            q = shapely.set_precision(g.intersection(b), .01); tri = []
            for p in parts(q):
                for t in shapely.constrained_delaunay_triangles(p).geoms:
                    c = list(t.exterior.coords)[:3]
                    if (c[1][0] - c[0][0]) * (c[2][1] - c[0][1]) - (c[1][1] - c[0][1]) * (c[2][0] - c[0][0]) < 0: c = [c[0], c[2], c[1]]
                    tri += [(x, Y[k], z) for x, z in c]
            if not tri: continue
            v = np.array(tri, np.float32); u = (v[:, [0, 2]] * .25).astype(np.float32); raw = v.tobytes() + u.tobytes(); z = zlib.compress(raw, 6); f.write(z); e[k] = [off, len(z), len(v)]; off += len(z); ntr += len(v) // 3
        if e: gi["%d_%d" % (i, j)] = e
f.close(); say("suelo", ntr, "triángulos", off // 1024, "KB")
# --- volúmenes lejanos
fi = {}; off = 0; f = open(R + "/data/faca/far.bin", "wb"); nv = 0
PAINT = ["f1ead8", "e9d9b6", "d9e2dc", "efc9a4", "c9d6e2", "f4f1ea", "e3b98a", "d8cfc0", "b9cfc0", "efe0c4"]; col = lambda h: [int(h[i:i + 2], 16) for i in (0, 2, 4)]
for c, l in D["far"].items():
    V, N, U, K, I = [], [], [], [], []
    def quad(p, n, u, k): b = len(V); V.extend(p); N.extend([n] * 4); U.extend(u); K.extend([k] * 4); I.extend([b, b + 1, b + 2, b, b + 2, b + 3])
    for ring, fl, st, wk, tn, rf, e, *_ in l:
        h = (3.3 + 2.75 * (fl - 1)) if st != 5 else 2.7; m = {0: 0, 1: 0, 2: 1, 3: 2}[wk]; tc = col("f6f1e4") if st == 3 else (col(PAINT[tn]) if wk == 0 else [min(255, int(255 * (.82 + .02 * tn)))] * 3); seed = int(rnd("s", round(ring[0][0]), round(ring[0][1])) * 7); top = h + .16
        for i, k in enumerate(e):
            if k == 0: continue
            a, d = ring[i], ring[(i + 1) % len(ring)]; L = math.dist(a, d)
            if L < .3: continue
            n = ((d[1] - a[1]) / L, 0, -(d[0] - a[0]) / L); mm = m if k == 2 else (2 if wk == 3 else (1 if wk == 2 else m)); wn = 1 if k == 2 else 0; hw_ = top + (.75 if rf == 0 else 0)
            quad([(d[0], hw_, d[1]), (a[0], hw_, a[1]), (a[0], .1, a[1]), (d[0], .1, d[1])], n, [(0, hw_ - .16), (L, hw_ - .16), (L, 0), (0, 0)], tc + [mm * 32 + wn * 16 + seed])
        rm = {0: 5, 1: 3, 2: 4}[rf]
        if rf and len(ring) == 4 and st != 5: # dos aguas, igual que el modelo cercano
            v = [np.array(p) for p in ring]; fr = next((i for i, k in enumerate(e) if k == 2), 0); v = v[fr:] + v[:fr]
            if np.hypot(*(v[1] - v[2])) > 20: v = v[1:] + v[:1]
            m0, m1 = (v[1] + v[2]) / 2, (v[0] + v[3]) / 2; hf = max(1.0, np.hypot(*(v[1] - v[2])) / 2); ap = min(hf * .36, 3.4)
            for a, b, r0, r1 in ((v[0], v[1], m0, m1), (v[2], v[3], m1, m0)):
                P3 = [(r1[0], top + ap, r1[1]), (r0[0], top + ap, r0[1]), (b[0], top, b[1]), (a[0], top, a[1])]; n = np.cross(np.subtract(P3[3], P3[0]), np.subtract(P3[1], P3[0])); n = n / (np.linalg.norm(n) + 1e-9)
                if n[1] < 0: P3 = [P3[1], P3[0], P3[3], P3[2]]; n = -n
                L = np.hypot(*(r1 - r0)); quad(P3, tuple(n), [(0, 0), (L, 0), (L, hf), (0, hf)], [255, 255, 255, rm * 32 + seed])
            for a, r, b in ((v[1], m0, v[2]), (v[3], m1, v[0])):
                n = np.array([b[1] - a[1], -(b[0] - a[0])]); n = n / (np.hypot(*n) + 1e-9); b0 = len(V); V.extend([(b[0], top, b[1]), (r[0], top + ap, r[1]), (a[0], top, a[1])]); N.extend([(n[0], 0, n[1])] * 3); U.extend([(0, 0), (hf, ap), (2 * hf, 0)]); K.extend([tc + [m * 32 + seed]] * 3); I.extend([b0, b0 + 1, b0 + 2])
        else:
            for t in shapely.constrained_delaunay_triangles(Polygon(ring)).geoms:
                q = list(t.exterior.coords)[:3]
                if (q[1][0] - q[0][0]) * (q[2][1] - q[0][1]) - (q[1][1] - q[0][1]) * (q[2][0] - q[0][0]) < 0: q = [q[0], q[2], q[1]]
                b0 = len(V); V.extend([(x, top, z) for x, z in q]); N.extend([(0, 1, 0)] * 3); U.extend(q); K.extend([[255, 255, 255, rm * 32 + seed]] * 3); I.extend([b0, b0 + 1, b0 + 2])
    for t in W[c].get("t", []): # copa irregular de baja resolución
        x, z, h = t[0] / 100, t[1] / 100, t[2] / 10; r = h * .34; b0 = len(V); rg = [(0.30, .55), (.55, 1.0), (.80, .8), (1.0, .12)]
        for yy, rr in rg:
            for q in range(6): a = q * math.tau / 6 + yy * 2; k = r * rr * (.8 + .4 * rnd(t[0], q, yy)); V.append((x + math.cos(a) * k, h * yy, z + math.sin(a) * k)); N.append((math.cos(a) * .8, .55, math.sin(a) * .8)); U.append((a, yy * h)); K.append([70 + int(30 * rnd(t[0])), 92 + int(30 * rnd(t[1])), 48, 6 * 32])
        for y_ in range(3):
            for q in range(6): a, b, c1, d = b0 + y_ * 6 + q, b0 + y_ * 6 + (q + 1) % 6, b0 + (y_ + 1) * 6 + (q + 1) % 6, b0 + (y_ + 1) * 6 + q; I.extend([a, b, c1, a, c1, d])
    if not I: continue
    raw = np.array(V, np.float32).tobytes() + np.array(N, np.float32).tobytes() + np.array(U, np.float32).tobytes() + np.array(K, np.uint8).tobytes() + np.array(I, np.int32).tobytes(); z = zlib.compress(raw, 6); f.write(z); fi[ck(c)] = [off, len(z), len(V), len(I)]; off += len(z); nv += len(V)
f.close(); say("lejano", nv, "vértices", off // 1024, "KB")
# --- red vial para tráfico, rutas y mapa
nodes = []; nid = {}; ed = []
def node(p):
    k = (round(p[0] / 1.2), round(p[1] / 1.2))
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            if (k[0] + a, k[1] + b) in nid: return nid[(k[0] + a, k[1] + b)]
    nid[k] = len(nodes); nodes.append([round(p[0], 1), round(p[1], 1)]); return nid[k]
cnt = collections.Counter(tuple(np.round(p, 1)) for r in roads for p in r["g"].coords)
for r in roads:
    c = list(r["g"].coords); a = 0
    for i in range(1, len(c)):
        if i == len(c) - 1 or cnt[tuple(np.round(c[i], 1))] > 1:
            pl = c[a:i + 1]; u, v = node(pl[0]), node(pl[-1]); a = i
            if u != v: ed.append([u, v, int(r["o"]), round(r["w"], 1), {"primary": 3, "secondary": 2, "tertiary": 2, "primary_link": 2, "secondary_link": 2, "residential": 1, "unclassified": 1, "service": 0}.get(r["k"], -1), r["n"], [[round(x, 1), round(z, 1)] for x, z in pl]])
import sys; sys.path.insert(0, R + "/tools"); import roads_fix; ed = roads_fix.fix(nodes, ed, S, tS, ub)
O = json.load(open(R + "/data/facatativa.json")); json.dump({k: O[k] for k in ("park", "church", "peds", "crosses")}, open(R + "/data/facatativa.json", "w"), separators=(",", ":"))
json.dump(dict(source="Construcciones: Agencia Catastral de Cundinamarca. Cartografía 1:1.000: IGAC y ACC. Nombres y sentidos: © colaboradores de OpenStreetMap, ODbL 1.0.", cell=CELL, sup=SUP, bounds=WX, cells=idx, ground=gi, far=fi, nodes=nodes, edges=ed, rail=RL, labels=D["labels"]), open(R + "/data/faca/city.json", "w"), ensure_ascii=False, separators=(",", ":")); say("red vial", len(nodes), "nodos", len(ed), "tramos")
# --- plano para el mapa del juego
px = 1.0; x0, z0 = -760.0, -2160.0; Wd, Hd = 2900, 5740; im = np.full((Hd, Wd, 3), (24, 19, 12), np.uint8); sh = 4
Tm = lambda q: np.round((np.array([[p[0] - x0, p[1] - z0] for p in q]) * px) * (1 << sh)).astype(np.int32)
def fill(g, c):
    for q in parts(g): cv2.fillPoly(im, [Tm(q.exterior.coords)] + [Tm(i.coords) for i in q.interiors], c, cv2.LINE_AA, sh)
fill(LAY["patio"], (36, 30, 20)); fill(LAY["water"], (96, 66, 30)); fill(S, (62, 52, 40)); fill(unary_union([Polygon([w(p) for p in x["g"]["rings"][0]]).buffer(0) for x in CAR["18"] if len(x["g"]["rings"][0]) > 3]).difference(S), (44, 62, 30)); fill(D["H1"], (66, 86, 40)); fill(park, (64, 88, 42))
for l in D["far"].values():
    for ring, fl, st, *_ in l: cv2.fillPoly(im, [Tm(ring)], (128, 122, 104) if st == 6 else [(76, 68, 54), (88, 80, 64), (104, 95, 77), (124, 114, 94)][min(3, fl - 1)], cv2.LINE_AA, sh)
fill(church, (112, 168, 198))
for q in RL: cv2.polylines(im, [Tm(q)], False, (110, 118, 130), 1, cv2.LINE_AA, sh)
cv2.imwrite(R + "/assets/ui/faca_plan.png", im); say("plano", im.shape, os.path.getsize(R + "/assets/ui/faca_plan.png") // 1024, "KB")
