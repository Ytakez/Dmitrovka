extends Node3D
# деревня Дмитровка — открытый мир, Passat B3 универсал (МКПП). Игра начинается дома на кровати, машина стоит в гараже.
# Весь мир строится кодом, сцена только одна.

# ---- карта из Blender (dmitrovka_winter.glb). USE_MAP := false вернёт старый процедурный мир.
const GameSettings := preload("res://game_settings.gd")
const MainMenu := preload("res://main_menu.gd")
const MapView := preload("res://map_view.gd")
const MusicLib := preload("res://music_library.gd")
const RadioUnit := preload("res://radio.gd")
const Smoking := preload("res://smoking.gd")
const USE_MAP := true
const MAP_GLB := "res://dmitrovka_winter.glb"
const MAP_SPAWN := Vector3(1.8, 1.0, 330.0)      # трасса у въезда в деревню, едем на север (Blender +Y = Godot -Z)
const MAP_VILLAGE_X := 280.0                      # границы деревни (для надписи на экране)
const MAP_VILLAGE_Z0 := -450.0
const MAP_VILLAGE_Z1 := 345.0
const MAP_TREE_RANGE := 450.0                     # дальность прорисовки деревьев, м
const MAP_DECOR_RANGE := 350.0                    # дальность прорисовки мелочи, м
const MAP_BUILD_RANGE := 1200.0                   # дальность прорисовки домов, м
const MAP_SOLID := ["Terrain", "Asphalt", "Shoulder", "Street_", "house", "shed", "barn", "well", "busstop", "hay", "toilet", "woodpile", "fence_", "Poles"]
const MAP_TREES := ["oak", "poplar", "acacia", "pine", "apple", "walnut", "willow", "birch"]
const MAP_DECOR := ["bush", "bed", "path", "txt", "t50", "disc", "plate", "signframe", "signpost", "sp"]
const MAP_SIZE := 300.0
const STEP := 2.5
const VILLAGE_R := 85.0
const RING_R := 40.0
const ROAD_HALF := 3.0
const CAR_COLORS := [Color(0.9, 0.9, 0.88), Color(0.75, 0.1, 0.1), Color(0.1, 0.25, 0.6), Color(0.15, 0.4, 0.2), Color(0.8, 0.75, 0.55), Color(0.1, 0.1, 0.12), Color(0.9, 0.5, 0.1), Color(0.55, 0.55, 0.6)]
const WHEEL_R := 0.34
const CAR_WHEEL_R := 0.30
const FINAL := 3.9
const GEARS := {-1: -3.17, 1: 3.45, 2: 1.94, 3: 1.29, 4: 0.97, 5: 0.76}
const EDGE_BUTTONS := ["gear_up", "gear_down", "awd", "reset"]

# ---- второй транспорт: Fiat Ducato (ducato_van.glb). Активная машина — переменная car, Пассат — passat, фургон — van
const VAN_ENABLED := true
const VAN_GLB := "res://ducato_van.glb"
const VAN_LOCAL := Vector3(13.6, 0.9, 12.3)        # стоянка во дворе (система дома); y — высота старта над землёй
const VAN_YAW := PI                                 # нос к воротам двора
const VAN_G := 0.70                                 # высота центра VehicleBody3D над землёй, м
const VAN_WHEEL_R := 0.379
const VAN_STEER_AXIS := Vector3(0.0055, 0.2454, 0.9694)   # ось рулевой колонки в модели (к водителю)
const PASSAT_ONLY := ["d_rr", "wipers", "dome"]      # у фургона нет этих кнопок; двери, капот и задние створки у него свои (van_open)
const SPEC_PASSAT := {"gears": {-1: -3.17, 1: 3.45, 2: 1.94, 3: 1.29, 4: 0.97, 5: 0.76}, "final": 3.9, "wr": 0.30,
	"idle": 900.0, "span": 5400.0, "cut": 6300.0, "floor": 850.0, "fl0": 1100.0, "fl1": 1200.0, "st_a": 650.0, "st_b": 500.0,
	"up": 4600.0, "down": 1700.0, "tq": 120.0, "tq_c": 3200.0, "tq_w": 3500.0, "tq_min": 25.0,
	"steer0": 0.5, "steer1": 0.15, "brake": 30.0, "cam_back": 10.0, "cam_up": 4.0}
const SPEC_VAN := {"gears": {-1: -3.7, 1: 4.2, 2: 2.4, 3: 1.55, 4: 1.08, 5: 0.8}, "final": 3.6, "wr": 0.379,
	"idle": 800.0, "span": 3400.0, "cut": 4500.0, "floor": 740.0, "fl0": 950.0, "fl1": 900.0, "st_a": 560.0, "st_b": 420.0,
	"up": 3600.0, "down": 1400.0, "tq": 260.0, "tq_c": 2300.0, "tq_w": 2300.0, "tq_min": 50.0,
	"steer0": 0.42, "steer1": 0.12, "brake": 42.0, "cam_back": 11.5, "cam_up": 4.8}

var cfg                              # настройки игры (game_settings.gd)
var menu                             # главное меню / пауза (main_menu.gd)
var map_view                         # 2D-карта (map_view.gd)
var map_layer: CanvasLayer
var map_open := false
var in_menu := true                  # пока true — мир только показываем, игра не идёт
var look_k := 0.005                  # чувствительность камеры
var look_ky := 0.005
var vis_items: Array = []            # [меш, исходная дальность прорисовки] — масштабируется настройкой
var menu_t := 0.0
var passat: VehicleBody3D
var van: VehicleBody3D
var van_model: Node3D
var van_steer: Node3D
var van_steer_base := Basis.IDENTITY
var van_mats := {}
var van_emit_cache := {}
var van_spots: Array = []
var van_rear: Array[VehicleWheel3D] = []
var passat_rear: Array[VehicleWheel3D] = []
var passat_head := Vector3.ZERO
var van_head := Vector3.ZERO
var van_pv := {}                      # шарниры открывающихся частей фургона (узлы piv_* из ducato_van.glb)
var van_open := {"fl": false, "fr": false, "side": false, "hood": false, "rear": false}
var van_slide_t := 0.0                # положение сдвижной двери 0..1
var van_needle: Node3D                # стрелка спидометра
var van_kmh := 0.0
var veh_state := {}
var exit_local := Vector3(-2.1, 0.3, -0.3)
var enter_van := false
var gears := {}
var sp_final := 3.9
var sp_wr := 0.30
var sp_idle := 900.0
var sp_span := 5400.0
var sp_cut := 6300.0
var sp_floor := 850.0
var sp_fl0 := 1100.0
var sp_fl1 := 1200.0
var sp_st_a := 650.0
var sp_st_b := 500.0
var sp_up := 4600.0
var sp_down := 1700.0
var sp_tq := 120.0
var sp_tq_c := 3200.0
var sp_tq_w := 3500.0
var sp_tq_min := 25.0
var sp_steer0 := 0.5
var sp_steer1 := 0.15
var sp_brake := 30.0
var cam_back := 10.0
var cam_up := 4.0

var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var car: VehicleBody3D
var cam: Camera3D
var cam_dir := Vector3(0, 0, 1)
var rear_wheels: Array[VehicleWheel3D] = []

# КПП
var gear := 0
var rpm := 900.0
var awd := false
var steer := 0.0
var cockpit := true
var look_yaw := 0.0
var look_pitch := 0.0
var ext: Node3D
var cock: Node3D
var steer_wheel: Node3D
var shifter: Node3D
var pedals := {}
var cluster: Label3D

# HUD / touch
var fingers := {}
var buttons := {}
var stick_center := Vector2(210, 530)
var steer_axis := 0.0
var stick_vec := Vector2.ZERO
var jump_req := false
var shift_cd := 0.0
var joy: StickPad
var info_panel: Panel
var lbl_rpm: Label
var more_panel: Panel
var more_open := false
var hud_size := Vector2(1280, 720)
var lbl_hint: Label

# пешеход, мир, трафик
var player: CharacterBody3D
var player_cs: CollisionShape3D
var on_foot := false
var auto_trans := false
var rnd := RandomNumberGenerator.new()
var mat_cache := {}
var win_mat: StandardMaterial3D
var lamp_mat: StandardMaterial3D
var tv_head_mat: StandardMaterial3D
var tv_tail_mat: StandardMaterial3D
var road_mat: StandardMaterial3D
var gates: Array = []
var traffic: Array = []
var npcs: Array = []
var lbl_speed: Label
var lbl_gear: Label
var lbl_place: Label
var bar_rpm: ProgressBar
# --- USE-взаимодействие, аналоговое управление
const WHEEL_LOCK := 2.6
const REACH_FOOT := 3.0
const REACH_SEAT := 1.7
const DOOR_C := {"fl": Vector3(-0.735, 0.85, -0.31), "fr": Vector3(0.735, 0.85, -0.31), "rl": Vector3(-0.665, 0.87, 0.67), "rr": Vector3(0.665, 0.87, 0.67)}
const VAN_PART_NAME := {"fl": "дверь водителя", "fr": "дверь пассажира", "side": "сдвижную дверь", "hood": "капот", "rear": "задние двери"}
const DOOR_NAME := {"fl": "дверь водителя", "fr": "дверь пассажира", "rl": "заднюю левую дверь", "rr": "заднюю правую дверь"}
var engine_on := true
var starter_t := 0.0
var stall_t := 0.0
var handbrake := false
var crouch := false
var want_crouch := false
var eye_h := 1.6
var cam_fov := 75.0
var wheel_angle := 0.0
var wheel_last := 0.0
var wheel_center := Vector2(200, 548)
var shift_col := 0
var clutch_v := 0.0
var brake_v := 0.0
var gas_v := 0.0
var finger_pos := {}
var targets: Array = []
var swings: Array = []
var aim: Dictionary = {}
var enter_door := ""
var enter_lock := false
var fade_busy := false
var hint_msg := ""
var hint_t := 0.0
var game_time := 450.0
var layout_key := ""
var lbl_aim: Label
var lbl_clock: Label
var lbl_big_gear: Label
var lbl_warn: Label
var crosshair: Crosshair
var fade_rect: ColorRect
var wheel_pad: WheelPad
var shift_pad: ShiftPad
var hb_pivot: Node3D
var key_pivot: Node3D
var van_key: Node3D
var player_light: OmniLight3D
var player_cap: CapsuleShape3D
var blur_rect: ColorRect
var blur_mat: ShaderMaterial


func _ready() -> void:
	rng.seed = 7
	noise.seed = 11
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	rnd.randomize()
	auto_trans = false
	apply_spec(SPEC_PASSAT)
	build_environment()
	if USE_MAP:
		build_map()
		if EGG_ENABLED:
			build_egg_car()
	else:
		build_terrain()
	init_world_mats()
	if USE_MAP and HOME_ENABLED:
		build_home()
	if not USE_MAP:
		build_roads()
		build_village()
		build_trees()
	build_car()
	passat = car
	passat_rear.assign(rear_wheels)
	passat_head = head_local
	if VAN_ENABLED and USE_MAP and HOME_ENABLED:
		build_van()
	setup_engine_audio()
	build_player()
	if not USE_MAP:
		build_traffic()
		build_neighbors()
	build_hud()
	build_map_view()
	cam = Camera3D.new()
	cam.far = 2000.0 if USE_MAP else 600.0
	cam.near = 0.05
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	cam.global_position = car.global_position + Vector3(0, 4, 10)
	smoker = Smoking.new()
	smoker.setup(cam)
	build_snow()
	cfg = GameSettings.new()
	cfg.load_file()
	setup_radio()
	setup_places()
	menu = MainMenu.new()
	menu.cfg = cfg
	menu.music_lib = music_lib
	add_child(menu)
	menu.play_pressed.connect(begin_game)
	menu.resume_pressed.connect(resume_game)
	menu.title_pressed.connect(to_title)
	menu.settings_changed.connect(apply_settings)
	apply_settings()
	enter_title()


# ---------------------------------------------------------------- мир

func height_at(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	var k := smoothstep(VILLAGE_R, VILLAGE_R + 70.0, d)
	var h := noise.get_noise_2d(x, z) * 18.0 * k
	var edge := smoothstep(120.0, 148.0, maxf(absf(x), absf(z)))
	return h + edge * 45.0


func mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func box(parent: Node, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


func build_environment() -> void:
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	var sky_sh := Shader.new()
	sky_sh.code = SKY_SHADER
	sky_mat.shader = sky_sh
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.fog_enabled = true
	env.fog_density = fog_day()
	env.fog_light_color = Color(0.74, 0.8, 0.87)
	# кинотональная кривая: снег не «выгорает» в белое, тени и небо глубже
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.1
	# свечение ламп и гирлянд (включается настройкой и только в темноте, днём снег бы «светился» целиком)
	env.glow_enabled = false
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env_res = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.1
	add_child(sun)


func fog_day() -> float:
	return 0.0018 if USE_MAP else 0.003


func map_starts(nm: String, list: Array) -> bool:
	for p in list:
		if nm.begins_with(String(p)):
			return true
	return false


# Зимняя карта Дмитровки из Blender: меши и материалы лежат в GLB,
# здесь только коллизии (земля, дороги, дома, заборы, стволы деревьев) и дальность прорисовки.
const MM_CELL := 150.0                                   # размер ячейки, на которые режем деревья для инстансинга, м
const NO_SHADOW := ["Terrain", "Asphalt", "Shoulder", "Street_", "RoadLines", "Pond", "W_Mountains", "path", "bed", "txt", "disc", "plate"]
const MAP_CONVEX := ["woodpile", "toilet", "well", "hay"]   # мелочь: выпуклая коллизия вместо тяжёлой сетки
const MAP_MERGE := ["bed", "path"]                       # плоские кусочки грядок и тропинок склеиваем в одну сетку на ячейку
var mm_groups := {}


# Деревья и кусты в GLB — тысячи отдельных мешей с 2–4 разными формами. Складываем их в MultiMesh по ячейкам
# карты: вместо ~4000 отдельных отрисовок остаются десятки. Дальность прорисовки работает на всю ячейку.
func mm_add(mi: MeshInstance3D, range_end: float) -> bool:
	var m := mi.mesh
	if m == null:
		return false
	var cell := Vector2i(floori(mi.position.x / MM_CELL), floori(mi.position.z / MM_CELL))
	var key := "%d_%d_%d_%d" % [m.get_instance_id(), cell.x, cell.y, int(range_end)]
	if not mm_groups.has(key):
		mm_groups[key] = {"mesh": m, "range": range_end, "xf": []}
	(mm_groups[key]["xf"] as Array).append(mi.transform)
	return true


func mm_flush(world: Node3D) -> void:
	for key in mm_groups:
		var g: Dictionary = mm_groups[key]
		var xfs: Array = g["xf"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g["mesh"]
		mm.instance_count = xfs.size()
		for k in xfs.size():
			mm.set_instance_transform(k, xfs[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var r: float = float(g["range"]) + MM_CELL * 0.7
		mmi.visibility_range_end = r
		world.add_child(mmi)
		vis_items.append([mmi, r])
	mm_groups.clear()


# грядки и тропинки: сотни отдельных четырёхугольников склеиваем в одну сетку на (материал, ячейка)
func merge_flat(world: Node3D, items: Array[MeshInstance3D]) -> void:
	var sts := {}
	for mi in items:
		var m := mi.mesh as ArrayMesh
		if m == null or m.get_surface_count() != 1:
			continue
		var mt := m.surface_get_material(0)
		if mt == null:
			mt = mi.get_active_material(0)
		var cell := Vector2i(floori(mi.position.x / MM_CELL), floori(mi.position.z / MM_CELL))
		var key := "%d_%d_%d" % [mt.get_instance_id() if mt != null else 0, cell.x, cell.y]
		if not sts.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts[key] = {"st": st, "mat": mt}
		(sts[key]["st"] as SurfaceTool).append_from(m, 0, mi.transform)
		mi.queue_free()
	for key in sts:
		var d: Dictionary = sts[key]
		var out: ArrayMesh = (d["st"] as SurfaceTool).commit()
		var nm := MeshInstance3D.new()
		nm.mesh = out
		if d["mat"] != null:
			nm.material_override = d["mat"]
		nm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nm.visibility_range_end = MAP_DECOR_RANGE + MM_CELL * 0.7
		world.add_child(nm)
		vis_items.append([nm, MAP_DECOR_RANGE + MM_CELL * 0.7])


# Зимняя карта Дмитровки из Blender: меши и материалы лежат в GLB,
# здесь только коллизии (земля, дороги, дома, заборы, стволы деревьев) и дальность прорисовки.
func build_map() -> void:
	var scn := load(MAP_GLB) as PackedScene
	if scn == null:
		push_error("Карта не найдена: " + MAP_GLB)
		flash("КАРТА НЕ ЗАГРУЗИЛАСЬ: " + MAP_GLB + " | импорт=" + str(ResourceLoader.exists(MAP_GLB)) + " | файл=" + str(FileAccess.file_exists(MAP_GLB)), 60.0)
		return
	var world := scn.instantiate() as Node3D
	world.name = "MapWinter"
	add_child(world)
	var trunks := StaticBody3D.new()
	trunks.name = "TreeTrunks"
	add_child(trunks)
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = 3.0
	var solids: Array[MeshInstance3D] = []
	var convex: Array[MeshInstance3D] = []
	var flats: Array[MeshInstance3D] = []
	for n in world.get_children():
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		var nm := String(mi.name)
		if map_starts(nm, NO_SHADOW):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # земля и плоские детали теней не отбрасывают
		if map_starts(nm, MAP_SOLID):
			if map_starts(nm, MAP_CONVEX):
				convex.append(mi)
			else:
				solids.append(mi)
		elif map_starts(nm, MAP_TREES):
			fix_tree(mi, nm)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.position = mi.global_position + Vector3(0, 1.5, 0)
			trunks.add_child(cs)
			if mm_add(mi, MAP_TREE_RANGE):
				mi.queue_free()
			else:
				mi.visibility_range_end = MAP_TREE_RANGE
				vis_items.append([mi, MAP_TREE_RANGE])
		elif map_starts(nm, MAP_DECOR):
			if nm.begins_with("bush"):
				ground_bush(mi)
				if mm_add(mi, MAP_DECOR_RANGE):
					mi.queue_free()
					continue
			elif map_starts(nm, MAP_MERGE):
				flats.append(mi)
				continue
			mi.visibility_range_end = MAP_DECOR_RANGE
			vis_items.append([mi, MAP_DECOR_RANGE])
	for sm in solids:
		sm.create_trimesh_collision()
		var snm := String(sm.name)
		if snm.begins_with("house") or snm.begins_with("shed") or snm.begins_with("barn"):
			# коллизию переносим в корень карты, а сам дом уходит в инстансинг вместе с такими же
			for ch in sm.get_children():
				if ch is StaticBody3D:
					sm.remove_child(ch)
					(ch as Node3D).transform = sm.transform
					world.add_child(ch)
			if mm_add(sm, MAP_BUILD_RANGE):
				sm.queue_free()
			else:
				sm.visibility_range_end = MAP_BUILD_RANGE
				vis_items.append([sm, MAP_BUILD_RANGE])
	for cm in convex:
		cm.create_convex_collision(true, false)
	mm_flush(world)
	merge_flat(world, flats)


# ---------------------------------------------------------------- зимнее небо и снегопад
# Небо: голубой градиент с мягкими перистыми облаками (облака статичные — так дёшево для телефона).
const SKY_SHADER := """
shader_type sky;
uniform vec3 top_color : source_color = vec3(0.33, 0.49, 0.72);
uniform vec3 mid_color : source_color = vec3(0.55, 0.68, 0.82);
uniform vec3 horizon_color : source_color = vec3(0.80, 0.85, 0.90);
uniform vec3 ground_color : source_color = vec3(0.84, 0.87, 0.91);
uniform vec3 cloud_light : source_color = vec3(0.95, 0.96, 0.98);
uniform vec3 cloud_dark : source_color = vec3(0.68, 0.74, 0.83);
uniform float night = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.07 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		float t = pow(clamp(h, 0.0, 1.0), 0.6);
		col = mix(horizon_color, mid_color, smoothstep(0.0, 0.35, t));
		col = mix(col, top_color, smoothstep(0.3, 1.0, t));
		vec2 uv = d.xz / (h + 0.28) * 1.1;
		float c = fbm(uv * 1.2);
		float c2 = fbm(uv * 2.6 + vec2(5.0, 1.0));
		float dens = smoothstep(0.40, 0.78, c * 0.85 + c2 * 0.3);
		dens *= smoothstep(0.0, 0.2, h);
		vec3 cc = mix(cloud_dark, cloud_light, smoothstep(0.25, 0.8, c2 + 0.25));
		col = mix(col, cc, dens * 0.7);
	} else {
		col = mix(horizon_color, ground_color, smoothstep(0.0, 0.25, -h));
	}
	vec3 ncol = col * vec3(0.10, 0.14, 0.27);
	COLOR = mix(col, ncol, night);
}
"""

const SNOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
// Хлопья: мягкие, у каждого своя форма, они покачиваются, мерцают, а у самого объектива расфокусированы.
// Возле освещённых окон и гирлянд хлопья подсвечиваются тёплым.
uniform vec3 box_min = vec3(0.0);
uniform vec3 box_max = vec3(0.0);
uniform vec3 tint : source_color = vec3(0.97, 0.98, 1.0);
uniform float bright = 1.0;
uniform vec4 warm0 = vec4(0.0);
uniform vec4 warm1 = vec4(0.0);
uniform vec3 warm_col : source_color = vec3(1.0, 0.70, 0.34);
uniform float warm_k = 0.0;
uniform float near_fade = 1.6;
uniform float alpha_k = 0.9;
varying vec3 wp;
varying float seed;
varying float life;
void vertex() {
	wp = MODEL_MATRIX[3].xyz;
	seed = INSTANCE_CUSTOM.x;
	life = INSTANCE_CUSTOM.y;
	float sc = length(MODEL_MATRIX[0].xyz);
	vec3 sway = vec3(sin(TIME * 1.1 + seed * 3.0), sin(TIME * 0.7 + seed) * 0.3, cos(TIME * 0.9 + seed * 5.0)) * 0.10;
	float ca = cos(seed);
	float sa = sin(seed);
	vec2 v = vec2(VERTEX.x * ca - VERTEX.y * sa, VERTEX.x * sa + VERTEX.y * ca);
	VERTEX = vec3(v * sc, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(wp + sway, 1.0));
}
void fragment() {
	if (all(greaterThan(wp, box_min)) && all(lessThan(wp, box_max))) {
		discard;
	}
	vec2 q = UV - vec2(0.5);
	float d = length(q) * 2.0;
	float ang = atan(q.y, q.x);
	float edge = 0.80 + 0.10 * cos(6.0 * ang + seed) + 0.05 * sin(3.0 * ang + seed * 2.0);
	float core = smoothstep(edge, edge * 0.2, d);
	float halo = smoothstep(1.0, 0.0, d) * 0.22;
	float a = clamp(core + halo, 0.0, 1.0);
	float dist = -VERTEX.z;
	a *= smoothstep(0.12, near_fade, dist) * mix(0.5, 1.0, smoothstep(near_fade, 6.0, dist));
	a *= smoothstep(0.0, 0.05, life) * (1.0 - smoothstep(0.92, 1.0, life));
	a *= 0.8 + 0.2 * sin(TIME * 2.5 + seed * 7.0);
	vec3 col = tint * bright;
	float w = smoothstep(warm0.w, 0.0, distance(wp, warm0.xyz)) + smoothstep(warm1.w, 0.0, distance(wp, warm1.xyz));
	w = clamp(w, 0.0, 1.0) * warm_k;
	col = mix(col, warm_col * 1.3, w * 0.75);
	ALBEDO = col;
	ALPHA = a * alpha_k;
}
"""

var snow_fx: Array = []                   # три слоя снега: далёкий, средний и у самой камеры
var snow_mat: ShaderMaterial
const SNOW_LAYERS := [
	{"box": 46.0, "h": 17.0, "amount": 3800, "life": 17.0, "s0": 0.4, "s1": 1.0, "v0": 0.9, "v1": 1.5},
	{"box": 22.0, "h": 12.0, "amount": 2800, "life": 11.0, "s0": 0.9, "s1": 1.9, "v0": 1.0, "v1": 1.7},
	{"box": 7.0, "h": 6.0, "amount": 260, "life": 6.0, "s0": 2.2, "s1": 4.6, "v0": 0.8, "v1": 1.3},
]


func build_snow() -> void:
	snow_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SNOW_SHADER
	snow_mat.shader = sh
	# внутри дома снега нет: прячем хлопья в объёме дома и гаража (снаружи, в том числе за окнами, идёт как обычно)
	snow_mat.set_shader_parameter("box_min", HOME_POS + Vector3(-8.6, -2.0, -7.2))
	snow_mat.set_shader_parameter("box_max", HOME_POS + Vector3(11.6, 7.0, 5.0))
	snow_mat.set_shader_parameter("warm0", Vector4(HOME_POS.x + 1.5, 2.2, HOME_POS.z + 6.0, 11.0))
	snow_mat.set_shader_parameter("warm1", Vector4(HOME_POS.x - 10.4, 2.0, HOME_POS.z + 6.2, 6.0))
	set_snow_look(Color(0.97, 0.98, 1.0), 0.4 if night else 1.0, 0.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	quad.material = snow_mat
	for L: Dictionary in SNOW_LAYERS:
		var pm := ParticleProcessMaterial.new()
		var bx: float = L["box"]
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(bx, 0.5, bx)
		pm.direction = Vector3(0.18, -1.0, 0.06)
		pm.spread = 9.0
		pm.initial_velocity_min = L["v0"]
		pm.initial_velocity_max = L["v1"]
		pm.gravity = Vector3.ZERO
		pm.angle_min = 0.0
		pm.angle_max = 360.0
		pm.scale_min = L["s0"]
		pm.scale_max = L["s1"]
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 1.6
		pm.turbulence_noise_scale = 5.0
		pm.turbulence_noise_speed = Vector3(0.12, 0.0, 0.08)
		pm.turbulence_influence_min = 0.05
		pm.turbulence_influence_max = 0.14
		var fx := GPUParticles3D.new()
		fx.process_material = pm
		fx.draw_pass_1 = quad
		fx.amount = L["amount"]
		fx.lifetime = L["life"]
		fx.preprocess = L["life"]
		fx.local_coords = false
		var hh: float = L["h"]
		fx.visibility_aabb = AABB(Vector3(-bx - 4.0, -hh - 8.0, -bx - 4.0), Vector3(bx * 2.0 + 8.0, hh + 12.0, bx * 2.0 + 8.0))
		fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.set_meta("h", hh)
		add_child(fx)
		snow_fx.append(fx)


# цвет хлопьев под время суток; warm — насколько их подсвечивают окна и гирлянды
func set_snow_look(tint: Color, bright: float, warm: float) -> void:
	if snow_mat == null:
		return
	snow_mat.set_shader_parameter("tint", tint)
	snow_mat.set_shader_parameter("bright", bright)
	snow_mat.set_shader_parameter("warm_k", warm)


func update_snow() -> void:
	if snow_fx.is_empty() or cam == null:
		return
	# при быстрой езде сдвигаем облако снега вперёд, иначе впереди машины хлопьев почти не будет
	var lead := Vector3.ZERO
	if not in_menu and player != null and car != null:
		var vel: Vector3 = player.velocity if on_foot else car.linear_velocity
		lead = Vector3(vel.x, 0.0, vel.z).limit_length(30.0) * 0.9
	for fx: GPUParticles3D in snow_fx:
		fx.global_position = cam.global_position + Vector3(lead.x, float(fx.get_meta("h")), lead.z)


# ---------------------------------------------------------------- меню, пауза, старт игры
# Пока открыто главное меню, мир живёт под камерой, которая медленно плывёт вдоль дома;
# игровая логика (_process, _physics_process, _input) при этом не работает.
const MENU_LOOP := 70.0                                   # сек. на один проход камеры туда-обратно
const MENU_CAM_A := Vector3(8.0, 3.8, 33.0)               # старт и конец пролёта (относительно дома)
const MENU_CAM_B := Vector3(-2.0, 4.0, 28.0)
const MENU_LOOK_A := Vector3(-6.5, 1.8, 4.0)
const MENU_LOOK_B := Vector3(-9.0, 2.0, 4.0)


func hud_layer() -> CanvasLayer:
	return get_node("HUD") as CanvasLayer


func enter_title() -> void:
	in_menu = true
	menu_t = 0.0
	hud_layer().visible = false
	menu_look()
	menu.open_title()


# сумерки с зажжёнными окнами и гирляндами: самая тёплая и «снежная» картинка для меню
func menu_look() -> void:
	light_k = -1.0
	night = true
	sky_mat.set_shader_parameter("night", 0.55)
	sun.light_energy = 0.55
	sun.light_color = Color(0.72, 0.8, 1.0)
	env_res.fog_light_color = Color(0.27, 0.35, 0.50)
	env_res.fog_density = 0.0042
	env_res.ambient_light_energy = 0.85
	env_res.ambient_light_sky_contribution = 0.6
	env_res.tonemap_exposure = 1.0
	set_snow_look(Color(0.80, 0.88, 1.0), 0.95, 1.0)
	update_world_lights()
	update_glow()


func menu_cam_pose(t: float) -> Transform3D:
	var k := 0.5 - 0.5 * cos(t * TAU / MENU_LOOP)
	var p := HOME_POS + MENU_CAM_A.lerp(MENU_CAM_B, k)
	p += Vector3(sin(t * 0.37) * 0.10, sin(t * 0.53) * 0.06, 0.0)
	var target := HOME_POS + MENU_LOOK_A.lerp(MENU_LOOK_B, k)
	return Transform3D(Basis.IDENTITY, p).looking_at(target, Vector3.UP)


func menu_tick(delta: float) -> void:
	menu_t += delta
	cam.global_transform = menu_cam_pose(menu_t)
	cam.fov = 58.0
	update_snow()
	home_twinkle()


func begin_game() -> void:
	in_menu = false
	night = false
	sun.light_color = Color.WHITE
	set_night()
	set_snow_look(Color(0.97, 0.98, 1.0), 1.0, 0.0)
	game_time = 450.0
	hud_layer().visible = true
	apply_settings()
	if USE_MAP and HOME_ENABLED and HOME_START:
		start_in_bed()


func open_pause() -> void:
	if in_menu:
		return
	in_menu = true
	fingers.clear()
	finger_pos.clear()
	stick_vec = Vector2.ZERO
	wheel_pad.held = false
	shift_pad.held = false
	more_open = false
	hud_layer().visible = false
	get_tree().paused = true
	menu.open_pause()


func resume_game() -> void:
	get_tree().paused = false
	in_menu = false
	hud_layer().visible = true


func to_title() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- 2D-карта (кнопка «Карта», клавиша Tab)

func build_map_view() -> void:
	map_layer = CanvasLayer.new()
	map_layer.name = "MapLayer"
	map_layer.layer = 30
	add_child(map_layer)
	map_view = MapView.new()
	map_view.name = "MapView"
	map_view.state_fn = Callable(self, "map_state")
	map_layer.add_child(map_view)
	map_view.closed.connect(close_map)


# пока карта открыта, игра стоит на паузе — так же, как в меню паузы
func open_map() -> void:
	if in_menu or map_open or fade_busy:
		return
	map_open = true
	fingers.clear()
	finger_pos.clear()
	stick_vec = Vector2.ZERO
	wheel_pad.held = false
	shift_pad.held = false
	more_open = false
	hud_layer().visible = false
	get_tree().paused = true
	map_view.open()


func close_map() -> void:
	if not map_open:
		return
	map_open = false
	get_tree().paused = false
	hud_layer().visible = true


# что карта показывает «вживую»: где я, куда смотрю и где стоят машины (мир: x — восток, z — юг)
func map_state() -> Dictionary:
	var me := car.global_position if not on_foot else player.global_position
	var fwd := -(car.global_transform.basis.z if not on_foot else player.global_transform.basis.z)
	var cars: Array = []
	if passat != null:
		var pf := -passat.global_transform.basis.z
		cars.append({"name": "Пассат", "pos": Vector2(passat.global_position.x, passat.global_position.z),
			"dir": Vector2(pf.x, pf.z), "me": car == passat and not on_foot, "col": Color(0.74, 0.78, 0.88)})
	if van != null:
		var vf := -van.global_transform.basis.z
		cars.append({"name": "Фургон", "pos": Vector2(van.global_position.x, van.global_position.z),
			"dir": Vector2(vf.x, vf.z), "me": car == van and not on_foot, "col": Color(0.96, 0.92, 0.78)})
	return {"me": Vector2(me.x, me.z), "dir": Vector2(fwd.x, fwd.z), "on_foot": on_foot, "cars": cars}


# ---------------------------------------------------------------- применение настроек

func update_glow() -> void:
	if env_res != null and cfg != null:
		env_res.glow_enabled = cfg.glow and night


func apply_settings() -> void:
	if cfg == null:
		return
	var vp := get_viewport()
	var aa: int = cfg.aa
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][aa]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = cfg.scale
	# тени от солнца
	var sh: int = cfg.shadows
	if sun != null:
		sun.shadow_enabled = sh > 0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if cfg.quality == 3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 70.0 if sh == 1 else (160.0 if cfg.quality == 3 else 110.0)
		sun.shadow_bias = 0.04
		sun.shadow_normal_bias = 1.2
		sun.shadow_blur = 1.2
	RenderingServer.directional_shadow_atlas_set_size(2048 if sh == 1 else 4096, true)
	update_glow()
	if blur_rect != null:
		blur_rect.visible = cfg.blur     # выключенное размытие не копирует экран каждый кадр
	# дальность прорисовки
	var vk: float = cfg.view
	cam.far = (2000.0 if USE_MAP else 600.0) * maxf(vk, 0.75)
	for it: Array in vis_items:
		var gi: GeometryInstance3D = it[0]
		if is_instance_valid(gi):
			gi.visibility_range_end = float(it[1]) * vk
	# густота снега
	var ratio: float = [0.0, 0.3, 0.65, 1.0][cfg.snow]
	for fx: GPUParticles3D in snow_fx:
		fx.emitting = ratio > 0.0
		fx.amount_ratio = maxf(ratio, 0.01)
	Engine.max_fps = GameSettings.FPS_VALUES[cfg.fps_i]
	# звук
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(cfg.master, 0.0001)))
	AudioServer.set_bus_mute(0, cfg.master <= 0.001)
	var ei := AudioServer.get_bus_index("Engine")
	if ei >= 0:
		AudioServer.set_bus_volume_db(ei, linear_to_db(maxf(cfg.engine, 0.0001)))
		AudioServer.set_bus_mute(ei, cfg.engine <= 0.001)
	sound_on = cfg.sound
	if music_lib != null:
		if music_lib.dir != cfg.music_dir:      # выбрали другую папку (или ту же — тогда список перечитаем)
			music_lib.scan(cfg.music_dir)
			for rv in radios:
				radios[rv].library_changed()
		update_radio_bus()
	# камера
	look_k = 0.005 * cfg.sens
	look_ky = look_k * (-1.0 if cfg.invert_y else 1.0)


# ---------------------------------------------------------------- деревья: исправленные модели
# В GLB у каждого дерева сломан ствол (оборван на полпути, ветки схлопнуты в кучку), из-за чего кроны
# висели в воздухе. Кроны (шарики листвы) берём из карты как есть, а ствол и ветки строим заново:
# ствол доходит до кроны, от него к каждому шарику идёт ветка. Ёлки/сосны делаем слоями-конусами.

var tree_fix := {}        # исходный меш из GLB -> исправленный меш
var snow_leaf_mat: StandardMaterial3D
var tree_by_kind := {}    # вид дерева -> список исправленных мешей (для деревьев во дворе дома)

const TREE_BARK_R := {"oak": 0.30, "walnut": 0.32, "willow": 0.28, "acacia": 0.20, "apple": 0.15, "birch": 0.12, "poplar": 0.20, "pine": 0.26}
const TREE_BLOB_K := {"oak": 1.55, "walnut": 1.45, "willow": 1.45, "acacia": 1.6, "apple": 1.7, "birch": 2.9}


func snow_leaf_material() -> StandardMaterial3D:
	if snow_leaf_mat == null:
		snow_leaf_mat = StandardMaterial3D.new()
		snow_leaf_mat.vertex_color_use_as_albedo = true
		snow_leaf_mat.albedo_color = Color.WHITE
		snow_leaf_mat.roughness = 1.0
	return snow_leaf_mat


func tree_kind(nm: String) -> String:
	for k in MAP_TREES:
		if nm.begins_with(String(k)):
			return String(k)
	return "oak"


func fix_tree(mi: MeshInstance3D, nm: String) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null:
		return
	if not tree_fix.has(src):
		var kind := tree_kind(nm)
		var fixed := build_tree_mesh(src, kind)
		tree_fix[src] = fixed
		if fixed != null:
			if not tree_by_kind.has(kind):
				tree_by_kind[kind] = []
			(tree_by_kind[kind] as Array).append(fixed)
	var res: ArrayMesh = tree_fix[src]
	if res != null:
		mi.mesh = res


# кусты в GLB висят на ~0.5 м над землёй — опускаем на снег
func ground_bush(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	var bb_ := mi.mesh.get_aabb()
	var sy := mi.transform.basis.get_scale().y
	if bb_.position.y * sy > 0.08:
		mi.position.y -= bb_.position.y * sy - 0.04


func _hash3(p: Vector3) -> float:
	var v := sin(p.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453
	return v - floorf(v)


# цвет вершины: верхние грани в снегу, нижние остаются тёмно-зелёными (у коры цвет вершин не используется)
func _tv(st: SurfaceTool, p: Vector3, n: Vector3) -> void:
	var sn := clampf(smoothstep(-0.15, 0.6, n.y) - (_hash3(p) - 0.5) * 0.3, 0.0, 1.0)
	st.set_color(Color(0.26, 0.34, 0.31).lerp(Color(0.96, 0.975, 1.0), sn))
	st.set_normal(n)
	st.add_vertex(p)


# вершина листвы с «комковатостью» (снежные шапки неровные); смещение зависит только от позиции — швов нет
func _lv(st: SurfaceTool, p: Vector3, n: Vector3) -> void:
	_tv(st, p + n * ((_hash3(p * 1.7) - 0.5) * 0.4), n)


# треугольник с нужной стороной «лицом»: front face в Godot — по часовой стрелке
func _tri(st: SurfaceTool, p: Vector3, q: Vector3, r: Vector3, np: Vector3, nq: Vector3, nr: Vector3) -> void:
	var gn := (q - p).cross(r - p)
	var hint := np + nq + nr
	if gn.dot(hint) > 0.0:
		_tv(st, p, np)
		_tv(st, r, nr)
		_tv(st, q, nq)
	else:
		_tv(st, p, np)
		_tv(st, q, nq)
		_tv(st, r, nr)


# конический ствол/ветка от a (радиус r0) до b (радиус r1)
func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, seg := 7) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var dn := d / l
	var ref := Vector3.UP if absf(dn.y) < 0.95 else Vector3.RIGHT
	var u := dn.cross(ref).normalized()
	var w := dn.cross(u).normalized()
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var n0 := u * cos(a0) + w * sin(a0)
		var n1 := u * cos(a1) + w * sin(a1)
		var p00 := a + n0 * r0
		var p10 := a + n1 * r0
		var p01 := b + n0 * r1
		var p11 := b + n1 * r1
		_tri(st, p00, p10, p11, n0, n1, n1)
		_tri(st, p00, p11, p01, n0, n1, n0)


# конус (слой хвои): основание на высоте base.y, вершина выше на h
func _cone(st: SurfaceTool, base: Vector3, r: float, h: float, seg := 9) -> void:
	var apex := base + Vector3(0.0, h, 0.0)
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var n0 := (d0 * h + Vector3(0.0, r, 0.0)).normalized()
		var n1 := (d1 * h + Vector3(0.0, r, 0.0)).normalized()
		var nm := ((d0 + d1) * 0.5 * h + Vector3(0.0, r, 0.0)).normalized()
		_tri(st, base + d0 * r, base + d1 * r, apex, n0, n1, nm)
		# днище (чтобы снизу не было дыр)
		_tri(st, base + d0 * r, base + d1 * r, base, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN)


func build_tree_mesh(src: ArrayMesh, kind: String) -> ArrayMesh:
	var bark_mat: Material = null
	var leaf_mat: Material = null
	var leaf_s := -1
	for s in src.get_surface_count():
		var m := src.surface_get_material(s)
		var mn := String(m.resource_name) if m != null else ""
		if mn == "leaf_core":
			leaf_s = s
			leaf_mat = m
		elif mn == "birchbark" or (mn == "bark" and bark_mat == null):
			if bark_mat == null or mn == "birchbark":
				bark_mat = m
	if leaf_s < 0 or leaf_mat == null:
		return null
	if bark_mat == null:
		bark_mat = cmat(Color(0.35, 0.22, 0.1))
	# --- разбираем крону на отдельные шарики (связные куски), «ствол» из этой же поверхности отбрасываем
	var arr := src.surface_get_arrays(leaf_s)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := vs.size()
	var parent := PackedInt32Array()
	parent.resize(n)
	for i in n:
		parent[i] = i
	var weld := {}
	for i in n:
		var k := Vector3i((vs[i] * 500.0).round())
		if weld.has(k):
			var ra := _dsu_find(parent, i)
			var rb := _dsu_find(parent, int(weld[k]))
			if ra != rb:
				parent[ra] = rb
		else:
			weld[k] = i
	var t := 0
	while t + 2 < ix.size():
		var r0 := _dsu_find(parent, ix[t])
		var r1 := _dsu_find(parent, ix[t + 1])
		var r2 := _dsu_find(parent, ix[t + 2])
		if r0 != r1:
			parent[r0] = r1
		var r0b := _dsu_find(parent, ix[t])
		if r0b != r2:
			parent[r0b] = r2
		t += 3
	var comp_verts := {}
	for i in n:
		var r := _dsu_find(parent, i)
		if not comp_verts.has(r):
			comp_verts[r] = []
		(comp_verts[r] as Array).append(i)
	var blobs: Array = []   # {c, mn, mx, root}
	for r in comp_verts:
		var lst: Array = comp_verts[r]
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		for vi in lst:
			var pv := vs[int(vi)]
			mn = mn.min(pv)
			mx = mx.max(pv)
		if mn.y < 0.3:
			continue          # это обломок ствола, ниже строим свой
		blobs.append({"c": (mn + mx) * 0.5, "mn": mn, "mx": mx, "root": r})
	if blobs.is_empty():
		return null
	var ymin_b := 1e9
	var ymax_b := -1e9
	var top_y := 0.0
	var cen := Vector3.ZERO
	for b: Dictionary in blobs:
		var c: Vector3 = b["c"]
		ymin_b = minf(ymin_b, c.y)
		ymax_b = maxf(ymax_b, c.y)
		top_y = maxf(top_y, (b["mx"] as Vector3).y)
		cen += c
	cen /= float(blobs.size())
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0_t: float = TREE_BARK_R.get(kind, 0.25)
	if kind == "pine":
		var h_all := top_y + 0.2
		_tube(bark, Vector3(0.0, 0.0, 0.0), Vector3(0.0, h_all * 0.97, 0.0), r0_t, 0.06, 8)
		_tube(bark, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.7, 0.0), r0_t * 1.45, r0_t, 8)
		var layers := 6
		for li in layers:
			var f := float(li) / float(layers - 1)
			var by := h_all * 0.15 + f * h_all * 0.64
			var rr := h_all * 0.17 * (1.0 - f * 0.78) + 0.25
			_cone(leaf, Vector3(0.0, by, 0.0), rr, h_all * 0.21 + 0.4)
	else:
		var y_top := lerpf(ymin_b, ymax_b, 0.5)
		if kind != "poplar":
			y_top = minf(y_top, ymin_b + (ymax_b - ymin_b) * 0.5)
		var lean := Vector3(cen.x, 0.0, cen.z) * 0.2
		var tp := Vector3(lean.x, y_top, lean.z)
		_tube(bark, Vector3.ZERO, tp, r0_t, r0_t * 0.42, 8)
		_tube(bark, Vector3.ZERO, Vector3(lean.x * 0.1, 0.7, lean.z * 0.1), r0_t * 1.4, r0_t * 0.95, 8)
		var span := maxf(ymax_b - ymin_b, 0.001)
		if kind != "poplar":
			for b: Dictionary in blobs:
				var c: Vector3 = b["c"]
				var s_f := clampf((c.y - ymin_b) / span, 0.0, 1.0)
				var ya := lerpf(0.6, 0.97, s_f) * y_top
				var from := Vector3(lean.x * ya / maxf(y_top, 0.01), ya, lean.z * ya / maxf(y_top, 0.01))
				var rr := lerpf(r0_t, r0_t * 0.42, ya / maxf(y_top, 0.01)) * 0.55
				_tube(bark, from, c, rr, 0.035, 6)
		# листва: шарики из карты, чуть раздутые, чтобы крона была плотнее
		var kk: float = TREE_BLOB_K.get(kind, 1.3)
		var kxz := kk
		var ky := kk
		if kind == "poplar":
			kxz = 2.8
			ky = 1.05
		var biggest: Dictionary = blobs[0]
		var bv := 0.0
		for b: Dictionary in blobs:
			var sz: Vector3 = (b["mx"] as Vector3) - (b["mn"] as Vector3)
			if sz.x * sz.y * sz.z > bv:
				bv = sz.x * sz.y * sz.z
				biggest = b
		var root_to_blob := {}
		for b: Dictionary in blobs:
			root_to_blob[b["root"]] = b
		var tt := 0
		while tt + 2 < ix.size():
			var rt := _dsu_find(parent, ix[tt])
			if root_to_blob.has(rt):
				var bc: Vector3 = (root_to_blob[rt] as Dictionary)["c"]
				for q in 3:
					var vi := ix[tt + q]
					var p := bc + Vector3((vs[vi].x - bc.x) * kxz, (vs[vi].y - bc.y) * ky, (vs[vi].z - bc.z) * kxz)
					_lv(leaf, p, ns[vi])
			tt += 3
		# тополь: листва по всей высоте, а не только в верхушке
		if kind == "poplar":
			var bc3: Vector3 = biggest["c"]
			for yy in [3.8, 6.2, 8.6]:
				var base_p := Vector3(lean.x * yy / maxf(y_top, 0.01), yy, lean.z * yy / maxf(y_top, 0.01))
				var tt3 := 0
				while tt3 + 2 < ix.size():
					var rt3 := _dsu_find(parent, ix[tt3])
					if rt3 == biggest["root"]:
						for q in 3:
							var vi3 := ix[tt3 + q]
							var dv := vs[vi3] - bc3
							_lv(leaf, base_p + Vector3(dv.x * 2.3, dv.y * 0.85, dv.z * 2.3), ns[vi3])
					tt3 += 3
		# берёза: добавляем нижние ярусы листвы, чтобы крона не висела на голой палке
		if kind == "birch":
			var bc4: Vector3 = biggest["c"]
			var k4 := 0
			for yy in [4.6, 5.8, 7.0]:
				var ang := float(k4) * 2.4
				var base4 := Vector3(lean.x * yy / maxf(y_top, 0.01), yy, lean.z * yy / maxf(y_top, 0.01)) + Vector3(cos(ang), 0.0, sin(ang)) * 0.55
				_tube(bark, Vector3(lean.x * (yy - 0.3) / maxf(y_top, 0.01), yy - 0.3, lean.z * (yy - 0.3) / maxf(y_top, 0.01)), base4, 0.05, 0.03, 5)
				var tt4 := 0
				while tt4 + 2 < ix.size():
					var rt4 := _dsu_find(parent, ix[tt4])
					if rt4 == biggest["root"]:
						for q in 3:
							var vi4 := ix[tt4 + q]
							_lv(leaf, base4 + (vs[vi4] - bc4) * (kk * 0.95), ns[vi4])
					tt4 += 3
				k4 += 1
		# ядро кроны над стволом, чтобы верх ствола не торчал
		if kind != "poplar":
			var bc2: Vector3 = biggest["c"]
			var core_c := tp + Vector3(0.0, 0.35, 0.0)
			var tt2 := 0
			while tt2 + 2 < ix.size():
				var rt2 := _dsu_find(parent, ix[tt2])
				if rt2 == biggest["root"]:
					for q in 3:
						var vi2 := ix[tt2 + q]
						_lv(leaf, core_c + (vs[vi2] - bc2) * (kk * 1.25), ns[vi2])
				tt2 += 3
	var am := ArrayMesh.new()
	bark.commit(am)
	am.surface_set_material(0, bark_mat)
	leaf.commit(am)
	am.surface_set_material(1, snow_leaf_material())
	return am


func _dsu_find(parent: PackedInt32Array, a: int) -> int:
	var x := a
	while parent[x] != x:
		parent[x] = parent[parent[x]]
		x = parent[x]
	return x


# ---------------------------------------------------------------- пасхалка: брошенный ИЖ-2715 «Пирожок»
# Модель: «Abandoned Soviet Car — IZH-2715» © Mikhail Volkov, Sketchfab, CC-BY 4.0
# (https://sketchfab.com/3d-models/abandoned-soviet-car-izh-2715-b97884f0730d42a68c1a6a9a9874159d)
# Стоит на пустом участке между дворами у улицы Street_E, метрах в 10 от дома. Снег на нём — шейдер.

const EGG_ENABLED := true                       # false — пасхалка выключена полностью
const EGG_GLB := "res://izh_2715_abandoned.glb"
const EGG_POS := Vector3(109.0, 0.0, 208.5)      # центр машины (высоту земли уточняем лучом)
const EGG_YAW := -20.0                           # нос смотрит к улице
const EGG_SINK := 0.12                           # машина просела в сугроб, м
const EGG_RANGE := 450.0                         # дальность прорисовки, м
const EGG_HINT_R := 9.0                          # подошёл ближе — один раз покажем надпись
const EGG_SHADER := """
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 snow_color : source_color = vec3(0.93, 0.96, 1.0);
uniform float snow_depth = 0.07;
uniform float snow_start = 0.3;

varying float v_cover;
varying vec3 v_obj;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

void vertex() {
	// UV2.x — «открытость небу», запечена в модель: снег не ложится в салон и под арки
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float up = clamp(wn.y, 0.0, 1.0);
	float lump = vnoise(VERTEX * 5.0);
	float cover = smoothstep(snow_start, snow_start + 0.4, up) * UV2.x;
	cover = clamp(cover * (0.75 + 0.5 * lump), 0.0, 1.0);
	v_cover = cover;
	v_obj = VERTEX;
	VERTEX += NORMAL * snow_depth * cover * (0.6 + 0.8 * lump);
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	float fine = vnoise(v_obj * 38.0);
	float s = smoothstep(0.38, 0.62, v_cover + (fine - 0.5) * 0.35);
	ALBEDO = mix(base, snow_color, s);
	ROUGHNESS = mix(0.95, 0.6, s);
}
"""

var egg_seen := false


func build_egg_car() -> void:
	var scn := load(EGG_GLB) as PackedScene
	if scn == null:
		push_warning("Пасхалка: не найден " + EGG_GLB)
		return
	# даём физике принять коллизии карты, затем сажаем машину на землю лучом
	await get_tree().physics_frame
	var gy := EGG_POS.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(EGG_POS.x, 40.0, EGG_POS.z), Vector3(EGG_POS.x, -40.0, EGG_POS.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		gy = hit.position.y
	var root := Node3D.new()
	root.name = "AbandonedIZH"
	root.position = Vector3(EGG_POS.x, gy, EGG_POS.z)
	root.rotation_degrees.y = EGG_YAW
	add_child(root)

	# модель + снежный шейдер на каждую поверхность
	var egg := scn.instantiate() as Node3D
	egg.position.y = -EGG_SINK
	root.add_child(egg)
	var shader := Shader.new()
	shader.code = EGG_SHADER
	for n in egg.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.visibility_range_end = EGG_RANGE
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var sm := ShaderMaterial.new()
			sm.shader = shader
			if src != null:
				sm.set_shader_parameter("albedo_tex", src.albedo_texture)
			mi.set_surface_override_material(s, sm)

	# коллизия: одна коробка по габаритам кузова
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.7, 1.7, 4.2)
	cs.shape = bx
	cs.position = Vector3(0.03, 0.95 - EGG_SINK, 0.0)
	body.add_child(cs)
	root.add_child(body)

	# сугроб-«юбка» вокруг колёс и порогов (материал как у снега карты)
	var snow_mat := mat(Color(0.93, 0.96, 1.0), 0.6)
	snow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var drifts := MeshInstance3D.new()
	drifts.mesh = egg_snow_skirt()
	drifts.material_override = snow_mat
	drifts.visibility_range_end = EGG_RANGE
	root.add_child(drifts)

	# мягкая тень-контакт под машиной (в игре нет теневых карт)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.0)])
	grad.offsets = PackedFloat32Array([0.4, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_texture = gt
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.0, 5.8)
	var shade := MeshInstance3D.new()
	shade.mesh = pm
	shade.material_override = smat
	shade.position = Vector3(0.03, 0.03, 0.0)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.visibility_range_end = EGG_RANGE
	root.add_child(shade)

	# подсказка один раз, когда подошёл (машина или пешеход)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 3
	var ac := CollisionShape3D.new()
	var ash := SphereShape3D.new()
	ash.radius = EGG_HINT_R
	ac.shape = ash
	ac.position = Vector3(0, 1.0, 0)
	area.add_child(ac)
	root.add_child(area)
	area.body_entered.connect(_on_egg_near)


# Замкнутая лента-сугроб: по овалу вокруг кузова, высота и ширина плавно «гуляют».
func egg_snow_skirt() -> ArrayMesh:
	const N := 56
	const HW := 0.95
	const HL := 2.2
	var prof_d := [-0.3, 0.0, 0.3, 0.7, 1.15]
	var prof_h := [0.9, 1.0, 0.82, 0.45, 0.0]
	var r := RandomNumberGenerator.new()
	r.seed = 2715
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N:
		var a := TAU * float(i) / float(N)
		var ca := cos(a)
		var sa := sin(a)
		var x := HW * signf(ca) * sqrt(absf(ca))          # овал со скруглёнными углами
		var z := HL * signf(sa) * sqrt(absf(sa))
		var out := Vector3(pow(absf(x / HW), 3.0) * signf(x) / HW, 0.0, pow(absf(z / HL), 3.0) * signf(z) / HL).normalized()
		var h := 0.3 + 0.1 * sin(3.0 * a + 1.0) + 0.06 * sin(7.0 * a + 2.0)
		var w := 1.0 + 0.25 * sin(5.0 * a) + 0.15 * sin(11.0 * a + 1.0)
		for j in prof_d.size():
			var d: float = prof_d[j]
			var y: float = h * prof_h[j] + r.randf_range(-0.012, 0.012)
			if j == prof_d.size() - 1:
				y = -0.02
			st.add_vertex(Vector3(0.03 + x, y, z) + out * (d * w if d > 0.0 else d))
	for i in N:
		var i2 := (i + 1) % N
		for j in prof_d.size() - 1:
			var p0 := i * prof_d.size() + j
			var p1 := p0 + 1
			var p2 := i2 * prof_d.size() + j
			var p3 := p2 + 1
			st.add_index(p0)
			st.add_index(p2)
			st.add_index(p1)
			st.add_index(p1)
			st.add_index(p2)
			st.add_index(p3)
	st.generate_normals()
	return st.commit()


func _on_egg_near(body: Node3D) -> void:
	if egg_seen:
		return
	if body == car or body == player:
		egg_seen = true
		flash("Брошенный ИЖ-2715 «Пирожок». Стоит здесь с прошлой зимы", 4.5)


func build_terrain() -> void:
	var n: int = int(MAP_SIZE / STEP)
	var half := MAP_SIZE * 0.5
	var hs := PackedFloat32Array()
	hs.resize((n + 1) * (n + 1))
	for j in n + 1:
		for i in n + 1:
			hs[j * (n + 1) + i] = height_at(-half + i * STEP, -half + j * STEP)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n:
		for i in n:
			_vert(st, hs, n, i, j)
			_vert(st, hs, n, i + 1, j)
			_vert(st, hs, n, i, j + 1)
			_vert(st, hs, n, i + 1, j)
			_vert(st, hs, n, i + 1, j + 1)
			_vert(st, hs, n, i, j + 1)
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	var body := StaticBody3D.new()
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)


func _vert(st: SurfaceTool, hs: PackedFloat32Array, n: int, i: int, j: int) -> void:
	var half := MAP_SIZE * 0.5
	var x := -half + i * STEP
	var z := -half + j * STEP
	var w := n + 1
	var h := hs[j * w + i]
	var hl := hs[j * w + maxi(i - 1, 0)]
	var hr := hs[j * w + mini(i + 1, n)]
	var hd := hs[maxi(j - 1, 0) * w + i]
	var hu := hs[mini(j + 1, n) * w + i]
	var nrm := Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()
	var slope := 1.0 - nrm.y
	var c := Color(0.27, 0.46, 0.2).lerp(Color(0.45, 0.33, 0.2), smoothstep(0.08, 0.3, slope))
	if h > 14.0:
		c = c.lerp(Color(0.5, 0.5, 0.5), smoothstep(14.0, 28.0, h))
	if Vector2(x, z).length() >= VILLAGE_R and noise.get_noise_2d(x * 3.0 + 300.0, z * 3.0) > 0.35:
		c = Color(0.25, 0.17, 0.1)  # грязь
	if Vector2(x, z).length() < VILLAGE_R:
		c = c.lerp(Color(0.4, 0.55, 0.25), 0.5)
	st.set_normal(nrm)
	st.set_color(c)
	st.add_vertex(Vector3(x, h, z))


func build_trees() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.28
	trunk.height = 2.5
	trunk.material = mat(Color(0.35, 0.22, 0.1))
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.8
	crown.height = 4.5
	crown.material = mat(Color(0.12, 0.35, 0.15))
	var pts: Array[Vector3] = []
	while pts.size() < 200:
		var x := rng.randf_range(-115.0, 115.0)
		var z := rng.randf_range(-115.0, 115.0)
		if Vector2(x, z).length() < VILLAGE_R + 5.0:
			continue
		pts.append(Vector3(x, height_at(x, z), z))
	var mm_t := MultiMesh.new()
	mm_t.transform_format = MultiMesh.TRANSFORM_3D
	mm_t.mesh = trunk
	mm_t.instance_count = pts.size()
	var mm_c := MultiMesh.new()
	mm_c.transform_format = MultiMesh.TRANSFORM_3D
	mm_c.mesh = crown
	mm_c.instance_count = pts.size()
	var body := StaticBody3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.35
	shape.height = 2.5
	for i in pts.size():
		var s := rng.randf_range(0.8, 1.4)
		mm_t.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), pts[i] + Vector3(0, 1.25 * s, 0)))
		mm_c.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), pts[i] + Vector3(0, (2.5 + 2.25) * s - 0.3, 0)))
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = pts[i] + Vector3(0, 1.25, 0)
		body.add_child(cs)
	var a := MultiMeshInstance3D.new()
	a.multimesh = mm_t
	add_child(a)
	var b := MultiMeshInstance3D.new()
	b.multimesh = mm_c
	add_child(b)
	add_child(body)


# ---------------------------------------------------------------- техника

func make_wheel(parent: Node, pos: Vector3, traction: bool, steering: bool, visual: Node3D = null, radius: float = WHEEL_R) -> VehicleWheel3D:
	var w := VehicleWheel3D.new()
	w.position = pos
	w.wheel_radius = radius
	w.wheel_rest_length = 0.15
	w.suspension_travel = 0.3
	w.suspension_stiffness = 46.0
	w.suspension_max_force = 11000.0
	w.damping_compression = 0.92
	w.damping_relaxation = 1.05
	w.wheel_roll_influence = 0.02          # меньше «заваливает» кузов в поворотах
	w.wheel_friction_slip = 2.0 if steering else 2.2   # задняя ось держит чуть лучше передней — машина устойчива
	w.use_as_traction = traction
	w.use_as_steering = steering
	if visual != null:
		if visual.get_parent():
			visual.get_parent().remove_child(visual)
		visual.owner = null
		visual.transform = Transform3D.IDENTITY
		w.add_child(visual)
	else:
		var tire := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = WHEEL_R
		cm.bottom_radius = WHEEL_R
		cm.height = 0.22
		tire.mesh = cm
		tire.material_override = mat(Color(0.05, 0.05, 0.05))
		tire.rotation_degrees = Vector3(0, 0, 90)
		w.add_child(tire)
		var rim := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.22
		rm.bottom_radius = 0.22
		rm.height = 0.235
		rim.mesh = rm
		rim.material_override = mat(Color(0.75, 0.76, 0.78), 0.4)
		rim.rotation_degrees = Vector3(0, 0, 90)
		w.add_child(rim)
		box(w, Vector3(0.25, 0.3, 0.06), Vector3.ZERO, Color(0.25, 0.25, 0.27))
	parent.add_child(w)
	return w


func part(parent: Node, size: Vector3, pos: Vector3, c: Color, rot := Vector3.ZERO, two_sided := false, alpha := 1.0, emit := false) -> MeshInstance3D:
	var mi := box(parent, size, pos, c)
	mi.rotation_degrees = rot
	var m := mi.material_override as StandardMaterial3D
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = alpha
	if emit:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.6
	return mi


const C_SILVER := Color(0.72, 0.73, 0.76)
const C_BLACK := Color(0.08, 0.08, 0.09)
const C_GLASS := Color(0.12, 0.18, 0.22)
const C_DARK := Color(0.14, 0.14, 0.15)
const C_BEIGE := Color(0.62, 0.6, 0.58)
const C_PLAID := Color(0.45, 0.4, 0.46)

# открывающиеся элементы, свет
var doors := {}
var door_open := {"fl": false, "fr": false, "rl": false, "rr": false}
var hood_node: Node3D
var trunk_node: Node3D
var hood_open := false
var trunk_open := false
var lights_on := false
var night := false
var head_mats := []
var tail_mats := []
var spots := []
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var env_res: Environment


func lamp(parent: Node, size: Vector3, pos: Vector3, c: Color, store: Array) -> void:
	var mi := part(parent, size, pos, c)
	store.append(mi.material_override)


func make_door(key: String, sx: float, hz: float, length: float) -> void:
	var pv := Node3D.new()
	pv.position = Vector3(sx * 0.85, 0.0, hz)
	car.add_child(pv)
	var c := length * 0.5
	part(pv, Vector3(0.07, 0.5, length), Vector3(0, 0.68, c), C_SILVER)                      # панель
	part(pv, Vector3(0.08, 0.08, length), Vector3(0, 0.46, c), C_BLACK)                      # молдинг
	part(pv, Vector3(0.03, 0.42, length - 0.06), Vector3(-sx * 0.04, 0.68, c), C_DARK)       # обшивка
	part(pv, Vector3(0.12, 0.05, 0.28), Vector3(-sx * 0.08, 0.95, c), C_DARK)                # подлокотник
	part(pv, Vector3(0.04, 0.47, length - 0.08), Vector3(0, 1.165, c), C_GLASS, Vector3.ZERO, false, 0.35)
	part(pv, Vector3(0.06, 0.05, length), Vector3(0, 1.42, c), C_BLACK)                      # верх рамки
	part(pv, Vector3(0.06, 0.47, 0.04), Vector3(0, 1.165, 0.02), C_BLACK)
	part(pv, Vector3(0.06, 0.47, 0.04), Vector3(0, 1.165, length - 0.02), C_BLACK)
	part(pv, Vector3(0.05, 0.04, 0.16), Vector3(sx * 0.05, 0.9, length - 0.15), C_BLACK)     # ручка
	if key.begins_with("f"):
		part(pv, Vector3(0.14, 0.1, 0.1), Vector3(sx * 0.1, 1.02, 0.12), C_BLACK)            # зеркало
	doors[key] = pv


# ---------------- звук двигателя (два зацикленных сэмпла, смешиваются по оборотам)
var eng_lp: AudioEffectLowPassFilter
var snd := {}            # "passat"/"van" -> параметры и проигрыватели двигателя
var sound_on := true


func make_engine_players(low_path: String, high_path: String) -> Array:
	var out: Array = []
	for path in [low_path, high_path]:
		var st := load(path) as AudioStreamWAV
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		st.loop_end = st.data.size() / 2
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "Engine"
		p.volume_db = -80.0
		add_child(p)
		p.play()
		out.append(p)
	return out


func setup_engine_audio() -> void:
	var bi := AudioServer.get_bus_index("Engine")
	if bi < 0:
		AudioServer.add_bus()
		bi = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, "Engine")
		AudioServer.set_bus_send(bi, "Master")
		AudioServer.add_bus_effect(bi, AudioEffectLowPassFilter.new())
	eng_lp = AudioServer.get_bus_effect(bi, 0) as AudioEffectLowPassFilter
	eng_lp.cutoff_hz = 8000.0
	var pp := make_engine_players("res://engine_low.wav", "res://engine_high.wav")
	snd["passat"] = {"low": pp[0], "high": pp[1], "vol": 0.0, "lref": 1500.0, "href": 4500.0, "t0": 2200.0, "t1": 4200.0, "gl": 0.9, "gh": 0.8, "idle": 900.0}
	if van != null:
		# дизель Ducato: свои сэмплы (ровный бензиновый тон Пассата здесь не подходит)
		var vp := make_engine_players("res://engine_diesel_low.wav", "res://engine_diesel_high.wav")
		snd["van"] = {"low": vp[0], "high": vp[1], "vol": 0.0, "lref": 1400.0, "href": 3600.0, "t0": 1800.0, "t1": 3000.0, "gl": 1.6, "gh": 1.0, "idle": 800.0, "rough": 0.014}


func update_engine_sound(delta: float) -> void:
	if not snd.has("passat"):
		return
	for key in snd:
		var s: Dictionary = snd[key]
		var v: VehicleBody3D = passat if key == "passat" else van
		var active := v == car
		var running := false
		var r := float(s["idle"])
		var load_f := 0.55
		if active:
			running = sound_on and (engine_on or starter_t > 0.0)
			r = rpm
			load_f = 0.55 + 0.45 * (gas_v if not on_foot else 0.0)
		else:
			var st: Dictionary = veh_state.get(v, {})
			running = sound_on and bool(st.get("engine", false))
		var near := 1.0
		if (on_foot or not active) and cam:
			near = pow(clampf(1.0 - cam.global_position.distance_to(v.global_position) / 30.0, 0.0, 1.0), 2.0)
		s["vol"] = move_toward(float(s["vol"]), (1.0 if running else 0.0) * near, 3.0 * delta)
		r = clampf(r, 300.0, 7000.0)
		var t := smoothstep(float(s["t0"]), float(s["t1"]), r)
		var lo: AudioStreamPlayer = s["low"]
		var hi: AudioStreamPlayer = s["high"]
		# грубый дизель: обороты и громкость «плавают» (неравномерная работа цилиндров), сильнее всего на холостых
		var wob := 1.0
		var vwob := 1.0
		var rough := float(s.get("rough", 0.0))
		if rough > 0.0:
			var tt := Time.get_ticks_msec() * 0.001
			var idle_k := 1.0 - smoothstep(1100.0, 2600.0, r)
			wob = 1.0 + rough * (0.45 + 0.55 * idle_k) * (0.5 * sin(tt * 37.0) + 0.35 * sin(tt * 23.0 + 1.3) + 0.3 * sin(tt * 11.0 + 0.4))
			vwob = 1.0 + rough * 8.0 * idle_k * (0.5 * sin(tt * 9.0) + 0.5 * sin(tt * 17.3 + 2.0))
		lo.pitch_scale = clampf(r / float(s["lref"]), 0.25, 2.2) * wob
		hi.pitch_scale = clampf(r / float(s["href"]), 0.25, 2.0) * wob
		var vl := (1.0 - t) * load_f * float(s["vol"]) * float(s["gl"]) * vwob
		var vh := t * load_f * float(s["vol"]) * float(s["gh"]) * vwob
		lo.volume_db = linear_to_db(maxf(vl, 0.00001))
		hi.volume_db = linear_to_db(maxf(vh, 0.00001))
	var cab_cut := 4600.0 if car == van else 2600.0
	var target_cut := cab_cut if (cockpit and not on_foot) else 8000.0
	eng_lp.cutoff_hz = lerpf(eng_lp.cutoff_hz, target_cut, clampf(8.0 * delta, 0.0, 1.0))



# ---------------------------------------------------------------- магнитола
# В Passat и Ducato стоят магнитолы. Играют mp3, ogg и wav из папки, которую выбирают в Настройки → Музыка.
# Управление: навести прицел на магнитолу и нажать «Действие» (откроется панель), кнопка «Радио» в «Ещё»
# или клавиши: O вкл/выкл, . и , следующая/предыдущая песня, + и − громкость, U панель.
var music_lib
var radios := {}                 # машина -> radio.gd
var radio_hw := {}               # машина -> экран и подсветка магнитолы в салоне
var radio_pad: RadioPad
var radio_open := false
var radio_save_t := 0.0
var radio_shelf_a: AudioEffectLowShelfFilter
var radio_shelf_b: AudioEffectLowShelfFilter
var radio_lp: AudioEffectLowPassFilter
const RADIO_FONT := "res://fonts/PTSans-Bold.ttf"


func setup_radio() -> void:
	music_lib = MusicLib.new()
	# отдельная шина: бас (две полки на низах), фильтр «в салоне / снаружи» и ограничитель, чтобы не хрипело
	var bi := AudioServer.get_bus_index("Radio")
	if bi < 0:
		AudioServer.add_bus()
		bi = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, "Radio")
		AudioServer.set_bus_send(bi, "Master")
		var sa := AudioEffectLowShelfFilter.new()
		sa.cutoff_hz = 170.0
		AudioServer.add_bus_effect(bi, sa)
		var sb := AudioEffectLowShelfFilter.new()
		sb.cutoff_hz = 70.0
		AudioServer.add_bus_effect(bi, sb)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 16000.0
		AudioServer.add_bus_effect(bi, lp)
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -0.5
		lim.threshold_db = -4.0
		AudioServer.add_bus_effect(bi, lim)
	radio_shelf_a = AudioServer.get_bus_effect(bi, 0) as AudioEffectLowShelfFilter
	radio_shelf_b = AudioServer.get_bus_effect(bi, 1) as AudioEffectLowShelfFilter
	radio_lp = AudioServer.get_bus_effect(bi, 2) as AudioEffectLowPassFilter
	var vehs: Array = [passat]
	if van != null:
		vehs.append(van)
	for v: VehicleBody3D in vehs:
		var r := RadioUnit.new()
		r.lib = music_lib
		r.cfg = cfg
		r.veh = v
		add_child(r)
		radios[v] = r
	build_radio_hw()
	radio_pad = RadioPad.new()
	radio_pad.visible = false
	radio_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hud := hud_layer()
	hud.add_child(radio_pad)
	hud.move_child(radio_pad, fade_rect.get_index())     # панель под затемнением при посадке


func update_radio_bus() -> void:
	if radio_shelf_a == null:
		return
	radio_shelf_a.gain = 1.0 + 1.6 * cfg.bass
	radio_shelf_b.gain = 1.0 + 1.4 * cfg.bass


func radio_label(parent: Node3D, pos: Vector3, px: int, em: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.font = load(RADIO_FONT) as Font
	l.font_size = px
	l.pixel_size = em / float(px)
	l.modulate = col
	l.shaded = false
	l.double_sided = false
	l.outline_size = 0
	l.position = pos
	parent.add_child(l)
	return l


# Железо магнитол: у Passat новая панель в центре торпедо, у Ducato оживляем экран той, что уже есть в модели
func build_radio_hw() -> void:
	var amber := Color(1.0, 0.62, 0.15)
	var blue := Color(0.45, 0.85, 1.0)
	# Passat: магнитола стоит на месте старой магнитолы в центре торпедо (x≈0.01, y≈0.84) и закрывает её
	var rn := Node3D.new()
	rn.position = Vector3(0.01, 0.842, -0.59)
	car_model.add_child(rn)
	box(rn, Vector3(0.23, 0.095, 0.10), Vector3.ZERO, Color(0.06, 0.06, 0.07))
	var back := box(rn, Vector3(0.092, 0.04, 0.002), Vector3(-0.045, 0.012, 0.0505), Color(0.02, 0.03, 0.04))
	box(rn, Vector3(0.09, 0.005, 0.002), Vector3(-0.045, -0.0165, 0.0502), Color(0.0, 0.0, 0.0))
	for sx in [-0.093, 0.093]:
		var kn := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.013
		cm.bottom_radius = 0.014
		cm.height = 0.014
		kn.mesh = cm
		kn.material_override = mat(Color(0.55, 0.56, 0.6), 0.35)
		kn.rotation_degrees = Vector3(90, 0, 0)
		kn.position = Vector3(sx, 0.0, 0.056)
		rn.add_child(kn)
	for k in 6:
		box(rn, Vector3(0.02, 0.011, 0.004), Vector3(-0.065 + k * 0.026, -0.033, 0.052), Color(0.2, 0.2, 0.22))
	radio_hw[passat] = {"title": radio_label(rn, Vector3(-0.045, 0.0215, 0.0518), 40, 0.0145, amber),
		"info": radio_label(rn, Vector3(-0.045, 0.0015, 0.0518), 28, 0.0095, amber),
		"back": back, "n": 11, "lt": "", "li": "", "lit": false, "lit_col": Color(0.16, 0.07, 0.0), "lit_back": Color(0.05, 0.03, 0.0)}
	var t := add_target(rn, Vector3(0.0, 0.0, 0.05), 0.12, "radio", "passat", "seat")
	t["veh"] = passat
	if van == null:
		return
	# Ducato: экран на готовой панели (левая часть магнитолы с надписью FM 98.0 в текстуре закрываем своим)
	var vr := Node3D.new()
	vr.position = Vector3(-0.1331, 1.2885, -1.062)
	van_model.add_child(vr)
	var vback := box(vr, Vector3(0.0763, 0.0282, 0.0008), Vector3.ZERO, Color(0.02, 0.03, 0.04))
	radio_hw[van] = {"title": radio_label(vr, Vector3(0.0, 0.0055, 0.0012), 40, 0.0105, blue),
		"info": radio_label(vr, Vector3(0.0, -0.0072, 0.0012), 28, 0.0072, blue),
		"back": vback, "n": 12, "lt": "", "li": "", "lit": false, "lit_col": Color(0.03, 0.12, 0.25), "lit_back": Color(0.01, 0.04, 0.09)}
	var vt := add_target(vr, Vector3.ZERO, 0.1, "radio", "van", "seat")
	vt["veh"] = van


func update_radios(delta: float) -> void:
	if radios.is_empty() or cam == null:
		return
	var seated_here := false
	for v in radios:
		var r = radios[v]
		var mine: bool = (v == car) and not on_foot
		if mine:
			r.near = 1.0
		else:
			r.near = pow(clampf(1.0 - cam.global_position.distance_to((v as Node3D).global_position) / 24.0, 0.0, 1.0), 2.0)
		# маленький экран на панели
		var hw: Dictionary = radio_hw.get(v, {})
		if not hw.is_empty():
			var ln: Array = r.display_lines(int(hw["n"]))
			if ln[0] != hw["lt"]:
				hw["lt"] = ln[0]
				(hw["title"] as Label3D).text = ln[0]
			if ln[1] != hw["li"]:
				hw["li"] = ln[1]
				(hw["info"] as Label3D).text = ln[1]
			if bool(r.on) != bool(hw["lit"]):
				hw["lit"] = r.on
				var bm := (hw["back"] as MeshInstance3D).material_override as StandardMaterial3D
				bm.albedo_color = hw["lit_back"] if r.on else Color(0.02, 0.03, 0.04)
				bm.emission_enabled = r.on
				bm.emission = hw["lit_col"]
				bm.emission_energy_multiplier = 0.55
		if mine:
			seated_here = true
	# в салоне музыка чистая, снаружи через кузов звучит глуше
	var cut := 16000.0
	if on_foot:
		cut = 2200.0
	elif not cockpit:
		cut = 5000.0
	radio_lp.cutoff_hz = lerpf(radio_lp.cutoff_hz, cut, clampf(6.0 * delta, 0.0, 1.0))
	# окно управления
	if radio_open and (on_foot or not seated_here):
		radio_open = false
	radio_pad.visible = radio_open
	if radio_open:
		var cr = radios[car]
		var tt := ""
		var ii := ""
		if not cr.on:
			tt = "Магнитола выключена"
			ii = "Нажми кнопку питания"
		elif cr.count() == 0:
			tt = "Нет музыки"
			ii = "Настройки → Музыка → Выбрать папку"
		elif cr.failed:
			tt = "Файл не открылся"
			ii = "Нажми «следующая песня»"
		else:
			tt = cr.title()
			ii = "Песня %d из %d   •   %s / %s" % [cr.idx + 1, cr.count(), cr.time_text(), cr.length_text()]
		radio_pad.set_state(tt, ii, cr.on, cfg.radio_vol, car == van)
		radio_pad.position = Vector2(hud_size.x * 0.5 - radio_pad.size.x * 0.5, 100.0)
	# громкость сохраняем не на каждый кадр перетаскивания, а когда палец остановился
	if radio_save_t > 0.0:
		radio_save_t -= delta
		if radio_save_t <= 0.0:
			cfg.save_file()


func radio_set_vol(v: float) -> void:
	var nv := clampf(snappedf(v, 0.05), 0.0, 1.0)
	if is_equal_approx(nv, cfg.radio_vol):
		return
	cfg.radio_vol = nv
	radio_save_t = 0.6
	var r = radios.get(car)
	if r != null:
		r.bump_volume()


func radio_action(act: String) -> void:
	var r = radios.get(car)
	if r == null or on_foot:
		return
	match act:
		"toggle":
			radio_open = not radio_open
		"power":
			r.set_power(not r.on)
			if r.on and r.count() == 0:
				flash("В папке нет музыки. Выбери её в Настройки → Музыка", 3.2)
			elif not radio_open:
				flash("Магнитола включена" if r.on else "Магнитола выключена", 1.4)
		"next", "prev":
			if not r.on:
				flash("Сначала включи магнитолу (O)", 1.6)
				return
			if act == "next":
				r.next()
			else:
				r.prev()
			if not radio_open and r.count() > 0:
				flash("Играет: " + r.title(), 2.6)
		"vol_up":
			radio_set_vol(cfg.radio_vol + 0.05)
		"vol_dn":
			radio_set_vol(cfg.radio_vol - 0.05)


# Нажатие по панели магнитолы. Возвращает, чем «занят» палец (для перетаскивания громкости)
func radio_tap(p: Vector2) -> String:
	var local := p - radio_pad.get_global_rect().position
	var id := radio_pad.hit(local)
	match id:
		"close":
			radio_open = false
		"power":
			radio_action("power")
		"prev":
			radio_action("prev")
		"next":
			radio_action("next")
		"vol_dn":
			radio_action("vol_dn")
		"vol_up":
			radio_action("vol_up")
		"bar":
			radio_set_vol(radio_pad.bar_value(local))
			radio_pad.poke(id)
			return "radiovol"
	if id != "":
		radio_pad.poke(id)
	return "radio_ui"


# ---------------------------------------------------------------- магазин, клуб и школа (еда за деньги)
# Три здания стоят у главной дороги и на школьной улице. Подойди к окошку, наведи прицел и нажми «Действие».
# Работают по часам: магазин 8–21, школьная столовая 8–15, буфет в клубе 16–23. Деньги и сытость сохраняются.
const PLACE_DEFS := [
	{"id": "shop", "name": "Магазин", "sign": "МАГАЗИН", "pos": Vector2(7.2, -118.0), "yaw": -90.0, "w": 6.0, "d": 3.6, "h": 3.1,
		"wall": Color(0.86, 0.82, 0.66), "roof": Color(0.3, 0.3, 0.33), "board": Color(0.12, 0.45, 0.25),
		"open": 8.0, "close": 21.0, "seller": "Тётя Люда", "win_x": 1.0, "door_x": -1.9, "hi": "Здравствуйте! Что вам взвесить?"},
	{"id": "club", "name": "Клуб", "sign": "КЛУБ", "pos": Vector2(-8.9, -148.0), "yaw": 90.0, "w": 12.0, "d": 7.0, "h": 4.4,
		"wall": Color(0.82, 0.62, 0.5), "roof": Color(0.3, 0.3, 0.33), "board": Color(0.7, 0.18, 0.2),
		"open": 16.0, "close": 23.0, "seller": "Валя за буфетом", "win_x": 3.8, "door_x": -1.5, "hi": "Проходи, голубчик! Что будешь?"},
	{"id": "school", "name": "Школа", "sign": "ШКОЛА", "pos": Vector2(-112.2, -202.7), "yaw": 0.0, "w": 22.0, "d": 9.0, "h": 7.2,
		"wall": Color(0.9, 0.84, 0.62), "roof": Color(0.3, 0.3, 0.33), "board": Color(0.15, 0.3, 0.6),
		"open": 8.0, "close": 15.0, "seller": "Повариха Нина", "win_x": -7.0, "door_x": 3.0, "hi": "Садись, не стесняйся, горяченькое!"},
]
# название, описание, цена ₽, сытость, (необязательно) вид: food по умолчанию, beer — выпить, cigs — пачка в карман
const PLACE_MENUS := {
	"shop": [["Пирожок с картошкой", "Тёплый, из пекарни", 35, 12], ["Хлеб «Дарницкий»", "Буханка", 38, 14],
		["Сырок глазированный", "Со сгущёнкой", 28, 8], ["Молоко 1 литр", "Деревенское", 75, 12],
		["Колбаса варёная", "200 граммов", 120, 22], ["Лапша быстрая", "Залить кипятком", 30, 15],
		["Сигареты King Size", "Пачка, 20 штук", 70, 0, "cigs"], ["Пиво светлое", "Бутылка 0,33 л, холодное", 50, 2, "beer"]],
	"club": [["Пельмени со сметаной", "Порция", 110, 28], ["Бутерброд с сыром", "Два ломтя", 50, 12],
		["Блины со сметаной", "Три штуки", 70, 20], ["Шашлык", "Шпажка с луком", 180, 35],
		["Чай с лимоном", "Горячий", 20, 3], ["Пирожное «Картошка»", "Сладкое", 45, 9]],
	"school": [["Борщ", "С хлебом", 60, 25], ["Котлета с пюре", "Горячее", 90, 30],
		["Каша манная", "С маслом", 40, 18], ["Комплексный обед", "Борщ, котлета, компот", 150, 55],
		["Булочка с маком", "Свежая", 30, 10], ["Компот из сухофруктов", "Стакан", 25, 4]],
}
var places := {}                 # id -> здание и его состояние
var money := 400
var satiety := 70.0
var cig_count := 0               # сигарет в кармане (пачка = 20 штук)
var smoker                       # курение от первого лица (smoking.gd)
var paid_day := -1
var shop_open := false
var shop_id := ""
var shop_line := ""
var shop_pad: ShopPad
var status_pad: StatusPad
var eco_save_t := 20.0
var hunger_warn := 100.0


func setup_places() -> void:
	money = cfg.money
	satiety = cfg.satiety
	cig_count = cfg.cigs
	build_places()
	shop_pad = ShopPad.new()
	shop_pad.visible = false
	shop_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_pad = StatusPad.new()
	status_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hud := hud_layer()
	hud.add_child(status_pad)
	hud.add_child(shop_pad)
	hud.move_child(status_pad, fade_rect.get_index())
	hud.move_child(shop_pad, fade_rect.get_index())


func place_label(parent: Node3D, text: String, pos: Vector3, px: int, em: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.font = load(RADIO_FONT) as Font
	l.font_size = px
	l.pixel_size = em / float(px)
	l.text = text
	l.modulate = col
	l.shaded = false
	l.double_sided = false
	l.outline_size = 0
	l.position = pos
	parent.add_child(l)
	return l


func build_places() -> void:
	var vb := {}
	var body := StaticBody3D.new()
	body.name = "PlacesBody"
	add_child(body)
	var prng := RandomNumberGenerator.new()
	prng.seed = 77
	for def: Dictionary in PLACE_DEFS:
		build_place(def, vb, body, prng)
	flush(vb, self)


func build_place(def: Dictionary, vb: Dictionary, body: StaticBody3D, prng: RandomNumberGenerator) -> void:
	var pid: String = def["id"]
	var w: float = def["w"]
	var d: float = def["d"]
	var h: float = def["h"]
	var wx: float = def["win_x"]
	var pos2: Vector2 = def["pos"]
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(def["yaw"]))), Vector3(pos2.x, 0.0, pos2.y))
	var wall := cmat(def["wall"])
	var white := cmat(Color(0.93, 0.93, 0.9))
	var boardm := cmat(def["board"])
	var pwin := mat(Color(0.55, 0.72, 0.85), 0.25)      # окна: светятся, только когда открыто
	var t := 0.25
	var ww := 1.9
	var sill := 1.05
	var wtop := 2.25
	var fz := d * 0.5 - t * 0.5
	# коробка: пол, задняя и боковые стены
	bx(vb, cmat(Color(0.42, 0.4, 0.38)), xf, Vector3(0, 0.06, 0), Vector3(w + 0.3, 0.12, d + 0.3))
	bx(vb, wall, xf, Vector3(0, h * 0.5, -d * 0.5 + t * 0.5), Vector3(w, h, t))
	for sx in [-1.0, 1.0]:
		bx(vb, wall, xf, Vector3(sx * (w * 0.5 - t * 0.5), h * 0.5, 0), Vector3(t, h, d))
	# фасад с окошком выдачи
	var xl := -w * 0.5
	var xr := w * 0.5
	var wl := wx - ww * 0.5
	var wr := wx + ww * 0.5
	bx(vb, wall, xf, Vector3((xl + wl) * 0.5, h * 0.5, fz), Vector3(wl - xl, h, t))
	bx(vb, wall, xf, Vector3((wr + xr) * 0.5, h * 0.5, fz), Vector3(xr - wr, h, t))
	bx(vb, wall, xf, Vector3(wx, sill * 0.5, fz), Vector3(ww, sill, t))
	bx(vb, wall, xf, Vector3(wx, (wtop + h) * 0.5, fz), Vector3(ww, h - wtop, t))
	# рама окошка, прилавок и козырёк
	var wood := cmat(Color(0.48, 0.33, 0.2))
	bx(vb, white, xf, Vector3(wx, sill + 0.03, d * 0.5 + 0.02), Vector3(ww + 0.3, 0.08, 0.5))
	bx(vb, white, xf, Vector3(wx, wtop + 0.03, d * 0.5 + 0.02), Vector3(ww + 0.3, 0.08, 0.2))
	for sx in [-1.0, 1.0]:
		bx(vb, white, xf, Vector3(wx + sx * (ww * 0.5 + 0.06), (sill + wtop) * 0.5, d * 0.5 + 0.02), Vector3(0.12, wtop - sill, 0.2))
	bx(vb, boardm, xf, Vector3(wx, wtop + 0.45, d * 0.5 + 0.62), Vector3(ww + 1.0, 0.07, 1.25), Vector3(14, 0, 0))
	bx(vb, wood, xf, Vector3(wx, sill + 0.09, d * 0.5 + 0.28), Vector3(ww + 0.1, 0.05, 0.55))
	# внутри: потолок, полки с товарами
	bx(vb, cmat(Color(0.9, 0.88, 0.8)), xf, Vector3(0, h - 0.06, 0), Vector3(w - 2.0 * t, 0.1, d - 2.0 * t))
	var gcols := [Color(0.8, 0.2, 0.2), Color(0.9, 0.75, 0.2), Color(0.2, 0.5, 0.8), Color(0.3, 0.65, 0.35), Color(0.95, 0.95, 0.9), Color(0.7, 0.4, 0.2)]
	var shelf_w := minf(w - 1.0, 5.0)
	var shelf_x := wx
	for lvl in 3:
		var sy := 0.9 + lvl * 0.65
		bx(vb, wood, xf, Vector3(shelf_x, sy, -d * 0.5 + t + 0.22), Vector3(shelf_w, 0.05, 0.42))
		var n := int(shelf_w / 0.3)
		for k in n:
			var gc: Color = gcols[prng.randi() % gcols.size()]
			bx(vb, cmat(gc), xf, Vector3(shelf_x - shelf_w * 0.5 + 0.2 + k * (shelf_w - 0.4) / maxf(1.0, n - 1.0), sy + 0.15, -d * 0.5 + t + 0.22), Vector3(0.16, 0.26, 0.16))
	# вывеска: ложный фасад над крышей
	var bw := minf(w - 0.4, 4.6) if pid != "school" else 6.0
	var bh := 0.9 if pid != "school" else 1.3
	bx(vb, boardm, xf, Vector3(0, h + bh * 0.5 + 0.2, d * 0.5 - 0.15), Vector3(bw, bh, 0.14))
	bx(vb, white, xf, Vector3(0, h + 0.1, d * 0.5 - 0.15), Vector3(bw + 0.3, 0.18, 0.2))
	# плоская крыша со снегом
	bx(vb, cmat(def["roof"]), xf, Vector3(0, h + 0.1, 0), Vector3(w + 0.5, 0.2, d + 0.5))
	bx(vb, cmat(Color(0.96, 0.97, 1.0)), xf, Vector3(0, h + 0.34, 0), Vector3(w + 0.3, 0.28, d + 0.3))
	# окна и вход
	var fw := 1.5
	var door_x: float = def["door_x"]
	var rows: Array = [2.0] if h < 5.0 else [2.0, 5.0]
	var cols_n := int(w / 3.0)
	for r in rows:
		for k in cols_n:
			var cx := -w * 0.5 + (k + 0.5) * (w / cols_n)
			if r < 3.0 and (absf(cx - wx) < ww * 0.5 + 1.0 or absf(cx - door_x) < 1.6):
				continue
			if pid == "shop":
				continue
			bx(vb, white, xf, Vector3(cx, r, d * 0.5 + 0.02), Vector3(fw + 0.2, 1.3, 0.08))
			bx(vb, pwin, xf, Vector3(cx, r, d * 0.5 + 0.07), Vector3(fw - 0.1, 1.1, 0.05))
	bx(vb, cmat(Color(0.32, 0.2, 0.12)), xf, Vector3(door_x, 1.05, d * 0.5 + 0.04), Vector3(1.1 if pid == "shop" else 1.8, 2.1, 0.1))
	bx(vb, cmat(Color(0.85, 0.78, 0.4)), xf, Vector3(door_x + 0.35, 1.05, d * 0.5 + 0.12), Vector3(0.06, 0.06, 0.08))
	bx(vb, cmat(Color(0.55, 0.55, 0.55)), xf, Vector3(door_x, 0.09, d * 0.5 + 0.55), Vector3(2.0, 0.12, 1.0))
	if pid != "shop":
		bx(vb, boardm, xf, Vector3(door_x, 2.4, d * 0.5 + 0.7), Vector3(2.6, 0.08, 1.3), Vector3(10, 0, 0))
		for sx in [-1.0, 1.0]:
			bx(vb, white, xf, Vector3(door_x + sx * 1.2, 1.2, d * 0.5 + 1.2), Vector3(0.14, 2.4, 0.14))
	# коллизия и подпись окна
	add_box_col(body, xf, Vector3(0, h * 0.5, 0), Vector3(w, h, d))
	var root := Node3D.new()
	root.transform = xf
	add_child(root)
	var title := place_label(root, def["sign"], Vector3(0, h + bh * 0.5 + 0.2, d * 0.5 - 0.07), 100, 0.62 if pid != "school" else 0.95, Color(1, 1, 1))
	var tab := place_label(root, "", Vector3(wx + ww * 0.5 + 0.8, 1.75, d * 0.5 + 0.05), 40, 0.19, Color(0.4, 1.0, 0.5))
	tab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if pid == "school":
		place_label(root, "СТОЛОВАЯ", Vector3(wx, 0.5, d * 0.5 + 0.03), 60, 0.3, Color(0.15, 0.2, 0.4))
	elif pid == "club":
		place_label(root, "БУФЕТ", Vector3(wx, 0.5, d * 0.5 + 0.03), 60, 0.3, Color(0.3, 0.1, 0.1))
		place_label(root, "АФИША\nСуббота 20:00\nДИСКОТЕКА", Vector3(-4.6, 2.0, d * 0.5 + 0.1), 40, 0.17, Color(0.1, 0.1, 0.1)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bx(vb, cmat(Color(0.95, 0.9, 0.6)), xf, Vector3(-4.6, 2.0, d * 0.5 + 0.04), Vector3(1.2, 0.95, 0.04))
	else:
		place_label(root, "ПРОДУКТЫ", Vector3(wx, 0.5, d * 0.5 + 0.03), 60, 0.3, Color(0.1, 0.3, 0.15))
	# продавец за прилавком
	var seller := build_person(Color(0.95, 0.95, 0.95), Color(0.2, 0.2, 0.3), Color(0.9, 0.72, 0.6), Color(0.9, 0.9, 0.9), true)
	var sn: Node3D = seller["node"]
	sn.global_transform = xf * Transform3D(Basis(), Vector3(wx, 0.12, d * 0.5 - 1.1))
	# свет внутри
	var lt := OmniLight3D.new()
	lt.position = Vector3(wx, h - 0.8, d * 0.5 - 1.2)
	lt.light_color = Color(1.0, 0.85, 0.6)
	lt.omni_range = 7.0
	lt.light_energy = 1.3
	lt.visible = false
	root.add_child(lt)
	# точка взаимодействия — у окошка
	var sp := Node3D.new()
	sp.position = Vector3(wx, 1.35, d * 0.5 + 0.8)
	root.add_child(sp)
	var tg := add_target(sp, Vector3.ZERO, 1.5, "place", pid, "foot")
	tg["name"] = def["name"]
	places[pid] = {"def": def, "xf": xf, "win": pwin, "tab": tab, "light": lt, "seller": sn, "root": root, "open": null, "sign": title}


func place_open(pid: String) -> bool:
	var def: Dictionary = (places[pid] as Dictionary)["def"]
	var hh := fmod(game_time / 60.0, 24.0)
	return hh >= float(def["open"]) and hh < float(def["close"])


func hours_text(pid: String) -> String:
	var def: Dictionary = (places[pid] as Dictionary)["def"]
	return "%d:00–%d:00" % [int(def["open"]), int(def["close"])]


func place_world_pos(pid: String) -> Vector3:
	var pl: Dictionary = places[pid]
	var def: Dictionary = pl["def"]
	return (pl["xf"] as Transform3D) * Vector3(float(def["win_x"]), 0.0, float(def["d"]) * 0.5 + 0.8)


func update_places(delta: float) -> void:
	if places.is_empty():
		return
	for pid in places:
		var pl: Dictionary = places[pid]
		var op := place_open(pid)
		if pl["open"] == null or op != bool(pl["open"]):
			pl["open"] = op
			(pl["tab"] as Label3D).text = ("ОТКРЫТО\n" if op else "ЗАКРЫТО\n") + hours_text(pid)
			(pl["tab"] as Label3D).modulate = Color(0.4, 1.0, 0.5) if op else Color(1.0, 0.4, 0.35)
			(pl["seller"] as Node3D).visible = op
		var lit := op and night
		(pl["light"] as OmniLight3D).visible = lit
		var wm := pl["win"] as StandardMaterial3D
		wm.emission_enabled = op and (night or true)
		wm.emission = Color(1.0, 0.8, 0.45)
		wm.emission_energy_multiplier = 1.4 if night else 0.25
	# закрыто, пока ты далеко
	if shop_open:
		if (not on_foot) or player.global_position.distance_to(place_world_pos(shop_id)) > 5.0 or not place_open(shop_id):
			close_shop()
	# сытость убывает, зарплата приходит утром
	if not in_menu:
		satiety = maxf(0.0, satiety - 0.045 * delta)
		if satiety < 25.0 and hunger_warn >= 25.0:
			flash("Проголодался. Загляни в магазин, школьную столовую или клуб", 3.5)
		elif satiety < 8.0 and hunger_warn >= 8.0:
			flash("Живот сводит от голода!", 3.0)
		hunger_warn = satiety
		var day := int(game_time / 1440.0)
		if fmod(game_time / 60.0, 24.0) >= 8.0 and day > paid_day:
			paid_day = day
			money += 250
			flash("Утром пришла зарплата: +250 ₽", 3.0)
			save_eco()
	eco_save_t -= delta
	if eco_save_t <= 0.0:
		eco_save_t = 25.0
		save_eco()
	status_pad.set_state(money, satiety)
	if shop_open:
		shop_pad.position = hud_size * 0.5 - shop_pad.size * 0.5
		shop_pad.set_state(money, satiety)


func save_eco() -> void:
	cfg.money = money
	cfg.satiety = satiety
	cfg.cigs = cig_count
	cfg.save_file()


func open_shop(pid: String) -> void:
	if not place_open(pid):
		var def: Dictionary = (places[pid] as Dictionary)["def"]
		flash("%s закрыт. Работает с %s" % [def["name"], hours_text(pid)], 3.0)
		return
	shop_id = pid
	var def2: Dictionary = (places[pid] as Dictionary)["def"]
	shop_line = str(def2["hi"])
	shop_pad.cigs = cig_count
	shop_pad.setup(def2, PLACE_MENUS[pid], hours_text(pid))
	shop_pad.set_line(shop_line)
	shop_open = true
	shop_pad.visible = true
	shop_pad.position = hud_size * 0.5 - shop_pad.size * 0.5
	shop_pad.set_state(money, satiety)


func close_shop() -> void:
	shop_open = false
	shop_pad.visible = false


func shop_buy(i: int) -> void:
	var items: Array = PLACE_MENUS[shop_id]
	if i < 0 or i >= items.size():
		return
	var it: Array = items[i]
	var price: int = it[2]
	var gain: int = it[3]
	var kind: String = str(it[4]) if it.size() > 4 else "food"
	if money < price:
		shop_pad.set_line("Не хватает денег. Нужно ещё %d ₽" % (price - money))
		return
	if kind == "food" and satiety >= 97.0:
		shop_pad.set_line("Ты сыт, больше не лезет")
		return
	money -= price
	if kind == "cigs":
		cig_count += 20
		shop_pad.cigs = cig_count
		shop_pad.set_line("Купил пачку: %s. В кармане сигарет: %d" % [str(it[0]), cig_count])
	elif kind == "beer":
		satiety = minf(100.0, satiety + gain)
		hunger_warn = satiety
		# закрываем магазин и пьём из бутылки от первого лица (как с сигаретой); «вставляет» на глотке
		close_shop()
		if on_foot and not smoker.active:
			smoker.start_drink(night)
		else:
			smoker.drink()
	else:
		satiety = minf(100.0, satiety + gain)
		hunger_warn = satiety
		shop_pad.set_line("Съел: %s. Приятного аппетита!" % str(it[0]))
	shop_pad.poke("buy%d" % i)
	save_eco()


func shop_tap(p: Vector2) -> void:
	var id := shop_pad.hit(p - shop_pad.position)
	if id == "close" or (id == "" and not shop_pad.get_global_rect().has_point(p)):
		close_shop()
	elif id.begins_with("buy"):
		shop_buy(int(id.substr(3)))


# ---------------------------------------------------------------- параметры машины и пересадка

func apply_spec(sp: Dictionary) -> void:
	gears = sp["gears"]
	sp_final = float(sp["final"])
	sp_wr = float(sp["wr"])
	sp_idle = float(sp["idle"])
	sp_span = float(sp["span"])
	sp_cut = float(sp["cut"])
	sp_floor = float(sp["floor"])
	sp_fl0 = float(sp["fl0"])
	sp_fl1 = float(sp["fl1"])
	sp_st_a = float(sp["st_a"])
	sp_st_b = float(sp["st_b"])
	sp_up = float(sp["up"])
	sp_down = float(sp["down"])
	sp_tq = float(sp["tq"])
	sp_tq_c = float(sp["tq_c"])
	sp_tq_w = float(sp["tq_w"])
	sp_tq_min = float(sp["tq_min"])
	sp_steer0 = float(sp["steer0"])
	sp_steer1 = float(sp["steer1"])
	sp_brake = float(sp["brake"])
	cam_back = float(sp["cam_back"])
	cam_up = float(sp["cam_up"])
	if bar_rpm != null:
		bar_rpm.max_value = sp_cut + 200.0


# пересадка: запоминаем состояние старой машины, ставим её на тормоз, подключаем параметры новой
func switch_vehicle(v: VehicleBody3D) -> void:
	if v == null or v == car:
		return
	veh_state[car] = {"engine": engine_on, "hb": handbrake}
	car.engine_force = 0.0
	car.brake = 25.0
	car.steering = 0.0
	car = v
	var st: Dictionary = veh_state.get(v, {"engine": false, "hb": false})
	engine_on = bool(st["engine"])
	handbrake = bool(st["hb"])
	starter_t = 0.0
	stall_t = 0.0
	turn_dir = 0
	hazard = false
	gear = 0
	steer = 0.0
	safe_ok = false
	if v == van:
		apply_spec(SPEC_VAN)
		head_local = van_head
		exit_local = Vector3(-1.95, -VAN_G + 0.15, -0.9)
		rear_wheels.assign(van_rear)
	else:
		apply_spec(SPEC_PASSAT)
		head_local = passat_head
		exit_local = Vector3(-2.1, 0.3, -0.3)
		rear_wheels.assign(passat_rear)
	rpm = sp_idle if engine_on else 0.0
	for w in rear_wheels:
		w.use_as_traction = awd
	set_lights(lights_on)


# игрок достаточно близко к кабине фургона (с любой стороны)
func van_enter_near(radius := 2.3) -> bool:
	if van == null:
		return false
	var pp := player.global_position
	for sx in [-1.0, 1.0]:
		var wp := van.global_transform * Vector3(sx * 1.25, 0.0, -0.9)
		if Vector2(wp.x - pp.x, wp.z - pp.z).length() < radius:
			return true
	return false


# ---------------------------------------------------------------- салон: можно залезть и ходить внутри
# Кузов собран из коробок, а не из одного сплошного куска: внутри есть пол, пороги, стойки, крыша.
# Двери — отдельные коллайдеры, пока дверь закрыта, она стенка; открыл — проём. К порогу открытой двери идёт
# невидимый скос, чтобы можно было взойти с земли. Координаты — в системе модели (у модели есть смещение по высоте).
var cab_cols := {}          # машина -> список {cs, key, mode, on}
var cab_small := false      # игрок в салоне или в проёме открытой двери: пригнулся и стал уже
var cab_veh: VehicleBody3D  # в чьём салоне/проёме игрок
var cab_lvl := 0            # 0 снаружи, 1 у открытого проёма, 2 внутри


# коробка в координатах модели; mode: 0 всегда, 1 только пока key закрыт, 2 только пока key открыт
func cab_add(veh: VehicleBody3D, yo: float, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, key := "", mode := 0, rot := Vector3.ZERO, ctr = null) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(x1 - x0, y1 - y0, z1 - z0)
	cs.shape = bs
	cs.position = ctr if ctr != null else Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 + yo, (z0 + z1) * 0.5)
	cs.rotation = rot
	cs.disabled = mode == 2
	veh.add_child(cs)
	if not cab_cols.has(veh):
		cab_cols[veh] = []
	(cab_cols[veh] as Array).append({"cs": cs, "key": key, "mode": mode, "on": mode != 2})


# то же с зеркальной копией слева (x0,x1 заданы для правой стороны); «?» в ключе -> r / l
func cab_pair(veh: VehicleBody3D, yo: float, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, key := "", mode := 0) -> void:
	cab_add(veh, yo, x0, x1, y0, y1, z0, z1, key.replace("?", "r"), mode)
	cab_add(veh, yo, -x1, -x0, y0, y1, z0, z1, key.replace("?", "l"), mode)


# скос с земли к порогу сбоку: sgn +1 справа, -1 слева
func cab_ramp_x(veh: VehicleBody3D, yo: float, key: String, sgn: float, x_out: float, x_in: float, y_in: float, z0: float, z1: float) -> void:
	var dx := absf(x_out - x_in)
	var ln := sqrt(dx * dx + y_in * y_in)
	var ang := atan2(y_in, dx)
	cab_add(veh, yo, 0, ln, 0, 0.08, z0, z1, key, 2, Vector3(0.0, 0.0, -sgn * ang),
		Vector3(sgn * (x_out + x_in) * 0.5, y_in * 0.5 - 0.04 + yo, (z0 + z1) * 0.5))
	((cab_cols[veh] as Array)[-1]["cs"] as CollisionShape3D).shape = _ramp_box(ln, z1 - z0)


# скос сзади (задние двери фургона)
func cab_ramp_z(veh: VehicleBody3D, yo: float, key: String, z_out: float, z_in: float, y_in: float, x0: float, x1: float) -> void:
	var dz := absf(z_out - z_in)
	var ln := sqrt(dz * dz + y_in * y_in)
	var ang := atan2(y_in, dz)
	cab_add(veh, yo, 0, 1, 0, 1, 0, 1, key, 2, Vector3(ang, 0.0, 0.0),
		Vector3((x0 + x1) * 0.5, y_in * 0.5 - 0.04 + yo, (z_out + z_in) * 0.5))
	var bs := BoxShape3D.new()
	bs.size = Vector3(x1 - x0, 0.08, ln)
	((cab_cols[veh] as Array)[-1]["cs"] as CollisionShape3D).shape = bs


func _ramp_box(ln: float, depth: float) -> BoxShape3D:
	var bs := BoxShape3D.new()
	bs.size = Vector3(ln, 0.08, depth)
	return bs


func build_passat_cols() -> void:
	var o := MODEL_Y
	var c := car
	cab_add(c, o, -0.82, 0.82, 0.28, 0.32, -1.0, 1.30)                  # пол салона
	cab_add(c, o, -0.82, 0.82, 0.40, 1.0, -2.15, -1.0)                  # моторный отсек
	cab_add(c, o, -0.74, 0.74, 0.72, 1.02, -1.0, -0.72)                 # торпедо над коленями
	cab_add(c, o, -0.10, 0.10, 0.32, 0.60, -0.8, -0.15)                 # тоннель с рычагами
	cab_add(c, o, -0.80, 0.80, 1.0, 1.42, -0.80, -0.70)                 # лобовое стекло (стенкой)
	cab_add(c, o, -0.80, 0.80, 1.40, 1.52, -0.80, 1.80)                 # крыша
	cab_add(c, o, -0.82, 0.82, 0.40, 0.50, 1.30, 2.26)                  # пол багажника
	cab_add(c, o, -0.74, 0.74, 0.50, 1.44, 1.95, 2.10, "trunk", 1)      # пятая дверь, пока закрыта
	cab_pair(c, o, 0.58, 0.84, 0.30, 0.40, -1.0, 1.30)                  # пороги
	cab_pair(c, o, 0.55, 0.84, 0.40, 1.45, -1.05, -0.80)                # стойка A
	cab_pair(c, o, 0.62, 0.84, 0.40, 1.45, 0.17, 0.30)                  # стойка B
	cab_pair(c, o, 0.55, 0.84, 0.40, 1.45, 1.16, 1.95)                  # стойка C и задние крылья
	cab_pair(c, o, 0.08, 0.66, 0.32, 0.40, -0.50, 0.12)                 # передние сиденья (низкие, чтобы не мешали)
	cab_pair(c, o, 0.08, 0.66, 0.32, 0.40, 0.78, 1.22)                  # задний диван
	cab_pair(c, o, 0.55, 0.88, 0.40, 1.42, -0.80, 0.17, "f?", 1)        # передние двери, пока закрыты
	cab_pair(c, o, 0.55, 0.88, 0.40, 1.42, 0.30, 1.16, "r?", 1)         # задние двери, пока закрыты
	cab_ramp_x(c, o, "fl", -1.0, 1.45, 0.84, 0.40, -0.80, 0.17)       # скос кончается у внешнего края порога
	cab_ramp_x(c, o, "fr", 1.0, 1.45, 0.84, 0.40, -0.80, 0.17)
	cab_ramp_x(c, o, "rl", -1.0, 1.45, 0.84, 0.40, 0.30, 1.16)
	cab_ramp_x(c, o, "rr", 1.0, 1.45, 0.84, 0.40, 0.30, 1.16)


func build_van_cols() -> void:
	var o := -VAN_G
	var v := van
	cab_add(v, o, -1.0, 1.0, 0.45, 1.40, -2.25, -1.46)                  # моторный отсек
	cab_add(v, o, -0.93, 0.93, 0.45, 1.17, -1.46, -1.20)                # щиток под торпедо
	cab_add(v, o, -0.95, 0.95, 1.17, 1.45, -1.46, -1.10)                # торпедо
	cab_add(v, o, -0.93, 0.93, 1.45, 1.95, -1.10, -1.00)                # лобовое стекло (стенкой)
	cab_add(v, o, -1.0, 1.0, 1.88, 2.0, -1.10, 2.62)                    # крыша
	cab_add(v, o, -1.0, 1.0, 0.45, 0.56, -1.46, -0.085)                 # пол кабины
	cab_pair(v, o, 0.64, 0.94, 0.56, 0.88, -1.48, -1.02)                # арки колёс в кабине
	cab_add(v, o, -0.11, 0.11, 0.56, 0.78, -0.88, -0.36)                # тоннель между сиденьями
	cab_pair(v, o, 0.22, 0.68, 0.56, 0.86, -0.82, -0.37)                # сиденья (подушки)
	cab_add(v, o, -0.96, 0.96, 0.56, 1.9, -0.10, -0.06)                 # перегородка за сиденьями
	cab_pair(v, o, 0.85, 1.05, 0.56, 1.95, -1.46, -1.255)               # стойка A
	cab_pair(v, o, 0.85, 1.05, 0.56, 1.95, -0.235, -0.085)              # стойка B
	cab_pair(v, o, 0.82, 1.05, 0.45, 0.58, -1.255, -0.235)              # пороги
	cab_pair(v, o, 0.85, 1.08, 0.58, 1.95, -1.255, -0.235, "f?", 1)     # двери кабины, пока закрыты
	# грузовой отсек
	cab_add(v, o, -1.0, 1.0, 0.50, 0.62, -0.06, 2.56)                   # пол
	cab_add(v, o, -1.05, -0.93, 0.62, 1.95, -0.06, 2.56)                # левая стена
	cab_add(v, o, 0.93, 1.05, 0.62, 1.95, 1.085, 2.56)                  # правая стена за сдвижной дверью
	cab_add(v, o, 0.93, 1.05, 0.62, 1.95, -0.085, 1.085, "side", 1)     # сдвижная дверь, пока закрыта
	cab_pair(v, o, 0.65, 0.95, 0.62, 0.875, 0.875, 1.925)               # арки колёс в грузовом
	cab_add(v, o, -0.95, 0.95, 0.62, 1.95, 2.52, 2.70, "rear", 1)       # задние двери, пока закрыты
	cab_ramp_x(v, o, "fl", -1.0, 1.95, 1.05, 0.58, -1.2, -0.3)
	cab_ramp_x(v, o, "fr", 1.0, 1.95, 1.05, 0.58, -1.2, -0.3)
	cab_ramp_x(v, o, "side", 1.0, 1.95, 1.0, 0.62, -0.05, 1.05)
	cab_ramp_z(v, o, "rear", 3.75, 2.56, 0.62, -0.85, 0.85)


func cab_key_open(veh: VehicleBody3D, key: String) -> bool:
	if veh == van:
		return bool(van_open.get(key, false))
	if key == "trunk":
		return trunk_open
	return bool(door_open.get(key, false))


# дверь открыли/закрыли — включаем и выключаем её коллайдер и скос
func update_cab_cols() -> void:
	for veh in cab_cols:
		for e: Dictionary in cab_cols[veh]:
			var mode: int = e["mode"]
			if mode == 0:
				continue
			var open := cab_key_open(veh, str(e["key"]))
			var want := (not open) if mode == 1 else open
			if bool(e["on"]) != want:
				e["on"] = want
				(e["cs"] as CollisionShape3D).set_deferred("disabled", not want)


# где игрок относительно салона: 2 внутри, 1 у открытого проёма (там надо пригнуться), 0 снаружи
func cab_zone(veh: VehicleBody3D, feet: Vector3) -> int:
	if veh == null:
		return 0
	var p := veh.global_transform.affine_inverse() * feet
	var ax := absf(p.x)
	if veh == van:
		var y := p.y + VAN_G
		if y < -0.6 or y > 2.3:
			return 0
		if ax < 1.0 and p.z > -1.48 and p.z < 2.7:
			return 2
		if van_open["fl"] and p.x < -0.8 and p.x > -2.2 and p.z > -1.4 and p.z < -0.1:
			return 1
		if van_open["fr"] and p.x > 0.8 and p.x < 2.2 and p.z > -1.4 and p.z < -0.1:
			return 1
		if van_open["side"] and p.x > 0.8 and p.x < 2.2 and p.z > -0.2 and p.z < 1.3:
			return 1
		if van_open["rear"] and ax < 1.1 and p.z > 2.5 and p.z < 4.0:
			return 1
		return 0
	var y2 := p.y - MODEL_Y
	if y2 < -0.6 or y2 > 1.6:
		return 0
	if ax < 0.84 and p.z > -0.98 and p.z < 1.95:
		return 2
	var left := p.x < 0.0
	if ax > 0.7 and ax < 1.7:
		if door_open["fl" if left else "fr"] and p.z > -0.9 and p.z < 0.3:
			return 1
		if door_open["rl" if left else "rr"] and p.z > 0.15 and p.z < 1.3:
			return 1
	return 0


# Игрок сидит на водительском месте: голова рядом с положением головы водителя
func seat_vehicle() -> VehicleBody3D:
	if not on_foot or player == null or cab_lvl < 2:
		return null
	var eye := player.global_position + Vector3(0.0, 0.8, 0.0)
	for v in [passat, van]:
		if v == null:
			continue
		var hd: Vector3 = (v as VehicleBody3D).global_transform * (van_head if v == van else passat_head)
		var d := hd - eye
		if Vector2(d.x, d.z).length() < 0.45 and absf(d.y) < 0.5:
			return v
	return null



const CAR_MODEL := "res://passat_b3.glb"
const MODEL_Y := -0.276          # высота земли модели относительно центра VehicleBody3D
var car_model: Node3D
var model_mats := {}
var emit_cache := {}
var needle_speed: Node3D
var needle_rpm: Node3D
var wipers: Array = []
var wiper_base := {}
var wipers_on := false
var wiper_phase := 0.0
var turn_dir := 0
var hazard := false
var dome_on := false
var dome_light: OmniLight3D
var head_local := Vector3(-0.37, 0.75, 0.1)
var blink_t := 0.0


func find_n(n: String) -> Node3D:
	return car_model.find_child(n, true, false) as Node3D


func collect_mats(n: Node) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				if m:
					model_mats[String(m.resource_name)] = m
	for c in n.get_children():
		collect_mats(c)


func set_emit(mname: String, e: float, col := Color.WHITE) -> void:
	if emit_cache.get(mname, -1.0) == e:
		return
	emit_cache[mname] = e
	var m = model_mats.get(mname)
	if m == null:
		return
	var sm: StandardMaterial3D = m
	sm.emission_enabled = e > 0.0
	sm.emission = col
	sm.emission_energy_multiplier = e


func build_car() -> void:
	car = VehicleBody3D.new()
	car.can_sleep = false
	car.mass = 1100.0
	car.linear_damp = 0.05
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0, -0.36, 0)
	if USE_MAP:
		car.transform = spawn_xf()
		cam_dir = car.transform.basis.z
	else:
		car.position = Vector3(0, 0.9, 20)
	build_passat_cols()
	ext = Node3D.new()
	cock = Node3D.new()
	car.add_child(ext)
	car.add_child(cock)

	# ---- модель Passat B3 Variant (сделана в Blender)
	var scn: PackedScene = load(CAR_MODEL)
	car_model = scn.instantiate()
	car_model.position = Vector3(0, MODEL_Y, 0)
	car.add_child(car_model)
	collect_mats(car_model)

	hood_node = find_n("piv_hood")
	trunk_node = find_n("piv_tailgate")
	for k in ["fl", "fr", "rl", "rr"]:
		doors[k] = find_n("piv_door_" + k)
	steer_wheel = find_n("steer_rim")
	shifter = find_n("shifter")
	for k in ["clutch", "brake", "gas"]:
		pedals[k] = find_n("pedal_" + k)
	needle_speed = find_n("needle_speed_mesh")
	needle_rpm = find_n("needle_rpm_mesh")
	for n in ["wiper_l", "wiper_r"]:
		var w := find_n(n)
		if w:
			wipers.append(w)
			wiper_base[w] = w.transform.basis
	head_local = car_model.position + find_n("cam_driver").position

	# фары: SpotLight из позиций модели
	for sd in ["l", "r"]:
		var hp := find_n("headlight_pos_" + sd)
		var sp := SpotLight3D.new()
		sp.position = car_model.position + hp.position + Vector3(0, 0, -0.1)
		sp.rotation_degrees = Vector3(-4, 0, 0)
		sp.spot_range = 45.0
		sp.spot_angle = 32.0
		sp.light_energy = 4.0
		sp.visible = false
		car.add_child(sp)
		spots.append(sp)
	# плафон салона
	dome_light = OmniLight3D.new()
	dome_light.position = car_model.position + find_n("dome_pos").position
	dome_light.omni_range = 3.0
	dome_light.light_energy = 0.9
	dome_light.light_color = Color(1.0, 0.95, 0.8)
	dome_light.visible = false
	car.add_child(dome_light)

	# колёса: меши из модели ставим внутрь VehicleWheel3D (крутятся и подпружинены)
	var wdefs := [["wheel_fl", Vector3(-0.69, 0.1, -1.27), true, true],
		["wheel_fr", Vector3(0.69, 0.1, -1.27), true, true],
		["wheel_rl", Vector3(-0.69, 0.1, 1.31), false, false],
		["wheel_rr", Vector3(0.69, 0.1, 1.31), false, false]]
	for d in wdefs:
		var vis := find_n(d[0])
		var vw := make_wheel(car, d[1], d[2], d[3], vis, CAR_WHEEL_R)
		if not d[2] or not d[3]:
			pass
		if d[0].begins_with("wheel_r"):
			rear_wheels.append(vw)
	add_child(car)
	build_cabin_items()
	set_lights(false)


func set_lights(on: bool) -> void:
	lights_on = on
	set_emit("headlight_bulb", 8.0 if on else 0.0, Color(1.0, 0.95, 0.75))
	for s in spots:
		s.visible = on
	for s in van_spots:
		s.visible = on and car == van
	for n in ["dial_speed", "dial_rpm", "gauges_small"]:
		var m = model_mats.get(n)
		if m:
			var sm: StandardMaterial3D = m
			sm.emission_enabled = on
			sm.emission_texture = sm.albedo_texture
			sm.emission_energy_multiplier = 0.8
	update_lamps(0.0)


func update_lamps(delta: float) -> void:
	blink_t += delta
	var blink_on := fmod(blink_t, 0.7) < 0.35
	var tl := (hazard or turn_dir < 0) and blink_on and car == passat
	var tr := (hazard or turn_dir > 0) and blink_on and car == passat
	set_emit("turn_L", 3.0 if tl else 0.0, Color(1.0, 0.5, 0.05))
	set_emit("turn_R", 3.0 if tr else 0.0, Color(1.0, 0.5, 0.05))
	var braking := (not on_foot) and brake_v > 0.05 and car == passat
	var tail := 4.5 if braking else (1.2 if lights_on else 0.0)
	set_emit("tail_red", tail, Color(1.0, 0.04, 0.03))
	set_emit("paint", 0.0 if night else 0.2, Color(1, 1, 1))
	set_emit("chmsl_red", 4.5 if braking else 0.0, Color(1.0, 0.04, 0.03))
	set_emit("reverse_white", 3.0 if (gear == -1 and not on_foot and car == passat) else 0.0, Color.WHITE)
	set_emit("dome_lamp", 2.0 if dome_on else 0.0, Color(1.0, 0.95, 0.8))
	if dome_light:
		dome_light.visible = dome_on
	update_van_lamps(blink_on)


# Освещение: k — «насколько ночь», 0 день … 1 глубокая ночь. Всё плавно переливается между двумя наборами.
# Ночью светит холодная луна (направленный свет остаётся тот же, что и солнце), а ambient — цветом, а не от тёмного неба,
# иначе тени становятся чёрными и ничего не видно.
const DAY_SUN := 1.15
const NIGHT_SUN := 0.42                       # лунный свет
const DAY_AMBIENT := 1.0
const NIGHT_AMBIENT := 0.9
const NIGHT_AMBIENT_COL := Color(0.32, 0.40, 0.60)
const DAY_SUN_COL := Color(1.0, 0.97, 0.90)
const NIGHT_SUN_COL := Color(0.62, 0.72, 1.0)
const DUSK_SUN_COL := Color(1.0, 0.72, 0.5)
const DAY_FOG := Color(0.74, 0.8, 0.87)
const NIGHT_FOG := Color(0.11, 0.15, 0.26)
var light_k := -1.0


func apply_daylight(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	if absf(k - light_k) < 0.002:
		return
	light_k = k
	sky_mat.set_shader_parameter("night", k)
	# закат/рассвет: на середине перехода солнце тёплое, оранжевое
	var dusk := sin(k * PI)
	var col := DAY_SUN_COL.lerp(NIGHT_SUN_COL, smoothstep(0.35, 0.9, k))
	col = col.lerp(DUSK_SUN_COL, dusk * 0.55 * (1.0 - smoothstep(0.6, 1.0, k)))
	sun.light_color = col
	sun.light_energy = lerpf(DAY_SUN, NIGHT_SUN, smoothstep(0.0, 0.85, k))
	env_res.ambient_light_energy = lerpf(DAY_AMBIENT, NIGHT_AMBIENT, k)
	# ambient = смесь неба и холодного цвета; ночью небо почти чёрное, поэтому вклад неба гасим
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.ambient_light_color = NIGHT_AMBIENT_COL
	env_res.ambient_light_sky_contribution = 1.0 - smoothstep(0.0, 0.9, k)
	env_res.fog_light_color = DAY_FOG.lerp(NIGHT_FOG, k)
	env_res.fog_density = lerpf(fog_day(), 0.0045, k)
	env_res.tonemap_exposure = lerpf(1.0, 1.15, k)


func set_night() -> void:
	apply_daylight(1.0 if night else 0.0)
	if night:
		if snow_mat != null:
			set_snow_look(Color(0.75, 0.82, 0.95), 0.55, 1.0)
		set_lights(true)
	else:
		if snow_mat != null:
			set_snow_look(Color(0.97, 0.98, 1.0), 1.0, 0.0)
	update_world_lights()
	update_glow()


func refresh_buttons() -> void:
	buttons["lights"].active = lights_on
	buttons["awd"].active = awd
	buttons["more"].active = more_open
	if car == van and not on_foot:
		buttons["hood"].active = van_open["hood"]
		buttons["trunk"].active = van_open["rear"]
		buttons["d_fl"].active = van_open["fl"]
		buttons["d_fr"].active = van_open["fr"]
		buttons["d_rl"].active = van_open["side"]
		buttons["d_rl"].text = "Сдвижная"
		buttons["trunk"].text = "Зад. двери"
	else:
		buttons["hood"].active = hood_open
		buttons["trunk"].active = trunk_open
		buttons["d_fl"].active = door_open["fl"]
		buttons["d_fr"].active = door_open["fr"]
		buttons["d_rl"].active = door_open["rl"]
		buttons["d_rr"].active = door_open["rr"]
		buttons["d_rl"].text = "Зад лев."
		buttons["trunk"].text = "Багажник"
	buttons["turn_l"].active = turn_dir < 0
	buttons["turn_r"].active = turn_dir > 0
	buttons["hazard"].active = hazard
	buttons["wipers"].active = wipers_on
	buttons["dome"].active = dome_on
	buttons["sound"].icon = "speaker" if sound_on else "speaker_off"
	buttons["radio"].active = radio_open
	buttons["night"].text = "День" if night else "Ночь"
	buttons["night"].icon = "sun" if night else "moon"
	buttons["trans"].text = "АКПП" if auto_trans else "МКПП"
	buttons["trans"].icon = "glyph:A" if auto_trans else "glyph:M"
	buttons["exit"].text = "В машину" if on_foot else "Выйти"
	buttons["hbrake"].active = handbrake


func animate_parts(delta: float) -> void:
	var k := clampf(7.0 * delta, 0.0, 1.0)
	hood_node.rotation.x = lerpf(hood_node.rotation.x, deg_to_rad(62.0) if hood_open else 0.0, k)
	trunk_node.rotation.x = lerpf(trunk_node.rotation.x, deg_to_rad(-100.0) if trunk_open else 0.0, k)
	for key in doors:
		var sgn := -1.0 if key.ends_with("l") else 1.0
		doors[key].rotation.y = lerpf(doors[key].rotation.y, deg_to_rad(sgn * 65.0) if door_open[key] else 0.0, k)
	animate_van_parts(delta)
	# дворники
	var spd := 3.5 * delta
	if wipers_on:
		wiper_phase += spd
	elif fmod(wiper_phase, TAU) > 0.001:
		wiper_phase = minf(wiper_phase + spd, ceilf(wiper_phase / TAU) * TAU)
	var ang := (1.0 - cos(wiper_phase)) * 0.5 * deg_to_rad(70.0)
	for w in wipers:
		w.transform.basis = (wiper_base[w] as Basis) * Basis(Vector3.UP, ang)
	# стрелки приборов
	var kmh := car.linear_velocity.length() * 3.6
	if needle_speed:
		needle_speed.rotation.y = -deg_to_rad(270.0 * clampf(kmh / 200.0, 0.0, 1.0))
	if needle_rpm:
		needle_rpm.rotation.y = -deg_to_rad(270.0 * clampf(rpm / 7000.0, 0.0, 1.0))
	update_lamps(delta)
	update_engine_sound(delta)
	animate_swings(delta)
	if hb_pivot:
		hb_pivot.rotation.x = lerpf(hb_pivot.rotation.x, 0.5 if handbrake else -0.05, k)
	for kp in [[key_pivot, passat], [van_key, van]]:
		if kp[0] != null:
			var kv: VehicleBody3D = kp[1]
			var key_to := 0.0
			if kv == car:
				key_to = -1.05 if starter_t > 0.0 else (-0.7 if engine_on else 0.0)
			elif veh_engine_on(kv):
				key_to = -0.7
			(kp[0] as Node3D).rotation.z = lerpf((kp[0] as Node3D).rotation.z, key_to, k)


func set_view() -> void:
	ext.visible = on_foot or not cockpit
	cock.visible = cockpit and not on_foot
	if buttons.has("view"):
		buttons["view"].text = "Салон" if cockpit else "Снаружи"


func shift_pose(g: int) -> Vector3:
	var col := 0.0
	var fwd := 0.0
	match g:
		1:
			col = -1.0
			fwd = 1.0
		2:
			col = -1.0
			fwd = -1.0
		3:
			fwd = 1.0
		4:
			fwd = -1.0
		5:
			col = 1.0
			fwd = 1.0
		-1:
			col = 1.0
			fwd = -1.0
	return Vector3(-fwd * 0.2, 0.0, -col * 0.2)


# ---------------------------------------------------------------- материалы и пакетная геометрия

func init_world_mats() -> void:
	win_mat = mat(Color(0.55, 0.72, 0.85), 0.25)
	lamp_mat = mat(Color(0.9, 0.9, 0.8))
	tv_head_mat = mat(Color(0.9, 0.9, 0.8))
	tv_tail_mat = mat(Color(0.6, 0.05, 0.05))
	road_mat = mat(Color(0.2, 0.2, 0.22), 1.0)
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


func cmat(c: Color) -> StandardMaterial3D:
	var k := c.to_html()
	if not mat_cache.has(k):
		mat_cache[k] = mat(c)
	return mat_cache[k]


# добавить меш в пакет (один MeshInstance на материал вместо сотен узлов)
func bb(batch: Dictionary, m: Material, xf: Transform3D, mesh: Mesh) -> void:
	var key := str(m.get_instance_id())
	if not batch.has(key):
		batch[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array(), "mat": m}
	var e: Dictionary = batch[key]
	var arrays: Array = (mesh as PrimitiveMesh).get_mesh_arrays()
	var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var src_i: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vv: PackedVector3Array = e["v"]
	var nn: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var off := vv.size()
	var bas := xf.basis
	for k in src_v.size():
		vv.append(xf * src_v[k])
		nn.append((bas * src_n[k]).normalized())
	for k in src_i:
		ii.append(k + off)
	e["v"] = vv
	e["n"] = nn
	e["i"] = ii


func bx(batch: Dictionary, m: Material, xf: Transform3D, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	bb(batch, m, xf * Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos), bm)


func flush(batch: Dictionary, parent: Node) -> void:
	for k in batch:
		var e: Dictionary = batch[k]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = e["v"]
		arrays[Mesh.ARRAY_NORMAL] = e["n"]
		arrays[Mesh.ARRAY_INDEX] = e["i"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = e["mat"]
		parent.add_child(mi)
	batch.clear()


func add_box_col(body: StaticBody3D, xf: Transform3D, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf * Transform3D(Basis(), pos)
	body.add_child(cs)


func yaw_for_x(d: Vector2) -> float:
	return atan2(-d.y, d.x)


# ---------------------------------------------------------------- дороги

func build_roads() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 96
	var r0 := RING_R - ROAD_HALF
	var r1 := RING_R + ROAD_HALF
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p00 := Vector3(cos(a0) * r0, 0.05, sin(a0) * r0)
		var p01 := Vector3(cos(a0) * r1, 0.05, sin(a0) * r1)
		var p10 := Vector3(cos(a1) * r0, 0.05, sin(a1) * r0)
		var p11 := Vector3(cos(a1) * r1, 0.05, sin(a1) * r1)
		for v in [p00, p01, p10, p01, p11, p10]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var ring := MeshInstance3D.new()
	ring.mesh = st.commit()
	ring.material_override = road_mat
	add_child(ring)

	var rb := {}
	var line := cmat(Color(0.85, 0.85, 0.8))
	for k in 4:
		var a := k * PI * 0.5
		var ax := Vector2(cos(a), sin(a))
		var mid := ax * 62.0
		var xf := Transform3D(Basis(Vector3.UP, yaw_for_x(ax)), Vector3(mid.x, 0.0, mid.y))
		bx(rb, road_mat, xf, Vector3(0, 0.056, 0), Vector3(44.0, 0.012, ROAD_HALF * 2.0))
		var t := 47.0
		while t < 82.0:
			var q := ax * t
			var dx := Transform3D(Basis(Vector3.UP, yaw_for_x(ax)), Vector3(q.x, 0.0, q.y))
			bx(rb, line, dx, Vector3(0, 0.064, 0), Vector3(2.0, 0.004, 0.14))
			t += 5.0
	for i in 44:
		var th := TAU * (i + 0.5) / 44.0
		var tan := Vector2(-sin(th), cos(th))
		var xf2 := Transform3D(Basis(Vector3.UP, yaw_for_x(tan)), Vector3(cos(th) * RING_R, 0.0, sin(th) * RING_R))
		bx(rb, line, xf2, Vector3(0, 0.064, 0), Vector3(2.2, 0.004, 0.14))
	flush(rb, self)


# ---------------------------------------------------------------- деревня

func fence_run(vb: Dictionary, body: StaticBody3D, xf: Transform3D, p0: Vector3, p1: Vector3, col: Color) -> void:
	var L := p0.distance_to(p1)
	if L < 0.1:
		return
	var mid := (p0 + p1) * 0.5
	var ax := absf(p1.x - p0.x) > absf(p1.z - p0.z)
	var m := cmat(col)
	for y in [0.4, 0.8]:
		bx(vb, m, xf, Vector3(mid.x, y, mid.z), Vector3(L, 0.08, 0.05) if ax else Vector3(0.05, 0.08, L))
	var n := maxi(2, int(L / 1.3) + 1)
	for i in n:
		var p := p0.lerp(p1, float(i) / float(n - 1))
		bx(vb, m, xf, Vector3(p.x, 0.5, p.z), Vector3(0.09, 1.0, 0.09))
	add_box_col(body, xf, Vector3(mid.x, 0.5, mid.z), Vector3(L, 1.0, 0.15) if ax else Vector3(0.15, 1.0, L))


func house_ok(p: Vector2) -> bool:
	if p.distance_to(Vector2(0, 22)) < 16.0:
		return false
	if p.distance_to(Vector2(-9, 26)) < 13.0:
		return false
	return true


func build_village() -> void:
	var vb := {}
	var body := StaticBody3D.new()
	add_child(body)
	var span := {}

	# внешний ряд вдоль кольцевой (фасадом к дороге)
	var ang := rng.randf() * 0.1
	while ang < TAU:
		var w := rng.randf_range(5.5, 7.8)
		var d := rng.randf_range(4.5, 6.5)
		var r := 50.5 + d * 0.5
		var arc := w + 4.0 + rng.randf_range(1.0, 3.0)
		var ac := ang + (arc * 0.5) / r
		ang += arc / r
		var u := Vector2(cos(ac), sin(ac))
		var c := u * r
		var near_spoke := false
		for k in 4:
			var ax := Vector2(cos(k * PI * 0.5), sin(k * PI * 0.5))
			if c.dot(ax) > 0.0 and absf(c.x * ax.y - c.y * ax.x) < 12.0:
				near_spoke = true
		if near_spoke:
			continue
		add_house(vb, body, c, -u, w, d)

	# внутренний ряд (фасадом наружу)
	ang = rng.randf() * 0.1
	while ang < TAU:
		var w := rng.randf_range(5.5, 7.5)
		var d := rng.randf_range(4.5, 6.0)
		var r := 22.5 + d * 0.5
		var arc := w + 4.0 + rng.randf_range(1.0, 3.0)
		var ac := ang + (arc * 0.5) / r
		ang += arc / r
		var u := Vector2(cos(ac), sin(ac))
		var c := u * r
		if not house_ok(c):
			continue
		if c.distance_to(Vector2(-15, -8)) < 12.0:
			continue
		add_house(vb, body, c, u, w, d)

	# дома вдоль четырёх дорог, уходящих из деревни
	for k in 4:
		var a := k * PI * 0.5
		var ax := Vector2(cos(a), sin(a))
		var pr := Vector2(-ax.y, ax.x)
		for s in [-1.0, 1.0]:
			var t := 60.0
			while t < 80.0:
				var w := rng.randf_range(5.5, 7.5)
				var d := rng.randf_range(4.5, 6.0)
				var arc := w + 4.0 + rng.randf_range(1.0, 3.0)
				var tc := t + arc * 0.5
				t += arc
				if tc > 80.0:
					break
				var c: Vector2 = ax * tc + pr * s * (9.0 + d * 0.5)
				add_house(vb, body, c, -pr * s, w, d)

	# магазин
	var shop_xf := add_house(vb, body, Vector2(-15, -8), Vector2(0, 1), 11.0, 7.0, Color(0.9, 0.85, 0.7), Color(0.2, 0.4, 0.25), false)
	var lb := Label3D.new()
	lb.text = "МАГАЗИН"
	lb.font_size = 90
	lb.pixel_size = 0.006
	lb.modulate = Color(0.1, 0.1, 0.1)
	lb.transform = shop_xf * Transform3D(Basis(), Vector3(0, 2.6, 3.5 + 0.1))
	add_child(lb)
	# колодец
	var wxf := Transform3D(Basis(), Vector3(8, 0, -4))
	var wc := CylinderMesh.new()
	wc.top_radius = 0.9
	wc.bottom_radius = 0.9
	wc.height = 0.9
	bb(vb, cmat(Color(0.5, 0.5, 0.52)), wxf * Transform3D(Basis(), Vector3(0, 0.45, 0)), wc)
	for sx in [-0.8, 0.8]:
		bx(vb, cmat(Color(0.4, 0.25, 0.12)), wxf, Vector3(sx, 1.4, 0), Vector3(0.12, 1.9, 0.12))
	var wr := PrismMesh.new()
	wr.size = Vector3(2.2, 0.7, 1.6)
	bb(vb, cmat(Color(0.45, 0.2, 0.15)), wxf * Transform3D(Basis(), Vector3(0, 2.7, 0)), wr)
	var wcs := CollisionShape3D.new()
	var wsh := CylinderShape3D.new()
	wsh.radius = 0.95
	wsh.height = 1.0
	wcs.shape = wsh
	wcs.position = Vector3(8, 0.5, -4)
	body.add_child(wcs)

	# фонари вдоль дороги
	for i in 12:
		var th := TAU * (i + 0.5) / 12.0
		var u := Vector2(cos(th), sin(th))
		var p := u * (RING_R + ROAD_HALF + 0.8)
		var lxf := Transform3D(Basis(Vector3.UP, yaw_for_x(-u)), Vector3(p.x, 0, p.y))
		bx(vb, cmat(Color(0.2, 0.2, 0.22)), lxf, Vector3(0, 2.6, 0), Vector3(0.14, 5.2, 0.14))
		bx(vb, cmat(Color(0.2, 0.2, 0.22)), lxf, Vector3(0.6, 5.1, 0), Vector3(1.2, 0.1, 0.1))
		bx(vb, lamp_mat, lxf, Vector3(1.2, 5.0, 0), Vector3(0.5, 0.14, 0.3))
		add_box_col(body, lxf, Vector3(0, 1.5, 0), Vector3(0.3, 3.0, 0.3))

	flush(vb, self)

	# табличка при въезде
	var sign_body := Node3D.new()
	sign_body.position = Vector3(-9, 0, 26)
	box(sign_body, Vector3(0.3, 3.0, 0.3), Vector3(0, 1.5, 0), Color(0.4, 0.25, 0.1))
	box(sign_body, Vector3(4.2, 1.1, 0.2), Vector3(0, 3.0, 0), Color(0.1, 0.35, 0.15))
	var t := Label3D.new()
	t.text = "ДМИТРОВКА"
	t.font_size = 96
	t.pixel_size = 0.0035
	t.position = Vector3(0, 3.0, 0.12)
	t.modulate = Color.WHITE
	sign_body.add_child(t)
	add_child(sign_body)


func update_world_lights() -> void:
	for m in [win_mat, lamp_mat]:
		var sm: StandardMaterial3D = m
		sm.emission_enabled = night
		sm.emission = Color(1.0, 0.78, 0.4)
		sm.emission_energy_multiplier = 1.6
	if glass_mat != null:
		glass_mat.emission_enabled = night
		glass_mat.emission = Color(1.0, 0.8, 0.45)
		glass_mat.emission_energy_multiplier = 0.45
		glass_mat.albedo_color = Color(0.9, 0.85, 0.6, 0.3) if night else Color(0.72, 0.86, 0.95, 0.16)
	for hl: Light3D in home_lights:
		hl.visible = night
	for bm: StandardMaterial3D in home_bulbs:
		bm.emission_energy_multiplier = 3.0 if night else 0.8
	for hm: StandardMaterial3D in home_fill:
		hm.emission_energy_multiplier = 0.2 if night else 0.65
	tv_head_mat.emission_enabled = night
	tv_head_mat.emission = Color(1.0, 0.95, 0.75)
	tv_head_mat.emission_energy_multiplier = 3.0
	tv_tail_mat.emission_enabled = night
	tv_tail_mat.emission = Color(1.0, 0.05, 0.03)
	tv_tail_mat.emission_energy_multiplier = 1.5


# ---------------------------------------------------------------- трафик

func wheel_b(vb: Dictionary, pos: Vector3, r: float, w: float) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = w
	var xf := Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)), pos)
	bb(vb, cmat(Color(0.05, 0.05, 0.05)), xf, cm)
	var hub := CylinderMesh.new()
	hub.top_radius = r * 0.55
	hub.bottom_radius = r * 0.55
	hub.height = w + 0.03
	bb(vb, cmat(Color(0.7, 0.7, 0.72)), xf, hub)


func build_ai_vehicle(kind: String, col: Color) -> Dictionary:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var vb := {}
	var xf := Transform3D.IDENTITY
	var length := 4.2
	var cs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	var cm := cmat(col)
	var glass := cmat(C_GLASS)
	var black := cmat(C_BLACK)
	match kind:
		"sedan":
			length = 4.2
			bx(vb, cm, xf, Vector3(0, 0.65, 0), Vector3(1.7, 0.6, 4.2))
			bx(vb, cm, xf, Vector3(0, 1.2, 0.25), Vector3(1.5, 0.55, 2.0))
			bx(vb, glass, xf, Vector3(0, 1.22, 0.25), Vector3(1.54, 0.38, 1.7))
			bx(vb, glass, xf, Vector3(0, 1.22, -0.76), Vector3(1.3, 0.34, 0.05))
			bx(vb, black, xf, Vector3(0, 0.38, -2.1), Vector3(1.74, 0.22, 0.12))
			bx(vb, black, xf, Vector3(0, 0.38, 2.1), Vector3(1.74, 0.22, 0.12))
			for sx in [-1.0, 1.0]:
				wheel_b(vb, Vector3(sx * 0.85, 0.33, -1.3), 0.33, 0.22)
				wheel_b(vb, Vector3(sx * 0.85, 0.33, 1.3), 0.33, 0.22)
				bx(vb, tv_head_mat, xf, Vector3(sx * 0.55, 0.72, -2.11), Vector3(0.35, 0.17, 0.04))
				bx(vb, tv_tail_mat, xf, Vector3(sx * 0.6, 0.72, 2.11), Vector3(0.3, 0.17, 0.04))
			bsh.size = Vector3(1.7, 1.2, 4.2)
			cs.position = Vector3(0, 0.75, 0)
		"uaz":
			length = 3.9
			bx(vb, cm, xf, Vector3(0, 0.85, 0), Vector3(1.8, 0.9, 3.9))
			bx(vb, cm, xf, Vector3(0, 1.7, 0.5), Vector3(1.75, 0.85, 2.6))
			bx(vb, glass, xf, Vector3(0, 1.75, 0.5), Vector3(1.79, 0.45, 2.3))
			bx(vb, glass, xf, Vector3(0, 1.75, -0.81), Vector3(1.5, 0.42, 0.05))
			bx(vb, black, xf, Vector3(0, 0.45, -1.95), Vector3(1.85, 0.2, 0.12))
			for sx in [-1.0, 1.0]:
				wheel_b(vb, Vector3(sx * 0.9, 0.38, -1.2), 0.38, 0.26)
				wheel_b(vb, Vector3(sx * 0.9, 0.38, 1.2), 0.38, 0.26)
				bx(vb, tv_head_mat, xf, Vector3(sx * 0.6, 0.95, -1.96), Vector3(0.3, 0.3, 0.04))
				bx(vb, tv_tail_mat, xf, Vector3(sx * 0.65, 0.95, 1.96), Vector3(0.25, 0.25, 0.04))
			bsh.size = Vector3(1.8, 1.7, 3.9)
			cs.position = Vector3(0, 1.0, 0)
		"van":
			length = 5.4
			bx(vb, cmat(Color(0.4, 0.4, 0.42)), xf, Vector3(0, 0.55, 0), Vector3(2.0, 0.5, 5.4))
			bx(vb, cm, xf, Vector3(0, 1.5, -1.7), Vector3(2.0, 1.0, 1.9))
			bx(vb, cm, xf, Vector3(0, 1.85, 1.05), Vector3(2.0, 1.7, 3.3))
			bx(vb, glass, xf, Vector3(0, 1.65, -2.66), Vector3(1.8, 0.5, 0.05))
			bx(vb, glass, xf, Vector3(0, 1.65, -1.7), Vector3(2.04, 0.45, 1.0))
			for sx in [-1.0, 1.0]:
				wheel_b(vb, Vector3(sx * 0.9, 0.38, -1.6), 0.38, 0.26)
				wheel_b(vb, Vector3(sx * 0.9, 0.38, 1.6), 0.38, 0.26)
				bx(vb, tv_head_mat, xf, Vector3(sx * 0.7, 0.85, -2.71), Vector3(0.3, 0.2, 0.04))
				bx(vb, tv_tail_mat, xf, Vector3(sx * 0.8, 0.9, 2.71), Vector3(0.2, 0.4, 0.04))
			bsh.size = Vector3(2.0, 2.2, 5.4)
			cs.position = Vector3(0, 1.3, 0)
		_:  # трактор
			length = 3.8
			bx(vb, cmat(Color(0.2, 0.2, 0.2)), xf, Vector3(0, 0.6, 0), Vector3(1.0, 0.4, 3.2))
			bx(vb, cm, xf, Vector3(0, 1.1, -1.0), Vector3(1.1, 0.9, 2.0))
			bx(vb, cm, xf, Vector3(0, 1.9, 0.8), Vector3(1.5, 1.5, 1.4))
			bx(vb, glass, xf, Vector3(0, 2.0, 0.8), Vector3(1.54, 0.9, 1.44))
			for sx in [-1.0, 1.0]:
				wheel_b(vb, Vector3(sx * 1.05, 0.8, 0.9), 0.8, 0.4)
				wheel_b(vb, Vector3(sx * 0.8, 0.45, -1.6), 0.45, 0.25)
				bx(vb, tv_head_mat, xf, Vector3(sx * 0.35, 1.15, -2.02), Vector3(0.25, 0.2, 0.04))
				bx(vb, tv_tail_mat, xf, Vector3(sx * 0.5, 1.5, 1.52), Vector3(0.2, 0.2, 0.04))
			bsh.size = Vector3(1.9, 1.8, 3.8)
			cs.position = Vector3(0, 0.9, 0)
	cs.shape = bsh
	body.add_child(cs)
	flush(vb, body)
	add_child(body)
	return {"node": body, "len": length}


func build_traffic() -> void:
	var kinds := ["sedan", "sedan", "uaz", "van", "tractor"]
	var speeds := {"sedan": Vector2(9.0, 13.0), "uaz": Vector2(8.0, 11.0), "van": Vector2(7.0, 10.0), "tractor": Vector2(3.0, 4.5)}
	for lane in 2:
		var dir := 1.0 if lane == 0 else -1.0
		var lr := RING_R - 1.5 if lane == 0 else RING_R + 1.5
		var n := 5
		var base := rnd.randf() * TAU
		for i in n:
			var kind: String = kinds[rnd.randi() % kinds.size()]
			var col: Color = CAR_COLORS[rnd.randi() % CAR_COLORS.size()]
			var v := build_ai_vehicle(kind, col)
			var sp: Vector2 = speeds[kind]
			var vmax := rnd.randf_range(sp.x, sp.y)
			traffic.append({
				"node": v["node"], "len": v["len"], "theta": base + (i + rnd.randf_range(-0.2, 0.2)) * TAU / n,
				"dir": dir, "r": lr, "speed": vmax * 0.8, "vmax": vmax, "base_v": vmax,
				"pause": 0.0, "evt": rnd.randf_range(4.0, 20.0)})


func update_traffic(delta: float) -> void:
	var obstacles: Array[Vector3] = [car.global_position]
	if on_foot:
		obstacles.append(player.global_position)
	for i in traffic.size():
		var t: Dictionary = traffic[i]
		var nd: AnimatableBody3D = t["node"]
		var dir: float = t["dir"]
		var th: float = t["theta"]
		var lr: float = t["r"]
		var spd: float = t["speed"]
		var pos := nd.global_position
		var fwd2 := Vector2(-sin(th), cos(th)) * dir
		var fwd := Vector3(fwd2.x, 0.0, fwd2.y)
		var inward := Vector3(-cos(th), 0.0, -sin(th))
		var want: float = t["vmax"]
		if float(t["pause"]) > 0.0:
			t["pause"] = float(t["pause"]) - delta
			want = 0.0
		else:
			t["evt"] = float(t["evt"]) - delta
			if float(t["evt"]) <= 0.0:
				t["evt"] = rnd.randf_range(8.0, 25.0)
				var roll := rnd.randf()
				if roll < 0.2:
					t["pause"] = rnd.randf_range(3.0, 8.0)
				elif roll < 0.6:
					t["vmax"] = float(t["base_v"]) * rnd.randf_range(0.6, 1.15)
		var stop_d := 5.0 + spd
		for j in traffic.size():
			if j == i:
				continue
			var o: Dictionary = traffic[j]
			if float(o["dir"]) != dir:
				continue
			var diff := fposmod((float(o["theta"]) - th) * dir, TAU)
			var gap := diff * lr - 0.5 * (float(t["len"]) + float(o["len"]))
			if gap < stop_d + 15.0:
				want = minf(want, maxf(0.0, float(o["speed"]) + (gap - 5.0) * 0.5))
		for p in obstacles:
			var v := p - pos
			var ahead := v.dot(fwd)
			if ahead > 0.0 and ahead < stop_d + 14.0:
				var lat := absf(v.dot(inward) - ahead * ahead / (2.0 * lr))
				if lat < 2.1:
					want = minf(want, maxf(0.0, (ahead - 5.5) * 0.6))
		spd = move_toward(spd, want, (3.5 if want > spd else 9.0) * delta)
		th += dir * spd / lr * delta
		t["speed"] = spd
		t["theta"] = th
		var nf := Vector2(-sin(th), cos(th)) * dir
		nd.global_position = Vector3(cos(th) * lr, 0.0, sin(th) * lr)
		nd.rotation.y = atan2(-nf.x, -nf.y)


# ---------------------------------------------------------------- соседи

func build_person(shirt: Color, pants: Color, skin: Color, hat: Color, has_hat: bool) -> Dictionary:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.875, 0)
	body.add_child(cs)
	box(body, Vector3(0.5, 0.7, 0.28), Vector3(0, 1.15, 0), shirt)
	box(body, Vector3(0.24, 0.24, 0.24), Vector3(0, 1.67, 0), skin)
	if has_hat:
		box(body, Vector3(0.28, 0.1, 0.28), Vector3(0, 1.83, 0), hat)
	var legs: Array[Node3D] = []
	var arms: Array[Node3D] = []
	for sx in [-1.0, 1.0]:
		var lp := Node3D.new()
		lp.position = Vector3(sx * 0.13, 0.8, 0)
		body.add_child(lp)
		box(lp, Vector3(0.2, 0.8, 0.22), Vector3(0, -0.4, 0), pants)
		legs.append(lp)
		var ap := Node3D.new()
		ap.position = Vector3(sx * 0.34, 1.45, 0)
		body.add_child(ap)
		box(ap, Vector3(0.14, 0.6, 0.16), Vector3(0, -0.3, 0), shirt)
		box(ap, Vector3(0.12, 0.12, 0.12), Vector3(0, -0.64, 0), skin)
		arms.append(ap)
	var lbl := Label3D.new()
	lbl.font_size = 56
	lbl.pixel_size = 0.005
	lbl.position = Vector3(0, 2.25, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.outline_size = 12
	lbl.modulate = Color(1, 1, 0.8)
	lbl.visible = false
	body.add_child(lbl)
	add_child(body)
	return {"node": body, "legs": legs, "arms": arms, "lbl": lbl}


func random_person() -> Dictionary:
	var shirts := [Color(0.7, 0.2, 0.2), Color(0.2, 0.4, 0.7), Color(0.3, 0.55, 0.3), Color(0.8, 0.7, 0.3), Color(0.5, 0.5, 0.55), Color(0.6, 0.35, 0.6)]
	var pants := [Color(0.15, 0.15, 0.25), Color(0.3, 0.25, 0.2), Color(0.2, 0.3, 0.3)]
	var skins := [Color(0.9, 0.72, 0.6), Color(0.8, 0.6, 0.45), Color(0.95, 0.8, 0.7)]
	var hats := [Color(0.7, 0.1, 0.1), Color(0.2, 0.3, 0.6), Color(0.25, 0.25, 0.25), Color(0.85, 0.8, 0.6)]
	return build_person(shirts[rnd.randi() % shirts.size()], pants[rnd.randi() % pants.size()],
		skins[rnd.randi() % skins.size()], hats[rnd.randi() % hats.size()], rnd.randf() < 0.5)


func build_neighbors() -> void:
	# гуляющие по обочинам
	for i in 8:
		var p := random_person()
		var r := 45.2 if i % 2 == 0 else 34.8
		var th := rnd.randf() * TAU
		npcs.append({"node": p["node"], "legs": p["legs"], "arms": p["arms"], "lbl": p["lbl"],
			"mode": "walk", "theta": th, "dir": 1.0 if rnd.randf() < 0.5 else -1.0, "r": r,
			"speed": rnd.randf_range(1.0, 1.6), "phase": rnd.randf() * 6.0,
			"walking": true, "timer": rnd.randf_range(5.0, 15.0), "near": false})
		p["node"].global_position = Vector3(cos(th) * r, 0.0, sin(th) * r)
	# соседи у калиток
	var idx := range(gates.size())
	idx.shuffle()
	for k in mini(7, gates.size()):
		var g: Dictionary = gates[idx[k]]
		var p := random_person()
		var f: Vector3 = g["face"]
		var nd: AnimatableBody3D = p["node"]
		nd.global_position = g["pos"] + Vector3(-f.z, 0, f.x) * 1.6
		nd.rotation.y = atan2(-f.x, -f.z)
		npcs.append({"node": nd, "legs": p["legs"], "arms": p["arms"], "lbl": p["lbl"],
			"mode": "gate", "phase": 0.0, "near": false})


func update_npcs(delta: float) -> void:
	var obs := player.global_position if on_foot else car.global_position
	var obs_slow := on_foot or car.linear_velocity.length() < 8.0
	var blockers: Array[Vector3] = [car.global_position]
	if on_foot:
		blockers.append(player.global_position)
	var phrases := ["Здорово, сосед!", "Куда на ночь глядя?", "Опять по грязи гоняешь?", "Заходи на чай!",
		"Пассат — зверь!", "Прицеп не потеряй!", "Дмитровка гордится!", "Здрасьте!", "Погодка-то!",
		"Картошку копаешь?", "Бензин нынче дорогой…", "Как жизнь?"]
	var time := Time.get_ticks_msec() * 0.001
	for n in npcs:
		var nd: AnimatableBody3D = n["node"]
		var moving := false
		if n["mode"] == "walk":
			n["timer"] = float(n["timer"]) - delta
			if float(n["timer"]) <= 0.0:
				n["walking"] = not bool(n["walking"])
				n["timer"] = rnd.randf_range(8.0, 20.0) if bool(n["walking"]) else rnd.randf_range(3.0, 7.0)
			if bool(n["walking"]):
				var dir: float = n["dir"]
				var r: float = n["r"]
				var th: float = n["theta"] + dir * float(n["speed"]) / r * delta
				var np := Vector3(cos(th) * r, 0.0, sin(th) * r)
				var blocked := false
				for b in blockers:
					if np.distance_to(b) < 3.0:
						blocked = true
				if not blocked:
					n["theta"] = th
					var f := Vector2(-sin(th), cos(th)) * dir
					nd.global_position = np
					nd.rotation.y = atan2(-f.x, -f.y)
					moving = true
		else:
			var to := obs - nd.global_position
			if to.length() < 9.0:
				nd.rotation.y = lerp_angle(nd.rotation.y, atan2(-to.x, -to.z), clampf(4.0 * delta, 0.0, 1.0))
		var legs: Array = n["legs"]
		var arms: Array = n["arms"]
		var l0: Node3D = legs[0]
		var l1: Node3D = legs[1]
		var a0: Node3D = arms[0]
		var a1: Node3D = arms[1]
		var k2 := clampf(10.0 * delta, 0.0, 1.0)
		if moving:
			n["phase"] = float(n["phase"]) + delta * 6.0
			var s := sin(float(n["phase"])) * 0.6
			l0.rotation.x = s
			l1.rotation.x = -s
			a0.rotation.x = -s * 0.8
			a1.rotation.x = s * 0.8
		else:
			l0.rotation.x = lerpf(l0.rotation.x, 0.0, k2)
			l1.rotation.x = lerpf(l1.rotation.x, 0.0, k2)
			a0.rotation.x = lerpf(a0.rotation.x, 0.0, k2)
			a1.rotation.x = lerpf(a1.rotation.x, 0.0, k2)
		var dist := nd.global_position.distance_to(obs)
		var lbl: Label3D = n["lbl"]
		if dist < 6.0 and obs_slow:
			if not bool(n["near"]):
				n["near"] = true
				lbl.text = phrases[rnd.randi() % phrases.size()]
				lbl.visible = true
			a1.rotation.x = -2.4 + sin(time * 9.0) * 0.4
		elif dist > 9.0 and bool(n["near"]):
			n["near"] = false
			lbl.visible = false

# ---------------------------------------------------------------- HUD и касания

const CAR_ONLY := ["hbrake", "gear_up", "gear_down", "gas", "brake", "clutch", "awd", "view", "trans", "turn_l", "turn_r", "hazard", "wipers", "dome", "radio"]
const FOOT_ONLY := ["jump", "run", "crouch", "smoke"]
const HOLD_IDS := ["gas", "brake", "clutch", "run", "zoom"]   # зажимаемые кнопки: палец «приклеен» к ним до отпускания
const DOOR_BTNS := ["d_fl", "d_fr", "d_rl", "d_rr"]
const STICK_R := 110.0
const ROW_TOP := ["zoom", "view", "more", "map", "menu"]
const MORE_IDS := ["reset", "night", "sound", "radio", "awd", "trans", "hbrake", "d_fl", "d_fr", "d_rl", "d_rr", "hood", "trunk", "turn_l", "turn_r", "hazard", "wipers", "dome"]
const COL_GOLD := Color(0.96, 0.76, 0.22, 0.95)
const COL_RED := Color(0.92, 0.32, 0.27, 0.95)
const COL_BLUE := Color(0.38, 0.62, 0.95, 0.95)
const COL_RING := Color(0.82, 0.82, 0.85, 0.6)


# Круглый стик слева: пешком — свободный, в машине — руль (только по горизонтали)
class StickPad extends Control:
	var steer_mode := false:
		set(v):
			if v != steer_mode:
				steer_mode = v
				queue_redraw()
	var knob := Vector2.ZERO:
		set(v):
			if not v.is_equal_approx(knob):
				knob = v
				queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(1, 1, 1, 0.10))
		draw_arc(c, r - 1.5, 0.0, TAU, 64, Color(1, 1, 1, 0.40), 2.5, true)
		if steer_mode:
			for sg: float in [-1.0, 1.0]:
				var tip := c + Vector2(sg * (r - 14.0), 0.0)
				draw_colored_polygon(PackedVector2Array([tip, tip - Vector2(sg * 15.0, 12.0), tip - Vector2(sg * 15.0, -12.0)]), Color(1, 1, 1, 0.30))
		var kp := c + knob * (r * 0.76)
		draw_circle(kp, 44.0, Color(1, 1, 1, 0.42))
		draw_arc(kp, 43.0, 0.0, TAU, 40, Color(1, 1, 1, 0.65), 2.0, true)


# Круглая кнопка с иконкой. Малая: подпись под кружком. Крупная: подпись внутри.
class RoundBtn extends Control:
	var text := "":
		set(v):
			if v != text:
				text = v
				queue_redraw()
	var icon := "":
		set(v):
			if v != icon:
				icon = v
				queue_redraw()
	var active := false:
		set(v):
			if v != active:
				active = v
				queue_redraw()
	var big := false
	var diam := 58.0
	var ring := Color(0.82, 0.82, 0.85, 0.6)

	func setup(d: float, is_big: bool) -> void:
		diam = d
		big = is_big
		size = Vector2(d, d) if is_big else Vector2(maxf(d + 22.0, 80.0), d + 26.0)

	func ccenter() -> Vector2:
		if big:
			return size * 0.5
		return Vector2(size.x * 0.5, diam * 0.5 + 2.0)

	func put(c: Vector2) -> void:
		position = c - ccenter()

	func hit(p: Vector2) -> bool:
		var rc := get_global_rect()
		if big:
			return p.distance_to(rc.position + size * 0.5) <= diam * 0.5 + 8.0
		return rc.has_point(p)

	func pt(c: Vector2, u: float, x: float, y: float) -> Vector2:
		return c + Vector2(x, y) * u

	func poly(c: Vector2, u: float, a: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, a.size(), 2):
			out.append(pt(c, u, a[i], a[i + 1]))
		return out

	func rr(rect: Rect2, col: Color, rad: float, filled := true, bw := 2.0) -> void:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(maxi(0, int(rad)))
		sb.anti_aliasing = true
		if filled:
			sb.bg_color = col
		else:
			sb.draw_center = false
			sb.border_color = col
			sb.set_border_width_all(maxi(1, int(roundf(bw))))
		draw_style_box(sb, rect)

	func _draw() -> void:
		var c := ccenter()
		var r := diam * 0.5
		var fill := Color(0.08, 0.09, 0.10, 0.36)
		var rc := ring
		var ic := Color(0.95, 0.95, 0.96, 0.96)
		if active:
			fill = Color(0.48, 0.34, 0.06, 0.78)
			rc = Color(1.0, 0.8, 0.28, 1.0)
			ic = Color(1.0, 0.92, 0.7, 1.0)
		draw_circle(c, r, fill)
		draw_arc(c, r - 1.0, 0.0, TAU, 56, rc, 3.0 if big else 2.0, true)
		var f := get_theme_default_font()
		var fs := 17 if big else 14
		if big:
			draw_icon(c + Vector2(0.0, -r * 0.2), r * 0.36, ic)
		else:
			draw_icon(c, r * 0.46, ic)
		if text == "":
			return
		if big:
			draw_string(f, Vector2(0.0, c.y + r * 0.64), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(0.93, 0.93, 0.94, 0.95))
		else:
			var p := Vector2(0.0, c.y + r + 18.0)
			draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, 5, Color(0, 0, 0, 0.75))
			draw_string(f, p, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(0.84, 0.84, 0.87, 0.95))

	func draw_icon(c: Vector2, u: float, col: Color) -> void:
		var w := maxf(2.0, u * 0.17)
		if icon.begins_with("glyph:"):
			var f := get_theme_default_font()
			var fs := int(u * 2.0)
			draw_string(f, Vector2(c.x - 40.0, c.y + fs * 0.36), icon.substr(6), HORIZONTAL_ALIGNMENT_CENTER, 80.0, fs, col)
			return
		if icon.begins_with("car:"):
			car_icon(c, u * 1.2, icon.substr(4), col)
			return
		var dark := Color(0.08, 0.08, 0.09, 0.9)
		match icon:
			"grid4":
				for sx: float in [-1.0, 1.0]:
					for sy: float in [-1.0, 1.0]:
						rr(Rect2(pt(c, u, sx * 0.52 - 0.4, sy * 0.52 - 0.4), Vector2(0.8, 0.8) * u), col, u * 0.12, false, w)
			"bulb":
				draw_arc(pt(c, u, 0.0, -0.25), u * 0.62, 0.0, TAU, 28, col, w, true)
				draw_line(pt(c, u, -0.2, 0.36), pt(c, u, -0.28, 0.58), col, w)
				draw_line(pt(c, u, 0.2, 0.36), pt(c, u, 0.28, 0.58), col, w)
				draw_line(pt(c, u, -0.28, 0.58), pt(c, u, 0.28, 0.58), col, w)
				draw_line(pt(c, u, -0.22, 0.86), pt(c, u, 0.22, 0.86), col, w)
			"camera":
				rr(Rect2(pt(c, u, -0.95, -0.5), Vector2(1.3, 1.0) * u), col, u * 0.16, true)
				draw_colored_polygon(poly(c, u, [0.5, -0.12, 0.98, -0.46, 0.98, 0.46, 0.5, 0.12]), col)
			"map":
				# сложенная карта с точкой-меткой
				draw_polyline(poly(c, u, [-0.95, -0.7, -0.32, -0.9, 0.32, -0.7, 0.95, -0.9, 0.95, 0.7, 0.32, 0.9, -0.32, 0.7, -0.95, 0.9, -0.95, -0.7]), col, w, true)
				draw_line(pt(c, u, -0.32, -0.9), pt(c, u, -0.32, 0.7), col, w * 0.8)
				draw_line(pt(c, u, 0.32, -0.7), pt(c, u, 0.32, 0.9), col, w * 0.8)
				draw_circle(pt(c, u, 0.0, -0.05), u * 0.2, col)
			"pause":
				for sx: float in [-0.36, 0.36]:
					rr(Rect2(pt(c, u, sx - 0.17, -0.62), Vector2(0.34, 1.24) * u), col, u * 0.1, true)
			"dots":
				for k: float in [-0.62, 0.0, 0.62]:
					draw_circle(pt(c, u, k, 0.0), u * 0.18, col)
			"exit":
				draw_polyline(poly(c, u, [0.1, -0.8, -0.75, -0.8, -0.75, 0.8, 0.1, 0.8]), col, w, true)
				draw_line(pt(c, u, -0.25, 0.0), pt(c, u, 0.85, 0.0), col, w)
				draw_polyline(poly(c, u, [0.45, -0.4, 0.85, 0.0, 0.45, 0.4]), col, w, true)
			"pedal_gas":
				rr(Rect2(pt(c, u, -0.4, -0.95), Vector2(0.8, 1.9) * u), col, u * 0.18, true)
				for k: float in [-0.5, 0.0, 0.5]:
					draw_line(pt(c, u, -0.22, k), pt(c, u, 0.22, k), dark, 2.0)
			"pedal_brake":
				rr(Rect2(pt(c, u, -0.85, -0.55), Vector2(1.7, 1.1) * u), col, u * 0.18, true)
				for k: float in [-0.3, 0.0, 0.3]:
					draw_line(pt(c, u, k * 1.6, -0.3), pt(c, u, k * 1.6, 0.3), dark, 2.0)
			"pedal_clutch":
				rr(Rect2(pt(c, u, -0.6, -0.75), Vector2(1.2, 1.5) * u), col, u * 0.18, true)
				for k: float in [-0.3, 0.1, 0.5]:
					draw_line(pt(c, u, -0.34, k), pt(c, u, 0.34, k), dark, 2.0)
			"up":
				draw_colored_polygon(poly(c, u, [0.0, -0.8, 0.85, 0.5, -0.85, 0.5]), col)
			"down":
				draw_colored_polygon(poly(c, u, [0.0, 0.8, 0.85, -0.5, -0.85, -0.5]), col)
			"jump":
				draw_polyline(poly(c, u, [-0.6, -0.05, 0.0, -0.75, 0.6, -0.05]), col, w, true)
				draw_line(pt(c, u, 0.0, -0.7), pt(c, u, 0.0, 0.55), col, w)
				draw_line(pt(c, u, -0.55, 0.88), pt(c, u, 0.55, 0.88), col, w)
			"run":
				draw_colored_polygon(poly(c, u, [-0.88, -0.62, -0.88, 0.62, -0.04, 0.0]), col)
				draw_colored_polygon(poly(c, u, [0.04, -0.62, 0.04, 0.62, 0.88, 0.0]), col)
			"reset":
				var a_end := deg_to_rad(235.0)
				draw_arc(c, u * 0.72, deg_to_rad(-70.0), a_end, 28, col, w, true)
				var nn := Vector2(cos(a_end), sin(a_end))
				var tg := Vector2(-sin(a_end), cos(a_end))
				var pp := c + nn * u * 0.72
				draw_colored_polygon(PackedVector2Array([pp + tg * u * 0.5, pp + nn * u * 0.34, pp - nn * u * 0.34]), col)
			"moon":
				draw_colored_polygon(moon_poly(c, u), col)
			"sun":
				draw_circle(c, u * 0.42, col)
				for k in 8:
					var a := TAU * float(k) / 8.0
					var d := Vector2(cos(a), sin(a))
					draw_line(c + d * u * 0.68, c + d * u * 0.98, col, w)
			"speaker", "speaker_off":
				draw_colored_polygon(poly(c, u, [-0.85, -0.28, -0.45, -0.28, 0.0, -0.72, 0.0, 0.72, -0.45, 0.28, -0.85, 0.28]), col)
				if icon == "speaker":
					draw_arc(c, u * 0.55, -0.9, 0.9, 12, col, w, true)
					draw_arc(c, u * 0.95, -0.8, 0.8, 14, col, w, true)
				else:
					draw_line(pt(c, u, -0.85, -0.85), pt(c, u, 0.9, 0.85), Color(1.0, 0.42, 0.36, 1.0), w * 1.2)
			"note":
				draw_circle(pt(c, u, -0.38, 0.58), u * 0.34, col)
				draw_line(pt(c, u, -0.06, 0.52), pt(c, u, -0.06, -0.85), col, w * 1.2)
				draw_colored_polygon(poly(c, u, [-0.06, -0.85, 0.72, -0.5, 0.72, -0.12, -0.06, -0.42]), col)
			"turn_l", "turn_r":
				var sg := -1.0 if icon == "turn_l" else 1.0
				draw_colored_polygon(poly(c, u, [sg * 0.95, 0.0, sg * 0.12, -0.62, sg * 0.12, -0.24, -sg * 0.9, -0.24, -sg * 0.9, 0.24, sg * 0.12, 0.24, sg * 0.12, 0.62]), col)
			"zoom":
				draw_arc(pt(c, u, -0.2, -0.2), u * 0.62, 0.0, TAU, 28, col, w, true)
				draw_line(pt(c, u, 0.24, 0.24), pt(c, u, 0.92, 0.92), col, w * 1.4)
				draw_line(pt(c, u, -0.2, -0.45), pt(c, u, -0.2, 0.05), col, w * 0.8)
				draw_line(pt(c, u, -0.45, -0.2), pt(c, u, 0.05, -0.2), col, w * 0.8)
			"key":
				draw_arc(pt(c, u, -0.5, 0.0), u * 0.38, 0.0, TAU, 20, col, w, true)
				draw_line(pt(c, u, -0.12, 0.0), pt(c, u, 0.9, 0.0), col, w)
				draw_line(pt(c, u, 0.6, 0.0), pt(c, u, 0.6, 0.4), col, w)
				draw_line(pt(c, u, 0.85, 0.0), pt(c, u, 0.85, 0.3), col, w)
			"hazard":
				draw_polyline(poly(c, u, [0.0, -0.85, 0.92, 0.72, -0.92, 0.72, 0.0, -0.85]), col, w, true)
				draw_line(pt(c, u, 0.0, -0.3), pt(c, u, 0.0, 0.22), col, w)
				draw_circle(pt(c, u, 0.0, 0.46), w * 0.6, col)
			"wiper":
				var pv := pt(c, u, 0.0, 0.8)
				var dim := Color(col.r, col.g, col.b, col.a * 0.55)
				var a0 := deg_to_rad(-132.0)
				var a1 := deg_to_rad(-48.0)
				draw_arc(pv, u * 1.5, a0, a1, 16, dim, w * 0.8, true)
				draw_line(pv, pv + Vector2(cos(a0), sin(a0)) * u * 1.5, dim, w * 0.8)
				draw_line(pv, pv + Vector2(cos(a1), sin(a1)) * u * 1.5, col, w * 1.5)
				draw_circle(pv, w * 0.9, col)
			"dome":
				draw_arc(pt(c, u, 0.0, 0.1), u * 0.75, PI, TAU, 24, col, w, true)
				draw_line(pt(c, u, -0.75, 0.1), pt(c, u, 0.75, 0.1), col, w)
				draw_line(pt(c, u, -0.45, 0.4), pt(c, u, -0.6, 0.78), col, w)
				draw_line(pt(c, u, 0.0, 0.45), pt(c, u, 0.0, 0.88), col, w)
				draw_line(pt(c, u, 0.45, 0.4), pt(c, u, 0.6, 0.78), col, w)

	# Машина сверху (перед — вверх): подсвечена та часть, которой управляет кнопка
	func car_icon(c: Vector2, u: float, part: String, col: Color) -> void:
		var w := maxf(1.5, u * 0.13)
		var hi := Color(1.0, 0.8, 0.3, 1.0) if active else Color(1, 1, 1, 0.55)
		var parts := {
			"hood": Rect2(-0.5, -0.96, 1.0, 0.55),
			"trunk": Rect2(-0.5, 0.42, 1.0, 0.54),
			"fl": Rect2(-0.84, -0.34, 0.42, 0.42),
			"fr": Rect2(0.42, -0.34, 0.42, 0.42),
			"rl": Rect2(-0.84, 0.1, 0.42, 0.38),
			"rr": Rect2(0.42, 0.1, 0.42, 0.38),
		}
		var pr: Rect2 = parts.get(part, Rect2())
		rr(Rect2(c + pr.position * u, pr.size * u), hi, u * 0.1, true)
		rr(Rect2(pt(c, u, -0.55, -1.0), Vector2(1.1, 2.0) * u), col, u * 0.34, false, w)
		draw_line(pt(c, u, -0.42, -0.4), pt(c, u, 0.42, -0.4), col, w)
		draw_line(pt(c, u, -0.42, 0.4), pt(c, u, 0.42, 0.4), col, w)

	func moon_poly(c: Vector2, u: float) -> PackedVector2Array:
		var ro := 0.82
		var o2 := Vector2(0.45, -0.22)
		var r2 := 0.7
		var poly_pts := PackedVector2Array()
		for i in 49:
			var a := TAU * float(i) / 48.0
			var p := Vector2(cos(a), sin(a)) * ro
			if p.distance_to(o2) >= r2:
				poly_pts.append(c + p * u)
		var inner := PackedVector2Array()
		for i in 49:
			var a2 := TAU * float(i) / 48.0
			var q := o2 + Vector2(cos(a2), sin(a2)) * r2
			if q.length() <= ro:
				inner.append(c + q * u)
		inner.reverse()
		poly_pts.append_array(inner)
		return poly_pts


# Прямоугольная полупрозрачная кнопка как в видео: USE, Сидеть, Прыжок, В машину и педали
class PadBtn extends RoundBtn:
	var pressed := false:
		set(v):
			if v != pressed:
				pressed = v
				queue_redraw()
	var glow := false:
		set(v):
			if v != glow:
				glow = v
				queue_redraw()
	var level := 0.0:
		set(v):
			if absf(v - level) > 0.004:
				level = v
				queue_redraw()
	var pedal := false
	var accent := Color(1, 1, 1, 1)
	var font_px := 26

	func setup_rect(sw: float, sh: float, is_pedal := false) -> void:
		big = true
		pedal = is_pedal
		diam = minf(sw, sh)
		size = Vector2(sw, sh)

	func hit(p: Vector2) -> bool:
		return get_global_rect().grow(8.0).has_point(p)

	func _draw() -> void:
		var rc := Rect2(Vector2.ZERO, size)
		var bg := Color(0.62, 0.66, 0.74, 0.16)
		var bd := Color(1, 1, 1, 0.22)
		if pressed:
			bg = Color(1, 1, 1, 0.30)
			bd = Color(1, 1, 1, 0.55)
		if glow:
			bg = Color(1.0, 0.85, 0.35, 0.26)
			bd = Color(1.0, 0.85, 0.35, 0.85)
		rr(rc, bg, 10.0, true)
		rr(rc, bd, 10.0, false, 2.0)
		if pedal:
			draw_icon(Vector2(size.x * 0.5, size.y * 0.66), size.x * 0.30, Color(1, 1, 1, 0.22))
			if level > 0.01:
				var fh := (size.y - 8.0) * level
				var top := size.y - 4.0 - fh
				rr(Rect2(4.0, top, size.x - 8.0, fh), Color(accent.r, accent.g, accent.b, 0.34), 8.0, true)
				draw_line(Vector2(4.0, top), Vector2(size.x - 4.0, top), Color(0.35, 0.95, 0.45, 0.95), 3.0)
		var f := get_theme_default_font()
		var ty := size.y * (0.2 if pedal else 0.5) + font_px * 0.36
		draw_string_outline(f, Vector2(0.0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_px, 6, Color(0, 0, 0, 0.7))
		draw_string(f, Vector2(0.0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_px, Color(1, 1, 1, 0.97))


# Экранный руль (как в видео): палец вращает обод, отпустил — руль возвращается
class WheelPad extends Control:
	var angle := 0.0:
		set(v):
			if absf(v - angle) > 0.002:
				angle = v
				queue_redraw()
	var held := false:
		set(v):
			if v != held:
				held = v
				queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 6.0
		var a := 0.50 if held else 0.38
		var rim := Color(0.09, 0.10, 0.12, a)
		var edge := Color(1, 1, 1, 0.16)
		draw_arc(c, r - 13.0, 0.0, TAU, 72, rim, 26.0, true)
		draw_arc(c, r, 0.0, TAU, 72, edge, 2.0, true)
		draw_arc(c, r - 26.0, 0.0, TAU, 72, edge, 2.0, true)
		for base: float in [0.0, PI, PI * 0.5]:
			var d := Vector2(cos(base + angle), sin(base + angle))
			draw_line(c + d * r * 0.16, c + d * (r - 24.0), rim, 24.0, true)
		draw_circle(c, r * 0.20, Color(0.09, 0.10, 0.12, a + 0.06))
		draw_arc(c, r * 0.20, 0.0, TAU, 32, edge, 2.0, true)
		var t := Vector2(cos(angle - PI * 0.5), sin(angle - PI * 0.5))
		draw_line(c + t * (r - 26.0), c + t * r, Color(1, 1, 1, 0.75), 5.0)


# Коробка передач: H-схема 1-3-5 / 2-4-R, как в видео
class ShiftPad extends Control:
	var knob := Vector2.ZERO:
		set(v):
			if not v.is_equal_approx(knob):
				knob = v
				queue_redraw()
	var gear := 0:
		set(v):
			if v != gear:
				gear = v
				queue_redraw()
	var held := false

	func home(g: int) -> Vector2:
		match g:
			1: return Vector2(-1, -1)
			2: return Vector2(-1, 1)
			3: return Vector2(0, -1)
			4: return Vector2(0, 1)
			5: return Vector2(1, -1)
			-1: return Vector2(1, 1)
		return Vector2.ZERO

	func gp(n: Vector2) -> Vector2:
		return size * 0.5 + Vector2(n.x * (size.x * 0.5 - 32.0), n.y * (size.y * 0.5 - 30.0))

	func _draw() -> void:
		var lc := Color(1, 1, 1, 0.42)
		draw_line(gp(Vector2(-1, -1)), gp(Vector2(-1, 1)), lc, 2.0)
		draw_line(gp(Vector2(1, -1)), gp(Vector2(1, 1)), lc, 2.0)
		draw_line(gp(Vector2(0, -1)), gp(Vector2(0, 1)), lc, 2.0)
		draw_line(gp(Vector2(-1, 0)), gp(Vector2(1, 0)), lc, 2.0)
		var f := get_theme_default_font()
		for g: int in [1, 2, 3, 4, 5, -1, 0]:
			var p := gp(home(g))
			var cur: bool = (g == gear)
			draw_circle(p, 23.0, Color(0.55, 0.58, 0.62, 0.55 if cur else 0.30))
			if cur:
				draw_arc(p, 23.0, 0.0, TAU, 28, Color(1.0, 0.85, 0.35, 0.95), 3.0, true)
			var s := "R" if g == -1 else ("N" if g == 0 else str(g))
			var col := Color(0.35, 0.9, 0.4, 1.0)
			if g == -1:
				col = Color(0.95, 0.35, 0.3, 1.0)
			elif g == 0:
				col = Color(0.85, 0.85, 0.88, 1.0)
			draw_string(f, Vector2(p.x - 20.0, p.y + 8.0), s, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 23, col)
		if held:
			draw_circle(gp(knob), 19.0, Color(1, 1, 1, 0.55))
			draw_arc(gp(knob), 19.0, 0.0, TAU, 24, Color(1, 1, 1, 0.9), 2.0, true)


# Прицел по центру экрана
class Crosshair extends Control:
	var hot := false:
		set(v):
			if v != hot:
				hot = v
				queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var s := 9.0 if hot else 5.0
		var col := Color(1.0, 0.85, 0.3, 1.0) if hot else Color(1, 1, 1, 0.95)
		draw_rect(Rect2(c - Vector2(s, s) * 0.5 - Vector2(1.5, 1.5), Vector2(s + 3.0, s + 3.0)), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), col)


# Панель управления магнитолой (появляется сверху по центру экрана)
class RadioPad extends Control:
	var title := ""
	var info := ""
	var on := false
	var vol := 0.5
	var van_style := false
	var flash_id := ""
	var flash_t := 0.0
	var rects := {}

	func _init() -> void:
		size = Vector2(440, 236)
		rects = {
			"close": Rect2(384, 4, 52, 42),
			"prev": Rect2(18, 122, 112, 56),
			"power": Rect2(144, 122, 152, 56),
			"next": Rect2(310, 122, 112, 56),
			"vol_dn": Rect2(18, 188, 58, 40),
			"bar": Rect2(88, 188, 264, 40),
			"vol_up": Rect2(364, 188, 58, 40)}

	func hit(p: Vector2) -> String:
		for k in rects:
			if (rects[k] as Rect2).grow(3.0).has_point(p):
				return k
		return ""

	func bar_value(p: Vector2) -> float:
		var r: Rect2 = rects["bar"]
		return clampf((p.x - r.position.x - 14.0) / (r.size.x - 28.0), 0.0, 1.0)

	func set_state(t: String, i: String, is_on: bool, v: float, van_look: bool) -> void:
		if t != title or i != info or is_on != on or not is_equal_approx(v, vol) or van_look != van_style:
			title = t
			info = i
			on = is_on
			vol = v
			van_style = van_look
			queue_redraw()

	func poke(id: String) -> void:
		flash_id = id
		flash_t = 0.16
		queue_redraw()

	func _process(delta: float) -> void:
		if flash_t > 0.0:
			flash_t -= delta
			if flash_t <= 0.0:
				flash_id = ""
			queue_redraw()

	func fit(f: Font, t: String, px: int, max_w: float) -> String:
		if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= max_w:
			return t
		var n := t.length()
		while n > 1 and f.get_string_size(t.left(n) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > max_w:
			n -= 1
		return t.left(n) + "…"

	func box_style(col: Color, rad: int, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(rad)
		sb.border_color = border
		sb.set_border_width_all(bw)
		return sb

	func button(id: String, lit: bool) -> void:
		var r: Rect2 = rects[id]
		var col := Color(1, 1, 1, 0.10)
		if lit:
			col = Color(1.0, 0.72, 0.25, 0.95)
		if flash_id == id:
			col = col.lightened(0.3) if lit else Color(1, 1, 1, 0.28)
		draw_style_box(box_style(col, 14), r)

	func _draw() -> void:
		var f := get_theme_default_font()
		var acc := Color(0.45, 0.85, 1.0) if van_style else Color(1.0, 0.7, 0.2)
		draw_style_box(box_style(Color(0.05, 0.05, 0.07, 0.88), 18, Color(1, 1, 1, 0.2), 1), Rect2(Vector2.ZERO, size))
		draw_string(f, Vector2(22, 30), "МАГНИТОЛА", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.55))
		draw_string(f, Vector2(120, 30), "Громкость %d%%" % int(round(vol * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, 250, 15, Color(1, 1, 1, 0.55))
		var cc: Vector2 = (rects["close"] as Rect2).get_center()
		draw_line(cc + Vector2(-8, -8), cc + Vector2(8, 8), Color(1, 1, 1, 0.85), 3.0, true)
		draw_line(cc + Vector2(-8, 8), cc + Vector2(8, -8), Color(1, 1, 1, 0.85), 3.0, true)
		# дисплей
		draw_style_box(box_style(Color(0.02, 0.035, 0.06, 1.0), 10, Color(acc.r, acc.g, acc.b, 0.35), 1), Rect2(18, 50, 404, 62))
		draw_string(f, Vector2(32, 84), fit(f, title, 26, 376), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, acc if on else Color(1, 1, 1, 0.38))
		draw_string(f, Vector2(32, 104), fit(f, info, 15, 376), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.55))
		# перемотка и питание
		var ink := Color(1, 1, 1, 0.92) if on else Color(1, 1, 1, 0.35)
		button("prev", false)
		var pc: Vector2 = (rects["prev"] as Rect2).get_center()
		draw_rect(Rect2(pc.x - 17, pc.y - 13, 4, 26), ink)
		draw_colored_polygon(PackedVector2Array([pc + Vector2(16, -13), pc + Vector2(16, 13), pc + Vector2(-9, 0)]), ink)
		button("next", false)
		var nc: Vector2 = (rects["next"] as Rect2).get_center()
		draw_rect(Rect2(nc.x + 13, nc.y - 13, 4, 26), ink)
		draw_colored_polygon(PackedVector2Array([nc + Vector2(-16, -13), nc + Vector2(-16, 13), nc + Vector2(9, 0)]), ink)
		button("power", on)
		var wc: Vector2 = (rects["power"] as Rect2).get_center()
		var pcol := Color(0.17, 0.1, 0.02) if on else Color(1, 1, 1, 0.92)
		var ic := wc + Vector2(-56, 0)
		draw_arc(ic + Vector2(0, 2), 12.0, deg_to_rad(-55.0), deg_to_rad(235.0), 24, pcol, 3.5, true)
		draw_line(ic + Vector2(0, -14), ic + Vector2(0, -1), pcol, 3.5, true)
		draw_string(f, Vector2(wc.x - 36, wc.y + 6), "Выключить" if on else "Включить", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, pcol)
		# громкость
		button("vol_dn", false)
		var mc: Vector2 = (rects["vol_dn"] as Rect2).get_center()
		draw_line(mc + Vector2(-9, 0), mc + Vector2(9, 0), Color(1, 1, 1, 0.92), 3.5, true)
		button("vol_up", false)
		var uc: Vector2 = (rects["vol_up"] as Rect2).get_center()
		draw_line(uc + Vector2(-9, 0), uc + Vector2(9, 0), Color(1, 1, 1, 0.92), 3.5, true)
		draw_line(uc + Vector2(0, -9), uc + Vector2(0, 9), Color(1, 1, 1, 0.92), 3.5, true)
		var br: Rect2 = rects["bar"]
		var x0 := br.position.x + 14.0
		var x1 := br.end.x - 14.0
		var cy := br.get_center().y
		draw_line(Vector2(x0, cy), Vector2(x1, cy), Color(1, 1, 1, 0.18), 7.0, true)
		draw_line(Vector2(x0, cy), Vector2(lerpf(x0, x1, vol), cy), acc, 7.0, true)
		draw_circle(Vector2(lerpf(x0, x1, vol), cy), 12.0, Color(0.95, 0.96, 0.98))
		draw_circle(Vector2(lerpf(x0, x1, vol), cy), 5.0, acc)


# Деньги и сытость в углу экрана
class StatusPad extends Control:
	var money := 0
	var satiety := 100.0
	var blink := 0.0

	func _init() -> void:
		size = Vector2(300, 54)
		position = Vector2(40, 164)

	func set_state(m: int, s: float) -> void:
		if m != money or absf(s - satiety) > 0.4:
			money = m
			satiety = s
			queue_redraw()

	func _process(delta: float) -> void:
		if satiety < 20.0:
			blink += delta
			queue_redraw()

	func _draw() -> void:
		var f := get_theme_default_font()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.07, 0.62)
		sb.set_corner_radius_all(14)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		draw_string(f, Vector2(14, 34), "%d ₽" % money, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.85, 0.35))
		var col := Color(0.45, 0.85, 0.45)
		if satiety < 40.0:
			col = Color(0.95, 0.75, 0.25)
		if satiety < 20.0:
			col = Color(0.95, 0.3, 0.25) if fmod(blink, 1.0) < 0.6 else Color(0.6, 0.2, 0.2)
		draw_string(f, Vector2(130, 22), "Сытость", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.7))
		draw_rect(Rect2(130, 30, 156, 10), Color(1, 1, 1, 0.16))
		draw_rect(Rect2(130, 30, 156.0 * clampf(satiety / 100.0, 0.0, 1.0), 10), col)


# Окно покупки еды у окошка
class ShopPad extends Control:
	var title := ""
	var sub := ""
	var line := ""
	var items: Array = []
	var money := 0
	var satiety := 0.0
	var flash_id := ""
	var flash_t := 0.0
	var rects := {}
	var cigs := 0
	var row_h := 68.0
	const HEAD := 100.0
	const FOOT := 78.0

	func setup(def: Dictionary, menu: Array, hours: String) -> void:
		title = str(def["name"])
		sub = "%s  •  открыто %s" % [str(def["seller"]), hours]
		items = menu
		row_h = 68.0 if items.size() <= 6 else 58.0
		size = Vector2(700, HEAD + row_h * items.size() + FOOT)
		rects = {"close": Rect2(size.x - 62, 10, 52, 46)}
		for i in items.size():
			rects["buy%d" % i] = Rect2(size.x - 150, HEAD + i * row_h + (row_h - 46.0) * 0.5, 130, 46)
		queue_redraw()

	func set_line(t: String) -> void:
		line = t
		queue_redraw()

	func set_state(m: int, s: float) -> void:
		if m != money or absf(s - satiety) > 0.4:
			money = m
			satiety = s
			queue_redraw()

	func poke(id: String) -> void:
		flash_id = id
		flash_t = 0.18
		queue_redraw()

	func _process(delta: float) -> void:
		if flash_t > 0.0:
			flash_t -= delta
			if flash_t <= 0.0:
				flash_id = ""
			queue_redraw()

	# бутылка светлого пива: зелёное стекло, этикетка с красной звездой
	func draw_beer_icon(c: Vector2) -> void:
		var g := Color(0.1, 0.5, 0.2)
		var gd := Color(0.05, 0.32, 0.13)
		draw_rect(Rect2(c.x - 9, c.y - 2, 18, 26), g)
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 9, c.y - 2), Vector2(c.x - 3.5, c.y - 14), Vector2(c.x + 3.5, c.y - 14), Vector2(c.x + 9, c.y - 2)]), g)
		draw_rect(Rect2(c.x - 3.5, c.y - 22, 7, 9), g)
		draw_rect(Rect2(c.x - 4.5, c.y - 25, 9, 4), gd)
		draw_rect(Rect2(c.x - 7, c.y + 4, 14, 14), Color(0.93, 0.93, 0.88))
		draw_rect(Rect2(c.x - 7, c.y + 11.5, 14, 3.5), gd)
		var st := PackedVector2Array()
		for k in 10:
			var r := 3.4 if k % 2 == 0 else 1.4
			var a := -PI * 0.5 + k * PI / 5.0
			st.append(Vector2(c.x + cos(a) * r, c.y + 8.0 + sin(a) * r))
		draw_colored_polygon(st, Color(0.85, 0.12, 0.12))
		draw_rect(Rect2(c.x - 6.5, c.y - 1, 2, 20), Color(1, 1, 1, 0.16))

	# пачка сигарет King Size: длинные сигареты с оранжевым фильтром торчат из пачки
	func draw_cigs_icon(c: Vector2) -> void:
		for k in 4:
			var x := c.x - 11.5 + k * 6.5
			var top := c.y - 24.0 + (k % 2) * 3.0
			draw_rect(Rect2(x, top + 7.0, 5, 16), Color(0.96, 0.96, 0.94))
			draw_rect(Rect2(x, top, 5, 8), Color(0.85, 0.58, 0.28))
		draw_rect(Rect2(c.x - 13, c.y - 4, 26, 28), Color(0.95, 0.95, 0.93))
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 13, c.y + 11), Vector2(c.x + 13, c.y + 2), Vector2(c.x + 13, c.y + 24), Vector2(c.x - 13, c.y + 24)]), Color(0.72, 0.7, 0.67))
		draw_line(Vector2(c.x - 13, c.y + 11), Vector2(c.x + 13, c.y + 2), Color(0.8, 0.65, 0.3), 1.6, true)
		draw_rect(Rect2(c.x - 13, c.y - 4, 26, 28), Color(0, 0, 0, 0.3), false, 1.0)

	func hit(p: Vector2) -> String:
		for k in rects:
			if (rects[k] as Rect2).grow(3.0).has_point(p):
				return k
		return ""

	func _draw() -> void:
		var f := get_theme_default_font()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.06, 0.08, 0.95)
		sb.set_corner_radius_all(20)
		sb.border_color = Color(1, 1, 1, 0.2)
		sb.set_border_width_all(1)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		draw_string(f, Vector2(24, 46), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 1, 1))
		draw_string(f, Vector2(24, 70), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.55))
		draw_string(f, Vector2(24, 92), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48, 17, Color(1.0, 0.8, 0.35))
		var cc: Vector2 = (rects["close"] as Rect2).get_center()
		draw_line(cc + Vector2(-9, -9), cc + Vector2(9, 9), Color(1, 1, 1, 0.85), 3.0, true)
		draw_line(cc + Vector2(-9, 9), cc + Vector2(9, -9), Color(1, 1, 1, 0.85), 3.0, true)
		for i in items.size():
			var it: Array = items[i]
			var y0 := HEAD + i * row_h
			var kind: String = str(it[4]) if it.size() > 4 else "food"
			draw_line(Vector2(20, y0), Vector2(size.x - 20, y0), Color(1, 1, 1, 0.1), 1.0)
			var can: bool = money >= int(it[2]) and (kind != "food" or satiety < 97.0)
			var info := str(it[1])
			if kind == "cigs":
				info += "  •  в кармане: %d шт." % cigs
			else:
				info += "  •  сытость +%d" % int(it[3])
			draw_string(f, Vector2(24, y0 + row_h * 0.44), "%d. %s" % [i + 1, str(it[0])], HORIZONTAL_ALIGNMENT_LEFT, 330, 21, Color(1, 1, 1))
			draw_string(f, Vector2(24, y0 + row_h * 0.765), info, HORIZONTAL_ALIGNMENT_LEFT, 330, 14, Color(1, 1, 1, 0.5))
			if kind == "beer":
				draw_beer_icon(Vector2(size.x - 308, y0 + row_h * 0.5))
			elif kind == "cigs":
				draw_cigs_icon(Vector2(size.x - 308, y0 + row_h * 0.5))
			draw_string(f, Vector2(size.x - 280, y0 + row_h * 0.59), "%d ₽" % int(it[2]), HORIZONTAL_ALIGNMENT_RIGHT, 110, 22, Color(1.0, 0.85, 0.35))
			var br: Rect2 = rects["buy%d" % i]
			var bc := Color(1.0, 0.72, 0.25, 0.95) if can else Color(1, 1, 1, 0.1)
			if flash_id == "buy%d" % i:
				bc = bc.lightened(0.3)
			var bs := StyleBoxFlat.new()
			bs.bg_color = bc
			bs.set_corner_radius_all(12)
			draw_style_box(bs, br)
			var lab := "Купить" if can else ("Мало денег" if money < int(it[2]) else "Сыт")
			draw_string(f, Vector2(br.position.x, br.position.y + 30), lab, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 18, Color(0.15, 0.09, 0.02) if can else Color(1, 1, 1, 0.4))
		var fy := size.y - FOOT
		draw_line(Vector2(20, fy), Vector2(size.x - 20, fy), Color(1, 1, 1, 0.1), 1.0)
		draw_string(f, Vector2(24, fy + 46), "У тебя: %d ₽" % money, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.85, 0.35))
		draw_string(f, Vector2(330, fy + 32), "Сытость %d%%" % int(round(satiety)), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.7))
		draw_rect(Rect2(330, fy + 42, 266, 12), Color(1, 1, 1, 0.16))
		draw_rect(Rect2(330, fy + 42, 266.0 * clampf(satiety / 100.0, 0.0, 1.0), 12), Color(0.45, 0.85, 0.45))


func make_btn(layer: Node, id: String, text: String, icon: String, d: float, big := false, ring := COL_RING) -> void:
	var b := RoundBtn.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.text = text
	b.icon = icon
	b.ring = ring
	b.setup(d, big)
	layer.add_child(b)
	buttons[id] = b


func make_panel(parent: Node, radius: int, bg: Color, border := Color(1, 1, 1, 0.45), bw := 3) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func hud_label(parent: Node, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


# Ряды справа сверху прижаты к правому краю, скрытые кнопки не оставляют дыр


func button_at(p: Vector2) -> String:
	for id in buttons:
		var b := buttons[id] as RoundBtn
		if b.visible and b.hit(p):
			return id
	return ""


# ---------------------------------------------------------------- физика и КПП

func torque(r: float) -> float:
	var x := (r - sp_tq_c) / sp_tq_w
	return maxf(sp_tq * (1.0 - x * x), sp_tq_min)


func auto_shift(wheel_geared: float, throttle: float, delta: float) -> void:
	shift_cd -= delta
	if gear < 1 or shift_cd > 0.0:
		return
	if gear < 5 and rpm > sp_up and throttle > 0.0:
		gear += 1
		shift_cd = 0.5
	elif gear > 1 and wheel_geared < sp_down:
		gear -= 1
		shift_cd = 0.5


const BLUR_MAX := 24
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 rects[24];
uniform vec4 infos[24];
uniform int count = 0;
uniform vec2 view_size = vec2(1280.0, 720.0);
uniform float blur_px = 3.5;
uniform vec4 tint : source_color = vec4(0.04, 0.05, 0.07, 0.24);
void fragment() {
	vec2 p = UV * view_size;
	float a = 0.0;
	for (int i = 0; i < 24; i++) {
		if (i >= count) { break; }
		vec4 r = rects[i];
		vec2 hs = r.zw * 0.5;
		vec2 q = p - (r.xy + hs);
		float d;
		if (infos[i].x > 0.5) {
			d = length(q) - hs.x;
		} else {
			vec2 e = abs(q) - hs + vec2(infos[i].y);
			d = length(max(e, vec2(0.0))) + min(max(e.x, e.y), 0.0) - infos[i].y;
		}
		a = max(a, 1.0 - smoothstep(-1.0, 0.5, d));
	}
	if (a <= 0.0) { discard; }
	vec2 px = vec2(1.0) / view_size * blur_px;
	vec3 c = vec3(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			c += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px, 1.0).rgb;
		}
	}
	c = mix(c / 9.0, tint.rgb, tint.a);
	COLOR = vec4(c, a);
}
"""


func update_blur() -> void:
	if blur_mat == null or cfg == null or not cfg.blur:
		return
	var rects := PackedVector4Array()
	var infos := PackedVector4Array()
	rects.resize(BLUR_MAX)
	infos.resize(BLUR_MAX)
	var n := 0
	var panel_open := more_open and more_panel.visible
	for id in buttons:
		if n >= BLUR_MAX:
			break
		var b := buttons[id] as RoundBtn
		if not b.visible or (panel_open and MORE_IDS.has(id)):
			continue
		if b is PadBtn:
			var r := b.get_global_rect()
			rects[n] = Vector4(r.position.x, r.position.y, r.size.x, r.size.y)
			infos[n] = Vector4(0.0, 10.0, 0.0, 0.0)
		else:
			var c := b.global_position + b.ccenter()
			var rd := b.diam * 0.5
			rects[n] = Vector4(c.x - rd, c.y - rd, rd * 2.0, rd * 2.0)
			infos[n] = Vector4(1.0, 0.0, 0.0, 0.0)
		n += 1
	if info_panel.visible and n < BLUR_MAX:
		var ir := info_panel.get_global_rect()
		rects[n] = Vector4(ir.position.x, ir.position.y, ir.size.x, ir.size.y)
		infos[n] = Vector4(0.0, 14.0, 0.0, 0.0)
		n += 1
	if panel_open and n < BLUR_MAX:
		var mr := more_panel.get_global_rect()
		rects[n] = Vector4(mr.position.x, mr.position.y, mr.size.x, mr.size.y)
		infos[n] = Vector4(0.0, 18.0, 0.0, 0.0)
		n += 1
	blur_mat.set_shader_parameter("rects", rects)
	blur_mat.set_shader_parameter("infos", infos)
	blur_mat.set_shader_parameter("count", n)


func make_pad(layer: Node, id: String, text: String, w: float, h: float, fpx := 26, is_pedal := false, icon := "", accent := Color(1, 1, 1)) -> void:
	var b := PadBtn.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.text = text
	b.icon = icon
	b.font_px = fpx
	b.accent = accent
	b.setup_rect(w, h, is_pedal)
	layer.add_child(b)
	buttons[id] = b


func outlined(l: Label, px := 7) -> void:
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", px)


const DRUNK_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
uniform float t = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float a = amount;
	// волны: картинка «дышит» и плывёт
	vec2 w = vec2(sin(uv.y * 9.0 + t * 1.7) + sin(uv.y * 23.0 - t * 2.3) * 0.4, cos(uv.x * 7.0 + t * 1.3) + sin(uv.x * 19.0 + t * 1.9) * 0.4);
	uv += w * 0.0045 * a;
	// пульсирующий зум к краям
	uv = 0.5 + (uv - 0.5) * (1.0 - 0.02 * a * (0.5 + 0.5 * sin(t * 0.9)));
	// двоение: вторая копия уходит в сторону и качается
	vec2 off = vec2(sin(t * 0.6) * 0.016, sin(t * 0.43 + 1.0) * 0.007) * a;
	float r = length(c);
	// хроматика растёт к краям
	vec2 ca = c * (0.012 * a) * (0.4 + r * 2.0);
	vec3 s0;
	s0.r = textureLod(screen_tex, uv + ca, 0.0).r;
	s0.g = textureLod(screen_tex, uv, 0.0).g;
	s0.b = textureLod(screen_tex, uv - ca, 0.0).b;
	vec3 s1 = textureLod(screen_tex, uv + off, 0.0).rgb;
	vec3 s2 = textureLod(screen_tex, uv - off * 0.8, 0.0).rgb;
	vec3 blur = textureLod(screen_tex, uv, 2.0 + 2.0 * a).rgb;
	vec3 col = mix(s0, (s1 + s2) * 0.5, clamp(0.35 * a, 0.0, 0.6));
	// расфокус: сильнее к краям
	col = mix(col, blur, clamp((0.18 + r * 0.9) * a * 0.9, 0.0, 0.85));
	// тёплый «хмельной» оттенок и пульсирующая виньетка
	col *= mix(vec3(1.0), vec3(1.05, 1.0, 0.9), clamp(a * 0.5, 0.0, 1.0));
	float vig = smoothstep(0.35, 0.95, r) * (0.45 + 0.2 * sin(t * 1.1)) * clamp(a, 0.0, 1.4);
	col *= 1.0 - vig;
	COLOR = vec4(col, 1.0);
}
"""

var drunk_rect: ColorRect
var drunk_mat: ShaderMaterial


func build_drunk_fx() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DrunkFX"
	layer.layer = 0      # под HUD: кнопки остаются чёткими
	add_child(layer)
	drunk_rect = ColorRect.new()
	drunk_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drunk_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = DRUNK_SHADER
	drunk_mat = ShaderMaterial.new()
	drunk_mat.shader = sh
	drunk_rect.material = drunk_mat
	drunk_rect.visible = false
	layer.add_child(drunk_rect)


func update_drunk_fx() -> void:
	if drunk_rect == null:
		return
	var a: float = smoker.screen_amount()
	drunk_rect.visible = a > 0.01 and not in_menu
	if drunk_rect.visible:
		drunk_mat.set_shader_parameter("amount", a)
		drunk_mat.set_shader_parameter("t", smoker.buzz_t)


func build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	build_drunk_fx()
	# лёгкий блюр игры под кнопками и панелями (один проход на весь HUD)
	blur_rect = ColorRect.new()
	blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bsh := Shader.new()
	bsh.code = BLUR_SHADER
	blur_mat = ShaderMaterial.new()
	blur_mat.shader = bsh
	blur_rect.material = blur_mat
	layer.add_child(blur_rect)
	# стик слева (пешком — ходьба)
	joy = StickPad.new()
	joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy.size = Vector2(230, 230)
	layer.add_child(joy)
	# экранный руль и коробка (в машине)
	wheel_pad = WheelPad.new()
	wheel_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_pad.size = Vector2(310, 310)
	layer.add_child(wheel_pad)
	shift_pad = ShiftPad.new()
	shift_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shift_pad.size = Vector2(240, 170)
	layer.add_child(shift_pad)
	crosshair = Crosshair.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.size = Vector2(40, 40)
	layer.add_child(crosshair)
	# панель с показаниями (слева сверху)
	info_panel = make_panel(layer, 14, Color(0.07, 0.07, 0.08, 0.40), Color(1, 1, 1, 0.14), 1)
	info_panel.size = Vector2(300, 100)
	lbl_place = hud_label(info_panel, 20, Color(1.0, 0.83, 0.32))
	lbl_speed = hud_label(info_panel, 28, Color(0.96, 0.96, 0.96))
	lbl_gear = hud_label(info_panel, 19, Color(0.82, 0.82, 0.84))
	lbl_place.visible = false
	lbl_speed.position = Vector2(16, 8)
	lbl_speed.size = Vector2(270, 38)
	lbl_gear.position = Vector2(16, 44)
	lbl_gear.size = Vector2(270, 28)
	lbl_rpm = hud_label(info_panel, 13, Color(0.7, 0.7, 0.72))
	lbl_rpm.text = "ОБОРОТЫ"
	lbl_rpm.position = Vector2(16, 72)
	lbl_rpm.size = Vector2(80, 20)
	bar_rpm = ProgressBar.new()
	bar_rpm.max_value = 6500
	bar_rpm.show_percentage = false
	bar_rpm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(1, 1, 1, 0.16)
	sb_bg.set_corner_radius_all(4)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = Color(0.96, 0.62, 0.16)
	sb_fill.set_corner_radius_all(4)
	bar_rpm.add_theme_stylebox_override("background", sb_bg)
	bar_rpm.add_theme_stylebox_override("fill", sb_fill)
	bar_rpm.position = Vector2(96, 78)
	bar_rpm.size = Vector2(188, 8)
	info_panel.add_child(bar_rpm)
	lbl_warn = hud_label(layer, 20, Color(1.0, 0.42, 0.36))
	outlined(lbl_warn, 6)
	# часы, подсказки, название цели под прицелом
	lbl_clock = hud_label(layer, 26, Color(1, 1, 1, 0.95))
	outlined(lbl_clock)
	lbl_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hint = hud_label(layer, 26, Color(1.0, 0.78, 0.25))
	outlined(lbl_hint, 8)
	lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_aim = hud_label(layer, 28, Color(1.0, 0.82, 0.25))
	outlined(lbl_aim, 8)
	lbl_aim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_big_gear = hud_label(layer, 50, Color(1, 1, 1, 0.95))
	outlined(lbl_big_gear, 8)
	lbl_big_gear.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# панель «Ещё»
	more_panel = make_panel(layer, 18, Color(0.06, 0.06, 0.07, 0.5), Color(1, 1, 1, 0.18), 1)
	more_panel.visible = false
	# верхний ряд
	make_btn(layer, "zoom", "Зум", "zoom", 62)
	make_btn(layer, "view", "Камера", "camera", 62)
	make_btn(layer, "lights", "Фары", "bulb", 62)
	(buttons["lights"] as RoundBtn).visible = false    # кнопка убрана (фары включаются сами ночью, клавиша L работает)
	make_btn(layer, "more", "Ещё", "dots", 62)
	make_btn(layer, "map", "Карта", "map", 62)
	make_btn(layer, "menu", "Меню", "pause", 62)
	# кнопки автомата (в режиме АКПП вместо коробки)
	make_btn(layer, "gear_down", "R", "down", 76, true)
	make_btn(layer, "gear_up", "D", "up", 76, true)
	# большие прозрачные кнопки как в видео
	make_pad(layer, "use", "Действие", 170, 92, 25)
	make_pad(layer, "exit", "В машину", 150, 92, 24)
	make_pad(layer, "jump", "Прыжок", 140, 108, 26)
	make_pad(layer, "crouch", "Сидеть", 128, 92, 24)
	make_pad(layer, "smoke", "Закурить", 150, 80, 22)
	make_btn(layer, "run", "Бег", "run", 88, true, COL_RED)
	make_pad(layer, "clutch", "Сцеп.", 92, 230, 24, true, "pedal_clutch", Color(0.55, 0.7, 1.0))
	make_pad(layer, "brake", "Тормоз", 110, 180, 24, true, "pedal_brake", Color(1.0, 0.4, 0.35))
	make_pad(layer, "gas", "Газ", 100, 240, 24, true, "pedal_gas", Color(1.0, 0.8, 0.3))
	# содержимое «Ещё»
	make_btn(layer, "reset", "Сброс", "reset", 50)
	make_btn(layer, "night", "Ночь", "moon", 50)
	make_btn(layer, "sound", "Звук", "speaker", 50)
	make_btn(layer, "radio", "Радио", "note", 50)
	make_btn(layer, "awd", "4x4", "grid4", 50)
	make_btn(layer, "trans", "МКПП", "glyph:M", 50)
	make_btn(layer, "hbrake", "Ручник", "glyph:P", 50)
	for spec in [
			["d_fl", "Водитель", "car:fl"], ["d_fr", "Пассажир", "car:fr"],
			["d_rl", "Зад лев.", "car:rl"], ["d_rr", "Зад прав.", "car:rr"],
			["hood", "Капот", "car:hood"], ["trunk", "Багажник", "car:trunk"],
			["turn_l", "Лев. пов.", "turn_l"], ["turn_r", "Прав. пов.", "turn_r"],
			["hazard", "Аварийка", "hazard"], ["wipers", "Дворники", "wiper"],
			["dome", "Салон", "dome"]]:
		make_btn(layer, spec[0], spec[1], spec[2], 50)
	for id in MORE_IDS:
		(buttons[id] as RoundBtn).visible = false
	# затемнение при посадке/выходе — поверх всего
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade_rect)
	get_viewport().size_changed.connect(layout_hud)
	layout_hud()
	set_view()


func place(id_or_node, x: float, y: float, w: float, h: float) -> void:
	var n: Control = buttons[id_or_node] if id_or_node is String else id_or_node
	n.position = Vector2(x, y)
	n.size = Vector2(w, h)


func btn_put(id: String, center: Vector2) -> void:
	(buttons[id] as RoundBtn).put(center)


func layout_hud() -> void:
	var s := get_viewport().get_visible_rect().size
	hud_size = s
	if blur_mat:
		blur_mat.set_shader_parameter("view_size", s)
	stick_center = Vector2(215.0, s.y - 175.0)
	joy.position = stick_center - joy.size * 0.5
	info_panel.position = Vector2(40.0, 18.0)
	place(lbl_warn, 40.0, 124.0, 420.0, 30.0)
	place(lbl_clock, s.x * 0.5 - 80.0, 8.0, 160.0, 36.0)
	place(lbl_hint, s.x * 0.5 - 340.0, 50.0, 680.0, 36.0)
	place(lbl_aim, s.x * 0.5 - 260.0, s.y - 175.0, 520.0, 38.0)
	crosshair.position = s * 0.5 - crosshair.size * 0.5
	wheel_center = Vector2(200.0, s.y - 172.0)
	wheel_pad.position = wheel_center - wheel_pad.size * 0.5
	shift_pad.position = Vector2(s.x - 285.0, s.y * 0.5 - 70.0)
	place(lbl_big_gear, shift_pad.position.x - 75.0, shift_pad.position.y + 50.0, 70.0, 66.0)
	if on_foot:
		btn_put("jump", Vector2(s.x - 105.0, s.y - 108.0))
		btn_put("crouch", Vector2(s.x - 258.0, s.y - 86.0))
		btn_put("smoke", Vector2(s.x - 270.0, s.y - 190.0))
		btn_put("use", Vector2(s.x - 418.0, s.y - 86.0))
		btn_put("exit", Vector2(s.x - 585.0, s.y - 86.0))
		btn_put("run", Vector2(s.x - 105.0, s.y - 250.0))
	else:
		btn_put("clutch", Vector2(415.0, s.y - 135.0))
		btn_put("exit", Vector2(s.x * 0.5 - 82.0, s.y - 66.0))
		btn_put("use", Vector2(s.x * 0.5 + 95.0, s.y - 66.0))
		btn_put("brake", Vector2(s.x - 232.0, s.y - 110.0))
		btn_put("gas", Vector2(s.x - 108.0, s.y - 130.0))
		btn_put("gear_down", Vector2(s.x - 215.0, s.y * 0.5 + 15.0))
		btn_put("gear_up", Vector2(s.x - 105.0, s.y * 0.5 + 15.0))
	layout_rows()


# Ряды справа сверху прижаты к правому краю, скрытые кнопки не оставляют дыр
func place_row(ids: Array, x_right: float, y: float) -> void:
	var x := x_right
	for i in range(ids.size() - 1, -1, -1):
		var b := buttons[ids[i]] as RoundBtn
		if not b.visible:
			continue
		b.put(Vector2(x, y))
		x -= 80.0


func layout_rows() -> void:
	var s := hud_size
	place_row(ROW_TOP, s.x - 61.0, 46.0)
	var items: Array = []
	for id in MORE_IDS:
		if (buttons[id] as RoundBtn).visible:
			items.append(id)
	var n := items.size()
	more_panel.visible = more_open and n > 0
	if not more_panel.visible:
		return
	var cols := mini(9, n)
	var rows := ceili(float(n) / float(cols))
	var pw := cols * 80.0 + 16.0
	var ph := rows * 76.0 + 12.0
	var px := s.x - 20.0 - pw
	var py := 98.0
	more_panel.position = Vector2(px, py)
	more_panel.size = Vector2(pw, ph)
	for i in n:
		var b := buttons[items[i]] as RoundBtn
		var col := i % cols
		var row := floori(float(i) / float(cols))
		b.put(Vector2(px + 8.0 + 40.0 + col * 80.0, py + 6.0 + b.diam * 0.5 + 2.0 + row * 76.0))


func refresh_mode_ui() -> void:
	var seated := not on_foot
	for id in CAR_ONLY:
		buttons[id].visible = seated
	buttons["clutch"].visible = seated and not auto_trans
	buttons["gear_up"].visible = seated and auto_trans
	buttons["gear_down"].visible = seated and auto_trans
	for id in FOOT_ONLY:
		buttons[id].visible = on_foot
	buttons["exit"].visible = true
	for id in MORE_IDS:
		var allowed: bool = (seated or not CAR_ONLY.has(id)) and not (seated and car == van and PASSAT_ONLY.has(id))
		if on_foot and DOOR_BTNS.has(id):
			allowed = false    # пешком двери открываем рядом с машиной кнопкой «Действие»
		buttons[id].visible = more_open and allowed
	joy.visible = on_foot
	wheel_pad.visible = seated
	shift_pad.visible = seated and not auto_trans
	lbl_big_gear.visible = seated
	crosshair.visible = on_foot or cockpit
	lbl_rpm.visible = seated
	bar_rpm.visible = seated
	info_panel.visible = seated
	info_panel.size = Vector2(300.0, 100.0)
	var key := "%s|%s|%s|%s|%s" % [on_foot, auto_trans, more_open, hud_size, car == van]
	if key != layout_key:
		layout_key = key
		layout_hud()


func is_down(id: String) -> bool:
	if buttons.has(id) and not (buttons[id] as Control).visible:
		return false
	if fingers.values().has(id):
		return true
	match id:
		"gas": return Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
		"brake": return Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
		"left": return Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
		"right": return Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
		"clutch": return Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_SHIFT)
		"run": return Input.is_physical_key_pressed(KEY_SHIFT)
		"zoom": return Input.is_physical_key_pressed(KEY_B)
	return false


# Педали аналоговые: чем ниже палец на педали, тем сильнее нажатие
func pedal_target(id: String) -> float:
	if not (buttons[id] as Control).visible:
		return 0.0
	for idx in fingers:
		if fingers[idx] == id:
			var rc := (buttons[id] as Control).get_global_rect()
			var fy := rc.get_center().y
			if finger_pos.has(idx):
				fy = (finger_pos[idx] as Vector2).y
			# как в видео: уровень педали = высота пальца на плашке (вверху — выжата, внизу — отпущена)
			return clampf((rc.end.y - fy) / maxf(rc.size.y, 1.0), 0.0, 1.0)
	if is_down(id):
		return 1.0
	return 0.0


func update_stick(p: Vector2) -> void:
	stick_vec = ((p - stick_center) / STICK_R).limit_length(1.0)


func update_wheel(p: Vector2) -> void:
	var v := p - wheel_center
	if v.length() < 28.0:
		return
	var a := v.angle()
	wheel_angle = clampf(wheel_angle + wrapf(a - wheel_last, -PI, PI), -WHEEL_LOCK, WHEEL_LOCK)
	wheel_last = a


# Рычаг H-коробки: между колонками можно ходить только по нейтрали
func update_shift(p: Vector2) -> void:
	var r := shift_pad.get_global_rect()
	var c := r.get_center()
	var kx := clampf((p.x - c.x) / (r.size.x * 0.5 - 32.0), -1.0, 1.0)
	var ky := clampf((p.y - c.y) / (r.size.y * 0.5 - 30.0), -1.0, 1.0)
	if absf(ky) < 0.6:
		shift_col = clampi(roundi(kx), -1, 1)
	if absf(ky) >= 0.3:
		kx = float(shift_col)
	shift_pad.knob = Vector2(kx, ky)
	shift_pad.held = true
	var g := gear
	if absf(ky) < 0.25:
		g = 0
	elif ky <= -0.8:
		g = [1, 3, 5][shift_col + 1]
	elif ky >= 0.8:
		g = [2, 4, -1][shift_col + 1]
	if g != gear:
		shift_to(g)


# Передачу без сцепления не включить (как в настоящей машине)
func shift_to(g: int) -> bool:
	if g == gear:
		return true
	if not auto_trans and g != 0 and engine_on and clutch_v < 0.55:
		flash("Выжми сцепление!", 1.6)
		return false
	gear = g
	return true


func _input(e: InputEvent) -> void:
	if in_menu:
		return
	if shop_open:
		# окно покупки забирает весь ввод, пока открыто
		if e is InputEventKey and e.pressed and not e.echo:
			if e.keycode == KEY_ESCAPE or e.keycode == KEY_E or e.keycode == KEY_BACKSPACE:
				close_shop()
			elif e.keycode >= KEY_1 and e.keycode <= KEY_9:
				shop_buy(e.keycode - KEY_1)
		elif e is InputEventScreenTouch and e.pressed:
			shop_tap(e.position)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		finger_pos[e.index] = e.position
		if e.pressed:
			var b := button_at(e.position)
			if b == "":
				if radio_open and radio_pad.visible and radio_pad.get_global_rect().has_point(e.position):
					b = radio_tap(e.position)
				elif more_open and more_panel.visible and more_panel.get_global_rect().has_point(e.position):
					b = "ui"
				elif on_foot and Rect2(stick_center - Vector2(170, 170), Vector2(340, 340)).has_point(e.position):
					b = "stick"
					update_stick(e.position)
				elif (not on_foot) and e.position.distance_to(wheel_center) <= wheel_pad.size.x * 0.5 + 10.0:
					b = "wheel"
					wheel_last = (e.position - wheel_center).angle()
					wheel_pad.held = true
				elif (not on_foot) and shift_pad.visible and shift_pad.get_global_rect().grow(10.0).has_point(e.position):
					b = "shift"
					update_shift(e.position)
			fingers[e.index] = b
			if b != "" and not ["stick", "wheel", "shift", "ui", "radio_ui", "radiovol"].has(b):
				on_press(b)
		else:
			var was: String = fingers.get(e.index, "")
			if was == "stick":
				stick_vec = Vector2.ZERO
			elif was == "wheel":
				wheel_pad.held = false
			elif was == "shift":
				shift_pad.held = false
			fingers.erase(e.index)
			finger_pos.erase(e.index)
	elif e is InputEventScreenDrag:
		finger_pos[e.index] = e.position
		var cur: String = fingers.get(e.index, "")
		if cur == "stick":
			update_stick(e.position)
		elif cur == "wheel":
			update_wheel(e.position)
		elif cur == "shift":
			update_shift(e.position)
		elif cur == "":
			if on_foot:
				player.rotation.y -= e.relative.x * look_k
				look_pitch = clampf(look_pitch - e.relative.y * look_ky, -1.3, 1.3)
			elif cockpit:
				look_yaw = clampf(look_yaw - e.relative.x * look_k, -2.2, 2.2)
				look_pitch = clampf(look_pitch - e.relative.y * look_ky, -0.9, 0.7)
		elif cur == "radiovol":
			radio_set_vol(radio_pad.bar_value(e.position - radio_pad.get_global_rect().position))
		elif cur == "ui" or cur == "radio_ui" or HOLD_IDS.has(cur):
			pass    # палец начал на педали — держит её, даже если уехал за границы плашки
		else:
			fingers[e.index] = button_at(e.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE: on_press("menu")
			KEY_TAB: on_press("map")
			KEY_E: on_press("use")
			KEY_Q: on_press("gear_down")
			KEY_BRACKETLEFT: on_press("gear_down")
			KEY_BRACKETRIGHT: on_press("gear_up")
			KEY_PAGEUP: on_press("gear_up")
			KEY_PAGEDOWN: on_press("gear_down")
			KEY_J: on_press("hbrake")
			KEY_CTRL: on_press("crouch")
			KEY_Y: on_press("smoke")
			KEY_R: on_press("reset")
			KEY_C: on_press("view")
			KEY_L: on_press("lights")
			KEY_N: on_press("night")
			KEY_H: on_press("hood")
			KEY_T: on_press("trunk")
			KEY_Z: on_press("turn_l")
			KEY_X: on_press("turn_r")
			KEY_V: on_press("hazard")
			KEY_G: on_press("wipers")
			KEY_I: on_press("dome")
			KEY_P: on_press("sound")
			KEY_U: on_press("radio")
			KEY_O: on_press("radio_power")
			KEY_PERIOD: on_press("radio_next")
			KEY_COMMA: on_press("radio_prev")
			KEY_EQUAL, KEY_KP_ADD: on_press("radio_vol_up")
			KEY_MINUS, KEY_KP_SUBTRACT: on_press("radio_vol_dn")
			KEY_F: on_press("exit")
			KEY_M: on_press("trans")
			KEY_1: on_press("d_fl")
			KEY_2: on_press("d_fr")
			KEY_3: on_press("d_rl")
			KEY_4: on_press("d_rr")
			KEY_SPACE:
				if on_foot:
					on_press("jump")


func on_press(id: String) -> void:
	match id:
		"use":
			do_use()
		"crouch":
			want_crouch = not want_crouch
		"smoke":
			start_smoking()
		"hbrake":
			handbrake = not handbrake
		"gear_up":
			if auto_trans:
				if gear <= 0:
					gear = 1
			else:
				shift_to(mini(5, gear + 1))
		"gear_down":
			if auto_trans:
				if -car.global_transform.basis.z.dot(car.linear_velocity) < 2.0:
					gear = -1
			else:
				shift_to(maxi(-1, gear - 1))
		"trans":
			auto_trans = not auto_trans
			if auto_trans and gear == 0:
				gear = 1
		"exit":
			toggle_car()
		"jump":
			jump_req = true
		"awd":
			awd = not awd
			for w in rear_wheels:
				w.use_as_traction = awd
		"more":
			more_open = not more_open
		"map":
			open_map()
		"menu":
			open_pause()
		"reset":
			reset_car()
		"view":
			cockpit = not cockpit
			set_view()
		"lights":
			set_lights(not lights_on)
		"night":
			night = not night
			game_time = (22.0 if night else 8.0) * 60.0
			set_night()
		"hood":
			if car == van and not on_foot:
				van_open["hood"] = not van_open["hood"]
			else:
				hood_open = not hood_open
		"trunk":
			if car == van and not on_foot:
				van_open["rear"] = not van_open["rear"]
			else:
				trunk_open = not trunk_open
		"turn_l":
			turn_dir = 0 if turn_dir < 0 else -1
		"turn_r":
			turn_dir = 0 if turn_dir > 0 else 1
		"hazard":
			hazard = not hazard
		"wipers":
			wipers_on = not wipers_on
		"dome":
			dome_on = not dome_on
		"sound":
			sound_on = not sound_on
			cfg.sound = sound_on
			cfg.save_file()
		"radio", "radio_power", "radio_next", "radio_prev", "radio_vol_up", "radio_vol_dn":
			radio_action(id.substr(6) if id != "radio" else "toggle")
		"d_fl", "d_fr", "d_rl", "d_rr":
			var dk := id.substr(2)
			if car == van and not on_foot:
				var vk: String = {"fl": "fl", "fr": "fr", "rl": "side"}.get(dk, "")
				if vk != "":
					van_open[vk] = not van_open[vk]
			else:
				door_open[dk] = not door_open[dk]


# ---------------------------------------------------------------- курение

func start_smoking() -> void:
	if not on_foot or smoker.active:
		return
	if cig_count <= 0:
		flash("Сигарет нет. Купи пачку в магазине", 2.5)
		return
	cig_count -= 1
	save_eco()
	smoker.start(night)


# ---------------------------------------------------------------- USE: прицел и взаимодействие

func flash(msg: String, secs := 2.2) -> void:
	hint_msg = msg
	hint_t = secs


func add_target(node: Node3D, local: Vector3, r: float, kind: String, key: String, when := "both") -> Dictionary:
	var t := {"node": node, "local": local, "r": r, "kind": kind, "key": key, "when": when, "open": false, "pivots": [], "angs": [], "name": ""}
	targets.append(t)
	return t


func target_pos(t: Dictionary) -> Vector3:
	var n: Node3D = t["node"]
	var l: Vector3 = t["local"]
	return n.global_transform * l


# Что сейчас под прицелом: цель, ближайшая к лучу из центра экрана
func update_aim() -> void:
	aim = {}
	if fade_busy or cam == null:
		return
	if not on_foot and not cockpit:
		return
	var reach := REACH_FOOT if on_foot else REACH_SEAT
	var o := cam.global_position
	var dir := -cam.global_transform.basis.z
	var best := 1.0
	for t: Dictionary in targets:
		var when: String = t["when"]
		if t.has("veh") and not on_foot and t["veh"] != car:
			continue
		if when == "foot" and not on_foot:
			continue
		if when == "seat" and on_foot and not (str(t["kind"]) == "ignition" and cab_lvl == 2 and t.get("veh") == cab_veh):
			continue
		var v := target_pos(t) - o
		if v.length_squared() > (reach + 0.6) * (reach + 0.6):
			continue
		var tp := v.dot(dir)
		if tp < 0.05 or tp > reach:
			continue
		var sc := (v - dir * tp).length() / float(t["r"])
		if sc < best:
			best = sc
			aim = t


func aim_text(t: Dictionary) -> String:
	var k: String = t["key"]
	var kind: String = t["kind"]
	match kind:
		"cardoor":
			return ("Закрыть " if door_open[k] else "Открыть ") + str(DOOR_NAME[k])
		"hood":
			return "Закрыть капот" if hood_open else "Открыть капот"
		"trunk":
			return "Закрыть багажник" if trunk_open else "Открыть багажник"
		"handbrake":
			return "Опустить ручник" if handbrake else "Поднять ручник"
		"ignition":
			return "Повернуть ключ: заглушить" if veh_engine_on(t.get("veh", car)) else "Повернуть ключ: завести"
		"swing":
			return ("Закрыть " if t["open"] else "Открыть ") + str(t["name"])
		"vanpart":
			return ("Закрыть " if van_open[k] else "Открыть ") + str(VAN_PART_NAME[k])
		"radio":
			return "Закрыть магнитолу" if radio_open else "Магнитола"
		"place":
			if place_open(k):
				return "Купить поесть: " + str(t["name"])
			return "%s закрыт (%s)" % [t["name"], hours_text(k)]
	return ""


func do_use() -> void:
	if fade_busy or aim.is_empty():
		return
	var k: String = aim["key"]
	var kind: String = aim["kind"]
	match kind:
		"cardoor":
			door_open[k] = not door_open[k]
		"hood":
			hood_open = not hood_open
		"trunk":
			trunk_open = not trunk_open
		"handbrake":
			handbrake = not handbrake
		"ignition":
			toggle_ignition(aim.get("veh", car))
		"swing":
			aim["open"] = not aim["open"]
		"vanpart":
			van_open[k] = not van_open[k]
		"radio":
			radio_action("toggle")
		"place":
			open_shop(k)


func veh_engine_on(veh) -> bool:
	if veh == null or veh == car:
		return engine_on
	return bool((veh_state.get(veh, {}) as Dictionary).get("engine", false))


# Повернуть ключ. Пешком можно из салона: тогда сначала «пересаживаем» управление на эту машину.
func toggle_ignition(veh = null) -> void:
	if veh != null and veh != car:
		if not on_foot:
			return
		switch_vehicle(veh)
	if engine_on:
		engine_on = false
		starter_t = 0.0
		flash("Двигатель заглушен", 1.5)
	elif starter_t <= 0.0:
		if not auto_trans and gear != 0 and clutch_v < 0.55:
			flash("Выжми сцепление или поставь N, потом поверни ключ", 3.0)
			return
		starter_t = 1.1


func animate_swings(delta: float) -> void:
	var k := clampf(8.0 * delta, 0.0, 1.0)
	for t: Dictionary in swings:
		var is_open: bool = t["open"]
		var pv: Array = t["pivots"]
		var an: Array = t["angs"]
		for i in pv.size():
			var p: Node3D = pv[i]
			var to := float(an[i]) if is_open else 0.0
			if absf(p.rotation.y - to) > 0.001:
				p.rotation.y = lerpf(p.rotation.y, to, k)


# ---------------------------------------------------------------- посадка в машину

func fade_run(cb: Callable) -> void:
	fade_busy = true
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.22)
	tw.tween_callback(cb)
	tw.tween_property(fade_rect, "color:a", 0.0, 0.32)
	tw.tween_callback(func() -> void: fade_busy = false)


# Открытая дверь рядом с игроком — можно садиться
func enter_door_key(radius := 0.75, only_open := true) -> String:
	var best := ""
	var bd := radius
	var pp := player.global_position
	for k: String in doors:
		if only_open and not door_open[k]:
			continue
		# точка у проёма двери: сбоку от машины, не зависит от угла открытия
		var dc: Vector3 = DOOR_C[k]
		var wp := passat.global_transform * Vector3(signf(dc.x) * 1.0, 0.0, dc.z)
		var d := Vector2(wp.x - pp.x, wp.z - pp.z).length()
		if d < bd:
			bd = d
			best = k
	return best


func toggle_car() -> void:
	if fade_busy:
		return
	if on_foot:
		var sv := seat_vehicle()
		if sv == null:
			flash("Залезь в салон и сядь на водительское место", 2.5)
			return
		var dk := "van" if sv == van else "fl"
		fade_run(func() -> void: seat_player(dk))
	else:
		if car.linear_velocity.length() > 4.0:
			flash("Остановись, чтобы выйти")
			return
		fade_run(unseat_player)


func seat_player(dk: String) -> void:
	switch_vehicle(van if dk == "van" else passat)
	on_foot = false
	player_cs.set_deferred("disabled", true)
	cab_small = false
	set_crouch(false)
	want_crouch = false
	if dk != "van":
		door_open[dk] = false
	else:
		van_open["fl"] = false
	look_yaw = 0.0
	look_pitch = 0.0
	stick_vec = Vector2.ZERO
	cam_fov = 75.0
	if auto_trans and gear <= 0:
		gear = 1
	set_view()
	if not engine_on:
		flash("Двигатель выключен: наведи на замок зажигания и нажми «Действие»", 3.5)


func unseat_player() -> void:
	var fwd := -car.global_transform.basis.z
	player.global_position = car.global_transform * exit_local
	enter_lock = true
	player.velocity = Vector3.ZERO
	player.rotation.y = atan2(-fwd.x, -fwd.z) - 1.1
	player_cs.set_deferred("disabled", false)
	on_foot = true
	gear = 0
	if car == passat:
		door_open["fl"] = true
	elif car == van:
		van_open["fl"] = true   # вышли — дверь водителя остаётся открытой
	look_pitch = 0.0
	wheel_angle = 0.0
	gas_v = 0.0
	brake_v = 0.0
	clutch_v = 0.0
	set_view()


func set_crouch(v: bool) -> void:
	crouch = v
	apply_capsule()


# В салоне и в проёме двери игрок пригнут и уже, иначе не пролезть под крышу и между сиденьями
func apply_capsule() -> void:
	var h := 0.9 if cab_small else (1.1 if crouch else 1.75)
	player_cap.radius = 0.22 if cab_small else 0.35
	player_cap.height = h
	player_cs.position = Vector3(0, h * 0.5, 0)


func can_stand() -> bool:
	var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 0.6, 0), player.global_position + Vector3(0, 1.9, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# Страховка от «взрыва» физики: NaN, улёт за карту или провал под землю.
# Помним последнюю нормальную точку машины и возвращаем на неё, пешехода — к машине.
var safe_xf := Transform3D.IDENTITY
var safe_ok := false
var safe_t := 0.0


func pos_ok(p: Vector3) -> bool:
	return p.is_finite() and absf(p.x) < 2500.0 and absf(p.z) < 2500.0 and p.y > -50.0 and p.y < 300.0


func guard_positions(delta: float) -> void:
	var cp := car.global_position
	if pos_ok(cp) and car.linear_velocity.is_finite():
		safe_t -= delta
		if safe_t <= 0.0 and car.linear_velocity.length() < 25.0:
			safe_t = 1.0
			safe_xf = Transform3D(Basis(Vector3.UP, car.global_rotation.y), cp + Vector3(0, 1.0, 0))
			safe_ok = true
	else:
		var xf := safe_xf if safe_ok else spawn_xf()
		car.global_transform = xf
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		flash("Машина вернулась на последнее безопасное место", 3.5)
	for ov in [passat, van]:
		if ov != null and ov != car and not pos_ok(ov.global_position):
			ov.global_transform = spawn_xf() if ov == passat else Transform3D(Basis(Vector3.UP, VAN_YAW), HOME_POS + VAN_LOCAL)
			ov.linear_velocity = Vector3.ZERO
			ov.angular_velocity = Vector3.ZERO
	if on_foot and (not pos_ok(player.global_position) or player.global_position.y < -20.0):
		player.global_position = car.global_position + Vector3(0, 2.0, 0)
		player.velocity = Vector3.ZERO


func reset_car() -> void:
	var yaw := car.global_rotation.y
	var b := Basis(Vector3.UP, yaw)
	var p := car.global_position + Vector3(0, 2.0, 0)
	car.global_transform = Transform3D(b, p)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO


func build_player() -> void:
	player = CharacterBody3D.new()
	player.collision_layer = 2
	player.collision_mask = 1
	player.floor_max_angle = deg_to_rad(50.0)
	player.floor_snap_length = 0.5
	player_cs = CollisionShape3D.new()
	player_cap = CapsuleShape3D.new()
	player_cap.radius = 0.35
	player_cap.height = 1.75
	player_cs.shape = player_cap
	player_cs.position = Vector3(0, 0.875, 0)
	player_cs.disabled = true
	player.add_child(player_cs)
	# «налобный фонарик» ночью, чтобы видеть внутри домов
	player_light = OmniLight3D.new()
	player_light.position = Vector3(0, 1.5, 0)
	player_light.omni_range = 10.0
	player_light.light_energy = 1.1
	player_light.visible = false
	player.add_child(player_light)
	add_child(player)
	player.global_position = car.global_position


func foot_physics(delta: float) -> void:
	# салон: внутри и в проёме открытой двери пригибаемся
	cab_lvl = 0
	cab_veh = null
	for cv in [passat, van]:
		var zl := cab_zone(cv, player.global_position)
		if zl > cab_lvl:
			cab_lvl = zl
			cab_veh = cv
	if (cab_lvl > 0) != cab_small:
		cab_small = cab_lvl > 0
		apply_capsule()
	if want_crouch != crouch:
		if want_crouch:
			set_crouch(true)
		elif can_stand():
			set_crouch(false)
		else:
			want_crouch = true
	var inp := stick_vec
	if inp.length() < 0.1:
		inp = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if inp.length() > 1.0:
		inp = inp.normalized()
	var spd := 6.5 if is_down("run") else 3.4
	if crouch or cab_small:
		spd = 1.7
	var yaw := player.rotation.y
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var wish := (right * inp.x + fwd * -inp.y) * spd
	# пьяного сносит в стороны и ведёт рывками
	var stg: float = smoker.stagger()
	if stg != 0.0:
		var moving := clampf(wish.length() / maxf(spd, 0.01), 0.0, 1.0)
		wish += right * stg * spd * (0.15 + 0.5 * moving)
		wish *= 1.0 - 0.18 * clampf(absf(stg), 0.0, 1.0) * moving
	var v := player.velocity
	v.x = move_toward(v.x, wish.x, 25.0 * delta)
	v.z = move_toward(v.z, wish.z, 25.0 * delta)
	if player.is_on_floor():
		v.y = (4.0 if cab_small else 6.0) if (jump_req and (cab_small or not crouch)) else -0.5
	else:
		v.y -= 20.0 * delta
	jump_req = false
	player.velocity = v
	player.move_and_slide()
	eye_h = move_toward(eye_h, 0.8 if cab_small else (1.05 if crouch else 1.6), 3.5 * delta)
	cam_fov = lerpf(cam_fov, 30.0 if is_down("zoom") else 75.0, clampf(10.0 * delta, 0.0, 1.0))
	cam.fov = cam_fov + smoker.fov_wobble()
	var sw: Vector3 = smoker.sway()    # «штырь» после затяжки: картинку чуть ведёт
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(look_pitch + sw.x, player.rotation.y + sw.y, sw.z)), player.global_position + Vector3(0, eye_h, 0))


func _physics_process(delta: float) -> void:
	if in_menu:
		return
	smoker.update(delta, on_foot)
	update_cab_cols()
	park_vehicles(delta)
	update_traffic(delta)
	update_npcs(delta)
	if on_foot:
		car.engine_force = 0.0
		car.brake = 25.0
		if starter_t > 0.0:
			# ключ повернули из салона: стартер крутит, потом двигатель схватывает
			starter_t -= delta
			rpm = 230.0 + sin(Time.get_ticks_msec() * 0.03) * 70.0
			if starter_t <= 0.0:
				engine_on = true
				rpm = sp_idle
		else:
			rpm = move_toward(rpm, sp_idle if engine_on else 0.0, 3000.0 * delta)
		gas_v = move_toward(gas_v, 0.0, 8.0 * delta)
		brake_v = move_toward(brake_v, 0.0, 8.0 * delta)
		clutch_v = move_toward(clutch_v, 0.0, 8.0 * delta)
		foot_physics(delta)
		return
	drive_physics(delta)


const STEER_AY := 8.5          # поперечное ускорение, на которое рассчитан поворот руля, м/с²
const STEER_MIN := 0.045


# Стабилизатор поперечной устойчивости: гасит раскачку кузова на подвеске («желе») и слишком быстрое вращение.
func stabilize(vmag: float) -> void:
	var contact := 0
	for w in car.get_children():
		if w is VehicleWheel3D and (w as VehicleWheel3D).is_in_contact():
			contact += 1
	if contact < 2:
		return
	var b := car.global_transform.basis.orthonormalized()
	var fwd := -b.z
	var m := car.mass
	var roll := -asin(clampf(b.x.y, -1.0, 1.0))
	var roll_rate := car.angular_velocity.dot(fwd)
	var pitch := asin(clampf(fwd.y, -1.0, 1.0))
	var pitch_rate := car.angular_velocity.dot(b.x)
	# крен: пружина + демпфер вокруг продольной оси, клевок: только демпфер
	car.apply_torque(-fwd * (roll * ROLL_K * m + roll_rate * ROLL_D * m))
	car.apply_torque(-b.x * (pitch_rate * PITCH_D * m))
	# рыскание на скорости гасим, чтобы после резкого руля машину не вело
	var yaw_rate := car.angular_velocity.dot(b.y)
	car.apply_torque(-b.y * (yaw_rate * YAW_D * m * smoothstep(5.0, 18.0, vmag)))


const ROLL_K := 11.0
const ROLL_D := 2.6
const PITCH_D := 1.6
const YAW_D := 0.9


# Припаркованные машины, которые никто не трогает, замораживаем: подвеска и лучи колёс перестают считаться.
var park_t := {}


func park_vehicles(delta: float) -> void:
	for v: VehicleBody3D in [passat, van]:
		if v == null:
			continue
		if v == car and not on_foot:
			if v.freeze:
				v.freeze = false
			park_t[v] = 0.0
		elif not v.freeze:
			if v.linear_velocity.length() < 0.15 and v.angular_velocity.length() < 0.15:
				park_t[v] = float(park_t.get(v, 0.0)) + delta
				if float(park_t[v]) > 1.5:
					v.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
					v.freeze = true
			else:
				park_t[v] = 0.0


func drive_physics(delta: float) -> void:
	player.global_position = car.global_position
	# педали (аналоговые), сцепление отпускается плавно
	var tg := pedal_target("gas")
	gas_v = move_toward(gas_v, tg, (6.0 if tg > gas_v else 7.0) * delta)
	var tb := pedal_target("brake")
	brake_v = move_toward(brake_v, tb, (8.0 if tb > brake_v else 9.0) * delta)
	var tc := 0.0 if auto_trans else pedal_target("clutch")
	clutch_v = move_toward(clutch_v, tc, (9.0 if tc > clutch_v else 2.4) * delta)

	# руль: палец крутит обод, отпустил — возвращается в центр
	var kb := float(is_down("right")) - float(is_down("left"))
	if fingers.values().has("wheel"):
		pass
	elif absf(kb) > 0.0:
		wheel_angle = move_toward(wheel_angle, kb * WHEEL_LOCK, 4.5 * delta)
	else:
		var ret := 2.2 + clampf(car.linear_velocity.length() / 6.0, 0.0, 1.0) * 3.0
		wheel_angle = move_toward(wheel_angle, 0.0, ret * delta)
	steer_axis = wheel_angle / WHEEL_LOCK
	var steer_in := -steer_axis
	if absf(steer_in) < 0.02:
		steer_in = 0.0

	var speed_fwd := -car.global_transform.basis.z.dot(car.linear_velocity)
	var ratio: float = gears.get(gear, 0.0)
	var wheel_rpm := absf(speed_fwd) / (TAU * sp_wr) * 60.0
	var geared := wheel_rpm * absf(ratio) * sp_final
	if auto_trans:
		auto_shift(geared, gas_v, delta)
		ratio = gears.get(gear, 0.0)
		geared = wheel_rpm * absf(ratio) * sp_final
	# 1 = сцепление включено, 0 = выжато; между 0.35 и 0.85 педали — пробуксовка
	var engage := 0.0
	if gear != 0:
		engage = 1.0 if auto_trans else clampf((0.85 - clutch_v) / 0.5, 0.0, 1.0)

	if starter_t > 0.0:
		starter_t -= delta
		rpm = 230.0 + sin(Time.get_ticks_msec() * 0.03) * 70.0
		if starter_t <= 0.0:
			engine_on = true
			rpm = sp_idle
	elif not engine_on:
		rpm = move_toward(rpm, 0.0, 2500.0 * delta)
	else:
		var free_rpm := sp_idle + gas_v * sp_span
		if engage < 0.02:
			rpm = move_toward(rpm, free_rpm, 7500.0 * delta)
		else:
			var tgt := lerpf(free_rpm, geared, engage)
			var floor_rpm := sp_floor
			if absi(gear) == 1 and gas_v > 0.05:
				floor_rpm = sp_fl0 + sp_fl1 * gas_v
			rpm = lerpf(rpm, maxf(tgt, floor_rpm), clampf(14.0 * delta, 0.0, 1.0))
		# глохнет: сцепление отпущено на малых оборотах или тормозишь без сцепления
		var bad := false
		if not auto_trans and engage > 0.75:
			if absi(gear) >= 2 and geared < sp_st_a and gas_v < 0.6:
				bad = true
			elif geared < sp_st_b and brake_v > 0.35 and gas_v < 0.2:
				bad = true
		if bad:
			stall_t += delta
			if stall_t > 0.3:
				engine_on = false
				stall_t = 0.0
				flash("Заглох! Нажми «Зажигание»", 3.5)
		else:
			stall_t = maxf(0.0, stall_t - 2.0 * delta)

	var force := 0.0
	if engine_on and starter_t <= 0.0 and gear != 0 and rpm < sp_cut and engage > 0.0:
		var tq := torque(rpm) * gas_v
		if absi(gear) == 1 and gas_v < 0.35 and absf(speed_fwd) < 2.0:
			tq = maxf(tq, torque(sp_idle) * 0.3)  # ползём на холостых
		force = tq * ratio * sp_final * 0.85 / sp_wr * engage
	var n_traction := 4.0 if awd else 2.0
	# +engine_force в VehicleBody3D везёт к +Z, а нос машины смотрит в -Z, поэтому знак меняем
	car.engine_force = -force / n_traction

	var b := brake_v * sp_brake
	if gas_v < 0.05 and gear != 0 and engage > 0.5:
		b = maxf(b, (1.5 * engage) if engine_on else 3.0)  # торможение двигателем
	var hb := 0.0
	if handbrake:
		hb = 26.0 if absf(speed_fwd) < 4.0 else 7.0
		if gas_v > 0.3 and engage > 0.3 and absf(speed_fwd) < 1.0:
			flash("Ручник поднят!", 1.2)
	car.brake = maxf(b, hb)
	var rear_slip := 0.8 if (handbrake and absf(speed_fwd) >= 4.0) else 2.2
	for w in rear_wheels:
		w.wheel_friction_slip = rear_slip

	# угол руля ограничен тем, что шины способны удержать (~0.9 g): на скорости руль «короче», машина не вертится волчком
	var vmag := car.linear_velocity.length()
	var wheelbase := 3.3 if car == van else 2.6
	var max_steer := clampf(STEER_AY * wheelbase / maxf(vmag * vmag, 1.0), STEER_MIN, sp_steer0)
	var steer_rate := lerpf(3.2, 1.7, clampf(vmag / 18.0, 0.0, 1.0))
	steer = move_toward(steer, steer_in * max_steer, steer_rate * delta)
	car.steering = steer
	stabilize(vmag)

	# камера
	var cp := car.global_position
	cam_fov = lerpf(cam_fov, 30.0 if is_down("zoom") else 75.0, clampf(10.0 * delta, 0.0, 1.0))
	if cockpit:
		if not fingers.values().has("") and car.linear_velocity.length() > 3.0:
			look_yaw = lerpf(look_yaw, 0.0, clampf(2.0 * delta, 0.0, 1.0))
			look_pitch = lerpf(look_pitch, 0.0, clampf(2.0 * delta, 0.0, 1.0))
		var head := car.global_transform * head_local
		var bs := car.global_transform.basis.orthonormalized() * Basis.from_euler(Vector3(look_pitch, look_yaw, 0.0))
		cam.global_transform = Transform3D(bs, head)
		cam.fov = cam_fov
	else:
		cam.fov = 70.0
		var back := car.global_transform.basis.z
		back.y = 0.0
		if back.length() > 0.01:
			cam_dir = cam_dir.lerp(back.normalized(), clampf(3.0 * delta, 0.0, 1.0)).normalized()
		var target := cp + cam_dir * cam_back + Vector3.UP * cam_up
		cam.global_position = cam.global_position.lerp(target, clampf(6.0 * delta, 0.0, 1.0))
		cam.look_at(cp + Vector3.UP * 1.2, Vector3.UP)


func _process(delta: float) -> void:
	update_radios(delta)
	if in_menu:
		menu_tick(delta)
		return
	update_snow()
	home_twinkle()
	update_drunk_fx()
	# игровое время: сутки идут, ночью включается ночь
	game_time += delta * 0.5
	update_places(delta)
	var hh := fmod(game_time / 60.0, 24.0)
	# сумерки: вечером темнеет с 19:30 до 21:30, утром светлеет с 5:00 до 7:00
	var k := 0.0
	if hh >= 19.5:
		k = smoothstep(19.5, 21.5, hh)
	elif hh < 7.0:
		k = 1.0 - smoothstep(5.0, 7.0, hh)
	apply_daylight(k)
	var want_night := k >= 0.5
	if want_night != night:
		night = want_night
		set_night()
	lbl_clock.text = "%02d:%02d" % [int(hh), int(fmod(game_time, 60.0))]
	var g := "R" if gear == -1 else ("N" if gear == 0 else str(gear))
	var obs := player.global_position if on_foot else car.global_position
	var warn := ""
	if on_foot:
		lbl_speed.text = "%d км/ч" % int(Vector2(player.velocity.x, player.velocity.z).length() * 3.6)
		lbl_gear.text = "Пешком (присел)" if crouch else "Пешком"
	else:
		lbl_speed.text = "%d км/ч" % int(car.linear_velocity.length() * 3.6)
		lbl_gear.text = "Передача: %s" % g
		if not engine_on and starter_t <= 0.0:
			warn = "ДВИГАТЕЛЬ ВЫКЛЮЧЕН"
		if handbrake:
			warn += ("   " if warn != "" else "") + "РУЧНИК"
	lbl_warn.text = warn
	bar_rpm.value = rpm
	if USE_MAP:
		var in_village := absf(obs.x) < MAP_VILLAGE_X and obs.z > MAP_VILLAGE_Z0 and obs.z < MAP_VILLAGE_Z1
		lbl_place.text = "Деревня Дмитровка" if in_village else ("Трасса" if absf(obs.x) < 6.0 else "Бездорожье")
	else:
		var d := Vector2(obs.x, obs.z).length()
		lbl_place.text = "Деревня Дмитровка" if d < VILLAGE_R + 10.0 else "Бездорожье"
	enter_door = enter_door_key(2.3, false) if on_foot else ""
	enter_van = on_foot and enter_door == "" and van_enter_near()
	update_aim()
	crosshair.hot = not aim.is_empty()
	lbl_aim.text = aim_text(aim) if not aim.is_empty() else ""
	refresh_mode_ui()
	for id in buttons:
		var bt: Control = buttons[id]
		if bt is PadBtn:
			var pb := bt as PadBtn
			pb.modulate = Color.WHITE
			pb.pressed = is_down(id)
		else:
			bt.modulate = Color(1, 1, 1, 0.55 if is_down(id) else 1.0)
	(buttons["use"] as PadBtn).glow = not aim.is_empty()
	var sit_veh := seat_vehicle()
	buttons["exit"].visible = (not on_foot) or sit_veh != null     # «В машину» только когда сидишь на месте водителя
	(buttons["exit"] as PadBtn).glow = sit_veh != null
	(buttons["gas"] as PadBtn).level = gas_v
	(buttons["brake"] as PadBtn).level = brake_v
	(buttons["clutch"] as PadBtn).level = clutch_v
	hint_t = maxf(0.0, hint_t - delta)
	if hint_t > 0.0:
		lbl_hint.text = hint_msg
	elif sit_veh != null:
		lbl_hint.text = "Нажми «В машину», чтобы сесть за руль"
	else:
		lbl_hint.text = ""
	if on_foot:
		joy.knob = stick_vec
	wheel_pad.angle = wheel_angle
	shift_pad.gear = gear
	lbl_big_gear.text = g
	if not shift_pad.held:
		shift_pad.knob = shift_pad.knob.lerp(shift_pad.home(gear), clampf(14.0 * delta, 0.0, 1.0))
	player_light.visible = night and on_foot
	steer_wheel.rotation.y = steer * 6.0
	if van_steer != null:
		van_steer.basis = Basis(VAN_STEER_AXIS, (steer * 5.5) if car == van else 0.0) * van_steer_base
	animate_parts(delta)
	refresh_buttons()
	shifter.rotation = shifter.rotation.lerp(shift_pose(gear), clampf(12.0 * delta, 0.0, 1.0))
	var lv := {"clutch": clutch_v, "brake": brake_v, "gas": gas_v}
	for pk in pedals:
		pedals[pk].rotation.x = lerpf(pedals[pk].rotation.x, 0.4 * float(lv[pk]), clampf(15.0 * delta, 0.0, 1.0))
	update_blur()
	guard_positions(delta)


# Интерактивные детали машины: двери, капот, багажник, ручник, замок зажигания
func build_cabin_items() -> void:
	var t0 := targets.size()
	for k: String in ["fl", "fr", "rl", "rr"]:
		var pv: Node3D = doors[k]
		add_target(pv, (DOOR_C[k] as Vector3) - pv.position, 0.5, "cardoor", k)
	add_target(hood_node, Vector3(0, -0.1, -0.56), 0.6, "hood", "hood", "foot")
	add_target(trunk_node, Vector3(0, -0.42, 0.35), 0.55, "trunk", "trunk", "foot")
	# ручник: рычаг между сиденьями
	hb_pivot = Node3D.new()
	hb_pivot.position = Vector3(-0.15, 0.42, 0.28)
	car_model.add_child(hb_pivot)
	box(hb_pivot, Vector3(0.035, 0.035, 0.34), Vector3(0, 0.0, -0.17), Color(0.09, 0.09, 0.1))
	box(hb_pivot, Vector3(0.05, 0.05, 0.1), Vector3(0, 0.01, -0.32), Color(0.06, 0.06, 0.07))
	add_target(hb_pivot, Vector3(0, 0.02, -0.2), 0.13, "handbrake", "hb", "seat")
	# замок зажигания с ключом
	key_pivot = Node3D.new()
	key_pivot.position = Vector3(-0.17, 0.79, -0.56)
	car_model.add_child(key_pivot)
	box(key_pivot, Vector3(0.05, 0.05, 0.02), Vector3.ZERO, Color(0.3, 0.3, 0.32))
	box(key_pivot, Vector3(0.03, 0.045, 0.012), Vector3(0.0, -0.045, 0.02), Color(0.8, 0.8, 0.84))
	box(key_pivot, Vector3(0.02, 0.02, 0.012), Vector3(0.0, -0.085, 0.02), Color(0.85, 0.15, 0.1))
	add_target(key_pivot, Vector3(0, -0.03, 0.02), 0.16, "ignition", "ign", "seat")
	for i in range(t0, targets.size()):
		(targets[i] as Dictionary)["veh"] = car


# Створка двери/калитки: видимая коробка + коллайдер, поворачивается вместе с петлёй
func make_leaf(pv: Node3D, size: Vector3, off: Vector3, col: Color) -> void:
	box(pv, size, off, col)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size + Vector3(0.0, 0.0, 0.06)
	cs.shape = bs
	cs.position = off
	sb.add_child(cs)
	pv.add_child(sb)


# Мебель внутри дома (без случайных чисел, чтобы мир остался прежним)
func furnish(vb: Dictionary, body: StaticBody3D, xf: Transform3D, w: float, d: float, home: bool) -> void:
	var wood := cmat(Color(0.5, 0.34, 0.2))
	var dark := cmat(Color(0.3, 0.2, 0.12))
	if home:
		var bp := Vector3(-w * 0.5 + 0.95, 0.3, -d * 0.5 + 1.3)
		bx(vb, wood, xf, bp, Vector3(1.2, 0.5, 2.0))
		bx(vb, cmat(Color(0.75, 0.78, 0.88)), xf, bp + Vector3(0, 0.3, 0.1), Vector3(1.1, 0.12, 1.7))
		bx(vb, cmat(Color(0.95, 0.95, 0.92)), xf, bp + Vector3(0, 0.38, -0.8), Vector3(0.6, 0.12, 0.35))
		add_box_col(body, xf, bp, Vector3(1.2, 0.6, 2.0))
		var tp := Vector3(w * 0.5 - 1.3, 0.38, 0.0)
		bx(vb, wood, xf, tp, Vector3(1.0, 0.06, 0.7))
		for lx in [-0.42, 0.42]:
			for lz in [-0.28, 0.28]:
				bx(vb, dark, xf, tp + Vector3(lx, -0.2, lz), Vector3(0.06, 0.36, 0.06))
		add_box_col(body, xf, tp, Vector3(1.0, 0.76, 0.7))
		bx(vb, cmat(Color(0.55, 0.4, 0.25)), xf, Vector3(w * 0.5 - 2.2, 0.22, 0.0), Vector3(0.35, 0.44, 0.35))
		var sp := Vector3(w * 0.5 - 0.7, 0.5, -d * 0.5 + 0.65)
		bx(vb, cmat(Color(0.85, 0.85, 0.82)), xf, sp, Vector3(0.7, 1.0, 0.6))
		bx(vb, cmat(Color(0.15, 0.15, 0.16)), xf, sp + Vector3(0, 0.52, 0), Vector3(0.6, 0.04, 0.5))
		add_box_col(body, xf, sp, Vector3(0.7, 1.0, 0.6))
		var sh := Vector3(-w * 0.5 + 0.5, 1.4, 0.4)
		bx(vb, dark, xf, sh, Vector3(0.3, 1.6, 1.4))
		add_box_col(body, xf, sh, Vector3(0.3, 1.6, 1.4))
	else:
		var cp := Vector3(0.0, 0.5, -d * 0.5 + 1.6)
		bx(vb, wood, xf, cp, Vector3(w * 0.55, 1.0, 0.8))
		add_box_col(body, xf, cp, Vector3(w * 0.55, 1.0, 0.8))
		for sx in [-1.0, 1.0]:
			var shp := Vector3(sx * (w * 0.5 - 0.5), 1.1, -0.2)
			bx(vb, dark, xf, shp, Vector3(0.5, 2.0, d - 2.2))
			add_box_col(body, xf, shp, Vector3(0.5, 2.0, d - 2.2))
		bx(vb, cmat(Color(0.8, 0.5, 0.2)), xf, Vector3(0.0, 1.03, -d * 0.5 + 1.6), Vector3(0.6, 0.06, 0.5))


func add_house(vb: Dictionary, body: StaticBody3D, c: Vector2, face: Vector2, w: float, d: float, wall_c := Color(0, 0, 0, 0), roof_c := Color(0, 0, 0, 0), fenced := true) -> Transform3D:
	var wall_colors := [Color(0.85, 0.8, 0.6), Color(0.6, 0.75, 0.85), Color(0.8, 0.55, 0.45), Color(0.9, 0.9, 0.85), Color(0.7, 0.82, 0.65), Color(0.85, 0.7, 0.5), Color(0.75, 0.72, 0.8)]
	var roof_colors := [Color(0.45, 0.2, 0.15), Color(0.25, 0.4, 0.3), Color(0.35, 0.35, 0.4), Color(0.2, 0.3, 0.5), Color(0.5, 0.3, 0.15)]
	var fence_colors := [Color(0.9, 0.9, 0.85), Color(0.3, 0.5, 0.3), Color(0.55, 0.38, 0.2), Color(0.3, 0.45, 0.7)]
	var wall: Color = wall_c if wall_c.a > 0.0 else wall_colors[rng.randi() % wall_colors.size()]
	var roof: Color = roof_c if roof_c.a > 0.0 else roof_colors[rng.randi() % roof_colors.size()]
	var a := atan2(face.x, face.y)
	var xf := Transform3D(Basis(Vector3.UP, a), Vector3(c.x, 0.0, c.y))
	# полый дом: задняя и боковые стены, фасад с проёмом под дверь
	var t := 0.2
	var gh := 0.5
	var wm := cmat(wall)
	var bp := Vector3(0, 1.5, -d * 0.5 + t * 0.5)
	bx(vb, wm, xf, bp, Vector3(w, 3.0, t))
	add_box_col(body, xf, bp, Vector3(w, 3.0, t))
	for sx in [-1.0, 1.0]:
		var sp := Vector3(sx * (w * 0.5 - t * 0.5), 1.5, 0)
		bx(vb, wm, xf, sp, Vector3(t, 3.0, d))
		add_box_col(body, xf, sp, Vector3(t, 3.0, d))
		var pw := w * 0.5 - gh
		var fp := Vector3(sx * (gh + pw * 0.5), 1.5, d * 0.5 - t * 0.5)
		bx(vb, wm, xf, fp, Vector3(pw, 3.0, t))
		add_box_col(body, xf, fp, Vector3(pw, 3.0, t))
	bx(vb, wm, xf, Vector3(0, 2.5, d * 0.5 - t * 0.5), Vector3(gh * 2.0, 1.0, t))
	bx(vb, cmat(Color(0.88, 0.85, 0.78)), xf, Vector3(0, 2.96, 0), Vector3(w - 0.2, 0.08, d - 0.2))
	bx(vb, cmat(Color(0.45, 0.43, 0.4)), xf, Vector3(0, 0.04, 0), Vector3(w + 0.14, 0.08, d + 0.14))
	bx(vb, cmat(Color(0.5, 0.36, 0.22)), xf, Vector3(0, 0.05, 0), Vector3(w - 0.3, 0.1, d - 0.3))
	var pm := PrismMesh.new()
	pm.size = Vector3(w + 0.8, 1.9, d + 0.8)
	bb(vb, cmat(roof), xf * Transform3D(Basis(), Vector3(0, 3.95, 0)), pm)
	bx(vb, cmat(Color(0.5, 0.48, 0.45)), xf, Vector3(0, 0.03, d * 0.5 + 0.45), Vector3(1.8, 0.06, 0.9))
	for sx in [-1.0, 1.0]:
		bx(vb, cmat(Color(0.95, 0.95, 0.92)), xf, Vector3(sx * w * 0.3, 1.8, d * 0.5 + 0.02), Vector3(1.35, 1.2, 0.06))
		bx(vb, win_mat, xf, Vector3(sx * w * 0.3, 1.8, d * 0.5 + 0.06), Vector3(1.1, 0.95, 0.04))
		bx(vb, win_mat, xf, Vector3(sx * (w * 0.5 + 0.03), 1.8, 0.0), Vector3(0.04, 0.95, 1.1))
		bx(vb, win_mat, xf, Vector3(sx * w * 0.3, 1.8, d * 0.5 - t - 0.02), Vector3(1.1, 0.95, 0.04))
		bx(vb, win_mat, xf, Vector3(sx * (w * 0.5 - t - 0.02), 1.8, 0.0), Vector3(0.04, 0.95, 1.1))
	bx(vb, cmat(Color(0.5, 0.25, 0.2)), xf, Vector3(w * 0.25, 4.7, -d * 0.2), Vector3(0.6, 1.8, 0.6))
	furnish(vb, body, xf, w, d, fenced)
	# настоящая входная дверь: петля слева, открывается наружу
	var dpv := Node3D.new()
	dpv.transform = xf * Transform3D(Basis(), Vector3(-gh, 0.0, d * 0.5 - t * 0.5))
	add_child(dpv)
	make_leaf(dpv, Vector3(1.0, 2.0, 0.07), Vector3(0.5, 1.0, 0.0), Color(0.4, 0.26, 0.14))
	box(dpv, Vector3(0.06, 0.06, 0.13), Vector3(0.88, 1.0, 0.0), Color(0.85, 0.78, 0.45))
	var dt := add_target(dpv, Vector3(0.5, 1.0, 0.0), 0.6, "swing", "door", "foot")
	dt["name"] = "дверь"
	dt["pivots"] = [dpv]
	dt["angs"] = [-1.75]
	swings.append(dt)
	if not fenced:
		return xf
	var fc: Color = fence_colors[rng.randi() % fence_colors.size()]
	var hw := w * 0.5 + 2.0
	var fz := d * 0.5 + 4.0
	fence_run(vb, body, xf, Vector3(-hw, 0, fz), Vector3(-0.9, 0, fz), fc)
	fence_run(vb, body, xf, Vector3(0.9, 0, fz), Vector3(hw, 0, fz), fc)
	fence_run(vb, body, xf, Vector3(-hw, 0, d * 0.5), Vector3(-hw, 0, fz), fc)
	fence_run(vb, body, xf, Vector3(hw, 0, d * 0.5), Vector3(hw, 0, fz), fc)
	# калитка из двух створок
	var gc := Node3D.new()
	gc.transform = xf * Transform3D(Basis(), Vector3(0, 0, fz))
	add_child(gc)
	var gt := add_target(gc, Vector3(0, 0.55, 0), 0.9, "swing", "gate", "foot")
	gt["name"] = "калитку"
	var gp: Array = []
	var ga: Array = []
	for sx in [-1.0, 1.0]:
		var pv := Node3D.new()
		pv.transform = xf * Transform3D(Basis(), Vector3(sx * 0.9, 0, fz))
		add_child(pv)
		make_leaf(pv, Vector3(0.88, 0.75, 0.05), Vector3(-sx * 0.45, 0.55, 0.0), fc)
		gp.append(pv)
		ga.append(sx * 1.6)
	gt["pivots"] = gp
	gt["angs"] = ga
	swings.append(gt)
	# яблоня во дворе
	if rng.randf() < 0.65:
		var tx := (hw - 1.2) * (1.0 if rng.randf() < 0.5 else -1.0)
		var tz := d * 0.5 + rng.randf_range(1.2, 3.0)
		var tr := CylinderMesh.new()
		tr.top_radius = 0.1
		tr.bottom_radius = 0.14
		tr.height = 1.8
		bb(vb, cmat(Color(0.35, 0.22, 0.1)), xf * Transform3D(Basis(), Vector3(tx, 0.9, tz)), tr)
		var sm := SphereMesh.new()
		sm.radius = 1.1
		sm.height = 2.0
		bb(vb, cmat(Color(0.2, 0.45, 0.18)), xf * Transform3D(Basis(), Vector3(tx, 2.5, tz)), sm)
		add_box_col(body, xf, Vector3(tx, 1.0, tz), Vector3(0.3, 2.0, 0.3))
	gates.append({"pos": xf * Vector3(0, 0, fz + 0.9), "face": Vector3(face.x, 0.0, face.y)})
	return xf


# ---------------------------------------------------------------- фургон Fiat Ducato (стоит во дворе, ездит как Пассат)

func collect_mats_into(n: Node, out: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				if m:
					out[String(m.resource_name)] = m
	for c in n.get_children():
		collect_mats_into(c, out)


# положение узла относительно корня модели (узлы GLB могут быть вложены)
func rel_xf(n: Node3D, root: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent() as Node3D
	while p != null and p != root:
		t = p.transform * t
		p = p.get_parent() as Node3D
	return t


func build_van() -> void:
	var scn := load(VAN_GLB) as PackedScene
	if scn == null:
		push_warning("Фургон: не найден " + VAN_GLB)
		return
	van = VehicleBody3D.new()
	van.name = "VanDucato"
	van.can_sleep = false
	van.mass = 2300.0
	van.linear_damp = 0.05
	van.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	van.center_of_mass = Vector3(0, -0.2, 0.0)
	van.transform = Transform3D(Basis(Vector3.UP, VAN_YAW), HOME_POS + VAN_LOCAL)
	build_van_cols()
	van_model = scn.instantiate() as Node3D
	van_model.position = Vector3(0, -VAN_G, 0)
	van.add_child(van_model)
	collect_mats_into(van_model, van_mats)
	for k in van_mats:
		var sm := van_mats[k] as StandardMaterial3D
		if sm != null and sm.albedo_color.a < 0.99:
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # стёкла и линзы
	# колёса: меши из модели ставим внутрь VehicleWheel3D (передний привод, как у настоящего Ducato)
	for d in [["Wheel_FL", true, true], ["Wheel_FR", true, true], ["Wheel_RL", false, false], ["Wheel_RR", false, false]]:
		var vis := van_model.find_child(d[0], true, false) as Node3D
		if vis == null:
			continue
		var cp := van_model.position + rel_xf(vis, van_model).origin + Vector3(0, 0.08, 0)
		var vw := make_wheel(van, cp, d[1], d[2], vis, VAN_WHEEL_R)
		vw.suspension_max_force = 18000.0
		vw.wheel_friction_slip = 2.0
		if String(d[0]).begins_with("Wheel_R"):
			van_rear.append(vw)
	for pk in ["door_fl", "door_fr", "door_side", "hood", "rear_l", "rear_r"]:
		var pn := van_model.find_child("piv_" + pk, true, false) as Node3D
		if pn != null:
			van_pv[pk] = pn
	van_needle = van_model.find_child("Needle_speed", true, false) as Node3D
	van_steer = van_model.find_child("Steer_rim", true, false) as Node3D
	if van_steer != null:
		van_steer_base = van_steer.basis
	for sx in [-0.68, 0.68]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(sx, 0.79 - VAN_G, -2.12)
		sp.rotation_degrees = Vector3(-4, 0, 0)
		sp.spot_range = 45.0
		sp.spot_angle = 32.0
		sp.light_energy = 4.0
		sp.visible = false
		van.add_child(sp)
		van_spots.append(sp)
	van_head = Vector3(-0.45, 1.60 - VAN_G, -0.60)       # глаза водителя (руль слева)
	build_van_items()
	van.brake = 25.0
	add_child(van)
	veh_state[van] = {"engine": false, "hb": false}


# Интерактивные части фургона: точки под прицелом сидят на ручках и двигаются вместе с дверями
func build_van_items() -> void:
	var t0 := targets.size()
	var spec := [
		["door_fl", "fl", Vector3(-0.90, 1.12, -0.40), "both", 0.45],
		["door_fr", "fr", Vector3(0.90, 1.12, -0.40), "both", 0.45],
		["door_side", "side", Vector3(1.0, 1.15, 0.05), "foot", 0.5],
		["hood", "hood", Vector3(0.0, 1.10, -1.95), "foot", 0.6],
		["rear_l", "rear", Vector3(-0.42, 0.95, 2.62), "foot", 0.55],
		["rear_r", "rear", Vector3(0.42, 0.95, 2.62), "foot", 0.55]]
	for sp in spec:
		var pv: Node3D = van_pv.get(sp[0])
		if pv == null:
			continue
		# локальная точка относительно шарнира: переводим из системы модели
		var loc: Vector3 = (sp[2] as Vector3) - van_hinge_home(sp[0])
		add_target(pv, loc, float(sp[4]), "vanpart", sp[1], sp[3])
	# замок зажигания справа от рулевой колонки
	van_key = Node3D.new()
	van_key.position = Vector3(-0.34, 1.17, -0.99)
	van_model.add_child(van_key)
	box(van_key, Vector3(0.05, 0.05, 0.02), Vector3.ZERO, Color(0.3, 0.3, 0.32))
	box(van_key, Vector3(0.03, 0.045, 0.012), Vector3(0.0, -0.045, 0.02), Color(0.8, 0.8, 0.84))
	box(van_key, Vector3(0.02, 0.02, 0.012), Vector3(0.0, -0.085, 0.02), Color(0.1, 0.1, 0.12))
	add_target(van_key, Vector3(0, -0.03, 0.02), 0.16, "ignition", "ign", "seat")
	for i in range(t0, targets.size()):
		(targets[i] as Dictionary)["veh"] = van


# исходные положения шарниров в модели (совпадают с HINGE в tools/build_ducato.py)
func van_hinge_home(k: String) -> Vector3:
	match k:
		"door_fl": return Vector3(-1.0, 0.0, -1.255)
		"door_fr": return Vector3(1.0, 0.0, -1.255)
		"hood": return Vector3(0.0, 1.25, -1.49)
		"rear_l": return Vector3(-0.84, 0.0, 2.6)
		"rear_r": return Vector3(0.84, 0.0, 2.6)
	return Vector3.ZERO


func animate_van_parts(delta: float) -> void:
	if van == null or van_pv.is_empty():
		return
	var k := clampf(6.0 * delta, 0.0, 1.0)
	if van_pv.has("door_fl"):
		var n: Node3D = van_pv["door_fl"]
		n.rotation.y = lerpf(n.rotation.y, deg_to_rad(-72.0) if van_open["fl"] else 0.0, k)
	if van_pv.has("door_fr"):
		var n: Node3D = van_pv["door_fr"]
		n.rotation.y = lerpf(n.rotation.y, deg_to_rad(72.0) if van_open["fr"] else 0.0, k)
	if van_pv.has("hood"):
		var n: Node3D = van_pv["hood"]
		n.rotation.x = lerpf(n.rotation.x, deg_to_rad(58.0) if van_open["hood"] else 0.0, k)
	if van_pv.has("rear_l"):
		var n: Node3D = van_pv["rear_l"]
		n.rotation.y = lerpf(n.rotation.y, deg_to_rad(-110.0) if van_open["rear"] else 0.0, k)
	if van_pv.has("rear_r"):
		var n: Node3D = van_pv["rear_r"]
		n.rotation.y = lerpf(n.rotation.y, deg_to_rad(110.0) if van_open["rear"] else 0.0, k)
	if van_pv.has("door_side"):
		# сдвижная: сначала чуть наружу, потом назад вдоль борта
		van_slide_t = move_toward(van_slide_t, 1.0 if van_open["side"] else 0.0, 1.1 * delta)
		var u := smoothstep(0.0, 1.0, van_slide_t)
		var n: Node3D = van_pv["door_side"]
		n.position = Vector3(0.11 * clampf(u * 3.0, 0.0, 1.0), 0.0, 1.05 * u)
	if van_needle != null:
		var kmh := van.linear_velocity.length() * 3.6
		van_kmh = lerpf(van_kmh, kmh, clampf(8.0 * delta, 0.0, 1.0))
		van_needle.rotation.z = deg_to_rad(120.0 - 240.0 * clampf(van_kmh / 160.0, 0.0, 1.0))


func van_set_emit(mname: String, e: float, col := Color.WHITE) -> void:
	if van_emit_cache.get(mname, -1.0) == e:
		return
	van_emit_cache[mname] = e
	var m = van_mats.get(mname)
	if m == null:
		return
	var sm: StandardMaterial3D = m
	sm.emission_enabled = e > 0.0
	sm.emission = col
	sm.emission_energy_multiplier = e


func update_van_lamps(blink_on: bool) -> void:
	if van_mats.is_empty():
		return
	var mine := car == van
	var tl := mine and (hazard or turn_dir < 0) and blink_on
	var tr := mine and (hazard or turn_dir > 0) and blink_on
	var amb := Color(1.0, 0.5, 0.05)
	van_set_emit("Lamp_Amber_L", 3.0 if tl else 0.0, amb)
	van_set_emit("Indicator_Lens_L", 3.0 if tl else 0.0, amb)
	van_set_emit("Lamp_Amber_R", 3.0 if tr else 0.0, amb)
	van_set_emit("Indicator_Lens_R", 3.0 if tr else 0.0, amb)
	van_set_emit("Headlight_Bulb", 8.0 if lights_on else 0.0, Color(1.0, 0.95, 0.75))
	var braking := mine and (not on_foot) and brake_v > 0.05
	van_set_emit("Lamp_Red", 4.5 if braking else (1.2 if lights_on else 0.0), Color(1.0, 0.04, 0.03))
	van_set_emit("Lamp_Clear", 3.0 if (mine and gear == -1 and not on_foot) else 0.0, Color.WHITE)
	van_set_emit("Paint_white", 0.0 if night else 0.2, Color(1, 1, 1))
	var dash_on := mine and (not on_foot) and engine_on
	van_set_emit("Int_Cluster", (0.5 if night else 0.28) if dash_on else (0.12 if night else 0.07), Color.WHITE)
	van_set_emit("Int_Radio", (0.4 if night else 0.18) if dash_on else (0.06 if night else 0.0), Color.WHITE)
	van_set_emit("Int_Display", (0.9 if night else 0.4) if dash_on else 0.0, Color(1.0, 0.55, 0.1))


# ---------------------------------------------------------------- мой дом: спальня, кухня, зал и большой гараж
# Стоит на поле севернее пруда (место, которое помечено на скриншоте). Фасад и ворота гаража смотрят на юг,
# к улице Street_B, до неё от ворот пробита расчищенная дорога. Всё собирается кодом из коробок (без новых файлов).
# Координаты ниже — в системе дома: x вправо (на восток), z к фасаду (на юг), y вверх; начало — центр жилого блока.
#   жилой блок:  x -8..3,  z -4.5..4.5   (спальня и кухня сзади, зал и прихожая спереди)
#   гараж:       x  3..11, z -6.5..4.5   (пристроен справа, ворота 4.6 м, дверь в прихожую)
const HOME_ENABLED := true
const HOME_POS := Vector3(-140.0, 0.0, -30.0)   # центр жилого блока в мире (земля тут ровная, y = 0)
const HOME_ROAD_TO_Z := 92.0                     # дорога от ворот идёт на юг до северной кромки Street_B
const HF := 0.12                                 # высота пола в доме
const HG := 0.10                                 # высота пола в гараже
const HH := 2.9                                  # высота стен дома
const HGH := 3.1                                 # высота стен гаража

var h_vb := {}
var h_body: StaticBody3D
var h_xf := Transform3D.IDENTITY
var h_root: Node3D
var home_lights: Array = []
var glass_mat: StandardMaterial3D
var fm_white: StandardMaterial3D
var fm_cur: StandardMaterial3D
var fm_rod: StandardMaterial3D
var home_fill: Array = []                        # внутренние поверхности с лёгкой подсветкой (иначе комнаты тёмные)


func hbox(m: Material, pos: Vector3, size: Vector3, solid := false, rot := Vector3.ZERO) -> void:
	bx(h_vb, m, h_xf, pos, size, rot)
	if solid:
		add_box_col(h_body, h_xf, pos, size)


func hfb(c: Color, pos: Vector3, size: Vector3, solid := false) -> void:
	hbox(cmat(c), pos, size, solid)


# материал для внутренних стен и потолков: слабое самосвечение заменяет рассеянный свет, ночью его убавляем
func fmat(c: Color) -> StandardMaterial3D:
	var m := mat(c)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.2 if night else 0.65
	home_fill.append(m)
	return m


func hcyl(c: Color, pos: Vector3, r: float, hgt: float) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = hgt
	cm.radial_segments = 12
	bb(h_vb, cmat(c), h_xf * Transform3D(Basis(), pos), cm)


# кусок стены вдоль X (z = const): от a до b, по высоте y0..y1; so = в какую сторону (+1/-1) смотрит наружная отделка
func hseg_x(mo: Material, mi: Material, a: float, b: float, y0: float, y1: float, z: float, th: float, so: float) -> void:
	if b - a < 0.01 or y1 - y0 < 0.01:
		return
	var cx := (a + b) * 0.5
	var cy := (y0 + y1) * 0.5
	var sz := Vector3(b - a, y1 - y0, th * 0.5)
	bx(h_vb, mo, h_xf, Vector3(cx, cy, z + so * th * 0.25), sz)
	bx(h_vb, mi, h_xf, Vector3(cx, cy, z - so * th * 0.25), sz)
	add_box_col(h_body, h_xf, Vector3(cx, cy, z), Vector3(b - a, y1 - y0, th))


# то же для стены вдоль Z (x = const)
func hseg_z(mo: Material, mi: Material, a: float, b: float, y0: float, y1: float, x: float, th: float, so: float) -> void:
	if b - a < 0.01 or y1 - y0 < 0.01:
		return
	var cz := (a + b) * 0.5
	var cy := (y0 + y1) * 0.5
	var sz := Vector3(th * 0.5, y1 - y0, b - a)
	bx(h_vb, mo, h_xf, Vector3(x + so * th * 0.25, cy, cz), sz)
	bx(h_vb, mi, h_xf, Vector3(x - so * th * 0.25, cy, cz), sz)
	add_box_col(h_body, h_xf, Vector3(x, cy, cz), Vector3(th, y1 - y0, b - a))


# стена вдоль X с проёмами: ops = [[центр, ширина, высота проёма от пола], ...]
func hwall_x(mo: Material, mi: Material, x0: float, x1: float, z: float, h: float, th: float, so: float, ops: Array) -> void:
	var srt := ops.duplicate()
	srt.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var cur := x0
	for o: Array in srt:
		var a: float = o[0] - o[1] * 0.5
		var b: float = o[0] + o[1] * 0.5
		var y0 := 0.0
		var top: float = o[2]
		if o.size() > 3:
			y0 = o[2]
			top = o[3]
		hseg_x(mo, mi, cur, a, 0.0, h, z, th, so)
		if y0 > 0.01:
			hseg_x(mo, mi, a, b, 0.0, y0, z, th, so)
		hseg_x(mo, mi, a, b, top, h, z, th, so)
		cur = b
	hseg_x(mo, mi, cur, x1, 0.0, h, z, th, so)


func hwall_z(mo: Material, mi: Material, z0: float, z1: float, x: float, h: float, th: float, so: float, ops: Array) -> void:
	var srt := ops.duplicate()
	srt.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var cur := z0
	for o: Array in srt:
		var a: float = o[0] - o[1] * 0.5
		var b: float = o[0] + o[1] * 0.5
		var y0 := 0.0
		var top: float = o[2]
		if o.size() > 3:
			y0 = o[2]
			top = o[3]
		hseg_z(mo, mi, cur, a, 0.0, h, x, th, so)
		if y0 > 0.01:
			hseg_z(mo, mi, a, b, 0.0, y0, x, th, so)
		hseg_z(mo, mi, a, b, top, h, x, th, so)
		cur = b
	hseg_z(mo, mi, cur, z1, 0.0, h, x, th, so)


# коробка в системе «вдоль стены»: u — координата вдоль стены, v — координата поперёк (абсолютная)
func _wb(m: Material, along_x: bool, u: float, y: float, v: float, su: float, sy: float, sv: float, solid := false) -> void:
	if along_x:
		hbox(m, Vector3(u, y, v), Vector3(su, sy, sv), solid)
	else:
		hbox(m, Vector3(v, y, u), Vector3(sv, sy, su), solid)


# Настоящее окно: в стене вырезан проём (см. ops в build_home), в проёме — откосы, переплёт и прозрачное стекло,
# снаружи наличники, подоконник со снегом и ставни, внутри подоконник и шторы. so — где улица (+1/-1).
func hwin_gen(along_x: bool, c: float, cy: float, plane: float, w: float, hh: float, th: float, so: float, shut: bool) -> void:
	var white: Material = fm_white
	var y0 := cy - hh * 0.5
	var y1 := cy + hh * 0.5
	var hth := th * 0.5
	# откосы по периметру проёма
	_wb(white, along_x, c - w * 0.5 + 0.02, cy, plane, 0.04, hh, th)
	_wb(white, along_x, c + w * 0.5 - 0.02, cy, plane, 0.04, hh, th)
	_wb(white, along_x, c, y1 - 0.02, plane, w, 0.04, th)
	_wb(white, along_x, c, y0 + 0.02, plane, w, 0.04, th)
	# наличники: снаружи шире, внутри уже
	for sgn in [1.0, -1.0]:
		var cw := 0.14 if sgn == so else 0.07
		var vv: float = plane + sgn * (hth + 0.012)
		_wb(white, along_x, c, y1 + cw * 0.5, vv, w + cw * 2.0, cw, 0.024)
		for sx in [-1.0, 1.0]:
			_wb(white, along_x, c + sx * (w * 0.5 + cw * 0.5), cy + cw * 0.5, vv, cw, hh + cw, 0.024)
	# стекло (прозрачное — через него видно улицу) и крестовина переплёта
	_wb(glass_mat, along_x, c, cy, plane, w - 0.08, hh - 0.08, 0.01)
	_wb(white, along_x, c, cy, plane, 0.04, hh - 0.06, 0.05)
	if hh > 0.8:
		_wb(white, along_x, c, cy, plane, w - 0.06, 0.04, 0.05)
	# невидимая преграда в проёме, чтобы нельзя было пройти сквозь стекло
	var bx_pos := Vector3(c, cy, plane) if along_x else Vector3(plane, cy, c)
	var bx_size := Vector3(w, hh, 0.08) if along_x else Vector3(0.08, hh, w)
	add_box_col(h_body, h_xf, bx_pos, bx_size)
	# подоконники: внутренний и наружный (со снегом)
	_wb(white, along_x, c, y0 - 0.01, plane - so * (hth + 0.1), w + 0.3, 0.04, 0.24)
	_wb(white, along_x, c, y0 - 0.03, plane + so * (hth + 0.08), w + 0.4, 0.05, 0.2)
	_wb(cmat(Color(0.94, 0.96, 1.0)), along_x, c, y0 + 0.015, plane + so * (hth + 0.08), w + 0.3, 0.04, 0.17)
	if shut:
		var sc := cmat(Color(0.2, 0.38, 0.62))
		for sx in [-1.0, 1.0]:
			_wb(sc, along_x, c + sx * (w * 0.5 + 0.14 + 0.27), cy, plane + so * (hth + 0.03), 0.5, hh + 0.3, 0.04)
		# шторы и карниз внутри
		var cur_c: Material = fm_cur
		for sx in [-1.0, 1.0]:
			_wb(cur_c, along_x, c + sx * (w * 0.5 - 0.13), cy + 0.08, plane - so * (hth + 0.045), 0.3, hh + 0.06, 0.03)
		_wb(fm_rod, along_x, c, y1 + 0.17, plane - so * (hth + 0.06), w + 0.3, 0.03, 0.03)


# окно на стене вдоль X (стена в плоскости z): центр cx, высота центра cy, размер w×hh; so — где улица; shut — ставни и шторы
func hwin_x(cx: float, cy: float, z: float, w: float, hh: float, th: float, so: float, shut := false) -> void:
	hwin_gen(true, cx, cy, z, w, hh, th, so, shut)


# окно на стене вдоль Z (стена в плоскости x)
func hwin_z(cz: float, cy: float, x: float, w: float, hh: float, th: float, so: float, shut := false) -> void:
	hwin_gen(false, cz, cy, x, w, hh, th, so, shut)


# дверная коробка: откосы и наличники с обеих сторон; c — центр проёма вдоль стены, top — высота проёма
func hdoorframe(along_x: bool, c: float, w: float, top: float, plane: float, th: float) -> void:
	var wood: Material = fm_white
	var hth := th * 0.5
	_wb(wood, along_x, c - w * 0.5 + 0.01, top * 0.5, plane, 0.02, top, th)
	_wb(wood, along_x, c + w * 0.5 - 0.01, top * 0.5, plane, 0.02, top, th)
	_wb(wood, along_x, c, top - 0.01, plane, w, 0.02, th)
	for sgn in [1.0, -1.0]:
		var vv: float = plane + sgn * (hth + 0.012)
		_wb(wood, along_x, c, top + 0.045, vv, w + 0.18, 0.09, 0.024)
		for sx in [-1.0, 1.0]:
			_wb(wood, along_x, c + sx * (w * 0.5 + 0.045), top * 0.5 + 0.045, vv, 0.09, top + 0.09, 0.024)


func hceil(x0: float, x1: float, z0: float, z1: float, y: float, m: Material) -> void:
	hbox(m, Vector3((x0 + x1) * 0.5, y - 0.03, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.06, z1 - z0))


# двускатная крыша с коньком вдоль X и снежной шапкой сверху
func hroof(cx: float, cz: float, len_x: float, dep: float, base_y: float, rh: float, c: Color) -> void:
	var bw := dep + 1.0
	var rot := Basis(Vector3.UP, PI * 0.5)
	var pm := PrismMesh.new()
	pm.size = Vector3(bw, rh, len_x + 1.0)
	bb(h_vb, cmat(c), h_xf * Transform3D(rot, Vector3(cx, base_y + rh * 0.5, cz)), pm)
	# снег: тот же уклон, чуть уже и выше слоем ~13 см
	var bw2 := bw - 0.5
	var rh2 := rh * bw2 / bw
	var sm := PrismMesh.new()
	sm.size = Vector3(bw2, rh2, len_x + 0.6)
	var by := base_y + (rh - rh2) + 0.13
	bb(h_vb, cmat(Color(0.94, 0.96, 0.99)), h_xf * Transform3D(rot, Vector3(cx, by + rh2 * 0.5, cz)), sm)


# светильник (включается ночью вместе со светом в окнах)
func hlight(pos: Vector3, r := 6.0, en := 0.9) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.omni_range = r
	l.light_energy = en
	l.light_color = Color(1.0, 0.85, 0.6)
	l.visible = night
	h_root.add_child(l)
	home_lights.append(l)


# створка с лёгкой подсветкой + коллайдер
func make_leaf_lit(pv: Node3D, size: Vector3, off: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var lm := mat(col)
	lm.emission_enabled = true
	lm.emission = col
	lm.emission_energy_multiplier = 0.4
	mi.material_override = lm
	mi.position = off
	pv.add_child(mi)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size + Vector3(0.0, 0.0, 0.0)
	cs.shape = bs
	cs.position = off
	sb.add_child(cs)
	pv.add_child(sb)


# дверная створка на петле: hinge — в системе дома; along_x — створка вдоль X (иначе вдоль Z); ext — в какую сторону от петли
func hdoor(hinge: Vector3, along_x: bool, ext: float, w: float, hh: float, ang: float, c: Color, nm: String, key: String) -> void:
	var pv := Node3D.new()
	pv.position = hinge
	h_root.add_child(pv)
	var size := Vector3(w, hh, 0.06) if along_x else Vector3(0.06, hh, w)
	var off := Vector3(ext * w * 0.5, hh * 0.5, 0.0) if along_x else Vector3(0.0, hh * 0.5, ext * w * 0.5)
	make_leaf_lit(pv, size, off, c)
	# филёнки с двух сторон
	var pc := c.darkened(0.14)
	for sd in [-1.0, 1.0]:
		var psz := Vector3(w * 0.62, hh * 0.3, 0.02) if along_x else Vector3(0.02, hh * 0.3, w * 0.62)
		for py in [0.27, 0.73]:
			var po := Vector3(ext * w * 0.5, hh * py, sd * 0.03) if along_x else Vector3(sd * 0.03, hh * py, ext * w * 0.5)
			box(pv, psz, po, pc)
	var hp := Vector3(ext * (w - 0.12), hh * 0.5, 0.0) if along_x else Vector3(0.0, hh * 0.5, ext * (w - 0.12))
	box(pv, Vector3(0.06, 0.06, 0.15) if along_x else Vector3(0.15, 0.06, 0.06), hp, Color(0.85, 0.78, 0.45))
	var t := add_target(pv, off, 1.0 if hh > 1.5 else 1.7, "swing", key, "foot")   # низкую калитку берём в прицел с запасом
	t["name"] = nm
	t["pivots"] = [pv]
	t["angs"] = [ang]
	swings.append(t)


# большие двустворчатые ворота гаража (открываются наружу, одна цель на обе створки)
func hgate(cx: float, z: float, w: float, hh: float, c: Color, nm := "ворота гаража", key := "garage_gate") -> void:
	var gc := Node3D.new()
	gc.position = Vector3(cx, 0.0, z)
	h_root.add_child(gc)
	var gt := add_target(gc, Vector3(0.0, hh * 0.5, 0.0), 1.8, "swing", key, "foot")
	gt["name"] = nm
	var pvs: Array = []
	var angs: Array = []
	var lw := w * 0.5
	var rib := Color(minf(c.r * 1.35, 1.0), minf(c.g * 1.35, 1.0), minf(c.b * 1.35, 1.0))
	for sx in [-1.0, 1.0]:
		var pv := Node3D.new()
		pv.position = Vector3(cx + sx * w * 0.5, 0.0, z)
		h_root.add_child(pv)
		make_leaf(pv, Vector3(lw - 0.01, hh, 0.08), Vector3(-sx * lw * 0.5, hh * 0.5, 0.0), c)
		for ry in [hh * 0.17, hh * 0.5, hh * 0.83]:
			box(pv, Vector3(lw - 0.2, 0.08, 0.04), Vector3(-sx * lw * 0.5, ry, 0.05), rib)
		box(pv, Vector3(0.05, 0.3, 0.06), Vector3(-sx * (lw - 0.15), hh * 0.5, 0.07), Color(0.1, 0.1, 0.1))
		pvs.append(pv)
		angs.append(sx * 1.75)
	gt["pivots"] = pvs
	gt["angs"] = angs
	swings.append(gt)


func build_home() -> void:
	h_vb = {}
	glass_mat = StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.72, 0.86, 0.95, 0.16)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.05
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	home_lights.clear()
	home_fill.clear()
	h_body = StaticBody3D.new()
	h_body.name = "HomeBody"
	add_child(h_body)
	h_xf = Transform3D(Basis.IDENTITY, HOME_POS)
	h_root = Node3D.new()
	h_root.name = "Home"
	h_root.transform = h_xf
	add_child(h_root)

	var wall_o := cmat(Color(0.86, 0.74, 0.48))      # снаружи — тёплая охра
	var wall_i := fmat(Color(0.93, 0.9, 0.82))       # внутри — побелка
	var gar_o := cmat(Color(0.6, 0.58, 0.56))        # гараж — серый шлакоблок
	var gar_i := fmat(Color(0.74, 0.74, 0.72))
	fm_white = fmat(Color(0.95, 0.95, 0.92))
	fm_cur = fmat(Color(0.82, 0.66, 0.5))
	fm_rod = fmat(Color(0.3, 0.22, 0.14))
	var th := 0.25
	var ith := 0.15
	var snow := Color(0.94, 0.96, 0.99)

	# --- полы
	hfb(Color(0.5, 0.36, 0.22), Vector3(-2.5, 0.05, 0.0), Vector3(11.25, 0.1, 9.25))
	add_box_col(h_body, h_xf, Vector3(-2.5, 0.06, 0.0), Vector3(11.25, 0.12, 9.25))        # пол дома: коллайдер вровень с полом
	hfb(Color(0.5, 0.5, 0.52), Vector3(7.0, 0.05, -1.0), Vector3(8.25, 0.1, 11.25), true)
	hfb(Color(0.58, 0.4, 0.24), Vector3(-4.475, 0.11, 1.975), Vector3(6.8, 0.02, 4.8))      # зал — доски
	hfb(Color(0.66, 0.64, 0.6), Vector3(0.975, 0.11, 1.975), Vector3(3.8, 0.02, 4.8))       # прихожая — плитка
	hfb(Color(0.62, 0.46, 0.3), Vector3(-5.225, 0.11, -2.475), Vector3(5.3, 0.02, 3.8))     # спальня — доски
	hfb(Color(0.85, 0.82, 0.74), Vector3(0.225, 0.11, -2.475), Vector3(5.3, 0.02, 3.8))     # кухня — плитка

	# --- наружные стены дома (фасад на юг, +z)
	hwall_x(wall_o, wall_i, -8.125, 3.125, 4.5, HH, th, 1.0, [[1.0, 1.0, 2.1], [-6.4, 1.4, 1.0, 2.3], [-3.2, 1.4, 1.0, 2.3]])
	hwall_x(wall_o, wall_i, -8.125, 3.125, -4.5, HH, th, -1.0, [[-5.0, 1.2, 1.15, 2.35], [1.0, 1.2, 1.15, 2.15]])
	hwall_z(wall_o, wall_i, -4.375, 4.375, -8.0, HH, th, -1.0, [[3.7, 1.1, 1.0, 2.3], [-3.6, 1.1, 1.0, 2.3]])
	# перегородка дом/гараж с дверью в гараж
	hwall_z(gar_i, wall_i, -4.375, 4.375, 3.0, HGH, th, 1.0, [[2.1, 1.0, 2.1]])
	# --- стены гаража
	hwall_x(gar_o, gar_i, 3.125, 11.125, 4.5, HGH, th, 1.0, [[7.0, 4.6, 2.6]])
	hwall_x(gar_o, gar_i, 3.125, 11.125, -6.5, HGH, th, -1.0, [[4.7, 1.0, 2.15, 2.65], [9.3, 1.0, 2.15, 2.65]])
	hwall_z(gar_o, gar_i, -6.375, 4.375, 11.0, HGH, th, 1.0, [[-1.0, 1.2, 2.15, 2.65], [-4.0, 1.2, 2.15, 2.65]])
	hseg_z(gar_o, gar_i, -6.375, -4.625, 0.0, HGH, 3.0, th, -1.0)
	# --- внутренние стены: спальня | кухня сзади, зал | прихожая спереди
	hwall_x(wall_i, wall_i, -7.875, 2.875, -0.5, HH, ith, 1.0, [[-5.2, 1.0, 2.1], [0.0, 1.6, 2.2]])
	hseg_z(wall_i, wall_i, -4.375, -0.575, 0.0, HH, -2.5, ith, 1.0)
	hwall_z(wall_i, wall_i, -0.425, 4.375, -1.0, HH, ith, 1.0, [[2.1, 1.8, 2.2]])
	hceil(-7.875, 2.875, -4.375, 4.375, HH, fmat(Color(0.96, 0.94, 0.9)))
	hceil(3.125, 10.875, -6.375, 4.375, HGH, fmat(Color(0.82, 0.82, 0.8)))

	# --- цоколь
	var pl := cmat(Color(0.42, 0.42, 0.44))
	hbox(pl, Vector3(-3.875, 0.25, 4.685), Vector3(8.75, 0.5, 0.12))
	hbox(pl, Vector3(2.375, 0.25, 4.685), Vector3(1.75, 0.5, 0.12))
	hbox(pl, Vector3(-2.5, 0.25, -4.685), Vector3(11.5, 0.5, 0.12))
	hbox(pl, Vector3(-8.185, 0.25, 0.0), Vector3(0.12, 0.5, 9.5))
	hbox(pl, Vector3(7.0, 0.25, -6.685), Vector3(8.5, 0.5, 0.12))
	hbox(pl, Vector3(11.185, 0.25, -1.0), Vector3(0.12, 0.5, 11.5))

	# --- окна (проёмы вырезаны в стенах выше) и дверные коробки
	hwin_x(-6.4, 1.65, 4.5, 1.4, 1.3, th, 1.0, true)
	hwin_x(-3.2, 1.65, 4.5, 1.4, 1.3, th, 1.0, true)
	hwin_x(-5.0, 1.75, -4.5, 1.2, 1.2, th, -1.0, true)      # спальня
	hwin_x(1.0, 1.65, -4.5, 1.2, 1.0, th, -1.0, true)       # кухня над мойкой
	hwin_z(3.7, 1.65, -8.0, 1.1, 1.3, th, -1.0, true)       # зал
	hwin_z(-3.6, 1.65, -8.0, 1.1, 1.3, th, -1.0, true)      # спальня
	hwin_z(-1.0, 2.4, 11.0, 1.2, 0.5, th, 1.0)              # гараж (высоко)
	hwin_z(-4.0, 2.4, 11.0, 1.2, 0.5, th, 1.0)
	hwin_x(4.7, 2.4, -6.5, 1.0, 0.5, th, -1.0)
	hwin_x(9.3, 2.4, -6.5, 1.0, 0.5, th, -1.0)
	hdoorframe(true, 1.0, 1.0, 2.1, 4.5, th)                # входная
	hdoorframe(false, 2.1, 1.0, 2.1, 3.0, th)               # в гараж
	hdoorframe(true, -5.2, 1.0, 2.1, -0.5, ith)             # в спальню

	# --- крыши и труба
	hroof(-2.5, 0.0, 11.25, 9.25, HH, 2.2, Color(0.45, 0.18, 0.12))
	hroof(7.625, -1.0, 7.0, 11.25, HGH, 1.7, Color(0.3, 0.3, 0.34))
	hfb(Color(0.55, 0.22, 0.16), Vector3(-7.375, 4.5, 0.09), Vector3(0.5, 3.2, 0.5))
	hfb(snow, Vector3(-7.375, 6.12, 0.09), Vector3(0.62, 0.1, 0.62))
	hfb(Color(0.2, 0.2, 0.22), Vector3(-7.375, 6.2, 0.09), Vector3(0.3, 0.08, 0.3))

	# --- крыльцо с козырьком
	hfb(Color(0.55, 0.5, 0.45), Vector3(1.0, 0.06, 5.4), Vector3(2.6, 0.12, 1.5), true)
	hfb(Color(0.5, 0.46, 0.42), Vector3(1.0, 0.03, 6.4), Vector3(1.6, 0.06, 0.55), true)
	for px in [-0.15, 2.15]:
		hfb(Color(0.9, 0.9, 0.86), Vector3(px, 1.3, 5.95), Vector3(0.12, 2.3, 0.12))
	hbox(cmat(Color(0.45, 0.18, 0.12)), Vector3(1.0, 2.55, 5.4), Vector3(2.8, 0.1, 1.9), false, Vector3(8.0, 0.0, 0.0))
	hbox(cmat(snow), Vector3(1.0, 2.66, 5.4), Vector3(2.6, 0.1, 1.75), false, Vector3(8.0, 0.0, 0.0))
	hbox(lamp_mat, Vector3(1.0, 2.35, 4.7), Vector3(0.3, 0.1, 0.14))

	# --- площадка перед гаражом и расчищенная дорога до улицы
	var road_end := HOME_ROAD_TO_Z - HOME_POS.z + 0.5
	hfb(Color(0.6, 0.62, 0.66), Vector3(7.0, 0.05, 7.0), Vector3(6.6, 0.1, 4.8), true)
	var rl := road_end - 9.4
	hfb(Color(0.6, 0.62, 0.66), Vector3(7.0, 0.05, 9.4 + rl * 0.5), Vector3(4.6, 0.1, rl), true)
	hbox(lamp_mat, Vector3(7.0, 2.85, 4.72), Vector3(0.3, 0.1, 0.14))

	# --- сугробы у стен
	hfb(snow, Vector3(-2.5, 0.2, -5.0), Vector3(11.0, 0.4, 0.8))
	hfb(snow, Vector3(-8.5, 0.2, 0.0), Vector3(0.8, 0.4, 8.6))
	hfb(snow, Vector3(7.0, 0.2, -7.0), Vector3(8.0, 0.4, 0.8))
	hfb(snow, Vector3(11.5, 0.2, -1.0), Vector3(0.8, 0.4, 10.6))

	# --- двери и ворота
	hdoor(Vector3(0.52, HF + 0.005, 4.5), true, 1.0, 0.96, 1.955, -1.75, Color(0.58, 0.38, 0.2), "дверь", "home_door")
	hdoor(Vector3(3.0, HF - 0.005, 2.58), false, -1.0, 0.96, 1.955, -1.6, Color(0.6, 0.42, 0.26), "дверь в гараж", "home_garage_door")
	hdoor(Vector3(-5.68, HF + 0.005, -0.5), true, 1.0, 0.96, 1.955, 1.6, Color(0.7, 0.62, 0.5), "дверь в спальню", "home_bed_door")
	hgate(7.0, 4.5, 4.6, 2.6, Color(0.22, 0.4, 0.3))

	build_home_rooms()
	build_home_garlands()
	build_home_yard()
	flush(h_vb, self)


# мебель и обстановка всех комнат
func build_home_rooms() -> void:
	var yb := HF
	# --- спальня (x -8..-2.5, z -4.5..-0.5)
	hfb(Color(0.45, 0.3, 0.18), Vector3(-5.0, yb + 0.18, -3.3), Vector3(1.7, 0.36, 2.1))
	add_box_col(h_body, h_xf, Vector3(-5.0, yb + 0.28, -3.3), Vector3(1.7, 0.56, 2.1))        # кровать (по верху матраса)
	hfb(Color(0.9, 0.9, 0.92), Vector3(-5.0, yb + 0.46, -3.3), Vector3(1.6, 0.2, 2.0))
	hfb(Color(0.62, 0.2, 0.24), Vector3(-5.0, yb + 0.58, -2.75), Vector3(1.62, 0.06, 1.2))
	hfb(Color(0.97, 0.97, 0.95), Vector3(-5.4, yb + 0.62, -4.0), Vector3(0.6, 0.12, 0.38))
	hfb(Color(0.97, 0.97, 0.95), Vector3(-4.6, yb + 0.62, -4.0), Vector3(0.6, 0.12, 0.38))
	hfb(Color(0.4, 0.27, 0.16), Vector3(-5.0, yb + 0.6, -4.33), Vector3(1.8, 0.95, 0.07))
	for nx in [-6.25, -3.75]:
		hfb(Color(0.5, 0.35, 0.2), Vector3(nx, yb + 0.25, -4.1), Vector3(0.45, 0.5, 0.4), true)
		hbox(lamp_mat, Vector3(nx, yb + 0.6, -4.1), Vector3(0.16, 0.2, 0.16))
	hfb(Color(0.4, 0.27, 0.16), Vector3(-7.55, yb + 1.1, -1.9), Vector3(0.6, 2.2, 1.6), true)
	hfb(Color(0.25, 0.17, 0.1), Vector3(-7.24, yb + 1.1, -1.9), Vector3(0.02, 2.0, 0.03))
	hfb(Color(0.8, 0.72, 0.4), Vector3(-7.23, yb + 1.1, -2.0), Vector3(0.03, 0.2, 0.03))
	hfb(Color(0.8, 0.72, 0.4), Vector3(-7.23, yb + 1.1, -1.8), Vector3(0.03, 0.2, 0.03))
	hfb(Color(0.55, 0.25, 0.22), Vector3(-5.0, yb + 0.006, -1.3), Vector3(2.4, 0.012, 1.2))
	hlight(Vector3(-5.2, 2.5, -2.4), 6.0, 0.8)

	# --- кухня (x -2.5..3, z -4.5..-0.5)
	hfb(Color(0.62, 0.45, 0.28), Vector3(-0.15, yb + 0.44, -4.05), Vector3(4.5, 0.88, 0.6), true)
	hfb(Color(0.22, 0.22, 0.25), Vector3(-0.15, yb + 0.9, -4.03), Vector3(4.55, 0.05, 0.66))
	hfb(Color(0.9, 0.9, 0.88), Vector3(-0.7, yb + 0.43, -3.76), Vector3(0.6, 0.86, 0.06))                # плита
	for bxp in [-0.85, -0.55]:
		for bzp in [-4.15, -3.9]:
			hfb(Color(0.08, 0.08, 0.09), Vector3(bxp, yb + 0.935, bzp), Vector3(0.14, 0.012, 0.14))
	hfb(Color(0.15, 0.15, 0.17), Vector3(-0.7, yb + 0.4, -3.725), Vector3(0.45, 0.3, 0.02))
	hfb(Color(0.76, 0.78, 0.8), Vector3(1.0, yb + 0.925, -4.03), Vector3(0.7, 0.03, 0.45))             # мойка
	hfb(Color(0.7, 0.72, 0.75), Vector3(1.0, yb + 1.1, -4.25), Vector3(0.04, 0.25, 0.04))
	hfb(Color(0.62, 0.45, 0.28), Vector3(-1.8, yb + 1.8, -4.2), Vector3(1.2, 0.7, 0.34))              # навесные шкафы
	hfb(Color(0.62, 0.45, 0.28), Vector3(0.2, yb + 1.8, -4.2), Vector3(0.6, 0.7, 0.34))
	hfb(Color(0.7, 0.7, 0.72), Vector3(-0.7, yb + 1.75, -4.15), Vector3(0.65, 0.12, 0.45))            # вытяжка
	hfb(Color(0.95, 0.95, 0.96), Vector3(2.5, yb + 0.925, -4.0), Vector3(0.7, 1.85, 0.68), true)       # холодильник
	hfb(Color(0.6, 0.6, 0.62), Vector3(2.12, yb + 1.2, -3.66), Vector3(0.03, 0.5, 0.04))
	var tw := Color(0.5, 0.34, 0.2)
	hfb(tw, Vector3(-0.6, yb + 0.74, -2.2), Vector3(1.3, 0.05, 0.85))                                  # стол
	hfb(Color(0.9, 0.88, 0.8), Vector3(-0.6, yb + 0.77, -2.2), Vector3(0.9, 0.01, 0.5))
	for lx in [-0.55, 0.55]:
		for lz in [-0.35, 0.35]:
			hfb(tw, Vector3(-0.6 + lx, yb + 0.36, -2.2 + lz), Vector3(0.06, 0.72, 0.06))
	add_box_col(h_body, h_xf, Vector3(-0.6, yb + 0.4, -2.2), Vector3(1.3, 0.8, 0.85))
	for cp in [Vector2(-1.15, -2.85), Vector2(-0.05, -2.85), Vector2(-1.15, -1.55), Vector2(-0.05, -1.55)]:
		hfb(tw, Vector3(cp.x, yb + 0.22, cp.y), Vector3(0.4, 0.44, 0.4), true)
		hfb(tw, Vector3(cp.x, yb + 0.65, cp.y + (-0.18 if cp.y < -2.2 else 0.18)), Vector3(0.4, 0.4, 0.04))
	hbox(lamp_mat, Vector3(-0.6, HH - 0.25, -2.2), Vector3(0.35, 0.12, 0.35))
	hfb(Color(0.2, 0.2, 0.2), Vector3(-0.6, HH - 0.1, -2.2), Vector3(0.02, 0.2, 0.02))
	hlight(Vector3(0.2, 2.5, -2.4), 6.0, 0.8)

	# --- зал (x -8..-1, z -0.5..4.5)
	hfb(Color(0.93, 0.91, 0.86), Vector3(-7.375, yb + 1.25, 0.09), Vector3(1.0, 2.5, 1.0), true)       # печь
	hfb(Color(0.3, 0.3, 0.33), Vector3(-7.375, yb + 0.5, 0.62), Vector3(0.36, 0.3, 0.03))
	hfb(Color(0.18, 0.18, 0.2), Vector3(-7.375, 2.7, 0.09), Vector3(0.2, 0.5, 0.2))
	hfb(Color(0.4, 0.27, 0.16), Vector3(-7.62, yb + 0.25, 2.4), Vector3(0.45, 0.5, 1.4), true)         # тумба и телевизор
	hfb(Color(0.06, 0.06, 0.07), Vector3(-7.78, yb + 1.0, 2.4), Vector3(0.06, 0.62, 1.05))
	hfb(Color(0.1, 0.14, 0.2), Vector3(-7.74, yb + 1.0, 2.4), Vector3(0.02, 0.54, 0.95))
	var sofa := Color(0.35, 0.4, 0.55)
	hfb(sofa, Vector3(-4.15, yb + 0.22, 2.4), Vector3(0.95, 0.44, 2.2), true)                          # диван
	hfb(sofa, Vector3(-3.72, yb + 0.68, 2.4), Vector3(0.22, 0.5, 2.2))
	hfb(sofa, Vector3(-4.15, yb + 0.5, 1.4), Vector3(0.95, 0.2, 0.2))
	hfb(sofa, Vector3(-4.15, yb + 0.5, 3.4), Vector3(0.95, 0.2, 0.2))
	hfb(Color(0.5, 0.34, 0.2), Vector3(-5.8, yb + 0.2, 2.4), Vector3(0.7, 0.4, 1.0), true)             # журнальный столик
	hfb(Color(0.5, 0.2, 0.2), Vector3(-5.5, yb + 0.006, 2.4), Vector3(3.4, 0.012, 2.4))                # ковёр
	hfb(Color(0.36, 0.24, 0.14), Vector3(-3.0, yb + 0.95, -0.2), Vector3(1.8, 1.9, 0.4), true)         # сервант
	hfb(Color(0.62, 0.72, 0.78), Vector3(-3.0, yb + 1.3, -0.0), Vector3(1.5, 0.9, 0.02))
	hbox(lamp_mat, Vector3(-4.5, HH - 0.25, 2.2), Vector3(0.4, 0.12, 0.4))
	hfb(Color(0.2, 0.2, 0.2), Vector3(-4.5, HH - 0.1, 2.2), Vector3(0.02, 0.2, 0.02))
	hlight(Vector3(-4.5, 2.5, 2.2), 7.0, 0.9)

	# --- прихожая (x -1..3, z -0.5..4.5)
	hfb(Color(0.4, 0.4, 0.38), Vector3(1.0, yb + 0.006, 3.85), Vector3(1.0, 0.012, 0.6))               # коврик
	hfb(Color(0.45, 0.3, 0.18), Vector3(-0.65, yb + 0.45, 3.6), Vector3(0.3, 0.9, 1.0), true)          # обувница
	hfb(Color(0.3, 0.2, 0.12), Vector3(2.7, yb + 1.7, 1.2), Vector3(0.1, 0.12, 1.2))                   # вешалка
	hfb(Color(0.55, 0.12, 0.12), Vector3(2.62, yb + 1.45, 0.9), Vector3(0.1, 0.55, 0.3))               # куртка
	hbox(lamp_mat, Vector3(1.0, HH - 0.12, 2.3), Vector3(0.3, 0.08, 0.3))
	hlight(Vector3(1.0, 2.5, 2.3), 5.5, 0.8)

	# --- гараж (x 3..11, z -6.5..4.5)
	var gy := HG
	hfb(Color(0.45, 0.32, 0.2), Vector3(7.0, gy + 0.9, -6.0), Vector3(3.2, 0.06, 0.7))                 # верстак
	for lx in [-1.5, 1.5]:
		hfb(Color(0.3, 0.2, 0.12), Vector3(7.0 + lx, gy + 0.45, -6.0), Vector3(0.08, 0.9, 0.6))
	hfb(Color(0.4, 0.28, 0.16), Vector3(7.0, gy + 0.3, -6.0), Vector3(3.0, 0.05, 0.6))
	add_box_col(h_body, h_xf, Vector3(7.0, gy + 0.45, -6.0), Vector3(3.2, 0.9, 0.7))
	hfb(Color(0.65, 0.5, 0.35), Vector3(7.0, gy + 1.75, -6.34), Vector3(3.2, 1.0, 0.04))               # стенд с инструментами
	for tx in [-1.2, -0.6, 0.0, 0.7, 1.3]:
		hfb(Color(0.75, 0.2, 0.15) if tx < 0.0 else Color(0.2, 0.2, 0.22), Vector3(7.0 + tx, gy + 1.8, -6.3), Vector3(0.08, 0.5, 0.03))
	hfb(Color(0.2, 0.25, 0.3), Vector3(8.2, gy + 0.98, -6.0), Vector3(0.18, 0.1, 0.2))                 # тиски
	add_box_col(h_body, h_xf, Vector3(10.65, gy + 1.0, -2.0), Vector3(0.4, 2.0, 3.6))                  # стеллаж
	for pz in [-3.78, -2.6, -1.4, -0.22]:
		hfb(Color(0.4, 0.4, 0.42), Vector3(10.65, gy + 1.0, pz), Vector3(0.06, 2.0, 0.06))
	hfb(Color(0.5, 0.4, 0.3), Vector3(10.84, gy + 1.0, -2.0), Vector3(0.03, 2.0, 3.6))
	for sy in [0.5, 1.0, 1.5, 2.0]:
		hfb(Color(0.55, 0.42, 0.28), Vector3(10.65, gy + sy, -2.0), Vector3(0.44, 0.04, 3.6))
	var boxes := [Color(0.7, 0.55, 0.35), Color(0.75, 0.2, 0.15), Color(0.2, 0.35, 0.6), Color(0.6, 0.6, 0.62)]
	for i in 9:
		var bz := -3.6 + float(i) * 0.4
		hfb(boxes[i % 4], Vector3(10.6, gy + 0.67 + float(i % 3) * 0.5, bz), Vector3(0.3, 0.3, 0.3))
	for i in 3:
		hcyl(Color(0.08, 0.08, 0.09), Vector3(4.0, gy + 0.11 + float(i) * 0.22, -5.6), 0.33, 0.22)    # шины
	add_box_col(h_body, h_xf, Vector3(4.0, gy + 0.35, -5.6), Vector3(0.7, 0.7, 0.7))
	hcyl(Color(0.2, 0.3, 0.55), Vector3(4.2, gy + 0.45, -4.4), 0.3, 0.9)                                # бочка
	add_box_col(h_body, h_xf, Vector3(4.2, gy + 0.45, -4.4), Vector3(0.6, 0.9, 0.6))
	hfb(Color(0.8, 0.15, 0.1), Vector3(4.0, gy + 0.2, -3.4), Vector3(0.28, 0.4, 0.2), true)            # канистра
	for lx in [6.0, 8.0]:
		hbox(lamp_mat, Vector3(lx, HGH - 0.1, -1.0), Vector3(1.2, 0.05, 0.12))
	hlight(Vector3(7.0, 2.8, -1.0), 9.0, 1.0)
	hlight(Vector3(7.0, 3.0, 5.4), 9.0, 1.0)
	hlight(Vector3(1.0, 2.6, 5.5), 5.0, 0.8)


# ---------------------------------------------------------------- двор вокруг дома
# Участок ~56 × 52 м: забор-штакетник с воротами и калиткой, расчищенные дорожки, баня, сарай, теплица, грядки,
# колодец, скамейка, будка, снеговик, яблони, берёзы и ёлки. Координаты — в системе дома (x вправо, z к улице).
const YARD_X0 := -26.0
const YARD_X1 := 30.0
const YARD_Z0 := -24.0
const YARD_Z1 := 28.0


func hsph(c: Color, pos: Vector3, rx: float, ry: float, rz: float) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 5
	bb(h_vb, cmat(c), h_xf * Transform3D(Basis.from_scale(Vector3(rx, ry, rz)), pos), sm)


# крыша-«домик» для небольших построек: ридж вдоль X (alongx) или вдоль Z, со снегом
func hgable(cx: float, cz: float, len_c: float, dep: float, base_y: float, rh: float, c: Color, ridge_x := true) -> void:
	var bw := dep + 0.7
	var rot := Basis(Vector3.UP, PI * 0.5) if ridge_x else Basis.IDENTITY
	var pm := PrismMesh.new()
	pm.size = Vector3(bw, rh, len_c + 0.6)
	bb(h_vb, cmat(c), h_xf * Transform3D(rot, Vector3(cx, base_y + rh * 0.5, cz)), pm)
	var bw2 := bw - 0.3
	var rh2 := rh * bw2 / bw
	var sm := PrismMesh.new()
	sm.size = Vector3(bw2, rh2, len_c + 0.4)
	bb(h_vb, cmat(Color(0.94, 0.96, 0.99)), h_xf * Transform3D(rot, Vector3(cx, base_y + (rh - rh2) + 0.1 + rh2 * 0.5, cz)), sm)


func hcol_cyl(pos: Vector3, r: float, hgt: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = hgt
	cs.shape = sh
	cs.position = HOME_POS + pos + Vector3(0.0, hgt * 0.5, 0.0)
	h_body.add_child(cs)


# дерево из карты (исправленная модель) во дворе
func yard_tree(kind: String, lp: Vector3, sc: float, yaw: float, idx := 0) -> void:
	var lst: Array = tree_by_kind.get(kind, [])
	if lst.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = lst[idx % lst.size()]
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), lp)
	h_root.add_child(mi)
	hcol_cyl(lp, 0.34 * sc, 3.0)


# один пролёт штакетника вдоль оси (along_x: z = const) от a до b
func _fence_seg(along_x: bool, a: float, b: float, f: float) -> void:
	var l := b - a
	if l < 0.05:
		return
	var post_c := cmat(Color(0.36, 0.27, 0.18))
	var pk1 := cmat(Color(0.56, 0.42, 0.27))
	var pk2 := cmat(Color(0.5, 0.37, 0.23))
	var snow_c := cmat(Color(0.94, 0.96, 0.99))
	var np := maxi(2, int(ceil(l / 2.5)) + 1)
	for i in np:
		var u := a + l * float(i) / float(np - 1)
		_wb(post_c, along_x, u, 0.85, f, 0.15, 1.7, 0.15)
		_wb(snow_c, along_x, u, 1.72, f, 0.21, 0.07, 0.21)
	_wb(post_c, along_x, (a + b) * 0.5, 0.42, f - 0.05, l, 0.07, 0.04)
	_wb(post_c, along_x, (a + b) * 0.5, 1.12, f - 0.05, l, 0.07, 0.04)
	var n := int(l / 0.19)
	for k in n:
		var u2 := a + 0.1 + float(k) * (l - 0.2) / maxf(float(n - 1), 1.0)
		_wb(pk1 if k % 2 == 0 else pk2, along_x, u2, 0.76, f + 0.0, 0.11, 1.45, 0.025)
	_wb(snow_c, along_x, (a + b) * 0.5, 0.1, f, l, 0.2, 0.55)
	if along_x:
		add_box_col(h_body, h_xf, Vector3((a + b) * 0.5, 0.8, f), Vector3(l, 1.6, 0.14))
	else:
		add_box_col(h_body, h_xf, Vector3(f, 0.8, (a + b) * 0.5), Vector3(0.14, 1.6, l))


# забор по прямой; gaps = [[центр, ширина], ...] — проёмы для ворот и калитки
func hfence(a0: float, a1: float, f: float, along_x: bool, gaps: Array) -> void:
	var gs := gaps.duplicate()
	gs.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var cur := a0
	for g: Array in gs:
		_fence_seg(along_x, cur, g[0] - g[1] * 0.5, f)
		cur = g[0] + g[1] * 0.5
	_fence_seg(along_x, cur, a1, f)


func yard_free(x: float, z: float, pad := 0.0) -> bool:
	if x > -9.5 - pad and x < 12.5 + pad and z > -8.0 - pad and z < 8.0 + pad:
		return false              # дом, гараж, крыльцо
	if x > 3.9 - pad and x < 10.1 + pad and z > 6.0:
		return false              # подъезд к гаражу
	if x > 0.0 - pad and x < 2.0 + pad and z > 6.0:
		return false              # дорожка к калитке
	return true


func build_home_yard() -> void:
	var snow := Color(0.94, 0.96, 0.99)
	var log_c := Color(0.42, 0.28, 0.16)
	var log_d := Color(0.34, 0.22, 0.12)
	var paint_g := Color(0.22, 0.4, 0.3)
	# --- забор по периметру; ворота для машины напротив подъезда и калитка напротив крыльца
	var gate_x := 7.0
	var gate_w := 5.0
	var wick_x := 1.0
	hfence(YARD_X0, YARD_X1, YARD_Z1, true, [[gate_x, gate_w], [wick_x, 1.1]])
	hfence(YARD_X0, YARD_X1, YARD_Z0, true, [])
	hfence(YARD_Z0, YARD_Z1, YARD_X0, false, [])
	hfence(YARD_Z0, YARD_Z1, YARD_X1, false, [])
	# столбы ворот и калитки
	for px in [gate_x - gate_w * 0.5 - 0.12, gate_x + gate_w * 0.5 + 0.12, wick_x - 0.62, wick_x + 0.62]:
		hfb(Color(0.3, 0.3, 0.32), Vector3(px, 1.0, YARD_Z1), Vector3(0.28, 2.0, 0.28), true)
		hfb(snow, Vector3(px, 2.05, YARD_Z1), Vector3(0.34, 0.1, 0.34))
	hgate(gate_x, YARD_Z1, gate_w, 1.55, paint_g, "ворота во двор", "yard_gate")
	hdoor(Vector3(wick_x - 0.5, 0.0, YARD_Z1), true, 1.0, 1.0, 1.25, -1.75, paint_g.lightened(0.1), "калитку", "yard_wicket")
	# --- расчищенные дорожки
	var path_c := Color(0.6, 0.62, 0.66)
	hfb(path_c, Vector3(wick_x, 0.015, (6.7 + YARD_Z1) * 0.5), Vector3(1.4, 0.03, YARD_Z1 - 6.7))
	hfb(path_c, Vector3(-6.0, 0.015, 8.3), Vector3(14.0, 0.03, 1.1))                              # вдоль фасада на запад
	hfb(path_c, Vector3(-16.0, 0.015, 14.0), Vector3(1.0, 0.03, 12.0))                             # к колодцу и скамейке
	hfb(path_c, Vector3(-15.0, 0.015, -3.0), Vector3(1.2, 0.03, 22.0))                             # к бане по западной стороне дома
	hfb(path_c, Vector3(-11.0, 0.015, -9.5), Vector3(8.0, 0.03, 1.1))
	hfb(path_c, Vector3(14.5, 0.015, 8.0), Vector3(10.0, 0.03, 1.1))                               # к сараю
	hfb(path_c, Vector3(18.5, 0.015, -3.0), Vector3(1.1, 0.03, 22.0))
	# --- баня (рубленая, с трубой и тамбуром)
	var bx := -16.0
	var bz := -14.0
	hfb(log_c, Vector3(bx, 1.3, bz), Vector3(4.6, 2.6, 3.6), true)
	for yy in range(1, 11):
		var ly := float(yy) * 0.25
		hfb(log_d, Vector3(bx, ly, bz), Vector3(4.66, 0.04, 3.66))
	hfb(Color(0.28, 0.2, 0.12), Vector3(bx, 0.05, bz), Vector3(4.9, 0.3, 3.9))
	hgable(bx, bz, 4.6, 3.6, 2.6, 1.3, Color(0.3, 0.2, 0.14))
	hfb(Color(0.45, 0.2, 0.16), Vector3(bx + 1.4, 3.7, bz - 0.7), Vector3(0.45, 1.7, 0.45))
	hfb(snow, Vector3(bx + 1.4, 4.58, bz - 0.7), Vector3(0.55, 0.1, 0.55))
	hfb(Color(0.2, 0.14, 0.1), Vector3(bx, 1.0, bz + 1.83), Vector3(0.9, 1.9, 0.06))               # дверь
	hfb(Color(0.8, 0.72, 0.4), Vector3(bx + 0.3, 1.0, bz + 1.87), Vector3(0.05, 0.05, 0.05))
	hbox(glass_mat, Vector3(bx - 1.4, 1.5, bz + 1.84), Vector3(0.6, 0.5, 0.03))
	hfb(Color(0.9, 0.9, 0.88), Vector3(bx - 1.4, 1.5, bz + 1.82), Vector3(0.7, 0.6, 0.02))
	hfb(Color(0.5, 0.4, 0.3), Vector3(bx, 0.15, bz + 2.4), Vector3(1.6, 0.3, 1.0))
	hlight(Vector3(bx, 2.2, bz + 3.0), 6.0, 0.8)
	hbox(lamp_mat, Vector3(bx, 2.35, bz + 1.9), Vector3(0.2, 0.1, 0.12))
	# --- сарай-дровяник у восточной дорожки
	var sx_ := 22.0
	var sz_ := 6.0
	hfb(Color(0.5, 0.45, 0.38), Vector3(sx_, 1.2, sz_), Vector3(5.2, 2.4, 3.2), true)
	for yy in range(1, 12):
		hfb(Color(0.42, 0.37, 0.31), Vector3(sx_, float(yy) * 0.2, sz_), Vector3(5.26, 0.03, 3.26))
	hgable(sx_, sz_, 5.2, 3.2, 2.4, 1.1, Color(0.28, 0.28, 0.32))
	hfb(Color(0.25, 0.2, 0.15), Vector3(sx_ - 1.0, 1.0, sz_ - 1.63), Vector3(1.4, 2.0, 0.06))       # дверь на север...
	hfb(Color(0.25, 0.2, 0.15), Vector3(sx_ - 1.0, 1.0, sz_ + 1.63), Vector3(1.4, 2.0, 0.06))       # ...и на юг
	# --- поленница у стены гаража и колода с топором
	for i in 8:
		var wy := 0.12 + float(i) * 0.16
		hfb(Color(0.46, 0.3, 0.18) if i % 2 == 0 else Color(0.38, 0.25, 0.14), Vector3(13.2, wy, 0.0), Vector3(1.0, 0.15, 3.2))
	add_box_col(h_body, h_xf, Vector3(13.2, 0.7, 0.0), Vector3(1.0, 1.4, 3.2))
	hfb(snow, Vector3(13.2, 1.43, 0.0), Vector3(1.1, 0.1, 3.3))
	hcyl(Color(0.4, 0.28, 0.17), Vector3(13.2, 0.25, 3.6), 0.28, 0.5)
	hfb(Color(0.45, 0.45, 0.48), Vector3(13.2, 0.53, 3.6), Vector3(0.02, 0.02, 0.02))
	# --- теплица
	var gx := -3.0
	var gz := -16.5
	hfb(Color(0.9, 0.9, 0.88), Vector3(gx, 0.2, gz), Vector3(6.2, 0.4, 2.8))
	hbox(glass_mat, Vector3(gx, 1.2, gz + 1.4), Vector3(6.0, 1.7, 0.03))
	hbox(glass_mat, Vector3(gx, 1.2, gz - 1.4), Vector3(6.0, 1.7, 0.03))
	hbox(glass_mat, Vector3(gx - 3.0, 1.2, gz), Vector3(0.03, 1.7, 2.8))
	hbox(glass_mat, Vector3(gx + 3.0, 1.2, gz), Vector3(0.03, 1.7, 2.8))
	hbox(glass_mat, Vector3(gx, 2.4, gz - 0.73), Vector3(6.0, 0.03, 1.6), false, Vector3(25.0, 0.0, 0.0))
	hbox(glass_mat, Vector3(gx, 2.4, gz + 0.73), Vector3(6.0, 0.03, 1.6), false, Vector3(-25.0, 0.0, 0.0))
	for gsd in [-1.0, 1.0]:
		var gpm := PrismMesh.new()
		gpm.size = Vector3(2.9, 0.68, 0.03)
		bb(h_vb, glass_mat, h_xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(gx + gsd * 3.0, 2.39, gz)), gpm)
	for k in 7:
		var rx := gx - 3.0 + float(k) * 1.0
		hfb(Color(0.92, 0.92, 0.9), Vector3(rx, 1.2, gz + 1.4), Vector3(0.05, 1.7, 0.06))
		hfb(Color(0.92, 0.92, 0.9), Vector3(rx, 1.2, gz - 1.4), Vector3(0.05, 1.7, 0.06))
	hfb(Color(0.3, 0.2, 0.12), Vector3(gx, 0.45, gz), Vector3(5.6, 0.1, 1.6))                      # грядки внутри
	hfb(Color(0.2, 0.4, 0.2), Vector3(gx, 0.54, gz), Vector3(5.4, 0.08, 1.4))
	add_box_col(h_body, h_xf, Vector3(gx, 1.0, gz), Vector3(6.2, 2.0, 2.8))
	# --- огородные грядки под снегом
	for i in 5:
		var bxx := 4.0 + float(i) * 2.0
		hfb(Color(0.42, 0.3, 0.18), Vector3(bxx, 0.14, -16.0), Vector3(1.3, 0.28, 8.2))
		hfb(snow, Vector3(bxx, 0.25, -16.0), Vector3(1.1, 0.14, 8.0))
	hfb(Color(0.5, 0.36, 0.22), Vector3(14.5, 0.5, -21.5), Vector3(1.6, 1.0, 1.2), true)           # компост
	hfb(snow, Vector3(14.5, 1.04, -21.5), Vector3(1.7, 0.1, 1.3))
	# --- туалет-«скворечник»
	hfb(Color(0.45, 0.38, 0.28), Vector3(-22.0, 1.1, -21.0), Vector3(1.3, 2.2, 1.3), true)
	hgable(-22.0, -21.0, 1.3, 1.3, 2.2, 0.6, Color(0.28, 0.2, 0.14), false)
	hfb(Color(0.25, 0.2, 0.14), Vector3(-22.0, 0.95, -20.33), Vector3(0.7, 1.8, 0.05))
	# --- колодец
	var wx := -16.0
	var wz := 19.0
	hcyl(Color(0.55, 0.55, 0.58), Vector3(wx, 0.5, wz), 0.8, 1.0)
	hcyl(Color(0.15, 0.22, 0.3), Vector3(wx, 1.01, wz), 0.6, 0.02)
	hcyl(Color(0.94, 0.96, 0.99), Vector3(wx, 1.04, wz), 0.82, 0.07)
	for sd in [-1.0, 1.0]:
		hfb(Color(0.4, 0.28, 0.17), Vector3(wx + sd * 0.75, 1.55, wz), Vector3(0.12, 1.2, 0.12))
	hfb(Color(0.4, 0.28, 0.17), Vector3(wx, 1.95, wz), Vector3(1.8, 0.12, 0.12))
	hfb(Color(0.3, 0.3, 0.3), Vector3(wx + 0.95, 1.5, wz), Vector3(0.05, 0.3, 0.05))
	hgable(wx, wz, 1.9, 1.4, 2.1, 0.55, Color(0.4, 0.2, 0.14), false)
	hcyl(Color(0.5, 0.5, 0.52), Vector3(wx + 0.95, 1.2, wz), 0.14, 0.22)
	hcol_cyl(Vector3(wx, 0.0, wz), 0.82, 1.2)
	# --- скамейка со столиком
	var bn := Vector3(-9.5, 0.0, 14.5)
	hfb(Color(0.5, 0.36, 0.22), bn + Vector3(0.0, 0.45, 0.0), Vector3(1.8, 0.07, 0.45), true)
	hfb(Color(0.5, 0.36, 0.22), bn + Vector3(0.0, 0.8, -0.22), Vector3(1.8, 0.3, 0.05))
	for sd in [-0.75, 0.75]:
		hfb(Color(0.3, 0.2, 0.12), bn + Vector3(sd, 0.22, 0.0), Vector3(0.08, 0.44, 0.4))
	hfb(snow, bn + Vector3(0.0, 0.5, 0.0), Vector3(1.7, 0.05, 0.4))
	hfb(Color(0.5, 0.36, 0.22), bn + Vector3(0.0, 0.75, 1.1), Vector3(1.4, 0.06, 0.8), true)
	for sd in [-0.6, 0.6]:
		hfb(Color(0.3, 0.2, 0.12), bn + Vector3(sd, 0.37, 1.1), Vector3(0.07, 0.74, 0.7))
	hfb(snow, bn + Vector3(0.0, 0.8, 1.1), Vector3(1.3, 0.05, 0.7))
	# --- будка и миска
	var dg := Vector3(-4.0, 0.0, 10.2)
	hfb(Color(0.55, 0.38, 0.22), dg + Vector3(0.0, 0.4, 0.0), Vector3(0.9, 0.8, 1.1), true)
	hgable(dg.x, dg.z, 0.9, 1.1, 0.8, 0.4, Color(0.35, 0.18, 0.12), false)
	hfb(Color(0.06, 0.05, 0.04), dg + Vector3(0.0, 0.32, 0.56), Vector3(0.42, 0.55, 0.03))
	hcyl(Color(0.7, 0.7, 0.72), dg + Vector3(0.7, 0.05, 0.6), 0.16, 0.1)
	# --- снеговик
	var sm_p := Vector3(-6.0, 0.0, 14.5)
	hsph(snow, sm_p + Vector3(0.0, 0.5, 0.0), 0.55, 0.5, 0.55)
	hsph(snow, sm_p + Vector3(0.0, 1.2, 0.0), 0.42, 0.4, 0.42)
	hsph(snow, sm_p + Vector3(0.0, 1.75, 0.0), 0.3, 0.3, 0.3)
	hfb(Color(0.9, 0.4, 0.1), sm_p + Vector3(0.0, 1.75, 0.38), Vector3(0.06, 0.06, 0.28))
	hfb(Color(0.05, 0.05, 0.05), sm_p + Vector3(-0.1, 1.84, 0.28), Vector3(0.05, 0.05, 0.03))
	hfb(Color(0.05, 0.05, 0.05), sm_p + Vector3(0.1, 1.84, 0.28), Vector3(0.05, 0.05, 0.03))
	hcyl(Color(0.5, 0.15, 0.12), sm_p + Vector3(0.0, 2.08, 0.0), 0.25, 0.26)                      # ведро-шапка
	hfb(Color(0.4, 0.28, 0.17), sm_p + Vector3(-0.62, 1.3, 0.0), Vector3(0.5, 0.04, 0.04))
	hfb(Color(0.4, 0.28, 0.17), sm_p + Vector3(0.62, 1.3, 0.0), Vector3(0.5, 0.04, 0.04))
	hcol_cyl(sm_p, 0.6, 2.0)
	# --- кусты под окнами, лопата у крыльца
	for cx_ in [-6.4, -3.2]:
		hsph(Color(0.12, 0.3, 0.16), Vector3(cx_, 0.45, 5.45), 0.6, 0.45, 0.5)
		hsph(snow, Vector3(cx_, 0.8, 5.45), 0.5, 0.15, 0.4)
	hfb(Color(0.5, 0.5, 0.52), Vector3(2.3, 0.7, 4.85), Vector3(0.3, 0.4, 0.03))
	hfb(Color(0.4, 0.28, 0.17), Vector3(2.3, 1.2, 4.84), Vector3(0.04, 1.2, 0.04))
	# --- почтовый ящик и фонари у ворот
	hfb(Color(0.3, 0.3, 0.32), Vector3(3.2, 0.7, YARD_Z1 - 0.6), Vector3(0.1, 1.4, 0.1))
	hfb(Color(0.2, 0.35, 0.6), Vector3(3.2, 1.5, YARD_Z1 - 0.6), Vector3(0.5, 0.25, 0.3))
	hfb(snow, Vector3(3.2, 1.65, YARD_Z1 - 0.6), Vector3(0.52, 0.05, 0.32))
	for lx in [3.9, 10.1]:
		hfb(Color(0.25, 0.25, 0.27), Vector3(lx, 1.75, YARD_Z1 - 0.8), Vector3(0.12, 3.5, 0.12))
		hbox(lamp_mat, Vector3(lx, 3.55, YARD_Z1 - 0.8), Vector3(0.35, 0.18, 0.35))
		hlight(Vector3(lx, 3.3, YARD_Z1 - 1.6), 10.0, 1.1)
	# --- деревья: яблони, берёзы, ели
	yard_tree("apple", Vector3(-21.0, 0.0, 10.0), 1.1, 0.4, 0)
	yard_tree("apple", Vector3(-20.0, 0.0, 22.0), 1.0, 2.1, 1)
	yard_tree("apple", Vector3(-8.0, 0.0, 22.5), 1.1, 4.0, 2)
	yard_tree("apple", Vector3(17.0, 0.0, -13.0), 1.1, 1.0, 3)
	yard_tree("apple", Vector3(24.0, 0.0, -14.5), 1.0, 2.5, 0)
	yard_tree("apple", Vector3(26.5, 0.0, -6.0), 1.1, 0.2, 1)
	yard_tree("apple", Vector3(-11.5, 0.0, -21.5), 1.0, 3.3, 2)
	yard_tree("birch", Vector3(-22.5, 0.0, 2.0), 1.0, 0.0, 0)
	yard_tree("birch", Vector3(-23.0, 0.0, -9.0), 1.1, 1.0, 1)
	yard_tree("birch", Vector3(14.5, 0.0, 17.0), 1.0, 2.0, 2)
	yard_tree("birch", Vector3(28.0, 0.0, 14.0), 1.1, 3.0, 0)
	yard_tree("oak", Vector3(25.0, 0.0, 22.0), 0.9, 0.5, 0)
	yard_tree("oak", Vector3(-12.0, 0.0, 25.0), 0.8, 1.5, 1)
	yard_tree("pine", Vector3(-24.0, 0.0, 26.0), 0.9, 0.0, 0)
	yard_tree("pine", Vector3(-24.5, 0.0, 15.0), 0.8, 1.0, 1)
	yard_tree("pine", Vector3(28.5, 0.0, 26.0), 0.9, 2.0, 2)
	yard_tree("pine", Vector3(28.0, 0.0, -22.0), 1.0, 0.0, 0)
	yard_tree("pine", Vector3(-24.5, 0.0, -22.5), 0.9, 1.0, 1)
	yard_tree("pine", Vector3(20.0, 0.0, -22.5), 0.8, 2.0, 2)
	# --- сугробы вдоль забора и по двору (детерминированно)
	var rg := RandomNumberGenerator.new()
	rg.seed = 4242
	var placed := 0
	var tries := 0
	while placed < 46 and tries < 400:
		tries += 1
		var dx := rg.randf_range(YARD_X0 + 1.0, YARD_X1 - 1.0)
		var dz := rg.randf_range(YARD_Z0 + 1.0, YARD_Z1 - 1.5)
		var near_fence := dx < YARD_X0 + 3.0 or dx > YARD_X1 - 3.0 or dz < YARD_Z0 + 3.0 or dz > YARD_Z1 - 3.0
		if not near_fence and rg.randf() < 0.55:
			continue
		if not yard_free(dx, dz, 2.5):
			continue
		var rr := rg.randf_range(0.9, 2.2)
		hsph(snow, Vector3(dx, 0.0, dz), rr, rg.randf_range(0.28, 0.5), rr * rg.randf_range(0.7, 1.1))
		placed += 1


# ---------------------------------------------------------------- старт дома и машина в гараже
const HOME_START := true                         # true — игра начинается дома на кровати, false — как раньше, в машине у въезда
const HOME_CAR_LOCAL := Vector3(7.0, 1.1, -1.5)  # Passat в гараже (в системе дома), носом к воротам
const HOME_BED_SPAWN := Vector3(-5.0, 0.16, -1.7)   # у изножья кровати, дверь спальни прямо перед глазами


func spawn_xf() -> Transform3D:
	if USE_MAP and HOME_ENABLED and HOME_START:
		return Transform3D(Basis(Vector3.UP, PI), HOME_POS + HOME_CAR_LOCAL)
	return Transform3D(Basis.IDENTITY, MAP_SPAWN)


# игрок просыпается на кровати: смотрит на дверь спальни, двигатель машины заглушен
func start_in_bed() -> void:
	on_foot = true
	engine_on = false
	gear = 0
	rpm = 0.0
	player_cs.disabled = false
	player.global_position = h_xf * HOME_BED_SPAWN
	player.velocity = Vector3.ZERO
	player.rotation.y = PI
	look_pitch = 0.0
	set_view()
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(0.0, PI, 0.0)), player.global_position + Vector3(0.0, eye_h, 0.0))


# ---------------------------------------------------------------- новогодние гирлянды и ёлка
const BULB_COLORS := [Color(1.0, 0.15, 0.1), Color(1.0, 0.85, 0.2), Color(0.2, 1.0, 0.3), Color(0.3, 0.5, 1.0), Color(1.0, 0.35, 0.85)]
var home_bulbs: Array = []
var h_bulb_i := 0


# ночью лампочки мигают волной по цветам
func home_twinkle() -> void:
	if not night or home_bulbs.is_empty():
		return
	var tt := Time.get_ticks_msec() * 0.001
	for i in home_bulbs.size():
		var bm: StandardMaterial3D = home_bulbs[i]
		bm.emission_energy_multiplier = 2.4 + 1.8 * sin(tt * 3.0 + float(i) * 1.3)


func hbulb(pos: Vector3, s := 0.1) -> void:
	var m: Material = home_bulbs[h_bulb_i % home_bulbs.size()]
	h_bulb_i += 1
	bx(h_vb, m, h_xf, pos, Vector3(s, s * 1.3, s))


# провод между двумя точками (тонкая коробка вдоль направления)
func hwire(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, l)
	var dn := d / l
	var up := Vector3.UP if absf(dn.y) < 0.99 else Vector3.RIGHT
	bb(h_vb, cmat(Color(0.04, 0.18, 0.07)), h_xf * Transform3D(Basis.looking_at(dn, up), (a + b) * 0.5), bm)


# нитка гирлянды от a до b: провисает дугами ~1.6 м между «крючками», лампочки через ~0.4 м
func hrun(a: Vector3, b: Vector3, sag := 0.12, spacing := 0.4) -> void:
	var pieces := maxi(1, int(round(a.distance_to(b) / 1.6)))
	for k in pieces:
		var p0 := a.lerp(b, float(k) / float(pieces))
		var p1 := a.lerp(b, float(k + 1) / float(pieces))
		var n := maxi(2, int(round(p0.distance_to(p1) / spacing)))
		var prev := p0
		for i in range(1, n + 1):
			var t := float(i) / float(n)
			var p := p0.lerp(p1, t) + Vector3(0.0, -sag * 4.0 * t * (1.0 - t), 0.0)
			hwire(prev, p)
			prev = p
			if i < n:
				hbulb(p + Vector3(0.0, -0.07, 0.0))


func build_home_garlands() -> void:
	home_bulbs.clear()
	h_bulb_i = 0
	for c: Color in BULB_COLORS:
		var m := mat(c, 0.4)
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 3.0 if night else 0.8
		home_bulbs.append(m)
	# карниз фасада: дом и гараж
	hrun(Vector3(-8.64, 2.84, 5.14), Vector3(3.62, 2.84, 5.14))
	hrun(Vector3(3.64, 3.04, 5.14), Vector3(11.64, 3.04, 5.14))
	# фронтон дома с запада и скат гаража с востока — контуром по краю крыши
	hrun(Vector3(-8.65, 2.88, 5.14), Vector3(-8.65, 5.12, 0.0), 0.0)
	hrun(Vector3(-8.65, 5.12, 0.0), Vector3(-8.65, 2.88, -5.14), 0.0)
	hrun(Vector3(11.65, 3.08, 5.14), Vector3(11.65, 4.82, -1.0), 0.0)
	hrun(Vector3(11.65, 4.82, -1.0), Vector3(11.65, 3.08, -7.14), 0.0)
	# ворота гаража рамкой
	hrun(Vector3(4.5, 2.82, 4.72), Vector3(9.5, 2.82, 4.72), 0.14)
	hrun(Vector3(4.5, 0.25, 4.72), Vector3(4.5, 2.82, 4.72), 0.0)
	hrun(Vector3(9.5, 0.25, 4.72), Vector3(9.5, 2.82, 4.72), 0.0)
	# окна фасада
	for cx in [-6.4, -3.2]:
		hrun(Vector3(cx - 1.3, 2.45, 4.72), Vector3(cx + 1.3, 2.45, 4.72), 0.1)
		hrun(Vector3(cx - 1.3, 0.72, 4.72), Vector3(cx + 1.3, 0.72, 4.72), 0.1)
		hrun(Vector3(cx - 1.3, 0.72, 4.72), Vector3(cx - 1.3, 2.45, 4.72), 0.0)
		hrun(Vector3(cx + 1.3, 0.72, 4.72), Vector3(cx + 1.3, 2.45, 4.72), 0.0)
	# входная дверь и крыльцо
	hrun(Vector3(0.3, 2.3, 4.72), Vector3(1.7, 2.3, 4.72), 0.1)
	hrun(Vector3(0.3, 0.18, 4.72), Vector3(0.3, 2.3, 4.72), 0.0)
	hrun(Vector3(1.7, 0.18, 4.72), Vector3(1.7, 2.3, 4.72), 0.0)
	hrun(Vector3(-0.4, 2.48, 6.4), Vector3(2.4, 2.48, 6.4), 0.1)
	hrun(Vector3(-0.15, 0.2, 6.05), Vector3(-0.15, 2.42, 6.05), 0.0)
	hrun(Vector3(2.15, 0.2, 6.05), Vector3(2.15, 2.42, 6.05), 0.0)
	build_xmas_tree(Vector3(-10.4, 0.0, 6.2))


# наряженная ёлка у фасада: четыре яруса, снег, спираль лампочек и звезда
func build_xmas_tree(c: Vector3) -> void:
	var green := cmat(Color(0.08, 0.32, 0.13))
	var snow := cmat(Color(0.94, 0.96, 0.99))
	hcyl(Color(0.3, 0.2, 0.1), c + Vector3(0.0, 0.3, 0.0), 0.13, 0.6)
	var tiers := [Vector3(1.2, 1.5, 0.45), Vector3(0.95, 1.4, 1.3), Vector3(0.7, 1.3, 2.15), Vector3(0.42, 1.1, 2.95)]
	for tv: Vector3 in tiers:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = tv.x
		cm.height = tv.y
		cm.radial_segments = 10
		bb(h_vb, green, h_xf * Transform3D(Basis(), c + Vector3(0.0, tv.z + tv.y * 0.5, 0.0)), cm)
		var sm := CylinderMesh.new()
		sm.top_radius = 0.0
		sm.bottom_radius = tv.x * 0.6
		sm.height = tv.y * 0.6
		sm.radial_segments = 10
		bb(h_vb, snow, h_xf * Transform3D(Basis(), c + Vector3(0.0, tv.z + tv.y * 0.4 + tv.y * 0.3, 0.0)), sm)
		for i in 10:
			var f := 0.2 + 0.1 * float(i)
			var ang := float(i) * 2.4 + tv.z * 3.0
			var rr := tv.x * (1.0 - f) + 0.05
			hbulb(c + Vector3(cos(ang) * rr, tv.z + f * tv.y, sin(ang) * rr), 0.12)
	# звезда на макушке
	var star: Material = home_bulbs[1]
	hbox(star, c + Vector3(0.0, 4.15, 0.0), Vector3(0.34, 0.34, 0.1))
	hbox(star, c + Vector3(0.0, 4.15, 0.0), Vector3(0.34, 0.34, 0.1), false, Vector3(0.0, 0.0, 45.0))
	add_box_col(h_body, h_xf, c + Vector3(0.0, 1.8, 0.0), Vector3(0.6, 3.6, 0.6))
