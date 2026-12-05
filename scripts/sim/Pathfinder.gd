class_name Pathfinder
## A* sobre la red de carreteras, vías o agua.

static func find(world: World, mode: String, start: int, goals: Array, vdef: Dictionary = {}, max_nodes: int = 60000) -> Array:
	if goals.is_empty() or start < 0:
		return []
	var goal_set = {}
	for g in goals:
		goal_set[g] = true
	if goal_set.has(start):
		return [start]
	var gp = []
	for g in goals:
		gp.append(world.xy(g))
	var heap: Array = []   # [f, node]
	var gscore = {start: 0.0}
	var came = {}
	_push(heap, [_h(world.xy(start), gp), start])
	var closed = {}
	var expanded = 0
	while not heap.is_empty():
		var cur: int = _pop(heap)[1]
		if closed.has(cur):
			continue
		if goal_set.has(cur):
			var path = [cur]
			while came.has(cur):
				cur = came[cur]
				path.push_front(cur)
			return path
		closed[cur] = true
		expanded += 1
		if expanded > max_nodes:
			break
		var nbs: Array
		match mode:
			"road": nbs = world.road_neighbors(cur)
			"rail": nbs = world.rail_neighbors(cur, vdef)
			"water": nbs = world.water_neighbors(cur)
			_: nbs = []
		var gc: float = gscore[cur]
		for nb in nbs:
			var n: int = nb[0]
			if closed.has(n):
				continue
			var cost: float = nb[1]
			# Las estaciones y depósitos que no son destino penalizan (evita atajos)
			if mode != "water" and world.obj_kind[n] == World.K.DEPOT and not goal_set.has(n):
				continue
			if mode == "water":
				var dock_pen = 0.0
				cost += dock_pen
			var ng = gc + cost
			if ng < gscore.get(n, 1e18):
				gscore[n] = ng
				came[n] = cur
				_push(heap, [ng + _h(world.xy(n), gp), n])
	return []

static func _h(p: Vector2i, gp: Array) -> float:
	var best = 1e9
	for g in gp:
		var d: float = abs(p.x - g.x) + abs(p.y - g.y)
		if d < best:
			best = d
	return best

static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i = heap.size() - 1
	while i > 0:
		var p = (i - 1) >> 1
		if heap[p][0] <= heap[i][0]:
			break
		var t = heap[p]
		heap[p] = heap[i]
		heap[i] = t
		i = p

static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i = 0
	var n = heap.size()
	while true:
		var l = i * 2 + 1
		var r = l + 1
		var m = i
		if l < n and heap[l][0] < heap[m][0]:
			m = l
		if r < n and heap[r][0] < heap[m][0]:
			m = r
		if m == i:
			break
		var t = heap[m]
		heap[m] = heap[i]
		heap[i] = t
		i = m
	return top
