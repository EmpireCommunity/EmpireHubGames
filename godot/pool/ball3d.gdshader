shader_type spatial;
// One pool ball on a sphere: the same colours, stripe and number as ball.gdshader, read from the point of the mesh.
// The mesh is turned by the table (pool/table3d.gd), so rolling needs no uniform here.

const vec3 WHITE = vec3(0.984, 0.973, 0.949);

uniform vec3 colour : source_color;
uniform bool striped;
uniform int number; // 0 is the cue ball
uniform sampler2D numbers : filter_linear;

varying vec3 local;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	local = vec3(VERTEX.x, -VERTEX.y, VERTEX.z);
}

void fragment() {
	vec3 at = normalize(local);
	vec3 base = colour;
	if (striped && abs(at.y) > 0.62) {
		base = to_linear(WHITE);
	}
	if (number == 0) {
		vec3 pole = abs(at);
		base = to_linear(max(pole.x, max(pole.y, pole.z)) > 0.975 ? vec3(0.72, 0.13, 0.18) : WHITE);
	} else if (abs(at.z) > 0.83) {
		base = to_linear(WHITE);
		vec2 face = vec2(at.z > 0.0 ? at.x : -at.x, at.y) / 0.56;
		if (abs(face.x) < 0.98 && abs(face.y) < 0.98) {
			vec2 cell = vec2(float(number % 4), float(number / 4));
			float ink = texture(numbers, (cell + face * 0.5 + 0.5) / 4.0).a;
			base = mix(base, to_linear(vec3(0.09, 0.075, 0.12)), ink);
		}
	}
	ALBEDO = base;
	ROUGHNESS = 0.22;
	SPECULAR = 0.55;
	// A little of its own colour, or the shaded side turns muddy without a sky to reflect.
	EMISSION = base * 0.08;
}
