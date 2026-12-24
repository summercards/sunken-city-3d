shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform float age;
uniform bool blow;
uniform bool tail_trail;

void vertex(){
	float seed = float(INSTANCE_ID);
	float a = seed * 2.4;
	float k = fract(sin(seed * 7.13)*623.63);
	float u = fract(age + k);
	float spread = u * (.4 + .58 * fract(seed*.374));
	vec3 p = vec3(cos(a)*spread, 4.*u*(1.-u)*(.38+.62*k), sin(a)*spread);
	if (tail_trail) {
		p.x = p.x*.38 - u*1.72;
		p.y *= .68;
		p.z *= .67;
	}
	if (blow) {
		p.y = u*(.72+.28*k);
		p.x -= .44*u*u;
		p.xz *= .49;
	}
	float size = blow ? .043 + u*.081 : .094*(1.-u*.7);
	VERTEX = p + (inverse(MODELVIEW_MATRIX) * vec4(VERTEX.xy*size,0.,0.)).xyz * length(MODEL_MATRIX[0].xyz);
	COLOR.a = (1.-u)*(blow ? .34 : .93);
}
void fragment(){
	ALBEDO = vec3(.84,.94,1.);
	ROUGHNESS = 1.;
	ALPHA = COLOR.a * (1.-smoothstep(.1,.5,length(UV-.5)));
}
