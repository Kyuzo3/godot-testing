# Finds the Godot executable: the GODOT environment variable, then PATH, then a winget install.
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
