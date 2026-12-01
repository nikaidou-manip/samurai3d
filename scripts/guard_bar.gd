extends Control
## Bar Guard Point ala pip: satu kotak per 1 GP, terisi sebagian saat GP pecahan.
## Digambar lewat kode (tanpa tekstur). Biru-es normal, berkedip merah saat guard
## break, berkedip putih saat GP dibalikin perfect parry.

const PIP_W := 26.0
const PIP_H := 9.0
const GAP := 4.0

var max_value := 5.0
var value := 5.0
var _flash_color := Color.WHITE
var _flash_until_ms := 0
var _flash_len_ms := 1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(v: float, m: float) -> void:
	value = v
	max_value = m
	custom_minimum_size = Vector2(ceilf(m) * (PIP_W + GAP), PIP_H + 4.0)
	queue_redraw()


func flash(color: Color, seconds := 0.4) -> void:
	_flash_color = color
	_flash_len_ms = maxi(1, int(seconds * 1000.0))
	_flash_until_ms = Time.get_ticks_msec() + _flash_len_ms
	queue_redraw()


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() < _flash_until_ms:
		queue_redraw()


func _draw() -> void:
	var n := maxi(1, ceili(max_value))
	var f := 0.0
	var now := Time.get_ticks_msec()
	if now < _flash_until_ms:
		f = float(_flash_until_ms - now) / float(_flash_len_ms)
	for i in n:
		var x := i * (PIP_W + GAP)
		var r := Rect2(x, 2.0, PIP_W, PIP_H)
		draw_rect(Rect2(r.position - Vector2(1, 1), r.size + Vector2(2, 2)), Color(0, 0, 0, 0.85))
		draw_rect(r, Color(0.10, 0.12, 0.18, 0.9))
		var fill := clampf(value - float(i), 0.0, 1.0)
		if fill > 0.0:
			var col := Color(0.45, 0.85, 1.0).lerp(_flash_color, f * 0.9)
			draw_rect(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), col)
			draw_rect(Rect2(r.position, Vector2(r.size.x * fill, 2.0)), col.lightened(0.45))
		elif f > 0.0:
			draw_rect(r, Color(_flash_color, f * 0.35))
