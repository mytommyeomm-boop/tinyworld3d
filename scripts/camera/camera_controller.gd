class_name CameraController
extends Node3D
## Smooth orbit / pan / zoom camera around a focus point.

const DEFAULT_FOCUS := Vector3(0, 1, 0)

var camera: Camera3D
var focus: Vector3 = DEFAULT_FOCUS
var yaw: float = 0.6
var pitch: float = -0.55
var dist: float = 14.0
var _t_focus: Vector3 = DEFAULT_FOCUS
var _t_yaw: float = 0.6
var _t_pitch: float = -0.55
var _t_dist: float = 14.0


func _ready() -> void:
    camera = Camera3D.new()
    camera.fov = 60.0
    camera.near = 0.1
    camera.far = 250.0
    add_child(camera)
    camera.current = true
    _apply()


func _process(delta: float) -> void:
    var real_dt := delta / maxf(Engine.time_scale, 0.01)
    var k := 1.0 - exp(-real_dt * 14.0)
    focus = focus.lerp(_t_focus, k)
    yaw = lerpf(yaw, _t_yaw, k)
    pitch = lerpf(pitch, _t_pitch, k)
    dist = lerpf(dist, _t_dist, k)
    _apply()


func _apply() -> void:
    transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), focus)
    camera.position = Vector3(0, 0, dist)


func orbit(rel: Vector2) -> void:
    var sens := float(GameSettings.get_value("sensitivity"))
    _t_yaw -= rel.x * 0.006 * sens
    _t_pitch = clampf(_t_pitch - rel.y * 0.006 * sens, -1.45, -0.08)


func pan(rel: Vector2) -> void:
    var sens := float(GameSettings.get_value("sensitivity"))
    var right := transform.basis.x
    right.y = 0.0
    right = right.normalized()
    var fwd := -transform.basis.z
    fwd.y = 0.0
    fwd = fwd.normalized()
    _t_focus += (-right * rel.x + fwd * rel.y) * 0.0018 * _t_dist * sens
    _t_focus.x = clampf(_t_focus.x, -70.0, 70.0)
    _t_focus.z = clampf(_t_focus.z, -70.0, 70.0)


func zoom(factor: float) -> void:
    _t_dist = clampf(_t_dist * factor, 2.5, 70.0)


## Jump straight to the target view (no smoothing). Used after loading and by tests.
func snap_to_target() -> void:
    focus = _t_focus
    yaw = _t_yaw
    pitch = _t_pitch
    dist = _t_dist
    _apply()


func focus_on(p: Vector3) -> void:
    _t_focus = Vector3(p.x, maxf(p.y, 0.0), p.z)


func reset_view() -> void:
    _t_focus = DEFAULT_FOCUS
    _t_yaw = 0.6
    _t_pitch = -0.55
    _t_dist = 14.0


func ray_origin(screen: Vector2) -> Vector3:
    return camera.project_ray_origin(screen)


func ray_dir(screen: Vector2) -> Vector3:
    return camera.project_ray_normal(screen)


func get_state() -> Dictionary:
    return {"focus": [_t_focus.x, _t_focus.y, _t_focus.z], "yaw": _t_yaw, "pitch": _t_pitch, "dist": _t_dist}


func set_state(s: Dictionary) -> void:
    if s.is_empty():
        return
    var f: Array = s["focus"]
    _t_focus = Vector3(f[0], f[1], f[2])
    _t_yaw = float(s["yaw"])
    _t_pitch = clampf(float(s["pitch"]), -1.45, -0.08)
    _t_dist = clampf(float(s["dist"]), 2.5, 70.0)
