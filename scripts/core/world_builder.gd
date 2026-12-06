class_name WorldBuilder
extends RefCounted
## Builds the four sandbox environments procedurally (no external assets).

const ORDER := ["flat_yard", "workshop", "floating_island", "simple_city"]
const INFO := {
    "flat_yard": {"name": "Flat Yard", "desc": "Open grass, sunny day", "color": Color(0.36, 0.68, 0.3)},
    "workshop": {"name": "Workshop", "desc": "Walled concrete room, warm light", "color": Color(0.85, 0.5, 0.2)},
    "floating_island": {"name": "Floating Island", "desc": "Edge of the world. Don't fall!", "color": Color(0.45, 0.4, 0.85)},
    "simple_city": {"name": "Simple City", "desc": "Sunset streets and towers", "color": Color(0.55, 0.58, 0.65)},
}

static var _phys_mat: PhysicsMaterial


static func _ground_material() -> PhysicsMaterial:
    if _phys_mat == null:
        _phys_mat = PhysicsMaterial.new()
        _phys_mat.friction = 0.8
        _phys_mat.bounce = 0.1
    return _phys_mat


static func _mat(c: Color, rough: float = 0.9) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = rough
    return m


static func _static_box(root: Node3D, pos: Vector3, size: Vector3, c: Color, collide: bool = true) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    mi.material_override = _mat(c)
    if collide:
        var body := StaticBody3D.new()
        body.physics_material_override = _ground_material()
        body.position = pos
        var cs := CollisionShape3D.new()
        var sh := BoxShape3D.new()
        sh.size = size
        cs.shape = sh
        body.add_child(cs)
        body.add_child(mi)
        root.add_child(body)
    else:
        mi.position = pos
        root.add_child(mi)


static func _environment(root: Node3D, top: Color, horizon: Color, ground: Color, ambient: float) -> void:
    var env := Environment.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = top
    sky_mat.sky_horizon_color = horizon
    sky_mat.ground_horizon_color = horizon
    sky_mat.ground_bottom_color = ground
    var sky := Sky.new()
    sky.sky_material = sky_mat
    sky.radiance_size = Sky.RADIANCE_SIZE_32
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_energy = ambient
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    var we := WorldEnvironment.new()
    we.environment = env
    root.add_child(we)


static func _light(root: Node3D, rot_deg: Vector3, c: Color, energy: float) -> DirectionalLight3D:
    var l := DirectionalLight3D.new()
    l.rotation_degrees = rot_deg
    l.light_color = c
    l.light_energy = energy
    l.shadow_enabled = int(GameSettings.get_value("shadows")) > 0
    l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    l.directional_shadow_max_distance = 45.0
    root.add_child(l)
    return l


static func _tree_decor(root: Node3D, pos: Vector3, scale_val: float) -> void:
    var trunk := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = 0.3 * scale_val
    cm.bottom_radius = 0.4 * scale_val
    cm.height = 3.0 * scale_val
    cm.radial_segments = 8
    cm.rings = 1
    trunk.mesh = cm
    trunk.material_override = _mat(Color(0.4, 0.28, 0.16))
    trunk.position = pos + Vector3(0, 1.5 * scale_val, 0)
    root.add_child(trunk)
    var leaves := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 1.8 * scale_val
    sm.height = 3.6 * scale_val
    sm.radial_segments = 10
    sm.rings = 5
    leaves.mesh = sm
    leaves.material_override = _mat(Color(0.25, 0.6, 0.28))
    leaves.position = pos + Vector3(0, 3.8 * scale_val, 0)
    root.add_child(leaves)


static func build(id: String, root: Node3D) -> void:
    match id:
        "workshop":
            _workshop(root)
        "floating_island":
            _island(root)
        "simple_city":
            _city(root)
        _:
            _yard(root)


static func _yard(root: Node3D) -> void:
    _environment(root, Color(0.3, 0.55, 0.9), Color(0.78, 0.87, 0.95), Color(0.3, 0.4, 0.3), 1.0)
    _light(root, Vector3(-50, -30, 0), Color(1, 0.96, 0.88), 1.1)
    _static_box(root, Vector3(0, -0.5, 0), Vector3(80, 1, 80), Color(0.3, 0.62, 0.28))
    var rng := RandomNumberGenerator.new()
    rng.seed = 11
    for i in 14:
        var ang := TAU * float(i) / 14.0 + rng.randf() * 0.3
        var r := rng.randf_range(28.0, 36.0)
        _tree_decor(root, Vector3(cos(ang) * r, 0, sin(ang) * r), rng.randf_range(0.9, 1.5))


static func _workshop(root: Node3D) -> void:
    _environment(root, Color(0.16, 0.17, 0.2), Color(0.25, 0.24, 0.24), Color(0.12, 0.12, 0.13), 0.9)
    _light(root, Vector3(-70, 20, 0), Color(1, 0.88, 0.7), 0.8)
    var omni := OmniLight3D.new()
    omni.position = Vector3(0, 5.5, 0)
    omni.omni_range = 22.0
    omni.light_energy = 1.4
    omni.light_color = Color(1.0, 0.85, 0.65)
    root.add_child(omni)
    _static_box(root, Vector3(0, -0.5, 0), Vector3(26, 1, 26), Color(0.42, 0.43, 0.46))
    var wall := Color(0.55, 0.5, 0.45)
    _static_box(root, Vector3(0, 2, -13.3), Vector3(26.6, 4, 0.6), wall)
    _static_box(root, Vector3(0, 2, 13.3), Vector3(26.6, 4, 0.6), wall)
    _static_box(root, Vector3(-13.3, 2, 0), Vector3(0.6, 4, 26.6), wall)
    _static_box(root, Vector3(13.3, 2, 0), Vector3(0.6, 4, 26.6), wall)
    _static_box(root, Vector3(-8, 0.5, -10), Vector3(4, 1, 1.6), Color(0.5, 0.33, 0.18))
    _static_box(root, Vector3(0, 2.5, -12.95), Vector3(7, 2.5, 0.1), Color(0.72, 0.56, 0.36), false)
    _static_box(root, Vector3(9, 0.6, -9), Vector3(2, 1.2, 2), Color(0.8, 0.45, 0.15))


static func _island(root: Node3D) -> void:
    _environment(root, Color(0.28, 0.3, 0.75), Color(0.92, 0.72, 0.82), Color(0.5, 0.55, 0.8), 1.0)
    _light(root, Vector3(-45, 40, 0), Color(1, 0.95, 0.85), 1.1)
    var body := StaticBody3D.new()
    body.physics_material_override = _ground_material()
    var cs := CollisionShape3D.new()
    var sh := CylinderShape3D.new()
    sh.radius = 12.0
    sh.height = 2.0
    cs.shape = sh
    cs.position = Vector3(0, -1.0, 0)
    body.add_child(cs)
    var cap := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = 12.0
    cm.bottom_radius = 12.0
    cm.height = 0.5
    cm.radial_segments = 24
    cm.rings = 1
    cap.mesh = cm
    cap.material_override = _mat(Color(0.35, 0.7, 0.3))
    cap.position = Vector3(0, -0.25, 0)
    body.add_child(cap)
    var rock := MeshInstance3D.new()
    var rm := CylinderMesh.new()
    rm.top_radius = 11.8
    rm.bottom_radius = 2.5
    rm.height = 9.0
    rm.radial_segments = 16
    rm.rings = 1
    rock.mesh = rm
    rock.material_override = _mat(Color(0.45, 0.38, 0.32))
    rock.position = Vector3(0, -5.0, 0)
    body.add_child(rock)
    root.add_child(body)
    var rng := RandomNumberGenerator.new()
    rng.seed = 5
    for i in 6:
        var ang := TAU * float(i) / 6.0
        var r := rng.randf_range(32.0, 45.0)
        var m := MeshInstance3D.new()
        var mm := CylinderMesh.new()
        mm.top_radius = rng.randf_range(2.0, 4.0)
        mm.bottom_radius = 0.8
        mm.height = rng.randf_range(2.0, 4.0)
        mm.radial_segments = 10
        mm.rings = 1
        m.mesh = mm
        m.material_override = _mat(Color(0.4, 0.62, 0.35))
        m.position = Vector3(cos(ang) * r, rng.randf_range(-6.0, 6.0), sin(ang) * r)
        root.add_child(m)


static func _city(root: Node3D) -> void:
    _environment(root, Color(0.22, 0.27, 0.52), Color(1.0, 0.62, 0.38), Color(0.25, 0.22, 0.25), 0.9)
    _light(root, Vector3(-22, -60, 0), Color(1.0, 0.72, 0.5), 1.0)
    _static_box(root, Vector3(0, -0.5, 0), Vector3(120, 1, 120), Color(0.2, 0.21, 0.23))
    _static_box(root, Vector3(0, 0.01, 0), Vector3(0.3, 0.02, 100), Color(0.9, 0.85, 0.4), false)
    _static_box(root, Vector3(0, 0.01, 0), Vector3(100, 0.02, 0.3), Color(0.9, 0.85, 0.4), false)
    var rng := RandomNumberGenerator.new()
    rng.seed = 7
    for gx in range(-3, 4):
        for gz in range(-3, 4):
            if maxi(absi(gx), absi(gz)) < 2:
                continue
            var h := rng.randf_range(8.0, 30.0)
            var g := rng.randf_range(0.35, 0.6)
            _static_box(root, Vector3(gx * 14.0, h * 0.5, gz * 14.0), Vector3(8, h, 8), Color(g, g * 0.97, g * 1.05))
