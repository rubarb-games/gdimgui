# gdimgui

[Dear ImGui](https://github.com/ocornut/imgui) (docking branch) for Godot 4.5+ as a GDExtension,
usable from GDScript.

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
2. Enable **gdimgui** in `Project > Project Settings > Plugins`.
3. Add an autoload in `Project > Project Settings > Globals > Autoload`:
   name `ImGuiRoot`, path `res://addons/gdimgui/data/ImGuiRoot.tscn`.
   Without it nothing drives ImGui, and calling `ImGui` methods will crash.

Optional: to customize fonts, scale or renderer, create an `ImGuiConfig` resource and set its path in
`Project > Project Settings > Addons > Imgui > Config`.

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

The output goes to `addon/gdimgui/`, a complete addon (library, `.gdextension`, plugin scripts,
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
.github/workflows/      ci.yml (every push), release.yml (tags v*)
```

## Releasing

Push a tag such as `v0.1.0`. `release.yml` builds debug and release libraries for Linux, Windows
and macOS, merges them into one addon folder and attaches `gdimgui-v0.1.0.zip` to a GitHub release.
Running the workflow manually produces the same zip as a workflow artifact.

## Upgrading Dear ImGui

ImGui and dear_bindings use matching version tags, so update them together:

```sh
git -C thirdparty/imgui fetch --tags && git -C thirdparty/imgui checkout vX.Y.Z-docking
git -C thirdparty/dear_bindings fetch --tags && git -C thirdparty/dear_bindings checkout vX.Y.Z
scons
```

Watch the `skip function ...` lines printed by the generator. Functions whose parameter types are
not in `type_map` in `scripts/gds_bindings.py` are left out of the GDScript API without failing the build.

Note: Dear ImGui 1.92 reworked fonts and textures (`ImTextureRef`, `ImGuiBackendFlags_RendererHasTextures`),
so moving past 1.91.x needs changes in `src/Fonts.cpp` and both renderers.

## Credits

Code by Patrick Dawson and contributors (imgui-godot), released under the MIT license; see `LICENSE`.
Dear ImGui and godot-cpp are MIT licensed; their licenses are copied into the addon under `licenses/`.
