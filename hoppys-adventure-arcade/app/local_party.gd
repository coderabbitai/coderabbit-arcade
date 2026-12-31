extends CanvasLayer
## Explicit local co-op. Until the first stick click, the existing solo controls own the game.
signal changed

const Roster := preload("res://addons/cr_kit/input/device_roster.gd")
const ROLES := [&"p1", &"p2", &"p3", &"p4"]
const COLORS := [Color("#80e5bb"), Color("#84c7ff"), Color("#ffcc73"), Color("#f29dce")]
const CLAIM_BUTTONS := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]
const CLAIM_LABELS := ["Cross", "Circle", "Square", "Triangle"]
const ACTIONS := [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"attack", &"roll",
	&"brawl_jump", &"brawl_attack", &"brawl_pickup", &"review_burst"]

var roster: Roster
var size := 0
var _solo_device := -1
var _solo_bindings: Dictionary = {}
var _bindings: Dictionary = {}
var _devices: Dictionary = {}
var _owned_pause := false
var _blocked_buttons := {}
var _notice: Label
var _hint: Label


func _ready() -> void:
	configure(OS.get_cmdline_user_args())


func configure(arguments: PackedStringArray) -> void:
	if roster or not arguments.has("--local-coop"):
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 95
	_notice = Label.new()
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color(0.035, 0.07, 0.11, 0.94)
	_notice.add_theme_stylebox_override("normal", shade)
	_notice.add_theme_font_size_override("font_size", 26)
	_notice.hide()
	add_child(_notice)
	_hint = Label.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.offset_left = -240
	_hint.offset_top = -34
	_hint.offset_right = -16
	_hint.offset_bottom = -8
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	use_hardware(null)
	changed.connect(ControllerService.update_family)
	Input.joy_connection_changed.connect(connection_changed)
	# Godot visits the viewport's children in reverse order for input. An internal
	# back child keeps the filter ahead of gameplay, GUI and newly opened modals.
	var gate := InputGate.new()
	gate.filter = handle_event
	gate.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(gate, false, Node.INTERNAL_MODE_BACK)
	get_tree().scene_changed.connect(_scene_changed)


class InputGate extends Node:
	var filter: Callable

	func _input(event: InputEvent) -> void:
		if filter.is_valid() and filter.call(event):
			get_viewport().set_input_as_handled()


func use_hardware(hardware: RefCounted) -> void:
	reset()
	roster = Roster.new(ROLES, hardware)
	roster.auto_assign = false
	roster.role_assigned.connect(_assigned)
	roster.role_lost.connect(_lost)
	roster.role_restored.connect(_assigned)
	roster.refresh()
	refresh_bindings()


func connection_changed(device: int, connected: bool) -> void:
	_blocked_buttons.erase(device)
	if not connected and _solo_device == device: _solo_device = -1
	roster.on_joy_connection_changed(device, connected)
	if size == 0: refresh_bindings()
	_update_display()


func reset() -> void:
	if roster:
		for role in ROLES:
			roster.release(role)
	_clear_bindings()
	_blocked_buttons.clear()
	size = 0
	_solo_device = -1
	refresh_bindings()
	_release_pause()
	if _notice:
		_notice.hide()
	changed.emit()


func _scene_changed() -> void:
	refresh_bindings()
	_update_display()


func _assigned(_role: StringName, _device: int) -> void:
	size = 0
	for role in ROLES:
		if roster.device_for(role) >= 0 or roster.is_waiting(role):
			size += 1
	refresh_bindings()
	_update_display()
	changed.emit()


func _lost(_role: StringName, _device: int) -> void:
	refresh_bindings()
	_update_display()
	changed.emit()


## Called when another modal hands the pause back while a seat is still missing.
func hold_for_reconnect() -> bool:
	if not _notice or not _notice.visible: return false
	_owned_pause = true
	return true


func _update_display() -> void:
	var missing := roster.waiting_roles()
	if missing.is_empty():
		_release_pause()
	else:
		if not get_tree().paused:
			get_tree().paused = true
			_owned_pause = true
		var lines := PackedStringArray(["Controller disconnected", ""])
		for role in missing:
			var seat := ROLES.find(role)
			lines.append("P%d   ·   Reconnect, or press %s on a free controller" % [seat + 1, CLAIM_LABELS[seat]])
		lines.append("\nOptions on a joined controller or Esc returns to the arcade")
		_notice.text = "\n".join(lines)
	_notice.visible = not missing.is_empty()
	var scene := get_tree().current_scene
	_hint.visible = scene != null and scene.has_method("is_player_paused") and size < 4 \
		and not roster.connected_devices().is_empty() and missing.is_empty()
	_hint.text = "L3  ·  Click to join" if size == 0 else "%d/4   ·   L3 to join" % size


func _release_pause() -> void:
	if _owned_pause:
		_owned_pause = false
		var scene := get_tree().current_scene
		if not (scene and scene.has_method("is_player_paused") and scene.is_player_paused()) \
				and not (is_instance_valid(AppRouter.how_to_play) and AppRouter.how_to_play.visible):
			if size > 0 and scene and scene.has_method("sync_input_state"):
				scene.sync_input_state()
			get_tree().paused = false


func handle_event(event: InputEvent) -> bool:
	if roster == null: return false
	var button := event as InputEventJoypadButton
	if button and _blocked_buttons.get(button.device, -1) == button.button_index:
		if not button.pressed: _blocked_buttons.erase(button.device)
		return true
	if _notice.visible:
		if button and button.pressed and roster.role_of(button.device).is_empty():
			var seat := CLAIM_BUTTONS.find(button.button_index)
			if seat >= 0 and roster.is_waiting(ROLES[seat]):
				roster.claim(button.device, ROLES[seat])
				_blocked_buttons[button.device] = button.button_index
		elif not AppRouter.busy:
			var options := button != null and button.pressed and button.button_index == JOY_BUTTON_START
			var escape := event is InputEventKey and event.is_action_pressed("ui_cancel")
			if options or escape:
				AppRouter.go("hub")
		AppRouter.note_input(event)
		return true
	var scene := get_tree().current_scene
	var in_stage := scene != null and scene.has_method("is_player_paused")
	if button and button.button_index == JOY_BUTTON_LEFT_STICK and button.pressed:
		if not AppRouter.busy and not (AppRouter.next_player and AppRouter.next_player.visible):
			if in_stage and size == 0 and _solo_device >= 0 and _solo_device != button.device:
				roster.claim(_solo_device)
			roster.claim(button.device)
		_blocked_buttons[button.device] = button.button_index
		AppRouter.note_input(event)
		return true
	if size == 0 and in_stage:
		if (button and button.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
			_solo_device = event.device
	return size > 0 and (button != null or event is InputEventJoypadMotion) and roster.role_of(event.device).is_empty()


## Copy each game's own mappings, including analog deadzones, once they have been installed.
## The engine keeps independent pressed/released edges for each device-specific action.
func refresh_bindings() -> void:
	if roster == null: return
	if size == 0:
		var connected := roster.connected_devices()
		for pad: int in _solo_bindings.keys():
			if pad not in connected:
				_erase_actions(_solo_bindings[pad])
				_solo_bindings.erase(pad)
		for pad in connected:
			_bind_pad(_solo_bindings.get_or_add(pad, {}), pad, "solo_%d" % pad, false)
		return
	if _solo_bindings.has(_solo_device) and roster.device_for(ROLES[0]) == _solo_device:
		_bindings[0] = _solo_bindings[_solo_device]
		_devices[0] = _solo_device
		_solo_bindings.erase(_solo_device)
	for names: Dictionary in _solo_bindings.values():
		_erase_actions(names)
	_solo_bindings.clear()
	for seat in size:
		var device := roster.device_for(ROLES[seat])
		var names: Dictionary = _bindings.get_or_add(seat, {})
		_bind_pad(names, device, "party_%d" % seat, _devices.get(seat) != device)
		_devices[seat] = device


func _bind_pad(names: Dictionary, device: int, prefix: String, rebind: bool) -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action): continue
		if names.has(action):
			if not rebind: continue
			Input.action_release(names[action])
			InputMap.action_erase_events(names[action])
		else:
			names[action] = StringName("%s_%s" % [prefix, action])
			InputMap.add_action(names[action], InputMap.action_get_deadzone(action))
		if device < 0: continue
		for binding in InputMap.action_get_events(action):
			if binding is InputEventJoypadButton or binding is InputEventJoypadMotion:
				var copy := binding.duplicate() as InputEvent
				copy.device = device
				InputMap.action_add_event(names[action], copy)


func _erase_actions(names: Dictionary) -> void:
	for scoped: StringName in names.values():
		Input.action_release(scoped)
		InputMap.erase_action(scoped)
	names.clear()


func _clear_bindings() -> void:
	for names: Dictionary in _bindings.values():
		_erase_actions(names)
	for names: Dictionary in _solo_bindings.values():
		_erase_actions(names)
	_solo_bindings.clear()
	_bindings.clear()
	_devices.clear()


func bindings(seat: int) -> Dictionary:
	return _bindings.get(seat, {})


func decorate(actor: Node2D, seat: int, height: float) -> Label:
	var badge := Label.new()
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.position = Vector2(-52, -height)
	badge.size.x = 104
	badge.z_index = 20
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_font_size_override("font_size", 17)
	badge.add_theme_constant_override("outline_size", 5)
	badge.modulate = COLORS[seat]
	actor.add_child(badge)
	return badge
