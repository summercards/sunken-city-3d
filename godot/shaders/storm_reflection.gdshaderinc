#include "res://shaders/storm_sky.gdshaderinc"

// Only trace the short segment near the boat. The screen and depth copies
// contain opaque surfaces, never the transparent wave that owns this pixel.
vec4 vessel_return(vec3 point, vec3 ray, mat4 view, mat4 projection, mat4 inverse_projection) {
	vec2 offset = u_boat.xy - point.xz;
	float along = dot(offset,ray.xz) / max(0.01,dot(ray.xz,ray.xz));
	float miss = length(offset-ray.xz*max(0.0,along));
	if (boat_hull_count < 3 || miss > 6.0 || along < -5.0 || along > 19.0) return vec4(0.0);
	vec3 start = (view*vec4(point,1.0)).xyz;
	vec3 dir = mat3(view)*ray;
	float entry = max(0.12,along-5.6);
	float step_m = max(0.04,(min(16.0,along+5.6)-entry)/20.0);
	for (int i=0;i<21;i++) {
		float travel = entry + float(i)*step_m;
		vec3 p = start + dir*travel;
		vec4 clip = projection*vec4(p,1.0);
		if (clip.w < 0.1) break;
		vec2 uv = clip.xy/clip.w*0.5+0.5;
		vec2 edge = min(uv,1.0-uv);
		float margin = min(edge.x,edge.y);
		if (margin < 0.0) break;
		float z = textureLod(depth_tex,uv,0.0).r;
		float delta = view_position(uv,z,inverse_projection).z - p.z;
		if (delta >= -0.06 && delta < 0.84) {
			float fade = smoothstep(0.0,0.06,margin)*(1.0-smoothstep(0.52,0.84,delta));
			fade *= (1.0-smoothstep(10.0,16.0,travel)) * (1.0-smoothstep(4.8,6.0,miss));
			return vec4(textureLod(screen_tex,uv,1.3+travel*0.09).rgb,fade);
		}
	}
	return vec4(0.0);
}

vec3 storm_reflection(vec3 body, vec3 point, vec3 normal_ws, vec3 eye, float foam,
		mat4 view, mat4 projection, mat4 inverse_projection) {
	vec4 squall = sea_spectrum[8];
	vec3 ray = reflect(-eye,normal_ws);
	float fresnel = pow(1.0-clamp(dot(eye,normal_ws),0.0,1.0),5.0);
	float amount = squall.x * (1.0-smoothstep(0.0,0.65,foam)) * (0.11+0.71*fresnel);
	amount *= smoothstep(-0.04,0.15,ray.y);
	if (amount < 0.001) return body;
	vec3 sky = mix(vec3(0.037,0.082,0.148),vec3(0.004,0.012,0.033),smoothstep(0.0,0.68,ray.y));
	if (squall.z>0.0 && ray.y<0.64) {
		sky += distant_lightning(ray,squall.w,vec2(0.0))*squall.z;
	}
	vec4 local = vessel_return(point,ray,view,projection,inverse_projection);
	vec3 reflected = mix(sky,min(local.rgb,vec3(1.8)),local.a);
	return mix(body,reflected,amount);
}
