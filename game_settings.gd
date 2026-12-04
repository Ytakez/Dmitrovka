extends RefCounted
# Настройки игры. Хранятся в user://settings.cfg, применяются через apply(main).

const FILE := "user://settings.cfg"

const PRESET_NAMES := ["Низкое", "Среднее", "Высокое", "Ультра"]
const SHADOW_NAMES := ["Выкл", "Средние", "Чёткие"]
const AA_NAMES := ["Выкл", "FXAA", "MSAA 2x", "MSAA 4x"]
const SNOW_NAMES := ["Нет", "Лёгкий", "Обычный", "Метель"]
const FPS_NAMES := ["30", "60", "90", "Без предела"]
const FPS_VALUES := [30, 60, 90, 0]

# что меняет пресет: тени, сглаживание, дальность, снег, свечение, чёткость картинки
const PRESETS := [
	{"shadows": 0, "aa": 0, "view": 0.6, "snow": 1, "glow": false, "scale": 0.7, "blur": false},
	{"shadows": 1, "aa": 1, "view": 0.85, "snow": 2, "glow": false, "scale": 0.85, "blur": false},
	{"shadows": 2, "aa": 2, "view": 1.0, "snow": 2, "glow": true, "scale": 1.0, "blur": true},
	{"shadows": 2, "aa": 3, "view": 1.3, "snow": 3, "glow": true, "scale": 1.0, "blur": true},
]

var quality := 1            # 0..3, либо -1 — «своё»
var shadows := 1
var aa := 1
var view := 0.85            # дальность прорисовки, множитель
var snow := 2
var glow := false
var scale := 0.85           # чёткость картинки (разрешение 3D)
var blur := false           # размытие игры под кнопками (копирует экран каждый кадр — тяжело для телефонов)
var fps_i := 1
var show_fps := false

var master := 1.0
var engine := 1.0
var sound := true
var radio_vol := 0.6        # громкость магнитолы
var bass := 0.75            # сила баса в магнитоле
var music_dir := ""         # папка с музыкой
var money := 400            # деньги игрока, ₽
var satiety := 70.0         # сытость 0..100
var cigs := 0               # сигарет в кармане

var sens := 1.0             # чувствительность камеры
var invert_y := false


func _init() -> void:
	set_preset(2 if not OS.has_feature("mobile") else 1)


func set_preset(q: int) -> void:
	quality = clampi(q, 0, 3)
	var p: Dictionary = PRESETS[quality]
	shadows = p["shadows"]
	aa = p["aa"]
	view = p["view"]
	snow = p["snow"]
	glow = p["glow"]
	scale = p["scale"]
	blur = p["blur"]


# после ручного изменения одного из пунктов — проверяем, совпало ли это с каким-нибудь пресетом
func detect_preset() -> void:
	quality = -1
	for i in PRESETS.size():
		var p: Dictionary = PRESETS[i]
		if p["shadows"] == shadows and p["aa"] == aa and is_equal_approx(p["view"], view) \
				and p["snow"] == snow and p["glow"] == glow and is_equal_approx(p["scale"], scale) and p["blur"] == blur:
			quality = i
			return


func load_file() -> void:
	var c := ConfigFile.new()
	if c.load(FILE) != OK:
		return
	quality = int(c.get_value("gfx", "quality", quality))
	shadows = int(c.get_value("gfx", "shadows", shadows))
	aa = int(c.get_value("gfx", "aa", aa))
	view = float(c.get_value("gfx", "view", view))
	snow = int(c.get_value("gfx", "snow", snow))
	glow = bool(c.get_value("gfx", "glow", glow))
	scale = float(c.get_value("gfx", "scale", scale))
	blur = bool(c.get_value("gfx", "blur", blur))
	fps_i = int(c.get_value("gfx", "fps_i", fps_i))
	show_fps = bool(c.get_value("gfx", "show_fps", show_fps))
	master = float(c.get_value("audio", "master", master))
	engine = float(c.get_value("audio", "engine", engine))
	sound = bool(c.get_value("audio", "sound", sound))
	radio_vol = clampf(float(c.get_value("audio", "radio_vol", radio_vol)), 0.0, 1.0)
	bass = clampf(float(c.get_value("audio", "bass", bass)), 0.0, 1.0)
	music_dir = str(c.get_value("audio", "music_dir", music_dir))
	money = maxi(0, int(c.get_value("player", "money", money)))
	satiety = clampf(float(c.get_value("player", "satiety", satiety)), 0.0, 100.0)
	cigs = maxi(0, int(c.get_value("player", "cigs", cigs)))
	sens = float(c.get_value("input", "sens", sens))
	invert_y = bool(c.get_value("input", "invert_y", invert_y))
	shadows = clampi(shadows, 0, 2)
	aa = clampi(aa, 0, 3)
	snow = clampi(snow, 0, 3)
	fps_i = clampi(fps_i, 0, FPS_VALUES.size() - 1)
	view = clampf(view, 0.5, 1.5)
	scale = clampf(scale, 0.5, 1.0)


func save_file() -> void:
	var c := ConfigFile.new()
	c.set_value("gfx", "quality", quality)
	c.set_value("gfx", "shadows", shadows)
	c.set_value("gfx", "aa", aa)
	c.set_value("gfx", "view", view)
	c.set_value("gfx", "snow", snow)
	c.set_value("gfx", "glow", glow)
	c.set_value("gfx", "scale", scale)
	c.set_value("gfx", "blur", blur)
	c.set_value("gfx", "fps_i", fps_i)
	c.set_value("gfx", "show_fps", show_fps)
	c.set_value("audio", "master", master)
	c.set_value("audio", "engine", engine)
	c.set_value("audio", "sound", sound)
	c.set_value("audio", "radio_vol", radio_vol)
	c.set_value("audio", "bass", bass)
	c.set_value("audio", "music_dir", music_dir)
	c.set_value("player", "money", money)
	c.set_value("player", "satiety", satiety)
	c.set_value("player", "cigs", cigs)
	c.set_value("input", "sens", sens)
	c.set_value("input", "invert_y", invert_y)
	c.save(FILE)
