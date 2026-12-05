extends Node2D
## Dibuja el terreno, carreteras y vías en trozos (chunks) que solo se redibujan al cambiar.

const CHUNK := 16
const ChunkScript := preload("res://scripts/render/Chunk.gd")

var world: World
var chunks = {}
var corner_h = PackedFloat32Array()
var show_grid = false

const TERRAIN_COLORS := {
	World.T.GRASS: Color("6fa54f"), World.T.SAND: Color("dccb8e"), World.T.ROCK: Color("8d877b"),
	World.T.SNOW: Color("eef2f6"), World.T.WATER: Color("3b7cc0"), World.T.FARMLAND: Color("b9a052"), World.T.DESERT: Color("e0c080"),
}

func setup(w: World) -> void:
	world = w
	for c in chunks.values():
		c.queue_free()
	chunks.clear()
	corner_h.resize((world.w + 1) * (world.h + 1))
	_recompute_corners(Rect2i(0, 0, world.w + 1, world.h + 1))
	var ncx = int(ceil(world.w / float(CHUNK)))
	var ncy = int(ceil(world.h / float(CHUNK)))
	var order = []
	for cy in ncy:
		for cx in ncx:
			order.append(Vector2i(cx, cy))
	order.sort_custom(func(a, b): return a.x + a.y < b.x + b.y)
	for c in order:
		var ch = Node2D.new()
		ch.set_script(ChunkScript)
		ch.renderer = self
		ch.rect = Rect2i(c * CHUNK, Vector2i(CHUNK, CHUNK)).intersection(Rect2i(0, 0, world.w, world.h))
		add_child(ch)
		chunks[c] = ch
	if not world.tiles_changed.is_connected(_on_tiles_changed):
		world.tiles_changed.connect(_on_tiles_changed)

func _on_tiles_changed(r: Rect2i) -> void:
	var rr = r.intersection(Rect2i(0, 0, world.w, world.h))
	if rr.size.x <= 0 or rr.size.y <= 0:
		return
	_recompute_corners(Rect2i(rr.position, rr.size + Vector2i.ONE))
	var c0 = (rr.position - Vector2i.ONE) / CHUNK
	var c1 = (rr.end + Vector2i.ONE) / CHUNK
	for cy in range(max(0, c0.y), c1.y + 1):
		for cx in range(max(0, c0.x), c1.x + 1):
			var ch = chunks.get(Vector2i(cx, cy))
			if ch:
				ch.queue_redraw()

func redraw_all() -> void:
	for c in chunks.values():
		c.queue_redraw()

func _recompute_corners(r: Rect2i) -> void:
	var W = world.w
	for cy in range(max(0, r.position.y), min(world.h + 1, r.end.y)):
		for cx in range(max(0, r.position.x), min(world.w + 1, r.end.x)):
			var sum = 0.0
			var n = 0
			var water = false
			for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
				var tx: int = cx + d.x
				var ty: int = cy + d.y
				if tx >= 0 and ty >= 0 and tx < world.w and ty < world.h:
					var i = ty * W + tx
					if world.terrain[i] == World.T.WATER:
						water = true
					sum += world.height[i]
					n += 1
			corner_h[cy * (W + 1) + cx] = 0.0 if water else (sum / max(1, n))

func ch(cx: int, cy: int) -> float:
	return corner_h[cy * (world.w + 1) + cx]

## Altura visual de un punto continuo de la rejilla (para colocar objetos)
func height_at(gx: float, gy: float) -> float:
	var tx = int(clamp(floor(gx), 0, world.w - 1))
	var ty = int(clamp(floor(gy), 0, world.h - 1))
	return world.height[ty * world.w + tx]

## Casilla bajo un punto de pantalla teniendo en cuenta la altura
func pick_tile(p: Vector2) -> Vector2i:
	for hh in range(15, -1, -1):
		var g = Iso.to_grid(p, hh)
		var t = Vector2i(int(floor(g.x)), int(floor(g.y)))
		if t.x < 0 or t.y < 0 or t.x >= world.w or t.y >= world.h:
			continue
		if world.height[t.y * world.w + t.x] == hh:
			return t
	var g0 = Iso.to_grid(p, 0)
	return Vector2i(int(floor(g0.x)), int(floor(g0.y)))
