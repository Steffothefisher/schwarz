# Schwarz — Addons Integration Roadmap (4 neue Plugins)

Stand: **2026-12-27**

## Übersicht & Priorität
| # | Plugin | Größe / Typ | Ziel in **Schwarz** | Release-Export | Empfehlung |
|---|---|---|---|---|---|
| **A1** | **`gdUnit4` `6.2.0`** | `0.4 MB`, GDScript | Automatisierte Regression-Tests (Restart, Hitbox, Waffen-QA, Balkon-Treppen, Wave-50-FPS) | ❌ ausschließen (`export_presets.cfg`) | **Sofort einbinden** |
| **A2** | **`Terrain3D` `1.1.0`** | `43.5 MB`, GDExtension | Echtes sculpted 3D-Terrain für Außenmaps (`forest`, später `castle`) | ✅ nur wenn aktiv genutzt | **Isolierter `forest`-Vergleich** |
| **A3** | **`GodotRL` `0.2.1`** | `2.0 MB`, `2.988` Dateien | Reinforcement-Learning-Bots für `ai_arena` (getrennt von `Enemy.gd`) | ❌ ausschließen | **Nur `ai_arena`-Branch/Test** |
| **A4** | **`godot-orchestrator` `v2.5`** | `61.0 MB`, GDExtension (`>= 4.7`) | Visual Scripting (Blueprints) | ❌ ausschließen | **Nicht einbinden** *(optional isoliert testen)* |

---

## Phasenplan (pro Plugin: Isolierter Test → Vorher/Nachher → Embedding → Nachtest)

### A1 — `gdUnit4` `6.2.0` (Test-Suite)
1. **Isoliert extrahieren:** `gdUnit4-6.2.0/addons/gdUnit4` → `res://addons/gdUnit4/` (in `export_presets.cfg` ausschließen → **`0 MB` Export-Mehrgewicht**).
2. **Isolierter Test (`res://test/test_schwarz_core.gd`):**
   - `test_clean_restart()` (Granate, Tod/Ragdoll, zerstörter Prop → `0` Leaks nach `start_game()`)
   - `test_balcony_stairs()` (`6/6` Gegner erreichen `y >= 6.0`)
   - `test_lobby_destructibles()` (`50` zerstörbare Objekte, `PROP_TEST`)
   - `test_headshot_hitbox()` (`0.00–0.08 m` = Hit, `0.30 m+` = Miss)
3. **Vorher / Nachher:**
   - **Vorher:** 5 lose Einmal-Skripte in `tools/` ohne einheitlichen Runner.
   - **Nachher:** 1 Befehl → kompletter grüner Test-Report (`PASS/FAIL`, Screenshot-Log `screens/gdunit_report.png`).
4. **Embedding & Nachtest:** `addons/gdUnit4/*` & `test/*` in `export_presets.cfg` excluden; `build/Schwarz.exe`-Größe identisch verifizieren.

### A2 — `Terrain3D` `1.1.0` (Außenmap `forest`)
1. **Vorher-Screenshot zuerst:** Aktuelle `forest`-Map aus `Main.tscn` aufnehmen (`screens/forest_before_terrain3d.png`) + FPS / Draw-Calls / VRAM / EXE-Größe loggen.
2. **Isolierter Test (`scenes/Terrain3DTest.tscn`):**
   - `Terrain3D`-Hügel, Waldweg, Triplanar-Textur, Bäume aus `LevelBuilder.gd`.
   - Nachher-Screenshot (`screens/terrain3d_isolated_after.png`) + FPS-Vergleich.
3. **Embedding (nur bei visuellem Gewinn):**
   - Nur in `LevelBuilder.gd` für `"forest"` (und optional `"castle"`) einbinden.
   - Alle Indoor-Maps (`lobby`, `cave`, `cellar`, `subway`, `disco`, `spiral`) bleiben unberührt.
4. **Nachtest (echtes Spiel):**
   - `screens/forest_after_terrain3d.png` (echter Spieler in `Main.tscn`)
   - `wave_50_test` / `forest`-FPS ≥ `100 FPS`
   - EXE-Größen-Delta dokumentieren (`+~43 MB` erwartet).

### A3 — `GodotRL` `0.2.1` (`ai_arena` Experiment)
1. **Vorher-Snapshot:** Aktuelle `ai_arena` (`TeamConfig`/`ArenaBot`) — Screenshot + 10 s Bot-Match-Log (`kills`, `damage`, `fps`).
2. **Isolierter Test (`scenes/RlArenaTest.tscn`):**
   - Minimal-Trainingsszene (1v1 Bot mit Observation/Action-Space).
   - **Achtung:** `2.988` Dateien verlangsamen den Editor-Scan deutlich → erst testen, wenn `ai_arena`-RL wirklich gewünscht ist.
3. **Embedding & Nachtest:**
   - Trainiertes Modell als separates Brain neben `ai_brains/team_blue.gd` / `team_red.gd`.
   - Vorher/Nachher-Match (skripted vs. RL-Bot).

### A4 — `godot-orchestrator` `v2.5` (Visual Scripting)
- **Status:** Bewusst **zurückgestellt**.
- **Begründung:** Reines Blueprint-Plugin (`61 MB` GDExtension), bietet gegenüber unserem schnellen GDScript-Workflow keinen spielbaren Mehrwert.
- **Falls gewünscht:** Nur in einer Wegwerf-Testszene `scenes/OrchestratorTest.tscn` prüfen und nicht im Hauptspiel einbinden.

---

## Empfohlene Reihenfolge
1. **A1 (`gdUnit4`)** — sofort einbinden (`0.4 MB`, `0 MB` im Release-Build, fängt echte Bugs sofort ab).
2. **A2 (`Terrain3D`)** — Vorher-Screenshot von `forest` + isolierte Testszene + direkter Vergleich.
3. **A3 (`GodotRL`)** — nur falls du wirklich RL-Bots in `ai_arena` trainieren willst.
4. **A4 (`Orchestrator`)** — überspringen.
