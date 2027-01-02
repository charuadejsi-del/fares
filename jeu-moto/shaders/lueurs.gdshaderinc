// Nuit : carte de la lumiere des lampadaires autour du joueur (src/lueurs.gd). rg : direction moyenne vers la lampe, b : eclairement au sol.
uniform sampler2D lueurs : filter_linear, repeat_disable;
uniform vec4 lueur_o = vec4(0.0);      // x0, z0, cote en metres, force (0 : jour, ou version legere)
vec3 lueur(vec3 p, vec3 n, float haut, float dist) {
	if (lueur_o.w <= 0.0) return vec3(0.0);
	vec2 u = (p.xz - lueur_o.xy) / lueur_o.z; if (min(u.x, u.y) < 0.002 || max(u.x, u.y) > 0.998) return vec3(0.0);
	vec3 m = textureLod(lueurs, u, 0.0).rgb; if (m.b < 0.002) return vec3(0.0);
	vec2 s = clamp(m.rg / m.b * 2.0 - 1.0, vec2(-1.0), vec2(1.0)); float e;
	if (n.y > 0.55) e = m.b;
	else e = m.b * (0.22 + 1.35 * max(dot(n.xz, s), 0.0)) * smoothstep(13.0, 4.5, haut);      // un mur recoit surtout la lampe qui lui fait face
	return vec3(1.0, 0.56, 0.24) * e * lueur_o.w * mix(0.38, 1.0, smoothstep(44.0, 78.0, dist));      // pres de la camera, les vraies lampes s'ajoutent
}
