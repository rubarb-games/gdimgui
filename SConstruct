#!/usr/bin/env python
"""
gdimgui build script.

    scons                                  # debug build for the host platform
    scons target=template_release          # release build
    scons platform=macos arch=universal    # any godot-cpp option works here

One invocation:
  1. generates the C API (dear_bindings) and the Godot bindings (scripts/gds_bindings.py) into gen/,
  2. compiles godot-cpp, Dear ImGui and src/ into addon/gdimgui/bin/,
  3. copies everything else the addon needs (.gdextension, scripts, scenes, shader,
     headers, licenses) into addon/gdimgui/.

addon/gdimgui is then a complete Godot addon: copy it to <your project>/addons/gdimgui.
"""
import os
import re
import sys

ADDON_NAME = "gdimgui"
ADDON_DIR = os.path.join("addon", ADDON_NAME)
IMGUI_DIR = os.path.join("thirdparty", "imgui")
DEAR_BINDINGS_DIR = os.path.join("thirdparty", "dear_bindings")

for sub in ("godot-cpp", "imgui", "dear_bindings"):
    if not os.listdir(os.path.join("thirdparty", sub)):
        print(f"thirdparty/{sub} is empty. Run: git submodule update --init --recursive")
        Exit(1)

try:
    import ply  # noqa: F401  (dear_bindings needs it, and must run with this Python)
except ImportError:
    print(f"Python module 'ply' is missing for {sys.executable}. Run: pip install -r requirements.txt")
    Exit(1)

# Oldest Godot version the addon supports. godot-cpp compiles against that version's API, and the
# result also runs on every newer Godot 4.x. Override with e.g. `scons api_version=4.6`.
DEFAULT_API_VERSION = "4.5"
api_version = ARGUMENTS.get("api_version", DEFAULT_API_VERSION)

# godot-cpp parses the common options (platform, target, arch, ...) and builds its own library.
godot_env = SConscript("thirdparty/godot-cpp/SConstruct", exports=["api_version"])
env = godot_env.Clone()

# --------------------------------------------------------------------------------------------
# 1. Generated bindings
# --------------------------------------------------------------------------------------------
gen = env.Command(
    [
        "gen/cimgui.h",
        "gen/cimgui.cpp",
        "gen/cimgui.json",
        "gen/imgui_bindings.gen.h",
        "gen/imgui_bindings_impl.gen.h",
    ],
    [
        "scripts/gds_bindings.py",
        os.path.join(IMGUI_DIR, "imgui.h"),
        os.path.join(DEAR_BINDINGS_DIR, "dear_bindings.py"),
    ],
    f'"{sys.executable}" scripts/gds_bindings.py',
)

# --------------------------------------------------------------------------------------------
# 2. Native library
# --------------------------------------------------------------------------------------------
env["CXXFLAGS"] = [str(flag).replace("c++17", "c++20") for flag in env["CXXFLAGS"]]
env.Append(CPPPATH=["src", "include", IMGUI_DIR, "gen"])
env.Append(CPPDEFINES=['IMGUI_USER_CONFIG="\\"imconfig-godot.h\\""', "IGN_EXPORT"])

sources = Glob("src/*.cpp") + [
    os.path.join(IMGUI_DIR, f)
    for f in ("imgui.cpp", "imgui_demo.cpp", "imgui_draw.cpp", "imgui_tables.cpp", "imgui_widgets.cpp")
]
sources.append(File("gen/cimgui.cpp"))

platform = env["platform"]
target = env["target"]
lib_base = f"lib{ADDON_NAME}.{platform}.{target}"

if platform == "macos":
    lib_path = os.path.join(ADDON_DIR, "bin", f"{lib_base}.framework", lib_base)
else:
    lib_path = os.path.join(ADDON_DIR, "bin", f"{lib_base}.{env['arch']}{env['SHLIBSUFFIX']}")

# Keep object files out of the source tree and the submodules, one folder per build variant.
obj_dir = os.path.join("build", f"{platform}.{target}.{env['arch']}")
objects = [
    env.SharedObject(os.path.join(obj_dir, os.path.splitext(str(src))[0]), src) for src in sources
]
# imgui sources include imconfig-godot.h through the IMGUI_USER_CONFIG macro, which SCons's
# dependency scanner cannot follow; make sure godot-cpp's generated headers exist first.
env.Depends(objects, File("thirdparty/godot-cpp/gen/include/godot_cpp/variant/utility_functions.hpp"))
env.Depends(objects, gen)

library = env.SharedLibrary(lib_path, source=objects, no_import_lib=True)

# --------------------------------------------------------------------------------------------
# 3. Addon files
# --------------------------------------------------------------------------------------------
addon_files = []

GDEXTENSION_TEMPLATE = os.path.join("addon_template", f"{ADDON_NAME}.gdextension.in")

for dirpath, _, filenames in os.walk("addon_template"):
    for fn in filenames:
        src = os.path.join(dirpath, fn)
        if src == GDEXTENSION_TEMPLATE:
            continue
        rel = os.path.relpath(src, "addon_template")
        addon_files += env.InstallAs(os.path.join(ADDON_DIR, rel), src)


def write_gdextension(target, source, env):
    text = open(str(source[0]), encoding="utf-8").read()
    with open(str(target[0]), "w", encoding="utf-8") as f:
        f.write(text.replace("@API_VERSION@", env["GDIMGUI_API_VERSION"]))


addon_files += env.Command(
    os.path.join(ADDON_DIR, f"{ADDON_NAME}.gdextension"),
    [GDEXTENSION_TEMPLATE, Value(api_version)],
    write_gdextension,
    GDIMGUI_API_VERSION=api_version,
)

# Headers for C++ projects that want to talk to gdimgui directly (see include/imgui-godot.h).
for header in Glob("include/*.h"):
    addon_files += env.Install(os.path.join(ADDON_DIR, "include"), header)

licenses = {
    "LICENSE": "LICENSE.txt",
    os.path.join(IMGUI_DIR, "LICENSE.txt"): os.path.join("licenses", "imgui.txt"),
    os.path.join("thirdparty", "godot-cpp", "LICENSE.md"): os.path.join("licenses", "godot-cpp.txt"),
}
for src, dst in licenses.items():
    addon_files += env.InstallAs(os.path.join(ADDON_DIR, dst), src)


def write_imgui_version(target, source, env):
    text = open(str(source[0]), encoding="utf-8").read()
    version = re.search(r'#define IMGUI_VERSION\s+"([^"]+)"', text).group(1)
    with open(str(target[0]), "w", encoding="utf-8") as f:
        f.write(version + "\n")


addon_files += env.Command(
    os.path.join(ADDON_DIR, "include", "imgui-version.txt"),
    os.path.join(IMGUI_DIR, "imgui.h"),
    write_imgui_version,
)

Default(library, addon_files)
