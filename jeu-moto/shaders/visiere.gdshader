shader_type canvas_item;
// gouttes sur la visiere, vue pilote seulement : elles glissent avec la vitesse
uniform sampler2D ecran : hint_screen_texture, filter_linear;
uniform float q = 0.0;      // quantite d'eau
uniform float t = 0.0;      // avance des gouttes (depend de la vitesse)
uniform float asp = 1.78;
uniform float forte = 1.0;
float hs(vec2 p) { vec3 a = fract(vec3(p.xyx) * 0.1031); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
vec3 goutte(vec2 uv, float n, float v) {      // decalage, presence
	vec2 g = uv * vec2(n * asp, n); g.y -= t * v; vec2 id = floor(g); vec2 f = fract(g) - 0.5; float h = hs(id + n); if (h > q * 0.62) return vec3(0.0);
	vec2 c = (vec2(hs(id + 3.1), hs(id + 7.7)) - 0.5) * 0.55; vec2 d = (f - c) * vec2(1.0, 0.82); float r = 0.09 + 0.16 * hs(id + 1.7); float m = smoothstep(r, r * 0.55, length(d)); return vec3(d / r * m, m);
}
void fragment() {
	vec3 a = goutte(UV, 9.0, 0.55) + goutte(UV + 0.37, 17.0, 0.25) + goutte(UV + 0.71, 31.0, 0.0) * 0.7; float bord = smoothstep(0.18, 0.62, distance(UV, vec2(0.5, 0.52)));      // le centre reste lisible
	float k = clamp(a.z, 0.0, 1.0) * mix(0.35, 1.0, bord) * forte; vec2 u = SCREEN_UV - a.xy * vec2(0.030 / asp, 0.030) * k; vec3 c = textureLod(ecran, u, 0.0).rgb;
	COLOR = vec4(c * (1.0 + 0.16 * k * (a.y + 0.3)), k);
}
