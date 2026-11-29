// hall_floor.gdshader: the guild hall's floor as one world-space surface on every b9_floor tile (hall_look.gd sets the
// hall's numbers). The tavern rebuild, 2026-11-29 (layout C2; Raphael approved the inked planks: "Much better"). The
// game draws no outlines since that day, so every line here is ink in the surface:
//  - the inked planks: planks_ink_2m.png (a seamless 2 m tile, 20 cm planks laid toward the door along z, ink lines
//    2.5 cm), sampled in world xz. Each 2 m-wide column of tiles is mirrored or not and slid along its planks by its
//    own hash, so the tile doesn't read as a repeat; both keep the tile seamless (textureGrad: no seam at the mirror);
//  - paler worn lanes where feet go (the ink stays dark), grime along the walls;
//  - a ring of old Prior stones round the round bar (the foundation showing through: the pillar is rooted in the
//    cellar, story bible), two bands of teal-grey stones with inked joints and a few teal rune marks;
//  - flagstones in a half-circle in front of the hearth, inked joints and an inked rim;
//  - the compass rose kept from pass 1, an inlay with an ink rim.
// The previous floor (dark worn planks along x, a tiled ring) is kept in eternal_guild_art/backups/tavern_rebuild_2026-11-29.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D planks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float plank_tile = 2.0;
uniform vec3 ink : source_color = vec3(0.17, 0.09, 0.12);
uniform float ink_width = 0.025;
uniform vec3 wood_worn : source_color = vec3(0.66, 0.50, 0.35);
uniform vec3 stone_a : source_color = vec3(0.58, 0.63, 0.61);
uniform vec3 stone_b : source_color = vec3(0.46, 0.51, 0.50);
uniform vec3 rune_color : source_color = vec3(0.27, 0.66, 0.64);
uniform vec3 flag_a : source_color = vec3(0.52, 0.49, 0.45);
uniform vec3 flag_b : source_color = vec3(0.40, 0.37, 0.34);
uniform vec3 brass : source_color = vec3(0.72, 0.56, 0.30);
uniform vec3 inlay_pale : source_color = vec3(0.68, 0.64, 0.56);
uniform vec3 inlay_dark : source_color = vec3(0.21, 0.18, 0.16);
uniform vec2 bar_center = vec2(7.74, -8.215);
uniform float ring_inner = 3.05;
uniform float ring_outer = 4.85;
uniform float stone_length = 0.8;
uniform vec2 rose_center = vec2(7.74, -4.25);
uniform float rose_radius = 0.62;
uniform vec2 hearth_center = vec2(-4.7, -9.3);
uniform float hearth_radius = 4.6;
// worn lanes: segments (ax, az, bx, bz) in world metres
uniform vec4 lanes[8];
uniform int lane_count = 0;
uniform float lane_width = 1.2;
// the room's inside (min x, min z, max x, max z): grime gathers along these walls
uniform vec4 room = vec4(-5.0, -19.3, 15.2, 4.66);
uniform float wall_grime = 0.40;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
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

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
	return length(pa - ba * h);
}

// 1 on an ink line of ink_width centred on distance 0, soft over a sliver for the mipmapped look
float ink_line(float d) {
	return 1.0 - smoothstep(ink_width * 0.42, ink_width * 0.58, d);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float rough = 0.86;

	// --- the inked planks
	vec2 uv = p / plank_tile;
	float column = floor(uv.x);
	float mirror = step(0.5, hash(vec2(column, 1.7)));
	uv.y += hash(vec2(column, 9.1)) * 7.0;                   // slide the whole column along its planks
	float local_u = uv.x - column;
	vec2 tuv = vec2(mix(local_u, 1.0 - local_u, mirror), uv.y);
	vec2 gx = dFdx(uv);
	vec2 gy = dFdy(uv);
	float flip = mix(1.0, -1.0, mirror);
	gx.x *= flip;
	gy.x *= flip;
	vec3 col = textureGrad(planks, tuv, gx, gy).rgb;
	float lum = dot(col, vec3(0.30, 0.59, 0.11));
	float wood = smoothstep(0.07, 0.15, lum);                // 0 on the ink, 1 on the wood

	float lane = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= lane_count) {
			break;
		}
		lane = max(lane, 1.0 - smoothstep(lane_width * 0.3, lane_width, seg_dist(p, lanes[i].xy, lanes[i].zw)));
	}
	lane *= mix(0.55, 1.0, fbm(p * 1.3));
	col = mix(col, mix(col, wood_worn, 0.32), lane * wood);
	col *= mix(0.92, 1.05, fbm(p * 0.35));
	float to_wall = min(min(p.x - room.x, room.z - p.x), min(p.y - room.y, room.w - p.y));
	col *= mix(1.0 - wall_grime, 1.0, smoothstep(0.0, 1.8, to_wall));
	rough = mix(0.86, 0.70, lane);

	// --- the ring of Prior stones round the bar: two bands, inked joints, a few runes
	float r = distance(p, bar_center);
	if (r > ring_inner && r < ring_outer) {
		float band_w = (ring_outer - ring_inner) * 0.5;
		float band = min(floor((r - ring_inner) / band_w), 1.0);
		float rb = ring_inner + band * band_w;
		float circ = TAU * (rb + band_w * 0.5);
		float n = max(floor(circ / stone_length), 6.0);
		float ang = atan(p.y - bar_center.y, p.x - bar_center.x);
		float a01 = fract(ang / TAU + band * 0.5 / n + 0.013);
		float sid = floor(a01 * n);
		float h = hash(vec2(sid, band + 3.0));
		vec3 scol = mix(stone_b, stone_a, h) * mix(0.86, 1.08, fbm(p * 3.0 + h * 7.0));
		scol = mix(scol, scol * 1.1 + vec3(0.02), lane * 0.5);
		float fa = fract(a01 * n);
		float s = (fa - 0.5) * (circ / n);                   // metres along the band from the stone's centre
		float t = r - (rb + band_w * 0.5);                   // metres across it
		float joint = ink_line(min(min(fa, 1.0 - fa) * (circ / n), min(r - rb, rb + band_w - r)));
		if (h > 0.84) {
			float d = min(seg_dist(vec2(s, t), vec2(-0.13, -0.12), vec2(0.0, 0.13)), seg_dist(vec2(s, t), vec2(0.0, 0.13), vec2(0.13, -0.12)));
			d = min(d, seg_dist(vec2(s, t), vec2(-0.06, -0.02), vec2(0.06, -0.02)));
			scol = mix(scol, rune_color, 1.0 - smoothstep(0.016, 0.024, d));
		}
		col = mix(scol, ink, joint);
		rough = 0.78;
	}

	// --- flagstones in a half-circle in front of the hearth
	vec2 hq = p - hearth_center;
	float hr = length(hq);
	if (hr < hearth_radius) {
		float rowh = 0.55;
		float row = floor(p.y / rowh);
		float wdt = mix(0.45, 0.85, hash(vec2(row, 5.5)));
		float cx = (p.x + hash(vec2(row, 2.2)) * 0.7) / wdt;
		float hh = hash(vec2(floor(cx), row));
		vec3 fcol = mix(flag_b, flag_a, hh) * mix(0.86, 1.06, fbm(p * 4.0 + hh * 3.0));
		float jx = min(fract(cx), 1.0 - fract(cx)) * wdt;
		float jy = min(fract(p.y / rowh), 1.0 - fract(p.y / rowh)) * rowh;
		float joint = max(ink_line(min(jx, jy)), ink_line(hearth_radius - hr));
		col = mix(fcol, ink, joint);
		rough = 0.82;
	}

	// --- the compass rose: N/E/S/W in brass, the diagonals in pale stone, an ink rim
	vec2 q = p - rose_center;
	float rr = length(q) / rose_radius;
	if (rr < 1.0) {
		float a = atan(q.y, q.x);
		float main_pt = mix(0.16, 1.0, pow(abs(cos(2.0 * a)), 8.0));
		float side_pt = mix(0.16, 0.62, pow(abs(sin(2.0 * a)), 8.0));
		vec3 rose = inlay_dark;
		if (rr < side_pt) {
			rose = mix(inlay_pale, inlay_pale * 0.68, step(0.5, fract((a - PI * 0.25) / (PI * 0.5))));
		}
		if (rr < main_pt) {
			rose = mix(brass, brass * 0.6, step(0.5, fract(a / (PI * 0.5))));
		}
		float ring = smoothstep(0.85, 0.87, rr) * (1.0 - smoothstep(0.96, 0.98, rr));
		rose = mix(rose, brass * 0.9, ring);
		rose = mix(rose, ink, ink_line((1.0 - rr) * rose_radius));
		col = rose;
		rough = mix(0.62, 0.4, ring);
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
