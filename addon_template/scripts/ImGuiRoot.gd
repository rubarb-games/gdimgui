extends Node
## Add this scene (res://addons/gdimgui/data/ImGuiRoot.tscn) as an autoload named "ImGuiRoot".
## It creates the native ImGuiController that drives Dear ImGui every frame.

signal imgui_layout

func _enter_tree():
    if ClassDB.class_exists("ImGuiController"):
        add_child(ClassDB.instantiate("ImGuiController"))
    else:
        push_error("gdimgui: native library not loaded, ImGui is unavailable")
