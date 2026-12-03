# Smoke check: imports the project headless, then loads every script, scene and resource.
# Exits 1 on any failure. Works in Windows PowerShell 5.1 and pwsh.
param([string]$ProjectPath)
# $PSScriptRoot is empty inside param() on PowerShell 5.1, so the default is set here.
if (-not $ProjectPath) { $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "../..")).Path }

. (Join-Path $PSScriptRoot 'find-godot.ps1')

function Invoke-Godot([string[]]$GodotArgs) {
    $out = & $godot @GodotArgs 2>&1 | ForEach-Object { "$_" }
    $script:exit = $LASTEXITCODE
    return $out
}

$godot = Find-Godot
$check = Join-Path $PSScriptRoot 'smoke_check.gd'
$errorPattern = 'SCRIPT ERROR|Parse Error|smoke: FAILED|^ERROR:'

$import = Invoke-Godot @('--headless', '--path', $ProjectPath, '--import')
$load = Invoke-Godot @('--headless', '--path', $ProjectPath, '--script', $check)
$problems = @($import + $load) | Where-Object { $_ -match $errorPattern }

$load | Where-Object { $_ -match '^smoke:' } | Write-Output
if ($script:exit -ne 0 -or $problems) {
    $problems | Select-Object -Unique | Write-Output
    Write-Output "smoke: RED"
    exit 1
}
Write-Output "smoke: GREEN"
