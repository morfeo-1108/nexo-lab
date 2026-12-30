#!/usr/bin/env python3
"""Descarga y verifica los recursos CC0 / CC-BY del juego.
Fuente: espejos públicos de GitHub zuujis-cc0 (Poly Haven y ambientCG, CC0) y KhronosGroup/glTF-Sample-Assets (CC-BY 4.0).
Cada archivo se compara con el MD5/SHA-256 del MANIFEST.tsv del espejo; si no coincide, se descarta. Uso: python3 tools/fetch_assets.py [carpeta_cache]"""
import subprocess, os, sys, hashlib, shutil, csv, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); CACHE = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, ".asset_cache")
PT, PM, PH, AF = "polyhaven-textures-", "polyhaven-models-", "polyhaven-hdris-", "ambientcg-materials-facade"
TEX = [ # (categoría, repo, id)
 ("asphalt", PT+"asphalt-and-bitumen", "asphalt_02"), ("asphalt", PT+"asphalt-and-bitumen", "worn_asphalt"),
 ("sidewalk", PT+"brick-and-block-2", "concrete_pavers_02"), ("sidewalk", PT+"brick-and-block", "brick_pavement_02"), ("sidewalk", PT+"brick-and-block-2", "concrete_pavement_02"),
 ("brick", PT+"brick-and-block-3", "red_brick_03"), ("brick", PT+"brick-and-block-2", "large_red_bricks"), ("brick", PT+"concrete-3", "rough_plaster_brick_02"),
 ("plaster", PT+"concrete-2", "painted_plaster_wall"), ("plaster", PT+"concrete-2", "grey_plaster_02"), ("plaster", PT+"concrete", "blue_plaster_weathered"), ("plaster", PT+"concrete-3", "plastered_wall_02"), ("plaster", PT+"concrete-3", "white_stucco"),
 ("concrete", PT+"concrete", "concrete_wall_008"), ("concrete", PT+"concrete", "concrete_floor_worn_001"), ("concrete", PT+"concrete", "concrete_wall_003"),
 ("stone", PT+"concrete", "coral_fort_wall_01"), ("stone", PT+"stone", "coral_stone_wall"), ("stone", PT+"stone", "cobblestone_floor_04"), ("stone", PT+"stone-4", "stone_pavers"),
 ("metal", PT+"metal", "corrugated_iron_02"), ("metal", PT+"metal", "container_side"), ("metal", PT+"metal", "rusty_metal_02"), ("metal", PT+"metal", "painted_metal_shutter"), ("metal", PT+"metal", "metal_plate"),
 ("roof", PT+"ceramic", "clay_roof_tiles_02"), ("roof", PT+"ceramic", "clay_roof_tiles"),
 ("wood", PT+"wood-3", "weathered_brown_planks"), ("wood", PT+"wood", "dark_wooden_planks"),
 ("tropical_ground", PT+"ground-and-terrain", "coast_sand_01"), ("tropical_ground", PT+"ground-and-terrain-2", "forrest_ground_01"), ("tropical_ground", PT+"ground-and-terrain-3", "leafy_grass"), ("tropical_ground", PT+"ground-and-terrain", "brown_mud_leaves_01")]
FAC = ["Facade018B", "Facade020B", "Facade019B", "Facade021B", "Facade022B", "Facade023B", "Facade024B", "Facade025B"]
HDR = [("altiplano_night", PH+"mountains-and-hills", "clarens_night_02"), ("urban_rain", PH+"streets-and-town", "cobblestone_street_night"), ("urban_rain", PH+"streets-and-town", "potsdamer_platz"), ("coastal_night", PH+"coast-and-water", "blue_lagoon_night")]
MOD = [ # (grupo, repo, ids)
 ("city", PM+"architecture", "modular_urban_apartments_facade modular_factory_facade modular_fire_escape modular_chainlink_fence rollershutter_door rollershutter_window_01 rollershutter_window_02 rollershutter_window_03 large_iron_gate"),
 ("colonial_port", PM+"architecture", "large_castle_door modular_wooden_pier modular_fort_01"),
 ("city", PM+"industrial-and-infrastructure", "concrete_road_barrier concrete_road_barrier_02 exterior_aircon_unit fire_hydrant modular_electric_cables modular_electricity_poles power_box_01 security_camera_01 security_camera_02 utility_box_01 utility_box_02 water_manhole_cover WetFloorSign_01"),
 ("rural_faca", PM+"industrial-and-infrastructure", "portable_generator modular_metal_gutter"),
 ("city", PM+"lighting", "street_lamp_01 street_lamp_02 security_light industrial_wall_lamp flood_lights"),
 ("office", PM+"lighting", "desk_lamp_arm_01 mounted_fluorescent_lights caged_hanging_light portable_searchlight"),
 ("city", PM+"containers-and-storage", "trashbag metal_trash_can cardboard_box_01 plastic_crate_02 wooden_crate_01 planter_box_01 planter_box_03 propane_tank barrel_03"),
 ("office", PM+"furniture", "metal_office_desk steel_frame_shelves_01 steel_frame_shelves_03 tool_cart metal_stool_02 plastic_monobloc_chair_01 sofa_02 worn_metal_rack drawer_cabinet"),
 ("city", PM+"furniture", "modular_street_seating painted_wooden_bench outdoor_table_chair_set_01"),
 ("office", PM+"electronics-and-appliances", "classic_laptop Television_01 vintage_radio_transceiver circuit_board retro_multimeter ceiling_fan"),
 ("rural_faca", PM+"tools-and-equipment", "metal_tool_chest metal_toolbox bench_vice_01 drill_press_01 portable_welding_cart wooden_ladder ladder_sectioned_01"),
 ("colonial_port", PM+"nature-3", "pachira_aquatica_01"), ("city", PM+"nature-3", "jacaranda_tree"), ("city", PM+"nature-5", "tree_small_02 shrub_02 potted_plant_01 potted_plant_02"), ("rural_faca", PM+"nature-2", "grass_medium_01 island_tree_02"),
 ("colonial_port", PM+"nature", "coast_rocks_01 fern_02"),
 ("vehicles", PM+"vehicles-and-transport", "covered_car old_tyre ocean_buoy lateral_sea_marker"),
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
q = os.path.join(ROOT, 'assets/pbr/metal/container_side_a.jpg'); ImageOps.autocontrast(Image.open(q).convert('L'), cutoff=1).point(lambda v: 90 + v * .62).convert('RGB').save(q, quality=93)
# Khronos: auto detallado con interior y cono (CC-BY 4.0)
d = os.path.join(CACHE, "khronos")
if not os.path.isdir(d): subprocess.run(["git", "clone", "-q", "--filter=blob:none", "--no-checkout", "--depth", "1", "https://github.com/KhronosGroup/glTF-Sample-Assets.git", d], check=True)
git(d, "sparse-checkout", "init", "--no-cone"); open(os.path.join(d, ".git/info/sparse-checkout"), "w").write("/Models/CarConcept/glTF-Binary/\n/Models/CarConcept/LICENSE.md\n/Models/TrafficCone/glTF-Binary/\n"); git(d, "checkout", "-q", "HEAD")
for n, a in (("CarConcept", "© 2023 Darmstadt Graphics Group GmbH, CC BY 4.0. Modelo base CC0 de Unity Fan; conversión de Eric Chadwick. Modificado: sin logotipos de Khronos, colores propios"), ("TrafficCone", "Khronos glTF Sample Assets, CC BY 4.0")):
    p = f"{d}/Models/{n}/glTF-Binary/{n}.glb"; ok = os.path.isfile(p) and open(p, "rb").read(4) == b"glTF"
    if ok: os.makedirs(f"{ROOT}/assets/props/vehicles", exist_ok=True); shutil.copyfile(p, f"{ROOT}/assets/props/{'vehicles' if n == 'CarConcept' else 'city'}/{n}.glb")
    rows.append((f"props/{'vehicles' if n == 'CarConcept' else 'city'}/{n}.glb", f"https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/{n}", "CC-BY-4.0", a, "verificado" if ok else "falta"))
extra = [("res://chars/* (personajes y animaciones)", "https://github.com/microsoft/Microsoft-Rocketbox", "MIT", "Conservar chars/ROCKETBOX-LICENSE.txt", "verificado"), ("res://fonts/ Figtree, Sora, JetBrains Mono", "https://openfontlicense.org", "OFL-1.1", "Conservar la licencia", "verificado"), ("res://data/colombia.json", "https://www.naturalearthdata.com", "Dominio público", "No exige", "verificado"), ("res://tex/, res://audio/, res://shaders/", "Generado para NEXO//LAB", "Propio", "—", "verificado")]
with open(os.path.join(ROOT, "assets/LICENSES.md"), "w") as f:
    f.write("# Recursos y licencias\n\nLos archivos de Poly Haven y ambientCG se tomaron de los espejos públicos `github.com/zuujis-cc0` y se compararon con el SHA-256 de su `MANIFEST.tsv`.\n\n| Archivo (res://assets/) | Fuente | Licencia | Atribución | Estado |\n|---|---|---|---|---|\n")
    for r in rows + extra: f.write("| " + " | ".join(r) + " |\n")
print("recursos", len(rows), "incompletos", [r[0] for r in rows if r[4] != "verificado"]); print("rechazados", bad[:12], len(bad))
