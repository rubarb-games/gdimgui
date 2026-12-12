#!/usr/bin/env bash
# Runs the gdimgui smoke tests against the addon built into ../addon/gdimgui.
#
#   ./run_tests.sh              run every scenario
#   ./run_tests.sh basic fonts  run only the named scenarios
#
# GODOT=/path/to/godot overrides the editor binary. Screenshots and logs go to results/.
set -u

HERE=$(cd "$(dirname "$0")" && pwd)
GODOT=${GODOT:-$HOME/.cache/godot-editor/godot}
OUT="$HERE/results"
FRAMES=${FRAMES:-60}

# name | thread model (1 = single-safe, 2 = separate render thread) | Godot args | test args
SCENARIOS=(
  "basic|1||"
  "fonts_scaled|1||--fonts"
  "threaded|2||"
  "compatibility|1|--rendering-driver opengl3 --rendering-method gl_compatibility|"
  "viewports|1||--viewports"
  "rescale|1||--fonts --rescale"
)

if [[ ! -x "$GODOT" ]]; then
  echo "Godot not found at $GODOT (set GODOT=...)" >&2
  exit 2
fi
if [[ ! -f "$HERE/addons/gdimgui/gdimgui.gdextension" ]]; then
  echo "addon not found: build it first (scons) and make sure addons/gdimgui points to ../addon/gdimgui" >&2
  exit 2
fi

mkdir -p "$OUT"
rm -f "$HERE/override.cfg"
trap 'rm -f "$HERE/override.cfg"' EXIT

echo "== importing project"
"$GODOT" --headless --path "$HERE" --import > "$OUT/import.log" 2>&1

failed=0
for entry in "${SCENARIOS[@]}"; do
  IFS='|' read -r name thread_model godot_args test_args <<< "$entry"
  if [[ $# -gt 0 && ! " $* " =~ " $name " ]]; then
    continue
  fi

  cat > "$HERE/override.cfg" <<CFG
[rendering]
driver/threads/thread_model=$thread_model
CFG

  log="$OUT/$name.log"
  shot="$OUT/$name.png"
  rm -f "$shot"
  # shellcheck disable=SC2086
  timeout 120 "$GODOT" --path "$HERE" $godot_args -- --frames="$FRAMES" --shot="$shot" $test_args > "$log" 2>&1
  code=$?

  errors=$(grep -E "ERROR|IM_ASSERT|SCRIPT ERROR|Segmentation|crash|handle_crash" "$log" | grep -v "^TEST" | grep -v "can lead to project crashes" || true)

  # Godot 4.8 itself aborts at exit with the separate render thread, even in an empty project:
  # "This function (finalize) can only be called from the render thread". Accept that one error
  # (and the resulting exit code) once the test has finished.
  known="finalize) can only be called from the render thread"
  if [[ "$thread_model" == 2 && -n "$(grep '^TEST done' "$log")" && -n "$errors" ]] &&
     [[ -z "$(echo "$errors" | grep -vF "$known" | grep -v 'timeout: the monitored command dumped core')" ]]; then
    errors=""
    code=0
    echo "NOTE $name: ignoring known Godot engine abort at exit (separate render thread)"
  fi

  # the windows submitted with SetNextWindowDockID must end up docked
  if grep '^TEST docked=' "$log" | grep -q 'false'; then
    errors+=$'\n'"docking failed: $(grep '^TEST docked=' "$log")"
  fi

  if [[ $code -ne 0 || -z "$(grep '^TEST done' "$log")" || -n "$errors" ]]; then
    echo "FAIL $name (exit $code) - see $log"
    [[ -n "$errors" ]] && echo "$errors" | head -10 | sed 's/^/    /'
    failed=1
  else
    echo "PASS $name"
  fi
  grep '^TEST' "$log" | sed 's/^/    /'
done

exit $failed
