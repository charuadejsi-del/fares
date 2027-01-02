class_name Evts
extends RefCounted
## Evenements spontanes : cinquante scenes breves sur le chemin du joueur, qui peut toujours continuer sa route.
## Une scene a la fois, jamais pendant une mission ; tout ce qu'elle a cree est retire et la ville revient a la normale.
## genre : pnj (quelqu'un fait signe), auto (voiture en panne), travaux, meteo, noir, secours, foule.
const L := [
	["e01", "auto", "samir", "الطاكسي ماتت! دفعة صغيرة يرحم باباك", "Le taxi est mort ! Une petite poussée ?", [["ندفع معاك", "Je pousse avec toi", {rel = {samir = 1}, axe = {quart = 1}, xp = 15}, "شعلت! أول توصيلة باطل", "Elle démarre ! Première course offerte"], ["نعيّط لمراد", "J’appelle Mourad", {rel = {mourad = 1}, xp = 8}, "مليح، نستناه", "D’accord, je l’attends"]]],
	["e02", "auto", "client", "البنو تفشش وما عنديش كريك", "J’ai crevé et je n’ai pas de cric", [["نعاونك نبدلو", "Je t’aide à la changer", {cash = 200, axe = {quart = 1}, xp = 15}, "5 دقايق! راك مهني", "Cinq minutes ! Un vrai pro"], ["نوصّلك لمهدي", "Je préviens Mehdi", {rel = {mehdi = 1}, xp = 8}, "يعطيك الصحة", "Merci bien"]]],
	["e03", "auto", "cliente", "ليسانس خلاص والدراري في الطوموبيل", "Panne d’essence, avec les enfants dans la voiture", [["هاك نص لتر تاعي", "Prends un demi-litre du mien", {essence = -0.5, axe = {quart = 2}, xp = 20}, "ربي يحفظك لوالديك", "Que Dieu te garde à tes parents"], ["المحطة قريبة، على الرصيف", "La station est tout près, sur le quai", {xp = 5}, "شكرا على المعلومة", "Merci pour l’info"]]],
	["e04", "auto", "vieux", "الموتور يدخّن... نحلو الكابو؟", "Le moteur fume… j’ouvre le capot ?", [["لا! استنى يبرد", "Non ! Attends qu’il refroidisse", {axe = {quart = 1}, xp = 15}, "نجّيتني من حرقة", "Tu m’as évité une brûlure"], ["حلو بالعقل", "Ouvre doucement", {xp = 3}, "آي! الما سخون!", "Aïe ! L’eau est bouillante !"]]],
	["e05", "auto", "nabil", "الطوموبيل ما تفتحش، المفتاح لداخل", "La voiture est fermée, la clé à l’intérieur", [["نشوف الزاجة تاع اللور", "Je regarde la vitre arrière", {rel = {nabil = 1}, cash = 150, xp = 12}, "تحلّت! ما تقولش لمرتي", "Ouverte ! Ne dis rien à ma femme"], ["عيّط لتقني", "Appelle un serrurier", {xp = 4}, "راه غالي...", "C’est cher…"]]],
	["e06", "auto", "hakim", "الباطري طافية والقهوة تستنى السلعة", "Batterie à plat, et le café attend la livraison", [["نجبدلك الكابلات", "Je sors les câbles", {rel = {hakim = 1}, xp = 15}, "شعلت! قهوة عليا", "C’est reparti ! Un café pour toi"], ["سمحلي مستعجل", "Désolé, je suis pressé", {}, "ما عليش خويا", "Pas grave, frère"]]],
	["e07", "auto", "jeune", "درت أكسيدون صغير. نعمّرو الكونسطا؟", "Petit accrochage. On remplit le constat ?", [["نكون شاهد، كيما شفت", "Je témoigne de ce que j’ai vu", {axe = {quart = 1}, xp = 15}, "كلمة حق تكفي", "Une parole juste suffit"], ["ما شفت والو", "Je n’ai rien vu", {xp = 2}, "...طيب", "…Bon"]]],
	["e08", "auto", "celia", "الكاميونات تاعي حبست والقاطو لداخل!", "Ma camionnette est en panne, avec les gâteaux dedans !", [["نديلك علبة للمحل", "J’emmène une boîte au magasin", {rel = {celia = 2}, cash = 250, xp = 18}, "أنقذت العرس!", "Tu sauves le mariage !"], ["نعيّط لسمير", "J’appelle Samir", {rel = {samir = 1}, xp = 8}, "فكرة مليحة", "Bonne idée"]]],
	["e09", "travaux", "تسرّب ما: الطريق مغلوقة", "Fuite d’eau : rue fermée", 200.0], ["e10", "travaux", "يزفّتو الطريق، خذ التحويلة", "Goudronnage en cours, suis la déviation", 220.0], ["e11", "travaux", "أشغال الغاز", "Travaux sur le gaz", 200.0], ["e12", "travaux", "كابل كهرباء طايح", "Câble électrique tombé", 160.0], ["e13", "travaux", "بالكو قديم يترمم", "Ravalement d’un vieux balcon", 220.0], ["e14", "travaux", "تصوير فيلم في الشارع", "Tournage d’un film dans la rue", 180.0],
	["e15", "foule", "عرس في الحومة! زمّر معاهم", "Mariage dans le quartier ! Klaxonne avec eux", "horn"], ["e16", "foule", "موكب العروسة يفوت", "Le cortège de la mariée passe", "horn"], ["e17", "foule", "ربحو الماتش!", "Ils ont gagné le match !", "horn"], ["e18", "foule", "حفلة تاع النجاح في الباك", "On fête la réussite au bac", "horn"], ["e19", "foule", "الحومة ترحب بحاج رجع", "Le quartier accueille un pèlerin", "horn"],
	["e20", "noir", "انقطع الضو على الحومة", "Coupure de courant dans le quartier", 80.0], ["e21", "noir", "الترانسفو طفا", "Le transformateur a sauté", 110.0], ["e22", "noir", "صيانة كهرباء", "Maintenance électrique", 60.0],
	["e23", "meteo", "سحابة فايتة: شوية مطر", "Un nuage passe : petite pluie", 1, 110.0], ["e24", "meteo", "شتا قوية فجأة!", "Averse soudaine !", 2, 130.0], ["e25", "meteo", "رعد على البحر، المطر جاي", "Orage sur la mer, la pluie arrive", 2, 170.0], ["e26", "meteo", "الدنيا صفات", "Le ciel se dégage", 0, 100.0], ["e27", "meteo", "رذاذ من جهة البحر", "Crachin venu de la mer", 1, 160.0],
	["e28", "secours", "أفسح الطريق للإسعاف", "Laisse passer l’ambulance"], ["e29", "secours", "الحماية المدنية! على اليمين", "La protection civile ! À droite"], ["e30", "secours", "سيارة إسعاف مستعجلة", "Ambulance en urgence"], ["e31", "secours", "تدخل في الحومة، خلي الطريق", "Intervention dans le quartier, dégage la voie"],
	["e32", "pnj", "hadja", "وليدي، القفة ثقيلة عليا", "Mon fils, ce panier est trop lourd pour moi", [["عطيهالي حتى للباب", "Donne, je le porte jusqu’à la porte", {axe = {quart = 1}, xp = 15}, "ربي يعطيك ما تتمنى", "Que Dieu t’accorde tes vœux"], ["سمحيلي يا الحاجة", "Pardon Hadja", {}, "الله يسهل عليك", "Bonne route"]]],
	["e33", "pnj", "client", "خويا، وين راهي البوسطة الكبيرة؟", "Frère, où est la Grande Poste ?", [["تبع واجهة البحر، ما تغلطش", "Suis le front de mer, tu ne peux pas la rater", {xp = 10}, "يعطيك الصحة", "Merci bien"], ["نورّيهالك في التيليفون", "Je te la montre sur le téléphone", {axe = {quart = 1}, xp = 12}, "العاصمة فيها الناس الملاح", "Il y a des gens bien à Alger"]]],
	["e34", "pnj", "anis", "عندك ستيلو؟ الامتحان بعد 5 دقايق!", "Tu as un stylo ? L’examen est dans cinq minutes !", [["هاك تاعي", "Prends le mien", {rel = {anis = 1}, xp = 10}, "نرجعهولك مع الديبلوم", "Je te le rends avec le diplôme"], ["ما عنديش", "Je n’en ai pas", {}, "نكتب بالدم إذن", "J’écrirai avec mon sang alors"]]],
	["e35", "pnj", "jeune", "ندفعو الفريجيدار، ناقصنا واحد!", "On pousse un frigo, il manque quelqu’un !", [["هيا، واحد زوج ثلاثة", "Allez, un, deux, trois", {cash = 200, axe = {quart = 1}, xp = 15}, "راك قوي! هاك مشروب", "Quelle force ! Tiens, une boisson"], ["ظهري يوجعني", "J’ai mal au dos", {}, "كامل ظهورهم توجعهم اليوم...", "Tout le monde a mal au dos aujourd’hui…"]]],
	["e36", "pnj", "walid", "ثبت! صورة لمول الموتو", "Ne bouge plus ! Une photo du motard", [["نوقف مليح", "Je prends la pose", {rel = {walid = 1}, suivis = 12, xp = 10}, "هاذي للمعرض", "Celle-là, c’est pour l’expo"], ["بلا وجهي من فضلك", "Pas mon visage, s’il te plaît", {rel = {walid = 1}, xp = 6}, "نحترم هاذا", "Je respecte ça"]]],
	["e37", "pnj", "zohra", "شفت ميمي؟ القط البرتقالي", "Tu as vu Mimi ? Le chat roux", [["كان قدّام الجزار", "Il était devant la boucherie", {rel = {zohra = 1}, xp = 10}, "كيما ديما! شكرا وليدي", "Comme toujours ! Merci mon fils"], ["لا يا خالتي", "Non, ma tante", {xp = 3}, "إذا شفتو قولّو العشا واجد", "Si tu le vois, dis-lui que le dîner est prêt"]]],
	["e38", "pnj", "farid", "حملة تاع التبرع بالدم اليوم", "Collecte de sang aujourd’hui", [["نخبر النادي كامل", "Je préviens tout le club", {rel = {farid = 2}, axe = {quart = 2}, xp = 20}, "كل كيس ينقذ ثلاثة", "Chaque poche sauve trois personnes"], ["المرة الجاية", "La prochaine fois", {xp = 2}, "نستناوك", "On t’attend"]]],
	["e39", "pnj", "bilal", "عندي دلاع زايد، خذ وحدة!", "J’ai trop de pastèques, prends-en une !", [["يعطيك الصحة!", "Merci à toi !", {rel = {bilal = 1}, faim = -0.4, xp = 8}, "بالصحة والهنا", "Bon appétit"], ["نشريها منك", "Je te l’achète", {rel = {bilal = 1}, cash = -60, axe = {ent = 1}, xp = 8}, "راجل!", "Un homme, un vrai !"]]],
	["e40", "pnj", "client", "تاي بالنعناع سخون! 50 دج", "Thé à la menthe bien chaud ! 50 DZD", [["عطيني واحد", "Donne-m’en un", {cash = -50, fatigue = -0.3, xp = 8}, "بالصحة", "À ta santé"], ["ماشي دروك", "Pas maintenant", {}, "يبرد عليك", "Il va refroidir"]]],
	["e41", "pnj", "cliente", "محاجب سخونين بالحرور!", "Mhadjeb tout chauds et piquants !", [["زوج من فضلك", "Deux, s’il vous plaît", {cash = -80, faim = -0.6, xp = 8}, "رد بالك من الحرور", "Attention, ça pique"], ["شميت برك", "Je sentais seulement", {}, "الشم باطل!", "Sentir, c’est gratuit !"]]],
	["e42", "pnj", "vieux", "السردين تاع اليوم! شوف كيما يلمع", "Sardines du jour ! Regarde comme elles brillent", [["كيلو ليمّا", "Un kilo pour maman", {cash = -150, rel = {mere = 1}, xp = 10}, "قولّها من عند عمي الطاهر", "Dis-lui que ça vient d’Ammi Tahar"], ["ريحتو توصل للنادي", "L’odeur arrivera jusqu’au club", {xp = 2}, "هاهاها", "Hahaha"]]],
	["e43", "pnj", "jeune", "الكرة طاحت تحت الطوموبيل!", "Le ballon est coincé sous la voiture !", [["نخرّجها بالكاسك", "Je l’attrape avec le casque", {axe = {quart = 1}, xp = 10}, "ميسي!!", "Messi !!"], ["العبو بعيد على الطريق", "Jouez loin de la route", {axe = {quart = 1}, xp = 8}, "عندك الحق عمو", "Tu as raison, monsieur"]]],
	["e44", "pnj", "nadia", "طاح منك هاذ البورتفاي؟", "Ce portefeuille est à toi ?", [["لا، ماشي تاعي", "Non, ce n’est pas le mien", {rel = {nadia = 1}, axe = {quart = 2}, xp = 15}, "الصدق قليل. نديه للشرطة", "L’honnêteté est rare. Je l’apporte à la police"], ["إيه! ...لا سمحيلي", "Oui ! …Non, pardon", {xp = 2}, "...نعم", "…Je vois"]]],
	["e45", "pnj", "reda", "الموتو تاعك فيها صوت. اسمع", "Ta moto fait un bruit. Écoute", [["عندك الحق، نشوفها", "Tu as raison, je vais la contrôler", {rel = {reda = 1}, xp = 10}, "الأمان قبل السباق", "La sécurité avant la course"], ["هذا صوت القوة", "C’est le bruit de la puissance", {rel = {reda = 1}, xp = 4}, "هههه، القوة تكح", "Haha, la puissance tousse"]]],
	["e46", "pnj", "karim", "أول بيتزا جديدة، ذوق وقول", "Nouvelle recette, goûte et dis-moi", [["ناقص شوية زعتر", "Il manque un peu de thym", {rel = {karim = 1}, faim = -0.5, axe = {ent = 1}, xp = 10}, "نسميها على اسمك", "Je lui donne ton nom"], ["بنينة بزاف", "Délicieuse", {rel = {karim = 1}, faim = -0.5, xp = 8}, "شكرا على الصراحة", "Merci"]]],
	["e47", "pnj", "sarah", "تمضيلي على العريضة؟ نحبو ضو في الشارع", "Tu signes la pétition ? On veut de l’éclairage", [["نمضي ونجيب صحابي", "Je signe et j’amène mes amis", {rel = {sarah = 1}, axe = {quart = 1}, xp = 12}, "صوت على صوت يدير ضو", "Voix après voix, ça fait de la lumière"], ["نقرا قبل", "Je lis d’abord", {rel = {sarah = 1}, xp = 8}, "هكذا تكون المسؤولية", "Voilà quelqu’un de responsable"]]],
	["e48", "pnj", "mourad", "وريني البنو تاعك دقيقة", "Montre-moi tes pneus une minute", [["تفضل يا معلم", "Vas-y, maître", {usure = -0.05, rel = {mourad = 1}, xp = 10}, "نفختهم، دروك تلصق مليح", "Je les ai regonflés, elle tiendra mieux"], ["مستعجل", "Je suis pressé", {}, "البنو ما يستناش", "Un pneu, ça n’attend pas"]]],
	["e49", "pnj", "samir", "شرطة قدّام، خفّف شوية", "Police devant, ralentis un peu", [["صحّيت على النصيحة", "Merci du conseil", {rel = {samir = 1}, xp = 8}, "بيناتنا", "Entre nous"], ["ديما نسوق مليح", "Je roule toujours bien", {axe = {cond = 1}, xp = 8}, "إن شاء الله", "Si Dieu le veut"]]],
	["e50", "pnj", "amine", "خويا! سلفلي 200 حتى لغدوة", "Frère ! Prête-moi 200 jusqu’à demain", [["هاك، بلا ما ترجعهم", "Tiens, pas besoin de rendre", {cash = -200, rel = {amine = 2}, axe = {quart = 1}, xp = 12}, "نرجعهم بالكسكسي", "Je te les rends en couscous"], ["راني كيفك اليوم", "Je suis comme toi aujourd’hui", {rel = {amine = 0}, xp = 4}, "إذن نشربو الما مع بعض", "Alors on boira de l’eau ensemble"]]]]
const ECART := 95.0; const VIE := 150.0
var h: Node; var P: Partie; var t := 60.0; var ev: Array = []; var a := {}; var rng := RandomNumberGenerator.new(); var der: Array = []
func _init(H: Node) -> void: h = H; P = H.P; rng.randomize()
func tick(dt: float) -> void:
	if not ev.is_empty(): _suit(dt); return
	t -= dt; if t > 0.0 or not h.M.is_empty() or not h.game.garde.chase.is_empty() or h.bike.fall > 0.0 or h.recit.parle() or not h.recit.choix.is_empty() or h.offre != "": return
	if absf(h.bike.v) < 3.0: t = 3.0; return
	var C: Array = L.filter(func(q): return not der.has(q[0]) and (q[1] != "noir" or h.game.time_i == 2) and (h.libre.is_empty() or q[1] in ["travaux", "meteo", "secours"]) and (q[1] != "meteo" or q[4] != h.game.meteo.niveau))
	if C.is_empty(): der.clear(); return
	if not lance(C[rng.randi() % C.size()]): t = 8.0
## place devant le joueur, au bord de la rue qu'il suit
func _devant(d: float) -> Dictionary:
	var q: Array = h.game.life._along(d) if not h.game.life.pe.is_empty() else []; if q.is_empty() or Centre.libre[q[0]] == 0: return {}
	var p: Vector3 = h.game._sur(q[0], q[1], q[2]); var P2: PackedVector2Array = h.K.edge_pts(q[0], q[1]); var dir := (P2[-1] - P2[0]).normalized(); var r := Vector2(-dir.y, dir.x) * maxf(0.8, h.K.half(q[0]) - 1.15); var c: Array = h.K.nearest(Vector2(p.x, p.z), [], p.y); var z: Vector2 = c[3] + r
	return {pos = Vector3(z.x, p.y, z.y), dir = Vector3(dir.x, 0, dir.y), e = q[0]}
func lance(q: Array) -> bool:
	a = {t = 0.0, vu = false, fait = false}; P = h.P
	match q[1]:
		"pnj", "auto":
			if h.pnjs.has(q[2]) or h.pnjs.has("evt"): return false
			var z := {}; for d in [80.0, 100.0, 65.0]: if z.is_empty(): z = _devant(d)
			if z.is_empty(): return false
			a.pos = z.pos
			if q[1] == "auto":
				for c in h.game.life.cars:      # une voiture lointaine de la circulation tombe en panne ici, puis reprend sa route
					if c.fix or c.big or c.tire != null or c.rem != null or c.urg or c.e >= 0 and c.pos.distance_to(h.bike.position) < 190.0: continue
					h.game.life._out(c); h.game.life._calm(c); c.fix = true; c.e = -2; c.v = 0.0; c.pos = z.pos; c.dir = z.dir; c.tilt = Basis.looking_at(z.dir, Vector3.UP); c.cl = 3; a.auto = c; break
				if not a.has("auto"): return false
			var n := Pnj.new(); h.add_child(n); var T: Array = h.trottoir(z.pos + z.dir * (3.6 if q[1] == "auto" else 0.0)); n.pose(h.city, q[2], T[0], atan2(-T[1].x, -T[1].z)); h.debout(n, T[0], T[1]); n.geste = "signe"; h.pnjs["evt"] = n
		"travaux":
			var p: Vector3 = h.game.target.pos if h.game.target != null else h.game.gps.pos if h.game.gps != null else h.city.places[rng.randi() % h.city.places.size()].pos; var e: int = h.ferme_sur_trajet(p, 110.0, 330.0); if e < 0: return false
			a.rue = h.city.centre.ferme_rue(e, h.game.life); h.refait_route(); _annonce(q[2], q[3])
		"meteo": a.avant = h.game.meteo.niveau; h.game.meteo.choisit(q[4]); _annonce(q[2], q[3])
		"noir": h.city.courant = 0.0; h.game.apply_time(); _annonce(q[2], q[3])
		"secours":
			if not h.game.life._urgence(h.bike.position): return false
			a.range = 0.0; _annonce(q[2], q[3])
		"foule":
			var z := _devant(85.0); if z.is_empty(): return false
			a.pos = z.pos; var T: Array = h.trottoir(z.pos); var G := ["client", "cliente", "jeune", "hadja", "vieux", "sarah"]
			for k in 6: var n := Pnj.new(); h.add_child(n); n.pose(h.city, G[k], T[0] + z.dir * (k - 2.5) * 1.25, atan2(-T[1].x, -T[1].z)); h.debout(n, n.position, T[1]); n.geste = ["signe", "merci", "parle"][k % 3]; h.pnjs["evt%d" % k] = n
			_annonce(q[2], q[3])
	ev = q; der.append(q[0]); if der.size() > 24: der.pop_front()
	return true
func _annonce(x: String, f: String) -> void: h.recit.dit("", x, f, false, 3.4)
func _suit(dt: float) -> void:
	a.t += dt; var d: float = h.loin(a.pos) if a.has("pos") else 0.0
	match ev[1]:
		"pnj", "auto":
			var n: Pnj = h.pnjs.get("evt", null); if n == null: arrete(); return
			n.regard = h.bike.position if d < 50.0 else Vector3.INF; n.geste = "" if a.fait else "parle" if d < 9.0 else "signe"
			if d < 42.0 and not a.vu: a.vu = true; h.recit.dit(ev[2], ev[3], ev[4])
			if not a.fait and h.loin(n.position) < 9.0 and h.arrete() and h.recit.choix.is_empty() and h.M.is_empty() and h.offre == "": a.fait = true; h.fige = true; h.evt_choix = _repond; h.recit.demande(ev[2], ev[3], ev[4], ev[5])
			if d > VIE or a.t > 170.0 and d > 45.0 or a.has("fin") and d > 50.0: arrete()
		"travaux": if a.t > float(ev[4]) and _loin_rue() or a.t > 420.0: arrete()
		"meteo": if a.t > float(ev[5]): h.game.meteo.choisit(int(a.avant)); arrete()
		"noir": if a.t > float(ev[4]): arrete()
		"secours":
			if h.game.garde._bord() and absf(h.bike.v) < 4.0: a.range += dt
			if a.range > 1.6 and not a.fait: a.fait = true; _effets({axe = {quart = 1}, xp = 12}); h.game.hud.pop("+12 XP"); h.recit.dit("", "صحّيت، فتّحت الطريق", "Bien, tu as dégagé la voie", false, 2.4)
			if a.t > 26.0: arrete()
		"foule":
			for k in 6: if h.pnjs.has("evt%d" % k): h.pnjs["evt%d" % k].regard = h.bike.position if d < 26.0 else Vector3.INF
			if d < 24.0 and not a.fait and (Input.is_physical_key_pressed(KEY_H) or h.game.cde("klaxon") > 0.4 or a.has("klaxon")): a.fait = true; P.d.suivis = int(P.d.suivis) + 6; _effets({axe = {quart = 1}, xp = 10}); h.recit.dit("", "يوووووو! الناس فرحت بيك", "Youyou ! Les gens t’acclament", false, 2.4)
			if d > VIE or a.t > 170.0 and d > 45.0: arrete()
func _loin_rue() -> bool: var A: PackedVector2Array = h.K.edge_pts(a.rue.e); return A[0].distance_to(Vector2(h.bike.position.x, h.bike.position.z)) > 60.0
func _repond(k: int) -> void:
	var c: Array = ev[5][k]; h.fige = false; _effets(c[2]); a.fin = true; h.recit.dit(ev[2], c[3], c[4])
	if c[2].has("xp"): h.game.hud.pop("+%d XP" % int(c[2].xp))
	if a.has("auto") and k == 0: a.auto.cl = 0
func _effets(e: Dictionary) -> void:
	h._effets_simples(e); var m: String = h.bike.modele
	if e.has("essence"): P.d.essence[m] = maxf(0.2, float(P.d.essence[m]) + float(e.essence))
	if e.has("usure"): P.d.usure[m] = maxf(0.0, float(P.d.usure.get(m, 0.0)) + float(e.usure))
	for z in ["fatigue", "faim"]: if e.has(z): P.d[z] = maxf(0.0, float(P.d[z]) + float(e[z]))
	if e.has("suivis"): P.d.suivis = int(P.d.suivis) + int(e.suivis)
	P.d.evts[ev[0]] = int(P.d.evts.get(ev[0], 0)) + 1
func arrete() -> void:      # retour a la normale : rien ne reste en place
	if ev.is_empty(): return
	if a.has("auto"): var c = a.auto; c.fix = false; c.cl = 0; c.e = -1; h.game.life._out(c)
	if a.has("rue"): h.city.centre.rouvre(a.rue)
	if ev[1] == "noir": h.city.courant = 1.0; h.game.apply_time()
	if h.evt_choix.is_valid(): h.evt_choix = Callable(); h.recit.retire(); h.fige = false
	for k in h.pnjs.keys(): if str(k).begins_with("evt"): h._enleve(k)
	ev = []; a = {}; t = rng.randf_range(ECART, ECART * 2.2)
