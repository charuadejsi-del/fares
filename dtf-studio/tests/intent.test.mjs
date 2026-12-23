import test from 'node:test';
import assert from 'node:assert/strict';
import { understand, language, WORDS } from '../intent.js';
import { describe } from '../messages.js';
import * as C from '../scene.js';
import { readFileSync } from 'node:fs';

const short = r => [r.background, r.enlarge, ...r.steps.map(s => `${s.do}:${s.what}${s.colour ? '/' + s.colour : ''}${s.place ? '/' + s.place : ''}`)].join(' ');
const CASES = {
  '': 'remove 4k',
  'remove background optimise 4K': 'remove 4k',
  'supprime le fond mais touche pas les lunette noir': 'remove none keep:sunglasses/black',
  'une photo d un homme background noir et l homme porte les lunettes noir': 'remove none keep:man keep:sunglasses/black',
  'supprime le fond noir, l homme porte un chapeau noir garde le': 'remove none keep:man keep:hat/black',
  'enleve le texte et le logo en bas, garde lhomme, 4k': 'keep 4k remove:text remove:logo/bottom keep:man',
  'juste agrandir l image sans toucher le fond': 'keep 4k',
  'supprime tout sauf la voiture rouge': 'remove none only:car/red',
  'je veux que le chien et le ballon, supprime tout le reste': 'remove none only:dog only:ball',
  'ne supprime pas la fumée': 'remove none keep:smoke',
  'garde le t-shirt noir et enlève le fond': 'remove none keep:shirt/black',
  'remove the man on the left and keep the dog': 'keep none remove:man/left keep:dog',
  "don't remove the shoes, delete the background": 'remove none keep:shoe',
  'احذف الخلفية وارفع الجودة إلى 4K': 'remove 4k',
  'لا تلمس الحذاء الأسود، احذف الخلفية فقط': 'remove none keep:shoe/black',
  'ما تقيسش الشعر، حيد الخلفية': 'remove none keep:hair',
  'خلي غير القط و نحي كلش': 'remove none only:cat',
  'نحي الكتابة برك': 'keep none remove:text',
  'suprimme le fon et garde les lunetes noir': 'remove none keep:sunglasses/black',
  'remouve bacground keep the balck sunglases': 'remove none keep:sunglasses/black',
  'vire la bécane derrière le mec': 'keep none remove:motorcycle',
  'efface le filtre à café, touche pas à la théière': 'keep none remove:coffee filter keep:teapot',
  'enlève le fond noir mais pas les cheveux noirs': 'remove none keep:hair/black',
  'احذف الخلفية السوداء ولا تحذف النظارات السوداء': 'remove none keep:sunglasses/black',
  'امسح الخيمة و خلي الجمل': 'keep none remove:tent keep:camel',
};
for (const [text, expected] of Object.entries(CASES)) test(`phrase « ${text} »`, () => { const r = understand(text); assert.equal(short(r), expected); assert.deepEqual(r.unknown, []); });

test('textile, largeur, annulation, mots inconnus', () => {
  const r = understand('حيد الخلفية، تيشيرت كحل عرض 30 سم');
  assert.equal(r.fabric, 'black'); assert.equal(r.width_cm, 30);
  assert.equal(understand('fond transparent pour t-shirt blanc 28,5 cm').width_cm, 28.5);
  assert.equal(understand('fond transparent pour t-shirt blanc').fabric, 'light');
  assert.equal(understand('annule').undo, true);
  assert.deepEqual(understand('garde le zgloub').unknown, ['zgloub']);
  assert.deepEqual(['garde le chien', 'keep the dog', 'خلي الكلب'].map(language), ['fr', 'en', 'ar']);
});

test('chaque mot du lexique existe dans le vocabulaire de l’IA', () => {
  const index = JSON.parse(readFileSync(new URL('../models/sam3-words.json', import.meta.url)));
  for (const w of [...Object.keys(WORDS), 'clothing', 'electronic device', 'lettering', 'caption', 'cup']) assert.ok(index[w], w);
});

test('réponse : dit ce qui est fait et ce qui n’a pas été trouvé', () => {
  const wish = understand('enlève le fond, garde les lunettes et efface la montre');
  const r = describe('fr', { wish, ai: 'full', asked: 'full', keepBg: false, enlarged: true, report: wish.steps.map(s => ({ ...s, found: s.what === 'watch' ? 0 : 1 })) });
  assert.match(r.text, /fond retiré, agrandi, gardé : « lunettes »/); assert.match(r.text, /pas trouvé « montre »/); assert.equal(r.warning, true);
});

test('les mots de l’utilisateur sont repris tels quels', () => {
  const said = t => understand(t).steps.map(s => s.said);
  assert.deepEqual(said('احذف الخلفية وخلي النظارات السوداء والساعة'), ['النظارات السوداء', 'الساعة']);
  assert.deepEqual(said('enlève le fond, garde les Lunetes noires'), ['Lunetes noires']);
  assert.deepEqual(said('remove the background, keep the black shoes'), ['black shoes']);
});

// Scène 2 × 1 : un carré rouge à gauche, un carré noir à droite, sur fond noir.
const N = 48, W = 96, H = 96, source = { w: W, h: H, data: new Uint8ClampedArray(W * H * 4) };
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) source.data.set(x > 10 && x < 40 && y > 30 && y < 60 ? [220, 20, 20, 255] : x > 56 && x < 86 && y > 30 && y < 60 ? [30, 30, 30, 255] : [0, 0, 0, 255], (y * W + x) * 4);
const box = (x0, x1, y0 = 15, y1 = 30) => { const m = new Int8Array(N * N).fill(-80); for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) m[y * N + x] = 80; return m; };
const item = (word, mask, b) => ({ word, score: 0.9, box: b, mask });
const world = { size: N, items: [item('shoe', box(5, 20), [0.1, 0.3, 0.42, 0.63]), item('shoe', box(28, 43), [0.58, 0.3, 0.9, 0.63]), item('photo', box(0, 48, 0, 48), [0, 0, 1, 1])] };

test('choix par couleur et par position', () => {
  assert.deepEqual(C.choose(world, ['shoe'], { colour: 'red' }, source), [world.items[0]]);
  assert.deepEqual(C.choose(world, ['shoe'], { colour: 'black' }, source), [world.items[1]]);
  assert.deepEqual(C.choose(world, ['shoe'], { place: 'right' }, source), [world.items[1]]);
  assert.equal(C.choose(world, ['hat'], {}, source).length, 0);
});

test('un objet noir sur fond noir est vu ; un mot qui couvre toute l’image est ignoré', () => {
  const r = C.readScene(world, source);
  assert.equal(r.objects.length, 2);
  assert.ok(r.seen.data[45 * W + 70] > 0.9); assert.ok(r.seen.data[45 * W + 48] < 0.3); assert.ok(r.seen.data[5 * W + 5] < 0.1);
});
