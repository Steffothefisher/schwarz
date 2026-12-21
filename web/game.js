/**
 * BLACKLIGHT NOIR 3D v2 — Third-Person Shooter (Prototype × Max Payne)
 * Articulated 3D character rigs & procedural animations, full enemy environment
 * collision + LOS + separation, Matrix Lobby, bullet trails, wall debris,
 * headshots (2.5x), ammo/reload, combo style rating, muzzle flashes & live radar.
 */

import * as THREE from 'three';

const GAME_SPEED = 0.8;

const rootEl = document.getElementById('threeRoot');
const crosshairEl = document.getElementById('crosshair');
const btVignetteEl = document.getElementById('btVignette');
const hitVignetteEl = document.getElementById('hitVignette');
const bannerEl = document.getElementById('actionBanner');
const overlayEl = document.getElementById('gameOverlay');
const pauseMenuEl = document.getElementById('pauseMenu');
const comboBoxEl = document.getElementById('comboBox');
const comboRankEl = document.getElementById('comboRank');
const comboCountEl = document.getElementById('comboCount');
const radarCanvas = document.getElementById('radarCanvas');
const radarCtx = radarCanvas.getContext('2d');

// ─── PROCEDURAL WEB AUDIO ─────────────────────────────────────────────────
const audioCtx = new (window.AudioContext || window.webkitAudioContext)();
function playTone(freq, type, dur, vol = 0.12, slide = 0.45) {
  if (audioCtx.state === 'suspended') audioCtx.resume();
  const o = audioCtx.createOscillator();
  const g = audioCtx.createGain();
  o.type = type;
  o.frequency.setValueAtTime(freq, audioCtx.currentTime);
  o.frequency.exponentialRampToValueAtTime(Math.max(30, freq * slide), audioCtx.currentTime + dur);
  g.gain.setValueAtTime(vol, audioCtx.currentTime);
  g.gain.exponentialRampToValueAtTime(0.001, audioCtx.currentTime + dur);
  o.connect(g);
  g.connect(audioCtx.destination);
  o.start();
  o.stop(audioCtx.currentTime + dur);
}

const sfx = {
  shoot: (bt) => playTone(bt ? 210 : 500, 'sawtooth', bt ? 0.17 : 0.08, 0.11, 0.22),
  reload: () => playTone(320, 'square', 0.12, 0.08, 1.4),
  jump: () => playTone(230, 'sine', 0.12, 0.1, 1.8),
  doubleJump: () => playTone(380, 'triangle', 0.15, 0.13, 1.9),
  wallKick: () => playTone(310, 'square', 0.11, 0.09, 1.7),
  claw: () => playTone(185, 'sawtooth', 0.14, 0.15, 0.35),
  slam: () => playTone(90, 'triangle', 0.35, 0.24, 0.3),
  consume: () => playTone(150, 'sine', 0.26, 0.17, 2.2),
  devastator: () => playTone(105, 'sawtooth', 0.55, 0.26, 0.2),
  heal: () => playTone(520, 'sine', 0.2, 0.13, 1.5),
  hit: () => playTone(135, 'square', 0.09, 0.11, 0.4),
  rocket: () => playTone(140, 'sawtooth', 0.28, 0.18, 0.35),
  explosion: () => {
    playTone(85, 'sawtooth', 0.48, 0.28, 0.18);
    setTimeout(() => playTone(55, 'triangle', 0.42, 0.24, 0.25), 40);
  },
  headshot: () => {
    playTone(980, 'triangle', 0.09, 0.18, 1.35);
    setTimeout(() => playTone(1440, 'sine', 0.12, 0.14, 0.85), 40);
  }
};

// ─── THREE.JS SCENE SETUP (MATRIX LOBBY) ─────────────────────────────────
const scene = new THREE.Scene();
scene.background = new THREE.Color(0x060b09);
scene.fog = new THREE.FogExp2(0x07100c, 0.011);

const camera = new THREE.PerspectiveCamera(68, rootEl.clientWidth / Math.max(1, rootEl.clientHeight), 0.1, 220);
const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setSize(rootEl.clientWidth, Math.max(1, rootEl.clientHeight));
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.shadowMap.enabled = true;
rootEl.appendChild(renderer.domElement);

window.addEventListener('resize', () => {
  const w = rootEl.clientWidth;
  const h = Math.max(1, rootEl.clientHeight);
  camera.aspect = w / h;
  camera.updateProjectionMatrix();
  renderer.setSize(w, h);
});

// Procedural Textures
function createLobbyFloorTexture() {
  const c = document.createElement('canvas');
  c.width = 512; c.height = 512;
  const g = c.getContext('2d');
  const step = 128;
  for (let y = 0; y < 512; y += step) {
    for (let x = 0; x < 512; x += step) {
      const dark = ((x + y) / step) % 2 === 0;
      g.fillStyle = dark ? '#0d1412' : '#1b2622';
      g.fillRect(x, y, step, step);
      g.strokeStyle = dark ? 'rgba(130, 170, 155, 0.09)' : 'rgba(210, 235, 225, 0.11)';
      g.lineWidth = 2;
      g.beginPath();
      g.moveTo(x + 12, y + 18);
      g.bezierCurveTo(x + 48, y + 54, x + 76, y + 32, x + 116, y + 98);
      g.stroke();
      g.strokeStyle = 'rgba(0,0,0,0.45)';
      g.lineWidth = 2;
      g.strokeRect(x, y, step, step);
    }
  }
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(9, 15);
  return tex;
}

function createMarbleColumnTexture() {
  const c = document.createElement('canvas');
  c.width = 256; c.height = 512;
  const g = c.getContext('2d');
  const grad = g.createLinearGradient(0, 0, 256, 0);
  grad.addColorStop(0, '#c8d1cc');
  grad.addColorStop(0.5, '#dde4de');
  grad.addColorStop(1, '#aeb9b3');
  g.fillStyle = grad;
  g.fillRect(0, 0, 256, 512);
  g.strokeStyle = 'rgba(40, 55, 50, 0.22)';
  g.lineWidth = 2;
  for (let y = 64; y < 512; y += 64) {
    g.beginPath(); g.moveTo(0, y); g.lineTo(256, y); g.stroke();
  }
  for (let i = 0; i < 20; i++) {
    g.strokeStyle = 'rgba(60, 80, 72, 0.12)';
    g.lineWidth = 1.5;
    const sx = Math.random() * 256;
    g.beginPath();
    g.moveTo(sx, 0);
    g.bezierCurveTo(sx + 30, 160, sx - 35, 340, sx + 15, 512);
    g.stroke();
  }
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  return tex;
}

// Matrix Lighting
scene.add(new THREE.HemisphereLight(0xd1fae5, 0x101815, 0.88));
const dirLight = new THREE.DirectionalLight(0xe6fff3, 1.05);
dirLight.position.set(10, 22, 12);
dirLight.castShadow = true;
dirLight.shadow.mapSize.set(1024, 1024);
dirLight.shadow.camera.left = -45;
dirLight.shadow.camera.right = 45;
dirLight.shadow.camera.top = 50;
dirLight.shadow.camera.bottom = -50;
scene.add(dirLight);

const lobbyAccentNorth = new THREE.PointLight(0x86efac, 1.8, 38);
lobbyAccentNorth.position.set(0, 8, -32);
scene.add(lobbyAccentNorth);

const muzzleLight = new THREE.PointLight(0xfde047, 0, 10);
scene.add(muzzleLight);

// ─── 3D MATRIX LOBBY GEOMETRY ─────────────────────────────────────────────
const colliders = [];
const floorTex = createLobbyFloorTexture();
const columnTex = createMarbleColumnTexture();

function addBox(x, y, z, w, h, d, color, wallrun = false, emissive = 0x000000, opts = {}) {
  const geo = new THREE.BoxGeometry(w, h, d);
  const mat = new THREE.MeshStandardMaterial({
    color,
    map: opts.map || null,
    roughness: opts.roughness !== undefined ? opts.roughness : 0.65,
    metalness: opts.metalness !== undefined ? opts.metalness : 0.15,
    emissive,
    emissiveIntensity: emissive ? (opts.emissiveIntensity || 0.35) : 0
  });
  const mesh = new THREE.Mesh(geo, mat);
  mesh.position.set(x, y, z);
  mesh.castShadow = opts.castShadow !== false;
  mesh.receiveShadow = true;
  scene.add(mesh);

  if (wallrun && opts.trim) {
    mesh.add(new THREE.LineSegments(
      new THREE.EdgesGeometry(geo),
      new THREE.LineBasicMaterial({ color: 0x34d399, transparent: true, opacity: 0.25 })
    ));
  }

  if (opts.collide !== false) {
    colliders.push({
      minX: x - w / 2, maxX: x + w / 2,
      minY: y - h / 2, maxY: y + h / 2,
      minZ: z - d / 2, maxZ: z + d / 2,
      wallrun,
      isMarble: Boolean(opts.isMarble)
    });
  }
  return mesh;
}

const HALL_W = 52;
const HALL_L = 90;
const HALL_H = 20;

addBox(0, -1, 0, HALL_W, 2, HALL_L, 0xffffff, false, 0x000000, { map: floorTex, roughness: 0.22, metalness: 0.3, castShadow: false });
addBox(0, HALL_H + 0.5, 0, HALL_W, 1, HALL_L, 0x101815, false, 0x000000, { castShadow: false });

for (let z = -34; z <= 34; z += 13.6) {
  addBox(-9, HALL_H - 0.15, z, 0.7, 0.2, 8.5, 0xecfdf5, false, 0xa7f3d0, { collide: false, castShadow: false, emissiveIntensity: 1.4 });
  addBox(9, HALL_H - 0.15, z, 0.7, 0.2, 8.5, 0xecfdf5, false, 0xa7f3d0, { collide: false, castShadow: false, emissiveIntensity: 1.4 });
  addBox(0, HALL_H - 0.15, z, 10, 0.2, 0.7, 0xd1fae5, false, 0x6ee7b7, { collide: false, castShadow: false, emissiveIntensity: 1.1 });
}

addBox(-HALL_W / 2, HALL_H / 2, 0, 1.8, HALL_H, HALL_L, 0x18231f, true, 0x000000, { castShadow: false });
addBox(HALL_W / 2, HALL_H / 2, 0, 1.8, HALL_H, HALL_L, 0x18231f, true, 0x000000, { castShadow: false });
addBox(0, HALL_H / 2, -HALL_L / 2, HALL_W, HALL_H, 1.8, 0x16201c, true, 0x000000, { castShadow: false });
addBox(0, HALL_H / 2, HALL_L / 2, HALL_W, HALL_H, 1.8, 0x16201c, true, 0x000000, { castShadow: false });

const colZPositions = [-30, -18, -6, 6, 18, 30];
for (const cz of colZPositions) {
  for (const cx of [-9.5, 9.5]) {
    addBox(cx, HALL_H / 2, cz, 2.8, HALL_H, 2.8, 0xffffff, true, 0x000000, { map: columnTex, roughness: 0.35, metalness: 0.1, isMarble: true, trim: true });
    addBox(cx, 0.8, cz, 3.3, 1.6, 3.3, 0x1c2622, false, 0x000000, { isMarble: true });
    addBox(cx, HALL_H - 1.0, cz, 3.5, 1.4, 3.5, 0x24302c, false, 0x000000, { collide: false });
  }
}

addBox(-20.5, 6.2, -4, 9.2, 0.9, 68, 0x1b2622, false);
addBox(20.5, 6.2, -4, 9.2, 0.9, 68, 0x1b2622, false);
addBox(-16.1, 7.2, -4, 0.3, 1.1, 68, 0x34d399, false, 0x10b981, { emissiveIntensity: 0.25 });
addBox(16.1, 7.2, -4, 0.3, 1.1, 68, 0x34d399, false, 0x10b981, { emissiveIntensity: 0.25 });

for (const ex of [-10, -4, 4, 10]) {
  addBox(ex, 4.2, -HALL_L / 2 + 1.1, 4.2, 8.4, 0.5, 0x0f1a16, false, 0x10b981, { collide: false, emissiveIntensity: 0.28, metalness: 0.7, roughness: 0.2 });
  addBox(ex, 8.7, -HALL_L / 2 + 1.2, 4.6, 0.55, 0.65, 0x6ee7b7, false, 0x34d399, { collide: false, emissiveIntensity: 0.6 });
}

addBox(0, 1.1, -24, 11.5, 2.2, 2.4, 0x141e1a, false, 0x000000, { roughness: 0.3, metalness: 0.35 });
addBox(0, 2.25, -24, 11.8, 0.15, 2.6, 0xd1fae5, false, 0x34d399, { collide: false, emissiveIntensity: 0.18 });

for (const sx of [-4.2, 4.2]) {
  addBox(sx - 1.1, 2.4, 24, 0.35, 4.8, 1.2, 0x334155, false, 0x000000, { metalness: 0.7 });
  addBox(sx + 1.1, 2.4, 24, 0.35, 4.8, 1.2, 0x334155, false, 0x000000, { metalness: 0.7 });
  addBox(sx, 4.8, 24, 2.55, 0.38, 1.25, 0x1e293b, false, 0x10b981, { emissiveIntensity: 0.35 });
}

// Floating Lobby Dust
const dustCount = 320;
const dustPositions = new Float32Array(dustCount * 3);
for (let i = 0; i < dustCount; i++) {
  dustPositions[i * 3] = (Math.random() - 0.5) * (HALL_W - 4);
  dustPositions[i * 3 + 1] = Math.random() * (HALL_H - 1);
  dustPositions[i * 3 + 2] = (Math.random() - 0.5) * (HALL_L - 4);
}
const dustGeo = new THREE.BufferGeometry();
dustGeo.setAttribute('position', new THREE.BufferAttribute(dustPositions, 3));
scene.add(new THREE.Points(dustGeo, new THREE.PointsMaterial({ color: 0xa7f3d0, size: 0.12, transparent: true, opacity: 0.32 })));

// ─── ARTICULATED 3D HUMANOID RIG BUILDER ──────────────────────────────────
function createHumanoidRig(opts = {}) {
  const {
    scale = 1,
    coatColor = 0x18181b,
    accentColor = 0x38bdf8,
    headColor = 0x27272a,
    emissiveColor = 0x000000,
    emissiveIntensity = 0,
    isPlayer = false,
    outlineColor = null
  } = opts;

  const root = new THREE.Group();
  root.scale.setScalar(scale);

  const bodyMat = new THREE.MeshStandardMaterial({
    color: coatColor,
    roughness: 0.5,
    metalness: 0.25,
    emissive: emissiveColor,
    emissiveIntensity
  });
  const headMat = new THREE.MeshStandardMaterial({
    color: headColor,
    roughness: 0.35,
    emissive: emissiveColor,
    emissiveIntensity: emissiveIntensity * 0.8
  });
  const accentMat = new THREE.MeshStandardMaterial({
    color: accentColor,
    emissive: accentColor,
    emissiveIntensity: 0.65,
    roughness: 0.25
  });

  // Hip & Torso Group (for breathing/recoil/dive)
  const pelvis = new THREE.Group();
  pelvis.position.y = 0.92;
  root.add(pelvis);

  const torso = new THREE.Mesh(new THREE.BoxGeometry(0.68, 0.78, 0.38), bodyMat);
  torso.position.y = 0.42;
  torso.castShadow = true;
  if (outlineColor) {
    torso.add(new THREE.LineSegments(new THREE.EdgesGeometry(torso.geometry), new THREE.LineBasicMaterial({ color: outlineColor })));
  }
  pelvis.add(torso);

  // Tactical chest armor plate + glowing energy core + shoulder pauldrons + belt
  const chestPlate = new THREE.Mesh(
    new THREE.BoxGeometry(0.56, 0.46, 0.1),
    new THREE.MeshStandardMaterial({ color: isPlayer ? 0x0f172a : 0x1f2937, roughness: 0.35, metalness: 0.6 })
  );
  chestPlate.position.set(0, 0.5, 0.18);
  pelvis.add(chestPlate);

  const coreStrip = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.07, 0.05), accentMat);
  coreStrip.position.set(0, 0.56, 0.23);
  pelvis.add(coreStrip);

  const belt = new THREE.Mesh(
    new THREE.BoxGeometry(0.72, 0.11, 0.42),
    new THREE.MeshStandardMaterial({ color: 0x090b11, roughness: 0.4, metalness: 0.5 })
  );
  belt.position.set(0, 0.04, 0);
  pelvis.add(belt);

  // Collar / Hood mantle
  const collar = new THREE.Mesh(
    new THREE.BoxGeometry(0.58, 0.16, 0.42),
    new THREE.MeshStandardMaterial({ color: isPlayer ? 0x111827 : headColor, roughness: 0.45 })
  );
  collar.position.set(0, 0.84, -0.02);
  pelvis.add(collar);

  // Split dual trenchcoat tails for dynamic silhouette
  for (const side of [-1, 1]) {
    const coatTail = new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.64, 0.1), bodyMat);
    coatTail.position.set(side * 0.18, -0.22, -0.17);
    coatTail.rotation.x = 0.14;
    coatTail.rotation.z = side * -0.05;
    pelvis.add(coatTail);
  }

  // Head + Neck + Helmet Ridge + Visor
  const neck = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.13, 0.16, 8), new THREE.MeshStandardMaterial({ color: 0x111827 }));
  neck.position.set(0, 0.86, 0);
  pelvis.add(neck);

  const headGroup = new THREE.Group();
  headGroup.position.set(0, 1.08, 0);
  pelvis.add(headGroup);

  const headMesh = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.42, 0.42), headMat);
  headMesh.castShadow = true;
  if (outlineColor) {
    headMesh.add(new THREE.LineSegments(new THREE.EdgesGeometry(headMesh.geometry), new THREE.LineBasicMaterial({ color: 0xfef08a })));
  }
  headGroup.add(headMesh);

  const hoodCap = new THREE.Mesh(new THREE.BoxGeometry(0.48, 0.14, 0.48), bodyMat);
  hoodCap.position.y = 0.2;
  headGroup.add(hoodCap);

  const visor = new THREE.Mesh(
    new THREE.BoxGeometry(0.36, 0.11, 0.08),
    new THREE.MeshBasicMaterial({ color: isPlayer ? 0x38bdf8 : 0xfef08a })
  );
  visor.position.set(0, 0.03, 0.22);
  headGroup.add(visor);

  // Detailed Left & Right Arms (Shoulder Pauldron + Upper Arm + Forearm/Glove + Weapon)
  function makeArm(side) {
    const armPivot = new THREE.Group();
    armPivot.position.set(side * 0.47, 0.72, 0);

    const pauldron = new THREE.Mesh(new THREE.BoxGeometry(0.28, 0.22, 0.28), isPlayer ? accentMat : headMat);
    pauldron.position.y = 0.02;
    armPivot.add(pauldron);

    const upper = new THREE.Mesh(new THREE.BoxGeometry(0.19, 0.34, 0.19), bodyMat);
    upper.position.y = -0.18;
    upper.castShadow = true;
    armPivot.add(upper);

    const forearm = new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.3, 0.16), new THREE.MeshStandardMaterial({ color: 0x0f172a, roughness: 0.4, metalness: 0.5 }));
    forearm.position.set(0, -0.42, 0.04);
    armPivot.add(forearm);

    const glove = new THREE.Mesh(new THREE.BoxGeometry(0.15, 0.14, 0.15), accentMat);
    glove.position.set(0, -0.56, 0.08);
    armPivot.add(glove);

    // Weapon / Bio-Morph Attachment at hand
    const weaponMesh = new THREE.Mesh(
      new THREE.BoxGeometry(0.12, 0.13, 0.52),
      isPlayer ? accentMat : new THREE.MeshStandardMaterial({ color: 0x94a3b8, metalness: 0.75, roughness: 0.25 })
    );
    weaponMesh.position.set(0, -0.52, 0.32);
    armPivot.add(weaponMesh);

    pelvis.add(armPivot);
    return { pivot: armPivot, weapon: weaponMesh };
  }
  const leftArm = makeArm(-1);
  const rightArm = makeArm(1);

  // Detailed Left & Right Legs (Thigh + Knee Pad + Shin + Armored Boot)
  function makeLeg(side) {
    const legPivot = new THREE.Group();
    legPivot.position.set(side * 0.2, 0.92, 0);

    const thigh = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.48, 0.25), bodyMat);
    thigh.position.y = -0.24;
    thigh.castShadow = true;
    legPivot.add(thigh);

    const kneePad = new THREE.Mesh(new THREE.BoxGeometry(0.26, 0.16, 0.14), isPlayer ? accentMat : headMat);
    kneePad.position.set(0, -0.46, 0.11);
    legPivot.add(kneePad);

    const shin = new THREE.Mesh(new THREE.BoxGeometry(0.21, 0.32, 0.22), new THREE.MeshStandardMaterial({ color: 0x111827, roughness: 0.45 }));
    shin.position.set(0, -0.62, -0.01);
    legPivot.add(shin);

    const boot = new THREE.Mesh(new THREE.BoxGeometry(0.25, 0.22, 0.36), new THREE.MeshStandardMaterial({ color: 0x090b11, roughness: 0.35, metalness: 0.4 }));
    boot.position.set(0, -0.82, 0.06);
    boot.castShadow = true;
    legPivot.add(boot);

    root.add(legPivot);
    return legPivot;
  }
  const leftLeg = makeLeg(-1);
  const rightLeg = makeLeg(1);

  return { root, pelvis, torso, headGroup, headMesh, leftArm, rightArm, leftLeg, rightLeg, bodyMat, headMat, accentMat };
}

function createDroneRig() {
  const root = new THREE.Group();
  const bodyMat = new THREE.MeshStandardMaterial({
    color: 0xfacc15,
    emissive: 0xeab308,
    emissiveIntensity: 0.65,
    roughness: 0.3,
    metalness: 0.55
  });
  const chassis = new THREE.Mesh(new THREE.OctahedronGeometry(0.58, 1), bodyMat);
  chassis.add(new THREE.LineSegments(new THREE.EdgesGeometry(chassis.geometry), new THREE.LineBasicMaterial({ color: 0xfef08a })));
  root.add(chassis);

  // Underbelly turret pod & glowing scanner eye
  const turret = new THREE.Mesh(new THREE.CylinderGeometry(0.16, 0.22, 0.35, 8), new THREE.MeshStandardMaterial({ color: 0x1e293b, metalness: 0.7 }));
  turret.position.y = -0.58;
  root.add(turret);

  const eye = new THREE.Mesh(new THREE.SphereGeometry(0.22, 8, 8), new THREE.MeshBasicMaterial({ color: 0xef4444 }));
  eye.position.z = 0.5;
  root.add(eye);

  // Quadcopter rotor frame + 4 spinning mini-rotors!
  const rotorGroup = new THREE.Group();
  rotorGroup.position.y = 0.45;
  const armMatD = new THREE.MeshStandardMaterial({ color: 0x334155, metalness: 0.75 });
  const diag1 = new THREE.Mesh(new THREE.BoxGeometry(2.1, 0.08, 0.14), armMatD);
  diag1.rotation.y = Math.PI / 4;
  const diag2 = new THREE.Mesh(new THREE.BoxGeometry(2.1, 0.08, 0.14), armMatD);
  diag2.rotation.y = -Math.PI / 4;
  rotorGroup.add(diag1, diag2);

  const rotors = [];
  for (const [rx, rz] of [[-0.74, -0.74], [0.74, -0.74], [-0.74, 0.74], [0.74, 0.74]]) {
    const rMesh = new THREE.Mesh(new THREE.BoxGeometry(0.62, 0.04, 0.1), new THREE.MeshBasicMaterial({ color: 0xe2e8f0 }));
    rMesh.position.set(rx, 0.1, rz);
    rotorGroup.add(rMesh);
    rotors.push(rMesh);
  }
  root.add(rotorGroup);

  return { root, chassis, rotorBar: rotorGroup, rotors, bodyMat, headMesh: chassis };
}

// Create Player Articulated 3D Rig
const playerRig = createHumanoidRig({
  scale: 1.0,
  coatColor: 0x18181b,
  accentColor: 0x38bdf8,
  headColor: 0x27272a,
  isPlayer: true
});
scene.add(playerRig.root);

// ─── GAME STATE ───────────────────────────────────────────────────────────
const keys = {};
const mouse = { down: false, rightDown: false };
let running = false;
let paused = false;
let gameOver = false;
let wave = 1;
let score = 0;
let headshots = 0;
let combo = 0;
let comboTimer = 0;
let waveCooldown = 0;
let lastTime = performance.now();
let bannerTimer = 0;
let screenShake = 0;
let muzzleFlashTimer = 0;
let animTime = 0;

let camYaw = 0;
let camPitch = 0.14;
let camRoll = 0;

const player = {
  pos: new THREE.Vector3(0, 0.2, 34),
  vel: new THREE.Vector3(),
  radius: 0.55,
  height: 2.2,
  hp: 100,
  maxHp: 100,
  ammo: 24,
  maxAmmo: 24,
  reloadTimer: 0,
  bulletTime: 100,
  maxBulletTime: 100,
  biomass: 0,
  grenades: 5,
  rockets: 5,
  painkillers: 2,
  weapon: 'pistols',
  onGround: false,
  jumpsLeft: 2,
  wallRunning: false,
  wallNormal: new THREE.Vector3(),
  wallKickLock: 0,
  shootdodgeTimer: 0,
  fireCooldown: 0,
  recoil: 0,
  invulnTimer: 0
};

let enemies = [];
let dyingEnemies = [];
let bullets = [];
let rockets = [];
let grenades = [];
let effects = [];
let biomassOrbs = [];
let pickups = [];
const bulletDecals = [];

function showBanner(text, color = '#38bdf8') {
  bannerEl.textContent = text;
  bannerEl.style.color = color;
  bannerEl.classList.add('show');
  bannerTimer = 1.1;
}

function getComboRank(c) {
  if (c >= 10) return 'S';
  if (c >= 7) return 'A';
  if (c >= 5) return 'B';
  if (c >= 3) return 'C';
  return 'D';
}

function selectWeapon(w) {
  player.weapon = w;
  document.querySelectorAll('.morph-btn').forEach(btn => {
    btn.classList.toggle('active', btn.dataset.weapon === w);
  });
  const col = w === 'claws' ? 0xef4444 : w === 'hammer' ? 0xf97316 : w === 'rocket' ? 0x22c55e : w === 'landshark_sticky' ? 0x4ade80 : 0x38bdf8;
  playerRig.accentMat.color.setHex(col);
  playerRig.accentMat.emissive.setHex(col);
  const wScale = w === 'claws' ? [1.1, 0.7, 2.2] : w === 'hammer' ? [2.8, 2.8, 1.4] : w === 'rocket' ? [2.0, 2.0, 3.4] : w === 'landshark_sticky' ? [1.6, 1.2, 2.1] : [1, 1, 1];
  playerRig.leftArm.weapon.scale.set(...wScale);
  playerRig.rightArm.weapon.scale.set(...wScale);
}

document.querySelectorAll('.morph-btn').forEach(btn => {
  btn.addEventListener('click', () => selectWeapon(btn.dataset.weapon));
});

function startReload() {
  if (player.reloadTimer > 0 || player.ammo >= player.maxAmmo) return;
  player.reloadTimer = 1.15;
  sfx.reload();
  showBanner('NACHLADEN...', '#38bdf8');
}

function resetGame() {
  enemies.forEach(e => scene.remove(e.rig.root));
  dyingEnemies.forEach(d => scene.remove(d.root));
  bullets.forEach(b => scene.remove(b.mesh));
  rockets.forEach(r => scene.remove(r.mesh));
  grenades.forEach(g => scene.remove(g.mesh));
  effects.forEach(ef => scene.remove(ef.mesh));
  biomassOrbs.forEach(o => scene.remove(o.mesh));
  pickups.forEach(p => scene.remove(p.mesh));
  bulletDecals.forEach(d => scene.remove(d));
  bulletDecals.length = 0;

  enemies = [];
  dyingEnemies = [];
  bullets = [];
  rockets = [];
  grenades = [];
  effects = [];
  biomassOrbs = [];
  pickups = [];

  player.pos.set(0, 0.2, 34);
  player.vel.set(0, 0, 0);
  player.hp = 100;
  player.ammo = 24;
  player.reloadTimer = 0;
  player.bulletTime = 100;
  player.biomass = 0;
  player.grenades = 5;
  player.rockets = 5;
  player.painkillers = 2;
  player.onGround = false;
  player.jumpsLeft = 2;
  player.wallRunning = false;
  player.shootdodgeTimer = 0;
  player.fireCooldown = 0;
  player.recoil = 0;
  player.invulnTimer = 0;

  camYaw = 0;
  camPitch = 0.14;
  wave = 1;
  score = 0;
  headshots = 0;
  combo = 0;
  comboTimer = 0;
  waveCooldown = 0;
  gameOver = false;
  paused = false;
  running = true;
  pauseMenuEl.classList.remove('active');

  selectWeapon('pistols');
  spawnWave(1);
  updateHUD();
}

// ─── PAUSE MENU ───────────────────────────────────────────────────────────
function setPaused(nextPaused) {
  if (!running || gameOver) return;
  paused = nextPaused;
  pauseMenuEl.classList.toggle('active', paused);
  if (paused) {
    mouse.down = false;
    mouse.rightDown = false;
    document.getElementById('pauseWave').textContent = `Welle ${wave}`;
    document.getElementById('pauseScore').textContent = `${score}`;
    document.getElementById('pauseHeadshots').textContent = `${headshots}`;
    document.getElementById('pauseHp').textContent = `${Math.ceil(player.hp)} HP`;
    if (document.pointerLockElement === renderer.domElement) document.exitPointerLock?.();
  } else {
    lastTime = performance.now();
    renderer.domElement.requestPointerLock?.();
  }
}

document.getElementById('resumeBtn').addEventListener('click', () => setPaused(false));
document.getElementById('restartFromMenuBtn').addEventListener('click', () => {
  resetGame();
  renderer.domElement.requestPointerLock?.();
});
document.addEventListener('pointerlockchange', () => {
  if (document.pointerLockElement !== renderer.domElement && running && !gameOver && !paused) {
    setPaused(true);
  }
});

const hpColorForPct = (pct) => {
  const c = new THREE.Color();
  if (pct < 0.5) {
    c.setHex(0xf22e2e).lerp(new THREE.Color(0xfacc15), Math.max(0, Math.min(1, pct * 2)));
  } else {
    c.setHex(0xfacc15).lerp(new THREE.Color(0x33e05c), Math.max(0, Math.min(1, (pct - 0.5) * 2)));
  }
  return c;
};

// ─── Map Atmosphere Switching (All 8 Maps) ────────────────────────────────
let currentMap = 'lobby';
let debugVisible = false;
const debugEl = document.getElementById('debugOverlay');
let castleGroup = null;
const landSharks = [];
const bloodDecals = [];

function applyMapTheme(mapName) {
  currentMap = mapName;
  if (castleGroup) { scene.remove(castleGroup); castleGroup = null; }
  if (mapName === 'warehouse') {
    scene.background = new THREE.Color(0x3a3e41);
    if (scene.fog) { scene.fog.color.setHex(0x3a3e41); scene.fog.density = 0.0045; }
    showBanner('MAP: LAGERRAUM', '#94a3b8');
  } else if (mapName === 'castle') {
    scene.background = new THREE.Color(0x80b3eb);
    if (scene.fog) { scene.fog.color.setHex(0x80b3eb); scene.fog.density = 0.0025; }
    // Iconic Schloss Neuschwanstein limestone keep & royal slate-blue spires silhouette!
    castleGroup = new THREE.Group();
    const limeMat = new THREE.MeshStandardMaterial({ color: 0xf0ebe0, roughness: 0.78 });
    const slateMat = new THREE.MeshStandardMaterial({ color: 0x2e4a70, roughness: 0.48, metalness: 0.14 });
    const goldMat = new THREE.MeshStandardMaterial({ color: 0xe0b848, metalness: 0.78, roughness: 0.28 });
    const keep = new THREE.Mesh(new THREE.BoxGeometry(52, 26, 16), limeMat);
    keep.position.set(0, 13, -52);
    castleGroup.add(keep);
    for (const [tx, tz, th, tr, sh] of [[-26, -46, 30, 3.6, 16], [26, -46, 30, 3.6, 16], [-24, -58, 38, 4.2, 20], [24, -58, 42, 4.4, 22], [0, -52, 34, 2.2, 16]]) {
      const shaft = new THREE.Mesh(new THREE.CylinderGeometry(tr, tr * 1.06, th, 14), limeMat);
      shaft.position.set(tx, th * 0.5, tz);
      castleGroup.add(shaft);
      const spire = new THREE.Mesh(new THREE.ConeGeometry(tr * 1.38, sh, 14), slateMat);
      spire.position.set(tx, th + sh * 0.5, tz);
      castleGroup.add(spire);
      const orb = new THREE.Mesh(new THREE.SphereGeometry(0.45, 8, 8), goldMat);
      orb.position.set(tx, th + sh + 0.3, tz);
      castleGroup.add(orb);
    }
    scene.add(castleGroup);
    showBanner('MAP: SCHLOSS NEUSCHWANSTEIN', '#facc15');
  } else if (mapName === 'cave') {
    scene.background = new THREE.Color(0x16191f);
    if (scene.fog) { scene.fog.color.setHex(0x16191f); scene.fog.density = 0.008; }
    castleGroup = new THREE.Group();
    const rockMat = new THREE.MeshStandardMaterial({ color: 0x3b3835, roughness: 0.94 });
    const glowMat = new THREE.MeshBasicMaterial({ color: 0x22d3ee });
    for (const [x, z, r, h] of [[-22, -32, 3.2, 14], [22, -34, 3.6, 16], [-18, -10, 2.4, 11], [19, -8, 2.6, 12], [-26, 14, 3.0, 15], [26, 16, 3.2, 13]]) {
      const stal = new THREE.Mesh(new THREE.ConeGeometry(r, h, 7), rockMat);
      stal.position.set(x, h * 0.45, z);
      castleGroup.add(stal);
      const crystal = new THREE.Mesh(new THREE.OctahedronGeometry(0.75, 0), glowMat);
      crystal.position.set(x * 0.85, 2.6, z);
      castleGroup.add(crystal);
    }
    scene.add(castleGroup);
    showBanner('MAP: HÖHLE', '#22d3ee');
  } else if (mapName === 'forest') {
    scene.background = new THREE.Color(0x1d3428);
    if (scene.fog) { scene.fog.color.setHex(0x1d3428); scene.fog.density = 0.006; }
    castleGroup = new THREE.Group();
    const trunkMat = new THREE.MeshStandardMaterial({ color: 0x4b3322, roughness: 0.95 });
    const leafMat = new THREE.MeshStandardMaterial({ color: 0x1e5c31, roughness: 0.85 });
    for (const [x, z, h] of [[-20, -34, 18], [20, -32, 20], [-25, -12, 16], [24, -10, 19], [-22, 12, 17], [22, 14, 21], [0, -44, 22]]) {
      const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.7, 1.0, h * 0.55, 8), trunkMat);
      trunk.position.set(x, h * 0.275, z);
      castleGroup.add(trunk);
      const crown = new THREE.Mesh(new THREE.ConeGeometry(4.4, h * 0.65, 8), leafMat);
      crown.position.set(x, h * 0.68, z);
      castleGroup.add(crown);
    }
    scene.add(castleGroup);
    showBanner('MAP: WALD', '#4ade80');
  } else if (mapName === 'city') {
    scene.background = new THREE.Color(0x1c2432);
    if (scene.fog) { scene.fog.color.setHex(0x1c2432); scene.fog.density = 0.0045; }
    castleGroup = new THREE.Group();
    const bMat = new THREE.MeshStandardMaterial({ color: 0x333c4a, roughness: 0.72, metalness: 0.2 });
    const neonMat = new THREE.MeshBasicMaterial({ color: 0x38bdf8 });
    for (const [x, z, w, h, d] of [[-32, -46, 14, 38, 12], [32, -46, 14, 44, 12], [0, -56, 20, 48, 14], [-38, -10, 10, 32, 18], [38, -10, 10, 36, 18]]) {
      const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), bMat);
      b.position.set(x, h * 0.5, z);
      castleGroup.add(b);
      const sign = new THREE.Mesh(new THREE.BoxGeometry(w * 0.65, 0.5, 0.35), neonMat);
      sign.position.set(x, 12, z + d * 0.52);
      castleGroup.add(sign);
    }
    scene.add(castleGroup);
    showBanner('MAP: STADT', '#38bdf8');
  } else if (mapName === 'cellar') {
    scene.background = new THREE.Color(0x1c140e);
    if (scene.fog) { scene.fog.color.setHex(0x1c140e); scene.fog.density = 0.007; }
    castleGroup = new THREE.Group();
    const woodMat = new THREE.MeshStandardMaterial({ color: 0x5c381f, roughness: 0.88 });
    const hoopMat = new THREE.MeshStandardMaterial({ color: 0x262626, metalness: 0.7, roughness: 0.4 });
    for (const [x, z] of [[-24, -26], [-24, -14], [-24, 6], [24, -26], [24, -14], [24, 6]]) {
      const barrel = new THREE.Mesh(new THREE.CylinderGeometry(1.9, 1.9, 3.8, 14), woodMat);
      barrel.rotation.z = Math.PI / 2;
      barrel.position.set(x, 1.9, z);
      castleGroup.add(barrel);
      const hoop = new THREE.Mesh(new THREE.TorusGeometry(1.92, 0.08, 8, 16), hoopMat);
      hoop.rotation.y = Math.PI / 2;
      hoop.position.set(x, 1.9, z);
      castleGroup.add(hoop);
    }
    scene.add(castleGroup);
    showBanner('MAP: RIESENKELLER', '#f59e0b');
  } else if (mapName === 'subway') {
    scene.background = new THREE.Color(0x11181c);
    if (scene.fog) { scene.fog.color.setHex(0x11181c); scene.fog.density = 0.0065; }
    castleGroup = new THREE.Group();
    const railMat = new THREE.MeshStandardMaterial({ color: 0x737d85, metalness: 0.8, roughness: 0.3 });
    const trainMat = new THREE.MeshStandardMaterial({ color: 0xd9a821, roughness: 0.45, metalness: 0.3 });
    for (const rx of [-2.2, 2.2]) {
      const rail = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.16, 90), railMat);
      rail.position.set(rx, 0.08, -10);
      castleGroup.add(rail);
    }
    const car = new THREE.Mesh(new THREE.BoxGeometry(3.4, 3.2, 16), trainMat);
    car.position.set(0, 1.8, -36);
    castleGroup.add(car);
    scene.add(castleGroup);
    showBanner('MAP: U-BAHN', '#eab308');
  } else {
    scene.background = new THREE.Color(0x030605);
    if (scene.fog) { scene.fog.color.setHex(0x030605); scene.fog.density = 0.0; }
    showBanner('MAP: MATRIX LOBBY', '#4ade80');
  }
}

// ─── ENEMY SPAWNING (Articulated Rigs + Safe Spawn Positions) ────────────
function spawnWave(waveNum) {
  const count = 4 + waveNum * 2;
  const superHeavyCount = Math.floor(waveNum / 5); // +1 Super Heavy (220 HP) at Wave 5, 10, 15, ...
  if (superHeavyCount > 0) {
    showBanner(`WELLE ${waveNum} — +${superHeavyCount} SUPER HEAVY!`, '#ef4444');
  } else {
    showBanner(`WELLE ${waveNum} — FEINDKONTAKT`, '#38bdf8');
  }

  for (let i = 0; i < count; i++) {
    const isHeavy = waveNum >= 2 && i % 4 === 3;
    const isDrone = waveNum >= 3 && i % 5 === 4;

    const rig = isDrone
      ? createDroneRig()
      : createHumanoidRig({
          scale: isHeavy ? 1.18 : 1.0,
          coatColor: isHeavy ? 0xf97316 : 0xe11d48,
          accentColor: 0xfef08a,
          headColor: isHeavy ? 0xfdba74 : 0xfecdd3,
          emissiveColor: isHeavy ? 0xea580c : 0xbe123c,
          emissiveIntensity: 0.45,
          outlineColor: isHeavy ? 0xfed7aa : 0xfda4af
        });

    // Overhead HP bar
    const hpBg = new THREE.Mesh(
      new THREE.PlaneGeometry(1.3, 0.16),
      new THREE.MeshBasicMaterial({ color: 0x05070c, side: THREE.DoubleSide })
    );
    hpBg.position.y = isDrone ? 1.25 : 2.38;
    rig.root.add(hpBg);
    const hpFillMat = new THREE.MeshBasicMaterial({ color: 0x4ade80, side: THREE.DoubleSide });
    const hpFill = new THREE.Mesh(new THREE.PlaneGeometry(1.22, 0.1), hpFillMat);
    hpFill.position.z = 0.01;
    hpBg.add(hpFill);

    // Spawn cleanly in open corridors (never inside columns!)
    const onBalcony = waveNum >= 2 && i % 4 === 2;
    const laneX = onBalcony ? (i % 2 === 0 ? -20 : 20) : (i % 2 === 0 ? -4.5 : 4.5);
    const sz = -36 + (i % 6) * 7.5;
    rig.root.position.set(laneX, isDrone ? 7.5 + Math.random() * 3.5 : onBalcony ? 6.65 : 0, sz);
    scene.add(rig.root);

    const maxHp = isHeavy ? 145 + waveNum * 15 : isDrone ? 75 : 78 + waveNum * 8;
    enemies.push({
      rig,
      hpBg,
      hpFill,
      hpFillMat,
      type: isDrone ? 'drone' : isHeavy ? 'heavy' : 'trooper',
      hp: maxHp,
      maxHp,
      vel: new THREE.Vector3(),
      radius: isHeavy ? 0.72 : 0.56,
      height: isDrone ? 1.2 : isHeavy ? 2.45 : 2.15,
      fireTimer: 0.9 + Math.random() * 1.4,
      stunTimer: 0,
      hitFlash: 0,
      animPhase: Math.random() * 6.28
    });
  }

  // Spawn Super Heavy (220 HP) from Wave 5 onward (+1 every 5 waves!)
  for (let ri = 0; ri < superHeavyCount; ri++) {
    const rig = createHumanoidRig({
      scale: 1.38,
      coatColor: 0x8a4638,
      accentColor: 0xff5533,
      headColor: 0xffb3a0,
      emissiveColor: 0xcc2918,
      emissiveIntensity: 0.55,
      outlineColor: 0xff8a65
    });
    const hpBg = new THREE.Mesh(new THREE.PlaneGeometry(1.6, 0.18), new THREE.MeshBasicMaterial({ color: 0x05070c, side: THREE.DoubleSide }));
    hpBg.position.y = 3.30;
    rig.root.add(hpBg);
    const hpFillMat = new THREE.MeshBasicMaterial({ color: 0x33e05c, side: THREE.DoubleSide });
    const hpFill = new THREE.Mesh(new THREE.PlaneGeometry(1.52, 0.12), hpFillMat);
    hpFill.position.z = 0.01;
    hpBg.add(hpFill);
    const rx = -10 + (ri % 5) * 5;
    const rz = -28 - Math.floor(ri / 5) * 6;
    rig.root.position.set(rx, 0, rz);
    scene.add(rig.root);
    const maxHp = 220;
    enemies.push({
      rig, hpBg, hpFill, hpFillMat,
      type: 'super_heavy',
      hp: maxHp, maxHp,
      vel: new THREE.Vector3(),
      radius: 0.68, height: 2.72,
      fireTimer: 1.0 + Math.random() * 0.9,
      stunTimer: 0, hitFlash: 0, animPhase: Math.random() * 6.28
    });
  }
}

// ─── INPUTS ───────────────────────────────────────────────────────────────
document.getElementById('startBtn').addEventListener('click', () => {
  overlayEl.classList.remove('active');
  if (!running || gameOver) resetGame();
  else setPaused(false);
  renderer.domElement.requestPointerLock?.();
});

renderer.domElement.addEventListener('click', () => {
  if (running && !gameOver && !paused && document.pointerLockElement !== renderer.domElement) {
    renderer.domElement.requestPointerLock?.();
  }
});

window.addEventListener('mousemove', (e) => {
  if (!running || gameOver || paused) return;
  if (document.pointerLockElement === renderer.domElement || mouse.down) {
    camYaw -= e.movementX * 0.0024;
    camPitch = Math.max(-1.05, Math.min(1.05, camPitch + e.movementY * 0.002));
  }
});

window.addEventListener('mousedown', (e) => {
  if (e.button === 0) mouse.down = true;
  if (e.button === 2) mouse.rightDown = true;
});
window.addEventListener('mouseup', (e) => {
  if (e.button === 0) mouse.down = false;
  if (e.button === 2) mouse.rightDown = false;
});
renderer.domElement.addEventListener('contextmenu', (e) => e.preventDefault());

window.addEventListener('keydown', (e) => {
  const k = e.key.toLowerCase();
  if (k === ' ') e.preventDefault();
  if (k === 'escape' && running && !gameOver) {
    e.preventDefault();
    setPaused(!paused);
    return;
  }
  if (k === 'f3') {
    e.preventDefault();
    debugVisible = !debugVisible;
    if (debugEl) debugEl.style.display = debugVisible ? 'block' : 'none';
    return;
  }
  if (k === 'f11') {
    e.preventDefault();
    if (!document.fullscreenElement) document.documentElement.requestFullscreen?.();
    else document.exitFullscreen?.();
    return;
  }
  if (!keys[k] && running && !gameOver && !paused) {
    if (k === ' ') handleJumpInput();
    if (k === 'e') triggerShootdodge();
    if (k === 'r') startReload();
    if (k === '1') selectWeapon('pistols');
    if (k === '2') selectWeapon('claws');
    if (k === '3') selectWeapon('hammer');
    if (k === '4') selectWeapon('rocket');
    if (k === '5') selectWeapon('landshark_sticky');
    if (k === 'g') throwGrenade();
    if (k === 'c') triggerConsume();
    if (k === 'x') triggerDevastator();
    if (k === 'h') usePainkiller();
  }
  keys[k] = true;
});

window.addEventListener('keyup', (e) => {
  keys[e.key.toLowerCase()] = false;
});

// ─── PARKOUR: DOUBLE JUMP & WALLRUNNING ───────────────────────────────────
function handleJumpInput() {
  if (player.wallRunning) {
    player.vel.y = 13.8;
    player.vel.x += player.wallNormal.x * 13.5;
    player.vel.z += player.wallNormal.z * 13.5;
    player.wallRunning = false;
    player.wallKickLock = 0.2;
    player.jumpsLeft = 1;
    sfx.wallKick();
    spawnShockwave(player.pos.clone(), 0xef4444, 2.2);
    showBanner('WALL-KICK!', '#f87171');
    return;
  }
  if (player.onGround) {
    player.vel.y = 13.5;
    player.onGround = false;
    player.jumpsLeft = 1;
    sfx.jump();
    return;
  }
  if (player.jumpsLeft > 0) {
    player.vel.y = 12.6;
    player.jumpsLeft--;
    sfx.doubleJump();
    spawnShockwave(player.pos.clone(), 0x38bdf8, 2.6);
    showBanner('DOUBLE JUMP!', '#38bdf8');
  }
}

function triggerShootdodge() {
  if (player.shootdodgeTimer > 0 || player.bulletTime < 15) return;
  const forward = new THREE.Vector3(-Math.sin(camYaw), 0, -Math.cos(camYaw));
  const right = new THREE.Vector3(Math.cos(camYaw), 0, -Math.sin(camYaw));
  const dir = new THREE.Vector3();
  if (keys['w']) dir.add(forward);
  if (keys['s']) dir.sub(forward);
  if (keys['d']) dir.add(right);
  if (keys['a']) dir.sub(right);
  if (dir.lengthSq() === 0) dir.copy(forward);
  dir.normalize();
  player.vel.x = dir.x * 17;
  player.vel.z = dir.z * 17;
  player.vel.y = 6.2;
  player.onGround = false;
  player.shootdodgeTimer = 0.72;
  sfx.doubleJump();
  showBanner('SHOOTDODGE!', '#38bdf8');
}

function triggerConsume() {
  for (let i = biomassOrbs.length - 1; i >= 0; i--) {
    if (biomassOrbs[i].mesh.position.distanceTo(player.pos) < 4.8) {
      scene.remove(biomassOrbs[i].mesh);
      biomassOrbs.splice(i, 1);
      player.hp = Math.min(player.maxHp, player.hp + 25);
      player.biomass = Math.min(100, player.biomass + 35);
      sfx.consume();
      spawnShockwave(player.pos.clone(), 0x22c55e, 3.0);
      showBanner('CONSUME! +25 HP & +35% BIOMASSE', '#4ade80');
      return;
    }
  }
}

function triggerDevastator() {
  if (player.biomass < 100) {
    showBanner('BIOMASSE < 100%!', '#94a3b8');
    return;
  }
  player.biomass = 0;
  screenShake = 0.65;
  sfx.devastator();
  spawnShockwave(player.pos.clone(), 0xef4444, 18);
  showBanner('BIO-DEVASTATOR!!', '#f43f5e');
  for (let i = enemies.length - 1; i >= 0; i--) {
    if (enemies[i].rig.root.position.distanceTo(player.pos) < 18) {
      damageEnemy(i, 260, false);
    }
  }
}

function triggerExplosion(pos, radius, maxDmg, label = 'BOOM! 💥') {
  sfx.explosion();
  screenShake = Math.max(screenShake, 0.55);
  spawnShockwave(pos, 0xf97316, radius * 1.15);
  spawnShockwave(pos, 0xfacc15, radius * 0.72);
  spawnDebris(pos, new THREE.Vector3(0, 1, 0), true);
  spawnHitSparks(pos, 0xf97316, 22);
  showBanner(label, '#f97316');

  // Fireball sphere flash
  const fb = new THREE.Mesh(
    new THREE.SphereGeometry(0.9, 14, 14),
    new THREE.MeshBasicMaterial({ color: 0xfb923c, transparent: true, opacity: 0.9, depthWrite: false })
  );
  fb.position.copy(pos);
  scene.add(fb);
  effects.push({ ripple: true, mesh: fb, maxScale: radius * 0.85, life: 0.42, maxLife: 0.42 });

  let killsThisBlast = 0;
  for (let i = enemies.length - 1; i >= 0; i--) {
    const d = enemies[i].rig.root.position.distanceTo(pos);
    if (d < radius) {
      const dmg = Math.round(maxDmg * (1 - (d / radius) * 0.45));
      enemies[i].stunTimer = 1.1;
      const beforeLen = enemies.length;
      damageEnemy(i, dmg, false);
      if (enemies.length < beforeLen) killsThisBlast++;
    }
  }
  if (killsThisBlast === 3) showBanner('MULTIKILL!', '#facc15');
  else if (killsThisBlast === 4) showBanner('QUADRAKILL!', '#f97316');
  else if (killsThisBlast === 5) showBanner('PENTAKILL!', '#ef4444');
  else if (killsThisBlast === 6) showBanner('SEXTAKILL!', '#d946ef');
  else if (killsThisBlast >= 7) showBanner(`SEXTAKILL ×${killsThisBlast}!`, '#ec4899');
}

function throwGrenade() {
  if (player.grenades <= 0) {
    showBanner('KEINE GRANATEN!', '#94a3b8');
    return;
  }
  player.grenades--;
  const aimPoint = getCrosshairAimPoint();
  const origin = player.pos.clone().add(new THREE.Vector3(0, 1.7, 0));
  const dir = aimPoint.sub(origin).normalize();

  const group = new THREE.Group();
  group.add(new THREE.Mesh(new THREE.SphereGeometry(0.24, 10, 10), new THREE.MeshStandardMaterial({ color: 0x166534, metalness: 0.6, roughness: 0.3 })));
  group.add(new THREE.Mesh(new THREE.SphereGeometry(0.12, 8, 8), new THREE.MeshBasicMaterial({ color: 0xef4444 })));
  group.position.copy(origin);
  scene.add(group);

  grenades.push({
    mesh: group,
    vel: dir.multiplyScalar(22).add(new THREE.Vector3(0, 5.8, 0)),
    fuse: 1.45
  });
  sfx.jump();
  showBanner(`💣 GRANATE! (${player.grenades} übrig)`, '#4ade80');
}

function fireRocket(origin, dir) {
  if (player.rockets <= 0) {
    showBanner('KEINE ROCKETS!', '#94a3b8');
    return;
  }
  player.rockets--;
  player.fireCooldown = 0.55;
  player.recoil = 0.5;
  screenShake = Math.max(screenShake, 0.28);
  sfx.rocket();

  const normDir = dir.clone().normalize();
  const group = new THREE.Group();
  const body = new THREE.Mesh(
    new THREE.CylinderGeometry(0.14, 0.16, 0.95, 10),
    new THREE.MeshStandardMaterial({ color: 0xef4444, emissive: 0xdc2626, emissiveIntensity: 0.7 })
  );
  body.rotation.x = Math.PI / 2;
  group.add(body);
  group.position.copy(origin);
  group.lookAt(origin.clone().add(normDir));
  scene.add(group);

  rockets.push({
    mesh: group,
    vel: normDir.multiplyScalar(36),
    dir: normDir.clone(),
    life: 3.5,
    smokeTimer: 0
  });
  showBanner(`🚀 ROCKET! (${player.rockets} übrig)`, '#f97316');
}

function usePainkiller() {
  if (player.painkillers <= 0 || player.hp >= player.maxHp) return;
  player.painkillers--;
  player.hp = Math.min(player.maxHp, player.hp + 35);
  sfx.heal();
  showBanner('PAINKILLER +35 HP 💊', '#4ade80');
}

// ─── LINE OF SIGHT CHECK (Enemies don't shoot blind through pillars!) ─────
function hasLineOfSight(a, b) {
  const steps = 10;
  for (let i = 1; i < steps; i++) {
    const t = i / steps;
    const px = a.x + (b.x - a.x) * t;
    const py = a.y + (b.y - a.y) * t;
    const pz = a.z + (b.z - a.z) * t;
    for (const c of colliders) {
      if (px > c.minX && px < c.maxX && py > c.minY && py < c.maxY && pz > c.minZ && pz < c.maxZ) {
        return false;
      }
    }
  }
  return true;
}

// ─── 3D TPS AIMING & ATTACKS ──────────────────────────────────────────────
function getCrosshairAimPoint() {
  const raycaster = new THREE.Raycaster();
  raycaster.setFromCamera(new THREE.Vector2(0, 0), camera);
  const targetMeshes = [];
  for (const e of enemies) {
    if (e.rig.headMesh) targetMeshes.push(e.rig.headMesh);
    if (e.rig.torso) targetMeshes.push(e.rig.torso);
  }
  const hits = raycaster.intersectObjects(targetMeshes, false);
  if (hits.length > 0) return hits[0].point;
  return raycaster.ray.origin.clone().add(raycaster.ray.direction.clone().multiplyScalar(65));
}

function handlePlayerAttack(isBT) {
  if (player.fireCooldown > 0 || player.reloadTimer > 0) return;
  const aimPoint = getCrosshairAimPoint();
  const origin = player.pos.clone().add(new THREE.Vector3(0, 1.45, 0));

  if (player.weapon === 'pistols') {
    if (player.ammo <= 0) {
      startReload();
      return;
    }
    player.ammo--;
    player.fireCooldown = 0.13;
    player.recoil = 0.25;
    screenShake = Math.max(screenShake, 0.08);
    sfx.shoot(isBT);

    muzzleLight.position.copy(origin);
    muzzleLight.intensity = 4.5;
    muzzleFlashTimer = 0.05;

    const dir = aimPoint.sub(origin).normalize();
    spawnBullet(origin, dir, true, 32, 62, 0xfde047);
    if (player.ammo === 0) startReload();
  } else if (player.weapon === 'claws') {
    player.fireCooldown = 0.28;
    player.recoil = 0.45;
    sfx.claw();
    const forward = new THREE.Vector3(-Math.sin(camYaw), 0, -Math.cos(camYaw));
    player.vel.addScaledVector(forward, 8);
    spawnShockwave(origin.clone().addScaledVector(forward, 1.8), 0xef4444, 3.2);
    for (let i = enemies.length - 1; i >= 0; i--) {
      if (enemies[i].rig.root.position.distanceTo(player.pos) < 4.5) damageEnemy(i, 65, false);
    }
  } else if (player.weapon === 'hammer') {
    player.fireCooldown = 0.55;
    screenShake = 0.35;
    sfx.slam();
    if (!player.onGround) player.vel.y = -24;
    spawnShockwave(player.pos.clone(), 0xf97316, 7.8);
    for (let i = enemies.length - 1; i >= 0; i--) {
      if (enemies[i].rig.root.position.distanceTo(player.pos) < 7.8) {
        enemies[i].stunTimer = 1.4;
        damageEnemy(i, 82, false);
      }
    }
  } else if (player.weapon === 'rocket') {
    const dir = aimPoint.sub(origin).normalize();
    fireRocket(origin, dir);
  } else if (player.weapon === 'landshark_sticky') {
    const dir = aimPoint.sub(origin).normalize();
    player.fireCooldown = 0.75;
    const g = new THREE.Group();
    const fin = new THREE.Mesh(new THREE.ConeGeometry(0.28, 0.78, 4), new THREE.MeshStandardMaterial({ color: 0x22c55e, emissive: 0x15803d, emissiveIntensity: 0.5 }));
    fin.position.y = 0.36;
    fin.rotation.x = -0.35;
    g.add(fin);
    g.position.set(player.pos.x + dir.x * 1.2, 0.05, player.pos.z + dir.z * 1.2);
    scene.add(g);
    landSharks.push({ mesh: g, dir: new THREE.Vector3(dir.x, 0, dir.z).normalize(), life: 3.5 });
    showBanner('🦈 LANDSHARK STICKY!', '#4ade80');
  }
}

function spawnBullet(origin, dir, fromPlayer, dmg, speed, color) {
  const normDir = dir.clone().normalize();
  const group = new THREE.Group();
  group.position.copy(origin);

  group.add(new THREE.Mesh(new THREE.SphereGeometry(0.11, 8, 8), new THREE.MeshBasicMaterial({ color })));

  const streakLen = fromPlayer ? 3.8 : 2.9;
  const streakGeo = new THREE.CylinderGeometry(0.025, 0.13, streakLen, 8, 1, true);
  streakGeo.rotateX(Math.PI / 2);
  const streak = new THREE.Mesh(streakGeo, new THREE.MeshBasicMaterial({
    color: fromPlayer ? 0xdcfce7 : 0xfb7185,
    transparent: true, opacity: 0.62, side: THREE.DoubleSide, depthWrite: false
  }));
  streak.position.z = -streakLen / 2;
  group.add(streak);

  const wakeGeo = new THREE.CylinderGeometry(0.08, 0.28, streakLen * 1.15, 10, 1, true);
  wakeGeo.rotateX(Math.PI / 2);
  const wake = new THREE.Mesh(wakeGeo, new THREE.MeshBasicMaterial({
    color: fromPlayer ? 0xbae6fd : 0xfda4af,
    transparent: true, opacity: 0.24, side: THREE.DoubleSide, depthWrite: false
  }));
  wake.position.z = -streakLen * 0.58;
  group.add(wake);

  group.lookAt(origin.clone().add(normDir));
  scene.add(group);
  bullets.push({ mesh: group, vel: normDir.multiplyScalar(speed), dir: normDir.clone(), fromPlayer, dmg, life: 2.0, rippleTimer: 0 });
}

function spawnBulletRipple(pos, dir, fromPlayer) {
  const mesh = new THREE.Mesh(
    new THREE.RingGeometry(0.11, 0.22, 16),
    new THREE.MeshBasicMaterial({ color: fromPlayer ? 0xe0f2fe : 0xfecdd3, transparent: true, opacity: 0.58, side: THREE.DoubleSide, depthWrite: false })
  );
  mesh.position.copy(pos);
  mesh.lookAt(pos.clone().add(dir));
  scene.add(mesh);
  effects.push({ ripple: true, mesh, maxScale: 3.4, life: 0.42, maxLife: 0.42 });
}

function getHitNormal(pos, c) {
  const dMinX = Math.abs(pos.x - c.minX), dMaxX = Math.abs(c.maxX - pos.x);
  const dMinY = Math.abs(pos.y - c.minY), dMaxY = Math.abs(c.maxY - pos.y);
  const dMinZ = Math.abs(pos.z - c.minZ), dMaxZ = Math.abs(c.maxZ - pos.z);
  const m = Math.min(dMinX, dMaxX, dMinY, dMaxY, dMinZ, dMaxZ);
  if (m === dMinX) return new THREE.Vector3(-1, 0, 0);
  if (m === dMaxX) return new THREE.Vector3(1, 0, 0);
  if (m === dMinY) return new THREE.Vector3(0, -1, 0);
  if (m === dMaxY) return new THREE.Vector3(0, 1, 0);
  if (m === dMinZ) return new THREE.Vector3(0, 0, -1);
  return new THREE.Vector3(0, 0, 1);
}

function spawnBulletHole(pos, normal, isMarble) {
  const decal = new THREE.Mesh(
    new THREE.CircleGeometry(isMarble ? 0.24 : 0.18, 10),
    new THREE.MeshBasicMaterial({ color: isMarble ? 0x1f2937 : 0x050807, transparent: true, opacity: 0.92, depthWrite: false })
  );
  decal.position.copy(pos).addScaledVector(normal, 0.04);
  decal.lookAt(decal.position.clone().add(normal));
  scene.add(decal);
  bulletDecals.push(decal);
  if (bulletDecals.length > 140) scene.remove(bulletDecals.shift());
}

function spawnDebris(pos, normal, isMarble = true) {
  const count = isMarble ? 16 : 10;
  const baseColor = isMarble ? 0xe5e7eb : 0x334155;
  const puff = new THREE.Mesh(
    new THREE.SphereGeometry(0.28, 8, 8),
    new THREE.MeshBasicMaterial({ color: isMarble ? 0xf1f5f9 : 0x94a3b8, transparent: true, opacity: 0.55, depthWrite: false })
  );
  puff.position.copy(pos).addScaledVector(normal, 0.18);
  scene.add(puff);
  effects.push({ ripple: true, mesh: puff, maxScale: 3.8, life: 0.55, maxLife: 0.55 });

  for (let i = 0; i < count; i++) {
    const isLarge = i < 4;
    const isSpark = i >= count - 3;
    const s = isSpark ? 0.07 : isLarge ? 0.18 + Math.random() * 0.18 : 0.09 + Math.random() * 0.1;
    const mesh = new THREE.Mesh(
      new THREE.BoxGeometry(s, s * 0.8, s),
      new THREE.MeshBasicMaterial({ color: isSpark ? 0xfde047 : (i % 2 === 0 ? baseColor : (isMarble ? 0xffffff : 0x64748b)), transparent: true, opacity: 1 })
    );
    mesh.position.copy(pos).addScaledVector(normal, 0.12);
    scene.add(mesh);

    const speed = isSpark ? 10 + Math.random() * 8 : isLarge ? 4.5 + Math.random() * 5 : 6 + Math.random() * 6;
    const vel = normal.clone().multiplyScalar(speed);
    vel.x += (Math.random() - 0.5) * 6.5;
    vel.y += 1.8 + Math.random() * 5.2;
    vel.z += (Math.random() - 0.5) * 6.5;

    effects.push({
      debris: true, mesh, vel,
      spin: new THREE.Vector3((Math.random() - 0.5) * 14, (Math.random() - 0.5) * 14, (Math.random() - 0.5) * 14),
      life: isSpark ? 0.25 : 1.4 + Math.random() * 1.1,
      maxLife: isSpark ? 0.25 : 2.5
    });
  }
}

function spawnBloodSplatter(pos, isHeadshot = false) {
  const sz = (isHeadshot ? 1.15 : 0.78) + Math.random() * 0.45;
  const decal = new THREE.Mesh(
    new THREE.CircleGeometry(sz * 0.5, 10),
    new THREE.MeshStandardMaterial({ color: 0x56060b, roughness: 0.12, metalness: 0.05, transparent: true, opacity: 0.85 })
  );
  decal.rotation.x = -Math.PI / 2;
  decal.position.set(pos.x + (Math.random() - 0.5) * 0.65, 0.025 + Math.random() * 0.008, pos.z + (Math.random() - 0.5) * 0.65);
  scene.add(decal);
  bloodDecals.push(decal);
  if (bloodDecals.length > 90) scene.remove(bloodDecals.shift());
}

function spawnHitSparks(pos, color = 0x8f0810, count = 12) {
  const isBlood = color === 0xef4444 || color === 0x8f0810;
  for (let i = 0; i < count; i++) {
    const mesh = new THREE.Mesh(
      isBlood ? new THREE.BoxGeometry(0.05, 0.22, 0.05) : new THREE.BoxGeometry(0.11, 0.11, 0.11),
      new THREE.MeshStandardMaterial({ color: isBlood ? (Math.random() < 0.6 ? 0x8a070f : 0x450307) : color, roughness: isBlood ? 0.16 : 0.5, transparent: true, opacity: 0.95 })
    );
    mesh.position.copy(pos);
    scene.add(mesh);
    effects.push({
      debris: true, mesh,
      vel: new THREE.Vector3((Math.random() - 0.5) * (isBlood ? 9 : 8), (isBlood ? 2.8 : 2) + Math.random() * 5.2, (Math.random() - 0.5) * (isBlood ? 9 : 8)),
      spin: new THREE.Vector3(6, 8, 4),
      life: isBlood ? 0.55 : 0.45, maxLife: isBlood ? 0.55 : 0.45
    });
  }
}

function spawnShockwave(pos, color, maxScale) {
  const mesh = new THREE.Mesh(
    new THREE.RingGeometry(0.3, 0.55, 24),
    new THREE.MeshBasicMaterial({ color, side: THREE.DoubleSide, transparent: true, opacity: 0.9 })
  );
  mesh.position.copy(pos);
  mesh.position.y = Math.max(0.15, mesh.position.y);
  mesh.rotation.x = -Math.PI / 2;
  scene.add(mesh);
  effects.push({ mesh, maxScale, life: 0.35, maxLife: 0.35 });
}

function damageEnemy(idx, dmg, isHeadshot = false) {
  const e = enemies[idx];
  if (!e) return;
  e.hp -= dmg;
  e.hitFlash = 0.14;
  e.stunTimer = Math.max(e.stunTimer, 0.16);

  if (e.hpFill) {
    const pct = Math.max(0.01, e.hp / e.maxHp);
    e.hpFill.scale.x = pct;
    const hw = e.type === 'super_heavy' ? 0.76 : 0.61;
    e.hpFill.position.x = -(1 - pct) * hw;
    e.hpFillMat.color.copy(hpColorForPct(pct));
  }

  const hitPos = e.rig.root.position.clone().add(new THREE.Vector3(0, isHeadshot ? 1.8 : 1.1, 0));
  spawnHitSparks(hitPos, isHeadshot ? 0xfacc15 : 0x8f0810, isHeadshot ? 16 : 10);
  spawnBloodSplatter(e.rig.root.position, isHeadshot);

  if (isHeadshot) {
    headshots++;
    sfx.headshot();
    showBanner(`HEADSHOT! -${dmg} 💥`, '#facc15');
    player.bulletTime = Math.min(player.maxBulletTime, player.bulletTime + 10);
    spawnShockwave(hitPos, 0xfacc15, 2.2);
    crosshairEl.classList.add('crit');
    setTimeout(() => crosshairEl.classList.remove('crit'), 130);
  } else {
    sfx.hit();
    crosshairEl.classList.add('hit');
    setTimeout(() => crosshairEl.classList.remove('hit'), 95);
  }

  if (e.hp <= 0) {
    combo++;
    comboTimer = 4.5;
    const rankMult = combo >= 10 ? 3 : combo >= 5 ? 2 : 1;
    const basePts = e.type === 'super_heavy' ? 350 : e.type === 'heavy' ? 200 : 100;
    score += (basePts + (isHeadshot ? 75 : 0)) * rankMult;
    player.bulletTime = Math.min(player.maxBulletTime, player.bulletTime + 18);
    player.biomass = Math.min(100, player.biomass + 12);
    player.grenades += 5;
    player.rockets += 5;
    if (!isHeadshot) showBanner('+5 💣  +5 🚀', '#4ade80');

    // Drop glowing Biomass Orb
    const orbMesh = new THREE.Mesh(new THREE.SphereGeometry(0.38, 10, 10), new THREE.MeshBasicMaterial({ color: 0xef4444 }));
    orbMesh.position.set(e.rig.root.position.x, Math.max(0.6, e.rig.root.position.y + 0.6), e.rig.root.position.z);
    scene.add(orbMesh);
    biomassOrbs.push({ mesh: orbMesh, life: 16 });

    // Occasional rotating 3D Painkiller Medkit drop
    if (Math.random() < 0.25) {
      const medMesh = new THREE.Mesh(new THREE.BoxGeometry(0.55, 0.35, 0.42), new THREE.MeshStandardMaterial({ color: 0x38bdf8, emissive: 0x0284c7, emissiveIntensity: 0.7 }));
      medMesh.position.set(e.rig.root.position.x + 0.8, 0.65, e.rig.root.position.z);
      scene.add(medMesh);
      pickups.push({ mesh: medMesh, life: 18 });
    }

    // Ragdoll fall-over death animation!
    e.hpBg.visible = false;
    dyingEnemies.push({ root: e.rig.root, fallDir: (Math.random() < 0.5 ? 1 : -1), life: 1.4 });
    enemies.splice(idx, 1);
  }
}

// ─── COLLISION HELPERS (Player & Full Enemy Environment Collision!) ───────
function resolveBoxCollision(pos, vel, r, h, checkWallrun = false) {
  let onGround = false;
  let touchingWall = false;
  const wallNorm = new THREE.Vector3();

  for (const c of colliders) {
    const inX = pos.x + r > c.minX && pos.x - r < c.maxX;
    const inZ = pos.z + r > c.minZ && pos.z - r < c.maxZ;
    const inY = pos.y + h > c.minY && pos.y < c.maxY;

    if (inX && inZ && inY) {
      const penBottom = (pos.y + h) - c.minY;
      const penTop = c.maxY - pos.y;
      const penLeft = (pos.x + r) - c.minX;
      const penRight = c.maxX - (pos.x - r);
      const penFront = (pos.z + r) - c.minZ;
      const penBack = c.maxZ - (pos.z - r);
      const m = Math.min(penBottom, penTop, penLeft, penRight, penFront, penBack);

      if (m === penTop && vel.y <= 0) {
        pos.y = c.maxY; vel.y = 0; onGround = true;
      } else if (m === penBottom && vel.y > 0) {
        pos.y = c.minY - h; vel.y = 0;
      } else if (m === penLeft) {
        pos.x = c.minX - r; vel.x = 0;
        if (checkWallrun && c.wallrun) { touchingWall = true; wallNorm.set(-1, 0, 0); }
      } else if (m === penRight) {
        pos.x = c.maxX + r; vel.x = 0;
        if (checkWallrun && c.wallrun) { touchingWall = true; wallNorm.set(1, 0, 0); }
      } else if (m === penFront) {
        pos.z = c.minZ - r; vel.z = 0;
        if (checkWallrun && c.wallrun) { touchingWall = true; wallNorm.set(0, 0, -1); }
      } else if (m === penBack) {
        pos.z = c.maxZ + r; vel.z = 0;
        if (checkWallrun && c.wallrun) { touchingWall = true; wallNorm.set(0, 0, 1); }
      }
    }
  }
  return { onGround, touchingWall, wallNorm };
}

// ─── UPDATE & RENDER LOOP ─────────────────────────────────────────────────
function update(rawDt) {
  if (bannerTimer > 0) {
    bannerTimer -= rawDt;
    if (bannerTimer <= 0) bannerEl.classList.remove('show');
  }
  if (muzzleFlashTimer > 0) {
    muzzleFlashTimer -= rawDt;
    if (muzzleFlashTimer <= 0) muzzleLight.intensity = 0;
  }
  if (!running || gameOver || paused) return;

  const wantBT = (keys['shift'] || mouse.rightDown || player.shootdodgeTimer > 0) && player.bulletTime > 1;
  btVignetteEl.classList.toggle('active', wantBT);

  // Bullet Time is now 0.8x slower (0.224x world, 0.464x player)!
  const worldDt = rawDt * (wantBT ? 0.224 : 1.0);
  const playerDt = rawDt * (wantBT ? 0.464 : 1.0);
  animTime += playerDt;

  if (wantBT) player.bulletTime = Math.max(0, player.bulletTime - rawDt * 24);
  else player.bulletTime = Math.min(player.maxBulletTime, player.bulletTime + rawDt * 8);

  if (player.reloadTimer > 0) {
    player.reloadTimer -= playerDt;
    if (player.reloadTimer <= 0) {
      player.ammo = player.maxAmmo;
      showBanner('MAGAZIN VOLL (24)', '#4ade80');
    }
  }

  if (comboTimer > 0) {
    comboTimer -= rawDt;
    if (comboTimer <= 0) combo = 0;
  }

  if (player.fireCooldown > 0) player.fireCooldown -= playerDt;
  if (player.recoil > 0) player.recoil = Math.max(0, player.recoil - playerDt * 2.5);
  if (player.invulnTimer > 0) player.invulnTimer -= rawDt;
  if (player.wallKickLock > 0) player.wallKickLock -= rawDt;
  if (screenShake > 0) screenShake = Math.max(0, screenShake - rawDt * 2.2);

  // Player Movement
  const forward = new THREE.Vector3(-Math.sin(camYaw), 0, -Math.cos(camYaw));
  const right = new THREE.Vector3(Math.cos(camYaw), 0, -Math.sin(camYaw));
  const moveDir = new THREE.Vector3();
  if (keys['w']) moveDir.add(forward);
  if (keys['s']) moveDir.sub(forward);
  if (keys['d']) moveDir.add(right);
  if (keys['a']) moveDir.sub(right);
  if (moveDir.lengthSq() > 0) moveDir.normalize();

  if (player.shootdodgeTimer > 0) {
    player.shootdodgeTimer -= rawDt;
  } else if (player.wallKickLock <= 0) {
    const speed = player.wallRunning ? 15.5 : 11.5;
    player.vel.x += (moveDir.x * speed - player.vel.x) * Math.min(1, playerDt * 12);
    player.vel.z += (moveDir.z * speed - player.vel.z) * Math.min(1, playerDt * 12);
  }

  if (player.wallRunning) player.vel.y = Math.max(-1.6, player.vel.y - 8 * playerDt);
  else player.vel.y -= 32 * playerDt;

  player.pos.addScaledVector(player.vel, playerDt);
  const pCol = resolveBoxCollision(player.pos, player.vel, player.radius, player.height, true);
  player.onGround = pCol.onGround;
  if (player.onGround) { player.jumpsLeft = 2; player.wallRunning = false; }

  if (!player.onGround && pCol.touchingWall && moveDir.lengthSq() > 0.05) {
    if (!player.wallRunning) {
      player.wallRunning = true;
      player.jumpsLeft = 1;
      showBanner('3D WALLRUN!', '#ef4444');
    }
    player.wallNormal.copy(pCol.wallNorm);
  } else {
    player.wallRunning = false;
  }

  // Procedural Player Rig Animation!
  playerRig.root.position.copy(player.pos);
  playerRig.root.rotation.set(0, camYaw + Math.PI, 0);
  const moveSpd = Math.hypot(player.vel.x, player.vel.z);
  const swing = player.onGround ? Math.sin(animTime * 11) * Math.min(1, moveSpd / 10) * 0.65 : 0.35;
  playerRig.leftLeg.rotation.x = swing;
  playerRig.rightLeg.rotation.x = -swing;
  playerRig.pelvis.position.y = 0.92 + Math.sin(animTime * (moveSpd > 1 ? 12 : 2.5)) * (moveSpd > 1 ? 0.05 : 0.02);
  playerRig.leftArm.pivot.rotation.x = -Math.PI / 2.2 - player.recoil;
  playerRig.rightArm.pivot.rotation.x = -Math.PI / 2.2 - player.recoil;
  playerRig.pelvis.rotation.x = player.shootdodgeTimer > 0 ? -1.15 : (player.wallRunning ? 0.2 : 0);

  if (mouse.down) handlePlayerAttack(wantBT);

  // Camera (Tighter TPS + 3D Aim + Wall Pull-In + Recoil Shake)
  const targetFov = wantBT ? 54 : 68;
  camera.fov += (targetFov - camera.fov) * 0.16;
  camera.updateProjectionMatrix();

  const targetRoll = player.wallRunning ? (player.wallNormal.dot(right) * 0.16) : 0;
  camRoll += (targetRoll - camRoll) * 0.14;

  const aimUpFactor = Math.max(0, -camPitch);
  const desiredDist = Math.max(1.85, (wantBT ? 2.55 : 3.8) - aimUpFactor * 1.45);
  const shoulderOffset = right.clone().multiplyScalar(0.95);
  const pivot = player.pos.clone().add(shoulderOffset).add(new THREE.Vector3(0, 1.65, 0));
  const aimDir = new THREE.Vector3(-Math.sin(camYaw) * Math.cos(camPitch), -Math.sin(camPitch), -Math.cos(camYaw) * Math.cos(camPitch)).normalize();

  let safeDist = desiredDist;
  const backDir = aimDir.clone().negate();
  for (let s = 1; s <= 12; s++) {
    const testDist = (s / 12) * desiredDist;
    const tp = pivot.clone().addScaledVector(backDir, testDist);
    if (tp.y < 0.45 || tp.y > HALL_H - 0.5) { safeDist = Math.max(0.9, testDist - 0.35); break; }
    let blocked = false;
    for (const c of colliders) {
      if (tp.x > c.minX - 0.25 && tp.x < c.maxX + 0.25 && tp.y > c.minY - 0.25 && tp.y < c.maxY + 0.25 && tp.z > c.minZ - 0.25 && tp.z < c.maxZ + 0.25) {
        blocked = true; break;
      }
    }
    if (blocked) { safeDist = Math.max(0.9, testDist - 0.35); break; }
  }

  camera.position.copy(pivot).addScaledVector(backDir, safeDist);
  if (screenShake > 0) {
    camera.position.x += (Math.random() - 0.5) * screenShake;
    camera.position.y += (Math.random() - 0.5) * screenShake;
  }
  camera.lookAt(pivot.clone().addScaledVector(aimDir, 22));
  camera.rotateZ(camRoll);

  // Update Enemies (FULL Environment Collision + Gravity + Separation + Animations + LOS!)
  for (let i = 0; i < enemies.length; i++) {
    const e = enemies[i];
    const ep = e.rig.root.position;
    e.hpBg.lookAt(camera.position);

    // Hit flash reset
    if (e.hitFlash > 0) {
      e.hitFlash -= rawDt;
      if (e.rig.bodyMat) e.rig.bodyMat.emissiveIntensity = 1.6;
    } else if (e.rig.bodyMat) {
      e.rig.bodyMat.emissiveIntensity = e.type === 'drone' ? 0.65 : 0.45;
    }

    if (e.stunTimer > 0) {
      e.stunTimer -= worldDt;
      continue;
    }

    const toPlayer = player.pos.clone().sub(ep);
    const flatDist = Math.hypot(toPlayer.x, toPlayer.z);
    toPlayer.y = 0;
    if (toPlayer.lengthSq() > 0) toPlayer.normalize();

    if (e.type === 'drone') {
      if (e.rig.rotors) {
        for (const rm of e.rig.rotors) rm.rotation.y += worldDt * 34;
      } else {
        e.rig.rotorBar.rotation.y += worldDt * 24;
      }
      const spd = 5.4;
      e.vel.x = flatDist > 8 ? toPlayer.x * spd : 0;
      e.vel.z = flatDist > 8 ? toPlayer.z * spd : 0;
      e.vel.y = ((player.pos.y + 6.5) - ep.y) * 1.4;
      ep.addScaledVector(e.vel, worldDt);
      resolveBoxCollision(ep, e.vel, e.radius, e.height, false);
    } else {
      const spd = e.type === 'heavy' ? 3.2 : 4.7;
      e.vel.x = flatDist > 7 ? toPlayer.x * spd : 0;
      e.vel.z = flatDist > 7 ? toPlayer.z * spd : 0;
      e.vel.y -= 28 * worldDt;

      // Enemy-to-enemy separation (no stacking!)
      for (let j = 0; j < enemies.length; j++) {
        if (i === j || enemies[j].type === 'drone') continue;
        const diff = ep.clone().sub(enemies[j].rig.root.position);
        diff.y = 0;
        const d = diff.length();
        if (d > 0.01 && d < 1.8) {
          diff.normalize().multiplyScalar((1.8 - d) * 4);
          e.vel.x += diff.x;
          e.vel.z += diff.z;
        }
      }

      ep.addScaledVector(e.vel, worldDt);
      resolveBoxCollision(ep, e.vel, e.radius, e.height, false);

      // Walk cycle animation for articulated enemy body
      const eMove = Math.hypot(e.vel.x, e.vel.z);
      e.animPhase += worldDt * (eMove > 0.5 ? 9 : 2);
      const ls = eMove > 0.5 ? Math.sin(e.animPhase) * 0.58 : 0;
      e.rig.leftLeg.rotation.x = ls;
      e.rig.rightLeg.rotation.x = -ls;
      e.rig.leftArm.pivot.rotation.x = -Math.PI / 2.4;
      e.rig.rightArm.pivot.rotation.x = -Math.PI / 2.4;
    }

    e.rig.root.lookAt(player.pos.x, ep.y, player.pos.z);

    // Line-of-sight firing (no shooting through marble pillars!)
    e.fireTimer -= worldDt;
    if (e.fireTimer <= 0) {
      const gunPos = ep.clone().add(new THREE.Vector3(0, e.type === 'drone' ? 0 : 1.4, 0));
      const targetPos = player.pos.clone().add(new THREE.Vector3(0, 1.2, 0));
      if (hasLineOfSight(gunPos, targetPos)) {
        e.fireTimer = e.type === 'heavy' ? 1.25 : 1.85;
        spawnBullet(gunPos, targetPos.sub(gunPos).normalize(), false, e.type === 'heavy' ? 14 : 9, 22, 0xfb7185);
      } else {
        e.fireTimer = 0.45;
      }
    }
  }

  // Dying Enemies fall-over ragdoll animation
  for (let i = dyingEnemies.length - 1; i >= 0; i--) {
    const d = dyingEnemies[i];
    d.life -= rawDt;
    d.root.rotation.x = Math.min(Math.PI / 2, d.root.rotation.x + rawDt * 4.5);
    if (d.life <= 0) {
      scene.remove(d.root);
      dyingEnemies.splice(i, 1);
    }
  }

  // Auto-collect Painkiller Medkits
  for (let i = pickups.length - 1; i >= 0; i--) {
    const pk = pickups[i];
    pk.life -= worldDt;
    pk.mesh.rotation.y += rawDt * 2.5;
    if (pk.mesh.position.distanceTo(player.pos) < 2.2) {
      player.painkillers++;
      sfx.heal();
      showBanner('+1 PAINKILLER 💊', '#38bdf8');
      scene.remove(pk.mesh);
      pickups.splice(i, 1);
    } else if (pk.life <= 0) {
      scene.remove(pk.mesh);
      pickups.splice(i, 1);
    }
  }

  // Bullets
  for (let i = bullets.length - 1; i >= 0; i--) {
    const b = bullets[i];
    const bDt = b.fromPlayer ? playerDt : worldDt;
    b.mesh.position.addScaledVector(b.vel, bDt);
    b.life -= bDt;

    b.rippleTimer -= bDt;
    if (b.rippleTimer <= 0) {
      b.rippleTimer = wantBT ? 0.025 : 0.04;
      spawnBulletRipple(b.mesh.position.clone().addScaledVector(b.dir, -0.35), b.dir, b.fromPlayer);
    }

    if (b.life <= 0 || b.mesh.position.y < 0) {
      scene.remove(b.mesh); bullets.splice(i, 1); continue;
    }

    let hitEnv = false;
    for (const c of colliders) {
      const bp = b.mesh.position;
      if (bp.x >= c.minX && bp.x <= c.maxX && bp.y >= c.minY && bp.y <= c.maxY && bp.z >= c.minZ && bp.z <= c.maxZ) {
        const normal = getHitNormal(bp, c);
        const isMarble = c.isMarble || c.wallrun;
        spawnBulletHole(bp, normal, isMarble);
        spawnDebris(bp, normal, isMarble);
        hitEnv = true;
        break;
      }
    }
    if (hitEnv) { scene.remove(b.mesh); bullets.splice(i, 1); continue; }

    if (b.fromPlayer) {
      const headPos = new THREE.Vector3();
      for (let j = enemies.length - 1; j >= 0; j--) {
        const e = enemies[j];
        if (e.rig.headMesh) {
          e.rig.headMesh.getWorldPosition(headPos);
          if (b.mesh.position.distanceTo(headPos) < 0.62) {
            damageEnemy(j, Math.round(b.dmg * 2.5), true);
            scene.remove(b.mesh); bullets.splice(i, 1); break;
          }
        }
        const torsoPos = e.rig.root.position.clone().add(new THREE.Vector3(0, e.type === 'drone' ? 0 : 1.15, 0));
        if (b.mesh.position.distanceTo(torsoPos) < 1.1) {
          damageEnemy(j, b.dmg, false);
          scene.remove(b.mesh); bullets.splice(i, 1); break;
        }
      }
    } else if (player.invulnTimer <= 0) {
      const pCenter = player.pos.clone().add(new THREE.Vector3(0, 1.1, 0));
      if (b.mesh.position.distanceTo(pCenter) < 0.92) {
        player.hp -= b.dmg;
        player.invulnTimer = 0.25;
        screenShake = 0.28;
        hitVignetteEl.classList.add('active');
        setTimeout(() => hitVignetteEl.classList.remove('active'), 160);
        sfx.hit();
        scene.remove(b.mesh); bullets.splice(i, 1);
        if (player.hp <= 0) { player.hp = 0; triggerGameOver(); return; }
      }
    }
  }

  // Update Rockets (smoke trails + AoE explosion!)
  for (let i = rockets.length - 1; i >= 0; i--) {
    const r = rockets[i];
    r.mesh.position.addScaledVector(r.vel, worldDt);
    r.life -= worldDt;
    r.smokeTimer -= worldDt;
    if (r.smokeTimer <= 0) {
      r.smokeTimer = 0.03;
      spawnBulletRipple(r.mesh.position.clone().addScaledVector(r.dir, -0.6), r.dir, false);
    }

    let boom = r.life <= 0 || r.mesh.position.y < 0.15;
    if (!boom) {
      for (const c of colliders) {
        const rp = r.mesh.position;
        if (rp.x >= c.minX && rp.x <= c.maxX && rp.y >= c.minY && rp.y <= c.maxY && rp.z >= c.minZ && rp.z <= c.maxZ) {
          boom = true; break;
        }
      }
    }
    if (!boom) {
      for (const e of enemies) {
        if (r.mesh.position.distanceTo(e.rig.root.position.clone().add(new THREE.Vector3(0, 1.1, 0))) < 1.55) {
          boom = true; break;
        }
      }
    }
    if (boom) {
      const pos = r.mesh.position.clone();
      scene.remove(r.mesh);
      rockets.splice(i, 1);
      triggerExplosion(pos, 5.0, 210, 'ROCKET BOOM! 🚀');
    }
  }

  // Update Landshark Sticky (races across floor to nearest enemy & plants a live sticky grenade!)
  for (let i = landSharks.length - 1; i >= 0; i--) {
    const ls = landSharks[i];
    ls.life -= worldDt;
    let target = null, bestD = 999;
    for (const e of enemies) {
      if (e.type === 'drone') continue;
      const d = e.rig.root.position.distanceTo(ls.mesh.position);
      if (d < bestD) { bestD = d; target = e; }
    }
    if (target) {
      const to = target.rig.root.position.clone().sub(ls.mesh.position);
      to.y = 0;
      if (to.lengthSq() > 0.01) ls.dir.lerp(to.normalize(), Math.min(1, worldDt * 7.5)).normalize();
    }
    ls.mesh.position.addScaledVector(ls.dir, 18.0 * worldDt);
    ls.mesh.position.y = 0.05 + Math.sin(ls.life * 22) * 0.06;
    ls.mesh.rotation.y = Math.atan2(ls.dir.x, ls.dir.z);
    if (ls.life <= 0 || bestD < 1.55) {
      const p = ls.mesh.position.clone();
      scene.remove(ls.mesh);
      landSharks.splice(i, 1);
      // Plant a live sticky grenade (no bite damage!)
      const sm = new THREE.Mesh(new THREE.SphereGeometry(0.18, 10, 10), new THREE.MeshStandardMaterial({ color: 0x22c55e, emissive: 0xef4444, emissiveIntensity: 0.9 }));
      sm.position.set(p.x, 0.25, p.z);
      scene.add(sm);
      grenades.push({ mesh: sm, vel: new THREE.Vector3(0, 0, 0), fuse: 1.6 });
      showBanner('STICKY PLATZIERT!', '#4ade80');
    }
  }

  // Update Grenades (bouncing physics + fuse + AoE explosion!)
  for (let i = grenades.length - 1; i >= 0; i--) {
    const g = grenades[i];
    g.fuse -= worldDt;
    g.vel.y -= 26 * worldDt;
    g.mesh.position.addScaledVector(g.vel, worldDt);
    g.mesh.rotation.x += 9 * worldDt;
    g.mesh.rotation.z += 7 * worldDt;

    if (g.mesh.position.y < 0.25 && g.vel.y < 0) {
      g.mesh.position.y = 0.25;
      g.vel.y *= -0.5;
      g.vel.x *= 0.72;
      g.vel.z *= 0.72;
    }

    let hitEnemy = false;
    for (const e of enemies) {
      if (g.mesh.position.distanceTo(e.rig.root.position.clone().add(new THREE.Vector3(0, 1.1, 0))) < 1.4) {
        hitEnemy = true; break;
      }
    }
    if (g.fuse <= 0 || hitEnemy) {
      const pos = g.mesh.position.clone();
      scene.remove(g.mesh);
      grenades.splice(i, 1);
      triggerExplosion(pos, 9.5, 190, 'GRANATE BOOM! 💣');
    }
  }

  // Orbs & Effects
  for (let i = biomassOrbs.length - 1; i >= 0; i--) {
    biomassOrbs[i].life -= worldDt;
    biomassOrbs[i].mesh.rotation.y += rawDt * 3;
    if (biomassOrbs[i].life <= 0) { scene.remove(biomassOrbs[i].mesh); biomassOrbs.splice(i, 1); }
  }

  for (let i = effects.length - 1; i >= 0; i--) {
    const ef = effects[i];
    if (ef.debris) {
      ef.life -= worldDt;
      ef.vel.y -= 20 * worldDt;
      ef.mesh.position.addScaledVector(ef.vel, worldDt);
      if (ef.spin) { ef.mesh.rotation.x += ef.spin.x * worldDt; ef.mesh.rotation.y += ef.spin.y * worldDt; }
      if (ef.mesh.position.y < 0.1 && ef.vel.y < 0) {
        ef.mesh.position.y = 0.1; ef.vel.y *= -0.38; ef.vel.x *= 0.65; ef.vel.z *= 0.65;
      }
      ef.mesh.material.opacity = Math.min(1, (ef.life / ef.maxLife) * 1.4);
    } else if (ef.ripple) {
      ef.life -= worldDt;
      const t = 1 - Math.max(0, ef.life / ef.maxLife);
      ef.mesh.scale.set(1 + t * ef.maxScale, 1 + t * ef.maxScale, 1);
      ef.mesh.material.opacity = (1 - t) * 0.58;
    } else {
      ef.life -= rawDt;
      const t = 1 - Math.max(0, ef.life / ef.maxLife);
      ef.mesh.scale.set(1 + t * ef.maxScale, 1 + t * ef.maxScale, 1);
      ef.mesh.material.opacity = 1 - t;
    }
    if (ef.life <= 0) { scene.remove(ef.mesh); effects.splice(i, 1); }
  }

  const rPos = dustGeo.attributes.position.array;
  for (let i = 0; i < dustCount; i++) {
    rPos[i * 3 + 1] -= 0.7 * worldDt;
    if (rPos[i * 3 + 1] < 0.2) rPos[i * 3 + 1] = HALL_H - 1;
  }
  dustGeo.attributes.position.needsUpdate = true;

  if (enemies.length === 0) {
    waveCooldown += rawDt;
    if (waveCooldown > 2.0) { wave++; waveCooldown = 0; spawnWave(wave); }
  }

  updateHUD();
  drawRadar();
}

function drawRadar() {
  const rw = radarCanvas.width, rh = radarCanvas.height;
  radarCtx.clearRect(0, 0, rw, rh);
  radarCtx.fillStyle = 'rgba(8, 16, 13, 0.9)';
  radarCtx.fillRect(0, 0, rw, rh);

  const sx = rw / HALL_W;
  const sz = rh / HALL_L;
  const toRx = (x) => (x + HALL_W / 2) * sx;
  const toRy = (z) => (z + HALL_L / 2) * sz;

  // Marble pillars
  radarCtx.fillStyle = 'rgba(167, 243, 208, 0.35)';
  for (const cz of colZPositions) {
    for (const cx of [-9.5, 9.5]) {
      radarCtx.fillRect(toRx(cx) - 2, toRy(cz) - 2, 4, 4);
    }
  }

  // Biomass Orbs
  radarCtx.fillStyle = '#f43f5e';
  for (const o of biomassOrbs) {
    radarCtx.fillRect(toRx(o.mesh.position.x) - 2, toRy(o.mesh.position.z) - 2, 4, 4);
  }

  // Enemies
  for (const e of enemies) {
    radarCtx.fillStyle = e.type === 'drone' ? '#facc15' : e.type === 'heavy' ? '#f97316' : '#ef4444';
    radarCtx.beginPath();
    radarCtx.arc(toRx(e.rig.root.position.x), toRy(e.rig.root.position.z), 3, 0, Math.PI * 2);
    radarCtx.fill();
  }

  // Player + facing arrow
  const px = toRx(player.pos.x), py = toRy(player.pos.z);
  radarCtx.fillStyle = '#38bdf8';
  radarCtx.beginPath();
  radarCtx.arc(px, py, 3.5, 0, Math.PI * 2);
  radarCtx.fill();
  radarCtx.strokeStyle = '#38bdf8';
  radarCtx.lineWidth = 1.5;
  radarCtx.beginPath();
  radarCtx.moveTo(px, py);
  radarCtx.lineTo(px - Math.sin(camYaw) * 10, py - Math.cos(camYaw) * 10);
  radarCtx.stroke();
}

function triggerGameOver() {
  gameOver = true;
  running = false;
  document.exitPointerLock?.();
  try {
    const best = Math.max(score, Number(localStorage.getItem('blacklight_best_score') || 0));
    localStorage.setItem('blacklight_best_score', String(best));
    document.getElementById('overlayDesc').innerHTML =
      `Du hast bis <strong>Welle ${wave}</strong> überlebt · <strong>${score} Punkte</strong> · <strong>${headshots} Headshots</strong> · Highscore: <strong>${best}</strong>.`;
  } catch {
    document.getElementById('overlayDesc').innerHTML =
      `Du hast bis <strong>Welle ${wave}</strong> überlebt · <strong>${score} Punkte</strong> · <strong>${headshots} Headshots</strong>.`;
  }
  updateHUD();
  document.getElementById('overlayTitle').textContent = 'SYSTEM TERMINIERT';
  document.getElementById('startBtn').textContent = '🔄 NEUER 3D EINSATZ';
  overlayEl.classList.add('active');
}

function updateHUD() {
  const hpPct = Math.max(0, Math.min(1, player.hp / player.maxHp));
  const hpBarEl = document.getElementById('hpBar');
  hpBarEl.style.width = `${hpPct * 100}%`;
  const hc = hpColorForPct(hpPct);
  hpBarEl.style.background = `rgb(${Math.round(hc.r * 255)}, ${Math.round(hc.g * 255)}, ${Math.round(hc.b * 255)})`;
  document.getElementById('hpText').textContent = `${Math.ceil(player.hp)} / ${player.maxHp}`;
  document.getElementById('btBar').style.width = `${(player.bulletTime / player.maxBulletTime) * 100}%`;
  document.getElementById('btText').textContent = `${Math.round(player.bulletTime)}%`;
  document.getElementById('bioBar').style.width = `${player.biomass}%`;
  document.getElementById('bioText').textContent = `${Math.round(player.biomass)}%`;
  document.getElementById('ammoText').textContent = player.reloadTimer > 0 ? 'RELOAD' : `${player.ammo} / ${player.maxAmmo}`;
  document.getElementById('rocketsCount').textContent = player.rockets;
  document.getElementById('grenadesCount').textContent = player.grenades;
  document.getElementById('painkillersCount').textContent = player.painkillers;
  document.getElementById('waveText').textContent = wave;
  document.getElementById('scoreText').textContent = score;

  comboBoxEl.classList.toggle('active', combo >= 2);
  comboCountEl.textContent = combo;
  comboRankEl.textContent = getComboRank(combo);
}

function animate(now) {
  const rawDt = Math.min(0.05, (now - lastTime) / 1000);
  const dt = rawDt * GAME_SPEED;
  lastTime = now;
  if (debugVisible && debugEl && rawDt > 0) {
    debugEl.textContent = `DEBUG [F3] · FPS: ${Math.round(1 / rawDt)} · Map: ${currentMap.toUpperCase()} · Welle: ${wave} · Gegner: ${enemies.length}`;
  }
  update(dt);
  renderer.render(scene, camera);
  requestAnimationFrame(animate);
}
window.applyMapTheme = applyMapTheme;
requestAnimationFrame(animate);
