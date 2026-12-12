param(
    [string]$Godot = 'C:/Godot_v4.6.1-stable_win64.exe/Godot_v4.6.1-stable_win64_console.exe'
)
$ErrorActionPreference = 'Stop'
$source = Join-Path (Split-Path $PSScriptRoot) 'godot'
$stage = Join-Path $PSScriptRoot ('staging-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $stage, "$PSScriptRoot/Windows", "$PSScriptRoot/Linux", "$PSScriptRoot/Mac", "$PSScriptRoot/logs" | Out-Null
foreach ($folder in @('assets', 'scenes', 'scripts', 'shaders', 'experiments')) {
    $folderPath = Join-Path $source $folder
    if (Test-Path $folderPath) {
        Copy-Item -LiteralPath $folderPath -Destination $stage -Recurse
    }
}
if (Test-Path "$source/default_bus_layout.tres") {
    Copy-Item -LiteralPath "$source/default_bus_layout.tres" -Destination "$stage/default_bus_layout.tres"
}
# Build an isolated copy without the editor's MCP runtime or development files.
$config = Get-Content -LiteralPath "$source/project.godot" -Raw
$config = $config -replace '(?m)^MCPRuntime=.*\r?\n', ''
$config = $config -replace '(?ms)^\[editor_plugins\]\s*.*?(?=^\[)', ''
$config = $config -replace '(?m)^\[rendering\]', "[rendering]`ntextures/vram_compression/import_etc2_astc=true"
[IO.File]::WriteAllText("$stage/project.godot", $config)
Copy-Item -LiteralPath "$PSScriptRoot/export_presets.cfg" -Destination $stage
# Reuse already imported assets; Godot validates and refreshes them below.
New-Item -ItemType Directory -Force -Path "$stage/.godot" | Out-Null
Copy-Item -LiteralPath "$source/.godot/imported" -Destination "$stage/.godot" -Recurse
& $Godot --headless --path $stage --editor --import *> "$PSScriptRoot/logs/import.log"
if ($LASTEXITCODE -ne 0) { throw 'Asset import failed; see logs/import.log.' }

Write-Output "Exporting Windows Desktop..."
& $Godot --headless --path $stage --export-release 'Windows Desktop' "$PSScriptRoot/Windows/RelicOfTheFallenStar.exe" *> "$PSScriptRoot/logs/export-windows.log"
if ($LASTEXITCODE -ne 0) { throw 'Windows export failed; see logs/export-windows.log.' }
Compress-Archive -Path "$PSScriptRoot/Windows/RelicOfTheFallenStar.exe" -DestinationPath "$PSScriptRoot/Windows/RelicOfTheFallenStar-Windows.zip" -Force

Write-Output "Exporting Linux..."
& $Godot --headless --path $stage --export-release 'Linux' "$PSScriptRoot/Linux/RelicOfTheFallenStar.x86_64" *> "$PSScriptRoot/logs/export-linux.log"
if ($LASTEXITCODE -ne 0) { throw 'Linux export failed; see logs/export-linux.log.' }
Compress-Archive -Path "$PSScriptRoot/Linux/RelicOfTheFallenStar.x86_64" -DestinationPath "$PSScriptRoot/Linux/RelicOfTheFallenStar-Linux.zip" -Force

Write-Output "Exporting macOS..."
& $Godot --headless --path $stage --export-release 'macOS' "$PSScriptRoot/Mac/RelicOfTheFallenStar-macOS.zip" *> "$PSScriptRoot/logs/export-mac.log"
if ($LASTEXITCODE -ne 0) { throw 'Mac export failed; see logs/export-mac.log.' }

# Clean up staging to free space
Remove-Item -Recurse -Force $stage

Write-Output "Export complete: Windows, Linux, and macOS packages generated successfully."

