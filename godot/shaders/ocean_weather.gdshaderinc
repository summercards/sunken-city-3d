// Fragment helpers shared by both water schemes. Weather comes from the same
// spectrum as the hull. Only features too small to lift a boat are added here.

// Each impact starts and ends in its own cell, with a new centre every cycle.
// The secondary ring follows the splash. xy = slope, z = bright rim.
vec3 rain_impact(vec2 uv, float clock, float footprint) {
	vec2 cell = floor(uv);
	float t = clock + hash(cell);
	float age = fract(t);
	vec2 seed = cell + floor(t) * vec2(1.73, -2.31);
	vec2 delta = fract(uv) - 0.5 - (vec2(hash(seed), hash(seed + vec2(9.7, 5.3))) - 0.5) * 0.33;
	float distance_to_drop = length(delta);
	vec2 outward = delta / max(distance_to_drop, 0.002);
	// At skiff scale, the broken capillary ring is only a few centimetres wide.
	float size = 0.065 + 0.046 * hash(seed + 27.1);
	float radius = 0.006 + size * age;
	float edge = distance_to_drop - radius;
	float width = max(0.006, footprint * 0.43);
	float leading = 1.0 - smoothstep(0.0, width * 1.6, abs(edge));
	float following = 1.0 - smoothstep(0.0, width * 1.7, abs(edge + 0.024));
	float life = smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.15, 0.95, age));
	float arc = smoothstep(0.26, 0.69, noise(seed + outward * 1.7));
	float slope = leading - following * smoothstep(0.12, 0.45, age) * 0.67;
	return vec3(outward * slope * 0.30, leading * arc * 0.102) * life * (0.45 + arc * 0.55);
}


// Keep the harbour's authored flat-water optics. Wind, swell and rain blend
// into the resolved surface, without changing UVs when the wind turns.
float developed_sea() {
	vec4 w = sea_spectrum[0];
	return smoothstep(0.015, 0.18, max(max(w.x,w.y - 0.22),max(w.z, w.w * 0.47)));
}

// Dispersion in world metres. Neither gusts nor heading participate in phase.
// The transverse sidebands cut each ridge into groups rather than parallel lines.
vec2 wind_ridge(vec2 p, vec2 dir, float k, float seed, float pixel) {
	float w = sqrt(9.81 * k);
	float side = dot(p, vec2(-dir.y,dir.x)) * k * 0.33 - w * u_time * 0.21 + seed;
	float phase = dot(p,dir) * k - w * u_time + seed + 1.32 * sin(side);
	float gain = 0.16 + 0.84 * pow(max(dot(dir,sea_spectrum[1].xy),0.0),2.0);
	float shape = cos(phase) + 0.19 * sin(phase * 2.0);
	vec2 tilt = dir + 0.44 * cos(side) * vec2(-dir.y,dir.x);
	return tilt * (shape * gain * (1.0 - smoothstep(0.88,2.72,pixel*k)));
}

float weather_chop(vec2 p, vec3 wave, float view_range, inout vec2 slope) {
	vec4 weather = sea_spectrum[0];
	float footprint = length(fwidth(p));
	float wind_gain = smoothstep(0.13, 0.95, weather.y);
	float near_chop = 1.0 - smoothstep(27.0, 98.0, view_range);
	float blend = developed_sea();
	// The sheltered clear preset retains its two faint original ripples.
	if (blend < 1.0 && wind_gain > 0.0 && near_chop > 0.0) {
		vec2 wind = sea_spectrum[1].xy;
		vec2 across = vec2(-wind.y, wind.x);
		vec2 uv = vec2(dot(wind, p), dot(across, p));
		float rough = sin(uv.x * 5.4 - u_time * 6.4 + 2.2 * sin(uv.y * 1.9 + u_time * 0.7));
		float fine = sin(dot(uv, vec2(12.1, 5.7)) - u_time * 10.4 + sin(uv.y * 6.3 + u_time));
		fine *= 1.0 - smoothstep(0.06, 0.28, footprint);
		slope += (wind * rough * 0.097 + (wind + across * 0.51) * fine * 0.069)
			* wind_gain * near_chop * (1.0 - smoothstep(0.17, 0.48, footprint)) * (1.0 - blend);
	}
	if (blend > 0.0 && wind_gain > 0.0 && near_chop > 0.0) {
		// Longer orbital motions carry the small ripples with them.
		vec2 q = p + wave.yz * 0.56;
		vec2 capillary = vec2(0.0);
		for (int i = 0; i < 6; i++) {
			float a = float(i) * 1.04719755 + 0.17;
			vec2 d = vec2(cos(a), sin(a));
			capillary += wind_ridge(q, d, 3.3 + float((i * 5) % 6) * 0.97, a * 5.3, footprint);
			vec2 diagonal = mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866)) * d;
			capillary += 0.68 * wind_ridge(q, diagonal, 10.8 + float((i * 7) % 5) * 3.45, a * 3.1, footprint);
		}
		float ripple_gain = sqrt(wind_gain) * blend;
		float exposure = smoothstep(-0.84, 0.72, wave.x);
		slope += capillary * ((0.064 + 0.041 * exposure) * near_chop * ripple_gain);
	}
	float rain = weather.z * (1.0 - smoothstep(10.0, 32.0, view_range))
		* (1.0 - smoothstep(0.017, 0.052, footprint));
	if (rain < 0.001) return 0.0;
	vec3 drops = rain_impact(p * 0.97, u_time * 2.72, footprint);
	if (rain > 0.25) {
		vec2 rotated = vec2(p.x * 0.8 + p.y * 0.6, p.y * 0.8 - p.x * 0.6);
		vec3 more = rain_impact(rotated * 1.35 + vec2(13.1, 4.3), u_time * 3.2, footprint * 1.35);
		drops += vec3(more.x * 0.8 - more.y * 0.6, more.x * 0.6 + more.y * 0.8, more.z)
			* smoothstep(0.25, 0.86, rain);
	}
	slope += drops.xy * rain;
	return drops.z * rain;
}


// The weight is computed in the displaced wave's coordinates. Small-scale
// detail follows orbital motion; no wind-rotated or time-scrolling foam sheet.
float breaking_caps(vec2 p, vec3 wave, float shore_d, float view_range) {
	float energy = max(sea_spectrum[0].x,0.0);
	float footprint = length(fwidth(p));
	float strength = energy * swell_shelter(p).x;
	if (strength < 0.05 || view_range > 146.0) return 0.0;
	float elevation = wave.x / max(wave_scale,0.1);
	float crest = smoothstep(0.16 + strength * 0.46, 0.36 + strength * 0.76,elevation);
	float front = -dot(wave.yz,sea_spectrum[1].xy);
	float pressure = crest * smoothstep(0.018,0.21,front);
	float limit = smoothstep(0.08,0.74,strength) * smoothstep(0.7,3.5,shore_d)
		* (1.0 - smoothstep(54.0,146.0,view_range));
	if (pressure < 0.001) return 0.0;
	// Break up the lip at two distinct scales. Attenuate the bubbles
	// before they are smaller than a pixel, without outlining the gaps.
	vec2 q = p + wave.yz * 1.21;
	float gaps = noise(q * 1.31 + wave.x * 0.38);
	q += 0.29 * vec2(gaps, noise(q.yx * 1.9));
	float froth = noise(q * 6.37);
	float bubbles = mix(noise(q * 21.3), 0.5, smoothstep(0.02, 0.07, footprint));
	float clump = mix(froth, 0.5, smoothstep(0.06, 0.23, footprint));
	float density = 0.37 * gaps + 0.33 * clump + 0.30 * bubbles;
	float edge = smoothstep(0.57, 1.07, pressure * 0.57 + density);
	float pores = smoothstep(0.33, 0.81, density);
	return limit * edge * smoothstep(0.0, 0.42, pressure) * (0.07 + 0.59 * pores);
}

// Hull wash is less conspicuous in broken seas. Keep the oar pulses.
float weather_hull(vec2 p, vec3 wave, vec2 vessel_foam, float developed) {
	float hull = vessel_foam.x;
	if (hull > 0.0 && developed > 0.0) {
		vec2 q = p + wave.yz * 0.65;
		float edge = noise(q * 6.6) * 0.5 + noise(q * 16.3) * 0.5;
		hull *= mix(1.0, smoothstep(0.18, 0.85, edge) * 0.68, developed);
	}
	return max(hull, vessel_foam.y);
}

vec3 weather_body(vec3 body, vec3 wave, float view_range, float deep_water,
		vec2 slope, vec3 eye, vec2 p, vec3 n, vec3 horizon, vec3 zenith) {
	float activity = developed_sea();
	float grey = sea_spectrum[0].w;
	float rough = max(0.0, sea_spectrum[0].x);
	float shade = clamp(dot(wave.yz, sea_spectrum[1].xy), -0.55, 0.55);
	float face = 1.0 - smoothstep(85.0, 300.0, view_range);
	float overcast = smoothstep(0.07, 0.95, grey + rough * 0.22);
	vec3 result = body;
	if (activity < 1.0) {
		// Authored calm water, deliberately kept out of developed wind waves.
		float offshore = smoothstep(185.0, 315.0, length(p - sea_spectrum[1].zw));
		float visibility = face * deep_water * offshore;
		if (visibility > 0.001) {
			vec2 drift = vec2(0.94, 0.34) * u_time;
			float eddy = noise(p * 0.84 - drift * 0.27);
			vec2 grain = p * 3.15 + vec2(eddy * 2.1) - drift * 1.23;
			vec2 fine = vec2(noise(grain),noise(grain * 1.43 + 71.0)) - 0.5;
			vec2 facets = slope + fine * (0.13 + 0.18 * sea_spectrum[0].y);
			float facing = dot(normalize(vec3(-facets.x, 1.0, -facets.y)),eye);
			float sheen = 1.0 - smoothstep(0.025, 0.55, abs(facing));
			float ribbon = smoothstep(0.19, 0.53, dot(facets,eye.xz) + (eddy-0.5)*0.2);
			float rim = sheen * (0.12 + 0.16 * eddy) + ribbon * 0.22;
			result *= 1.0 - visibility * 0.24 * smoothstep(0.32,0.87,facing);
			result = mix(result,vec3(0.29,0.62,0.79),visibility*rim);
		}
	}
	if (activity <= 0.0) return result;
	// Sky reflected by the same optical normal that catches the sun. Below
	// the local horizon the reflected ray hits the next face, not white sky.
	float incidence = clamp(dot(n, eye),0.0,1.0);
	vec3 ray = reflect(-eye,n);
	float fresnel = 0.022 + 0.978 * pow(1.0-incidence,5.0);
	float rise = smoothstep(-0.87,1.16,wave.x);
	vec3 sun = normalize(sun_direction + vec3(0.0, 0.0001, 0.0));
	float sunward = dot(n, sun);
	float open_sea = smoothstep(130.0,320.0,length(p-sea_spectrum[1].zw));
	vec3 depth = mix(vec3(0.002,0.026,0.079),vec3(0.008,0.093,0.138),rise);
	depth *= mix(0.69,1.16,smoothstep(0.02,0.96,sunward));
	vec3 water = mix(body,depth,deep_water*overcast*0.74);
	float crest_light = smoothstep(0.16,1.21,wave.x) * smoothstep(0.0,0.28,abs(shade));
	water += vec3(0.004,0.071,0.063)*crest_light*deep_water;
	vec3 reflected = mix(horizon,zenith,smoothstep(0.06,0.86,ray.y));
	// Broad sky light and sharper reflections near the horizon. Shadowed
	// troughs have a smaller visible patch of sky than the lip does.
	float skyline = smoothstep(-0.37, 0.055, ray.y);
	reflected = mix(depth * 1.18 + horizon * 0.10, reflected, skyline * mix(0.59, 1.0, rise));
	float backlight = pow(max(dot(ray, sun), 0.0), 22.0);
	reflected += horizon * (0.65 * backlight * (1.0 - overcast) * skyline);
	float glancing = (0.022 + fresnel*0.81) * (0.35 + 0.65*open_sea);
	water = mix(water,reflected,glancing);
	return mix(result,water,activity*face);
}

// Preserve the authored calm exposure and retain whitewater detail in the dark.
vec3 weather_exposure(vec3 light, float range_m, float foam, vec3 wave) {
	vec3 weather = sea_spectrum[8].xyz;
	if (weather.x > 0.0) {
		float crest = smoothstep(-1.8, 1.9, wave.x);
		float lit_face = smoothstep(-0.39, 0.26, dot(wave.yz,sea_spectrum[1].xy));
		vec3 storm = light * vec3(0.15,0.16,0.20) * (0.72 + crest*0.48);
		storm += vec3(0.20,0.24,0.28) * foam;
		storm += weather.z * (0.1 + 0.9 * lit_face) * vec3(0.06,0.10,0.16);
		storm = mix(storm,vec3(0.017,0.041,0.077),smoothstep(32.0,153.0,range_m));
		light = mix(light, storm, weather.x);
	}
	return mix(light, vec3(0.47,0.59,0.67), weather.y * smoothstep(16.0,48.0,range_m));
}
