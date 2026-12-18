shader_type spatial;
// Wasser (AP 4.6): animierte Wellen, Fresnel-Spiegelung, Uferschaum und weicher,
// unregelmäßiger Rand, damit die Fläche nicht rechteckig wirkt. Der Schaum entsteht dort, wo der Grund
// dicht unter der Oberfläche liegt (Tiefenpuffer), also am echten Ufer. Flussabschnitte, die aneinander
// stoßen, schalten den Rechteckrand ab (soft_edges = false), damit keine Nähte sichtbar sind.
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec2 size = vec2(20.0, 14.0);
uniform vec3 deep_color : source_color = vec3(0.03, 0.10, 0.12);
uniform vec3 shallow_color : source_color = vec3(0.10, 0.22, 0.20);
uniform vec3 foam_color : source_color = vec3(0.75, 0.78, 0.74);
uniform float wave_height = 0.04;
uniform float wave_speed = 0.8;
uniform float edge_width = 1.6;
uniform bool soft_edges = true;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

varying vec3 world_pos;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float waves(vec2 p, float t) {
	return sin(p.x * 0.9 + t) * 0.5 + sin(p.y * 1.3 - t * 1.2) * 0.3 + sin((p.x + p.y) * 2.1 + t * 1.7) * 0.2;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	VERTEX.y += waves(world_pos.xz, t) * wave_height;
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 p = world_pos.xz;
	float e = 0.15;
	float dx = waves(p + vec2(e, 0.0), t) - waves(p - vec2(e, 0.0), t);
	float dz = waves(p + vec2(0.0, e), t) - waves(p - vec2(0.0, e), t);
	float ripple = value_noise(p * 1.7 + vec2(t * 0.6, t * 0.4)) - 0.5;
	vec3 n_world = normalize(vec3(-dx * 0.35 + ripple * 0.12, 1.0, -dz * 0.35 + ripple * 0.12));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// Abstand zum Rand (in Metern), mit Rauschen ausgefranst.
	vec2 local = (UV - 0.5) * size;
	vec2 edge = size * 0.5 - abs(local);
	float border = soft_edges ? min(edge.x, edge.y) - value_noise(p * 0.35) * edge_width : 1000.0;
	// Wassertiefe entlang des Blickstrahls aus dem Tiefenpuffer.
	float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
#endif
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float below = VERTEX.z - scene_view.z / scene_view.w;
	float depth_shore = clamp(below / (edge_width * 1.5), 0.0, 1.0);
	float shore = min(clamp(border / edge_width, 0.0, 1.0), depth_shore);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 color = mix(shallow_color, deep_color, shore);
	float foam = (1.0 - smoothstep(0.0, 0.35, shore)) * step(0.45, value_noise(p * 3.0 + t));
	color = mix(color, foam_color, foam * 0.6);
	ALBEDO = color;
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ALPHA = clamp(0.55 + shore * 0.4 + fresnel * 0.3, 0.0, 0.96) * smoothstep(-0.2, 0.25, border)
		* smoothstep(0.0, 0.25, below);
}
