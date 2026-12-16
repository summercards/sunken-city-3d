// SEA-OCEAN underside adapter. Reuses the existing surface wave field and
// large_waves texture, but never samples shore foam, seabed colour or SSR.
#include "res://shaders/ocean_waves.gdshaderinc"
uniform sampler2D large_wave_normals : hint_normal, repeat_enable, filter_linear_mipmap;
// P 面板「水下海面」的唯一运行参数组。动态输入（水位、深度、太阳方向、
// 相机和 SCREEN_UV）仍由活动地图/Session 注入，不在调试面板里伪造第二套真相。
uniform float underside_normal_metres = 28.0;
uniform float underside_normal_strength = 0.36;
uniform float underside_wave_scale_x = 0.42;
uniform float underside_wave_scale_z = 0.82;
uniform float underside_wave_time_scale = 0.55;
uniform float underside_normal_scroll_x = 0.006;
uniform float underside_normal_scroll_z = 0.003;
uniform float underside_normal_b_scale_x = 0.83;
uniform float underside_normal_b_scale_z = 1.13;
uniform float underside_normal_b_scroll = 0.73;
uniform vec2 underside_normal_b_offset = vec2(0.37, 0.61);
uniform float underside_wave_slope = 0.65;
uniform float underside_normal_influence = 0.9;
uniform float underside_incident_normal_mix = 0.55;
uniform float underside_wave_light = 0.85;
uniform float underside_ridge_low = 0.025;
uniform float underside_ridge_high = 0.105;
uniform float underside_ridge_strip_mix = 0.018;
uniform float underside_break_low = 0.43;
uniform float underside_break_high = 0.58;
uniform float underside_break_floor = 0.35;
uniform float underside_break_gain = 0.65;
uniform float underside_crest_up_low = 0.02;
uniform float underside_crest_up_high = 0.55;
// These are display-space water colours. Keep them as raw vec3 values so
// adding the inspector controls does not apply a second sRGB conversion to
// the signed adapter's existing defaults.
uniform vec3 underside_body_bottom = vec3(0.045, 0.31, 0.66);
uniform vec3 underside_body_top = vec3(0.13, 0.57, 0.86);
uniform vec3 underside_crest_colour = vec3(0.77, 0.97, 1.0);
uniform float underside_crest_depth_min = 0.65;
uniform float underside_crest_depth_max = 1.0;
uniform float underside_daylight_floor = 0.16;
uniform float underside_depth_near = 2.0;
uniform float underside_depth_far = 120.0;
uniform float underside_depth_light_shallow = 1.0;
uniform float underside_depth_light_deep = 0.46;
uniform float underside_sun_light = 1.05;
uniform float underside_sun_ior = 1.333;
uniform float underside_sun_sharpness = 360.0;
uniform float underside_sun_variance_divisor = 24.0;
uniform float underside_sun_lobe_gain = 2.2;
uniform float underside_sun_core_mix = 0.75;
uniform float underside_sun_halo_power = 24.0;
uniform float underside_sun_halo_mix = 0.26;
uniform float underside_sun_max_mix = 0.88;
uniform vec3 underside_sun_display_colour = vec3(0.94, 0.99, 1.0);
uniform float underside_surface_edge_near = 125.0;
uniform float underside_surface_edge_far = 190.0;
uniform float underside_edge_gradient_mix = 1.0;
uniform float underside_display_max = 0.98;
uniform float underside_time = 0.0;

vec2 underside_strip(vec2 uv, float clock, out float breaker) {
    // Source texture is X-up: G/B are its two centred slope channels.
    // R has a mean of 0.995 and must not be mistaken for centred X slope.
    vec2 drift = vec2(clock * underside_normal_scroll_x, clock * underside_normal_scroll_z);
    vec2 a = texture(large_wave_normals, uv - drift).gb;
    vec2 b = texture(large_wave_normals, uv * vec2(underside_normal_b_scale_x, underside_normal_b_scale_z)
        + drift * underside_normal_b_scroll + underside_normal_b_offset).gb;
    breaker = b.y;
    return (a + b - vec2(1.0)) * 2.0;
}

// Same derivative-filtered exponential lobe as water.gdshader: filter the
// angular footprint instead of drawing unfiltered white pixel noise.
float underside_sun_lobe(vec3 transmitted, vec3 toward_sun) {
    float alignment = clamp(dot(transmitted, toward_sun), 0.0, 1.0);
    vec3 dx = dFdx(transmitted);
    vec3 dy = dFdy(transmitted);
    float variance = (dot(dx, dx) + dot(dy, dy)) / max(underside_sun_variance_divisor, 0.001);
    float core_sharpness = underside_sun_sharpness;
#ifdef HOME_GLINT
    // Preserve lit_patch, halo and wave coordinates. Only narrow individual highlights.
    core_sharpness *= 1.44;
#endif
    float width = 1.0 / (1.0 + core_sharpness * variance);
    return clamp(exp2(-1.44269504089 * core_sharpness * (1.0 - alignment) * width)
        * width * underside_sun_lobe_gain, 0.0, 1.0);
}

// Seen from just below a wave, adjacent facets can show sky or reflect the
// brighter water near the horizon. Resolve that transition on the moving normal,
// not as a circle centred on the camera or a wider white solar highlight.
vec3 underside_shallows(vec3 base, vec2 xz, vec3 ray, float clock, vec3 wave, vec2 slope,
        float swell, float wake, float alignment, float amount) {
    vec2 drift = vec2(underside_normal_scroll_x, underside_normal_scroll_z) * clock;
    vec2 uv = (xz + 0.58 * wave.yz + ray.xz * wave.x) / max(underside_normal_metres, 1.0);
    vec2 chop = texture(large_wave_normals, uv * 8.2 - drift * 9.0).gb - vec2(0.5);
    vec2 fine_uv = vec2(-uv.y, uv.x) * 23.0 + drift * 14.0 + chop * 0.24;
    vec2 capillary = texture(large_wave_normals, fine_uv).gb - vec2(0.5);
    vec2 ripple = (chop + 0.60 * vec2(capillary.y, -capillary.x)) * underside_normal_strength;
    vec2 tilt = (slope + 4.8 * ripple) * underside_normal_influence;
    vec3 normal = normalize(vec3(-tilt.x, 1.0, -tilt.y));
    float incidence = clamp(dot(ray, normal) + wake, 0.0, 1.0);
    float ior = max(1.001, underside_sun_ior);
    float snell = 1.0 - ior * ior * (1.0 - incidence * incidence);
    float width = 0.12 + 0.6 * fwidth(snell);
    float window = smoothstep(-width, width, snell);
    float sky_up = sqrt(max(snell, 0.0));
    // Outside the window a tilted facet catches the luminous surface again.
    // Keep this fill cyan; reserve white for the directional lobe below.
    float fold = reflect(ray, normal).y + ray.y + wake + (swell - 0.5) * 0.17;
    float spread = 0.025 + 0.65 * fwidth(fold);
    float facets = smoothstep(0.055 - spread, 0.23 + spread, fold);
    float edge_light = smoothstep(0.25 - spread, 0.42 + spread, fold);
    vec3 sea_light = mix(underside_body_top, vec3(0.035, 0.99, 1.0), 0.88);
    vec3 reflected = mix(sea_light, underside_crest_colour, 0.55 * edge_light);
    vec3 transmitted = mix(sea_light, underside_crest_colour, 0.92 - 0.58 * sky_up);
    vec3 tint = mix(reflected, transmitted, window);
    float bounce = 0.17 + 0.40 * swell + 0.69 * facets + 0.18 * edge_light;
    float light = mix(bounce, 1.32 - 0.38 * sky_up, window) * (0.96 + 0.16 * alignment);
    return mix(base, max(base, tint), clamp(amount * light, 0.0, 1.0));
}

vec3 underside_surface(vec3 world, float clock, float column, vec3 fog_display, vec3 far_fog_display, vec3 camera_position,
        vec3 sun_dir, float daylight_strength, float wake) {
    // Stretch the existing wave packets along the crest, without changing the
    // above-water wave field. The low-amplitude normal layers only bend/break the ribbons.
    const vec2 wind = vec2(0.82, -0.57236);
    const vec2 across = vec2(0.57236, 0.82);
    float along_wind = dot(world.xz, wind);
    float along_crest = dot(world.xz, across);
    float breaker;
    vec2 strip = underside_strip(world.xz / max(underside_normal_metres, 1.0), clock, breaker);
    float bend = 0.92 * sin(along_crest * 0.34 + along_wind * 0.083 - clock * 0.14) + 0.42 * strip.x;
    vec2 p = wind * (along_wind * (underside_wave_scale_z * 1.68) + bend)
        + across * along_crest * (underside_wave_scale_x * 1.38);
    vec3 wave = ocean_sample_at(p, clock * underside_wave_time_scale);
    vec2 slope = wave.yz * underside_wave_slope + strip * underside_normal_strength * 0.34;

    vec3 ray = world - camera_position;
    float path_m = max(length(ray), 0.001);
    vec3 incident = ray / path_m;
    vec3 s = normalize(sun_dir);
    vec2 sxz = s.xz / max(underside_sun_ior, 1.001);
    vec3 underwater_sun = vec3(sxz.x, sqrt(max(0.01, 1.0 - dot(sxz, sxz))), sxz.y);
    // A soft angular footprint of refracted sunlight, using the unperturbed
    // ray so wave normals cannot scatter bright freckles across the whole plane.
    float alignment = max(dot(incident, underwater_sun), 0.0);
    float daylight = daylight_strength * smoothstep(0.01, 0.20, s.y);
    float lit_patch = smoothstep(0.825, 0.975, alignment) * daylight;
    vec3 light_ray = normalize(incident - vec3(slope.x, 0.0, slope.y) * underside_normal_influence);
    float sun_core = underside_sun_lobe(light_ray, underwater_sun);
    float sun_halo = pow(alignment, underside_sun_halo_power);

    float crest_slope = dot(wave.yz, wind) + strip.x * underside_ridge_strip_mix;
    float footprint = fwidth(crest_slope);
    float ridge = smoothstep(underside_ridge_low - footprint * 0.33,
        max(underside_ridge_low + 0.001, underside_ridge_high) + footprint * 0.33, crest_slope);
    float broken = smoothstep(underside_break_low, underside_break_high, breaker);
    float crest = ridge * (underside_break_floor + underside_break_gain * broken)
        * (1.0 - smoothstep(0.042, 0.13, footprint));
    float upward = smoothstep(underside_crest_up_low, underside_crest_up_high, max(incident.y, 0.0));
    float depth_light = mix(underside_depth_light_shallow, underside_depth_light_deep,
        smoothstep(underside_depth_near, underside_depth_far, column));
    float daytime = mix(underside_daylight_floor, 1.0, daylight_strength);
    vec3 body = mix(underside_body_bottom, underside_body_top, upward) * depth_light * daytime;
    vec3 display = mix(fog_display, body, 0.40 * upward);
    // Transmitted light colours the water, not just the white glints. Its
    // intensity rolls with the height and slope of the same travelling wave.
    float swell = clamp(0.50 + wave.x * 1.65 + dot(slope, wind) * 0.85, 0.0, 1.0);
    // The viewing column is uniform over the plane; keep the two close-up
    // normal samples out of deep shots. Grazing paths dissolve into the fog.
    if (column < 19.0) {
        float near_water = (1.0 - smoothstep(2.0, 19.0, column)) * (1.0 - smoothstep(12.0, 48.0, path_m));
        float fill = smoothstep(0.018, 0.23, incident.y) * sqrt(max(daylight, 0.0))
            * min(underside_sun_light, 1.0) * min(underside_wave_light * 1.25, 1.0);
        // Leave headroom for the original solar transmission and crest lobe.
        fill *= (1.0 - 0.76 * lit_patch) * (1.0 - 0.22 * smoothstep(0.6, 1.0, daylight));
        display = underside_shallows(display, world.xz, incident, clock, wave, slope, swell, wake,
            alignment, near_water * fill);
    }
    float transmission = pow(lit_patch, 1.35) * min(underside_sun_light, 1.0) * upward;
    display += vec3(0.008, 0.25, 0.19) * (transmission * depth_light * mix(0.26, 0.86, swell));
    vec3 crest_colour = underside_crest_colour * mix(underside_crest_depth_min, underside_crest_depth_max, depth_light);
    float wave_mix = crest * lit_patch * underside_wave_light * mix(underside_incident_normal_mix, 1.0, upward);
    display = mix(display, max(display, crest_colour), clamp(wave_mix * 0.83, 0.0, 1.0));
    float glint = (sun_core * underside_sun_core_mix * mix(0.16, 0.66, crest)
        + sun_halo * underside_sun_halo_mix * 0.36) * lit_patch * underside_sun_light;
    display = mix(display, max(display, underside_sun_display_colour * mix(underside_crest_depth_min, 1.0, depth_light)),
        clamp(glint, 0.0, underside_sun_max_mix));

    // Lose surface contrast toward the horizon before the finite mesh ends.
    // The far value is the actual fog/sky display colour, not a second palette or fog pass.
    float grazing = 1.0 - smoothstep(0.08, 0.32, incident.y);
    float edge_near = underside_surface_edge_near * mix(1.0, 0.46, grazing);
    float edge_far = max(edge_near + 0.01, underside_surface_edge_far * mix(1.0, 0.72, grazing));
    float edge = smoothstep(edge_near, edge_far, path_m) * underside_edge_gradient_mix;
    float near_camera = 1.0 - smoothstep(3.0, 7.0, path_m);
    float surface_lift = near_camera * daylight * 0.10 * (1.0 - 0.45 * edge);
    display += vec3(0.006, 0.055, 0.070) * surface_lift;
    return mix(clamp(display, vec3(0.0), vec3(underside_display_max)), far_fog_display, edge);
}
