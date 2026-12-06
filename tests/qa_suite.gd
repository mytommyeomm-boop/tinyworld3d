extends Node
## Headless QA runner:  godot --headless --path . -s res://tests/run_tests.gd
## Writes QA/results/test_results.json and exits non-zero if any test fails.

var _results: Array = []
var _failed: int = 0


func _ready() -> void:
    # Watchdog: a hung test must fail the run, never hang CI.
    get_tree().create_timer(240.0).timeout.connect(_on_timeout)
    _run.call_deferred()


func _on_timeout() -> void:
    _check("Test run finished within 240 s", false, "watchdog timeout")
    _finish()


func _check(test_name: String, ok: bool, detail: String = "") -> void:
    _results.append({"test": test_name, "passed": ok, "detail": detail})
    if not ok:
        _failed += 1
    print("[%s] %s %s" % ["PASS" if ok else "FAIL", test_name, detail])


func _run() -> void:
    _test_scripts()
    _test_resource_refs()
    _test_catalog()
    _test_worlds()
    await _test_menu()
    await _test_sandbox()
    _test_save_system()
    _finish()


func _files(dir: String, ext: String) -> Array:
    var out: Array = []
    for f in DirAccess.get_files_at(dir):
        if f.ends_with(ext):
            out.append(dir.path_join(f))
    for d in DirAccess.get_directories_at(dir):
        if not d.begins_with("."):
            out.append_array(_files(dir.path_join(d), ext))
    return out


func _test_scripts() -> void:
    for p in _files("res://scripts", ".gd"):
        var s = load(p)
        _check("Script parses: " + p, s is Script and (s as Script).can_instantiate())


func _test_resource_refs() -> void:
    var rx := RegEx.new()
    rx.compile("path=\"(res://[^\"]+)\"")
    var bad: Array = []
    for ext in [".tscn", ".tres"]:
        for p in _files("res://", ext):
            for m in rx.search_all(FileAccess.get_file_as_string(p)):
                if not ResourceLoader.exists(m.get_string(1)):
                    bad.append("%s -> %s" % [p, m.get_string(1)])
    _check("No missing scene/resource references", bad.is_empty(), str(bad))
    var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
    _check("Main scene exists", ResourceLoader.exists(main_scene), main_scene)
    var auto := str(ProjectSettings.get_setting("autoload/GameSettings")).trim_prefix("*")
    _check("Autoload exists", ResourceLoader.exists(auto), auto)
    _check("Project icon exists", ResourceLoader.exists(str(ProjectSettings.get_setting("application/config/icon"))))


func _test_catalog() -> void:
    var ok := true
    var msg := ""
    for cat in ObjectCatalog.CATEGORIES:
        if ObjectCatalog.ids_in(cat).is_empty():
            ok = false
            msg += " empty:" + cat
    for id in ObjectCatalog.all_ids():
        var d := ObjectCatalog.get_def(id)
        if d["parts"].is_empty() or float(d["mass"]) <= 0.0:
            ok = false
            msg += " bad:" + id
    _check("Object catalog valid", ok, msg)


func _test_worlds() -> void:
    for id in WorldBuilder.ORDER:
        var n := Node3D.new()
        get_tree().root.add_child(n)
        WorldBuilder.build(id, n)
        _check("World builds: " + id, n.get_child_count() >= 3)
        n.free()


func _test_menu() -> void:
    var scn: PackedScene = load("res://scenes/main_menu.tscn")
    var n := scn.instantiate()
    get_tree().root.add_child(n)
    await get_tree().process_frame
    _check("Main menu scene loads", n.get_child_count() > 0)
    n.queue_free()
    await get_tree().process_frame


func _test_sandbox() -> void:
    GameSettings.pending_world = "flat_yard"
    GameSettings.pending_load = ""
    var scn: PackedScene = load("res://scenes/sandbox.tscn")
    var sb = scn.instantiate()
    get_tree().root.add_child(sb)
    await get_tree().process_frame
    await get_tree().process_frame
    _check("Sandbox scene loads", sb.spawn != null and sb.cam != null and sb.ui != null and sb.manip != null)

    # Spawning every catalog entry
    var all_ok := true
    for id in ObjectCatalog.all_ids():
        var o = sb.spawn.spawn(id, Transform3D(Basis.IDENTITY, Vector3(randf_range(-6, 6), 4, randf_range(-6, 6))), 1.0, -1, -1, true)
        if o == null:
            all_ok = false
    _check("Every catalog object spawns", all_ok)
    sb.spawn.clear_all()
    await get_tree().process_frame
    _check("Clear world removes all objects", sb.spawn.count() == 0)

    # Physics
    var o = sb.spawn.spawn("cube", Transform3D(Basis.IDENTITY, Vector3(0, 10, 0)))
    var y0: float = o.global_position.y
    for i in 40:
        await get_tree().physics_frame
    var y1: float = o.global_position.y
    _check("Physics simulation runs (object falls)", y1 < y0 - 0.5, "%.2f -> %.2f" % [y0, y1])
    sb.phys.set_playing(false)
    await get_tree().physics_frame
    var yp: float = o.global_position.y
    for i in 20:
        await get_tree().physics_frame
    _check("Pause freezes objects", absf(o.global_position.y - yp) < 0.001)
    sb.phys.set_playing(true)
    for i in 20:
        await get_tree().physics_frame
    _check("Resume continues simulation", o.global_position.y < yp - 0.1)
    sb.phys.restart()
    await get_tree().physics_frame
    _check("Restart returns object home", o.global_position.distance_to(Vector3(0, 10, 0)) < 0.6)

    # Manipulation
    sb.manip.select(o)
    _check("Select works", sb.manip.selected == o)
    var before: Basis = o.global_transform.basis
    o.rotate_step(Vector3.UP, 90.0)
    _check("Rotate works", not o.global_transform.basis.is_equal_approx(before))
    var m0: float = o.mass
    o.set_scale_factor(2.0)
    _check("Scale works", is_equal_approx(o.size_scale, 2.0) and o.mass > m0)
    o.set_user_frozen(true)
    _check("Freeze works", o.freeze)
    o.set_user_frozen(false)
    _check("Unfreeze works", not o.freeze)
    sb.phys.set_playing(false)
    var start: Vector3 = o.global_position
    for i in 30:
        sb.manip.drag_step(o, Vector3(5, 2, 0))
    _check("Drag moves object toward target", o.global_position.x > start.x + 1.0)
    sb.phys.set_playing(true)

    # Clone / delete
    var n0: int = sb.spawn.count()
    var c = sb.spawn.clone(o)
    _check("Clone works", c != null and sb.spawn.count() == n0 + 1)
    sb.spawn.remove(c)
    await get_tree().process_frame
    _check("Delete works", sb.spawn.count() == n0)

    # Joints
    sb.spawn.clear_all()
    var objs: Array = []
    for i in 5:
        objs.append(sb.spawn.spawn("crate", Transform3D(Basis.IDENTITY, Vector3(i * 2.0, 2, 0))))
    var linked: bool = sb.joints.connect_objects(objs[0], objs[1], "rope")
    linked = sb.joints.connect_objects(objs[1], objs[2], "spring") and linked
    linked = sb.joints.connect_objects(objs[2], objs[3], "pin") and linked
    linked = sb.joints.connect_objects(objs[3], objs[4], "weld") and linked
    _check("Rope/spring/hinge/weld connect", linked and sb.joints.links.size() == 4)
    for i in 30:
        await get_tree().physics_frame
    var finite := true
    for ob in objs:
        if not ob.global_position.is_finite():
            finite = false
    _check("Joined objects stay stable (finite)", finite)
    sb.spawn.remove(objs[1])
    await get_tree().process_frame
    _check("Deleting object removes its links", sb.joints.links.size() == 2)

    # Joint cleanup: no orphan rope beads / joints may survive deleting or clearing
    sb.clear_world()
    await get_tree().process_frame
    _check("Clear world leaves no orphan nodes", sb._objects_root.get_child_count() == 0,
        "children=%d" % sb._objects_root.get_child_count())
    var j: Array = []
    for i in 3:
        j.append(sb.spawn.spawn("crate", Transform3D(Basis.IDENTITY, Vector3(i * 2.5, 1, 0))))
    sb.joints.connect_objects(j[0], j[1], "rope")
    sb.joints.connect_objects(j[1], j[2], "spring")
    sb.joints.connect_objects(j[0], j[2], "pin")
    await get_tree().process_frame
    var nodes_before: int = sb._objects_root.get_child_count()
    sb.phys.restart()
    await get_tree().process_frame
    _check("Restart rebuilds joints without duplicating nodes",
        sb._objects_root.get_child_count() == nodes_before,
        "%d -> %d" % [nodes_before, sb._objects_root.get_child_count()])
    sb.spawn.remove(j[0])
    sb.spawn.remove(j[1])
    sb.spawn.remove(j[2])
    await get_tree().process_frame
    _check("Deleting all linked objects leaves no orphan nodes", sb._objects_root.get_child_count() == 0,
        "children=%d links=%d" % [sb._objects_root.get_child_count(), sb.joints.links.size()])

    # Object limit + slow motion
    var old_limit = GameSettings.values["object_limit"]
    GameSettings.values["object_limit"] = 3
    var limited: Array = []
    for i in 4:
        limited.append(sb.spawn.spawn("cube", Transform3D(Basis.IDENTITY, Vector3(i * 2.0, 1, 5))))
    _check("Object limit enforced", limited[2] != null and limited[3] == null)
    GameSettings.values["object_limit"] = old_limit
    sb.clear_world()
    await get_tree().process_frame
    _check("Slow motion changes time scale", is_equal_approx(sb.phys.cycle_slow(), 0.5) and is_equal_approx(Engine.time_scale, 0.5))
    sb.phys.reset_time()
    _check("Slow motion resets", is_equal_approx(Engine.time_scale, 1.0))

    # Touch controls (synthetic touch events through the real handlers)
    var crate = sb.spawn.spawn("crate", Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)))
    for i in 15:
        await get_tree().physics_frame
    await get_tree().process_frame
    var cpos: Vector2 = sb.cam.camera.unproject_position(crate.global_position)
    _check("UI blocks touches over panels", sb.ui.is_over_ui(Vector2(30, 30)))
    _touch(sb, 0, Vector2(30, 30), true)
    _check("Touch over UI is not handed to the 3D scene", sb.manip._touches.is_empty())
    _touch(sb, 0, Vector2(30, 30), false)
    _touch(sb, 0, cpos, true)
    _touch(sb, 0, cpos, false)
    _check("Tap selects object", sb.manip.selected == crate)
    _touch(sb, 0, Vector2(900, 300), true)
    _touch(sb, 0, Vector2(900, 300), false)
    _check("Tap on empty space deselects", sb.manip.selected == null)
    var yaw0: float = sb.cam.get_state()["yaw"]
    _touch(sb, 0, Vector2(900, 300), true)
    _drag(sb, 0, Vector2(930, 300), Vector2(30, 0))   # passes the tap slop: switches to orbit mode
    _drag(sb, 0, Vector2(990, 300), Vector2(60, 0))   # applies the orbit
    _touch(sb, 0, Vector2(990, 300), false)
    _check("One-finger drag on empty space orbits camera", not is_equal_approx(sb.cam.get_state()["yaw"], yaw0))
    var dist0: float = sb.cam.get_state()["dist"]
    _touch(sb, 0, Vector2(500, 300), true)
    _touch(sb, 1, Vector2(600, 300), true)
    _drag(sb, 1, Vector2(700, 300), Vector2(100, 0))
    _touch(sb, 1, Vector2(700, 300), false)
    _touch(sb, 0, Vector2(500, 300), false)
    _check("Pinch zooms camera", sb.cam.get_state()["dist"] < dist0)
    sb.cam.reset_view()
    sb.cam.snap_to_target()
    cpos = sb.cam.camera.unproject_position(crate.global_position)
    var lp: Array = []
    sb.manip.long_pressed.connect(func(obj, _p): lp.append(obj))
    _touch(sb, 0, cpos, true)
    sb.manip._process(0.7)
    _touch(sb, 0, cpos, false)
    _check("Long press emits object options", lp.size() == 1 and lp[0] == crate)
    sb.manip.select(null)
    var x0: float = crate.global_position.x
    _touch(sb, 0, cpos, true)
    _drag(sb, 0, cpos + Vector2(120, 0), Vector2(120, 0))
    for i in 20:
        await get_tree().physics_frame
    _touch(sb, 0, cpos + Vector2(120, 0), false)
    _check("Touch drag moves object with physics", crate.global_position.x > x0 + 0.5,
        "x %.2f -> %.2f" % [x0, crate.global_position.x])
    sb.spawn.clear_all()
    await get_tree().process_frame

    # Save / load roundtrip
    var rt: Array = []
    for i in 4:
        rt.append(sb.spawn.spawn("crate", Transform3D(Basis.IDENTITY, Vector3(i * 2.0, 2, -4))))
    sb.joints.connect_objects(rt[0], rt[1], "pin")
    sb.joints.connect_objects(rt[2], rt[3], "weld")
    var data: Dictionary = sb.serialize()
    var count: int = data["objects"].size()
    _check("Save world", SaveManager.save_world("qa_roundtrip", "QA Roundtrip", data) == OK)
    var res := SaveManager.load_world("qa_roundtrip")
    _check("Saved file validates", res["ok"] and res["data"]["objects"].size() == count)
    sb.restore(res["data"])
    _check("Load restores objects", sb.spawn.count() == count)
    _check("Load restores links", sb.joints.links.size() == data["links"].size())
    _check("Autosave writes", sb.autosave("qa_autosave") == OK and SaveManager.exists("qa_autosave"))
    SaveManager.delete_world("qa_autosave")
    SaveManager.rename_world("qa_roundtrip", "QA Renamed")
    var renamed := false
    for s in SaveManager.list_saves():
        if s["slot"] == "qa_roundtrip" and s["name"] == "QA Renamed":
            renamed = true
    _check("Rename save", renamed)
    SaveManager.delete_world("qa_roundtrip")
    _check("Delete save", not SaveManager.exists("qa_roundtrip"))

    sb.queue_free()
    await get_tree().process_frame


func _touch(sb, idx: int, pos: Vector2, pressed: bool) -> void:
    var e := InputEventScreenTouch.new()
    e.index = idx
    e.position = pos
    e.pressed = pressed
    sb.manip._on_touch(e)


func _drag(sb, idx: int, pos: Vector2, rel: Vector2) -> void:
    var e := InputEventScreenDrag.new()
    e.index = idx
    e.position = pos
    e.relative = rel
    sb.manip._on_drag(e)


func _write_raw(slot: String, text: String) -> void:
    DirAccess.make_dir_recursive_absolute(SaveManager.DIR)
    var f := FileAccess.open(SaveManager.path_for(slot), FileAccess.WRITE)
    f.store_string(text)
    f.close()


func _test_save_system() -> void:
    var evil := SaveManager.path_for("../../evil name")
    _check("Save slot names cannot escape the saves folder", evil.begins_with(SaveManager.DIR + "/") and not evil.contains(".."), evil)
    _write_raw("qa_garbage", "{not json at all")
    _check("Corrupt JSON rejected", not SaveManager.load_world("qa_garbage")["ok"])
    _write_raw("qa_schema", "{\"format\":\"tinyworld\",\"version\":1,\"objects\":\"x\"}")
    _check("Bad schema rejected", not SaveManager.load_world("qa_schema")["ok"])
    _write_raw("qa_future", "{\"format\":\"tinyworld\",\"version\":999,\"objects\":[]}")
    _check("Future version rejected", not SaveManager.load_world("qa_future")["ok"])
    var mixed := {"format": "tinyworld", "version": 1, "objects": [
        {"uid": 1, "type": "cube", "pos": [0, 1, 0], "rot": [0, 0, 0, 1], "scale": 1.0},
        {"uid": 2, "type": "does_not_exist", "pos": [0, 1, 0], "rot": [0, 0, 0, 1]},
        {"uid": 3, "type": "cube", "pos": [0, 1], "rot": [0, 0, 0, 1]},
    ]}
    _write_raw("qa_mixed", JSON.stringify(mixed))
    var r := SaveManager.load_world("qa_mixed")
    _check("Invalid entries skipped, valid kept", r["ok"] and r["data"]["objects"].size() == 1 and r["skipped"] == 2)
    for s in ["qa_garbage", "qa_schema", "qa_future", "qa_mixed"]:
        SaveManager.delete_world(s)


func _finish() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://QA/results"))
    var f := FileAccess.open("res://QA/results/test_results.json", FileAccess.WRITE)
    if f != null:
        f.store_string(JSON.stringify({"failed": _failed, "total": _results.size(), "results": _results}, "  "))
        f.close()
    print("=== QA SUMMARY: %d/%d passed ===" % [_results.size() - _failed, _results.size()])
    get_tree().quit(1 if _failed > 0 else 0)
