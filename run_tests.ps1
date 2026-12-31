# Runs the whole suite as independent parts at once.
param([string]$Godot = "$env:USERPROFILE\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe")
& $Godot --headless --path $PSScriptRoot --import | Out-Null
$parts = "run.gd -- unit", "run.gd -- matches 0 4", "run.gd -- matches 4 8", "run.gd -- matches 8 12", "ui.gd", "editor.gd", "replay.gd", "outfits.gd", "fair.gd", "powers.gd", "triggers.gd", "garden.gd", "target.gd", "folk.gd", "tweaks.gd", "hdr.gd", "juice.gd", "lair.gd", "hall.gd", "build_tag.gd", "maps.gd -- 0 1 2 3 4 5 6", "maps.gd -- 7 8 9 10 11 12 13", "maps.gd -- 14 15 16 17 18 19 20", "maps.gd -- 21 22 23 24 25 26 27", "maps.gd -- 28 29 30 31 32 33 34 35", "ground.gd", "crates.gd", "crates.gd -- 0 17", "crates.gd -- 17 36"
$logs = @()
$procs = foreach ($p in $parts) {
	$log = Join-Path $env:TEMP ("fray_" + ($p -replace " ", "_") + ".log")
	$logs += $log
	$proc = Start-Process $Godot -ArgumentList "--headless --path `"$PSScriptRoot`" -s tests/$p" -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
	$null = $proc.Handle   # keeps ExitCode readable
	$proc
}
$procs | Wait-Process
foreach ($l in $logs) { Get-Content $l, "$l.err" }
$bad = @($procs | Where-Object { $_.ExitCode -ne 0 }).Count
if ($bad) { "FAILED: $bad part(s)"; exit 1 } else { "All parts passed" }
