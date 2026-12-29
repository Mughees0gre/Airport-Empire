extends SceneTree
## instanced screenshot tool (non-headless, needs a display — use Xvfb):
##   xvfb-run -a godot --path . --resolution 1280x720 \
##     --script res://ui/tools/capture.gd -- res://ui/demo/ui_demo.tscn /tmp/shot.png
## First user arg = scene path, second = output PNG path.

func _init() -> void:
	_run()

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
	var inst: Node = scene.instantiate()
	root.add_child(inst)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var out: String = String(args[1])
	var err: Error = img.save_png(out)
	print("CAPTURE ", out, " size=", img.get_size(), " err=", err)
	quit(0 if err == OK else 1)
