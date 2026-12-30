"""Optimiza los modelos descargados y los deja listos para el juego (requiere bpy: pip install bpy).
Uso: python3 tools/cook_assets.py [filtro]. Lee assets/props/**/<modelo>_1k.gltf y .asset_cache/cars/*.glb y escribe un .glb por modelo."""
import bpy, sys, os, glob, math, shutil, numpy as np
from mathutils import Matrix, Vector
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); P = ROOT + "/assets/props"; FLT = sys.argv[1] if len(sys.argv) > 1 else ""
CARS = os.environ.get("CARS", ROOT + "/.asset_cache/cars")
def reset(): bpy.ops.wm.read_factory_settings(use_empty=True)
def tris(o): return sum(len(p.vertices) - 2 for p in o.data.polygons)
def apply(o):
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
def dec(o, n):
    t = tris(o)
    if t > n: m = o.modifiers.new("d", "DECIMATE"); m.ratio = max(.01, n / t); m.use_collapse_triangulate = True; apply(o)
def flat(o):
    m = o.modifiers.new("p", "DECIMATE"); m.decimate_type = "DISSOLVE"; m.angle_limit = math.radians(.6); m.delimit = {"NORMAL", "MATERIAL", "UV"}; apply(o)
def single(o):
    if o.data.users > 1: o.data = o.data.copy()
def out(path, fmt="JPEG"):
    os.makedirs(os.path.dirname(path), exist_ok=True); bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_image_format="AUTO", export_yup=True, export_apply=False, export_tangents=False, export_animations=False)
def meshes(): return [o for o in bpy.context.scene.objects if o.type == "MESH"]
def world(o):
    single(o); mw = o.matrix_world.copy(); o.parent = None; o.data.transform(mw); o.matrix_world = Matrix.Identity(4)
    if mw.determinant() < 0: o.data.flip_normals()
def join(L, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in L: o.select_set(True)
    bpy.context.view_layer.objects.active = L[0]
    if len(L) > 1: bpy.ops.object.join()
    L[0].name = name; L[0].data.name = name; return L[0]
def thin(o, keep, grow):
    """Follaje: conserva una fracción de hojas (islas de malla) y agranda cada una."""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    me = o.data; nv = len(me.vertices); co = np.empty(nv * 3, "f"); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); ed = np.empty(len(me.edges) * 2, "i"); me.edges.foreach_get("vertices", ed); ed = ed.reshape(-1, 2)
    n, lab = connected_components(coo_matrix((np.ones(len(ed)), (ed[:, 0], ed[:, 1])), shape=(nv, nv)), directed=False); r = np.random.RandomState(47).rand(n); cnt = np.bincount(lab); cen = np.stack([np.bincount(lab, co[:, k]) / cnt for k in range(3)], 1)
    co = cen[lab] + (co - cen[lab]) * grow; me.vertices.foreach_set("co", co.ravel()); import bmesh
    b = bmesh.new(); b.from_mesh(me); b.verts.ensure_lookup_table(); bmesh.ops.delete(b, geom=[b.verts[i] for i in np.where(r[lab] > keep)[0]], context="VERTS"); b.to_mesh(me); b.free(); print("   hojas", n, "->", int(n * keep))
LIM = {"portable_generator": 14000, "vintage_radio_transceiver": 9000, "classic_laptop": 7000, "circuit_board": 9000, "drill_press_01": 9000, "pachira_aquatica_01": 0, "fern_02": 0, "grass_medium_01": 0, "potted_plant_01": 22000, "potted_plant_02": 14000, "shrub_02": 0, "street_lamp_01": 9000, "street_lamp_02": 9000, "covered_car": 14000, "tool_cart": 9000, "metal_tool_chest": 9000}
KEEP = {"modular_electricity_poles", "modular_electric_cables", "modular_fire_escape", "modular_chainlink_fence", "modular_wooden_pier", "modular_fort_01", "modular_street_seating", "modular_metal_gutter", "outdoor_table_chair_set_01", "metal_office_desk", "drawer_cabinet", "large_castle_door", "large_iron_gate", "rollershutter_door", "rollershutter_window_01", "rollershutter_window_02", "rollershutter_window_03", "exterior_aircon_unit", "pachira_aquatica_01", "fern_02", "grass_medium_01", "shrub_02", "wooden_crate_01", "power_box_01", "fire_hydrant", "metal_trash_can", "security_light", "office_notepads", "mounted_fluorescent_lights", "flood_lights", "portable_welding_cart", "metal_tool_chest", "tool_cart", "classic_laptop"}
for src in sorted(glob.glob(P + "/*/*/*_1k.gltf")):
    d = os.path.dirname(src); i = os.path.basename(d); dst = os.path.dirname(d) + "/" + i + ".glb"
    if FLT and FLT not in i: continue
    if i in ("jacaranda_tree",): shutil.rmtree(d); continue
    reset(); bpy.ops.import_scene.gltf(filepath=src, merge_vertices=True); L = meshes(); a = sum(tris(o) for o in L)
    if i in ("modular_urban_apartments_facade", "modular_factory_facade"):
        for o in L:
            single(o)
            if o.name.startswith("wall_"): flat(o)
    elif i in ("tree_small_02", "island_tree_02"):
        for o in L: world(o)
        bpy.ops.object.select_all(action="DESELECT"); L[0].select_set(True); bpy.context.view_layer.objects.active = L[0]
        if len(L) > 1: join(L, i)
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT")
        for o in meshes():
            n = o.data.materials[0].name; t = tris(o); print("  ", n, t)
            if "leav" in n: thin(o, .085 if i == "tree_small_02" else .12, 3.1 if i == "tree_small_02" else 2.6); dec(o, 26000)
            elif "branch" in n: thin(o, .35, 1.0); dec(o, 9000)
            else: dec(o, 6000)
        join(meshes(), i)
    else:
        lim = LIM.get(i, 6000)
        if i not in KEEP:
            for o in L: world(o)
            L = [join(L, i)]
        for o in L:
            single(o)
            if lim: dec(o, max(400, int(lim * (tris(o) / max(1, a)))) if i not in KEEP else max(250, lim // 2 if len(L) > 6 else lim))
    b = sum(tris(o) for o in meshes()); out(dst); shutil.rmtree(d); print("%-34s %8d -> %7d  %.1f MB" % (i, a, b, os.path.getsize(dst) / 1e6), flush=True)
for src in sorted(glob.glob(CARS + "/*.glb")):
    i = os.path.basename(src)[:-4]
    if FLT and FLT not in "car_" + i: continue
    reset(); bpy.ops.import_scene.gltf(filepath=src, merge_vertices=True); L = meshes(); a = sum(tris(o) for o in L); R = Matrix.Rotation(-math.pi / 2, 4, "Z")
    for o in L: world(o); o.data.transform(R)
    bpy.context.view_layer.update()
    ty = [o for o in L if "tyre" in o.name.lower() or "tire" in o.name.lower()]; C = []
    for o in ty: v = [Vector(c) for c in o.bound_box]; C.append(sum(v, Vector()) / 8)
    wheels = {}; body = []
    for o in L:
        v = [Vector(c) for c in o.bound_box]; c = sum(v, Vector()) / 8; ext = max((max(q[k] for q in v) - min(q[k] for q in v)) for k in range(3)); k = min(range(len(C)), key=lambda q: (C[q] - c).length) if C else -1; n = o.name.lower()
        rot = any(s in n for s in ("rim", "cap", "lug", "tyre", "tire", "valve", "rotor", "disc", "spoke", "wheel", "hub")) and "caliper" not in n and "arch" not in n and "steering" not in n and "mirror" not in n
        if k >= 0 and rot and (C[k] - c).length < .3 and ext < .95: wheels.setdefault(k, []).append(o)
        else: body.append(o)
    print(i, "ruedas", len(wheels), [len(x) for x in wheels.values()], "centros", [tuple(round(q, 2) for q in c) for c in C])
    for k, W in wheels.items():
        c = C[k]; w = join(W, "Wheel_%s%s" % ("F" if c.y > 0 else "R", "L" if c.x < 0 else "R")); w.data.transform(Matrix.Translation(-c)); w.location = c; dec(w, 7000)
    b = join(body, "Body"); t = sum(tris(o) for o in meshes()); bb = [Vector(c) for c in b.bound_box]; print("   caja", [round(max(v[k] for v in bb) - min(v[k] for v in bb), 2) for k in range(3)], "mat", [m.name for m in b.data.materials]); dst = P + "/vehicles/car_" + i + ".glb"; out(dst); print("%-34s %8d -> %7d  %.1f MB" % ("car_" + i, a, t, os.path.getsize(dst) / 1e6), flush=True)
# ---- presupuesto por pieza: segunda pasada sobre los .glb ya cocinados (máximo de triángulos por malla)
LITE = {"modular_electricity_poles": 420, "modular_electric_cables": 500, "modular_street_seating": 700, "modular_chainlink_fence": 900, "exterior_aircon_unit": 2200, "street_lamp_01": 5200, "utility_box_01": 2200, "utility_box_02": 2600, "metal_trash_can": 1400, "fire_hydrant": 1800, "trashbag": 1300, "power_box_01": 2200, "shrub_02": 1500, "planter_box_03": 1500, "planter_box_01": 1500, "cardboard_box_01": 1500, "plastic_crate_02": 2200, "water_manhole_cover": 1600, "industrial_wall_lamp": 1600, "security_light": 1600, "flood_lights": 700, "potted_plant_02": 4500, "wooden_crate_01": 1500, "barrel_03": 1400, "steel_frame_shelves_03": 1600, "tree_small_02": 20000, "island_tree_02": 20000, "pachira_aquatica_01": 9000, "modular_fire_escape": 700, "old_tyre": 1400, "concrete_road_barrier": 1800, "concrete_road_barrier_02": 1800, "covered_car": 7000, "modular_wooden_pier": 1500, "coast_rocks_01": 3500}
def lite(path, lim, cars=False):
    reset(); bpy.ops.import_scene.gltf(filepath=path, merge_vertices=True); L = meshes(); a = sum(tris(o) for o in L); ch = False
    for o in L:
        o.name = o.name.strip(); n = lim(o)
        if n and tris(o) > n * 1.05: single(o); dec(o, n); ch = True
    if ch: out(path)
    print("lite %-34s %7d -> %7d" % (os.path.basename(path), a, sum(tris(o) for o in meshes())), flush=True)
if FLT == "ruedas":
    for f in glob.glob(P + "/vehicles/car_*.glb"): lite(f, lambda o: 0 if o.name.startswith("Body") else 3600)
if not FLT or FLT == "lite":
    for i, n in LITE.items(): lite(glob.glob(P + "/*/" + i + ".glb")[0], lambda o, n=n: n)
    lite(P + "/city/modular_urban_apartments_facade.glb", lambda o: 0 if o.name.startswith("wall") else (620 if o.name.startswith("window") else 900 if o.name.startswith("door") else 260)); lite(P + "/city/modular_factory_facade.glb", lambda o: 0 if o.name.startswith("wall") else (560 if o.name.startswith("window") else 900 if o.name.startswith("door") else 160))
    for f in glob.glob(P + "/vehicles/car_*.glb"): lite(f, lambda o: 0 if o.name.startswith("Body") else 3600)
    # árbol lejano para laderas
    reset(); bpy.ops.import_scene.gltf(filepath=P + "/city/tree_small_02.glb"); o = join(meshes(), "tree_far"); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT")
    for o in meshes():
        if "leav" in o.data.materials[0].name: thin(o, .16, 2.3); dec(o, 620)
        elif "branch" in o.data.materials[0].name: bpy.data.objects.remove(o)
        else: dec(o, 60)
    join(meshes(), "tree_far"); out(P + "/city/tree_far.glb"); print("tree_far", sum(tris(o) for o in meshes()))
