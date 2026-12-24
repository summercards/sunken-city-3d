shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform float phase;
uniform bool lateral;
uniform bool glider;
uniform bool whale;
uniform float extension = 1.;
uniform float thrust = 1.;
uniform float presence = 1.;
uniform float skimming;
uniform float arch;
varying vec3 rest;
varying vec3 rest_normal;

void vertex() {
	rest = VERTEX;
	rest_normal = NORMAL;
	float u = max(0.0, 0.10 - VERTEX.x);
	float a = phase - u * 3.6;
	vec3 axis = lateral ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
	if (glider) {
		// Fold the flight fins only. Preserve the girth of the body and eyes.
		float span = .07 + .93*extension;
		if (abs(VERTEX.z) > .061) {
			float offset = abs(VERTEX.z)-.061;
			float sweep = .51*(1.-extension);
			VERTEX.x -= offset*sweep;
			VERTEX.z = sign(VERTEX.z)*(.061+offset*span);
			VERTEX.y *= span;
			NORMAL.z = (NORMAL.z + sign(VERTEX.z)*sweep*NORMAL.x)/span;
			NORMAL.y /= span;
		}
	}
	VERTEX += axis * thrust * (.25*u*u*sin(a));
	NORMAL.x += dot(NORMAL, axis) * thrust * .25*u*(2.*sin(a)-3.6*u*cos(a));
	if(glider) {
		float stroke = .22*skimming*sin(phase);
		VERTEX.y += stroke*u*u;
		NORMAL.x += NORMAL.y*2.*stroke*u;
	}
	if (whale) {
		// Bend the spine into the dive. The taper reaches the tail after the head.
		VERTEX.y -= arch*.49*VERTEX.x*VERTEX.x;
		NORMAL.x += arch*.98*VERTEX.x*NORMAL.y;
	}
	NORMAL = normalize(NORMAL);
}

// The skin detail stays attached to the undeformed surface as the whale dives.
float hash31(vec3 p) {
	p = fract(p * vec3(.1031,.1030,.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y)*p.z);
}
float mottling(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.-2.*f);
	vec2 pair = vec2(0.);
	for (int z = 0; z < 2; z++) {
		vec3 a = i + vec3(0.,0.,float(z));
		pair[z] = mix(mix(hash31(a),hash31(a+vec3(1.,0.,0.)),f.x),
			mix(hash31(a+vec3(0.,1.,0.)),hash31(a+vec3(1.,1.,0.)),f.x),f.y);
	}
	return mix(pair.x,pair.y,f.z);
}

void fragment() {
	if (presence < .999 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))))>presence) discard;
	vec3 skin = COLOR.rgb;
	float rough = .34;
	float spec = .38;
	if (whale) {
		float marbling = mottling(rest*23.)*.7 + mottling(rest*89.)*.3;
		float mantle = smoothstep(-.4,.4,rest_normal.y);
		float ridge = 264.*rest.x + 13.*marbling + 42.*rest.y;
		float folds = (1.-smoothstep(.18,.4,rest.x))*smoothstep(-.41,-.2,rest.x);
		skin *= (.78 + .44*marbling + .037*folds*sin(ridge));
		rough = .52 + .15*marbling - .128*mantle;
		// A shallow, irregular corrugation across the back. The head is smoother.
		vec3 long_axis = normalize((VIEW_MATRIX * MODEL_MATRIX)[0].xyz);
		NORMAL = normalize(NORMAL+long_axis*.025*folds*cos(ridge));
	} else if (glider) {
		float span = abs(rest.z);
		float wing = smoothstep(.08,.14,span);
		float ray = atan(rest.x-.23, max(span,.001))*48.;
		float ray_strength = smoothstep(.50,.95,sin(ray))*(1.-smoothstep(.3,1.45,fwidth(ray)));
		vec3 fin = mix(vec3(.036,.105,.146),vec3(.32,.56,.58),smoothstep(.12,.45,span));
		skin = mix(skin,fin*(.87+.37*ray_strength),wing);
		rough = mix(.24,.38,wing);
		spec = .47;
	}
	// Water shading owns absorption, refraction and foam. No painted waterline.
	ALBEDO = skin;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
