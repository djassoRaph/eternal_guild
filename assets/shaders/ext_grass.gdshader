// ext_grass.gdshader: the exterior's ground in world space (the exterior look; brainstorm 2026-11-03 #29, Raphael's
// Octopath reference): muted, patchy grass with darker hollows, dry tufts and a few wild flowers, and bare earth and
// stone on the steep banks. exterior_look.gd puts it on the terrain mesh.
// 2026-12-24, toward "Town 2": olive, soft and brushed rather than bright; and with `masks` on, the ground's vertex colours
// say where the earth is worn bare (r: doors, yards, the stair), wet and stony (g: the river's banks) and a forest's floor
// (b): town_v2_plan.ground_masks(). Off (the hall's yard, whose mesh has no colours), it is all grass.
shader_type spatial;
render_mode diffuse_burley;

uniform vec3 grass_a : source_color = vec3(0.365, 0.385, 0.205);
uniform vec3 grass_b : source_color = vec3(0.255, 0.300, 0.165);
uniform vec3 grass_dry : source_color = vec3(0.475, 0.425, 0.255);
uniform vec3 bank : source_color = vec3(0.33, 0.29, 0.25);
uniform vec3 bank_dark : source_color = vec3(0.22, 0.2, 0.18);
uniform vec3 flower_a : source_color = vec3(0.85, 0.8, 0.55);
uniform vec3 flower_b : source_color = vec3(0.6, 0.5, 0.75);
uniform float flower_density = 0.035;
uniform float masks : hint_range(0.0, 1.0) = 0.0;
uniform vec3 earth_light : source_color = vec3(0.475, 0.375, 0.270);
uniform vec3 earth_dark : source_color = vec3(0.335, 0.250, 0.180);
uniform vec3 mud : source_color = vec3(0.270, 0.235, 0.185);
uniform vec3 pebble : source_color = vec3(0.500, 0.480, 0.440);
uniform vec3 floor_a : source_color = vec3(0.205, 0.225, 0.130);
uniform vec3 floor_b : source_color = vec3(0.255, 0.200, 0.135);

varying vec3 world_pos;
varying vec3 world_nrm;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);   // right under non-uniform scale too
}

void fragment() {
	vec3 n = normalize(world_nrm);
	vec2 p = world_pos.xz;
	vec2 warp = vec2(noise(p * 0.35), noise(p * 0.35 + 31.0)) * 3.0;
	float patch = fbm(p * 0.07 + warp * 0.05);
	vec3 g = mix(grass_b, grass_a, smoothstep(0.36, 0.64, patch));
	g = mix(g, grass_dry, smoothstep(0.58, 0.78, fbm(p * 0.045 + 17.0)) * 0.65);
	float brush = fbm(vec2(dot(p, vec2(0.8, 0.6)) * 0.8, dot(p, vec2(-0.6, 0.8)) * 1.5) + warp * 0.35);   // strokes that all lie one way
	g *= mix(0.88, 1.10, smoothstep(0.25, 0.75, brush));
	g *= mix(0.90, 1.0, smoothstep(-3.5, -1.0, world_pos.y));        // a little darker down in the valley
	// a few wild flowers, one per cell at most
	vec2 cell = floor(p * 2.5);
	vec2 fp = fract(p * 2.5) - vec2(hash(cell), hash(cell + 3.1));
	float flower = step(hash(cell + 7.7), flower_density) * (1.0 - smoothstep(0.03, 0.06, length(fp)));
	g = mix(g, mix(flower_a, flower_b, step(0.5, hash(cell + 1.3))), flower);
	if (masks > 0.0) {
		vec3 m = COLOR.rgb * masks;
		float ragged = (fbm(p * 0.9 + 5.0) - 0.5) * 0.9 + (noise(p * 4.5) - 0.5) * 0.22;
		float woods = smoothstep(0.25, 0.75, m.b + ragged * 0.7);
		g = mix(g, mix(floor_a, floor_b, smoothstep(0.35, 0.65, fbm(p * 0.5 + 40.0))) * mix(0.82, 1.12, brush), woods * 0.85);
		float worn = smoothstep(0.38, 0.72, m.r + ragged);
		vec3 earth = mix(earth_dark, earth_light, smoothstep(0.3, 0.7, fbm(p * 0.8 + 3.0))) * mix(0.88, 1.08, noise(p * 6.0));
		g = mix(g, earth, worn * 0.92);
		float wet = smoothstep(0.30, 0.70, m.g + ragged * 0.6);
		vec2 pc = floor(p * 4.0);
		vec2 pf = fract(p * 4.0) - 0.22 - 0.56 * vec2(hash(pc + 0.5), hash(pc + 9.5));
		float r = mix(0.10, 0.24, hash(pc + 4.4));
		float stone = step(hash(pc + 2.2), 0.42) * (1.0 - smoothstep(r * 0.75, r, length(pf)));
		vec3 bed = mix(mud * mix(0.8, 1.1, brush), pebble * mix(0.66, 1.08, hash(pc + 6.6)), stone);
		g = mix(g, bed, wet);
	}
	// steep banks: bare earth and stone in layers
	float steep = 1.0 - smoothstep(0.55, 0.8, n.y);
	vec3 b = mix(bank_dark, bank, fbm(vec2((world_pos.x + world_pos.z) * 0.7, world_pos.y * 4.0)));
	ALBEDO = mix(g, b, steep);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
