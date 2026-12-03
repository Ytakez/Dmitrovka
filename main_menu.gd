extends CanvasLayer
# Главное меню, пауза, настройки и «Авторы».
# Всё рисуется кодом и управляется касаниями (в проекте emulate_mouse_from_touch выключен,
# поэтому обычные Button на телефоне не нажимались бы). Мышь на компьютере эмулирует касание.

signal play_pressed          # «Играть» — мир уже можно показывать
signal resume_pressed        # «Продолжить» в паузе
signal title_pressed         # «В главное меню» из паузы
signal settings_changed      # любая настройка изменилась — применить и сохранить

const GS := preload("res://game_settings.gd")
const SNOW_SH := preload("res://menu_snow.gdshader")
const TITLE_SH := preload("res://menu_title.gdshader")

const C_PANEL := Color(0.050, 0.078, 0.133, 0.82)
const C_EDGE := Color(0.72, 0.82, 0.95, 0.22)
const C_FROST := Color(0.93, 0.96, 0.99)
const C_MUTED := Color(0.63, 0.73, 0.86)
const C_AMBER := Color(0.95, 0.70, 0.32)
const C_AMBER_HI := Color(1.0, 0.80, 0.47)
const C_AMBER_INK := Color(0.17, 0.10, 0.02)
const C_WELL := Color(0.03, 0.055, 0.10, 0.62)

const CREDITS_TEXT := "Разработчики игры\n\nAkakio\nYtakezDev\n\n\nПасхалка «Брошенный ИЖ-2715 \"Пирожок\"»\n\nМодель: \"Abandoned Soviet Car — IZH-2715 Pirozhok\"\nАвтор: Mikhail Volkov (sketchfab.com/mgv)\nЛицензия: CC BY 4.0 (creativecommons.org/licenses/by/4.0)\n\nИзменения: вырезан кусок земли из скана, сетка упрощена, текстуры уменьшены, материалы сделаны освещаемыми.\n\nШрифты\n\nPodkova — Podkova Project Authors, лицензия SIL Open Font License 1.1.\nPT Sans — ParaType, лицензия SIL Open Font License 1.1.\n\nДвижок: Godot Engine 4 (MIT)."

class Painter extends Control:
	var cb: Callable
	func _draw() -> void:
		if cb.is_valid():
			cb.call(self)

var cfg
var music_lib                    # music_library.gd (выдаёт main.gd): считаем найденные треки
var folder_mode := false         # вместо пунктов вкладки показываем обзор папок
var browse_path := ""
var folder_rows: Array = []
var active := false
var paused_mode := false
var screen := "main"
var busy := false
var intro_t := 0.0
var screen_t := 1.0
var u := 1.0
var vs := Vector2(1280, 720)
var f_title: Font
var f_ui: Font
var f_bold: Font

var back_snow: ColorRect
var front_snow: ColorRect
var title_shadow: Painter
var title_fill: Painter
var ui: Painter
var list: Painter
var fade: ColorRect
var fps_label: Label
var fps_t := 0.0

var btns: Array = []
var tab := 0
var tabs: Array = []
var scroll := 0.0
var scroll_max := 0.0
var touches := {}
var hover_id := ""
var back_rect := Rect2()
var reset_rect := Rect2()
var panel_rect := Rect2()
var tab_rects: Array = []
var list_rect := Rect2()
var title_pos := Vector2()
var title_h := 0.0
var credits_h := 0.0
var flash_row := -1
var flash_t := 0.0
var dirty := true             # нужно перерисовать (иначе экономим батарею)
var title_dirty := true


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_fonts()
	_build_tabs()
	back_snow = _snow_rect(0.0, 6.0, 1.0, 1.0)
	add_child(back_snow)
	title_shadow = Painter.new()
	title_shadow.cb = _paint_title_shadow
	_full(title_shadow)
	add_child(title_shadow)
	title_fill = Painter.new()
	title_fill.cb = _paint_title_fill
	var tm := ShaderMaterial.new()
	tm.shader = TITLE_SH
	title_fill.material = tm
	_full(title_fill)
	add_child(title_fill)
	ui = Painter.new()
	ui.cb = _paint_ui
	_full(ui)
	add_child(ui)
	list = Painter.new()
	list.cb = _paint_list
	list.clip_contents = true
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list)
	front_snow = _snow_rect(4.0, 6.0, 0.8, 0.0)
	add_child(front_snow)
	fade = ColorRect.new()
	fade.color = Color(0.86, 0.92, 0.98, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(fade)
	add_child(fade)
	var fl := CanvasLayer.new()
	fl.layer = 99
	add_child(fl)
	fps_label = Label.new()
	fps_label.position = Vector2(14, 8)
	fps_label.add_theme_font_size_override("font_size", 20)
	fps_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.8))
	fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	fps_label.add_theme_constant_override("outline_size", 6)
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(fps_label)
	get_viewport().size_changed.connect(_layout)
	visible = false


func _full(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _snow_rect(l0: float, l1: float, inten: float, vig: float) -> ColorRect:
	var r := ColorRect.new()
	_full(r)
	var m := ShaderMaterial.new()
	m.shader = SNOW_SH
	m.set_shader_parameter("layer_from", l0)
	m.set_shader_parameter("layer_to", l1)
	m.set_shader_parameter("intensity", inten)
	m.set_shader_parameter("scrim", vig)
	m.set_shader_parameter("vignette", vig)
	r.material = m
	return r


func _load_fonts() -> void:
	var tf := load("res://fonts/Podkova.ttf") as Font
	if tf != null:
		var fv := FontVariation.new()
		fv.base_font = tf
		var tag: int = TextServerManager.get_primary_interface().name_to_tag("weight")
		fv.variation_opentype = {tag: 800}
		f_title = fv
	f_ui = load("res://fonts/PTSans-Regular.ttf") as Font
	f_bold = load("res://fonts/PTSans-Bold.ttf") as Font
	var d: Font = ThemeDB.fallback_font
	if f_title == null:
		f_title = d
	if f_ui == null:
		f_ui = d
	if f_bold == null:
		f_bold = d


# ---------------------------------------------------------------- открыть / закрыть

func open_title() -> void:
	paused_mode = false
	_open()
	intro_t = 0.0
	fade.color = Color(0.86, 0.92, 0.98, 1.0)
	create_tween().tween_property(fade, "color:a", 0.0, 1.8).set_trans(Tween.TRANS_SINE)


func open_pause() -> void:
	paused_mode = true
	_open()
	intro_t = 0.55


func _open() -> void:
	dirty = true
	title_dirty = true
	active = true
	busy = false
	visible = true
	screen = "main"
	screen_t = 1.0
	touches.clear()
	back_snow.visible = true
	front_snow.visible = true
	title_shadow.visible = true
	title_fill.visible = true
	ui.visible = true
	_make_buttons()
	_layout()


func _hide_ui() -> void:
	active = false
	for n: CanvasItem in [back_snow, front_snow, title_shadow, title_fill, ui, list]:
		n.visible = false


func close_pause() -> void:
	active = false
	visible = false


func _go(s: String) -> void:
	screen = s
	screen_t = 0.0
	scroll = 0.0
	touches.clear()
	_layout()


# ---------------------------------------------------------------- кнопки и раскладка

func _make_buttons() -> void:
	btns.clear()
	if paused_mode:
		btns.append({"id": "resume", "text": "Продолжить", "kind": "primary", "rect": Rect2(), "press": 0.0, "delay": 0.7})
	else:
		btns.append({"id": "play", "text": "Играть", "kind": "primary", "rect": Rect2(), "press": 0.0, "delay": 0.7})
	btns.append({"id": "settings", "text": "Настройки", "kind": "ghost", "rect": Rect2(), "press": 0.0, "delay": 0.85})
	if paused_mode:
		btns.append({"id": "title", "text": "В главное меню", "kind": "ghost", "rect": Rect2(), "press": 0.0, "delay": 1.0})
	else:
		btns.append({"id": "credits", "text": "Авторы", "kind": "ghost", "rect": Rect2(), "press": 0.0, "delay": 1.0})
		if not OS.has_feature("mobile") and not OS.has_feature("web"):
			btns.append({"id": "quit", "text": "Выход", "kind": "ghost", "rect": Rect2(), "press": 0.0, "delay": 1.15})


func _layout() -> void:
	if ui == null:
		return
	dirty = true
	title_dirty = true
	vs = get_viewport().get_visible_rect().size
	u = clampf(vs.y / 720.0, 0.85, 1.5)
	for n: ColorRect in [back_snow, front_snow]:
		(n.material as ShaderMaterial).set_shader_parameter("view_size", vs)
	# --- главный экран: название и кнопки слева
	var lm := clampf(vs.x * 0.075, 56.0, 170.0)
	var bw := 380.0 * u
	var h_play := 92.0 * u
	var h_sec := 70.0 * u
	var gap := 16.0 * u
	var n_sec := maxi(btns.size() - 1, 0)
	title_h = 232.0 * u
	var block := title_h + 46.0 * u + h_play + n_sec * (h_sec + gap)
	var y0 := maxf(36.0 * u, (vs.y - block) * 0.5)
	title_pos = Vector2(lm, y0)
	var y := y0 + title_h + 46.0 * u
	for i in btns.size():
		var b: Dictionary = btns[i]
		var hh := h_play if i == 0 else h_sec
		b["rect"] = Rect2(lm, y, bw, hh)
		y += hh + gap
	var tm := title_fill.material as ShaderMaterial
	tm.set_shader_parameter("y0", (y0 + 20.0 * u) / vs.y)
	tm.set_shader_parameter("y1", (y0 + title_h) / vs.y)
	# --- настройки / авторы: большая стеклянная панель
	var m := 40.0 * u
	panel_rect = Rect2(m, m, vs.x - 2.0 * m, vs.y - 2.0 * m)
	var head := 92.0 * u
	back_rect = Rect2(panel_rect.end.x - 24.0 * u - 150.0 * u, panel_rect.position.y + 20.0 * u, 150.0 * u, 54.0 * u)
	var tx := panel_rect.position.x + 24.0 * u
	var ty := panel_rect.position.y + head
	tab_rects.clear()
	for i in tabs.size():
		tab_rects.append(Rect2(tx, ty + i * 66.0 * u, 230.0 * u, 58.0 * u))
	reset_rect = Rect2(tx, panel_rect.end.y - 24.0 * u - 54.0 * u, 230.0 * u, 54.0 * u)
	var lx := tx + 230.0 * u + 28.0 * u
	list_rect = Rect2(lx, ty - 6.0 * u, panel_rect.end.x - 24.0 * u - lx, panel_rect.end.y - ty - 14.0 * u)
	if screen == "credits":
		list_rect = Rect2(panel_rect.position.x + 40.0 * u, ty - 6.0 * u, panel_rect.size.x - 80.0 * u, panel_rect.end.y - ty - 20.0 * u)
	list.position = list_rect.position
	list.size = list_rect.size
	list.visible = active and (screen == "settings" or screen == "credits")
	_update_scroll_max()


func _rows() -> Array:
	if folder_mode:
		return folder_rows
	return tabs[tab]["rows"]


func _row_h() -> float:
	return 82.0 * u


func _update_scroll_max() -> void:
	if screen == "credits":
		var w := list_rect.size.x - 20.0 * u
		credits_h = f_ui.get_multiline_string_size(CREDITS_TEXT, HORIZONTAL_ALIGNMENT_LEFT, w, int(23.0 * u)).y + 30.0 * u
		scroll_max = maxf(0.0, credits_h - list_rect.size.y)
	else:
		scroll_max = maxf(0.0, _rows().size() * _row_h() - list_rect.size.y + 8.0)
	scroll = clampf(scroll, 0.0, scroll_max)


# ---------------------------------------------------------------- настройки: описание пунктов

func _build_tabs() -> void:
	tabs = [
		{"name": "Графика", "rows": [
			{"k": "seg", "label": "Качество графики", "hint": "Готовый набор, детали ниже", "key": "quality", "opts": GS.PRESET_NAMES},
			{"k": "seg", "label": "Тени", "hint": "Тени от домов, деревьев и машины", "key": "shadows", "opts": GS.SHADOW_NAMES},
			{"k": "seg", "label": "Сглаживание", "hint": "Убирает ступеньки на краях предметов", "key": "aa", "opts": GS.AA_NAMES},
			{"k": "slider", "label": "Дальность прорисовки", "hint": "Как далеко видны дома и деревья", "key": "view", "min": 0.5, "max": 1.5, "step": 0.05},
			{"k": "slider", "label": "Чёткость картинки", "hint": "Ниже — быстрее на слабых телефонах", "key": "scale", "min": 0.5, "max": 1.0, "step": 0.05},
			{"k": "seg", "label": "Снегопад", "hint": "Густота снега в воздухе", "key": "snow", "opts": GS.SNOW_NAMES},
			{"k": "toggle", "label": "Свечение", "hint": "Мягкий ореол у ламп и гирлянд", "key": "glow"},
			{"k": "toggle", "label": "Размытие под кнопками", "hint": "Красиво, но нагружает слабые телефоны", "key": "blur"},
			{"k": "seg", "label": "Частота кадров", "hint": "Больше кадров — плавнее, но батарея садится быстрее", "key": "fps_i", "opts": GS.FPS_NAMES},
			{"k": "toggle", "label": "Показывать FPS", "hint": "Счётчик кадров в углу экрана", "key": "show_fps"},
		]},
		{"name": "Звук", "rows": [
			{"k": "slider", "label": "Общая громкость", "hint": "", "key": "master", "min": 0.0, "max": 1.0, "step": 0.05},
			{"k": "slider", "label": "Громкость двигателя", "hint": "", "key": "engine", "min": 0.0, "max": 1.0, "step": 0.05},
			{"k": "toggle", "label": "Звук двигателя", "hint": "Можно выключить совсем", "key": "sound"},
		]},
		{"name": "Музыка", "rows": [
			{"k": "btn", "id": "pick", "key": "", "label": "Папка с музыкой", "hint": "", "dyn": "music", "text": "Выбрать"},
			{"k": "slider", "label": "Громкость магнитолы", "hint": "Её же можно крутить прямо в машине", "key": "radio_vol", "min": 0.0, "max": 1.0, "step": 0.05},
			{"k": "slider", "label": "Бас", "hint": "Глубокие низкие частоты, как у сабвуфера в багажнике", "key": "bass", "min": 0.0, "max": 1.0, "step": 0.05},
		]},
		{"name": "Управление", "rows": [
			{"k": "slider", "label": "Чувствительность камеры", "hint": "Как быстро камера поворачивается за пальцем", "key": "sens", "min": 0.4, "max": 2.5, "step": 0.05},
			{"k": "toggle", "label": "Инвертировать вертикаль", "hint": "Провести вверх — смотреть вниз", "key": "invert_y"},
		]},
	]


func _get_val(key: String) -> Variant:
	return cfg.get(key)


func _set_val(key: String, v: Variant) -> void:
	dirty = true
	cfg.set(key, v)
	if key == "quality":
		cfg.set_preset(int(v))
	elif ["shadows", "aa", "view", "snow", "glow", "scale", "blur"].has(key):
		cfg.detect_preset()
	cfg.save_file()
	settings_changed.emit()


func _value_text(row: Dictionary, v: float) -> String:
	if row["key"] == "sens":
		return "%.1f×" % v
	return "%d%%" % int(round(v * 100.0))


# геометрия строки в координатах списка (без учёта прокрутки)
func _row_geo(i: int) -> Dictionary:
	var rh := _row_h()
	var row: Dictionary = _rows()[i]
	var lw := list_rect.size.x - 14.0 * u
	var top := i * rh
	var ctrl := Rect2()
	match String(row["k"]):
		"seg":
			var opts: Array = row["opts"]
			var mw := 0.0
			for o in opts:
				mw = maxf(mw, f_bold.get_string_size(String(o), HORIZONTAL_ALIGNMENT_LEFT, -1, int(22.0 * u)).x)
			var w := clampf(opts.size() * (mw + 34.0 * u), 250.0 * u, lw * 0.64)
			ctrl = Rect2(lw - w, top + (rh - 50.0 * u) * 0.5, w, 50.0 * u)
		"slider":
			var w2 := minf(400.0 * u, lw * 0.5)
			ctrl = Rect2(lw - w2, top + (rh - 50.0 * u) * 0.5, w2, 50.0 * u)
		"toggle":
			ctrl = Rect2(lw - 88.0 * u, top + (rh - 46.0 * u) * 0.5, 88.0 * u, 46.0 * u)
		"btn":
			var tw := f_bold.get_string_size(String(row.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, int(22.0 * u)).x
			var w3 := clampf(tw + 56.0 * u, 170.0 * u, lw * 0.4)
			ctrl = Rect2(lw - w3, top + (rh - 50.0 * u) * 0.5, w3, 50.0 * u)
	return {"top": top, "h": rh, "ctrl": ctrl, "w": lw}


# ---------------------------------------------------------------- кадр

func _process(delta: float) -> void:
	if cfg != null:
		fps_label.visible = cfg.show_fps
		if cfg.show_fps:
			fps_t -= delta
			if fps_t <= 0.0:
				fps_t = 0.25
				fps_label.text = "%d FPS" % int(Engine.get_frames_per_second())
	if not active:
		return
	intro_t += delta
	screen_t = minf(1.0, screen_t + delta / 0.28)
	flash_t = maxf(0.0, flash_t - delta)
	for b: Dictionary in btns:
		var want := 1.0 if _is_pressed_btn(String(b["id"])) else 0.0
		b["press"] = move_toward(float(b["press"]), want, delta * 9.0)
	var ia := _ease(clampf((intro_t - 0.25) / 0.9, 0.0, 1.0))
	title_shadow.modulate.a = ia
	title_fill.modulate.a = ia
	var off := Vector2((1.0 - ia) * -36.0 * u, 0.0)
	title_shadow.position = off
	title_fill.position = off
	front_snow.visible = screen == "main"
	var show_title := screen == "main"
	title_shadow.visible = show_title
	title_fill.visible = show_title
	list.modulate.a = _ease(screen_t)
	var anim := intro_t < 2.6 or screen_t < 1.0 or not touches.is_empty() or flash_t > 0.0
	if dirty or anim:
		dirty = false
		ui.queue_redraw()
		list.queue_redraw()
	if title_dirty:
		title_dirty = false
		title_shadow.queue_redraw()
		title_fill.queue_redraw()


func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)


func _is_pressed_btn(id: String) -> bool:
	for k in touches:
		var t: Dictionary = touches[k]
		if t["tgt"].get("t", "") == "btn" and t["tgt"].get("id", "") == id and not t["moved"]:
			return true
	return false


# ---------------------------------------------------------------- рисование

func _box(c: Control, r: Rect2, col: Color, rad: float, border := Color(0, 0, 0, 0), bw := 0.0, sh_col := Color(0, 0, 0, 0), sh_size := 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	if bw > 0.0:
		sb.border_color = border
		sb.set_border_width_all(int(maxf(1.0, bw)))
	if sh_size > 0.0:
		sb.shadow_color = sh_col
		sb.shadow_size = int(sh_size)
	c.draw_style_box(sb, r)


func _text(c: Control, f: Font, s: String, pos: Vector2, size: float, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	c.draw_string(f, pos, s, align, width, int(size), col)


func _paint_title_lines(c: Control, shadow: bool) -> void:
	var s1 := 86.0 * u
	var s2 := 128.0 * u
	var p1 := title_pos + Vector2(0.0, s1 * 0.92)
	var p2 := title_pos + Vector2(-4.0 * u, s1 * 0.92 + s2 * 0.86)
	for L: Array in [["Деревня", p1, s1], ["Дмитровка", p2, s2]]:
		var txt: String = L[0]
		var p: Vector2 = L[1]
		var sz: int = int(L[2])
		if shadow:
			# мягкая тень и тёмный контур, чтобы буквы держались на любом фоне
			for k in 4:
				var o := Vector2(0.0, (4.0 + k * 3.0) * u)
				c.draw_string_outline(f_title, p + o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, int(10.0 * u), Color(0.02, 0.04, 0.09, 0.16))
			c.draw_string_outline(f_title, p + Vector2(0, 3.0 * u), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, int(8.0 * u), Color(0.04, 0.08, 0.16, 0.85))
		else:
			c.draw_string(f_title, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color.WHITE)


func _paint_title_shadow(c: Control) -> void:
	_paint_title_lines(c, true)


func _paint_title_fill(c: Control) -> void:
	_paint_title_lines(c, false)


func _paint_ui(c: Control) -> void:
	match screen:
		"main":
			_paint_buttons(c)
		"settings", "credits":
			_paint_panel(c)


func _paint_buttons(c: Control) -> void:
	for i in btns.size():
		var b: Dictionary = btns[i]
		var a := _ease(clampf((intro_t - float(b["delay"])) / 0.7, 0.0, 1.0)) * _ease(screen_t)
		if a <= 0.0:
			continue
		var r: Rect2 = b["rect"]
		var pr := float(b["press"])
		var hov := hover_id == String(b["id"])
		r.position.x -= (1.0 - a) * 40.0 * u
		var sh := r.size * 0.03 * pr
		r = Rect2(r.position + sh * 0.5, r.size - sh)
		var rad := 20.0 * u
		if b["kind"] == "primary":
			var col := C_AMBER_HI if (hov or pr > 0.0) else C_AMBER
			col.a = a
			_box(c, r, col, rad, Color(0, 0, 0, 0), 0.0, Color(1.0, 0.62, 0.2, 0.38 * a), 26.0 * u)
			# блик сверху, чтобы кнопка не была плоской
			_box(c, Rect2(r.position + Vector2(3, 3) * u, Vector2(r.size.x - 6.0 * u, r.size.y * 0.46)), Color(1, 1, 1, 0.16 * a), rad - 3.0)
			var cy := r.position.y + r.size.y * 0.5
			var tri_x := r.position.x + 34.0 * u
			c.draw_colored_polygon(PackedVector2Array([Vector2(tri_x, cy - 13.0 * u), Vector2(tri_x + 22.0 * u, cy), Vector2(tri_x, cy + 13.0 * u)]), Color(C_AMBER_INK.r, C_AMBER_INK.g, C_AMBER_INK.b, a))
			_text(c, f_bold, String(b["text"]), Vector2(r.position.x + 74.0 * u, cy + 12.0 * u), 36.0 * u, Color(C_AMBER_INK.r, C_AMBER_INK.g, C_AMBER_INK.b, a))
		else:
			var fillc := Color(0.07, 0.11, 0.18, 0.62)
			if hov or pr > 0.0:
				fillc = Color(0.12, 0.18, 0.28, 0.78)
			fillc.a *= a
			_box(c, r, fillc, rad, Color(C_EDGE.r, C_EDGE.g, C_EDGE.b, (0.34 if hov else 0.24) * a), 1.5 * u)
			var cy2 := r.position.y + r.size.y * 0.5
			_text(c, f_bold, String(b["text"]), Vector2(r.position.x + 30.0 * u, cy2 + 10.0 * u), 29.0 * u, Color(C_FROST.r, C_FROST.g, C_FROST.b, a))


func _paint_panel(c: Control) -> void:
	var a := _ease(screen_t)
	var pr := panel_rect
	var gr := (1.0 - a) * 14.0 * u
	pr.position.y += gr
	_box(c, pr, Color(C_PANEL.r, C_PANEL.g, C_PANEL.b, C_PANEL.a * a), 26.0 * u, Color(C_EDGE.r, C_EDGE.g, C_EDGE.b, C_EDGE.a * a), 1.5 * u, Color(0, 0, 0, 0.35 * a), 40.0 * u)
	var title := "Авторы"
	if screen == "settings":
		title = "Папка с музыкой" if folder_mode else "Настройки"
	_text(c, f_title, title, Vector2(pr.position.x + 32.0 * u, pr.position.y + 62.0 * u), 44.0 * u, Color(C_FROST.r, C_FROST.g, C_FROST.b, a))
	# кнопка «Назад»
	var hb := hover_id == "back"
	var bp := _btn_pressed("back")
	var br := back_rect
	br.position.y += gr
	_box(c, br, Color(0.12, 0.18, 0.28, 0.85 if (hb or bp) else 0.6) * Color(1, 1, 1, a), 16.0 * u, Color(C_EDGE.r, C_EDGE.g, C_EDGE.b, 0.3 * a), 1.5 * u)
	_text(c, f_bold, "Назад", Vector2(br.position.x, br.position.y + br.size.y * 0.5 + 9.0 * u), 27.0 * u, Color(C_FROST.r, C_FROST.g, C_FROST.b, a), HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
	if screen != "settings":
		return
	# вкладки слева
	for i in tab_rects.size():
		var tr: Rect2 = tab_rects[i]
		tr.position.y += gr
		var sel := i == tab
		if sel:
			_box(c, tr, Color(0.95, 0.70, 0.32, 0.14 * a), 16.0 * u)
			_box(c, Rect2(tr.position.x, tr.position.y + 12.0 * u, 5.0 * u, tr.size.y - 24.0 * u), Color(C_AMBER.r, C_AMBER.g, C_AMBER.b, a), 3.0 * u)
		elif hover_id == "tab%d" % i or _btn_pressed("tab%d" % i):
			_box(c, tr, Color(1, 1, 1, 0.06 * a), 16.0 * u)
		var tc := C_AMBER_HI if sel else C_MUTED
		_text(c, f_bold, String(tabs[i]["name"]), Vector2(tr.position.x + 24.0 * u, tr.position.y + tr.size.y * 0.5 + 9.0 * u), 27.0 * u, Color(tc.r, tc.g, tc.b, a))
	# сброс
	var rr := reset_rect
	rr.position.y += gr
	var hr := hover_id == "reset" or _btn_pressed("reset")
	_box(c, rr, Color(1, 1, 1, 0.08 if hr else 0.0) * Color(1, 1, 1, a), 16.0 * u, Color(C_EDGE.r, C_EDGE.g, C_EDGE.b, 0.26 * a), 1.5 * u)
	_text(c, f_ui, "Сбросить всё", Vector2(rr.position.x, rr.position.y + rr.size.y * 0.5 + 8.0 * u), 23.0 * u, Color(C_MUTED.r, C_MUTED.g, C_MUTED.b, a), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)


func _btn_pressed(id: String) -> bool:
	for k in touches:
		var t: Dictionary = touches[k]
		if t["tgt"].get("id", "") == id and not t["moved"]:
			return true
	return false


func _paint_list(c: Control) -> void:
	var a := _ease(screen_t)
	if screen == "credits":
		var w := list_rect.size.x - 20.0 * u
		c.draw_multiline_string(f_ui, Vector2(0, 30.0 * u - scroll), CREDITS_TEXT, HORIZONTAL_ALIGNMENT_LEFT, w, int(23.0 * u), -1, C_FROST)
		_paint_scrollbar(c)
		return
	if screen != "settings" or cfg == null:
		return
	var rows := _rows()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var g := _row_geo(i)
		var y: float = float(g["top"]) - scroll
		var rh: float = g["h"]
		if y + rh < 0.0 or y > list_rect.size.y:
			continue
		if i == flash_row and flash_t > 0.0:
			_box(c, Rect2(0, y + 4.0 * u, g["w"], rh - 8.0 * u), Color(1, 1, 1, 0.05), 14.0 * u)
		# подпись и подсказка
		var hint := _row_hint(row)
		var has_hint := hint != ""
		var ly := y + rh * 0.5 + (4.0 * u if not has_hint else -4.0 * u)
		var label_w := float(g["w"]) - float(g["ctrl"].size.x) - 30.0 * u
		_text(c, f_bold, _fit(String(row["label"]), f_bold, int(27.0 * u), label_w, false), Vector2(8.0 * u, ly), 27.0 * u, C_FROST)
		if has_hint:
			_text(c, f_ui, _fit(hint, f_ui, int(19.0 * u), label_w, String(row.get("dyn", "")) == "music" or String(row.get("id", "")) == "choose"), Vector2(8.0 * u, ly + 27.0 * u), 19.0 * u, C_MUTED)
		var cr: Rect2 = g["ctrl"]
		cr.position.y -= scroll
		match String(row["k"]):
			"seg":
				_paint_seg(c, row, cr)
			"slider":
				_paint_slider(c, row, cr)
			"toggle":
				_paint_toggle(c, row, cr)
			"btn":
				_paint_btn(c, row, cr, i)
			"dir":
				var cy2 := y + rh * 0.5
				var cx2: float = float(g["w"]) - 22.0 * u
				c.draw_polyline(PackedVector2Array([Vector2(cx2 - 8.0 * u, cy2 - 13.0 * u), Vector2(cx2, cy2), Vector2(cx2 - 8.0 * u, cy2 + 13.0 * u)]), C_MUTED, 3.0 * u, true)
		if i < rows.size() - 1:
			c.draw_line(Vector2(8.0 * u, y + rh), Vector2(g["w"], y + rh), Color(1, 1, 1, 0.07), 1.0)
	_paint_scrollbar(c)


func _paint_btn(c: Control, row: Dictionary, r: Rect2, i: int) -> void:
	var hot := i == flash_row and flash_t > 0.0
	_box(c, r, C_AMBER_HI if hot else C_AMBER, 14.0 * u, Color(0, 0, 0, 0), 0.0, Color(1.0, 0.62, 0.2, 0.25), 10.0 * u)
	_text(c, f_bold, String(row.get("text", "")), Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 8.0 * u), 22.0 * u, C_AMBER_INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _row_hint(row: Dictionary) -> String:
	if String(row.get("dyn", "")) == "music":
		return _music_hint()
	return String(row["hint"])


func _tracks_word(n: int) -> String:
	var m10 := n % 10
	var m100 := n % 100
	if m10 == 1 and m100 != 11:
		return "трек"
	if m10 >= 2 and m10 <= 4 and (m100 < 12 or m100 > 14):
		return "трека"
	return "треков"


func _music_hint() -> String:
	if cfg.music_dir == "":
		return "Папка не выбрана. Нажми «Выбрать» и укажи, где лежат mp3, ogg или wav"
	var n: int = music_lib.tracks.size() if music_lib != null else 0
	var tail := ("  •  найдено %d %s" % [n, _tracks_word(n)]) if n > 0 else "  •  музыки в папке не найдено"
	return String(cfg.music_dir) + tail


# Обрезает строку с многоточием, чтобы влезла в max_w (у путей отрезаем начало — конец важнее)
func _fit(t: String, f: Font, px: int, max_w: float, keep_tail: bool) -> String:
	if max_w <= 40.0 or f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= max_w:
		return t
	var lo := 0
	var hi := t.length()
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		var cand := ("…" + t.right(mid)) if keep_tail else (t.left(mid) + "…")
		if f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= max_w:
			lo = mid
		else:
			hi = mid - 1
	return ("…" + t.right(lo)) if keep_tail else (t.left(lo) + "…")


func _paint_seg(c: Control, row: Dictionary, r: Rect2) -> void:
	var opts: Array = row["opts"]
	var cur: int = int(_get_val(String(row["key"])))
	_box(c, r, C_WELL, 16.0 * u, Color(C_EDGE.r, C_EDGE.g, C_EDGE.b, 0.2), 1.2 * u)
	var sw := r.size.x / float(opts.size())
	for i in opts.size():
		var sr := Rect2(r.position.x + i * sw + 4.0 * u, r.position.y + 4.0 * u, sw - 8.0 * u, r.size.y - 8.0 * u)
		var on := i == cur
		if on:
			_box(c, sr, C_AMBER, 12.0 * u, Color(0, 0, 0, 0), 0.0, Color(1.0, 0.62, 0.2, 0.25), 10.0 * u)
		_text(c, f_bold, String(opts[i]), Vector2(sr.position.x, sr.position.y + sr.size.y * 0.5 + 8.0 * u), 22.0 * u, C_AMBER_INK if on else C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)


func _paint_slider(c: Control, row: Dictionary, r: Rect2) -> void:
	var v: float = float(_get_val(String(row["key"])))
	var lo: float = row["min"]
	var hi: float = row["max"]
	var t := clampf((v - lo) / (hi - lo), 0.0, 1.0)
	var vw := 84.0 * u
	var x0 := r.position.x + 6.0 * u
	var x1 := r.end.x - vw - 14.0 * u
	var cy := r.position.y + r.size.y * 0.5
	_box(c, Rect2(x0, cy - 4.0 * u, x1 - x0, 8.0 * u), Color(1, 1, 1, 0.14), 4.0 * u)
	_box(c, Rect2(x0, cy - 4.0 * u, (x1 - x0) * t, 8.0 * u), C_AMBER, 4.0 * u)
	var kp := Vector2(x0 + (x1 - x0) * t, cy)
	c.draw_circle(kp, 19.0 * u, Color(0, 0, 0, 0.3))
	c.draw_circle(kp, 16.0 * u, C_FROST)
	c.draw_circle(kp, 7.0 * u, C_AMBER)
	_text(c, f_bold, _value_text(row, v), Vector2(r.end.x - vw, cy + 9.0 * u), 24.0 * u, C_FROST, HORIZONTAL_ALIGNMENT_RIGHT, vw)


func _paint_toggle(c: Control, row: Dictionary, r: Rect2) -> void:
	var on: bool = bool(_get_val(String(row["key"])))
	_box(c, r, C_AMBER if on else Color(1, 1, 1, 0.14), r.size.y * 0.5, Color(0, 0, 0, 0), 0.0, Color(1.0, 0.62, 0.2, 0.25) if on else Color(0, 0, 0, 0), 10.0 * u if on else 0.0)
	var kr := r.size.y * 0.5 - 6.0 * u
	var kx := r.end.x - r.size.y * 0.5 if on else r.position.x + r.size.y * 0.5
	c.draw_circle(Vector2(kx, r.position.y + r.size.y * 0.5), kr, C_AMBER_INK if on else C_MUTED)


func _paint_scrollbar(c: Control) -> void:
	if scroll_max <= 0.0:
		return
	var th := maxf(40.0 * u, list_rect.size.y * list_rect.size.y / (list_rect.size.y + scroll_max))
	var ty := (list_rect.size.y - th) * (scroll / scroll_max)
	_box(c, Rect2(list_rect.size.x - 7.0 * u, ty, 5.0 * u, th), Color(1, 1, 1, 0.28), 3.0 * u)


# ---------------------------------------------------------------- ввод

func _input(e: InputEvent) -> void:
	if not active or busy:
		return
	dirty = true
	if e is InputEventScreenTouch:
		if e.pressed:
			_touch_down(e.index, e.position)
		else:
			_touch_up(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		_touch_move(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion:
		hover_id = String(_target_at(e.position).get("id", ""))
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll = clampf(scroll - 70.0 * u, 0.0, scroll_max)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll = clampf(scroll + 70.0 * u, 0.0, scroll_max)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		if screen != "main":
			_back()
		elif paused_mode:
			_act("resume")
		get_viewport().set_input_as_handled()


# что находится под пальцем
func _target_at(p: Vector2) -> Dictionary:
	if screen == "main":
		for b: Dictionary in btns:
			if (b["rect"] as Rect2).grow(6.0 * u).has_point(p):
				return {"t": "btn", "id": String(b["id"])}
		return {}
	if back_rect.grow(8.0 * u).has_point(p):
		return {"t": "btn", "id": "back"}
	if screen == "credits":
		if list_rect.has_point(p):
			return {"t": "scroll"}
		return {}
	for i in tab_rects.size():
		if (tab_rects[i] as Rect2).grow(4.0 * u).has_point(p):
			return {"t": "btn", "id": "tab%d" % i}
	if reset_rect.has_point(p):
		return {"t": "btn", "id": "reset"}
	if list_rect.has_point(p):
		var local := p - list_rect.position
		var rows := _rows()
		for i in rows.size():
			var g := _row_geo(i)
			var top: float = float(g["top"]) - scroll
			if local.y < top or local.y > top + float(g["h"]):
				continue
			var k := String(rows[i]["k"])
			var cr: Rect2 = g["ctrl"]
			cr.position.y -= scroll
			if k == "toggle" or k == "dir":
				return {"t": "row", "i": i, "k": k, "id": "row%d" % i}
			if cr.grow(10.0 * u).has_point(local):
				return {"t": "row", "i": i, "k": k, "id": "row%d" % i}
			return {"t": "scroll"}
	return {}


func _touch_down(idx: int, p: Vector2) -> void:
	var tgt := _target_at(p)
	touches[idx] = {"start": p, "last": p, "tgt": tgt, "moved": false, "scroll0": scroll}
	if tgt.get("t", "") == "row" and String(tgt["k"]) == "slider":
		_slider_to(int(tgt["i"]), p)


func _touch_move(idx: int, p: Vector2) -> void:
	if not touches.has(idx):
		return
	var t: Dictionary = touches[idx]
	t["last"] = p
	var tt: String = t["tgt"].get("t", "")
	if tt == "row" and String(t["tgt"]["k"]) == "slider":
		_slider_to(int(t["tgt"]["i"]), p)
		return
	if (p - (t["start"] as Vector2)).length() > 14.0 * u:
		t["moved"] = true
	if t["moved"] and (tt == "scroll" or tt == "row"):
		scroll = clampf(float(t["scroll0"]) - (p.y - (t["start"] as Vector2).y), 0.0, scroll_max)


func _touch_up(idx: int, p: Vector2) -> void:
	if not touches.has(idx):
		return
	var t: Dictionary = touches[idx]
	touches.erase(idx)
	if t["moved"]:
		return
	var tgt: Dictionary = t["tgt"]
	var tt: String = tgt.get("t", "")
	if tt == "btn":
		if String(_target_at(p).get("id", "")) == String(tgt["id"]):
			_act(String(tgt["id"]))
	elif tt == "row":
		var i: int = tgt["i"]
		var row: Dictionary = _rows()[i]
		var key := String(row.get("key", ""))
		flash_row = i
		flash_t = 0.18
		match String(row["k"]):
			"btn", "dir":
				_row_action(row)
			"toggle":
				_set_val(key, not bool(_get_val(key)))
			"seg":
				var g := _row_geo(i)
				var cr: Rect2 = g["ctrl"]
				var lx := p.x - list_rect.position.x - cr.position.x
				var n: int = (row["opts"] as Array).size()
				_set_val(key, clampi(int(floor(lx / (cr.size.x / float(n)))), 0, n - 1))


func _slider_to(i: int, p: Vector2) -> void:
	var row: Dictionary = _rows()[i]
	var g := _row_geo(i)
	var cr: Rect2 = g["ctrl"]
	var vw := 84.0 * u
	var x0 := cr.position.x + 6.0 * u + list_rect.position.x
	var x1 := cr.end.x - vw - 14.0 * u + list_rect.position.x
	var t := clampf((p.x - x0) / (x1 - x0), 0.0, 1.0)
	var lo: float = row["min"]
	var hi: float = row["max"]
	var st: float = row["step"]
	var v := snappedf(lo + (hi - lo) * t, st)
	var key := String(row["key"])
	if not is_equal_approx(float(_get_val(key)), v):
		_set_val(key, clampf(v, lo, hi))


func _back() -> void:
	if screen == "settings" and folder_mode:
		folder_mode = false
		scroll = 0.0
		_update_scroll_max()
		dirty = true
	else:
		_go("main")


func _act(id: String) -> void:
	if id.begins_with("tab"):
		tab = int(id.substr(3))
		folder_mode = false
		scroll = 0.0
		_update_scroll_max()
		return
	match id:
		"play":
			_play()
		"resume":
			busy = true
			active = false
			visible = false
			resume_pressed.emit()
		"title":
			busy = true
			var tw := create_tween()
			tw.tween_property(fade, "color:a", 1.0, 0.4).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(func() -> void: title_pressed.emit())
		"settings":
			_go("settings")
		"credits":
			_go("credits")
		"back":
			_back()
		"quit":
			get_tree().quit()
		"reset":
			var keep_fps: bool = cfg.show_fps
			cfg.set_preset(2 if not OS.has_feature("mobile") else 1)
			cfg.fps_i = 1
			cfg.show_fps = keep_fps
			cfg.master = 1.0
			cfg.engine = 1.0
			cfg.sound = true
			cfg.radio_vol = 0.6
			cfg.bass = 0.75
			cfg.sens = 1.0
			cfg.invert_y = false
			cfg.save_file()
			settings_changed.emit()


# «Играть»: вспышка метели, игра стартует под белым, потом метель рассеивается
func _play() -> void:
	busy = true
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		_hide_ui()
		play_pressed.emit())
	tw.tween_property(fade, "color:a", 0.0, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		busy = false
		visible = false)


# ---------------------------------------------------------------- выбор папки с музыкой

func _row_action(row: Dictionary) -> void:
	match String(row.get("id", "")):
		"pick":
			_pick_folder()
		"choose":
			_set_music_dir(browse_path)
		"up":
			browse_path = _parent_dir(browse_path)
			_refresh_folder_rows()
		"enter":
			browse_path = String(row["path"])
			_refresh_folder_rows()


func _set_music_dir(p: String) -> void:
	cfg.music_dir = p
	if music_lib != null:
		music_lib.dir = "<rescan>"      # заставляем main.gd перечитать список, даже если папка та же
	cfg.save_file()
	settings_changed.emit()
	folder_mode = false
	scroll = 0.0
	_update_scroll_max()
	dirty = true


# Где начинать обзор: выбранная ранее папка, системная «Музыка» или домашняя папка
func _start_dir() -> String:
	var cands: Array[String] = [String(cfg.music_dir), OS.get_system_dir(OS.SYSTEM_DIR_MUSIC), OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), OS.get_environment("HOME"), OS.get_environment("USERPROFILE")]
	for cnd in cands:
		if cnd != "" and DirAccess.dir_exists_absolute(cnd):
			return cnd.replace("\\", "/")
	return "" if OS.get_name() == "Windows" else "/"


func _pick_folder() -> void:
	# на компьютере сначала пробуем родное окно выбора папки; на телефоне и если не вышло — свой обзор папок
	if not OS.has_feature("mobile") and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show("Папка с музыкой", _start_dir(), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_DIR, PackedStringArray(), _on_native_dir)
		if err == OK:
			return
	_open_folder_browser()


func _on_native_dir(status: bool, paths: PackedStringArray, _filter: int) -> void:
	if status and paths.size() > 0:
		_set_music_dir.call_deferred(paths[0])


func _open_folder_browser() -> void:
	if OS.get_name() == "Android":
		OS.request_permissions()      # без доступа к файлам Android не покажет чужие папки
	folder_mode = true
	browse_path = _start_dir()
	_refresh_folder_rows()


func _has_up(p: String) -> bool:
	if p == "":
		return false
	if OS.get_name() == "Windows":
		return true
	return p != "/"


func _parent_dir(p: String) -> String:
	p = p.replace("\\", "/")
	if p.length() > 1 and p.ends_with("/"):
		p = p.left(p.length() - 1)
	if p.length() <= 1:
		return "" if OS.get_name() == "Windows" else "/"
	var b := p.get_base_dir()
	if b == "" or b == p:
		return "" if OS.get_name() == "Windows" else "/"
	if b.length() == 2 and b.ends_with(":"):
		b += "/"
	return b


func _list_dirs(p: String) -> Array:
	var out: Array = []
	if p == "" and OS.get_name() == "Windows":
		for i in DirAccess.get_drive_count():
			var dn := DirAccess.get_drive_name(i)
			out.append({"name": dn, "path": dn + "/"})
		return out
	var d := DirAccess.open(p)
	if d == null:
		return out
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if d.current_is_dir() and not fn.begins_with("."):
			out.append({"name": fn, "path": p.path_join(fn)})
		fn = d.get_next()
	d.list_dir_end()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["name"]).naturalnocasecmp_to(String(b["name"])) < 0)
	return out


func _refresh_folder_rows() -> void:
	folder_rows = []
	var p := browse_path
	if p != "":
		folder_rows.append({"k": "btn", "id": "choose", "key": "", "label": "Выбрать эту папку", "hint": p, "text": "Выбрать"})
	else:
		folder_rows.append({"k": "dir", "id": "none", "key": "", "label": "Выбери диск", "hint": ""})
	if _has_up(p):
		folder_rows.append({"k": "dir", "id": "up", "key": "", "label": "←  Наверх", "hint": ""})
	var dirs := _list_dirs(p)
	for d: Dictionary in dirs:
		folder_rows.append({"k": "dir", "id": "enter", "key": "", "path": d["path"], "label": d["name"], "hint": ""})
	if dirs.is_empty() and p != "":
		folder_rows.append({"k": "dir", "id": "none", "key": "", "label": "Вложенных папок нет", "hint": "Если папок не видно, разреши игре доступ к файлам в настройках телефона"})
	scroll = 0.0
	_update_scroll_max()
	dirty = true
