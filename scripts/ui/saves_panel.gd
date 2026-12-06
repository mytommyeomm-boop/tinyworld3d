class_name SavesPanel
extends VBoxContainer
## Lists saved worlds with load / (overwrite) / rename / delete. Used by menu and sandbox.

signal load_requested(slot: String)
signal save_requested(slot: String, display_name: String)

var dialog_host: Control
var _allow_save: bool = false
var _name_edit: LineEdit
var _list: VBoxContainer


func setup(allow_save: bool, host: Control) -> void:
    _allow_save = allow_save
    dialog_host = host
    add_theme_constant_override("separation", 10)
    if allow_save:
        var row := HBoxContainer.new()
        add_child(row)
        _name_edit = LineEdit.new()
        _name_edit.placeholder_text = "New world name"
        _name_edit.max_length = 28
        _name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        _name_edit.custom_minimum_size = Vector2(0, 56)
        row.add_child(_name_edit)
        var b := UiTheme.button("SAVE NEW", true)
        b.custom_minimum_size = Vector2(130, 56)
        b.pressed.connect(_on_save_new)
        row.add_child(b)
    var sc := ScrollContainer.new()
    sc.custom_minimum_size = Vector2(0, 260)
    sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(sc)
    _list = VBoxContainer.new()
    _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sc.add_child(_list)
    refresh()


func refresh() -> void:
    for c in _list.get_children():
        _list.remove_child(c)
        c.queue_free()
    var saves := SaveManager.list_saves()
    if saves.is_empty():
        var l := Label.new()
        l.text = "No saved worlds yet."
        _list.add_child(l)
        return
    for s in saves:
        _list.add_child(_make_row(s))


func _make_row(s: Dictionary) -> Control:
    var row := HBoxContainer.new()
    var slot: String = s["slot"]
    var is_auto := slot == SaveManager.AUTOSAVE_SLOT
    var world_name: String = WorldBuilder.INFO.get(s["world"], {"name": "?"})["name"]
    var l := Label.new()
    l.text = "%s  (%s, %d obj)" % [s["name"], world_name, s["count"]]
    l.add_theme_font_size_override("font_size", 18)
    l.clip_text = true
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    l.custom_minimum_size = Vector2(120, 0)
    row.add_child(l)
    var disp: String = s["name"]
    row.add_child(_small("LOAD", _emit_load.bind(slot)))
    if _allow_save and not is_auto:
        row.add_child(_small("SAVE", _emit_save.bind(slot, disp)))
    if not is_auto:
        row.add_child(_small("RENAME", _ask_rename.bind(slot, disp)))
    row.add_child(_small("DELETE", _ask_delete.bind(slot, disp)))
    return row


func _emit_load(slot: String) -> void:
    load_requested.emit(slot)


func _emit_save(slot: String, disp: String) -> void:
    save_requested.emit(slot, disp)


func _ask_rename(slot: String, disp: String) -> void:
    UiDialogs.prompt(dialog_host, "Rename world", disp, _do_rename.bind(slot))


func _do_rename(new_name: String, slot: String) -> void:
    SaveManager.rename_world(slot, new_name)
    refresh()


func _ask_delete(slot: String, disp: String) -> void:
    UiDialogs.confirm(dialog_host, "Delete \"%s\"?" % disp, _do_delete.bind(slot), "DELETE")


func _do_delete(slot: String) -> void:
    SaveManager.delete_world(slot)
    refresh()


func _small(text: String, cb: Callable) -> Button:
    var b := UiTheme.button(text, true)
    b.custom_minimum_size = Vector2(76, 52)
    b.pressed.connect(GameSettings.play_click)
    b.pressed.connect(cb)
    return b


func _on_save_new() -> void:
    var n := _name_edit.text.strip_edges()
    if n == "":
        n = "World %d" % (SaveManager.list_saves().size() + 1)
    save_requested.emit("", n)
