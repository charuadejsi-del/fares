shader_type sky;
// Ciel continu du telephone et du site : memes photographies que sur ordinateur. Les reglages sont globaux : les changer ne relance pas le calcul de l'eclairage du ciel.
uniform sampler2D jour : source_color, filter_linear, repeat_enable;
uniform sampler2D soir : source_color, filter_linear, repeat_enable;
uniform sampler2D nuit_ : source_color, filter_linear, repeat_enable;
uniform sampler2D couvert : source_color, filter_linear, repeat_enable;
global uniform vec4 ciel_w;      // jour, soleil bas, nuit, nuages
global uniform vec4 ciel_s;      // azimut du soleil en tours, hauteur en degres, assombrissement du soir, lumiere du ciel couvert
uniform float maj = 0.0;         // le changer demande un nouvel eclairage
void sky() {
	vec3 c = vec3(0.0); vec2 q = SKY_COORDS;
	if (ciel_w.x > 0.001) c += texture(jour, q).rgb * ciel_w.x;
	if (ciel_w.y > 0.001) c += texture(soir, vec2(q.x + ciel_s.x, clamp(q.y + clamp(ciel_s.y - 16.0, -19.0, 8.0) / 180.0, 0.002, 0.998))).rgb * ciel_w.y * ciel_s.z;
	if (ciel_w.z > 0.001) c += texture(nuit_, q).rgb * ciel_w.z;
	if (ciel_w.w > 0.002) c = mix(c, texture(couvert, q).rgb * ciel_s.w, ciel_w.w * (1.0 - 0.75 * ciel_w.z));
	COLOR = c + maj * 0.0;
}
