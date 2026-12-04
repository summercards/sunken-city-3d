shader_type spatial;
// Underside adapter over the existing surface waves/normal texture/sun lobe.
render_mode cull_disabled, unshaded, depth_draw_opaque, fog_disabled;
#include "res://shaders/uw_surface_shared.gdshaderinc"
#include "res://shaders/sunroom_underwater_color.gdshaderinc"
uniform float elapsed = 0.0;
varying vec3 v_world;
void vertex() {
    v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    float clock = elapsed == 0.0 ? TIME : elapsed;
    vec3 display = underside_surface(v_world, clock,
        max(0.0, water_level - CAMERA_POSITION_WORLD.y), region_water_display(SCREEN_UV),
        uw_far_fog_display(SCREEN_UV, region_active_depth()),
        CAMERA_POSITION_WORLD, sun_direction, sun_strength);
    ALBEDO = uw_display_to_hdr(display);
}
