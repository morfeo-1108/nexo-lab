#!/usr/bin/env python3
"""Facatativá completa. Fuentes (data/src/faca_*.json.gz):
  construcciones: Agencia Catastral de Cundinamarca, capa pública cun25269_informacion_construcciones (contorno y pisos)
  cartografia:    IGAC / ACC, cartografía básica 1:1.000 de la cabecera, vuelo 2022 (contornos, bordes de vía, postes, tapas, muros, agua, arbolado)
  nombres:        © colaboradores de OpenStreetMap, ODbL 1.0 (nombres, sentidos, carrilera, lugares)
Escribe data/faca/cells.bin (sectores de 96 m), far.bin (volúmenes lejanos), city.json (vías, nombres, carrilera) y plan.webp.
Coordenadas del juego: metros; z sigue la Avenida Carrera 1 hacia el sureste, x hacia el nororiente."""
import json, gzip, math, os, sys, re, zlib, struct, time, collections, numpy as np, cv2, shapely
from shapely.geometry import *; from shapely.ops import unary_union, polygonize, substring
from shapely import STRtree
from shapely.geometry.polygon import orient
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); SRC = R + "/data/src/"; t0 = time.time()
def say(*a): print("%5.0fs" % (time.time() - t0), *a, flush=True)
def rd(n): return json.load(gzip.open(SRC + n + ".json.gz", "rt"))
CON, CAR, OSM = rd("faca_construcciones"), rd("faca_cartografia"), rd("faca_nombres_osm"); OLD = json.load(open(R + "/data/src/facatativa_osm.json"))
LA, LO = 4.8137, -74.3545; TH, SC, X0, Z0 = math.radians(49.71033691), 1.00070165, 467.9552487, -426.38851242; c_, s_ = math.cos(TH), math.sin(TH); CELL = 96.0
def w(p): e, n = (p[0] - LO) * 110934.0, (p[1] - LA) * 110582.0; return (SC * (e * c_ + n * s_) + X0, SC * (e * s_ - n * c_) + Z0)
def P(g):
    try: q = Polygon([w(p) for p in g[0]], [[w(p) for p in r] for r in g[1:] if len(r) > 3]).buffer(0)
    except Exception: return Polygon()
    return q
def parts(g): return [q for q in getattr(g, "geoms", [g]) if q.geom_type == "Polygon" and not q.is_empty]
def big(g): p = parts(g); return max(p, key=lambda q: q.area) if p else Polygon()
def rnd(*k): return (zlib.crc32(repr(k).encode()) % 100003) / 100003.0
# ---------------------------------------------------------------- OSM → juego
def ow(x, z, o=(154.0, -112.0)): return (x * c_ - z * s_ + o[0], x * s_ + z * c_ + o[1])
def line(v, o): return [ow(v[i] / 10, v[i + 1] / 10, o) for i in range(0, len(v) - 1, 2)]
kerb = [LineString([w(p) for p in q]) for x in CAR["9"] if x["a"]["LVTipo"] in (1, 2) for q in x["g"]["paths"] if len(q) > 1]; kt = STRtree(kerb)
drive = [v for v in OSM["vias"] if v[0] not in ("footway", "path", "cycleway", "track", "pedestrian")]
ref = {k.split("#")[0]: LineString(v) for k, v in OLD["roads"].items() if not k.startswith("p:")}; zone = box(20, -420, 285, 235)
smp = [(ref[v[2]], v[4]) for v in OSM["vias"] if v[2] in ref]
def score(o): # distancia media entre las mismas calles en los dos planos
    d = [min(6.0, r.distance(l.interpolate(k))) for r, v in smp for l in [LineString(line(v, o))] for k in range(2, int(l.length), 12) if zone.contains(l.interpolate(k))]; return sum(d) / max(1, len(d))
best = min((score((154 + a, -112 + b)), a, b) for a in range(-15, 16, 3) for b in range(-15, 16, 3)); best = min((score((154 + best[1] + a / 2, -112 + best[2] + b / 2)), best[1] + a / 2, best[2] + b / 2) for a in range(-6, 7) for b in range(-6, 7)); OO = (154 + best[1], -112 + best[2]); say("OSM ajustado", best)
# ---------------------------------------------------------------- edificios
roofs = [(P(x["g"]["rings"]), x["a"]) for x in CAR["13"]]; roofs = [(g, a) for g, a in roofs if g.area > 4]; rg = [g for g, _ in roofs]; rt = STRtree(rg)
con = []
for i, f, conv, rings in CON:
    g = P(rings).simplify(.12)
    for q in parts(g):
        if q.area < 5: continue
        idx = rt.query(q); cov = sum(rg[k].intersection(q).area for k in idx) / q.area
        con.append((q, int(f or 1), conv, cov))
say("construcciones", len(con), "confirmadas por foto aérea >50%:", sum(c[3] > .5 for c in con)); st = collections.Counter()
con = [c for c in con if (c[3] > (.35 if c[2] else .55)) or not rt.query(c[0], predicate="dwithin", distance=60).size]; say("quedan", len(con))
church = Polygon(OLD["church"]); park = Polygon(OLD["park"]); TALLER = box(15.2, -138.5, 29, -126.5); carve = unary_union([church.buffer(1.2), box(9, -139.2, 29.4, -125.8), box(-82, -266, -44, -218)])
con.sort(key=lambda c: (-c[1], -c[0].area)); gs = [c[0] for c in con]; tr = STRtree(gs); rank = {id(g): i for i, g in enumerate(gs)}; keep = [None] * len(gs); lost = 0
for i, g in enumerate(gs): # sin solapes: manda la construcción más alta
    q = g
    for k in tr.query(g):
        if k < i and keep[k] is not None and keep[k].intersects(q):
            o = q.intersection(keep[k]).area
            if o > .05: q = q.difference(keep[k].buffer(.01))
            if q.is_empty: break
    q = big(q.buffer(-.18, join_style=2).buffer(.18, join_style=2)) if not q.is_empty else q
    if q.is_empty or q.area < 7 or (q.area < .3 * g.area and q.area < 25): lost += 1; continue
    keep[i] = q
B = [(keep[i], con[i][1], con[i][2]) for i in range(len(gs)) if keep[i] is not None]; say("sin solapes", len(B), "absorbidas", lost)
ut = STRtree([b[0] for b in B]); extra = 0
for g, a in roofs: # techos fotografiados que el catastro no tiene
    q = g
    for k in ut.query(g): q = q.difference(B[k][0].buffer(.02)) if B[k][0].intersects(q) else q
    for p in parts(q.buffer(-1.2, join_style=2).buffer(1.2, join_style=2)):
        if p.area > 30: B.append((p.simplify(.2), 1, a["CTipo"] == 2)); extra += 1
say("techos sin registro añadidos", extra)
def unhole(g): # Godot necesita anillos simples: los patios interiores se abren con un corte
    if not g.interiors: return [g]
    hs = [h for h in g.interiors if Polygon(h).area > 6]
    if not hs: return [Polygon(g.exterior)]
    g = Polygon(g.exterior, hs); m = max(hs, key=lambda h: Polygon(h).area).centroid; b = g.bounds; out = []
    cut = (box(b[0] - 1, b[1] - 1, m.x, b[3] + 1), box(m.x, b[1] - 1, b[2] + 1, b[3] + 1)) if b[2] - b[0] > b[3] - b[1] else (box(b[0] - 1, b[1] - 1, b[2] + 1, m.y), box(b[0] - 1, m.y, b[2] + 1, b[3] + 1))
    for k in cut:
        for q in parts(g.intersection(k)): out += unhole(q) if q.area > 7 else []
    return out
nb = []
for g, f, conv in B:
    g = g.difference(carve) if g.intersects(carve) else g
    for q in parts(g):
        if q.area < 7: continue
        for k in unhole(q):
            k = orient(k.simplify(.14), 1.0)
            if k.is_valid and k.area > 7 and len(k.exterior.coords) > 3: nb.append([k, min(f, 12), conv])
B = nb; B.append([orient(TALLER, 1.0), 2, 2]); G = [b[0] for b in B]; T = STRtree(G); say("volúmenes", len(B), "pisos", dict(sorted(collections.Counter(b[1] for b in B).items())))
# ---------------------------------------------------------------- vías
roads = []
for k, wd, nm, one, v in OSM["vias"]:
    l = LineString(line(v, OO)).simplify(.4)
    if l.length > 3: roads.append(dict(k=k, w=max(3.6, wd / 10), n=nm or "", o=one, g=l))
car = [r for r in roads if r["k"] not in ("footway", "path", "cycleway", "track", "pedestrian")]
faces = list(polygonize(unary_union(kerb))); cl = STRtree([r["g"] for r in car if r["k"] != "service"]); cg = [r["g"] for r in car if r["k"] != "service"]
def street_face(f): return sum(cg[k].intersection(f).length for k in cl.query(f)) * 5.5 > .45 * f.area
pads = [f for f in faces if not street_face(f)]; PAD = unary_union(pads).buffer(0); ub = unary_union([g.buffer(.02) for g in G]).buffer(0); say("manzanas con borde oficial", len(pads), "caras de calle", len(faces) - len(pads))
AVE = box(-11.4, -640, 11.2, 330); via = unary_union([r["g"].buffer(r["w"] / 2 + .7) for r in car]); gap = PAD.buffer(7.2, quad_segs=2).buffer(-7.2, quad_segs=2).difference(PAD); gap = gap.buffer(-1.3, quad_segs=2).buffer(1.3, quad_segs=2)
rail = [LineString(line(v, OO)) for v in OSM["rieles"]]; RAIL = unary_union([r.buffer(2.6, cap_style=2) for r in rail])
S = unary_union([via.difference(PAD), gap.intersection(via.buffer(7)), AVE.difference(PAD)]).difference(ub.buffer(.9, quad_segs=1, join_style=2)); peds = [LineString(OLD["roads"][k]) for k in OLD["roads"] if k.startswith("p:")]; PED = unary_union([p.buffer(3.6, cap_style=2) for p in peds]); S = S.difference(PED).difference(park.buffer(2.6, join_style=2)).buffer(.6, quad_segs=2).buffer(-1.2, quad_segs=2).buffer(.6, quad_segs=2)
SUR = gap.difference(via.buffer(16)).intersection(box(-900, 1250, 800, 3800)); us = ub.intersection(box(-900, 1250, 800, 3800)); g2 = us.buffer(8, quad_segs=1).buffer(-8, quad_segs=1).difference(us.buffer(1.7, quad_segs=1)).difference(PAD).difference(via.buffer(20)).buffer(-2.3, quad_segs=1).buffer(2.3, quad_segs=1); SUR = unary_union([p for p in parts(SUR) if p.area > 120] + [p for p in parts(g2) if p.area > 260 and p.length ** 2 / p.area > 34]); S = unary_union([S, SUR.difference(ub.buffer(.9, quad_segs=1, join_style=2))]).buffer(.4, quad_segs=2).buffer(-.4, quad_segs=2)
S = unary_union([p for p in parts(S) if p.area > 60]).simplify(.08); say("calzada m2", round(S.area))
hull = ub.buffer(11, quad_segs=1).buffer(-9, quad_segs=1); near = S.buffer(3.4, quad_segs=2); WX = (-1000.0, -2500.0, 2500.0, 3900.0); world = box(*WX)
walk = near.intersection(hull.buffer(6, quad_segs=1)).difference(S); hard = [(P(x["g"]["rings"]), x["a"]["ZDTipo"]) for x in CAR["14"]]; H1 = unary_union([g for g, t in hard if t == 1 and g.area > 20]); H3 = unary_union([g for g, t in hard if t != 1 and g.area > 8]); H1 = H1.difference(S).buffer(0); H3 = H3.difference(S).difference(H1).buffer(0); water = unary_union([P(x["g"]["rings"]) for k in ("15", "16") for x in CAR[k]]).difference(S).buffer(0)
flat = unary_union([S, H1, H3, water]); walk = walk.difference(flat).buffer(0); yard = hull.difference(flat).difference(walk).difference(RAIL.buffer(3)).buffer(0); stream = unary_union([LineString([w(p) for p in q]).buffer(1.3) for x in CAR["12"] for q in x["g"]["paths"] if len(q) > 1]).difference(unary_union([S, ub.buffer(1)])).buffer(0); water = unary_union([water, stream]).difference(S).difference(ub).buffer(0); yard = yard.difference(water); walk = walk.difference(water)
rest = world.difference(unary_union([flat, walk, yard, water])).buffer(0); LAY = {"walk": walk, "floor": H1, "patio": yard, "conc": H3, "grass": rest, "water": water}; say("suelos", {k: round(v.area) for k, v in LAY.items()})
# ---------------------------------------------------------------- caras y estilo
SP = shapely.prepared.prep(S) if hasattr(shapely, "prepared") else None; from shapely.prepared import prep; pS = prep(unary_union([S, park, PED])); openA = unary_union([S, park, PED]); cell = lambda x, z: (int(math.floor(x / CELL)), int(math.floor(z / CELL)))
sc = {} # calzada por celda para medir distancias rápido
for i in range(cell(WX[0], 0)[0], cell(WX[2], 0)[0] + 1):
    for j in range(cell(0, WX[1])[1], cell(0, WX[3])[1] + 1):
        b = box(i * CELL - 20, j * CELL - 20, (i + 1) * CELL + 20, (j + 1) * CELL + 20)
        if pS.intersects(b): q = openA.intersection(b); shapely.prepare(q); sc[(i, j)] = q
plaza = park.centroid; av = LineString([(0, -640), (0, 330)]); main = unary_union([r["g"] for r in car if r["k"] in ("primary", "secondary", "tertiary")])
PUB = re.compile(r"Alcald|Casa de la Cultura|Teatro|Hospital|Estaci.n de Polic|Bomberos|Biblioteca|Colegio|Instituci|Instituto|Iglesia|Coliseo|Juzgado|Palacio|Secretar|Comisar|Fiscal|Centro de Salud|CAI|Escuela|Centro Educativo|Taller Ferrocarril|Harinera|Universidad de Cundinamarca|Notar|Estaci.n F", re.I)
SHORT = [(r"Alcald", "ALCALDÍA MUNICIPAL"), (r"Casa de la Cultura", "CASA DE LA CULTURA"), (r"Taller Ferrocarril", "ANTIGUO TALLER DEL FERROCARRIL"), (r"Monumento|Estaci.n F", "ESTACIÓN DE FACATATIVÁ"), (r"Hospital", "HOSPITAL DE SAN RAFAEL"), (r"Polic", "ESTACIÓN DE POLICÍA"), (r"Harinera", "ANTIGUA HARINERA")]
names = {}; labels = []
for n, x, z in OSM["lugares"]:
    p = Point(ow(x, z, OO)); lab = next((s for r, s in SHORT if re.search(r, n)), re.sub(r"\s+(de )?Facatativ.\b.*", "", n).upper())
    if re.search(r"^Parque |Polideportivo|Estadio|Piedras|Arqueol|Coliseo|Villa Ol|Lago", n) or PUB.search(n): labels.append([re.sub(r"\s+de Facatativ.$", "", n), round(p.x, 1), round(p.y, 1)])
    if PUB.search(n):
        k = [q for q in T.query(p.buffer(14)) if G[q].distance(p) < 14]
        if k: k = min(k, key=lambda q: (G[q].distance(p) > .5, -G[q].area)); names.setdefault(int(k), lab)
names.pop(len(B) - 1, None); PAL = 10; recs = collections.defaultdict(list); far = collections.defaultdict(list); cnt = collections.Counter(); GH, UH = 3.3, 2.75
def hh(f): return GH + UH * (f - 1)
for bi, (g, f, conv) in enumerate(B):
    c = g.representative_point(); ce = cell(c.x, c.y); ring = list(g.exterior.coords)[:-1]; oa = sc.get(ce); nbr = [G[k] for k in T.query(g.buffer(9)) if k != bi]; nf = [B[k][1] for k in T.query(g.buffer(9)) if k != bi]; nt = STRtree(nbr) if nbr else None; e = []; fr = 0.0; pl = False
    for i in range(len(ring)):
        a, d = ring[i], ring[(i + 1) % len(ring)]; L = math.dist(a, d)
        if L < .3: e.append(0); continue
        n = ((d[1] - a[1]) / L, -(d[0] - a[0]) / L); hit = 0; adj = 0; low = 0
        for u in ((.5,) if L < 2.5 else (.2, .5, .8)):
            m = (a[0] + (d[0] - a[0]) * u, a[1] + (d[1] - a[1]) * u); q = Point(m[0] + n[0] * .45, m[1] + n[1] * .45); t = [k for k in (nt.query(q) if nt else []) if nbr[k].contains(q)]
            if t: adj += 1; low += nf[t[0]] < f; continue
            if oa is None: continue
            ray = LineString([(m[0] + n[0] * .3, m[1] + n[1] * .3), (m[0] + n[0] * 7.5, m[1] + n[1] * 7.5)])
            if ray.intersects(oa):
                o = ray.intersection(oa); dd = Point(ray.coords[0]).distance(o); sh = LineString([ray.coords[0], ray.interpolate(dd)]) if dd > .05 else None
                if sh is None or not any(nbr[k].intersects(sh) for k in nt.query(sh)) if nt else True: hit += 1; pl = pl or park.distance(q) < 9
        N = 1 if L < 2.5 else 3; k = 2 if hit * 2 > N and L > 1.6 else (0 if adj * 2 > N else 1)
        if k == 0 and low: k = 3 # medianera más alta que el vecino
        fr += L if k == 2 else 0; e.append(k)
    r = rnd("e", round(c.x), round(c.y)); dp = c.distance(plaza); r2 = rnd("w", round(c.x), round(c.y)); r3 = rnd("t", round(c.x), round(c.y)); r4 = rnd("r", round(c.x), round(c.y))
    pc = max(.92 - max(0, dp - 330) / 700.0, .10) if fr else 0; pc = max(pc, .62) if fr and g.distance(main) < 13 else pc; pc = max(pc, .85) if abs(c.x) < 40 and -640 < c.y < 400 else pc
    if conv == 2: st = 4
    elif not fr: st = 0 if conv else 5
    elif not conv: st = 5
    elif pl and g.area > 25: st = 3
    elif bi in names: st = 6
    elif g.area > 900 and f <= 2: st = 7 # bodega, colegio o nave
    else: st = 1 if r < pc else 2
    wk = 1 if st in (3,) else (0 if r2 < .40 else (2 if r2 < .82 else 3)); wk = (2 if r2 < .55 else 3) if st in (0, 5) and r3 < .8 else wk; quad = len(ring) == 4
    rf = 0 if f > 3 else ((1 if r4 < (.5 if dp < 420 else .18) else (2 if r4 < .62 else 0)) if quad else (0 if r4 < .6 else 2)); rf = 1 if st == 3 and quad else rf; rf = 2 if st in (5, 7) else rf
    cnt[st] += 1; nm = names.get(bi, ""); tn = int(r3 * PAL)
    recs[ce].append([[int(round(v * 100)) for q in ring for v in q], f, st, wk, tn, rf, "".join(map(str, e)), nm]); far[ce].append((ring, f, st, wk, tn, rf, e, g))
say("estilos (0 interior 1 comercio 2 vivienda 3 plaza 4 taller 5 ligera 6 público 7 nave)", dict(cnt), "nombres", len(names), list(names.values()))
json.dump({"B": len(B)}, open("/tmp/faca_cnt.json", "w"))
import pickle; pickle.dump(dict(recs=dict(recs), far={k: [q[:7] for q in v] for k, v in far.items()}, LAY=LAY, S=S, roads=roads, rail=rail, RAIL=RAIL, labels=labels, OO=OO, G=G, ub=ub, park=park, church=church, PED=PED, WX=WX, sc=sc, H1=H1), open("/tmp/faca.pkl", "wb")); say("fase 1 lista")
