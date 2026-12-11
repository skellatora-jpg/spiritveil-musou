// Inverted-hull outline for the anime look on heroes, officers and bosses.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, skip_vertex_transform;
uniform vec4 outline_color : source_color = vec4(0.08, 0.05, 0.1, 1.0);
uniform float thickness = 0.012;
void vertex() {
	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// keep the line roughly constant on screen, a little thicker up close
	float d = clamp(-view_pos.z, 1.0, 40.0);
	view_pos.xyz += n * thickness * mix(1.0, 3.0, d / 40.0);
	VERTEX = view_pos.xyz;
	NORMAL = n;
}
void fragment() {
	ALBEDO = outline_color.rgb;
}
