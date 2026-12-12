// Crowd soldiers drawn from baked vertex animation textures (tools/bake_vat.py).
// Per instance: COLOR.rgb = tint, COLOR.a = hit flash.
// INSTANCE_CUSTOM = (frame row A, frame row B, blend A->B, flags) where flags = emission (0..1) + 2 if the weapon shows.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D vat_pos : filter_nearest;
uniform sampler2D vat_nrm : filter_nearest;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform int id_offset = 0;          // weapon surface vertices follow the body's in the texture
uniform bool is_weapon = false;
uniform float weapon_metal = 0.85;
uniform vec4 weapon_col : source_color = vec4(0.78, 0.8, 0.85, 1.0);
uniform vec4 glow_col : source_color = vec4(0.55, 0.7, 1.0, 1.0);

varying vec4 v_tint;
varying float v_emit;

void vertex() {
	int id = VERTEX_ID + id_offset;
	vec4 c = INSTANCE_CUSTOM;
	int ra = int(c.x + 0.5);
	int rb = int(c.y + 0.5);
	vec3 pa = texelFetch(vat_pos, ivec2(id, ra), 0).rgb;
	vec3 pb = texelFetch(vat_pos, ivec2(id, rb), 0).rgb;
	vec3 na = texelFetch(vat_nrm, ivec2(id, ra), 0).rgb * 2.0 - 1.0;
	vec3 nb = texelFetch(vat_nrm, ivec2(id, rb), 0).rgb * 2.0 - 1.0;
	VERTEX = mix(pa, pb, c.z);
	NORMAL = normalize(mix(na, nb, c.z));
	float flags = c.w;
	bool show_weapon = flags >= 1.5;
	v_emit = show_weapon ? flags - 2.0 : flags;
	if (is_weapon && !show_weapon) {
		VERTEX = vec3(0.0);
	}
	v_tint = COLOR;
}

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 base = is_weapon ? weapon_col.rgb : texture(albedo_tex, UV).rgb * v_tint.rgb;
	ALBEDO = base;
	METALLIC = is_weapon ? weapon_metal : 0.1;
	ROUGHNESS = is_weapon ? mix(0.8, 0.3, weapon_metal) : 0.75;
	RIM = 0.12;
	RIM_TINT = 0.4;
	EMISSION = glow_col.rgb * v_emit * 0.6 * (is_weapon ? 2.0 : 1.0) + vec3(v_tint.a * 1.2);
}
