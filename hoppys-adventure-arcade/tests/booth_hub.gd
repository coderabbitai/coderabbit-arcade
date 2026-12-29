extends SceneTree
## The hub in booth mode: no Quit Game button or Esc prompt, Esc opens nothing, and the booth QR code
## is drawn 1:1, unframed, and clear of every tile (even grown), button, label and Hoppy. Outside
## booth mode the hub has no QR code. Canvas-items stretch scales the 1280x720 frame as a whole, so
## a layout clear at 1280x720 is clear at 1920x1080 too.
## Run headless with --path <project> --script res://tests/booth_hub.gd.
const GameCatalog := preload("res://scenes/main_menu/game_catalog.gd")
const MAIN_MENU := "res://scenes/main_menu/main_menu.tscn"
## menu_button.gd grows a hovered or focused tile by this much about its centre.
const TILE_GROW := 1.05
var failures := 0
var router: Node

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	if not ok:
		failures += 1

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func open_hub() -> Node:
	change_scene_to_file(MAIN_MENU)
	await wait(0.3)
	return current_scene

## Rect2 of a sprite in the hub's frame, from its texture, offset and transform.
func sprite_rect(item: Node2D, texture: Texture2D, offset: Vector2, frame: Control) -> Rect2:
	var local := Rect2(offset - texture.get_size() * 0.5, texture.get_size())
	var to_frame := frame.get_global_transform().affine_inverse() * item.get_global_transform()
	return to_frame * local

func frame_rect(control: Control, frame: Control) -> Rect2:
	return frame.get_global_transform().affine_inverse() * control.get_global_rect()

func run() -> void:
	router = root.get_node("AppRouter")
	var menu: Node = await open_hub()
	check(menu.get_node_or_null("Interface").find_child("BoothQr", true, false) == null,
		"Outside booth mode the hub shows no QR code")
	check(menu.buttons.any(func(b: Button) -> bool: return b.text == "Quit Game"),
		"Outside booth mode the hub keeps Quit Game")

	router.set_booth(true)
	menu = await open_hub()
	var frame: Control = menu.ui
	var texts: Array = menu.buttons.map(func(b: Button) -> String: return b.text)
	check(texts.size() == GameCatalog.GAMES.size() + 2 and not texts.has("Quit Game")
		and texts[-2] == "Settings" and texts[-1] == "Credits",
		"Booth mode's hub has Settings and Credits but no Quit Game")
	var labels: Array[Label] = []
	labels.assign(frame.find_children("*", "Label", true, false))
	check(not labels.any(func(l: Label) -> bool: return "QUIT" in l.text.to_upper()),
		"No label on the booth hub mentions quitting")

	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	Input.parse_input_event(cancel)
	await wait(0.2)
	check(menu.modal == null, "Esc on the booth hub opens nothing")

	var qr: Control = menu.booth_qr
	check(qr != null and qr.is_visible_in_tree(), "Booth mode's hub shows the QR code")
	var code: TextureRect = qr.get_node("Code")
	var caption: Label = qr.get_node("Caption")
	check(code.size == code.texture.get_size() and code.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"The QR code is drawn 1:1 with crisp modules")
	check(code.texture.get_width() <= 100, "The QR code stays small (%d px)" % code.texture.get_width())
	check(qr.find_children("*", "PanelContainer", true, false).is_empty()
		and qr.find_children("*", "Panel", true, false).is_empty(), "The QR code has no card or border")

	var caption_text := caption.get_theme_font("font").get_multiline_string_size(caption.text,
		HORIZONTAL_ALIGNMENT_RIGHT, -1, caption.get_theme_font_size("font_size"))
	var caption_rect := frame_rect(caption, frame)
	check(caption_text.x <= caption_rect.size.x, "The caption fits its box, so it never runs into the code")
	var occupied: Array[Rect2] = [frame_rect(code, frame), caption_rect]
	var screen := Rect2(Vector2.ZERO, Vector2(1280, 720))
	for rect in occupied:
		check(screen.encloses(rect), "The QR code and caption sit inside the 1280x720 frame")

	var others := {}
	for tile in menu.tiles:
		var rect := frame_rect(tile, frame)
		others["tile " + tile.name] = rect.grow_individual(
			rect.size.x * (TILE_GROW - 1) / 2, rect.size.y * (TILE_GROW - 1) / 2,
			rect.size.x * (TILE_GROW - 1) / 2, rect.size.y * (TILE_GROW - 1) / 2)
	for button in menu.utilities:
		others["button " + button.text] = frame_rect(button, frame)
	for i in labels.size():
		var label := labels[i]
		if not qr.is_ancestor_of(label) and label.is_visible_in_tree() and label.text != "":
			others["label %d %s" % [i, label.text.left(24)]] = frame_rect(label, frame)
	var hoppy: Node2D = menu.hoppy
	var sprite: AnimatedSprite2D = hoppy.sprite
	others["Hoppy"] = sprite_rect(sprite, sprite.sprite_frames.get_frame_texture(sprite.animation,
		sprite.frame), sprite.offset, frame)
	others["Hoppy's runner portrait"] = sprite_rect(hoppy.runner_image, hoppy.runner_image.texture,
		hoppy.runner_image.offset, frame)
	var clear := true
	for name in others:
		for rect in occupied:
			if rect.intersects(others[name]):
				clear = false
				print("  overlaps %s: %s vs %s" % [name, rect, others[name]])
	check(clear, "The QR code and caption overlap nothing else on the hub (%d items)" % others.size())

	router.set_booth(false)
	router.idle_limit = router.IDLE_SECONDS
	await root.get_node("AudioService").settle()
	print("Booth hub failures: ", failures)
	quit(1 if failures else 0)
