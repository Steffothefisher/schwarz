# Schwarz (Godot 4.8 Vulkan Forward+)

3D Third-Person Shooter in **Godot 4.8** mit **Jolt Physics**, SSR/SSAO/SSIL/SDFGI, zerstörbaren Marmorsäulen, **1:1-Jolt-Artikulierten-Ragdolls** (`SoldierRagdollRig`), 12 extrahierten Gliedmaßen-Meshes, **31 Waffen**, zweiringigem **Waffenrad**, 14 Killer/Monster-Skins + **`MONSTER-TEST`**-Arena, Sniper Headshot Bullet-Cam, Nailgun Wall-Pinning und 10 Metal/Techno-Tracks.

## Download & Spielen (ohne Godot)
- **Windows (.exe):** Auf GitHub unter **Releases** → **`Schwarz-Windows.zip`** herunterladen, entpacken und **`Schwarz.exe`** starten (kein Godot nötig!).
- **Browser (Three.js v2 Prototyp):** Liegt unter [`web/`](web/index.html) und wird über `.github/workflows/pages.yml` für GitHub Pages bereitgestellt.
- Neue Releases werden automatisch per GitHub Actions (`.github/workflows/release.yml`) gebaut, sobald ein Tag wie `v1.0.0` gepusht wird.

## Start (für Entwickler mit Godot 4.8+)
- **Option 1:** Einfach `project.godot` in **Godot 4.8+** öffnen und `F5` drücken.
- **Option 2 (Windows):** `start_schwarz.cmd` starten (sucht Godot automatisch im `PATH`, neben dem Projektordner oder über `%GODOT_BIN%`).

## Steuerung
- **WASD** — Bewegen
- **C / Controller `View/Back`** — Zweiringiges radiales **Waffenrad** (pausiert das Spiel, frei umbelegbar)
- **E** — Granate
- **MMB** — Zipline / Grapple (`Space` = Vault-Sprung)
- **G** — Shootdodge (360°-Aiming)
- **Space (×2)** — Sprung / Double-Jump / Wallrun / Wall-Kick + horizontaler Hechtsprung
- **Shift / RMB** — Bullet-Time (bzw. Sniper-Scope bei `[7]`)
- **P** — Unendlich Bullet-Time (Toggle, im Startmenü per Checkbox default ON)
- **O** — Dauerfeuer ohne Nachladen (Toggle)
- **F** — Gun-Fu Kick / Finisher
- **T** — Waffenwurf (lädt sofort nach)
- **1–9 / Mausrad / Waffenrad** — **31 Waffen** (Melee & Force, Sidearms, Auto, Precision & Tech, Bows & Thrown, Explosive & Special)
- **N / M** — Nächster Metal/Techno-Track / Musik Mute
- **B** — Bodycam-Post-Processing-Shader (Toggle)
- **H** — Painkiller (+35 HP)
- **ESC** — Pause-Menü inkl. Sandbox-Mutatoren (Schwerkraft, Base-Speed, Zerstörung, Maus-Sensitivity)

## Maps (Auswahl über `MAP: ▾` im Startmenü)
- Lobby, Warehouse, Castle, Cave, Forest, City, Cellar, Subway, Disco, Dust2, Spiral Tower, AI Arena 20v20, Random Map & **`MONSTER-TEST`** (Showcase-Arena mit allen 14 neuen Killer- & Monster-Skins).
