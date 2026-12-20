shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://src/plant_authoring/game_wind.gdshaderinc"
uniform float seconds;
uniform vec3 focus;
uniform float reveal = 0.0;
uniform float dusk = 0.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec3 sway = plant_game_wind(world, seconds, 1.0, vec2(.87,.49), .085,
		UV.x, world.y * .63, world.x);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(sway,0.)).xyz;
}
void fragment() {
	// Reveal the actor only where the actual line of sight crosses foliage.
	if (reveal > 0.0) {
		vec3 ray = normalize(CAMERA_POSITION_WORLD - focus);
		float t = dot(world - focus, ray);
		if (t > 0.0) {
			float r = length(world - focus - ray*t);
			float mask = smoothstep(.75,1.65,r);
			if (mask < fract(dot(floor(FRAGCOORD.xy),vec2(.754877,.56984)))) discard;
		}
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .93;
	SPECULAR = .13;
	EMISSION = COLOR.rgb * (UV.y * (.04 + .88 * dusk));
}
