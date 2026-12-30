# Recursos que faltan

Lo de esta lista no se pudo descargar aquí: `mint.gg`, `grab3d.com` e `innerscene.com` están fuera de la red permitida del entorno de construcción. Las páginas citadas declaran licencia CC0 1.0 y descarga sin cuenta; confírmalo en la página antes de publicar.

Cómo usarla: baja el archivo, guárdalo con **ese nombre en esa ruta** y corre `tools/sync_and_verify.ps1`. El juego detecta el archivo, lo escala y lo coloca. No hay que tocar escenas.

## Se integran solos al ponerlos en su ruta

| Ciudad | Recurso | Página | Formato | Ruta exacta | Qué hay hoy en su lugar |
|---|---|---|---|---|---|
| Medellín | Tren de metro | https://grab3d.com/models/vehicles/subway-train/ | GLB | `res://assets/props/vehicles/metro_train.glb` | Viaducto y catenaria sin tren |
| Bogotá, Medellín, Cali | Bus urbano de piso bajo | https://www.innerscene.com/tools/library/3d-parts/low-floor-city-bus-9e7ce899 | GLB | `res://assets/props/vehicles/city_bus.glb` | Solo automóviles, camionetas y vanes |
| Cartagena, Santa Marta | Buque portacontenedores | https://mint.gg/free-3d-models/cargo-container-ship | GLB | `res://assets/props/vehicles/cargo_ship.glb` | Casco modelado por código, a más de 200 m |
| Cali, Cartagena, Santa Marta | Palma | https://mint.gg/free-3d-models/palm-tree | GLB | `res://assets/props/colonial_port/palm.glb` | Palma modelada por código, hoja a hoja |

## Requieren cableado cuando existan

| Ciudad | Recurso | Página | Formato | Ruta destino |
|---|---|---|---|---|
| Todas | Motocicleta | https://www.innerscene.com/tools/library/3d-parts/adventure-motorcycle-3de675e4 | GLB | `res://assets/props/vehicles/motorcycle.glb` |
| Cali | Camión portacontenedor | https://mint.gg/free-3d-shipping-container-models | GLB | `res://assets/props/vehicles/container_truck.glb` |
| Medellín | Cabina de teleférico | Sin fuente CC0 confirmada | GLB | `res://assets/props/vehicles/cable_cabin.glb` |
| Cartagena | Grúa pórtico de muelle | Sin fuente CC0 confirmada | GLB | `res://assets/props/colonial_port/gantry_crane.glb` |

## Personaje y animación

El protagonista y los demás personajes ya son humanoides reales (Microsoft Rocketbox, MIT) con 81 huesos, 21 formas faciales y captura de movimiento. Falta esto, que exige cuenta o revisión tuya:

| Recurso | Fuente | Formato | Ruta destino |
|---|---|---|---|
| Teclear de pie, forzar cerradura, trepar valla | https://www.mixamo.com (cuenta Adobe) | FBX, sin piel, 30 fps | `res://assets/animations/` |
| Un protagonista propio | Tu elección | GLB humanoide en pose T | `res://assets/chars/protagonista.glb` |
| Voces | Grabación | OGG 48 kHz | `res://audio/voz/` |

`tools/sync_and_verify` lista lo que aparezca en `assets/chars` y `assets/animations` y valida que tenga esqueleto. El cambio de protagonista y los clips nuevos todavía no se conectan solos.
