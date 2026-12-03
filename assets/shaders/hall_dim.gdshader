// hall_dim.gdshader — dims the hall below while the player is on the second floor (scripts/game/second_floor.gd): one
// quad over the whole view that reads the depth under each pixel and darkens what stands lower than the second floor.
// The void round the hall is left alone, and a soft circle round the player, so he is never cut in two on the stair.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 player = vec3(0.0);
uniform float clear_in = 1.2;
uniform float clear_out = 3.0;
uniform float dark_at = 2.6;          // full from here down
uniform float light_at = 3.8;         // none from here up

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	vec3 view = v.xyz / v.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view, 1.0)).xyz;
	vec2 him = (VIEW_MATRIX * vec4(player, 1.0)).xy;
	float low = 1.0 - smoothstep(dark_at, light_at, world.y);
	float away = smoothstep(clear_in, clear_out, distance(view.xy, him));
	ALBEDO = vec3(0.01, 0.01, 0.02);
	ALPHA = d <= 0.00001 ? 0.0 : amount * low * away;
}
