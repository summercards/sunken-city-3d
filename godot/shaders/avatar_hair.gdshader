shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Hair tint from the catalogue colour. Vertex colours multiply in, matching the
// StandardMaterial3D this replaces, so every existing colour option keeps
// working through the same `base_color` parameter name the rest of the avatar
// shaders use.
uniform vec4 base_color : source_color = vec4(1.0);
uniform float roughness = 0.84;

// Per-vertex conform displacement, solved offline by avatar_hair_conform.gd and
// carried in the two UV channels so the source vertex positions stay identical
// to the exported GLB. UV = (dx, dy), UV2.x = dz. Setting this to 0 restores the
// fitted seat exactly.
uniform float conform_strength = 1.0;

void vertex() {
	// The displacement is in model space and rides in the spare UV channels, so
	// it is applied before the node transform seats and stretches the style.
	VERTEX += vec3(UV.x, UV.y, UV2.x) * conform_strength;
}

void fragment() {
	ALBEDO = base_color.rgb * COLOR.rgb;
	ROUGHNESS = roughness;
	RIM = 0.16;
	RIM_TINT = 0.40;
}
