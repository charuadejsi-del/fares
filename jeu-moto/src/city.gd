class_name City
extends Node3D
## Le quartier : front de mer, rues, immeubles, colline, mobilier.
const XS := [0.0, -84.0, -168.0, -252.0]
const ZS := [-294.0, -210.0, -126.0, -42.0, 42.0, 126.0, 210.0, 294.0]
const SW := 4.0
const CURB := 0.16
var rects: Array[Rect2] = []      # murs (x,z)
var circles: Array = []           # Vector3(x, z, r)
var blocks: Array[Rect2] = []     # trottoirs sureleves
var places: Array = []            # {pos, name}
var rng := RandomNumberGenerator.new()
var M := {}
var lights_mm: MultiMesh
var sig: Array = []               # [index, noeud, axe]
var night_nodes: Array = []
var parked: Array = []            # Transform3D
var hillroad: Hill
var hill_lamps: Array = []
var hill_pools: Array = []
var pines: Array = []
var pine_mesh: Mesh
var pine_near: Mesh

static func hw(ix: int) -> float: return 8.0 if ix == 0 else 6.5
static func tx(n: String) -> Texture2D: return load("res://assets/" + n + ".png")

func std(t := "", n := "", sc := 1.0, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true; m.roughness = rough; m.metallic_specular = 0.3
	if t != "": m.albedo_texture = tx(t)
	if n != "": m.normal_enabled = true; m.normal_texture = tx(n); m.normal_scale = 1.0
	m.uv1_scale = Vector3(sc, sc, sc)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func shm(sh: String, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/" + sh + ".gdshader")
	for k in p: m.set_shader_parameter(k, p[k])
	return m

func _materials() -> void:
	for f in ["colonial", "modern", "arcade"]:
		M[f] = shm("facade", {tex = tx("fac_" + f), nrm = tx("fac_" + f + "_n"), msk = tx("fac_" + f + "_m"), noise = tx("noise"), white = {colonial = 0.5, modern = 0.92, arcade = 0.5}[f], cells = {colonial = Vector2(5, 3), modern = Vector2(4, 3), arcade = Vector2(5, 2)}[f]})
	if Gfx.PC:
		for f in ["colonial", "modern", "arcade"]: M[f].shader = load("res://shaders/facade_pc.gdshader"); M[f].set_shader_parameter("hgt", tx("fac_" + f + "_h")); M[f].set_shader_parameter("size", {colonial = Vector2(15.5, 10.2), modern = Vector2(13.2, 9.15), arcade = Vector2(13.5, 10.4)}[f]); M[f].set_shader_parameter("plain", {colonial = Color(0.80, 0.77, 0.70), modern = Color(0.80, 0.68, 0.52), arcade = Color(0.78, 0.74, 0.66)}[f])
	M.road = shm("road", {tex = tx("asphalt"), nrm = tx("asphalt_n"), noise = tx("noise"), dark = 0.90, flat_mix = 0.5, mean_col = Color(0.40, 0.40, 0.405), depth = 0.42})
	M.walk = shm("road", {tex = tx("sidewalk"), nrm = tx("sidewalk_n"), noise = tx("noise"), dark = 0.58, flat_mix = 0.12, mean_col = Color(0.60, 0.56, 0.50), depth = 0.8})
	M.wall = shm("wall", {tex = tx("wall"), nrm = tx("wall_n"), noise = tx("noise")}); M.curb = shm("curb", {tex = tx("curb")})
	M.plaster = std("plaster", "plaster_n")
	M.ground = std("ground", "ground_n"); M.ground.albedo_color = Color(0.60, 0.66, 0.60)
	M.paint = std("", "", 1.0, 0.65)
	M.metal = std("", "", 1.0, 0.4); M.metal.metallic = 0.5
	M.bark = std("bark", "bark_n")
	M.leaf = shm("foliage", {tex = tx("palm_leaf"), cut = 0.38, sway = 0.55, sat = 0.85, gain = 0.92, vary = 0.7})
	M.rail = std("rail"); M.rail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; M.rail.alpha_scissor_threshold = 0.42; M.rail.cull_mode = BaseMaterial3D.CULL_DISABLED
	M.mark = std("mark", "", 0.6, 0.75)
	M.leaves = shm("foliage", {tex = tx("leaves")}); M.pine = shm("foliage", {tex = tx("pine")}); M.bougain = shm("foliage", {tex = tx("bougain"), vary = 0.35})
	M.tuft = shm("foliage", {tex = tx("tuft"), vary = 0.0, cut = 0.35}); M.drape = shm("foliage", {tex = tx("drape"), vary = 0.0})
	M.decal = std("decals", "", 1.0, 0.92); M.decal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; M.decal.metallic_specular = 0.2; M.decal.render_priority = -1
	M.shop = shm("shop", {tex = tx("shops")})
	M.flag = shm("flag", {tex = tx("flag")})
	M.poste = std("poste", "poste_n"); M.poste.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; M.poste.alpha_scissor_threshold = 0.5
	M.tour = std("poste_tour")
	M.lamp = std("", "", 1.0, 0.4); M.lamp.emission_enabled = true; M.lamp.emission = Color(1.0, 0.78, 0.5); M.lamp.emission_energy_multiplier = 0.0
	M.pool = StandardMaterial3D.new(); M.pool.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; M.pool.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; M.pool.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	M.pool.albedo_texture = tx("glow"); M.pool.albedo_color = Color(1.0, 0.66, 0.32, 0.0); M.pool.disable_receive_shadows = true

func build(sd := 5) -> void:
	rng.seed = sd
	_materials(); _places()
	hillroad = Hill.new(); add_child(hillroad); hillroad.setup(self)
	_ground(); _street_wear(); _blocks(); _ring(); _coast(); _hills(); hillroad.build(); _furniture(); _signals(); _parked(); _people(); _index()

func _places() -> void:
	var names := ["مقهى الميناء", "مخبزة البهجة", "صيدلية الساحل", "البريد المركزي", "العيادة", "فندق البحر", "المكتبة", "عمارة الياسمين", "ورشة الحومة", "مطعم السردين"]
	var pts := [Vector2(-5.6, 84), Vector2(-88.8, -84), Vector2(-126, 37.0), Vector2(-163.2, 168), Vector2(-247.2, -84), Vector2(-5.6, -252), Vector2(-210, 121.3), Vector2(-247.2, 168), Vector2(-126, 214.8), Vector2(-79.2, 0)]
	for i in names.size(): places.append({name = names[i], pos = Vector3(pts[i].x, 0, pts[i].y)})

func near_place(p: Vector3, d: float) -> bool:
	for q in places: if Vector2(q.pos.x - p.x, q.pos.z - p.z).length() < d: return true
	return false

func _ground() -> void:
	var W := Color.WHITE
	for iz in range(-1, ZS.size()):
		var g := Geo.new()
		var z0: float = ZS[iz] if iz >= 0 else ZS[0] - 10.5
		var z1: float = ZS[iz + 1] if iz < ZS.size() - 1 else ZS[-1] + 10.5
		for ix in XS.size():
			var x1: float = XS[ix - 1] if ix > 0 else 9.0
			var x0: float = XS[ix]
			g.top(M.road, x0, z0, x1, z1, 0.0, 0.34)
		g.top(M.road, XS[-1] - 11.0, z0, XS[-1], z1, 0.0, 0.34)
		g.node(self, false)
	# marquages
	var m := Geo.new(); var white := Color(0.60, 0.59, 0.55)
	for ix in XS.size():
		var x: float = XS[ix]; var h := hw(ix)
		for iz in ZS.size() - 1:
			var a: float = ZS[iz] + 6.5; var b: float = ZS[iz + 1] - 6.5
			_zebra(m, x, a + 2.2, h, true, white); _zebra(m, x, b - 2.2, h, true, white)
			var z := a + 6.0
			while z < b - 7.0:
				m.top(M.mark, x - 0.07, z, x + 0.07, z + 2.6, 0.02, 0.6, white); z += 5.2
			m.top(M.mark, x + 0.3, a + 4.6, x + h - 2.6, a + 5.0, 0.02, 0.6, white)
			m.top(M.mark, x - h + 2.6, b - 5.0, x - 0.3, b - 4.6, 0.02, 0.6, white)
			for s in [-1, 1]: m.top(M.mark, x + s * (h - 2.35) - 0.05, a + 5, x + s * (h - 2.35) + 0.05, b - 5, 0.02, 0.6, white)
	for iz in ZS.size():
		var z: float = ZS[iz]
		for ix in XS.size() - 1:
			var b: float = XS[ix] - hw(ix); var a: float = XS[ix + 1] + hw(ix + 1)
			_zebra(m, z, a + 2.2, 6.5, false, white); _zebra(m, z, b - 2.2, 6.5, false, white)
			var x := a + 6.0
			while x < b - 7.0:
				m.top(M.mark, x, z - 0.07, x + 2.6, z + 0.07, 0.02, 0.6, white); x += 5.2
			m.top(M.mark, a + 4.6, z - 3.9, a + 5.0, z - 0.3, 0.02, 0.6, white)
			m.top(M.mark, b - 5.0, z + 0.3, b - 4.6, z + 3.9, 0.02, 0.6, white)
	m.node(self, false, 260.0)

func _zebra(g: Geo, c: float, at: float, h: float, along_z: bool, col: Color) -> void:
	var u := c - h + 0.5
	while u < c + h - 0.5:
		if along_z: g.top(M.mark, u, at - 1.5, u + 0.5, at + 1.5, 0.021, 0.6, col)
		else: g.top(M.mark, at - 1.5, u, at + 1.5, u + 0.5, 0.021, 0.6, col)
		u += 1.0

func slab(g: Geo, r: Rect2) -> void:
	blocks.append(r)
	var x0 := r.position.x; var z0 := r.position.y; var x1 := r.end.x; var z1 := r.end.y
	g.top(M.walk, x0 + 0.25, z0 + 0.25, x1 - 0.25, z1 - 0.25, CURB, 0.3)
	var cs := [Color(0.72, 0.71, 0.68), Color(0.52, 0.09, 0.07)]
	for e in 4:
		var L := r.size.x if e % 2 == 0 else r.size.y
		for i in int(L / 2.0): rng.randf_range(0.8, 1.0)      # garde le meme tirage : le plan de la ville ne bouge pas
		var a: Vector3; var b: Vector3; var o: Vector3; var up := Vector3(0, CURB, 0)
		match e:
			0: a = Vector3(x0, 0, z1); b = Vector3(x1, 0, z1); o = Vector3(0, 0, -0.25)
			1: a = Vector3(x1, 0, z1); b = Vector3(x1, 0, z0); o = Vector3(-0.25, 0, 0)
			2: a = Vector3(x1, 0, z0); b = Vector3(x0, 0, z0); o = Vector3(0, 0, 0.25)
			3: a = Vector3(x0, 0, z0); b = Vector3(x0, 0, z1); o = Vector3(0.25, 0, 0)
		var u0 := e * 31.7 + absf(x0) * 0.37
		g.quad(M.curb, a, b, b + up, a + up); hillroad._setuv(g, M.curb, [Vector2(u0, 0), Vector2(u0 + L, 0), Vector2(u0 + L, 0.16), Vector2(u0, 0.16)])
		g.quad(M.curb, a + up, b + up, b + up + o, a + up + o); hillroad._setuv(g, M.curb, [Vector2(u0, 0.16), Vector2(u0 + L, 0.16), Vector2(u0 + L, 0.41), Vector2(u0, 0.41)])

## usure des rues : fissures, reparations, plaques, taches d'huile, feuilles mortes au caniveau
func _street_wear() -> void:
	var q := RandomNumberGenerator.new(); q.seed = 401; var segs := []
	for ix in XS.size():
		for iz in ZS.size() - 1: segs.append([Vector3(XS[ix], 0, ZS[iz] + 5.0), Vector3(0, 0, 1), ZS[iz + 1] - ZS[iz] - 10.0, hw(ix)])
	for iz in ZS.size():
		for ix in XS.size() - 1: segs.append([Vector3(XS[ix + 1] + 5.0, 0, ZS[iz]), Vector3(1, 0, 0), XS[ix] - XS[ix + 1] - 10.0, 6.5])
	for sg in segs:
		var g := Geo.new(); var f: Vector3 = sg[1]; var r := f.cross(Vector3.UP); var L: float = sg[2]; var h: float = sg[3]; var x := q.randf_range(0.0, 3.0)
		while x < L:
			var k := q.randf(); var lt := q.randf_range(-h + 2.8, h - 2.8); var fl := 1.0 if q.randf() < 0.5 else -1.0; var c: Vector3 = sg[0] + f * x + Vector3.UP * q.randf_range(0.005, 0.012); var lane := signf(lt) * h * 0.30
			if k < 0.26: decal(g, c + r * lt, r * fl, f, q.randf_range(1.6, 3.2), q.randf_range(2.6, 5.0), [0, 1, 14, 3][q.randi() % 4], Color(1, 1, 1, 0.85))
			elif k < 0.36: decal(g, c + r * lt, r * fl, f, q.randf_range(1.2, 2.4), q.randf_range(1.2, 2.4), 2, Color(1, 1, 1, 0.8))
			elif k < 0.50: decal(g, c + r * lt, r * fl, f, q.randf_range(1.2, 3.0), q.randf_range(1.6, 5.0), [4, 5, 15][q.randi() % 3], Color(1.25, 1.25, 1.25, 0.75))
			elif k < 0.66: decal(g, c + r * lane, r * fl, f, q.randf_range(0.8, 1.7), q.randf_range(1.0, 3.0), 9, Color(1, 1, 1, 0.5))
			elif k < 0.76: decal(g, c + r * lane, r * fl, f, 1.5, q.randf_range(3.0, 7.0), 10, Color(1, 1, 1, 0.55))
			else: decal(g, c + r * fl * (h - 0.5), r * fl, f, 1.0, q.randf_range(2.0, 4.0), 13 if q.randf() < 0.65 else 11, Color(1, 1, 1, 0.9))
			x += q.randf_range(2.6, 5.4)
		decal(g, sg[0] + f * L * q.randf_range(0.25, 0.4) + r * h * 0.30 + Vector3.UP * 0.014, r, f, 0.86, 0.86, 6); decal(g, sg[0] + f * L * q.randf_range(0.6, 0.8) - r * h * 0.28 + Vector3.UP * 0.014, r, f, 0.95, 0.95, 7 if q.randf() < 0.5 else 6)
		for e in [-1.0, 1.0]: decal(g, sg[0] + f * L * 0.5 + r * e * (h - 0.24) + Vector3.UP * 0.014, f, r, 0.72, 0.44, 8)
		g.node(self, false, 85.0)

const TINT_C := [Color(1, 1, 1), Color(0.98, 0.95, 0.88), Color(0.93, 0.95, 0.98), Color(1.0, 0.93, 0.82), Color(0.9, 0.9, 0.88)]
const TINT_M := [Color(1, 1, 1), Color(1.02, 0.98, 0.94), Color(0.92, 0.95, 1.0), Color(1.05, 0.92, 0.84), Color(0.88, 0.92, 0.88)]

## immeuble : cotes visibles = masque (1 +z, 2 +x, 4 -z, 8 -x)
func building(g: Geo, cx: float, cz: float, w: float, d: float, vis: int, style := -1, floors := -1) -> void:
	rects.append(Rect2(cx - w / 2, cz - d / 2, w, d))
	if style < 0: style = 0 if rng.randf() < 0.62 else 1
	if floors < 0: floors = rng.randi_range(3, 6)
	var y0 := CURB
	var tall := style == 0 and rng.randf() < 0.45
	var gh := 10.4 if tall else 5.0
	var fh := 3.4 if style == 0 else 3.05
	var H := y0 + gh + floors * fh
	var tint: Color = (TINT_C if style == 0 else TINT_M)[rng.randi() % 5]
	var seed2 := Vector2(rng.randi() % 97, rng.randi() % 89)
	var top_floor := rng.randi_range(1, floors - 1)
	for s in 4:
		var L := w if s % 2 == 0 else d
		var n: Vector3 = [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)][s]
		var r := Vector3(n.z, 0, -n.x)
		var o := Vector3(cx, 0, cz) + n * ((d if s % 2 == 0 else w) / 2) - r * L / 2
		var seen := (vis >> s) & 1
		var y1 := y0 + gh
		if not seen:
			g.quad(M.plaster, o, o + r * L, o + r * L + Vector3.UP * H, o + Vector3.UP * H, Rect2(0, 0, L / 5.0, H / 5.0), tint * 0.6, tint * 0.85)
			continue
		var ab := maxi(3, roundi(L / 2.7)) / 5.0
		fac.append([o, r, n, L, maxi(3, roundi(L / 2.7))])
		var ao := tint * 0.55
		var yb := Vector3.UP * (y0 - 0.02)
		var ym := Vector3.UP * (y0 + 1.6)
		var v0 := 0.0 if tall else 0.525
		var vm := 1.0 - (1.0 - v0) * 1.6 / gh
		g.quad(M.arcade, o + yb, o + r * L + yb, o + r * L + ym, o + ym, Rect2(0, vm, ab, 1 - vm), ao, tint, seed2)
		g.quad(M.arcade, o + ym, o + r * L + ym, o + r * L + Vector3.UP * y1, o + Vector3.UP * y1, Rect2(0, v0, ab, vm - v0), tint, tint, seed2)
		var bays := maxi(3, roundi(L / 3.1)) if style == 0 else maxi(1, roundi(L / 13.2))
		var ub := bays / 5.0 if style == 0 else float(bays)
		var u0 := 0.0
		if style == 1 and L < 9.0: ub = 0.5; u0 = 0.0
		g.quad(M.colonial if style == 0 else M.modern, o + Vector3.UP * y1, o + r * L + Vector3.UP * y1, o + r * L + Vector3.UP * H, o + Vector3.UP * H, Rect2(u0, -floors / 3.0, ub, floors / 3.0), tint, tint, seed2)
		var mid := o + r * L / 2
		var yaw := atan2(n.x, n.z)
		var pc := Color(0.86, 0.84, 0.79) * tint
		# bandeau au-dessus du rez-de-chaussee et corniche
		g.box(M.plaster, mid + n * 0.2 + Vector3.UP * y1, Vector3(L + 0.4, 0.28, 0.5), pc, 0.3, yaw, true)
		g.box(M.plaster, mid + n * 0.25 + Vector3.UP * (H + 0.05), Vector3(L + 0.6, 0.35, 0.7), pc, 0.3, yaw, true)
		g.box(M.plaster, mid - n * 0.12 + Vector3.UP * (H + 0.6), Vector3(L, 0.9, 0.24), pc, 0.3, yaw)
		if style == 0:
			for f in [0, top_floor]:
				var y = y1 + f * fh
				var dp := 0.95
				if f > 0: g.box(M.plaster, mid + n * dp / 2 + Vector3.UP * (y + 0.02), Vector3(L - 0.6, 0.2, dp), pc, 0.3, yaw, true)
				else: g.box(M.plaster, mid + n * dp / 2 + Vector3.UP * (y + 0.06), Vector3(L - 0.6, 0.22, dp), pc, 0.3, yaw, true)
				_rail(g, o + r * 0.35 + n * (dp - 0.06), r, L - 0.7, y + 0.12, n, dp - 0.06)
		else:
			for b in bays:
				var bw := L / bays
				for q in [[0.088, 0.327], [0.682, 0.923]]:
					if L < 9.0 and q[0] > 0.5: continue
					var k := bw if L >= 9.0 else L / 0.5
					var a0: float = b * bw + q[0] * k; var a1: float = b * bw + q[1] * k
					for f in floors:
						var y := y1 + f * fh
						var c := o + r * (a0 + a1) / 2
						g.box(M.plaster, c + n * 0.55 + Vector3.UP * (y + 0.04), Vector3(a1 - a0, 0.2, 1.1), pc, 0.3, yaw, true)
						_rail(g, o + r * a0 + n * 1.05, r, a1 - a0, y + 0.13, n, 1.05)
	# toit : citernes, cage d'escalier, paraboles
	g.top(M.plaster, cx - w / 2, cz - d / 2, cx + w / 2, cz + d / 2, H, 0.2, Color(0.62, 0.58, 0.54))
	g.box(M.plaster, Vector3(cx, H + 1.2, cz), Vector3(3.4, 2.4, 3.0), tint * 0.9, 0.3)
	for i in rng.randi_range(2, 4):
		var p := Vector3(cx + rng.randf_range(-0.38, 0.38) * w, H, cz + rng.randf_range(-0.3, 0.3) * d)
		var c: Color = [Color(0.1, 0.22, 0.5), Color(0.75, 0.75, 0.72), Color(0.5, 0.52, 0.54)][rng.randi() % 3]
		g.tube(M.paint, p + Vector3(0, 0.5, 0), p + Vector3(0, 1.9, 0), 0.6, 0.6, 8, c)

func _rail(g: Geo, o: Vector3, r: Vector3, L: float, y: float, n: Vector3, dp: float) -> void:
	var u := Vector3.UP * y; var h := Vector3.UP * 0.98
	g.quad(M.rail, o + u, o + r * L + u, o + r * L + u + h, o + u + h, Rect2(0, 0, roundf(L / 2.0) if L > 2 else 1.0, 1))
	for e in [o, o + r * L]:
		g.quad(M.rail, e + u - n * dp, e + u, e + u + h, e + u - n * dp + h, Rect2(0, 0, dp / 2.0, 1))

func _blocks() -> void:
	for ix in XS.size() - 1:
		for iz in ZS.size() - 1:
			var r := Rect2(XS[ix + 1] + hw(ix + 1), ZS[iz] + 6.5, 0, 0)
			r.end = Vector2(XS[ix] - hw(ix), ZS[iz + 1] - 6.5)
			var g := Geo.new()
			slab(g, r)
			if ix == 1 and iz == 3: _garden(g, r)
			else:
				var b := r.grow(-SW); var dp := 13.0
				for side in 2:       # rangees nord et sud, pleine largeur
					var z := b.position.y + dp / 2 if side == 0 else b.end.y - dp / 2
					var ws := _split(b.size.x, 15.0, 22.0); var x := b.position.x
					for i in ws.size():
						var v := 4 if side == 0 else 1
						if i == 0: v |= 8
						if i == ws.size() - 1: v |= 2
						building(g, x + ws[i] / 2, z, ws[i], dp, v, 0 if ix == 0 and i == ws.size() - 1 else -1); x += ws[i]
				for side in 2:
					var x := b.position.x + dp / 2 if side == 0 else b.end.x - dp / 2
					var ws := _split(b.size.y - dp * 2, 14.0, 23.0); var z := b.position.y + dp
					var st := ix == 2 and iz == 4 and side == 1      # rangee est remplacee par la station-service
					var nr := rects.size(); var nf := fac.size()
					for w in ws:
						building(Geo.new() if st else g, x, z + w / 2, dp, w, 8 if side == 0 else 2, 0 if ix == 0 and side == 1 else -1); z += w
					if st: rects.resize(nr); fac.resize(nf)
				if ix == 2 and iz == 4: _station(b.grow(-dp))
				else: rects.append(b.grow(-dp + 1))
				_shop_signs(b)
			g.node(self)

func _pic(t: String, rough := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://models/tex/" + t + ".png"); m.roughness = rough; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; return m
## station-service : boutique ancienne (modele), auvent, pompes et totem ; cour ouverte sur la rue
func _station(r: Rect2) -> void:
	var g := Geo.new(); var y := CURB; var x1 := r.end.x + 13.0; var zc := r.get_center().y; var yel := Color(0.80, 0.52, 0.02); var blu := Color(0.02, 0.05, 0.22); var wh := Color(0.75, 0.75, 0.72)
	g.top(M.road, r.position.x - 1.0, r.position.y - 0.5, x1 + 3.7, r.end.y + 0.5, y + 0.012, 0.34)
	var s: Node3D = (load("res://models/station/station.glb") as PackedScene).instantiate(); add_child(s); s.scale = Vector3.ONE * 1.3; s.rotation.y = PI / 2; s.position = Vector3(r.position.x + 20.5, y + 0.03, zc); s.name = "station"
	rects.append(Rect2(r.position.x + 12.4, zc - 9.4, 14.6, 18.8)); rects.append(Rect2(r.position.x - 1.0, r.position.y - 1.0, 1.5, r.size.y + 2.0))
	var cx := r.end.x - 1.0; var W := 15.0; var D := 10.5; var H := 5.1      # auvent
	g.box(M.paint, Vector3(cx, y + H + 0.3, zc), Vector3(D, 0.6, W), wh, 1.0, 0.0, true)
	for q in [[Vector3(cx, y + H + 0.36, zc + W / 2), Vector3(D + 0.1, 0.46, 0.08)], [Vector3(cx, y + H + 0.36, zc - W / 2), Vector3(D + 0.1, 0.46, 0.08)], [Vector3(cx + D / 2, y + H + 0.36, zc), Vector3(0.08, 0.46, W + 0.1)], [Vector3(cx - D / 2, y + H + 0.36, zc), Vector3(0.08, 0.46, W + 0.1)]]: g.box(M.paint, q[0], q[1], yel, 1.0, 0.0, true); g.box(M.paint, q[0] - Vector3(0, 0.29, 0), Vector3(q[1].x * 1.004, 0.12, q[1].z * 1.004), blu, 1.0, 0.0, true)
	var pa := _pic("pompe_a", 0.4); var pb := _pic("pompe_b", 0.45); var blk := Color(0.02, 0.02, 0.022)
	for sz in [-1.0, 1.0]:
		var iz: float = zc + sz * 4.0
		g.box(M.plaster, Vector3(cx, y + 0.09, iz), Vector3(6.4, 0.18, 1.1), Color(0.7, 0.68, 0.62), 0.4)
		for sx in [-1.0, 1.0]:
			g.tube(M.paint, Vector3(cx + sx * 2.7, y + 0.1, iz), Vector3(cx + sx * 2.7, y + H, iz), 0.13, 0.13, 12, wh); circles.append(Vector3(cx + sx * 2.7, iz, 0.2))
			g.box(M.lamp, Vector3(cx + sx * 2.4, y + H - 0.02, iz), Vector3(1.1, 0.06, 0.5), Color(1, 0.97, 0.9), 1.0, 0.0, true)
			var p := Vector3(cx + sx * 1.0, y + 0.18, iz); g.box(M.paint, p + Vector3(0, 0.85, 0), Vector3(0.78, 1.7, 0.5), yel); g.box(M.paint, p + Vector3(0, 1.73, 0), Vector3(0.84, 0.08, 0.56), blu)
			for sd in [-1.0, 1.0]:
				var n := Vector3(0, 0, sd); var rt := Vector3(sd, 0, 0); var o: Vector3 = p + n * 0.256
				g.quad(pa, o - rt * 0.36 + Vector3(0, 1.08, 0), o + rt * 0.36 + Vector3(0, 1.08, 0), o + rt * 0.36 + Vector3(0, 1.66, 0), o - rt * 0.36 + Vector3(0, 1.66, 0)); g.quad(pb, o - rt * 0.36 + Vector3(0, 0.12, 0), o + rt * 0.36 + Vector3(0, 0.12, 0), o + rt * 0.36 + Vector3(0, 1.02, 0), o - rt * 0.36 + Vector3(0, 1.02, 0))
			var hp := p + Vector3(0.40, 1.35, 0)      # pistolet et tuyau
			g.box(M.paint, hp + Vector3(0.05, -0.05, 0), Vector3(0.09, 0.26, 0.07), blk); var last := hp + Vector3(0.05, 0.05, 0)
			for k in range(1, 11): var t := k / 10.0; var nx := hp + Vector3(0.06 + 0.10 * sin(t * PI), 0.05 - 1.05 * sin(t * PI) + 0.35 * t, 0.16 * t); g.tube(M.paint, last, nx, 0.016, 0.016, 7, blk, Vector2.ONE, false); last = nx
			circles.append(Vector3(p.x, p.z, 0.55))
	# marquage, arbres et voitures de la cour
	for k in 6: g.top(M.mark, r.position.x + 1.0, r.position.y + 3.0 + k * 2.7, r.position.x + 6.0, r.position.y + 3.1 + k * 2.7, y + 0.03, 0.6, Color(0.6, 0.59, 0.55))
	for k in [0, 2, 3]: parked.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(r.position.x + 3.6, y, r.position.y + 4.4 + k * 2.7)))
	for q in [Vector3(x1 + 0.5, y, r.position.y + 7.5), Vector3(x1 + 0.5, y, r.end.y - 2.0), Vector3(r.position.x + 9.0, y, r.end.y - 3.0)]: trees.append(q)
	# totem
	var tp := Vector3(x1 + 2.2, y, r.position.y + 3.0); g.box(M.paint, tp + Vector3(0, 2.9, 0), Vector3(0.28, 5.8, 1.7), yel); g.box(M.paint, tp + Vector3(0, 0.4, 0), Vector3(0.3, 0.8, 1.72), blu); circles.append(Vector3(tp.x, tp.z, 0.8))
	for sd in [-1.0, 1.0]: var o := tp + Vector3(sd * 0.146, 4.6, 0); var rt := Vector3(0, 0, -sd); g.quad(pb, o - rt * 0.75 - Vector3(0, 0.75, 0), o + rt * 0.75 - Vector3(0, 0.75, 0), o + rt * 0.75 + Vector3(0, 0.75, 0), o - rt * 0.75 + Vector3(0, 0.75, 0))
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0, 0, 0); g.node(self)
	for sz in [-1.0, 1.0]:
		var l := OmniLight3D.new(); l.position = Vector3(cx, y + H - 0.6, zc + sz * 4.0); l.omni_range = 13.0; l.light_color = Color(1.0, 0.95, 0.85); l.light_energy = 0.0; l.visible = false; add_child(l); st_lights.append(l)
var st_lights: Array = []

## personnes scannees, immobiles : telephone, agent de nettoyage
func _people() -> void:
	var lod := 0 if Gfx.PC else 1
	for q in [["phone", "phone", Vector3(-6.6 - 2.6, 0, 88.0), 1.4], ["phone", "phone", Vector3(-247.2 + 2.6, 0, 172.0), -1.2], ["worker", "worker_a", Vector3(-88.8 - 2.6, 0, -78.0), 2.0], ["worker", "worker_a", Vector3(9.4, 0, 118.0), -1.9], ["phone", "phone", Vector3(9.8, 0, 60.0), 0.4]]:
		var sc: Node = (load("res://models/%s_%d.glb" % [q[0], lod]) as PackedScene).instantiate(); var mi := MeshInstance3D.new()
		for c in [sc] + sc.find_children("*", "MeshInstance3D", true, false): if c is MeshInstance3D: mi.mesh = c.mesh
		sc.free(); var m := _pic(q[1], 0.8); m.metallic_specular = 0.3
		if q[0] == "worker": m.normal_enabled = true; m.normal_texture = load("res://models/tex/worker_b.png")
		mi.material_override = m; mi.position = q[2] + Vector3.UP * CURB; mi.rotation.y = q[3]; mi.visibility_range_end = 120.0; add_child(mi); circles.append(Vector3(q[2].x, q[2].z, 0.3))

func _split(L: float, a: float, b: float) -> Array:
	var n := maxi(1, roundi(L / rng.randf_range(a, b))); var o := []; var s := 0.0
	for i in n: o.append(rng.randf_range(0.85, 1.15)); s += o[-1]
	for i in n: o[i] *= L / s
	return o

## Magasins : enseigne, store et vitrine decoupes dans l'image shops.png, poses dans une travee d'arcade.
const SHOP_X := [[14, 380, 22, 366], [400, 758, 406, 750], [780, 1140, 790, 1122], [1158, 1524, 1164, 1510]]     # pixels : enseigne x0 x1, vitrine x0 x1
const SHOP_NAMES := [["مخبزة", "حلويات"], ["مقهى", "بيتزا"], ["صيدلية"], ["مواد غذائية", "فواكه"]]
const SHOP_INK := [Color(0.16, 0.1, 0.04), Color(0.98, 0.94, 0.84), Color(0.04, 0.3, 0.15), Color(0.98, 0.95, 0.85)]
const SHOP_EDGE := [Color(0.62, 0.45, 0.17), Color(0.36, 0.1, 0.13), Color(0.1, 0.36, 0.2), Color(0.38, 0.42, 0.26)]
var fac: Array = []          # facades visibles du bloc en cours : [origine, droite, normale, longueur, travees]
var shop_spots: Array = []   # [centre, normale] de chaque magasin (captures d'ecran)

func _shop(g: Geo, f: Array, bay: int, kind: int, awning: bool, name_i: int) -> void:
	var r: Vector3 = f[1]; var n: Vector3 = f[2]; var bw: float = f[3] / f[4]; var X: Array = SHOP_X[kind]; var up := Vector3.UP
	var uw := clampf(bw * 0.95, 2.2, 2.8); var c: Vector3 = f[0] + r * ((bay + 0.5) * bw) + up * CURB
	var fh := uw * 454.0 / float(X[3] - X[2]); var a := c - r * (uw / 2) + n * 0.05
	shop_spots.append([c, n])
	g.quad(M.shop, a, a + r * uw, a + r * uw + up * fh, a + up * fh, Rect2(X[2] / 1536.0, 412 / 1024.0, (X[3] - X[2]) / 1536.0, 454 / 1024.0), Color.WHITE, Color.WHITE, Vector2(1.0, 0))
	var sw := uw + 0.12; var hs := uw * 140.0 / float(X[1] - X[0]); var sa := c - r * (sw / 2) + n * 0.2 + up * fh
	g.quad(M.shop, sa, sa + r * sw, sa + r * sw + up * hs, sa + up * hs, Rect2(X[0] / 1536.0, 150 / 1024.0, (X[1] - X[0]) / 1536.0, 140 / 1024.0), Color.WHITE, Color.WHITE, Vector2(0.22, 0))
	g.box(M.paint, c + up * (fh + hs / 2) + n * 0.08, Vector3(sw, hs, 0.16), Color(0.09, 0.09, 0.09), 1.0, atan2(n.x, n.z), true)
	if awning:
		var w := uw / 2 + 0.08; var q0 := c + up * (fh + 0.03) + n * 0.21; var q1 := q0 + n * 1.15 - up * 0.6; var e: Color = SHOP_EDGE[kind]
		g.quad(M.shop, q1 - r * w, q1 + r * w, q0 + r * w, q0 - r * w, Rect2(X[0] / 1536.0, 298 / 1024.0, (X[1] - X[0]) / 1536.0, 98 / 1024.0))
		g.quad(M.paint, q1 + r * w - n * 0.01, q1 - r * w - n * 0.01, q0 - r * w, q0 + r * w, Rect2(0, 0, 1, 1), e * 0.4)
		g.quad(M.paint, q1 - r * w - up * 0.18, q1 + r * w - up * 0.18, q1 + r * w, q1 - r * w, Rect2(0, 0, 1, 1), e * 0.9)
	var names: Array = SHOP_NAMES[kind]; var l := Label3D.new(); l.text = names[name_i % names.size()]; l.font = load("res://assets/Tajawal-Bold.ttf"); l.font_size = 72
	l.pixel_size = clampf(sw * 0.72 / (maxi(4, l.text.length()) * 40.0), 0.004, 0.0075); l.outline_size = 0; l.modulate = SHOP_INK[kind]; l.shaded = false; l.double_sided = false
	l.position = c + up * (fh + hs / 2) + n * 0.24; l.rotation.y = atan2(n.x, n.z); l.visibility_range_end = 55.0; l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	add_child(l)

func _shop_signs(b: Rect2) -> void:
	var g := Geo.new(); var used := {}
	for s in 4:
		for k in 2:
			if rng.randf() < 0.2: continue
			var t := rng.randf_range(0.14, 0.4) + k * 0.45
			var n: Vector3 = [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)][s]
			var p: Vector3
			match s:
				0: p = Vector3(lerpf(b.position.x, b.end.x, t), 0, b.end.y)
				1: p = Vector3(b.end.x, 0, lerpf(b.position.y, b.end.y, t))
				2: p = Vector3(lerpf(b.position.x, b.end.x, t), 0, b.position.y)
				3: p = Vector3(b.position.x, 0, lerpf(b.position.y, b.end.y, t))
			var kind := (rng.randi() % 5) % 4; var awning := rng.randf() < 0.75
			if awning: rng.randi()
			var ni := rng.randi()
			var f = null          # facade a arcades qui porte ce point
			for q in fac:
				var u: float = (p - q[0]).dot(q[1])
				if (q[2] as Vector3).dot(n) > 0.9 and absf((p - q[0]).dot(n)) < 0.4 and u > 0.0 and u < q[3]: f = q; break
			if f == null: continue
			var bay := int(floorf((p - f[0]).dot(f[1]) / (f[3] / f[4])))
			var q2 := RandomNumberGenerator.new(); q2.seed = hash(Vector2(p.x, p.z))        # tirage a part : ne decale pas le reste de la ville
			for j in q2.randi_range(1, 3):
				var key := Vector3i(100 + fac.find(f), 0, bay + j)
				if bay + j >= f[4] or used.has(key): break
				used[key] = true; _shop(g, f, bay + j, kind, awning or j > 0, ni + j)
				kind = (kind + 1 + q2.randi() % 3) % 4
	var q3 := RandomNumberGenerator.new(); q3.seed = hash(b.position)          # d'autres boutiques au hasard des travees
	for fi in fac.size():
		var f: Array = fac[fi]
		for bay in f[4]:
			var key := Vector3i(100 + fi, 0, bay)
			if q3.randf() < 0.19 and not used.has(Vector3i(100 + fi, 0, bay - 1)): used[key] = true; _shop(g, f, bay, q3.randi() % 4, q3.randf() < 0.8, q3.randi())
	fac.clear(); g.node(self, false, 150.0)

func _garden(g: Geo, r: Rect2) -> void:
	# place de la Grande Poste, face au sud
	var c := r.get_center(); var W := 20.0; var H := 21.5; var z := c.y - 8.0; var D := 24.0; var cream := Color(0.97, 0.95, 0.9)
	var x0 := c.x - W / 2; var x1 := c.x + W / 2; var y0 := 1.5
	g.quad(M.poste, Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y0 + H, z), Vector3(x0, y0 + H, z))
	for s in [-1.0, 1.0]:
		var tx0 = c.x + s * (W / 2 + 2.6); var R := 3.4
		# tour : demi-cylindre texture, couronne et coupole
		var n := 14
		for i in n:
			var a0 := PI * i / n; var a1 := PI * (i + 1) / n
			var p := Vector3(tx0 - cos(a0) * R, 0, z - 0.4 + sin(a0) * R); var q := Vector3(tx0 - cos(a1) * R, 0, z - 0.4 + sin(a1) * R)
			g.quad(M.tour, p + Vector3.UP * y0, q + Vector3.UP * y0, q + Vector3.UP * (y0 + H + 1.6), p + Vector3.UP * (y0 + H + 1.6), Rect2(float(i) / n, 0, 1.0 / n, 1), cream)
		g.tube(M.plaster, Vector3(tx0, y0 + H + 1.6, z - 0.4), Vector3(tx0, y0 + H + 2.2, z - 0.4), R + 0.25, R + 0.25, 20, cream, Vector2(6, 0.3))
		g.tube(M.plaster, Vector3(tx0, y0 + H + 2.2, z - 0.4), Vector3(tx0, y0 + H + 5.0, z - 0.4), R * 0.82, R * 0.82, 20, cream, Vector2(5, 0.8))
		for i in 10:
			var an := TAU * i / 10.0; g.box(M.paint, Vector3(tx0 + cos(an) * R * 0.82, y0 + H + 3.7, z - 0.4 + sin(an) * R * 0.82), Vector3(0.6, 1.3, 0.12), Color(0.08, 0.08, 0.09), 1.0, PI / 2 - an)
		for i in 7:
			var t0 := PI / 2 * i / 7.0; var t1 := PI / 2 * (i + 1) / 7.0; var rr := R * 0.86
			g.tube(M.plaster, Vector3(tx0, y0 + H + 5.0 + sin(t0) * rr * 1.25, z - 0.4), Vector3(tx0, y0 + H + 5.0 + sin(t1) * rr * 1.25, z - 0.4), cos(t0) * rr, cos(t1) * rr, 20, cream, Vector2(4, 0.3), false)
		# ailes laterales
		var xe = c.x + s * (W / 2 + 5.6)
		var p0 := Vector3(xe, y0 - 1.4, z if s > 0 else z - D); var p1 := Vector3(xe, y0 - 1.4, z - D if s > 0 else z)
		var up := Vector3.UP * (H + 1.0)
		g.quad(M.colonial, p0, p1, p1 + up, p0 + up, Rect2(0, 0, 1.4, 2.0), cream)
		g.box(M.paint, Vector3(c.x + s * 9, y0 + H + 0.5, z - 1.5), Vector3(0.2, 1.0, 0.2), cream)
	var hw2 := W / 2 + 5.6
	g.quad(M.colonial, Vector3(c.x + hw2, 0.1, z - D), Vector3(c.x - hw2, 0.1, z - D), Vector3(c.x - hw2, H + 1.1, z - D), Vector3(c.x + hw2, H + 1.1, z - D), Rect2(0, 0, 2, 2.0), cream)
	g.top(M.plaster, c.x - hw2, z - D, c.x + hw2, z - 0.1, H + 1.1, 0.2, cream * 0.8)
	g.box(M.plaster, Vector3(c.x, 0.8, z - 2), Vector3(hw2 * 2, 1.4, 4.6), cream * 0.9, 0.3)
	for i in 7: g.box(M.plaster, Vector3(c.x, 0.1 + (1.4 - i * 0.2) / 2, z + 0.4 + i * 0.42), Vector3(W - 1.0 + i * 0.5, 1.4 - i * 0.2, 0.46), cream * 0.88, 0.4)
	g.tube(M.metal, Vector3(c.x, y0 + H - 0.5, z - 0.6), Vector3(c.x, y0 + H + 6.0, z - 0.6), 0.06, 0.04, 6, Color(0.8, 0.8, 0.8)); _flag(g, Vector3(c.x, y0 + H + 5.9, z - 0.6), Vector3(1, 0, 0.1).normalized(), 2.6, 1.75)
	rects.append(Rect2(c.x - hw2, z - D, hw2 * 2, D + 3.0))
	# parterres et bancs
	for s in [-1.0, 1.0]:
		for k in 2:
			var bc := Vector2(c.x + s * (17.0 + k * 13.0), c.y + 17.0); var sz := Vector2(9.0, 12.0)
			g.box(M.plaster, Vector3(bc.x, 0.32, bc.y), Vector3(sz.x + 0.6, 0.42, sz.y + 0.6), cream * 0.85, 0.3); g.top(M.plaster, bc.x - sz.x / 2, bc.y - sz.y / 2, bc.x + sz.x / 2, bc.y + sz.y / 2, 0.55, 0.4, Color(0.13, 0.2, 0.06))
			rects.append(Rect2(bc - sz / 2 - Vector2(0.3, 0.3), sz + Vector2(0.6, 0.6)))
			for i in 8: shrubs.append(Vector3(bc.x + rng.randf_range(-3.6, 3.6), 0.5, bc.y + rng.randf_range(-5, 5)))
			palms.append(Vector3(bc.x, 0.5, bc.y)); trees.append(Vector3(bc.x + s * 2, 0.5, c.y - 12.0 - k * 8.0) if k == 1 else Vector3(bc.x, 0.5, bc.y - 4.5))
	for x in [-6.0, 6.0]: g.box(M.paint, Vector3(c.x + x, 0.62, c.y + 20), Vector3(2.2, 0.1, 0.6), Color(0.3, 0.18, 0.09)); g.box(M.paint, Vector3(c.x + x, 0.36, c.y + 20), Vector3(1.8, 0.42, 0.4), Color(0.5, 0.5, 0.48))

func _flag(g: Geo, o: Vector3, d: Vector3, w: float, h: float) -> void:
	var n := 14; var sd := d.cross(Vector3.UP); var f := func(t: float) -> Vector3: return o + d * w * t + sd * sin(t * 5.0) * 0.12 * w * t + Vector3.DOWN * t * t * h * 0.22
	for i in n:
		var a: Vector3 = f.call(i / float(n)); var b: Vector3 = f.call((i + 1) / float(n)); g.quad(M.flag, a - Vector3.UP * h, b - Vector3.UP * h, b, a, Rect2(i / float(n), 0, 1.0 / n, 1))

func _ring() -> void:
	# cote ouest, nord et sud : la ville continue
	var g := Geo.new()
	var xw: float = XS[-1] - 6.5
	for part in [[ZS[0] - 30.0, 35.5], [48.5, ZS[-1] + 30.0]]:
		slab(g, Rect2(xw - 24, part[0], 24, part[1] - part[0]))
		var z0: float = part[0] + SW; var ws := _split(part[1] - part[0] - SW * 2.0, 15.0, 22.0)
		for i in ws.size():
			var v := 2 | 8
			if i == 0: v |= 4
			if i == ws.size() - 1: v |= 1
			building(g, xw - SW - 6.5, z0 + ws[i] / 2, 13, ws[i], v); z0 += ws[i]
	g.top(M.road, xw - 24.0, 35.5, XS[-1] - 11.0, 48.5, 0.0, 0.34)
	g.node(self)
	for s in [-1, 1]:
		g = Geo.new()
		var zz: float = s * (294.0 + 6.5)
		var r := Rect2(xw, minf(zz, zz + s * 24.0), -xw + 17.0, 24.0)
		slab(g, r)
		var x := xw + 0.0
		while x < 6.0:
			var w := minf(rng.randf_range(15, 22), 17.0 - x) if x < -14 else 17.0 - x
			building(g, x + w / 2, zz + s * (SW + 6.5), w, 13, 4 if s > 0 else 1); x += w
		g.node(self)

func _coast() -> void:
	var g := Geo.new(); var x0 := 8.0; var x1 := 17.0; var L := 602.0
	slab(g, Rect2(x0, -L / 2, x1 - x0, L))
	var stone := Color(0.93, 0.9, 0.84)
	g.quad(M.plaster, Vector3(x1, -8, L / 2 + 30), Vector3(x1, -8, -L / 2 - 30), Vector3(x1, CURB, -L / 2 - 30), Vector3(x1, CURB, L / 2 + 30), Rect2(0, 0, 130, 1.6), stone * 0.6, stone * 0.9)
	g.box(M.plaster, Vector3(x1 - 0.25, CURB + 0.12, 0), Vector3(0.5, 0.24, L), stone, 0.3)
	g.box(M.plaster, Vector3(x1 - 0.25, CURB + 1.02, 0), Vector3(0.46, 0.16, L), stone, 0.3, 0.0, true)
	g.node(self)
	var z := -L / 2
	while z < L / 2:
		var bal := Geo.new(); var ze := z + 86.0
		while z < ze - 0.01 and z < L / 2:
			bal.tube(M.plaster, Vector3(x1 - 0.25, CURB + 0.24, z), Vector3(x1 - 0.25, CURB + 0.6, z), 0.07, 0.11, 5, stone, Vector2(1, 1), false)
			bal.tube(M.plaster, Vector3(x1 - 0.25, CURB + 0.6, z), Vector3(x1 - 0.25, CURB + 0.95, z), 0.11, 0.06, 5, stone, Vector2(1, 1), false)
			if absf(fposmod(z + 0.2, 8.0)) < 0.4: bal.box(M.plaster, Vector3(x1 - 0.25, CURB + 0.6, z), Vector3(0.6, 1.2, 0.6), stone, 0.4)
			z += 0.4
		var bn := bal.node(self, true, 120.0); 
	rects.append(Rect2(x1 - 0.5, -400, 30, 800))
	var sea := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(9000, 16000) if Gfx.PC else Vector2(3000, 5000); sea.mesh = pm; sea.position = Vector3(pm.size.x * 0.5, -6.0, 0)
	sea.material_override = shm("sea", {nrm = tx("water_n")}); sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(sea); M.sea = sea.material_override
	# jetee, phare, bateaux, bacs
	g = Geo.new()
	g.box(M.plaster, Vector3(170, -4.8, -40), Vector3(9, 4.4, 330), Color(0.62, 0.58, 0.52), 0.3)
	for i in 120: g.box(M.plaster, Vector3(176 + rng.randf() * 4, -5.6 + rng.randf(), -200 + i * 2.7), Vector3(2.6, 2.0, 2.4), Color(0.5, 0.47, 0.43), 0.3, rng.randf() * 3)
	var lp := Vector3(170, -2.6, -192)
	g.tube(M.plaster, lp, lp + Vector3(0, 15, 0), 2.4, 1.7, 14, Color(1, 1, 1), Vector2(3, 4)); g.tube(M.paint, lp + Vector3(0, 15, 0), lp + Vector3(0, 15.6, 0), 2.5, 2.5, 14, Color(0.6, 0.1, 0.08))
	g.tube(M.lamp, lp + Vector3(0, 15.6, 0), lp + Vector3(0, 17.4, 0), 1.2, 1.2, 10, Color(0.9, 0.9, 0.8)); g.tube(M.paint, lp + Vector3(0, 17.4, 0), lp + Vector3(0, 19, 0), 1.6, 0.1, 10, Color(0.6, 0.1, 0.08))
	for i in 14:
		var p := Vector3(rng.randf_range(34, 145), -5.9, rng.randf_range(-190, 230)); var yw := rng.randf() * TAU
		var hull: Color = [Color(0.1, 0.25, 0.5), Color(0.85, 0.85, 0.82), Color(0.1, 0.4, 0.35), Color(0.6, 0.12, 0.1)][i % 4]
		g.box(M.paint, p + Vector3(0, 0.5, 0), Vector3(2.6, 1.3, 7.5), hull, 1.0, yw); g.box(M.paint, p + Vector3(0, 1.2, 0), Vector3(2.8, 0.16, 7.8), Color(0.9, 0.88, 0.8), 1.0, yw)
		g.box(M.paint, p + Basis(Vector3.UP, yw) * Vector3(0, 2.1, 1.2), Vector3(1.7, 1.7, 2.2), Color(0.9, 0.9, 0.88), 1.0, yw); g.tube(M.paint, p + Vector3(0, 1, 0), p + Vector3(0, 6.5, 0), 0.07, 0.04, 5, Color(0.3, 0.25, 0.2))
	for q in [Vector3(620, -6, -260), Vector3(760, -6, 180)]:
		g.box(M.paint, q + Vector3(0, 6, 0), Vector3(20, 12, 120), Color(0.14, 0.18, 0.26)); g.box(M.paint, q + Vector3(0, 20, 42), Vector3(18, 16, 14), Color(0.85, 0.85, 0.83))
		for k in 5: g.box(M.paint, q + Vector3(0, 16, -44 + k * 16), Vector3(17, 8, 14), [Color(0.55, 0.2, 0.1), Color(0.12, 0.3, 0.5), Color(0.6, 0.45, 0.1)][k % 3])
	g.node(self)

func base_hill(x: float, z: float) -> float:
	var dx := maxf(0.0, -281.0 - x); var dz := maxf(0.0, absf(z) - 330.0)
	var d := sqrt(dx * dx + dz * dz)
	if d <= 0.0: return -3.0
	var coast := smoothstep(45.0, -160.0, x)
	var h := 62.0 * smoothstep(0.0, 270.0, d) + 40.0 * smoothstep(240.0, 700.0, d) + 45.0 * smoothstep(400.0, 1000.0, d)
	h *= 0.86 + 0.2 * sin(x * 0.011 + 1.3) * cos(z * 0.009) + 0.06 * sin(z * 0.031 + x * 0.02)
	return h * coast + 1.0 - (1.0 - coast) * 9.0

func hill(x: float, z: float) -> float:
	var b := base_hill(x, z)
	if b <= -3.0: return b
	var f := hillroad.flat(x, z)
	return lerpf(b, f.y, f.x) if f.x > 0.0 else b

const FX0 := -650.0
const FX1 := -275.0
const FZ0 := -125.0
const FZ1 := 275.0
func _terrain(x0: float, x1: float, z0: float, z1: float, st: float, fine: bool) -> void:
	var nx := roundi((x1 - x0) / st) + 1; var nz := roundi((z1 - z0) / st) + 1; var P := []; var C := []; var I := []; var mask := []
	for i in nx:
		var row := PackedVector3Array(); var cr := PackedColorArray(); var ir := PackedByteArray(); var x := x0 + i * st
		for j in nz:
			var z := z0 + j * st; var h := hill(x, z)
			if fine and (i == 0 or i == nx - 1):      # raccord sans fissure avec la grille large
				var za := floorf(z / 25.0) * 25.0; h = lerpf(hill(x, za), hill(x, za + 25.0), (z - za) / 25.0)
			elif fine and (j == 0 or j == nz - 1):
				var xa := floorf(x / 25.0) * 25.0; h = lerpf(hill(xa, z), hill(xa + 25.0, z), (x - xa) / 25.0)
			row.append(Vector3(x, h, z)); ir.append(1 if fine and hillroad.inner(x, z) else 0)
			var k := 0.5 + 0.5 * sin(x * 0.03) * cos(z * 0.041); cr.append(Color(0.62, 0.7, 0.5).lerp(Color(0.98, 0.9, 0.74), k))
		P.append(row); C.append(cr); I.append(ir)
	for i in nx - 1:
		var mr := PackedByteArray()
		for j in nz - 1:
			var ok := maxf(maxf(P[i][j].y, P[i + 1][j].y), maxf(P[i][j + 1].y, P[i + 1][j + 1].y)) > -2.5
			if fine: ok = ok and not (I[i][j] == 1 and I[i + 1][j] == 1 and I[i][j + 1] == 1 and I[i + 1][j + 1] == 1)
			else:
				var cx: float = P[i][j].x + st * 0.5; var cz: float = P[i][j].z + st * 0.5
				ok = ok and not (cx > FX0 and cx < FX1 and cz > FZ0 and cz < FZ1)
			mr.append(1 if ok else 0)
		mask.append(mr)
	var g := Geo.new(); g.grid(M.ground, P, Color.WHITE, Vector2.ONE, false, 0.15, mask, C); g.node(self, false)

func _hills() -> void:
	_terrain(-1000.0, 75.0, -1100.0, 1100.0, 25.0, false)
	_terrain(FX0, FX1, FZ0, FZ1, 5.0, true)
	# maisons blanches en amphitheatre
	var hg := Geo.new()
	for s in 4:
		var n: Vector3 = [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)][s]; var r := Vector3(n.z, 0, -n.x)
		var o := n * 0.5 - r * 0.5
		hg.quad(M.colonial, o, o + r, o + r + Vector3.UP, o + Vector3.UP, Rect2(0, 0, 1, 1))
	hg.quad(M.plaster, Vector3(-0.5, 1, 0.5), Vector3(0.5, 1, 0.5), Vector3(0.5, 1, -0.5), Vector3(-0.5, 1, -0.5), Rect2(0, 0, 1, 1), Color(0.7, 0.66, 0.6))
	var tr := []
	for i in 9000:
		if tr.size() >= 1500: break
		var p := Vector2(rng.randf_range(-820, 20), rng.randf_range(-900, 900)); var h := base_hill(p.x, p.y)
		if h < 2.0 or h > 118.0 or rng.randf() < h / 190.0: continue
		if hillroad.flat(p.x, p.y).x > 0.0: continue
		var w := rng.randf_range(12, 22)
		tr.append(Transform3D(Basis(Vector3.UP, roundf(rng.randf() * 4) * PI / 2 + rng.randf_range(-0.2, 0.2)).scaled(Vector3(w, rng.randf_range(9, 20), w)), Vector3(p.x, h - 3.0, p.y)))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = hg.mesh(); mm.instance_count = tr.size()
	for i in tr.size(): mm.set_instance_transform(i, tr[i]); mm.set_instance_color(i, TINT_C[i % 5] * rng.randf_range(0.8, 1.0) * 0.74)
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	# pins : foret sur les pentes, plus dense autour du monument
	var fg := Geo.new()
	for i in 5:
		var yw := i * 1.257; var d := Vector3(cos(yw), 0, sin(yw)); var o := Vector3(0, 5.0 + (i % 2) * 1.2, 0) + d.cross(Vector3.UP) * 1.2
		_card(fg, o, d * 4.4, Vector3.UP * 3.0, Color(0.7, 0.78, 0.68), Vector3.INF, M.pine)
	_card(fg, Vector3(0, 6.6, 0), Vector3(4.2, 0, 0), Vector3(0, 0, 4.2), Color(0.8, 0.88, 0.74), Vector3.INF, M.pine)
	fg.tube(M.bark, Vector3.ZERO, Vector3(0, 4.6, 0), 0.32, 0.2, 5, Color(0.5, 0.4, 0.34), Vector2(1, 1.5), false)
	pine_mesh = fg.mesh()
	var pn := Geo.new(); var q := RandomNumberGenerator.new(); q.seed = 5; var bk := Color(0.52, 0.42, 0.36)
	pn.tube(M.bark, Vector3.ZERO, Vector3(0.12, 2.6, 0.05), 0.30, 0.23, 8, bk, Vector2(1.5, 1.2), false); pn.tube(M.bark, Vector3(0.12, 2.6, 0.05), Vector3(-0.05, 5.4, 0.15), 0.23, 0.13, 7, bk, Vector2(1.5, 1.2), false)
	for lb in [[Vector3(0, 6.9, 0.1), 1.9, 9], [Vector3(1.7, 5.5, 0.6), 1.5, 7], [Vector3(-1.6, 5.9, -0.5), 1.6, 7], [Vector3(0.3, 5.2, -1.9), 1.35, 6], [Vector3(-0.5, 4.9, 1.8), 1.3, 6], [Vector3(1.0, 6.4, -1.0), 1.4, 6]]:
		pn.tube(M.bark, Vector3(0.0, lb[0].y - 1.7, 0.1), lb[0] - Vector3.UP * 0.2, 0.09, 0.04, 5, bk * 0.9, Vector2.ONE, false)
		for i in lb[2]:
			var h: float = 1.0 - 1.6 * (i + 0.5) / lb[2]; var an = i * 2.39996; var rr := sqrt(maxf(0.0, 1.0 - h * h)); var d := Vector3(cos(an) * rr, h * 0.55, sin(an) * rr); var pos: Vector3 = lb[0] + d * lb[1] * 0.62
			var x := d.cross(Vector3(q.randf_range(-1, 1), 1.4, q.randf_range(-1, 1))).normalized(); var y := x.cross(d).normalized().lerp(d, 0.4).normalized(); var sz: float = lb[1] * q.randf_range(0.62, 0.85)
			_card(pn, pos, x * sz, y * sz, Color(1, 1, 1) * lerpf(0.60, 1.15, clampf((pos.y - 4.2) / 3.4, 0.0, 1.0)), Vector3(0, 4.2, 0), M.pine)
	pine_near = pn.mesh()
	for i in 9000:
		if pines.size() >= 1700: break
		var p: Vector2 = Vector2(Hill.EC.x, Hill.EC.y) + Vector2.from_angle(rng.randf() * TAU) * (Hill.ER + 9.0 + 170.0 * sqrt(rng.randf())) if i % 3 > 0 else Vector2(rng.randf_range(-900, 10), rng.randf_range(-900, 900))
		if base_hill(p.x, p.y) < 6.0 or hillroad.inner(p.x, p.y, 1.5): continue
		var ve := p - Vector2(Hill.EC.x, Hill.EC.y)      # vue degagee vers la ville et la baie
		if ve.x > 0.0 and ve.length() < 150.0 and absf(ve.angle()) < 0.75: continue
		var sc := rng.randf_range(0.9, 1.7); pines.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.35), sc)), Vector3(p.x, hill(p.x, p.y) - 0.5, p.y)))

var palms: Array = []
var trees: Array = []
var shrubs: Array = []

func _card(g: Geo, c: Vector3, u: Vector3, v: Vector3, col: Color, center := Vector3.INF, mat = null) -> void:
	if mat == null: mat = M.leaves
	g.quad(mat, c - u - v, c + u - v, c + u + v, c - u + v, Rect2(0, 0, 1, 1), col * 0.80, col * 1.12, Vector2(1, 0))
	var s = g.s[mat]; var k: int = s.n.size() - 4; var o := center if center != Vector3.INF else c - Vector3.UP * 2.0
	for i in 4: s.n[k + i] = (s.v[k + i] - o).normalized()

## decalque de chaussee : case de decals.png posee a plat (p = centre, rt = droite, fw = avant)
func decal(g: Geo, p: Vector3, rt: Vector3, fw: Vector3, w: float, l: float, cell: int, col := Color.WHITE) -> void:
	var u := rt * w * 0.5; var v := fw * l * 0.5; var e := 0.006
	g.quad(M.decal, p - u - v, p + u - v, p + u + v, p - u + v, Rect2((cell % 4) * 0.25 + e, floorf(cell / 4.0) * 0.25 + e, 0.25 - 2 * e, 0.25 - 2 * e), col)

## grand ficus : tronc noueux, charpentieres, houppier en trois masses
func big_tree() -> Array:
	var q := RandomNumberGenerator.new(); q.seed = 11; var g := Geo.new(); var bk := Color(0.60, 0.55, 0.49); var tips := []
	var a0 := Vector3(0, -0.4, 0); var a1 := Vector3(0.12, 1.3, 0.05); var a2 := Vector3(0.05, 2.5, 0.12)
	g.tube(M.bark, a0, Vector3(0.02, 0.35, 0), 0.62, 0.40, 10, bk, Vector2(2, 0.5), false); g.tube(M.bark, Vector3(0.02, 0.35, 0), a1, 0.40, 0.34, 10, bk, Vector2(2, 0.7), false); g.tube(M.bark, a1, a2, 0.34, 0.30, 10, bk, Vector2(2, 0.8), false)
	for i in 6:
		var an := i * 1.047 + q.randf_range(-0.25, 0.25); var d := Vector3(cos(an), 0, sin(an)); var m := a2 + d * q.randf_range(0.9, 1.3) + Vector3.UP * q.randf_range(0.9, 1.5); var t := m + d * q.randf_range(0.9, 1.6) + Vector3.UP * q.randf_range(0.7, 1.5)
		g.tube(M.bark, a2 - Vector3.UP * 0.25, m, 0.19, 0.12, 7, bk * 0.95, Vector2(1, 1), false); g.tube(M.bark, m, t, 0.12, 0.05, 6, bk * 0.9, Vector2(1, 1), false); tips.append(t)
	var lod := Geo.new(); lod.tube(M.bark, a0, a2, 0.42, 0.30, 6, bk, Vector2(2, 2), false)
	var lobes := [[Vector3(0, 5.7, 0), Vector3(2.7, 1.5, 2.7), 30]]
	for t in tips: lobes.append([t + Vector3.UP * 0.3, Vector3(1.55, 1.0, 1.55), 11])
	for lb in lobes:
		for i in lb[2]:
			var h: float = 1.0 - 1.75 * (i + 0.5) / lb[2]; var an = i * 2.39996 + q.randf() * 0.5; var rr := sqrt(maxf(0.0, 1.0 - h * h)); var d := Vector3(cos(an) * rr, h, sin(an) * rr); var pos: Vector3 = lb[0] + d * lb[1]
			var x := d.cross(Vector3(q.randf_range(-1, 1), 1, q.randf_range(-1, 1))).normalized(); var y := x.cross(d).normalized().lerp(d, 0.45).normalized(); var sz := q.randf_range(0.95, 1.4)
			var lum := lerpf(0.62, 1.22, clampf((pos.y - 3.2) / 4.0, 0.0, 1.0)) * q.randf_range(0.88, 1.1); _card(g, pos, x * sz, y * sz, Color(1.0, 1.0, 0.94) * lum, Vector3(0, 3.6, 0))
	for i in 5: var a := i * PI / 5; _card(lod, Vector3(0, 5.1, 0), Vector3(cos(a), 0, sin(a)) * 4.0, Vector3.UP * 2.3, Color(0.92, 0.95, 0.86), Vector3(0, 3.6, 0))
	_card(lod, Vector3(0, 5.6, 0), Vector3(3.6, 0, 0), Vector3(0, 0, -3.6), Color(1.0, 1.02, 0.92), Vector3(0, 3.2, 0))
	return [g.mesh(), lod.mesh()]
var big_trees: Array = []

## vrais arbres (branches et feuilles modelisees) : complet de pres, allege ensuite, cartes au loin
var _tm := {}
func _tree_mesh(n: String, lod: int, lime: float) -> ArrayMesh:
	var m: ArrayMesh = (load("res://models/trees/%s_%d.res" % [n, lod]) as ArrayMesh).duplicate(); var k := n.substr(0, 3)
	if not _tm.has(k):
		var pin := k == "pin"; var b := shm("bark", {tex = load("res://models/trees/%s.png" % ("ecorcep" if pin else "ecorce")), nrm = load("res://models/trees/%s_n.png" % ("ecorcep" if pin else "ecorce")), lime = lime, tint = Color(0.78, 0.70, 0.62) if pin else Color(0.62, 0.58, 0.54)})
		var l := shm("foliage", {tex = load("res://models/trees/feuille_%s.png" % ("pin" if pin else "rue" if k == "rue" else "grand")), cut = 0.34, sat = 0.66 if not pin else 0.58, gain = 0.70 if not pin else 0.66, vary = 0.75}); _tm[k] = [b, l]
	for i in 2: m.surface_set_material(i, _tm[k][i])
	return m
func _real_trees(names: Array, tr: Array, card: Mesh, r0: float, r1: float, r2: float, Z: float, lime: float, shade := true) -> void:
	for i in names.size():
		var part := []; for j in tr.size(): if j % names.size() == i: part.append(tr[j])
		if part.is_empty(): continue
		if Gfx.PC and r0 > 0.0:
			_mm(_tree_mesh(names[i], 0, lime), part, false, r0, 0.0, Z)
			for q in _mm(_tree_mesh(names[i], 1, lime), part, true, r1, 0.0, Z).get_children(): q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		var m1 := _tree_mesh(names[i], 1, lime); var b := r0 if Gfx.PC else 0.0; var e := r1 if Gfx.PC else r1 * 0.62
		_mm(m1, part, shade, e, b, Z, Gfx.PC and r0 < 1.0); _mm(card, part, false, r2, e, Z)

func _ficus() -> void:
	# ficus taille des trottoirs d'Alger, tronc blanchi a la chaux
	for bi in blocks.size():
		var r := blocks[bi]; if r.size.x < 10.0 or r.size.x > 100.0 or r.size.y > 200.0: continue
		for e in 4:
			if e == 1 and r.end.x > -9.0: continue        # cote mer : palmiers
			var L := r.size.x if e % 2 == 0 else r.size.y; var u := 13.0
			while u < L - 11.0:
				var p: Vector3
				match e:
					0: p = Vector3(r.position.x + u, CURB, r.end.y - 1.0)
					1: p = Vector3(r.end.x - 1.0, CURB, r.position.y + u)
					2: p = Vector3(r.position.x + u, CURB, r.position.y + 1.0)
					3: p = Vector3(r.position.x + 1.0, CURB, r.position.y + u)
				if rng.randf() < 0.86 and not near_place(p, 4.0) and not (p.x < -172.0 and p.x > -180.0 and p.z > 64.0 and p.z < 104.0): trees.append(p)
				u += 9.3
	var g := Geo.new(); var lod := Geo.new(); var c := Vector3(0, 4.3, 0)
	g.tube(M.plaster, Vector3(0, -0.1, 0), Vector3(0.02, 1.25, 0), 0.19, 0.145, 8, Color(0.95, 0.94, 0.9), Vector2(1, 1), false); g.tube(M.bark, Vector3(0.02, 1.25, 0), Vector3(0.05, 2.3, 0.03), 0.145, 0.13, 8, Color(0.62, 0.56, 0.5), Vector2(1, 0.5), false)
	for i in 4:
		var a := i * 1.7; g.tube(M.bark, Vector3(0.05, 2.25, 0.03), Vector3(cos(a) * 1.1, 3.9 + 0.3 * (i % 2), sin(a) * 1.1), 0.085, 0.04, 5, Color(0.55, 0.5, 0.45), Vector2(1, 0.5), false)
	var q := RandomNumberGenerator.new(); q.seed = 4
	for i in 26:
		var a := i * 2.39996; var h := 1.0 - 2.0 * (i + 0.5) / 26.0; var rr := sqrt(1.0 - h * h); var d := Vector3(cos(a) * rr, h, sin(a) * rr)
		var pos := c + d * Vector3(1.45, 0.72, 1.45); var x := d.cross(Vector3(q.randf_range(-1, 1), 1, q.randf_range(-1, 1))).normalized(); var y := x.cross(d).normalized().lerp(d, 0.35).normalized(); var sz := q.randf_range(0.75, 1.0)
		_card(g, pos, x * sz, y * sz, Color(0.92, 1.0, 0.78) * q.randf_range(0.8, 1.15), c - Vector3.UP * 0.6)
	lod.tube(M.plaster, Vector3(0, -0.1, 0), Vector3(0, 1.25, 0), 0.19, 0.145, 5, Color(0.95, 0.94, 0.9), Vector2(1, 1), false); lod.tube(M.bark, Vector3(0, 1.25, 0), Vector3(0, 3.6, 0), 0.145, 0.1, 5, Color(0.6, 0.55, 0.5), Vector2(1, 1), false)
	for i in 4: var a := i * PI / 4; _card(lod, c + Vector3(0, 0.1, 0), Vector3(cos(a), 0, sin(a)) * 2.15, Vector3.UP * 1.5, Color(0.85, 0.95, 0.72), c - Vector3.UP)
	_card(lod, c + Vector3(0, 0.5, 0), Vector3(2, 0, 0), Vector3(0, 0, -2), Color(0.95, 1.05, 0.8), c - Vector3.UP * 2)
	var tr := []
	for p in trees:
		var sc := rng.randf_range(0.86, 1.18); tr.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.95, 1.12), sc)), p)); circles.append(Vector3(p.x, p.z, 0.25))
	_real_trees(["rue0", "rue1"], tr, lod.mesh(), 24.0, 75.0, 300.0, 24.0, 1.3)
	_real_trees(["grand0"], big_trees, big_tree()[1], 40.0, 110.0, 420.0, 40.0, 0.0)
	var sg := Geo.new()
	for i in 5: var a := i * PI / 5; _card(sg, Vector3(0, 0.5, 0), Vector3(cos(a), 0, sin(a)) * 0.9, Vector3.UP * 0.62, Color(0.9, 1.0, 0.75) if i % 2 else Color(1.06, 1.0, 1.06), Vector3(0, -0.5, 0), M.leaves if i % 2 else M.bougain)
	tr = []; for p in shrubs: tr.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), p))
	_mm(sg.mesh(), tr, false, 120.0)

func _bollards() -> void:
	var g := Geo.new(); var k := Color(0.035, 0.037, 0.04)
	g.tube(M.metal, Vector3(0, 0, 0), Vector3(0, 0.1, 0), 0.09, 0.085, 6, k); g.tube(M.metal, Vector3(0, 0.1, 0), Vector3(0, 0.82, 0), 0.055, 0.05, 6, k); g.tube(M.metal, Vector3(0, 0.82, 0), Vector3(0, 0.88, 0), 0.075, 0.075, 6, k); g.tube(M.metal, Vector3(0, 0.88, 0), Vector3(0, 1.0, 0), 0.06, 0.02, 6, k)
	var tr := []
	for r in blocks:
		if r.size.x < 10.0 or r.size.x > 100.0 or r.size.y > 200.0: continue
		for cx in [0, 1]:
			for cz in [0, 1]:
				var c := Vector2(r.end.x if cx else r.position.x, r.end.y if cz else r.position.y); var s := Vector2(-1.0 if cx else 1.0, -1.0 if cz else 1.0)
				for i in 5: for v in [Vector2(3.8 + i * 1.7, 0.5), Vector2(0.5, 3.8 + i * 1.7)]: var p: Vector2 = c + v * s; tr.append(Transform3D(Basis.IDENTITY, Vector3(p.x, CURB, p.y))); circles.append(Vector3(p.x, p.y, 0.08))
	_mm(g.mesh(), tr, false, 65.0, 0.0, 63.0)

func _furniture() -> void:
	_ficus(); _bollards()
	# palmiers
	var z := -282.0
	while z < 290.0:
		for x in [10.2, -11.0]:
			var ok := true
			for q in ZS: if absf(q - z) < 11.0 and x < 0: ok = false
			if ok and not near_place(Vector3(x, 0, z), 6.0): palms.append(Vector3(x, CURB, z))
		z += 14.0
	var g := Geo.new(); var pr := Vector3.ZERO
	for i in 9:
		var t := (i + 1) / 9.0; var p := Vector3(sin(t * 1.5) * 0.35, t * 7.2, 0)
		g.tube(M.bark, pr, p, lerpf(0.34, 0.24, (i) / 9.0) + (0.1 if i == 0 else 0.0), lerpf(0.34, 0.24, t), 9, Color(0.85, 0.82, 0.78), Vector2(1, 0.8), false); pr = p
	g.tube(M.bark, pr, pr + Vector3(0, 0.7, 0), 0.24, 0.4, 9, Color(0.7, 0.66, 0.5), Vector2(1, 0.8))
	pr.y += 0.5
	for i in 24:
		var an := i * 2.39996; var ring := i / 24.0
		var up := lerpf(1.25, -0.45, ring); var ln := lerpf(2.6, 3.5, sin(ring * PI)); var d := Vector3(cos(an), 0, sin(an)); var sd := Vector3(-d.z, 0, d.x)
		var a := pr; var ang := up; var seg := 5; var cc := Color(0.8, 0.9, 0.62).lerp(Color(0.95, 0.86, 0.55), ring * ring)
		for k in seg:
			var b := a + (d * cos(ang) + Vector3.UP * sin(ang)) * ln / seg
			var wd := sd * 0.52
			g.quad(M.leaf, a - wd, a + wd, b + wd, b - wd)      # UV reecrites ci-dessous
			var s = g.s[M.leaf]; var q: int = s.u.size() - 4; var u0 := k / float(seg); var u1 := (k + 1) / float(seg)
			s.u[q] = Vector2(u0, 1); s.u[q + 1] = Vector2(u0, 0); s.u[q + 2] = Vector2(u1, 0); s.u[q + 3] = Vector2(u1, 1)
			for e in 4: s.n[q + e] = (Vector3.UP * 0.8 + d * 0.5).normalized(); s.c[q + e] = cc
			a = b; ang -= lerpf(0.28, 0.42, ring)
	var tr := []
	for p in palms:
		tr.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.2)), p)); circles.append(Vector3(p.x, p.z, 0.4))
	_mm(g.mesh(), tr, true, 300.0)
	# lampadaires
	var lg := Geo.new(); var iron := Color(0.03, 0.034, 0.036); var gold := Color(0.42, 0.27, 0.07)
	lg.tube(M.metal, Vector3.ZERO, Vector3(0, 0.22, 0), 0.2, 0.17, 7, iron); lg.tube(M.metal, Vector3(0, 0.22, 0), Vector3(0, 0.95, 0), 0.115, 0.095, 7, iron); lg.tube(M.metal, Vector3(0, 0.95, 0), Vector3(0, 1.03, 0), 0.13, 0.13, 7, gold); lg.tube(M.metal, Vector3(0, 1.03, 0), Vector3(0, 5.6, 0), 0.07, 0.045, 6, iron)
	for y in [2.4, 4.9]: lg.tube(M.metal, Vector3(0, y, 0), Vector3(0, y + 0.09, 0), 0.08, 0.08, 6, gold)
	var pv := Vector3(0, 5.55, 0)
	for i in 6:
		var an := PI * (1.0 - (i + 1) / 6.0); var p := Vector3(0, 5.55 + sin(an) * 0.72, 0.72 + cos(an) * 0.72); lg.tube(M.metal, pv, p, 0.034, 0.03, 4, iron, Vector2.ONE, false); pv = p
	for i in 6:
		var an := PI * 1.75 * i / 6.0; var a2 := PI * 1.75 * (i + 1) / 6.0; var f := func(q: float) -> Vector3: return Vector3(0, 5.78 + sin(q) * (0.3 - q * 0.035), 0.55 - cos(q) * (0.3 - q * 0.035))
		lg.tube(M.metal, f.call(an), f.call(a2), 0.016, 0.016, 3, iron, Vector2.ONE, false)
	lg.tube(M.metal, Vector3(0, 5.55, 1.44), Vector3(0, 5.42, 1.44), 0.03, 0.09, 6, iron, Vector2.ONE, false); lg.tube(M.metal, Vector3(0, 5.42, 1.44), Vector3(0, 5.3, 1.44), 0.09, 0.24, 8, iron, Vector2.ONE, false)
	lg.tube(M.lamp, Vector3(0, 5.3, 1.44), Vector3(0, 5.02, 1.44), 0.17, 0.11, 8, Color(0.9, 0.87, 0.78))
	tr = []
	for r in blocks:
		if r.size.x < 10.0 or r.size.y > 200.0: continue
		for e in 4:
			for t in [0.2, 0.55, 0.88]:
				var p: Vector3; var yw: float
				match e:
					0: p = Vector3(lerpf(r.position.x, r.end.x, t), CURB, r.end.y - 0.6); yw = 0.0
					1: p = Vector3(r.end.x - 0.6, CURB, lerpf(r.position.y, r.end.y, t)); yw = PI / 2
					2: p = Vector3(lerpf(r.position.x, r.end.x, t), CURB, r.position.y + 0.6); yw = PI
					3: p = Vector3(r.position.x + 0.6, CURB, lerpf(r.position.y, r.end.y, t)); yw = -PI / 2
				tr.append(Transform3D(Basis(Vector3.UP, yw), p))
	z = -275.0
	while z < 290.0: tr.append(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(8.7, CURB, z))); z += 26.0
	for t in tr: circles.append(Vector3(t.origin.x, t.origin.z, 0.2))
	for q in [tr, hill_lamps]: for t in q: lamp_pts.append(t * Vector3(0, 5.0, 1.44))
	_mm(lg.mesh(), tr, true, 150.0, 0.0, 63.0); _mm(lg.mesh(), hill_lamps, true, 170.0, 0.0, 84.0)
	var pine_r := []; var pine_f := []      # pins du bord de route detailles, foret lointaine simplifiee
	for t in pines: (pine_r if hillroad.inner(t.origin.x, t.origin.z, 14.0) else pine_f).append(t)
	_real_trees(["pin0", "pin1"], pine_r, pine_mesh, 28.0, 100.0, 0.0, 40.0, 0.0)
	if Gfx.PC: _real_trees(["pin0", "pin1"], pine_f, pine_mesh, 0.0, 70.0, 0.0, 50.0, 0.0, false)
	else: _mm(pine_mesh, pine_f, false, 0.0, 0.0, 160.0)
	var dg := Geo.new(); dg.tube(M.metal, Vector3(0, 4.35, 0), Vector3(-0.75, 4.75, 0), 0.015, 0.012, 4, iron); _flag(dg, Vector3(-0.72, 4.72, 0), Vector3(-0.35, -0.94, 0).normalized(), 1.35, 0.0001)
	var fl := []; for i in tr.size(): if i % 3 == 0: fl.append(tr[i])
	var ds = dg.s[M.flag]; ds.v.clear(); ds.n.clear(); ds.t.clear(); ds.u.clear(); ds.w.clear(); ds.c.clear(); ds.i.clear()
	for sgn in 1:      # drapeau pendant le long du mat
		for i in 5:
			var y := func(t: float, w: float) -> Vector3: return Vector3(-0.08 - w * (0.78 - 0.25 * t), 4.75 - t * 1.25 + w * 0.02 - (1.0 - w) * 0.42, sin(t * 4.0 + w * 2.0) * 0.07)
			dg.quad(M.flag, y.call((i + 1) / 5.0, 0.0), y.call((i + 1) / 5.0, 1.0), y.call(i / 5.0, 1.0), y.call(i / 5.0, 0.0), Rect2(0, 0, 1, 1))
			var k2: int = ds.u.size() - 4; ds.u[k2] = Vector2((i + 1) / 5.0, 1); ds.u[k2 + 1] = Vector2((i + 1) / 5.0, 0); ds.u[k2 + 2] = Vector2(i / 5.0, 0); ds.u[k2 + 3] = Vector2(i / 5.0, 1)
	_mm(dg.mesh(), fl, true, 130.0)
	var pg := Geo.new(); pg.top(M.pool, -7.5, -5.5, 7.5, 9.5, 0.0); 
	var ps = pg.s[M.pool]; ps.u = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var tr2 := []
	for t in tr: tr2.append(t.translated(Vector3(0, 0.035, 0)))
	night_nodes.append(_mm(pg.mesh(), tr2, false, 200.0, 62.0 if Gfx.PC else 0.0)); night_nodes.append(_mm(pg.mesh(), hill_pools, false, 220.0, 62.0 if Gfx.PC else 0.0, 60.0))

func _mm(m: Mesh, tr: Array, shadow: bool, far: float, begin := 0.0, Z := 84.0, cast_far := false) -> Node3D:
	# decoupe en zones pour que l'elimination hors-champ serve a quelque chose
	var zones := {}; var root := Node3D.new(); add_child(root)
	for t in tr:
		var k := Vector2i(floori(t.origin.x / Z), floori(t.origin.z / Z))
		if not zones.has(k): zones[k] = []
		zones[k].append(t)
	for k in zones:
		var c := Vector3((k.x + 0.5) * Z, 0, (k.y + 0.5) * Z)
		for t in zones[k]: c.y += t.origin.y / zones[k].size()
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = zones[k].size()
		for i in zones[k].size(): mm.set_instance_transform(i, zones[k][i].translated(-c))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = c; mi.visibility_range_end = far; mi.visibility_range_begin = begin
		if not shadow or (begin > 0.0 and not cast_far): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root

## phase des feux : 0 vert, 1 orange, 2 rouge ; axe 0 = nord-sud, 1 = est-ouest
static func phase(ix: int, iz: int, axis: int, t: float) -> int:
	var c := fposmod(t + (8.0 if (ix + iz) % 2 else 0.0), 16.0)
	if axis == 1: c = fposmod(c + 8.0, 16.0)
	return 0 if c < 6.0 else (1 if c < 7.4 else 2)

func _signals() -> void:
	var g := Geo.new(); var dk := Color(0.07, 0.07, 0.07); var lamps := []
	for ix in XS.size():
		for iz in ZS.size():
			for d in 4:       # sens d'arrivee : 0 vers -z, 1 vers +z, 2 vers -x, 3 vers +x
				var f: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][d]
				if (d == 0 and iz == ZS.size() - 1) or (d == 1 and iz == 0) or (d == 2 and ix == 0) or (d == 3 and ix == XS.size() - 1): continue
				var r := f.cross(Vector3.UP)
				var across := hw(ix) if d < 2 else 6.5; var back := (6.5 if d < 2 else hw(ix))
				var p := Vector3(XS[ix], CURB, ZS[iz]) - f * (back + 0.8) + r * (across + 0.7)
				g.tube(M.paint, p, p + Vector3.UP * 3.0, 0.06, 0.06, 6, dk); g.box(M.paint, p + Vector3.UP * 3.35, Vector3(0.34, 0.95, 0.26), dk, 1.0, atan2(f.x, f.z), true)
				circles.append(Vector3(p.x, p.z, 0.2))
				for k in 3:
					sig.append([ix, iz, 0 if d < 2 else 1, k]); lamps.append(Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.z)), p + Vector3.UP * (3.05 + 0.3 * k) - f * 0.135))
	g.node(self, false, 180.0)
	var qm := QuadMesh.new(); qm.size = Vector2(0.24, 0.24)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.albedo_texture = tx("glow"); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.05; qm.material = m
	lights_mm = MultiMesh.new(); lights_mm.transform_format = MultiMesh.TRANSFORM_3D; lights_mm.use_colors = true; lights_mm.mesh = qm; lights_mm.instance_count = lamps.size()
	for i in lamps.size(): lights_mm.set_instance_transform(i, lamps[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = lights_mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

var _sigt := 0.0
func update_signals(t: float) -> void:
	if t - _sigt < 0.25 and t > 0.3: return
	_sigt = t
	for i in sig.size():
		var s = sig[i]; var ph := phase(s[0], s[1], s[2], t); var on: bool = s[3] == ph
		var c: Color = [Color(0.1, 1.0, 0.35), Color(1.0, 0.62, 0.05), Color(1.0, 0.08, 0.05)][s[3]]
		lights_mm.set_instance_color(i, c * 1.6 if on else c * 0.12)

func _parked() -> void:
	for ix in XS.size():
		for iz in ZS.size() - 1:
			var z: float = ZS[iz] + 21.0
			while z < ZS[iz + 1] - 20.0:
				for s in [-1, 1]:
					var p := Vector3(XS[ix] + s * (hw(ix) - 1.2), 0, z)
					if rng.randf() < 0.42 and not near_place(p, 9.0): _park(p, 0.0 if s > 0 else PI)
				z += 5.6
	for iz in ZS.size():
		for ix in XS.size() - 1:
			var x: float = XS[ix + 1] + 21.0
			while x < XS[ix] - 21.0:
				for s in [-1, 1]:
					var p := Vector3(x, 0, ZS[iz] + s * 5.3)
					if rng.randf() < 0.42 and not near_place(p, 9.0): _park(p, -PI / 2 if s > 0 else PI / 2)
				x += 5.6

func _park(p: Vector3, yaw: float) -> void:
	yaw += rng.randf_range(-0.03, 0.03)
	if p.x < -168.0 and p.x > -176.0 and p.z > 64.0 and p.z < 104.0: return      # entree de la station
	parked.append(Transform3D(Basis(Vector3.UP, yaw), p))
	var a := absf(cos(yaw)) > 0.7; var w := 1.7 if a else 3.8; var d := 3.8 if a else 1.7
	rects.append(Rect2(p.x - w / 2, p.z - d / 2, w, d))

func set_time(night: float, wet: float) -> void:
	RenderingServer.global_shader_parameter_set("night", night); RenderingServer.global_shader_parameter_set("wet", wet)
	M.lamp.emission_energy_multiplier = night * 3.0
	M.pool.albedo_color = Color(2.1, 1.25, 0.5, 0.8 * night)
	for n in night_nodes: n.visible = night > 0.05
	for l in st_lights: l.visible = night > 0.05; l.light_energy = float(l.get_meta("e", 2.6)) * night
	for k in ["plaster", "paint", "mark", "poste", "tour", "ground"]: M[k].roughness = lerpf(0.88, 0.45, wet)
	M.sea.set_shader_parameter("deep", (Color(0.018, 0.17, 0.30) if Gfx.PC else Color(0.02, 0.13, 0.2)).lerp(Color(0.004, 0.012, 0.03), night).lerp(Color(0.07, 0.11, 0.13), wet * (1.0 - night)))

## nuit, version PC : de vraies lampes suivent les lampadaires les plus proches
var lamp_pts: Array = []
var spots: Array = []
func tick_lamps(p: Vector3, f: Vector3, night: float) -> void:
	if spots.is_empty():
		for i in 18:
			var l := SpotLight3D.new(); l.rotation.x = -PI / 2; l.spot_range = 11.0; l.spot_angle = 64.0; l.spot_attenuation = 0.9; l.spot_angle_attenuation = 0.7; l.light_color = Color(1.0, 0.70, 0.40); l.light_specular = 0.6; l.light_volumetric_fog_energy = 1.2; l.shadow_enabled = i < 2; l.distance_fade_enabled = true; l.distance_fade_begin = 70.0; l.distance_fade_length = 15.0; add_child(l); spots.append(l)
	var c := p + f * 22.0; var L := lamp_pts.filter(func(q): return absf(q.x - c.x) < 75.0 and absf(q.z - c.z) < 75.0); L.sort_custom(func(a, b): return a.distance_squared_to(c) < b.distance_squared_to(c))
	for i in spots.size():
		spots[i].visible = i < L.size() and night > 0.05
		if spots[i].visible: spots[i].position = L[i]; spots[i].light_energy = 7.0 * night

const CELL := 14.0
var grid := {}
func _index() -> void:
	for k in 2:
		var src = rects if k == 0 else circles
		for o in src:
			var r: Rect2 = o if k == 0 else Rect2(o.x - o.z, o.y - o.z, o.z * 2, o.z * 2)
			r = r.grow(0.8); if r.size.x > 700.0 or r.size.y > 900.0: continue
			for x in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
				for z in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1):
					var q := Vector2i(x, z)
					if not grid.has(q): grid[q] = [[], []]
					grid[q][k].append(o)
func near(p: Vector2, k: int) -> Array:
	var q := Vector2i(floori(p.x / CELL), floori(p.y / CELL)); return grid[q][k] if grid.has(q) else []

func ground_y(p: Vector3) -> float:
	if p.x < Hill.X0: return hillroad.height(Vector2(p.x, p.z))
	for r in blocks: if r.has_point(Vector2(p.x, p.z)): return CURB
	return 0.0
