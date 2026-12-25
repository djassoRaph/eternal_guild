// ext_water.gdshader: the river (the exterior look; brainstorm #29), repainted 2026-12-24 toward "Town 2": calm slate-blue
// water that lightens and clears toward the bank, thin pale foam where it touches the ground and the stones, long soft
// strokes that drift with the stream, the sky on it at a low angle, and a low roughness so lamps and windows catch on it.
// It reads the depth of what lies under it, so it is drawn after the solid things. exterior_look.gd puts it on the terrain's
// water mesh and gives it the sky's colour by the time of day.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_always, cull_disabled;

uniform vec3 deep : source_color = vec3(0.118, 0.180, 0.240);
uniform vec3 shallow : source_color = vec3(0.205, 0.295, 0.345);
uniform vec3 stroke : source_color = vec3(0.330, 0.440, 0.520);
uniform vec3 foam : source_color = vec3(0.600, 0.680, 0.700);
uniform vec3 sky : source_color = vec3(0.550, 0.680, 0.800);
uniform vec2 flow = vec2(0.0, 0.30);
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).x, 1.0);
	float under = clamp((VERTEX.z - at.z / at.w) * 0.62, 0.0, 6.0);     // metres of water, about
	float n1 = noise(p * vec2(0.55, 0.22) - flow * TIME * 0.7);
	float n2 = noise(p * vec2(1.7, 0.6) - flow * TIME * 1.3 + 4.0);
	vec3 c = mix(shallow, deep, smoothstep(0.05, 1.1, under + (n1 - 0.5) * 0.5));
	c = mix(c, shallow, n1 * n2 * 0.45);
	float bend = (noise(p * 0.4 + 20.0) - 0.5) * 2.0;
	float line = noise(vec2(p.x * 2.1 + bend, p.y * 0.20) - flow * TIME * vec2(1.0, 0.9) + 11.0);
	c = mix(c, stroke, smoothstep(0.74, 0.92, line) * 0.26);
	float lap = under + (noise(p * 2.6 - flow * TIME * 1.6) - 0.5) * 0.20 + 0.03 * sin(TIME * 1.1 + p.y);
	float edge = 1.0 - smoothstep(0.05, 0.16, lap);
	c = mix(c, foam, edge * 0.42);
	float low = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	c = mix(c, sky, low * 0.35 + 0.03);
	ALBEDO = c;
	ALPHA = clamp(smoothstep(0.0, 0.55, under) * 0.55 + 0.42 + edge * 0.3, 0.0, 1.0) * smoothstep(0.0, 0.035, under);
	ROUGHNESS = 0.16;
	SPECULAR = 0.6;
	// an encoded normal map (Godot decodes .xy * 2 - 1 and rebuilds z): 0.5 is flat, so no normalize here
	NORMAL_MAP = vec3(0.5 + (n1 - 0.5) * 0.22, 0.5 + (n2 - 0.5) * 0.22, 1.0);
}
