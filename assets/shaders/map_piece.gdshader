// map_piece.gdshader: the painted world map's own mountains, woods and hills (assets/environment/custom/map_pieces, built
// by tools/blender/map_landmarks/build_map_pieces.py; put on by scripts/world/hex_look.gd). UV.x says what a face is (0 rock,
// 1 pine, 2 oak, 3 grassy slope); COLOR.r = shade (dark low and inside), COLOR.g = a number per tree. Heights are the
// piece's own (not the world's), so a tile keeps its snow while it spins in the reveal.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/map_ground.gdshaderinc"

uniform float snow_line = 1.5;
uniform vec3 rock_a : source_color = vec3(0.56, 0.5, 0.455);
uniform vec3 rock_b : source_color = vec3(0.36, 0.325, 0.305);
uniform vec3 snow : source_color = vec3(0.97, 0.96, 0.94);
uniform vec3 pine_dark : source_color = vec3(0.075, 0.11, 0.085);
uniform vec3 pine_light : source_color = vec3(0.22, 0.285, 0.17);
uniform vec3 oak_dark : source_color = vec3(0.13, 0.155, 0.075);
uniform vec3 oak_light : source_color = vec3(0.41, 0.42, 0.19);
uniform vec3 gold_dark : source_color = vec3(0.27, 0.21, 0.08);
uniform vec3 gold_light : source_color = vec3(0.64, 0.53, 0.2);

varying vec3 wp;       // map-local
varying float height;  // over the tile's top, in metres
varying vec3 up_nrm;   // the normal with the tile lying flat
varying float gold;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - map_origin;
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	height = VERTEX.y * size.y;
	up_nrm = normalize(NORMAL / size);
	// whole corners of a wood turn gold, a few trees ahead of the rest
	gold = smoothstep(0.66, 0.74, noise((NODE_POSITION_WORLD - map_origin).xz * 0.11 + 7.0) + (COLOR.g - 0.5) * 0.22);
}

void fragment() {
	int kind = int(floor(UV.x * 4.0));
	vec3 n = normalize(up_nrm);
	vec3 col;
	if (kind == 0) {
		col = mix(rock_b, rock_a, smoothstep(0.1, 0.8, noise(wp.xz * 0.9 + n.xz * 5.0)));   // each face a little its own
		col *= mix(0.78, 1.05, COLOR.r);
		float cover = smoothstep(-0.05, 0.05, height - snow_line - (noise(wp.xz * 2.1) - 0.5) * 0.9 + (n.y - 0.55) * 1.1);
		col = mix(col, snow, cover);
		col = mix(ground_colour(wp.xz, near_at(wp.xz)), col, smoothstep(0.0, 0.2, height + (noise(wp.xz * 1.5) - 0.5) * 0.3));
	} else if (kind == 3) {
		// a hill: the ground's grass, worn to stone where it is steep
		col = ground_colour(wp.xz, near_at(wp.xz)) * mix(0.9, 1.08, noise(n.xz * 4.0 + 3.0));
		col = mix(col, mix(rock_b, rock_a, 0.6), smoothstep(0.8, 0.62, n.y) * smoothstep(0.08, 0.3, height) * 0.7);
	} else {
		float up = clamp(COLOR.r * 0.75 + n.y * 0.3, 0.0, 1.0);
		col = kind == 1 ? mix(pine_dark, pine_light, up * up) : mix(mix(oak_dark, gold_dark, gold), mix(oak_light, gold_light, gold), up);
		col *= mix(0.82, 1.14, COLOR.g) * mix(0.92, 1.08, noise(wp.xz * 9.0 + height * 6.0));
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
