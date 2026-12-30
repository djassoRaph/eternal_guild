// fountain_water.gdshader: the town fountain's water (E21 v2, 2026-12-30), in the drawing's own pixels (GRID to the metre).
// A pool: slate-teal in three tones, rings running out from where the streams land, a little white where they hit, a few
// glints. A fall (kind 1): light streaks running down the stream, UV.y the metres fallen. fountain_water.gd puts it on.
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform int kind = 0;
uniform vec2 drop_a = vec2(99.0);
uniform vec2 drop_b = vec2(99.0);
uniform float reach = 1.0;             // how far the rings run
uniform vec4 rim = vec4(0.0);           // the stone round the water: x > 0 a round basin's radius, or yz half a trough's length and width
uniform vec2 middle = vec2(0.0);
uniform float post = 0.0;              // half the pillar's foot standing in it
uniform vec3 deep : source_color = vec3(0.075, 0.155, 0.235);
uniform vec3 body : source_color = vec3(0.135, 0.275, 0.325);
uniform vec3 light : source_color = vec3(0.360, 0.560, 0.610);
uniform vec3 white : source_color = vec3(0.850, 0.940, 0.960);
const float GRID = 40.0;

varying vec3 at;

float hash(ivec2 i) {                  // whole-number hash, as the river's
	uint n = uint(i.x) * 1597334677u ^ uint(i.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	return float(n ^ (n >> 16u)) / 4294967295.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	ivec2 k = ivec2(i);
	return mix(mix(hash(k), hash(k + ivec2(1, 0)), f.x), mix(hash(k + ivec2(0, 1)), hash(k + ivec2(1, 1)), f.x), f.y);
}

// 1 on a ring, 0 between them, broken up and thinning out as they run
float ring(vec2 p, vec2 from, float t) {
	float d = distance(p, from);
	float k = fract(d / 0.30 - t * 0.55);
	float keep = step(d / reach, 0.35 + 0.75 * noise(p * 5.0 + floor(t * 1.5) * 3.7));
	return step(k, 0.11) * keep * step(0.10, d) * step(d, reach);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 c;
	if (kind == 1) {
		vec2 q = vec2(floor(UV.x * 5.0), floor((UV.y - TIME * 1.7) * GRID * 0.5));
		float h = hash(ivec2(q)) * 0.5 + hash(ivec2(int(q.x), int(floor(q.y / 4.0)))) * 0.5;
		c = h > 0.66 ? white : (h > 0.30 ? mix(light, white, 0.45) : light);
	} else {
		vec2 p = (floor(at.xz * GRID) + 0.5) / GRID;
		float t = floor(TIME * 10.0) / 10.0;           // ten pictures a second: it moves like a drawing
		float n = noise(p * vec2(1.6, 2.2) + vec2(t * 0.05, -t * 0.04)) * 0.7 + noise(p * 4.3 - vec2(t * 0.09, 0.0)) * 0.3;
		c = n > 0.60 ? mix(body, light, 0.18) : (n > 0.40 ? body : mix(deep, body, 0.35));
		c = mix(c, light, max(ring(p, drop_a, t), ring(p, drop_b, t)) * 0.75);
		ivec2 cell = ivec2(floor(at.xz * GRID));
		float tw = hash(cell / ivec2(2, 1) + ivec2(0, int(floor(t * 1.2 + hash(cell / 6) * 5.0)) * 131));
		c = tw > 0.9965 ? white : c;                   // glints
		float lap = 0.030 + 0.012 * sin(t * 1.7 + (p.x + p.y) * 5.0);      // a light line where it laps at the stone
		vec2 m = abs(p - middle);
		float in_from = rim.x > 0.0 ? rim.x - length(p - middle) : min(rim.y - m.x, rim.z - m.y);
		if (post > 0.0) in_from = min(in_from, max(m.x, m.y) - post);
		c = in_from < lap ? mix(c, light, 0.80) : c;
		float near = min(distance(p, drop_a), distance(p, drop_b));
		c = near < 0.055 + 0.055 * hash(cell + ivec2(int(t * 10.0) * 17, 5)) ? white : c;      // where it lands
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
