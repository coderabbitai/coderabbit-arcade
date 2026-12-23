extends Node3D
## Bay pier. Each segment runs from (left, top) to (right, top) on Z=0.
const Geo = preload("res://scenes/fighter/assets/geometry.gd")
const SURFACES: Array[Vector3] = [
	Vector3(-11, 0, 11), Vector3(-8.6, 2.8, -3.2), Vector3(3.2, 2.8, 8.6), Vector3(-2.6, 5.6, 2.6)
]
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, 0), Vector3(4, 0, 0), Vector3(-6, 2.8, 0), Vector3(6, 2.8, 0)]
const SAFE_RESPAWNS: Array[Vector3] = [Vector3(-8, 0, 0), Vector3(8, 0, 0), Vector3(-2, 0, 0), Vector3(2, 0, 0), Vector3(-6, 2.8, 0), Vector3(6, 2.8, 0)]
const INK := Color("152638")
const STEEL := Color("395373")
const GOLD := Color("ffad39")
const TRIM := Color("8cb9c8")

func _ready() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("78b5d9")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("d7e9ed")
	world.environment.ambient_light_energy = 0.8
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -25, 0)
	sun.light_energy = 1.2
	add_child(sun)
	var backdrop := Sprite3D.new()
	backdrop.texture = preload("res://Assets/bay-area-blitz-assets-only/bay_area/backdrop.png")
	backdrop.pixel_size = 0.052
	backdrop.position = Vector3(0, 0.3, -20)
	backdrop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	backdrop.modulate = Color("c1d3e1")
	backdrop.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(backdrop)
	for i in SURFACES.size():
		build_deck(SURFACES[i], i == 0)
	for x in [-10.4, 10.4]:
		var lamp := Sprite3D.new()
		lamp.texture = preload("res://Assets/bay-area-blitz-assets-only/individual/street_kit/street_lamp.png")
		lamp.pixel_size = 3.6 / lamp.texture.get_height()
		lamp.position = Vector3(x, 1.51, -2.1)
		lamp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		add_child(lamp)
	for i in SPAWNS.size():
		add_point("Spawn%d" % (i + 1), SPAWNS[i])
	for i in SAFE_RESPAWNS.size():
		add_point("Respawn%d" % (i + 1), SAFE_RESPAWNS[i])

func add_point(title: String, pos: Vector3) -> void:
	var point := Marker3D.new()
	point.name = title
	point.position = pos
	add_child(point)

func build_deck(segment: Vector3, main: bool) -> void:
	var deck := Node3D.new()
	deck.position = Vector3((segment.x + segment.z) / 2, segment.y, 0)
	add_child(deck)
	var w := segment.z - segment.x
	var d := 5.0 if main else 1.65
	# Keep the fascia behind the fighting plane during upward passes.
	if not main:
		deck.position.z = -d / 2 - 0.06
	var front := d / 2
	Geo.box(deck, "Girder", Vector3(0, -0.23, 0), Vector3(w, 0.42, d), INK)
	Geo.box(deck, "Lip", Vector3(0, -0.055, 0), Vector3(w, 0.11, d + 0.04), TRIM)
	Geo.box(deck, "Fascia", Vector3(0, -0.24, front), Vector3(w - 0.18, 0.2, 0.05), STEEL)
	Geo.box(deck, "Stripe", Vector3(0, -0.16, front + 0.04), Vector3(w - 0.3, 0.055, 0.04), GOLD)
	for side in [-1, 1]:
		var edge: float = side * (w / 2 - 0.34)
		Geo.box(deck, "EndCap", Vector3(edge, -0.13, 0), Vector3(0.43, 0.27, d + 0.1), GOLD)
		Geo.box(deck, "Support", Vector3(edge * 0.8, -0.48, 0), Vector3(0.52, 0.2, d * 0.9), STEEL)
	for i in int(w):
		Geo.box(deck, "Stud", Vector3(i - int(w) * 0.5 + 0.5, -0.285, front + 0.04), Vector3(0.07, 0.07, 0.05), TRIM)
	if not main:
		return
	for i in 22:
		Geo.box(deck, "Paving", Vector3(i - 10.5, -0.024, 0), Vector3(0.97, 0.05, d - 0.24), Color("728799"))
	for z in [-1.5, -1.2]:
		Geo.box(deck, "Track", Vector3(0, 0.008, z), Vector3(w, 0.02, 0.08), INK)
	for i in range(-9, 10, 3):
		Geo.box(deck, "Pile", Vector3(i, -2.7, 1.2), Vector3(0.65, 4.6, 0.72), INK)
		Geo.box(deck, "Collar", Vector3(i, -0.79, 1.2), Vector3(0.86, 0.46, 0.94), STEEL)
		for side in [-1, 1]:
			var brace := Geo.box(deck, "Brace", Vector3(i + side * 0.82, -1.29, 1.2), Vector3(0.24, 2.25, 0.42), Color("bd5236"))
			brace.rotation.z = -side * PI / 4
