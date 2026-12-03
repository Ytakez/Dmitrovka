extends Control
# 2D-карта деревни Дмитровка: вид сверху, север сверху.
#   • тянуть пальцем — двигать карту, щипок / колесо мыши / кнопки «+» «−» — масштаб
#   • тап по метке или по строке списка — выбрать место: показываем расстояние и направление
#   • кнопка «◎» — вернуться к себе; ✕ / Esc / Tab — закрыть
# Картинка dmitrovka_map.png нарисована по самой карте (tools/render_map.py), метки рисуются поверх.
# Пока карта открыта, игра стоит на паузе (это делает main.gd), поэтому узел работает в режиме ALWAYS.

signal closed

const MAP_PATH := "res://dmitrovka_map.png"
const MAP_X0 := -290.0          # мировые координаты (x, z) левого верхнего угла картинки, м
const MAP_Z0 := -490.0
const PX_PER_M := 2.0           # пикселей картинки на метр
const ZOOM_MAX := 3.2
const TAP_SLOP := 14.0
const PIN_R := 17.0
const BTN_R := 32.0
const BTN_IDS := ["close", "zin", "zout", "me"]
const LEG_X := 20.0
const LEG_Y := 76.0
const LEG_W := 270.0
const ROW_H := 46.0

const KIND_COL := {
	"home": Color(0.96, 0.76, 0.26),
	"shop": Color(0.24, 0.70, 0.44),
	"club": Color(0.63, 0.42, 0.84),
	"school": Color(0.94, 0.54, 0.24),
	"clinic": Color(0.90, 0.28, 0.30),
	"post": Color(0.36, 0.55, 0.94),
	"bus": Color(0.18, 0.48, 0.85),
	"pond": Color(0.22, 0.71, 0.85),
	"road": Color(0.52, 0.58, 0.68),
}

# Метки. pos — мировые координаты (x, z). В самой модели деревни нет отдельных «магазина» и «клуба»,
# поэтому они поставлены на крупные дома у трассы — меняйте координаты или добавляйте строки, карта подхватит.
# kind: home, shop, club, school, clinic, post, bus, pond, road.  "hide": true — не показывать в списке слева.
# "far": "14 км" — вместо расстояния по прямой показывать эту надпись.
const PLACES := [
	{"name": "Мой дом", "kind": "home", "pos": Vector2(-140.0, -30.0)},
	{"name": "Магазин", "kind": "shop", "pos": Vector2(20.7, -106.0)},
	{"name": "Клуб", "kind": "club", "pos": Vector2(-22.1, -134.3)},
	{"name": "Остановка", "kind": "bus", "pos": Vector2(8.6, -148.0)},
	{"name": "Остановка", "kind": "bus", "pos": Vector2(-8.6, -172.0), "hide": true},
	{"name": "Школа", "kind": "school", "pos": Vector2(-142.2, -204.7)},
	{"name": "Почта", "kind": "post", "pos": Vector2(23.6, 10.4)},
	{"name": "Медпункт", "kind": "clinic", "pos": Vector2(22.0, 207.8)},
	{"name": "Пруд", "kind": "pond", "pos": Vector2(-188.9, 44.9)},
	{"name": "Знаменка", "kind": "road", "pos": Vector2(3.0, -474.0), "far": "14 км"},
]

var state_fn: Callable                      # main.gd отдаёт сюда словарь: me, dir, on_foot, cars
var st: Dictionary = {}
var tex: Texture2D
var tex_size := Vector2(1180.0, 1740.0)
var zoom := 0.9                             # экранных пикселей на пиксель картинки
var view_c := Vector2(590.0, 870.0)         # точка картинки под центром экрана
var sel := -1                               # выбранная метка (индекс в PLACES)
var touches := {}                           # палец -> позиция
var tstart := {}                            # палец -> {p, moved, ui}
var pinch_d := 0.0
var pinch_mid := Vector2.ZERO
var f_bold: Font
var f_reg: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	f_bold = load("res://fonts/PTSans-Bold.ttf") as Font
	f_reg = load("res://fonts/PTSans-Regular.ttf") as Font
	if f_bold == null:
		f_bold = ThemeDB.fallback_font
	if f_reg == null:
		f_reg = ThemeDB.fallback_font
	_load_tex()
	visible = false


# Картинку грузим как есть, но достраиваем mip-уровни: при полном отдалении карта сильно уменьшается
func _load_tex() -> void:
	var t := load(MAP_PATH) as Texture2D
	if t == null:
		push_warning("Карта: не найден файл " + MAP_PATH)
		return
	tex = t
	var img := t.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	tex_size = Vector2(tex.get_width(), tex.get_height())


# размер экрана берём у окна сами (якоря под CanvasLayer не всегда успевают сработать)
func _fit_screen() -> void:
	var vs := get_viewport().get_visible_rect().size
	if position != Vector2.ZERO:
		position = Vector2.ZERO
	if size != vs:
		size = vs


func open() -> void:
	_fit_screen()
	_refresh_state()
	touches.clear()
	tstart.clear()
	pinch_d = 0.0
	sel = -1
	visible = true
	focus_world(_me(), 0.9)
	queue_redraw()


func _close() -> void:
	visible = false
	touches.clear()
	tstart.clear()
	closed.emit()


func _refresh_state() -> void:
	if state_fn.is_valid():
		st = state_fn.call() as Dictionary


func _process(_delta: float) -> void:
	if not visible:
		return
	_fit_screen()
	_refresh_state()
	queue_redraw()


func _me() -> Vector2:
	return st.get("me", Vector2.ZERO)


# ---------------------------------------------------------------- координаты

func w2m(w: Vector2) -> Vector2:
	return (w - Vector2(MAP_X0, MAP_Z0)) * PX_PER_M


func m2s(m: Vector2) -> Vector2:
	return (m - view_c) * zoom + size * 0.5


func w2s(w: Vector2) -> Vector2:
	return m2s(w2m(w))


func s2m(s: Vector2) -> Vector2:
	return (s - size * 0.5) / zoom + view_c


func min_zoom() -> float:
	return maxf(0.15, minf(size.x / tex_size.x, size.y / tex_size.y))


func clamp_view() -> void:
	zoom = clampf(zoom, min_zoom(), ZOOM_MAX)
	var half := size * 0.5 / zoom
	var pad := 220.0 / zoom                  # можно чуть «выехать» за край, чтобы дотянуться из-под списка
	for ax in 2:
		var ext: float = tex_size[ax]
		if ext * zoom <= size[ax]:
			view_c[ax] = ext * 0.5
		else:
			view_c[ax] = clampf(view_c[ax], half[ax] - pad, ext - half[ax] + pad)


func zoom_at(s: Vector2, z: float) -> void:
	var mp := s2m(s)
	zoom = clampf(z, min_zoom(), ZOOM_MAX)
	view_c = mp - (s - size * 0.5) / zoom
	clamp_view()


# поставить мировую точку w в точку экрана target (по умолчанию — центр)
func focus_world(w: Vector2, z: float, target := Vector2(-1.0, -1.0)) -> void:
	zoom = clampf(z, min_zoom(), ZOOM_MAX)
	var t := size * 0.5 if target.x < 0.0 else target
	view_c = w2m(w) - (t - size * 0.5) / zoom
	clamp_view()


func select_place(i: int, do_focus: bool) -> void:
	sel = i
	if do_focus and i >= 0:
		var pl: Dictionary = PLACES[i]
		var p: Vector2 = pl["pos"]
		focus_world(p, maxf(zoom, 1.2), Vector2(size.x * 0.58, size.y * 0.5))


# ---------------------------------------------------------------- раскладка интерфейса

func btn_center(id: String) -> Vector2:
	var x := size.x - 56.0
	match id:
		"close":
			return Vector2(x, 56.0)
		"zin":
			return Vector2(x, size.y * 0.5 - 56.0)
		"zout":
			return Vector2(x, size.y * 0.5 + 24.0)
		"me":
			return Vector2(x, size.y * 0.5 + 104.0)
	return Vector2(-1000.0, -1000.0)


func legend_items() -> Array:
	var out: Array = []
	for i in PLACES.size():
		var pl: Dictionary = PLACES[i]
		if not bool(pl.get("hide", false)):
			out.append(i)
	return out


func legend_rect() -> Rect2:
	return Rect2(LEG_X, LEG_Y, LEG_W, 12.0 + legend_items().size() * ROW_H)


func row_rect(row: int) -> Rect2:
	return Rect2(LEG_X + 6.0, LEG_Y + 6.0 + row * ROW_H, LEG_W - 12.0, ROW_H - 4.0)


func chip_rect() -> Rect2:
	var w := minf(700.0, size.x - 420.0)
	return Rect2(size.x * 0.5 - w * 0.5 + 40.0, size.y - 66.0, w, 48.0)


func ui_hit(p: Vector2) -> bool:
	for id in BTN_IDS:
		if p.distance_to(btn_center(id)) <= BTN_R + 8.0:
			return true
	return legend_rect().has_point(p) or chip_rect().has_point(p)


# ---------------------------------------------------------------- ввод

func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventKey:
		var k := e as InputEventKey
		if k.pressed and not k.echo:
			match k.physical_keycode:
				KEY_ESCAPE, KEY_TAB, KEY_BACKSPACE:
					_close()
				KEY_EQUAL, KEY_KP_ADD:
					zoom_at(size * 0.5, zoom * 1.3)
				KEY_MINUS, KEY_KP_SUBTRACT:
					zoom_at(size * 0.5, zoom / 1.3)
				KEY_HOME:
					focus_world(_me(), maxf(zoom, 1.0))
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(mb.position, zoom * 1.18)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(mb.position, zoom / 1.18)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenTouch:
		var te := e as InputEventScreenTouch
		if te.pressed:
			touches[te.index] = te.position
			tstart[te.index] = {"p": te.position, "moved": false, "ui": ui_hit(te.position)}
			if touches.size() >= 2:
				_pinch_reset()
		else:
			var was_tap := false
			if tstart.has(te.index):
				var ts: Dictionary = tstart[te.index]
				was_tap = (not bool(ts["moved"])) and touches.size() == 1
			touches.erase(te.index)
			tstart.erase(te.index)
			_pinch_reset()
			get_viewport().set_input_as_handled()
			if was_tap:
				_tap(te.position)
			return
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		var de := e as InputEventScreenDrag
		get_viewport().set_input_as_handled()
		if not touches.has(de.index):
			return
		var prev: Vector2 = touches[de.index]
		touches[de.index] = de.position
		var ts2: Dictionary = tstart.get(de.index, {})
		if not ts2.is_empty():
			var p0: Vector2 = ts2["p"]
			if de.position.distance_to(p0) > TAP_SLOP:
				ts2["moved"] = true
		if touches.size() >= 2:
			_pinch_update()
		elif not bool(ts2.get("ui", false)):
			view_c -= (de.position - prev) / zoom
			clamp_view()


func _pinch_pair() -> Array:
	var keys: Array = touches.keys()
	keys.sort()
	return [touches[keys[0]], touches[keys[1]]]


func _pinch_reset() -> void:
	if touches.size() >= 2:
		var pr := _pinch_pair()
		var a: Vector2 = pr[0]
		var b: Vector2 = pr[1]
		pinch_d = maxf(a.distance_to(b), 1.0)
		pinch_mid = (a + b) * 0.5
	else:
		pinch_d = 0.0


func _pinch_update() -> void:
	var pr := _pinch_pair()
	var a: Vector2 = pr[0]
	var b: Vector2 = pr[1]
	var d := maxf(a.distance_to(b), 1.0)
	var mid := (a + b) * 0.5
	if pinch_d > 0.0:
		view_c -= (mid - pinch_mid) / zoom
		zoom_at(mid, zoom * d / pinch_d)
	pinch_d = d
	pinch_mid = mid


func _tap(p: Vector2) -> void:
	for id in BTN_IDS:
		if p.distance_to(btn_center(id)) <= BTN_R + 8.0:
			_press(id)
			return
	var items := legend_items()
	for row in items.size():
		if row_rect(row).has_point(p):
			select_place(int(items[row]), true)
			return
	if chip_rect().has_point(p) or legend_rect().has_point(p):
		return
	# метка на карте: берём ближайшую к пальцу (кружок или остриё)
	var best := -1
	var best_d := 36.0
	for i in PLACES.size():
		var pl: Dictionary = PLACES[i]
		var tip := w2s(pl["pos"])
		var c := tip + Vector2(0.0, -(PIN_R + 8.0))
		var d := minf(p.distance_to(c), p.distance_to(tip))
		if d < best_d:
			best_d = d
			best = i
	sel = best


func _press(id: String) -> void:
	match id:
		"close":
			_close()
		"zin":
			zoom_at(size * 0.5, zoom * 1.35)
		"zout":
			zoom_at(size * 0.5, zoom / 1.35)
		"me":
			focus_world(_me(), maxf(zoom, 1.0))


# ---------------------------------------------------------------- отрисовка

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.075, 0.095, 0.13))
	if tex != null:
		var tl := m2s(Vector2.ZERO)
		var ts := tex_size * zoom
		draw_texture_rect(tex, Rect2(tl, ts), false)
		draw_rect(Rect2(tl, ts), Color(1, 1, 1, 0.22), false, 2.0)
	else:
		txt_c(size * 0.5, "Нет файла карты: " + MAP_PATH, 24, Color(1.0, 0.6, 0.5))
	_draw_route()
	_draw_pins()
	_draw_vehicles()
	_draw_ui()


func _draw_route() -> void:
	if sel < 0:
		return
	var pl: Dictionary = PLACES[sel]
	if pl.has("far"):
		return
	var a := w2s(_me())
	var p: Vector2 = pl["pos"]
	draw_dashed_line(a, w2s(p), Color(1.0, 0.84, 0.3, 0.95), 3.0, 10.0)


func _draw_pins() -> void:
	var order: Array = []
	for i in PLACES.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var pa: Dictionary = PLACES[a]
		var pb: Dictionary = PLACES[b]
		var va: Vector2 = pa["pos"]
		var vb: Vector2 = pb["pos"]
		return va.y < vb.y)
	var t := Time.get_ticks_msec() * 0.001
	for oi in order:
		var i := int(oi)
		if i == sel:
			continue
		_draw_one_pin(i, false, t)
	if sel >= 0:
		_draw_one_pin(sel, true, t)


func _draw_one_pin(i: int, selected: bool, t: float) -> void:
	var pl: Dictionary = PLACES[i]
	var kind: String = pl["kind"]
	var wp: Vector2 = pl["pos"]
	var tip := w2s(wp)
	if tip.x < -60.0 or tip.y < -60.0 or tip.x > size.x + 60.0 or tip.y > size.y + 60.0:
		return
	var k := (1.3 if selected else 1.0) * lerpf(0.72, 1.0, smoothstep(0.4, 0.9, zoom))   # при отдалении значки мельче
	if selected:
		var ph := fmod(t, 1.4) / 1.4
		draw_arc(tip, 8.0 + 22.0 * ph, 0.0, TAU, 32, Color(1.0, 0.85, 0.3, 0.85 * (1.0 - ph)), 3.0, true)
	var col: Color = KIND_COL.get(kind, Color.WHITE)
	var r := PIN_R * k
	var c := tip + Vector2(0.0, -(r + 8.0 * k))
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0.0, 2.0), c + Vector2(-r * 0.74, r * 0.4), c + Vector2(r * 0.74, r * 0.4)]), Color.WHITE)
	draw_circle(c, r + 2.5, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([tip, c + Vector2(-r * 0.64, r * 0.36), c + Vector2(r * 0.64, r * 0.36)]), col)
	draw_circle(c, r, col)
	draw_glyph(kind, c, r * 0.58, Color.WHITE)
	if selected or zoom >= 0.6:
		var nm: String = pl["name"]
		txt_l(c + Vector2(r + 7.0, 7.0), nm, 20 if selected else 17, Color(1, 1, 1) if selected else Color(0.95, 0.96, 1.0))


func _draw_vehicles() -> void:
	var cars: Array = st.get("cars", [])
	for cv in cars:
		var cd: Dictionary = cv
		if bool(cd.get("me", false)):
			continue
		var p: Vector2 = cd["pos"]
		var d: Vector2 = cd.get("dir", Vector2.UP)
		var col: Color = cd.get("col", Color(0.8, 0.8, 0.85))
		var s := w2s(p)
		var dn := d.normalized() if d.length() > 0.01 else Vector2.UP
		var n := Vector2(-dn.y, dn.x)
		var body := PackedVector2Array([s + dn * 13.0 + n * 7.0, s + dn * 13.0 - n * 7.0, s - dn * 13.0 - n * 7.0, s - dn * 13.0 + n * 7.0])
		var rim := PackedVector2Array([s + dn * 16.0 + n * 10.0, s + dn * 16.0 - n * 10.0, s - dn * 16.0 - n * 10.0, s - dn * 16.0 + n * 10.0])
		draw_colored_polygon(rim, Color(0.05, 0.07, 0.1, 0.9))
		draw_colored_polygon(body, col)
		draw_line(s + dn * 5.0 + n * 5.0, s + dn * 5.0 - n * 5.0, Color(0.1, 0.13, 0.18, 0.9), 3.0)
		txt_c(s + Vector2(0.0, 32.0), String(cd.get("name", "")), 16, Color(0.95, 0.96, 1.0))
	# игрок: пешком — стрелка, в машине — стрелка на месте машины
	var me := w2s(_me())
	var dir: Vector2 = st.get("dir", Vector2.UP)
	var ph := fmod(Time.get_ticks_msec() * 0.001, 1.5) / 1.5
	draw_circle(me, 16.0 + 30.0 * ph, Color(0.30, 0.64, 1.0, 0.38 * (1.0 - ph)))
	var d2 := dir.normalized() if dir.length() > 0.01 else Vector2.UP
	var n2 := Vector2(-d2.y, d2.x)
	var arrow := PackedVector2Array([me + d2 * 24.0, me - d2 * 14.0 + n2 * 15.0, me - d2 * 5.0, me - d2 * 14.0 - n2 * 15.0])
	var arrow_line := PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]])
	draw_colored_polygon(arrow, Color(0.22, 0.52, 0.98))
	draw_polyline(arrow_line, Color.WHITE, 3.0, true)
	txt_c(me + Vector2(0.0, -30.0), "Вы", 18, Color(1, 1, 1))


func _draw_ui() -> void:
	# заголовок
	rr(Rect2(20.0, 16.0, LEG_W, 48.0), Color(0.06, 0.08, 0.11, 0.86), 16.0)
	txt_l(Vector2(36.0, 49.0), "Карта · Дмитровка", 26, Color(1.0, 0.86, 0.4), true)
	# список мест
	var lr := legend_rect()
	rr(lr, Color(0.06, 0.08, 0.11, 0.80), 18.0)
	var items := legend_items()
	var me := _me()
	for row in items.size():
		var i := int(items[row])
		var pl: Dictionary = PLACES[i]
		var rc := row_rect(row)
		if i == sel:
			rr(rc, Color(0.55, 0.40, 0.08, 0.55), 12.0)
		var kind: String = pl["kind"]
		var col: Color = KIND_COL.get(kind, Color.WHITE)
		var c := Vector2(rc.position.x + 24.0, rc.position.y + rc.size.y * 0.5)
		draw_circle(c, 16.0, col)
		draw_glyph(kind, c, 9.5, Color.WHITE)
		var nm: String = pl["name"]
		txt_l(Vector2(rc.position.x + 50.0, c.y + 7.0), nm, 20, Color(0.96, 0.97, 1.0), true)
		draw_string(f_reg, Vector2(rc.position.x, c.y + 6.0), place_dist(pl, me), HORIZONTAL_ALIGNMENT_RIGHT, rc.size.x - 10.0, 17, Color(0.72, 0.78, 0.86))
	# кнопки справа
	for id in BTN_IDS:
		draw_btn(id)
	# компас: север всегда сверху
	var cc := Vector2(size.x - 140.0, 56.0)
	draw_circle(cc, 26.0, Color(0.06, 0.08, 0.11, 0.8))
	draw_arc(cc, 25.0, 0.0, TAU, 36, Color(1, 1, 1, 0.3), 2.0, true)
	draw_colored_polygon(PackedVector2Array([cc + Vector2(0.0, -19.0), cc + Vector2(-8.0, 7.0), cc + Vector2(0.0, 2.0), cc + Vector2(8.0, 7.0)]), Color(0.95, 0.4, 0.35))
	txt_c(cc + Vector2(0.0, 22.0), "С", 16, Color(0.95, 0.4, 0.35))
	draw_scale()
	# нижняя строка: выбранное место или подсказка
	var ch := chip_rect()
	rr(ch, Color(0.06, 0.08, 0.11, 0.84), 16.0)
	if sel >= 0:
		var ps: Dictionary = PLACES[sel]
		var nm2: String = ps["name"]
		txt_c(Vector2(ch.position.x + ch.size.x * 0.5, ch.position.y + 32.0), nm2 + " — " + place_dist(ps, me) + place_dir(ps, me), 24, Color(1.0, 0.9, 0.5), true)
	else:
		txt_c(Vector2(ch.position.x + ch.size.x * 0.5, ch.position.y + 31.0), "Тяните — двигать · щипок — масштаб · тап по метке — расстояние", 18, Color(0.78, 0.84, 0.92))


func draw_scale() -> void:
	var mpp := 1.0 / (PX_PER_M * zoom)         # метров в одном экранном пикселе
	var nice := 10.0
	for cand: float in [10.0, 20.0, 50.0, 100.0, 200.0, 500.0]:
		if cand / mpp <= 170.0:
			nice = cand
	var bar := nice / mpp
	var x0 := LEG_X + 4.0
	var y0 := size.y - 30.0
	var dark := Color(0.04, 0.06, 0.09, 0.85)
	draw_line(Vector2(x0, y0), Vector2(x0 + bar, y0), dark, 7.0)
	draw_line(Vector2(x0, y0 - 8.0), Vector2(x0, y0 + 8.0), dark, 7.0)
	draw_line(Vector2(x0 + bar, y0 - 8.0), Vector2(x0 + bar, y0 + 8.0), dark, 7.0)
	var wh := Color(1, 1, 1, 0.95)
	draw_line(Vector2(x0, y0), Vector2(x0 + bar, y0), wh, 3.0)
	draw_line(Vector2(x0, y0 - 7.0), Vector2(x0, y0 + 7.0), wh, 3.0)
	draw_line(Vector2(x0 + bar, y0 - 7.0), Vector2(x0 + bar, y0 + 7.0), wh, 3.0)
	txt_l(Vector2(x0 + bar + 12.0, y0 + 6.0), "%d м" % int(nice), 17, wh)


func draw_btn(id: String) -> void:
	var c := btn_center(id)
	draw_circle(c, BTN_R, Color(0.06, 0.08, 0.11, 0.88))
	draw_arc(c, BTN_R - 1.0, 0.0, TAU, 40, Color(1, 1, 1, 0.38), 2.0, true)
	var u := 11.0
	var col := Color(0.96, 0.96, 0.98)
	match id:
		"close":
			draw_line(c + Vector2(-u, -u), c + Vector2(u, u), col, 4.0, true)
			draw_line(c + Vector2(-u, u), c + Vector2(u, -u), col, 4.0, true)
		"zin":
			draw_line(c + Vector2(-u, 0.0), c + Vector2(u, 0.0), col, 4.0, true)
			draw_line(c + Vector2(0.0, -u), c + Vector2(0.0, u), col, 4.0, true)
		"zout":
			draw_line(c + Vector2(-u, 0.0), c + Vector2(u, 0.0), col, 4.0, true)
		"me":
			draw_arc(c, u * 0.7, 0.0, TAU, 20, col, 3.0, true)
			draw_circle(c, 3.5, col)
			for k in 4:
				var a := Vector2.RIGHT.rotated(TAU * float(k) / 4.0)
				draw_line(c + a * u * 0.95, c + a * u * 1.4, col, 3.0, true)


# ---------------------------------------------------------------- значки меток

func pt(c: Vector2, u: float, x: float, y: float) -> Vector2:
	return c + Vector2(x, y) * u


func poly(c: Vector2, u: float, a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, a.size(), 2):
		out.append(pt(c, u, float(a[i]), float(a[i + 1])))
	return out


func draw_glyph(kind: String, c: Vector2, u: float, col: Color) -> void:
	var w := maxf(2.0, u * 0.2)
	var kc: Color = KIND_COL.get(kind, Color.WHITE)
	match kind:
		"home":
			draw_colored_polygon(poly(c, u, [-1.05, -0.02, 0.0, -0.95, 1.05, -0.02]), col)
			draw_rect(Rect2(pt(c, u, -0.7, -0.05), Vector2(1.4, 0.95) * u), col)
			draw_rect(Rect2(pt(c, u, -0.2, 0.3), Vector2(0.4, 0.6) * u), kc)
		"shop":
			draw_rect(Rect2(pt(c, u, -0.78, -0.22), Vector2(1.56, 1.15) * u), col)
			draw_arc(pt(c, u, 0.0, -0.22), u * 0.46, PI, TAU, 14, col, w, true)
		"club":
			draw_circle(pt(c, u, -0.38, 0.55), u * 0.4, col)
			draw_line(pt(c, u, 0.0, 0.5), pt(c, u, 0.0, -0.9), col, w)
			draw_line(pt(c, u, 0.0, -0.9), pt(c, u, 0.72, -0.3), col, w)
		"school":
			draw_colored_polygon(poly(c, u, [-1.0, -0.2, 0.0, -0.75, 1.0, -0.2, 0.0, 0.35]), col)
			draw_colored_polygon(poly(c, u, [-0.55, 0.08, 0.0, 0.34, 0.55, 0.08, 0.55, 0.62, 0.0, 0.88, -0.55, 0.62]), col)
		"clinic":
			draw_rect(Rect2(pt(c, u, -0.3, -0.9), Vector2(0.6, 1.8) * u), col)
			draw_rect(Rect2(pt(c, u, -0.9, -0.3), Vector2(1.8, 0.6) * u), col)
		"post":
			draw_rect(Rect2(pt(c, u, -0.92, -0.6), Vector2(1.84, 1.2) * u), col, false, w)
			draw_polyline(poly(c, u, [-0.92, -0.6, 0.0, 0.12, 0.92, -0.6]), col, w, true)
		"bus":
			draw_rect(Rect2(pt(c, u, -0.85, -0.75), Vector2(1.7, 1.25) * u), col)
			draw_rect(Rect2(pt(c, u, -0.62, -0.55), Vector2(1.24, 0.5) * u), kc)
			draw_circle(pt(c, u, -0.45, 0.66), u * 0.22, col)
			draw_circle(pt(c, u, 0.45, 0.66), u * 0.22, col)
		"pond":
			for yy: float in [-0.35, 0.35]:
				var pts := PackedVector2Array()
				for s in 9:
					var x := -0.95 + 1.9 * float(s) / 8.0
					pts.append(pt(c, u, x, yy + sin(float(s) * 1.6) * 0.17))
				draw_polyline(pts, col, w, true)
		"road":
			draw_colored_polygon(poly(c, u, [0.0, -0.95, 0.85, 0.0, 0.3, 0.0, 0.3, 0.9, -0.3, 0.9, -0.3, 0.0, -0.85, 0.0]), col)


# ---------------------------------------------------------------- вспомогательное

func rr(rect: Rect2, col: Color, rad: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.set_border_width_all(1)
	draw_style_box(sb, rect)


func txt_l(pos: Vector2, s: String, fs: int, col: Color, bold := false) -> void:
	var f := f_bold if bold or fs >= 19 else f_reg
	draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 5, Color(0.03, 0.05, 0.08, 0.9))
	draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)


func txt_c(pos: Vector2, s: String, fs: int, col: Color, bold := false) -> void:
	var f := f_bold if bold or fs >= 19 else f_reg
	var p := Vector2(pos.x - 400.0, pos.y)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_CENTER, 800.0, fs, 5, Color(0.03, 0.05, 0.08, 0.9))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_CENTER, 800.0, fs, col)


func dist_str(m: float) -> String:
	if m >= 1000.0:
		return "%.1f км" % (m / 1000.0)
	return "%d м" % (int(roundf(m / 10.0)) * 10)


func place_dist(pl: Dictionary, me: Vector2) -> String:
	if pl.has("far"):
		return String(pl["far"])
	var p: Vector2 = pl["pos"]
	return dist_str(me.distance_to(p))


# направление от игрока к месту словами (север сверху, мир: x — восток, z — юг)
func place_dir(pl: Dictionary, me: Vector2) -> String:
	if pl.has("far"):
		return " · по трассе на север"
	var p: Vector2 = pl["pos"]
	var v := p - me
	if v.length() < 15.0:
		return " · рядом"
	var ang := rad_to_deg(atan2(v.x, -v.y))
	var names := ["на север", "на северо-восток", "на восток", "на юго-восток", "на юг", "на юго-запад", "на запад", "на северо-запад"]
	var idx := int(roundf(fposmod(ang, 360.0) / 45.0)) % 8
	return " · " + String(names[idx])
