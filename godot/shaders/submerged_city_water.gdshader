shader_type spatial;
// Render only the submerged side, leaving above-water and atlas cameras clear.
render_mode cull_front, unshaded, depth_draw_opaque, fog_disabled;
#define HOME_GLINT
#include "res://shaders/uw_surface_shared.gdshaderinc"

uniform vec3 sky_sun = vec3(0.31,0.84,0.39);
uniform vec3 far_water : source_color = vec3(0.09,0.40,0.54);
varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
    float column = max(0.0,world_pos.y-CAMERA_POSITION_WORLD.y);
    float deep = smoothstep(4.0,75.0,column);
    vec3 water = mix(vec3(0.13,0.62,0.80),vec3(0.06,0.42,0.61),deep);
    vec3 horizon = pow(max(far_water,vec3(0.0001)),vec3(1.0/2.2));
    vec3 display = underside_surface(world_pos,TIME,column,water,horizon,
        CAMERA_POSITION_WORLD,sky_sun,1.0,0.0);
    ALBEDO = pow(display,vec3(2.2));
    // The finite ceiling meets the same background as open water. Blend out
    // before its edge is visible even from a diagonal entry column.
    float to_rim = max(abs(world_pos.x), abs(world_pos.z));
    ALPHA = (1.0 - smoothstep(125.0,260.0,length(world_pos.xz-CAMERA_POSITION_WORLD.xz)))
        * (1.0 - smoothstep(308.0,421.0,to_rim));
}
