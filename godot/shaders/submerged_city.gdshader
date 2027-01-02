shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/uw_direct_sun.gdshaderinc"
#include "res://shaders/coastal_foliage.gdshaderinc"

// Keep identical water coordinates on façades, plants and the continuous floor.
// 0 architectural enamel, 1 foliage, 2 rippled sand.
uniform int echo_count = 0;
uniform int finish : hint_enum("Paint","Plant","Sand") = 0;
uniform sampler2D palette : source_color, repeat_disable, filter_nearest;
uniform float current_gain : hint_range(0.0, 1.0) = 0.65;
varying vec3 world_pos;
varying vec3 world_n;

void vertex() {
    if (finish == 1) {
        // Individual kelp blades in one GLB share their local seabed datum.
        float height = max(0.0, VERTEX.y);
        vec2 here = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
        float phase = dot(here,vec2(0.38,-0.16)) - elapsed * 0.82;
        float weight = height * smoothstep(0.0,1.8,height) * current_gain;
        VERTEX.xz += weight * vec2(0.108 * sin(phase + height * 0.42),
                                    0.046 * cos(phase * 1.3 - height * 0.31));
    }
    world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float grain(vec2 st) {
    vec3 p = fract(st.xyx * vec3(0.1031,0.1030,0.0973));
    p += dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}

float silt(vec2 st) {
    vec2 i = floor(st);
    vec2 t = fract(st);
    t = t*t*(3.0-2.0*t);
    return mix(mix(grain(i),grain(i+vec2(1.0,0.0)),t.x),
               mix(grain(i+vec2(0.0,1.0)),grain(i+vec2(1.0)),t.x),t.y);
}

void fragment() {
    vec3 n = normalize(world_n);
    float depth_m = max(0.0,water_level-world_pos.y);
    vec4 direct = uw_direct_sun(world_pos, depth_m);
    sun_filter = direct.rgb;
    AO = direct.a;
    float footprint = length(fwidth(world_pos));
    float close_detail = 1.0-smoothstep(0.025,0.21,footprint);
    vec2 q = region_sun_footprint(world_pos,region_refracted_sun());
    // Reflections and leaf backlighting follow daylight. Shop lights and
    // navigation pulses still work independently in unlit water.
    float daylight = sun_strength * smoothstep(0.01,0.20,sun_direction.y);
    vec2 plane = world_pos.xz + vec2(0.74,-0.59)*world_pos.y;
    // Broad tidal stains. Reuse the two existing fields, with elongated
    // run-off on walls and a tighter edge on submerged metal.
    vec2 wash = finish == 0 ? world_pos.xz + vec2(.22,-.16)*world_pos.y : plane;
    float bed = silt(wash*(finish == 0 ? 0.27 : 0.37));
    float patch = silt(finish == 0 ? wash*1.17 : plane*2.7);
    vec3 diffuse;
    float gloss = 0.0;
    EMISSION = vec3(0.0);
    if (finish == 2) {
        float phase = dot(world_pos.xz,vec2(2.36,7.94))
                      + 3.7*bed + 1.24*sin(world_pos.x*0.7);
        float ripple = sin(phase) + 0.32*sin(2.0*phase+0.41);
        float fleck = grain(floor(plane*91.0)) - 0.5;
        diffuse = mix(vec3(0.17,0.26,0.22),vec3(0.61,0.55,0.37),
                      0.24 + 0.59*bed);
        diffuse *= 0.93 + 0.13*patch + close_detail*(0.071*ripple + 0.14*fleck);
        vec3 slope = mat3(VIEW_MATRIX) * vec3(-0.038,0.0,-0.113);
        NORMAL = normalize(NORMAL + slope*cos(phase)*close_detail);
    } else {
        vec3 base = texture(palette,UV).rgb;
        float tone = dot(base,vec3(0.2126,0.7152,0.0722));
        diffuse = mix(vec3(tone),base,0.94);
        if (finish == 1) {
            // A little backlighting keeps slim leaves legible against the reefs.
            diffuse = coastal_foliage(diffuse, bed, 0.58);
            EMISSION = daylight * diffuse * vec3(0.035,0.095,0.08);
        } else {
            // Shared 8x8 PaletteUV, counted from the top left after glTF export.
            // Resolve the finish by swatch so blue paint stays matte in sunlight.
            int cell = int(floor(UV.y*8.0))*8 + int(floor(UV.x*8.0));
            bool pane = cell == 19 || cell == 23;
            float edge = 1.0-clamp(abs(dot(VIEW,NORMAL)),0.0,1.0);
            float fresnel = edge*edge*edge;
            if (pane) {
                // A warped reflection of the surface, with no screen texture
                // fetch or transparent sorting between adjacent window panes.
                vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
                float wave = sin(dot(q,vec2(0.74,0.53))-elapsed*0.54);
                float sky = smoothstep(-0.16,0.64,ray.y+0.04*wave);
                float glint = sin(dot(q,vec2(0.58,-0.29))+ray.y*7.2+wave*0.28);
                float stripe = smoothstep(0.72,1.0,glint)*(1.0-smoothstep(0.5,1.3,footprint));
                vec3 tint = cell == 23 ? vec3(0.022,0.105,0.19) : vec3(0.055,0.37,0.53);
                float bay = grain(floor(vec2((world_pos.x+world_pos.z)*.39,world_pos.y*.28)));
                diffuse = mix(diffuse,tint,0.72) * (.30+.48*bay);
                EMISSION = daylight * vec3(0.15,0.41,0.48)*(0.01+0.09*sky+0.10*stripe+0.18*fresnel);
                gloss = 1.0;
            } else if (cell == 59 || cell == 10) {
                vec3 metal = cell == 10 ? vec3(0.98,0.61,0.25) : vec3(0.55,0.72,0.77);
                diffuse = mix(diffuse,metal,0.22);
                EMISSION = daylight * metal*(0.015+0.065*fresnel);
                gloss = 0.79;
            } else if (cell == 11) {
                diffuse *= vec3(1.11,1.00,0.91)*(0.94+0.12*patch);
            } else if (cell == 37) {
                diffuse = mix(diffuse,vec3(0.052,0.28,0.185),0.31);
            } else if (cell == 48) {
                EMISSION = vec3(0.70,0.40,0.10);
            }
            float upward = smoothstep(0.27,0.91,n.y);
            float tide = .79*bed + .21*patch;
            float margin = smoothstep(.51,.59,tide+.10*upward);
            float mat = smoothstep(.61,.68,tide+.10*upward);
            float oxide = (cell == 59 || cell == 10) ? .83 : .12;
            vec3 stain = mix(vec3(.055,.205,.152),vec3(.39,.16,.079),oxide);
            float coverage = (.31*margin+.48*mat)*(pane ? .35 : 1.0);
            diffuse = mix(diffuse,stain*(.45+tone),coverage);
            diffuse *= (.69+.37*bed) * (.80+.20*smoothstep(-.62,.18,n.y));
            AO *= mix(.97,.64,coverage);
            gloss *= 1.0-.85*coverage;
        }
    }
    ALBEDO = diffuse;
    if (echo_count > 0) {
        float beat = mod(elapsed,3.0);
        float pulse = 1.0-smoothstep(.025,.22,abs(beat-.5));
        if (echo_count == 2) { pulse += 1.0-smoothstep(.025,.22,abs(beat-1.16)); }
        float rim = smoothstep(.41,.67,texture(palette,UV).g);
        EMISSION += vec3(.29,.93,.77)*rim*pulse;
    }
    ROUGHNESS = mix(0.77,0.39,gloss);
    SPECULAR = 0.32;
}

// Only direct sun carries the crest. The dive lamp, ambient fill and shadowed
// recesses remain independent, including on the covered return route.
void light() {
    float nl = max(dot(NORMAL,LIGHT),0.0);
    vec3 energy = LIGHT_COLOR * ATTENUATION / PI;
    if (LIGHT_IS_DIRECTIONAL) {
        energy *= sun_filter;
    }
    DIFFUSE_LIGHT += energy * nl;
    float exponent = mix(112.0,8.0,ROUGHNESS);
    float h = max(dot(NORMAL,normalize(LIGHT+VIEW)),0.0);
    SPECULAR_LIGHT += energy * (0.011*(exponent+2.0)*pow(h,exponent)*nl);
}
