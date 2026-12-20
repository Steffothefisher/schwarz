# Schwarz (Godot 4.8 Vulkan Forward+)

3D Third-Person Shooter in **Godot 4.8** mit **Jolt Physics**, SSR/SSAO/SSIL/SDFGI, zerstörbaren Marmorsäulen (16 × 20 × 5-%-Klumpen), artikulierten Active-Ragdolls, 5-Teile-Dismemberment, Half-Life: Alyx Squad-KI, Sniper Headshot Bullet-Cam, Nailgun Wall-Pinning und 10 Deep-House/Techno-Tracks.

## Download & Spielen (ohne Godot)
- **Windows (.exe):** Auf GitHub unter **Releases** → **`Schwarz-Windows.zip`** herunterladen, entpacken und **`Schwarz.exe`** starten (kein Godot nötig!).
- **Browser (Three.js v2 Prototyp):** Liegt unter [`web/`](web/index.html) und wird über `.github/workflows/pages.yml` für GitHub Pages bereitgestellt *(früherer Browser-Prototyp ohne `Soldier.glb`, Schloss-Map, Red Robots und die 22-Waffen-Erweiterungen der Godot-Version)*.
- Neue Releases werden automatisch per GitHub Actions (`.github/workflows/release.yml`) gebaut, sobald ein Tag wie `v1.0.0` gepusht wird.

## Start (für Entwickler mit Godot 4.8+)
- **Option 1:** Einfach `project.godot` in **Godot 4.8+** öffnen und `F5` drücken.
- **Option 2 (Windows):** `start_godot.cmd` starten (sucht Godot automatisch im `PATH`, neben dem Projektordner oder über `%GODOT_BIN%`).

## Steuerung
- **WASD** — Bewegen
- **Strg** — Zipline / Grapple (`Space` = Vault-Sprung)
- **Space (×2)** — Sprung / Double-Jump / Wallrun / Wall-Kick + horizontaler Hechtsprung
- **Shift / RMB** — Bullet-Time (bzw. Sniper-Scope bei `[7]`)
- **P** — Unendlich Bullet-Time (Toggle)
- **O** — Dauerfeuer ohne Nachladen (Toggle)
- **E** — Shootdodge (360°-Aiming)
- **F** — Gun-Fu Kick / Finisher
- **T** — Waffenwurf (lädt sofort nach)
- **MMB / G** — Granate
- **1–8** — Dual Pistols / MG / Wurfmesser / Boomerang / Molotov / Rocket / Sniper (Wallbang + Bullet-Cam) / Nailgun (Wall-Pinning)
- **N / M** — Nächster Deep-House/Techno-Track / Musik Mute
- **B** — Bodycam-Post-Processing-Shader (Toggle)
- **H** — Painkiller (+35 HP)
- **ESC** — Pause-Menü inkl. Sandbox-Mutatoren (Schwerkraft, Base-Speed, Zerstörung, Maus-Sensitivity)
