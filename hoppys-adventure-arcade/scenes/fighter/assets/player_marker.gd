extends Node3D
## Facing is independent of sprite billboarding. Number + shape + color identify each slot.
const Geo = preload("res://scenes/fighter/assets/geometry.gd")
const COLORS: Array[Color] = [Color("ffb14a"), Color("64ddf0"), Color("ec8bf1"), Color("c9ef76")]
const SHAPES := ["CIRCLE", "DIAMOND", "SQUARE", "TRIANGLE"]
@export_range(0, 3) var slot := 0
var arrow: Node3D

func _ready() -> void:
	var color := COLORS[slot]
	var segments: int = [48, 4, 4, 3][slot]
	var ring := Geo.ring(self, 0.65, color, segments)
	if slot == 2:
		ring.rotation.y = PI / 4
	var outer := Geo.ring(self, 0.70, Color("172831"), segments)
	outer.rotation.y = ring.rotation.y
	arrow = Node3D.new()
	add_child(arrow)
	Geo.line(arrow, PackedVector3Array([Vector3(-0.18, 0.055, -0.8), Vector3(0, 0.055, -1.12), Vector3(0.18, 0.055, -0.8)]), color)
	var label := Label3D.new()
	label.text = "P%d" % (slot + 1)
	label.font_size = 40
	label.pixel_size = 0.010
	label.position = Vector3(-0.94 if slot % 2 == 0 else 0.94, 1.64, 0)
	label.no_depth_test = true
	label.render_priority = 5
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_modulate = Color("101e28")
	label.modulate = color
	label.outline_size = 12
	add_child(label)

func face(direction: Vector2) -> void:
	if direction.length_squared() > 0.001:
		arrow.rotation.y = atan2(-direction.x, -direction.y)
