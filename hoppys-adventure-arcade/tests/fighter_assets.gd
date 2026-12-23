extends SceneTree
## Asset contract and visual capture only; no claims about combat or match balance.
const Visual = preload("res://scenes/fighter/assets/fighter_visual.gd")
const Movement = preload("res://scenes/fighter/assets/movement.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func run() -> void:
	if not root.is_node_ready():
		await root.ready
	await process_frame
	var frames := load("res://Assets/fighter/characters/platformer_fighter.tres") as SpriteFrames
	var library := load("res://Assets/fighter/characters/runner_combat.tres") as AnimationLibrary
	check(frames.get_animation_names().size() == 17, "17 sprite states")
	check(library.get_animation_list().size() == 17, "17 model states")
	for state in Visual.STATES:
		check(frames.has_animation(state) and library.has_animation(state), String(state))
		for i in frames.get_frame_count(state):
			var texture := frames.get_frame_texture(state, i) as AtlasTexture
			check(texture != null and Rect2(Vector2.ZERO, texture.atlas.get_size()).encloses(texture.region), "valid atlas region")
			check(texture.get_image().get_used_rect().has_area(), "nonempty cel")
		var clip := library.get_animation(state)
		check(clip.length > 0.0, "positive animation duration")
		for track in clip.get_track_count():
			check(clip.track_get_type(track) != Animation.TYPE_METHOD, "visuals cannot call damage methods")
	var audio: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://Assets/fighter/audio_catalog.json"))
	for cue: Dictionary in audio.cues.values():
		var stream := load(cue.resource) as AudioStream
		check(stream != null and stream.get_length() > 0, "audio reference loads")
	root.size = Vector2i(1280, 720)
	var scene: Node3D = load("res://scenes/fighter/asset_review.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.animate = false
	await process_frame
	var output := ProjectSettings.globalize_path("res://../docs/previews/fighter")
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(output)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output.path_join("pier.png")) == OK, "pier preview")
	for i in 2:
		var p: Movement = scene.players[i]
		var inward := p.facing
		var dt := 1.0 / 60
		p.step(dt, 0, true, false, false)
		check(p.ducking, "duck on pier")
		for tick in 60:
			p.step(dt, 0, false, tick == 0, false)
			scene.show_movement()
		check(p.support == i + 1, "jump through side deck and land")
		for tick in 60:
			p.step(dt, inward if tick < 28 else 0.0, false, tick == 0, false)
		check(p.support == 3, "reach center from side")
		p.step(dt, 0, true, true, false)
		check(p.support == -1 and p.velocity.y < 0, "drop through center")
		p.step(dt, 0, false, false, true)
		check(p.diving, "aerial dive")
		for tick in 30:
			p.step(dt, 0, false, false, false)
		check(p.support >= 0 and not p.diving, "dive lands")
		p.position = Vector2(11.1, 0)
		for tick in 40:
			p.step(dt, 0, false, false, false)
		check(p.position == p.spawn, "fall resets to spawn")
	scene.set_review(true)
	check(scene.fighters.size() == 4, "four review slots")
	for state in Visual.STATES.size():
		scene.state_index = state
		for direction in 8:
			scene.direction_index = direction
			scene.refresh(0.45)
			for fighter: Node3D in scene.fighters:
				check(fighter.facing.is_normalized(), "normalized presentation facing")
	if DisplayServer.get_name() != "headless":
		for state in [0, 2, 5, 7, 9, 14, 16]:
			scene.state_index = state
			scene.direction_index = 2
			scene.refresh(0.45)
			await process_frame
			await RenderingServer.frame_post_draw
			var error := root.get_texture().get_image().save_png(output.path_join(String(Visual.STATES[state]) + ".png"))
			check(error == OK, "saved preview")
	scene.queue_free()
	await process_frame
	await root.get_node("AudioService").settle()
	print("Fighter assets: ", failures, " failures; 17 states, eight facings, four visual slots.")
	quit(1 if failures else 0)
