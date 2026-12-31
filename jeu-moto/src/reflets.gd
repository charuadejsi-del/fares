class_name Reflets
extends Node3D
## Reflets de la rue dans les carrosseries et les vitres : deux sondes se relaient autour du joueur.
## Quand il avance, la plus eloignee est posee devant lui et recalculee face par face (une par image), pendant que l'autre couvre encore la zone.
const COUCHE := 2      # couche d'affichage des vehicules : ils recoivent les reflets sans y figurer
const PAS := 24.0
var S: Array = []; var at := Vector3.INF; var k := 0; var age := 99.0; var actif := true; var mouille := false
func _init() -> void:
	for i in 2:
		var p := ReflectionProbe.new(); p.update_mode = ReflectionProbe.UPDATE_ONCE; p.size = Vector3(120, 70, 120); p.max_distance = 170.0; p.interior = false; p.box_projection = false; p.enable_shadows = false
		p.cull_mask = 1; p.reflection_mask = COUCHE; p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; p.mesh_lod_threshold = 6.0; p.intensity = 1.0; p.set("blend_distance", 42.0); p.visible = false; add_child(p); S.append(p)
func regle(on: bool) -> void:
	actif = on; at = Vector3.INF; age = 99.0
	for p in S: p.visible = false
## nouvelle lumiere (heure, pluie) : tout est a refaire
func refais() -> void: at = Vector3.INF; age = 99.0
func tick(p: Vector3, v: Vector3, dt: float) -> void:
	if not actif: return
	var mo := COUCHE | 4 if mouille else COUCHE; for q in S: if q.reflection_mask != mo: q.reflection_mask = mo      # chaussee mouillee : elle reflete aussi les facades
	age += dt; var q := p + v.limit_length(26.0) * 0.6 + Vector3.UP * 2.4
	if at != Vector3.INF and (at.distance_to(p) < PAS or age < 0.45) and age < 20.0: return
	var tout := at == Vector3.INF; at = q; age = 0.0; k = 1 - k; S[k].position = q; S[k].visible = true
	if tout: S[1 - k].visible = false      # arrivee ou nouvelle heure : l'ancienne image ne vaut plus rien
