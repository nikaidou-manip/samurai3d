extends CanvasLayer
## Menu Pengaturan (kontrol): daftar aksi + tombol untuk mengganti binding.
## Dirakit lewat kode (pola sama dengan pause_menu.gd), tanpa scene tambahan.
## Dipakai di dua tempat:
## - main_menu.gd: tombol "Settings" di menu utama.
## - pause_menu.gd: tombol "Setting" di menu pause (tetap jalan saat di-pause).
##
## Cara ganti: klik tombol di samping nama aksi -> statusnya minta tombol baru
## -> tekan tombol keyboard / klik mouse yang diinginkan. ESC membatalkan
## (saat mengganti) atau menutup panel. Semua perubahan langsung disimpan ke
## user://settings.cfg lewat settings.gd.

const Settings := preload("res://scripts/settings.gd")

var _root: Control
var _status: Label
var _buttons := {}  # action (String) -> Button
var _listening := ""  # aksi yang sedang menunggu tombol baru ("" = tidak)


func _ready() -> void:
	# Tetap jalan saat game di-pause, dan tampil di atas overlay pause menu.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 2
	_build_ui()
	_root.visible = false


func open() -> void:
	_listening = ""
	_root.visible = true
	_refresh()
	_status.text = "Pilih aksi yang ingin diganti, lalu tekan tombol barunya."


func is_open() -> bool:
	return _root.visible


func _close() -> void:
	_listening = ""
	_root.visible = false


func _input(event: InputEvent) -> void:
	if not _root.visible:
		return
	var key := event as InputEventKey
	var mouse := event as InputEventMouseButton

	# ESC: batal mengganti -> tutup panel. Ditandai handled supaya event ini
	# tidak men-toggle pause (pause_menu.gd) dan tidak lepas-tangkap mouse
	# di player.gd.
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _listening != "":
			_listening = ""
			_status.text = "Batal. Kontrol tetap seperti sebelumnya."
			_refresh()
		else:
			_close()
		return

	# Sedang menunggu tombol baru: keyboard.
	if _listening != "" and key != null and key.pressed and not key.echo:
		get_viewport().set_input_as_handled()
		_status.text = Settings.apply_binding(_listening, key)
		_listening = ""
		_refresh()
		return

	# Sedang menunggu tombol baru: mouse. Roda scroll (button 4/5) sengaja
	# dibiarkan lolos supaya daftar tetap bisa digulir saat menunggu.
	if _listening != "" and mouse != null and mouse.pressed \
			and mouse.button_index <= MOUSE_BUTTON_MIDDLE:
		get_viewport().set_input_as_handled()
		_status.text = Settings.apply_binding(_listening, mouse)
		_listening = ""
		_refresh()
		return


func _on_rebind_pressed(action: String) -> void:
	_listening = action
	_status.text = "Tekan tombol keyboard / klik mouse untuk [%s]. ESC = batal." \
			% Settings.ACTION_LABELS.get(action, action)


func _on_reset_pressed() -> void:
	_listening = ""
	Settings.reset_defaults()
	_refresh()
	_status.text = "Semua kontrol kembali ke bawaan."


func _on_back_pressed() -> void:
	_close()


func _refresh() -> void:
	for action in _buttons.keys():
		_buttons[action].text = Settings.binding_text(action)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.11, 0.96)
	sb.border_color = Color(1.0, 0.9, 0.4, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := Label.new()
	title.text = "PENGATURAN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Klik tombol di kanan untuk mengganti kontrol.\nPerubahan tersimpan otomatis."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.modulate = Color(1, 1, 1, 0.7)
	box.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 360)
	box.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(grid)

	for action in Settings.ACTION_LABELS.keys():
		var row_label := Label.new()
		row_label.text = Settings.ACTION_LABELS[action]
		row_label.add_theme_font_size_override("font_size", 15)
		row_label.custom_minimum_size = Vector2(210, 0)
		row_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(row_label)

		var b := Button.new()
		b.custom_minimum_size = Vector2(190, 34)
		b.pressed.connect(_on_rebind_pressed.bind(action))
		grid.add_child(b)
		_buttons[action] = b

	_status = Label.new()
	_status.custom_minimum_size = Vector2(500, 46)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 13)
	_status.modulate = Color(1.0, 0.9, 0.4)
	box.add_child(_status)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)
	buttons.add_child(_make_button("Reset Default", _on_reset_pressed))
	buttons.add_child(_make_button("Kembali", _on_back_pressed))

	_refresh()


func _make_button(text: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(180, 44)
	b.pressed.connect(handler)
	return b
