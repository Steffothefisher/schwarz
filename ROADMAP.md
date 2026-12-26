# Schwarz — Roadmap (Nummeriert)

Stand: **2026-12-26**

## 1. Neue Gegner-Skins (Killer & Monster) — ✅ ERLEDIGT
- [x] **1.1** **„Dicker Bauch“-Verformung fixen** — volles Skeleton-`global_rest`-Retargeting in `Enemy.gd:_get_remapped_lib()`.
- [x] **1.2** **Weißes Aufblitzen (`hit_flash`) bei Treffern wieder entfernen** — `hit_flash = 0.0` und Emission auf Basiswert (`0.16`).
- [x] **1.3** **Rollen & Waffen sauber zuweisen** — Monster als Nahkampf-`rusher` (ohne Waffe); Killer mit echten Waffen am `mixamorig_RightHand`-Bone.
- [x] **1.4** **Pro-Skin-Skalierung & Hitbox-Höhe** — exakte `CUSTOM_MODEL_SCALES`-Tabelle für alle 14 Skins (`0.375–0.475`).
- [x] **1.5** **Eigene Köpfe / Gliedmaßen (oder Ragdoll-only)** — bei `custom_model_path != ""` keine `soldier_head.res`/`soldier_*.res` mehr.
- [x] **1.6** **`MONSTER-TEST`-Arena polieren** — dunklerer Bodenkontrast, 3 Deckungsblöcke, Decke, Lane-Strips + dynamischer Radar-Name `MONSTER-TEST`.
- [x] **1.7** **Blickrichtung der neuen Skins korrigieren** — `cmodel.rotation_degrees.y = 180.0` + vollständiges `global_rest`-Retargeting (alle 14 stehen gerade & schauen direkt zum Spieler).
- [x] **1.8** **Köpfe verkleinern (-15 %)** — `mixamorig_Head` bei allen humanoiden Gegnern/Skins auf `0.85` skaliert.

## 2. Combat, Treffer- & Ragdoll-Feinschliff
- [x] **2.1** **Sniper-Sound überarbeiten** — `sniper` (`+5.5 dB`) & `sniper_headshot` (`+3.0 dB`) in `AudioSFX.gd` deutlich druckvoller abgemischt.
- [x] **2.2** **Körperteile-Abtrennung & `Enemy.gd`-Timing** — 5/5 Headless-Tests PASS (`Soldier`, Knife-Headshot, Explosive-Crossbow-Gib, Killer-Headshot, Monster-Gib). Bugfix: `Main.gd:register_ragdoll()` / `ragdolls` auf `Array[Node3D]` umgestellt + `Gravity Gun`/Bowling-Loop abgesichert.
- [x] **2.3** **Gegner-Animation vs. Movespeed (Moonwalking)** — clip-spezifische `ref_spd` in `Enemy.gd` (`sprint=5.6`, `jog/Run=3.8`, `strafe=3.1`, `crouch=1.6`), künstlichen `flank_boost` entfernt, `clampf(0.25, 1.85)` + weiches `lerpf`.
- [x] **2.4** **Gegner-Verhalten im Ducken & Nachladen** — geduckte Gegner langsamer (`0.42×`), beim Nachladen stehen bleiben.
- **2.5** **Explosions-/KI-Fairness (aus Rollback prüfen)** — Warnschuss beim Erstkontakt, Aim-Einpendelzeit (`aim_focus`), 130°-Sichtkegel-FOV (nur wenn gewünscht).

## 3. Audio, UI & Realismus
- [x] **3.1** **Sprung-Sounds ersetzen** — reale WAVs (`jump_tactical.wav`, `double_jump_tactical.wav`, `wall_kick_tactical.wav`) von `-14 dB` auf `-4.5 dB` angehoben.
- [x] **3.2** **Feuer-Treffer-Audio** — `fire_damage.wav` (`fire_sizzle`) in `AudioSFX.gd` wieder aktiviert (`-8 dB`, `180 ms` Rate-Limit).
- [x] **3.3** **Map-Reverb-Presets** — `AudioSFX.set_map_reverb(lvl)` in `AudioSFX.gd` + Aufruf in `Main.gd:_load_level_geometry()` (Cave/Cellar/Subway hallig, Forest/City/Dust2 trocken, Monster-Test Studio).
- [x] **3.4** **Echter Rückstoß (Muzzle Climb)** — `cam_pivot.rotation.x = cam_pitch + recoil * 0.032` in `Player.gd`.
- **3.5** **Foot IK auf Rampen & Treppen** — für Spiral-Tower und Schloss-Rampen.

## 4. Aufräumen, Doku & Release
- [x] **4.1** **`README.md` aktualisieren** — neue Steuerung (`C` / `View/Back` Waffenrad, `E` Granate, `MMB` Zipline, `G` Shootdodge, 31 Waffen, `MONSTER-TEST`).
- [x] **4.2** **Export-Excludes bereinigen** — `release_kit/*` & `build/web/index*.import` in `export_presets.cfg` ausgeschlossen. *(Hinweis: `harpoon` wird noch per `KEY_0` genutzt.)*
- [x] **4.3** **Build & Assets verschlankt** — `anim_qa/*`, `screens/*`, `tools/*`, `enemy_dump.txt`, `*.md` aus Export ausgeschlossen + `assets/weapons/fc/*.scn`-Texturen auf `512×512` komprimiert (`696,0 MB → 63,0 MB`). `build/Schwarz.exe`: **`1.223,0 MB → 578,2 MB`** (−53 %)!
- [x] **4.4** **Neue `build/Schwarz.exe` exportiert** — Release-Export (`EXPORT_EXIT=0`) in `build/Schwarz.exe` (Commit/Push auf Wunsch als Nächstes).

## 5. Godot Plugins & Assets
- **5.1** **Vefects Free Blood VFX** — https://store.godotengine.org/asset/vefects/free-blood-vfx/ (Blut-Spritzer & Impact-VFX ersetzen/aufwerten)
- **5.2** **Godot Foundation Decals Demo** — https://store.godotengine.org/asset/godot-foundation/decals-demo/ (saubere Einschusslöcher, Blutlachen & Boden-Decals)
- **5.3** **GGJay Water** — https://store.godotengine.org/asset/ggjay/water/ (Wasser-Shader / Pfützen für Arena- & Map-Atmosphäre)
- **5.4** **Vefects Trails VFX** — https://store.godotengine.org/asset/vefects/trails-vfx/ (Guntrails / Projektil-Schweife)
- **5.5** **Vefects Stylized Fire VFX** — https://store.godotengine.org/asset/vefects/stylized-fire-vfx/ (Flammenwerfer, Molotov & Feuer-Effekte)

---

## Bereits erledigt & aktiv im aktuellen Stand
- Zweiringiges radiales **Waffenrad** (`C` / `View/Back`, Pause, Rebind)
- **1:1-Jolt-Ragdoll** (`SoldierRagdollRig`, **100/100 PASS**, `0` Warnings) + `hidden_bones`-Fix (kein Doppelkopf mehr)
- **12 echte `Soldier.glb`-Gliedmaßen** extrahiert (`assets/models/limbs/*.res`)
- **Explosive Crossbow**: direkter Treffer zerlegt Gegner langsam in Einzelteile (`gib_into_pieces`)
- **Sticky Grenade**: normales `frag_grenade.scn` mit `30 %` grünem Glow, `40 %` kürzere Zündzeit (auch Sticky Shark & Sticky Bow), **kein Rauch**, **75 % Blitz-Intensität** für alle Explosionen, Nebel-Decay **`0.5 s`**
- **Wurfmesser**: `+4°`-Loft, `overhand_throw` (Option 3: `1.6×` / `0.14 s` Release) für alle 6 Wurfwaffen, einheitlicher Startpunkt **`_get_throw_origin()`** an der rechten Hand, Messer bleibt im Kopf/Gliedmaß stecken, kein Hubschrauber-Spin in der Headshot-Cam
- **Startmenü entschlackt**: `MAP: ▾`-Submenü + `UNLIMITED BT`-Checkbox (Default ON), `MONSTER-TEST` Map mit allen 14 neuen Skins
- **Bodycam**: roter Text & gelbes Combo-Label ausgeblendet, Wackeln nur noch bei Bewegung
- **Ducken-Schusshöhe** (`1.48 → 0.96 m`) & **`mg` / `heavy_mg` Laufmündung** vorgeschoben
- **Blut**: dunkelrot (kein weißes Spiegel-Blitzen), Spritzer halbiert (`20` Body / `38` Headshot)
- **Ricochet-SFX**: `-50 %` leiser (`-18 dB`)
- **Headshot- & Körper-Hitbox** realistisch verengt
- **Obstacle-/Neon-Glow** halbiert (`0.95` / `1.1` / `1.35`)
