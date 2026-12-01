extends RefCounted
## Guard Point (GP): "bensin" block supaya block TIDAK bisa di-hold terus-menerus.
##
## Aturan:
## - Tiap tombol block DITEKAN (mulai block baru)  -> GP berkurang `click_cost`.
## - Selama block DITAHAN                           -> GP berkurang `hold_drain` per detik.
## - GP habis saat ditahan                          -> guard break: block putus dan
##   harus lepas tombol dulu sebelum bisa block lagi (cegah hold terus).
## - PERFECT PARRY                                  -> GP yang dipakai block itu dibalikin
##   (atau isi penuh kalau refund_all = true), jadi parry sempurna "gratis".
## - Saat tidak block, GP pelan-pelan terisi lagi (regen) setelah jeda `regen_delay`.
##
## Script ini murni logika (tanpa node), dipakai player.gd dan bisa dites sendiri.

signal changed(value: float, max_value: float)
signal broken

var max_value := 5.0
var value := 5.0
var click_cost := 1.0       ## GP terpakai tiap kali tombol block ditekan
var hold_drain := 1.0       ## GP terpakai per detik saat block ditahan
var regen := 0.5            ## GP terisi per detik saat tidak block
var regen_delay := 1.0      ## jeda (detik) setelah block berakhir sebelum regen mulai

var _regen_timer := 0.0
var _session_spent := 0.0   ## GP yang dipakai block yang sedang/baru berjalan
var _needs_release := false ## habis GP: tombol harus dilepas dulu


func setup(p_max: float, p_click: float, p_drain: float, p_regen: float, p_delay: float) -> void:
	max_value = maxf(p_max, 0.0)
	click_cost = p_click
	hold_drain = p_drain
	regen = p_regen
	regen_delay = p_delay
	reset()


func reset() -> void:
	value = max_value
	_regen_timer = 0.0
	_session_spent = 0.0
	_needs_release = false
	changed.emit(value, max_value)


## Boleh mulai block baru? (cukup GP dan tidak sedang terkunci setelah guard break)
func can_start() -> bool:
	return not _needs_release and value + 0.0001 >= click_cost


## Dipanggil sekali saat block dimulai: bayar biaya klik.
func start() -> void:
	var paid := minf(click_cost, value)
	value -= paid
	_session_spent = paid
	_regen_timer = regen_delay
	changed.emit(value, max_value)


## Dipanggil tiap physics frame.
## blocking: player sedang di state BLOCK. pressed: tombol block sedang ditekan.
## Return true kalau guard break terjadi di frame ini (player harus keluar dari block).
func tick(delta: float, blocking: bool, pressed: bool) -> bool:
	if not pressed:
		_needs_release = false
	var before := value
	var did_break := false
	if blocking:
		_regen_timer = regen_delay
		value = maxf(0.0, value - hold_drain * delta)
		_session_spent += before - value
		if value <= 0.0:
			_needs_release = true
			_session_spent = 0.0
			did_break = true
	else:
		_regen_timer = maxf(0.0, _regen_timer - delta)
		if _regen_timer <= 0.0 and value < max_value:
			value = minf(max_value, value + regen * delta)
	if not is_equal_approx(value, before):
		changed.emit(value, max_value)
	if did_break:
		broken.emit()
	return did_break


## Perfect parry: balikin GP. Return jumlah GP yang dipulihkan.
func refund(all := false) -> float:
	var before := value
	if all:
		value = max_value
	else:
		value = minf(max_value, value + _session_spent)
	_session_spent = 0.0
	changed.emit(value, max_value)
	return value - before
