shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
instance uniform vec4 swim = vec4(0.0);

mat2 turn(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

void vertex() {
	float group = floor(UV.y * 8.0);
	float side = sign(VERTEX.x);
	if (group == 1.0) {
		// Rotate the shoulder, then pitch the foil around its long axis.
		// Distal sections follow the shoulder with a short elastic delay.
		vec3 pivot = vec3(0.275 * side, -0.04, 0.4);
		vec3 p = VERTEX - pivot;
		float reach = smoothstep(0.0, 1.0, abs(p.x));
		float u = fract(swim.x - reach*0.047);
		float lift = smoothstep(0.0,0.22,u);
		float push = smoothstep(0.22,0.43,u);
		float level = smoothstep(0.43,0.68,u);
		float flap = 0.76*lift - 1.47*push + 0.71*level;
		float twist = (0.35*lift - 0.81*push + 0.46*level) * reach;
		float sweep = 0.16*lift - 0.40*push + 0.24*level;
		p.yz = turn(twist)*p.yz;
		p.xy = turn(flap*side)*p.xy;
		p.xz = turn(sweep*side)*p.xz;
		NORMAL.yz = turn(twist)*NORMAL.yz;
		NORMAL.xy = turn(flap*side)*NORMAL.xy;
		NORMAL.xz = turn(sweep*side)*NORMAL.xz;
		VERTEX = pivot + p;
	} else if (group == 2.0) {
		float rudder = 0.14*sin(swim.y + side*0.65) + swim.z*0.22;
		vec2 hinge = vec2(0.15*side,-0.36);
		VERTEX.xz = hinge + turn(rudder)*(VERTEX.xz-hinge);
		NORMAL.xz = turn(rudder)*NORMAL.xz;
	} else if (group == 3.0) {
		float yaw = 0.077*sin(swim.y*0.53);
		VERTEX.xz = vec2(0.0,0.53) + turn(yaw)*(VERTEX.xz-vec2(0.0,0.53));
		NORMAL.xz = turn(yaw)*NORMAL.xz;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * .77 * mix(vec3(1.05,1.0,0.91),vec3(0.93,1.03,1.01),swim.w);
	ROUGHNESS = mix(0.43,0.67,step(0.10,UV.y));
}
