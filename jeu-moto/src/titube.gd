class_name Titube
extends RefCounted
## Quelqu'un de bouscule qui garde son equilibre : le corps part dans le sens de la poussee, penche, et les pieds courent apres lui par de vrais pas.
## Trop de vitesse pour se rattraper : il tombe (voir Renverse). Meme squelette, meme personne ; rien n'est joue d'avance.
const PERTE := 2.9      # m/s : au-dela, deux pas ne suffisent plus
var a: Agent; var ville: City; var pos := Vector3.ZERO; var yaw := 0.0; var vel := Vector3.ZERO; var sc := 1.0; var t := 0.0; var inc := Vector2.ZERO; var om := Vector2.ZERO; var pl: Array = []; var tombe := false
func _init(ag: Agent, c: City, p: Vector3, y: float, v: Vector3, e := 1.0) -> void:
	a = ag; ville = c; pos = p; yaw = y; vel = Vector3(v.x, 0, v.z); sc = e
	for s in 2: var q := _sol(a.pied(s)); pl.append({p = q, a = q, t = 1.0})
func _sol(p: Vector3) -> Vector3: p.y = ville.ground_y(p + Vector3.UP * 0.5) + 0.10 * sc; return p
func tick(dt: float) -> bool:      # vrai : c'est fini, debout ou par terre (tombe)
	t += dt; var L := vel.length(); var q0 := pos; pos += vel * dt
	if ville.blocked(Vector2(q0.x, q0.z), Vector2(pos.x, pos.z)): pos = q0; vel *= -0.15
	pos.y = lerpf(pos.y, ville.ground_y(pos + Vector3.UP * 0.5), 1.0 - exp(-dt * 14.0)); vel = vel.move_toward(Vector3.ZERO, dt * (1.6 + 1.9 * L))
	var h := minf(dt, 0.033); om += ((Vector2(vel.x, vel.z) * 0.15 - inc) * 70.0 - om * 11.0) * h; inc = (inc + om * h).limit_length(0.42)
	var R := Basis(Vector3.UP, yaw)
	for s in 2:
		var q: Dictionary = pl[s]; var autre: Dictionary = pl[1 - s]; var veut := _sol(pos + R * Vector3((-0.13 if s == 0 else 0.13) * sc, 0, 0) + vel * 0.26)
		if q.t >= 1.0 and autre.t >= 0.55 and Vector2(q.p.x - veut.x, q.p.z - veut.z).length() > 0.15 * sc: q.a = q.p; q.t = 0.0
		if q.t < 1.0: q.t = minf(1.0, q.t + dt / 0.23); q.p = (q.a as Vector3).lerp(veut, smoothstep(0.0, 1.0, q.t)) + Vector3.UP * 0.10 * sin(float(q.t) * PI)
	var ax := Vector3(inc.y, 0, -inc.x); var T := Basis(ax.normalized(), ax.length()) if ax.length() > 0.001 else Basis.IDENTITY
	a.global_transform = Transform3D((T * R).scaled(Vector3.ONE * sc), pos); a.anime(dt, 0.0)
	a.sk.set_bone_pose_position(0, a.sk.get_bone_pose_position(0) - Vector3(0, 0.03 + 0.05 * minf(1.0, L), 0)); a._fk()
	var I := a.global_transform.affine_inverse(); var D := Basis(Vector3.UP, PI); var droit := (a.global_basis.orthonormalized() * D).inverse() * R * D; var w := 0.85 * smoothstep(0.04, 0.20, inc.length())
	for s in 2:      # pieds plantes la ou ils se sont poses, bras ecartes pour l'equilibre
		var S: String = ["L ", "R "][s]; var g := 1.0 if s == 0 else -1.0; var f := a.bi(S + "Foot"); a._limb(a.bi(S + "Thigh"), a.bi(S + "Calf"), f, a._s(I * (pl[s].p as Vector3)), Vector3(0.15 * g, 0.2, 1.0)); a._set_global_basis(f, droit * a._rest_global(f).basis); a._fk(f)
		a._bras(S, w, Vector3(-0.54 * g, 1.10 + 0.12 * sin(t * 9.0 + s * 2.0), -0.20), Vector3(-0.85 * g, 0.15, -0.45), Vector3(0, -1, 0.1), 0.12)
	if L > PERTE and t > 0.28: tombe = true; return true
	return t > 0.7 and L < 0.10 and inc.length() < 0.03 and pl[0].t >= 1.0 and pl[1].t >= 1.0
