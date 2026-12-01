extends CanvasLayer
## Layar kebiruan saat PERFECT DODGE (dipasang & dipanggil oleh player.gd).
## play(durasi_detik_nyata): fade-in cepat, tahan, fade-out halus. Hitungan waktu
## pakai jam NYATA (Time.get_ticks_msec), jadi tetap tepat walau Engine.time_scale
## lagi diperlambat. Berada di bawah HUD (layer 0 < layer HUD 1).

const SHADER := preload("res://shaders/dodge_tint.gdshader")

@export var fade_in := 0.07
@export var fade_out := 0.35
@export var peak := 1.0

var _rect: ColorRect
var _mat: ShaderMaterial
var _start_ms := 0
var _hold_ms := 0
var _active := false


func _init() -> void:
	layer = 0
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)


## duration = lama slow-mo (detik nyata). Fade-out dimulai tepat sebelum slow-mo berakhir.
func play(duration: float) -> void:
	_start_ms = Time.get_ticks_msec()
	_hold_ms = int(maxf(duration, 0.0) * 1000.0)
	_active = true
	_rect.visible = true
	set_process(true)


func stop() -> void:
	_active = false
	_rect.visible = false
	_mat.set_shader_parameter("intensity", 0.0)


func current_intensity() -> float:
	return float(_mat.get_shader_parameter("intensity"))


func _process(_delta: float) -> void:
	if not _active:
		return
	var t := float(Time.get_ticks_msec() - _start_ms) / 1000.0
	var hold := float(_hold_ms) / 1000.0
	var fade_start := maxf(fade_in, hold - fade_out * 0.5)   # fade-out menutup tepat saat slow-mo selesai
	var k := 1.0
	if t < fade_in:
		k = t / maxf(fade_in, 0.001)
	elif t >= fade_start:
		k = 1.0 - (t - fade_start) / maxf(fade_out, 0.001)
	if k <= 0.0 and t >= fade_start:
		stop()
		return
	_mat.set_shader_parameter("intensity", clampf(k, 0.0, 1.0) * peak)
