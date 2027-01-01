class_name Verre
extends Control
## Panneaux de verre de toute l'interface. La couche se place derriere le controle qui ecrit les textes et reprend la liste a chaque image.
const VERRE := 0; const TUILE := 1; const CITRON := 2; const BLANC := 3; const ROUGE := 4
static var _m := {}; static var _ic := {}
var L: Array = []; var flou := false
static func pour(p: Control) -> Verre: var v := Verre.new(); v.show_behind_parent = true; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.flou = Gfx.PC; p.add_child(v); return v
static func _mat(f: bool) -> ShaderMaterial:
	if not _m.has(f): var m := ShaderMaterial.new(); m.shader = load("res://shaders/panneau.gdshader" if f else "res://shaders/panneau_leger.gdshader"); _m[f] = m
	return _m[f]
func pose(r: Rect2, ray: float, st := VERRE, a := 1.0) -> void: if a > 0.004: L.append([r, ray, st, minf(a, 0.995)])
func rond(c: Vector2, r: float, st := VERRE, a := 1.0) -> void: pose(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), r, st, a)
func debut() -> void: L.clear(); queue_redraw()
func _draw() -> void:
	material = _mat(flou)
	for q in L:
		var r: Rect2 = q[0]; var c := r.get_center(); var h := r.size * 0.5; var g := h + Vector2(40, 52) if q[2] != TUILE else h + Vector2(1, 1); var k := Color(h.x, h.y, q[1], 2.0 * q[2] + q[3])
		draw_primitive(PackedVector2Array([c - g, c + Vector2(g.x, -g.y), c + g, c + Vector2(-g.x, g.y)]), PackedColorArray([k, k, k, k]), PackedVector2Array([-g, Vector2(g.x, -g.y), g, Vector2(-g.x, g.y)]))
## pictogrammes blancs, teintes au dessin
static func icone(c: CanvasItem, n: String, p: Vector2, t: float, col := Color.WHITE) -> void:
	if not _ic.has(n): _ic[n] = load("res://assets/ui/%s.svg" % n)
	c.draw_texture_rect(_ic[n], Rect2(p - Vector2(t, t) * 0.5, Vector2(t, t)), false, col)
