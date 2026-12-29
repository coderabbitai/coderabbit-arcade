shader_type canvas_item;
render_mode unshaded, blend_mix;

// Low-GPU stand-in for post_grade.gdshader (app/low_gpu.gd), driven by the same uniforms from
// post_fx.gd. It never reads the screen, so the renderer skips the backbuffer copy, and it draws as
// one blended overlay. The vignette, pursuit edge, pursuit bars and letterbox come out exactly as
// in the full grade; the color grade, grain, aberration, Nitro lift and speed spokes are left out.
uniform float clock = 0.0;
uniform float grain_seed = 17.0;
uniform float grade : hint_range(0.0, 1.0) = 0.85;
uniform float grain : hint_range(0.0, 0.03) = 0.018;
uniform float vignette : hint_range(0.0, 1.0) = 0.16;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color : source_color = vec4(1.0, 0.302, 0.239, 1.0);
uniform float corner_bars : hint_range(0.0, 1.0) = 0.0;
uniform float pulse = 0.0;
uniform float scanlines = 0.0;
uniform float aberration : hint_range(0.0, 1.0) = 0.0;
uniform float letterbox : hint_range(0.0, 1.0) = 0.0;
uniform float speed : hint_range(0.0, 1.0) = 0.0;
uniform float bloom_lift : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - 0.5;
	float edge = smoothstep(0.25, 1.25, length(centered * 2.0));
	float pursuit_alpha = clamp(edge * strength * (0.8 + 0.2 * pulse), 0.0, 0.72);
	float border = min(uv.y, 1.0 - uv.y);
	float pursuit_bars = (1.0 - smoothstep(corner_bars * 0.06, corner_bars * 0.06 + SCREEN_PIXEL_SIZE.y, border)) * step(0.001, corner_bars) * 0.65;
	float cinema_bars = (1.0 - smoothstep(letterbox * 0.065, letterbox * 0.065 + SCREEN_PIXEL_SIZE.y, border)) * step(0.001, letterbox);
	float bars = max(pursuit_bars, cinema_bars);
	// The full grade computes ((src * (1 - edge * vignette)) mixed toward color * 0.28 by
	// pursuit_alpha) * (1 - bars). As a mix blend, out = rgb * a + src * (1 - a), that is:
	float keep = (1.0 - edge * vignette) * (1.0 - pursuit_alpha) * (1.0 - bars);
	float a = 1.0 - keep;
	vec3 tint = color.rgb * 0.28 * pursuit_alpha * (1.0 - bars);
	COLOR = vec4(a > 0.0001 ? tint / a : vec3(0.0), a);
}
