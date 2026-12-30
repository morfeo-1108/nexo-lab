#!/usr/bin/env python3
"""Arma data/facatativa.json a partir de data/src/facatativa_osm.json (plantas y ejes levantados de OpenStreetMap, ODbL).
Coordenadas: metros; z sigue la Avenida Carrera 1 hacia el sureste, x sale de la avenida hacia el nororiente (centro)."""
import json, math, os, random
from shapely.geometry import Polygon, LineString, MultiLineString, Point, box
from shapely.ops import unary_union
from shapely.geometry.polygon import orient
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); S = json.load(open(R + "/data/src/facatativa_osm.json")); rnd = random.Random(1600)
HW = 11.2; WORLD = box(-62, -432, 292, 246); roads = {k: LineString(v) for k, v in S["roads"].items()}; W = {"Carrera 5": 4.2}
veh = {k: v for k, v in roads.items() if not k.startswith("p:")}; ped = {k[2:]: v for k, v in roads.items() if k.startswith("p:")}
asph = unary_union([v.buffer(W.get(k.split("#")[0], 3.3), join_style=1) for k, v in veh.items()] + [box(-HW, -600, HW, 400)])
asph = asph.buffer(2.2).buffer(-2.2)  # radios de esquina
blocks = [b.simplify(.12) for b in getattr(WORLD.difference(asph), "geoms", [WORLD]) if b.area > 60]
park = Polygon(S["park"]).buffer(3.2, join_style=2).difference(asph); church = Polygon(S["church"]); peds = unary_union([v.buffer(3.6, cap_style=2) for v in ped.values()])
keep = unary_union([park.buffer(.5), church.buffer(1.0), peds.buffer(.3), asph.buffer(1.5), box(-80, -440, 13.8, 260), box(11, -139, 31, -124), *[Polygon(p).buffer(.4) for p, *_ in S["extra"]]])
B = []; taken = None
def add(g, style, fl, name=""):
    g = orient(g.simplify(.35), 1.0); pts = [(round(x, 2), round(z, 2)) for x, z in g.exterior.coords[:-1]]
    if len(pts) > 2: B.append({"p": pts, "s": style, "f": fl, "n": name, "_g": g})
for p, st, fl, nm in S["extra"]: add(Polygon(p), st, fl, nm)
for p in S["buildings"]:
    g = Polygon(p).buffer(0).intersection(WORLD).difference(keep); g = g.buffer(-.7, join_style=2).buffer(.7, join_style=2)
    for q in getattr(g, "geoms", [g]):
        if q.geom_type != "Polygon" or q.area < 22: continue
        q = Polygon(q.exterior); o = q.minimum_rotated_rectangle; q = o if q.area / o.area > .84 else q
        q = q.difference(keep); q = max(getattr(q, "geoms", [q]), key=lambda k: k.area) if not q.is_empty else q
        if q.is_empty or q.area < 22: continue
        for b in B:
            if b["_g"].intersects(q) and b["_g"].intersection(q).area > .5: q = q.difference(b["_g"].buffer(.02))
        q = max(getattr(q, "geoms", [q]), key=lambda k: k.area) if not q.is_empty else q
        if q.geom_type != "Polygon" or q.area < 22: continue
        nm = next((n for n, x, z in S["names"] if q.contains(Point(x, z))), ""); front = q.distance(asph) < 9; near = q.distance(park) < 16
        fl = rnd.choices([1, 2, 3, 4], [.10, .52, .30, .08])[0] if front else rnd.choices([1, 2], [.6, .4])[0]
        st = "rep" if near else ("com" if front else "int")
        if near: fl = 2 if q.area < 700 else 3
        if q.area > 1500: fl = min(fl, 2)
        if nm in ("ALCALDÍA MUNICIPAL",): fl, st = 3, "rep"
        add(q, st, fl, nm)
G = unary_union([b["_g"] for b in B]); noinf = unary_union([park.buffer(4), peds.buffer(1), church.buffer(6), box(-90, -450, 13, 260), box(11, -140.5, 31, -124.5), asph.buffer(1.4)])
for k in blocks: # locales de relleno: en las fotos el frente comercial es continuo
    for q in getattr(k.buffer(-1.9, join_style=2), "geoms", [k.buffer(-1.9, join_style=2)]):
        if q.is_empty or q.area < 400: continue
        ring = list(LineString(q.exterior.coords).simplify(.6).coords); ccw = Polygon(q.exterior).exterior.is_ccw
        for u, v in zip(ring, ring[1:]):
            L = math.dist(u, v); t = ((v[0] - u[0]) / L, (v[1] - u[1]) / L); n = (-t[1], t[0]) if ccw else (t[1], -t[0]); x = 0.0
            while x < L - 3.5:
                w = min(rnd.uniform(5.5, 10.5), L - x); done = False
                for ww in (w, 4.2):
                    c = [(u[0] + t[0] * a + n[0] * d, u[1] + t[1] * a + n[1] * d) for a, d in ((x, 0), (x + ww, 0), (x + ww, 7), (x, 7))]; g = Polygon(c)
                    if x + ww <= L and g.within(WORLD.buffer(-2)) and not g.intersects(noinf) and not g.buffer(-.15).intersects(G): add(g, "com", rnd.choices([1, 2, 3], [.4, .5, .1])[0]); G = G.union(g); x += ww; done = True; break
                if not done: x += 1.0
G = unary_union([b["_g"] for b in B]); open_ = unary_union([asph, park, peds.buffer(1.0)])
for b in B: # caras: 2 = calle, 1 = patio, 0 = medianera
    e = []; P = b["p"]; b["s"] = b["s"]
    others = unary_union([o["_g"] for o in B if o is not b and o["_g"].distance(b["_g"]) < 9])
    for i in range(len(P)):
        a, c = P[i], P[(i + 1) % len(P)]; L = math.dist(a, c)
        if L < .5: e.append(0); continue
        n = ((c[1] - a[1]) / L, -(c[0] - a[0]) / L); t = 0
        hits = 0; blk = 0
        for f in (.2, .5, .8):
            m = (a[0] + (c[0] - a[0]) * f, a[1] + (c[1] - a[1]) * f); ray = LineString([(m[0] + n[0] * .15, m[1] + n[1] * .15), (m[0] + n[0] * 8.5, m[1] + n[1] * 8.5)])
            if ray.intersects(open_) and not ray.intersection(open_).is_empty and not (others.intersects(LineString([ray.coords[0], ray.interpolate(ray.project(ray.intersection(open_).centroid)).coords[0]])) if not others.is_empty else False): hits += 1
            if not others.is_empty and Point(m[0] + n[0] * .6, m[1] + n[1] * .6).within(others): blk += 1
        e.append(2 if hits >= 2 and L > 2.2 else (0 if blk >= 2 else 1))
    b["e"] = e
walls = []; ringskip = unary_union([park.buffer(7), peds.buffer(2.5), church.buffer(16), box(-90, -450, 13, 260), ] + [Point(x, z).buffer(5) for n, x, z in S["names"]])
for k in blocks: # muros de cerramiento donde el plano deja predios sin construir
    inner = k.buffer(-2.0, join_style=2)
    for q in getattr(inner, "geoms", [inner]):
        if q.is_empty or q.area < 200: continue
        r = LineString(q.exterior.coords).difference(G.buffer(4.4)).difference(ringskip).difference(WORLD.exterior.buffer(4))
        for s in getattr(r, "geoms", [r]):
            c = list(s.simplify(.4).coords)
            for u, v in zip(c, c[1:]):
                if math.dist(u, v) > 1.6: walls.append([round(u[0], 2), round(u[1], 2), round(v[0], 2), round(v[1], 2)])
def pl(g): return [[round(x, 2), round(z, 2)] for x, z in orient(g, 1.0).exterior.coords[:-1]]
out = {"source": "© colaboradores de OpenStreetMap, ODbL 1.0. Plantas y ejes levantados del mapa publicado el 30-12-2026; alturas y fachadas son interpretación.", "blocks": [pl(b) for b in blocks], "park": pl(park), "church": pl(church),
 "peds": [[[round(x, 2), round(z, 2)] for x, z in v.coords] for v in ped.values()], "roads": [{"n": k.split("#")[0], "w": W.get(k.split("#")[0], 3.3), "p": [[round(x, 2), round(z, 2)] for x, z in v.coords]} for k, v in veh.items()],
 "buildings": [{k: v for k, v in b.items() if k != "_g"} for b in B], "walls": walls, "crosses": S["crosses"], "loops": S["loops"]}
json.dump(out, open(R + "/data/facatativa.json", "w"), ensure_ascii=False, separators=(",", ":")); from collections import Counter
print(len(B), "edificios", Counter(b["s"] for b in B), "caras a la calle", sum(e == 2 for b in B for e in b["e"]), "muros", len(walls), "manzanas", len(blocks), os.path.getsize(R + "/data/facatativa.json") // 1024, "KB")
