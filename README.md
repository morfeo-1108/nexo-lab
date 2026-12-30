# NEXO//LAB

**Juego 3D de investigación y seguridad informática ambientado en Colombia.** Hecho en Godot 4.7.2 para Windows.

![Patio de la cooperativa, en Facatativá](docs/img/patio.jpg)

Arreglas radios en un taller de Facatativá. Hace cuatro meses Bogotá se quedó a oscuras durante cuarenta y siete minutos, y desde entonces una antena del pueblo habla sola. Anoche te habló a ti.

Esa noche es el hilo que une seis ciudades, pero no es el único caso. Una lechera, una emisora, un colegio y una notaría necesitan a alguien que sepa mirar aparatos y no haga demasiadas preguntas. Lo que informas, y lo que te callas, tiene consecuencias.

## Jugar

1. Entra a **[Releases](../../releases/latest)** y descarga `NEXO_LAB.zip` (unos 580 MB).
2. Haz clic derecho, **Extraer todo**.
   No uses el botón verde **Code**: ese baja el proyecto para editar, no el juego.
3. Abre `NEXO_LAB.exe`.

`NEXO_LAB.exe`, `NEXO_LAB_modelos.pck` y `NEXO_LAB_texturas.pck` deben quedar en la misma carpeta. El juego no tiene firma digital: si Windows muestra una advertencia, entra en **Más información** y luego en **Ejecutar de todas formas**.

**Requisitos:** Windows 10 u 11 de 64 bits y una tarjeta gráfica con Vulkan. Si va lento, entra en **Ajustar a mi PC** en el menú principal.

### Controles

| Tecla | Acción | Tecla | Acción |
|---|---|---|---|
| WASD | Caminar | F | Subir o bajar del carro o la moto |
| Mayús / Ctrl | Correr / sprint | K | Trabajar: domicilios o carreras |
| C | Agacharse | J | Alternar entre misión y encargo |
| Espacio | Saltar | T / B | Taxi / bomberos |
| E | Usar, hablar | M | Mapa y viajes |
| V | Primera persona | Esc | Pausa, cuaderno y ajustes |

En un aparato: clic, o flechas y E. Esc lo deja para después.

## Qué hay en la versión 0.6

**Facatativá**, el primer módulo completo:

- **Intro narrado** y tres misiones con voces en español.
- **Un pueblo sobre planos reales**: vías, construcciones, parque, catedral y estación en su sitio.
- **Oficios con función en la historia**: domicilios y carreras que dan testimonios, patrulla, bomberos y taxi.
- **Cuatro encargos**, cada uno con un aparato que existe en la vida real, un giro y una decisión.

| Encargo | Cliente | Aparato |
|---|---|---|
| Leche fría | Una cooperativa lechera | Analizador de red portátil |
| Al aire | El locutor de la emisora | Bolsa de Faraday y equipo de extracción |
| Nota al margen | La rectora de un colegio | Lector de tarjetas de proximidad |
| Dos veces la misma casa | Una notaria | Portátil con cable de consola |

| | |
|---|---|
| ![Analizador](docs/img/analizador.jpg) | ![Extracción](docs/img/faraday.jpg) |
| ![Lector](docs/img/lector.jpg) | ![Consola](docs/img/consola.jpg) |
| ![Parque Principal](docs/img/parque.jpg) | ![El taller](docs/img/taller.jpg) |

Las capturas salen del motor del juego. Las de la ciudad se hicieron en calidad gráfica baja.

## Estado de las ciudades

| Ciudad | Misiones | Estado |
|---|---|---|
| Facatativá | 3, más 4 encargos | Módulo completo |
| Bogotá | 3 | Jugable, en versión anterior. Es el próximo módulo |
| Medellín | 3 | Jugable, en versión anterior. Falta la misión de deepfake |
| Cali | 3 | Jugable, en versión anterior |
| Cartagena | 3 | Jugable, en versión anterior. Falta la misión del dron |
| Santa Marta | 3 | Jugable, en versión anterior |

### Por comprobar

- Fluidez en una tarjeta gráfica real y una partida completa en Windows.
- La mayoría de las fachadas de Facatativá son típicas de la zona, no copia de cada casa.
- Permiso de uso de los planos oficiales (ver Licencias).

## Abrir el proyecto

1. Instala [Godot 4.7.2](https://godotengine.org/download).
2. Clona este repositorio.
3. En Godot, **Importar** y elige `project.godot`. La primera importación tarda varios minutos.

| Carpeta | Contenido |
|---|---|
| `nexo/` | Mundo, ciudades, personajes, tráfico, oficios, encargos y aparatos |
| `systems/narrative/` | Campaña, misiones, vigilantes e instrumentos |
| `scripts/` | Terminal de contratos del taller |
| `data/` | Misiones, encargos, textos de voz y planos de las ciudades |
| `assets/`, `chars/`, `tex/` | Modelos, texturas y personajes |
| `audio/` | Efectos, música y voces |
| `tools/` | Generadores de ciudad, voces y conversión de modelos |
| `tests/` | Pruebas automáticas que juegan el juego |

Pruebas sin pantalla:

```sh
godot --headless --path . --fixed-fps 60 res://tests/gadget.tscn
godot --headless --path . --fixed-fps 60 res://tests/play.tscn -- city=facatativa script=contratos sin_guardar
godot --headless --path . --fixed-fps 60 res://tests/campaign.tscn
```

## Ficción

Los casos, clientes, datos y direcciones de red de las misiones y los encargos son inventados. El juego no enseña a atacar sistemas ajenos. La terminal de contratos del taller incluye una comprobación de red que solo funciona contra direcciones privadas que tú mismo autorizas.

## Licencias

El detalle, archivo por archivo, está en [assets/LICENSES.md](assets/LICENSES.md). Lo principal:

- Motor Godot (MIT). Personajes Microsoft Rocketbox (MIT). Voces sintéticas con Kokoro-82M (Apache 2.0).
- Texturas y objetos de Poly Haven y ambientCG (CC0). Vehículos de calle y perro (CC BY 4.0, con sus autores).
- Vías y nombres: © colaboradores de OpenStreetMap (ODbL).
- **Pendiente:** las construcciones y la cartografía de Facatativá vienen de la Agencia Catastral de Cundinamarca y del IGAC, sin licencia declarada. Hay que obtener permiso antes de publicar o vender el juego. Por eso este repositorio es privado.

Este repositorio no concede licencia de uso sobre el código ni la historia.
