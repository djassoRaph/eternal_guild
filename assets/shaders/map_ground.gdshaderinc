// map_ground.gdshaderinc: what the painted world map's two shaders share (hex_painted.gdshader, map_piece.gdshader; set by
// scripts/world/hex_look.gd): the noise and the ground's colour, so a mountain's foot and a hill are the very grass
// they stand on. near_map is the map's land, forest and mountains, blurred (R, G, B), for tints that run over many hexes.
uniform sampler2D near_map : filter_linear_mipmap;
uniform vec4 near_rect = vec4(0.0, 0.0, 1.0, 1.0);   // map-local x, z of its corner, then its size
uniform vec3 map_origin = vec3(0.0);                 // the generator's world position (tiles are placed relative to it)
uniform vec3 grass_a : source_color = vec3(0.55, 0.53, 0.25);
uniform vec3 grass_b : source_color = vec3(0.41, 0.45, 0.21);
uniform vec3 grass_dry : source_color = vec3(0.67, 0.53, 0.29);
uniform vec3 stony : source_color = vec3(0.51, 0.47, 0.37);

float hash(vec2 p) {
	// no sin(): a sin hash rounds differently on the two sides of a cell on the GPU, which shows as square patches
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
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

vec3 near_at(vec2 p) {
	return texture(near_map, (p - near_rect.xy) / near_rect.zw).rgb;
}

// the ground at a map-local point: olive and ochre, darker round a forest, stony round a range
vec3 ground_colour(vec2 p, vec3 near) {
	vec3 top = mix(grass_b, grass_a, smoothstep(0.3, 0.62, fbm(p * 0.13)));
	top = mix(top, grass_dry, smoothstep(0.46, 0.72, fbm(p * 0.09 + 17.0)) * 0.75);
	top = mix(top, grass_b * 0.72, near.g * 0.7);
	top = mix(top, stony, smoothstep(0.25, 0.8, near.b) * 0.8);
	return top * mix(0.9, 1.06, fbm(p * 1.6));
}
