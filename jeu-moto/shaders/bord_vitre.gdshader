shader_type spatial;
render_mode cull_disabled;
// Lunette arriere : bord noir cuit dans le verre (points qui s'espacent vers le centre) et fils du degivrage. Maillage : tools/pc/vitres.py
// UV.x : distance au contour (m) ; UV.y : distance au bas ; UV2.x : distance au haut
varying vec3 mp;
void vertex() { mp = VERTEX; }
void fragment() {
	float d = min(UV.x - 0.042, min(UV.y - 0.082, UV2.x - 0.046)); float dist = -VERTEX.z; float noir = 1.0;
	if (d > 0.0) {
		float s = 0.0052; vec2 q = mp.xy / s; q.x += 0.5 * step(1.0, mod(floor(q.y), 2.0)); vec2 c = fract(q) - 0.5; float r = 0.62 * (1.0 - d / 0.020); noir = d < 0.020 && length(c) < r ? 1.0 : 0.0;
		if (d > 0.006 && dist < 5.0) { float y = mod(UV.y, 0.031); float e = max(0.0007, fwidth(UV.y) * 0.45); if (abs(y - 0.0155) < e) noir = 2.0; }      // fils chauffants
	}
	if (noir < 0.5) discard;
	ALBEDO = noir > 1.5 ? vec3(0.030, 0.016, 0.010) : vec3(0.006); ROUGHNESS = noir > 1.5 ? 0.6 : 0.42; SPECULAR = FRONT_FACING ? 0.35 : 0.2; METALLIC = 0.0;
}
