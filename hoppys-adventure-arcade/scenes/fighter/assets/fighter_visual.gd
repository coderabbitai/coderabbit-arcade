extends Node3D
## Presentation adapter only. Caller supplies facing, state and normalized animation time.
const Marker = preload("res://scenes/fighter/assets/player_marker.gd")
const RUNNER := preload("res://scenes/runner/player/hoppy_runner_visual.tscn")
const AIR := preload("res://Assets/Character/Hoppy/2D/hoppy-sprite-pack/hoppy/platformer.tres")
const COMBAT := preload("res://Assets/fighter/characters/platformer_fighter.tres")
const STATES: Array[StringName] = [&"idle", &"move", &"light_1", &"light_2", &"light_3", &"heavy", &"special_1", &"special_2", &"block_enter", &"block_hold", &"block_exit", &"guard_break", &"dodge", &"hit", &"ko", &"respawn", &"victory"]
@export_enum("platformer", "runner") var character := "platformer"
@export_range(0, 3) var slot := 0
var marker: Node3D
var sprite: AnimatedSprite3D
var runner: Node3D
var current_state: StringName = &"idle"
var facing := Vector2(1, 0)

func _ready() -> void:
	marker = Marker.new()
	marker.slot = slot
	add_child(marker)
	if character == "platformer":
		sprite = AnimatedSprite3D.new()
		sprite.sprite_frames = COMBAT
		sprite.pixel_size = 2.0 / 68.0
		sprite.offset = Vector2(0, 40)
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		add_child(sprite)
	else:
		runner = RUNNER.instantiate()
		# Original model measures approximately 1.7 m to ear tips.
		runner.scale = Vector3.ONE * 1.15
		add_child(runner)
		runner.set_process(false)
		runner.set_physics_process(false)
		var player: AnimationPlayer = runner.animation_player
		for connection: Dictionary in player.animation_finished.get_connections():
			player.animation_finished.disconnect(connection.callable)
		player.add_animation_library("fighter", load("res://Assets/fighter/characters/runner_combat.tres"))
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	set_pose(&"idle", 0.0, facing)

func set_pose(state: StringName, progress: float, direction: Vector2) -> void:
	var airborne := state in [&"jump", &"fall"]
	assert(airborne or state in STATES)
	current_state = state
	if direction.length_squared() > 0.001:
		facing = direction.normalized()
	marker.face(facing)
	if sprite:
		sprite.sprite_frames = AIR if airborne else COMBAT
		sprite.animation = (&"jump_rise" if state == &"jump" else &"jump_fall") if airborne else state
		sprite.flip_h = facing.x < -0.01
		var count := sprite.sprite_frames.get_frame_count(sprite.animation)
		sprite.frame = mini(count - 1, int(clampf(progress, 0.0, 1.0) * count))
	else:
		runner.rotation.y = atan2(-facing.x, -facing.y)
		var player: AnimationPlayer = runner.animation_player
		var clip := state if airborne else StringName("fighter/" + String(state))
		player.play(clip, 0.0)
		player.seek(clampf(progress, 0.0, 1.0) * player.get_animation(clip).length, true)
