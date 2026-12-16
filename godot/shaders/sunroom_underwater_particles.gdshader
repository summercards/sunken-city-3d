shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
#include "res://shaders/sunroom_underwater_color.gdshaderinc"

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 tint : source_color = vec3(0.46, 0.76, 0.73);
uniform bool bubble = true;
uniform bool tidepool = false;
uniform float opacity = 0.42;
uniform float gain = 1.0;
uniform float water_fade = 0.8;
uniform float soft_contact_distance = 0.45;
varying vec4 particle_color;
varying float particle_world_y;

void vertex() {
	particle_color = COLOR;
	particle_world_y = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).y;
	// 保留实例尺度，仅把单位面片转到视平面；每类仍只有一个 MultiMesh 提交。
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	VERTEX = center + vec3(VERTEX.xy * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radial = length(p);
	float shape;
	vec3 pigment = tint * particle_color.rgb;
	if (tidepool && bubble) {
		// Two colored arcs, a broken rim and a pair of highlights. Widen the
		// silhouette at sub-pixel sizes to prevent shimmer during camera travel.
		float width = clamp(fwidth(radial) * 0.62, 0.055, 0.21);
		float edge = (radial - 0.73) / width;
		float arc = dot(p, vec2(-0.52, -0.84));
		float film = exp(-edge * edge) * (0.20 + abs(arc));
		vec2 major = p - vec2(-0.29, -0.43);
		vec2 minor = p - vec2(0.42, 0.33);
		float glint = exp(-dot(major, major) * 51.0) + exp(-dot(minor, minor) * 150.0);
		shape = (film + glint + 0.064) * (1.0 - smoothstep(0.82, 0.99, radial));
		pigment = mix(vec3(0.54, 0.33, 0.93), vec3(0.43, 0.94, 1.0), smoothstep(-0.66, 0.22, arc));
		pigment += vec3(0.66, 0.62, 0.40) * glint;
	} else if (bubble) {
		float band = (radial - 0.74) / 0.095;
		float rim = exp(-band * band) * 0.58;
		float glint = exp(-dot(p - vec2(-0.24, -0.34), p - vec2(-0.24, -0.34)) * 64.0);
		shape = (rim + glint * 0.75 + max(0.0, 1.0 - radial * radial) * 0.025)
			* (1.0 - smoothstep(0.82, 0.98, radial));
	} else {
		shape = exp(-radial * radial * 4.8) * (1.0 - smoothstep(0.55, 1.0, radial));
	}
	if (!bubble) {
		// Tiny plankton need a bright centre in both seas, not more particles.
		shape += 0.48 * exp(-dot(p, p) * 24.0);
		if (!tidepool) {
			// Anti-alias the old maps' much smaller motes as they shrink below 2px.
			float footprint = smoothstep(0.35, 1.0, fwidth(radial));
			shape = mix(shape, exp(-radial * radial * 2.0) * (1.0 - smoothstep(0.82, 1.0, radial)), footprint);
		}
		pigment = mix(tint, vec3(0.67, 0.94, 1.0), tidepool ? 1.0 : 0.75) * particle_color.rgb;
	}
	float raw_depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc.z = raw_depth * 2.0 - 1.0;
#endif
	vec4 opaque_view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float opaque_depth = -opaque_view.z / opaque_view.w;
	float soft_contact = smoothstep(0.0, soft_contact_distance, opaque_depth + VERTEX.z);
	float camera_fade = smoothstep(0.35, 1.3, -VERTEX.z);
	float far_fade = 1.0 - smoothstep(65.0, 150.0, length(VERTEX));
	float active_depth_m = region_active_depth();
	float water_fog=region_fog_amount(length(VERTEX));
	float surface_fade = 1.0 - smoothstep(water_level - 0.14, water_level - 0.02, particle_world_y);
	ALBEDO = mix(pigment,uw_display_to_hdr(region_water_display(SCREEN_UV)),water_fog);
	// Keep local plankton in the inhabited basin. Fade before open water.
	float basin = tidepool ? 1.0 - smoothstep(150.0, 210.0, length(CAMERA_POSITION_WORLD.xz)) : 1.0;
	ALPHA = basin * shape * opacity * particle_color.a * soft_contact * camera_fade * far_fade * gain * (1.0-water_fog) * surface_fade * water_fade * mix(1.0, 0.45, smoothstep(30.0, 120.0, active_depth_m));
}
