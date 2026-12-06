extends Node
## Autoload "GameSettings": persistent user settings + hand-off between scenes.

const PATH := "user://settings.cfg"
const DEFAULTS := {
    "quality": 1,        # 0 low, 1 medium, 2 high
    "shadows": 1,        # 0 off, 1 low, 2 high
    "fps": 60,           # 30 or 60
    "volume": 0.8,       # 0..1
    "sensitivity": 1.0,  # camera sensitivity multiplier
    "object_limit": 150,
}

signal changed

var values: Dictionary = DEFAULTS.duplicate()
var pending_world: String = "flat_yard"
var pending_load: String = ""
var _click: AudioStreamPlayer


func _ready() -> void:
    _load()
    _click = AudioStreamPlayer.new()
    _click.stream = _make_blip(720.0, 0.06)
    add_child(_click)
    apply()


func get_value(key: String):
    return values.get(key, DEFAULTS.get(key))


func set_value(key: String, v) -> void:
    values[key] = v
    _save()
    apply()


func reset_defaults() -> void:
    values = DEFAULTS.duplicate()
    _save()
    apply()


func apply() -> void:
    Engine.max_fps = int(values["fps"])
    var q: int = clampi(int(values["quality"]), 0, 2)
    var vp := get_viewport()
    if vp != null:
        vp.scaling_3d_scale = [0.7, 0.85, 1.0][q]
        vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][q]
    var sh: int = clampi(int(values["shadows"]), 0, 2)
    RenderingServer.directional_shadow_atlas_set_size([1024, 1024, 2048][sh], true)
    var vol: float = clampf(float(values["volume"]), 0.0, 1.0)
    AudioServer.set_bus_mute(0, vol <= 0.001)
    AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.001)))
    changed.emit()


func play_click() -> void:
    if _click != null:
        _click.play()


func _save() -> void:
    var cfg := ConfigFile.new()
    for k in values:
        cfg.set_value("settings", k, values[k])
    cfg.save(PATH)


func _load() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(PATH) != OK:
        return
    for k in DEFAULTS:
        if cfg.has_section_key("settings", k):
            var v = cfg.get_value("settings", k)
            if typeof(v) == typeof(DEFAULTS[k]):
                values[k] = v
    values["quality"] = clampi(int(values["quality"]), 0, 2)
    values["shadows"] = clampi(int(values["shadows"]), 0, 2)
    values["fps"] = 30 if int(values["fps"]) <= 30 else 60
    values["object_limit"] = clampi(int(values["object_limit"]), 20, 1000)
    values["volume"] = clampf(float(values["volume"]), 0.0, 1.0)
    values["sensitivity"] = clampf(float(values["sensitivity"]), 0.3, 2.5)


func _make_blip(freq: float, dur: float) -> AudioStreamWAV:
    var rate := 22050
    var n := int(rate * dur)
    var bytes := PackedByteArray()
    bytes.resize(n * 2)
    for i in n:
        var t := float(i) / rate
        var env := 1.0 - float(i) / n
        bytes.encode_s16(i * 2, int(sin(TAU * freq * t) * env * 9000.0))
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = rate
    w.stereo = false
    w.data = bytes
    return w
