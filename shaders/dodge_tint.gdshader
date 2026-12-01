shader_type canvas_item;
// Efek layar "perfect dodge" ala ZZZ: dingin kebiruan, warna agak pudar,
// kontras naik, tepi layar gelap kebiruan, dan sedikit pecah warna (chromatic).
// `intensity` 0..1 digerakkan oleh scripts/dodge_tint.gd.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.30, 0.62, 1.0);
uniform float desaturate : hint_range(0.0, 1.0) = 0.55;
uniform float contrast : hint_range(0.5, 2.0) = 1.12;
uniform float vignette : hint_range(0.0, 1.0) = 0.7;
uniform float aberration : hint_range(0.0, 0.02) = 0.004;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float dist = length(c);

	// pecah warna tipis, makin kuat ke tepi layar
	vec2 off = c * aberration * intensity * (0.6 + dist * 3.0);
	vec3 col = vec3(
		texture(screen_tex, uv + off).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - off).b);

	// pudarkan warna lalu tint biru dingin (bayangan jadi biru, terang tetap terang)
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), desaturate * intensity);
	vec3 cool = col * mix(vec3(1.0), tint * 1.3, 0.45) + tint * 0.05 * (1.0 - lum);
	col = mix(col, cool, intensity);

	// kontras
	col = (col - 0.5) * mix(1.0, contrast, intensity) + 0.5;

	// tepi layar gelap kebiruan
	float vig = smoothstep(0.30, 0.85, dist * 1.25);
	col = mix(col, col * tint * 0.55, vig * vignette * intensity);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
