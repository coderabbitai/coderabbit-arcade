extends RefCounted
## Solo uses the game's ordinary actions, including keyboard input. A party seat
## receives a map of the same actions bound exclusively to its controller.
var names := {}


func held(action: StringName) -> bool:
	return Input.is_action_pressed(names.get(action, action))


func pressed(action: StringName) -> bool:
	return Input.is_action_just_pressed(names.get(action, action))


func released(action: StringName) -> bool:
	return Input.is_action_just_released(names.get(action, action))


func strength(action: StringName) -> float:
	return Input.get_action_strength(names.get(action, action))


func horizontal() -> float:
	return Input.get_axis(names.get(&"move_left", &"move_left"), names.get(&"move_right", &"move_right"))


func movement() -> Vector2:
	return Input.get_vector(names.get(&"move_left", &"move_left"), names.get(&"move_right", &"move_right"),
		names.get(&"move_up", &"move_up"), names.get(&"move_down", &"move_down"))
