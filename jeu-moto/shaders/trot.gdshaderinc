// Trottoir : une instance = un troncon. CUSTOM = (biais debut, biais fin, metres depuis l'origine, levre interieure)
varying vec3 wp;
varying flat float dalle;      // 1 : bordure entre deux trottoirs, dessinee en dalles
varying vec2 q;       // metres le long, metres depuis la bordure
void vertex() {
	float L = max(length(MODEL_MATRIX[0].xyz), 0.01), W = max(length(MODEL_MATRIX[2].xyz), 0.01); float z = min(VERTEX.z / W, 1.0); if (UV2.x > 0.5) z = UV2.y;
	float e = VERTEX.x < 0.5 ? INSTANCE_CUSTOM.x : INSTANCE_CUSTOM.y; VERTEX.x += e * z / L; VERTEX.z = z; q = vec2(VERTEX.x * L + INSTANCE_CUSTOM.z, z * W);
	if (UV2.x > 1.5 && INSTANCE_CUSTOM.w < 0.5) VERTEX.y = 0.16;
	dalle = step(0.1, fract(INSTANCE_CUSTOM.w + 0.001));
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
