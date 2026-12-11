extends CanvasLayer
## Весь GUI: HUD (чипы ресурсов, док, хотбар, лог), окно ноутбука с вкладками.
## Раскладка — фиксированные зоны на весь экран, без контейнерного хаоса.

const COL_AMBER := Color(0.91, 0.64, 0.24)
const COL_TEAL := Color(0.44, 0.83, 0.75)
const COL_GREEN := Color(0.62, 0.77, 0.42)
const COL_RED := Color(0.95, 0.42, 0.32)
const TITLES := {"home": "ОБЗОР — всё сразу", "shop": "СЕРВЕРЫ — покупка, конструктор, свои чипы", "racks": "СТОЙКИ — установка и разгон", "lab": "ОБУЧЕНИЕ — собери свою нейронку", "models": "МОДЕЛИ — деплой, продажа, дообучение", "research": "НАУКА — дерево исследований и команда", "orders": "ЗАКАЗЫ КЛИЕНТОВ"}

class Chart:
	extends Control
	var pts: Array = []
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

# ---------- состояние UI ----------
var main_ref: Node
var _bound := false
var window_open := false
var sel_tab := "home"
var sel_rack := 0
var sel_storage := 0
var shop_sub := "presets"
var research_branch_f := "all"
var models_filter := "all"
var pending_delete_id := -1
var pending_delete_until := 0.0
var rack_filter := "all"
var rack_search := ""
var sel_gpu := "rtx4"
var sel_cpu := "c64"
var sel_ram := "r512"
var sel_nvme := "nv2"
var sel_cool := "air"
var sel_net := "eth25"
var sel_psu := "none"
var sel_chip_count := 1
var sel_fab_kind := "gpu"
var sel_fab_node := "n7"
var sel_fab_scale := "L"
var sel_rent_key := "r500"
var sel_type := "chat"
var sel_dataset := "wiki"
var sel_arch := "rnn"
var sel_prec := "bf16"
var sel_lr := "std"
var sel_batch := "std"
var params_slider_val := 500.0
var tokens_slider_val := 500.0

var gui_theme: Theme
var _icon_cache := {}
var lbl_money: Label
var lbl_tf: Label
var lbl_power: Label
var lbl_temp: Label
var lbl_income: Label
var lbl_rp: Label
var lbl_tier: Label
var tier_fill: ProgressBar
var train_status_lbl: Label
var train_bar: ProgressBar
var train_metrics_lbl: Label
var prompt_lbl: Label
var toast_lbl: Label
var toast_until := 0.0
var log_rt: RichTextLabel
var logs: Array = []
var panel_root: PanelContainer
var backdrop: ColorRect
var panel_box: VBoxContainer
var panel_scroll: ScrollContainer
var lbl_panel_title: Label
var lab_bar: PanelContainer
var lab_est_lbl: Label
var lab_start_btn: Button
var models_bar: PanelContainer
var models_summary_lbl: Label
var dock_btns := {}
var models_filter_btns := {}
var hotbar_box: HBoxContainer
var chart: Chart
var seg_groups := {}
var forecast_lbl: Label
var forecast_bar: ProgressBar
var lab_detail_lbl: Label
var check_labels := {}
var arch_detail_lbl: Label
var hyper_detail_lbl: Label
var params_val_lbl: Label
var tokens_val_lbl: Label
var params_slider: HSlider
var tokens_slider: HSlider
var tick_acc := 0.0
var soft_counter := 0

# ---------- хелперы ----------
func _icon(nm: String) -> Texture2D:
	if _icon_cache.has(nm):
		return _icon_cache[nm] as Texture2D
	var tex := load("res://assets/icons/%s.png" % nm) as Texture2D
	_icon_cache[nm] = tex
	return tex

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

func _lbl(parent: Node, text: String, size := 14, col := Color(0.85, 0.88, 0.9), wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 640.0
	parent.add_child(l)
	return l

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
	p.add_theme_stylebox_override("panel", _style(Color(0.13, 0.14, 0.16, 0.95), Color(0.3, 0.33, 0.38), 10, 1))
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

func _section(parent: Node, title: String) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := _lbl(h, title, 14, COL_AMBER)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sep := HSeparator.new()
	parent.add_child(sep)

func _card(parent: Node, title: String, desc: String, stats: String, icon_name := "") -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.15, 0.17, 0.19), Color(0.32, 0.36, 0.42), 10, 1))
	parent.add_child(p)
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

# ---------- каркас ----------
func _ready() -> void:
	gui_theme = _make_theme()
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# верхняя панель
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_stylebox_override("panel", _style(Color(0.07, 0.08, 0.09, 0.92), COL_AMBER, 0, 2))
	top.theme = gui_theme
	root.add_child(top)
	var tv := VBoxContainer.new()
	top.add_child(tv)
	var title_row := HBoxContainer.new()
	tv.add_child(title_row)
	var title_lbl := _lbl(title_row, "CreateAI 3D", 22, Color(0.95, 0.9, 0.8))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	# левый нижний блок: обучение + журнал
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.offset_left = 10
	bottom.offset_top = -205
	bottom.offset_right = 470
	bottom.offset_bottom = -10
	bottom.add_theme_stylebox_override("panel", _style(Color(0.07, 0.08, 0.09, 0.88), Color(0.3, 0.34, 0.4), 10, 1))
	bottom.theme = gui_theme
	root.add_child(bottom)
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
	train_metrics_lbl = _lbl(bv, "loss — · accuracy —", 13, COL_TEAL)
	log_rt = RichTextLabel.new()
	log_rt.bbcode_enabled = true
	log_rt.custom_minimum_size = Vector2(0, 82)
	log_rt.scroll_active = true
	log_rt.add_theme_font_size_override("normal_font_size", 12)
	log_rt.add_theme_color_override("default_color", Color(0.8, 0.83, 0.85))
	bv.add_child(log_rt)
	# подсказка действия по центру
	prompt_lbl = _lbl(root, "", 17, COL_AMBER)
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.offset_left = -320
	prompt_lbl.offset_right = 320
	prompt_lbl.offset_top = 120
	prompt_lbl.offset_bottom = 150
	prompt_lbl.visible = false
	# тост
	toast_lbl = _lbl(root, "", 16, Color(1.0, 0.85, 0.55))
	toast_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.offset_top = 122
	toast_lbl.offset_bottom = 156
	toast_lbl.add_theme_stylebox_override("normal", _style(Color(0.1, 0.09, 0.07, 0.88), COL_AMBER))
	toast_lbl.visible = false
	# подсказка управления
	var hint_lbl := _lbl(root, "WASD — движение · мышь — обзор · Shift — бег · E — поставить/снять сервер · R — стойка · 1-9 — выбор со склада · H — окно ноутбука", 13, Color(0.7, 0.74, 0.78))
	hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.offset_bottom = -92
	hint_lbl.offset_top = -118
	_build_window(root)
	_build_dock(root)
	_build_hotbar(root)

func _build_window(root: Control) -> void:
	backdrop = ColorRect.new()
	backdrop.color = Color(0.02, 0.02, 0.03, 0.58)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.visible = false
	backdrop.gui_input.connect(_on_backdrop_input)
	root.add_child(backdrop)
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
	panel_root.add_theme_stylebox_override("panel", win_style)
	panel_root.theme = gui_theme
	panel_root.visible = false
	root.add_child(panel_root)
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
	lbl_panel_title = _lbl(hdr, "ОБЗОР", 16, COL_AMBER)
	lbl_panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close_b2 := _btn(hdr, "", false, "close")
	close_b2.custom_minimum_size = Vector2(40, 36)
	close_b2.tooltip_text = "Закрыть (H)"
	close_b2.pressed.connect(close_gui)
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
	lab_bar.add_theme_stylebox_override("panel", _style(Color(0.09, 0.1, 0.12, 0.98), COL_AMBER, 10, 1))
	lab_bar.visible = false
	pv.add_child(lab_bar)
	var lhb := HBoxContainer.new()
	lhb.add_theme_constant_override("separation", 10)
	lab_bar.add_child(lhb)
	lab_est_lbl = _lbl(lhb, "", 13, COL_TEAL)
	lab_est_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab_start_btn = _btn(lhb, "Обучить модель", true, "play")
	lab_start_btn.custom_minimum_size = Vector2(248, 48)
	lab_start_btn.pressed.connect(_on_start_from_ui)
	models_bar = PanelContainer.new()
	models_bar.add_theme_stylebox_override("panel", _style(Color(0.09, 0.1, 0.12, 0.98), COL_AMBER, 10, 1))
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
	save_b.pressed.connect(func() -> void: Game.save(); toast("Сохранено"))
	var reset_b := _btn(foot, "Сбросить игру", false, "trash")
	reset_b.pressed.connect(_on_reset)
	var hide_b := _btn(foot, "Скрыть окно (H)")
	hide_b.pressed.connect(close_gui)

func _build_dock(root: Control) -> void:
	var dock := PanelContainer.new()
	dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock.offset_left = -410
	dock.offset_right = 410
	dock.offset_top = -78
	dock.offset_bottom = -10
	dock.add_theme_stylebox_override("panel", _style(Color(0.08, 0.09, 0.11, 0.94), COL_AMBER, 14, 2))
	dock.theme = gui_theme
	root.add_child(dock)
	var dock_row := HBoxContainer.new()
	dock_row.add_theme_constant_override("separation", 6)
	dock.add_child(dock_row)
	var tab_defs := [["home", "Обзор", "layers"], ["shop", "Серверы", "server"], ["racks", "Стойки", "rack"], ["lab", "Обучен.", "brain"], ["models", "Модели", "box"], ["research", "Наука", "flask"], ["orders", "Заказы", "cart"]]
	for d in tab_defs:
		var b := _btn(dock_row, d[1], false, d[2])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(104, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(_on_tab.bind(d[0]))
		b.mouse_entered.connect(_dock_hover.bind(b, true))
		b.mouse_exited.connect(_dock_hover.bind(b, false))
		dock_btns[d[0]] = b

func _build_hotbar(root: Control) -> void:
	var hb := PanelContainer.new()
	hb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hb.offset_left = -386
	hb.offset_right = -12
	hb.offset_top = -196
	hb.offset_bottom = -92
	hb.add_theme_stylebox_override("panel", _style(Color(0.08, 0.09, 0.11, 0.92), Color(0.3, 0.34, 0.4), 12, 1))
	hb.theme = gui_theme
	root.add_child(hb)
	var hbv := VBoxContainer.new()
	hbv.add_theme_constant_override("separation", 4)
	hb.add_child(hbv)
	_lbl(hbv, "СКЛАД · выбор клавишами 1-9", 11, Color(0.6, 0.65, 0.7))
	hotbar_box = HBoxContainer.new()
	hotbar_box.add_theme_constant_override("separation", 4)
	hbv.add_child(hotbar_box)

# ---------- публичный интерфейс для main ----------
func bind(m: Node) -> void:
	main_ref = m
	if _bound:
		return
	_bound = true
	Game.sig_changed.connect(refresh_all)
	Game.sig_log.connect(push_log)

func is_open() -> bool:
	return window_open

func open_gui(tab := "", rack := -1) -> void:
	if tab != "":
		sel_tab = tab
	if rack >= 0:
		sel_rack = rack
	window_open = true
	panel_root.visible = true
	backdrop.visible = true
	panel_root.pivot_offset = panel_root.size * 0.5
	backdrop.modulate.a = 0.0
	panel_root.modulate.a = 0.0
	panel_root.scale = Vector2(0.92, 0.92)
	var tw := create_tween()
	tw.set_parallel(true)
	var seated_now: bool = main_ref != null and bool(main_ref.get("seat_active"))
	tw.tween_property(backdrop, "modulate:a", 0.45 if seated_now else 1.0, 0.18)
	tw.tween_property(panel_root, "modulate:a", 1.0, 0.18)
	tw.tween_property(panel_root, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_rebuild_panel()

func close_gui() -> void:
	if not window_open:
		return
	window_open = false
	panel_root.pivot_offset = panel_root.size * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(backdrop, "modulate:a", 0.0, 0.15)
	tw.tween_property(panel_root, "modulate:a", 0.0, 0.15)
	tw.tween_property(panel_root, "scale", Vector2(0.94, 0.94), 0.15)
	tw.chain().tween_callback(_on_window_hidden)
	if main_ref and main_ref.has_method("unseat"):
		main_ref.unseat()
	if main_ref and str(main_ref.get("mode")) == "walk":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_window_hidden() -> void:
	panel_root.visible = false
	backdrop.visible = false

func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_gui()

func _dock_hover(b: Button, on: bool) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(1.08, 1.08) if on else Vector2.ONE, 0.12)

func set_prompt(t: String) -> void:
	prompt_lbl.text = t
	prompt_lbl.visible = t != ""

func toast(msg: String) -> void:
	toast_lbl.text = msg
	toast_lbl.modulate.a = 1.0
	toast_lbl.visible = true
	toast_until = Game.game_time + 3.0

func push_log(msg: String, color := "") -> void:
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

func refresh_all() -> void:
	refresh_top()
	refresh_hotbar()
	if window_open:
		_rebuild_panel()

func refresh_top() -> void:
	if lbl_money == null:
		return
	var a := Game.agg()
	lbl_money.text = Game.fmt_money(int(Game.money))
	lbl_tf.text = "%d TFLOPS" % int(a.tflops)
	lbl_tf.add_theme_color_override("font_color", COL_TEAL)
	lbl_power.text = "%.1f / %.0f кВт" % [float(a.power_used), float(a.power_cap)]
	lbl_power.add_theme_color_override("font_color", COL_RED if float(a.power_used) > float(a.power_cap) - 2.0 else Color(0.85, 0.88, 0.9))
	var ht := Game.hall_temp(a)
	lbl_temp.text = "зал %.0f°C" % ht
	lbl_temp.add_theme_color_override("font_color", COL_RED if ht > 90.0 else Color(0.85, 0.88, 0.9))
	var income := 0.0
	for m in Game.models:
		if m.status == "deployed":
			income += Game.model_income(m)
	lbl_income.text = "+$%.1f/сек" % income
	lbl_income.add_theme_color_override("font_color", COL_GREEN)
	lbl_rp.text = "%d очк. исслед." % Game.rp
	lbl_rp.add_theme_color_override("font_color", COL_AMBER)
	if sel_tab == "lab":
		_sync_chart()
	var ti := Game.tier_info()
	var cur: Dictionary = ti.cur
	var nxt = ti.next
	lbl_tier.text = "%s · состояние %s" % [str(cur.name), Game.fmt_money(int(float(ti.worth)))]
	if nxt:
		lbl_tier.text += " → след.: %s (%s)" % [str(nxt.name), Game.fmt_money(int(float(nxt.at) - float(ti.worth)))]
		tier_fill.value = clampf((float(ti.worth) - float(cur.at)) / maxf(1.0, float(nxt.at) - float(cur.at)) * 100.0, 2.0, 100.0)
	else:
		tier_fill.value = 100.0
	_update_train_panel(a)

func _update_train_panel(a: Dictionary) -> void:
	if train_status_lbl == null:
		return
	if Game.training.is_empty():
		train_status_lbl.text = "кластер простаивает" if int(a.gpu) > 0 or float(a.tflops) > 0.0 else "нет GPU — купи или арендуй"
		train_bar.value = 0
		train_metrics_lbl.text = "loss — · accuracy — · скорость %.1f ед./сек (%d TFLOPS)" % [Game.train_speed(a), int(a.tflops)]
	else:
		var tr: Dictionary = Game.training
		var p := clampf(float(tr.done) / float(tr.work), 0.0, 1.0)
		train_bar.value = p * 100.0
		var spd := Game.train_speed(a) * float(tr.get("speed_mult", 1.0))
		var eta := int(maxf(0.0, float(tr.work) - float(tr.done)) / maxf(0.01, spd))
		train_status_lbl.text = "%s · %s · ~%d сек" % [str(tr.name), fmt_params(float(tr.params_b)), eta]
		train_metrics_lbl.text = "loss %.3f · accuracy %.1f%% · токены %s" % [float(tr.get("last_loss", 2.9)), float(tr.get("hist_acc", 0.0)), fmt_params(float(tr.tokens_b))]

func refresh_hotbar() -> void:
	if hotbar_box == null:
		return
	for c in hotbar_box.get_children():
		hotbar_box.remove_child(c)
		c.queue_free()
	var st := Game.storage_list()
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
	var st := Game.storage_list()
	if i >= 0 and i < st.size():
		toast("Выбран: " + str(st[i].name))
	refresh_hotbar()

func _on_reset() -> void:
	Game._reset_fresh()
	Game.save()
	if main_ref and main_ref.has_method("_sync_slots"):
		main_ref._sync_slots()
	push_log("Новая игра: гараж, $12 000, две стартовые стойки. Удачи, оператор.", "#ffcf87")
	refresh_all()
	toast("Игра сброшена")

func _on_tab(tab: String) -> void:
	sel_tab = tab
	if window_open:
		_rebuild_panel()
	else:
		open_gui(tab, -1)

func _on_models_filter(key: String) -> void:
	models_filter = key
	if sel_tab == "models":
		_rebuild_panel()

func _process(delta: float) -> void:
	tick_acc += delta
	if tick_acc >= 0.1:
		tick_acc = 0.0
		refresh_top()
		if pending_delete_id >= 0 and Game.game_time > pending_delete_until:
			pending_delete_id = -1
	if toast_lbl and toast_lbl.visible:
		var left := toast_until - Game.game_time
		if left <= 0.0:
			toast_lbl.modulate.a = maxf(0.0, toast_lbl.modulate.a - delta * 1.8)
			if toast_lbl.modulate.a <= 0.0:
				toast_lbl.visible = false
	if window_open and sel_tab in ["models", "orders", "home"]:
		soft_counter += 1
		if soft_counter % 10 == 0 and (panel_scroll == null or panel_scroll.scroll_vertical <= 2):
			_rebuild_panel()

# ---------- перестройка содержимого окна ----------
func _rebuild_panel() -> void:
	for k in dock_btns:
		var db: Button = dock_btns[k]
		if is_instance_valid(db):
			db.set_pressed_no_signal(k == sel_tab)
	if lbl_panel_title:
		var titles := {"home": "ОБЗОР — всё сразу", "shop": "СЕРВЕРЫ — покупка, конструктор, свои чипы", "racks": "СТОЙКИ — установка и разгон", "lab": "ОБУЧЕНИЕ — собери свою нейронку", "models": "МОДЕЛИ — деплой, продажа, дообучение", "research": "НАУКА — дерево исследований и команда", "orders": "ЗАКАЗЫ КЛИЕНТОВ"}
		lbl_panel_title.text = titles.get(sel_tab, "")
	for c in panel_box.get_children():
		panel_box.remove_child(c)
		c.queue_free()
	chart = null
	seg_groups.clear()
	check_labels.clear()
	if lab_bar:
		lab_bar.visible = sel_tab == "lab"
	if models_bar:
		models_bar.visible = sel_tab == "models"
	var a := Game.agg()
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
	_sync_chart()

func fmt_params(b: float) -> String:
	if b < 1.0:
		return "%dM" % int(round(b * 1000.0))
	if b < 1000.0:
		return ("%dB" % int(round(b))) if absf(b - roundf(b)) < 0.01 else ("%.1fB" % b)
	var t := b / 1000.0
	return ("%dT" % int(round(t))) if absf(t - roundf(t)) < 0.01 else ("%.1fT" % t)

func fmt_tokens(b: float) -> String:
	if b < 1.0:
		return "%dM токенов" % int(round(b * 1000.0))
	if b < 1000.0:
		return ("%dB токенов" % int(round(b))) if absf(b - roundf(b)) < 0.05 else ("%.1fB токенов" % b)
	var t := b / 1000.0
	return ("%dT токенов" % int(round(t))) if absf(t - roundf(t)) < 0.05 else ("%.1fT токенов" % t)

# ---------- общие помощники панелей ----------
func _opt_button(parent: Node, ob_name: String, items: Array, current: String) -> OptionButton:
	var ob := OptionButton.new()
	ob.name = ob_name
	for it in items:
		ob.add_item(str(it[1]))
		var idx := ob.item_count - 1
		ob.set_item_metadata(idx, str(it[0]))
		if bool(it[2]):
			ob.set_item_disabled(idx, true)
		if str(it[0]) == current:
			ob.selected = idx
	ob.item_selected.connect(_on_opt.bind(ob))
	parent.add_child(ob)
	return ob

func _on_opt(ob: OptionButton) -> void:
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
		"ob_chipcount":
			sel_chip_count = int(key)
		"ob_fabkind":
			sel_fab_kind = key
		"ob_fabnode":
			sel_fab_node = key
		"ob_fabscale":
			sel_fab_scale = key
		"ob_rent":
			sel_rent_key = key
		"ob_rackfilter":
			rack_filter = key
	_rebuild_panel()

func _builder_sel() -> Dictionary:
	return {"gpu": sel_gpu, "cpu": sel_cpu, "ram": sel_ram, "nvme": sel_nvme, "cool": sel_cool, "net": sel_net, "psu": sel_psu, "chip_count": sel_chip_count}

func _tag_icon(tag: String) -> String:
	return {"gpu": "chip", "data": "cpu", "store": "db", "cool": "snow", "power": "bolt", "net": "net", "cpu": "server"}.get(tag, "server")

# ---------- Обзор ----------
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
	var storage := Game.storage_list()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	panel_box.add_child(grid)
	var cl_v := _home_tile(grid, "Кластер", ["TFLOPS: %d" % int(a.tflops), "Мощность: %.1f / %.0f кВт" % [float(a.power_used), float(a.power_cap)], ("Аренда облака: +%d TF при обучении" % int(Game.rent_tf)) if Game.rent_tf > 0.0 else "Аренда облака: выключена"], "Открыть стойки", "racks", "chip", "%d TF" % int(a.tflops))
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
	for srv in Game.servers:
		if int(srv.get("rack", -1)) >= 0:
			occ_total += 1
			if float(srv.temp) >= 78.0:
				hot_n += 1
	var rk_v := _home_tile(grid, "Стойки", ["Занято слотов: %d" % occ_total, "Горячих серверов (≥78°C): %d" % hot_n, "Температура зала: %.0f°C" % Game.hall_temp(a)], "Карта стоек", "racks", "rack", "%d/%d" % [occ_total, Game.slots_cap()])
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 3)
	rk_v.add_child(pips)
	for r in range(18):
		var occr := 0
		var maxt := 0.0
		for s_idx in range(6):
			var srv0 := Game.server_at(r, s_idx)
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
	if Game.training.is_empty():
		_home_tile(grid, "Обучение", ["Кластер простаивает", "Конфигурация: %s · %s · %s" % [fmt_params(_params_b()), Game.ARCHS[sel_arch].name, Game.DATASETS[sel_dataset].name]], "Настроить обучение", "lab", "brain", "—")
	else:
		var trd: Dictionary = Game.training
		var tp := clampf(float(trd.done) / float(trd.work) * 100.0, 0.0, 100.0)
		_home_tile(grid, "Обучение идёт", ["%s · %.0f%%" % [str(trd.name), tp], "loss %.2f · точность %.1f%%" % [float(trd.get("last_loss", 2.9)), float(trd.get("hist_acc", 0.0))]], "Смотреть обучение", "lab", "brain", "%d%%" % int(tp))
	var n_ready := 0
	var n_dep := 0
	var inc_sum := 0.0
	for m in Game.models:
		if m.status == "ready":
			n_ready += 1
		elif m.status == "deployed":
			n_dep += 1
			inc_sum += Game.model_income(m)
	_home_tile(grid, "Модели", ["В проде: %d · доход $%.1f/сек" % [n_dep, inc_sum], "Готово к деплою: %d" % n_ready], "Модели", "models", "layers", "$%.0f/сек" % inc_sum)
	var ready_orders := 0
	for c in Game.contracts:
		if Game.contract_ready(c):
			ready_orders += 1
	var next_in := int(ceil(maxf(0.0, float(Game.next_contract_at) - Game.game_time)))
	_home_tile(grid, "Заказы", ["Готово к сдаче: %d" % ready_orders, "Активных заказов: %d" % Game.contracts.size(), ("Следующий заказ через ~%d сек" % next_in) if Game.contracts.size() < 6 else "Очередь заказов полна"], "Заказы", "orders", "cart", str(ready_orders))
	var owned_res := Game.research.size()
	_home_tile(grid, "Наука и команда", ["Очки исследований: %d" % Game.rp, "Изучено: %d/%d" % [owned_res, Game.RESEARCH.size()], "Сотрудников: %d · зарплаты $%.2f/сек" % [Game.workers.size(), Game.salary_total()]], "Дерево исследований", "research", "flask", str(Game.rp) + " RP")
	_home_tile(grid, "Зал", ["Вместимость: %d слотов" % Game.slots_cap(), "Свободной мощности: %.1f кВт" % maxf(0.0, float(a.power_cap) - float(a.power_used)), "Свободных слотов: %d" % maxi(0, Game.slots_cap() - Game.installed_count())], "Серверы", "shop", "bolt", "%.0f кВт" % maxf(0.0, float(a.power_cap) - float(a.power_used)))

# ---------- Серверы ----------
func _on_shop_sub(sub: String) -> void:
	shop_sub = sub
	_rebuild_panel()

func _preset_tile(parent: Node, key: String) -> void:
	var t: Dictionary = Game.PRESETS[key]
	var pc := Game._preset_custom(key)
	var n_in := 0
	var n_st := 0
	for srv in Game.servers:
		if str(srv.get("type", "")) == key:
			if int(srv.get("rack", -1)) >= 0:
				n_in += 1
			else:
				n_st += 1
	var locked: bool = t.has("req") and not Game.research.has(t.req)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.15, 0.17, 0.19), Color(0.32, 0.36, 0.42), 10, 1))
	parent.add_child(p)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var head2 := HBoxContainer.new()
	head2.add_theme_constant_override("separation", 8)
	v.add_child(head2)
	var tr := TextureRect.new()
	var itex := _icon(_tag_icon(str(pc.get("tag", "cpu"))))
	if itex:
		tr.texture = itex
		tr.custom_minimum_size = Vector2(36, 36)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head2.add_child(tr)
	var ttl := _lbl(head2, str(t.name), 14, Color(0.95, 0.92, 0.85))
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stats := "%d TFLOPS · %.1f кВт · RAM %d ГБ" % [int(pc.gpu_tf), float(pc.power_used), int(pc.ram_gb)]
	if float(pc.cool_bonus) > 0.0:
		stats += " · охлаждение +%d" % int(pc.cool_bonus)
	if float(pc.gen_kw) > 0.0:
		stats += " · линия +%d кВт" % int(pc.gen_kw)
	_lbl(v, stats, 12, COL_TEAL)
	if n_in + n_st > 0:
		_lbl(v, "в стойках %d · на складе %d" % [n_in, n_st], 11, Color(0.6, 0.65, 0.7))
	var b := _btn(v, "Закрыто" if locked else Game.fmt_money(int(t.cost)), not locked, "cart")
	b.disabled = Game.money < float(t.cost) or locked
	b.tooltip_text = str(t.desc) + ("\n" + str(t.req_text) if locked else "")
	b.pressed.connect(Game.buy_preset.bind(key))

func _panel_shop(a: Dictionary) -> void:
	var storage_all := Game.storage_list()
	_lbl(panel_box, "Установлено: %d/%d · свободно мощности: %.1f кВт · на складе: %d" % [Game.installed_count(), Game.slots_cap(), maxf(0.0, float(a.power_cap) - float(a.power_used)), storage_all.size()], 13, Color(0.7, 0.75, 0.8), true)
	var subrow := HBoxContainer.new()
	subrow.add_theme_constant_override("separation", 6)
	panel_box.add_child(subrow)
	var sgrp := ButtonGroup.new()
	for sd in [["presets", "Пресеты", "rack"], ["builder", "Конструктор", "wrench"], ["chipfab", "Свои чипы", "chip"], ["storage", "Склад (%d)" % storage_all.size(), "box"], ["hall", "Зал", "layers"]]:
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
			var g_items: Array = []
			for k in Game.gpu_keys():
				var gopt := Game.gpu_opt(str(k))
				g_items.append([str(k), str(gopt.name), gopt.has("req") and not Game.research.has(str(gopt.req))])
			_opt_button(panel_box, "ob_gpu", g_items, sel_gpu).custom_minimum_size = Vector2(0, 40)
			_lbl(panel_box, "Своих чипов в сборке:", 13, COL_AMBER)
			var cc_items: Array = []
			for cn in [1, 2, 4, 8]:
				cc_items.append([str(cn), "×%d" % cn, false])
			_opt_button(panel_box, "ob_chipcount", cc_items, str(sel_chip_count)).custom_minimum_size = Vector2(0, 36)
			_lbl(panel_box, "CPU:", 13, COL_AMBER)
			var c_items: Array = []
			for k in Game.cpu_keys():
				c_items.append([str(k), str(Game.cpu_opt(str(k)).name), false])
			_opt_button(panel_box, "ob_cpu", c_items, sel_cpu).custom_minimum_size = Vector2(0, 40)
			_lbl(panel_box, "RAM:", 13, COL_AMBER)
			var r_items: Array = []
			for k in Game.ram_keys():
				var ropt2 := Game.ram_opt(str(k))
				r_items.append([str(k), str(ropt2.name), ropt2.has("req") and not Game.research.has(str(ropt2.req))])
			_opt_button(panel_box, "ob_ram", r_items, sel_ram).custom_minimum_size = Vector2(0, 40)
			_lbl(panel_box, "NVMe:", 13, COL_AMBER)
			var n_items: Array = []
			for k in Game.NVME_OPTS:
				n_items.append([str(k), str(Game.NVME_OPTS[k].name), false])
			_opt_button(panel_box, "ob_nvme", n_items, sel_nvme).custom_minimum_size = Vector2(0, 40)
			_lbl(panel_box, "Охлаждение:", 13, COL_AMBER)
			var cool_items: Array = []
			for k in Game.COOL_OPTS:
				var co: Dictionary = Game.COOL_OPTS[k]
				cool_items.append([str(k), str(co.name), co.has("req") and not Game.research.has(str(co.req))])
			_opt_button(panel_box, "ob_cool", cool_items, sel_cool).custom_minimum_size = Vector2(0, 40)
			_lbl(panel_box, "Сеть:", 13, COL_AMBER)
			var net_items: Array = []
			for k in Game.NET_OPTS:
				net_items.append([str(k), str(Game.NET_OPTS[k].name), false])
			_opt_button(panel_box, "ob_net", net_items, sel_net).custom_minimum_size = Vector2(0, 40)
			_lbl(panel_box, "Питание зала:", 13, COL_AMBER)
			var psu_items: Array = []
			for k in Game.PSU_OPTS:
				psu_items.append([str(k), str(Game.PSU_OPTS[k].name), false])
			_opt_button(panel_box, "ob_psu", psu_items, sel_psu).custom_minimum_size = Vector2(0, 40)
			var sel := _builder_sel()
			var bc := Game.builder_custom(sel)
			_lbl(panel_box, "%d TFLOPS · %.1f кВт · тепло %.2f · RAM %d ГБ · NVMe %d ТБ · ядер %d" % [int(bc.gpu_tf), float(bc.power_used), float(bc.gpu_heat) * float(bc.heat_mult), int(bc.ram_gb), int(bc.nvme_tb), int(bc.cores)], 13, COL_TEAL, true)
			_lbl(panel_box, "Стоимость: %s" % Game.fmt_money(int(bc.cost)), 13, COL_TEAL)
			var locked_txt := Game.builder_locked(sel)
			if locked_txt != "":
				_lbl(panel_box, "Закрыто: " + locked_txt, 13, COL_RED)
			var bb := _btn(panel_box, "Собрать «%s» — %s" % [Game.builder_name(sel), Game.fmt_money(int(bc.cost))], true, "wrench")
			bb.custom_minimum_size = Vector2(0, 48)
			bb.disabled = Game.money < int(bc.cost) or locked_txt != ""
			bb.pressed.connect(func() -> void: Game.build_custom(sel))
		"chipfab":
			_lbl(panel_box, "Спроектируй свой чип: вид, техпроцесс и масштаб. Готовый чип сразу доступен в конструкторе серверов.", 13, Color(0.62, 0.68, 0.73), true)
			_lbl(panel_box, "Тип чипа:", 13, COL_AMBER)
			var fk_items: Array = []
			for fk in ["gpu", "tpu", "cpu", "ram"]:
				fk_items.append([fk, {"gpu": "GPU — ускоритель", "tpu": "TPU — тензорный", "cpu": "CPU — процессор", "ram": "RAM — память"}[fk], false])
			_opt_button(panel_box, "ob_fabkind", fk_items, sel_fab_kind).custom_minimum_size = Vector2(0, 40)
			_lbl(panel_box, "Техпроцесс:", 13, COL_AMBER)
			var fn_items: Array = []
			for nk in Game.FAB_NODES:
				var nd: Dictionary = Game.FAB_NODES[nk]
				fn_items.append([str(nk), str(nd.name), nd.has("req") and not Game.research.has(str(nd.req))])
			_opt_button(panel_box, "ob_fabnode", fn_items, sel_fab_node).custom_minimum_size = Vector2(0, 40)
			_lbl(panel_box, "Масштаб:", 13, COL_AMBER)
			var fs_items: Array = []
			for sk in Game.FAB_SCALES:
				fs_items.append([str(sk), "Типоразмер %s — %d ядер / %d ГБ" % [sk, int(Game.FAB_SCALES[sk].cores), int(Game.FAB_SCALES[sk].mem)], false])
			_opt_button(panel_box, "ob_fabscale", fs_items, sel_fab_scale).custom_minimum_size = Vector2(0, 40)
			_lbl(panel_box, _fab_preview_text(), 13, COL_TEAL, true)
			var fcomp := Game.fab_compute(sel_fab_kind, sel_fab_node, sel_fab_scale)
			var fkey2 := Game.fab_key(sel_fab_kind, sel_fab_node, sel_fab_scale)
			var ftotal := int(fcomp.unit) + (0 if Game.fab_rd.has(fkey2) else int(fcomp.rd))
			var fbb := _btn(panel_box, "Изготовить чип — %s" % Game.fmt_money(ftotal), true, "chip")
			fbb.custom_minimum_size = Vector2(0, 48)
			fbb.disabled = Game.money < ftotal or Game.fab_locked(sel_fab_kind, sel_fab_node)
			fbb.pressed.connect(func() -> void: Game.fab_build(sel_fab_kind, sel_fab_node, sel_fab_scale))
			if not Game.fab_chips.is_empty():
				_section(panel_box, "ТВОИ ЧИПЫ")
				for chip in Game.fab_chips:
					_lbl(panel_box, "%s · %s · %d TF · %.1f кВт" % [str(chip.name), str(chip.kind), int(chip.tf), float(chip.power)], 12.5, COL_TEAL, true)
		"storage":
			if storage_all.is_empty():
				_lbl(panel_box, "Склад пуст. Купи готовую сборку во вкладке «Пресеты» или собери машину в «Конструкторе».", 13, Color(0.62, 0.68, 0.73), true)
			else:
				for srv in storage_all:
					var c: Dictionary = srv.get("custom", {})
					var st := "%d TFLOPS · %.1f кВт · RAM %d ГБ · ядер %d" % [int(c.get("gpu_tf", 0)), float(c.get("power_used", 0.0)), int(c.get("ram_gb", 0)), int(c.get("cores", 0))]
					var v2 := _card(panel_box, str(srv.name), "", st, _tag_icon(str(c.get("tag", "cpu"))))
					var row := HBoxContainer.new()
					v2.add_child(row)
					var ib := _btn(row, "Поставить в стойку", true, "rack")
					ib.pressed.connect(Game.install_first_free.bind(int(srv.id)))
					var refund := int(int(c.get("cost", 600)) * 0.5)
					var sb2 := _btn(row, "Продать +%s" % Game.fmt_money(refund), false, "coin")
					sb2.pressed.connect(Game.sell_server.bind(int(srv.id)))
		"hall":
			var stage_cost := int(Game.STAGE_COSTS[Game.stage]) if Game.stage < 4 else 0
			var vstage := _card(panel_box, "Помещение: %s" % Game.STAGE_NAMES[Game.stage], "Доступно стоек: %d · предел слотов: %d · базовая мощность: %.0f кВт." % [int(Game.STAGE_RACKS[Game.stage]), int(Game.STAGE_CAPS[Game.stage]), float(Game.STAGE_POWER[Game.stage])], "", "layers")
			var stage_b := _btn(vstage, "Мегацентр — потолок" if Game.stage >= 4 else ("Расширить до «%s» — %s" % [Game.STAGE_NAMES[Game.stage + 1], Game.fmt_money(stage_cost)]), Game.stage < 4, "layers")
			stage_b.disabled = Game.stage >= 4 or Game.money < stage_cost
			stage_b.pressed.connect(Game.stage_up)
			var lvl := int(Game.slots_bonus)
			var cost := int(round(4000.0 * pow(1.65, float(lvl))))
			var v3 := _card(panel_box, "Расширить зал · +4 слота", "Сейчас вместимость: %d серверов (стадия + бонусы). Слоты видны во вкладке «Стойки»." % Game.slots_cap(), "", "layers")
			var b2 := _btn(v3, "Расширить — %s" % Game.fmt_money(cost), true, "layers")
			b2.disabled = Game.money < cost or Game.installed_count() >= Game.slots_cap()
			b2.text = "Лимит слотов этой стадии" if Game.installed_count() >= Game.slots_cap() else ("Расширить — %s" % Game.fmt_money(cost))
			b2.pressed.connect(Game.expand_slots)
		_:
			_section(panel_box, "АРЕНДА ОБЛАКА")
			_lbl(panel_box, "Нет своих серверов? Арендуй мощности у провайдера — плата только во время обучения, электричество зала не тратится, RAM облако не даёт.", 12.5, Color(0.62, 0.68, 0.73), true)
			var rentrow := HBoxContainer.new()
			rentrow.add_theme_constant_override("separation", 6)
			panel_box.add_child(rentrow)
			var r_items: Array = []
			for rk in Game.RENT_OPTS:
				r_items.append([str(rk), "%s · %s/мин" % [str(Game.RENT_OPTS[rk].name), Game.fmt_money(int(float(Game.RENT_OPTS[rk].rate) * 60.0))], false])
			_opt_button(rentrow, "ob_rent", r_items, sel_rent_key).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rent_active: bool = Game.rent_tf > 0.0
			var rbb := _btn(rentrow, "Отменить аренду" if rent_active else "Арендовать", not rent_active, "cpu")
			rbb.pressed.connect(func() -> void: Game.rent_toggle(sel_rent_key))
			_section(panel_box, "ГОТОВЫЕ СБОРКИ (на склад)")
			var pkeys: Array = Game.PRESETS.keys()
			for pi in range(0, pkeys.size(), 2):
				var prow := HBoxContainer.new()
				prow.add_theme_constant_override("separation", 8)
				panel_box.add_child(prow)
				for pj in range(pi, mini(pi + 2, pkeys.size())):
					_preset_tile(prow, str(pkeys[pj]))

func _fab_preview_text() -> String:
	var comp := Game.fab_compute(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var fkey := Game.fab_key(sel_fab_kind, sel_fab_node, sel_fab_scale)
	var total := int(comp.unit) + (0 if Game.fab_rd.has(fkey) else int(comp.rd))
	var txt := ""
	if sel_fab_kind == "ram":
		txt = "Модуль %d ГБ · %.2f кВт" % [int(comp.gb), float(comp.power)]
	elif sel_fab_kind == "cpu":
		txt = "%d ядер · %.0f TF (CPU) · %.2f кВт" % [int(comp.cores), float(comp.tf), float(comp.power)]
	else:
		txt = "%.0f TFLOPS · %.2f кВт · тепло %.2f" % [float(comp.tf), float(comp.power), float(comp.heat)]
	txt += "\nИзделие: %s" % Game.fmt_money(int(comp.unit))
	if not Game.fab_rd.has(fkey):
		var rd_rp := 2 + int(ceil(float(int(Game.FAB_SCALES[sel_fab_scale].cores)) / 64.0)) + int(ceil(float(int(Game.FAB_SCALES[sel_fab_scale].mem)) / 64.0))
		txt += " + R&D %s и %d RP" % [Game.fmt_money(int(comp.rd)), rd_rp]
	txt += "\nИтого: %s" % Game.fmt_money(total)
	if Game.fab_locked(sel_fab_kind, sel_fab_node):
		var req_name := "Свои чипы" if not Game.research.has("chip_design") else str(Game.RESEARCH[str(Game.FAB_NODES[sel_fab_node].req)].name)
		txt += "\nЗакрыто: нужно исследование «%s»" % req_name
	return txt

# ---------- Стойки ----------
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
				var srv0 := Game.server_at(r, s_idx)
				if not srv0.is_empty() and float(srv0.get("oc", 0.0)) > 0.0:
					return true
			return false
	return true

func _on_pick_rack(r: int) -> void:
	sel_rack = clampi(r, 0, 17)
	_rebuild_panel()

func _on_rack_search(le: LineEdit) -> void:
	rack_search = le.text
	var q := rack_search.strip_edges().to_lower()
	if q == "":
		return
	for srv in Game.servers:
		if str(srv.get("name", "")).to_lower().contains(q):
			if int(srv.get("rack", -1)) >= 0:
				sel_rack = int(srv.rack)
				toast("Найден: %s в R-%d" % [str(srv.name), sel_rack + 1])
			else:
				toast("%s — на складе, поставь в стойку" % str(srv.name))
			_rebuild_panel()
			return
	toast("Не найдено: " + rack_search)

func _on_install_slot_ui(rack: int, slot: int, ob: OptionButton) -> void:
	var sid := int(ob.get_selected_metadata())
	if Game.install_server(sid, rack, slot):
		sel_rack = rack

func _panel_racks() -> void:
	var a := Game.agg()
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	panel_box.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(452, 0)
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	_lbl(left, "Установлено %d/%d · свободно %.1f кВт" % [Game.installed_count(), Game.slots_cap(), maxf(0.0, float(a.power_cap) - float(a.power_used))], 13, Color(0.7, 0.75, 0.8), true).custom_minimum_size.x = 440
	var storage := Game.storage_list()
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	left.add_child(srow)
	var le := LineEdit.new()
	le.text = rack_search
	le.placeholder_text = "Найти сервер по имени..."
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srow.add_child(le)
	var fb := _btn(srow, "Найти", false, "cursor")
	fb.pressed.connect(_on_rack_search.bind(le))
	le.text_submitted.connect(func(_t: String) -> void: _on_rack_search(le))
	var f_items: Array = []
	for fd in [["all", "Все стойки"], ["busy", "Занятые"], ["empty", "Пустые"], ["free", "Есть свободные слоты"], ["hot", "Горячие ≥78°C"], ["oc", "С разгоном"]]:
		f_items.append([str(fd[0]), str(fd[1]), false])
	_opt_button(left, "ob_rackfilter", f_items, rack_filter).custom_minimum_size = Vector2(220, 0)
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
			var srv0 := Game.server_at(r, s_idx)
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
			tile.add_theme_color_override("font_color", COL_RED)
			tile.add_theme_color_override("font_pressed_color", COL_RED)
		elif max_t > 70.0:
			tile.add_theme_color_override("font_color", COL_AMBER)
			tile.add_theme_color_override("font_pressed_color", COL_AMBER)
		tile.pressed.connect(_on_pick_rack.bind(r))
	_lbl(left, "● занято · пусто — серым · красный текст — перегрев", 11, Color(0.55, 0.6, 0.66), true).custom_minimum_size.x = 440
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	var sel_occ := 0
	var sel_maxt := 0.0
	for s_idx in range(6):
		var srv0 := Game.server_at(sel_rack, s_idx)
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
		var srv := Game.server_at(sel_rack, s_idx)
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
				ib.pressed.connect(_on_install_slot_ui.bind(sel_rack, s_idx, ob))
			else:
				_lbl(row, "нет серверов на складе", 12, Color(0.5, 0.55, 0.6))
		else:
			var c: Dictionary = srv.get("custom", {})
			var sl := _lbl(row, "%d. %s" % [s_idx + 1, str(srv.name)], 13, Color(0.88, 0.9, 0.92))
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.tooltip_text = "TF %d · %.1f кВт · RAM %d ГБ · ядер %d · NVMe %d ТБ · тепло %.2f · сеть +%.0f%% · линия +%d кВт · себестоимость %s" % [int(c.get("gpu_tf", 0)), float(c.get("power_used", 0.0)), int(c.get("ram_gb", 0)), int(c.get("cores", 0)), int(c.get("nvme_tb", 0)), float(c.get("gpu_heat", 0.0)) * float(c.get("heat_mult", 1.0)), float(c.get("net_bonus", 0.0)) * 100.0, int(c.get("gen_kw", 0.0)), Game.fmt_money(int(c.get("cost", 0)))]
			var tcol: Color = COL_RED if float(srv.temp) >= 85.0 else (COL_AMBER if float(srv.temp) >= 70.0 else COL_TEAL)
			_lbl(row, "%.0f°C · %d TF · %.1f кВт · OC %d%%" % [float(srv.temp), int(float(c.get("gpu_tf", 0.0)) * (1.0 + float(srv.get("oc", 0.0)))), Game.server_power(srv), int(float(srv.get("oc", 0.0)) * 100.0)], 13, tcol)
			var ocb := _btn(row, "OC ▸", false, "gear")
			ocb.tooltip_text = "Разгон: %d%% (клик — +10%%, после 30%% сброс)" % int(float(srv.get("oc", 0.0)) * 100.0)
			ocb.pressed.connect(Game.oc_cycle.bind(int(srv.id)))
			var un := _btn(row, "Снять")
			un.pressed.connect(Game.uninstall_server.bind(int(srv.id)))
			var sellb := _btn(row, "Продать +%s" % Game.fmt_money(int(int(c.get("cost", 600)) * 0.5)), false, "coin")
			sellb.pressed.connect(Game.sell_server.bind(int(srv.id)))
	if storage.is_empty():
		_lbl(right, "Склад пуст: купи готовую сборку или собери свою во вкладке «Серверы».", 12.5, Color(0.62, 0.68, 0.73), true).custom_minimum_size.x = 600

# ---------- Обучение (кастомные параметры) ----------
func _params_from_slider(v: float) -> float:
	return pow(10.0, lerpf(-3.0, 5.0, clampf(v, 0.0, 1000.0) / 1000.0))

func _slider_from_params(b: float) -> float:
	return clampf((log(maxf(b, 0.0001)) / log(10.0) + 3.0) / 8.0 * 1000.0, 0.0, 1000.0)

func _tokens_from_slider(v: float) -> float:
	return pow(10.0, lerpf(-2.0, 4.0, clampf(v, 0.0, 1000.0) / 1000.0))

func _slider_from_tokens(b: float) -> float:
	return clampf((log(maxf(b, 0.0001)) / log(10.0) + 2.0) / 6.0 * 1000.0, 0.0, 1000.0)

func _params_b() -> float:
	return _params_from_slider(params_slider_val)

func _tokens_b() -> float:
	return _tokens_from_slider(tokens_slider_val)

func _lab_cfg() -> Dictionary:
	return {"type": sel_type, "params_b": _params_b(), "tokens_b": _tokens_b(), "dataset": sel_dataset, "arch": sel_arch, "precision": sel_prec, "lr": sel_lr, "batch": sel_batch}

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
	_update_lab_estimate()

func _on_param_preset(b: float) -> void:
	params_slider_val = _slider_from_params(b)
	tokens_slider_val = _slider_from_tokens(Game.optimal_tokens(b))
	if params_slider:
		params_slider.value = params_slider_val
	if tokens_slider:
		tokens_slider.value = tokens_slider_val
	_update_lab_estimate()

func _on_params_slider(v: float) -> void:
	params_slider_val = v
	_update_lab_estimate()

func _on_tokens_slider(v: float) -> void:
	tokens_slider_val = v
	_update_lab_estimate()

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
	var t_short := {"chat": "Чат-бот", "code": "Код", "image": "Картинки", "voice": "Голос", "analyst": "Аналитик"}
	for k in Game.MODEL_TYPES:
		t_items.append([str(k), t_short.get(k, Game.MODEL_TYPES[k].name), "", false, str(Game.MODEL_TYPES[k].name)])
	seg_groups["type"] = _seg_row(left, t_items, "type", sel_type, 36.0)
	_lbl(left, "Параметры модели (свободный выбор):", 13, COL_AMBER)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 4)
	left.add_child(prow)
	for pd in [[0.001, "1M"], [0.1, "100M"], [1.0, "1B"], [7.0, "7B"], [70.0, "70B"], [1000.0, "1T"], [100000.0, "100T"]]:
		var pb := _btn(prow, pd[1])
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.add_theme_font_size_override("font_size", 12)
		pb.pressed.connect(_on_param_preset.bind(float(pd[0])))
	params_val_lbl = _lbl(left, "", 17, COL_AMBER)
	params_slider = HSlider.new()
	params_slider.min_value = 0
	params_slider.max_value = 1000
	params_slider.step = 1
	params_slider.value = params_slider_val
	params_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_slider.value_changed.connect(_on_params_slider)
	left.add_child(params_slider)
	_lbl(left, "Токены обучения:", 13, COL_AMBER)
	tokens_val_lbl = _lbl(left, "", 15, COL_TEAL)
	tokens_slider = HSlider.new()
	tokens_slider.min_value = 0
	tokens_slider.max_value = 1000
	tokens_slider.step = 1
	tokens_slider.value = tokens_slider_val
	tokens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tokens_slider.value_changed.connect(_on_tokens_slider)
	left.add_child(tokens_slider)
	_lbl(left, "Точность:", 13, COL_AMBER)
	var prec_items: Array = []
	for k in Game.PREC_OPTS:
		var po: Dictionary = Game.PREC_OPTS[k]
		prec_items.append([str(k), str(po.name), "%.1f байт/парам" % float(po.bytes), false, ""])
	seg_groups["prec"] = _seg_row(left, prec_items, "prec", sel_prec, 40.0)
	_lbl(left, "Датасет:", 13, COL_AMBER)
	var d_items: Array = []
	var d_short := {"web": "Веб-скрейп", "wiki": "Курируемый", "synth": "Синтетика"}
	for k in Game.DATASETS:
		var dcost := Game.dataset_cost(_params_b(), _tokens_b(), str(k))
		d_items.append([str(k), d_short.get(k, Game.DATASETS[k].name), "качество %d%% · %s" % [int(Game.DATASETS[k].q * 100.0), Game.fmt_money(dcost)], false, str(Game.DATASETS[k].name)])
	seg_groups["data"] = _seg_row(left, d_items, "data", sel_dataset, 44.0)
	_lbl(left, "Архитектура:", 13, COL_AMBER)
	var a_short := {"rnn": "Gen1 MLP", "transformer": "Gen2 Transf.", "moe": "Gen3 MoE", "diffusion": "Gen4 Diff.", "agi": "Gen5 AGI"}
	var a_items: Array = []
	for k in Game.ARCHS:
		var ad: Dictionary = Game.ARCHS[k]
		var alocked: bool = str(ad.get("req", "")) != "" and not Game.research.has(str(ad.req))
		var atooltip := ""
		if alocked:
			atooltip = "Нужно исследование: " + str(Game.RESEARCH[str(ad.req)].name)
		a_items.append([str(k), a_short.get(k, ad.name), "×%.2f · ×%.1f" % [float(ad.quality), float(ad.work)], alocked, atooltip])
	seg_groups["arch"] = _seg_row(left, a_items, "arch", sel_arch, 44.0)
	arch_detail_lbl = _lbl(left, "", 12, COL_TEAL, true)
	arch_detail_lbl.custom_minimum_size.x = 460
	_lbl(left, "LR / Батч:", 13, COL_AMBER)
	var lr_items: Array = []
	for k in Game.LR_OPTS:
		lr_items.append([str(k), str(Game.LR_OPTS[k].name), "", false, ""])
	seg_groups["lr"] = _seg_row(left, lr_items, "lr", sel_lr, 34.0)
	var b_items: Array = []
	for k in Game.BATCH_OPTS:
		b_items.append([str(k), str(Game.BATCH_OPTS[k].name), "", false, ""])
	seg_groups["batch"] = _seg_row(left, b_items, "batch", sel_batch, 34.0)
	hyper_detail_lbl = _lbl(left, "", 12, COL_TEAL, true)
	hyper_detail_lbl.custom_minimum_size.x = 460
	_lbl(right, "ПРОГНОЗ КАЧЕСТВА", 12, Color(0.55, 0.6, 0.66))
	forecast_lbl = _lbl(right, "≈—", 22, COL_AMBER)
	forecast_bar = _quality_bar(50.0)
	right.add_child(forecast_bar)
	chart = Chart.new()
	chart.custom_minimum_size = Vector2(0, 140)
	right.add_child(chart)
	_lbl(right, "ПРОВЕРКИ", 12, Color(0.55, 0.6, 0.66))
	lab_detail_lbl = _lbl(right, "", 12, Color(0.62, 0.68, 0.73), true)
	lab_detail_lbl.custom_minimum_size.x = 240
	for ck in ["money", "gpu", "ram", "arch"]:
		check_labels[ck] = _lbl(right, "", 12.5, COL_TEAL, true)
		(check_labels[ck] as Label).custom_minimum_size.x = 240
	_update_lab_estimate()

func _update_lab_estimate() -> void:
	var a := Game.agg()
	var cfg := _lab_cfg()
	var archd: Dictionary = Game.ARCHS[sel_arch]
	var bcost := Game.build_cost(float(cfg.params_b), float(cfg.tokens_b), str(cfg.dataset))
	var work := Game.model_work(float(cfg.params_b), float(cfg.tokens_b), sel_arch)
	var spd := Game.train_speed(a) * Game.speed_mult(cfg)
	var secs := work / spd if spd > 0.0 else -1.0
	var sec_str := "нет TFLOPS!" if secs < 0.0 else "~%d сек" % int(ceil(secs))
	var ram_need := Game.model_ram_gb(float(cfg.params_b), sel_prec)
	var ram_ok := float(a.ram) >= ram_need
	var arch_locked: bool = str(archd.get("req", "")) != "" and not Game.research.has(str(archd.req))
	var training_busy := not Game.training.is_empty()
	var sel_map := {"type": sel_type, "data": sel_dataset, "arch": sel_arch, "prec": sel_prec, "lr": sel_lr, "batch": sel_batch}
	for gname in seg_groups:
		var gdict: Dictionary = seg_groups[gname]
		for kk in gdict:
			var btn: Button = gdict[kk]
			if is_instance_valid(btn):
				btn.set_pressed_no_signal(str(kk) == str(sel_map.get(gname, "")))
				btn.disabled = bool(btn.get_meta("locked", false)) or training_busy
	if params_val_lbl and is_instance_valid(params_val_lbl):
		var opt := Game.optimal_tokens(float(cfg.params_b))
		params_val_lbl.text = "%s параметров" % fmt_params(float(cfg.params_b))
	if tokens_val_lbl and is_instance_valid(tokens_val_lbl):
		var opt2 := Game.optimal_tokens(float(cfg.params_b))
		tokens_val_lbl.text = "%s (оптимум Хинчиллы: %s)" % [fmt_tokens(float(cfg.tokens_b)), fmt_tokens(opt2)]
	if arch_detail_lbl and is_instance_valid(arch_detail_lbl):
		arch_detail_lbl.text = "%s: работа ×%.1f · качество ×%.2f · доход ×%.1f%s" % [archd.name, float(archd.work), float(archd.quality), float(archd.income), " · закрыто" if arch_locked else ""]
	if hyper_detail_lbl and is_instance_valid(hyper_detail_lbl):
		hyper_detail_lbl.text = "LR: %+d%% скорость, %+d%% качество · Батч: %+d%% скорость, %+d%% качество · Точность %s: %+d%% скорость" % [int((float(Game.LR_OPTS[sel_lr].speed) - 1.0) * 100.0), int((float(Game.LR_OPTS[sel_lr].q) - 1.0) * 100.0), int((float(Game.BATCH_OPTS[sel_batch].speed) - 1.0) * 100.0), int((float(Game.BATCH_OPTS[sel_batch].q) - 1.0) * 100.0), str(Game.PREC_OPTS[sel_prec].name), int((float(Game.PREC_OPTS[sel_prec].speed) - 1.0) * 100.0)]
	var fc := Game.forecast_score(cfg, a)
	if forecast_lbl and is_instance_valid(forecast_lbl):
		forecast_lbl.text = "≈%.0f%%" % fc
	if forecast_bar and is_instance_valid(forecast_bar):
		forecast_bar.value = fc
	var checks := {
		"money": [Game.money >= bcost, ("✓ Хватает денег: " + Game.fmt_money(bcost)) if Game.money >= bcost else ("✗ Нужно " + Game.fmt_money(bcost))],
		"gpu": [float(a.tflops) + Game.rent_tf > 0.0, ("✓ Вычисления: %d TFLOPS" % int(float(a.tflops) + Game.rent_tf)) if float(a.tflops) + Game.rent_tf > 0.0 else "✗ Нет TFLOPS — поставь GPU или арендуй"],
		"ram": [ram_ok, ("✓ RAM хватает: %.0f/%.0f ГБ" % [float(a.ram), ram_need]) if ram_ok else ("✗ Не хватает RAM: нужно %.0f ГБ, есть %.0f" % [ram_need, float(a.ram)])],
		"arch": [not arch_locked, "✓ Архитектура открыта" if not arch_locked else ("✗ Нужна наука: " + str(Game.RESEARCH[str(archd.req)].name))],
	}
	for ck in check_labels:
		var cl: Label = check_labels[ck]
		if is_instance_valid(cl) and checks.has(ck):
			cl.text = str(checks[ck][1])
			cl.add_theme_color_override("font_color", COL_GREEN if bool(checks[ck][0]) else COL_RED)
	if lab_est_lbl and is_instance_valid(lab_est_lbl):
		lab_est_lbl.text = "Стоимость %s · время %s · RAM %.0f/%.0f ГБ %s" % [Game.fmt_money(bcost), sec_str, float(a.ram), ram_need, "OK" if ram_ok else "НЕ ХВАТАЕТ"]
	if lab_start_btn and is_instance_valid(lab_start_btn):
		lab_start_btn.disabled = training_busy or Game.money < bcost or float(a.tflops) + Game.rent_tf <= 0.0 or not ram_ok or arch_locked
		lab_start_btn.text = "Обучение уже идёт…" if training_busy else "Обучить модель за %s" % Game.fmt_money(bcost)
	if lab_detail_lbl and is_instance_valid(lab_detail_lbl):
		lab_detail_lbl.text = "Работа: %d ед. · скорость %.1f/сек\nДатасет %s из %s · сборка %s" % [int(work), spd, Game.fmt_money(Game.dataset_cost(float(cfg.params_b), float(cfg.tokens_b), sel_dataset)), Game.fmt_money(bcost), Game.fmt_money(int(pow(maxf(float(cfg.params_b), 0.0001), 0.85) * 2600.0))]
	if chart and is_instance_valid(chart) and Game.training.is_empty():
		chart.ghost = true
		chart.pts = _preview_pts(fc)
		chart.queue_redraw()

func _sync_chart() -> void:
	if chart == null or Game.training.is_empty():
		return
	chart.ghost = false
	chart.pts = Game.training.get("history", [])
	chart.queue_redraw()

func _on_start_from_ui() -> void:
	if Game.start_training(_lab_cfg()):
		toast("Обучение запущено")

# ---------- Модели ----------
func _model_status_color(m: Dictionary) -> Color:
	if not Game.training.is_empty() and bool(Game.training.get("finetune", false)) and int(Game.training.get("model_id", -999)) == int(m.id):
		return COL_TEAL
	if m.status == "deployed":
		return COL_GREEN
	return COL_AMBER

func _panel_models() -> void:
	var n_dep := 0
	var n_ready := 0
	var income_sum := 0.0
	for m in Game.models:
		if m.status == "deployed":
			n_dep += 1
			income_sum += Game.model_income(m)
		elif m.status == "ready":
			n_ready += 1
	if models_summary_lbl:
		models_summary_lbl.text = "Моделей: %d · в проде: %d · готово: %d · доход $%.1f/сек" % [Game.models.size(), n_dep, n_ready, income_sum]
	for fk in models_filter_btns:
		var fbtn: Button = models_filter_btns[fk]
		if is_instance_valid(fbtn):
			fbtn.set_pressed_no_signal(fk == models_filter)
	if Game.models.is_empty():
		_lbl(panel_box, "Моделей пока нет. Обучи первую во вкладке «Обучение» — хоть 1M параметров на старте.", 14, Color(0.65, 0.7, 0.75), true)
		var go := _btn(panel_box, "В обучение", true, "brain")
		go.pressed.connect(_on_tab.bind("lab"))
		return
	var shown := 0
	for m in Game.models:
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
	var sty := _style(Color(0.15, 0.17, 0.19), st_col, 10, 2)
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
	_lbl(mid, "%s — %s" % [str(m.name), Game.MODEL_TYPES[str(m.type)].name], 14, Color(0.95, 0.92, 0.85))
	_lbl(mid, "%s · %s · %s · %s" % [fmt_params(float(m.get("params_b", 0.1))), Game.ARCHS.get(str(m.get("arch", "transformer")), Game.ARCHS["transformer"]).name, str(m.get("precision", "bf16")).to_upper(), status_txt], 12, Color(0.62, 0.68, 0.73))
	if m.status == "deployed":
		_lbl(mid, "$%.1f/сек · пользователей: %d · заработано %s" % [Game.model_income(m), int(m.users), Game.fmt_money(int(m.earned))], 12, COL_GREEN)
	elif m.status == "ready":
		_lbl(mid, "Потенциал после деплоя: $%.1f/сек" % Game.model_income(m), 12, COL_TEAL)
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
		dep.pressed.connect(Game.deploy_model.bind(int(m.id)))
	elif m.status == "deployed" and not finetuning_me:
		var badge := _lbl(acts, "● В ПРОДЕ", 13, COL_GREEN)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 4)
	acts.add_child(arow)
	var ft_cost := int(pow(maxf(float(m.get("params_b", 0.1)), 0.0001), 0.85) * 2600.0 * 0.25) + 400
	var ftb := _btn(arow, "Дообучить %s" % Game.fmt_money(ft_cost), false, "wrench")
	ftb.disabled = finetuning_me or not Game.training.is_empty() or Game.money < ft_cost
	ftb.pressed.connect(Game.finetune_model.bind(int(m.id)))
	var sell := _btn(arow, "Продать %s" % Game.fmt_money(Game.sell_price(m)), false, "coin")
	sell.disabled = finetuning_me
	sell.pressed.connect(Game.sell_model.bind(int(m.id)))
	var is_pending := pending_delete_id == int(m.id)
	var del := _btn(arow, "Точно?" if is_pending else "", is_pending, "trash")
	del.custom_minimum_size = Vector2(38, 34)
	del.tooltip_text = "Удалить модель"
	del.pressed.connect(_on_delete_model_ui.bind(int(m.id)))

func _on_delete_model_ui(mid: int) -> void:
	if pending_delete_id != mid:
		pending_delete_id = mid
		pending_delete_until = Game.game_time + 3.0
		toast("Кликни ещё раз — удалить модель")
		_rebuild_panel()
		return
	pending_delete_id = -1
	Game.delete_model(mid)

# ---------- Наука и команда ----------
func _research_depth(key: String) -> int:
	var d := 0
	var cur := key
	var guard := 0
	while guard < 12:
		var r: Dictionary = Game.RESEARCH.get(cur, {})
		var rq := str(r.get("req", ""))
		if rq == "":
			break
		cur = rq
		d += 1
		guard += 1
	return d

func _on_research_branch(b: String) -> void:
	research_branch_f = b
	_rebuild_panel()

func _panel_research() -> void:
	_lbl(panel_box, "Очки исследований: %d (обученные модели, заказы, сотрудники)" % Game.rp, 13, COL_AMBER, true)
	var chiprow := HBoxContainer.new()
	chiprow.add_theme_constant_override("separation", 6)
	panel_box.add_child(chiprow)
	var cgrp := ButtonGroup.new()
	var branch_icons := {"compute": "chip", "efficiency": "bolt", "arch": "brain", "data": "db", "commerce": "coin"}
	var all_btns: Array = [["all", "Все ветки", "layers"]]
	for bk in Game.BRANCHES:
		all_btns.append([bk, Game.BRANCHES[bk], branch_icons.get(bk, "flask")])
	for bd in all_btns:
		var bb2 := _btn(chiprow, bd[1], false, bd[2])
		bb2.toggle_mode = true
		bb2.button_group = cgrp
		bb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb2.set_pressed_no_signal(research_branch_f == str(bd[0]))
		bb2.pressed.connect(_on_research_branch.bind(str(bd[0])))
	for branch in Game.BRANCHES:
		if research_branch_f != "all" and branch != research_branch_f:
			continue
		_section(panel_box, Game.BRANCHES[branch])
		for key in Game.RESEARCH:
			var r: Dictionary = Game.RESEARCH[key]
			if str(r.get("branch", "")) != branch:
				continue
			var req := str(r.get("req", ""))
			var req_ok: bool = req == "" or Game.research.has(req)
			var owned: bool = Game.research.has(key)
			var depth := _research_depth(key)
			var indent := ""
			for di in depth:
				indent += "    "
			var desc := str(r.desc)
			if not req_ok:
				desc += "\nТребуется: " + str(Game.RESEARCH[req].name)
			var stats := "изучено" if owned else ("доступно" if req_ok else "заблокировано")
			var v := _card(panel_box, indent + str(r.name), desc, stats, branch_icons.get(branch, "flask"))
			var b := _btn(v, "Изучено" if owned else "Изучить — %d очк." % int(r.cost), req_ok and not owned and Game.rp >= int(r.cost))
			b.disabled = owned or not req_ok or Game.rp < int(r.cost)
			b.pressed.connect(Game.buy_research.bind(key))
	_section(panel_box, "КОМАНДА · зарплаты $%.2f/сек" % Game.salary_total())
	for role in Game.WORKER_ROLES:
		var rd: Dictionary = Game.WORKER_ROLES[role]
		var cnt := Game.role_count(role)
		var lv := Game.role_levels(role)
		var v2 := _card(panel_box, "%s — в штате %d (сумма уровней %d)" % [str(rd.name), cnt, lv], str(rd.desc), "найм: %s" % Game.fmt_money(Game.hire_cost(role)), "users")
		var hb := _btn(v2, "Нанять · %s" % Game.fmt_money(Game.hire_cost(role)), true, "users")
		hb.disabled = Game.money < Game.hire_cost(role)
		hb.pressed.connect(Game.hire.bind(role))
	if not Game.workers.is_empty():
		_section(panel_box, "СОТРУДНИКИ")
		var role_order := ["ml", "devops", "data", "sales"]
		var ws := Game.workers.duplicate()
		ws.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
			var rx: int = role_order.find(str(x.get("role", "")))
			var ry: int = role_order.find(str(y.get("role", "")))
			if rx != ry:
				return rx < ry
			return int(x.level) > int(y.level))
		for w in ws:
			var role_name: String = Game.WORKER_ROLES[str(w.role)].name
			var need := 3 * int(w.level)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			panel_box.add_child(row)
			var wl := _lbl(row, "%s · Lv%d · опыт %d/%d · $%.2f/сек" % [role_name, int(w.level), int(w.xp), need], 12.5, Color(0.85, 0.88, 0.9))
			wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var xp_bar := _quality_bar(clampf(float(w.xp) / maxf(1.0, float(need)) * 100.0, 0.0, 100.0) if int(w.level) < 5 else 100.0)
			xp_bar.custom_minimum_size = Vector2(110, 10)
			row.add_child(xp_bar)
			var fb := _btn(row, "", false, "trash")
			fb.custom_minimum_size = Vector2(36, 32)
			fb.tooltip_text = "Уволить"
			fb.pressed.connect(Game.fire.bind(int(w.id)))

# ---------- Заказы ----------
func _contract_rank_ui(c: Dictionary) -> int:
	if bool(c.get("done", false)):
		return 2
	return 0 if Game.contract_ready(c) else 1

func _panel_orders() -> void:
	var ready_n := 0
	var ready_sum := 0
	for c in Game.contracts:
		if Game.contract_ready(c):
			ready_n += 1
			ready_sum += int(c.reward)
	var next_in := int(ceil(maxf(0.0, float(Game.next_contract_at) - Game.game_time)))
	var head_txt := "Готово к сдаче: %d · доступно %s" % [ready_n, Game.fmt_money(ready_sum)]
	head_txt += " · очередь полна" if Game.contracts.size() >= 6 else " · следующий заказ ~%d сек" % next_in
	_lbl(panel_box, head_txt, 14, COL_AMBER, true)
	if Game.contracts.is_empty():
		_lbl(panel_box, "Заказов пока нет. Первый придёт через ~25 секунд после старта игры.", 14, Color(0.65, 0.7, 0.75), true)
		var go2 := _btn(panel_box, "В обучение", true, "brain")
		go2.pressed.connect(_on_tab.bind("lab"))
		return
	var sorted_c := Game.contracts.duplicate()
	sorted_c.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var rx := _contract_rank_ui(x)
		var ry := _contract_rank_ui(y)
		if rx != ry:
			return rx < ry
		var bx := Game.contract_best(x)
		var by := Game.contract_best(y)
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
		var ready := Game.contract_ready(c)
		var best := Game.contract_best(c)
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
		_lbl(hrow, "+%s" % Game.fmt_money(int(c.reward)), 15, COL_AMBER)
		_lbl(v, "%s · ≥%s · награда +2 RP" % [Game.MODEL_TYPES[str(c.type)].name, fmt_params(float(c.params_b))], 12, Color(0.62, 0.68, 0.73), true).custom_minimum_size.x = 700
		if best.is_empty():
			_lbl(v, "Нет модели этого типа · надо ≥%d%%" % int(c.min_score), 12.5, COL_RED, true).custom_minimum_size.x = 700
			v.add_child(_quality_bar(0.0))
		else:
			var pct := clampf(float(best.score) / maxf(1.0, float(c.min_score)) * 100.0, 0.0, 100.0)
			v.add_child(_quality_bar(pct))
			var diff := float(best.score) - float(c.min_score)
			var btxt := "Лучшая «%s» %.0f%% / надо ≥%d%% · %s" % [str(best.name), float(best.score), int(c.min_score), ("+%d ✓" % int(diff)) if diff >= 0.0 else ("%d" % int(diff))]
			_lbl(v, btxt, 12.5, COL_GREEN if diff >= 0.0 else COL_RED, true).custom_minimum_size.x = 700
		var cb := _btn(v, "Выполнено ✓" if done else ("Сдать · +%s" % Game.fmt_money(int(c.reward)) if ready else "Нет модели · надо %d%%" % int(c.min_score)), ready, "cart")
		cb.disabled = done or not ready
		cb.custom_minimum_size = Vector2(0, 40)
		cb.pressed.connect(Game.claim_contract.bind(int(c.id)))
