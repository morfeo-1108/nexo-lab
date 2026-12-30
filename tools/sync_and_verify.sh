#!/usr/bin/env bash
# Sincroniza y verifica NEXO//LAB. Uso: GODOT=/ruta/godot tools/sync_and_verify.sh [--sin-capturas] [--descargar]
set -u; cd "$(dirname "$0")/.."; GODOT="${GODOT:-godot}"; command -v "$GODOT" >/dev/null || { echo "No encuentro Godot 4.7. Define GODOT=/ruta/al/ejecutable"; exit 2; }
F=0; step(){ echo; echo "== $1"; }; [[ " $* " == *" --descargar "* ]] && { step "Descarga de recursos CC0"; python3 tools/fetch_assets.py && python3 tools/cook_assets.py || F=1; }
step "Respaldo"; if git rev-parse >/dev/null 2>&1; then git add -A; git commit -qm "Respaldo antes de sincronizar" && echo "commit creado" || echo "sin cambios"; else mkdir -p .bak_visual; cp -r project.godot scenes nexo systems data .bak_visual/; echo ".bak_visual/"; fi
step "Importación"; python3 tools/set_import.py 2>/dev/null; "$GODOT" --headless --path . --import 2>&1 | grep -E "ERROR|Parse Error" && F=1 || echo "sin errores"
step "Archivos nuevos"; "$GODOT" --headless --path . -s tools/check_drop.gd 2>&1 | grep -E "^(OPCIONAL|OK|MAL)"
step "Verificación técnica"; "$GODOT" --headless --path . res://tests/check.tscn 2>&1 | grep -E "^(PASS|FAIL|RESULTADO)" | tee /tmp/nexo_check.txt; grep -q FAIL /tmp/nexo_check.txt && F=1
step "Campaña completa"; "$GODOT" --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/campaign.tscn 2>&1 | grep -E "^(PASS|FAIL|RESULTADO)" | tee /tmp/nexo_camp.txt | tail -4; grep -q FAIL /tmp/nexo_camp.txt && F=1
if [[ " $* " != *" --sin-capturas "* ]]; then step "Capturas en user://shots"
 C(){ "$GODOT" --path . --fixed-fps 30 res://tests/play.tscn -- "$@" 2>&1 | grep -E "^(PASS|FAIL|captura|RESULTADO)"; }
 C city=base_facatativa script=base q=2; C city=facatativa script=calle mision=f1:2 q=2; C city=facatativa script=sigilo mision=f2:1 q=2; C city=bogota script=bogota mision=b1:0 q=2; C city=bogota script=drive mision=b2:0 q=2; C city=hq script=hq mision=b1:2 q=2; C city=cartagena script=calle mision=t1:0 q=2; fi
echo; [[ $F = 0 ]] && echo "TODO CORRECTO" || echo "HAY FALLAS: revisa arriba"; exit $F
