# Sincroniza y verifica NEXO//LAB en Windows. Uso: .\tools\sync_and_verify.ps1 -Godot C:\Godot\Godot_v4.7.2-stable_win64_console.exe [-SinCapturas]
param([string]$Godot = "godot", [switch]$SinCapturas)
Set-Location (Split-Path $PSScriptRoot -Parent); $f = 0
if (-not (Get-Command $Godot -ErrorAction SilentlyContinue)) { Write-Host "No encuentro Godot 4.7. Pasa -Godot con la ruta al ejecutable de consola."; exit 2 }
function Paso($t) { Write-Host "`n== $t" }
Paso "Respaldo"; if (Test-Path .git) { git add -A; git commit -qm "Respaldo antes de sincronizar" } else { New-Item -ItemType Directory -Force .bak_visual | Out-Null; Copy-Item project.godot, scenes, nexo, systems, data .bak_visual -Recurse -Force }
Paso "Importacion"; $o = & $Godot --headless --path . --import 2>&1 | Select-String "ERROR|Parse Error"; if ($o) { $o; $f = 1 } else { "sin errores" }
Paso "Archivos nuevos"; & $Godot --headless --path . -s tools/check_drop.gd 2>&1 | Select-String "^(OPCIONAL|OK|MAL)"
Paso "Verificacion tecnica"; $o = & $Godot --headless --path . res://tests/check.tscn 2>&1 | Select-String "^(PASS|FAIL|RESULTADO)"; $o; if ($o -match "FAIL") { $f = 1 }
Paso "Campana completa"; $o = & $Godot --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/campaign.tscn 2>&1 | Select-String "^(PASS|FAIL|RESULTADO)"; $o | Select-Object -Last 4; if ($o -match "FAIL") { $o -match "FAIL"; $f = 1 }
if (-not $SinCapturas) {
  Paso "Capturas en user://shots"
  $c = @("city=base_facatativa script=base", "city=facatativa script=calle mision=f1:2", "city=facatativa script=sigilo mision=f2:1", "city=bogota script=bogota mision=b1:0", "city=bogota script=drive mision=b2:0", "city=hq script=hq mision=b1:2", "city=cartagena script=calle mision=t1:0")
  foreach ($x in $c) { & $Godot --path . --fixed-fps 30 res://tests/play.tscn -- $x.Split(" ") q=2 2>&1 | Select-String "^(PASS|FAIL|captura|RESULTADO)" }
}
if ($f) { "`nHAY FALLAS: revisa arriba" } else { "`nTODO CORRECTO" }; exit $f
