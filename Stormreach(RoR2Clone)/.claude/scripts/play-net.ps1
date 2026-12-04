# Runs a host and a client of the game on this machine, both headless, and prints both logs.
#   play-net.ps1 -Scenario res://tools/scenarios/net_chain.gd -Seconds 90
# The host waits for the client, then starts the run for both. The same scenario runs on each;
# it asks Net.is_host() to know which side it is. Each side writes its own log file.
param([string]$Scenario, [int]$Seconds = 60, [string]$HostHero = "ranger", [string]$ClientHero = "engineer", [int]$Port = 24680)
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "../..")).Path

. (Join-Path $PSScriptRoot 'find-godot.ps1')
$godot = Find-Godot

& $godot --headless --path $ProjectPath --import 2>&1 | Out-Null

$logDir = Join-Path $env:TEMP "stormreach-net-$Port"
New-Item -ItemType Directory -Force $logDir | Out-Null
$hostLog = Join-Path $logDir "host.log"
$clientLog = Join-Path $logDir "client.log"
Remove-Item $hostLog, $clientLog -ErrorAction SilentlyContinue

$frames = $Seconds * 60
$common = @('--headless', '--path', "`"$ProjectPath`"", '--quit-after', $frames)
$userArgs = @()
if ($Scenario) { $userArgs += "--scenario=$Scenario" }

$hostArgs = $common + @('--log-file', "`"$hostLog`"", '--', '--net=host', "--port=$Port", '--bind=127.0.0.1', '--players=2', "--hero=$HostHero", '--name=Host') + $userArgs
$clientArgs = $common + @('--log-file', "`"$clientLog`"", '--', "--net=join:127.0.0.1", "--port=$Port", "--hero=$ClientHero", '--name=Client') + $userArgs

$hostProc = Start-Process -FilePath $godot -ArgumentList $hostArgs -WindowStyle Hidden -PassThru
Start-Sleep -Milliseconds 1500
$clientProc = Start-Process -FilePath $godot -ArgumentList $clientArgs -WindowStyle Hidden -PassThru
Write-Output "play-net: host PID $($hostProc.Id), client PID $($clientProc.Id)"

$deadline = (Get-Date).AddSeconds($Seconds + 30)
foreach ($p in @($hostProc, $clientProc)) {
    $left = [int][Math]::Max(1, ($deadline - (Get-Date)).TotalMilliseconds)
    if (-not $p.WaitForExit($left)) {
        Write-Output "play-net: PID $($p.Id) still running at the deadline: stopping it"
        Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
    }
}

Write-Output "===== HOST (exit $($hostProc.ExitCode)) ====="
if (Test-Path $hostLog) { Get-Content $hostLog }
Write-Output "===== CLIENT (exit $($clientProc.ExitCode)) ====="
if (Test-Path $clientLog) { Get-Content $clientLog }
$code = if ($hostProc.ExitCode -eq 0 -and $clientProc.ExitCode -eq 0) { 0 } else { 1 }
Write-Output "play-net: exit $code"
exit $code
