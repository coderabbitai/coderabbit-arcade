extends RefCounted
## Low-GPU mode, for weak GPUs such as the Raspberry Pi 5's V3D. `<game> -- --low-gpu` trades some
## image quality for frame rate and leaves everything else as it was. It also turns on by itself on
## a V3D GPU (AUTO_ADAPTERS), so a Pi booth needs no new launch flag; `--full-gpu` keeps it off
## there. Elsewhere it is off unless passed. AppRouter configures it once at launch, and the scenes
## it changes read it while they build:
##   cap    The window renders at the project's 1280x720 (its aspect expanded, as before) and is
##          scaled up to the screen, so a 1080p or 4K TV costs what 720p does. Window content scale
##          mode "viewport" instead of "canvas_items".
##   scale  The runner's 3D renders at most at this fraction of the window (its own retro scale is
##          0.85), with the same bilinear upscale. 0.4 by default.
##   glow   The runner's glow (bloom) pass; off in low-GPU mode.
##   fog    The runner's depth fog; kept, it costs almost nothing.
##   adjust The runner's color adjustment; kept.
##   post   The runner's full-screen grade (scenes/runner/ui/post_fx.gd). "lite" draws it as a blended
##          overlay without reading the screen, which skips the backbuffer copy: the pursuit edge and
##          bars, letterbox and vignette stay, the color grade, grain, aberration and speed spokes go.
##          "full" keeps the original, "off" hides it.
##   omni   The runner corridor's two fill lights (the deck bounce and the key light). The
##          Compatibility renderer shades each omni light per pixel for every object it reaches;
##          off, the default, hides both and raises the ambient light by OMNI_AMBIENT in their place.
## `--low-gpu=<key>=<value>,...` turns the mode on with single settings overridden, for measuring,
## for example `--low-gpu=scale=0.75,post=full`.
const FLAG := "--low-gpu"
const OPTIONS_PREFIX := "--low-gpu="
const OFF_FLAG := "--full-gpu"
const AUTO_ADAPTERS := ["V3D"]
const DEFAULTS := {"cap": true, "scale": 0.4, "glow": false, "fog": true, "adjust": true, "post": "lite",
	"omni": false}
const POST_MODES := ["full", "lite", "off"]
const MIN_SCALE := 0.25
## Ambient energy added to the runner's environment when its fill lights are off.
const OMNI_AMBIENT := 0.2

static var enabled := false
## Why the mode is on or off, for the launch log.
static var reason := "off"
static var settings: Dictionary = DEFAULTS.duplicate()

## Reads the user args and the GPU's name. Called by AppRouter at launch; tests call it directly.
static func configure(args: PackedStringArray, adapter: String) -> void:
	enabled = false
	reason = "off"
	settings = DEFAULTS.duplicate()
	if OFF_FLAG in args:
		reason = OFF_FLAG
		return
	for arg in args:
		if arg == FLAG:
			enabled = true
			reason = FLAG
		elif arg.begins_with(OPTIONS_PREFIX):
			enabled = true
			reason = arg
			_parse(arg.substr(OPTIONS_PREFIX.length()))
	if enabled:
		return
	for name: String in AUTO_ADAPTERS:
		if adapter.to_upper().contains(name):
			enabled = true
			reason = "GPU %s" % adapter
			return

static func _parse(options: String) -> void:
	for pair in options.split(",", false):
		var parts := pair.split("=", true, 1)
		var key := parts[0].strip_edges()
		var value := parts[1].strip_edges().to_lower() if parts.size() == 2 else ""
		match key:
			"cap", "glow", "fog", "adjust", "omni":
				if value in ["1", "true", "on", "yes"]:
					settings[key] = true
				elif value in ["0", "false", "off", "no"]:
					settings[key] = false
				else:
					push_warning("LowGpu: %s wants on or off, not '%s'" % [key, value])
			"scale":
				if value.is_valid_float():
					settings.scale = clampf(value.to_float(), MIN_SCALE, 1.0)
				else:
					push_warning("LowGpu: scale wants a number, not '%s'" % value)
			"post":
				if value in POST_MODES:
					settings.post = value
				else:
					push_warning("LowGpu: post wants one of %s, not '%s'" % [POST_MODES, value])
			_:
				push_warning("LowGpu: unknown setting '%s'" % key)

static func summary() -> String:
	if not enabled:
		return "LowGpu: off (%s)" % reason
	return "LowGpu: on (%s): cap=%s scale=%s glow=%s fog=%s adjust=%s post=%s omni=%s" % [reason,
		settings.cap, settings.scale, settings.glow, settings.fog, settings.adjust, settings.post, settings.omni]

## The window's render cap; AppRouter applies it to the root window at launch.
static func apply_window(window: Window) -> void:
	if enabled and bool(settings.cap):
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT

## The 3D render scale for a scene that asks for `base`.
static func render_scale(base: float) -> float:
	return minf(base, float(settings.scale)) if enabled else base

## Applies the environment settings to the runner's Environment.
static func apply_environment(environment: Environment) -> void:
	if not enabled or environment == null:
		return
	if not bool(settings.glow):
		environment.glow_enabled = false
	if not bool(settings.fog):
		environment.fog_enabled = false
	if not bool(settings.adjust):
		environment.adjustment_enabled = false

## "full", "lite" or "off" for the runner's full-screen grade; "full" when the mode is off.
static func post_mode() -> String:
	return String(settings.post) if enabled else "full"

## Whether the runner corridor keeps its omni fill lights; always when the mode is off.
static func keep_omni_lights() -> bool:
	return not enabled or bool(settings.omni)
