shader_type sky;
// Ciel continu : trois ciels photographies (jour, soleil bas, nuit) et un ciel couvert, fondus selon la hauteur du soleil. Le halo du couchant suit le soleil.
uniform sampler2D jour : source_color, filter_linear, repeat_enable;
uniform sampler2D soir : source_color, filter_linear, repeat_enable;
uniform sampler2D nuit_ : source_color, filter_linear, repeat_enable;
uniform sampler2D couvert : source_color, filter_linear, repeat_enable;
uniform vec3 w = vec3(1.0, 0.0, 0.0);      // part de chaque ciel
uniform float nu = 0.0;                     // couverture nuageuse
uniform float az = 0.0;                     // azimut du soleil, en tours
uniform float elev = 40.0;                  // hauteur du soleil, en degres
uniform vec3 sdir = vec3(0.0, 1.0, 0.0);
uniform vec3 scol = vec3(1.0);
uniform float disque = 1.0;
uniform float fonce = 1.0;                  // le ciel du soir s'assombrit quand le soleil est passe sous l'horizon
uniform vec3 teinte = vec3(1.0);
uniform float amb_sat = 0.35;
uniform float amb_gain = 1.0;
uniform vec3 amb_tint : source_color = vec3(1.0);
uniform float derive = 0.0;                 // les nuages avancent lentement, en tours
uniform float ville = 0.0;                  // lueur de la ville au ras de l'horizon, la nuit
uniform float gris = 1.0;                   // luminosite du ciel couvert
void sky() {
	vec3 c = vec3(0.0); vec2 q = SKY_COORDS;
	if (w.x > 0.001) c += texture(jour, vec2(q.x + derive, q.y)).rgb * w.x;
	if (w.y > 0.001) c += texture(soir, vec2(q.x + az, clamp(q.y + clamp(elev - 16.0, -19.0, 8.0) / 180.0, 0.002, 0.998))).rgb * w.y * fonce * teinte;
	if (w.z > 0.001) c += texture(nuit_, q).rgb * w.z;
	if (nu > 0.0) c = mix(c, texture(couvert, q).rgb * gris, nu * (1.0 - 0.75 * w.z));
	if (ville > 0.0) c += vec3(0.115, 0.066, 0.034) * ville * exp(-max(EYEDIR.y, 0.0) * 4.2);
	if (AT_CUBEMAP_PASS) {
		float l = dot(c, vec3(0.25, 0.60, 0.15)); COLOR = mix(vec3(l), c, amb_sat) * amb_tint * amb_gain;
		float d = acos(clamp(dot(EYEDIR, sdir), -1.0, 1.0)); COLOR += scol * disque * 0.42 * exp(-d * d * 9.0) * smoothstep(-0.05, 0.06, EYEDIR.y);      // reflet doux du soleil, sans point brulant
	}
	else {
		if (disque > 0.0) { float d = acos(clamp(dot(EYEDIR, sdir), -1.0, 1.0)); float up = smoothstep(-0.02, 0.012, EYEDIR.y); c += scol * disque * up * (smoothstep(0.0135, 0.0095, d) * 5.0 + 0.42 * exp(-d * 22.0) + 0.12 * exp(-d * 5.0)); }
		COLOR = c;
	}
}
