shader_type canvas_item;
// Titre final du film d'entree : le meme decor calcule sous six lumieres (tools/pc/titre.py) ; on les additionne pour qu'une vraie lumiere glisse sur l'or
uniform sampler2D p0 : filter_linear_mipmap; uniform sampler2D p1 : filter_linear_mipmap; uniform sampler2D p2 : filter_linear_mipmap; uniform sampler2D p3 : filter_linear_mipmap; uniform sampler2D p4 : filter_linear_mipmap; uniform sampler2D p5 : filter_linear_mipmap;
uniform float t = 0.0; uniform float vue = 1.0;
vec3 li(sampler2D s, vec2 u) { return pow(texture(s, u).rgb, vec3(2.2)) * 2.0; }
float w(float i, float x) { float d = i - x; return exp(-d * d * 1.5); }
void fragment() {
	vec2 u = (UV - 0.5) / (1.0 + 0.012 * t) + 0.5; float x = mix(-1.6, 6.4, smoothstep(0.0, 2.6, t)); float po = smoothstep(1.5, 3.2, t); float x2 = mix(5.6, -1.0, smoothstep(3.2, 6.2, t));
	vec3 c = li(p0, u) * (0.10 * smoothstep(0.0, 0.6, t) + 0.80 * po); float a[5] = float[](0.0, 1.0, 2.0, 3.0, 4.0);
	c += li(p1, u) * (w(0.0, x) * 1.5 + 0.35 * po + w(0.0, x2) * 0.7 * po); c += li(p2, u) * (w(1.0, x) * 1.5 + 0.25 * po + w(1.0, x2) * 0.7 * po); c += li(p3, u) * (w(2.0, x) * 1.5 + 0.20 * po + w(2.0, x2) * 0.7 * po); c += li(p4, u) * (w(3.0, x) * 1.5 + 0.15 * po + w(3.0, x2) * 0.7 * po); c += li(p5, u) * (w(4.0, x) * 1.5 + 0.10 * po + w(4.0, x2) * 0.7 * po);
	c *= 0.85; c = clamp(c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14), 0.0, 1.0); vec2 q = UV - 0.5; c *= 1.0 - 0.75 * smoothstep(0.35, 0.85, length(q * vec2(1.0, 0.8)) * 1.35);
	COLOR = vec4(pow(c, vec3(1.0 / 2.2)), vue);
}
