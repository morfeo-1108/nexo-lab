#!/usr/bin/env python3
"""Genera data/world_regions.json (ciudades, misiones, objetivos) y data/story.json (archivo y 25 contratos). Editar aquí, no en los .json.
Posición: [lado, metros desde el borde de la avenida, z]. lado -1 = izquierda (oeste), 1 = derecha (este)."""
import json, os
D = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "data")
def o(kind, text, at=None, **k): d = dict(kind=kind, text=text, **k); d.update(at=at) if at else None; return d
def m(id, name, brief, objs, ev, reward="", flags=(), contract=""): return dict(id=id, name=name, brief=brief, objectives=objs, evidence=dict(title=ev[0], text=ev[1]), reward=reward, flags=list(flags), contract=contract)
R = []
# ------------------------------------------------------------------ FACATATIVÁ
R.append(dict(id="facatativa", name="Facatativá", act="Prólogo", place="Centro de Facatativá, entre la carrilera y el Parque Principal. Neblina, teja de barro y cable de poste a poste.", lonlat=[-74.355, 4.810], base="Taller Talero", base_at=[1, 4.0, -132.5], lots=[],
 spec=dict(seed=1537, hw=11.2, h=[6, 12], kit=[["apt", .5], ["fac", .2], ["plain", .3]], walls=["painted_plaster_wall", "plastered_wall_02", "brick", "red_brick_03"], tints=["e9dfca", "cfd8d2", "d9b98f", "b9c7cf", "e2c9a6", "ffffff"], photo=[], lit=.34, hor="5b5c60", top="10161f", fog="4a5358", day_fog=.14, dens=.0016, vol=.0062, rain=False, weather="niebla", lamp="ffb46a", hdri="altiplano_night/clarens_night_02", temp=8, trees=["tree_small_02"], palms=False, colonial=.25, ground="asphalt_02", walk="concrete_pavement_02", hour=5.75),
 missions=[
  m("f1", "Ruido en la línea", "El radio del banco lleva tres noches recibiendo una portadora que no debería existir. Encuentra de dónde sale.", [
    o("tune", "Sintoniza la portadora en el banco del taller", spot="banco", scene="base", level=1),
    o("leave", "Sal a la calle"),
    o("scan", "Lee la caja del Parque Principal con el analizador", [1, 101.8, -79], prop="power_box", time=2.5),
    o("interact", "Copia el firmware de la caja", [1, 101.8, -79], prop="power_box", anim="use_machine_01", time=3.0)],
    ("Firmware sin firma", "La caja del poste corre una imagen que ningún operador publicó. En la cabecera se lee NODO 0."), contract="surveillance"),
  m("f2", "El disco del repetidor", "El repetidor de la cerca guarda un disco con la llave. Dos hombres lo cuidan y ninguno es de la empresa de energía.", [
    o("goto", "Cruza la carrilera por la calle 7 y llega al repetidor", [-1, 36.0, -232], r=7),
    o("cut", "Abre el gabinete sin que te vean", [-1, 57.0, -246], prop="utility_box_02", stealth=1, guards=[[[-1, 41, -230], [-1, 41, -256], [-1, 49, -256]], [[-1, 63, -236], [-1, 51, -236], [-1, 51, -254]]], level=1),
    o("interact", "Saca el disco cifrado", [-1, 57.0, -246], prop="utility_box_02", anim="use_machine_01", time=2.5, stealth=1, keep_guards=1),
    o("evade", "Aléjate hasta perderlos", dist=48),
    o("base", "Lleva el disco al taller")],
    ("Disco del repetidor", "Un volumen cifrado y una etiqueta escrita a mano: J. M. Alguien lo escondió ahí para que lo encontraran."), contract="skeleton_key"),
  m("f3", "Canal a la capital", "El disco pide un enlace que en Facatativá nadie puede dar. En la salida a Villeta la antena sí engancha con Bogotá.", [
    o("trace", "Arma la ruta del volumen en el equipo del taller", spot="equipo", scene="base", level=1),
    o("leave", "Sal a la calle"),
    o("drive", "Conduce por la carrera 1 hasta la salida a Villeta", [1, 2.4, -404], r=12),
    o("tune", "Apunta la antena a Bogotá", [1, 3.4, -408], prop="antena", level=2),
    o("talk", "Responde la llamada", who="Abril Santacruz", lines=["No cuelgues. Llevo cuatro meses buscando ese disco.", "Soy Abril Santacruz. Lo que encontraste es el primer eslabón, no el último.", "Hace cuatro meses Bogotá falló cuarenta y siete minutos. La orden salió de tu repetidor.", "Hay un cuartel bajo los cerros. Trae el disco y te doy una mesa."])],
    ("Llave del canal", "El volumen abre con la llave de Julia Moncada, Operadora 00. La primera orden de aquella noche salió de Facatativá a las 23:12."), reward="Bogotá", contract="hot_paper")]))
# ------------------------------------------------------------------ BOGOTÁ
R.append(dict(id="bogota", name="Bogotá", act="Acto I", place="Centro, bajo los cerros. Ladrillo, oficinas y lluvia fría.", lonlat=[-74.072, 4.711], base="Cuartel subterráneo", base_at=[-1, 4.0, -38], lots=[[1, -2, "plaza"], [-1, -4, "parqueo"]],
 spec=dict(seed=47, hw=8.0, h=[15, 48], kit=[["apt", .55], ["fac", .45]], walls=["brick", "brick", "red_brick_03", "large_red_bricks", "concrete_wall_008"], tints=["ffffff", "e6d8cc", "d8c4b4", "c9cfd2"], photo=["Facade018B", "Facade020B", "Facade022B", "Facade024B", "Facade023B"], lit=.42, hor="655c55", top="141d29", fog="33404a", dens=.0034, vol=.012, rain=True, weather="lluvia", lamp="ffb066", hdri="urban_rain/cobblestone_street_night", temp=11, trees=["tree_small_02"], palms=False, colonial=0, ground="asphalt_02", walk="concrete_pavers_02", hour=23.2),
 missions=[
  m("b1", "Bajo los cerros", "Abril espera en el cuartel, detrás de una polisombra que nadie mira dos veces.", [
    o("goto", "Cruza la avenida hasta la obra tapada", [-1, 2.6, -38], r=4),
    o("base", "Entra al cuartel"),
    o("npc", "Habla con Abril", who="abril", scene="base", lines=["Llegaste con el disco y sin compañía. Bien.", "Moncada firmó un ejercicio contra catorce máquinas. Alguien lo corrió contra la ciudad entera.", "Siéntate en un equipo y móntalo. Quiero ver qué dice antes de creerle a nadie."]),
    o("trace", "Monta el disco en un equipo del cuartel", spot="equipo", scene="base", level=2)],
    ("Alcance ampliado", "La orden se firmó para catorce máquinas. Se ejecutó contra dieciséis millones: alguien borró un número."), contract="data_theft"),
  m("b2", "El piso que no figura", "Una fiduciaria pagó el alquiler de los nodos. Su conmutador está en la calle, detrás de cámaras privadas.", [
    o("goto", "Acércate a la torre de la fiduciaria", [1, 3.0, -212], r=8),
    o("scan", "Identifica las tres cajas del edificio", [1, 2.2, -204], prop="utility_box_01", time=2.2, extra=[[1, 2.2, -216], [1, 2.2, -228]], stealth=1, guards=[[[1, 1.4, -200], [1, 1.4, -232]], [[1, 3.2, -240], [1, 3.2, -210]]]),
    o("trace", "Sigue los fondos desde la caja viva", [1, 2.2, -228], prop="utility_box_01", stealth=1, keep_guards=1, level=2),
    o("evade", "Sal del perímetro", dist=42)],
    ("Tres billeteras, un origen", "Los pagos a los nodos salen de Consorcio Meridiano. Empezaron antes de aquella noche."), contract="record_tampering"),
  m("b3", "El mensajero", "Un correo recoge una copia física cada noche. No lo detengas: síguelo y mira dónde la deja.", [
    o("tailcar", "Sigue la camioneta sin pegarte ni perderla", model="car_minivan", meters=190),
    o("interact", "Revisa la caja que dejó en el parqueadero", [-1, 16, -222], prop="wooden_crate_01", anim="use_machine_01", time=2.5),
    o("base", "Vuelve al cuartel"),
    o("npc", "Entrega la copia a Teo", who="teo", scene="base", lines=["Esto no es una copia de seguridad. Es una lista de entregas.", "Cada jueves, a Medellín. Firma una empresa de refrigeración que no vende neveras.", "Si vas, mira el consumo. El calor no se puede esconder."])],
    ("Guía de remisión", "La copia viaja a Medellín cada jueves. Quien firma el recibo usa las iniciales de una empresa de refrigeración."), reward="Medellín", contract="evidence_plant")]))
# ------------------------------------------------------------------ MEDELLÍN
R.append(dict(id="medellin", name="Medellín", act="Acto II", place="Las laderas, el viaducto y el cable. Miles de ventanas mirando al mismo valle.", lonlat=[-75.564, 6.244], base="Cuarto de máquinas", base_at=[-1, 4.0, -22], lots=[[1, -3, "nave"], [-1, -2, "plaza"]],
 spec=dict(seed=1675, hw=8.0, h=[12, 39], kit=[["fac", .55], ["apt", .45]], walls=["red_brick_03", "large_red_bricks", "brick", "rough_plaster_brick_02"], tints=["ffffff", "f0d6c2", "e2c0a8", "d8d0c6"], photo=["Facade018B", "Facade022B", "Facade020B"], lit=.5, hor="6e5a4a", top="141d2e", fog="3b4148", dens=.0022, vol=.008, rain=False, weather="nublado", lamp="ffc182", hdri="urban_rain/potsdamer_platz", temp=21, trees=["tree_small_02", "pachira_aquatica_01"], palms=False, colonial=0, ground="asphalt_02", walk="brick_pavement_02", hour=18.35),
 missions=[
  m("m1", "Consumo fantasma", "Una cuadra gasta como un barrio entero. Mide las cajas hasta dar con la que miente.", [
    o("scan", "Mide las tres cajas de la cuadra", [1, 1.8, -96], prop="utility_box_02", time=2.4, extra=[[1, 1.8, -118], [-1, 1.8, -88]]),
    o("tune", "Aísla la carga anómala", [1, 1.8, -118], prop="utility_box_02", level=2)],
    ("Curva de carga", "La nave de refrigeración no enfría nada. Toda su energía entra a máquinas de cálculo."), contract="phishing_campaign"),
  m("m2", "La granja", "Doscientas máquinas detrás de una persiana. Corta la energía y llévate las credenciales antes de que arranque la planta.", [
    o("goto", "Busca la entrada de la nave", [1, 8.0, -164], r=6),
    o("cut", "Baja los interruptores del tablero", [1, 31.0, -150], prop="power_box", stealth=1, guards=[[[1, 12, -178], [1, 30, -178]], [[1, 14, -148], [1, 14, -170]], [[1, 32, -172], [1, 32, -156]]], level=2, power=[1]),
    o("interact", "Saca las credenciales del puerto", [1, 36.0, -166], prop="utility_box_01", anim="use_machine_01", time=3.0, stealth=1, keep_guards=1),
    o("evade", "Sal antes de que vuelva la luz", dist=50)],
    ("Credenciales del puerto", "Accesos a la operación portuaria de Cartagena, a nombre de una carga que primero pasa por Cali."), contract="chain_trace"),
  m("m3", "Cable arriba", "El operador de la granja corre hacia la estación. Es el único que ha visto a quien paga.", [
    o("chase", "Alcanza al operador", [-1, 2.6, -60], dist=150, model="male_adult_12"),
    o("talk", "Escúchalo", who="Operador de la granja", lines=["Yo solo cambio discos. Me pagan por no preguntar.", "La carga no se mueve por red. Se mueve en camión, desde Cali.", "Pregunten por el despachador del patio. Él decide qué contenedor sale sin sello."]),
    o("base", "Vuelve al cuarto de máquinas")],
    ("Nombre del patio", "El hardware alterado sale de un patio de carga en Cali, en contenedores sin sello de aduana."), reward="Cali", contract="financial_intel")]))
# ------------------------------------------------------------------ CALI
R.append(dict(id="cali", name="Cali", act="Acto III", place="Avenidas anchas, separador con palmas y calor hasta la medianoche.", lonlat=[-76.532, 3.437], base="Bodega Pacífico", base_at=[-1, 4.0, -22], lots=[[1, -3, "patio"], [-1, -4, "parqueo"], [-1, -1, "plaza"]],
 spec=dict(seed=1536, hw=12.5, h=[6, 27], kit=[["plain", .35], ["apt", .4], ["fac", .25]], walls=["white_stucco", "painted_plaster_wall", "concrete_wall_003", "brick"], tints=["fff4dc", "f7dcae", "f1c79a", "dfe9e4", "ffffff"], photo=["Facade021B", "Facade019B"], lit=.46, hor="8a5e3c", top="1a2238", fog="5b4a3e", dens=.0018, vol=.006, rain=False, weather="despejado", lamp="ffce94", hdri="coastal_night/blue_lagoon_night", temp=27, trees=["pachira_aquatica_01", "tree_small_02"], palms=True, colonial=0, ground="asphalt_02", walk="concrete_pavement_02", hour=18.0),
 missions=[
  m("c1", "Carga sin sello", "Cuatro contenedores en el patio. Uno no debería estar ahí.", [
    o("drive", "Conduce hasta el patio de carga", [1, 3.0, -164], r=11),
    o("scan", "Lee las placas de los contenedores", [1, 14.0, -150], prop="none", time=2.4, extra=[[1, 24.0, -150], [1, 24.0, -178]], stealth=1, guards=[[[1, 10, -142], [1, 34, -142]], [[1, 18, -164], [1, 36, -164], [1, 36, -182]]]),
    o("match", "Encuentra la remisión alterada", [1, 24.0, -178], prop="none", stealth=1, keep_guards=1, level=1)],
    ("Contenedor MRDU 470047", "Peso declarado: repuestos. Peso real: tarjetas de red con el firmware de Facatativá ya grabado."), contract="cold_trail"),
  m("c2", "Interceptar", "El camión sale vacío y la carga se va en una camioneta. Todavía se puede alcanzar.", [
    o("pursue", "Alcanza la camioneta y mantente pegado", model="car_pickup", hold=5.0),
    o("interact", "Marca la carga con un rastreador", at_target=1, prop="none", anim="use_machine_01", time=2.0),
    o("evade", "Aléjate sin que te sigan", dist=40)],
    ("Rastreador activo", "La carga ya reporta. Va hacia el norte, a un muelle con cámaras propias."), contract="blackout"),
  m("c3", "El intermediario", "El despachador camina a la misma hora hacia la misma banca. Hoy alguien lo espera.", [
    o("tail", "Sigue al despachador a distancia", [-1, 2.8, -44], meters=95, model="male_adult_14"),
    o("scan", "Graba la conversación", at_target=1, prop="none", time=5.0),
    o("base", "Vuelve a la bodega")],
    ("Voz del intermediario", "Menciona un barco sin nombre y una fecha. El barco fondea en Cartagena y nunca entra en la lista."), reward="Cartagena", contract="postal_infection")]))
# ------------------------------------------------------------------ CARTAGENA
R.append(dict(id="cartagena", name="Cartagena", act="Acto IV", place="La muralla, los balcones y el puerto detrás. Un barco que no figura en la lista.", lonlat=[-75.514, 10.391], base="Casa del balcón", base_at=[-1, 4.0, -22], lots=[[-1, -2, "plaza"], [1, -1, "muralla"], [1, -2, "muralla"], [1, -3, "aduana"], [1, -4, "muralla"], [1, 0, "muralla"], [1, 1, "muralla"], [1, -5, "muralla"], [1, -6, "muralla"], [1, -7, "muralla"], [1, -8, "muralla"], [1, -9, "muralla"], [1, 2, "muralla"]],
 spec=dict(seed=1533, hw=5.0, h=[6, 9], kit=[["col", 1.0]], walls=["white_stucco", "painted_plaster_wall", "plastered_wall_02"], tints=["f0b04a", "e58a5c", "f3e6cc", "7fb0b4", "d9695a", "e9c766", "a9c3a0"], photo=[], lit=.5, hor="4d5364", top="101828", fog="35454c", dens=.0020, vol=.010, rain=False, weather="nublado", lamp="ffbf73", hdri="coastal_night/blue_lagoon_night", temp=29, trees=["pachira_aquatica_01"], palms=True, colonial=1, ground="cobblestone_floor_04", walk="stone_pavers", hour=19.1, water=True),
 missions=[
  m("t1", "Aduana", "La carga de Cali ya está en el sistema con otro nombre. Hay que verla antes del cambio de turno.", [
    o("goto", "Llega a la casa de aduana", [1, 4.0, -160], r=6),
    o("match", "Audita los manifiestos en la terminal", [1, 9.0, -150], prop="utility_box_01", stealth=1, guards=[[[1, 5, -142], [1, 5, -178]], [[1, 14, -176], [1, 14, -146]]], level=2),
    o("evade", "Sal de la aduana", dist=36)],
    ("Manifiesto doble", "El mismo contenedor figura dos veces: una en el patio y otra a bordo de un barco sin nombre."), contract="dead_air"),
  m("t2", "Ruta de contenedores", "Tres antenas del puerto hablan con el barco. Sin ellas se queda sordo.", [
    o("scan", "Localiza las antenas de la muralla", [1, 6.0, -60], prop="antena", time=2.4, extra=[[1, 6.0, -108], [1, 6.0, -222]]),
    o("tune", "Clona la portadora de la última antena", [1, 6.0, -222], prop="antena", level=3),
    o("base", "Lleva la muestra a la casa del balcón")],
    ("Portadora del barco", "El barco retransmite el Ejercicio 47 con el alcance ya ampliado. Lleva cuatro meses haciéndolo."), contract="bent_pipe"),
  m("t3", "Barco fantasma", "Corta el enlace desde la muralla y obliga al barco a levar ancla. Va a ir a donde tenga cable.", [
    o("trace", "Prepara el corte en el equipo", spot="equipo", scene="base", level=3),
    o("leave", "Sal a la calle"),
    o("cut", "Corta el enlace en la muralla", [1, 6.0, -108], prop="utility_box_02", stealth=1, guards=[[[1, 3.5, -92], [1, 3.5, -126]], [[-1, 2.5, -120], [-1, 2.5, -94]]], level=3, power=[2]),
    o("evade", "Piérdete en las calles", dist=46)],
    ("Rumbo del barco", "Sin enlace, el barco navega a Santa Marta. Allí termina el cable submarino que usó Meridiano."), reward="Santa Marta", contract="ddos_world")]))
# ------------------------------------------------------------------ SANTA MARTA
R.append(dict(id="santa_marta", name="Santa Marta", act="Acto V", place="La bahía, el muelle y la sierra encima. Aquí el cable sale del continente.", lonlat=[-74.199, 11.241], base="Estación del faro", base_at=[-1, 4.0, -22], lots=[[1, -9, "playa"], [1, -8, "playa"], [1, -7, "playa"], [1, -6, "playa"], [1, -5, "playa"], [1, -4, "estacion"], [1, -3, "playa"], [1, -2, "muelle"], [1, -1, "playa"], [1, 0, "playa"], [1, 1, "playa"], [1, 2, "playa"], [-1, -2, "plaza"]],
 spec=dict(seed=1525, hw=6.5, h=[6, 21], kit=[["plain", .4], ["col", .35], ["apt", .25]], walls=["white_stucco", "painted_plaster_wall", "blue_plaster_weathered"], tints=["fbf3e2", "f4d9a8", "cfe3e2", "f0b890", "ffffff"], photo=["Facade021B"], lit=.44, hor="3f5a72", top="0c1626", fog="38505c", dens=.0020, vol=.009, rain=False, weather="despejado", lamp="ffd9a0", hdri="coastal_night/blue_lagoon_night", temp=28, trees=["pachira_aquatica_01"], palms=True, colonial=.4, ground="worn_asphalt", walk="stone_pavers", hour=4.7, water=True),
 missions=[
  m("s1", "Boyas apagadas", "Tres luces de la bahía no son boyas. Marcan por dónde entra el cable.", [
    o("goto", "Camina hasta la punta del muelle", [1, 46.0, -88], r=6),
    o("scan", "Marca las tres luces desde el muelle", [1, 78.0, -60], prop="boya", time=2.6, far=60, extra=[[1, 86.0, -96], [1, 74.0, -130]]),
    o("tune", "Escucha el cable", [1, 45.0, -88], prop="antena", level=3)],
    ("Trazado del cable", "El tramo final no pertenece a ninguna empresa. Sube a la estación costera, detrás de la playa."), contract="swift_redirect"),
  m("s2", "Punto de salida", "La estación costera es la salida de todo. Entra, baja los tres circuitos y deja constancia.", [
    o("goto", "Acércate a la estación costera", [1, 6.0, -224], r=7),
    o("cut", "Baja los circuitos del cable", [1, 24.0, -214], prop="utility_box_02", stealth=1, guards=[[[1, 9, -206], [1, 9, -240]], [[1, 18, -238], [1, 34, -238]], [[1, 32, -208], [1, 20, -208]]], level=3, power=[3]),
    o("trace", "Copia la cadena de mando", [1, 30.0, -226], prop="utility_box_01", stealth=1, keep_guards=1, level=3),
    o("evade", "Sal hacia la playa", dist=44)],
    ("Cadena de mando", "Tres minutos llevan la firma de Abril. Los cuarenta y cuatro siguientes, la de Meridiano."), contract="atm_cashout"),
  m("s3", "La última firma", "Alguien cortó a mano aquella noche, al pie de tu repetidor. Está sentada frente al mar.", [
    o("npcstreet", "Habla con la mujer del muelle", [1, 20.0, -84], who="Julia Moncada", model="business_female_01", lines=["Tardaste. Te dejé el disco donde lo hallaría alguien que arregla radios.", "Vi crecer el alcance en la pantalla. Corrí al repetidor y corté el cable con las manos.", "Los primeros tres minutos fueron de Abril. Quería una demostración, no un crimen.", "Lo demás lo compró Meridiano. Ya tienes las dos firmas: tú decides cuál entregas."]),
    o("choice", "Decide qué expediente se firma")],
    ("Expediente 47", "Veinticinco eslabones, seis ciudades y una cadena de mando con nombre."), reward="Final", contract="fraud_case")]))
W = dict(version=1, project="Proyecto Cordilleras", node="Nodo 0", start="facatativa", order=[r["id"] for r in R], regions=R)
# ------------------------------------------------------------------ ARCHIVO Y CONTRATOS
C = []
def camp(num, name, env, premise, closing, ms): r = next(x for x in R if x["id"] == env); C.append(dict(id=env, num=num, name=name, city=r["name"], env=env, place=r["place"], premise=premise, closing=closing, missions=[dict(id=a, minute=mi, hook=h, clue=c) for a, mi, h, c in ms]))
camp("0", "Nodo 0", "facatativa", "Un repetidor de la Sabana lleva cuatro meses hablando solo. La primera orden de la noche en que falló Bogotá salió de aquí.", "Moncada dejó el disco en el repetidor. No empezó los cuarenta y siete minutos: los terminó.", [
 ("surveillance", 0, "Primero un dato, no una teoría: qué servicio contestó cuando se apagó el alumbrado de Bogotá.", "El primer puerto en responder no era de la ciudad. Era de un repetidor en Facatativá."),
 ("phone_jobs", 13, "El teléfono de laboratorio de Moncada sigue en una caja. Haz el diagnóstico completo.", "A las 23:12 estaba al pie del repetidor. No pudo ejecutar nada desde el cuartel."),
 ("skeleton_key", 39, "El disco pide una clave señuelo. Nadie explica qué abre.", "No abre ningún servidor. Es la combinación del gabinete del repetidor."),
 ("hot_paper", 40, "En una cola de impresión quedó un documento sin recoger.", "Es la orden original, en papel y firmada. El alcance dice /28.")])
camp("I", "Inventario de daños", "bogota", "Bogotá falló en el orden exacto de un ejercicio de NEXO. Antes de buscar a un culpable hay que saber qué pasó, y en qué orden.", "El ejercicio salió del laboratorio, pero Julia Moncada no lo sacó. Alguien quiso que lo pareciera.", [
 ("data_theft", 2, "Un archivo salió hacia un buzón y nadie lo reclamó. Repite la entrega y mira quién firma el recibo.", "Era la carátula del Ejercicio 47. El buzón estaba registrado a nombre de NEXO."),
 ("record_tampering", 5, "Hay dos versiones de la misma orden. Teo necesita verlas una junto a la otra, antes y después.", "La orden se editó después de firmada. Entre una versión y otra cambia un solo carácter."),
 ("evidence_plant", 7, "La prueba contra Moncada apareció demasiado rápido. Coloca un marcador igual y sigue su custodia.", "El marcador que la señalaba se puso cuando ya había vuelto la luz."),
 ("server_crash", 9, "Los semáforos cayeron a las 23:21. Tumba el servicio de prueba y cronometra cuánto tarda en volver.", "La caída traía su propia recuperación. Quien la escribió quería que la ciudad despertara."),
 ("data_destruction", 11, "Faltan registros. Borra un juego desechable y recupéralo, para saber qué huella deja el borrado.", "No se perdió la noche entera. Se borraron tres minutos: de 23:12 a 23:15.")])
camp("II", "Señal humana", "medellin", "Un sistema no se deja convencer; una persona sí. La puerta del Ejercicio 47 la abrió alguien que creyó estar haciendo su trabajo.", "Hay dinero detrás y tiene nombre: Consorcio Meridiano, el cliente que encargó el ejercicio.", [
 ("phishing_campaign", 16, "Ensaya el correo que abrió la puerta, contra buzones nuestros y cuentas inventadas.", "La plantilla era auténtica. Llevaba la firma de la dirección de NEXO."),
 ("chain_trace", 19, "Alguien cobró. Sigue las transacciones en la cadena de prueba y dibuja el recorrido.", "Tres billeteras, un solo origen. Los pagos se hicieron antes de aquella noche."),
 ("identify_target", 22, "Los indicadores apuntan a un perfil. Averigua si detrás hay alguien.", "El perfil no existe. Está hecho con las costumbres de tres personas, y una escribe como Abril."),
 ("financial_intel", 24, "Compara el flujo de dinero con el reloj de la noche.", "Hay dos planes montados uno sobre otro. El primero termina en el minuto tres.")])
camp("III", "Carga en tránsito", "cali", "El firmware no viajó por la red. Viajó en cajas, por carretera, con papeles en regla.", "La carga termina en un puerto. El despachador nunca supo qué movía; el que firmaba sí.", [
 ("cold_trail", 41, "Sigue un nombre por la zona DNS de entrenamiento hasta la máquina que contesta.", "El dominio es de Meridiano. Lo registraron el mismo día que contrató a NEXO."),
 ("blackout", 43, "Dispara la alarma del PLC simulado y mira quién más la oye.", "La alarma de esa noche la dio Moncada. Quería que alguien cortara a mano."),
 ("grinder", 45, "Recorre los sensores sin sacar la planta de su estado seguro.", "Un interruptor se bajó a mano a las 23:57. En el turno hay una firma: J. M."),
 ("postal_infection", 32, "Llegó una memoria USB por mensajería. Ábrela en el sandbox, nunca fuera.", "El remitente éramos nosotros. Salió por el correo interno del cuartel.")])
camp("IV", "Ruido de fondo", "cartagena", "Mientras todos miraban lo que se apagaba, algo salió por el puerto. El ruido era para que nadie lo oyera.", "La orden ampliada entró por el puerto, pero nació en el cuartel. Quien la amplió sigue dentro.", [
 ("dead_air", 26, "Escucha la grabación de las 23:38. Durante dos minutos no hay nada.", "El silencio tenía ritmo. Era una cuenta atrás."),
 ("bent_pipe", 28, "Una muestra de satélite grabada en la bahía. Demodúlala y busca nuestro formato.", "Un barco fondeado retransmitía el Ejercicio 47, con el alcance ya ampliado."),
 ("ddos_world", 30, "Repite la avalancha a escala de laboratorio y mira qué deja de verse.", "La avalancha tapaba una sola conexión, hacia Santa Marta."),
 ("asset_recruit", 34, "Alguien preparó una evaluación de riesgo interno. Averigua a quién describe.", "El perfil es el tuyo, con fecha anterior a tu contrato. Ya tenían a quién culpar la próxima vez."),
 ("covert_op", 36, "Audita la red inalámbrica del cuartel, tal como estaba aquella noche.", "El último equipo que se autenticó fue el de Abril Santacruz.")])
camp("V", "La última firma", "santa_marta", "Queda saber para qué. Una ciudad entera a oscuras fue el telón de una sola orden de transferencia.", "El expediente está completo. Falta decidir hasta dónde llega.", [
 ("swift_redirect", 37, "Simula la orden de las 23:49 y detéctala antes de que se liquide.", "Fue una sola transferencia. Los otros veinticuatro eslabones existían para taparla."),
 ("atm_cashout", 38, "Haz el ejercicio del switch virtual: por qué los cajeros entregaron billetes a las 23:50.", "Para que hubiera gente en la calle y nadie delante de un monitor."),
 ("fraud_case", 47, "Reúne los veinticinco eslabones en un expediente. Teo lo imprime; Abril espera en la mesa.", "Los tres primeros minutos son de Abril. Los cuarenta y cuatro siguientes, de Meridiano.")])
S = dict(version=2, logline="Un repetidor en Facatativá lleva cuatro meses hablando solo. La red que cuelga de él cruza seis ciudades y termina en el mar.",
 world=dict(night_start="23:12", night_end="23:59", exercise="Ejercicio 47", scope_signed="10.47.0.0/28", scope_run="10.0.0.0/8"),
 cast=[dict(name="Operador 01", role="Tú", text="Analista de campo. Arregla radios y enrutadores en un taller de Facatativá, y sabe cuándo un equipo miente."),
  dict(name="Abril Santacruz", role="Dirección de NEXO", text="Firma los alcances. Reabrió el cuartel con una sola condición: nada se ejecuta sin autorización escrita."),
  dict(name="Teo Rangel", role="Laboratorio", text="Construye las réplicas. Confía más en una copia bien hecha que en un testigo."),
  dict(name="Julia Moncada", role="Operadora 00", text="Firmó el Ejercicio 47. Desapareció esa misma noche."),
  dict(name="Consorcio Meridiano", role="El cliente", text="Encargó el ejercicio, lo pagó por adelantado y nunca pidió el informe.")],
 campaigns=C,
 truth="Abril borró un número. Convencida de que una ciudad que nunca se ha quedado a oscuras no paga por velas, convirtió el /28 en /8 para una demostración de tres minutos, y después borró esos tres minutos. Meridiano lo sabía de antemano: usó los cuarenta y cuatro restantes para mover una sola transferencia. Moncada vio crecer el alcance desde Facatativá y cortó a mano, en el minuto cuarenta y siete.",
 endings=[dict(id="completo", name="Las dos firmas", text="Firmas los cuarenta y siete minutos. Meridiano cae y NEXO cierra. Abril recoge su abrigo, deja las llaves en la mesa y te da las gracias. Moncada vuelve a la Sabana en bus, de día. En el taller, el radio por fin está en silencio."),
  dict(id="meridiano", name="Solo Meridiano", text="Firmas la parte de Meridiano. NEXO sigue abierto. En el expediente faltan tres minutos, y ahora los has borrado tú. Teo guarda una copia sin decirte dónde. En el taller, el radio vuelve a encenderse.")],
 intro=[dict(a=1.5, b=6.5, k="tag", t="FACATATIVÁ   05:20"), dict(a=7.2, b=13.2, k="line", t="Hay un repetidor en la Sabana que lleva cuatro meses hablando solo."),
  dict(a=14.4, b=19.0, k="tag", t="BOGOTÁ, CUATRO MESES ANTES   23:12"), dict(a=20.0, b=25.0, k="line", t="La capital falló durante cuarenta y siete minutos."),
  dict(a=26.0, b=29.6, k="line", t="La primera orden no salió de ninguna torre."), dict(a=31.5, b=36.0, k="line", t="Salió de un poste, en un pueblo frío."),
  dict(a=36.8, b=41.0, k="line", t="Lo encontró alguien que arregla radios."), dict(a=43.0, b=47.4, k="line", t="Detrás había un ejercicio. Con alcance y con firma."),
  dict(a=56.6, b=59.2, k="line", t="Alguien borró un número."), dict(a=59.5, b=62.6, k="line", t="De catorce máquinas a dieciséis millones."),
  dict(a=64.5, b=69.5, k="line", t="La red cruza seis ciudades y termina en el mar."), dict(a=70.2, b=75.2, k="line", t="Empieza aquí. En el Nodo 0."), dict(a=84.5, b=91.0, k="line", t="Proyecto Cordilleras.")])
for n, d in (("world_regions", W), ("story", S)): json.dump(d, open(os.path.join(D, n + ".json"), "w"), ensure_ascii=False, indent=1)
ms = [x for c in C for x in c["missions"]]; print("contratos", len(ms), len({x["id"] for x in ms}), "minutos", len({x["minute"] for x in ms})); print("regiones", len(R), "misiones", sum(len(r["missions"]) for r in R), "objetivos", sum(len(q["objectives"]) for r in R for q in r["missions"]))
