extends Node
## Вкладки ноутбука на нативных Godot-контролах (GTML выключен).
## Единственный источник данных — автолоад Sim (core/state.gd).
## Главный UI (ui/ui.gd) перестраивает панель по сигналу Sim.changed.

signal tab_requested(tab: String)

# ---------- состояние UI ----------
var sel_rack: int = 0
var ui_ref: Node = null
var _tab: String = "home"
var _parent: Container = null
var shop_sub: String = "presets"
var rack_filter: String = "all"
var rack_search: String = ""
var branch_filter: String = "all"
var models_filter: String = "all"
var pending_delete_id: int = -1
var pending_delete_until: float = 0.0
var sel_gpu: String = "rtx4"
var sel_cpu: String = "c64"
var sel_ram: String = "r512"
var sel_nvme: String = "nv2"
var sel_cool: String = "air"
var sel_net: String = "eth25"
var sel_psu: String = "none"
var sel_cc: int = 1
var sel_fab_kind: String = "gpu"
var sel_fab_node: String = "n7"
var sel_fab_scale: String = "L"
var sel_rent: String = "aws_g6"
var sel_type: String = "chat"
var sel_dataset: String = "wiki"
var sel_arch: String = "rnn"
var sel_prec: String = "bf16"
var sel_lr: String = "std"
var sel_batch: String = "std"
var p_slider_val: float = 250.0
var t_slider_val: float = 384.0
var sel_pcase: String = "case_atx"
var sel_pmb: String = "mb_b650"
var sel_pcpu: String = "pcpu_8"
var sel_pgpu: String = "gpu_4070"
var sel_pram: String = "pram_32"
var sel_ppsu: String = "ppsu_750"
var sel_pcool: String = "pcool_air"
var sel_pnvme: String = "pnvme_2"
var sel_pgcount: int = 1
var sel_prcount: int = 2
var sel_prouter: bool = false

# живые ссылки вкладки lab: драг слайдеров обновляет только лейблы, без перестройки
var params_val_lbl: Label
var tokens_val_lbl: Label
var params_slider: HSlider
var tokens_slider: HSlider
var forecast_lbl: Label
var forecast_bar: ProgressBar
var lab_detail_lbl: Label
var lab_start_btn: Button
var tr_name_lbl: Label
var tr_bar: ProgressBar
var tr_meta_lbl: Label
var arch_detail_lbl: Label
var hyper_detail_lbl: Label
var check_labels: Dictionary = {}
var seg_groups: Dictionary = {}

# ---------- стиль ----------
const COL_AMBER := Color(1.0, 0.71, 0.33)
const COL_TEAL := Color(0.18, 0.83, 0.75)
const COL_GREEN := Color(0.64, 0.9, 0.21)
const COL_RED := Color(1.0, 0.42, 0.34)
const COL_CARD := Color(0.063, 0.075, 0.098)
const COL_BORDER := Color(0.14, 0.16, 0.2)
const COL_TEXT := Color(0.88, 0.9, 0.92)
const COL_MUTED := Color(0.62, 0.68, 0.73)

# ---------- хелперы ----------
func bind(ui_node: Node) -> void:
	ui_ref = ui_node

func _style(bg: Color, border: Color = COL_BORDER, radius: int = 8, bw: int = 1) -> StyleBoxFlat:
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

func _lbl(parent: Node, text: String, size: int = 14, col: Color = COL_TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 640
	parent.add_child(l)
	return l

func _btn(parent: Node, text: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 14)
	var n := _style(Color(0.09, 0.11, 0.14), COL_BORDER, 7, 1)
	var h := _style(Color(0.14, 0.17, 0.22), COL_AMBER, 7, 1)
	var p := _style(Color(0.25, 0.2, 0.1), COL_AMBER, 7, 1)
	var d := _style(Color(0.07, 0.08, 0.09), Color(0.16, 0.18, 0.22), 7, 1)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), COL_AMBER, 7, 2))
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.55))
	b.add_theme_color_override("font_disabled_color", Color(0.42, 0.46, 0.5))
	if primary:
		b.add_theme_stylebox_override("normal", _style(COL_AMBER, Color(1.0, 0.85, 0.55), 7, 1))
		b.add_theme_stylebox_override("hover", _style(Color(1.0, 0.78, 0.4), Color(1.0, 0.9, 0.62), 7, 1))
		b.add_theme_stylebox_override("pressed", _style(Color(0.82, 0.56, 0.2), Color(1.0, 0.78, 0.4), 7, 1))
		b.add_theme_stylebox_override("disabled", d)
		b.add_theme_color_override("font_color", Color(0.1, 0.08, 0.04))
		b.add_theme_color_override("font_hover_color", Color(0.1, 0.08, 0.04))
		b.add_theme_color_override("font_pressed_color", Color(0.1, 0.08, 0.04))
		b.add_theme_color_override("font_disabled_color", Color(0.42, 0.46, 0.5))
	parent.add_child(b)
	return b

func _opt_button(parent: Node, ob_name: String, items: Array, current: String) -> OptionButton:
	var ob := OptionButton.new()
	ob.name = ob_name
	ob.custom_minimum_size = Vector2(0, 34)
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.add_theme_stylebox_override("normal", _style(Color(0.08, 0.1, 0.13), COL_BORDER, 7, 1))
	ob.add_theme_stylebox_override("hover", _style(Color(0.13, 0.16, 0.2), COL_AMBER, 7, 1))
	ob.add_theme_stylebox_override("pressed", _style(Color(0.13, 0.16, 0.2), COL_AMBER, 7, 1))
	ob.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), COL_AMBER, 7, 2))
	ob.add_theme_color_override("font_color", COL_TEXT)
	ob.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	ob.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	ob.add_theme_color_override("arrow_color", COL_AMBER)
	var pop := ob.get_popup()
	pop.add_theme_stylebox_override("panel", _style(Color(0.08, 0.1, 0.13), COL_BORDER, 7, 1))
	pop.add_theme_color_override("font_color", COL_TEXT)
	pop.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	pop.add_theme_color_override("font_selected_color", Color(0.1, 0.08, 0.04))
	pop.add_theme_stylebox_override("hover", _style(Color(0.22, 0.26, 0.32), COL_AMBER, 5, 1))
	pop.add_theme_stylebox_override("selected", _style(COL_AMBER, COL_AMBER, 5, 1))
	for it in items:
		var key := str(it[0])
		ob.add_item(str(it[1]))
		var idx := ob.item_count - 1
		ob.set_item_metadata(idx, key)
		if bool(it[2]):
			ob.set_item_disabled(idx, true)
		if key == current:
			ob.selected = idx
	ob.item_selected.connect(_on_opt.bind(ob))
	parent.add_child(ob)
	return ob

func _on_opt(index: int, ob: OptionButton) -> void:
	var key := str(ob.get_selected_metadata())
	match ob.name:
		"ob_gpu":
			sel_gpu = key
		"ob_cpu":
			sel_cpu = key
		"ob_ram":
			sel_ram = key
		"ob_nvme":
			sel_nvme = key
		"ob_cool":
			sel_cool = key
		"ob_net":
			sel_net = key
		"ob_psu":
			sel_psu = key
		"ob_cc":
			sel_cc = int(key)
		"ob_fabkind":
			sel_fab_kind = key
		"ob_fabnode":
			sel_fab_node = key
		"ob_fabscale":
			sel_fab_scale = key
		"ob_rent":
			sel_rent = key
		"ob_pcase":
			sel_pcase = key
		"ob_pmb":
			sel_pmb = key
		"ob_pcpu":
			sel_pcpu = key
		"ob_pgpu":
			sel_pgpu = key
		"ob_pram":
			sel_pram = key
		"ob_ppsu":
			sel_ppsu = key
		"ob_pcool":
			sel_pcool = key
		"ob_pnvme":
			sel_pnvme = key
		"ob_pgcount":
			sel_pgcount = int(key)
		"ob_prcount":
			sel_prcount = int(key)
		"ob_prouter":
			sel_prouter = key == "1"
	if ob.name != "ob_rent":
		_rebuild()

func _section(parent: Node, title: String) -> void:
	var l := _lbl(parent, title, 14, COL_AMBER)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", _style(Color(0.2, 0.24, 0.3), Color(0.2, 0.24, 0.3), 0, 0))
	parent.add_child(sep)

func _card(parent: Node, title: String, desc: String, stats: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(COL_CARD, COL_BORDER, 10, 1))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	_lbl(v, title, 15, Color(0.95, 0.92, 0.85))
	if desc != "":
		_lbl(v, desc, 12, COL_MUTED, true)
	if stats != "":
		_lbl(v, stats, 12, COL_TEAL, true)
	return v

func _mini_bar(v: float, col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = clampf(v, 0.0, 100.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	var bgst := StyleBoxFlat.new()
	bgst.bg_color = Color(0.08, 0.09, 0.1)
	bgst.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bgst)
	return bar

func _quality_bar(score: float) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.min_value = 0.0
	meter.max_value = 100.0
	meter.value = score
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(0, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.35, 0.25).lerp(Color(0.5, 0.8, 0.35), clampf(score / 100.0, 0.0, 1.0))
	fill.set_corner_radius_all(3)
	var bgst := StyleBoxFlat.new()
	bgst.bg_color = Color(0.08, 0.09, 0.1)
	bgst.set_corner_radius_all(3)
	meter.add_theme_stylebox_override("fill", fill)
	meter.add_theme_stylebox_override("background", bgst)
	return meter

func _chip_row(parent: Node, items: Array, current: String, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var grp := ButtonGroup.new()
	for it in items:
		var b := _btn(row, str(it[1]), false)
		b.toggle_mode = true
		b.button_group = grp
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 36)
		b.set_pressed_no_signal(str(it[0]) == current)
		b.pressed.connect(cb.bind(str(it[0])))

func _goto(tab: String) -> void:
	tab_requested.emit(tab)

func _rebuild() -> void:
	if _parent != null and is_instance_valid(_parent):
		build_panel(_tab, _parent)

# ---------- формулы слайдеров lab ----------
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

func _builder_sel() -> Dictionary:
	return {"gpu": sel_gpu, "cpu": sel_cpu, "ram": sel_ram, "nvme": sel_nvme, "cool": sel_cool, "net": sel_net, "psu": sel_psu, "chip_count": sel_cc}

func _on_param_preset(b: float) -> void:
	p_slider_val = _slider_from_params(b)
	t_slider_val = _slider_from_tokens(Sim.optimal_tokens(b))
	if params_slider != null and is_instance_valid(params_slider):
		params_slider.value = p_slider_val
	if tokens_slider != null and is_instance_valid(tokens_slider):
		tokens_slider.value = t_slider_val
	_update_lab()

func _on_params_slider(v: float) -> void:
	p_slider_val = v
	_update_lab()

func _on_tokens_slider(v: float) -> void:
	t_slider_val = v
	_update_lab()

func _seg_row(parent: Node, items: Array, kind: String, current: String, min_h: float) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var grp := ButtonGroup.new()
	var out: Dictionary = {}
	for it in items:
		var txt := str(it[1])
		if str(it[2]) != "":
			txt += "\n" + str(it[2])
		var b := _btn(row, txt, false)
		b.custom_minimum_size = Vector2(0, min_h)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_group = grp
		b.add_theme_font_size_override("font_size", 12)
		b.disabled = bool(it[3])
		b.set_meta("locked", bool(it[3]))
		if str(it[4]) != "":
			b.tooltip_text = str(it[4])
		b.set_pressed_no_signal(str(it[0]) == current)
		b.pressed.connect(_on_seg.bind(kind, str(it[0])))
		out[str(it[0])] = b
	return out

func _on_seg(kind: String, key: String) -> void:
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
	_update_lab()

func _research_depth(key: String) -> int:
	var d := 0
	var cur := key
	var guard := 0
	while guard < 12:
		var r: Dictionary = Sim.RESEARCH.get(cur, {})
		var rq := str(r.get("req", ""))
		if rq == "":
			break
		cur = rq
		d += 1
		guard += 1
	return d

func _model_status_color(m: Dictionary) -> Color:
	if not Sim.training.is_empty() and bool(Sim.training.get("finetune", false)) and int(Sim.training.get("model_id", -999)) == int(m.get("id", -999)):
		return COL_TEAL
	if str(m.get("status", "")) == "deployed":
		return COL_GREEN
	return COL_AMBER

func _contract_rank(c: Dictionary) -> int:
	if bool(c.get("done", false)):
		return 2
	return 0 if Sim.contract_ready(c) else 1

func _on_delete_model(mid: int) -> void:
	if pending_delete_id != mid:
		pending_delete_id = mid
		pending_delete_until = Sim.game_time + 3.0
		if ui_ref != null and ui_ref.has_method("toast"):
			ui_ref.toast("Кликни ещё раз — удалить модель")
		_rebuild()
		return
	pending_delete_id = -1
	Sim.delete_model(mid)

# ---------- главный вход ----------
func build_panel(tab: String, parent: Container) -> void:
	_tab = tab
	_parent = parent
	if pending_delete_id >= 0 and Sim.game_time > pending_delete_until:
		pending_delete_id = -1
	for c in parent.get_children():
		parent.remove_child(c)
		c.queue_free()
	var a: Dictionary = Sim.agg()
	match tab:
		"home":
			_build_home(a)
		"shop":
			_build_shop(a)
		"racks":
			_build_racks()
		"lab":
			_build_lab(a)
		"models":
			_build_models()
		"research":
			_build_research()
		"orders":
			_build_orders()
		_:
			_build_home(a)

# ---------- ОБЗОР ----------
func _home_tile(parent: Node, title: String, lines: Array, btn_text: String, tab: String, big: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(COL_CARD, COL_BORDER, 12, 1))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	var ttl := _lbl(head, title, 15, COL_AMBER)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if big != "":
		_lbl(head, big, 18, Color(0.95, 0.92, 0.85))
	for ln in lines:
		_lbl(v, str(ln), 13, Color(0.78, 0.83, 0.88), true)
	if btn_text != "":
		var b := _btn(v, btn_text, false)
		b.pressed.connect(_goto.bind(tab))
	return v

func _build_home(a: Dictionary) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_parent.add_child(grid)
	var storage: Array = Sim.storage_list()
	var cl_v := _home_tile(grid, "Кластер", [
		"TFLOPS: %d" % int(float(a["tflops"])),
		"Мощность: %.1f / %.0f кВт" % [float(a["power_used"]), float(a["power_cap"])],
		("Аренда облака: +%d TF при обучении" % int(Sim.rent_tf)) if Sim.rent_tf > 0.0 else "Аренда облака: выключена",
	], "Открыть стойки", "racks", "%d TF" % int(float(a["tflops"])))
	cl_v.add_child(_mini_bar(float(a["power_used"]) / maxf(1.0, float(a["power_cap"])) * 100.0, COL_AMBER))
	var occ_total := 0
	var hot_n := 0
	for srv in Sim.servers:
		if int(srv.get("rack", -1)) >= 0:
			occ_total += 1
			if float(srv.get("temp", 25.0)) >= 78.0:
				hot_n += 1
	var rk_v := _home_tile(grid, "Стойки", [
		"Занято слотов: %d" % occ_total,
		"Горячих серверов (≥78°C): %d" % hot_n,
		"Температура зала: %.0f°C" % Sim.hall_temp(a),
	], "Карта стоек", "racks", "%d/%d" % [occ_total, Sim.slots_cap()])
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 3)
	rk_v.add_child(pips)
	for r in range(18):
		var maxt := 0.0
		var occr := 0
		for s_idx in range(6):
			var srv0: Dictionary = Sim.server_at(r, s_idx)
			if not srv0.is_empty():
				occr += 1
				maxt = maxf(maxt, float(srv0.get("temp", 25.0)))
		var cr := ColorRect.new()
		cr.color = COL_RED if maxt >= 78.0 else (COL_TEAL if occr > 0 else Color(0.25, 0.28, 0.32))
		cr.custom_minimum_size = Vector2(0, 12)
		cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pips.add_child(cr)
	var storage_lines: Array = []
	if storage.is_empty():
		storage_lines.append("Склад пуст — купи готовый или собери у верстака")
	else:
		for i in mini(4, storage.size()):
			storage_lines.append("· " + str(storage[i].get("name", "Сервер")))
		if storage.size() > 4:
			storage_lines.append("…и ещё %d" % (storage.size() - 4))
	_home_tile(grid, "Склад (%d)" % storage.size(), storage_lines, "Серверы и конструктор", "shop", str(storage.size()))
	if Sim.training.is_empty():
		_home_tile(grid, "Обучение", [
			"Кластер простаивает",
			"Конфигурация: %s · %s · %s" % [Sim.fmt_params(_params_b()), str(Sim.ARCHS[sel_arch].get("name", "?")), str(Sim.DATASETS[sel_dataset].get("name", "?"))],
		], "Настроить обучение", "lab", "—")
	else:
		var trd: Dictionary = Sim.training
		var tp := clampf(float(trd.get("done", 0.0)) / maxf(0.001, float(trd.get("work", 1.0))) * 100.0, 0.0, 100.0)
		_home_tile(grid, "Обучение идёт", [
			"%s · %.0f%%" % [str(trd.get("name", "Модель")), tp],
			"loss %.2f · точность %.1f%%" % [float(trd.get("last_loss", 2.9)), float(trd.get("hist_acc", 0.0))],
		], "Смотреть обучение", "lab", "%d%%" % int(tp))
	var n_ready := 0
	var n_dep := 0
	var inc_sum := 0.0
	for m in Sim.models:
		if str(m.get("status", "")) == "ready":
			n_ready += 1
		elif str(m.get("status", "")) == "deployed":
			n_dep += 1
			inc_sum += Sim.model_income(m)
	_home_tile(grid, "Модели", [
		"В проде: %d · доход $%.1f/сек" % [n_dep, inc_sum],
		"Готово к деплою: %d" % n_ready,
	], "Модели", "models", "$%.0f/сек" % inc_sum)
	var ready_orders := 0
	for c in Sim.contracts:
		if Sim.contract_ready(c):
			ready_orders += 1
	var next_in := int(ceil(maxf(0.0, float(Sim.next_contract_at) - Sim.game_time)))
	var ord_lines: Array = [
		"Готово к сдаче: %d" % ready_orders,
		"Активных заказов: %d" % Sim.contracts.size(),
	]
	ord_lines.append(("Следующий заказ через ~%d сек" % next_in) if Sim.contracts.size() < 6 else "Очередь заказов полна")
	_home_tile(grid, "Заказы", ord_lines, "Заказы", "orders", str(ready_orders))
	_home_tile(grid, "Наука и команда", [
		"Очки исследований: %d" % Sim.rp,
		"Изучено: %d/%d" % [Sim.research.size(), Sim.RESEARCH.size()],
		"Сотрудников: %d · зарплаты $%.2f/сек" % [Sim.workers.size(), Sim.salary_total()],
	], "Дерево исследований", "research", "%d RP" % Sim.rp)
	_home_tile(grid, "Зал", [
		"Вместимость: %d слотов" % Sim.slots_cap(),
		"Свободной мощности: %.1f кВт" % maxf(0.0, float(a["power_cap"]) - float(a["power_used"])),
		"Свободных слотов: %d" % maxi(0, Sim.slots_cap() - Sim.installed_count()),
	], "Серверы", "shop", "%.0f кВт" % maxf(0.0, float(a["power_cap"]) - float(a["power_used"])))

# ---------- СЕРВЕРЫ ----------
func _on_shop_sub(sub: String) -> void:
	shop_sub = sub
	_rebuild()

func _build_shop(a: Dictionary) -> void:
	var storage_all: Array = Sim.storage_list()
	_lbl(_parent, "Установлено: %d/%d · свободно мощности: %.1f кВт · на складе: %d" % [Sim.installed_count(), Sim.slots_cap(), maxf(0.0, float(a["power_cap"]) - float(a["power_used"])), storage_all.size()], 13, Color(0.7, 0.75, 0.8), true)
	_chip_row(_parent, [
		["presets", "Пресеты"],
		["builder", "Конструктор"],
		["chipfab", "Свои чипы"],
		["storage", "Склад (%d)" % storage_all.size()],
		["hall", "Зал"],
		["parts", "Магазин ПК"],
	], shop_sub, _on_shop_sub)
	match shop_sub:
		"builder":
			_build_shop_builder()
		"chipfab":
			_build_shop_fab()
		"storage":
			_build_shop_storage(storage_all)
		"hall":
			_build_shop_hall(a)
		"parts":
			_build_shop_parts()
		_:
			_build_shop_presets()

func _build_shop_presets() -> void:
	_lbl(_parent, "Готовые сборки уходят на склад — ставь их в стойки во вкладке «Стойки».", 12, COL_MUTED, true)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_parent.add_child(grid)
	for key in Sim.PRESETS:
		_preset_tile(grid, key)

func _preset_tile(parent: Node, key: String) -> void:
	var t: Dictionary = Sim.PRESETS[key]
	var pc: Dictionary = Sim.preset_custom(key)
	var n_in := 0
	var n_st := 0
	for srv in Sim.servers:
		if str(srv.get("type", "")) == key:
			if int(srv.get("rack", -1)) >= 0:
				n_in += 1
			else:
				n_st += 1
	var locked: bool = t.has("req") and not Sim.research.has(str(t.get("req", "")))
	var v := _card(parent, str(t.get("name", "?")), str(t.get("desc", "")), "")
	var stats := "%d TFLOPS · %.1f кВт · RAM %d ГБ" % [int(pc.get("gpu_tf", 0)), float(pc.get("power_used", 0.0)), int(pc.get("ram_gb", 0))]
	if float(pc.get("cool_bonus", 0.0)) > 0.0:
		stats += " · охлаждение +%d" % int(pc.get("cool_bonus", 0.0))
	if float(pc.get("gen_kw", 0.0)) > 0.0:
		stats += " · линия +%d кВт" % int(pc.get("gen_kw", 0.0))
	_lbl(v, stats, 12, COL_TEAL, true)
	if n_in + n_st > 0:
		_lbl(v, "в стойках %d · на складе %d" % [n_in, n_st], 11, Color(0.6, 0.65, 0.7))
	var b := _btn(v, "Закрыто" if locked else Sim.fmt_money(int(t.get("cost", 0))), not locked)
	b.custom_minimum_size = Vector2(0, 36)
	b.disabled = Sim.money < float(t.get("cost", 0)) or locked
	b.tooltip_text = str(t.get("desc", "")) + (("\n" + str(t.get("req_text", ""))) if locked else "")
	b.pressed.connect(Sim.buy_preset.bind(key))

func _build_shop_builder() -> void:
	_lbl(_parent, "Собери свою машину под задачу. Готовый сервер падает на склад.", 13, COL_MUTED, true)
	var fab_gpus: Array = []
	var fab_cpus: Array = []
	var fab_rams: Array = []
	for chip in Sim.fab_chips:
		var kind := str(chip.get("kind", ""))
		if kind == "gpu" or kind == "tpu":
			fab_gpus.append(chip)
		elif kind == "cpu":
			fab_cpus.append(chip)
		elif kind == "ram":
			fab_rams.append(chip)
	if not fab_gpus.is_empty() or not fab_cpus.is_empty() or not fab_rams.is_empty():
		_lbl(_parent, "Свои чипы (быстрый выбор):", 12, COL_AMBER)
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 4)
		_parent.add_child(crow)
		for chip in fab_gpus:
			var cb := _btn(crow, str(chip.get("name", "GPU")), false)
			cb.custom_minimum_size = Vector2(0, 32)
			cb.pressed.connect(_pick_fab_gpu.bind(int(chip.get("id", -999))))
		for chip in fab_cpus:
			var cb2 := _btn(crow, str(chip.get("name", "CPU")), false)
			cb2.custom_minimum_size = Vector2(0, 32)
			cb2.pressed.connect(_pick_fab_cpu.bind(int(chip.get("id", -999))))
		for chip in fab_rams:
			var cb3 := _btn(crow, str(chip.get("name", "RAM")), false)
			cb3.custom_minimum_size = Vector2(0, 32)
			cb3.pressed.connect(_pick_fab_ram.bind(int(chip.get("id", -999))))
	_lbl(_parent, "GPU:", 13, COL_AMBER)
	var g_items: Array = []
	for k in Sim.gpu_keys():
		var gopt: Dictionary = Sim.gpu_opt(str(k))
		g_items.append([str(k), str(gopt.get("name", "?")), gopt.has("req") and not Sim.research.has(str(gopt.get("req", "")))])
	_opt_button(_parent, "ob_gpu", g_items, sel_gpu)
	_lbl(_parent, "Чипов в сборке:", 13, COL_AMBER)
	var cc_items: Array = []
	for cn in [1, 2, 4, 8]:
		cc_items.append([str(cn), "×%d" % cn, false])
	_opt_button(_parent, "ob_cc", cc_items, str(sel_cc))
	_lbl(_parent, "CPU:", 13, COL_AMBER)
	var c_items: Array = []
	for k in Sim.cpu_keys():
		var cop: Dictionary = Sim.cpu_opt(str(k))
		c_items.append([str(k), str(cop.get("name", "?")), false])
	_opt_button(_parent, "ob_cpu", c_items, sel_cpu)
	_lbl(_parent, "RAM:", 13, COL_AMBER)
	var r_items: Array = []
	for k in Sim.ram_keys():
		var rop: Dictionary = Sim.ram_opt(str(k))
		r_items.append([str(k), str(rop.get("name", "?")), rop.has("req") and not Sim.research.has(str(rop.get("req", "")))])
	_opt_button(_parent, "ob_ram", r_items, sel_ram)
	_lbl(_parent, "NVMe:", 13, COL_AMBER)
	var n_items: Array = []
	for k in Sim.NVME_OPTS:
		var nop: Dictionary = Sim.NVME_OPTS[k]
		n_items.append([str(k), str(nop.get("name", "?")), false])
	_opt_button(_parent, "ob_nvme", n_items, sel_nvme)
	_lbl(_parent, "Охлаждение:", 13, COL_AMBER)
	var cool_items: Array = []
	for k in Sim.COOL_OPTS:
		var co: Dictionary = Sim.COOL_OPTS[k]
		cool_items.append([str(k), str(co.get("name", "?")), co.has("req") and not Sim.research.has(str(co.get("req", "")))])
	_opt_button(_parent, "ob_cool", cool_items, sel_cool)
	_lbl(_parent, "Сеть:", 13, COL_AMBER)
	var net_items: Array = []
	for k in Sim.NET_OPTS:
		var no: Dictionary = Sim.NET_OPTS[k]
		net_items.append([str(k), str(no.get("name", "?")), false])
	_opt_button(_parent, "ob_net", net_items, sel_net)
	_lbl(_parent, "Питание зала:", 13, COL_AMBER)
	var psu_items: Array = []
	for k in Sim.PSU_OPTS:
		var po: Dictionary = Sim.PSU_OPTS[k]
		psu_items.append([str(k), str(po.get("name", "?")), false])
	_opt_button(_parent, "ob_psu", psu_items, sel_psu)
	var sel := _builder_sel()
	var bc: Dictionary = Sim.builder_custom(sel)
	_lbl(_parent, "%d TFLOPS · %.1f кВт · тепло %.2f · RAM %d ГБ · NVMe %d ТБ · ядер %d" % [int(bc.get("gpu_tf", 0)), float(bc.get("power_used", 0.0)), float(bc.get("gpu_heat", 0.0)) * float(bc.get("heat_mult", 1.0)), int(bc.get("ram_gb", 0)), int(bc.get("nvme_tb", 0)), int(bc.get("cores", 0))], 13, COL_TEAL, true)
	_lbl(_parent, "Стоимость: %s" % Sim.fmt_money(int(bc.get("cost", 0))), 13, COL_TEAL)
	var locked_txt: String = Sim.builder_locked(sel)
	if locked_txt != "":
		_lbl(_parent, "Закрыто: " + locked_txt, 13, COL_RED)
	var bb := _btn(_parent, "Собрать «%s» — %s" % [Sim.builder_name(sel), Sim.fmt_money(int(bc.get("cost", 0)))], true)
	bb.custom_minimum_size = Vector2(0, 44)
	bb.disabled = Sim.money < int(bc.get("cost", 0)) or locked_txt != ""
	bb.pressed.connect(func() -> void: Sim.build_custom(sel))

func _pick_fab_gpu(fid: int) -> void:
	sel_gpu = "fab%d" % fid
	_rebuild()

func _pick_fab_cpu(fid: int) -> void:
	sel_cpu = "fab%d" % fid
	_rebuild()

func _pick_fab_ram(fid: int) -> void:
	sel_ram = "fab%d" % fid
	_rebuild()

func _build_shop_fab() -> void:
	_lbl(_parent, "Спроектируй свой чип: вид, техпроцесс и масштаб. Готовый чип сразу доступен в конструкторе серверов.", 13, COL_MUTED, true)
	_lbl(_parent, "Тип чипа:", 13, COL_AMBER)
	var fk_items: Array = []
	var fk_names := {"gpu": "GPU — ускоритель", "tpu": "TPU — тензорный", "cpu": "CPU — процессор", "ram": "RAM — память"}
	for fk in ["gpu", "tpu", "cpu", "ram"]:
		fk_items.append([fk, fk_names[fk], false])
	_opt_button(_parent, "ob_fabkind", fk_items, sel_fab_kind)
	_lbl(_parent, "Техпроцесс:", 13, COL_AMBER)
	var fn_items: Array = []
	for nk in Sim.FAB_NODES:
		var nd: Dictionary = Sim.FAB_NODES[nk]
		fn_items.append([str(nk), str(nd.get("name", "?")), nd.has("req") and not Sim.research.has(str(nd.get("req", "")))])
	_opt_button(_parent, "ob_fabnode", fn_items, sel_fab_node)
	_lbl(_parent, "Масштаб:", 13, COL_AMBER)
	var fs_items: Array = []
	for sk in Sim.FAB_SCALES:
		var sc: Dictionary = Sim.FAB_SCALES[sk]
		fs_items.append([str(sk), "Типоразмер %s — %d ядер / %d ГБ" % [sk, int(sc.get("cores", 0)), int(sc.get("mem", 0))], false])
	_opt_button(_parent, "ob_fabscale", fs_items, sel_fab_scale)
	_lbl(_parent, _fab_preview_text(), 13, COL_TEAL, true)
	var fcomp: Dictionary = Sim.fab_compute(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var fkey: String = Sim.fab_key(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var ftotal := int(fcomp.get("unit", 0)) + (0 if Sim.fab_rd.has(fkey) else int(fcomp.get("rd", 0)))
	var fbb := _btn(_parent, "Изготовить чип — %s" % Sim.fmt_money(ftotal), true)
	fbb.custom_minimum_size = Vector2(0, 44)
	fbb.disabled = Sim.money < ftotal or Sim.fab_locked(sel_fab_kind, sel_fab_node)
	fbb.pressed.connect(func() -> void: Sim.fab_build(sel_fab_kind, sel_fab_node, sel_fab_scale))
	if not Sim.fab_chips.is_empty():
		_section(_parent, "ТВОИ ЧИПЫ")
		for chip in Sim.fab_chips:
			_lbl(_parent, "%s · %s · %d TF · %.1f кВт · ядер %d · RAM %d ГБ" % [str(chip.get("name", "?")), str(chip.get("kind", "?")).to_upper(), int(chip.get("tf", 0)), float(chip.get("power", 0.0)), int(chip.get("cores", 0)), int(chip.get("gb", 0))], 12, COL_TEAL, true)

func _fab_preview_text() -> String:
	var comp: Dictionary = Sim.fab_compute(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var fkey: String = Sim.fab_key(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var total := int(comp.get("unit", 0)) + (0 if Sim.fab_rd.has(fkey) else int(comp.get("rd", 0)))
	var txt := ""
	if sel_fab_kind == "ram":
		txt = "Модуль %d ГБ · %.2f кВт" % [int(comp.get("gb", 0)), float(comp.get("power", 0.0))]
	elif sel_fab_kind == "cpu":
		txt = "%d ядер · %.0f TF (CPU) · %.2f кВт" % [int(comp.get("cores", 0)), float(comp.get("tf", 0.0)), float(comp.get("power", 0.0))]
	else:
		txt = "%.0f TFLOPS · %.2f кВт · тепло %.2f" % [float(comp.get("tf", 0.0)), float(comp.get("power", 0.0)), float(comp.get("heat", 0.0))]
	txt += "\nИзделие: %s" % Sim.fmt_money(int(comp.get("unit", 0)))
	if not Sim.fab_rd.has(fkey):
		txt += " + R&D %s и %d RP" % [Sim.fmt_money(int(comp.get("rd", 0))), Sim.fab_rd_rp(sel_fab_kind, sel_fab_node, sel_fab_scale)]
	txt += "\nИтого: %s" % Sim.fmt_money(total)
	if Sim.fab_locked(sel_fab_kind, sel_fab_node):
		var req_name := "Свои чипы" if not Sim.research.has("chip_design") else str(Sim.RESEARCH[str(Sim.FAB_NODES[sel_fab_node].get("req", ""))].get("name", "?"))
		txt += "\nЗакрыто: нужно исследование «%s»" % req_name
	return txt

func _parts_sel() -> Dictionary:
	return {"case": sel_pcase, "mb": sel_pmb, "cpu": sel_pcpu, "gpu": sel_pgpu, "ram": sel_pram, "psu": sel_ppsu, "cooler": sel_pcool, "nvme": sel_pnvme, "router": sel_prouter, "gpu_count": sel_pgcount, "ram_count": sel_prcount}

func _part_stats_line(p: Dictionary) -> String:
	var cat: String = str(p.get("cat", ""))
	match cat:
		"case":
			return "видеокарт: %d" % int(p.get("gpu_slots", 0))
		"gpu":
			return "%.0f TFLOPS · %.2f кВт · тепло %.2f" % [float(p.get("tf", 0.0)), float(p.get("power", 0.0)), float(p.get("heat", 0.0))]
		"mb":
			return "PCIe: %d · слотов RAM: %d" % [int(p.get("pcie", 0)), int(p.get("ram_slots", 0))]
		"cpu":
			return "ядер: %d · %.2f кВт" % [int(p.get("cores", 0)), float(p.get("power", 0.0))]
		"ram":
			return "%d ГБ · %.2f кВт" % [int(p.get("gb", 0)), float(p.get("power", 0.0))]
		"psu":
			return "мощность %.1f кВт" % float(p.get("kw", 0.0))
		"cooler":
			return "тепло ×%.2f · охлаждение +%d" % [float(p.get("heat_mult", 1.0)), int(p.get("cool_bonus", 0))]
		"nvme":
			return "объём %d ТБ" % int(p.get("tb", 0))
		"router":
			if p.has("net_bonus"):
				return "сеть +%d%% к обучению" % int(float(p.get("net_bonus", 0.0)) * 100.0)
			return "расходник на сборку"
	return ""

func _build_shop_parts() -> void:
	_lbl(_parent, "Интернет-магазин комплектующих: купи детали, собери ПК на столе в гараже (E у стола) и поставь готовый ПК в стойку. Без своих серверов с нуля — арендуй инстанс во вкладке «Зал».", 12, COL_MUTED, true)
	_section(_parent, "МАГАЗИН КОМПЛЕКТУЮЩИХ")
	for cat in Sim.PART_CATS:
		_lbl(_parent, str(Sim.PART_CATS[cat]).to_upper(), 13, COL_AMBER)
		for key in Sim.PARTS:
			var p: Dictionary = Sim.PARTS[key]
			if str(p.get("cat", "")) != str(cat):
				continue
			var locked: bool = p.has("req") and not Sim.research.has(str(p.get("req", "")))
			var stats: String = _part_stats_line(p)
			var owned: String = "на складе: %d" % Sim.part_stock(str(key))
			var v := _card(_parent, "%s — %s" % [str(p.get("name", "?")), owned], str(p.get("desc", "")), stats)
			var bb := _btn(v, "Нужна наука" if locked else ("Купить — %s" % Sim.fmt_money(int(p.get("cost", 0)))), not locked)
			bb.custom_minimum_size = Vector2(0, 34)
			bb.disabled = locked or Sim.money < int(p.get("cost", 0))
			bb.pressed.connect(Sim.buy_part.bind(str(key)))
	_section(_parent, "СБОРКА ПК (на столе в гараже)")
	var cats_sel: Array = [["case", "ob_pcase", sel_pcase, "Корпус:"], ["mb", "ob_pmb", sel_pmb, "Материнская плата:"], ["cpu", "ob_pcpu", sel_pcpu, "Процессор:"], ["gpu", "ob_pgpu", sel_pgpu, "Видеокарта:"], ["ram", "ob_pram", sel_pram, "Оперативная память (планка):"], ["psu", "ob_ppsu", sel_ppsu, "Блок питания:"], ["cooler", "ob_pcool", sel_pcool, "Охлаждение:"]]
	for cs in cats_sel:
		_lbl(_parent, str(cs[3]), 13, COL_AMBER)
		var items: Array = []
		for key in Sim.PARTS:
			var p2: Dictionary = Sim.PARTS[key]
			if str(p2.get("cat", "")) != str(cs[0]):
				continue
			var locked2: bool = p2.has("req") and not Sim.research.has(str(p2.get("req", "")))
			items.append([str(key), str(p2.get("name", "?")), locked2])
		_opt_button(_parent, str(cs[1]), items, str(cs[2]))
	_lbl(_parent, "Видеокарт в сборке:", 13, COL_AMBER)
	var gc_items: Array = []
	for gn in [1, 2, 4, 8]:
		gc_items.append([str(gn), "×%d" % gn, false])
	_opt_button(_parent, "ob_pgcount", gc_items, str(sel_pgcount))
	_lbl(_parent, "Планок RAM:", 13, COL_AMBER)
	var rc_items: Array = []
	for rn in [1, 2, 4, 8, 16]:
		rc_items.append([str(rn), "×%d" % rn, false])
	_opt_button(_parent, "ob_prcount", rc_items, str(sel_prcount))
	_lbl(_parent, "Накопитель NVMe:", 13, COL_AMBER)
	var nv_items: Array = [["", "Без накопителя", false]]
	for key in Sim.PARTS:
		var p3: Dictionary = Sim.PARTS[key]
		if str(p3.get("cat", "")) != "nvme":
			continue
		nv_items.append([str(key), str(p3.get("name", "?")), false])
	_opt_button(_parent, "ob_pnvme", nv_items, sel_pnvme)
	_lbl(_parent, "Роутер/свитч:", 13, COL_AMBER)
	_opt_button(_parent, "ob_prouter", [["0", "Без роутера (кабель в розетку)", false], ["1", "С роутером +8% сети", false]], "1" if sel_prouter else "0")
	var prev: Dictionary = Sim.assemble_preview(_parts_sel())
	var cust: Dictionary = prev.get("custom", {})
	var errs: Array = prev.get("errors", [])
	var prev_txt: String = "Сборка: %s\n%.0f TFLOPS · %.2f кВт (БП держит) · RAM %d ГБ · ядер %d · детали стоят %s (уже куплены) + кабель 1 шт" % [str(prev.get("name", "?")), float(cust.get("gpu_tf", 0.0)), float(cust.get("power_used", 0.0)), int(cust.get("ram_gb", 0)), int(cust.get("cores", 0)), Sim.fmt_money(int(prev.get("parts_cost", 0)))]
	_lbl(_parent, prev_txt, 13, COL_TEAL, true)
	if not errs.is_empty():
		_lbl(_parent, "Не собрать:\n" + "\n".join(PackedStringArray(errs)), 13, COL_RED, true)
	var ab := _btn(_parent, "Собрать ПК — на склад", true)
	ab.custom_minimum_size = Vector2(0, 44)
	ab.disabled = not errs.is_empty()
	ab.pressed.connect(func() -> void: Sim.assemble_pc(_parts_sel()))

func _build_shop_storage(storage_all: Array) -> void:
	if storage_all.is_empty():
		_lbl(_parent, "Склад пуст. Купи готовую сборку во вкладке «Пресеты» или собери машину в «Конструкторе».", 13, COL_MUTED, true)
	else:
		for srv in storage_all:
			var c: Dictionary = srv.get("custom", {})
			var st := "%d TFLOPS · %.1f кВт · RAM %d ГБ · ядер %d" % [int(c.get("gpu_tf", 0)), float(c.get("power_used", 0.0)), int(c.get("ram_gb", 0)), int(c.get("cores", 0))]
			var v := _card(_parent, str(srv.get("name", "Сервер")), "", st)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			v.add_child(row)
			var ib := _btn(row, "Поставить в стойку", true)
			ib.custom_minimum_size = Vector2(0, 34)
			ib.pressed.connect(Sim.install_first_free.bind(int(srv.get("id", -999))))
			var refund := int(int(c.get("cost", 600)) * 0.5)
			var sb := _btn(row, "Продать +%s" % Sim.fmt_money(refund), false)
			sb.custom_minimum_size = Vector2(0, 34)
			sb.pressed.connect(Sim.sell_server.bind(int(srv.get("id", -999))))

func _build_shop_hall(a: Dictionary) -> void:
	var stage_cost := int(Sim.STAGE_COSTS[Sim.stage]) if Sim.stage < 4 else 0
	var vstage := _card(_parent, "Помещение: %s" % Sim.STAGE_NAMES[Sim.stage], "Доступно стоек: %d · предел слотов: %d · базовая мощность: %.0f кВт." % [int(Sim.STAGE_RACKS[Sim.stage]), int(Sim.STAGE_CAPS[Sim.stage]), float(Sim.STAGE_POWER[Sim.stage])], "")
	var stage_b := _btn(vstage, "Мегацентр — потолок" if Sim.stage >= 4 else ("Расширить до «%s» — %s" % [Sim.STAGE_NAMES[Sim.stage + 1], Sim.fmt_money(stage_cost)]), Sim.stage < 4)
	stage_b.custom_minimum_size = Vector2(0, 36)
	stage_b.disabled = Sim.stage >= 4 or Sim.money < stage_cost
	stage_b.pressed.connect(Sim.stage_up)
	var lvl := int(Sim.slots_bonus)
	var cost := int(round(4000.0 * pow(1.65, float(lvl))))
	var v3 := _card(_parent, "Расширить зал · +4 слота", "Сейчас вместимость: %d серверов (стадия + бонусы). Слоты видны во вкладке «Стойки»." % Sim.slots_cap(), "")
	var b2 := _btn(v3, "Лимит слотов этой стадии" if Sim.installed_count() >= Sim.slots_cap() else ("Расширить — %s" % Sim.fmt_money(cost)), true)
	b2.custom_minimum_size = Vector2(0, 36)
	b2.disabled = Sim.money < cost or Sim.installed_count() >= Sim.slots_cap()
	b2.pressed.connect(Sim.expand_slots)
	_section(_parent, "АРЕНДА ОБЛАКА")
	_lbl(_parent, "Нет своих серверов? Арендуй инстанс у Amazon / Google Cloud / Microsoft Azure — плата только во время обучения, электричество зала не тратится, RAM инстанса идёт под модель.", 12, COL_MUTED, true)
	var rentrow := HBoxContainer.new()
	rentrow.add_theme_constant_override("separation", 6)
	_parent.add_child(rentrow)
	var r_items: Array = []
	for rk in Sim.RENT_OPTS:
		var ro: Dictionary = Sim.RENT_OPTS[rk]
		r_items.append([str(rk), "%s · %s/мин" % [str(ro.get("name", "?")), Sim.fmt_money(int(float(ro.get("rate", 0.0)) * 60.0))], false])
	_opt_button(rentrow, "ob_rent", r_items, sel_rent)
	var rent_active: bool = Sim.rent_tf > 0.0
	var rbb := _btn(rentrow, "Отменить аренду" if rent_active else "Арендовать", not rent_active)
	rbb.custom_minimum_size = Vector2(0, 34)
	rbb.pressed.connect(func() -> void: Sim.rent_toggle(sel_rent))
	if float(a["power_used"]) > 0.0 or Sim.rent_tf > 0.0:
		_lbl(_parent, "Сейчас: %d TF своих + %d TF аренды · свободно %.1f кВт" % [int(float(a["tflops"])), int(Sim.rent_tf), maxf(0.0, float(a["power_cap"]) - float(a["power_used"]))], 12, COL_TEAL, true)

# ---------- СТОЙКИ ----------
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
				var srv0: Dictionary = Sim.server_at(r, s_idx)
				if not srv0.is_empty() and float(srv0.get("oc", 0.0)) > 0.0:
					return true
			return false
	return true

func _on_pick_rack(r: int) -> void:
	sel_rack = clampi(r, 0, 17)
	_rebuild()

func _on_rack_search(le: LineEdit) -> void:
	rack_search = le.text
	var q := rack_search.strip_edges().to_lower()
	if q == "":
		return
	for srv in Sim.servers:
		if str(srv.get("name", "")).to_lower().contains(q):
			if int(srv.get("rack", -1)) >= 0:
				sel_rack = clampi(int(srv.get("rack", 0)), 0, 17)
				if ui_ref != null and ui_ref.has_method("toast"):
					ui_ref.toast("Найден: %s в R-%d" % [str(srv.get("name", "")), sel_rack + 1])
			else:
				if ui_ref != null and ui_ref.has_method("toast"):
					ui_ref.toast("%s — на складе, поставь в стойку" % str(srv.get("name", "")))
			_rebuild()
			return
	if ui_ref != null and ui_ref.has_method("toast"):
		ui_ref.toast("Не найдено: " + rack_search)

func _on_install_selected(rack: int, slot: int) -> void:
	var storage: Array = Sim.storage_list()
	if storage.is_empty():
		return
	var sidx := 0
	if ui_ref != null:
		var _sv = ui_ref.get("sel_storage_idx")
		sidx = int(_sv) if _sv != null else 0
	if sidx >= storage.size():
		sidx = storage.size() - 1
	if sidx < 0:
		return
	var srv: Dictionary = storage[sidx]
	Sim.install_server(int(srv.get("id", -999)), rack, slot)

func _build_racks() -> void:
	var a: Dictionary = Sim.agg()
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	_parent.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(460, 0)
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	_lbl(left, "Установлено %d/%d · свободно %.1f кВт" % [Sim.installed_count(), Sim.slots_cap(), maxf(0.0, float(a["power_cap"]) - float(a["power_used"]))], 13, Color(0.7, 0.75, 0.8), true)
	var storage: Array = Sim.storage_list()
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	left.add_child(srow)
	var le := LineEdit.new()
	le.text = rack_search
	le.placeholder_text = "Найти сервер по имени…"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.add_theme_stylebox_override("normal", _style(Color(0.08, 0.09, 0.11), COL_BORDER, 7, 1))
	le.add_theme_stylebox_override("focus", _style(Color(0.08, 0.09, 0.11), COL_AMBER, 7, 2))
	le.add_theme_color_override("font_color", COL_TEXT)
	le.add_theme_color_override("font_placeholder_color", Color(0.45, 0.5, 0.55))
	le.add_theme_color_override("caret_color", COL_AMBER)
	srow.add_child(le)
	var fb := _btn(srow, "Найти", false)
	fb.pressed.connect(_on_rack_search.bind(le))
	le.text_submitted.connect(func(_t: String) -> void: _on_rack_search(le))
	_chip_row(left, [
		["all", "Все"],
		["busy", "Занятые"],
		["empty", "Пустые"],
		["free", "Есть слоты"],
		["hot", "Горячие"],
		["oc", "Разгон"],
	], rack_filter, _on_rack_filter)
	var sinfo := ""
	if storage.is_empty():
		sinfo = "Склад пуст"
	else:
		var sidx := 0
		if ui_ref != null:
			var _sv = ui_ref.get("sel_storage_idx")
			sidx = int(_sv) if _sv != null else 0
		if sidx >= storage.size():
			sidx = storage.size() - 1
		if sidx >= 0:
			sinfo = "На складе выбран: %s (%d/%d) — хотбар 1–9 меняет" % [str(storage[sidx].get("name", "Сервер")), sidx + 1, storage.size()]
	_lbl(left, sinfo, 12, COL_MUTED, true)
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
			var srv0: Dictionary = Sim.server_at(r, s_idx)
			if not srv0.is_empty():
				occ += 1
				max_t = maxf(max_t, float(srv0.get("temp", 25.0)))
		if not _rack_matches(r, occ, max_t) and r != sel_rack:
			continue
		var tile_txt := "R-%d\n%d/6" % [r + 1, occ]
		if occ > 0:
			tile_txt += "\n%.0f°C" % max_t
		var tile := _btn(grid, tile_txt, r == sel_rack)
		tile.custom_minimum_size = Vector2(140, 64)
		tile.toggle_mode = true
		tile.button_pressed = r == sel_rack
		if max_t > 85.0:
			tile.add_theme_color_override("font_color", COL_RED)
			tile.add_theme_color_override("font_pressed_color", COL_RED)
		elif max_t > 70.0:
			tile.add_theme_color_override("font_color", COL_AMBER)
			tile.add_theme_color_override("font_pressed_color", COL_AMBER)
		tile.pressed.connect(_on_pick_rack.bind(r))
	_lbl(left, "● занято · серым — пусто · красный текст — перегрев", 11, Color(0.55, 0.6, 0.66), true)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	var sel_occ := 0
	var sel_maxt := 0.0
	for s_idx in range(6):
		var srv0: Dictionary = Sim.server_at(sel_rack, s_idx)
		if not srv0.is_empty():
			sel_occ += 1
			sel_maxt = maxf(sel_maxt, float(srv0.get("temp", 25.0)))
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
	p.add_theme_stylebox_override("panel", _style(COL_CARD, COL_BORDER, 10, 1))
	right.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	_lbl(v, "R-%d · занято %d/6" % [sel_rack + 1, sel_occ], 14, Color(0.95, 0.92, 0.85))
	for s_idx in range(6):
		var srv: Dictionary = Sim.server_at(sel_rack, s_idx)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		if srv.is_empty():
			var el := _lbl(row, "Слот %d — пусто" % (s_idx + 1), 13, Color(0.5, 0.55, 0.6))
			el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if storage.is_empty():
				_lbl(row, "нет на складе", 12, Color(0.5, 0.55, 0.6))
			else:
				var ib := _btn(row, "Поставить", false)
				ib.custom_minimum_size = Vector2(0, 30)
				ib.pressed.connect(_on_install_selected.bind(sel_rack, s_idx))
		else:
			var c: Dictionary = srv.get("custom", {})
			var sl := _lbl(row, "%d. %s" % [s_idx + 1, str(srv.get("name", "Сервер"))], 13, COL_TEXT)
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.tooltip_text = "TF %d · %.1f кВт · RAM %d ГБ · ядер %d · NVMe %d ТБ" % [int(c.get("gpu_tf", 0)), float(c.get("power_used", 0.0)), int(c.get("ram_gb", 0)), int(c.get("cores", 0)), int(c.get("nvme_tb", 0))]
			var tcol: Color = COL_RED if float(srv.get("temp", 25.0)) >= 85.0 else (COL_AMBER if float(srv.get("temp", 25.0)) >= 70.0 else COL_TEAL)
			_lbl(row, "%.0f°C · %d TF · %.1f кВт · OC %d%%" % [float(srv.get("temp", 25.0)), int(float(c.get("gpu_tf", 0.0)) * (1.0 + float(srv.get("oc", 0.0)))), Sim.server_power(srv), int(float(srv.get("oc", 0.0)) * 100.0)], 13, tcol)
			var ocb := _btn(row, "OC ▸", false)
			ocb.custom_minimum_size = Vector2(0, 30)
			ocb.tooltip_text = "Разгон: %d%% (клик — +10%%, после 30%% сброс)" % int(float(srv.get("oc", 0.0)) * 100.0)
			ocb.pressed.connect(Sim.oc_cycle.bind(int(srv.get("id", -999))))
			var un := _btn(row, "Снять", false)
			un.custom_minimum_size = Vector2(0, 30)
			un.pressed.connect(Sim.uninstall_server.bind(int(srv.get("id", -999))))
			var sellb := _btn(row, "Продать +%s" % Sim.fmt_money(int(int(c.get("cost", 600)) * 0.5)), false)
			sellb.custom_minimum_size = Vector2(0, 30)
			sellb.pressed.connect(Sim.sell_server.bind(int(srv.get("id", -999))))

func _on_rack_filter(key: String) -> void:
	rack_filter = key
	_rebuild()

# ---------- ОБУЧЕНИЕ ----------
func _build_lab(a: Dictionary) -> void:
	check_labels.clear()
	seg_groups.clear()
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	_parent.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(260, 0)
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	var busy: bool = not Sim.training.is_empty()
	if busy:
		var trd: Dictionary = Sim.training
		var tp := clampf(float(trd.get("done", 0.0)) / maxf(0.001, float(trd.get("work", 1.0))) * 100.0, 0.0, 100.0)
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _style(COL_CARD, COL_TEAL, 10, 2))
		right.add_child(pc)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 4)
		pc.add_child(tv)
		tr_name_lbl = _lbl(tv, "Обучение: %s" % str(trd.get("name", "Модель")), 14, Color(0.95, 0.92, 0.85))
		tr_bar = _mini_bar(tp, COL_TEAL)
		tv.add_child(tr_bar)
		tr_meta_lbl = _lbl(tv, "", 12, COL_TEAL)
		var cbtn := _btn(tv, "Отменить обучение", false)
		cbtn.custom_minimum_size = Vector2(0, 34)
		cbtn.pressed.connect(Sim.cancel_training)
	_lbl(left, "Задача:", 13, COL_AMBER)
	var t_items: Array = []
	var t_short := {"chat": "Чат-бот", "code": "Код", "image": "Картинки", "voice": "Голос", "analyst": "Аналитик"}
	for k in Sim.MODEL_TYPES:
		t_items.append([str(k), t_short.get(k, str(Sim.MODEL_TYPES[k].get("name", "?"))), "", false, str(Sim.MODEL_TYPES[k].get("name", "?"))])
	seg_groups["type"] = _seg_row(left, t_items, "type", sel_type, 36.0)
	_lbl(left, "Параметры модели (свободный выбор):", 13, COL_AMBER)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 4)
	left.add_child(prow)
	for pd in [[0.001, "1M"], [0.1, "100M"], [1.0, "1B"], [7.0, "7B"], [70.0, "70B"], [1000.0, "1T"], [100000.0, "100T"]]:
		var pb := _btn(prow, pd[1], false)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.add_theme_font_size_override("font_size", 12)
		pb.pressed.connect(_on_param_preset.bind(float(pd[0])))
	params_val_lbl = _lbl(left, "", 17, COL_AMBER)
	params_slider = HSlider.new()
	params_slider.min_value = 0
	params_slider.max_value = 1000
	params_slider.step = 1
	params_slider.value = p_slider_val
	params_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_slider.value_changed.connect(_on_params_slider)
	params_slider.add_theme_stylebox_override("slider", _style(Color(0.3, 0.33, 0.38), Color(0.3, 0.33, 0.38), 4, 0))
	params_slider.add_theme_stylebox_override("grabber_area", _style(COL_TEAL, COL_TEAL, 4, 0))
	params_slider.add_theme_stylebox_override("grabber_area_highlight", _style(COL_AMBER, COL_AMBER, 4, 0))
	left.add_child(params_slider)
	tokens_val_lbl = _lbl(left, "", 15, COL_TEAL)
	tokens_slider = HSlider.new()
	tokens_slider.min_value = 0
	tokens_slider.max_value = 1000
	tokens_slider.step = 1
	tokens_slider.value = t_slider_val
	tokens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tokens_slider.value_changed.connect(_on_tokens_slider)
	tokens_slider.add_theme_stylebox_override("slider", _style(Color(0.3, 0.33, 0.38), Color(0.3, 0.33, 0.38), 4, 0))
	tokens_slider.add_theme_stylebox_override("grabber_area", _style(COL_TEAL, COL_TEAL, 4, 0))
	tokens_slider.add_theme_stylebox_override("grabber_area_highlight", _style(COL_AMBER, COL_AMBER, 4, 0))
	left.add_child(tokens_slider)
	_lbl(left, "Точность:", 13, COL_AMBER)
	var prec_items: Array = []
	for k in Sim.PREC_OPTS:
		var po: Dictionary = Sim.PREC_OPTS[k]
		prec_items.append([str(k), str(po.get("name", "?")), "%.1f байт/парам" % float(po.get("bytes", 2.0)), false, ""])
	seg_groups["prec"] = _seg_row(left, prec_items, "prec", sel_prec, 40.0)
	_lbl(left, "Датасет:", 13, COL_AMBER)
	var d_items: Array = []
	var d_short := {"web": "Веб-скрейп", "wiki": "Курируемый", "synth": "Синтетика"}
	for k in Sim.DATASETS:
		var dd: Dictionary = Sim.DATASETS[k]
		var dcost := Sim.dataset_cost(_params_b(), _tokens_b(), str(k))
		d_items.append([str(k), d_short.get(k, str(dd.get("name", "?"))), "качество %d%% · %s" % [int(float(dd.get("q", 0.0)) * 100.0), Sim.fmt_money(dcost)], false, str(dd.get("name", "?"))])
	seg_groups["data"] = _seg_row(left, d_items, "data", sel_dataset, 44.0)
	_lbl(left, "Архитектура:", 13, COL_AMBER)
	var a_short := {"rnn": "Gen1 MLP", "transformer": "Gen2 Transf.", "moe": "Gen3 MoE", "diffusion": "Gen4 Diff.", "agi": "Gen5 AGI"}
	var a_items: Array = []
	for k in Sim.ARCHS:
		var ad: Dictionary = Sim.ARCHS[k]
		var alocked: bool = str(ad.get("req", "")) != "" and not Sim.research.has(str(ad.get("req", "")))
		var atooltip := ""
		if alocked:
			atooltip = "Нужно исследование: " + str(Sim.RESEARCH[str(ad.get("req", ""))].get("name", "?"))
		a_items.append([str(k), a_short.get(k, str(ad.get("name", "?"))), "×%.2f · ×%.1f" % [float(ad.get("quality", 1.0)), float(ad.get("work", 1.0))], alocked, atooltip])
	seg_groups["arch"] = _seg_row(left, a_items, "arch", sel_arch, 44.0)
	arch_detail_lbl = _lbl(left, "", 12, COL_TEAL, true)
	_lbl(left, "LR / Батч:", 13, COL_AMBER)
	var lr_items: Array = []
	for k in Sim.LR_OPTS:
		lr_items.append([str(k), str(Sim.LR_OPTS[k].get("name", "?")), "", false, ""])
	seg_groups["lr"] = _seg_row(left, lr_items, "lr", sel_lr, 34.0)
	var b_items: Array = []
	for k in Sim.BATCH_OPTS:
		b_items.append([str(k), str(Sim.BATCH_OPTS[k].get("name", "?")), "", false, ""])
	seg_groups["batch"] = _seg_row(left, b_items, "batch", sel_batch, 34.0)
	hyper_detail_lbl = _lbl(left, "", 12, COL_TEAL, true)
	if not busy:
		_lbl(right, "ПРОГНОЗ КАЧЕСТВА", 12, Color(0.55, 0.6, 0.66))
		forecast_lbl = _lbl(right, "≈—", 22, COL_AMBER)
		forecast_bar = _quality_bar(50.0)
		right.add_child(forecast_bar)
		_lbl(right, "ПРОВЕРКИ", 12, Color(0.55, 0.6, 0.66))
		for ck in ["money", "tf", "ram", "arch"]:
			check_labels[ck] = _lbl(right, "", 12, COL_TEAL, true)
			(check_labels[ck] as Label).custom_minimum_size.x = 240
		lab_detail_lbl = _lbl(right, "", 12, COL_MUTED, true)
		lab_detail_lbl.custom_minimum_size.x = 240
		lab_start_btn = _btn(right, "", true)
		lab_start_btn.custom_minimum_size = Vector2(0, 44)
		lab_start_btn.pressed.connect(func() -> void: Sim.start_training(_lab_cfg()))
	_update_lab()

func _update_lab() -> void:
	var a: Dictionary = Sim.agg()
	var cfg: Dictionary = _lab_cfg()
	var archd: Dictionary = Sim.ARCHS[sel_arch]
	var bcost := Sim.build_cost(float(cfg.params_b), float(cfg.tokens_b), str(cfg.dataset))
	var work := Sim.model_work(float(cfg.params_b), float(cfg.tokens_b), sel_arch)
	var spd := Sim.train_speed(a) * Sim.speed_mult_cfg(cfg)
	var secs := work / spd if spd > 0.0 else -1.0
	var sec_str := "нет TFLOPS!" if secs < 0.0 else ("~%d сек" % int(ceil(secs)))
	var ram_need := Sim.model_ram_gb(float(cfg.params_b), sel_prec)
	var ram_ok := float(a["ram"]) >= ram_need
	var arch_locked: bool = str(archd.get("req", "")) != "" and not Sim.research.has(str(archd.get("req", "")))
	var busy: bool = not Sim.training.is_empty()
	var avail_tf := float(a["tflops"]) + Sim.rent_tf
	var sel_map := {"type": sel_type, "data": sel_dataset, "arch": sel_arch, "prec": sel_prec, "lr": sel_lr, "batch": sel_batch}
	for gname in seg_groups:
		var gdict: Dictionary = seg_groups[gname]
		for kk in gdict:
			var btn: Button = gdict[kk]
			if is_instance_valid(btn):
				btn.set_pressed_no_signal(str(kk) == str(sel_map.get(gname, "")))
				btn.disabled = busy or bool(btn.get_meta("locked", false))
	if params_val_lbl != null and is_instance_valid(params_val_lbl):
		params_val_lbl.text = "%s параметров" % Sim.fmt_params(_params_b())
		params_val_lbl.add_theme_color_override("font_color", COL_AMBER if not busy else COL_MUTED)
	if tokens_val_lbl != null and is_instance_valid(tokens_val_lbl):
		tokens_val_lbl.text = "%s (оптимум Хинчиллы: %s)" % [Sim.fmt_tokens(_tokens_b()), Sim.fmt_tokens(Sim.optimal_tokens(_params_b()))]
	if params_slider != null and is_instance_valid(params_slider):
		params_slider.editable = not busy
	if tokens_slider != null and is_instance_valid(tokens_slider):
		tokens_slider.editable = not busy
	if arch_detail_lbl != null and is_instance_valid(arch_detail_lbl):
		arch_detail_lbl.text = "%s: работа ×%.1f · качество ×%.2f · доход ×%.1f%s" % [str(archd.get("name", "?")), float(archd.get("work", 1.0)), float(archd.get("quality", 1.0)), float(archd.get("income", 1.0)), " · закрыто" if arch_locked else ""]
	if hyper_detail_lbl != null and is_instance_valid(hyper_detail_lbl):
		hyper_detail_lbl.text = "LR: %+d%% скорость, %+d%% качество · Батч: %+d%% скорость, %+d%% качество · Точность %s: %+d%% скорость" % [int((float(Sim.LR_OPTS[sel_lr].get("speed", 1.0)) - 1.0) * 100.0), int((float(Sim.LR_OPTS[sel_lr].get("q", 1.0)) - 1.0) * 100.0), int((float(Sim.BATCH_OPTS[sel_batch].get("speed", 1.0)) - 1.0) * 100.0), int((float(Sim.BATCH_OPTS[sel_batch].get("q", 1.0)) - 1.0) * 100.0), str(Sim.PREC_OPTS[sel_prec].get("name", "?")), int((float(Sim.PREC_OPTS[sel_prec].get("speed", 1.0)) - 1.0) * 100.0)]
	var fc := Sim.forecast_score(cfg, a)
	if forecast_lbl != null and is_instance_valid(forecast_lbl):
		forecast_lbl.text = "≈%.0f%%" % fc
	if forecast_bar != null and is_instance_valid(forecast_bar):
		forecast_bar.value = fc
	var checks := {
		"money": [Sim.money >= bcost, ("✓ Хватает денег: " + Sim.fmt_money(bcost)) if Sim.money >= bcost else ("✗ Нужно " + Sim.fmt_money(bcost))],
		"tf": [avail_tf > 0.0, ("✓ Вычисления: %d TFLOPS" % int(avail_tf)) if avail_tf > 0.0 else "✗ Нет TFLOPS — поставь GPU или арендуй"],
		"ram": [ram_ok, ("✓ RAM хватает: %.0f/%.0f ГБ" % [float(a["ram"]), ram_need]) if ram_ok else ("✗ Не хватает RAM: нужно %.0f ГБ, есть %.0f" % [ram_need, float(a["ram"])])],
		"arch": [not arch_locked, "✓ Архитектура открыта" if not arch_locked else ("✗ Нужна наука: " + str(Sim.RESEARCH[str(archd.get("req", ""))].get("name", "?")))],
	}
	for ck in check_labels:
		var cl: Label = check_labels[ck]
		if is_instance_valid(cl) and checks.has(ck):
			cl.text = str(checks[ck][1])
			cl.add_theme_color_override("font_color", COL_GREEN if bool(checks[ck][0]) else COL_RED)
	if lab_detail_lbl != null and is_instance_valid(lab_detail_lbl):
		lab_detail_lbl.text = "Работа: %d ед. · скорость %.1f/сек\nВремя: %s · цена: %s\nRAM: %.0f / %.0f ГБ" % [int(work), spd, sec_str, Sim.fmt_money(bcost), float(a["ram"]), ram_need]
	if lab_start_btn != null and is_instance_valid(lab_start_btn):
		lab_start_btn.disabled = busy or Sim.money < bcost or avail_tf <= 0.0 or not ram_ok or arch_locked
		lab_start_btn.text = "Обучение уже идёт…" if busy else ("Обучить модель за %s" % Sim.fmt_money(bcost))
	if busy:
		var trd: Dictionary = Sim.training
		var tp := clampf(float(trd.get("done", 0.0)) / maxf(0.001, float(trd.get("work", 1.0))) * 100.0, 0.0, 100.0)
		if tr_name_lbl != null and is_instance_valid(tr_name_lbl):
			tr_name_lbl.text = "Обучение: %s" % str(trd.get("name", "Модель"))
		if tr_bar != null and is_instance_valid(tr_bar):
			tr_bar.value = tp
		if tr_meta_lbl != null and is_instance_valid(tr_meta_lbl):
			tr_meta_lbl.text = "%.0f%% · loss %.2f · точность %.1f%% · прошло %d сек" % [tp, float(trd.get("last_loss", 2.9)), float(trd.get("hist_acc", 0.0)), int(trd.get("elapsed", 0.0))]

# ---------- МОДЕЛИ ----------
func _build_models() -> void:
	var n_dep := 0
	var n_ready := 0
	var income_sum := 0.0
	for m in Sim.models:
		if str(m.get("status", "")) == "deployed":
			n_dep += 1
			income_sum += Sim.model_income(m)
		elif str(m.get("status", "")) == "ready":
			n_ready += 1
	_lbl(_parent, "Моделей: %d · в проде: %d · готово: %d · доход $%.1f/сек" % [Sim.models.size(), n_dep, n_ready, income_sum], 14, COL_AMBER, true)
	_chip_row(_parent, [
		["all", "Все"],
		["ready", "Готово"],
		["deployed", "В проде"],
	], models_filter, _on_models_filter)
	if Sim.models.is_empty():
		_lbl(_parent, "Моделей пока нет. Обучи первую во вкладке «Обучение» — хоть 1M параметров на старте.", 14, Color(0.65, 0.7, 0.75), true)
		var go := _btn(_parent, "В обучение", true)
		go.custom_minimum_size = Vector2(0, 40)
		go.pressed.connect(_goto.bind("lab"))
		return
	var shown := 0
	for m in Sim.models:
		if models_filter == "ready" and str(m.get("status", "")) != "ready":
			continue
		if models_filter == "deployed" and str(m.get("status", "")) != "deployed":
			continue
		shown += 1
		_model_row(m)
	if shown == 0:
		_lbl(_parent, "По этому фильтру пусто.", 13, COL_MUTED, true)

func _on_models_filter(key: String) -> void:
	models_filter = key
	_rebuild()

func _model_row(m: Dictionary) -> void:
	var st_col := _model_status_color(m)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(COL_CARD, st_col, 10, 2))
	_parent.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 2)
	row.add_child(mid)
	var finetuning_me: bool = st_col == COL_TEAL
	var status_txt := "Дообучение…" if finetuning_me else ("В ПРОДЕ" if str(m.get("status", "")) == "deployed" else "ГОТОВА")
	_lbl(mid, "%s — %s" % [str(m.get("name", "Модель")), str(Sim.MODEL_TYPES[str(m.get("type", "chat"))].get("name", "?"))], 14, Color(0.95, 0.92, 0.85))
	_lbl(mid, "%s · %s · %s · %s" % [Sim.fmt_params(float(m.get("params_b", 0.1))), str(Sim.ARCHS.get(str(m.get("arch", "transformer")), Sim.ARCHS["transformer"]).get("name", "?")), str(m.get("precision", "bf16")).to_upper(), status_txt], 12, COL_MUTED)
	if str(m.get("status", "")) == "deployed":
		_lbl(mid, "$%.1f/сек · пользователей: %d · заработано %s" % [Sim.model_income(m), int(m.get("users", 0)), Sim.fmt_money(int(m.get("earned", 0)))], 12, COL_GREEN)
	elif str(m.get("status", "")) == "ready":
		_lbl(mid, "Потенциал после деплоя: $%.1f/сек" % Sim.model_income(m), 12, COL_TEAL)
	mid.add_child(_quality_bar(float(m.get("score", 0.0))))
	var sc := _lbl(row, "%.1f%%" % float(m.get("score", 0.0)), 16, COL_GREEN if float(m.get("score", 0.0)) >= 75.0 else (COL_AMBER if float(m.get("score", 0.0)) >= 55.0 else COL_RED))
	sc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var acts := VBoxContainer.new()
	acts.add_theme_constant_override("separation", 4)
	row.add_child(acts)
	if str(m.get("status", "")) == "ready" and not finetuning_me:
		var dep := _btn(acts, "Деплой", true)
		dep.custom_minimum_size = Vector2(120, 30)
		dep.pressed.connect(Sim.deploy_model.bind(int(m.get("id", -999))))
	elif str(m.get("status", "")) == "deployed" and not finetuning_me:
		var badge := _lbl(acts, "● В ПРОДЕ", 13, COL_GREEN)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 4)
	acts.add_child(arow)
	var ft_cost := int(pow(maxf(float(m.get("params_b", 0.1)), 0.0001), 0.85) * 2600.0 * 0.25) + 400
	var ftb := _btn(arow, "Дообучить %s" % Sim.fmt_money(ft_cost), false)
	ftb.custom_minimum_size = Vector2(0, 30)
	ftb.disabled = finetuning_me or not Sim.training.is_empty() or Sim.money < ft_cost
	ftb.pressed.connect(Sim.finetune_model.bind(int(m.get("id", -999))))
	var sell := _btn(arow, "Продать %s" % Sim.fmt_money(Sim.sell_price(m)), false)
	sell.custom_minimum_size = Vector2(0, 30)
	sell.disabled = finetuning_me
	sell.pressed.connect(Sim.sell_model.bind(int(m.get("id", -999))))
	var is_pending := pending_delete_id == int(m.get("id", -999))
	var del_btn := _btn(arow, "Точно?" if is_pending else "Удалить", is_pending)
	del_btn.custom_minimum_size = Vector2(72, 30)
	del_btn.tooltip_text = "Удалить модель (двухклик)"
	del_btn.pressed.connect(_on_delete_model.bind(int(m.get("id", -999))))

# ---------- НАУКА И КОМАНДА ----------
func _build_research() -> void:
	_lbl(_parent, "Очки исследований: %d (обученные модели, заказы, события)" % Sim.rp, 13, COL_AMBER, true)
	var chips: Array = [["all", "Все ветки"]]
	for bk in Sim.BRANCHES:
		chips.append([bk, str(Sim.BRANCHES[bk])])
	_chip_row(_parent, chips, branch_filter, _on_research_branch)
	for branch in Sim.BRANCHES:
		if branch_filter != "all" and branch != branch_filter:
			continue
		_section(_parent, str(Sim.BRANCHES[branch]))
		for key in Sim.RESEARCH:
			var r: Dictionary = Sim.RESEARCH[key]
			if str(r.get("branch", "")) != branch:
				continue
			var req := str(r.get("req", ""))
			var req_ok: bool = req == "" or Sim.research.has(req)
			var owned: bool = Sim.research.has(key)
			var depth := _research_depth(key)
			var indent := ""
			for di in depth:
				indent += "    "
			var desc := str(r.get("desc", ""))
			if not req_ok:
				desc += "\nТребуется: " + str(Sim.RESEARCH[req].get("name", "?"))
			var stats := "изучено" if owned else ("доступно" if req_ok else "заблокировано")
			var v := _card(_parent, indent + str(r.get("name", "?")), desc, stats)
			var b := _btn(v, "Изучено" if owned else ("Изучить — %d очк." % int(r.get("cost", 0))), req_ok and not owned)
			b.custom_minimum_size = Vector2(0, 32)
			b.disabled = owned or not req_ok or Sim.rp < int(r.get("cost", 0))
			b.pressed.connect(Sim.buy_research.bind(key))
	_section(_parent, "КОМАНДА · зарплаты $%.2f/сек" % Sim.salary_total())
	for role in Sim.WORKER_ROLES:
		var rd: Dictionary = Sim.WORKER_ROLES[role]
		var cnt := Sim.role_count(role)
		var lv := Sim.role_levels(role)
		var v2 := _card(_parent, "%s — в штате %d (сумма уровней %d)" % [str(rd.get("name", "?")), cnt, lv], str(rd.get("desc", "")), "найм: %s" % Sim.fmt_money(Sim.hire_cost(role)))
		var hb := _btn(v2, "Нанять · %s" % Sim.fmt_money(Sim.hire_cost(role)), true)
		hb.custom_minimum_size = Vector2(0, 34)
		hb.disabled = Sim.money < Sim.hire_cost(role)
		hb.pressed.connect(Sim.hire.bind(role))
	if not Sim.workers.is_empty():
		_section(_parent, "СОТРУДНИКИ")
		var role_order := ["ml", "devops", "data", "sales"]
		var ws: Array = Sim.workers.duplicate()
		ws.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
			var rx: int = role_order.find(str(x.get("role", "")))
			var ry: int = role_order.find(str(y.get("role", "")))
			if rx != ry:
				return rx < ry
			return int(x.get("level", 1)) > int(y.get("level", 1)))
		for w in ws:
			var role_name: String = str(Sim.WORKER_ROLES[str(w.get("role", ""))].get("name", "?"))
			var need := 3 * int(w.get("level", 1))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			_parent.add_child(row)
			var wl := _lbl(row, "%s · Lv%d · опыт %d/%d · $%.2f/сек" % [role_name, int(w.get("level", 1)), int(w.get("xp", 0)), need], 12, COL_TEXT)
			wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var xp_val := clampf(float(w.get("xp", 0)) / maxf(1.0, float(need)) * 100.0, 0.0, 100.0) if int(w.get("level", 1)) < 5 else 100.0
			var xp_bar := _mini_bar(xp_val, COL_TEAL)
			xp_bar.custom_minimum_size = Vector2(110, 10)
			row.add_child(xp_bar)
			var fb := _btn(row, "✕", false)
			fb.custom_minimum_size = Vector2(34, 30)
			fb.tooltip_text = "Уволить"
			fb.pressed.connect(Sim.fire.bind(int(w.get("id", -999))))

func _on_research_branch(key: String) -> void:
	branch_filter = key
	_rebuild()

# ---------- ЗАКАЗЫ ----------
func _build_orders() -> void:
	var ready_n := 0
	var ready_sum := 0
	for c in Sim.contracts:
		if Sim.contract_ready(c):
			ready_n += 1
			ready_sum += int(c.get("reward", 0))
	var next_in := int(ceil(maxf(0.0, float(Sim.next_contract_at) - Sim.game_time)))
	var head_txt := "Готово к сдаче: %d · доступно %s" % [ready_n, Sim.fmt_money(ready_sum)]
	head_txt += " · очередь полна" if Sim.contracts.size() >= 6 else (" · следующий заказ ~%d сек" % next_in)
	_lbl(_parent, head_txt, 14, COL_AMBER, true)
	if Sim.contracts.is_empty():
		_lbl(_parent, "Заказов пока нет. Первый придёт через ~25 секунд после старта игры.", 14, Color(0.65, 0.7, 0.75), true)
		var go := _btn(_parent, "В обучение", true)
		go.custom_minimum_size = Vector2(0, 40)
		go.pressed.connect(_goto.bind("lab"))
		return
	var sorted_c: Array = Sim.contracts.duplicate()
	sorted_c.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var rx := _contract_rank(x)
		var ry := _contract_rank(y)
		if rx != ry:
			return rx < ry
		var bx: Dictionary = Sim.contract_best(x)
		var by: Dictionary = Sim.contract_best(y)
		var dx := float(x.get("min_score", 0)) - (float(bx.get("score", 0.0)) if not bx.is_empty() else 0.0)
		var dy := float(y.get("min_score", 0)) - (float(by.get("score", 0.0)) if not by.is_empty() else 0.0)
		if absf(dx - dy) > 0.01:
			return dx < dy
		return int(x.get("reward", 0)) > int(y.get("reward", 0)))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_parent.add_child(grid)
	for c in sorted_c:
		var done: bool = bool(c.get("done", false))
		var ready: bool = Sim.contract_ready(c)
		var best: Dictionary = Sim.contract_best(c)
		var border_c: Color = Color(0.3, 0.35, 0.4) if done else (COL_GREEN if ready else Color(0.3, 0.34, 0.4))
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _style(COL_CARD, border_c, 12, 2))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		p.add_child(v)
		var hrow := HBoxContainer.new()
		v.add_child(hrow)
		var cl := _lbl(hrow, str(c.get("client", "Клиент")), 14, Color(0.95, 0.92, 0.85))
		cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lbl(hrow, "+%s" % Sim.fmt_money(int(c.get("reward", 0))), 15, COL_AMBER)
		_lbl(v, "%s · ≥%s · награда +2 RP" % [str(Sim.MODEL_TYPES[str(c.get("type", "chat"))].get("name", "?")), Sim.fmt_params(float(c.get("params_b", 0.1)))], 12, COL_MUTED, true)
		if best.is_empty():
			_lbl(v, "Нет модели этого типа · надо ≥%d%%" % int(c.get("min_score", 0)), 12, COL_RED, true)
			v.add_child(_quality_bar(0.0))
		else:
			var pct := clampf(float(best.get("score", 0.0)) / maxf(1.0, float(c.get("min_score", 1))) * 100.0, 0.0, 100.0)
			v.add_child(_quality_bar(pct))
			var diff := float(best.get("score", 0.0)) - float(c.get("min_score", 0))
			var btxt := "Лучшая «%s» %.0f%% / надо ≥%d%% · %s" % [str(best.get("name", "?")), float(best.get("score", 0.0)), int(c.get("min_score", 0)), ("+%d ✓" % int(diff)) if diff >= 0.0 else ("%d" % int(diff))]
			_lbl(v, btxt, 12, COL_GREEN if diff >= 0.0 else COL_RED, true)
		var cb := _btn(v, "Выполнено ✓" if done else (("Сдать · +%s" % Sim.fmt_money(int(c.get("reward", 0)))) if ready else ("Нет модели · надо %d%%" % int(c.get("min_score", 0)))), ready)
		cb.disabled = done or not ready
		cb.custom_minimum_size = Vector2(0, 36)
		cb.pressed.connect(Sim.claim_contract.bind(int(c.get("id", -999))))
