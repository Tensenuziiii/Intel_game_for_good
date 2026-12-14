#!/usr/bin/env bash
# Captures the 6 poses in game/tests/graphics_poses.txt (Linux, software Vulkan; looks only, NOT a speed test).
# Usage: GODOT=/path/to/godot tools/capture_poses.sh OUT_DIR [pose_name ...]
set -u
OUT=${1:?out dir}; shift
ONLY=("$@")
GODOT=${GODOT:?set GODOT}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json} CITY_AI_AUTOSTART=0 HIDE_UI=1
UD="$HOME/.local/share/godot/app_userdata/CityGame"; mkdir -p "$UD"
[ -f "$UD/settings.json" ] && cp "$UD/settings.json" "$UD/settings.json.bak"
python3 "$ROOT/tools/sync_content.py" >/dev/null
grep -v '^\s*#' "$ROOT/game/tests/graphics_poses.txt" | grep -v '^\s*$' | while IFS='|' read -r name level pose extra q; do
  name=$(echo $name); level=$(echo $level); pose=$(echo $pose); q=$(echo $q)
  if [ ${#ONLY[@]} -gt 0 ] && ! printf '%s\n' "${ONLY[@]}" | grep -qx "$name"; then continue; fi
  echo "{\"quality\": $q, \"tutorial_done\": true}" > "$UD/settings.json"
  env SHOT_LEVEL=$level POSE="$pose" FIRE= FIRE_WAIT= $(echo $extra) \
    xvfb-run -a -s "-screen 0 1920x1080x24" "$GODOT" --path "$ROOT/game" --rendering-method mobile --rendering-driver vulkan \
    --resolution 1920x1080 -s res://tests/screenshot.gd -- res://scenes/level_scene.tscn "$OUT/$name.png" 40 res://tests/shot_pose.gd >/dev/null 2>&1
  echo "captured $name"
done
[ -f "$UD/settings.json.bak" ] && mv "$UD/settings.json.bak" "$UD/settings.json" || rm -f "$UD/settings.json"
