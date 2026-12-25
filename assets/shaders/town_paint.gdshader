// town_paint.gdshader: the town's painted pieces (assets/environment/custom/town_kit, tools/exterior/build_town_pieces.py;
// toward "Town 2", 2026-12-24): the colour is in the mesh, each copy a little warmer, cooler, lighter or darker by where it
// stands, a soft wrapped light with a cool shadow side, and `sway`: leaves and reeds lean in a slow wind, more the higher
// they are. exterior_look.gd puts it on the materials T_Leaf (sways), T_Paint and T_Stone.
shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_back;

uniform float sway : hint_range(0.0, 1.0) = 0.0;
uniform float vary : hint_range(0.0, 1.0) = 0.16;
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 own;
varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(floor(p * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	own = vec3(hash(at.xz), hash(at.xz + 17.0), hash(at.xz + 41.0)) - 0.5;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway > 0.0) {
		float lift = max(VERTEX.y, 0.0);
		float t = TIME * 0.9 + at.x * 0.21 + at.z * 0.17;
		float gust = 0.6 + 0.4 * sin(TIME * 0.23 + at.x * 0.03);
		vec2 push = vec2(sin(t) + 0.4 * sin(t * 2.3 + VERTEX.y), 0.5 * cos(t * 0.8 + VERTEX.x));
		VERTEX.xz += push * gust * sway * 0.012 * lift;
	}
}

void fragment() {
	vec3 c = COLOR.rgb * tint;
	c *= 1.0 + own.x * vary * 1.6;
	c *= mix(vec3(1.0), vec3(1.0 + own.y * 0.5, 1.0, 1.0 - own.y * 0.5), vary);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float wrap = LIGHT_IS_DIRECTIONAL ? clamp(d * 0.72 + 0.28, 0.0, 1.0) : clamp(d * 0.6 + 0.4, 0.0, 1.0);
	DIFFUSE_LIGHT += wrap * wrap * (1.6 - 0.6 * wrap) * ATTENUATION * LIGHT_COLOR / PI;
}
