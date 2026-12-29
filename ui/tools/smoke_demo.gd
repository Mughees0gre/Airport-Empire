extends SceneTree
## Headless smoke test for ui/demo/ui_demo.tscn: switches every land state,
## performs the mock purchase, prints balance/visibility evidence.
##   godot --headless --path . --script res://ui/tools/smoke_demo.gd

func _init() -> void:
	_run()

func _run() -> void:
	var scene: PackedScene = load("res://ui/demo/ui_demo.tscn")
	if scene == null:
		print("FAIL demo load")
		quit(1)
		return
	var demo: Node = scene.instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	var failures: int = 0
	var land: Node = demo.get_node("%LandPanel")
	for pair in [["affordable", 0], ["lowfunds", 1], ["locked", 2], ["owned", 3]]:
		demo.call("show_land_state", pair[0])
		await process_frame
		var got: int = int(land.call("get_state"))
		print("demo state ", pair[0], " -> panel_state=", got, " visible=", land.visible)
		if got != int(pair[1]):
			failures += 1
	demo.call("hide_land_panel")
	await process_frame
	print("after hide: land visible=", land.visible)
	# Full mock purchase flow from the affordable state.
	demo.call("show_land_state", "affordable")
	await process_frame
	(land.get_node("%BuyButton") as Button).emit_signal("pressed")
	await process_frame
	var dialog: Control = land.get_node("%ConfirmDialog")
	print("dialog visible: ", dialog.visible)
	dialog.emit_signal("confirmed")
	await process_frame
	await process_frame
	print("after purchase: panel_state=", int(land.call("get_state")), " (3=owned expected)")
	if int(land.call("get_state")) != 3:
		failures += 1
	print("DEMO SMOKE failures=", failures)
	quit(1 if failures > 0 else 0)
