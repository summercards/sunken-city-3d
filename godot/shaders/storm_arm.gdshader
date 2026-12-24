shader_type spatial;
render_mode cull_disabled;
uniform float phase;
uniform float curl;
uniform float mirror;

// Almost vertical at the root. The tip wraps through an arc with a moving radius.
vec3 spine(float u) {
	float bend = 3.75 + 1.26*sin(phase)*curl;
	float h = max(0.,u-.54)*bend/.46;
	float r = 22.0/bend;
	return vec3(mirror * (4.6*sin(u*6.2+phase*.76)*u+r*(1.-cos(h))),
		48.*min(.54,u)+r*sin(h),3.5*u*sin(u*5.+phase*.61));
}
void vertex() {
	float u = UV.y;
	vec3 axis = normalize(spine(u+.001)-spine(u-.001));
	vec3 flank = normalize(cross(axis, vec3(0,0,1)));
	vec3 radial = flank*sin(UV.x*TAU) + cross(flank,axis)*cos(UV.x*TAU);
	NORMAL = radial;
	float radius = (3.4-.9*curl)*pow(max(.001,1.-u),.8);
	VERTEX = spine(u) + radial * radius;
}
void fragment() {
	float a = fract(UV.x+.5)-.5;
	float band = 1.-smoothstep(.14,.18,abs(a));
	float ring = length(vec2((abs(a)-.068)*13.,fract(UV.y*24.)-.5));
	float rim = smoothstep(.12,.24,ring)*(1.-smoothstep(.28,.39,ring));
	vec3 dorsal = vec3(.026,.033,.062);
	vec3 inner = vec3(.135,.065,.082);
	ALBEDO = mix(dorsal,inner,band) + rim*vec3(.32,.21,.16);
	ROUGHNESS = .31;
	SPECULAR = .65;
}
