/**
 * Compréhension d'une demande écrite en français, arabe, darija ou anglais. Fonctions pures, sans IA :
 * réponse instantanée et prévisible. Ce qui reste incompris est rendu dans « unknown » pour être confié au modèle de langage.
 */

/** Notion anglaise (celle que SAM 3 comprend) → façons de la dire. Les mots de plusieurs termes sont permis. */
export const WORDS = {
  person: 'personne personnage homme femme fille garcon enfant bebe mec gars dame monsieur joueur gens individu man woman people boy girl child kid baby guy player character human رجل راجل امراه مراه بنت ولد طفل شخص ناس لاعب شخصيه دري دريه',
  face: 'visage figure face tete head وجه راس',
  hair: 'cheveux cheveu chevelure meche hair شعر',
  beard: 'barbe moustache beard mustache لحيه شارب',
  hand: 'main doigt hand finger يد ايد',
  tattoo: 'tatouage tattoo وشم',
  sunglasses: 'lunette glasses sunglasses shades نظاره نظارات نضاره نضارات ظاضر',
  hat: 'chapeau casquette bonnet beret hat cap beanie قبعه قبعات كاسكيط طاقيه شاشيه كاسكيته',
  helmet: 'casque helmet خوذه كاسك',
  headphones: 'ecouteur headphone headset earphone سماعه سماعات',
  mask: 'masque cagoule mask قناع ماسك كمامه',
  clothing: 'vetement habit tenue costume manteau veste blouson pull hoodie jacket coat clothes clothing outfit suit ملابس حوايج لباس جاكيط معطف',
  shirt: 'chemise maillot tshirt tee shirt jersey قميص تيشيرت تيشرت تريكو قميجه',
  trousers: 'pantalon jean short trousers pants jeans shorts سروال بنطلون سراويل',
  dress: 'robe jupe dress skirt فستان كسوه تنوره',
  shoe: 'chaussure basket soulier botte sandale talon sneaker shoe boot sandal حذاء احذيه صباط سباط سبرديله حذيه',
  glove: 'gant glove قفاز',
  scarf: 'echarpe foulard voile hijab scarf veil حجاب وشاح شال فولار',
  belt: 'ceinture belt حزام سمطه',
  tie: 'cravate noeud tie bowtie ربطه كرافاط',
  bag: 'sac sacoche valise bag backpack handbag suitcase حقيبه شنطه صاك ساك',
  watch: 'montre watch wristwatch ساعه مكانه',
  necklace: 'collier chaine pendentif necklace chain pendant سلسله قلاده عقد سنسله',
  jewelry: 'bijou bijoux bague bracelet boucle jewelry jewellery ring bracelet earring مجوهرات خاتم سوار اقراط',
  umbrella: 'parapluie parasol umbrella مظله شمسيه',
  animal: 'animal animaux bete animal beast حيوان حيوانات',
  dog: 'chien chiot dog puppy كلب جرو',
  cat: 'chat chaton cat kitten قط قطه مش',
  lion: 'lion lionne lion اسد سبع',
  tiger: 'tigre panthere leopard tiger panther leopard نمر فهد',
  wolf: 'loup renard wolf fox ذئب ديب ثعلب',
  horse: 'cheval jument horse حصان عود خيل',
  bird: 'oiseau aigle faucon pigeon colombe bird eagle hawk dove طائر طير نسر صقر حمامه عصفور',
  butterfly: 'papillon butterfly فراشه',
  snake: 'serpent snake ثعبان حنش افعى',
  fish: 'poisson requin fish shark سمك حوت قرش',
  bear: 'ours ourson bear دب',
  rabbit: 'lapin rabbit bunny ارنب قنيه',
  dragon: 'dragon dinosaure dragon dinosaur تنين ديناصور',
  toy: 'jouet peluche poupee toy doll plush لعبه دميه',
  robot: 'robot robot روبوت',
  car: 'voiture auto automobile bagnole car سياره طوموبيل كرهبه',
  motorcycle: 'moto scooter motorcycle motorbike دراجه موطور موتور',
  bicycle: 'velo bicyclette bicycle bike بيسكليت بسكليت',
  truck: 'camion bus truck شاحنه كاميو حافله',
  airplane: 'avion helicoptere fusee airplane plane helicopter rocket طائره طياره صاروخ',
  boat: 'bateau navire voilier boat ship سفينه قارب باطو فلوكه',
  wheel: 'roue pneu jante wheel tire عجله رويضه',
  weapon: 'arme fusil pistolet couteau epee sabre weapon gun rifle pistol knife sword سلاح سيف مسدس بندقيه سكين موس',
  shield: 'bouclier blason ecusson shield crest emblem درع شعار_النبالة',
  'musical instrument': 'instrument guitare piano violon tambour instrument guitar violin drum اله قيثاره كيتاره بيانو طبل عود_موسيقي',
  microphone: 'micro microphone microphone mic ميكروفون ميكرو',
  ball: 'ballon balle ball كره كوره بالون',
  trophy: 'trophee coupe medaille trophy cup medal كاس ميداليه',
  basket: 'panier hoop basket سله',
  phone: 'telephone portable smartphone phone cellphone هاتف تلفون تيليفون بورطابل',
  computer: 'ordinateur ordi ecran clavier computer laptop screen keyboard حاسوب كمبيوتر شاشه',
  camera: 'camera appareil camera كاميرا مصوره',
  'game controller': 'manette controller gamepad joystick مانيط يد_التحكم',
  book: 'livre cahier book كتاب دفتر',
  pen: 'stylo crayon pen pencil قلم ستيلو',
  money: 'argent billet monnaie money cash banknote مال فلوس نقود دراهم',
  bottle: 'bouteille flacon bottle قنينه قرعه زجاجه',
  cup: 'tasse verre mug gobelet mug glass كوب فنجان طاسه كاس_شاي',
  cigarette: 'cigarette cigare cigarette cigar سيجاره سجاره كارو',
  food: 'nourriture plat gateau pizza burger food cake اكل طعام ماكله حلوى كعكه',
  fruit: 'fruit pomme fraise banane fruit apple فاكهه تفاحه موز',
  flower: 'fleur bouquet rose flower ورده زهره ورود زهور نوار',
  leaf: 'feuille leaf leaves ورقه اوراق_شجر',
  tree: 'arbre palmier sapin tree palm شجره نخله شجر',
  plant: 'plante herbe cactus plant grass نبات نبته عشب',
  mountain: 'montagne colline mountain hill جبل جبال',
  building: 'batiment immeuble maison tour ville building house tower city مبنى عماره دار بيت برج مدينه',
  mosque: 'mosquee minaret mosque مسجد جامع صومعه',
  bridge: 'pont bridge جسر قنطره',
  road: 'route rue sol road street ground طريق شارع ارض',
  sun: 'soleil sun شمس',
  moon: 'lune croissant moon crescent قمر هلال',
  sky: 'ciel sky سماء سما',
  cloud: 'nuage cloud سحابه غيمه سحاب',
  water: 'eau mer vague goutte water sea wave ماء بحر موجه',
  flame: 'feu flamme fire flame نار لهب عافيه_نار',
  smoke: 'fumee brume smoke fog دخان ضباب',
  lightning: 'eclair foudre lightning برق رعد',
  splash: 'eclaboussure tache splash splatter paint رشه رذاذ بقعه',
  star: 'etoile star نجمه نجوم نجم',
  heart: 'coeur heart قلب قلوب',
  crown: 'couronne crown tiara تاج',
  skull: 'crane squelette skull skeleton جمجمه هيكل',
  wing: 'aile wing wings جناح اجنحه',
  angel: 'ange angel ملاك',
  statue: 'statue sculpture statue sculpture تمثال',
  flag: 'drapeau flag علم رايه دربو',
  frame: 'cadre bordure frame border اطار كادر',
  sticker: 'autocollant sticker sticker ملصق ستيكر',
  logo: 'logo marque logo brand لوغو لوكو شعار ماركه',
  arrow: 'fleche arrow سهم اسهم',
  chair: 'chaise fauteuil canape banc chair sofa bench كرسي كنبه اريكه',
  table: 'table bureau table desk طاوله طبله مكتب',
  furniture: 'meuble furniture اثاث',
  bed: 'lit bed سرير',
  door: 'porte door باب',
  window: 'fenetre window نافذه شرجم شباك',
  lamp: 'lampe lumiere lamp light مصباح لامبه ضوء',
  text: 'texte ecriture ecrit lettre mot phrase titre nom signature filigrane slogan numero text writing letter word title name watermark number caption نص كتابه كلام حروف كلمه اسم عنوان توقيع رقم كتيبه',
  shadow: 'ombre shadow ظل خيال',
  background: 'fond arriere_plan arriereplan background backgroud backround bg decor خلفيه الخلفيه خلفيات باكراوند ارضيه',
};
const COLOURS = {
  black: 'noir noire black اسود سوداء سودا كحل كحله', white: 'blanc blanche white ابيض بيضاء بيض بيضا', red: 'rouge red احمر حمراء حمر حمرا', blue: 'bleu bleue blue ازرق زرقاء زرق زرقا',
  green: 'vert verte green اخضر خضراء خضر خضرا', yellow: 'jaune yellow اصفر صفراء صفر صفرا', orange: 'orange برتقالي ليموني', pink: 'rose_couleur pink وردي روز', purple: 'violet violette mauve purple بنفسجي موف',
  brown: 'marron brun brune brown بني قهوي', grey: 'gris grise gray grey رمادي رمادي_اللون', gold: 'dore doree gold golden ذهبي ذهب', beige: 'beige beige بيج',
};
const PLACES = { left: 'gauche left يسار ليسر شمال', right: 'droite right يمين ليمن', top: 'haut top upper فوق اعلى', bottom: 'bas bottom lower تحت اسفل', middle: 'milieu centre center middle وسط نص_الصورة' };
const REMOVE = 'supprime supprimer supprimes suprime suprimer enleve enlever enleves retire retirer retires efface effacer vire virer degage degager detoure detourer decoupe decouper elimine eliminer sans remove removing delete erase without cut cutout transparent transparente transparence احذف حذف امسح مسح ازل ازاله نحي نحيلي نحيه حيد حيدلي زول زولي شيل بدون بلا قص شفاف شفافه';
const KEEP = 'garde garder gardes gardez conserve conserver laisse laisser laissez preserve preserver protege proteger attention respecte respecter porte portant remets remet remettre restaure restaurer rajoute keep keeping preserve protect leave restore wearing with avec رجع رجعلي خلي خليلي خلى اترك ترك احتفظ حافظ احفظ ابق يلبس لابس مع';
const TOUCH = 'touche toucher touches touchez abime abimer change changer modifie modifier coupe couper touch damage change تلمس تمس تقيس تقيسش تقيسوش المس لمس تغير تبدل';
const ONLY = 'seulement uniquement juste seul seule que only just فقط غير برك بس';
const EXCEPT = 'sauf excepte hormis except besides الا ماعدا سوى';
const NOT = 'pas ne n jamais not dont never don لا ما ماشي بلاش بدون_ان';
const MORE = '4k 4 hd uhd qualite optimise optimiser optimize optimized optimisation agrandi agrandir agrandis agrandissement upscale enhance ameliore ameliorer net nette nettete resolution definition clair clean propre quality sharp sharper bigger enlarge improve جوده دقه وضوح كبر تكبير حسن تحسين نقي صفي واضح ارفع رفع';
const MOST = 'max maximum maximal 6k 8k اقصى قصوى';
const UNDO = 'annule annuler undo تراجع الغاء';
const PRINT = 'dtf impression imprimer imprimante print printing طباعه طبع برنت';
const CLOTH = 'textile tissu tissus t-shirt tshirt tee-shirt teeshirt sweat hoodie support fabric garment قماش ثوب تيشيرت تيشرت تريكو';
const FOR = 'pour sur for on على ل لل ف في';
/** Verbes qui décrivent la scène : « l'homme porte un chapeau » n'est pas un ordre, donc rien à supprimer. */
const SCENE = 'porte portent portant tient tiennent tenant met monte montre regarde a ont wearing wears holding holds has يلبس لابس حامل يحمل شاد راكب';
const ALL = 'tout toute tous reste everything all rest كل كلش كامل كلشي الباقي باقي';
const STOP = `le la les l un une des de du d et ou a au aux en dans ce cet cette ces mon ma mes son sa ses leur je j tu il elle on nous vous ils elles me te se moi toi lui y qui quoi dont est es sont etre etait ete ai as avons avez ont avoir veux veut voudrais voulais peux peut pouvez pourrais faire fais fait faites mets met mettre merci svp stp s il plait bonjour salut plus moins tres bien bon bonne aussi puis apres avant comme si mais donc alors ici la-bas photo image dessin design visuel logiciel application resultat fichier png jpg dpi 300 cm mm largeur large hauteur taille format grand grande petit petite direct directement exactement partie parties objet objets element elements chose choses couleur couleurs fois meme autour derriere devant arriere plan dessus dessous cote coin entre fin fine original originale normal svp ca cela celui bord bords contour contours detail details besoin faut doit entier entiere complet complete soit rien
the a an of and or to in at by from this that these those my your his her its i you he she it we they me him us them is are be was were am do does want need please thanks make made can could would should will very well also then after before as if but so here picture pic image photo file size width height big small part parts object objects thing things colour color same around behind front edge edges detail details hello hi intact untouched
من الى عن هذا هذه هاد هادي داك ديك ذلك تلك التي الذي اللي لي ديال ديالي تاع نتاع متاع و او ثم انا انت هو هي نحن اريد بغيت بغيتك نبغي حاب ممكن عافاك شكرا سلام مرحبا صوره صورتي الصوره تصويره رسم تصميم ملف حجم عرض طول سم كبير صغير جدا بزاف مزيان لون نفس حول وراء امام قدام شي شيء اشياء حاجه حوايج_اخرى كيفاش هنا يكون تكون كان عندها عنده فيها فيه عليها عليه منها منه معا دير ديرلي اعمل اجعل بشكل كما هي ان ش`;

const AR = /[\u0600-\u06ff]/;
export function normalise(text) {
  return text.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').normalize('NFC')
    .replace(/[\u064b-\u0652\u0640]/g, '').replace(/[أإآٱ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى(?=\s|$|[^\u0600-\u06ff])/g, 'ي').replace(/ؤ/g, 'و').replace(/ئ/g, 'ي')
    .replace(/[٠-٩]/g, d => '٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/œ/g, 'oe').replace(/don['’]?t/g, 'dont').replace(/arriere[\s-]*plan/g, 'arriereplan').replace(/l?arriereplan/g, 'arriereplan').replace(/back\s+ground/g, 'background').replace(/t[\s-]shirts?/g, 'tshirt').replace(/tee[\s-]shirts?/g, 'tshirt');
}
const table = (map, target = new Map()) => { for (const [key, list] of Object.entries(map)) for (const word of list.split(' ')) { const k = normalise(word).replace(/_/g, ' '); if (!target.has(k)) target.set(k, key); } return target; };
const set = list => new Set(list.split(/\s+/).map(normalise));
const NOUN = table(WORDS), TINT = table(COLOURS), PLACE = table(PLACES);
const V = { remove: set(REMOVE), keep: set(KEEP), touch: set(TOUCH), only: set(ONLY), except: set(EXCEPT), not: set(NOT), more: set(MORE), most: set(MOST), undo: set(UNDO), print: set(PRINT), cloth: set(CLOTH), for: set(FOR), scene: set(SCENE), all: set(ALL), stop: set(STOP) };

/** Formes possibles d'un mot : sans article collé, sans pluriel, sans préfixe arabe. */
function forms(token) {
  const list = [token];
  if (AR.test(token)) {
    let t = token;
    for (const p of ['و', 'ب', 'ل', 'ف', 'ك']) if (t.startsWith(p) && t.length > 3) list.push(t.slice(1));
    for (const x of [...list]) if (x.startsWith('ال') && x.length > 3) list.push(x.slice(2)); else if (x.startsWith('لل') && x.length > 4) list.push(x.slice(2)); else if (x.startsWith('ل') && x.length > 4) list.push(x.slice(1));
    for (const x of [...list]) { if (x.endsWith('ات') && x.length > 4) list.push(x.slice(0, -2) + 'ه', x.slice(0, -2)); if (x.endsWith('ش') && x.length > 3) list.push(x.slice(0, -1)); }
  } else {
    if (/^[ldnsjmtc][aeiouyh]/.test(token) && token.length > 4) list.push(token.slice(1));
    for (const x of [...list]) { if (/[sx]$/.test(x) && x.length > 3) list.push(x.slice(0, -1)); if (/(ches|shes|xes|sses)$/.test(x)) list.push(x.slice(0, -2)); if (/ies$/.test(x)) list.push(x.slice(0, -3) + 'y'); }
  }
  return list;
}
const find = (map, token) => { for (const f of forms(token)) if (map.has(f)) return map instanceof Map ? map.get(f) : true; return null; };
const exact = (s, token) => s.has(token) || (AR.test(token) && forms(token).some(f => s.has(f)));

export const language = text => AR.test(text) ? 'ar' : /\b(the|and|please|with|without|from|only|my|this|it)\b/i.test(text) && !/\b(le|la|les|et|pas|garde|enl[eè]ve|supprime|fond|une?|des)\b/i.test(text) ? 'en' : 'fr';

/**
 * @returns {{ background: 'remove'|'keep', enlarge: '4k'|'max'|'none', steps: { do: 'remove'|'keep'|'only', what: string, said: string, colour?: string, place?: string }[], fabric: 'black'|'light'|null, width_cm: number|null, unknown: string[], empty: boolean }}
 */
export function understand(text) {
  const plain = normalise(text), out = { background: null, enlarge: 'none', steps: [], fabric: null, width_cm: null, unknown: [], undo: false, aboutBackground: false, empty: !plain.trim() };
  if (out.empty) return { ...out, background: 'remove', enlarge: '4k' };
  const cm = plain.match(/(\d+(?:[.,]\d+)?)\s*(?:cm|centim\w*|سم|سنتي\S*)/);
  if (cm) out.width_cm = parseFloat(cm[1].replace(',', '.'));
  const raw = plain.replace(/(\d+(?:[.,]\d+)?)\s*(?:cm|centim\w*|سم|سنتي\S*)/g, ' ').replace(/\d+\s*(?:dpi|ppp)/g, ' ').split(/[\s'’"«»()]+|(?<=[,;.!?:،؛\n])|(?=[,;.!?:،؛\n])/).filter(Boolean);

  let action = null, negated = false, only = false, print = false, last = null, touching = false, everything = false;
  const add = (what, said, described) => {
    let act = action || (what === 'background' ? 'remove' : 'keep');
    if (touching || described) act = 'keep';
    if (only && act === 'keep' && what !== 'background') act = 'only';
    if (what === 'background') { out.background = act === 'remove' ? 'remove' : 'keep'; last = null; return; }
    last = { do: act, what, said }; out.steps.push(last);
  };
  for (let i = 0; i < raw.length; i++) {
    const t = raw[i], next = raw[i + 1] || '';
    if (/^[,;.!?:،؛]$/.test(t)) { if (t !== ',' && t !== '،') { negated = false; } last = null; continue; }
    // Support d'impression : « pour t-shirt noir ». Sans « pour/sur », le t-shirt est un objet de l'image.
    if (exact(V.cloth, t) && (raw.slice(Math.max(0, i - 2), i).some(x => V.for.has(x)) || /^(ل|لل|ع)/.test(t) || (AR.test(t) && find(TINT, next)) || !find(NOUN, t) || (find(TINT, next) && !action))) {
      const tint = find(TINT, next) || find(TINT, raw[i + 2] || '') || find(TINT, raw[i - 1] || '');
      if (tint) out.fabric = tint === 'black' ? 'black' : 'light';
      if (find(TINT, next)) i++;
      print = true; continue;
    }
    if (V.not.has(t)) {
      negated = true;
      // « touche pas » : la négation suit le verbe.
      if (last === null && !touching && i && (V.remove.has(raw[i - 1]) || (raw[i - 1] && V.remove.has(raw[i - 1])))) { action = 'keep'; negated = false; }
      continue;
    }
    const arabicNot = AR.test(t) && /^(ما|لا)./.test(t) && (exact(V.remove, t.slice(2)) || exact(V.touch, t.slice(2)) || /^تحيد|^تنحي|^تحذف|^تمسح|^تشيل|^تزول/.test(t.slice(2)));
    const arabicForm = AR.test(t) && /^(ت|ن|ي)(حيد|نحي|حذف|مسح|شيل|زول|زيل)/.test(t);
    if (exact(V.remove, t) || arabicForm || arabicNot) {
      const sans = t === 'sans' || t === 'without' || t === 'بدون' || t === 'بلا';
      action = (negated || arabicNot) && !sans ? 'keep' : 'remove'; touching = false; only = false; negated = false; last = null;
      if (sans && [1, 2].some(d => exact(V.touch, raw[i + d] || '') || exact(V.remove, raw[i + d] || ''))) { action = 'keep'; touching = true; while (i + 1 < raw.length && !exact(V.touch, raw[i + 1]) && !exact(V.remove, raw[i + 1])) i++; i++; }
      if (/^transparen|^شفاف/.test(t)) { out.background = 'remove'; action = null; }
      continue;
    }
    if (exact(V.touch, t)) { touching = true; action = 'keep'; negated = false; last = null; continue; }
    if (exact(V.keep, t)) { action = 'keep'; touching = false; last = null; if (negated) { action = 'remove'; negated = false; } continue; }
    if (exact(V.except, t)) { action = 'keep'; only = everything; touching = false; last = null; if (!everything) { only = false; } continue; }
    if (V.only.has(t)) { if (action !== 'remove') only = true; else if (everything) { action = 'keep'; only = true; } continue; }
    if (exact(V.all, t)) { everything = true; continue; }
    if (exact(V.most, t)) { out.enlarge = 'max'; continue; }
    if (exact(V.more, t)) { if (out.enlarge !== 'max') out.enlarge = '4k'; if (!action) only = false; continue; }
    if (exact(V.print, t)) { print = true; continue; }
    if (exact(V.undo, t)) { out.undo = true; continue; }
    const tint = find(TINT, t);
    if (tint && !(tint === 'pink' && NOUN.get(t) === 'flower')) { if (last) last.colour = tint; continue; }
    const place = find(PLACE, t);
    if (place) { if (last) last.place = place; continue; }
    const noun = find(NOUN, t);
    if (noun) { add(noun, t, exact(V.scene, next)); if (exact(V.scene, next)) action = 'keep'; continue; }
    if (V.scene.has(t) || V.for.has(t)) continue;
    if (V.stop.has(t) || forms(t).some(f => V.stop.has(f)) || t.length < 2 || /^\d+$/.test(t)) continue;
    out.unknown.push(t);
  }
  // « supprime tout sauf le chien », « je veux que le chien »
  if (everything && out.steps.some(s => s.do === 'only')) out.steps = out.steps.filter(s => s.do !== 'remove');
  if (out.steps.some(s => s.do === 'only')) { out.steps.forEach(s => { if (s.do === 'keep') s.do = 'only'; }); out.background = out.background || 'remove'; }
  out.aboutBackground = !!out.background;
  // Ne citer que des choses à protéger n'a de sens que si le fond s'en va.
  if (!out.background) out.background = print || (out.steps.length && out.steps.every(s => s.do === 'keep')) || (everything && out.steps.some(s => s.do === 'only')) ? 'remove' : 'keep';
  out.steps = out.steps.filter((s, i) => !out.steps.some((o, j) => j > i && o.what === s.what && o.do === s.do && (o.colour || !s.colour) && (o.place || !s.place)));
  if (print && out.enlarge === 'none') out.enlarge = '4k';
  return out;
}
