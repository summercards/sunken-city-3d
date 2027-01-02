#include "res://shaders/sunroom_underwater_color.gdshaderinc"

uniform float caustic_gain : hint_range(0.0, 2.0) = .64;
uniform float elapsed = 0.0;
uniform float observer_beam = 1.0;
varying vec3 sun_filter;

// RGB corrects the camera-level sun at the actual surface depth. Alpha is
// ambient occlusion. Only the directional term in light() takes this filter.
vec4 uw_direct_sun(vec3 point, float depth) {
 // Back-project to the same waterline and refracted sun as the shafts.
 vec3 toward_sun = region_refracted_sun();
 vec2 p = region_sun_footprint(point, toward_sun) * 1.68;
 vec2 warp = vec2(sin(p.y * 1.12 - elapsed * 0.50), cos(p.x * 0.77 + elapsed * 0.44));
 p += warp * 0.71;
 float a = cos(dot(p, vec2(1.0, 0.39)) + elapsed * 0.32);
 float b = cos(dot(p, vec2(-0.44, 1.25)) - elapsed * 0.27);
 float c = cos(dot(p, vec2(0.56, 1.64)) + elapsed * 0.17);
 float ridge = abs(a + b + c * 0.65 - 0.38);
 float pixel_span = length(dFdx(p)) + length(dFdy(p));
 float detail = 1.0 - smoothstep(0.20, 0.85, pixel_span);
 float ink = 1.0 - smoothstep(0.058, 0.32, ridge);
 // Wave groups cast broad, moving pools over the finer caustic lines.
 float swell = sin(p.x * .22 + .12 * elapsed + .63*b)
             + .78 * sin(p.y * .29 - p.x*.12 - .17 * elapsed + .36*a);
 float pool = smoothstep(-.93, 1.30, swell);
 float column = depth / toward_sun.y;
 float shallow = 1.0 - smoothstep(44., 72., depth);
 float transmission = exp(-column*.023) * shallow;
 float ambient_cut = (1.0 - smoothstep(5.,72.,depth)) * sun_strength * smoothstep(.01,.2,sun_direction.y);
 float ambient = 1.0 - .58 * ambient_cut;
 float base = mix(.82, .33, smoothstep(5.,120.,depth));
 float focus = .29 + 1.27*pool + caustic_gain*ink*detail;
 // Warm shallow crests gradually lose red through the water column.
 vec3 spectrum = mix(vec3(.63,.93,1.12),vec3(1.12,1.,.88),transmission);
 vec3 transmission_filter = (vec3(base) + spectrum*4.4*focus*transmission) / max(observer_beam,.01);
 return vec4(transmission_filter, ambient);
}
