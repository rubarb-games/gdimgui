extends Node
## Stretch-mode test. ImGui must cover exactly the visible game area:
##   - stretch mode `disabled` / `canvas_items`: 1:1 in window pixels (sharp), offset by any black bars
##   - stretch mode `viewport`: the game's base resolution, scaled like the game
## Draws a red frame and red corner squares on the edges of ImGui's display area, then checks:
##   display  io.DisplaySize matches the visible game area
##   pixels   the rendered image has red corners (ImGui reaches every edge, nothing clipped by
##            black bars) and the game showing through in the middle
##   mouse    a pointer warped to a window position lands on the matching ImGui position
##            (skipped where the platform can't warp the pointer, e.g. Wayland)
## Prints "TEST PASS ..." / "TEST FAIL ..." lines and "TEST result=pass|fail".
##
## User arguments:
##   --hold=SECONDS  keep running that long after printing "TEST hold" (for an external window
##                   capture) before quitting
##   --viewports     enable multi-viewports; ImGui then uses screen coordinates and the main
##                   viewport must start where the game area starts on screen

const CORNER := 24.0
const GAME_COLOR := Color(0.13, 0.25, 0.55) # stretch.tscn GameArea

var hold := 0.0
var viewports := false
var frame := 0
var failed := false


func _ready() -> void:
	ImGuiGD.SetIniFilename("") # don't touch the imgui.ini shared with the other tests
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hold="):
			hold = float(arg.get_slice("=", 1))
		elif arg == "--viewports":
			viewports = true
	if viewports:
		ImGui.GetIO().ConfigFlags |= ImGui.ConfigFlags_ViewportsEnable


func _process(_delta: float) -> void:
	var io := ImGui.GetIO()
	var ds := io.DisplaySize
	var win := get_window()

	var o := _origin()
	var fg := ImGui.GetForegroundDrawList()
	ImGui.ImDrawList_AddRectEx(fg, o + Vector2(2, 2), o + ds - Vector2(2, 2), Color.RED, 0.0, 4.0, 0)
	for c in [Vector2(0, 0), Vector2(ds.x - CORNER, 0), Vector2(0, ds.y - CORNER), ds - Vector2(CORNER, CORNER)]:
		ImGui.ImDrawList_AddRectFilled(fg, o + c, o + c + Vector2(CORNER, CORNER), Color.RED)

	ImGui.SetNextWindowPos(o + Vector2(40, 40), ImGui.Cond_Always)
	ImGui.SetNextWindowSize(Vector2(420, 0), ImGui.Cond_Always)
	if ImGui.Begin("Stretch test"):
		ImGui.Text("mode %s  aspect %s" % [
			ProjectSettings.get_setting("display/window/stretch/mode"),
			ProjectSettings.get_setting("display/window/stretch/aspect")])
		ImGui.Text("window size     %s" % win.size)
		ImGui.Text("ImGui display   %s" % ds)
		ImGui.Text("visible rect    %s" % win.get_visible_rect())
		ImGui.Text("final transform %s" % win.get_final_transform())
		ImGui.Text("mouse (ImGui)   %s" % ImGui.GetMousePos())
		ImGui.Button("A button")
	ImGui.End()

	frame += 1
	if frame == 30:
		_run_checks.call_deferred()


## Where ImGui's main viewport is expected to start, in ImGui coordinates: with multi-viewports
## these are screen coordinates, so the game area's position on screen. Everything is drawn relative
## to it, so a misplaced main viewport shows up in the pixel and mouse checks.
func _origin() -> Vector2:
	if not viewports:
		return Vector2.ZERO
	return Vector2(get_window().position) + _game_area().position


func _check(name: String, ok: bool, detail: String) -> void:
	print("TEST %s %s: %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failed = true


## The visible game area in window pixels, and the ImGui display size expected for it.
func _game_area() -> Rect2:
	var win := get_window()
	var ft := win.get_final_transform()
	return Rect2(ft.origin, win.get_visible_rect().size * ft.get_scale())


func _expected_display() -> Vector2:
	var win := get_window()
	if win.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT:
		return win.get_visible_rect().size.round()
	return _game_area().size.round()


func _run_checks() -> void:
	var win := get_window()
	var ds := ImGui.GetIO().DisplaySize
	print("TEST window_size=", win.size)
	print("TEST imgui_display=", ds)
	print("TEST game_area=", _game_area())

	_check("display", ds.is_equal_approx(_expected_display()),
		"DisplaySize %s, expected %s" % [ds, _expected_display()])

	# The root viewport's image is what the window shows between the black bars.
	await RenderingServer.frame_post_draw
	var img := win.get_texture().get_image()
	var px := func(p: Vector2) -> Color:
		var t := (p / ds * Vector2(img.get_size())).floor()
		return img.get_pixelv(Vector2i(t).clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE))
	var half := CORNER / 2.0
	var corners := [Vector2(half, half), Vector2(ds.x - half, half), Vector2(half, ds.y - half), ds - Vector2(half, half)]
	var colors := corners.map(func(c): return px.call(c))
	_check("pixels_corners", colors.all(func(c: Color): return c.r > 0.8 and c.g < 0.2 and c.b < 0.2),
		"corner colors %s (image %s)" % [colors, img.get_size()])
	var center: Color = px.call(ds / 2.0 + Vector2(0, ds.y / 4.0))
	_check("pixels_game", center.is_equal_approx(GAME_COLOR) or (center - GAME_COLOR).get_luminance() < 0.05,
		"game area color %s" % center)

	await _check_mouse()

	print("TEST hold")
	if hold > 0.0:
		await get_tree().create_timer(hold).timeout
	print("TEST result=", "fail" if failed else "pass")
	get_tree().quit(1 if failed else 0)


func _check_mouse() -> void:
	var win := get_window()
	var ds := ImGui.GetIO().DisplaySize
	var area := _game_area()
	var targets := [Vector2(100, 120), ds - Vector2(60, 50)]
	for target: Vector2 in targets:
		var window_pos := area.position + target * area.size / ds
		var before := DisplayServer.mouse_get_position()
		DisplayServer.warp_mouse(Vector2i(window_pos.round()))
		for i in 4:
			await get_tree().process_frame
		var screen := DisplayServer.mouse_get_position()
		if screen == before and screen - win.position != Vector2i(window_pos.round()):
			print("TEST SKIP mouse: pointer warp not supported by display server '%s'" % DisplayServer.get_name())
			return
		var got := ImGui.GetMousePos() - _origin()
		# one window pixel is up to (ds / area.size) ImGui units
		var tolerance := maxf(ds.x / area.size.x, ds.y / area.size.y) + 0.01
		_check("mouse", got.distance_to(target) <= tolerance * 1.5,
			"window %s -> ImGui %s, expected %s" % [window_pos, got, target])
