param(
    [string]$LogPath = "$env:LOCALAPPDATA\Warframe\EE.log",
    [switch]$ScanOnce,
    [switch]$Beep
)

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "Warframe Void Cascade Watcher"

# ==============================================================================
# Void Cascade (Zariman) Room Lookup Table
# Key = implicit bridges count from log line:
#   HighLevelGraph setup <N> implicit bridges for zone <2|6|8>
# If an unknown room appears, the script prints its Bridges / CsgZones / Backdrop -
# just add a new entry here!
# ==============================================================================
$Rooms = @{
    # --- 5 Exolizers ---
    402 = @{ Exo = 5; Name = "Shuttle Bay" }

    # --- 4 Exolizers ---
    493 = @{ Exo = 4; Name = "SeeSaw Hall" }
    226 = @{ Exo = 4; Name = "Park A (IntPark)" }
    162 = @{ Exo = 4; Name = "Large Hall (4-Exo)" }
    120 = @{ Exo = 4; Name = "Park B (IntParkB)" }

    # --- 3 Exolizers ---
    274 = @{ Exo = 3; Name = "Large Hall (3-Exo)" }
    164 = @{ Exo = 3; Name = "Amphitheatre" }
    144 = @{ Exo = 3; Name = "Lunaro Court" }
    142 = @{ Exo = 3; Name = "Living Quarters" }
    119 = @{ Exo = 3; Name = "Hydroponics" }
    105 = @{ Exo = 3; Name = "Hall A (3-Exo)" }
    87  = @{ Exo = 3; Name = "Hall B (3-Exo)" }
    78  = @{ Exo = 3; Name = "Space View Room" }
}

$TargetZones = @(2, 6, 8)

function New-RunState {
    return @{
        Active    = $false
        Lp        = ""
        Csg       = @{}
        Backdrop  = @{}
        Bridges   = @{}
        Printed   = $false
        Timestamp = ""
    }
}

function Get-ExoColor([int]$exo) {
    switch ($exo) {
        5 { return "Green" }
        4 { return "Yellow" }
        3 { return "Gray" }
        default { return "Magenta" }
    }
}

function Show-CascadeResult($state) {
    $now = Get-Date -Format "HH:mm:ss"
    $counts = @()
    $sum = 0
    $hasUnknown = $false
    $details = @()

    foreach ($z in $TargetZones) {
        $br = $state.Bridges[$z]
        $csgCount = if ($state.Csg.ContainsKey($z)) { $state.Csg[$z].Count } else { 0 }
        $bd = if ($state.Backdrop.ContainsKey($z)) { $state.Backdrop[$z] } else { "-" }

        if ($null -ne $br -and $Rooms.ContainsKey($br)) {
            $info = $Rooms[$br]
            $counts += $info.Exo
            $sum += $info.Exo
            $details += @{ Zone = $z; Exo = $info.Exo; Name = $info.Name; Br = $br; Csg = $csgCount; Bd = $bd; Unknown = $false }
        } else {
            $hasUnknown = $true
            $counts += "?"
            $details += @{ Zone = $z; Exo = 0; Name = "UNKNOWN ROOM"; Br = $br; Csg = $csgCount; Bd = $bd; Unknown = $true }
        }
    }

    Write-Host ""
    Write-Host ("=" * 64) -ForegroundColor DarkCyan
    Write-Host "[$now] VOID CASCADE  |  " -NoNewline -ForegroundColor Cyan

    for ($i = 0; $i -lt $details.Count; $i++) {
        $d = $details[$i]
        $txt = if ($d.Unknown) { "?" } else { "$($d.Exo)" }
        Write-Host $txt -NoNewline -ForegroundColor (Get-ExoColor $d.Exo)
        if ($i -lt $details.Count - 1) { Write-Host " - " -NoNewline -ForegroundColor DarkGray }
    }

    if (-not $hasUnknown) {
        $sumColor = if ($sum -ge 12) { "Green" } elseif ($sum -ge 11) { "Yellow" } else { "DarkGray" }
        Write-Host "   (total: $sum)" -ForegroundColor $sumColor
    } else {
        Write-Host "   (unknown room detected!)" -ForegroundColor Magenta
    }

    $roomIdx = 1
    foreach ($d in $details) {
        $exoLabel = if ($d.Unknown) { "[?]" } else { "[$($d.Exo)]" }
        $color = Get-ExoColor $d.Exo
        if ($d.Unknown) {
            Write-Host ("  Room {0} (L{1}): {2} {3}  <-- Bridges={4}, Csg={5}, Backdrop={6}" -f $roomIdx, $d.Zone, $exoLabel, $d.Name, $d.Br, $d.Csg, $d.Bd) -ForegroundColor Magenta
        } else {
            Write-Host ("  Room {0}: {1} {2}" -f $roomIdx, $exoLabel, $d.Name) -NoNewline -ForegroundColor $color
            Write-Host ("  (Br={0})" -f $d.Br) -ForegroundColor DarkGray
        }
        $roomIdx++
    }
    Write-Host ("=" * 64) -ForegroundColor DarkCyan

    if ($Beep -and (-not $hasUnknown) -and ($sum -ge 11)) {
        [console]::Beep(880, 120)
        [console]::Beep(1175, 160)
    }
}

function Process-LogLine([string]$line, $state) {
    # Void Cascade level load start
    if ($line -match 'LevelLoader, added batch /Lotus/Levels/Proc/Zariman/ZarimanDirectionalSurvival/([^\s]+)') {
        $state.Active    = $true
        $state.Lp        = $matches[1]
        $state.Csg       = @{}
        $state.Backdrop  = @{}
        $state.Bridges   = @{}
        $state.Printed   = $false
        return
    }

    # Any other level load - reset tracking state
    if ($line -match 'LevelLoader, added batch /Lotus/Levels/Proc/' -and $line -notmatch 'ZarimanDirectionalSurvival') {
        $state.Active = $false
        return
    }

    if (-not $state.Active -or $state.Printed) { return }

    # Collect CS_ZONE_SETUP metadata for diagnostics (useful when encountering a new room)
    if ($line -match 'Using: /Layer255/Layer(\d+)/CsgZone(\d+) \[([^\]]+)\] as backdrop for /Layer255/Layer(\d+)/CsgZone(\d+)') {
        $srcL = [int]$matches[1]; $bname = $matches[3]; $dstL = [int]$matches[4]; $dstZ = [int]$matches[5]
        if ($dstL -in $TargetZones) {
            if (-not $state.Csg.ContainsKey($dstL)) {
                $state.Csg[$dstL] = New-Object System.Collections.Generic.HashSet[int]
            }
            [void]$state.Csg[$dstL].Add($dstZ)
            if ($srcL -eq $dstL) {
                [void]$state.Csg[$srcL].Add([int]$matches[2])
                $state.Backdrop[$dstL] = $bname
            } elseif (-not $state.Backdrop.ContainsKey($dstL)) {
                $state.Backdrop[$dstL] = $bname
            }
        }
        return
    }

    if ($line -match 'valid backdrop ID was specified: (\S+) .* /Layer255/Layer(\d+)/CsgZone(\d+)') {
        $bname = $matches[1]; $dstL = [int]$matches[2]; $dstZ = [int]$matches[3]
        if ($dstL -in $TargetZones) {
            if (-not $state.Csg.ContainsKey($dstL)) {
                $state.Csg[$dstL] = New-Object System.Collections.Generic.HashSet[int]
            }
            [void]$state.Csg[$dstL].Add($dstZ)
            if (-not $state.Backdrop.ContainsKey($dstL)) {
                $state.Backdrop[$dstL] = "MISS:$bname"
            }
        }
        return
    }

    # Primary fingerprint - HighLevelGraph implicit bridges for zone 2, 6, 8
    if ($line -match 'HighLevelGraph setup (\d+) implicit bridges for zone (\d+) ') {
        $br = [int]$matches[1]
        $z  = [int]$matches[2]
        if ($z -in $TargetZones) {
            $state.Bridges[$z] = $br
            if ($state.Bridges.ContainsKey(2) -and $state.Bridges.ContainsKey(6) -and $state.Bridges.ContainsKey(8)) {
                $state.Printed = $true
                Show-CascadeResult $state
            }
        }
        return
    }

    # Fallback if HighLevelGraph initialization completes with partial zone matches
    if ($line -match 'CompleteHighLevelGrapInit' -and $state.Bridges.Count -gt 0 -and (-not $state.Printed)) {
        $state.Printed = $true
        Show-CascadeResult $state
    }
}

# ==============================================================================
# Main read loop (FileShare.ReadWrite, non-locking)
# ==============================================================================
Write-Host "Warframe Void Cascade Watcher started" -ForegroundColor Cyan
Write-Host "Log: $LogPath" -ForegroundColor DarkGray
if (-not $ScanOnce) {
    Write-Host "Waiting for Void Cascade mission load (Press Ctrl+C to exit)..." -ForegroundColor DarkGray
}

$state = New-RunState
$offset = 0L
$remainder = ""
$waitedMsgShown = $false

while ($true) {
    if (-not (Test-Path -LiteralPath $LogPath)) {
        if ($ScanOnce) {
            Write-Host "File not found: $LogPath" -ForegroundColor Red
            exit 1
        }
        if (-not $waitedMsgShown) {
            Write-Host "EE.log not found yet. Waiting for Warframe to start..." -ForegroundColor Yellow
            $waitedMsgShown = $true
        }
        Start-Sleep -Milliseconds 500
        continue
    }
    $waitedMsgShown = $false

    try {
        $share = [System.IO.FileShare]([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete)
        $fs = New-Object System.IO.FileStream($LogPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, $share)
        try {
            # If Warframe restarted and truncated EE.log - reset offset to 0
            if ($fs.Length -lt $offset) {
                $offset = 0L
                $remainder = ""
                $state = New-RunState
                Write-Host "`n[Warframe restart detected - log reset]" -ForegroundColor DarkYellow
            }

            if ($fs.Length -gt $offset) {
                [void]$fs.Seek($offset, [System.IO.SeekOrigin]::Begin)
                $toRead = [int]($fs.Length - $offset)
                $buf = New-Object byte[] $toRead
                $read = $fs.Read($buf, 0, $toRead)
                $offset += $read

                $text = $remainder + [System.Text.Encoding]::UTF8.GetString($buf, 0, $read)
                $lines = $text -split "`r?`n"

                if ($text.EndsWith("`n")) {
                    $remainder = ""
                } else {
                    $remainder = $lines[-1]
                    if ($lines.Length -gt 1) {
                        $lines = $lines[0..($lines.Length - 2)]
                    } else {
                        $lines = @()
                    }
                }

                foreach ($l in $lines) {
                    Process-LogLine $l $state
                }
            }
        } finally {
            $fs.Close()
            $fs.Dispose()
        }
    } catch [System.IO.IOException] {
        # Ignore transient sharing violations during game restart and retry next tick
    }

    if ($ScanOnce) {
        if ($remainder.Length -gt 0) { Process-LogLine $remainder $state }
        break
    }

    Start-Sleep -Milliseconds 250
}
