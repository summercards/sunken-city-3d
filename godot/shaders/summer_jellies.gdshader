shader_type spatial;
// The ocean reads opaque depth. Its own refraction and absorption carry the
// glow under the ripples, including the portions that cross the surface.
render_mode unshaded, cull_disabled, depth_draw_opaque;
varying vec3 tint;
varying float beat;
varying float reply;
varying vec2 radial;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	beat = INSTANCE_CUSTOM.y;
	reply = INSTANCE_CUSTOM.z;
	float hue = INSTANCE_CUSTOM.w;
	tint = hue < .5 ? vec3(.055,.89,1.) : hue < 1.5 ? vec3(.39,.24,1.) :
			hue < 2.5 ? vec3(.05,1.,.60) : vec3(1.,.28,.54);
	radial = VERTEX.xz;
	float skirt = min(1.,UV.y);
	float reach = max(0.,UV.y-1.1);
	VERTEX.xz *= 1. - .21*beat*skirt;
	VERTEX.y *= 1. + .1*beat;
	VERTEX.xz += reach*vec2(.24*sin(phase*.75 - 3.*reach + radial.y),.38+.22*cos(phase*.77 - 3.5*reach));
}

void fragment() {
	vec3 pearl = mix(tint,vec3(.84,1.,1.),.64);
	vec3 radiance;
	if (UV.y <= 1.01) {
		float r = UV.y;
		float phi = UV.x * TAU;
		float rim = pow(1.-abs(dot(NORMAL,VIEW)),2.);
		float veins = pow(.5+.5*cos(12.*phi+.38*sin(10.*r)),18.) * smoothstep(.24,.55,r);
		float edge = smoothstep(.89,.985,r);
		// Four horseshoe markings on a moon jelly's bell.
		vec2 p = abs(radial);
		vec2 petal = vec2(max(p.x,p.y)-.249,min(p.x,p.y));
		float rings = (1.-smoothstep(.013,.037,abs(length(petal)-.111))) * smoothstep(-.12,-.07,petal.x);
		float dots = (1.-smoothstep(.017,.048,abs(r-.812))) * pow(.5+.5*cos(phi*24.),6.);
		radiance = tint*(.33+.21*sin(r*7.7)+.41*rim+.18*veins);
		radiance += pearl*(.24*rim+.36*veins+.66*edge+.74*rings+.89*dots);
	} else {
		float t = UV.y-1.1;
		radiance = mix(tint,pearl,UV.x*.5)*(.72+.26*sin(t*22.-4.*beat))*(1.-.44*t);
	}
	ALBEDO = radiance*(.95+.6*beat+1.85*reply)+pearl*reply*.21;
}
