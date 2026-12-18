extends CanvasLayer
## HUD boss: nama + bar HP lebar di tengah atas (dengan "chip damage"), penanda fase 2
## di 50%, bar poise tipis, status BREAK, dan banner (BOSS FIGHT / ENRAGED / VICTORY).
## Dirakit lewat kode. Pakai: var h := BossHUD.new(); add_child(h); h.bind(boss)

const BAR_W := 760.0
const BAR_H := 16.0

var _boss: Node
var _root: Control
var _name_label: Label
var _hp_fill: ColorRect
var _hp_chip: ColorRect
var _poise_fill: ColorRect
var _status: Label
var _banner: Label
var _hp_ratio := 1.0
var _chip_ratio := 1.0
var _banner_t := 0.0
var _banner_len := 0.0
var _enraged := false


func _init() -> void:
	layer = 2


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var top := Control.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.offset_left = -BAR_W * 0.5
	top.offset_right = BAR_W * 0.5
	top.offset_top = 22.0
	top.offset_bottom = 90.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top)

	_name_label = Label.new()
	_name_label.position = Vector2(0, 0)
	_name_label.size = Vector2(BAR_W, 26)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 20)
	_name_label.add_theme_color_override("font_color", Color(1, 0.93, 0.85))
	_name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_name_label.add_theme_constant_override("outline_size", 5)
	top.add_child(_name_label)

	var frame := ColorRect.new()
	frame.color = Color(0, 0, 0, 0.9)
	frame.position = Vector2(-2, 28)
	frame.size = Vector2(BAR_W + 4, BAR_H + 4)
	top.add_child(frame)
	var back := ColorRect.new()
	back.color = Color(0.16, 0.05, 0.05, 1)
	back.position = Vector2(0, 30)
	back.size = Vector2(BAR_W, BAR_H)
	top.add_child(back)
	_hp_chip = ColorRect.new()
	_hp_chip.color = Color(1.0, 0.82, 0.55, 1)
	_hp_chip.position = back.position
	_hp_chip.size = back.size
	top.add_child(_hp_chip)
	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.82, 0.08, 0.1, 1)
	_hp_fill.position = back.position
	_hp_fill.size = back.size
	top.add_child(_hp_fill)
	var tick := ColorRect.new()          # penanda fase 2
	tick.color = Color(1, 1, 1, 0.75)
	tick.position = Vector2(BAR_W * 0.5 - 1.0, 28)
	tick.size = Vector2(2, BAR_H + 4)
	top.add_child(tick)

	var pback := ColorRect.new()
	pback.color = Color(0, 0, 0, 0.7)
	pback.position = Vector2(BAR_W * 0.25, 52)
	pback.size = Vector2(BAR_W * 0.5, 5)
	top.add_child(pback)
	_poise_fill = ColorRect.new()
	_poise_fill.color = Color(1.0, 0.85, 0.25, 1)
	_poise_fill.position = pback.position
	_poise_fill.size = pback.size
	top.add_child(_poise_fill)

	_status = Label.new()
	_status.position = Vector2(0, 58)
	_status.size = Vector2(BAR_W, 24)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 18)
	_status.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	_status.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_status.add_theme_constant_override("outline_size", 5)
	top.add_child(_status)

	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.offset_left = -400
	_banner.offset_right = 400
	_banner.offset_top = -110
	_banner.offset_bottom = -30
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 56)
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_banner.modulate.a = 0.0
	_root.add_child(_banner)

	if _boss != null:
		_connect_boss()


func bind(boss: Node) -> void:
	_boss = boss
	if _root != null:
		_connect_boss()


func _connect_boss() -> void:
	_name_label.text = str(_boss.get("boss_name"))
	_boss.connect("hp_changed", _on_hp)
	_boss.connect("poise_changed", _on_poise)
	_boss.connect("phase_changed", _on_phase)
	_boss.connect("broke_poise", _on_break)
	_on_hp(int(_boss.get("hp")), int(_boss.get("max_hp")))
	show_banner("BOSS FIGHT", Color(1, 0.85, 0.7), 2.4)


func show_banner(text: String, color: Color, seconds: float) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner_t = 0.0
	_banner_len = seconds


func show_victory() -> void:
	_status.text = ""
	show_banner("VICTORY", Color(1.0, 0.88, 0.4), 6.0)


func _on_hp(hp: int, max_hp: int) -> void:
	_hp_ratio = clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	_hp_fill.size.x = BAR_W * _hp_ratio
	if _hp_ratio > _chip_ratio:
		_chip_ratio = _hp_ratio


func _on_poise(p: float, m: float) -> void:
	_poise_fill.size.x = BAR_W * 0.5 * clampf(p / maxf(m, 1.0), 0.0, 1.0)


func _on_phase(ph: int) -> void:
	if ph >= 2:
		_enraged = true
		_hp_fill.color = Color(1.0, 0.25, 0.05, 1)
		show_banner("ENRAGED", Color(1.0, 0.3, 0.2), 2.2)
	else:
		_enraged = false
		_hp_fill.color = Color(0.82, 0.08, 0.1, 1)


func _on_break() -> void:
	_status.text = "BREAK!"


func _process(delta: float) -> void:
	_chip_ratio = move_toward(_chip_ratio, _hp_ratio, delta * 0.25) if _chip_ratio > _hp_ratio else _hp_ratio
	_hp_chip.size.x = BAR_W * _chip_ratio
	if _boss != null and _status.text == "BREAK!" and not bool(_boss.call("is_staggered")):
		_status.text = ""
	if _banner_len > 0.0:
		_banner_t += delta
		var a := 1.0
		if _banner_t < 0.25:
			a = _banner_t / 0.25
		elif _banner_t > _banner_len - 0.6:
			a = clampf((_banner_len - _banner_t) / 0.6, 0.0, 1.0)
		_banner.modulate.a = a
		if _banner_t >= _banner_len:
			_banner_len = 0.0
			_banner.modulate.a = 0.0
