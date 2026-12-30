shader_type spatial;
// Enseignes : 32 textes (2 colonnes x 16 lignes), eclairees la nuit. CUSTOM.x = numero, UV2.x = face du caisson.
global uniform float night;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
varying flat float n;
varying flat float fc;
varying flat float rd;
void vertex() { n = INSTANCE_CUSTOM.x; rd = INSTANCE_CUSTOM.y; fc = floor(UV2.x + 0.5); }
void fragment() {
	vec2 o = vec2(mod(n, 2.0) * 0.5, floor(n / 2.0) / 16.0); vec2 uv = fc < 0.5 ? o + vec2(UV.x * 0.5, UV.y / 16.0) : o + vec2(0.003, 0.02 / 16.0);
	vec3 c = fc < 0.5 ? textureGrad(tex, uv, dFdx(UV) * vec2(0.5, 0.0625), dFdy(UV) * vec2(0.5, 0.0625)).rgb : textureLod(tex, uv, 0.0).rgb * 0.6;
	ALBEDO = c * 0.85; ROUGHNESS = 0.55; SPECULAR = 0.35; EMISSION = c * night * (fc < 0.5 ? 1.5 : 0.2) * step(0.22, rd);
}
