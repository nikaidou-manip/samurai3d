shader_type spatial;
// Daun bergoyang tertiup angin. Dipasang otomatis oleh scripts/forest_setup.gd
// pada material daun (albedo texture & alpha asli dipertahankan).
render_mode cull_disabled, world_vertex_coords;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float alpha_cutoff : hint_range(0.0, 1.0) = 0.5;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float backlight : hint_range(0.0, 1.0) = 0.25;

group_uniforms wind;
uniform float wind_strength = 0.12;   // meter, simpangan maksimum di ujung pohon
uniform float wind_speed = 1.2;
uniform vec2 wind_direction = vec2(1.0, 0.35);
uniform float height_ref = 8.0;       // tinggi (m) di mana goyangan mencapai maksimum
uniform float flutter = 0.35;         // getar halus pada daun

void vertex() {
	// world_vertex_coords: VERTEX sudah dalam koordinat dunia
	vec3 origin = MODEL_MATRIX[3].xyz;
	float h = clamp((VERTEX.y - origin.y) / height_ref, 0.0, 1.0);
	float w = h * h;
	vec2 dir = normalize(wind_direction);

	float phase = TIME * wind_speed + dot(origin.xz, vec2(0.37, 0.53));
	float gust = sin(phase) * 0.6 + sin(phase * 2.3 + 1.7) * 0.4;
	float fl = sin(TIME * wind_speed * 6.0 + dot(VERTEX, vec3(2.1, 3.7, 1.3)));

	VERTEX.xz += dir * gust * wind_strength * w;
	VERTEX.xz += vec2(fl, cos(TIME * wind_speed * 5.0 + VERTEX.x * 3.1)) * wind_strength * flutter * 0.25 * w;
	VERTEX.y -= abs(gust) * wind_strength * 0.15 * w;
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV) * albedo_color;
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
	ROUGHNESS = roughness;
	BACKLIGHT = tex.rgb * backlight;
}
