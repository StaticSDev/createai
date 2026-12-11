extends CanvasLayer
## V4 нативное UI (GTML оф). Главный узел GUI: собирает hud_native.gd,
## window_native.gd, panels_native.gd. Интерфейс для мира тот же, что был:
## bind/push_log/toast/set_prompt/refresh_all/is_open/open_gui/close_gui,
## поля sel_storage_idx и sel_rack пишутся из world/world.gd.

const HUD_SCRIPT = preload("res://ui/hud_native.gd")
const WINDOW_SCRIPT = preload("res://ui/window_native.gd")
const PANELS_SCRIPT = preload("res://ui/panels_native.gd")

var world_ref: Node
var hud = null
var window_node = null
var panels = null
var sel_tab := "home"
var sel_rack := 0
var sel_storage_idx := 0
var _acc_lap := 0.0
var _built := false

func _ready() -> void:
	layer = 5
	hud = HUD_SCRIPT.new()
	add_child(hud)
	window_node = WINDOW_SCRIPT.new()
	window_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(window_node)
	window_node.visible = false
	panels = PANELS_SCRIPT.new()
	add_child(panels)
	panels.bind(self)
	hud.hotbar_picked.connect(func(idx: int) -> void:
		sel_storage_idx = idx)
	window_node.tab_selected.connect(_on_tab_selected)
	window_node.closed.connect(_after_close)
	window_node.save_requested.connect(func() -> void:
		Sim.save()
		toast("Сохранено"))
	window_node.reset_requested.connect(_on_reset)
	panels.tab_requested.connect(_goto_tab)
	Sim.changed.connect(refresh_all)
	_built = true
	refresh_all()

func bind(w: Node) -> void:
	world_ref = w
	if hud:
		hud.bind(w)

func is_open() -> bool:
	return window_node != null and window_node.is_window_open()

func open_gui(tab: String = "", rack: int = -1) -> void:
	if tab != "":
		sel_tab = tab
	if rack >= 0:
		sel_rack = clampi(rack, 0, 17)
	if panels:
		panels.sel_rack = sel_rack
	window_node.open_tab(sel_tab)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild_panel()

func close_gui() -> void:
	if not is_open():
		return
	window_node.set_window_open(false)
	_after_close()

func _after_close() -> void:
	if world_ref and world_ref.has_method("unseat"):
		world_ref.unseat()
	if world_ref and str(world_ref.get("mode")) == "walk":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _goto_tab(tab: String) -> void:
	window_node.open_tab(tab)

func _on_tab_selected(tab: String) -> void:
	sel_tab = tab
	_rebuild_panel()

func _rebuild_panel() -> void:
	if not _built or not is_open():
		return
	if panels:
		panels.sel_rack = sel_rack
	var box = window_node.clear_content()
	if panels:
		panels.build_panel(sel_tab, box)
	window_node.refresh_chrome()

func _on_reset() -> void:
	Sim.reset_fresh()
	Sim.save()
	if world_ref and world_ref.has_method("sync_slots"):
		world_ref.sync_slots()
	push_log("Новая игра: гараж, $12 000, две стартовые стойки. Удачи, оператор.", "#ffb454")
	refresh_all()
	toast("Игра сброшена")

func push_log(msg: String, color: String = "") -> void:
	if hud:
		hud.push_log(msg, color)

func toast(msg: String) -> void:
	if hud:
		hud.toast(msg)

func set_prompt(t: String) -> void:
	if hud:
		hud.set_prompt(t)

func refresh_all() -> void:
	if not _built:
		return
	if hud:
		hud.sel_storage_idx = sel_storage_idx
		hud.refresh_all()
	if is_open():
		window_node.refresh_chrome()
		_rebuild_panel()

func refresh_top() -> void:
	if hud:
		hud.refresh_top()

func _process(delta: float) -> void:
	if not _built:
		return
	_acc_lap += delta
	if _acc_lap >= 0.8:
		_acc_lap = 0.0
		if is_open() and sel_tab in ["home", "models", "orders", "lab"]:
			var focus = get_viewport().gui_get_focus_owner()
			if focus is LineEdit or focus is TextEdit:
				return
			_rebuild_panel()
