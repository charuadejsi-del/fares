shader_type spatial;
render_mode cull_back;
// Ville lointaine : un volume par ilot, efface la ou la vraie ville est chargee. UV = (metres le long, metres sous le toit) ; UV2.x = tuile.
global uniform float night;
uniform sampler2DArray tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D charge : filter_nearest, repeat_disable;       // 1 = tuile affichee en detail
uniform vec2 dim = vec2(61.0, 40.0);
varying vec3 wp;
varying flat float hs;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV2.x > -0.5) { ivec2 i = ivec2(int(mod(UV2.x + 0.5, dim.x)), int(floor((UV2.x + 0.5) / dim.x))); if (texelFetch(charge, i, 0).r > 0.5) VERTEX = vec3(0.0, -300.0, 0.0); }
}
void fragment() {
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX))); NORMAL = dot(n, VIEW) < 0.0 ? -n : n; float r = h1(floor(wp.xz / 9.0));
	vec3 c;
	if (UV.y < -0.5) c = vec3(0.40, 0.365, 0.33) * mix(0.8, 1.15, h1(floor(wp.xz / 11.0)));
	else { float b = floor(UV.x / 8.6), s = h1(vec2(b, floor(wp.x / 60.0) + floor(wp.z / 60.0) * 3.0)); float st = floor(s * 5.99); float v = fract(UV.y / 13.0); c = texture(tex, vec3(UV.x / 8.6, (128.0 + v * 1536.0) / 2048.0, st)).rgb * mix(0.78, 1.02, h1(vec2(s, 2.0))); }
	ALBEDO = c; ROUGHNESS = 0.9; SPECULAR = 0.2;
	vec2 w = floor(vec2(UV.x / 2.9, UV.y / 3.25)); EMISSION = UV.y < -0.5 ? vec3(0.0) : vec3(1.0, 0.62, 0.28) * step(0.72, h1(w + floor(wp.xz / 40.0))) * step(0.3, fract(UV.x / 2.9)) * step(0.35, fract(UV.y / 3.25)) * night * 0.35;
}
