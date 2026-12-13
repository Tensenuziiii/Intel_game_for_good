<#
.SYNOPSIS
  Builds the offline Windows installer: bundled Python + AI service + model + game.

.DESCRIPTION
  Run on a Windows build PC WITH internet (it downloads Python and the Python
  packages once). The installer it makes needs no internet at all.

    powershell -ExecutionPolicy Bypass -File build\build.ps1 `
        -Model ai\models\Qwen2.5-1.5B-Instruct-int4-ov `
        -GameExport build\game_export

  Steps: embeddable Python -> Python packages (Windows wheels only) -> Microsoft C++
  runtime DLLs next to python.exe -> service code, levels, model, settings ->
  game export -> self-test with the bundled Python -> Inno Setup -> sizes ->
  a Windows Sandbox file for testing on a clean, offline Windows.

  Needs: Windows 10/11 x64, any Python 3 with pip on PATH (only to run pip), the
  Microsoft Visual C++ 2015-2022 Redistributable (x64) installed on the build PC,
  and Inno Setup 6.3 or newer for the last step (or use -SkipInstaller).
#>
param(
    [Parameter(Mandatory = $true)][string]$Model,
    [string]$GameExport = "",
    [string]$PythonVersion = "3.12.8",
    [string]$AppVersion = "0.1.0",
    [string]$Iscc = "",
    [switch]$SkipInstaller
)
$ErrorActionPreference = "Stop"
# Windows PowerShell 5.1 may default to old TLS versions that python.org refuses.
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$BuildDir = $PSScriptRoot
$Root = Split-Path -Parent $BuildDir
$Dist = Join-Path $BuildDir "dist\CityGame"
$Downloads = Join-Path $BuildDir "downloads"
$Out = Join-Path $BuildDir "out"

function Step($text) { Write-Host ""; Write-Host "==> $text" -ForegroundColor Cyan }
function SizeGB($path) {
    $bytes = (Get-ChildItem -LiteralPath $path -Recurse -File | Measure-Object -Property Length -Sum).Sum
    return [math]::Round($bytes / 1GB, 2)
}

$Model = (Resolve-Path $Model).Path
if (-not (Test-Path (Join-Path $Model "openvino_model.xml"))) {
    throw "$Model has no openvino_model.xml. Pass an OpenVINO model folder (see ai\get_model.py)."
}
$ModelName = Split-Path -Leaf $Model

Step "Cleaning $Dist"
if (Test-Path $Dist) { Remove-Item -Recurse -Force $Dist }
New-Item -ItemType Directory -Force -Path $Dist, $Downloads, $Out | Out-Null

# ---- 1. Embeddable Python ---------------------------------------------------------------
Step "Python $PythonVersion (embeddable, 64-bit)"
$PyZip = Join-Path $Downloads "python-$PythonVersion-embed-amd64.zip"
if (-not (Test-Path $PyZip)) {
    $url = "https://www.python.org/ftp/python/$PythonVersion/python-$PythonVersion-embed-amd64.zip"
    Write-Host "downloading $url"
    Invoke-WebRequest -Uri $url -OutFile $PyZip -UseBasicParsing
}
$PyDir = Join-Path $Dist "python"
Expand-Archive -Path $PyZip -DestinationPath $PyDir -Force
$parts = $PythonVersion.Split(".")
$Short = "$($parts[0]).$($parts[1])"          # 3.12
$Tag = "$($parts[0])$($parts[1])"             # 312
# The ._pth file fixes sys.path for the embedded Python. Python 3.11+ does not add the
# script's folder in this mode, so ..\ai is listed explicitly (our scripts add it too).
$Pth = Join-Path $PyDir "python$Tag._pth"
Set-Content -Path $Pth -Encoding ASCII -Value @("python$Tag.zip", ".", "Lib\site-packages", "..\ai", "import site")

# ---- 2. Python packages -----------------------------------------------------------------
Step "Python packages from ai\requirements.txt (Windows wheels for Python $Short)"
$Site = Join-Path $PyDir "Lib\site-packages"
New-Item -ItemType Directory -Force -Path $Site | Out-Null
& python -m pip install --disable-pip-version-check --no-cache-dir --only-binary=:all: `
    --platform win_amd64 --python-version $Short --implementation cp `
    --target $Site -r (Join-Path $Root "ai\requirements.txt")
if ($LASTEXITCODE -ne 0) { throw "pip install failed" }

# ---- 3. Microsoft C++ runtime, app-local ------------------------------------------------
# OpenVINO is C++ and needs msvcp140.dll. Its wheels don't include it and the embeddable
# Python only has vcruntime140*.dll, so a clean PC may lack it. Microsoft supports
# copying these DLLs next to the program ("app-local"), which needs no admin rights.
Step "Microsoft C++ runtime DLLs next to python.exe"
$Sys32 = Join-Path $env:SystemRoot "System32"
foreach ($dll in @("msvcp140.dll", "msvcp140_1.dll", "msvcp140_2.dll", "concrt140.dll", "vcruntime140.dll", "vcruntime140_1.dll")) {
    $src = Join-Path $Sys32 $dll
    $dst = Join-Path $PyDir $dll
    if (-not (Test-Path $src)) {
        if ($dll -eq "msvcp140.dll") { throw "msvcp140.dll not found. Install the Visual C++ 2015-2022 Redistributable (x64) from Microsoft on this build PC first." }
        Write-Host "  (no $dll on this PC, skipping)"
        continue
    }
    $copy = $true
    if (Test-Path $dst) {   # keep whichever copy is newer
        $new = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($src).FileVersionRaw
        $old = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($dst).FileVersionRaw
        $copy = $new -gt $old
    }
    if ($copy) { Copy-Item $src $dst -Force; Write-Host "  copied $dll" }
}

# ---- 4. Service code, levels, model, settings --------------------------------------------
Step "AI service, levels and model ($ModelName)"
$AiOut = Join-Path $Dist "ai"
New-Item -ItemType Directory -Force -Path $AiOut | Out-Null
foreach ($f in @("server.py", "launcher.py", "mock_server.py", "requirements.txt")) {
    Copy-Item (Join-Path $Root "ai\$f") $AiOut
}
Copy-Item -Recurse (Join-Path $Root "ai\cityai") $AiOut
Get-ChildItem -Path $AiOut -Recurse -Directory -Filter "__pycache__" | Remove-Item -Recurse -Force
New-Item -ItemType Directory -Force -Path (Join-Path $Dist "content") | Out-Null
Copy-Item -Recurse (Join-Path $Root "content\levels") (Join-Path $Dist "content\levels")
New-Item -ItemType Directory -Force -Path (Join-Path $AiOut "models") | Out-Null
Copy-Item -Recurse $Model (Join-Path $AiOut "models\$ModelName")
& (Join-Path $PyDir "python.exe") (Join-Path $BuildDir "compose_settings.py") `
    (Join-Path $BuildDir "settings.installed.json") (Join-Path $Root "ai\settings.json") `
    $ModelName (Join-Path $AiOut "settings.json")
if ($LASTEXITCODE -ne 0) { throw "could not write settings.json" }

Set-Content -Path (Join-Path $Dist "Start AI service (test).cmd") -Encoding ASCII -Value @(
    "@echo off",
    "rem Runs the AI service in this window, for testing without the game. Ctrl+C stops it.",
    "`"%~dp0python\python.exe`" `"%~dp0ai\server.py`" %*",
    "pause")

# ---- 5. Game export ---------------------------------------------------------------------
$GameExe = ""
if ($GameExport -ne "") {
    Step "Game export from $GameExport"
    Copy-Item -Recurse (Resolve-Path $GameExport).Path (Join-Path $Dist "game")
    $exe = Get-ChildItem -Path (Join-Path $Dist "game") -Filter "*.exe" | Where-Object { $_.Name -notmatch "console" } | Select-Object -First 1
    if ($null -eq $exe) { throw "no .exe in the game export" }
    $GameExe = "game\" + $exe.Name
    Write-Host "  game executable: $GameExe"
} else {
    Write-Host ""
    Write-Host "No -GameExport given: this build has the AI service only (fine for testing it)." -ForegroundColor Yellow
}

# ---- 6. Self-test with the bundled Python -----------------------------------------------
Step "Self-test: bundled Python loads the levels and the model"
& (Join-Path $PyDir "python.exe") (Join-Path $AiOut "server.py") --selftest
if ($LASTEXITCODE -ne 0) { throw "self-test failed (see above)" }

Write-Host ""
Write-Host ("Model: {0} GB   Whole app folder: {1} GB" -f (SizeGB $Model), (SizeGB $Dist))

# ---- 7. Inno Setup ----------------------------------------------------------------------
if (-not $SkipInstaller) {
    Step "Inno Setup"
    if ($Iscc -eq "") {
        $candidates = @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
                        "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe")
        $Iscc = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    }
    if (-not $Iscc) { throw "ISCC.exe not found. Install Inno Setup 6.3+ or pass -Iscc, or use -SkipInstaller." }
    $isccArgs = @("/DSourceDir=$Dist", "/DOutDir=$Out", "/DAppVersion=$AppVersion")
    if ($GameExe -ne "") { $isccArgs += "/DGameExe=$GameExe" }
    & $Iscc @isccArgs (Join-Path $BuildDir "installer.iss")
    if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed" }
    $setup = Get-ChildItem -Path $Out -Filter "CityGame-Setup-$AppVersion*.exe" | Select-Object -First 1
    Write-Host ("Installer: {0}  ({1} GB)" -f $setup.FullName, [math]::Round($setup.Length / 1GB, 2)) -ForegroundColor Green
}

# ---- 8. Clean-PC test file --------------------------------------------------------------
$Wsb = Join-Path $Out "offline-test.wsb"
$xml = @"
<Configuration>
  <Networking>Disable</Networking>
  <MappedFolders>
    <MappedFolder>
      <HostFolder>$Out</HostFolder>
      <ReadOnly>true</ReadOnly>
    </MappedFolder>
  </MappedFolders>
</Configuration>
"@
Set-Content -Path $Wsb -Value $xml -Encoding UTF8
Write-Host ""
Write-Host "Clean offline test: double-click $Wsb (needs Windows Sandbox, see build\README.md)." -ForegroundColor Green
