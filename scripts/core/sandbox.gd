extends Node3D
## Sandbox scene root: wires managers together. Each system lives in its own module.

var world_id: String = "flat_yard"
var spawn: SpawnManager
var joints: JointManager
var phys: PhysicsManager
var cam: CameraController
var manip: ObjectManipulator
var ui: SandboxUI

var _world_root: Node3D
var _objects_root: Node3D
var _changed: bool = false
var _load_error: String = ""


func _ready() -> void:
    _objects_root = Node3D.new()
    _objects_root.name = "Objects"
    add_child(_objects_root)

    spawn = SpawnManager.new()
    spawn.name = "SpawnManager"
    spawn.container = _objects_root
    add_child(spawn)

    joints = JointManager.new()
    joints.name = "JointManager"
    joints.container = _objects_root
    joints.spawn = spawn
    add_child(joints)

    phys = PhysicsManager.new()
    phys.name = "PhysicsManager"
    phys.spawn = spawn
    phys.joints = joints
    add_child(phys)

    cam = CameraController.new()
    cam.name = "CameraController"
    add_child(cam)

    ui = SandboxUI.new()
    ui.name = "SandboxUI"
    add_child(ui)

    manip = ObjectManipulator.new()
    manip.name = "ObjectManipulator"
    manip.cam = cam
    manip.spawn = spawn
    manip.joints = joints
    manip.is_blocked = ui.is_over_ui
    add_child(manip)

    _wire()

    var slot := GameSettings.pending_load
    var wanted := GameSettings.pending_world
    GameSettings.pending_load = ""
    var loaded := false
    if slot != "":
        var res := SaveManager.load_world(slot)
        if res["ok"]:
            restore(res["data"])
            loaded = true
            if res["skipped"] > 0:
                ui.show_hint("Loaded (%d invalid objects skipped)" % res["skipped"])
        else:
            _load_error = res["error"]
    if not loaded:
        _build_world(wanted if WorldBuilder.INFO.has(wanted) else "flat_yard")
        if _load_error != "":
            ui.show_hint("Could not load: %s" % _load_error)
        else:
            ui.show_hint("Pick an object from the LIBRARY to spawn it")
    _changed = false
    _update_count()
    ui.set_playing(true)

    var t := Timer.new()
    t.wait_time = 30.0
    t.autostart = true
    t.timeout.connect(autosave)
    add_child(t)


func _exit_tree() -> void:
    Engine.time_scale = 1.0


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
        autosave()
    elif what == NOTIFICATION_WM_GO_BACK_REQUEST and ui != null:
        _on_menu_pressed()


func _wire() -> void:
    ui.spawn_requested.connect(_on_spawn)
    ui.tool_selected.connect(manip.set_tool)
    ui.link_type_selected.connect(_on_link_type)
    ui.play_toggled.connect(_on_play)
    ui.restart_requested.connect(_on_restart)
    ui.slow_requested.connect(_on_slow)
    ui.camera_reset_requested.connect(cam.reset_view)
    ui.save_requested.connect(_on_save)
    ui.load_requested.connect(_on_load)
    ui.clear_requested.connect(_on_clear_pressed)
    ui.menu_requested.connect(_on_menu_pressed)
    ui.rotate_requested.connect(_on_rotate)
    ui.scale_requested.connect(_on_scale)
    ui.freeze_requested.connect(_on_freeze)
    ui.clone_requested.connect(_on_clone)
    ui.delete_requested.connect(_on_delete)
    ui.boost_requested.connect(_on_boost)
    ui.center_requested.connect(_on_center)
    manip.selection_changed.connect(ui.set_selection)
    manip.long_pressed.connect(ui.show_popup)
    manip.hint.connect(ui.show_hint)
    spawn.object_spawned.connect(_on_spawned)
    spawn.object_removed.connect(_on_removed)
    spawn.limit_reached.connect(_on_limit)


# ---------------------------------------------------------------- world

func _build_world(id: String) -> void:
    if _world_root != null:
        remove_child(_world_root)
        _world_root.free()
    world_id = id
    _world_root = Node3D.new()
    _world_root.name = "World"
    add_child(_world_root)
    move_child(_world_root, 0)
    WorldBuilder.build(id, _world_root)


func clear_world() -> void:
    manip.select(null)
    joints.clear()
    spawn.clear_all()


func serialize() -> Dictionary:
    var objs: Array = []
    for o in spawn.objects:
        if is_instance_valid(o):
            objs.append(o.to_dict())
    return {"world": world_id, "objects": objs, "links": joints.to_array(), "camera": cam.get_state()}


## data must come from SaveManager.validate().
func restore(data: Dictionary) -> void:
    clear_world()
    if data["world"] != world_id or _world_root == null:
        _build_world(data["world"])
    phys.set_playing(true)
    for e in data["objects"]:
        var r: Array = e["rot"]
        var p: Array = e["pos"]
        var q := Quaternion(r[0], r[1], r[2], r[3]).normalized()
        var xf := Transform3D(Basis(q), Vector3(p[0], p[1], p[2]))
        spawn.spawn(e["type"], xf, float(e["scale"]), 1 if e["frozen"] else 0, int(e["uid"]), true)
    joints.restore(data["links"])
    cam.set_state(data["camera"])
    cam.snap_to_target()
    _changed = false
    _update_count()


func autosave(slot: String = SaveManager.AUTOSAVE_SLOT) -> int:
    if slot == SaveManager.AUTOSAVE_SLOT and not _changed:
        return OK
    var err := SaveManager.save_world(slot, "Auto-Save", serialize())
    if err == OK:
        _changed = false
    return err


# ---------------------------------------------------------------- handlers

func _update_count() -> void:
    ui.set_count(spawn.count(), int(GameSettings.get_value("object_limit")))


func _on_spawned(_o) -> void:
    _changed = true
    _update_count()


func _on_removed(o) -> void:
    manip.on_removed(o)
    joints.remove_for(o)
    _changed = true
    _update_count()


func _on_limit() -> void:
    ui.show_hint("Object limit reached (%d). Raise it in Settings." % int(GameSettings.get_value("object_limit")))


func _on_spawn(id: String) -> void:
    var p := Vector3(cam.focus.x + randf_range(-0.7, 0.7), 3.0, cam.focus.z + randf_range(-0.7, 0.7))
    var o := spawn.spawn(id, Transform3D(Basis.IDENTITY, p))
    if o == null:
        return
    if o.user_frozen:
        o.global_position = Vector3(p.x, -o.bounds.position.y + 0.02, p.z)
        o.commit_home()
    manip.select(o)


func _on_link_type(t: String) -> void:
    manip.connect_type = t
    manip.set_tool(manip.current_tool)


func _on_play() -> void:
    phys.set_playing(not phys.playing)
    ui.set_playing(phys.playing)


func _on_restart() -> void:
    phys.restart()
    ui.set_playing(true)
    ui.show_hint("Simulation restarted")


func _on_slow() -> void:
    ui.set_slow_label(phys.cycle_slow())


func _on_save(slot: String, display_name: String) -> void:
    var s := slot if slot != "" else SaveManager.make_slot(display_name)
    var err := SaveManager.save_world(s, display_name, serialize())
    ui.show_hint("Saved \"%s\"" % display_name if err == OK else "Save failed (error %d)" % err)


func _on_load(slot: String) -> void:
    var res := SaveManager.load_world(slot)
    if not res["ok"]:
        ui.show_hint("Cannot load: %s" % res["error"])
        return
    restore(res["data"])
    ui.set_playing(true)
    ui.show_hint("World loaded")


func _on_clear_pressed() -> void:
    ui.confirm("Clear all objects from this world?", clear_world, "CLEAR")


func _on_menu_pressed() -> void:
    ui.confirm("Return to the main menu? The world is auto-saved.", _go_menu, "MENU")


func _go_menu() -> void:
    autosave()
    Engine.time_scale = 1.0
    get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_rotate(axis: Vector3, degrees: float) -> void:
    var o := manip.selected
    if o == null:
        return
    o.rotate_step(axis, degrees)
    joints.refresh_for(o)


func _on_scale(delta: float) -> void:
    var o := manip.selected
    if o == null:
        return
    o.set_scale_factor(o.size_scale + delta)
    joints.refresh_for(o)
    ui.show_hint("Size x%.2f" % o.size_scale)


func _on_freeze() -> void:
    var o := manip.selected
    if o == null:
        return
    o.set_user_frozen(not o.user_frozen)
    ui.set_selection(o)
    ui.show_hint("Frozen" if o.user_frozen else "Unfrozen")


func _on_clone() -> void:
    var c := spawn.clone(manip.selected)
    if c != null:
        manip.select(c)


func _on_delete() -> void:
    if manip.selected != null:
        spawn.remove(manip.selected)


func _on_boost() -> void:
    if manip.selected != null:
        manip.selected.boost()


func _on_center() -> void:
    if manip.selected != null:
        cam.focus_on(manip.selected.global_position)
