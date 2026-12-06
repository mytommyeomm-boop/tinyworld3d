class_name ObjectCatalog
extends RefCounted
## Data-driven object library. To add an object, add one _add(...) call in _build().
## Each object is a list of primitive parts (box / sphere / cyl); no other code changes needed.

const CATEGORIES := ["Characters", "Basic", "Building", "Toys", "Vehicles", "Environment"]
const SHORT_NAMES := {
    "Characters": "CHARS", "Basic": "BASIC", "Building": "BUILD",
    "Toys": "TOYS", "Vehicles": "CARS", "Environment": "ENV",
}

static var _defs: Dictionary = {}


static func get_def(id: String) -> Dictionary:
    if _defs.is_empty():
        _build()
    return _defs.get(id, {})


static func all_ids() -> Array:
    if _defs.is_empty():
        _build()
    return _defs.keys()


static func ids_in(category: String) -> Array:
    if _defs.is_empty():
        _build()
    var out: Array = []
    for id in _defs:
        if _defs[id]["cat"] == category:
            out.append(id)
    return out


## Part: t = box|sphere|cyl. s = box size | sphere radius in s.x | cylinder radius s.x, height s.y.
static func _p(t: String, p: Vector3, s: Vector3, c: Color, col: bool = true,
        rot: Vector3 = Vector3.ZERO, spin: bool = false) -> Dictionary:
    return {"t": t, "p": p, "s": s, "c": c, "col": col, "rot": rot, "spin": spin}


static func _add(id: String, label: String, cat: String, parts: Array, extra: Dictionary = {}) -> void:
    var d := {
        "id": id, "name": label, "cat": cat, "parts": parts,
        "mass": 1.0, "bounce": 0.2, "friction": 0.7, "frozen": false,
        "gravity": 1.0, "damp": 0.05, "behavior": "",
    }
    d.merge(extra, true)
    _defs[id] = d


static func _build() -> void:
    var white := Color(0.93, 0.94, 0.96)
    var orange := Color(1.0, 0.54, 0.12)
    var cyan := Color(0.13, 0.83, 0.93)
    var wood := Color(0.72, 0.5, 0.28)
    var dark := Color(0.14, 0.15, 0.17)
    var grey := Color(0.6, 0.62, 0.68)
    var green := Color(0.4, 0.8, 0.25)
    var yellow := Color(1.0, 0.85, 0.2)
    var red := Color(0.9, 0.2, 0.25)

    # --- Characters (cartoon toys) ---
    _add("bot", "Toy Bot", "Characters", [
        _p("box", Vector3(0, 0, 0), Vector3(0.6, 0.8, 0.4), cyan),
        _p("box", Vector3(0, 0.65, 0), Vector3(0.5, 0.4, 0.4), orange),
        _p("sphere", Vector3(-0.12, 0.7, -0.2), Vector3(0.07, 0, 0), white, false),
        _p("sphere", Vector3(0.12, 0.7, -0.2), Vector3(0.07, 0, 0), white, false),
        _p("cyl", Vector3(0, 0.98, 0), Vector3(0.03, 0.28, 0), white, false),
        _p("box", Vector3(-0.4, 0.05, 0), Vector3(0.15, 0.6, 0.15), orange),
        _p("box", Vector3(0.4, 0.05, 0), Vector3(0.15, 0.6, 0.15), orange),
    ], {"mass": 1.5, "bounce": 0.3})
    _add("blobby", "Blobby", "Characters", [
        _p("sphere", Vector3.ZERO, Vector3(0.45, 0, 0), green),
        _p("sphere", Vector3(-0.16, 0.12, -0.4), Vector3(0.1, 0, 0), white, false),
        _p("sphere", Vector3(0.16, 0.12, -0.4), Vector3(0.1, 0, 0), white, false),
        _p("sphere", Vector3(-0.16, 0.12, -0.49), Vector3(0.05, 0, 0), dark, false),
        _p("sphere", Vector3(0.16, 0.12, -0.49), Vector3(0.05, 0, 0), dark, false),
    ], {"mass": 1.0, "bounce": 0.55})
    _add("ducky", "Ducky", "Characters", [
        _p("sphere", Vector3.ZERO, Vector3(0.4, 0, 0), yellow),
        _p("sphere", Vector3(0, 0.5, -0.12), Vector3(0.26, 0, 0), yellow),
        _p("box", Vector3(0, 0.45, -0.38), Vector3(0.22, 0.09, 0.16), orange, false),
        _p("sphere", Vector3(-0.1, 0.58, -0.32), Vector3(0.05, 0, 0), dark, false),
        _p("sphere", Vector3(0.1, 0.58, -0.32), Vector3(0.05, 0, 0), dark, false),
    ], {"mass": 0.8, "bounce": 0.4})

    # --- Basic ---
    _add("cube", "Cube", "Basic", [_p("box", Vector3.ZERO, Vector3(1, 1, 1), white)], {"mass": 1.0})
    _add("sphere", "Sphere", "Basic", [_p("sphere", Vector3.ZERO, Vector3(0.5, 0, 0), cyan)], {"bounce": 0.4})
    _add("cylinder", "Cylinder", "Basic", [_p("cyl", Vector3.ZERO, Vector3(0.4, 1.0, 0), Color(0.6, 0.4, 0.9))])
    _add("bouncy_ball", "Bouncy Ball", "Basic", [_p("sphere", Vector3.ZERO, Vector3(0.35, 0, 0), Color(0.95, 0.3, 0.7))],
        {"mass": 0.5, "bounce": 0.95})

    # --- Building materials ---
    _add("crate", "Wood Crate", "Building", [_p("box", Vector3.ZERO, Vector3(1, 1, 1), wood)], {"mass": 1.5})
    _add("plank", "Plank", "Building", [_p("box", Vector3.ZERO, Vector3(3.0, 0.2, 0.6), Color(0.85, 0.65, 0.4))], {"mass": 1.0})
    _add("beam", "Beam", "Building", [_p("box", Vector3.ZERO, Vector3(0.3, 0.3, 3.0), Color(0.5, 0.52, 0.58))], {"mass": 2.0})
    _add("platform", "Platform", "Building", [_p("box", Vector3.ZERO, Vector3(4, 0.3, 4), grey)],
        {"mass": 10.0, "frozen": true})
    _add("ramp", "Ramp", "Building", [_p("box", Vector3.ZERO, Vector3(3.0, 0.2, 2.0), orange, true, Vector3(0, 0, -20))],
        {"mass": 5.0, "frozen": true})

    # --- Physics toys ---
    _add("balloon", "Balloon", "Toys", [
        _p("sphere", Vector3.ZERO, Vector3(0.45, 0, 0), red),
        _p("sphere", Vector3(0, -0.5, 0), Vector3(0.07, 0, 0), red, false),
    ], {"mass": 0.05, "gravity": -0.12, "bounce": 0.6, "damp": 0.8})
    _add("domino", "Domino", "Toys", [_p("box", Vector3.ZERO, Vector3(0.25, 1.0, 0.6), Color(0.6, 0.4, 0.9))], {"mass": 0.4})
    _add("trampoline", "Trampoline", "Toys", [
        _p("cyl", Vector3.ZERO, Vector3(1.2, 0.25, 0), cyan),
        _p("cyl", Vector3(0, -0.1, 0), Vector3(1.27, 0.1, 0), dark, false),
    ], {"mass": 5.0, "bounce": 1.0, "friction": 0.3, "frozen": true})
    _add("fan", "Fan", "Toys", [
        _p("box", Vector3(0, 0, 0), Vector3(0.7, 0.9, 0.5), dark),
        _p("box", Vector3(0, 0.2, -0.3), Vector3(0.9, 0.04, 0.14), orange, false, Vector3(90, 0, 0), true),
        _p("box", Vector3(0, 0.2, -0.3), Vector3(0.14, 0.04, 0.9), orange, false, Vector3(90, 0, 0), true),
    ], {"mass": 3.0, "frozen": true, "behavior": "fan"})
    _add("weight", "Heavy Weight", "Toys", [_p("box", Vector3.ZERO, Vector3(0.8, 0.5, 0.5), Color(0.35, 0.37, 0.42))],
        {"mass": 10.0, "bounce": 0.05})

    # --- Vehicles (rigid toys; BOOST pushes them forward, -Z is front) ---
    _add("car", "Toy Car", "Vehicles", [
        _p("box", Vector3.ZERO, Vector3(1.0, 0.35, 2.0), red),
        _p("box", Vector3(0, 0.32, 0.15), Vector3(0.8, 0.3, 0.9), white),
        _p("cyl", Vector3(-0.55, -0.2, -0.65), Vector3(0.28, 0.22, 0), dark, true, Vector3(0, 0, 90)),
        _p("cyl", Vector3(0.55, -0.2, -0.65), Vector3(0.28, 0.22, 0), dark, true, Vector3(0, 0, 90)),
        _p("cyl", Vector3(-0.55, -0.2, 0.65), Vector3(0.28, 0.22, 0), dark, true, Vector3(0, 0, 90)),
        _p("cyl", Vector3(0.55, -0.2, 0.65), Vector3(0.28, 0.22, 0), dark, true, Vector3(0, 0, 90)),
    ], {"mass": 3.0, "friction": 0.2, "behavior": "vehicle"})
    _add("truck", "Toy Truck", "Vehicles", [
        _p("box", Vector3.ZERO, Vector3(1.3, 0.5, 3.0), yellow),
        _p("box", Vector3(0, 0.55, -0.9), Vector3(1.2, 0.6, 1.0), Color(0.2, 0.4, 0.8)),
        _p("cyl", Vector3(-0.7, -0.3, -1.0), Vector3(0.35, 0.25, 0), dark, true, Vector3(0, 0, 90)),
        _p("cyl", Vector3(0.7, -0.3, -1.0), Vector3(0.35, 0.25, 0), dark, true, Vector3(0, 0, 90)),
        _p("cyl", Vector3(-0.7, -0.3, 1.0), Vector3(0.35, 0.25, 0), dark, true, Vector3(0, 0, 90)),
        _p("cyl", Vector3(0.7, -0.3, 1.0), Vector3(0.35, 0.25, 0), dark, true, Vector3(0, 0, 90)),
    ], {"mass": 6.0, "friction": 0.2, "behavior": "vehicle"})

    # --- Environment ---
    _add("tree", "Tree", "Environment", [
        _p("cyl", Vector3.ZERO, Vector3(0.2, 1.4, 0), Color(0.45, 0.3, 0.18)),
        _p("sphere", Vector3(0, 1.2, 0), Vector3(0.9, 0, 0), Color(0.25, 0.65, 0.3)),
    ], {"mass": 5.0, "frozen": true})
    _add("rock", "Rock", "Environment", [_p("sphere", Vector3.ZERO, Vector3(0.7, 0, 0), Color(0.5, 0.5, 0.52))],
        {"mass": 8.0, "bounce": 0.1})
    _add("barrel", "Barrel", "Environment", [_p("cyl", Vector3.ZERO, Vector3(0.4, 0.9, 0), Color(0.2, 0.4, 0.8))],
        {"mass": 1.2, "bounce": 0.3})
    _add("wall", "Brick Wall", "Environment", [_p("box", Vector3.ZERO, Vector3(4, 2, 0.4), Color(0.65, 0.3, 0.25))],
        {"mass": 10.0, "frozen": true})
