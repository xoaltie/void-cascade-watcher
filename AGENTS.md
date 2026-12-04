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

### 3. NavMesh Fingerprint: `HighLevelGraph implicit bridges`

At the end of level loading (before the Liset fly-in cutscene ends), the Recast NavMesh system initializes the high-level transition graph for every zone and logs lines like:

```text
Sys [Info]: HighLevelGraph setup 402 implicit bridges for zone 2 in 3.5e-05s total 382
Sys [Info]: HighLevelGraph setup 105 implicit bridges for zone 6 in 1.2e-05s total 520
Sys [Info]: HighLevelGraph setup 78 implicit bridges for zone 8 in 6e-06s total 610
```

The **`<N> implicit bridges`** value is computed from the tile's pre-baked static navigation mesh. It is **independent of RNG, enemy spawns, and tile rotation**, acting as a deterministic tile ID. Across all 13 Void Cascade main rooms, every `Bridges` value is unique and never collides with other main rooms or connectors.

### 4. Secondary Log Clues for Naming & Identification

Even without a direct tile-list printout, room identities leak into `EE.log` through several secondary signals:

1. **`CS_ZONE_SETUP` (local tile backdrops)** — rooms with a custom skybox/backdrop print their backdrop name alongside the `Layer` number:
   - `Using: /Layer255/Layer2/CsgZone0 [IntShuttleBayBackdrop] ...` -> **Shuttle Bay (`IntShuttleBay`)**
   - `Using: /Layer255/Layer2/CsgZone0 [IntLivingQuartersBackdrop] ...` -> **Living Quarters (`IntLivingQuarters`)**
   - `Using: /Layer255/Layer6/CsgZone7 [IntParkBackdrop] ...` -> **Park A (`IntPark`)**
   - `Using: /Layer255/Layer6/CsgZone4 [IntParkBBackdrop] ...` (+ `MISSING: IntParkBackdrop` errors) -> **Park B (`IntParkB`)**
   - `Using: /Layer255/Layer8/CsgZone11 [IntLunaroCourtBackdrop] ...` -> **Lunaro Court (`IntLunaroCourt`)**
   - `Using: /Layer255/Layer31/CsgZone1 [BackDropSpace] as backdrop for /Layer255/Layer8/...` -> **Space View Room**
2. **Missing asset errors (`Scope`)** — certain tiles reference broken/missing materials or sound containers and print their full asset path:
   - `Required by object /Lotus/Levels/Zariman/IntHydroponics/Scope` -> **Hydroponics (`IntHydroponics`)**
   - `Required by object /Lotus/Levels/Zariman/IntLunaroCourt/Scope` -> **Lunaro Court (`IntLunaroCourt`)**
3. **Unique physics warnings on specific layers**:
   - `/Layer255/Layer2/Layer0/Prefab14/Decoration0 is jointed to (SeeSawJoint), but is static` + `MISSING: VoidPortalBackdrop` -> **SeeSaw Hall (`493`)**
   - `/Layer255/Layer8/Layer33/Decoration18 can't use /EE/Types/Physics/StaticRaycast` -> **Space View Room (`78`)**
4. **Full tileset pool & teardown lines**:
   - Before the first run, the engine pre-loads the entire Zariman tileset pool via `Spot-loading /Lotus/Levels/Zariman/Int*/0.bsp`, which lists all 13 `Int*` interior tiles in `ZarimanDirectionalSurvival`.
   - On clean mission exit or shutdown, lines like `Removing streamed layer: /Lotus/Levels/Zariman/<Tile>/Scope` can reveal which tiles were streamed into memory during that session.
5. **Manual in-game correlation** — rooms sharing the generic `DuviriBackdrop` without unique asset errors (**Large Hall (3-Exo)** `274`, **Amphitheatre** `164`, **Large Hall (4-Exo)** `162`, **Hall A (3-Exo)** `105`, **Hall B (3-Exo)** `87`) are verified by matching `Bridges` values against observed in-game exolizer counts (and `ZarimanSurvivalWraithSpawner.lua` pillar spawn coordinates during gameplay).

> **Note:** `ObjectiveMarkerInfo` counts in the `Replication count` section are **not** exolizers — they correspond to hidden `ZarimanMobileDefenseConsole` objects embedded inside Zariman tiles.

---

## Room Database (13 Tiles)

| Exo | `Bridges` | `CsgZones` | Log Fingerprints | Name in Script |
| :---: | :---: | :---: | :--- | :--- |
| **5** | **`402`** | `8` | `IntShuttleBayBackdrop` | `Shuttle Bay` |
| **4** | **`493`** | `7` | `DuviriBackdrop`, `MISS:VoidPortalBackdrop`, `SeeSawJoint` | `SeeSaw Hall` |
| **4** | **`226`** | `8` | `IntParkBackdrop` | `Park A (IntPark)` |
| **4** | **`162`** | `7` | `DuviriBackdrop` | `Large Hall (4-Exo)` |
| **4** | **`120`** | `9` | `IntParkBBackdrop`, 7x `MISS:IntParkBackdrop` | `Park B (IntParkB)` |
| **3** | **`274`** | `5` | `DuviriBackdrop` | `Large Hall (3-Exo)` |
| **3** | **`164`** | `5` | `DuviriBackdrop` | `Amphitheatre` |
| **3** | **`144`** | `12` | `IntLunaroCourtBackdrop`, `IntLunaroCourt/Scope` | `Lunaro Court` |
| **3** | **`142`** | `7` | `IntLivingQuartersBackdrop` | `Living Quarters` |
| **3** | **`119`** | `9` | `DuviriBackdrop`, `IntHydroponics/Scope` | `Hydroponics` |
| **3** | **`105`** | `5` | `DuviriBackdrop` | `Hall A (3-Exo)` |
| **3** | **`87`** | `1` | `DuviriBackdrop` *(see note below)* | `Hall B (3-Exo)` |
| **3** | **`78`** | `4` | `BackDropSpace`, `Layer33/Decoration18` | `Space View Room` |

> **Note on `Br=87` (`Hall B (3-Exo)`):** In one earlier log, an exolizer pillar (`id 4`) spawned on an upper level (`y = +8`) while this tile was present. If future runs confirm that this room actually spawns 4 exolizers, update `87 = @{ Exo = 3; ... }` to `Exo = 4` in `cascade_watcher.ps1` and move its row in the table above.

---

## Step-by-Step Procedure to Add or Update a Tile

### 1. Reproduce & Scan the Log

When an unknown tile appears in live mode, the watcher prints a magenta diagnostic line:

```text
  Room 2 (L6): [?] UNKNOWN ROOM  <-- Bridges=315, Csg=10, Backdrop=IntCargoBayBackdrop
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
   - `Required by object /Lotus/Levels/Zariman/<TileName>/Scope`
   - Physics warnings mentioning `/Layer255/Layer<2|6|8>/...`
   - Teardown lines `Removing streamed layer: /Lotus/Levels/Zariman/<TileName>/Scope`

### 3. Update `cascade_watcher.ps1` and `AGENTS.md`

1. Open `cascade_watcher.ps1` and add the entry to `$Rooms` under the matching `# --- <N> Exolizers ---` group (sorted in descending order of `Bridges`):

   ```powershell
   315 = @{ Exo = 5; Name = "Cargo Bay" }
   ```

2. Update the **Room Database** table and tile count in `AGENTS.md` so the documentation stays in sync with `$Rooms`.
3. **Encoding rule:** If you add any non-ASCII characters (e.g., localized room names) to `cascade_watcher.ps1`, save the file as **UTF-8 with BOM** (`EF BB BF`) so Windows PowerShell 5.1 parses them properly.

### 4. Handling Future `Bridges` Collisions

None of the current 13 tiles share a `Bridges` count. If a future Warframe update introduces a new tile whose `Bridges` value collides with an existing room that has a different exolizer count, disambiguate them using `(Bridges, CsgZones)` or `Backdrop` — `Process-LogLine` already collects `$state.Csg[$z].Count` and `$state.Backdrop[$z]` for `Show-CascadeResult`.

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
