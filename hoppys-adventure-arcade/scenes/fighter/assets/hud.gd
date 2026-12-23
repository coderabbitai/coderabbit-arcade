extends Control
## Reusable four-slot visual layout. Sample values belong to the review scene, not match rules.
const Marker = preload("res://scenes/fighter/assets/player_marker.gd")
var panels: Array[Dictionary] = []
var portraits: Array[Texture2D] = []
var timer_text := "5:00"
var caption := ""
var movement := false
var font: Font = ThemeDB.fallback_font

func _ready() -> void:
	portraits = [load("res://Assets/fighter/characters/platformer_portrait.png"), load("res://Assets/fighter/characters/runner_portrait.png")]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func text_at(pos: Vector2, text: String, size_px: int, color: Color = Color("eef3e5")) -> void:
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

func _draw() -> void:
	var ratio := size / Vector2(1280, 720)
	draw_set_transform(Vector2.ZERO, 0, ratio)
	if movement:
		draw_rect(Rect2(0, 642, 1280, 78), Color("101e28"))
		text_at(Vector2(28, 674), "P1    A / D   Move     W   Jump     S   Duck     F   Dive", 17, Marker.COLORS[0])
		text_at(Vector2(665, 674), "P2    ← / →   Move     ↑   Jump     ↓   Duck     /   Dive", 17, Marker.COLORS[1])
		text_at(Vector2(28, 704), "BAY AREA BLITZ    /    PIER    •    Down + Jump to drop through    •    Dive in midair", 14, Color("c2d7dd"))
		text_at(Vector2(972, 704), "R   Reset      TAB   Pose review", 14)
		return
	draw_rect(Rect2(0, 0, 1280, 86), Color("101e28"))
	draw_rect(Rect2(30, 24, 4, 38), Color("ffb14a"))
	text_at(Vector2(46, 39), "FIGHTER / BAY AREA BLITZ", 22)
	text_at(Vector2(46, 64), "PIER    /    POSE REVIEW     •     TAB: MOVEMENT", 13, Color("93b1b8"))
	text_at(Vector2(603, 48), timer_text, 34)
	text_at(Vector2(965, 38), "3 STOCKS  /  4 SLOTS", 18)
	text_at(Vector2(965, 62), "ITEMS OFF   •   HAZARDS OFF", 13, Color("93b1b8"))
	for i in mini(4, panels.size()):
		var panel: Dictionary = panels[i]
		var x := 24.0 + i * 314
		var color: Color = Marker.COLORS[i]
		draw_rect(Rect2(x, 576, 290, 116), Color("101e28"))
		draw_rect(Rect2(x, 576, 290, 3), color)
		draw_texture_rect(portraits[i % 2], Rect2(x + 234, 584, 48, 48), false)
		text_at(Vector2(x + 14, 601), "P%d  %s" % [i + 1, panel.get("name", "HOPPY")], 16, color)
		text_at(Vector2(x + 14, 620), Marker.SHAPES[i] + " / " + str(panel.get("state", "IDLE")), 11, Color("a4b7ba"))
		var hp := clampf(float(panel.get("hp", 100)) / 100, 0, 1)
		draw_rect(Rect2(x + 14, 632, 185, 10), Color("30444b"))
		draw_rect(Rect2(x + 14, 632, 185 * hp, 10), color)
		text_at(Vector2(x + 212, 642), "%d HP" % int(hp * 100), 13)
		for stock in 3:
			draw_circle(Vector2(x + 19 + stock * 16, 659), 4, color if stock < int(panel.get("stocks", 3)) else Color("30444b"))
		text_at(Vector2(x + 73, 663), "GUARD", 10, Color("a4b7ba"))
		draw_rect(Rect2(x + 116, 655, 82, 5), Color("30444b"))
		draw_rect(Rect2(x + 116, 655, 82 * clampf(float(panel.get("guard", 1)), 0, 1), 5), Color("d2e6de"))
		text_at(Vector2(x + 14, 683), "S1  " + str(panel.get("s1", "READY")) + "    S2  " + str(panel.get("s2", "READY")), 11, Color("a4b7ba"))
	text_at(Vector2(26, 712), caption, 12, Color("acc4c7"))
