extends CanvasLayer
## HUD pixel-art pakai asset "assets/helt bar": bar merah = HP, kuning = stamina.
##
## HUD ini RAKIT SENDIRI lewat kode (pola sama dengan pause_menu.gd), jadi TIDAK
## tergantung hud.tscn lagi. Perilakunya:
## - Kalau hud.tscn versi baru terpasang (ada node "Bars" + unique name),
##   script ini cuma mengisi nilai ke node scene itu.
## - Selain itu (scene lama, scene hilang, atau salah versi), script ini
##   MEMBONGKAR sisa UI lama lalu merakit HUD baru sendiri, lengkap dengan
##   bar tekstur helt bar + ring profil + ikon muka samurai.
##
## Semua node buatan kode pakai mouse_filter IGNORE supaya event mouse
## (termasuk motion buat kamera) tidak pernah tertelan UI.
##
## Nilai datang dari sinyal player: hp_changed, stamina_changed, hit_landed.

const TEX_BG := "res://assets/helt bar/bg .png"
const TEX_RED := "res://assets/helt bar/red .png"
const TEX_YELOW := "res://assets/helt bar/yelow .png"
const TEX_FRAME := "res://assets/helt bar/frame ring and health .png"
const TEX_RING := "res://assets/helt bar/ring profile up .png"
const TEX_FACE := "res://assets/muka samurai.png"
const GuardBar := preload("res://scripts/guard_bar.gd")

const HP_SRC := Rect2(24, 23, 60, 12)    # area fill merah di red.png
const ST_SRC := Rect2(30, 35, 52, 5)     # area fill kuning di yelow.png
const FACE_RECT := Rect2(8, 20, 24, 24)  # posisi ikon wajah di dalam ring

var player  # dicari otomatis lewat group "player"

var _hp_bar: Range
var _stamina_bar: Range
var _info: Label
var _guard_bar: Control
var _chain_label: Label
var _chain_tween: Tween

var _hits := 0
var _hit_timer := 0.0


func _ready() -> void:
	if has_node("Bars") and get_node_or_null("%HPBar") != null:
		_bind_from_scene()
	else:
		_build_hud()
	_build_guard_ui()
	_connect_player()


## Pip Guard Point di bawah bar HP/stamina (digambar lewat kode, jadi aman untuk
## kedua mode HUD: hud.tscn maupun rakitan sendiri).
func _build_guard_ui() -> void:
	_guard_bar = GuardBar.new()
	_guard_bar.name = "GuardBar"
	_guard_bar.position = Vector2(26, 222)
	_guard_bar.size = Vector2(200, 16)
	add_child(_guard_bar)
	# geser tulisan "Hit xN" ke bawah bar guard supaya tidak bertumpuk
	if _info != null and _info.get_parent() == self:
		_info.position.y = maxf(_info.position.y, 250.0)
	# tulisan RANTAI PARRY (muncul sebentar di tengah layar bawah saat parry beruntun)
	_chain_label = Label.new()
	_chain_label.set_anchors_preset(Control.PRESET_CENTER)
	_chain_label.offset_left = -300
	_chain_label.offset_right = 300
	_chain_label.offset_top = 90
	_chain_label.offset_bottom = 150
	_chain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chain_label.add_theme_font_size_override("font_size", 34)
	_chain_label.add_theme_constant_override("outline_size", 8)
	_chain_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_chain_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
	_chain_label.modulate.a = 0.0
	_chain_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chain_label)


func _bind_from_scene() -> void:
	# hud.tscn versi baru terpasang: node-nya pakai "Access as Unique Name".
	_hp_bar = get_node_or_null("%HPBar")
	_stamina_bar = get_node_or_null("%StaminaBar")
	_info = get_node_or_null("%InfoLabel")
	if _hp_bar == null or _stamina_bar == null or _info == null:
		_build_hud()


func _build_hud() -> void:
	# Bongkar sisa UI scene lama biar tidak dobel (ProgressBar versi lama dll).
	for c in get_children():
		remove_child(c)
		c.free()

	var bars := Control.new()
	bars.name = "Bars"
	bars.position = Vector2(20, 20)
	bars.size = Vector2(360, 192)
	bars.scale = Vector2(3, 3)
	bars.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bars)

	_tex_rect(bars, "BG", _load_tex(TEX_BG), Rect2(0, 0, 120, 64))

	var red := _load_tex(TEX_RED)
	var yelow := _load_tex(TEX_YELOW)
	if red != null and yelow != null:
		_hp_bar = _tex_bar(bars, "HPBar", red, HP_SRC)
		_stamina_bar = _tex_bar(bars, "StaminaBar", yelow, ST_SRC)
	else:
		# Asset tekstur tidak ketemu: pakai bar polos, sistem tetap jalan.
		push_warning("HUD: tekstur helt bar tidak ketemu, pakai bar polos. Cek folder res://assets/helt bar/")
		_hp_bar = _plain_bar(bars, "HPBar", HP_SRC, Color(0.67, 0.2, 0.2), Color(0.1, 0.08, 0.1))
		_stamina_bar = _plain_bar(bars, "StaminaBar", ST_SRC, Color(0.98, 0.95, 0.21), Color(0.16, 0.13, 0.05))

	_tex_rect(bars, "Frame", _load_tex(TEX_FRAME), Rect2(0, 0, 120, 64))
	var face := _load_tex(TEX_FACE)
	if face != null:
		_tex_rect(bars, "PortraitFace", face, FACE_RECT)
	else:
		push_warning("HUD: %s tidak ketemu, potret samurai dilewati." % TEX_FACE)
	_tex_rect(bars, "PortraitRing", _load_tex(TEX_RING), Rect2(0, 0, 120, 64))

	var info := Label.new()
	info.name = "InfoLabel"
	info.position = Vector2(20, 224)
	info.size = Vector2(400, 28)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_color_override("font_color", Color(1, 0.9, 0.4, 1))
	add_child(info)
	_info = info

	var help := Label.new()
	help.name = "HelpLabel"
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 20
	help.offset_top = -230
	help.offset_right = 430
	help.offset_bottom = -20
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	add_child(help)


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _tex_rect(parent: Node, node_name: String, tex: Texture2D, rect: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = node_name
	tr.position = rect.position
	tr.size = rect.size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = tex
	parent.add_child(tr)
	return tr


func _tex_bar(parent: Node, node_name: String, atlas_tex: Texture2D, src: Rect2) -> TextureProgressBar:
	var tp := TextureProgressBar.new()
	tp.name = node_name
	tp.position = src.position
	tp.size = src.size
	tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tp.max_value = 100.0
	tp.value = 100.0
	var at := AtlasTexture.new()
	at.atlas = atlas_tex
	at.region = src
	tp.texture_progress = at
	parent.add_child(tp)
	return tp


func _plain_bar(parent: Node, node_name: String, rect: Rect2, fill: Color, back: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.name = node_name
	pb.position = rect.position
	pb.size = rect.size
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.max_value = 100.0
	pb.value = 100.0
	pb.show_percentage = false
	var sb_back := StyleBoxFlat.new()
	sb_back.bg_color = back
	pb.add_theme_stylebox_override("background", sb_back)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = fill
	pb.add_theme_stylebox_override("fill", sb_fill)
	parent.add_child(pb)
	return pb


func _connect_player() -> void:
	player = get_tree().get_first_node_in_group("player")
	if player:
		player.hp_changed.connect(_on_hp_changed)
		player.stamina_changed.connect(_on_stamina_changed)
		player.hit_landed.connect(_on_hit)
		if player.has_signal("guard_changed"):
			player.guard_changed.connect(_on_guard_changed)
			player.guard_broken.connect(func() -> void: _guard_bar.call("flash", Color(1.0, 0.25, 0.2), 0.5))
			player.guard_refunded.connect(func(_a: float) -> void: _guard_bar.call("flash", Color(1.0, 1.0, 1.0), 0.35))
			if player.has_signal("parry_chain"):
				player.parry_chain.connect(_on_parry_chain)
			_on_guard_changed(player.get_guard(), player.max_guard)
		_on_hp_changed(player.hp, player.max_hp)
		_on_stamina_changed(player.stamina, player.max_stamina)


func _on_hp_changed(hp: int, max_hp: int) -> void:
	if _hp_bar == null:
		return
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp


func _on_stamina_changed(stamina: float, max_stamina: float) -> void:
	if _stamina_bar == null:
		return
	_stamina_bar.max_value = max_stamina
	_stamina_bar.value = stamina


func _on_parry_chain(count: int) -> void:
	if _chain_label == null:
		return
	_chain_label.text = "PERFECT PARRY" if count <= 1 else "PARRY  x%d" % count
	_chain_label.scale = Vector2(1.25, 1.25) if count > 1 else Vector2.ONE
	_chain_label.pivot_offset = Vector2(300, 30)
	_chain_label.modulate.a = 1.0
	if _chain_tween != null:
		_chain_tween.kill()
	_chain_tween = create_tween().set_ignore_time_scale(true)
	_chain_tween.tween_property(_chain_label, "scale", Vector2.ONE, 0.12)
	_chain_tween.tween_interval(0.7)
	_chain_tween.tween_property(_chain_label, "modulate:a", 0.0, 0.35)


func _on_guard_changed(guard: float, max_guard: float) -> void:
	if _guard_bar != null:
		_guard_bar.call("set_values", guard, max_guard)


func _on_hit() -> void:
	_hits += 1
	_hit_timer = 2.0


func _process(delta: float) -> void:
	if player == null:
		return
	_hit_timer -= delta
	if _hit_timer <= 0.0:
		_hits = 0
	if _info != null:
		_info.text = ("Hit x%d" % _hits) if _hits > 0 else ""
