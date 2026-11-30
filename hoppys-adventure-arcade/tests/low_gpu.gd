extends SceneTree
## Low-GPU mode (app/low_gpu.gd): off unless passed or on a V3D GPU, `--full-gpu` keeps it off,
## `--low-gpu=<key>=<value>,...` overrides single settings, and with it on the runner's corridor and
## post pass build lighter while without it they build exactly as before. The launch flag is checked
## by launching the game as a child process, so AppRouter's own argument handling is covered.
## Run headless with --script res://tests/low_gpu.gd.
const LowGpu := preload("res://app/low_gpu.gd")
const PostFx := preload("res://scenes/runner/ui/post_fx.gd")
const PostGrade := preload("res://scenes/runner/shaders/post_grade.gdshader")
const PostGradeLite := preload("res://scenes/runner/shaders/post_grade_lite.gdshader")
const Corridor := preload("res://scenes/runner/environment/corridor.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print("PASS: " if ok else "FAIL: ", message)
	if not ok:
		failures += 1

func launch(user_args: Array[String]) -> Dictionary:
	var args: Array[String] = ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--fixed-fps", "60", "--quit-after", "30", "--"]
	args.append_array(user_args)
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	return {"code": code, "log": "\n".join(output)}

func configure(args: Array[String], adapter := "") -> void:
	LowGpu.configure(PackedStringArray(args), adapter)

func post_pass() -> Dictionary:
	var fx: CanvasLayer = PostFx.new()
	var result := {"shader": fx.material.shader, "visible": fx.screen.visible}
	fx.free()
	return result

## Mounts the runner's corridor in the root viewport and reports what it applied.
func corridor() -> Dictionary:
	var viewport := root
	var before := {"scale": viewport.scaling_3d_scale, "mode": viewport.scaling_3d_mode}
	var node: Node3D = Corridor.instantiate()
	root.add_child(node)
	var env: Environment = node._environment
	var result := {"scale": viewport.scaling_3d_scale, "glow": env.glow_enabled,
		"fog": env.fog_enabled, "adjust": env.adjustment_enabled, "ambient": env.ambient_light_energy,
		"key_light": node.get_node("StarshipKeyLight").visible,
		"deck_light": node.starship.deck_light.visible}
	root.remove_child(node)
	node.free()
	result.restored = is_equal_approx(viewport.scaling_3d_scale, before.scale) \
		and viewport.scaling_3d_mode == before.mode
	return result

func run() -> void:
	configure([])
	check(not LowGpu.enabled, "Off without the flag")
	configure([], "Apple M3 Pro")
	check(not LowGpu.enabled, "Off on other GPUs")
	configure(["--booth"], "V3D 7.1.10.2")
	check(LowGpu.enabled and LowGpu.reason.contains("V3D"), "On by itself on a Pi 5's V3D GPU")
	configure(["--booth", "--full-gpu"], "V3D 7.1.10.2")
	check(not LowGpu.enabled, "--full-gpu keeps it off on a V3D GPU")
	configure(["--low-gpu"])
	check(LowGpu.enabled and LowGpu.settings == LowGpu.DEFAULTS, "--low-gpu turns it on with the defaults")
	configure(["--low-gpu=scale=0.75,post=full,glow=on,cap=off"])
	check(LowGpu.enabled and is_equal_approx(LowGpu.settings.scale, 0.75) and LowGpu.settings.post == "full"
		and LowGpu.settings.glow and not LowGpu.settings.cap and LowGpu.settings.fog,
		"--low-gpu=<key>=<value>,... overrides single settings and keeps the rest")
	configure(["--low-gpu=scale=0.05,post=sparkle"])
	check(is_equal_approx(LowGpu.settings.scale, LowGpu.MIN_SCALE) and LowGpu.settings.post == "lite",
		"Out-of-range or unknown values are clamped or ignored")

	configure([])
	check(is_equal_approx(LowGpu.render_scale(0.85), 0.85), "Off: the runner keeps its 3D scale")
	var window := Window.new()
	var mode := window.content_scale_mode
	LowGpu.apply_window(window)
	check(window.content_scale_mode == mode, "Off: the window's content scale mode is untouched")
	var plain_post := post_pass()
	check(plain_post.shader == PostGrade and plain_post.visible, "Off: the runner keeps its full post grade")
	var plain := corridor()
	check(is_equal_approx(plain.scale, 0.85) and plain.glow and plain.fog and plain.adjust,
		"Off: the corridor renders at 0.85 with glow, fog and adjustment")
	check(plain.restored, "Off: the corridor restores the viewport's scale when it leaves")
	check(plain.key_light and plain.deck_light, "Off: the corridor keeps both fill lights")

	configure(["--low-gpu"])
	check(is_equal_approx(LowGpu.render_scale(0.85), 0.4) and is_equal_approx(LowGpu.render_scale(0.3), 0.3),
		"On: 3D renders at 0.4 at most, never larger than a scene asks for")
	LowGpu.apply_window(window)
	check(window.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT,
		"On: the window renders at the project size and is scaled to the screen")
	window.free()
	var lite_post := post_pass()
	check(lite_post.shader == PostGradeLite and lite_post.visible, "On: the post grade draws without a screen read")
	var light := corridor()
	check(is_equal_approx(light.scale, 0.4) and not light.glow and light.fog and light.adjust,
		"On: the corridor renders at 0.4 without glow, keeping fog and adjustment")
	check(light.restored, "On: the corridor restores the viewport's scale when it leaves")
	check(not light.key_light and not light.deck_light
		and is_equal_approx(light.ambient, plain.ambient + LowGpu.OMNI_AMBIENT),
		"On: both fill lights go by default and the ambient light rises instead")
	configure(["--low-gpu=omni=on"])
	var lit := corridor()
	check(lit.key_light and lit.deck_light and is_equal_approx(lit.ambient, plain.ambient),
		"omni=on keeps both fill lights")
	configure(["--low-gpu=post=off"])
	check(not post_pass().visible, "post=off hides the post pass")
	configure([])

	var off_log := launch([])
	check(off_log.code == 0 and not off_log.log.contains("LowGpu:"), "A plain launch leaves low-GPU mode off")
	var on_log := launch(["--low-gpu=scale=0.7"])
	check(on_log.code == 0 and on_log.log.contains("LowGpu: on (--low-gpu=scale=0.7)")
		and on_log.log.contains("scale=0.7"), "Launching with --low-gpu turns it on and logs the settings")
	var opt_out := launch(["--full-gpu"])
	check(opt_out.code == 0 and opt_out.log.contains("LowGpu: off (--full-gpu)"), "--full-gpu is logged")

	print("low_gpu: %d failures" % failures)
	quit(1 if failures > 0 else 0)
