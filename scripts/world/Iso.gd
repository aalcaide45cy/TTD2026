class_name Iso
## Proyección isométrica 2:1.

const TW := 64.0
const TH := 32.0
const HSTEP := 8.0

static func to_screen(x: float, y: float, h: float = 0.0) -> Vector2:
	return Vector2((x - y) * TW * 0.5, (x + y) * TH * 0.5 - h * HSTEP)

## Centro de la casilla (tx,ty)
static func tile_center(tx: int, ty: int, h: float) -> Vector2:
	return to_screen(tx + 0.5, ty + 0.5, h)

## Inversa ignorando la altura (devuelve coordenadas de rejilla continuas)
static func to_grid(p: Vector2, h: float = 0.0) -> Vector2:
	var py = p.y + h * HSTEP
	var gx = (p.x / (TW * 0.5) + py / (TH * 0.5)) * 0.5
	var gy = (py / (TH * 0.5) - p.x / (TW * 0.5)) * 0.5
	return Vector2(gx, gy)
