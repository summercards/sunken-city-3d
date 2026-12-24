shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
varying float roll;
void vertex(){
	float u = max(0.,.12-VERTEX.x);
	float a = INSTANCE_CUSTOM.x - 5.4*u;
	float amp = .13+.24*INSTANCE_CUSTOM.y;
	VERTEX.z += amp*u*u*sin(a);
	NORMAL.x += amp*u*(2.*sin(a)-5.4*u*cos(a))*NORMAL.z;
	NORMAL = normalize(NORMAL);
	roll = INSTANCE_CUSTOM.z;
}
void fragment(){
	// A bank exposes the silver flank to the actual scene lights.
	float silver = smoothstep(.12,.82,COLOR.g);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(.38,.22,silver*roll);
	METALLIC = .20*silver;
	SPECULAR = .42;
}
