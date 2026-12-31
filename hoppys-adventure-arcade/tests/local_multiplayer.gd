extends SceneTree
## Exercise the same controller events, hub, route instances and hotplug path as the booth.
const FakePads := preload("res://tests/support/fake_pads.gd")
const IDS := [2, 5, 7, 9, 12]
var pads := FakePads.new()
var party: Node
var router: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count: await physics_frame

func plug(id: int) -> void:
	pads.plug(id, "DualSense Wireless Controller", "identical-dualsense", 0x054c)
	Input.joy_connection_changed.emit(id, true)

func unplug(id: int) -> void:
	pads.unplug(id)
	Input.joy_connection_changed.emit(id, false)

func button(id: int, index: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = id
	event.button_index = index
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(id: int, index: JoyButton) -> void:
	button(id, index, true)
	button(id, index, false)

func axis(id: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = id
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func visit(route: String) -> void:
	var error := change_scene_to_file(router.ROUTES[route])
	if error != OK:
		# scene_changed never fires for a scene that fails to load, so stop here instead of waiting on it.
		push_error("The %s route doesn't load: %s" % [route, error_string(error)])
		quit(1)
		return
	await scene_changed
	await frames(2)

func run() -> void:
	party = root.get_node("LocalParty")
	router = root.get_node("AppRouter")
	if not OS.get_cmdline_user_args().has("--local-coop"):
		party.configure(PackedStringArray(["--booth", "--local-coop=false"]))
		await visit("hub")
		tap(2, JOY_BUTTON_LEFT_STICK)
		check(party.roster == null and party.size == 0, "Neither ordinary nor booth launch opts into co-op")
		check(not party.hold_for_reconnect(), "Solo play cannot inherit a party pause")
		party.configure(PackedStringArray(["--local-coop"]))
	check(party.roster != null, "The explicit launch option installs party input")
	root.get_node("ControllerService").use_hardware(pads)
	party.use_hardware(pads)
	await visit("hub")
	for id in IDS: plug(id)
	axis(5, 0.8)
	axis(5, 0.0)
	tap(5, JOY_BUTTON_DPAD_RIGHT)
	check(party._solo_device == -1, "Hub navigation cannot claim P1 at the next join")
	party.reset()
	check(party.size == 0, "Connecting and stick motion leave all seats free")
	for id in IDS: tap(id, JOY_BUTTON_LEFT_STICK)
	tap(2, JOY_BUTTON_LEFT_STICK)
	check(party.size == 4 and party.roster.role_of(12) == &"", "Four unique join presses fill four seats")
	for i in 4:
		check(party.roster.device_for(party.ROLES[i]) == IDS[i], "Seats follow join order")
	await platformers()
	await brawlers()
	await runner()
	await booth_handoff()
	await runner_drop_in()
	unload_current_scene()
	await frames(5)
	await root.get_node("AudioService").settle()
	print("LOCAL MULTIPLAYER: ", failures, " failure(s)")
	quit(1 if failures else 0)

func platformers() -> void:
	for route in ["bay_area_blitz", "orbital_ops", "enchanted_repo"]:
		await visit(route)
		var level := current_scene
		level._resume()
		tap(12, JOY_BUTTON_START)
		check(not paused, "An unjoined pad cannot pause " + route)
		await frames(25)
		check(level.team.members.size() == 4, route + " spawns four players")
		var xs := PackedFloat32Array()
		for actor in level.team.members: xs.append(actor.position.x)
		axis(7, 1.0)
		button(12, JOY_BUTTON_DPAD_LEFT, true)
		await frames(12)
		axis(7, 0.0)
		button(12, JOY_BUTTON_DPAD_LEFT, false)
		for i in 4:
			var dx: float = level.team.members[i].position.x - xs[i]
			check(dx > 10.0 if i == 2 else absf(dx) < 1.0, "%s: P3 owns its axis, P%d delta %.1f" % [route, i + 1, dx])
		if route == "bay_area_blitz":
			button(9, JOY_BUTTON_A, true)
			await frames(3)
			check(level.team.members[3].velocity.y < -100 and level.player.is_on_floor(), "P4 jumps independently")
			button(9, JOY_BUTTON_A, false)
			await hotplug(level)
			var fallen: Node = level.team.members[2]
			fallen.shield = true
			fallen._die()
			check(fallen.shield and not fallen.bubble.visible, "A pitfall hides the stored shield")
			level._start_encounter()
			check(not fallen.dead and fallen.hp == 1 and fallen.bubble.active and fallen.bubble.visible,
				"Revival at the arena restores the shield bubble")
		level.team.members[0]._die()
		check(not level.finished and level.player.hp > 0, "Survivors keep playing after P1 falls")
		for i in range(1, 4): level.team.members[i]._die()
		check(level.finished, "The last knockout ends the level")

func hotplug(level: Node) -> void:
	var saved: CharacterBody2D = level.team.members[1]
	saved.hp = 2
	var position_before := saved.position
	button(5, JOY_BUTTON_DPAD_RIGHT, true)
	unplug(5)
	unplug(9)
	await frames(5)
	check(paused and saved.position == position_before, "Disconnect holds the game and avatar")
	for down in [true, false]:
		var simulated_pause := InputEventAction.new()
		simulated_pause.action = &"pause"
		simulated_pause.pressed = down
		Input.parse_input_event(simulated_pause)
		Input.flush_buffered_events()
	tap(12, JOY_BUTTON_START)
	await frames(2)
	check(paused and not router.busy and current_scene == level and party.size == 4,
		"Neither a synthetic pause nor a spare pad can abandon a disconnected party")
	plug(8)
	plug(11)
	check(party.roster.is_waiting(&"p2") and party.roster.is_waiting(&"p4"), "Identical pads leave ambiguous seats reserved")
	tap(8, JOY_BUTTON_Y)
	check(paused and party.roster.device_for(&"p4") == 8, "P4 can reclaim first")
	tap(11, JOY_BUTTON_B)
	check(not paused and party.roster.device_for(&"p2") == 11, "Last reconnect resumes")
	await frames(5)
	check(saved == level.team.members[1] and saved.hp == 2 and saved.position == position_before, "A new device ID keeps P2's avatar, health and position, with no stuck direction")
	button(5, JOY_BUTTON_DPAD_RIGHT, false)
	level._pause()
	unplug(7)
	plug(13)
	check(paused and level.pause_menu.is_open(), "A unique reconnect preserves a player pause")
	unplug(13)
	plug(7)
	level._resume()
	unplug(8)
	plug(9)

func brawlers() -> void:
	for route in ["code_city_brawl", "heroes_vs_villains"]:
		await visit(route)
		var game := current_scene
		game.test_mode = true
		game.begin_play()
		await frames(18)
		var actors: Array = game.team.members.duplicate()
		check(actors.size() == 4, route + " spawns four fighters")
		var start: Vector2 = actors[1].position
		var p1_start: Vector2 = actors[0].position
		button(11, JOY_BUTTON_DPAD_RIGHT, true)
		await frames(14)
		button(11, JOY_BUTTON_DPAD_RIGHT, false)
		check(actors[1].position.x > start.x + 15 and actors[0].position == p1_start, route + " isolates movement")
		button(7, JOY_BUTTON_X, true)
		await frames(2)
		check(actors[2].swing_left > 0 and actors[1].swing_left == 0, route + " isolates attacks")
		button(7, JOY_BUTTON_X, false)
		var weapon := "review_stamp" if route == "heroes_vs_villains" else "debug_stick"
		game.drop(weapon, actors[3].position)
		button(9, JOY_BUTTON_Y, true)
		await frames(2)
		button(9, JOY_BUTTON_Y, false)
		check(actors[3].weapon == weapon and actors[0].weapon == "", route + " grants the weapon to its collector")
		actors[0].hp = 1
		actors[0].take_hit(actors[0].position - Vector2.RIGHT)
		check(game.playing and game.player != actors[0], "P1 knockout hands the camera and fight to a survivor")
		game.enter_room(1)
		check(actors[0].hp == 1 and actors[0].position.x > 1280, "Next room rallies fallen teammates")
		game.start_stage(1)
		check(game.team.members.size() == 4 and game.team.members[1] != actors[1], "Fresh stage recreates four fighters")
		brawler_contacts(game, route)

func brawler_contacts(game: Node, route: String) -> void:
	var fighters: Array = game.team.members
	var point := Vector2(650, 550)
	for fighter in fighters:
		fighter.position = point + Vector2(300, 0)
		fighter.invulnerable = 0.0
	fighters[0].position = point
	fighters[0].height = 50
	fighters[1].position = point + Vector2(31, 24)
	fighters[1].hp = 2
	game.drop("coffee" if route == "code_city_brawl" else "health_capsule", point)
	game._tick_items(0.0)
	check(fighters[1].hp == 3, route + " jumping P1 does not block a grounded collector")
	if route == "heroes_vs_villains":
		hammer_combo(game)
		return
	fighters[0].height = 0
	fighters[0].position = point + Vector2(0, 26)
	fighters[1].hp = 3
	game.projectile(point, Vector2.RIGHT)
	game._tick_threats(0.0)
	check(fighters[1].hp == 2 and game.bullets.is_empty(), "Rectangular projectile contact beats radial distance")
	fighters[0].position = point - Vector2(21, 0)
	fighters[2].position = point + Vector2(50, 0)
	fighters[1].hp = 3
	fighters[1].invulnerable = 0.0
	var enemy: Node2D = game.spawn_enemy("cli_gremlin", point)
	enemy.state = "attack"
	enemy.facing = 1
	enemy.tick(0.0)
	check(fighters[0].hp == 3 and fighters[1].hp == 2 and fighters[2].hp == 2, "Melee reaches both fighters in front, not the nearest behind")
	game.call_mini_boss()
	game.boss.position = point
	game.boss.move = "dash"
	fighters[0].height = 50
	for fighter in fighters:
		fighter.hp = 3
		fighter.invulnerable = 0.0
	game.boss._tick_active(0.0)
	check(fighters[0].hp == 3 and fighters[1].hp == 2 and fighters[2].hp == 2, "Jumping P1 does not screen grounded teammates from a dash")

func hammer_combo(game: Node) -> void:
	game.begin_play()
	game.capabilities.triage = false
	var wielder: Node = game.team.members[1]
	wielder.position = Vector2(230, 550)
	wielder.facing = 1
	var target: Node = game.spawn_enemy("hallucinated_api_gremlin", Vector2(305, 550))
	target.hp = 20
	wielder.equip("triage_hammer")
	wielder.start_attack()
	game.resolve_swing(wielder)
	wielder.swing_left = 0.0
	wielder.combo_window = 0.48
	game._tick_capabilities(0.0)
	check(target.hp == 16 and wielder.hammer_target == target, "An idle P1 does not cancel P2's hammer mark")
	wielder.start_attack()
	game.resolve_swing(wielder)
	check(target.hp == 11, "P2 receives bonus damage on the chained swing")
	game.create_zone(target.position, game.team.members[0])
	game.create_zone(target.position, wielder)
	game._tick_capabilities(0.0)
	check(target.hp == 8, "Only the hammer wielder's zone gets the bonus")
	wielder.swing_left = 0.0
	game._tick_capabilities(0.0)
	check(wielder.hammer_target == null, "The mark expires with its owner's combo")

func runner_drop_in() -> void:
	party.reset()
	await visit("runner_game")
	var game := current_scene
	game.start_run(42)
	await frames(25)
	tap(11, JOY_BUTTON_A)
	await frames(4)
	for kind in [&"approve_shield", &"lgtm", &"code_review"]:
		game.effect_manager.apply(kind)
	await frames(16)
	var remaining: float = game.effect_manager.get_active_effects().get(&"lgtm", {}).get("remaining", 0.0)
	check(remaining > 0.0 and remaining < game.effect_manager.duration_for(&"lgtm"), "Timed effect partially elapsed before joining")
	var collected: int = game.effect_manager.power_ups_collected
	tap(2, JOY_BUTTON_LEFT_STICK)
	await frames(2)
	check(game.runners.size() == 2, "Active runner can be joined")
	if game.runners.size() != 2: return
	var newcomer: CharacterBody3D = game.runners[1]
	check(game.player.hurtbox.monitorable and not newcomer.hurtbox.monitorable, "Only the joining runner gets hazard grace")
	check(newcomer.visual._shield_requested and newcomer.visual._auras.has(&"lgtm") and newcomer.visual._auras.has(&"code_review"),
		"New runner shows the stored shield, timed aura and held bonus")
	var after_join: float = game.effect_manager.get_active_effects().get(&"lgtm", {}).get("remaining", 0.0)
	check(after_join > 0.0 and after_join <= remaining, "Joining cannot cancel or refresh the team timer")
	check(collected == game.effect_manager.power_ups_collected, "Joining cannot replay a pickup")
	await frames(100)
	check(newcomer.hurtbox.monitorable, "Joining runner becomes vulnerable again")
	game._on_caught()
	tap(7, JOY_BUTTON_LEFT_STICK)
	await frames(2)
	check(game.runners.size() == 3 and game.runners[2]._dead and not game.runners[2].controls_enabled,
		"Joining a defeated team keeps a seat without running")
	game.start_run(42)
	check(game.runners.size() == 3 and not game.runners[2]._dead and not newcomer.visual._shield_requested,
		"Retry rallies the late runner and clears old effects")

func runner() -> void:
	await visit("runner_game")
	var game := current_scene
	game.start_run(42)
	await frames(25)
	tap(7, JOY_BUTTON_A)
	await frames(4)
	check(game.player.controls_enabled and game.runners[3].controls_enabled, "Skipping the opening hands control to all runners")
	check(game.runners.size() == 4, "Runner has four live hurtboxes")
	var first: int = game.player.target_lane
	button(11, JOY_BUTTON_DPAD_RIGHT, true)
	await frames(4)
	button(11, JOY_BUTTON_DPAD_RIGHT, false)
	check(game.runners[1].target_lane == 1 and game.player.target_lane == first, "P2 can change lanes while P1 holds")
	unplug(7)
	var distance: float = game.distance
	await frames(4)
	check(paused and game.distance == distance, "Runner clock freezes for a disconnected teammate")
	button(11, JOY_BUTTON_DPAD_UP, true)
	button(9, JOY_BUTTON_DPAD_DOWN, true)
	plug(7)
	check(not paused, "Restored runner resumes")
	check(game.runners[1].held[&"jump"] and game.runners[3].held[&"roll"],
		"Every seat resynchronizes held actions at reconnect")
	await frames(3)
	check(not game.runners[1].is_airborne and not game.runners[3].is_rolling,
		"Reconnecting does not trigger a held jump or roll")
	button(11, JOY_BUTTON_DPAD_UP, false)
	button(9, JOY_BUTTON_DPAD_DOWN, false)
	for seat in range(1, 4): game.runners[seat]._grant_super_jump_invuln()
	for seat in range(1, 4):
		check(game.hit_manager.block_reason() == &"super_jump", "Overlapping jumps report the public reason")
		game.runners[seat]._clear_super_jump_invuln()
	check(not game.hit_manager.is_invulnerable(), "The last landing removes jump protection")
	var audio: Node = game.get_node("Audio/RunnerAudio")
	audio._step_time = 0.0
	game.runners[1]._do_jump(1.0 / 60.0)
	game.runners[3].request_roll()
	audio._process(0.03)
	check(audio._step_time > 0.0, "Jumping and rolling do not silence teammates on foot")
	game.runners[0]._do_jump(1.0 / 60.0)
	game.runners[2]._do_jump(1.0 / 60.0)
	audio._process(0.03)
	check(audio._step_time == 0.0, "No footsteps when every runner jumps or rolls")

func booth_handoff() -> void:
	router.set_booth(true)
	unplug(9)
	button(11, JOY_BUTTON_X, true)
	button(11, JOY_BUTTON_X, false)
	router.idle_seconds = router.idle_limit
	await create_timer(1.0).timeout
	check(current_scene.scene_file_path == router.ROUTES.hub and party.size == 0 and not paused,
		"Booth idle return frees every seat, including the missing controller")
	tap(12, JOY_BUTTON_LEFT_STICK)
	check(party.size == 1 and party.roster.device_for(&"p1") == 12, "Next visitor starts as P1")
	router.set_booth(false)
	party.reset()
	await visit("bay_area_blitz")
	button(11, JOY_BUTTON_DPAD_RIGHT, true)
	button(11, JOY_BUTTON_A, true)
	await frames(3)
	tap(2, JOY_BUTTON_LEFT_STICK)
	check(party.roster.device_for(&"p1") == 11 and party.roster.device_for(&"p2") == 2, "An active solo player keeps P1 on drop-in")
	check(current_scene.team.members.size() == 2, "Mid-level join creates the new teammate")
	var first = current_scene.team.members[0].controls
	var second = current_scene.team.members[1].controls
	check(first.horizontal() == 1.0 and first.held(&"jump") and not first.pressed(&"jump"),
		"P1 keeps D-pad movement and held jump without a new press at drop-in")
	check(second.horizontal() == 0.0 and not second.held(&"jump"), "P2 inherits no solo input")
	button(11, JOY_BUTTON_DPAD_RIGHT, false)
	button(11, JOY_BUTTON_A, false)
	check(first.horizontal() == 0.0 and not first.held(&"jump"), "Releasing the solo hold stops P1")
	party.reset()
	await visit("bay_area_blitz")
	plug(13)
	axis(13, -0.75)
	await frames(2)
	var speed: float = current_scene.team.members[0].controls.horizontal()
	tap(13, JOY_BUTTON_LEFT_STICK)
	first = current_scene.team.members[0].controls
	check(speed < 0.0 and speed > -1.0 and is_equal_approx(first.horizontal(), speed),
		"A hot-plugged solo pad keeps its analog strength when claiming its own seat")
	axis(13, 0.0)
	check(first.horizontal() == 0.0, "Centering the stick clears the inherited direction")
	unplug(13)
	tap(2, JOY_BUTTON_A)
	check(not paused and party.roster.device_for(&"p1") == 2, "A replacement pad can reclaim the original solo seat")
	axis(2, 0.75)
	check(is_equal_approx(first.horizontal(), -speed), "The inherited actions follow the replacement pad")
	axis(2, 0.0)
