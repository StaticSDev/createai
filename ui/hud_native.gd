extends CanvasLayer
## V4 HUD на нативных контролах (GTML отключён), код строится в _ready().
## Публичный API для ui/ui.gd: bind, push_log, toast, set_prompt,
## refresh_all, refresh_top, refresh_hotbar, sel_storage_idx, hotbar_picked.

signal hotbar_picked(idx: int)

const BG := Color(0.043, 0.055, 0.075, 0.94)
const BG_SOFT := Color(0.06, 0.075, 0.1, 0.9)
const BORDER := Color(0.14, 0.16, 0.2)
const AMBER := Color(1.0, 0.71, 0.33)
const TEAL := Color(0.18, 0.83, 0.75)
const GREEN := Color(0.64, 0.9, 0.21)
const RED := Color(1.0, 0.42, 0.34)
const TEXT := Color(0.86, 0.89, 0.93)
const MUTED := Color(0.55, 0.59, 0.65)
const LOG_MAX := 40

var sel_storage_idx: int = 0

var _world: Node = null
var _bound := false
var _lines: Array = []
var _toast_until := -1.0
var _acc := 0.0
var _font_bold: FontVariation = null

var top_panel: PanelContainer = null
var lbl_stage: Label = null
var chip_balance: Dictionary = {}
var chip_tflops: Dictionary = {}
var chip_power: Dictionary = {}
var chip_hall: Dictionary = {}
var chip_flow: Dictionary = {}
var chip_rp: Dictionary = {}
var lbl_tier_name: Label = null
var lbl_tier_state: Label = null
var lbl_tier_next: Label = null
var pb_tier: ProgressBar = null

var log_rtl: RichTextLabel = null

var lbl_train_title: Label = null
var pb_train: ProgressBar = null
var lbl_train_metrics: Label = null
var lbl_train_speed: Label = null

var storage_grid: GridContainer = null
var lbl_storage_empty: Label = null
var _hot_buttons: Array = []
var _styled_sel: Dictionary = {}

var prompt_panel: PanelContainer = null
var prompt_lbl: Label = null
var toast_panel: PanelContainer = null
var toast_lbl: Label = null

# ---------- построение ----------
func _ready() -> void:
	layer = 2
	_font_bold = FontVariation.new()
	_font_bold.base_font = ThemeDB.fallback_font
	_font_bold.variation_embolden = 0.55
	_build_top()
	_build_left()
	_build_log()
	_build_training()
	_build_storage()
	_build_hint()
	_build_prompt()
	_build_toast()
	refresh_all()

func _sb(bg: Color = BG, border: Color = BORDER, rad: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(rad)
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 7.0
	s.content_margin_bottom = 7.0
	return s

func _lbl(txt: String, size: int, col: Color = TEXT, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bold and _font_bold != null:
		l.add_theme_font_override("font", _font_bold)
	return l

func _progress(fill: Color, height: int) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, height)
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.11, 0.145)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	return pb

func _chip(caption: String, col: Color) -> Dictionary:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _sb(BG_SOFT, BORDER, 6))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	pc.add_child(vb)
	var cap_lbl := _lbl(caption, 10, MUTED)
	vb.add_child(cap_lbl)
	var val := _lbl("—", 16, col, true)
	vb.add_child(val)
	return {"root": pc, "value": val}

func _build_top() -> void:
	top_panel = PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", _sb(BG, BORDER, 10))
	top_panel.anchor_left = 0.0
	top_panel.anchor_top = 0.0
	top_panel.anchor_right = 1.0
	top_panel.anchor_bottom = 0.0
	top_panel.offset_left = 12.0
	top_panel.offset_right = -12.0
	top_panel.offset_top = 10.0
	top_panel.offset_bottom = 84.0
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	top_panel.add_child(row)
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 0)
	row.add_child(brand)
	brand.add_child(_lbl("CREATEAI", 21, AMBER, true))
	lbl_stage = _lbl("ГАРАЖ", 11, MUTED)
	brand.add_child(lbl_stage)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(8, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	chip_balance = _chip("БАЛАНС", AMBER)
	row.add_child(chip_balance.root)
	chip_tflops = _chip("TFLOPS", TEAL)
	row.add_child(chip_tflops.root)
	chip_power = _chip("МОЩНОСТЬ, КВТ", RED)
	row.add_child(chip_power.root)
	chip_hall = _chip("ЗАЛ, °C", TEXT)
	row.add_child(chip_hall.root)
	chip_flow = _chip("ПОТОК $/СЕК", GREEN)
	row.add_child(chip_flow.root)
	chip_rp = _chip("НАУКА RP", AMBER)
	row.add_child(chip_rp.root)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var tier := VBoxContainer.new()
	tier.add_theme_constant_override("separation", 1)
	row.add_child(tier)
	lbl_tier_name = _lbl("ГАРАЖ", 13, AMBER, true)
	lbl_tier_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tier.add_child(lbl_tier_name)
	lbl_tier_state = _lbl("капитал —", 10, MUTED)
	lbl_tier_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tier.add_child(lbl_tier_state)
	lbl_tier_next = _lbl("→ —", 10, TEXT)
	lbl_tier_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tier.add_child(lbl_tier_next)
	pb_tier = _progress(AMBER, 6)
	pb_tier.custom_minimum_size = Vector2(200, 6)
	tier.add_child(pb_tier)

func _build_log() -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _sb(BG, BORDER, 8))
	pc.custom_minimum_size = Vector2(0, 112)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)
	vb.add_child(_lbl("ЖУРНАЛ", 10, MUTED, true))
	log_rtl = RichTextLabel.new()
	log_rtl.bbcode_enabled = true
	log_rtl.scroll_following = true
	log_rtl.scroll_active = true
	log_rtl.fit_content = false
	log_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_rtl.custom_minimum_size = Vector2(0, 84)
	log_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_rtl.add_theme_font_size_override("normal_font_size", 12)
	log_rtl.add_theme_font_size_override("bold_font_size", 12)
	log_rtl.add_theme_color_override("default_color", TEXT)
	log_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(log_rtl)
	if _left_box != null:
		_left_box.add_child(pc)

func _build_training() -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _sb(BG, BORDER, 8))
	pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	lbl_train_title = _lbl("ОБУЧЕНИЕ · простой", 11, TEAL, true)
	lbl_train_title.clip_text = true
	vb.add_child(lbl_train_title)
	pb_train = _progress(TEAL, 9)
	vb.add_child(pb_train)
	lbl_train_metrics = _lbl("нет GPU — купи или арендуй", 12, TEXT)
	lbl_train_metrics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(lbl_train_metrics)
	lbl_train_speed = _lbl("скорость —", 10, MUTED)
	lbl_train_speed.clip_text = true
	vb.add_child(lbl_train_speed)
	if _left_box != null:
		_left_box.add_child(pc)

var _left_box: VBoxContainer = null

func _build_left() -> void:
	_left_box = VBoxContainer.new()
	_left_box.add_theme_constant_override("separation", 6)
	_left_box.anchor_left = 0.0
	_left_box.anchor_top = 1.0
	_left_box.anchor_right = 0.0
	_left_box.anchor_bottom = 1.0
	_left_box.offset_left = 12.0
	_left_box.offset_right = 470.0
	_left_box.offset_top = -360.0
	_left_box.offset_bottom = -40.0
	_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_left_box)

func _build_storage() -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _sb(BG, BORDER, 8))
	pc.anchor_left = 1.0
	pc.anchor_top = 1.0
	pc.anchor_right = 1.0
	pc.anchor_bottom = 1.0
	pc.offset_left = -338.0
	pc.offset_right = -12.0
	pc.offset_top = -244.0
	pc.offset_bottom = -12.0
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	vb.add_child(_lbl("СКЛАД · ВЫБОР 1–9", 10, MUTED, true))
	storage_grid = GridContainer.new()
	storage_grid.columns = 2
	storage_grid.add_theme_constant_override("h_separation", 4)
	storage_grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(storage_grid)
	for i in range(8):
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 30)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.pressed.connect(_on_hotbar_pressed.bind(i))
		_style_btn(b, false)
		storage_grid.add_child(b)
		_hot_buttons.append(b)
		_styled_sel[i] = false
	lbl_storage_empty = _lbl("пусто — собери сервер в мастерской", 11, MUTED)
	lbl_storage_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_storage_empty.visible = false
	vb.add_child(lbl_storage_empty)
	add_child(pc)

func _build_hint() -> void:
	var hint := _lbl("WASD движение · мышь обзор · Shift бег · E действие · R стойка · 1–9 склад · H ноутбук", 12, MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -420.0
	hint.offset_right = 420.0
	hint.offset_top = -32.0
	hint.offset_bottom = -10.0
	hint.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	hint.add_theme_constant_override("shadow_offset_x", 1)
	hint.add_theme_constant_override("shadow_offset_y", 1)
	add_child(hint)

func _build_prompt() -> void:
	prompt_panel = PanelContainer.new()
	prompt_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.04, 0.055, 0.92), AMBER, 7))
	prompt_panel.anchor_left = 0.5
	prompt_panel.anchor_right = 0.5
	prompt_panel.anchor_top = 0.5
	prompt_panel.anchor_bottom = 0.5
	prompt_panel.offset_top = 120.0
	prompt_panel.offset_bottom = 120.0
	prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_panel.visible = false
	prompt_lbl = _lbl("", 15, AMBER, true)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_panel.add_child(prompt_lbl)
	add_child(prompt_panel)

func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.04, 0.055, 0.94), TEAL, 7))
	toast_panel.anchor_left = 0.5
	toast_panel.anchor_right = 0.5
	toast_panel.anchor_top = 0.0
	toast_panel.anchor_bottom = 0.0
	toast_panel.offset_top = 96.0
	toast_panel.offset_bottom = 96.0
	toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.visible = false
	toast_lbl = _lbl("", 13, TEXT, true)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_lbl)
	add_child(toast_panel)

# ---------- публичный API ----------
func bind(world_ref: Node) -> void:
	_world = world_ref
	if not _bound:
		_bound = true
		Sim.changed.connect(refresh_all)
	refresh_all()

func push_log(msg: String, color: String = "") -> void:
	var t := int(Sim.game_time)
	var stamp: String = "%02d:%02d:%02d" % [int(t / 3600.0) % 24, int(t % 3600 / 60.0), t % 60]
	var safe = msg.replace("[", "[lb]")
	var line = "[color=#6b7280]%s[/color] %s" % [stamp, safe]
	if color != "":
		line = "[color=#6b7280]%s[/color] [color=%s]%s[/color]" % [stamp, color, safe]
	_lines.append(line)
	while _lines.size() > LOG_MAX:
		_lines.remove_at(0)
	_repaint_log()

func toast(msg: String) -> void:
	if toast_lbl == null or toast_panel == null:
		return
	toast_lbl.text = msg
	toast_panel.visible = true
	_toast_until = Sim.game_time + 3.0

func set_prompt(t: String) -> void:
	if prompt_panel == null or prompt_lbl == null:
		return
	if t.strip_edges() == "":
		prompt_panel.visible = false
		return
	prompt_lbl.text = t
	prompt_panel.visible = true

func refresh_all() -> void:
	refresh_top()
	_refresh_training()
	refresh_hotbar()

func refresh_top() -> void:
	if lbl_stage == null:
		return
	lbl_stage.text = str(Sim.STAGE_NAMES[Sim.stage])
	var a: Dictionary = Sim.agg()
	var used := float(a.get("power_used", 0.0))
	var cap := float(a.get("power_cap", 0.0))
	var tf := float(a.get("tflops", 0.0))
	var ht: float = Sim.hall_temp(a)
	_set_chip(chip_balance, Sim.fmt_money(int(Sim.money)), AMBER)
	_set_chip(chip_tflops, _fmt_num(tf), TEAL)
	_set_chip(chip_power, "%.1f/%.0f" % [used, cap], RED if used > cap - 2.0 else TEXT)
	_set_chip(chip_hall, "%.0f°C" % ht, RED if ht > 90.0 else TEXT)
	_set_chip(chip_flow, "$%.1f/с" % _flow(), GREEN)
	_set_chip(chip_rp, str(int(Sim.rp)), AMBER)
	var ti: Dictionary = Sim.tier_info()
	var cur: Dictionary = ti["cur"]
	var nxt = ti["next"]
	var worth := float(ti["worth"])
	lbl_tier_name.text = str(cur.get("name", "—"))
	lbl_tier_state.text = "капитал " + Sim.fmt_money(int(worth))
	if nxt != null:
		var nd: Dictionary = nxt
		var at_cur := float(cur.get("at", 0.0))
		var at_next := float(nd.get("at", 0.0))
		var ratio := clampf((worth - at_cur) / maxf(at_next - at_cur, 0.001), 0.0, 1.0)
		pb_tier.value = ratio * 100.0
		lbl_tier_next.text = "→ %s · %s" % [str(nd.get("name", "—")), Sim.fmt_money(int(maxf(0.0, at_next - worth)))]
	else:
		pb_tier.value = 100.0
		lbl_tier_next.text = "максимальный тир"

func refresh_hotbar() -> void:
	if storage_grid == null:
		return
	var list: Array = Sim.storage_list()
	if sel_storage_idx > list.size() - 1:
		sel_storage_idx = maxi(0, list.size() - 1)
	var has_any := not list.is_empty()
	lbl_storage_empty.visible = not has_any
	storage_grid.visible = has_any
	for i in range(_hot_buttons.size()):
		var b: Button = _hot_buttons[i]
		if i >= list.size():
			b.visible = false
			continue
		var srv: Dictionary = list[i]
		var nm := str(srv.get("name", "сервер"))
		if nm.length() > 20:
			nm = nm.substr(0, 19) + "…"
		b.visible = true
		b.text = "%d · %s" % [i + 1, nm]
		if _styled_sel.get(i, false) != (i == sel_storage_idx):
			_style_btn(b, i == sel_storage_idx)
			_styled_sel[i] = (i == sel_storage_idx)

# ---------- внутреннее ----------
func _set_chip(chip: Dictionary, text: String, col: Color) -> void:
	if chip.is_empty():
		return
	var l: Label = chip["value"]
	l.text = text
	l.add_theme_color_override("font_color", col)

func _repaint_log() -> void:
	if log_rtl == null:
		return
	log_rtl.clear()
	for line in _lines:
		log_rtl.append_text(str(line) + "\n")

func _style_btn(b: Button, selected: bool) -> void:
	if selected:
		var on_style := _sb(AMBER, AMBER, 5)
		b.add_theme_stylebox_override("normal", on_style)
		b.add_theme_stylebox_override("hover", _sb(Color(1.0, 0.78, 0.45), AMBER, 5))
		b.add_theme_stylebox_override("pressed", _sb(Color(0.9, 0.62, 0.25), AMBER, 5))
		b.add_theme_color_override("font_color", Color(0.06, 0.07, 0.09))
		b.add_theme_color_override("font_hover_color", Color(0.06, 0.07, 0.09))
		b.add_theme_color_override("font_pressed_color", Color(0.06, 0.07, 0.09))
	else:
		var off := _sb(Color(0.07, 0.085, 0.11, 0.9), BORDER, 5)
		b.add_theme_stylebox_override("normal", off)
		b.add_theme_stylebox_override("hover", _sb(Color(0.1, 0.12, 0.15, 0.95), AMBER, 5))
		b.add_theme_stylebox_override("pressed", _sb(Color(0.05, 0.06, 0.08, 1.0), AMBER, 5))
		b.add_theme_color_override("font_color", TEXT)
		b.add_theme_color_override("font_hover_color", AMBER)
		b.add_theme_color_override("font_pressed_color", AMBER)
	b.add_theme_font_size_override("font_size", 11)

func _on_hotbar_pressed(idx: int) -> void:
	sel_storage_idx = idx
	refresh_hotbar()
	hotbar_picked.emit(idx)

func _flow() -> float:
	var total := 0.0
	for mv in Sim.models:
		var m: Dictionary = mv
		if str(m.get("status", "")) == "deployed":
			total += Sim.model_income(m)
	return total

func _refresh_training() -> void:
	if lbl_train_metrics == null:
		return
	var a: Dictionary = Sim.agg()
	var tr: Dictionary = Sim.training
	if tr.is_empty():
		pb_train.value = 0.0
		lbl_train_title.text = "ОБУЧЕНИЕ · простой"
		if float(a.get("tflops", 0.0)) <= 0.0:
			lbl_train_metrics.text = "нет GPU — купи или арендуй"
		else:
			lbl_train_metrics.text = "кластер простаивает"
		lbl_train_speed.text = "скорость —"
		return
	var work := maxf(float(tr.get("work", 1.0)), 0.001)
	var done := float(tr.get("done", 0.0))
	var p := clampf(done / work, 0.0, 1.0)
	pb_train.value = p * 100.0
	lbl_train_title.text = "ОБУЧЕНИЕ · %s · %d%%" % [str(tr.get("name", "модель")), int(round(p * 100.0))]
	lbl_train_metrics.text = "loss %.2f · accuracy %.1f%% · %s" % [
		float(tr.get("last_loss", 2.9)), float(tr.get("hist_acc", 0.0)), Sim.fmt_tokens(float(tr.get("tokens_b", 0.0)))
	]
	var sp: float = Sim.train_speed(a) * float(tr.get("speed_mult", 1.0))
	var rem := 0.0
	if sp > 0.001:
		rem = maxf(0.0, work - done) / sp
	lbl_train_speed.text = "скорость %s/сек · осталось %s" % [_fmt_num(sp), _fmt_time(rem)]

func _fmt_num(v: float) -> String:
	if v >= 10000.0:
		return "%.1fk" % (v / 1000.0)
	if v >= 100.0:
		return "%d" % int(round(v))
	return "%.1f" % v

func _fmt_time(sec: float) -> String:
	if sec <= 0.0:
		return "—"
	var s := int(round(sec))
	if s >= 3600:
		return "%dч %02dм" % [int(s / 3600.0), int(s % 3600 / 60.0)]
	return "%d:%02d" % [int(s / 60.0), s % 60]

func _process(delta: float) -> void:
	if _toast_until > 0.0 and Sim.game_time >= _toast_until:
		_toast_until = -1.0
		if toast_panel != null:
			toast_panel.visible = false
	_acc += delta
	if _acc >= 0.25:
		_acc = 0.0
		_sync_sel()
		refresh_all()

func _sync_sel() -> void:
	var p = get_parent()
	if p == null:
		return
	var v = p.get("sel_storage_idx")
	if v != null:
		var n = int(v)
		if n != sel_storage_idx:
			sel_storage_idx = n
