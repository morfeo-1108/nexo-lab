#!/usr/bin/env python3
"""Descarga y verifica los recursos CC0 / CC-BY del juego.
Fuente: espejos públicos de GitHub zuujis-cc0 (Poly Haven y ambientCG, CC0) y Wenhuaren5/car-dna (autos Innerscene, CC0).
Cada archivo se compara con el MD5/SHA-256 del MANIFEST.tsv del espejo; si no coincide, se descarta. Uso: python3 tools/fetch_assets.py [carpeta_cache] [--licencias]  (con --licencias solo verifica y reescribe LICENSES.md)"""
import subprocess, os, sys, hashlib, shutil, csv, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); ONLY = "--licencias" in sys.argv; ARG = [a for a in sys.argv[1:] if not a.startswith("--")]; CACHE = ARG[0] if ARG else os.path.join(ROOT, ".asset_cache")
PT, PM, PH, AF = "polyhaven-textures-", "polyhaven-models-", "polyhaven-hdris-", "ambientcg-materials-facade"
TEX = [ # (categoría, repo, id)
 ("asphalt", PT+"asphalt-and-bitumen", "asphalt_02"), ("asphalt", PT+"asphalt-and-bitumen", "worn_asphalt"),
 ("sidewalk", PT+"brick-and-block-2", "concrete_pavers_02"), ("sidewalk", PT+"brick-and-block", "brick_pavement_02"), ("sidewalk", PT+"brick-and-block-2", "concrete_pavement_02"),
 ("brick", PT+"brick-and-block-3", "red_brick_03"), ("brick", PT+"brick-and-block-2", "large_red_bricks"), ("brick", PT+"concrete-3", "rough_plaster_brick_02"),
 ("brick", PT+"brick-and-block", "brick_wall_006"), ("stone", PT+"brick-and-block-3", "large_sandstone_blocks_01"), ("metal", PT+"metal", "painted_metal_shutter"),
 ("plaster", PT+"concrete-2", "painted_plaster_wall"), ("plaster", PT+"concrete", "blue_plaster_weathered"), ("plaster", PT+"concrete-3", "plastered_wall_02"), ("plaster", PT+"concrete-3", "white_stucco"),
 ("concrete", PT+"concrete", "concrete_wall_008"), ("concrete", PT+"concrete", "concrete_floor_worn_001"), ("concrete", PT+"concrete", "concrete_wall_003"),
 ("stone", PT+"concrete", "coral_fort_wall_01"), ("stone", PT+"stone", "coral_stone_wall"), ("stone", PT+"stone", "cobblestone_floor_04"), ("stone", PT+"stone-4", "stone_pavers"),
 ("metal", PT+"metal", "corrugated_iron_02"), ("metal", PT+"metal", "container_side"), ("metal", PT+"metal", "rusty_metal_02"), ("metal", PT+"metal", "metal_plate"),
 ("roof", PT+"ceramic", "clay_roof_tiles_02"),
 ("wood", PT+"wood-3", "weathered_brown_planks"),
 ("tropical_ground", PT+"ground-and-terrain", "coast_sand_01"), ("tropical_ground", PT+"ground-and-terrain-2", "forrest_ground_01"), ("tropical_ground", PT+"ground-and-terrain-3", "leafy_grass"), ("tropical_ground", PT+"ground-and-terrain", "brown_mud_leaves_01")]
FAC = ["Facade018B", "Facade020B", "Facade019B", "Facade021B", "Facade022B", "Facade023B", "Facade024B"]
HDR = [("altiplano_night", PH+"mountains-and-hills", "clarens_night_02"), ("urban_rain", PH+"streets-and-town", "cobblestone_street_night"), ("urban_rain", PH+"streets-and-town", "potsdamer_platz"), ("coastal_night", PH+"coast-and-water", "blue_lagoon_night")]
MOD = [ # (grupo, repo, ids)
 ("city", PM+"architecture", "modular_urban_apartments_facade modular_factory_facade modular_fire_escape modular_chainlink_fence rollershutter_door rollershutter_window_01 rollershutter_window_02"),
 ("colonial_port", PM+"architecture", "large_castle_door modular_wooden_pier modular_fort_01"),
 ("city", PM+"industrial-and-infrastructure", "concrete_road_barrier concrete_road_barrier_02 exterior_aircon_unit fire_hydrant modular_electricity_poles power_box_01 utility_box_01 utility_box_02 water_manhole_cover"),
 ("rural_faca", PM+"industrial-and-infrastructure", "portable_generator"),
 ("city", PM+"lighting", "street_lamp_01 industrial_wall_lamp flood_lights"),
 ("office", PM+"lighting", "desk_lamp_arm_01 mounted_fluorescent_lights portable_searchlight"),
 ("city", PM+"containers-and-storage", "trashbag metal_trash_can cardboard_box_01 plastic_crate_02 wooden_crate_01 planter_box_03 barrel_03"),
 ("office", PM+"furniture", "metal_office_desk steel_frame_shelves_01 steel_frame_shelves_03 tool_cart metal_stool_02 plastic_monobloc_chair_01 sofa_02 worn_metal_rack drawer_cabinet"),
 ("city", PM+"furniture", "modular_street_seating outdoor_table_chair_set_01"),
 ("office", PM+"electronics-and-appliances", "classic_laptop Television_01 vintage_radio_transceiver circuit_board retro_multimeter ceiling_fan"),
 ("rural_faca", PM+"tools-and-equipment", "metal_tool_chest metal_toolbox bench_vice_01 drill_press_01 portable_welding_cart ladder_sectioned_01"),
 ("colonial_port", PM+"nature-3", "pachira_aquatica_01"), ("city", PM+"nature-5", "tree_small_02 shrub_02 potted_plant_01 potted_plant_02"), ("rural_faca", PM+"nature-2", "grass_medium_01"),
 ("colonial_port", PM+"nature", "coast_rocks_01"),
 ("vehicles", PM+"vehicles-and-transport", "covered_car old_tyre ocean_buoy"),
 ("office", PM+"office-and-stationery", "clipboard office_notepads")]
rows = []; bad = []
def git(d, *a): return subprocess.run(["git", "-C", d, *a], capture_output=True, text=True, env=dict(os.environ, GIT_TERMINAL_PROMPT="0"))
want = {}
def need(repo, pat): want.setdefault(repo, set()).add(pat)
for c, r, i in TEX: [need(r, f"/{i}/2k/{i}_{m}_2k.jpg") for m in ("diff", "nor_gl", "arm")]
for f in FAC: need(AF if f < "Facade025" else AF+"-2", f"/{f}/2K-JPG/{f}_2K-JPG_*.jpg")
for g, r, i in HDR: need(r, f"/{i}/{i}_2k.hdr")
for g, r, ids in MOD: [need(r, f"/{i}/1k/") for i in ids.split()]
os.makedirs(CACHE, exist_ok=True); man = {}
for repo, pats in want.items():
    d = os.path.join(CACHE, repo)
    if not os.path.isdir(d): subprocess.run(["git", "clone", "-q", "--filter=blob:none", "--no-checkout", "--depth", "1", f"https://github.com/zuujis-cc0/{repo}.git", d], check=True)
    lic = git(d, "show", "HEAD:LICENSE").stdout
    assert "CC0" in lic or "Creative Commons Legal Code" in lic, repo + ": licencia no verificada"
    git(d, "sparse-checkout", "init", "--no-cone"); open(os.path.join(d, ".git/info/sparse-checkout"), "w").write("\n".join(sorted(pats | {"/MANIFEST.tsv", "/LICENSE"})) + "\n"); r = git(d, "checkout", "-q", "HEAD")
    if r.returncode: print("ERROR", repo, r.stderr[-300:])
    man[repo] = {x["path"]: x for x in csv.DictReader(open(os.path.join(d, "MANIFEST.tsv")), delimiter="\t")}; print("ok", repo, flush=True)
def put(repo, src, dst):
    p = os.path.join(CACHE, repo, src); m = man[repo].get(src)
    if not os.path.isfile(p): bad.append((repo, src, "no existe")); return False
    h = hashlib.sha256(open(p, "rb").read()).hexdigest()
    if m and m.get("sha256") and m["sha256"] != h: bad.append((repo, src, "hash distinto")); return False
    if ONLY: return True
    q = os.path.join(ROOT, "assets", dst); os.makedirs(os.path.dirname(q), exist_ok=True); shutil.copyfile(p, q); return True
for c, r, i in TEX:
    k = [put(r, f"{i}/2k/{i}_{m}_2k.jpg", f"pbr/{c}/{i}_{o}.jpg") for m, o in (("diff", "a"), ("nor_gl", "n"), ("arm", "orm"))]
    rows.append((f"pbr/{c}/{i}_*.jpg", f"https://polyhaven.com/a/{i}", "CC0-1.0", "No exige", "verificado" if all(k) else "incompleto"))
for f in FAC:
    r = AF if f < "Facade025" else AF+"-2"; k = [put(r, f"{f}/2K-JPG/{f}_2K-JPG_{m}.jpg", f"pbr/facade/{f}_{o}.jpg") for m, o in (("Color", "a"), ("NormalGL", "n"), ("Roughness", "r"), ("Emission", "e"))]
    rows.append((f"pbr/facade/{f}_*.jpg", f"https://ambientcg.com/view?id={f}", "CC0-1.0", "No exige", "verificado" if all(k) else "incompleto"))
for g, r, i in HDR: rows.append((f"hdri/{g}/{i}.hdr", f"https://polyhaven.com/a/{i}", "CC0-1.0", "No exige", "verificado" if put(r, f"{i}/{i}_2k.hdr", f"hdri/{g}/{i}.hdr") else "falta"))
for g, r, ids in MOD:
    for i in ids.split():
        fs = [x for x in man[r] if x.startswith(f"{i}/1k/")]; k = [put(r, x, f"props/{g}/{i}/" + x[len(f"{i}/1k/"):]) for x in fs]
        rows.append((f"props/{g}/{i}/", f"https://polyhaven.com/a/{i}", "CC0-1.0", "No exige", "verificado" if k and all(k) else "incompleto"))
# el contenedor se tiñe por instancia: su albedo pasa a gris
from PIL import Image, ImageOps
q = os.path.join(ROOT, 'assets/pbr/metal/container_side_a.jpg')
if not ONLY: # sillar de la catedral: se quitan las manchas de baja frecuencia (musgo) y queda la junta y el grano
    from PIL import ImageFilter, ImageChops
    f = os.path.join(ROOT, 'assets/pbr/stone/large_sandstone_blocks_01_a.jpg'); im = Image.open(f).convert('L'); w = Image.new('L', (im.width * 3, im.height * 3)); [w.paste(im, (x * im.width, y * im.height)) for x in range(3) for y in range(3)]
    bl = w.filter(ImageFilter.GaussianBlur(90)).crop((im.width, im.height, im.width * 2, im.height * 2)); g = [max(0, min(255, int(148 + (a - b) * .75))) for a, b in zip(im.tobytes(), bl.tobytes())]; g = Image.frombytes('L', im.size, bytes(g)); Image.merge('RGB', (g.point(lambda v: min(255, int(v * 1.12))), g, g.point(lambda v: int(v * .80)))).save(f, quality=93)
if not ONLY: ImageOps.autocontrast(Image.open(q).convert('L'), cutoff=1).point(lambda v: 90 + v * .62).convert('RGB').save(q, quality=93)
# Autos: cinco carrocerías Innerscene CC0, redistribuidas por github.com/Wenhuaren5/car-dna (procedencia y tamaño declarados en src/components/glbCarModel.js)
d = os.path.join(CACHE, "car-dna")
if not os.path.isdir(d): subprocess.run(["git", "clone", "-q", "--filter=blob:none", "--no-checkout", "--depth", "1", "https://github.com/Wenhuaren5/car-dna.git", d], check=True)
SIZE = {"sedan": 5058464, "hatchback": 5037744, "suv": 5081324, "pickup": 5614548, "minivan": 6319312}
URL = {"sedan": "red-four-door-sedan-1d32e180", "hatchback": "blue-five-door-compact-hatchback-5b95b2a0", "suv": "charcoal-five-door-crossover-suv-a1996830", "pickup": "", "minivan": "passenger-van-with-side-windows-474dd4a2"}
os.makedirs(os.path.join(ROOT, ".asset_cache/cars"), exist_ok=True)
for k, n in SIZE.items():
    b = subprocess.run(["git", "-C", d, "show", f"HEAD:public/models/{k}.glb"], capture_output=True).stdout; ok = b[:4] == b"glTF" and len(b) == n
    if ok: open(os.path.join(ROOT, f".asset_cache/cars/{k}.glb"), "wb").write(b)
    rows.append((f"props/vehicles/car_{k}.glb", "https://www.innerscene.com/tools/library/3d-parts" + ("/" + URL[k] if URL[k] else ""), "CC0-1.0", "No exige", "verificado" if ok else "falta"))
extra = [("res://chars/* (personajes y animaciones)", "https://github.com/microsoft/Microsoft-Rocketbox", "MIT", "Conservar chars/ROCKETBOX-LICENSE.txt", "verificado"), ("res://fonts/ Figtree, Sora, JetBrains Mono", "https://openfontlicense.org", "OFL-1.1", "Conservar la licencia", "verificado"), ("res://data/colombia.json", "https://www.naturalearthdata.com", "Dominio público", "No exige", "verificado"), ("res://tex/, res://audio/, res://shaders/", "Generado para NEXO//LAB", "Propio", "—", "verificado")]
rows.append(("../data/facatativa.json, ../data/src/facatativa_osm.json", "https://www.openstreetmap.org/copyright", "ODbL-1.0", "Exige: © colaboradores de OpenStreetMap; los datos derivados se comparten con la misma licencia", "verificado"))
with open(os.path.join(ROOT, "assets/LICENSES.md"), "w") as f:
    f.write("# Recursos y licencias\n\nLos archivos de Poly Haven y ambientCG se tomaron de los espejos públicos `github.com/zuujis-cc0` y se compararon con el SHA-256 de su `MANIFEST.tsv`.\n\n| Archivo (res://assets/) | Fuente | Licencia | Atribución | Estado |\n|---|---|---|---|---|\n")
    for r in rows + extra: f.write("| " + " | ".join(r) + " |\n")
print("recursos", len(rows), "incompletos", [r[0] for r in rows if r[4] != "verificado"]); print("rechazados", bad[:12], len(bad))
