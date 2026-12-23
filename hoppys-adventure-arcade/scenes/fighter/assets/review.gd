extends Node3D
## Two local movement slots. Tab switches to the four-slot pose viewer.
const Movement = preload("res://scenes/fighter/assets/movement.gd")
const KEYS := [[KEY_A, KEY_D, KEY_S, KEY_W, KEY_F], [KEY_LEFT, KEY_RIGHT, KEY_DOWN, KEY_UP, KEY_SLASH]]
var players: Array[Movement] = []
var jumps := [false, false]
var dives := [false, false]
var reviewing := false
const Arena = preload("res://scenes/fighter/assets/bay_plaza.gd")
const Visual = preload("res://scenes/fighter/assets/fighter_visual.gd")
const Hud = preload("res://scenes/fighter/assets/hud.gd")
const Effect = preload("res://scenes/fighter/assets/combat_effect.gd")
var fighters: Array[Node3D] = []
var hud: Control
var state_index := 0
var direction_index := 2
var clock := 0.0
var animate := true
var effects: Array[Node3D] = []
var effect_names: Array[String] = ["hit", "block", "review_burst", "guard_break"]

func _ready() -> void:
	add_child(Arena.new())
	var camera := Camera3D.new()
	camera.fov = 26
	camera.position = Vector3(0, 10, 35)
	add_child(camera)
	camera.look_at(Vector3(0, 4.1, 0))
	camera.current = true
	get_viewport().size_changed.connect(frame_stage.bind(camera))
	frame_stage(camera)
	for i in 4:
		var fighter := Visual.new()
		fighter.character = "platformer" if i % 2 == 0 else "runner"
		fighter.slot = i
		fighter.position = Arena.SPAWNS[i]
		add_child(fighter)
		fighters.append(fighter)
		var effect := Effect.new()
		effect.effect = effect_names[i]
		effect.position = fighter.position + Vector3(1.4, 0, 0)
		add_child(effect)
		effects.append(effect)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	for i in 2:
		players.append(Movement.new(Arena.SPAWNS[i]))
	set_review(false)

func frame_stage(camera: Camera3D) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / viewport_size.y
	camera.fov = rad_to_deg(2 * atan(tan(deg_to_rad(13)) * maxf(1.0, 1.55 / aspect)))

func set_review(enabled: bool) -> void:
	reviewing = enabled
	hud.movement = not enabled
	jumps.fill(false)
	dives.fill(false)
	for i in 4:
		fighters[i].visible = enabled or i < 2
		fighters[i].position = Arena.SPAWNS[i]
		fighters[i].scale = Vector3.ONE
		effects[i].visible = enabled
	if enabled:
		refresh(0.0)
	else:
		for player in players:
			player.reset()
		show_movement()
	hud.queue_redraw()

func _physics_process(delta: float) -> void:
	if reviewing:
		return
	for i in 2:
		var keys: Array = KEYS[i]
		var axis := int(Input.is_key_pressed(keys[1])) - int(Input.is_key_pressed(keys[0]))
		players[i].step(delta, axis, Input.is_key_pressed(keys[2]), jumps[i], dives[i])
		jumps[i] = false
		dives[i] = false

func show_movement() -> void:
	for i in 2:
		var p := players[i]
		var fighter := fighters[i]
		fighter.position = Vector3(p.position.x, p.position.y, 0)
		fighter.scale.y = 0.55 if p.ducking else 1.0
		var pose := &"move" if absf(p.velocity.x) > 0.1 else &"idle"
		var phase := fmod(clock * 1.6, 1.0)
		if p.ducking or p.diving:
			pose = &"dodge" if p.diving else &"block_hold"
			phase = 0.5
		elif p.support < 0:
			pose = &"jump" if p.velocity.y > 0 else &"fall"
			phase = 0.55
		fighter.set_pose(pose, phase, Vector2(p.facing, 0))

func _process(delta: float) -> void:
	if animate or not reviewing:
		clock += delta
	if not reviewing:
		show_movement()
		return
	refresh(fmod(clock, 2.0) / 2.0)

func refresh(progress: float) -> void:
	var direction := Vector2(sin(direction_index * PI / 4), -cos(direction_index * PI / 4))
	hud.panels.clear()
	for i in fighters.size():
		fighters[i].set_pose(Visual.STATES[state_index], progress, direction)
		effects[i].seek(progress if state_index > 1 else 1.0)
		hud.panels.append({"name": "PLATFORMER" if i % 2 == 0 else "RUNNER", "state": String(Visual.STATES[state_index]).to_upper(), "hp": [100, 76, 54, 100][i], "stocks": [3, 2, 1, 3][i], "guard": [1.0, 0.7, 0.35, 1.0][i], "s1": "READY", "s2": "READY"})
	hud.caption = "SAMPLE HUD  •  SPACE: next pose  /  LEFT–RIGHT: facing  /  A: animate  •  %s (%d/17)  •  No combat simulation" % [Visual.STATES[state_index], state_index + 1]
	hud.queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey:
		if event.keycode == KEY_TAB:
			set_review(not reviewing)
			return
		if not reviewing:
			for i in 2:
				if event.keycode == KEYS[i][3]:
					jumps[i] = true
				if event.keycode == KEYS[i][4]:
					dives[i] = true
			if event.keycode == KEY_R:
				set_review(false)
			return
		match event.keycode:
			KEY_SPACE:
				state_index = (state_index + 1) % Visual.STATES.size()
				clock = 0.0
			KEY_RIGHT:
				direction_index = (direction_index + 1) % 8
			KEY_LEFT:
				direction_index = (direction_index + 7) % 8
			KEY_A:
				animate = not animate
