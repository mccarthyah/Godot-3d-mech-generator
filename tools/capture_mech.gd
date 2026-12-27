extends SceneTree
## Renders the mech studio to PNG (front and side views) for visual checks.
## Run under a virtual display in CI:
##   xvfb-run -a godot --rendering-method gl_compatibility --path . \
##     --script res://tools/capture_mech.gd -- /abs/out/mech.png

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/mech.png"
	var studio = load("res://scenes/mech_studio.tscn").instantiate()
	root.add_child(studio)
	for i in 30:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out)
	studio.yaw = 0.0
	studio._update_camera()
	for i in 10:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.replace(".png", "_side.png"))
	print("CAPTURED ", out)
	quit(0)
