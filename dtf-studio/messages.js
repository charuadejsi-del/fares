/** Réponses du logiciel, dans la langue de la demande. */
const T = {
  fr: {
    modes: { faithful: 'mode Fidèle à l’original', clean: 'mode DTF propre', pro: 'mode DTF 4K Pro', premium: 'mode Premium 4K' }, classic: 'L’IA d’agrandissement n’a pas fonctionné : l’image est seulement redimensionnée, aucun détail n’a été restauré.',
    vivid: 'couleurs vives', dull: 'couleurs d’origine', signed: 'signature en blanc', signAs: 'signature d’origine', inkWhite: 'contour blanc des écritures enlevé', inkBlack: 'contour noir des écritures enlevé', noSign: 'Je n’ai pas trouvé de signature à mettre en blanc.', signWeak: 'Pour reconnaître la signature, il faut l’IA complète.', noWhite: 'Je n’ai pas trouvé de contour blanc autour des écritures.', noBlack: 'Je n’ai pas trouvé de contour noir autour des écritures.',
    and: ' et ', cut: 'fond retiré', kept: 'fond conservé', big: 'agrandi', small: 'taille d’origine', done: 'C’est fait', undone: 'Dernière action annulée.',
    pro: 'finition pro ajoutée', black: 'contour noir', white: 'contour blanc', both: 'contour blanc et noir', plain: 'sans contour', relief: 'lettres en relief', flat: 'lettres à plat', frames: n => `${n} cadre${n > 1 ? 's' : ''} photo redressé${n > 1 ? 's' : ''}`,
    keep: l => `gardé : ${l}`, remove: l => `effacé : ${l}`, only: l => `seul élément conservé : ${l}`,
    missing: l => `Je n’ai pas trouvé ${l} dans l’image. Essayez un autre mot, ou utilisez la retouche.`,
    unknown: l => `Je n’ai pas compris ${l}. Dites-le autrement, par exemple « garde les lunettes ».`,
    spared: l => `J’ai laissé ${l} posé sur un objet, pour ne pas le trouer.`,
    weak: 'L’IA complète n’est pas active : je peux retirer le fond et agrandir, mais pas viser un objet précis.',
    slow: 'L’IA complète n’a pas pu démarrer sur cet appareil : j’ai utilisé la version légère.',
    bg: 'Le fond est conservé, car vous n’avez pas demandé de le retirer.', nothing: 'Je n’ai rien trouvé à faire dans cette phrase.', quote: w => `« ${w} »`,
  },
  en: {
    modes: { faithful: 'Original Fidelity mode', clean: 'DTF Clean mode', pro: 'DTF 4K Pro mode', premium: 'Premium 4K mode' }, classic: 'The enlarging AI did not work: the image was only resized, no detail was restored.',
    vivid: 'vivid colours', dull: 'original colours', signed: 'signature in white', signAs: 'original signature', inkWhite: 'white outline of the lettering removed', inkBlack: 'black outline of the lettering removed', noSign: 'I found no signature to turn white.', signWeak: 'The full AI is needed to recognise the signature.', noWhite: 'I found no white outline around the lettering.', noBlack: 'I found no black outline around the lettering.',
    and: ' and ', cut: 'background removed', kept: 'background kept', big: 'enlarged', small: 'original size', done: 'Done', undone: 'Last action undone.',
    pro: 'pro finish added', black: 'black outline', white: 'white outline', both: 'white and black outline', plain: 'no outline', relief: 'raised letters', flat: 'flat letters', frames: n => `${n} photo frame${n > 1 ? 's' : ''} straightened`,
    keep: l => `kept: ${l}`, remove: l => `erased: ${l}`, only: l => `only this was kept: ${l}`,
    missing: l => `I could not find ${l} in the image. Try another word, or use the retouch tools.`,
    unknown: l => `I did not understand ${l}. Try another wording, such as “keep the glasses”.`,
    spared: l => `I left ${l} printed on an object, to avoid making holes in it.`,
    weak: 'The full AI is off: I can remove the background and enlarge, but not target one object.',
    slow: 'The full AI could not start on this device, so I used the light version.',
    bg: 'The background was kept because you did not ask to remove it.', nothing: 'I found nothing to do in this sentence.', quote: w => `“${w}”`,
  },
  ar: {
    modes: { faithful: 'وضع الوفاء للأصل', clean: 'وضع DTF النظيف', pro: 'وضع DTF 4K الاحترافي', premium: 'وضع 4K الممتاز' }, classic: 'لم يعمل ذكاء التكبير: تم تغيير الحجم فقط ولم يتم ترميم أي تفصيل.',
    vivid: 'ألوان زاهية', dull: 'الألوان الأصلية', signed: 'التوقيع بالأبيض', signAs: 'التوقيع الأصلي', inkWhite: 'تمت إزالة الحدود البيضاء للكتابة', inkBlack: 'تمت إزالة الحدود السوداء للكتابة', noSign: 'لم أجد توقيعًا لأجعله أبيض.', signWeak: 'التعرف على التوقيع يحتاج إلى الذكاء الكامل.', noWhite: 'لم أجد حدودًا بيضاء حول الكتابة.', noBlack: 'لم أجد حدودًا سوداء حول الكتابة.',
    and: ' و', cut: 'تم حذف الخلفية', kept: 'بقيت الخلفية', big: 'تم التكبير', small: 'الحجم الأصلي', done: 'انتهيت', undone: 'تم التراجع عن آخر خطوة.',
    pro: 'تمت إضافة اللمسة الاحترافية', black: 'حدود سوداء', white: 'حدود بيضاء', both: 'حدود بيضاء وسوداء', plain: 'بدون حدود', relief: 'حروف بارزة', flat: 'حروف مسطحة', frames: n => `عدد إطارات الصور المعدلة: ${n}`,
    keep: l => `تم الحفاظ على ${l}`, remove: l => `تم مسح ${l}`, only: l => `بقي فقط ${l}`,
    missing: l => `لم أجد ${l} في الصورة. جرّب كلمة أخرى أو استعمل أدوات التصحيح.`,
    unknown: l => `لم أفهم ${l}. جرّب صياغة أخرى، مثل «احتفظ بالنظارات».`,
    spared: l => `تركت ${l} الموجود فوق شيء آخر حتى لا أثقبه.`,
    weak: 'الذكاء الكامل غير مفعّل: يمكنني حذف الخلفية والتكبير، لكن لا يمكنني تحديد شيء معيّن.',
    slow: 'لم يعمل الذكاء الكامل على هذا الجهاز، فاستعملت النسخة الخفيفة.',
    bg: 'بقيت الخلفية لأنك لم تطلب حذفها.', nothing: 'لم أجد في الجملة شيئًا أنفّذه.', quote: w => `«${w}»`,
  },
};
const join = (t, words) => { const l = [...new Set(words)].map(t.quote); return l.length < 2 ? l.join('') : l.slice(0, -1).join(t === T.ar ? '، ' : ', ') + t.and + l.at(-1); };

/** @returns {{ text: string, warning: boolean }} */
export function describe(lang, { wish, report = [], ai, asked, keepBg, followUp, undone, enlarged, frames = 0, lettered = 0, dressed = false, signed = 0, white = 0, black = 0, failed = false }) {
  const t = T[lang] || T.fr;
  if (undone) return { text: t.undone, warning: false };
  let tail = '';
  const facts = [], notes = [], found = kind => report.filter(r => r.do === kind && r.found > 0).map(r => r.said), lost = report.filter(r => r.found === 0).map(r => r.said);
  if (!followUp) facts.push(keepBg ? t.kept : t.cut, enlarged ? t.big : t.small);
  else if (wish.aboutBackground) facts.push(keepBg ? t.kept : t.cut);
  if (!followUp && frames) facts.push(t.frames(frames));
  const f = wish.finish || {};
  if (wish.mode) facts.push(t.modes[wish.mode]);
  if (failed) notes.push(t.classic);
  if ('contour' in f) facts.push(t[f.contour || 'plain']);
  else if (!followUp && dressed) facts.push(t.pro);
  if (f.relief === false) facts.push(t.flat); else if (f.relief && lettered) facts.push(t.relief);
  if (f.vivid) facts.push(t.vivid); else if (f.vivid === false) facts.push(t.dull);
  if (signed && (f.signature || !followUp)) facts.push(t.signed); else if (f.signature) notes.push(ai === 'full' ? t.noSign : t.signWeak); else if (f.signature === false && followUp) facts.push(t.signAs);
  if (f.stripWhite) (white ? facts : notes).push(white ? t.inkWhite : t.noWhite);
  if (f.stripBlack) if (black) facts.push(t.inkBlack); else if (!('contour' in f)) notes.push(t.noBlack);
  for (const kind of ['only', 'keep', 'remove']) if (found(kind).length) facts.push(t[kind](join(t, found(kind))));
  if (report.some(r => r.found < 0)) notes.push(t.weak);
  else if (asked === 'full' && ai !== 'full') notes.push(t.slow);
  const spared = report.filter(r => r.spared > 0).map(r => r.said);
  if (spared.length) facts.length && (tail = t.spared(join(t, spared)));
  if (lost.length) notes.push(t.missing(join(t, lost)));
  if (wish.unknown.length) notes.push(t.unknown(join(t, wish.unknown)));
  if (!followUp && keepBg && !wish.aboutBackground && !wish.steps.length) notes.push(t.bg);
  if (!facts.length && !notes.length) notes.push(t.nothing);
  const comma = lang === 'ar' ? '، ' : ', ', head = facts.length ? `${t.done}${lang === 'fr' ? ' :' : ':'} ${facts.join(comma)}.` : '';
  return { text: [head, tail, ...notes].filter(Boolean).join(' '), warning: notes.length > 0 };
}
