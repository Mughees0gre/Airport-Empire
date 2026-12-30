extends SceneTree
## instanced screenshot tool (non-headless, needs a display):
##   godot --path . --resolution 1280x720 --script res://ui/tools/capture.gd -- \
##     res://ui/demo/ui_demo.tscn ui/screenshots/shot.png [state] [WxH]
## Args after `--`: scene path, output PNG, optional state, optional offscreen size.
## state: "" (as loaded: all panels closed) | flights | gates | land |
##        affordable | lowfunds | locked | owned
## WxH (e.g. 2400x1080): render in an offscreen SubViewport of that size with
## the project's canvas_items/expand stretch (base 1152x648). Use this when
## the desktop is smaller than the requested window size.

func _init() -> void:
	_run()

func _find_button(node: Node, button_name: String) -> BaseButton:
	var found: Node = node.find_child(button_name, true, false)
	return found as BaseButton

func _run() -> void:
	var args: Array = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("capture: need scene path and output path")
		quit(2)
		return
	var scene: PackedScene = load(String(args[0]))
	if scene == null:
		push_error("capture: cannot load " + String(args[0]))
		quit(1)
		return
	var state: String = String(args[2]) if args.size() >= 3 else ""
	var offscreen := Vector2i.ZERO
	if args.size() >= 4:
		var parts: PackedStringArray = String(args[3]).split("x")
		if parts.size() == 2:
			offscreen = Vector2i(int(parts[0]), int(parts[1]))
	var inst: Node = scene.instantiate()
	var vp: SubViewport = null
	if offscreen != Vector2i.ZERO:
		# Canvas size after the project's canvas_items/expand stretch (base
		# 1152x648), rendered through a scaled wrapper so the pixels match
		# the requested window size.
		var canvas := Vector2i(1152, 648)
		if offscreen.x * 648 > offscreen.y * 1152:
			canvas = Vector2i(int(roundf(648.0 * float(offscreen.x) / float(offscreen.y))), 648)
		else:
			canvas = Vector2i(1152, int(roundf(1152.0 * float(offscreen.y) / float(offscreen.x))))
		vp = SubViewport.new()
		vp.size = offscreen
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var wrapper := Control.new()
		wrapper.size = Vector2(canvas)
		wrapper.scale = Vector2(float(offscreen.x) / float(canvas.x), float(offscreen.y) / float(canvas.y))
		wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vp.add_child(wrapper)
		wrapper.add_child(inst)
		inst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		root.add_child(inst)
	for i in 6:
		await process_frame
	match state:
		"flights", "gates", "land":
			var btn_name: String = {"flights": "FlightsToggleBtn", "gates": "GatesToggleBtn", "land": "LandBtn"}[state]
			var btn: BaseButton = _find_button(inst, btn_name)
			if btn != null:
				btn.emit_signal("pressed")
		"affordable", "lowfunds", "locked", "owned":
			inst.call("show_land_state", state)
		_:
			pass
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image
	if vp != null:
		img = vp.get_texture().get_image()
	else:
		img = root.get_texture().get_image()
	var out: String = String(args[1])
	var err: Error = img.save_png(out)
	print("CAPTURE ", out, " size=", img.get_size(), " state='", state, "' err=", err)
	quit(0 if err == OK else 1)
