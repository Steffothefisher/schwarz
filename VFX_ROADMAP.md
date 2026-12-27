# Schwarz — VFX Plugin Integration Roadmap

Stand: **2026-12-26**

## Installierte Pakete (sauber extrahiert & importiert)
| # | Plugin / Asset | Pfad im Projekt | Status |
|---|---|---|---|
| **1** | **Vefects Free Blood VFX** (v1.0.4) | `res://Vefects/Free Blood VFX/` | ✅ importiert |
| **2** | **Vefects Stylized Fire VFX** (v1.0.4) | `res://Vefects/Stylized Fire/` | ✅ importiert |
| **3** | **Godot Foundation 3D Decals** | `res://decals/` | ✅ importiert |

## Phasenplan (Vorher → Isolierter Test → Integration → Nachtest)
- [x] **P1 — Assets importieren & isoliert prüfen**
  - Alle 3 ZIPs ohne Demo-Müll extrahiert, `0` Import-Fehler.
  - Einzelszene `scenes/VfxTest.tscn` (`[1]` Blood, `[2]` Fire, `[3]` Decals).
- [ ] **P2 — Einheitliche Vorher/Nachher-Vergleichsszene (`scenes/VfxCompareTest.tscn`)**
  - Eine einzige Szene zeigt **alle 3 Effekte gleichzeitig**:
    - Links (`VORHER`): Aktuelles Schwarz-Blut (einfache Partikel), aktuelles einfaches Feuer-Mesh, flache Quad-Blutlache.
    - Rechts (`NACHHER`): Vefects Blood-Burst & Splatter, Vefects Stylized Fire, echte `Decal`-Nodes auf Boden & Wand.
  - Exportiert beschriftetes Vergleichsbild: `screens/vfx_compare_before_after.png`.
  - Misst FPS / Draw-Calls / Primitives / VRAM für alle 3 Effekte gleichzeitig.
- [ ] **P3 — Integration ins Hauptspiel (`Main.gd`)**
  - **3.1 Blut (`spawn_blood_spray`):** Vefects `VFX_Splat_Directional_01_Floor_Bunch_Once.tscn` als zusätzlicher Impact-Layer (gepoolt / auto-free, Rate-Limit).
  - **3.2 Feuer-Pools (`spawn_fire_pool`):** Vefects `VFX_Stylized_Fire_01_Infinite.tscn` statt einfacher Kugel-/Box-Flamme (mit Auto-Cleanup beim Pool-Ende & Restart).
  - **3.3 Boden-/Wand-Blut & Einschuss-Decals (`spawn_blood_splatter`):** Echte `Decal`-Nodes mit `res://decals/textures/paint.png` (dunkelrot/brandfleck, hartes Pool-Limit max `48` Decals für stabile 120+ FPS).
- [ ] **P4 — Nachtest & Vorher/Nachher im echten Spiel**
  - Echter Vulkan-Test in der Lobby (`wave_50_test` — Ziel: weiterhin `>= 100 FPS`).
  - Nachher-Screenshot im echten Kampf (`screens/vfx_main_after.png`) zum direkten Vergleich.
  - Clean-Restart-Test: Nach `start_game()` müssen alle Vefects-Nodes & Decals sauber entfernt sein (`0` Leaks).
  - Release-Export `build/Schwarz.exe`.
