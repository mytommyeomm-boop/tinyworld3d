class_name JointManager
extends Node
## Connections between two objects: rope (bead chain), spring, hinge (pin) and weld.
## Links are stored by object uid so they can be saved and rebuilt.

const TYPES := ["rope", "spring", "pin", "weld"]

var container: Node3D
var spawn: SpawnManager
var links: Array = []
var _paused: bool = false


func has_link(a_uid: int, b_uid: int) -> bool:
    for l in links:
        if (l["a"] == a_uid and l["b"] == b_uid) or (l["a"] == b_uid and l["b"] == a_uid):
            return true
    return false


func connect_objects(a: SandboxObject, b: SandboxObject, type: String) -> bool:
    if a == null or b == null or a == b or not is_instance_valid(a) or not is_instance_valid(b):
        return false
    if not (type in TYPES) or has_link(a.uid, b.uid):
        return false
    var link := {"a": a.uid, "b": b.uid, "type": type, "nodes": [], "oa": a, "ob": b, "line": null}
    if not _build(link):
        return false
    links.append(link)
    return true


func remove_for(o) -> void:
    if o == null or not is_instance_valid(o):
        return
    for l in links.duplicate():
        if l["a"] == o.uid or l["b"] == o.uid:
            _destroy(l)
            links.erase(l)


func refresh_for(o: SandboxObject) -> void:
    for l in links.duplicate():
        if l["a"] == o.uid or l["b"] == o.uid:
            _destroy(l)
            if not _build(l):
                links.erase(l)


func refresh_all() -> void:
    for l in links.duplicate():
        _destroy(l)
        if not _build(l):
            links.erase(l)


func clear() -> void:
    for l in links:
        _destroy(l)
    links.clear()


func set_sim_paused(p: bool) -> void:
    _paused = p
    for l in links:
        for n in l["nodes"]:
            if is_instance_valid(n) and n is RigidBody3D:
                (n as RigidBody3D).freeze = p


func to_array() -> Array:
    var out: Array = []
    for l in links:
        out.append({"type": l["type"], "a": l["a"], "b": l["b"]})
    return out


func restore(arr: Array) -> void:
    for e in arr:
        var a := spawn.find_by_uid(int(e["a"]))
        var b := spawn.find_by_uid(int(e["b"]))
        connect_objects(a, b, str(e["type"]))


func _destroy(l: Dictionary) -> void:
    for n in l["nodes"]:
        if is_instance_valid(n):
            if n.get_parent() != null:
                n.get_parent().remove_child(n)
            n.queue_free()
    l["nodes"] = []
    l["line"] = null


func _build(l: Dictionary) -> bool:
    var a := spawn.find_by_uid(int(l["a"]))
    var b := spawn.find_by_uid(int(l["b"]))
    if a == null or b == null:
        return false
    l["oa"] = a
    l["ob"] = b
    var nodes: Array = []
    match l["type"]:
        "rope":
            _build_rope(a, b, nodes)
        "spring":
            _build_spring(l, a, b, nodes)
        "weld":
            _build_weld(a, b, nodes)
        _:
            _build_pin(a, b, nodes)
    l["nodes"] = nodes
    return true


func _attach(j: Joint3D, a: PhysicsBody3D, b: PhysicsBody3D, at: Vector3) -> void:
    container.add_child(j)
    j.global_position = at
    j.node_a = a.get_path()
    j.node_b = b.get_path()


func _marker(c: Color, radius: float) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = radius
    sm.height = radius * 2.0
    sm.radial_segments = 8
    sm.rings = 4
    mi.mesh = sm
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    mi.material_override = m
    return mi


func _build_pin(a: SandboxObject, b: SandboxObject, nodes: Array) -> void:
    var j := PinJoint3D.new()
    _attach(j, a, b, (a.global_position + b.global_position) * 0.5)
    j.add_child(_marker(Color(1.0, 0.54, 0.12), 0.12))
    nodes.append(j)


func _build_weld(a: SandboxObject, b: SandboxObject, nodes: Array) -> void:
    var j := Generic6DOFJoint3D.new()
    _attach(j, a, b, (a.global_position + b.global_position) * 0.5)
    for ax in ["x", "y", "z"]:
        j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
        j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
        j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
        j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
        j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
        j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
    j.add_child(_marker(Color(0.13, 0.83, 0.93), 0.12))
    nodes.append(j)


func _build_spring(l: Dictionary, a: SandboxObject, b: SandboxObject, nodes: Array) -> void:
    var j := Generic6DOFJoint3D.new()
    var dist := a.global_position.distance_to(b.global_position)
    var lim := dist * 0.8 + 1.5
    _attach(j, a, b, (a.global_position + b.global_position) * 0.5)
    for ax in ["x", "y", "z"]:
        j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
        j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, -lim)
        j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, lim)
        j.call("set_flag_" + ax, Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_SPRING, true)
        j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_SPRING_STIFFNESS, 60.0)
        j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_SPRING_DAMPING, 2.0)
        j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_LINEAR_SPRING_EQUILIBRIUM_POINT, 0.0)
    var line := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = 0.05
    cm.bottom_radius = 0.05
    cm.height = 1.0
    cm.radial_segments = 6
    cm.rings = 1
    line.mesh = cm
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.13, 0.83, 0.93)
    line.material_override = m
    j.add_child(line)
    l["line"] = line
    nodes.append(j)


func _make_bead() -> RigidBody3D:
    var rb := RigidBody3D.new()
    rb.collision_layer = 0
    rb.collision_mask = 0
    rb.mass = 0.08
    rb.linear_damp = 1.0
    rb.angular_damp = 2.0
    var cs := CollisionShape3D.new()
    var sh := SphereShape3D.new()
    sh.radius = 0.07
    cs.shape = sh
    rb.add_child(cs)
    rb.add_child(_marker(Color(0.62, 0.42, 0.22), 0.07))
    rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
    rb.freeze = _paused
    return rb


func _build_rope(a: SandboxObject, b: SandboxObject, nodes: Array) -> void:
    var pa := a.global_position
    var pb := b.global_position
    var segs := clampi(int(ceil(pa.distance_to(pb) / 0.5)), 2, 16)
    var prev: PhysicsBody3D = a
    var prev_pt := pa
    for i in range(1, segs + 1):
        var pt := pa.lerp(pb, float(i) / float(segs))
        var nxt: PhysicsBody3D = b
        if i < segs:
            var bead := _make_bead()
            container.add_child(bead)
            bead.global_position = pt
            nodes.append(bead)
            nxt = bead
        var j := PinJoint3D.new()
        _attach(j, prev, nxt, prev_pt.lerp(pt, 0.5))
        nodes.append(j)
        prev = nxt
        prev_pt = pt


func _process(_delta: float) -> void:
    for l in links:
        var line = l["line"]
        if line == null or not is_instance_valid(line):
            continue
        var a = l["oa"]
        var b = l["ob"]
        if not is_instance_valid(a) or not is_instance_valid(b):
            continue
        var pa: Vector3 = a.global_position
        var pb: Vector3 = b.global_position
        var d := pa.distance_to(pb)
        if d < 0.02:
            line.visible = false
            continue
        line.visible = true
        var y := (pb - pa) / d
        var x := y.cross(Vector3.UP)
        if x.length() < 0.01:
            x = y.cross(Vector3.RIGHT)
        x = x.normalized()
        var z := x.cross(y)
        line.global_transform = Transform3D(Basis(x, y * d, z), (pa + pb) * 0.5)
