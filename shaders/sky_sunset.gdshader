shader_type sky;
// Langit sunset prosedural: gradient, matahari (ikut arah DirectionalLight3D "Sun"),
// awan bergerak, dan glow di sisi matahari. Tanpa texture, semua dihitung di shader.

group_uniforms colors;
uniform vec3 zenith_color : source_color = vec3(0.07, 0.12, 0.30);
uniform vec3 mid_color : source_color = vec3(0.42, 0.28, 0.45);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.50, 0.22);
uniform vec3 ground_color : source_color = vec3(0.16, 0.10, 0.09);

group_uniforms sun;
uniform vec3 sun_color : source_color = vec3(1.0, 0.68, 0.36);
uniform float sun_radius_deg : hint_range(0.2, 6.0) = 1.6;
uniform float sun_intensity : hint_range(0.0, 20.0) = 9.0;
uniform float sun_glow : hint_range(0.0, 3.0) = 1.0;
// dipakai kalau tidak ada DirectionalLight3D yang memengaruhi langit
uniform vec3 fallback_sun_dir = vec3(0.45, 0.22, 0.86);

group_uniforms clouds;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.52;
uniform float cloud_scale : hint_range(0.2, 6.0) = 1.6;
uniform float cloud_speed : hint_range(0.0, 0.2) = 0.012;
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.62, 0.42);
uniform vec3 cloud_shadow_color : source_color = vec3(0.30, 0.20, 0.34);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;
	float up = clamp(y, 0.0, 1.0);

	vec3 sun_dir = normalize(fallback_sun_dir);
	if (LIGHT0_ENABLED) {
		sun_dir = normalize(LIGHT0_DIRECTION);
	}
	float sd = dot(dir, sun_dir);

	// gradient langit: oranye di horizon -> ungu -> biru tua di atas
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.28, up));
	col = mix(col, zenith_color, smoothstep(0.12, 0.85, up));

	// sisi yang menghadap matahari lebih terang dan kuning
	float toward = pow(max(sd, 0.0), 3.0);
	col += sun_color * toward * 0.55 * (1.0 - smoothstep(0.0, 0.55, up)) * sun_glow;
	// halo lebar di sekitar matahari
	float ang = acos(clamp(sd, -1.0, 1.0));
	col += sun_color * exp(-ang * 5.0) * 0.45 * sun_glow;

	// awan (dilewati di pass cubemap supaya ambient light tidak berkedip)
	if (!AT_CUBEMAP_PASS && y > 0.0) {
		float t = TIME * cloud_speed;
		vec2 uv = dir.xz / (y + 0.18) * cloud_scale + vec2(t, t * 0.35);
		float n = fbm(uv);
		float dens = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + 0.28, n);
		// pencahayaan semu: bandingkan densitas dengan titik yang digeser ke arah matahari
		float n2 = fbm(uv + sun_dir.xz * 0.12);
		float lit = clamp((n - n2) * 3.5 + 0.55, 0.0, 1.0);
		vec3 ccol = mix(cloud_shadow_color, cloud_lit_color, lit);
		ccol += sun_color * pow(max(sd, 0.0), 6.0) * 0.6 * (1.0 - dens * 0.5);
		float fade = smoothstep(0.0, 0.22, y);
		col = mix(col, ccol, dens * fade * 0.92);
	}

	// matahari (HDR supaya kena glow/bloom)
	float disc = 1.0 - smoothstep(radians(sun_radius_deg) * 0.85, radians(sun_radius_deg), ang);
	col += sun_color * disc * sun_intensity * smoothstep(-0.05, 0.02, y);

	// di bawah horizon: tanah gelap kecokelatan
	float below = smoothstep(0.0, -0.18, y);
	col = mix(col, ground_color, below);

	COLOR = col;
}
