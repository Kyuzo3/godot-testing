# Smoke check: imports the project headless, then loads every script, scene and resource.
# Exits 1 on any failure. Works in Windows PowerShell 5.1 and pwsh.
param([string]$ProjectPath)
# $PSScriptRoot is empty inside param() on PowerShell 5.1, so the default is set here.
if (-not $ProjectPath) { $ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "../../..")).Path }

function Find-Godot {
    if ($env:GODOT -and (Test-Path $env:GODOT)) { return $env:GODOT }
    foreach ($name in 'godot', 'godot4', 'Godot_v4*_console.exe', 'Godot_v4*') {
        $cmd = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { return $cmd.Source }
    }
    if ($env:LOCALAPPDATA) {
        # A winget install that this shell's PATH does not know about yet.
        $winget = Get-ChildItem "$env:LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/Godot_v*_console.exe" -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending | Select-Object -First 1
        if ($winget) { return $winget.FullName }
    }
    throw "Godot not found. Set the GODOT environment variable to the Godot executable."
}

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
