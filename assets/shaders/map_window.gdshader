shader_type spatial;
// The map table's window (scenes/dev/MapTable.tscn, scripts/dev/map_table.gd; Raphael's sketch 2026-11-07).
// The world map renders in its own SubViewport from a camera that copies the table camera's pose (offset by the
// pan); this quad, lying on the scroll, shows that render at SCREEN_UV. So the map keeps the table's perspective but
// only shows through the window: it slides under the paper instead of hanging off the table.
// ALPHA puts the quad in the transparent pass (render_priority 1; it was drawn after the camera's ink quad until the
// edge pass was removed on 2026-11-29). The quad still depth-tests against the table's opaque pieces (rollers, frame).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D map_view : source_color, filter_linear;

void fragment() {
	ALBEDO = texture(map_view, SCREEN_UV).rgb;
	ALPHA = 1.0;
}
