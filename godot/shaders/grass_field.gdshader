// Camera-following grass field. Blade positions are a fixed grid in the MultiMesh; the node snaps
// to the grid around the camera and this shader lifts each blade onto the terrain heightmap,
// hides it on paths/steep ground, and fades it out toward the edge of the patch.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D heightmap : filter_nearest;  // raw heights (RF), same grid as the terrain; filtered by hand below (WebGL cannot filter float textures)
uniform sampler2D splat : filter_linear;       // r = path, g = forest floor, b = veil rot
uniform float map_size = 380.0;
uniform float radius = 34.0;
uniform vec4 base_col : source_color = vec4(0.17, 0.22, 0.09, 1.0);
uniform vec4 tip_col : source_color = vec4(0.55, 0.62, 0.3, 1.0);
uniform vec4 rot_col : source_color = vec4(0.62, 0.58, 0.72, 1.0);
uniform float wind = 0.18;
uniform float spacing = 0.24;
uniform float height_mul = 1.0;
uniform float density = 0.92;     // fraction of grid points that grow a blade

varying float v_h;
varying float v_rot;
varying float v_var;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float height(vec2 uv) {
	vec2 sz = vec2(textureSize(heightmap, 0));
	vec2 f = uv * sz - 0.5;
	ivec2 i = ivec2(floor(f));
	vec2 t = fract(f);
	ivec2 m = ivec2(sz) - 1;
	float a = texelFetch(heightmap, clamp(i, ivec2(0), m), 0).r;
	float b = texelFetch(heightmap, clamp(i + ivec2(1, 0), ivec2(0), m), 0).r;
	float c = texelFetch(heightmap, clamp(i + ivec2(0, 1), ivec2(0), m), 0).r;
	float d = texelFetch(heightmap, clamp(i + ivec2(1, 1), ivec2(0), m), 0).r;
	return mix(mix(a, b, t.x), mix(c, d, t.x), t.y);
}

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Key everything off the integer grid cell, not the float position: the patch snaps around the
	// camera, so a blade at a given spot must look identical whichever instance happens to draw it.
	vec2 cell = round(origin.xz / spacing);
	vec2 key = mod(cell, 4096.0) * 0.0137 + floor(cell / 4096.0) * 0.731;
	origin.xz = cell * spacing;
	vec2 jitter = vec2(hash(key), hash(key.yx + 3.1)) - 0.5;
	float ang = hash(key + 17.3) * 6.2831;
	origin.xz += jitter * spacing * 2.2;
	vec2 uv = origin.xz / map_size + 0.5;
	float h = height(uv);
	vec4 m = texture(splat, uv);
	float e = 1.5 / 192.0;
	float hx = height(uv + vec2(e, 0.0)) - height(uv - vec2(e, 0.0));
	float hz = height(uv + vec2(0.0, e)) - height(uv - vec2(0.0, e));
	float slope = length(vec2(hx, hz)) / (2.0 * map_size / 192.0);
	float d = length(origin.xz - NODE_POSITION_WORLD.xz);
	float keep = (1.0 - smoothstep(0.35, 0.6, m.r)) * (1.0 - smoothstep(0.7, 1.1, slope)) * (1.0 - smoothstep(radius * 0.7, radius, d));
	keep *= step(1.0 - density, hash(key * 1.7 + 0.37));    // gaps so it isn't a carpet
	// patchy meadow: low-frequency clumping so the field has tufts and bare spots
	float patch = sin(origin.x * 0.21 + sin(origin.z * 0.17) * 2.0) * sin(origin.z * 0.23 + sin(origin.x * 0.13) * 2.0);
	keep *= smoothstep(-0.75, -0.2, patch);
	float s = keep * mix(0.55, 1.45, hash(key + 9.0)) * mix(1.0, 0.55, m.g) * height_mul;
	v_h = UV.y;
	v_rot = m.b;
	v_var = hash(key + 5.0);
	vec3 p = VERTEX * s;
	p.xz = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * p.xz;
	float sway = sin(TIME * 1.8 + origin.x * 0.35 + origin.z * 0.27) + 0.35 * sin(TIME * 3.3 + origin.x * 1.1);
	p.x += sway * wind * UV.y * UV.y;
	p.z += sway * wind * 0.5 * UV.y * UV.y;
	// VERTEX is in the instance's local space: move from the instance's own spot to the keyed one
	vec3 inst = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	p.xz += origin.xz - inst.xz;
	VERTEX = p;
	VERTEX.y += h - inst.y;
}

void fragment() {
	vec3 c = mix(base_col.rgb, tip_col.rgb, v_h);
	c *= mix(0.8, 1.15, v_var);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, rot_col.rgb * lum * 1.7, v_rot * 0.65);
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.35, 0.4, 0.2) * v_h;
	AO = mix(0.4, 1.0, v_h);
	AO_LIGHT_AFFECT = 0.6;
}
