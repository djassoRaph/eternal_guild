// hex_painted.gdshader: the world map's ground and sea in the "painted" look (2026-12-24, after the redraw K8 "Map 1"; Raphael:
// "Build look 3"). KayKit's tiles keep their shapes and atlas; each atlas cell is redrawn, as in hex_reskin.gdshader (the
// look before). What is different here:
// - the map's rows stand 2.0 apart and a pointy hex 2 wide needs 1.732, so the tiles left dark trenches between the rows:
//   a ground tile (`ground` = 1) is stretched along the map's z over the gap;
// - patterns follow where the tile will lie (flat), so nothing swims or pops while the tiles spin and drop in the reveal;
// - a thin soft line marks each hex; sand and surf lie on the water's side of the coast, and stop at a river's mouth.
// - the dark land over the Chasm (World Gen v2's _dark_land, 2026-12-24): ash and glowing cracks, black sand, a dead sea.
// hex_mask: one texel per hex, R = land, G = the river edges' bits / 255 (edge order: E, SE, SW, W, NW, NE), B = the dark land.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/map_ground.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D hex_mask : filter_nearest;
uniform sampler2D here_map : filter_linear, hint_default_white;    // near_rect's area: 1 where the map has tiles, 0 past its edge
uniform sampler2D dark_map : filter_linear, hint_default_black;     // the same area: the dark land and the sea close round it
uniform sampler2D chasm_map : filter_linear, hint_default_black;    // the same area: the Chasm
uniform vec2 mask_origin = vec2(0.0);      // the mask's first texel: (min col, min row)
uniform vec2 mask_size = vec2(1.0);        // texels: (cols, rows)
uniform float shore_on = 0.0;
uniform float col_step = 2.0;
uniform float row_step = 2.0;
uniform float row_offset = 1.0;
uniform float ground = 0.0;                // 1 = a base, coast or river tile
uniform float row_stretch = 1.1547;        // hex_look.gd's ROW_STRETCH
uniform float seam_dark = 0.8;             // the hex line's colour, times the ground's
uniform float seam_width = 0.03;
uniform vec3 soil : source_color = vec3(0.52, 0.39, 0.26);
uniform vec3 soil_dark : source_color = vec3(0.36, 0.26, 0.17);
uniform vec3 sand_dry : source_color = vec3(0.9, 0.76, 0.54);
uniform vec3 sand_wet : source_color = vec3(0.7, 0.58, 0.4);
uniform vec3 bark : source_color = vec3(0.24, 0.17, 0.12);
uniform vec3 rock_dark : source_color = vec3(0.32, 0.29, 0.27);
uniform vec3 rock_light : source_color = vec3(0.58, 0.53, 0.48);
uniform vec3 water_deep : source_color = vec3(0.22, 0.34, 0.4);
uniform vec3 water_shallow : source_color = vec3(0.31, 0.47, 0.5);
uniform vec3 water_coast : source_color = vec3(0.45, 0.66, 0.6);
uniform vec3 open_sea : source_color = vec3(0.25, 0.38, 0.43);   // hex_look.gd's light(): the sea around the map
uniform vec3 foam : source_color = vec3(0.95, 0.95, 0.9);
uniform vec3 ash_a : source_color = vec3(0.33, 0.295, 0.285);
uniform vec3 ash_b : source_color = vec3(0.2, 0.178, 0.186);
uniform vec3 ash_dust : source_color = vec3(0.43, 0.385, 0.365);
uniform vec3 dead_sea : source_color = vec3(0.13, 0.17, 0.2);
uniform vec3 ember : source_color = vec3(1.0, 0.13, 0.24);

varying vec3 lie;      // the point with its tile lying flat in place, map-local (y over the tile's top)
varying vec3 lie_nrm;
varying flat vec2 tile;   // the tile's centre, map-local

// a hex's centre from its offset coords (col, row), before the stretch: regular hexes
vec2 hex_center(vec2 cr) {
	return vec2(cr.x * col_step + (abs(mod(cr.y, 2.0)) > 0.5 ? row_offset : 0.0), cr.y * row_step / row_stretch);
}

vec2 hex_at(vec2 p) {
	float r0 = floor(p.y / (row_step / row_stretch) + 0.5);
	vec2 best = vec2(0.0);
	float bd = 1e9;
	for (int k = -1; k <= 1; k++) {
		float r = r0 + float(k);
		float off = abs(mod(r, 2.0)) > 0.5 ? row_offset : 0.0;
		vec2 cr = vec2(floor((p.x - off) / col_step + 0.5), r);
		float d = distance(p, hex_center(cr));
		if (d < bd) {
			bd = d;
			best = cr;
		}
	}
	return best;
}

// R: 1 land, 0 sea (and off the map); G: its river edges' bits
vec2 hex_info(vec2 cr) {
	vec2 t = cr - mask_origin;
	if (t.x < 0.0 || t.y < 0.0 || t.x >= mask_size.x || t.y >= mask_size.y) {
		return vec2(0.0);
	}
	vec4 m = texture(hex_mask, (t + 0.5) / mask_size);
	return vec2(m.r > 0.5 ? 1.0 : 0.0, floor(m.g * 255.0 + 0.5));
}

bool is_dark(vec2 cr) {
	return texture(hex_mask, (cr - mask_origin + 0.5) / mask_size).b > 0.5;
}

// the dark land's ground: ash and soot, dust in drifts, and here and there a crack with fire under it (`glow`)
vec3 ash_colour(vec2 p, out float glow) {
	vec3 top = mix(ash_b, ash_a, smoothstep(0.3, 0.62, fbm(p * 0.21)));
	top = mix(top, ash_dust, smoothstep(0.5, 0.72, fbm(p * vec2(0.16, 0.3) + 31.0)) * 0.7);
	float line = abs(fbm(p * 0.62 + 5.0) - 0.47);
	float where = smoothstep(0.62, 0.76, noise(p * 0.24 + 11.0));
	float crack = (1.0 - smoothstep(0.004, 0.02, line)) * where;
	glow = (1.0 - smoothstep(0.0, 0.008, line)) * where + (1.0 - smoothstep(0.0, 0.07, line)) * where * 0.12;
	return mix(top, vec3(0.03, 0.02, 0.025), crack * 0.8) * mix(0.86, 1.08, fbm(p * 1.9));
}

// how far into the Chasm a point of the sea is: under 0 the sea, 0 the edge it falls over, about 1 and more the middle
float chasm_depth(vec2 p) {
	return (texture(chasm_map, (p - near_rect.xy) / near_rect.zw).r - 0.3 + (fbm(p * 0.5) - 0.47) * 0.34) * 4.0;
}

float edge_distance(vec2 p) {
	vec2 d = p - hex_center(hex_at(p));
	return 1.0 - max(abs(d.x), max(abs(dot(d, vec2(0.5, 0.8660254))), abs(dot(d, vec2(0.5, -0.8660254)))));
}

// metres to the nearest edge the point's hex shares with a hex of the other kind (99 when it has none), its corners
// rounded off; `own` = its hex's kind; `mouth` = 1 where a river runs into this sea hex
float shore_distance(vec2 p, out float own, out float mouth) {
	vec2 cr = hex_at(p);
	vec2 c = hex_center(cr);
	own = hex_info(cr).x;
	mouth = 0.0;
	float d = 99.0;
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0471976;               // E, SE, SW, W, NW, NE (z runs south)
		vec2 dir = vec2(cos(a), sin(a));
		vec2 other = hex_info(hex_at(c + dir * 2.0));
		if (other.x != own) {
			float e = 1.0 - dot(p - c, dir);
			if (own < 0.5 && mod(floor(other.y / exp2(float((i + 3) % 6))), 2.0) > 0.5) {
				float across = abs(dot(p - c, vec2(-dir.y, dir.x)));
				float open = 1.0 - smoothstep(0.26, 0.44, across);
				mouth = max(mouth, open * (1.0 - smoothstep(0.15, 1.1, e)));
				e += open * 3.0;
			}
			float h = clamp(0.5 + 0.5 * (d - e) / 0.45, 0.0, 1.0);
			d = mix(d, e, h) - 0.45 * h * (1.0 - h);
		}
	}
	return d;
}

// 0 at the outermost sea tiles' rim, 1 a few hexes in
float map_edge(vec2 p) {
	float in_from = texture(here_map, (p - near_rect.xy) / near_rect.zw).r;
	return smoothstep(0.62, 0.95, in_from - (1.0 - in_from) * fbm(p * 0.12) * 0.5);
}

// the sea away from the land's edge: painted patches of teal and slate, turquoise by the coast; near the map's own edge it
// goes over into the plain open sea around the map
// `pit`: 1 in the black of the Chasm
vec3 sea_colour(vec2 p, vec3 near, out float pit) {
	pit = 0.0;
	vec2 drift = vec2(TIME * 0.02, TIME * 0.012);
	float warp = fbm(p * 0.05 + drift);
	float patches = fbm(vec2(p.x * 0.045, p.y * 0.085) + warp * 1.6 + drift);
	float depth = 1.0 - smoothstep(0.02, 0.62, near.r + (patches - 0.5) * 0.35);
	vec3 col = mix(water_shallow, water_deep, smoothstep(0.42, 0.54, patches) * mix(0.35, 1.0, depth));
	col = mix(water_coast, col, smoothstep(0.1, 0.75, depth + (fbm(p * 0.22) - 0.5) * 0.4));
	col *= mix(0.95, 1.05, noise(p * vec2(0.9, 2.6) + warp * 4.0));
	vec2 at = (p - near_rect.xy) / near_rect.zw;
	col = mix(col, dead_sea * mix(0.85, 1.25, patches), smoothstep(0.05, 0.75, texture(dark_map, at).r + (patches - 0.5) * 0.25) * 0.9);
	if (texture(chasm_map, at).r > 0.02) {
		// the sea falls over the edge: a thin broken lip of foam, the far side's falling water (the map is seen from the
		// south), then nothing
		float deep = chasm_depth(p);
		float far_side = chasm_depth(p - vec2(0.0, 1.1));
		float streak = noise(vec2(p.x * 7.0, p.y * 0.8 - TIME * 0.7));
		col = mix(col, dead_sea, smoothstep(-0.9, 0.0, deep) * 0.6);
		col = mix(col, foam, smoothstep(-0.5, -0.05, deep) * smoothstep(0.55, 0.9, streak) * 0.35);
		vec3 fall = mix(dead_sea * 1.5, foam * 0.75, smoothstep(0.35, 0.9, streak));
		float gone = smoothstep(-0.35, 0.45, far_side + (streak - 0.5) * 0.3);
		pit = smoothstep(0.0, 0.08, deep);
		col = mix(col, mix(fall, vec3(0.004, 0.004, 0.007), gone), pit);
		pit *= gone;
		col = mix(col, foam, (1.0 - smoothstep(0.02, 0.1, abs(deep))) * (0.25 + 0.5 * noise(p * 2.0 + TIME * 0.2)));
	}
	return mix(open_sea, col, map_edge(p) * mix(0.85, 1.0, patches));
}

void vertex() {
	tile = NODE_POSITION_WORLD.xz - map_origin.xz;
	if (ground > 0.5) {
		// the tile's own turn (its yaw) is in its x axis whatever the reveal's spin about x does
		vec2 yaw = normalize(vec2(MODEL_MATRIX[0].x, -MODEL_MATRIX[0].z));
		vec2 w = vec2(yaw.x * VERTEX.x + yaw.y * VERTEX.z, (-yaw.y * VERTEX.x + yaw.x * VERTEX.z) * row_stretch);
		VERTEX.xz = vec2(yaw.x * w.x - yaw.y * w.y, yaw.y * w.x + yaw.x * w.y);
		lie = vec3(NODE_POSITION_WORLD.x - map_origin.x + w.x, VERTEX.y, NODE_POSITION_WORLD.z - map_origin.z + w.y);
		lie_nrm = NORMAL;
	} else {
		lie = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - map_origin;
		lie_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	}
}

void fragment() {
	vec3 base = texture(atlas, UV).rgb;
	vec2 cell = floor(UV * vec2(8.0, 4.0));
	vec3 n = normalize(lie_nrm);
	vec2 p = lie.xz;
	vec2 hp = vec2(p.x, p.y / row_stretch);            // the point among regular hexes
	vec3 near = near_at(p);
	float shade = dot(base, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(vec3(dot(base, vec3(0.333))), base, 0.78) * 0.92;
	float rough = 0.9;
	float spec = 0.2;
	float own = 1.0;
	float sd = 99.0;
	float mouth = 0.0;
	float glow = 0.0;
	float pit = 0.0;
	if (shore_on > 0.5 && ground > 0.5) {
		// a hair toward the tile's own centre: a wall stands exactly between two hexes, and must not flicker between them
		sd = shore_distance(mix(hp, vec2(tile.x, tile.y / row_stretch), 0.01), own, mouth) + (fbm(p * 0.7) - 0.5) * 0.55 + (noise(p * 2.6) - 0.5) * 0.1;
	}
	if (cell == vec2(0.0, 2.0)) {
		vec2 cr = hex_at(hp);
		bool dark_land = shore_on > 0.5 && ground > 0.5 && is_dark(hex_at(vec2(tile.x, tile.y / row_stretch)));
		vec3 top = dark_land ? ash_colour(p, glow) : ground_colour(p, near);
		top *= mix(0.93, 1.05, hash(cr + 3.0));      // each hex a little its own
		if (ground > 0.5) {
			float ed = edge_distance(hp);
			top *= mix(seam_dark, 1.0, smoothstep(0.0, max(seam_width, fwidth(ed) * 0.9), ed));
		}
		if (n.y > 0.6 || lie.y > -0.07) {
			col = top;
		} else if (n.y < -0.6) {
			col = top * 0.8;   // the underside, seen only while the tiles turn in the reveal: still land, not bare earth
		} else {
			col = mix(soil_dark, soil, fbm(vec2((lie.x + lie.z) * 1.4, lie.y * 9.0)));
			col = dark_land ? ash_b * 0.7 : col;
			glow = 0.0;
		}
	} else if (cell == vec2(1.0, 1.0)) {
		// water: turquoise over the shallows, painted patches of teal and slate farther out; sand, then surf, at the land
		vec2 drift = vec2(TIME * 0.02, TIME * 0.012);
		vec3 river = mix(water_shallow, water_coast, 0.3) * mix(0.9, 1.06, fbm(p * 1.3 + drift * 14.0));
		if (own > 0.5 && shore_on > 0.5) {
			col = river;
		} else {
			col = sea_colour(p, near, pit);
			col = mix(col, river, mouth);
			if (sd < 1.4) {
				float dark = smoothstep(0.2, 0.4, texture(dark_map, (p - near_rect.xy) / near_rect.zw).r);   // black sand, dull shallows
				col = mix(col, mix(water_coast * 1.1, dead_sea * 1.7, dark), (1.0 - smoothstep(0.1, 0.9, sd)) * 0.8 * (1.0 - mouth));
				float swell = 0.02 * sin(TIME * 0.9 + fbm(p * 0.6) * 6.0);
				float surf = (1.0 - smoothstep(0.012, 0.045, abs(sd - 0.36 - swell))) * smoothstep(0.25, 0.5, noise(p * 0.8 + 3.0));
				float surf2 = (1.0 - smoothstep(0.01, 0.035, abs(sd - 0.62 - swell * 2.0))) * smoothstep(0.55, 0.62, noise(p * 0.7 + 9.0));
				float sand = 1.0 - smoothstep(0.24, 0.33, sd);
				vec3 beach = mix(mix(sand_dry, sand_wet, smoothstep(0.12, 0.3, sd)), mix(ash_b, ash_b * 0.55, smoothstep(0.12, 0.3, sd)), dark);
				col = mix(col, beach * mix(0.94, 1.04, noise(p * 8.0)), sand);
				col = mix(col, foam, max(surf * 0.75, surf2 * 0.6) * (1.0 - mouth) * mix(1.0, 0.45, dark));
			}
		}
		if (n.y <= 0.6) {
			if (own > 0.5) {
				NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // a river's small step down to the sea: no dark line
			} else {
				col *= mix(1.0, 0.6, map_edge(p));
			}
		}
		// a soft sheen, no sun glint at map scale; as dull as the open sea at the map's edge, none in the Chasm
		float sheen = own > 0.5 ? 1.0 : map_edge(p) * (1.0 - pit);
		rough = mix(1.0, 0.45, sheen);
		spec = mix(pit > 0.5 ? 0.0 : 0.5, 0.3, sheen);
	} else if (cell == vec2(1.0, 2.0)) {
		// leaves: only the water plants still have them (the trees are map_piece.gdshader's); a hint of green in the water
		col = mix(sea_colour(p, near, pit), vec3(0.2, 0.3, 0.1), 0.3) * mix(0.9, 1.1, shade * 2.0);
	} else if (cell == vec2(6.0, 0.0)) {
		col = bark * mix(0.8, 1.1, noise(vec2(lie.y * 12.0, lie.x + lie.z)));
	} else if (cell == vec2(4.0, 2.0)) {
		col = mix(sand_dry, sand_wet, 0.3) * mix(0.9, 1.05, noise(p * 9.0));
	} else if (cell == vec2(3.0, 2.0) || cell == vec2(5.0, 0.0) || cell == vec2(2.0, 1.0)) {
		col = mix(soil, sand_wet, 0.35) * mix(0.82, 1.05, fbm(p * 3.0));
	} else if (cell == vec2(2.0, 2.0) || cell == vec2(1.0, 0.0)) {
		float strata = fbm(vec2((lie.x - lie.z) * 0.8, lie.y * 6.0));
		col = mix(rock_dark, rock_light, clamp(shade * 1.2 - 0.15 + (strata - 0.5) * 0.35, 0.0, 1.0));
		col = mix(col, grass_b, smoothstep(0.8, 0.95, n.y) * 0.35);
	}
	ALBEDO = col;
	EMISSION = ember * glow * 1.3;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
