extends CanvasLayer
## V3 GUI на плагине GTML: HUD (HTML/CSS) + окно ноутбука (HTML/CSS).
## Состояние игры → view.state; клики/селекты/слайдеры → обработчики ниже.

const GTML_SCRIPT = preload("res://addons/gtml/src/GtmlView.gd")

var world_ref: Node
var hud_view = null
var lap_view = null
var backdrop: ColorRect
var window_open := false
var _views_ready := false
var _pushing := false
var _acc_hud := 0.0
var _acc_lap := 0.0

var sel_tab := "home"
var shop_sub := "presets"
var sel_rack := 0
var sel_storage_idx := 0
var rack_filter := "all"
var branch_filter := "all"
var models_filter := "all"
var pending_delete_id := -1
var pending_delete_until := 0.0

var sel_gpu := "rtx4"
var sel_cpu := "c64"
var sel_ram := "r512"
var sel_nvme := "nv2"
var sel_cool := "air"
var sel_net := "eth25"
var sel_psu := "none"
var sel_cc := 1
var sel_fab_kind := "gpu"
var sel_fab_node := "n7"
var sel_fab_scale := "L"
var sel_rent := "r500"
var sel_type := "chat"
var sel_dataset := "wiki"
var sel_arch := "rnn"
var sel_prec := "bf16"
var sel_lr := "std"
var sel_batch := "std"
var p_slider_val := 250.0
var t_slider_val := 384.0

var logs: Array = []
var log_counter := 0
var prompt_text := ""
var toast_text := ""
var toast_until := 0.0

func _ready() -> void:
	layer = 5
	var hv = GTML_SCRIPT.new()
	hv.html_path = "res://ui/hud.html"
	hv.css_path = "res://ui/hud.css"
	hv.set_anchors_preset(Control.PRESET_FULL_RECT)
	hv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hv.name = "HudView"
	add_child(hv)
	hud_view = hv
	backdrop = ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.04, 0.62)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.visible = false
	backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				close_gui())
	add_child(backdrop)
	var lv = GTML_SCRIPT.new()
	lv.html_path = "res://ui/laptop.html"
	lv.css_path = "res://ui/laptop.css"
	lv.anchor_left = 0.5
	lv.anchor_right = 0.5
	lv.anchor_top = 0.5
	lv.anchor_bottom = 0.5
	lv.offset_left = -590
	lv.offset_right = 590
	lv.offset_top = -384
	lv.offset_bottom = 384
	lv.visible = false
	lv.name = "LaptopView"
	add_child(lv)
	lap_view = lv
	for v in [hv, lv]:
		v.item_clicked.connect(_on_item)
		v.button_clicked.connect(_on_button)
	lv.selection_changed.connect(_on_sel_changed)
	lv.state.state_changed.connect(_on_lap_state_changed)
	_init_state()
	Sim.changed.connect(refresh_all)
	call_deferred("_post_ready")

func _post_ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_fix_mouse(hud_view)
	_views_ready = true
	refresh_all()

func _fix_mouse(root: Node) -> void:
	for ch in root.get_children():
		_fix_mouse(ch)
	if root is Control and not (root is Button) and not (root is OptionButton) and not (root is HSlider) and not (root is LineEdit):
		(root as Control).mouse_filter = Control.MOUSE_FILTER_PASS

func _push_state(view, values: Dictionary) -> void:
	if view == null:
		return
	_pushing = true
	view.state.set_state(values)
	_pushing = false

func _init_state() -> void:
	var a = Sim.agg()
	_push_state(hud_view, {
		"stage_str": "ГАРАЖ", "money_str": Sim.fmt_money(int(Sim.money)),
		"tf_str": "%d TF" % int(a.tflops), "power_str": "—", "power_bad": false,
		"temp_str": "—", "temp_bad": false, "income_str": "+$0.0/сек",
		"rp_str": "0 RP", "tier_str": "ГАРАЖ", "tier_segs": _segs(16, 0.0),
		"train_title": "кластер простаивает", "train_metrics": "TFLOPS —",
		"train_segs": _segs(24, 0.0), "prompt_text": "", "toast_text": "",
		"log_lines": [], "hotbar": [], "hotbar_empty": true,
	})
	_push_state(lap_view, {
		"tab": "home", "stage_str": "ГАРАЖ", "money_str": Sim.fmt_money(int(Sim.money)),
		"income_str": "+$0.0/сек", "rp_str": "0 RP", "tf_str": "0 TF",
		"shop_sub": "presets", "storage_count_str": "(0)", "presets": [],
		"builder_preview": "", "builder_btn": "Собрать", "builder_cant": true,
		"fab_gpu_chips": [], "fab_gpu_chips_present": false,
		"fab_cpu_chips": [], "fab_cpu_chips_present": false,
		"fab_ram_chips": [], "fab_ram_chips_present": false,
		"fab_preview": "", "fab_btn": "Изготовить", "fab_cant": true,
		"fab_chips_list": [], "fab_chips_present": false,
		"storage_list": [], "storage_empty": true,
		"stage_name_str": "", "stage_desc_str": "", "stage_btn": "", "stage_cant": true,
		"slots_desc_str": "", "slots_btn": "", "slots_cant": true,
		"rent_btn": "Арендовать", "rent_note": "",
		"home_tiles": [],
		"rack_search": "", "rack_filters": [], "rack_tiles": [], "rack_title": "",
		"rack_slots": [], "install_btn_text": "Поставить", "racks_note": "",
		"type_opts": [], "param_presets": [], "params_str": "", "tokens_str": "",
		"p_slider": p_slider_val, "t_slider": t_slider_val,
		"prec_opts": [], "data_opts": [], "arch_opts": [], "arch_detail": "",
		"lr_opts": [], "batch_opts": [], "hyper_detail": "",
		"forecast_str": "≈—", "fc_segs": _segs(20, 0.0), "lab_checks": [],
		"lab_detail": "", "lab_btn": "Обучить", "lab_cant": true,
		"training_active": false, "train_live_str": "", "train_live2_str": "",
		"models_summary": "", "model_filters": [], "models_empty": true, "models_list": [],
		"branch_filters": [], "research_list": [], "salary_str": "$0.00/сек",
		"worker_roles": [], "workers_list": [], "workers_present": false,
		"orders_summary": "", "orders_empty": true, "contracts_list": [],
	})

func _segs(n: int, frac: float) -> Array:
	var out: Array = []
	var on_n = int(round(clampf(frac, 0.0, 1.0) * float(n)))
	for i in range(n):
		out.append({"i": i, "on": i < on_n})
	return out

func _bar_cls(frac: float) -> String:
	var f = clampf(frac, 0.0, 1.0)
	if f >= 0.95:
		return "w100"
	if f >= 0.8:
		return "w85"
	if f >= 0.65:
		return "w70"
	if f >= 0.5:
		return "w55"
	if f >= 0.35:
		return "w40"
	if f >= 0.2:
		return "w25"
	return "w10"

func _bar_bucket(frac: float) -> int:
	var f = clampf(frac, 0.0, 1.0)
	if f >= 0.95:
		return 6
	if f >= 0.8:
		return 5
	if f >= 0.65:
		return 4
	if f >= 0.5:
		return 3
	if f >= 0.35:
		return 2
	if f >= 0.2:
		return 1
	return 0

func _income_sum() -> float:
	var s = 0.0
	for m in Sim.models:
		if m.status == "deployed":
			s += Sim.model_income(m)
	return s

func bind(w: Node) -> void:
	world_ref = w

func is_open() -> bool:
	return window_open

func open_gui(tab: String = "", rack: int = -1) -> void:
	if tab != "":
		sel_tab = tab
	if rack >= 0:
		sel_rack = clampi(rack, 0, 17)
	window_open = true
	backdrop.visible = true
	lap_view.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _views_ready:
		push_laptop()

func close_gui() -> void:
	if not window_open:
		return
	window_open = false
	backdrop.visible = false
	if lap_view:
		lap_view.visible = false
	if world_ref and world_ref.has_method("unseat"):
		world_ref.unseat()
	if world_ref and str(world_ref.get("mode")) == "walk":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func set_prompt(t: String) -> void:
	if t == prompt_text:
		return
	prompt_text = t
	_push_state(hud_view, {"prompt_text": t})

func toast(msg: String) -> void:
	toast_text = msg
	toast_until = Sim.game_time + 3.0
	_push_state(hud_view, {"toast_text": msg})

func push_log(msg: String, color: String = "") -> void:
	var cls = ""
	match color:
		"#ffb454":
			cls = "amber"
		"#2dd4bf":
			cls = "teal"
		"#a3e635":
			cls = "green"
		"#ff6b57":
			cls = "red"
	log_counter += 1
	logs.append({"id": log_counter, "text": "[%s] %s" % [Time.get_time_string_from_system(), msg], "cls": cls})
	if logs.size() > 40:
		logs.remove_at(0)
	if _views_ready:
		_push_state(hud_view, {"log_lines": logs.slice(maxi(0, logs.size() - 8))})

func refresh_all() -> void:
	if not _views_ready:
		return
	push_hud()
	if window_open:
		push_laptop()

func refresh_top() -> void:
	push_hud()

func _process(delta: float) -> void:
	if not _views_ready:
		return
	_acc_hud += delta
	if _acc_hud >= 0.15:
		_acc_hud = 0.0
		push_hud()
	_acc_lap += delta
	if _acc_lap >= 0.7:
		_acc_lap = 0.0
		if window_open:
			push_laptop()
	if toast_text != "" and Sim.game_time >= toast_until:
		toast_text = ""
		_push_state(hud_view, {"toast_text": ""})
	if pending_delete_id >= 0 and Sim.game_time > pending_delete_until:
		pending_delete_id = -1
		if window_open and sel_tab == "models":
			push_laptop()

func push_hud() -> void:
	if hud_view == null:
		return
	var a = Sim.agg()
	var ti = Sim.tier_info()
	var cur: Dictionary = ti.cur
	var nxt = ti.next
	var tier_str = "%s · %s" % [str(cur.name), Sim.fmt_money(int(float(ti.worth)))]
	var tier_frac = 1.0
	if nxt:
		tier_frac = (float(ti.worth) - float(cur.at)) / maxf(1.0, float(nxt.at) - float(cur.at))
		tier_str += " → %s (%s)" % [str(nxt.name), Sim.fmt_money(int(float(nxt.at) - float(ti.worth)))]
	var train_title = "кластер простаивает"
	var train_metrics = "скорость %.1f ед./сек (%d TFLOPS)" % [Sim.train_speed(a), int(a.tflops)]
	var train_frac = 0.0
	if not Sim.training.is_empty():
		var tr: Dictionary = Sim.training
		train_frac = clampf(float(tr.done) / float(tr.work), 0.0, 1.0)
		var spd = Sim.train_speed(a) * float(tr.get("speed_mult", 1.0))
		var eta = int(maxf(0.0, float(tr.work) - float(tr.done)) / maxf(0.01, spd))
		train_title = "%s · %s · ~%d сек" % [str(tr.name), Sim.fmt_params(float(tr.params_b)), eta]
		train_metrics = "loss %.3f · accuracy %.1f%% · токены %s" % [float(tr.get("last_loss", 2.9)), float(tr.get("hist_acc", 0.0)), Sim.fmt_tokens(float(tr.tokens_b))]
	elif int(a.gpu) == 0 and float(a.tflops) <= 0.0:
		train_title = "нет GPU — купи или арендуй"
	var ht = Sim.hall_temp(a)
	var st = Sim.storage_list()
	sel_storage_idx = clampi(sel_storage_idx, 0, maxi(0, st.size() - 1))
	var hot: Array = []
	for i in mini(8, st.size()):
		var srv: Dictionary = st[i]
		var nm = str(srv.name)
		if nm.length() > 20:
			nm = nm.substr(0, 20)
		hot.append({"i": i, "label": "%d %s" % [i + 1, nm], "sel": i == sel_storage_idx})
	_push_state(hud_view, {
		"stage_str": Sim.STAGE_NAMES[Sim.stage].to_upper(),
		"money_str": Sim.fmt_money(int(Sim.money)),
		"tf_str": "%d TF" % int(a.tflops),
		"power_str": "%.1f / %.0f кВт" % [float(a.power_used), float(a.power_cap)],
		"power_bad": float(a.power_used) > float(a.power_cap) - 2.0,
		"temp_str": "%.0f°C" % ht,
		"temp_bad": ht > 90.0,
		"income_str": "+$%.1f/сек" % _income_sum(),
		"rp_str": "%d RP" % Sim.rp,
		"tier_str": tier_str,
		"tier_segs": _segs(16, tier_frac),
		"train_title": train_title,
		"train_metrics": train_metrics,
		"train_segs": _segs(24, train_frac),
		"log_lines": logs.slice(maxi(0, logs.size() - 8)),
		"hotbar": hot,
		"hotbar_empty": st.is_empty(),
	})

func push_laptop() -> void:
	if lap_view == null or not _views_ready:
		return
	var a = Sim.agg()
	var d: Dictionary = {
		"tab": sel_tab,
		"stage_str": Sim.STAGE_NAMES[Sim.stage].to_upper(),
		"money_str": Sim.fmt_money(int(Sim.money)),
		"income_str": "+$%.1f/сек" % _income_sum(),
		"rp_str": "%d RP" % Sim.rp,
		"tf_str": "%d TF" % int(a.tflops),
		"shop_sub": shop_sub,
	}
	d.merge(_shop_data(a), true)
	d.merge(_racks_data(a), true)
	d.merge(_lab_data(a), true)
	d.merge(_models_data(), true)
	d.merge(_research_data(), true)
	d.merge(_orders_data(), true)
	d.merge(_home_data(a), true)
	_push_state(lap_view, d)

func _home_data(a: Dictionary) -> Dictionary:
	var storage = Sim.storage_list()
	sel_storage_idx = clampi(sel_storage_idx, 0, maxi(0, storage.size() - 1))
	var hot_n = 0
	for srv in Sim.servers:
		if int(srv.get("rack", -1)) >= 0 and float(srv.temp) >= 78.0:
			hot_n += 1
	var stor_l1 = "пусто — собери сервер в мастерской" if storage.is_empty() else ("· " + str(storage[0].name))
	var stor_l2 = "" if storage.size() < 2 else ("· " + str(storage[1].name))
	var stor_l3 = ("…и ещё %d" % (storage.size() - 2)) if storage.size() > 2 else ""
	var tr_l1 = "кластер простаивает"
	var tr_l2 = "конфиг: %s · %s · %s" % [Sim.fmt_params(_params_b()), Sim.ARCHS[sel_arch].name, Sim.DATASETS[sel_dataset].name]
	var tr_big = "—"
	if not Sim.training.is_empty():
		var trd: Dictionary = Sim.training
		var tp = clampf(float(trd.done) / float(trd.work) * 100.0, 0.0, 100.0)
		tr_l1 = "%s · %.0f%%" % [str(trd.name), tp]
		tr_l2 = "loss %.2f · точность %.1f%%" % [float(trd.get("last_loss", 2.9)), float(trd.get("hist_acc", 0.0))]
		tr_big = "%d%%" % int(tp)
	var n_ready = 0
	var n_dep = 0
	for m in Sim.models:
		if m.status == "ready":
			n_ready += 1
		elif m.status == "deployed":
			n_dep += 1
	var ready_orders = 0
	for c in Sim.contracts:
		if Sim.contract_ready(c):
			ready_orders += 1
	var next_in = int(ceil(maxf(0.0, float(Sim.next_contract_at) - Sim.game_time)))
	var tiles = [
		{"key": "cluster", "title": "КЛАСТЕР", "big": "%d TF" % int(a.tflops),
			"l1": "TFLOPS: %d" % int(a.tflops), "l2": "Мощность: %.1f / %.0f кВт" % [float(a.power_used), float(a.power_cap)],
			"l3": ("Аренда облака: +%d TF при обучении" % int(Sim.rent_tf)) if Sim.rent_tf > 0.0 else "Аренда облака: выключена",
			"l4": "", "btn": "Открыть стойки", "tab": "racks"},
		{"key": "racks", "title": "СТОЙКИ", "big": "%d/%d" % [Sim.installed_count(), Sim.slots_cap()],
			"l1": "Занято слотов: %d" % Sim.installed_count(), "l2": "Температура зала: %.0f°C" % Sim.hall_temp(a),
			"l3": "Свободной мощности: %.1f кВт" % maxf(0.0, float(a.power_cap) - float(a.power_used)),
			"l4": ("Горячих серверов (≥78°C): %d" % hot_n) if hot_n > 0 else "", "btn": "Карта стоек", "tab": "racks"},
		{"key": "storage", "title": "СКЛАД", "big": str(storage.size()),
			"l1": stor_l1, "l2": stor_l2, "l3": stor_l3, "l4": "", "btn": "Серверы и конструктор", "tab": "shop"},
		{"key": "train", "title": "ОБУЧЕНИЕ", "big": tr_big,
			"l1": tr_l1, "l2": tr_l2, "l3": "", "l4": "", "btn": "Настроить обучение", "tab": "lab"},
		{"key": "models", "title": "МОДЕЛИ", "big": "$%.0f/сек" % _income_sum(),
			"l1": "В проде: %d · доход $%.1f/сек" % [n_dep, _income_sum()], "l2": "Готово к деплою: %d" % n_ready,
			"l3": "", "l4": "", "btn": "Модели", "tab": "models"},
		{"key": "orders", "title": "ЗАКАЗЫ", "big": str(ready_orders),
			"l1": "Готово к сдаче: %d" % ready_orders, "l2": "Активных заказов: %d" % Sim.contracts.size(),
			"l3": ("Следующий заказ через ~%d сек" % next_in) if Sim.contracts.size() < 6 else "Очередь заказов полна",
			"l4": "", "btn": "Заказы", "tab": "orders"},
		{"key": "science", "title": "НАУКА И КОМАНДА", "big": "%d RP" % Sim.rp,
			"l1": "Очки исследований: %d" % Sim.rp, "l2": "Изучено: %d/%d" % [Sim.research.size(), Sim.RESEARCH.size()],
			"l3": "Сотрудников: %d · зарплаты $%.2f/сек" % [Sim.workers.size(), Sim.salary_total()],
			"l4": "", "btn": "Дерево исследований", "tab": "research"},
		{"key": "hall", "title": "ЗАЛ", "big": "%.0f кВт" % float(a.power_cap),
			"l1": "Вместимость: %d слотов" % Sim.slots_cap(), "l2": "Свободных слотов: %d" % maxi(0, Sim.slots_cap() - Sim.installed_count()),
			"l3": "Стадия: %s" % Sim.STAGE_NAMES[Sim.stage], "l4": "", "btn": "Серверы", "tab": "shop"},
	]
	return {"home_tiles": tiles}

func _builder_sel() -> Dictionary:
	return {"gpu": sel_gpu, "cpu": sel_cpu, "ram": sel_ram, "nvme": sel_nvme, "cool": sel_cool, "net": sel_net, "psu": sel_psu, "chip_count": sel_cc}

func _fab_pick_list(kind: String, current: String, fmt_type: String) -> Array:
	var out: Array = []
	for chip in Sim.fab_chips:
		if str(chip.get("kind", "")) != kind:
			continue
		var key = "fab" + str(int(chip.id))
		var label = ""
		if fmt_type == "tf":
			label = "%s · %.0f TF" % [str(chip.name), float(chip.tf)]
		elif fmt_type == "cores":
			label = "%s · %d ядер" % [str(chip.name), int(chip.cores)]
		else:
			label = "%s · %d ГБ" % [str(chip.name), int(chip.gb)]
		out.append({"key": key, "name": label, "sel": current == key})
	return out

func _shop_data(a: Dictionary) -> Dictionary:
	var storage = Sim.storage_list()
	var presets: Array = []
	for key in Sim.PRESETS:
		var t: Dictionary = Sim.PRESETS[key]
		var pc = Sim.preset_custom(key)
		var n_in = 0
		var n_st = 0
		for srv in Sim.servers:
			if str(srv.get("type", "")) == key:
				if int(srv.get("rack", -1)) >= 0:
					n_in += 1
				else:
					n_st += 1
		var locked: bool = t.has("req") and not Sim.research.has(t.req)
		var stats = "%d TFLOPS · %.1f кВт · RAM %d ГБ · ядер %d" % [int(pc.gpu_tf), float(pc.power_used), int(pc.ram_gb), int(pc.cores)]
		if float(pc.cool_bonus) > 0.0:
			stats += " · охлаждение +%d" % int(pc.cool_bonus)
		if float(pc.gen_kw) > 0.0:
			stats += " · линия +%d кВт" % int(pc.gen_kw)
		if float(pc.nvme_tb) >= 8.0:
			stats += " · NVMe %d ТБ" % int(pc.nvme_tb)
		if float(pc.net_bonus) > 0.0:
			stats += " · сеть +%.0f%%" % (float(pc.net_bonus) * 100.0)
		presets.append({
			"key": key, "name": str(t.name), "desc": str(t.desc), "stats": stats,
			"owned": ("в стойках %d · на складе %d" % [n_in, n_st]) if n_in + n_st > 0 else "",
			"btn": "Закрыто" if locked else Sim.fmt_money(int(t.cost)),
			"cant": locked or Sim.money < float(t.cost), "hot": locked,
		})
	var sel = _builder_sel()
	var bc = Sim.builder_custom(sel)
	var bloc = Sim.builder_locked(sel)
	var b_preview = "%d TFLOPS · %.1f кВт · тепло %.2f · RAM %d ГБ · NVMe %d ТБ · ядер %d · стоимость %s" % [int(bc.gpu_tf), float(bc.power_used), float(bc.gpu_heat) * float(bc.heat_mult), int(bc.ram_gb), int(bc.nvme_tb), int(bc.cores), Sim.fmt_money(int(bc.cost))]
	if bloc != "":
		b_preview += " · закрыто: " + bloc
	var fcomp = Sim.fab_compute(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var fkey = Sim.fab_key(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var f_has_rd = Sim.fab_rd.has(fkey)
	var f_total = int(fcomp.unit) + (0 if f_has_rd else int(fcomp.rd))
	var f_preview = ""
	if sel_fab_kind == "ram":
		f_preview = "Модуль %d ГБ · %.2f кВт" % [int(fcomp.gb), float(fcomp.power)]
	elif sel_fab_kind == "cpu":
		f_preview = "%d ядер · %.0f TF (CPU) · %.2f кВт" % [int(fcomp.cores), float(fcomp.tf), float(fcomp.power)]
	else:
		f_preview = "%.0f TFLOPS · %.2f кВт · тепло %.2f" % [float(fcomp.tf), float(fcomp.power), float(fcomp.heat)]
	f_preview += "\nИзделие: %s" % Sim.fmt_money(int(fcomp.unit))
	if not f_has_rd:
		f_preview += " + R&D %s и %d RP" % [Sim.fmt_money(int(fcomp.rd)), Sim.fab_rd_rp(sel_fab_kind, sel_fab_node, sel_fab_scale)]
	f_preview += "\nИтого: %s" % Sim.fmt_money(f_total)
	if Sim.fab_locked(sel_fab_kind, sel_fab_node):
		var req_name = "Свои чипы" if not Sim.research.has("chip_design") else str(Sim.RESEARCH[str(Sim.FAB_NODES[sel_fab_node].req)].name)
		f_preview += "\nЗакрыто: нужно исследование «%s»" % req_name
	var fab_list: Array = []
	for chip in Sim.fab_chips:
		var kind_s = str(chip.get("kind", ""))
		var body = ""
		if kind_s == "ram":
			body = "%d ГБ" % int(chip.gb)
		elif kind_s == "cpu":
			body = "%d ядер" % int(chip.cores)
		else:
			body = "%.0f TF" % float(chip.tf)
		fab_list.append({"id": int(chip.id), "text": "%s · %s · %s · %.1f кВт · %s" % [str(chip.name), kind_s.to_upper(), body, float(chip.power), Sim.fmt_money(int(chip.cost))]})
	var storage_items: Array = []
	for srv in storage:
		var c: Dictionary = srv.get("custom", {})
		var stats2 = "%d TFLOPS · %.1f кВт · RAM %d ГБ · ядер %d · NVMe %d ТБ · себестоимость %s" % [int(c.get("gpu_tf", 0)), float(c.get("power_used", 0.0)), int(c.get("ram_gb", 0)), int(c.get("cores", 0)), int(c.get("nvme_tb", 0)), Sim.fmt_money(int(c.get("cost", 600)))]
		storage_items.append({"id": int(srv.id), "name": str(srv.name), "stats": stats2, "refund": Sim.fmt_money(int(int(c.get("cost", 600)) * 0.5))})
	var stage_cost = int(Sim.STAGE_COSTS[Sim.stage]) if Sim.stage < 4 else 0
	var expand_cost = Sim.expand_slots_cost()
	var fab_gpu_all: Array = _fab_pick_list("gpu", sel_gpu, "tf") + _fab_pick_list("tpu", sel_gpu, "tf")
	var fab_cpu_all: Array = _fab_pick_list("cpu", sel_cpu, "cores")
	var fab_ram_all: Array = _fab_pick_list("ram", sel_ram, "gb")
	return {
		"presets": presets,
		"builder_preview": b_preview,
		"builder_btn": "Собрать «%s» — %s" % [Sim.builder_name(sel), Sim.fmt_money(int(bc.cost))],
		"builder_cant": Sim.money < int(bc.cost) or bloc != "",
		"fab_gpu_chips": fab_gpu_all,
		"fab_gpu_chips_present": not fab_gpu_all.is_empty(),
		"fab_cpu_chips": fab_cpu_all,
		"fab_cpu_chips_present": not fab_cpu_all.is_empty(),
		"fab_ram_chips": fab_ram_all,
		"fab_ram_chips_present": not fab_ram_all.is_empty(),
		"fab_preview": f_preview,
		"fab_btn": "Изготовить чип — %s" % Sim.fmt_money(f_total),
		"fab_cant": Sim.money < f_total or Sim.fab_locked(sel_fab_kind, sel_fab_node) or (not f_has_rd and Sim.rp < Sim.fab_rd_rp(sel_fab_kind, sel_fab_node, sel_fab_scale)),
		"fab_chips_list": fab_list,
		"fab_chips_present": not fab_list.is_empty(),
		"storage_list": storage_items,
		"storage_empty": storage.is_empty(),
		"storage_count_str": "(%d)" % storage.size(),
		"stage_name_str": "Помещение: %s" % Sim.STAGE_NAMES[Sim.stage],
		"stage_desc_str": "Доступно стоек: %d · предел слотов: %d · базовая мощность: %.0f кВт." % [int(Sim.STAGE_RACKS[Sim.stage]), Sim.slots_cap(), float(Sim.STAGE_POWER[Sim.stage])],
		"stage_btn": "Мегацентр — потолок" if Sim.stage >= 4 else ("Расширить до «%s» — %s" % [Sim.STAGE_NAMES[Sim.stage + 1], Sim.fmt_money(stage_cost)]),
		"stage_cant": Sim.stage >= 4 or Sim.money < stage_cost,
		"slots_desc_str": "Сейчас вместимость: %d серверов (стадия + бонусы). Слоты видны во вкладке «Стойки»." % Sim.slots_cap(),
		"slots_btn": "Лимит слотов этой стадии" if Sim.installed_count() >= Sim.slots_cap() else ("Расширить — %s" % Sim.fmt_money(expand_cost)),
		"slots_cant": Sim.money < expand_cost or Sim.installed_count() >= Sim.slots_cap(),
		"rent_btn": ("Отменить аренду (%d TF)" % int(Sim.rent_tf)) if Sim.rent_tf > 0.0 else ("Арендовать %s" % str(Sim.RENT_OPTS[sel_rent].name)),
		"rent_note": ("Активна аренда: %d TFLOPS, $%.1f/сек только при обучении. RAM не даёт." % [int(Sim.rent_tf), float(Sim.RENT_OPTS[sel_rent].rate)]) if Sim.rent_tf > 0.0 else ("Аренда не активна. Свои TFLOPS: %d." % int(a.tflops)),
	}

func _shop_stats_line(srv: Dictionary) -> String:
	var c: Dictionary = srv.get("custom", {})
	return "%.0f°C · %d TF · %.1f кВт · OC %d%%" % [float(srv.temp), int(float(c.get("gpu_tf", 0.0)) * (1.0 + float(srv.get("oc", 0.0)))), Sim.server_power(srv), int(float(srv.get("oc", 0.0)) * 100.0)]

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
				var srv0 = Sim.server_at(r, s_idx)
				if not srv0.is_empty() and float(srv0.get("oc", 0.0)) > 0.0:
					return true
			return false
	return true

func _racks_data(a: Dictionary) -> Dictionary:
	var storage = Sim.storage_list()
	sel_storage_idx = clampi(sel_storage_idx, 0, maxi(0, storage.size() - 1))
	var filters: Array = []
	for fd in [["all", "Все стойки"], ["busy", "Занятые"], ["empty", "Пустые"], ["free", "Есть свободные слоты"], ["hot", "Горячие ≥78°C"], ["oc", "С разгоном"]]:
		filters.append({"key": str(fd[0]), "name": str(fd[1]), "sel": rack_filter == str(fd[0])})
	var tiles: Array = []
	for r in range(18):
		var occ = 0
		var max_t = 0.0
		for s_idx in range(6):
			var srv0 = Sim.server_at(r, s_idx)
			if not srv0.is_empty():
				occ += 1
				max_t = maxf(max_t, float(srv0.temp))
		if not _rack_matches(r, occ, max_t) and r != sel_rack:
			continue
		var closed: bool = r >= int(Sim.STAGE_RACKS[Sim.stage]) or r * 6 >= Sim.slots_cap()
		var label = ""
		if closed:
			label = "R-%d · закрыто" % (r + 1)
		elif occ == 0:
			label = "R-%d · пусто" % (r + 1)
		else:
			label = "R-%d · %d/6 · %.0f°C" % [r + 1, occ, max_t]
		tiles.append({"id": r, "label": label, "sel": r == sel_rack, "hot": max_t >= 78.0, "closed": closed})
	var sel_occ = 0
	var sel_max = 0.0
	for s_idx in range(6):
		var srv0 = Sim.server_at(sel_rack, s_idx)
		if not srv0.is_empty():
			sel_occ += 1
			sel_max = maxf(sel_max, float(srv0.temp))
	var slots: Array = []
	for s_idx in range(6):
		var srv = Sim.server_at(sel_rack, s_idx)
		if srv.is_empty():
			var closed2: bool = sel_rack >= int(Sim.STAGE_RACKS[Sim.stage]) or sel_rack * 6 + s_idx >= Sim.slots_cap()
			slots.append({"n": s_idx + 1, "filled": false, "id": -1, "name": "", "stats": "", "oc_str": "", "refund": "", "hotbad": false, "hotwarn": false, "cant": storage.is_empty() or closed2})
		else:
			var c: Dictionary = srv.get("custom", {})
			var t = float(srv.temp)
			slots.append({
				"n": s_idx + 1, "filled": true, "id": int(srv.id),
				"name": "%d. %s" % [s_idx + 1, str(srv.name)],
				"stats": _shop_stats_line(srv),
				"oc_str": "%d%%" % int(float(srv.get("oc", 0.0)) * 100.0),
				"refund": Sim.fmt_money(int(int(c.get("cost", 600)) * 0.5)),
				"hotbad": t >= 85.0, "hotwarn": t >= 70.0 and t < 85.0, "cant": false,
			})
	var install_txt = "нет серверов на складе"
	if not storage.is_empty():
		install_txt = "Поставить «%s»" % str(storage[sel_storage_idx].name)
	return {
		"rack_filters": filters,
		"rack_tiles": tiles,
		"rack_title": "R-%d · занято %d/6 · макс. %.0f°C" % [sel_rack + 1, sel_occ, sel_max],
		"rack_slots": slots,
		"install_btn_text": install_txt,
		"racks_note": "Установлено %d/%d · свободно %.1f кВт · на складе: %d" % [Sim.installed_count(), Sim.slots_cap(), maxf(0.0, float(a.power_cap) - float(a.power_used)), storage.size()],
	}

func _params_from_slider(v: float) -> float:
	return pow(10.0, lerpf(-3.0, 5.0, clampf(v, 0.0, 1000.0) / 1000.0))

func _slider_from_params(b: float) -> float:
	return clampf((log(maxf(b, 0.0001)) / log(10.0) + 3.0) / 8.0 * 1000.0, 0.0, 1000.0)

func _tokens_from_slider(v: float) -> float:
	return pow(10.0, lerpf(-2.0, 4.0, clampf(v, 0.0, 1000.0) / 1000.0))

func _slider_from_tokens(b: float) -> float:
	return clampf((log(maxf(b, 0.0001)) / log(10.0) + 2.0) / 6.0 * 1000.0, 0.0, 1000.0)

func _params_b() -> float:
	return _params_from_slider(p_slider_val)

func _tokens_b() -> float:
	return _tokens_from_slider(t_slider_val)

func _lab_cfg() -> Dictionary:
	return {"type": sel_type, "params_b": _params_b(), "tokens_b": _tokens_b(), "dataset": sel_dataset, "arch": sel_arch, "precision": sel_prec, "lr": sel_lr, "batch": sel_batch}

func _lab_data(a: Dictionary) -> Dictionary:
	var busy = not Sim.training.is_empty()
	var cfg = _lab_cfg()
	var params_b = float(cfg.params_b)
	var tokens_b = float(cfg.tokens_b)
	var type_opts: Array = []
	var t_short = {"chat": "Чат-бот", "code": "Код", "image": "Картинки", "voice": "Голос", "analyst": "Аналитик"}
	for k in Sim.MODEL_TYPES:
		type_opts.append({"key": k, "name": t_short.get(k, Sim.MODEL_TYPES[k].name), "sel": sel_type == k, "locked": false})
	var param_presets: Array = []
	for pd in [[0.001, "1M"], [0.1, "100M"], [1.0, "1B"], [7.0, "7B"], [70.0, "70B"], [1000.0, "1T"], [100000.0, "100T"]]:
		param_presets.append({"key": str(pd[1]), "name": str(pd[1]), "val": float(pd[0])})
	var prec_opts: Array = []
	for k in Sim.PREC_OPTS:
		var po: Dictionary = Sim.PREC_OPTS[k]
		prec_opts.append({"key": k, "name": str(po.name), "sel": sel_prec == k, "sub": "%.1f байт/парам · скорость ×%.2f" % [float(po.bytes), float(po.speed)], "locked": false})
	var data_opts: Array = []
	var d_short = {"web": "Веб-скрейп", "wiki": "Курируемый", "synth": "Синтетика"}
	for k in Sim.DATASETS:
		var dcost = Sim.dataset_cost(params_b, tokens_b, str(k))
		data_opts.append({"key": k, "name": d_short.get(k, Sim.DATASETS[k].name), "sel": sel_dataset == k, "sub": "качество %d%% · %s" % [int(Sim.DATASETS[k].q * 100.0), Sim.fmt_money(dcost)], "locked": false})
	var arch_opts: Array = []
	var a_short = {"rnn": "Gen1 MLP", "transformer": "Gen2 Transf.", "moe": "Gen3 MoE", "diffusion": "Gen4 Diff.", "agi": "Gen5 AGI"}
	for k in Sim.ARCHS:
		var ad: Dictionary = Sim.ARCHS[k]
		var locked: bool = str(ad.get("req", "")) != "" and not Sim.research.has(str(ad.req))
		var sub = "работа ×%.1f · качество ×%.2f" % [float(ad.work), float(ad.quality)]
		if locked:
			sub += " · закрыто"
		arch_opts.append({"key": k, "name": a_short.get(k, ad.name), "sel": sel_arch == k, "sub": sub, "locked": locked})
	var lr_opts: Array = []
	for k in Sim.LR_OPTS:
		lr_opts.append({"key": k, "name": str(Sim.LR_OPTS[k].name), "sel": sel_lr == k, "locked": false})
	var batch_opts: Array = []
	for k in Sim.BATCH_OPTS:
		batch_opts.append({"key": k, "name": str(Sim.BATCH_OPTS[k].name), "sel": sel_batch == k, "locked": false})
	var archd: Dictionary = Sim.ARCHS[sel_arch]
	var arch_locked: bool = str(archd.get("req", "")) != "" and not Sim.research.has(str(archd.req))
	var bcost = Sim.build_cost(params_b, tokens_b, sel_dataset)
	var work = Sim.model_work(params_b, tokens_b, sel_arch)
	var spd = Sim.train_speed(a) * Sim.speed_mult_cfg(cfg)
	var secs = work / spd if spd > 0.0 else -1.0
	var sec_str = "нет TFLOPS!" if secs < 0.0 else "~%d сек" % int(ceil(secs))
	var ram_need = Sim.model_ram_gb(params_b, sel_prec)
	var ram_ok = float(a.ram) >= ram_need
	var fc = Sim.forecast_score(cfg, a)
	var checks = [
		{"key": "money", "bad": Sim.money < bcost, "text": ("✓ Хватает денег: " + Sim.fmt_money(bcost)) if Sim.money >= bcost else ("✗ Нужно " + Sim.fmt_money(bcost))},
		{"key": "gpu", "bad": float(a.tflops) + Sim.rent_tf <= 0.0, "text": ("✓ Вычисления: %d TFLOPS" % int(float(a.tflops) + Sim.rent_tf)) if float(a.tflops) + Sim.rent_tf > 0.0 else "✗ Нет TFLOPS — поставь GPU или арендуй"},
		{"key": "ram", "bad": not ram_ok, "text": ("✓ RAM хватает: %.0f/%.0f ГБ" % [float(a.ram), ram_need]) if ram_ok else ("✗ Не хватает RAM: нужно %.0f ГБ, есть %.0f" % [ram_need, float(a.ram)])},
		{"key": "arch", "bad": arch_locked, "text": "✓ Архитектура открыта" if not arch_locked else ("✗ Нужна наука: " + str(Sim.RESEARCH[str(archd.req)].name))},
	]
	var live_str = ""
	var live2 = ""
	if busy:
		var trd: Dictionary = Sim.training
		var p = clampf(float(trd.done) / float(trd.work) * 100.0, 0.0, 100.0)
		live_str = "%s · %.0f%% · loss %.2f · acc %.1f%%" % [str(trd.name), p, float(trd.get("last_loss", 2.9)), float(trd.get("hist_acc", 0.0))]
		live2 = "параметров %s · токены %s · прогноз %.0f%%" % [Sim.fmt_params(float(trd.params_b)), Sim.fmt_tokens(float(trd.tokens_b)), float(trd.get("forecast", 0.0))]
	return {
		"type_opts": type_opts, "param_presets": param_presets,
		"params_str": "%s параметров" % Sim.fmt_params(params_b),
		"tokens_str": "%s (оптимум Хинчиллы: %s)" % [Sim.fmt_tokens(tokens_b), Sim.fmt_tokens(Sim.optimal_tokens(params_b))],
		"p_slider": p_slider_val, "t_slider": t_slider_val,
		"prec_opts": prec_opts, "data_opts": data_opts, "arch_opts": arch_opts,
		"arch_detail": "%s: работа ×%.1f · качество ×%.2f · доход ×%.1f%s" % [str(archd.name), float(archd.work), float(archd.quality), float(archd.income), " · закрыто" if arch_locked else ""],
		"lr_opts": lr_opts, "batch_opts": batch_opts,
		"hyper_detail": "LR: %+d%% скорость, %+d%% качество · Батч: %+d%% скорость, %+d%% качество · %s скорость %+d%%" % [int((float(Sim.LR_OPTS[sel_lr].speed) - 1.0) * 100.0), int((float(Sim.LR_OPTS[sel_lr].q) - 1.0) * 100.0), int((float(Sim.BATCH_OPTS[sel_batch].speed) - 1.0) * 100.0), int((float(Sim.BATCH_OPTS[sel_batch].q) - 1.0) * 100.0), str(Sim.PREC_OPTS[sel_prec].name), int((float(Sim.PREC_OPTS[sel_prec].speed) - 1.0) * 100.0)],
		"forecast_str": "≈%.0f%%" % fc,
		"fc_segs": _segs(20, fc / 100.0),
		"lab_checks": checks,
		"lab_detail": "Работа: %d ед. · скорость %.1f/сек · время %s\nДатасет %s + сборка %s = %s · RAM нужно %.0f ГБ" % [int(work), spd, sec_str, Sim.fmt_money(Sim.dataset_cost(params_b, tokens_b, sel_dataset)), Sim.fmt_money(int(pow(maxf(params_b, 0.0001), 0.85) * 2600.0)), Sim.fmt_money(bcost), ram_need],
		"lab_btn": "Обучение уже идёт…" if busy else ("Обучить модель за %s" % Sim.fmt_money(bcost)),
		"lab_cant": busy or Sim.money < bcost or float(a.tflops) + Sim.rent_tf <= 0.0 or not ram_ok or arch_locked,
		"training_active": busy,
		"train_live_str": live_str, "train_live2_str": live2,
	}

func _models_data() -> Dictionary:
	var n_dep = 0
	var n_ready = 0
	for m in Sim.models:
		if m.status == "deployed":
			n_dep += 1
		elif m.status == "ready":
			n_ready += 1
	var filters: Array = []
	for fd in [["all", "Все"], ["ready", "Готово"], ["deployed", "В проде"]]:
		filters.append({"key": str(fd[0]), "name": str(fd[1]), "sel": models_filter == str(fd[0])})
	var items: Array = []
	for m in Sim.models:
		if models_filter == "ready" and m.status != "ready":
			continue
		if models_filter == "deployed" and m.status != "deployed":
			continue
		var is_ft = not Sim.training.is_empty() and bool(Sim.training.get("finetune", false)) and int(Sim.training.get("model_id", -999)) == int(m.id)
		var is_dep = m.status == "deployed" and not is_ft
		var line = ""
		if is_ft:
			line = "Идёт дообучение..."
		elif m.status == "deployed":
			line = "$%.1f/сек · пользователей: %d · заработано %s" % [Sim.model_income(m), int(m.users), Sim.fmt_money(int(m.earned))]
		else:
			line = "Потенциал после деплоя: $%.1f/сек" % Sim.model_income(m)
		var ft_cost = int(pow(maxf(float(m.get("params_b", 0.1)), 0.0001), 0.85) * 2600.0 * 0.25) + 400
		var arch_name = str(Sim.ARCHS.get(str(m.get("arch", "transformer")), Sim.ARCHS["transformer"]).name)
		var status_txt = "Дообучение..." if is_ft else ("В ПРОДЕ" if m.status == "deployed" else "ГОТОВА")
		var pending = pending_delete_id == int(m.id)
		items.append({
			"id": int(m.id), "name": str(m.name), "type_name": str(Sim.MODEL_TYPES[str(m.type)].name),
			"sub": "%s · %s · %s · %s" % [Sim.fmt_params(float(m.get("params_b", 0.1))), arch_name, str(m.get("precision", "bf16")).to_upper(), status_txt],
			"line": line, "score_str": "%.1f%%" % float(m.score),
			"bar_cls": _bar_cls(float(m.score) / 100.0), "bkey": int(m.id) * 10 + _bar_bucket(float(m.score) / 100.0),
			"is_dep": is_dep, "is_ft": is_ft,
			"can_deploy": m.status == "ready" and not is_ft,
			"ft_cant": is_ft or not Sim.training.is_empty() or Sim.money < ft_cost,
			"ft_cost_str": Sim.fmt_money(ft_cost),
			"sell_str": Sim.fmt_money(Sim.sell_price(m)),
			"del_str": "Точно?" if pending else "Удалить",
		})
	return {
		"models_summary": "Моделей: %d · в проде: %d · готово: %d · доход $%.1f/сек" % [Sim.models.size(), n_dep, n_ready, _income_sum()],
		"model_filters": filters,
		"models_empty": Sim.models.is_empty(),
		"models_list": items,
	}

func _research_depth(key: String) -> int:
	var d = 0
	var cur = key
	var guard = 0
	while guard < 12:
		var r: Dictionary = Sim.RESEARCH.get(cur, {})
		var rq = str(r.get("req", ""))
		if rq == "":
			break
		cur = rq
		d += 1
		guard += 1
	return d

func _research_data() -> Dictionary:
	var bf: Array = [{"key": "all", "name": "Все ветки", "sel": branch_filter == "all"}]
	for bk in Sim.BRANCHES:
		bf.append({"key": bk, "name": Sim.BRANCHES[bk], "sel": branch_filter == bk})
	var items: Array = []
	for key in Sim.RESEARCH:
		var r: Dictionary = Sim.RESEARCH[key]
		if branch_filter != "all" and str(r.get("branch", "")) != branch_filter:
			continue
		var req = str(r.get("req", ""))
		var req_ok: bool = req == "" or Sim.research.has(req)
		var owned: bool = Sim.research.has(key)
		var indent = ""
		for di in _research_depth(key):
			indent += "    "
		var desc = str(r.desc)
		if not req_ok:
			desc += " · нужно: " + str(Sim.RESEARCH[req].name)
		var stats = "изучено" if owned else (("доступно · %d RP" % int(r.cost)) if req_ok else "заблокировано")
		items.append({
			"key": key, "title": "%s%s" % [indent, str(r.name)], "desc": desc, "stats": stats,
			"btn": "Изучено" if owned else ("Изучить — %d RP" % int(r.cost)),
			"cant": owned or not req_ok or Sim.rp < int(r.cost),
		})
	var roles: Array = []
	for role in Sim.WORKER_ROLES:
		var rd: Dictionary = Sim.WORKER_ROLES[role]
		roles.append({
			"key": role, "name": "%s — в штате %d (уровней сумма %d)" % [str(rd.name), Sim.role_count(role), Sim.role_levels(role)],
			"desc": str(rd.desc), "stats": "найм: %s" % Sim.fmt_money(Sim.hire_cost(role)),
			"cost_str": Sim.fmt_money(Sim.hire_cost(role)),
			"cant": Sim.money < Sim.hire_cost(role),
		})
	var ws = Sim.workers.duplicate()
	var role_order = ["ml", "devops", "data", "sales"]
	ws.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var rx: int = role_order.find(str(x.get("role", "")))
		var ry: int = role_order.find(str(y.get("role", "")))
		if rx != ry:
			return rx < ry
		return int(x.level) > int(y.level))
	var wlist: Array = []
	for w in ws:
		var need = 3 * int(w.level)
		var frac = 1.0 if int(w.level) >= 5 else clampf(float(w.xp) / maxf(1.0, float(need)), 0.0, 1.0)
		wlist.append({
			"id": int(w.id),
			"text": "%s · Lv%d · опыт %d/%d · $%.2f/сек" % [Sim.WORKER_ROLES[str(w.role)].name, int(w.level), int(w.xp), need, 0.12 * float(w.level)],
			"bar_cls": _bar_cls(frac), "bkey": int(w.id) * 10 + _bar_bucket(frac),
		})
	return {
		"branch_filters": bf, "research_list": items,
		"salary_str": "$%.2f/сек" % Sim.salary_total(),
		"worker_roles": roles, "workers_list": wlist, "workers_present": not Sim.workers.is_empty(),
	}

func _contract_rank(c: Dictionary) -> int:
	if bool(c.get("done", false)):
		return 2
	return 0 if Sim.contract_ready(c) else 1

func _orders_data() -> Dictionary:
	var ready_n = 0
	var ready_sum = 0
	for c in Sim.contracts:
		if Sim.contract_ready(c):
			ready_n += 1
			ready_sum += int(c.reward)
	var next_in = int(ceil(maxf(0.0, float(Sim.next_contract_at) - Sim.game_time)))
	var head = "Готово к сдаче: %d · доступно %s" % [ready_n, Sim.fmt_money(ready_sum)]
	head += " · очередь полна" if Sim.contracts.size() >= 6 else " · следующий заказ ~%d сек" % next_in
	var sorted_c = Sim.contracts.duplicate()
	sorted_c.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var rx = _contract_rank(x)
		var ry = _contract_rank(y)
		if rx != ry:
			return rx < ry
		var bx = Sim.contract_best(x)
		var by = Sim.contract_best(y)
		var dx = float(x.min_score) - (float(bx.score) if not bx.is_empty() else 0.0)
		var dy = float(y.min_score) - (float(by.score) if not by.is_empty() else 0.0)
		if absf(dx - dy) > 0.01:
			return dx < dy
		return int(x.reward) > int(y.reward))
	var items: Array = []
	for c in sorted_c:
		var done: bool = bool(c.done)
		var ready = Sim.contract_ready(c)
		var best = Sim.contract_best(c)
		var best_str = ""
		var best_bad = false
		var frac = 0.0
		if best.is_empty():
			best_str = "Нет модели этого типа · надо ≥%d%%" % int(c.min_score)
			best_bad = true
		else:
			frac = clampf(float(best.score) / maxf(1.0, float(c.min_score)), 0.0, 1.0)
			var diff = float(best.score) - float(c.min_score)
			best_str = "Лучшая «%s» %.0f%% / надо ≥%d%% · %s" % [str(best.name), float(best.score), int(c.min_score), (("+%d ✓") if diff >= 0.0 else ("%d" % int(diff)))]
			best_bad = diff < 0.0
		items.append({
			"id": int(c.id), "client": str(c.client), "reward_str": Sim.fmt_money(int(c.reward)),
			"sub": "%s · ≥%s · награда +2 RP" % [Sim.MODEL_TYPES[str(c.type)].name, Sim.fmt_params(float(c.params_b))],
			"best_str": best_str, "best_bad": best_bad, "bar_cls": _bar_cls(frac), "bkey": int(c.id) * 10 + _bar_bucket(frac),
			"ready": ready, "done": done, "cant": done or not ready,
			"btn": "Выполнено ✓" if done else (("Сдать · +%s" % Sim.fmt_money(int(c.reward))) if ready else ("Нет модели · надо %d%%" % int(c.min_score))),
		})
	return {"orders_summary": head, "orders_empty": Sim.contracts.is_empty(), "contracts_list": items}

func _on_button(handler: String) -> void:
	match handler:
		"close_win":
			close_gui()
		"save_game":
			Sim.save()
			toast("Сохранено")
		"reset_game":
			Sim.reset_fresh()
			Sim.save()
			if world_ref and world_ref.has_method("sync_slots"):
				world_ref.sync_slots()
			push_log("Новая игра: гараж, $12 000, две стартовые стойки. Удачи, оператор.", "#ffb454")
			refresh_all()
			toast("Игра сброшена")
		"build_server":
			Sim.build_custom(_builder_sel())
		"build_fab":
			Sim.fab_build(sel_fab_kind, sel_fab_node, sel_fab_scale)
		"stage_up":
			Sim.stage_up()
		"expand_slots":
			Sim.expand_slots()
		"rent_toggle_act":
			Sim.rent_toggle(sel_rent)
		"find_server_ui":
			_find_server_ui()
		"start_train":
			if Sim.start_training(_lab_cfg()):
				toast("Обучение запущено")
		"cancel_train":
			Sim.cancel_training()

func _on_item(handler: String, args: Array) -> void:
	match handler:
		"tab_to":
			sel_tab = str(args[0]) if args.size() > 0 else "home"
			push_laptop()
		"set_sub":
			shop_sub = str(args[0])
			push_laptop()
		"hot_pick":
			sel_storage_idx = int(args[0])
			var st = Sim.storage_list()
			if sel_storage_idx < st.size():
				toast("Выбран: " + str(st[sel_storage_idx].name))
			push_hud()
		"buy_preset":
			Sim.buy_preset(str(args[0]))
		"install_first":
			Sim.install_first_free(int(args[0]))
		"sell_srv":
			Sim.sell_server(int(args[0]))
		"fab_pick_gpu":
			sel_gpu = str(args[0])
			push_laptop()
		"fab_pick_cpu":
			sel_cpu = str(args[0])
			push_laptop()
		"fab_pick_ram":
			sel_ram = str(args[0])
			push_laptop()
		"pick_rack":
			sel_rack = clampi(int(args[0]), 0, 17)
			push_laptop()
		"pick_rack_rel":
			sel_rack = clampi(sel_rack + int(args[0]), 0, 17)
			push_laptop()
		"rack_filter_set":
			rack_filter = str(args[0])
			push_laptop()
		"install_slot":
			_install_slot_ui(int(args[0]) - 1)
		"oc_srv":
			Sim.oc_cycle(int(args[0]))
		"uns_srv":
			Sim.uninstall_server(int(args[0]))
		"sell_srv_row":
			Sim.sell_server(int(args[0]))
		"set_opt":
			_set_opt(str(args[0]), str(args[1]))
		"p_preset":
			var b = float(args[0])
			p_slider_val = _slider_from_params(b)
			t_slider_val = _slider_from_tokens(Sim.optimal_tokens(b))
			_push_state(lap_view, {"p_slider": p_slider_val, "t_slider": t_slider_val})
			push_laptop()
		"deploy_m":
			Sim.deploy_model(int(args[0]))
		"finetune_m":
			Sim.finetune_model(int(args[0]))
		"sell_m":
			Sim.sell_model(int(args[0]))
		"delete_m":
			_delete_model_ui(int(args[0]))
		"model_filter_set":
			models_filter = str(args[0])
			push_laptop()
		"branch_set":
			branch_filter = str(args[0])
			push_laptop()
		"buy_res":
			Sim.buy_research(str(args[0]))
		"hire_w":
			Sim.hire(str(args[0]))
		"fire_w":
			Sim.fire(int(args[0]))
		"claim_c":
			Sim.claim_contract(int(args[0]))

func _on_sel_changed(select_id: String, value: String) -> void:
	match select_id:
		"b_gpu":
			sel_gpu = value
		"b_cpu":
			sel_cpu = value
		"b_ram":
			sel_ram = value
		"b_nvme":
			sel_nvme = value
		"b_cool":
			sel_cool = value
		"b_net":
			sel_net = value
		"b_psu":
			sel_psu = value
		"b_cc":
			sel_cc = int(value)
		"f_kind":
			sel_fab_kind = value
		"f_node":
			sel_fab_node = value
		"f_scale":
			sel_fab_scale = value
		"r_key":
			sel_rent = value
	push_laptop()

func _on_lap_state_changed(key: String, new_value, _old_value) -> void:
	if _pushing:
		return
	if key == "p_slider":
		p_slider_val = float(new_value)
		push_laptop()
	elif key == "t_slider":
		t_slider_val = float(new_value)
		push_laptop()

func _set_opt(kind: String, key: String) -> void:
	match kind:
		"type":
			sel_type = key
		"prec":
			sel_prec = key
		"data":
			sel_dataset = key
		"arch":
			sel_arch = key
		"lr":
			sel_lr = key
		"batch":
			sel_batch = key
	push_laptop()

func _install_slot_ui(slot: int) -> void:
	var storage = Sim.storage_list()
	if storage.is_empty():
		toast("Нет серверов на складе")
		return
	sel_storage_idx = clampi(sel_storage_idx, 0, storage.size() - 1)
	Sim.install_server(int(storage[sel_storage_idx].id), sel_rack, slot)

func _delete_model_ui(mid: int) -> void:
	if pending_delete_id != mid:
		pending_delete_id = mid
		pending_delete_until = Sim.game_time + 3.0
		toast("Кликни ещё раз — удалить модель")
		push_laptop()
		return
	pending_delete_id = -1
	Sim.delete_model(mid)

func _find_server_ui() -> void:
	var q = str(lap_view.state.get("rack_search")).strip_edges().to_lower()
	if q == "":
		return
	for srv in Sim.servers:
		if str(srv.get("name", "")).to_lower().contains(q):
			if int(srv.get("rack", -1)) >= 0:
				sel_rack = int(srv.rack)
				toast("Найден: %s в R-%d" % [str(srv.name), sel_rack + 1])
			else:
				toast("%s — на складе, поставь в стойку" % str(srv.name))
			push_laptop()
			return
	toast("Не найдено: " + q)
