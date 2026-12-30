shader_type spatial;
// Facade PC : vrai relief (fenetres, loggias, arcades en retrait) par marche de rayon, avec ombre du soleil dans les creux.
global uniform float night;
global uniform float wet;
global uniform vec3 sun_dir;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D msk : repeat_enable, filter_linear_mipmap;
uniform sampler2D hgt : repeat_enable, filter_nearest;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 cells = vec2(5.0, 3.0);
uniform vec2 size = vec2(13.5, 10.4);     // metres couverts par l'image
uniform float white = 0.0;
uniform vec3 plain : source_color = vec3(0.80, 0.77, 0.70);
varying vec3 wp;
varying float shade;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
const float DMAX = 0.55;
void fragment() {
	float side = 0.0; vec2 uv = UV; vec2 dx = dFdx(UV), dy = dFdy(UV); float d = 0.0; shade = 1.0; float dist = -VERTEX.z;
	if (dist < 90.0) {
		vec3 v = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.12));
		vec2 st = vec2(-v.x, v.y) / v.z / size * DMAX; float n = mix(30.0, 10.0, smoothstep(20.0, 90.0, dist)); float s = 1.0 / n; float z = 0.0; float hv = textureLod(hgt, uv, 0.0).r;
		for (int i = 0; i < 30 && z < hv; i++) { z += s; hv = textureLod(hgt, UV + st * z, 0.0).r; if (float(i) > n) break; }
		float a = max(z - s, 0.0), b = z;
		if (z > 0.0) for (int i = 0; i < 5; i++) { float m = (a + b) * 0.5; if (textureLod(hgt, UV + st * m, 0.0).r > m) a = m; else b = m; }
		d = min(a, 1.0); uv = UV + st * d; side = z > 0.0 ? smoothstep(0.03, 0.06, b - textureLod(hgt, UV + st * b, 0.0).r) : 0.0;
		if (d > 0.02 && dist < 70.0) {
			vec3 L = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz; vec3 l = vec3(dot(L, TANGENT), dot(L, BINORMAL), dot(L, NORMAL));
			if (l.z > 0.02) { vec2 ls = vec2(l.x, -l.y) / l.z / size * DMAX; for (int i = 1; i <= 9; i++) { float k = d * (1.0 - float(i) / 9.5); if (textureLod(hgt, uv + ls * (d - k), 0.0).r < k - 0.03) { shade = 0.0; break; } } }
		}
	}
	vec3 c = textureGrad(tex, uv, dx, dy).rgb;
	c = mix(c, plain * mix(0.72, 1.0, texture(noise, vec2(wp.x + wp.z, wp.y) * 0.3).r), side);
	float m = textureGrad(msk, uv, dx, dy).r;
	float lu = dot(c, vec3(0.30, 0.55, 0.15));
	float wl = white * smoothstep(0.16, 0.42, lu) * smoothstep(-0.02, 0.05, c.r - c.b) * (1.0 - m);
	c = mix(c, pow(lu, 0.72) * vec3(0.90, 0.865, 0.81), wl);
	float g1 = texture(noise, vec2(wp.x + wp.z, wp.y * 0.35) * 0.045).r, g2 = texture(noise, vec2((wp.x + wp.z) * 0.42, wp.y * 0.03)).r;
	c *= mix(0.80, 1.06, g1) * (1.0 - 0.26 * smoothstep(0.55, 0.78, g2));
	vec2 id = floor(uv * cells + 0.001) + UV2; float r = h(id);
	ALBEDO = c * COLOR.rgb * mix(1.0, 0.82, wet * (1.0 - m));
	NORMAL_MAP = textureGrad(nrm, uv, dx, dy).rgb; NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = mix(mix(0.9, 0.6, wet), 0.10, m); SPECULAR = mix(0.25, 0.75, m);
	AO = 1.0 - 0.42 * smoothstep(0.0, 0.9, d); AO_LIGHT_AFFECT = 0.0;
	vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(0.85, 0.9, 1.0), step(0.86, h(id + 7.0)));
	float mb = smoothstep(0.25, 0.75, textureGrad(msk, uv, dx * 6.0 + vec2(0.012, 0.0), dy * 6.0 + vec2(0.0, 0.012)).r); vec3 cb = textureGrad(tex, uv, dx * 3.0 + vec2(0.004, 0.0), dy * 3.0 + vec2(0.0, 0.004)).rgb;
	EMISSION = warm * (0.25 + mix(c, cb, 0.6) * 1.6) * mb * step(0.52, r) * (0.5 + r) * night * 1.6;
}
void light() {
	float nl = max(dot(NORMAL, LIGHT), 0.0); float sh = LIGHT_IS_DIRECTIONAL ? shade : 1.0;
	DIFFUSE_LIGHT += nl * ATTENUATION * sh * LIGHT_COLOR / PI;
	vec3 H = normalize(LIGHT + VIEW); float a = ROUGHNESS * ROUGHNESS; float nh = max(dot(NORMAL, H), 0.0); float dn = nh * nh * (a * a - 1.0) + 1.0;
	SPECULAR_LIGHT += min(a * a / (PI * dn * dn), 40.0) * 0.04 * nl * ATTENUATION * sh * LIGHT_COLOR * SPECULAR_AMOUNT;
}
