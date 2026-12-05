class_name WorldGen
## Generación procedural del mapa: relieve, agua, bosques, ciudades e industrias.

const SYL_A := ["Val", "Mon", "Ri", "Al", "Bel", "Cas", "Sor", "Tor", "Fuen", "Pra", "Ver", "Lu", "Mar", "Sil", "Oro", "Bra", "Can", "Est", "Gra", "Nav", "Pe", "Ro", "Sal", "Ter", "Vi", "Cor", "Lin", "Mir"]
const SYL_B := ["de", "ra", "lo", "ve", "ta", "ma", "ri", "no", "sa", "la", "ce", "do", "be", "go", "mi", "ne", "que", "li"]
const SYL_C := ["oro", "mar", "sol", "verde", "luz", "monte", "rio", "nar", "llana", "dal", "via", "fría", "alta", "real", "dor", "nes", "cia", "jas", "bre", "gos"]
const PREFIX := ["", "", "", "", "San ", "Villa", "Puerto ", "Santa ", "Nueva ", "Torre"]

static func town_name(rng: RandomNumberGenerator, used: Dictionary) -> String:
	for k in 50:
		var n: String = SYL_A[rng.randi() % SYL_A.size()]
		if rng.randf() < 0.6:
			n += SYL_B[rng.randi() % SYL_B.size()]
		n += SYL_C[rng.randi() % SYL_C.size()]
		var pre: String = PREFIX[rng.randi() % PREFIX.size()]
		if pre == "Villa" or pre == "Torre":
			n = pre + n.to_lower()
		else:
			n = pre + n
		if not used.has(n):
			used[n] = true
			return n
	return "Pueblo %d" % used.size()

static func generate(world: World, size: int, seed_v: int, year: int, opts: Dictionary = {}) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_v
	seed(seed_v)
	world.setup(size, size)
	var sea: float = opts.get("sea", 0.30)
	var rough: float = opts.get("rough", 1.0)
	var noise = FastNoiseLite.new()
	noise.seed = seed_v
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.018
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 5
	var detail = FastNoiseLite.new()
	detail.seed = seed_v + 7
	detail.frequency = 0.06
	var vals = PackedFloat32Array()
	vals.resize(size * size)
	for y in size:
		for x in size:
			var v = noise.get_noise_2d(x, y) + detail.get_noise_2d(x, y) * 0.15
			# bordes del mapa un poco más bajos para crear costas
			var ex: float = min(x, size - 1 - x) / float(size) * 2.0
			var ey: float = min(y, size - 1 - y) / float(size) * 2.0
			v -= (1.0 - clamp(min(ex, ey) * 4.0, 0.0, 1.0)) * 0.25
			vals[y * size + x] = v
	# nivel del mar según el percentil deseado
	var sorted = vals.duplicate()
	sorted.sort()
	var sea_v: float = sorted[int(clamp(sea, 0.0, 0.8) * (sorted.size() - 1))]
	var maxv: float = sorted[sorted.size() - 1]
	for i in vals.size():
		var v: float = vals[i]
		var hh = 0
		if v > sea_v:
			hh = 1 + int(pow((v - sea_v) / max(0.001, maxv - sea_v), 1.25) * 13.0 * rough)
		world.height[i] = clamp(hh, 0, 15)
	_lipschitz(world)
	for i in world.height.size():
		world.update_terrain_at(i)
	# bosques
	var tn = FastNoiseLite.new()
	tn.seed = seed_v + 13
	tn.frequency = 0.05
	for y in size:
		for x in size:
			var i = y * size + x
			if world.is_water(i):
				continue
			var tv = tn.get_noise_2d(x, y)
			var hh: int = world.height[i]
			if tv > 0.15 or rng.randf() < 0.03:
				if world.terrain[i] == World.T.SAND:
					world.trees[i] = 5 if rng.randf() < 0.5 else 0
				elif hh >= 12:
					world.trees[i] = 0
				elif hh >= 7:
					world.trees[i] = 2
				else:
					world.trees[i] = [1, 1, 3, 4, 2][rng.randi() % 5]
	# ciudades
	var n_towns: int = opts.get("towns", int(size * size / 1400.0))
	var used = {}
	var tries = 0
	while world.towns.size() < n_towns and tries < 4000:
		tries += 1
		var p = Vector2i(rng.randi_range(6, size - 7), rng.randi_range(6, size - 7))
		var i = world.idx(p.x, p.y)
		if world.is_water(i) or world.height[i] > 8:
			continue
		var ok = true
		for t in world.towns:
			if (t.center - p).length() < 15:
				ok = false
				break
		if not ok:
			continue
		var town = Town.new()
		town.id = world.towns.size() + 1
		town.center = p
		town.name = town_name(rng, used)
		town.founded = year
		world.towns.append(town)
		_seed_town(world, town, rng, year)
	# industrias
	var n_ind: int = opts.get("industries", int(size * size / 520.0))
	var types = []
	for k in Defs.INDUSTRY.keys():
		var d: Dictionary = Defs.INDUSTRY[k]
		if year >= d.from and year < d.to:
			types.append(k)
	var count = 0
	tries = 0
	while count < n_ind and tries < n_ind * 60:
		tries += 1
		var t: String = types[count % types.size()] if count < types.size() * 2 else types[rng.randi() % types.size()]
		if place_industry(world, t, rng) != null:
			count += 1
	for t in world.towns:
		t.recalc(world)

static func _lipschitz(world: World) -> void:
	var s = world.w
	for pass_n in 2:
		for y in s:
			for x in s:
				var i = y * s + x
				var hh: int = world.height[i]
				if x > 0: hh = min(hh, world.height[i - 1] + 1)
				if y > 0: hh = min(hh, world.height[i - s] + 1)
				world.height[i] = hh
		for y in range(s - 1, -1, -1):
			for x in range(s - 1, -1, -1):
				var i = y * s + x
				var hh: int = world.height[i]
				if x < s - 1: hh = min(hh, world.height[i + 1] + 1)
				if y < s - 1: hh = min(hh, world.height[i + s] + 1)
				world.height[i] = hh

static func _seed_town(world: World, town: Town, rng: RandomNumberGenerator, year: int) -> void:
	var c = town.center
	var rt = town.town_road_type(year)
	var arms = [rng.randi_range(2, 6), rng.randi_range(2, 6), rng.randi_range(2, 6), rng.randi_range(2, 6)]
	for d in 4:
		var p = c
		for k in arms[d]:
			var q: Vector2i = p + Defs.DIRS[d]
			if not world.inside_v(q):
				break
			var i = world.idx(p.x, p.y)
			var j = world.idx(q.x, q.y)
			if world.is_water(j) or not world.can_slope(i, j) or world.obj_kind[j] != World.K.NONE:
				break
			world.road[i] |= Defs.DIR_BITS[d]
			world.road[j] |= Defs.DIR_BITS[Defs.opposite(d)]
			for t in [i, j]:
				world.road_type[t] = rt
				world.road_owner[t] = 1
				world.trees[t] = 0
			p = q
	var steps = rng.randi_range(10, 45)
	for k in steps:
		town.grow_step(world, year)
	for k in 6:
		town._place_house(world, year)
	town.recalc(world)

static func place_industry(world: World, type: String, rng: RandomNumberGenerator) -> Industry:
	var d: Dictionary = Defs.INDUSTRY[type]
	var sz: Vector2i = d.size
	for attempt in 80:
		var p = Vector2i(rng.randi_range(2, world.w - sz.x - 2), rng.randi_range(2, world.h - sz.y - 2))
		var ok = true
		var hmin = 99
		var hmax = 0
		for y in range(p.y - 1, p.y + sz.y + 1):
			for x in range(p.x - 1, p.x + sz.x + 1):
				var i = world.idx(x, y)
				var inner = x >= p.x and y >= p.y and x < p.x + sz.x and y < p.y + sz.y
				if inner:
					if not world.is_free_land(i):
						ok = false
					hmin = min(hmin, world.height[i])
					hmax = max(hmax, world.height[i])
				elif world.obj_kind[i] == World.K.INDUSTRY:
					ok = false
		if not ok or hmax - hmin > 1:
			continue
		if d.terrain == "hill" and hmin < 3:
			continue
		if d.terrain == "flat" and hmin > 7:
			continue
		var too_close = false
		for t in world.towns:
			if (t.center - p).length() < 5:
				too_close = true
		for ind in world.industries:
			if (ind.pos - p).length() < 6:
				too_close = true
		if too_close:
			continue
		var ind = Industry.new()
		ind.id = (world.industries.back().id + 1) if not world.industries.is_empty() else 1
		ind.type = type
		ind.pos = p
		ind.size = sz
		for c in d.produces.keys():
			ind.production[c] = int(d.produces[c] * rng.randf_range(0.7, 1.4))
		var town = world.nearest_town(p)
		ind.name = "%s de %s" % [d.name, town.name if town else "la comarca"]
		for y in range(p.y, p.y + sz.y):
			for x in range(p.x, p.x + sz.x):
				var i = world.idx(x, y)
				world.obj_kind[i] = World.K.INDUSTRY
				world.obj_id[i] = ind.id
				world.trees[i] = 0
				world.height[i] = hmin
		if type == "farm":
			for y in range(p.y - 2, p.y + sz.y + 2):
				for x in range(p.x - 2, p.x + sz.x + 2):
					if world.inside(x, y):
						var i = world.idx(x, y)
						if world.is_free_land(i) and rng.randf() < 0.8:
							world.terrain[i] = World.T.FARMLAND
							world.trees[i] = 0
		world.industries.append(ind)
		world.tiles_changed.emit(Rect2i(p, sz).grow(3))
		return ind
	return null
