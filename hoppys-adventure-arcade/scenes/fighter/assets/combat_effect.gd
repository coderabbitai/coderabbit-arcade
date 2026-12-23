extends Node3D
## Seekable cosmetic effect; has no damage, timers, audio or physics side effects.
const Geo = preload("res://scenes/fighter/assets/geometry.gd")
@export_enum("hit", "block", "guard_break", "dodge", "commit_dash", "review_burst", "lane_switch", "momentum_kick", "respawn", "stock_loss") var effect := "hit"
var pieces: Array[MeshInstance3D] = []

func _ready() -> void:
	var color := Color("fff0c2")
	if effect in ["block", "review_burst", "respawn"]:
		color = Color("78ecd0")
	elif effect in ["guard_break", "stock_loss"]:
		color = Color("ff846e")
	elif effect in ["dodge", "lane_switch"]:
		color = Color("82cff7")
	if effect in ["review_burst", "respawn", "stock_loss"]:
		pieces.append(Geo.ring(self, 1.0, color))
		pieces.append(Geo.ring(self, 0.85, color))
		if effect == "respawn":
			pieces[1].position.y = 0.5
	elif effect == "block":
		var shield := Geo.ring(self, 0.65, color, 6)
		shield.rotation_degrees.x = 90
		shield.position.y = 0.9
		pieces.append(shield)
	elif effect in ["dodge", "lane_switch", "commit_dash"]:
		for i in 3:
			var z := float(i) * 0.35
			pieces.append(Geo.line(self, PackedVector3Array([Vector3(-0.35, 0.06, z), Vector3(0, 0.06, z - 0.3), Vector3(0.35, 0.06, z)]), color))
	elif effect == "momentum_kick":
		var points := PackedVector3Array()
		for i in 16:
			var angle := -PI * 0.8 + PI * i / 15
			points.append(Vector3(cos(angle), 0.08, sin(angle)))
		pieces.append(Geo.line(self, points, color))
	else:
		for i in 6:
			var angle := TAU * i / 6
			var start := Vector3(cos(angle), 0.1, sin(angle))
			pieces.append(Geo.line(self, PackedVector3Array([start * 0.35, start * 0.9]), color))

func seek(progress: float) -> void:
	var t := clampf(progress, 0.0, 1.0)
	visible = t < 1.0
	scale = Vector3.ONE * lerpf(0.35, 1.6, t)
	if effect in ["commit_dash", "momentum_kick", "lane_switch", "dodge"]:
		scale.z *= 1.6
