# AGENTS.md — Technical Guide & Tile Identification Reference

This document explains how **Warframe Void Cascade Watcher** detects rooms from `EE.log`, documents all 13 known Zariman Void Cascade tiles, and provides the step-by-step workflow for contributors and coding agents to identify and register new or updated tiles.

---

## How Room Detection Works in `EE.log`

Since November 2024, Warframe no longer prints the full generated tile path list in `EE.log`, and the number of exolizers (`3`, `4`, or `5`) is not printed during mission loading either — `ZarimanSurvivalMission.lua` spawns exolizers dynamically during gameplay.

However, in **Void Cascade** (`ZarimanDirectionalSurvival`), **each main room tile has a fixed exolizer count**, and both the room order and a deterministic geometric fingerprint of each tile are still emitted to `EE.log` during the loading screen.

### 1. Mission Start & Reset Trigger

When a Void Cascade mission starts loading, `EE.log` emits:

```text
LevelLoader, added batch /Lotus/Levels/Proc/Zariman/ZarimanDirectionalSurvival/<level_hash>.lp
```

- `ZarimanDirectionalSurvival` is the internal level-generation template for Void Cascade (Tuvul Commons and Zariman Omnia Void Cascade fissures).
- Loading any other procedural level (such as `/Lotus/Levels/Proc/PlayerShip/...` when returning to the Orbiter) resets the active run state in `cascade_watcher.ps1`.

### 2. Fixed Procedural Layer Skeleton (`Layer 2`, `Layer 6`, `Layer 8`)

The Zariman procedural level generator builds Void Cascade in a fixed layer skeleton:

| Layer / Zone | Role in Map | Reliable Log Marker |
| :---: | :--- | :--- |
| `Layer 0` | Extraction / Entry Elevator | `MissionsElvLocalSkyBox` (no NavZone) |
| `Layer 1` / `zone 1` | Starting Spawn Room (`PlayerSpawn0`) | Always `30 implicit bridges` |
| **`Layer 2` / `zone 2`** | **Room 1 (closest to extraction)** | First exolizers spawn here (~80–100 m from spawn) |
| `Layer 3` / `zone 3` | Connector hallway | — |
| `Layer 4` / `zone 4` | Mission script trigger tile | Always `ZarimanSurvivalMissionScriptTrigger0`, `2 implicit bridges` |
| `Layer 5` / `zone 5` | Connector hallway | — |
| **`Layer 6` / `zone 6`** | **Room 2** | Object coordinates ~200–250 m from spawn |
| `Layer 7` / `zone 7` | Connector hallway | — |
| **`Layer 8` / `zone 8`** | **Room 3** | Final main room in the rotation loop |
| `Layer 9–10` | Additional connectors / loop closures | — |
| `Layer 11+` | Dead-end cap tiles | Small zones (`1–14 implicit bridges`) |

Therefore, the 3 exolizer rooms are **always** located in **`zone 2`**, **`zone 6`**, and **`zone 8`**.

### 3. NavMesh Fingerprint: `HighLevelGraph implicit bridges` (Pre-Update 45) & `(CsgZones, Backdrop)` Fallback (Update 45+)

Historically (pre-Update 45, e.g. `2026.10.28.09.54`), the Recast NavMesh system logged per-zone bridge counts at the end of level loading:

```text
Sys [Info]: HighLevelGraph setup 402 implicit bridges for zone 2 in 3.5e-05s total 382
Sys [Info]: HighLevelGraph setup 105 implicit bridges for zone 6 in 1.2e-05s total 520
Sys [Info]: HighLevelGraph setup 78 implicit bridges for zone 8 in 6e-06s total 610
```

The **`<N> implicit bridges`** value was computed from the tile's pre-baked static navigation mesh, acting as a deterministic tile ID across all 13 Void Cascade main rooms.

**Update 45 (`2026.12.10.15.50`) change:** Warframe removed the per-zone `HighLevelGraph setup <N> implicit bridges for zone <Z>` lines from `EE.log`, leaving only aggregate totals (`Creating high level graph for <N> nodes`, `SetHighLevelGraph numPoints ...`, `CompleteHighLevelGrapInit`, `Nav init complete ... for <N> bridges`).

When per-zone `Bridges` are absent, `cascade_watcher.ps1` falls back to:
1. **`(CsgZones, Backdrop)` from `CS_ZONE_SETUP`** — every room in `Layer 2`, `Layer 6`, and `Layer 8` still emits `Using: /Layer255/Layer.../CsgZone... [<Backdrop>] as backdrop for /Layer255/Layer<2|6|8>/CsgZone<Z>` (and `valid backdrop ID was specified` for missing backdrops). Across all 13 tiles, `(CsgZones, Backdrop)` **uniquely determines the exolizer count (`3`, `4`, or `5`) for every room** and uniquely identifies 8 of the 13 tiles by name.
2. **Tile-name & physics disambiguation (`OctahedralMap`, `VoidPortalBackdrop`, `SeeSawJoint`)** — in Update 45, tiles using `RoundSoftSpotTwo_d.png` also emit `/Lotus/Levels/Zariman/<TileName>/Scope wanted a OctahedralMap` in creation order during `CS_CREATE_OBJECTS`, which disambiguates tiles sharing `(Csg=7, DuviriBackdrop)` (`IntParkC` vs `IntSchool`) or `(Csg=5, DuviriBackdrop)` (`IntAmphitheatre` vs `IntCellBlockA` vs `IntCargoBay`/`IntMelicaLab`) when signatures match.

### 4. Secondary Log Clues for Naming & Identification

Even without a direct tile-list printout, room identities leak into `EE.log` through several secondary signals:

1. **`CS_ZONE_SETUP` (local tile backdrops)** — rooms with a custom skybox/backdrop print their backdrop name alongside the `Layer` number:
   - `Using: /Layer255/Layer2/CsgZone0 [IntShuttleBayBackdrop] ...` -> **Shuttle Bay (`IntShuttleBay`)**
   - `Using: /Layer255/Layer2/CsgZone0 [IntLivingQuartersBackdrop] ...` -> **Living Quarters (`IntLivingQuarters`)**
   - `Using: /Layer255/Layer6/CsgZone7 [IntParkBackdrop] ...` -> **Park A (`IntPark`)**
   - `Using: /Layer255/Layer6/CsgZone4 [IntParkBBackdrop] ...` (+ `MISSING: IntParkBackdrop` errors) -> **Park B (`IntParkB`)**
   - `Using: /Layer255/Layer8/CsgZone11 [IntLunaroCourtBackdrop] ...` -> **Lunaro Court (`IntLunaroCourt`)**
   - `Using: /Layer255/Layer31/CsgZone1 [BackDropSpace] as backdrop for /Layer255/Layer8/...` -> **Space View Room**
2. **Asset / shader errors (`Scope`)** — certain tiles log asset errors containing their exact tile path:
   - `/Lotus/Levels/Zariman/<TileName>/Scope wanted a OctahedralMap` (Update 45+, e.g. `IntIndoctrinationHall`, `IntLivingQuarters`, `IntParkC`)
   - `Required by object /Lotus/Levels/Zariman/IntHydroponics/Scope` -> **Hydroponics (`IntHydroponics`)**
   - `Required by object /Lotus/Levels/Zariman/IntLunaroCourt/Scope` -> **Lunaro Court (`IntLunaroCourt`)**
3. **Unique physics warnings on specific layers**:
   - `/Layer255/Layer2/Layer0/Prefab14/Decoration0 is jointed to (SeeSawJoint), but is static` + `MISSING: VoidPortalBackdrop` -> **SeeSaw Hall (`493` / `IntSchool`)**
   - `/Layer255/Layer8/Layer33/Decoration18 can't use /EE/Types/Physics/StaticRaycast` -> **Space View Room (`78`)**
4. **Full tileset pool & teardown lines**:
   - In pre-Update 45 logs, the engine pre-loaded the Zariman tileset pool via `Spot-loading /Lotus/Levels/Zariman/Int*/0.bsp` (listing all 13 `Int*` interior tiles in `ZarimanDirectionalSurvival`).
   - On clean mission exit to the Zariman hub or shutdown, lines like `Removing streamed layer: /Lotus/Levels/Zariman/<Tile>/Scope` reveal which tiles were streamed into memory during that run.
5. **Manual in-game correlation** — rooms sharing `DuviriBackdrop` without unique asset errors are verified by matching `Bridges` / `(CsgZones, Backdrop)` / `OctahedralMap` clues against observed in-game exolizer counts (and `ZarimanSurvivalWraithSpawner.lua` pillar spawn coordinates during gameplay).

> **Note:** `ObjectiveMarkerInfo` counts in the `Replication count` section are **not** exolizers — they correspond to hidden `ZarimanMobileDefenseConsole` objects embedded inside Zariman tiles.

---

## Room Database (13 Tiles)

| Exo | `Bridges` | `CsgZones` | Tile (`Scope`) | Log Fingerprints | Name in Script |
| :---: | :---: | :---: | :--- | :--- | :--- |
| **5** | **`402`** | `8` | `IntShuttleBay` | `IntShuttleBayBackdrop` | `Shuttle Bay` |
| **4** | **`493`** | `7` | `IntSchool` | `DuviriBackdrop`, `MISS:VoidPortalBackdrop`, `SeeSawJoint` | `SeeSaw Hall` |
| **4** | **`226`** | `8` | `IntPark` | `IntParkBackdrop` | `Park A (IntPark)` |
| **4** | **`162`** | `7` | `IntParkC` | `DuviriBackdrop` | `Large Hall (4-Exo)` |
| **4** | **`120`** | `9` | `IntParkB` | `IntParkBBackdrop`, 7x `MISS:IntParkBackdrop` | `Park B (IntParkB)` |
| **3** | **`274`** | `5` | `IntCargoBay` / `IntMelicaLab` | `DuviriBackdrop` | `Large Hall (3-Exo)` |
| **3** | **`164`** | `5` | `IntAmphitheatre` | `DuviriBackdrop` | `Amphitheatre` |
| **3** | **`144`** | `12` | `IntLunaroCourt` | `IntLunaroCourtBackdrop`, `IntLunaroCourt/Scope` | `Lunaro Court` |
| **3** | **`142`** | `7` | `IntLivingQuarters` | `IntLivingQuartersBackdrop` | `Living Quarters` |
| **3** | **`119`** | `9` | `IntHydroponics` | `DuviriBackdrop`, `IntHydroponics/Scope` | `Hydroponics` |
| **3** | **`105`** | `5` | `IntCellBlockA` | `DuviriBackdrop` | `Hall A (3-Exo)` |
| **3** | **`87`** | `1` | `IntIndoctrinationHall` | `DuviriBackdrop` *(see note below)* | `Hall B (3-Exo)` |
| **3** | **`78`** | `4` | `IntCargoBay` / `IntMelicaLab` | `BackDropSpace`, `Layer33/Decoration18` | `Space View Room` |

> **Note on `Br=87` (`Hall B (3-Exo)`):** In one earlier log, an exolizer pillar (`id 4`) spawned on an upper level (`y = +8`) while this tile was present. If future runs confirm that this room actually spawns 4 exolizers, update `87 = @{ Exo = 3; ... }` to `Exo = 4` in `cascade_watcher.ps1` and move its row in the table above.

---

## Step-by-Step Procedure to Add or Update a Tile

### 1. Reproduce & Scan the Log

When an unknown tile appears in live mode, the watcher prints a magenta diagnostic line (with `Bridges` on pre-Update 45 logs, or `Csg` + `Backdrop` on Update 45+):

```text
  Room 2 (L6): [?] UNKNOWN ROOM  <-- Csg=10, Backdrop=IntCargoBayBackdrop
```

You can also scan a saved `EE.log` offline:

```powershell
powershell -ExecutionPolicy Bypass -File .\cascade_watcher.ps1 -LogPath .\EE.log -ScanOnce
```

### 2. Confirm Exolizer Count & Gather Clues

1. Verify in-game (or from `ZarimanSurvivalWraithSpawner.lua: CLIENT: Past while for corrupt. Pillar at Vector(...)` positions in `EE.log`) how many exolizers spawn in that room (`3`, `4`, or `5`).
2. Inspect the loading section between `LevelLoader, added batch /Lotus/Levels/Proc/Zariman/ZarimanDirectionalSurvival/...` and `CompleteHighLevelGrapInit` for:
   - `Using: /Layer255/Layer.../CsgZone... [<Backdrop>] as backdrop for /Layer255/Layer<2|6|8>/...`
   - `valid backdrop ID was specified: ...`
   - `/Lotus/Levels/Zariman/<TileName>/Scope wanted a OctahedralMap`
   - `Required by object /Lotus/Levels/Zariman/<TileName>/Scope`
   - Physics warnings mentioning `/Layer255/Layer<2|6|8>/...`
   - Teardown lines `Removing streamed layer: /Lotus/Levels/Zariman/<TileName>/Scope`

### 3. Update `cascade_watcher.ps1` and `AGENTS.md`

1. Open `cascade_watcher.ps1` and update `$Rooms` (for legacy `Bridges` logs), `$TileMeta`, and `Resolve-RoomInfo` (for Update 45+ `(CsgZones, Backdrop)` matching):

   ```powershell
   315 = @{ Exo = 5; Name = "Cargo Bay" }
   ```

2. Update the **Room Database** table and tile count in `AGENTS.md` so the documentation stays in sync with `cascade_watcher.ps1`.
3. **Encoding rule:** If you add any non-ASCII characters (e.g., localized room names) to `cascade_watcher.ps1`, save the file as **UTF-8 with BOM** (`EF BB BF`) so Windows PowerShell 5.1 parses them properly.

### 4. Handling Collisions

In Update 45+ logs without `Bridges`, rooms sharing `(Csg=7, DuviriBackdrop)` (`SeeSaw Hall` vs `Large Hall (4-Exo)`) or `(Csg=5, DuviriBackdrop)` (`Amphitheatre` vs `Hall A` vs `Large Hall (3-Exo)`) already share the same exolizer count (`4` or `3`), and `Resolve-RoomInfo` disambiguates their display names using `MissBackdrop`, `SeeSawJoint`, and signature-matched `OctahedralMap` tile hints (`$state.OctaTiles`). If a future tile introduces a new `(CsgZones, Backdrop)` collision with a different exolizer count, add a disambiguating rule in `Resolve-RoomInfo`.

### 5. Verification Checklist

- Parse check:
  ```powershell
  $errors = $null; [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path .\cascade_watcher.ps1), [ref]$null, [ref]$errors); $errors
  ```
- Scan check against the captured log:
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\cascade_watcher.ps1 -LogPath .\EE.log -ScanOnce
  ```
  Confirm there are zero `UNKNOWN ROOM` lines and the expected layout totals are printed.
