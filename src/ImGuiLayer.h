#pragma once
#include <godot_cpp/classes/canvas_layer.hpp>
#include <godot_cpp/classes/input_event.hpp>
#include <memory>

using namespace godot;

namespace ImGui::Godot {

class ImGuiLayer : public CanvasLayer
{
    GDCLASS(ImGuiLayer, CanvasLayer);

protected:
    static void _bind_methods();

public:
    ImGuiLayer();
    ~ImGuiLayer();

    void _ready() override;
    void _enter_tree() override;
    void _exit_tree() override;
    void _input(const Ref<InputEvent>& event) override;

    void on_visibility_changed();

    // Sizes the ImGui render target and returns io.DisplaySize. Call once per frame.
    Vector2i UpdateViewport();

    // Conversions between ImGui display coordinates and pixels of the window that shows ImGui.
    // When the window shows black bars (stretch aspect "keep" etc.), ImGui covers only the game
    // area: its origin is offset by the bar size, and with stretch mode "viewport" it is also
    // scaled like the game.
    Vector2 WindowToImGui(const Vector2& windowPos) const;
    Vector2 ImGuiToWindow(const Vector2& imguiPos) const;
    // Top-left corner of the ImGui area in window pixels (the black bar size).
    Vector2 GetContentOffset() const;

private:
    struct Impl;
    std::unique_ptr<Impl> impl;
};

} // namespace ImGui::Godot
