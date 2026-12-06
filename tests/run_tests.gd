extends SceneTree
## Headless QA entry point:  godot --headless --path . -s res://tests/run_tests.gd
## Kept tiny on purpose: a `-s` script is compiled BEFORE the autoloads exist, so it must not name anything
## that uses the GameSettings autoload. The real suite is loaded at runtime, when autoloads are registered.


func _initialize() -> void:
    var suite: Node = (load("res://tests/qa_suite.gd") as GDScript).new()
    root.add_child(suite)
