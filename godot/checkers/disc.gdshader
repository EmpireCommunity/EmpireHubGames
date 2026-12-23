shader_type canvas_item;
// A checkers disc with height, lit from the top left, or its shadow. UV is in radii from the centre of the top face.
// The vertex colour is the face colour; an alpha below 1 asks for the shadow instead, at that strength.

const float HIGH = 0.3; // thickness in radii, as in piece.gd
const vec3 SUN = vec3(-0.42, -0.55, 0.72); // from the top left, towards the viewer

void fragment() {
	vec4 face = COLOR;
	float d = length(UV);
	if (face.a < 0.99) {
		COLOR = vec4(face.rgb, face.a * (1.0 - smoothstep(0.62, 1.3, d)));
	} else {
		float soft = fwidth(UV.x) * 1.2;
		// The silhouette is the top face swept down by the thickness.
		float whole = length(UV - vec2(0.0, clamp(UV.y, 0.0, HIGH)));
		float body = 1.0 - smoothstep(1.0 - soft, 1.0, whole);
		float top = 1.0 - smoothstep(1.0 - soft, 1.0, d);

		vec3 side = face.rgb * mix(0.74, 0.38, smoothstep(-0.9, 0.9, UV.x));
		side *= 1.0 - 0.45 * smoothstep(0.86, 1.0, whole); // the edge that separates a stack

		// The top is flat, with a rounded rim and one raised ring: only their slopes change the light.
		float slope = smoothstep(0.82, 1.0, d) * 0.9;
		float ring = (d - 0.6) / 0.1;
		if (abs(ring) < 1.0) {
			slope = ring * (1.0 - ring * ring) * 1.6;
		}
		vec3 n = normalize(vec3(UV / max(d, 0.001) * slope, 1.0));
		vec3 light = normalize(SUN);
		vec3 over = face.rgb * (1.0 + 0.62 * (dot(n, light) - light.z));
		over += vec3(0.5) * pow(max(dot(n, normalize(light + vec3(0.0, 0.0, 1.0))), 0.0), 40.0) * step(0.9, d);

		COLOR = vec4(mix(side, over, top), body);
	}
}
