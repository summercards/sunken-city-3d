shader_type spatial;
// Underside adapter over the existing surface waves/normal texture/sun lobe.
render_mode cull_disabled, unshaded, depth_draw_opaque, fog_disabled;
#define HOME_GLINT
#include "res://shaders/uw_surface_shared.gdshaderinc"
#include "res://shaders/sunroom_underwater_color.gdshaderinc"
uniform float elapsed = 0.0;
// Resolved entry XZ and the map's existing descent fraction. No splash clock.
uniform vec3 entry_wake = vec3(0.0);
varying vec3 v_world;
void vertex() {
    v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    float clock = elapsed == 0.0 ? TIME : elapsed;
    float wake = 0.0;
    if (entry_wake.z > 0.0 && entry_wake.z < 1.0) {
        float t = entry_wake.z;
        float front = length(v_world.xz - entry_wake.xy) - (0.35 + 2.8 * t);
        float pulse = front / (0.18 + 0.32 * t);
        wake = 0.52 * pulse * exp(-pulse * pulse) * smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.22, 1.0, t));
    }
    vec3 display = underside_surface(v_world, clock,
        max(0.0, water_level - CAMERA_POSITION_WORLD.y), region_water_display(SCREEN_UV),
        uw_far_fog_display(SCREEN_UV, region_active_depth()),
        CAMERA_POSITION_WORLD, sun_direction, sun_strength, wake);
    ALBEDO = uw_display_to_hdr(display);
}
