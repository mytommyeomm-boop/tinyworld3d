class_name ObjectManipulator
extends Node
## Touch input: tap = select, drag object = physics-aware move, drag empty = orbit,
## two fingers = pan + pinch zoom, long press = options, CONNECT tool = join two objects.

enum Tool { MOVE, LIFT, CONNECT }

signal selection_changed(obj)
signal long_pressed(obj, screen_pos)
signal hint(text)

const TAP_SLOP := 16.0
const LONG_PRESS := 0.55

var cam: CameraController
var spawn: SpawnManager
var joints: JointManager
var is_blocked: Callable = Callable()
var current_tool: int = Tool.MOVE
var connect_type: String = "rope"
var selected: SandboxObject = null
var connect_source: SandboxObject = null

var _touches: Dictionary = {}
var _mode: String = "none"  # none | press | orbit | drag | gesture | wait
var _press_obj: SandboxObject = null
var _press_time: float = 0.0
var _press_start: Vector2 = Vector2.ZERO
var _drag_obj: SandboxObject = null
var _drag_finger: int = -1
var _drag_plane: Plane = Plane(Vector3.UP, 0.0)
var _drag_offset: Vector3 = Vector3.ZERO
var _drag_start_pos: Vector3 = Vector3.ZERO
var _last_dist: float = 0.0
var _last_mid: Vector2 = Vector2.ZERO


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        _on_touch(event as InputEventScreenTouch)
    elif event is InputEventScreenDrag:
        _on_drag(event as InputEventScreenDrag)


func _on_touch(ev: InputEventScreenTouch) -> void:
    if ev.pressed:
        if is_blocked.is_valid() and is_blocked.call(ev.position):
            return
        _touches[ev.index] = ev.position
        if _touches.size() == 1:
            _press_start = ev.position
            _press_time = 0.0
            _press_obj = pick(ev.position)
            _mode = "press"
        else:
            _end_drag()
            _press_obj = null
            _mode = "gesture"
            _reset_gesture()
    else:
        if not _touches.has(ev.index):
            return
        var was := _mode
        _touches.erase(ev.index)
        if was == "press" and _touches.is_empty() and (_press_obj == null or _press_time < LONG_PRESS):
            _tap(_press_obj)
        elif was == "drag":
            _end_drag()
        _press_obj = null
        _mode = "none" if _touches.is_empty() else "wait"


func _on_drag(ev: InputEventScreenDrag) -> void:
    if not _touches.has(ev.index):
        return
    _touches[ev.index] = ev.position
    match _mode:
        "press":
            if ev.position.distance_to(_press_start) > TAP_SLOP:
                if _press_obj != null and current_tool != Tool.CONNECT:
                    _begin_drag(_press_obj, ev.index)
                else:
                    _mode = "orbit"
        "orbit":
            cam.orbit(ev.relative)
        "gesture":
            if _touches.size() >= 2:
                _gesture_update()


func _process(delta: float) -> void:
    if _mode == "press" and _press_obj != null:
        if not is_instance_valid(_press_obj):
            _press_obj = null
            return
        _press_time += delta
        if _press_time >= LONG_PRESS and current_tool != Tool.CONNECT:
            select(_press_obj)
            long_pressed.emit(_press_obj, _press_start)
            _press_obj = null
            _mode = "wait"


func _physics_process(_delta: float) -> void:
    if _mode != "drag" or _drag_obj == null or not is_instance_valid(_drag_obj):
        return
    if not _touches.has(_drag_finger):
        return
    var p: Vector2 = _touches[_drag_finger]
    var hit = _drag_plane.intersects_ray(cam.ray_origin(p), cam.ray_dir(p))
    if not (hit is Vector3):
        return
    var target: Vector3 = (hit as Vector3) + _drag_offset
    if current_tool == Tool.LIFT:
        target = Vector3(_drag_start_pos.x, target.y, _drag_start_pos.z)
    drag_step(_drag_obj, target)


## One physics-aware movement step toward target (also used by automated tests).
func drag_step(o: SandboxObject, target: Vector3) -> void:
    target.y = maxf(target.y, 0.2)
    target = target.clamp(Vector3(-60, 0.2, -60), Vector3(60, 60, 60))
    if o.freeze:
        o.global_position = o.global_position.lerp(target, 0.4)
    else:
        var v := (target - o.global_position) * 14.0
        if v.length() > 30.0:
            v = v.normalized() * 30.0
        o.linear_velocity = v
        o.angular_velocity *= 0.85
        o.sleeping = false


func pick(pos: Vector2) -> SandboxObject:
    var from := cam.ray_origin(pos)
    var to := from + cam.ray_dir(pos) * 200.0
    var space := cam.camera.get_world_3d().direct_space_state
    var q := PhysicsRayQueryParameters3D.create(from, to, 1)
    var res := space.intersect_ray(q)
    if res.is_empty():
        return null
    return res["collider"] as SandboxObject


func select(o: SandboxObject) -> void:
    if selected != null and is_instance_valid(selected):
        selected.set_selected(false)
    selected = o
    if o != null and is_instance_valid(o):
        o.set_selected(true)
    selection_changed.emit(o)


func on_removed(o) -> void:
    if o == selected:
        select(null)
    if o == connect_source:
        connect_source = null
    if o == _press_obj:
        _press_obj = null
    if o == _drag_obj:
        _drag_obj = null
        _mode = "wait"


func set_tool(t: int) -> void:
    current_tool = t
    connect_source = null
    if t == Tool.CONNECT:
        hint.emit("CONNECT: tap first object (%s)" % connect_type)
    elif t == Tool.LIFT:
        hint.emit("LIFT: drag an object up or down")
    else:
        hint.emit("MOVE: drag objects across the ground")


func _tap(o: SandboxObject) -> void:
    if o != null and not is_instance_valid(o):
        o = null
    if current_tool == Tool.CONNECT:
        _connect_tap(o)
        return
    select(o)
    if o != null:
        hint.emit("%s selected. Long-press for options." % o.def["name"])


func _connect_tap(o: SandboxObject) -> void:
    if o == null:
        connect_source = null
        select(null)
        hint.emit("CONNECT: tap first object (%s)" % connect_type)
        return
    if connect_source == null:
        connect_source = o
        select(o)
        hint.emit("Now tap the second object")
    elif o != connect_source:
        var ok := joints.connect_objects(connect_source, o, connect_type)
        hint.emit("Connected with %s" % connect_type if ok else "Already connected")
        connect_source = null
        select(o)


func _begin_drag(o: SandboxObject, finger: int) -> void:
    select(o)
    _drag_obj = o
    _drag_finger = finger
    _mode = "drag"
    _drag_start_pos = o.global_position
    if current_tool == Tool.LIFT:
        var n := cam.camera.global_transform.basis.z
        n.y = 0.0
        _drag_plane = Plane(n.normalized(), o.global_position)
    else:
        _drag_plane = Plane(Vector3.UP, o.global_position)
    # Grab offset is measured where the finger first touched down, not where it is now.
    var p: Vector2 = _press_start
    var hit = _drag_plane.intersects_ray(cam.ray_origin(p), cam.ray_dir(p))
    _drag_offset = o.global_position - (hit as Vector3) if hit is Vector3 else Vector3.ZERO


func _end_drag() -> void:
    if _drag_obj != null and is_instance_valid(_drag_obj):
        _drag_obj.commit_home()
        if not _drag_obj.freeze:
            _drag_obj.linear_velocity *= 0.4
    _drag_obj = null
    _drag_finger = -1


func _reset_gesture() -> void:
    var keys := _touches.keys()
    if keys.size() < 2:
        return
    var p1: Vector2 = _touches[keys[0]]
    var p2: Vector2 = _touches[keys[1]]
    _last_dist = p1.distance_to(p2)
    _last_mid = (p1 + p2) * 0.5


func _gesture_update() -> void:
    var keys := _touches.keys()
    var p1: Vector2 = _touches[keys[0]]
    var p2: Vector2 = _touches[keys[1]]
    var d := p1.distance_to(p2)
    var mid := (p1 + p2) * 0.5
    if _last_dist > 1.0 and d > 1.0:
        cam.zoom(_last_dist / d)
    cam.pan(mid - _last_mid)
    _last_dist = d
    _last_mid = mid
