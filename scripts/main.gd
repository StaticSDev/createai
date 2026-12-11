extends Node3D
## Главный узел мира: сцена гаража+зала, игрок от первого лица, взаимодействия,
## посадка к ноутбуку, тик экономики (Game), мост к GUI (ui.gd).

const GLB_RACK := preload("res://assets/models/rack_cabinet.glb")
const GLB_UNIT := preload("res://assets/models/server_unit.glb")
const GLB_TERMINAL := preload("res://assets/models/terminal.glb")
const GLB_GEN := preload("res://assets/models/generator.glb")
const GLB_AC := preload("res://assets/models/ac_unit.glb")
const GLB_DRONE := preload("res://assets/models/drone.glb")
const GLB_LAPTOP := preload("res://assets/models/laptop.glb")
const SCREEN_TEX := preload("res://assets/screen_gui.png")
const UI_SCRIPT := preload("res://scripts/ui.gd")

const COL_AMBER := Color(0.91, 0.64, 0.24)
const COL_TEAL := Color(0.44, 0.83, 0.75)
const COL_GREEN := Color(0.62, 0.77, 0.42)
const COL_RED := Color(0.95, 0.42, 0.32)

var player: CharacterBody3D
var head: Node3D
var walk_cam: Camera3D
var orbit_cam: Camera3D
var mode := "orbit"
var orbit_yaw := 0.0
var orbit_pitch := 0.68
var orbit_dist := 18.0
var orbit_target := Vector3(0, 1.2, -1)
var dragging := false
var look_yaw := 0.0
var look_pitch := 0.0
var smooth_yaw := 0.0
var smooth_pitch := 0.0
var mouse_dx := 0.0
var mouse_dy := 0.0
var bob_phase := 0.0
var bob_weight := 0.0
var seat_active := false
var seating := false
var seat_tween: Tween
var seat_saved_pos := Vector3.ZERO
var seat_saved_yaw := 0.0
var seat_saved_pitch := 0.0
var slot_units: Array = []
var slot_blanks: Array = []
var slot_face_mats: Array = []
var slot_led_mats: Array = []
var slot_led_base: Array = []
var cabinet_covers: Array = []
var gen_props: Array = []
var ac_props: Array = []
var drones: Array = []
var stage_fence_wide: MeshInstance3D
var stage_fence_narrow: MeshInstance3D
var stage_fence_rowb: MeshInstance3D
var door1: Dictionary = {}
var door2: Dictionary = {}
var door1_open := false
var door2_open := false
var wall_lbl: Label3D
var ui: Node
var tick_acc := 0.0
var save_counter := 0.0
var blink_acc := 0.0
var wall_acc := 0.0
var blink_on := true

func _ready() -> void:
	add_to_group("main")
	randomize()
	_build_environment()
	_build_hall()
	_build_player()
	ui = CanvasLayer.new()
	ui.set_script(UI_SCRIPT)
	ui.name = "UI"
	add_child(ui)
	ui.bind(self)
	Game.sig_log.connect(func(msg: String, color: String) -> void: ui.push_log(msg, color))
	Game.sig_changed.connect(func() -> void:
		_sync_slots()
		ui.refresh_all())
	_toggle_mode()
	_sync_slots()
	ui.push_log("CreateAI V2: гараж, ноутбук на столе по центру. E — открыть GUI.", "#ffcf87")
	ui.push_log("Серверы ставятся физически: подойди к слоту стойки и жми E.", "#6fd3c0")
	ui.refresh_all()
	var user_args := OS.get_cmdline_user_args()
	for a in user_args:
		if a.begins_with("--shot="):
			_take_shot(a.trim_prefix("--shot="))
	if user_args.has("--test-sim"):
		_run_test_sim()
		get_tree().quit()

# ============ строительные хелперы ============
func _mat(color: Color, rough := 0.85, metal := 0.0, emission := Color(0, 0, 0), energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material, nm := "box") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	if mat:
		mi.material_override = mat
	parent.add_child(mi)
	return mi

func _cyl(parent: Node, pos: Vector3, radius: float, height: float, mat: Material, nm := "cyl") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.position = pos
	if mat:
		mi.material_override = mat
	parent.add_child(mi)
	return mi

func _collider_box(parent: Node, pos: Vector3, size: Vector3, kind := "", idx := -1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	if kind != "":
		body.set_meta("kind", kind)
		body.set_meta("index", idx)
	parent.add_child(body)
	return body

func _find_node(root: Node, nm: String) -> Node:
	if root.name == nm:
		return root
	for ch in root.get_children():
		var r := _find_node(ch, nm)
		if r:
			return r
	return null

# ============ окружение и зал ============
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.7)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.09, 0.11)
	env.fog_light_energy = 0.6
	env.fog_density = 0.0008
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.9
	env.glow_bloom = 0.35
	env.ssao_enabled = true
	env.ssil_enabled = true
	env.sdfgi_enabled = true
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.65
	sun.light_color = Color(0.85, 0.88, 0.92)
	sun.shadow_enabled = true
	add_child(sun)
	for lp in [Vector3(-9, 6.4, -1), Vector3(9, 6.4, -1), Vector3(-9, 6.4, -8), Vector3(9, 6.4, 5), Vector3(0, 3.6, 11.5)]:
		var o := OmniLight3D.new()
		o.position = lp
		o.light_color = Color(1.0, 0.85, 0.6)
		o.light_energy = 1.3
		o.omni_range = 17.0
		add_child(o)

func _make_door(pos: Vector3, width: float, nm: String) -> Dictionary:
	var root := Node3D.new()
	root.name = nm
	root.position = pos
	add_child(root)
	var leaf := Node3D.new()
	leaf.name = "Leaf"
	root.add_child(leaf)
	var metal := _mat(Color(0.32, 0.35, 0.4), 0.55, 0.6)
	for i in range(6):
		_box(leaf, Vector3(0, 0.35 + float(i) * 0.54, 0), Vector3(width, 0.5, 0.1), metal, "slat")
	_box(leaf, Vector3(0, 0.18, 0.03), Vector3(width, 0.22, 0.12), _mat(Color(0.55, 0.32, 0.08), 0.6, 0.3, COL_AMBER, 0.5), "door_stripe")
	var drum := _cyl(root, Vector3(0, 3.45, 0), 0.32, width, metal, "drum")
	drum.rotation.z = PI / 2.0
	for sx in [-width / 2.0 - 0.18, width / 2.0 + 0.18]:
		_box(root, Vector3(sx, 1.7, 0), Vector3(0.18, 3.4, 0.3), metal, "rail")
	var body := _collider_box(root, Vector3(0, 1.6, 0), Vector3(width, 3.2, 0.4))
	return {"leaf": leaf, "body": body}

func _open_door(d: Dictionary) -> void:
	if d.is_empty():
		return
	var leaf: Node3D = d.leaf
	var tw := create_tween()
	tw.tween_property(leaf, "position:y", leaf.position.y + 2.9, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	(d.body as StaticBody3D).set_deferred("disabled", true)

func _build_hall() -> void:
	var floor_mat := _mat(Color(0.18, 0.19, 0.21), 0.9, 0.15)
	_box(self, Vector3(0, -0.15, 0), Vector3(38, 0.3, 28), floor_mat, "floor")
	_collider_box(self, Vector3(0, -0.5, 0), Vector3(38, 1.0, 28))
	var wall_mat := _mat(Color(0.22, 0.24, 0.27), 0.95)
	_box(self, Vector3(0, 4, -13.2), Vector3(38, 8, 0.4), wall_mat, "back_wall")
	_box(self, Vector3(0, 4, 14.2), Vector3(38, 8, 0.4), wall_mat, "front_wall")
	_box(self, Vector3(-18.2, 4, 0), Vector3(0.4, 8, 28), wall_mat, "left_wall")
	_box(self, Vector3(18.2, 4, 0), Vector3(0.4, 8, 28), wall_mat, "right_wall")
	_collider_box(self, Vector3(0, 4, -13.2), Vector3(38, 8, 0.6))
	_collider_box(self, Vector3(0, 4, 14.2), Vector3(38, 8, 0.6))
	_collider_box(self, Vector3(-18.2, 4, 0), Vector3(0.6, 8, 28))
	_collider_box(self, Vector3(18.2, 4, 0), Vector3(0.6, 8, 28))
	# гаражная перегородка z=9 с открытым проёмом по центру (x −3..3)
	var garage_mat := _mat(Color(0.2, 0.19, 0.17), 0.9, 0.1)
	_box(self, Vector3(-10.5, 4, 9), Vector3(15, 8, 0.35), garage_mat, "garage_wall_l")
	_box(self, Vector3(10.5, 4, 9), Vector3(15, 8, 0.35), garage_mat, "garage_wall_r")
	_box(self, Vector3(0, 6.2, 9), Vector3(6, 3.6, 0.35), garage_mat, "garage_lintel")
	_collider_box(self, Vector3(-10.5, 4, 9), Vector3(15, 8, 0.5))
	_collider_box(self, Vector3(10.5, 4, 9), Vector3(15, 8, 0.5))
	_box(self, Vector3(-6, 4, 11.8), Vector3(0.35, 8, 5.6), garage_mat, "garage_side_l")
	_box(self, Vector3(6, 4, 11.8), Vector3(0.35, 8, 5.6), garage_mat, "garage_side_r")
	_collider_box(self, Vector3(-6, 4, 11.8), Vector3(0.5, 8, 5.6))
	_collider_box(self, Vector3(6, 4, 11.8), Vector3(0.5, 8, 5.6))
	var gsign := Label3D.new()
	gsign.text = "ГАРАЖ"
	gsign.font_size = 96
	gsign.pixel_size = 0.009
	gsign.modulate = COL_AMBER
	gsign.position = Vector3(0, 5.5, 9.3)
	add_child(gsign)
	_box(self, Vector3(-5.5, 1.1, 11.5), Vector3(0.5, 2.2, 3.2), _mat(Color(0.25, 0.23, 0.2), 0.8, 0.3), "garage_shelf")
	for ti in range(3):
		var tire := _cyl(self, Vector3(5.5, 0.45, 10.6 + float(ti) * 0.85), 0.45, 0.3, _mat(Color(0.05, 0.05, 0.05), 0.95), "tire")
		tire.rotation.z = PI / 2.0
	# барьеры стоек по стадиям (видимость — _sync_stage_visuals)
	_box(self, Vector3(-10.5, 4, 0.9), Vector3(15, 8, 0.35), garage_mat, "workshop_wall_l")
	_box(self, Vector3(10.5, 4, 0.9), Vector3(15, 8, 0.35), garage_mat, "workshop_wall_r")
	_box(self, Vector3(0, 6.2, 0.9), Vector3(6, 3.6, 0.35), garage_mat, "workshop_lintel")
	_collider_box(self, Vector3(-10.5, 4, 0.9), Vector3(15, 8, 0.5))
	_collider_box(self, Vector3(10.5, 4, 0.9), Vector3(15, 8, 0.5))
	door1 = _make_door(Vector3(0, 0, 9.0), 6.0, "DoorGarage")
	door2 = _make_door(Vector3(0, 0, 0.9), 6.0, "DoorWorkshop")
	var fence_mat := _mat(Color(0.55, 0.32, 0.08), 0.7, 0.2, COL_AMBER, 0.4)
	# световые полосы и потолок
	var strip_mat := _mat(Color(0.08, 0.2, 0.18), 0.6, 0.0, COL_TEAL, 1.6)
	_box(self, Vector3(0, 0.06, -5.2), Vector3(36, 0.06, 0.18), strip_mat, "strip1")
	_box(self, Vector3(0, 0.06, 3.2), Vector3(36, 0.06, 0.18), strip_mat, "strip2")
	var beam_mat := _mat(Color(0.16, 0.18, 0.2), 0.8, 0.4)
	var lamp_mat := _mat(Color(0.9, 0.8, 0.55), 0.5, 0.0, Color(1.0, 0.82, 0.5), 1.3)
	for i in range(6):
		var z := -11.0 + float(i) * 4.4
		_box(self, Vector3(0, 7.7, z), Vector3(36, 0.3, 0.45), beam_mat, "beam")
		for x in [-8.0, 0.0, 8.0]:
			_box(self, Vector3(x, 7.35, z), Vector3(2.6, 0.1, 0.35), lamp_mat, "lamp")
	# стойки по зонам мира: гараж R-1, мастерская R-2..R-6, зал R-7..R-18
	var rack_defs: Array = []
	rack_defs.append([Vector3(-5.2, 0, 11.2), PI / 2.0])
	for wi in range(5):
		rack_defs.append([Vector3(-8.0, 0, 8.2 - float(wi) * 1.55), PI / 2.0])
	for c in range(9):
		rack_defs.append([Vector3(-16.0 + float(c) * 4.0, 0, -8.0), 0.0])
	for ei in range(3):
		rack_defs.append([Vector3(17.2, 0, -4.5 + float(ei) * 2.2), -PI / 2.0])
	for cab_idx in range(rack_defs.size()):
		var cdef: Array = rack_defs[cab_idx]
		var cab := Node3D.new()
		cab.name = "Rack_%d" % cab_idx
		cab.position = cdef[0]
		cab.rotation.y = float(cdef[1])
		add_child(cab)
		var glb_cab = GLB_RACK.instantiate()
		cab.add_child(glb_cab)
		_collider_box(cab, Vector3(0, 2.2, 0), Vector3(1.85, 4.4, 1.2), "rack", cab_idx)
		var cover := _box(cab, Vector3(0, 2.2, 0.7), Vector3(1.62, 4.1, 0.08), _mat(Color(0.35, 0.38, 0.45), 0.9, 0.1), "cabinet_cover")
		cover.visible = false
		cabinet_covers.append(cover)
		var lbl := Label3D.new()
		lbl.text = "R-%d" % (cab_idx + 1)
		lbl.font_size = 64
		lbl.pixel_size = 0.008
		lbl.modulate = COL_AMBER
		lbl.position = Vector3(0, 4.65, 0.62)
		cab.add_child(lbl)
		for s_idx in range(6):
			var y := 0.62 + float(s_idx) * 0.62
			var plate_mat := _mat(Color(0.07, 0.08, 0.09), 0.6, 0.3)
			var plate := _box(cab, Vector3(0, y, 0.56), Vector3(1.5, 0.52, 0.07), plate_mat, "unit_blank")
			slot_blanks.append(plate)
			var unit = GLB_UNIT.instantiate()
			unit.name = "Unit"
			unit.position = Vector3(0, y, 0.27)
			unit.visible = false
			cab.add_child(unit)
			slot_units.append(unit)
			var face_mat: StandardMaterial3D = null
			var face := _find_node(unit, "Face") as MeshInstance3D
			if face and face.mesh and face.mesh.get_surface_count() > 0:
				var src_mat := face.mesh.surface_get_material(0) as StandardMaterial3D
				if src_mat:
					face_mat = src_mat.duplicate()
					face.set_surface_override_material(0, face_mat)
			slot_face_mats.append(face_mat)
			var led_mats: Array = []
			for lname in ["LED1", "LED2", "LED3"]:
				var led_node := _find_node(unit, lname) as MeshInstance3D
				var lm: StandardMaterial3D = null
				if led_node and led_node.mesh:
					var lsrc := led_node.mesh.surface_get_material(0) as StandardMaterial3D
					if lsrc:
						lm = lsrc.duplicate()
						led_node.material_override = lm
				led_mats.append(lm)
			slot_led_mats.append(led_mats)
			slot_led_base.append([COL_GREEN, COL_TEAL, Color(0.2, 0.22, 0.24)])
			_collider_box(cab, Vector3(0, y, 0.64), Vector3(1.55, 0.54, 0.22), "slot", cab_idx * 6 + s_idx)

	# кабельные трассы: северный ряд зала, восточная стена, мастерская
	var tray_mat := _mat(Color(0.2, 0.22, 0.25), 0.5, 0.7)
	var cable_cols := [COL_AMBER, COL_TEAL, Color(0.55, 0.3, 0.75), Color(0.2, 0.2, 0.22)]
	_box(self, Vector3(0, 5.05, -8.0), Vector3(36, 0.1, 0.55), tray_mat, "cable_tray_north")
	for ci in range(cable_cols.size()):
		var cc := _cyl(self, Vector3(0, 4.92, -8.18 + float(ci) * 0.12), 0.035, 36.0, _mat(cable_cols[ci], 0.45, 0.1), "cable")
		cc.rotation.z = PI / 2.0
	_box(self, Vector3(16.8, 5.05, -2.3), Vector3(0.55, 0.1, 9.0), tray_mat, "cable_tray_east")
	_box(self, Vector3(-7.4, 5.05, 5.0), Vector3(0.55, 0.1, 7.5), tray_mat, "cable_tray_workshop")

	# большой экран на задней стене
	var screen_mat := _mat(Color(0.03, 0.10, 0.12), 0.4, 0.0, Color(0.1, 0.35, 0.35), 0.7)
	_box(self, Vector3(0, 5.7, -12.9), Vector3(11.5, 2.8, 0.18), screen_mat, "big_screen")
	wall_lbl = Label3D.new()
	wall_lbl.text = "CreateAI"
	wall_lbl.font_size = 110
	wall_lbl.pixel_size = 0.0085
	wall_lbl.modulate = Color(0.85, 0.95, 0.95)
	wall_lbl.position = Vector3(0, 5.7, -12.75)
	add_child(wall_lbl)
	# терминалы, верстак, стол с ноутбуком
	_make_terminal(Vector3(-4.6, 0, -1.0), "ЖЕЛЕЗО", "shop", COL_AMBER)
	_make_terminal(Vector3(4.6, 0, -1.0), "ОБУЧЕНИЕ", "lab", COL_TEAL)
	_build_workbench()
	_build_laptop_desk()
	_build_props()
	_build_drones()
	# логотип на передней стене
	var logo := Label3D.new()
	logo.text = "CreateAI"
	logo.font_size = 160
	logo.pixel_size = 0.01
	logo.modulate = Color(0.35, 0.3, 0.22, 0.9)
	logo.position = Vector3(0, 5.2, 13.95)
	logo.rotation.y = PI
	add_child(logo)
	# пыль в воздухе
	var dust := GPUParticles3D.new()
	dust.amount = 180
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.position = Vector3(0, 4.5, -1)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 180.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.3
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(17, 3.5, 12)
	dust.process_material = pm
	var dm := SphereMesh.new()
	dm.radius = 0.02
	dm.height = 0.04
	dm.radial_segments = 4
	dm.rings = 2
	dm.material = _mat(Color(0.9, 0.85, 0.6), 1.0, 0.0, Color(1, 0.9, 0.6), 1.2)
	dust.draw_pass_1 = dm
	dust.visibility_aabb = AABB(Vector3(-20, -5, -14), Vector3(40, 10, 28))
	add_child(dust)
	_sync_stage_visuals()

func _make_terminal(pos: Vector3, title: String, kind: String, col: Color) -> void:
	var root := Node3D.new()
	root.name = "Terminal_" + kind
	root.position = pos
	add_child(root)
	var term = GLB_TERMINAL.instantiate()
	root.add_child(term)
	var scr := _find_node(term, "Screen") as MeshInstance3D
	if scr and scr.mesh and scr.mesh.get_surface_count() > 0:
		var sm := scr.mesh.surface_get_material(0) as StandardMaterial3D
		if sm:
			var sm2: StandardMaterial3D = sm.duplicate()
			sm2.emission = col
			sm2.emission_energy_multiplier = 1.8
			scr.set_surface_override_material(0, sm2)
	_collider_box(root, Vector3(0, 0.9, 0), Vector3(1.3, 1.9, 0.9), kind, -1)
	var lbl := Label3D.new()
	lbl.text = title
	lbl.font_size = 72
	lbl.pixel_size = 0.006
	lbl.modulate = col
	lbl.position = Vector3(0, 2.35, 0.35)
	root.add_child(lbl)
	var ico := Label3D.new()
	ico.text = "E / клик"
	ico.font_size = 40
	ico.pixel_size = 0.005
	ico.modulate = Color(0.75, 0.78, 0.8)
	ico.position = Vector3(0, 2.05, 0.35)
	root.add_child(ico)

func _build_workbench() -> void:
	var root := Node3D.new()
	root.name = "Workbench"
	root.position = Vector3(-4.6, 0, 5.2)
	root.rotation.y = PI / 2.0
	add_child(root)
	var metal := _mat(Color(0.2, 0.22, 0.25), 0.5, 0.6)
	var wood := _mat(Color(0.35, 0.26, 0.16), 0.8, 0.05)
	_box(root, Vector3(0, 0.95, 0), Vector3(2.4, 0.1, 1.05), wood, "bench_top")
	for sx in [-1.05, 1.05]:
		for sz in [-0.42, 0.42]:
			_box(root, Vector3(sx, 0.45, sz), Vector3(0.09, 0.9, 0.09), metal, "leg")
	_box(root, Vector3(-0.65, 1.06, 0.15), Vector3(0.8, 0.16, 0.5), metal, "open_case")
	_box(root, Vector3(-0.65, 1.16, 0.15), Vector3(0.6, 0.05, 0.35), _mat(Color(0.08, 0.1, 0.12), 0.4, 0.7, COL_TEAL, 0.7), "open_case_board")
	var mon := _box(root, Vector3(0.55, 1.42, -0.28), Vector3(1.2, 0.8, 0.06), metal, "monitor")
	mon.rotation.x = -0.15
	var bscr := _box(root, Vector3(0.55, 1.42, -0.24), Vector3(1.06, 0.66, 0.02), _mat(Color(0.03, 0.07, 0.08), 0.35, 0.1, COL_TEAL, 1.5), "bench_screen")
	bscr.rotation.x = -0.15
	_box(root, Vector3(0.55, 1.02, 0.05), Vector3(0.9, 0.04, 0.35), metal, "keyboard")
	_collider_box(root, Vector3(0, 0.9, 0), Vector3(2.6, 1.9, 1.2), "shop", -1)
	var lbl := Label3D.new()
	lbl.text = "СБОРКА СЕРВЕРОВ"
	lbl.font_size = 64
	lbl.pixel_size = 0.007
	lbl.modulate = COL_AMBER
	lbl.position = Vector3(0, 2.25, 0.3)
	root.add_child(lbl)

func _build_laptop_desk() -> void:
	var root := Node3D.new()
	root.name = "LaptopDesk"
	root.position = Vector3(0, 0, 10.4)
	add_child(root)
	var metal := _mat(Color(0.2, 0.22, 0.25), 0.5, 0.6)
	var wood := _mat(Color(0.32, 0.24, 0.15), 0.8, 0.05)
	_box(root, Vector3(0, 0.92, 0), Vector3(2.6, 0.1, 1.15), wood, "desk_top")
	for sx in [-1.15, 1.15]:
		for sz in [-0.45, 0.45]:
			_box(root, Vector3(sx, 0.45, sz), Vector3(0.09, 0.9, 0.09), metal, "desk_leg")
	_box(root, Vector3(0, 0.5, -0.52), Vector3(2.4, 0.8, 0.06), metal, "desk_back")
	var lap = GLB_LAPTOP.instantiate()
	lap.position = Vector3(0, 0.97, 0.08)
	root.add_child(lap)
	var scr := _find_node(lap, "LaptopScreen") as MeshInstance3D
	if scr:
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = SCREEN_TEX
		sm.emission_enabled = true
		sm.emission = Color(1, 1, 1)
		sm.emission_texture = SCREEN_TEX
		sm.emission_energy_multiplier = 0.85
		sm.roughness = 0.35
		scr.material_override = sm
	_collider_box(root, Vector3(0, 0.9, 0), Vector3(2.4, 1.9, 1.2), "laptop", -1)
	_box(root, Vector3(0, 0.05, 0.85), Vector3(2.2, 0.05, 0.14), _mat(Color(0.08, 0.16, 0.14), 0.5, 0.0, COL_TEAL, 1.2), "desk_strip")

func _build_props() -> void:
	var gen_spots := [Vector3(-15.2, 0, 10.8), Vector3(15.2, 0, 10.8), Vector3(-15.2, 0, -11.2)]
	var gen_rots := [0.35, -0.35, 0.0]
	for i in gen_spots.size():
		var g = GLB_GEN.instantiate()
		g.position = gen_spots[i]
		g.rotation.y = gen_rots[i]
		add_child(g)
		gen_props.append(g)
	for ax in [-13.0, -6.5, 6.5, 13.0]:
		var ac = GLB_AC.instantiate()
		ac.position = Vector3(ax, 6.35, -12.55)
		add_child(ac)
		ac_props.append(ac)
	var crate_mat := _mat(Color(0.3, 0.24, 0.16), 0.85, 0.05)
	var crate_mat2 := _mat(Color(0.22, 0.26, 0.3), 0.7, 0.3)
	_box(self, Vector3(16.8, 0.45, -11.5), Vector3(1.1, 0.9, 1.1), crate_mat, "crate")
	_box(self, Vector3(16.7, 1.3, -11.4), Vector3(0.85, 0.8, 0.85), crate_mat2, "crate")
	_box(self, Vector3(-16.8, 0.45, 11.8), Vector3(1.1, 0.9, 1.1), crate_mat2, "crate")
	_box(self, Vector3(-16.9, 1.25, 11.7), Vector3(0.8, 0.7, 0.8), crate_mat, "crate")
	var barrel_mat := _mat(Color(0.16, 0.2, 0.28), 0.55, 0.5)
	_cyl(self, Vector3(17.0, 0.5, 10.6), 0.32, 1.0, barrel_mat, "barrel")
	_cyl(self, Vector3(16.2, 0.5, 11.4), 0.32, 1.0, _mat(Color(0.45, 0.3, 0.1), 0.55, 0.5), "barrel")

func _sync_props() -> void:
	var ngen := 0
	var ncool := 0
	for srv in Game.servers:
		if int(srv.get("rack", -1)) < 0:
			continue
		var c: Dictionary = srv.get("custom", {})
		if float(c.get("gen_kw", 0.0)) > 0.0:
			ngen += 1
		if float(c.get("cool_bonus", 0.0)) >= 10.0:
			ncool += 1
	for i in gen_props.size():
		(gen_props[i] as Node3D).visible = i < mini(ngen, gen_props.size())
	for i in ac_props.size():
		(ac_props[i] as Node3D).visible = i < mini(ncool, ac_props.size())
	_sync_stage_visuals()

func _sync_stage_visuals() -> void:
	if not door1_open and Game.stage >= 1:
		door1_open = true
		_open_door(door1)
	if not door2_open and Game.stage >= 2:
		door2_open = true
		_open_door(door2)
	for ci in cabinet_covers.size():
		(cabinet_covers[ci] as Node3D).visible = ci * 6 >= Game.slots_cap()
	if stage_fence_wide:
		stage_fence_wide.visible = Game.stage == 0
	if stage_fence_narrow:
		stage_fence_narrow.visible = Game.stage == 1
	if stage_fence_rowb:
		stage_fence_rowb.visible = Game.stage < 2

func _build_drones() -> void:
	var node = GLB_DRONE.instantiate()
	add_child(node)
	drones.append({"node": node, "t": 0.0, "speed": 0.14, "phase": 0.0, "rx": 14.0, "rz": 3.2, "y": 3.3})

func _update_drones(delta: float) -> void:
	for dr in drones:
		var node: Node3D = dr.node
		node.visible = Game.stage >= 2
		if not node.visible:
			continue
		dr.t = float(dr.t) + delta * float(dr.speed)
		var t: float = dr.t
		var pos := Vector3(cos(t) * float(dr.rx), float(dr.y) + sin(t * 3.0 + float(dr.phase)) * 0.22, -1.0 + sin(t) * float(dr.rz))
		var t2 := t + 0.06 * signf(float(dr.speed))
		var nxt := Vector3(cos(t2) * float(dr.rx), pos.y, -1.0 + sin(t2) * float(dr.rz))
		node.position = pos
		if pos.distance_to(nxt) > 0.001:
			node.look_at(nxt, Vector3.UP)
		node.rotate_object_local(Vector3.FORWARD, sin(t * 2.0 + float(dr.phase)) * 0.12)

# ============ игрок ============
func _build_player() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0, 1.05, 12.5)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	cs.shape = cap
	player.add_child(cs)
	head = Node3D.new()
	head.position = Vector3(0, 0.62, 0)
	player.add_child(head)
	walk_cam = Camera3D.new()
	walk_cam.fov = 72.0
	head.add_child(walk_cam)
	add_child(player)
	orbit_cam = Camera3D.new()
	orbit_cam.fov = 58.0
	add_child(orbit_cam)
	orbit_cam.current = true
	_apply_orbit()

func _apply_orbit() -> void:
	if orbit_cam == null:
		return
	var off := Vector3(sin(orbit_yaw) * cos(orbit_pitch), sin(orbit_pitch), cos(orbit_yaw) * cos(orbit_pitch)) * orbit_dist
	orbit_cam.global_position = orbit_target + off
	orbit_cam.look_at(orbit_target, Vector3.UP)

func _physics_process(delta: float) -> void:
	if mode != "walk" or (ui and ui.is_open()) or seating:
		mouse_dx = 0.0
		mouse_dy = 0.0
		return
	look_yaw -= mouse_dx * 0.0021
	look_pitch = clampf(look_pitch - mouse_dy * 0.0021, -1.35, 1.35)
	mouse_dx = 0.0
	mouse_dy = 0.0
	var look_sm := 1.0 - exp(-30.0 * delta)
	smooth_yaw = lerpf(smooth_yaw, look_yaw, look_sm)
	smooth_pitch = lerpf(smooth_pitch, look_pitch, look_sm)
	player.rotation.y = smooth_yaw
	head.rotation.x = smooth_pitch
	var fwd := Vector3(-sin(smooth_yaw), 0, -cos(smooth_yaw))
	var right := Vector3(cos(smooth_yaw), 0, -sin(smooth_yaw))
	var wish := Vector3.ZERO
	wish += right * ((1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0))
	wish += fwd * ((1.0 if Input.is_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_key_pressed(KEY_S) else 0.0))
	if wish.length() > 1.0:
		wish = wish.normalized()
	var sprinting: bool = Input.is_key_pressed(KEY_SHIFT) and wish.length() > 0.1
	var speed := 10.0 if sprinting else 5.4
	var target := wish * speed
	var on_floor := player.is_on_floor()
	var accel := 14.0 if on_floor else 3.0
	var blend := 1.0 - exp(-accel * delta)
	player.velocity.x = lerpf(player.velocity.x, target.x, blend)
	player.velocity.z = lerpf(player.velocity.z, target.z, blend)
	if on_floor:
		if Input.is_key_pressed(KEY_SPACE):
			player.velocity.y = 7.4
		elif player.velocity.y < 0.0:
			player.velocity.y = -0.5
	else:
		player.velocity.y -= 24.0 * delta
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -17.5, 17.5)
	player.global_position.z = clampf(player.global_position.z, -12.5, 13.6)
	var speed2d := Vector2(player.velocity.x, player.velocity.z).length()
	var moving_ground: bool = on_floor and speed2d > 0.6
	if moving_ground:
		bob_phase += delta * speed2d * 1.7
	bob_weight = lerpf(bob_weight, 1.0 if moving_ground else 0.0, 1.0 - exp(-8.0 * delta))
	head.position.y = 0.62 + sin(bob_phase * 2.0) * 0.032 * bob_weight
	var strafe_in := (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
	var roll_target := -strafe_in * 0.014 + sin(bob_phase) * 0.004 * bob_weight
	walk_cam.rotation.z = lerpf(walk_cam.rotation.z, roll_target, 1.0 - exp(-10.0 * delta))
	var target_fov := 79.0 if sprinting else 72.0
	walk_cam.fov = lerpf(walk_cam.fov, target_fov, 1.0 - exp(-8.0 * delta))

func _process(delta: float) -> void:
	_update_drones(delta)
	tick_acc += delta
	save_counter += delta
	if save_counter >= 5.0:
		save_counter = 0.0
		Game.save()
	if tick_acc >= 0.1:
		tick_acc = 0.0
		Game.tick(0.1)
		_sync_slots()
		if ui:
			ui.refresh_top()
	blink_acc += delta
	if blink_acc >= 0.5:
		blink_acc = 0.0
		_blink_leds()
	wall_acc += delta
	if wall_acc >= 1.0:
		wall_acc = 0.0
		_update_wall()
	if mode == "walk" and ui and not ui.is_open():
		_update_prompt()

func _sync_slots() -> void:
	var pos2srv := {}
	for srv in Game.servers:
		if int(srv.get("rack", -1)) >= 0:
			pos2srv[int(srv.rack) * 6 + int(srv.slot)] = srv
	for i in slot_units.size():
		var unit: Node3D = slot_units[i]
		var srv: Dictionary = pos2srv.get(i, {})
		var filled := not srv.is_empty()
		unit.visible = filled
		if i < slot_blanks.size():
			(slot_blanks[i] as Node3D).visible = not filled
		if not filled:
			continue
		var c: Dictionary = srv.get("custom", {})
		var fm: StandardMaterial3D = slot_face_mats[i]
		if fm:
			var base := Color(0.45, 0.5, 0.56)
			match str(c.get("tag", "cpu")):
				"gpu":
					base = Color(0.5, 0.42, 0.3) if str(c.get("gpu_kind", "")) == "tpu" else Color(0.36, 0.42, 0.5)
				"data":
					base = Color(0.34, 0.5, 0.5)
				"cool":
					base = Color(0.55, 0.6, 0.62)
				"power":
					base = Color(0.58, 0.48, 0.3)
				"net":
					base = Color(0.44, 0.44, 0.58)
				"store":
					base = Color(0.48, 0.4, 0.55)
			var hot_f := clampf((float(srv.temp) - 35.0) / 65.0, 0.0, 1.0)
			fm.albedo_color = base.lerp(Color(0.62, 0.3, 0.12), hot_f)
			fm.emission_enabled = float(srv.temp) > 78.0
			fm.emission = Color(1.0, 0.35, 0.1)
			fm.emission_energy_multiplier = hot_f * 1.3
		var leds: Array = slot_led_mats[i]
		var bases: Array = slot_led_base[i]
		for li in leds.size():
			var lm: StandardMaterial3D = leds[li]
			if lm == null:
				continue
			var col: Color = bases[li]
			if li == 0 and not Game.training.is_empty() and float(c.get("gpu_tf", 0.0)) >= 100.0:
				col = COL_AMBER
			lm.albedo_color = col
			lm.emission = col
			lm.emission_enabled = true
			lm.emission_energy_multiplier = 2.4 if li < 2 else 0.15
	_sync_props()

func _blink_leds() -> void:
	blink_on = not blink_on
	for i in slot_led_mats.size():
		var leds: Array = slot_led_mats[i]
		for li in leds.size():
			if li == 2:
				continue
			var lm: StandardMaterial3D = leds[li]
			if lm == null:
				continue
			var phase := (i + li) % 3
			lm.emission_energy_multiplier = 2.6 if (blink_on and phase != 2) else 0.35

func _update_wall() -> void:
	if wall_lbl == null:
		return
	var a := Game.agg()
	var lines := ["CreateAI", "состояние %s · %d TFLOPS" % [Game.fmt_money(int(Game.net_worth())), int(a.tflops)]]
	if not Game.training.is_empty():
		var tr: Dictionary = Game.training
		lines.append("%s: %.0f%% · loss %.2f · acc %.1f%%" % [str(tr.name), clampf(float(tr.done) / float(tr.work) * 100.0, 0, 100), float(tr.get("last_loss", 2.9)), float(tr.get("hist_acc", 0.0))])
	else:
		var ht := Game.hall_temp(a)
		var income := 0.0
		for m in Game.models:
			if m.status == "deployed":
				income += Game.model_income(m)
		lines.append("зал %.0f°C · поток $%.1f/сек" % [ht, income])
	wall_lbl.text = "\n".join(lines)

# ============ ввод и взаимодействия ============
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_F:
			_toggle_mode()
		elif k == KEY_H:
			if ui and ui.is_open():
				ui.close_gui()
			elif seat_active:
				pass
			else:
				ui.toast("GUI — на ноутбуке в гараже [E]")
		elif k == KEY_E and mode == "walk" and (ui == null or not ui.is_open()):
			_try_interact_center()
		elif k >= KEY_1 and k <= KEY_9 and mode == "walk" and (ui == null or not ui.is_open()):
			var hidx := k - KEY_1
			var hst := Game.storage_list()
			if hidx < hst.size():
				ui.sel_storage = hidx
				ui.refresh_hotbar()
				ui.toast("Выбран: " + str(hst[hidx].name))
		elif k == KEY_R and mode == "walk" and (ui == null or not ui.is_open()):
			var rfrom := walk_cam.global_position
			var rto := rfrom + -walk_cam.global_transform.basis.z * 4.5
			var rinfo := _interactable_info(_ray(rfrom, rto))
			var rkind := str(rinfo[0])
			if rkind == "slot":
				ui.open_gui("racks", int(rinfo[1]) / 6)
			elif rkind == "rack":
				ui.open_gui("racks", int(rinfo[1]))
		elif k == KEY_ESCAPE:
			if ui and ui.is_open():
				ui.close_gui()
			elif mode == "walk":
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseMotion and mode == "walk" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		mouse_dx += mm.relative.x
		mouse_dy += mm.relative.y
	if mode == "orbit":
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				dragging = mb.pressed
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				orbit_dist = clampf(orbit_dist - 2.0, 7.0, 34.0)
				_apply_orbit()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				orbit_dist = clampf(orbit_dist + 2.0, 7.0, 34.0)
				_apply_orbit()
		elif event is InputEventMouseMotion and dragging:
			var mm2 := event as InputEventMouseMotion
			orbit_yaw -= mm2.relative.x * 0.005
			orbit_pitch = clampf(orbit_pitch + mm2.relative.y * 0.004, 0.18, 1.45)
			_apply_orbit()

func _unhandled_input(event: InputEvent) -> void:
	if mode == "orbit" and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_pick_at_screen(mb.position)

func _toggle_mode() -> void:
	if mode == "orbit":
		mode = "walk"
		look_yaw = player.rotation.y
		smooth_yaw = player.rotation.y
		look_pitch = head.rotation.x
		smooth_pitch = head.rotation.x
		mouse_dx = 0.0
		mouse_dy = 0.0
		walk_cam.current = true
		orbit_cam.current = false
		if ui == null or not ui.is_open():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		var _has_shot := false
		for _a in OS.get_cmdline_user_args():
			if _a.begins_with("--shot"):
				_has_shot = true
		if not _has_shot:
			if ui:
				ui.toast("Орбита отключена — игра от первого лица")
			return
		if seat_active:
			seat_active = false
			seating = false
			if seat_tween and seat_tween.is_valid():
				seat_tween.kill()
			player.set_physics_process(true)
		mode = "orbit"
		orbit_cam.current = true
		walk_cam.current = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_apply_orbit()

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	q.collide_with_bodies = true
	return space.intersect_ray(q)

func _interactable_info(hit: Dictionary) -> Array:
	if hit.is_empty():
		return ["", -1]
	var col = hit.collider
	if col is CollisionObject3D and (col as CollisionObject3D).has_meta("kind"):
		var co := col as CollisionObject3D
		return [str(co.get_meta("kind")), int(co.get_meta("index", -1))]
	return ["", -1]

func _try_interact_center() -> void:
	var from := walk_cam.global_position
	var to := from + -walk_cam.global_transform.basis.z * 4.5
	var info := _interactable_info(_ray(from, to))
	var kind := str(info[0])
	var idx := int(info[1])
	if kind == "slot":
		var rack := idx / 6
		var slot := idx % 6
		var srv := Game.server_at(rack, slot)
		if not srv.is_empty():
			var nm := str(srv.name)
			Game.uninstall_server(int(srv.id))
			ui.toast(nm + " снят в склад")
		else:
			var storage := Game.storage_list()
			if storage.is_empty():
				ui.toast("Склад пуст — собери сервер у верстака")
				ui.open_gui("shop", -1)
			else:
				ui.sel_storage = clampi(ui.sel_storage, 0, storage.size() - 1)
				var pick: Dictionary = storage[ui.sel_storage]
				if Game.install_server(int(pick.id), rack, slot):
					ui.sel_rack = rack
		return
	if kind == "":
		return
	if kind == "laptop":
		_laptop_seat()
	elif kind == "shop":
		ui.open_gui("shop", -1)
	elif kind == "lab":
		ui.open_gui("lab", -1)
	elif kind == "rack":
		ui.open_gui("racks", idx)

func _pick_at_screen(screen_pos: Vector2) -> void:
	if ui and ui.is_open():
		return
	var from := orbit_cam.project_ray_origin(screen_pos)
	var to := from + orbit_cam.project_ray_normal(screen_pos) * 80.0
	var info := _interactable_info(_ray(from, to))
	var kind := str(info[0])
	var idx := int(info[1])
	if kind == "slot":
		ui.open_gui("racks", idx / 6)
	elif kind == "rack":
		ui.open_gui("racks", idx)
	elif kind == "shop":
		ui.open_gui("shop", -1)
	elif kind == "lab":
		ui.open_gui("lab", -1)
	elif kind == "laptop":
		ui.open_gui("home", -1)

func _update_prompt() -> void:
	if ui == null or ui.is_open():
		if ui:
			ui.set_prompt("")
		return
	var from := walk_cam.global_position
	var to := from + -walk_cam.global_transform.basis.z * 4.5
	var info := _interactable_info(_ray(from, to))
	var kind := str(info[0])
	var idx := int(info[1])
	if kind == "":
		ui.set_prompt("")
	elif kind == "slot":
		var rack := idx / 6
		var slot := idx % 6
		var srv := Game.server_at(rack, slot)
		if not srv.is_empty():
			ui.set_prompt("[E] Снять «%s» · %.0f°C    [R] — стойка R-%d" % [str(srv.name), float(srv.temp), rack + 1])
		elif rack >= int(Game.STAGE_RACKS[Game.stage]) or idx >= Game.slots_cap():
			ui.set_prompt("Нет питания — расширь помещение (Серверы → Зал)")
		else:
			var storage := Game.storage_list()
			if storage.is_empty():
				ui.set_prompt("[E] Слот R-%d/%d пуст · склад пуст" % [rack + 1, slot + 1])
			else:
				ui.sel_storage = clampi(ui.sel_storage, 0, storage.size() - 1)
				ui.set_prompt("[E] Поставить «%s» → R-%d слот %d    (1-9 — выбор, R — стойка)" % [str(storage[ui.sel_storage].name), rack + 1, slot + 1])
	elif kind == "rack":
		ui.set_prompt("[E] Стойка R-%d — открыть" % (idx + 1))
	elif kind == "laptop":
		ui.set_prompt("[E] Ноутбук — открыть GUI")
	else:
		ui.set_prompt("[ E ]  %s" % ("терминал обучения" if kind == "lab" else "верстак/терминал сборки"))

# ============ посадка к ноутбуку ============
func _laptop_seat() -> void:
	if seat_active or seating:
		return
	seat_saved_pos = player.global_position
	seat_saved_yaw = look_yaw
	seat_saved_pitch = look_pitch
	seat_active = true
	seating = true
	player.set_physics_process(false)
	if seat_tween and seat_tween.is_valid():
		seat_tween.kill()
	var ty := TAU * roundf(player.rotation.y / TAU)
	seat_tween = create_tween()
	seat_tween.set_parallel(true)
	seat_tween.tween_property(player, "global_position", Vector3(0, 1.05, 11.75), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	seat_tween.tween_property(player, "rotation:y", ty, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	seat_tween.tween_property(head, "rotation:x", -0.14, 0.7)
	seat_tween.tween_property(walk_cam, "fov", 50.0, 0.7)
	seat_tween.chain().tween_callback(_on_seated)

func _on_seated() -> void:
	seating = false
	player.set_physics_process(true)
	look_yaw = player.rotation.y
	smooth_yaw = look_yaw
	look_pitch = head.rotation.x
	smooth_pitch = look_pitch
	if ui:
		ui.open_gui("home", -1)

func unseat() -> void:
	if not seat_active:
		return
	seat_active = false
	seating = true
	player.set_physics_process(false)
	if seat_tween and seat_tween.is_valid():
		seat_tween.kill()
	var ty := player.rotation.y + wrapf(seat_saved_yaw - player.rotation.y, -PI, PI)
	seat_tween = create_tween()
	seat_tween.set_parallel(true)
	seat_tween.tween_property(player, "global_position", seat_saved_pos, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	seat_tween.tween_property(player, "rotation:y", ty, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	seat_tween.tween_property(head, "rotation:x", seat_saved_pitch, 0.6)
	seat_tween.tween_property(walk_cam, "fov", 72.0, 0.6)
	seat_tween.chain().tween_callback(_on_unseated)

func _on_unseated() -> void:
	seating = false
	player.set_physics_process(true)
	look_yaw = player.rotation.y
	smooth_yaw = look_yaw
	look_pitch = head.rotation.x
	smooth_pitch = look_pitch
	if mode == "walk" and (ui == null or not ui.is_open()):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ============ скриншоты (только --shot) ============
func _take_shot(path: String) -> void:
	if path.contains("orbit") and mode == "walk":
		_toggle_mode()
	if path.contains("walk") and mode == "orbit":
		_toggle_mode()
	if path.contains("laptopclose"):
		player.global_position = Vector3(0, 1.02, 11.75)
		player.rotation.y = 0.0
		head.rotation.x = -0.14
		look_yaw = 0.0
		smooth_yaw = 0.0
		look_pitch = -0.14
		smooth_pitch = -0.14
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
		print("[SHOT] saved ", path)
	get_tree().quit()

# ============ тест-сим (headless) ============
func _run_test_sim() -> void:
	print("[TEST] start money=", int(Game.money), " servers=", Game.servers.size(), " stage=", Game.stage)
	Game.money = maxf(Game.money, 200000.0)
	Game.buy_preset("gpu2")
	var st := Game.storage_list()
	if not st.is_empty():
		Game.install_first_free(int(st[0].id))
	print("[TEST] after buy+install installed=", Game.installed_count())
	Game.money = maxf(Game.money, 200000.0)
	var sel := {"gpu": "rtx4", "cpu": "c64", "ram": "r512", "nvme": "nv2", "cool": "air", "net": "eth25", "psu": "none", "chip_count": 1}
	Game.build_custom(sel)
	print("[TEST] custom servers=", Game.servers.size())
	Game.rent_toggle("r500")
	print("[TEST] rent tf=", int(Game.rent_tf))
	Game.stage_up()
	print("[TEST] stage=", Game.stage)
	Game.rp = maxi(Game.rp, 60)
	Game.buy_research("chip_design")
	Game.fab_build("gpu", "n7", "M")
	print("[TEST] fab chips=", Game.fab_chips.size())
	var cfg := {"type": "chat", "params_b": 0.001, "tokens_b": 0.02, "dataset": "wiki", "arch": "rnn", "precision": "bf16", "lr": "std", "batch": "std"}
	var ok := Game.start_training(cfg)
	print("[TEST] train started=", ok, " work=", int(Game.training.get("work", 0)) if ok else -1)
	var guard := 0
	while not Game.training.is_empty() and guard < 3000:
		Game.tick(0.1)
		guard += 1
	print("[TEST] models=", Game.models.size(), " score=", (Game.models[0].score if not Game.models.is_empty() else -1))
	if not Game.models.is_empty():
		Game.deploy_model(int(Game.models[0].id))
		for i in range(50):
			Game.tick(0.1)
		print("[TEST] income/s=", Game.model_income(Game.models[0]), " money=", int(Game.money))
	print("[TEST] OK")
