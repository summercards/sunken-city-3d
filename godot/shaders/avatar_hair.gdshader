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

// Head-space height above which a hatted character stops drawing hair.
//
// The retired procedural cap flattened its crown and dropped its buns and
// braids whenever a hat was worn. Imported meshes cannot do that without
// editing vertices, so this clips instead. One height is enough and a radius
// only makes it worse: the hair is bulkier than the hat, so anything left at
// brim height but outside the brim's radius reads as the brim being swallowed.
// Cutting everything above the brim's lower edge gives the retired cap's
// silhouette back.
//
// The threshold defaults far above the head, which makes the test vacuous when
// no hat is worn rather than branching in the shader.
uniform float clip_floor_y = 1000.0;

// Only the Y row of the fitted seat is needed: the hair is seated by an axis
// scale plus a translation, so the head-space height of a vertex is one dot
// product. Passing a row instead of a matrix avoids relying on how the engine
// converts a Transform3D into a shader matrix.
uniform vec3 seat_row_y = vec3(0.0, 1.0, 0.0);
uniform float seat_origin_y = 0.0;

varying float head_y;

void vertex() {
	// The displacement is in model space and rides in the spare UV channels, so
	// it is applied before the node transform seats and stretches the style.
	VERTEX += vec3(UV.x, UV.y, UV2.x) * conform_strength;
	// `basis * v` is `basis.x * v.x + basis.y * v.y + basis.z * v.z`, so the
	// head-space height is the Y component of those three columns plus origin.
	head_y = dot(seat_row_y, VERTEX) + seat_origin_y;
}

void fragment() {
	if (head_y > clip_floor_y) {
		discard;
	}
	ALBEDO = base_color.rgb * COLOR.rgb;
	ROUGHNESS = roughness;
	RIM = 0.16;
	RIM_TINT = 0.40;
}
