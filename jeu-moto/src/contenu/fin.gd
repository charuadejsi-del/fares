class_name FinHistoire
extends RefCounted
## Les trois fins : chacun revient dire ce que les choix du joueur ont change pour lui. Rien n'est dit qui n'ait eu lieu. c : choix gardes dans la partie.
static func lignes(f: String, c: Dictionary, P: Partie = null) -> Array:
	var o := []; var v := func(k: String, x) -> bool: return c.has(k) and str(c[k]) == str(x)
	# le dossier : les trois fins partagent cette resolution
	match str(c.get("chute", "")):
		"noms": o.append(["hakim", "العايلات اللي حبت تشهد هضرت قدام الجهات المعنية. اليوم ولّاو يقدرو يرفعو راسهم.", "Les familles qui voulaient témoigner ont parlé devant les autorités. Aujourd’hui elles peuvent relever la tête."])
		"dossier": o.append(["adel", "الملف راهو كامل عند الجهات المختصة.", "Le dossier complet est entre les mains des autorités compétentes."])
		_: o.append(["mourad", "الورشة تحل كل صباح، والملف في يد العدالة. هاذا أحسن جواب", "L’atelier ouvre chaque matin, et le dossier est à la justice. C’est la meilleure réponse"])
	if v.call("victoire39", 1): o.append(["reda", "ربحت في الساحة يا بطل، والحومة فرحت بيك.", "Tu as gagné à la cour, champion, et le quartier est fier de toi."])
	if v.call("carnet_va", "quartier"): o.append(["zohra", "الدفتر الأصلي عند الجهات المختصة. الحومة راح تبقى تتفكر واش صرا.", "Le carnet original est chez les autorités. Le quartier se souviendra de ce qui s’est passé."])
	elif v.call("carnet_va", "police"): o.append(["agent", "الدفتر ولى جزء من الملف، والشهود أعطاو أقوالهم.", "Le carnet fait partie du dossier, et les témoins ont été entendus."])
	elif c.has("carnet_va"): o.append(["moi", "حافظت على النسخة حتى وصلتها للجهة اللي تتكفل بالملف.", "J’ai gardé la copie jusqu’à la remettre à ceux qui suivent le dossier."])
	# les proches
	if v.call("hichem_fin", "atelier"): o.append(["hichem", "أول خلصة نظيفة في حياتي. شريت بيها سبّاط لأمين، راهو قدّ 45", "Ma première paie propre. J’ai acheté des chaussures à Amine, il chausse du 45"])
	elif v.call("hichem_fin", "temoin"): o.append(["hichem", "قلت واش نعرف. كي تكمل الإجراءات نبدأ صفحة جديدة.", "J’ai dit ce que je savais. Quand les démarches seront finies, je tourne la page."])
	if v.call("aide_yacine", 1): o.append(["yacine", "كي كنت محتاج، ما خليتنيش يا خويا. هاذي ما تتخلّصش.", "Quand j’avais besoin d’aide, tu ne m’as pas laissé, mon frère. Ça, ça ne se rembourse pas."])
	else: o.append(["yacine", "نهار تجرحت كانت عندك ظروفك. اليوم فرحان بلي رجعنا نخدمو.", "Le jour où j’ai été blessé, tu avais tes raisons. Aujourd’hui je suis content qu’on retravaille ensemble."])
	if v.call("ami_ou_contrat", "ami"): o.append(["amine", "وقفت معايا كي حبست الموتو في الليل. ما ننساهشالك.", "Tu es venu quand ma moto est tombée en panne la nuit. Je ne l’oublierai pas."])
	elif v.call("amine_repare", 1): o.append(["amine", "نهار عيطتلك وما جيتش، بصح من بعد هدرنا ورجعنا كيما قبل.", "Le jour où je t’ai appelé, tu n’es pas venu. Mais on a parlé ensuite, et tout est redevenu comme avant."])
	if v.call("celia_libre", 1): o.append(["celia", "المحل تاعي بقى واقف. أول قاطو ليك باطل.", "Ma pâtisserie est toujours debout. Le premier gâteau est pour toi, gratuit."])
	elif c.has("celia_libre"): o.append(["celia", "وقّعت معاهم وندمت. الملف خرّجني من العقد، ودروك نعاود من الأول", "J’ai signé avec eux et je l’ai regretté. Le dossier m’a sortie du contrat, je recommence à zéro"])
	match f:
		"quart": o.append_array([["zohra", "شوفو! هذا ولد الحومة اللي وقف مع كل واحد فينا", "Regardez ! C’est l’enfant du quartier qui a aidé chacun de nous"], ["mere", "شعلو الضوّ في الزنقة كامل. ما شفتهاش هاكا من صغري", "Ils ont allumé toute la rue. Je ne l’avais pas vue ainsi depuis mon enfance"],
			["pere", "ما ربحتش غير الدراهم يا وليدي، ربحت الناس", "Tu n’as pas gagné que de l’argent, mon fils, tu as gagné les gens"]])
		"ent":
			var n: int = P.d.perso.size() if P != null else 1; var k: int = int(P.d.clients) if P != null else 0
			o.append_array([["nadia", "محل واحد، %s، و%d كليان، وحتى ظرف. هاكا يبدا المشروع الصحيح" % ["خدّام واحد" if n == 1 else "%d خدّامين" % n, k], "Un local, %d employé%s, %d clients, et pas une enveloppe. C’est ainsi que commence une vraie entreprise" % [n, "s" if n > 1 else "", k]], ["adel", "من CUXi قديمة لمشروع تخدم فيه الناس. هذا هو البزنس", "D’une vieille CUXi à une entreprise qui emploie. Ça, c’est du commerce"],
				["pere", "وليدي مول مشروع... كنت نعرف", "Mon fils patron… je le savais"]])
		_:
			o.append(["reda", "شرفت الحومة في الساحة. تستاهل لقب بطل السياقة.", "Tu as fait honneur au quartier à la cour. Tu mérites le titre de champion de conduite."])
			if v.call("rival", "moquerie") and P != null and P.rel("reda") >= 0: o.append(["reda", "أول سباق ما تفاهمناش، بصح في الأخير الاحترام ربح.", "À la première course on ne s’est pas entendus, mais à la fin c’est le respect qui a gagné."])
			o.append(["pere", "ربي يحفظك في الطريق يا وليدي. الكاسك ديما.", "Que Dieu te protège sur la route, mon fils. Et le casque, toujours."])
	# dernier appel
	if f == "quart": o.append(["kader", "العايلات ما كانتش أرقام في دفتر. اليوم فهمت واش درت.", "Ces familles n’étaient pas des chiffres dans un carnet. Aujourd’hui je comprends ce que j’ai fait."])
	elif f == "ent" or not v.call("interpelle", 1): o.append(["kader", "كان لازم نحترم حق الناس.", "J’aurais dû respecter le droit des gens."])
	else: o.append(["nmer", "كي نصلح غلطي، يمكن نهار نتلاقاو في الساحة في تحدي نظيف.", "Quand j’aurai réparé mes torts, peut-être qu’un jour on se retrouvera à la cour pour un défi propre."])
	return o
