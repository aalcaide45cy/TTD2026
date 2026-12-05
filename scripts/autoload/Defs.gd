extends Node
## Definiciones de datos del juego: eras, cargas, industrias, infraestructuras y vehículos.
## Todo el contenido es original y data-driven: añadir un vehículo o industria nuevo
## solo requiere añadir una entrada aquí (y opcionalmente un sprite en assets/sprites).

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)] # N E S W (en rejilla)
const DIR_BITS := [1, 2, 4, 8]

static func opposite(d: int) -> int:
	return (d + 2) % 4

# ---------------------------------------------------------------- ERAS
const ERAS := [
	{"name": "Era de los caballos", "from": 1830, "color": Color("c8a46a")},
	{"name": "Era del vapor", "from": 1870, "color": Color("9a8c7a")},
	{"name": "Era del motor", "from": 1910, "color": Color("b0743c")},
	{"name": "Era del reactor", "from": 1950, "color": Color("4e8fc0")},
	{"name": "Era digital", "from": 1990, "color": Color("3fb8a4")},
	{"name": "Era futura", "from": 2030, "color": Color("b05fe0")},
]

static func era_of_year(y: int) -> int:
	var e = 0
	for i in ERAS.size():
		if y >= ERAS[i].from:
			e = i
	return e

# ---------------------------------------------------------------- CARGAS
# pay: pago base por unidad y casilla; days: días antes de que empiece a perder valor
const CARGO := {
	"passengers": {"name": "Pasajeros", "cls": "pass", "pay": 0.62, "days": 12, "color": Color("f2f2f2"), "unit": "pasajeros"},
	"mail": {"name": "Correo", "cls": "mail", "pay": 0.95, "days": 10, "color": Color("f0d040"), "unit": "sacas"},
	"coal": {"name": "Carbón", "cls": "bulk", "pay": 0.55, "days": 40, "color": Color("303030"), "unit": "toneladas"},
	"wood": {"name": "Madera", "cls": "piece", "pay": 0.52, "days": 35, "color": Color("8a5a2b"), "unit": "toneladas"},
	"grain": {"name": "Grano", "cls": "bulk", "pay": 0.58, "days": 20, "color": Color("e8c860"), "unit": "toneladas"},
	"livestock": {"name": "Ganado", "cls": "live", "pay": 0.70, "days": 10, "color": Color("c08060"), "unit": "cabezas"},
	"stone": {"name": "Piedra", "cls": "bulk", "pay": 0.45, "days": 60, "color": Color("a0a0a0"), "unit": "toneladas"},
	"iron_ore": {"name": "Mineral de hierro", "cls": "bulk", "pay": 0.52, "days": 45, "color": Color("a05030"), "unit": "toneladas"},
	"steel": {"name": "Acero", "cls": "piece", "pay": 0.72, "days": 30, "color": Color("7090b0"), "unit": "toneladas"},
	"goods": {"name": "Mercancías", "cls": "piece", "pay": 0.88, "days": 15, "color": Color("d06aa0"), "unit": "cajas"},
	"food": {"name": "Alimentos", "cls": "piece", "pay": 0.80, "days": 8, "color": Color("60c060"), "unit": "toneladas"},
	"oil": {"name": "Petróleo", "cls": "liquid", "pay": 0.60, "days": 40, "color": Color("202020"), "unit": "miles de litros"},
	"fuel": {"name": "Combustible", "cls": "liquid", "pay": 0.78, "days": 25, "color": Color("e07020"), "unit": "miles de litros"},
	"chemicals": {"name": "Químicos", "cls": "liquid", "pay": 0.85, "days": 20, "color": Color("80e0d0"), "unit": "miles de litros"},
	"rare_metals": {"name": "Tierras raras", "cls": "bulk", "pay": 0.95, "days": 40, "color": Color("9070c0"), "unit": "toneladas"},
	"electronics": {"name": "Electrónica", "cls": "piece", "pay": 1.25, "days": 12, "color": Color("40a0f0"), "unit": "cajas"},
	"lithium": {"name": "Litio", "cls": "bulk", "pay": 0.98, "days": 40, "color": Color("e0e0ff"), "unit": "toneladas"},
	"batteries": {"name": "Baterías", "cls": "piece", "pay": 1.30, "days": 20, "color": Color("50e070"), "unit": "cajas"},
	"hydrogen": {"name": "Hidrógeno", "cls": "liquid", "pay": 1.10, "days": 18, "color": Color("a0e0ff"), "unit": "miles de litros"},
}

# Clases de carga que aceptan las ciudades (con población mínima)
const TOWN_ACCEPTS := {
	"passengers": 0, "mail": 120, "goods": 300, "food": 150, "fuel": 600,
	"stone": 400, "electronics": 1500, "batteries": 2500, "hydrogen": 3000,
}

# ---------------------------------------------------------------- INDUSTRIAS
# produces: carga -> unidades/mes ; accepts: cargas aceptadas ; converts: entrada -> salida
const INDUSTRY := {
	"farm": {"name": "Granja", "size": Vector2i(2, 2), "from": 1800, "to": 9999, "produces": {"grain": 45, "livestock": 30}, "accepts": [], "terrain": "flat", "color": Color("d8c060")},
	"coal_mine": {"name": "Mina de carbón", "size": Vector2i(2, 2), "from": 1800, "to": 2060, "produces": {"coal": 70}, "accepts": [], "terrain": "hill", "color": Color("404040")},
	"forest": {"name": "Explotación forestal", "size": Vector2i(2, 2), "from": 1800, "to": 9999, "produces": {"wood": 55}, "accepts": [], "terrain": "any", "color": Color("2e6b2e")},
	"quarry": {"name": "Cantera", "size": Vector2i(2, 2), "from": 1800, "to": 9999, "produces": {"stone": 55}, "accepts": [], "terrain": "hill", "color": Color("b0b0b0")},
	"iron_mine": {"name": "Mina de hierro", "size": Vector2i(2, 2), "from": 1800, "to": 2080, "produces": {"iron_ore": 60}, "accepts": [], "terrain": "hill", "color": Color("a05030")},
	"oil_wells": {"name": "Pozos de petróleo", "size": Vector2i(2, 2), "from": 1875, "to": 2070, "produces": {"oil": 60}, "accepts": [], "terrain": "flat", "color": Color("202020")},
	"rare_mine": {"name": "Mina de tierras raras", "size": Vector2i(2, 2), "from": 1960, "to": 9999, "produces": {"rare_metals": 40}, "accepts": [], "terrain": "hill", "color": Color("9070c0")},
	"lithium_flats": {"name": "Salinas de litio", "size": Vector2i(2, 2), "from": 2000, "to": 9999, "produces": {"lithium": 40}, "accepts": [], "terrain": "flat", "color": Color("e0e0ff")},
	"hydrogen_plant": {"name": "Planta de hidrógeno verde", "size": Vector2i(2, 2), "from": 2030, "to": 9999, "produces": {"hydrogen": 50}, "accepts": [], "terrain": "flat", "color": Color("a0e0ff")},
	"sawmill": {"name": "Aserradero", "size": Vector2i(2, 2), "from": 1800, "to": 9999, "produces": {}, "accepts": ["wood"], "converts": {"wood": "goods"}, "terrain": "flat", "color": Color("8a5a2b")},
	"steel_mill": {"name": "Acería", "size": Vector2i(2, 2), "from": 1840, "to": 9999, "produces": {}, "accepts": ["iron_ore", "coal"], "converts": {"iron_ore": "steel"}, "terrain": "flat", "color": Color("7090b0")},
	"factory": {"name": "Fábrica", "size": Vector2i(2, 2), "from": 1850, "to": 9999, "produces": {}, "accepts": ["steel", "chemicals"], "converts": {"steel": "goods", "chemicals": "goods"}, "terrain": "flat", "color": Color("d06aa0")},
	"food_plant": {"name": "Planta alimentaria", "size": Vector2i(2, 2), "from": 1860, "to": 9999, "produces": {}, "accepts": ["grain", "livestock"], "converts": {"grain": "food", "livestock": "food"}, "terrain": "flat", "color": Color("60c060")},
	"power_plant": {"name": "Central térmica", "size": Vector2i(2, 2), "from": 1880, "to": 2050, "produces": {}, "accepts": ["coal"], "terrain": "flat", "color": Color("505860")},
	"refinery": {"name": "Refinería", "size": Vector2i(2, 2), "from": 1885, "to": 9999, "produces": {}, "accepts": ["oil"], "converts": {"oil": "fuel"}, "byproduct": {"chemicals": 0.4}, "terrain": "flat", "color": Color("e07020")},
	"electronics_plant": {"name": "Fábrica de electrónica", "size": Vector2i(2, 2), "from": 1965, "to": 9999, "produces": {}, "accepts": ["rare_metals"], "converts": {"rare_metals": "electronics"}, "terrain": "flat", "color": Color("40a0f0")},
	"battery_plant": {"name": "Gigafactoría de baterías", "size": Vector2i(2, 2), "from": 2005, "to": 9999, "produces": {}, "accepts": ["lithium"], "converts": {"lithium": "batteries"}, "terrain": "flat", "color": Color("50e070")},
}

# ---------------------------------------------------------------- CASAS
const HOUSES := [
	{"key": "house_cottage", "era": 0, "pop": 10, "w": 1.0},
	{"key": "house_timber", "era": 0, "pop": 14, "w": 1.0},
	{"key": "house_inn", "era": 0, "pop": 24, "w": 0.4},
	{"key": "house_rowhouse", "era": 1, "pop": 30, "w": 1.0},
	{"key": "house_victorian", "era": 1, "pop": 40, "w": 0.8},
	{"key": "house_church", "era": 1, "pop": 20, "w": 0.15},
	{"key": "house_deco", "era": 2, "pop": 80, "w": 0.9},
	{"key": "house_shops", "era": 2, "pop": 60, "w": 1.0},
	{"key": "house_block", "era": 3, "pop": 150, "w": 1.0},
	{"key": "house_office", "era": 3, "pop": 120, "w": 0.7},
	{"key": "house_tower", "era": 4, "pop": 300, "w": 0.7},
	{"key": "house_modern", "era": 4, "pop": 45, "w": 1.0},
	{"key": "house_eco", "era": 5, "pop": 420, "w": 0.7},
	{"key": "house_dome", "era": 5, "pop": 70, "w": 1.0},
]

# ---------------------------------------------------------------- CARRETERAS
const ROADS := [
	{}, # 0 = ninguna
	{"name": "Camino de tierra", "from": 1800, "speed": 30, "cost": 40, "color": Color("9c8160"), "width": 0.32},
	{"name": "Calzada empedrada", "from": 1840, "speed": 55, "cost": 90, "color": Color("8d8a84"), "width": 0.36},
	{"name": "Carretera asfaltada", "from": 1910, "speed": 100, "cost": 150, "color": Color("4c4f55"), "width": 0.40},
	{"name": "Autopista", "from": 1955, "speed": 140, "cost": 400, "color": Color("3a3c40"), "width": 0.56},
	{"name": "Vía inteligente", "from": 2030, "speed": 200, "cost": 650, "color": Color("2c3a4a"), "width": 0.56},
]

# ---------------------------------------------------------------- VÍAS FÉRREAS
# family: qué vehículos pueden circular (rail, monorail, maglev, hyperloop) ; electric: catenaria
const RAILS := [
	{},
	{"name": "Vía primitiva", "from": 1825, "speed": 60, "cost": 160, "family": "rail", "electric": false},
	{"name": "Vía de acero", "from": 1865, "speed": 130, "cost": 260, "family": "rail", "electric": false},
	{"name": "Vía electrificada", "from": 1910, "speed": 170, "cost": 420, "family": "rail", "electric": true},
	{"name": "Vía de alta velocidad", "from": 1978, "speed": 330, "cost": 800, "family": "rail", "electric": true},
	{"name": "Monorraíl", "from": 1962, "speed": 220, "cost": 900, "family": "monorail", "electric": true},
	{"name": "Guía maglev", "from": 2002, "speed": 520, "cost": 1600, "family": "maglev", "electric": true},
	{"name": "Tubo hyperloop", "from": 2035, "speed": 1100, "cost": 3000, "family": "hyperloop", "electric": true},
]

# ---------------------------------------------------------------- PUENTES Y TÚNELES
const BRIDGES := [
	{"name": "Puente de madera", "from": 1800, "max_len": 5, "cost": 300, "speed": 40, "color": Color("8a5a2b")},
	{"name": "Puente de piedra", "from": 1840, "max_len": 8, "cost": 600, "speed": 90, "color": Color("a39d90")},
	{"name": "Puente de hierro", "from": 1880, "max_len": 14, "cost": 900, "speed": 160, "color": Color("6a4a3a")},
	{"name": "Puente de hormigón", "from": 1935, "max_len": 18, "cost": 1300, "speed": 300, "color": Color("c8c8c0")},
	{"name": "Puente colgante", "from": 1960, "max_len": 30, "cost": 2200, "speed": 600, "color": Color("c04030")},
	{"name": "Puente de fibra de carbono", "from": 2030, "max_len": 45, "cost": 3500, "speed": 2000, "color": Color("e0f0ff")},
]
const TUNNEL_COST := 700 # por casilla
const TUNNEL_FROM := 1830

# ---------------------------------------------------------------- ESTACIONES
# mode: road/rail/water/air ; size en casillas ; accepts_vehicles para aire
const STATIONS := {
	"road_stop": {"name": "Parada de carretera", "mode": "road", "size": Vector2i(1, 1), "from": 1800, "cost": 600, "radius": 3},
	"rail_station": {"name": "Estación de tren", "mode": "rail", "size": Vector2i(1, 1), "from": 1825, "cost": 1200, "radius": 4},
	"dock": {"name": "Muelle", "mode": "water", "size": Vector2i(1, 1), "from": 1800, "cost": 1500, "radius": 4},
	"airfield": {"name": "Aeródromo", "mode": "air", "size": Vector2i(3, 3), "from": 1915, "cost": 12000, "radius": 5, "air": ["plane", "heli", "drone", "airship"]},
	"airport": {"name": "Aeropuerto internacional", "mode": "air", "size": Vector2i(4, 4), "from": 1955, "cost": 45000, "radius": 6, "air": ["plane", "large", "heli", "drone", "airship"]},
	"heliport": {"name": "Helipuerto", "mode": "air", "size": Vector2i(1, 1), "from": 1952, "cost": 5000, "radius": 3, "air": ["heli", "drone"]},
	"vertiport": {"name": "Vertipuerto", "mode": "air", "size": Vector2i(1, 1), "from": 2025, "cost": 8000, "radius": 4, "air": ["heli", "drone"]},
}

const DEPOTS := {
	"road_depot": {"name": "Cochera", "mode": "road", "cost": 800, "from": 1800},
	"rail_depot": {"name": "Depósito de trenes", "mode": "rail", "cost": 1500, "from": 1825},
	"shipyard": {"name": "Astillero", "mode": "water", "cost": 2500, "from": 1800},
}

# ---------------------------------------------------------------- VEHÍCULOS
# mode: road / rail / water / air
# Para rail: kind engine|wagon|unit (unit = tren fijo con capacidad propia)
# family (rail): rail|monorail|maglev|hyperloop ; electric requiere vía electrificada
# air: plane|large|heli|drone|airship
# classes: clases de carga que puede llevar
const VEHICLES := {
	# ---- CARRETERA
	"horse_cart": {"name": "Carreta de caballos", "mode": "road", "from": 1800, "to": 1905, "speed": 18, "cap": 10, "classes": ["bulk", "piece", "live"], "price": 2500, "run": 400, "life": 15},
	"stagecoach": {"name": "Diligencia", "mode": "road", "from": 1800, "to": 1910, "speed": 24, "cap": 12, "classes": ["pass", "mail"], "price": 3500, "run": 500, "life": 15},
	"horse_omnibus": {"name": "Ómnibus de caballos", "mode": "road", "from": 1845, "to": 1915, "speed": 22, "cap": 22, "classes": ["pass"], "price": 4500, "run": 650, "life": 15},
	"steam_wagon": {"name": "Carro de vapor", "mode": "road", "from": 1860, "to": 1925, "speed": 30, "cap": 16, "classes": ["bulk", "piece", "liquid"], "price": 6000, "run": 900, "life": 18},
	"motor_bus": {"name": "Autobús de gasolina", "mode": "road", "from": 1910, "to": 1958, "speed": 50, "cap": 30, "classes": ["pass"], "price": 9000, "run": 1300, "life": 15},
	"early_truck": {"name": "Camión de época", "mode": "road", "from": 1912, "to": 1960, "speed": 45, "cap": 18, "classes": ["bulk", "piece", "live", "liquid"], "price": 9500, "run": 1400, "life": 15},
	"mail_van": {"name": "Furgoneta postal", "mode": "road", "from": 1925, "to": 2030, "speed": 70, "cap": 22, "classes": ["mail"], "price": 11000, "run": 1300, "life": 15},
	"city_bus": {"name": "Autobús urbano", "mode": "road", "from": 1950, "to": 2002, "speed": 85, "cap": 42, "classes": ["pass"], "price": 18000, "run": 2100, "life": 15},
	"diesel_truck": {"name": "Camión diésel", "mode": "road", "from": 1950, "to": 2005, "speed": 85, "cap": 26, "classes": ["bulk", "piece", "live", "liquid"], "price": 19000, "run": 2300, "life": 15},
	"coach": {"name": "Autocar de línea", "mode": "road", "from": 1990, "to": 2045, "speed": 115, "cap": 52, "classes": ["pass", "mail"], "price": 32000, "run": 3200, "life": 15},
	"semi_truck": {"name": "Tráiler articulado", "mode": "road", "from": 1990, "to": 2048, "speed": 110, "cap": 36, "classes": ["bulk", "piece", "live", "liquid"], "price": 34000, "run": 3400, "life": 15},
	"electric_bus": {"name": "Autobús eléctrico", "mode": "road", "from": 2018, "to": 9999, "speed": 120, "cap": 58, "classes": ["pass"], "price": 45000, "run": 2600, "life": 18},
	"auto_truck": {"name": "Camión autónomo", "mode": "road", "from": 2035, "to": 9999, "speed": 150, "cap": 46, "classes": ["bulk", "piece", "live", "liquid"], "price": 60000, "run": 3000, "life": 20},
	"cargo_pod": {"name": "Cápsula de carga autónoma", "mode": "road", "from": 2050, "to": 9999, "speed": 180, "cap": 30, "classes": ["piece", "mail"], "price": 52000, "run": 1800, "life": 20},

	# ---- FERROCARRIL: locomotoras
	"steam_pioneer": {"name": "Vapor «Pionera»", "mode": "rail", "kind": "engine", "family": "rail", "electric": false, "from": 1825, "to": 1890, "speed": 45, "wagons": 4, "price": 12000, "run": 1800, "life": 25},
	"steam_victoria": {"name": "Vapor «Victoria»", "mode": "rail", "kind": "engine", "family": "rail", "electric": false, "from": 1868, "to": 1935, "speed": 75, "wagons": 6, "price": 22000, "run": 2800, "life": 30},
	"steam_express": {"name": "Vapor expreso «Halcón»", "mode": "rail", "kind": "engine", "family": "rail", "electric": false, "from": 1905, "to": 1958, "speed": 115, "wagons": 7, "price": 36000, "run": 4200, "life": 30},
	"diesel_loco": {"name": "Locomotora diésel", "mode": "rail", "kind": "engine", "family": "rail", "electric": false, "from": 1945, "to": 2015, "speed": 125, "wagons": 9, "price": 52000, "run": 5200, "life": 30},
	"electric_loco": {"name": "Locomotora eléctrica", "mode": "rail", "kind": "engine", "family": "rail", "electric": true, "from": 1925, "to": 2040, "speed": 150, "wagons": 10, "price": 60000, "run": 4800, "life": 30},
	"hst": {"name": "Tren de alta velocidad", "mode": "rail", "kind": "unit", "family": "rail", "electric": true, "from": 1980, "to": 9999, "speed": 300, "cap": 320, "classes": ["pass", "mail"], "price": 180000, "run": 14000, "life": 30},
	"monorail_unit": {"name": "Monorraíl urbano", "mode": "rail", "kind": "engine", "family": "monorail", "electric": true, "from": 1965, "to": 9999, "speed": 210, "wagons": 6, "price": 90000, "run": 7000, "life": 30},
	"maglev_unit": {"name": "Tren maglev", "mode": "rail", "kind": "engine", "family": "maglev", "electric": true, "from": 2005, "to": 9999, "speed": 480, "wagons": 8, "price": 240000, "run": 16000, "life": 35},
	"hyperloop_pax": {"name": "Cápsula hyperloop (pasajeros)", "mode": "rail", "kind": "unit", "family": "hyperloop", "electric": true, "from": 2035, "to": 9999, "speed": 1000, "cap": 90, "classes": ["pass", "mail"], "price": 300000, "run": 18000, "life": 40},
	"hyperloop_cargo": {"name": "Cápsula hyperloop (carga)", "mode": "rail", "kind": "unit", "family": "hyperloop", "electric": true, "from": 2040, "to": 9999, "speed": 1000, "cap": 120, "classes": ["piece", "bulk", "liquid"], "price": 320000, "run": 18000, "life": 40},

	# ---- FERROCARRIL: vagones (sirven para rail, monorail y maglev)
	"wagon_pass": {"name": "Coche de pasajeros", "mode": "rail", "kind": "wagon", "from": 1800, "to": 9999, "cap": 30, "classes": ["pass", "mail"], "price": 2500, "run": 200},
	"wagon_hopper": {"name": "Vagón tolva", "mode": "rail", "kind": "wagon", "from": 1800, "to": 9999, "cap": 30, "classes": ["bulk"], "price": 2000, "run": 150},
	"wagon_box": {"name": "Vagón cerrado", "mode": "rail", "kind": "wagon", "from": 1800, "to": 9999, "cap": 25, "classes": ["piece"], "price": 2200, "run": 160},
	"wagon_tank": {"name": "Vagón cisterna", "mode": "rail", "kind": "wagon", "from": 1870, "to": 9999, "cap": 25, "classes": ["liquid"], "price": 2600, "run": 170},
	"wagon_cattle": {"name": "Vagón de ganado", "mode": "rail", "kind": "wagon", "from": 1800, "to": 9999, "cap": 20, "classes": ["live"], "price": 2100, "run": 160},

	# ---- AGUA
	"sail_barge": {"name": "Gabarra de vela", "mode": "water", "from": 1800, "to": 1895, "speed": 14, "cap": 45, "classes": ["bulk", "piece", "live", "liquid"], "price": 7000, "run": 900, "life": 25},
	"packet_ship": {"name": "Velero de pasajeros", "mode": "water", "from": 1800, "to": 1885, "speed": 18, "cap": 55, "classes": ["pass", "mail"], "price": 8000, "run": 950, "life": 25},
	"paddle_steamer": {"name": "Vapor de ruedas", "mode": "water", "from": 1845, "to": 1925, "speed": 26, "cap": 110, "classes": ["pass", "mail"], "price": 18000, "run": 2000, "life": 30},
	"steam_freighter": {"name": "Carguero de vapor", "mode": "water", "from": 1870, "to": 1955, "speed": 30, "cap": 160, "classes": ["bulk", "piece", "live", "liquid"], "price": 24000, "run": 2600, "life": 30},
	"oil_tanker": {"name": "Petrolero", "mode": "water", "from": 1920, "to": 9999, "speed": 35, "cap": 320, "classes": ["liquid"], "price": 52000, "run": 4200, "life": 30},
	"ferry": {"name": "Ferri", "mode": "water", "from": 1930, "to": 2015, "speed": 45, "cap": 260, "classes": ["pass", "mail"], "price": 48000, "run": 4000, "life": 30},
	"container_ship": {"name": "Portacontenedores", "mode": "water", "from": 1960, "to": 9999, "speed": 45, "cap": 420, "classes": ["bulk", "piece"], "price": 80000, "run": 6000, "life": 30},
	"hovercraft": {"name": "Aerodeslizador", "mode": "water", "from": 1965, "to": 2012, "speed": 95, "cap": 120, "classes": ["pass", "mail"], "price": 60000, "run": 5500, "life": 20},
	"hydrofoil": {"name": "Hidroala rápido", "mode": "water", "from": 1990, "to": 9999, "speed": 115, "cap": 160, "classes": ["pass", "mail"], "price": 85000, "run": 6200, "life": 25},
	"auto_ship": {"name": "Buque eléctrico autónomo", "mode": "water", "from": 2040, "to": 9999, "speed": 70, "cap": 650, "classes": ["bulk", "piece", "liquid", "live"], "price": 150000, "run": 5000, "life": 35},

	# ---- AIRE
	"airship": {"name": "Dirigible", "mode": "air", "air": "airship", "from": 1915, "to": 1945, "speed": 110, "cap": 35, "classes": ["pass", "mail"], "price": 30000, "run": 3500, "life": 20, "range": 120},
	"biplane": {"name": "Biplano postal", "mode": "air", "air": "plane", "from": 1920, "to": 1952, "speed": 180, "cap": 14, "classes": ["mail", "pass"], "price": 25000, "run": 3000, "life": 20, "range": 80},
	"prop_liner": {"name": "Avión de hélice", "mode": "air", "air": "plane", "from": 1935, "to": 1975, "speed": 320, "cap": 44, "classes": ["pass", "mail"], "price": 60000, "run": 6000, "life": 22, "range": 140},
	"cargo_prop": {"name": "Carguero de hélice", "mode": "air", "air": "plane", "from": 1940, "to": 1980, "speed": 290, "cap": 30, "classes": ["piece", "mail"], "price": 58000, "run": 5800, "life": 22, "range": 140},
	"helicopter": {"name": "Helicóptero", "mode": "air", "air": "heli", "from": 1955, "to": 9999, "speed": 240, "cap": 18, "classes": ["pass", "mail"], "price": 55000, "run": 6500, "life": 20, "range": 70},
	"jet_liner": {"name": "Reactor de pasajeros", "mode": "air", "air": "plane", "from": 1958, "to": 2012, "speed": 760, "cap": 150, "classes": ["pass", "mail"], "price": 220000, "run": 18000, "life": 25, "range": 400},
	"jumbo": {"name": "Jumbo de largo radio", "mode": "air", "air": "large", "from": 1970, "to": 2035, "speed": 900, "cap": 420, "classes": ["pass", "mail"], "price": 480000, "run": 36000, "life": 25, "range": 999},
	"jet_cargo": {"name": "Carguero a reacción", "mode": "air", "air": "large", "from": 1970, "to": 9999, "speed": 850, "cap": 110, "classes": ["piece", "mail"], "price": 300000, "run": 25000, "life": 25, "range": 600},
	"supersonic": {"name": "Supersónico «Flecha»", "mode": "air", "air": "large", "from": 1976, "to": 2005, "speed": 2100, "cap": 100, "classes": ["pass"], "price": 700000, "run": 70000, "life": 25, "range": 500},
	"eco_liner": {"name": "Avión eficiente", "mode": "air", "air": "plane", "from": 2008, "to": 9999, "speed": 870, "cap": 240, "classes": ["pass", "mail"], "price": 380000, "run": 22000, "life": 28, "range": 700},
	"cargo_drone": {"name": "Dron de carga", "mode": "air", "air": "drone", "from": 2024, "to": 9999, "speed": 160, "cap": 8, "classes": ["piece", "mail"], "price": 30000, "run": 1500, "life": 12, "range": 50},
	"air_taxi": {"name": "Taxi aéreo eVTOL", "mode": "air", "air": "heli", "from": 2030, "to": 9999, "speed": 320, "cap": 8, "classes": ["pass"], "price": 70000, "run": 4000, "life": 15, "range": 90},
	"cargo_airship": {"name": "Zepelín de carga solar", "mode": "air", "air": "airship", "from": 2045, "to": 9999, "speed": 180, "cap": 220, "classes": ["bulk", "piece", "liquid"], "price": 260000, "run": 9000, "life": 30, "range": 999},
	"hypersonic": {"name": "Avión hipersónico", "mode": "air", "air": "large", "from": 2060, "to": 9999, "speed": 5000, "cap": 220, "classes": ["pass", "mail"], "price": 1200000, "run": 90000, "life": 30, "range": 999},
}

const MODE_NAMES := {"road": "Carretera", "rail": "Ferrocarril", "water": "Barco", "air": "Avión"}

# Velocidad: km/h -> casillas por segundo de juego (a velocidad 1x)
const KMH_TO_TILES := 1.0 / 36.0
const AIR_SPEED_SCALE := 0.35 # los aviones irían demasiado rápido a escala real
const DAY_SECONDS := 1.6 # segundos reales por día a velocidad 1x

static func cargo_classes_to_cargos(classes: Array) -> Array:
	var out = []
	for c in CARGO.keys():
		if CARGO[c].cls in classes:
			out.append(c)
	return out

static func vehicle_available(id: String, year: int) -> bool:
	var v: Dictionary = VEHICLES[id]
	return year >= v.from and year < v.get("to", 9999)

static func air_compatible(vehicle_air: String, station_type: String) -> bool:
	var st: Dictionary = STATIONS[station_type]
	if not st.has("air"):
		return false
	if vehicle_air == "large":
		return "large" in st.air
	return vehicle_air in st.air

static func rail_compatible(vdef: Dictionary, rail_type: int) -> bool:
	if rail_type <= 0:
		return false
	var r: Dictionary = RAILS[rail_type]
	var fam: String = vdef.get("family", "rail")
	if r.family != fam:
		return false
	if vdef.get("electric", false) and not r.electric:
		return false
	return true

static func money_str(v: float) -> String:
	var neg = v < 0
	var s = str(int(abs(round(v))))
	var out = ""
	var c = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "." + out
	return ("-" if neg else "") + out + " €"
