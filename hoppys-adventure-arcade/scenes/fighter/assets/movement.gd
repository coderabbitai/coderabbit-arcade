extends RefCounted
## Feet travel in XY. Sweep the landing point so fast dives still catch narrow decks.
const Arena = preload("res://scenes/fighter/assets/bay_plaza.gd")
var position: Vector2
var velocity := Vector2.ZERO
var facing: float
var support := 0
var ducking := false
var diving := false
var spawn: Vector2

func _init(start: Vector3) -> void:
	spawn = Vector2(start.x, start.y)
	reset()

func reset() -> void:
	position = spawn
	velocity = Vector2.ZERO
	facing = -signf(spawn.x)
	support = 0
	ducking = false
	diving = false

func step(dt: float, axis: float, down: bool, jump: bool, dive: bool) -> void:
	if support >= 0 and jump:
		if down and support > 0:
			position.y -= 0.02
			velocity.y = -4
		else:
			velocity.y = 15.5
		support = -1
	ducking = support >= 0 and down
	if not diving:
		if axis != 0:
			facing = axis
		velocity.x = move_toward(velocity.x, axis * (2.0 if ducking else 8.5), dt * 65)
		if dive and support < 0:
			diving = true
			velocity = Vector2(facing * 12, -16)
	var previous := position
	velocity.y -= 34 * dt
	position += velocity * dt
	support = -1
	if velocity.y < 0:
		for i in Arena.SURFACES.size():
			var deck := Arena.SURFACES[i]
			if previous.y < deck.y or position.y > deck.y:
				continue
			var x := lerpf(previous.x, position.x, inverse_lerp(previous.y, position.y, deck.y))
			if x < deck.x or x > deck.z or position.x < deck.x or position.x > deck.z:
				continue
			position.y = deck.y
			velocity.y = 0
			support = i
			diving = false
	if position.y < -3.5 or absf(position.x) > 14:
		reset()
