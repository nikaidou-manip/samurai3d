extends RefCounted
## Pengaturan kontrol: simpan / muat binding tombol ke user://settings.cfg.
##
## Semua fungsinya STATIC — tidak perlu autoload, tinggal preload lalu panggil.
## Saat game jalan, InputMap dipakai sebagai sumber kebenaran; file CFG hanya
## menyimpan perubahan supaya binding tetap dipakai setelah game ditutup.
##
## Pemakaian:
##   Settings.load_bindings()              # sekali di main.gd _ready
##   Settings.apply_binding("jump", ev)    # dari menu pengaturan
##   Settings.reset_defaults()
##   Settings.binding_text("jump")         # -> "Space"

const SAVE_PATH := "user://settings.cfg"

# Binding bawaan, HARUS sama dengan pendaftaran di scripts/main.gd.
# Format: ["key", KEY_X] untuk keyboard, ["mouse", MOUSE_BUTTON_X] untuk mouse.
const DEFAULTS := {
	"move_forward": [["key", KEY_W]],
	"move_back": [["key", KEY_S]],
	"move_left": [["key", KEY_A]],
	"move_right": [["key", KEY_D]],
	"run": [["key", KEY_SHIFT]],
	"jump": [["key", KEY_SPACE]],
	"block": [["key", KEY_F]],
	"skill": [["key", KEY_E]],
	"attack": [["mouse", MOUSE_BUTTON_LEFT]],
	"dash": [["mouse", MOUSE_BUTTON_RIGHT]],
}

# Nama aksi versi Indonesia untuk menu pengaturan (urutan = urutan tampil).
const ACTION_LABELS := {
	"move_forward": "Jalan Depan",
	"move_back": "Jalan Mundur",
	"move_left": "Jalan Kiri",
	"move_right": "Jalan Kanan",
	"run": "Lari",
	"jump": "Lompat",
	"block": "Blok",
	"skill": "Skill AoE",
	"attack": "Serang",
	"dash": "Dash",
}


## Baca file setting dan pasang bindingnya ke InputMap.
## Dipanggil setelah main.gd mendaftarkan default, jadi tersimpanan menimpa.
static func load_bindings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return  # belum ada file setting -> pakai default dari main.gd
	for action in DEFAULTS.keys():
		var raw = cf.get_value("controls", action, null)
		if raw == null:
			continue
		var events: Array = []
		for s in raw:
			var e := _decode_event(str(s))
			if e != null:
				events.append(e)
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		# Daftar kosong tersimpan berarti user sengaja mencabut semua tombol
		# aksi ini (karena mindahin tombolnya ke aksi lain) — dihormati.
		InputMap.action_erase_events(action)
		for e in events:
			InputMap.action_add_event(action, e)


## Tulis kondisi InputMap sekarang ke file setting.
static func save_bindings() -> void:
	var cf := ConfigFile.new()
	for action in DEFAULTS.keys():
		var codes := PackedStringArray()
		var events: Array = []
		if InputMap.has_action(action):
			events = InputMap.action_get_events(action)
		for e in events:
			var s := _encode_event(e)
			if s != "":
				codes.append(s)
		if codes.is_empty():
			codes = _defaults_codes(action)
		cf.set_value("controls", action, codes)
	cf.save(SAVE_PATH)


## Kembalikan semua aksi ke binding bawaan, lalu simpan.
static func reset_defaults() -> void:
	for action in DEFAULTS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for spec in DEFAULTS[action]:
			InputMap.action_add_event(action, _make_event(spec[0], spec[1]))
	save_bindings()


## Pasang event baru untuk sebuah aksi, simpan, lalu kembalikan teks status
## untuk ditampilkan di menu pengaturan.
## Kalau tombol ini dipakai aksi lain, tombolnya DIAMBIL dari aksi itu
## (ditukar, bukan dobel), supaya satu tombol tidak mengendalikan dua aksi.
static func apply_binding(action: String, event: InputEvent) -> String:
	var label: String = ACTION_LABELS.get(action, action)
	var code := _encode_event(event)
	if code == "":
		return "%s: event itu tidak bisa dipakai sebagai kontrol." % label
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for e in InputMap.action_get_events(action):
		if _same_event(e, event):
			return "%s memang sudah pakai %s." % [label, _event_text(event)]
	# Ambil tombol ini dari aksi lain biar tidak dobel.
	var moved := ""
	for other in DEFAULTS.keys():
		if other == action or not InputMap.has_action(other):
			continue
		for e in InputMap.action_get_events(other).duplicate():
			if _same_event(e, event):
				InputMap.action_erase_event(other, e)
				moved = ACTION_LABELS.get(other, other)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	save_bindings()
	if moved != "":
		return "%s sekarang: %s (diambil dari %s)." % [label, _event_text(event), moved]
	return "%s sekarang: %s." % [label, _event_text(event)]


## Teks tombol yang dipakai sebuah aksi, mis. "W" atau "Klik Kiri".
## Aksi terdaftar tapi tanpa tombol -> "- kosong -". Aksi belum terdaftar
## di InputMap (mis. baru di menu utama) -> tampilkan binding bawaan.
static func binding_text(action: String) -> String:
	var parts := PackedStringArray()
	if InputMap.has_action(action):
		for e in InputMap.action_get_events(action):
			var t := _event_text(e)
			if t != "" and not parts.has(t):
				parts.append(t)
		if parts.is_empty():
			return "- kosong -"
	for spec in DEFAULTS.get(action, []):
		var t2 := _event_text(_make_event(spec[0], spec[1]))
		if t2 != "" and not parts.has(t2):
			parts.append(t2)
	return " / ".join(parts)


static func _encode_event(e: InputEvent) -> String:
	var k := e as InputEventKey
	if k != null:
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if code == KEY_NONE:
			return ""
		return "key:%d" % code
	var m := e as InputEventMouseButton
	if m != null:
		return "mouse:%d" % m.button_index
	return ""


static func _decode_event(code: String) -> InputEvent:
	var parts := code.split(":")
	if parts.size() != 2:
		return null
	if parts[0] == "key":
		var e := InputEventKey.new()
		e.physical_keycode = int(parts[1])
		return e
	if parts[0] == "mouse":
		var m := InputEventMouseButton.new()
		m.button_index = int(parts[1])
		return m
	return null


static func _make_event(kind: String, code: int) -> InputEvent:
	if kind == "key":
		var e := InputEventKey.new()
		e.physical_keycode = code
		return e
	var m := InputEventMouseButton.new()
	m.button_index = code
	return m


static func _event_text(e: InputEvent) -> String:
	var k := e as InputEventKey
	if k != null:
		var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return OS.get_keycode_string(code)
	var m := e as InputEventMouseButton
	if m != null:
		return _mouse_name(m.button_index)
	return ""


static func _mouse_name(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT:
			return "Klik Kiri"
		MOUSE_BUTTON_RIGHT:
			return "Klik Kanan"
		MOUSE_BUTTON_MIDDLE:
			return "Klik Tengah"
		_:
			return "Mouse %d" % button


static func _same_event(a: InputEvent, b: InputEvent) -> bool:
	var ka := a as InputEventKey
	var kb := b as InputEventKey
	if ka != null and kb != null:
		var code_a: Key = ka.physical_keycode if ka.physical_keycode != KEY_NONE else ka.keycode
		var code_b: Key = kb.physical_keycode if kb.physical_keycode != KEY_NONE else kb.keycode
		return code_a != KEY_NONE and code_a == code_b
	var ma := a as InputEventMouseButton
	var mb := b as InputEventMouseButton
	if ma != null and mb != null:
		return ma.button_index == mb.button_index
	return false


static func _defaults_codes(action: String) -> PackedStringArray:
	var codes := PackedStringArray()
	for spec in DEFAULTS.get(action, []):
		var s := _encode_event(_make_event(spec[0], spec[1]))
		if s != "":
			codes.append(s)
	return codes
