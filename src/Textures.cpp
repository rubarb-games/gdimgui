#include "Textures.h"

#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/image_texture.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <imgui.h>

#include <cstring>

using namespace godot;

namespace ImGui::Godot {

namespace {

// Stored in ImTextureData::BackendUserData.
struct TextureData
{
    Ref<ImageTexture> texture;
};

// Destroying is delayed by a few frames: with the multi-threaded renderer, the render thread may
// still be drawing a previous frame that references this texture.
constexpr int DestroyAfterUnusedFrames = 3;

Ref<godot::Image> MakeImage(ImTextureData* tex)
{
    PackedByteArray pixels;
    pixels.resize(tex->GetSizeInBytes());
    std::memcpy(pixels.ptrw(), tex->GetPixels(), pixels.size());
    return godot::Image::create_from_data(tex->Width, tex->Height, false, godot::Image::FORMAT_RGBA8, pixels);
}

void DestroyTexture(ImTextureData* tex)
{
    delete static_cast<TextureData*>(tex->BackendUserData);
    tex->BackendUserData = nullptr;
    tex->SetTexID(ImTextureID_Invalid);
    tex->SetStatus(ImTextureStatus_Destroyed);
}

void UpdateTexture(ImTextureData* tex)
{
    switch (tex->Status)
    {
    case ImTextureStatus_WantCreate:
    {
        IM_ASSERT(tex->Format == ImTextureFormat_RGBA32);
        IM_ASSERT(tex->BackendUserData == nullptr);
        auto* td = new TextureData;
        td->texture = ImageTexture::create_from_image(MakeImage(tex));
        tex->BackendUserData = td;
        tex->SetTexID(static_cast<ImTextureID>(td->texture->get_rid().get_id()));
        tex->SetStatus(ImTextureStatus_OK);
        break;
    }
    case ImTextureStatus_WantUpdates:
    {
        // Godot has no sub-rectangle upload for ImageTexture, so upload the whole texture. This only
        // happens when new glyphs or sizes are rasterized, not every frame.
        auto* td = static_cast<TextureData*>(tex->BackendUserData);
        IM_ASSERT(td != nullptr);
        td->texture->update(MakeImage(tex));
        tex->SetStatus(ImTextureStatus_OK);
        break;
    }
    case ImTextureStatus_WantDestroy:
        if (tex->UnusedFrames >= DestroyAfterUnusedFrames)
            DestroyTexture(tex);
        break;
    default:
        break;
    }
}

} // namespace

void UpdateTextures()
{
    for (ImTextureData* tex : ImGui::GetPlatformIO().Textures)
    {
        if (tex->Status != ImTextureStatus_OK)
            UpdateTexture(tex);
    }
}

void DestroyAllTextures()
{
    if (!ImGui::GetCurrentContext())
        return;

    for (ImTextureData* tex : ImGui::GetPlatformIO().Textures)
    {
        if (tex->RefCount == 1 && tex->BackendUserData != nullptr)
            DestroyTexture(tex);
    }
}

} // namespace ImGui::Godot
