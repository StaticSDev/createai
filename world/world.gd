extends Node3D
## V3 мир: гараж (юг) → мастерская → зал (север), двери по стадиям, 18 стоек,
## FP-игрок, ноутбук с посадкой камеры, дрон, живой экран стены.

const GLB_RACK := preload("res://assets/models/rack_cabinet.glb")
const GLB_UNIT := preload("res://assets/models/server_unit.glb")
const GLB_TERMINAL := preload("res://assets/models/terminal.glb")
const GLB_GEN := preload("res://assets/models/generator.glb")
const GLB_AC := preload("res://assets/models/ac_unit.glb")
const GLB_DRONE := preload("res://assets/models/drone.glb")
const GLB_LAPTOP := preload("res://assets/models/laptop.glb")
const SCREEN_TEX := preload("res://assets/screen_gui.png")

const AMBER := Color(0.1, 0.08, 0.04)
const COL_AMBER := Color(1.0, 0.71, 0.33)
const COL_TEAL := Color(0.18, 0.83, 0.75)
const COL_GREEN := Color(0.64, 0.9, 0.21)
const COL_RED := Color(1.0, 0.42, 0.34)

var player: CharacterBody3D
var head: Node3D
var walk_cam: Camera3D
var orbit_cam: Camera3D
var mode := "orbit"
var orbit_yaw := 0.55
var orbit_pitch := 0.62
var orbit_dist := 19.0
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
var cabinet_covers: Array = []
var gen_props: Array = []
var ac_props: Array = []
var drone_node: Node3D
var drone_t := 0.0
var door1: Dictionary = {}
var door2: Dictionary = {}
var door1_open := false
var door2_open := false
var wall_lbl: Label3D
var ui: Node
var tick_acc := 0.0
var save_acc := 0.0
var blink_acc := 0.0
var wall_acc := 0.0
var blink_on := true

func _ready() -> void:
	add_to_group("main")
	randomize()
	_build_environment()
	_build_world()
	_build_player()
	ui = get_node("UI")
	ui.bind(self)
	Sim.logged.connect(ui.push_log)
	Sim.changed.connect(func() -> void:
		sync_slots()
		sync_stage_visuals())
	_apply_orbit()
	_toggle_mode()
	sync_slots()
	ui.push_log("CreateAI V3: ты в гараже. Ноутбук на столе — E открыть GUI.", "#ffb454")
	ui.push_log("Серверы ставятся ногами: встань к слоту стойки и жми E.", "#2dd4bf")
	ui.refresh_all()
	var args = OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--shot="):
			_take_shot(a.trim_prefix("--shot="))
	if args.has("--test-sim"):
		_run_test_sim()
		get_tree().quit()

# ---------- хелперы постройки ----------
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

func _collider(parent: Node, pos: Vector3, size: Vector3, kind := "", idx := -1) -> StaticBody3D:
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

func _find(root: Node, nm: String) -> Node:
	if root.name == nm:
		return root
	for ch in root.get_children():
		var r = _find(ch, nm)
		if r:
			return r
	return null

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.08, 0.1)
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
	sun.light_energy = 0.6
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

func _make_door(pos: Vector3, width: float, nm: String, door_idx: int = 0) -> Dictionary:
	var root := Node3D.new()
	root.name = nm
	root.position = pos
	add_child(root)
	var leaf := Node3D.new()
	leaf.name = "Leaf"
	root.add_child(leaf)
	var metal = _mat(Color(0.3, 0.34, 0.4), 0.5, 0.65)
	for i in range(6):
		_box(leaf, Vector3(0, 0.35 + float(i) * 0.54, 0), Vector3(width, 0.5, 0.1), metal, "slat")
	_box(leaf, Vector3(0, 0.18, 0.03), Vector3(width, 0.22, 0.12), _mat(Color(0.55, 0.32, 0.08), 0.6, 0.3, COL_AMBER, 0.5), "stripe")
	var drum = _cyl(root, Vector3(0, 3.45, 0), 0.32, width, metal, "drum")
	drum.rotation.z = PI / 2.0
	for sx in [-width / 2.0 - 0.18, width / 2.0 + 0.18]:
		_box(root, Vector3(sx, 1.7, 0), Vector3(0.18, 3.4, 0.3), metal, "rail")
	var body = _collider(root, Vector3(0, 1.6, 0), Vector3(width, 3.2, 0.4), "door", door_idx)
	return {"leaf": leaf, "body": body}

func _open_door(d: Dictionary) -> void:
	if d.is_empty():
		return
	var leaf: Node3D = d.leaf
	var tw = create_tween()
	tw.tween_property(leaf, "position:y", leaf.position.y + 2.9, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	(d.body as StaticBody3D).set_deferred("disabled", true)

func _build_world() -> void:
	var floor_mat = _mat(Color(0.16, 0.17, 0.19), 0.9, 0.15)
	_box(self, Vector3(0, -0.15, 0), Vector3(38, 0.3, 28), floor_mat, "floor")
	_collider(self, Vector3(0, -0.5, 0), Vector3(38, 1.0, 28))
	var wall_mat = _mat(Color(0.2, 0.22, 0.25), 0.95)
	_box(self, Vector3(0, 4, -13.2), Vector3(38, 8, 0.4), wall_mat, "back_wall")
	_box(self, Vector3(0, 4, 14.2), Vector3(38, 8, 0.4), wall_mat, "front_wall")
	_box(self, Vector3(-18.2, 4, 0), Vector3(0.4, 8, 28), wall_mat, "left_wall")
	_box(self, Vector3(18.2, 4, 0), Vector3(0.4, 8, 28), wall_mat, "right_wall")
	for p in [[Vector3(0, 4, -13.2), Vector3(38, 8, 0.6)], [Vector3(0, 4, 14.2), Vector3(38, 8, 0.6)], [Vector3(-18.2, 4, 0), Vector3(0.6, 8, 28)], [Vector3(18.2, 4, 0), Vector3(0.6, 8, 28)]]:
		_collider(self, p[0], p[1])
	# перегородки зон: гараж z=9, мастерская z=0.9 (проёмы 6м закрыты воротами)
	var part_mat = _mat(Color(0.19, 0.18, 0.16), 0.9, 0.1)
	for z in [7.5, 0.9]:
		_box(self, Vector3(-10.5, 4, z), Vector3(15, 8, 0.35), part_mat, "part_l")
		_box(self, Vector3(10.5, 4, z), Vector3(15, 8, 0.35), part_mat, "part_r")
		_box(self, Vector3(0, 6.2, z), Vector3(6, 3.6, 0.35), part_mat, "part_top")
		_collider(self, Vector3(-10.5, 4, z), Vector3(15, 8, 0.5))
		_collider(self, Vector3(10.5, 4, z), Vector3(15, 8, 0.5))
	door1 = _make_door(Vector3(0, 0, 7.5), 6.0, "DoorGarage", 1)
	door2 = _make_door(Vector3(0, 0, 0.9), 6.0, "DoorWorkshop", 2)
	var gsign := Label3D.new()
	gsign.text = "ГАРАЖ"
	gsign.font_size = 96
	gsign.pixel_size = 0.009
	gsign.modulate = COL_AMBER
	gsign.position = Vector3(0, 5.5, 7.85)
	add_child(gsign)
	var wsign := Label3D.new()
	wsign.text = "МАСТЕРСКАЯ"
	wsign.font_size = 80
	wsign.pixel_size = 0.009
	wsign.modulate = COL_TEAL
	wsign.position = Vector3(0, 5.5, 1.25)
	add_child(wsign)
	# гараж — отдельная комната x -8..8, z 7.5..14: боковые стены
	var garage_wall_mat = _mat(Color(0.21, 0.2, 0.18), 0.9, 0.1)
	for sx in [-8.0, 8.0]:
		_box(self, Vector3(sx, 4, 10.85), Vector3(0.35, 8, 6.7), garage_wall_mat, "garage_side")
		_collider(self, Vector3(sx, 4, 10.85), Vector3(0.5, 8, 6.7))
	# южные ворота гаража (декор, за спиной у спавна) и окна
	var gdoor_mat = _mat(Color(0.3, 0.33, 0.38), 0.55, 0.6)
	for gi in range(6):
		_box(self, Vector3(0, 0.35 + float(gi) * 0.54, 13.95), Vector3(7.0, 0.5, 0.12), gdoor_mat, "south_door_slat")
	_box(self, Vector3(0, 0.18, 13.9), Vector3(7.0, 0.22, 0.14), _mat(Color(0.55, 0.32, 0.08), 0.6, 0.3, COL_AMBER, 0.4), "south_door_stripe")
	for sx2 in [-3.7, 3.7]:
		_box(self, Vector3(sx2, 1.7, 13.95), Vector3(0.2, 3.4, 0.25), gdoor_mat, "south_door_post")
	var win_mat = _mat(Color(0.55, 0.68, 0.78), 0.3, 0.1, Color(0.75, 0.85, 0.95), 1.1)
	for wx in [-5.5, 5.5]:
		_box(self, Vector3(wx, 3.4, 13.97), Vector3(2.6, 1.5, 0.1), win_mat, "garage_window")
		_box(self, Vector3(wx, 3.4, 13.93), Vector3(2.7, 0.12, 0.06), gdoor_mat, "window_bar")
	# стеллаж с коробками у западной стены, шины в юго-западном углу
	_box(self, Vector3(-7.4, 1.1, 10.5), Vector3(0.5, 2.2, 3.0), _mat(Color(0.25, 0.23, 0.2), 0.8, 0.3), "garage_shelf")
	var crate_m = _mat(Color(0.32, 0.25, 0.16), 0.85, 0.05)
	for ci2 in range(3):
		_box(self, Vector3(-7.35, 0.85 + float(ci2) * 0.62, 9.8 + float(ci2 % 2) * 1.1), Vector3(0.55, 0.5, 0.9), crate_m, "shelf_box")
	for ti in range(3):
		var tire = _cyl(self, Vector3(-6.9, 0.45, 12.4 + float(ti) * 0.85), 0.45, 0.3, _mat(Color(0.05, 0.05, 0.05), 0.95), "tire")
		tire.rotation.z = PI / 2.0
	# инструментальный шкаф у восточной стены и разметка парковки на полу
	_box(self, Vector3(7.35, 1.0, 12.9), Vector3(0.6, 2.0, 1.6), _mat(Color(0.45, 0.18, 0.12), 0.6, 0.4), "tool_cabinet")
	for di in range(4):
		_box(self, Vector3(7.02, 0.45 + float(di) * 0.42, 12.9), Vector3(0.06, 0.1, 1.3), _mat(Color(0.7, 0.72, 0.75), 0.4, 0.7), "drawer_line")
	var line_mat = _mat(Color(0.62, 0.48, 0.14), 0.8, 0.0)
	for lx in [-2.2, 2.2]:
		_box(self, Vector3(lx, 0.02, 11.0), Vector3(0.18, 0.03, 5.6), line_mat, "floor_line")
	# световые полосы, балки, лампы
	var strip_mat = _mat(Color(0.08, 0.2, 0.18), 0.6, 0.0, COL_TEAL, 1.6)
	_box(self, Vector3(0, 0.06, -5.2), Vector3(36, 0.06, 0.18), strip_mat, "strip1")
	_box(self, Vector3(0, 0.06, 3.2), Vector3(36, 0.06, 0.18), strip_mat, "strip2")
	var beam_mat = _mat(Color(0.15, 0.17, 0.19), 0.8, 0.4)
	var lamp_mat = _mat(Color(0.9, 0.8, 0.55), 0.5, 0.0, Color(1.0, 0.82, 0.5), 1.3)
	for i in range(6):
		var z = -11.0 + float(i) * 4.4
		_box(self, Vector3(0, 7.7, z), Vector3(36, 0.3, 0.45), beam_mat, "beam")
		for x in [-8.0, 0.0, 8.0]:
			_box(self, Vector3(x, 7.35, z), Vector3(2.6, 0.1, 0.35), lamp_mat, "lamp")
	_build_racks()
	# кабельные трассы
	var tray_mat = _mat(Color(0.19, 0.21, 0.24), 0.5, 0.7)
	var cable_cols = [COL_AMBER, COL_TEAL, Color(0.55, 0.3, 0.75), Color(0.2, 0.2, 0.22)]
	_box(self, Vector3(0, 5.05, -8.0), Vector3(36, 0.1, 0.55), tray_mat, "tray_north")
	for ci in range(cable_cols.size()):
		var cc = _cyl(self, Vector3(0, 4.92, -8.18 + float(ci) * 0.12), 0.035, 36.0, _mat(cable_cols[ci], 0.45, 0.1), "cable")
		cc.rotation.z = PI / 2.0
	_box(self, Vector3(16.8, 5.05, -2.3), Vector3(0.55, 0.1, 9.0), tray_mat, "tray_east")
	_box(self, Vector3(-7.4, 5.05, 5.0), Vector3(0.55, 0.1, 7.5), tray_mat, "tray_workshop")
	# большой экран зала
	var screen_mat = _mat(Color(0.03, 0.1, 0.12), 0.4, 0.0, Color(0.1, 0.35, 0.35), 0.7)
	_box(self, Vector3(0, 5.7, -12.9), Vector3(11.5, 2.8, 0.18), screen_mat, "big_screen")
	wall_lbl = Label3D.new()
	wall_lbl.text = "CreateAI"
	wall_lbl.font_size = 110
	wall_lbl.pixel_size = 0.0085
	wall_lbl.modulate = Color(0.85, 0.95, 0.95)
	wall_lbl.position = Vector3(0, 5.7, -12.75)
	add_child(wall_lbl)
	_make_terminal(Vector3(-4.6, 0, -1.0), 0.0, "ЖЕЛЕЗО", "shop", COL_AMBER)
	_make_terminal(Vector3(4.6, 0, -1.0), 0.0, "ОБУЧЕНИЕ", "lab", COL_TEAL)
	_build_workbench()
	_build_pc_bench()
	_build_laptop_desk()
	_build_props()
	drone_node = GLB_DRONE.instantiate()
	add_child(drone_node)
	var logo := Label3D.new()
	logo.text = "CreateAI"
	logo.font_size = 160
	logo.pixel_size = 0.01
	logo.modulate = Color(0.35, 0.3, 0.22, 0.9)
	logo.position = Vector3(0, 5.2, 13.95)
	logo.rotation.y = PI
	add_child(logo)
	var dust := GPUParticles3D.new()
	dust.amount = 160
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
	sync_stage_visuals()

func _build_racks() -> void:
	# R-1 гараж; R-2..R-6 мастерская (западная стена); R-7..R-15 северный ряд зала; R-16..R-18 восточная стена
	var defs: Array = []
	defs.append([Vector3(-5.2, 0, 11.2), PI / 2.0])
	for wi in range(5):
		defs.append([Vector3(-8.0, 0, 8.2 - float(wi) * 1.55), PI / 2.0])
	for c in range(9):
		defs.append([Vector3(-16.0 + float(c) * 4.0, 0, -8.0), 0.0])
	for ei in range(3):
		defs.append([Vector3(17.2, 0, -4.5 + float(ei) * 2.2), -PI / 2.0])
	for cab_idx in range(defs.size()):
		var cdef: Array = defs[cab_idx]
		var cab := Node3D.new()
		cab.name = "Rack_%d" % cab_idx
		cab.position = cdef[0]
		cab.rotation.y = float(cdef[1])
		add_child(cab)
		cab.add_child(GLB_RACK.instantiate())
		_collider(cab, Vector3(0, 2.2, 0), Vector3(1.85, 4.4, 1.2), "rack", cab_idx)
		var cover = _box(cab, Vector3(0, 2.2, 0.7), Vector3(1.62, 4.1, 0.08), _mat(Color(0.35, 0.38, 0.45), 0.9, 0.1), "cover")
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
			var y = 0.62 + float(s_idx) * 0.62
			var plate = _box(cab, Vector3(0, y, 0.56), Vector3(1.5, 0.52, 0.07), _mat(Color(0.07, 0.08, 0.09), 0.6, 0.3), "blank")
			slot_blanks.append(plate)
			var unit = GLB_UNIT.instantiate()
			unit.name = "Unit"
			unit.position = Vector3(0, y, 0.27)
			unit.visible = false
			cab.add_child(unit)
			slot_units.append(unit)
			var face_mat: StandardMaterial3D = null
			var face = _find(unit, "Face") as MeshInstance3D
			if face and face.mesh and face.mesh.get_surface_count() > 0:
				var src = face.mesh.surface_get_material(0) as StandardMaterial3D
				if src:
					face_mat = src.duplicate()
					face.set_surface_override_material(0, face_mat)
			slot_face_mats.append(face_mat)
			var led_mats: Array = []
			for lname in ["LED1", "LED2", "LED3"]:
				var led_node = _find(unit, lname) as MeshInstance3D
				var lm: StandardMaterial3D = null
				if led_node and led_node.mesh:
					var lsrc = led_node.mesh.surface_get_material(0) as StandardMaterial3D
					if lsrc:
						lm = lsrc.duplicate()
						led_node.material_override = lm
				led_mats.append(lm)
			slot_led_mats.append(led_mats)
			_collider(cab, Vector3(0, y, 0.64), Vector3(1.55, 0.54, 0.22), "slot", cab_idx * 6 + s_idx)

func _make_terminal(pos: Vector3, rot_y: float, title: String, kind: String, col: Color) -> void:
	var root := Node3D.new()
	root.name = "Terminal_" + kind
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)
	var term = GLB_TERMINAL.instantiate()
	root.add_child(term)
	var scr = _find(term, "Screen") as MeshInstance3D
	if scr and scr.mesh and scr.mesh.get_surface_count() > 0:
		var sm = scr.mesh.surface_get_material(0) as StandardMaterial3D
		if sm:
			var sm2: StandardMaterial3D = sm.duplicate()
			sm2.emission = col
			sm2.emission_energy_multiplier = 1.8
			scr.set_surface_override_material(0, sm2)
	_collider(root, Vector3(0, 0.9, 0), Vector3(1.3, 1.9, 0.9), kind, -1)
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

func _build_pc_bench() -> void:
	var root := Node3D.new()
	root.name = "PcBench"
	root.position = Vector3(5.0, 0, 11.4)
	root.rotation.y = -PI / 2.0
	add_child(root)
	var metal = _mat(Color(0.2, 0.22, 0.25), 0.5, 0.6)
	var wood = _mat(Color(0.38, 0.28, 0.17), 0.8, 0.05)
	_box(root, Vector3(0, 0.95, 0), Vector3(2.6, 0.1, 1.15), wood, "bench_top")
	for sx in [-1.15, 1.15]:
		for sz in [-0.45, 0.45]:
			_box(root, Vector3(sx, 0.45, sz), Vector3(0.09, 0.9, 0.09), metal, "leg")
	# открытый корпус ПК с платой и видеокартой
	_box(root, Vector3(-0.7, 1.13, 0.05), Vector3(0.55, 0.26, 0.95), _mat(Color(0.1, 0.11, 0.13), 0.5, 0.5), "open_case")
	_box(root, Vector3(-0.7, 1.28, 0.05), Vector3(0.45, 0.03, 0.8), _mat(Color(0.08, 0.12, 0.1), 0.4, 0.6, COL_TEAL, 0.8), "motherboard")
	_box(root, Vector3(-0.7, 1.32, 0.1), Vector3(0.4, 0.04, 0.3), _mat(Color(0.12, 0.1, 0.08), 0.4, 0.5, COL_AMBER, 0.9), "gpu_card")
	# монитор и клавиатура
	var mon = _box(root, Vector3(0.6, 1.45, -0.3), Vector3(1.2, 0.8, 0.06), metal, "monitor")
	mon.rotation.x = -0.15
	var bscr = _box(root, Vector3(0.6, 1.45, -0.26), Vector3(1.06, 0.66, 0.02), _mat(Color(0.03, 0.07, 0.08), 0.35, 0.1, COL_TEAL, 1.4), "bench_screen")
	bscr.rotation.x = -0.15
	_box(root, Vector3(0.6, 1.02, 0.08), Vector3(0.9, 0.04, 0.35), metal, "keyboard")
	# коробки комплектующих рядом и табурет
	var box_m = _mat(Color(0.4, 0.3, 0.18), 0.85, 0.05)
	_box(root, Vector3(1.55, 0.3, 0.25), Vector3(0.65, 0.6, 0.65), box_m, "parts_box")
	_box(root, Vector3(1.5, 0.82, 0.2), Vector3(0.5, 0.45, 0.5), _mat(Color(0.2, 0.24, 0.3), 0.6, 0.4), "parts_box2")
	_box(root, Vector3(1.52, 1.08, 0.2), Vector3(0.42, 0.06, 0.42), _mat(Color(0.08, 0.14, 0.1), 0.4, 0.5, COL_GREEN, 0.7), "ram_stick")
	_cyl(root, Vector3(0.1, 0.58, 0.95), 0.32, 0.08, wood, "stool_seat")
	_cyl(root, Vector3(0.1, 0.27, 0.95), 0.05, 0.55, metal, "stool_leg")
	_collider(root, Vector3(0, 0.9, 0), Vector3(2.9, 1.9, 1.7), "parts", -1)
	var lbl := Label3D.new()
	lbl.text = "СТОЛ СБОРКИ ПК"
	lbl.font_size = 64
	lbl.pixel_size = 0.007
	lbl.modulate = COL_AMBER
	lbl.position = Vector3(0, 2.3, 0.35)
	root.add_child(lbl)
	var ico := Label3D.new()
	ico.text = "магазин и сборка — E"
	ico.font_size = 40
	ico.pixel_size = 0.005
	ico.modulate = Color(0.8, 0.83, 0.85)
	ico.position = Vector3(0, 2.02, 0.35)
	root.add_child(ico)

func _build_workbench() -> void:
	var root := Node3D.new()
	root.name = "Workbench"
	root.position = Vector3(-4.6, 0, 5.2)
	root.rotation.y = PI / 2.0
	add_child(root)
	var metal = _mat(Color(0.2, 0.22, 0.25), 0.5, 0.6)
	var wood = _mat(Color(0.35, 0.26, 0.16), 0.8, 0.05)
	_box(root, Vector3(0, 0.95, 0), Vector3(2.4, 0.1, 1.05), wood, "top")
	for sx in [-1.05, 1.05]:
		for sz in [-0.42, 0.42]:
			_box(root, Vector3(sx, 0.45, sz), Vector3(0.09, 0.9, 0.09), metal, "leg")
	_box(root, Vector3(-0.65, 1.06, 0.15), Vector3(0.8, 0.16, 0.5), metal, "case")
	_box(root, Vector3(-0.65, 1.16, 0.15), Vector3(0.6, 0.05, 0.35), _mat(Color(0.08, 0.1, 0.12), 0.4, 0.7, COL_TEAL, 0.7), "board")
	var mon = _box(root, Vector3(0.55, 1.42, -0.28), Vector3(1.2, 0.8, 0.06), metal, "monitor")
	mon.rotation.x = -0.15
	var bscr = _box(root, Vector3(0.55, 1.42, -0.24), Vector3(1.06, 0.66, 0.02), _mat(Color(0.03, 0.07, 0.08), 0.35, 0.1, COL_TEAL, 1.5), "bench_screen")
	bscr.rotation.x = -0.15
	_box(root, Vector3(0.55, 1.02, 0.05), Vector3(0.9, 0.04, 0.35), metal, "keyboard")
	_collider(root, Vector3(0, 0.9, 0), Vector3(2.6, 1.9, 1.2), "shop", -1)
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
	var metal = _mat(Color(0.2, 0.22, 0.25), 0.5, 0.6)
	var wood = _mat(Color(0.32, 0.24, 0.15), 0.8, 0.05)
	_box(root, Vector3(0, 0.92, 0), Vector3(2.6, 0.1, 1.15), wood, "desk_top")
	for sx in [-1.15, 1.15]:
		for sz in [-0.45, 0.45]:
			_box(root, Vector3(sx, 0.45, sz), Vector3(0.09, 0.9, 0.09), metal, "leg")
	_box(root, Vector3(0, 0.5, -0.52), Vector3(2.4, 0.8, 0.06), metal, "desk_back")
	var lap = GLB_LAPTOP.instantiate()
	lap.position = Vector3(0, 0.97, 0.08)
	root.add_child(lap)
	var scr = _find(lap, "LaptopScreen") as MeshInstance3D
	if scr:
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = SCREEN_TEX
		sm.emission_enabled = true
		sm.emission = Color(1, 1, 1)
		sm.emission_texture = SCREEN_TEX
		sm.emission_energy_multiplier = 0.85
		sm.roughness = 0.35
		scr.material_override = sm
	_collider(root, Vector3(0, 0.9, 0), Vector3(2.4, 1.9, 1.2), "laptop", -1)
	_box(root, Vector3(0, 0.05, 0.85), Vector3(2.2, 0.05, 0.14), _mat(Color(0.08, 0.16, 0.14), 0.5, 0.0, COL_TEAL, 1.2), "desk_strip")

func _build_props() -> void:
	var gen_spots = [Vector3(-15.2, 0, 5.2), Vector3(15.2, 0, -11.2), Vector3(-15.2, 0, -11.2)]
	var gen_rots = [0.35, -0.35, 0.0]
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
	var crate_mat = _mat(Color(0.3, 0.24, 0.16), 0.85, 0.05)
	var crate_mat2 = _mat(Color(0.22, 0.26, 0.3), 0.7, 0.3)
	_box(self, Vector3(16.8, 0.45, -11.5), Vector3(1.1, 0.9, 1.1), crate_mat, "crate")
	_box(self, Vector3(16.7, 1.3, -11.4), Vector3(0.85, 0.8, 0.85), crate_mat2, "crate")
	_box(self, Vector3(-16.8, 0.45, 11.8), Vector3(1.1, 0.9, 1.1), crate_mat2, "crate")
	_box(self, Vector3(-16.9, 1.25, 11.7), Vector3(0.8, 0.7, 0.8), crate_mat, "crate")

func sync_stage_visuals() -> void:
	if not door1_open and Sim.stage >= 1:
		door1_open = true
		_open_door(door1)
	if not door2_open and Sim.stage >= 2:
		door2_open = true
		_open_door(door2)
	for ci in cabinet_covers.size():
		(cabinet_covers[ci] as Node3D).visible = ci * 6 >= Sim.slots_cap()
	sync_props()

func sync_props() -> void:
	var ngen = 0
	var ncool = 0
	for srv in Sim.servers:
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

# ---------- игрок ----------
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
	var off = Vector3(sin(orbit_yaw) * cos(orbit_pitch), sin(orbit_pitch), cos(orbit_yaw) * cos(orbit_pitch)) * orbit_dist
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
	var look_sm = 1.0 - exp(-30.0 * delta)
	smooth_yaw = lerpf(smooth_yaw, look_yaw, look_sm)
	smooth_pitch = lerpf(smooth_pitch, look_pitch, look_sm)
	player.rotation.y = smooth_yaw
	head.rotation.x = smooth_pitch
	var fwd = Vector3(-sin(smooth_yaw), 0, -cos(smooth_yaw))
	var right = Vector3(cos(smooth_yaw), 0, -sin(smooth_yaw))
	var wish = Vector3.ZERO
	wish += right * ((1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0))
	wish += fwd * ((1.0 if Input.is_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_key_pressed(KEY_S) else 0.0))
	if wish.length() > 1.0:
		wish = wish.normalized()
	var sprinting: bool = Input.is_key_pressed(KEY_SHIFT) and wish.length() > 0.1
	var speed = 10.0 if sprinting else 5.4
	var target = wish * speed
	var on_floor = player.is_on_floor()
	var accel = 14.0 if on_floor else 3.0
	var blend = 1.0 - exp(-accel * delta)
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
	var speed2d = Vector2(player.velocity.x, player.velocity.z).length()
	var moving_ground: bool = on_floor and speed2d > 0.6
	if moving_ground:
		bob_phase += delta * speed2d * 1.7
	bob_weight = lerpf(bob_weight, 1.0 if moving_ground else 0.0, 1.0 - exp(-8.0 * delta))
	head.position.y = 0.62 + sin(bob_phase * 2.0) * 0.032 * bob_weight
	var strafe_in = (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
	var roll_target = -strafe_in * 0.014 + sin(bob_phase) * 0.004 * bob_weight
	walk_cam.rotation.z = lerpf(walk_cam.rotation.z, roll_target, 1.0 - exp(-10.0 * delta))
	var target_fov = 79.0 if sprinting else 72.0
	walk_cam.fov = lerpf(walk_cam.fov, target_fov, 1.0 - exp(-8.0 * delta))

func _process(delta: float) -> void:
	if drone_node:
		drone_node.visible = Sim.stage >= 2
		if drone_node.visible:
			drone_t += delta * 0.14
			var t = drone_t
			var pos = Vector3(cos(t) * 14.0, 3.3 + sin(t * 3.0) * 0.22, -1.0 + sin(t) * 3.2)
			var t2 = t + 0.06
			var nxt = Vector3(cos(t2) * 14.0, pos.y, -1.0 + sin(t2) * 3.2)
			drone_node.position = pos
			if pos.distance_to(nxt) > 0.001:
				drone_node.look_at(nxt, Vector3.UP)
	tick_acc += delta
	if tick_acc >= 0.1:
		tick_acc = 0.0
		Sim.tick(0.1)
		sync_slots()
	save_acc += delta
	if save_acc >= 5.0:
		save_acc = 0.0
		Sim.save()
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

func sync_slots() -> void:
	var pos2srv = {}
	for srv in Sim.servers:
		if int(srv.get("rack", -1)) >= 0:
			pos2srv[int(srv.rack) * 6 + int(srv.slot)] = srv
	for i in slot_units.size():
		var unit: Node3D = slot_units[i]
		var srv: Dictionary = pos2srv.get(i, {})
		var filled = not srv.is_empty()
		unit.visible = filled
		if i < slot_blanks.size():
			(slot_blanks[i] as Node3D).visible = not filled
		if not filled:
			continue
		var c: Dictionary = srv.get("custom", {})
		var fm: StandardMaterial3D = slot_face_mats[i]
		if fm:
			var base = Color(0.45, 0.5, 0.56)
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
			var hot_f = clampf((float(srv.temp) - 35.0) / 65.0, 0.0, 1.0)
			fm.albedo_color = base.lerp(Color(0.62, 0.3, 0.12), hot_f)
			fm.emission_enabled = float(srv.temp) > 78.0
			fm.emission = Color(1.0, 0.35, 0.1)
			fm.emission_energy_multiplier = hot_f * 1.3
		var leds: Array = slot_led_mats[i]
		for li in leds.size():
			var lm: StandardMaterial3D = leds[li]
			if lm == null:
				continue
			var col = [COL_GREEN, COL_TEAL, Color(0.2, 0.22, 0.24)][li]
			if li == 0 and not Sim.training.is_empty() and float(c.get("gpu_tf", 0.0)) >= 100.0:
				col = COL_AMBER
			lm.albedo_color = col
			lm.emission = col
			lm.emission_enabled = true
			lm.emission_energy_multiplier = 2.4 if li < 2 else 0.15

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
			var phase = (i + li) % 3
			lm.emission_energy_multiplier = 2.6 if (blink_on and phase != 2) else 0.35

func _update_wall() -> void:
	if wall_lbl == null:
		return
	var a = Sim.agg()
	var lines = ["CreateAI", "состояние %s · %d TFLOPS" % [Sim.fmt_money(int(Sim.net_worth())), int(a.tflops)]]
	if not Sim.training.is_empty():
		var tr: Dictionary = Sim.training
		lines.append("%s: %.0f%% · loss %.2f · acc %.1f%%" % [str(tr.name), clampf(float(tr.done) / float(tr.work) * 100.0, 0, 100), float(tr.get("last_loss", 2.9)), float(tr.get("hist_acc", 0.0))])
	else:
		var income = 0.0
		for m in Sim.models:
			if m.status == "deployed":
				income += Sim.model_income(m)
		lines.append("зал %.0f°C · поток $%.1f/сек" % [Sim.hall_temp(a), income])
	wall_lbl.text = "\n".join(lines)

# ---------- ввод ----------
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k = (event as InputEventKey).keycode
		if k == KEY_F:
			_toggle_mode()
		elif k == KEY_H:
			if ui and ui.is_open():
				ui.close_gui()
			elif seat_active:
				ui.open_gui("home", -1)
			else:
				ui.toast("GUI — на ноутбуке в гараже [E]")
		elif k == KEY_E and mode == "walk" and (ui == null or not ui.is_open()):
			_try_interact()
		elif k >= KEY_1 and k <= KEY_9 and mode == "walk" and (ui == null or not ui.is_open()):
			var idx = k - KEY_1
			var st = Sim.storage_list()
			if idx < st.size():
				ui.sel_storage_idx = idx
				ui.toast("Выбран: " + str(st[idx].name))
		elif k == KEY_R and mode == "walk" and (ui == null or not ui.is_open()):
			var info = _interactable_info(_ray(walk_cam.global_position, walk_cam.global_position + -walk_cam.global_transform.basis.z * 4.5))
			if str(info[0]) == "slot":
				ui.open_gui("racks", int(info[1]) / 6)
			elif str(info[0]) == "rack":
				ui.open_gui("racks", int(info[1]))
		elif k == KEY_ESCAPE:
			if ui and ui.is_open():
				ui.close_gui()
			elif mode == "walk":
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseMotion and mode == "walk" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm = event as InputEventMouseMotion
		mouse_dx += mm.relative.x
		mouse_dy += mm.relative.y
	if mode == "orbit":
		if event is InputEventMouseButton:
			var mb = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				dragging = mb.pressed
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				orbit_dist = clampf(orbit_dist - 2.0, 7.0, 34.0)
				_apply_orbit()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				orbit_dist = clampf(orbit_dist + 2.0, 7.0, 34.0)
				_apply_orbit()
		elif event is InputEventMouseMotion and dragging:
			var mm2 = event as InputEventMouseMotion
			orbit_yaw -= mm2.relative.x * 0.005
			orbit_pitch = clampf(orbit_pitch + mm2.relative.y * 0.004, 0.18, 1.45)
			_apply_orbit()

func _unhandled_input(event: InputEvent) -> void:
	if mode == "orbit" and event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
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
		var has_shot = false
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--shot"):
				has_shot = true
		if not has_shot:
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
	var space = get_world_3d().direct_space_state
	var q = PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	q.collide_with_bodies = true
	return space.intersect_ray(q)

func _interactable_info(hit: Dictionary) -> Array:
	if hit.is_empty():
		return ["", -1]
	var col = hit.collider
	if col is CollisionObject3D and (col as CollisionObject3D).has_meta("kind"):
		var co = col as CollisionObject3D
		return [str(co.get_meta("kind")), int(co.get_meta("index", -1))]
	return ["", -1]

func _try_interact() -> void:
	var from = walk_cam.global_position
	var to = from + -walk_cam.global_transform.basis.z * 4.5
	var info = _interactable_info(_ray(from, to))
	var kind = str(info[0])
	var idx = int(info[1])
	if kind == "slot":
		var rack = idx / 6
		var slot = idx % 6
		var srv = Sim.server_at(rack, slot)
		if not srv.is_empty():
			var nm = str(srv.name)
			Sim.uninstall_server(int(srv.id))
			ui.toast(nm + " снят на склад")
		else:
			var storage = Sim.storage_list()
			if storage.is_empty():
				ui.toast("Склад пуст — собери сервер в мастерской")
				ui.open_gui("shop", -1)
			else:
				ui.sel_storage_idx = clampi(ui.sel_storage_idx, 0, storage.size() - 1)
				var pick: Dictionary = storage[ui.sel_storage_idx]
				if Sim.install_server(int(pick.id), rack, slot):
					ui.sel_rack = rack
		return
	if kind == "door":
		_try_door(idx)
		return
	if kind == "parts":
		var pnode = ui.get("panels")
		if pnode:
			pnode.set("shop_sub", "parts")
		ui.open_gui("shop", -1)
		return
	if kind == "laptop":
		_laptop_seat()
	elif kind == "shop":
		ui.open_gui("shop", -1)
	elif kind == "lab":
		ui.open_gui("lab", -1)
	elif kind == "rack":
		ui.open_gui("racks", idx)

func _try_door(idx: int) -> void:
	if idx == 1:
		if door1_open:
			ui.toast("Ворота в мастерскую уже открыты")
		elif Sim.stage >= 1:
			door1_open = true
			_open_door(door1)
			ui.toast("Ворота в мастерскую открыты")
		else:
			ui.toast("Ворота заперты: нужно помещение «Мастерская» — ноутбук → Серверы → Зал ($15 000)")
	elif idx == 2:
		if door2_open:
			ui.toast("Ворота в зал уже открыты")
		elif Sim.stage >= 2:
			door2_open = true
			_open_door(door2)
			ui.toast("Ворота в зал открыты")
		else:
			ui.toast("Ворота заперты: нужно помещение «Зал» — ноутбук → Серверы → Зал ($120 000)")

func _pick_at_screen(screen_pos: Vector2) -> void:
	if ui and ui.is_open():
		return
	var from = orbit_cam.project_ray_origin(screen_pos)
	var to = from + orbit_cam.project_ray_normal(screen_pos) * 80.0
	var info = _interactable_info(_ray(from, to))
	var kind = str(info[0])
	var idx = int(info[1])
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
	elif kind == "parts":
		var pnode2 = ui.get("panels")
		if pnode2:
			pnode2.set("shop_sub", "parts")
		ui.open_gui("shop", -1)

func _update_prompt() -> void:
	if ui == null or ui.is_open():
		return
	var from = walk_cam.global_position
	var to = from + -walk_cam.global_transform.basis.z * 4.5
	var info = _interactable_info(_ray(from, to))
	var kind = str(info[0])
	var idx = int(info[1])
	if kind == "":
		ui.set_prompt("")
	elif kind == "slot":
		var rack = idx / 6
		var slot = idx % 6
		var srv = Sim.server_at(rack, slot)
		if not srv.is_empty():
			ui.set_prompt("[E] Снять «%s» · %.0f°C    [R] — стойка R-%d" % [str(srv.name), float(srv.temp), rack + 1])
		elif rack >= int(Sim.STAGE_RACKS[Sim.stage]) or idx >= Sim.slots_cap():
			ui.set_prompt("Нет питания — расширь помещение (Серверы → Зал)")
		else:
			var storage = Sim.storage_list()
			if storage.is_empty():
				ui.set_prompt("[E] Слот R-%d/%d пуст · склад пуст" % [rack + 1, slot + 1])
			else:
				ui.sel_storage_idx = clampi(ui.sel_storage_idx, 0, storage.size() - 1)
				ui.set_prompt("[E] Поставить «%s» → R-%d слот %d    (1-9 выбор, R стойка)" % [str(storage[ui.sel_storage_idx].name), rack + 1, slot + 1])
	elif kind == "rack":
		ui.set_prompt("[E] Стойка R-%d — открыть" % (idx + 1))
	elif kind == "laptop":
		ui.set_prompt("[E] Ноутбук — открыть GUI")
	elif kind == "door":
		if idx == 1:
			ui.set_prompt("[E] Ворота в мастерскую" if Sim.stage >= 1 else "Ворота закрыты — нужна «Мастерская» $15 000 (Серверы → Зал)")
		else:
			ui.set_prompt("[E] Ворота в зал" if Sim.stage >= 2 else "Ворота закрыты — нужен «Зал» $120 000 (Серверы → Зал)")
	elif kind == "parts":
		ui.set_prompt("[E] Стол сборки ПК — магазин комплектующих и сборка")
	else:
		ui.set_prompt("[E] " + ("терминал обучения" if kind == "lab" else "верстак / терминал сборки"))

# ---------- посадка к ноутбуку ----------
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
	var ty = TAU * roundf(player.rotation.y / TAU)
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
	var ty2 = player.rotation.y + wrapf(seat_saved_yaw - player.rotation.y, -PI, PI)
	seat_tween = create_tween()
	seat_tween.set_parallel(true)
	seat_tween.tween_property(player, "global_position", seat_saved_pos, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	seat_tween.tween_property(player, "rotation:y", ty2, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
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

# ---------- скриншоты и тест ----------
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
	var img = get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
		print("[SHOT] saved ", path)
	get_tree().quit()

func _run_test_sim() -> void:
	print("[TEST] start money=", int(Sim.money), " servers=", Sim.servers.size(), " stage=", Sim.stage)
	Sim.money = maxf(Sim.money, 200000.0)
	Sim.buy_preset("gpu2")
	var st = Sim.storage_list()
	if not st.is_empty():
		Sim.install_first_free(int(st[0].id))
	print("[TEST] after buy+install installed=", Sim.installed_count())
	var sel = {"gpu": "rtx4", "cpu": "c64", "ram": "r512", "nvme": "nv2", "cool": "air", "net": "eth25", "psu": "none", "chip_count": 1}
	Sim.build_custom(sel)
	print("[TEST] custom servers=", Sim.servers.size())
	for pk in ["case_atx", "mb_b650", "pcpu_8", "gpu_4070", "pram_32", "pram_32", "ppsu_750", "pcool_air", "pnvme_2", "pcable"]:
		Sim.buy_part(pk)
	var assembled: bool = Sim.assemble_pc(Sim.parts_sel_default())
	print("[TEST] parts pc assembled=", assembled, " servers=", Sim.servers.size())
	if assembled:
		var pst = Sim.storage_list()
		if not pst.is_empty():
			Sim.install_first_free(int(pst[pst.size() - 1].id))
	Sim.rent_toggle("aws_g6")
	print("[TEST] rent tf=", int(Sim.rent_tf), " ram=", int(Sim.rent_ram_gb()))
	Sim.stage_up()
	print("[TEST] stage=", Sim.stage)
	Sim.rp = maxi(Sim.rp, 60)
	Sim.buy_research("chip_design")
	Sim.fab_build("gpu", "n7", "M")
	print("[TEST] fab chips=", Sim.fab_chips.size())
	var cfg = {"type": "chat", "params_b": 0.001, "tokens_b": 0.02, "dataset": "wiki", "arch": "rnn", "precision": "bf16", "lr": "std", "batch": "std"}
	var ok = Sim.start_training(cfg)
	print("[TEST] train started=", ok, " work=", int(Sim.training.get("work", 0)) if ok else -1)
	var guard = 0
	while not Sim.training.is_empty() and guard < 3000:
		Sim.tick(0.1)
		guard += 1
	print("[TEST] models=", Sim.models.size(), " score=", (Sim.models[0].score if not Sim.models.is_empty() else -1))
	if not Sim.models.is_empty():
		Sim.deploy_model(int(Sim.models[0].id))
		for i in range(50):
			Sim.tick(0.1)
		print("[TEST] income/s=", Sim.model_income(Sim.models[0]), " money=", int(Sim.money))
	if ui:
		for tab in ["home", "shop", "racks", "lab", "models", "research", "orders"]:
			ui.open_gui(tab, 0)
			print("[TEST] ui tab=", tab)
		var panels_node = ui.get("panels")
		if panels_node:
			for sub in ["builder", "chipfab", "storage", "hall", "parts", "presets"]:
				panels_node.set("shop_sub", sub)
				ui.open_gui("shop", 0)
				print("[TEST] ui shop=", sub)
		ui.close_gui()
		print("[TEST] ui closed=", not ui.is_open())
	print("[TEST] OK")
