extends RefCounted
# Курение от первого лица: рука берёт сигарету, подносит ко рту, затяжка (кончик разгорается),
# потом выдох дыма, а следом лёгкий «штырь» — картинку немного ведёт и покачивает.
# Всё рисуется кодом, ничего не импортируется. Рука — потомок камеры игрока.

const LOCAL_PT := Vector3(-0.022, 0.023, -0.118)    # где в системе кисти лежит фильтр (между указательным и средним)
const LOCAL_DIR := Vector3(-0.72, 0.12, -0.68)      # куда в системе кисти смотрит сигарета (от фильтра к кончику)
const MOUTH := Vector3(0.0, -0.115, -0.13)          # рот в системе камеры: оттуда идёт дым
const HAND_SCALE := 1.5                             # рука крупнее настоящей: так виднее от первого лица
const PUFF_T := 3.3                                 # когда начинается выдох
const PUFF_END := 4.9                               # когда дым перестаёт идти
const END_T := 6.0                                  # конец всей анимации

# ключевые позы: [время, фильтр (в системе камеры), направление сигареты, поворот вокруг неё]
const KEYS := [
	[0.00, Vector3(0.36, -0.62, -0.28), Vector3(-0.30, 0.55, -0.78), 0.0],      # за кадром снизу справа
	[0.65, Vector3(0.10, -0.13, -0.28), Vector3(-0.25, 0.50, -0.83), 0.2],      # взял, держит перед собой
	[1.00, Vector3(0.10, -0.13, -0.28), Vector3(-0.25, 0.50, -0.83), 0.2],
	[1.65, Vector3(0.03, -0.085, -0.19), Vector3(-0.62, 0.22, -0.75), 0.0],     # поднёс ко рту
	[2.50, Vector3(0.025, -0.08, -0.17), Vector3(-0.62, 0.24, -0.75), 0.0],     # затяжка: чуть ближе
	[3.25, Vector3(0.03, -0.085, -0.19), Vector3(-0.62, 0.22, -0.75), 0.0],
	[3.95, Vector3(0.14, -0.17, -0.30), Vector3(-0.30, 0.50, -0.81), 0.25],     # опустил руку, выдох
	[5.35, Vector3(0.14, -0.17, -0.30), Vector3(-0.30, 0.50, -0.81), 0.25],
	[6.00, Vector3(0.36, -0.62, -0.28), Vector3(-0.30, 0.55, -0.78), 0.0],      # убрал руку
]

var cam: Camera3D
var hand: Node3D
var cig: Node3D
var ember_mat: StandardMaterial3D
var ember_light: OmniLight3D
var smoke: CPUParticles3D
var wisp: CPUParticles3D
var smoke_mat: StandardMaterial3D
var wisp_mat: StandardMaterial3D

var active := false
var t := 0.0
var puffed := false

# «штырь» после затяжки
var buzz := 0.0          # текущая сила 0..1.3
var buzz_goal := 0.0
var buzz_hold := 0.0
var buzz_t := 0.0

# опьянение от пива: одна бутылка ≈ сигарета, но чуть сильнее; каждая следующая добавляет столько же
const BEER_STEP := 1.0        # одна сигарета даёт 0.7
const DRUNK_MAX := 5.0        # потолок: пять бутылок подряд
const DRUNK_HOLD := 20.0      # сколько секунд держится на пике
const DRUNK_FADE := 0.04      # потом отпускает (в секунду)
const DRINK_END := 5.9        # конец анимации «пьёт из бутылки»
const DRINK_HIT := 3.0        # на каком глотке «вставляет»
const BOTTLE_GRIP := 0.075    # от горлышка до места хвата, в системе кисти

# ключевые позы бутылки: [время, место хвата (в системе камеры), направление от горлышка к донышку, поворот]
const D_UP := Vector3(0.12, -0.95, -0.28)         # горлышком вверх
const DRINK_KEYS := [
	[0.00, Vector3(0.36, -0.62, -0.28), Vector3(0.2, -0.9, -0.4), 0.0],        # за кадром снизу справа
	[0.70, Vector3(0.11, -0.02, -0.32), D_UP, 0.0],                            # взял, держит перед собой
	[1.10, Vector3(0.11, -0.02, -0.32), D_UP, 0.0],
	[2.00, Vector3(0.0315, -0.068, -0.218), Vector3(0.30, 0.45, -0.84), 0.0],  # поднёс горлышко ко рту
	[2.50, Vector3(0.0294, -0.0394, -0.196), Vector3(0.28, 0.72, -0.63), 0.0], # запрокидывает
	[4.00, Vector3(0.0231, -0.0226, -0.174), Vector3(0.22, 0.88, -0.42), 0.0], # пьёт
	[4.40, Vector3(0.0315, -0.068, -0.218), Vector3(0.30, 0.45, -0.84), 0.0],
	[5.10, Vector3(0.11, -0.02, -0.32), D_UP, 0.0],                            # опустил
	[5.90, Vector3(0.36, -0.62, -0.28), Vector3(0.2, -0.9, -0.4), 0.0],        # убрал руку
]

var mode := 0                 # 0 — курит, 1 — пьёт пиво
var bottle: Node3D
var beer_liq: MeshInstance3D
var drunk := 0.0              # плавный уровень (1 бутылка ≈ 1.0)
var drunk_goal := 0.0
var drunk_hold := 0.0

static func ease_k(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))


# Поза руки в момент t: положение фильтра, направление сигареты, поворот и яркость уголька 0..1
static func pose(tt: float, keys: Array = KEYS) -> Dictionary:
	var a: Array = keys[0]
	var b: Array = keys[keys.size() - 1]
	for i in range(keys.size() - 1):
		var ka: Array = keys[i]
		var kb: Array = keys[i + 1]
		if tt <= float(kb[0]):
			a = ka
			b = kb
			break
	var span := maxf(0.0001, float(b[0]) - float(a[0]))
	var k := ease_k((tt - float(a[0])) / span)
	var d0: Vector3 = (a[2] as Vector3).normalized()
	var d1: Vector3 = (b[2] as Vector3).normalized()
	var e := 0.25 + 0.75 * smoothstep(1.7, 2.6, tt) * (1.0 - smoothstep(3.2, 3.9, tt))
	if keys == DRINK_KEYS:
		e = 0.0
	return {
		"pt": (a[1] as Vector3).lerp(b[1] as Vector3, k),
		"dir": d0.lerp(d1, k).normalized(),
		"roll": lerpf(float(a[3]), float(b[3]), k),
		"ember": e,
	}


# ---------------------------------------------------------------- построение

func _mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(parent, b, pos, rot, mat)


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 1
	return _mesh(parent, c, pos, rot, mat)


func setup(camera: Camera3D) -> void:
	cam = camera
	hand = Node3D.new()
	hand.name = "SmokeHand"
	hand.visible = false
	cam.add_child(hand)
	build_hand()
	build_smoke()


# Правая рука «в рукопожатии»: ладонь смотрит влево, большой палец вверх, пальцы вперёд (-Z), запястье в нуле.
func build_hand() -> void:
	var skin := _mat(Color(0.87, 0.67, 0.56), 0.8)
	var skin2 := _mat(Color(0.8, 0.6, 0.5), 0.8)
	var sleeve := _mat(Color(0.13, 0.17, 0.26), 0.95)
	var cuff := _mat(Color(0.2, 0.24, 0.34), 0.95)
	var rx := Vector3(PI * 0.5, 0.0, 0.0)
	# предплечье и рукав куртки
	_cyl(hand, 0.028, 0.07, Vector3(0, 0, 0.035), rx, skin)
	_cyl(hand, 0.05, 0.32, Vector3(0, 0, 0.23), rx, sleeve)
	_cyl(hand, 0.054, 0.03, Vector3(0, 0, 0.075), rx, cuff)
	# ладонь
	_box(hand, Vector3(0.034, 0.09, 0.09), Vector3(0, 0, -0.045), Vector3.ZERO, skin)
	# указательный и средний: держат сигарету
	_box(hand, Vector3(0.021, 0.021, 0.045), Vector3(-0.004, 0.034, -0.1125), Vector3.ZERO, skin)
	_box(hand, Vector3(0.019, 0.019, 0.04), Vector3(-0.014, 0.034, -0.153), Vector3(0, deg_to_rad(25.0), 0), skin2)
	_box(hand, Vector3(0.021, 0.021, 0.048), Vector3(-0.004, 0.012, -0.114), Vector3.ZERO, skin)
	_box(hand, Vector3(0.019, 0.019, 0.043), Vector3(-0.015, 0.012, -0.157), Vector3(0, deg_to_rad(25.0), 0), skin2)
	# безымянный и мизинец подогнуты
	_box(hand, Vector3(0.021, 0.021, 0.044), Vector3(-0.004, -0.010, -0.112), Vector3.ZERO, skin)
	_box(hand, Vector3(0.019, 0.019, 0.032), Vector3(-0.022, -0.010, -0.14), Vector3(0, deg_to_rad(70.0), 0), skin2)
	_box(hand, Vector3(0.019, 0.019, 0.038), Vector3(-0.004, -0.031, -0.109), Vector3.ZERO, skin)
	_box(hand, Vector3(0.017, 0.017, 0.028), Vector3(-0.02, -0.031, -0.134), Vector3(0, deg_to_rad(70.0), 0), skin2)
	# большой палец сверху
	_box(hand, Vector3(0.022, 0.022, 0.05), Vector3(-0.012, 0.055, -0.05), Vector3(0, deg_to_rad(15.0), 0), skin)
	_box(hand, Vector3(0.02, 0.02, 0.03), Vector3(-0.02, 0.058, -0.092), Vector3(0, deg_to_rad(30.0), 0), skin2)
	# сигарета: ось вдоль +Y от фильтра к кончику
	cig = Node3D.new()
	cig.position = LOCAL_PT
	cig.transform = Transform3D(Basis(Quaternion(Vector3.UP, LOCAL_DIR.normalized())), LOCAL_PT)
	hand.add_child(cig)
	_cyl(cig, 0.0042, 0.026, Vector3(0, 0.013, 0), Vector3.ZERO, _mat(Color(0.86, 0.6, 0.28), 0.9))
	_cyl(cig, 0.0044, 0.002, Vector3(0, 0.027, 0), Vector3.ZERO, _mat(Color(0.9, 0.8, 0.5), 0.5))
	_cyl(cig, 0.004, 0.058, Vector3(0, 0.056, 0), Vector3.ZERO, _mat(Color(0.96, 0.96, 0.94), 0.95))
	ember_mat = _mat(Color(0.3, 0.06, 0.02), 0.9)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.32, 0.05)
	ember_mat.emission_energy_multiplier = 1.0
	_cyl(cig, 0.0038, 0.005, Vector3(0, 0.0865, 0), Vector3.ZERO, ember_mat)
	ember_light = OmniLight3D.new()
	ember_light.position = Vector3(0, 0.09, 0)
	ember_light.light_color = Color(1.0, 0.5, 0.2)
	ember_light.omni_range = 0.5
	ember_light.light_energy = 0.03
	ember_light.shadow_enabled = false
	cig.add_child(ember_light)
	# тонкая струйка дыма от кончика, пока сигарета тлеет
	wisp_mat = _puff_mat()
	wisp = _make_puffs(wisp_mat, 12, 1.8, 0.07)
	wisp.position = Vector3(0, 0.09, 0)
	wisp.direction = Vector3(0, 1, 0)
	wisp.spread = 25.0
	wisp.initial_velocity_min = 0.01
	wisp.initial_velocity_max = 0.04
	wisp.gravity = Vector3(0, 0.1, 0)
	wisp.scale_amount_min = 0.5
	wisp.scale_amount_max = 0.9
	wisp.emitting = false
	cig.add_child(wisp)
	build_bottle()


# Бутылка светлого пива: ось +Y идёт от горлышка к донышку, хват за горлышко
func build_bottle() -> void:
	bottle = Node3D.new()
	var ax := LOCAL_DIR.normalized()
	bottle.transform = Transform3D(Basis(Quaternion(Vector3.UP, ax)), LOCAL_PT - ax * BOTTLE_GRIP)
	bottle.visible = false
	hand.add_child(bottle)
	var glass := _mat(Color(0.13, 0.40, 0.17, 0.62), 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var paper := _mat(Color(0.93, 0.9, 0.8), 0.8)
	var red := _mat(Color(0.75, 0.1, 0.08), 0.8)
	var liq := _mat(Color(0.88, 0.6, 0.12), 0.3)
	liq.emission_enabled = true
	liq.emission = Color(0.85, 0.48, 0.06)
	liq.emission_energy_multiplier = 0.3
	# жидкость: единичная высота, длина и положение задаются в apply()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.0146
	lm.bottom_radius = 0.0146
	lm.height = 1.0
	lm.radial_segments = 10
	lm.rings = 1
	beer_liq = _mesh(bottle, lm, Vector3(0, 0.15, 0), Vector3.ZERO, liq)
	# стекло: ободок, горлышко, плечо, корпус
	_cyl(bottle, 0.0108, 0.005, Vector3(0, 0.0025, 0), Vector3.ZERO, glass)
	_cyl(bottle, 0.0095, 0.07, Vector3(0, 0.04, 0), Vector3.ZERO, glass)
	var sh := CylinderMesh.new()
	sh.top_radius = 0.0165
	sh.bottom_radius = 0.0095
	sh.height = 0.03
	sh.radial_segments = 10
	sh.rings = 1
	_mesh(bottle, sh, Vector3(0, 0.09, 0), Vector3.ZERO, glass)
	_cyl(bottle, 0.0165, 0.125, Vector3(0, 0.1675, 0), Vector3.ZERO, glass)
	# этикетка: бумага с красной полосой
	_cyl(bottle, 0.0169, 0.05, Vector3(0, 0.17, 0), Vector3.ZERO, paper)
	_cyl(bottle, 0.017, 0.012, Vector3(0, 0.17, 0), Vector3.ZERO, red)


func _puff_mat() -> StandardMaterial3D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.albedo_color = Color(0.8, 0.8, 0.83)
	return m


func _make_puffs(mat: Material, amount: int, life: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.randomness = 0.5
	p.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	p.mesh = q
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	p.color_ramp = ramp
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.25))
	curve.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = curve
	return p


# Выдыхаемое облако: идёт изо рта вперёд и немного вверх, расползается и тает
func build_smoke() -> void:
	smoke_mat = _puff_mat()
	smoke = _make_puffs(smoke_mat, 42, 3.2, 0.6)
	smoke.position = MOUTH
	smoke.direction = Vector3(0, 0.18, -1)
	smoke.spread = 16.0
	smoke.initial_velocity_min = 0.35
	smoke.initial_velocity_max = 0.8
	smoke.damping_min = 0.25
	smoke.damping_max = 0.5
	smoke.gravity = Vector3(0, 0.1, 0)
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.0
	smoke.emitting = false
	cam.add_child(smoke)


# ---------------------------------------------------------------- работа

func start_drink(night: bool) -> void:
	mode = 1
	active = true
	t = 0.0
	puffed = false
	hand.visible = true
	cig.visible = false
	bottle.visible = true
	wisp.emitting = false
	smoke.emitting = false
	apply(0.0)


func start(night: bool) -> void:
	mode = 0
	cig.visible = true
	bottle.visible = false
	active = true
	t = 0.0
	puffed = false
	hand.visible = true
	var tint := Color(0.36, 0.37, 0.42) if night else Color(0.82, 0.82, 0.85)
	smoke_mat.albedo_color = tint
	wisp_mat.albedo_color = tint
	wisp.emitting = true
	apply(0.0)


func stop() -> void:
	active = false
	if hand != null:
		hand.visible = false
	if smoke != null:
		smoke.emitting = false
	if wisp != null:
		wisp.emitting = false


func apply(tt: float) -> void:
	var p := pose(tt, KEYS if mode == 0 else DRINK_KEYS)
	var dir: Vector3 = p["dir"]
	var b := Basis(Quaternion(LOCAL_DIR.normalized(), dir))
	b = (Basis(dir, float(p["roll"])) * b).scaled(Vector3.ONE * HAND_SCALE)
	hand.transform = Transform3D(b, (p["pt"] as Vector3) - b * LOCAL_PT)
	var e: float = p["ember"]
	ember_mat.emission_energy_multiplier = 0.6 + 3.4 * e
	ember_light.light_energy = 0.02 + 0.2 * e
	if mode == 1:
		# пива в бутылке становится меньше и оно переливается: у горлышка, когда донышко вверху
		var fill := lerpf(0.8, 0.35, smoothstep(2.2, 4.2, tt))
		var ll := 0.155 * fill
		var w := smoothstep(-0.3, 0.3, dir.y)
		var y0 := lerpf(0.23 - ll, 0.075, w)
		beer_liq.scale = Vector3(1.0, ll, 1.0)
		beer_liq.position = Vector3(0, y0 + ll * 0.5, 0)


# Глоток «вставил»: цель растёт на шаг, на пике держится, потом отпускает
func drink() -> void:
	drunk_goal = minf(DRUNK_MAX, drunk_goal + BEER_STEP)
	drunk_hold = DRUNK_HOLD


func update(delta: float, on_foot: bool) -> void:
	# хмель: так же, как «штырь» от сигареты, только цель выше и копится от бутылки к бутылке
	if drunk_hold > 0.0:
		drunk_hold -= delta
		drunk = move_toward(drunk, drunk_goal, 0.6 * delta)
	else:
		drunk_goal = move_toward(drunk_goal, 0.0, DRUNK_FADE * delta)
		drunk = move_toward(drunk, drunk_goal, 0.4 * delta)
	# «штырь»: быстро нарастает, держится, потом медленно отпускает
	buzz_t += delta
	if buzz_hold > 0.0:
		buzz_hold -= delta
		buzz = move_toward(buzz, buzz_goal, 0.6 * delta)
	else:
		buzz_goal = move_toward(buzz_goal, 0.0, 0.05 * delta)
		buzz = move_toward(buzz, buzz_goal, 0.4 * delta)
	if not active:
		return
	if not on_foot:
		stop()
		return
	t += delta
	if t >= (END_T if mode == 0 else DRINK_END):
		stop()
		return
	apply(t)
	if mode == 1:
		if t >= DRINK_HIT and not puffed:
			puffed = true
			drink()
		return
	smoke.emitting = t >= PUFF_T and t < PUFF_END
	wisp.emitting = t < PUFF_END
	if t >= PUFF_T and not puffed:
		puffed = true
		buzz_goal = minf(1.3, buzz_goal + 0.7)
		buzz_hold = 10.0


# Покачивание камеры: (наклон вверх-вниз, поворот влево-вправо, крен) в радианах.
# Сначала то же покачивание, что от сигареты, только по суммарной силе (сигарета + пиво);
# после двух бутылок добавляется тяжёлое «вертолётное».
func sway() -> Vector3:
	var p := buzz + drunk
	if p <= 0.001:
		return Vector3.ZERO
	var roll := (sin(buzz_t * 0.85) * 0.022 + sin(buzz_t * 0.31 + 1.3) * 0.013) * p
	var pitch := (sin(buzz_t * 0.62 + 0.7) * 0.017 + sin(buzz_t * 1.37) * 0.004) * p
	var yaw := (sin(buzz_t * 0.47 + 2.0) * 0.02 + sin(buzz_t * 1.1) * 0.004) * p
	var h := maxf(drunk - 1.5, 0.0)
	roll += (sin(buzz_t * 0.9) * 0.05 + sin(buzz_t * 0.37 + 0.6) * 0.03) * h
	pitch += (sin(buzz_t * 0.7 + 1.1) * 0.035 + sin(buzz_t * 1.6) * 0.01) * h
	yaw += (sin(buzz_t * 0.52 + 2.4) * 0.045 + sin(buzz_t * 1.25) * 0.012) * h
	return Vector3(pitch, yaw, roll)


func fov_wobble() -> float:
	var h := maxf(drunk - 1.5, 0.0)
	return sin(buzz_t * 0.73) * 2.2 * (buzz + drunk) + sin(buzz_t * 0.9) * 4.0 * h


# Шатание при ходьбе: начинается примерно со второй бутылки
func stagger() -> float:
	var d := maxf(drunk - 1.5, 0.0)
	if d <= 0.02:
		return 0.0
	return (sin(buzz_t * 0.8) * 0.55 + sin(buzz_t * 1.9 + 0.5) * 0.3 + sin(buzz_t * 0.23) * 0.4) * minf(d, 2.5)


# Сила экранного эффекта (волны, двоение, расфокус): от одной бутылки его нет, как и от сигареты
func screen_amount() -> float:
	return clampf((drunk - 1.0) * 0.4, 0.0, 1.6)
