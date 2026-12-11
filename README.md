# Warframe Void Cascade Watcher

A lightweight, real-time PowerShell utility that watches Warframe's `EE.log` and prints the **Void Cascade (Zariman)** exolizer room layout (for example, `5 - 3 - 3`) **while the mission is still loading**, so you can immediately tell whether a map layout is worth playing or re-rolling.

---

## Disclaimer

> [!WARNING]
> **Use at your own risk.** This tool is an unofficial third-party utility and is not affiliated with, endorsed by, or supported by Digital Extremes.

- The script is **strictly read-only**: it only tails the local plain-text `EE.log` file (`FileShare.ReadWrite`) and does **not** inject code, read or modify game memory, alter game files, or automate gameplay.
- Even so, you assume full responsibility for using any third-party tool alongside Warframe. The author accepts no liability for any consequences resulting from its use.
- *Warframe* and *Digital Extremes* are registered trademarks of Digital Extremes Ltd.

---

## Features

- **Loading-screen detection** — prints the 3 main rooms (`Room 1`, `Room 2`, `Room 3`) and total exolizer count before the ship fly-in cutscene finishes.
- **All 13 Void Cascade tiles mapped** — recognizes every 3-, 4-, and 5-exolizer Zariman room currently in the rotation.
- **Non-locking file tailing** — opens `EE.log` with `FileShare.ReadWrite | Delete` so it never blocks Warframe and automatically resets when the game restarts.
- **Color-coded terminal output** — highlights `5`-exolizer rooms in green, `4` in yellow, `3` in gray, and total `>= 12` / `11` layouts for quick scanning.
- **Optional audio alert (`-Beep`)** — plays a two-tone beep when a layout has `>= 11` total exolizers.
- **Offline log scanning (`-ScanOnce`)** — inspect saved `EE.log` files for debugging or testing.
- **Diagnostic fallback** — if a future game update adds a new tile, it highlights it in magenta with its `Csg` and `Backdrop` fingerprint (plus `Bridges` on pre-Update 45 logs).

---

## Requirements

- **OS:** Windows 10 or Windows 11
- **Shell:** Windows PowerShell 5.1 (built into Windows) or PowerShell 7+
- **Game:** Warframe PC client (writes logs to `%LOCALAPPDATA%\Warframe\EE.log` by default)
- **Dependencies:** None (pure PowerShell + standard .NET classes)

---

## Quick Start

1. Download or clone this repository.
2. Double-click **`Start_Cascade_Watcher.bat`** (can be started before launching Warframe or while the game is already running).
3. Queue into **Void Cascade** (Tuvul Commons or Zariman Omnia Void Cascade fissure).
4. Watch the console window during the loading screen — the room layout will appear automatically.

### Running via PowerShell

You can also run the script directly from PowerShell:

```powershell
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\cascade_watcher.ps1
```

#### Parameters

| Parameter | Default | Description |
| :--- | :--- | :--- |
| `-LogPath <path>` | `$env:LOCALAPPDATA\Warframe\EE.log` | Path to the Warframe `EE.log` file (or folder containing `EE.log`) to watch or scan. |
| `-Beep` | Off | Plays a short two-tone beep whenever a known layout has `>= 11` total exolizers. |
| `-ScanOnce` | Off | Reads the target log file from start to finish once and exits instead of tailing live. |

To enable audio alerts in **`Start_Cascade_Watcher.bat`**, add `-Beep` to the PowerShell command:

```bat
@echo off
chcp 65001 >nul
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0cascade_watcher.ps1" -Beep
pause
```

---

## Examples

### 1. Live Output During Loading

```text
Warframe Void Cascade Watcher started
Log: C:\Users\YourName\AppData\Local\Warframe\EE.log
Waiting for Void Cascade mission load (Press Ctrl+C to exit)...

================================================================
[18:11:37] VOID CASCADE  |  3 - 3 - 4   (total: 10)
  Room 1: [3] Hall B (3-Exo)  (Csg=1, DuviriBackdrop)
  Room 2: [3] Living Quarters  (Csg=7, IntLivingQuartersBackdrop)
  Room 3: [4] Large Hall (4-Exo)  (Csg=7, DuviriBackdrop)
================================================================
```

*(On pre-Update 45 logs where per-zone `implicit bridges` are present, the suffix shows `(Br=...)` instead of `(Csg=..., Backdrop)`.)*

### 2. Enabling Audio Alerts (`-Beep`)

```powershell
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\cascade_watcher.ps1 -Beep
```

### 3. Scanning a Saved Log File (`-ScanOnce`)

```powershell
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File .\cascade_watcher.ps1 -LogPath .\EE.log -ScanOnce
```

### 4. Unknown Room Diagnostic Output

If an unrecognized tile appears (for example after a game update), the script prints its CSG zone count and backdrop name (plus `Bridges` on pre-Update 45 logs):

```text
================================================================
[18:15:02] VOID CASCADE  |  ? - 4 - 3   (unknown room detected!)
  Room 1 (L2): [?] UNKNOWN ROOM  <-- Csg=10, Backdrop=IntCargoBayBackdrop
  Room 2: [4] Park A (IntPark)  (Csg=8, IntParkBackdrop)
  Room 3: [3] Space View Room  (Csg=4, BackDropSpace)
================================================================
```

### Color Legend

- **Per-room count:** `[5]` Green, `[4]` Yellow, `[3]` Gray, `[?]` Magenta
- **Total count:** `>= 12` Green, `11` Yellow, `<= 10` DarkGray

---

## Customizing Room Names

All room mappings live at the top of `cascade_watcher.ps1` inside the `$Rooms` hashtable:

```powershell
$Rooms = @{
    # --- 5 Exolizers ---
    402 = @{ Exo = 5; Name = "Shuttle Bay" }
    ...
}
```

To rename any room to your preferred callout, edit its `Name = "..."` string. *(If you use non-ASCII characters in `cascade_watcher.ps1`, make sure to save the file as **UTF-8 with BOM** for Windows PowerShell 5.1 compatibility.)*

---

## How It Works & Adding New Tiles

For the technical deep dive into `EE.log` parsing (`ZarimanDirectionalSurvival`, `Layer 2/6/8`, `CS_ZONE_SETUP` `(CsgZones, Backdrop)` matching, `OctahedralMap` tile hints, and legacy `HighLevelGraph implicit bridges`), the complete 13-tile table, and instructions for identifying and adding new rooms, see **[AGENTS.md](AGENTS.md)**.
