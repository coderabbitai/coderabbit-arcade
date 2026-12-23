extends SceneTree
## Rebuild only Fighter-local animation assets; original imported clips remain read-only.
const DEST := "res://Assets/fighter/characters/runner_combat.tres"
const MODEL := preload("res://Assets/runner/hoppy_hero/hoppy_hero.glb")

func _initialize() -> void:
	var model := MODEL.instantiate()
	root.add_child(model)
	var player := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var library := AnimationLibrary.new()
	var aliases := {"idle": "idle", "move": "run", "dodge": "lane_dash_left",
		"hit": "hurt", "ko": "dead", "respawn": "land", "victory": "victory",
		"special_1": "lane_dash_right", "block_enter": "shield_brace",
		"block_hold": "shield_brace", "block_exit": "idle", "guard_break": "hurt"}
	for key: String in aliases:
		var clip := player.get_animation(aliases[key]).duplicate(true) as Animation
		# The asset library has no callbacks, audio events or authoritative movement.
		for track in range(clip.get_track_count() - 1, -1, -1):
			if clip.track_get_type(track) == Animation.TYPE_METHOD:
				clip.remove_track(track)
		clip.loop_mode = Animation.LOOP_LINEAR if key in ["idle", "move", "block_hold"] else Animation.LOOP_NONE
		if key == "block_hold":
			clip = held_pose(clip, 0.16)
		if key == "block_exit":
			clip.length = 0.18
		library.add_animation(key, clip)
	var punches := {
		"light_1": [0.36, {"arm_R": Vector3(-0.8, 0, -0.45), "chest": Vector3(0, -0.18, 0)}],
		"light_2": [0.40, {"arm_L": Vector3(-0.8, 0, 0.45), "chest": Vector3(0, 0.22, 0)}],
		"light_3": [0.55, {"leg_R": Vector3(-0.9, 0, 0), "chest": Vector3(-0.18, -0.2, 0)}],
		"heavy": [0.8, {"arm_L": Vector3(-0.9, 0, 0.3), "arm_R": Vector3(-0.9, 0, -0.3), "chest": Vector3(0.3, 0, 0)}],
		"special_2": [0.9, {"leg_L": Vector3(-1.15, 0, 0), "shin_L": Vector3(0.35, 0, 0), "chest": Vector3(-0.25, 0.25, 0)}]
	}
	for key: String in punches:
		var spec: Array = punches[key]
		var clip := held_pose(player.get_animation("idle"), 0.0)
		clip.length = spec[0]
		clip.loop_mode = Animation.LOOP_NONE
		for track in clip.get_track_count():
			var bone := String(clip.track_get_path(track)).get_slice(":", 1)
			if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D or not spec[1].has(bone):
				continue
			var base: Quaternion = clip.track_get_key_value(track, 0)
			var angle: Vector3 = spec[1][bone]
			clip.track_insert_key(track, clip.length * 0.28, base * Quaternion.from_euler(-angle * 0.3))
			clip.track_insert_key(track, clip.length * 0.44, base * Quaternion.from_euler(angle))
			clip.track_insert_key(track, clip.length * 0.62, base * Quaternion.from_euler(angle * 0.8))
			clip.track_insert_key(track, clip.length, base)
		library.add_animation(key, clip)
	assert(ResourceSaver.save(library, DEST) == OK)
	print("Saved Fighter runner library: ", library.get_animation_list())
	model.queue_free()
	await process_frame
	await root.get_node("AudioService").settle()
	quit()

func held_pose(source: Animation, time: float) -> Animation:
	var clip := source.duplicate(true) as Animation
	clip.length = 0.5
	for track in clip.get_track_count():
		var key := source.track_find_key(track, time, Animation.FIND_MODE_APPROX)
		key = maxi(0, key)
		var value: Variant = source.track_get_key_value(track, key)
		while clip.track_get_key_count(track) > 0:
			clip.track_remove_key(track, 0)
		clip.track_insert_key(track, 0.0, value)
	return clip
