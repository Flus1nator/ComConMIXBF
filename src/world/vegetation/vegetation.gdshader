shader_type spatial;
// Vegetation (AP 4.5): Grundfarbe mit Instanzfarbe variiert, Windbewegung nach Höhe gewichtet.
render_mode cull_disabled, diffuse_burley;

uniform vec3 albedo : source_color = vec3(0.24, 0.36, 0.11);
uniform float wind_strength = 0.1;
uniform float wind_speed = 1.3;

varying float base_height;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * wind_speed + world.x * 0.21 + world.z * 0.17)
		+ 0.4 * sin(TIME * wind_speed * 2.3 + world.z * 0.5);
	base_height = VERTEX.y;
	float weight = max(VERTEX.y, 0.0);
	VERTEX.x += sway * wind_strength * weight;
	VERTEX.z += sway * wind_strength * 0.5 * weight;
}

void fragment() {
	// Unten dunkler (Eigenschatten), Instanzfarbe für natürliche Abweichungen.
	ALBEDO = albedo * COLOR.rgb * mix(0.6, 1.1, clamp(base_height / 0.5, 0.0, 1.0));
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.15, 0.2, 0.05);
}
