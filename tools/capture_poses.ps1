# Captures the 6 poses in tests/graphics_poses.txt into a folder. Windows PowerShell, run from the repo root.
# Usage:  .\tools\capture_poses.ps1 -Godot "C:\Godot\Godot_v4.8-stable_win64_console.exe" -Out screenshots\baseline
# NOT TESTED YET (written without a Godot binary). Read the output; if a pose fails, fix the line in game\tests\graphics_poses.txt.
param(
  [Parameter(Mandatory = $true)][string]$Godot,
  [string]$Out = "screenshots\baseline",
  [string]$Renderer = "mobile",
  [string]$Driver = "d3d12"
)
$ud = "$env:APPDATA\Godot\app_userdata\CityGame"
New-Item -ItemType Directory -Force -Path $Out, $ud | Out-Null
$settings = "$ud\settings.json"
if (Test-Path $settings) { Copy-Item $settings "$settings.bak" -Force }
$env:CITY_AI_AUTOSTART = "0"
$env:HIDE_UI = "1"
python tools\sync_content.py | Out-Null
foreach ($line in Get-Content game\tests\graphics_poses.txt) {
  if ($line -match '^\s*#' -or $line.Trim() -eq '') { continue }
  $f = $line.Split('|') | ForEach-Object { $_.Trim() }
  $name = $f[0]; $env:SHOT_LEVEL = $f[1]; $env:POSE = $f[2]; $q = $f[4]
  Remove-Item Env:FIRE, Env:FIRE_WAIT -ErrorAction SilentlyContinue
  foreach ($kv in $f[3].Split(' ') | Where-Object { $_ -ne '' }) { $k, $v = $kv.Split('='); Set-Item "Env:$k" $v }
  "{`"quality`": $q}" | Set-Content $settings
  $png = Join-Path (Resolve-Path $Out) "$name.png"
  & $Godot --path game --rendering-method $Renderer --rendering-driver $Driver --resolution 1920x1080 `
    -s res://tests/screenshot.gd -- res://scenes/level_scene.tscn $png 90 res://tests/shot_pose.gd
  "captured $name (exit $LASTEXITCODE)"
}
if (Test-Path "$settings.bak") { Move-Item "$settings.bak" $settings -Force }
