#!/usr/bin/env bash
# Runs tools/capture.tscn for every tier x weather (and optionally renderers) and collects the PNGs and
# metrics under docs/shots/<label>/.
#
#   [LEVEL=krm_l1|krm_l2|krm_l3] GODOT=/path/to/godot tools/run_capture_matrix.sh <label> [layout] [renderers]
#   e.g.  GODOT=godot tools/run_capture_matrix.sh baseline baseline "forward_plus mobile"
#
# On a machine with no GPU set LAVAPIPE=1 (uses /opt/lavapipe and xvfb): draw calls, primitives and memory are
# valid, FPS is NOT. On the Intel laptop run it without LAVAPIPE: those FPS numbers are the ones that count.
set -u
label="${1:-baseline}"; layout="${2:-baseline}"; renderers="${3:-forward_plus}"
godot="${GODOT:-godot}"
root="$(cd "$(dirname "$0")/.." && pwd)"
run() {
  if [ "${LAVAPIPE:-0}" = 1 ]; then
    VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" "$godot" "$@"
  else
    "$godot" "$@"
  fi
}
for r in $renderers; do
  for tier in ${TIERS:-low medium high}; do
    # mobile is only measured at medium unless MOBILE_ALL=1 (it is the "is Mobile faster?" check)
    if [ "$r" = mobile ] && [ "$tier" != medium ] && [ "${MOBILE_ALL:-0}" != 1 ]; then continue; fi
    for weather in dry rain; do
      echo "== $label $r $tier $weather"
      run --path "$root/game" --rendering-method "$r" --rendering-driver vulkan res://tools/capture.tscn -- \
        --label "$label" --level "${LEVEL:-krm_l1}" --layout "$layout" --tier "$tier" --weather "$weather" 2>&1 | grep -E "CAPTURE|SCRIPT ERROR|Parse Error" | cut -c1-400
    done
  done
done
