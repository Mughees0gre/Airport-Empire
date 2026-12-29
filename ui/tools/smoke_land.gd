extends SceneTree
## Headless smoke test for the land purchase panel's four display states.
##   godot --headless --path . --script res://ui/tools/smoke_land.gd

func _init() -> void:
	_run()

func _run() -> void:
	var scene: PackedScene = load("res://ui/components/land_purchase_panel.tscn")
	if scene == null:
		print("FAIL land panel load")
		quit(1)
		return
	var panel: Node = scene.instantiate()
	root.add_child(panel)
	await process_frame
	var failures: int = 0
	panel.connect("purchase_requested", func(id: StringName) -> void: print("  purchase_requested -> ", id))
	var cases: Array = [
		[0, {"id": "ne_cargo", "display_name": "Northeast Cargo Yard", "description": "Freight apron and warehousing close to the taxiway.", "purchase_price": 7500, "ownership_label": "Available", "is_owned": false, "is_locked": false, "development_label": "Cargo", "requirements_met": true, "requirements_summary": "", "blocked_label": "", "can_request_purchase": true, "balance_known": true, "available_funds": 24500, "can_afford": true}],
		[1, {"id": "ne_cargo", "display_name": "Northeast Cargo Yard", "description": "Freight apron and warehousing close to the taxiway.", "purchase_price": 7500, "ownership_label": "Available", "is_owned": false, "is_locked": false, "development_label": "Cargo", "requirements_met": true, "requirements_summary": "", "blocked_label": "Not enough credits.", "can_request_purchase": true, "balance_known": true, "available_funds": 5000, "can_afford": false}],
		[2, {"id": "se_parking", "display_name": "Southeast Parking Fields", "description": "Long-stay parking on the south-east fields.", "purchase_price": 10000, "ownership_label": "Locked", "is_owned": false, "is_locked": true, "development_label": "Parking", "requirements_met": false, "requirements_summary": "Requires expansion level 3", "blocked_label": "Locked", "can_request_purchase": false, "balance_known": true, "available_funds": 24500, "can_afford": true}],
		[3, {"id": "nw_apron", "display_name": "Northwest Apron", "description": "Aircraft parking apron.", "purchase_price": 5000, "ownership_label": "Owned", "is_owned": true, "is_locked": false, "development_label": "Apron", "requirements_met": true, "requirements_summary": "", "blocked_label": "", "can_request_purchase": false, "balance_known": true, "available_funds": 24500, "can_afford": true}],
	]
	for c in cases:
		panel.call("set_parcel_view", c[1])
		await process_frame
		var got: int = int(panel.call("get_state"))
		var buy: Button = panel.get_node("%BuyButton")
		print("case expected=", c[0], " got=", got, " buy_disabled=", buy.disabled, " buy_text=", buy.text, " size=", (panel as Control).size)
		if got != int(c[0]):
			failures += 1
	# affordable flow: press Buy -> dialog -> confirm -> signal
	panel.call("set_parcel_view", cases[0][1])
	await process_frame
	(panel.get_node("%BuyButton") as Button).emit_signal("pressed")
	await process_frame
	var dialog: Control = panel.get_node("%ConfirmDialog")
	print("dialog visible after Buy: ", dialog.visible)
	dialog.emit_signal("confirmed")
	await process_frame
	print("LAND SMOKE failures=", failures)
	quit(1 if failures > 0 else 0)
