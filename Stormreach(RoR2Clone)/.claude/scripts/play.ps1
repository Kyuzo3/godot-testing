# Runs the game headless and prints its output, which is also what the log file holds.
#   play.ps1                                   the stage (main.tscn, skipping the lobby) for -Seconds
#   play.ps1 -Scene res://levels/forest.tscn   another scene
#   play.ps1 -Scenario res://tools/scenarios/example.gd   drive the game with a scenario script
# A scenario ends the run by calling get_tree().quit(); -Seconds is the safety limit.
param([string]$Scene = "res://main.tscn", [string]$Scenario, [int]$Seconds = 10)
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "../..")).Path

. (Join-Path $PSScriptRoot 'find-godot.ps1')
$godot = Find-Godot

# Import first so new files and class names are known to the run.
& $godot --headless --path $ProjectPath --import 2>&1 | Out-Null

# --quit-after counts frames; headless runs at about 60 per second.
$godotArgs = @('--headless', '--path', $ProjectPath, '--quit-after', ($Seconds * 60))
if ($Scene) { $godotArgs += $Scene }
if ($Scenario) { $godotArgs += @('--', "--scenario=$Scenario") }

& $godot @godotArgs 2>&1 | ForEach-Object { "$_" }
$code = $LASTEXITCODE
Write-Output "play: exit $code"
exit $code
