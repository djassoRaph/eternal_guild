// hourglass_sand.gdshader: what is inside the Hourglass Pillar's glass (Story 25.34). hourglass_sand.gd draws the glass's
// inside as a closed body and sets the levels; each pixel marches through it to the sand: a hollow above the neck, a heap
// below, the stream between them. melt turns it into a lava lamp's wax: flat pools and blobs that flow into each other.
// Unlit, like the rest of the Priors' glow; `glow` is the pillar's glow_energy.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float profile[19];
uniform float centre = 1.566;
uniform float half_height = 0.49;
uniform float wall = 0.005;
uniform float top_level = 0.6;       // levels: 0 the neck, 1 a bulb's end
uniform float pile_level = 1.0;
uniform float top_slope = 1.0;
uniform float pile_slope = 1.15;
uniform float melt : hint_range(0.0, 1.0) = 0.0;
uniform float flow = 0.0;
uniform float seconds = 0.0;
uniform float glow = 1.0;
uniform vec4 blobs[7];
uniform vec3 deep : source_color = vec3(0.02, 0.40, 0.36);
uniform vec3 bright : source_color = vec3(0.40, 0.95, 0.84);

varying vec3 at;
varying flat vec3 eye;
varying flat vec3 ahead;

void vertex() {
	mat4 to_local = inverse(MODEL_MATRIX) * INV_VIEW_MATRIX;
	at = VERTEX;
	eye = (to_local * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	ahead = normalize((to_local * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float melt_in(float a, float b, float k) {      // a smooth union
	float h = max(k - abs(a - b), 0.0) / max(k, 0.0001);
	return min(a, b) - h * h * k * 0.25;
}

float inside(vec3 p) {                          // the glass's inside (p.y from the neck)
	float x = min(abs(p.y) / half_height, 1.0) * 18.0;
	int i = min(int(x), 17);
	float r = mix(profile[i], profile[i + 1], x - float(i)) - wall;
	return max((length(p.xz) - r) * 0.72, abs(p.y) - half_height + wall);
}

float sand(vec3 p) {
	float r = length(p.xz);
	float ripple = melt * 0.006 * smoothstep(0.02, 0.2, p.y > 0.0 ? top_level : 1.0 - pile_level) * sin(p.x * 23.0 + seconds * 1.3) * sin(p.z * 19.0 - seconds);
	float top = max((p.y - (top_level + top_slope * r) * half_height + ripple) * 0.8, -p.y - 0.004);
	float pile = max((p.y + (pile_level + pile_slope * r) * half_height + ripple) * 0.75, p.y);
	float k = 0.075 * melt + 0.0001;
	float d = melt_in(top, pile, k);
	if (melt > 0.001) {
		for (int i = 0; i < 7; i++) {
			if (blobs[i].w > 0.002) {
				vec3 q = p - blobs[i].xyz;
				q.y *= 0.82;
				d = melt_in(d, length(q) - blobs[i].w, k);
			}
		}
	}
	if (flow > 0.5) {
		d = min(d, max(max(r - 0.0065, p.y), -p.y - (pile_level + 0.02) * half_height));
	}
	return max(d, inside(p));
}

void fragment() {
	vec3 way = PROJECTION_MATRIX[3][3] > 0.5 ? ahead : normalize(at - eye);
	vec3 p = at - vec3(0.0, centre, 0.0);
	float gone = 0.0;
	float d = 1.0;
	for (int i = 0; i < 64; i++) {
		d = sand(p + way * gone);
		if (d < 0.0012 || gone > 1.0) {
			break;
		}
		gone += max(d, 0.0018);
	}
	if (d >= 0.004 || gone > 1.0) {
		discard;
	}
	p += way * gone;
	vec2 e = vec2(1.0, -1.0) * 0.004;
	vec3 n = normalize(e.xyy * sand(p + e.xyy) + e.yyx * sand(p + e.yyx) + e.yxy * sand(p + e.yxy) + e.xxx * sand(p + e.xxx));
	float up = 0.5 + 0.5 * n.y;
	// sand: grains, a few of them catching the light
	float grain = hash(floor(p * 210.0));
	float soft = noise(p * 26.0);
	float falling = step(length(p.xz), 0.012) * step(p.y, 0.0) * flow;
	grain = mix(grain, hash(floor(vec3(p.x * 210.0, (p.y + seconds * 0.9) * 90.0, p.z * 210.0))), falling);
	float glint = step(0.985, hash(floor(p * 210.0) + floor(seconds * 3.0))) * 0.5;
	vec3 dry = mix(deep, bright, clamp(0.55 * up * up + 0.55 * (grain - 0.35) + 0.40 * (soft - 0.5) + 0.6 * falling, 0.0, 1.0)) * (0.62 + glint);
	// lava: smooth, lit from inside, brightest where it is thick, with a wet highlight
	float thick = clamp(-sand(p + way * 0.05) / 0.045, 0.0, 1.0);
	float shine = pow(max(dot(n, normalize(vec3(0.55, 0.75, 0.35))), 0.0), 40.0);
	float rim = 1.0 - abs(dot(n, way));
	vec3 wax = mix(deep * 0.85, bright * 1.15, clamp(0.05 + 0.45 * thick + 0.45 * up * up - 0.55 * rim * rim, 0.0, 1.0)) * 0.72 + vec3(0.45) * shine;
	ALBEDO = mix(dry, wax, melt) * glow;
	ROUGHNESS = 0.0;      // no ink on it (the edge pass skips roughness 0)
}
