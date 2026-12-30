#!/usr/bin/env python3
"""Red vial: reconstruye cruces perdidos, centra los ejes entre sardineles oficiales y mide el ancho real de la calzada.
Lo llama build_faca2.py; solo: roads_fix.py (usa /tmp/faca.pkl y data/faca/city.json)."""
import math, json, sys, os, collections, numpy as np, shapely
from shapely.geometry import LineString, Point, box
from shapely.strtree import STRtree

def split_net(nodes, ed):
    """Une extremos sueltos al tramo que tocan y parte los tramos en cada cruce."""
    car = [i for i, e in enumerate(ed) if e[4] >= 0]; G = [LineString(ed[i][6]) for i in car]; T = STRtree(G); cuts = collections.defaultdict(list); snap = 0
    for a, i in enumerate(car):
        g = G[a]
        for end in (0, -1):
            P = Point(g.coords[end])
            for b in T.query(P.buffer(3.2)):
                if b == a: continue
                h = G[b]; d = h.project(P); q = h.interpolate(d)
                if q.distance(P) < 3.2 and 2.0 < d < h.length - 2.0: cuts[b].append((d, ed[i][0 if end == 0 else 1])); snap += 1
        for b in T.query(g):
            if b <= a: continue
            x = g.intersection(G[b])
            for p in getattr(x, "geoms", [x]):
                if p.geom_type != "Point": continue
                da, db = g.project(p), G[b].project(p)
                if min(da, g.length - da) < 3.5 or min(db, G[b].length - db) < 3.5: continue
                nodes.append([round(p.x, 1), round(p.y, 1)]); n = len(nodes) - 1; cuts[a].append((da, n)); cuts[b].append((db, n)); snap += 1
    out = [e for i, e in enumerate(ed) if e[4] < 0]
    for a, i in enumerate(car):
        e = ed[i]; g = G[a]; cs = sorted(cuts.get(a, [])); prev, pn = 0.0, e[0]; seq = []
        for d, n in cs + [(g.length, e[1])]:
            if n == pn: continue
            if d - prev < .6 and seq: continue
            seq.append((prev, pn, d, n)); prev, pn = d, n
        for d0, n0, d1, n1 in seq:
            pts = [nodes[n0]] + [list(c) for c in g.coords if d0 + .5 < g.project(Point(c)) < d1 - .5] + [nodes[n1]]; out.append([n0, n1, e[2], e[3], e[4], e[5], [[round(x, 1), round(z, 1)] for x, z in pts]])
    return out, snap

def centre(nodes, ed, S, tiles):
    """Corre cada eje al centro de su calzada. S = superficie de calzada."""
    car = [i for i, e in enumerate(ed) if e[4] >= 0]; G = [LineString(ed[i][6]) for i in car]; T = STRtree(G); prof = {}; before = []; after = []
    for a, i in enumerate(car):
        e = ed[i]; g = G[a]; L = g.length; n = max(1, int(L // 9)); ds = [L * (k + .5) / n for k in range(n)] if L < 20 else list(np.linspace(6, L - 6, max(2, int(L // 9)))); sh = []; wd = []
        for d in ds:
            q = g.interpolate(d); t = np.array(g.interpolate(min(L, d + .7)).coords[0]) - np.array(g.interpolate(max(0, d - .7)).coords[0]); t /= max(1e-6, np.hypot(*t)); nn = np.array([-t[1], t[0]]); 
            if abs(q.x) < 14 and -645 < q.y < 335: sh.append(0.0); continue
            ln = LineString([(q.x - nn[0] * 13, q.y - nn[1] * 13), (q.x + nn[0] * 13, q.y + nn[1] * 13)]); free = ln.intersection(tiles.at(q.x, q.y)); iv = []
            for s in getattr(free, "geoms", [free]):
                if s.is_empty or s.geom_type != "LineString": continue
                u = [(p[0] - q.x) * nn[0] + (p[1] - q.y) * nn[1] for p in s.coords]; lo, hi = min(u), max(u)
                if hi - lo > 2.8 and lo > -12.9 and hi < 12.9: iv.append((0.0 if lo <= 0 <= hi else min(abs(lo), abs(hi)), lo, hi))
            if not iv: continue
            dd, lo, hi = min(iv)
            if dd > 4.0 or hi - lo > 15: continue
            other = False
            for b in T.query(ln):
                if b == a: continue
                x = ln.intersection(G[b])
                for p in getattr(x, "geoms", [x]):
                    if p.geom_type != "Point": continue
                    u = (p.x - q.x) * nn[0] + (p.y - q.y) * nn[1]; db = G[b].project(p); tt = np.array(G[b].interpolate(min(G[b].length, db + .5)).coords[0]) - np.array(G[b].interpolate(max(0, db - .5)).coords[0])
                    if lo - .5 < u < hi + .5 and abs(u) > .8 and abs(np.dot(tt, t)) / max(1e-6, np.hypot(*tt)) > .85: other = True
            if other: sh.append(0.0); continue
            sh.append((lo + hi) / 2); wd.append(hi - lo); before.append(abs((lo + hi) / 2))
        if sh: m = float(np.median(sh)); prof[i] = (ds if len(ds) == len(sh) else None, sh, float(np.clip(m, -4.5, 4.5)))
        if len(wd) >= 1: e[3] = round(float(np.clip(np.median(wd), 3.0, 14.0)), 1)
    inc = collections.defaultdict(list)
    for i in car:
        if i in prof:
            p = ed[i][6]
            for end, nd in ((0, ed[i][0]), (-1, ed[i][1])): a_, b_ = (p[0], p[1]) if end == 0 else (p[-2], p[-1]); t = np.array(b_) - np.array(a_); h = np.hypot(*t); inc[nd].append((np.array([-t[1], t[0]]) / h, prof[i][2])) if h > .1 else None
    mv = {}
    for nd, l in inc.items():
        A = np.array([n for n, _ in l] + [[.12, 0], [0, .12]]); b = np.array([s for _, s in l] + [0, 0]); d = np.linalg.lstsq(A, b, rcond=None)[0]; r = np.hypot(*d); d = d * min(1, 5 / r) if r > 0 else d; mv[nd] = d; nodes[nd] = [round(nodes[nd][0] + d[0], 1), round(nodes[nd][1] + d[1], 1)]
    for e in ed:
        p = [list(q) for q in e[6]]; p[0] = nodes[e[0]]; p[-1] = nodes[e[1]]; e[6] = p
    for a, i in enumerate(car):
        if i not in prof: continue
        ds, sh, m = prof[i]; g = G[a]; e = ed[i]; q = [e[6][0]]; vs = [g.project(Point(c)) for c in list(g.coords)[1:-1]]
        if ds is not None and g.length > 30: vs = sorted(set([round(v, 1) for v in vs] + [round(d, 1) for d in ds[::2]]))
        for v in vs:
            if v < 2.5 or v > g.length - 2.5: continue
            s = m if ds is None else float(np.interp(v, ds, np.convolve(np.pad(np.clip(sh, m - 1.5, m + 1.5), 1, "edge"), [.25, .5, .25], "valid"))); c = g.interpolate(v); t = np.array(g.interpolate(min(g.length, v + .7)).coords[0]) - np.array(g.interpolate(max(0, v - .7)).coords[0]); t /= max(1e-6, np.hypot(*t)); q.append([c.x - t[1] * s, c.y + t[0] * s])
        q.append(e[6][-1]); l = LineString(q).simplify(.18); e[6] = [[round(x, 1), round(z, 1)] for x, z in l.coords]
    return np.array(before)

def report(nodes, ed, tiles, tag):
    car = [e for e in ed if e[4] >= 0]; on = tot = 0
    for e in car:
        g = LineString(e[6])
        for d in np.arange(3, g.length - 3, 6.0): q = g.interpolate(d); tot += 1; on += tiles.at(q.x, q.y).contains(Point(q))
    deg = collections.Counter(n for e in car for n in e[:2]); import networkx as nx; D = nx.DiGraph()
    for e in car:
        if e[4] >= 1: D.add_edge(e[0], e[1]); (D.add_edge(e[1], e[0]) if not e[2] else None)
    c = max(nx.strongly_connected_components(D), key=len); inside = sum(LineString(e[6]).length for e in car if e[4] >= 1 and e[0] in c and e[1] in c); al = sum(LineString(e[6]).length for e in car if e[4] >= 1)
    print("  %s: %d tramos, puntas sueltas %d, ejes sobre calzada %.1f %%, red conducible conectada %.1f %% (%.1f de %.1f km)" % (tag, len(car), sum(v == 1 for v in deg.values()), 100 * on / tot, 100 * inside / al, inside / 1000, al / 1000), flush=True)

def clear(ed, ub, car=False):
    """Quita tramos que atraviesan construcciones: pasajes bajo techo que en el juego son paredes."""
    ps = list(getattr(ub, "geoms", [ub])); T = STRtree(ps); keep = []; out = 0; km = 0
    for e in ed:
        g = LineString(e[6]); L = sum(g.intersection(ps[k]).length for k in T.query(g))
        if (e[4] >= 1) == car and L > (12.0 if car else 1.5): out += 1; km += g.length
        else: keep.append(e)
    print("  tramos que cruzaban construcciones:", out, "(%.1f km)" % (km / 1000), "de vía vehicular:", sum(1 for e in ed if e[4] >= 1) - sum(1 for e in keep if e[4] >= 1)); return keep

def fix(nodes, ed, S, tiles, ub=None):
    report(nodes, ed, tiles, "antes"); ed = clear(ed, ub) if ub is not None else ed; ed, n = split_net(nodes, ed); b = centre(nodes, ed, S, tiles); ed = clear(ed, ub, True) if ub is not None else ed; print("  cruces reconstruidos", n, "| descentrado medio %.2f m, máx %.2f m" % (b.mean(), b.max())); report(nodes, ed, tiles, "después"); return ed

if __name__ == "__main__":
    import re, pickle; R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); src = open(R + "/tools/build_faca2.py").read(); D = pickle.load(open("/tmp/faca.pkl", "rb")); S, WX, G, ub = D["S"], D["WX"], D["G"], D["ub"]; from shapely.geometry import *; from shapely.ops import unary_union
    exec(src[src.index("class Tiles:"):src.index("RELAY = ")]); p = R + "/data/faca/city.json"; c = json.load(open(p)); c["edges"] = fix(c["nodes"], c["edges"], S, Tiles(S), ub); json.dump(c, open(p, "w"), ensure_ascii=False, separators=(",", ":"))
