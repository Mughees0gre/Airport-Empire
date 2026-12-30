extends SceneTree
# Render hero_terminal_demo.tscn at 1280x720, report draw calls, save PNG.
# Usage: godot --path . --resolution 1280x720 --script res://environment/hero/tools/capture_hero.gd -- <out_png>

const SCENE := "res://environment/hero/scenes/hero_terminal_demo.tscn"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path: String = args[0] if args.size() > 0 else "res://environment/hero/screenshots/hero_1280x720.png"
	var scene: PackedScene = load(SCENE)
	var node := scene.instantiate()
	root.add_child(node)
	var cam: Camera3D = node.get_node_or_null("OverviewCamera")
	if cam:
		cam.make_current()
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var img := root.get_texture().get_image()
	var err := img.save_png(out_path)
	print("DRAW_CALLS: ", draws)
	print("PRIMITIVES: ", prims)
	print("SAVE: ", err, " ", out_path)
	quit(0)
