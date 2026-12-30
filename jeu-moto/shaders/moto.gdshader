shader_type spatial;
render_mode cull_disabled;
// Motos : couleur par sommet ou texture, peinture au choix, vernis, feux
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float use_tex = 0.0;
uniform float use_n = 0.0;
uniform float use_paint = 0.0;
uniform vec3 paint : source_color = vec3(0.1);
uniform float rough = 0.5;
uniform float metal = 0.0;
uniform float coat = 0.0;
uniform float lamp = 0.0;      // 1 : feux (avant blanc, arriere rouge)
uniform float cut = 0.0;       // 1 : texture percee (disques)
uniform float y0 = 0.0;        // hauteur du noeud (roues) : l'ombre du sol depend de la hauteur reelle
uniform float head_e = 0.4;
uniform float tail_e = 0.7;
global uniform float wet;
varying vec3 lp;
float fold(vec3 n) { vec3 a = dFdx(n); vec3 b = dFdy(n); return min(dot(a, a) + dot(b, b), 1.0); }
float soft(float r, float k) { float a = r * r; return sqrt(sqrt(a * a + min(k * 0.55, 0.20))); }
void vertex() { lp = VERTEX; }
void fragment() {
	vec4 t = texture(tex, UV); vec3 vc = pow(COLOR.rgb, vec3(2.2));
	if (cut > 0.5 && t.a < 0.4) discard;
	vec3 c = mix(vc, t.rgb, use_tex); float r = mix(UV.x, rough, use_tex); float m = mix(UV.y, metal * smoothstep(0.10, 0.42, dot(t.rgb, vec3(0.333))), use_tex);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	c = mix(c, mix(paint, paint * 1.3 + 0.006, fr * 0.5), use_paint);
	float y = lp.y + y0; float d = smoothstep(0.40, 0.05, y) * 0.08; float k = fold(NORMAL);
	ALBEDO = mix(c, vec3(0.10, 0.09, 0.075), d); METALLIC = m * (1.0 - d); SPECULAR = mix(0.5, 0.12, smoothstep(0.45, 0.85, r)); AO = mix(1.0, 0.30, smoothstep(0.75, 0.05, y)); AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = soft(r * mix(1.0, 0.7, wet), k); float ct = coat * (1.0 - smoothstep(0.05, 0.5, k)); CLEARCOAT = ct; CLEARCOAT_ROUGHNESS = soft(0.05, k);
	if (use_n > 0.5) NORMAL_MAP = texture(nrm, UV).xyz;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float red = step(0.0, lp.z);
	EMISSION = lamp * mix(c * head_e, vec3(1.0, 0.05, 0.03) * max(c.r, 0.25) * tail_e, red);
}
