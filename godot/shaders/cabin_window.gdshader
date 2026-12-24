shader_type spatial;
render_mode unshaded, cull_disabled;
// Both windows look at the same drifting horizon. Offsets are in cabin metres.
uniform float offset = 0.0;
uniform float day = 1.0;
uniform float rain = 0.0;
uniform float cloud = 0.0;

void fragment() {
	float x = offset + (UV.x - 0.5) * 2.54;
	float t = TIME * 0.30;
	float y = 0.52 - UV.y + 0.012 * sin(t * 2.1);
	vec3 sky = mix(vec3(1.0, 0.76, 0.48), vec3(0.18, 0.56, 0.83), smoothstep(0.0, 0.50, y));
	float distance_sun = length(vec2(x + 2.09, (y - 0.18) * 1.44));
	sky = mix(vec3(0.042,0.087,0.16), sky, day);
	sky = mix(sky, vec3(0.19,0.27,0.32)*(0.24+0.76*day), cloud);
	sky += (1.0-cloud) * mix(vec3(0.52,0.65,0.72), vec3(1.0, 0.86, 0.51),day) * (1.0 - smoothstep(0.115, 0.129, distance_sun));
	float haze = sin(2.0 * x - t) + sin(5.7 * x - 0.7 * t);
	float island = 0.034 + 0.020 * sin(x * 4.0) + 0.015 * sin(x * 7.0);
	island *= smoothstep(0.55, 2.0, abs(x - 1.85));
	sky = mix(sky, vec3(0.24,0.44,0.53) * (0.08+day*0.92) * (1.0-cloud*0.61), 1.0 - smoothstep(island, island + 0.005, y));
	float chop = sin(y * 91.0 + haze + t) + sin(y * 169.0 - t + x * 3.4);
	vec3 water = mix(vec3(0.03,0.21,0.32), vec3(0.18,0.55,0.66), 1.0 + y * 1.8);
	water += vec3(0.49,0.68,0.69) * smoothstep(1.68, 1.98, chop);
	water += vec3(0.80,0.49,0.24) * smoothstep(0.1,1.6,chop) * exp(-abs(x+2.09)*3.1);
	water *= (0.09 + 0.91 * day) * (1.0 - 0.61 * cloud);
	float streak = fract((x - y*0.16) * 33.0);
	float drop = fract((y+TIME*1.9)*2.3 + sin(floor((x - y*0.16) * 33.0))*45.0);
	ALBEDO = mix(water, sky, smoothstep(0.0, 0.005, y)) + vec3(0.14*rain*smoothstep(0.81,1.0,drop)*smoothstep(0.63,1.0,streak));
}
