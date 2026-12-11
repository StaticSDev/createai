extends Control
## Каркас окна ноутбука на нативных контролах (GTML отключён).
## Главный ui.gd добавляет узел полноэкранно в CanvasLayer и ставит PRESET_FULL_RECT.
## Здесь только хром: подложка, рамка, титлбар, сайдбар с вкладками и статистикой,
## кнопки «Сохранить»/«Сбросить» и прокручиваемый content_box для контента вкладок.

signal tab_selected(tab: String)
signal closed
signal save_requested
signal reset_requested

const COL_AMBER := Color(1.0, 0.71, 0.33)
const COL_TEAL := Color(0.18, 0.83, 0.75)
const COL_TEXT := Color(0.85, 0.88, 0.92)
const COL_DIM := Color(0.55, 0.6, 0.66)
const COL_RED := Color(1.0, 0.45, 0.37)
const COL_PANEL := Color(0.043, 0.055, 0.075, 0.98)
const COL_BTN := Color(0.075, 0.09, 0.115)
const COL_LINE := Color(0.13, 0.16, 0.2)

const TABS := [
	{"id": "home", "label": "▦ Обзор"},
	{"id": "shop", "label": "▤ Серверы"},
	{"id": "racks", "label": "▥ Стойки"},
	{"id": "lab", "label": "✦ Обучение"},
	{"id": "models", "label": "◆ Модели"},
	{"id": "research", "label": "⚗ Наука"},
	{"id": "orders", "label": "✉ Заказы"},
]

var sel_tab: String = "home"
var content_box: VBoxContainer

var _btn_group: ButtonGroup
var _tab_buttons: Dictionary = {}
var _panel: PanelContainer
var _stage_lbl: Label
var _balance_lbl: Label
var _flow_lbl: Label
var _rp_lbl: Label
var _tf_lbl: Label

# ---------- публичный API ----------

func set_window_open(open: bool) -> void:
	visible = open
	if open:
		refresh_chrome()

func is_window_open() -> bool:
	return visible

func open_tab(tab: String) -> void:
	sel_tab = tab if tab != "" else "home"
	set_window_open(true)
	_update_tab_highlight()
	tab_selected.emit(sel_tab)

func clear_content() -> VBoxContainer:
	if content_box == null:
		return null
	for ch in content_box.get_children():
		content_box.remove_child(ch)
		ch.queue_free()
	return content_box

func refresh_chrome() -> void:
	if _stage_lbl == null or _balance_lbl == null:
		return
	var st = clampi(int(Sim.stage), 0, Sim.STAGE_NAMES.size() - 1)
	_stage_lbl.text = "· " + str(Sim.STAGE_NAMES[st])
	_balance_lbl.text = Sim.fmt_money(int(Sim.money))
	var flow = 0.0
	for m in Sim.models:
		var mm: Dictionary = m
		if str(mm.get("status", "")) == "deployed":
			flow += Sim.model_income(mm)
	var a = Sim.agg()
	_flow_lbl.text = "$%.1f/сек" % flow
	_rp_lbl.text = "%d" % int(Sim.rp)
	_tf_lbl.text = "%.0f" % float(a.get("tflops", 0.0))
	_update_tab_highlight()

# ---------- построение ----------

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	refresh_chrome()

func _build() -> void:
	var backdrop = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.02, 0.03, 0.04, 0.62)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(_on_backdrop_input)

	_panel = PanelContainer.new()
	_panel.name = "WindowFrame"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", _frame_style())
	add_child(_panel)
	_panel.anchor_left = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -590.0
	_panel.offset_top = -384.0
	_panel.offset_right = 590.0
	_panel.offset_bottom = 384.0

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(margin)

	var root_vbox = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	_build_titlebar(root_vbox)

	var line = ColorRect.new()
	line.color = COL_LINE
	line.custom_minimum_size = Vector2(0, 1)
	root_vbox.add_child(line)

	_build_body(root_vbox)

func _build_titlebar(parent: VBoxContainer) -> void:
	var bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	bar.custom_minimum_size = Vector2(0, 46)
	parent.add_child(bar)

	var dot = _mk_label("●", 16, COL_AMBER)
	bar.add_child(dot)

	var brand = _mk_label("CREATEAI OS", 15, COL_TEXT)
	bar.add_child(brand)

	_stage_lbl = _mk_label("· —", 12, COL_DIM)
	bar.add_child(_stage_lbl)

	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(spacer)

	_balance_lbl = _mk_label(Sim.fmt_money(int(Sim.money)), 16, COL_AMBER)
	bar.add_child(_balance_lbl)

	var close_btn = Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(40, 36)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.tooltip_text = "Закрыть (H)"
	close_btn.focus_mode = Control.FOCUS_NONE
	_style_close_button(close_btn)
	close_btn.pressed.connect(_close_pressed)
	bar.add_child(close_btn)

func _build_body(parent: VBoxContainer) -> void:
	var body = HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(body)

	_build_sidebar(body)

	var scroll = ScrollContainer.new()
	scroll.name = "ContentScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)

	content_box = VBoxContainer.new()
	content_box.name = "ContentBox"
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 8)
	scroll.add_child(content_box)

func _build_sidebar(parent: HBoxContainer) -> void:
	var side = VBoxContainer.new()
	side.name = "Sidebar"
	side.custom_minimum_size = Vector2(196, 0)
	side.add_theme_constant_override("separation", 8)
	parent.add_child(side)

	side.add_child(_mk_label("МЕНЮ", 12, COL_DIM))

	_btn_group = ButtonGroup.new()
	_btn_group.allow_unpress = false
	for t in TABS:
		var tid = str(t["id"])
		var btn = Button.new()
		btn.text = str(t["label"])
		btn.toggle_mode = true
		btn.button_group = _btn_group
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 34)
		btn.focus_mode = Control.FOCUS_NONE
		_style_tab_button(btn)
		btn.pressed.connect(func() -> void: open_tab(tid))
		side.add_child(btn)
		_tab_buttons[tid] = btn

	var gap = Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(gap)

	side.add_child(_mk_label("СОСТОЯНИЕ", 12, COL_DIM))
	var stats = VBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	side.add_child(stats)
	_flow_lbl = _add_chip(stats, "ПОТОК", "$0.0/сек")
	_rp_lbl = _add_chip(stats, "RP", "0")
	_tf_lbl = _add_chip(stats, "TFLOPS", "0")

	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(spacer)

	var save_btn = Button.new()
	save_btn.text = "Сохранить"
	save_btn.custom_minimum_size = Vector2(0, 34)
	save_btn.focus_mode = Control.FOCUS_NONE
	_style_action_button(save_btn, COL_TEAL)
	save_btn.pressed.connect(func() -> void: save_requested.emit())
	side.add_child(save_btn)

	var reset_btn = Button.new()
	reset_btn.text = "Сбросить игру"
	reset_btn.custom_minimum_size = Vector2(0, 34)
	reset_btn.focus_mode = Control.FOCUS_NONE
	_style_action_button(reset_btn, COL_RED)
	reset_btn.pressed.connect(func() -> void: reset_requested.emit())
	side.add_child(reset_btn)

# ---------- хелперы ----------

func _mk_label(text: String, size: int, color: Color) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _add_chip(parent: VBoxContainer, key: String, value: String) -> Label:
	var chip = PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _stylebg(Color(0.065, 0.08, 0.1), Color(0.14, 0.17, 0.2), 1, 7, 8, 4))
	parent.add_child(chip)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	chip.add_child(row)
	var k = _mk_label(key, 12, COL_DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(k)
	var v = _mk_label(value, 12, COL_TEXT)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	return v

func _stylebg(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, radius: int = 8, pad_h: int = 10, pad_v: int = 6) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb

func _frame_style() -> StyleBoxFlat:
	var sb = _stylebg(COL_PANEL, COL_AMBER, 2, 14, 0, 0)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 26
	sb.shadow_offset = Vector2(0, 10)
	return sb

func _style_close_button(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _stylebg(COL_BTN, COL_LINE, 1, 9, 8, 4))
	b.add_theme_stylebox_override("hover", _stylebg(Color(0.28, 0.09, 0.07), COL_RED, 1, 9, 8, 4))
	b.add_theme_stylebox_override("pressed", _stylebg(Color(0.22, 0.06, 0.05), COL_RED, 1, 9, 8, 4))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", COL_DIM)
	b.add_theme_color_override("font_hover_color", COL_RED)
	b.add_theme_color_override("font_pressed_color", Color(1, 0.85, 0.82))
	b.add_theme_font_size_override("font_size", 14)

func _style_tab_button(b: Button) -> void:
	var sb_pressed = _stylebg(COL_AMBER, COL_AMBER, 1, 9, 12, 6)
	sb_pressed.shadow_color = Color(1.0, 0.71, 0.33, 0.22)
	sb_pressed.shadow_size = 6
	var sb_hover_pressed = _stylebg(COL_AMBER.lightened(0.12), COL_AMBER, 1, 9, 12, 6)
	b.add_theme_stylebox_override("normal", _stylebg(Color(0.055, 0.07, 0.09), Color(0.1, 0.12, 0.15), 1, 9, 12, 6))
	b.add_theme_stylebox_override("hover", _stylebg(Color(0.09, 0.11, 0.14), Color(0.25, 0.29, 0.34), 1, 9, 12, 6))
	b.add_theme_stylebox_override("pressed", sb_pressed)
	b.add_theme_stylebox_override("hover_pressed", sb_hover_pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_color_override("font_hover_color", COL_AMBER)
	b.add_theme_color_override("font_pressed_color", Color(0.06, 0.05, 0.03))
	b.add_theme_color_override("font_hover_pressed_color", Color(0.06, 0.05, 0.03))
	b.add_theme_font_size_override("font_size", 13)

func _style_action_button(b: Button, accent: Color) -> void:
	b.add_theme_stylebox_override("normal", _stylebg(COL_BTN, accent.darkened(0.45), 1, 9, 12, 5))
	b.add_theme_stylebox_override("hover", _stylebg(accent.darkened(0.6), accent, 1, 9, 12, 5))
	b.add_theme_stylebox_override("pressed", _stylebg(accent.darkened(0.72), accent, 1, 9, 12, 5))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", accent)
	b.add_theme_color_override("font_hover_color", accent.lightened(0.25))
	b.add_theme_color_override("font_pressed_color", accent.lightened(0.35))
	b.add_theme_font_size_override("font_size", 13)

func _update_tab_highlight() -> void:
	for key in _tab_buttons:
		var b: Button = _tab_buttons[key]
		b.set_pressed_no_signal(false)
	if _tab_buttons.has(sel_tab):
		var active: Button = _tab_buttons[sel_tab]
		active.set_pressed_no_signal(true)

# ---------- события ----------

func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_close_pressed()

func _close_pressed() -> void:
	set_window_open(false)
	closed.emit()
