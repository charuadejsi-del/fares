class_name Passager
extends Agent
## Passager assis derriere le pilote : casque, mains sur la taille, pieds sur les repose-pieds. En cas de chute, il est deja descendu.
var moto: Bike; var qui := ""; var debout: Pnj = null
func monte(b: Bike, q: String) -> void:
	moto = b; qui = q; var m: String = Pnj.GENS.get(q, Pnj.GENS.client)[2]; if not Agent.dispo(m): return
	batir(m, 0.4); var s: Node3D = get_child(0); helmet = Node3D.new(); s.add_child(helmet)
	for z in [["pi_helmet", b.pbr(Color(0.62, 0.62, 0.60), 0.25)], ["pi_visor", b.pbr(Color(0.02, 0.022, 0.026), 0.04, 0.3, 0.9)]]: var mi := MeshInstance3D.new(); mi.mesh = load("res://assets/" + z[0] + ".obj"); mi.material_override = z[1]; helmet.add_child(mi)
	for n in find_children("*", "GeometryInstance3D", true, false): n.layers = Reflets.COUCHE
	tick(0.0)
func _habille() -> void:
	var hd := bi("Head"); sk.set_bone_pose_scale(hd, Vector3.ONE * 0.86); var lb := gp[hd].basis.orthonormalized() * _rest_global(hd).basis.orthonormalized().inverse(); helmet.transform = Transform3D(lb * Basis(Vector3.UP, PI), gp[hd].origin + lb * HELM)
func tick(_dt: float) -> void:
	if moto.fall > 0.0:      # il a saute a temps : debout sur le cote, il attend que la moto soit relevee
		visible = false
		if debout == null: debout = Pnj.new(); moto.get_parent().add_child(debout); debout.pose(moto.city, qui, moto.position + moto.fwd().cross(Vector3.UP) * 2.4, moto.yaw); debout.geste = "parle"; if Pnj.prise(debout.position, debout): debout.position -= moto.fwd() * 1.4
		debout.regard = moto.position; debout.tick(_dt, 5.0); return
	if debout != null: debout.queue_free(); debout = null
	visible = true; if sk == null: return
	var D: Dictionary = moto.D; var h: Vector3 = D.hip; var hip := h + Vector3(moto.lean * 0.05, 0.065 + 0.05 * float(D.tilt), 0.37); var H := []; var ft := []
	for sg in [-1.0, 1.0]: H.append([Vector3(0.17 * sg, h.y + 0.20, h.z + 0.02), Vector3(-0.55 * sg, -0.1, -0.83), Vector3(-0.83 * sg, 0.0, 0.55), 0.35]); ft.append([Vector3(0.235 * sg, maxf(0.40, float(D.foot.y) + 0.10), h.z + 0.24), 0.12])
	pole = Vector3(0.46, 0.55, 0.70); pose(hip, 0.10 + 0.25 * float(D.tilt), -moto.lean * 0.30, H, ft, Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, moto.lean * 0.4))
func _exit_tree() -> void: if debout != null and is_instance_valid(debout): debout.queue_free()
