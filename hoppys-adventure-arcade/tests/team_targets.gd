extends SceneTree
## A platformer enemy aims at the nearest teammate but its attacks hurt every teammate in reach: the
## Monolith's slam hits P1 standing in it even while a jumping P2 is nearer. Outside a team it checks
## `player` alone, as before co-op. Run headless with --path <project> --script res://tests/team_targets.gd.
const Monolith := preload("res://modes/platformer/legacy_monolith.gd")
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

func teammate(at: Vector2) -> Teammate:
	var actor := Teammate.new()
	actor.position = at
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

	for node in [p1, p2, team]: node.free()
	await process_frame
	print("Team targets failures: ", failures)
	quit(1 if failures else 0)
