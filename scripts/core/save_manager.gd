class_name SaveManager
extends RefCounted
## Versioned JSON world saves with validation. A corrupt file never throws; it returns ok=false.

const VERSION := 1
const FORMAT := "tinyworld"
const DIR := "user://worlds"
const MAX_OBJECTS := 1000
const AUTOSAVE_SLOT := "autosave"


static func sanitize_slot(s: String) -> String:
    var out := ""
    for ch in s.to_lower():
        if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
            out += ch
        else:
            out += "_"
    out = out.substr(0, 40)
    return out if out != "" else "world"


static func make_slot(display_name: String) -> String:
    return "%s_%d" % [sanitize_slot(display_name).substr(0, 24), int(Time.get_unix_time_from_system())]


static func path_for(slot: String) -> String:
    return "%s/%s.json" % [DIR, sanitize_slot(slot)]


static func exists(slot: String) -> bool:
    return FileAccess.file_exists(path_for(slot))


static func save_world(slot: String, display_name: String, data: Dictionary) -> int:
    var doc := {
        "format": FORMAT,
        "version": VERSION,
        "name": display_name.substr(0, 32),
        "saved_unix": int(Time.get_unix_time_from_system()),
        "world": data.get("world", "flat_yard"),
        "objects": data.get("objects", []),
        "links": data.get("links", []),
        "camera": data.get("camera", {}),
    }
    return _write_doc(slot, doc)


static func _write_doc(slot: String, doc: Dictionary) -> int:
    DirAccess.make_dir_recursive_absolute(DIR)
    var dest := path_for(slot)
    var tmp := dest + ".tmp"
    var f := FileAccess.open(tmp, FileAccess.WRITE)
    if f == null:
        return FileAccess.get_open_error()
    f.store_string(JSON.stringify(doc))
    f.close()
    if FileAccess.file_exists(dest):
        DirAccess.remove_absolute(dest)
    return DirAccess.rename_absolute(tmp, dest)


static func _read_json(path: String) -> Variant:
    if not FileAccess.file_exists(path):
        return null
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        return null
    var text := f.get_as_text()
    f.close()
    var json := JSON.new()
    if json.parse(text) != OK:
        return null
    return json.data


## Returns {"ok": bool, "error": String, "data": Dictionary, "skipped": int}
static func load_world(slot: String) -> Dictionary:
    var path := path_for(slot)
    if not FileAccess.file_exists(path):
        return _fail("Save not found")
    var doc = _read_json(path)
    if doc == null:
        return _fail("Save file is corrupted")
    return validate(doc)


static func _fail(msg: String) -> Dictionary:
    return {"ok": false, "error": msg, "data": {}, "skipped": 0}


static func _is_num(v) -> bool:
    return (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and is_finite(float(v))


static func _vec(v, n: int) -> Array:
    if typeof(v) != TYPE_ARRAY or v.size() != n:
        return []
    var out: Array = []
    for x in v:
        if not _is_num(x):
            return []
        out.append(float(x))
    return out


static func validate(doc) -> Dictionary:
    if typeof(doc) != TYPE_DICTIONARY:
        return _fail("Not a TinyWorld save")
    if doc.get("format", "") != FORMAT:
        return _fail("Unknown save format")
    var ver = doc.get("version", -1)
    if not _is_num(ver) or int(ver) < 1 or int(ver) > VERSION:
        return _fail("Unsupported save version")
    var raw_objs = doc.get("objects", null)
    if typeof(raw_objs) != TYPE_ARRAY:
        return _fail("Save has no object list")
    if raw_objs.size() > MAX_OBJECTS:
        return _fail("Save has too many objects")
    var world := str(doc.get("world", "flat_yard"))
    if not WorldBuilder.INFO.has(world):
        world = "flat_yard"

    var clean: Array = []
    var seen: Dictionary = {}
    var skipped := 0
    for e in raw_objs:
        var v := _valid_object(e)
        if v.is_empty() or seen.has(v["uid"]):
            skipped += 1
            continue
        seen[v["uid"]] = true
        clean.append(v)

    var links: Array = []
    var raw_links = doc.get("links", [])
    if typeof(raw_links) == TYPE_ARRAY:
        for l in raw_links:
            if typeof(l) != TYPE_DICTIONARY:
                continue
            var t = l.get("type", "")
            if typeof(t) != TYPE_STRING or not (t in JointManager.TYPES):
                continue
            if not _is_num(l.get("a")) or not _is_num(l.get("b")):
                continue
            var a := int(l["a"])
            var b := int(l["b"])
            if a != b and seen.has(a) and seen.has(b):
                links.append({"type": t, "a": a, "b": b})

    var cam := {}
    var rc = doc.get("camera", {})
    if typeof(rc) == TYPE_DICTIONARY:
        var f := _vec(rc.get("focus"), 3)
        if not f.is_empty() and _is_num(rc.get("yaw")) and _is_num(rc.get("pitch")) and _is_num(rc.get("dist")):
            cam = {"focus": f, "yaw": float(rc["yaw"]), "pitch": float(rc["pitch"]), "dist": float(rc["dist"])}

    return {
        "ok": true, "error": "", "skipped": skipped,
        "data": {"world": world, "objects": clean, "links": links, "camera": cam,
            "name": str(doc.get("name", "World"))},
    }


static func _valid_object(e) -> Dictionary:
    if typeof(e) != TYPE_DICTIONARY:
        return {}
    var t = e.get("type")
    if typeof(t) != TYPE_STRING or ObjectCatalog.get_def(t).is_empty():
        return {}
    var pos := _vec(e.get("pos"), 3)
    var rot := _vec(e.get("rot"), 4)
    if pos.is_empty() or rot.is_empty():
        return {}
    for c in pos:
        if absf(c) > 1000.0:
            return {}
    if Quaternion(rot[0], rot[1], rot[2], rot[3]).length() < 0.001:
        return {}
    var sc := 1.0
    if _is_num(e.get("scale")):
        sc = clampf(float(e["scale"]), SandboxObject.MIN_SCALE, SandboxObject.MAX_SCALE)
    var uid := -1
    if _is_num(e.get("uid")) and int(e["uid"]) > 0:
        uid = int(e["uid"])
    if uid < 0:
        return {}
    return {"uid": uid, "type": t, "pos": pos, "rot": rot, "scale": sc, "frozen": bool(e.get("frozen", false))}


static func list_saves() -> Array:
    var out: Array = []
    if not DirAccess.dir_exists_absolute(DIR):
        return out
    for fn in DirAccess.get_files_at(DIR):
        if not fn.ends_with(".json"):
            continue
        var slot := fn.get_basename()
        var doc = _read_json("%s/%s" % [DIR, fn])
        if typeof(doc) != TYPE_DICTIONARY or doc.get("format", "") != FORMAT:
            continue
        var objs = doc.get("objects", [])
        out.append({
            "slot": slot,
            "name": str(doc.get("name", slot)),
            "world": str(doc.get("world", "flat_yard")),
            "time": int(doc.get("saved_unix", 0)) if _is_num(doc.get("saved_unix")) else 0,
            "count": objs.size() if typeof(objs) == TYPE_ARRAY else 0,
        })
    out.sort_custom(func(a, b): return a["time"] > b["time"])
    return out


static func rename_world(slot: String, new_name: String) -> int:
    var doc = _read_json(path_for(slot))
    if typeof(doc) != TYPE_DICTIONARY:
        return ERR_FILE_CORRUPT
    doc["name"] = new_name.substr(0, 32)
    return _write_doc(slot, doc)


static func delete_world(slot: String) -> int:
    if not exists(slot):
        return ERR_FILE_NOT_FOUND
    return DirAccess.remove_absolute(path_for(slot))
