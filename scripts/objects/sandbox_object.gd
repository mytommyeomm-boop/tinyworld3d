class_name SandboxObject
extends RigidBody3D
## One spawned object. Geometry/physics are built from an ObjectCatalog definition.

const MIN_SCALE := 0.4
const MAX_SCALE := 3.0

static var _mats: Dictionary = {}
static var _sel_mat: StandardMaterial3D

var uid: int = 0
var def_id: String = ""
var def: Dictionary = {}
var size_scale: float = 1.0
var user_frozen: bool = false
var sim_paused: bool = false
var home_transform: Transform3D = Transform3D.IDENTITY
var bounds: AABB = AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)

var _spinners: Array = []
var _fan_zone: Area3D = null
var _marker: MeshInstance3D = null
var _saved_lin: Vector3 = Vector3.ZERO
var _saved_ang: Vector3 = Vector3.ZERO


static func _material(c: Color) -> StandardMaterial3D:
    var key := c.to_html(false)
    if not _mats.has(key):
        var m := StandardMaterial3D.new()
        m.albedo_color = c
        m.roughness = 0.65
        _mats[key] = m
    return _mats[key]


static func _selection_material() -> StandardMaterial3D:
    if _sel_mat == null:
        _sel_mat = StandardMaterial3D.new()
        _sel_mat.albedo_color = Color(0.13, 0.83, 0.93, 0.3)
        _sel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        _sel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    return _sel_mat


func setup(id: String, new_uid: int, scale_val: float = 1.0) -> bool:
    var d: Dictionary = ObjectCatalog.get_def(id)
    if d.is_empty():
        return false
    def_id = id
    def = d
    uid = new_uid
    size_scale = clampf(scale_val, MIN_SCALE, MAX_SCALE)
    name = "Obj_%d" % uid
    user_frozen = bool(d["frozen"])
    collision_layer = 1
    collision_mask = 1
    rebuild()
    add_to_group("sandbox_objects")
    return true


func rebuild() -> void:
    var was_selected := _marker != null and _marker.visible
    for c in get_children():
        remove_child(c)
        c.queue_free()
    _spinners.clear()
    _fan_zone = null
    _marker = null
    var s: float = size_scale
    var have_bounds := false
    var b := AABB()
    for part in def["parts"]:
        var pp: Dictionary = part
        var r: Vector3 = pp["rot"]
        var bas := Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
        var xf := Transform3D(bas, (pp["p"] as Vector3) * s)
        var sz: Vector3 = pp["s"]
        var mesh: Mesh
        var shape: Shape3D
        var half: Vector3
        match pp["t"]:
            "box":
                var bm := BoxMesh.new()
                bm.size = sz * s
                mesh = bm
                var bsh := BoxShape3D.new()
                bsh.size = sz * s
                shape = bsh
                half = sz * s * 0.5
            "sphere":
                var sm := SphereMesh.new()
                sm.radius = sz.x * s
                sm.height = sz.x * s * 2.0
                sm.radial_segments = 16
                sm.rings = 8
                mesh = sm
                var ssh := SphereShape3D.new()
                ssh.radius = sz.x * s
                shape = ssh
                half = Vector3.ONE * sz.x * s
            _:
                var cm := CylinderMesh.new()
                cm.top_radius = sz.x * s
                cm.bottom_radius = sz.x * s
                cm.height = sz.y * s
                cm.radial_segments = 16
                cm.rings = 1
                mesh = cm
                var csh := CylinderShape3D.new()
                csh.radius = sz.x * s
                csh.height = sz.y * s
                shape = csh
                half = Vector3(sz.x, sz.y * 0.5, sz.x) * s
        var mi := MeshInstance3D.new()
        mi.mesh = mesh
        mi.material_override = _material(pp["c"])
        mi.transform = xf
        add_child(mi)
        if pp["spin"]:
            _spinners.append(mi)
        if pp["col"]:
            var cs := CollisionShape3D.new()
            cs.shape = shape
            cs.transform = xf
            add_child(cs)
            var pb: AABB = xf * AABB(-half, half * 2.0)
            b = pb if not have_bounds else b.merge(pb)
            have_bounds = true
    if have_bounds:
        bounds = b

    var pm := PhysicsMaterial.new()
    pm.bounce = clampf(float(def["bounce"]), 0.0, 1.0)
    pm.friction = float(def["friction"])
    physics_material_override = pm
    mass = maxf(0.02, float(def["mass"]) * pow(s, 3.0))
    gravity_scale = float(def["gravity"])
    linear_damp = float(def["damp"])
    angular_damp = 0.6
    continuous_cd = true
    can_sleep = true

    if def["behavior"] == "fan":
        _fan_zone = Area3D.new()
        _fan_zone.collision_layer = 0
        _fan_zone.collision_mask = 1
        var zs := CollisionShape3D.new()
        var zb := BoxShape3D.new()
        zb.size = Vector3(1.6, 1.6, 5.0) * s
        zs.shape = zb
        zs.position = Vector3(0, 0.3, -3.2) * s
        _fan_zone.add_child(zs)
        add_child(_fan_zone)

    _marker = MeshInstance3D.new()
    var mm := BoxMesh.new()
    mm.size = bounds.size * 1.06 + Vector3.ONE * 0.04
    _marker.mesh = mm
    _marker.position = bounds.get_center()
    _marker.material_override = _selection_material()
    _marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _marker.visible = was_selected
    add_child(_marker)

    set_process(not _spinners.is_empty())
    set_physics_process(_fan_zone != null)
    _apply_freeze()


func _apply_freeze() -> void:
    freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
    freeze = user_frozen or sim_paused


func set_selected(v: bool) -> void:
    if _marker != null:
        _marker.visible = v


func commit_home() -> void:
    home_transform = global_transform


func reset_to_home() -> void:
    global_transform = home_transform
    linear_velocity = Vector3.ZERO
    angular_velocity = Vector3.ZERO
    _saved_lin = Vector3.ZERO
    _saved_ang = Vector3.ZERO
    sleeping = false


func set_sim_paused(p: bool) -> void:
    if p == sim_paused:
        return
    if p:
        _saved_lin = linear_velocity
        _saved_ang = angular_velocity
    sim_paused = p
    _apply_freeze()
    if not p and not user_frozen:
        linear_velocity = _saved_lin
        angular_velocity = _saved_ang
        sleeping = false


func set_user_frozen(f: bool) -> void:
    user_frozen = f
    if f:
        linear_velocity = Vector3.ZERO
        angular_velocity = Vector3.ZERO
    _apply_freeze()
    sleeping = false


func rotate_step(axis: Vector3, degrees: float) -> void:
    var t := global_transform
    t.basis = (Basis(axis.normalized(), deg_to_rad(degrees)) * t.basis).orthonormalized()
    global_transform = t
    linear_velocity = Vector3.ZERO
    angular_velocity = Vector3.ZERO
    commit_home()


func set_scale_factor(v: float) -> void:
    var nv := clampf(v, MIN_SCALE, MAX_SCALE)
    if is_equal_approx(nv, size_scale):
        return
    var old_down := -bounds.position.y
    size_scale = nv
    rebuild()
    var lift := (-bounds.position.y) - old_down
    if lift > 0.0:
        global_position.y += lift
    commit_home()


func boost() -> void:
    if def["behavior"] == "vehicle" and not freeze:
        apply_central_impulse(-global_transform.basis.z * mass * 5.0)
        sleeping = false


func to_dict() -> Dictionary:
    var q := global_transform.basis.get_rotation_quaternion()
    var p := global_position
    return {
        "uid": uid, "type": def_id,
        "pos": [p.x, p.y, p.z], "rot": [q.x, q.y, q.z, q.w],
        "scale": size_scale, "frozen": user_frozen,
    }


func _physics_process(_delta: float) -> void:
    if _fan_zone == null or sim_paused:
        return
    var dir := -global_transform.basis.z.normalized()
    for body in _fan_zone.get_overlapping_bodies():
        var rb := body as RigidBody3D
        if rb != null and rb != self and not rb.freeze:
            rb.apply_central_force(dir * (6.0 + rb.mass * 10.0) * size_scale)


func _process(delta: float) -> void:
    if sim_paused:
        return
    for m in _spinners:
        (m as Node3D).rotate_object_local(Vector3.UP, delta * 12.0)
