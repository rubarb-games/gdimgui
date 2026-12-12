#!/usr/bin/env bash
# Checks ImGui with every window stretch mode/aspect, at window sizes that don't match the
# 1280x720 base size, including letterboxed (black bar) cases. See tests/stretch_test.gd for what
# each case checks (display size, rendered pixels, mouse mapping).
#
#   ./run_stretch_tests.sh             run every case
#   ./run_stretch_tests.sh --capture   also capture the real window, black bars included, to
#                                      results/stretch_*.png (needs KDE's spectacle)
#
# The mouse check moves the real mouse pointer. GODOT=/path/to/godot overrides the editor binary.
set -u

HERE=$(cd "$(dirname "$0")" && pwd)
GODOT=${GODOT:-$HOME/.cache/godot-editor/godot}
OUT="$HERE/results"
CAPTURE=0
[[ "${1:-}" == "--capture" ]] && CAPTURE=1

if [[ ! -x "$GODOT" ]]; then
  echo "Godot not found at $GODOT (set GODOT=...)" >&2
  exit 2
fi

mkdir -p "$OUT"
rm -f "$HERE/override.cfg"
trap 'rm -f "$HERE/override.cfg"' EXIT

# mode | aspect | window size | thread model | Godot args | test args
CASES=(
  "disabled|ignore|1600x700|1||"
  "canvas_items|ignore|1600x700|1||"
  "canvas_items|keep|1600x700|1||"
  "canvas_items|keep|1000x900|1||"
  "canvas_items|expand|1600x700|1||"
  "canvas_items|keep_width|1000x900|1||"
  "canvas_items|keep_width|1600x700|1||"
  "canvas_items|keep_height|1600x700|1||"
  "canvas_items|keep_height|1000x900|1||"
  "viewport|ignore|1600x700|1||"
  "viewport|keep|1600x700|1||"
  "viewport|keep|1000x900|1||"
  "viewport|expand|1600x700|1||"
  "canvas_items|keep|1600x700|1||--viewports"
  "canvas_items|keep|1000x900|1||--viewports"
  "viewport|keep|1600x700|1||--viewports"
  "canvas_items|keep|1600x700|2||"
  "canvas_items|keep|1600x700|1|--rendering-driver opengl3 --rendering-method gl_compatibility|"
  "viewport|keep|1000x900|1|--rendering-driver opengl3 --rendering-method gl_compatibility|"
)

"$GODOT" --headless --path "$HERE" --import > "$OUT/import.log" 2>&1

failed=0
for entry in "${CASES[@]}"; do
  IFS='|' read -r mode aspect size thread_model godot_args test_args <<< "$entry"
  name="stretch_${mode}_${aspect}_${size}"
  [[ "$thread_model" == 2 ]] && name+="_threaded"
  [[ "$godot_args" == *opengl3* ]] && name+="_compat"
  [[ "$test_args" == *--viewports* ]] && name+="_viewports"

  cat > "$HERE/override.cfg" <<CFG
[display]
window/stretch/mode="$mode"
window/stretch/aspect="$aspect"
[rendering]
driver/threads/thread_model=$thread_model
CFG

  log="$OUT/$name.log"
  hold=0
  [[ $CAPTURE == 1 ]] && hold=3
  # shellcheck disable=SC2086
  timeout 120 "$GODOT" --path "$HERE" --resolution "$size" $godot_args res://tests/stretch.tscn -- --hold=$hold $test_args > "$log" 2>&1 &
  pid=$!
  if [[ $CAPTURE == 1 ]] && command -v spectacle > /dev/null; then
    for _ in $(seq 1 200); do
      grep -q '^TEST hold' "$log" 2>/dev/null && break
      sleep 0.1
    done
    sleep 0.5
    spectacle -b -n -a -o "$OUT/$name.png" > /dev/null 2>&1
  fi
  wait $pid 2> /dev/null

  errors=$(grep -E "ERROR|IM_ASSERT|SCRIPT ERROR|Segmentation|handle_crash" "$log" | grep -v "^TEST" || true)
  if [[ "$thread_model" == 2 ]]; then
    # Godot 4.8 aborts at exit with a separate render thread, even in an empty project
    errors=$(echo "$errors" | grep -v "finalize) can only be called from the render thread" | grep -v '^$' || true)
  fi
  if grep -q '^TEST result=pass' "$log" && [[ -z "$errors" ]]; then
    skipped=$(grep -q '^TEST SKIP mouse' "$log" && echo " (mouse check skipped)")
    echo "PASS $name${skipped:-}"
  else
    echo "FAIL $name (log: $log)"
    grep -E '^TEST FAIL' "$log" | sed 's/^/    /'
    [[ -n "$errors" ]] && echo "$errors" | head -5 | sed 's/^/    /'
    failed=1
  fi
done

exit $failed
