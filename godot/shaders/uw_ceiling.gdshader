shader_type spatial;
// Same underside adapter as the home map; no independent sine displacement.
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/uw_water_color.gdshaderinc"
#include "res://shaders/uw_surface_shared.gdshaderinc"
uniform float elapsed = 0.0;
uniform float dive_depth = 10.0;
varying vec3 v_world;
void vertex() {
    v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    float clock = elapsed == 0.0 ? TIME : elapsed;
    vec3 display = underside_surface(v_world, clock,
        max(0.0, v_world.y - CAMERA_POSITION_WORLD.y), uw_gradient_display(SCREEN_UV, dive_depth),
        uw_far_fog_display(SCREEN_UV, dive_depth),
        CAMERA_POSITION_WORLD, sun_direction, sun_strength, 0.0);
    ALBEDO = uw_display_to_hdr(display);
}
