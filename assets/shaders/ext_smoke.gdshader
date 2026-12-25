// ext_smoke.gdshader: a chimney's smoke on one card that always faces the camera (town_dressing.gd): puffs that rise, widen,
// lean with the wind and thin out. `lit` is the light it is seen in (exterior_look.gd, by the time of day).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 lit = vec3(0.75, 0.78, 0.82);
uniform float strength : hint_range(0.0, 1.0) = 0.42;

varying float own;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	own = hash(MODEL_MATRIX[3].xz);
	// turned about its upright axis toward the camera
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(cross(side, vec3(0.0, 1.0, 0.0)), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float h = 1.0 - UV.y;                                             // 0 at the chimney, 1 at the top
	float t = TIME * 0.22 + own * 40.0;
	float lean = 0.10 * h * h + 0.07 * h * sin(h * 5.0 - t * 2.2 + own * 6.0);
	float x = (UV.x - 0.36 - lean) / mix(0.085, 0.34, pow(h, 0.75));
	float body = 1.0 - smoothstep(0.10, 1.0, abs(x));
	float puffs = noise(vec2(x * 1.1 + own * 9.0, h * 5.0 - t * 2.6)) * 0.65 + noise(vec2(x * 2.3, h * 11.0 - t * 4.4) + 7.0) * 0.35;
	float a = body * smoothstep(0.18, 0.85, puffs + 0.25 * (1.0 - h)) * smoothstep(0.0, 0.05, h) * pow(1.0 - h, 1.2);
	ALBEDO = lit * mix(0.86, 1.08, puffs);
	ALPHA = a * strength;
}
