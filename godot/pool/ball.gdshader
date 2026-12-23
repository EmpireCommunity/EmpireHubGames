shader_type canvas_item;
// One pool ball as a lit sphere with its contact shadow, on a quad REACH radii wide on each side. No images: the
// colours come from where the point falls on the turned sphere, the number from the atlas of pool/numbers.gd.

const float REACH = 1.6;
const vec3 SUN = vec3(-0.42, -0.55, 0.72); // from the top left, towards the viewer
const vec3 WHITE = vec3(0.984, 0.973, 0.949);

uniform mat3 turn; // takes a direction of the screen to one of the ball
uniform vec3 colour : source_color;
uniform bool striped;
uniform int number; // 0 is the cue ball
uniform sampler2D numbers : filter_linear;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * REACH;
	float d = length(p);
	float soft = fwidth(d) * 1.2;
	float body = 1.0 - smoothstep(1.0 - soft, 1.0, d);

	// Contact shadow: dark under the ball, soft further out, pushed away from the light.
	float cast = 1.0 - smoothstep(0.55, 1.4, length((p - vec2(0.24, 0.36)) * vec2(1.0, 1.08)));
	float shadow = 0.5 * cast;

	vec3 n = vec3(p, sqrt(max(0.0, 1.0 - d * d)));
	vec3 at = turn * n;
	vec3 base = colour;
	if (striped && abs(at.y) > 0.62) {
		base = WHITE;
	}
	if (number == 0) {
		// Red dots on the six poles, so that rolling and spin can be seen.
		vec3 pole = abs(at);
		base = max(pole.x, max(pole.y, pole.z)) > 0.975 ? vec3(0.72, 0.13, 0.18) : WHITE;
	} else if (abs(at.z) > 0.83) {
		base = WHITE;
		vec2 face = vec2(at.z > 0.0 ? at.x : -at.x, at.y) / 0.56;
		if (abs(face.x) < 0.98 && abs(face.y) < 0.98) {
			vec2 cell = vec2(float(number % 4), float(number / 4));
			float ink = texture(numbers, (cell + face * 0.5 + 0.5) / 4.0).a;
			base = mix(base, vec3(0.09, 0.075, 0.12), ink);
		}
	}

	vec3 light = normalize(SUN);
	float lit = max(dot(n, light), 0.0);
	vec3 shaded = base * (0.46 + 0.76 * lit);
	shaded += base * 0.14 * pow(1.0 - n.z, 2.0) * max(n.y, 0.0); // the cloth lights the lower rim a little
	shaded += vec3(1.0) * pow(max(dot(reflect(-light, n), vec3(0.0, 0.0, 1.0)), 0.0), 38.0) * 0.75;

	float alpha = body + shadow * (1.0 - body);
	COLOR = vec4(shaded * body / max(alpha, 0.001), alpha * COLOR.a);
}
