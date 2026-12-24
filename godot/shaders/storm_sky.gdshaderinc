// Shared world-space bolt and sky noise for direct and reflected light.
const float TWO_PI = 6.28318530718;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float stratus_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), t.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0)), t.x), t.y);
}

// Straight links between independent knots. The same leader is sampled at
// the attachment of each fork, so it stays connected as the camera turns.
float lightning_knot(float t, float seed) {
	float k = floor(t);
	return mix(hash21(vec2(k, seed)), hash21(vec2(k + 1.0, seed)), fract(t)) - 0.5;
}

float leader(float t, float seed) {
	return t * (hash21(vec2(seed, 2.4)) - 0.5) * 0.21
		+ 0.095 * lightning_knot(t * 4.0, seed)
		+ 0.040 * lightning_knot(t * 11.0, seed + 1.5)
		+ 0.013 * lightning_knot(t * 26.0, seed + 4.1)
		+ 0.005 * lightning_knot(t * 64.0, seed + 8.6);
}

vec3 distant_lightning(vec3 ray, float event_id, vec2 cloud_offset) {
	// Irregular placement and size in world azimuth, independent of camera yaw.
	float interval = TWO_PI / 5.0;
	float az = atan(ray.z, ray.x) - event_id * 2.4;
	float sector = floor(az / interval + 0.5);
	float seed = mod(sector, 5.0) * 9.73 + event_id * 17.2 + 3.1;
	float local = az - sector * interval - 0.27 * (hash21(vec2(seed, 7.5)) - 0.5);
	float top = 0.19 + 0.16 * hash21(vec2(seed, 1.7));
	float t = 1.0 - ray.y / top;
	float shaft = abs(local - leader(t, seed));
	float core = 1.0 - smoothstep(0.0006, 0.0027, shaft);
	float glow = 0.16 * exp(-shaft * 115.0);
	float forks = 0.0;
	for (int i = 0; i < 4; i++) {
		float id = seed + float(i) * 3.97;
		float start = 0.13 + float(i) * 0.175 + 0.09 * hash21(vec2(id, 4.0));
		float span = 0.16 + 0.23 * hash21(vec2(id, 5.0));
		float u = (t - start) / span;
		if (u > 0.0 && u < 1.0) {
			float side = mod(float(i) + floor(seed), 2.0) * 2.0 - 1.0;
			float branch = leader(start, seed) + side * u * (0.06 + 0.095 * hash21(vec2(id, 0.1)));
			branch += (leader(u, id + 22.3) - leader(0.0, id + 22.3)) * 0.39;
			float d = abs(local - branch);
			forks = max(forks, (1.0 - smoothstep(0.0, 0.0022 - 0.0012 * u, d)) * (1.0 - u));
		}
	}
	float gate = smoothstep(-0.09, 0.14, t) * (1.0 - smoothstep(0.89, 1.0, t));
	float cloud = stratus_noise(ray.xz / (ray.y + 0.17) * 5.3 - cloud_offset);
	vec2 halo = vec2(local * 4.5, (ray.y - top * 0.83) * 6.5);
	float scatter = exp(-dot(halo, halo)) * (0.07 + 0.23 * cloud);
	float brightness = 0.66 + 0.34 * hash21(vec2(seed, 5.8));
	return brightness * (vec3(0.72, 0.88, 1.0) * (core * 1.15 + forks * 0.67 + glow) * gate
		+ vec3(0.35, 0.58, 1.0) * scatter * smoothstep(0.0, 0.08, ray.y));
}
