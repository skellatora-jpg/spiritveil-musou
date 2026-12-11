// Untextured Meshy weapon props: handle material below split_y, metal above, optional edge glow.
shader_type spatial;
uniform float split_y = 0.1;
uniform float split_band = 0.0;      // >0: also use the handle material for |y| < band (bow grip)
uniform vec4 handle_col : source_color = vec4(0.25, 0.17, 0.11, 1.0);
uniform vec4 metal_col : source_color = vec4(0.6, 0.62, 0.66, 1.0);
uniform float metal_metallic = 0.85;
uniform float metal_rough = 0.3;
uniform vec4 glow_col : source_color = vec4(0.6, 0.8, 1.0, 1.0);
uniform float glow = 0.0;
varying float vy;
void vertex() { vy = VERTEX.y; }
void fragment() {
	bool handle = vy < split_y || (split_band > 0.0 && abs(vy) < split_band);
	ALBEDO = handle ? handle_col.rgb : metal_col.rgb;
	METALLIC = handle ? 0.0 : metal_metallic;
	ROUGHNESS = handle ? 0.8 : metal_rough;
	RIM = 0.3;
	EMISSION = handle ? vec3(0.0) : glow_col.rgb * glow * (0.6 + 0.4 * sin(TIME * 2.0 + vy * 6.0));
}
