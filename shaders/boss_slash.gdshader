shader_type spatial;
// Garis angin / tebasan tipis untuk serangan boss (lihat scripts/boss_fx.gd).
// Mesh membawa dua nilai di warna vertex: COLOR.r = posisi sepanjang garis (0..1),
// COLOR.g = posisi melintang (0..1). `progress` menggerakkan "kepala" tebasan,
// `trail` panjang ekor yang menyala di belakangnya, `fade` meredupkan semuanya.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.84, 0.28, 1.0);
uniform float progress : hint_range(0.0, 1.5) = 0.0;
uniform float trail : hint_range(0.05, 1.0) = 0.55;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.5, 4.0) = 1.6;

varying float v_along;
varying float v_across;

void vertex() {
	v_along = COLOR.r;
	v_across = COLOR.g;
}

void fragment() {
	float d = progress - v_along;
	float vis = d >= 0.0 ? clamp(1.0 - d / trail, 0.0, 1.0) : 0.0;
	float edge = clamp(1.0 - abs(v_across * 2.0 - 1.0), 0.0, 1.0);   // inti terang, tepi lembut (clamp: cegah NaN dari pow)
	float a = vis * pow(max(edge, 0.0001), 0.8) * fade;
	ALBEDO = mix(color.rgb, vec3(1.0), 0.35 * vis * edge) * intensity;
	ALPHA = a;
}
