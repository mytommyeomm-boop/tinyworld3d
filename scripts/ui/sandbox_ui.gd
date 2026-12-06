class_name SandboxUI
extends CanvasLayer
## In-game touch UI: collapsible library (left), editing tools (top), simulation controls (right),
## contextual object controls (bottom). Everything is built in code.

signal spawn_requested(id: String)
signal tool_selected(tool_id: int)
signal link_type_selected(type: String)
signal play_toggled
signal restart_requested
signal slow_requested
signal camera_reset_requested
signal save_requested(slot: String, display_name: String)
signal load_requested(slot: String)
signal clear_requested
signal menu_requested
signal rotate_requested(axis: Vector3, degrees: float)
signal scale_requested(delta: float)
signal freeze_requested
signal clone_requested
signal delete_requested
signal boost_requested
signal center_requested

const LIB_LEFT := 8.0
const LIB_RIGHT := 308.0

var _root: Control
var _blockers: Array = []
var _lib_toggle: Button
var _lib_panel: PanelContainer
var _grid: GridContainer
var _link_panel: PanelContainer
var _bottom_wrap: Control
var _bottom_panel: PanelContainer
var _freeze_btn: Button
var _boost_btn: Button
var _play_btn: Button
var _slow_btn: Button
var _count_label: Label
var _hint: Label
var _hint_tween: Tween
var _popup: PanelContainer
var _popup_freeze: Button
var _category: String = "Characters"


func _ready() -> void:
    layer = 5
    _root = Control.new()
    _root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root.theme = UiTheme.build()
    add_child(_root)
    _build_library()
    _build_top()
    _build_right()
    _build_bottom()
    _build_popup()
    _build_hint()
    show_category(_category)
    set_selection(null)


# ---------------------------------------------------------------- public API

func is_over_ui(pos: Vector2) -> bool:
    if not get_tree().get_nodes_in_group("modal").is_empty():
        return true
    for c in _blockers:
        var ctl := c as Control
        if ctl != null and is_instance_valid(ctl) and ctl.is_visible_in_tree() and ctl.get_global_rect().has_point(pos):
            return true
    return false


func set_playing(p: bool) -> void:
    _play_btn.text = "PAUSE" if p else "PLAY"


func set_slow_label(v: float) -> void:
    _slow_btn.text = "SLOW %sx" % str(v)


func set_count(n: int, limit: int) -> void:
    _count_label.text = "%d/%d" % [n, limit]


func show_hint(text: String) -> void:
    _hint.text = text
    _hint.modulate.a = 1.0
    if _hint_tween != null:
        _hint_tween.kill()
    _hint_tween = create_tween()
    _hint_tween.tween_interval(2.8)
    _hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.5)


func set_selection(obj) -> void:
    _popup.visible = false
    var has := obj != null and is_instance_valid(obj)
    if has:
        _freeze_btn.text = "THAW" if obj.user_frozen else "FREEZE"
        _boost_btn.visible = obj.def["behavior"] == "vehicle"
        if not _bottom_wrap.visible:
            _bottom_wrap.modulate.a = 0.0
            _bottom_wrap.visible = true
            create_tween().tween_property(_bottom_wrap, "modulate:a", 1.0, 0.15)
    else:
        _bottom_wrap.visible = false


func show_popup(obj, pos: Vector2) -> void:
    if obj == null or not is_instance_valid(obj):
        return
    _popup_freeze.text = "THAW" if obj.user_frozen else "FREEZE"
    _popup.visible = true
    var sz := _popup.get_combined_minimum_size()
    var vs := get_viewport().get_visible_rect().size
    _popup.size = sz
    _popup.position = Vector2(clampf(pos.x, 8.0, vs.x - sz.x - 8.0), clampf(pos.y, 8.0, vs.y - sz.y - 8.0))


func open_saves() -> void:
    var parts := UiDialogs.custom(_root, "SAVE / LOAD WORLDS", 680.0)
    var modal: Control = parts[0]
    var v: VBoxContainer = parts[1]
    var sp := SavesPanel.new()
    v.add_child(sp)
    sp.setup(true, _root)
    sp.load_requested.connect(_on_saves_load.bind(modal))
    sp.save_requested.connect(_on_saves_save.bind(modal))
    var close := UiTheme.button("CLOSE")
    close.pressed.connect(UiDialogs.close.bind(modal))
    v.add_child(close)


func confirm(text: String, on_yes: Callable, yes_text: String = "YES") -> void:
    UiDialogs.confirm(_root, text, on_yes, yes_text)


func show_category(cat: String) -> void:
    _category = cat
    for ch in _grid.get_children():
        _grid.remove_child(ch)
        ch.queue_free()
    for id in ObjectCatalog.ids_in(cat):
        var d: Dictionary = ObjectCatalog.get_def(id)
        var accent: Color = (d["parts"][0] as Dictionary)["c"]
        var b := UiTheme.item_button(d["name"], accent)
        b.pressed.connect(GameSettings.play_click)
        b.pressed.connect(_on_item.bind(id))
        _grid.add_child(b)


# ---------------------------------------------------------------- builders

func _reg(c: Control) -> void:
    _blockers.append(c)


func _build_library() -> void:
    _lib_toggle = UiTheme.button("LIBRARY", true)
    _lib_toggle.toggle_mode = true
    _lib_toggle.button_pressed = true
    _lib_toggle.position = Vector2(8, 8)
    _lib_toggle.custom_minimum_size = Vector2(130, 52)
    _lib_toggle.toggled.connect(_on_lib_toggled)
    _root.add_child(_lib_toggle)
    _reg(_lib_toggle)

    _lib_panel = PanelContainer.new()
    _lib_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
    _lib_panel.offset_left = LIB_LEFT
    _lib_panel.offset_right = LIB_RIGHT
    _lib_panel.offset_top = 68
    _lib_panel.offset_bottom = -8
    _root.add_child(_lib_panel)
    _reg(_lib_panel)

    var v := VBoxContainer.new()
    _lib_panel.add_child(v)
    var cats := GridContainer.new()
    cats.columns = 3
    v.add_child(cats)
    var grp := ButtonGroup.new()
    for c in ObjectCatalog.CATEGORIES:
        var b := UiTheme.button(ObjectCatalog.SHORT_NAMES[c], true)
        b.toggle_mode = true
        b.button_group = grp
        b.button_pressed = (c == _category)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.pressed.connect(GameSettings.play_click)
        b.pressed.connect(show_category.bind(c))
        cats.add_child(b)
    var sc := ScrollContainer.new()
    sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    v.add_child(sc)
    _grid = GridContainer.new()
    _grid.columns = 2
    _grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sc.add_child(_grid)


func _build_top() -> void:
    var wrap := CenterContainer.new()
    wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
    wrap.offset_top = 8
    wrap.offset_bottom = 150
    wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root.add_child(wrap)
    var col := VBoxContainer.new()
    col.mouse_filter = Control.MOUSE_FILTER_IGNORE
    wrap.add_child(col)

    var bar := PanelContainer.new()
    col.add_child(bar)
    _reg(bar)
    var row := HBoxContainer.new()
    bar.add_child(row)
    var grp := ButtonGroup.new()
    var tools := [["MOVE", ObjectManipulator.Tool.MOVE], ["LIFT", ObjectManipulator.Tool.LIFT],
        ["CONNECT", ObjectManipulator.Tool.CONNECT]]
    for t in tools:
        var b := UiTheme.button(t[0], true)
        b.toggle_mode = true
        b.button_group = grp
        b.button_pressed = (t[1] == ObjectManipulator.Tool.MOVE)
        b.custom_minimum_size = Vector2(104, 52)
        b.pressed.connect(GameSettings.play_click)
        b.pressed.connect(_on_tool_pressed.bind(t[1]))
        row.add_child(b)
    _count_label = Label.new()
    _count_label.text = "0/0"
    _count_label.custom_minimum_size = Vector2(80, 0)
    _count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _count_label.add_theme_color_override("font_color", UiTheme.CYAN)
    row.add_child(_count_label)

    _link_panel = PanelContainer.new()
    _link_panel.visible = false
    _link_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    col.add_child(_link_panel)
    _reg(_link_panel)
    var lrow := HBoxContainer.new()
    _link_panel.add_child(lrow)
    var lgrp := ButtonGroup.new()
    var kinds := [["ROPE", "rope"], ["SPRING", "spring"], ["HINGE", "pin"], ["WELD", "weld"]]
    for k in kinds:
        var b := UiTheme.button(k[0], true)
        b.toggle_mode = true
        b.button_group = lgrp
        b.button_pressed = (k[1] == "rope")
        b.custom_minimum_size = Vector2(96, 48)
        b.pressed.connect(GameSettings.play_click)
        b.pressed.connect(_on_link_pressed.bind(k[1]))
        lrow.add_child(b)


func _build_right() -> void:
    var p := PanelContainer.new()
    p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    p.offset_left = -168
    p.offset_right = -8
    p.offset_top = 8
    p.offset_bottom = 8
    _root.add_child(p)
    _reg(p)
    var v := VBoxContainer.new()
    p.add_child(v)
    _play_btn = _action("PAUSE", play_toggled)
    v.add_child(_play_btn)
    v.add_child(_action("RESTART", restart_requested))
    _slow_btn = _action("SLOW 1.0x", slow_requested)
    v.add_child(_slow_btn)
    v.add_child(_action("CAMERA", camera_reset_requested))
    var save := UiTheme.button("SAVE/LOAD", true)
    save.pressed.connect(GameSettings.play_click)
    save.pressed.connect(open_saves)
    v.add_child(save)
    v.add_child(_action("CLEAR", clear_requested))
    v.add_child(_action("MENU", menu_requested))


func _action(text: String, sig: Signal) -> Button:
    var b := UiTheme.button(text, true)
    b.pressed.connect(GameSettings.play_click)
    b.pressed.connect(_emit_signal.bind(sig))
    return b


func _emit_signal(sig: Signal) -> void:
    sig.emit()


func _build_bottom() -> void:
    _bottom_wrap = CenterContainer.new()
    _bottom_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    _bottom_wrap.offset_left = 316
    _bottom_wrap.offset_right = -176
    _bottom_wrap.offset_top = -80
    _bottom_wrap.offset_bottom = -8
    _bottom_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root.add_child(_bottom_wrap)
    _bottom_panel = PanelContainer.new()
    _bottom_wrap.add_child(_bottom_panel)
    _reg(_bottom_panel)
    var row := HBoxContainer.new()
    _bottom_panel.add_child(row)
    row.add_child(_ctx("TURN-", rotate_requested, [Vector3.UP, -45.0]))
    row.add_child(_ctx("TURN+", rotate_requested, [Vector3.UP, 45.0]))
    row.add_child(_ctx("TILT", rotate_requested, [Vector3.RIGHT, 45.0]))
    row.add_child(_ctx("SIZE-", scale_requested, [-0.25]))
    row.add_child(_ctx("SIZE+", scale_requested, [0.25]))
    _freeze_btn = _ctx("FREEZE", freeze_requested, [])
    row.add_child(_freeze_btn)
    row.add_child(_ctx("CLONE", clone_requested, []))
    row.add_child(_ctx("DELETE", delete_requested, []))
    _boost_btn = _ctx("BOOST", boost_requested, [])
    row.add_child(_boost_btn)


func _ctx(text: String, sig: Signal, args: Array) -> Button:
    var b := UiTheme.button(text, true)
    b.custom_minimum_size = Vector2(72, 52)
    b.pressed.connect(GameSettings.play_click)
    b.pressed.connect(_emit_with.bind(sig, args))
    return b


func _emit_with(sig: Signal, args: Array) -> void:
    match args.size():
        0:
            sig.emit()
        1:
            sig.emit(args[0])
        _:
            sig.emit(args[0], args[1])


func _build_popup() -> void:
    _popup = PanelContainer.new()
    _popup.visible = false
    _root.add_child(_popup)
    _reg(_popup)
    var v := VBoxContainer.new()
    _popup.add_child(v)
    _popup_freeze = _popup_btn("FREEZE", freeze_requested)
    v.add_child(_popup_freeze)
    v.add_child(_popup_btn("CLONE", clone_requested))
    v.add_child(_popup_btn("DELETE", delete_requested))
    v.add_child(_popup_btn("FOCUS CAMERA", center_requested))
    var close := UiTheme.button("CLOSE", true)
    close.custom_minimum_size = Vector2(190, 52)
    close.pressed.connect(_hide_popup)
    v.add_child(close)


func _popup_btn(text: String, sig: Signal) -> Button:
    var b := UiTheme.button(text, true)
    b.custom_minimum_size = Vector2(190, 52)
    b.pressed.connect(GameSettings.play_click)
    b.pressed.connect(_emit_signal.bind(sig))
    b.pressed.connect(_hide_popup)
    return b


func _hide_popup() -> void:
    _popup.visible = false


func _build_hint() -> void:
    var wrap := CenterContainer.new()
    wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    wrap.offset_top = -132
    wrap.offset_bottom = -90
    wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _root.add_child(wrap)
    _hint = Label.new()
    _hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hint.add_theme_constant_override("outline_size", 8)
    _hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
    _hint.modulate.a = 0.0
    wrap.add_child(_hint)


# ---------------------------------------------------------------- handlers

func _input(event: InputEvent) -> void:
    if _popup != null and _popup.visible and event is InputEventScreenTouch and event.pressed:
        if not _popup.get_global_rect().has_point(event.position):
            _popup.visible = false


func _on_item(id: String) -> void:
    spawn_requested.emit(id)


func _on_tool_pressed(t: int) -> void:
    _link_panel.visible = (t == ObjectManipulator.Tool.CONNECT)
    tool_selected.emit(t)


func _on_link_pressed(t: String) -> void:
    link_type_selected.emit(t)


func _on_saves_load(slot: String, modal: Control) -> void:
    UiDialogs.close(modal)
    load_requested.emit(slot)


func _on_saves_save(slot: String, display_name: String, modal: Control) -> void:
    UiDialogs.close(modal)
    save_requested.emit(slot, display_name)


func _on_lib_toggled(open: bool) -> void:
    var tw := create_tween().set_parallel(true)
    if open:
        _lib_panel.visible = true
        _lib_panel.offset_left = -LIB_RIGHT
        _lib_panel.offset_right = 0.0
        tw.tween_property(_lib_panel, "offset_left", LIB_LEFT, 0.18)
        tw.tween_property(_lib_panel, "offset_right", LIB_RIGHT, 0.18)
    else:
        tw.tween_property(_lib_panel, "offset_left", -LIB_RIGHT, 0.18)
        tw.tween_property(_lib_panel, "offset_right", 0.0, 0.18)
        tw.chain().tween_callback(_hide_library)


func _hide_library() -> void:
    if not _lib_toggle.button_pressed:
        _lib_panel.visible = false
