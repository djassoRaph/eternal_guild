// ext_dirt.gdshader: the town's lanes and farm tracks (Town v2): packed earth in world space with small stones, its edge
// eaten back into the grass along the ribbon's sides (UV.x runs 0..1 across it); `track` leaves grass between two wheel
// ruts. exterior_look.gd puts it on the meshes terrain_dirt and terrain_track.
shader_type spatial;
render_mode diffuse_burley;

uniform vec3 earth_a : source_color = vec3(0.430, 0.352, 0.268);
uniform vec3 earth_b : source_color = vec3(0.325, 0.255, 0.192);
uniform vec3 pebble : source_color = vec3(0.48, 0.44, 0.38);
uniform vec3 puddle : source_color = vec3(0.250, 0.310, 0.360);
uniform float track : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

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
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float side = min(UV.x, 1.0 - UV.x) * 2.0;                        // 0 at the edge, 1 in the middle
	float ragged = fbm(p * 1.3) * 0.34 + noise(p * 5.0) * 0.12;
	float keep = side - ragged + 0.12;
	float middle = smoothstep(0.62, 0.95, side) * (0.35 + fbm(p * 1.7 + 9.0));
	keep -= track * smoothstep(0.45, 0.75, middle) * 1.2;
	vec3 c = mix(earth_b, earth_a, smoothstep(0.3, 0.7, fbm(p * 0.6)));
	c *= mix(0.85, 1.08, noise(p * 7.0));
	float rut = 1.0 - smoothstep(0.0, 0.16, abs(side - 0.55));
	c *= 1.0 - 0.14 * rut;
	vec2 cell = floor(p * 5.0);
	vec2 fp = fract(p * 5.0) - 0.2 - 0.6 * vec2(hash(cell), hash(cell + 3.1));
	float stone = step(hash(cell + 7.7), 0.16) * (1.0 - smoothstep(0.10, 0.16, length(fp)));
	c = mix(c, pebble * mix(0.75, 1.05, hash(cell + 1.7)), stone);
	// after rain: water standing in the ruts, here and there
	float pool = smoothstep(0.755, 0.785, noise(p * vec2(0.42, 0.42) + 50.0) + (noise(p * 1.9) - 0.5) * 0.16) * (1.0 - smoothstep(0.30, 0.44, abs(side - 0.55)));
	c = mix(c, puddle, pool);
	ALBEDO = c;
	ALPHA = step(0.0, keep);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = mix(0.97, 0.10, pool);
	SPECULAR = mix(0.15, 0.6, pool);
}
