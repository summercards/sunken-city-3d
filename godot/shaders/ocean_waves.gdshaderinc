// Shared by the displaced surface and its world-space wake ribbon.
// CPU sampling uses exactly these waves and phases (water_surface.gd).
uniform float u_time = 0.0;
uniform vec4 ocean_waves[4]; // direction x/z, amplitude in metres, wavelength
uniform float wave_scale = 1.0;
uniform vec4 u_boat = vec4(0.0);
// [0] swell gain, wind, precipitation, overcast. [1] wind heading and home XZ.
// [2..7] stationary wave vectors, angular frequency and amplitude in metres.
// [8] tempest, dense fog, reflected flash intensity and lightning event index.
uniform vec4 sea_spectrum[9];

vec3 swell_shelter(vec2 p) {
	vec2 offset = p - sea_spectrum[1].zw;
	float radius = length(offset);
	float u = clamp((radius - 80.0) / 260.0, 0.0, 1.0);
	float exposure = 0.085 + 0.915 * u * u * (3.0 - 2.0 * u);
	vec2 gradient = offset * (0.915 * 6.0 * u * (1.0 - u) / (260.0 * max(0.001, radius)));
	return vec3(exposure, gradient);
}

// Explicit clock entry also serves the underside material; the surface/boat
// wrapper below keeps its original u_time contract.
vec3 ocean_sample_at(vec2 p, float clock) {
	vec3 result = vec3(0.0); // height, dh/dx, dh/dz
	for (int i = 0; i < 4; i++) {
		vec4 w = ocean_waves[i];
		vec2 d = normalize(w.xy);
		float k = 6.2831853 / max(w.w, 0.01);
		// Short-crested wave packets: bend the phase across the travel direction.
		// Include envelope and phase derivatives so lighting still matches geometry.
		vec2 cross_dir = vec2(-d.y, d.x);
		float cross_k = k * 0.61;
		float cross_phase = cross_k * dot(cross_dir, p) + float(i) * 2.31 - clock * 0.19;
		float envelope = 0.72 + 0.28 * sin(cross_phase);
		vec2 envelope_grad = cross_dir * (0.28 * cross_k * cos(cross_phase));
		float phase = k * dot(d, p) - sqrt(9.81 * k) * clock + float(i) * 1.73
			+ 0.85 * sin(cross_phase * 0.83 + 0.7);
		vec2 phase_grad = k * d + cross_dir * (0.85 * 0.83 * cross_k * cos(cross_phase * 0.83 + 0.7));
		float height = sin(phase) + 0.18 * sin(phase * 2.0);
		float derivative = cos(phase) + 0.36 * cos(phase * 2.0);
		result.x += w.z * envelope * height;
		result.yz += w.z * (envelope_grad * height + envelope * phase_grad * derivative);
	}
	float energy = sea_spectrum[0].x;
	if (energy <= 0.0) return result * ((1.0 + energy) * wave_scale);
	vec3 shelter = swell_shelter(p);
	vec3 storm = vec3(0.0);
	for (int j = 2; j < 8; j++) {
		vec4 band = sea_spectrum[j];
		if (band.w <= 0.0) continue;
		// Deep-water group speed is half the carrier's phase speed.
		vec2 axis = band.xy;
		vec2 lateral = vec2(-band.y, band.x) * 0.61;
		float along = dot(axis, p);
		float advance = clock * band.z;
		float across = dot(lateral, p) + float(j) * 1.47 - advance * 0.095;
		float bend = sin(across);
		vec2 bend_grad = lateral * cos(across);
		float group_phase = 0.33 * (along - 0.5 * advance) + 0.52 * bend + float(j) * 2.17;
		float weight = 0.76 + 0.24 * sin(group_phase);
		vec2 weight_grad = (0.33 * axis + 0.52 * bend_grad) * (0.24 * cos(group_phase));
		float phase = along - advance + 0.62 * bend + float(j) * 2.17;
		float s = sin(phase);
		float c = cos(phase);
		// A zero-mean bound harmonic steepens the front and widens the trough.
		float h = s + 0.34 * (s * s - 0.5) - 0.12 * s * c;
		float derivative = c * (1.0 + 0.68 * s) - 0.12 * (c * c - s * s);
		vec2 slope = weight_grad * h + (axis + 0.62 * bend_grad) * (weight * derivative);
		storm += vec3(weight * h, slope) * band.w;
	}
	float chop = 0.19 + 0.18 * storm.x;
	storm += chop * result + (0.18 * result.x) * vec3(0.0, storm.yz);
	result += energy * (shelter.x * storm + storm.x * vec3(0.0, shelter.yz));
	return result * wave_scale;
}

vec3 ocean_sample(vec2 p) {
	return ocean_sample_at(p, u_time);
}

// Boat points toward -Z, matching Boat._forward(). Bow shoulders displace water.
float bow_height(vec2 p) {
	vec2 forward = -vec2(sin(u_boat.z), cos(u_boat.z));
	vec2 rel = p - u_boat.xy;
	float along = dot(rel, forward);
	float across = dot(rel, vec2(forward.y, -forward.x));
	float front = along - (2.35 - abs(across) * 0.72);
	return exp(-front * front * 4.0) * exp(-across * across * 0.24)
		* smoothstep(0.0, 1.0, abs(across)) * clamp(u_boat.w / 3.4, 0.0, 1.0) * 0.12;
}
