extends Control
## Main menu: SANDBOX / WORLDS / SETTINGS (+ CONTINUE when an auto-save exists).

const SANDBOX_SCENE := "res://scenes/sandbox.tscn"

var _panels: Dictionary = {}
var _content: Control
var _settings_box: VBoxContainer


func _ready() -> void:
    theme = UiTheme.build()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_background()
    _build_menu()
    _build_content()
    _show_panel("home")
    modulate.a = 0.0
    create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        get_tree().quit()


func _build_background() -> void:
    var bg := ColorRect.new()
    bg.color = UiTheme.BG
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    # Pixel-block decoration along the bottom, gently bobbing.
    var colors := [UiTheme.ORANGE, UiTheme.CYAN, Color(0.4, 0.8, 0.25), Color(0.95, 0.3, 0.7), UiTheme.ORANGE, UiTheme.CYAN]
    for i in colors.size():
        var r := ColorRect.new()
        r.color = colors[i]
        r.size = Vector2(36, 36)
        r.position = Vector2(60 + i * 56, 650)
        r.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(r)
        var tw := r.create_tween().set_loops()
        tw.tween_property(r, "position:y", 636.0, 0.8 + i * 0.1).set_trans(Tween.TRANS_SINE)
        tw.tween_property(r, "position:y", 650.0, 0.8 + i * 0.1).set_trans(Tween.TRANS_SINE)


func _build_menu() -> void:
    var col := VBoxContainer.new()
    col.position = Vector2(50, 40)
    col.add_theme_constant_override("separation", 6)
    add_child(col)
    var title := Label.new()
    title.text = "TINYWORLD"
    title.add_theme_font_size_override("font_size", 60)
    title.add_theme_color_override("font_color", UiTheme.ORANGE)
    col.add_child(title)
    var sub := Label.new()
    sub.text = "3D PHYSICS SANDBOX"
    sub.add_theme_font_size_override("font_size", 26)
    sub.add_theme_color_override("font_color", UiTheme.CYAN)
    col.add_child(sub)
    var gap := Control.new()
    gap.custom_minimum_size = Vector2(0, 24)
    col.add_child(gap)

    var b := UiTheme.menu_button("SANDBOX", true)
    b.pressed.connect(_on_click)
    b.pressed.connect(_start.bind("flat_yard", ""))
    col.add_child(b)
    if SaveManager.exists(SaveManager.AUTOSAVE_SLOT):
        var c := UiTheme.menu_button("CONTINUE", false)
        c.pressed.connect(_on_click)
        c.pressed.connect(_start.bind("", SaveManager.AUTOSAVE_SLOT))
        col.add_child(c)
    var w := UiTheme.menu_button("WORLDS", false)
    w.pressed.connect(_on_click)
    w.pressed.connect(_show_panel.bind("worlds"))
    col.add_child(w)
    var s := UiTheme.menu_button("SETTINGS", false)
    s.pressed.connect(_on_click)
    s.pressed.connect(_show_panel.bind("settings"))
    col.add_child(s)

    var ver := Label.new()
    ver.text = "v0.1.0 MVP"
    ver.position = Vector2(50, 690)
    ver.modulate = Color(1, 1, 1, 0.5)
    add_child(ver)


func _build_content() -> void:
    _content = Control.new()
    _content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _content.offset_left = 470
    _content.offset_top = 40
    _content.offset_right = -40
    _content.offset_bottom = -40
    _content.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_content)
    _panels["home"] = _make_home()
    _panels["worlds"] = _make_worlds()
    _panels["settings"] = _make_settings()
    for k in _panels:
        _content.add_child(_panels[k])


func _panel() -> PanelContainer:
    var p := PanelContainer.new()
    p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    p.visible = false
    return p


func _show_panel(name_: String) -> void:
    for k in _panels:
        _panels[k].visible = (k == name_)
    var p: Control = _panels[name_]
    p.modulate.a = 0.0
    p.create_tween().tween_property(p, "modulate:a", 1.0, 0.15)
    if name_ == "worlds":
        _refresh_saves()


func _on_click() -> void:
    GameSettings.play_click()


func _start(world: String, slot: String) -> void:
    GameSettings.pending_world = world if world != "" else "flat_yard"
    GameSettings.pending_load = slot
    get_tree().change_scene_to_file(SANDBOX_SCENE)


# ---------------------------------------------------------------- panels

func _make_home() -> PanelContainer:
    var p := _panel()
    var l := Label.new()
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.text = "HOW TO PLAY\n\n- Open LIBRARY, tap an item to spawn it.\n- Drag an object to move it (LIFT tool = up/down).\n- One finger on empty space: orbit. Two fingers: pan + pinch zoom.\n- Tap to select, then use the bottom bar: turn, size, freeze, clone, delete.\n- Long-press an object for more options.\n- CONNECT tool: tap two objects to join them with a rope, spring, hinge or weld.\n- PAUSE / RESTART / SLOW control the simulation. Worlds auto-save every 30 s."
    l.size_flags_vertical = Control.SIZE_EXPAND_FILL
    p.add_child(l)
    return p


func _make_worlds() -> PanelContainer:
    var p := _panel()
    var v := VBoxContainer.new()
    p.add_child(v)
    var h := Label.new()
    h.text = "CHOOSE AN ENVIRONMENT"
    h.add_theme_color_override("font_color", UiTheme.ORANGE)
    v.add_child(h)
    var row := HBoxContainer.new()
    v.add_child(row)
    for id in WorldBuilder.ORDER:
        var info: Dictionary = WorldBuilder.INFO[id]
        var c: Color = info["color"]
        var b := Button.new()
        b.text = "%s\n\n%s" % [info["name"], info["desc"]]
        b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        b.focus_mode = Control.FOCUS_NONE
        b.custom_minimum_size = Vector2(190, 170)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.add_theme_font_size_override("font_size", 18)
        b.add_theme_stylebox_override("normal", UiTheme.box(c.darkened(0.55), c, 3, 4, 10))
        b.add_theme_stylebox_override("hover", UiTheme.box(c.darkened(0.4), UiTheme.CYAN, 3, 4, 10))
        b.add_theme_stylebox_override("pressed", UiTheme.box(c, UiTheme.ORANGE, 3, 4, 10))
        b.pressed.connect(_on_click)
        b.pressed.connect(_start.bind(id, ""))
        row.add_child(b)
    var h2 := Label.new()
    h2.text = "SAVED WORLDS"
    h2.add_theme_color_override("font_color", UiTheme.ORANGE)
    v.add_child(h2)
    var sp := SavesPanel.new()
    sp.name = "Saves"
    sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
    v.add_child(sp)
    sp.setup(false, self)
    sp.load_requested.connect(_on_load_slot)
    return p


func _on_load_slot(slot: String) -> void:
    _start("", slot)


func _refresh_saves() -> void:
    var sp := _panels["worlds"].find_child("Saves", true, false) as SavesPanel
    if sp != null:
        sp.refresh()


func _make_settings() -> PanelContainer:
    var p := _panel()
    var sc := ScrollContainer.new()
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    p.add_child(sc)
    _settings_box = VBoxContainer.new()
    _settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sc.add_child(_settings_box)
    _fill_settings()
    return p


func _fill_settings() -> void:
    for c in _settings_box.get_children():
        _settings_box.remove_child(c)
        c.queue_free()
    var h := Label.new()
    h.text = "SETTINGS"
    h.add_theme_color_override("font_color", UiTheme.ORANGE)
    _settings_box.add_child(h)
    _choice("Graphics quality", "quality", ["LOW", "MEDIUM", "HIGH"], [0, 1, 2])
    _choice("Shadow quality", "shadows", ["OFF", "LOW", "HIGH"], [0, 1, 2])
    _choice("FPS limit", "fps", ["30", "60"], [30, 60])
    _choice("Object limit", "object_limit", ["50", "100", "150", "300"], [50, 100, 150, 300])
    _slider("Sound volume", "volume", 0.0, 1.0, 0.05)
    _slider("Control sensitivity", "sensitivity", 0.3, 2.0, 0.1)
    var r := UiTheme.button("RESET DEFAULTS", true)
    r.custom_minimum_size = Vector2(240, 52)
    r.pressed.connect(_on_reset)
    _settings_box.add_child(r)


func _on_reset() -> void:
    GameSettings.reset_defaults()
    _fill_settings()


func _choice(label: String, key: String, names: Array, values: Array) -> void:
    var row := HBoxContainer.new()
    _settings_box.add_child(row)
    var l := Label.new()
    l.text = label
    l.custom_minimum_size = Vector2(250, 0)
    row.add_child(l)
    var grp := ButtonGroup.new()
    var cur = GameSettings.get_value(key)
    for i in names.size():
        var b := UiTheme.button(names[i], true)
        b.toggle_mode = true
        b.button_group = grp
        b.custom_minimum_size = Vector2(88, 52)
        b.button_pressed = (values[i] == cur)
        b.pressed.connect(_on_choice.bind(key, values[i]))
        row.add_child(b)


func _on_choice(key: String, value) -> void:
    GameSettings.play_click()
    GameSettings.set_value(key, value)


func _slider(label: String, key: String, lo: float, hi: float, step: float) -> void:
    var row := HBoxContainer.new()
    _settings_box.add_child(row)
    var l := Label.new()
    l.text = label
    l.custom_minimum_size = Vector2(250, 0)
    row.add_child(l)
    var s := HSlider.new()
    s.min_value = lo
    s.max_value = hi
    s.step = step
    s.value = float(GameSettings.get_value(key))
    s.custom_minimum_size = Vector2(320, 44)
    s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    s.value_changed.connect(_on_slider.bind(key))
    row.add_child(s)


func _on_slider(value: float, key: String) -> void:
    GameSettings.set_value(key, value)
