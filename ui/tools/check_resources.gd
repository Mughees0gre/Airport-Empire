extends SceneTree
## Headless checker: loads every path passed after `--` and reports.
## Usage: godot --headless --path . --script res://ui/tools/check_resources.gd -- res://ui/theme/ui_theme.tres ...
## Exit 0 = all loaded, 1 = at least one failure.

func _init() -> void:
	var paths: Array = OS.get_cmdline_user_args()
	var failures: int = 0
	if paths.is_empty():
		push_error("check_resources: no paths given")
		quit(2)
		return
	for p in paths:
		var res: Resource = load(p)
		if res == null:
			failures += 1
			print("FAIL load: ", p)
		else:
			print("OK   load: ", p, " -> ", res.get_class())
	quit(1 if failures > 0 else 0)
