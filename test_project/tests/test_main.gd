extends Node
## gdimgui smoke test. Driven by run_tests.sh; can also be run by hand from the editor.
##
## User arguments (after `--`):
##   --frames=N     quit after N frames (default: run until closed)
##   --shot=PATH    save a screenshot of the main window to PATH before quitting
##   --viewports    enable multi-viewports and move a window outside the main window
##   --fonts        configure custom fonts (Hack + merged M PLUS 2 for Japanese) at scale 1.5
##   --rescale      change ImGuiGD.Scale to 2.0 at frame 20 and rebuild the font atlas
##
## Prints "TEST <name>=<value>" lines that run_tests.sh checks.

var frames := 0
var shot_path := ""
var test_viewports := false
var test_rescale := false
var test_fonts := false

var frame := 0
var tex: ImageTexture
var font_sizes_seen := {}
var docked_windows := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			frames = int(arg.get_slice("=", 1))
		elif arg.begins_with("--shot="):
			shot_path = arg.get_slice("=", 1)
		elif arg == "--viewports":
			test_viewports = true
		elif arg == "--rescale":
			test_rescale = true
		elif arg == "--fonts":
			test_fonts = true

	# Configuration from script (ImGui is already running with defaults at this point).
	ImGuiGD.Layer = 100
	if test_fonts:
		ImGuiGD.ResetFonts()
		ImGuiGD.AddFont(load("res://fonts/Hack-Regular.ttf"), 16)
		ImGuiGD.AddFont(load("res://fonts/MPLUS2-Regular.ttf"), 18, true)
		ImGuiGD.AddFontDefault()
		ImGuiGD.Scale = 1.5
		ImGuiGD.RebuildFontAtlas()

	# don't load or save imgui.ini: window/docking state from earlier runs would change the results
	ImGuiGD.SetIniFilename("")
	var io := ImGui.GetIO()
	io.ConfigFlags |= ImGui.ConfigFlags_DockingEnable
	if test_viewports:
		io.ConfigFlags |= ImGui.ConfigFlags_ViewportsEnable

	tex = _make_test_texture()
	print("TEST imgui_version=", ImGui.GetVersion())
	print("TEST rendering_driver=", RenderingServer.get_current_rendering_driver_name())
	print("TEST has_textures_flag=", (io.BackendFlags & ImGui.BackendFlags_RendererHasTextures) != 0)
	print("TEST font_scale_main=", ImGui.GetStyle().FontScaleMain)
	print("TEST layer=", ImGuiGD.Layer)


func _make_test_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, Color(x / 63.0, y / 63.0, 0.6))
	return ImageTexture.create_from_image(img)


## With multi-viewports enabled ImGui uses OS screen coordinates, so positions inside the main window
## must be offset by the window position.
func _origin() -> Vector2:
	return Vector2(DisplayServer.window_get_position()) if test_viewports else Vector2.ZERO


func _process(_delta: float) -> void:
	_images_window()
	_fonts_window()
	_docking_windows()
	if test_viewports:
		_viewport_window()

	frame += 1
	if test_rescale and frame == 20:
		ImGuiGD.Scale = 2.0
		# must run outside the ImGui frame
		ImGuiGD.RebuildFontAtlas.call_deferred()
	if frames > 0 and frame == frames:
		_finish()


func _images_window() -> void:
	ImGui.SetNextWindowPos(_origin() + Vector2(20, 20), ImGui.Cond_Always)
	ImGui.SetNextWindowSize(Vector2(360, 330), ImGui.Cond_Always)
	if ImGui.Begin("Images"):
		ImGui.Text("Image / ImageWithBg / ImageButton:")
		ImGui.Image(tex, Vector2(64, 64))
		ImGui.SameLine()
		ImGui.ImageWithBg(tex, Vector2(64, 64))
		ImGui.SameLine()
		ImGui.ImageButton("img_button", tex, Vector2(48, 48))

		ImGui.Text("DrawList AddImage + AddRectEx:")
		var dl := ImGui.GetWindowDrawList()
		var p := ImGui.GetCursorScreenPos()
		ImGui.ImDrawList_AddImage(dl, tex, p, p + Vector2(96, 96))
		ImGui.ImDrawList_AddRectEx(dl, p, p + Vector2(96, 96), Color.YELLOW, 8.0, 3.0, ImGui.DrawFlags_RoundAll)
		ImGui.Dummy(Vector2(96, 96))
	ImGui.End()


func _fonts_window() -> void:
	ImGui.SetNextWindowPos(_origin() + Vector2(400, 20), ImGui.Cond_Always)
	ImGui.SetNextWindowSize(Vector2(520, 330), ImGui.Cond_Always)
	if ImGui.Begin("Fonts"):
		var style := ImGui.GetStyle()
		ImGui.Text("FontSizeBase %.1f  FontScaleMain %.2f  GetFontSize %.1f" % [
			style.FontSizeBase, style.FontScaleMain, ImGui.GetFontSize()])
		ImGui.Text("ASCII: The quick brown fox 0123456789")
		ImGui.Text("Japanese (merged font): 日本語のテキスト")
		for size in [10.0, 20.0, 40.0]:
			ImGui.PushFontFloat(0, size)
			font_sizes_seen[size] = ImGui.GetFontSize()
			ImGui.Text("PushFontFloat(%d) Aa" % size)
			ImGui.PopFont()
	ImGui.End()


func _docking_windows() -> void:
	ImGui.SetNextWindowPos(_origin() + Vector2(20, 370), ImGui.Cond_Always)
	ImGui.SetNextWindowSize(Vector2(600, 300), ImGui.Cond_Always)
	ImGui.Begin("Dock Host")
	var dock_id := ImGui.GetID("test_dockspace")
	ImGui.DockSpace(dock_id)
	ImGui.End()

	for title in ["Docked A", "Docked B"]:
		ImGui.SetNextWindowDockID(dock_id, ImGui.Cond_FirstUseEver)
		if ImGui.Begin(title):
			ImGui.Text("I am %s" % title)
		docked_windows[title] = ImGui.IsWindowDocked()
		ImGui.End()


func _viewport_window() -> void:
	# Place a window outside the main Godot window: ImGui creates a separate OS window for it.
	var main_pos := DisplayServer.window_get_position()
	var main_size := DisplayServer.window_get_size()
	ImGui.SetNextWindowPos(Vector2(main_pos.x + main_size.x + 40, main_pos.y + 40), ImGui.Cond_Always)
	ImGui.SetNextWindowSize(Vector2(300, 120), ImGui.Cond_Always)
	if ImGui.Begin("Outside"):
		ImGui.Text("I live in my own OS window")
		ImGui.Image(tex, Vector2(48, 48))
	ImGui.End()


func _finish() -> void:
	print("TEST frames=", frame)
	print("TEST font_sizes=", font_sizes_seen)
	print("TEST font_scale_main_end=", ImGui.GetStyle().FontScaleMain)
	print("TEST docked=", docked_windows)
	print("TEST os_windows=", DisplayServer.get_window_list().size())

	if shot_path != "":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var err := img.save_png(shot_path)
		print("TEST screenshot=", shot_path if err == OK else "failed %d" % err)

		# Secondary OS windows created by ImGui multi-viewports are Window nodes in the tree.
		var i := 0
		for w: Window in get_tree().root.find_children("*", "Window", true, false):
			var path := shot_path.get_basename() + "_window%d.png" % i
			w.get_texture().get_image().save_png(path)
			print("TEST window_screenshot=", path, " size=", w.size)
			i += 1

	print("TEST done")
	get_tree().quit()
