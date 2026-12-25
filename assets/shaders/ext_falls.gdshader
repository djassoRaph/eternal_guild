// ext_falls.gdshader: the waterfall at the river's north end (Town v2): the stream's teal with white streaks running down
// the sheet (UV.y 0 at the lip, 1 at the pool) and foam where it lands. exterior_look.gd puts it on terrain_falls.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec3 deep : source_color = vec3(0.165, 0.255, 0.325);
uniform vec3 streak : source_color = vec3(0.62, 0.74, 0.80);
uniform vec3 foam : source_color = vec3(0.86, 0.92, 0.95);

// whole-number hash (Town v2): the sin() one broke into hard squares away from the middle of the map
float hash(vec2 p) {
	ivec2 i = ivec2(floor(p * 16.0 + 0.5));
	uint n = uint(i.x) * 1597334677u ^ uint(i.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float(n ^ (n >> 16u)) / 4294967295.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float run = UV.y * 3.0 - TIME * 1.6;
	float n1 = noise(vec2(UV.x * 22.0, run));
	float n2 = noise(vec2(UV.x * 48.0, run * 1.7 + 5.0));
	float s = smoothstep(0.42, 0.85, n1 * 0.65 + n2 * 0.35);
	vec3 c = mix(deep, streak, s * smoothstep(0.02, 0.2, UV.y));
	float splash = smoothstep(0.78, 1.0, UV.y + (noise(vec2(UV.x * 16.0, TIME * 2.0)) - 0.5) * 0.22);
	c = mix(c, foam, max(splash, smoothstep(0.75, 0.95, n2) * 0.5));
	ALBEDO = c;
	ROUGHNESS = 0.35;
	SPECULAR = 0.5;
}
