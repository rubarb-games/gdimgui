# gdimgui

[Dear ImGui](https://github.com/ocornut/imgui) 1.93 (docking branch) for Godot 4.5+ as a GDExtension,
usable from GDScript. Tested with Godot 4.8.

```gdscript
extends Node

func _process(_delta):
    ImGui.Begin("My Window")
    ImGui.Text("hello from GDScript")
    ImGui.End()
```

Based on [imgui-godot](https://github.com/pkdawson/imgui-godot) by Patrick Dawson and contributors.

## Using the addon

1. Download `gdimgui-<version>.zip` from the Releases page and extract it into your project root
   (it contains `addons/gdimgui/`), or copy a locally built `addon/gdimgui` to `<project>/addons/gdimgui`.
2. Add an autoload in `Project > Project Settings > Globals > Autoload`:
   name `ImGuiRoot`, path `res://addons/gdimgui/data/ImGuiRoot.tscn`.
   Without it nothing drives ImGui, and calling `ImGui` methods will crash.

There is no editor plugin, project setting or export option: the GDExtension loads on its own, and
the addon is exported like any other part of the project.

### Configuration

ImGui starts with defaults (default font, scale 1, layout saved to `user://imgui.ini`, canvas layer
128). Configure it from script through the `ImGuiGD` singleton, e.g. in the `_ready()` of your main
scene or of an autoload placed after `ImGuiRoot`:

```gdscript
func _ready():
    ImGuiGD.ResetFonts()
    ImGuiGD.AddFont(load("res://fonts/MyFont.ttf"), 16)        # base size in pixels
    ImGuiGD.AddFont(load("res://fonts/MyCJKFont.ttf"), 18, true)  # merge: fills in missing glyphs
    ImGuiGD.AddFontDefault()                                   # optional extra font
    ImGuiGD.Scale = 1.5
    ImGuiGD.RebuildFontAtlas()      # applies fonts and scale

    ImGuiGD.SetIniFilename("")      # "" disables saving the layout
    ImGuiGD.Layer = 100             # CanvasLayer that ImGui draws on

    var io := ImGui.GetIO()
    io.ConfigFlags |= ImGui.ConfigFlags_DockingEnable
```

`RebuildFontAtlas()` must be called outside the ImGui frame: `_ready()` is fine; from `_process()`
use `ImGuiGD.RebuildFontAtlas.call_deferred()`. The renderer is chosen automatically:
RenderingDevice (Forward+/Mobile), Canvas (Compatibility/OpenGL), or none when running headless.

### Fonts, scaling and multi-viewports

- Fonts are scalable: glyphs are rasterized on demand, so text stays sharp at any size and every
  character in a font is available. The size passed to `AddFont` is the base size; draw at other
  sizes with `ImGui.PushFontFloat(0, size)` ... `ImGui.PopFont()` (`0` keeps the current font).
- `ImGuiGD.Scale` scales fonts and style sizes (multiplied by the screen DPI factor when
  `display/window/dpi/allow_hidpi` is enabled).
- With `ImGui.ConfigFlags_ViewportsEnable`, ImGui positions are OS screen coordinates. Offset
  positions inside the game window by `DisplayServer.window_get_position()` (plus the black bar
  size, see below).

### Window stretch modes

ImGui covers the visible game area, i.e. the window minus any black bars:

| `display/window/stretch/mode` | ImGui |
|---|---|
| `disabled` | the whole window, 1:1 in window pixels |
| `canvas_items` | the game area, 1:1 in window pixels: stays sharp while the game is scaled. With black bars (aspect `keep`, `keep_width`, `keep_height`), `io.DisplaySize` is the game area's size in window pixels, not the window size |
| `viewport` | the game area at the base resolution (e.g. 1280x720), scaled like the game, so it gets blurry when scaled up. Use `canvas_items` for sharp ImGui |

ImGui can't draw on the black bars. With multi-viewports, the main viewport starts at the game
area's top-left corner on screen, `DisplayServer.window_get_position()` + the bar size
(`get_window().get_final_transform().origin`).

### Changes from imgui-godot / ImGui 1.91

- `PushFont(font)` is now `PushFontFloat(font, size)`; `SetWindowFontScale` and
  `SetColorEditOptions` are gone (use `PushFontFloat`, `style.FontScaleMain` or
  `io.ConfigColorEditFlags`).
- `Image()` has no tint/border arguments; use `ImageWithBg()` for a tint.
- `DrawFlags_RoundCorners*` is now `DrawFlags_Round*`, `DrawListFlags_*` merged into `DrawFlags_*`,
  and `ImDrawList_AddRect*`/`AddPolyline`/`PathStroke` now take `thickness` before `flags`.
- Float style/IO properties (e.g. `style.Alpha`) are now reported as floats, not ints.
- The `ImGuiConfig`/`ImGuiFont` resources, the `addons/imgui/config` project setting, the editor
  plugin and the `imgui/debug`/`imgui/release` export options are gone; configure from script (see
  above). Choosing the renderer manually is no longer possible.
- With black bars (stretch aspect `keep` etc.) ImGui now covers only the game area instead of the
  whole window (where it was cut off at the bars), and stretch mode `viewport` is supported (see
  above).
- The full list of ImGui API changes is at the top of `thirdparty/imgui/imgui.cpp`.

## Building

### Requirements

- git
- Python 3.10+
- A C++20 compiler: Visual Studio 2022 (Windows), GCC 11+ / Clang 14+ (Linux), Xcode (macOS)

### Steps

```sh
git clone --recursive <repo-url> gdimgui
cd gdimgui
python -m venv .venv                 # optional, recommended
# activate it: `source .venv/bin/activate` or `.venv\Scripts\activate` on Windows
pip install -r requirements.txt      # scons + ply (for dear_bindings)

scons                                # debug build for your platform
scons target=template_release        # release build
```

Forgot `--recursive`? Run `git submodule update --init --recursive`.

The output goes to `addon/gdimgui/`, a complete addon (library, `.gdextension`, scripts,
scenes, shader, headers, licenses). Build both targets if you want to export release builds.

A single `scons` run does everything:

1. runs `scripts/gds_bindings.py`, which runs dear_bindings on `imgui.h` and generates the
   GDScript bindings into `gen/` (regenerated automatically when `imgui.h` or the script changes)
2. compiles godot-cpp, Dear ImGui and `src/` into `addon/gdimgui/bin/`
3. copies `addon_template/`, `include/` and licenses into `addon/gdimgui/`

Useful options (all [godot-cpp options](https://docs.godotengine.org/en/stable/tutorials/scripting/cpp/build_system/index.html) work):

| Option | Example |
| --- | --- |
| `platform` | `linux`, `windows`, `macos` |
| `arch` | `x86_64`, `arm64`, `universal` (macOS) |
| `target` | `template_debug`, `template_release` |
| `api_version` | oldest supported Godot version, default `4.5` (`4.3`-`4.7`; newer Godot versions also load it) |
| `compiledb=yes` | writes `compile_commands.json` for CLion / VS Code / clangd |
| `-j8` | parallel build |
| `-c` | clean |

## Repository layout

```
SConstruct              build script
requirements.txt        Python build dependencies
scripts/gds_bindings.py GDScript binding generator (reads dear_bindings' cimgui.json)
src/                    GDExtension C++ sources (renderers, input, viewports, ...)
include/                public headers, also shipped in the addon
addon_template/         non-binary addon files copied into addon/gdimgui
thirdparty/             submodules: godot-cpp, imgui (docking), dear_bindings
test_project/           Godot project with smoke tests (see test_project/README.md)
.github/workflows/      ci.yml (every push), release.yml (tags v*)
```

## Testing

```sh
scons
test_project/run_tests.sh        # GODOT=/path/to/godot to pick the editor binary
```

Runs the addon in Godot with the RenderingDevice, threaded and OpenGL renderers, custom fonts,
runtime rescaling and multi-viewports, and writes logs and screenshots to `test_project/results/`.
`test_project/run_stretch_tests.sh` checks every window stretch mode/aspect, with and without
black bars (it moves the mouse pointer).

## Releasing

Push a tag such as `v0.1.0`. `release.yml` builds debug and release libraries for Linux, Windows
and macOS, merges them into one addon folder and attaches `gdimgui-v0.1.0.zip` to a GitHub release.
Running the workflow manually produces the same zip as a workflow artifact.

Checksums (SHA-256):

- `addons/gdimgui/SHA256SUMS` inside the zip covers every addon file:
  `cd addons/gdimgui && sha256sum -c SHA256SUMS` (macOS: `shasum -a 256 -c SHA256SUMS`).
- `gdimgui-v0.1.0.zip.sha256`, attached next to the zip, covers the zip itself:
  `sha256sum -c gdimgui-v0.1.0.zip.sha256`.

## Upgrading Dear ImGui

Update ImGui and dear_bindings together. dear_bindings tags name the ImGui version they support,
e.g. `DearBindings_v0.29_ImGui_v1.93.1-docking`:

```sh
git -C thirdparty/imgui fetch --tags && git -C thirdparty/imgui checkout vX.Y.Z-docking
git -C thirdparty/dear_bindings fetch --tags && git -C thirdparty/dear_bindings tag -l '*ImGui_vX.Y.Z-docking'
git -C thirdparty/dear_bindings checkout <tag from the line above>
scons
```

Watch the `skip function ...` lines printed by the generator. Functions whose parameter types are
not in `type_map` in `scripts/gds_bindings.py` are left out of the GDScript API without failing the build.
Then run `test_project/run_tests.sh`.

## Credits

Code by Patrick Dawson and contributors (imgui-godot), released under the MIT license; see `LICENSE`.
Dear ImGui and godot-cpp are MIT licensed; their licenses are copied into the addon under `licenses/`.
