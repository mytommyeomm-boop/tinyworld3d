class_name UiDialogs
extends RefCounted
## Modal dialogs built in code. Every modal joins group "modal" so touch input can be blocked.


static func custom(host: Control, title: String, width: float = 520.0) -> Array:
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_STOP
    root.add_to_group("modal")
    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.6)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(dim)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(center)
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(width, 0)
    center.add_child(panel)
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 14)
    panel.add_child(v)
    var lbl := Label.new()
    lbl.text = title
    lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lbl.add_theme_color_override("font_color", UiTheme.ORANGE)
    v.add_child(lbl)
    host.add_child(root)
    root.modulate.a = 0.0
    root.create_tween().tween_property(root, "modulate:a", 1.0, 0.12)
    return [root, v]


static func close(root: Control) -> void:
    if root != null and is_instance_valid(root):
        root.remove_from_group("modal")
        root.queue_free()


static func confirm(host: Control, text: String, on_yes: Callable, yes_text: String = "YES") -> void:
    var parts := custom(host, text, 520.0)
    var root: Control = parts[0]
    var v: VBoxContainer = parts[1]
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    v.add_child(row)
    var no := UiTheme.button("CANCEL")
    no.custom_minimum_size = Vector2(190, 58)
    var yes := UiTheme.button(yes_text)
    yes.custom_minimum_size = Vector2(190, 58)
    row.add_child(no)
    row.add_child(yes)
    no.pressed.connect(UiDialogs.close.bind(root))
    yes.pressed.connect(UiDialogs._confirmed.bind(root, on_yes))


static func prompt(host: Control, title: String, default_text: String, on_ok: Callable) -> void:
    var parts := custom(host, title, 560.0)
    var root: Control = parts[0]
    var v: VBoxContainer = parts[1]
    var le := LineEdit.new()
    le.text = default_text
    le.max_length = 28
    le.custom_minimum_size = Vector2(0, 58)
    v.add_child(le)
    var row := HBoxContainer.new()
    row.alignment = BoxContainer.ALIGNMENT_CENTER
    v.add_child(row)
    var no := UiTheme.button("CANCEL")
    no.custom_minimum_size = Vector2(190, 58)
    var ok := UiTheme.button("OK")
    ok.custom_minimum_size = Vector2(190, 58)
    row.add_child(no)
    row.add_child(ok)
    no.pressed.connect(UiDialogs.close.bind(root))
    ok.pressed.connect(UiDialogs._prompt_ok.bind(root, le, on_ok))


static func _confirmed(root: Control, on_yes: Callable) -> void:
    close(root)
    on_yes.call()


static func _prompt_ok(root: Control, le: LineEdit, on_ok: Callable) -> void:
    var t := le.text.strip_edges()
    if t == "":
        return
    close(root)
    on_ok.call(t)
