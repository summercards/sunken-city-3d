shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// New-traveler creation studio: one saturated dopamine plane with a slowly
// drifting, breathing tone-on-tone watermark tiled from the hand-drawn icons.
// Unshaded and independent of the live world, time of day and weather.

uniform sampler2D icon_atlas : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 base_color : source_color = vec4(1.0, 0.545, 0.42, 1.0);
uniform vec4 pattern_color : source_color = vec4(0.91, 0.29, 0.45, 1.0);
// Number of icon cells across and down the backdrop quad.
uniform vec2 icon_grid = vec2(9.0, 5.0625);
// Hand-drawn atlas is 7 columns x 4 rows of 28 icons.
uniform vec2 atlas_columns = vec2(7.0, 4.0);
// Slow drift and wobble are measured in icon-cell units per second.
uniform vec2 icon_drift = vec2(0.14, 0.065);
uniform float motion_time = 0.0;
uniform float pattern_strength = 0.55;
uniform float wave_amplitude = 0.10;
uniform float wave_speed = 0.55;
uniform float pulse_strength = 0.16;

void fragment() {
	vec2 cell = UV * icon_grid;
	float t = motion_time;
	vec2 warp = vec2(
		sin(cell.y * 0.82 + t * wave_speed),
		cos(cell.x * 0.74 - t * wave_speed * 0.8)) * wave_amplitude;
	vec2 atlas_uv = (cell + icon_drift * t + warp) / atlas_columns;
	float mask = texture(icon_atlas, atlas_uv).a;
	float breath = 1.0 + pulse_strength * sin(t * 0.8 + cell.x * 0.11 + cell.y * 0.13);
	float ink = clamp(mask * pattern_strength * breath, 0.0, 1.0);
	ALBEDO = mix(base_color.rgb, pattern_color.rgb, ink);
}
