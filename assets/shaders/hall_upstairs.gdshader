// hall_upstairs.gdshader — the second floor's pieces (scenes/game/SecondFloor.tscn): opaque, with a screen-door
// dissolve instead of alpha, so half-way is crisp and never a murky x-ray. `reveal` 0 = gone, 1 = solid, set by
// scripts/game/second_floor.gd; `sweep` makes the boards come in from the stair's head (world z `from_z`) outward.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_disabled;

uniform vec3 tint : source_color = vec3(0.68, 0.55, 0.46);
uniform sampler2D planks : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float plank_scale = 0.5;      // 1 / metres per tile
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform float glow = 0.0;               // a lamp's own light
uniform float sweep = 0.9;
uniform float from_z = -14.4;
uniform float length_z = 18.8;

varying vec3 world_pos;
varying vec3 world_n;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float bayer(ivec2 p) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[(p.y & 3) * 4 + (p.x & 3)]) + 0.5) / 16.0;
}

void fragment() {
	float along = clamp((world_pos.z - from_z) / length_z, 0.0, 1.0);
	float r = clamp(reveal * (1.0 + sweep) - along * sweep, 0.0, 1.0);
	if (r <= bayer(ivec2(FRAGCOORD.xy))) {
		discard;
	}
	vec3 a = abs(world_n);
	vec2 uv = a.y > 0.6 ? world_pos.xz : (a.x > a.z ? world_pos.zy : world_pos.xy);
	ALBEDO = tint * texture(planks, uv * plank_scale).rgb;
	EMISSION = tint * glow;
	ROUGHNESS = 0.88;
}
