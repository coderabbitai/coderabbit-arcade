extends CharacterBody2D
const Art = preload("res://modes/beatem_up/reinvent/art.gd")
const Catalog = preload("res://modes/beatem_up/reinvent/catalog.gd")
## Reference-matched 2D hero, retaining the original animation and combat clocks.
const BASE_FRAMES = preload("res://Assets/Character/CodeRabbit/2D/heroes_villains/coderabbit_hero.tres")
const COMBAT_FRAMES = BASE_FRAMES
const MOTION_FRAMES = preload("res://Assets/Character/CodeRabbit/2D/heroes_villains/coderabbit_hero_locomotion.tres")
const MOVE_SPEED := 264.0
const UNARMED_OFFSET := Vector2(0, -51)
const SHEET_POSES := ["idle", "run", "jab", "swing", "kick", "pickup", "hurt"]
const WeaponRig = preload("res://modes/beatem_up/reinvent/weapon_rig.gd")
var arena: Node2D
var body: AnimatedSprite2D
var held: Node2D
var visual_weapon := ""
var block_time := 0.0
## REVIEW's colour: the burst (reinvent/game.gd review_burst) and the card's REVIEW scene use it.
const REVIEW_TINT := Color("79e0c4")
## Hoppy while REVIEW protects him.
const REVIEW_GLOW := Color(0.8, 1.25, 1.1)
var hp := 3
var facing := 1.0
## The way the stick last pointed past the deadzone. A swing keeps its facing, so a turn asked
## for mid-swing waits here for the swing's end or the next step; 0 once idle with no input.
var steer := 0.0
var height := 0.0
var rise := 0.0
var invulnerable := 0.0
var stagger := 0.0
var pickup_time := 0.0
var input_lock := .2
var effects: Dictionary = {}
var shield := false
var weapon := ""
var durability := 0
var combo := 0
var combo_window := 0.0
var hammer_target: Node2D
var swing_left := 0.0
var swing_duration := .3
var swing_fired := false
var queued := false
var attack_weapon := ""
var swing_serial := 0
var last_swing_processed := -1
var knock := Vector2.ZERO
var controlled := true
var review_charge := 0.0
var review_cooldown := 0.0
## REVIEW's own protection after it fires: hits can't land, and unlike the post-hit `invulnerable`
## window Hoppy doesn't blink (the blink means "you were hit"); he glows REVIEW_GLOW instead.
var review_guard := 0.0
var pose_dt := 0.0
var pose_move := Vector2.ZERO
## Drawn unarmed with no carry (knockout.gd sets it while he is airborne); the weapon is kept.
var stowed := false

var seat := 0
var controls := preload("res://app/seat_input.gd").new()

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	add_child(Art.shadow())
	body = AnimatedSprite2D.new()
	body.sprite_frames = COMBAT_FRAMES
	body.offset = UNARMED_OFFSET
	body.scale = Vector2.ONE * Art.BODY_SCALE
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(body)
	held = WeaponRig.new()
	add_child(held)
	held.hide()

func _physics_process(dt: float) -> void:
	if not arena.playing: return
	tick(dt)

func tick(dt: float) -> void:
	review_cooldown = maxf(0,review_cooldown-dt)
	if controlled and controls.held(&"review_burst") and arena.capabilities.review and hp>0 and stagger<=0:
		review_charge += dt
		if review_charge >= .45 and review_cooldown <= 0: activate_review()
	else: review_charge = 0.0
	block_time = maxf(0,block_time-dt)
	invulnerable = maxf(0,invulnerable-dt)
	review_guard = maxf(0,review_guard-dt)
	stagger = maxf(0,stagger-dt)
	input_lock = maxf(0,input_lock-dt)
	pickup_time = maxf(0,pickup_time-dt)
	combo_window = maxf(0,combo_window-dt)
	for key in effects.keys():
		effects[key] -= dt
		if effects[key] <= 0: effects.erase(key)
	if hp <= 0: return
	var movement := Vector2.ZERO
	if controlled and input_lock <= 0 and stagger <= 0:
		movement = controls.movement()
		if effects.has("confused"): movement = -movement
		if absf(movement.x) > .15: steer = signf(movement.x)
		if steer != 0 and swing_left <= 0: facing = steer
		if controls.pressed(&"brawl_jump"): jump()
		if controls.pressed(&"brawl_attack"): request_attack()
		if controls.pressed(&"brawl_pickup") and swing_left <= 0 and height < 20:
			arena.pickup_weapon(self)
	if swing_left > 0:
		swing_left -= dt
		if not swing_fired and swing_left <= swing_duration * .56:
			swing_fired = true
			arena.resolve_swing(self)
			# A swing that stops play (a boss's last hit) hands Hoppy to a scripted sequence; the rest
			# of this tick would overwrite its pose, weapon and flicker.
			if not arena.playing: return
		if swing_left <= 0:
			combo_window = .48
			if steer != 0: facing = steer
			if queued:
				queued = false
				start_attack()
	elif absf(movement.x) <= .15: steer = 0.0
	var speed := MOVE_SPEED
	if effects.has("speed_surge"): speed *= 1.4
	if effects.has("overwhelmed"): speed *= .6
	if swing_left > 0: speed *= .3
	if pickup_time > 0 or stagger > 0: speed = 0
	velocity = movement * speed + knock
	move_and_slide()
	knock = knock.move_toward(Vector2.ZERO,800*dt)
	position = arena.clamp_ground(position)
	if height > 0 or rise > 0:
		height = maxf(0,height+rise*dt)
		rise -= 1150*dt
		if height <= 0: rise = 0
	body.position.y = -height
	body.modulate = REVIEW_GLOW if review_guard > 0 else Color.WHITE
	# REVIEW's glow wins over a leftover post-hit blink: the blink means "you were hit".
	body.modulate.a = .4 if invulnerable > 0 and review_guard <= 0 and int(invulnerable*14)%2==0 else 1.0
	var pose := "idle"
	var base := false
	if stagger > 0: pose = "hurt"
	elif swing_left > 0: pose = attack_pose()
	elif pickup_time > 0: pose = "pickup"
	elif height > 0: pose = "jump"
	elif movement.length() > .1:
		if absf(movement.y) > absf(movement.x)*1.3: pose = "walk_up" if movement.y<0 else "walk_down"
		else:
			pose = "run"
			base = true
	pose_move=movement
	pose_dt=dt
	show_pose(pose,base)
	pose_dt=0.0
	# Keep foot cadence proportional to travel, including analog input and statuses.
	if pose in ["run","walk_up","walk_down"]:
		body.speed_scale=movement.length()*speed/MOVE_SPEED

func show_pose(pose: String, _base := false) -> void:
	if pose=="death": pose="defeat"
	var attacking := swing_left>0
	var progress := clampf(1.0-swing_left/maxf(swing_duration,.001),0,1) if attacking else 0.0
	var sheet_id := shown_weapon(attacking)
	var armed: SpriteFrames = Art.armed_frames(sheet_id)
	var clip := _armed_clip(pose)
	var use_sheet := armed!=null and pose in SHEET_POSES and armed.has_animation(clip)
	# Directional walks already face the camera. Every side pose, including a baked sheet, mirrors.
	body.flip_h = facing<0 and pose not in ["walk_up","walk_down"]
	body.speed_scale=1.0
	if use_sheet:
		if body.sprite_frames!=armed: body.sprite_frames=armed
		_apply_armed_offset(sheet_id)
		if body.animation!=clip: body.play(clip)
		if clip.begins_with("step"):
			# Follow-through stays on the sheet. The old progress>.8 idle snap hid the recovery.
			body.pause()
			body.frame=0 if progress<.30 else 1 if progress<.64 else 2
	else:
		var moving := pose in ["run","walk_up","walk_down"]
		var frames: SpriteFrames = MOTION_FRAMES if moving else COMBAT_FRAMES
		if body.sprite_frames!=frames: body.sprite_frames=frames
		body.offset=UNARMED_OFFSET
		if armed==null and pose in ["jab","swing","kick"] and attacking:
			if progress<.4: pose+="_warning"
			elif progress>.8: pose="idle"
		body.play(pose)
		if attacking and visual_weapon!="" and armed==null: body.pause()
	# Baked attacks already include the windup. The legacy rig still leans into the swing.
	if attacking and sheet_id!="" and armed==null:
		body.position.x=facing*sin(progress*PI)*5
	else: body.position.x=0
	_sync_weapon(pose,progress,attacking)

## The weapon Hoppy is drawn with: the swing's weapon mid-attack, else the one he holds; none
## while stowed.
func shown_weapon(attacking: bool) -> String:
	if stowed: return ""
	return visual_weapon if attacking else weapon

func _armed_clip(pose: String) -> String:
	if pose in ["jab","swing","kick"]: return "step%d" % clampi(combo,1,3)
	if pose=="idle": return "hold_idle"
	if pose=="pickup": return "equip"
	return pose

func _apply_armed_offset(sheet_id: String) -> void:
	body.offset=Art.armed_offset(sheet_id,body.flip_h)

func _sync_weapon(pose: String, progress: float, attacking: bool) -> void:
	var shown := shown_weapon(attacking)
	var mirror := 1.0 if pose in ["walk_up","walk_down"] else facing
	held.position=body.position
	held.scale=Vector2(mirror,1)
	held.z_index=0
	# z_index sorts against the stage, so a negative value hides the carry under the ground.
	# Sibling order draws a carry behind the body (back view, and wherever it would cover the face)
	# while keeping it above the floor.
	var behind: bool=held.carry_behind(shown,pose)
	if behind and held.get_index()>body.get_index():
		move_child(held,body.get_index())
	elif not behind and held.get_index()<body.get_index():
		move_child(held,get_child_count()-1)
	held.animate(shown,combo,progress,attacking,pose_move,pose_dt,pose,body.frame)

func hop(offset_y: float) -> void:
	body.position.y=offset_y
	held.position.y=offset_y

func swing_tip() -> Vector2:
	return held.tip_global()

func activate_review() -> bool:
	if not arena.capabilities.review or review_cooldown>0 or hp<=0: return false
	review_cooldown = 8.0
	review_charge = 0.0
	review_guard = .85
	block_time = .85
	arena.review_burst(position)
	return true

func jump() -> void:
	if height > 0 or stagger > 0: return
	rise = 510
	height = 1
	arena.sound("jump",position)

func request_attack() -> void:
	if hp <= 0 or stagger > 0 or pickup_time > 0: return
	if swing_left > 0:
		if swing_left < .24: queued = true
		return
	start_attack()

func attack_pose() -> String:
	if visual_weapon!="":
		return "swing" if visual_weapon in ["triage_hammer","change_stack_baton"] or combo!=1 else "jab"
	return ["jab","swing","kick"][maxi(0,combo-1)]

func start_attack() -> void:
	# Each swing starts facing the way the stick last asked, so a buffered step can turn.
	if steer != 0: facing = steer
	if combo_window <= 0: hammer_target = null
	combo = combo%3+1 if combo_window > 0 else 1
	attack_weapon = weapon
	visual_weapon = weapon
	swing_duration = float(Catalog.WEAPONS[attack_weapon].time) if attack_weapon != "" else [.3,.38,.46][combo-1]
	swing_left = swing_duration
	combo_window = 0
	swing_fired = false
	swing_serial += 1
	show_pose(attack_pose())
	body.frame = 0
	arena.sound(["jab","swing","kick"][combo-1],position)

func equip(kind: String) -> void:
	weapon = kind
	durability = Catalog.WEAPONS[kind].uses
	pickup_time = .3
	combo = 0
	combo_window = 0
	arena.sound("pickup",position)

func spend_weapon() -> void:
	if weapon == "": return
	durability -= 1
	if durability <= 0:
		arena.fx("capabilities_fx","unlock_sparkle",position-Vector2(0,40),.5,.5)
		weapon = ""
		durability = 0
		arena.sound("break",position)
		arena.toast("WEAPON BROKEN — back to combos")

func apply_effect(kind: String) -> void:
	if kind=="random_buff": kind=["review_shield","speed_surge","health_capsule"][arena.rng.randi_range(0,2)]
	if kind == "health_capsule": hp = mini(3,hp+1)
	elif kind == "review_shield": shield = true
	elif kind == "score_coin": arena.score += 100
	else:
		effects[kind] = {"speed_surge":8.0,"confused":3.0,"strength_down":5.0,"overwhelmed":5.0}.get(kind,4.0)

func take_hit(source: Vector2, status := "", force := 180.0) -> bool:
	if hp <= 0 or invulnerable > 0 or review_guard > 0 or height > 38: return false
	invulnerable = 1.25
	if shield:
		shield = false
		arena.toast("REVIEW SHIELD BLOCKED A HIT")
		return false
	hp -= 1
	arena.player_damaged()
	stagger = .32
	swing_left = 0
	queued = false
	combo = 0
	combo_window = 0
	knock = (position-source).normalized()*force
	if status != "": apply_effect(status)
	arena.sound("hurt",position)
	arena.shake = 8
	if hp <= 0:
		body.position.x=0
		arena.fighter_down(self, source)
	return true
