class_name PhysicsManager
extends Node
## Play / pause / restart / slow-motion for the whole sandbox.

signal state_changed

const SLOW_LEVELS := [1.0, 0.5, 0.25]

var spawn: SpawnManager
var joints: JointManager
var playing: bool = true
var slow_index: int = 0


func set_playing(p: bool) -> void:
    playing = p
    spawn.sim_paused = not p
    for o in spawn.objects:
        if is_instance_valid(o):
            o.set_sim_paused(not p)
    joints.set_sim_paused(not p)
    state_changed.emit()


func restart() -> void:
    for o in spawn.objects:
        if is_instance_valid(o):
            o.reset_to_home()
    joints.refresh_all()
    set_playing(true)


func cycle_slow() -> float:
    slow_index = (slow_index + 1) % SLOW_LEVELS.size()
    Engine.time_scale = SLOW_LEVELS[slow_index]
    return SLOW_LEVELS[slow_index]


func reset_time() -> void:
    slow_index = 0
    Engine.time_scale = 1.0
