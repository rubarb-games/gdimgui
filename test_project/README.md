# gdimgui test project

Smoke tests for the addon. `addons/gdimgui` is a symlink to `../addon/gdimgui` (the build output),
so rebuild with `scons` and rerun the tests. On Windows, copy the folder instead of the symlink.

```sh
./run_tests.sh               # all scenarios
./run_tests.sh fonts_scaled  # one scenario
GODOT=/path/to/godot ./run_tests.sh
```

Scenarios: `basic` (RenderingDevice renderer), `fonts_scaled` (custom + merged fonts at scale 1.5, set from script),
`threaded` (separate render thread), `compatibility` (OpenGL, Canvas renderer), `viewports`
(multi-viewport, window outside the main window). Each run writes `results/<scenario>.log` and
`results/<scenario>.png`. The tests open real windows, so they need a display. The runner also
fails if the docking test windows don't dock.

```sh
./run_stretch_tests.sh            # every stretch mode/aspect, letterboxed or not
./run_stretch_tests.sh --capture  # also capture the real window (KDE spectacle) to results/stretch_*.png
```

`tests/stretch.tscn` checks that ImGui covers exactly the visible game area: `io.DisplaySize`, red
corners at the edges of the rendered image, and the mouse mapping (it warps the real mouse pointer;
skipped where the display server can't warp it). Cases cover `disabled`, `canvas_items` and
`viewport` with `ignore`/`keep`/`expand`/`keep_width`/`keep_height`, multi-viewports, the threaded
renderer and OpenGL.

The tests don't load or save `imgui.ini`, so earlier runs can't change their results.

You can also open the project in the editor and run `tests/main.tscn` to interact with it.
