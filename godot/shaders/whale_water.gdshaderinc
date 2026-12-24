// xy = centre in world metres, zw = horizontal half length. Both water schemes
// share these instance inputs. They are zero outside an active encounter.
instance uniform vec4 whale_track_a = vec4(0.);
instance uniform vec4 whale_track_b = vec4(0.);

float near_whale(vec2 p, vec4 track) {
	float l2 = dot(track.zw,track.zw);
	if (l2 < .01) return 0.;
	vec2 d = p - track.xy;
	float t = clamp(dot(d,track.zw)/l2,-1.,1.);
	return 1. - smoothstep(2.5,3.7,length(d-track.zw*t));
}

// Resolve only the submerged surface. At low angles the point where the ray
// enters the water can lie several metres in front of the actual body.
// x: extra optical path in metres. y: screen mip for loss of fine detail.
vec2 whale_column(vec3 hit, float depth, float path) {
	if (depth <= .0 || path <= .0 || (whale_track_a.zw == vec2(0.) && whale_track_b.zw == vec2(0.))) return vec2(0.);
	float mask = max(near_whale(hit.xz,whale_track_a),near_whale(hit.xz,whale_track_b));
	float submerged = mask * smoothstep(.0,.28,depth);
	float oblique = clamp(path-depth,0.,depth*2.8);
	float extra = submerged*(.8*depth + .78*oblique);
	return vec2(extra,submerged*min(3.6,1.55*log2(1.+depth+.55*oblique)));
}
