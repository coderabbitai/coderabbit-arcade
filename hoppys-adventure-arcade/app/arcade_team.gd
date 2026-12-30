extends Node
## A stage owns its actors. The party owns their seat numbers across stage changes and retries.
var members: Array[CharacterBody2D] = []
var _badges: Array[Label] = []
var _shown_hp: Array[int] = []
var _spawn: Callable
var _badge_height: float


func setup(first: CharacterBody2D, spawn: Callable, badge_height: float) -> void:
	members.assign([first])
	_badges.clear()
	_shown_hp.clear()
	_spawn = spawn
	_badge_height = badge_height
	if not LocalParty.changed.is_connected(sync):
		LocalParty.changed.connect(sync)
	sync()


func sync() -> void:
	if not is_inside_tree() or members.is_empty(): return
	while members.size() < LocalParty.size:
		var seat := members.size()
		var actor: CharacterBody2D = _spawn.call(seat)
		actor.seat = seat
		actor.reset_physics_interpolation()
		members.append(actor)
	if LocalParty.size > 0:
		for actor in members:
			actor.controls.names = LocalParty.bindings(actor.seat)
		while _badges.size() < members.size():
			var seat := _badges.size()
			_badges.append(LocalParty.decorate(members[seat], seat, _badge_height))
			_shown_hp.append(-1)
		update_health()


func update_health() -> void:
	for i in _badges.size():
		var hp: int = members[i].hp
		if hp == _shown_hp[i]: continue
		_shown_hp[i] = hp
		_badges[i].text = "P%d  %s" % [i + 1, "♥".repeat(hp) if hp > 0 else "OUT"]


func nearest(point: Vector2) -> CharacterBody2D:
	var closest := members[0]
	var best := INF
	for actor in members:
		if actor.hp <= 0: continue
		var distance := actor.position.distance_squared_to(point)
		if distance < best:
			best = distance
			closest = actor
	return closest


func front() -> CharacterBody2D:
	var leader := members[0]
	for actor in members:
		if actor.hp > 0 and (leader.hp <= 0 or actor.position.x > leader.position.x):
			leader = actor
	return leader


func brawl_collector(point: Vector2) -> CharacterBody2D:
	var closest: CharacterBody2D
	var best := 45.0 * 45.0
	for actor in members:
		if actor.hp <= 0 or actor.height >= 20: continue
		var distance := actor.position.distance_squared_to(point)
		if distance < best:
			best = distance
			closest = actor
	return closest
