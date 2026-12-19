shader_type spatial;
// Gelände-Shader (AP 4.4): überblendet Gras, trockenes Gras, Erde und Fels nach Steigung,
// Höhe und Rauschen in Weltkoordinaten, damit Kacheln nicht sichtbar werden.
// Farben gedeckt-oliv und staubig (Bildstimmung v0.7).
// Mit use_textures = true werden echte Albedo-Texturen (CC0, assets/textures) statt der Grundfarben genutzt.

render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_color : source_color = vec3(0.19, 0.24, 0.10);
uniform vec3 grass_light_color : source_color = vec3(0.33, 0.35, 0.17);
uniform vec3 dry_color : source_color = vec3(0.50, 0.44, 0.28);
uniform vec3 dirt_color : source_color = vec3(0.35, 0.28, 0.19);
uniform vec3 rock_color : source_color = vec3(0.42, 0.40, 0.36);
uniform vec3 snow_color : source_color = vec3(0.86, 0.88, 0.92);
uniform float snow_height = 9999.0;
uniform float rock_slope_start = 0.22;
uniform float rock_slope_end = 0.40;
uniform float macro_scale = 0.012;
uniform float detail_scale = 0.35;
uniform float texture_scale = 0.25;
uniform bool use_textures = false;
uniform sampler2D grass_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D dirt_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D rock_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float total = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		total += value_noise(p) * amp;
		p *= 2.03;
		amp *= 0.5;
	}
	return total;
}

vec3 triplanar(sampler2D tex, vec3 pos, vec3 normal) {
	vec3 w = pow(abs(normal), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(tex, pos.zy * texture_scale).rgb * w.x
		+ texture(tex, pos.xz * texture_scale).rgb * w.y
		+ texture(tex, pos.xy * texture_scale).rgb * w.z;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float macro = fbm(world_pos.xz * macro_scale);
	float detail = fbm(world_pos.xz * detail_scale);
	float patches = fbm(world_pos.xz * macro_scale * 3.1 + 17.0);
	float slope = 1.0 - clamp(world_normal.y, 0.0, 1.0);

	vec3 grass = mix(grass_color, grass_light_color, smoothstep(0.35, 0.7, macro));
	vec3 dirt = dirt_color;
	vec3 rock = rock_color * (0.8 + 0.4 * detail);
	if (use_textures) {
		grass *= triplanar(grass_texture, world_pos, world_normal) * 2.0;
		dirt = triplanar(dirt_texture, world_pos, world_normal);
		rock = triplanar(rock_texture, world_pos, world_normal);
	}
	vec3 color = mix(grass, dry_color, smoothstep(0.55, 0.75, patches) * 0.7);
	color = mix(color, dirt, smoothstep(0.62, 0.8, detail * 0.6 + patches * 0.5) * 0.8);
	// Höher gelegene Flächen werden trockener und steiniger.
	color = mix(color, dry_color, smoothstep(14.0, 30.0, world_pos.y) * 0.5);
	color = mix(color, rock, smoothstep(rock_slope_start, rock_slope_end, slope + (detail - 0.5) * 0.12));
	color *= 0.88 + 0.24 * detail;
	// Schnee auf hohen, nicht zu steilen Flächen.
	float snow = smoothstep(snow_height, snow_height + 8.0, world_pos.y + (macro - 0.5) * 10.0) * (1.0 - smoothstep(0.35, 0.6, slope));
	color = mix(color, snow_color * (0.92 + 0.08 * detail), snow);

	ALBEDO = color;
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
