@tool
extends EditorPlugin

var _exporter: ImGuiExporter
const imgui_root := "res://addons/gdimgui/data/ImGuiRoot.tscn"

func _enter_tree():
    Engine.register_singleton("ImGuiPlugin", self)

    # register export plugin
    _exporter = ImGuiExporter.new()
    _exporter.plugin = self
    add_export_plugin(_exporter)

    # add project setting
    var setting_name = "addons/imgui/config"
    if not ProjectSettings.has_setting(setting_name):
        ProjectSettings.set_setting(setting_name, String())
    ProjectSettings.add_property_info({
        "name": setting_name,
        "type": TYPE_STRING,
        "hint": PROPERTY_HINT_FILE,
        "hint_string": "*.tres,*.res",
        })
    ProjectSettings.set_initial_value(setting_name, String())
    ProjectSettings.set_as_basic(setting_name, true)

    # remove obsolete ImGuiLayer autoload
    if ProjectSettings.has_setting("autoload/ImGuiLayer"):
        remove_autoload_singleton("ImGuiLayer")


func _exit_tree():
    remove_export_plugin(_exporter)
    Engine.unregister_singleton("ImGuiPlugin")


class ImGuiExporter extends EditorExportPlugin:
    var export_imgui := true
    var extension_list_file := PackedByteArray()
    var gdext_file := PackedByteArray()
    var plugin: EditorPlugin = null
    const gdext_resource := "res://addons/gdimgui/gdimgui.gdextension"

    func _get_name() -> String:
        return "ImGui"

    func _get_export_options(platform: EditorExportPlatform) -> Array[Dictionary]:
        var rv: Array[Dictionary] = []
        var desktop_platform := platform.get_os_name() in ["Windows", "macOS", "Linux"]

        rv.append({
            "option": {
                "name": "imgui/debug",
                "type": TYPE_BOOL,
            },
            "default_value": desktop_platform,
        })
        rv.append({
            "option": {
                "name": "imgui/release",
                "type": TYPE_BOOL,
            },
            "default_value": false,
        })
        return rv

    func _export_begin(features: PackedStringArray, is_debug: bool, path: String, flags: int) -> void:
        extension_list_file = PackedByteArray()
        gdext_file = PackedByteArray()

        if is_debug:
            export_imgui = get_option("imgui/debug")
        else:
            export_imgui = get_option("imgui/release")

        if not export_imgui:
            print("gdimgui: not exporting (ignore 'failed to load GDExtension' error)")

            # prevent copying of GDExtension library (causes printed error)
            var da := DirAccess.open("res://addons/gdimgui")
            if da.file_exists("gdimgui.gdextension"):
                gdext_file = FileAccess.get_file_as_bytes(gdext_resource)
                da.remove("gdimgui.gdextension")

            # prevent attempt to load .gdextension resource
            extension_list_file = FileAccess.get_file_as_bytes("res://.godot/extension_list.cfg")
            var extension_list := extension_list_file.get_string_from_utf8()
            var idx := extension_list.find(gdext_resource)
            if idx != -1:
                var buf := extension_list.erase(idx, gdext_resource.length())
                var fi := FileAccess.open("res://.godot/extension_list.cfg", FileAccess.WRITE)
                fi.store_string(buf)
                fi.close()

    func _export_end() -> void:
        if not export_imgui:
            # restore GDExtension
            if extension_list_file.size() > 0:
                var fi := FileAccess.open("res://.godot/extension_list.cfg", FileAccess.WRITE)
                fi.store_buffer(extension_list_file)
                fi.close()
            if gdext_file.size() > 0:
                var fi := FileAccess.open(gdext_resource, FileAccess.WRITE)
                fi.store_buffer(gdext_file)
                fi.close()

    func _export_file(path: String, type: String, features: PackedStringArray) -> void:
        if not export_imgui:
            if path.contains("res://addons/gdimgui"):
                skip()
