shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
#include "res://shaders/sunroom_underwater_color.gdshaderinc"

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 mantle : source_color = vec3(0.62, 0.93, 0.83);
uniform vec3 nucleus : source_color = vec3(1.0, 0.94, 0.74);
uniform float elapsed;
uniform float luminescence = 0.0;
uniform float beat = 1.0;
varying vec4 colony;
varying float world_y;

void vertex() {
	// A translucent drifting bell with two lobes. Independent pulses and
	// orientation keep adjacent members from swimming in lockstep.
	float seed = INSTANCE_CUSTOM.x;
	float phase = seed * 6.283185 + elapsed * beat * (0.77 + 0.54 * INSTANCE_CUSTOM.y);
	float stroke = sin(phase);
	float roll = (INSTANCE_CUSTOM.z - 0.5) * 2.4 + 0.40 * sin(phase * 0.47);
	vec2 q = VERTEX.xy * vec2(1.0 + 0.14 * stroke, 1.0 - 0.09 * stroke);
	vec2 plane = mat2(vec2(cos(roll), sin(roll)), vec2(-sin(roll), cos(roll))) * q;
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	world_y = MODEL_MATRIX[3].y;
	VERTEX = center + vec3(plane * length(MODEL_MATRIX[0].xyz), 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	colony = vec4(COLOR.a, stroke, INSTANCE_CUSTOM.w, 0.5 + 0.5 * cos(phase * 0.72));
}

void fragment() {
	vec2 p = 2.0 * UV - 1.0;
	vec2 shell = (p + vec2(0.0, 0.19)) * vec2(1.64, 2.05);
	float r = length(shell);
	float aa = clamp(fwidth(r), 0.035, 0.42);
	float bell = 1.0 - smoothstep(0.94 - aa, 0.99 + aa, r);
	float rim = exp(-32.0 * (r - 0.83) * (r - 0.83)) * (0.7 - 0.35 * shell.y);
	float core = exp(-6.8 * dot(shell, shell));
	vec2 lobes = vec2(abs(p.x + 0.13 * p.y * colony.y) - 0.16 - 0.12 * p.y, p.y - 0.34);
	float tails = exp(-75.0 * lobes.x * lobes.x - 10.0 * lobes.y * lobes.y);
	float body = bell * (0.27 + 0.56 * rim + core) + 0.48 * tails;
	float halo = exp(-3.2 * dot(p, p));
	// At subpixel distances coalesce the silhouette into one soft point.
	float shape = mix(body, 0.98 * halo, smoothstep(0.26, 0.78, fwidth(r)));
	float pulse = mix(0.5, 1.0, colony.w);
	shape += luminescence * 0.38 * pulse * halo;
	shape *= 1.0 - smoothstep(0.8, 1.0, length(p));
	float raw = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc.z = raw * 2.0 - 1.0;
#endif
	vec4 behind = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float contact = smoothstep(0.0, 0.18, -behind.z / behind.w + VERTEX.z);
	float near_fade = smoothstep(0.62, 1.95, -VERTEX.z);
	float surface = 1.0 - smoothstep(water_level - 0.55, water_level - 0.18, world_y);
	float transmission = 1.0 - region_fog_amount(length(VERTEX));
	float light = mix(0.16, 1.0, sun_strength) * exp(-0.009 * region_active_depth());
	vec3 pigment = mix(mantle, nucleus, clamp(core + colony.z * 0.30, 0.0, 1.0));
	ALBEDO = pigment * (light + luminescence * pulse * (0.45 + core));
	ALPHA = clamp(shape * colony.x * (0.72 + 0.28 * pulse), 0.0, 1.0)
		* near_fade * contact * surface * transmission;
}
