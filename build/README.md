# Building the offline installer (Anirudh)

One `.exe` that installs the game, a private copy of Python, the AI service and the
model, and then runs with **no internet**. Built on Windows with `build.ps1`, packed
with Inno Setup.

> Status: written and reviewed, but **not yet run on Windows** (it was written on
> Linux). The pieces it relies on were checked: every package in
> `ai/requirements.txt` has a Windows wheel for Python 3.12, and the service,
> launcher and self-test all run. Expect to fix small things on the first real build.

## What gets installed

```
%LOCALAPPDATA%\Programs\CityGame\          (per user: no admin prompt)
├── python\                  embeddable Python 3.12 + packages + Microsoft C++ runtime DLLs
├── ai\                      server.py, launcher.py, cityai\, settings.json
│   └── models\<model>\      the OpenVINO model
├── content\levels\          the level files the AI service reads
├── game\                    Vignesh's Godot export (CityGame.exe + .pck)
└── Start AI service (test).cmd
```

Logs: `%LOCALAPPDATA%\CityGame\logs\` (`launcher.log`, `ai_service.log`).

## Build it

On a Windows PC **with** internet (it downloads Python and the packages once):

1. Install: any Python 3 with pip on PATH (only used to run pip), the
   **Microsoft Visual C++ 2015-2022 Redistributable (x64)**, and **Inno Setup 6.3+**.
2. Get the model: `python ai\get_model.py ov OpenVINO/Qwen2.5-1.5B-Instruct-int4-ov`
   (or whichever one the benchmarks picked).
3. Optional: put the benchmark's recommended setting in `ai\settings.json`, e.g.
   `{"threads": 4, "core_type": "PCORE_ONLY"}`. It overrides `build\settings.installed.json`.
4. Vignesh: run `python tools\sync_content.py`, then export the Godot game for
   Windows into `build\game_export\` (the AI and the game then read the same levels).
5. Build:

```powershell
powershell -ExecutionPolicy Bypass -File build\build.ps1 `
    -Model ai\models\Qwen2.5-1.5B-Instruct-int4-ov `
    -GameExport build\game_export
```

Without `-GameExport` you get an AI-service-only installer, which is fine for testing.
Add `-SkipInstaller` to stop before Inno Setup and just test `build\dist\CityGame\`.

The script ends by running `server.py --selftest` with the **bundled** Python (it
fails the build if the model doesn't load) and printing the real sizes of the model,
the app folder and the installer. Use those for organiser question 5.

### Why the C++ runtime DLLs are copied

OpenVINO is C++ and needs `msvcp140.dll`. Its Windows wheels don't include it (checked
for `openvino 2026.5.1`), and embeddable Python only ships `vcruntime140*.dll`, so a
clean PC might not have it. The build copies the runtime DLLs from the build PC's
`System32` next to `python.exe` ("app-local" deployment, which Microsoft supports and
needs no admin rights).

## How the game starts the AI

The game starts `python\pythonw.exe ai\launcher.py --parent-pid <game pid>` once. The
launcher starts the service hidden and at below-normal priority, puts it in a Windows
Job Object so it can't outlive the launcher, and stops it when the game exits or
crashes. GDScript for Vignesh is in `ai/README.md`.

## Test on a clean PC with no internet (do this before the demo)

The build writes `build\out\offline-test.wsb`, a **Windows Sandbox** setup with
networking off and the installer folder mapped in read-only. Windows Sandbox is a
throwaway clean Windows (needs Windows 10/11 Pro, Enterprise or Education: turn on
"Windows Sandbox" in *Turn Windows features on or off*, reboot).

1. Double-click `offline-test.wsb`. Inside, the installer is in a folder on the desktop.
2. Run the installer, start the game (or *Start AI service (test)*).
3. Check: `http://127.0.0.1:8765/health` in the sandbox's Edge says `"mode": "llm"`
   after a few seconds; a citizen answers; `/telemetry` shows `"offline": true`.
4. Kill the game in Task Manager: the `pythonw.exe` processes must disappear too.

No Sandbox (Windows Home)? Use a virtual machine (Hyper-V or VirtualBox) with a fresh
Windows and the network adapter disabled, or a friend's PC with Wi-Fi off.

## If Windows blocks the installer

Our `.exe` files are **not code-signed** (a certificate costs money and takes time).

- **SmartScreen** ("Windows protected your PC") appears for files downloaded from
  the internet. Click **More info → Run anyway**. Copying the installer from a USB
  stick usually avoids the prompt, because the file isn't marked as downloaded.
- **Smart App Control** (Windows 11) is stricter: when it is **On** it blocks
  unsigned apps and there is no per-app "run anyway". It may also block unsigned
  DLLs inside the app (some Python packages ship unsigned `.pyd` files). Options:
  1. Present on our own laptop (best). Check *Windows Security → App & browser
     control → Smart App Control*.
  2. If we must use a judge's PC that has it On, ask the organisers in advance
     (question 8 in `docs/organiser_questions.md`). Turning it off is their call;
     recent Windows updates let you turn it back on without reinstalling Windows,
     but its "Evaluation" mode can't be restored.
  3. Code-sign the installer and the game `.exe` (only worth it if there's time
     and a certificate).
- Test once on a PC with Smart App Control **On** so we know in advance what happens.

## Size

If the installer passes about 2 GB (a bigger model), uncomment `DiskSpanning=yes`
in `installer.iss`. Inno Setup then also writes a `.bin` file; ship both together.
