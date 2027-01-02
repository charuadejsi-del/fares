class_name Plan3D
extends Node
## Grande carte en relief (PC) : tous les batiments de la ville, le relief, les rues et la mer, dans un monde a part rendu sous le verre de l'interface.
## Donnees : tools/pc/plan3d.py. L'interface demande « ecran » (monde -> pixels) et « sol » (pixels -> monde).
const PAVE := 1280.0
const MER := -3.6
var K: Carte
var vp: SubViewport
var cam: Camera3D
var env: Environment
var soleil: DirectionalLight3D
var mats: Array[ShaderMaterial] = []
var pret := false
var nuit := 0.0
var cap := 0.0                 # rotation de la vue
var pente := 0.0               # 0 : inclinaison donnee par le zoom ; + : plus couchee
var centre := Vector2.ZERO
var ech := 1.0                 # pixels par metre au centre
var montee := 0.0              # les batiments poussent a l'ouverture
var _route: MeshInstance3D
var _arbres: Array[MultiMeshInstance3D] = []
var _rt := 0

const COMMUN := """
uniform sampler2D relief : filter_linear, repeat_disable; uniform vec4 cadre; uniform float nuit = 0.0; uniform float mpp = 1.0; uniform vec3 fond : source_color = vec3(0.035, 0.094, 0.149);
float haut(vec2 p) { vec2 t = (p - cadre.xy) / 8.0; vec2 n = vec2(textureSize(relief, 0)); return max(textureLod(relief, (t + 0.5) / n, 0.0).r, 0.0); }
float bord(vec2 p) { vec2 a = p - cadre.xy; vec2 b = cadre.xy + cadre.zw - p; return smoothstep(-2600.0, 500.0, min(min(a.x, b.x), min(a.y, b.y))); }
float rive(vec2 p) { vec2 a = p - cadre.xy; vec2 b = cadre.xy + cadre.zw - p; return smoothstep(0.0, 260.0, min(min(a.x, b.x), min(a.y, b.y))); }
"""
const S_SOL := "shader_type spatial; render_mode cull_back, specular_schlick_ggx;" + COMMUN + """
uniform sampler2D sols : filter_linear_mipmap_anisotropic, repeat_disable; uniform sampler2D cote : filter_linear, repeat_disable; uniform sampler2D vagues : hint_normal, filter_linear_mipmap, repeat_enable; varying vec2 w; varying float h;
void vertex() {
	w = VERTEX.xz; vec2 o = max(cadre.xy - w, 0.0) - max(w - cadre.xy - cadre.zw, 0.0); w -= sign(o) * pow(abs(o) / 192.0, vec2(3.0)) * 14000.0; VERTEX.xz = w; vec2 ho = max(max(cadre.xy - w, w - cadre.xy - cadre.zw), 0.0);      // les douze derniers rangs s'etirent vers le large
	float t = textureLod(sols, (w - cadre.xy) / cadre.zw, 1.0).a; h = haut(w); VERTEX.y = h * smoothstep(0.0, 0.5, t) * smoothstep(2200.0, 0.0, max(ho.x, ho.y)); float e = 16.0; NORMAL = normalize(vec3(haut(w - vec2(e, 0.0)) - haut(w + vec2(e, 0.0)), 2.0 * e, haut(w - vec2(0.0, e)) - haut(w + vec2(0.0, e)))); }
void fragment() {
	vec2 uv = clamp((w - cadre.xy) / cadre.zw, vec2(0.0016), vec2(0.9984)); vec4 m = texture(sols, uv); float t = smoothstep(0.42, 0.58, m.a); float k = clamp(h / 190.0, 0.0, 1.0);
	vec3 terre = mix(vec3(0.345, 0.330, 0.305), vec3(0.420, 0.375, 0.315), k); terre = mix(terre, vec3(0.120, 0.265, 0.085), m.r * 0.95); terre = mix(terre, vec3(0.72, 0.56, 0.33), m.g); terre = mix(terre, vec3(0.26, 0.27, 0.285), m.b * (1.0 - m.g));
	float s = texture(cote, uv).r; s *= s; vec3 eau = mix(vec3(0.004, 0.040, 0.085), vec3(0.008, 0.135, 0.205), pow(s, 0.7)); eau = mix(eau, vec3(0.050, 0.360, 0.390), pow(s, 4.0));
	vec3 v1 = texture(vagues, w * 0.0021 + TIME * vec2(0.0035, 0.0021)).xyz * 2.0 - 1.0; vec3 v2 = texture(vagues, w * 0.0083 - TIME * vec2(0.0052, -0.0030)).xyz * 2.0 - 1.0; vec3 n = normalize(vec3((v1.xy * 0.55 + v2.xy * 0.45) * 0.20 * clamp(3.0 / mpp, 0.20, 1.0), 1.0));
	float ecume = smoothstep(0.02, 0.30, m.a) * smoothstep(0.55, 0.36, m.a) * (0.55 + 0.25 * sin(TIME * 0.8 + w.x * 0.03 + w.y * 0.02));
	vec2 h2 = max(cadre.xy - w, w - cadre.xy - cadre.zw); float de = max(h2.x, h2.y); float b = 1.0 - mix(smoothstep(-400.0, 7000.0, de), smoothstep(-500.0, 1500.0, de), t); float hv = smoothstep(-120.0, 30.0, de); terre = mix(terre, vec3(0.150, 0.190, 0.120), hv);
	ALBEDO = mix(vec3(0.0), mix(eau + ecume * 0.35, terre, t), b); ROUGHNESS = mix(0.26, 0.96, t); SPECULAR = mix(0.5, 0.1, t) * b; METALLIC = 0.0;
	NORMAL = mix(normalize((VIEW_MATRIX * vec4(n.x, n.z, n.y, 0.0)).xyz), NORMAL, t); EMISSION = fond * (1.0 - b);
}"""
const S_BAT := "shader_type spatial; render_mode cull_back, specular_disabled;" + COMMUN + """
uniform float montee = 1.0; uniform vec2 foyer; varying float y; varying vec3 q; varying vec3 no; varying float gr; varying flat vec3 ori;
float ha(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
void vertex() {
	float H = length(MODEL_MATRIX[1].xyz); vec3 o = MODEL_MATRIX[3].xyz; ori = o; float d = distance(o.xz, foyer); gr = bord(o.xz);
	float p = clamp(montee * 2.6 - d / 2600.0, 0.0, 1.0); p = 1.0 - pow(1.0 - p, 3.0); VERTEX.y *= mix(0.04, 1.0, p) * mix(0.15, 1.0, rive(o.xz)); y = VERTEX.y * H; q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; no = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 c = mix(vec3(0.80, 0.755, 0.68), COLOR.rgb * COLOR.rgb, 0.50); float toit = step(0.5, no.y); float hz = ha(floor(ori * 0.5)); c = mix(c * mix(0.52, 1.0, smoothstep(0.0, 16.0, y)), mix(c, hz > 0.90 ? vec3(0.50, 0.235, 0.135) : hz > 0.62 ? vec3(0.50, 0.49, 0.47) : vec3(0.74, 0.70, 0.64), 0.72), toit);
	// etages et fenetres, seulement quand ils font plus d'un pixel
	float pres = smoothstep(0.85, 0.30, mpp) * (1.0 - toit); vec2 f = vec2(dot(q.xz, vec2(-no.z, no.x)) / 3.1, y / 3.1); vec2 g = fract(f); float fen = smoothstep(0.24, 0.30, g.x) * smoothstep(0.76, 0.70, g.x) * smoothstep(0.26, 0.32, g.y) * smoothstep(0.82, 0.76, g.y); c *= 1.0 - 0.42 * fen * pres;
	float al = ha(vec3(floor(f), floor(dot(q, vec3(0.05)))));
	vec3 lum = mix(vec3(1.0, 0.44, 0.12), vec3(1.0, 0.66, 0.32), fract(al * 7.0)) * step(0.74, al);
	float loin = (1.0 - toit) * 0.20 * (1.0 - smoothstep(0.85, 0.30, mpp)); EMISSION = lum * nuit * (fen * pres * 1.9 + loin * 2.6);
	ALBEDO = c * gr; EMISSION = EMISSION * gr + fond * (1.0 - gr); ROUGHNESS = 1.0;
}"""
const S_RUE := "shader_type spatial; render_mode cull_disabled, specular_disabled, skip_vertex_transform, shadows_disabled;" + COMMUN + """
uniform vec3 teinte : source_color = vec3(1.0); uniform float large = 1.0; uniform float mini = 1.0; uniform float plus = 0.0; uniform float leve = 4.0; uniform float vis = 1.0; uniform float lueur = 0.25; varying vec2 w; varying float sd;
void vertex() {
	float hw = abs(VERTEX.y); sd = sign(VERTEX.y); float l = max(hw * large, mini * mpp * 0.5) + plus * mpp; w = VERTEX.xz + UV2 * l; float h = max(haut(w), haut(VERTEX.xz)); vec4 p = VIEW_MATRIX * vec4(w.x, h + 0.35, w.y, 1.0);
	p.xyz *= 1.0 - leve / max(length(p.xyz), 1.0); VERTEX = p.xyz; NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}
void fragment() { float b = bord(w); ALBEDO = teinte * b; ROUGHNESS = 1.0; EMISSION = mix(teinte, teinte * vec3(1.0, 0.72, 0.42), nuit) * lueur * b * (1.0 + nuit * 2.6) + fond * (1.0 - b); ALPHA = vis; }"""
const S_ROUTE := "shader_type spatial; render_mode unshaded, cull_disabled, depth_test_disabled, skip_vertex_transform, blend_mix;" + COMMUN + """
uniform float halo = 0.0; varying float sd; varying float s;
void vertex() { sd = sign(VERTEX.y); s = UV.x; float l = max(4.2, 5.0 * mpp) * (halo > 0.5 ? 3.0 : 1.0); vec2 w = VERTEX.xz + UV2 * l; VERTEX = (VIEW_MATRIX * vec4(w.x, max(haut(w), haut(VERTEX.xz)) + 1.5, w.y, 1.0)).xyz; }
void fragment() {
	if (halo > 0.5) { ALBEDO = vec3(0.60, 1.0, 0.10); ALPHA = pow(1.0 - abs(sd), 2.0) * 0.55; }
	else { float pas = 60.0 * mpp; float c = fract((s - abs(sd) * 5.0 * mpp) / pas - TIME * 0.9); float e = smoothstep(0.80, 0.62, abs(sd)); ALBEDO = mix(vec3(0.02, 0.05, 0.09), mix(vec3(0.36, 0.84, 0.0), vec3(0.74, 1.0, 0.20), smoothstep(0.30, 0.85, c) * smoothstep(1.0, 0.94, c)), e); ALPHA = 1.0; }
}"""
const S_ARB := "shader_type spatial; render_mode specular_disabled;" + COMMUN + """
varying float y; varying float gr; void vertex() { y = VERTEX.y; gr = bord(MODEL_MATRIX[3].xz); } void fragment() { ALBEDO = COLOR.rgb * COLOR.rgb * mix(0.55, 1.35, smoothstep(-1.0, 1.0, y)) * gr; EMISSION = fond * (1.0 - gr); ROUGHNESS = 1.0; }"""

func _mat(code: String, d := {}, prio := 0) -> ShaderMaterial:
	var s := Shader.new(); s.code = code; var m := ShaderMaterial.new(); m.shader = s; m.render_priority = prio
	for k in d: m.set_shader_parameter(k, d[k])
	mats.append(m); return m
func _tous(k: String, v) -> void:
	for m in mats: m.set_shader_parameter(k, v)

func setup(k: Carte) -> void:
	K = k; vp = SubViewport.new(); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.positional_shadow_atlas_size = 0; vp.gui_disable_input = true; add_child(vp)
	var W := Carte.X1 - Carte.X0; var H := Carte.Z1 - Carte.Z0; var fd := Color(0.035, 0.094, 0.149)
	env = Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = fd; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 2.2; env.adjustment_enabled = true; env.adjustment_saturation = 1.22; env.adjustment_contrast = 1.07
	env.ssao_enabled = true; env.ssao_radius = 9.0; env.ssao_intensity = 1.6; env.ssao_power = 1.3; env.ssao_light_affect = 0.25
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	soleil = DirectionalLight3D.new(); soleil.shadow_enabled = true; soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; soleil.shadow_blur = 0.7; soleil.rotation = Vector3(deg_to_rad(-42.0), deg_to_rad(-40.0), 0.0); vp.add_child(soleil)
	cam = Camera3D.new(); cam.fov = 30.0; cam.keep_aspect = Camera3D.KEEP_HEIGHT; vp.add_child(cam); cam.current = true
	# relief et mer
	var b := Carte.unpack(Carte.DIR + "plan3d.bin"); var nj := b.decode_u32(0); var J: Dictionary = JSON.parse_string(b.slice(4, 4 + nj).get_string_from_utf8()); var o := 4 + nj
	var ri := Image.create_from_data(Carte.NX, Carte.NZ, false, Image.FORMAT_RF, K.hv.to_byte_array()); var rt := ImageTexture.create_from_image(ri)
	var vg := NoiseTexture2D.new(); vg.seamless = true; vg.as_normal_map = true; vg.bump_strength = 6.0; vg.width = 512; vg.height = 512; var fn := FastNoiseLite.new(); fn.frequency = 0.012; fn.fractal_octaves = 4; vg.noise = fn; vg.generate_mipmaps = true
	var pm := PlaneMesh.new(); pm.size = Vector2(W + 384.0, H + 384.0); pm.subdivide_width = int(pm.size.x / 16.0) - 1; pm.subdivide_depth = int(pm.size.y / 16.0) - 1; pm.center_offset = Vector3(Carte.X0 + W * 0.5, 0, Carte.Z0 + H * 0.5); pm.material = _mat(S_SOL, {sols = load(Carte.DIR + "plan_sols.png"), vagues = vg, cote = ImageTexture.create_from_image(Image.create_from_data(int(J.cote[0]), int(J.cote[1]), false, Image.FORMAT_R8, b.slice(b.size() - int(J.cote[0] * J.cote[1]))))}); var so := _pose(pm); so.custom_aabb = AABB(Vector3(-40000, -10, -40000), Vector3(80000, 400, 80000))
	# batiments, arbres, rues
	var bm := _boite(_mat(S_BAT)); var am := _boule(_mat(S_ARB))
	for c in [["bat", bm], ["arbre", am]]:
		for q in J[c[0]]:
			var n := int(q[2]); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = c[1]; mm.instance_count = n; mm.buffer = b.slice(o, o + n * 64).to_float32_array(); o += n * 64
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; vp.add_child(mi)
			mi.custom_aabb = AABB(Vector3(Carte.X0 + q[0] * PAVE - 80.0, -10.0, Carte.Z0 + q[1] * PAVE - 80.0), Vector3(PAVE + 160.0, 420.0, PAVE + 160.0)); if c[0] == "arbre": _arbres.append(mi)
	var S := [[{teinte = Color(0.80, 0.79, 0.77), mini = 0.9, leve = 5.0, lueur = 0.04}, 1], [{teinte = Color(0.98, 0.86, 0.60), mini = 2.8, leve = 9.0, lueur = 0.20}, 3], [{teinte = Color(0.96, 0.62, 0.27), mini = 4.2, leve = 12.0, lueur = 0.28}, 5]]
	for i in 3:
		var nv := int(J.rue[i][0]); var ni := int(J.rue[i][1]); var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = b.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12; A[Mesh.ARRAY_TEX_UV2] = b.slice(o, o + nv * 8).to_vector2_array(); o += nv * 8; A[Mesh.ARRAY_INDEX] = b.slice(o, o + ni * 4).to_int32_array(); o += ni * 4
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
		if i > 0: var l: Dictionary = S[i][0].duplicate(); l.teinte = Color(0.36, 0.30, 0.22); l.plus = 1.0; l.leve = l.leve - 1.5; l.lueur = 0.0; _pose(m, _mat(S_RUE, l, S[i][1] - 1))
		_pose(m, _mat(S_RUE, S[i][0], S[i][1]))
	_monuments()
	_route = MeshInstance3D.new(); _route.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _route.custom_aabb = AABB(Vector3(Carte.X0, -10, Carte.Z0), Vector3(W, 400, H)); var r1 := _mat(S_ROUTE, {halo = 1.0}, 20); r1.next_pass = _mat(S_ROUTE, {}, 21); _route.material_override = r1; vp.add_child(_route)
	_tous("relief", rt); _tous("cadre", Vector4(Carte.X0, Carte.Z0, W, H)); lumiere(0.0); pret = true
func _pose(m: Mesh, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(Carte.X0, -10, Carte.Z0), Vector3(Carte.X1 - Carte.X0, 300, Carte.Z1 - Carte.Z0)); vp.add_child(mi); return mi
## boite unite des batiments : x 0..1, y 0..1, z -1..0, sans le dessous
func _boite(mat: Material) -> ArrayMesh:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array()
	for f in [[Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3.BACK], [Vector3(1, 0, -1), Vector3(0, 0, -1), Vector3(0, 1, -1), Vector3(1, 1, -1), Vector3.FORWARD], [Vector3(0, 0, -1), Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(0, 1, -1), Vector3.LEFT], [Vector3(1, 0, 0), Vector3(1, 0, -1), Vector3(1, 1, -1), Vector3(1, 1, 0), Vector3.RIGHT], [Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, -1), Vector3(0, 1, -1), Vector3.UP]]:
		var n := V.size()
		for i in 4: V.append(f[i]); N.append(f[4])
		I.append_array([n, n + 2, n + 1, n, n + 3, n + 2])
	return _am(V, N, I, mat)
func _boule(mat: Material) -> ArrayMesh:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array()
	for j in 4: for i in 6: var a := i * TAU / 6.0 + j * 0.5; var e := lerpf(-0.9, 1.25, j / 3.0); var p := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)); V.append(p); N.append(p)
	for j in 3: for i in 6: var a := j * 6 + i; var c := j * 6 + (i + 1) % 6; I.append_array([a, c, a + 6, c, c + 6, a + 6])
	return _am(V, N, I, mat)
func _am(V: PackedVector3Array, N: PackedVector3Array, I: PackedInt32Array, mat: Material) -> ArrayMesh:
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); m.surface_set_material(0, mat); return m
func _monuments() -> void:
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(1.0, 0.93, 0.78); mt.roughness = 0.8; mt.emission_enabled = true; mt.emission = Color(1.0, 0.80, 0.45); mt.emission_energy_multiplier = 0.06; set_meta("mon", mt)
	for q in [["res://carte/poste.glb", Vector3(-2937.158, 0, -2062.131)], ["res://carte/mosquee.glb", Vector3(K.J.mosq[0], 0, K.J.mosq[1])], ["res://models/maqam_0.glb", Vector3(Hill.EC.x, Hill.EH + 1.3, Hill.EC.y)]]:
		var sc: Node = (load(q[0]) as PackedScene).instantiate()
		for n in [sc] + sc.find_children("*", "MeshInstance3D", true, false):
			if not n is MeshInstance3D: continue
			var mi := MeshInstance3D.new(); mi.mesh = n.mesh; mi.material_override = mt; mi.position = q[1]; vp.add_child(mi); if q[0].contains("maqam"): mi.scale = Vector3(1.0, 1.12, 1.0); mi.rotation.y = 0.3
			break
		sc.free()

func foyer(c: Vector2) -> void: _tous("foyer", c); _tous("montee", montee)
## heure : 0 plein jour, 1 nuit
func lumiere(n: float) -> void:
	nuit = n; _tous("nuit", n); soleil.light_color = Color(1.0, 0.94, 0.84).lerp(Color(0.55, 0.68, 1.0), n); soleil.light_energy = lerpf(1.30, 0.13, n); env.ambient_light_color = Color(0.72, 0.82, 1.0).lerp(Color(0.34, 0.46, 0.80), n); env.ambient_light_energy = lerpf(0.42, 0.20, n)
	if has_meta("mon"): get_meta("mon").emission_energy_multiplier = lerpf(0.06, 0.9, n)

func qualite(q: int) -> void: vp.msaa_3d = Viewport.MSAA_4X if q >= 2 else Viewport.MSAA_2X; env.ssao_enabled = q >= 2

## place la camera : « ech » pixels par metre au centre de l'ecran
func cadre(c: Vector2, e: float, taille: Vector2) -> void:
	var s := Vector2i(taille.max(Vector2(64, 64))); if vp.size != s: vp.size = s
	centre = c; ech = e; var d := taille.y / (2.0 * e * tan(deg_to_rad(cam.fov * 0.5))); var z := smoothstep(0.0, 1.0, inverse_lerp(log(0.13), log(1.2), log(maxf(e, 0.01)))); var t := deg_to_rad(clampf(lerpf(74.0, 47.0, z) - pente, 30.0, 89.0))
	var h := K.height(clampf(c.x, Carte.X0, Carte.X1), clampf(c.y, Carte.Z0, Carte.Z1), K.hv); var o := Vector3(c.x, maxf(h, MER), c.y); var v := Vector3(sin(cap) * cos(t), sin(t), cos(cap) * cos(t))
	cam.near = maxf(1.0, d * 0.05); cam.far = d * 3.2 + 2500.0; cam.look_at_from_position(o + v * d, o, Vector3(-sin(cap), 0.0, -cos(cap))); _tous("mpp", 1.0 / e)
	soleil.directional_shadow_max_distance = d * 1.75 + 200.0; soleil.shadow_bias = clampf(0.05 + 0.06 / e, 0.05, 0.5); soleil.shadow_normal_bias = 1.0
	env.ssao_radius = clampf(14.0 / e, 4.0, 40.0)
	for a in _arbres: a.visible = e > 0.30
func ecran(p: Vector3) -> Vector2:
	var q := Vector3(p.x, K.height(clampf(p.x, Carte.X0, Carte.X1), clampf(p.z, Carte.Z0, Carte.Z1), K.hv) + 1.0, p.z); return Vector2(-9999, -9999) if cam.is_position_behind(q) else cam.unproject_position(q)
func sol(p: Vector2) -> Vector2:
	var o := cam.project_ray_origin(p); var d := cam.project_ray_normal(p); var y := maxf(K.height(clampf(centre.x, Carte.X0, Carte.X1), clampf(centre.y, Carte.Z0, Carte.Z1), K.hv), MER); var r := Vector2.ZERO
	for i in 4:      # le sol n'est pas plat : on affine la hauteur sous le rayon
		var t := (y - o.y) / minf(d.y, -0.01); r = Vector2(o.x + d.x * t, o.z + d.z * t); y = lerpf(y, maxf(K.height(clampf(r.x, Carte.X0, Carte.X1), clampf(r.y, Carte.Z0, Carte.Z1), K.hv), MER), 0.8)
	return r
## itineraire : ruban qui suit les rues
func route(R: PackedVector3Array, de: int) -> void:
	var k := R.size() * 100003 + de; if k == _rt: return
	_rt = k; var P := PackedVector3Array()
	for i in range(de, R.size()): if P.is_empty() or Vector2(P[-1].x - R[i].x, P[-1].z - R[i].z).length() > 2.5: P.append(R[i])
	if P.size() < 2: _route.mesh = null; return
	var V := PackedVector3Array(); var U := PackedVector2Array(); var D := PackedVector2Array(); var I := PackedInt32Array(); var s := 0.0
	for i in P.size():
		var a := P[maxi(i - 1, 0)]; var c := P[mini(i + 1, P.size() - 1)]; var t := Vector2(c.x - a.x, c.z - a.z).normalized(); if i > 0: s += P[i].distance_to(P[i - 1])
		for sd in [-1.0, 1.0]: V.append(Vector3(P[i].x, sd, P[i].z)); U.append(Vector2(s, 0)); D.append(Vector2(-t.y, t.x) * sd)
		if i > 0: var n := i * 2; I.append_array([n - 2, n, n - 1, n - 1, n, n + 1])
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_TEX_UV2] = D; A[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); _route.mesh = m
