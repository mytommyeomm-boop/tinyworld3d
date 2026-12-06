class_name SpawnManager
extends Node
## Creates, clones and removes SandboxObjects; enforces the object limit.

signal object_spawned(obj)
signal object_removed(obj)
signal limit_reached

var container: Node3D
var objects: Array = []
var sim_paused: bool = false
var _next_uid: int = 1


func _ready() -> void:
    var t := Timer.new()
    t.wait_time = 1.0
    t.autostart = true
    t.timeout.connect(_sweep)
    add_child(t)


func count() -> int:
    return objects.size()


func spawn(id: String, xf: Transform3D, scale_val: float = 1.0, frozen_override: int = -1,
        uid: int = -1, ignore_limit: bool = false) -> SandboxObject:
    if not ignore_limit and objects.size() >= int(GameSettings.get_value("object_limit")):
        limit_reached.emit()
        return null
    var use_uid := uid
    if use_uid <= 0:
        use_uid = _next_uid
    _next_uid = maxi(_next_uid, use_uid + 1)
    var o := SandboxObject.new()
    if not o.setup(id, use_uid, scale_val):
        o.free()
        return null
    container.add_child(o)
    if frozen_override >= 0:
        o.set_user_frozen(frozen_override == 1)
    o.global_transform = xf
    o.commit_home()
    o.set_sim_paused(sim_paused)
    objects.append(o)
    object_spawned.emit(o)
    return o


func clone(src: SandboxObject) -> SandboxObject:
    if src == null or not is_instance_valid(src):
        return null
    var xf := src.global_transform
    xf.origin += Vector3(0.7, src.bounds.size.y * 0.5 + 0.3, 0.7)
    return spawn(src.def_id, xf, src.size_scale, 1 if src.user_frozen else 0)


func remove(o: SandboxObject) -> void:
    if o == null or not is_instance_valid(o):
        return
    objects.erase(o)
    object_removed.emit(o)
    o.queue_free()


func clear_all() -> void:
    for o in objects.duplicate():
        remove(o)
    objects.clear()


func find_by_uid(uid: int) -> SandboxObject:
    for o in objects:
        if is_instance_valid(o) and o.uid == uid:
            return o
    return null


func _sweep() -> void:
    for o in objects.duplicate():
        if not is_instance_valid(o):
            objects.erase(o)
            continue
        var p: Vector3 = o.global_position
        if not p.is_finite() or p.y < -40.0 or p.y > 150.0 or absf(p.x) > 300.0 or absf(p.z) > 300.0:
            remove(o)
