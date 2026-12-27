param([switch]$Repack)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$editor = "$env:LOCALAPPDATA/Blazium/Editors/release/0.9.83/BlaziumEditor_v0.9.83_windows.64bit.console.exe"
$template = "$env:LOCALAPPDATA/Blazium/export_templates/0.9.83.release/windows_release_x86_64.exe" -replace '\\','/'
if (!(Test-Path $template)) { throw 'Install the 0.9.83 release Windows x64 template with blazium templates download.' }
if (Get-Process -Name "Blazikin Desktop" -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq "$PSScriptRoot\output\Blazikin Desktop.exe" }) {throw 'Quit Blazikin Desktop in the tray before building.'}
New-Item -ItemType Directory -Force output,.work | Out-Null
New-Item -ItemType File -Force output/.gdignore,.work/.gdignore | Out-Null
if ($Repack) {
    python tools/pack.py
    if ($LASTEXITCODE) {throw "Assistant video conversion failed"}
    python tools/pack_tama.py
    if ($LASTEXITCODE) {throw 'Video conversion failed'}
}
python tools/verify.py
if ($LASTEXITCODE) {throw 'Frame verification failed'}
gcc -Os -s -mwindows -static tools/tray.c -o output/TrayWindow.exe -luser32
if ($LASTEXITCODE) {throw 'Tray helper build failed'}
$presetPath = "$PSScriptRoot/export_presets.cfg"
$preset = [IO.File]::ReadAllText($presetPath)
try {
    [IO.File]::WriteAllText($presetPath, ($preset -replace '(?m)^custom_template/release=.*$', ('custom_template/release="'+$template+'"')))
    & $editor --headless --disable-game-mcp --import
    if ($LASTEXITCODE) {throw 'Import failed'}
    & $editor --headless --disable-game-mcp --export-release Windows
    if ($LASTEXITCODE) {throw 'Export failed'}
} finally {
    [IO.File]::WriteAllText($presetPath, $preset)
}
