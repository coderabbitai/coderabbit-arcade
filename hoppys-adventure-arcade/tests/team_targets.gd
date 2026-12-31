extends SceneTree
## A platformer enemy aims at the nearest teammate but its attacks hurt every teammate in reach: the
## Monolith's slam hits P1 standing in it even while a jumping P2 is nearer. Outside a team it checks
## `player` alone, as before co-op. A stomp that defeats an enemy, or breaks the Monolith's armor,
## hurts no teammate touching it in that frame; one it survives still does.
## Run headless with --path <project> --script res://tests/team_targets.gd.
const Monolith := preload("res://modes/platformer/legacy_monolith.gd")
const DeprecatedApi := preload("res://modes/platformer/deprecated_api.gd")
const ForestEnemy := preload("res://modes/platformer/enchanted_enemy.gd")
const OrbitalEnemy := preload("res://modes/platformer/orbital_enemy.gd")
var failures := 0

class Teammate extends CharacterBody2D:
	var hp := 3
	var hits := 0
	func damage(_source_x: float) -> bool:
		hits += 1
		return true

class Team extends Node:
	var members: Array[CharacterBody2D] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	if not ok:
		failures += 1

## A teammate on the players' collision layer, which every hurtbox watches.
func teammate(at: Vector2) -> Teammate:
	var actor := Teammate.new()
	actor.position = at
	actor.collision_layer = 2
	actor.collision_mask = 0
	var box := RectangleShape2D.new()
	box.size = Vector2(30, 40)
	var shape := CollisionShape2D.new()
	shape.shape = box
	actor.add_child(shape)
	root.add_child(actor)
	return actor

## A Monolith mid-slam at (4660, 600), the slam's reach being 175 px either side.
func slamming(aim: CharacterBody2D, team: Node) -> Node2D:
	var boss := Monolith.new()
	boss.position = Vector2(4660, 600)
	boss.player = aim
	boss.team = team
	root.add_child(boss)
	boss.active = true
	boss.state_index = Monolith.STATES.find("slam")
	boss._physics_process(0.016)
	return boss

## Adds `enemy` at `at`, aiming at `aim`, with its own physics process off, so the test runs
## its frames.
func place(enemy: Node2D, at: Vector2, team: Node, aim: CharacterBody2D) -> void:
	enemy.position = at
	enemy.player = aim
	enemy.team = team
	root.add_child(enemy)
	enemy.set_physics_process(false)

func stomp(enemy: Node2D, top: float, jumper: Teammate, neighbor: Teammate) -> void:
	jumper.position = enemy.position + Vector2(0, -top)
	jumper.velocity = Vector2(0, 300)
	neighbor.position = enemy.position + Vector2(12, -10)
	neighbor.velocity = Vector2.ZERO
	for i in 3:
		await physics_frame
	jumper.hits = 0
	neighbor.hits = 0
	check(enemy.hurtbox.overlaps_body(jumper) and enemy.hurtbox.overlaps_body(neighbor), "Both teammates touch the enemy")
	enemy._physics_process(1.0 / 60)
	check(jumper.hits == 0 and jumper.velocity.y < 0, "The stomping teammate bounces without damage")

func run() -> void:
	var p1 := teammate(Vector2(4810, 600))
	var p2 := teammate(Vector2(4660, 500))
	var team := Team.new()
	team.members.assign([p1, p2])
	root.add_child(team)
	var boss := slamming(p2, team)
	check(boss.state() == "slam", "The Monolith is slamming")
	check(p1.hits == 1, "The slam hurts P1, who stands in it, though jumping P2 is nearer (%d hit)" % p1.hits)
	check(p2.hits == 0, "The slam misses P2, who is above it")
	boss.free()

	p1.hits = 0
	p1.hp = 0
	boss = slamming(p2, team)
	check(p1.hits == 0, "A teammate who is out takes no more hits")
	boss.free()

	p1.hp = 3
	boss = slamming(p1, null)
	check(p1.hits == 1 and p2.hits == 0, "Outside a team the slam checks `player` alone")
	boss.free()

	await stomp_cases(team, p1, p2)
	await stomp_cases(team, p2, p1)
	for node in [p1, p2, team]: node.free()
	await process_frame
	print("Team targets failures: ", failures)
	quit(1 if failures else 0)

func stomp_cases(team: Team, jumper: Teammate, neighbor: Teammate) -> void:
	print("Stomping seat: P", team.members.find(jumper) + 1)
	var monolith := Monolith.new()
	place(monolith, Vector2(4660, 600), team, jumper)
	monolith.active = true
	monolith.hp = 10
	monolith.state_index = Monolith.STATES.find("slam_recover")
	await stomp(monolith, 130, jumper, neighbor)
	check(monolith.hp == 9 and monolith.break_time > 0 and neighbor.hits == 0,
		"Breaking the Monolith's outer armor protects the teammate beside it")
	monolith.free()

	monolith = Monolith.new()
	place(monolith, Vector2(4660, 600), team, jumper)
	monolith.active = true
	monolith.hp = 1
	monolith.state_index = Monolith.STATES.find("slam_recover")
	await stomp(monolith, 130, jumper, neighbor)
	check(monolith.dead and neighbor.hits == 0, "A defeated Monolith hurts nobody beside it")
	monolith.free()

	var api := DeprecatedApi.new()
	place(api, Vector2(4600, 600), team, jumper)
	api.active = true
	api.state_index = DeprecatedApi.STATES.find("slam_warning")
	await stomp(api, 100, jumper, neighbor)
	check(api.hp == 9 and neighbor.hits == 1, "A surviving Deprecated API still hurts the teammate beside it")
	api.free()

	api = DeprecatedApi.new()
	place(api, Vector2(4600, 600), team, jumper)
	api.active = true
	api.hp = 1
	api.state_index = DeprecatedApi.STATES.find("slam_warning")
	await stomp(api, 100, jumper, neighbor)
	check(api.dead and neighbor.hits == 0, "A defeated Deprecated API hurts nobody beside it")
	api.free()

	var gnome := ForestEnemy.new()
	gnome.kind = "nitpick_gnome"
	place(gnome, Vector2(1200, 600), team, jumper)
	await stomp(gnome, 45, jumper, neighbor)
	check(gnome.dead and neighbor.hits == 0, "A defeated gnome hurts nobody beside it")
	gnome.free()

	var drone := OrbitalEnemy.new()
	drone.kind = "security_drone"
	place(drone, Vector2(1200, 500), team, jumper)
	await stomp(drone, 25, jumper, neighbor)
	check(drone.dead and neighbor.hits == 0, "A defeated drone hurts nobody beside it")
	drone.free()
