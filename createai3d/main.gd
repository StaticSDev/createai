extends Node3D
## CreateAI 3D — дата-центр от первого лица / с орбитальной камерой.
## Строй серверы, обучай нейронки на своём кластере, деплой, исследуй, выполняй заказы.

# ============ ДАННЫЕ ============
const SERVER_TYPES := {
	"gpu1": {"name": "GPU-узел RTX 4090 ×4", "cost": 4500, "power": 2.6, "tflops": 330.0, "heat": 1.0, "tag": "gpu", "desc": "Четыре народных карты. Дёшево, горячо, сердито."},
	"gpu2": {"name": "H100-кластер ×8 NVLink", "cost": 26000, "power": 8.5, "tflops": 1650.0, "heat": 1.5, "tag": "gpu", "desc": "Серьёзный машинный зал в одной стойке. Требует охлаждения."},
	"gpu3": {"name": "TPU Pod v5p", "cost": 95000, "power": 15.0, "tflops": 4400.0, "heat": 1.25, "tag": "gpu", "req": "distributed", "req_text": "нужно исследование «Распределённое обучение»", "desc": "Монстр для больших моделей. Обучает в разы быстрее."},
	"cpu": {"name": "Data-узел 128 ядер + 1 ТБ RAM", "cost": 1900, "power": 0.9, "tflops": 25.0, "heat": 0.25, "tag": "data", "desc": "Готовит датасеты. Каждый такой узел: +20% к скорости обучения."},
	"store": {"name": "NVMe-хранилище · 400 ТБ", "cost": 3200, "power": 0.6, "tflops": 0.0, "heat": 0.1, "tag": "store", "desc": "Качество моделей растёт: +4% за узел (до +28%)."},
	"cool": {"name": "Чиллер + кондиционеры зала", "cost": 2400, "power": 1.3, "tflops": 0.0, "heat": 0.0, "cool": 14.0, "tag": "cool", "desc": "Снимает ~14°C с зала под нагрузкой. Ставь до пожара."},
	"gen": {"name": "Генератор + линия 10 кВт", "cost": 5200, "power": 0.0, "tflops": 0.0, "heat": 0.0, "power_cap": 10.0, "tag": "power", "desc": "+10 кВт к электрической мощности зала."},
	"net": {"name": "InfiniBand-сеть 400 Гбит/с", "cost": 7200, "power": 0.7, "tflops": 0.0, "heat": 0.05, "tag": "net", "desc": "Синхронизация узлов без тормозов: +15% к обучению за штуку (до +60%)."},
}
const MODEL_TYPES := {
	"chat": {"name": "Чат-бот", "price": 1.0},
	"code": {"name": "Генератор кода", "price": 1.25},
	"image": {"name": "Генератор изображений", "price": 1.5},
	"voice": {"name": "Синтез голоса", "price": 1.1},
	"analyst": {"name": "Аналитик данных", "price": 1.35},
}
const SIZES := {
	"nano": {"label": "0.1B · Nano", "b": 0.1, "work": 45.0, "build": 400},
	"small": {"label": "1B · Small", "b": 1.0, "work": 190.0, "build": 2500},
	"medium": {"label": "7B · Medium", "b": 7.0, "work": 850.0, "build": 14000},
	"large": {"label": "70B · Large", "b": 70.0, "work": 5200.0, "build": 90000, "req": "moe", "req_text": "нужно исследование «Mixture of Experts»"},
	"huge": {"label": "1T · Huge", "b": 1000.0, "work": 30000.0, "build": 800000, "req": "gen4", "req_text": "нужно исследование «Gen4: Diffusion + SSM»"},
	"colossus": {"label": "10T · Colossus", "b": 10000.0, "work": 150000.0, "build": 6000000, "req": "gen5", "req_text": "нужно исследование «Gen5: AGI-прототип»"},
	"planet": {"label": "100T · Planet", "b": 100000.0, "work": 900000.0, "build": 60000000, "req": "planet_scale", "req_text": "нужно исследование «Планетарный масштаб»"},
}
const DATASETS := {
	"web": {"name": "Веб-скрейп · 2 ТБ мусора", "q": 0.62, "mult": 0.8, "cost": 150},
	"wiki": {"name": "Курируемый корпус · Вики+книги", "q": 0.84, "mult": 1.0, "cost": 900},
	"synth": {"name": "Синтетика от учителя", "q": 0.95, "mult": 1.25, "cost": 4200},
}
const GPU_OPTS := {
	"none": {"name": "Без GPU (CPU-only)", "short": "CPU-only", "cost": 0, "tf": 25.0, "power": 0.3, "heat": 0.08, "kind": "cpu"},
	"rtx2": {"name": "RTX 4090 ×2", "short": "RTX4090×2", "cost": 2200, "tf": 165.0, "power": 1.3, "heat": 0.55, "kind": "gpu"},
	"rtx4": {"name": "RTX 4090 ×4", "short": "RTX4090×4", "cost": 4200, "tf": 330.0, "power": 2.6, "heat": 1.0, "kind": "gpu"},
	"rtx8": {"name": "RTX 4090 ×8", "short": "RTX4090×8", "cost": 8200, "tf": 660.0, "power": 5.0, "heat": 1.6, "kind": "gpu"},
	"h1004": {"name": "H100 ×4 NVLink", "short": "H100×4", "cost": 16000, "tf": 820.0, "power": 4.2, "heat": 1.25, "kind": "gpu"},
	"h1008": {"name": "H100 ×8 NVLink", "short": "H100×8", "cost": 30000, "tf": 1650.0, "power": 8.5, "heat": 1.9, "kind": "gpu"},
	"tpu1": {"name": "TPU v5e ×1", "short": "TPU×1", "cost": 14000, "tf": 700.0, "power": 3.0, "heat": 0.9, "kind": "tpu", "req": "distributed"},
	"tpu4": {"name": "TPU Pod ×4", "short": "TPU×4", "cost": 52000, "tf": 2800.0, "power": 9.0, "heat": 1.6, "kind": "tpu", "req": "tpu_fabric"},
}
const CPU_OPTS := {
	"c4": {"name": "CPU 4 ядра", "cost": 120, "cores": 4, "power": 0.15},
	"c16": {"name": "CPU 16 ядер", "cost": 300, "cores": 16, "power": 0.3},
	"c64": {"name": "CPU 64 ядра", "cost": 1100, "cores": 64, "power": 0.7},
	"c128": {"name": "CPU 128 ядер", "cost": 2400, "cores": 128, "power": 1.2},
}
const RAM_OPTS := {
	"r128": {"name": "RAM 128 ГБ", "cost": 250, "gb": 128, "power": 0.1},
	"r512": {"name": "RAM 512 ГБ", "cost": 900, "gb": 512, "power": 0.2},
	"r2048": {"name": "RAM 2 ТБ", "cost": 3200, "gb": 2048, "power": 0.5},
	"r8192": {"name": "RAM 8 ТБ", "cost": 11000, "gb": 8192, "power": 1.2},
}
const NVME_OPTS := {
	"nv0": {"name": "NVMe нет", "cost": 0, "tb": 0, "power": 0.0},
	"nv2": {"name": "NVMe 2 ТБ", "cost": 350, "tb": 2, "power": 0.05},
	"nv8": {"name": "NVMe 8 ТБ", "cost": 1200, "tb": 8, "power": 0.1},
	"nv32": {"name": "NVMe 32 ТБ", "cost": 4200, "tb": 32, "power": 0.25},
	"nv128": {"name": "NVMe 128 ТБ", "cost": 14000, "tb": 128, "power": 0.6},
}
const COOL_OPTS := {
	"air": {"name": "Воздух (вентиляторы)", "cost": 0, "heat_mult": 1.0, "cool_bonus": 0.0, "power": 0.0},
	"liquid": {"name": "Жидкостное (СЖО)", "cost": 1800, "heat_mult": 0.55, "cool_bonus": 4.0, "power": 0.4, "req": "liquid_ops"},
	"immersion": {"name": "Иммерсионное", "cost": 4500, "heat_mult": 0.3, "cool_bonus": 9.0, "power": 0.9, "req": "gen4"},
}
const NET_OPTS := {
	"none": {"name": "Встроенный Ethernet", "cost": 0, "bonus": 0.0, "power": 0.05},
	"eth25": {"name": "25 Гбит/с", "cost": 300, "bonus": 0.05, "power": 0.15},
	"ib400": {"name": "InfiniBand 400 Гбит/с", "cost": 6500, "bonus": 0.15, "power": 0.7},
}
const PSU_OPTS := {
	"none": {"name": "Обычное питание", "cost": 0, "kw": 0.0},
	"line10": {"name": "Линия +10 кВт в зал", "cost": 2000, "kw": 10.0},
}
const ARCHS := {
	"rnn": {"name": "Gen1 · MLP/RNN", "work": 0.7, "quality": 0.92, "income": 0.7, "req": ""},
	"transformer": {"name": "Gen2 · Transformer", "work": 1.0, "quality": 1.0, "income": 1.0, "req": "gen2"},
	"moe": {"name": "Gen3 · Mixture of Experts", "work": 1.3, "quality": 1.03, "income": 1.6, "req": "moe"},
	"diffusion": {"name": "Gen4 · Diffusion + SSM", "work": 1.5, "quality": 1.08, "income": 1.9, "req": "gen4"},
	"agi": {"name": "Gen5 · AGI-прототип", "work": 2.2, "quality": 1.12, "income": 2.6, "req": "gen5"},
}
const LR_OPTS := {
	"low": {"name": "LR низкий ×0.55 (бережный)", "speed": 0.55, "q": 1.05},
	"std": {"name": "LR стандартный ×1.0", "speed": 1.0, "q": 1.0},
	"high": {"name": "LR высокий ×1.65 (рисковый)", "speed": 1.65, "q": 0.94},
}
const BATCH_OPTS := {
	"small": {"name": "Батч малый (точно, медленно)", "speed": 0.8, "q": 1.04},
	"std": {"name": "Батч стандартный", "speed": 1.0, "q": 1.0},
	"large": {"name": "Батч большой (быстро, грубее)", "speed": 1.25, "q": 0.96},
}
const RAM_REQ := {"nano": 0, "small": 512, "medium": 2048, "large": 8192, "huge": 32768, "colossus": 262144, "planet": 2097152}
const WORKER_ROLES := {
	"ml": {"name": "ML-инженер", "base_cost": 1200, "desc": "+8% скорость обучения и +1% качества за уровень. Качается на обучениях."},
	"devops": {"name": "DevOps", "base_cost": 900, "desc": "-1.5°C в зале за уровень, перегревы реже. Качается на заказах."},
	"data": {"name": "Data Scientist", "base_cost": 1000, "desc": "+1.5% качества моделей за уровень. Качается на обучениях."},
	"sales": {"name": "Продакт", "base_cost": 800, "desc": "+6% дохода моделей за уровень. Качается на деплоях и заказах."},
}
const BRANCHES := {"compute": "ВЫЧИСЛЕНИЯ", "efficiency": "ЭФФЕКТИВНОСТЬ", "arch": "АРХИТЕКТУРА МОДЕЛЕЙ", "data": "ДАННЫЕ", "commerce": "КОММЕРЦИЯ"}
const RENT_OPTS := {
	"r100": {"name": "Облако 100 TF", "tf": 100.0, "rate": 0.5},
	"r500": {"name": "Облако 500 TF", "tf": 500.0, "rate": 2.0},
	"r2500": {"name": "Облако 2500 TF", "tf": 2500.0, "rate": 9.0},
	"r12000": {"name": "Облако 12000 TF", "tf": 12000.0, "rate": 40.0},
}
const FAB_NODES := {
	"n7": {"name": "7 нм", "tf_mult": 1.0, "cost_mult": 1.0, "pow_mult": 1.0},
	"n5": {"name": "5 нм", "tf_mult": 1.3, "cost_mult": 1.6, "pow_mult": 0.85, "req": "fab5"},
	"n3": {"name": "3 нм", "tf_mult": 1.75, "cost_mult": 2.6, "pow_mult": 0.7, "req": "fab3"},
	"n2": {"name": "2 нм", "tf_mult": 2.3, "cost_mult": 4.2, "pow_mult": 0.55, "req": "fab2"},
}
const FAB_SCALES := {
	"S": {"name": "S", "cores": 64, "mem": 16},
	"M": {"name": "M", "cores": 128, "mem": 64},
	"L": {"name": "L", "cores": 512, "mem": 256},
	"XL": {"name": "XL", "cores": 2048, "mem": 1024},
}
const STAGE_NAMES := ["Гараж", "Мастерская", "Зал", "Кампус", "Мегацентр"]
const STAGE_CAPS := [12, 36, 108, 216, 432]
const STAGE_RACKS := [2, 6, 18, 18, 18]
const STAGE_COSTS := [15000, 120000, 900000, 6000000]
const RESEARCH := {
	"chip_design": {"name": "Свои чипы", "cost": 8, "branch": "compute", "req": "", "desc": "Открывает фабрику чипов: свои GPU/CPU/RAM на 7 нм."},
	"attention": {"name": "FlashAttention-2", "cost": 6, "branch": "compute", "req": "", "desc": "+25% к скорости обучения."},
	"distributed": {"name": "Распределённое обучение", "cost": 12, "branch": "compute", "req": "attention", "desc": "Разблокирует TPU в конструкторе. Если GPU ≥3 — ещё +30% к скорости."},
	"tpu_fabric": {"name": "TPU-фабрика", "cost": 22, "branch": "compute", "req": "distributed", "desc": "TPU Pod ×4 в конструкторе и +30% к скорости при установленном TPU."},
	"fab5": {"name": "Фаб 5 нм", "cost": 16, "branch": "compute", "req": "chip_design", "desc": "Техпроцесс 5 нм для своих чипов."},
	"fab4": {"name": "Фаб 4 нм", "cost": 24, "branch": "compute", "req": "fab5", "desc": "Техпроцесс 4 нм для своих чипов."},
	"fab3": {"name": "Фабрика 3 нм", "cost": 34, "branch": "compute", "req": "fab4", "desc": "Собственные чипы по техпроцессу 3 нм в фабрике вкладки «Серверы»."},
	"fab2": {"name": "Фабрика 2 нм", "cost": 40, "branch": "compute", "req": "fab3", "desc": "Собственные чипы по техпроцессу 2 нм — максимум производительности."},
	"quant": {"name": "Квантование INT4", "cost": 10, "branch": "efficiency", "req": "", "desc": "GPU едят на 20% меньше энергии, доход от деплоя +15%."},
	"fp8": {"name": "FP8-ядра", "cost": 18, "branch": "efficiency", "req": "quant", "desc": "Ещё −15% энергии и +10% к доходу моделей."},
	"liquid_ops": {"name": "СЖО-инфраструктура", "cost": 16, "branch": "efficiency", "req": "quant", "desc": "Жидкостное охлаждение в конструкторе. Зал на 4°C холоднее."},
	"autotune": {"name": "Авто-тюнинг охлаждения", "cost": 7, "branch": "efficiency", "req": "liquid_ops", "desc": "Температура зала на 6°C ниже при той же нагрузке."},
	"gen2": {"name": "Gen2: Transformer", "cost": 8, "branch": "arch", "req": "", "desc": "Открывает архитектуру Transformer (Gen2) в лаборатории."},
	"lora": {"name": "LoRA и дообучение", "cost": 8, "branch": "arch", "req": "gen2", "desc": "+6% к качеству моделей, дообучение эффективнее."},
	"moe": {"name": "Gen3: Mixture of Experts", "cost": 20, "branch": "arch", "req": "gen2", "desc": "Открывает Gen3 MoE. Старым моделям: доход +80%."},
	"gen4": {"name": "Gen4: Diffusion + SSM", "cost": 34, "branch": "arch", "req": "moe", "desc": "Открывает Gen4 (+качество, +доход) и иммерсионное охлаждение."},
	"gen5": {"name": "Gen5: AGI-прототип", "cost": 60, "branch": "arch", "req": "gen4", "desc": "Открывает Gen5: двойной доход, максимум качества, вдвое дольше обучение."},
	"planet_scale": {"name": "Планетарный масштаб", "cost": 50, "branch": "arch", "req": "gen5", "desc": "Открывает обучение моделей класса 100T параметров."},
	"data_pipe": {"name": "Дата-пайплайны", "cost": 9, "branch": "data", "req": "", "desc": "+4% к качеству всех моделей."},
	"synth_gen": {"name": "Синтетическая генерация данных", "cost": 14, "branch": "data", "req": "data_pipe", "desc": "Синтетический датасет качественнее (+3%) и на 30% дешевле."},
	"pricing": {"name": "Динамическое ценообразование", "cost": 9, "branch": "commerce", "req": "", "desc": "+25% к доходу всех задеплоенных моделей."},
	"enterprise": {"name": "Enterprise-продажи", "cost": 16, "branch": "commerce", "req": "pricing", "desc": "Награды по заказам клиентов +50%."},
	"viral": {"name": "Виральность", "cost": 14, "branch": "commerce", "req": "pricing", "desc": "Пользователи растут на 50% быстрее."},
}


const TIERS := [
	{"at": 0.0, "name": "ГАРАЖ"},
	{"at": 15000.0, "name": "СТАРТАП"},
	{"at": 80000.0, "name": "ДАТА-ЦЕНТР"},
	{"at": 400000.0, "name": "КЛАСТЕРНЫЙ МАГНАТ"},
	{"at": 2000000.0, "name": "ГИПЕРМАСШТАБ"},
	{"at": 10000000.0, "name": "КОРПОРАЦИЯ ИИ"},
]
const COL_AMBER := Color(0.91, 0.64, 0.24)
const COL_TEAL := Color(0.44, 0.83, 0.75)
const COL_RED := Color(0.95, 0.42, 0.32)
const COL_GREEN := Color(0.62, 0.77, 0.42)
const SAVE_PATH := "user://createai3d_save.json"
const GLB_RACK := preload("res://assets/rack_cabinet.glb")
const GLB_UNIT := preload("res://assets/server_unit.glb")
const GLB_TERMINAL := preload("res://assets/terminal.glb")
const GLB_GEN := preload("res://assets/generator.glb")
const GLB_AC := preload("res://assets/ac_unit.glb")
const GLB_DRONE := preload("res://assets/drone.glb")
const GLB_LAPTOP := preload("res://assets/laptop.glb")
const SCREEN_TEX := preload("res://assets/screen_gui.png")

class Chart:
	extends Control
	var pts: Array = [] # Vector3(progress, loss01, acc01)
	var ghost := false
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.06, 0.07, 0.08))
		for i in range(1, 4):
			var y := size.y * float(i) / 4.0
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.23, 0.25, 0.29))
		var font := get_theme_default_font()
		draw_string(font, Vector2(8, 16), "loss", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_AMBER)
		draw_string(font, Vector2(52, 16), "accuracy", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_TEAL)
		if pts.size() < 2 and not ghost:
			draw_string(font, Vector2(10, size.y * 0.6), "график появится во время обучения", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.6, 0.65))
			return
		_draw_line(0, COL_AMBER)
		_draw_line(1, COL_TEAL)
	func _draw_line(idx: int, col: Color) -> void:
		if ghost:
			col.a = 0.45
		var prev := Vector2.ZERO
		for i in pts.size():
			var p: Vector3 = pts[i]
			var v: float = p.y if idx == 0 else p.z
			var cur := Vector2(p.x * size.x, size.y - 6.0 - clampf(v, 0.0, 1.0) * (size.y - 14.0))
			if i > 0:
				draw_line(prev, cur, col, 2.0)
			prev = cur

# ============ СОСТОЯНИЕ ============
var money := 12000.0
var rp := 0
var slots := 6
var power_cap := 14.0
var servers: Array = [{"type": "gpu1", "temp": 34.0}, {"type": "cpu", "temp": 31.0}] # {"type": String, "temp": float}
var models: Array = [] # {"id","name","type","size","data","epochs","score","status","users","earned"}
var research := {}
var contracts: Array = []
var training := {}
var sel_tab := "home"
var sel_type := "chat"
var sel_size := "nano"
var sel_data := "wiki"
var sel_epochs := 3
var sel_arch := "rnn"
var sel_lr := "std"
var sel_batch := "std"
var sel_gpu := "rtx4"
var sel_cpu := "c64"
var sel_ram := "r512"
var sel_nvme := "nv2"
var sel_cool := "air"
var sel_net := "eth25"
var sel_psu := "none"
var workers: Array = []
var focus_rack := -1
var sel_rack := 0
var rack_search := ""
var rack_filter := "all"
var lab_bar: PanelContainer
var lab_start_btn: Button
var models_bar: PanelContainer
var models_summary_lbl: Label
var seg_groups := {}
var arch_detail_lbl: Label
var hyper_detail_lbl: Label
var forecast_lbl: Label
var forecast_bar: ProgressBar
var check_labels := {}
var epoch_slider: HSlider
var models_filter := "all"
var models_filter_btns := {}
var pending_delete_id := -1
var gui_theme: Theme
var hotbar_box: HBoxContainer
var hotbar_panel: PanelContainer
var sel_storage := 0
var seat_active := false
var seating := false
var seat_tween: Tween
var seat_saved_pos := Vector3.ZERO
var seat_saved_yaw := 0.0
var seat_saved_pitch := 0.0
var stage := 0
var _loaded_had_stage := false
var rent_tf := 0.0
var rent_until := 0.0
var sel_rent_key := "r500"
var fab_chips: Array = []
var fab_rd := {}
var sel_fab_kind := "gpu"
var sel_fab_node := "n7"
var sel_fab_scale := "L"
var sel_chip_count := 1
var cabinet_covers: Array = []
var stage_fence_wide: MeshInstance3D
var stage_fence_narrow: MeshInstance3D
var stage_fence_rowb: MeshInstance3D
var shop_sub := "presets"
var research_branch_f := "all"
var look_yaw := 0.0
var look_pitch := 0.0
var smooth_yaw := 0.0
var smooth_pitch := 0.0
var mouse_dx := 0.0
var mouse_dy := 0.0
var bob_phase := 0.0
var bob_weight := 0.0
var pending_delete_until := 0.0
var ambient_hot := 0.0
var hot_until := 0.0
var game_time := 0.0
var next_contract_at := 25.0
var uid_counter := 1
var logs: Array = []

# ============ УЗЛЫ ============
var player: CharacterBody3D
var head: Node3D
var walk_cam: Camera3D
var orbit_cam: Camera3D
var mode := "orbit" # orbit | walk
var orbit_yaw := 0.0
var orbit_pitch := 0.68
var orbit_dist := 18.0
var orbit_target := Vector3(0, 1.2, -1)
var dragging := false
var panel_open := true
var slot_plates: Array = [] # MeshInstance3D по глобальным слотам
var slot_plate_mats: Array = []
var slot_led_mats: Array = [] # Array of Array[StandardMaterial3D]
var slot_led_base: Array = [] # Array of Array[Color]
var slot_unit_nodes: Array = [] # инстансы server_unit.glb по слотам
var slot_face_mats: Array = [] # уникальные материалы Face по слотам (красятся по температуре)
var gen_props: Array = [] # инстансы генераторов в зале
var ac_props: Array = [] # инстансы кондиционеров на стене
var drones: Array = [] # патрульные дроны {"node","t","speed","phase","rx","rz","y"}
var toast_lbl: Label
var toast_until := 0.0
var st_btn: StyleBoxFlat
var st_btn_hover: StyleBoxFlat
var st_btn_pressed: StyleBoxFlat
var st_btn_disabled: StyleBoxFlat
var st_btn_primary: StyleBoxFlat
var st_btn_primary_hover: StyleBoxFlat
var st_btn_primary_pressed: StyleBoxFlat
var lbl_panel_title: Label
var wall_lbl: Label3D
var lbl_money: Label
var lbl_tf: Label
var lbl_power: Label
var lbl_income: Label
var lbl_rp: Label
var lbl_tier: Label
var tier_fill: ProgressBar
var lbl_temp: Label
var prompt_lbl: Label
var hint_lbl: Label
var train_status_lbl: Label
var train_bar: ProgressBar
var train_metrics_lbl: Label
var log_rt: RichTextLabel
var panel_root: PanelContainer
var panel_box: VBoxContainer
var tab_buttons := {}
var chart: Chart
var lab_est_lbl: Label
var epoch_val_lbl: Label
var tick_acc := 0.0
var blink_on := true
var test_mode := false
var panel_scroll: ScrollContainer
var backdrop: ColorRect
var _icon_cache := {}

func _ready() -> void:
	randomize()
	_build_environment()
	_build_hall()
	_build_player()
	_build_ui()
	_load_save()
	_normalize_servers()
	if logs.is_empty():
		log_line("CreateAI 3D запущен. Стартуем в гараже: $12 000, RTX-узел и data-узел.", "#ffcf87")
		log_line("F — режим от первого лица · E — действие · H — окно · мышь+колесо — орбита")
	_sync_all_slots()
	_refresh_top()
	_rebuild_panel()
	_update_train_ui()
	_toggle_mode()
	_refresh_hotbar()
	var user_args := OS.get_cmdline_user_args()
	for a in user_args:
		if a.begins_with("--shot="):
			_take_shot(a.trim_prefix("--shot="))
	if user_args.has("--bench"):
		_run_bench()
	if user_args.has("--test-sim"):
		_run_test_sim()
		get_tree().quit()

# ============ ПОСТРОЕНИЕ ЗАЛА ============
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
	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.004
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.65
	sun.shadow_enabled = true
	sun.light_color = Color(0.85, 0.88, 0.92)
	add_child(sun)
	for lp in [Vector3(-9, 6.4, -1), Vector3(9, 6.4, -1), Vector3(-9, 6.4, -8), Vector3(9, 6.4, 5)]:
		var o := OmniLight3D.new()
		o.position = lp
		o.light_color = Color(1.0, 0.85, 0.6)
		o.light_energy = 1.3
		o.omni_range = 17.0
		add_child(o)

func cyl_mesh(pos: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	mi.mesh = cm
	mi.position = pos
	if material:
		mi.material_override = material
	add_child(mi)
	return mi

func _find_node(root: Node, nm: String) -> Node:
	if root.name == nm:
		return root
	for ch in root.get_children():
		var r := _find_node(ch, nm)
		if r:
			return r
	return null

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
	# гаражная зона на старте: перегородка с открытым проёмом по центру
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
		var tire := cyl_mesh(Vector3(5.5, 0.45, 10.6 + float(ti) * 0.85), 0.45, 0.3, _mat(Color(0.05, 0.05, 0.05), 0.95))
		tire.rotation.z = PI / 2.0
	var fence_mat := _mat(Color(0.55, 0.32, 0.08), 0.7, 0.2, COL_AMBER, 0.4)
	stage_fence_wide = _box(self, Vector3(3.5, 0.55, -7.0), Vector3(29, 1.1, 0.15), fence_mat, "fence_wide")
	stage_fence_narrow = _box(self, Vector3(11.5, 0.55, -7.0), Vector3(13, 1.1, 0.15), fence_mat, "fence_narrow")
	stage_fence_rowb = _box(self, Vector3(0, 0.55, 5.3), Vector3(36, 1.1, 0.15), fence_mat, "fence_rowb")
	# световые полосы вдоль прохода
	var strip_mat := _mat(Color(0.08, 0.2, 0.18), 0.6, 0.0, COL_TEAL, 1.6)
	_box(self, Vector3(0, 0.06, -5.2), Vector3(36, 0.06, 0.18), strip_mat, "strip1")
	_box(self, Vector3(0, 0.06, 3.2), Vector3(36, 0.06, 0.18), strip_mat, "strip2")
	# балки потолка и светильники
	var beam_mat := _mat(Color(0.16, 0.18, 0.2), 0.8, 0.4)
	var lamp_mat := _mat(Color(0.9, 0.8, 0.55), 0.5, 0.0, Color(1.0, 0.82, 0.5), 1.3)
	for i in range(6):
		var z := -11.0 + float(i) * 4.4
		_box(self, Vector3(0, 7.7, z), Vector3(36, 0.3, 0.45), beam_mat, "beam")
		for x in [-8.0, 0.0, 8.0]:
			_box(self, Vector3(x, 7.35, z), Vector3(2.6, 0.1, 0.35), lamp_mat, "lamp")
	# ряды стоек: GLB-модели из Blender (кабинет + юниты по слотам)
	var row_a_z := -8.0
	var row_b_z := 6.0
	var cab_idx := 0
	for row in range(2):
		var z: float = row_a_z if row == 0 else row_b_z
		var rot_y := 0.0 if row == 0 else PI
		for c in range(9):
			var x := -16.0 + float(c) * 4.0
			var cab := Node3D.new()
			cab.name = "Rack_%d" % cab_idx
			cab.position = Vector3(x, 0, z)
			cab.rotation.y = rot_y
			add_child(cab)
			var glb_cab = GLB_RACK.instantiate()
			cab.add_child(glb_cab)
			var cover := _box(cab, Vector3(0, 2.2, 0.7), Vector3(1.62, 4.1, 0.08), _mat(Color(0.35, 0.38, 0.45), 0.9, 0.1), "cabinet_cover")
			cover.visible = false
			cabinet_covers.append(cover)
			_collider_box(cab, Vector3(0, 2.2, 0), Vector3(1.85, 4.4, 1.2), "rack", cab_idx)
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
				slot_plates.append(plate)
				slot_plate_mats.append(plate_mat)
				var unit = GLB_UNIT.instantiate()
				unit.name = "Unit"
				unit.position = Vector3(0, y, 0.27)
				unit.visible = false
				cab.add_child(unit)
				slot_unit_nodes.append(unit)
				var face_mat: StandardMaterial3D = null
				var face := _find_node(unit, "Face") as MeshInstance3D
				if face and face.mesh and face.mesh.get_surface_count() > 0:
					var src_mat := face.mesh.surface_get_material(0) as StandardMaterial3D
					if src_mat:
						face_mat = src_mat.duplicate()
						face.set_surface_override_material(0, face_mat)
				slot_face_mats.append(face_mat)
				var led_mats: Array = []
				var led_base: Array = [COL_GREEN, COL_TEAL, Color(0.2, 0.22, 0.24)]
				for lname in ["LED1", "LED2", "LED3"]:
					var led_node := _find_node(unit, lname) as MeshInstance3D
					var lm: StandardMaterial3D = null
					if led_node:
						var lsrc := led_node.mesh.surface_get_material(0) as StandardMaterial3D if led_node.mesh else null
						if lsrc:
							lm = lsrc.duplicate()
							led_node.material_override = lm
					led_mats.append(lm)
				slot_led_mats.append(led_mats)
				slot_led_base.append(led_base)
				_collider_box(cab, Vector3(0, y, 0.64), Vector3(1.55, 0.54, 0.22), "slot", cab_idx * 6 + s_idx)
			cab_idx += 1
	# кабельные лотки над стойками: длинные трассы с цветными кабелями
	var tray_mat := _mat(Color(0.2, 0.22, 0.25), 0.5, 0.7)
	var cable_cols := [COL_AMBER, COL_TEAL, Color(0.55, 0.3, 0.75), Color(0.2, 0.2, 0.22)]
	for rz in [row_a_z, row_b_z]:
		_box(self, Vector3(0, 5.05, rz), Vector3(36, 0.1, 0.55), tray_mat, "cable_tray")
		for ci in range(cable_cols.size()):
			var cc := cyl_mesh(Vector3(0, 4.92, rz - 0.18 + float(ci) * 0.12), 0.035, 36.0, _mat(cable_cols[ci], 0.45, 0.1))
			cc.rotation.z = PI / 2.0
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
	# терминалы в проходе
	_make_terminal(Vector3(-4.6, 0, -1.0), "ЖЕЛЕЗО", "shop", COL_AMBER)
	_make_terminal(Vector3(4.6, 0, -1.0), "ОБУЧЕНИЕ", "lab", COL_TEAL)
	_build_workbench()
	_build_laptop_desk()
	# логотип на передней стене
	var logo := Label3D.new()
	logo.text = "CreateAI"
	logo.font_size = 160
	logo.pixel_size = 0.01
	logo.modulate = Color(0.35, 0.3, 0.22, 0.9)
	logo.position = Vector3(0, 5.2, 13.95)
	logo.rotation.y = PI
	add_child(logo)
	_build_props()
	_build_drones()
	# пыль в воздухе
	var dust := GPUParticles3D.new()
	dust.amount = 220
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

func _build_workbench() -> void:
	var root := Node3D.new()
	root.name = "Workbench"
	root.position = Vector3(4.9, 0, -0.6)
	root.rotation.y = -PI / 2.0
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
	# генераторы в углах зала (видны по числу купленных)
	var gen_spots := [Vector3(-15.2, 0, 10.8), Vector3(15.2, 0, 10.8), Vector3(-15.2, 0, -11.2)]
	var gen_rots := [0.35, -0.35, 0.0]
	for i in gen_spots.size():
		var g = GLB_GEN.instantiate()
		g.position = gen_spots[i]
		g.rotation.y = gen_rots[i]
		add_child(g)
		gen_props.append(g)
	# кондиционеры на задней стене над стойками
	for ax in [-13.0, -6.5, 6.5, 13.0]:
		var ac = GLB_AC.instantiate()
		ac.position = Vector3(ax, 6.35, -12.55)
		add_child(ac)
		ac_props.append(ac)
	# ящики с запчастями и бочки — декорации по углам
	var crate_mat := _mat(Color(0.3, 0.24, 0.16), 0.85, 0.05)
	var crate_mat2 := _mat(Color(0.22, 0.26, 0.3), 0.7, 0.3)
	_box(self, Vector3(16.8, 0.45, -11.5), Vector3(1.1, 0.9, 1.1), crate_mat, "crate")
	_box(self, Vector3(16.7, 1.3, -11.4), Vector3(0.85, 0.8, 0.85), crate_mat2, "crate")
	_box(self, Vector3(-16.8, 0.45, 11.8), Vector3(1.1, 0.9, 1.1), crate_mat2, "crate")
	_box(self, Vector3(-16.9, 1.25, 11.7), Vector3(0.8, 0.7, 0.8), crate_mat, "crate")
	var barrel_mat := _mat(Color(0.16, 0.2, 0.28), 0.55, 0.5)
	cyl_mesh(Vector3(17.0, 0.5, 10.6), 0.32, 1.0, barrel_mat)
	cyl_mesh(Vector3(16.2, 0.5, 11.4), 0.32, 1.0, _mat(Color(0.45, 0.3, 0.1), 0.55, 0.5))
	_sync_props()

func _sync_props() -> void:
	var ngen := 0
	var ncool := 0
	for srv in servers:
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

func _build_drones() -> void:
	var defs := [
		{"rx": 14.0, "rz": 3.2, "y": 3.3, "speed": 0.14, "phase": 0.0},
		{"rx": 10.0, "rz": 4.6, "y": 3.7, "speed": -0.1, "phase": 2.4},
	]
	for d in defs:
		var node = GLB_DRONE.instantiate()
		add_child(node)
		drones.append({"node": node, "t": float(d.phase) * 3.0, "speed": float(d.speed),
			"phase": float(d.phase), "rx": float(d.rx), "rz": float(d.rz), "y": float(d.y)})

func _update_drones(delta: float) -> void:
	for dr in drones:
		dr.t = float(dr.t) + delta * float(dr.speed)
		var t: float = dr.t
		var pos := Vector3(cos(t) * float(dr.rx), float(dr.y) + sin(t * 3.0 + float(dr.phase)) * 0.22, -1.0 + sin(t) * float(dr.rz))
		var node: Node3D = dr.node
		node.visible = stage >= 1
		var t2 := t + 0.06 * signf(float(dr.speed))
		var nxt := Vector3(cos(t2) * float(dr.rx), pos.y, -1.0 + sin(t2) * float(dr.rz))
		node.position = pos
		if pos.distance_to(nxt) > 0.001:
			node.look_at(nxt, Vector3.UP)
		node.rotate_object_local(Vector3.FORWARD, sin(t * 2.0 + float(dr.phase)) * 0.12)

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

# ============ UI ============
func _style(bg: Color, border := Color(0.23, 0.25, 0.29), radius := 8, bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _icon(nm: String) -> Texture2D:
	if _icon_cache.has(nm):
		return _icon_cache[nm] as Texture2D
	var tex := load("res://assets/icons/%s.png" % nm) as Texture2D
	_icon_cache[nm] = tex
	return tex

func _lbl(parent: Node, text: String, size := 14, col := Color(0.85, 0.88, 0.9), wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if wrap:
		# только длинные тексты: фиксированная ширина панели, иначе лейбл схлопывается в столбик
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1200.0
	parent.add_child(l)
	return l

func _make_styles() -> void:
	if st_btn:
		return
	st_btn = _style(Color(0.16, 0.18, 0.2, 0.97), Color(0.32, 0.36, 0.42))
	st_btn_hover = _style(Color(0.23, 0.26, 0.3, 0.97), COL_AMBER)
	st_btn_pressed = _style(Color(0.36, 0.28, 0.12, 0.98), COL_AMBER)
	st_btn_disabled = _style(Color(0.1, 0.11, 0.12, 0.9), Color(0.2, 0.22, 0.25))
	st_btn_primary = _style(Color(0.91, 0.64, 0.24, 1.0), Color(1.0, 0.8, 0.4))
	st_btn_primary_hover = _style(Color(1.0, 0.74, 0.34, 1.0), Color(1.0, 0.88, 0.55))
	st_btn_primary_pressed = _style(Color(0.78, 0.53, 0.18, 1.0), Color(0.95, 0.7, 0.3))

func _btn(parent: Node, text: String, primary := false, icon_name := "") -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 14)
	if primary:
		b.theme_type_variation = "PrimaryButton"
	if icon_name != "":
		var itex := _icon(icon_name)
		if itex:
			b.icon = itex
			b.expand_icon = true
	parent.add_child(b)
	return b

func _chip(parent: Node, caption: String, icon_name := "") -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.13, 0.14, 0.16, 0.95), Color(0.3, 0.33, 0.38)))
	p.custom_minimum_size = Vector2(176, 0)
	parent.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	p.add_child(row)
	if icon_name != "":
		var tr := TextureRect.new()
		var itex := _icon(icon_name)
		if itex:
			tr.texture = itex
			tr.custom_minimum_size = Vector2(30, 30)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(tr)
	var v := VBoxContainer.new()
	row.add_child(v)
	_lbl(v, caption, 10, Color(0.55, 0.6, 0.66))
	return _lbl(v, "—", 16, Color(0.95, 0.9, 0.8))

func toast(msg: String) -> void:
	if toast_lbl == null:
		return
	toast_lbl.text = msg
	toast_lbl.modulate.a = 1.0
	toast_lbl.visible = true
	toast_until = game_time + 3.0

func _make_theme() -> Theme:
	var th := Theme.new()
	var b_n := _style(Color(0.15, 0.17, 0.2, 0.96), Color(0.32, 0.36, 0.42), 9, 1)
	var b_h := _style(Color(0.23, 0.26, 0.3, 0.98), COL_AMBER, 9, 1)
	var b_p := _style(Color(0.36, 0.28, 0.12, 0.98), COL_AMBER, 9, 1)
	var b_d := _style(Color(0.1, 0.11, 0.12, 0.9), Color(0.2, 0.22, 0.25), 9, 1)
	var foc := _style(Color(0, 0, 0, 0), COL_AMBER, 9, 2)
	for tname in ["Button", "OptionButton"]:
		th.set_stylebox("normal", tname, b_n)
		th.set_stylebox("hover", tname, b_h)
		th.set_stylebox("pressed", tname, b_p)
		th.set_stylebox("disabled", tname, b_d)
		th.set_stylebox("focus", tname, foc)
		th.set_color("font_color", tname, Color(0.88, 0.9, 0.92))
		th.set_color("font_hover_color", tname, Color(1, 1, 1))
		th.set_color("font_pressed_color", tname, Color(1.0, 0.82, 0.53))
		th.set_color("font_disabled_color", tname, Color(0.45, 0.48, 0.52))
		th.set_color("font_focus_color", tname, Color(1.0, 0.88, 0.6))
		th.set_font_size("font_size", tname, 14)
	th.set_type_variation("PrimaryButton", "Button")
	th.set_stylebox("normal", "PrimaryButton", _style(Color(0.91, 0.64, 0.24), Color(1.0, 0.8, 0.4), 9, 1))
	th.set_stylebox("hover", "PrimaryButton", _style(Color(1.0, 0.74, 0.34), Color(1.0, 0.88, 0.55), 9, 1))
	th.set_stylebox("pressed", "PrimaryButton", _style(Color(0.78, 0.53, 0.18), Color(0.95, 0.7, 0.3), 9, 1))
	th.set_stylebox("disabled", "PrimaryButton", b_d)
	th.set_stylebox("focus", "PrimaryButton", foc)
	th.set_color("font_color", "PrimaryButton", Color(0.12, 0.09, 0.04))
	th.set_color("font_hover_color", "PrimaryButton", Color(0.12, 0.09, 0.04))
	th.set_color("font_pressed_color", "PrimaryButton", Color(0.12, 0.09, 0.04))
	th.set_color("font_disabled_color", "PrimaryButton", Color(0.45, 0.48, 0.52))
	th.set_stylebox("panel", "PanelContainer", _style(Color(0.13, 0.15, 0.18, 0.97), Color(0.3, 0.34, 0.4), 10, 1))
	th.set_stylebox("background", "ProgressBar", _style(Color(0.07, 0.08, 0.09), Color(0.25, 0.28, 0.32), 6, 1))
	th.set_stylebox("fill", "ProgressBar", _style(COL_TEAL, COL_TEAL, 6, 0))
	th.set_stylebox("slider", "HSlider", _style(Color(0.3, 0.33, 0.38), Color(0.3, 0.33, 0.38), 4, 0))
	th.set_stylebox("grabber_area", "HSlider", _style(COL_TEAL, COL_TEAL, 4, 0))
	th.set_stylebox("grabber_area_highlight", "HSlider", _style(COL_AMBER, COL_AMBER, 4, 0))
	th.set_stylebox("normal", "LineEdit", _style(Color(0.08, 0.09, 0.11), Color(0.3, 0.34, 0.4), 8, 1))
	th.set_stylebox("focus", "LineEdit", _style(Color(0.08, 0.09, 0.11), COL_AMBER, 8, 2))
	th.set_stylebox("read_only", "LineEdit", _style(Color(0.08, 0.09, 0.11), Color(0.3, 0.34, 0.4), 8, 1))
	th.set_color("font_color", "LineEdit", Color(0.9, 0.92, 0.94))
	th.set_color("font_placeholder_color", "LineEdit", Color(0.5, 0.55, 0.6))
	th.set_color("caret_color", "LineEdit", COL_AMBER)
	th.set_color("font_color", "Label", Color(0.85, 0.88, 0.9))
	th.set_color("font_color", "CheckBox", Color(0.85, 0.88, 0.9))
	var sep := StyleBoxFlat.new()
	sep.bg_color = Color(0.3, 0.33, 0.38)
	sep.set_content_margin_all(0.0)
	sep.content_margin_top = 1.0
	sep.content_margin_bottom = 1.0
	th.set_stylebox("separator", "HSeparator", sep)
	th.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return th

func _build_ui() -> void:
	gui_theme = _make_theme()
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	# верхняя панель ресурсов
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_stylebox_override("panel", _style(Color(0.07, 0.08, 0.09, 0.92), COL_AMBER, 0, 2))
	top.theme = gui_theme
	layer.add_child(top)
	var tv := VBoxContainer.new()
	top.add_child(tv)
	var title_row := HBoxContainer.new()
	tv.add_child(title_row)
	var title := _lbl(title_row, "CreateAI 3D", 22, Color(0.95, 0.9, 0.8))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 8)
	tv.add_child(res_row)
	lbl_money = _chip(res_row, "БАЛАНС", "coin")
	lbl_tf = _chip(res_row, "ВЫЧИСЛЕНИЯ · TFLOPS", "chip")
	lbl_power = _chip(res_row, "МОЩНОСТЬ · КВТ", "bolt")
	lbl_temp = _chip(res_row, "ТЕМПЕРАТУРА ЗАЛА", "thermo")
	lbl_income = _chip(res_row, "ПОТОК · $/СЕК", "chart")
	lbl_rp = _chip(res_row, "ИССЛЕДОВАНИЯ", "flask")
	var tier_row := HBoxContainer.new()
	tv.add_child(tier_row)
	lbl_tier = _lbl(tier_row, "ГАРАЖ", 13, Color(1.0, 0.82, 0.53))
	tier_fill = ProgressBar.new()
	tier_fill.custom_minimum_size = Vector2(320, 12)
	tier_fill.show_percentage = false
	tier_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_row.add_child(tier_fill)
	# нижняя левая: обучение + журнал
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.offset_left = 10
	bottom.offset_top = -205
	bottom.offset_right = 470
	bottom.offset_bottom = -10
	bottom.add_theme_stylebox_override("panel", _style(Color(0.07, 0.08, 0.09, 0.88), Color(0.3, 0.34, 0.4), 10, 1))
	bottom.theme = gui_theme
	layer.add_child(bottom)
	var bv := VBoxContainer.new()
	bottom.add_child(bv)
	var train_head := HBoxContainer.new()
	bv.add_child(train_head)
	var train_ico := TextureRect.new()
	var titex := _icon("server")
	if titex:
		train_ico.texture = titex
		train_ico.custom_minimum_size = Vector2(26, 26)
		train_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		train_head.add_child(train_ico)
	_lbl(train_head, "ОБУЧЕНИЕ", 13, COL_AMBER)
	train_status_lbl = _lbl(train_head, "кластер простаивает", 13, Color(0.65, 0.7, 0.75))
	train_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train_bar = ProgressBar.new()
	train_bar.custom_minimum_size = Vector2(0, 14)
	train_bar.show_percentage = false
	bv.add_child(train_bar)
	train_metrics_lbl = _lbl(bv, "loss — · accuracy — · скорость —", 13, COL_TEAL)
	log_rt = RichTextLabel.new()
	log_rt.bbcode_enabled = true
	log_rt.custom_minimum_size = Vector2(0, 82)
	log_rt.scroll_active = true
	log_rt.add_theme_font_size_override("normal_font_size", 12)
	log_rt.add_theme_color_override("default_color", Color(0.8, 0.83, 0.85))
	bv.add_child(log_rt)
	# подсказка управления + прицел-взаимодействие
	hint_lbl = _lbl(layer, "ЛКМ — выбрать стойку/терминал · колесо — зум · ПКМ+мышь — вращение · F — от первого лица · H — окно", 13, Color(0.7, 0.74, 0.78))
	hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.offset_bottom = -88
	hint_lbl.offset_top = -114
	prompt_lbl = _lbl(layer, "", 17, COL_AMBER)
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.offset_left = -260
	prompt_lbl.offset_right = 260
	prompt_lbl.offset_top = 130
	prompt_lbl.offset_bottom = 160
	prompt_lbl.visible = false
	toast_lbl = _lbl(layer, "", 16, Color(1.0, 0.85, 0.55))
	toast_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.offset_top = 122
	toast_lbl.offset_bottom = 156
	toast_lbl.add_theme_stylebox_override("normal", _style(Color(0.1, 0.09, 0.07, 0.88), COL_AMBER))
	toast_lbl.visible = false
	# правая панель-вкладки
	backdrop = ColorRect.new()
	backdrop.color = Color(0.02, 0.02, 0.03, 0.58)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.visible = false
	backdrop.gui_input.connect(_on_backdrop_input)
	layer.add_child(backdrop)
	panel_root = PanelContainer.new()
	panel_root.anchor_left = 0.5
	panel_root.anchor_right = 0.5
	panel_root.anchor_top = 0.5
	panel_root.anchor_bottom = 0.5
	panel_root.offset_left = -590
	panel_root.offset_right = 590
	panel_root.offset_top = -384
	panel_root.offset_bottom = 384
	var win_style := _style(Color(0.09, 0.1, 0.12, 0.98), COL_AMBER, 14, 2)
	win_style.shadow_color = Color(0, 0, 0, 0.5)
	win_style.shadow_size = 14
	win_style.shadow_offset = Vector2(0, 4)
	panel_root.visible = false
	panel_root.add_theme_stylebox_override("panel", win_style)
	panel_root.theme = gui_theme
	layer.add_child(panel_root)
	var pv := VBoxContainer.new()
	panel_root.add_child(pv)
	var accent := TextureRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(0.91, 0.64, 0.24, 0.0), COL_AMBER, Color(0.91, 0.64, 0.24, 0.0)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0, 0.5)
	gtex.fill_to = Vector2(1, 0.5)
	gtex.width = 256
	gtex.height = 8
	accent.texture = gtex
	accent.custom_minimum_size = Vector2(0, 5)
	accent.stretch_mode = TextureRect.STRETCH_SCALE
	pv.add_child(accent)
	var hdr := HBoxContainer.new()
	pv.add_child(hdr)
	lbl_panel_title = _lbl(hdr, "СЕРВЕРЫ", 16, COL_AMBER)
	lbl_panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close_b2 := _btn(hdr, "", false, "close")
	close_b2.custom_minimum_size = Vector2(40, 36)
	close_b2.tooltip_text = "Закрыть (H)"
	close_b2.pressed.connect(_toggle_panel)

	var scroll := ScrollContainer.new()
	panel_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pv.add_child(scroll)
	panel_box = VBoxContainer.new()
	panel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_box.add_theme_constant_override("separation", 8)
	scroll.add_child(panel_box)
	lab_bar = PanelContainer.new()
	lab_bar.add_theme_stylebox_override("panel", _style(Color(0.09, 0.1, 0.12, 0.98), COL_AMBER))
	lab_bar.visible = false
	pv.add_child(lab_bar)
	var lhb := HBoxContainer.new()
	lhb.add_theme_constant_override("separation", 10)
	lab_bar.add_child(lhb)
	lab_est_lbl = _lbl(lhb, "", 13, COL_TEAL, false)
	lab_est_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab_start_btn = _btn(lhb, "Обучить модель", true, "play")
	lab_start_btn.custom_minimum_size = Vector2(248, 48)
	lab_start_btn.pressed.connect(_on_start_train)
	models_bar = PanelContainer.new()
	models_bar.add_theme_stylebox_override("panel", _style(Color(0.09, 0.1, 0.12, 0.98), COL_AMBER))
	models_bar.visible = false
	pv.add_child(models_bar)
	var mvb := VBoxContainer.new()
	models_bar.add_child(mvb)
	models_summary_lbl = _lbl(mvb, "", 13, COL_AMBER)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 6)
	mvb.add_child(mrow)
	var mgrp := ButtonGroup.new()
	for fd in [["all", "Все"], ["ready", "Готово"], ["deployed", "В проде"]]:
		var fb2 := _btn(mrow, fd[1])
		fb2.toggle_mode = true
		fb2.button_group = mgrp
		fb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb2.pressed.connect(_on_models_filter.bind(fd[0]))
		models_filter_btns[fd[0]] = fb2
	var foot := HBoxContainer.new()
	pv.add_child(foot)
	var save_b := _btn(foot, "Сохранить", false, "save")
	save_b.pressed.connect(_on_save_btn)
	var reset_b := _btn(foot, "Сбросить игру", false, "trash")
	reset_b.pressed.connect(_on_reset_btn)
	var close_b := _btn(foot, "Скрыть окно (H)")
	close_b.pressed.connect(_toggle_panel)
	# нижний док — главный навигатор GUI
	var dock := PanelContainer.new()
	dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock.offset_left = -410
	dock.offset_right = 410
	dock.offset_top = -78
	dock.offset_bottom = -10
	dock.add_theme_stylebox_override("panel", _style(Color(0.08, 0.09, 0.11, 0.94), COL_AMBER, 14, 2))
	dock.theme = gui_theme
	layer.add_child(dock)
	var dock_row := HBoxContainer.new()
	dock_row.add_theme_constant_override("separation", 6)
	dock.add_child(dock_row)
	var tab_defs := [["home", "Обзор", "layers"], ["shop", "Серверы", "server"], ["racks", "Стойки", "rack"], ["lab", "Обучен.", "brain"], ["models", "Модели", "box"], ["research", "Наука", "flask"], ["orders", "Заказы", "cart"]]
	for d in tab_defs:
		var b := _btn(dock_row, d[1], false, d[2])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(104, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_tab.bind(d[0]))
		b.mouse_entered.connect(_dock_hover.bind(b, true))
		b.mouse_exited.connect(_dock_hover.bind(b, false))
		tab_buttons[d[0]] = b
	var hb := PanelContainer.new()
	hb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hb.offset_left = -386
	hb.offset_right = -12
	hb.offset_top = -196
	hb.offset_bottom = -92
	hb.add_theme_stylebox_override("panel", _style(Color(0.08, 0.09, 0.11, 0.92), Color(0.3, 0.34, 0.4), 12, 1))
	hb.theme = gui_theme
	layer.add_child(hb)
	var hbv := VBoxContainer.new()
	hbv.add_theme_constant_override("separation", 4)
	hb.add_child(hbv)
	_lbl(hbv, "СКЛАД · выбор клавишами 1-9", 11, Color(0.6, 0.65, 0.7))
	hotbar_box = HBoxContainer.new()
	hotbar_box.add_theme_constant_override("separation", 4)
	hbv.add_child(hotbar_box)
	hotbar_panel = hb
	panel_open = false

func _toggle_panel() -> void:
	if panel_open:
		_close_window()
	else:
		_show_window()
		_rebuild_panel()
		if mode == "walk":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _show_window() -> void:
	panel_open = true
	panel_root.visible = true
	backdrop.visible = true
	panel_root.pivot_offset = panel_root.size * 0.5
	backdrop.modulate.a = 0.0
	panel_root.modulate.a = 0.0
	panel_root.scale = Vector2(0.92, 0.92)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(backdrop, "modulate:a", 0.45 if seat_active else 1.0, 0.18)
	tw.tween_property(panel_root, "modulate:a", 1.0, 0.18)
	tw.tween_property(panel_root, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _close_window() -> void:
	if not panel_open:
		return
	panel_open = false
	panel_root.pivot_offset = panel_root.size * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(backdrop, "modulate:a", 0.0, 0.15)
	tw.tween_property(panel_root, "modulate:a", 0.0, 0.15)
	tw.tween_property(panel_root, "scale", Vector2(0.94, 0.94), 0.15)
	tw.chain().tween_callback(_on_window_hidden)
	_unseat()
	if mode == "walk":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_window_hidden() -> void:
	panel_root.visible = false
	backdrop.visible = false

func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_close_window()

func _dock_hover(b: Button, on: bool) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(1.08, 1.08) if on else Vector2.ONE, 0.12)

func _on_tab(tab: String) -> void:
	sel_tab = tab
	if panel_open:
		_rebuild_panel()
	else:
		_show_window()
		_rebuild_panel()

func _on_save_btn() -> void:
	_save_game()
	log_line("Сохранено.", "#9dc46a")

func _on_reset_btn() -> void:
	# в Godot без модалок: двойной сброс — сразу, с логом
	money = 12000.0
	rp = 0
	slots = 6
	power_cap = 14.0
	servers = [{"type": "gpu1", "temp": 34.0}, {"type": "cpu", "temp": 31.0}]
	models = []
	research = {}
	contracts = []
	training = {}
	next_contract_at = game_time + 25.0
	log_line("Новая игра. Гараж, две стойки и $12 000. Удачи, оператор.", "#ffcf87")
	_save_game()
	_sync_all_slots()
	_refresh_top()
	_rebuild_panel()
	_update_train_ui()

func _card(title: String, desc: String, stats: String, icon_name := "") -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.15, 0.17, 0.19)))
	panel_box.add_child(p)
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	p.add_child(outer)
	if icon_name != "":
		var tr := TextureRect.new()
		var itex := _icon(icon_name)
		if itex:
			tr.texture = itex
			tr.custom_minimum_size = Vector2(48, 48)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			outer.add_child(tr)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(v)
	_lbl(v, title, 15, Color(0.95, 0.92, 0.85))
	if desc != "":
		_lbl(v, desc, 12.5, Color(0.62, 0.68, 0.73), true)
	if stats != "":
		_lbl(v, stats, 12.5, COL_TEAL, true)
	return v

func _rebuild_panel() -> void:
	for k in tab_buttons:
		tab_buttons[k].set_pressed_no_signal(k == sel_tab)
	if lbl_panel_title:
		var titles := {"home": "ОБЗОР — всё сразу", "shop": "СЕРВЕРЫ — покупка и конструктор", "racks": "СТОЙКИ — установка и разгон", "lab": "ОБУЧЕНИЕ — собери свою нейронку", "models": "МОДЕЛИ — деплой, продажа, дообучение", "research": "НАУКА — дерево исследований и команда", "orders": "ЗАКАЗЫ КЛИЕНТОВ"}
		lbl_panel_title.text = titles.get(sel_tab, "")
	for c in panel_box.get_children():
		panel_box.remove_child(c)
		c.queue_free()
	chart = null
	if lab_bar:
		lab_bar.visible = sel_tab == "lab"
	if models_bar:
		models_bar.visible = sel_tab == "models"
	var a := agg()
	match sel_tab:
		"home":
			_panel_home(a)
		"shop":
			_panel_shop(a)
		"racks":
			_panel_racks()
		"lab":
			_panel_lab(a)
		"models":
			_panel_models()
		"research":
			_panel_research()
		_:
			_panel_orders()

func _section(title: String) -> void:
	var h := HBoxContainer.new()
	panel_box.add_child(h)
	var l := _lbl(h, title, 14, COL_AMBER)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sep := HSeparator.new()
	panel_box.add_child(sep)

func _preset_tile(parent: Node, key: String) -> void:
	var t: Dictionary = SERVER_TYPES[key]
	var pc := _preset_custom(key)
	var n_in := 0
	var n_st := 0
	for srv in servers:
		if str(srv.get("type", "")) == key:
			if int(srv.get("rack", -1)) >= 0:
				n_in += 1
			else:
				n_st += 1
	var locked: bool = t.has("req") and not research.has(t.req)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.15, 0.17, 0.19), Color(0.32, 0.36, 0.42), 10, 1))
	parent.add_child(p)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	var tr := TextureRect.new()
	var preset_icon: String = {"gpu": "chip", "data": "cpu", "store": "db", "cool": "snow", "power": "bolt", "net": "net", "cpu": "server"}.get(str(pc.get("tag", "cpu")), "server")
	var itex := _icon(preset_icon)
	if itex:
		tr.texture = itex
		tr.custom_minimum_size = Vector2(36, 36)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(tr)
	var ttl := _lbl(head, str(t.name), 14, Color(0.95, 0.92, 0.85))
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stats := "%d TFLOPS · %.1f кВт · RAM %d ГБ" % [int(pc.gpu_tf), float(pc.power_used), int(pc.ram_gb)]
	if float(pc.cool_bonus) > 0.0:
		stats += " · охлаждение +%d" % int(pc.cool_bonus)
	if float(pc.gen_kw) > 0.0:
		stats += " · линия +%d кВт" % int(pc.gen_kw)
	_lbl(v, stats, 12, COL_TEAL)
	if n_in + n_st > 0:
		_lbl(v, "в стойках %d · на складе %d" % [n_in, n_st], 11, Color(0.6, 0.65, 0.7))
	var b := _btn(v, "Закрыто" if locked else fmt_money(int(t.cost)), not locked)
	b.disabled = money < float(t.cost) or locked
	b.tooltip_text = str(t.desc) + ("\n" + str(t.req_text) if locked else "")
	b.pressed.connect(_on_buy.bind(key))

func _home_tile(parent: Node, title: String, lines: Array, btn_text: String, tab: String, icon_name: String, big := "") -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.15, 0.17, 0.19), Color(0.32, 0.36, 0.42), 12, 1))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	var tr := TextureRect.new()
	var itex := _icon(icon_name)
	if itex:
		tr.texture = itex
		tr.custom_minimum_size = Vector2(32, 32)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(tr)
	var ttl := _lbl(head, title, 15, COL_AMBER)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if big != "":
		_lbl(head, big, 20, Color(0.95, 0.92, 0.85))
	for ln in lines:
		var ll := _lbl(v, str(ln), 13, Color(0.78, 0.83, 0.88), true)
		ll.custom_minimum_size.x = 500
	if btn_text != "":
		var b := _btn(v, btn_text, false, icon_name)
		b.pressed.connect(_on_tab.bind(tab))
	return v

func _panel_home(a: Dictionary) -> void:
	var storage := _storage_list()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	panel_box.add_child(grid)
	var cl_v := _home_tile(grid, "Кластер", ["TFLOPS: %d" % int(a.tflops), "Мощность: %.1f / %.0f кВт" % [float(a.power_used), float(a.power_cap)]], "Открыть стойки", "racks", "chip", "%d TF" % int(a.tflops))
	var pbar := ProgressBar.new()
	pbar.min_value = 0.0
	pbar.max_value = 100.0
	pbar.value = clampf(float(a.power_used) / maxf(1.0, float(a.power_cap)) * 100.0, 0.0, 100.0)
	pbar.show_percentage = false
	pbar.custom_minimum_size = Vector2(0, 10)
	var pfill := StyleBoxFlat.new()
	pfill.bg_color = COL_AMBER
	pfill.set_corner_radius_all(4)
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.08, 0.09, 0.1)
	pbg.set_corner_radius_all(4)
	pbar.add_theme_stylebox_override("fill", pfill)
	pbar.add_theme_stylebox_override("background", pbg)
	cl_v.add_child(pbar)
	var hot_n := 0
	var occ_total := 0
	for srv in servers:
		if int(srv.get("rack", -1)) >= 0:
			occ_total += 1
			if float(srv.temp) >= 78.0:
				hot_n += 1
	var rk_v := _home_tile(grid, "Стойки", ["Занято слотов: %d" % occ_total, "Горячих серверов (≥78°C): %d" % hot_n, "Температура зала: %.0f°C" % hall_temp(a)], "Карта стоек", "racks", "rack", "%d/108" % occ_total)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 3)
	rk_v.add_child(pips)
	for r in range(18):
		var occr := 0
		var maxt := 0.0
		for s_idx in range(6):
			var srv0 := _server_at(r, s_idx)
			if not srv0.is_empty():
				occr += 1
				maxt = maxf(maxt, float(srv0.temp))
		var cr := ColorRect.new()
		cr.color = COL_RED if maxt >= 78.0 else (COL_TEAL if occr > 0 else Color(0.25, 0.28, 0.32))
		cr.custom_minimum_size = Vector2(0, 12)
		cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pips.add_child(cr)
	var storage_lines: Array = []
	if storage.is_empty():
		storage_lines.append("Склад пуст — собери сервер у верстака или купи готовый")
	else:
		for i in mini(4, storage.size()):
			storage_lines.append("· " + str(storage[i].name))
		if storage.size() > 4:
			storage_lines.append("…и ещё %d" % (storage.size() - 4))
	_home_tile(grid, "Склад (%d)" % storage.size(), storage_lines, "Серверы и конструктор", "shop", "box", str(storage.size()))
	if training.is_empty():
		_home_tile(grid, "Обучение", ["Кластер простаивает", "Конфигурация: %s · %s · %s" % [SIZES[sel_size].label, ARCHS[sel_arch].name, DATASETS[sel_data].name]], "Настроить обучение", "lab", "brain", "—")
	else:
		var trd: Dictionary = training
		var tp := clampf(float(trd.done) / float(trd.work) * 100.0, 0.0, 100.0)
		_home_tile(grid, "Обучение идёт", ["%s · %.0f%%" % [str(trd.name), tp], "loss %.2f · точность %.1f%%" % [float(trd.get("last_loss", 2.9)), float(trd.get("hist_acc", 0.0))]], "Смотреть обучение", "lab", "brain")
	var n_ready := 0
	var n_dep := 0
	var inc_sum := 0.0
	for m in models:
		if m.status == "ready":
			n_ready += 1
		elif m.status == "deployed":
			n_dep += 1
			inc_sum += model_income(m)
	_home_tile(grid, "Модели", ["В проде: %d · доход $%.1f/сек" % [n_dep, inc_sum], "Готово к деплою: %d" % n_ready], "Модели", "models", "layers", "$%.0f/сек" % inc_sum)
	var ready_orders := 0
	for c in contracts:
		if _contract_ready(c):
			ready_orders += 1
	var next_in := int(ceil(maxf(0.0, float(next_contract_at) - game_time)))
	_home_tile(grid, "Заказы", ["Готово к сдаче: %d" % ready_orders, "Активных заказов: %d" % contracts.size(), ("Следующий заказ через ~%d сек" % next_in) if contracts.size() < 6 else "Очередь заказов полна"], "Заказы", "orders", "cart", str(ready_orders))
	var owned_res := 0
	for k in research:
		owned_res += 1
	_home_tile(grid, "Наука и команда", ["Очки исследований: %d" % rp, "Изучено: %d/%d" % [owned_res, RESEARCH.size()], "Сотрудников: %d · зарплаты $%.2f/сек" % [workers.size(), _salary_total()]], "Дерево исследований", "research", "flask", str(rp) + " RP")
	_home_tile(grid, "Зал", ["Вместимость: %d слотов" % slots, "Свободной мощности: %.1f кВт" % maxf(0.0, float(a.power_cap) - float(a.power_used)), "Свободных слотов: %d" % maxi(0, slots - _installed_count())], "Серверы", "shop", "bolt", "%.0f кВт" % maxf(0.0, float(a.power_cap) - float(a.power_used)))

func _on_shop_sub(sub: String) -> void:
	shop_sub = sub
	_rebuild_panel()

func _panel_shop(a: Dictionary) -> void:
	var storage_all := _storage_list()
	_lbl(panel_box, "Установлено: %d/%d · свободно мощности: %.1f кВт · на складе: %d" % [_installed_count(), slots, maxf(0.0, float(a.power_cap) - float(a.power_used)), storage_all.size()], 13, Color(0.7, 0.75, 0.8), true)
	var subrow := HBoxContainer.new()
	subrow.add_theme_constant_override("separation", 6)
	panel_box.add_child(subrow)
	var sgrp := ButtonGroup.new()
	for sd in [["presets", "Пресеты", "rack"], ["builder", "Конструктор", "wrench"], ["storage", "Склад (%d)" % storage_all.size(), "box"], ["chipfab", "Свои чипы", "chip"], ["hall", "Зал", "layers"]]:
		var sb := _btn(subrow, sd[1], false, sd[2])
		sb.toggle_mode = true
		sb.button_group = sgrp
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(0, 44)
		sb.set_pressed_no_signal(shop_sub == str(sd[0]))
		sb.pressed.connect(_on_shop_sub.bind(str(sd[0])))
	match shop_sub:
		"builder":
			_lbl(panel_box, "Собери свою машину под задачу. Готовый сервер падает на склад.", 13, Color(0.62, 0.68, 0.73), true)
			_lbl(panel_box, "GPU:", 13, COL_AMBER)
			var ob_gpu := OptionButton.new()
			var keys_gpu: Array = []
			for k in _gpu_keys():
				var gopt := _gpu_opt(str(k))
				var locked_gpu: bool = gopt.has("req") and not research.has(str(gopt.req))
				ob_gpu.add_item(("%s (закрыто)" % str(gopt.name)) if locked_gpu else str(gopt.name))
				ob_gpu.set_item_disabled(keys_gpu.size(), locked_gpu)
				keys_gpu.append(k)
				if k == sel_gpu:
					ob_gpu.selected = keys_gpu.size() - 1
			ob_gpu.item_selected.connect(func(idx: int) -> void: sel_gpu = keys_gpu[idx]; _rebuild_panel())
			panel_box.add_child(ob_gpu)
			_lbl(panel_box, "Своих чипов в сборке:", 13, COL_AMBER)
			var oc_ob := OptionButton.new()
			for cn in [1, 2, 4, 8]:
				oc_ob.add_item("×%d" % cn)
				if cn == sel_chip_count:
					oc_ob.selected = oc_ob.item_count - 1
			oc_ob.item_selected.connect(func(idx: int) -> void: sel_chip_count = [1, 2, 4, 8][idx]; _rebuild_panel())
			panel_box.add_child(oc_ob)
			_lbl(panel_box, "CPU:", 13, COL_AMBER)
			var ob_cpu := OptionButton.new()
			var keys_cpu: Array = []
			for k in _cpu_keys():
				var copt := _cpu_opt(str(k))
				var locked_cpu: bool = copt.has("req") and not research.has(str(copt.req))
				ob_cpu.add_item(("%s (закрыто)" % str(copt.name)) if locked_cpu else str(copt.name))
				ob_cpu.set_item_disabled(keys_cpu.size(), locked_cpu)
				keys_cpu.append(k)
				if k == sel_cpu:
					ob_cpu.selected = keys_cpu.size() - 1
			ob_cpu.item_selected.connect(func(idx: int) -> void: sel_cpu = keys_cpu[idx]; _rebuild_panel())
			panel_box.add_child(ob_cpu)
			_lbl(panel_box, "RAM:", 13, COL_AMBER)
			var ob_ram := OptionButton.new()
			var keys_ram: Array = []
			for k in _ram_keys():
				var ropt2 := _ram_opt(str(k))
				var locked_ram: bool = ropt2.has("req") and not research.has(str(ropt2.req))
				ob_ram.add_item(("%s (закрыто)" % str(ropt2.name)) if locked_ram else str(ropt2.name))
				ob_ram.set_item_disabled(keys_ram.size(), locked_ram)
				keys_ram.append(k)
				if k == sel_ram:
					ob_ram.selected = keys_ram.size() - 1
			ob_ram.item_selected.connect(func(idx: int) -> void: sel_ram = keys_ram[idx]; _rebuild_panel())
			panel_box.add_child(ob_ram)
			_lbl(panel_box, "NVMe:", 13, COL_AMBER)
			var ob_nvme := OptionButton.new()
			var keys_nvme: Array = []
			for k in NVME_OPTS:
				var locked_nvme: bool = NVME_OPTS[k].has("req") and not research.has(str(NVME_OPTS[k].req))
				ob_nvme.add_item(("%s (закрыто)" % NVME_OPTS[k].name) if locked_nvme else NVME_OPTS[k].name)
				ob_nvme.set_item_disabled(keys_nvme.size(), locked_nvme)
				keys_nvme.append(k)
				if k == sel_nvme:
					ob_nvme.selected = keys_nvme.size() - 1
			ob_nvme.item_selected.connect(func(idx: int) -> void: sel_nvme = keys_nvme[idx]; _rebuild_panel())
			panel_box.add_child(ob_nvme)
			_lbl(panel_box, "Охлаждение:", 13, COL_AMBER)
			var ob_cool := OptionButton.new()
			var keys_cool: Array = []
			for k in COOL_OPTS:
				var locked_cool: bool = COOL_OPTS[k].has("req") and not research.has(str(COOL_OPTS[k].req))
				ob_cool.add_item(("%s (закрыто)" % COOL_OPTS[k].name) if locked_cool else COOL_OPTS[k].name)
				ob_cool.set_item_disabled(keys_cool.size(), locked_cool)
				keys_cool.append(k)
				if k == sel_cool:
					ob_cool.selected = keys_cool.size() - 1
			ob_cool.item_selected.connect(func(idx: int) -> void: sel_cool = keys_cool[idx]; _rebuild_panel())
			panel_box.add_child(ob_cool)
			_lbl(panel_box, "Сеть:", 13, COL_AMBER)
			var ob_net := OptionButton.new()
			var keys_net: Array = []
			for k in NET_OPTS:
				var locked_net: bool = NET_OPTS[k].has("req") and not research.has(str(NET_OPTS[k].req))
				ob_net.add_item(("%s (закрыто)" % NET_OPTS[k].name) if locked_net else NET_OPTS[k].name)
				ob_net.set_item_disabled(keys_net.size(), locked_net)
				keys_net.append(k)
				if k == sel_net:
					ob_net.selected = keys_net.size() - 1
			ob_net.item_selected.connect(func(idx: int) -> void: sel_net = keys_net[idx]; _rebuild_panel())
			panel_box.add_child(ob_net)
			_lbl(panel_box, "Питание зала:", 13, COL_AMBER)
			var ob_psu := OptionButton.new()
			var keys_psu: Array = []
			for k in PSU_OPTS:
				var locked_psu: bool = PSU_OPTS[k].has("req") and not research.has(str(PSU_OPTS[k].req))
				ob_psu.add_item(("%s (закрыто)" % PSU_OPTS[k].name) if locked_psu else PSU_OPTS[k].name)
				ob_psu.set_item_disabled(keys_psu.size(), locked_psu)
				keys_psu.append(k)
				if k == sel_psu:
					ob_psu.selected = keys_psu.size() - 1
			ob_psu.item_selected.connect(func(idx: int) -> void: sel_psu = keys_psu[idx]; _rebuild_panel())
			panel_box.add_child(ob_psu)
			_lbl(panel_box, _builder_stats_text(), 14, COL_TEAL, true)
			var bc := _builder_custom()
			var bb := _btn(panel_box, "Собрать «%s» — %s" % [_builder_name(), fmt_money(int(bc.cost))], true, "wrench")
			bb.custom_minimum_size = Vector2(0, 48)
			bb.disabled = money < int(bc.cost) or _builder_locked() != ""
			bb.pressed.connect(_on_build_custom)
		"chipfab":
			_lbl(panel_box, "Спроектируй свой чип: вид, техпроцесс и масштаб. Готовый чип сразу доступен в конструкторе серверов.", 13, Color(0.62, 0.68, 0.73), true)
			_lbl(panel_box, "Тип чипа:", 13, COL_AMBER)
			var fk_ob := OptionButton.new()
			for fk in ["gpu", "tpu", "cpu", "ram"]:
				fk_ob.add_item({"gpu": "GPU — ускоритель", "tpu": "TPU — тензорный", "cpu": "CPU — процессор", "ram": "RAM — память"}[fk])
				if fk == sel_fab_kind:
					fk_ob.selected = fk_ob.item_count - 1
			fk_ob.item_selected.connect(func(idx: int) -> void: sel_fab_kind = ["gpu", "tpu", "cpu", "ram"][idx]; _rebuild_panel())
			panel_box.add_child(fk_ob)
			_lbl(panel_box, "Техпроцесс:", 13, COL_AMBER)
			var fn_ob := OptionButton.new()
			var fn_keys: Array = []
			for nk in FAB_NODES:
				var nlocked: bool = FAB_NODES[nk].has("req") and not research.has(str(FAB_NODES[nk].req))
				fn_ob.add_item(("%s (закрыто)" % FAB_NODES[nk].name) if nlocked else FAB_NODES[nk].name)
				fn_ob.set_item_disabled(fn_keys.size(), nlocked)
				fn_keys.append(nk)
				if nk == sel_fab_node:
					fn_ob.selected = fn_keys.size() - 1
			fn_ob.item_selected.connect(func(idx: int) -> void: sel_fab_node = fn_keys[idx]; _rebuild_panel())
			panel_box.add_child(fn_ob)
			_lbl(panel_box, "Масштаб:", 13, COL_AMBER)
			var fs_ob := OptionButton.new()
			var fs_keys: Array = []
			for sk in FAB_SCALES:
				fs_ob.add_item("Типоразмер %s — %d ядер / %d ГБ" % [sk, int(FAB_SCALES[sk].cores), int(FAB_SCALES[sk].mem)])
				fs_keys.append(sk)
				if sk == sel_fab_scale:
					fs_ob.selected = fs_keys.size() - 1
			fs_ob.item_selected.connect(func(idx: int) -> void: sel_fab_scale = fs_keys[idx]; _rebuild_panel())
			panel_box.add_child(fs_ob)
			_lbl(panel_box, _fab_preview_text(), 13, COL_TEAL, true)
			var fcomp := _fab_compute(sel_fab_kind, sel_fab_node, sel_fab_scale)
			var fkey2 := _fab_key(sel_fab_kind, sel_fab_node, sel_fab_scale)
			var ftotal := int(fcomp.unit) + (0 if fab_rd.has(fkey2) else int(fcomp.rd))
			var fbb := _btn(panel_box, "Изготовить чип — %s" % fmt_money(ftotal), true, "chip")
			fbb.custom_minimum_size = Vector2(0, 48)
			fbb.disabled = money < ftotal or _fab_locked()
			fbb.pressed.connect(_on_fab_build)
			if not fab_chips.is_empty():
				_section("ТВОИ ЧИПЫ")
				for chip in fab_chips:
					_lbl(panel_box, "%s · %s · %d TF · %.1f кВт" % [str(chip.name), str(chip.kind), int(chip.tf), float(chip.power)], 12.5, COL_TEAL, true)
		"storage":
			if storage_all.is_empty():
				_lbl(panel_box, "Склад пуст. Купи готовую сборку во вкладке «Пресеты» или собери машину в «Конструкторе».", 13, Color(0.62, 0.68, 0.73), true)
			else:
				for srv in storage_all:
					var c: Dictionary = srv.get("custom", {})
					var st := "%d TFLOPS · %.1f кВт · RAM %d ГБ · ядер %d" % [int(c.get("gpu_tf", 0)), float(c.get("power_used", 0.0)), int(c.get("ram_gb", 0)), int(c.get("cores", 0))]
					var v2 := _card(str(srv.name), "", st, "server")
					var row := HBoxContainer.new()
					v2.add_child(row)
					var ib := _btn(row, "Поставить в стойку", true, "rack")
					ib.pressed.connect(_install_first_free.bind(int(srv.id)))
					var refund := int(int(c.get("cost", 600)) * 0.5)
					var sb2 := _btn(row, "Продать +%s" % fmt_money(refund), false, "coin")
					sb2.pressed.connect(_sell_server_by_id.bind(int(srv.id)))
		"hall":
			var stage_cost := int(STAGE_COSTS[stage]) if stage < 4 else 0
			var vstage := _card("Помещение: %s" % STAGE_NAMES[stage], "Доступно стоек: %d · предел слотов: %d. Следующая стадия открывает больше стоек и поднимает лимит слотов." % [int(STAGE_RACKS[stage]), int(STAGE_CAPS[stage])], "", "layers")
			var stage_b := _btn(vstage, "Мегацентр — потолок" if stage >= 4 else ("Расширить до «%s» — %s" % [STAGE_NAMES[stage + 1], fmt_money(stage_cost)]), stage < 4, "layers")
			stage_b.disabled = stage >= 4 or money < stage_cost
			stage_b.pressed.connect(_on_stage_up)
			var lvl := int((slots - 6) / 4)
			var cost := int(round(4000.0 * pow(1.65, float(lvl))))
			var v3 := _card("Расширить зал · +4 слота", "Сейчас вместимость: %d серверов. Слоты видны во вкладке «Стойки»." % slots, "", "layers")
			var b2 := _btn(v3, "Расширить — %s" % fmt_money(cost), true, "layers")
			b2.disabled = money < cost or slots >= int(STAGE_CAPS[stage])
			if slots >= int(STAGE_CAPS[stage]):
				b2.text = "Лимит слотов этой стадии"
			b2.pressed.connect(_on_expand.bind(cost))
		_:
			_section("АРЕНДА ОБЛАКА")
			_lbl(panel_box, "Нет своих серверов? Арендуй мощности у провайдера — оплата поминутно, электричество зала не тратится.", 12.5, Color(0.62, 0.68, 0.73), true)
			var rentrow := HBoxContainer.new()
			rentrow.add_theme_constant_override("separation", 6)
			panel_box.add_child(rentrow)
			var rob := OptionButton.new()
			var rkeys: Array = []
			for rk in RENT_OPTS:
				rob.add_item("%s · %s/мин" % [RENT_OPTS[rk].name, fmt_money(int(float(RENT_OPTS[rk].rate) * 60.0))])
				rkeys.append(rk)
				if rk == sel_rent_key:
					rob.selected = rkeys.size() - 1
			rob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rob.item_selected.connect(func(idx: int) -> void: sel_rent_key = rkeys[idx]; _rebuild_panel())
			rentrow.add_child(rob)
			var rent_active: bool = rent_tf > 0.0
			var rbb := _btn(rentrow, "Отменить аренду" if rent_active else "Арендовать (плата при обучении)", not rent_active, "cpu")
			rbb.pressed.connect(_on_rent_toggle)
			var pkeys: Array = SERVER_TYPES.keys()
			for pi in range(0, pkeys.size(), 2):
				var prow := HBoxContainer.new()
				prow.add_theme_constant_override("separation", 8)
				panel_box.add_child(prow)
				for pj in range(pi, mini(pi + 2, pkeys.size())):
					_preset_tile(prow, str(pkeys[pj]))

func _rack_matches(r: int, occ: int, max_t: float) -> bool:
	match rack_filter:
		"busy":
			return occ > 0
		"empty":
			return occ == 0
		"free":
			return occ > 0 and occ < 6
		"hot":
			return max_t >= 78.0
		"oc":
			for s_idx in range(6):
				var srv0 := _server_at(r, s_idx)
				if not srv0.is_empty() and float(srv0.get("oc", 0.0)) > 0.0:
					return true
			return false
	return true

func _on_pick_rack(r: int) -> void:
	sel_rack = clampi(r, 0, 17)
	focus_rack = sel_rack
	_rebuild_panel()

func _on_rack_search(le: LineEdit) -> void:
	rack_search = le.text
	var q := rack_search.strip_edges().to_lower()
	if q == "":
		return
	for srv in servers:
		if str(srv.get("name", "")).to_lower().contains(q):
			if int(srv.get("rack", -1)) >= 0:
				sel_rack = int(srv.rack)
				focus_rack = sel_rack
				toast("Найден: %s в R-%d" % [str(srv.name), sel_rack + 1])
			else:
				toast("%s — на складе, поставь в стойку" % str(srv.name))
			_rebuild_panel()
			return
	toast("Не найдено: " + rack_search)

func _panel_racks() -> void:
	var a := agg()
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	panel_box.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(452, 0)
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	_lbl(left, "Установлено %d/%d · свободно %.1f кВт" % [_installed_count(), slots, maxf(0.0, float(a.power_cap) - float(a.power_used))], 13, Color(0.7, 0.75, 0.8), true).custom_minimum_size.x = 440
	var storage := _storage_list()
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	left.add_child(srow)
	var le := LineEdit.new()
	le.text = rack_search
	le.placeholder_text = "Найти сервер по имени..."
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srow.add_child(le)
	var fb := _btn(srow, "Найти")
	fb.pressed.connect(_on_rack_search.bind(le))
	le.text_submitted.connect(func(_t: String) -> void: _on_rack_search(le))
	var fob := OptionButton.new()
	for fd in [["all", "Все стойки"], ["busy", "Занятые"], ["empty", "Пустые"], ["free", "Есть свободные слоты"], ["hot", "Горячие ≥78°C"], ["oc", "С разгоном"]]:
		fob.add_item(fd[1])
		fob.set_item_metadata(fob.item_count - 1, fd[0])
		if str(fd[0]) == rack_filter:
			fob.selected = fob.item_count - 1
	fob.custom_minimum_size = Vector2(200, 0)
	fob.item_selected.connect(func(idx: int) -> void: rack_filter = str(fob.get_item_metadata(idx)); _rebuild_panel())
	left.add_child(fob)
	_lbl(left, "КАРТА СТОЕК (клик — деталь справа)", 12, Color(0.55, 0.6, 0.66))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	left.add_child(grid)
	for r in range(18):
		var occ := 0
		var max_t := 0.0
		for s_idx in range(6):
			var srv0 := _server_at(r, s_idx)
			if not srv0.is_empty():
				occ += 1
				max_t = maxf(max_t, float(srv0.temp))
		if not _rack_matches(r, occ, max_t) and r != sel_rack:
			continue
		var tile_txt := "R-%d\n%d/6" % [r + 1, occ]
		if occ > 0:
			tile_txt += "\n%.0f°C" % max_t
		var tile := _btn(grid, tile_txt, r == sel_rack, "rack")
		tile.custom_minimum_size = Vector2(140, 64)
		tile.toggle_mode = true
		tile.button_pressed = r == sel_rack
		if max_t > 85.0:
			tile.add_theme_color_override("font_color", Color(1.0, 0.5, 0.42))
			tile.add_theme_color_override("font_pressed_color", Color(1.0, 0.5, 0.42))
		elif max_t > 70.0:
			tile.add_theme_color_override("font_color", Color(1.0, 0.8, 0.45))
			tile.add_theme_color_override("font_pressed_color", Color(1.0, 0.8, 0.45))
		tile.pressed.connect(_on_pick_rack.bind(r))
	_lbl(left, "● занято · пусто — серым · красный текст — перегрев", 11, Color(0.55, 0.6, 0.66), true).custom_minimum_size.x = 440
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	var sel_occ := 0
	var sel_maxt := 0.0
	for s_idx in range(6):
		var srv0 := _server_at(sel_rack, s_idx)
		if not srv0.is_empty():
			sel_occ += 1
			sel_maxt = maxf(sel_maxt, float(srv0.temp))
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	right.add_child(nav)
	var prev_b := _btn(nav, "< Пред")
	prev_b.pressed.connect(_on_pick_rack.bind(sel_rack - 1))
	var nav_lbl := _lbl(nav, "R-%d · занято %d/6 · макс. %.0f°C" % [sel_rack + 1, sel_occ, sel_maxt], 15, COL_AMBER)
	nav_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var next_b := _btn(nav, "След >")
	next_b.pressed.connect(_on_pick_rack.bind(sel_rack + 1))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.15, 0.17, 0.19), Color(0.32, 0.36, 0.42), 10, 1))
	right.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	_lbl(v, "R-%d · занято %d/6" % [sel_rack + 1, sel_occ], 14, Color(0.95, 0.92, 0.85))
	for s_idx in range(6):
		var srv := _server_at(sel_rack, s_idx)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		if srv.is_empty():
			var el := _lbl(row, "Слот %d — пусто" % (s_idx + 1), 13, Color(0.5, 0.55, 0.6))
			el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if not storage.is_empty():
				var ob := OptionButton.new()
				ob.custom_minimum_size = Vector2(260, 0)
				for cand in storage:
					ob.add_item(str(cand.name))
					ob.set_item_metadata(ob.item_count - 1, int(cand.id))
				row.add_child(ob)
				var ib := _btn(row, "Поставить", false, "rack")
				ib.pressed.connect(_on_install_slot.bind(sel_rack, s_idx, ob))
			else:
				_lbl(row, "нет серверов на складе", 12, Color(0.5, 0.55, 0.6))
		else:
			var c: Dictionary = srv.get("custom", {})
			var sl := _lbl(row, "%d. %s" % [s_idx + 1, str(srv.name)], 13, Color(0.88, 0.9, 0.92))
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tcol: Color = COL_RED if float(srv.temp) >= 85.0 else (COL_AMBER if float(srv.temp) >= 70.0 else COL_TEAL)
			_lbl(row, "%.0f°C · OC %d%%" % [float(srv.temp), int(float(srv.get("oc", 0.0)) * 100.0)], 13, tcol)
			var ocb := _btn(row, "OC ▸", false, "gear")
			ocb.tooltip_text = "Разгон: %d%% (клик — +10%%, после 30%% сброс)" % int(float(srv.get("oc", 0.0)) * 100.0)
			ocb.pressed.connect(_on_oc_cycle.bind(int(srv.id)))
			var un := _btn(row, "Снять")
			un.pressed.connect(_on_uninstall.bind(int(srv.id)))
			var sellb := _btn(row, "Продать +%s" % fmt_money(int(int(c.get("cost", 600)) * 0.5)), false, "coin")
			sellb.pressed.connect(_sell_server_by_id.bind(int(srv.id)))

	if storage.is_empty():
		_lbl(right, "Склад пуст: купи готовую сборку или собери свою во вкладке «Серверы».", 12.5, Color(0.62, 0.68, 0.73), true).custom_minimum_size.x = 600

func _on_oc_cycle(sid: int) -> void:
	var srv := _find_server(sid)
	if srv.is_empty():
		return
	var cur := clampf(float(srv.get("oc", 0.0)), 0.0, 0.3)
	var nxt := cur + 0.1
	if nxt > 0.31:
		nxt = 0.0
	if nxt > cur:
		var a := agg()
		var gain := float(srv.custom.power_used) * (nxt - cur) * 0.8
		if float(a.power_used) + gain > float(a.power_cap):
			log_line("Разгон не входит в лимит мощности", "#ff6b57")
			return
	srv["oc"] = nxt
	log_line("%s: разгон %d%%" % [srv.name, int(nxt * 100.0)])
	_after_action()

func _seg_group(parent: Node, items: Array, kind: String, sel: String, min_h: float) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var grp := ButtonGroup.new()
	var out: Dictionary = {}
	for it in items:
		var txt := str(it[1])
		if str(it[2]) != "":
			txt += "\n" + str(it[2])
		var b := _btn(row, txt)
		b.custom_minimum_size = Vector2(0, min_h)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_group = grp
		b.add_theme_font_size_override("font_size", 12)
		b.disabled = bool(it[3])
		b.set_meta("locked", bool(it[3]))
		if str(it[4]) != "":
			b.tooltip_text = str(it[4])
		b.set_pressed_no_signal(str(it[0]) == sel)
		b.pressed.connect(_on_seg_pick.bind(kind, str(it[0])))
		out[str(it[0])] = b
	return out

func _on_seg_pick(kind: String, key: String) -> void:
	match kind:
		"type":
			sel_type = key
		"size":
			sel_size = key
		"data":
			sel_data = key
		"arch":
			sel_arch = key
		"lr":
			sel_lr = key
		"batch":
			sel_batch = key
	_update_lab_estimate()

func _quality_bar(score: float) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.min_value = 0.0
	meter.max_value = 100.0
	meter.value = score
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(0, 12)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.35, 0.25).lerp(Color(0.5, 0.8, 0.35), clampf(score / 100.0, 0.0, 1.0))
	fill.set_corner_radius_all(3)
	var bgst := StyleBoxFlat.new()
	bgst.bg_color = Color(0.08, 0.09, 0.1)
	bgst.set_corner_radius_all(3)
	meter.add_theme_stylebox_override("fill", fill)
	meter.add_theme_stylebox_override("background", bgst)
	return meter

func _score_forecast() -> float:
	var a := agg()
	var data: Dictionary = DATASETS[sel_data]
	var archd: Dictionary = ARCHS[sel_arch]
	var q := float(data.q)
	if sel_data == "synth" and research.has("synth_gen"):
		q = minf(0.99, q * 1.03)
	var score := q * 100.0 * (0.65 + 0.35 * (1.0 - exp(-float(sel_epochs) * 0.9)))
	score *= 1.0 + minf(0.28, float(a.nvme_tb) / 8.0 * 0.04)
	score *= float(LR_OPTS[sel_lr].q) * float(BATCH_OPTS[sel_batch].q)
	score *= float(archd.quality)
	if research.has("lora"):
		score *= 1.06
	if research.has("data_pipe"):
		score *= 1.04
	score *= 1.0 + 0.01 * float(_role_levels("ml")) + 0.015 * float(_role_levels("data"))
	return clampf(score, 5.0, 99.0)

func _preview_pts(fc: float) -> Array:
	var pts: Array = []
	var steps := 20
	var denom := maxf(0.001, 1.0 - exp(-2.9))
	for i in range(steps + 1):
		var p := float(i) / float(steps)
		var loss := 2.9 * exp(-3.1 * p) + 0.06
		var acc := fc * (1.0 - exp(-2.9 * p)) / denom
		pts.append(Vector3(p, clampf(loss / 3.2, 0.0, 1.0), clampf(acc / 100.0, 0.0, 1.0)))
	return pts

func _panel_lab(a: Dictionary) -> void:
	seg_groups.clear()
	check_labels.clear()
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	panel_box.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(252, 0)
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	_lbl(left, "Задача:", 13, COL_AMBER)
	var t_items: Array = []
	for k in MODEL_TYPES:
		t_items.append([k, {"chat": "Чат-бот", "code": "Код", "image": "Картинки", "voice": "Голос", "analyst": "Аналитик"}.get(k, MODEL_TYPES[k].name), "", false, str(MODEL_TYPES[k].name)])
	seg_groups["type"] = _seg_group(left, t_items, "type", sel_type, 36.0)
	_lbl(left, "Размер:", 13, COL_AMBER)
	var s_items: Array = []
	for k in SIZES:
		var slocked: bool = SIZES[k].has("req") and not research.has(str(SIZES[k].req))
		var stooltip := ""
		if slocked:
			stooltip = "Нужно исследование: " + str(RESEARCH[str(SIZES[k].req)].name)
		s_items.append([k, SIZES[k].label, "RAM %d ГБ" % int(RAM_REQ.get(k, 0)), slocked, stooltip])
	seg_groups["size"] = _seg_group(left, s_items, "size", sel_size, 46.0)
	_lbl(left, "Датасет:", 13, COL_AMBER)
	var d_items: Array = []
	var d_short := {"web": "Веб-скрейп", "wiki": "Курируемый", "synth": "Синтетика"}
	for k in DATASETS:
		var dcost := int(DATASETS[k].cost)
		if k == "synth" and research.has("synth_gen"):
			dcost -= int(dcost * 0.3)
		d_items.append([k, d_short.get(k, DATASETS[k].name), "качество %d%% · %s" % [int(DATASETS[k].q * 100.0), fmt_money(dcost)], false, str(DATASETS[k].name)])
	seg_groups["data"] = _seg_group(left, d_items, "data", sel_data, 46.0)
	_lbl(left, "Архитектура:", 13, COL_AMBER)
	var a_short := {"rnn": "Gen1 MLP", "transformer": "Gen2 Transf.", "moe": "Gen3 MoE", "diffusion": "Gen4 Diff.", "agi": "Gen5 AGI"}
	var a_items: Array = []
	for k in ARCHS:
		var alocked: bool = str(ARCHS[k].get("req", "")) != "" and not research.has(str(ARCHS[k].req))
		var atooltip := ""
		if alocked:
			atooltip = "Нужно исследование: " + str(RESEARCH[str(ARCHS[k].req)].name)
		a_items.append([k, a_short.get(k, ARCHS[k].name), "×%.2f · ×%.1f" % [float(ARCHS[k].quality), float(ARCHS[k].work)], alocked, atooltip])
	seg_groups["arch"] = _seg_group(left, a_items, "arch", sel_arch, 46.0)
	arch_detail_lbl = _lbl(left, "", 12, COL_TEAL, true)
	arch_detail_lbl.custom_minimum_size.x = 460
	_lbl(left, "LR и батч:", 13, COL_AMBER)
	var lr_short := {"low": "Низкий ×0.55", "std": "Стандарт ×1.0", "high": "Высокий ×1.65"}
	var lr_items: Array = []
	for k in LR_OPTS:
		lr_items.append([k, lr_short.get(k, LR_OPTS[k].name), "", false, str(LR_OPTS[k].name)])
	seg_groups["lr"] = _seg_group(left, lr_items, "lr", sel_lr, 34.0)
	var b_short := {"small": "Малый ×0.8", "std": "Стандарт", "large": "Большой ×1.25"}
	var b_items: Array = []
	for k in BATCH_OPTS:
		b_items.append([k, b_short.get(k, BATCH_OPTS[k].name), "", false, str(BATCH_OPTS[k].name)])
	seg_groups["batch"] = _seg_group(left, b_items, "batch", sel_batch, 34.0)
	hyper_detail_lbl = _lbl(left, "", 12, COL_TEAL, true)
	hyper_detail_lbl.custom_minimum_size.x = 460
	var er := HBoxContainer.new()
	left.add_child(er)
	_lbl(er, "Эпохи:", 13, COL_AMBER)
	epoch_val_lbl = _lbl(er, str(sel_epochs), 13, Color(1.0, 0.82, 0.53))
	epoch_slider = HSlider.new()
	epoch_slider.min_value = 1
	epoch_slider.max_value = 8
	epoch_slider.step = 1
	epoch_slider.value = sel_epochs
	epoch_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	epoch_slider.value_changed.connect(func(v: float) -> void:
		sel_epochs = int(v)
		if epoch_val_lbl:
			epoch_val_lbl.text = str(sel_epochs)
		_update_lab_estimate())
	er.add_child(epoch_slider)
	_lbl(right, "ПРОГНОЗ КАЧЕСТВА", 12, Color(0.55, 0.6, 0.66))
	forecast_lbl = _lbl(right, "≈—", 22, COL_AMBER)
	forecast_bar = _quality_bar(50.0)
	right.add_child(forecast_bar)
	chart = Chart.new()
	chart.custom_minimum_size = Vector2(0, 140)
	right.add_child(chart)
	_lbl(right, "ПРОВЕРКИ", 12, Color(0.55, 0.6, 0.66))
	for ck in ["money", "gpu", "ram", "arch"]:
		check_labels[ck] = _lbl(right, "", 12.5, COL_TEAL, true)
		(check_labels[ck] as Label).custom_minimum_size.x = 240
	_update_lab_estimate()
	_sync_chart()

func _on_models_filter(key: String) -> void:
	models_filter = key
	if sel_tab == "models":
		_rebuild_panel()

func _model_status_color(m: Dictionary) -> Color:
	if not training.is_empty() and bool(training.get("finetune", false)) and int(training.get("model_id", -999)) == int(m.id):
		return COL_TEAL
	if m.status == "deployed":
		return COL_GREEN
	return COL_AMBER

func _panel_models() -> void:
	var n_dep := 0
	var n_ready := 0
	var income_sum := 0.0
	for m in models:
		if m.status == "deployed":
			n_dep += 1
			income_sum += model_income(m)
		elif m.status == "ready":
			n_ready += 1
	if models_summary_lbl:
		models_summary_lbl.text = "Моделей: %d · в проде: %d · готово: %d · доход $%.1f/сек" % [models.size(), n_dep, n_ready, income_sum]
	for fk in models_filter_btns:
		var fbtn: Button = models_filter_btns[fk]
		if is_instance_valid(fbtn):
			fbtn.set_pressed_no_signal(fk == models_filter)
	if models.is_empty():
		_lbl(panel_box, "Моделей пока нет. Обучи первую во вкладке «Обучение»: Nano, курируемый датасет, 2–3 эпохи.", 14, Color(0.65, 0.7, 0.75), true)
		var go := _btn(panel_box, "В обучение", true, "brain")
		go.pressed.connect(_on_tab.bind("lab"))
		return
	var shown := 0
	for m in models:
		if models_filter == "ready" and m.status != "ready":
			continue
		if models_filter == "deployed" and m.status != "deployed":
			continue
		shown += 1
		_model_row(m)
	if shown == 0:
		_lbl(panel_box, "По этому фильтру пусто.", 13, Color(0.62, 0.68, 0.73), true)

func _model_row(m: Dictionary) -> void:
	var st_col := _model_status_color(m)
	var p := PanelContainer.new()
	var sty := _style(Color(0.15, 0.17, 0.19), st_col)
	sty.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sty)
	panel_box.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	var model_icon: String = {"chat": "chat", "code": "code", "image": "image", "voice": "voice", "analyst": "chart"}.get(str(m.type), "box")
	var tr := TextureRect.new()
	var itex := _icon(model_icon)
	if itex:
		tr.texture = itex
		tr.custom_minimum_size = Vector2(42, 42)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tr)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 2)
	row.add_child(mid)
	var finetuning_me: bool = st_col == COL_TEAL
	var status_txt := "Дообучение..." if finetuning_me else ("В ПРОДЕ" if m.status == "deployed" else "ГОТОВА")
	_lbl(mid, "%s — %s" % [m.name, MODEL_TYPES[m.type].name], 14, Color(0.95, 0.92, 0.85))
	_lbl(mid, "%s · %s · эпох: %d · %s" % [SIZES[m.size].label, ARCHS.get(str(m.get("arch", "transformer")), ARCHS["transformer"]).name, int(m.epochs), status_txt], 12, Color(0.62, 0.68, 0.73))
	if m.status == "deployed":
		_lbl(mid, "$%.1f/сек · пользователей: %d · заработано %s" % [model_income(m), int(m.users), fmt_money(int(m.earned))], 12, COL_GREEN)
	var meter := _quality_bar(float(m.score))
	meter.custom_minimum_size = Vector2(0, 10)
	mid.add_child(meter)
	var sc := _lbl(row, "%.1f%%" % float(m.score), 16, COL_GREEN if float(m.score) >= 75.0 else (COL_AMBER if float(m.score) >= 55.0 else COL_RED))
	sc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var acts := VBoxContainer.new()
	acts.add_theme_constant_override("separation", 4)
	row.add_child(acts)
	if m.status == "ready" and not finetuning_me:
		var dep := _btn(acts, "Деплой", true, "rocket")
		dep.custom_minimum_size = Vector2(118, 34)
		dep.pressed.connect(_on_deploy.bind(int(m.id)))
	elif m.status == "deployed" and not finetuning_me:
		var badge := _lbl(acts, "● В ПРОДЕ", 13, COL_GREEN)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 4)
	acts.add_child(arow)
	var ft_cost := int(float(SIZES[m.size].build) * 0.25) + 400
	var ftb := _btn(arow, "Дообучить %s" % fmt_money(ft_cost), false, "wrench")
	ftb.disabled = finetuning_me or not training.is_empty() or money < ft_cost
	ftb.pressed.connect(_on_finetune.bind(int(m.id)))
	var sell := _btn(arow, "Продать %s" % fmt_money(sell_price(m)), false, "coin")
	sell.disabled = finetuning_me
	sell.pressed.connect(_on_sell.bind(int(m.id)))
	var is_pending := pending_delete_id == int(m.id)
	var del := _btn(arow, "Точно?" if is_pending else "", is_pending, "trash")
	del.custom_minimum_size = Vector2(38, 34)
	del.tooltip_text = "Удалить модель"
	del.pressed.connect(_on_delete_model.bind(int(m.id)))

func _research_depth(key: String) -> int:
	var d := 0
	var cur := key
	var guard := 0
	while guard < 12:
		var r: Dictionary = RESEARCH.get(cur, {})
		var rq := str(r.get("req", ""))
		if rq == "":
			break
		cur = rq
		d += 1
		guard += 1
	return d

func _role_count(role: String) -> int:
	var n := 0
	for w in workers:
		if w.role == role:
			n += 1
	return n

func _hire_cost(role: String) -> int:
	return int(float(WORKER_ROLES[role].base_cost) * pow(1.8, float(_role_count(role))))

func _on_hire(role: String) -> void:
	var cost := _hire_cost(role)
	if money < cost:
		log_line("Не хватает на найм: %s" % fmt_money(cost), "#ff6b57")
		return
	money -= cost
	workers.append({"id": uid_counter, "role": role, "level": 1, "xp": 0})
	uid_counter += 1
	log_line("Нанят: %s (−%s, зарплата $%.2f/сек)" % [WORKER_ROLES[role].name, fmt_money(cost), 0.12], "#9dc46a")
	toast("Нанят: " + str(WORKER_ROLES[role].name))
	_after_action()

func _on_fire(wid: int) -> void:
	var before := workers.size()
	workers = workers.filter(func(w: Dictionary) -> bool: return int(w.id) != wid)
	if workers.size() < before:
		log_line("Сотрудник уволен")
		_after_action()

func _grant_xp(roles: Array) -> void:
	for w in workers:
		if not roles.has(str(w.role)):
			continue
		w.xp = int(w.xp) + 1
		while int(w.level) < 5 and int(w.xp) >= 3 * int(w.level):
			w.xp = int(w.xp) - 3 * int(w.level)
			w.level = int(w.level) + 1
			log_line("%s повысился до Lv%d" % [WORKER_ROLES[str(w.role)].name, int(w.level)], "#ffcf87")
			toast("%s → Lv%d" % [WORKER_ROLES[str(w.role)].name, int(w.level)])

func _on_research_branch(b: String) -> void:
	research_branch_f = b
	_rebuild_panel()

func _panel_research() -> void:
	_lbl(panel_box, "Очки исследований: %d (обученные модели, заказы, сотрудники)" % rp, 13, COL_AMBER, true)
	var chiprow := HBoxContainer.new()
	chiprow.add_theme_constant_override("separation", 6)
	panel_box.add_child(chiprow)
	var cgrp := ButtonGroup.new()
	var branch_icons := {"compute": "chip", "efficiency": "bolt", "arch": "brain", "data": "db", "commerce": "coin"}
	var all_btns: Array = [["all", "Все ветки", "layers"]]
	for bk in BRANCHES:
		all_btns.append([bk, BRANCHES[bk], branch_icons.get(bk, "flask")])
	for bd in all_btns:
		var bb2 := _btn(chiprow, bd[1], false, bd[2])
		bb2.toggle_mode = true
		bb2.button_group = cgrp
		bb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb2.set_pressed_no_signal(research_branch_f == str(bd[0]))
		bb2.pressed.connect(_on_research_branch.bind(str(bd[0])))
	for branch in BRANCHES:
		if research_branch_f != "all" and branch != research_branch_f:
			continue
		_section(BRANCHES[branch])
		for key in RESEARCH:
			var r: Dictionary = RESEARCH[key]
			if str(r.get("branch", "")) != branch:
				continue
			var req := str(r.get("req", ""))
			var req_ok: bool = req == "" or research.has(req)
			var owned: bool = research.has(key)
			var depth := _research_depth(key)
			var indent := ""
			for di in depth:
				indent += "    "
			var desc := str(r.desc)
			if not req_ok:
				desc += "\nТребуется: " + str(RESEARCH[req].name)
			var stats := "изучено" if owned else ("доступно" if req_ok else "заблокировано")
			var branch_icon: String = {"compute": "chip", "efficiency": "bolt", "arch": "brain", "data": "db", "commerce": "coin"}.get(branch, "flask")
			var v := _card(indent + str(r.name), desc, stats, branch_icon)
			var b := _btn(v, "Изучено" if owned else "Изучить — %d очк." % int(r.cost), req_ok and not owned and rp >= int(r.cost))
			b.disabled = owned or not req_ok or rp < int(r.cost)
			b.pressed.connect(_on_research.bind(key))
	_section("КОМАНДА · зарплаты $%.2f/сек" % _salary_total())
	for role in WORKER_ROLES:
		var rd: Dictionary = WORKER_ROLES[role]
		var cnt := _role_count(role)
		var lv := _role_levels(role)
		var v2 := _card("%s — в штате %d (сумма уровней %d)" % [rd.name, cnt, lv], str(rd.desc), "найм: %s" % fmt_money(_hire_cost(role)))
		var hb := _btn(v2, "Нанять · %s" % fmt_money(_hire_cost(role)), true, "users")
		hb.disabled = money < _hire_cost(role)
		hb.pressed.connect(_on_hire.bind(role))
	if not workers.is_empty():
		_section("СОТРУДНИКИ")
		for w in workers:
			var role_name: String = WORKER_ROLES[str(w.role)].name
			var need := 3 * int(w.level)
			var v3 := _card("%s · Lv%d" % [role_name, int(w.level)], "опыт %d/%d · зарплата $%.2f/сек" % [int(w.xp), need, 0.12 * float(w.level)], "")
			var fb := _btn(v3, "Уволить")
			fb.pressed.connect(_on_fire.bind(int(w.id)))

func _contract_best(c: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -1.0
	for m in models:
		if m.type == c.type and float(m.score) > best_score:
			best_score = float(m.score)
			best = m
	return best

func _contract_ready(c: Dictionary) -> bool:
	if bool(c.done):
		return false
	var best := _contract_best(c)
	return not best.is_empty() and float(best.score) >= float(c.min_score)

func _contract_rank(c: Dictionary) -> int:
	if bool(c.done):
		return 2
	return 0 if _contract_ready(c) else 1

func _panel_orders() -> void:
	var ready_n := 0
	var ready_sum := 0
	for c in contracts:
		if _contract_ready(c):
			ready_n += 1
			ready_sum += int(c.reward)
	var next_in := int(ceil(maxf(0.0, float(next_contract_at) - game_time)))
	var head_txt := "Готово к сдаче: %d · доступно %s" % [ready_n, fmt_money(ready_sum)]
	head_txt += " · очередь полна" if contracts.size() >= 6 else " · следующий заказ ~%d сек" % next_in
	_lbl(panel_box, head_txt, 14, COL_AMBER, true)
	if contracts.is_empty():
		_lbl(panel_box, "Заказов пока нет. Первый придёт через ~25 секунд после старта игры.", 14, Color(0.65, 0.7, 0.75), true)
		var go2 := _btn(panel_box, "В обучение", true, "brain")
		go2.pressed.connect(_on_tab.bind("lab"))
		return
	var sorted_c := contracts.duplicate()
	sorted_c.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var rx := _contract_rank(x)
		var ry := _contract_rank(y)
		if rx != ry:
			return rx < ry
		var bx := _contract_best(x)
		var by := _contract_best(y)
		var dx := float(x.min_score) - (float(bx.score) if not bx.is_empty() else 0.0)
		var dy := float(y.min_score) - (float(by.score) if not by.is_empty() else 0.0)
		if absf(dx - dy) > 0.01:
			return dx < dy
		return int(x.reward) > int(y.reward))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	panel_box.add_child(grid)
	for c in sorted_c:
		var done: bool = bool(c.done)
		var ready := _contract_ready(c)
		var best := _contract_best(c)
		var p := PanelContainer.new()
		var border_c: Color = Color(0.35, 0.4, 0.45) if done else (COL_GREEN if ready else Color(0.35, 0.38, 0.44))
		var sty := _style(Color(0.15, 0.17, 0.19), border_c, 12, 2)
		p.add_theme_stylebox_override("panel", sty)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		p.add_child(v)
		var hrow := HBoxContainer.new()
		v.add_child(hrow)
		var cl := _lbl(hrow, str(c.client), 14, Color(0.95, 0.92, 0.85))
		cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lbl(hrow, "+%s" % fmt_money(int(c.reward)), 15, COL_AMBER)
		_lbl(v, "%s · %s · награда +2 RP" % [MODEL_TYPES[c.type].name, SIZES[c.size].label], 12, Color(0.62, 0.68, 0.73), true).custom_minimum_size.x = 700
		if best.is_empty():
			_lbl(v, "Нет модели этого типа · надо ≥%d%%" % int(c.min_score), 12.5, COL_RED, true).custom_minimum_size.x = 700
			var bar0 := _quality_bar(0.0)
			v.add_child(bar0)
		else:
			var pct := clampf(float(best.score) / maxf(1.0, float(c.min_score)) * 100.0, 0.0, 100.0)
			var bar := _quality_bar(pct)
			v.add_child(bar)
			var diff := float(best.score) - float(c.min_score)
			var btxt := "Лучшая «%s» %.0f%% / надо ≥%d%% · %s" % [str(best.name), float(best.score), int(c.min_score), ("+%d ✓" % int(diff)) if diff >= 0.0 else ("%d" % int(diff))]
			_lbl(v, btxt, 12.5, COL_GREEN if diff >= 0.0 else COL_RED, true).custom_minimum_size.x = 700
		var cb := _btn(v, "Выполнено ✓" if done else ("Сдать · +%s" % fmt_money(int(c.reward)) if ready else "Нет модели · надо %d%%" % int(c.min_score)), ready, "cart")
		cb.disabled = done or not ready
		cb.custom_minimum_size = Vector2(0, 40)
		cb.pressed.connect(_on_claim.bind(int(c.id)))

func _update_lab_estimate() -> void:
	var a := agg()
	var size: Dictionary = SIZES[sel_size]
	var data: Dictionary = DATASETS[sel_data]
	var archd: Dictionary = ARCHS[sel_arch]
	var build_cost := int(size.build) + int(data.cost)
	if sel_data == "synth" and research.has("synth_gen"):
		build_cost -= int(int(data.cost) * 0.3)
	var work := float(size.work) * float(data.mult) * (0.55 + float(sel_epochs) * 0.35) * float(archd.work)
	var spd := train_speed(a) * float(LR_OPTS[sel_lr].speed) * float(BATCH_OPTS[sel_batch].speed)
	var secs := work / spd if spd > 0.0 else -1.0
	var sec_str := "нет GPU!" if secs < 0.0 else "~%d сек" % int(ceil(secs))
	var ram_req := int(RAM_REQ.get(sel_size, 0))
	var ram_ok := float(a.ram) >= float(ram_req)
	var arch_locked: bool = str(archd.get("req", "")) != "" and not research.has(str(archd.req))
	var training_busy := not training.is_empty()
	var sel_map := {"type": sel_type, "size": sel_size, "data": sel_data, "arch": sel_arch, "lr": sel_lr, "batch": sel_batch}
	for gname in seg_groups:
		var gdict: Dictionary = seg_groups[gname]
		for kk in gdict:
			var btn: Button = gdict[kk]
			if is_instance_valid(btn):
				btn.set_pressed_no_signal(str(kk) == str(sel_map.get(gname, "")))
				btn.disabled = bool(btn.get_meta("locked", false)) or training_busy
	if epoch_slider and is_instance_valid(epoch_slider):
		epoch_slider.editable = not training_busy
	if arch_detail_lbl and is_instance_valid(arch_detail_lbl):
		arch_detail_lbl.text = "%s: работа ×%.1f · качество ×%.2f · доход ×%.1f%s" % [archd.name, float(archd.work), float(archd.quality), float(archd.income), " · закрыто" if arch_locked else ""]
	if hyper_detail_lbl and is_instance_valid(hyper_detail_lbl):
		hyper_detail_lbl.text = "LR: %+d%% скорость, %+d%% качество · Батч: %+d%% скорость, %+d%% качество" % [int((float(LR_OPTS[sel_lr].speed) - 1.0) * 100.0), int((float(LR_OPTS[sel_lr].q) - 1.0) * 100.0), int((float(BATCH_OPTS[sel_batch].speed) - 1.0) * 100.0), int((float(BATCH_OPTS[sel_batch].q) - 1.0) * 100.0)]
	var fc := _score_forecast()
	if forecast_lbl and is_instance_valid(forecast_lbl):
		forecast_lbl.text = "≈%.0f%%" % fc
	if forecast_bar and is_instance_valid(forecast_bar):
		forecast_bar.value = fc
	var checks := {
		"money": [money >= build_cost, ("✓ Хватает денег: " + fmt_money(build_cost)) if money >= build_cost else ("✗ Нужно " + fmt_money(build_cost))],
		"gpu": [float(a.tflops) > 0.0, ("✓ Кластер: %d TFLOPS" % int(a.tflops)) if float(a.tflops) > 0.0 else "✗ Нет GPU-серверов в стойках"],
		"ram": [ram_ok, ("✓ RAM хватает: %d/%d ГБ" % [int(a.ram), ram_req]) if ram_ok else ("✗ Не хватает RAM: нужно %d ГБ, есть %d" % [ram_req, int(a.ram)])],
		"arch": [not arch_locked, "✓ Архитектура открыта" if not arch_locked else ("✗ Нужна наука: " + str(RESEARCH[str(archd.req)].name))],
	}
	for ck in check_labels:
		var cl: Label = check_labels[ck]
		if is_instance_valid(cl) and checks.has(ck):
			cl.text = str(checks[ck][1])
			cl.add_theme_color_override("font_color", COL_GREEN if bool(checks[ck][0]) else COL_RED)
	if lab_est_lbl and is_instance_valid(lab_est_lbl):
		lab_est_lbl.text = "Стоимость %s · время %s · RAM %d/%d ГБ %s" % [fmt_money(build_cost), sec_str, int(a.ram), ram_req, "OK" if ram_ok else "НЕ ХВАТАЕТ"]
	if lab_start_btn and is_instance_valid(lab_start_btn):
		lab_start_btn.disabled = training_busy or money < build_cost or float(a.tflops) <= 0.0 or not ram_ok or arch_locked
		lab_start_btn.text = "Обучение уже идёт…" if training_busy else "Обучить модель за %s" % fmt_money(build_cost)
	if chart and is_instance_valid(chart) and training.is_empty():
		chart.ghost = true
		chart.pts = _preview_pts(fc)
		chart.queue_redraw()

func _sync_chart() -> void:
	if chart == null or training.is_empty():
		return
	chart.ghost = false
	chart.pts = training.get("history", [])
	chart.queue_redraw()

func agg() -> Dictionary:
	var a := {"tflops": 0.0, "power_used": 0.0, "heat": 0.0, "cool": 6.0, "gpu": 0, "data_cores": 0.0, "ram": 0.0, "nvme_tb": 0.0, "net_bonus": 0.0, "tpu": false, "power_cap": float(power_cap)}
	for srv in servers:
		if int(srv.get("rack", -1)) < 0:
			continue
		var c: Dictionary = srv.get("custom", {})
		if c.is_empty():
			continue
		var oc := clampf(float(srv.get("oc", 0.0)), 0.0, 0.3)
		a.tflops += float(c.get("gpu_tf", 0.0)) * (1.0 + oc)
		a.power_used += _server_power(srv)
		a.heat += float(c.get("gpu_heat", 0.0)) * (1.0 + oc * 1.2) * float(c.get("heat_mult", 1.0)) + float(c.get("cores", 0)) / 128.0 * 0.2
		a.cool += float(c.get("cool_bonus", 0.0))
		a.data_cores += float(c.get("cores", 0))
		a.ram += float(c.get("ram_gb", 0))
		a.nvme_tb += float(c.get("nvme_tb", 0))
		a.net_bonus += float(c.get("net_bonus", 0.0))
		a.power_cap += float(c.get("gen_kw", 0.0))
		if float(c.get("gpu_tf", 0.0)) >= 100.0:
			a.gpu += 1
		if str(c.get("gpu_kind", "")) == "tpu":
			a.tpu = true
	if research.has("quant"):
		a.power_used *= 0.8
	if research.has("fp8"):
		a.power_used *= 0.85
	if rent_tf > 0.0 and not training.is_empty():
		a.tflops += rent_tf
		a.heat += rent_tf / 2000.0
		a["rent_tf"] = rent_tf
	return a

func _server_power(srv: Dictionary) -> float:
	var c: Dictionary = srv.get("custom", {})
	var oc := clampf(float(srv.get("oc", 0.0)), 0.0, 0.3)
	return float(c.get("power_used", 0.0)) * (1.0 + oc * 0.8)

func _role_levels(role: String) -> int:
	var total := 0
	for w in workers:
		if w.role == role:
			total += int(w.level)
	return total

func _salary_total() -> float:
	var total := 0.0
	for w in workers:
		total += 0.12 * float(w.level)
	return total

func hall_temp(a: Dictionary) -> float:
	var load := 1.0 if not training.is_empty() else 0.18
	var target := 30.0 + float(a.heat) * 7.0 * load - (float(a.cool) - 6.0) * 0.55 + ambient_hot
	if research.has("autotune"):
		target -= 6.0
	if research.has("liquid_ops"):
		target -= 4.0
	target -= 1.5 * float(_role_levels("devops"))
	return clampf(target, 22.0, 125.0)

func train_speed(a: Dictionary) -> float:
	if float(a.tflops) <= 0.0:
		return 0.0
	var v := float(a.tflops) / 95.0
	v *= 1.0 + float(a.data_cores) / 128.0 * 0.20
	v *= 1.0 + minf(0.60, float(a.net_bonus))
	if research.has("attention"):
		v *= 1.25
	if research.has("distributed") and int(a.gpu) >= 3:
		v *= 1.30
	if research.has("tpu_fabric") and bool(a.tpu):
		v *= 1.30
	v *= 1.0 + 0.08 * float(_role_levels("ml"))
	return v

func model_income(m: Dictionary) -> float:
	var arch_mm: Dictionary = ARCHS.get(str(m.get("arch", "transformer")), ARCHS["transformer"])
	var v := sqrt(float(SIZES[m.size].b)) * pow(float(m.score) / 50.0, 2.0) * 2.1 * float(MODEL_TYPES[m.type].price) * float(arch_mm.income)
	var bv := float(SIZES[m.size].b)
	if bv > 70.0:
		v *= pow(bv / 70.0, 0.25)
	if research.has("quant"):
		v *= 1.15
	if research.has("fp8"):
		v *= 1.1
	if research.has("pricing"):
		v *= 1.25
	if research.has("moe") and not str(m.get("arch", "transformer")) in ["moe", "diffusion", "agi"]:
		v *= 1.8
	v *= 1.0 + 0.06 * float(_role_levels("sales"))
	return v

func sell_price(m: Dictionary) -> int:
	return int(model_income(m) * 620.0 + float(SIZES[m.size].build) * 0.4)

func net_worth() -> float:
	var w := money
	for srv in servers:
		w += float(srv.get("custom", {}).get("cost", 0)) * 0.55
	for m in models:
		w += model_income(m) * 420.0
	return w

func fmt_money(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = " " + out
	return ("-$" if n < 0 else "$") + out

func _refresh_hotbar() -> void:
	if hotbar_box == null:
		return
	for c in hotbar_box.get_children():
		hotbar_box.remove_child(c)
		c.queue_free()
	var st := _storage_list()
	sel_storage = clampi(sel_storage, 0, maxi(0, st.size() - 1))
	if st.is_empty():
		_lbl(hotbar_box, "пусто — собери сервер у верстака или купи в «Серверах»", 12, Color(0.55, 0.6, 0.66))
		return
	var tag_icon := {"gpu": "chip", "data": "cpu", "store": "db", "cool": "snow", "power": "bolt", "net": "net", "cpu": "server"}
	for i in mini(8, st.size()):
		var srv: Dictionary = st[i]
		var c: Dictionary = srv.get("custom", {})
		var b := _btn(hotbar_box, str(i + 1), i == sel_storage, tag_icon.get(str(c.get("tag", "cpu")), "server"))
		b.custom_minimum_size = Vector2(56, 52)
		b.tooltip_text = "%s · %d TFLOPS · %.1f кВт" % [str(srv.name), int(c.get("gpu_tf", 0)), float(c.get("power_used", 0.0))]
		b.pressed.connect(_on_hotbar_pick.bind(i))

func _on_hotbar_pick(i: int) -> void:
	sel_storage = i
	var st := _storage_list()
	if i >= 0 and i < st.size():
		toast("Выбран: " + str(st[i].name))
	_refresh_hotbar()

func _after_action() -> void:
	_refresh_hotbar()
	_save_game()
	_sync_all_slots()
	_refresh_top()
	_rebuild_panel()
	_update_train_ui()

func _preset_name(key: String) -> String:
	return str(SERVER_TYPES.get(key, {}).get("name", key))

func _preset_custom(key: String) -> Dictionary:
	match key:
		"gpu1":
			return {"gpu_tf": 330.0, "gpu_power": 2.6, "gpu_heat": 1.0, "gpu_kind": "gpu", "cores": 16, "ram_gb": 512, "nvme_tb": 2, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 2.6, "cost": 4500, "tag": "gpu"}
		"gpu2":
			return {"gpu_tf": 1650.0, "gpu_power": 8.5, "gpu_heat": 1.5, "gpu_kind": "gpu", "cores": 64, "ram_gb": 2048, "nvme_tb": 8, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.05, "gen_kw": 0.0, "power_used": 8.5, "cost": 26000, "tag": "gpu"}
		"gpu3":
			return {"gpu_tf": 4400.0, "gpu_power": 15.0, "gpu_heat": 1.25, "gpu_kind": "tpu", "cores": 32, "ram_gb": 4096, "nvme_tb": 8, "heat_mult": 0.8, "cool_bonus": 0.0, "net_bonus": 0.15, "gen_kw": 0.0, "power_used": 15.0, "cost": 95000, "tag": "gpu"}
		"cpu":
			return {"gpu_tf": 25.0, "gpu_power": 0.9, "gpu_heat": 0.25, "gpu_kind": "cpu", "cores": 128, "ram_gb": 1024, "nvme_tb": 4, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 0.9, "cost": 1900, "tag": "data"}
		"store":
			return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.05, "gpu_kind": "cpu", "cores": 16, "ram_gb": 256, "nvme_tb": 64, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 0.6, "cost": 3200, "tag": "store"}
		"cool":
			return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.0, "gpu_kind": "cpu", "cores": 8, "ram_gb": 128, "nvme_tb": 0, "heat_mult": 1.0, "cool_bonus": 14.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 1.3, "cost": 2400, "tag": "cool"}
		"gen":
			return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.0, "gpu_kind": "cpu", "cores": 4, "ram_gb": 128, "nvme_tb": 0, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 10.0, "power_used": 0.2, "cost": 5200, "tag": "power"}
		"net":
			return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.05, "gpu_kind": "cpu", "cores": 16, "ram_gb": 256, "nvme_tb": 0, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.15, "gen_kw": 0.0, "power_used": 0.7, "cost": 7200, "tag": "net"}
	return {"gpu_tf": 0.0, "gpu_power": 0.0, "gpu_heat": 0.0, "gpu_kind": "cpu", "cores": 8, "ram_gb": 128, "nvme_tb": 0, "heat_mult": 1.0, "cool_bonus": 0.0, "net_bonus": 0.0, "gen_kw": 0.0, "power_used": 0.3, "cost": 600, "tag": "cpu"}

func _new_server(custom: Dictionary, nm: String, ptype := "") -> Dictionary:
	var srv := {"id": uid_counter, "type": ptype, "temp": 25.0, "name": nm, "custom": custom, "oc": 0.0, "rack": -1, "slot": -1}
	uid_counter += 1
	return srv

func _server_from_preset(key: String) -> Dictionary:
	return _new_server(_preset_custom(key), _preset_name(key), key)

func _fab_key(kind: String, node_key: String, scale_key: String) -> String:
	return "%s-%s-%s" % [kind, node_key, scale_key]

func _fab_compute(kind: String, node_key: String, scale_key: String) -> Dictionary:
	var node: Dictionary = FAB_NODES[node_key]
	var sc: Dictionary = FAB_SCALES[scale_key]
	var cores := int(sc.cores)
	var mem := int(sc.mem)
	var tf := 0.0
	var power := 0.2
	var heat := 0.05
	var gb := 0
	var unit := 0
	match kind:
		"gpu":
			tf = float(cores) * 0.9 * float(node.tf_mult)
			power = tf / 110.0 * float(node.pow_mult) + 0.2
			heat = tf / 300.0
			unit = int((tf * 2.2 + float(cores) * 3.0 + float(mem) * 6.0) * float(node.cost_mult))
		"tpu":
			tf = float(cores) * 1.5 * float(node.tf_mult)
			power = tf / 140.0 * float(node.pow_mult) + 0.2
			heat = tf / 380.0
			unit = int((tf * 2.6 + float(cores) * 3.0 + float(mem) * 6.0) * float(node.cost_mult))
		"cpu":
			tf = float(cores) * 0.35
			power = (0.4 + float(cores) * 0.008) * float(node.pow_mult)
			heat = 0.08 + float(cores) / 512.0
			unit = int(float(cores) * 9.0 * float(node.cost_mult))
		"ram":
			gb = mem * 4
			power = 0.1 + float(gb) / 8000.0
			unit = int(float(gb) * 3.0 * float(node.cost_mult))
	return {"tf": tf, "power": power, "heat": heat, "cores": cores, "gb": gb, "unit": unit, "rd": int(float(unit) * 2.5)}

func _fab_locked() -> bool:
	if not research.has("chip_design"):
		return true
	var node: Dictionary = FAB_NODES.get(sel_fab_node, {})
	return node.has("req") and not research.has(str(node.req))

func _fab_preview_text() -> String:
	var comp := _fab_compute(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var fkey := _fab_key(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var total := int(comp.unit) + (0 if fab_rd.has(fkey) else int(comp.rd))
	var txt := ""
	if sel_fab_kind == "ram":
		txt = "Модуль %d ГБ · %.2f кВт" % [int(comp.gb), float(comp.power)]
	elif sel_fab_kind == "cpu":
		txt = "%d ядер · %.0f TF (CPU) · %.2f кВт" % [int(comp.cores), float(comp.tf), float(comp.power)]
	else:
		txt = "%.0f TFLOPS · %.2f кВт · тепло %.2f" % [float(comp.tf), float(comp.power), float(comp.heat)]
	txt += "\nИзделие: %s" % fmt_money(int(comp.unit))
	if not fab_rd.has(fkey):
		txt += " + R&D %s" % fmt_money(int(comp.rd))
	txt += "\nИтого: %s" % fmt_money(total)
	if _fab_locked():
		var req_name := "Свои чипы" if not research.has("chip_design") else str(RESEARCH[str(FAB_NODES[sel_fab_node].req)].name)
		txt += "\nЗакрыто: нужно исследование «%s»" % req_name
	return txt

func _fab_by_id(fid: int) -> Dictionary:
	for chip in fab_chips:
		if int(chip.get("id", -999)) == fid:
			return chip
	return {}

func _gpu_keys() -> Array:
	var ks: Array = GPU_OPTS.keys()
	for chip in fab_chips:
		if str(chip.get("kind", "")) in ["gpu", "tpu"]:
			ks.append("fab" + str(int(chip.id)))
	return ks

func _gpu_opt(key: String) -> Dictionary:
	if key.begins_with("fab"):
		var c := _fab_by_id(int(key.substr(3)))
		if not c.is_empty():
			return {"name": str(c.name), "short": str(c.name), "cost": int(c.cost), "tf": float(c.tf), "power": float(c.power), "heat": float(c.heat), "kind": str(c.get("gpu_kind", "gpu"))}
	return GPU_OPTS.get(key, GPU_OPTS["none"])

func _cpu_keys() -> Array:
	var ks: Array = CPU_OPTS.keys()
	for chip in fab_chips:
		if str(chip.get("kind", "")) == "cpu":
			ks.append("fab" + str(int(chip.id)))
	return ks

func _cpu_opt(key: String) -> Dictionary:
	if key.begins_with("fab"):
		var c := _fab_by_id(int(key.substr(3)))
		if not c.is_empty():
			return {"name": str(c.name), "cost": int(c.cost), "cores": int(c.cores), "power": float(c.power)}
	return CPU_OPTS.get(key, CPU_OPTS["c16"])

func _ram_keys() -> Array:
	var ks: Array = RAM_OPTS.keys()
	for chip in fab_chips:
		if str(chip.get("kind", "")) == "ram":
			ks.append("fab" + str(int(chip.id)))
	return ks

func _ram_opt(key: String) -> Dictionary:
	if key.begins_with("fab"):
		var c := _fab_by_id(int(key.substr(3)))
		if not c.is_empty():
			return {"name": str(c.name), "cost": int(c.cost), "gb": int(c.gb), "power": float(c.power)}
	return RAM_OPTS.get(key, RAM_OPTS["r512"])

func _on_fab_build() -> void:
	if _fab_locked():
		log_line("Техпроцесс закрыт исследованием", "#ff6b57")
		return
	var comp := _fab_compute(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var fkey := _fab_key(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var total := int(comp.unit) + (0 if fab_rd.has(fkey) else int(comp.rd))
	var rd_rp := 0 if fab_rd.has(fkey) else 2 + int(ceil(float(int(FAB_SCALES[sel_fab_scale].cores)) / 64.0)) + int(ceil(float(int(FAB_SCALES[sel_fab_scale].mem)) / 64.0))
	if money < total:
		log_line("Не хватает на изготовление: нужно %s" % fmt_money(total), "#ff6b57")
		return
	if rp < rd_rp:
		log_line("Не хватает очков исследований на R&D: нужно %d очк." % rd_rp, "#ff6b57")
		return
	money -= total
	rp -= rd_rp
	fab_rd[fkey] = true
	var cname := "%s-%s-%s" % [sel_fab_kind.to_upper(), str(FAB_NODES[sel_fab_node].name).replace(" ", ""), FAB_SCALES[sel_fab_scale].name]
	var chip := {"id": uid_counter, "kind": sel_fab_kind, "gpu_kind": sel_fab_kind if sel_fab_kind in ["gpu", "tpu"] else "cpu", "name": cname, "cost": int(comp.unit), "tf": float(comp.tf), "power": float(comp.power), "heat": float(comp.heat), "cores": int(comp.cores), "gb": int(comp.gb)}
	uid_counter += 1
	fab_chips.append(chip)
	if sel_fab_kind in ["gpu", "tpu"]:
		sel_gpu = "fab" + str(int(chip.id))
	elif sel_fab_kind == "cpu":
		sel_cpu = "fab" + str(int(chip.id))
	elif sel_fab_kind == "ram":
		sel_ram = "fab" + str(int(chip.id))
	log_line("Изготовлен свой чип %s (−%s). Он уже в конструкторе серверов." % [cname, fmt_money(total)], "#ffcf87")
	toast("Свой чип: " + cname)
	_after_action()

func _on_rent_toggle() -> void:
	if rent_tf > 0.0:
		rent_tf = 0.0
		rent_until = 0.0
		log_line("Аренда облака отменена")
		_after_action()
		return
	var ropt: Dictionary = RENT_OPTS[sel_rent_key]
	rent_tf = float(ropt.tf)
	log_line("Аренда облака: %d TFLOPS, плата $%.1f/сек только во время обучения" % [int(rent_tf), float(ropt.rate)], "#ffcf87")
	toast("Аренда: +%d TFLOPS при обучении" % int(rent_tf))
	_after_action()

func _builder_custom() -> Dictionary:
	var g: Dictionary = _gpu_opt(sel_gpu).duplicate()
	var cpu: Dictionary = _cpu_opt(sel_cpu)
	var ram: Dictionary = _ram_opt(sel_ram)
	if sel_gpu.begins_with("fab") and sel_chip_count > 1:
		var cnt := float(sel_chip_count)
		g["tf"] = float(g.tf) * cnt
		g["power"] = float(g.power) * cnt * (0.85 if str(g.get("kind", "")) == "tpu" else 0.96)
		g["heat"] = float(g.heat) * pow(cnt, 0.85)
		g["cost"] = int(float(int(g.cost)) * cnt * (0.97 if sel_chip_count >= 8 else 1.0))
	var nv: Dictionary = NVME_OPTS[sel_nvme]
	var cool: Dictionary = COOL_OPTS[sel_cool]
	var net: Dictionary = NET_OPTS[sel_net]
	var psu: Dictionary = PSU_OPTS[sel_psu]
	var cost := 600 + int(g.cost) + int(cpu.cost) + int(ram.cost) + int(nv.cost) + int(cool.cost) + int(net.cost) + int(psu.cost)
	var power_used := float(g.power) + float(cpu.power) + float(ram.power) + float(nv.power) + float(cool.power) + float(net.power) + 0.2
	var tag := "cpu"
	if float(g.tf) >= 100.0:
		tag = "gpu"
	elif int(cpu.cores) >= 64:
		tag = "data"
	elif int(nv.tb) >= 8:
		tag = "store"
	elif float(cool.cool_bonus) > 0.0:
		tag = "cool"
	elif float(net.bonus) > 0.1:
		tag = "net"
	return {"gpu_tf": float(g.tf), "gpu_power": float(g.power), "gpu_heat": float(g.heat), "gpu_kind": str(g.kind),
		"cores": int(cpu.cores), "ram_gb": int(ram.gb), "nvme_tb": int(nv.tb), "heat_mult": float(cool.heat_mult),
		"cool_bonus": float(cool.cool_bonus), "net_bonus": float(net.bonus), "gen_kw": float(psu.kw),
		"power_used": power_used, "cost": cost, "tag": tag}

func _builder_name() -> String:
	return "%s · %dC · %dGB" % [str(_gpu_opt(sel_gpu).get("short", _gpu_opt(sel_gpu).name)), int(_cpu_opt(sel_cpu).cores), int(_ram_opt(sel_ram).gb)]

func _builder_locked() -> String:
	for opt in [_gpu_opt(sel_gpu), COOL_OPTS[sel_cool]]:
		if opt.has("req") and not research.has(str(opt.req)):
			return str(opt.get("req_text", "требуется исследование: " + str(RESEARCH.get(str(opt.req), {}).get("name", opt.req))))
	return ""

func _builder_stats_text() -> String:
	var c := _builder_custom()
	var txt := "%d TFLOPS · %.1f кВт · тепло %.2f · RAM %d GB · NVMe %d ТБ · ядер %d" % [int(c.gpu_tf), float(c.power_used), float(c.gpu_heat) * float(c.heat_mult), int(c.ram_gb), int(c.nvme_tb), int(c.cores)]
	if float(c.cool_bonus) > 0.0:
		txt += " · охлаждение +%d" % int(c.cool_bonus)
	if float(c.gen_kw) > 0.0:
		txt += " · линия +%d кВт" % int(c.gen_kw)
	txt += "\nСтоимость: %s" % fmt_money(int(c.cost))
	var locked := _builder_locked()
	if locked != "":
		txt += "\nЗакрыто: " + locked
	return txt

func _find_server(sid: int) -> Dictionary:
	for srv in servers:
		if int(srv.get("id", -999)) == sid:
			return srv
	return {}

func _server_at(rack: int, slot: int) -> Dictionary:
	for srv in servers:
		if int(srv.get("rack", -1)) == rack and int(srv.get("slot", -1)) == slot:
			return srv
	return {}

func _installed_count() -> int:
	var n := 0
	for srv in servers:
		if int(srv.get("rack", -1)) >= 0:
			n += 1
	return n

func _storage_list() -> Array:
	var out: Array = []
	for srv in servers:
		if int(srv.get("rack", -1)) < 0:
			out.append(srv)
	return out

func _can_install(srv: Dictionary, rack: int, slot: int) -> String:
	if rack >= int(STAGE_RACKS[stage]):
		return "стойка закрыта — расширь помещение (Серверы → Зал)"
	if rack * 6 + slot >= slots:
		return "слот закрыт — расширь зал во вкладке «Серверы»"
	if not _server_at(rack, slot).is_empty():
		return "слот занят"
	if _installed_count() >= slots:
		return "зал полон — расширь его во вкладке «Серверы»"
	var a := agg()
	var c: Dictionary = srv.get("custom", {})
	var cap := float(a.power_cap) + float(c.get("gen_kw", 0.0))
	if float(a.power_used) + _server_power(srv) > cap:
		return "не хватает мощности: поставь генератор/линию +кВт"
	return ""

func _install_server(sid: int, rack: int, slot: int) -> bool:
	var srv := _find_server(sid)
	if srv.is_empty():
		return false
	var err := _can_install(srv, rack, slot)
	if err != "":
		log_line(err, "#ff6b57")
		toast(err)
		return false
	srv["rack"] = rack
	srv["slot"] = slot
	log_line("%s установлен в R-%d · слот %d" % [srv.name, rack + 1, slot + 1], "#9dc46a")
	toast("%s → R-%d" % [srv.name, rack + 1])
	return true

func _install_first_free(sid: int) -> void:
	var srv := _find_server(sid)
	if srv.is_empty():
		return
	for rack in range(18):
		for slot in range(6):
			if _can_install(srv, rack, slot) == "":
				if _install_server(sid, rack, slot):
					sel_rack = rack
					_after_action()
				return
	log_line("Не удалось поставить %s: нет свободных слотов или мощности" % srv.name, "#ff6b57")
	toast("Нет места/мощности")

func _on_install_slot(rack: int, slot: int, ob: OptionButton) -> void:
	var sid := int(ob.get_selected_metadata())
	if _install_server(sid, rack, slot):
		_after_action()

func _on_uninstall(sid: int) -> void:
	var srv := _find_server(sid)
	if srv.is_empty():
		return
	srv["rack"] = -1
	srv["slot"] = -1
	log_line("%s снят в склад" % srv.name)
	_after_action()

func _on_oc(sid: int, delta: float) -> void:
	var srv := _find_server(sid)
	if srv.is_empty():
		return
	var old_oc := clampf(float(srv.get("oc", 0.0)), 0.0, 0.3)
	var new_oc := clampf(old_oc + delta, 0.0, 0.3)
	if new_oc <= old_oc:
		srv["oc"] = new_oc
		_after_action()
		return
	var a := agg()
	var gain := float(srv.custom.power_used) * (new_oc - old_oc) * 0.8
	if float(a.power_used) + gain > float(a.power_cap):
		log_line("Разгон не входит в лимит мощности", "#ff6b57")
		return
	srv["oc"] = new_oc
	log_line("%s: разгон %d%%" % [srv.name, int(new_oc * 100.0)])
	_after_action()

func _sell_server_by_id(sid: int) -> void:
	var idx := -1
	for i in servers.size():
		if int(servers[i].get("id", -999)) == sid:
			idx = i
	if idx < 0:
		return
	var srv: Dictionary = servers[idx]
	var c: Dictionary = srv.get("custom", {})
	var refund := int(int(c.get("cost", 600)) * 0.5)
	if not training.is_empty() and int(srv.get("rack", -1)) >= 0 and float(c.get("gpu_tf", 0.0)) >= 100.0:
		var gn := 0
		for other in servers:
			if int(other.get("rack", -1)) >= 0 and float(other.custom.get("gpu_tf", 0.0)) >= 100.0:
				gn += 1
		if gn <= 1:
			log_line("Нельзя продать единственный GPU во время обучения", "#ff6b57")
			return
	servers.remove_at(idx)
	money += refund
	log_line("%s продан (+%s)" % [srv.name, fmt_money(refund)], "#ffcf87")
	toast("Продано: " + str(srv.name))
	_after_action()

func _on_sell_server(key: String) -> void:
	var sid := -1
	for srv in servers:
		if str(srv.get("type", "")) == key:
			sid = int(srv.get("id", -1))
	if sid >= 0:
		_sell_server_by_id(sid)

func _on_buy(key: String) -> void:
	var t: Dictionary = SERVER_TYPES[key]
	if t.has("req") and not research.has(t.req):
		log_line(t.req_text, "#ff6b57")
		return
	if money < float(t.cost):
		log_line("Не хватает денег: нужно %s" % fmt_money(int(t.cost)), "#ff6b57")
		return
	money -= float(t.cost)
	var srv := _server_from_preset(key)
	servers.append(srv)
	log_line("%s → на склад (−%s). Поставь его во вкладке «Стойки»." % [srv.name, fmt_money(int(t.cost))], "#ffcf87")
	toast("На складе: " + str(srv.name))
	_after_action()

func _on_build_custom() -> void:
	var locked := _builder_locked()
	if locked != "":
		log_line("Опция закрыта: " + locked, "#ff6b57")
		return
	var c := _builder_custom()
	if money < int(c.cost):
		log_line("Не хватает денег: нужно %s" % fmt_money(int(c.cost)), "#ff6b57")
		return
	money -= int(c.cost)
	var srv := _new_server(c, _builder_name())
	servers.append(srv)
	log_line("Собран %s → на склад (−%s)" % [srv.name, fmt_money(int(c.cost))], "#ffcf87")
	toast("Собран: " + str(srv.name))
	_after_action()

func _normalize_servers() -> void:
	var placed := 0
	var legacy_gen := 0
	for srv in servers:
		if not srv.has("custom"):
			srv["custom"] = _preset_custom(str(srv.get("type", "")))
			if str(srv.get("type", "")) == "gen":
				legacy_gen += 1
		if not srv.has("id"):
			srv["id"] = uid_counter
			uid_counter += 1
		if not srv.has("name"):
			srv["name"] = _preset_name(str(srv.get("type", "")))
		if not srv.has("oc"):
			srv["oc"] = 0.0
		if not srv.has("rack"):
			srv["rack"] = placed / 6
			srv["slot"] = placed % 6
			placed += 1
	if legacy_gen > 0:
		power_cap = maxf(14.0, power_cap - 10.0 * float(legacy_gen))
	if not _loaded_had_stage:
		stage = 2 if (servers.size() > 12 or money > 50000.0) else 0
		if stage == 0:
			slots = int(STAGE_CAPS[0])
		else:
			slots = maxi(slots, _installed_count())

func _sync_stage_visuals() -> void:
	for ci in cabinet_covers.size():
		(cabinet_covers[ci] as Node3D).visible = ci * 6 >= slots
	if stage_fence_wide:
		stage_fence_wide.visible = stage == 0
	if stage_fence_narrow:
		stage_fence_narrow.visible = stage == 1
	if stage_fence_rowb:
		stage_fence_rowb.visible = stage < 2

func _on_stage_up() -> void:
	if stage >= 4:
		log_line("Помещение уже на максимуме", "#ff6b57")
		return
	var cost := int(STAGE_COSTS[stage])
	if money < cost:
		log_line("Не хватает на расширение: нужно %s" % fmt_money(cost), "#ff6b57")
		toast("Нужно " + fmt_money(cost))
		return
	money -= cost
	stage += 1
	slots = int(STAGE_CAPS[stage])
	log_line("Помещение расширено: теперь «%s» (−%s)" % [STAGE_NAMES[stage], fmt_money(cost)], "#ffcf87")
	toast("Стадия: " + STAGE_NAMES[stage])
	_sync_stage_visuals()
	_after_action()

func _on_expand(cost: int) -> void:
	if slots >= int(STAGE_CAPS[stage]):
		log_line("Достигнут предел слотов этой стадии — расширь помещение", "#ff6b57")
		return
	if money < cost:
		log_line("Не хватает денег: нужно %s" % fmt_money(cost), "#ff6b57")
		return
	money -= cost
	slots += 4
	log_line("Зал расширен: теперь %d слотов (−%s)" % [slots, fmt_money(cost)], "#ffcf87")
	toast("Зал расширен: +4 слота")
	_after_action()

func _gen_name(type: String) -> String:
	var pre: String = {"chat": "Orator", "code": "Coder", "image": "Dreamer", "voice": "Echo", "analyst": "Lens"}.get(type, "Net")
	return "%s-%d%c" % [pre, randi_range(100, 999), 65 + randi_range(0, 25)]

func _on_start_train() -> void:
	if not training.is_empty():
		log_line("Обучение уже идёт — один job на кластер.", "#ff6b57")
		return
	var size: Dictionary = SIZES[sel_size]
	if size.has("req") and not research.has(size.req):
		log_line(size.req_text, "#ff6b57")
		return
	var archd: Dictionary = ARCHS[sel_arch]
	if str(archd.get("req", "")) != "" and not research.has(str(archd.req)):
		log_line("Архитектура закрыта: нужно исследование «%s»" % RESEARCH[str(archd.req)].name, "#ff6b57")
		return
	var a := agg()
	if float(a.tflops) <= 0.0:
		log_line("Нет GPU! Соберь или купи GPU-сервер и поставь в стойку.", "#ff6b57")
		return
	if float(a.ram) < float(RAM_REQ.get(sel_size, 0)):
		log_line("Не хватает RAM для размера %s: нужно %d ГБ, установлено %d ГБ" % [SIZES[sel_size].label, int(RAM_REQ[sel_size]), int(a.ram)], "#ff6b57")
		return
	var data: Dictionary = DATASETS[sel_data]
	var build_cost := int(size.build) + int(data.cost)
	if sel_data == "synth" and research.has("synth_gen"):
		build_cost -= int(int(data.cost) * 0.3)
	var eff_q := float(data.q)
	if sel_data == "synth" and research.has("synth_gen"):
		eff_q = minf(0.99, eff_q * 1.03)
	if money < build_cost:
		log_line("Не хватает на сборку и датасет: %s" % fmt_money(build_cost), "#ff6b57")
		return
	money -= build_cost
	var work := float(size.work) * float(data.mult) * (0.55 + float(sel_epochs) * 0.35)
	training = {
		"id": uid_counter, "type": sel_type, "size": sel_size, "data": sel_data, "epochs": sel_epochs,
		"name": _gen_name(sel_type), "work": work, "done": 0.0, "quality": eff_q,
		"history": [], "elapsed": 0.0, "hist_acc": 0.0, "finetune": false, "arch": sel_arch, "qmult": float(LR_OPTS[sel_lr].q) * float(BATCH_OPTS[sel_batch].q), "lr_speed": float(LR_OPTS[sel_lr].speed) * float(BATCH_OPTS[sel_batch].speed),
	}
	uid_counter += 1
	log_line("Старт обучения: %s (%s, %s, эпох %d)" % [training.name, MODEL_TYPES[sel_type].name, size.label, sel_epochs], "#6fd3c0")
	toast("Обучение: " + str(training.name))
	_after_action()

func _cancel_train() -> void:
	if training.is_empty():
		return
	log_line("Обучение %s отменено. Прогресс потерян." % training.name, "#ff6b57")
	training = {}
	_after_action()

func _finish_training() -> void:
	var tr := training
	if bool(tr.get("finetune", false)):
		var fm := _find_model(int(tr.get("model_id", -1)))
		if not fm.is_empty():
			var gain := randf_range(2.0, 5.0) * (0.5 + (100.0 - float(fm.score)) / 40.0)
			fm.score = minf(99.0, float(fm.score) + gain)
			rp += 2
			log_line("Дообучение готово: %s · качество %.1f%% (+2 очк.)" % [fm.name, float(fm.score)], "#9dc46a")
			toast("%s дообучен" % fm.name)
		training = {}
		_after_action()
		return
	var a := agg()
	var score := float(tr.quality) * 100.0 * (0.65 + 0.35 * (1.0 - exp(-float(tr.epochs) * 0.9)))
	score *= 1.0 + minf(0.28, float(a.nvme_tb) / 8.0 * 0.04)
	score *= float(tr.get("qmult", 1.0))
	score *= float(ARCHS.get(str(tr.get("arch", "transformer")), ARCHS["transformer"]).quality)
	if research.has("lora"):
		score *= 1.06
	if research.has("data_pipe"):
		score *= 1.04
	score *= 1.0 + 0.01 * float(_role_levels("ml")) + 0.015 * float(_role_levels("data"))
	score = clampf(score + randf_range(-3.0, 3.0), 5.0, 99.0)
	var model := {
		"id": int(tr.id), "name": tr.name, "type": tr.type, "size": tr.size, "data": tr.data,
		"arch": str(tr.get("arch", "transformer")), "epochs": int(tr.epochs), "score": round(score * 10.0) / 10.0, "status": "ready",
		"users": 0.0, "earned": 0.0,
	}
	models.insert(0, model)
	var gain := maxi(1, int(round(score / 18.0)))
	rp += gain
	_grant_xp(["ml", "data"])
	log_line("Готово! %s: качество %.1f%% · +%d очк. исследований" % [model.name, score, gain], "#9dc46a")
	toast("%s готов: %.1f%%" % [model.name, score])
	training = {}
	_after_action()

func _on_finetune(id: int) -> void:
	var m := _find_model(id)
	if m.is_empty():
		return
	if not training.is_empty():
		log_line("Обучение уже идёт — одно job на кластер.", "#ff6b57")
		return
	var cost := int(float(SIZES[m.size].build) * 0.25) + 400
	if money < cost:
		log_line("Не хватает на дообучение: %s" % fmt_money(cost), "#ff6b57")
		return
	money -= cost
	var sz: Dictionary = SIZES[m.size]
	var work := float(sz.work) * float(DATASETS[m.data].mult) * 0.3
	training = {"id": uid_counter, "type": m.type, "size": m.size, "data": m.data, "epochs": int(m.epochs),
		"name": str(m.name) + " · дообучение", "work": work, "done": 0.0,
		"quality": clampf(float(m.score) / 100.0 + 0.1, 0.0, 0.99), "history": [], "elapsed": 0.0,
		"hist_acc": float(m.score), "finetune": true, "model_id": id}
	uid_counter += 1
	log_line("Дообучение %s за %s" % [m.name, fmt_money(cost)], "#6fd3c0")
	toast("Дообучение: " + str(m.name))
	_after_action()

func _find_model(id: int) -> Dictionary:
	for m in models:
		if int(m.id) == id:
			return m
	return {}

func _on_deploy(id: int) -> void:
	var m := _find_model(id)
	if m.is_empty():
		return
	m.status = "deployed"
	_grant_xp(["sales"])
	log_line("%s задеплоен в продакшн — пошли пользователи" % m.name, "#9dc46a")
	toast(str(m.name) + " в проде")
	_after_action()

func _on_sell(id: int) -> void:
	var idx := -1
	for i in models.size():
		if int(models[i].id) == id:
			idx = i
	if idx < 0:
		return
	var m: Dictionary = models[idx]
	var price := sell_price(m)
	money += price
	log_line("%s продан целиком за %s" % [m.name, fmt_money(price)], "#ffcf87")
	toast("Продано за " + fmt_money(price))
	models.remove_at(idx)
	_after_action()

func _on_delete_model(id: int) -> void:
	if pending_delete_id != id:
		pending_delete_id = id
		pending_delete_until = game_time + 3.0
		toast("Кликни ещё раз — удалить модель")
		_rebuild_panel()
		return
	pending_delete_id = -1
	models = models.filter(func(m: Dictionary) -> bool: return int(m.id) != id)
	_after_action()

func _on_research(key: String) -> void:
	var r: Dictionary = RESEARCH[key]
	var req := str(r.get("req", ""))
	if req != "" and not research.has(req):
		log_line("Сначала изучи «%s»" % RESEARCH[req].name, "#ff6b57")
		return
	if research.has(key) or rp < int(r.cost):
		return
	rp -= int(r.cost)
	research[key] = true
	log_line("Исследование завершено: %s" % r.name, "#ffcf87")
	toast(str(r.name))
	_after_action()

func _new_contract() -> void:
	var types: Array = MODEL_TYPES.keys()
	var type: String = types[randi_range(0, types.size() - 1)]
	var sizes: Array = []
	for k in SIZES:
		if not SIZES[k].has("req") or research.has(SIZES[k].req):
			sizes.append(k)
	var size: String = sizes[randi_range(0, sizes.size() - 1)]
	var min_score := randi_range(55, 89)
	var reward := int((float(int(SIZES[size].build) * 14) / 10.0 + float(min_score * 220) * randf_range(0.9, 1.4)) * (1.5 if research.has("enterprise") else 1.0))
	var clients := ["Финтех «Рога и копыта»", "Ритейл «МаркетПлейс»", "Медстартап «Пульс»", "Логистика «Вектор»", "Медиа «Шум»"]
	contracts.insert(0, {"id": uid_counter, "type": type, "size": size, "min_score": min_score, "reward": reward, "done": false, "client": clients[randi_range(0, clients.size() - 1)]})
	uid_counter += 1
	if contracts.size() > 6:
		contracts.resize(6)
	log_line("Новый заказ от %s — вкладка «Заказы»" % contracts[0].client, "#ffcf87")
	if sel_tab == "orders":
		_rebuild_panel()

func _on_claim(id: int) -> void:
	for c in contracts:
		if int(c.id) != id or bool(c.done):
			continue
		var ok := false
		for m in models:
			if m.type == c.type and float(m.score) >= float(c.min_score):
				ok = true
		if not ok:
			log_line("Нужна модель «%s» с качеством ≥ %d%%" % [MODEL_TYPES[c.type].name, int(c.min_score)], "#ff6b57")
			return
		c.done = true
		money += float(c.reward)
		rp += 2
		_grant_xp(["sales", "devops"])
		log_line("Заказ выполнен: +%s и +2 очк. исследований" % fmt_money(int(c.reward)), "#ffcf87")
		toast("Заказ выполнен +%s" % fmt_money(int(c.reward)))
		_after_action()
		return

func _tick_logic(dt: float) -> void:
	game_time += dt
	var a := agg()
	if game_time >= hot_until:
		ambient_hot = 0.0
	# доход с моделей
	for m in models:
		if m.status != "deployed":
			continue
		var inc := model_income(m)
		var cap_users := 200.0 + float(m.score) * 180.0 + 300.0 * log(1.0 + float(SIZES[m.size].b))
		m.users = minf(cap_users, float(m.users) + (2.0 + float(m.score) / 6.0) * dt * (0.5 + float(m.users) / 300.0) * (1.5 if research.has("viral") else 1.0))
		var got := inc * (0.3 + minf(1.0, float(m.users) / maxf(50.0, cap_users * 0.4)))
		money += got
		m.earned = float(m.earned) + got
	# электричество
	money -= float(a.power_used) * 0.16 * dt
	money -= _salary_total() * dt
	if rent_tf > 0.0 and not training.is_empty():
		var ropt: Dictionary = RENT_OPTS.get(sel_rent_key, {})
		var rate := float(ropt.get("rate", 0.0))
		if money >= rate * dt:
			money -= rate * dt
		else:
			rent_tf = 0.0
			log_line("Аренда облака отключена: нет денег", "#ff6b57")
			toast("Аренда закончилась")

	# обучение
	if not training.is_empty():
		var tr := training
		tr.elapsed = float(tr.elapsed) + dt
		var sp := train_speed(a) * float(tr.get("lr_speed", 1.0))
		var tnow := hall_temp(a)
		if tnow > 92.0:
			sp *= 0.45
		if tnow > 108.0 and randf() < 0.02 * maxf(0.25, 1.0 - 0.12 * float(_role_levels("devops"))):
			tr.done = maxf(0.0, float(tr.done) - float(tr.work) * 0.2)
			log_line("ПЕРЕГРЕВ! %.0f°C — обучение откатилось на 20%%. Поставь чиллер!" % tnow, "#ff6b57")
		tr.done = float(tr.done) + sp * dt
		var p := clampf(float(tr.done) / float(tr.work), 0.0, 1.0)
		var loss := 2.9 * exp(-3.1 * p) + 0.06 + randf() * 0.02
		var acc := float(tr.quality) * 100.0 * (1.0 - exp(-2.9 * p)) * (1.0 + minf(0.28, float(a.nvme_tb) / 8.0 * 0.04))
		if bool(tr.get("finetune", false)):
			var bs := float(tr.get("base_score", 0.0))
			if bs <= 0.0:
				var fm0 := _find_model(int(tr.get("model_id", -1)))
				bs = float(fm0.get("score", 0.0)) if not fm0.is_empty() else 0.0
				tr["base_score"] = bs
			acc = bs + (float(tr.quality) * 100.0 - bs) * (1.0 - exp(-2.2 * p))
		tr.hist_acc = acc
		tr.last_loss = loss
		var hist: Array = tr.history
		var tickn := int(tr.get("tickn", 0)) + 1
		tr.tickn = tickn
		if tickn % 3 == 0 or p >= 1.0:
			hist.append(Vector3(p, clampf(loss / 3.2, 0.0, 1.0), clampf(acc / 100.0, 0.0, 1.0)))
		if hist.size() > 200:
			hist.remove_at(0)
		tr.history = hist
		training = tr
		_sync_chart()
		if float(tr.done) >= float(tr.work):
			_finish_training()
			return
	# температуры
	var ht := hall_temp(a)
	for srv in servers:
		if int(srv.get("rack", -1)) < 0:
			srv.temp = clampf(float(srv.temp) + (25.0 - float(srv.temp)) * 0.05, 20.0, 60.0)
			continue
		var cst: Dictionary = srv.get("custom", {})
		var ocf := clampf(float(srv.get("oc", 0.0)), 0.0, 0.3)
		var heat_v := float(cst.get("gpu_heat", 0.0)) * (1.0 + ocf * 1.2) * float(cst.get("heat_mult", 1.0))
		var drift := (ht + heat_v * 6.0 - float(srv.temp)) * 0.04
		srv.temp = clampf(float(srv.temp) + drift + randf_range(-0.3, 0.3), 20.0, 130.0)
	# случайные события (~раз в 42 сек)
	if randf() < dt / 42.0:
		var roll := randf()
		if roll < 0.25:
			ambient_hot = 9.0
			hot_until = game_time + 45.0
			log_line("Жара на улице: +9°C к залу на ~45 сек. Чиллеры напряглись.", "#ff6b57")
		elif roll < 0.5:
			var bonus := randi_range(200, 1000)
			money += bonus
			log_line("Грант от технопарка: +%s" % fmt_money(bonus), "#ffcf87")
		elif roll < 0.72:
			var fine := int(minf(money * 0.03, 300.0))
			if fine > 0:
				money -= fine
				log_line("Штраф за пиковое потребление: −%s" % fmt_money(fine), "#ff6b57")
		elif roll < 0.86:
			rp += 1
			log_line("Инженер вычитал статью по оптимизации — +1 очк. исследований", "#9dc46a")
		elif randf() < 0.5:
			for m in models:
				if m.status == "deployed":
					var cap_u := 200.0 + float(m.score) * 180.0 + float(SIZES[m.size].b) * 40.0
					m.users = minf(cap_u, float(m.users) + cap_u * 0.15)
			log_line("Вирусный ролик: +15% пользователей у моделей в проде", "#ffcf87")
		else:
			ambient_hot = 6.0
			hot_until = game_time + 20.0
			log_line("Сбой чиллера: в зале жарче на ~20 сек", "#ff6b57")
	if game_time >= next_contract_at:
		_new_contract()
		next_contract_at = game_time + randf_range(50.0, 90.0)

# ============ ВИЗУАЛ / ОБНОВЛЕНИЕ ============
func log_line(msg: String, color := "") -> void:
	var stamp := Time.get_time_string_from_system()
	var line := "[%s] %s" % [stamp, msg]
	if color != "":
		line = "[color=%s]%s[/color]" % [color, line]
	logs.append(line)
	if logs.size() > 40:
		logs.remove_at(0)
	if log_rt:
		log_rt.text = "\n".join(logs)
		log_rt.scroll_following = true

func _sync_all_slots() -> void:
	var pos2srv := {}
	for srv in servers:
		if int(srv.get("rack", -1)) >= 0:
			pos2srv[int(srv.rack) * 6 + int(srv.slot)] = srv
	for i in slot_unit_nodes.size():
		var unit: Node3D = slot_unit_nodes[i]
		var srv: Dictionary = pos2srv.get(i, {})
		var filled := not srv.is_empty()
		unit.visible = filled
		if i < slot_plates.size():
			(slot_plates[i] as Node3D).visible = not filled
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
			if li == 0 and not training.is_empty() and float(c.get("gpu_tf", 0.0)) >= 100.0:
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

func _refresh_top() -> void:
	if lbl_money == null:
		return
	var a := agg()
	lbl_money.text = fmt_money(int(money))
	lbl_tf.text = "%s TFLOPS" % fmt_money(int(a.tflops)).replace("$", "")
	lbl_tf.add_theme_color_override("font_color", COL_TEAL)
	lbl_power.text = "%.1f / %.0f кВт" % [float(a.power_used), float(a.power_cap)]
	lbl_power.add_theme_color_override("font_color", Color(1, 0.42, 0.34) if float(a.power_used) > float(a.power_cap) - 2.0 else Color(0.85, 0.88, 0.9))
	var ht := hall_temp(a)
	lbl_temp.text = "зал %.0f°C" % ht
	lbl_temp.add_theme_color_override("font_color", Color(1, 0.42, 0.34) if ht > 90.0 else Color(0.85, 0.88, 0.9))
	var income := 0.0
	for m in models:
		if m.status == "deployed":
			income += model_income(m)
	lbl_income.text = "+$%.1f/сек" % income
	lbl_income.add_theme_color_override("font_color", COL_GREEN)
	lbl_rp.add_theme_color_override("font_color", COL_AMBER)
	lbl_rp.text = "%d очк. исслед." % rp
	var w := net_worth()
	var cur := TIERS[0]
	var nxt = null
	for i in TIERS.size():
		if w >= float(TIERS[i].at):
			cur = TIERS[i]
			nxt = TIERS[i + 1] if i + 1 < TIERS.size() else null
	lbl_tier.text = "%s · состояние %s" % [cur.name, fmt_money(int(w))]
	if nxt:
		lbl_tier.text += " → след.: %s (%s)" % [nxt.name, fmt_money(int(float(nxt.at) - w))]
		tier_fill.value = clampf((w - float(cur.at)) / (float(nxt.at) - float(cur.at)) * 100.0, 2.0, 100.0)
	else:
		tier_fill.value = 100.0
	_update_wall(a, ht, income)

func _update_wall(a: Dictionary, ht: float, income: float) -> void:
	if wall_lbl == null:
		return
	var lines := ["CreateAI", "состояние %s · %.0f TFLOPS" % [fmt_money(int(net_worth())), float(a.tflops)]]
	if not training.is_empty():
		var tr := training
		lines.append("%s: %.0f%% · loss %.2f · acc %.1f%%" % [tr.name, clampf(float(tr.done) / float(tr.work) * 100.0, 0, 100), float(tr.get("last_loss", 2.9)), float(tr.get("hist_acc", 0.0))])
	else:
		lines.append("зал %.0f°C · поток $%.1f/сек" % [ht, income])
	wall_lbl.text = "\n".join(lines)

func _update_train_ui() -> void:
	if train_status_lbl == null:
		return
	var a := agg()
	if training.is_empty():
		var txt := "кластер простаивает" if int(a.gpu) > 0 else "нет GPU — купи узел"
		train_status_lbl.text = txt
		train_bar.value = 0
		train_metrics_lbl.text = "loss — · accuracy — · скорость %.1f ед./сек (%d TFLOPS)" % [train_speed(a), int(a.tflops)]
	else:
		var tr := training
		var p := clampf(float(tr.done) / float(tr.work), 0.0, 1.0)
		train_bar.value = p * 100.0
		var eta := int((float(tr.work) - float(tr.done)) / maxf(0.01, train_speed(a)))
		train_status_lbl.text = "%s · %s · ~%d сек" % [tr.name, MODEL_TYPES[tr.type].name, eta]
		var loss := 2.9 * exp(-3.1 * p) + 0.06
		train_metrics_lbl.text = "loss %.3f · accuracy %.1f%% · скорость %.1f/сек · эпох %d" % [loss, float(tr.get("hist_acc", 0.0)), train_speed(a), int(tr.epochs)]

# ============ ВВОД / КАМЕРА / ВЗАИМОДЕЙСТВИЕ ============
func _physics_process(delta: float) -> void:
	if mode != "walk" or panel_open or seating:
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
	if pending_delete_id >= 0 and game_time > pending_delete_until:
		pending_delete_id = -1
	if toast_lbl and toast_lbl.visible:
		var left := toast_until - game_time
		if left <= 0.0:
			toast_lbl.modulate.a = maxf(0.0, toast_lbl.modulate.a - delta * 1.8)
			if toast_lbl.modulate.a <= 0.0:
				toast_lbl.visible = false
	tick_acc += delta
	if tick_acc >= 0.1:
		tick_acc = 0.0
		_tick_logic(0.1)
		_refresh_top()
		_update_train_ui()
		_sync_all_slots()
		_blink_leds()
		if sel_tab != "lab":
			_rebuild_panel_soft()
	if mode == "walk":
		_update_prompt()

var soft_counter := 0
func _rebuild_panel_soft() -> void:
	soft_counter += 1
	if soft_counter % 10 != 0:
		return
	if not panel_open:
		return
	# не перестраивать, пока игрок листает список вниз (сбросит скролл)
	if panel_scroll and panel_scroll.scroll_vertical > 2:
		return
	if sel_tab in ["shop", "research", "orders", "models"]:
		_rebuild_panel()
	# "racks" и "lab" не перестраиваем автоматически: сотни контролов и OptionButton-пикеры слотов

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_F:
			_toggle_mode()
		elif k == KEY_H:
			_toggle_panel()
		elif k == KEY_E and mode == "walk" and not panel_open:
			_try_interact_center()
		elif k >= KEY_1 and k <= KEY_9 and mode == "walk" and not panel_open:
			var hidx := k - KEY_1
			var hst := _storage_list()
			if hidx < hst.size():
				sel_storage = hidx
				_refresh_hotbar()
				toast("Выбран: " + str(hst[hidx].name))
		elif k == KEY_R and mode == "walk" and not panel_open:
			var rfrom := walk_cam.global_position
			var rto := rfrom + -walk_cam.global_transform.basis.z * 4.5
			var rinfo := _interactable_info(_ray(rfrom, rto))
			var rkind := str(rinfo[0])
			if rkind == "slot":
				_open_kind("rack", int(rinfo[1]) / 6)
			elif rkind == "rack":
				_open_kind("rack", int(rinfo[1]))
		elif k == KEY_ESCAPE:
			if panel_open and mode == "walk":
				_close_window()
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
		hint_lbl.text = "WASD — движение · мышь — обзор · Shift — бег · E — поставить/снять сервер · R — стойка · 1-9 — выбор со склада · F — орбита · H — окно"
		if not panel_open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		var _has_shot := false
		for _a in OS.get_cmdline_user_args():
			if _a.begins_with("--shot"):
				_has_shot = true
		if not _has_shot:
			toast("Орбита отключена — игра от первого лица")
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
		hint_lbl.text = "ЛКМ — выбрать стойку/терминал · колесо — зум · ПКМ+мышь — вращение · F — от первого лица · H — окно"
		prompt_lbl.visible = mode == "walk" and prompt_lbl.text != ""

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	q.collide_with_bodies = true
	return space.intersect_ray(q)

func _interactable_of(hit: Dictionary) -> String:
	if hit.is_empty():
		return ""
	var col = hit.collider
	if col is CollisionObject3D and (col as CollisionObject3D).has_meta("kind"):
		return str((col as CollisionObject3D).get_meta("kind"))
	return ""

func _interactable_info(hit: Dictionary) -> Array:
	if hit.is_empty():
		return ["", -1]
	var col = hit.collider
	if col is CollisionObject3D and (col as CollisionObject3D).has_meta("kind"):
		var co := col as CollisionObject3D
		return [str(co.get_meta("kind")), int(co.get_meta("index", -1))]
	return ["", -1]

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
	_open_kind("home", -1)

func _unseat() -> void:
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
	if mode == "walk" and not panel_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _open_kind(kind: String, idx := -1) -> void:
	match kind:
		"rack":
			sel_tab = "racks"
			if idx >= 0:
				focus_rack = idx
				sel_rack = idx
		"shop":
			sel_tab = "shop"
		"lab":
			sel_tab = "lab"
		"home":
			sel_tab = "home"
		"laptop":
			if mode == "walk":
				_laptop_seat()
				return
			sel_tab = "home"
		_:
			return
	_show_window()
	_rebuild_panel()
	if mode == "walk":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _try_interact_center() -> void:
	var from := walk_cam.global_position
	var to := from + -walk_cam.global_transform.basis.z * 4.5
	var info := _interactable_info(_ray(from, to))
	var kind := str(info[0])
	var idx := int(info[1])
	if kind == "slot":
		var rack := idx / 6
		var slot := idx % 6
		var srv := _server_at(rack, slot)
		if not srv.is_empty():
			var nm := str(srv.name)
			_on_uninstall(int(srv.id))
			toast(nm + " снят в склад")
		else:
			if rack >= int(STAGE_RACKS[stage]) or idx >= slots:
				prompt_lbl.text = "Нет питания — расширь помещение (Серверы → Зал)"
				prompt_lbl.visible = true
				return
			var storage := _storage_list()
			if storage.is_empty():
				toast("Склад пуст — собери сервер у верстака")
				_open_kind("shop", -1)
			else:
				sel_storage = clampi(sel_storage, 0, storage.size() - 1)
				var pick: Dictionary = storage[sel_storage]
				if _install_server(int(pick.id), rack, slot):
					sel_rack = rack
					_after_action()
		return
	if kind != "":
		_open_kind(kind, idx)

func _pick_at_screen(screen_pos: Vector2) -> void:
	if panel_open and panel_root.get_global_rect().has_point(screen_pos):
		return
	var from := orbit_cam.project_ray_origin(screen_pos)
	var to := from + orbit_cam.project_ray_normal(screen_pos) * 80.0
	var info := _interactable_info(_ray(from, to))
	if str(info[0]) != "":
		_open_kind(str(info[0]), int(info[1]))

func _update_prompt() -> void:
	if mode != "walk" or panel_open:
		prompt_lbl.visible = false
		return
	var from := walk_cam.global_position
	var to := from + -walk_cam.global_transform.basis.z * 4.5
	var info := _interactable_info(_ray(from, to))
	var kind := str(info[0])
	var idx := int(info[1])
	if kind == "":
		prompt_lbl.visible = false
	elif kind == "slot":
		var rack := idx / 6
		var slot := idx % 6
		var srv := _server_at(rack, slot)
		if not srv.is_empty():
			prompt_lbl.text = "[E] Снять «%s» · %.0f°C    [R] — стойка R-%d" % [str(srv.name), float(srv.temp), rack + 1]
		else:
			var storage := _storage_list()
			if storage.is_empty():
				prompt_lbl.text = "[E] Слот R-%d/%d пуст · склад пуст" % [rack + 1, slot + 1]
			else:
				sel_storage = clampi(sel_storage, 0, storage.size() - 1)
				prompt_lbl.text = "[E] Поставить «%s» → R-%d слот %d    (1-9 — выбор, R — стойка)" % [str(storage[sel_storage].name), rack + 1, slot + 1]
		prompt_lbl.visible = true
	elif kind == "rack":
		prompt_lbl.text = "[E] Стойка R-%d — открыть" % (idx + 1)
		prompt_lbl.visible = true
	elif kind == "laptop":
		prompt_lbl.text = "[E] Ноутбук — открыть GUI"
		prompt_lbl.visible = true
	else:
		prompt_lbl.text = "[ E ]  %s" % ("терминал обучения" if kind == "lab" else "верстак/терминал сборки")
		prompt_lbl.visible = true

func _take_shot(path: String) -> void:
	# --shot=<path>: служебный захват кадра для проверки (не влияет на сейв)
	test_mode = true
	if path.contains("tabracks"):
		sel_tab = "racks"
		_rebuild_panel()
		_show_window()
	elif path.contains("tabshop"):
		sel_tab = "shop"
		_rebuild_panel()
		_show_window()
	elif path.contains("tabnauka"):
		sel_tab = "research"
		_rebuild_panel()
		_show_window()
	elif path.contains("tablab"):
		sel_tab = "lab"
		_rebuild_panel()
		_show_window()
	elif path.contains("tabhome"):
		sel_tab = "home"
		_rebuild_panel()
		_show_window()
	elif path.contains("tabbuilder"):
		sel_tab = "shop"
		shop_sub = "builder"
		_rebuild_panel()
		_show_window()
	elif path.contains("taborders"):
		sel_tab = "orders"
		_rebuild_panel()
		_show_window()
	elif path.contains("tabmodels"):
		sel_tab = "models"
		_rebuild_panel()
		_show_window()
	if path.contains("orbit") and mode == "walk":
		_toggle_mode()
	if path.contains("walk") and mode == "orbit":
		await get_tree().create_timer(0.6).timeout
		_toggle_mode()
	if path.contains("walkback"):
		player.rotation.y = PI
	if path.contains("laptopclose"):
		player.global_position = Vector3(0, 1.02, 5.6)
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

# ============ СЕЙВ / ТЕСТ ============
func _save_game() -> void:
	if test_mode:
		return
	var data := {
		"money": money, "rp": rp, "slots": slots, "power_cap": power_cap,
		"servers": servers, "models": models, "research": research, "contracts": contracts, "workers": workers, "stage": stage, "fab_chips": fab_chips, "fab_rd": fab_rd,
		"sel_tab": sel_tab, "sel_type": sel_type, "sel_size": sel_size, "sel_data": sel_data, "sel_epochs": sel_epochs,
		"uid": uid_counter, "logs": logs,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	money = float(d.get("money", money))
	rp = int(d.get("rp", 0))
	slots = int(d.get("slots", 6))
	power_cap = float(d.get("power_cap", 14.0))
	servers = d.get("servers", servers)
	models = d.get("models", [])
	research = d.get("research", {})
	contracts = d.get("contracts", [])
	workers = d.get("workers", [])
	stage = int(d.get("stage", 0))
	_loaded_had_stage = d.has("stage")
	fab_chips = d.get("fab_chips", [])
	fab_rd = d.get("fab_rd", {})
	sel_tab = str(d.get("sel_tab", "shop"))
	sel_type = str(d.get("sel_type", "chat"))
	sel_size = str(d.get("sel_size", "nano"))
	sel_data = str(d.get("sel_data", "wiki"))
	sel_epochs = int(d.get("sel_epochs", 3))
	uid_counter = int(d.get("uid", 1))
	logs = d.get("logs", [])
	if log_rt and not logs.is_empty():
		log_rt.text = "\n".join(logs)
	log_line("Прогресс загружен: серверов %d, моделей %d" % [servers.size(), models.size()], "#9dc46a")

func _run_bench() -> void:
	test_mode = true
	await get_tree().create_timer(2.0).timeout
	var t0 := Time.get_ticks_msec()
	var f0 := Engine.get_process_frames()
	await get_tree().create_timer(4.0).timeout
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	var fps := float(Engine.get_process_frames() - f0) / dt
	print("[BENCH] fps=", snappedf(fps, 0.1), " res=", get_viewport().get_visible_rect().size)
	get_tree().quit()

func _run_test_sim() -> void:
	test_mode = true
	print("[TEST] start money=", int(money), " servers=", servers.size(), " tflops=", int(agg().tflops))
	sel_type = "chat"
	sel_size = "nano"
	sel_data = "wiki"
	sel_epochs = 1
	_on_start_train()
	var guard := 0
	while training.is_empty() == false and guard < 600:
		_tick_logic(0.1)
		guard += 1
	print("[TEST] after training: models=", models.size(), " score=", (models[0].score if models.size() > 0 else -1), " rp=", rp)
	if models.size() > 0:
		_on_deploy(int(models[0].id))
		var m0: Dictionary = models[0]
		for i in range(50):
			_tick_logic(0.1)
		print("[TEST] deployed income/s=", model_income(m0), " money=", int(money), " users=", int(m0.users))
	_on_buy("cpu")
	print("[TEST] after buy cpu: servers=", servers.size(), " money=", int(money))
	if models.size() > 0:
		var sc_before := float(models[0].score)
		_on_finetune(int(models[0].id))
		guard = 0
		while not training.is_empty() and guard < 600:
			_tick_logic(0.1)
			guard += 1
		print("[TEST] after finetune score=", models[0].score, " before=", sc_before)
	_on_sell_server("cpu")
	print("[TEST] after sell cpu servers=", servers.size(), " money=", int(money))
	sel_gpu = "rtx4"
	sel_cpu = "c64"
	sel_ram = "r512"
	sel_nvme = "nv2"
	sel_cool = "air"
	sel_net = "eth25"
	sel_psu = "none"
	money = maxf(money, 50000.0)
	_on_build_custom()
	var built_id := -1
	for srv in servers:
		if int(srv.get("rack", -1)) < 0:
			built_id = int(srv.id)
	slots = maxi(slots, _installed_count() + 2)
	if built_id >= 0:
		_install_first_free(built_id)
	print("[TEST] custom built servers=", servers.size(), " installed=", _installed_count())
	_on_hire("ml")
	_on_hire("ml")
	print("[TEST] workers=", workers.size(), " salary=", _salary_total(), " ml_lv=", _role_levels("ml"))
	rp += 80
	var bought := 0
	for k in RESEARCH:
		var before_rp := rp
		_on_research(k)
		if research.has(k):
			bought += 1
		if rp == before_rp and not research.has(k):
			pass
	print("[TEST] research bought in tree pass=", bought, " owned=", research.size())
	money = maxf(money, 200000.0)
	sel_rent_key = "r500"
	_on_rent_toggle()
	print("[TEST] rent tf=", int(rent_tf))
	_on_stage_up()
	print("[TEST] stage=", stage, " slots=", slots)
	rp = maxi(rp, 40)
	research["chip_design"] = true
	sel_fab_kind = "gpu"
	sel_fab_node = "n5"
	sel_fab_scale = "L"
	_on_fab_build()
	print("[TEST] fab chips=", fab_chips.size(), " sel_gpu=", sel_gpu)
	print("[TEST] OK game_time=", game_time)
