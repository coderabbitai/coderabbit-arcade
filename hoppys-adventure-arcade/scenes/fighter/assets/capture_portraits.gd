extends SceneTree
## Run with a renderer to regenerate transparent portraits from the actual visual adapters.
const Visual = preload("res://scenes/fighter/assets/fighter_visual.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if not root.is_node_ready():
		await root.ready
	await process_frame
	var view := SubViewport.new()
	view.size = Vector2i(256, 256)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_energy = 0.8
	view.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	view.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.3
	camera.position = Vector3(-1.5, 1.2, -4)
	view.add_child(camera)
	camera.look_at(Vector3(0, 1, 0))
	for kind: String in ["platformer", "runner"]:
		var visual := Visual.new()
		visual.character = kind
		view.add_child(visual)
		visual.marker.hide()
		visual.set_pose(&"idle", 0.0, Vector2(0, -1))
		await process_frame
		await RenderingServer.frame_post_draw
		var path := "res://Assets/fighter/characters/" + kind + "_portrait.png"
		assert(view.get_texture().get_image().save_png(ProjectSettings.globalize_path(path)) == OK)
		visual.queue_free()
		await process_frame
	view.queue_free()
	await process_frame
	await root.get_node("AudioService").settle()
	print("Saved two transparent fighter portraits.")
	quit()
