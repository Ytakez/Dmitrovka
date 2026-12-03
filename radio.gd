extends Node
# Автомагнитола одной машины: включение, громкость, переключение песен.
# Звук идёт через шину «Radio» (там бас и фильтр салона, см. main.gd). Работает и на паузе.

const HEADROOM_DB := -5.0         # запас по громкости под усиленный бас

var lib                           # music_library.gd
var cfg                           # game_settings.gd
var veh: Node3D                   # машина, в которой стоит магнитола
var on := false
var idx := 0
var near := 1.0                   # слышимость снаружи (0..1), её выставляет main.gd
var vol_t := 0.0                  # пока > 0 на дисплее показываем уровень громкости
var failed := false               # ни один файл не открылся
var player: AudioStreamPlayer
var _fade := 0.0
var _resume := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = AudioStreamPlayer.new()
	player.bus = "Radio"
	player.volume_db = -80.0
	player.finished.connect(next)
	add_child(player)


func count() -> int:
	return lib.tracks.size()


func set_power(v: bool) -> void:
	if v == on:
		return
	on = v
	if on:
		_fade = 0.0
		_load_current(_resume)
	else:
		if player.playing:
			_resume = player.get_playback_position()
		player.stop()


func next() -> void:
	var n := count()
	if n == 0:
		return
	idx = (idx + 1) % n
	_resume = 0.0
	if on:
		_load_current(0.0)


func prev() -> void:
	var n := count()
	if n == 0:
		return
	if on and player.playing and player.get_playback_position() > 3.0:
		player.seek(0.0)          # как в обычной магнитоле: сначала — в начало песни
		return
	idx = (idx - 1 + n) % n
	_resume = 0.0
	if on:
		_load_current(0.0)


# Папка поменялась — начинаем список заново
func library_changed() -> void:
	idx = 0
	_resume = 0.0
	if on:
		_load_current(0.0)


func _load_current(start: float) -> void:
	failed = false
	var n := count()
	if n == 0:
		player.stop()
		return
	idx = clampi(idx, 0, n - 1)
	for _i in n:
		var s: AudioStream = lib.load_stream(lib.tracks[idx])
		if s != null:
			player.stream = s
			player.play(start if start < s.get_length() - 1.0 else 0.0)
			return
		idx = (idx + 1) % n       # файл не открылся — пробуем следующий
		start = 0.0
	failed = true
	player.stop()


func title() -> String:
	if count() == 0:
		return ""
	return lib.title_of(lib.tracks[clampi(idx, 0, count() - 1)])


func time_text() -> String:
	var t := int(player.get_playback_position()) if player.playing else int(_resume)
	return "%d:%02d" % [t / 60, t % 60]


func length_text() -> String:
	if player.stream == null:
		return "-:--"
	var t := int(player.stream.get_length())
	return "%d:%02d" % [t / 60, t % 60]


func bump_volume() -> void:
	vol_t = 1.6


func _marq(s: String, n: int) -> String:
	if s.length() <= n:
		return s
	var pad := s + "   "
	var off := int(Time.get_ticks_msec() / 260) % pad.length()
	return (pad + pad).substr(off, n)


# Две строки для маленького дисплея на панели: n — сколько символов влезает
func display_lines(n: int) -> Array:
	if not on:
		return ["", ""]
	if count() == 0:
		return [_marq("НЕТ МУЗЫКИ", n), "ВЫБЕРИ ПАПКУ"]
	var info := "%02d/%02d  %s" % [idx + 1, count(), time_text()]
	if failed:
		return ["ОШИБКА ФАЙЛА", info]
	if vol_t > 0.0:
		return ["VOL %d" % int(round(cfg.radio_vol * 30.0)), info]
	return [_marq(title().to_upper(), n), info]


func _process(delta: float) -> void:
	vol_t = maxf(0.0, vol_t - delta)
	var want := 0.0
	if on:
		want = pow(clampf(cfg.radio_vol, 0.0, 1.0), 2.0) * near
	_fade = move_toward(_fade, want, 6.0 * delta)
	player.volume_db = HEADROOM_DB + linear_to_db(maxf(_fade, 0.00001))
