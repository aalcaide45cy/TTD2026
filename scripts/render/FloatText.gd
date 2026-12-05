extends Node2D
## Texto de ingresos que sube y se desvanece.
var text = ""
var t = 0.0

func _process(delta: float) -> void:
	t += delta
	position.y -= 18.0 * delta
	modulate.a = clamp(2.2 - t, 0.0, 1.0)
	if t > 2.2:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var f = ThemeDB.fallback_font
	var w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string_outline(f, Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
	draw_string(f, Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ffe066"))
