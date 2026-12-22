/* Carton 3D — moteur 3D (three.js) et simulateur de fabrication pas à pas.
 * Unités : centimètres. Repère : x à droite, y vers le haut, z vers l'avant.
 * Chaque étape a une fonction apply(t) déterministe (t = 0…1) : pour aller à
 * l'étape k on remet tout à zéro puis on applique les étapes 0…k-1 à t = 1.
 */
(function () {
  'use strict';
  const T = THREE;
  const PT = 0.06;     // épaisseur du papier
  const TURN = 1.5;    // rempli (pliage vers l'intérieur)
  const TAB = 1.5;     // rabat d'angle
  const HALF = Math.PI / 2;
  const BG = 0x17191d;     // fond du studio

  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
  const seg = (t, a, b) => clamp((t - a) / (b - a));
  const ease = (x) => (x < 0.5 ? 2 * x * x : 1 - Math.pow(-2 * x + 2, 2) / 2);
  const es = (t, a, b) => ease(seg(t, a, b));
  const lerp = (a, b, t) => a + (b - a) * t;
  const fmt = (v) => (Math.abs(v - Math.round(v)) < 0.05 ? String(Math.round(v)) : v.toFixed(1));
  const V = (x, y, z) => new T.Vector3(x, y, z);
  const Q = (rx = 0, ry = 0, rz = 0) => new T.Quaternion().setFromEuler(new T.Euler(rx, ry, rz, 'YXZ'));
  const hex = (v) => (Number(v) & 0xffffff) >>> 0;

  let renderer, scene, camera, envTex, sun, M = null;
  let world = null;
  let S = null;
  let mode = 'final';
  let stepIdx = 0, stepT = 0, playing = false, speed = 1, openV = 0, last = 0;
  const camS = { theta: -0.75, phi: 1.0, r: 60, target: V(0, 0, 0) };
  const camG = { theta: -0.75, phi: 1.0, r: 60, target: V(0, 0, 0) };
  let userCam = false;

  // ---------------------------------------------------------------- rendu
  function initRenderer() {
    const canvas = document.getElementById('c');
    renderer = new T.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true });
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.outputColorSpace = T.SRGBColorSpace;
    renderer.toneMapping = T.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.12;
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = T.PCFSoftShadowMap;
    camera = new T.PerspectiveCamera(38, 1, 0.3, 6000);
    envTex = makeEnv();
    resize();
    window.addEventListener('resize', resize);
    setupControls(canvas);
    requestAnimationFrame(loop);
  }

  function makeEnv() {
    const pm = new T.PMREMGenerator(renderer);
    const sc = new T.Scene();
    sc.background = new T.Color(0x4a4d52);
    const g = new T.BoxGeometry(1, 1, 1);
    const add = (c, x, y, z, sx, sy, sz) => {
      const m = new T.Mesh(g, new T.MeshBasicMaterial({ color: c }));
      m.position.set(x, y, z);
      m.scale.set(sx, sy, sz);
      sc.add(m);
    };
    add(0xffffff, 0, 9, 0, 12, 0.2, 12);
    add(0xffd9b8, 10, 3, -4, 0.2, 8, 8);
    add(0xe4ecff, -10, 4, 3, 0.2, 7, 10);
    add(0xffffff, 0, 3, -10, 10, 5, 0.2);
    add(0x25272b, 0, -5, 0, 40, 0.2, 40);
    const rt = pm.fromScene(sc, 0.04);
    pm.dispose();
    return rt.texture;
  }

  function resize() {
    const w = window.innerWidth || 1, h = window.innerHeight || 1;
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
  }

  function newScene() {
    if (scene) {
      scene.traverse((o) => {
        if (o.geometry) o.geometry.dispose();
      });
    }
    scene = new T.Scene();
    scene.background = new T.Color(BG);
    scene.fog = null;
    scene.environment = envTex;
    scene.add(new T.HemisphereLight(0xffffff, 0x3a3d42, 0.9));
    sun = new T.DirectionalLight(0xfff4ea, 2.3);
    sun.castShadow = true;
    sun.shadow.mapSize.set(2048, 2048);
    sun.shadow.bias = -0.0004;
    sun.shadow.normalBias = 0.02;
    scene.add(sun);
    scene.add(sun.target);
    const table = new T.Mesh(new T.PlaneGeometry(4000, 4000), new T.MeshStandardMaterial({ color: 0x24272c, roughness: 0.9, envMapIntensity: 0.3 }));
    table.rotation.x = -HALF;
    table.position.y = -0.6;
    table.receiveShadow = true;
    scene.add(table);
  }

  function mesh(geo, mat, cast = true) {
    const m = new T.Mesh(geo, mat);
    m.castShadow = cast;
    m.receiveShadow = true;
    return m;
  }

  function coverMat(color, type) {
    const c = new T.Color(color);
    if (type === 'cover_velvet') {
      return new T.MeshPhysicalMaterial({ color: c, roughness: 1, sheen: 1, sheenRoughness: 0.4,
        sheenColor: c.clone().lerp(new T.Color(0xffffff), 0.3), envMapIntensity: 0.25 });
    }
    if (type === 'cover_leather') {
      return new T.MeshPhysicalMaterial({ color: c, roughness: 0.45, clearcoat: 0.4, clearcoatRoughness: 0.45, envMapIntensity: 0.6 });
    }
    if (type === 'cover_texture') return new T.MeshStandardMaterial({ color: c, roughness: 0.85, envMapIntensity: 0.45 });
    return new T.MeshStandardMaterial({ color: c, roughness: 0.6, envMapIntensity: 0.5 });
  }

  function noiseTex(base, spread, n = 256) {
    const cv = document.createElement('canvas');
    cv.width = cv.height = n;
    const x = cv.getContext('2d');
    const d = x.createImageData(n, n);
    let seed = 7;
    const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
    for (let i = 0; i < d.data.length; i += 4) {
      const v = base + (rnd() - 0.5) * spread + (rnd() < 0.02 ? -spread : 0);
      d.data[i] = d.data[i + 1] = d.data[i + 2] = clamp(v, 0, 255);
      d.data[i + 3] = 255;
    }
    x.putImageData(d, 0, 0);
    const t = new T.CanvasTexture(cv);
    t.wrapS = t.wrapT = T.RepeatWrapping;
    t.colorSpace = T.SRGBColorSpace;
    return t;
  }

  function addEdges(m, color = 0x2b2a28, opacity = 0.45) {
    const e = new T.LineSegments(new T.EdgesGeometry(m.geometry), new T.LineBasicMaterial({ color, transparent: true, opacity }));
    m.add(e);
    return e;
  }

  function makeMaterials() {
    const std = (o) => new T.MeshStandardMaterial(Object.assign({ envMapIntensity: 0.45 }, o));
    const glue = () => std({ color: 0xfffbea, transparent: true, opacity: 0, roughness: 0.08, depthWrite: false });
    return {
      board: std({ color: 0xffffff, map: noiseTex(150, 38), roughness: 0.95 }),
      cover: coverMat(hex(S.coverColor), S.coverKey),
      lining: std({ color: hex(S.liningColor), roughness: 0.75 }),
      glueCross: glue(),
      glueCase: glue(),
      bead: std({ color: 0xfff6d8, roughness: 0.1, transparent: true, opacity: 0.92 }),
      tape: std({ color: 0xcfb58c, roughness: 0.55 }),
      foam: std({ color: 0x3a3a3a, roughness: 1 }),
      metal: std({ color: 0xa3a8ae, metalness: 0.85, roughness: 0.32, envMapIntensity: 1 }),
      dark: std({ color: 0x2a2c2f, metalness: 0.35, roughness: 0.5 }),
      machine: std({ color: 0xdfe3e7, metalness: 0.15, roughness: 0.45 }),
      accent: std({ color: 0xc9302c, roughness: 0.5 }),
      rubber: std({ color: 0x1c1c1c, roughness: 0.9 }),
      plastic: std({ color: 0x9ea3a8, roughness: 0.55 }),
      ribbon: std({ color: 0xd9a066, roughness: 0.35, side: T.DoubleSide }),
      red: new T.MeshBasicMaterial({ color: 0xff2a1a }),
      glow: new T.MeshBasicMaterial({ color: 0xff7a40, transparent: true, opacity: 0.85 }),
      heat: std({ color: 0xb8860b, metalness: 0.9, roughness: 0.3, envMapIntensity: 1 }),
    };
  }

  // ---------------------------------------------------------------- logo
  function makeLogo() {
    if (!S.finish || S.finish === 'none') return null;
    const info = { tex: null, aspect: 3, mats: [], decals: [] };
    const cv = document.createElement('canvas');
    cv.width = 1024;
    cv.height = 340;
    const c = cv.getContext('2d');
    const txt = (S.logo || '').trim() || 'LOGO';
    c.fillStyle = '#000';
    c.fillRect(0, 0, cv.width, cv.height);
    c.fillStyle = '#fff';
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    let fs = 230;
    c.font = '700 ' + fs + 'px sans-serif';
    while (c.measureText(txt).width > cv.width * 0.9 && fs > 20) {
      fs -= 10;
      c.font = '700 ' + fs + 'px sans-serif';
    }
    c.fillText(txt, cv.width / 2, cv.height / 2);
    info.tex = new T.CanvasTexture(cv);
    info.aspect = cv.width / cv.height;
    if (S.logoImage) {
      const img = new Image();
      img.onload = () => {
        const k = Math.min(512 / img.width, 512 / img.height);
        const c2 = document.createElement('canvas');
        c2.width = Math.max(8, Math.round(img.width * k));
        c2.height = Math.max(8, Math.round(img.height * k));
        const x = c2.getContext('2d');
        x.drawImage(img, 0, 0, c2.width, c2.height);
        const d = x.getImageData(0, 0, c2.width, c2.height);
        const px = d.data;
        let transparent = false;
        for (let i = 3; i < px.length; i += 4) if (px[i] < 240) { transparent = true; break; }
        for (let i = 0; i < px.length; i += 4) {
          const a = px[i + 3] / 255;
          const lum = (0.299 * px[i] + 0.587 * px[i + 1] + 0.114 * px[i + 2]) / 255;
          const m = transparent ? a : clamp((0.88 - lum) / 0.45);
          const v = Math.round(m * 255);
          px[i] = px[i + 1] = px[i + 2] = v;
          px[i + 3] = 255;
        }
        x.putImageData(d, 0, 0);
        const tex = new T.CanvasTexture(c2);
        info.tex = tex;
        info.aspect = c2.width / c2.height;
        info.mats.forEach((m) => { m.alphaMap = tex; m.needsUpdate = true; });
        info.decals.forEach(sizeDecal);
      };
      img.src = 'data:image/png;base64,' + S.logoImage;
    }
    return info;
  }

  function sizeDecal(d) {
    const a = world.logo.aspect;
    const dw = Math.min(d.fw * 0.62, d.fh * 0.6 * a);
    d.m.scale.set(dw, dw / a, 1);
  }

  /** Logo sur une face de papier : top = face du dessus (impression à plat), sinon face extérieure (dessous). */
  function makeDecal(parent, fw, fh, top, spin = 0) {
    const info = world.logo;
    if (!info) return null;
    const metal = S.finish !== 'whitePrint';
    const col = S.finish === 'goldFoil' ? 0xdcb24c : S.finish === 'silverFoil' ? 0xeef1f4 : 0xf6f6f1;
    const mat = new T.MeshStandardMaterial({ color: col, metalness: metal ? 1 : 0, roughness: metal ? (S.finish === 'silverFoil' ? 0.38 : 0.24) : 0.55,
      envMapIntensity: metal ? 1.8 : 0.5, emissive: col, emissiveIntensity: metal ? 0.28 : 0.1, alphaMap: info.tex, transparent: true, opacity: 0, depthWrite: false,
      polygonOffset: true, polygonOffsetFactor: -4 });
    info.mats.push(mat);
    const m = mesh(new T.PlaneGeometry(1, 1), mat, false);
    m.rotation.set(top ? -HALF : HALF, 0, spin);
    m.position.y = top ? PT / 2 + 0.015 : -(PT / 2 + 0.015);
    m.visible = false;
    parent.add(m);
    const d = { m, fw, fh };
    sizeDecal(d);
    info.decals.push(d);
    return d;
  }

  function decalOpacity(d, o) {
    if (!d) return;
    d.m.material.opacity = o;
    d.m.visible = o > 0.001;
  }

  // ---------------------------------------------------------------- pièces
  function makeChain(width, lens, mat) {
    const root = new T.Group();
    let parent = root;
    const pivots = [], meshes = [];
    for (const len of lens) {
      const pv = new T.Group();
      parent.add(pv);
      pivots.push(pv);
      const m = mesh(new T.BoxGeometry(width, PT, len), mat);
      m.position.z = len / 2;
      pv.add(m);
      meshes.push(m);
      const next = new T.Group();
      next.position.z = len;
      pv.add(next);
      parent = next;
    }
    return { root, pivots, meshes };
  }

  function addGlue(m, w, len, mat) {
    const g = new T.Mesh(new T.BoxGeometry(w * 0.97, 0.012, len * 0.97), mat);
    g.position.y = PT / 2 + 0.008;
    m.add(g);
    return g;
  }

  /** Pièce à plat (carton, doublure, mousse). La géométrie BoxGeometry(w, ép., h) est posée à plat. */
  function addPiece(p) {
    p.asmPos = p.asmPos || p.obj.position.clone();
    p.asmQuat = p.asmQuat || p.obj.quaternion.clone();
    p.thick = p.thick || PT;
    world.pieces.push(p);
    world.items.push(singleItem(p));
    return p;
  }

  function rectLoop(w, h) {
    return [[-w / 2, -h / 2], [w / 2, -h / 2], [w / 2, h / 2], [-w / 2, h / 2]];
  }

  function singleItem(p) {
    const it = {
      row: p.row, w: p.w, h: p.h, canRotate: p.canRotate !== false, pieces: [p],
      loops(pw, ph, rot) {
        const loops = [rectLoop(pw, ph)];
        if (p.holes) {
          for (const hl of p.holes) loops.push(hl.map(([x, z]) => (rot ? [z, -x] : [x, z])));
        }
        return loops;
      },
      place(c, rot, topY) {
        p.sheetWorld = V(c.x, topY + p.thick / 2, c.z);
        p.sheetWorldQuat = rot ? Q(0, HALF, 0) : new T.Quaternion();
        toLocal(p);
      },
    };
    p.item = it;
    return it;
  }

  function toLocal(p) {
    const par = p.obj.parent;
    par.updateWorldMatrix(true, false);
    p.sheetPos = par.worldToLocal(p.sheetWorld.clone());
    const pq = new T.Quaternion();
    par.getWorldQuaternion(pq);
    p.sheetQuat = pq.invert().multiply(p.sheetWorldQuat.clone());
  }

  /** Groupe de pièces de papier qui sortent ensemble d'une seule découpe (patron). */
  function groupItem(row, w, h, parts, footCenterWorld, loopFn) {
    const it = {
      row, w, h, canRotate: false, pieces: parts,
      loops: () => loopFn(),
      place(c, rot, topY) {
        const d = V(c.x - footCenterWorld.x, 0, c.z - footCenterWorld.z);
        for (const p of parts) {
          const fw = p.flatWorld.clone().add(d);
          fw.y = p.flatWorld.y + topY + PT;
          p.sheetWorld = fw;
          p.sheetWorldQuat = p.flatWorldQuat.clone();
          toLocal(p);
        }
      },
    };
    parts.forEach((p) => { p.item = it; world.pieces.push(p); });
    world.items.push(it);
    return it;
  }

  function capturePart(obj, row) {
    obj.updateWorldMatrix(true, false);
    const p = { obj, row, asmPos: obj.position.clone(), asmQuat: obj.quaternion.clone(), thick: PT };
    p.flatWorld = obj.getWorldPosition(V(0, 0, 0));
    p.flatWorldQuat = obj.getWorldQuaternion(new T.Quaternion());
    return p;
  }

  function setPose(p, a, lift = 0) {
    p.obj.position.lerpVectors(p.sheetPos, p.asmPos, a);
    p.obj.position.y += Math.sin(Math.PI * a) * lift;
    p.obj.quaternion.slerpQuaternions(p.sheetQuat, p.asmQuat, a);
  }

  // ---------------------------------------------------------------- patrons
  function crossLoop(Lo, Wo, Ho) {
    const a = Lo / 2, b = Wo / 2, h = Ho, r = TURN, tb = TAB;
    return [
      [a, b + h + r], [-a, b + h + r], [-a, b + h], [-a - tb, b + h], [-a - tb, b],
      [-a - h - r, b], [-a - h - r, -b], [-a - tb, -b], [-a - tb, -b - h], [-a, -b - h],
      [-a, -b - h - r], [a, -b - h - r], [a, -b - h], [a + tb, -b - h], [a + tb, -b],
      [a + h + r, -b], [a + h + r, b], [a + tb, b], [a + tb, b + h], [a, b + h],
    ];
  }

  function chamferLoop(w, h, c) {
    const a = w / 2, b = h / 2;
    return [[-a + c, -b], [a - c, -b], [a, -b + c], [a, b - c], [a - c, b], [-a + c, b], [-a, b - c], [-a, -b + c]];
  }

  // ---------------------------------------------------------------- boîte (fond ouvert)
  function makeTray(name, L, W, H, parent, pos, opts = {}) {
    const t = S.t, Lo = L + 2 * t, Wo = W + 2 * t, Ho = H + t;
    const g = new T.Group();
    g.position.copy(pos);
    parent.add(g);
    const st = new T.Group();
    g.add(st);
    const tr = { name, title: opts.title || '', g, st, L, W, H, Lo, Wo, Ho, t, g0: pos.clone(), boards: [], linings: [], glueLines: [], tapes: [], beads: [], acc: [] };

    const bd = (label, w, h, p, q) => {
      const m = mesh(new T.BoxGeometry(w, t, h), M.board);
      addEdges(m);
      st.add(m);
      return addPiece({ label, obj: m, row: 'board', w, h, thick: t, asmPos: p, asmQuat: q });
    };
    tr.boards.push(bd('القاعدة', L, W, V(0, t / 2, 0), Q()));
    tr.boards.push(bd('جدار طويل أمامي', Lo, Ho, V(0, Ho / 2, W / 2 + t / 2), Q(-HALF, 0)));
    tr.boards.push(bd('جدار طويل خلفي', Lo, Ho, V(0, Ho / 2, -(W / 2 + t / 2)), Q(-HALF, Math.PI)));
    tr.boards.push(bd('جدار قصير', W, Ho, V(L / 2 + t / 2, Ho / 2, 0), Q(-HALF, HALF)));
    tr.boards.push(bd('جدار قصير', W, Ho, V(-(L / 2 + t / 2), Ho / 2, 0), Q(-HALF, -HALF)));

    // Cordons de colle sous chaque mur.
    const gl = (w, d, x, z) => {
      const m = mesh(new T.BoxGeometry(w, 0.22, d), M.bead, false);
      m.position.set(x, t + 0.11, z);
      m.visible = false;
      st.add(m);
      tr.glueLines.push(m);
    };
    gl(L, 0.25, 0, W / 2 - 0.2);
    gl(L, 0.25, 0, -(W / 2 - 0.2));
    gl(0.25, W, L / 2 - 0.2, 0);
    gl(0.25, W, -(L / 2 - 0.2), 0);

    // Angles : ruban, colle ou machine.
    for (const [sx, sz] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) {
      const cg = new T.Group();
      cg.position.set(sx * Lo / 2, 0, sz * Wo / 2);
      const a = mesh(new T.BoxGeometry(0.05, Ho, 1.3), M.tape, false);
      a.position.set(sx * 0.03, Ho / 2, -sz * 0.65);
      const b = mesh(new T.BoxGeometry(1.3, Ho, 0.05), M.tape, false);
      b.position.set(-sx * 0.65, Ho / 2, sz * 0.03);
      cg.add(a, b);
      cg.visible = false;
      st.add(cg);
      tr.tapes.push(cg);
      const bead = mesh(new T.CylinderGeometry(0.2, 0.2, H, 10), M.bead, false);
      bead.position.set(sx * (L / 2 - 0.15), t + H / 2, sz * (W / 2 - 0.15));
      bead.visible = false;
      st.add(bead);
      tr.beads.push(bead);
    }

    // Doublure intérieure.
    if (S.lining && opts.lining !== false) {
      const ln = (label, w, h, p, q) => {
        const m = mesh(new T.BoxGeometry(w, PT, h), M.lining, false);
        g.add(m);
        tr.linings.push(addPiece({ label, obj: m, row: 'lining', w, h, thick: PT, asmPos: p, asmQuat: q }));
      };
      const lh = H - 0.2;
      ln('بطانة القاع', L - 0.2, W - 0.2, V(0, t + PT / 2, 0), Q());
      ln('بطانة جدار', L - 0.2, lh, V(0, t + lh / 2 + 0.1, W / 2 - PT / 2 - 0.01), Q(-HALF, Math.PI));
      ln('بطانة جدار', L - 0.2, lh, V(0, t + lh / 2 + 0.1, -(W / 2 - PT / 2 - 0.01)), Q(-HALF, 0));
      ln('بطانة جدار', W - 0.4, lh, V(L / 2 - PT / 2 - 0.01, t + lh / 2 + 0.1, 0), Q(-HALF, -HALF));
      ln('بطانة جدار', W - 0.4, lh, V(-(L / 2 - PT / 2 - 0.01), t + lh / 2 + 0.1, 0), Q(-HALF, HALF));
    }

    // Machine d'angles (une par boîte).
    if (S.cornerMethod === 'machine') {
      const mg = new T.Group();
      const post = (x) => {
        const p = mesh(new T.BoxGeometry(1.6, Ho + 22, 1.6), M.machine);
        p.position.set(x, (Ho + 22) / 2, -Wo / 2 - 3);
        mg.add(p);
      };
      post(Lo / 2 + 4);
      post(-Lo / 2 - 4);
      const beam = mesh(new T.BoxGeometry(Lo + 10, 2.4, 2.4), M.machine);
      beam.position.set(0, Ho + 22, -Wo / 2 - 3);
      mg.add(beam);
      const head = new T.Group();
      const hb = mesh(new T.BoxGeometry(Lo + 1.5, 1.6, Wo + 1.5), M.dark);
      head.add(hb);
      for (const [sx, sz] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) {
        const anv = mesh(new T.BoxGeometry(1.2, 3, 1.2), M.accent);
        anv.position.set(sx * Lo / 2, -2, sz * Wo / 2);
        head.add(anv);
      }
      mg.add(head);
      mg.visible = false;
      st.add(mg);
      tr.machine = { g: mg, head };
    }

    tr.cross = makeCross(tr);
    return tr;
  }

  function makeCross(tr) {
    const { Lo, Wo, Ho, t } = tr;
    const wg = new T.Group();
    tr.g.add(wg);
    const c = { wg, flaps: [], glue: [] };
    const center = mesh(new T.BoxGeometry(Lo, PT, Wo), M.cover);
    center.position.y = -PT / 2;
    wg.add(center);
    c.center = center;
    c.glue.push(addGlue(center, Lo, Wo, M.glueCross));
    const lens = [Ho + PT / 2, t + PT, Math.max(0.4, TURN - t)];
    const defs = [
      { p: V(0, -PT / 2, Wo / 2 + PT / 2), ry: 0, w: Lo, tabs: true },
      { p: V(0, -PT / 2, -(Wo / 2 + PT / 2)), ry: Math.PI, w: Lo, tabs: true },
      { p: V(Lo / 2 + PT * 1.5, -PT / 2, 0), ry: HALF, w: Wo + 2 * PT, tabs: false },
      { p: V(-(Lo / 2 + PT * 1.5), -PT / 2, 0), ry: -HALF, w: Wo + 2 * PT, tabs: false },
    ];
    for (const d of defs) {
      const root = new T.Group();
      root.position.copy(d.p);
      root.rotation.y = d.ry;
      wg.add(root);
      const ch = makeChain(d.w, lens, M.cover);
      root.add(ch.root);
      ch.meshes.forEach((m, i) => c.glue.push(addGlue(m, d.w, lens[i], M.glueCross)));
      const f = { ch, tabs: [] };
      if (d.tabs) {
        for (const sx of [1, -1]) {
          const pv = new T.Group();
          pv.position.set(sx * (d.w / 2 + PT / 2), 0, 0);
          ch.pivots[0].add(pv);
          const m = mesh(new T.BoxGeometry(TAB, PT, Ho), M.cover);
          m.position.set(sx * TAB / 2, 0, Ho / 2);
          pv.add(m);
          c.glue.push(addGlue(m, TAB, Ho, M.glueCross));
          f.tabs.push({ pv, sx });
        }
      }
      c.flaps.push(f);
    }
    wg.visible = false;
    // La croix entière est une seule découpe laser.
    tr.g.updateWorldMatrix(true, true);
    const part = capturePart(wg, 'cover');
    const fw = Lo + 2 * (Ho + TURN), fh = Wo + 2 * (Ho + TURN);
    groupItem('cover', fw, fh, [part], part.flatWorld.clone(), () => [crossLoop(Lo, Wo, Ho)]);
    c.part = part;
    return c;
  }

  function foldCross(c, fb, tabs, lr, cap, inner) {
    c.flaps.forEach((f, i) => {
      f.ch.pivots[0].rotation.x = -HALF * (i < 2 ? fb : lr);
      f.ch.pivots[1].rotation.x = -HALF * cap;
      f.ch.pivots[2].rotation.x = -HALF * inner;
      f.tabs.forEach((tb) => { tb.pv.rotation.z = tb.sx * HALF * tabs; /* rabat vers l'intérieur */ });
    });
  }

  function trayFoam(tr, host) {
    if (S.foamCut === 'none') return null;
    const ft = Math.min(S.foamThk, tr.H * 0.9);
    const fw = tr.L - 0.2, fh = tr.W - 0.2;
    const cv = document.createElement('canvas');
    cv.width = 512;
    cv.height = Math.max(64, Math.round(512 * fh / fw));
    const x = cv.getContext('2d');
    x.fillStyle = '#3a3a3a';
    x.fillRect(0, 0, cv.width, cv.height);
    x.fillStyle = '#111';
    const holes = [];
    if (S.foamCut === 'complex') {
      const W2 = cv.width, H2 = cv.height;
      x.beginPath();
      x.ellipse(W2 / 2, H2 * 0.62, W2 * 0.2, H2 * 0.26, 0, 0, Math.PI * 2);
      x.fill();
      x.fillRect(W2 * 0.45, H2 * 0.18, W2 * 0.1, H2 * 0.25);
      x.fillRect(W2 * 0.42, H2 * 0.1, W2 * 0.16, H2 * 0.09);
      const n = 24, rx = fw * 0.2, rz = fh * 0.26, cz = fh * (0.62 - 0.5);
      const loop = [];
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2;
        loop.push([Math.cos(a) * rx, cz + Math.sin(a) * rz]);
      }
      holes.push(loop);
      holes.push(rectLoop(fw * 0.1, fh * 0.25).map(([a, b]) => [a, b + fh * (0.305 - 0.5)]));
    } else {
      const nx = clamp(S.slotsX, 1, 12), ny = clamp(S.slotsY, 1, 12);
      const m = 0.08, gg = 0.05;
      const cw = (1 - 2 * m - gg * (nx - 1)) / nx, ch = (1 - 2 * m - gg * (ny - 1)) / ny;
      for (let i = 0; i < nx; i++) {
        for (let j = 0; j < ny; j++) {
          const u0 = m + i * (cw + gg), v0 = m + j * (ch + gg);
          x.fillRect(u0 * cv.width, v0 * cv.height, cw * cv.width, ch * cv.height);
          const cx = (u0 + cw / 2 - 0.5) * fw, cz = (v0 + ch / 2 - 0.5) * fh;
          holes.push(rectLoop(cw * fw, ch * fh).map(([a, b]) => [a + cx, b + cz]));
        }
      }
    }
    const tex = new T.CanvasTexture(cv);
    tex.colorSpace = T.SRGBColorSpace;
    const top = new T.MeshStandardMaterial({ map: tex, roughness: 1, envMapIntensity: 0.3 });
    const mats = [M.foam, M.foam, top, M.foam, M.foam, M.foam];
    const m = mesh(new T.BoxGeometry(fw, ft, fh), mats);
    scene.add(m);
    const p = { label: 'إسفنج', obj: m, row: 'foam', w: fw, h: fh, thick: ft, holes, host,
      hostPos: V(0, S.t + (S.lining ? PT : 0) + ft / 2 + 0.01, 0), asmPos: V(0, 0, 0), asmQuat: new T.Quaternion() };
    world.pieces.push(p);
    world.items.push(singleItem(p));
    world.foam = p;
    return p;
  }

  // ---------------------------------------------------------------- modèles
  function buildMagnetic() {
    const L = S.l, W = S.w, H = S.h, t = S.t;
    const Lo = L + 2 * t, Wo = W + 2 * t;
    const crossW = Lo + 2 * (H + t + TURN);
    const sp = crossW / 2 + Lo / 2 + 18;
    const caseRoot = new T.Group();
    caseRoot.position.set(sp, 0, 0);
    scene.add(caseRoot);
    world.holder = caseRoot;
    const tr = makeTray('base', L, W, H, caseRoot, V(-sp, 0, 0));
    world.trays.push(tr);
    world.cs = makeCase(caseRoot, tr);
    trayFoam(tr, tr);
    world.asmCenter = V(0, H / 2, 0);
    world.asmSize = Math.max(crossW, Wo + 2 * (H + t + TURN));
    world.productCenter = V(sp, H / 2, 0);
    world.productSize = Math.max(Lo, Wo, H) + 4;
    world.logoTmp = makeDecal(world.cs.topPaper, world.cs.Lc, world.cs.Wc, true);
    world.logoFinal = makeDecal(world.cs.topPaper, world.cs.Lc, world.cs.Wc, false);
  }

  function makeCase(cg, tr) {
    const t = S.t, { lc: Lc, wc: Wc, hc: Hc, g } = S.cs; // calculé par pricing.dart (mêmes cotes que la découpe)
    const c = { cg, Lc, Wc, Hc, g, t, papers: [], strips: [], boards: [] };
    const lens = [t + PT, Math.max(0.4, TURN - t)];
    const addSeg = (grp, len, zc, label) => {
      const b = mesh(new T.BoxGeometry(Lc, t, len), M.board);
      addEdges(b);
      b.position.set(0, t / 2, zc);
      grp.add(b);
      c.boards.push({ label, obj: b, row: 'board', w: Lc, h: len, thick: t });
      const p = mesh(new T.BoxGeometry(Lc, PT, len), M.cover);
      p.position.set(0, -PT / 2, zc);
      grp.add(p);
      addGlue(p, Lc, len, M.glueCase);
      c.papers.push(p);
      for (const sx of [1, -1]) {
        const root = new T.Group();
        root.position.set(sx * Lc / 2, -PT / 2, zc);
        root.rotation.y = sx * HALF;
        grp.add(root);
        const ch = makeChain(len, lens, M.cover);
        root.add(ch.root);
        c.strips.push({ ch });
        c.papers.push(root);
      }
      return p;
    };
    const addEnd = (grp, pos, ry) => {
      const root = new T.Group();
      root.position.copy(pos);
      root.rotation.y = ry;
      grp.add(root);
      const ch = makeChain(Lc, lens, M.cover);
      root.add(ch.root);
      c.strips.push({ ch, end: true });
      c.papers.push(root);
    };
    // Le papier est continu : il couvre aussi les charnières entre les plaques.
    const hinge = (grp, zc) => {
      const m = mesh(new T.BoxGeometry(Lc + 2 * PT, PT, g / 2 + PT), M.cover);
      m.position.set(0, -PT / 2, zc);
      grp.add(m);
      c.papers.push(m);
    };
    addSeg(cg, Wc, 0, 'قاعدة الغلاف');
    hinge(cg, -(Wc / 2 + g / 4));
    addEnd(cg, V(0, -PT / 2, Wc / 2), 0);
    const spine = new T.Group();
    spine.position.set(0, 0, -(Wc / 2 + g / 2));
    cg.add(spine);
    addSeg(spine, Hc, -(g / 2 + Hc / 2), 'الظهر');
    hinge(spine, -g / 4);
    hinge(spine, -(g * 0.75 + Hc));
    const top = new T.Group();
    top.position.set(0, 0, -(g + Hc));
    spine.add(top);
    c.topPaper = addSeg(top, Wc, -(g / 2 + Wc / 2), 'الغطاء العلوي');
    hinge(top, -g / 4);
    hinge(top, -(g * 0.75 + Wc));
    const flap = new T.Group();
    flap.position.set(0, 0, -(g + Wc));
    top.add(flap);
    hinge(flap, -g / 4);
    addSeg(flap, Hc, -(g / 2 + Hc / 2), 'اللسان المغناطيسي');
    addEnd(flap, V(0, -PT / 2, -(g / 2 + Hc)), Math.PI);
    Object.assign(c, { spine, top, flap });

    if (S.magnets > 0) {
      const mg = new T.Group();
      const n = clamp(S.magnets, 1, 6);
      for (let i = 0; i < n; i++) {
        const m = mesh(new T.CylinderGeometry(0.6, 0.6, 0.3, 20), M.metal);
        m.position.x = n === 1 ? 0 : (i / (n - 1) - 0.5) * Lc * 0.7;
        mg.add(m);
      }
      mg.position.set(0, t - 0.1, -(g / 2 + Hc - 1.3));
      mg.visible = false;
      flap.add(mg);
      c.magnet = mg;
    }

    c.linings = [];
    if (S.lining) {
      const ln = (grp, label, w, h, zc) => {
        const m = mesh(new T.BoxGeometry(w, PT, h), M.lining, false);
        m.position.set(0, t + PT / 2 + 0.005, zc);
        grp.add(m);
        c.linings.push({ label, obj: m, row: 'lining', w, h, thick: PT });
      };
      ln(spine, 'بطانة الظهر', Lc - 0.8, Hc - 0.8, -(g / 2 + Hc / 2));
      ln(top, 'بطانة الغطاء', Lc - 0.8, Wc - 0.8, -(g / 2 + Wc / 2));
      ln(flap, 'بطانة اللسان', Lc - 0.8, Hc - 0.8, -(g / 2 + Hc / 2));
    }
    cg.updateWorldMatrix(true, true);
    c.boards.forEach((b) => addPiece(b));
    c.linings.forEach((b) => addPiece(b));
    const parts = c.papers.map((o) => capturePart(o, 'cover'));
    const len = 2 * Wc + 3 * g + 2 * Hc + 2 * TURN;
    const fc = cg.localToWorld(V(0, 0, -(Wc + 3 * g + 2 * Hc) / 2));
    c.paperItem = groupItem('cover', Lc + 2 * TURN, len, parts, fc, () => [chamferLoop(Lc + 2 * TURN, len, TURN)]);
    c.parts = parts;
    c.paperCenter = fc;
    c.len = len;
    return c;
  }

  function buildLidBase() {
    const L = S.l, W = S.w, H = S.h, t = S.t;
    const Lo = L + 2 * t, Wo = W + 2 * t;
    const Li = S.trays[1].l, Wi = S.trays[1].w, Hl = S.trays[1].h;
    const crossW = Lo + 2 * (H + t + TURN);
    const lidCrossW = Li + 2 * t + 2 * (Hl + t + TURN);
    const sp = crossW / 2 + lidCrossW / 2 + 10;
    const holder = new T.Group();
    scene.add(holder);
    world.holder = holder;
    const base = makeTray('base', L, W, H, holder, V(0, 0, 0), { title: 'العلبة' });
    const lid = makeTray('lid', Li, Wi, Hl, holder, V(sp, 0, 0), { title: 'الغطاء' });
    world.trays.push(base, lid);
    world.base = base;
    world.lid = lid;
    trayFoam(base, base);
    world.logoTmp = makeDecal(lid.cross.center, lid.Lo, lid.Wo, true);
    world.logoFinal = makeDecal(lid.cross.center, lid.Lo, lid.Wo, false);
    // Fermoirs sur les côtés de la base.
    const n = clamp(S.clasps, 0, 4);
    const spots = [[1, 0], [-1, 0], [0, 1], [0, -1]];
    for (let i = 0; i < n; i++) {
      const [sx, sz] = spots[i];
      const m = mesh(new T.BoxGeometry(sx ? 0.8 : 2.4, 2.4, sx ? 2.4 : 0.8), M.plastic);
      m.position.set(sx * (base.Lo / 2 + PT + 0.4), base.Ho * 0.72, sz * (base.Wo / 2 + PT + 0.4));
      m.visible = false;
      base.g.add(m);
      world.acc.push(m);
    }
    world.lidClosedY = base.Ho + lid.t + 2 * PT;
    world.asmCenter = V(sp / 2, H / 2, 0);
    world.asmSize = sp + Math.max(crossW, lidCrossW);
    world.productCenter = V(0, H / 2, 0);
    world.productSize = Math.max(Lo, Wo, H) + 5;
  }

  /** Tiroir : une boîte ouverte qui coulisse dans un fourreau (monté debout sur son dos). */
  function buildDrawer() {
    const [a, b] = S.trays, t = S.t;
    const holder = new T.Group();
    scene.add(holder);
    world.holder = holder;
    const wa = a.l + 2 * t + 2 * (a.h + t + TURN), wb = b.l + 2 * t + 2 * (b.h + t + TURN);
    const sp = wa / 2 + wb / 2 + 8;
    const base = makeTray('tray', a.l, a.w, a.h, holder, V(0, 0, 0), { title: 'الدرج' });
    const sleeve = makeTray('sleeve', b.l, b.w, b.h, holder, V(sp, 0, 0), { title: 'الغلاف المنزلق (واقف على ظهره)', lining: false });
    world.trays.push(base, sleeve);
    world.base = base;
    world.sleeve = sleeve;
    trayFoam(base, base);
    const face = sleeve.cross.flaps[1].ch.meshes[0];
    world.logoTmp = makeDecal(face, sleeve.Lo, sleeve.Ho, true, Math.PI);
    world.logoFinal = makeDecal(face, sleeve.Lo, sleeve.Ho, false, Math.PI);
    world.sleevePos = V(0, sleeve.Wo / 2 + PT, -(base.Wo / 2) - t - 2 * PT);
    world.trayY = t + 3 * PT;
    if (S.ribbon > 0) {
      const m = mesh(new T.TorusGeometry(0.95, 0.07, 8, 28), M.ribbon);
      m.scale.set(1, 1, 5);
      const g = new T.Group();
      m.rotation.set(0, HALF, 0);
      g.add(m);
      g.position.set(0, base.Ho * 0.52, base.Wo / 2 + 0.75);
      g.visible = false;
      base.g.add(g);
      world.acc.push(g);
    }
    world.asmCenter = V(sp / 2, a.h / 2, 0);
    world.asmSize = sp + Math.max(wa, wb);
    world.productCenter = V(0, sleeve.Wo / 2, 0);
    world.productSize = Math.max(sleeve.Lo, base.Wo, sleeve.Wo) + 5;
  }

  /** Boîte à gorge : fond et couvercle de même taille, réunis par une boîte intérieure qui dépasse. */
  function buildShoulder() {
    const [a, b, c] = S.trays, t = S.t;
    const holder = new T.Group();
    scene.add(holder);
    world.holder = holder;
    const cw = (x) => x.l + 2 * t + 2 * (x.h + t + TURN);
    const x1 = cw(a) / 2 + cw(b) / 2 + 6, x2 = x1 + cw(b) / 2 + cw(c) / 2 + 6;
    const base = makeTray('base', a.l, a.w, a.h, holder, V(0, 0, 0), { title: 'القاعدة', lining: false });
    const neck = makeTray('neck', b.l, b.w, b.h, holder, V(x1, 0, 0), { title: 'الرقبة الداخلية' });
    const lid = makeTray('lid', c.l, c.w, c.h, holder, V(x2, 0, 0), { title: 'الغطاء' });
    world.trays.push(base, neck, lid);
    world.base = base;
    world.neck = neck;
    world.lid = lid;
    trayFoam(neck, neck);
    world.logoTmp = makeDecal(lid.cross.center, lid.Lo, lid.Wo, true);
    world.logoFinal = makeDecal(lid.cross.center, lid.Lo, lid.Wo, false);
    world.neckY = t + 2 * PT;
    world.lidClosedY = base.Ho + lid.Ho + 3 * PT;
    world.asmCenter = V(x2 / 2, a.h / 2, 0);
    world.asmSize = x2 + cw(a) / 2 + cw(c) / 2;
    world.productCenter = V(0, world.lidClosedY / 2, 0);
    world.productSize = Math.max(base.Lo, base.Wo, world.lidClosedY) + 5;
  }

  function buildSuitcase() {
    const L = S.l, D = S.w / 2, Hs = S.h, t = S.t;
    const Lo = L + 2 * t, Wo = Hs + 2 * t, Ho = D + t;
    const spread = Ho + TURN + 3;
    const hold = new T.Group();
    scene.add(hold);
    world.holder = hold;
    const stand = new T.Group();
    hold.add(stand);
    world.stand = stand;
    const back = makeTray('back', L, Hs, D, stand, V(-(Lo / 2 + spread), 0, 0));
    const pivot = new T.Group();
    pivot.position.set(0, Ho, 0);
    stand.add(pivot);
    world.pivot = pivot;
    const front = makeTray('front', L, Hs, D, pivot, V(Lo / 2 + spread, -Ho, 0));
    world.trays.push(back, front);
    world.back = back;
    world.front = front;
    world.sc = { Lo, Wo, Ho, spread };
    trayFoam(back, back);
    world.logoTmp = makeDecal(front.cross.center, Lo, Wo, true);
    world.logoFinal = makeDecal(front.cross.center, Lo, Wo, false, Math.PI);

    const acc = (geo, mat, x, y, z, rz = 0) => {
      const m = mesh(geo, mat);
      m.position.set(x, y, z);
      m.rotation.z = rz;
      m.visible = false;
      stand.add(m);
      world.acc.push(m);
      return m;
    };
    const nW = clamp(S.wheels, 0, 8);
    for (let i = 0; i < nW; i++) {
      const xx = i % 4 < 2 ? -Lo + 2 : -2;
      const yy = i % 2 === 0 ? 1.6 : Ho - 1.6;
      acc(new T.CylinderGeometry(1.3, 1.3, 1.1, 20), M.rubber, xx, yy, Wo / 2 + 1.3, HALF);
    }
    const nH = clamp(S.hinges, 0, 6);
    for (let i = 0; i < nH; i++) {
      const z = (nH === 1 ? 0 : (i / (nH - 1) - 0.5)) * Wo * 0.7;
      acc(new T.BoxGeometry(0.4, 4, 3), M.plastic, 0.2, Ho, z);
    }
    const nC = clamp(S.clasps, 0, 6);
    for (let i = 0; i < nC; i++) {
      const z = (nC === 1 ? 0 : (i / (nC - 1) - 0.5)) * Wo * 0.35;
      acc(new T.BoxGeometry(0.7, 3.2, 2.4), M.plastic, -Lo - PT - 0.35, Ho, z);
    }
    for (let i = 0; i < clamp(S.handles, 0, 2); i++) {
      acc(new T.BoxGeometry(Lo * 0.35, 1.2, 1.4), M.rubber, -Lo / 2 + (i ? Lo * 0.2 : 0) - (clamp(S.handles, 0, 2) > 1 ? Lo * 0.1 : 0), Ho * 0.5, -Wo / 2 - 2);
    }
    world.asmCenter = V(0, D / 2, 0);
    world.asmSize = 2 * (Lo + spread * 2);
    world.productCenter = V(0, Wo / 2 + 2.5, 0);
    world.productSize = Math.max(Lo, Wo, 2 * Ho) + 6;
  }

  /** Tapis de coupe vert quadrillé (1 cm) sous la zone de montage : repère d'échelle. */
  function addMat() {
    const w = world;
    let x0 = w.asmCenter.x - w.asmSize / 2, x1 = w.asmCenter.x + w.asmSize / 2;
    let z0 = w.asmCenter.z - w.asmSize / 2, z1 = w.asmCenter.z + w.asmSize / 2;
    const ps = w.productSize * 1.6;
    x0 = Math.min(x0, w.productCenter.x - ps); x1 = Math.max(x1, w.productCenter.x + ps);
    z0 = Math.min(z0, w.productCenter.z - ps); z1 = Math.max(z1, w.productCenter.z + ps);
    if (w.cs) { z0 = Math.min(z0, w.cs.paperCenter.z - w.cs.len / 2 - 4); }
    const W = Math.ceil(x1 - x0 + 8), H = Math.ceil(z1 - z0 + 8);
    const ppc = Math.max(4, Math.min(16, Math.floor(2048 / Math.max(W, H))));
    const cv = document.createElement('canvas');
    cv.width = W * ppc;
    cv.height = H * ppc;
    const c = cv.getContext('2d');
    const cx = ((mode === 'sim' ? w.asmCenter.x : w.productCenter.x) - (x0 + x1) / 2 + W / 2) * ppc;
    const cz = (w.productCenter.z - (z0 + z1) / 2 + H / 2) * ppc;
    const rad = mode === 'sim' ? Math.max(cv.width, cv.height) * 0.62 : w.productSize * 1.9 * ppc;
    const gr = c.createRadialGradient(cx, cz, 0, cx, cz, rad);
    gr.addColorStop(0, '#6a6f78');
    gr.addColorStop(0.45, '#474b53');
    gr.addColorStop(1, '#24272c');
    c.fillStyle = gr;
    c.fillRect(0, 0, cv.width, cv.height);
    if (mode === 'sim') { // tapis de coupe gradué : seulement dans le simulateur
      for (let i = 0; i <= Math.max(W, H); i++) {
        if (i % 5) continue;
        c.strokeStyle = i % 10 === 0 ? 'rgba(240,150,92,0.5)' : 'rgba(255,255,255,0.12)';
        c.lineWidth = i % 10 === 0 ? 2 : 1;
        if (i <= W) { c.beginPath(); c.moveTo(i * ppc, 0); c.lineTo(i * ppc, cv.height); c.stroke(); }
        if (i <= H) { c.beginPath(); c.moveTo(0, i * ppc); c.lineTo(cv.width, i * ppc); c.stroke(); }
      }
      c.fillStyle = 'rgba(255,205,170,0.9)';
      c.font = Math.round(ppc * 1.6) + 'px sans-serif';
      for (let i = 10; i < W; i += 10) c.fillText(String(i), i * ppc + 2, ppc * 2);
    }
    const tex = new T.CanvasTexture(cv);
    tex.colorSpace = T.SRGBColorSpace;
    tex.anisotropy = 8;
    const mat = new T.Mesh(new T.PlaneGeometry(W, H), new T.MeshStandardMaterial({ map: tex, roughness: 0.9, envMapIntensity: 0.3 }));
    mat.rotation.x = -HALF;
    mat.position.set((x0 + x1) / 2, -0.1, (z0 + z1) / 2);
    mat.receiveShadow = true;
    scene.add(mat);
  }

  // ---------------------------------------------------------------- étiquettes
  function textCanvas(lines, w = 512, h = 200, bg = null) {
    const cv = document.createElement('canvas');
    cv.width = w;
    cv.height = h;
    const c = cv.getContext('2d');
    if (bg) {
      c.fillStyle = bg;
      const r = 26;
      c.beginPath();
      c.moveTo(r, 0); c.lineTo(w - r, 0); c.quadraticCurveTo(w, 0, w, r); c.lineTo(w, h - r);
      c.quadraticCurveTo(w, h, w - r, h); c.lineTo(r, h); c.quadraticCurveTo(0, h, 0, h - r); c.lineTo(0, r);
      c.quadraticCurveTo(0, 0, r, 0); c.fill();
    }
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.direction = 'rtl';
    const n = lines.length;
    lines.forEach((ln, i) => {
      let fs = i === 0 ? 64 : 56;
      c.font = (i === 0 ? '700 ' : '600 ') + fs + 'px sans-serif';
      while (c.measureText(ln).width > w * 0.92 && fs > 14) { fs -= 4; c.font = (i === 0 ? '700 ' : '600 ') + fs + 'px sans-serif'; }
      const y = h * (i + 0.5) / n;
      if (!bg) { c.lineWidth = 10; c.strokeStyle = 'rgba(255,255,255,0.92)'; c.strokeText(ln, w / 2, y); }
      c.fillStyle = bg ? '#fff' : '#1d1d1d';
      c.fillText(ln, w / 2, y);
    });
    const t = new T.CanvasTexture(cv);
    t.colorSpace = T.SRGBColorSpace;
    t.anisotropy = 8;
    return t;
  }

  /** Étiquette posée à plat sur une pièce de la feuille (nom + dimensions). */
  function sheetLabel(it, c, topY) {
    const p0 = it.pieces[0];
    const name = p0.label || (it.row === 'cover' ? 'باترون التغليف' : '');
    const tex = textCanvas([name, fmt(it.w) + ' × ' + fmt(it.h) + ' سم']);
    const lw = Math.min(it.pw * 0.9, it.ph * 0.9 * 2.56);
    const m = new T.Mesh(new T.PlaneGeometry(lw, lw / 2.56), new T.MeshBasicMaterial({ map: tex, transparent: true, depthWrite: false }));
    m.rotation.x = -HALF;
    m.position.set(c.x, topY + (p0.thick || PT) + 0.08, c.z);
    m.renderOrder = 5;
    m.visible = false;
    scene.add(m);
    it.label = m;
  }

  /** Bulle flottante au-dessus d'une pièce pendant le montage. */
  function tag(p, on) {
    if (!on) { if (p.tag) p.tag.visible = false; return; }
    if (!p.tag) {
      const tex = textCanvas([p.label || '', fmt(p.w) + ' × ' + fmt(p.h) + ' سم'], 512, 200, 'rgba(120,86,10,0.92)');
      const sp = new T.Sprite(new T.SpriteMaterial({ map: tex, depthTest: false, transparent: true }));
      sp.renderOrder = 10;
      const sw = clamp(world.productSize * 0.55, 9, 30);
      sp.scale.set(sw, sw / 2.56, 1);
      scene.add(sp);
      p.tag = sp;
    }
    const wp = p.obj.getWorldPosition(V(0, 0, 0));
    p.tag.position.set(wp.x, wp.y + clamp(world.productSize * 0.35, 4, 16), wp.z);
    p.tag.visible = true;
  }

  function hideTransient() {
    for (const it of world.items) if (it.label) it.label.visible = false;
    for (const p of world.pieces) if (p.tag) p.tag.visible = false;
  }

  // ---------------------------------------------------------------- feuilles & laser
  function packRow(items, SW, SH) {
    const MG = 1, G = 0.8;
    const sheets = [];
    let cur = null, x = 0, y = 0, shelf = 0;
    const newSheet = (w, h) => {
      cur = { w: Math.max(SW, w + 2 * MG), h: Math.max(SH, h + 2 * MG), items: [] };
      sheets.push(cur);
      x = MG;
      y = MG;
      shelf = 0;
    };
    items.sort((a, b) => Math.max(b.w, b.h) - Math.max(a.w, a.h));
    for (const it of items) {
      let w = it.w, h = it.h, rot = false;
      if (it.canRotate && h > w && h <= SW - 2 * MG) {
        [w, h] = [h, w];
        rot = true;
      }
      if (!cur) newSheet(w, h);
      if (x + w > cur.w - MG + 1e-6) {
        x = MG;
        y += shelf + G;
        shelf = 0;
      }
      if (y + h > cur.h - MG + 1e-6 || x + w > cur.w - MG + 1e-6) newSheet(w, h);
      Object.assign(it, { sx: x, sy: y, rot, pw: w, ph: h });
      cur.items.push(it);
      x += w + G;
      shelf = Math.max(shelf, h);
    }
    return sheets;
  }

  const ROWS = ['board', 'cover', 'lining', 'foam'];
  const ROW_AR = { board: 'الكرتون الرمادي', cover: 'ورق التغليف', lining: 'ورق البطانة', foam: 'الإسفنج' };

  function layoutSheets() {
    const size = {
      board: S.sheets.board, cover: S.sheets.cover, lining: S.sheets.cover, foam: S.sheets.foam,
    };
    const maxH = Math.max(size.board[1], size.cover[1], size.foam[1]);
    let z = -(world.asmSize / 2 + 18) - maxH / 2;
    const x0 = -size.board[0] / 2;
    world.rowInfo = {};
    for (const r of ROWS) {
      const items = world.items.filter((i) => i.row === r);
      if (!items.length) continue;
      const [SW, SH] = size[r];
      const sheets = packRow(items, SW, SH);
      const thick = r === 'board' ? S.t : r === 'foam' ? Math.min(S.foamThk, 5) : 0.08;
      const mat = r === 'board' ? M.board : r === 'foam' ? M.foam : r === 'lining' ? M.lining : M.cover;
      const info = { sheets: [], loops: [], items, thick, z, x0, w: 0, h: 0, bb: [1e9, -1e9, 1e9, -1e9] };
      let x = x0;
      for (const sh of sheets) {
        const m = mesh(new T.BoxGeometry(sh.w, thick, sh.h), mat, false);
        m.position.set(x + sh.w / 2, thick / 2, z);
        m.visible = false;
        scene.add(m);
        info.sheets.push(m);
        world.sheets.push(m);
        for (const it of sh.items) {
          const c = V(x + it.sx + it.pw / 2, 0, z - sh.h / 2 + it.sy + it.ph / 2);
          it.place(c, it.rot, thick);
          sheetLabel(it, c, thick);
          info.bb[0] = Math.min(info.bb[0], c.x - it.pw / 2); info.bb[1] = Math.max(info.bb[1], c.x + it.pw / 2);
          info.bb[2] = Math.min(info.bb[2], c.z - it.ph / 2); info.bb[3] = Math.max(info.bb[3], c.z + it.ph / 2);
          for (const lp of it.loops(it.pw, it.ph, it.rot)) {
            info.loops.push({ item: it, pts: lp.map(([px, pz]) => V(c.x + px, thick + 0.03, c.z + pz)) });
          }
        }
        x += sh.w + 8;
        info.h = Math.max(info.h, sh.h);
      }
      info.w = x - 8 - x0;
      info.center = V(x0 + info.w / 2, 0, z);
      info.count = sheets.length;
      world.rowInfo[r] = info;
      z -= info.h + 16;
    }
  }

  function buildLaser() {
    const head = new T.Group();
    const body = mesh(new T.BoxGeometry(4, 3, 4), M.dark);
    body.position.y = 9.5;
    const noz = mesh(new T.CylinderGeometry(0.5, 0.9, 2, 16), M.metal);
    noz.position.y = 7;
    const beam = new T.Mesh(new T.CylinderGeometry(0.08, 0.08, 6, 8), M.red);
    beam.position.y = 3;
    const glow = new T.Mesh(new T.SphereGeometry(0.45, 12, 10), M.glow);
    glow.position.y = 0.15;
    head.add(body, noz, beam, glow);
    head.visible = false;
    scene.add(head);
    const gantry = mesh(new T.BoxGeometry(1, 1.8, 2.2), M.machine);
    gantry.visible = false;
    scene.add(gantry);
    world.laser = { head, gantry };
    for (const r of Object.keys(world.rowInfo)) {
      const info = world.rowInfo[r];
      const pos = [];
      const path = [];
      let lenAcc = 0, prev = null;
      const reveal = new Map();
      for (const lp of info.loops) {
        const pts = lp.pts.concat([lp.pts[0]]);
        if (prev) lenAcc += prev.distanceTo(pts[0]);
        path.push({ p: pts[0], at: lenAcc, cut: false });
        for (let i = 1; i < pts.length; i++) {
          const d = pts[i - 1].distanceTo(pts[i]);
          pos.push(pts[i - 1].x, pts[i - 1].y, pts[i - 1].z, pts[i].x, pts[i].y, pts[i].z);
          lenAcc += d;
          path.push({ p: pts[i], at: lenAcc, cut: true, vi: pos.length / 3 });
        }
        prev = pts[pts.length - 1];
        reveal.set(lp.item, lenAcc);
      }
      const nSeg = pos.length / 6;
      const lum = (c) => { const k = new T.Color(c); return 0.299 * k.r + 0.587 * k.g + 0.114 * k.b; };
      const baseCol = r === 'board' ? 0x8d8a83 : r === 'foam' ? 0x3a3a3a : r === 'lining' ? hex(S.liningColor) : hex(S.coverColor);
      const lineCol = lum(baseCol) < 0.35 ? 0xf2e6c9 : 0x1e0f04;
      const lw = clamp(info.w / 260, 0.22, 0.6);
      const line = new T.InstancedMesh(new T.BoxGeometry(1, 0.04, lw), new T.MeshBasicMaterial({ color: lineCol }), Math.max(nSeg, 1));
      const mtx = new T.Matrix4(), qq = new T.Quaternion(), sc = V(1, 1, 1), up = V(0, 1, 0);
      for (let k = 0; k < nSeg; k++) {
        const a = V(pos[k * 6], pos[k * 6 + 1], pos[k * 6 + 2]), b = V(pos[k * 6 + 3], pos[k * 6 + 4], pos[k * 6 + 5]);
        const d = b.clone().sub(a);
        qq.setFromAxisAngle(up, -Math.atan2(d.z, d.x));
        sc.set(d.length() + lw, 1, 1);
        mtx.compose(a.clone().add(b).multiplyScalar(0.5), qq, sc);
        line.setMatrixAt(k, mtx);
      }
      line.count = 0;
      line.visible = false;
      line.frustumCulled = false;
      scene.add(line);
      const trail = new T.Mesh(new T.BoxGeometry(1, 0.06, lw * 1.4), M.red);
      trail.visible = false;
      scene.add(trail);
      // Banc de la machine laser : plateau nid d'abeille + rails.
      const bed = new T.Group();
      const bw = info.w + 10, bh = info.h + 10;
      const plate = mesh(new T.BoxGeometry(bw, 1, bh), M.dark, false);
      plate.position.set(info.center.x, -0.6, info.center.z);
      bed.add(plate);
      for (const sx of [-1, 1]) {
        const rail = mesh(new T.BoxGeometry(3, 8, bh + 8), M.machine);
        rail.position.set(info.center.x + sx * (bw / 2 + 1.5), 4, info.center.z);
        bed.add(rail);
      }
      bed.visible = false;
      scene.add(bed);
      Object.assign(info, { path, total: Math.max(lenAcc, 1), line, trail, bed, nSeg, reveal });
    }
    // Presse à dorure à chaud.
    const press = new T.Group();
    const col = mesh(new T.BoxGeometry(3, 30, 3), M.machine);
    col.position.set(0, 15, -9);
    const arm = mesh(new T.BoxGeometry(3, 3, 10), M.machine);
    arm.position.set(0, 28.5, -4.5);
    press.add(col, arm);
    const ph = new T.Group();
    const piston = mesh(new T.CylinderGeometry(0.8, 0.8, 8, 14), M.metal);
    piston.position.y = 5;
    const plate = mesh(new T.BoxGeometry(9, 1.6, 7), M.heat);
    plate.position.y = 0.8;
    ph.add(piston, plate);
    press.add(ph);
    press.visible = false;
    scene.add(press);
    world.press = { g: press, head: ph, plate };
  }

  function laserAt(info, t) {
    const L = t * info.total;
    let i = 0;
    while (i < info.path.length - 1 && info.path[i + 1].at < L) i++;
    const a = info.path[i], b = info.path[Math.min(i + 1, info.path.length - 1)];
    const k = b.at > a.at ? clamp((L - a.at) / (b.at - a.at)) : 1;
    const p = a.p.clone().lerp(b.p, k);
    let verts = 0;
    for (let j = 0; j <= i; j++) if (info.path[j].cut) verts = info.path[j].vi;
    return { p, verts, L };
  }

  // ---------------------------------------------------------------- remise à zéro
  function reset() {
    const w = world;
    for (const p of w.pieces) {
      if (p === w.foam) scene.add(p.obj);
      p.obj.visible = false;
      setPose(p, 0);
    }
    w.sheets.forEach((m) => { m.visible = false; });
    for (const r of Object.keys(w.rowInfo)) {
      const info = w.rowInfo[r];
      info.line.visible = false;
      info.line.count = 0;
      info.trail.visible = false;
      info.bed.visible = false;
    }
    w.laser.head.visible = false;
    w.laser.gantry.visible = false;
    w.press.g.visible = false;
    M.glueCross.opacity = 0;
    M.glueCase.opacity = 0;
    for (const tr of w.trays) {
      tr.g.position.copy(tr.g0);
      tr.g.rotation.set(0, 0, 0);
      tr.st.position.set(0, 0, 0);
      foldCross(tr.cross, 0, 0, 0, 0, 0);
      tr.glueLines.forEach((m) => { m.visible = false; });
      tr.tapes.forEach((m) => { m.visible = false; m.scale.y = 1; });
      tr.beads.forEach((m) => { m.visible = false; m.scale.y = 1; });
      if (tr.machine) tr.machine.g.visible = false;
    }
    if (w.cs) {
      w.cs.spine.rotation.x = 0;
      w.cs.top.rotation.x = 0;
      w.cs.flap.rotation.x = 0;
      w.cs.strips.forEach((s) => { s.ch.pivots[0].rotation.x = 0; s.ch.pivots[1].rotation.x = 0; });
      if (w.cs.magnet) w.cs.magnet.visible = false;
    }
    if (w.stand) {
      w.stand.rotation.set(0, 0, 0);
      w.stand.position.set(0, 0, 0);
      w.pivot.rotation.set(0, 0, 0);
    }
    w.holder.rotation.set(0, 0, 0);
    w.acc.forEach((m) => { m.visible = false; m.scale.set(1, 1, 1); });
    decalOpacity(w.logoTmp, 0);
    decalOpacity(w.logoFinal, 0);
    w.openState = 0;
  }

  function setOpen(v) {
    const w = world;
    w.openState = v;
    if (w.cs) {
      w.cs.top.rotation.x = HALF - 1.95 * v;
    } else if (w.lid) {
      const lid = w.lid, base = w.base;
      const up = w.neck ? lid.H + 5 : base.H * 0.75 + lid.H + 3;
      lid.g.position.set(0, w.lidClosedY + v * up, -v * base.W * (w.neck ? 0.45 : 0.25));
      lid.g.rotation.set(Math.PI - v * 0.4, 0, 0);
    } else if (w.sleeve) {
      w.base.g.position.set(0, w.trayY, v * w.base.Wo * 0.72);
    } else if (w.pivot) {
      w.pivot.rotation.z = Math.PI - v * 1.75;
    }
  }

  // ---------------------------------------------------------------- étapes
  function cutStep(row, title, text) {
    return {
      id: 'cut' + row[0].toUpperCase() + row.slice(1), title, text, dur: 8,
      view: () => {
        const info = world.rowInfo[row];
        const b = info.bb, bw = b[1] - b[0], bh = b[3] - b[2];
        return { target: V((b[0] + b[1]) / 2, 0, (b[2] + b[3]) / 2), r: Math.max(bw * 0.9, bh * 1.5, 22), theta: -0.1, phi: 0.6 };
      },
      apply(t) {
        const info = world.rowInfo[row];
        const on = t < 1;
        info.sheets.forEach((m) => { m.visible = on; });
        info.line.visible = on;
        info.bed.visible = on;
        info.trail.visible = false;
        const L = world.laser;
        L.head.visible = on && t > 0;
        L.gantry.visible = on && t > 0;
        let len = info.total;
        if (on) {
          const r = laserAt(info, t);
          L.head.position.copy(r.p);
          L.gantry.scale.x = info.w + 13;
          L.gantry.position.set(info.center.x, 11.5, r.p.z);
          const nDone = Math.min(info.nSeg, Math.floor(r.verts / 2));
          info.line.count = nDone;
          info.line.instanceMatrix.needsUpdate = true;
          // Segment en cours : trait rouge du début du segment jusqu'à la tête.
          const pk = info.path.find((q, j) => q.cut && q.vi / 2 === nDone + 1);
          if (pk && t > 0) {
            const j = info.path.indexOf(pk);
            const a = info.path[j - 1].p, b = r.p;
            const d = b.clone().sub(a);
            if (d.length() > 0.05) {
              info.trail.visible = true;
              info.trail.position.copy(a).add(b).multiplyScalar(0.5);
              info.trail.position.y += 0.02;
              info.trail.rotation.set(0, -Math.atan2(d.z, d.x), 0);
              info.trail.scale.set(d.length(), 1, 1);
            }
          }
          len = r.L;
        }
        for (const it of info.items) {
          const shown = !on || info.reveal.get(it) <= len + 1e-6;
          if (it.label) it.label.visible = shown && t > 0;
          it.pieces.forEach((p) => {
            if (p === world.foam && p.obj.parent !== scene) return;
            p.obj.visible = shown;
          });
        }
      },
    };
  }

  function makeSteps() {
    const w = world, st = [];
    const t = S.t, L = S.l, W = S.w, H = S.h;
    const mm = fmt(t * 10);
    const trays = w.trays;
    const foilBefore = S.finish !== 'none' && S.foilWhen === 'before';
    const foilAfter = S.finish !== 'none' && S.foilWhen !== 'before';
    const foilName = { goldFoil: 'الذهبية', silverFoil: 'الفضية', whitePrint: 'البيضاء (سيريغرافي)' }[S.finish] || '';
    const asmView = () => ({ target: w.asmCenter.clone(), r: w.asmSize * 1.02 + 10, theta: -0.55, phi: 0.92 });
    const prodView = (r = 2.6) => ({ target: w.productCenter.clone(), r: w.productSize * r + 12, theta: -0.7, phi: 1.0 });
    const pieceList = (row) => {
      const counts = {};
      for (const p of w.pieces) {
        if (p.row !== row || !p.label) continue;
        const k = p.label + ' ' + fmt(p.w) + '×' + fmt(p.h);
        counts[k] = (counts[k] || 0) + 1;
      }
      return Object.entries(counts).map(([k, n]) => '• ' + k + ' سم' + (n > 1 ? ' × ' + n : '')).join('\n');
    };
    const count = (r) => (S.counts && S.counts[r] != null ? S.counts[r] : (w.rowInfo[r] ? w.rowInfo[r].count : 0));
    const qty = S.qty || 1;

    st.push({
      id: 'raw', title: 'تحضير المواد الخام', dur: 4,
      text: () => {
        const lines = ['للطلبية كاملة (' + qty + ' علبة) تحتاج:'];
        for (const r of ROWS) if (w.rowInfo[r]) lines.push('• ' + ROW_AR[r] + ': ' + count(r) + ' ورقة ' + fmt(S.sheets[r === 'lining' ? 'cover' : r][0]) + '×' + fmt(S.sheets[r === 'lining' ? 'cover' : r][1]) + ' سم');
        lines.push('هنا نتابع علبة واحدة من البداية إلى النهاية.');
        return lines.join('\n');
      },
      view: () => {
        const rs = Object.values(w.rowInfo);
        const z0 = rs[0].z, z1 = rs[rs.length - 1].z;
        const wmax = Math.max(...rs.map((r) => r.w));
        return { target: V(rs[0].center.x, 0, (z0 + z1) / 2), r: Math.max(wmax, Math.abs(z0 - z1) + 60) * 1.05, theta: -0.2, phi: 0.75 };
      },
      apply(tt) { w.sheets.forEach((m) => { m.visible = true; m.position.y = m.geometry.parameters.height / 2 + (1 - es(tt, 0, 0.6)) * 6; }); },
    });

    st.push(cutStep('board', 'قص الكرتون بالليزر',
      () => 'ضع ورقة الكرتون الرمادي (' + mm + ' مم) على طاولة الليزر وأرسل ملف DXF.\nالقطع لعلبة واحدة:\n' + pieceList('board')));
    st.push(cutStep('cover', 'قص ورق التغليف بالليزر',
      () => 'باترون التغليف قطعة واحدة لكل جزء، بحواف ثني ' + fmt(TURN) + ' سم وزوايا مقصوصة.' + (w.cs ? '\nالغلاف الخارجي: قطعة واحدة تغطي القاعدة والظهر والغطاء واللسان.' : '')));
    if (w.rowInfo.lining) st.push(cutStep('lining', 'قص البطانة', () => 'قطع البطانة أصغر بـ 2 مم من الداخل لتدخل بسهولة.\n' + pieceList('lining')));
    if (w.rowInfo.foam) st.push(cutStep('foam', 'قص الإسفنج بالليزر', () => 'الإسفنج ' + fmt(S.foamThk) + ' سم، والليزر يقص المحيط والخانات.'));

    const pressStep = (id, title, text, getDecal) => ({
      id, title, text, dur: 5,
      view: () => {
        const p = getDecal().m.getWorldPosition(V(0, 0, 0));
        return { target: p, r: w.productSize * 2.2 + 25, theta: -0.6, phi: 0.95 };
      },
      apply(tt) {
        const d = getDecal();
        const p = d.m.getWorldPosition(V(0, 0, 0));
        const P = w.press;
        P.g.visible = tt < 1;
        P.g.position.set(p.x, 0, p.z);
        const ps = clamp(w.productSize * 0.5, 4, 14);
        P.plate.scale.set(ps / 9, 1, ps / 9);
        const down = es(tt, 0.12, 0.42) - es(tt, 0.6, 0.88);
        P.head.position.y = lerp(p.y + 12, p.y + 0.05, down);
        decalOpacity(d, es(tt, 0.42, 0.55));
      },
    });
    if (foilBefore && w.logoTmp) {
      st.push(pressStep('foilBefore', 'الطباعة ' + foilName + ' على الورق',
        () => 'الطباعة على الوجه الخارجي للورقة قبل التغليف: ضع الورقة تحت الآلة، والقالب الساخن ينزل على مكان الشعار.', () => w.logoTmp));
    }

    st.push({
      id: 'base', title: 'وضع القاعدة', dur: 4, view: asmView,
      text: () => trays.map((tr) => '• ' + (tr.title ? tr.title + ': ' : '') + 'قاعدة ' + fmt(tr.L) + '×' + fmt(tr.W) + ' سم').join('\n') + '\nضع القاعدة على طاولة التجميع.',
      apply(tt) {
        trays.forEach((tr, i) => {
          const a = es(tt, i * 0.12, 0.75 + i * 0.12);
          tr.boards[0].obj.visible = true;
          setPose(tr.boards[0], a, 14);
          tag(tr.boards[0], a > 0.02 && tt < 1);
        });
      },
    });
    st.push({
      id: 'walls', title: 'تركيب الجدران', dur: 7, view: asmView,
      text: () => 'ضع خط غراء على حافة القاعدة ثم أوقف الجدار عليها:\n' + trays.map((tr) => '• ' + (tr.title ? tr.title + ': ' : '') + 'جداران طويلان ' + fmt(tr.Lo) + '×' + fmt(tr.Ho) + ' وجداران قصيران ' + fmt(tr.W) + '×' + fmt(tr.Ho) + ' سم').join('\n') + '\nالجدران الطويلة تغطي حافة الجدران القصيرة.',
      apply(tt) {
        trays.forEach((tr) => {
          for (let k = 0; k < 4; k++) {
            const a0 = k * 0.22;
            tr.glueLines[k].visible = tt >= a0;
            const p = tr.boards[k + 1];
            p.obj.visible = true;
            const a = es(tt, a0 + 0.04, a0 + 0.3);
            setPose(p, a, 12);
            tag(p, a > 0.02 && tt < a0 + 0.42 && tt < 1);
          }
        });
      },
    });
    const cm = S.cornerMethod || 'tape';
    st.push({
      id: 'corners', dur: 5, view: asmView,
      title: cm === 'tape' ? 'تثبيت الزوايا بالشريط اللاصق' : cm === 'glue' ? 'تثبيت الزوايا بالغراء' : 'تثبيت الزوايا بالآلة',
      text: () => (cm === 'tape' ? 'ألصق شريطاً على كل زاوية من الخارج، نصفه على كل جدار، من الأسفل إلى الأعلى.'
        : cm === 'glue' ? 'ضع خيط غراء في كل زاوية من الداخل واضغط الجدارين معاً حتى يجف.'
          : 'أدخل الهيكل تحت الآلة: الرؤوس تنزل على الزوايا الأربع وتثبتها في نفس الوقت.'),
      apply(tt) {
        trays.forEach((tr) => {
          if (cm === 'tape') {
            tr.tapes.forEach((g, k) => { const a = es(tt, k * 0.2, k * 0.2 + 0.28); g.visible = a > 0; g.scale.y = Math.max(a, 0.01); });
          } else if (cm === 'glue') {
            tr.beads.forEach((b, k) => { const a = es(tt, k * 0.2, k * 0.2 + 0.25); b.visible = a > 0; b.scale.y = Math.max(a, 0.01); });
          } else if (tr.machine) {
            tr.machine.g.visible = tt < 1;
            const down = es(tt, 0.05, 0.35) - es(tt, 0.65, 0.95);
            tr.machine.head.position.y = lerp(tr.Ho + 16, tr.Ho + 2.6, down);
            const a = es(tt, 0.35, 0.55);
            tr.tapes.forEach((g) => { g.visible = a > 0; g.scale.y = Math.max(a, 0.01); });
          }
        });
      },
    });

    if (w.cs) {
      const cs = w.cs;
      const caseView = () => {
        const c = cs.paperCenter.clone();
        return { target: c, r: cs.len * 1.2 + 20, theta: -0.9, phi: 0.85 };
      };
      st.push({
        id: 'caseBuild', title: 'تجهيز الغلاف الخارجي', dur: 7, view: caseView,
        text: () => 'ضع الغراء على ورق الغلاف، ثم ألصق عليه 4 ألواح بمسافة ' + fmt(cs.g * 10) + ' مم بينها (مكان الثني):\n'
          + '• قاعدة ' + fmt(cs.Lc) + '×' + fmt(cs.Wc) + ' • ظهر ' + fmt(cs.Lc) + '×' + fmt(cs.Hc) + ' • غطاء ' + fmt(cs.Lc) + '×' + fmt(cs.Wc) + ' • لسان ' + fmt(cs.Lc) + '×' + fmt(cs.Hc) + ' سم'
          + (S.magnets > 0 ? '\nضع المغناطيس في مكانه داخل اللسان.' : ''),
        apply(tt) {
          const a = es(tt, 0, 0.32);
          cs.parts.forEach((p) => { p.obj.visible = true; setPose(p, a, 10); });
          M.glueCase.opacity = 0.6 * es(tt, 0.33, 0.45);
          if (foilBefore && tt > 0.32) { decalOpacity(w.logoTmp, 0); decalOpacity(w.logoFinal, 1); }
          w.pieces.filter((p) => cs.boards.includes(p)).forEach((p, k) => {
            p.obj.visible = true;
            const a = es(tt, 0.45 + k * 0.1, 0.62 + k * 0.1);
            setPose(p, a, 12);
            tag(p, a > 0.02 && tt < 0.62 + k * 0.1 + 0.08);
          });
          if (cs.magnet) { const m = es(tt, 0.9, 1); cs.magnet.visible = m > 0; cs.magnet.scale.setScalar(Math.max(m, 0.01)); }
        },
      });
    }

    st.push({
      id: 'glue', title: 'وضع الغراء على ورق التغليف', dur: 5, view: asmView,
      text: () => 'ارفع الهيكل، ثم ضع الباترون والوجه الداخلي للأعلى، ومرّر الغراء على كل الورقة بالتساوي.',
      apply(tt) {
        trays.forEach((tr) => {
          tr.st.position.y = 14 * es(tt, 0, 0.2);
          tr.cross.wg.visible = true;
          setPose(tr.cross.part, es(tt, 0.1, 0.5), 12);
        });
        M.glueCross.opacity = 0.65 * es(tt, 0.55, 0.8);
        if (foilBefore && !w.cs && tt > 0.5) { decalOpacity(w.logoTmp, 0); decalOpacity(w.logoFinal, 1); }
      },
    });
    st.push({
      id: 'place', title: 'وضع الهيكل وسط الباترون', dur: 4, view: asmView,
      text: () => 'ضع الهيكل بالضبط وسط الباترون واضغطه جيداً ليلتصق القاع.',
      apply(tt) { trays.forEach((tr) => { tr.st.position.y = 14 * (1 - es(tt, 0, 0.85)); }); },
    });
    st.push({
      id: 'fold', title: 'ثني الورق على الجدران', dur: 7, view: asmView,
      text: () => 'ارفع الجانبين الطويلين أولاً على الجدران، ثم اطوِ الأجنحة الصغيرة (' + fmt(TAB) + ' سم) على الزوايا، ثم ارفع الجانبين القصيرين فوقها.',
      apply(tt) { trays.forEach((tr) => foldCross(tr.cross, es(tt, 0, 0.35), es(tt, 0.38, 0.55), es(tt, 0.58, 0.92), 0, 0)); },
    });
    st.push({
      id: 'turn', title: 'ثني الحواف للداخل', dur: 6, view: () => Object.assign(asmView(), { phi: 0.62 }),
      text: () => 'اطوِ حافة ' + fmt(TURN) + ' سم فوق رأس الجدار ثم أدخلها والصقها على الوجه الداخلي.',
      apply(tt) {
        trays.forEach((tr) => foldCross(tr.cross, 1, 1, 1, es(tt, 0, 0.5), es(tt, 0.45, 0.95)));
        if (tt >= 1) M.glueCross.opacity = 0;
      },
    });

    if (w.cs) {
      const cs = w.cs;
      st.push({
        id: 'caseWrap', title: 'ثني حواف الغلاف الخارجي', dur: 5,
        view: () => ({ target: cs.paperCenter.clone(), r: cs.len * 1.2 + 20, theta: -0.9, phi: 0.85 }),
        text: () => 'اطوِ الحواف الجانبية على الألواح، ثم الطرفين. لا تضع غراء في مكان الثني بين الألواح.',
        apply(tt) {
          cs.strips.forEach((s) => {
            const f = s.end ? es(tt, 0.55, 1) : es(tt, 0, 0.55);
            s.ch.pivots[0].rotation.x = -HALF * seg(f, 0, 0.5);
            s.ch.pivots[1].rotation.x = -HALF * seg(f, 0.5, 1);
          });
          if (tt >= 1) M.glueCase.opacity = 0;
        },
      });
    }

    if (S.lining) {
      st.push({
        id: 'lining', title: 'لصق البطانة الداخلية', dur: 6, view: () => Object.assign(asmView(), { phi: 0.6 }),
        text: () => 'ألصق بطانة القاع أولاً، ثم بطانة الجدران الأربعة.',
        apply(tt) {
          trays.forEach((tr) => {
            const n = tr.linings.length;
            tr.linings.forEach((p, k) => {
              p.obj.visible = true;
              const a = es(tt, (k / n) * 0.8, (k / n) * 0.8 + 0.28);
              setPose(p, a, 10);
              tag(p, trays.length === 1 && a > 0.02 && a < 1);
            });
          });
          if (w.cs) {
            w.cs.linings.forEach((p, k) => {
              p.obj.visible = true;
              const a = es(tt, 0.75 + k * 0.1, 0.9 + k * 0.1);
              setPose(p, a, 10);
            });
          }
        },
      });
    }

    // ---- assemblage final selon le modèle
    if (w.cs) {
      const cs = w.cs, tr = trays[0];
      const target = V(0, t + PT, 0);
      st.push({
        id: 'join', title: 'لصق القاعدة داخل الغلاف وغلق العلبة', dur: 7, view: () => prodView(2.8),
        text: () => 'ضع الغراء تحت القاعدة وألصقها على قاعدة الغلاف، ثم ارفع الظهر، واطوِ الغطاء فوقها، وأنزل اللسان المغناطيسي على الواجهة.',
        apply(tt) {
          const a = es(tt, 0, 0.45);
          tr.g.position.lerpVectors(tr.g0, target, a);
          tr.g.position.y += Math.sin(Math.PI * a) * 14;
          cs.spine.rotation.x = HALF * es(tt, 0.48, 0.66);
          cs.top.rotation.x = HALF * es(tt, 0.64, 0.82);
          cs.flap.rotation.x = HALF * es(tt, 0.8, 1);
        },
      });
      if (foilAfter && w.logoFinal) st.push(pressStep('foilAfter', 'الطباعة ' + foilName + ' على العلبة', () => 'العلبة مغلفة: ضعها تحت الآلة والغطاء للأعلى، والقالب الساخن يطبع الشعار.', () => w.logoFinal));
    } else if (w.sleeve) {
      const sl = w.sleeve, base = trays[0], out = base.Wo * 1.35;
      if (w.acc.length) {
        st.push({
          id: 'acc', title: 'تركيب شريط السحب', dur: 4, view: () => ({ target: V(0, base.Ho / 2, 0), r: w.productSize * 2.4 + 12, theta: -0.35, phi: 1.05 }),
          text: () => 'مرّر الشريط في شق صغير وسط واجهة الدرج والصق طرفيه من الداخل، قبل لصق بطانة الواجهة.',
          apply(tt) { const a = es(tt, 0.1, 0.7); w.acc.forEach((m) => { m.visible = a > 0; m.scale.setScalar(Math.max(a, 0.01)); }); },
        });
      }
      st.push({
        id: 'join', title: 'إدخال الدرج في الغلاف', dur: 7, view: () => Object.assign(prodView(3), { theta: -0.6 }),
        text: () => 'ضع الغلاف على جنبه الطويل بحيث تكون فتحته للأمام، ثم أدخل الدرج. يجب أن ينزلق بنعومة: الفراغ ' + fmt((sl.L - base.Lo) * 10) + ' مم في العرض.',
        apply(tt) {
          const a = es(tt, 0, 0.5), b = es(tt, 0.5, 0.95);
          sl.g.position.lerpVectors(sl.g0, w.sleevePos, a);
          sl.g.position.y += Math.sin(Math.PI * a) * (sl.Ho * 0.8 + 6);
          sl.g.rotation.x = HALF * a;
          base.g.position.set(0, w.trayY * es(tt, 0, 0.3), lerp(out * es(tt, 0, 0.3), 0, b));
        },
      });
      if (foilAfter && w.logoFinal) st.push(pressStep('foilAfter', 'الطباعة ' + foilName + ' على الغلاف', () => 'أبقِ الدرج داخل الغلاف ليسنده، ثم اطبع الشعار على الوجه العلوي.', () => w.logoFinal));
    } else if (w.neck) {
      const neck = w.neck, lid = w.lid;
      st.push({
        id: 'join', title: 'لصق الرقبة داخل القاعدة', dur: 6, view: () => prodView(3),
        text: () => 'ضع الغراء على قاع القاعدة وجوانبها من الداخل، ثم أنزل الرقبة حتى القاع. يجب أن تبرز ' + fmt((neck.H + S.t - w.base.H) * 10) + ' مم فوق الحافة.',
        apply(tt) {
          const up = w.base.Ho + neck.Ho + 5;
          const a1 = es(tt, 0, 0.3), a2 = es(tt, 0.3, 0.65), a3 = es(tt, 0.65, 1);
          neck.g.position.set(lerp(neck.g0.x, 0, a2), lerp(up * a1, w.neckY, a3), 0);
        },
      });
      st.push({
        id: 'lidOn', title: 'قلب الغطاء وإنزاله على الرقبة', dur: 6, view: () => prodView(3),
        text: () => 'اقلب الغطاء (' + fmt(lid.Lo) + '×' + fmt(lid.Wo) + ' سم) وأنزله على الرقبة بدون غراء. حافته تلتقي مع حافة القاعدة تماماً.',
        apply(tt) {
          const up = w.lidClosedY + lid.H + 8;
          const a1 = es(tt, 0, 0.3), a2 = es(tt, 0.3, 0.75), a3 = es(tt, 0.75, 1);
          lid.g.position.set(lerp(lid.g0.x, 0, a2), lerp(lerp(0, up, a1), w.lidClosedY, a3), 0);
          lid.g.rotation.set(Math.PI * es(tt, 0.15, 0.6), 0, 0);
        },
      });
      if (foilAfter && w.logoFinal) st.push(pressStep('foilAfter', 'الطباعة ' + foilName + ' على الغطاء', () => 'ضع العلبة تحت الآلة، والقالب الساخن يطبع الشعار على الغطاء.', () => w.logoFinal));
    } else if (w.lid) {
      if (w.acc.length) {
        st.push({
          id: 'acc', title: 'تركيب الأقفال', dur: 4, view: () => prodView(3),
          text: () => 'ثبّت ' + w.acc.length + ' أقفال على جوانب القاعدة.',
          apply(tt) { w.acc.forEach((m, k) => { const a = es(tt, k * 0.2, k * 0.2 + 0.3); m.visible = a > 0; m.scale.setScalar(Math.max(a, 0.01)); }); },
        });
      }
      const lid = w.lid;
      st.push({
        id: 'lidOn', title: 'قلب الغطاء ووضعه على القاعدة', dur: 6, view: () => prodView(3),
        text: () => 'اقلب الغطاء (' + fmt(lid.Lo) + '×' + fmt(lid.Wo) + ' سم، ارتفاع ' + fmt(lid.H) + ' سم) وأدخله فوق القاعدة.',
        apply(tt) {
          const up = w.lidClosedY + lid.H + S.h + 6;
          const a1 = es(tt, 0, 0.3), a2 = es(tt, 0.3, 0.75), a3 = es(tt, 0.75, 1);
          const p = lid.g0.clone();
          p.y = lerp(0, up, a1);
          p.x = lerp(lid.g0.x, 0, a2);
          p.y = lerp(p.y, w.lidClosedY, a3);
          lid.g.position.copy(p);
          lid.g.rotation.set(Math.PI * es(tt, 0.15, 0.6), 0, 0);
        },
      });
      if (foilAfter && w.logoFinal) st.push(pressStep('foilAfter', 'الطباعة ' + foilName + ' على الغطاء', () => 'ضع العلبة تحت الآلة، والقالب الساخن يطبع الشعار على الغطاء.', () => w.logoFinal));
    } else {
      const sc = w.sc;
      st.push({
        id: 'join', title: 'جمع النصفين وغلق الحقيبة', dur: 6, view: () => ({ target: V(0, sc.Ho, 0), r: w.productSize * 3 + 20, theta: -0.5, phi: 0.95 }),
        text: () => 'قرّب النصفين جنباً إلى جنب، ثم اقلب النصف الأمامي فوق الخلفي.',
        apply(tt) {
          const a = es(tt, 0, 0.35);
          w.back.g.position.x = lerp(-(sc.Lo / 2 + sc.spread), -(sc.Lo / 2 + PT), a);
          w.front.g.position.x = lerp(sc.Lo / 2 + sc.spread, sc.Lo / 2 + PT, a);
          w.pivot.rotation.z = Math.PI * es(tt, 0.4, 1);
        },
      });
      if (foilAfter && w.logoFinal) st.push(pressStep('foilAfter', 'الطباعة ' + foilName + ' على الحقيبة', () => 'الحقيبة مغلقة وممددة: القالب الساخن يطبع الشعار على الوجه الأمامي.', () => w.logoFinal));
      st.push({
        id: 'stand', title: 'إيقاف الحقيبة وتركيب الإكسسوارات', dur: 7, view: () => prodView(2.6),
        text: () => {
          const a = [];
          if (S.hinges) a.push(S.hinges + ' مفصلات على الجانب');
          if (S.clasps) a.push(S.clasps + ' أقفال');
          if (S.wheels) a.push(S.wheels + ' عجلات في الأسفل');
          if (S.handles) a.push('مقبض في الأعلى');
          return 'أوقف الحقيبة، ثم ثبّت: ' + (a.length ? a.join('، ') : 'لا توجد إكسسوارات') + '.';
        },
        apply(tt) {
          const a = es(tt, 0, 0.45);
          w.stand.rotation.x = HALF * a;
          w.stand.position.set(sc.Lo / 2 * a, (sc.Wo / 2 + 2.6) * a + Math.sin(Math.PI * a) * sc.Ho * 0.8, -sc.Ho * a);
          const n = w.acc.length;
          w.acc.forEach((m, k) => { const b = es(tt, 0.5 + (k / Math.max(n, 1)) * 0.4, 0.6 + (k / Math.max(n, 1)) * 0.4); m.visible = b > 0; m.scale.setScalar(Math.max(b, 0.01)); });
        },
      });
    }

    if (w.foam) {
      const f = w.foam;
      st.push({
        id: 'foamIn', title: 'وضع الإسفنج', dur: 5, view: () => prodView(2.6),
        text: () => 'افتح العلبة وأدخل الإسفنج المقصوص في القاع.',
        apply(tt) {
          setOpen(es(tt, 0, 0.25));
          const a = es(tt, 0.25, 0.8);
          const host = f.host.st;
          if (tt >= 1) {
            host.add(f.obj);
            f.obj.position.copy(f.hostPos);
            f.obj.quaternion.identity();
            f.obj.visible = true;
            return;
          }
          if (f.obj.parent !== scene) scene.add(f.obj);
          host.updateWorldMatrix(true, false);
          const tp = host.localToWorld(f.hostPos.clone());
          const tq = host.getWorldQuaternion(new T.Quaternion());
          f.obj.visible = true;
          f.obj.position.lerpVectors(f.sheetWorld, tp, a);
          f.obj.position.y += Math.sin(Math.PI * a) * 14;
          f.obj.quaternion.slerpQuaternions(f.sheetWorldQuat, tq, a);
        },
      });
    }

    st.push({
      id: 'qc', title: 'المراقبة', dur: 6, view: () => prodView(2.5),
      text: () => 'تحقق: الزوايا مغطاة، الورق ملتصق بدون فقاعات، الغطاء يُغلق جيداً' + (S.finish !== 'none' ? '، والشعار واضح.' : '.'),
      apply(tt) {
        setOpen(w.foam ? 1 - es(tt, 0, 0.2) : 0);
        w.holder.rotation.y = Math.PI * 2 * es(tt, 0.2, 1);
      },
    });
    st.push({
      id: 'final', title: 'العلبة النهائية', dur: 6, view: () => prodView(1.9), final: true,
      text: () => 'العلبة جاهزة: ' + fmt(L) + '×' + fmt(W) + '×' + fmt(H) + ' سم من الداخل. الطلبية: ' + qty + ' علبة.',
      apply(tt) {
        w.holder.rotation.y = 0;
        setOpen(mode === 'final' ? openV : es(tt, 0.05, 0.4) * (1 - es(tt, 0.6, 0.95)));
      },
    });
    return st;
  }

  // ---------------------------------------------------------------- construction
  function build() {
    newScene();
    M = makeMaterials();
    world = { trays: [], pieces: [], items: [], sheets: [], acc: [], openState: 0 };
    world.logo = makeLogo();
    if (S.model === 'lidBase') buildLidBase();
    else if (S.model === 'drawer') buildDrawer();
    else if (S.model === 'shoulder') buildShoulder();
    else if (S.model === 'suitcase') buildSuitcase();
    else buildMagnetic();
    layoutSheets();
    buildLaser();
    addMat();
    world.steps = makeSteps();
    buildDots();
  }

  function goTo(i, t) {
    const steps = world.steps;
    i = clamp(i, 0, steps.length - 1);
    reset();
    for (let j = 0; j < i; j++) steps[j].apply(1);
    hideTransient();
    steps[i].apply(t);
    stepIdx = i;
    stepT = t;
    const v = steps[i].view();
    camG.target.copy(v.target);
    camG.r = v.r;
    camG.theta = v.theta;
    camG.phi = v.phi;
    userCam = false;
    updateUI(true);
  }

  function advance(dt) {
    const steps = world.steps;
    const s = steps[stepIdx];
    stepT += dt / s.dur;
    if (stepT >= 1) {
      if (s.final) {
        stepT = stepT % 1;
        s.apply(stepT);
      } else {
        s.apply(1);
        stepIdx++;
        stepT = 0;
        const n = steps[stepIdx];
        hideTransient();
        n.apply(0);
        const v = n.view();
        camG.target.copy(v.target);
        camG.r = v.r;
        camG.theta = v.theta;
        camG.phi = v.phi;
        userCam = false;
        updateUI(true);
        return;
      }
    } else {
      s.apply(stepT);
    }
    updateUI(false);
  }

  // ---------------------------------------------------------------- caméra
  function updateCamera(dt) {
    const k = 1 - Math.exp(-dt * 3.2);
    if (!userCam) {
      camS.theta = lerp(camS.theta, camG.theta, k);
      camS.phi = lerp(camS.phi, camG.phi, k);
      camS.r = lerp(camS.r, camG.r, k);
      camS.target.lerp(camG.target, k);
    }
    const sp = Math.sin(camS.phi);
    const w = window.innerWidth || 1, h = window.innerHeight || 1;
    const ui = mode === 'sim' ? document.getElementById('ui').offsetHeight : 0;
    const visH = Math.max(h - ui, h * 0.4);
    let r = camS.r * Math.max(1, 0.9 / camera.aspect) * (h / visH);
    if (ui) camera.setViewOffset(w, h, 0, ui / 2, w, h); else camera.clearViewOffset();
    camera.position.set(
      camS.target.x + r * sp * Math.sin(camS.theta),
      camS.target.y + r * Math.cos(camS.phi),
      camS.target.z + r * sp * Math.cos(camS.theta));
    camera.lookAt(camS.target);
    camera.near = Math.max(0.2, r / 200);
    camera.far = r * 40 + 500;
    camera.updateProjectionMatrix();
    const ext = Math.max(r * 0.6, 20);
    sun.target.position.copy(camS.target);
    sun.position.set(camS.target.x + ext * 0.5, camS.target.y + ext * 1.4, camS.target.z + ext * 0.8);
    const sc = sun.shadow.camera;
    sc.left = -ext; sc.right = ext; sc.top = ext; sc.bottom = -ext;
    sc.near = 0.5; sc.far = ext * 4;
    sc.updateProjectionMatrix();
  }

  /** Distance minimale : la caméra ne doit jamais entrer dans la boîte. */
  function minR() {
    if (!world) return 10;
    const st = mode === 'sim' && world.steps ? world.steps[stepIdx].id : 'final';
    return /^(raw|cut)/.test(st) ? 14 : world.productSize * (mode === 'sim' ? 0.85 : 1.05);
  }

  function setupControls(el) {
    const pts = new Map();
    let pinch0 = 0, r0 = 0;
    el.addEventListener('pointerdown', (e) => {
      el.setPointerCapture(e.pointerId);
      pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
      if (pts.size === 2) {
        const [a, b] = [...pts.values()];
        pinch0 = Math.hypot(a.x - b.x, a.y - b.y);
        r0 = camS.r;
      }
    });
    el.addEventListener('pointermove', (e) => {
      const p = pts.get(e.pointerId);
      if (!p) return;
      const dx = e.clientX - p.x, dy = e.clientY - p.y;
      p.x = e.clientX;
      p.y = e.clientY;
      userCam = true;
      if (pts.size === 1) {
        camS.theta -= dx * 0.008;
        camS.phi = clamp(camS.phi - dy * 0.006, 0.12, 1.5);
      } else if (pts.size === 2 && pinch0 > 0) {
        const [a, b] = [...pts.values()];
        const d = Math.hypot(a.x - b.x, a.y - b.y);
        camS.r = clamp(r0 * pinch0 / Math.max(d, 1), minR(), 1500);
      }
    });
    const up = (e) => { pts.delete(e.pointerId); if (pts.size < 2) pinch0 = 0; };
    el.addEventListener('pointerup', up);
    el.addEventListener('pointercancel', up);
    el.addEventListener('wheel', (e) => { userCam = true; camS.r = clamp(camS.r * (1 + e.deltaY * 0.001), minR(), 1500); e.preventDefault(); }, { passive: false });
    el.addEventListener('dblclick', () => { userCam = false; });
  }

  // ---------------------------------------------------------------- interface
  function buildDots() {
    const box = document.getElementById('dots');
    box.innerHTML = '';
    world.steps.forEach((s, i) => {
      const d = document.createElement('span');
      d.title = s.title;
      d.addEventListener('click', () => goTo(i, 0));
      box.appendChild(d);
    });
  }

  let lastText = -1;
  function updateUI(full) {
    if (mode !== 'sim' || !world) return;
    const s = world.steps[stepIdx];
    document.getElementById('barIn').style.width = Math.round(stepT * 100) + '%';
    document.getElementById('bPlay').className = playing ? 'main on' : 'main';
    if (full || lastText !== stepIdx) {
      lastText = stepIdx;
      document.getElementById('stepNum').textContent = (stepIdx + 1) + ' / ' + world.steps.length;
      document.getElementById('stepTitle').textContent = s.title;
      document.getElementById('stepText').textContent = typeof s.text === 'function' ? s.text() : s.text;
      const dots = document.getElementById('dots').children;
      for (let i = 0; i < dots.length; i++) dots[i].className = i < stepIdx ? 'done' : i === stepIdx ? 'cur' : '';
    }
  }

  function bindUI() {
    const on = (id, f) => document.getElementById(id).addEventListener('click', f);
    on('bPlay', () => { playing = !playing; updateUI(false); });
    on('bPrev', () => goTo(stepT > 0.15 ? stepIdx : stepIdx - 1, 0));
    on('bNext', () => goTo(stepIdx + 1, 0));
    on('bReplay', () => { goTo(0, 0); playing = true; });
    on('bSpeed', (e) => {
      speed = speed === 1 ? 2 : speed === 2 ? 0.5 : 1;
      e.target.textContent = (speed === 0.5 ? '½' : speed) + '×';
    });
  }

  function loop(now) {
    requestAnimationFrame(loop);
    const dt = clamp((now - last) / 1000 || 0.016, 0, 0.05);
    last = now;
    if (!world) return;
    if (mode === 'sim' && playing) advance(dt * speed);
    if (world.laser && world.laser.head.visible) {
      const gl = world.laser.head.children[3];
      gl.scale.setScalar(0.75 + Math.random() * 0.6);
    }
    updateCamera(dt);
    renderer.render(scene, camera);
  }

  function parse(p) { return typeof p === 'string' ? JSON.parse(p) : p; }

  /** Recule la caméra quand la boîte s'ouvre pour que le couvercle reste visible. */
  function frameFinal() {
    const w = world, k = w.lid || w.cs ? 1 : w.pivot ? 0.8 : 0.35;
    camG.r = (w.productSize * 1.9 + 12) * (1 + 0.42 * openV * k);
    camG.target.copy(w.productCenter);
    if (w.lid || w.cs) camG.target.y += w.productSize * 0.28 * openV;
    if (w.pivot) camG.target.x += w.productSize * 0.25 * openV;
    if (w.sleeve) camG.target.z += w.base.Wo * 0.3 * openV;
  }

  function showFinal() {
    goTo(world.steps.length - 1, 0);
    const v = world.steps[world.steps.length - 1].view();
    frameFinal();
    if (!userCam) {
      camS.target.copy(camG.target);
      camS.r = camG.r;
    }
  }

  window.app = {
    init(payload, m, start) {
      S = parse(payload);
      mode = m || 'final';
      build();
      document.getElementById('ui').style.display = mode === 'sim' ? 'block' : 'none';
      if (mode === 'sim') {
        const ids = String(start || '').split(',');
        let idx = 0;
        for (const id of ids) {
          const k = world.steps.findIndex((s) => s.id === id);
          if (k >= 0) { idx = k; break; }
        }
        goTo(idx, 0);
        const v = world.steps[idx].view();
        camS.target.copy(v.target);
        camS.r = v.r;
        camS.theta = v.theta;
        camS.phi = v.phi;
        playing = true;
        updateUI(true);
      } else {
        showFinal();
      }
      return world.steps.length;
    },
    setSpec(payload) {
      S = parse(payload);
      const keepCam = userCam;
      build();
      if (mode === 'final') {
        showFinal();
        userCam = keepCam;
      } else goTo(Math.min(stepIdx, world.steps.length - 1), 0);
    },
    setOpen(v) {
      openV = clamp(Number(v) || 0);
      if (!world || mode !== 'final') return;
      setOpen(openV);
      frameFinal();
    },
    goTo(i, t) { goTo(i, t || 0); },
    _w() { return world; },
    steps() { return world ? world.steps.map((s) => s.id + ':' + s.title) : []; },
    snapshot() {
      renderer.render(scene, camera);
      return renderer.domElement.toDataURL('image/png');
    },
  };

  initRenderer();
  bindUI();
  if (window.Bridge && window.Bridge.postMessage) window.Bridge.postMessage('ready');
})();
