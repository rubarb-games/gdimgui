#pragma once

namespace ImGui::Godot {

// Dear ImGui 1.92+ texture protocol (ImGuiBackendFlags_RendererHasTextures).
//
// ImGui owns ImTextureData objects (mainly the dynamic font atlas) and asks the backend to create,
// update and destroy the matching GPU textures. We back each one with a Godot ImageTexture and use
// its RID as ImTextureID, the same convention used for user textures passed to ImGui::Image(), so
// all renderers keep working unchanged.

// Call once per frame after ImGui::Render() and before any viewport is drawn. Main thread only.
void UpdateTextures();

// Release every texture. Call before ImGui::DestroyContext().
void DestroyAllTextures();

} // namespace ImGui::Godot
