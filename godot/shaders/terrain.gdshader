// Splat terrain: grass / forest floor / path / rock, blended by a painted mask and slope.
// Textures are CC0 from Poly Haven (albedo, normal GL, ARM).
shader_type spatial;
render_mode cull_back;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D splat : filter_linear;          // r = path, g = forest floor, b = veil rot
uniform float map_size = 380.0;
uniform float tile = 0.16;
uniform vec4 grass_tint : source_color = vec4(1.0);
uniform vec4 veil_color : source_color = vec4(0.8, 0.4, 1.0, 1.0);
uniform float veil_glow = 0.0;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Two scales of the same texture hide obvious tiling from the musou camera height.
vec4 tex2(sampler2D s, vec2 uv) {
	return mix(texture(s, uv), texture(s, uv * 0.23 + 0.37), 0.35);
}

void fragment() {
	vec2 uv = wpos.xz * tile;
	vec2 suv = wpos.xz / map_size + 0.5;
	vec4 m = texture(splat, suv);
	float slope = 1.0 - clamp((wnorm.y - 0.72) / 0.2, 0.0, 1.0);

	vec3 ga = tex2(grass_albedo, uv).rgb * grass_tint.rgb;
	vec3 fa = tex2(forest_albedo, uv).rgb;
	vec3 pa = tex2(path_albedo, uv * 1.3).rgb;
	vec3 ra = texture(rock_albedo, uv * 0.6).rgb;
	vec3 gn = texture(grass_normal, uv).rgb, fn = texture(forest_normal, uv).rgb;
	vec3 pn = texture(path_normal, uv * 1.3).rgb, rn = texture(rock_normal, uv * 0.6).rgb;
	vec3 garm = texture(grass_arm, uv).rgb, farm = texture(forest_arm, uv).rgb;
	vec3 parm = texture(path_arm, uv * 1.3).rgb, rarm = texture(rock_arm, uv * 0.6).rgb;

	vec3 alb = ga; vec3 nrm = gn; vec3 arm = garm;
	alb = mix(alb, fa, m.g); nrm = mix(nrm, fn, m.g); arm = mix(arm, farm, m.g);
	alb = mix(alb, pa, m.r); nrm = mix(nrm, pn, m.r); arm = mix(arm, parm, m.r);
	alb = mix(alb, ra, slope); nrm = mix(nrm, rn, slope); arm = mix(arm, rarm, slope);
	// Veil rot: desaturate and push toward the storm colour
	float rot = m.b;
	float lum = dot(alb, vec3(0.3, 0.59, 0.11));
	alb = mix(alb, mix(vec3(lum), veil_color.rgb * lum * 1.6, 0.45), rot * 0.7);

	ALBEDO = alb;
	NORMAL_MAP = nrm;
	AO = arm.r;
	ROUGHNESS = arm.g;
	METALLIC = 0.0;
	EMISSION = veil_color.rgb * rot * veil_glow * (0.5 + 0.5 * sin(TIME * 1.3 + wpos.x * 0.1));
}
