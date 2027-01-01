class_name Dessin
extends Control
## Outils de dessin partages par le recit et le telephone : texte arabe de droite a gauche, paragraphes, panneaux, zones a cliquer.
var font: Font = load("res://assets/Tajawal-Bold.ttf")
const OR := Color(1.0, 0.74, 0.26); const ENCRE := Color(0.035, 0.045, 0.07); const VERT := Color(0.42, 0.86, 0.52); const ROUGE := Color(1.0, 0.42, 0.34); const BLEU := Color(0.40, 0.68, 1.0)
const CITRON := Color(0.863, 1.0, 0.439); const NUIT := Color(0.063, 0.102, 0.149); const ARGENT := Color(1.0, 0.812, 0.478); const CIEL := Color(0.561, 0.776, 1.0)
var vr: Verre = null      # couche de verre, creee au premier panneau
func gl(r: Rect2, ray: float, st := 0, a := 1.0) -> void:
	if vr == null: vr = Verre.pour(self)
	vr.pose(r, ray, st, a)
var zones: Array = []      # [rectangle, identifiant]
func larg(t: String, sz: int) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
func texte(p: Vector2, t: String, sz: int, c: Color, al := 1, ombre := false) -> void:      # al : 0 gauche, 1 centre, 2 droite
	var o := p - Vector2(larg(t, sz) * [0.0, 0.5, 1.0][al], -sz * 0.34)
	if ombre: Gfx.ecrit(self, font, o + Vector2(0, 2), t, sz, Color(0, 0, 0, 0.55 * c.a))
	Gfx.ecrit(self, font, o, t, sz, c)
func coupe(t: String, sz: int, w: float) -> String:      # tronque proprement une ligne trop longue
	if larg(t, sz) <= w: return t
	while t.length() > 2 and larg(t + "…", sz) > w: t = t.left(t.length() - 1)
	return t + "…"
func haut(t: String, sz: int, w: float) -> float: return font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, w, sz).y if t != "" else 0.0
func para(r: Rect2, t: String, sz: int, c: Color, al := 1, lignes := -1) -> float:      # al : 0 gauche, 1 centre, 2 droite ; rend la hauteur
	if t == "": return 0.0
	t = Gfx.nombres(t)
	var A: HorizontalAlignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][al]
	draw_multiline_string(font, r.position + Vector2(0, font.get_ascent(sz)), t, A, r.size.x, sz, lignes, c); return font.get_multiline_string_size(t, A, r.size.x, sz, lignes).y
var _sb := {}
func pan(r: Rect2, c: Color, ray := 14) -> void:
	var k := ray; if not _sb.has(k): var s := StyleBoxFlat.new(); s.set_corner_radius_all(ray); s.anti_aliasing = true; _sb[k] = s
	_sb[k].bg_color = c; draw_style_box(_sb[k], r)
func jauge(r: Rect2, v: float, c: Color) -> void:
	var k := int(r.size.y / 2.0); pan(r, Color(1, 1, 1, 0.16), k); if v > 0.02: pan(Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * clampf(v, 0.0, 1.0)), r.size.y)), c, k)
func zone(r: Rect2, id: String) -> bool: zones.append([r, id]); return r.has_point(get_local_mouse_position())
func touche(p: Vector2) -> String:
	for i in range(zones.size() - 1, -1, -1): if zones[i][0].has_point(p): return zones[i][1]
	return ""
static func da(n: int) -> String:      # 12 500 دج
	var s := str(absi(n)); var o := ""
	for i in s.length(): o += s[i]; if (s.length() - 1 - i) % 3 == 0 and i < s.length() - 1: o += " "
	return ("-" if n < 0 else "") + o + " دج"
