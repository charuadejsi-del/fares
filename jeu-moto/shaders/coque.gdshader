shader_type spatial;
// Enveloppe des immeubles : pignons, toit, acrotere, corniche, soubassement. CUSTOM0 = decalage en metres, UV2.x = matiere, UV2.y = part du soubassement.
global uniform float wet;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying vec3 wn;
varying flat float kind;
varying float ph;
void vertex() {
	float L = length(MODEL_MATRIX[0].xyz), H = length(MODEL_MATRIX[1].xyz), D = length(MODEL_MATRIX[2].xyz); vec3 o = CUSTOM0.xyz;
	o.y -= UV2.y * COLOR.a; ph = VERTEX.y * H + o.y; VERTEX += o / vec3(L, H, D); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); kind = UV2.x;
}
void fragment() {
	vec2 uv = abs(wn.y) > 0.6 ? wp.xz : vec2(dot(wp.xz, vec2(-wn.z, wn.x)), wp.y);
	vec3 t = texture(tex, uv * 0.22).rgb; float g = texture(noise, uv * vec2(0.045, 0.03)).r, s = texture(noise, vec2(uv.x * 0.42, uv.y * 0.028)).r;
	vec3 base = kind < 0.5 ? vec3(0.66, 0.62, 0.54) : kind < 1.5 ? vec3(0.40, 0.365, 0.33) : kind < 2.5 ? vec3(0.72, 0.69, 0.63) : vec3(0.43, 0.41, 0.375);   // pignon, toit, corniche, soubassement
	vec3 c = base * mix(0.72, 1.22, t.g) * mix(0.72, 1.10, g) * (1.0 - 0.34 * smoothstep(0.50, 0.75, s) * float(abs(wn.y) < 0.6));
	if (kind > 2.5) { vec2 q = vec2(uv.x / 0.9 + floor(uv.y / 0.42) * 0.5, uv.y / 0.42); vec2 f = abs(fract(q) - 0.5); c *= 1.0 - 0.35 * smoothstep(0.47, 0.5, max(f.x * 0.98, f.y)); }
	ALBEDO = c * COLOR.rgb * mix(1.0, 0.7, wet); ROUGHNESS = mix(0.92, 0.5, wet); SPECULAR = 0.25;
	AO = mix(0.6, 1.0, smoothstep(-0.2, 1.4, ph)); AO_LIGHT_AFFECT = 0.2;
}
